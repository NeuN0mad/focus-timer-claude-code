import Foundation

/// A plain copy of a logged session, safe to pass between threads and easy to test.
struct SessionRecord: Hashable, Sendable {
    var start: Date
    var end: Date
    var focusedSeconds: Double
    var completed: Bool
    var projectID: UUID?
    var projectName: String?
    var colorHex: String?
}

struct StatsBucket: Identifiable, Hashable, Sendable {
    var start: Date
    var focusSeconds: Double
    var completedSessions: Int
    var id: Date { start }
}

struct ProjectSlice: Identifiable, Hashable, Sendable {
    /// The project's id, or "none" for sessions without a project.
    var id: String
    var name: String
    var colorHex: String
    var seconds: Double
}

struct StreakInfo: Equatable, Sendable {
    var current: Int
    var best: Int
    /// The last day with focus. The current streak runs up to this day.
    var lastActiveDay: Date?
}

struct BestDay: Equatable, Sendable {
    /// Start of the day.
    var day: Date
    var focusSeconds: Double
    /// `focusSeconds` rounded to whole minutes, as shown to the user.
    var minutes: Int
}

/// Every stat is computed here from `SessionRecord`s, with no SwiftData, UI or clock access.
///
/// Day rules:
/// - Focus time is split across the days (or hours) a session overlaps, in proportion to the overlap.
///   A 23:50–00:15 session gives 10 minutes to one day and 15 to the next.
/// - A completed session counts on the day it ended.
/// - Day boundaries come from the `calendar` passed in, so a time zone change is picked up
///   the next time the stats are computed.
enum StatsCalculator {
    /// Focus that counts toward a streak day. Short accidental sessions don't keep a streak alive.
    static let minimumStreakSeconds: Double = 60

    static func focusSeconds(of record: SessionRecord, in interval: DateInterval) -> Double {
        let span = record.end.timeIntervalSince(record.start)
        guard span > 0 else {
            return interval.start <= record.end && record.end < interval.end ? record.focusedSeconds : 0
        }
        let overlapStart = max(record.start, interval.start)
        let overlapEnd = min(record.end, interval.end)
        let overlap = overlapEnd.timeIntervalSince(overlapStart)
        guard overlap > 0 else { return 0 }
        return record.focusedSeconds * overlap / span
    }

    static func focusSeconds(_ records: [SessionRecord], in interval: DateInterval) -> Double {
        records.reduce(0) { $0 + focusSeconds(of: $1, in: interval) }
    }

    static func completedSessions(_ records: [SessionRecord], in interval: DateInterval) -> Int {
        records.filter { $0.completed && interval.start <= $0.end && $0.end < interval.end }.count
    }

    static func day(containing date: Date, calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .day, for: date) ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
    }

    /// The last `count` days, including today. Rolling windows keep the charts full
    /// on a Monday or on the 1st, when calendar weeks and months would be nearly empty.
    static func rollingDays(_ count: Int, endingOn now: Date, calendar: Calendar) -> DateInterval {
        let today = day(containing: now, calendar: calendar)
        let start = calendar.date(byAdding: .day, value: -(count - 1), to: today.start) ?? today.start
        return DateInterval(start: start, end: today.end)
    }

    /// Splits `interval` into hour or day buckets and totals each one.
    static func buckets(
        _ records: [SessionRecord],
        in interval: DateInterval,
        by component: Calendar.Component,
        calendar: Calendar
    ) -> [StatsBucket] {
        var result: [StatsBucket] = []
        var cursor = interval.start
        while cursor < interval.end {
            guard let next = calendar.date(byAdding: component, value: 1, to: cursor), next > cursor else { break }
            let bucket = DateInterval(start: cursor, end: min(next, interval.end))
            result.append(StatsBucket(
                start: cursor,
                focusSeconds: focusSeconds(records, in: bucket),
                completedSessions: completedSessions(records, in: bucket)
            ))
            cursor = next
        }
        return result
    }

    static func projectBreakdown(_ records: [SessionRecord], in interval: DateInterval) -> [ProjectSlice] {
        var slices: [String: ProjectSlice] = [:]
        for record in records {
            let seconds = focusSeconds(of: record, in: interval)
            guard seconds > 0 else { continue }
            let key = record.projectID?.uuidString ?? "none"
            var slice = slices[key] ?? ProjectSlice(
                id: key,
                name: record.projectName ?? "No project",
                colorHex: record.colorHex ?? "9AA5B8",
                seconds: 0
            )
            slice.seconds += seconds
            slices[key] = slice
        }
        return slices.values.sorted { $0.seconds > $1.seconds }
    }

    /// The days that had real focus: at least `minimumStreakSeconds`, counted per day.
    static func activeDays(_ records: [SessionRecord], calendar: Calendar) -> Set<Date> {
        var perDay: [Date: Double] = [:]
        for record in records {
            var cursor = calendar.startOfDay(for: record.start)
            let lastDay = calendar.startOfDay(for: record.end)
            while cursor <= lastDay {
                let day = Self.day(containing: cursor, calendar: calendar)
                perDay[day.start, default: 0] += focusSeconds(of: record, in: day)
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor), next > cursor else { break }
                cursor = next
            }
        }
        return Set(perDay.filter { $0.value >= minimumStreakSeconds }.keys)
    }

    /// The current streak counts back from today, or from yesterday if today has no focus yet.
    /// That way the streak isn't shown as broken in the morning before the first session.
    static func streaks(_ records: [SessionRecord], today: Date, calendar: Calendar) -> StreakInfo {
        let days = activeDays(records, calendar: calendar)
        guard !days.isEmpty else { return StreakInfo(current: 0, best: 0, lastActiveDay: nil) }

        var best = 0
        var run = 0
        var previous: Date?
        for day in days.sorted() {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == day {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }

        let todayStart = calendar.startOfDay(for: today)
        var cursor = todayStart
        if !days.contains(todayStart), let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart) {
            cursor = yesterday
        }
        var current = 0
        while days.contains(cursor) {
            current += 1
            guard let earlier = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = earlier
        }
        return StreakInfo(current: current, best: max(best, current), lastActiveDay: days.max())
    }

    /// The day in the last 7 days (including today) with the most focus.
    ///
    /// Best day rules:
    /// - Focus is split across days like every other stat, so a session crossing midnight
    ///   counts toward both days.
    /// - Days are compared by whole minutes, rounded to the nearest minute (halves away from zero),
    ///   because that is what the user sees.
    /// - On a tie the more recent day wins.
    /// - Returns `nil` when the best day rounds to 0 minutes.
    static func bestDay(_ records: [SessionRecord], endingOn now: Date, calendar: Calendar) -> BestDay? {
        let window = rollingDays(7, endingOn: now, calendar: calendar)
        var best: BestDay?
        for bucket in buckets(records, in: window, by: .day, calendar: calendar) {
            let minutes = Int((bucket.focusSeconds / 60).rounded())
            if minutes >= (best?.minutes ?? 0) {
                best = BestDay(day: bucket.start, focusSeconds: bucket.focusSeconds, minutes: minutes)
            }
        }
        guard let best, best.minutes > 0 else { return nil }
        return best
    }
}
