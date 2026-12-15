import SwiftUI

// Console-style lobby: dark, cinematic and TV-first. Pure presentation: it renders a LobbyScene snapshot
// (LobbyScene.swift) and calls LobbyActions. All controller ownership, launch and cleanup logic stays in
// NativeLobbyModel; controllers drive the lobby (any face button joins, everyone at once; Menu starts; View
// leaves).
//
// Everything is laid out on a 1280×800 design canvas and scaled to the window (LobbyLayout.scale), so the same
// screen reads from the couch on a 4K TV and still fits the 1120×760 minimum window. The hero asks for one
// thing at a time (LobbyStep): turn on a controller, press A to join, press Menu to start, and while playing,
// how to come back. While a game runs nothing here animates or ticks: the backdrop, the call-to-action glow
// and the clock are paused or hidden, so the lobby behind the game only redraws when the scene itself changes.

// MARK: - Design tokens

enum Couch {
    /// The top of the backdrop; the window's title bar uses it too.
    static let backgroundRGB: (red: CGFloat, green: CGFloat, blue: CGFloat) = (0.047, 0.052, 0.086)
    static let backgroundTop = Color(red: backgroundRGB.red, green: backgroundRGB.green, blue: backgroundRGB.blue)
    static let backgroundBottom = Color(red: 0.020, green: 0.022, blue: 0.040)
    static let text = Color.white
    static let textSoft = Color.white.opacity(0.70)
    static let textFaint = Color.white.opacity(0.46)
    static let glass = Color.white.opacity(0.055)
    static let glassHigh = Color.white.opacity(0.10)
    static let rim = Color.white.opacity(0.13)
    static let flameA = Color(red: 1.00, green: 0.38, blue: 0.24)
    static let flameB = Color(red: 1.00, green: 0.64, blue: 0.24)
    static let flameC = Color(red: 0.92, green: 0.16, blue: 0.45)
    static let ready = Color(red: 0.32, green: 0.88, blue: 0.50)
    static let caution = Color(red: 1.00, green: 0.73, blue: 0.22)
    static let buttonTop = Color(red: 0.24, green: 0.25, blue: 0.30)
    static let buttonBottom = Color(red: 0.11, green: 0.12, blue: 0.15)
    static let darkInk = Color(red: 0.07, green: 0.08, blue: 0.11)

    // Classic fighter-slot colours: red, blue, yellow, green, orange, cyan, pink, purple (PlayerPalette).
    static let players: [Color] = PlayerPalette.rgb.map { Color(red: $0.red, green: $0.green, blue: $0.blue) }

    static func player(_ slot: Int) -> Color { players[slot % players.count] }

    /// `size` is already in window points (design size × scale).
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

private struct CouchScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

private struct CouchFixedTimeKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    /// Design-canvas points to window points (LobbyLayout.scale).
    var couchScale: CGFloat {
        get { self[CouchScaleKey.self] }
        set { self[CouchScaleKey.self] = newValue }
    }

    /// Previews only: one fixed moment for the drifting light and the glow, so a render repeats exactly.
    var couchFixedTime: Date? {
        get { self[CouchFixedTimeKey.self] }
        set { self[CouchFixedTimeKey.self] = newValue }
    }
}

// MARK: - Button glyphs

/// The rounded dark face every glyph sits on, like a physical button.
private struct ButtonFace<S: InsettableShape>: View {
    let shape: S
    let size: CGFloat

    var body: some View {
        shape.fill(LinearGradient(colors: [Couch.buttonTop, Couch.buttonBottom], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(Color.white.opacity(0.20), lineWidth: max(1, size * 0.045)))
            .shadow(color: .black.opacity(0.45), radius: size * 0.10, y: size * 0.06)
    }
}

/// One face button as the controller family prints it (size in window points).
struct FaceGlyph: View {
    let family: ControllerFamily
    let button: FaceButton
    var size: CGFloat = 26

