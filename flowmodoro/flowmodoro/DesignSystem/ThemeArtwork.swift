import SwiftUI

/// Empty-state and Break Ready art. The Figma themes have their own; the
/// others tint the Graphite arc-and-orb with their accent.
struct ThemeArtwork: View {
    enum Moment: String { case empty = "Empty", rest = "Break" }

    @Environment(\.flowTheme) private var theme
    let moment: Moment

    var body: some View {
        let own = theme.theme.hasOwnArtwork
        Image("Theme" + (own ? theme.theme.title : "Graphite") + moment.rawValue)
            .resizable()
            .scaledToFit()
            .brightness(own ? 0 : 0.2)
            .colorMultiply(own ? .white : theme.flow)
            .accessibilityHidden(true)
    }
}
