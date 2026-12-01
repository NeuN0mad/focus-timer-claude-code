import Foundation

struct PlannedNotification: Equatable, Sendable {
    var id: String
    var title: String
    var body: String
    var date: Date
    var playsSound: Bool
}

/// Decides which "session ended" notifications should be pending for a timer state.
/// It's a pure function, so the rules are unit-tested. The app's scheduler applies the result.
enum NotificationPlanner {
    static func plan(for state: TimerState, settings: FocusSettings) -> [PlannedNotification] {
        guard state.phase == .running, let endDate = state.endDate else { return [] }
        var result: [PlannedNotification] = []

        switch state.kind {
        case .focus:
            let nextBreak: TimerState.Kind = state.completedFocusInCycle + 1 >= settings.longBreakEvery ? .longBreak : .shortBreak
            let breakName = nextBreak == .longBreak ? "long break" : "short break"
            let body = state.task.map { "Nice work on “\($0.title)”. Time for a \(breakName)." }
                ?? "Nice work. Time for a \(breakName)."
            result.append(PlannedNotification(
                id: "deep.focus-end",
                title: "Focus session complete",
                body: body,
                date: endDate,
                playsSound: settings.soundEnabled
            ))
            // With auto-start, the break starts right away (even with the app in the background),
            // so tell the user when it ends too.
            if settings.autoStartNext {
                result.append(PlannedNotification(
                    id: "deep.break-end",
                    title: "Break's over",
                    body: "Ready to go deep again?",
                    date: endDate.addingTimeInterval(settings.duration(for: nextBreak)),
                    playsSound: settings.soundEnabled
                ))
            }
        case .shortBreak, .longBreak:
            result.append(PlannedNotification(
                id: "deep.break-end",
                title: "Break's over",
                body: "Ready to go deep again?",
                date: endDate,
                playsSound: settings.soundEnabled
            ))
        }
        return result
    }
}
