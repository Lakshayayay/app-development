import AppKit

/// What the menu-bar item shows. One image, because macOS places the popover
/// from the item's width: it has to be the same in every state.
enum MenuBarLabel {
    /// The content for the current state, and what VoiceOver reads.
    @MainActor static func label(store: AppStore, hidden: Bool) -> (content: MenuBarLabelContent, description: String) {
        let phase = store.timer.phase
        let idle = phase == .idle
        let content = content(
            phase: phase,
            // timer.mode is stale while idle, right after switching the picker.
            mode: idle ? store.settings.selectedMode : store.timer.mode,
            hidden: hidden,
            remaining: idle ? store.settings.pomodoroWorkDuration
                : phase == .suggestedBreak ? store.timer.snapshot.suggestedBreak ?? 0
                : store.timer.countdownRemaining(at: store.timer.now),
            elapsed: store.timer.focusDuration(at: store.timer.now)
        )
        let state = switch phase {
        case .idle: "Ready to focus"
        case .focus: "Focusing"
        case .pausedFocus: "Focus paused"
        case .suggestedBreak: "Break ready"
        case .breakTimer: "Break"
        case .pausedBreak: "Break paused"
        }
        return (content, [state, content.text].compactMap { $0 }.joined(separator: ", "))
    }

    /// A cup means break, a dimmed time means waiting or paused. Hiding the
    /// timer leaves only the icon.
    static func content(phase: TimerPhase, mode: FocusMode, hidden: Bool, remaining: TimeInterval, elapsed: TimeInterval) -> MenuBarLabelContent {
        let isBreak = phase == .breakTimer || phase == .pausedBreak || phase == .suggestedBreak
        if hidden {
            return MenuBarLabelContent(symbol: isBreak ? "cup.and.saucer" : phase == .idle ? "timer" : "eye.slash", text: nil)
        }
        let time: TimeInterval = switch phase {
        case .idle: mode == .flowmodoro ? 0 : remaining
        case .focus, .pausedFocus: mode == .flowmodoro ? elapsed : remaining
        case .breakTimer, .pausedBreak, .suggestedBreak: remaining
        }
        return MenuBarLabelContent(
            symbol: isBreak ? "cup.and.saucer" : "timer",
            text: formatDuration(time, style: .timer),
            dimmed: phase != .focus && phase != .breakTimer
        )
    }

    /// Icon slot plus a time slot wide enough for "00:00". A template image,
    /// so macOS colors it for light, dark and the highlight. Past an hour the
    /// time slot grows to fit.
    static func image(_ content: MenuBarLabelContent, description: String = "") -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
        let symbol = NSImage(systemSymbolName: content.symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: font.pointSize, weight: .regular))
        let text = content.text.map {
            NSAttributedString(string: $0, attributes: [.font: font, .foregroundColor: NSColor.black.withAlphaComponent(content.dimmed ? 0.45 : 1)])
        }
        let iconSlot: CGFloat = 20
        let gap: CGFloat = 4
        let slot = NSAttributedString(string: "00:00", attributes: [.font: font]).size().width
        let width = text.map { iconSlot + gap + max(slot, $0.size().width) } ?? iconSlot
        let image = NSImage(size: NSSize(width: ceil(width), height: 18), flipped: false) { bounds in
            if let symbol {
                let size = symbol.size
                let scale = min(1, iconSlot / size.width)
                symbol.draw(in: NSRect(x: (iconSlot - size.width * scale) / 2, y: (bounds.height - size.height * scale) / 2,
                                       width: size.width * scale, height: size.height * scale))
            }
            if let text {
                text.draw(at: NSPoint(x: iconSlot + gap, y: (bounds.height - text.size().height) / 2))
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = description
        return image
    }
}

struct MenuBarLabelContent: Equatable {
    let symbol: String
    let text: String?
    var dimmed = false
}
