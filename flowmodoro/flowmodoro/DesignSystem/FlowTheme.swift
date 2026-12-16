import SwiftUI

enum ThemeOption: String, CaseIterable, Identifiable {
    case purple, coffee, graphite, ocean, forest, rose

    static let preferenceKey = "flowmodora.theme"

    var id: Self { self }
    var title: String { rawValue.capitalized }

    init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .purple
    }

    /// The three Figma themes come with their own illustrations; the others
    /// tint the Graphite arc-and-orb (see ThemeArtwork).
    var hasOwnArtwork: Bool { self == .purple || self == .coffee || self == .graphite }
}

/// How much of the desktop shows through. Stored like the theme: a local
/// preference that backups don't carry.
enum GlassLevel: String, CaseIterable, Identifiable {
    case clear, frosted, solid

    static let preferenceKey = "flowmodora.glass"

    var id: Self { self }
    var title: String { rawValue.capitalized }

    init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .frosted
    }

    /// Strength of the theme's window color painted over the blur.
    var windowTint: Double {
        switch self {
        case .clear: 0.12
        case .frosted: 0.35
        case .solid: 1
        }
    }

    /// Opacity of cards and tiles.
    var surfaceFill: Double {
        switch self {
        case .clear: 0.35
        case .frosted: 0.55
        case .solid: 1
        }
    }
}

struct FlowThemePalette: Equatable {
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
    /// Opaque faint versions of the three phase accents, for pills and cards
    /// that carry text in the matching accent.
    var flowSoft: Color
    var pomodoroSoft: Color
    var restSoft: Color

    init(_ theme: ThemeOption, dark: Bool, glass: GlassLevel = .solid) {
        self.theme = theme
        // window, tile, primary, secondary, flow, pomodoro, rest, selected, track, border, onAccent, streak
        let hex: [UInt32] = switch (theme, dark) {
        case (.purple, false): [0xFAFAFC, 0xFFFFFF, 0x11131A, 0x555B6E, 0x6D4AFF, 0xA9402C, 0x28654C, 0xEAE6FF, 0xDAD8E2, 0xC9C5D2, 0xFFFFFF, 0x995506]
        case (.purple, true): [0x161822, 0x222636, 0xF5F7FC, 0xA3AAC0, 0xA58FFF, 0xFF9377, 0x76DDB4, 0x2A244D, 0x42465A, 0x5A6078, 0x161822, 0xFBBF24]
        case (.coffee, false): [0xF6F1EA, 0xFBF8F4, 0x29211C, 0x60554C, 0x70482F, 0x9D5038, 0x47644E, 0xEBDDCF, 0xCFC5B9, 0xCBBFB2, 0xFFFFFF, 0x8A5936]
        case (.coffee, true): [0x302923, 0x39312B, 0xF8F1E9, 0xD2C4B8, 0xD5AA84, 0xE49E86, 0xAAC4A7, 0x524031, 0x584C42, 0x806D5D, 0x271F19, 0xD7B182]
        case (.graphite, false): [0xF2F3F5, 0xFAFAFB, 0x21252A, 0x525960, 0x515966, 0x736187, 0x506B61, 0xDFE3E8, 0xCDD1D6, 0xC6CAD0, 0xFFFFFF, 0x625F69]
        case (.graphite, true): [0x202225, 0x2B2D30, 0xF2F3F4, 0xC4C8CD, 0xC0C8D1, 0xC5ADD6, 0xADC8BB, 0x3C424A, 0x4D5259, 0x727980, 0x202328, 0xC1B9C9]
        case (.ocean, false): [0xF4F8FB, 0xFFFFFF, 0x0F1B26, 0x4B5C6B, 0x0B63B0, 0x9F4A2C, 0x1F6A5C, 0xD9E8F6, 0xD0DAE3, 0xC0CCD6, 0xFFFFFF, 0x8A5A0C]
        case (.ocean, true): [0x121C26, 0x1C2935, 0xF2F7FB, 0xA5B6C6, 0x7CC0FF, 0xFFA27F, 0x7FDCC4, 0x1F3A54, 0x3A4A59, 0x566879, 0x0E1822, 0xF5C451]
        case (.forest, false): [0xF4F8F4, 0xFFFFFF, 0x14201A, 0x4E5E54, 0x2A6B45, 0x9D4B2A, 0x2B6373, 0xDCEBDF, 0xD0DBD2, 0xC0CCC3, 0xFFFFFF, 0x85590F]
        case (.forest, true): [0x141D18, 0x1F2A23, 0xF2F8F3, 0xA9BBAF, 0x86D6A0, 0xFFA680, 0x8CCBE0, 0x26402F, 0x3D4C42, 0x5A6B60, 0x101A14, 0xF0C65A]
        case (.rose, false): [0xFCF6F8, 0xFFFFFF, 0x26141B, 0x6A5460, 0xB0305F, 0x8F4A16, 0x2B6657, 0xF8DEE7, 0xE4D5DB, 0xD3C2C9, 0xFFFFFF, 0x8A5709]
        case (.rose, true): [0x231820, 0x30222B, 0xFBF3F6, 0xCBB3BE, 0xFF9CBD, 0xFFB27A, 0x86DAB9, 0x4A2A38, 0x53404A, 0x725B66, 0x22121A, 0xF5C763]
        }

        func color(_ value: UInt32) -> Color {
            Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
        }

        /// 8% of the accent over the solid tile.
        func soft(_ accent: UInt32) -> Color {
            let channels = [16, 8, 0].map { shift in
                (Double((accent >> UInt32(shift)) & 255) * 0.08 + Double((hex[1] >> UInt32(shift)) & 255) * 0.92) / 255
            }
            return Color(red: channels[0], green: channels[1], blue: channels[2])
        }

        window = color(hex[0])
        tile = color(hex[1]).opacity(glass.surfaceFill)
        primary = color(hex[2])
        secondary = color(hex[3])
        flow = color(hex[4])
        pomodoro = color(hex[5])
        rest = color(hex[6])
        // Selection has to stay visible over any wallpaper.
        selected = color(hex[7]).opacity(max(0.75, glass.surfaceFill))
        track = color(hex[8])
        border = color(hex[9])
        onAccent = color(hex[10])
        streak = color(hex[11])
        flowSoft = soft(hex[4])
        pomodoroSoft = soft(hex[5])
        restSoft = soft(hex[6])
    }
}

