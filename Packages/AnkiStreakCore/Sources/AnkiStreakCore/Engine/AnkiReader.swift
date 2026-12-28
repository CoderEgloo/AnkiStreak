import Foundation
import SQLite3

public enum AnkiReaderError: LocalizedError {
    case fileNotFound(String)
    case openFailed(String)
    case queryFailed(String)

    public var errorDescription: String? {
        switch self {
        case .fileNotFound(let p): return "Collection not found at \(p)"
        case .openFailed(let m): return "Could not open collection: \(m)"
        case .queryFailed(let m): return "Query failed: \(m)"
        }
    }
}

/// Read-only access to an Anki `collection.anki2` SQLite file.
///
/// Opens with `immutable=1`, which bypasses SQLite locking entirely. That is only safe when Anki
/// is NOT running (Anki holds the collection with `locking_mode=exclusive`, and would otherwise be
/// mid-write). Callers must check for a running Anki before calling `read`.
public struct AnkiReader {
    public struct Result {
        public var reviewTimestampsMs: [Int64]
        public var rollover: Int
    }

    /// Anki desktop bundle identifiers (current, then older releases), used by callers to detect a running instance.
    public static let ankiBundleIDs = ["net.ankiweb.anki", "net.ankiweb.dtop"]

    /// revlog.type values that are not real study events (4 = manual reschedule, 5 = reset).
    static let excludedTypes = "(4, 5)"

    public static func read(collectionPath: String) throws -> Result {
        guard FileManager.default.fileExists(atPath: collectionPath) else {
            throw AnkiReaderError.fileNotFound(collectionPath)
        }
        let encodedPath = collectionPath.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? collectionPath
        let uri = "file:\(encodedPath)?mode=ro&immutable=1"

        var db: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI
        guard sqlite3_open_v2(uri, &db, flags, nil) == SQLITE_OK, let db else {
            let msg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown"
            if let db { sqlite3_close(db) }
            throw AnkiReaderError.openFailed(msg)
        }
        defer { sqlite3_close(db) }

        let timestamps = try queryInts(db, "SELECT id FROM revlog WHERE type NOT IN \(excludedTypes) ORDER BY id")
        let rollover = readRollover(db)
        return Result(reviewTimestampsMs: timestamps, rollover: rollover)
    }

    private static func queryInts(_ db: OpaquePointer, _ sql: String) throws -> [Int64] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw AnkiReaderError.queryFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        var out: [Int64] = []
        out.reserveCapacity(4096)
        while true {
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_ROW { out.append(sqlite3_column_int64(stmt, 0)) }
            else if rc == SQLITE_DONE { break }
            else { throw AnkiReaderError.queryFailed(String(cString: sqlite3_errmsg(db))) }
        }
        return out
    }

    /// Anki stores `rollover` in the `config` table as a JSON-encoded integer blob (schema ≥ 14).
    /// Older collections keep it inside `col.conf` JSON. Defaults to 4 (Anki's default).
    private static func readRollover(_ db: OpaquePointer) -> Int {
        if let s = queryText(db, "SELECT CAST(val AS TEXT) FROM config WHERE key = 'rollover'"),
           let v = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)), (0...23).contains(v) {
            return v
        }
        if let conf = queryText(db, "SELECT conf FROM col LIMIT 1"),
           let data = conf.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let v = obj["rollover"] as? Int, (0...23).contains(v) {
            return v
        }
        return 4
    }

    private static func queryText(_ db: OpaquePointer, _ sql: String) -> String? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return nil }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW, let c = sqlite3_column_text(stmt, 0) else { return nil }
        return String(cString: c)
    }
}
