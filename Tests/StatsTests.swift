import Foundation
import Testing

@Suite("Stats, streaks and widget snapshot")
struct StatsTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
        return calendar
    }()

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 3) -> Date {
        calendar.date(from: DateComponents(year: 2030, month: month, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    func session(_ start: Date, minutes: Double, focused: Double? = nil, completed: Bool = true, project: UUID? = nil) -> SessionRecord {
        SessionRecord(
            start: start,
            end: start.addingTimeInterval(minutes * 60),
            focusedSeconds: (focused ?? minutes) * 60,
            completed: completed,
            projectID: project,
            projectName: project == nil ? nil : "P",
            colorHex: project == nil ? nil : "34D1C6"
        )
    }

    @Test func sessionAcrossMidnightIsSplit() {
        let record = session(date(1, 23, 50), minutes: 25)
        let day1 = StatsCalculator.day(containing: date(1, 12), calendar: calendar)
        let day2 = StatsCalculator.day(containing: date(2, 12), calendar: calendar)
        #expect(StatsCalculator.focusSeconds(of: record, in: day1) == 600)
        #expect(StatsCalculator.focusSeconds(of: record, in: day2) == 900)
        #expect(StatsCalculator.completedSessions([record], in: day1) == 0)
        #expect(StatsCalculator.completedSessions([record], in: day2) == 1, "A session counts on the day it ended")
    }

    @Test func pausedSessionSplitsRealFocusProportionally() {
        // 40 minutes on the clock, 20 of them focused.
        let record = session(date(1, 10), minutes: 40, focused: 20)
        let firstHalf = DateInterval(start: date(1, 10), end: date(1, 10, 20))
        #expect(StatsCalculator.focusSeconds(of: record, in: firstHalf) == 600)
    }

    @Test func dayBucketsCoverTheWeek() {
        let records = [session(date(2, 9), minutes: 25), session(date(4, 9), minutes: 50, completed: false)]
        let week = DateInterval(start: date(2, 0), end: date(9, 0))
        let buckets = StatsCalculator.buckets(records, in: week, by: .day, calendar: calendar)
        #expect(buckets.count == 7)
        #expect(buckets[0].focusSeconds == 1500)
        #expect(buckets[0].completedSessions == 1)
        #expect(buckets[2].focusSeconds == 3000)
        #expect(buckets[2].completedSessions == 0)
    }

    @Test func daylightSavingDayHas23HourBuckets() {
        // Berlin moves the clocks forward on 31 March 2030.
        let day = StatsCalculator.day(containing: date(31, 12), calendar: calendar)
        let hours = StatsCalculator.buckets([], in: day, by: .hour, calendar: calendar)
        #expect(hours.count == 23)
        #expect(day.duration == 23 * 3600)
    }

    @Test func projectBreakdownSortsAndGroupsNoProject() {
        let a = UUID()
        let records = [
            session(date(1, 9), minutes: 25, project: a),
            session(date(1, 10), minutes: 50, project: a),
            session(date(1, 11), minutes: 30),
        ]
        let slices = StatsCalculator.projectBreakdown(records, in: DateInterval(start: date(1, 0), end: date(2, 0)))
        #expect(slices.map(\.seconds) == [4500, 1800])
        #expect(slices.last?.name == "No project")
    }

    @Test func currentStreakSurvivesUntilTodayEnds() {
        let records = (1...4).map { session(date($0, 9), minutes: 25) }
        // On day 5, before the first session, the streak still counts days 1–4.
        let morning = StatsCalculator.streaks(records, today: date(5, 8), calendar: calendar)
        #expect(morning.current == 4)
        #expect(morning.best == 4)
        // On day 6 it's broken.
        let later = StatsCalculator.streaks(records, today: date(6, 8), calendar: calendar)
        #expect(later.current == 0)
        #expect(later.best == 4)
    }

    @Test func bestStreakFindsLongestRun() {
        let days = [1, 2, 3, 4, 5, 8, 9, 10]
        let records = days.map { session(date($0, 9), minutes: 25) }
        let streak = StatsCalculator.streaks(records, today: date(10, 20), calendar: calendar)
        #expect(streak.current == 3)
        #expect(streak.best == 5)
    }

    @Test func tinySessionsDontKeepAStreak() {
        let records = [session(date(1, 9), minutes: 25), session(date(2, 9), minutes: 0.5, completed: false)]
        let streak = StatsCalculator.streaks(records, today: date(2, 20), calendar: calendar)
        #expect(streak.current == 1)
    }

    @Test func snapshotRollsOverAtMidnight() {
        var settings = FocusSettings()
        settings.goalKind = .sessions
        settings.goalSessions = 4
        let records = [session(date(1, 9), minutes: 25), session(date(2, 9), minutes: 25), session(date(2, 11), minutes: 25)]
        let snapshot = WidgetSnapshot.make(records: records, now: date(2, 18), calendar: calendar, isSample: false)

        let sameDay = snapshot.summary(at: date(2, 23), calendar: calendar, settings: settings)
        #expect(sameDay.sessions == 2)
        #expect(sameDay.goalValue == 2)
        #expect(sameDay.goalFraction == 0.5)
        #expect(sameDay.streak == 2)

        let nextMorning = snapshot.summary(at: date(3, 7), calendar: calendar, settings: settings)
        #expect(nextMorning.sessions == 0)
        #expect(nextMorning.focusSeconds == 0)
        #expect(nextMorning.streak == 2, "The streak holds the day after the last session")

        let twoDaysLater = snapshot.summary(at: date(4, 7), calendar: calendar, settings: settings)
        #expect(twoDaysLater.streak == 0)
        #expect(twoDaysLater.bestStreak == 2)
    }

    @Test func minutesGoalUsesFocusTime() {
        var settings = FocusSettings()
        settings.goalKind = .minutes
        settings.goalMinutes = 100
        let snapshot = WidgetSnapshot.make(records: [session(date(1, 9), minutes: 50)], now: date(1, 12), calendar: calendar, isSample: true)
        let summary = snapshot.summary(at: date(1, 12), calendar: calendar, settings: settings)
        #expect(summary.goalValue == 50)
        #expect(summary.goalFraction == 0.5)
        #expect(summary.isSample)
    }

    // MARK: Best day

    @Test func bestDayIsNilForAnEmptyWeek() {
        let now = date(10, 12)
        #expect(StatsCalculator.bestDay([], endingOn: now, calendar: calendar) == nil)
        #expect(StatsCalculator.bestDay([session(date(9, 9), minutes: 0.4)], endingOn: now, calendar: calendar) == nil,
                "Under half a minute rounds to 0")
        #expect(StatsCalculator.bestDay([session(date(1, 9), minutes: 60)], endingOn: now, calendar: calendar) == nil,
                "Day 1 is outside the window")
    }

    @Test func bestDayTieGoesToTheMoreRecentDay() {
        let now = date(10, 12)
        let tie = StatsCalculator.bestDay(
            [session(date(5, 9), minutes: 25), session(date(8, 14), minutes: 25)],
            endingOn: now, calendar: calendar
        )
        #expect(tie?.day == date(8, 0))
        #expect(tie?.minutes == 25)
        #expect(tie?.focusSeconds == 1500)

        // 24.6 minutes rounds to 25, so it ties with day 5 and the later day wins.
        let roundedTie = StatsCalculator.bestDay(
            [session(date(5, 9), minutes: 25), session(date(8, 14), minutes: 24.6)],
            endingOn: now, calendar: calendar
        )
        #expect(roundedTie?.day == date(8, 0))
        #expect(roundedTie?.minutes == 25)
    }

    @Test func bestDaySplitsSessionsAcrossMidnight() {
        // 40 minutes on day 6, 20 on day 7; plus 25 more on day 7.
        let records = [session(date(6, 23, 20), minutes: 60), session(date(7, 9), minutes: 25)]
        let best = StatsCalculator.bestDay(records, endingOn: date(10, 12), calendar: calendar)
        #expect(best?.day == date(7, 0))
        #expect(best?.minutes == 45)
        #expect(abs((best?.focusSeconds ?? 0) - 2700) < 0.001)
    }

    @Test func bestDayRespectsTheSevenDayBoundary() {
        let now = date(10, 12)
        #expect(StatsCalculator.rollingDays(7, endingOn: now, calendar: calendar)
                == DateInterval(start: date(4, 0), end: date(11, 0)))
        let records = [
            session(date(3, 9), minutes: 120),     // Before the window.
            session(date(3, 23, 30), minutes: 60), // 30 minutes land on day 4.
            session(date(4, 9), minutes: 30),
            session(date(10, 8), minutes: 50),
        ]
        let best = StatsCalculator.bestDay(records, endingOn: now, calendar: calendar)
        #expect(best?.day == date(4, 0))
        #expect(best?.minutes == 60)
        #expect(abs((best?.focusSeconds ?? 0) - 3600) < 0.001)
    }
}
