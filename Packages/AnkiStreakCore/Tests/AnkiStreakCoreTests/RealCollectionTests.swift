import XCTest
@testable import AnkiStreakCore

/// Smoke test against the user's actual collection. Skipped when the file is missing or Anki is running.
final class RealCollectionTests: XCTestCase {
    func testReadRealCollection() throws {
        let path = AppPaths.defaultCollectionPath()
        try XCTSkipUnless(FileManager.default.fileExists(atPath: path), "no collection at \(path)")
        let r = try AnkiReader.read(collectionPath: path)
        let snap = StreakEngine.compute(.init(reviewTimestampsMs: r.reviewTimestampsMs, rollover: r.rollover, minReviews: 1))
        print("REAL COLLECTION → rollover=\(r.rollover) reviews=\(r.reviewTimestampsMs.count) streak=\(snap.streak) longest=\(snap.longestStreak) today=\(snap.todayReviews) last=\(snap.lastStudied ?? "-") status=\(snap.status)")
        XCTAssertGreaterThan(r.reviewTimestampsMs.count, 0)
        XCTAssertTrue((0...23).contains(r.rollover))
    }
}
