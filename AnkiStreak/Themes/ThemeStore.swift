import AppKit
import Combine
import CoreServices
import ImageIO
import UniformTypeIdentifiers
import AnkiStreakCore

struct Theme: Identifiable, Equatable {
    let manifest: ThemeManifest
    let directory: URL
    let isBuiltIn: Bool
    var id: String { manifest.id }
    var indexURL: URL { directory.appendingPathComponent("index.html") }
    var thumbnailURL: URL? {
        let u = directory.appendingPathComponent("thumbnail.png")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
}

/// Manages `~/Library/Application Support/AnkiStreak/Themes/`.
/// Built-in themes ship in the app bundle and are copied here so the user can edit them in place.
@MainActor
final class ThemeStore: ObservableObject {
    @Published private(set) var themes: [Theme] = []
    /// id → decode error, for themes whose theme.json is broken (shown in the Code editor).
    @Published private(set) var brokenThemes: [String: String] = [:]
    /// Bumped whenever a file inside the themes root changes; observers reload their web views.
    @Published private(set) var changeCounter: Int = 0

    static let builtInIDs = ["ascii-art", "minimal", "matrix", "emoji-diagonal", "editorial", "ocean", "synthwave",
                             "heatmap", "calendar", "chain", "e-ink", "nixie"]
    static let editableFiles = ["index.html", "style.css", "script.js", "theme.json"]

    private var watcher: FSEventsWatcher?
    private var reloadWork: DispatchWorkItem?

    init() {
        watcher = FSEventsWatcher(path: AppPaths.themesRoot.path) { [weak self] paths in
            Task { @MainActor in self?.filesChanged(paths) }
        }
    }

    // MARK: Discovery

    func theme(id: String) -> Theme? { themes.first { $0.id == id } }

    var bundledThemesRoot: URL? { Bundle.main.resourceURL?.appendingPathComponent("Themes", isDirectory: true) }
    var bundledSDKRoot: URL? { Bundle.main.resourceURL?.appendingPathComponent("theme-sdk", isDirectory: true) }

