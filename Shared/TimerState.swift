import Foundation

/// What a session is about. Copied into the timer state so the Live Activity
/// and widgets can show it without opening the database.
struct TaskInfo: Codable, Hashable, Sendable {
    var id: UUID
    var title: String
    var projectName: String?
    var colorHex: String?
}

/// A focus session that just ended. It becomes a `FocusSession` row in SwiftData.
struct FinishedFocus: Equatable, Sendable {
    var start: Date
    var end: Date
    /// Real focused time, with pauses left out.
    var focusedSeconds: TimeInterval
    var plannedSeconds: TimeInterval
    /// True when the timer ran to zero, false when the user ended early.
    var completed: Bool
    var task: TaskInfo?
}

/// What a transition produced. The engine turns it into side effects.
struct TimerOutcome: Equatable, Sendable {
    var endedKind: TimerState.Kind
    var endedAt: Date
    var focus: FinishedFocus?
}

/// The timer as a pure value. Every transition takes `now` explicitly, so it is fully testable.
///
/// Remaining time always comes from dates, never from counting ticks,
/// so it stays right while the app is suspended or after it is killed and relaunched.
struct TimerState: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Hashable, Sendable, CaseIterable {
        case focus
        case shortBreak
        case longBreak

        var isBreak: Bool { self != .focus }

        var title: String {
            switch self {
            case .focus: "Focus"
            case .shortBreak: "Short break"
            case .longBreak: "Long break"
            }
        }

