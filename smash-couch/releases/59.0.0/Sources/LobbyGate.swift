import Foundation
import CryptoKit

struct LobbyError: LocalizedError {
    let reason: String
    init(_ reason: String) { self.reason = reason }
    var errorDescription: String? { reason }
}

// New portable release. The original machine-specific gate and bundles remain separate.
struct LobbyGate {
    let nativeApp, packageManifest, packageManifestSHA256, privateData, configSHA256, gamePath: String
    static let approvedSeedConfigSHA256 = BuildPins.defaults
    static var privateRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Smash Couch/Lab/Portable59", isDirectory: true)
    }
    static var resources: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Resources") }
    static func loadDefault() throws -> LobbyGate {
        try validate(root: privateRoot, resources: resources)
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
            throw LobbyError("The saved settings changed. Your files have been left alone. Open Setup to check your files.")
        }
        _ = try NativeLobbyConfiguration.validateSeed(seed)
        guard let walk = FileManager.default.enumerator(at: data, includingPropertiesForKeys: [.isSymbolicLinkKey])
            else { throw LobbyError("The new profile could not be read.") }
        for case let file as URL in walk {
            if try file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != false {
                throw LobbyError("The profile contains a shortcut. Choose the original files in Setup.")
            }
        }
        let game = try SetupStore(root: root).validate()
        return LobbyGate(nativeApp: app.path, packageManifest: manifest.path, packageManifestSHA256: BuildPins.runtime,
                         privateData: data.path, configSHA256: approvedSeedConfigSHA256, gamePath: game.path)
    }
    static var damaged: LobbyError {
        LobbyError("This copy of Smash Couch is incomplete or changed. Download a fresh copy and open it from your Applications folder.")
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

    private static func canonical(_ url: URL) -> URL { url.standardizedFileURL }

    private static func inside(_ child: URL, _ parent: URL) -> Bool {
        canonical(child).path.hasPrefix(canonical(parent).path + "/")
    }

    static func rejectSymlinks(_ path: URL) throws {
        var cursor = canonical(path)
        while true {
            let values = try cursor.resourceValues(forKeys: [.isSymbolicLinkKey])
            if values.isSymbolicLink == true { throw LobbyError("Symlink path rejected: \(cursor.path)") }
            if cursor.path == "/" { break }
            let next = cursor.deletingLastPathComponent()
            if next.path == cursor.path { break }
            cursor = next
        }
    }

    static func regularFile(_ path: URL) throws {
        try rejectSymlinks(path)
        guard (try path.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true else {
            throw LobbyError("Expected a regular file: \(path.path)")
        }
    }

}
