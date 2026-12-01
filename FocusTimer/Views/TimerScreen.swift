import SwiftUI

struct TimerScreen: View {
    @Environment(SessionEngine.self) private var engine
    @State private var showingTaskPicker = false
    @State private var confirmingEnd = false

    var body: some View {
        let state = engine.state
        let accent = Brand.color(for: state.kind, projectHex: state.task?.colorHex)

        NavigationStack {
            VStack(spacing: 20) {
                header(state: state, accent: accent)
                taskChip(state: state)
                Spacer(minLength: 8)
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: state.phase != .running)) { context in
                    TimerDial(state: state, now: context.date, accent: accent)
                }
                .frame(maxWidth: 340)
                CycleIndicator(completed: state.completedFocusInCycle, total: engine.settings.longBreakEvery, accent: accent)
                Spacer(minLength: 8)
                controls(state: state, accent: accent)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Brand.background.ignoresSafeArea())
            .animation(.spring(duration: 0.45), value: state.kind)
            .animation(.spring(duration: 0.35), value: state.phase)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .sheet(isPresented: $showingTaskPicker) {
                TaskPickerSheet()
            }
            .confirmationDialog("End this session now?", isPresented: $confirmingEnd, titleVisibility: .visible) {
                Button("End and save time", role: .destructive) { engine.endEarly() }
                Button("Keep going", role: .cancel) {}
            } message: {
                Text("The \(TimeFormat.duration(state.elapsed(at: .now))) you've focused so far will be saved.")
            }
        }
    }

    private func header(state: TimerState, accent: Color) -> some View {
        HStack {
            Label(state.kind.title, systemImage: state.kind.symbol)
                .font(.headline)
                .foregroundStyle(accent)
                .contentTransition(.symbolEffect(.replace))
            Spacer()
            TodayGoalBadge(dayStart: engine.dayStart, settings: engine.settings)
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private func taskChip(state: TimerState) -> some View {
        let lockedTask = state.kind == .focus && state.isActive
        Button {
            showingTaskPicker = true
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(Color(hex: state.task?.colorHex ?? Brand.lagoonHex))
                    .frame(width: 10, height: 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.task?.title ?? "Choose a task")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let project = state.task?.projectName {
                        Text(project)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if !lockedTask {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Brand.card, in: .capsule)
        }
        .buttonStyle(.plain)
        // Not `.disabled`: during a session the chip should stay readable, it just can't be changed.
        .allowsHitTesting(!lockedTask)
        .accessibilityLabel(state.task.map { "Task: \($0.title)" } ?? "No task selected")
        .accessibilityHint(lockedTask ? "" : "Choose what to focus on")
    }

    private func controls(state: TimerState, accent: Color) -> some View {
        VStack(spacing: 14) {
            Button {
                engine.toggle()
            } label: {
                Image(systemName: state.phase == .running ? "pause.fill" : "play.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Color(hex: "0A0E1F"))
                    .frame(width: 88, height: 88)
                    .background(accent, in: .circle)
                    .shadow(color: accent.opacity(0.5), radius: 16, y: 6)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(primaryLabel(state))

            secondaryButton(state: state)
                .frame(height: 32)
        }
    }

    private func primaryLabel(_ state: TimerState) -> String {
        switch state.phase {
        case .running: "Pause"
        case .paused: "Resume"
        case .idle: "Start \(state.kind.title.lowercased())"
        }
    }

    @ViewBuilder
    private func secondaryButton(state: TimerState) -> some View {
        if state.kind.isBreak {
            Button("Skip break", systemImage: "forward.end.fill") { engine.skipBreak() }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        } else if state.isActive {
            Button("End early", systemImage: "stop.fill") { confirmingEnd = true }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        } else {
            Color.clear
        }
    }
}

/// Shrinks a little when pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

/// Dots for the focus sessions done in the current cycle, up to the long break.
struct CycleIndicator: View {
    let completed: Int
    let total: Int
    let accent: Color

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<max(total, 1), id: \.self) { index in
                Capsule()
                    .fill(index < completed ? accent : Color.secondary.opacity(0.25))
                    .frame(width: index < completed ? 18 : 8, height: 8)
            }
        }
        .animation(.spring(duration: 0.4), value: completed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(completed) of \(total) focus sessions until the long break")
    }
}
