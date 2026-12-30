import Foundation
import Darwin

struct NativePreviewSessionLease: Codable, Equatable {
    let schemaVersion: Int
    let sessionID: String
    let launcherPID: Int32
    let claimedAtUTC: String
    var childPID: Int32?
}

enum NativePreviewSessionClaim {
    static let fileName = "native-metal-preview-active-session.json"

    // The durable O_EXCL file leases one active run. It is removed only after
    // the caller has proved child/config/receipt cleanup. A leftover or bad
    // record is never aged out or reclaimed here; only startup recovery
    // (NativeSessionRecovery) removes one, with the launcher lock free and no
    // Ryujinx running.
    static func acquire(in root: URL, sessionID: String,
                        at date: Date = Date()) throws -> NativePreviewSessionLease {
        let canonicalRoot = root.standardizedFileURL
        guard root.path == canonicalRoot.path,
              (try canonicalRoot.resourceValues(forKeys: [.isDirectoryKey])).isDirectory == true,
              let uuid = UUID(uuidString: sessionID), uuid.uuidString.lowercased() == sessionID else {
            throw InternalError("Native Metal active-session root or session ID is invalid")
        }

        try Durable.requireNoSymlinks(canonicalRoot)
        let lease = NativePreviewSessionLease(schemaVersion: 1, sessionID: sessionID,
            launcherPID: getpid(), claimedAtUTC: date.utcText, childPID: nil)
        do { try Durable.create(encoded(lease), at: canonicalRoot.appendingPathComponent(fileName)) }
        catch let error as InternalError where error.code == EEXIST {
            throw InternalError("A prior Native Metal session lease exists; inspect its receipt and child before recovery")
        }
        try Durable.syncFolder(canonicalRoot)
        return lease
    }

    // Record the exact child PID after Process.run. A failed update leaves the
    // lease fail-closed so no subsequent run can claim an unknown child.
    static func recordChildStarted(in root: URL, lease: NativePreviewSessionLease,
                                   childPID: Int32) throws -> NativePreviewSessionLease {
        guard childPID > 0 else { throw InternalError("Native Metal child PID is invalid") }
        let leaseURL = try ownedLeaseURL(root: root)
        let current = try readLease(at: leaseURL)
        guard current == lease, current.childPID == nil, current.launcherPID == getpid() else {
            throw InternalError("Native Metal session lease identity changed before child start")
        }

        var updated = current
        updated.childPID = childPID
        let fd = leaseURL.path.withCString { Darwin.open($0, O_WRONLY | O_NOFOLLOW) }
        guard fd >= 0 else { throw InternalError("Could not reopen the owned Native Metal session lease") }
        defer { Darwin.close(fd) }
        var info = stat()
        guard Darwin.fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else {
            throw InternalError("Native Metal session lease is not a regular file")
        }
        guard Darwin.ftruncate(fd, 0) == 0 else {
            throw InternalError("Could not update the Native Metal session child identity")
        }
        try Durable.write(encoded(updated), to: fd, name: fileName)
        try Durable.syncFolder(leaseURL.deletingLastPathComponent())
        return updated
    }

    // Called only after the caller has durably saved a final receipt and
    // verified that the child (if any) exited and the exact seed was restored.
    // The PID must match the recorded child; pre-child rollback passes nil.
    static func releaseAfterVerifiedCleanup(in root: URL, lease: NativePreviewSessionLease,
                                            exitedChildPID: Int32?) throws {
        let leaseURL = try ownedLeaseURL(root: root)
        let current = try readLease(at: leaseURL)
        guard current == lease, current.launcherPID == getpid(),
              current.childPID == exitedChildPID else {
            throw InternalError("Native Metal session lease does not match the verified cleanup identity")
        }
        let result = leaseURL.path.withCString { Darwin.unlink($0) }
        guard result == 0 else {
            throw InternalError("Could not release the completed Native Metal session lease")
        }
        try Durable.syncFolder(leaseURL.deletingLastPathComponent())
    }

    private static func ownedLeaseURL(root: URL) throws -> URL {
        let canonicalRoot = root.standardizedFileURL
        guard root.path == canonicalRoot.path,
              (try canonicalRoot.resourceValues(forKeys: [.isDirectoryKey])).isDirectory == true else {
            throw InternalError("Native Metal session root is not a canonical directory")
        }
        let leaseURL = canonicalRoot.appendingPathComponent(fileName)
        try Durable.requireRegularFile(leaseURL)
        return leaseURL
    }

    private static func readLease(at url: URL) throws -> NativePreviewSessionLease {
        let fd = url.path.withCString { Darwin.open($0, O_RDONLY | O_NOFOLLOW) }
        guard fd >= 0 else { throw InternalError("Could not read Native Metal active-session lease") }
        defer { Darwin.close(fd) }
        var info = stat()
        guard Darwin.fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              info.st_size > 0, info.st_size <= 4096 else {
            throw InternalError("Native Metal active-session lease is malformed")
        }
        var data = Data()
        while data.count < Int(info.st_size) {
            var buffer = [UInt8](repeating: 0, count: Int(info.st_size) - data.count)
            let count = buffer.withUnsafeMutableBytes { raw in
                Darwin.read(fd, raw.baseAddress, raw.count)
            }
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { throw InternalError("Could not finish reading Native Metal session identity") }
            data.append(contentsOf: buffer.prefix(count))
        }
        guard data.count == Int(info.st_size),
              let lease = try? JSONDecoder().decode(NativePreviewSessionLease.self, from: data),
              lease.schemaVersion == 1, lease.launcherPID > 0,
              UUID(uuidString: lease.sessionID)?.uuidString.lowercased() == lease.sessionID,
              lease.childPID.map({ $0 > 0 }) ?? true else {
            throw InternalError("Native Metal active-session lease contents are invalid")
        }
        return lease
    }

    private static func encoded(_ lease: NativePreviewSessionLease) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(lease) + Data([0x0a])
    }
}
