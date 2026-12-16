# AGENTS.md

- If using MobileBuildMCP, use the installed MobileBuildMCP skill before calling MobileBuildMCP tools.
- Read `docs/STATUS.md` (product limits), `docs/ARCHITECTURE.md` (source layout, decisions) and `docs/DESIGN.md` (themes, glass, motion, Figma) before changing the app.
- Colors come from `FlowThemePalette`, springs from `DesignSystem/Motion.swift`, cards from `.flowCard()`.
- Never run a build against real data: use `-demoData`. For screenshots use preview mode (`docs/ARCHITECTURE.md`, "Checking the UI").
- Don't hand-edit `project.pbxproj`; the source folders are synced.
