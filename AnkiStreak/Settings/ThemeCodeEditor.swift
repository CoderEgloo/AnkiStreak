import SwiftUI
import AnkiStreakCore

/// Editor for a theme's files, in its own window. Saving a built-in theme saves to a copy, so originals stay pristine.
struct ThemeCodeEditor: View {
    @EnvironmentObject var state: AppState
    @ObservedObject var drafts: CodeDrafts
    @State private var file = "index.html"
    @State private var message: String?
    @State private var isError = false
    @State private var showPreview = true
    @State private var previewState: PreviewState = .now

    var theme: Theme? { state.themes.theme(id: state.codeThemeID) }
    var key: CodeDrafts.Key { .init(themeID: state.codeThemeID, file: file) }
    var onDisk: String { theme.map { state.themes.readFile(file, of: $0) } ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            toolbar.padding(10)
            Divider()
            HSplitView {
                editor.frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
                if showPreview {
                    VStack(alignment: .leading, spacing: 10) {
                        FramedThemePreview(theme: theme, previewState: previewState)
                        Picker("State", selection: $previewState) {
                            ForEach(PreviewState.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        Text("Shows saved files. Right-click it and choose Inspect Element to debug.")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text(apiHelp).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    .padding(10)
                    .frame(minWidth: 280, idealWidth: 340, maxWidth: 460)
                }
            }
        }
        .frame(minWidth: 820, minHeight: 480)
        .onChange(of: key) { _, _ in message = nil }
    }

    var toolbar: some View {
        HStack {
            Picker("Theme", selection: $state.codeThemeID) {
                ForEach(state.themes.themes) { t in
                    Text(t.manifest.name + (drafts.contains(themeID: t.id) ? " (unsaved)" : "")).tag(t.id)
                }
            }.labelsHidden().frame(maxWidth: 200)
            Picker("File", selection: $file) {
                ForEach(ThemeStore.editableFiles, id: \.self) { name in
                    let unsaved = drafts[.init(themeID: state.codeThemeID, file: name)] != nil
                    Text(unsaved ? "\(name) •" : name).tag(name)
                }
            }.pickerStyle(.segmented).labelsHidden().frame(maxWidth: 380)
            Spacer()
            Toggle("Preview", isOn: $showPreview).toggleStyle(.checkbox)
            Button("Discard Changes") { drafts.discard(key) }.disabled(drafts[key] == nil)
            Button("Save") { save() }.keyboardShortcut("s", modifiers: .command).disabled(drafts[key] == nil || theme == nil)
        }
    }

    var editor: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let t = theme, t.isBuiltIn {
                note("Built-in theme. Saving creates your own copy and switches to it.", "info.circle")
            }
            if let d = drafts[key], d.base != onDisk {
                note("This file was changed outside this window. Saving replaces that version.", "exclamationmark.triangle")
            }
            TextEditor(text: Binding(
                get: { drafts[key]?.text ?? onDisk },
                set: { drafts.edit(key, text: $0, onDisk: onDisk); message = nil }
            ))
            .font(.system(.body, design: .monospaced))
            .autocorrectionDisabled()
            .disabled(theme == nil)
            .id(key) // a fresh editor per file, so Undo never crosses files
            if let m = message {
                Text(m).font(.caption).foregroundStyle(isError ? .red : .secondary).padding(.horizontal, 10).padding(.bottom, 6)
            }
        }
    }

    func note(_ text: String, _ icon: String) -> some View {
        Label(text, systemImage: icon).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 10).padding(.top, 6)
    }

    func save() {
        guard var t = theme, drafts[key] != nil else { return }
        do {
            if t.isBuiltIn {
                // Check the manifest before copying, so a typo doesn't leave a stray copy behind.
                if file == "theme.json", let text = drafts[key]?.text {
                    _ = try JSONDecoder().decode(ThemeManifest.self, from: Data(text.utf8))
                }
                let copy = try state.themes.duplicate(t)
                drafts.move(from: t, to: copy)
                state.settings.knobs[copy.id] = state.settings.knobs[t.id]
                state.settings.themeID = copy.id
                state.codeThemeID = copy.id
                t = copy
            }
            guard let draft = drafts[key] else { return }
            try state.themes.writeFile(file, contents: draft.text, of: t)
            drafts.discard(key)
            isError = false
            message = "Saved \(file)."
        } catch {
            isError = true
            message = "Not saved. " + ThemeStore.describe(error)
        }
    }

    var apiHelp: String {
        """
        window.streak = { streak, longestStreak, todayReviews, totalReviews, lastStudied, status ("safe" | "atRisk" | "broken"), error, dbReadable, ankiRunning, computedAt, rollover, minReviews, history: [{date, count}] (91 days), todayDate, config: {your options}, theme, panel }
        Listen for the window event 'streak:update' (event.detail) to re-render.
        """
    }
}
