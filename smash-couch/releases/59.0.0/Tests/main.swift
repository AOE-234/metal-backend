// Exercise file handling using synthetic data only. No emulator process is started.
import Foundation

func reject(_ test: String, _ body: () throws -> Void) {
    do { try body(); fatalError("Unexpected acceptance: " + test) }
    catch { print("PASS rejected " + test) }
}
let fm = FileManager.default
let work = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let resources = URL(fileURLWithPath: CommandLine.arguments[2]).standardizedFileURL
let root = work.appendingPathComponent("New User/Portable59")
let store = SetupStore(root: root)
let game = work.appendingPathComponent("My Game.xci")
let key = work.appendingPathComponent("prod.keys")
let archive = work.appendingPathComponent("firmware.zip")
let bad = work.appendingPathComponent("other.zip")
let invalid = work.appendingPathComponent("wrong.nsp")
let sample = Data(repeating: 0, count: 4096)
try sample.write(to: invalid)
try sample.write(to: game)
try sample.write(to: key)
reject("fresh profile") { _ = try store.validate() }
reject("invalid keys") { _ = try store.checkKeys(key) }
reject("short game") { try store.checkGame(invalid) }
let file = try FileHandle(forWritingTo: game)
try file.truncate(atOffset: 1_000_000_001)
reject("wrong game header") { try store.checkGame(game) }
try file.seek(toOffset: 256)
try file.write(contentsOf: Data("HEAD".utf8))
try file.close()
try Data(("header_key = " + String(repeating: "0",count: 64) + "\n").utf8).write(to: key)
reject("wrong ZIP") { try store.importFiles(gameFile: game, keyFile: key, firmwareZip: bad, resources: resources) }
try store.importFiles(gameFile: game, keyFile: key, firmwareZip: archive, resources: resources)
let result = try LobbyGate.validate(root: root, resources: resources)
precondition(result.gamePath == game.path && result.privateData == store.data.path)
print("PASS fresh import and complete runtime inventory")
let seed = try Data(contentsOf: store.data.appendingPathComponent("Config.json"))
for n in [1,4,8] {
    let labels = LobbyPreferences.defaults.labels
    let prepared = try NativeLobbyConfiguration.prepare(seed: seed, capacity: n, labels: labels)
    try NativeLobbyConfiguration.validatePrepared(prepared, againstSeed: seed, capacity: n, labels: labels)
    print("PASS prepared \(n) player slots")
}
reject("bad replacement firmware") { try store.importFiles(gameFile:nil,keyFile:nil,firmwareZip:bad,resources:resources) }
_ = try store.validate()
try store.importFiles(gameFile:nil,keyFile:nil,firmwareZip:archive,resources:resources)
_ = try LobbyGate.validate(root:root,resources:resources)
print("PASS relaunch and firmware replacement")
let backup = try SaveBackup.snapshot(data: store.data, into: SaveBackup.destination(lab: root))
precondition(backup != nil && !fm.fileExists(atPath: backup!.appendingPathComponent("system/prod.keys").path))
print("PASS keys excluded from backup")
let moved = work.appendingPathComponent("Moved.xci")
try fm.moveItem(at:game,to:moved)
reject("moved game") { _ = try store.validate() }
try store.importFiles(gameFile:moved,keyFile:nil,firmwareZip:nil,resources:resources)
_ = try store.validate()
print("PASS moved game selected again")
try fm.createSymbolicLink(at: game, withDestinationURL:moved)
reject("linked game") { try store.checkGame(game) }
try sample.write(to: store.data.appendingPathComponent("Config.json"))
reject("changed configuration") { _ = try LobbyGate.validate(root:root,resources:resources) }
