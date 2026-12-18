# Flowmodora architecture

One consolidated technical reference (merged 2026-09-17 from six previously
separate files — architecture, data model, timer engine, sync, testing, and
performance — to keep documentation to a handful of files worth actually
reading). For product-level status and principles, see `STATUS.md` in this
same folder.

```text
Status item + popover / SwiftUI windows
              ↓ commands
AppStore (main-actor application state)
       ↙              ↓               ↘
TimerEngine      SwiftData        system services
 timestamp math  local authority  notifications/login item
              ↓
       StatisticsEngine
       pure local derivation
```

The app's primary surface is a popover under our own menu-bar item; History, Statistics
and Settings are separate `Window` scenes opened from it. `AppStore` uses the `@Observable` macro to own durable
model access and translate user actions into domain operations. `TimerEngine`
(also `@Observable`) owns all timer transitions and never depends on a view.
`StatisticsEngine` is a pure calculator over copied session values, so
analytics remain available offline and never mutate persistence.

SwiftData models are deliberately small:

- `FocusTask` — lightweight task title and completion state.
- `FocusSessionRecord` — one logical focus session, including actual focused
  duration.
- `AppSettingsRecord` — user preferences and defaults.

Timer runtime state is a Codable `TimerSnapshot` in `UserDefaults`. This is
not a second database: it is the small durable recovery record needed to
reconstruct an in-progress timer after the process or popover disappears.
Completed sessions remain authoritative in SwiftData.

All application state is main-actor isolated. The timer does not use a
decrementing counter; displayed values are always derived from persisted
timestamps and pause-adjusted values.

The app is marked `LSUIElement` so it behaves as a menu-bar utility instead
of occupying the Dock.

## Source layout

Everything lives in `flowmodoro/flowmodoro/`. The Xcode project uses
folder-synced groups, so a new file needs no project-file edit.

```text
flowmodoroApp.swift   app delegate + History, Statistics, Settings scenes
Core/                 store, timer engine, models, statistics, backup, services
DesignSystem/         theme palettes and scene styling, motion, card, artwork
Features/
  MenuBar/            status item, popover panel, label and right-click menu
  Popover/            header and task list, timer ring, Pomodoro plan card
  History/
  Statistics/         screen, heatmap, charts
  Settings/           settings form and theme picker
Debug/                preview mode (Debug builds only)
```

How the app looks and moves is in [`DESIGN.md`](DESIGN.md).

## Data model

### FocusTask
`id`, `title`, completion timestamps, update timestamp, and optional
soft-delete timestamp. There are intentionally no tags, projects, notes, due
dates, or external IDs in v1.

Two more fields support one level of subtasks: `parentID` (set = this row is
a subtask of that row; a subtask's own `parentID` is never followed further —
see docs/STATUS.md's Product principles) and `timeResetAt` (see "Reset Time"
in the Decisions log below). Both are `nil` by default, so existing rows
need no migration.

### FocusSessionRecord
One logical focus interval. Paused time is excluded from `focusedDuration`.
`modeRawValue` stores the stable Codable form of `FocusMode`. The session
UUID is created before local recording so recording is idempotent.

### AppSettingsRecord
Stores user preferences only; it never contains authentication secrets.

### Migration strategy
Future schema changes should add a new SwiftData model version and
`SchemaMigrationPlan`, preserving existing UUIDs and timestamps. Do not
silently change the meaning of `focusedDuration` or the calendar attribution
rule. New `@Model`/settings properties need an inline default (not just in
`init`) so SwiftData's lightweight migration can fill them in for rows that
already exist on disk.

## Timer engine

### State transitions
```text
idle → focus → pausedFocus → focus
breakTimer → pausedBreak → breakTimer
focus → suggestedBreak → breakTimer → idle
focus → breakTimer                 (automatic Flowmodora break)
focus → breakTimer → focus         (Pomodoro auto-start, plan permitting)
focus/pausedFocus → idle           (stop or skip)
```

Flowmodora uses `accumulatedFocus + (now - focusResumedAt)` while running.
Stopping calculates `duration / flowBreakRatio`. Pomodoro uses a target end
date for work and breaks; pausing moves the remaining interval into
`remainingWhenPaused` and resume reconstructs a new target end date. Pressing
Start freezes the current Pomodoro settings into `TimerSnapshot.pomodoroPlan`
(clamped to sane ranges) so a mid-run Settings edit can't change a cycle
already in progress; `roundsCompleted` ends a run after the configured round
count (0 = until stopped) and is cleared whenever a fresh manual Start
begins, but preserved across an auto-continued round.

