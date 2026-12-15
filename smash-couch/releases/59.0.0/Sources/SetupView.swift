import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor struct SetupView: View {
    let store: SetupStore
    let ready: (LobbyGate) -> Void
    @State private var game: URL?
    @State private var keys: URL?
    @State private var firmware: URL?
    @State private var message = ""
    @State private var busy = false
    @State private var help = false
    private let installedGame: URL?
    private let installedKeys: Bool
    private let installedFirmware: Bool

    init(store: SetupStore, ready: @escaping (LobbyGate) -> Void) {
        self.store = store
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
            Text("Choose these three files from your own Switch. We’ll remember them on this Mac. Nothing is uploaded.")
                .font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                row(1, "Your game", "Super Smash Bros. Ultimate • .xci or .nsp", game ?? installedGame, false) {
                    pick("Choose the full game", ["xci","nsp"]) { url in try store.checkGame(url); game = url }
                }
                row(2, "Switch keys", "The file named prod.keys", keys, installedKeys) {
                    pick("Choose prod.keys", ["keys"]) { url in _ = try store.checkKeys(url); keys = url }
                }
                row(3, "Switch firmware", "The system software • keep the ZIP closed", firmware, installedFirmware) {
                    pick("Choose the Switch firmware ZIP", ["zip"]) { url in firmware = url }
                }
            }
            Group {
                if busy {
                    HStack { ProgressView().controlSize(.small); Text("Checking your files and setting up this Mac…") }
                } else if !message.isEmpty {
                    Text(message).foregroundStyle(.orange).textSelection(.enabled)
                } else {
                    Text("Keep your game where it is. We’ll copy the other two files into the app’s own folder.")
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
            Text("Smash Couch includes the player software. You supply your own copy of the full game, the prod.keys file and the Switch system software in a ZIP. An update, extra content or a purchase receipt can’t replace the full game.\n\nIf you don’t have these files yet, quit for now. Once setup is complete, press a face button on each controller to join.")
        }
    }

    func row(_ number: Int, _ title: String, _ hint: String, _ file: URL?, _ saved: Bool, action: @escaping () -> Void) -> some View {
        let chosen = file != nil || saved
        return HStack(spacing: 15) {
            Image(systemName: chosen ? "checkmark.circle.fill" : "\(number).circle")
                .font(.system(size: 25,weight:.medium)).foregroundStyle(chosen ? Color.mint : Color.secondary)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.headline)
                Text(file?.lastPathComponent ?? (saved ? "Already on this Mac" : hint))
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
            catch { message = error.localizedDescription }
        }
    }

    func install() {
        busy = true
        let chosen = (game,keys,firmware)
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) { [store] in
                    try store.importFiles(gameFile: chosen.0, keyFile: chosen.1, firmwareZip: chosen.2, resources: LobbyGate.resources)
                    return try LobbyGate.loadDefault()
                }.value
                busy = false
                ready(result)
            } catch {
                busy = false
                message = (error as? LobbyError)?.reason ?? "Couldn’t read or save a file. Check free space, choose the original files again and allow access when asked."
            }
        }
    }
}
