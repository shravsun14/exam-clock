//
//  ContentView.swift
//  Exam Clock
//
//

import SwiftUI
import AppKit
import IOKit.pwr_mgt

// MARK: - Sleep Manager
class SleepManager {
    static var assertionID: IOPMAssertionID = 0
    static func preventSleep() {
        let reasonForActivity = "GCSE Timer Running" as CFString
        IOPMAssertionCreateWithName(kIOPMAssertionTypeNoDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reasonForActivity, &assertionID)
    }
    static func allowSleep() {
        if assertionID != 0 { IOPMAssertionRelease(assertionID); assertionID = 0 }
    }
}

// MARK: - Scalable Font Extension (Using standard SF Pro)
extension Font {
    static func scalable(base: CGFloat, scale: CGFloat, weight: Font.Weight) -> Font {
        .system(size: base * scale, weight: weight, design: .default)
    }
}

struct ContentView: View {
    @State private var currentTab = "Timer"

    // Live Clock State
    @State private var currentTime = Date()
    let clockTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // Timer States
    @State private var timerInputHours = 0
    @State private var timerInputMinutes = 0
    @State private var timerInputSeconds = 0
    @State private var totalSecondsRemaining = 0
    @State private var totalInitialSeconds = 0 // Required for the circular progress bar
    @State private var isTimerActive = false
    @State private var timerInstance: Timer? = nil
    @State private var estimatedEndTime: Date? = nil

    // Stopwatch States
    @State private var stopwatchElapsedTime: TimeInterval = 0
    @State private var isStopwatchRunning = false
    @State private var stopwatchTimer: Timer? = nil
    @State private var stopwatchStartTime: Date? = nil

    // Audio Player
    @State private var alarmTimer: Timer? = nil
    @State private var isPlayingSound = false

    // Tailwind Colors
    let blue500 = Color(red: 59/255, green: 130/255, blue: 246/255)
    let deepNavy = Color(red: 15/255, green: 23/255, blue: 42/255) // Slate 900
    let darkSlate = Color(red: 30/255, green: 41/255, blue: 59/255) // Slate 800

    var body: some View {
        GeometryReader { geo in
            // THE FIX: Clamp the scale factor to 1.4 max so it doesn't get gigantic in full screen!
            let widthScale = geo.size.width / 500.0
            let heightScale = geo.size.height / 450.0
            let rawScale = min(widthScale, heightScale)
            let scaleFactor = min(max(rawScale, 1.0), 1.4)

            ZStack {
                // 1. Seamless Background (No borders!)
                deepNavy.ignoresSafeArea()

                // Subtle central glow
                Circle()
                    .fill(blue500.opacity(0.05))
                    .frame(width: 400 * scaleFactor, height: 400 * scaleFactor)
                    .blur(radius: 100)

                VStack(spacing: 0) {
                    // TOP BAR
                    HStack {
                        Text(currentTime.formatted(.dateTime.hour().minute().second()))
                            .font(.scalable(base: 18, scale: scaleFactor, weight: .medium))
                            .monospacedDigit()
                            .foregroundColor(blue500)
                            .onReceive(clockTimer) { currentTime = $0 }
                        Spacer()
                    }
                    .padding(.horizontal, 24 * scaleFactor)
                    .padding(.vertical, 16 * scaleFactor)

                    // TAB SELECTION
                    HStack(spacing: 12 * scaleFactor) {
                        TabButton(title: "Timer", activeTab: $currentTab, activeColor: blue500, scaleFactor: scaleFactor)
                        TabButton(title: "Stopwatch", activeTab: $currentTab, activeColor: blue500, scaleFactor: scaleFactor)
                    }
                    .padding(.bottom, 30 * scaleFactor)

                    // MAIN CONTENT AREA (Centered gracefully)
                    Spacer()

                    if currentTab == "Timer" {
                        timerView(scaleFactor: scaleFactor)
                    } else {
                        stopwatchView(scaleFactor: scaleFactor)
                    }

                    Spacer()
                }
            }
        }
        .frame(minWidth: 400, idealWidth: 500, maxWidth: .infinity, minHeight: 450, idealHeight: 500, maxHeight: .infinity)
        // Hidden button to ensure the Cmd-Ctrl-F shortcut works flawlessly
        .background(
            Button(action: toggleFullScreen) { EmptyView() }
                .keyboardShortcut("f", modifiers: [.control, .command])
                .opacity(0)
        )
    }

