# Exam Clock

A native macOS clock, countdown timer, and stopwatch built with SwiftUI. The timer includes pause/resume, quick-add controls, a circular progress display, an estimated finish time, and a repeating macOS alert sound. While a countdown is active, the app asks macOS to keep the display awake.

## Requirements

- macOS 12.7 or newer
- Xcode with the macOS SDK

## Build and run

Open `Exam Clock.xcodeproj` in Xcode, select the `Exam Clock` scheme, and run the macOS app target. The project uses automatic signing; the generic bundle identifier may be replaced with one from your Apple Developer account when distributing the app.

To build without code signing from Terminal:

```bash
xcodebuild -project "Exam Clock.xcodeproj" -scheme "Exam Clock" -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
```

## Project layout

- `Exam Clock/ContentView.swift` contains the clock, timer, stopwatch, and alert behavior.
- `Exam Clock/Exam_ClockApp.swift` is the SwiftUI app entry point.
- `Exam Clock/Assets.xcassets/` contains the app icon and accent color.
- `Exam ClockTests/` and `Exam ClockUITests/` contain the Xcode test targets.

## Credits

Coded by Shravan Sundar.
