import SwiftUI

struct TimerView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.flowTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Namespace private var glassNamespace

    var body: some View {
        VStack(spacing: 12) {
            TimerRing(accent: phaseAccent)
            if showsConfig {
                PomodoroConfigCard()
                    .transition(.expandCollapse)
            }
            controls
        }
        .animation(reduceMotion ? nil : .expandCollapse, value: showsConfig)
    }

    private var showsConfig: Bool {
        store.timer.phase == .idle && store.settings.selectedMode == .pomodoro
    }

    private var phaseAccent: Color {
        switch store.timer.phase {
        case .suggestedBreak, .breakTimer, .pausedBreak:
            return theme.rest
        case .idle:
            return store.settings.selectedMode == .pomodoro ? theme.pomodoro : theme.flow
        case .focus, .pausedFocus:
            return store.timer.mode == .pomodoro ? theme.pomodoro : theme.flow
        }
    }

    /// The only part of the timer UI that reads the 1 Hz clock. With it split
    /// out, a tick re-renders just this view; TimerView.body and its
    /// glass controls no longer depend on `timer.now`.
    private struct TimerRing: View {
        @Environment(AppStore.self) private var store
        @Environment(\.flowTheme) private var theme
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @AppStorage("hideMenuBarTimer") private var hideTimer = false
        let accent: Color
        /// Center line of the 12pt stroke, shared by the track and the arc
        /// (Figma TimerRing: 184pt outer edge).
        private static let ring: CGFloat = 172

        var body: some View {
            // Driven by TimerEngine.now — its shared 1 Hz clock, ticking only
            // while a timer is actually running — instead of a TimelineView
            // rebuilding this subtree on its own schedule (previously ticked
            // even while idle/paused). The ring still animates the gap between
            // ticks itself, so 1 Hz reads as continuous.
            let now = store.timer.now
            let progress = progress(at: now)
            return Button {
                hideTimer.toggle()
            } label: {
                ZStack {
                    if showsGlow {
                        Circle()
                            .fill(accent.opacity(0.09))
                            .frame(width: 212, height: 212)
                            .accessibilityHidden(true)
                    }

                    Circle()
                        .stroke(theme.track, lineWidth: 12)
                        .frame(width: Self.ring, height: Self.ring)

                    Image("TimerDialTicks")
                        .accessibilityHidden(true)

                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .frame(width: Self.ring, height: Self.ring)
                        .rotationEffect(.degrees(-90))
                        .opacity(isPaused ? 0.5 : 1)
                        // Innermost wins: a phase change springs to its new
                        // position and color, a plain tick stays linear.
                        .transaction(value: store.timer.phase) { $0.animation = reduceMotion ? nil : .phase }
                        .animation(reduceMotion ? nil : .linear(duration: 1), value: progress)
                        // Each Flowmodoro hour is a new view, so the ring restarts
                        // from empty instead of animating backwards around the
                        // whole lap.
                        .id(lap(at: now))

                    VStack(spacing: 4) {
                        Text(displayValue(at: now))
                            .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                            .tracking(-0.9)
                            .foregroundStyle(theme.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .frame(maxWidth: 150, minHeight: 48)
                            .contentTransition(.numericText())
                            // Keyed on phase, not on the ticking value itself, so
                            // this only rolls on a real discontinuity (start,
                            // stop, skip) — a normal per-second tick hard-swaps,
                            // the way a real clock does.
                            .animation(reduceMotion ? nil : .phase, value: store.timer.phase)

                        Text(subtitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(store.timer.phase == .idle && progress == 0 ? theme.secondary : accent)
                            .frame(minHeight: 18)
                    }
                    .overlay(alignment: .bottom) {
                        Image(systemName: "cup.and.heat.waves")
                            .font(.caption)
                            .foregroundStyle(theme.secondary)
                            .offset(y: 17)
                            .opacity(hideTimer ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: 220, height: 220)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(hideTimer ? "Show timer in menu bar" : "Hide timer from menu bar")
            .accessibilityLabel(hideTimer ? "Show timer in menu bar" : "Hide timer from menu bar")
            .accessibilityValue(Text("\(displayValue(at: now)), \(Text(subtitle))"))
        }

        private var showsGlow: Bool {
            switch store.timer.phase {
            case .focus, .pausedFocus, .breakTimer, .pausedBreak: true
            case .idle: store.settings.selectedMode == .pomodoro && store.settings.selectedTaskID != nil
            case .suggestedBreak: false
            }
        }

        private func lap(at date: Date) -> Int {
            guard store.timer.mode == .flowmodoro else { return 0 }
            return Int(store.timer.focusDuration(at: date) / 3600)
        }

        private var isPaused: Bool {
            store.timer.phase == .pausedFocus || store.timer.phase == .pausedBreak
        }

        private func progress(at date: Date) -> Double {
            switch store.timer.phase {
            case .idle:
                return store.settings.selectedMode == .pomodoro && store.settings.selectedTaskID != nil ? 1 : 0
            case .suggestedBreak:
                if store.timer.mode == .flowmodoro {
                    return 1 / max(1, store.settings.flowBreakRatio)
                }
                let work = store.timer.snapshot.plannedDuration ?? store.settings.pomodoroWorkDuration
                let rest = store.timer.snapshot.suggestedBreak ?? 0
                return work > 0 ? min(1, rest / work) : 0
            case .focus, .pausedFocus:
                if store.timer.mode == .flowmodoro {
                    // No fixed end to show a fraction of, so the ring reads like
                    // a minute hand instead: one full lap per hour of focus.
                    let elapsed = store.timer.focusDuration(at: date)
                    return elapsed.truncatingRemainder(dividingBy: 3600) / 3600
                } else {
                    let remaining = store.timer.countdownRemaining(at: date)
                    let total = store.timer.snapshot.plannedDuration ?? 25 * 60
                    return total > 0 ? remaining / total : 0
                }
            case .breakTimer, .pausedBreak:
                let remaining = store.timer.countdownRemaining(at: date)
                let total = store.timer.snapshot.plannedDuration ?? remaining
                return total > 0 ? remaining / total : 0
            }
        }

        private func displayValue(at date: Date) -> String {
            switch store.timer.phase {
            case .focus, .pausedFocus:
                let duration = store.timer.mode == .flowmodoro
                    ? store.timer.focusDuration(at: date)
                    : store.timer.countdownRemaining(at: date)
                return formatDuration(duration, style: .timer)
            case .breakTimer, .pausedBreak:
                return formatDuration(store.timer.countdownRemaining(at: date), style: .timer)
            case .suggestedBreak:
                return formatDuration(store.timer.snapshot.suggestedBreak ?? 0, style: .timer)
            case .idle:
                // settings.selectedMode, not timer.mode: the snapshot's mode only
                // refreshes on reset(), so it's stale right after switching the picker.
                let upcoming = store.settings.selectedMode == .flowmodoro ? 0 : store.settings.pomodoroWorkDuration
                return formatDuration(upcoming, style: .timer)
            }
        }

        private var subtitle: LocalizedStringKey {
            switch store.timer.phase {
            case .focus, .pausedFocus:
                if store.timer.mode == .pomodoro, let rounds = store.timer.snapshot.pomodoroPlan?.rounds, rounds > 0 {
                    return "Round \((store.timer.snapshot.roundsCompleted ?? 0) + 1) of \(rounds)"
                }
                return store.timer.mode == .flowmodoro ? "Flow · Deep Work" : "Focusing"
            case .breakTimer, .pausedBreak: return store.timer.snapshot.breakKind == .long ? "Long break" : "Break · Breathe"
            case .suggestedBreak: return "Suggested break"
            case .idle:
                if store.settings.selectedTaskID == nil { return "Select a task" }
                let rounds = store.settings.pomodoroRounds
                if store.settings.selectedMode == .pomodoro && rounds > 0 { return "Round 1 of \(rounds)" }
                return "Ready to focus"
            }
        }
    }

    private struct ControlButton: Identifiable {
        let id: String
        let asset: String
        let label: LocalizedStringKey
        var isProminent = false
        var isDisabled = false
        let action: () -> Void
    }

    private var controls: some View {
        GlassEffectContainer(spacing: 20) {
            HStack(spacing: 20) {
                ForEach(activeButtons) { button in
                    let fill = button.isProminent ? phaseAccent : theme.tile
                    Button(action: button.action) {
                        Image(button.asset)
                            .renderingMode(.template)
                            .foregroundStyle(button.isProminent ? theme.onAccent : theme.primary)
                            .frame(width: 52, height: 52)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .background(reduceTransparency ? fill : .clear, in: .circle)
                    .glassEffect(
                        reduceTransparency ? .identity : .regular.tint(button.isProminent ? phaseAccent : nil).interactive(),
                        in: .circle
                    )
                    .glassEffectID(button.id, in: glassNamespace)
                    .disabled(button.isDisabled)
                    .help(Text(button.label))
                    .accessibilityLabel(Text(button.label))
                }
            }
        }
        .animation(reduceMotion ? nil : .snap, value: store.timer.phase)
    }

    /// One stable identity per role (primary/stop/skip/dismiss) across every
    /// phase, so GlassEffectContainer morphs a button into its next state
    /// instead of cross-fading a removed view and a new one.
    private var activeButtons: [ControlButton] {
        switch store.timer.phase {
        case .idle:
            let hasTask = store.settings.selectedTaskID != nil
            return [ControlButton(id: "primary", asset: "TimerIconPlay", label: "Start focus", isProminent: hasTask, isDisabled: !hasTask) {
                store.timer.startFocus(taskID: store.settings.selectedTaskID, mode: store.settings.selectedMode)
            }]
        case .focus:
            var buttons: [ControlButton] = []
            if store.settings.showPauseButton {
                buttons.append(ControlButton(id: "primary", asset: "TimerIconPause", label: "Pause focus") { store.timer.pause() })
            }
            buttons.append(ControlButton(id: "stop", asset: "TimerIconStop", label: "Stop focus", isProminent: true) { store.timer.stop() })
            if store.timer.mode == .pomodoro {
                buttons.append(ControlButton(id: "skip", asset: "TimerIconSkip", label: "Skip focus") { store.timer.skip() })
            }
            return buttons
        case .pausedFocus:
            return [
                ControlButton(id: "primary", asset: "TimerIconPlay", label: "Resume focus", isProminent: true) { store.timer.resume() },
                ControlButton(id: "stop", asset: "TimerIconStop", label: "Stop focus") { store.timer.stop() },
            ]
        case .breakTimer:
            return [
                ControlButton(id: "primary", asset: "TimerIconPause", label: "Pause break") { store.timer.pause() },
                ControlButton(id: "skip", asset: "TimerIconSkip", label: "Skip break", isProminent: true) { store.timer.skip() },
            ]
        case .pausedBreak:
            return [
                ControlButton(id: "primary", asset: "TimerIconPlay", label: "Resume break", isProminent: true) { store.timer.resume() },
                ControlButton(id: "skip", asset: "TimerIconSkip", label: "Skip break") { store.timer.skip() },
            ]
        case .suggestedBreak:
            return [
                ControlButton(id: "primary", asset: "TimerIconCup", label: "Start break", isProminent: true) { store.timer.startSuggestedBreak() },
                ControlButton(id: "skip", asset: "TimerIconClose", label: "Dismiss suggested break") { store.timer.reset() },
            ]
        }
    }
}