    // MARK: - Scaled Timer View
    func timerView(scaleFactor: CGFloat) -> some View {
        VStack(spacing: 35 * scaleFactor) {
            if !isTimerActive && totalSecondsRemaining == 0 {
                // Input Mode
                HStack(spacing: 15 * scaleFactor) {
                    TimePickerColumn(value: $timerInputHours, max: 23, label: "hr", themeColor: blue500, scaleFactor: scaleFactor)
                    Text(":").font(.scalable(base: 40, scale: scaleFactor, weight: .light)).foregroundColor(.gray)
                    TimePickerColumn(value: $timerInputMinutes, max: 59, label: "min", themeColor: blue500, scaleFactor: scaleFactor)
                    Text(":").font(.scalable(base: 40, scale: scaleFactor, weight: .light)).foregroundColor(.gray)
                    TimePickerColumn(value: $timerInputSeconds, max: 59, label: "sec", themeColor: blue500, scaleFactor: scaleFactor)
                }
                .padding(.vertical, 40 * scaleFactor)
            } else {
                // Countdown Mode with Circular Progress
                ZStack {
                    // Background Track
                    Circle()
                        .stroke(lineWidth: 6 * scaleFactor)
                        .opacity(0.15)
                        .foregroundColor(.white)

                    // Animated Progress Ring
                    let progress = totalInitialSeconds > 0 ? CGFloat(totalSecondsRemaining) / CGFloat(totalInitialSeconds) : 0
                    Circle()
                        .trim(from: 0.0, to: progress)
                        .stroke(style: StrokeStyle(lineWidth: 6 * scaleFactor, lineCap: .round, lineJoin: .round))
                        .foregroundColor(blue500)
                        .rotationEffect(Angle(degrees: 270.0))
                        .animation(.linear(duration: 1.0), value: totalSecondsRemaining)

                    VStack(spacing: 8 * scaleFactor) {
                        Text(formatTimeString(totalSecondsRemaining))
                            .font(.scalable(base: 72, scale: scaleFactor, weight: .light))
                            .monospacedDigit()
                            .foregroundColor(.white)

                        if let endTime = estimatedEndTime {
                            HStack(spacing: 6) {
                                Image(systemName: "bell.fill")
                                    .font(.system(size: 12 * scaleFactor))
                                Text(endTime.formatted(date: .omitted, time: .shortened))
                                    .font(.scalable(base: 14, scale: scaleFactor, weight: .medium))
                            }
                            .foregroundColor(.gray)
                        }
                    }
                }
                .frame(width: 300 * scaleFactor, height: 300 * scaleFactor)
            }

            // Quick Add Buttons
            HStack(spacing: 16 * scaleFactor) {
                Button("+30 Sec") { addTime(30) }.buttonStyle(SecondaryButtonStyle(scaleFactor: scaleFactor))
                Button("+1 Min") { addTime(60) }.buttonStyle(SecondaryButtonStyle(scaleFactor: scaleFactor))
            }

            // Controls
            HStack(spacing: 20 * scaleFactor) {
                if isTimerActive {
                    Button("Pause") { pauseTimer() }.buttonStyle(PrimaryButtonStyle(color: darkSlate, textColor: .white, scaleFactor: scaleFactor))
                } else if totalSecondsRemaining > 0 {
                    Button("Resume") { startTimer(resuming: true) }.buttonStyle(PrimaryButtonStyle(color: blue500, textColor: .white, scaleFactor: scaleFactor))
                } else {
                    Button("Start") {
                        totalSecondsRemaining = (timerInputHours * 3600) + (timerInputMinutes * 60) + timerInputSeconds
                        totalInitialSeconds = totalSecondsRemaining // Set the max for the circle!
                        if totalSecondsRemaining > 0 { startTimer(resuming: false) }
                    }
                    .buttonStyle(PrimaryButtonStyle(color: blue500, textColor: .white, scaleFactor: scaleFactor))
                }
                Button("Reset") { resetTimer() }.buttonStyle(PrimaryButtonStyle(color: darkSlate, textColor: .white, scaleFactor: scaleFactor))
            }

            if isPlayingSound {
                Button("Stop Sound") { stopSound() }.buttonStyle(PrimaryButtonStyle(color: darkSlate, textColor: blue500, scaleFactor: scaleFactor))
            }
        }
    }

