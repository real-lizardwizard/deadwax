import DeadwaxCore
import SwiftUI

/// (Credits, slice C2 - notes/ios.md "Credits on Info, slice C2 (27 Nov)"; deadwax-plans/credits.md) A song's credits
/// in its Info, each device's as drawn - every word and every rule Core's (CreditsBlock), drawn here.
///
/// The phone's (iInfo.dc.html's Credits group, between This song and The album): a group in the flat look - no panel,
/// its legend saying whose the credits are ("Credits · on this song", "The band in 1980"), its rows on hairlines
/// (`.dw.ph .cr`): a performer's name white at the row's 16, what they did at the trailing side in the second colour at
/// 14, a chevron where the row goes to their page (the app's MusicBrainz artist page, by their id); then Written by and
/// Produced by a line each, the job in the second colour and the names white; then the note ("From MusicBrainz") with
/// "N more credits", which opens the rest of production in place and goes. A case with nothing has its way on under
/// the note: "Add them on MusicBrainz", opening beside the app (openURL - never inside it), or for someone who may edit
/// the album, "Choose a release in Edit album". The row before the note draws no hairline, as the drawing's last row.
///
/// The Mac's (MacInfoSong.dc.html's Credits box, above This song's Properties): a group box, "Credits", nothing folded
/// away - the performers under their small head ("On this song"), a performer's name the link to their page, what they
/// did at the right; each writing line under its own head ("Written by"); Production's jobs as the dock's
/// facts, Recorded last when the performers' credits are dated; the note; the way on.
///
/// (Info sorted, 2 Dec - notes/ios.md "Info, sorted (2 Dec)"; iInfoSorted.dc.html, MacInfoHeads.dc.html) The first of
/// Info's groups under the ways on, on both. The phone's heading white at 16 as each of Info's (PhoneGroup's `loud`);
/// the Mac's box loud (`.dw.loud`): its title white and bold at 13, each head white and bold at 12.5 over a hairline but
/// the box's first, the names and the values under them in `--head`, Recorded in the words' face as every fact's value
/// but a path.
///
/// Each row is one VoiceOver element - a performer's "Brian Johnson, lead vocals", a button where it goes somewhere.
/// While the answer is on its way the group says "Loading credits" and the rest of Info is drawn; out of reach with
/// nothing kept there is no group.
struct PhoneCreditsGroup: View {
    let state: CreditsAsk.State
    /// The person may edit the album (Managing.albumEdit), and deadwax is there.
    let canEdit: Bool
    /// A performer's row: their MusicBrainz artist page.
    let goToArtist: (CreditsRow) -> Void
    /// "Choose a release in Edit album": Edit album, for the song's album.
    let chooseRelease: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    /// "N more credits" was tapped: the rest shown in place, until the song changes (the page is drawn afresh).
    @State private var opened = false

    var body: some View {
        if let block = CreditsBlock.phone(state, canEdit: canEdit, opened: opened) {
            let rows = block.performers.count + block.lines.count
            PhoneGroup(legend: block.legend, loud: true) {
                ForEach(Array(block.performers.enumerated()), id: \.offset) { (index: Int, row: CreditsRow) in
                    performer(row, rule: index < rows - 1)
                }
                ForEach(Array(block.lines.enumerated()), id: \.offset) { (index: Int, line: CreditsLine) in
                    PhoneCreditLine(line: line, rule: block.performers.count + index < rows - 1)
                }
                foot(block)
            }
        }
    }