extension EnvironmentValues {
    @Entry var flowTheme = FlowThemePalette(.purple, dark: false)
}

/// Theme, glass and appearance for one scene. Every scene goes through this,
/// so a change in Settings cross-fades all open windows together.
struct FlowThemeStyle: ViewModifier {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var isPopover = false

    func body(content: Content) -> some View {
        let glass = reduceTransparency ? .solid : store.glass
        let palette = FlowThemePalette(store.theme, dark: colorScheme == .dark, glass: glass)
        let styled = content
            .environment(\.flowTheme, palette)
            .tint(palette.flow)
            .foregroundStyle(palette.primary)
        Group {
            if isPopover {
                // The menu-bar window already is system glass; only tint it.
                styled.background(palette.window.opacity(glass.windowTint))
            } else {
                styled
                    .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                    .containerBackground(for: .window) {
                        ZStack {
                            if glass != .solid {
                                Rectangle()
                                    .fill(glass == .clear ? .ultraThinMaterial : .thinMaterial)
                                    // Otherwise macOS flattens it to grey the
                                    // moment the window loses focus.
                                    .materialActiveAppearance(.active)
                            }
                            palette.window.opacity(glass.windowTint)
                        }
                        .animation(reduceMotion ? nil : .phase, value: palette)
                    }
            }
        }
        .animation(reduceMotion ? nil : .phase, value: store.theme)
        .animation(reduceMotion ? nil : .phase, value: store.glass)
        .preferredColorScheme(preferredColorScheme)
    }

    private var preferredColorScheme: ColorScheme? {
        switch store.settings.appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension View {
    /// One scene root: themed, and with the store in its environment.
    func flowScene(_ store: AppStore, isPopover: Bool = false) -> some View {
        modifier(FlowThemeStyle(isPopover: isPopover)).environment(store)
    }
}
