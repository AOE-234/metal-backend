import Foundation
import Darwin

/// What the launcher found at startup, before the gate check, about a session whose launcher died.
enum NativeSessionRecoveryOutcome: Equatable {
    /// Nothing left over, or another launcher owns the private root (the lobby's own lock reports that).
    case clean
    /// A launcher that died mid-session left the prepared Config.json and/or its lease; both were put back.
    case recovered(configForm: String, leaseReleased: Bool)
    /// Leftover session state while a Ryujinx process still runs: that game has to close first.
    case gameStillOpen
    /// Leftover state that this launcher does not write: preserved untouched.
    case refused(String)
    /// Recovery started changing files and could not finish; the text says what was done.
    case incomplete(String)
}

enum NativeSessionRecovery {
    static let seedBackupName = "seed-config-backup.json"
    static let lockName = "launcher.lock"
    static let maxLeaseBytes = 4096

    /// A launcher that dies while its game runs (force quit, crash, power loss) never restores the private
    /// seed or releases its lease, and the gate then refuses every later start. Recovery runs only when this
    /// process takes the private root's launcher lock (held by every running lobby, released when its process
    /// dies) and no Ryujinx process runs. It only undoes what the launcher itself writes: Config.json must be
    /// the exact seed, the exact prepared bytes for one of capacities 1-8, or the emulator's own
    /// re-serialization of them (the forms finished(_:) restores), and the seed comes from the backup the
    /// launcher made, checked against the approved hash. The leftover config and lease are kept beside the
    /// receipts first, the game's absence and the config's bytes are checked again just before the first
    /// change, and nothing is written through a symlink. Anything else is preserved and refused, as before.
    static func run(root: URL, approvedSeedSHA256: String = LobbyGate.approvedSeedConfigSHA256,
                    emulatorRunning: () -> Bool, now: Date = Date()) -> NativeSessionRecoveryOutcome {
        do {
            return try recover(root: root, approvedSeedSHA256: approvedSeedSHA256.lowercased(),
                               emulatorRunning: emulatorRunning, now: now)
        } catch {
            return .refused(error.localizedDescription)
        }
    }

    private static func recover(root: URL, approvedSeedSHA256: String, emulatorRunning: () -> Bool,
                                now: Date) throws -> NativeSessionRecoveryOutcome {
        let root = root.standardizedFileURL
        // A missing or unusual root is the gate's to explain.
        guard let values = try? root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              values.isDirectory == true, values.isSymbolicLink != true else { return .clean }
        let lockFD = root.appendingPathComponent(lockName).path.withCString {
            Darwin.open($0, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0o600)
        }
        guard lockFD >= 0 else { return .clean }
        defer { Darwin.close(lockFD) }  // releases the lock; the lobby takes it again on its own descriptor
        guard flock(lockFD, LOCK_EX | LOCK_NB) == 0 else { return .clean }

        // Nothing is written through a symlink anywhere in these paths (the gate's policy, checked before any change).
        let dataURL = root.appendingPathComponent("Data")
        let configURL = dataURL.appendingPathComponent("Config.json")
        let backupURL = root.appendingPathComponent(seedBackupName)
        let leaseURL = root.appendingPathComponent(NativePreviewSessionClaim.fileName)
        let lease = try leftoverLease(leaseURL)
        guard kind(dataURL) == S_IFDIR, kind(configURL) == S_IFREG else {
            if lease == nil { return .clean }
            throw LobbyError("A session lease was left behind, but Data/Config.json is missing or not a regular file")
        }
        let peek = try Data(contentsOf: configURL)
        if LobbyGate.digest(data: peek) == approvedSeedSHA256 && lease == nil { return .clean }
        try requireNoSymlinks(configURL)
        try requireNoSymlinks(leaseURL)

        // The game must be gone before the config is read for the decision: a game still exiting may save its
        // settings, and that file is then what gets judged (and kept or refused), never an older snapshot.
        guard !emulatorRunning() else { return .gameStillOpen }
        let current = try Data(contentsOf: configURL)
        var form = "seed"
        var seed: Data?
        if LobbyGate.digest(data: current) != approvedSeedSHA256 {
            guard kind(backupURL) == S_IFREG else {
                throw LobbyError("Config.json is not the approved settings and \(seedBackupName) is missing")
            }
            try requireNoSymlinks(backupURL)
            let backup = try Data(contentsOf: backupURL)
            guard LobbyGate.digest(data: backup) == approvedSeedSHA256 else {
                throw LobbyError("\(seedBackupName) is not the approved settings file")
            }
            guard let written = launcherWrittenForm(current, seed: backup) else {
                throw LobbyError("Config.json differs from the approved settings and from every form Smash Couch writes")
            }
            form = written
            seed = backup
        }

        // Keep what was left over beside the receipts, durably, before changing anything.
        let stamp = ISO8601DateFormatter().string(from: now).replacingOccurrences(of: ":", with: "-")
        let record: [String: Any] = [
            "schema": "smash-couch-recovery-v1",
            "recoveredAtUTC": ISO8601DateFormatter().string(from: now),
            "configSHA256Before": LobbyGate.digest(data: current),
            "configForm": form,
            "lease": lease.map { String(decoding: $0, as: UTF8.self) } ?? NSNull(),
            "leaseBase64": lease.map { $0.base64EncodedString() } ?? NSNull(),  // exact bytes, even if not UTF-8
            "recoveringLauncherPID": Int(getpid()),
        ]
        let recordData = try JSONSerialization.data(withJSONObject: record, options: [.prettyPrinted, .sortedKeys])
        try writeNew(recordData, to: root.appendingPathComponent("recovered-session-\(stamp).json"))
        if seed != nil {
            try writeNew(current, to: root.appendingPathComponent("recovered-session-\(stamp)-Config.json"))
        }
        try syncDirectory(root)
        // Last look before the first change: still no game, and the config is still the bytes judged above.
        guard !emulatorRunning() else { return .gameStillOpen }
        guard try Data(contentsOf: configURL) == current else {
            throw LobbyError("Config.json changed while Smash Couch was checking it")
        }

        var done: [String] = []
        do {
            if let seed {
                try seed.write(to: configURL, options: .atomic)
                done.append("put the approved settings back in Data/Config.json")
                guard try Data(contentsOf: configURL) == seed else {
                    throw LobbyError("The approved settings could not be verified after putting them back")
                }
            }
            if lease != nil {
                guard leaseURL.path.withCString({ Darwin.unlink($0) }) == 0 else {
                    throw LobbyError("Could not remove the leftover session lease: \(String(cString: strerror(errno)))")
                }
                done.append("removed the leftover session lease")
            }
            try syncDirectory(dataURL)
            try syncDirectory(root)
        } catch {
            let changed = done.isEmpty ? "nothing was changed yet" : done.joined(separator: " and ")
            return .incomplete("\(error.localizedDescription) (\(changed); the leftover files are kept as recovered-session-\(stamp)*)")
        }
        return .recovered(configForm: form, leaseReleased: lease != nil)
    }