    var body: some View {
        ZStack {
            ButtonFace(shape: Circle(), size: size)
            symbol
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder private var symbol: some View {
        switch family.glyphs {
        case .playstation:
            psShape
        case .nintendo:
            Text(nintendoLetter).font(Couch.font(size * 0.54, .bold)).foregroundStyle(.white)
        default:
            Text(xboxLetter.0).font(Couch.font(size * 0.54, .heavy)).foregroundStyle(xboxLetter.1)
        }
    }

    private var xboxLetter: (String, Color) {
        switch button {
        case .bottom: return ("A", Color(red: 0.47, green: 0.86, blue: 0.33))
        case .right: return ("B", Color(red: 1.00, green: 0.38, blue: 0.34))
        case .left: return ("X", Color(red: 0.38, green: 0.62, blue: 1.00))
        case .top: return ("Y", Color(red: 1.00, green: 0.83, blue: 0.27))
        }
    }

    private var nintendoLetter: String {
        switch button {
        case .bottom: return "B"
        case .right: return "A"
        case .left: return "Y"
        case .top: return "X"
        }
    }

    @ViewBuilder private var psShape: some View {
        let s = size * 0.42, line = max(1.5, size * 0.085)
        switch button {
        case .bottom:
            Image(systemName: "xmark").font(.system(size: s * 0.95, weight: .bold)).foregroundStyle(Color(red: 0.58, green: 0.73, blue: 1.0))
        case .right:
            Circle().stroke(Color(red: 1.0, green: 0.47, blue: 0.50), lineWidth: line).frame(width: s, height: s)
        case .left:
            RoundedRectangle(cornerRadius: size * 0.04).stroke(Color(red: 0.98, green: 0.58, blue: 0.87), lineWidth: line)
                .frame(width: s * 0.92, height: s * 0.92)
        case .top:
            Image(systemName: "triangle").font(.system(size: s * 0.95, weight: .bold)).foregroundStyle(Color(red: 0.42, green: 0.90, blue: 0.72))
        }
    }
}

/// A round system button (Menu, View, + and −) with an SF Symbol on it.
struct RoundGlyph: View {
    let symbol: String
    var size: CGFloat = 24

    var body: some View {
        ZStack {
            ButtonFace(shape: Circle(), size: size)
            Image(systemName: symbol).font(.system(size: size * 0.42, weight: .heavy)).foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

/// A pill button with its printed name (OPTIONS, CREATE, LB, ZR...).
struct PillGlyph: View {
    let text: String
    var height: CGFloat = 24

    var body: some View {
        Text(text)
            .font(Couch.font(height * 0.42, .heavy)).foregroundStyle(.white).lineLimit(1)
            .padding(.horizontal, height * 0.34)
            .frame(minWidth: height * 1.3, minHeight: height)
            .background(ButtonFace(shape: Capsule(), size: height))
            .fixedSize()
    }
}

/// The Menu button (starts the game): ≡ on Xbox and other pads, OPTIONS on PlayStation, + on Nintendo.
struct MenuGlyph: View {
    let family: ControllerFamily
    var controllerName: String? = nil
    var size: CGFloat = 24

    var body: some View {
        switch family.glyphs {
        case _ where ControllerFamily.menuName(family: family, controller: controllerName) == "Start":
            PillGlyph(text: "START", height: size)
        case .nintendo where ControllerFamily.menuName(family: family, controller: controllerName) == "−":
            RoundGlyph(symbol: "minus", size: size)
        case .playstation: PillGlyph(text: "OPTIONS", height: size)
        case .nintendo: RoundGlyph(symbol: "plus", size: size)
        default: RoundGlyph(symbol: "line.3.horizontal", size: size)
        }
    }
}

/// The View button (leaves the lobby): ⧉ on Xbox and other pads, CREATE (SHARE on a DualShock 4) on
/// PlayStation, − on Nintendo.
struct ViewGlyph: View {
    let family: ControllerFamily
    var controllerName: String? = nil
    var size: CGFloat = 24

    var body: some View {
        switch (family.glyphs, ControllerFamily.viewName(family: family, controller: controllerName)) {
        case (.playstation, let name): PillGlyph(text: name.uppercased(), height: size)
        case (_, "Home"): RoundGlyph(symbol: "house.fill", size: size)
        case (_, "Capture"): RoundGlyph(symbol: "circle.square", size: size)
        case (.nintendo, _): RoundGlyph(symbol: "minus", size: size)
        default: RoundGlyph(symbol: "rectangle.on.rectangle", size: size)
        }
    }
}

/// The four face buttons as they sit on the controller (top, left, right, bottom). A held button grows, lights
/// up and gets a ring in `tint`, so any press shows the controller is connected (lobby only).
struct FaceCluster: View {
    let family: ControllerFamily
    var pressed: [Int] = []
    var tint: Color = .white
    var size: CGFloat = 20
    /// The press spring; off while a game runs.
    var animated = true

    var body: some View {
        let step = size * 0.94
        ZStack {
            glyph(3).offset(y: -step)
            glyph(2).offset(x: -step)
            glyph(1).offset(x: step)
            glyph(0).offset(y: step)
        }
        .frame(width: size + 2 * step, height: size + 2 * step)
    }

    private func glyph(_ face: Int) -> some View {
        let held = pressed.contains(face)
        return FaceGlyph(family: family, button: FaceButton.positionOrder[face], size: size)
            .overlay(Circle().fill(Color.white.opacity(held ? 0.20 : 0)))
            .overlay(Circle().strokeBorder(tint, lineWidth: held ? max(2, size * 0.11) : 0).padding(-size * 0.15))
            .shadow(color: tint.opacity(held ? 0.85 : 0), radius: held ? size * 0.45 : 0)
            .scaleEffect(held ? 1.22 : 1)
            .animation(animated ? .spring(response: 0.18, dampingFraction: 0.6) : nil, value: held)
            .zIndex(held ? 1 : 0)
    }
}

/// Menu and View held together: "Hold ≡ Menu + ⧉ View". Names are added where the glyph is only an icon.
struct ChordGlyphs: View {
    let family: ControllerFamily
    var controllerName: String? = nil
    var size: CGFloat
    var textSize: CGFloat
    var color: Color = Couch.text

    var body: some View {
        let named = family.glyphs == .xbox
        HStack(spacing: size * 0.28) {
            MenuGlyph(family: family, controllerName: controllerName, size: size)
            if named { Text(family.menuName).font(Couch.font(textSize, .bold)).foregroundStyle(color) }
            Text("+").font(Couch.font(textSize, .heavy)).foregroundStyle(color.opacity(0.7))
            ViewGlyph(family: family, controllerName: controllerName, size: size)
            if named {
                Text(ControllerFamily.viewName(family: family, controller: controllerName))
                    .font(Couch.font(textSize, .bold)).foregroundStyle(color)
            }
        }
        .fixedSize()
    }
}

// MARK: - Lobby

struct CouchLobbyView: View {
    let scene: LobbyScene
    let actions: LobbyActions
    /// Previews: a fixed time for the clock, the drifting light and the glow, instead of now.
    let clock: Date?
    @State private var pairingHelp: Bool
    @Environment(\.controlActiveState) private var activeState

    init(scene: LobbyScene, actions: LobbyActions, showPairingHelp: Bool = false, clock: Date? = nil) {
        self.scene = scene
        self.actions = actions
        self.clock = clock
        _pairingHelp = State(initialValue: showPairingHelp)
    }

    /// Continuous motion (backdrop drift, call-to-action glow) only while the lobby is what people look at:
    /// never while a game runs, and paused while another app is in front.
    private var motion: Bool { !scene.running && activeState != .inactive }

    /// Springs for joins, leaves and step changes; none while a game runs.
    private var spring: Animation? { scene.running ? nil : .spring(response: 0.45, dampingFraction: 0.84) }

    var body: some View {
        GeometryReader { proxy in
            let s = LobbyLayout.scale(for: proxy.size)
            // The big two-line title only when the cards keep room for their full layout.
            let compactHero = scene.visibleSlots > 4 || scene.step == .connect || (!scene.waiting.isEmpty && scene.joinedCount > 0)
            ZStack {
                CouchBackdrop(motion: motion)
                VStack(spacing: 16 * s) {
                    TopBar(scene: scene, clock: clock, canPair: scene.step != .connect && !scene.running) { pairingHelp = true }
                    HeroSection(scene: scene, actions: actions, motion: motion, compact: compactHero)
                    if scene.step == .connect {
                        PairingPanel(openBluetoothSettings: actions.openBluetoothSettings)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    } else if !scene.waiting.isEmpty {
                        WaitingStrip(waiting: scene.waiting, joinsOpen: scene.joinsOpen, identify: actions.identifyController,
                                     animated: !scene.running, interactive: !scene.running)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    PlayerGrid(scene: scene, actions: actions)
                    BottomBar(scene: scene)
                }
                .padding(.horizontal, 44 * s).padding(.top, 14 * s).padding(.bottom, 16 * s)
                .frame(width: proxy.size.width, height: proxy.size.height)
                // Never over a running game: a game started from a controller while the help was open closes it.
                if pairingHelp && scene.step != .connect && !scene.running {
                    PairingSheet(openBluetoothSettings: actions.openBluetoothSettings) { pairingHelp = false }
                        .transition(.opacity)
                }
            }
            .environment(\.couchScale, s)
            .environment(\.couchFixedTime, clock)
            .animation(spring, value: scene.step)
            .animation(spring, value: scene.waiting.isEmpty)
            .animation(spring, value: scene.visibleSlots)
            .animation(scene.running ? nil : .easeOut(duration: 0.2), value: pairingHelp)
            .onChange(of: scene.running) { _, running in if running { pairingHelp = false } }
        }
        .frame(minWidth: 1120, minHeight: 760)
        .environment(\.colorScheme, .dark)
    }
}

/// Deep night-blue with slow drifting light, paused (a still frame) whenever `motion` is off.
struct CouchBackdrop: View {
    let motion: Bool
    @Environment(\.couchFixedTime) private var fixedTime

    var body: some View {
        ZStack {
            LinearGradient(colors: [Couch.backgroundTop, Couch.backgroundBottom], startPoint: .top, endPoint: .bottom)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !motion)) { context in
                AmbientLight(time: (fixedTime ?? context.date).timeIntervalSinceReferenceDate)
            }
            // Depth: darker edges, and the top edge meets the window's title bar in the plain background colour.
            RadialGradient(colors: [.clear, .black.opacity(0.5)], center: UnitPoint(x: 0.5, y: 0.42), startRadius: 300, endRadius: 1300)
            VStack(spacing: 0) {
                LinearGradient(colors: [Couch.backgroundTop, Couch.backgroundTop.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 70)
                Spacer(minLength: 0)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Three soft pools of light that drift very slowly (radial gradients: no blur filters, cheap to draw).
struct AmbientLight: View {
    let time: TimeInterval

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, r = max(w, h)
            let t = time
            ZStack {
                pool(Couch.flameA, 0.30, x: w * (0.80 + 0.05 * sin(t * 0.071)), y: h * (0.30 + 0.06 * cos(t * 0.053)), radius: r * 0.50)
                pool(Couch.flameC, 0.16, x: w * (0.56 + 0.07 * cos(t * 0.047)), y: h * (0.12 + 0.05 * sin(t * 0.061)), radius: r * 0.38)
                pool(Color(red: 0.22, green: 0.36, blue: 1.0), 0.20, x: w * (0.12 + 0.06 * sin(t * 0.043)), y: h * (0.86 + 0.05 * cos(t * 0.057)), radius: r * 0.55)
                pool(Color(red: 0.50, green: 0.30, blue: 0.95), 0.12, x: w * (0.42 + 0.08 * sin(t * 0.037)), y: h * (0.70 + 0.04 * cos(t * 0.067)), radius: r * 0.42)
            }
        }
    }

    private func pool(_ color: Color, _ opacity: Double, x: CGFloat, y: CGFloat, radius: CGFloat) -> some View {
        RadialGradient(colors: [color.opacity(opacity), color.opacity(opacity * 0.35), color.opacity(0)],
                       center: .center, startRadius: 0, endRadius: radius)
            .frame(width: radius * 2, height: radius * 2)
            .position(x: x, y: y)
    }
}

struct TopBar: View {
    let scene: LobbyScene
    let clock: Date?
    let canPair: Bool
    let pair: () -> Void
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(spacing: 14 * s) {
            LogoMark(cornerFraction: 0.26)
                .frame(width: 36 * s, height: 36 * s)
                .shadow(color: Couch.flameA.opacity(0.5), radius: 10 * s, y: 3 * s)
            Text("Smash Couch").font(Couch.font(21 * s, .heavy)).foregroundStyle(Couch.text)
            Spacer()
            if canPair {
                Button(action: pair) {
                    HStack(spacing: 7 * s) {
                        Image(systemName: "plus").font(.system(size: 12 * s, weight: .heavy))
                        Text("Pair a controller").font(Couch.font(14 * s, .semibold))
                    }
                    .foregroundStyle(Couch.textSoft)
                    .padding(.horizontal, 14 * s).frame(height: 34 * s)
                    .background(Capsule().fill(Couch.glass))
                    .overlay(Capsule().strokeBorder(Couch.rim))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("How to pair a new controller")
            }
            ControllersChip(count: scene.connectedCount)
            if !scene.running {
                // Hidden while a game runs: a ticking clock would redraw the lobby behind the game every minute.
                ClockLabel(fixed: clock)
            }
        }
        .frame(height: 44 * s)
    }
}

struct ControllersChip: View {
    let count: Int
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(spacing: 8 * s) {
            Circle().fill(count > 0 ? Couch.ready : Couch.textFaint).frame(width: 8 * s, height: 8 * s)
                .shadow(color: count > 0 ? Couch.ready.opacity(0.8) : .clear, radius: 4 * s)
            Image(systemName: "gamecontroller.fill").font(.system(size: 14 * s, weight: .semibold)).foregroundStyle(Couch.textSoft)
            Text("\(count)").font(Couch.font(15 * s, .bold)).foregroundStyle(Couch.text).monospacedDigit()
        }
        .padding(.horizontal, 14 * s).frame(height: 34 * s)
        .background(Capsule().fill(Couch.glass))
        .overlay(Capsule().strokeBorder(Couch.rim))
        .help(count == 1 ? "1 controller connected" : "\(count) controllers connected")
    }
}

struct ClockLabel: View {
    let fixed: Date?
    @Environment(\.couchScale) private var s

    var body: some View {
        if let fixed {
            label(fixed)
        } else {
            TimelineView(.everyMinute) { context in label(context.date) }
        }
    }

    private func label(_ date: Date) -> some View {
        Text(date, format: .dateTime.hour().minute())
            .font(Couch.font(20 * s, .semibold)).foregroundStyle(Couch.text).monospacedDigit()
            .padding(.leading, 6 * s)
    }
}

struct HeroSection: View {
    let scene: LobbyScene
    let actions: LobbyActions
    let motion: Bool
    let compact: Bool
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(alignment: .center, spacing: 24 * s) {
            VStack(alignment: .leading, spacing: (compact ? 10 : 12) * s) {
                Eyebrow(running: scene.running)
                Text(compact ? "Super Smash Bros. Ultimate" : "Super Smash Bros.\nUltimate")
                    .font(Couch.font((compact ? 40 : 52) * s, .black))
                    .lineSpacing(-8 * s)
                    .foregroundStyle(LinearGradient(colors: [.white, Color(red: 0.86, green: 0.87, blue: 0.93)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.45), radius: 14 * s, y: 5 * s)
                    .fixedSize(horizontal: false, vertical: true)
                if !compact {
                    HStack(spacing: 8 * s) {
                        HeroTag(text: "Up to 8 players")
                    }
                }
                CallToAction(scene: scene, launch: actions.launch, motion: motion, compact: compact)
                    .padding(.top, (compact ? 2 : 6) * s)
            }
            Spacer(minLength: 0)
            if scene.step == .start || scene.step == .playing {
                ControlsPanel(family: scene.guideFamily)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .frame(height: (compact ? 196 : 316) * s)
        .background(alignment: .trailing) {
            HeroArt(quiet: scene.step == .start || scene.step == .playing)
                .frame(width: 620 * s)
                .allowsHitTesting(false)
        }
    }
}

struct Eyebrow: View {
    let running: Bool
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(spacing: 8 * s) {
            if running {
                Circle().fill(Couch.ready).frame(width: 9 * s, height: 9 * s)
                    .shadow(color: Couch.ready.opacity(0.9), radius: 5 * s)
            }
            Text(running ? "NOW PLAYING" : "READY TO PLAY")
                .font(Couch.font(13 * s, .heavy)).kerning(2.6 * s)
                .foregroundStyle(running ? Couch.ready : Couch.flameB)
        }
    }
}

struct HeroTag: View {
    let text: String
    @Environment(\.couchScale) private var s

    var body: some View {
        Text(text.uppercased())
            .font(Couch.font(11 * s, .heavy)).kerning(1.2 * s).foregroundStyle(Couch.textSoft)
            .padding(.horizontal, 10 * s).frame(height: 24 * s)
            .background(Capsule().fill(Couch.glass))
            .overlay(Capsule().strokeBorder(Couch.rim))
    }
}

/// The one next action, as big as the title asks: turn on a controller, press A to join, press Menu to
/// start (also a button for the mouse), and while playing, the chord that comes back here.
struct CallToAction: View {
    let scene: LobbyScene
    let launch: () -> Void
    let motion: Bool
    let compact: Bool
    @Environment(\.couchScale) private var s

    private var family: ControllerFamily { scene.guideFamily.glyphs }
    private var height: CGFloat { (compact ? 54 : 62) * s }
    private var textSize: CGFloat { (compact ? 22 : 25) * s }
    private var glyph: CGFloat { (compact ? 36 : 42) * s }

    var body: some View {
        VStack(alignment: .leading, spacing: 10 * s) {
            Group {
                switch scene.step {
                case .connect: connect
                case .join: join
                case .start: start
                case .playing: playing
                }
            }
            .id(scene.step)
            .transition(.asymmetric(insertion: .scale(scale: 0.9, anchor: .leading).combined(with: .opacity),
                                    removal: .opacity))
            footnote
        }
    }

    private var connect: some View {
        HStack(spacing: 12 * s) {
            Image(systemName: "dot.radiowaves.left.and.right").font(.system(size: textSize * 0.85, weight: .bold))
                .foregroundStyle(Couch.flameB)
            Text("Turn on a controller").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.text)
        }
        .padding(.horizontal, 26 * s).frame(height: height)
        .background(Capsule().fill(Couch.glassHigh))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.5 * s))
        .overlay(BreathingRing(color: Couch.flameA, motion: motion))
    }

    private var join: some View {
        HStack(spacing: 12 * s) {
            Text("Press").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.text)
            FaceGlyph(family: family, button: family.joinButton, size: glyph)
            Text("to join").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.text)
        }
        .padding(.leading, 26 * s).padding(.trailing, 30 * s).frame(height: height)
        .background(Capsule().fill(Couch.glassHigh))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1.5 * s))
        .overlay(BreathingRing(color: Couch.flameA, motion: motion))
    }

