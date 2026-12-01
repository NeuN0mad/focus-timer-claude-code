import SwiftUI
import WidgetKit

@main
struct DeepWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        LockScreenWidget()
        FocusLiveActivity()
        StartFocusControl()
    }
}