    // MARK: - Scaled Stopwatch View
    func stopwatchView(scaleFactor: CGFloat) -> some View {
        VStack(spacing: 40 * scaleFactor) {
            ZStack {
                // Static faint ring for the stopwatch to keep design consistent
                Circle()
                    .stroke(lineWidth: 6 * scaleFactor)
                    .opacity(0.1)
                    .foregroundColor(.white)
                    .frame(width: 300 * scaleFactor, height: 300 * scaleFactor)

                Text(formatStopwatchTime(stopwatchElapsedTime))
                    .font(.scalable(base: 64, scale: scaleFactor, weight: .light))
                    .monospacedDigit()
                    .foregroundColor(.white)
            }

            HStack(spacing: 20 * scaleFactor) {
                if isStopwatchRunning {
                    Button("Stop") { stopStopwatch() }.buttonStyle(PrimaryButtonStyle(color: darkSlate, textColor: .white, scaleFactor: scaleFactor))
                } else {
                    Button("Start") { startStopwatch() }.buttonStyle(PrimaryButtonStyle(color: blue500, textColor: .white, scaleFactor: scaleFactor))
                }
                Button("Reset") { resetStopwatch() }.buttonStyle(PrimaryButtonStyle(color: darkSlate, textColor: .white, scaleFactor: scaleFactor))
            }
        }
    }

    // Full Screen Toggle Action
    func toggleFullScreen() {
        if let window = NSApplication.shared.windows.first {
            window.toggleFullScreen(nil)
        }
    }

    // Timer Logic
    func startTimer(resuming: Bool) {
        isTimerActive = true; SleepManager.preventSleep(); calculateEstimatedEndTime()
        timerInstance = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if totalSecondsRemaining > 0 { totalSecondsRemaining -= 1 }
            else { triggerAlarmSound(); resetTimer() }
        }
    }
    func pauseTimer() { isTimerActive = false; SleepManager.allowSleep(); timerInstance?.invalidate(); estimatedEndTime = nil }
    func resetTimer() { isTimerActive = false; SleepManager.allowSleep(); timerInstance?.invalidate(); totalSecondsRemaining = 0; totalInitialSeconds = 0; estimatedEndTime = nil }
    func addTime(_ seconds: Int) {
        if isTimerActive || totalSecondsRemaining > 0 { totalSecondsRemaining += seconds
            totalInitialSeconds += seconds // Update the max so the circle doesn't break
            if isTimerActive { calculateEstimatedEndTime() }
        } else {
            if seconds == 30 { timerInputSeconds += 30; if timerInputSeconds >= 60 { timerInputMinutes += 1; timerInputSeconds -= 60 } }
            else if seconds == 60 { timerInputMinutes += 1 }
        }
    }
    func calculateEstimatedEndTime() { estimatedEndTime = Date().addingTimeInterval(TimeInterval(totalSecondsRemaining)) }
    func formatTimeString(_ totalSeconds: Int) -> String {
        let h = totalSeconds / 3600; let m = (totalSeconds % 3600) / 60; let s = totalSeconds % 60
        if h > 0 { return String(format: "%02d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }

    // Stopwatch Logic
    func startStopwatch() {
        isStopwatchRunning = true; SleepManager.preventSleep(); stopwatchStartTime = Date() - stopwatchElapsedTime
        stopwatchTimer = Timer.scheduledTimer(withTimeInterval: 0.01, repeats: true) { _ in
            if let start = stopwatchStartTime { stopwatchElapsedTime = Date().timeIntervalSince(start) }
        }
    }
    func stopStopwatch() { isStopwatchRunning = false; SleepManager.allowSleep(); stopwatchTimer?.invalidate() }
    func resetStopwatch() { stopStopwatch(); stopwatchElapsedTime = 0 }
    func formatStopwatchTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60; let seconds = Int(time) % 60; let milliseconds = Int((time.truncatingRemainder(dividingBy: 1)) * 100)
        if minutes > 59 {
            let hours = minutes / 60
            return String(format: "%02d:%02d:%02d.%02d", hours, minutes % 60, seconds, milliseconds)
        }
        return String(format: "%02d:%02d.%02d", minutes, seconds, milliseconds)
    }

    // Audio Logic
    func triggerAlarmSound() {
        stopSound()
        NSSound.beep()
        isPlayingSound = true
        alarmTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in NSSound.beep() }
    }
    func stopSound() {
        alarmTimer?.invalidate()
        alarmTimer = nil
        isPlayingSound = false
    }
}

