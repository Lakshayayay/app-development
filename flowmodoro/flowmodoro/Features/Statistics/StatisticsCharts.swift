import Charts
import SwiftUI

private extension LinearGradient {
    /// The accent, lifted toward white at the top: more "pop" than a flat
    /// fill while staying the app's single accent hue in light and dark.
    static func barFill(_ accent: Color) -> LinearGradient {
        LinearGradient(colors: [accent.mix(with: .white, by: 0.15), accent], startPoint: .top, endPoint: .bottom)
    }
}

/// Readout for a selected mark: a Liquid Glass capsule floating over the
/// chart, like the popover's controls. Text stays in primary and secondary
/// colors, never the series color.
private struct ChartCallout: View {
    @Environment(\.flowTheme) private var theme
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 1) {
            Text(title).font(.callout.weight(.semibold).monospacedDigit())
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(theme.tile, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.border.opacity(0.55)))
    }
}

// MARK: - Progress (bars over the selected period)

struct ProgressSection: View {
    @Environment(\.flowTheme) private var theme
    let daily: [DailyFocus]
    let summary: FocusSummary
    let goal: TimeInterval
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedDay: Date?
    @State private var hasAppeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                StatTile(title: "Focus time", value: formatDuration(summary.total))
                StatTile(title: "Sessions", value: "\(summary.sessions)")
            }
            if daily.allSatisfy({ $0.duration == 0 }) {
                Text("Start a session to see your focus pattern.").foregroundStyle(.secondary)
            } else {
                Chart {
                    ForEach(daily) { day in
                        BarMark(x: .value("Day", day.date, unit: .day),
                                y: .value("Minutes", hasAppeared ? day.duration / 60 : 0))
                            .foregroundStyle(LinearGradient.barFill(theme.flow).opacity(barOpacity(day)))
                            .cornerRadius(4)
                    }
                    RuleMark(y: .value("Goal", goal / 60))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    if let match {
                        RuleMark(x: .value("Day", match.date, unit: .day))
                            .foregroundStyle(Color.secondary.opacity(0.25))
                            .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ChartCallout(title: formatDuration(match.duration),
                                             detail: match.date.formatted(.dateTime.month(.abbreviated).day()))
                            }
                    }
                }
                .frame(height: 160)
                .chartXSelection(value: Binding(
                    get: { selectedDay },
                    set: { date in
                        let day = date.map { Calendar.current.startOfDay(for: $0) }
                        if day != selectedDay { selectedDay = day }
                    }
                ))
                .onAppear {
                    // Bars rise from the baseline once per window open.
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.2)) { hasAppeared = true }
                }
            }
        }
    }

    private var match: DailyFocus? {
        selectedDay.flatMap { day in daily.first { $0.date == day } }
    }

    private func barOpacity(_ day: DailyFocus) -> Double {
        let base = day.duration >= goal ? 1 : 0.45
        guard let match else { return base }
        return match.date == day.date ? 1 : base * 0.5
    }
}

// MARK: - By task

struct TaskBreakdownSection: View {
    @Environment(\.flowTheme) private var theme
    let bars: [TaskBar]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By task").font(.headline)
            if bars.isEmpty {
                Text("No sessions in this period yet.").foregroundStyle(.secondary)
            } else {
                Chart(bars) { bar in
                    BarMark(x: .value("Minutes", bar.duration / 60), y: .value("Task", bar.name))
                        .foregroundStyle(theme.flow.gradient)
                        .cornerRadius(6)
                        .annotation(position: .trailing, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            Text(formatDuration(bar.duration)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                }
                .chartXAxis(.hidden) // every bar is labelled directly
                .frame(height: CGFloat(bars.count) * 48 + 12)
            }
        }
    }
}
