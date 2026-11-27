import DeadwaxCore
import SwiftUI

/// (The panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)") What the EQ's
/// pushed pages are drawn from - Preset, Correction and its search, an AutoEq profile, a filter's editor, an import's
/// preview and the name sheet - on either device: flat on the phone (R1c: PhoneGroup's headings over rows on hairlines,
/// on the EQ page's own ground), and on the Mac the dock's groups (DockGroup's `.group`, the dock's type and sizes, on the
/// panel's ground), as the Mac's EQ page draws them. A file both devices draw can't name App/Mac (test_ios_mac_reach),
/// so the Mac's halves are the dock's pieces (Player/MacPanels.swift's DockGroup, DockType, DockLook).
enum EQPageLook {
    /// The phone's page: 16 in from each side (the EQ page's own), its foot under it (the drawing's).
    static let phoneSide: CGFloat = 16
    static let phoneFoot: CGFloat = 34
    /// The Mac's: 14 round the page and between its parts (Downloaded.dc.html's EQ panel, `padding: 14px; gap: 14px`).
    static let macSide: CGFloat = 14
    /// The well round a curve on the Mac (`.well`'s `padding: 6px 0 2px`).
    static let curveWell = EdgeInsets(top: 6, leading: 0, bottom: 2, trailing: 0)
    /// The Mac's room above and below a row in a group (the dock's groups draw no line between their rows).
    static let macRowRoom: CGFloat = 3
    /// The most a value's words take in a Mac's `.btn.sm` (Tone's preset): the panel's 400 less the page's and the
    /// group's sides, "Preset", Save as Preset… and the gaps leave about 185 for the button, its sides and its chevron
    /// (test_ios_eq_look.py works it out).
    static let macValueMost: CGFloat = 140

    /// A row's words: the phone's 16 (.go), the dock's 13.
    static var words: Font { Platform.mac ? DockType.words : Typeface.Phone.text(.row) }
    /// A line under a row's words: .xs - the phone's 12, the dock's 11.5.
    static var detail: Font { Platform.mac ? DockType.label : Typeface.Phone.text(.extraSmall) }
    /// A note under a group: the phone's .s (13), the dock's .xs (11.5).
    static var note: Font { Platform.mac ? DockType.label : Typeface.Phone.text(.small) }
    /// Data - a problem's own words, a measurement: Courier Prime, .mono.xs on either.
    static var readout: Font { Platform.mac ? DockType.readout : Typeface.Phone.mono(.extraSmall) }
    /// A row's words' colour: white on the phone (.go), the rows' heading colour on the Mac (.row).
    static var rowText: Color { Platform.mac ? DWPalette.head : DWPalette.text }
    /// A note's colour: the phone's second (the EQ page's notes), the Mac's third (.q3).
    static var noteColour: Color { Platform.mac ? DWPalette.t3 : DWPalette.t2 }
}

/// A page of the EQ's: its parts down a scroll on the EQ's ground (the panel's, as the EQ page's on both) - on the phone
/// 16 in from each side, one under another (each group keeps its own room above it), the drawing's foot under them; on
/// the Mac 14 round them and 14 between them.
struct EQPageScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Platform.mac ? EQPageLook.macSide : 0) {
                content
            }
            .padding(Platform.mac
                     ? EdgeInsets(top: EQPageLook.macSide, leading: EQPageLook.macSide, bottom: EQPageLook.macSide,
                                  trailing: EQPageLook.macSide)
                     : EdgeInsets(top: CGFloat(PhoneLook.topGap) / 2, leading: EQPageLook.phoneSide,
                                  bottom: EQPageLook.phoneFoot, trailing: EQPageLook.phoneSide))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(DWPalette.panel)
    }
}

/// A group of a page's, with its note under it: on the phone PhoneGroup (its heading over its rows, no face); on the
/// Mac DockGroup (`.group`: a legend set into a box's edge, on the panel's ground) - or, with no legend, the same box
/// alone - and the note under it in the third colour.
struct EQPageGroup<Content: View>: View {
    var legend: String? = nil
    var note: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        if Platform.mac {
            VStack(alignment: .leading, spacing: DockLook.headerGap) {
                if let legend {
                    DockGroup(legend: legend) {
                        content
                    }
                } else {
                    VStack(alignment: .leading, spacing: DockLook.factRows) {
                        content
                    }
                    // .group's 12 at its sides and foot, and (no legend standing in it) at its top too
                    .padding(DockLook.headerSide)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
                }
                if let note, !note.isEmpty {
                    EQPageNote(note)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                PhoneGroup(legend: legend) {
                    content
                }
                if let note, !note.isEmpty {
                    EQPageNote(note)
                }
            }
        }
    }
}