    /// A performer's row: a button to their page where MusicBrainz names them by id, else the row alone.
    @ViewBuilder
    private func performer(_ row: CreditsRow, rule: Bool) -> some View {
        if row.id != nil {
            Button {
                goToArtist(row)
            } label: {
                PhoneCreditRow(row: row, rule: rule, goes: true)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CreditsWords.spoken(row))
            .accessibilityAddTraits(.isButton)
        } else {
            PhoneCreditRow(row: row, rule: rule, goes: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(CreditsWords.spoken(row))
        }
    }

    /// The note, "N more credits" beside it - stacked at the accessibility sizes - and the way on under them.
    @ViewBuilder
    private func foot(_ block: CreditsBlock.Phone) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CreditsLook.phoneFootGap))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: CreditsLook.phoneFootGap))
        VStack(alignment: .leading, spacing: 0) {
            layout {
                Text(block.note)
                    .font(Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: stacked ? nil : .infinity, alignment: .leading)
                if let more = block.more {
                    Button {
                        opened = true
                    } label: {
                        CreditsButtonWords(words: more)
                    }
                    .buttonStyle(DWButtonStyle(size: .small))
                }
            }
            if let action = block.action {
                CreditsActionButton(action: action, chooseRelease: chooseRelease)
                    .padding(.top, CreditsLook.actionAbove)
            }
        }
        .padding(.top, CreditsLook.phoneNoteAbove)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Mac's Credits box (MacInfoSong.dc.html), nothing folded away.
struct MacCreditsGroup: View {
    let state: CreditsAsk.State
    let canEdit: Bool
    let goToArtist: (CreditsRow) -> Void
    let chooseRelease: () -> Void

    var body: some View {
        if let block = CreditsBlock.mac(state, canEdit: canEdit) {
            DockGroup(legend: block.legend, loud: true) {
                if let head = block.head {
                    MacCreditHead(words: head, first: true)
                }
                ForEach(Array(block.performers.enumerated()), id: \.offset) { (_: Int, row: CreditsRow) in
                    MacCreditRow(row: row, goToArtist: goToArtist)
                }
                ForEach(Array(block.written.enumerated()), id: \.offset) { (index: Int, line: CreditsLine) in
                    MacCreditHead(words: line.label, first: block.head == nil && index == 0)
                    Text(line.names)
                        .font(DockType.words)
                        .foregroundStyle(DWPalette.head)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                if !block.production.isEmpty || block.recorded != nil {
                    MacCreditHead(words: CreditsWords.production, first: block.head == nil && block.written.isEmpty)
                    ForEach(Array(block.production.enumerated()), id: \.offset) { (_: Int, line: CreditsLine) in
                        DockFact(label: line.label, value: line.names, loud: true)
                    }
                    if let recorded = block.recorded {
                        DockFact(label: CreditsWords.recorded, value: recorded, loud: true)
                    }
                }
                Text(block.note)
                    .font(DockType.small)
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, block.performers.isEmpty && block.written.isEmpty && block.production.isEmpty
                        ? 0 : CreditsLook.macNoteAbove)
                if let action = block.action {
                    CreditsActionButton(action: action, chooseRelease: chooseRelease)
                        .padding(.top, CreditsLook.actionAbove)
                }
            }
        }
    }
}

/// The sizes the credits draw at, each the drawings' (dw.css's credits block, iInfo.dc.html and CreditsStates.dc.html):
/// `.cr`'s gap 10; `.dw.ph .note`'s 10 above; the foot's note and its button 8 apart (`.f.note` gap); the way on 8
/// under the note (`.f` margin-top); on the Mac `.crh`'s 12 above (the box's own 5 between its rows taken off) and the
/// note's 10 (MacInfoSong's margin-top). (C2's review) What they did at most 60% of the row (`.cr > .did`'s max-width),
/// and the Mac's row 24 tall at least (`.dw .cr`'s min-height). (Info sorted, 2 Dec) A head but the box's first stands
/// under a hairline, 12 above the line (the box's 5 taken off) and 10 between the line and its words (`.dw.loud .crh`'s
/// margin-top and padding-top).
enum CreditsLook {
    static let gap: CGFloat = 10
    static let phoneNoteAbove: CGFloat = 10
    static let phoneFootGap: CGFloat = 8
    static let actionAbove: CGFloat = 8
    static let macHeadAbove: CGFloat = 12 - DockLook.factRows
    static let macHeadUnderRule: CGFloat = 10
    static let macNoteAbove: CGFloat = 10 - DockLook.factRows
    static let didShare: CGFloat = 0.6
    static let macRow: CGFloat = 24
}

