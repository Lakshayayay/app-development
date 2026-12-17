import SwiftUI

/// Empty-state art. The Figma themes have their own; the
/// others tint the Graphite arc-and-orb with their accent.
struct ThemeArtwork: View {
    @Environment(\.flowTheme) private var theme

    var body: some View {
        let own = theme.theme.hasOwnArtwork
        Image("Theme" + (own ? theme.theme.title : "Graphite") + "Empty")
            .resizable()
            .scaledToFit()
            .brightness(own ? 0 : 0.2)
            .colorMultiply(own ? .white : theme.accent)
            .accessibilityHidden(true)
    }
}
