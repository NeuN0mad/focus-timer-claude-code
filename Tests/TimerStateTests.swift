import Foundation
import Testing

@Suite("Timer state machine")
struct TimerStateTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var settings: FocusSettings {
        var s = FocusSettings()
        s.focusMinutes = 25
        s.shortBreakMinutes = 5
        s.longBreakMinutes = 15
        s.longBreakEvery = 2
        return s
    }

    func focusState() -> TimerState {
        TimerState(duration: settings.duration(for: .focus))
    }

    @Test func remainingCountsDownFromDates() {
        var state = focusState()
        state.start(at: t0)
        #expect(state.remaining(at: t0 + 60) == 24 * 60)
        #expect(state.fractionRemaining(at: t0 + 750) == 0.5)
        #expect(state.remaining(at: t0 + 10_000) == 0)
        #expect(state.isDue(at: t0 + 1500))
        #expect(!state.isDue(at: t0 + 1499))
    }

    @Test func pauseFreezesTimeAndResumeContinues() {
        var state = focusState()
        state.start(at: t0)
        state.pause(at: t0 + 600)
        #expect(state.phase == .paused)
        #expect(state.remaining(at: t0 + 5000) == 900)
        state.start(at: t0 + 1200)
        #expect(state.endDate == t0 + 2100)
        #expect(state.elapsed(at: t0 + 1500) == 900)
    }

    @Test func completingFocusLogsFullTimeWithoutPauses() throws {
        var state = focusState()
        state.start(at: t0)
        state.pause(at: t0 + 600)
        state.start(at: t0 + 900)
        let result = state.complete(settings: settings)
        let outcome = try #require(result)
        let focus = try #require(outcome.focus)
        #expect(focus.completed)
        #expect(focus.focusedSeconds == 1500)
        #expect(focus.start == t0)
        #expect(focus.end == t0 + 1800)
        #expect(state.kind == .shortBreak)
        #expect(state.phase == .idle)
    }

    @Test func longBreakComesEveryNSessionsAndResetsCycle() throws {
        var state = focusState()
        state.start(at: t0)
        _ = state.complete(settings: settings)
        #expect(state.kind == .shortBreak)
        state.start(at: t0 + 2000)
        _ = state.complete(settings: settings)
        #expect(state.kind == .focus)
        state.start(at: t0 + 3000)
        _ = state.complete(settings: settings)
        #expect(state.kind == .longBreak)
        #expect(state.completedFocusInCycle == 2)
        state.start(at: t0 + 5000)
        _ = state.complete(settings: settings)
        #expect(state.kind == .focus)
        #expect(state.completedFocusInCycle == 0)
    }

    @Test func endingEarlyLogsRealTime() throws {
        var state = focusState()
        state.task = TaskInfo(id: UUID(), title: "Write", projectName: "Thesis", colorHex: "34D1C6")
        state.start(at: t0)
        state.pause(at: t0 + 300)
        state.start(at: t0 + 600)
        let result = state.endEarly(at: t0 + 700, settings: settings)
        let outcome = try #require(result)
        let focus = try #require(outcome.focus)
        #expect(!focus.completed)
        #expect(focus.focusedSeconds == 400)
        #expect(focus.task?.title == "Write")
        #expect(state.kind == .focus)
        #expect(state.phase == .idle)
        #expect(state.task?.title == "Write", "The task stays selected for the next session")
        #expect(state.completedFocusInCycle == 0, "Ending early doesn't count toward the cycle")
    }

    @Test func endingEarlyIgnoresMisTaps() {
        var state = focusState()
        state.start(at: t0)
        let outcome = state.endEarly(at: t0 + 3, settings: settings)
        #expect(outcome?.focus == nil)
        #expect(state.phase == .idle)
    }

    @Test func skippingLongBreakResetsCycle() {
        var state = focusState()
        state.completedFocusInCycle = 2
        state.prepare(.longBreak, settings: settings)
        state.skipBreak(settings: settings)
        #expect(state.kind == .focus)
        #expect(state.completedFocusInCycle == 0)
    }

    @Test func settingsChangeOnlyAffectsIdleTimer() {
        var state = focusState()
        var changed = settings
        changed.focusMinutes = 50
        state.apply(changed)
        #expect(state.duration == 3000)

        state.start(at: t0)
        changed.focusMinutes = 10
        state.apply(changed)
        #expect(state.duration == 3000, "A running session keeps its length")
    }

    @Test func clockSetBackwardsNeverShowsMoreThanDuration() {
        var state = focusState()
        state.start(at: t0)
        #expect(state.remaining(at: t0 - 3600) == 1500)
        #expect(state.elapsed(at: t0 - 3600) == 0)
    }

    @Test func stateSurvivesEncodingLikeAfterAppKill() throws {
        var state = focusState()
        state.task = TaskInfo(id: UUID(), title: "Read", projectName: nil, colorHex: nil)
        state.start(at: t0)
        state.pause(at: t0 + 100)
        state.start(at: t0 + 200)
        let decoded = try JSONDecoder().decode(TimerState.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
        #expect(decoded.elapsed(at: t0 + 300) == 200)
    }

    @Test(arguments: [(0.0, "0:00"), (59.2, "1:00"), (1500, "25:00"), (3725, "1:02:05")])
    func clockFormat(seconds: Double, expected: String) {
        #expect(TimeFormat.clock(seconds) == expected)
    }

    @Test func durationFormat() {
        #expect(TimeFormat.duration(45) == "45s")
        #expect(TimeFormat.duration(0) == "0m")
        #expect(TimeFormat.duration(40 * 60) == "40m")
        #expect(TimeFormat.duration(85 * 60) == "1h 25m")
        #expect(TimeFormat.duration(120 * 60) == "2h")
    }
}

