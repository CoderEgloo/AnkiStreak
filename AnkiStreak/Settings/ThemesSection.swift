import SwiftUI
import AnkiStreakCore

struct ThemesSection: View {
    @EnvironmentObject var state: AppState
    @State private var errorText: String?
    @State private var confirmDelete: Theme?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                gallery
                if let theme = state.activeTheme {
                    Divider()
                    HStack {
                        Text(theme.manifest.name).font(.title3.bold())
                        if let a = theme.manifest.author { Text("by \(a)").foregroundStyle(.secondary) }
                        Spacer()
                        Button("Duplicate") { duplicate(theme) }
                        Button("Reveal in Finder") { state.themes.reveal(theme) }
                        if !theme.isBuiltIn { Button("Delete…", role: .destructive) { confirmDelete = theme } }
                    }
                    FramedThemePreview(theme: theme)
                    if theme.manifest.knobs.isEmpty {
                        Text("This theme has no options.").foregroundStyle(.secondary)
                    } else {
                        KnobsView(theme: theme)
                    }
                } else {
                    Text("No themes found. Click “Restore built-in themes”.").foregroundStyle(.secondary)
                }
                if let e = errorText { Text(e).foregroundStyle(.red).font(.caption) }
            }
            .padding(20)
        }
        .confirmationDialog("Move “\(confirmDelete?.manifest.name ?? "")” to the Trash?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } })) {
            Button("Move to Trash", role: .destructive) {
                if let t = confirmDelete { do { try state.themes.delete(t) } catch { errorText = error.localizedDescription } }
                confirmDelete = nil
            }
        }
    }

    var gallery: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Themes").font(.headline)
                Spacer()
                Button("New Theme…", action: newTheme)
                    .help("Creates a theme from a commented starter template and opens it in the Code tab.")
                Button("Restore built-in themes") { state.themes.installBuiltInsIfNeeded(force: true) }
                    .help("Overwrites the built-in theme folders with the originals. User themes are untouched.")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                ForEach(state.themes.themes) { theme in
                    ThemeCard(theme: theme, selected: theme.id == state.settings.themeID)
                        .onTapGesture { state.settings.themeID = theme.id }
                }
            }
            if !state.themes.brokenThemes.isEmpty {
                ForEach(state.themes.brokenThemes.sorted(by: { $0.key < $1.key }), id: \.key) { k, v in
                    Label("\(k): \(v)", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
            }
        }
    }

    func newTheme() {
        let alert = NSAlert()
        alert.messageText = "New Theme"
        alert.informativeText = "Name your theme. A folder with a starter index.html / style.css / script.js will be created in your Themes folder."
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "My Theme"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let t = try state.themes.createTheme(named: field.stringValue)
            state.settings.themeID = t.id
            NotificationCenter.default.post(name: .ankiStreakOpenCodeTab, object: t.id)
        } catch { errorText = error.localizedDescription }
    }

    func duplicate(_ theme: Theme) {
        do {
            let t = try state.themes.duplicate(theme)
            state.settings.knobs[t.id] = state.settings.knobs[theme.id]
            state.settings.themeID = t.id
        } catch { errorText = error.localizedDescription }
    }
}

struct ThemeCard: View {
    let theme: Theme
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Live, scaled-down render of the theme (same engine as the panel).
            GeometryReader { geo in
                let w = theme.manifest.size.width, h = theme.manifest.size.height
                let scale = min(geo.size.width / w, 80 / h)
                ThemePreview(theme: theme, interactive: false)
                    .frame(width: w, height: h)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: w * scale, height: h * scale, alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .allowsHitTesting(false)
            HStack {
                Text(theme.manifest.name).font(.callout.weight(.medium)).lineLimit(1)
                Spacer()
                if theme.isBuiltIn { Text("built-in").font(.caption2).foregroundStyle(.secondary) }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.accentColor.opacity(0.15) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: selected ? 2 : 1))
        .contentShape(Rectangle())
    }
}

extension Notification.Name {
    static let ankiStreakOpenCodeTab = Notification.Name("AnkiStreakOpenCodeTab")
}
