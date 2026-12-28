import AppKit
import AnkiStreakCore

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.mainMenu = editingMenu()
        app.setActivationPolicy(.accessory) // LSUIElement: no Dock icon, no menu bar
        app.run()
    }

    /// Never visible (the app has no menu bar), but it's what makes ⌘C, ⌘V, ⌘Z and ⌘W work in our windows.
    private static func editingMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let main = NSMenu(), item = NSMenuItem()
        item.submenu = edit
        main.addItem(item)
        return main
    }

    private(set) var state: AppState!
    private var agent: StreakAgent!
    private var panel: PanelController!
    private var settingsWindow: SettingsWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        do { try AppPaths.ensureDirectories() } catch { NSLog("AnkiStreak: cannot create app support dirs: \(error)") }

        state = AppState()
        agent = StreakAgent(state: state)
        panel = PanelController(state: state, onOpenSettings: { [weak self] in self?.showSettings() },
                                onRefresh: { [weak self] in self?.agent.refresh(reason: "menu") })
        settingsWindow = SettingsWindowController(state: state, agent: agent)

        agent.start()
        panel.show()

        if !state.settings.hasCompletedFirstRun {
            state.settings.hasCompletedFirstRun = true
            showSettings()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        // ankistreak://settings
        if urls.contains(where: { $0.scheme == "ankistreak" }) { showSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !state.drafts.isEmpty else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Quit without saving your theme edits?"
        alert.informativeText = "Unsaved: " + state.drafts.summary(themes: state.themes.themes)
        alert.addButton(withTitle: "Keep Editing")
        alert.addButton(withTitle: "Quit Without Saving").hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return .terminateNow }
        settingsWindow.showCodeEditor()
        return .terminateCancel
    }

    func showSettings() {
        // The panel says "Click to fix" when the collection can't be read, so land on the fix.
        if state.snapshot.error != nil { state.settingsTab = .streak }
        settingsWindow.show()
    }
}
