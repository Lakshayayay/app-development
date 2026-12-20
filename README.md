# Flowmodora

<p align="center">
  <img src="flowmodoro/flowmodoro/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png" width="128" alt="Flowmodora app icon"/>
</p>

<p align="center"><strong>Focus lives in the corner.</strong><br/>A menu-bar timer for macOS 26 and later.</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=apple&logoColor=white" alt="macOS 26 or later"/>
  <img src="https://img.shields.io/badge/SwiftUI-native-FA7343?logo=swift&logoColor=white" alt="Native SwiftUI"/>
  <img src="https://img.shields.io/badge/local--first-private-2D7D46" alt="Local first"/>
  <img src="https://img.shields.io/badge/account-none-59636E" alt="No account"/>
</p>

<p align="center">
  <img src="docs/images/marketing/flowmodora-laptop.webp" width="960" alt="Flowmodora's active focus popover in the upper right corner of a silver laptop display"/>
</p>

Flowmodora keeps time while you work. Pick a task, start a session, and
review where your focus time went. Everything runs locally on your Mac.

| Mode | How it works |
| --- | --- |
| **Flowmodoro** | Count up until you reach a natural stopping point. By default, every five minutes of focus suggests one minute of rest. |
| **Pomodoro** | Count down a fixed work interval. Set your own work, short and long breaks, and round limit. |

