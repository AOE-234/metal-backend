import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor struct SetupView: View {
    let store: SetupStore
    /// True while files are being copied: the window and the app must not close then.
    let importing: (Bool) -> Void
    let ready: () -> Void
    @State private var game: URL?
    @State private var keys: URL?
    @State private var firmware: URL?
    @State private var message = ""
    @State private var busy = false
    @State private var help = false
    private let installedGame: URL?
    private let installedKeys: Bool
    private let installedFirmware: Bool

    init(store: SetupStore, importing: @escaping (Bool) -> Void, ready: @escaping () -> Void) {
        self.store = store
        self.importing = importing
        self.ready = ready
        installedGame = try? store.game()
        installedKeys = (try? store.checkKeys(store.keys)) != nil
        installedFirmware = (try? store.checkFirmware(store.firmware)) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill").font(.system(size: 26)).foregroundStyle(.mint)
                Text("SMASH COUCH").font(.system(size: 14,weight: .bold,design: .rounded)).tracking(2)
                Spacer()
                Button("What do I need?") { help = true }.buttonStyle(.link)
            }
            Text("Let’s get ready to play").font(.system(size: 32, weight: .bold, design: .rounded))
            Text("Your saved game is ready. We left the original alone. Check the three items below and pick any that are missing.")
                .font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                row(1, "Full game", "Super Smash Bros. Ultimate (.xci or .nsp)", game ?? installedGame, false) {
                    pick("Choose the full game", ["xci","nsp"]) { url in try store.checkGame(url); game = url }
                }
                row(2, "Switch keys", "The file named prod.keys", keys, installedKeys) {
                    pick("Choose prod.keys", ["keys"]) { url in _ = try store.checkKeys(url); keys = url }
                }
                row(3, "Switch firmware", "Switch system software ZIP (leave it zipped)", firmware, installedFirmware) {
                    pick("Choose the Switch firmware ZIP", ["zip"]) { url in firmware = url }
                }
            }
            Group {
                if busy {
                    HStack { ProgressView().controlSize(.small); Text("Checking your files and getting ready…") }
                } else if !message.isEmpty {
                    Text(message).foregroundStyle(.orange).textSelection(.enabled)
                } else {
                    Text("Leave your game file where it is. Smash Couch keeps the other two files in its own folder.")
                        .foregroundStyle(.secondary)
                }
            }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            HStack {
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Continue to controllers", action: install)
                    .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
                    .disabled((game ?? installedGame) == nil || (keys == nil && !installedKeys) || (firmware == nil && !installedFirmware))
            }
        }.padding(32).frame(width: 620).disabled(busy).tint(.mint)
        .alert("Before you start", isPresented: $help) {
            Button("Got it", role: .cancel) {}
        } message: {
            Text("Pick the full Super Smash Bros. Ultimate game, the keys file named prod.keys and the Switch firmware ZIP. Leave the ZIP closed. An update or add-on can’t replace the full game.\n\nIf you don’t have the files now, click Quit and come back later. When all three are ready, click Continue to controllers.")
        }
    }

    func row(_ number: Int, _ title: String, _ hint: String, _ file: URL?, _ saved: Bool, action: @escaping () -> Void) -> some View {
        let chosen = file != nil || saved
        return HStack(spacing: 15) {
            Image(systemName: chosen ? "checkmark.circle.fill" : "\(number).circle")
                .font(.system(size: 25,weight:.medium)).foregroundStyle(chosen ? Color.mint : Color.secondary)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.headline)
                Text(file?.lastPathComponent ?? (saved ? "Ready on this Mac" : hint))
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Button(chosen ? "Change…" : "Choose…", action: action).accessibilityLabel("Choose \(title)")
        }.padding(15).background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:13))
    }

    func pick(_ title: String, _ extensions: [String], set: (URL) throws -> Void) {
        let panel = NSOpenPanel()
        panel.title = title
        panel.message = title
        panel.allowedContentTypes = extensions.compactMap { UTType(filenameExtension:$0) }
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do { try set(url); message = "" }
            catch { message = (error as? LobbyError)?.reason ?? "Smash Couch couldn’t open that file. Please pick the original file again." }
        }
    }

    func install() {
        busy = true
        importing(true)
        let chosen = (game,keys,firmware)
        Task {
            do {
                try await Task.detached(priority: .userInitiated) { [store] in
                    try store.importFiles(gameFile: chosen.0, keyFile: chosen.1, firmwareZip: chosen.2, resources: LobbyGate.resources)
                    _ = try LobbyGate.loadDefault()
                }.value
                busy = false
                importing(false)
                ready()
            } catch {
                busy = false
                importing(false)
                message = (error as? LobbyError)?.reason ?? "Smash Couch couldn’t read or save one of those files. Check your Mac’s free space, pick the files again and click Allow if your Mac asks for permission."
            }
        }
    }
}
