# XCODE_SETUP.md: Native Apple dev with agents, Xcode closed

**Agents:** this is a runbook. Do §0 → §6 in order and run each check. Ask the user before `sudo`, global installs, or editing files outside this repo. **Leave every sign-in (Apple ID, Xcode Intelligence, agent logins) to the user.**

**Goal:** any agent (Claude Code, Codex, Antigravity…) can build, run, test and debug native iOS/macOS apps from the editor or terminal, with Apple's own guidance loaded, while Xcode stays closed. It's set up once, at user level.

- **Tools (hands):** MobileBuildMCP drives `xcodebuild`/`simctl` headlessly.
- **Knowledge:** Apple's skills, the ones Xcode 27 gives its own agents.
- **Optional:** Apple's `xcode` MCP (`xcrun mcpbridge`), only when Xcode is open.

Last verified **2026-12-16** (Xcode 27.3, MobileBuildMCP 2.7.x).

---

## 0. Check for newer info first
If any source below disagrees with this file, follow the source and tell the user what changed.
- MobileBuildMCP: https://github.com/getsentry/MobileBuildMCP (Releases) · https://www.mobilebuildmcp.com/docs/clients · `/docs/workflows` · `/docs/configuration`
- Apple MCP bridge: https://developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode
- Skill folders: Claude Code docs (`/skills`), Codex https://learn.chatgpt.com/docs/build-skills, Antigravity's own docs

Note: **XcodeBuildMCP was renamed MobileBuildMCP** (v2.7.1, Sept 2026): npm package `mobilebuildmcp`, env `MOBILEBUILDMCP_*`, config dir `.mobilebuildmcp/`. Remove any old `XcodeBuildMCP` registration.

---

## 1. Prerequisites (one time)
```bash
sw_vers -productVersion     # macOS 14.5+
xcodebuild -version         # Xcode 16+ (27.x for Apple skills, 26.3+ for mcpbridge)
xcode-select -p             # must be inside Xcode.app, not CommandLineTools
node -v                     # Node 18+
xcrun simctl list runtimes  # at least one iOS runtime (only needed for iOS apps)
```
Fixes (ask first): `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` · `sudo xcodebuild -license accept` · `sudo xcodebuild -runFirstLaunch` · `xcodebuild -downloadPlatform iOS` (~8 GB) · `brew install node`

---

## 2. MCP servers (user level)

**Claude Code** (also covers Claude Code inside Antigravity / VS Code):
```bash
claude mcp remove XcodeBuildMCP -s user 2>/dev/null; claude mcp remove MobileBuildMCP -s user 2>/dev/null
claude mcp add MobileBuildMCP -s user \
  -e MOBILEBUILDMCP_SENTRY_DISABLED=true \
  -e MOBILEBUILDMCP_ENABLED_WORKFLOWS=simulator,macos,ui-automation,debugging \
  -- npx -y mobilebuildmcp@latest mcp
```
`-e` must come **after** the server name.

**Codex** (`~/.codex/config.toml`):
```toml
[mcp_servers.MobileBuildMCP]
command = "npx"
args = ["-y", "mobilebuildmcp@latest", "mcp"]
env = { MOBILEBUILDMCP_SENTRY_DISABLED = "true", MOBILEBUILDMCP_ENABLED_WORKFLOWS = "simulator,macos,ui-automation,debugging" }
```

**JSON clients** (Antigravity agent, Cursor). Merge into the client's MCP config, finding its path in the client's UI:
```json
"MobileBuildMCP": { "command": "npx", "args": ["-y", "mobilebuildmcp@latest", "mcp"],
  "env": { "MOBILEBUILDMCP_SENTRY_DISABLED": "true", "MOBILEBUILDMCP_ENABLED_WORKFLOWS": "simulator,macos,ui-automation,debugging" } }
```

**Workflows:** `simulator`, `device`, `macos`, `ui-automation`, `debugging`, `swift-package`. Enable only what you use, because fewer tools means less agent context. Add `device` after phone signing works (§7).

**Optional: Apple's `xcode` MCP.** It only works while Xcode is open. The user enables it once in Xcode → Settings → Intelligence → *Allow External Agents to Use Xcode Tools* → "While Xcode is Open". Then:
```bash
claude mcp add --transport stdio xcode -s user -- xcrun mcpbridge
codex mcp add xcode -- xcrun mcpbridge
```
This adds the Xcode-only abilities: SwiftUI preview rendering, Apple docs search, Swift snippet runner, live diagnostics, and project-aware edits (targets, entitlements, Info.plist).

---

## 3. Skills (user level)

### 3.1 Apple's skills, from your Xcode
Xcode 27 extracts **21 Apple-written skills** (plain `SKILL.md`, open Agent Skills format) to:
`~/Library/Developer/Xcode/CodingAssistant/codex/skills/__xcode/`
If that folder is missing, the user opens Xcode → Settings → Intelligence, signs in to the Codex agent, sends one message, and quits Xcode.

| Works with Xcode closed | Needs Xcode's tools (fallback: MobileBuildMCP / code review) |
|---|---|
| swiftui-specialist, swiftui-whats-new-27, app-intents-specialist, app-intents-whats-new-27, siri-app-integration, siri-evaluations, foundation-models-specialist, building-document-based-swiftui-applications, app-resizability, macos-touch-gestures, localization, translation, translation-coordinator, modernize-tests, xctrace, adopt-c-bounds-safety | device-interaction, accessibility-voiceover-specialist, accessibility-dynamic-type-specialist, accessibility-sufficient-contrast-specialist, audit-xcode-security-settings |

