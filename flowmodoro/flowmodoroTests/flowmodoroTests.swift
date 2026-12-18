import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Flowmodora

struct FlowmodoTests {
    @Test @MainActor func themePersistsLocallyWithoutChangingFocusHistory() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let container = try inMemoryContainer()
        let store = AppStore(modelContainer: container, defaults: defaults)
        #expect(store.theme == .purple)
        store.settings.notificationsEnabled = false
        let task = try #require(store.createTask(title: "Theme review"))
        let sessionID = UUID()
        let duration = store.settings.dailyFocusGoal
        let end = Date.now
        let start = max(Calendar.current.startOfDay(for: end), end.addingTimeInterval(-duration))
        store.recordSession(
            id: sessionID, taskID: task.id, mode: .flowmodoro,
            startedAt: start, endedAt: start.addingTimeInterval(duration),
            focusedDuration: duration, plannedDuration: nil, completed: true
        )
        let streak = store.streak
        #expect(streak.current == 1)
        let totals = store.taskTotals
        let history = store.sessionValues

        #expect(store.glass == .frosted)
        store.setGlass(.clear)
        #expect(GlassLevel(storedValue: defaults.string(forKey: GlassLevel.preferenceKey)) == .clear)
        #expect(GlassLevel(storedValue: "unknown") == .frosted)