    private var start: some View {
        Button(action: launch) {
            HStack(spacing: 12 * s) {
                Image(systemName: "play.fill").font(.system(size: textSize * 0.8, weight: .black)).foregroundStyle(Couch.flameA)
                Text("Press").font(Couch.font(textSize, .heavy))
                MenuGlyph(family: family, size: glyph)
                Text("to start").font(Couch.font(textSize, .heavy))
            }
            .foregroundStyle(Couch.darkInk)
            .padding(.leading, 24 * s).padding(.trailing, 30 * s).frame(height: height)
            .background(Capsule().fill(LinearGradient(colors: [.white, Color(red: 0.90, green: 0.91, blue: 0.95)],
                                                      startPoint: .top, endPoint: .bottom)))
            .shadow(color: Color.white.opacity(0.22), radius: 22 * s)
            .overlay(BreathingRing(color: .white, motion: motion))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!scene.canLaunch || scene.running)
        .help("Start the game")
    }

    private var playing: some View {
        HStack(spacing: 12 * s) {
            Text("Hold").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.text)
            ChordGlyphs(family: family, controllerName: scene.guideName, size: glyph * 0.9, textSize: textSize)
            Text("to come back here").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.text)
        }
        .padding(.horizontal, 26 * s).frame(height: height)
        .background(Capsule().fill(Couch.glassHigh))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1.5 * s))
    }

    @ViewBuilder private var footnote: some View {
        let size = 15 * s
        switch scene.step {
        case .connect:
            EmptyView()  // the pairing panel right below says the rest
        case .join:
            Text("Everyone can join at once").font(Couch.font(size, .medium)).foregroundStyle(Couch.textSoft)
        case .start:
            HStack(spacing: 8 * s) {
                Text("In the game, hold").font(Couch.font(size, .medium)).foregroundStyle(Couch.textSoft)
                ChordGlyphs(family: family, controllerName: scene.guideName, size: 22 * s, textSize: size, color: Couch.textSoft)
                Text("for 2 s to come back here").font(Couch.font(size, .medium)).foregroundStyle(Couch.textSoft)
            }
        case .playing:
            Text("Hold both for 2 seconds, or quit the game with ⌘Q.").font(Couch.font(size, .medium)).foregroundStyle(Couch.textSoft)
        }
    }
}

