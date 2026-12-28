import Foundation

/// The states a theme has to handle, for previewing them in Settings.
public enum PreviewState: String, CaseIterable, Sendable {
    case now, safe, atRisk, broken, ankiOpen, unreadable
    public var label: String {
        switch self {
        case .now: return "Now"
        case .safe: return "Safe"
        case .atRisk: return "At risk"
        case .broken: return "Broken"
        case .ankiOpen: return "Anki open"
        case .unreadable: return "Can't read"
        }
    }
}

extension Snapshot {
    /// This snapshot as it would look in another state. Keeps the user's real numbers where they fit,
    /// and falls back to a 12-day streak when there isn't enough history to show.
    public func previewing(_ state: PreviewState) -> Snapshot {
        guard state != .now else { return self }
        var s = self
        s.error = nil
        s.dbReadable = true
        s.ankiRunning = state == .ankiOpen
        s.streak = streak >= 3 ? streak : 12
        s.longestStreak = max(longestStreak, s.streak)
        s.totalReviews = max(totalReviews, 1500)

        let reviews = max(42, minReviews)
        let last = s.history.count - 1
        for i in s.history.indices where last - i <= s.streak && s.history[i].count < minReviews {
            s.history[i].count = reviews
        }
        func setDay(_ daysAgo: Int, to count: Int) {
            if last - daysAgo >= 0 { s.history[last - daysAgo].count = count }
        }
        switch state {
        case .now: break
        case .safe, .ankiOpen:
            s.status = .safe
        case .atRisk:
            s.status = .atRisk
            setDay(0, to: 0)
        case .broken:
            s.status = .broken
            s.streak = 0
            setDay(0, to: 0)
            setDay(1, to: 0)
        case .unreadable:
            s.dbReadable = false
            s.error = "Preview"
        }
        s.todayReviews = s.history.last?.count ?? (s.status == .safe ? reviews : 0)
        return s
    }
}