`TimerEngine` owns one shared 1 Hz clock (`now`, driven by `updateTicking()`,
called from `persist()` and at `init`) that ticks only while
`phase == .focus || .breakTimer` — every ticking display (menu-bar label,
task row, timer ring) reads it instead of running its own loop or
`TimelineView`. `AppStore` doesn't poll separately. On relaunch, or after
sleep/wake, the engine decodes `TimerSnapshot` and the first `refresh()`
immediately catches up any countdown that ended while the app wasn't
visible — including ending a run cleanly (not fabricating a backdated focus
interval) if a break's end is noticed more than `autoContinueGrace` (120s)
late, since that almost certainly means the Mac was asleep. A completed
focus session is written once using its UUID; recording is idempotent if a
completion event is repeated.

`stop` records a completed local session before changing the visible state.
`skip` records any non-zero abandoned work as interrupted; it's still real
focused time and counts in Statistics identically to a completed session
(see Decisions log). Breaks are ephemeral and are not stored as focus
sessions.

## Sync (removed)

The app is local-only. An optional Supabase sync layer (email-OTP auth,
outbox drain, RLS schema) was built and later removed: SwiftData on disk is
the single store and nothing touches the network.

## Backups

`Core/Backup.swift`. SwiftData stays the single source of truth; a backup
is a copy of it, never a second store the app reads from.

- **Format.** `BackupFile`: a `version`, `exportedAt`, and plain Codable
  copies of every `FocusTask` (deleted ones included, so their sessions keep
  a title), every live `FocusSessionRecord`, and the settings
  (all but Launch at Login, which belongs to each Mac). Pretty-printed with
  sorted keys; dates are ISO 8601 with milliseconds. Fields added later must
  be Optional so older files still decode — the `TimerSnapshot` rule.
- **Where.** One file per day, `Flowmodora-YYYY-MM-DD.json`, in a folder the
  user picks in Settings (iCloud Drive suggested, so it survives a reset of
  the Mac). The app is sandboxed (`ENABLE_USER_SELECTED_FILES = readwrite`),
  so a security-scoped bookmark in `UserDefaults` keeps access across
  launches. The newest 14 files are kept; pruning only ever touches files
  matching that exact name pattern.
- **When.** `AppStore.save()` is the one choke point every change goes
  through, so it schedules a backup there: one `DispatchQueue.main.async`
  write, after the click has rendered, with a pending flag that folds every
  save from one event into a single write. No timer, no polling. No folder
  chosen = no-op. An automatic backup that fails shows in Settings rather
  than interrupting focus.
- **Restore.** Refused while a timer is running. Deletes every task and
  session (saved on its own, so re-inserted IDs can't collide with rows
  pending deletion), inserts the file's rows with their original IDs, applies
  its settings, reloads. If any step fails it rolls back and holds automatic
  backups until a restore succeeds, so a half-restored store can't overwrite
  a good backup file.
- **Isolation.** `AppStore(modelContainer:defaults:)` takes its defaults
  explicitly (timer snapshot + backup folder live there). Tests and
  `-demoData` pass their own suite, so they can never write fake data into
  the real backup folder or touch the real running timer.

## Testing

Unit tests cover timer mathematics and statistics without a network or a
real clock dependency — the production timer accepts explicit `Date` values
on its transition methods, making sleep/wake reconstruction testable. UI
tests should exercise: launch → create/select task → start → pause →
resume → stop; Flowmodora stop → calculated break → start break; Pomodoro
work → break → next work (including a rounds-limited run ending cleanly);
history/statistics windows from the popover.

Failure-oriented manual checks should include denied notification
permission, failed login-item registration, process relaunch with a running snapshot, and a countdown target that passed while
the popover was closed or the Mac was asleep.

Run: `xcodebuild test -project flowmodoro/flowmodoro.xcodeproj -scheme
flowmodoro -destination 'platform=macOS' -only-testing:flowmodoroTests`

The tests are hosted inside the app, so `DemoData.isActive` is also true under
XCTest: a test run never opens the real database or resumes the real timer.

### Checking the UI