Start with the [quick tour](#a-quick-tour), or [build it yourself](#build-it-yourself).

The laptop image is a product mockup with an actual Flowmodora screenshot.
See the [marketing assets](docs/images/marketing/) for the alternate view
and social image.

## Latest

- **A popover that grows from the icon** — Liquid Glass, centred under the
  menu-bar item wherever it sits.
- **Six themes** — Purple, Coffee, Graphite, Ocean, Forest and Rose, in light
  and dark, picked from preview cards in Settings.
- **Adjustable glass** — Clear, Frosted or Solid. Your wallpaper shows through,
  and Reduce Transparency is respected.
- **Smoother motion** — the ring glides between states, the selection slides
  from task to task, and Statistics assembles as it opens.

Release by release: [CHANGELOG.md](CHANGELOG.md).

## What it is

Most timer apps want to be the center of attention: a big window, a loud
UI, something you have to switch to and stare at. Flowmodora is the
opposite. It sits in your menu bar, out of the way, and just keeps time
while you get on with your work. Click it, pick a task, hit play, and go
back to what you were doing. The timer keeps ticking in the corner of your
screen — a quiet companion instead of another thing demanding your
attention.

The idea borrows from two well-known ways of managing focus:

- **Pomodoro** — the classic technique. Work in fixed intervals (25
  minutes by default), take a short break, repeat, and take a longer break
  every few rounds.
- **Flowmodoro** — a gentler, more modern take built for deep work: you
  don't set a timer in advance, you just start working and let the clock
  count *up*. Whenever you naturally stop, your break is calculated from
  how long you actually focused (e.g. 1 minute of break for every 5 minutes
  worked). It respects the fact that focus doesn't always fit into neat
  25-minute boxes.

Flowmodora gives you both, side by side, and remembers what you were doing
even if you close the popover, sleep your laptop, or quit the app entirely
— your session picks up right where it left off.

It's also **local-first**: every task, session, and stat lives on your Mac.
No account, no sign-up, no internet connection required.

## A quick tour

Every picture is the real app with demo data.

**1. Click the menu bar icon.** Your tasks, the timer ring and today's total
appear right where you are. Pick a task, choose Flowmodoro or Pomodoro, and
press play.

<p align="center">
  <img src="docs/images/popover.png" width="340" alt="The popover: task list, idle timer ring and play button"/>
</p>

**2. Work.** Flowmodoro counts up, and the same time ticks on the task row and
in the menu bar. Right-click a task to add a checklist of timeable subtasks,
reset just that row's time, or delete it (your recorded hours stay).

<p align="center">
  <img src="docs/images/focus.png" width="340" alt="A running focus session with pause and stop buttons"/>
</p>

**3. Stop when you naturally stop.** Your break is worked out from how long you
actually focused. Start it, or dismiss it.

<p align="center">
  <img src="docs/images/break-ready.png" width="340" alt="Break ready: the earned break with start and dismiss buttons"/>
  <img src="docs/images/break.png" width="340" alt="A running break with pause and skip buttons"/>
</p>

**4. See where your hours went.** Today's ring, your streak, a year-long
heatmap, and charts by week, month, year or all time.

<p align="center">
  <img src="docs/images/statistics.png" width="640" alt="Statistics: today ring, streak, year heatmap and weekly chart"/>
</p>

**5. Make it yours.** Pick a theme, how see-through it is, and your timer
lengths. Point it at a folder (iCloud Drive works well) for automatic backups.

<p align="center">
  <img src="docs/images/settings.png" width="420" alt="Settings: theme cards, transparency and appearance"/>
</p>

<p align="center">
  <img src="docs/images/themes.png" width="700" alt="The popover in all six themes"/>
</p>

## Features

- **Two focus modes** — Pomodoro (fixed work/break intervals, configurable
  rounds) and Flowmodoro (count up, break scales with how long you worked).
- **A task list, right in the popover** — create tasks, pick one to focus
  on, check them off, and see today's and lifetime totals per task at a
  glance. Right-click a task to add a checklist of timeable subtasks under
  it, reset just that row's time, or delete it.
- **A live menu-bar clock** — the running timer is visible in your menu
  bar at all times, so you never have to open the app to check where you
  stand. A cup icon marks a break, and the label keeps one width, so the
  popover always opens in the same place.
  Right-click it for quick pause/resume/stop controls without opening the
  popover at all.
- **Survives everything** — quitting the app, sleeping your Mac, or just
  closing the popover doesn't lose your place. The timer is reconstructed
  from real timestamps, not a countdown that resets.
- **Real statistics** — today, this week, this month, this year, or all
  time, plus a per-task breakdown, a focus streak and a year-long heatmap,
  computed entirely on your device.
- **Gentle nudges** — optional notifications and sounds when an interval
  ends; the Glass chime repeats for up to 10 seconds at break end until you
  acknowledge it. Launch-at-login and notifications are in Settings.
- **Themes and glass** — six themes, three glass levels, and light, dark or
  system appearance.
- **Your data, your machine** — everything above works fully offline,
  and nothing ever leaves your Mac unless you choose a backup folder.
- **Automatic backups** — pick a folder once (iCloud Drive is suggested)
  and Flowmodora saves a readable JSON copy of your tasks, sessions and
  settings after every change, keeping the 14 most recent daily files. Restore it from
  Settings after a reset or on a new Mac.

## Under the hood

Flowmodora is a native macOS app, built with a deliberately small,
"boring on purpose" architecture — the kind of app that's easy to reason
about six months later.

```
Status item + popover / SwiftUI windows
              ↓ user actions
AppStore (@Observable, main-actor app state)
       ↙              ↓                ↘
TimerEngine      SwiftData          system services
(timestamp math)  (local database)   (notifications, login item)
              ↓
       StatisticsEngine
       (pure, local-only calculation)
```

**Platform & UI**
- **SwiftUI** views, hosted by a small amount of **AppKit** for the menu bar:
  an `NSStatusItem` and a glass panel, so the popover always opens centred
  under the icon and a right click shows a native menu.
- **Swift Charts** renders the statistics graphs.
- **Liquid Glass** (`.glassEffect`) on the controls, with identity-preserving
  transitions so buttons *morph* between states (play → pause → stop) instead
  of cross-fading, over translucent material behind the content.
- The app is `LSUIElement`, so it never touches the Dock — a true
  background utility.

**State & data**
- **SwiftData** is the single source of truth for tasks, sessions, and
  settings — three small, intentionally minimal models, no premature
  generality.
- The *running* timer is not SwiftData: it's a small `Codable` snapshot in
  `UserDefaults`, restored on launch. This means the running timer survives
  a force-quit or a crash, without ever treating a UI-recovery blob as if
  it were the real database.
- **No decrementing counters, anywhere.** Every timer value — the ring, the
  menu-bar text, a task's elapsed time — is derived live from real
  timestamps (`accumulatedFocus + (now - resumedAt)`). Waking a sleeping
  Mac or reopening the app after days away still shows the correct number
  immediately, because nothing was ever "counting" while the app wasn't
  running — it's recomputed from *when things actually happened*.
- One shared 1&nbsp;Hz clock (an async `Task` loop) drives every ticking
  view in the app, and — this is the detail that took real engineering
  effort — **it only exists while a timer is actually running**. The
  instant you pause or stop, the loop is cancelled outright. Measured cost
  while idle: effectively 0% CPU and near-zero wakeups, so leaving the app
  open all day costs you nothing.
- **`@Observable`** (the modern replacement for `ObservableObject`) is used
  throughout for state, so views only re-render the small slice of the
  screen that actually changed.

**Craft details**
- A real test suite (`flowmodoroTests`) that runs with zero network
  and zero notification permissions required —
  the timer's timestamp math and statistics calculations are validated in
  complete isolation from the outside world.
- Internal docs: [`ARCHITECTURE.md`](docs/ARCHITECTURE.md) (source layout and
  a running log of *why*), [`DESIGN.md`](docs/DESIGN.md) (themes, glass,
  motion, Figma sources) and [`STATUS.md`](docs/STATUS.md) (what's built and
  what's out of scope).

## Build it yourself

Open `flowmodoro/flowmodoro.xcodeproj` in Xcode and run the `flowmodoro`
scheme on macOS. No API keys or accounts are needed — it runs fully
offline out of the box.

For safe visual checks, build Debug and launch with `-demoData`; it uses an
in-memory store and a separate defaults suite. To photograph every screen, see
[Checking the UI](docs/ARCHITECTURE.md#checking-the-ui).

## How it started

The September 17 sketches are kept as history, not deleted:

<p align="center">
  <img src="docs/images/history/menu-bar.jpg" width="30%" alt="Early menu bar concept"/>
  <img src="docs/images/history/popover-timer.jpg" width="30%" alt="Early timer popover"/>
  <img src="docs/images/history/statistics.jpg" width="30%" alt="Early statistics concept"/>
</p>

## Changelog and roadmap

Not built yet: a widget,
a dedicated accessibility pass, Swift 6 strict concurrency migration, and real
UI-test automation for the menu-bar popover; [STATUS.md](docs/STATUS.md) has the
current boundaries. [DEVELOPER_NOTES.md](docs/DEVELOPER_NOTES.md) lists problems,
rules and open bugs; [IDEAS.md](docs/IDEAS.md) holds what may come later.
This repository has no license file yet; choose one before
distributing source or binaries.
