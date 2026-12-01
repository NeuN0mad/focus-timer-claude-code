import Foundation
import SwiftData

/// Sample data for `-demo` launches only. Every row has `isSample = true`, the UI shows a
/// "Sample data" badge, and it lives in a separate store file (`DeepDemo.store`) that's
/// rebuilt on every demo launch. It's never written to the user's real store.
@MainActor
enum DemoData {
    /// Seeds three projects and about two weeks of sessions. Returns the task for the demo session.
    @discardableResult
    static func seed(into context: ModelContext, now: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> UUID? {
        var rng = SeededGenerator(seed: 20_261_201)

        let blueprint: [(name: String, colorHex: String, tasks: [String])] = [
            ("Thesis", "8B7CFF", ["Draft chapter 3", "Literature review", "Edit methods section"]),
            ("Product design", "34D1C6", ["Onboarding flow", "Icon exploration", "Usability notes"]),
            ("Spanish", "FFB547", ["Vocabulary deck", "Listening practice", "Grammar drills"]),
        ]

        let created = calendar.date(byAdding: .day, value: -20, to: now) ?? now
        var tasks: [FocusTask] = []
        for (index, item) in blueprint.enumerated() {
            let project = Project(name: item.name, colorHex: item.colorHex, createdAt: created.addingTimeInterval(Double(index)), isSample: true)
            context.insert(project)
            for (taskIndex, title) in item.tasks.enumerated() {
                let task = FocusTask(title: title, project: project, createdAt: created.addingTimeInterval(Double(index * 10 + taskIndex)), isSample: true)
                context.insert(task)
                tasks.append(task)
            }
        }
        // One finished task, so the "Done" section shows.
        tasks.first { $0.title == "Icon exploration" }?.isDone = true

        let today = calendar.startOfDay(for: now)
        for dayOffset in 0...14 {
            // Leave a gap 9 days ago, so the current and best streaks tell different stories.
            if dayOffset == 9 { continue }
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let sessionCount = Int.random(in: 2...6, using: &rng)
            var cursor = day.addingTimeInterval(8.5 * 3600 + Double(Int.random(in: 0...40, using: &rng)) * 60)

            for index in 0..<sessionCount {
                let roll = Int.random(in: 0..<10, using: &rng)
                let planned = roll < 7 ? 25.0 : (roll < 9 ? 50.0 : 25.0)
                let completed = roll != 9
                let focusedMinutes = completed ? planned : Double(Int.random(in: 9...20, using: &rng))
                let start = cursor
                let end = start.addingTimeInterval(focusedMinutes * 60)
                // Only add sessions that have already ended, with some room before now.
                guard end < now.addingTimeInterval(-15 * 60) else { break }

                // Weighted so projects get different shares: Thesis the most, Spanish the least.
                let projectPick = Int.random(in: 0..<10, using: &rng)
                let projectIndex = projectPick < 5 ? 0 : (projectPick < 8 ? 1 : 2)
                let candidates = tasks.filter { $0.project?.name == blueprint[projectIndex].name }
                let task = candidates[Int.random(in: 0..<candidates.count, using: &rng)]

                context.insert(FocusSession(
                    startDate: start,
                    endDate: end,
                    focusedSeconds: focusedMinutes * 60,
                    plannedSeconds: planned * 60,
                    completed: completed,
                    task: task,
                    project: task.project,
                    isSample: true
                ))
                let breakMinutes = index == 2 ? 60 : Int.random(in: 5...20, using: &rng)
                cursor = end.addingTimeInterval(Double(breakMinutes) * 60)
            }
        }

        try? context.save()
        return tasks.first { $0.title == "Draft chapter 3" }?.id
    }
}

/// SplitMix64: a tiny deterministic generator, so every demo run looks the same.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
