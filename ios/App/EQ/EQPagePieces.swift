import DeadwaxCore
import SwiftUI

/// (The panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)") What the EQ's
/// pushed pages are drawn from - Preset, Correction and its search, an AutoEq profile, a filter's editor, an import's
/// preview and the name sheet - on either device: flat on the phone (R1c: PhoneGroup's headings over rows on hairlines,
/// on the EQ page's own ground), and on the Mac the dock's groups (DockGroup's `.group`, the dock's type and sizes, on the
/// panel's ground), as the Mac's EQ page draws them. A file both devices draw can't name App/Mac (test_ios_mac_reach),
/// so the Mac's halves are the dock's pieces (Player/MacPanels.swift's DockGroup, DockType, DockLook). (R17's review) A
/// page whose rows swipe on the phone (Preset's) is a plain List there, drawn flat the same way (EQPageList).
enum EQPageLook {
    /// The phone's page: 16 in from each side (the EQ page's own), its foot under it (the drawing's).
    static let phoneSide: CGFloat = 16
    static let phoneFoot: CGFloat = 34
    /// The Mac's: (R17's review) its sides the dock header's 12, so the page lines up under Output as the drawing's
    /// does (Downloaded.dc.html's EQ panel has the one `padding` for both); 14 above, below and between its parts (its
    /// `padding: 14px; gap: 14px`).
    static let macSide: CGFloat = DockLook.headerSide
    static let macGap: CGFloat = 14
    /// A checkbox on the Mac (input[type=checkbox], DWCheckMark's): 13 wide - what a line under a checkbox's row starts
    /// past.
    static let macCheckbox: CGFloat = 13
    /// The well round a curve on the Mac (`.well`'s `padding: 6px 0 2px`).
    static let curveWell = EdgeInsets(top: 6, leading: 0, bottom: 2, trailing: 0)
    /// The Mac's room above and below a row in a group (the dock's groups draw no line between their rows).
    static let macRowRoom: CGFloat = 3
    /// The most a value's words take in a Mac's `.btn.sm` (Tone's preset): the panel's 400 less the page's and the
    /// group's sides (12 each), "Preset", Save as Preset… and the three gaps of 8 (the Spacer's two among them) leave
    /// about 180 for the button (181 before M PLUS 1, 1 Dec) - its sides (8 each), the gap of 6 and its chevron leave
    /// the words about 143, so 140 at most, and the button its words' own width up to that (EQAtMost;
    /// test_ios_eq_look.py works it out).
    static let macValueMost: CGFloat = 140
    /// (R17's review) The ✕ that empties a field (Correction's search), at the field's end: on the phone 36 wide, a
    /// finger's 44 with the well's 8 inside it; on the Mac 24, whose pointer is exact (Search's own, SearchLook.clear).
    static var clear: CGFloat { Platform.mac ? 24 : 36 }

    /// A row's words: the phone's 16 (.go), the dock's 13.
    static var words: Font { Platform.mac ? DockType.words : Typeface.Phone.text(.row) }
    /// A line under a row's words: .xs - the phone's 12, the dock's 11.5.
    static var detail: Font { Platform.mac ? DockType.label : Typeface.Phone.text(.extraSmall) }
    /// A note under a group: the phone's .s (13), the dock's .xs (11.5).
    static var note: Font { Platform.mac ? DockType.label : Typeface.Phone.text(.small) }
    /// Data - a problem's own words, a measurement: M PLUS 1 Code, .mono.xs on either.
    static var readout: Font { Platform.mac ? DockType.readout : Typeface.Phone.mono(.extraSmall) }
    /// A row's words' colour: white on the phone (.go), the rows' heading colour on the Mac (.row).
    static var rowText: Color { Platform.mac ? DWPalette.head : DWPalette.text }
    /// A note's colour: the phone's second (the EQ page's notes), the Mac's third (.q3).
    static var noteColour: Color { Platform.mac ? DWPalette.t3 : DWPalette.t2 }
}

