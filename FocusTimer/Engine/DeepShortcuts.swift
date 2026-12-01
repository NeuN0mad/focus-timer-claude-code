import AppIntents

/// Siri phrases and Shortcuts app tiles. These work as soon as the app is installed, with no setup.
struct DeepShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartFocusIntent(),
            phrases: [
                "Start focusing in \(.applicationName)",
                "Start a \(.applicationName) session",
                "Go deep with \(.applicationName)",
            ],
            shortTitle: "Start Focus",
            systemImageName: "play.circle.fill"
        )
        AppShortcut(
            intent: ShowTodayFocusIntent(),
            phrases: [
                "Show today's focus in \(.applicationName)",
                "How much did I focus today in \(.applicationName)",
            ],
            shortTitle: "Today's Focus",
            systemImageName: "chart.bar.fill"
        )
    }

    static var shortcutTileColor: ShortcutTileColor { .teal }
}
