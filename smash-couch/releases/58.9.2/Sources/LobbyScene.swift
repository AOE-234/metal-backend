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

    /// Glyph style: other pads report Xbox positions, so they get Xbox glyphs.
    var glyphs: ControllerFamily { self == .generic ? .xbox : self }

    /// The View button (PadSample bit 15) as printed: Create on a DualSense, − on Nintendo pads.
    var viewName: String {
        switch self {
        case .playstation: return "Create"
        case .nintendo: return "−"
        default: return "View"
        }
    }

    /// The View button's name on one controller: a DualShock 4 prints Share; a lone right Joy-Con (original or
    /// Switch 2) has no −, so Home is its View button; a lone Joy-Con 2 (L) uses Capture (JoyCon2Grip).
    static func viewName(family: ControllerFamily, controller name: String?) -> String {
        if family == .playstation, name?.lowercased().contains("dualshock") == true { return "Share" }
        switch name?.lowercased() {
        case "joy-con (r)", "joy-con 2 (r)", "gamecube controller": return "Home"
        case "joy-con 2 (l)": return "Capture"
        default: return family.viewName
        }
    }

    /// The Menu button's name on one controller: a lone Joy-Con 2 (L) has no +, so − is its Menu button; a
    /// GameCube controller's is its START button.
    static func menuName(family: ControllerFamily, controller name: String?) -> String {
        switch name?.lowercased() {
        case "joy-con 2 (l)": return "−"
        case "gamecube controller": return "Start"
        default: return family.menuName
        }
    }

    /// Whether the card can name this controller's Start and Leave buttons. A lone original Joy-Con (L) has no +
    /// and its GameController names were never checked on hardware, so its card names none rather than guess.
    static func knowsLobbyButtons(controller name: String?) -> Bool {
        name?.lowercased() != "joy-con (l)"
    }

    /// The Menu button (PadSample bit 16) as printed.
    var menuName: String {
        switch self {
        case .xbox: return "Menu"
        case .playstation: return "Options"
        case .nintendo: return "+"
        case .generic: return "Menu"
        }
    }

    /// The button printed A (the cross on PlayStation): bottom, but right on Nintendo pads.
    /// Any face button joins; this is the one the lobby tells people to press.
    var joinButton: FaceButton { self == .nintendo ? .right : .bottom }

    var joinLabel: String { self == .playstation ? "✕" : "A" }

    var displayName: String {
        switch self {
        case .xbox: return "Xbox"
        case .playstation: return "PlayStation"
        case .nintendo: return "Nintendo"
        case .generic: return "Controller"
        }
    }
}

extension PadLayout {
    /// GameController names face buttons by position (Xbox layout: A = bottom). A Nintendo pad whose "A"
    /// element shows the A glyph is reported by label (A = right), so it gets swapped.
    static func reportsNintendoLabels(name: String, buttonASymbol: String) -> Bool {
        ControllerFamily.from(name: name) == .nintendo && buttonASymbol.hasPrefix("a.")
    }

    /// The layout of one GameController pad: positional unless it is a Nintendo pad named by printed letter;
    /// then upright label order, or sideways for a lone original Joy-Con (R) (PadLayout.nintendo).
    static func forController(category: String, name: String, buttonASymbol: String) -> PadLayout {
        reportsNintendoLabels(name: name, buttonASymbol: buttonASymbol) ? nintendo(category: category) : .positional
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
    let family: ControllerFamily?
    let activity: Bool
    /// Physical face positions held right now (south, east, west, north), lobby only.
    var pressedFaces: [Int] = []
    /// An open spot beyond the profiles the running game launched with: it opens again after the game.
    var nextGameOnly = false
    /// The controller's charge, 0...1, when GameController knows it; nil shows nothing.
    var battery: Float? = nil
    /// Plugged in (charging or full).
    var charging = false
    /// The name the Start and Leave hints use when it differs from the controller's own (a lone Joy-Con (R) held
    /// sideways under another Bluetooth name); nil means controllerName.
    var buttonsName: String? = nil
}

/// A connected controller that has not joined yet.
struct WaitingControllerScene: Identifiable {
    let id: UUID
    let name: String
    let family: ControllerFamily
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
    /// The model's opening message. The call to action already says it, so the status line stays empty.
    static let welcome = "Turn on a controller and press A to join. Everyone can join at once. Press Menu to start."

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

    var guideFamily: ControllerFamily {
        slots.first(where: { $0.family != nil })?.family ?? waiting.first?.family ?? .xbox
    }

    /// The controller whose button names the prompts use (a DualShock 4 prints Share, not Create).
    var guideName: String? {
        slots.first(where: { $0.family != nil })?.controllerName ?? waiting.first?.name
    }

    var joinedCount: Int { slots.filter { $0.phase == .ready || $0.phase == .releasing }.count }

    var step: LobbyStep {
        if running { return .playing }
        if canLaunch { return .start }
        return connectedCount == 0 ? .connect : .join
    }

    var showsMessage: Bool { !message.isEmpty && message != Self.welcome }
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

/// Shield (ZL/ZR) and grab (L/R) as each family prints them.
enum ShoulderNames {
    static func triggers(_ family: ControllerFamily) -> (String, String) {
        family == .playstation ? ("L2", "R2") : family == .nintendo ? ("ZL", "ZR") : ("LT", "RT")
    }

    static func bumpers(_ family: ControllerFamily) -> (String, String) {
        family == .playstation ? ("L1", "R1") : family == .nintendo ? ("L", "R") : ("LB", "RB")
    }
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
