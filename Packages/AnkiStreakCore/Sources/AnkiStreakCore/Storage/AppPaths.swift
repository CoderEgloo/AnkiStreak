import Foundation

public enum AppPaths {
    public static let appName = "AnkiStreak"

    public static var applicationSupport: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent(appName, isDirectory: true)
    }
    public static var themesRoot: URL { applicationSupport.appendingPathComponent("Themes", isDirectory: true) }
    public static var uploads: URL { themesRoot.appendingPathComponent("_uploads", isDirectory: true) }
    public static var settingsFile: URL { applicationSupport.appendingPathComponent("settings.json") }
    public static var snapshotCache: URL { applicationSupport.appendingPathComponent("snapshot.json") }

    public static func ensureDirectories() throws {
        for dir in [applicationSupport, themesRoot, uploads] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    /// Anki's profile folder. Prefers "User 1", otherwise the first profile with a collection.
    public static var ankiBase: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Anki2", isDirectory: true)
    }

    public static func defaultCollectionPath() -> String {
        let fm = FileManager.default
        let preferred = ankiBase.appendingPathComponent("User 1/collection.anki2")
        if fm.fileExists(atPath: preferred.path) { return preferred.path }
        if let profiles = try? fm.contentsOfDirectory(at: ankiBase, includingPropertiesForKeys: [.isDirectoryKey]) {
            for p in profiles.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                let c = p.appendingPathComponent("collection.anki2")
                if fm.fileExists(atPath: c.path) { return c.path }
            }
        }
        return preferred.path
    }
}

public enum SettingsStore {
    private static var encoder: JSONEncoder {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; e.dateEncodingStrategy = .iso8601; return e
    }
    private static var decoder: JSONDecoder {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }

    public static func load() -> AppSettings {
        if let data = try? Data(contentsOf: AppPaths.settingsFile),
           let s = try? decoder.decode(AppSettings.self, from: data) { return s }
        return AppSettings(streak: StreakSettings(collectionPath: AppPaths.defaultCollectionPath()))
    }

    public static func save(_ settings: AppSettings) throws {
        try AppPaths.ensureDirectories()
        try encoder.encode(settings).write(to: AppPaths.settingsFile, options: .atomic)
    }

    public static func loadSnapshot() -> Snapshot? {
        guard let data = try? Data(contentsOf: AppPaths.snapshotCache) else { return nil }
        return try? decoder.decode(Snapshot.self, from: data)
    }

    public static func saveSnapshot(_ s: Snapshot) throws {
        try AppPaths.ensureDirectories()
        try encoder.encode(s).write(to: AppPaths.snapshotCache, options: .atomic)
    }
}
