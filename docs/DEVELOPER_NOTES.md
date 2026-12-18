# Version 2 — developer notes

A short review sheet: where the app came from, what version 2 changed, what
went wrong, the rules that came out of it, and what is still open. As of
2026-12-18. Detail lives in [`ARCHITECTURE.md`](ARCHITECTURE.md) and
[`DESIGN.md`](DESIGN.md).

## Where it came from

| When (2026) | Step |
|---|---|
| 13 Sep | Start: plan, timer engine, Liquid Glass popover, Supabase sync |
| 14–17 Sep | Menu bar and idle CPU fixes, right-click menu, Pomodoro plan card |
| 18 Sep | Sync removed: local only |
| 1 Oct | **1.0**: subtasks, backups, delete tasks, heatmap |
| 7 Nov | **2.0**: pause on sleep, Reset Today, break alarm |
| 16 Dec | Six themes, adjustable glass, Figma layouts, lower CPU |
| 18 Dec | One accent per theme; own popover that grows from the icon |

The app still reports version 2.0. Changes after 7 Nov are listed under
"Unreleased" in [`CHANGELOG.md`](../CHANGELOG.md).

## What changed in the design

| Area | Now |
|---|---|
| Themes | Six, light and dark, one accent each |
| Glass | Clear / Frosted / Solid |
| Menu-bar label | Icon and time, one fixed width; a cup means break |
| Popover position | Centred under the icon, slides in only near a screen edge |
| Popover motion | A glass pill under the icon grows into the popover and back |
| Popover clicks | Icon opens and closes; click elsewhere or Escape closes; right click shows a menu |

Measurements and timings for Figma: [`DESIGN.md`](DESIGN.md), "Popover".

## Problems we hit, and how we solved them

| Problem | Cause | Fix |
|---|---|---|
| Popover jumped about 319 pt sideways | Apple's `MenuBarExtra` places its own window and lines up the other edge when it doesn't fit | Our own status item and panel, centred and kept on screen |
| Closing History would quit the app | Without `MenuBarExtra`, a window is the first scene | The app delegate says: stay running |
| App crashed while the popover animated | SwiftUI resized the window from inside layout | The SwiftUI view sits inside a plain `NSView` |
| Content appeared at full size at once | Apple's `glassEffectID` morph didn't work in our panel | One glass shape and a mask that grow |
| Content unrolled from a corner | The content's frame was being resized | The content stays put; only glass and mask grow |
| App froze when Stop was pressed | SwiftUI got stuck building the Tab order when one button left as another arrived | The panel rebuilds the Tab order later, and buttons keep their identity by position |
| Square shadow around the curved popover | The panel is as wide as the popover, so the glass's shadow was cut off | No shadow, only a thin outline |
| Memory rose about 1 MB per open | Scaling text stored new letter images at every size | The content only fades |
| Second click didn't close | macOS draws the menu bar, so the click arrived twice | Ignore the duplicate, once |
| A fast third click did nothing | The "ignore" window stayed active | It is used up by the first click |
| Timer used 15% CPU, popover closed | The ring animated between ticks | It steps once a second |
| Menu bar never appeared | A `TimelineView` as the label hung | One shared clock in the timer engine |

## Rules

**Product**
1. Works offline with no account.
2. No fake timer: time comes from timestamps.
3. SwiftData is the only database.
4. Records show what happened, not what was planned.
5. No points, badges or social features.

**Design**
6. Colors come from `FlowThemePalette`; one accent per theme; text passes 4.5:1.
7. Springs come from `Motion.swift`; only the popover opening bounces.
8. Reduce Motion means fade only.
9. Glass is for controls and the popover shell. Cards use `.flowCard()`.

**Engineering**
10. Test builds never touch real data (`-demoData`).
11. The menu-bar label keeps one width: the popover centres on it.
12. No dialogs from the popover; confirm inline.
13. The SwiftUI hosting view is never the panel's content view (crash).
14. Don't scale text in an animation (memory).
15. Don't animate between timer ticks (CPU).
16. Don't hand-edit `project.pbxproj`.
17. Measure first, and write the number down.
18. Never remove one timer button and add another in the same change (freeze);
    run `-perf stop` after touching them.

## Decisions to review

| Decision | Why | What you give up |
|---|---|---|
| Own menu-bar item, not `MenuBarExtra` | We control where it opens and how | Our code to maintain |
| Popover is built fresh on each open | Nothing in it runs while closed | Open sections and a half-typed task are forgotten |
| Opens on mouse down | Feels instant, like system items | — |
| Small bounce on opening only | Liquid feel, calm elsewhere | One exception to "no bounce" |
| No shadow, only a thin outline | The panel is as wide as the popover, so a shadow gets cut off | Flatter than system popovers |
| Local only, with JSON backups | Private and simple | No sync between Macs |
| Built on this Mac and copied to Applications | Free | Others can't install it cleanly yet |

## Open bugs and gaps

No bug is known that loses data or stops the app.

| Item | Kind |
|---|---|
| About 27% of one CPU core while clicking around in the open popover (2% open and left alone, 0% closed) | Performance, cause not looked into |
| First open after launch takes about 0.2 s (later about 0.04 s) | Performance, accepted |
| New-task box and "Completed" close again on each open | By design, revisit if it annoys |
| Reduce Motion, Reduce Transparency, clicking the icon on a second screen, pasting into the new-task field, Launch at login after reinstalling | Not checked |
| Statistics hover cost | Not measured |
| UI tests, VoiceOver pass, widget, Swift 6 strict concurrency | Not built |