/// A soft ring that breathes around the call to action. A still ring whenever `motion` is off (a game runs).
struct BreathingRing: View {
    let color: Color
    let motion: Bool
    @Environment(\.couchScale) private var s
    @Environment(\.couchFixedTime) private var fixedTime

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !motion)) { context in
            let wave = motion ? (sin((fixedTime ?? context.date).timeIntervalSinceReferenceDate * 2.2) + 1) / 2 : 0.4
            Capsule()
                .strokeBorder(color.opacity(0.20 + 0.45 * wave), lineWidth: 2 * s)
                .padding(-(3 + 5 * wave) * s)
                .blur(radius: (1.5 + 3 * wave) * s)
        }
        .allowsHitTesting(false)
    }
}

/// Decoration only (no game artwork): the flash of a hit. Light rays from a bright core, orbit rings with the
/// four player colours on them, and speed streaks. `quiet` dims it behind the controls panel.
struct HeroArt: View {
    var quiet = false

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let center = CGPoint(x: w * 0.64, y: h * 0.5)
            ZStack {
                RadialGradient(colors: [Couch.flameA.opacity(0.40), Couch.flameC.opacity(0.13), .clear],
                               center: .center, startRadius: 0, endRadius: h * 1.0)
                    .frame(width: h * 2, height: h * 2).position(center)
                ForEach(0..<3, id: \.self) { ring in
                    let d = h * (0.92 + 0.40 * CGFloat(ring))
                    Circle().stroke(Color.white.opacity(0.075 - Double(ring) * 0.02), lineWidth: 1.2)
                        .frame(width: d, height: d).position(center)
                }
                // One spark per classic player colour, resting on the rings.
                ForEach(0..<4, id: \.self) { player in
                    let ring = h * (0.46 + 0.20 * CGFloat(player % 3))
                    let angle = [-2.35, -0.55, 0.62, 2.45][player]
                    Circle().fill(Couch.players[player])
                        .frame(width: h * 0.028, height: h * 0.028)
                        .shadow(color: Couch.players[player], radius: h * 0.03)
                        .position(x: center.x + ring * CGFloat(cos(angle)), y: center.y + ring * CGFloat(sin(angle)))
                }
                ForEach(0..<3, id: \.self) { streak in
                    Capsule()
                        .fill(LinearGradient(colors: [.clear, Couch.flameB.opacity(streak == 1 ? 0.6 : 0.3), .clear],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: h * (1.25 + 0.3 * CGFloat(streak % 2)), height: streak == 1 ? 4 : 2)
                        .rotationEffect(.degrees(-24))
                        .position(x: center.x + h * (-0.22 + 0.22 * CGFloat(streak)), y: center.y + h * (0.08 - 0.08 * CGFloat(streak)))
                }
                ImpactRays()
                    .fill(RadialGradient(colors: [Couch.flameB.opacity(0.95), Couch.flameA.opacity(0.55), Couch.flameC.opacity(0)],
                                         center: .center, startRadius: h * 0.04, endRadius: h * 0.42))
                    .frame(width: h * 0.86, height: h * 0.86)
                    .rotationEffect(.degrees(-6))
                    .position(center)
                Circle()
                    .fill(RadialGradient(colors: [.white, Color(red: 1, green: 0.85, blue: 0.55), Couch.flameA.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: h * 0.13))
                    .frame(width: h * 0.26, height: h * 0.26)
                    .position(center)
            }
            .opacity(quiet ? 0.55 : 1)
        }
    }
}

/// Thin tapered rays of uneven length from the centre.
struct ImpactRays: Shape {
    var count = 20

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let lengths: [CGFloat] = [1.00, 0.58, 0.82, 0.50, 0.94, 0.66, 0.88, 0.54, 0.98, 0.62, 0.78, 0.52, 0.92, 0.70, 0.84, 0.56, 0.96, 0.64, 0.80, 0.60]
        var path = Path()
        for ray in 0..<count {
            let angle = Double(ray) / Double(count) * 2 * .pi
            let half = ray.isMultiple(of: 2) ? 0.075 : 0.05
            let length = outer * lengths[ray % lengths.count], base = outer * 0.08
            path.move(to: CGPoint(x: center.x + base * CGFloat(cos(angle - half)), y: center.y + base * CGFloat(sin(angle - half))))
            path.addLine(to: CGPoint(x: center.x + length * CGFloat(cos(angle)), y: center.y + length * CGFloat(sin(angle))))
            path.addLine(to: CGPoint(x: center.x + base * CGFloat(cos(angle + half)), y: center.y + base * CGFloat(sin(angle + half))))
            path.closeSubpath()
        }
        return path
    }
}

/// Smash Ultimate's default controls, the only layout, in the family's own button names. Anyone who wants
/// other buttons changes them in Smash itself.
struct ControlsPanel: View {
    let family: ControllerFamily
    @Environment(\.couchScale) private var s

    private var glyphs: ControllerFamily { family.glyphs }

