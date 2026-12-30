import Foundation
import Darwin

/// A check that failed inside the launcher. The text is for the session receipt and the log, never the lobby:
/// launch() shows its own plain message for anything that is not a LobbyError.
struct InternalError: LocalizedError {
    let errorDescription: String?
    /// The system's error number, when a system call failed.
    var code: Int32 = 0
    init(_ detail: String) { errorDescription = detail }
    /// The detail with the system's reason for the call that just failed.
    static func system(_ detail: @autoclosure () -> String) -> InternalError {
        let code = errno  // before anything else can change it
        var error = InternalError("\(detail()): \(String(cString: strerror(code)))")
        error.code = code
        return error
    }
}

/// The file steps the settings, receipt, session and recovery records share.
enum Durable {
    /// Refuses a symlink at `url` or any folder above it. A missing item is fine.
    static func requireNoSymlinks(_ url: URL) throws {
        var path = url.standardizedFileURL.path
        while !path.isEmpty && path != "/" {
            var info = stat()
            if lstat(path, &info) == 0 {
                guard info.st_mode & S_IFMT != S_IFLNK else { throw InternalError("Symlink in a private path: \(path)") }
            } else if errno != ENOENT {
                throw InternalError.system("Could not inspect \(path)")
            }
            path = (path as NSString).deletingLastPathComponent
        }
    }

    static func requireRegularFile(_ url: URL) throws {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink == false else {
            throw InternalError("Expected a regular file, not a shortcut: \(url.path)")
        }
    }

    /// Creates `url` (never over an existing item), writes and syncs it.
    static func create(_ data: Data, at url: URL) throws {
        let fd = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw InternalError.system("Could not create \(url.lastPathComponent)") }
        defer { close(fd) }
        try write(data, to: fd, name: url.lastPathComponent)
    }

    /// Writes everything to an open file and syncs it.
    static func write(_ data: Data, to fd: Int32, name: String) throws {
        try data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let written = Darwin.write(fd, raw.baseAddress! + offset, raw.count - offset)
                if written < 0 && errno == EINTR { continue }
                guard written > 0 else { throw InternalError.system("Could not write \(name)") }
                offset += written
            }
        }
        guard fsync(fd) == 0 else { throw InternalError.system("Could not sync \(name)") }
    }

    static func syncFolder(_ folder: URL) throws {
        let fd = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard fd >= 0 else { throw InternalError.system("Could not open \(folder.lastPathComponent) to sync it") }
        defer { close(fd) }
        guard fsync(fd) == 0 else { throw InternalError.system("Could not sync \(folder.lastPathComponent)") }
    }
}

extension Date {
    var utcText: String { ISO8601DateFormatter().string(from: self) }
    /// The same, for file names.
    var utcFileText: String { utcText.replacingOccurrences(of: ":", with: "-") }
}
