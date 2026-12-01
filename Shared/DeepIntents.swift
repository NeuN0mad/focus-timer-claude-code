import AppIntents
import Foundation
import SwiftData

// These intents are built into both the app and the widget extension.
// The ones that change the timer send a `TimerCommand`. That runs right away in the app,
// or is queued for the app to pick up. See `TimerCommandCenter`.

struct TaskEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Task" }
    static var defaultQuery: TaskEntityQuery { TaskEntityQuery() }

    var id: UUID
    var title: String
    var projectName: String?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: projectName.map { LocalizedStringResource(stringLiteral: $0) }
        )
    }
}

struct TaskEntityQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [TaskEntity] {
        try Self.openTasks().filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [TaskEntity] {
        try Self.openTasks()
    }

    @MainActor
    private static func openTasks() throws -> [TaskEntity] {
        let context = ModelContext(try DataStore.shared())
        let descriptor = FetchDescriptor<FocusTask>(
            predicate: #Predicate { !$0.isDone },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        return try context.fetch(descriptor).map {
            TaskEntity(id: $0.id, title: $0.title, projectName: $0.project?.name)
        }
    }
}

struct StartFocusIntent: AppIntent {
    static var title: LocalizedStringResource { "Start Focus Session" }
    static var description: IntentDescription { IntentDescription("Starts a Deep focus session, optionally on a task.") }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Task")
    var task: TaskEntity?

    init() {}

    init(task: TaskEntity?) {
        self.task = task
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Start focusing on \(\.$task)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        await TimerCommandCenter.perform(.startFocus(taskID: task?.id))
        let minutes = FocusSettings.load().focusMinutes
        if let task {
            return .result(dialog: "Starting \(minutes) minutes of focus on \(task.title).")
        }
        return .result(dialog: "Starting a \(minutes)-minute focus session.")
    }
}

struct ShowTodayFocusIntent: AppIntent {
    static var title: LocalizedStringResource { "Show Today's Focus" }
    static var description: IntentDescription { IntentDescription("Tells you how much you've focused today and how your streak is going.") }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let summary = TodaySummary.current()
        let minutes = Int(summary.focusSeconds / 60)
        var text = minutes == 0
            ? "You haven't focused yet today."
            : "You've focused \(TimeFormat.spokenDuration(summary.focusSeconds)) today"
        if minutes > 0 {
            text += summary.sessions == 1 ? " across 1 session." : " across \(summary.sessions) sessions."
        }
        text += summary.isGoalMet
            ? " Daily goal reached."
            : " Goal: \(summary.goalValue) of \(summary.goalTarget) \(summary.goalUnit)."
        if summary.streak > 1 {
            text += " Your streak is \(summary.streak) days."
        }
        return .result(value: minutes, dialog: IntentDialog(stringLiteral: text))
    }
}

/// The pause and resume button on the Live Activity. `LiveActivityIntent` makes the
/// system run it in the app's process, waking the app if needed. No need to open the app.
struct ToggleTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "Pause or Resume Focus" }
    static var isDiscoverable: Bool { false }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        await TimerCommandCenter.perform(.toggle)
        return .result()
    }
}
