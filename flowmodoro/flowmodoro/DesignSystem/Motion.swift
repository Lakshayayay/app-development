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

/// The popover content settles in from the top each time it opens. Keyframes
/// rest at "visible", so content can never be left hidden if this doesn't run.
private struct SettleIn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openings = 0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: 1.0, trigger: openings) { view, progress in
                view
                    .opacity(progress)
                    .scaleEffect(0.97 + 0.03 * progress, anchor: .top)
            } keyframes: { _ in
                MoveKeyframe(0.0)
                SpringKeyframe(1.0, duration: 0.3, spring: .snappy)
            }
            .onAppear { if !reduceMotion { openings += 1 } }
    }
}

/// Cards arrive one after another when a window opens.
private struct Arrive: ViewModifier {
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasArrived = false

    func body(content: Content) -> some View {
        content
            .opacity(hasArrived || reduceMotion ? 1 : 0)
            .offset(y: hasArrived || reduceMotion ? 0 : 10)
            .onAppear { withAnimation(.phase.delay(Double(order) * 0.06)) { hasArrived = true } }
    }
}

extension View {
    func settleIn() -> some View { modifier(SettleIn()) }
    func arrive(_ order: Int) -> some View { modifier(Arrive(order: order)) }
}

/// The selected task row reports its bounds; one highlight behind the whole
/// list draws there, so it slides from row to row instead of blinking.
struct SelectionBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

struct SelectionHighlight: View {
    @Environment(\.flowTheme) private var theme
    let anchor: Anchor<CGRect>?

    var body: some View {
        GeometryReader { proxy in
            if let anchor {
                let row = proxy[anchor]
                RoundedRectangle(cornerRadius: 6)
                    .fill(theme.selected)
                    .frame(width: row.width, height: row.height)
                    .offset(x: row.minX, y: row.minY)
            }
        }
    }
}
