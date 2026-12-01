import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            LockScreenActivityView(timer: context.state.timer, isStale: context.isStale)
                .activityBackgroundTint(Color(hex: "0A0E1F").opacity(0.88))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let timer = context.state.timer
            let isStale = context.isStale
            let color = accent(for: timer)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        Image(systemName: timer.kind.symbol)
                            .foregroundStyle(color)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(title(for: timer))
                                .font(.headline)
                                .lineLimit(1)
                            Text(subtitle(for: timer, isStale: isStale))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(timer: timer, isStale: isStale)
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .foregroundStyle(color)
                        .frame(maxWidth: 110, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 14) {
                        LinearProgress(timer: timer, isStale: isStale, color: color)
                        PauseResumeButton(timer: timer, color: color, compact: true)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 6)
                }
            } compactLeading: {
                RingProgress(timer: timer, isStale: isStale, color: color)
                    .frame(width: 22, height: 22)
            } compactTrailing: {
                Countdown(timer: timer, isStale: isStale)
                    .foregroundStyle(color)
                    .frame(maxWidth: 46)
            } minimal: {
                RingProgress(timer: timer, isStale: isStale, color: color)
            }
            .keylineTint(color)
        }
    }
}

private func accent(for timer: TimerState) -> Color {
    Brand.color(for: timer.kind, projectHex: timer.task?.colorHex)
}

private func title(for timer: TimerState) -> String {
    timer.kind == .focus ? (timer.task?.title ?? "Focus") : timer.kind.title
}

private func subtitle(for timer: TimerState, isStale: Bool) -> String {
    if isStale { return timer.kind == .focus ? "Session complete" : "Break's over" }
    if timer.phase == .paused { return "Paused" }
    if timer.kind == .focus { return timer.task?.projectName ?? "Going deep" }
    return "Recharging"
}

private struct LockScreenActivityView: View {
    let timer: TimerState
    let isStale: Bool

    var body: some View {
        let color = accent(for: timer)
        HStack(spacing: 14) {
            ZStack {
                RingProgress(timer: timer, isStale: isStale, color: color)
                Image(systemName: timer.kind.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(color)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle().fill(color).frame(width: 7, height: 7)
                    Text(subtitle(for: timer, isStale: isStale))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                Text(title(for: timer))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Countdown(timer: timer, isStale: isStale, alignment: .leading)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 0)
            if !isStale {
                PauseResumeButton(timer: timer, color: color, compact: false)
            }
        }
        .padding(16)
    }
}

/// Counts down on its own while running, so the app doesn't need to update it.
private struct Countdown: View {
    let timer: TimerState
    let isStale: Bool
    var alignment: TextAlignment = .trailing

    var body: some View {
        Group {
            if !isStale, let range = timer.countdownRange {
                Text(timerInterval: range, countsDown: true)
            } else {
                Text(TimeFormat.clock(isStale ? 0 : timer.remaining(at: .now)))
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(alignment)
    }
}

private struct RingProgress: View {
    let timer: TimerState
    let isStale: Bool
    let color: Color

    var body: some View {
        Group {
            if !isStale, let range = timer.countdownRange {
                ProgressView(timerInterval: range, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            } else {
                ProgressView(value: isStale ? 0 : timer.fractionRemaining(at: .now))
            }
        }
        .progressViewStyle(.circular)
        .tint(color)
    }
}

private struct LinearProgress: View {
    let timer: TimerState
    let isStale: Bool
    let color: Color

    var body: some View {
        Group {
            if !isStale, let range = timer.countdownRange {
                ProgressView(timerInterval: range, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            } else {
                ProgressView(value: isStale ? 0 : timer.fractionRemaining(at: .now))
            }
        }
        .progressViewStyle(.linear)
        .tint(color)
    }
}

/// Runs `ToggleTimerIntent` in the app's process. It works from the Lock Screen without unlocking.
private struct PauseResumeButton: View {
    let timer: TimerState
    let color: Color
    let compact: Bool

    var body: some View {
        let isRunning = timer.phase == .running
        Button(intent: ToggleTimerIntent()) {
            if compact {
                Label(isRunning ? "Pause" : "Resume", systemImage: isRunning ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(hex: "0A0E1F"))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(color, in: .capsule)
            } else {
                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color(hex: "0A0E1F"))
                    .frame(width: 50, height: 50)
                    .background(color, in: .circle)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRunning ? "Pause" : "Resume")
    }
}
