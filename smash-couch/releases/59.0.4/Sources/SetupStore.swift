import Foundation
import Darwin

@_silgen_name("import_firmware") private func importFirmware(_ zip: UnsafePointer<CChar>, _ output: UnsafePointer<CChar>) -> Int32

struct SetupStore {
    let root: URL
    let fm = FileManager.default
    var data: URL { root.appendingPathComponent("Data") }
    var keys: URL { data.appendingPathComponent("system/prod.keys") }
    var firmware: URL { data.appendingPathComponent("bis/system/Contents/registered") }
    var selection: URL { root.appendingPathComponent("Game.json") }

    // A clean profile never reads or edits the earlier launcher or another emulator's data.
    func prepareProfile(resources: URL) throws {
        let seed = try Data(contentsOf: resources.appendingPathComponent("Defaults.json"))
        guard LobbyGate.digest(data: seed) == BuildPins.defaults else { throw LobbyGate.damaged }
        _ = try NativeLobbyConfiguration.validateSeed(seed)
        try directory(data)
        let config = data.appendingPathComponent("Config.json")
        if !fm.fileExists(atPath: config.path) { try seed.write(to: config, options: .withoutOverwriting) }
        try LobbyGate.regularFile(config)
        guard try LobbyGate.digest(config) == BuildPins.defaults else {
            throw LobbyError("Another game may still be open. Close it and open Smash Couch again. Your settings were left alone.")
        }
    }

    func directory(_ url: URL) throws {
        guard url.path != "/" else { return }
        let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey,.isDirectoryKey])
        if values?.isSymbolicLink == true { throw LobbyError("Please pick the original folder. Shortcuts won’t work here.") }
        if values?.isDirectory != true {
            try directory(url.deletingLastPathComponent())
            try fm.createDirectory(at: url, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        }
        try LobbyGate.rejectSymlinks(url)
    }

    func checkGame(_ url: URL) throws {
        let ext = url.pathExtension.lowercased()
        let error = LobbyError("Please pick the full Super Smash Bros. Ultimate game file (.xci or .nsp). An update, shortcut or ZIP won’t work.")
        guard ["xci","nsp"].contains(ext) else { throw error }
        try LobbyGate.regularFile(url)
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard try file.seekToEnd() > 1_000_000_000 else { throw error }
        try file.seek(toOffset: ext == "xci" ? 256 : 0)
        guard try file.read(upToCount: 4) == Data((ext == "xci" ? "HEAD" : "PFS0").utf8) else { throw error }
    }

    func checkKeys(_ url: URL) throws -> Data {
        try LobbyGate.regularFile(url)
        let bad = LobbyError("Please pick the file named prod.keys. This file doesn’t look like a complete keys file.")
        guard url.lastPathComponent.lowercased() == "prod.keys",
              let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size > 0, size < 4_194_304 else { throw bad }
        let bytes = try Data(contentsOf: url)
        guard let text = String(data: bytes, encoding: .utf8),
              text.range(of: #"(?im)^\s*header_key\s*=\s*[a-f0-9]{64}\s*$"#, options: .regularExpression) != nil else { throw bad }
        return bytes
    }

    func game() throws -> URL {
        try LobbyGate.regularFile(selection)
        let path = try JSONDecoder().decode(String.self, from: Data(contentsOf: selection))
        let url = URL(fileURLWithPath: path)
        try checkGame(url)
        return url
    }

    func checkFirmware(_ folder: URL) throws {
        try LobbyGate.rejectSymlinks(folder)
        let entries = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.range(of: #"^[0-9a-fA-F]{32}\.nca$"#, options:.regularExpression) != nil }
        guard entries.count >= 2 else { throw LobbyError("Please pick your Switch firmware ZIP and leave it zipped.") }
        for item in entries { try LobbyGate.regularFile(item.appendingPathComponent("00")) }
    }

    func validate() throws -> URL {
        _ = try checkKeys(keys)
        try checkFirmware(firmware)
        return try game()
    }

    func importFiles(gameFile: URL?, keyFile: URL?, firmwareZip: URL?, resources: URL) throws {
        try directory(root)
        let lock = open(root.appendingPathComponent("launcher.lock").path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard lock >= 0 else { throw LobbyError("Smash Couch couldn’t open its setup folder. Check your Mac’s free space and try again.") }
        defer { close(lock) }
        guard flock(lock, LOCK_EX | LOCK_NB) == 0 else { throw LobbyError("Another Smash Couch window is already open. Close it first, then try again.") }
        try prepareProfile(resources: resources)
        let selected = try gameFile ?? game()
        try checkGame(selected)
        let keyData = try checkKeys(keyFile ?? keys)
        try directory(keys.deletingLastPathComponent())
        try directory(firmware.deletingLastPathComponent())
        if let zip = firmwareZip {
            try LobbyGate.regularFile(zip)
            let stage = root.appendingPathComponent("Firmware-" + UUID().uuidString)
            try directory(stage)
            // Only a new, uniquely named scratch directory can be removed on a rejected import.
            var scratch = true
            defer { if scratch { try? fm.removeItem(at: stage) } }
            guard zip.pathExtension.lowercased() == "zip", importFirmware(zip.path, stage.path) >= 2 else {
                throw LobbyError("Smash Couch couldn’t read that ZIP file. Please pick the original Switch firmware ZIP.")
            }
            try checkFirmware(stage)
            if fm.fileExists(atPath: firmware.path) {
                try LobbyGate.rejectSymlinks(firmware)
                guard renamex_np(stage.path, firmware.path, UInt32(RENAME_SWAP)) == 0 else {
                    throw LobbyError("Smash Couch couldn’t update the Switch firmware. Your previous setup is still in place.")
                }
            } else { try fm.moveItem(at: stage, to: firmware) }
            scratch = false
        }
        try checkFirmware(firmware)
        if keyFile != nil { try keyData.write(to: keys, options: .atomic) }
        if gameFile != nil { try JSONEncoder().encode(selected.path).write(to: selection, options: .atomic) }
        _ = try validate()
    }
}
