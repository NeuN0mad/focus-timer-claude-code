import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center (and Lock Screen / Action button) control that opens Deep and starts focus.
struct StartFocusControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: WidgetKinds.startControl) {
            ControlWidgetButton(action: StartFocusIntent()) {
                Label("Start Focus", systemImage: "water.waves")
            }
        }
        .displayName("Start Focus")
        .description("Start a Deep focus session.")
    }
}