/// (C2's review) A performer's two, side by side (`.cr`): the name leading, what they did trailing - what they did no
/// wider than `CreditsLook.didShare` of the row (`.dw .cr > .did { max-width: 60% }`), wrapping under that, and the name
/// the rest (`.who`'s flex: 1), so a long list of instruments never squeezes the name to "…". On one line's centre (the
/// phone's `align-items: center`) or on the two's first baselines (the Mac's `align-items: baseline`). A row with
/// nothing done has its name alone.
struct CreditsRowLayout: Layout {
    let gap: CGFloat
    var baseline = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let laid = lay(proposal.width, subviews)
        return CGSize(width: laid.width, height: laid.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let laid = lay(bounds.width, subviews)
        let below = baseline ? 0 : max(0, bounds.height - laid.height) / 2
        for (view, frame) in zip(subviews, laid.frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + below + frame.minY), anchor: .topLeading,
                       proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }

    /// Each one's frame in a row `width` wide (nil: as wide as the two want), and the row's width and height.
    private func lay(_ width: CGFloat?, _ subviews: Subviews) -> (width: CGFloat, height: CGFloat, frames: [CGRect]) {
        guard let name = subviews.first else { return (width ?? 0, 0, []) }
        guard subviews.count > 1 else {
            let size = name.sizeThatFits(ProposedViewSize(width: width, height: nil))
            return (width ?? size.width, size.height, [CGRect(origin: .zero, size: size)])
        }
        let did = subviews[1]
        let wanted = did.sizeThatFits(.unspecified)
        let row = width ?? (name.sizeThatFits(.unspecified).width + gap + wanted.width)
        let didSize = did.sizeThatFits(ProposedViewSize(width: min(wanted.width, (row * CreditsLook.didShare).rounded(.down)),
                                                        height: nil))
        let nameSize = name.sizeThatFits(ProposedViewSize(width: max(0, row - gap - didSize.width), height: nil))
        var nameTop: CGFloat = 0
        var didTop: CGFloat = 0
        if baseline {
            let nameLine = name.dimensions(in: ProposedViewSize(nameSize))[VerticalAlignment.firstTextBaseline]
            let didLine = did.dimensions(in: ProposedViewSize(didSize))[VerticalAlignment.firstTextBaseline]
            nameTop = max(0, didLine - nameLine)
            didTop = max(0, nameLine - didLine)
        } else {
            let tall = max(nameSize.height, didSize.height)
            nameTop = (tall - nameSize.height) / 2
            didTop = (tall - didSize.height) / 2
        }
        let height = max(nameTop + nameSize.height, didTop + didSize.height)
        return (row, height, [CGRect(origin: CGPoint(x: 0, y: nameTop), size: nameSize),
                              CGRect(origin: CGPoint(x: row - didSize.width, y: didTop), size: didSize)])
    }
}

/// A performer's row on the phone (`.dw.ph .cr`): the name white at the row's 16 on one line, what they did at the
/// trailing side in the second colour at 14 - (C2's review) never wider than 60% of the row, wrapping under that, never
/// cut, so the name keeps the rest (CreditsRowLayout) - a chevron where the row goes somewhere - 42 tall at least on its
/// hairline. At the accessibility sizes what they did goes under the name, where both have the width.
private struct PhoneCreditRow: View {
    let row: CreditsRow
    let rule: Bool
    let goes: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        HStack(spacing: CreditsLook.gap) {
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CGFloat(PhoneLook.kvGap) / 2))
                                 : AnyLayout(CreditsRowLayout(gap: CreditsLook.gap))
            layout {
                Text(row.name)
                    .font(Typeface.Phone.text(.row))
                    .foregroundStyle(DWPalette.text)
                    .lineLimit(stacked ? nil : 1)
                if !row.did.isEmpty {
                    Text(row.did)
                        .font(Typeface.Phone.text(.credit))
                        .foregroundStyle(DWPalette.t2)
                        .multilineTextAlignment(stacked ? .leading : .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if goes { PhoneChevron() }
        }
        .padding(.vertical, stacked ? CGFloat(PhoneLook.kvGap) / 2 : 0)
        .lookHeight(PhoneLook.kvRow)
        .overlay(alignment: .bottom) {
            if rule { DWRule(colour: DWPalette.groupRule) }
        }
        .contentShape(Rectangle())
    }
}

