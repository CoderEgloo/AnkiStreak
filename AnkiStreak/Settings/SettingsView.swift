import SwiftUI
import AnkiStreakCore

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    let agent: StreakAgent

    var body: some View {
        TabView(selection: $state.settingsTab) {
            ThemesSection().tabItem { Label("Themes", systemImage: "paintpalette") }.tag(SettingsTab.themes)
            StreakSection(agent: agent).tabItem { Label("Streak", systemImage: "flame") }.tag(SettingsTab.streak)
            PanelSection().tabItem { Label("Panel", systemImage: "macwindow") }.tag(SettingsTab.panel)
        }
        .frame(minWidth: 800, minHeight: 580)
    }
}

// MARK: - Streak

struct StreakSection: View {
    @EnvironmentObject var state: AppState
    let agent: StreakAgent

    var body: some View {
        let s = state.snapshot
        Form {
            Section("Anki collection") {
                HStack {
                    TextField("File", text: $state.settings.streak.collectionPath)
                    Button("Choose…", action: choose)
                }
                LabeledContent {
                    Button("Refresh Now") { agent.refresh(reason: "manual") }.disabled(s.ankiRunning)
                } label: {
                    status
                    Text("Last read \(s.computedAt.formatted(date: .abbreviated, time: .shortened))")
                }
                Text("Anki locks its collection while it's open, so your numbers update after you quit Anki. AnkiStreak never changes the collection.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("What counts as a study day") {
                Stepper(value: $state.settings.streak.minReviews, in: 1...1000) {
                    LabeledContent("Minimum reviews per day", value: "\(state.settings.streak.minReviews)")
                }
                Text("Days start at \(rolloverTime), the time set in Anki. Yesterday keeps your streak alive until then. Manual reschedules and resets don't count as reviews.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Your numbers") {
                LabeledContent("Streak", value: days(s.streak))
                LabeledContent("Today", value: statusText)
                LabeledContent("Longest streak", value: days(s.longestStreak))
                LabeledContent("Reviews today", value: s.todayReviews.formatted())
                LabeledContent("Total reviews", value: s.totalReviews.formatted())
                LabeledContent("Last studied", value: lastStudied)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder var status: some View {
        if let err = state.lastReadError {
            Label(err, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
        } else if state.snapshot.ankiRunning {
            Label("Anki is open. Quit it to update.", systemImage: "lock.fill").foregroundStyle(.orange)
        } else if state.snapshot.dbReadable {
            Label("Up to date", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            Label("Not read yet", systemImage: "circle.dashed").foregroundStyle(.secondary)
        }
    }

    var statusText: String {
        switch state.snapshot.status {
        case .safe: return "Studied, streak is safe"
        case .atRisk: return "At risk, study before \(rolloverTime)"
        case .broken: return "No active streak"
        }
    }

    var rolloverTime: String {
        let date = Calendar.current.date(bySettingHour: state.snapshot.rollover, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    var lastStudied: String {
        guard let day = state.snapshot.lastStudied else { return "Never" }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        return parser.date(from: day)?.formatted(date: .abbreviated, time: .omitted) ?? day
    }

    func days(_ n: Int) -> String { n == 1 ? "1 day" : "\(n.formatted()) days" }

    func choose() {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.canChooseDirectories = false
        p.allowsMultipleSelection = false
        p.showsHiddenFiles = true
        p.directoryURL = AppPaths.ankiBase
        p.message = "Select your Anki collection.anki2"
        if p.runModal() == .OK, let url = p.url {
            state.settings.streak.collectionPath = url.path
        }
    }
}

// MARK: - Panel

struct PanelSection: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section("Position") {
                Picker("Display", selection: displayBinding) {
                    Text("Main display").tag(UInt32?.none)
                    ForEach(NSScreen.screens, id: \.displayID) { s in
                        Text(s.displayName).tag(s.displayID)
                    }
                }
                Picker("Anchor corner", selection: $state.settings.panel.anchor) {
                    ForEach(PanelAnchor.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                LabeledContent("Horizontal offset") {
                    HStack { TextField("", value: $state.settings.panel.offsetX, format: .number).frame(width: 70); Text("pt") }
                }
                LabeledContent("Vertical offset") {
                    HStack { TextField("", value: $state.settings.panel.offsetY, format: .number).frame(width: 70); Text("pt") }
                }
                Toggle("Lock position", isOn: $state.settings.panel.locked)
                Text("When unlocked, drag the panel to move it. The offsets above update to match.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Appearance") {
                Picker("Layer", selection: $state.settings.panel.layer) {
                    ForEach(PanelLayer.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                LabeledContent("Opacity") {
                    Slider(value: $state.settings.panel.opacity, in: 0.2...1).frame(width: 180)
                }
                Toggle("Animate themes", isOn: $state.settings.panel.animations)
                Text("Off renders every theme as a still image — no CPU use while idle.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Override theme size", isOn: sizeOverrideOn)
                if let _ = state.settings.panel.sizeOverride {
                    LabeledContent("Size") {
                        HStack {
                            TextField("W", value: widthBinding, format: .number).frame(width: 60)
                            Text("×")
                            TextField("H", value: heightBinding, format: .number).frame(width: 60)
                            Text("pt")
                        }
                    }
                }
            }
            Section("Startup") {
                Toggle("Launch at login", isOn: $state.launchAtLogin)
                Text("AnkiStreak has no Dock icon. Right-click the panel to switch themes, refresh, unlock or quit.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    var displayBinding: Binding<UInt32?> {
        Binding(get: { state.settings.panel.displayID }, set: { state.settings.panel.displayID = $0 })
    }
    var sizeOverrideOn: Binding<Bool> {
        Binding(get: { state.settings.panel.sizeOverride != nil },
                set: { on in
                    if on {
                        let s = state.activeTheme?.manifest.size ?? PanelSize(width: 240, height: 120)
                        state.settings.panel.sizeOverride = s
                    } else { state.settings.panel.sizeOverride = nil }
                })
    }
    var widthBinding: Binding<Double> {
        Binding(get: { state.settings.panel.sizeOverride?.width ?? 240 },
                set: { state.settings.panel.sizeOverride?.width = max(40, $0) })
    }
    var heightBinding: Binding<Double> {
        Binding(get: { state.settings.panel.sizeOverride?.height ?? 120 },
                set: { state.settings.panel.sizeOverride?.height = max(20, $0) })
    }
}
