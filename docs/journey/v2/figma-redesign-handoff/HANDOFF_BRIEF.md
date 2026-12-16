# Flowmodora — Brand Redesign, UI/UX Psychology & Implementation Handoff Brief

> **Purpose:** Complete context, visual renders, token tables, asset origins, codebase-vs-Figma comparison, and skill/tool pointers for an engineering agent or LLM Council evaluating and implementing the Figma redesign into the native macOS SwiftUI app.

- **Live Figma Design File:** [Flowmodora — Brand & macOS UI/UX](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib) (`fileKey: lQTJ6KVJopgz8cLbGEHZib`)
- **Machine-Readable Node & Asset Ledger:** [`figma-state-ledger.json`](./figma-state-ledger.json)
- **Bundled Visuals & Source Artwork:** [`./assets/`](./assets/) (all 7 Figma board renders + 4 Nano Banana raster source `.jpg`s)
- **Baseline App Captures for Comparison:** [`../01-popover.png`](../01-popover.png), [`../02-focus.png`](../02-focus.png), [`../03-break-ready.png`](../03-break-ready.png), [`../04-break.png`](../04-break.png), [`../m-*.png`](../) and [`../../v1/`](../../v1/)

---

## Coffee and Graphite review

The [Figma review page](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib?node-id=21-479) extends the cover's open arc and orb, the Foundations color roles and typography, the Wireflows journey, and the editable controls and windows in Components and macOS Mockups. The Showcase provides presentation context. Use the review page for Coffee and Graphite colors and artwork. Use the original kit for the shared layouts, controls, and brand geometry.

| Appearance | Review board |
| --- | --- |
| Coffee Light | [Statistics, History, Settings and timer states](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib?node-id=25-1720) |
| Coffee Dark | [Statistics, History, Settings and timer states](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib?node-id=25-2478) |
| Graphite Light | [Statistics, History, Settings and timer states](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib?node-id=25-3236) |
| Graphite Dark | [Statistics, History, Settings and timer states](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib?node-id=25-3994) |

