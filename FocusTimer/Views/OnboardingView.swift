import SwiftUI

/// Three short screens on first launch.
struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var page = 0

    private struct Page {
        let symbol: String
        let title: String
        let body: String
        let color: Color
    }

    private let pages = [
        Page(
            symbol: "water.waves",
            title: "Go deep",
            body: "Work in calm, timed blocks. Breaks come on their own, so you can rest without thinking about it.",
            color: Brand.lagoon
        ),
        Page(
            symbol: "square.stack.3d.up.fill",
            title: "See where time goes",
            body: "Put tasks into colored projects. Every focused minute is tracked per task and per project.",
            color: Brand.iris
        ),
        Page(
            symbol: "chart.bar.fill",
            title: "Build a steady habit",
            body: "Set a daily goal, keep your streak going and see your week at a glance. Everything stays on this iPhone.",
            color: Color(hex: Brand.breakHex)
        ),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip", action: onFinish)
                    .foregroundStyle(.secondary)
                    .opacity(page < pages.count - 1 ? 1 : 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    pageView(pages[index])
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .interactive))

            Button {
                if page < pages.count - 1 {
                    withAnimation(.spring(duration: 0.4)) { page += 1 }
                } else {
                    onFinish()
                }
            } label: {
                Text(page < pages.count - 1 ? "Continue" : "Start focusing")
                    .font(.headline)
                    .foregroundStyle(Color(hex: "0A0E1F"))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Brand.gradient, in: .capsule)
            }
            .buttonStyle(PressableStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Brand.background.ignoresSafeArea())
    }

    private func pageView(_ page: Page) -> some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle()
                    .fill(page.color.opacity(0.12))
                    .frame(width: 200, height: 200)
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(page.color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 160, height: 160)
                Image(systemName: page.symbol)
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(page.color)
                    .symbolEffect(.breathe)
            }
            .accessibilityHidden(true)
            VStack(spacing: 12) {
                Text(page.title)
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(page.body)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 32)
            Spacer()
            Spacer()
        }
    }
}
