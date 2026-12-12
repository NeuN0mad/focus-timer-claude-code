import Charts
import SwiftData
import SwiftUI

struct StatsScreen: View {
    enum Range: String, CaseIterable, Identifiable {
        case today = "Today"
        case week = "Week"
        case month = "Month"
        var id: String { rawValue }
    }

    @Environment(SessionEngine.self) private var engine
    @Query(sort: \FocusSession.endDate, order: .reverse) private var sessions: [FocusSession]
    @State private var range: Range = .week

    private var calendar: Calendar { .autoupdatingCurrent }

    var body: some View {
        // Reading dayStart re-renders this screen at midnight and on time zone changes.
        let _ = engine.dayStart
        let records = sessions.map(\.record)
        let now = Date.now
        let interval = interval(for: range, now: now)
        let unit: Calendar.Component = range == .today ? .hour : .day
        let buckets = StatsCalculator.buckets(records, in: interval, by: unit, calendar: calendar)
        let total = StatsCalculator.focusSeconds(records, in: interval)
        let completed = StatsCalculator.completedSessions(records, in: interval)
        let streak = StatsCalculator.streaks(records, today: now, calendar: calendar)
        let bestDay = StatsCalculator.bestDay(records, endingOn: now, calendar: calendar)
        let slices = StatsCalculator.projectBreakdown(records, in: interval)

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if sessions.contains(where: \.isSample) {
                        SampleDataBanner()
                    }
                    Picker("Range", selection: $range) {
                        ForEach(Range.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    summaryTiles(total: total, completed: completed, buckets: buckets, now: now)
                    chartCard(buckets: buckets, unit: unit)
                    streakCard(streak)
                    bestDayCard(bestDay)
                    projectsCard(slices: slices, total: total)

                    NavigationLink {
                        HistoryScreen()
                    } label: {
                        HStack {
                            Label("Session history", systemImage: "clock.arrow.circlepath")
                                .font(.headline)
                            Spacer()
                            Text("\(sessions.count)")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .background(Brand.card, in: .rect(cornerRadius: 20))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Brand.background.ignoresSafeArea())
            .navigationTitle("Stats")
            .animation(.smooth, value: range)
        }
    }

    private func interval(for range: Range, now: Date) -> DateInterval {
        switch range {
        case .today: StatsCalculator.day(containing: now, calendar: calendar)
        case .week: Self.rollingDays(7, endingOn: now, calendar: calendar)
        case .month: Self.rollingDays(30, endingOn: now, calendar: calendar)
        }
    }

    /// The last `count` days, including today. Rolling windows keep the charts full
    /// on a Monday or on the 1st, when calendar weeks and months would be nearly empty.
    static func rollingDays(_ count: Int, endingOn now: Date, calendar: Calendar) -> DateInterval {
        StatsCalculator.rollingDays(count, endingOn: now, calendar: calendar)
    }

    private func summaryTiles(total: Double, completed: Int, buckets: [StatsBucket], now: Date) -> some View {
        let third: (String, String)
        if range == .today {
            let today = StatsCalculator.day(containing: now, calendar: calendar)
            let goal = GoalProgress(records: sessions.map(\.record), day: today, settings: engine.settings)
            third = ("Goal", "\(Int((goal.fraction * 100).rounded()))%")
        } else {
            // Average over the days that have started so far.
            let elapsedDays = max(1, buckets.filter { $0.start <= now }.count)
            third = ("Daily average", TimeFormat.duration(total / Double(elapsedDays)))
        }
        return HStack(spacing: 12) {
            StatTile(title: "Focus time", value: TimeFormat.duration(total))
            StatTile(title: "Sessions", value: "\(completed)", color: Brand.iris)
            StatTile(title: third.0, value: third.1, color: Color(hex: Brand.breakHex))
        }
    }

    private func chartCard(buckets: [StatsBucket], unit: Calendar.Component) -> some View {
        Card(title: range == .today ? "Today by hour" : (range == .week ? "Last 7 days" : "Last 30 days")) {
            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Time", bucket.start, unit: unit),
                    y: .value("Minutes", bucket.focusSeconds / 60)
                )
                .foregroundStyle(Brand.gradient)
                .cornerRadius(4)
                .accessibilityLabel(bucket.start.formatted(unit == .hour ? .dateTime.hour() : .dateTime.weekday(.wide).day()))
                .accessibilityValue(TimeFormat.spokenDuration(bucket.focusSeconds))

                if range != .today, engine.settings.goalKind == .minutes {
                    RuleMark(y: .value("Goal", engine.settings.goalMinutes))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(.secondary)
                        .annotation(position: .top, alignment: .leading) {
                            Text("Goal").font(.caption2).foregroundStyle(.secondary)
                        }
                }
            }
            .chartXAxis {
                switch range {
                case .today:
                    AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.hour())
                    }
                case .week:
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                    }
                case .month:
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.3))
                    AxisValueLabel {
                        if let minutes = value.as(Double.self) {
                            Text("\(Int(minutes))m")
                        }
                    }
                }
            }
            .frame(height: 200)
        }
    }

    private func streakCard(_ streak: StreakInfo) -> some View {
        Card(title: "Streak") {
            HStack(spacing: 12) {
                streakValue(streak.current, label: "Current", symbol: "water.waves", color: Brand.lagoon)
                Divider().frame(height: 44)
                streakValue(streak.best, label: "Best", symbol: "trophy.fill", color: Color(hex: "FFB547"))
            }
        }
    }

    private func streakValue(_ days: Int, label: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.15), in: .circle)
            VStack(alignment: .leading, spacing: 0) {
                Text(days == 1 ? "1 day" : "\(days) days")
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func bestDayCard(_ best: BestDay?) -> some View {
        Card(title: "Best day · last 7 days") {
            if let best {
                let weekday = best.day.formatted(.dateTime.weekday(.wide))
                let shownSeconds = Double(best.minutes) * 60
                HStack(spacing: 12) {
                    Image(systemName: "star.fill")
                        .font(.title2)
                        .foregroundStyle(Brand.iris)
                        .frame(width: 44, height: 44)
                        .background(Brand.iris.opacity(0.15), in: .circle)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(weekday)
                            .font(.title3.weight(.semibold))
                        Text(best.day.formatted(.dateTime.month(.abbreviated).day()))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Text(TimeFormat.duration(shownSeconds))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Best day this week")
                .accessibilityValue("\(weekday), \(TimeFormat.spokenDuration(shownSeconds))")
            } else {
                Text("No focus time in the last 7 days yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
    }

    @ViewBuilder
    private func projectsCard(slices: [ProjectSlice], total: Double) -> some View {
        Card(title: "Projects") {
            if slices.isEmpty {
                Text("No focus time in this period yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                HStack(alignment: .center, spacing: 20) {
                    Chart(slices) { slice in
                        SectorMark(angle: .value("Time", slice.seconds), innerRadius: .ratio(0.62), angularInset: 2)
                            .foregroundStyle(Color(hex: slice.colorHex))
                            .cornerRadius(3)
                    }
                    .frame(width: 120, height: 120)
                    .overlay {
                        VStack(spacing: 0) {
                            Text(TimeFormat.duration(total))
                                .font(.headline)
                                .monospacedDigit()
                            Text("total").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(slices.prefix(5)) { slice in
                            HStack(spacing: 8) {
                                Circle().fill(Color(hex: slice.colorHex)).frame(width: 8, height: 8)
                                Text(slice.name)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(TimeFormat.duration(slice.seconds))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(slice.name)
                            .accessibilityValue("\(TimeFormat.spokenDuration(slice.seconds)), \(Int((slice.seconds / max(total, 1) * 100).rounded())) percent")
                        }
                    }
                }
            }
        }
    }
}

/// A rounded panel with a small title, used across the Stats screen.
struct Card<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.card, in: .rect(cornerRadius: 20))
    }
}
