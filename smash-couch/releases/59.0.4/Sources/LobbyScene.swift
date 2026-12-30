import Foundation

// What the model hands the lobby view, and the lobby's pure rules: the one next step, button names per
// controller family, and the design canvas scale. No SwiftUI here, so the CPU self-test checks all of it;
// CouchDesign.swift draws it.

enum ControllerFamily: Equatable {
    case xbox, playstation, nintendo, generic

    static func from(name: String) -> ControllerFamily {
        let n = name.lowercased()
        if n.contains("xbox") { return .xbox }
        if n.contains("dualsense") || n.contains("dualshock") || n.contains("playstation") || n.contains("ps4") || n.contains("ps5") { return .playstation }
        if n.contains("pro controller") || n.contains("joy-con") || n.contains("nintendo") || n.contains("switch") { return .nintendo }
        return .generic
    }

    var displayName: String {
        switch self {
        case .xbox: return "Xbox"
        case .playstation: return "PlayStation"
        case .nintendo: return "Nintendo"
        case .generic: return "Controller"
        }
    }
}

/// How one button looks in a hint. The views only draw these; PadHints decides which.
enum ButtonGlyph: Equatable {
    /// An Xbox letter in its own colour, a PlayStation shape, a printed Nintendo letter, or a left Joy-Con's arrow
    /// as its player sees it: turned sideways, each arrow points outward.
    case xbox(FaceButton), shape(FaceButton), letter(String), arrow(FaceButton)
    /// A button whose print this launcher does not know.
    case blank
    /// A round button with an SF Symbol, or a pill with a printed word.
    case icon(String), pill(String)
}

/// What one controller's buttons are called, from its name. Every hint in the lobby asks this, so none can
/// forget that a single Joy-Con or a GameCube controller prints other buttons than its family. The positions
/// are the packet's (PadSample), so a hint always names the button that does the job in the game.
struct PadHints: Equatable {
    private enum Print { case xbox, playstation, nintendo, gamecube, leftJoyCon2, rightJoyCon, unknown }
    private let print: Print
    private let dualShock: Bool

    init(name: String) {
        // A product category (see tellingName) spells the same controllers with this in front.
        let n = name.lowercased().replacingOccurrences(of: "nintendo switch joy-con", with: "joy-con")
        dualShock = n.contains("dualshock")
        switch n {
        case "joy-con 2 (l)": print = .leftJoyCon2
        case "joy-con 2 (r)", "joy-con (r)": print = .rightJoyCon
        case "gamecube controller": print = .gamecube
        // A lone original Joy-Con (L) was never checked on hardware, so nothing is claimed about its buttons.
        case "joy-con (l)": print = .unknown
        default:
            switch ControllerFamily.from(name: name) {
            case .playstation: print = .playstation
            case .nintendo: print = .nintendo
            case .xbox, .generic: print = .xbox  // other pads report Xbox positions
            }
        }
    }

    var known: Bool { print != .unknown }

    func face(_ button: FaceButton) -> ButtonGlyph {
        switch print {
        case .xbox: return .xbox(button)
        case .playstation: return .shape(button)
        case .leftJoyCon2: return .arrow(button)
        case .unknown: return .blank
        case .nintendo, .gamecube:
            switch button { case .bottom: return .letter("B"); case .right: return .letter("A"); case .left: return .letter("Y"); case .top: return .letter("X") }
        case .rightJoyCon:  // sideways, rail on top (JoyCon2Grip.sidewaysRight)
            switch button { case .bottom: return .letter("A"); case .right: return .letter("X"); case .left: return .letter("B"); case .top: return .letter("Y") }
        }
    }

    /// The Menu button (packet bit 16), which starts the game.
    var start: ButtonGlyph? {
        switch print {
        case .xbox: return .icon("line.3.horizontal")
        case .playstation: return .pill("OPTIONS")
        case .nintendo, .rightJoyCon: return .icon("plus")
        case .gamecube: return .pill("START")
        case .leftJoyCon2: return .icon("minus")
        case .unknown: return nil
        }
    }

    /// The View button (packet bit 15), which leaves the lobby.
    var leave: ButtonGlyph? {
        switch print {
        case .xbox: return .icon("rectangle.on.rectangle")
        case .playstation: return .pill(dualShock ? "SHARE" : "CREATE")
        case .nintendo: return .icon("minus")
        case .gamecube, .rightJoyCon: return .icon("house.fill")
        case .leftJoyCon2: return .icon("circle.square")
        case .unknown: return nil
        }
    }

    /// Words beside Start and Leave where the icons alone are not on everyone's mind (Xbox).
    var startAndLeaveWords: (String, String)? { print == .xbox ? ("Menu", "View") : nil }

    /// Any face button joins; the lobby asks for the one printed A (the cross on PlayStation).
    var joinButton: FaceButton { print == .nintendo || print == .gamecube ? .right : .bottom }

    /// The join button in a sentence. A left Joy-Con has no A.
    var joinWord: String {
        switch print {
        case .playstation: return "✕"
        case .leftJoyCon2, .unknown: return "a main button"
        default: return "A"
        }
    }

    /// Shield (packet triggers) and grab (packet shoulders).
    var shield: (String, String) {
        switch print {
        case .xbox: return ("LT", "RT")
        case .playstation: return ("L2", "R2")
        case .leftJoyCon2: return ("L", "ZL")
        case .rightJoyCon: return ("R", "ZR")
        default: return ("ZL", "ZR")
        }
    }

