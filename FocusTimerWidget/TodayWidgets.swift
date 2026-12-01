import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let summary: TodaySummary
}

/// Reads the snapshot the app writes. Adds an entry at midnight, so "today" resets
/// on time even if the app doesn't run.
struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, summary: TodaySummary(
            focusSeconds: 95 * 60, sessions: 4, streak: 6, bestStreak: 11,
            goalKind: .sessions, goalTarget: 6, isSample: false
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.autoupdatingCurrent
        var entries = [entry(at: now)]
        let nextMidnight = calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
        if let nextMidnight {
            entries.append(entry(at: nextMidnight))
        }
        completion(Timeline(entries: entries, policy: nextMidnight.map { .after($0) } ?? .atEnd))
    }

    private func entry(at date: Date) -> TodayEntry {
        TodayEntry(
            date: date,
            summary: WidgetSnapshot.load().summary(at: date, calendar: .autoupdatingCurrent, settings: .load())
        )
    }
}

// MARK: - Home Screen

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKinds.today, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(
                        colors: [Color(hex: "0B1A3A"), Color(hex: "0A0E1F")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
        }
        .configurationDisplayName("Today")
        .description("Your daily goal ring, focus time and streak.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .systemMedium: medium
        default: small
        }
    }

    private var summary: TodaySummary { entry.summary }

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            Spacer(minLength: 0)
            HStack {
                Spacer()
                goalRing(size: 92, lineWidth: 11, valueFont: .title2)
                Spacer()
            }
            Spacer(minLength: 0)
        }
    }

    private var medium: some View {
        HStack(spacing: 18) {
            goalRing(size: 112, lineWidth: 12, valueFont: .title)
            VStack(alignment: .leading, spacing: 10) {
                header
                metric(symbol: "clock.fill", value: TimeFormat.duration(summary.focusSeconds), label: "focused", color: Brand.lagoon)
                metric(symbol: "checkmark.circle.fill", value: "\(summary.sessions)", label: summary.sessions == 1 ? "session" : "sessions", color: Brand.iris)
                metric(symbol: "water.waves", value: "\(summary.streak)", label: summary.streak == 1 ? "day streak" : "day streak", color: Color(hex: Brand.breakHex))
            }
            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Today")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))
            if summary.isSample {
                Text("SAMPLE")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Color(hex: "FFB547"))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color(hex: "FFB547").opacity(0.18), in: .capsule)
            }
        }
    }

    private func goalRing(size: CGFloat, lineWidth: CGFloat, valueFont: Font) -> some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: summary.goalFraction)
                .stroke(Brand.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            VStack(spacing: 0) {
                if summary.isGoalMet {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Brand.lagoon)
                }
                Text("\(summary.goalValue)")
                    .font(valueFont.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text("of \(summary.goalTarget) \(summary.goalUnit)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(lineWidth)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily goal")
        .accessibilityValue("\(summary.goalValue) of \(summary.goalTarget) \(summary.goalUnit)")
    }

    private func metric(symbol: String, value: String, label: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(color)
                .frame(width: 16)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
            Text(label)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lock Screen

struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKinds.lockScreen, provider: TodayProvider()) { entry in
            LockScreenWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Deep Today")
        .description("Daily goal and streak on your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        let summary = entry.summary
        switch family {
        case .accessoryCircular:
            Gauge(value: summary.goalFraction) {
                Image(systemName: "water.waves")
            } currentValueLabel: {
                Text("\(summary.goalValue)")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .accessibilityLabel("Daily goal, \(summary.goalValue) of \(summary.goalTarget) \(summary.goalUnit)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Label("Deep", systemImage: "water.waves")
                    .font(.headline)
                    .widgetAccentable()
                Text("\(TimeFormat.duration(summary.focusSeconds)) · \(summary.sessions) \(summary.sessions == 1 ? "session" : "sessions")")
                Text(summary.streak == 1 ? "1 day streak" : "\(summary.streak) day streak")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        default:
            Text("\(TimeFormat.duration(summary.focusSeconds)) focused · \(summary.streak)d streak")
        }
    }
}
