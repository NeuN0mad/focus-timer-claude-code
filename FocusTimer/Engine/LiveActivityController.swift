import ActivityKit
import Foundation
import os

/// Keeps one Live Activity in step with the timer state.
///
/// `Activity` is not `Sendable`, so this type keeps only the activity's id.
/// The async ActivityKit calls happen in nonisolated helpers that look the activity up again.
///
/// Every update and end goes through one ordered stream, worked through by a single task.
/// Separate `Task`s can run out of order, which once let a stale update land after a newer one
/// (the Live Activity showed no task while the app showed one).
@MainActor
final class LiveActivityController {
    private typealias FocusActivity = Activity<FocusActivityAttributes>
    private typealias Content = ActivityContent<FocusActivityAttributes.ContentState>

    private enum Operation: Sendable {
        case update(id: String, content: Content)
        case end(ids: [String])
        case barrier(CheckedContinuation<Void, Never>)
    }

    private static let logger = Logger(subsystem: "com.nomad.focustimer", category: "LiveActivity")
    private var activityID: String?
    private var lastState: TimerState?
    private let operations: AsyncStream<Operation>.Continuation

    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Operation.self)
        operations = continuation
        Task.detached(priority: .userInitiated) {
            for await operation in stream {
                switch operation {
                case .update(let id, let content):
                    await Self.update(id: id, content: content)
                case .end(let ids):
                    await Self.endImmediately(ids: ids)
                case .barrier(let continuation):
                    continuation.resume()
                }
            }
        }
    }

    /// Waits until every queued update and end has reached ActivityKit.
    func waitUntilApplied() async {
        await withCheckedContinuation { continuation in
            operations.yield(.barrier(continuation))
        }
    }

    /// Call once at launch with the restored state. Keeps the Live Activity
    /// of a session that is still going and ends any others.
    /// It reads the stale ids right away, so an activity started a moment later is never ended by mistake.
    func reconcile(with state: TimerState) {
        let existingIDs = FocusActivity.activities.map(\.id)
        let keptID = state.isActive ? existingIDs.first : nil
        activityID = keptID
        let staleIDs = existingIDs.filter { $0 != keptID }
        if !staleIDs.isEmpty {
            operations.yield(.end(ids: staleIDs))
        }
        sync(with: state)
    }

    /// Forgets an activity that ended or was dismissed, then syncs again even if the state is unchanged.
    /// Call it from the foreground, the only place a new activity can start.
    func resync(with state: TimerState) {
        if let activityID, !FocusActivity.activities.contains(where: { $0.id == activityID && $0.activityState == .active }) {
            self.activityID = nil
        }
        lastState = nil
        sync(with: state)
    }

    func sync(with state: TimerState) {
        guard state != lastState else { return }
        lastState = state
        guard state.isActive else {
            end()
            return
        }
        let content = Content(
            state: FocusActivityAttributes.ContentState(timer: state),
            staleDate: state.endDate,
            relevanceScore: state.phase == .running ? 100 : 50
        )
        if let activityID {
            operations.yield(.update(id: activityID, content: content))
        } else {
            request(content)
        }
    }

    private func request(_ content: Content) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            Self.logger.info("Live Activities are turned off by the user")
            return
        }
        do {
            let activity = try FocusActivity.request(attributes: FocusActivityAttributes(), content: content)
            activityID = activity.id
        } catch {
            // Typical cause: the request came while the app was in the background.
            Self.logger.error("Could not start Live Activity: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func end() {
        guard let activityID else { return }
        self.activityID = nil
        operations.yield(.end(ids: [activityID]))
    }

    // MARK: - Nonisolated ActivityKit calls

    private nonisolated static func update(id: String, content: Content) async {
        guard let activity = FocusActivity.activities.first(where: { $0.id == id }) else { return }
        await activity.update(content)
    }

    private nonisolated static func endImmediately(ids: [String]) async {
        for activity in FocusActivity.activities where ids.contains(activity.id) {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
