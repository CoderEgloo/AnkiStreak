import SwiftUI
import AnkiStreakCore

/// In-app editor for a theme's files. Editing a built-in theme first duplicates it so originals stay pristine.
struct ThemeCodeEditor: View {
    @EnvironmentObject var state: AppState
    @State private var themeID: String = ""
    @State private var file: String = "index.html"
    @State private var text: String = ""
    @State private var dirty = false
    @State private var message: String?
    @State private var isError = false
    @State private var showPreview = true

    var theme: Theme? { state.themes.theme(id: themeID) }

    var body: some View {
        VStack(spacing: 0) {
            toolbar.padding(10)
            Divider()
            HSplitView {
                editor.frame(minWidth: 320)
                if showPreview {
                    VStack(alignment: .leading) {
                        Text("Preview (right-click → Inspect Element for Web Inspector)").font(.caption).foregroundStyle(.secondary)
                        FramedThemePreview(theme: theme)
                        Spacer()
                        Text(apiHelp).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    .padding(10)
                    .frame(minWidth: 260, idealWidth: 320)
                }
            }
        }
        .onAppear { if themeID.isEmpty { themeID = state.settings.themeID }; loadFile() }
        .onChange(of: themeID) { _, _ in loadFile() }
        .onChange(of: file) { _, _ in loadFile() }
        .onChange(of: state.themes.changeCounter) { _, _ in if !dirty { loadFile() } }
        .onChange(of: state.settings.themeID) { _, new in if !dirty { themeID = new } }
    }

    var toolbar: some View {
        HStack {
            Picker("Theme", selection: $themeID) {
                ForEach(state.themes.themes) { Text($0.manifest.name).tag($0.id) }
            }.frame(maxWidth: 220)
            Picker("File", selection: $file) {
                ForEach(ThemeStore.editableFiles, id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented).frame(maxWidth: 360)
            Spacer()
            Toggle("Preview", isOn: $showPreview).toggleStyle(.checkbox)
            if let t = theme { Button("Reveal") { state.themes.reveal(t) } }
            Button("Save") { save() }.keyboardShortcut("s", modifiers: .command).disabled(!dirty || theme == nil)
        }
    }

    var editor: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let t = theme, t.isBuiltIn {
                Label("Built-in theme — saving creates an editable copy and switches to it.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 10).padding(.top, 6)
            }
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .autocorrectionDisabled()
                .onChange(of: text) { _, _ in dirty = true; message = nil }
            if let m = message {
                Text(m).font(.caption).foregroundStyle(isError ? .red : .secondary).padding(.horizontal, 10).padding(.bottom, 6)
            }
        }
    }

    func loadFile() {
        guard let t = theme else { text = ""; return }
        text = state.themes.readFile(file, of: t)
        dirty = false
        message = nil
    }

    func save() {
        guard var t = theme else { return }
        do {
            if t.isBuiltIn {
                let copy = try state.themes.duplicate(t)
                state.settings.knobs[copy.id] = state.settings.knobs[t.id]
                t = copy
                themeID = copy.id
                if state.settings.themeID != copy.id { state.settings.themeID = copy.id }
            }
            try state.themes.writeFile(file, contents: text, of: t)
            dirty = false
            isError = false
            message = "Saved \(file) — panel reloaded."
        } catch {
            isError = true
            message = ThemeStore.describe(error)
        }
    }

    var apiHelp: String {
        """
        window.streak = { streak, longestStreak, todayReviews, totalReviews, lastStudied, status ("safe" | "atRisk" | "broken"), ankiRunning, computedAt, rollover, minReviews, history: [{date, count}] (91 days), todayDate, config: {your knobs}, theme, panel }
        Listen for window 'streak:update' (event.detail) to re-render.
        """
    }
}