/// A line of a page's own - under a group, above or under a curve: its small words in the note's colour (or `colour`,
/// amber or a problem's red), at the legend's side on the phone (the EQ page's `cardNote`), wrapping.
struct EQPageNote: View {
    let words: String
    var colour: Color? = nil

    init(_ words: String, colour: Color? = nil) {
        self.words = words
        self.colour = colour
    }

    var body: some View {
        Text(words)
            .font(EQPageLook.note)
            .foregroundStyle(colour ?? EQPageLook.noteColour)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Platform.mac ? 0 : 6)
            .padding(.horizontal, Platform.mac ? 0 : CGFloat(PhoneLook.legendSide))
    }
}

/// A pushed page's name on the Mac, where `.dockBack` hides the bar that said it: the dock's title (18, bold), two lines
/// at most, its whole in `.help`, a header to VoiceOver. Nothing on the phone, whose bar says it.
struct EQPageTitle: View {
    let words: String

    var body: some View {
        if Platform.mac {
            Text(words)
                .font(DockType.title)
                .foregroundStyle(DWPalette.text)
                .lineLimit(2)
                .help(words)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// A choice on a page - a preset, None, the correction there is: its name, a note under it, the accent's tick on the one
/// chosen, and a tap or a click chooses it (nothing else does). One element for VoiceOver: the name its label, the note
/// its hint, selected when chosen.
struct EQChoiceRow: View {
    let name: String
    let note: String?
    let chosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat(PhoneLook.goGap)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(EQPageLook.words)
                        .foregroundStyle(EQPageLook.rowText)
                        .fixedSize(horizontal: false, vertical: true)
                    if let note {
                        Text(note)
                            .font(EQPageLook.detail)
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(EQPageLook.words.weight(.semibold))
                    .foregroundStyle(DWPalette.acc)
                    .opacity(chosen ? 1 : 0)
            }
            .eqPageRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityHint(note ?? "")
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }
}

/// A row that goes to a page (an AutoEq result, another measurement) - EQLink's label: its name, a line under it, and the
/// chevron at its end in the third colour. One element for VoiceOver: the name, the line its hint.
struct EQGoRow: View {
    let name: String
    var detail: String? = nil

    var body: some View {
        HStack(spacing: CGFloat(PhoneLook.goGap)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(EQPageLook.words)
                    .foregroundStyle(EQPageLook.rowText)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(EQPageLook.detail)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(EQPageLook.detail.weight(.semibold))
                .foregroundStyle(DWPalette.t3)
                .accessibilityHidden(true)
        }
        .eqPageRow()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityHint(detail ?? "")
        .accessibilityAddTraits(.isButton)
    }
}

/// A switch's row (a filter's On): on the phone the purple switch, as every switch on the EQ's pages; on the Mac the
/// checkbox, as the Mac's EQ page has it. Either is a toggle to VoiceOver, its name and its state.
struct EQPageSwitch: View {
    let words: String
    @Binding var on: Bool

    var body: some View {
        if Platform.mac {
            DWCheckbox(words: words, on: $on)
                .eqPageRow()
        } else {
            Toggle(isOn: $on) {
                Text(words)
                    .font(Typeface.Phone.text(.row))
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.phoneSwitch)
            .eqPageRow()
        }
    }
}

extension View {
    /// A row of a page's group: on the phone 46 tall at least, its words with room above and below, on the group's
    /// hairline (PhoneGroup clips the last one's); on the Mac its words with 3 above and below and no line, as the dock's
    /// groups draw their rows.
    @ViewBuilder func eqPageRow() -> some View {
        if Platform.mac {
            padding(.vertical, EQPageLook.macRowRoom)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            padding(.vertical, CGFloat(PhoneLook.groupEnds) * 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lookHeight(PhoneLook.goRow)
                .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        }
    }

    /// A curve on a page (EQCurveView, drawn `well:` in the look's colours): on the Mac in its well (`.well`, 6 above and
    /// 2 under it), as Downloaded.dc.html's EQ panel draws it; on the phone on the page itself (R1c: `.dw.ph
    /// div.well:not(.sfield)` has no face), as the phone's EQ page draws it.
    @ViewBuilder func eqCurveWell() -> some View {
        if Platform.mac {
            padding(EQPageLook.curveWell)
                .background { DWWell() }
        } else {
            self
        }
    }
}
