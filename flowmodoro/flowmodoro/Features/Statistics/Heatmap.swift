import SwiftUI

struct HeatmapCell: Identifiable, Equatable {
    let date: Date
    let weekIndex: Int
    let weekday: Int
    let duration: TimeInterval
    var id: Date { date }

    /// 52 trailing weeks from a week start through today, in day order, so a
    /// cell's index is always `weekIndex * 7 + weekday`.
    static func pastYear(_ dailyTotals: [Date: TimeInterval], calendar: Calendar = .current, now: Date = .now) -> [HeatmapCell] {
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: -363, to: today) else { return [] }
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: start)?.start ?? start
        return StatisticsEngine.days(from: weekStart, through: today, calendar: calendar).map { day in
            let offset = calendar.dateComponents([.day], from: weekStart, to: day).day ?? 0
            return HeatmapCell(date: day, weekIndex: offset / 7, weekday: offset % 7, duration: dailyTotals[day] ?? 0)
        }
    }
}

extension HeatmapCell {
    /// Short month name for a week column that contains a month's 1st, else nil.
    static func monthLabel(for week: [HeatmapCell], calendar: Calendar = .current) -> String? {
        guard let first = week.first(where: { calendar.component(.day, from: $0.date) == 1 }) else { return nil }
        return calendar.shortMonthSymbols[calendar.component(.month, from: first.date) - 1]
    }
}

struct HeatmapSection: View {
    @Environment(\.flowTheme) private var theme
    let cells: [HeatmapCell]
    let goal: TimeInterval
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered: HeatmapCell?
    @State private var hasAppeared = false

    private static let gap: CGFloat = 3
    private static let labelWidth: CGFloat = 30
    /// The one opacity ramp: every cell and the legend read from it, so the
    /// color theme (the app's accent) can't drift between them.
    private static let levels: [Double] = [0.08, 0.3, 0.55, 0.8, 1.0]

    var body: some View {
        let weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        let today = Calendar.current.startOfDay(for: .now)
        let total = cells.reduce(0) { $0 + $1.duration }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Past year").font(.headline)
                Spacer()
                Text("\(formatDuration(total)) focused").font(.caption).foregroundStyle(.secondary)
            }
            VStack(spacing: Self.gap) {
                monthRow(weeks)
                ForEach(0..<7, id: \.self) { row in
                    HStack(spacing: Self.gap) {
                        Color.clear.frame(width: Self.labelWidth)
                            .overlay(alignment: .leading) {
                                if let label = weekdayLabel(row) { Text(label).font(.caption2).foregroundStyle(.secondary).fixedSize() }
                            }
                        ForEach(weeks.indices, id: \.self) { week in
                            if week * 7 + row < cells.count {
                                let cell = cells[week * 7 + row]
                                HeatmapDot(level: level(cell.duration), isToday: cell.date == today, isHovered: hovered == cell,
                                           hasAppeared: hasAppeared, animates: !reduceMotion, delay: Double(week) * 0.01,
                                           accent: theme.accent, outline: theme.secondary)
                                    .equatable()
                                    .contentShape(Rectangle().inset(by: -Self.gap / 2))
                                    .onHover { inside in
                                        // Moving between cells fires leave-then-enter; a stale leave must not clear the new cell.
                                        if inside { hovered = cell } else if hovered == cell { hovered = nil }
                                    }
                            } else {
                                Color.clear.aspectRatio(1, contentMode: .fit)
                            }
                        }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Past year focus heatmap")
            .accessibilityValue("\(formatDuration(total)) focused")
            HStack {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(hovered == nil ? theme.secondary : theme.accent)
                    .padding(.horizontal, hovered == nil ? 0 : 8)
                    .padding(.vertical, 3)
                    .background(hovered == nil ? Color.clear : theme.accentSoft, in: Capsule())
                Spacer()
                legend
            }
        }
        .padding(16)
        .flowCard()
        .onAppear { hasAppeared = true }
    }

    /// Month names sit over the week column holding the 1st; the text is an
    /// overlay, so it overflows right across the empty columns after it.
    private func monthRow(_ weeks: [[HeatmapCell]]) -> some View {
        HStack(spacing: Self.gap) {
            Color.clear.frame(width: Self.labelWidth)
            ForEach(weeks.indices, id: \.self) { week in
                Color.clear.frame(maxWidth: .infinity)
                    .overlay(alignment: .leading) {
                        if let label = HeatmapCell.monthLabel(for: weeks[week]) {
                            Text(label).font(.caption2).foregroundStyle(.secondary).fixedSize()
                        }
                    }
            }
        }
        .frame(height: 12)
    }

    private var legend: some View {
        HStack(spacing: 4) {
            Text("Less")
            ForEach(Self.levels, id: \.self) { opacity in
                RoundedRectangle(cornerRadius: 2).fill(theme.accent.opacity(opacity)).frame(width: 10, height: 10)
            }
            Text("More")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    /// Rows run from the locale's first weekday; label Mon/Wed/Fri-style rows 1, 3, 5.
    private func weekdayLabel(_ row: Int) -> String? {
        guard row % 2 == 1 else { return nil }
        let calendar = Calendar.current
        return calendar.shortWeekdaySymbols[(calendar.firstWeekday - 1 + row) % 7]
    }

    private var caption: String {
        guard let hovered else { return "Hover a day to see its total." }
        return "\(hovered.date.formatted(date: .abbreviated, time: .omitted)) · \(formatDuration(hovered.duration))"
    }

    private func level(_ duration: TimeInterval) -> Double {
        guard goal > 0 else { return duration > 0 ? 0.6 : Self.levels[0] }
        switch duration {
        case 0: return Self.levels[0]
        case ..<(goal / 2): return Self.levels[1]
        case ..<goal: return Self.levels[2]
        case ..<(goal * 2): return Self.levels[3]
        default: return Self.levels[4]
        }
    }
}

/// One day. Equatable so a hover change re-renders only the two cells involved.
private struct HeatmapDot: View, Equatable {
    let level: Double
    let isToday: Bool
    let isHovered: Bool
    let hasAppeared: Bool
    let animates: Bool
    let delay: Double
    let accent: Color
    let outline: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(accent.opacity(level))
            .overlay {
                // Static ring: marks "now" without an endless pulse pulling focus.
                if isToday { RoundedRectangle(cornerRadius: 4).strokeBorder(accent, lineWidth: 1.5).padding(-2) }
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if isHovered { RoundedRectangle(cornerRadius: 3).strokeBorder(outline.opacity(0.65)) }
            }
            .opacity(hasAppeared ? 1 : 0)
            .animation(animates ? .easeOut(duration: 0.18).delay(delay) : nil, value: hasAppeared)
            .animation(animates ? .easeOut(duration: 0.1) : nil, value: isHovered)
    }
}
