import Foundation
import SwiftData

@Model
final class Project {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var createdAt: Date
    /// Demo data loaded with `-demo`. It's shown with a "Sample data" badge.
    var isSample: Bool

    @Relationship(deleteRule: .cascade, inverse: \FocusTask.project)
    var tasks: [FocusTask] = []

    /// Sessions keep their history when a project is deleted. They show up as "No project".
    @Relationship(deleteRule: .nullify, inverse: \FocusSession.project)
    var sessions: [FocusSession] = []

    init(name: String, colorHex: String, createdAt: Date = .now, isSample: Bool = false) {
        id = UUID()
        self.name = name
        self.colorHex = colorHex
        self.createdAt = createdAt
        self.isSample = isSample
    }

    var totalFocusSeconds: TimeInterval {
        sessions.reduce(0) { $0 + $1.focusedSeconds }
    }

    var openTasks: [FocusTask] {
        tasks.filter { !$0.isDone }.sorted { $0.createdAt < $1.createdAt }
    }

    var doneTasks: [FocusTask] {
        tasks.filter(\.isDone).sorted { $0.createdAt < $1.createdAt }
    }
}

@Model
final class FocusTask {
    @Attribute(.unique) var id: UUID
    var title: String
    var isDone: Bool
    var createdAt: Date
    var isSample: Bool
    var project: Project?

    @Relationship(deleteRule: .nullify, inverse: \FocusSession.task)
    var sessions: [FocusSession] = []

    init(title: String, project: Project?, createdAt: Date = .now, isSample: Bool = false) {
        id = UUID()
        self.title = title
        isDone = false
        self.createdAt = createdAt
        self.isSample = isSample
        self.project = project
    }

    var totalFocusSeconds: TimeInterval {
        sessions.reduce(0) { $0 + $1.focusedSeconds }
    }

    var info: TaskInfo {
        TaskInfo(id: id, title: title, projectName: project?.name, colorHex: project?.colorHex)
    }
}

/// One logged focus session. Breaks are not logged.
@Model
final class FocusSession {
    @Attribute(.unique) var id: UUID
    var startDate: Date
    var endDate: Date
    var focusedSeconds: Double
    var plannedSeconds: Double
    /// True when the timer ran to zero, false when the user ended early.
    var completed: Bool
    var isSample: Bool
    var task: FocusTask?
    var project: Project?

    init(
        startDate: Date,
        endDate: Date,
        focusedSeconds: Double,
        plannedSeconds: Double,
        completed: Bool,
        task: FocusTask? = nil,
        project: Project? = nil,
        isSample: Bool = false
    ) {
        id = UUID()
        self.startDate = startDate
        self.endDate = endDate
        self.focusedSeconds = focusedSeconds
        self.plannedSeconds = plannedSeconds
        self.completed = completed
        self.task = task
        self.project = project
        self.isSample = isSample
    }

    /// A plain, Sendable copy for the stats code.
    var record: SessionRecord {
        SessionRecord(
            start: startDate,
            end: endDate,
            focusedSeconds: focusedSeconds,
            completed: completed,
            projectID: project?.id,
            projectName: project?.name,
            colorHex: project?.colorHex
        )
    }
}