/// A line of the phone's (Written by, Produced by, and what "N more credits" opens): the job in the second colour at
/// the row's 16, the names white at 14 filling the rest, at its trailing side and wrapping - under the job at the
/// accessibility sizes. One element: the job, then the names.
private struct PhoneCreditLine: View {
    let line: CreditsLine
    let rule: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CGFloat(PhoneLook.kvGap) / 2))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: CreditsLook.gap))
        layout {
            Text(line.label)
                .font(Typeface.Phone.text(.row))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: !stacked, vertical: true)
            Text(line.names)
                .font(Typeface.Phone.text(.credit))
                .foregroundStyle(DWPalette.text)
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, stacked ? CGFloat(PhoneLook.kvGap) / 2 : 0)
        .lookHeight(PhoneLook.kvRow)
        .overlay(alignment: .bottom) {
            if rule { DWRule(colour: DWPalette.groupRule) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A head inside the Mac's box (`.crh`) - (Info sorted, 2 Dec: `.dw.loud .crh`) white and bold at 12.5, over a hairline
/// in the line's colour with 10 between them and 12 above the line - none of that over the box's first head.
private struct MacCreditHead: View {
    let words: String
    let first: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !first {
                DWRule(colour: DWPalette.line)
                    .padding(.top, CreditsLook.macHeadAbove)
                    .padding(.bottom, CreditsLook.macHeadUnderRule)
            }
            Text(words.titled)
                .font(DockType.loudHead)
                .foregroundStyle(DWPalette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// A performer in the Mac's box (`.cr`): the name in `--head` (Info sorted: `.dw.loud .cr > .who`; white until then) -
/// the link to their page where MusicBrainz names them by id -
/// on one line, what they did at the right in the second colour, on the name's baseline - (C2's review) never wider
/// than 60% of the row, wrapping under that (CreditsRowLayout) - the row 24 tall at least (`.dw .cr`'s min-height, its
/// line at the top as the drawing's baseline row has it). One element, its action the page.
private struct MacCreditRow: View {
    let row: CreditsRow
    let goToArtist: (CreditsRow) -> Void

    var body: some View {
        CreditsRowLayout(gap: CreditsLook.gap, baseline: true) {
            Group {
                if row.id != nil {
                    Button {
                        goToArtist(row)
                    } label: {
                        Text(row.name)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(row.name)
                }
            }
            .font(DockType.words)
            .foregroundStyle(DWPalette.head)
            .lineLimit(1)
            .help(row.name)
            if !row.did.isEmpty {
                Text(row.did)
                    .font(DockType.words)
                    .foregroundStyle(DWPalette.t2)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CreditsLook.macRow, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CreditsWords.spoken(row))
        .accessibilityAddTraits(row.id != nil ? .isLink : [])
        .accessibilityAction {
            if row.id != nil { goToArtist(row) }
        }
    }
}

/// The way on under a case with nothing: "Add them on MusicBrainz" - the release's page, opened beside the app
/// (openURL; a line under it if iOS refuses) - or "Choose a release in Edit album". A small button, its words up to three
/// lines at the accessibility sizes.
private struct CreditsActionButton: View {
    let action: CreditsAction
    let chooseRelease: () -> Void

    @Environment(\.openURL) private var openURL
    /// iOS refused to open the page (Safari turned off in Screen Time): said under the button.
    @State private var refused = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                act()
            } label: {
                CreditsButtonWords(words: action.words)
            }
            .buttonStyle(DWButtonStyle(size: .small))
            if refused {
                Text(AlbumInfoWords.notOpened)
                    .font(Platform.mac ? DockType.small : Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func act() {
        guard case .add = action else {
            chooseRelease()
            return
        }
        guard let page = action.page else { return }
        refused = false
        openURL(page) { (accepted: Bool) in
            guard !accepted else { return }
            Task { @MainActor in
                refused = true
                Notice.announce(AlbumInfoWords.notOpened)
            }
        }
    }
}

/// A credits button's words: one line, three at the accessibility sizes.
private struct CreditsButtonWords: View {
    let words: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(words.titled)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.leading)
    }
}
