import Foundation
import CoreBluetooth

// Nintendo Switch 2 controllers (Joy-Con 2 L/R, Pro Controller 2, GameCube NSO) over Bluetooth LE.
//
// macOS has no driver for them: GameController never lists them, and SDL's Switch 2 driver is USB only.
// They are not HID over Bluetooth either. They speak a Nintendo GATT service, so the launcher connects
// with CoreBluetooth itself and turns each input report into the same PadSample a GameController pad
// gives. Nothing system-wide is created (no driver, no virtual HID device), so no entitlement, SIP or AMFI
// change is needed; macOS only asks once for Bluetooth permission.
//
// Protocol: ndeadly/switch2_controller_research (bluetooth_interface.md, hid_reports.md, commands.md).
// Input report 0x05 is common to every Switch 2 controller and needs only notifications enabled on its
// characteristic. Pairing is optional for input; without it the controller is found again by holding
// SYNC (or pressing a button, when its reconnection advertisement is still connectable).
//
// Reports come about every 32 ms, macOS's default for the link; a Switch asks for 5 ms itself. On 2026-11-14
// nothing the launcher could ask for changed that (latency requests, the high-priority stream, the
// latency-critical connect option, the report-rate descriptor, the controller's own report).

enum JoyCon2Kind: UInt16, CaseIterable {
    case right = 0x2066, left = 0x2067, pro = 0x2069, gamecube = 0x2073

    var name: String {
        switch self {
        case .right: "Joy-Con 2 (R)"
        case .left: "Joy-Con 2 (L)"
        case .pro: "Pro Controller 2"
        case .gamecube: "GameCube Controller"
        }
    }

    /// Product ID from a Switch 2 advertisement's manufacturer data: company 0x0553, then 01 00 03,
    /// vendor 0x057E and product, little-endian (bluetooth_interface.md, "Manufacturer Data Format").
    static func from(manufacturerData data: Data) -> JoyCon2Kind? {
        let b = [UInt8](data)
        guard b.count >= 9, b[0] == 0x53, b[1] == 0x05, b[5] == 0x7E, b[6] == 0x05 else { return nil }
        return JoyCon2Kind(rawValue: UInt16(b[7]) | UInt16(b[8]) << 8)
    }
}

/// Input report 0x05: 32-bit counter, 32-bit buttons, two packed 12-bit sticks (hid_reports.md).
struct JoyCon2Report: Equatable {
    var counter: UInt32
    var buttons: UInt32
    var leftX: UInt16, leftY: UInt16
    var rightX: UInt16, rightY: UInt16

    init?(_ data: Data) {
        let b = [UInt8](data)
        guard b.count >= 0x10 else { return nil }
        func u32(_ i: Int) -> UInt32 { UInt32(b[i]) | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2]) << 16 | UInt32(b[i + 3]) << 24 }
        func stick(_ i: Int) -> (UInt16, UInt16) {
            (UInt16(b[i]) | UInt16(b[i + 1] & 0x0F) << 8, UInt16(b[i + 1] >> 4) | UInt16(b[i + 2]) << 4)
        }
        counter = u32(0)
        buttons = u32(4)
        (leftX, leftY) = stick(0x0A)
        (rightX, rightY) = stick(0x0D)
    }

    init(counter: UInt32 = 0, buttons: UInt32, leftX: UInt16 = 2048, leftY: UInt16 = 2048,
         rightX: UInt16 = 2048, rightY: UInt16 = 2048) {
        self.counter = counter; self.buttons = buttons
        self.leftX = leftX; self.leftY = leftY; self.rightX = rightX; self.rightY = rightY
    }
}