/// A page of the EQ's: its parts down a scroll on the EQ's ground (the panel's, as the EQ page's on both) - on the phone
/// 16 in from each side, one under another (each group keeps its own room above it), the drawing's foot under them; on
/// the Mac 12 in from each side (the dock header's), 14 above and below them and between them.
struct EQPageScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Platform.mac ? EQPageLook.macGap : 0) {
                content
            }
            .padding(Platform.mac
                     ? EdgeInsets(top: EQPageLook.macGap, leading: EQPageLook.macSide, bottom: EQPageLook.macGap,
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
    /// (Title Case) DockGroup's and PhoneGroup's: the legend as it is given, else titled there.
    var asIs = false
    @ViewBuilder let content: Content

    var body: some View {
        if Platform.mac {
            VStack(alignment: .leading, spacing: DockLook.headerGap) {
                if let legend {
                    DockGroup(legend: legend, asIs: asIs) {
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
                PhoneGroup(legend: legend, asIs: asIs) {
                    content
                }
                if let note, !note.isEmpty {
                    EQPageNote(note)
                }
            }
        }
    }
}

/// (R17's review) The phone's page whose rows swipe (Preset's: James swipes his presets, as he did before R17): a plain
/// List - DownloadsScreen's, AlbumView's and PlaylistView's way of being flat with swipes - drawn as EQPageScroll and
/// PhoneGroup draw a page: on the EQ's ground, the page's 16 either side, its top and its foot, no cell behind a row and
/// none of the List's lines (each row its own hairline: `eqListRow`), each group's legend a row of its own (EQListHead).
/// The phone's alone: on the Mac the page is EQPageScroll's, its groups the dock's, a right-click for what a swipe does.
struct EQPageList<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        List {
            content
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .contentMargins(.top, CGFloat(PhoneLook.topGap) / 2, for: .scrollContent)
        .contentMargins(.bottom, EQPageLook.phoneFoot, for: .scrollContent)
        .background(DWPalette.panel)
    }
}

/// (R17's review) A group's top in EQPageList, as PhoneGroup draws it: its legend - the legend's 13, semibold, in the
/// second colour, a header to VoiceOver - with the group's room above it and under it; with no legend the room alone,
/// which VoiceOver passes over. (Info sorted's review, 2 Dec) The legend stands where PhoneGroup's does, by the line it
/// is drawn on (PhoneLegend.legendPlace), so going from the EQ page's groups to Presets no heading moves.
struct EQListHead: View {
    var legend: String? = nil

    var body: some View {
        let place = PhoneLegend.legendPlace(loud: false)
        if let legend {
            Text(legend.titled)
                .font(Typeface.Phone.text(.legend).weight(.semibold))
                .foregroundStyle(DWPalette.t2)
                .lookHeight(PhoneLook.legendLine)
                .padding(.leading, CGFloat(PhoneLook.legendSide))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, CGFloat(PhoneLook.groupAbove - place.above))
                .padding(.bottom, CGFloat(place.gap + PhoneLook.groupEnds))
                .accessibilityAddTraits(.isHeader)
                .eqListRow()
        } else {
            Color.clear
                .frame(height: CGFloat(PhoneLook.groupAbove + PhoneLook.groupEnds))
                .accessibilityHidden(true)
                .eqListRow()
        }
    }
}

/// (R17's review) A group on the Mac whose legend is its checkbox - Advanced's, which turns the group on: the dock's
/// `.group` (a box's edge, 14 above its rows and 12 round them, as DockGroup's MacGroupBox draws it) with the checkbox
/// and its words set into the edge where a legend stands, in the legend's type, so "Advanced" is said once - the
/// drawing's legend - and still turns Advanced off. One element for VoiceOver: a toggle, its words, ticked or not.
struct EQCheckedGroup<Content: View>: View {
    let legend: String
    @Binding var on: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: DockLook.factRows) {
            content
        }
        // .group: padding 14px 12px 12px, its edge the line's
        .padding(EdgeInsets(top: 14, leading: DockLook.headerSide, bottom: DockLook.headerSide,
                            trailing: DockLook.headerSide))
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
        .overlay(alignment: .topLeading) {
            // .legend: top -9px, left 9px inside the 1 pt edge, padding 0 6px, 16 tall, on the panel's ground
            Button {
                on.toggle()
            } label: {
                HStack(spacing: DockLook.headerGap) {
                    DWCheckMark(on: on)
                    Text(legend.titled)
                        .font(DockType.heading)
                        .foregroundStyle(DWPalette.label)
                        .lineLimit(1)
                }
                .padding(.horizontal, DockLook.headerGap)
                .frame(height: 16)
                .background(DWPalette.panel)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(x: 10, y: -8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(legend)
            .accessibilityAddTraits(on ? [.isToggle, .isSelected] : .isToggle)
        }
        .padding(.top, DockLook.factGap)
    }
}

/// (R17's review) Its one view no wider than `most`: offered no more, whatever it is offered - an offer of any width
/// too, as a button's own `fixedSize` makes it - so words in it are cut short past the most and are otherwise their own
/// width, from its leading edge (Tone's preset's button, fitted, never a box of the most).
struct EQAtMost: Layout {
    let most: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        return view.sizeThatFits(ProposedViewSize(width: min(proposal.width ?? most, most), height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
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

    /// (R17's review) A row of EQPageList on the phone: no cell behind it and none of the List's lines, the page's 16
    /// either side; the last of its group with its hairline clipped, as PhoneGroup clips it (`last`). Nothing on the Mac,
    /// whose groups hold their rows.
    @ViewBuilder func eqListRow(last: Bool = false) -> some View {
        if Platform.mac {
            self
        } else {
            padding(.bottom, last ? -1 : 0)
                .clipped()
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: EQPageLook.phoneSide, bottom: 0, trailing: EQPageLook.phoneSide))
                .listRowBackground(Color.clear)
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

extension EQWords.Correction {
    /// (Title Case, 2 Dec - notes/ios.md) The correction as its row reports it and its choice row names it: an option's
    /// own words titled (None, Pasted, Your Own Filters), a headphone's or a file's name never.
    static func shown(_ c: EQCorrection?) -> String {
        let words = value(c)
        guard let c, c.kind != .built, !(c.kind == .file && c.name.isEmpty) else { return words.titled }
        return words
    }
}

extension EQWords {
    /// (Title Case, 2 Dec - notes/ios.md) An output's short setting as a row reports it (shortSetting): the choices' own
    /// words titled - Off, Flat, From a File, Your Filters - and a preset's name, alone or after the "+", as it is.
    static func shortShown(_ setting: EQOutputSetting, in settings: EQSettings) -> String {
        let words = shortSetting(setting, in: settings)
        guard setting.on, let tone = toneName(setting.tone, in: settings) else { return words.titled }
        guard words.hasSuffix(tone) else { return words }
        return TitleCase.named(tone) { String(words.dropLast(tone.count)) + $0 }
    }
}
