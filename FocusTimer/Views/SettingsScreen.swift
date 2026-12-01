import SwiftUI
import UserNotifications

struct SettingsScreen: View {
    @Environment(SessionEngine.self) private var engine
    @AppStorage(OnboardingKeys.hasOnboarded) private var hasOnboarded = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        @Bindable var engine = engine
        NavigationStack {
            Form {
                Section {
                    MinuteStepper(title: "Focus", value: $engine.settings.focusMinutes, range: FocusSettings.focusRange)
                    MinuteStepper(title: "Short break", value: $engine.settings.shortBreakMinutes, range: FocusSettings.shortBreakRange)
                    MinuteStepper(title: "Long break", value: $engine.settings.longBreakMinutes, range: FocusSettings.longBreakRange)
                    Stepper(value: $engine.settings.longBreakEvery, in: FocusSettings.longBreakEveryRange) {
                        LabeledContent("Long break every", value: "\(engine.settings.longBreakEvery) sessions")
                    }
                    .accessibilityValue("\(engine.settings.longBreakEvery) sessions")
                    Toggle("Auto-start next session", isOn: $engine.settings.autoStartNext)
                } header: {
                    Text("Sessions")
                } footer: {
                    Text("Changes apply to the next session. A session in progress keeps its length.")
                }
                .listRowBackground(Brand.card)

                Section {
                    Picker("Goal type", selection: $engine.settings.goalKind) {
                        Text("Sessions").tag(FocusSettings.GoalKind.sessions)
                        Text("Minutes").tag(FocusSettings.GoalKind.minutes)
                    }
                    .pickerStyle(.segmented)
                    if engine.settings.goalKind == .sessions {
                        Stepper(value: $engine.settings.goalSessions, in: FocusSettings.goalSessionsRange) {
                            LabeledContent("Sessions a day", value: "\(engine.settings.goalSessions)")
                        }
                        .accessibilityValue("\(engine.settings.goalSessions) sessions")
                    } else {
                        Stepper(value: $engine.settings.goalMinutes, in: FocusSettings.goalMinutesRange, step: 15) {
                            LabeledContent("Minutes a day", value: TimeFormat.duration(TimeInterval(engine.settings.goalMinutes * 60)))
                        }
                        .accessibilityValue("\(engine.settings.goalMinutes) minutes")
                    }
                } header: {
                    Text("Daily goal")
                } footer: {
                    Text("Only sessions that run to the end count toward a sessions goal. Every focused minute counts toward a minutes goal.")
                }
                .listRowBackground(Brand.card)

                Section {
                    Toggle("Sound when a session ends", isOn: $engine.settings.soundEnabled)
                    Toggle("Haptics", isOn: $engine.settings.hapticsEnabled)
                    notificationRow
                } header: {
                    Text("Feedback")
                } footer: {
                    Text("Notifications tell you when a session or break ends while Deep is in the background.")
                }
                .listRowBackground(Brand.card)

                Section("Appearance") {
                    Picker("Appearance", selection: $engine.settings.appearance) {
                        Text("Dark").tag(FocusSettings.Appearance.dark)
                        Text("Light").tag(FocusSettings.Appearance.light)
                        Text("System").tag(FocusSettings.Appearance.system)
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Brand.card)

                Section {
                    Button("Show introduction again") { hasOnboarded = false }
                    LabeledContent("Version", value: Bundle.main.versionString)
                } header: {
                    Text("About")
                } footer: {
                    Text("Deep keeps everything on this iPhone. No account, no tracking, no network.")
                }
                .listRowBackground(Brand.card)
            }
            .scrollContentBackground(.hidden)
            .background(Brand.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .task(id: scenePhase) {
                notificationStatus = await NotificationScheduler.authorizationStatus()
            }
        }
    }

    @ViewBuilder
    private var notificationRow: some View {
        switch notificationStatus {
        case .notDetermined:
            Button("Turn on notifications") {
                Task {
                    _ = await NotificationScheduler.requestAuthorization()
                    notificationStatus = await NotificationScheduler.authorizationStatus()
                }
            }
        case .denied:
            Button("Notifications are off. Open Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    openURL(url)
                }
            }
        default:
            LabeledContent("Notifications", value: "On")
        }
    }
}

enum OnboardingKeys {
    static let hasOnboarded = "hasOnboarded"
}

extension Bundle {
    var versionString: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }
}

extension FocusSettings.Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

/// A stepper that moves by 1 below 5 minutes and by 5 above, so long lengths are quick to reach.
struct MinuteStepper: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        Stepper {
            LabeledContent(title, value: "\(value) min")
                .monospacedDigit()
        } onIncrement: {
            let next = value < 5 ? value + 1 : value + 5 - value % 5
            value = min(range.upperBound, next)
        } onDecrement: {
            let next = value <= 5 ? value - 1 : (value % 5 == 0 ? value - 5 : value - value % 5)
            value = max(range.lowerBound, next)
        }
        .accessibilityValue("\(value) minutes")
    }
}
