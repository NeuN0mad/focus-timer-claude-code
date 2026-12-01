import SwiftData
import SwiftUI

struct HistoryScreen: View {
    @Environment(SessionEngine.self) private var engine
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FocusSession.endDate, order: .reverse) private var sessions: [FocusSession]

    private var days: [(day: Date, sessions: [FocusSession])] {
        let calendar = Calendar.autoupdatingCurrent
        let grouped = Dictionary(grouping: sessions) { calendar.startOfDay(for: $0.endDate) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }

    var body: some View {
        List {
            ForEach(days, id: \.day) { group in
                Section {
                    ForEach(group.sessions) { session in
                        HistoryRow(session: session)
                            .listRowBackground(Brand.card)
                    }
                    .onDelete { offsets in
                        delete(offsets.map { group.sessions[$0] })
                    }
                } header: {
                    HStack {
                        Text(group.day.formatted(.dateTime.weekday(.wide).month().day()))
                        Spacer()
                        Text(TimeFormat.duration(group.sessions.reduce(0) { $0 + $1.focusedSeconds }))
                            .monospacedDigit()
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Brand.background.ignoresSafeArea())
        .overlay {
            if sessions.isEmpty {
                ContentUnavailableView(
                    "No sessions yet",
                    systemImage: "clock",
                    description: Text("Finished and ended-early sessions show up here.")
                )
            }
        }
        .navigationTitle("History")
        .toolbar {
            EditButton()
        }
    }

    private func delete(_ items: [FocusSession]) {
        for session in items {
            modelContext.delete(session)
        }
        engine.save()
    }
}

struct HistoryRow: View {
    let session: FocusSession

    var body: some View {
        let color = Color(hex: session.project?.colorHex ?? Brand.lagoonHex)
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 5, height: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.task?.title ?? session.project?.name ?? "Focus session")
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(session.startDate.formatted(date: .omitted, time: .shortened) + "–" + session.endDate.formatted(date: .omitted, time: .shortened))
                    if !session.completed {
                        Text("· ended early")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text(TimeFormat.duration(session.focusedSeconds))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(TimeFormat.spokenDuration(session.focusedSeconds) + (session.completed ? ", completed" : ", ended early"))
    }
}
