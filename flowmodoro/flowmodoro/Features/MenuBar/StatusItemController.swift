import AppKit
import SwiftUI

/// The menu-bar item and its popover. Our own `NSStatusItem` and panel instead
/// of `MenuBarExtra`, which decides where its window opens and lines up the
/// other edge when the window doesn't fit (see docs/ARCHITECTURE.md). Left
/// click opens the popover, centred under the item; right click shows a small
/// native menu.
@MainActor
final class StatusItemController: NSObject, NSWindowDelegate {
    private let store: AppStore
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var panel: PopoverPanel?
    private var presentation = PopoverPresentation()
    /// True from the click that opens the popover to the one that closes it.
    /// The panel itself stays on screen a little longer, while it animates out.
    private var isShown = false
    /// When a click elsewhere, or a loss of focus, last closed the popover.
    private var dismissedAt: TimeInterval = -1
    private var outsideClickMonitor: Any?
    private var drawn: (content: MenuBarLabelContent, description: String)?
    /// Between the menu bar and the popover.
    private static let gap: CGFloat = 6

    init(store: AppStore) {
        self.store = store
        super.init()
        item.button?.target = self
        item.button?.action = #selector(clicked)
        // On press, like the system's own menu-bar items.
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        trackLabel()
        // The "hide timer" preference isn't observable.
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.drawLabel() }
        }
        #if DEBUG
        startPerfScenario()
        #endif
    }

    // MARK: Label

    /// Redraws on every store change, including the timer's 1 Hz clock.
    private func trackLabel() {
        withObservationTracking {
            drawLabel()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.trackLabel() }
        }
    }

    private func drawLabel() {
        let label = MenuBarLabel.label(store: store, hidden: UserDefaults.standard.bool(forKey: "hideMenuBarTimer"))
        guard drawn?.content != label.content || drawn?.description != label.description else { return }
        drawn = label
        item.button?.image = MenuBarLabel.image(label.content, description: label.description)
    }

    // MARK: Clicks

    @objc private func clicked() {
        SoundService.stopAlarm()
        guard let button = item.button, let event = NSApp.currentEvent else { return togglePopover() }
        // Command-drag only moves the item.
        if event.modifierFlags.contains(.command) { return }
        if event.type == .rightMouseDown || event.modifierFlags.contains(.control) {
            close()
            NSMenu.popUpContextMenu(buildMenu(store: store), with: event, for: button)
        } else {
            // macOS draws the menu bar, so a click on our own item also counts
            // as a click elsewhere, which has just closed the popover. Skip that
            // one click only: the next one opens it again.
            let closedByThisClick = abs(event.timestamp - dismissedAt) < 0.3
            dismissedAt = -1
            if !closedByThisClick { togglePopover() }
        }
    }

    // MARK: Popover

    /// `panelSize` centred under the item, moved only as far as it must be to
    /// stay on screen.
    static func origin(itemFrame: NSRect, panelSize: NSSize, screenFrame: NSRect) -> NSPoint {
        let margin: CGFloat = 8
        let x = min(max(itemFrame.midX - panelSize.width / 2, screenFrame.minX + margin),
                    screenFrame.maxX - margin - panelSize.width)
        return NSPoint(x: x, y: itemFrame.minY - gap - panelSize.height)
    }

    private func togglePopover() {
        if isShown { close() } else { open() }
    }

    private func open() {
        guard let button = item.button, let itemFrame = button.window?.frame,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: itemFrame.midX, y: itemFrame.midY)) })
                ?? button.window?.screen else { return }
        let panel = panel ?? makePanel()
        self.panel = panel
        // As tall as the screen allows and clear below the content, so SwiftUI
        // can animate the popover's height without resizing the window.
        let size = NSSize(width: PopoverView.width, height: itemFrame.minY - Self.gap - screen.visibleFrame.minY)
        let origin = Self.origin(itemFrame: itemFrame, panelSize: size, screenFrame: screen.visibleFrame)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.appearance = switch store.settings.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        isShown = true
        // Still on screen means it is closing: turn it around. Otherwise build
        // it afresh, closed; it opens itself once it has appeared.
        let reopening = panel.isVisible
        if !reopening {
            presentation = PopoverPresentation()
            // Where the glass grows from: under the item, even when the popover
            // had to slide in from the edge of the screen.
            presentation.anchorX = itemFrame.midX - origin.x
            presentation.seedWidth = itemFrame.width
            panel.contentView = makeContent(presentation)
        }
        panel.makeKeyAndOrderFront(nil)
        // Clicks in other apps, the menu bar included.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated { self?.dismiss(at: event.timestamp) }
        }
        if reopening { withAnimation(.popoverOpen) { presentation.isOpen = true } }
        // After the button has finished tracking the click, which ends its own
        // highlight.
        RunLoop.main.perform(inModes: [.default]) { [weak self] in
            MainActor.assumeIsolated {
                if self?.isShown == true { button.highlight(true) }
            }
        }
    }

    /// Closing from outside: a click elsewhere or another window taking focus.
    private func dismiss(at time: TimeInterval) {
        guard isShown else { return }
        dismissedAt = time
        close()
    }

    private func close() {
        // Also reached again while closing (the panel resigns key), which must
        // not cut the animation short.
        guard isShown else { return }
        isShown = false
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
        item.button?.highlight(false)
        withAnimation(.popoverClose, completionCriteria: .removed) {
            presentation.isOpen = false
        } completion: { [weak self] in
            guard let self, !isShown else { return }
            panel?.orderOut(nil)
            // Nothing of the popover runs while it is closed.
            panel?.contentView = nil
        }
    }

    private func makePanel() -> PopoverPanel {
        let panel = PopoverPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // PopoverContainer draws the edge and animates itself in.
        panel.hasShadow = false
        panel.animationBehavior = .none
        // SwiftUI sets this only when its view is the content view (see
        // makeContent). Without it, SwiftUI rebuilds the Tab order in the middle
        // of layout, and pressing Stop froze the app there.
        panel.autorecalculatesKeyViewLoop = true
        panel.delegate = self
        panel.onEscape = { [weak self] in self?.close() }
        return panel
    }

    private func makeContent(_ presentation: PopoverPresentation) -> NSView {
        let host = NSHostingView(rootView: PopoverContainer(store: store, presentation: presentation))
        host.sizingOptions = []
        // Never the window's content view itself: SwiftUI would resize the
        // window to follow its animations, from inside layout, and crash.
        let content = NSView(frame: NSRect(origin: .zero, size: panel?.frame.size ?? .zero))
        host.frame = content.bounds
        host.autoresizingMask = [.width, .height]
        content.addSubview(host)
        return content
    }

    /// The popover closes when another window takes focus.
    func windowDidResignKey(_ notification: Notification) {
        // An alert is a sheet on the panel.
        if panel?.attachedSheet == nil { dismiss(at: ProcessInfo.processInfo.systemUptime) }
    }

    #if DEBUG
    /// `-demoData YES -perf closed|open|stop`: a running focus timer, with the
    /// popover open or not, so CPU can be measured without clicking. `stop`
    /// goes through every timer phase in the open popover instead.
    private func startPerfScenario() {
        guard DemoData.isActive, let scenario = UserDefaults.standard.string(forKey: "perf") else { return }
        if scenario == "stop" {
            Task { await runStopScenario() }
            return
        }
        store.timer.startFocus(taskID: store.settings.selectedTaskID, mode: .flowmodoro)
        guard scenario == "open" else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))
            togglePopover()
        }
    }

    /// Prints a line after each step and quits after `-rounds` rounds. A frozen
    /// main thread prints nothing more, so a missing "done" is the failure.
    private func runStopScenario() async {
        let timer = store.timer
        let task = store.settings.selectedTaskID
        func step(_ name: String, _ change: () -> Void) async {
            if !isShown { togglePopover() }
            change()
            // Tab at once, during the animation and after it: macOS rebuilds
            // the Tab order on the press.
            for wait in [0, 50, 150, 300] {
                try? await Task.sleep(for: .milliseconds(wait))
                pressTab()
            }
            fputs("\(name): \(timer.phase)\n", stderr)
        }
        timer.reset()
        try? await Task.sleep(for: .seconds(1))
        for round in 1...max(1, UserDefaults.standard.integer(forKey: "rounds")) {
            fputs("round \(round)\n", stderr)
            let earlier = Date.now.addingTimeInterval(-61 * 60)
            await step("start") { timer.startFocus(taskID: task, mode: .flowmodoro, now: earlier) }
            await step("stop") { timer.stop() }
            await step("start break") { timer.startSuggestedBreak() }
            await step("skip break") { timer.skip() }
            await step("start") { timer.startFocus(taskID: task, mode: .flowmodoro, now: earlier) }
            await step("pause") { timer.pause() }
            await step("stop paused") { timer.stop() }
            await step("dismiss") { timer.reset() }
            store.settings.flowAutoStartBreak = true
            await step("start") { timer.startFocus(taskID: task, mode: .flowmodoro, now: earlier) }
            await step("stop into break") { timer.stop() }
            await step("skip break") { timer.skip() }
            store.settings.flowAutoStartBreak = false
            await step("start pomodoro") { timer.startFocus(taskID: task, mode: .pomodoro) }
            await step("stop pomodoro") { timer.stop() }
            store.settings.showPauseButton = false
            await step("start, no pause button") { timer.startFocus(taskID: task, mode: .flowmodoro, now: earlier) }
            await step("stop, no pause button") { timer.stop() }
            await step("dismiss") { timer.reset() }
            store.settings.showPauseButton = true
            let extra = store.createTask(title: "Extra")
            await step("task added") {}
            if let extra {
                await step("task completed") { withAnimation(.snap) { store.toggleTask(extra) } }
                await step("task deleted") { withExpandCollapse { store.deleteTask(extra) } }
            }
            store.settings.selectedTaskID = task
        }
        fputs("done\n", stderr)
        NSApp.terminate(nil)
    }

    private func pressTab() {
        guard let panel, let tab = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, characters: "\t", charactersIgnoringModifiers: "\t", isARepeat: false, keyCode: 48
        ) else { return }
        panel.sendEvent(tab)
    }
    #endif

    // MARK: Right-click menu

    private func buildMenu(store: AppStore) -> NSMenu {
        let menu = NSMenu()

        let header = NSMenuItem(title: headerTitle(store: store), action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        switch store.timer.phase {
        case .idle:
            menu.addItem(action("Start", key: "s", enabled: store.settings.selectedTaskID != nil) { [weak store] in
                guard let store else { return }
                store.timer.startFocus(taskID: store.settings.selectedTaskID, mode: store.settings.selectedMode)
            })
        case .focus:
            menu.addItem(action("Pause", key: "p") { [weak store] in store?.timer.pause() })
            menu.addItem(action("Stop", key: "x") { [weak store] in store?.timer.stop() })
        case .pausedFocus:
            menu.addItem(action("Resume", key: "s") { [weak store] in store?.timer.resume() })
            menu.addItem(action("Stop", key: "x") { [weak store] in store?.timer.stop() })
        case .breakTimer:
            menu.addItem(action("Pause Break", key: "p") { [weak store] in store?.timer.pause() })
            menu.addItem(action("Skip Break", key: "") { [weak store] in store?.timer.skip() })
        case .pausedBreak:
            menu.addItem(action("Resume Break", key: "s") { [weak store] in store?.timer.resume() })
            menu.addItem(action("Skip Break", key: "") { [weak store] in store?.timer.skip() })
        case .suggestedBreak:
            menu.addItem(action("Start Break", key: "") { [weak store] in store?.timer.startSuggestedBreak() })
            menu.addItem(action("Dismiss", key: "") { [weak store] in store?.timer.reset() })
        }

        if let taskID = store.settings.selectedTaskID,
           let task = store.tasks.first(where: { $0.id == taskID }), !task.isCompleted {
            menu.addItem(.separator())
            menu.addItem(action("Complete “\(task.title)”", key: "") { [weak store] in store?.toggleTask(task) })
        }

        if store.timer.phase != .idle {
            let hidden = UserDefaults.standard.bool(forKey: "hideMenuBarTimer")
            menu.addItem(.separator())
            menu.addItem(action(hidden ? "Show Timer" : "Hide Timer", key: "h") {
                UserDefaults.standard.set(!hidden, forKey: "hideMenuBarTimer")
            })
        }

        menu.addItem(.separator())
        menu.addItem(action("Quit Flowmodora", key: "q") { NSApplication.shared.terminate(nil) })
        return menu
    }

    private func headerTitle(store: AppStore) -> String {
        switch store.timer.phase {
        case .idle:
            return "Idle"
        case .focus, .pausedFocus:
            let time = store.timer.mode == .flowmodoro
                ? formatDuration(store.timer.focusDuration(), style: .timer)
                : formatDuration(store.timer.countdownRemaining(), style: .timer)
            return "\(store.timer.phase == .pausedFocus ? "Paused" : "Focusing") · \(store.taskTitle(for: store.timer.snapshot.taskID)) · \(time)"
        case .breakTimer, .pausedBreak:
            return "\(store.timer.phase == .pausedBreak ? "Paused" : "Break") · \(formatDuration(store.timer.countdownRemaining(), style: .timer))"
        case .suggestedBreak:
            return "Break ready"
        }
    }

    /// NSMenuItem's target/action is Objective-C selector dispatch, so each
    /// item needs an NSObject target — CocoaAction bridges a plain closure to
    /// that once instead of a separate @objc method per menu action.
    private func action(_ title: String, key: String, enabled: Bool = true, _ handler: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(CocoaAction.run), keyEquivalent: key)
        if !key.isEmpty { item.keyEquivalentModifierMask = [.command, .option] }
        let cocoaAction = CocoaAction(handler)
        item.target = cocoaAction
        item.representedObject = cocoaAction // keeps it alive for the menu's lifetime
        item.isEnabled = enabled
        return item
    }
}

