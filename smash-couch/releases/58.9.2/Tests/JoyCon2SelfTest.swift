import Foundation

// Checks for Sources/JoyCon2.swift. The report bytes are real: captured from the user's right Joy-Con 2 by
// Tools/JoyCon2Probe.swift on 2026-11-14, with the values the probe decoded live alongside them.

var failures = 0
var passes = 0
func check(_ ok: Bool, _ what: String, file: StaticString = #file, line: UInt = #line) {
    if ok { passes += 1 } else { failures += 1; print("FAIL \(what) (line \(line))") }
}
func near(_ a: Float, _ b: Float, _ tolerance: Float = 0.01) -> Bool { abs(a - b) <= tolerance }
func hex(_ s: String) -> Data { Data(s.split(separator: " ").map { UInt8($0, radix: 16)! }) }
typealias B = JoyCon2Button

// --- Advertisements (bluetooth_interface.md examples; PID little-endian at offset 7).
check(JoyCon2Kind.from(manufacturerData: hex("53 05 01 00 03 7e 05 69 20 00 01 00 00 00 00 00 00 00 0f")) == .pro, "Pro 2 advert")
check(JoyCon2Kind.from(manufacturerData: hex("53 05 01 00 03 7e 05 66 20 00 01 00")) == .right, "Joy-Con 2 R advert")
check(JoyCon2Kind.from(manufacturerData: hex("53 05 01 00 03 7e 05 67 20 00 01 00")) == .left, "Joy-Con 2 L advert")
check(JoyCon2Kind.from(manufacturerData: hex("53 05 01 00 03 7e 05 73 20 00 01 00")) == .gamecube, "GameCube advert")
check(JoyCon2Kind.from(manufacturerData: hex("53 05 01 00 03 7e 05 07 20 00 01 00")) == nil, "Switch 1 Joy-Con PID is not taken")
check(JoyCon2Kind.from(manufacturerData: hex("4c 00 01 00 03 7e 05 66 20")) == nil, "another company is not taken")
check(JoyCon2Kind.from(manufacturerData: hex("53 05 01 00 03")) == nil, "short advert is not taken")

// --- Report 0x05, first report from the hardware (probe raw #1; decoded live as L 2047,2047 R 2130,2044).
let first = hex("bf 0b 00 00 00 00 00 e0 ff 0f ff f7 7f 52 c8 7f 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 df 0d 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")
let r = JoyCon2Report(first)!
check(r.counter == 0x0bbf, "counter")
check(r.buttons == 0xe000_0000, "no buttons (only the always-set top bits)")
check(r.leftX == 2047 && r.leftY == 2047, "left stick unpacked")
check(r.rightX == 2130 && r.rightY == 2044, "right stick unpacked")
check(JoyCon2Report(hex("00 01 02")) == nil, "short report rejected")

// --- Buttons seen on the hardware (probe log), sideways right Joy-Con: A bottom, X right, B left, Y top.
let right = JoyCon2Grip.sidewaysRight
func bits(_ grip: JoyCon2Grip, _ b: UInt32) -> UInt32 { grip.sample(buttons: b | 0xe000_0000, leftStick: (0, 0), rightStick: (0, 0)).buttons }
check(bits(right, B.a) == 1 << 1, "sideways R: A is the bottom face (hardware 0x08)")
check(bits(right, B.x) == 1 << 2, "sideways R: X is the right face (hardware 0x02)")
check(bits(right, B.b) == 1 << 3, "sideways R: B is the left face (hardware 0x04)")
check(bits(right, B.y) == 1 << 4, "sideways R: Y is the top face (hardware 0x01)")
check(bits(right, B.slRight) == 1 << 7 && bits(right, B.srRight) == 1 << 8, "sideways R: SL/SR are the shoulders")
check(bits(right, B.plus) == 1 << 16 && bits(right, B.home) == 1 << 15, "sideways R: + is Menu, Home is View")
check(bits(right, B.rightStick) == 1 << 5, "sideways R: stick click")
check(bits(right, B.c | B.capture) == 0, "C and the always-set bits send nothing")
let rTrig = right.sample(buttons: B.r | B.zr, leftStick: (0, 0), rightStick: (0, 0)).axes
check(rTrig[4] == 1 && rTrig[5] == 1, "sideways R: R and ZR are the triggers")

let left = JoyCon2Grip.sidewaysLeft
check(bits(left, B.left) == 1 << 1 && bits(left, B.down) == 1 << 2, "sideways L: Left bottom, Down right")
check(bits(left, B.up) == 1 << 3 && bits(left, B.right) == 1 << 4, "sideways L: Up left, Right top")
check(bits(left, B.slLeft) == 1 << 7 && bits(left, B.srLeft) == 1 << 8, "sideways L: SL/SR shoulders")
check(bits(left, B.minus) == 1 << 16 && bits(left, B.capture) == 1 << 15, "sideways L: − is Menu, Capture is View")

