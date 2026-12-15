import Foundation

/// A copy of the game's saves after every normal game exit (58.9.2): the Smash save, its metadata, the system
/// save index and the user accounts, the same four folders as the full backup of 2026-10-16
/// (Lab/launcher-backups/saves-full-20261016T042151Z). The newest `keep` copies are kept. Only folders named
/// `auto-<UTC stamp>` inside `saves-auto` are ever removed; nothing else in launcher-backups is touched.
enum SaveBackup {
    /// Paths relative to the game's Data folder.
    static let folders = ["bis/user/save", "bis/user/saveMeta", "bis/system/save", "system"]
    static let keep = 10
    static let prefix = "auto-"

    static let readme = """
    Automatic copies of the Smash saves, made by Smash Couch each time a game closes normally (since 58.9.2).
    Each auto-<date>T<time>Z folder (UTC time) holds the Smash save (bis/user/save), its metadata
    (bis/user/saveMeta), the system save index (bis/system/save) and the user accounts (system). The newest 10
    are kept; older ones are removed automatically.
    To restore one: quit Smash Couch; in Lab/Portable59/Data rename each of those
    four folders aside (add .before-restore to its name), then copy the four folders from the chosen backup to
    the same places. Keep your prod.keys file in system. Backups exclude keys.

    """

    /// Lab/launcher-backups/saves-auto, beside the other launcher backups.
    static func destination(lab: URL) -> URL {
        lab.appendingPathComponent("launcher-backups/saves-auto", isDirectory: true)
    }

    /// Copies the save folders into a new `auto-<stamp>` folder (built under a hidden name, then renamed, so a
    /// failed copy never looks complete), then removes the oldest automatic copies beyond `keep`.
    @discardableResult
    static func snapshot(data: URL, into destination: URL, now: Date = Date(), keep: Int = keep) throws -> URL? {
        let files = FileManager.default
        try files.createDirectory(at: destination, withIntermediateDirectories: true)
        let readmeURL = destination.appendingPathComponent("README.txt")
        if !files.fileExists(atPath: readmeURL.path) { try Data(readme.utf8).write(to: readmeURL, options: .atomic) }
        let name = prefix + stamp(now)
        let complete = destination.appendingPathComponent(name, isDirectory: true)
        guard !files.fileExists(atPath: complete.path) else { return nil }  // a second exit within the same second
        let partial = destination.appendingPathComponent(".partial-" + name, isDirectory: true)
        try? files.removeItem(at: partial)
        do {
            var copied = 0
            for folder in folders {
                let source = data.appendingPathComponent(folder)
                guard files.fileExists(atPath: source.path) else { continue }
                let target = partial.appendingPathComponent(folder)
                try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                if folder == "system" {
                    try files.createDirectory(at: target, withIntermediateDirectories: false)
                    for item in try files.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) where item.pathExtension.lowercased() != "keys" {
                        try files.copyItem(at: item, to: target.appendingPathComponent(item.lastPathComponent))
                    }
                } else { try files.copyItem(at: source, to: target) }
                copied += 1
            }
            guard copied > 0 else { throw LobbyError("No save folders found under \(data.path)") }
            try files.moveItem(at: partial, to: complete)
        } catch {
            try? files.removeItem(at: partial)
            throw error
        }
        try prune(destination, keep: keep)
        return complete
    }

    /// Removes the oldest `auto-` folders beyond `keep` (stamps sort by time). Never anything else.
    static func prune(_ destination: URL, keep: Int) throws {
        let files = FileManager.default
        let automatic = try files.contentsOfDirectory(atPath: destination.path)
            .filter { $0.hasPrefix(prefix) && $0.count == prefix.count + 16 }
            .sorted()
        for name in automatic.dropLast(max(keep, 1)) {
            try files.removeItem(at: destination.appendingPathComponent(name, isDirectory: true))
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