/// Report 0x05 button bits (the report's bytes 4-7, little-endian), from hid_reports.md "Button Format".
enum JoyCon2Button {
    static let y: UInt32 = 1 << 0, x: UInt32 = 1 << 1, b: UInt32 = 1 << 2, a: UInt32 = 1 << 3
    static let srRight: UInt32 = 1 << 4, slRight: UInt32 = 1 << 5, r: UInt32 = 1 << 6, zr: UInt32 = 1 << 7
    static let minus: UInt32 = 1 << 8, plus: UInt32 = 1 << 9, rightStick: UInt32 = 1 << 10, leftStick: UInt32 = 1 << 11
    static let home: UInt32 = 1 << 12, capture: UInt32 = 1 << 13, c: UInt32 = 1 << 14
    static let down: UInt32 = 1 << 16, up: UInt32 = 1 << 17, right: UInt32 = 1 << 18, left: UInt32 = 1 << 19
    static let srLeft: UInt32 = 1 << 20, slLeft: UInt32 = 1 << 21, l: UInt32 = 1 << 22, zl: UInt32 = 1 << 23
}

/// One stick's centre and reach, learnt from the stick itself: the factory calibration lives in controller
/// memory whose format is not documented. The centre is the first reading inside the normal resting band;
/// each direction's reach starts short and grows to the furthest reading seen, so a full push reaches 1.0
/// from the first press and keeps doing so on a stick with more travel.
struct JoyCon2Stick: Equatable {
    static let restingBand: ClosedRange<Int> = 1400...2700
    static let initialReach: Float = 1000
    /// Radial dead zone after scaling, against resting noise; the emulator applies its own on top.
    static let deadZone: Float = 0.06

    private(set) var center: (x: Float, y: Float)? = nil
    /// +x, -x, +y, -y.
    private(set) var reach: [Float] = Array(repeating: initialReach, count: 4)

    static func == (a: Self, b: Self) -> Bool {
        a.center?.x == b.center?.x && a.center?.y == b.center?.y && a.reach == b.reach
    }

    /// GameController convention: x right and y up positive, each in -1...1.
    mutating func normalize(x rawX: UInt16, y rawY: UInt16) -> (Float, Float) {
        if center == nil {
            guard Self.restingBand.contains(Int(rawX)), Self.restingBand.contains(Int(rawY)) else { return (0, 0) }
            center = (Float(rawX), Float(rawY))
        }
        let dx = Float(rawX) - center!.x, dy = Float(rawY) - center!.y
        let ix = dx >= 0 ? 0 : 1, iy = dy >= 0 ? 2 : 3
        reach[ix] = max(reach[ix], abs(dx))
        reach[iy] = max(reach[iy], abs(dy))
        var x = dx / reach[ix], y = dy / reach[iy]
        if (x * x + y * y).squareRoot() < Self.deadZone { x = 0; y = 0 }
        return (min(max(x, -1), 1), min(max(y, -1), 1))
    }
}

/// How one player holds what is connected: a Joy-Con pair, Pro or GameCube upright, or one Joy-Con sideways
/// with its rail (SL/SR) on top, as Switch games use for a single Joy-Con.
enum JoyCon2Grip: Equatable {
    case upright, sidewaysLeft, sidewaysRight

    static func single(_ kind: JoyCon2Kind) -> JoyCon2Grip {
        switch kind {
        case .left: .sidewaysLeft
        case .right: .sidewaysRight
        case .pro, .gamecube: .upright
        }
    }

