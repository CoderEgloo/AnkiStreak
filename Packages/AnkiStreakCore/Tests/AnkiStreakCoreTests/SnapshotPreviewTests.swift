import XCTest
@testable import AnkiStreakCore

final class SnapshotPreviewTests: XCTestCase {
    /// A new user: 91 empty days.
    let empty = Snapshot(minReviews: 5, history: (0..<91).map { DayCount(date: "d\($0)", count: 0) })

    func testNowIsUnchanged() { XCTAssertEqual(empty.previewing(.now), empty) }

    func testSafeFillsTheStreak() {
        let s = empty.previewing(.safe)
        XCTAssertEqual(s.status, .safe)
        XCTAssertEqual(s.streak, 12)
        XCTAssertGreaterThanOrEqual(s.todayReviews, 5)
        XCTAssertTrue(s.history.suffix(12).allSatisfy { $0.count >= 5 })
    }

    func testAtRiskHasNoReviewsToday() {
        let s = empty.previewing(.atRisk)
        XCTAssertEqual(s.status, .atRisk)
        XCTAssertEqual(s.todayReviews, 0)
        XCTAssertGreaterThanOrEqual(s.history[89].count, 5)
    }

    func testBrokenMissesYesterday() {
        let s = empty.previewing(.broken)
        XCTAssertEqual(s.streak, 0)
        XCTAssertEqual(s.history[89].count, 0)
    }

    func testKeepsRealStreakAndHandlesNoHistory() {
        XCTAssertEqual(Snapshot(streak: 200).previewing(.ankiOpen).streak, 200)
        XCTAssertTrue(Snapshot().previewing(.ankiOpen).ankiRunning)
        XCTAssertNotNil(empty.previewing(.unreadable).error)
    }
}