let up = JoyCon2Grip.upright
check(bits(up, B.b) == 1 << 1 && bits(up, B.a) == 1 << 2 && bits(up, B.y) == 1 << 3 && bits(up, B.x) == 1 << 4,
      "upright: Nintendo labels to positions (B bottom, A right, Y left, X top)")
check(bits(up, B.l) == 1 << 7 && bits(up, B.r) == 1 << 8, "upright: L/R shoulders")
check(bits(up, B.up | B.down | B.left | B.right) == (1 << 11 | 1 << 12 | 1 << 13 | 1 << 14), "upright: direction pad")
check(bits(up, B.minus) == 1 << 15 && bits(up, B.plus) == 1 << 16, "upright: − View, + Menu")
let upTrig = up.sample(buttons: B.zl, leftStick: (0, 0), rightStick: (0, 0)).axes
check(upTrig[4] == 1 && upTrig[5] == 0, "upright: ZL left trigger only")

// --- Sticks: the hardware push "up" while sideways (probe log: raw 1076,2316 from centre 2130,2044 -> +0.27 +1.00).
var stick = JoyCon2Stick()
_ = stick.normalize(x: 2130, y: 2044)
let pushed = stick.normalize(x: 1076, y: 2316)
let sideways = right.sample(buttons: 0, leftStick: (0, 0), rightStick: pushed).axes
check(near(sideways[0], 0.272, 0.005) && near(sideways[1], 1.0), "hardware push maps to sideways up (+0.27, +1.00)")
var cold = JoyCon2Stick()
check(cold.normalize(x: 3000, y: 2048) == (0, 0) && cold.center == nil, "no centre from a held stick")
check(cold.normalize(x: 2048, y: 2048) == (0, 0) && cold.center != nil, "centre from a resting reading")
check(cold.normalize(x: 2048 + 50, y: 2048) == (0, 0), "resting noise inside the dead zone")
let half = cold.normalize(x: 2048 + 500, y: 2048)
check(near(half.0, 0.5) && half.1 == 0, "half push before the reach grows")
let beyond = cold.normalize(x: 2048 + 1400, y: 2048)
check(near(beyond.0, 1) && near(cold.reach[0], 1400), "reach grows to the furthest reading")
check(near(cold.normalize(x: 2048 + 700, y: 2048).0, 0.5), "half push after the reach grew")
let down = cold.normalize(x: 2048, y: 2048 - 1000)
check(near(down.1, -1), "y down is negative")

// --- Pads: a pair combines both reports; a missing part reads neutral.
var pair = JoyCon2Pad(id: UUID(), parts: [UUID(), UUID()], kinds: [.left, .right])
check(pair.isPair && pair.grip == .upright && pair.name == "Joy-Con 2 pair", "pair grip and name")
let lReport = JoyCon2Report(buttons: B.zl | B.up, leftX: 2048, leftY: 2048)
let rReport = JoyCon2Report(buttons: B.a, rightX: 2048, rightY: 2048)
_ = pair.sample([pair.parts[0]: lReport, pair.parts[1]: rReport])
let combined = pair.sample([pair.parts[0]: JoyCon2Report(buttons: B.zl | B.up, leftX: 2048 + 1000, leftY: 2048),
                            pair.parts[1]: rReport])
check(combined.buttons == (1 << 2 | 1 << 11) && combined.axes[4] == 1, "pair: A from the right, Up and ZL from the left")
check(near(combined.axes[0], 1) && combined.axes[2] == 0, "pair: left stick from the left Joy-Con, right stick idle")
var lone = JoyCon2Pad(id: UUID(), parts: [UUID()], kinds: [.right])
check(lone.sample([:]) == .neutral && lone.grip == .sidewaysRight, "missing report is neutral")
check(JoyCon2Grip.single(.pro) == .upright && JoyCon2Grip.single(.left) == .sidewaysLeft, "single grips")
var cube = JoyCon2Pad(id: UUID(), parts: [UUID()], kinds: [.gamecube])
var pro2 = JoyCon2Pad(id: UUID(), parts: [UUID()], kinds: [.pro])
check(cube.sample([cube.parts[0]: JoyCon2Report(buttons: B.home)]).buttons == 1 << 15 &&
      cube.sample([cube.parts[0]: JoyCon2Report(buttons: B.plus)]).buttons == 1 << 16,
      "GameCube: Home is View (it has no minus), Start is Menu")
check(pro2.sample([pro2.parts[0]: JoyCon2Report(buttons: B.home)]).buttons == 0 &&
      pair.sample([pair.parts[0]: lReport, pair.parts[1]: JoyCon2Report(buttons: B.home)]).buttons & (1 << 15) == 0,
      "Home stays unmapped on the Pro Controller 2 and a Joy-Con 2 pair")

print("JoyCon2 self-test: \(passes) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