    /// Packet bits as the launcher uses them (positional, like an Xbox pad): 1 bottom, 2 right, 3 left, 4 top
    /// face button; 5/6 stick clicks; 7/8 L/R shoulders; 11-14 direction pad up/down/left/right; 15 View;
    /// 16 Menu.
    /// Axes: left stick x/y, right stick x/y, left and right trigger (0 or 1).
    func sample(buttons p: UInt32, leftStick: (Float, Float), rightStick: (Float, Float)) -> PadSample {
        typealias B = JoyCon2Button
        var bits: UInt32 = 0
        func map(_ pairs: [(UInt32, Int)]) { for (mask, bit) in pairs where p & mask != 0 { bits |= 1 << UInt32(bit) } }
        switch self {
        case .upright:
            map([(B.b, 1), (B.a, 2), (B.y, 3), (B.x, 4), (B.leftStick, 5), (B.rightStick, 6), (B.l, 7), (B.r, 8),
                 (B.up, 11), (B.down, 12), (B.left, 13), (B.right, 14), (B.minus, 15), (B.plus, 16)])
            return PadSample(buttons: bits, axes: [leftStick.0, leftStick.1, rightStick.0, rightStick.1,
                                                   p & B.zl != 0 ? 1 : 0, p & B.zr != 0 ? 1 : 0])
        case .sidewaysLeft:
            // Turned a quarter left: the arrow buttons become the face buttons (Left at the bottom), the stick's
            // right becomes up. Minus is the Menu button and Capture the View button.
            map([(B.left, 1), (B.down, 2), (B.up, 3), (B.right, 4), (B.leftStick, 5), (B.slLeft, 7), (B.srLeft, 8),
                 (B.capture, 15), (B.minus, 16)])
            return PadSample(buttons: bits, axes: [-leftStick.1, leftStick.0, 0, 0,
                                                   p & B.l != 0 ? 1 : 0, p & B.zl != 0 ? 1 : 0])
        case .sidewaysRight:
            // Turned a quarter right: A is at the bottom, X on the right, the stick's up becomes right.
            // Plus is the Menu button and Home the View button.
            map([(B.a, 1), (B.x, 2), (B.b, 3), (B.y, 4), (B.rightStick, 5), (B.slRight, 7), (B.srRight, 8),
                 (B.home, 15), (B.plus, 16)])
            return PadSample(buttons: bits, axes: [rightStick.1, -rightStick.0, 0, 0,
                                                   p & B.r != 0 ? 1 : 0, p & B.zr != 0 ? 1 : 0])
        }
    }
}

/// One lobby controller made from Switch 2 hardware: a single controller, or a left and right Joy-Con that
/// were joined into a pair by pressing L and R together. Sticks are calibrated per physical controller.
struct JoyCon2Pad {
    let id: UUID
    /// Physical controllers (CoreBluetooth identifiers), with the left Joy-Con first in a pair.
    let parts: [UUID]
    let kinds: [JoyCon2Kind]
    var sticks: [UUID: [JoyCon2Stick]] = [:]

    var isPair: Bool { parts.count == 2 }
    var grip: JoyCon2Grip { isPair ? .upright : .single(kinds[0]) }
    var name: String { isPair ? "Joy-Con 2 pair" : kinds[0].name }

    /// The pad's sample from its parts' newest reports (a part with no report yet reads as neutral).
    mutating func sample(_ reports: [UUID: JoyCon2Report]) -> PadSample {
        var buttons: UInt32 = 0
        var left: (Float, Float) = (0, 0), right: (Float, Float) = (0, 0)
        for (part, kind) in zip(parts, kinds) {
            guard let r = reports[part] else { continue }
            buttons |= r.buttons
            var s = sticks[part] ?? [JoyCon2Stick(), JoyCon2Stick()]
            // A Joy-Con reports only its own stick; Pro and GameCube report both.
            if kind != .right { left = s[0].normalize(x: r.leftX, y: r.leftY) }
            if kind != .left { right = s[1].normalize(x: r.rightX, y: r.rightY) }
            sticks[part] = s
        }
        var sample = grip.sample(buttons: buttons, leftStick: left, rightStick: right)
        // 58.9.2: a GameCube controller has no −, so Home is its View button (leave the lobby; + and Home held in a
        // game come back), as on a single Joy-Con 2 (R).
        if kinds == [.gamecube] && buttons & JoyCon2Button.home != 0 { sample.buttons |= 1 << 15 }
        return sample
    }
}

