import SwiftUI

/// A top-level task (domain) plus its collapsible checklist of subtasks.
/// Subtasks are plain FocusTasks with `parentID` set — see AppStore.subtasks.
struct TaskGroup: View {
    @Environment(AppStore.self) private var store
    let task: FocusTask
    @State private var isExpanded = false
    @State private var addingSubtask = false

    private var children: [FocusTask] { store.subtasks[task.id] ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            TaskRow(task: task, isExpanded: $isExpanded, onAddSubtask: {
                withExpandCollapse {
                    addingSubtask = true
                    isExpanded = true
                }
            })
            if isExpanded {
                VStack(spacing: 2) {
                    ForEach(children) { child in
                        TaskRow(task: child, isExpanded: .constant(false), onAddSubtask: nil)
                            .padding(.leading, 30)
                    }
                    if addingSubtask {
                        NewTaskInlineView(showingNewTask: $addingSubtask, prompt: "Add a subtask…", keepsOpen: true) { title in
                            withExpandCollapse { store.createTask(title: title, parentID: task.id) }
                        }
                        .padding(.leading, 30)
                    }
                }
                .transition(.expandCollapse)
            }
        }
        .dropdownClip()
    }
}

/// Selectable, completable row shown in the popover's inline task list —
/// checkbox to complete, title, and today/total focused time (adding the
/// running task's or subtask's live elapsed time on top of AppStore's cached
/// totals). Used for both top-level tasks (domains) and subtasks.
struct TaskRow: View {
    @Environment(\.flowTheme) private var theme
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var confirmingDelete = false
    @State private var isHovered = false
    let task: FocusTask
    /// Only meaningful (and shown) for a top-level task with subtasks.
    @Binding var isExpanded: Bool
    /// Set only for a top-level task's own row — nil for a subtask row.
    var onAddSubtask: (() -> Void)?

    private var isSelected: Bool { store.settings.selectedTaskID == task.id }
    private var isTiming: Bool { store.isTiming(task) }
    private var liveElapsed: TimeInterval {
        guard isTiming else { return 0 }
        return store.timer.focusDuration(at: store.timer.now)
    }
    private var subtaskCount: Int { store.subtasks[task.id]?.count ?? 0 }
    private var isDomain: Bool { task.parentID == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            row
            if confirmingDelete {
                deleteConfirmation.transition(.expandCollapse)
            }
        }
        .dropdownClip()
    }

    private var row: some View {
        HStack(spacing: 8) {
            Button { store.toggleTask(task) } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.isCompleted ? theme.flow : theme.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .springButtonStyle()
            .accessibilityLabel(task.isCompleted ? "Mark \(task.title) incomplete" : "Complete \(task.title)")

            Button { store.selectTask(task) } label: {
                HStack(spacing: 8) {
                    Text(task.title)
                        .font(.subheadline)
                        .strikethrough(task.isCompleted)
                        .foregroundStyle(task.isCompleted ? .secondary : .primary)
                        .lineLimit(1)
                    if isDomain && subtaskCount > 0 {
                        Text("\(completedSubtaskCount)/\(subtaskCount)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(theme.flow)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(theme.flowSoft, in: Capsule())
                    }
                    Spacer(minLength: 8)
                    Text(timeLabel)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isTiming ? theme.primary : theme.secondary)
                        .help("\(formattedToday) today · \(formattedTotal) total")
                }
                .contentShape(Rectangle())
            }
            .springButtonStyle()
            // Same rule the old tap-gesture guard enforced.
            .disabled(task.isCompleted || (store.timer.isActive && !isSelected))
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            // Reserved slot on every row so the time column stays aligned;
            // only a domain with subtasks gets a visible, hit-testable chevron.
            Button { withExpandCollapse { isExpanded.toggle() } } label: {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 16, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(isDomain && subtaskCount > 0 ? 1 : 0)
            .disabled(!(isDomain && subtaskCount > 0))
            .accessibilityHidden(!(isDomain && subtaskCount > 0))
        }
        .padding(.vertical, 2) // was 5: the 22 pt checkbox target keeps the row height the same
        .padding(.horizontal, 3)
        .background(isSelected ? theme.selected : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .fill(theme.flow.opacity(isHovered ? 0.05 : 0))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .overlay {
            if isTiming {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(theme.flow)
                    .allowsHitTesting(false)
            }
        }
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: isHovered)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isSelected)
        .contextMenu {
            if let onAddSubtask {
                Button("Add Subtask") { onAddSubtask() }
            }
            Button("Reset Time") { store.resetTime(task) }
                .disabled(isTiming || (store.taskTotals[task.id]?.total ?? 0) <= 0)
            Divider()
            // Plain, not .destructive: keeps the menu in the app's quiet palette.
            // The inline confirmation below is the safeguard.
            Button(isDomain ? "Delete Task" : "Delete Subtask", systemImage: "trash") {
                withExpandCollapse { confirmingDelete = true }
            }
            .disabled(!store.canDelete(task))
        }
    }

    /// Inline, not .confirmationDialog: a dialog is its own window, and a
    /// MenuBarExtra window closes the moment another window takes focus —
    /// so the popover vanished behind the dialog.
    private var deleteConfirmation: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(deleteQuestion)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            HStack {
                Text("Logged time stays in History.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button("Cancel") { withExpandCollapse { confirmingDelete = false } }
                    .buttonStyle(.plain)
                    .font(.subheadline)
                Button("Delete") { withExpandCollapse { store.deleteTask(task) } }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .font(.callout) // the small control's 11 pt label, +10%
                    .disabled(!store.canDelete(task))
            }
        }
        .padding(8)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }

    private var deleteQuestion: String {
        guard subtaskCount > 0 else { return "Delete “\(task.title)”?" }
        return "Delete “\(task.title)” and its \(subtaskCount) subtask\(subtaskCount == 1 ? "" : "s")?"
    }

    private var completedSubtaskCount: Int {
        (store.subtasks[task.id] ?? []).filter(\.isCompleted).count
    }

    private var formattedToday: String {
        let totals = store.taskTotals[task.id]
        return formatDuration((totals?.today ?? 0) + liveElapsed)
    }

    private var formattedTotal: String {
        let totals = store.taskTotals[task.id]
        return formatDuration((totals?.total ?? 0) + liveElapsed)
    }

    private var timeLabel: String {
        formattedToday == formattedTotal ? formattedToday : "\(formattedToday) · \(formattedTotal)"
    }
}

struct NewTaskInlineView: View {
    @Binding var showingNewTask: Bool
    var prompt = "What are you focusing on?"
    /// Subtasks only: Enter adds and clears the field instead of closing it,
    /// so a whole checklist can be typed in one go. Esc still closes it.
    var keepsOpen = false
    let onSave: (String) -> Void
    @State private var title = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack {
            TextField(prompt, text: $title)
                .textFieldStyle(.roundedBorder)
                .focused($isFocused)
                .onSubmit(save)
            Button("Cancel") { withExpandCollapse { showingNewTask = false } }.buttonStyle(.plain).font(.caption)
            Button("Create") { save() }
                .buttonStyle(.glassProminent)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.top, 8)
        .onExitCommand { withExpandCollapse { showingNewTask = false } }
        .task { isFocused = true }
    }

    private func save() {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        onSave(title)
        if keepsOpen {
            title = ""
            isFocused = true
        } else {
            withExpandCollapse { showingNewTask = false }
        }
    }
}
