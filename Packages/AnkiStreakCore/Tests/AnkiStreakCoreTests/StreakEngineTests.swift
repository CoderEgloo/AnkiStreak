import XCTest
@testable import AnkiStreakCore

final class StreakEngineTests: XCTestCase {
    // Fixed timezone so results don't depend on the machine.
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    /// Instant for a local date/time in the test calendar.
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    func ms(_ date: Date) -> Int64 { Int64(date.timeIntervalSince1970 * 1000) }

    func compute(_ dates: [Date], now: Date, rollover: Int = 4, minReviews: Int = 1) -> Snapshot {
        StreakEngine.compute(.init(reviewTimestampsMs: dates.map(ms), rollover: rollover,
                                   minReviews: minReviews, now: now, calendar: cal))
    }

    func testEmptyRevlog() {
        let s = compute([], now: at(2026, 9, 14))
        XCTAssertEqual(s.streak, 0)
        XCTAssertEqual(s.longestStreak, 0)
        XCTAssertEqual(s.status, .broken)
        XCTAssertNil(s.lastStudied)
        XCTAssertEqual(s.history.count, 91)
        XCTAssertEqual(s.history.last?.date, "2026-09-14")
    }

    func testConsecutiveDaysEndingToday() {
        let s = compute([at(2026, 9, 12), at(2026, 9, 13), at(2026, 9, 14)], now: at(2026, 9, 14, 18))
        XCTAssertEqual(s.streak, 3)
        XCTAssertEqual(s.status, .safe)
        XCTAssertEqual(s.todayReviews, 1)
        XCTAssertEqual(s.lastStudied, "2026-09-14")
    }

    func testYesterdayGraceKeepsStreakAlive() {
        let s = compute([at(2026, 9, 12), at(2026, 9, 13)], now: at(2026, 9, 14, 18))
        XCTAssertEqual(s.streak, 2)
        XCTAssertEqual(s.status, .atRisk)
        XCTAssertEqual(s.todayReviews, 0)
    }

    func testGapBreaksStreak() {
        let s = compute([at(2026, 9, 10), at(2026, 9, 11), at(2026, 9, 14)], now: at(2026, 9, 14))
        XCTAssertEqual(s.streak, 1)
        XCTAssertEqual(s.longestStreak, 2)
        XCTAssertEqual(s.status, .safe)
    }

    func testTwoDayOldStreakIsBroken() {
        let s = compute([at(2026, 9, 11), at(2026, 9, 12)], now: at(2026, 9, 14))
        XCTAssertEqual(s.streak, 0)
        XCTAssertEqual(s.status, .broken)
        XCTAssertEqual(s.longestStreak, 2)
        XCTAssertEqual(s.lastStudied, "2026-09-12")
    }

    func testRolloverAssignsEarlyMorningToPreviousDay() {
        // Review at 02:30 on the 14th, rollover 4 → counts as the 13th.
        let s = compute([at(2026, 9, 14, 2, 30)], now: at(2026, 9, 14, 12))
        XCTAssertEqual(s.lastStudied, "2026-09-13")
        XCTAssertEqual(s.todayReviews, 0)
        XCTAssertEqual(s.status, .atRisk)
        XCTAssertEqual(s.streak, 1)
    }

    func testRolloverAppliesToNowAsWell() {
        // It's 01:00 on the 15th; Anki-day is still the 14th, so a review on the 14th at noon is "today".
        let s = compute([at(2026, 9, 14, 12)], now: at(2026, 9, 15, 1))
        XCTAssertEqual(s.todayReviews, 1)
        XCTAssertEqual(s.status, .safe)
    }

    func testZeroRollover() {
        let s = compute([at(2026, 9, 14, 0, 30)], now: at(2026, 9, 14, 12), rollover: 0)
        XCTAssertEqual(s.lastStudied, "2026-09-14")
        XCTAssertEqual(s.status, .safe)
    }

    func testMinReviewsThreshold() {
        let reviews = [at(2026, 9, 12), at(2026, 9, 12), at(2026, 9, 12),
                       at(2026, 9, 13),
                       at(2026, 9, 14), at(2026, 9, 14), at(2026, 9, 14)]
        let s = compute(reviews, now: at(2026, 9, 14), minReviews: 3)
        // 13th only has 1 review, so it doesn't qualify and splits the streak.
        XCTAssertEqual(s.streak, 1)
        XCTAssertEqual(s.longestStreak, 1)
        XCTAssertEqual(s.todayReviews, 3)
        XCTAssertEqual(s.history.last?.count, 3)
        XCTAssertEqual(s.history[s.history.count - 2].count, 1) // still reported in history
    }

    func testMinReviewsAtRiskUsesThreshold() {
        let reviews = [at(2026, 9, 13), at(2026, 9, 13), at(2026, 9, 14)]
        let s = compute(reviews, now: at(2026, 9, 14), minReviews: 2)
        XCTAssertEqual(s.status, .atRisk) // today has 1 < 2
        XCTAssertEqual(s.streak, 1)
    }

    func testLongestStreakAcrossHistory() {
        var reviews: [Date] = []
        for d in 1...10 { reviews.append(at(2026, 3, d)) }
        for d in 20...24 { reviews.append(at(2026, 3, d)) }
        reviews.append(at(2026, 9, 14))
        let s = compute(reviews, now: at(2026, 9, 14))
        XCTAssertEqual(s.longestStreak, 10)
        XCTAssertEqual(s.streak, 1)
        XCTAssertEqual(s.totalReviews, 16)
    }

    func testDSTTransitionDoesNotBreakDays() {
        // US DST ends 2026-11-01. Consecutive noon reviews across the boundary must stay consecutive.
        let reviews = (29...31).map { at(2026, 10, $0) } + (1...3).map { at(2026, 11, $0) }
        let s = compute(reviews, now: at(2026, 11, 3))
        XCTAssertEqual(s.streak, 6)
    }
}