Debug builds have a
preview mode (`Debug/PreviewMode.swift`) that opens the popover content and
the three windows as ordinary windows, saves a picture of each and quits. It
needs no Screen Recording permission.

It only runs in a build with a `.preview` bundle ID, so it gets its own
sandbox and can't change the installed app's preferences. Every argument needs
a value (macOS reads them in pairs):

```sh
xcodebuild build -project flowmodoro/flowmodoro.xcodeproj -scheme flowmodoro \
  -derivedDataPath .derivedData PRODUCT_BUNDLE_IDENTIFIER=lakshayorg.flowmodoro.preview
.derivedData/Build/Products/Debug/Flowmodora.app/Contents/MacOS/Flowmodora \
  -demoData -preview -shots "purple/frosted/light/focus;coffee/clear/dark/break" \
  -only popover,settings
```

A shot is `theme/glass/appearance/phase`, with phase one of `idle`, `pomodoro`,
`focus`, `suggested`, `break`, `empty`. Add `-backdrop YES` to put a test
wallpaper behind each window and judge the glass. The pictures land in
`~/Library/Containers/lakshayorg.flowmodoro.preview/Data/tmp/preview/`. A
window that loses focus mid-capture draws its buttons grey: retake it.

To open the real popover without clicking, a `-demoData` run also takes
`-perf open` (starts a focus timer and shows the popover) or `-perf closed`
(timer only). A click anywhere else closes the popover, as usual.

`-perf stop -rounds 50` takes the open popover through every timer phase,
pressing Tab during each change, and prints `done`. If the app freezes, `done`
never comes. Run it after changing the popover's buttons or its panel.

## Performance

A Debug-only `-demoData` launch flag (`Core/DemoData.swift`) runs the app on
an in-memory store seeded with 3 years of Pomodoro sessions across 5 tasks,
for measuring Statistics-screen cost at a realistic history size without
touching the real database.

Method: `open -n Flowmodora.app --args -demoData`, then `top -l 61 -s 1
-stats pid,cpu,idlew -pid $PID`, averaged over 60 samples (1/s). Only one
instance of the app runs at a time — hotkeys and the status item collide
otherwise.

| Scenario | Metric | Value |
|---|---|---|
| S1 idle, closed | CPU % / idle wakeups/s | 0.1% / 0.0 |
| S2 running, closed | CPU % | 1.7% |
| S3 running, open, no pointer | CPU % | 2.3% |
| S3b open and being used | CPU % median / peak | 27% / 59% |
| Installed Release build at rest | CPU % / memory / wakeups/s | 0.0% / 20 MB / 0 |
| S4 stats hover sweep | body updates (Heatmap/Progress) / hitches | not measured¹ |

S2 and S3 were measured 2026-12-18 on the own-panel popover: Debug build with
`SWIFT_OPTIMIZATION_LEVEL=-O`, `-demoData YES -perf closed|open`, 30 samples,
two displays attached. S3b is from 48 s of real clicking and typing on the
same build (1 s samples); the installed figure is a 30 s sample after launch.

¹ S4 needs a pointer moving over the charts by hand.

### Cost by version

Measured 2026-12-16 on an 8 GB Mac: Release optimisation, three years of demo
data, 30 s samples, one instance. CPU is a share of one core. Original is v2.0
(`d887637`), "first Figma pass" is `9fa292a`. The popover was hosted in a test
window, since a script can't open the menu-bar one.

| Situation | Original | First Figma pass | Now |
|---|---|---|---|
| Idle | 0.0%, 28 MB | 0.3%, 28 MB | 0.0%, 28 MB |
| Timer running, popover never opened | 1.5%, 30 MB | 2.2%, 29 MB | 1.8%, 29 MB |
| Timer running, popover open | 14.9%, 39 MB | 21.8%, 49 MB | 2.2%, 40 MB |
| Timer running, popover closed again | 15.1%, 40 MB | 15.5%, 40 MB | 2.2%, 40 MB |
| Statistics open | 18.1%, 88 MB | 3.1%, 62 MB | 2.0%, 61 MB |

The glass blur is drawn by macOS (WindowServer), whose readings were too noisy
from other activity to attribute to this app.

The old `MenuBarExtra` popover read 6-31% of a core in use, which the stand-in
window did not show. It was not measured again under the conditions above.

## Decisions log

Append a new entry here whenever a non-obvious technical call is made.