    var grab: (String, String) {
        switch print {
        case .xbox: return ("LB", "RB")
        case .playstation: return ("L1", "R1")
        case .leftJoyCon2, .rightJoyCon: return ("SL", "SR")
        default: return ("L", "R")
        }
    }
}

extension ControllerFamily {
    /// The name that says what a macOS controller is: its product category, which stays the same when someone renames
    /// it in Bluetooth settings, or its own name when the category does not say.
    static func tellingName(_ name: String, category: String) -> String {
        from(name: category) != .generic ? category : name
    }
}

extension PadLayout {
    /// The layout of one GameController pad. GameController names face buttons by position (Xbox layout: A =
    /// bottom), but a Nintendo pad whose "A" element shows the A glyph is reported by printed letter (A = right):
    /// upright label order, or sideways for a lone original Joy-Con (R) (PadLayout.nintendo).
    static func forController(category: String, name: String, buttonASymbol: String) -> PadLayout {
        ControllerFamily.from(name: ControllerFamily.tellingName(name, category: category)) == .nintendo
            && buttonASymbol.hasPrefix("a.") ? nintendo(category: category) : .positional
    }
}

enum SlotPhase: Equatable {
    case open
    case releasing
    case ready
    case reserved
}

struct PlayerSlotScene: Identifiable {
    let id: Int
    let label: String
    let phase: SlotPhase
    let controllerName: String?
    let activity: Bool
    /// Physical face positions held right now (south, east, west, north), lobby only.
    var pressedFaces: [Int] = []
    /// An open spot beyond the profiles the running game launched with: it opens again after the game.
    var nextGameOnly = false
    /// The controller's charge, 0...1, when GameController knows it; nil shows nothing.
    var battery: Float? = nil
    /// Plugged in (charging or full).
    var charging = false
    /// This controller's buttons for every hint; nil on an empty spot.
    var hints: PadHints? = nil
}

/// A connected controller that has not joined yet.
struct WaitingControllerScene: Identifiable {
    let id: UUID
    let name: String
    let hints: PadHints
    /// Physical face positions held right now (south, east, west, north), lobby only.
    var pressedFaces: [Int] = []
    let active: Bool
}

/// The one next thing the lobby asks for.
enum LobbyStep: Equatable {
    /// No controller is connected: turn one on, or pair a new one.
    case connect
    /// Controllers are here but nobody has joined: press A.
    case join
    /// Someone joined: press Menu to start.
    case start
    /// The game runs: how to come back here.
    case playing
}

struct LobbyScene {
    /// Cards shown: four, or all eight once a fifth spot is needed.
    var visibleSlots: Int
    var slots: [PlayerSlotScene]
    var waiting: [WaitingControllerScene]
    var connectedCount: Int
    var message: String
    var running: Bool
    var canLaunch: Bool
    /// A press can join right now: always in the lobby; mid-game only while the game has a spot left.
    var joinsOpen = true

    /// The controller whose buttons the shared prompts name: the first joined one with known buttons, else the
    /// first waiting one, else Xbox.
    var guide: PadHints {
        let joined = slots.compactMap(\.hints)
        return joined.first(where: \.known) ?? joined.first ?? waiting.first?.hints ?? PadHints(name: "")
    }

    var joinedCount: Int { slots.filter { $0.phase == .ready || $0.phase == .releasing }.count }

    var step: LobbyStep {
        if running { return .playing }
        if canLaunch { return .start }
        return connectedCount == 0 ? .connect : .join
    }

}

struct LobbyActions {
    var launch: () -> Void = {}
    var identifySlot: (Int) -> Void = { _ in }
    var identifyController: (UUID) -> Void = { _ in }
    var setLabel: (String, Int) -> Void = { _, _ in }
    var removePlayer: (Int) -> Void = { _ in }
    var openBluetoothSettings: () -> Void = {}
}

/// The design canvas the lobby is laid out on (CouchDesign.swift), and how it scales to the window.
enum LobbyLayout {
    /// A window this size draws at scale 1; bigger windows (a TV, full screen) scale everything up.
    static let canvas = CGSize(width: 1280, height: 800)

    static func scale(for size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 1 }
        return min(max(min(size.width / canvas.width, size.height / canvas.height), 0.75), 3)
    }
}

extension PlayerSlotScene {
    /// The battery glyph (SF Symbol) for a known charge.
    static func batterySymbol(level: Float, charging: Bool) -> String {
        if charging { return "battery.100.bolt" }
        switch level {
        case 0.88...: return "battery.100"
        case 0.63...: return "battery.75"
        case 0.38...: return "battery.50"
        case 0.13...: return "battery.25"
        default: return "battery.0"
        }
    }
}

enum FaceButton {
    case bottom, right, left, top

    /// Physical face order of PadSample.pressedFaces: south, east, west, north.
    static let positionOrder: [FaceButton] = [.bottom, .right, .left, .top]
}

func shortName(_ name: String) -> String {
    let n = name.lowercased()
    if n.contains("xbox") { return "Xbox Controller" }
    if n.contains("dualsense edge") { return "DualSense Edge" }
    if n.contains("dualsense") { return "DualSense" }
    if n.contains("dualshock") { return "DualShock 4" }
    if n.contains("pro controller") { return "Switch Pro Controller" }
    if n.contains("joy-con") { return "Joy-Con" }
    return name
}
