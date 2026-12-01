import SwiftData
import SwiftUI

@main
struct DeepApp: App {
    @State private var engine: SessionEngine
    @State private var router = AppRouter()
    @State private var didStartDemo = false
    private let demoTaskID: UUID?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let isDemo = LaunchOptions.isDemo
        DataStore.setDemoActive(isDemo)
        if isDemo {
            DataStore.deleteDemoStore()
        }
        let container = DataStore.makeContainerOrFallback(demo: isDemo)
        DataStore.setShared(container)
        // Sample data is only ever created here, and only with -demo, in the separate demo store.
        demoTaskID = isDemo ? DemoData.seed(into: container.mainContext) : nil

        let engine = SessionEngine(container: container)
        TimerCommandCenter.handler = { command in
            engine.handle(command)
        }
        TimerCommandCenter.waitForSideEffects = {
            await engine.waitForSideEffects()
        }
        _engine = State(initialValue: engine)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(engine)
                .environment(router)
                .modelContainer(engine.container)
                .task {
                    // Runs once the scene is on screen, because a Live Activity can only start in the foreground.
                    guard LaunchOptions.isDemo, !didStartDemo else { return }
                    didStartDemo = true
                    engine.startDemoSession(taskID: demoTaskID)
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                engine.sceneBecameActive()
            }
        }
    }
}

/// The tab the app shows. Other screens use it to jump to the timer.
@MainActor
@Observable
final class AppRouter {
    enum Tab: String, Hashable {
        case focus
        case projects
        case stats
        case settings
    }

    var tab: Tab = LaunchOptions.initialTab ?? .focus
}

/// Launch arguments. They only affect anything together with `-demo`, so a normal launch ignores them.
enum LaunchOptions {
    private static let arguments = ProcessInfo.processInfo.arguments

    static var isDemo: Bool { arguments.contains("-demo") }

    /// `-tab stats` opens a tab directly. Used to take demo screenshots.
    static var initialTab: AppRouter.Tab? {
        guard isDemo, let index = arguments.firstIndex(of: "-tab"), arguments.indices.contains(index + 1) else { return nil }
        return AppRouter.Tab(rawValue: arguments[index + 1])
    }
}