- **Theme and appearance.** Theme selects Coffee or Graphite. Appearance keeps System, Light and Dark. Resolve the pair once for the popover and the secondary windows. Apply the same color roles to task selection, dial and action states, history rows, chart bars, the heatmap intensity ramp, and Settings including backup controls. Keep the menu-bar label legible in the system's foreground color.
- **Artwork.** Coffee uses the empty porcelain cup and the same subject filled with espresso. Graphite uses a machined charcoal arc with a silver orb, based on the cover mark. Use the seated orb for first use and the resting orb for Break Ready in both Graphite appearances. Export the isolated artwork with transparency and check it at the final spot size. Keep the dial and timer controls visually dominant.
- **Interaction.** Use the [clickable timer journey](https://www.figma.com/proto/lQTJ6KVJopgz8cLbGEHZib?node-id=29-2335&starting-point-node-id=29%3A2335) to review task selection, start, pause, resume, stop, take break and skip. The popover footer's Today control opens Statistics. Its overflow menu opens History, Statistics and Settings. Let macOS handle popover entry and dismissal. Show hover through a small fill or edge change without scaling, and respond immediately on press. Keep the dial and footer anchored through phase changes. Reuse the existing shared task disclosure animation and its reverse path.
- **Native materials and access.** Use regular Liquid Glass on the timer action group, with quieter backing surfaces for text, rows and charts. Keep full hit targets and visible keyboard focus. Respect Reduce Motion with immediate state changes and Reduce Transparency with solid backing surfaces. Keep phase names and timer controls readable without color. [Figma motion and materials notes](https://www.figma.com/design/lQTJ6KVJopgz8cLbGEHZib?node-id=28-2320)
- **Verification.** Use a Debug build with `-demoData`. Check all three themes in System, Light and Dark, including a busy wallpaper, rapid repeated clicks, keyboard navigation, and the accessibility settings above. Exercise the menu-bar break label, timer recovery, History, Statistics, and backup and restore with demo fixtures. Use the app implementation as the source for timer rules, recorded totals, and backup formats.

## Native implementation

- **Theme and appearance.** Settings offers Purple, Coffee, and Graphite. Purple is the fallback for a fresh install or an unrecognized value. Theme uses the app's local defaults and stays independent of the existing System, Light, and Dark setting. A backup can still restore Appearance according to its existing format. The local Theme choice carries through a restore.
- **Shared styles.** The palette is resolved from the effective SwiftUI color scheme in every window. The popover follows the reviewed task-first layout and segmented mode control. Settings retains native toggles, steppers and file panels. Statistics uses one tint ramp for the heatmap and legend, and History uses the palette for its mode labels.
- **Artwork.** The attached ledger maps the six first-use and break illustrations and the original timer SVG exports to local assets. The standard macOS icon sizes use the approved light app icon. The Figma dark and tinted icons remain reference variants. The branding and showcase assets stay in the handoff.
- **Motion and accessibility.** The timer uses stable native glass controls and an opaque surface when Reduce Transparency is on. Timer actions retain their labels and hit areas. The shared disclosure animation stays in place. Heatmap hover uses an outline, and paused Flowmodoro displays its elapsed time. The app uses native typography, live data, and the timer's existing countdown direction.

---

## 1. Asset Generation Origins (Model & Tool Provenance)

Different asset classes were intentionally generated by the tool best suited to their production format:

| Asset Group | Count & Files | How It Was Generated | Implementation Guidance |
| :--- | :--- | :--- | :--- |
| **Raster Hero, Atmosphere & 3D Icon Artwork** | `4` `.jpg`s in [`./assets/`](./assets/): `app_icon_3d.jpg`, `brandkit_atmosphere.jpg`, `macos_wallpaper_light.jpg`, `macos_wallpaper_dark.jpg` | **Generated by Antigravity `image-generator` subagent (powered by Nano Banana)** and uploaded into Figma (`Asset/*`, `4:586`–`4:589`). | Use for showcase, website, Mac App Store banners, and brand deck backdrops. **Do not** drop `app_icon_3d.jpg` directly into `AppIcon.appiconset` (use clean vector/icon renders from `Brand/AppIcon` instead). |
| **Custom Vector Spot Illustrations** | `2` components in Figma (`4:91`): `Illustration/EmptyFocus` (`4:503`), `Illustration/BreakTea` (`4:504`) | **Generated directly in Figma via Figma MCP `generate_vector_illustration`** (consumed Figma AI credits; native editable vector paths). | Export directly from Figma as PDF/SVG vectors (template/multi-color vector assets) for empty-task, empty-history, and Break Ready states. |
| **Brand Marks, Adaptive Icons, UI Icons & Components** | `Brand/LogoMark` (`4:559`), `Brand/AppIcon` (`4:585`: `Light`/`Dark`/`Tinted`), `18` UI SVG icons (`4:505`–`4:555`, `9:51`–`9:61`), `8` multi-variant UI components | **Programmatically authored native Figma vector paths, Auto-Layout, and Light/Dark Variable bindings via `use_figma`** (zero raster generation). | Export `Brand/AppIcon` (`Light`, `Dark`, `Tinted`) at `1024×1024` / asset-catalog sizes for `AppIcon.appiconset`, and export custom SVG icons (`StreakFlame`, `FlowWave`, `BreakCup`, etc.) to replace raw emoji / generic symbols. |

---

## 2. Product Truth & Non-Negotiable Constraints

Grounded in [`docs/STATUS.md`](../../../STATUS.md) and [`docs/ARCHITECTURE.md`](../../../ARCHITECTURE.md):

1. **Identity:** Local-only, native macOS `MenuBarExtra` focus timer supporting two equal methodologies—**Flowmodoro** (open count-up + configurable earned break ratio, default `5:1`) and **Pomodoro** (configurable fixed work, short-break, long-break intervals, optional round limit, pre-start config card).
2. **Hard Scope Bans (Never Add):**
   - Accounts, login, cloud sync, telemetry, subscriptions, or ads.
   - **XP, points, levels, badges, leaderboards, or artificial productivity scores.** Only factual daily-goal completion streaks (default 30 min) and session totals in Statistics.
   - Multi-level subtask nesting (1 level of timeable subtasks only), tags, due dates, calendar/app blocking, or chatbots.
3. **Engineering Invariants (Preserve While Updating UI):**
   - **Timestamp-derived timer:** All displayed elapsed/remaining values must derive from timestamps so sleep/wake, screen lock, popover close, and relaunch remain exact (slept-through auto-continue stops cleanly rather than backdating).
   - **Explicit break labeling:** Menu-bar pills must always say `BREAK m:ss` (or `BREAK` when focus clock is hidden) so recovery cannot be mistaken for work.
   - **1 Hz shared ticker isolation & hit targets:** Keep the shared 1 Hz clock isolating updates to the timer ring view, keep full `52pt` hit targets on `GlassActionButton` circles, keep synchronized `withExpandCollapse` disclosure motion, keep `SpringButtonStyle`, and support `Reduce Motion` / `Reduce Transparency`.

---

## 3. Design Psychology & Core Principles

Synthesized from competitive research (*Flow*, *Session*, *Be Focused*, *Gentler Streak*, *Focus Friend*, *Tiimo*) into the chosen direction: **"Tactile Studio Dial + Flow Orb"**:

| Principle | Psychological Intent | Design Expression |
| :--- | :--- | :--- |
| **1. Pre-Attentive Phase Chromatics** *(clarity without reading)* | Looking at `v2/02-focus.png`, `v2/03-break-ready.png`, and `v2/04-break.png`, focus, suggested break, and active break all render in pale monochrome grey—forcing the user to read labels to tell state. | Distinct Light/Dark semantic palettes: **Flow Indigo** (open depth), **Pomodoro Coral** (bounded interval warmth), **Break Mint** (physiological calm/recovery), **Streak Amber** (rare goal milestone). |
| **2. Non-Punitive Autonomy** *(openness over pressure)* | Flowmodoro reduces clock anxiety; breaks feel like an earned reward rather than an interruption; zero guilt mechanics. | `280°` open Flow arc + central **Pomodoro Coral Orb** avoids harsh circular cages; `BreakReady` pairs welcoming **BreakTea** warmth with calm Mint pills and respects sounds without shrill alarms. |
| **3. Tactile Studio Dial Grounding** | Pure digital numbers on glass feel flat and sterile; subtle analog cues anchor time visually while remaining crisp and minimal. | `220×220` ring gains a **12-tick studio dial**, `12pt` rounded-cap glowing stroke (`Glow/Flow`, `Glow/Break`), and tabular numerals (`monospacedDigit`) to stop horizontal jitter. |
| **4. Quiet Workspace + Warm Peripheral Craft** | Active work inside a `396pt` popover demands zero visual noise—personality belongs in color temperature, bespoke vector glyphs, and empty/break moments. | No mascot sitting over the live task list; raw `🔥` emoji (`ContentView.swift:184`) and flat symbols are replaced by intentional vector craft (`StreakFlame`, `FlowWave`, `BreakCup`, `EmptyFocus`, `BreakTea`). |
| **5. Visual Action Hierarchy** | In `v2/02-focus.png` and `v2/04-break.png`, Pause/Stop and Pause/Skip look equally weighted pale circles. | Primary semantic action (`Play`, `BreakCup`, `Skip`) receives filled phase-accent treatment (`OnAccent` glyph + `Glass/ControlPill` specular rim), while secondary actions (`Pause`, `Stop`, `Close`) remain frosted `glassPill`. |

---

## 4. Codebase (`v2`) vs. Figma Redesign Comparison & Open Council Questions

### Visual & Component Audit (`v2` vs. Figma)
| Aspect | Current `v2` Code & Screenshots | New Figma Redesign (`lQTJ6KVJopgz8cLbGEHZib`) | Recommended Action / Decision Needed |
| :--- | :--- | :--- | :--- |
| **Color System** | Single `AccentColor` (`#7651D9` / `#8B6DEA`); `04-break.png` arc renders dull grey-olive over tinted wallpaper; heatmap & bar charts monochrome. | 4-phase Semantic Color Tokens (`Light` & `Dark` modes) + distinct `selectedRow` tint & subtle `hairline` borders. | **Adopt tokens** in `Assets.xcassets` (`AccentColor`, `PomodoroColor`, `BreakColor`, `StreakColor`, surface fallbacks). |
| **Timer Ring (`FlowmodoraTimerView.swift`)** | Plain thin ring, single small dot indicator (`02-focus.png`), flat typography. | `TimerRing` (`6:309`): 12-tick studio dial, `12pt` round-cap arc, phase glow, crisp state caption (`Focusing`, `Interval 2/4`, `Break`). | **Adopt** ring geometry & phase-adaptive stroke/glow. |
| **Action Buttons** | Twin identically weighted translucent circles (`Pause`/`Stop`, `Cup`/`Close`). | `GlassActionButton` (`5:21`): asymmetric role emphasis (`FlowPrimary`, `PomodoroPrimary`, `BreakPrimary` vs `Secondary`). | **Adopt** role styling while keeping `GlassEffectContainer` & full `52pt` hit target. |
| **Icons & Emoji (`ContentView.swift:184`)** | Raw `🔥` streak emoji + default SF Symbols for empty/break states. | Custom vector glyphs (`StreakFlame`, `FlowWave`, `BreakCup`) + `EmptyFocus` & `BreakTea` illustrations. | **Adopt** vector icons/illustrations (eliminates emoji mismatch). |
| **App Icon (`AppIcon.appiconset`)** | Generic white ~270° stroke on flat purple square. | Adaptive `Brand/AppIcon` (`4:585`: `Light`, `Dark`, `Tinted`) with `280°` Flow loop + coral orb geometry. | **Adopt** vector-exported adaptive AppIcon variants. |
| **Popover Structure (`ContentView.swift`, **Council Decision!**)** | `v2` shows: Header (`Focused` + compact `Flowmodoro ↕` menu) -> **Tasks List (`TASKS +`) ABOVE TimerRing** -> Buttons -> Footer (`Today 4m` / `⋯`). | Figma `9:433` & Showcase `15:120` show: Header + **Segmented Control** -> **TimerRing ABOVE Tasks** -> Buttons -> Footer (`Today` + Streak pill + `⋯`). | **Open Question for Council / Implementation:** Keep `v2`'s existing `Tasks-above-Ring` order & compact pop-up picker (lowest regression risk for existing muscle memory, see `STATUS.md`) while restyling colors/ring/buttons/icons, OR switch to Figma's `Ring-above-Tasks` + `ModeSegmented` layout? |
| **Footer Streak Indicator (**Council Decision!**)** | `v2` keeps footer strictly minimal (`Today 4m` + `⋯`). | Figma adds a subtle `StreakFlame` + `6d streak` pill beside `⋯`. | **Verify restraint rule:** Ensure showing `6d streak` stays calm/factual (zero points/XP) and fits cleanly at `396pt`. |
| **Statistics (`StatisticsView.swift`), History & Settings** | Clean structure (`720×780`, `460×520`, `540×800`) built on monochrome accent ramp. | `11:397`: Indigo heatmap intensity ramp, Today goal ring, Streak tile (`StreakFlame`), `This Week` tile (`FlowWave`), mode pills in History, grouped visual Settings cards. | **Adopt** semantic tinting and visual polish inside existing window structures. |

---

## 5. Exact Figma Foundations & Token Values (Verified from File)

### Semantic Color Variables (`VariableCollectionId:4:141`, Modes: `Light` `4:5` | `Dark` `4:6`)
| Figma Token | SwiftUI `codeSyntax.iOS` | Light | Dark |
| :--- | :--- | :--- | :--- |
| `color/accent/flow` | `Color.flowAccent` | `#6D4AFF` | `#8E74FF` |
| `color/accent/flowSoft` | `Color.flowSoft` | `#F3F0FF` | `#261F47` |
| `color/accent/pomodoro` | `Color.pomodoroAccent` | `#EA5837` | `#FF7A59` |
| `color/accent/pomodoroSoft` | `Color.pomodoroSoft` | `#FFF1ED` | `#3B1E18` |
| `color/accent/break` | `Color.breakAccent` | `#129A6D` | `#34D399` |
| `color/accent/breakSoft` | `Color.breakSoft` | `#E9F9F2` | `#123025` |
| `color/accent/streak` | `Color.streakAccent` | `#D97706` | `#FBBF24` |
| `color/accent/streakSoft` | `Color.streakSoft` | `#FEF7E6` | `#362710` |
| `color/surface/glassBase` | `Material.popoverGlass` | `#F7F7FB` @ `92%` | `#141620` @ `90%` |
| `color/surface/window` | `Color.windowBackground` | `#FAFAFC` | `#161822` |
| `color/surface/tile` | `Color.tileSurface` | `#FFFFFF` @ `80%` | `#222636` @ `80%` |
| `color/surface/glassPill` | `Color.glassPill` | `#FFFFFF` @ `88%` | `#2A2F42` @ `84%` |
| `color/surface/selectedRow` | `Color.selectedTaskRow` | `#EAE6FF` @ `88%` | `#2A244D` @ `92%` |
| `color/surface/ringTrack` | `Color.ringTrack` | `#11131A` @ `10%` | `#FFFFFF` @ `12%` |
| `color/text/primary` | `Color.primary` | `#11131A` | `#F5F7FC` |
| `color/text/secondary` | `Color.secondary` | `#555B6E` | `#A3AAC0` |
| `color/text/tertiary` | `Color.tertiary` | `#8A90A2` | `#6E758C` |
| `color/text/onAccent` | `Color.onAccent` | `#FFFFFF` | `#FFFFFF` |
| `color/border/hairline` | `Color.hairline` | `#11131A` @ `9%` | `#FFFFFF` @ `12%` |
| `color/border/glassEdge` | `Color.glassEdge` | `#FFFFFF` @ `88%` | `#FFFFFF` @ `20%` |

### Typography, Spacing & Effects
- **Typography (`10` Text Styles in Figma -> Native macOS SwiftUI Equivalents):**
  - `Timer/Display` (`44pt`) -> `.system(size: 44, weight: .bold, design: .rounded).monospacedDigit()`
  - `Display/Hero` (`36pt`), `Stat/KPI` (`22pt`), `Heading/Popover` (`19pt`) -> `SF Pro Rounded` (`Font.Design.rounded`)
  - `Heading/Section` (`15pt`), `Body/Subhead` (`13pt`), `Body/Regular` (`13pt`), `Label/Uppercase` (`11pt`), `Caption/Meta` (`11pt`) -> `SF Pro Text` (system default)
  - `Mono/Spec` (`11pt`) -> `SF Mono` (`.monospaced`)
  *(Note: Figma renders display text in `Outfit`, UI text in `Plus Jakarta Sans`, and mono in `Geist Mono` because `SF Pro` is license-restricted in Figma's headless renderer.)*
- **Layout (`VariableCollectionId:4:162`):** Spacing tokens `2, 4, 6, 8, 10, 12, 14, 18, 24`; Radii `row = 8`, `card = 12`, `popover = 20`, `pill = 999`.
- **Effects (`5` Styles):** `Glass/Popover`, `Glass/ControlPill`, `Shadow/Window`, `Glow/Flow`, `Glow/Break`.

---

## 6. Figma Pages & Visual Previews Inventory

| Figma Page | Key Board / Assets | Preview Image |
| :--- | :--- | :--- |
| **`00 · Cover & Brand Kit`** (`0:1`) | `13:2` (`1600×1200`): 3×3 Brand Kit Overview | [`assets/brand_kit_overview.png`](./assets/brand_kit_overview.png) |
| **`01 · Foundations & Variables`** (`4:89`) | `4:333` (`1440×1125`): Variables, Text Styles & Glass Effects | [`assets/foundations_tokens.png`](./assets/foundations_tokens.png) |
| **`02 · Wireflows & IA`** (`4:90`) | `7:2` (`1680×1285`): State machine & multi-window flow | [`assets/wireflows_ia.png`](./assets/wireflows_ia.png) |
| **`03 · Components & Assets`** (`4:91`) | Illustrations (`4:503`, `4:504`), `Brand/LogoMark` (`4:559`), `Brand/AppIcon` (`4:585`), `18` icons, `8` component sets | [`assets/components_assets.png`](./assets/components_assets.png) |
| **`04 · macOS UI Mockups`** (`4:92`) | `9:433` (`2520×1013` Light/Dark Popover states) + `11:397` (`2132×1252` Stats Light/Dark, History, Settings) | [`assets/macos_popovers_showcase.png`](./assets/macos_popovers_showcase.png), [`assets/macos_secondary_windows.png`](./assets/macos_secondary_windows.png) |
| **`05 · Showcase & Marketing`** (`4:93`) | `15:120` (`1440×2070` Split Desktop Hero + Bento + Dark Footer) | [`assets/showcase_marketing.png`](./assets/showcase_marketing.png) |

---

## 7. Skills, Context & Tools for the Implementing Agent / Council

Whether the next step runs in **Claude Code**, **Codex**, or **Antigravity**, point the agent to these exact files and skills so everything aligns across all three setups:

### A. Project Docs & Configs (Read First)
- [`docs/STATUS.md`](../../../STATUS.md) — non-negotiable product guardrails & current state
- [`docs/ARCHITECTURE.md`](../../../ARCHITECTURE.md) — `AppStore`, `TimerEngine`, `StatisticsEngine`, 1 Hz ticker, SwiftData schema, S1–S4 CPU/wakeup performance targets
- [`XCODE_SETUP.md`](../../../XCODE_SETUP.md) & [`.mobilebuildmcp/config.yaml`](../../../.mobilebuildmcp/config.yaml) — headless macOS build/test workflow (`scheme: flowmodoro`, `projectPath: ./flowmodoro/flowmodoro.xcodeproj`, workflows `["macos", "debugging"]`)
- [`AGENTS.md`](../../../AGENTS.md) / [`CLAUDE.md`](../../../CLAUDE.md)

### B. User-Level Skills to Load (Depending on Stage)
| Stage | Skills to Load | Where They Live |
| :--- | :--- | :--- |
| **1. Design Audit & Tradeoff Review (Council)** | `llm-council`, `design-critique`, `accessibility-review`, `grill-with-docs` | Antigravity: `migrated-settings` / `~/.agents/skills/`; Claude/Codex: `~/.claude/plugins/synced` & `~/.claude/skills/` |
| **2. Porting Figma -> SwiftUI** | `figma-design-to-code` + `figma-swiftui` *(via **`figma-to-code`** subagent per user rule!)* | Antigravity `figma` plugin; Claude `figma@claude-plugins-official`; Codex `~/.codex/skills/figma` |
| **3. Writing Native macOS 26 SwiftUI & Motion** | `swiftui-specialist`, `swiftui-whats-new-27`, `apple-design`, `write-swift`, `macos-touch-gestures`, `emil-design-eng` | `~/.agents/skills/` & `~/.claude/skills/` & `.agents/skills/` |
| **4. Accessibility & Localization Checks** | `accessibility-sufficient-contrast-specialist`, `accessibility-voiceover-specialist`, `accessibility-dynamic-type-specialist` | `~/.agents/skills/` & `~/.claude/skills/` |
| **5. Building, Testing & Debugging Headlessly** | `mobilebuildmcp` (via **MobileBuildMCP** MCP, keeping Xcode closed; or `xcode` `xcrun mcpbridge` if Xcode is open), `modernize-tests`, `xctrace` | `~/.agents/skills/mobilebuildmcp` & user `mcp_config.json` / `.claude.json` / `.codex/config.toml` |
| **6. Engineering Discipline & Review** | `superpowers` (`writing-plans`, `test-driven-development`, `verification-before-completion`), `coderabbit` (`code-review`), `engineering-workflow`, `retro` | Antigravity Marketplace (`superpowers`, `coderabbit`) + `migrated-settings` |

### C. Required MCP Tools & Verification Flow
1. **Inspect exact Figma nodes before coding:** Call Figma MCP `get_design_context`, `get_variable_defs`, `get_metadata`, and `get_screenshot` using IDs in [`figma-state-ledger.json`](./figma-state-ledger.json).
2. **Build & Test Headlessly (`XCODE_SETUP.md` §5–§6):** Use `MobileBuildMCP` `session_set_defaults` (project `./flowmodoro/flowmodoro.xcodeproj`, scheme `flowmodoro`), build with `build_macos`, run `flowmodoroTests`, and visually verify `-demoData` builds in **Light**, **Dark**, **Reduce Motion**, and **Reduce Transparency** before declaring done.