@Suite("Notification plan")
struct NotificationPlannerTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func idleOrPausedPlansNothing() {
        var state = TimerState(duration: 1500)
        #expect(NotificationPlanner.plan(for: state, settings: FocusSettings()).isEmpty)
        state.start(at: t0)
        state.pause(at: t0 + 10)
        #expect(NotificationPlanner.plan(for: state, settings: FocusSettings()).isEmpty)
    }

    @Test func focusEndNamesNextBreak() throws {
        var settings = FocusSettings()
        settings.longBreakEvery = 2
        var state = TimerState(duration: 1500)
        state.completedFocusInCycle = 1
        state.start(at: t0)
        let plan = NotificationPlanner.plan(for: state, settings: settings)
        let first = try #require(plan.first)
        #expect(plan.count == 1)
        #expect(first.date == t0 + 1500)
        #expect(first.body.contains("long break"))
    }

    @Test func autoStartAlsoPlansBreakEnd() {
        var settings = FocusSettings()
        settings.autoStartNext = true
        settings.soundEnabled = false
        var state = TimerState(duration: 1500)
        state.start(at: t0)
        let plan = NotificationPlanner.plan(for: state, settings: settings)
        #expect(plan.map(\.id) == ["deep.focus-end", "deep.break-end"])
        #expect(plan.last?.date == t0 + 1500 + 300)
        #expect(plan.allSatisfy { !$0.playsSound })
    }
}

@Suite("Settings")
struct FocusSettingsTests {
    @Test func missingKeysKeepOtherValues() throws {
        let json = Data(#"{"focusMinutes": 50, "autoStartNext": true}"#.utf8)
        let settings = try JSONDecoder().decode(FocusSettings.self, from: json)
        #expect(settings.focusMinutes == 50)
        #expect(settings.autoStartNext)
        #expect(settings.shortBreakMinutes == 5)
        #expect(settings.appearance == .dark)
    }

    @Test func roundTripsThroughDefaults() throws {
        let defaults = try #require(UserDefaults(suiteName: "DeepTests.settings"))
        defaults.removePersistentDomain(forName: "DeepTests.settings")
        var settings = FocusSettings()
        settings.goalKind = .minutes
        settings.goalMinutes = 90
        settings.save(to: defaults)
        #expect(FocusSettings.load(from: defaults) == settings)
    }
}
