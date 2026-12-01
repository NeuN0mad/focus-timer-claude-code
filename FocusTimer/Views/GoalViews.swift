import SwiftData
import SwiftUI

/// A thin ring for progress toward a goal. It can go past 100%: the ring stays full and gets a checkmark.
struct GoalRing: View {
    let progress: Double
    var color: Color = Brand.lagoon
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: progress)
        }
    }
}

/// Today's progress toward the daily goal, computed from SwiftData.
struct GoalProgress: Equatable {
    var value: Int
    var target: Int
    var kind: FocusSettings.GoalKind

    var fraction: Double { target > 0 ? Double(value) / Double(target) : 0 }
    var isMet: Bool { value >= target }
    var unit: String { kind == .sessions ? (target == 1 ? "session" : "sessions") : "min" }

    init(records: [SessionRecord], day: DateInterval, settings: FocusSettings) {
        kind = settings.goalKind
        target = settings.goalTarget
        switch settings.goalKind {
        case .sessions: value = StatsCalculator.completedSessions(records, in: day)
        case .minutes: value = Int(StatsCalculator.focusSeconds(records, in: day) / 60)
        }
    }
}

/// The goal ring in the timer screen's header.
struct TodayGoalBadge: View {
    @Query private var sessions: [FocusSession]
    private let day: DateInterval
    private let settings: FocusSettings

    init(dayStart: Date, settings: FocusSettings) {
        let day = StatsCalculator.day(containing: dayStart, calendar: .autoupdatingCurrent)
        let start = day.start
        // Sessions that ended today, including ones that started yesterday.
        _sessions = Query(filter: #Predicate<FocusSession> { $0.endDate >= start })
        self.day = day
        self.settings = settings
    }

    var body: some View {
        let progress = GoalProgress(records: sessions.map(\.record), day: day, settings: settings)
        HStack(spacing: 10) {
            ZStack {
                GoalRing(progress: progress.fraction, lineWidth: 5)
                if progress.isMet {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Brand.lagoon)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(progress.value)/\(progress.target)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("\(progress.unit) today")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .padding(.vertical, 6)
        .background(Brand.card, in: .capsule)
        .animation(.spring(duration: 0.5), value: progress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily goal")
        .accessibilityValue("\(progress.value) of \(progress.target) \(progress.unit)\(progress.isMet ? ", goal reached" : "")")
    }
}