### Our own status item and popover, not MenuBarExtra
- Decision: `StatusItemController` owns an `NSStatusItem` and a borderless,
  non-activating `NSPanel` hosting `PopoverView`; History, Statistics and
  Settings stay `Window` scenes. The popover is centred under the item and
  moved only as far as needed to stay 8 pt inside the screen, 6 pt below the
  menu bar.
- Reason: `MenuBarExtra` places its window itself and has no setting for it.
  When the 396 pt popover didn't fit to the right of the item, macOS lined up
  the other edge and the popover jumped about 319 pt.
- The panel is as tall as the screen and clear below the content, so SwiftUI
  animates the popover's height (glass included) without resizing a window.
  It has no shadow: the panel is no wider than the popover, so the glass's own
  shadow ended in a straight-edged box. The glass is clipped to its shape, and
  a thin outline in the theme's border color replaces the glass's.
- Opening and closing: the content stays put while one glass shape, and the
  mask over the content, grow from a pill under the item. `glassEffectID`
  morphing was tried first and showed the content at full size at once.
- The content only fades while the glass grows. Scaling it too cached a new
  set of glyph bitmaps at every size in between: memory rose about 1 MB per
  open (53 to 97 MB over 40 opens, flat at 40 MB without it).
- The item opens on mouse down, like the system's menu-bar items. From press
  to the first frame: about 40 ms, about 210 ms for the first open after
  launch.
- The hosting view is a subview of a plain `NSView`, never the panel's content
  view. As the content view, SwiftUI resizes the window to follow animations
  from inside layout and AppKit throws (`updateAnimatedWindowSize`);
  `sizingOptions = []` doesn't stop it.
- **Freeze on Stop (fixed 2026-12-19).** SwiftUI never finishes building the
  Tab order (`FocusBridge.updateDefaultKeyViewLoop`) when one animation both
  removes a button and adds another. Two things prevent it, and both are
  needed:
  - `autorecalculatesKeyViewLoop = true` on the panel. SwiftUI sets it only
    when its view is the content view. Without it the Tab order is rebuilt
    inside layout on every change, so Stop froze the app each time.
  - The timer buttons are identified by position, so a phase change only adds
    or only removes buttons. Without it, pressing Tab during the animation
    still froze.
  Check with `-perf stop` ("Checking the UI") after touching either.
- The SwiftUI view is built on each open and released after closing, so nothing
  in it runs while closed. A new-task field or the Completed section starts
  closed each time.
- Consequences: an `AppDelegate` creates the item after launch, and returns
  false from `applicationShouldTerminateAfterLastWindowClosed`, or closing
  History would quit the app. `openWindow` still works from the hosted view.
- Source: Apple `MenuBarExtraStyle`, `NSStatusItem` and `NSPanel` docs.

### SwiftData as local authority
- Decision: `ModelContainer` + explicit `@Model` types for tasks, sessions,
  settings.
- Reason: local-first persistence and schema evolution beat a remote-first
  client database.
- Alternative: Core Data or a third-party SQLite wrapper.

### Timestamp-derived timer
- Decision: a Codable recovery snapshot of dates/pause-adjusted
  durations/countdown targets; derive display values from `Date`.
- Reason: sleep/wake, process suspension, and closed popovers must not lose
  elapsed time.
- Alternative: increment/decrement a counter from a repeating timer.

### Notifications
- Decision: `UNTimeIntervalNotificationTrigger` at actual target times; the
  local timer stays authoritative regardless of delivery. Break completion
  uses the injected `SoundService` alarm rather than a notification sound,
  avoiding a duplicate ding.
- Reason: notification delivery can be delayed or denied without affecting
  focus data.

### Launch at Login
- Decision: query/mutate `SMAppService.mainApp` rather than a fake boolean.
- Reason: the UI should reflect actual system registration.

### Backups are a JSON file in a folder the user picks
- Decision: automatic, daily-rotated JSON backups written to a user-chosen
  folder (see "Backups" above), restored from Settings.
- Reason: the data lived only on the laptop's internal disk with no Time
  Machine configured, so resetting the Mac would lose everything. A file in
  iCloud Drive survives that with no account, no server and no network code,
  so the app stays local-first. Readable JSON also diffs cleanly if the
  folder is ever kept in a (separate, private) git repo.
