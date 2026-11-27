import DeadwaxCore
import SwiftUI

// What is left of the app's first button faces (Phase 4, slice 3b - phase4-library.md 2.8; James: "the color of the
// play button on the album page doesn't show the play icon"). The primary (PrimaryFace) and the secondary pill
// (SecondaryPill) that replaced `.borderedProminent` and `.bordered` are gone (R17's review): every button they drew is
// the look's (DWButtonStyle), whose phone purple is PrimaryButton's own (DWPalette's phonePrimary*, held to theme.css by
// tests/test_ios_palette.py). Kept: the primary's solid purple and label colour, the pull's armed disc's (3.5), and the
// circle face - which nothing draws now either (the Library's top draws its own, PhoneTop's PhoneCircleFace), left to a
// slice of its own, as the review named only the two.

extension Palette {
    /// --dw-text: the primary's label and glyph - the pull's armed glyph.
    static let primaryLabel = colour(PrimaryButton.label)
    /// The primary's purple, solid - the gradient's foot: the pull's armed disc (3.5).
    static let primary = colour(PrimaryButton.bottom)
}

/// (the squared look, 14 Nov) The Library's two buttons at its top - Find's magnifying glass and the ••• - as circles:
/// James, "but the search button and options button at the top can be circles". The secondary face (the look button's
/// gradient, edge and highlight, turned over while pressed) drawn round, 36 pt in a 44 pt target, its glyph in the
/// secondary's label colour. For a Menu too (`.menuStyle(.button)`, whose label takes the button style in use). Its
/// glyph grows with the text to the largest standard size and holds there; a long press then shows it large.
struct CircleFace: ButtonStyle {
    /// The face's side, and the target round it.
    static let face: CGFloat = 36
    static let target: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        CircleFaceBody(label: configuration.label, pressed: configuration.isPressed)
    }
}

private struct CircleFaceBody<Label: View>: View {
    let label: Label
    let pressed: Bool

    @Environment(\.isEnabled) private var isEnabled

    private static var hairline: CGFloat { 1 }

    var body: some View {
        let face = CircleFace.face
        label
            .font(Typeface.symbol(.body).weight(.semibold))
            .imageScale(.medium)
            .foregroundStyle(Palette.onSecondary)
            .frame(width: face, height: face)
            .background(Circle().fill(pressed ? Palette.secondaryFillPressed : Palette.secondaryFill))
            .overlay(alignment: .top) {
                // the highlight: a line inside the top edge, following the circle (ButtonFace's, round)
                Circle().inset(by: Self.hairline * 1.5)
                    .stroke(Palette.highlight, lineWidth: Self.hairline)
                    .mask(alignment: .top) { Rectangle().frame(height: face / 3) }
            }
            .overlay(Circle().strokeBorder(Palette.secondaryEdge, lineWidth: Self.hairline))
            .opacity(isEnabled ? 1 : Palette.off)
            .frame(width: CircleFace.target, height: CircleFace.target)
            .contentShape(Rectangle())
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
