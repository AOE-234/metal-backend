import Foundation
import CryptoKit
import Darwin

/// Only the optional, app-generated translations live in this directory.
/// The player owns creation, validation, fallback and atomic writes. The
/// launcher checks the real paths before opting in and limits accumulation
/// between sessions. The original game cache and saved games are never targets.
enum ShaderReuse {
    static let directory = "local.smash.couch.translations.v1"
    static let identity = "Metal translation identity"
    enum Status: String, Error {
        case ready = "Extra graphics reuse is available."
        case path = "The graphics folder could not be checked."
        case permissions = "The graphics folder is unavailable."
        case identity = "The private graphics record could not be checked."
        case contents = "The extra graphics folder needs checking."
        case full = "The extra graphics folder is full."
    }

    struct Limits {
        let records: Int
        let bytes: Int
        static let player = Limits(records: 32_768, bytes: 256 * 1024 * 1024)
    }

    private static let largest = 2 * 1024 * 1024
    private static let flags = O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK

    // Each open is relative to a previously opened directory. Do not
    // resolve an alias, even if the last path component looks ordinary.
    private static func folder(_ path: String, optional: Bool = false) throws -> Int32 {
        guard path.hasPrefix("/"), path != "/" else { throw Status.path }
        var fd = open("/", flags | O_DIRECTORY)
        guard fd >= 0 else { throw Status.path }
        do {
            let parts = path.split(separator: "/")
            for (index, component) in parts.enumerated() {
                guard component != ".", component != ".." else { throw Status.path }
                let child = openat(fd, String(component), flags | O_DIRECTORY)
                if child < 0 {
                    if optional && index == parts.count - 1 && errno == ENOENT {
                        close(fd)
                        return -1
                    }
                    throw Status.path
                }
                close(fd)
                fd = child
                var s = stat()
                guard fstat(fd, &s) == 0, s.st_uid == getuid() || s.st_uid == 0 else { throw Status.path }
            }
            var s = stat()
            guard fstat(fd, &s) == 0, s.st_uid == getuid(), s.st_mode & 0o022 == 0,
                  faccessat(fd, ".", R_OK | W_OK | X_OK, 0) == 0 else { throw Status.permissions }
            return fd
        } catch {
            close(fd)
            throw error
        }
    }

    private static func entry(_ dir: Int32, _ name: String) throws -> stat? {
        var s = stat()
        if fstatat(dir, name, &s, AT_SYMLINK_NOFOLLOW) != 0 {
            if errno == ENOENT { return nil }
            throw Status.contents
        }
        guard s.st_mode & S_IFMT == S_IFREG, s.st_nlink == 1, s.st_uid == getuid(),
              s.st_mode & 0o077 == 0, s.st_size >= 0 else { throw Status.contents }
        return s
    }

    private static func bytes(_ dir: Int32, _ name: String, _ expected: stat) throws -> Data {
        let fd = openat(dir, name, flags)
        guard fd >= 0 else { throw Status.contents }
        defer { close(fd) }
        var s = stat()
        guard fstat(fd, &s) == 0, s.st_ino == expected.st_ino, s.st_dev == expected.st_dev,
              s.st_nlink == 1, s.st_mode & S_IFMT == S_IFREG, s.st_size == expected.st_size,
              s.st_size > 0, s.st_size <= largest else { throw Status.contents }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
        guard let data = try file.read(upToCount: Int(s.st_size) + 1),
              data.count == Int(s.st_size) else { throw Status.contents }
        return data
    }

    private struct Item {
        let name: String
        let info: stat
        var size: Int { max(4096, Int(info.st_size)) }
        var lastUse: Int { max(info.st_atimespec.tv_sec, info.st_mtimespec.tv_sec) }
    }