        store.setTheme(.graphite)
        #expect(store.theme == .graphite)
        #expect(ThemeOption(storedValue: defaults.string(forKey: ThemeOption.preferenceKey)) == .graphite)
        #expect(ThemeOption(storedValue: "unknown") == .purple)
        #expect(store.settings.appearance == .system)
        store.reload()
        #expect(store.sessionValues == history)
        #expect(store.taskTotals == totals)
        #expect(store.todayTotal == duration)
        #expect(store.streak == streak)
        let backup = try Backups.decoder().decode(BackupFile.self, from: Backups.encoder().encode(store.makeBackup()))
        try store.restore(backup)
        #expect(store.theme == .graphite)
        #expect(store.glass == .clear)
        #expect(store.tasks.map(\.id) == [task.id])
        #expect(store.sessions.map(\.id) == [sessionID])
        #expect(store.taskTotals == totals)
        #expect(store.todayTotal == duration)
        #expect(store.streak == streak)
    }

    /// Every text/background pairing the UI draws meets 4.5:1 in all twelve
    /// palettes (solid surfaces; glass adds the system material behind them).
    @Test func everyPaletteKeepsTextReadable() {
        func luminance(_ color: Color) -> Double {
            let c = color.resolve(in: EnvironmentValues())
            return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
        }
        for theme in ThemeOption.allCases {
            for dark in [false, true] {
                let p = FlowThemePalette(theme, dark: dark)
                var pairs: [(String, Color, Color)] = []
                for (ground, background) in [("window", p.window), ("tile", p.tile)] {
                    for (name, text) in [("primary", p.primary), ("secondary", p.secondary), ("accent", p.accent)] {
                        pairs.append(("\(name) on \(ground)", text, background))
                    }
                }
                pairs += [
                    ("primary on selected", p.primary, p.selected), ("secondary on selected", p.secondary, p.selected),
                    ("onAccent on accent", p.onAccent, p.accent),
                    ("accent on accentSoft", p.accent, p.accentSoft), ("secondary on accentSoft", p.secondary, p.accentSoft),
                ]
                for (name, text, background) in pairs {
                    let values = [luminance(text), luminance(background)].sorted()
                    let ratio = (values[1] + 0.05) / (values[0] + 0.05)
                    #expect(ratio >= 4.5, "\(theme) \(dark ? "dark" : "light"): \(name) is \(ratio)")
                }
            }
        }
    }

    @Test func flowmodoroBreakUsesConfiguredRatio() {
        #expect(FlowmodoroMath.breakDuration(for: 25 * 60, ratio: 5) == 5 * 60)
        #expect(FlowmodoroMath.breakDuration(for: 50 * 60, ratio: 5) == 10 * 60)
        #expect(FlowmodoroMath.breakDuration(for: 120 * 60, ratio: 5) == 24 * 60)
        #expect(abs(FlowmodoroMath.breakDuration(for: 50 * 60, ratio: 4) - 12.5 * 60) < 0.001)
        #expect(abs(FlowmodoroMath.breakDuration(for: 50 * 60, ratio: 6) - (50.0 / 6.0) * 60) < 0.001)
    }

    @Test @MainActor func flowmodoroTimerAccumulatesOnlyFocusedTime() {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let taskID = UUID()
        let start = Date(timeIntervalSince1970: 1_000)

        engine.startFocus(taskID: taskID, mode: .flowmodoro, now: start)
        #expect(engine.focusDuration(at: start.addingTimeInterval(25)) == 25)
        engine.pause(now: start.addingTimeInterval(25))
        #expect(engine.focusDuration(at: start.addingTimeInterval(300)) == 25)
        engine.resume(now: start.addingTimeInterval(300))
        #expect(engine.focusDuration(at: start.addingTimeInterval(330)) == 55)
    }

    @Test @MainActor func pomodoroCountdownUsesTargetDateAndPauseRecovery() {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 2_000)

        engine.startFocus(taskID: UUID(), mode: .pomodoro, now: start)
        #expect(engine.countdownRemaining(at: start.addingTimeInterval(60)) == 24 * 60)
        engine.pause(now: start.addingTimeInterval(60))
        #expect(engine.countdownRemaining(at: start.addingTimeInterval(3_600)) == 24 * 60)
        engine.resume(now: start.addingTimeInterval(3_600))
        #expect(engine.countdownRemaining(at: start.addingTimeInterval(3_660)) == 23 * 60)
    }

    @Test func statisticsSummaryAndCalendarGrouping() {
        // Interrupted sessions still represent real focused time (the user
        // worked 30 minutes before skipping) and are shown with that duration
        // in History, so StatisticsEngine must include them too — otherwise
        // the same session tells two different stories on two screens.
        let calendar = Calendar(identifier: .gregorian)
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let values = [
            makeSession(duration: 60, startedAt: day),
            makeSession(duration: 120, startedAt: day.addingTimeInterval(3_600)),
            makeSession(duration: 30, startedAt: day.addingTimeInterval(86_400), interrupted: true)
        ]

        let filtered = StatisticsEngine.filteredSessions(values, period: .total, calendar: calendar)
        let summary = StatisticsEngine.summary(filtered)
        #expect(summary.total == 210)
        #expect(summary.sessions == 3)
        #expect(StatisticsEngine.dailyFocus(values, period: .total, calendar: calendar).count == 2)
    }

    @Test func domainTotalsFoldSubtasksAndSort() {
        // No weighting, no composite score — every total here must be a
        // plain sum traceable to the underlying sessions.
        let taskA = UUID()
        let taskB = UUID()
        let subOfA = UUID()
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let values = [
            makeSession(duration: 60, startedAt: day, taskID: taskA),
            makeSession(duration: 120, startedAt: day.addingTimeInterval(60), taskID: taskA),
            makeSession(duration: 30, startedAt: day.addingTimeInterval(120), taskID: subOfA, interrupted: true),
            makeSession(duration: 300, startedAt: day.addingTimeInterval(180), taskID: taskB),
            makeSession(duration: 10, startedAt: day.addingTimeInterval(240), taskID: nil), // no task: excluded
        ]

        let totals = StatisticsEngine.domainTotals(values, parentOf: [subOfA: taskA])
        #expect(totals.count == 2)

        // taskA's own sessions plus its subtask's, folded into one total.
        let expectedATotal: TimeInterval = 60 + 120 + 30
        #expect(totals.first { $0.taskID == taskA }?.total == expectedATotal)
        let expectedBTotal: TimeInterval = 300
        #expect(totals.first { $0.taskID == taskB }?.total == expectedBTotal)

        // Sorted by total focused time, descending.
        #expect(totals.first?.taskID == taskB)
    }

    @Test func dailyFocusZeroFillsQuietDays() {
        // A week with one focused day must still report every day in range
        // (including days with no sessions) so a chart doesn't silently
        // omit — and thereby misrepresent — the quiet days.
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_700_000_000) // a Tuesday
        let values = [makeSession(duration: 600, startedAt: now)]

        let daily = StatisticsEngine.dailyFocus(values, period: .week, calendar: calendar, now: now)
        #expect(daily.contains { $0.duration == 0 })
        #expect(daily.contains { calendar.isDate($0.date, inSameDayAs: now) && $0.duration == 600 })
    }

    @Test @MainActor func pomodoroRefreshDetectsCompletionAfterSimulatedSleep() {
        // The timer must reconstruct correct state from timestamps even if
        // refresh() wasn't called while the Mac was asleep — it must not
        // matter that no poll happened between countdownEnd and now.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 3_000)

        engine.startFocus(taskID: UUID(), mode: .pomodoro, now: start)
        #expect(engine.phase == .focus)

        // Simulate the Mac sleeping through the entire interval and beyond —
        // refresh() is called once, long after countdownEnd, exactly as
        // AppStore's wake observer or refresh loop would after a long sleep.
        let wakeTime = start.addingTimeInterval(25 * 60 + 90)
        engine.refresh(at: wakeTime)
        #expect(engine.phase == .suggestedBreak || engine.phase == .breakTimer)
    }

    @Test func formatDurationTimerStyleStaysSubtle() {
        // Menu bar / ring digits: m:ss under an hour, h:mm:ss past it — no
        // leading zeroes standing in for time that hasn't happened yet.
        #expect(formatDuration(59, style: .timer) == "0:59")
        #expect(formatDuration(3_599, style: .timer) == "59:59")
        #expect(formatDuration(3_600, style: .timer) == "1:00:00")
        #expect(formatDuration(0, style: .timer) == "0:00")
    }

    @Test func taskTotalsSplitTodayFromLifetime() {
        let calendar = Calendar(identifier: .gregorian)
        let today = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = today.addingTimeInterval(-86_400)
        let taskA = UUID()
        let values = [
            makeSession(duration: 600, startedAt: today, taskID: taskA),
            makeSession(duration: 300, startedAt: yesterday, taskID: taskA),
            makeSession(duration: 120, startedAt: today, taskID: nil), // no task: excluded
        ]

        let totals = StatisticsEngine.taskTotals(values, calendar: calendar, now: today)
        #expect(totals.count == 1)
        #expect(totals[taskA]?.today == 600)
        #expect(totals[taskA]?.total == 900)
    }

    @Test func taskTotalsRollUpSubtasksAndHonorReset() {
        let calendar = Calendar(identifier: .gregorian)
        let today = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = today.addingTimeInterval(-86_400)
        let parent = UUID()
        let child = UUID()
        let resetAt = today.addingTimeInterval(-3_600) // between yesterday's and today's child session
        let values = [
            makeSession(duration: 500, startedAt: yesterday, taskID: parent),
            makeSession(duration: 200, startedAt: yesterday, taskID: child), // before child's own reset: excluded from child
            makeSession(duration: 300, startedAt: today, taskID: child),
        ]

        let totals = StatisticsEngine.taskTotals(
            values, resetAt: [child: resetAt], parentOf: [child: parent], calendar: calendar, now: today
        )

        // The child only counts sessions since its own Reset Time.
        let childTotal: TimeInterval = 300
        #expect(totals[child]?.total == childTotal)
        #expect(totals[child]?.today == childTotal)
        // The parent counts its own sessions plus ALL of the child's
        // (including the one hidden from the child's own row) — resetting a
        // subtask never touches its domain's total.
        let parentTotal: TimeInterval = 500 + 200 + 300
        #expect(totals[parent]?.total == parentTotal)
        let parentToday: TimeInterval = 300
        #expect(totals[parent]?.today == parentToday)
    }

    @Test @MainActor func flowmodoroBreakStoresPlannedDurationForRingProgress() {
        // Regression: startBreak() previously left snapshot.plannedDuration
        // at whatever the prior focus interval set it to (nil, for
        // Flowmodoro), so the break ring's progress fraction collapsed to
        // remaining / remaining == 1 — always full for the whole break.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 4_000)

        engine.startFocus(taskID: UUID(), mode: .flowmodoro, now: start)
        engine.stop(now: start.addingTimeInterval(300)) // 5m focus -> 1m suggested break (ratio 5)
        #expect(engine.phase == .suggestedBreak)

        engine.startSuggestedBreak(now: start.addingTimeInterval(300))
        #expect(engine.phase == .breakTimer)
        #expect(engine.snapshot.plannedDuration == 60)
        #expect(engine.countdownRemaining(at: start.addingTimeInterval(300)) == 60)
    }

    @Test func streakCountsGoalDaysAndTodayInProgressDoesNotBreakIt() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today)! }
        let goal: TimeInterval = 30 * 60
        let dailyTotals: [Date: TimeInterval] = [
            today: 10 * 60,     // in progress, under goal — must not break the streak
            day(-1): 40 * 60,
            day(-2): 35 * 60,
            // day(-3) has no entry at all (no session that day) — breaks the run
            day(-4): 60 * 60,
            day(-5): 60 * 60,
            day(-6): 60 * 60,
        ]
        let streak = StatisticsEngine.streak(dailyTotals, goal: goal, calendar: calendar, now: today)
        #expect(streak.current == 2)
        #expect(streak.best == 3)
    }

    @Test func zeroFilledDaysCoverRangeEndingToday() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let start = calendar.date(byAdding: .day, value: -6, to: today)!
        let days = StatisticsEngine.days(from: start, through: today, calendar: calendar)
        #expect(days.count == 7)
        #expect(days.last == today)

        let filled = StatisticsEngine.zeroFilled([today: 600], days: days)
        #expect(filled.count == 7)
        #expect(filled.filter { $0.duration == 0 }.count == 6)
        #expect(filled.last?.duration == 600)
    }

    @Test @MainActor func tickerRunsOnlyWhileRunning() {
        // The shared clock (TimerEngine.now) must tick only while a timer is
        // actually running — idle/paused/suggested-break must stay silent so
        // the app is App Nap-eligible whenever nothing is counting.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 5_000)

        #expect(!engine.isTicking)
        engine.startFocus(taskID: UUID(), mode: .flowmodoro, now: start)
        #expect(engine.isTicking)
        engine.pause(now: start.addingTimeInterval(10))
        #expect(!engine.isTicking)
        engine.resume(now: start.addingTimeInterval(20))
        #expect(engine.isTicking)
        engine.stop(now: start.addingTimeInterval(30))
        #expect(!engine.isTicking)
    }

    @Test @MainActor func snapshotSavedBeforeRoundsStillDecodes() throws {
        // Upgrade safety: earlier builds persisted snapshots without the new
        // keys. Were either field non-optional, decoding would throw and
        // TimerEngine.init would silently discard a running timer.
        let legacy = #"{"phase":"focus","mode":"pomodoro","accumulatedFocus":0,"pomodoroCycle":1}"#
        let snapshot = try JSONDecoder().decode(TimerSnapshot.self, from: Data(legacy.utf8))
        #expect(snapshot.phase == .focus)
        #expect(snapshot.pomodoroPlan == nil)
        #expect(snapshot.roundsCompleted == nil)
    }

    @Test @MainActor func startFreezesClampedPlan() {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 6_000)

        engine.startFocus(taskID: UUID(), mode: .pomodoro, plan: PomodoroPlan(work: 0, shortBreak: 10 * 60, rounds: 99), now: start)
        #expect(engine.snapshot.pomodoroPlan?.work == 60) // 0 would complete, and record, every tick
        #expect(engine.snapshot.pomodoroPlan?.rounds == 24)
        #expect(engine.countdownRemaining(at: start) == 60)
    }

    @Test @MainActor func roundsLimitEndsRunAfterLastBreak() {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 7_000)
        let plan = PomodoroPlan(work: 60, shortBreak: 60, longBreak: 60, rounds: 2, autoStartBreak: true, autoStartFocus: true)

        engine.startFocus(taskID: UUID(), mode: .pomodoro, plan: plan, now: start)
        engine.refresh(at: start.addingTimeInterval(60))   // round 1 done → break
        #expect(engine.phase == .breakTimer)
        engine.refresh(at: start.addingTimeInterval(120))  // break ends on time → round 2
        #expect(engine.phase == .focus)
        #expect(engine.snapshot.focusStartedAt == start.addingTimeInterval(120))
        engine.refresh(at: start.addingTimeInterval(180))  // round 2 done → break
        #expect(engine.snapshot.roundsCompleted == 2)
        engine.refresh(at: start.addingTimeInterval(240))  // last break ends → run over
        #expect(engine.phase == .idle)
        #expect(engine.snapshot.roundsCompleted == nil)
    }

    @Test @MainActor func autoContinuePersistsRoundsCompleted() throws {
        // Regression: startFocus used to unconditionally clear
        // roundsCompleted and persist() before completeBreak's in-memory
        // restore ran, so a crash/relaunch during round 2+ of an
        // auto-continued run read back roundsCompleted == nil. Assert the
        // *persisted* snapshot (not just the live engine) carries the count.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 7_500)
        let plan = PomodoroPlan(work: 60, shortBreak: 60, longBreak: 60, rounds: 3, autoStartBreak: true, autoStartFocus: true)

        engine.startFocus(taskID: UUID(), mode: .pomodoro, plan: plan, now: start)
        engine.refresh(at: start.addingTimeInterval(60))   // round 1 done → break
        engine.refresh(at: start.addingTimeInterval(120))  // break ends on time → round 2 auto-continues
        #expect(engine.phase == .focus)
        #expect(engine.snapshot.roundsCompleted == 1)

        let data = try #require(defaults.data(forKey: TimerEngine.snapshotKey))
        let persisted = try JSONDecoder().decode(TimerSnapshot.self, from: data)
        #expect(persisted.roundsCompleted == 1)
    }

    @Test @MainActor func lateBreakEndDoesNotAutoStartFocus() {
        // Regression: after sleeping through a break with auto-continue on, the
        // tick loop chained break → backdated focus → completed focus → …,
        // recording 25-minute sessions nobody worked.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 8_000)

        engine.startFocus(taskID: UUID(), mode: .pomodoro, plan: PomodoroPlan(work: 60, shortBreak: 60, autoStartBreak: true, autoStartFocus: true), now: start)
        engine.refresh(at: start.addingTimeInterval(60))               // → break ending at +120
        engine.refresh(at: start.addingTimeInterval(120 + 3 * 3_600))  // Mac woke 3 h later
        #expect(engine.phase == .idle)
    }

    @Test @MainActor func breakStartBellAndBreakEndAlarmRespectTimingAndSounds() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        var bellRings = 0
        var breakEndAlarms = 0
        store.timer.onBell = { bellRings += 1 }
        store.timer.onBreakEnd = { breakEndAlarms += 1 }
        let start = Date(timeIntervalSince1970: 9_000)
        let plan = PomodoroPlan(work: 60, shortBreak: 60, autoStartBreak: true)

        store.timer.startFocus(taskID: UUID(), mode: .pomodoro, plan: plan, now: start)
        #expect(bellRings == 0)                                         // nothing at focus start
        store.timer.refresh(at: start.addingTimeInterval(60))           // break starts
        #expect(bellRings == 1)
        store.timer.refresh(at: start.addingTimeInterval(120))          // break ends on time
        #expect(bellRings == 1)                                         // break end is now the alarm callback
        #expect(breakEndAlarms == 1)

        store.timer.startFocus(taskID: UUID(), mode: .pomodoro, plan: plan, now: start.addingTimeInterval(200))
        store.timer.refresh(at: start.addingTimeInterval(260))          // break starts
        store.timer.refresh(at: start.addingTimeInterval(320 + 3 * 3_600)) // woke 3 h late: silent
        #expect(bellRings == 2)
        #expect(breakEndAlarms == 1)

        store.settings.soundEnabled = false
        store.updateSettings()
        store.timer.startFocus(taskID: UUID(), mode: .pomodoro, plan: plan, now: start.addingTimeInterval(400))
        store.timer.refresh(at: start.addingTimeInterval(460))
        store.timer.refresh(at: start.addingTimeInterval(520))
        #expect(bellRings == 2)
        #expect(breakEndAlarms == 1)
    }

    @Test @MainActor func menuBarContentCoversEachPhaseAndHideState() {
        let time: TimeInterval = 4 * 60 + 32
        func label(_ phase: TimerPhase, _ mode: FocusMode = .pomodoro, hidden: Bool = false) -> MenuBarLabelContent {
            MenuBarLabel.content(phase: phase, mode: mode, hidden: hidden, remaining: time, elapsed: 61)
        }
        func shows(_ symbol: String, _ text: String?, dimmed: Bool = false) -> MenuBarLabelContent {
            MenuBarLabelContent(symbol: symbol, text: text, dimmed: dimmed)
        }
        #expect(label(.idle, .flowmodoro) == shows("timer", "0:00", dimmed: true))
        #expect(label(.idle) == shows("timer", "4:32", dimmed: true))
        #expect(label(.focus, .flowmodoro) == shows("timer", "1:01"))
        #expect(label(.focus) == shows("timer", "4:32"))
        #expect(label(.pausedFocus) == shows("timer", "4:32", dimmed: true))
        #expect(label(.suggestedBreak) == shows("cup.and.saucer", "4:32", dimmed: true))
        #expect(label(.breakTimer) == shows("cup.and.saucer", "4:32"))
        #expect(label(.pausedBreak) == shows("cup.and.saucer", "4:32", dimmed: true))
        #expect(label(.idle, hidden: true) == shows("timer", nil))
        #expect(label(.focus, hidden: true) == shows("eye.slash", nil))
        #expect(label(.pausedFocus, hidden: true) == shows("eye.slash", nil))
        #expect(label(.suggestedBreak, hidden: true) == shows("cup.and.saucer", nil))
        #expect(label(.breakTimer, hidden: true) == shows("cup.and.saucer", nil))
        #expect(label(.pausedBreak, hidden: true) == shows("cup.and.saucer", nil))
    }

    /// The popover is centred on the item; a changing width would shift it.
    @Test @MainActor func menuBarLabelKeepsOneWidth() {
        let phases: [TimerPhase] = [.idle, .focus, .pausedFocus, .suggestedBreak, .breakTimer, .pausedBreak]
        for hidden in [false, true] {
            let widths = phases.map { phase in
                MenuBarLabel.image(MenuBarLabel.content(phase: phase, mode: .flowmodoro, hidden: hidden, remaining: 272, elapsed: 754)).size.width
            }
            #expect(Set(widths).count == 1, "hidden \(hidden): \(widths)")
        }
    }

    @Test @MainActor func popoverIsCentredUnderTheItemAndStaysOnScreen() {
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 875)
        let size = NSSize(width: 396, height: 800)
        func x(itemAt minX: CGFloat) -> CGFloat {
            StatusItemController.origin(itemFrame: NSRect(x: minX, y: 875, width: 80, height: 24), panelSize: size, screenFrame: screen).x
        }
        #expect(x(itemAt: 600) == 442.0)              // centred
        #expect(x(itemAt: 1200) == 1036.0)            // near the right edge: slides only as far as needed
        #expect(x(itemAt: 0) == 8)                    // near the left edge
        for minX in stride(from: CGFloat(0), through: 1360, by: 40) {
            #expect(x(itemAt: minX) >= 8 && x(itemAt: minX) + 396 <= 1432)
        }
        #expect(StatusItemController.origin(itemFrame: NSRect(x: 600, y: 875, width: 80, height: 24), panelSize: size, screenFrame: screen).y == 69)
    }

    @Test @MainActor func freshManualStartClearsStaleRoundsCompleted() {
        // Regression: a break that ends without auto-continuing (grace
        // exceeded here) left roundsCompleted on the idle snapshot. A later
        // *manual* Start must not inherit it — rounds=4 after 2 rounds this
        // morning should give 4 fresh rounds this afternoon, not 2 more.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let engine = TimerEngine(defaults: defaults)
        let start = Date(timeIntervalSince1970: 9_000)
        let taskID = UUID()
        let plan = PomodoroPlan(work: 60, shortBreak: 60, longBreak: 60, rounds: 4, autoStartBreak: true, autoStartFocus: true)

        engine.startFocus(taskID: taskID, mode: .pomodoro, plan: plan, now: start)
        engine.refresh(at: start.addingTimeInterval(60))                    // round 1 done → break
        engine.refresh(at: start.addingTimeInterval(120))                   // break ends on time → round 2 (auto-continue)
        engine.refresh(at: start.addingTimeInterval(180))                   // round 2 done → break
        #expect(engine.snapshot.roundsCompleted == 2)
        engine.refresh(at: start.addingTimeInterval(180 + 60 + 3 * 3_600))  // Mac woke 3 h later: grace exceeded, run not finished (2 < 4)
        #expect(engine.phase == .idle)
        #expect(engine.snapshot.roundsCompleted == 2) // the leak: idle snapshot still carries the stale count

        let afternoon = start.addingTimeInterval(180 + 60 + 4 * 3_600)
        engine.startFocus(taskID: taskID, mode: .pomodoro, plan: plan, now: afternoon)
        #expect(engine.snapshot.roundsCompleted == nil) // fresh manual Start must not inherit it
    }

    @Test func heatmapCellIndexIsWeekTimesSevenPlusWeekday() {
        // Hover resolves a cell by index (week * 7 + weekday) instead of scanning;
        // this invariant is what makes that lookup correct.
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let cells = HeatmapCell.pastYear([:], calendar: calendar, now: now)
        for (index, cell) in cells.enumerated() {
            #expect(index == cell.weekIndex * 7 + cell.weekday)
        }
        #expect(cells.last?.date == calendar.startOfDay(for: now))
    }

    @Test @MainActor func recordSessionMatchesFullReload() throws {
        // Guards AppStore.recordSession's in-memory aggregate update against
        // drifting from the fetch-and-recompute path it replaced.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let taskID = UUID()
        let start = Date(timeIntervalSince1970: 8_000)

        store.recordSession(id: UUID(), taskID: taskID, mode: .flowmodoro, startedAt: start, endedAt: start.addingTimeInterval(600), focusedDuration: 600, plannedDuration: nil, completed: true)
        store.recordSession(id: UUID(), taskID: taskID, mode: .flowmodoro, startedAt: start.addingTimeInterval(1_000), endedAt: start.addingTimeInterval(1_300), focusedDuration: 300, plannedDuration: nil, completed: true)

        let incrementalSessionValues = store.sessionValues
        let incrementalTaskTotals = store.taskTotals
        let incrementalTodayTotal = store.todayTotal

        store.reload()

        #expect(store.sessionValues == incrementalSessionValues)
        #expect(store.taskTotals == incrementalTaskTotals)
        #expect(store.todayTotal == incrementalTodayTotal)
    }

    @Test @MainActor func backupRoundTripRestoresEverything() throws {
        // Everything that matters survives makeBackup → JSON → restore, so a
        // model field that's added but forgotten in BackupFile fails here.
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let source = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let domain = try #require(source.createTask(title: "AI engineering"))
        let subtask = try #require(source.createTask(title: "Read paper", parentID: domain.id))
        let done = try #require(source.createTask(title: "DSA"))
        let gone = try #require(source.createTask(title: "Old project"))
        source.toggleTask(done)
        source.deleteTask(gone)
        source.resetTime(subtask)
        let start = Date(timeIntervalSince1970: 8_000)
        source.recordSession(id: UUID(), taskID: subtask.id, mode: .pomodoro, startedAt: start, endedAt: start.addingTimeInterval(1_500), focusedDuration: 1_500, plannedDuration: 1_500, completed: true)
        source.recordSession(id: UUID(), taskID: domain.id, mode: .flowmodoro, startedAt: start.addingTimeInterval(2_000), endedAt: start.addingTimeInterval(2_600), focusedDuration: 600, plannedDuration: nil, breakDuration: 120, completed: true)
        source.settings.dailyFocusGoal = 2 * 3_600
        source.updateSettings()

        let data = try Backups.encoder().encode(source.makeBackup())
        let file = try Backups.decoder().decode(BackupFile.self, from: data)

        let (restoredDefaults, restoredCleanup) = scratchDefaults(#function + "Restored")
        defer { restoredCleanup() }
        let restored = AppStore(modelContainer: try inMemoryContainer(), defaults: restoredDefaults)
        try restored.restore(file)

        #expect(Set(restored.tasks.map(\.id)) == Set(source.tasks.map(\.id)))
        let restoredSubtask = try #require(restored.tasks.first { $0.id == subtask.id })
        #expect(restoredSubtask.parentID == domain.id)
        #expect(restoredSubtask.timeResetAt != nil)
        #expect(restored.tasks.first { $0.id == done.id }?.isCompleted == true)
        #expect(!restored.tasks.contains { $0.id == gone.id })
        #expect(restored.taskTitle(for: gone.id) == "Old project") // deletion survives the round trip
        #expect(restored.sessionValues == source.sessionValues)
        #expect(restored.taskTotals == source.taskTotals)
        #expect(restored.settings.dailyFocusGoal == source.settings.dailyFocusGoal)
    }

    @Test @MainActor func deleteTaskHidesTaskKeepsSessions() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let domain = try #require(store.createTask(title: "Domain"))
        let sub = try #require(store.createTask(title: "Sub", parentID: domain.id))
        let other = try #require(store.createTask(title: "Other"))
        let start = Date(timeIntervalSince1970: 8_000)
        store.recordSession(id: UUID(), taskID: sub.id, mode: .flowmodoro, startedAt: start, endedAt: start.addingTimeInterval(600), focusedDuration: 600, plannedDuration: nil, completed: true)
        let sessionsBefore = store.sessionValues

        // A subtask goes alone; selection falls back to its domain.
        store.selectTask(sub)
        store.deleteTask(sub)
        #expect(store.subtasks[domain.id] == nil)
        #expect(store.tasks.contains { $0.id == domain.id })
        #expect(store.settings.selectedTaskID == domain.id)

        // A domain takes its subtasks with it; selection clears.
        let sub2 = try #require(store.createTask(title: "Sub 2", parentID: domain.id))
        store.selectTask(sub2)
        store.deleteTask(domain)
        #expect(Set(store.tasks.map(\.id)) == [other.id])
        #expect(store.subtasks[domain.id] == nil)
        #expect(store.settings.selectedTaskID == nil)

        // Recorded time and titles are untouched.
        #expect(store.sessionValues == sessionsBefore)
        #expect(store.taskTitle(for: sub.id) == "Domain › Sub")
        #expect(StatisticsEngine.domainTotals(store.sessionValues, parentOf: store.parentOf).first?.taskID == domain.id)
    }

    @Test @MainActor func pauseFocusFreezesElapsedAndLeavesBreaksAlone() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let task = try #require(store.createTask(title: "T"))
        let t0 = Date(timeIntervalSince1970: 100_000)
        store.timer.startFocus(taskID: task.id, mode: .flowmodoro, now: t0)
        store.timer.pauseFocus(now: t0.addingTimeInterval(600))
        #expect(store.timer.phase == .pausedFocus)
        #expect(store.timer.focusDuration(at: t0.addingTimeInterval(10_000)) == 600)

        store.timer.stop(now: t0.addingTimeInterval(600))
        store.timer.startSuggestedBreak(now: t0.addingTimeInterval(601))
        let before = store.timer.phase
        store.timer.pauseFocus(now: t0.addingTimeInterval(700))
        #expect(store.timer.phase == before)
    }

    @Test @MainActor func resetTodayHidesOnlyTodaysSessionsAndDiscardsRunningFocus() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let task = try #require(store.createTask(title: "T"))
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
        store.recordSession(id: UUID(), taskID: task.id, mode: .flowmodoro, startedAt: yesterday, endedAt: yesterday.addingTimeInterval(600), focusedDuration: 600, plannedDuration: nil, completed: true)
        let startToday = Calendar.current.startOfDay(for: .now).addingTimeInterval(1)
        store.recordSession(id: UUID(), taskID: task.id, mode: .flowmodoro, startedAt: startToday, endedAt: startToday.addingTimeInterval(900), focusedDuration: 900, plannedDuration: nil, completed: true)
        store.timer.startFocus(taskID: task.id, mode: .flowmodoro)
        #expect(store.todayTotal == 900)

        store.resetToday()
        #expect(store.todayTotal == 0)
        #expect(store.sessionValues.count == 1)
        #expect(store.sessionValues.first?.focusedDuration == 600)
        #expect(store.timer.phase == .idle)
    }

    @Test @MainActor func deleteSessionHidesOnlyThatSession() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let task = try #require(store.createTask(title: "T"))
        let start = Calendar.current.startOfDay(for: .now).addingTimeInterval(1)
        store.recordSession(id: UUID(), taskID: task.id, mode: .flowmodoro, startedAt: start, endedAt: start.addingTimeInterval(600), focusedDuration: 600, plannedDuration: nil, completed: true)
        store.recordSession(id: UUID(), taskID: task.id, mode: .flowmodoro, startedAt: start.addingTimeInterval(1_000), endedAt: start.addingTimeInterval(1_900), focusedDuration: 900, plannedDuration: nil, completed: true)
        let doomed = try #require(store.sessions.first { $0.focusedDuration == 600 })
        store.deleteSession(doomed)
        #expect(store.sessionValues.count == 1)
        #expect(store.todayTotal == 900)
    }

    @Test @MainActor func deleteIsBlockedWhileTimerOwnsTask() throws {
        let (defaults, cleanup) = scratchDefaults()
        defer { cleanup() }
        let store = AppStore(modelContainer: try inMemoryContainer(), defaults: defaults)
        let domain = try #require(store.createTask(title: "Domain"))
        let sub = try #require(store.createTask(title: "Sub", parentID: domain.id))
        store.timer.startFocus(taskID: sub.id, mode: .flowmodoro)
        #expect(!store.canDelete(sub))
        #expect(!store.canDelete(domain))
        store.deleteTask(domain)
        #expect(store.tasks.contains { $0.id == domain.id })
    }

    @Test func heatmapMonthLabelsMarkEachMonthStart() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let cells = HeatmapCell.pastYear([:], calendar: calendar, now: now)
        let weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        let labelled = weeks.compactMap { HeatmapCell.monthLabel(for: $0, calendar: calendar) }
        let firsts = cells.filter { calendar.component(.day, from: $0.date) == 1 }.count
        #expect(labelled.count == firsts)
        #expect(labelled.allSatisfy { calendar.shortMonthSymbols.contains($0) })
    }

    private func inMemoryContainer() throws -> ModelContainer {
        try ModelContainer(
            for: FocusTask.self, FocusSessionRecord.self, AppSettingsRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    /// A UserDefaults suite for one test, named after the test rather than a
    /// fresh UUID: macOS writes an empty .plist into the app's container for
    /// every suite ever used (asynchronously, so deleting it races cfprefsd),
    /// and UUID names piled up 120+ of them. Stable names cap it at one small
    /// file per test. Emptied before use too, so a crashed run can't leak
    /// state into the next one.
    private func scratchDefaults(_ name: String = #function) -> (UserDefaults, cleanup: () -> Void) {
        let suite = "flowmodo.tests." + name.replacingOccurrences(of: "()", with: "")
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (defaults, { defaults.removePersistentDomain(forName: suite) })
    }

    private func makeSession(duration: TimeInterval, startedAt: Date, taskID: UUID? = nil, interrupted: Bool = false) -> FocusSessionValue {
        let record = FocusSessionRecord(taskID: taskID, mode: .flowmodoro, startedAt: startedAt, endedAt: startedAt.addingTimeInterval(duration), focusedDuration: duration, plannedDuration: nil, completed: !interrupted, interrupted: interrupted)
        return FocusSessionValue(record)
    }
}