private final class CocoaAction: NSObject {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func run() { handler() }
}


private final class PopoverPanel: NSPanel {
    var onEscape: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape() }
}

@Observable
private final class PopoverPresentation {
    var isOpen = false
    /// The item's centre and width, in the panel's coordinates.
    var anchorX: CGFloat = 0
    var seedWidth: CGFloat = 0
}

/// The popover's own glass, at the top of the clear panel. Closed, it is a
/// pill under the menu-bar item; opening grows the pill into the popover. The
/// content stays put while the glass and its cut-out grow around it, so it
/// unfolds from the item, not from a corner. With Reduce Motion it only fades.
private struct PopoverContainer: View {
    let store: AppStore
    let presentation: PopoverPresentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // The 12 pt card corners plus the 18 pt padding around them.
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let isOpen = presentation.isOpen
        let isPill = !isOpen && !reduceMotion
        // nil fills the content's size.
        let width = isPill ? presentation.seedWidth : nil
        let height: CGFloat? = isPill ? 24 : nil
        let shift = isPill ? presentation.anchorX - PopoverView.width / 2 : 0
        PopoverView()
            .flowScene(store, isPopover: true)
            // The content arrives after the glass, and leaves before it. It only
            // fades: scaling it would cache a new set of glyph bitmaps at every
            // size on the way, on every open.
            .opacity(isOpen ? 1 : 0)
            .animation(isOpen ? .easeOut(duration: 0.22).delay(0.08) : .easeOut(duration: 0.1), value: isOpen)
            .mask(alignment: .top) {
                shape.frame(width: width, height: height).offset(x: shift)
            }
            .background(alignment: .top) {
                Color.clear
                    .frame(width: width, height: height)
                    .glassEffect(.regular, in: shape)
                    // Cuts off the glass's shadow: the panel is no wider than
                    // the popover, so it ended in a straight-edged box. The
                    // glass's outline goes with it; the overlay draws ours.
                    .clipShape(shape)
                    .offset(x: shift)
                    .opacity(isOpen ? 1 : 0)
            }
            .overlay(alignment: .top) {
                shape.strokeBorder(FlowThemePalette(store.theme, dark: colorScheme == .dark).border)
                    .frame(width: width, height: height)
                    .offset(x: shift)
                    .opacity(isOpen ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .popoverOpen) { presentation.isOpen = true }
            }
    }
}
