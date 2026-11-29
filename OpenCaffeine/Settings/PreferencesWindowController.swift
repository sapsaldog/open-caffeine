import AppKit
import SwiftUI

/// Hosts the SwiftUI `PreferencesScene` in a self-managed AppKit window.
///
/// An AppKit menubar app can't trigger SwiftUI's `Settings` scene without the
/// macOS 14+ "Please use SettingsLink" runtime warning, so we own the window
/// directly and drop the `showSettingsWindow:` selector entirely.
@MainActor
final class PreferencesWindowController {
    private var window: NSWindow?
    private let onDockVisibilityChange: (Bool) -> Void

    init(onDockVisibilityChange: @escaping (Bool) -> Void) {
        self.onDockVisibilityChange = onDockVisibilityChange
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // With "Keyboard navigation" on, the window focuses its first control (the
        // General row) as it opens, so a focus ring shows before any key is
        // pressed. Open with nothing focused; the first Tab still lands there.
        window.makeFirstResponder(nil)
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(
            rootView: PreferencesScene(onDockVisibilityChange: onDockVisibilityChange)
        )
        // The window takes the scene's min/max size (fixed width, resizable
        // height) but opens at its default height rather than the minimum.
        hosting.sizingOptions = [.minSize, .maxSize]
        let window = NSWindow(contentViewController: hosting)
        window.title = "Preferences"
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        // Resizable vertically; the scene fixes the width. It lays out below the
        // title bar's safe area, so the window is that much taller than the
        // scene's default height.
        window.styleMask.insert(.resizable)
        window.layoutIfNeeded()
        let titleBarHeight = window.frame.height - window.contentLayoutRect.height
        window.setContentSize(NSSize(
            width: PreferencesScene.width,
            height: PreferencesScene.defaultHeight + titleBarHeight
        ))
        window.center()
        return window
    }
}
