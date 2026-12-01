import SwiftUI

/// The big countdown ring. It's redrawn every frame while running, so the ring moves smoothly.
struct TimerDial: View {
    let state: TimerState
    let now: Date
    let accent: Color

    @ScaledMetric(relativeTo: .largeTitle) private var timeSize: CGFloat = 72
    private let lineWidth: CGFloat = 16

    var body: some View {
        let fraction = state.fractionRemaining(at: now)
        let remaining = state.remaining(at: now)

        ZStack {
            Circle()
                .stroke(accent.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: accent.opacity(0.45), radius: 14)
            VStack(spacing: 8) {
                timeText(remaining)
                Text(statusText)
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.6)
                    .foregroundStyle(.secondary)
            }
            .padding(lineWidth + 28)
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(lineWidth / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(state.kind.title), \(statusText)")
        .accessibilityValue("\(Duration.seconds(Int(remaining.rounded(.up))).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))) remaining")
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// A paused timer breathes gently, so it's clear at a glance that it isn't counting.
    @ViewBuilder
    private func timeText(_ remaining: TimeInterval) -> some View {
        let text = Text(TimeFormat.clock(remaining))
            .font(.system(size: timeSize, weight: .light, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
        if state.phase == .paused {
            text.phaseAnimator([1.0, 0.35]) { content, opacity in
                content.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 1.2)
            }
        } else {
            text
        }
    }

    private var statusText: String {
        switch state.phase {
        case .idle: "Ready"
        case .running: state.kind == .focus ? "Going deep" : "Recharging"
        case .paused: "Paused"
        }
    }
}
