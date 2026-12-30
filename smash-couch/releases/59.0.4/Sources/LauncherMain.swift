import AppKit

// The only file the software checks leave out: they have their own entry point.
@main struct LauncherMain {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = NativeLobbyDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}
