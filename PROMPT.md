# The prompts

Deep was built with two prompts in Claude Code.

## Prompt 1: the first version

Paste this into Claude Code in an empty folder that has only CLAUDE.md.

```
Build a complete focus timer app in this project. Work in 5 phases, in order. Build after every phase and fix every error before you start the next one. At the start of each phase, print "PHASE N: <name>". Don't ask me questions, make sensible choices and tell me what you chose.

PHASE 1: Timer
One screen: a big circular progress ring, the remaining time in the middle, Start/Pause and Reset buttons, and three presets: 25, 45 and 60 minutes. The timer must keep correct time when the app goes to the background.

PHASE 2: Live Activity
When the timer starts, show the remaining time in the Dynamic Island (compact and expanded) and on the Lock Screen. Pause and Reset must update it, and it must end when the timer ends. Add whatever targets, capabilities and Info.plist keys are needed and list them.

PHASE 3: Widget
Add a Home Screen widget (small and medium) that shows today's total focus minutes and the number of finished sessions. Store the data in the App Group so the widget can read it.

PHASE 4: Senior review
Review the whole project like a senior iOS engineer. List bugs and edge cases (timer across midnight, app killed during a session) and fix the top 3.

PHASE 5: Demo run
Add a -demo launch argument that starts a 25-minute session right away. Find the newest iPhone Pro simulator with a Dynamic Island, boot it and open the Simulator app. Build with xcodebuild, install with xcrun simctl install and launch with xcrun simctl launch -demo. Show me every command you ran.

When you finish, give me a short summary: what you built, every file and target you added, and what you would still fix before shipping.
```

## Prompt 2: the upgrade to Deep

Paste this into the same session after prompt 1 is done.

```
Upgrade this focus timer into a polished app worth publishing. Match the core feature set of top paid focus apps, but with our own name, icon, copy and visual identity. Do not copy any other app's name, wording, icons or screen layouts.

Work in 6 phases. Finish each phase, build it, fix all errors, then move on. Don't ask me questions, make sensible decisions yourself.

PHASE 1: Product
- Name the app "Deep" (or a better short name). Create an original app icon in code (SF Symbols + gradient), all sizes.
- Sessions: custom focus length, short break, long break, long break every N sessions, auto-start next session toggle.
- Tasks & projects: create projects with a color, add tasks to a project, start a session on a task. Time is tracked per task and project.
- Pause, resume, skip break, end early. Ending early still logs the real time.

PHASE 2: Stats & goals
- Daily goal (sessions or minutes) with a progress ring on the main screen.
- Stats screen: today, this week, this month. Bar chart by day (Swift Charts), breakdown by project, current streak and best streak.
- History list of past sessions, swipe to delete.

PHASE 3: Design
- Dark-first, clean, premium feel. One accent color per project. Big readable timer with a smooth progress ring.
- Haptics on start/finish, subtle animations, sound on finish (with a mute toggle).
- Onboarding: 3 short screens on first launch.
- Settings screen. Support Dynamic Type, VoiceOver labels, light mode.

PHASE 4: System integration
- Live Activity + Dynamic Island: show task name, project color, countdown, pause/resume buttons that work from the Lock Screen.
- Home Screen widgets: small (today's progress ring), medium (today + streak). Lock Screen widget.
- Control Center control to start a session.
- App Intents: "Start focus session" and "Show today's focus" in Shortcuts and Siri.
- Notification when a session or break ends.
- Persist everything locally with SwiftData. No accounts, no network, no paid developer features.

PHASE 5: Senior review
- Review the whole codebase like a strict senior iOS engineer: architecture, Swift 6 concurrency, timer accuracy when the app is in background or killed, memory, edge cases (midnight, timezone change, app relaunch mid-session).
- Fix every critical and major issue. Add unit tests for timer logic, stats and streaks. Run the tests.

PHASE 6: Demo
- Add a -demo launch argument that loads clearly marked sample data (3 projects, ~2 weeks of sessions) so the stats screens look alive. Never load it without the flag.
- Run on the newest iPhone Pro simulator with -demo, start a 25-minute session on a task, then go to the Home Screen so the Dynamic Island is visible.
- Save screenshots of: main timer, stats, projects, Live Activity on Lock Screen, widgets. Put them in /screenshots.

At the end: list every feature, test results, and what you'd add next.
```