/// Finds, connects and reads Switch 2 controllers. CoreBluetooth calls arrive on `queue`; the newest report
/// per controller is kept behind a lock for the lobby poll. Connect and disconnect are passed to the main
/// thread. Commands (player lights, a short buzz) are write-without-response and never block the poll.
final class JoyCon2Central: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
    static let service = CBUUID(string: "ab7de9be-89fe-49ad-828f-118f09df7fd0")
    static let input = CBUUID(string: "ab7de9be-89fe-49ad-828f-118f09df7fd2")
    static let command = CBUUID(string: "649d4ac9-8eb7-4e6c-af44-1ea54fe5f005")
    /// Reports must start within this long of subscribing; otherwise the feature-enable commands official
    /// software sends are tried once (commands.md, command 0x0C).
    static let firstReportDeadline: TimeInterval = 1.5

    let queue = DispatchQueue(label: "local.smash.couch.joycon2", qos: .userInteractive)
    /// Main thread. The kind is from the advertisement; the name for the log.
    var onConnect: ((UUID, JoyCon2Kind) -> Void)?
    var onDisconnect: ((UUID) -> Void)?
    /// Main thread: Bluetooth turned off, unauthorised, or unsupported (a short reason for the lobby).
    var onUnavailable: ((String) -> Void)?
    var log: (String) -> Void = { NSLog("SmashCouch JoyCon2: %@", $0) }

    private var manager: CBCentralManager!
    // Only touched on `queue`.
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var kinds: [UUID: JoyCon2Kind] = [:]
    private var commandCharacteristic: [UUID: CBCharacteristic] = [:]
    private var announced: Set<UUID> = []
    private var featureRetry: Set<UUID> = []
    private var connectStarted: [UUID: Date] = [:]
    static let connectTimeout: TimeInterval = 8
    // Behind `lock`.
    private let lock = NSLock()
    private var latest: [UUID: JoyCon2Report] = [:]

    func start() {
        manager = CBCentralManager(delegate: self, queue: queue, options: [CBCentralManagerOptionShowPowerAlertKey: false])
    }

    /// Newest report of every controller that has sent one.
    func reports() -> [UUID: JoyCon2Report] { lock.lock(); defer { lock.unlock() }; return latest }

    /// Player lights: bit 0 is the first light (commands.md, command 0x09 subcommand 0x07).
    func setLights(_ id: UUID, mask: UInt8) {
        send(id, [0x09, 0x91, 0x01, 0x07, 0x00, 0x08, 0x00, 0x00, mask, 0, 0, 0, 0, 0, 0, 0])
    }

    /// The short built-in "connected" vibration (command 0x0A subcommand 0x02, sample 3).
    func buzz(_ id: UUID) { send(id, [0x0A, 0x91, 0x01, 0x02, 0x00, 0x04, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00]) }

    private func send(_ id: UUID, _ bytes: [UInt8]) {
        queue.async { [self] in
            guard let p = peripherals[id], p.state == .connected, let c = commandCharacteristic[id] else { return }
            p.writeValue(Data(bytes), for: c, type: .withoutResponse)
        }
    }

    // MARK: CBCentralManagerDelegate (on `queue`)

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            // Duplicates on: a controller that disconnects and advertises again must be seen again.
            central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
            log("scanning")
        case .unauthorized:
            report("Bluetooth permission is off for Smash Couch (System Settings, Privacy & Security, Bluetooth)")
        case .poweredOff: report("Bluetooth is off")
        case .unsupported: report("Bluetooth LE is not supported")
        default: break
        }
        // Without Bluetooth every connection is gone, and macOS does not always say so for each controller. Forget
        // them all: their last input must not stay held, and they must be found again when Bluetooth is back.
        if central.state != .poweredOn { for id in Array(peripherals.keys) { forget(id) } }
    }

    private func report(_ reason: String) {
        log(reason)
        DispatchQueue.main.async { self.onUnavailable?(reason) }
    }

    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        guard peripherals[p.identifier] == nil,
              let data = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
              let kind = JoyCon2Kind.from(manufacturerData: data) else { return }
        let id = p.identifier
        peripherals[id] = p
        kinds[id] = kind
        p.delegate = self
        let attempt = Date()
        connectStarted[id] = attempt
        log("found \(kind.name) rssi \(rssi), connecting")
        central.connect(p)
        updateScan()
        // A controller that stops advertising mid-connect (its SYNC search timed out) would otherwise stay
        // pending forever and never be found again.
        queue.asyncAfter(deadline: .now() + Self.connectTimeout) { [self] in
            // Only this attempt: the controller may have gone and come back since.
            guard connectStarted[id] == attempt, !announced.contains(id) else { return }
            log("\(kind.name) not reading after \(Int(Self.connectTimeout)) s; retrying")
            central.cancelPeripheralConnection(p)
            forget(id)
        }
    }

    /// Scanning pauses while a connection is being set up: the radio then listens for that controller only,
    /// which is what makes a second controller's connection finish (the first probe saw one stall).
    private func updateScan() {
        guard manager.state == .poweredOn else { return }
        let settingUp = peripherals.keys.contains { !announced.contains($0) }
        if settingUp, manager.isScanning { manager.stopScan(); log("scan paused while connecting") }
        if !settingUp, !manager.isScanning {
            manager.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
            log("scanning")
        }
    }

    private func elapsed(_ id: UUID) -> String {
        String(format: "%.2f s", Date().timeIntervalSince(connectStarted[id] ?? Date()))
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        log("\(kinds[p.identifier]?.name ?? "controller") link up after \(elapsed(p.identifier))")
        p.discoverServices([Self.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        log("connect failed: \(error?.localizedDescription ?? "unknown")")
        forget(p.identifier)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        log("\(kinds[p.identifier]?.name ?? "controller") disconnected\(error.map { ": \($0.localizedDescription)" } ?? "")")
        forget(p.identifier)
    }

    private func forget(_ id: UUID) {
        peripherals[id] = nil
        kinds[id] = nil
        commandCharacteristic[id] = nil
        featureRetry.remove(id)
        connectStarted[id] = nil
        lock.lock(); latest[id] = nil; lock.unlock()
        if announced.remove(id) != nil { DispatchQueue.main.async { self.onDisconnect?(id) } }
        updateScan()
    }

    // MARK: CBPeripheralDelegate (on `queue`)

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = p.services?.first(where: { $0.uuid == Self.service }) else {
            log("no Switch 2 service (\(error?.localizedDescription ?? "none listed")); disconnecting")
            manager.cancelPeripheralConnection(p); return
        }
        log("service found after \(elapsed(p.identifier))")
        p.discoverCharacteristics([Self.input, Self.command], for: service)
    }

    func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        log("input subscription \(error == nil ? "on" : "failed: \(error!.localizedDescription)") after \(elapsed(p.identifier))")
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for c in service.characteristics ?? [] {
            if c.uuid == Self.input { p.setNotifyValue(true, for: c) }
            if c.uuid == Self.command { commandCharacteristic[p.identifier] = c }
        }
        let id = p.identifier, attempt = connectStarted[id]
        queue.asyncAfter(deadline: .now() + Self.firstReportDeadline) { [self] in
            guard attempt != nil, connectStarted[id] == attempt, reports()[id] == nil, featureRetry.insert(id).inserted else { return }
            log("no input reports yet; sending feature enable")
            send(id, [0x0C, 0x91, 0x01, 0x02, 0x00, 0x04, 0x00, 0x00, 0x37, 0x00, 0x00, 0x00])
            send(id, [0x0C, 0x91, 0x01, 0x04, 0x00, 0x04, 0x00, 0x00, 0x37, 0x00, 0x00, 0x00])
        }
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        let id = p.identifier
        guard c.uuid == Self.input, let data = c.value, let r = JoyCon2Report(data) else { return }
        lock.lock(); latest[id] = r; lock.unlock()
        // Announced on the first report, so the lobby never lists a controller that cannot be read.
        if announced.insert(id).inserted, let kind = kinds[id] {
            log("\(kind.name) sending input after \(elapsed(id))")
            setLights(id, mask: 0)
            updateScan()
            DispatchQueue.main.async { self.onConnect?(id, kind) }
        }
    }
}