    private static func records(_ dir: Int32, _ limit: Limits) throws -> [Item] {
        let copy = dup(dir)
        guard copy >= 0 else { throw Status.contents }
        guard let stream = fdopendir(copy) else { close(copy); throw Status.contents }
        defer { closedir(stream) }
        var items = [Item]()
        while true {
            errno = 0
            guard let ent = readdir(stream) else {
                if errno != 0 { throw Status.contents }
                break
            }
            let count = Int(ent.pointee.d_namlen)
            let name = withUnsafeBytes(of: &ent.pointee.d_name) {
                String(decoding: $0.prefix(count), as: UTF8.self)
            }
            if name == "." || name == ".." || name == ".DS_Store" { continue }
            if !name.lowercased().hasSuffix(".mslcache") { continue }
            guard name.utf8.count == 73, name.hasSuffix(".mslcache"),
                  name.utf8.prefix(64).allSatisfy({ (48...57).contains($0) || (65...70).contains($0) }),
                  let s = try entry(dir, name), s.st_size <= largest else { throw Status.contents }
            guard items.count < limit.records else { throw Status.full }
            items.append(Item(name: name, info: s))
        }
        return items
    }

    // The signed player uses a 32-byte authentication tag followed by its
    // 32-byte address and the encoded output. Only retire our own verified
    // derived records, at capacity. Never follow a link or clear a folder.
    private static func retire(_ item: Item, in dir: Int32, key: SymmetricKey) throws {
        let raw = try bytes(dir, item.name, item.info)
        guard raw.count > 68,
              raw[32..<64].map({ String(format: "%02X", $0) }).joined() + ".mslcache" == item.name,
              HMAC<SHA256>.isValidAuthenticationCode(raw.prefix(32), authenticating: raw.dropFirst(32), using: key),
              let current = try entry(dir, item.name), current.st_ino == item.info.st_ino,
              current.st_dev == item.info.st_dev, current.st_size == item.info.st_size,
              current.st_mtimespec.tv_sec == item.info.st_mtimespec.tv_sec,
              current.st_mtimespec.tv_nsec == item.info.st_mtimespec.tv_nsec else { throw Status.contents }
        guard unlinkat(dir, item.name, 0) == 0 else { throw Status.full }
    }

    static func check(home: URL, environment: [String:String], privateData: URL,
                      maintain: Bool, limits: Limits = .player) -> Status {
        let profile = privateData.deletingLastPathComponent()
        let library = home.appendingPathComponent("Library")
        let support = library.appendingPathComponent("Application Support/Smash Couch")
        let caches = library.appendingPathComponent("Caches")
        guard home.isFileURL, privateData.isFileURL, home.standardizedFileURL.path == home.path,
              privateData.standardizedFileURL.path == privateData.path,
              privateData.lastPathComponent == "Data", profile.lastPathComponent.hasPrefix("Profile-"),
              UUID(uuidString: String(profile.lastPathComponent.dropFirst(8))) != nil,
              profile.deletingLastPathComponent().path == support.appendingPathComponent("Lab/KeepProgress59").path,
              [environment["HOME"], environment["CFFIXED_USER_HOME"]].compactMap({ $0 }).allSatisfy({ $0 == home.path })
        else { return .path }
        do {
            for path in [home.path, library.path, support.deletingLastPathComponent().path, caches.path] {
                close(try folder(path))
            }
            let app = try folder(support.path)
            defer { close(app) }
            let id = try entry(app, identity)
            if let value = id {
                guard value.st_size == 32, value.st_mode & 0o400 != 0 else { return .identity }
            }
            let dir = try folder(caches.appendingPathComponent(directory).path, optional: true)
            if dir < 0 { return .ready }
            defer { close(dir) }
            let files = try records(dir, limits)
            var remaining = files.count
            var total = files.reduce(0) { $0 + $1.size }
            // Leave room for the biggest possible new entry. A normal start
            // below the high-water mark only inspects names and metadata.
            guard remaining >= limits.records || total > limits.bytes - min(largest, limits.bytes / 16)
                else { return .ready }
            guard maintain, let value = id else { return .full }
            let key = SymmetricKey(data: try bytes(app, identity, value))
            for item in files.sorted(by: { $0.lastUse < $1.lastUse }) {
                if remaining <= limits.records * 15 / 16 && total <= limits.bytes * 15 / 16 { break }
                try retire(item, in: dir, key: key)
                remaining -= 1
                total -= item.size
            }
            return .ready
        } catch let reason as Status { return reason }
        catch { return .contents }
    }
}
