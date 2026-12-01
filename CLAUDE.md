# FocusTimer

iOS 18+, SwiftUI, Swift 6. No third-party dependencies.

## Rules
- One feature per change. Build after every change and fix all errors before you move on.
- Keep shared models (ActivityAttributes, timer state) in a file that belongs to both the app and the widget extension targets.
- Use an App Group (group.com.nomad.focustimer) for data the widget reads.
- No force unwraps. No print statements left in code.
- When you add a capability or Info.plist key, tell me exactly what you changed.
- To run the app, use xcodebuild and xcrun simctl on an iPhone Pro simulator with a Dynamic Island. Show me every command you run.