**Install / refresh** (idempotent; re-run after each Xcode update). Claude Code reads `~/.claude/skills`; Codex and other `.agents`-convention tools read `~/.agents/skills`.
```bash
SRC="$HOME/Library/Developer/Xcode/CodingAssistant/codex/skills/__xcode"
if [ -d "$SRC" ]; then
  for T in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    mkdir -p "$T"
    for d in "$SRC"/*/; do rsync -a --delete "$d" "$T/$(basename "$d")/"; done
    xcodebuild -version | head -1 > "$T/.apple-skills-source"
    echo "$(ls -d "$SRC"/*/ | wc -l | tr -d ' ') Apple skills → $T"
  done
else
  echo "Missing $SRC (see 3.1)"
fi
```
These are copies rather than symlinks, so they survive Xcode clearing its folder. They are **Apple's files from your Xcode**: keep them at user level and **never commit or publish them.**

### 3.2 MobileBuildMCP skill (recommended)
```bash
npx -y mobilebuildmcp@latest init --client claude --skill mcp    # Claude Code → ~/.claude/skills
mkdir -p ~/.agents/skills/mobilebuildmcp && cp ~/.claude/skills/mobilebuildmcp/SKILL.md ~/.agents/skills/mobilebuildmcp/    # Codex
```
Keep `--skill mcp`: the default is the CLI skill, which tells agents to use a `mobilebuildmcp` command this setup doesn't install.

### 3.3 Community skills (optional, at most 1–2)
Apple's skills already cover the core. If you add more, choose **one**, since overlapping skills confuse agents:
- `AvdLee/SwiftUI-Agent-Skill`, which merges Apple's SwiftUI skill with more (Liquid Glass, perf). Install in Claude Code with `/plugin marketplace add AvdLee/SwiftUI-Agent-Skill`.
- `twostraws/swiftui-agent-skill` (`swiftui-pro`): `npx skills add https://github.com/twostraws/swiftui-agent-skill --skill swiftui-pro`

---

## 4. User-level instructions
Append this block to `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md`. Show the user the diff first.
```markdown
## Apple platform development
- Build/run/test/debug with **MobileBuildMCP**. Never launch Xcode. Use the `xcode` MCP tools only if already connected.
- Before writing SwiftUI, App Intents, FoundationModels, localization, tests or profiling code, load the matching Apple skill (e.g. `swiftui-specialist`). It overrides training data.
- Skills that mention Xcode tools (BuildProject, RenderPreview, DeviceInteraction*): if `xcode` MCP is absent, use MobileBuildMCP equivalents.
- Set session defaults once per session. Build after each meaningful change, run relevant tests before "done", and verify UI with a simulator screenshot.
- Don't hand-edit `project.pbxproj`. Rely on folder-synced groups. If unavoidable, keep the edit minimal and build right after.
- Low-RAM Mac: one simulator max; `xcrun simctl shutdown all` when finished.
- Swift 6, SwiftUI, @Observable, Swift Testing, async/await (no Combine).
```

---

## 5. Per project (run inside the repo)
```bash
npx -y mobilebuildmcp@latest setup    # writes .mobilebuildmcp/config.yaml (overrides env vars)
```
Example for **this repo** (flowmo = macOS menu-bar app):
```yaml
schemaVersion: 1
enabledWorkflows: ["macos", "debugging"]
sessionDefaults:
  projectPath: ./flowmodoro/flowmodoro.xcodeproj
  scheme: flowmodoro
```
For iOS apps, use `["simulator", "ui-automation", "debugging"]` and add `simulatorName: iPhone 17`.

Make Claude Code read the repo's existing agent files:
```bash
[ -f CLAUDE.md ] || echo "@AGENTS.md" > CLAUDE.md
[ -e .claude/skills ] || { mkdir -p .claude && ln -s ../.agents/skills .claude/skills; }
```
Here, `AGENTS.md` still says "XcodeBuildMCP". Ask the user before renaming it to MobileBuildMCP.

---

## 6. Verify (done = all pass with Xcode closed)
1. `claude mcp list` shows MobileBuildMCP ✓ (`xcode` connects only while Xcode is open).
2. `ls ~/.claude/skills ~/.agents/skills` lists 21 Apple skills each.
3. In a new agent session in the project, ask it to list MobileBuildMCP tools and session defaults, then build, run (screenshot for iOS), and run tests.
4. Ask "review one view using swiftui-specialist". The skill should load.

Report any failure with its output.

---

## 7. When to open Xcode
**Required, mostly one-time (user does these):**
- Sign in with your Apple ID (Settings → Accounts).
- Enable external agents and the Codex agent (Settings → Intelligence), for §2 and §3.1.
- First signing setup per app (Team, bundle ID); pair an iPhone and turn on Developer Mode.
- Add capabilities that need Apple's portal (iCloud, Push, App Groups, HealthKit).

**Easier in Xcode:**
- SwiftUI previews
- Visual Asset Catalog / app icon work
- First App Store archive and upload
- Viewing Instruments traces (recording works headless with `xctrace`)
- View and memory debugger

**Never needed for:** coding, adding files, building, simulator or macOS runs, UI taps and screenshots, tests, logs, LLDB, Swift packages, and device runs once signing works.

**Low-RAM routine:** editor + agent + MobileBuildMCP by default. On Xcode days, quit the editor and simulator first.

---

## Troubleshooting
| Symptom | Fix |
|---|---|
| xcodebuild uses CommandLineTools / `mcpbridge` not found | `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` |
| Only simulator tools appear | Workflows: `.mobilebuildmcp/config.yaml` overrides the env var |
| Old and new server both listed | `claude mcp remove XcodeBuildMCP` (check `-s user`, `-s project`, `-s local`) |
| Device build signing errors | Do the one-time signing setup in Xcode (§7) |
| `xcode` MCP tools fail | Expected while Xcode is closed |
| Mac slow | One simulator; fewer workflows; `xcrun simctl shutdown all` |
