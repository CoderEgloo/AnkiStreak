import SwiftUI
import AnkiStreakCore

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    let agent: StreakAgent
    @State private var tab: Tab = .themes

    enum Tab: String, CaseIterable { case data = "Data", streak = "Streak", panel = "Panel", themes = "Themes", code = "Code" }

    var body: some View {
        TabView(selection: $tab) {
            DataSection(agent: agent).tabItem { Label("Data", systemImage: "cylinder") }.tag(Tab.data)
            StreakRuleSection().tabItem { Label("Streak", systemImage: "flame") }.tag(Tab.streak)
            PanelSection().tabItem { Label("Panel", systemImage: "macwindow") }.tag(Tab.panel)
            ThemesSection().tabItem { Label("Themes", systemImage: "paintpalette") }.tag(Tab.themes)
            ThemeCodeEditor().tabItem { Label("Code", systemImage: "chevron.left.forwardslash.chevron.right") }.tag(Tab.code)
        }
        .frame(minWidth: 640, minHeight: 480)
        .onReceive(NotificationCenter.default.publisher(for: .ankiStreakOpenCodeTab)) { _ in tab = .code }
    }
}

// MARK: - Data

struct DataSection: View {
    @EnvironmentObject var state: AppState
    let agent: StreakAgent

    var body: some View {
        Form {
            Section("Anki collection") {
                HStack {
                    TextField("collection.anki2 path", text: $state.settings.streak.collectionPath)
                        .textFieldStyle(.roundedBorder)
                    Button("Choose…", action: choose)
                }
                LabeledContent("Status") {
                    VStack(alignment: .trailing, spacing: 2) {
                        if agent.isAnkiRunning || state.snapshot.ankiRunning {
                            Label("Anki is running — will refresh when it quits", systemImage: "lock.fill").foregroundStyle(.orange)
                        } else if let err = state.lastReadError {
                            Label(err, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        } else if state.snapshot.dbReadable {
                            Label("Read OK", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        } else {
                            Label("Not read yet", systemImage: "circle.dashed").foregroundStyle(.secondary)
                        }
                        Text("Last computed \(state.snapshot.computedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button("Refresh Now") { agent.refresh(reason: "manual") }
            }
            Section("Current numbers") {
                LabeledContent("Streak", value: "\(state.snapshot.streak) days")
                LabeledContent("Status", value: statusText)
                LabeledContent("Longest streak", value: "\(state.snapshot.longestStreak) days")
                LabeledContent("Reviews today", value: "\(state.snapshot.todayReviews)")
                LabeledContent("Total reviews", value: "\(state.snapshot.totalReviews)")
                LabeledContent("Last studied", value: state.snapshot.lastStudied ?? "—")
                LabeledContent("Anki day rollover", value: "\(state.snapshot.rollover):00")
            }
            Section {
                Text("Anki locks its collection while open, so numbers update after you quit Anki (or on the next rollover). Nothing is ever written to the collection.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    var statusText: String {
        switch state.snapshot.status {
        case .safe: return "Safe — studied today"
        case .atRisk: return "At risk — study before rollover"
        case .broken: return "Broken"
        }
    }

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

// MARK: - Streak rule

struct StreakRuleSection: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section("What counts as a study day") {
                Stepper(value: $state.settings.streak.minReviews, in: 1...1000) {
                    LabeledContent("Minimum reviews per day", value: "\(state.settings.streak.minReviews)")
                }
                Text("A day counts toward the streak when you reviewed at least this many cards in that Anki day. Manual reschedules and resets are ignored.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Rule") {
                Text("The streak is the run of consecutive qualifying days ending today. If you haven't studied yet today, yesterday still keeps it alive (\"at risk\") until the next rollover at \(state.snapshot.rollover):00. Days follow Anki's rollover setting, which is read from your collection.")
                    .font(.callout)
            }
        }
        .formStyle(.grouped)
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
                Text("When unlocked, drag the panel with the mouse; the offsets above update automatically.")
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
                Text("AnkiStreak has no Dock icon. Right-click the panel for Refresh, Lock and Quit.")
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