- Alternatives: re-adding Supabase (removed on purpose; brings back sign-in,
  network dependency and conflicts, and free projects pause when idle) or
  SwiftData + CloudKit (true multi-Mac sync, but needs a paid developer team
  and dropping `@Attribute(.unique)` from all three models) — the natural
  upgrade if live sync is ever wanted.

### Delete hides a task, never its sessions
- Decision: right-click → "Delete Task" / "Delete Subtask" (after a
  confirmation) sets `FocusTask.deletedAt` on the task and, for a domain,
  all its subtasks. Sessions are never touched. Delete is disabled while the
  running or paused timer (focus or break) belongs to that task.
- Reason: same principle as Reset Time below — a session is a durable fact
  of when focus happened, so History, Statistics, Today and the streak keep
  counting it. `AppStore` builds `taskTitles` and `parentOf` from *all* task
  rows (`allTasks`), so a deleted task's sessions keep their title and stay
  folded under their domain; only `tasks`/`subtasks` (the visible list) skip
  deleted rows. If the deleted task was selected, selection falls back to its
  domain (nil for a domain), like completing it does.
- Consequence: backups now carry `deletedAt` (Optional, so older files
  decode) so titles still resolve after a restore. No UI to undelete.
- The confirmation is an inline strip under the row, not a
  `.confirmationDialog`: a dialog is its own window, and the popover
  panel closes as soon as another window takes focus, so the popover
  vanished behind it. Anything modal shown from the popover has the same
  problem.

### Focus pauses on sleep and screen lock
- Decision: `AppStore` pauses a running *focus* timer on
  `NSWorkspace.willSleepNotification` and the distributed
  `com.apple.screenIsLocked` notification (`TimerEngine.pauseFocus`). Breaks
  keep counting. On wake the user sees the timer paused and taps Resume/Stop.
- Reason: focus time is `now - resumedAt`, so a closed lid used to log hours
  of fake focus. Limit: a sudden power loss sends no notice.

### Reset Today hides today's sessions
- Decision: right-clicking the footer's "Today …" → "Reset Today…" (inline
  confirmation) soft-deletes (`deletedAt`) every session that started today
  and discards a running/paused focus. It is the one place sessions are
  hidden on purpose: for time that never really happened (e.g. a Mac left
  asleep). Hidden sessions drop out of the next backup (backups carry live
  sessions only). Older days, and per-task Reset Time, are unaffected.
  History groups sessions by day and its trash button / "Delete Session…"
  context menu uses the same `deletedAt` soft delete for a single session
  (`AppStore.deleteSession`), behind a `.confirmationDialog` (fine there:
  History is its own window, not the popover).

### Reset Time hides sessions, never deletes them
- Decision: right-clicking a task's row and choosing "Reset Time" sets
  `FocusTask.timeResetAt = .now`; `StatisticsEngine.taskTotals` then only
  sums sessions started at or after that date for that row.
- Reason: a session is a durable fact of when focus actually happened (see
  "Focus data reflects what actually happened" in docs/STATUS.md); History,
  Statistics, the streak, and the daily-goal total must keep reflecting it.
  Reset only changes what one row's own counter displays.
- Consequence: each task's (or subtask's) reset is independent — resetting
  a subtask never changes its domain's total, and resetting a domain never
  clears its subtasks, because `taskTotals` re-sums from the underlying
  sessions per owner rather than mutating a stored total.

### One shared curve, one shared animation call, one shared clip — for every dropdown
- Decision (`DesignSystem/Motion.swift`): every dropdown in the
  popover — subtask checklists, the Completed section, both new-task
  fields, and the Pomodoro plan card, which is the reference for how this
  should feel — shares three things: `Animation.expandCollapse`
  (`.smooth(duration: 0.34)`, no bounce), the `withExpandCollapse { }`
  helper that toggles a dropdown's `@State` inside one explicit
  `withAnimation`, and `.dropdownClip()` on the container that's actually
  growing or shrinking (paired with a plain `.opacity` transition on its
  content).
