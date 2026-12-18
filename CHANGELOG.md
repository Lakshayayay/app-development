# Changelog

All notable changes to Flowmodora are documented here.

## [Unreleased]

### Added

- The popover grows out of the menu-bar icon with Liquid Glass and goes back
  into it; a second click on the icon or a click elsewhere closes it.
- Developer notes (`docs/DEVELOPER_NOTES.md`) and a list of later ideas
  (`docs/IDEAS.md`).
- Ocean, Forest and Rose themes beside Purple, Coffee and Graphite.
- Clear / Frosted / Solid glass, with windows that show the desktop through.
- Theme preview cards in Settings and a Theme submenu in the popover.
- Motion for timer phase changes, task selection, the Statistics window and
  History deletes.

### Changed

- One accent color per theme: breaks, Pomodoro, charts and the streak follow
  the selected theme.
- Menu-bar label is an icon and a time of one fixed width; a cup means break.
- The popover keeps its size from focus to break: the Break Ready card and
  illustration and the old animation inside the popover are gone.
- Popover, Statistics and History follow the Figma layouts more closely:
  bordered cards, one card per day in History, a visible dial glow.
- Source files are grouped by screen; documentation and screenshots trimmed to
  what is current (earlier screenshots remain in git history).

### Fixed

- Pressing Stop in the popover froze the app, so "Break ready" never showed.
  The session itself was saved.
- A square grey shadow showed around the popover's curved edge on light
  backgrounds. It has no shadow now, only a thin outline in the theme's color.
- The popover opened in different places: it now uses its own menu-bar item
  and opens centred under the icon, instead of `MenuBarExtra`.
- The timer ring redrew the popover non-stop, even after closing it (about 15%
  of a CPU core in a test window, 2% after the fix).
- History, Statistics and Settings turned flat grey when unfocused.
- The timer's progress arc was drawn wider than its track.
- The Today ring showed "1m" with nothing focused.
- The Purple illustrations had an opaque grey background.
- Running the tests could open the real database and timer.

## [2.0.0] — 2026-11-07

### Added

- Break-over alarm: the native Glass chime repeats for 10 seconds when a
  break ends, until the menu-bar item is clicked (or the timeout passes).
  It respects the Sounds setting.
- Menu bar `BREAK 4:32` state, with `BREAK` while the focus clock is hidden.
- Automatic focus pause on sleep or screen lock (74b3517).
- Reset Today from the footer’s right-click menu (74b3517).
- Grouped History with daily totals, start/end times, and per-session delete
  (74b3517).

### Changed

- Footer Today and overflow controls are 20% larger with larger hit targets.
- Historical screenshots are organized into `docs/journey/v1` and
  `docs/journey/v0-early`.

### Fixed

- Task deletion confirms inline so the popover stays open (74f3b96).
- Inline deletion confirmation text has a larger, more readable treatment
  (4d0013c).

### Removed

- The ambiguous break coffee icon in the menu bar.
- Stale documentation for removed sync code and a stale App Group/file-access
  configuration note.

## [1.0.0] — 2026-10-01

Flowmodoro + Pomodoro modes, Liquid Glass popover, task list with timeable
subtasks, Reset Time, statistics (streak, 52-week heatmap, charts), hideable
menu-bar timer, break-over bell, automatic JSON backups with restore, delete
tasks (kept in history), and local-only operation (sync removed 2026-09-18).
