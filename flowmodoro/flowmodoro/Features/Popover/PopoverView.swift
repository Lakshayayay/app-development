import AppKit
import SwiftUI

struct PopoverView: View {
    @Environment(\.flowTheme) private var theme
    @Environment(AppStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    @State private var showingNewTask = false
    @State private var completedExpanded = false
    @State private var confirmingResetToday = false

    /// openWindow(id:) alone shows the window but never brings it forward:
    /// Flowmodora is LSUIElement (no Dock icon), and an accessory app isn't
    /// auto-activated the way a regular app is when a new window appears —
    /// the window opens behind whatever currently has focus. Every window
    /// this popover opens routes through here so the fix lives in one place.
    private func open(_ id: String) {
        openWindow(id: id)
        // Plain NSApp.activate() (macOS 14's less-forceful replacement for
        // ignoringOtherApps:) did not reliably bring the window forward for
        // this accessory app. Dispatched async so it runs after openWindow's
        // own (also async) window creation, not racing it.
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().padding(.vertical, 10)
            taskSection
            Divider().padding(.vertical, 10)
            timerSection
            Spacer(minLength: 12)
            footer
        }
        .padding(18)
        .frame(width: 396)
        .fixedSize(horizontal: false, vertical: true)
        .alert("Flowmodora", isPresented: Binding(get: { store.alertMessage != nil }, set: { if !$0 { store.alertMessage = nil } })) {
            Button("OK") { store.alertMessage = nil }
        } message: { Text(store.alertMessage ?? "") }
    }

    private var header: some View {
        HStack {
            Text(store.timer.phase == .idle ? "Ready to focus" : phaseTitle)
                .font(.title3.weight(.semibold))
            Spacer()
            Picker("Mode", selection: Binding(get: { store.settings.selectedMode }, set: store.setMode)) {
                ForEach(FocusMode.allCases) { mode in Text(mode.title).tag(mode) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()
            .disabled(store.timer.isActive)
        }
    }

    @ViewBuilder private var taskSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("TASKS").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button { withExpandCollapse { showingNewTask = true } } label: {
                    Image(systemName: "plus")
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .springButtonStyle()
                .help("New task")
            }
            // Only top-level tasks (domains) list directly; subtasks render
            // inside their domain's TaskGroup.
            let activeTasks = store.tasks.filter { !$0.isCompleted && $0.parentID == nil }
            let completedTasks = store.tasks.filter { $0.isCompleted && $0.parentID == nil }
            if activeTasks.isEmpty && completedTasks.isEmpty {
                VStack(spacing: 8) {
                    Image(theme.theme.artworkName + "Empty")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 144, height: 108)
                        .accessibilityHidden(true)
                    Text("Pick one thing to start").font(.subheadline.weight(.medium))
                    Text("Your tasks stay local on this Mac.")
                        .font(.caption)
                        .foregroundStyle(theme.secondary)
                    if !showingNewTask {
                        Button("Create your first task") { withExpandCollapse { showingNewTask = true } }
                            .buttonStyle(.borderedProminent)
                            .foregroundStyle(theme.onAccent)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(12)
                .background(theme.tile, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(theme.border.opacity(0.55)))
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(activeTasks) { task in TaskGroup(task: task) }
                    }
                    .animation(.expandCollapse, value: activeTasks.map(\.id))
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(minHeight: 106, maxHeight: 250)
                if !completedTasks.isEmpty {
                    // A custom disclosure, not the native DisclosureGroup, so its
                    // open/close matches every other dropdown's curve exactly
                    // (see Animation.expandCollapse).
                    VStack(alignment: .leading, spacing: 4) {
                        Button { withExpandCollapse { completedExpanded.toggle() } } label: {
                            HStack(spacing: 4) {
                                Text("Completed (\(completedTasks.count))")
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .rotationEffect(.degrees(completedExpanded ? 90 : 0))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if completedExpanded {
                            VStack(spacing: 2) {
                                ForEach(completedTasks) { task in TaskGroup(task: task) }
                            }
                            .transition(.expandCollapse)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .dropdownClip()
                }
            }
        }
        if showingNewTask {
            // createTask already selects the new task — see AppStore.createTask.
            VStack(spacing: 0) {
                NewTaskInlineView(showingNewTask: $showingNewTask) { title in
                    store.createTask(title: title)
                }
            }
            .dropdownClip()
            .transition(.expandCollapse)
        }
    }

    private var timerSection: some View {
        VStack(spacing: 12) {
            if store.timer.phase == .suggestedBreak, let duration = store.timer.snapshot.suggestedBreak {
                HStack(spacing: 10) {
                    Image(theme.theme.artworkName + "Break")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 48)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Break ready").font(.subheadline.weight(.semibold))
                        Text("Suggested break · \(formatDuration(duration))")
                            .font(.caption)
                            .foregroundStyle(theme.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(8)
                .background(theme.rest.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            }
            TimerView()
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
    }

    private var canResetToday: Bool {
        store.todayTotal > 0 || store.timer.phase == .focus || store.timer.phase == .pausedFocus
    }

    /// Inline, not .confirmationDialog: a dialog would close the popover
    /// (same reason as TaskRow.deleteConfirmation).
    private var resetTodayConfirmation: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Reset today’s focus time?").font(.subheadline.weight(.medium))
            HStack {
                Text("Removes today’s sessions and any running timer.")
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 8)
                Button("Cancel") { withExpandCollapse { confirmingResetToday = false } }
                    .buttonStyle(.plain).font(.subheadline)
                Button("Reset") { withExpandCollapse { store.resetToday(); confirmingResetToday = false } }
                    .buttonStyle(.bordered).controlSize(.small).font(.callout)
            }
        }
        .padding(8)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .transition(.expandCollapse)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if confirmingResetToday { resetTodayConfirmation }
            footerBar
        }
        .dropdownClip()
    }

    private var footerBar: some View {
        HStack {
            Button { open("statistics") } label: {
                HStack(spacing: 4) {
                    Text("Today \(formatDuration(store.todayTotal))")
                    if store.streak.current > 0 {
                        Label("\(store.streak.current)", systemImage: "flame.fill")
                            .foregroundStyle(theme.streak)
                            .accessibilityLabel("\(store.streak.current) day streak")
                    }
                }
                .font(.system(size: 13.2)).foregroundStyle(.secondary)
                .frame(minHeight: 26)
                .contentShape(Rectangle())
            }
            .springButtonStyle()
            .contextMenu {
                Button("Reset Today…") { withExpandCollapse { confirmingResetToday = true } }
                    .disabled(!canResetToday)
            }
            Spacer()
            Menu {
                Button("History") { open("history") }
                Button("Statistics") { open("statistics") }
                Divider()
                Button("Settings") { open("settings") }
                Divider()
                Button("Quit Flowmodora") { NSApplication.shared.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 15.6))
                    .frame(minWidth: 26, minHeight: 26)
                    .contentShape(Rectangle())
            }
                .menuStyle(.borderlessButton)
        }
    }

    private var phaseTitle: String {
        switch store.timer.phase {
        case .focus, .pausedFocus: return store.timer.mode == .flowmodoro ? "Focused" : "Focus"
        case .breakTimer, .pausedBreak: return store.timer.snapshot.breakKind == .long ? "Long Break" : "Break"
        case .suggestedBreak: return "Break ready"
        case .idle: return "Ready to focus"
        }
    }
}
