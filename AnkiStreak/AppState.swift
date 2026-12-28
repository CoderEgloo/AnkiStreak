import Foundation
import Combine
import AnkiStreakCore

enum SettingsTab: Hashable { case themes, streak, panel }

/// Single source of truth shared by the agent, the panel and the settings UI.
@MainActor
final class AppState: ObservableObject {
    @Published var settings: AppSettings {
        didSet { scheduleSave() }
    }
    @Published var snapshot: Snapshot
    @Published var themes: ThemeStore
    @Published var lastReadError: String?
    @Published var launchAtLogin: Bool = LoginItem.isEnabled {
        didSet { if launchAtLogin != oldValue { LoginItem.set(enabled: launchAtLogin); launchAtLogin = LoginItem.isEnabled } }
    }

    @Published var settingsTab: SettingsTab = .themes
    /// Theme open in the code editor.
    @Published var codeThemeID = ""
    let drafts = CodeDrafts()

    private var themesObserver: AnyCancellable?
    private var saveWork: DispatchWorkItem?

    init() {
        let s = SettingsStore.load()
        settings = s
        snapshot = SettingsStore.loadSnapshot() ?? Snapshot()
        themes = ThemeStore()
        themes.installBuiltInsIfNeeded()
        themes.reload()
        // ThemeStore is a nested ObservableObject, so pass its changes on to views watching AppState.
        themesObserver = themes.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        if themes.theme(id: s.themeID) == nil, let first = themes.themes.first {
            settings.themeID = first.manifest.id
        }
    }

    /// The manifest for the currently selected theme, falling back to the first available.
    var activeTheme: Theme? {
        themes.theme(id: settings.themeID) ?? themes.themes.first
    }

    func knobValues(for theme: Theme) -> [String: KnobValue] {
        theme.manifest.resolvedKnobs(overrides: settings.knobs[theme.manifest.id] ?? [:])
    }

    func setKnob(_ key: String, value: KnobValue, themeID: String) {
        var perTheme = settings.knobs[themeID] ?? [:]
        perTheme[key] = value
        settings.knobs[themeID] = perTheme
    }

    /// Moves an uploaded image to the Trash and clears it from every theme that used it.
    func deleteUpload(_ name: String) throws {
        try themes.trashUpload(name)
        for (themeID, values) in settings.knobs {
            for (key, value) in values where value == .string(name) { settings.knobs[themeID]?[key] = .null }
        }
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let s = settings
        let work = DispatchWorkItem {
            do { try SettingsStore.save(s) } catch { NSLog("AnkiStreak: failed to save settings: \(error)") }
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    func saveNow() {
        saveWork?.cancel()
        try? SettingsStore.save(settings)
    }
}
