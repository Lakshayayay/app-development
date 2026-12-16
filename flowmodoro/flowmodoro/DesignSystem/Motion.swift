import AppKit
import SwiftUI

struct SpringButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(configuration.isPressed || reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    func springButtonStyle() -> some View {
        buttonStyle(SpringButtonStyle())
    }
}

/// The app's three springs. Nothing here bounces: overshoot belongs to motion
/// the user flicked, and this app has none.
extension Animation {
    /// Every dropdown in the popover (subtask checklists, the Completed
    /// section, the Pomodoro plan card).
    static var expandCollapse: Animation { .smooth(duration: 0.34) }
    /// Direct answers to a click: selection, button swaps, the + turning.
    static var snap: Animation { .snappy(duration: 0.22, extraBounce: 0) }
    /// A change of state: timer phase, theme, a card arriving.
    static var phase: Animation { .smooth(duration: 0.35) }
}

extension AnyTransition {
    /// Fade only, no translation — paired with `.dropdownClip()` on the
    /// container that's actually growing/shrinking. The moving edge of that
    /// container does the motion; the content underneath it just fades in
    /// or out, so it's uncovered/covered rather than sliding over whatever
    /// is below it.
    static var expandCollapse: AnyTransition { .opacity }
}

/// Toggles a dropdown's state inside one explicit animation, so the
/// dropdown itself, the rows below it, its chevron, and the popover's own
/// height all move together instead of the content fading while its
/// neighbors jump straight to their new position (the "floating text" bug).
/// Instant with Reduce Motion on.
@MainActor func withExpandCollapse(_ change: () -> Void) {
    withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .expandCollapse, change)
}

extension View {
    /// Clips to the container whose height is animating, so its content is
    /// uncovered/covered by that moving edge — the same mechanism the
    /// Pomodoro plan card's own tile already gave it "for free". 4pt of
    /// outward inset keeps a text field's focus ring from being cut off.
    func dropdownClip() -> some View { clipShape(Rectangle().inset(by: -4)) }
}
