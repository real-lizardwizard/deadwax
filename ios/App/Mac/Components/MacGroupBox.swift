import DeadwaxCore
import SwiftUI

/// A group box (dw.css's .group and its .legend - the Mac redesign, slice R1, notes/ios.md "The Mac redesign, slice R1:
/// the frame and the shared pieces"): drawn, since SwiftUI's GroupBox is the system's. A box's corners in the line's
/// edge, its legend set into the top edge on the ground behind it (`ground`: the panel's, or the page's - .group.onbg) -
/// the legend standing 8 above the box, which whatever holds it leaves room for. VoiceOver reads the legend as the
/// group's heading. (Info sorted, 2 Dec - James, 1 Dec: "can we make the titles more distinct from the text?", then
/// "Yes, adopt them") `loud`: Info's boxes alone (`.dw.loud .group > .legend`), the title white and bold at 13
/// (Typeface.Mac.Loud.title); every other box keeps the small grey title, 11.5 semibold in the label colour.
struct MacGroupBox<Content: View>: View {
    let legend: String
    var ground: Color = DWPalette.panel
    var loud = false
    /// (Title Case, 2 Dec - notes/ios.md) The legend drawn as it is given - a name, or words a template titled around a
    /// name - where the caller says so; else titled here, once for every box.
    var asIs = false
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        // .group: padding 14px 12px 12px
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 12, trailing: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
        .overlay(alignment: .topLeading) {
            // .legend: top -9px, left 9px inside the 1 pt edge, padding 0 6px, 16 tall
            Text(asIs ? legend : legend.titled)
                .font(Typeface.Mac.text(loud ? Typeface.Mac.Loud.title : .label).weight(loud ? .bold : .semibold))
                .foregroundStyle(loud ? DWPalette.text : DWPalette.label)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .frame(height: 16)
                .background(ground)
                .offset(x: 10, y: -8)
                .accessibilityAddTraits(.isHeader)
        }
        .accessibilityElement(children: .contain)
    }
}
