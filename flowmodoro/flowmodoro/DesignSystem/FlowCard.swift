import SwiftUI

private struct FlowCard: ViewModifier {
    @Environment(\.flowTheme) private var theme
    let fill: Color?
    let border: Color?

    func body(content: Content) -> some View {
        content
            .background(fill ?? theme.tile, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(border ?? theme.border)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// The one card look. Pass `fill` and `border` for a phase-tinted card.
    func flowCard(fill: Color? = nil, border: Color? = nil) -> some View {
        modifier(FlowCard(fill: fill, border: border))
    }
}
