import SwiftUI
import AnkiStreakCore

/// Theme list on the left; the selected theme's preview stays put above its scrolling options.
struct ThemesSection: View {
    @EnvironmentObject var state: AppState
    @State private var previewState: PreviewState = .now
    @State private var errorText: String?
    @State private var confirmDelete: Theme?
    @State private var confirmRestore: [Theme]?

    var body: some View {
        HSplitView {
            sidebar.frame(minWidth: 200, idealWidth: 220, maxWidth: 300)
            detail.frame(minWidth: 540, maxWidth: .infinity, maxHeight: .infinity)
        }
        .confirmationDialog("Move “\(confirmDelete?.manifest.name ?? "")” to the Trash?",
                            isPresented: isPresent($confirmDelete), presenting: confirmDelete) { theme in
            Button("Move to Trash", role: .destructive) {
                attempt {
                    try state.themes.delete(theme)
                    state.drafts.discard(themeID: theme.id)
                }
            }
        }
        .confirmationDialog(restoreTitle, isPresented: isPresent($confirmRestore), presenting: confirmRestore) { themes in
            Button("Restore", role: .destructive) { attempt { try state.themes.restoreBuiltIns(themes.map(\.id)) } }
        } message: { themes in
            Text(themes.count == 1
                 ? "Your edited files move to the Trash. The options you set here are kept."
                 : "Your edited files for \(themes.map(\.manifest.name).formatted()) move to the Trash. The options you set here are kept.")
        }
    }

    // MARK: List

    var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: selection) {
                Section("Built-in") {
                    ForEach(state.themes.themes.filter(\.isBuiltIn)) { row($0) }
                }
                let own = state.themes.themes.filter { !$0.isBuiltIn }
                if !own.isEmpty {
                    Section("Yours") { ForEach(own) { row($0) } }
                }
                ForEach(state.themes.brokenThemes.sorted(by: { $0.key < $1.key }), id: \.key) { name, problem in
                    Label("\(name): \(problem)", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
            }
            Divider()
            HStack {
                Button("New Theme…", action: newTheme)
                    .help("Creates a theme from a commented starter and opens its code.")
                Spacer()
                Menu {
                    Button("Restore Edited Built-in Themes…") { confirmRestore = editedThemes }.disabled(editedThemes.isEmpty)
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("More")
            }
            .padding(8)
        }
    }

    func row(_ theme: Theme) -> some View {
        ThemeRow(theme: theme, edited: state.themes.editedBuiltIns.contains(theme.id)).tag(theme.id)
    }

    var selection: Binding<String?> {
        Binding(get: { state.activeTheme?.id }, set: { if let id = $0 { state.settings.themeID = id } })
    }

    // MARK: Selected theme

    @ViewBuilder var detail: some View {
        if let theme = state.activeTheme {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    header(theme)
                    FramedThemePreview(theme: theme, previewState: previewState)
                    PreviewStatePicker(selection: $previewState)
                    if let e = errorText { Text(e).foregroundStyle(.red).font(.caption) }
                }
                .padding([.horizontal, .top], 16)
                .padding(.bottom, 8)
                if theme.manifest.knobs.isEmpty {
                    Text("This theme has no options.").foregroundStyle(.secondary).frame(maxHeight: .infinity)
                } else {
                    Form { KnobsView(theme: theme).id(theme.id) }.formStyle(.grouped)
                }
            }
        } else {
            VStack(spacing: 10) {
                Text("No themes found").font(.headline)
                Button("Reinstall Built-in Themes") { state.themes.installBuiltInsIfNeeded() }
            }
        }
    }

    func header(_ theme: Theme) -> some View {
        HStack {
            Text(theme.manifest.name).font(.title3.bold()).lineLimit(1)
            if let a = theme.manifest.author, !a.isEmpty { Text("by \(a)").foregroundStyle(.secondary).lineLimit(1) }
            Spacer()
            Button("Edit Code") { openCode(theme) }
            Menu {
                Button("Duplicate") { duplicate(theme) }
                Button("Reveal in Finder") { state.themes.reveal(theme) }
                Divider()
                if theme.isBuiltIn {
                    Button("Restore Original…") { confirmRestore = [theme] }
                        .disabled(!state.themes.editedBuiltIns.contains(theme.id))
                } else {
                    Button("Delete…", role: .destructive) { confirmDelete = theme }
                }
            } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("More for \(theme.manifest.name)")
        }
    }

    // MARK: Actions

    var editedThemes: [Theme] { state.themes.themes.filter { state.themes.editedBuiltIns.contains($0.id) } }

    var restoreTitle: String {
        guard let themes = confirmRestore else { return "" }
        return themes.count == 1 ? "Restore the original “\(themes[0].manifest.name)”?" : "Restore \(themes.count) built-in themes?"
    }

    func isPresent<T>(_ value: Binding<T?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    func attempt(_ work: () throws -> Void) {
        do { try work(); errorText = nil } catch { errorText = error.localizedDescription }
    }

    func openCode(_ theme: Theme) {
        state.codeThemeID = theme.id
        NotificationCenter.default.post(name: .ankiStreakEditCode, object: nil)
    }

    func newTheme() {
        let alert = NSAlert()
        alert.messageText = "New Theme"
        alert.informativeText = "This creates a small starter theme and opens its code."
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "My Theme"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        attempt {
            let t = try state.themes.createTheme(named: field.stringValue)
            state.settings.themeID = t.id
            openCode(t)
        }
    }

    func duplicate(_ theme: Theme) {
        attempt {
            let t = try state.themes.duplicate(theme)
            state.settings.knobs[t.id] = state.settings.knobs[theme.id]
            state.settings.themeID = t.id
        }
    }
}

struct ThemeRow: View {
    let theme: Theme
    let edited: Bool

    var body: some View {
        let w = theme.manifest.size.width, h = theme.manifest.size.height
        let scale = min(72 / w, 44 / h)
        HStack(spacing: 10) {
            // A scaled-down still of the real theme.
            ThemePreview(theme: theme, interactive: false, still: true)
                .frame(width: w, height: h)
                .scaleEffect(scale)
                .frame(width: 72, height: 44)
                .background(.gray.opacity(0.45), in: RoundedRectangle(cornerRadius: 5)) // keeps light text on clear themes readable
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(theme.manifest.name).lineLimit(1)
                if edited { Text("Edited").font(.caption).foregroundStyle(.secondary) }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension Notification.Name {
    static let ankiStreakEditCode = Notification.Name("AnkiStreakEditCode")
}