    var body: some View {
        VStack(alignment: .leading, spacing: 12 * s) {
            Text("SMASH CONTROLS").font(Couch.font(11 * s, .heavy)).kerning(2.2 * s).foregroundStyle(Couch.textFaint)
            HStack(alignment: .top, spacing: 16 * s) {
                item("Attack") { FaceGlyph(family: glyphs, button: .right, size: 30 * s) }
                item("Special") { FaceGlyph(family: glyphs, button: .bottom, size: 30 * s) }
                item("Jump") {
                    FaceGlyph(family: glyphs, button: .left, size: 30 * s)
                    FaceGlyph(family: glyphs, button: .top, size: 30 * s)
                }
                item("Shield") {
                    PillGlyph(text: ShoulderNames.triggers(glyphs).0, height: 26 * s)
                    PillGlyph(text: ShoulderNames.triggers(glyphs).1, height: 26 * s)
                }
                item("Grab") {
                    PillGlyph(text: ShoulderNames.bumpers(glyphs).0, height: 26 * s)
                    PillGlyph(text: ShoulderNames.bumpers(glyphs).1, height: 26 * s)
                }
            }
            VStack(alignment: .leading, spacing: 4 * s) {
                Text("Change them in Smash: Options → Controls")
                Text("Naming controls in Smash? Type the name on the Mac keyboard.")
            }
            .font(Couch.font(12 * s, .medium)).foregroundStyle(Couch.textFaint)
        }
        .padding(.horizontal, 20 * s).padding(.vertical, 16 * s)
        .background(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).fill(Color.black.opacity(0.42)))
        .overlay(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).strokeBorder(Couch.rim))
        .shadow(color: .black.opacity(0.35), radius: 20 * s, y: 8 * s)
        .fixedSize()
    }

    private func item<G: View>(_ title: String, @ViewBuilder glyphs: () -> G) -> some View {
        VStack(spacing: 7 * s) {
            HStack(spacing: 4 * s) { glyphs() }.frame(height: 32 * s)
            Text(title).font(Couch.font(13 * s, .bold)).foregroundStyle(Couch.textSoft)
        }
    }
}

