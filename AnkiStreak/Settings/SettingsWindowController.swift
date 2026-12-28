import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let state: AppState
    private let agent: StreakAgent
    private var codeWindow: NSWindow?

    init(state: AppState, agent: StreakAgent) {
        self.state = state
        self.agent = agent
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 880, height: 680),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "AnkiStreak"
        window.minSize = NSSize(width: 800, height: 580)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("SettingsWindow")
        super.init(window: window)
        window.delegate = self
        window.contentView = NSHostingView(rootView: SettingsView(agent: agent).environmentObject(state))
        window.center()
        NotificationCenter.default.addObserver(forName: .ankiStreakEditCode, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.showCodeEditor() }
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// Unsaved edits live in `state.drafts`, so closing this window doesn't lose them.
    func showCodeEditor() {
        if codeWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1040, height: 680),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = "Theme Code"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: ThemeCodeEditor(drafts: state.drafts).environmentObject(state))
            w.center()
            codeWindow = w
        }
        if state.themes.theme(id: state.codeThemeID) == nil { state.codeThemeID = state.activeTheme?.id ?? "" }
        NSApp.activate(ignoringOtherApps: true)
        codeWindow?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        state.saveNow()
    }
}
