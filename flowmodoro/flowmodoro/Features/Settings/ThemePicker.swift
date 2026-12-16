import SwiftUI

/// Every theme drawn in its own colors. One click applies it to all windows.
struct ThemePicker: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(ThemeOption.allCases) { option in
                ThemeCard(
                    title: option.title,
                    palette: FlowThemePalette(option, dark: colorScheme == .dark),
                    isSelected: store.theme == option
                ) { store.setTheme(option) }
            }
        }
    }
}

private struct ThemeCard: View {
    let title: String
    let palette: FlowThemePalette
    let isSelected: Bool
    let select: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        Button(action: select) {
            VStack(spacing: 8) {
                ZStack {
                    Circle().stroke(palette.track, lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: 0.68)
                        .stroke(palette.flow, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    HStack(spacing: 3) {
                        Circle().fill(palette.pomodoro)
                        Circle().fill(palette.rest)
                    }
                    .frame(width: 17, height: 7)
                }
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(title).font(.caption.weight(isSelected ? .semibold : .regular))
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill").font(.caption2).foregroundStyle(palette.flow)
                    }
                }
                .foregroundStyle(palette.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(palette.window, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isSelected ? palette.flow : palette.border.opacity(isHovered ? 1 : 0.5),
                                  lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .springButtonStyle()
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .snap, value: isSelected)
        .accessibilityLabel("\(title) theme")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
