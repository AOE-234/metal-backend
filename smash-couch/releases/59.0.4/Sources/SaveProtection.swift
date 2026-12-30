import Foundation

/// None of these destinations lives in Lab. A missing working folder must
/// not take all the ways to resume with it. Profiles never share a rotation.
enum BackupGroup: String, CaseIterable {
    case start = "Before playing"
    case normal = "After playing"
    case interrupted = "After an interruption"

    var label: String {
        switch self {
        case .start: return "When you chose this save"
        case .normal: return "Safety backup"
        case .interrupted: return "After an unexpected stop"
        }
    }
}

enum BackupMoment: Equatable {
    case opening, closed, interrupted
}

enum BackupResult: Equatable {
    case current(URL)
    case written(URL, BackupGroup)
    var folder: URL {
        switch self {
        case .current(let url), .written(let url, _): return url
        }
    }
}

extension ProgressLibrary {
    var savedGames:URL { support.appendingPathComponent("Saved Games", isDirectory:true) }

    func destination(for profile:URL, group:BackupGroup) -> URL {
        savedGames.appendingPathComponent(profile.lastPathComponent, isDirectory:true)
            .appendingPathComponent(group.rawValue, isDirectory:true)
    }

    // A receipt by itself is never proof. Compare the backup on disk with
    // both its own receipt and the live inventory, including secondary files.
    func protectedCopy(for profile:URL, matching inventory:[String:String],
                       groups:[BackupGroup] = [.normal,.start,.interrupted]) throws -> URL? {
        for group in groups {
            let directory = destination(for:profile,group:group)
            guard try Files.exists(directory) else { continue }
            for folder in try Files.items(directory).reversed() where SaveBackup.managed(folder) {
                if SaveBackup.matches(folder,expected:inventory) { return folder }
                // An older identical version might be next to be retired.
                // Only the most recent version in each group can stand in.
                break
            }
        }
        return nil
    }

    @discardableResult
    func protect(_ profile:URL, at moment:BackupMoment, now:Date = Date(),
                 running:() -> Bool) throws -> BackupResult {
        func checkOwner() throws {
            guard !running(), try active()?.path == profile.path else { throw Files.changed }
        }
        try checkOwner()
        let paths = Files.saveDirectories + [Files.accounts]
        let data = profile.appendingPathComponent("Data")
        let inventory = try Files.inventory(data,include:paths)
        let eligible:[BackupGroup] = moment == .closed ? [.normal,.start] : [.normal,.start,.interrupted]
        if let match = try protectedCopy(for:profile,matching:inventory,groups:eligible) {
            try checkOwner()
            guard try Files.inventory(data,include:paths) == inventory else { throw Files.changed }
            return .current(match)
        }
        let group:BackupGroup
        switch moment {
        case .closed: group = .normal
        case .interrupted: group = .interrupted
        case .opening:
            // Catch up if the launcher was closed before its exit callback.
            // Keep that copy separate so a crash cannot evict a normal save.
            let original = profile.appendingPathComponent("Starting copy")
            group = SaveBackup.matches(original,expected:inventory) ? .start : .interrupted
        }
        let folder = destination(for:profile, group:group)
        let snapshot = try SaveBackup.snapshot(data:data,into:folder,now:now,makeUnique:true) { partial in
            let copy = try Files.inspect(partial,label:group.label)
            let source = try Files.inspect(data,label:"Current save")
            guard copy.identity == source.identity, copy.digest == source.digest,
                  try Files.inventory(partial,include:paths) == inventory,
                  try Files.inventory(data,include:paths) == inventory else { throw Files.changed }
            try checkOwner()
        }
        guard let published = snapshot else {throw Files.changed}
        return .written(published,group)
    }

    // Discovery must work even when Lab, the selection file and all other
    // working folders are gone. Only display finished, intact backup folders.
    func independentSaves() -> [SavedGame] {
        var saves:[SavedGame] = []
        for profile in (try? Files.items(savedGames)) ?? [] {
            let name = profile.lastPathComponent
            guard name.hasPrefix("Profile-"), UUID(uuidString:String(name.dropFirst(8))) != nil else { continue }
            for group in BackupGroup.allCases {
                let path = destination(for:profile,group:group)
                for item in (try? Files.items(path)) ?? [] where SaveBackup.managed(item) {
                    if let saved = try? Files.inspect(item,label:group.label) {saves.append(saved)}
                }
            }
        }
        return saves
    }
}

enum GameClose:Equatable {
    case normal, controller, memory, stalled, unexpected

    init(exited:Bool, status:Int32, stop:String?, controller:Bool, verifiedExit:Bool) {
        if stop == "sampledThreshold" { self = .memory }
        else if stop == "telemetryStale" {
            self = .stalled
        } else if !exited || status != 0 || stop != nil || !verifiedExit { self = .unexpected }
        else { self = controller ? .controller : .normal }
    }
    var moment:BackupMoment {
        switch self {
        case .normal,.controller: return .closed
        default: return .interrupted
        }
    }
    var saving:String {
        switch self {
        case .normal: return "Making a safety backup… Please wait a moment."
        case .controller: return "Back at controllers. Making a safety backup…"
        default: return "The game closed unexpectedly. Checking your saved game…"
        }
    }
    func message(_ result:BackupResult?, settingsNeedAttention:Bool) -> String {
        guard let result else {
            return "Smash Couch couldn’t check your new backup. Earlier backups are still in place. Check free space and reopen Smash Couch."
        }
        if settingsNeedAttention {
            return "Your backup is ready. Your game settings need a check. Quit Smash Couch and open it again before playing."
        }
        let intro:String
        switch self {
        case .normal: intro = "Game closed normally."
        case .controller: intro = "Back at controllers."
        case .memory: intro = "The game used too much memory and closed."
        case .stalled: intro = "The game stopped responding."
        case .unexpected: intro = "The game closed unexpectedly."
        }
        let detail:String
        switch result {
        case .current: detail = "Your backup is up to date."
        case .written: detail = moment == .closed ? "Your safety backup is ready." : "We backed up what the game had saved."
        }
        return intro+" "+detail+(moment == .closed ? " Press Start to play again." : " Unsaved play may be missing.")
    }

    static let wait = "Please wait while Smash Couch finishes your safety backup."
    static let beforePlayFailure = "Smash Couch couldn’t back up your save. Check your Mac’s free space, then reopen Smash Couch."
}

/// A close request in the lobby waits for the player to stop, its settings to
/// settle and a verified backup. A controller return alone keeps the lobby open.
struct CloseIntent {
    private var leaving = false
    private var requested = false
    private(set) var controller = false

    mutating func leaveAfterBackup() { leaving = true }
    mutating func askGame(fromController:Bool) -> Bool {
        guard !requested else { return false }
        if fromController { leaving = false }  // coming back to the lobby replaces an earlier wish to quit
        controller = fromController
        requested = true
        return true
    }
    mutating func cancelRequest() { self = CloseIntent() }
    /// The game is slow to close: it may be asked again, and a wish to quit Smash Couch still stands.
    mutating func retryAllowed() { requested = false }
    mutating func complete(verified:Bool) -> Bool {
        let leave = leaving && verified
        self = CloseIntent()
        return leave
    }
}