/// Shown while no controller is connected: how to pair each kind (once per Mac), and a shortcut to Bluetooth
/// settings. Opening the pane changes nothing; pairing happens there.
struct PairingPanel: View {
    let openBluetoothSettings: () -> Void
    /// Off inside the sheet, which has its own surface.
    var surface = true
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(alignment: .top, spacing: 26 * s) {
            VStack(alignment: .leading, spacing: 9 * s) {
                Text("Pair a new controller").font(Couch.font(19 * s, .heavy)).foregroundStyle(Couch.text)
                Text("Paired before? Just turn it on. New? Pair it in Bluetooth settings, then click back on this window and press A.")
                    .font(Couch.font(13.5 * s, .medium)).foregroundStyle(Couch.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: openBluetoothSettings) {
                    HStack(spacing: 8 * s) {
                        Image(systemName: "gearshape.fill").font(.system(size: 13 * s, weight: .bold))
                        Text("Bluetooth Settings").font(Couch.font(14 * s, .bold))
                    }
                    .foregroundStyle(Couch.darkInk)
                    .padding(.horizontal, 16 * s).frame(height: 36 * s)
                    .background(Capsule().fill(Color.white))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain).fixedSize()
                .help("Open System Settings at Bluetooth to pair a controller")
                .padding(.top, 4 * s)
            }
            .frame(width: 270 * s, alignment: .leading)
            Grid(alignment: .topLeading, horizontalSpacing: 24 * s, verticalSpacing: 16 * s) {
                GridRow {
                    step(.xbox, "Xbox", "Hold the pair button on top about 3 s, until the logo flashes fast.")
                    step(.playstation, "PlayStation", "Hold PS and Create (PS4: Share, Access: Profile) until the light flashes.")
                    step(.nintendo, "Switch Pro", "Hold the small sync button on top until the lights run.")
                }
                GridRow {
                    step(.nintendo, "Joy-Con", "Hold the small sync button on the rail until the lights run. Two in the grip join as one controller.")
                    step(.nintendo, "Switch 2 controllers", "No Bluetooth settings: press the sync button and it shows up here. Two Joy-Con 2: press L on one and R on the other.")
                    controlsStep
                }
            }
        }
        .padding(surface ? 22 * s : 4 * s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24 * s, style: .continuous).fill(Color.black.opacity(surface ? 0.36 : 0)))
        .overlay(RoundedRectangle(cornerRadius: 24 * s, style: .continuous).strokeBorder(surface ? Couch.rim : .clear))
    }

    /// Join, start, leave and back here, the same on every controller (each card shows its own buttons).
    private var controlsStep: some View {
        VStack(alignment: .leading, spacing: 8 * s) {
            HStack(spacing: 9 * s) {
                Image(systemName: "gamecontroller.fill").font(.system(size: 17 * s, weight: .bold)).foregroundStyle(Couch.text)
                    .frame(width: 26 * s, height: 26 * s)
                Text("Then").font(Couch.font(15 * s, .bold)).foregroundStyle(Couch.text)
            }
            Text("Any face button joins. Each player's card shows their own Start and Leave buttons. In a game, hold those two together for 2 s to come back here.")
                .font(Couch.font(13.5 * s, .medium)).foregroundStyle(Couch.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(_ family: ControllerFamily, _ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8 * s) {
            HStack(spacing: 9 * s) {
                FaceGlyph(family: family, button: family.joinButton, size: 26 * s)
                Text(title).font(Couch.font(15 * s, .bold)).foregroundStyle(Couch.text)
            }
            Text(text).font(Couch.font(13.5 * s, .medium)).foregroundStyle(Couch.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Pairing help once controllers are already here (the top bar's "Pair a controller").
struct PairingSheet: View {
    let openBluetoothSettings: () -> Void
    let close: () -> Void
    @Environment(\.couchScale) private var s

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea().onTapGesture(perform: close)
            VStack(alignment: .trailing, spacing: 14 * s) {
                PairingPanel(openBluetoothSettings: openBluetoothSettings, surface: false)
                Button(action: close) {
                    Text("Done").font(Couch.font(15 * s, .bold)).foregroundStyle(Couch.text)
                        .padding(.horizontal, 22 * s).frame(height: 36 * s)
                        .background(Capsule().fill(Couch.glassHigh))
                        .overlay(Capsule().strokeBorder(Couch.rim))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
            .padding(26 * s)
            .background(RoundedRectangle(cornerRadius: 30 * s, style: .continuous).fill(Color(red: 0.075, green: 0.082, blue: 0.125)))
            .overlay(RoundedRectangle(cornerRadius: 30 * s, style: .continuous).strokeBorder(Couch.rim))
            .shadow(color: .black.opacity(0.6), radius: 40 * s, y: 16 * s)
            .padding(.horizontal, 60 * s)
        }
    }
}

/// Connected controllers that have not joined. Their face buttons light up when pressed, so each person can
/// see their controller is connected before joining; clicking a chip vibrates it.
struct WaitingStrip: View {
    let waiting: [WaitingControllerScene]
    let joinsOpen: Bool
    let identify: (UUID) -> Void
    var animated = true
    /// Clicking a chip vibrates it, only in the lobby: never while a game runs (the game owns the controllers).
    var interactive = true
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(spacing: 14 * s) {
            Text("NOT JOINED YET").font(Couch.font(11 * s, .heavy)).kerning(2 * s).foregroundStyle(Couch.textFaint).fixedSize()
            // Up to eight controllers can wait at once: drop the words before anything overflows.
            ViewThatFits(in: .horizontal) {
                chips(.detailed)
                chips(.named)
                chips(.glyphs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 56 * s)
    }

    private enum ChipStyle { case detailed, named, glyphs }

    private func chips(_ style: ChipStyle) -> some View {
        HStack(spacing: 10 * s) {
            ForEach(waiting) { pad in
                Button { identify(pad.id) } label: { chip(pad, style) }
                    .buttonStyle(.plain).disabled(!interactive).help(interactive ? "Vibrate this controller" : "")
            }
        }
    }

    private func chip(_ pad: WaitingControllerScene, _ style: ChipStyle) -> some View {
        let family = pad.family.glyphs
        return HStack(spacing: 9 * s) {
            FaceCluster(family: family, pressed: pad.pressedFaces, tint: Couch.flameB, size: 14 * s, animated: animated)
            if style != .glyphs {
                VStack(alignment: .leading, spacing: 1 * s) {
                    Text(shortName(pad.name)).font(Couch.font(14 * s, .bold)).foregroundStyle(Couch.text).lineLimit(1)
                    if style == .detailed {
                        Text(joinsOpen ? "Press \(family.joinLabel) to join" : "Joins next game")
                            .font(Couch.font(12 * s, .semibold)).foregroundStyle(Couch.textSoft)
                    }
                }
                .fixedSize()
            }
        }
        .padding(.leading, 7 * s).padding(.trailing, (style == .glyphs ? 7 : 16) * s).frame(height: 52 * s)
        .background(Capsule().fill(pad.active ? Couch.glassHigh : Couch.glass))
        .overlay(Capsule().strokeBorder(pad.active ? Couch.flameB.opacity(0.85) : Couch.rim, lineWidth: (pad.active ? 2 : 1) * s))
        .shadow(color: pad.active ? Couch.flameA.opacity(0.45) : .clear, radius: 12 * s)
        .scaleEffect(pad.active ? 1.04 : 1)
        .animation(animated ? .spring(response: 0.35, dampingFraction: 0.7) : nil, value: pad.active)
    }
}

struct PlayerGrid: View {
    let scene: LobbyScene
    let actions: LobbyActions
    @Environment(\.couchScale) private var s

    /// The open card the next join lands on, the only one that says "Press A to join". None while nobody is
    /// connected, while joins are closed, or while a disconnected player's spot is held (that card says how
    /// to take it, and the next join does).
    private var nextSpot: Int? {
        guard scene.step != .connect, scene.joinsOpen else { return nil }
        let spots = scene.slots.prefix(scene.visibleSlots).filter { !$0.nextGameOnly }
        guard !spots.contains(where: { $0.phase == .reserved }) else { return nil }
        return spots.first(where: { $0.phase == .open })?.id
    }

    var body: some View {
        let compact = scene.visibleSlots > 4
        let rows = compact ? 2 : 1
        let next = nextSpot
        VStack(spacing: 14 * s) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 16 * s) {
                    ForEach(scene.slots[(row * 4)..<min(row * 4 + 4, scene.slots.count)]) { slot in
                        PlayerCard(slot: slot, compact: compact, running: scene.running, guide: scene.guideFamily,
                                   isNext: slot.id == next, actions: actions)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}

struct PlayerCard: View {
    let slot: PlayerSlotScene
    let compact: Bool
    let running: Bool
    /// Glyphs for the join prompt on an empty spot.
    let guide: ControllerFamily
    /// The open spot the next join takes: the only empty card with a prompt.
    let isNext: Bool
    let actions: LobbyActions
    @Environment(\.couchScale) private var s
    @State private var label = ""
    @State private var editing = false
    @State private var hovering = false
    /// Counts joins seen in the lobby; each one plays the join flash once (never while a game runs).
    @State private var joinFlashes = 0

    private var color: Color { Couch.player(slot.id) }
    private var joined: Bool { slot.phase == .ready || slot.phase == .releasing }
    private var family: ControllerFamily { slot.family?.glyphs ?? .xbox }
    private var removable: Bool { !running && (slot.controllerName != nil || slot.phase == .reserved) }
    private var radius: CGFloat { (compact ? 20 : 26) * s }
    /// A name someone typed; the default "Controller N" stays hidden behind the controller's own name.
    private var customName: String? { slot.label == "Controller \(slot.id + 1)" ? nil : slot.label }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let unit = s  // the keyframe closure runs outside the view's body
        ZStack(alignment: .topLeading) {
            CardBackground(phase: slot.phase, color: color, number: slot.id + 1, compact: compact)
            if compact {
                compactContent
            } else {
                // A short window (a long status line, a waiting row) gets the compact layout, never a clipped card.
                ViewThatFits(in: .vertical) {
                    fullContent
                    compactContent
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(shape)
        .overlay(border(shape))
        .shadow(color: joined ? color.opacity(slot.activity ? 0.7 : 0.45) : .black.opacity(0.3),
                radius: (joined ? (slot.activity ? 30 : 22) : 12) * s, y: 8 * s)
        .scaleEffect(joined ? (slot.activity ? 1.02 : 1) : 0.97)
        .animation(running ? nil : .spring(response: 0.42, dampingFraction: 0.58), value: slot.phase)
        .animation(running ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: slot.activity)
        .keyframeAnimator(initialValue: JoinFlash(), trigger: joinFlashes) { content, flash in
            content
                .scaleEffect(flash.scale)
                .overlay(shape.strokeBorder(Color.white.opacity(flash.ring), lineWidth: 3 * unit).padding(-flash.spread * unit))
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.05, duration: 0.16)
                SpringKeyframe(1.0, duration: 0.5, spring: .bouncy)
            }
            KeyframeTrack(\.ring) {
                LinearKeyframe(0.9, duration: 0.06)
                LinearKeyframe(0, duration: 0.55)
            }
            KeyframeTrack(\.spread) {
                LinearKeyframe(0, duration: 0.06)
                LinearKeyframe(22, duration: 0.55)
            }
        }
        .onChange(of: joined) { _, nowJoined in
            if nowJoined && !running { joinFlashes += 1 }
        }
        .onHover { hovering = $0 }
        .onChange(of: running) { _, isRunning in
            if isRunning { editing = false }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("P\(slot.id + 1), \(headline), \(detail)")
    }

    // MARK: Full card (four players)

    private var fullContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8 * s) {
                Text("P\(slot.id + 1)").font(Couch.font(44 * s, .black))
                    .foregroundStyle(joined ? Color.white : color)
                    .shadow(color: .black.opacity(joined ? 0.25 : 0), radius: 6 * s, y: 2 * s)
                Spacer(minLength: 0)
                if let level = slot.battery { BatteryBadge(level: level, charging: slot.charging) }
            }
            if joined { StatusPill(releasing: slot.phase == .releasing).padding(.top, 2 * s) }
            Spacer(minLength: 8 * s)
            centerpiece.frame(maxWidth: .infinity)
            Spacer(minLength: 8 * s)
            footer
        }
        .padding(20 * s)
    }

    @ViewBuilder private var centerpiece: some View {
        switch slot.phase {
        case .ready, .releasing:
            // The player's face buttons, lit while held: "this card is my controller".
            FaceCluster(family: family, pressed: slot.pressedFaces, tint: .white, size: 34 * s, animated: !running)
                .background(Circle().fill(RadialGradient(colors: [Color.white.opacity(0.16), .clear], center: .center,
                                                         startRadius: 0, endRadius: 90 * s)).frame(width: 180 * s, height: 180 * s))
        case .reserved:
            VStack(spacing: 8 * s) {
                Image(systemName: "bolt.horizontal.circle").font(.system(size: 40 * s, weight: .medium)).foregroundStyle(color.opacity(0.9))
                Text(headline).font(Couch.font(20 * s, .bold)).foregroundStyle(Couch.text)
                Text(detail).font(Couch.font(13.5 * s, .medium)).foregroundStyle(Couch.textSoft).multilineTextAlignment(.center)
            }
        case .open:
            VStack(spacing: 14 * s) {
                EmptySeat(color: color, nextGame: slot.nextGameOnly, highlighted: isNext, size: 76 * s)
                if slot.nextGameOnly {
                    VStack(spacing: 4 * s) {
                        Text(headline).font(Couch.font(19 * s, .bold)).foregroundStyle(Couch.textSoft)
                        Text(detail).font(Couch.font(13.5 * s, .medium)).foregroundStyle(Couch.textFaint)
                    }
                } else if isNext {
                    JoinPrompt(family: guide, textSize: 17 * s, glyph: 30 * s)
                }
            }
        }
    }

    private var footer: some View {
        HStack(alignment: .bottom, spacing: 8 * s) {
            VStack(alignment: .leading, spacing: 4 * s) {
                nameLine(size: 20 * s)
                if let name = slot.controllerName { ControllerLine(name: name, family: slot.family ?? .generic, size: 14 * s) }
            }
            Spacer(minLength: 0)
            if hovering && (identifiable || removable) { tools } else { buttonHints(size: 27 * s, textSize: 14.5 * s) }
        }
        .frame(minHeight: (joined || customName != nil ? 30 : 0) * s, alignment: .bottom)
    }

    // MARK: Compact card (five to eight players)

    private var compactContent: some View {
        HStack(alignment: .center, spacing: 10 * s) {
            VStack(alignment: .leading, spacing: 6 * s) {
                HStack(spacing: 10 * s) {
                    Text("P\(slot.id + 1)").font(Couch.font(30 * s, .black)).foregroundStyle(joined ? Color.white : color)
                        .fixedSize()
                    if let level = slot.battery { BatteryBadge(level: level, charging: slot.charging) }
                }
                if joined { StatusPill(releasing: slot.phase == .releasing, compact: true) }
                Spacer(minLength: 0)
                switch slot.phase {
                case .ready, .releasing:
                    nameLine(size: 16 * s)
                    if let name = slot.controllerName { ControllerLine(name: name, family: slot.family ?? .generic, size: 12.5 * s) }
                case .reserved:
                    Text(headline).font(Couch.font(16 * s, .bold)).foregroundStyle(Couch.text)
                    Text(detail).font(Couch.font(12.5 * s, .medium)).foregroundStyle(Couch.textSoft).lineLimit(1)
                case .open:
                    if slot.nextGameOnly {
                        Text(headline).font(Couch.font(16 * s, .bold)).foregroundStyle(Couch.textSoft)
                        Text(detail).font(Couch.font(12.5 * s, .medium)).foregroundStyle(Couch.textFaint).lineLimit(1)
                    } else if isNext {
                        JoinPrompt(family: guide, textSize: 14.5 * s, glyph: 24 * s)
                    }
                }
            }
            .layoutPriority(1)  // the words first; the glyphs on the right keep their own size
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6 * s) {
                if hovering && (identifiable || removable) { tools } else { buttonHints(size: 20 * s, textSize: 11.5 * s) }
                if joined {
                    FaceCluster(family: family, pressed: slot.pressedFaces, tint: .white, size: 21 * s, animated: !running)
                } else if slot.phase == .open {
                    EmptySeat(color: color, nextGame: slot.nextGameOnly, highlighted: isNext, size: 46 * s)
                } else {
                    Image(systemName: "bolt.horizontal.circle").font(.system(size: 30 * s, weight: .medium)).foregroundStyle(color.opacity(0.9))
                }
            }
        }
        .padding(16 * s)
    }

    // MARK: Shared parts

    /// The player's name (when someone typed one) and the rename pencil, shown on hover in the lobby.
    @ViewBuilder private func nameLine(size: CGFloat) -> some View {
        let showName = editing || customName != nil || (hovering && !running)
        if showName {
            HStack(spacing: 6 * s) {
                if editing {
                    TextField("Name", text: $label, onCommit: { actions.setLabel(label, slot.id); editing = false })
                        .textFieldStyle(.plain).font(Couch.font(size, .bold)).foregroundStyle(Couch.text)
                        .frame(maxWidth: 170 * s)
                } else {
                    Text(slot.label).font(Couch.font(size, .bold))
                        .foregroundStyle(joined ? Color.white : (customName == nil ? Couch.textFaint : Couch.textSoft))
                        .lineLimit(1)
                }
                if !running && (hovering || editing) {
                    Button {
                        if editing { actions.setLabel(label, slot.id) } else { label = slot.label }
                        editing.toggle()
                    } label: {
                        Image(systemName: editing ? "checkmark" : "pencil").font(.system(size: size * 0.55, weight: .bold))
                            .frame(width: size, height: size).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(joined ? Color.white.opacity(0.85) : Couch.textSoft)
                    .help("Rename this player")
                }
            }
        }
    }

    /// This player's own Start and Leave buttons, in their controller's glyphs, while they can use them (joined, in
    /// the lobby). The mouse's tools replace them while the pointer is over the card.
    @ViewBuilder private func buttonHints(size: CGFloat, textSize: CGFloat) -> some View {
        if joined && !running, let name = slot.buttonsName ?? slot.controllerName,
           ControllerFamily.knowsLobbyButtons(controller: name) {
            VStack(alignment: .trailing, spacing: 5 * s) {
                hint("Start") { MenuGlyph(family: family, controllerName: name, size: size) }
                hint("Leave") { ViewGlyph(family: family, controllerName: name, size: size) }
            }
            .font(Couch.font(textSize, .bold)).foregroundStyle(Color.white.opacity(0.92))
        }
    }

    private func hint<G: View>(_ text: String, @ViewBuilder glyph: () -> G) -> some View {
        HStack(spacing: 6 * s) { Text(text); glyph() }.fixedSize()
    }

    /// Identify (vibrate) and remove, for the mouse: shown while the pointer is over the card, only in the lobby
    /// (never while a game runs: the game owns the controllers).
    private var identifiable: Bool { !running && slot.controllerName != nil }

    @ViewBuilder private var tools: some View {
        if hovering && (identifiable || removable) {
            HStack(spacing: 6 * s) {
                if identifiable {
                    toolButton("waveform", help: "Identify: vibrate this controller") { actions.identifySlot(slot.id) }
                }
                if removable {
                    toolButton("xmark", help: "Remove this player and free the spot") { actions.removePlayer(slot.id) }
                }
            }
        }
    }

    private func toolButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12 * s, weight: .bold))
                .frame(width: 30 * s, height: 30 * s)
                .background(Circle().fill(Color.black.opacity(0.32)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.2)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain).foregroundStyle(.white).help(help)
    }

    private func border(_ shape: RoundedRectangle) -> some View {
        Group {
            switch slot.phase {
            case .ready:
                shape.strokeBorder(Color.white.opacity(0.32), lineWidth: 1.5 * s)
            case .releasing:
                shape.strokeBorder(Couch.caution, lineWidth: 3 * s)
            case .reserved:
                shape.strokeBorder(color.opacity(0.55), style: StrokeStyle(lineWidth: 2 * s, dash: [8 * s, 6 * s]))
            case .open:
                shape.strokeBorder(slot.nextGameOnly ? Couch.rim : color.opacity(0.32),
                                   style: StrokeStyle(lineWidth: 1.5 * s, dash: [8 * s, 7 * s]))
            }
        }
    }

    private var headline: String {
        switch slot.phase {
        case .open: return slot.nextGameOnly ? "Next game" : "Open"
        case .releasing: return "Let go of all buttons"
        case .ready: return "Ready"
        case .reserved: return "Disconnected"
        }
    }

    private var detail: String {
        switch slot.phase {
        case .open: return slot.nextGameOnly ? "Opens when this game ends" : "Press A to join"
        case .releasing: return "\(shortName(slot.controllerName ?? "Controller")) joined"
        case .ready: return shortName(slot.controllerName ?? "Controller")
        case .reserved: return "Spot held. Press A to take it"
        }
    }
}

/// The card's surface: the player's colour once joined (with a big faint number, like a sports card), glass
/// while the spot is open or held.
struct CardBackground: View {
    let phase: SlotPhase
    let color: Color
    let number: Int
    let compact: Bool
    @Environment(\.couchScale) private var s

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            switch phase {
            case .ready, .releasing:
                color
                LinearGradient(colors: [Color.white.opacity(0.24), .clear, Color.black.opacity(0.30)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Text("\(number)")
                    .font(Couch.font((compact ? 150 : 250) * s, .black))
                    .foregroundStyle(Color.white.opacity(0.13))
                    .offset(x: (compact ? 14 : 22) * s, y: (compact ? 42 : 66) * s)
                if phase == .releasing { Color.black.opacity(0.30) }
            case .reserved:
                Couch.glass
                color.opacity(0.08)
            case .open:
                Color.white.opacity(0.035)
            }
        }
    }
}

/// An empty spot: a dashed ring with a plus in the player's colour (a clock for a next-game spot). The spot the
/// next join takes is brighter.
struct EmptySeat: View {
    let color: Color
    let nextGame: Bool
    var highlighted = false
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(nextGame ? 0 : (highlighted ? 0.16 : 0.06)))
            Circle().strokeBorder(nextGame ? Couch.textFaint.opacity(0.6) : color.opacity(highlighted ? 0.9 : 0.5),
                                  style: StrokeStyle(lineWidth: max(1.5, size * 0.035), dash: [size * 0.09, size * 0.075]))
            Image(systemName: nextGame ? "clock" : "plus").font(.system(size: size * 0.32, weight: .bold))
                .foregroundStyle(nextGame ? Couch.textFaint : color.opacity(highlighted ? 1 : 0.75))
        }
        .frame(width: size, height: size)
        .shadow(color: highlighted ? color.opacity(0.5) : .clear, radius: size * 0.25)
    }
}

/// The join flash: a quick pop and a white ring that spreads out from the card.
struct JoinFlash {
    var scale: CGFloat = 1
    var ring: Double = 0
    var spread: CGFloat = 0
}

/// "Press Ⓐ to join" with the family's own join button.
struct JoinPrompt: View {
    let family: ControllerFamily
    let textSize: CGFloat
    let glyph: CGFloat

    var body: some View {
        HStack(spacing: textSize * 0.45) {
            Text("Press").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.textSoft)
            FaceGlyph(family: family.glyphs, button: family.glyphs.joinButton, size: glyph)
            Text("to join").font(Couch.font(textSize, .bold)).foregroundStyle(Couch.textSoft)
        }
        .fixedSize()
    }
}