        var symbol: String {
            switch self {
            case .focus: "scope"
            case .shortBreak: "cup.and.saucer.fill"
            case .longBreak: "beach.umbrella.fill"
            }
        }
    }

    enum Phase: String, Codable, Hashable, Sendable {
        case idle
        case running
        case paused
    }

    /// Focus sessions shorter than this when ended early are not logged. They are almost always mis-taps.
    static let minimumLoggedFocus: TimeInterval = 10

    var kind: Kind = .focus
    var phase: Phase = .idle
    var duration: TimeInterval
    /// While running: when this session ends.
    var endDate: Date?
    /// While paused: the time that was left.
    var pausedRemaining: TimeInterval?
    /// While running: when the current stretch began (the last Start or Resume).
    var segmentStart: Date?
    /// When the session was first started.
    var sessionStart: Date?
    /// Focused time from earlier stretches of this session, with pauses left out.
    var focusedBeforeSegment: TimeInterval = 0
    /// Focus sessions completed since the last long break.
    var completedFocusInCycle = 0
    var task: TaskInfo?

    init(kind: Kind = .focus, duration: TimeInterval) {
        self.kind = kind
        self.duration = duration
    }

    var isActive: Bool { phase != .idle }

    func remaining(at now: Date) -> TimeInterval {
        switch phase {
        case .idle:
            return duration
        case .running:
            guard let endDate else { return duration }
            // Clamped, so setting the clock backwards can't show more time than the session has.
            return min(duration, max(0, endDate.timeIntervalSince(now)))
        case .paused:
            return pausedRemaining ?? duration
        }
    }

    /// From 1 (full) down to 0 (done).
    func fractionRemaining(at now: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, remaining(at: now) / duration))
    }

    /// Time spent in this session so far, with pauses left out. Never more than the planned length.
    func elapsed(at now: Date) -> TimeInterval {
        var total = focusedBeforeSegment
        if phase == .running, let segmentStart {
            let segmentEnd = min(now, endDate ?? now)
            total += max(0, segmentEnd.timeIntervalSince(segmentStart))
        }
        return min(total, duration)
    }

    func isDue(at now: Date) -> Bool {
        guard phase == .running, let endDate else { return false }
        return endDate <= now
    }

    // MARK: - Transitions

    mutating func start(at now: Date) {
        switch phase {
        case .running:
            return
        case .idle:
            sessionStart = now
            focusedBeforeSegment = 0
            endDate = now.addingTimeInterval(duration)
        case .paused:
            endDate = now.addingTimeInterval(pausedRemaining ?? duration)
        }
        pausedRemaining = nil
        segmentStart = now
        phase = .running
    }

    mutating func pause(at now: Date) {
        guard phase == .running else { return }
        focusedBeforeSegment = elapsed(at: now)
        pausedRemaining = remaining(at: now)
        endDate = nil
        segmentStart = nil
        phase = .paused
    }

    /// Called when a running session reaches zero. Moves to the next kind, idle.
    mutating func complete(settings: FocusSettings) -> TimerOutcome? {
        guard phase == .running, let endDate else { return nil }
        let endedKind = kind
        var focus: FinishedFocus?
        let next: Kind
        switch kind {
        case .focus:
            focus = FinishedFocus(
                start: sessionStart ?? endDate.addingTimeInterval(-duration),
                end: endDate,
                focusedSeconds: elapsed(at: endDate),
                plannedSeconds: duration,
                completed: true,
                task: task
            )
            completedFocusInCycle += 1
            next = completedFocusInCycle >= settings.longBreakEvery ? .longBreak : .shortBreak
        case .shortBreak:
            next = .focus
        case .longBreak:
            completedFocusInCycle = 0
            next = .focus
        }
        prepare(next, settings: settings)
        return TimerOutcome(endedKind: endedKind, endedAt: endDate, focus: focus)
    }

    /// Ends the session now. An early focus session still logs its real time.
    /// Ending a break means skipping it. Either way, the next session is focus.
    mutating func endEarly(at now: Date, settings: FocusSettings) -> TimerOutcome? {
        guard isActive else { return nil }
        let endedKind = kind
        var focus: FinishedFocus?
        if kind == .focus {
            let focused = elapsed(at: now)
            if focused >= Self.minimumLoggedFocus {
                focus = FinishedFocus(
                    start: sessionStart ?? now.addingTimeInterval(-focused),
                    end: now,
                    focusedSeconds: focused,
                    plannedSeconds: duration,
                    completed: false,
                    task: task
                )
            }
        } else if kind == .longBreak {
            completedFocusInCycle = 0
        }
        prepare(.focus, settings: settings)
        return TimerOutcome(endedKind: endedKind, endedAt: now, focus: focus)
    }

    /// Skips a break, whether it's running or just waiting to start. The next session is focus.
    mutating func skipBreak(settings: FocusSettings) {
        guard kind.isBreak else { return }
        if kind == .longBreak {
            completedFocusInCycle = 0
        }
        prepare(.focus, settings: settings)
    }

    /// Sets up an idle session of the given kind. Keeps the task and the cycle count.
    mutating func prepare(_ kind: Kind, settings: FocusSettings) {
        self.kind = kind
        phase = .idle
        duration = settings.duration(for: kind)
        endDate = nil
        pausedRemaining = nil
        segmentStart = nil
        sessionStart = nil
        focusedBeforeSegment = 0
    }

    /// Applies changed session lengths to an idle timer. A running session keeps its length.
    mutating func apply(_ settings: FocusSettings) {
        guard phase == .idle else { return }
        duration = settings.duration(for: kind)
        completedFocusInCycle = min(completedFocusInCycle, max(0, settings.longBreakEvery - 1))
    }
}

/// Saves the timer in the App Group, so a session survives the app being killed.
enum TimerStateStore {
    private static let storageKey = "timerState.v2"

    static func load(from defaults: UserDefaults = AppGroup.defaults) -> TimerState? {
        guard let data = defaults.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(TimerState.self, from: data)
    }

    static func save(_ state: TimerState, to defaults: UserDefaults = AppGroup.defaults) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: storageKey)
    }
}

enum TimeFormat {
    /// "25:00", "4:05" or "1:00:00". Rounds up, so the display reaches 0:00 exactly at the end.
    static func clock(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.up)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// "1h 25m", "40m", "45s", "0m".
    static func duration(_ seconds: TimeInterval) -> String {
        if seconds > 0, seconds < 60 {
            return "\(Int(seconds))s"
        }
        let minutes = Int(seconds / 60)
        let hours = minutes / 60
        if hours > 0 {
            return minutes % 60 == 0 ? "\(hours)h" : "\(hours)h \(minutes % 60)m"
        }
        return "\(minutes)m"
    }

    /// The spoken form for VoiceOver: "1 hour, 25 minutes".
    static func spokenDuration(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds)).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
