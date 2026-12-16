import SwiftUI

enum ThemeOption: String, CaseIterable, Identifiable {
    case purple, coffee, graphite

    static let preferenceKey = "flowmodora.theme"

    var id: Self { self }
    var title: String { rawValue.capitalized }

    init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .purple
    }

    var artworkName: String { "Theme" + title }
}

struct FlowThemePalette {
    var theme: ThemeOption
    var window: Color
    var tile: Color
    var primary: Color
    var secondary: Color
    var flow: Color
    var pomodoro: Color
    var rest: Color
    var selected: Color
    var track: Color
    var border: Color
    var onAccent: Color
    var streak: Color

    init(_ theme: ThemeOption, dark: Bool) {
        self.theme = theme
        let colors: (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32)
        switch (theme, dark) {
        case (.purple, false):
            colors = (0xFAFAFC, 0xFFFFFF, 0x11131A, 0x555B6E, 0x6D4AFF, 0xA9402C, 0x28654C, 0xEAE6FF, 0xDAD8E2, 0xC9C5D2, 0xFFFFFF, 0x995506)
        case (.purple, true):
            colors = (0x161822, 0x222636, 0xF5F7FC, 0xA3AAC0, 0xA58FFF, 0xFF9377, 0x76DDB4, 0x2A244D, 0x42465A, 0x5A6078, 0x161822, 0xFBBF24)
        case (.coffee, false):
            colors = (0xF6F1EA, 0xFBF8F4, 0x29211C, 0x60554C, 0x70482F, 0x9D5038, 0x47644E, 0xEBDDCF, 0xCFC5B9, 0xCBBFB2, 0xFFFFFF, 0x8A5936)
        case (.coffee, true):
            colors = (0x302923, 0x39312B, 0xF8F1E9, 0xD2C4B8, 0xD5AA84, 0xE49E86, 0xAAC4A7, 0x524031, 0x584C42, 0x806D5D, 0x271F19, 0xD7B182)
        case (.graphite, false):
            colors = (0xF2F3F5, 0xFAFAFB, 0x21252A, 0x525960, 0x515966, 0x736187, 0x506B61, 0xDFE3E8, 0xCDD1D6, 0xC6CAD0, 0xFFFFFF, 0x625F69)
        case (.graphite, true):
            colors = (0x202225, 0x2B2D30, 0xF2F3F4, 0xC4C8CD, 0xC0C8D1, 0xC5ADD6, 0xADC8BB, 0x3C424A, 0x4D5259, 0x727980, 0x202328, 0xC1B9C9)
        }

        func color(_ hex: UInt32) -> Color {
            Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
        }

        window = color(colors.0)
        tile = color(colors.1)
        primary = color(colors.2)
        secondary = color(colors.3)
        flow = color(colors.4)
        pomodoro = color(colors.5)
        rest = color(colors.6)
        selected = color(colors.7)
        track = color(colors.8)
        border = color(colors.9)
        onAccent = color(colors.10)
        streak = color(colors.11)
    }
}

extension EnvironmentValues {
    @Entry var flowTheme = FlowThemePalette(.purple, dark: false)
}

struct FlowThemeStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let theme: ThemeOption
    var isPopover = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let palette = FlowThemePalette(theme, dark: colorScheme == .dark)
        content
            .environment(\.flowTheme, palette)
            .tint(palette.flow)
            .foregroundStyle(palette.primary)
            .background(palette.window.opacity(isPopover && !reduceTransparency ? 0.88 : 1))
    }
}
