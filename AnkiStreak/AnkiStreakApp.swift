import AppKit
import AnkiStreakCore

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // LSUIElement: no Dock icon, no menu bar
        app.run()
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

    func showSettings() {
        settingsWindow.show()
    }
}
