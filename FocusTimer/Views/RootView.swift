import SwiftUI

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Environment(SessionEngine.self) private var engine
    @AppStorage(OnboardingKeys.hasOnboarded) private var hasOnboarded = false

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            Tab("Focus", systemImage: "circle.circle", value: AppRouter.Tab.focus) {
                TimerScreen()
            }
            Tab("Projects", systemImage: "square.stack.3d.up", value: AppRouter.Tab.projects) {
                ProjectsScreen()
            }
            Tab("Stats", systemImage: "chart.bar.xaxis", value: AppRouter.Tab.stats) {
                StatsScreen()
            }
            Tab("Settings", systemImage: "slider.horizontal.3", value: AppRouter.Tab.settings) {
                SettingsScreen()
            }
        }
        .tint(Brand.lagoon)
        .preferredColorScheme(engine.settings.appearance.colorScheme)
        .sensoryFeedback(.start, trigger: engine.startEvents) { _, _ in engine.settings.hapticsEnabled }
        .sensoryFeedback(.success, trigger: engine.finishEvents) { _, _ in engine.settings.hapticsEnabled }
        .fullScreenCover(isPresented: showOnboarding) {
            OnboardingView {
                hasOnboarded = true
                Task { _ = await NotificationScheduler.requestAuthorization() }
            }
                .preferredColorScheme(engine.settings.appearance.colorScheme)
        }
    }

    /// Onboarding shows once, and never during a `-demo` run.
    private var showOnboarding: Binding<Bool> {
        Binding(
            get: { !hasOnboarded && !LaunchOptions.isDemo },
            set: { if !$0 { hasOnboarded = true } }
        )
    }
}
