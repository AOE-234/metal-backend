import Foundation
import Darwin

/// One profile per confirmed import. The pointer changes only after a full
/// copy, comparison and preflight. A previous profile is never replaced.
struct ProgressLibrary {
    typealias Files = ProgressFiles
    let support: URL
    static let standard = Self(support: FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Smash Couch",isDirectory:true))
    var lab: URL { support.appendingPathComponent("Lab") }
    var library: URL { lab.appendingPathComponent("KeepProgress59") }
    var previous: URL { lab.appendingPathComponent("native-metal-controller-lobby53-preview-r1") }
    var portable: URL { lab.appendingPathComponent("Portable59") }
    var pointer: URL { library.appendingPathComponent("Current.json") }
    private var unavailable: LobbyError {
        LobbyError("Smash Couch couldn’t check your last save. The game stayed closed. Please pick a complete backup.")
    }
    struct Record: Codable {
        let id: UUID
        let identity: SaveIdentity
    }
    func space(_ id: UUID) -> URL {
        library.appendingPathComponent("Profile-" + id.uuidString)
    }

    func active() throws -> URL? {
        guard try Files.exists(pointer) else { return nil }
        let id = try JSONDecoder().decode(UUID.self, from: Files.small(pointer,limit:256))
        let location = space(id)
        try verify(location)
        return location
    }

    func verify(_ root: URL) throws {
        let marker = root.appendingPathComponent("Save.json")
        let record = try JSONDecoder().decode(Record.self,from:Files.small(marker,limit:4096))
        guard space(record.id).standardizedFileURL.path == root.standardizedFileURL.path else { throw unavailable }
        let found = try Files.inspect(root.appendingPathComponent("Data"),label:"Current save")
        guard found.identity == record.identity else { throw unavailable }
    }

    // Only an explicit choice starts importing. Show matching saves from
    // different places separately so a backup is never mistaken for a live copy.
    func options() -> [SavedGame] {
        var found = independentSaves()
        func add(_ url:URL,_ label:String) {
            if let game = try? Files.inspect(url,label:label) { found.append(game) }
        }
        func archives(_ base:URL) {
            let backups = base.appendingPathComponent("launcher-backups")
            for dir in (try? Files.items(backups)) ?? [] where dir.lastPathComponent.hasPrefix("saves-full-") {
                add(dir,"Full backup")
            }
            for dir in (try? Files.items(backups.appendingPathComponent("saves-auto"))) ?? [] where dir.lastPathComponent.hasPrefix("auto-") {
                add(dir,"Safety backup")
            }
        }
        add(previous.appendingPathComponent("Data"),"Earlier Smash Couch save")
        add(portable.appendingPathComponent("Data"),"Earlier preview save")
        add(support.appendingPathComponent("Data"),"Older Smash Couch save")
        archives(lab)
        archives(portable)
        for dir in (try? Files.items(library)) ?? [] where dir.lastPathComponent.hasPrefix("Profile-") {
            add(dir.appendingPathComponent("Data"),"Saved game")
            add(dir.appendingPathComponent("Starting copy"),BackupGroup.start.label)
            // This view runs only at first use, on recovery, or when Option
            // is held. Include automatic backups so nobody needs hidden paths.
            archives(dir)
        }
        // Equal save times can occur across copies. Prefer a live profile,
        // then the older local source, then a snapshot from that day.
        let priority=["Saved game","Earlier Smash Couch save","Earlier preview save","Older Smash Couch save","Full backup","Safety backup",BackupGroup.start.label]
        let sorted = found.sorted { a,b in
            if a.modified != b.modified { return a.modified > b.modified }
            let x=priority.firstIndex(of:a.label) ?? priority.count
            let y=priority.firstIndex(of:b.label) ?? priority.count
            if x != y {return x<y}
            return a.data.path > b.data.path
        }
        // The starting save also lives outside Lab. Avoid two indistinguishable
        // entries for the same profile and bytes. Keep both copies on disk.
        var seen = Set<String>()
        return sorted.filter { game in
            guard game.label == BackupGroup.start.label else {return true}
            let parent=game.data.deletingLastPathComponent()
            let profile = parent.lastPathComponent.hasPrefix("Profile-") ? parent : parent.deletingLastPathComponent()
            return seen.insert(profile.lastPathComponent+"/"+game.digest).inserted
        }
    }

    func acquire() throws -> Int32 {
        try Files.privateFolder(library)
        let lock = library.appendingPathComponent("Session.lock")
        let handle = open(lock.path,O_CREAT|O_NOFOLLOW|O_RDWR|O_CLOEXEC,0o600)
        guard handle >= 0 else { throw unavailable }
        var status = stat()
        guard fstat(handle, &status) == 0, status.st_mode & S_IFMT == S_IFREG,
                flock(handle,LOCK_EX | LOCK_NB) == 0 else {
            close(handle)
            throw LobbyError("Another Smash Couch window is already open. Close it, then try again.")
        }
        return handle
    }

    // An interrupted move may leave a complete inactive copy. Never reuse
    // its name, replace an existing directory or erase prior data.
    func create(from chosen: SavedGame, resources: URL,
                running: () -> Bool, beforeCommit: () throws -> Void = {}) throws -> URL {
        guard !running() else { throw LobbyError("Close the game first, then pick your save again.") }
        let fm = FileManager.default
        let observed = try Files.inspect(chosen.data,label:chosen.label)
        guard chosen == observed else { throw Files.changed }
        try Files.privateFolder(library)
        let id = UUID()
        let stage = library.appendingPathComponent("Preparing-" + id.uuidString)
        let target = space(id)
        guard try !Files.exists(stage), try !Files.exists(target) else { throw unavailable }
        if try Files.exists(pointer) { _ = try Files.small(pointer,limit:256) }
        try fm.createDirectory(at:stage,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        var ownScratch = true
        defer {
            if ownScratch && stage.deletingLastPathComponent().path == library.path,
               (try? Files.folder(stage)) != nil { try? fm.removeItem(at:stage) }
        }
        let copied = stage.appendingPathComponent("Data")
        let start = stage.appendingPathComponent("Starting copy")
        try Files.copySave(from:chosen.data,to:start)
        try SaveBackup.mark(start,paths:Files.saveDirectories+[Files.accounts],as:start.lastPathComponent)
        try Files.copySave(from:start,to:copied)
        let sourceMap = try Files.inventory(chosen.data,include:Files.saveDirectories+[Files.accounts])
        let staged = try Files.inspect(copied,label:chosen.label)
        guard staged.identity == chosen.identity, staged.digest == chosen.digest else { throw Files.changed }
        let store = SetupStore(root:stage)
        try store.prepareProfile(resources:resources)
        try importSettings(from:chosen,into:store)
        let record = Record(id:id,identity:chosen.identity)
        try JSONEncoder().encode(record).write(to:stage.appendingPathComponent("Save.json"),options:.withoutOverwriting)
        try beforeCommit()
        guard !running(), try Files.inspect(chosen.data,label:chosen.label) == chosen,
              try Files.inventory(chosen.data,include:Files.saveDirectories+[Files.accounts]) == sourceMap,
              try Files.inventory(start,include:Files.saveDirectories+[Files.accounts]) == sourceMap,
              try Files.inventory(copied,include:Files.saveDirectories+[Files.accounts]) == sourceMap
              else { throw Files.changed }
        if try store.isComplete() {
            _ = try LobbyGate.validate(root:stage,resources:resources)
        }
        guard renamex_np(stage.path,target.path,UInt32(RENAME_EXCL)) == 0 else { throw unavailable }
        ownScratch = false
        try verify(target)
        // Atomic replacement of our tiny selection record. No existing save,
        // account, settings file or automatic backup is an output path.
        if try Files.exists(pointer) { _ = try Files.small(pointer,limit:256) }
        try JSONEncoder().encode(id).write(to:pointer,options:.atomic)
        return target
    }
}

extension SetupStore {
    func isComplete() throws -> Bool {
        for path in [selection,keys,firmware] {
            if try !ProgressFiles.exists(path) {return false}
        }
        _ = try validate()
        return true
    }
}

