import Foundation

/// A small summary the app writes to the App Group after every change. Widgets,
/// the Lock Screen and Siri read it, so they never have to load the whole history.
///
/// It records the day it was written for, so a reader after midnight shows zero
/// for "today" instead of yesterday's numbers, even before the app runs again.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    var day: Date
    var todaySeconds: Double
    var todaySessions: Int
    var currentStreak: Int
    var bestStreak: Int
    var lastActiveDay: Date?
    var isSample: Bool

    static let empty = WidgetSnapshot(
        day: .distantPast,
        todaySeconds: 0,
        todaySessions: 0,
        currentStreak: 0,
        bestStreak: 0,
        lastActiveDay: nil,
        isSample: false
    )

    static func make(records: [SessionRecord], now: Date, calendar: Calendar, isSample: Bool) -> WidgetSnapshot {
        let today = StatsCalculator.day(containing: now, calendar: calendar)
        let streak = StatsCalculator.streaks(records, today: now, calendar: calendar)
        return WidgetSnapshot(
            day: today.start,
            todaySeconds: StatsCalculator.focusSeconds(records, in: today),
            todaySessions: StatsCalculator.completedSessions(records, in: today),
            currentStreak: streak.current,
            bestStreak: streak.best,
            lastActiveDay: streak.lastActiveDay,
            isSample: isSample
        )
    }

    /// What to show at `date`, which may be later than when the snapshot was written.
    func summary(at date: Date, calendar: Calendar, settings: FocusSettings) -> TodaySummary {
        let isSameDay = calendar.isDate(day, inSameDayAs: date)
        var streak = 0
        if let lastActiveDay {
            let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastActiveDay), to: calendar.startOfDay(for: date)).day ?? Int.max
            // The streak holds while the last active day is today or yesterday.
            streak = (0...1).contains(gap) ? currentStreak : 0
        }
        return TodaySummary(
            focusSeconds: isSameDay ? todaySeconds : 0,
            sessions: isSameDay ? todaySessions : 0,
            streak: streak,
            bestStreak: bestStreak,
            goalKind: settings.goalKind,
            goalTarget: settings.goalTarget,
            isSample: isSample
        )
    }

    private static let storageKey = "widgetSnapshot"

    static func load(from defaults: UserDefaults = AppGroup.defaults) -> WidgetSnapshot {
        guard let data = defaults.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }

    func save(to defaults: UserDefaults = AppGroup.defaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}

/// Today's numbers, ready to display.
struct TodaySummary: Equatable, Sendable {
    var focusSeconds: Double
    var sessions: Int
    var streak: Int
    var bestStreak: Int
    var goalKind: FocusSettings.GoalKind
    var goalTarget: Int
    var isSample: Bool

    var goalValue: Int {
        goalKind == .sessions ? sessions : Int(focusSeconds / 60)
    }

    var goalFraction: Double {
        goalTarget > 0 ? min(1, Double(goalValue) / Double(goalTarget)) : 0
    }

    var isGoalMet: Bool { goalValue >= goalTarget }

    var goalUnit: String {
        goalKind == .sessions ? (goalTarget == 1 ? "session" : "sessions") : "min"
    }

    static func current(now: Date = .now) -> TodaySummary {
        WidgetSnapshot.load().summary(at: now, calendar: .autoupdatingCurrent, settings: .load())
    }
}
