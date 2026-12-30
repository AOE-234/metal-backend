import Foundation

// Pure pieces of the lobby's feedback, kept free of AppKit, SwiftUI and GameController so the CPU self-test
// can check them: the player colours (cards and DualSense light bars), the "come back to the lobby" chord,
// and the synthesized UI tones.

/// The classic fighter-slot colours, P1 to P8: red, blue, yellow, green, orange, cyan, pink, purple. The lobby
/// cards and each controller's light (DualSense light bar) use the same values.
enum PlayerPalette {
    static let rgb: [(red: Double, green: Double, blue: Double)] = [
        (0.96, 0.24, 0.26), (0.20, 0.49, 0.98), (0.98, 0.77, 0.12), (0.20, 0.77, 0.40),
        (1.00, 0.56, 0.15), (0.12, 0.78, 0.87), (0.97, 0.41, 0.69), (0.61, 0.42, 0.97)]

    static func color(_ slot: Int) -> (red: Double, green: Double, blue: Double) {
        rgb[((slot % rgb.count) + rgb.count) % rgb.count]
    }

    /// The player's colour for a controller's light (DualSense light bar): same hue, brightest channel at full.
    static func light(_ slot: Int) -> (red: Double, green: Double, blue: Double) {
        let color = color(slot)
        let brightest = max(color.red, color.green, color.blue)
        guard brightest > 0 else { return color }
        return (color.red / brightest, color.green / brightest, color.blue / brightest)
    }

    /// GameController's player index for a spot (GCControllerPlayerIndex raw values): P1-P4 are 0-3 and light
    /// the controller's player lights; P5-P8, a spot left and no spot are -1 (unset, lights off).
    static func playerIndex(_ slot: Int?) -> Int {
        guard let slot, (0..<4).contains(slot) else { return -1 }
        return slot
    }
}

/// Hold Menu and View together on a joined controller for 2 seconds while a game runs, and the lobby asks the
/// game to quit exactly as ⌘Q does (the usual exit path then brings the lobby back). tick() feeds it the
/// samples it already took, once per poll; it never samples anything itself.
///
/// - Counts only while a game runs, and not in the first 5 s after the lobby saw it start: a hold that began
///   earlier counts from the end of those 5 s.
/// - Fires once per hold: after firing, nothing more until every joined controller has let go of the chord.
/// - Never fires while the game's exit or stop is already under way (`cleanupPending`).
struct ReturnChord {
    /// Bits 15 (View: Create on PlayStation, − on Nintendo) and 16 (Menu: Options, +) of PadSample.
    static let buttons: UInt32 = 1 << 15 | 1 << 16
    static let hold: TimeInterval = 2.0
    static let launchGrace: TimeInterval = 5.0

    private var runningSince: TimeInterval?
    /// When each joined controller was first seen holding the chord, this hold.
    private var heldSince: [UUID: TimeInterval] = [:]
    /// Set when the chord fires; cleared once nobody holds it.
    private var fired = false

    static func isHeld(_ sample: PadSample) -> Bool { sample.buttons & buttons == buttons }

    /// One poll: `joined` holds this poll's sample for each controller that has a spot, `now` is monotonic
    /// seconds. Returns true on the one poll a hold reaches 2 s.
    mutating func step(running: Bool, cleanupPending: Bool, joined: [UUID: PadSample], now: TimeInterval) -> Bool {
        guard running else {
            runningSince = nil
            heldSince = [:]
            fired = false
            return false
        }
        let since = runningSince ?? now
        runningSince = since
        let countFrom = since + Self.launchGrace
        var holding: [UUID: TimeInterval] = [:]
        for (id, sample) in joined where Self.isHeld(sample) { holding[id] = heldSince[id] ?? now }
        heldSince = holding
        guard !holding.isEmpty else {
            fired = false
            return false
        }
        guard !fired, !cleanupPending,
              holding.values.contains(where: { now - max($0, countFrom) >= Self.hold }) else { return false }
        fired = true
        return true
    }
}

/// The lobby's UI sounds, synthesized: soft sine notes with a little second harmonic, a 6 ms attack, a gentle
/// decay and a 12 ms fade to silence, so no sound clicks or lasts long. LobbySounds plays them (lobby only).
enum LobbyTone: CaseIterable {
    case join, leave, start

    static let sampleRate: Double = 44_100
    /// Loudest sample of any tone (full scale is 1.0): soft by design.
    static let peak: Float = 0.2

    /// (frequency Hz, start s, length s)
    var notes: [(frequency: Double, at: Double, length: Double)] {
        switch self {
        case .join: return [(783.99, 0, 0.11), (1174.66, 0.065, 0.17)]                    // G5 then D6: up
        case .leave: return [(880.00, 0, 0.11), (587.33, 0.065, 0.17)]                    // A5 then D5: down
        case .start: return [(523.25, 0, 0.12), (659.25, 0.07, 0.12), (783.99, 0.14, 0.12),
                             (1046.50, 0.21, 0.26)]                                       // C E G C
        }
    }

    var duration: Double { notes.map { $0.at + $0.length }.max() ?? 0 }

    /// Mono samples at `sampleRate`, peak exactly `peak`, silent at both ends.
    func samples() -> [Float] {
        let rate = Self.sampleRate
        let count = Int((duration * rate).rounded(.up))
        var out = [Float](repeating: 0, count: count)
        for note in notes {
            let start = Int(note.at * rate), length = Int(note.length * rate)
            let fade = 0.012 * rate
            for i in 0..<length where start + i < count {
                let t = Double(i) / rate
                let envelope = min(1, t / 0.006) * exp(-t * 14) * min(1, Double(length - 1 - i) / fade)
                let phase = 2 * Double.pi * note.frequency * t
                out[start + i] += Float((sin(phase) + 0.16 * sin(2 * phase)) * envelope)
            }
        }
        let loudest = out.reduce(Float(0)) { max($0, abs($1)) }
        guard loudest > 0 else { return out }
        return out.map { $0 * Self.peak / loudest }
    }
}
