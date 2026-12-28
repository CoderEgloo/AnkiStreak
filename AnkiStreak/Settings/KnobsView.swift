import SwiftUI
import AnkiStreakCore

/// Form sections for a theme's options, generated from the `knobs` in its manifest.
struct KnobsView: View {
    @EnvironmentObject var state: AppState
    let theme: Theme
    @State private var confirmReset = false

    var body: some View {
        let values = state.knobValues(for: theme)
        let hasImage = theme.manifest.knobs.contains { $0.type == .image && !(values[$0.key]?.stringValue ?? "").isEmpty }
        ForEach(KnobGroup.allCases, id: \.self) { group in
            // Image settings do nothing until there is an image.
            let knobs = theme.manifest.knobs.filter { $0.group == group && ($0.group != .background || $0.type == .image || hasImage) }
            if !knobs.isEmpty {
                Section(group.rawValue) {
                    ForEach(knobs, id: \.key) { knob in row(for: knob, value: values[knob.key] ?? .null) }
                }
            }
        }
        if !(state.settings.knobs[theme.id] ?? [:]).isEmpty {
            Section {
                Button("Reset Options…") { confirmReset = true }
                    .confirmationDialog("Reset every option for “\(theme.manifest.name)”?", isPresented: $confirmReset) {
                        Button("Reset Options", role: .destructive) { state.settings.knobs[theme.id] = [:] }
                    } message: { Text("Your text, colors and other choices for this theme go back to the defaults.") }
            }
        }
    }

    @ViewBuilder
    func row(for knob: ThemeKnob, value: KnobValue) -> some View {
        switch knob.type {
        case .multiline, .emojiList, .image:
            VStack(alignment: .leading, spacing: 6) {
                Text(knob.label)
                control(for: knob, value: value)
            }
        default:
            LabeledContent(knob.label) { control(for: knob, value: value) }
        }
    }

    func set(_ knob: ThemeKnob, _ v: KnobValue) { state.setKnob(knob.key, value: v, themeID: theme.id) }

    @ViewBuilder
    func control(for knob: ThemeKnob, value: KnobValue) -> some View {
        switch knob.type {
        case .color:
            ColorPicker(knob.label, selection: Binding(
                get: { Color(hex: value.stringValue ?? "#ffffff") ?? .white },
                set: { set(knob, .string($0.hexString)) }
            ), supportsOpacity: true).labelsHidden()
        case .number:
            HStack {
                Slider(value: Binding(get: { value.numberValue ?? knob.default?.numberValue ?? 0 },
                                      set: { set(knob, .number($0)) }),
                       in: (knob.min ?? 0)...(knob.max ?? 1), step: knob.step ?? 0.01) { Text(knob.label) }
                    .labelsHidden().frame(width: 200)
                Text((value.numberValue ?? 0).formatted(.number.precision(.fractionLength(0...2)))).monospacedDigit().frame(width: 44, alignment: .trailing)
            }
        case .text:
            TextField(knob.label, text: Binding(get: { value.stringValue ?? "" }, set: { set(knob, .string($0)) }))
                .labelsHidden().textFieldStyle(.roundedBorder).frame(maxWidth: 320)
        case .multiline:
            TextEditor(text: Binding(get: { value.stringValue ?? "" }, set: { set(knob, .string($0)) }))
                .font(.system(size: 11, design: .monospaced))
                .autocorrectionDisabled()
                .accessibilityLabel(knob.label)
                .frame(minHeight: 140, maxHeight: 260)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
        case .select:
            Picker(knob.label, selection: Binding(get: { value.stringValue ?? knob.options?.first ?? "" },
                                          set: { set(knob, .string($0)) })) {
                ForEach(knob.options ?? [], id: \.self) { Text($0).tag($0) }
            }.labelsHidden().frame(maxWidth: 240)
        case .bool:
            Toggle(knob.label, isOn: Binding(get: { value.boolValue ?? false }, set: { set(knob, .bool($0)) })).labelsHidden()
        case .emojiList:
            EmojiListField(list: Binding(get: { value.listValue ?? [] }, set: { set(knob, .stringList($0)) }))
        case .image:
            ImageKnob(fileName: Binding(get: { value.stringValue ?? "" },
                                        set: { set(knob, $0.isEmpty ? .null : .string($0)) }))
        }
    }
}

