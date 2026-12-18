# Flowmodora design reference

How the app looks and moves, and where the source designs live. For why the
code is built the way it is, see [`ARCHITECTURE.md`](ARCHITECTURE.md).

## Source of truth

Figma file [Flowmodora — Brand & macOS UI/UX](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib)
(`fileKey: lQTJ6KVJopgz8cLbGEHZib`). The code is the source of truth for timer
rules, recorded totals and anything Figma doesn't cover.

| What | Node |
|---|---|
| Popover states, Purple light and dark | `9:433` |
| Statistics, History, Settings, Purple | `11:397` |
| Six themes, light and dark | `37:3033` |
| Coffee light / dark | `25:1720` / `25:2478` |
| Graphite light / dark | `25:3236` / `25:3994` |
| Motion and materials notes | `28:2320` |
| Clickable timer journey | `29:2335` |
| Foundations (colors, type) | `4:333` |
| Components: TimerRing, GlassActionButton, TaskRow | `6:309`, `5:21`, `5:161` |
| Illustrations: empty (Purple), break (Purple) | `4:503`, `4:504` |
| Illustrations: Coffee empty/break, Graphite empty/break | `21:940`, `21:941`, `21:942`, `21:943` |
| App icon | `4:564` |

## Themes

Six themes, each with light and dark. Every color lives in
`FlowThemePalette` (`DesignSystem/FlowTheme.swift`); views never use literal
colors.

- **Purple** (default), **Coffee**, **Graphite** come from Figma, with their
  own empty-state illustrations.
- **Ocean**, **Forest**, **Rose** were added in code first (Figma shows them on
  the six-theme board). They tint the Graphite arc-and-orb (`ThemeArtwork`).

Each theme has **one accent**, used for focus, break, Pomodoro, the charts and
the streak flame. Phases are told apart by their words and icons.

The test `everyPaletteKeepsTextReadable` checks every text/background pairing
in all twelve palettes at 4.5:1. A new theme must pass it.

## Glass

Following Apple's [Materials](https://developer.apple.com/design/human-interface-guidelines/materials)
guidance: Liquid Glass is for controls, standard blurred materials sit behind
content, and glass is never stacked on glass.

| Setting | Window tint over blur | Cards | Blur behind windows |
|---|---|---|---|
| Clear | 0.12 | 0.35 | ultra-thin |
| Frosted (default) | 0.35 | 0.55 | thin |
| Solid | 1.00 | 1.00 | none |

- The popover draws its own Liquid Glass (corner radius 30: the 12 pt card
  corners plus 18 pt of padding); the app tints it.
- History, Statistics and Settings keep their blur when unfocused
  (`materialActiveAppearance(.active)`); by default macOS turns it flat grey.
- Reduce Transparency always behaves as Solid.
- Liquid Glass is used on the timer buttons, **+**, **⋯**, the create buttons
  and the chart readout. Cards, rows and charts are content, so they don't.

## Popover

| Part | Value |
|---|---|
| Width | 396 pt, 18 pt padding |
| Corner radius | 30 pt (cards inside: 12 pt) |
| Edge | 1 pt outline in the theme's `border` color, no shadow |
| Position | Centred under the menu-bar item, 6 pt below the menu bar, at least 8 pt from the screen edges |
| Closed shape (the pill) | As wide as the menu-bar item, 24 pt tall |
| Opening | Pill grows to full size with `popoverOpen`; content fades in over 0.22 s after 0.08 s |
| Closing | Content fades out over 0.1 s; glass shrinks back with `popoverClose` |
| Reduce Motion | No growing; fades in over 0.15 s |

## Motion

Springs in `DesignSystem/Motion.swift`; only the popover opening bounces:

| Name | Length | Used for |
|---|---|---|
| `snap` | 0.22 s | Selection, button swaps, checkmarks, the + turning |
| `phase` | 0.35 s | Timer phase changes, theme and glass changes, cards arriving |
| `expandCollapse` | 0.34 s | Every dropdown in the popover |
| `popoverOpen` | 0.42 s, small bounce | The popover growing out of the menu-bar item |
| `popoverClose` | 0.26 s | The popover going back into it |

- The ring steps once a second and springs only when the phase changes. A step
  is under half a point, so it isn't animated.
- No endless loops; an idle app does no animation work.
- Reduce Motion turns movement off.
- Opening, a glass pill under the menu-bar item grows into the popover and the
  content fades in as it is uncovered; closing runs the same way back. With
  Reduce Motion the popover only fades.
- The popover is the same size through focus, break ready and break.

## Menu-bar label

An icon and a time, drawn as one image of fixed width. The popover is centred
under it, so a changing width would move the popover. A cup means break; a dimmed time means waiting or
paused. Hiding the timer leaves only the icon.

## Where the app differs from Figma

- Tasks sit above the timer ring, as in earlier versions.
- Native toggles, steppers, menus and SF fonts.
- "By task" uses one bar color; Figma's mixed colors don't stand for anything.
- The timed task row keeps its time in the primary text color (the accent
  fails 4.5:1 on the selected tint).
- The Purple illustrations are Figma's vectors with the grey export background
  removed.