    func reload() {
        let fm = FileManager.default
        var found: [Theme] = []
        var broken: [String: String] = [:]
        let dirs = (try? fm.contentsOfDirectory(at: AppPaths.themesRoot, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for dir in dirs {
            guard (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                  !dir.lastPathComponent.hasPrefix("_"), !dir.lastPathComponent.hasPrefix(".") else { continue }
            let manifestURL = dir.appendingPathComponent("theme.json")
            guard fm.fileExists(atPath: manifestURL.path) else { continue }
            do {
                let m = try JSONDecoder().decode(ThemeManifest.self, from: Data(contentsOf: manifestURL))
                guard fm.fileExists(atPath: dir.appendingPathComponent("index.html").path) else {
                    broken[dir.lastPathComponent] = "index.html is missing"; continue
                }
                found.append(Theme(manifest: m, directory: dir, isBuiltIn: Self.builtInIDs.contains(m.id)))
            } catch {
                broken[dir.lastPathComponent] = Self.describe(error)
            }
        }
        // Built-ins first in canonical order, then user themes alphabetically.
        themes = found.sorted { a, b in
            let ia = Self.builtInIDs.firstIndex(of: a.id) ?? Int.max
            let ib = Self.builtInIDs.firstIndex(of: b.id) ?? Int.max
            if ia != ib { return ia < ib }
            return a.manifest.name.localizedCaseInsensitiveCompare(b.manifest.name) == .orderedAscending
        }
        brokenThemes = broken
    }

    static func describe(_ error: Error) -> String {
        if let e = error as? ThemeManifestError { return e.localizedDescription }
        if let e = error as? DecodingError {
            switch e {
            case .keyNotFound(let k, _): return "theme.json is missing \"\(k.stringValue)\""
            case .typeMismatch(_, let ctx), .valueNotFound(_, let ctx): return "theme.json: \(ctx.debugDescription)"
            case .dataCorrupted(let ctx):
                if let u = ctx.underlyingError as? ThemeManifestError { return u.localizedDescription }
                return "theme.json is not valid JSON"
            @unknown default: return e.localizedDescription
            }
        }
        return error.localizedDescription
    }

    /// Copies bundled themes that aren't present yet, plus the theme SDK (always refreshed).
    func installBuiltInsIfNeeded(force: Bool = false) {
        let fm = FileManager.default
        try? AppPaths.ensureDirectories()
        if let sdk = bundledSDKRoot {
            let dst = AppPaths.themesRoot.appendingPathComponent("_sdk", isDirectory: true)
            try? fm.removeItem(at: dst)
            try? fm.copyItem(at: sdk, to: dst)
        }
        guard let src = bundledThemesRoot else { return }
        // The starter template for "New Theme" is always refreshed from the bundle.
        let starterDst = AppPaths.themesRoot.appendingPathComponent("_starter", isDirectory: true)
        try? fm.removeItem(at: starterDst)
        try? fm.copyItem(at: src.appendingPathComponent("_starter", isDirectory: true), to: starterDst)
        for id in Self.builtInIDs {
            let from = src.appendingPathComponent(id, isDirectory: true)
            let to = AppPaths.themesRoot.appendingPathComponent(id, isDirectory: true)
            guard fm.fileExists(atPath: from.path) else { continue }
            if fm.fileExists(atPath: to.path) {
                if !force { continue }
                try? fm.removeItem(at: to)
            }
            do { try fm.copyItem(at: from, to: to) } catch { NSLog("AnkiStreak: copy theme \(id) failed: \(error)") }
        }
        reload()
    }

    // MARK: Editing

    /// Creates a new theme from the bundled starter template.
    @discardableResult
    func createTheme(named name: String) throws -> Theme {
        let fm = FileManager.default
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var slug = trimmed.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
        slug = slug.replacingOccurrences(of: "-+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        if slug.isEmpty { slug = "my-theme" }
        var id = slug, n = 2
        while fm.fileExists(atPath: AppPaths.themesRoot.appendingPathComponent(id).path) { id = "\(slug)-\(n)"; n += 1 }
        let starter = AppPaths.themesRoot.appendingPathComponent("_starter", isDirectory: true)
        let dst = AppPaths.themesRoot.appendingPathComponent(id, isDirectory: true)
        try fm.copyItem(at: starter, to: dst)
        var m = try JSONDecoder().decode(ThemeManifest.self, from: Data(contentsOf: dst.appendingPathComponent("theme.json")))
        m.id = id
        m.name = trimmed.isEmpty ? "New Theme" : trimmed
        m.author = NSFullUserName()
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(m).write(to: dst.appendingPathComponent("theme.json"), options: .atomic)
        reload()
        guard let t = theme(id: id) else { throw CocoaError(.fileReadCorruptFile) }
        return t
    }

    /// Duplicates a theme into a new user-owned folder and returns the new theme.
    @discardableResult
    func duplicate(_ theme: Theme) throws -> Theme {
        let fm = FileManager.default
        var newID = theme.id + "-copy"
        var n = 2
        while fm.fileExists(atPath: AppPaths.themesRoot.appendingPathComponent(newID).path) {
            newID = "\(theme.id)-copy-\(n)"; n += 1
        }
        let dst = AppPaths.themesRoot.appendingPathComponent(newID, isDirectory: true)
        try fm.copyItem(at: theme.directory, to: dst)
        var m = theme.manifest
        m.id = newID
        m.name = theme.manifest.name + " Copy"
        m.author = NSFullUserName()
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(m).write(to: dst.appendingPathComponent("theme.json"), options: .atomic)
        try? fm.removeItem(at: dst.appendingPathComponent("thumbnail.png"))
        reload()
        guard let t = self.theme(id: newID) else { throw CocoaError(.fileReadCorruptFile) }
        return t
    }

    func delete(_ theme: Theme) throws {
        guard !theme.isBuiltIn else { return }
        try FileManager.default.trashItem(at: theme.directory, resultingItemURL: nil)
        reload()
    }

    func readFile(_ name: String, of theme: Theme) -> String {
        (try? String(contentsOf: theme.directory.appendingPathComponent(name), encoding: .utf8)) ?? ""
    }

    func writeFile(_ name: String, contents: String, of theme: Theme) throws {
        if name == "theme.json" {
            // Validate before writing so a typo can't hide the theme.
            _ = try JSONDecoder().decode(ThemeManifest.self, from: Data(contents.utf8))
        }
        try contents.write(to: theme.directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
        reload()
        changeCounter += 1 // our own writes are ignored by the FSEvents stream (IgnoreSelf)
    }

    func reveal(_ theme: Theme) {
        NSWorkspace.shared.activateFileViewerSelecting([theme.directory])
    }

    // MARK: Uploaded images

    /// Copies an image into `_uploads/`, downscaled so the longest edge is ≤ 2000 px. Returns the file name.
    func importImage(from url: URL) throws -> String {
        try AppPaths.ensureDirectories()
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw CocoaError(.fileReadCorruptFile) }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 2000,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { throw CocoaError(.fileReadCorruptFile) }
        let hasAlpha = [CGImageAlphaInfo.first, .last, .premultipliedFirst, .premultipliedLast].contains(cg.alphaInfo)
        let type: UTType = hasAlpha ? .png : .jpeg
        let name = UUID().uuidString.lowercased() + (hasAlpha ? ".png" : ".jpg")
        let dst = AppPaths.uploads.appendingPathComponent(name)
        guard let dest = CGImageDestinationCreateWithURL(dst as CFURL, type.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
        return name
    }

    func uploadedImages() -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: AppPaths.uploads.path)) ?? []
        return files.filter { !$0.hasPrefix(".") }.sorted()
    }

    func deleteUpload(_ name: String) {
        try? FileManager.default.removeItem(at: AppPaths.uploads.appendingPathComponent(name))
        objectWillChange.send()
    }

    nonisolated static func uploadURL(_ name: String) -> URL { AppPaths.uploads.appendingPathComponent(name) }

    // MARK: Watching

    private func filesChanged(_ paths: [String]) {
        reloadWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.reload()
            self.changeCounter += 1
        }
        reloadWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }
}

/// FSEvents wrapper delivering file-level change paths for a directory tree.
final class FSEventsWatcher {
    private var stream: FSEventStreamRef?
    private let handler: ([String]) -> Void

    init?(path: String, handler: @escaping ([String]) -> Void) {
        self.handler = handler
        var ctx = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                       retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, eventPaths, _, _ in
            guard let info else { return }
            let me = Unmanaged<FSEventsWatcher>.fromOpaque(info).takeUnretainedValue()
            let paths = unsafeBitCast(eventPaths, to: NSArray.self) as? [String] ?? []
            me.handler(Array(paths.prefix(count)))
        }
        guard let s = FSEventStreamCreate(nil, callback, &ctx, [path] as CFArray,
                                          FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3,
                                          UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagIgnoreSelf)) else { return nil }
        stream = s
        FSEventStreamSetDispatchQueue(s, DispatchQueue.global(qos: .utility))
        FSEventStreamStart(s)
    }

    deinit {
        if let s = stream { FSEventStreamStop(s); FSEventStreamInvalidate(s); FSEventStreamRelease(s) }
    }
}
