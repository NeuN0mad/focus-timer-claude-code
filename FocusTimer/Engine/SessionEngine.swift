import Foundation
import Observation
import os
import SwiftData
import UIKit
import WidgetKit

/// The single owner of the running timer. It applies `TimerState` transitions,
/// logs finished focus to SwiftData, and keeps the side effects (Live Activity,
/// completion check) in step.
@MainActor
@Observable
final class SessionEngine {
    private(set) var state: TimerState {
        didSet {
            if state != oldValue {
                TimerStateStore.save(state)
            }
        }
    }

    var settings: FocusSettings {
        didSet {
            guard settings != oldValue else { return }
            settings.save()
            state.apply(settings)
            sideEffects()
            // Only goal changes affect widgets. Reloading on every stepper tick would burn the reload budget.
            if settings.goalKind != oldValue.goalKind || settings.goalTarget != oldValue.goalTarget {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    /// Bumped on every start and finish. Views use them as haptic and sound triggers.
    private(set) var startEvents = 0
    private(set) var finishEvents = 0
    private(set) var lastFinishedKind: TimerState.Kind?
    /// Start of the current calendar day. It changes at midnight and on time zone changes, so "today" views refresh.
    private(set) var dayStart: Date

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored private let liveActivity = LiveActivityController()
    @ObservationIgnored private let feedback = FeedbackPlayer()
    @ObservationIgnored private let notifications = NotificationScheduler()
    @ObservationIgnored private var lastNotificationPlan: [PlannedNotification]?
    @ObservationIgnored private var completionTask: Task<Void, Never>?
    @ObservationIgnored private let logger = Logger(subsystem: "com.nomad.focustimer", category: "Engine")
    /// The engine lives as long as the app, so these observers are never removed.
    @ObservationIgnored private var timeObservers: [NSObjectProtocol] = []

    private var context: ModelContext { container.mainContext }

    init(container: ModelContainer, settings: FocusSettings = .load(), restoredState: TimerState? = TimerStateStore.load()) {
        self.container = container
        self.settings = settings
        var restored = restoredState ?? TimerState(duration: settings.duration(for: .focus))
        restored.apply(settings)
        state = restored
        dayStart = Calendar.autoupdatingCurrent.startOfDay(for: .now)

        // Task validation waits for the foreground (sceneBecameActive). A background launch for
        // a Live Activity button shouldn't change what the Live Activity shows.
        liveActivity.reconcile(with: state)
        refresh()
        processPendingCommands()
        sideEffects()
        dataChanged()
        observeTimeChanges()
    }

    /// Call when the scene becomes active: catches up with the clock, runs queued commands,
    /// and brings back a Live Activity that failed to start or was dismissed.
    func sceneBecameActive() {
        refresh()
        validateTask()
        processPendingCommands()
        liveActivity.resync(with: state)
    }

    /// Midnight, time zone changes and manual clock changes all move "today" and session end times.
    private func observeTimeChanges() {
        let names: [Notification.Name] = [
            .NSCalendarDayChanged,
            .NSSystemTimeZoneDidChange,
            .NSSystemClockDidChange,
            UIApplication.significantTimeChangeNotification,
        ]
        for name in names {
            let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.timeDidChange()
                }
            }
            timeObservers.append(observer)
        }
    }

    private func timeDidChange() {
        refresh()
        dataChanged()
        // End dates are wall-clock dates, so the completion check and notifications must be re-aimed.
        lastNotificationPlan = nil
        sideEffects()
    }

    /// Drops or refreshes the selected task if it was deleted or renamed while the engine wasn't watching.
    private func validateTask() {
        guard let id = state.task?.id else { return }
        let info = fetchTask(id)?.info
        if info != state.task {
            state.task = info
        }
    }

    /// Waits until the Live Activity and notifications reflect the current state.
    /// App Intents await this, because iOS may suspend the app as soon as `perform()` returns.
    func waitForSideEffects() async {
        await liveActivity.waitUntilApplied()
        await notifications.waitUntilApplied()
    }

    /// Runs commands that arrived while no engine was listening (for example
    /// from the Control Center control before the app finished launching).
    func processPendingCommands() {
        for command in TimerCommandCenter.drain() {
            handle(command)
        }
    }

    // MARK: - Commands

    func handle(_ command: TimerCommand) {
        switch command {
        case .startFocus(let taskID):
            startFocus(taskID: taskID)
        case .toggle:
            toggle()
        case .endEarly:
            endEarly()
        case .skipBreak:
            skipBreak()
        }
    }

    /// Picks the task for the next focus session. Not allowed while a focus session is going.
    func setTask(_ task: FocusTask?) {
        guard !(state.kind == .focus && state.isActive) else { return }
        state.task = task?.info
        sideEffects()
    }

    func startFocus(on task: FocusTask?) {
        startFocus(taskID: task?.id)
    }

    /// Starts focus, optionally on a task. Ends a running break first. If another
    /// task is being focused on, that session ends early and its time is saved.
    func startFocus(taskID: UUID?) {
        refresh()
        let now = Date.now
        let info = taskID.flatMap(fetchTask)?.info

        if state.kind == .focus, state.isActive {
            let sameTask = info == nil || info?.id == state.task?.id
            if sameTask {
                if state.phase == .paused {
                    state.start(at: now)
                    startEvents += 1
                    sideEffects()
                }
                return
            }
            log(state.endEarly(at: now, settings: settings)?.focus)
        } else if state.kind.isBreak {
            state.skipBreak(settings: settings)
        }

        if let info {
            state.task = info
        }
        state.start(at: now)
        startEvents += 1
        sideEffects()
    }

    /// `-demo` only: starts a fresh 25-minute focus session on a sample task, whatever
    /// the user's focus length is. The user's settings aren't changed.
    func startDemoSession(taskID: UUID?) {
        var demoSettings = settings
        demoSettings.focusMinutes = 25
        state.prepare(.focus, settings: demoSettings)
        state.completedFocusInCycle = 1
        state.task = taskID.flatMap(fetchTask)?.info
        state.start(at: .now)
        startEvents += 1
        sideEffects()
    }

    func toggle() {
        state.phase == .running ? pause() : start()
    }

    func start() {
        refresh()
        guard state.phase != .running else { return }
        state.start(at: .now)
        startEvents += 1
        sideEffects()
    }

    func pause() {
        refresh()
        guard state.phase == .running else { return }
        state.pause(at: .now)
        sideEffects()
    }

    /// Ends the session now. Focus time so far is saved.
    func endEarly() {
        refresh()
        log(state.endEarly(at: .now, settings: settings)?.focus)
        sideEffects()
    }

    func skipBreak() {
        refresh()
        guard state.kind.isBreak else { return }
        state.skipBreak(settings: settings)
        if settings.autoStartNext {
            state.start(at: .now)
            startEvents += 1
        }
        sideEffects()
    }

    /// Catches up with the clock. Call it at launch, on foreground, and when a session's time is up.
    ///
    /// If several sessions ended while the app was away, they finish one after another.
    /// Auto-start only goes on into a *break* after a late finish. A focus session
    /// the user wasn't there for is never started (or logged) behind their back.
    func refresh(now: Date = .now) {
        updateDay(now: now)
        var changed = false
        while state.isDue(at: now), let endDate = state.endDate, let outcome = state.complete(settings: settings) {
            changed = true
            log(outcome.focus)
            let isTimely = now.timeIntervalSince(endDate) < 3
            if isTimely {
                lastFinishedKind = outcome.endedKind
                finishEvents += 1
                if settings.soundEnabled {
                    feedback.playChime()
                }
            }
            if settings.autoStartNext, isTimely || state.kind.isBreak {
                // Chain from the exact end time, so no seconds are lost to timer delay.
                state.start(at: endDate)
            }
        }
        if changed {
            sideEffects()
        }
    }

    // MARK: - Data

    /// Clears the selected task if it was deleted.
    func tasksDeleted(ids: Set<UUID>) {
        guard let current = state.task?.id, ids.contains(current) else { return }
        state.task = nil
        sideEffects()
    }

    /// Refreshes the selected task's title and color after the user edits them.
    func taskDetailsChanged() {
        guard let id = state.task?.id else { return }
        if let task = fetchTask(id) {
            state.task = task.info
        } else {
            state.task = nil
        }
        sideEffects()
    }

    func save() {
        do {
            try context.save()
        } catch {
            logger.error("Save failed: \(error.localizedDescription, privacy: .public)")
        }
        dataChanged()
    }

    /// Call after sessions or projects change. Rewrites the widget snapshot, and reloads
    /// widgets only if it actually changed, to stay within WidgetKit's reload budget.
    func dataChanged() {
        do {
            let sessions = try context.fetch(FetchDescriptor<FocusSession>())
            let snapshot = WidgetSnapshot.make(
                records: sessions.map(\.record),
                now: .now,
                calendar: .autoupdatingCurrent,
                isSample: sessions.contains(where: \.isSample)
            )
            guard snapshot != WidgetSnapshot.load() else { return }
            snapshot.save()
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            logger.error("Could not build widget snapshot: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func log(_ focus: FinishedFocus?) {
        guard let focus else { return }
        let task = focus.task.flatMap { fetchTask($0.id) }
        let session = FocusSession(
            startDate: focus.start,
            endDate: focus.end,
            focusedSeconds: focus.focusedSeconds,
            plannedSeconds: focus.plannedSeconds,
            completed: focus.completed,
            task: task,
            project: task?.project
        )
        context.insert(session)
        save()
    }

    private func fetchTask(_ id: UUID) -> FocusTask? {
        var descriptor = FetchDescriptor<FocusTask>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func updateDay(now: Date) {
        let start = Calendar.autoupdatingCurrent.startOfDay(for: now)
        if start != dayStart {
            dayStart = start
            dataChanged()
        }
    }

    // MARK: - Side effects

    private func sideEffects() {
        liveActivity.sync(with: state)
        scheduleCompletionCheck()
        let plan = NotificationPlanner.plan(for: state, settings: settings)
        if plan != lastNotificationPlan {
            lastNotificationPlan = plan
            notifications.replace(with: plan)
        }
    }

    private func scheduleCompletionCheck() {
        completionTask?.cancel()
        guard state.phase == .running, let endDate = state.endDate else { return }
        completionTask = Task { [weak self] in
            let delay = endDate.timeIntervalSinceNow
            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
            }
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }
}
