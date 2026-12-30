import Foundation

/// Snapshots include the save, index and account files only. Protect the files the
/// player has committed. Never claim to save an unfinished match from memory.
enum SaveBackup {
    static let keep = 10
    static let prefix = "auto-"

    static let readme = """
    Keep this folder. It contains your saved games.
    The game saves while you play. Smash Couch checks your progress after the game closes.
    We keep up to ten recent backups in each group. Interrupted games have a separate group.
    To use a backup, hold Option while opening Smash Couch. Click Other saves and pick a date.
    You can also choose a whole auto- folder. Your game, keys and firmware stay separate.
    """

    // Older launches stored both the working save and all backups under Lab.
    // Keep the reader and legacy test entry point. New backups use Saved Games.
    static func destination(lab: URL) -> URL {
        lab.appendingPathComponent("launcher-backups/saves-auto", isDirectory: true)
    }

    /// Copies the save folders into a new `auto-<stamp>` folder (built under a hidden name, then renamed, so a
    /// failed copy never looks complete), then removes the oldest automatic copies beyond `keep`.
    @discardableResult
    static func snapshot(data: URL, into destination: URL, now: Date = Date(), keep: Int = keep,
                         makeUnique: Bool = false,
                         validate: (URL) throws -> Void = { _ in }) throws -> URL? {
        guard keep > 0 else { throw ProgressFiles.incomplete }
        let files = FileManager.default
        try ProgressFiles.privateFolder(destination)
        let readmeURL=destination.appendingPathComponent("README.txt")
        if try !ProgressFiles.exists(readmeURL) {
            try Data(readme.utf8).write(to:readmeURL,options:.withoutOverwriting)
        }
        let base = prefix + stamp(now)
        var name = base
        var complete = destination.appendingPathComponent(name, isDirectory:true)
        // Distinct states can arrive in one second. Never overwrite a folder.
        var collision = 0
        while try ProgressFiles.exists(complete) {
            guard makeUnique else { return nil }
            collision += 1
            guard collision <= 999 else { throw ProgressFiles.changed }
            name = base + String(format:"-%03d",collision)
            complete = destination.appendingPathComponent(name,isDirectory:true)
        }
        let partial=destination.appendingPathComponent("Preparing-"+UUID().uuidString,isDirectory:true)
        try files.createDirectory(at:partial,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        do {
            var paths:[String]=[]
            for path in ProgressFiles.saveDirectories+[ProgressFiles.accounts] {
                if try ProgressFiles.exists(data.appendingPathComponent(path)) {paths.append(path)}
            }
            if try ProgressFiles.exists(data.deletingLastPathComponent().appendingPathComponent("Save.json")) {
                try ProgressLibrary.standard.verify(data.deletingLastPathComponent())
                guard paths.count == 4 else {throw ProgressFiles.incomplete}
            }
            guard !paths.isEmpty else {throw ProgressFiles.incomplete}
            try ProgressFiles.copy(paths,from:data,to:partial)
            try mark(partial,paths:paths,as:name)
            try validate(partial)
            guard renamex_np(partial.path,complete.path,UInt32(RENAME_EXCL)) == 0 else {
                throw ProgressFiles.changed
            }
        } catch {
            if (try? ProgressFiles.folder(partial)) != nil {try? files.removeItem(at:partial)}
            throw error
        }
        // Recheck a protected snapshot before making room. If cleanup fails,
        // keep both backups. Try cleanup again on a later save.
        if makeUnique { try verifyIfRecorded(complete, requireReceipt: true) }
        try? prune(destination,keep:keep,preserving:complete)
        return complete
    }

    private struct Snapshot:Codable {
        let name:String
        let files:[String:String]
    }

    static func mark(_ folder:URL,paths:[String],as name:String) throws {
        let files=try ProgressFiles.inventory(folder,include:paths)
        let receipt=Snapshot(name:name,files:files)
        try JSONEncoder().encode(receipt).write(to:folder.appendingPathComponent("Verified.json"),options:.withoutOverwriting)
    }

    // Older saves did not have a receipt. Check their structure in inspect.
    // A copy that does have a receipt must match every saved file.
    static func verifyIfRecorded(_ folder:URL, requireReceipt:Bool = false) throws {
        let proof=folder.appendingPathComponent("Verified.json")
        if try ProgressFiles.exists(proof) {
            let snapshot=try JSONDecoder().decode(Snapshot.self,from:ProgressFiles.small(proof,limit:8*1024*1024))
            let inventory=try ProgressFiles.inventory(folder,include:ProgressFiles.saveDirectories+[ProgressFiles.accounts])
            guard (!requireReceipt || snapshot.name == folder.lastPathComponent), snapshot.files==inventory else {
                throw LobbyError("That backup has changed since it was saved. Please pick another one.")
            }
        } else if requireReceipt {
            throw ProgressFiles.incomplete
        }
    }

    static func matches(_ item:URL, expected:[String:String]) -> Bool {
        let paths=ProgressFiles.saveDirectories+[ProgressFiles.accounts]
        guard let bytes=try? ProgressFiles.small(item.appendingPathComponent("Verified.json"),limit:8*1024*1024),
              let snapshot=try? JSONDecoder().decode(Snapshot.self,from:bytes),
              snapshot.name==item.lastPathComponent, snapshot.files==expected,
              let actual=try? ProgressFiles.inventory(item,include:paths) else { return false }
        return actual==expected
    }

    static func managed(_ item:URL) -> Bool {
        let name = item.lastPathComponent
        guard name.range(of:"^auto-[0-9]{8}T[0-9]{6}Z(-[0-9]{3})?$",options:.regularExpression) != nil,
              let bytes=try? ProgressFiles.small(item.appendingPathComponent("Verified.json"),limit:8*1024*1024),
              let snapshot=try? JSONDecoder().decode(Snapshot.self,from:bytes) else { return false }
        return snapshot.name == name
    }

    // An older manual copy, a broken snapshot or a folder with unrelated
    // content is never eligible. Validate the actual contents before retiring it.
    static func prune(_ destination: URL, keep: Int, preserving latest: URL? = nil) throws {
        let folders=try ProgressFiles.items(destination).filter(managed)
        guard folders.count > keep else {return}
        // Count only intact backups toward the limit. Leave unknown folders
        // alone and preserve the just-written state even after a clock change.
        let intact = folders.filter { (try? verifyIfRecorded($0, requireReceipt:true)) != nil }
        var protected = Set(intact.suffix(max(keep,1)).map(\.path))
        if let latest { protected.insert(latest.path) }
        for old in intact where !protected.contains(old.path) {
            let marker=old.appendingPathComponent("Verified.json")
            let paths=ProgressFiles.saveDirectories+[ProgressFiles.accounts]
            guard let bytes=try? ProgressFiles.small(marker,limit:8*1024*1024),
                  let receipt=try? JSONDecoder().decode(Snapshot.self,from:bytes),
                  receipt.name==old.lastPathComponent,
                  let all=try? ProgressFiles.inventory(old,include:["bis","system"]) else { continue }
            let files=all.filter { key,_ in paths.contains(where:{key==$0 || key.hasPrefix($0+"/")}) }
            let extra=Set(all.keys).subtracting(files.keys)
            let roots=try ProgressFiles.items(old).map(\.lastPathComponent).sorted()
            guard roots == ["Verified.json","bis","system"],files==receipt.files,
                  extra.isSubset(of:["bis/","bis/user/","bis/system/","system/"]) else { continue }
            try FileManager.default.removeItem(at:old)
        }
    }

    /// 20261127T034113Z (UTC, fixed width).
    static func stamp(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "UTC")
        format.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return format.string(from: date)
    }
}