struct EmojiListField: View {
    @Binding var list: [String]
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("Emojis", text: $text, prompt: Text("🔥 📚 ✨"))
                .labelsHidden().textFieldStyle(.roundedBorder).frame(maxWidth: 320)
                .onAppear { text = list.joined(separator: " ") }
                .onChange(of: text) { _, new in
                    let parts = new.split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init).filter { !$0.isEmpty }
                    if parts != list { list = parts }
                }
                .onChange(of: list) { _, new in
                    let joined = new.joined(separator: " ")
                    if joined != text.replacingOccurrences(of: ",", with: " ").split(separator: " ").joined(separator: " ") { text = joined }
                }
            Text("Separate emojis with spaces. Press ⌃⌘Space for the emoji picker.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Image knob: pick from uploads, add a new one, clear.
struct ImageKnob: View {
    @EnvironmentObject var state: AppState
    @Binding var fileName: String
    @State private var error: String?
    @State private var confirmDelete: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button("Choose image…", action: choose)
                if !fileName.isEmpty { Button("Clear") { fileName = "" } }
                if fileName.isEmpty { Text("None").font(.caption).foregroundStyle(.secondary) }
            }
            let uploads = state.themes.uploadedImages()
            if !uploads.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(uploads, id: \.self) { name in
                            ZStack(alignment: .topTrailing) {
                                if let img = NSImage(contentsOf: ThemeStore.uploadURL(name)) {
                                    Button { fileName = name } label: {
                                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                                            .frame(width: 72, height: 48).clipShape(RoundedRectangle(cornerRadius: 6))
                                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(name == fileName ? Color.accentColor : .clear, lineWidth: 2))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Use this image").accessibilityAddTraits(name == fileName ? .isSelected : [])
                                }
                                Button { confirmDelete = name } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.white, .black.opacity(0.6))
                                }.buttonStyle(.plain).padding(2).accessibilityLabel("Delete image").help("Delete image")
                            }
                        }
                    }.padding(.vertical, 2)
                }
            }
            if let e = error { Text(e).font(.caption).foregroundStyle(.red) }
        }
        .confirmationDialog("Move this image to the Trash?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }), presenting: confirmDelete) { name in
            Button("Move to Trash", role: .destructive) {
                do { try state.deleteUpload(name); error = nil }
                catch { self.error = "Could not delete the image: \(error.localizedDescription)" }
            }
        } message: { _ in Text("Every theme that uses it goes back to its plain background.") }
    }

    func choose() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.png, .jpeg, .heic, .gif, .tiff, .webP, .image]
        p.allowsMultipleSelection = false
        p.message = "Pick a background image (it will be copied and resized)"
        if p.runModal() == .OK, let url = p.url {
            do { fileName = try state.themes.importImage(from: url); error = nil }
            catch { self.error = "Could not import image: \(error.localizedDescription)" }
        }
    }
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard let v = UInt64(s, radix: 16) else { return nil }
        let r, g, b, a: Double
        switch s.count {
        case 6: (r, g, b, a) = (Double((v >> 16) & 0xff) / 255, Double((v >> 8) & 0xff) / 255, Double(v & 0xff) / 255, 1)
        case 8: (r, g, b, a) = (Double((v >> 24) & 0xff) / 255, Double((v >> 16) & 0xff) / 255, Double((v >> 8) & 0xff) / 255, Double(v & 0xff) / 255)
        default: return nil
        }
        self = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    var hexString: String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .white
        let r = Int(round(ns.redComponent * 255)), g = Int(round(ns.greenComponent * 255))
        let b = Int(round(ns.blueComponent * 255)), a = Int(round(ns.alphaComponent * 255))
        return a == 255 ? String(format: "#%02x%02x%02x", r, g, b) : String(format: "#%02x%02x%02x%02x", r, g, b, a)
    }
}
