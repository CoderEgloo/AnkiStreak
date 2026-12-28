import Foundation

/// Pure streak computation. No I/O, fully deterministic given `now` and `calendar`.
public enum StreakEngine {

    public struct Input {
        public var reviewTimestampsMs: [Int64]
        public var rollover: Int
        public var minReviews: Int
        public var now: Date
        public var calendar: Calendar
        public var historyDays: Int

        public init(reviewTimestampsMs: [Int64], rollover: Int, minReviews: Int, now: Date = Date(),
                    calendar: Calendar = .current, historyDays: Int = 91) {
            self.reviewTimestampsMs = reviewTimestampsMs
            self.rollover = rollover
            self.minReviews = max(1, minReviews)
            self.now = now
            self.calendar = calendar
            self.historyDays = historyDays
        }
    }

    /// Anki-day index (days since 1970-01-01 in the calendar's time zone) for an instant.
    /// A review at 02:00 with rollover 4 belongs to the previous calendar day.
    static func dayIndex(of date: Date, rollover: Int, calendar: Calendar) -> Int {
        let shifted = date.addingTimeInterval(TimeInterval(-rollover * 3600))
        let start = calendar.startOfDay(for: shifted)
        let epoch = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        return calendar.dateComponents([.day], from: epoch, to: start).day ?? 0
    }

    static func dateString(dayIndex: Int, calendar: Calendar) -> String {
        let epoch = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        let day = calendar.date(byAdding: .day, value: dayIndex, to: epoch) ?? epoch
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public static func compute(_ input: Input) -> Snapshot {
        let cal = input.calendar
        var counts: [Int: Int] = [:]
        for ts in input.reviewTimestampsMs {
            let d = Date(timeIntervalSince1970: TimeInterval(ts) / 1000)
            counts[dayIndex(of: d, rollover: input.rollover, calendar: cal), default: 0] += 1
        }

        let today = dayIndex(of: input.now, rollover: input.rollover, calendar: cal)
        let qualifies: (Int) -> Bool = { (counts[$0] ?? 0) >= input.minReviews }

        // Current streak: start at today, or yesterday if today hasn't qualified yet.
        var streak = 0
        var status: StreakStatus = .broken
        var cursor: Int? = nil
        if qualifies(today) { cursor = today; status = .safe }
        else if qualifies(today - 1) { cursor = today - 1; status = .atRisk }
        if var c = cursor {
            while qualifies(c) { streak += 1; c -= 1 }
        }

        // Longest streak over all qualifying days.
        let qualifyingDays = counts.keys.filter(qualifies).sorted()
        var longest = 0, run = 0, prev: Int? = nil
        for d in qualifyingDays {
            if let p = prev, d == p + 1 { run += 1 } else { run = 1 }
            longest = max(longest, run)
            prev = d
        }
        longest = max(longest, streak)

        let lastStudiedIdx = counts.filter { $0.value > 0 }.keys.max()
        let history: [DayCount] = ((today - input.historyDays + 1)...today).map {
            DayCount(date: dateString(dayIndex: $0, calendar: cal), count: counts[$0] ?? 0)
        }

        return Snapshot(
            streak: streak,
            longestStreak: longest,
            todayReviews: counts[today] ?? 0,
            totalReviews: input.reviewTimestampsMs.count,
            lastStudied: lastStudiedIdx.map { dateString(dayIndex: $0, calendar: cal) },
            status: status,
            computedAt: input.now,
            dbReadable: true,
            ankiRunning: false,
            rollover: input.rollover,
            minReviews: input.minReviews,
            history: history
        )
    }
}
