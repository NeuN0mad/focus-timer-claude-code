import Foundation

/// The user's session preferences, stored in the App Group so widgets and intents can read them.
struct FocusSettings: Codable, Equatable, Sendable {
    enum GoalKind: String, Codable, CaseIterable, Sendable {
        case sessions
        case minutes
    }

    enum Appearance: String, Codable, CaseIterable, Sendable {
        case dark
        case light
        case system
    }

    var focusMinutes = 25
    var shortBreakMinutes = 5
    var longBreakMinutes = 15
    var longBreakEvery = 4
    var autoStartNext = false
    var goalKind: GoalKind = .sessions
    var goalSessions = 6
    var goalMinutes = 150
    var soundEnabled = true
    var hapticsEnabled = true
    var appearance: Appearance = .dark

    static let focusRange = 1...180
    static let shortBreakRange = 1...30
    static let longBreakRange = 5...60
    static let longBreakEveryRange = 2...8
    static let goalSessionsRange = 1...20
    static let goalMinutesRange = 15...600

    init() {}

    func duration(for kind: TimerState.Kind) -> TimeInterval {
        switch kind {
        case .focus: TimeInterval(focusMinutes * 60)
        case .shortBreak: TimeInterval(shortBreakMinutes * 60)
        case .longBreak: TimeInterval(longBreakMinutes * 60)
        }
    }

    var goalTarget: Int {
        goalKind == .sessions ? goalSessions : goalMinutes
    }

    // Each key is decoded on its own, so adding a setting in a later version
    // keeps the user's other choices instead of resetting everything.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = FocusSettings.defaultValues
        focusMinutes = try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? d.focusMinutes
        shortBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? d.shortBreakMinutes
        longBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? d.longBreakMinutes
        longBreakEvery = try c.decodeIfPresent(Int.self, forKey: .longBreakEvery) ?? d.longBreakEvery
        autoStartNext = try c.decodeIfPresent(Bool.self, forKey: .autoStartNext) ?? d.autoStartNext
        goalKind = try c.decodeIfPresent(GoalKind.self, forKey: .goalKind) ?? d.goalKind
        goalSessions = try c.decodeIfPresent(Int.self, forKey: .goalSessions) ?? d.goalSessions
        goalMinutes = try c.decodeIfPresent(Int.self, forKey: .goalMinutes) ?? d.goalMinutes
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? d.soundEnabled
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? d.hapticsEnabled
        appearance = try c.decodeIfPresent(Appearance.self, forKey: .appearance) ?? d.appearance
    }

    private static let defaultValues = FocusSettings()
    private static let storageKey = "focusSettings"

    static func load(from defaults: UserDefaults = AppGroup.defaults) -> FocusSettings {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(FocusSettings.self, from: data) else {
            return FocusSettings()
        }
        return decoded
    }

    func save(to defaults: UserDefaults = AppGroup.defaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
