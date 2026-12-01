# Deep: a focus timer built by Claude Code

A real iPhone app with projects, stats, a Live Activity in the Dynamic Island, a Lock Screen timer, Home Screen and Lock Screen widgets, and Siri shortcuts. I didn't write any of the code. It took two prompts in Claude Code. The first one, pasted into an empty folder, had a working focus timer running on the iPhone simulator 11 minutes later. The second turned that into **Deep**, an app worth publishing.

<p>
  <img src="screenshots/01-timer.png" width="180" alt="Timer screen with a session on a task">
  <img src="screenshots/02-stats.png" width="180" alt="Stats with a bar chart and streak">
  <img src="screenshots/03-projects.png" width="180" alt="Projects with time per project">
  <img src="screenshots/05-live-activity-lock-screen.png" width="180" alt="Live Activity on the Lock Screen">
  <img src="screenshots/07-home-screen-widgets.png" width="180" alt="Home Screen widgets and Dynamic Island">
</p>

## What's inside
- Timer with a custom focus length, short and long breaks, a long break every N sessions, and auto-start. Pause, resume, skip a break or end early. Ending early still saves the real focused time.
- Projects with their own color, tasks in each project, and time tracked per task and per project
- Daily goal (sessions or minutes) with a ring on the main screen
- Stats for today, the last 7 days and the last 30 days, with a bar chart, a project breakdown, the current and best streak, and a history list you can swipe to delete
- Live Activity in the Dynamic Island and on the Lock Screen, with the task, the project color and a pause/resume button that works without unlocking
- Home Screen widgets (small and medium), Lock Screen widgets, and a Control Center button to start a session
- Siri and Shortcuts: "Start focusing in Deep" and "Show today's focus in Deep"
- A notification when a session or break ends, a sound you can mute, haptics, onboarding, Dynamic Type, VoiceOver labels, and dark and light mode
- Everything stays on the iPhone with SwiftData. No account, no network, no third-party code.
- 27 unit tests for the timer logic, stats and streaks, plus fixes from Claude's own senior code review: the timer survives the app being killed, and sessions across midnight and time zone changes are counted correctly

## How it was built
Both prompts are in [PROMPT.md](PROMPT.md).

1. **Prompt 1** built the first version: one timer screen, a Live Activity and a widget.
   <br><img src="demo.gif" width="220" alt="The first version running in the Dynamic Island">
2. **Prompt 2** upgraded it into Deep: product features, stats and goals, design, system integration, a senior review with tests, and a demo run that took the screenshots above.

## Try it yourself
You need a Mac and Claude Code. Claude builds the app and runs it on an iPhone simulator for you. If Apple's free developer tools are missing, it tells you what to download.

1. Make an empty folder and add the [CLAUDE.md](CLAUDE.md) from this repo.
2. Open Claude Code in that folder and paste prompt 1 from [PROMPT.md](PROMPT.md). When it's done, paste prompt 2.
3. Watch. Then swap "focus timer" for your own idea.

## Run this repo
Open `FocusTimer.xcodeproj` and run the `Deep` scheme on an iPhone simulator with iOS 18 or later. Or ask Claude Code: "Run this app on an iPhone simulator".

- Add the `-demo` launch argument to load clearly marked sample data (3 projects and about two weeks of sessions). It lives in a separate store, so your own data is never touched.
- Run the tests with Product › Test, or `xcodebuild test -scheme Deep -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` (use any iPhone simulator you have).
- On a real iPhone, pick your own team under Signing & Capabilities and change the bundle IDs (`com.nomad.focustimer…`) and the App Group (`group.com.nomad.focustimer`, in `Config/*.entitlements` and `Shared/AppGroup.swift`) to ones your account owns.

Made by [@NeuN0mad](https://x.com/NeuN0mad).