struct StatusPill: View {
    let releasing: Bool
    var compact = false
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(spacing: 5 * s) {
            Image(systemName: releasing ? "hand.raised.fill" : "checkmark.circle.fill").font(.system(size: (compact ? 11 : 13) * s, weight: .bold))
            Text(releasing ? "Let go of all buttons" : "Ready").font(Couch.font((compact ? 12 : 14) * s, .bold)).lineLimit(1)
        }
        .foregroundStyle(releasing ? Couch.darkInk : Color.white)
        .padding(.horizontal, 10 * s).frame(height: (compact ? 22 : 27) * s)
        .background(Capsule().fill(releasing ? Couch.caution : Color.black.opacity(0.22)))
        .fixedSize()
    }
}

/// The controller's own name after its family badge.
struct ControllerLine: View {
    let name: String
    let family: ControllerFamily
    let size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.5) {
            FamilyBadge(family: family, size: size * 1.7)
            Text(shortName(name)).font(Couch.font(size, .semibold)).foregroundStyle(Color.white.opacity(0.9)).lineLimit(1)
        }
    }
}

/// A controller in its family's colour on a dark coin (Xbox green, PlayStation blue, Nintendo red), so the
/// family reads at a glance on any player colour. Drawn here; no console logos.
struct FamilyBadge: View {
    let family: ControllerFamily
    let size: CGFloat

