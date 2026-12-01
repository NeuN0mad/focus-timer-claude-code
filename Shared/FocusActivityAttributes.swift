import ActivityKit
import Foundation

/// Live Activity model. Shared by the app (which starts and updates it)
/// and the widget extension (which draws it).
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var timer: TimerState
    }
}

extension TimerState {
    /// The date range the system can count down on its own, with no app updates.
    /// Its start is chosen so the countdown progress shows the fraction left, even after a pause and resume.
    var countdownRange: ClosedRange<Date>? {
        guard phase == .running, let endDate else { return nil }
        return endDate.addingTimeInterval(-duration)...endDate
    }
}