- Reason a first attempt at "one shared curve" still looked wrong: giving
  every site the same `Animation`/`AnyTransition` pair wasn't enough,
  because each site still triggered its state change with a bare
  `isExpanded.toggle()` and put `.animation(value:)` only on the
  dropdown's own subview. That covers the dropdown fading in or out, but
  not the rows below it, the chevron, or the popover's own height — those
  jump straight to their new layout while the dropdown is still fading,
  which reads as the text "floating" above its final position, worse on
  close than on open. `withExpandCollapse` moves everything affected by
  the toggle in one animation instead. `.dropdownClip()` matters for the
  same reason the Pomodoro card already felt right without asking for
  it: its content sits on a visible tile that grows, so it's naturally
  uncovered/covered by a moving edge. `.dropdownClip()` gives every other
  dropdown that same moving edge instead of a `.clipped()` around content
  that's already full-size the instant it exists.
- Consequence: the "Completed (n)" section still isn't SwiftUI's native
  `DisclosureGroup` (which owns its own animation and can't be driven by
  `withExpandCollapse`) — it's a plain `Button` + chevron + conditional
  `VStack`, the same pattern the subtask checklist uses. `reduceMotion`
  environment reads were removed from the individual dropdown views
  (`PomodoroConfigCard`, `TaskGroup`, `FlowmodoraPopover`'s task section)
  since `withExpandCollapse` checks `NSWorkspace.accessibilityDisplayShouldReduceMotion`
  once, centrally, instead of every call site checking its own copy.

### Calendar attribution
- Decision: group a session by the local calendar day it started on.
- Reason: deterministic across midnight, preserves the complete duration.

### Interrupted sessions count toward statistics
- Decision: `StatisticsEngine` includes interrupted (skipped) sessions in
  every total, daily grouping, and per-task breakdown.
- Reason: `TimerEngine.skip()` persists the real elapsed `focusedDuration`,
  and History already shows it unfiltered — excluding the same rows from
  Statistics made two screens disagree about how much focus actually
  happened. The product principle (see `STATUS.md`) is that focus data
  reflects what actually happened, not what the user intended.

### One shared clock instead of per-view polling
- Decision: `TimerEngine` owns one `Task` (`updateTicking()`) ticking once a
  second only while `phase == .focus || .breakTimer`; every ticking display
  reads `TimerEngine.now` instead of its own loop/`TimelineView`.
- Reason: replaced three duplicate per-second UI loops plus a `TimelineView`
  that kept ticking through idle/paused states — a straight regression from
  earlier visual iteration. One wake source of truth instead of four.

### Fixed notification identifier instead of a fresh UUID per schedule
- Decision: one fixed identifier (`"flowmodo.interval"`) for every
  interval-completion notification; cancellation is a plain synchronous
  `removePendingNotificationRequests`. `persist()` cancels whenever
  `countdownEnd` becomes nil.
- Reason: a fresh UUID per schedule left pause/stop unable to cancel their
  own pending notification, and resuming scheduled a second one — both
  eventually fired.

### Status-item clicks
- Decision: the item's button reports both mouse-ups: a left click toggles the
  popover, a right or control click pops a plain `NSMenu` built from current
  state. Either click acknowledges a ringing break alarm.
- Closing: a click in another app, the panel losing key focus, Escape, or a
  second click on the item. An alert (a sheet on the panel) keeps it open.
- macOS 27 draws the whole menu bar itself, so a click on our own item also
  reaches the global "clicked elsewhere" monitor, about 40 ms before the
  button's action. That action skips toggling when the popover was dismissed
  under 0.3 s ago, once; without this the second click reopened the popover.
- Trade-off: `NSMenuItem` target/action needs an `NSObject` target, hence the
  small closure-to-selector bridge (`CocoaAction`).

### Streak and heatmap derived from cached daily totals
- Decision: `AppStore.reload()` computes `sessionValues`, `taskTitles`,
  `dailyTotals`, `taskTotals`, `streak` once per write and caches them;
  every stats view reads only the cached values, never re-filtering
  `sessions` itself. A day "counts" toward the streak once its total meets
  `dailyFocusGoal` (default 30 min); the current streak counts consecutive
  counting days ending today, and today's in-progress total doesn't break it.
  `reload()` splits into `reloadTasks()` (tasks + `taskTitles`) and
  `reloadSessions()` (sessions + aggregates); `recordSession` skips both
  fetches and updates `sessions`/`sessionValues`/aggregates in memory from
  the record it just inserted or mutated, since it already holds the exact
  data a re-fetch would produce.
- Reason: `StatisticsView` previously re-derived everything from full
  history on every render (~6 full passes) — deriving once in `reload()`
  keeps every stats screen O(1) to render. Splitting `reload()` and
  updating `recordSession` in memory keeps the Stop/complete-task click
  path off the full-history SwiftData fetch entirely.

### Pomodoro plan frozen at Start; no auto-continue after a late break
- Decision: pressing Start copies the Pomodoro settings into
  `TimerSnapshot.pomodoroPlan` (clamped to sane ranges). Auto-continued
  rounds reuse it; `roundsCompleted` ends a run after the configured round
  count (0 = until stopped). A break end noticed more than
  `autoContinueGrace` (120s) late never auto-starts focus, and an
  auto-started focus begins when it's noticed, never backdated.
- Reason: reading Settings live let a mid-run edit change a cycle already
  running. Worse, after sleep the tick loop chained break → backdated focus
  → completion and recorded focus that never happened.
- Addendum: this also covers pressing Start from `.suggestedBreak` (skipping
  a suggested break when `autoStartBreak` is off) — that's a manual Start
  like any other, so the snapshot resets and `roundsCompleted` restarts at 0,
  consistent with "manual Start = fresh run" above.

### Sandbox file access for backups
- Decision: retain `com.apple.security.files.user-selected.read-write`.
- Reason: the Settings backup-folder picker stores a security-scoped bookmark
  and needs that entitlement across launches. The previous note claiming it
  had been dropped was stale.

### Break-over alarm (repeat ≤10 s, stop on acknowledge)
- Decision: a break end injects a repeated native Glass alarm through
  `TimerEngine.onBreakEnd`; it rings at 0, 1.5, … 9 seconds and stops at 10
  seconds, or earlier after a menu-bar click, global shortcut, Sounds-off,
  or replacement alarm.
- Reason: one break-end ding was easy to miss. Keeping the callback injected
  leaves the timer AppKit-free and testable without playing sound.
- Trade-off: volume is the app maximum but still follows the Mac's output
  volume and mute; the app never changes system volume. App Nap could delay
  the cadence, so it is monitored rather than pre-emptively held awake.

### Menu-bar BREAK label; hiding applies to focus only
- Decision: the always-structurally-stable status label shows `BREAK m:ss`,
  `BREAK`, or `BREAK READY` for every break phase; hide-timer only replaces
  a focus clock with the existing steaming-cup symbol.
- Reason: the old coffee icon made a break visually indistinguishable from a
  hidden focus timer.
- Trade-off: both image and text children remain in the `HStack` (with the
  unused image transparent) because conditional status-item view structure
  previously caused an `NSStatusItem` Auto Layout CPU hang.

### Theme, glass and appearance are applied once per scene
- Decision: every scene root goes through `.flowScene(store)`
  (`DesignSystem/FlowTheme.swift`), which puts one `FlowThemePalette` in the
  environment. Glass changes the palette's card opacity and the tint over the
  blur, so no view knows which glass level is set.
- Reason: the previous build painted an 88% solid color over the system glass
  (100% in the other windows), so the app read as an opaque block.
- Theme and glass are local preferences in `UserDefaults`, deliberately not
  part of backups.

### One highlight for the selected task
- Decision: the selected row reports its bounds through a preference
  (`SelectionBounds`) and the list draws a single highlight behind all rows.
- Reason: a highlight inside each row is clipped by that row's dropdown clip,
  so it could only blink from row to row, never slide.

### The dial is drawn in code
- Decision: track and progress arc are two circles sharing one diameter; only
  the tick marks are artwork.
- Reason: with the track as a separate image the arc was 6 pt wider than it,
  which showed as a second ring.

### No animation between timer ticks
- Decision: the ring jumps once a second; only phase changes spring.
- Reason: a 1 s linear animation redrew the popover at full frame rate the
  whole time a timer ran, including after the popover was closed (about 15% of
  a core), to move the arc by less than half a point.

### Menu-bar label is one fixed-width template image
- Decision: `MenuBarLabel` draws icon and time into an `NSImage`
  (`isTemplate`), with the same width in every state.
- Reason: the item stays put as the time changes, and the popover is centred
  from its width.
- Limit: past an hour the time slot grows once to fit `h:mm:ss`, and hiding
  the timer narrows the item to the icon.

### One accent color per theme
- Decision: `FlowThemePalette.accent` is used for every phase, the charts and
  the streak.
- Reason: separate Pomodoro, break and streak colors read as off-theme.
