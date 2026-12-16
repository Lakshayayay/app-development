import SwiftUI

/// Every section reads only the AppStore properties it needs (dailyTotals,
/// streak, sessionValues, …) — @Observable tracks access per-property, so a
/// timer tick (store.timer.now) never invalidates this screen: nothing here
/// touches it.
struct StatisticsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var period: StatisticsPeriod = .week

    var body: some View {
        // Everything that scales with history is derived here, once per store
        // write or period change, and passed down as plain values. The sections
        // own their hover/selection state, so a pointer move re-runs only them.
        let values = StatisticsEngine.filteredSessions(store.sessionValues, period: period)
        let goal = store.settings.dailyFocusGoal
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HeroRow()
                    .arrive(0)
                HeatmapSection(cells: HeatmapCell.pastYear(store.dailyTotals), goal: goal)
                    .arrive(1)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Focus cadence · \(periodName)").font(.headline)
                        Spacer()
                        Picker("Period", selection: $period) {
                            ForEach(StatisticsPeriod.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                    }
                    ProgressSection(
                        daily: StatisticsEngine.dailyFocus(store.sessionValues, period: period),
                        summary: StatisticsEngine.summary(values),
                        goal: goal
                    )
                    .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: period)
                }
                .padding(16)
                .flowCard()
                .arrive(2)
                TaskBreakdownSection(bars: taskBars(values))
                    .arrive(3)
            }
            .padding(24)
        }
        .navigationTitle("Statistics")
        .frame(minWidth: 680, minHeight: 720)
    }

    private var periodName: String {
        switch period {
        case .week: "This week"
        case .month: "This month"
        case .year: "This year"
        case .total: "All time"
        }
    }

    private func taskBars(_ values: [FocusSessionValue]) -> [TaskBar] {
        // Subtask time is already folded into its domain here.
        let sorted = StatisticsEngine.domainTotals(values, parentOf: store.parentOf)
        var bars = sorted.prefix(8).map { TaskBar(name: store.taskTitle(for: $0.taskID), duration: $0.total) }
        let other = sorted.dropFirst(8).reduce(0) { $0 + $1.total }
        if other > 0 { bars.append(TaskBar(name: "Other", duration: other)) }
        return bars
    }
}

struct TaskBar: Identifiable, Equatable {
    let name: String
    let duration: TimeInterval
    var id: String { name }
}

// MARK: - Hero row

private struct HeroRow: View {
    @Environment(\.flowTheme) private var theme
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Ring and numbers start at zero and run up once, when the window opens.
    @State private var counted = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 8) {
                ProgressRing(progress: counted ? todayProgress : 0, lineWidth: 8)
                    .frame(width: 64, height: 64)
                    .overlay {
                        Text(formatDuration(counted ? store.todayTotal : 0, style: .minutes))
                            .font(.caption.weight(.semibold))
                            .contentTransition(.numericText())
                    }
                Text(todayProgress >= 1 ? "Today · Goal met" : "Today")
                    .font(.caption)
                    .foregroundStyle(todayProgress >= 1 ? theme.flow : theme.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 12)
            .flowCard()

            StatTile(
                title: "Streak",
                value: "\(counted ? store.streak.current : 0) day\(store.streak.current == 1 ? "" : "s")",
                detail: "Best \(store.streak.best)",
                symbol: store.streak.current > 0 ? "flame.fill" : "flame",
                tint: store.streak.current > 0 ? theme.streak : theme.secondary
            )
            .padding(12)
            .frame(maxHeight: .infinity, alignment: .top)
            .flowCard()
            StatTile(title: "This week", value: formatDuration(counted ? thisWeek : 0), detail: weekTrend, symbol: "calendar", tint: theme.flow)
                .padding(12)
                .frame(maxHeight: .infinity, alignment: .top)
                .flowCard()
        }
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { withAnimation(reduceMotion ? nil : .phase.delay(0.15)) { counted = true } }
    }

    private var todayProgress: Double {
        store.settings.dailyFocusGoal > 0 ? min(1, store.todayTotal / store.settings.dailyFocusGoal) : 0
    }

    private var weekRange: (this: [Date], last: [Date]) {
        let cal = Calendar.current
        let weekStart = cal.dateInterval(of: .weekOfYear, for: .now)?.start ?? cal.startOfDay(for: .now)
        let lastStart = cal.date(byAdding: .day, value: -7, to: weekStart) ?? weekStart
        let lastEnd = cal.date(byAdding: .day, value: -1, to: weekStart) ?? weekStart
        return (StatisticsEngine.days(from: weekStart, through: .now, calendar: cal),
                StatisticsEngine.days(from: lastStart, through: lastEnd, calendar: cal))
    }

    private var thisWeek: TimeInterval { weekRange.this.reduce(0) { $0 + (store.dailyTotals[$1] ?? 0) } }
    private var lastWeek: TimeInterval { weekRange.last.reduce(0) { $0 + (store.dailyTotals[$1] ?? 0) } }

    private var weekTrend: String {
        guard lastWeek > 0 else { return "—" }
        let change = Int(((thisWeek - lastWeek) / lastWeek * 100).rounded())
        return "\(change >= 0 ? "↑" : "↓")\(abs(change))% vs last week"
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var detail: String?
    var symbol: String?
    var tint: Color = .secondary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).foregroundStyle(tint) }
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(value)
                .font(.title3.monospacedDigit().weight(.medium))
                .contentTransition(.numericText())
            if let detail { Text(detail).font(.caption2).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A stripped-down version of the timer ring (Features/Popover/TimerView)
/// for a static value — no ticking clock, no phase-driven animation, so
/// they're kept separate rather than sharing one parameterized view.
private struct ProgressRing: View {
    @Environment(\.flowTheme) private var theme
    let progress: Double
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(theme.flow, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}
