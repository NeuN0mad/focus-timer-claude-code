import Foundation

/// A request to change the timer from outside the main UI: Live Activity buttons,
/// the Control Center control, Siri and Shortcuts.
enum TimerCommand: Codable, Equatable, Sendable {
    case startFocus(taskID: UUID?)
    case toggle
    case endEarly
    case skipBreak
}

/// Delivers commands to the app's session engine.
///
/// In the app process the engine installs `handler`, so commands run right away.
/// Anywhere else (or before the engine exists), commands are queued in the App Group,
/// and the engine runs them as soon as it starts.
@MainActor
enum TimerCommandCenter {
    static var handler: (@MainActor (TimerCommand) -> Void)?
    /// Set by the app: waits until the side effects of handled commands are applied.
    static var waitForSideEffects: (@MainActor () async -> Void)?

    private static let queueKey = "pendingTimerCommands"

    static func send(_ command: TimerCommand) {
        if let handler {
            handler(command)
        } else {
            enqueue(command)
        }
    }

    /// For App Intents: sends the command, then waits for its side effects (Live Activity,
    /// notifications) before returning. iOS can suspend a background-launched app the
    /// moment `perform()` returns, and pending updates would then never land.
    static func perform(_ command: TimerCommand) async {
        send(command)
        await waitForSideEffects?()
    }

    static func drain() -> [TimerCommand] {
        let defaults = AppGroup.defaults
        guard let data = defaults.data(forKey: queueKey) else { return [] }
        defaults.removeObject(forKey: queueKey)
        return (try? JSONDecoder().decode([TimerCommand].self, from: data)) ?? []
    }

    private static func enqueue(_ command: TimerCommand) {
        let defaults = AppGroup.defaults
        var pending = (defaults.data(forKey: queueKey)).flatMap { try? JSONDecoder().decode([TimerCommand].self, from: $0) } ?? []
        pending.append(command)
        if let data = try? JSONEncoder().encode(pending) {
            defaults.set(data, forKey: queueKey)
        }
    }
}
