import Foundation
import os
import UserNotifications

/// Applies notification plans in order, off the main thread.
///
/// Some UserNotifications calls are synchronous XPC calls that can block. An earlier
/// build hung on launch because of one. Plans go through a stream that one
/// background task works through, so they're applied in order, and only the newest waiting plan matters.
final class NotificationScheduler: Sendable {
    private enum Operation: Sendable {
        case plan([PlannedNotification])
        case barrier(CheckedContinuation<Void, Never>)
    }

    private let continuation: AsyncStream<Operation>.Continuation

    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Operation.self)
        self.continuation = continuation
        Task.detached(priority: .utility) {
            for await operation in stream {
                switch operation {
                case .plan(let plan):
                    await Self.apply(plan)
                case .barrier(let waiter):
                    waiter.resume()
                }
            }
        }
    }

    /// Waits until every queued plan has been applied.
    func waitUntilApplied() async {
        await withCheckedContinuation { waiter in
            continuation.yield(.barrier(waiter))
        }
    }

    deinit {
        continuation.finish()
    }

    func replace(with plan: [PlannedNotification]) {
        continuation.yield(.plan(plan))
    }

    /// Asks for permission. Called from onboarding and Settings, never in the middle of a session.
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private static let logger = Logger(subsystem: "com.nomad.focustimer", category: "Notifications")

    private static func apply(_ plan: [PlannedNotification]) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["deep.focus-end", "deep.break-end"])
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = item.playsSound ? .default : nil
            content.interruptionLevel = .active
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, item.date.timeIntervalSinceNow), repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
            } catch {
                logger.error("Could not schedule \(item.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
