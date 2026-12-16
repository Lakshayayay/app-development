import SwiftUI

struct HistoryView: View {
    @Environment(\.flowTheme) private var theme
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pendingDelete: FocusSessionRecord?

    /// store.sessions is already newest first, and grouping keeps that order.
    private var days: [(day: Date, sessions: [FocusSessionRecord])] {
        let grouped = Dictionary(grouping: store.sessions) { Calendar.current.startOfDay(for: $0.startedAt) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }

    private func dayTitle(_ day: Date) -> String {
        let full = day.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
        if Calendar.current.isDateInToday(day) { return "Today, \(full)" }
        if Calendar.current.isDateInYesterday(day) { return "Yesterday, \(full)" }
        return full
    }

    private func timeRange(_ session: FocusSessionRecord) -> String {
        let start = session.startedAt.formatted(date: .omitted, time: .shortened)
        guard let end = session.endedAt else { return start }
        return "\(start) – \(end.formatted(date: .omitted, time: .shortened))"
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(days, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(dayTitle(group.day)).foregroundStyle(theme.secondary)
                            Spacer()
                            Text(formatDuration(store.dailyTotals[group.day] ?? 0))
                                .fontWeight(.medium)
                                .monospacedDigit()
                        }
                        .font(.subheadline)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                        VStack(spacing: 4) {
                            ForEach(group.sessions) { session in row(session) }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .flowCard()
                    }
                }
            }
            .padding(20)
        }
        .overlay { if store.sessions.isEmpty { ContentUnavailableView("No sessions yet", systemImage: "clock", description: Text("Completed focus sessions will appear here.")) } }
        .confirmationDialog(
            "Delete this session?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { session in
            Button("Delete", role: .destructive) {
                withAnimation(reduceMotion ? nil : .phase) { store.deleteSession(session) }
            }
        } message: { session in
            Text("\(formatDuration(session.focusedDuration)) of \(store.taskTitle(for: session.taskID)) on \(session.startedAt.formatted(date: .abbreviated, time: .shortened)). This can’t be undone.")
        }
        .navigationTitle("History").frame(minWidth: 420, minHeight: 420)
    }

    private func row(_ session: FocusSessionRecord) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.taskTitle(for: session.taskID)).font(.body.weight(.medium))
                Text(timeRange(session)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(formatDuration(session.focusedDuration)).font(.body.monospacedDigit())
                Text(session.mode.title).font(.caption)
                    .foregroundStyle(session.mode == .flowmodoro ? theme.flow : theme.pomodoro)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(session.mode == .flowmodoro ? theme.flowSoft : theme.pomodoroSoft, in: Capsule())
            }
            Button { pendingDelete = session } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Delete session")
                .accessibilityLabel("Delete session")
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .contextMenu { Button("Delete Session…") { pendingDelete = session } }
    }
}
