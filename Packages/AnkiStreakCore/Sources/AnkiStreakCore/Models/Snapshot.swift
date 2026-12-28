import Foundation

public enum StreakStatus: String, Codable, Sendable {
    /// Studied today — streak is safe until the next rollover.
    case safe
    /// Not yet studied today, but yesterday counted — streak survives until rollover.
    case atRisk
    /// Neither today nor yesterday counted.
    case broken
}

/// One day of review activity, keyed by Anki-day (after rollover shift).
public struct DayCount: Codable, Equatable, Sendable {
    public var date: String   // yyyy-MM-dd
    public var count: Int
    public init(date: String, count: Int) { self.date = date; self.count = count }
}

/// Everything a theme needs to render. Serialized as-is into `window.streak`.
public struct Snapshot: Codable, Equatable, Sendable {
    public var streak: Int
    public var longestStreak: Int
    public var todayReviews: Int
    public var totalReviews: Int
    public var lastStudied: String?
    public var status: StreakStatus
    public var computedAt: Date
    public var dbReadable: Bool
    public var ankiRunning: Bool
    public var rollover: Int
    public var minReviews: Int
    /// Last 91 Anki-days, oldest first, zero-filled.
    public var history: [DayCount]
    public var error: String?

    public init(streak: Int = 0, longestStreak: Int = 0, todayReviews: Int = 0, totalReviews: Int = 0,
                lastStudied: String? = nil, status: StreakStatus = .broken, computedAt: Date = Date(),
                dbReadable: Bool = false, ankiRunning: Bool = false, rollover: Int = 4, minReviews: Int = 1,
                history: [DayCount] = [], error: String? = nil) {
        self.streak = streak; self.longestStreak = longestStreak; self.todayReviews = todayReviews
        self.totalReviews = totalReviews; self.lastStudied = lastStudied; self.status = status
        self.computedAt = computedAt; self.dbReadable = dbReadable; self.ankiRunning = ankiRunning
        self.rollover = rollover; self.minReviews = minReviews; self.history = history; self.error = error
    }

    public static let placeholder = Snapshot(streak: 12, longestStreak: 30, todayReviews: 42, totalReviews: 1500,
                                             lastStudied: "2026-09-14", status: .safe, dbReadable: true)
}