    private var tint: Color {
        switch family {
        case .xbox: return Color(red: 0.45, green: 0.86, blue: 0.36)
        case .playstation: return Color(red: 0.45, green: 0.66, blue: 1.0)
        case .nintendo: return Color(red: 1.0, green: 0.42, blue: 0.40)
        case .generic: return Color.white.opacity(0.85)
        }
    }

    var body: some View {
        Image(systemName: "gamecontroller.fill")
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.black.opacity(0.42)))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.14)))
            .help(family.displayName)
    }
}

/// Battery level, only when GameController reports one.
struct BatteryBadge: View {
    let level: Float
    let charging: Bool
    @Environment(\.couchScale) private var s

    var body: some View {
        let low = !charging && level < 0.13
        HStack(spacing: 4 * s) {
            Image(systemName: PlayerSlotScene.batterySymbol(level: level, charging: charging))
                .font(.system(size: 17 * s, weight: .semibold))
            if low { Text("Low").font(Couch.font(12 * s, .heavy)) }
        }
        .foregroundStyle(Color.white.opacity(0.92))
        .padding(.horizontal, low ? 8 * s : 0).frame(height: 24 * s)
        .background(Capsule().fill(low ? Color(red: 0.85, green: 0.12, blue: 0.16) : .clear))
        .help(charging ? "Charging" : "Battery \(Int((level * 100).rounded()))%")
    }
}

struct BottomBar: View {
    let scene: LobbyScene
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(alignment: .center, spacing: 20 * s) {
            if scene.showsMessage { StatusLine(message: scene.message, running: scene.running) }
            Spacer(minLength: 12 * s)
            PromptBar(scene: scene)
        }
        .frame(minHeight: 36 * s)
    }
}

struct StatusLine: View {
    let message: String
    let running: Bool
    @Environment(\.couchScale) private var s

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9 * s) {
            Image(systemName: running ? "dot.radiowaves.left.and.right" : "info.circle.fill")
                .font(.system(size: 14 * s, weight: .bold)).foregroundStyle(running ? Couch.ready : Couch.textFaint)
            Text(message).font(Couch.font(14 * s, .medium)).foregroundStyle(Couch.textSoft)
                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 640 * s, alignment: .leading)
    }
}

/// Button prompts for what the controllers can do right now, in the guide controller's own glyphs.
struct PromptBar: View {
    let scene: LobbyScene
    @Environment(\.couchScale) private var s

    private var family: ControllerFamily { scene.guideFamily.glyphs }

    var body: some View {
        HStack(spacing: 22 * s) {
            switch scene.step {
            case .connect:
                EmptyView()
            case .join:
                prompt("Join") { FaceGlyph(family: family, button: family.joinButton, size: 26 * s) }
            case .start:
                prompt("Join") { FaceGlyph(family: family, button: family.joinButton, size: 26 * s) }
                prompt("Start") { MenuGlyph(family: family, size: 26 * s) }
                prompt("Leave") { ViewGlyph(family: family, controllerName: scene.guideName, size: 26 * s) }
                Text(SlotBook.launchesAllEight ? "Late? Press \(family.joinLabel) any time, even mid-game" : "Late? Join between games")
                    .font(Couch.font(13.5 * s, .medium)).foregroundStyle(Couch.textFaint)
            case .playing:
                if scene.joinsOpen {
                    prompt("Join, even mid-game") { FaceGlyph(family: family, button: family.joinButton, size: 26 * s) }
                }
            }
        }
        .fixedSize()
    }

    private func prompt<G: View>(_ text: String, @ViewBuilder glyph: () -> G) -> some View {
        HStack(spacing: 8 * s) {
            glyph()
            Text(text).font(Couch.font(15 * s, .semibold)).foregroundStyle(Couch.text.opacity(0.88))
        }
    }
}
