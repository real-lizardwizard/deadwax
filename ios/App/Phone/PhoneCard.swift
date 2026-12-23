import DeadwaxCore
import SwiftUI

/// A card (dw.css's .card - the redesign, slice R1b, notes/ios.md "The redesign, slice R1b: the shared look, and the
/// phone's pieces"): a download on its way and a notice on Requests (R8), the Library's refresh problem (R1c) - the
/// drawing's Sources and sign-in cards are their own slices'. (R1c - notes/ios.md "The redesign, slice R1c: the phone
/// is flat (2026-11-25)"; James, 25 Nov: "everything should just look like it's part of the interface, not laid on
/// top") No face: what it holds sits on the page, 14 above and below and none at its sides,
/// over a hairline (#1c1b22) under the whole card - a row of the page, as `.dw.ph .card` draws it. (F4c) `ruled` false: a
/// card whose foot follows it (PhoneCardFoot), which draws the hairline under both.
struct PhoneCard<Content: View>: View {
    var ruled = true
    @ViewBuilder let content: Content

    var body: some View {
        content
            // .dw.ph .card: padding 14px 0, border-bottom 1px solid #1c1b22, background none
            .padding(.vertical, CGFloat(PhoneLook.cardPadding))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { if ruled { DWRule(colour: DWPalette.cardRule) } }
    }
}

/// (F4c) What stands under a card and isn't in its tap: a button of its own (Needs a look's Find Another Copy), over the
/// card's hairline, the card's own room under it.
struct PhoneCardFoot<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.bottom, CGFloat(PhoneLook.cardPadding))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.cardRule) }
    }
}

/// A group (.group, .group > .legend): (R1c) no face and no edge - its heading over its rows, at 13 and semibold in the
/// second colour at the group's leading edge, a header for VoiceOver, standing in the 28 of room the group keeps above
/// itself; the rows at the page's own sides. Its rows (DWFieldRow's, PhoneKV, PhoneGo) each draw their hairline under
/// them, which separate them as the panel did; the last one's falls under the group's foot, clipped, as
/// `.field:last-child` draws none. (Info sorted, 2 Dec - James, 1 Dec: "the info in "about" could be organized a bit
/// better overall"; iInfoSorted.dc.html) `loud`: Info's groups, their heading white at 16 (Typeface.Phone's
/// `infoLegend`, semibold) standing 29 above the group - the room above each the stack of Info's groups' (InfoGroups),
/// so none of its own. (Info sorted's review) Either heading is placed by its baseline on the line it is drawn on
/// (PhoneLegend.legendPlace): the rows start where the drawing's do, `.group`'s margin-top under whatever is above.
struct PhoneGroup<Content: View>: View {
    var legend: String?
    var loud = false
    /// (Title Case, 2 Dec - notes/ios.md) The legend drawn as it is given - a name, or words a template titled around a
    /// name - where the caller says so; else titled here, once for every group.
    var asIs = false
    @ViewBuilder let content: Content

    var body: some View {
        let place = PhoneLegend.legendPlace(loud: loud)
        VStack(alignment: .leading, spacing: CGFloat(place.gap)) {
            if let legend {
                Text(asIs ? legend : legend.titled)
                    // .dw.ph .group > .legend: font-weight 600, left 0 - (Info sorted) Info's white at 16
                    .font(Typeface.Phone.text(loud ? .infoLegend : .legend).weight(.semibold))
                    .foregroundStyle(loud ? DWPalette.text : DWPalette.t2)
                    .lookHeight(PhoneLook.legendLine)
                    .padding(.leading, CGFloat(PhoneLook.legendSide))
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                content
            }
            // the last row's hairline under the foot, clipped
            .padding(.bottom, -1)
            .clipped()
            // .dw.ph .group: padding 2px 0, no border, no background
            .padding(.horizontal, CGFloat(PhoneLook.groupSide))
            .padding(.vertical, CGFloat(PhoneLook.groupEnds))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // .group: margin-top 28px, the legend standing in it - (Info sorted) Info's room is its stack's
        .padding(.top, loud ? 0 : CGFloat(legend == nil ? PhoneLook.groupAbove : PhoneLook.groupAbove - place.above))
    }
}

extension PhoneLegend {
    /// (Info sorted's review, 2 Dec) Where a group's heading stands here: on the phone, by the line it is drawn on -
    /// Typeface.wordsLine at its size, 13 (`legend`) or Info's 16 (`infoLegend`), held at 1.35 from iOS 26 - its
    /// baseline the drawing's (PhoneLegend.place). On the Mac (the pages it pushes under Settings) `lookHeight` holds
    /// the heading to the legend's 16 exactly, so it stands `lift` over the group as before.
    static func legendPlace(loud: Bool) -> Place {
        let lift = loud ? PhoneLook.infoLegendLift : PhoneLook.legendLift
        guard DWLook.here.grows else { return Place(above: lift, gap: lift - PhoneLook.legendLine) }
        let size = (loud ? Typeface.Phone.Size.infoLegend : .legend).scaled.points
        let line = Typeface.wordsLine(size)
        return place(size: Double(size), lift: lift, line: Double(line.height), baseline: Double(line.baseline))
    }
}

/// A fact's row (.kv): its label at the left, white, 116 wide at least, and its value at the right in the second colour -
/// 42 tall at least at the row's 16, on its hairline - the value on the label's first baseline, as `.kv` is (25 Nov).
/// (One typeface, the rest - 2 Dec: mac-redesign.md "a fact row has one typeface", and "Kept in the readout face") The
/// value is in the words' face at the row's 16, a number as much as a word, but for two kinds, which keep the readout
/// face (M PLUS 1 Code at the small 13, `.mono.s`): `path`, a value read letter by letter as a path is - Delete's
/// Folder, the server's address; and `ticks`, a number standing alone that changes as you watch it - the EQ's preamp,
/// as a band is dragged. One element for VoiceOver: its label, then its value.
struct PhoneKV: View {
    let label: String
    let value: String
    var path = false
    var ticks = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat(PhoneLook.kvGap)) {
            Text(label)
                .foregroundStyle(DWPalette.kvLabel)
                .frame(minWidth: CGFloat(PhoneLook.kvLabelWidth), alignment: .leading)
            Spacer(minLength: 0)
            if path || ticks {
                Text(value)
                    .font(Typeface.Phone.mono(.small))
                    .foregroundStyle(DWPalette.t2)
                    .multilineTextAlignment(.trailing)
            } else {
                Text(value)
                    .foregroundStyle(DWPalette.t2)
                    .multilineTextAlignment(.trailing)
            }
        }
        .font(Typeface.Phone.text(.row))
        .lookHeight(PhoneLook.kvRow)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        .accessibilityElement(children: .combine)
    }
}

/// A row that goes somewhere (.go): what it holds 8 apart at the row's 16, 46 tall at least on its hairline - a chevron
/// at its end the caller's (PhoneChevron). One element for VoiceOver unless the caller holds a control in it that must
/// be its own (`combined: false`).
struct PhoneGo<Content: View>: View {
    var combined = true
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: CGFloat(PhoneLook.goGap)) {
            content
        }
        .font(Typeface.Phone.text(.row))
        .foregroundStyle(DWPalette.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lookHeight(PhoneLook.goRow)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        .contentShape(Rectangle())
        .accessibilityElement(children: combined ? .combine : .contain)
    }
}

/// A row's way on: the chevron, in the third colour.
struct PhoneChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(Typeface.Phone.text(.small).weight(.semibold))
            .foregroundStyle(DWPalette.t3)
            .accessibilityHidden(true)
    }
}
