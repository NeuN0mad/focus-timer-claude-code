import Foundation

/// Identifiers shared by the app, the widget extension and the tests.
enum AppGroup {
    static let identifier = "group.com.nomad.focustimer"

    /// Shared defaults. Falls back to standard defaults if the App Group is missing,
    /// so a misconfigured build degrades instead of crashing.
    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}

enum WidgetKinds {
    static let today = "DeepTodayWidget"
    static let lockScreen = "DeepLockScreenWidget"
    static let startControl = "com.nomad.focustimer.StartFocusControl"
}