// MARK: - UI Components
struct TimePickerColumn: View {
    @Binding var value: Int
    let max: Int
    let label: String
    let themeColor: Color
    let scaleFactor: CGFloat

    var body: some View {
        VStack(spacing: 8 * scaleFactor) {
            TextField("00", value: $value, formatter: NumberFormatter())
                .frame(width: 80 * scaleFactor)
                .multilineTextAlignment(.center)
                .font(.scalable(base: 56, scale: scaleFactor, weight: .light))
                .foregroundColor(.white)
                .textFieldStyle(.plain)
                .padding(.vertical, 12 * scaleFactor)
                .background(Color(red: 30/255, green: 41/255, blue: 59/255).opacity(0.5)) // Dark slate background
                .cornerRadius(16 * scaleFactor)
                .onSubmit { if value < 0 { value = 0 }; if value > max { value = max } }
                .onMoveCommand { direction in
                    switch direction {
                    case .up: if value < max { value += 1 } else { value = 0 }
                    case .down: if value > 0 { value -= 1 } else { value = max }
                    default: break
                    }
                }
            Text(label.uppercased())
                .font(.scalable(base: 12, scale: scaleFactor, weight: .bold))
                .foregroundColor(.gray)
                .tracking(2) // Letter spacing
        }
    }
}

struct TabButton: View {
    let title: String
    @Binding var activeTab: String
    let activeColor: Color
    let scaleFactor: CGFloat

    var body: some View {
        Button(action: { activeTab = title }) {
            HStack(spacing: 6) {
                Image(systemName: title == "Timer" ? "timer" : "stopwatch")
                    .font(.system(size: 14 * scaleFactor))
                Text(title)
                    .font(.scalable(base: 14, scale: scaleFactor, weight: .semibold))
            }
            .padding(.horizontal, 20 * scaleFactor)
            .padding(.vertical, 8 * scaleFactor)
            .background(activeTab == title ? activeColor.opacity(0.15) : Color.clear)
            .cornerRadius(20 * scaleFactor)
            .foregroundColor(activeTab == title ? activeColor : .gray)
        }
        .buttonStyle(.plain)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color
    var textColor: Color
    let scaleFactor: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.scalable(base: 16, scale: scaleFactor, weight: .medium))
            .frame(width: 120 * scaleFactor, height: 48 * scaleFactor)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1.0))
            .foregroundColor(textColor)
            .cornerRadius(24 * scaleFactor) // Pill shape
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    let scaleFactor: CGFloat
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.scalable(base: 14, scale: scaleFactor, weight: .medium))
            .padding(.horizontal, 20 * scaleFactor)
            .padding(.vertical, 10 * scaleFactor)
            .background(Color(red: 30/255, green: 41/255, blue: 59/255).opacity(0.8))
            .foregroundColor(.white)
            .cornerRadius(20 * scaleFactor) // Pill shape
    }
}
