import Foundation
import AnkiStreakCore

/// Unsaved edits from the code editor, one per file, kept until they are saved or discarded.
@MainActor
final class CodeDrafts: ObservableObject {
    struct Key: Hashable { var themeID: String; var file: String }
    struct Draft: Equatable {
        var text: String
        /// What the file contained when the edit began, to notice changes made elsewhere since.
        var base: String
    }

    @Published private(set) var drafts: [Key: Draft] = [:]

    nonisolated init() {}

    var isEmpty: Bool { drafts.isEmpty }
    subscript(key: Key) -> Draft? { drafts[key] }
    func contains(themeID: String) -> Bool { drafts.keys.contains { $0.themeID == themeID } }

    func edit(_ key: Key, text: String, onDisk: String) {
        if text == onDisk { drafts[key] = nil }
        else { drafts[key] = Draft(text: text, base: drafts[key]?.base ?? onDisk) }
    }

    func discard(_ key: Key) { drafts[key] = nil }
    func discard(themeID: String) { drafts = drafts.filter { $0.key.themeID != themeID } }

    /// Saving a built-in theme makes a copy; its other unsaved files belong to the copy from then on.
    func move(from original: Theme, to copy: Theme) {
        for (key, draft) in drafts where key.themeID == original.id {
            drafts[key] = nil
            var moved = draft
            if key.file == "theme.json" { moved.text = Self.manifestText(draft.text, from: original, for: copy) }
            drafts[Key(themeID: copy.id, file: key.file)] = moved
        }
    }

    /// The manifest an edit describes, with the copy's own id and name.
    private static func manifestText(_ text: String, from original: Theme, for copy: Theme) -> String {
        guard var m = try? JSONDecoder().decode(ThemeManifest.self, from: Data(text.utf8)) else { return text }
        m.id = copy.id
        if m.name == original.manifest.name { m.name = copy.manifest.name }
        m.author = copy.manifest.author
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? enc.encode(m)).map { String(decoding: $0, as: UTF8.self) } ?? text
    }

    func summary(themes: [Theme]) -> String {
        drafts.keys.map { key in "\(themes.first { $0.id == key.themeID }?.manifest.name ?? key.themeID) \(key.file)" }
            .sorted().formatted()
    }
}
