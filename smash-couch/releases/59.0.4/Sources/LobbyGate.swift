import Foundation
import CryptoKit

/// A problem the player can read: the lobby shows `reason` as it is.
struct LobbyError: LocalizedError {
    let reason: String
    init(_ reason: String) { self.reason = reason }
    var errorDescription: String? { reason }
}

// The portable player keeps its pinned resources. Only a verified copy can become active.
struct LobbyGate {
    let nativeApp, packageManifest, packageManifestSHA256, privateData, configSHA256, gamePath: String
    static let approvedSeedConfigSHA256 = BuildPins.defaults
    // Bound once, before creating a setup view or lobby. Never follow a
    // selection that changes underneath an existing session.
    private(set) static var privateRoot = ProgressLibrary.standard.library.appendingPathComponent("Unselected")
    static func select(_ root: URL) throws {
        guard let active = try ProgressLibrary.standard.active(), active.path == root.path else {
            throw ProgressFiles.changed
        }
        privateRoot = active
    }
    static var resources: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Resources") }
    static func loadDefault() throws -> LobbyGate {
        guard let selected = try ProgressLibrary.standard.active(), selected.path == privateRoot.path else {
            throw LobbyError("Smash Couch couldn’t find your saved game, so it left the game closed. Hold Option when opening Smash Couch to pick another save.")
        }
        return try validate(root: privateRoot, resources: resources)
    }

    static func validate(root: URL, resources: URL) throws -> LobbyGate {
        let app = resources.deletingLastPathComponent().appendingPathComponent("Helpers/Ryujinx.app")
        let manifest = resources.appendingPathComponent("Runtime.json")
        try regularFile(manifest)
        guard try digest(manifest) == BuildPins.runtime else { throw damaged }
        let entries = try JSONDecoder().decode([String:String].self, from: Data(contentsOf: manifest))
        try rejectSymlinks(app)
        guard let files = FileManager.default.enumerator(at: app, includingPropertiesForKeys: [.isSymbolicLinkKey,.isRegularFileKey]),
              entries["Contents/MacOS/Ryujinx"] != nil else { throw damaged }
        var found = Set<String>()
        for case let file as URL in files {
            let props = try file.resourceValues(forKeys: [.isSymbolicLinkKey,.isRegularFileKey])
            if props.isSymbolicLink == true { throw damaged }
            if props.isRegularFile == true {
                let key = String(file.path.dropFirst(app.path.count + 1))
                guard let expected = entries[key], try digest(file) == expected else { throw damaged }
                found.insert(key)
            }
        }
        guard found == Set(entries.keys),
              FileManager.default.isExecutableFile(atPath: app.appendingPathComponent("Contents/MacOS/Ryujinx").path),
              !FileManager.default.fileExists(atPath: app.appendingPathComponent("Contents/MacOS/Config.json").path)
              else { throw damaged }
        let data = root.appendingPathComponent("Data")
        let config = data.appendingPathComponent("Config.json")
        try regularFile(config)
        let seed = try Data(contentsOf: config)
        guard digest(data: seed) == approvedSeedConfigSHA256 else {
            throw LobbyError("Your game settings changed. Quit Smash Couch, hold Option while opening it again and click Check game files.")
        }
        _ = try NativeLobbyConfiguration.validateSeed(seed)
        guard let walk = FileManager.default.enumerator(at: data, includingPropertiesForKeys: [.isSymbolicLinkKey])
            else { throw LobbyError("Smash Couch couldn’t read your saved game folder. Your files were left alone.") }
        for case let file as URL in walk {
            if try file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != false {
                throw LobbyError("This save folder contains a shortcut. Please pick the original folder.")
            }
        }
        let game = try SetupStore(root: root).validate()
        return LobbyGate(nativeApp: app.path, packageManifest: manifest.path, packageManifestSHA256: BuildPins.runtime,
                         privateData: data.path, configSHA256: approvedSeedConfigSHA256, gamePath: game.path)
    }
    static var damaged: LobbyError {
        LobbyError("Smash Couch looks incomplete or damaged. Please check the app before playing.")
    }
    static func digest(data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func digest(_ url: URL) throws -> String {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var hash = SHA256()
        while let bytes = try file.read(upToCount: 1024 * 1024), !bytes.isEmpty { hash.update(data: bytes) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func rejectSymlinks(_ path: URL) throws {
        var cursor = path.standardizedFileURL
        while true {
            let values = try cursor.resourceValues(forKeys: [.isSymbolicLinkKey])
            if values.isSymbolicLink == true { throw LobbyError("Smash Couch can’t open a shortcut here. Please pick the real file or folder.") }
            if cursor.path == "/" { break }
            let next = cursor.deletingLastPathComponent()
            if next.path == cursor.path { break }
            cursor = next
        }
    }

    static func regularFile(_ path: URL) throws {
        try rejectSymlinks(path)
        guard (try path.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true else {
            throw LobbyError("Smash Couch couldn’t open one of the files. Please choose the original file again.")
        }
    }
}
