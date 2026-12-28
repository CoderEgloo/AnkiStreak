import AppKit
import Combine
import CoreServices
import CryptoKit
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
    /// id → decode error, for themes whose theme.json is broken (shown under the theme list).
    @Published private(set) var brokenThemes: [String: String] = [:]
    /// Built-in themes whose files differ from the ones in the app.
    @Published private(set) var editedBuiltIns: Set<String> = []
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
        editedBuiltIns = Set(Self.builtInIDs.filter { id in
            let folder = AppPaths.themesRoot.appendingPathComponent(id)
            guard fm.fileExists(atPath: folder.path), let bundled = bundledThemesRoot else { return false }
            return Self.fingerprint(folder) != Self.fingerprint(bundled.appendingPathComponent(id))
        })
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

    /// Copies bundled themes that aren't present yet, updates the ones nobody has edited, and refreshes the theme SDK.
    func installBuiltInsIfNeeded() {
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
        var installed = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: Self.installedRecord))) ?? [:]
        for id in Self.builtInIDs {
            let from = src.appendingPathComponent(id, isDirectory: true)
            let to = AppPaths.themesRoot.appendingPathComponent(id, isDirectory: true)
            guard let latest = Self.fingerprint(from) else { continue }
            if fm.fileExists(atPath: to.path) {
                let current = Self.fingerprint(to)
                // Only replace a folder that is exactly what some version of the app put there.
                guard current != latest, let current,
                      current == installed[id] || current == Self.firstReleaseFingerprints[id] else {
                    if current == latest { installed[id] = latest }
                    continue
                }
                do { try fm.removeItem(at: to) } catch { NSLog("AnkiStreak: update theme \(id) failed: \(error)"); continue }
            }
            do { try fm.copyItem(at: from, to: to); installed[id] = latest } catch { NSLog("AnkiStreak: copy theme \(id) failed: \(error)") }
        }
        try? JSONEncoder().encode(installed).write(to: Self.installedRecord, options: .atomic)
        reload()
    }

    /// Puts built-in themes back to the versions in the app. Edited folders go to the Trash, not away for good.
    func restoreBuiltIns(_ ids: some Sequence<String>) throws {
        for id in ids {
            let folder = AppPaths.themesRoot.appendingPathComponent(id, isDirectory: true)
            if FileManager.default.fileExists(atPath: folder.path) {
                try FileManager.default.trashItem(at: folder, resultingItemURL: nil)
            }
        }
        installBuiltInsIfNeeded()
        changeCounter += 1
    }

    private static var installedRecord: URL { AppPaths.themesRoot.appendingPathComponent(".installed.json") }

    /// Hash of a theme's files, or nil if one is missing. Any extra file counts as an edit.
    private static func fingerprint(_ dir: URL) -> String? {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return nil }
        var hash = SHA256()
        for name in names.filter({ !$0.hasPrefix(".") }).sorted() {
            guard let data = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
            hash.update(data: Data(name.utf8) + [0] + data + [0])
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Version 0.1.0 didn't record what it installed, so its fingerprints are listed here.
    private static let firstReleaseFingerprints = [
        "ascii-art": "f17cb01e3475035df88a16c247cc6f2c877fbdba6e1e79b9273bd838da5b426f",
        "calendar": "76e1a373853a8e69b9b9979fffaacf82858f5ad0df8c936dee56dec237e57792",
        "chain": "20ce2e3dcb163ad958e7936f9c0fe2a40dc7ad73f59560c9d551c3abfabade53",
        "e-ink": "325c91c59f93f67534544ae3e7452af7f3b4eed2797bf3990df3ee9611c78235",
        "editorial": "eeb53cee703766ab916981b1b8007240547846a70da64efb11e9ed3682528cf6",
        "emoji-diagonal": "9e987d86a7f5974629b86b9c987f230f62834d0b26165edbb6bc446c1fd83d43",
        "heatmap": "ba7d4b57fd42289ae07fba7b239faac4ced3f19f5a117277e8189d3091d292d0",
        "matrix": "b59c4dd6d86ebf39f7fc09bfdfdbd3b48042c67f2cb2cac346c994bc56368845",
        "minimal": "7d80da479bba9df9ff61e65a1e16ee232ad471df14ad1e1a5c6cda13229af3a3",
        "nixie": "e78c987d78223afa5b8f6b73f49ff811ae9aeb9410a9e9b89870250b2ede16c7",
        "ocean": "17dcc3123f202a7fa473dac9712b49be56bf7093701e79d69fb62380356b8404",
        "synthwave": "8bad1b85e8c954d2cace2d2367a1ff6b149c36e9309e509f79a700e983c546d7",
    ]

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
            let m = try JSONDecoder().decode(ThemeManifest.self, from: Data(contents.utf8))
            guard m.id == theme.id else { throw ThemeManifestError.changedID(theme.id) }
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

    func trashUpload(_ name: String) throws {
        try FileManager.default.trashItem(at: Self.uploadURL(name), resultingItemURL: nil)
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