    /// The form a launcher wrote, if `current` is one: the exact prepared bytes for a capacity, or the
    /// emulator's re-serialization of them. Slot labels never reach Config.json, so the defaults stand in.
    static func launcherWrittenForm(_ current: Data, seed: Data) -> String? {
        let canonicalCurrent = try? NativeLobbyConfiguration.canonicalJSON(current)
        for capacity in 1...SlotBook.slotCount {
            guard let prepared = try? NativeLobbyConfiguration.prepare(seed: seed, capacity: capacity,
                                                                       labels: LobbyPreferences.defaults.labels)
            else { continue }
            if current == prepared { return "prepared_capacity_\(capacity)" }
            if let canonicalCurrent, let roundTrip = try? NativeLobbyConfiguration.expectedNativeRoundTrip(prepared),
               canonicalCurrent == roundTrip {
                return "native_roundtrip_capacity_\(capacity)"
            }
        }
        return nil
    }

    /// The leftover lease's bytes, or nil when there is none. A crash right after the exclusive create can
    /// leave it empty, so its contents are kept as evidence but not required to parse.
    private static func leftoverLease(_ url: URL) throws -> Data? {
        var info = stat()
        guard url.path.withCString({ Darwin.lstat($0, &info) }) == 0 else {
            if errno == ENOENT { return nil }
            throw LobbyError("Could not inspect the leftover session lease: \(String(cString: strerror(errno)))")
        }
        guard (info.st_mode & S_IFMT) == S_IFREG, info.st_size <= maxLeaseBytes else {
            throw LobbyError("The leftover session lease is not a small regular file")
        }
        return try Data(contentsOf: url)
    }

    /// The file type of `url` itself (S_IFREG, S_IFDIR, S_IFLNK, ...), or 0 when it can't be inspected.
    private static func kind(_ url: URL) -> mode_t {
        var info = stat()
        return url.path.withCString { Darwin.lstat($0, &info) } == 0 ? info.st_mode & S_IFMT : 0
    }

    /// Refuses a symlink at `url` or any directory above it (a missing final component is fine).
    private static func requireNoSymlinks(_ url: URL) throws {
        var path = url.standardizedFileURL.path
        while !path.isEmpty && path != "/" {
            var info = stat()
            if path.withCString({ Darwin.lstat($0, &info) }) == 0 && (info.st_mode & S_IFMT) == S_IFLNK {
                throw LobbyError("Symlink in a private root path: \(path)")
            }
            path = (path as NSString).deletingLastPathComponent
        }
    }

    /// Writes a new file (never over an existing one) and syncs it.
    private static func writeNew(_ data: Data, to url: URL) throws {
        let fd = url.path.withCString { Darwin.open($0, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600) }
        guard fd >= 0 else { throw LobbyError("Could not create \(url.lastPathComponent): \(String(cString: strerror(errno)))") }
        defer { Darwin.close(fd) }
        try data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let written = Darwin.write(fd, raw.baseAddress!.advanced(by: offset), raw.count - offset)
                if written < 0 && errno == EINTR { continue }
                guard written > 0 else { throw LobbyError("Could not write \(url.lastPathComponent)") }
                offset += written
            }
        }
        guard Darwin.fsync(fd) == 0 else { throw LobbyError("Could not sync \(url.lastPathComponent)") }
    }

    private static func syncDirectory(_ directory: URL) throws {
        let fd = directory.path.withCString { Darwin.open($0, O_RDONLY | O_DIRECTORY | O_NOFOLLOW) }
        guard fd >= 0 else { throw LobbyError("Could not open \(directory.lastPathComponent) to sync it") }
        defer { Darwin.close(fd) }
        guard Darwin.fsync(fd) == 0 else { throw LobbyError("Could not sync \(directory.lastPathComponent)") }
    }

    /// Any Ryujinx process at all, as the launch check counts them.
    static func emulatorRunning() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        process.arguments = ["-x", "Ryujinx"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        // Only pgrep's own "no match" (exit 1) counts as none running; any other result counts as running.
        do { try process.run(); process.waitUntilExit() } catch { return true }
        return !(process.terminationReason == .exit && process.terminationStatus == 1)
    }
}
