import Foundation
import Darwin

// Do not use game contents or user names as labels. The active profile is
// identified by its existing account, title and slot, even after a new save.
struct SaveIdentity: Codable, Equatable {
    let account: String
    let slot: String
}

struct SavedGame: Equatable {
    let data: URL
    let identity: SaveIdentity
    let modified: Date
    let digest: String
    let label: String

    var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter.string(from: modified)
    }
}

enum ProgressFiles {
    static let title = "01006a800016e000"
    static let saveDirectories = ["bis/user/save","bis/user/saveMeta","bis/system/save"]
    static let accounts = "system/Profiles.json"
    static let fm = FileManager.default
    static var incomplete: LobbyError {
        LobbyError("This folder is missing part of the saved game or its player account. Please pick the whole backup folder.")
    }
    static var changed: LobbyError {
        LobbyError("Your saved game changed while Smash Couch was checking it. Close the game, wait a moment and try again.")
    }
    static var unsafePath: LobbyError {
        LobbyError("Smash Couch couldn’t read this folder safely. Please pick the original folder and avoid shortcuts.")
    }

    static func exists(_ url: URL) throws -> Bool {
        var info = stat()
        if lstat(url.path, &info) == 0 {
            guard info.st_mode & S_IFMT != S_IFLNK else { throw unsafePath }
            return true
        }
        guard errno == ENOENT else { throw unsafePath }
        return false
    }

    static func folder(_ url: URL) throws {
        try LobbyGate.rejectSymlinks(url)
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else { throw unsafePath }
    }

    static func length(_ file: URL) throws -> Int64 {
        try LobbyGate.regularFile(file)
        var info = stat()
        guard lstat(file.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { throw unsafePath }
        return info.st_size
    }

    static func small(_ file: URL, limit: Int64 = 4_194_304) throws -> Data {
        let size = try length(file)
        guard size > 0, size <= limit else { throw incomplete }
        return try Data(contentsOf: file)
    }

    static func privateFolder(_ target: URL) throws {
        if try exists(target) {
            try folder(target)
            return
        }
        guard target.path != "/" else { throw unsafePath }
        try privateFolder(target.deletingLastPathComponent())
        try fm.createDirectory(at: target, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        try folder(target)
    }

    static func items(_ directory: URL) throws -> [URL] {
        try folder(directory)
        return try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private struct Account: Decodable { let user_id: String }
    private struct Accounts: Decodable {
        let last_opened: String
        let profiles: [Account]
    }

    static func inspect(_ data: URL, label: String) throws -> SavedGame {
        try folder(data)
        try SaveBackup.verifyIfRecorded(data)
        let json = try small(data.appendingPathComponent(accounts))
        let people = try JSONDecoder().decode(Accounts.self, from: json)
        let owner = people.last_opened.lowercased()
        guard owner.range(of: "^[0-9a-f]{32}$", options: .regularExpression) != nil,
              owner != String(repeating: "0", count: 32),
              people.profiles.filter({$0.user_id.lowercased() == owner}).count == 1 else { throw incomplete }

        let index = data.appendingPathComponent("bis/system/save/8000000000000000/0/imkvdb.arc")
        guard try length(index) > 0 else { throw incomplete }
        var matches: [SavedGame] = []
        for slot in try items(data.appendingPathComponent("bis/user/save")) {
            let id = slot.lastPathComponent
            guard id.range(of: "^[0-9a-fA-F]{16}$", options: .regularExpression) != nil else { continue }
            try folder(slot)
            let main = slot.appendingPathComponent("0/save_data/system_data.bin")
            guard try exists(main) else { continue }
            let extra = try small(slot.appendingPathComponent("ExtraData0"), limit: 4096)
            guard extra.count == 512 else { throw incomplete }
            // SaveDataExtraData has the title and the account's two 64-bit
            // words in little-endian order. A device-wide slot has no owner.
            func word(_ start: Int) -> String {
                extra[start..<(start+8)].reversed().map {String(format: "%02x", $0)}.joined()
            }
            guard word(0) == title, word(8) + word(16) == owner else { continue }
            let meta = data.appendingPathComponent("bis/user/saveMeta/\(id)/00000001.meta")
            guard try length(meta) > 0, try length(main) == 5_982_968 else { throw incomplete }
            let mirror = slot.appendingPathComponent("1/save_data/system_data.bin")
            if try exists(mirror) {
                guard try length(mirror) == 5_982_968 else { throw incomplete }
            }
            let fields = try main.resourceValues(forKeys: [.contentModificationDateKey])
            guard let modified = fields.contentModificationDate else { throw incomplete }
            matches.append(SavedGame(data: data, identity: SaveIdentity(account: owner, slot: id),
                                     modified: modified, digest: try LobbyGate.digest(main), label: label))
        }
        guard matches.count == 1, let save = matches.first else { throw incomplete }
        return save
    }

    static func resolve(_ folder: URL, label: String) throws -> SavedGame {
        let path = folder.standardizedFileURL
        try self.folder(path)
        let child = path.appendingPathComponent("Data")
        return try inspect(try exists(child) ? child : path, label: label)
    }

    // Walk known folders only. No hidden symlinks, keys, sockets, embedded
    // disk images or recursive imports. Hash both sides of each copy.
    static func inventory(_ root: URL, include: [String]) throws -> [String:String] {
        var result: [String:String] = [:]
        var total: Int64 = 0
        func visit(_ relative: String, _ depth: Int) throws {
            guard depth < 25, result.count < 32_768 else { throw unsafePath }
            let file = root.appendingPathComponent(relative)
            try LobbyGate.rejectSymlinks(file)
            var info = stat()
            guard lstat(file.path,&info) == 0 else { throw unsafePath }
            switch info.st_mode & S_IFMT {
            case S_IFDIR:
                result[relative + "/"] = "folder"
                for item in try items(file) {
                    try visit(relative + "/" + item.lastPathComponent, depth+1)
                }
            case S_IFREG:
                guard !["keys","xci","nsp","pem","p12"].contains(file.pathExtension.lowercased()),
                      info.st_size >= 0, info.st_size <= 1_073_741_824 - total else { throw unsafePath }
                total += info.st_size
                result[relative] = try LobbyGate.digest(file)
            default: throw unsafePath
            }
        }
        try folder(root)
        for q in include {
            guard !q.hasPrefix("/"), !q.split(separator: "/").contains("..") else { throw unsafePath }
            try visit(q,0)
        }
        return result
    }

    static func copy(_ paths:[String], from source: URL, to target: URL) throws {
        let original = try inventory(source,include:paths)
        try privateFolder(target)
        for path in paths {
            let file = target.appendingPathComponent(path)
            guard try !exists(file) else { throw changed }
            try privateFolder(file.deletingLastPathComponent())
            try fm.copyItem(at: source.appendingPathComponent(path), to: file)
        }
        guard try inventory(target,include:paths) == original,
              try inventory(source,include:paths) == original else { throw changed }
    }

    static func copySave(from source: URL, to target: URL) throws {
        try copy(saveDirectories+[accounts], from: source, to: target)
    }
}

