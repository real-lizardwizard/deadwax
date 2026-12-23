import DeadwaxCore
import SwiftUI

/// (Mac Sources on the page, S2 - notes/ios.md "Sources on the album's page (S1, S2)"; MacSourcesPage.dc.html,
/// MacSourcesNarrow.dc.html) The album page's sources as SourcesPage hands them over (SourcesOnPage - its words, its
/// states and its rules all still its own), drawn the Mac's way: one filters row - the filters, the groove, Sort and its
/// two pop-ups, and where nine columns fit what the speeds are at its right - then the table, then what was searched
/// for under the box at its left with Show All N at its right (and, with five columns, what the speeds are under it).
/// Nine columns once the folder keeps 200 beside them, else five (MacGet.Table.wide: a Core test walks every page
/// width). Every other state - looking, an error, the store's box, nothing found or passing - is SourcesPage's own
/// words, scrolling under the filters as it did.
struct MacSourcesOnPage: View {
    let parts: SourcesOnPage
    /// (S3) What is searched at the filters' right, where the speeds go with nine columns: Requests' "Your own search ·
    /// filed by its own tags" (MacSourcesRequests.dc.html) - its speeds then under the list, as with five.
    var aside: String? = nil

    /// What is said over the table (`rest` beside it), as tall as it is drawn.
    @State private var restTall: Double = 0

    /// The drawings' numbers.
    private enum Drawn {
        static let gap: CGFloat = 6             // drawn: MacSourcesPage filters row gap
        static let narrowGap: CGFloat = 5       // drawn: MacSourcesNarrow filters row gap
        static let filtersBelow: CGFloat = 12   // drawn: both filters row margin-bottom
        static let notesBelow: CGFloat = 10     // own: a note over the box, the cards' gap
        static let notesMost: Double = 0.25     // own: a note over the box at most a quarter of the room, scrolling past
        static let footAbove: CGFloat = 10      // drawn: both Show All row margin-top
        static let footGap: CGFloat = 10        // own: the searched line from Show All
        static let bottom: CGFloat = 24         // as SourcesPage's list's foot
    }

    var body: some View {
        GeometryReader { (room: GeometryProxy) in
            let wide = MacGet.Table.wide(content: Double(room.size.width))
            VStack(alignment: .leading, spacing: 0) {
                filters(wide)
                if let table = parts.table {
                    if let rest = parts.rest {
                        // out of reach, why nothing was picked: scrolling past a quarter of the room, so in a short
                        // window the table keeps room to scroll
                        ScrollView {
                            rest
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                                    Double(frame.size.height)
                                } action: { (now: Double) -> Void in restTall = now }
                        }
                        .frame(height: CGFloat(min(restTall, Double(room.size.height) * Drawn.notesMost)))
                        .padding(.bottom, Drawn.notesBelow)
                    }
                    MacSourcesTable(table: table, wide: wide)
                    foot(table, wide: wide)
                } else if let rest = parts.rest {
                    ScrollView {
                        rest
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, Drawn.bottom)
                    }
                }
            }
            .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
        }
    }

    /// The one filters row: the filters (scrolling sideways where they don't fit), the groove, Sort (nine columns
    /// only) and the pop-ups; with nine columns, what the speeds are at its right.
    private func filters(_ wide: Bool) -> some View {
        HStack(spacing: wide ? Drawn.gap : Drawn.narrowGap) {
            parts.filters
                .layoutPriority(1)
            MacGroove()
            if wide {
                Text(SourcesLook.sort)
                    .font(Typeface.Mac.text(.label))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            parts.sorting
            Spacer(minLength: 0)
            if let aside {
                speedsLine(aside)
            } else if wide, let speeds = parts.speeds {
                speedsLine(speeds)
            }
        }
        .padding(.bottom, Drawn.filtersBelow)
    }

    /// Under the box: what was searched for and how many passed, at the left - with five columns what the speeds are
    /// under it - and Show All N at the right while the filters hide some, clearing them.
    private func foot(_ table: SourcesTable, wide: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Drawn.footGap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(table.searched)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                if !wide || aside != nil, let speeds = parts.speeds {
                    speedsLine(speeds)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let all = table.showAll {
                Button(MacGet.Words.showAll(all).titled, action: table.clearFilters)
                    .buttonStyle(DWButtonStyle(size: .small))
                    .fixedSize()
            }
        }
        .padding(.top, Drawn.footAbove)
    }

    /// What the speeds shown are (SourcesLook.speeds), in the drawing's `.xs.q3`, its whole words in its help.
    private func speedsLine(_ speeds: String) -> some View {
        Text(speeds)
            .font(Typeface.Mac.text(.label))
            .foregroundStyle(DWPalette.t3)
            .lineLimit(1)
            .truncationMode(.tail)
            .help(speeds)
    }
}

/// The sources' table (MacColumnList): a folder a row. App Design's rulings, each pinned (tests/test_ios_mac_get_sources.py):
/// - A click on a row opens why it scored what it did under it, or closes it where it is the one open - one row at a time,
///   all closed as each answer lands (the table is drawn afresh after "Looking for…"). The toggle goes through the
///   list's `ticks` (MacGet.Clicks), never its selection's setter: a double-click leaves the row open, and VoiceOver's
///   action toggles as a click does. The open row is the list's selection: drawn selected, the arrows move it and
///   Escape lets it go - (S2) never while Sources is kept hidden under Tracklist (MacColumnList's `tabShown`).
/// - Nothing but Get downloads: Return and a double-click open nothing (`open` does nothing).
/// - A click inside the open part - its chips, the missing line and its list - never closes the row (MacSourceBelow).
/// - The best match's Get is the one primary button (the card's purple edge's place); every row dimmed and every Get
///   off while deadwax is out of reach.
/// - Each fact the card showed has a place: the score a chip ("95%", "92% match" in its help); the folder whole in its
///   help; From "bob", "bob · 2 parts" for a set in parts (five: SourcesWords.from's whole words under the folder);
///   Tracks amber with some missing; Quality, Size (five: under Quality); Speed green measured, grey unknown, where it
///   comes from in its help; Starts "now" green, "23 ahead" or "soon" amber, Core's sentence in its help (five: under
///   Speed). The missing line under the row, opening every missing track where it ends in "and N more"; the edition
///   words and each signal (its meaning in its help) in the open part. A row is one element to VoiceOver
///   (MacGet.Words.row), Get and the missing list its actions.
/// - (F4c) A person left out of a search for another copy: their Get off, why in the server's words under the row, amber
///   as the missing line is and after it - and in the row's words to VoiceOver, with no Get among its actions.
struct MacSourcesTable: View {
    let table: SourcesTable
    let wide: Bool

    /// (The Mac's Row Size) The rows' height: MacGet.Table.rowHeight at View > Row Size's size.
    @Environment(\.macRowSize) private var rowSize
    /// The row open: why it scored what it did under it - the list's selection.
    @State private var opened: String?
    /// The rows whose every missing track is shown, apart from the reasons.
    @State private var listsOpen: Set<String> = []
    /// The clicks so far: a double-click's own single click let go (MacGet.Clicks).
    @State private var clicks = MacGet.Clicks()

    var body: some View {
        let columns = MacGet.Table.columns(wide: wide)
        // as drawn now - the closures below draw from these
        let open = opened
        let lists = listsOpen
        return MacColumnList(
            columns: columns.map { (column: MacGet.Column) -> MacListColumn in
                MacListColumn(title: MacGet.Words.heading(column), width: MacGet.Table.width(column, wide: wide),
                              key: column.rawValue)
            },
            rows: table.shown,
            // (App Design, the review) no `controls`: Get's column the row's beside its button, so a double-click
            // there leaves the row open (rulings 1, 3), and what's under a row spans it whole (MacSourcesPage.dc.html)
            voice: { (row: Candidate) -> MacRowVoice in voice(row, open: open == row.id, listOpen: lists.contains(row.id)) },
            ticks: MacListTicks(clicked: { (row: Candidate, click: MacListClick) -> Bool in
                clicked(row, count: click.count)
                return true
            }, ticked: { (row: Candidate) -> Bool in row.id == open }),
            // (App Design) a folder's name typed opens its row, as the arrows do - nothing typed downloads
            named: { (row: Candidate) -> String in row.directoryName },
            letsGo: true,
            rowHeight: MacGet.Table.rowHeight(wide: wide, size: rowSize),
            below: { (row: Candidate, _: Bool) -> AnyView? in below(row, open: open == row.id, listOpen: lists.contains(row.id)) },
            dimmed: { (_: Candidate) -> Bool in !table.gets },
            selected: $opened,
            // (App Design's ruling 2) Return and a double-click download nothing: only Get does
            open: { (_: Candidate) -> Void in },
            menu: { (_: Candidate) -> EmptyModifier in EmptyModifier() }
        ) { (row: Candidate, column: Int) in
            cell(row, columns[column], on: row.id == open)
        }
        .clipShape(DWCorners.boxShape)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.frame, lineWidth: 1))
    }

    /// A click, or VoiceOver's action: the row open after it (MacGet.Clicks), by the system's clock.
    private func clicked(_ row: Candidate, count: Int) {
        opened = clicks.clicked(row.id, count: count, open: opened, now: ProcessInfo.processInfo.systemUptime)
    }

    /// Every missing track shown, or put away.
    private func toggleList(_ row: Candidate) {
        listsOpen.formSymmetricDifference([row.id])
    }

    // MARK: a row

    @ViewBuilder private func cell(_ row: Candidate, _ column: MacGet.Column, on: Bool) -> some View {
        switch column {
        case .match:
            let percent = Sources.percent(row)
            DWChip(words: SourcesWords.percent(percent), tone: Sources.band(percent) == .good ? .good : .caution)
                .fixedSize()
                .help(SourcesWords.match(percent))
        case .folder:
            if wide {
                Text(row.directoryName)
                    .help(row.directoryName)
            } else {
                twoLines(Text(row.directoryName), Text(SourcesWords.from(row)).foregroundStyle(DWPalette.t2),
                         help: "\(row.directoryName)\n\(SourcesWords.from(row))")
            }
        case .from:
            Text(MacGet.Words.from(row))
                .foregroundStyle(DWPalette.t2)
                .help(SourcesWords.from(row))
        case .tracks:
            Text(Sources.tracksText(row))
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(Sources.missingLine(row) == nil ? text(on) : DWPalette.amberText)
        case .quality:
            let quality = Sources.qualityText(row)
            if wide {
                Text(quality)
                    .font(Typeface.Mac.mono(.small))
                    .help(quality)
            } else {
                twoLines(Text(quality).font(Typeface.Mac.mono(.small)),
                         Text(size(row)).font(Typeface.Mac.mono(.small)).foregroundStyle(DWPalette.t2),
                         help: "\(quality)\n\(size(row))")
            }
        case .size:
            Text(size(row))
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case .speed:
            let speed = Sources.speedFact(row)
            let fast = Text(speed.text)
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(speed.kind == .measured ? DWPalette.greenText : speed.kind == .unknown ? DWPalette.t3
                                 : text(on))
            if wide {
                fast
                    .help(speed.note)
            } else {
                twoLines(fast, starts(row), help: "\(speed.text), \(speed.note)\n\(Sources.startsFact(row).text)")
            }
        case .starts:
            starts(row)
                .help(Sources.startsFact(row).text)
        case .get:
            Button(SourcesWords.get.titled) { table.get(row) }
                .buttonStyle(DWButtonStyle(kind: Sources.key(row) == table.best ? .pri : .normal, size: .small))
                .fixedSize()
                .disabled(!table.gets || table.leftOut(row) != nil)
                .accessibilityLabel(SourcesWords.getLabel(row))
        }
    }

    /// The row's own words' colour: the selection's while it is the open row.
    private func text(_ on: Bool) -> Color { on ? DWPalette.selt : DWPalette.head }

    /// "now" green, "23 ahead" or "soon" amber.
    private func starts(_ row: Candidate) -> some View {
        Text(MacGet.Words.starts(row))
            .font(Typeface.Mac.mono(.small))
            .foregroundStyle(Sources.startsFact(row).waits ? DWPalette.amberText : DWPalette.greenText)
    }

    /// The size, or "–" for none reported.
    private func size(_ row: Candidate) -> String {
        let size = Sources.size(row.totalSize)
        return size.isEmpty ? SourcesWords.noSize : size
    }

    /// Five columns' cell of two lines (MacSourcesNarrow.dc.html): each cut at its end, the second in the small face,
    /// the pair centred on the row's one-line cells' words - its whole words in its help.
    private func twoLines(_ first: some View, _ second: some View, help: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            first
            second
                .font(Typeface.Mac.text(.small))
        }
        .centredOnWords(CGFloat(Typeface.Mac.Size.base.rawValue))
        .help(help)
    }

    /// The row to VoiceOver: its words (MacGet.Words.row - open, the reasons; its list open, every missing track), and
    /// Get and the missing list as its actions.
    private func voice(_ row: Candidate, open: Bool, listOpen: Bool) -> MacRowVoice {
        let list = Sources.missingList(row, numbers: table.numbers)
        let leftOut = table.leftOut(row)
        var actions: [MacRowAction] = []
        if table.gets, leftOut == nil {
            actions.append(MacRowAction(words: SourcesWords.getLabel(row)) { table.get(row) })
        }
        if list != nil {
            actions.append(MacRowAction(words: listOpen ? MacGet.Words.hideMissing : MacGet.Words.showMissing) {
                toggleList(row)
            })
        }
        return MacRowVoice(label: MacGet.Words.row(row, open: open, missing: listOpen ? list : nil, leftOut: leftOut),
                           actions: actions)
    }

    /// Under the row: the open part, then the missing line, then why its person is left out - nil for a closed row with
    /// neither.
    private func below(_ row: Candidate, open: Bool, listOpen: Bool) -> AnyView? {
        let line = Sources.missingLine(row)
        let leftOut = table.leftOut(row)
        guard open || line != nil || leftOut != nil else { return nil }
        return AnyView(MacSourceBelow(candidate: row, open: open, line: line,
                                      list: Sources.missingList(row, numbers: table.numbers), listOpen: listOpen,
                                      leftOut: leftOut) {
            toggleList(row)
        })
    }
}

/// What a source's row draws under its cells (MacColumnList's `below`): why it scored what it did while it is the open
/// row - the edition words in their colours, then each signal with its value (MacSourcesPage.dc.html's open part, 72 in
/// under the folder), what it measures in its help - and the missing line, amber, 72 in; where it ends in "and N more"
/// a button opening every missing track under it, as the card's did (disc headings, each track's number on its disc).
/// (App Design's ruling 3) A click anywhere in it never closes the row: its own buttons take theirs, and the rest is
/// swallowed here, short of the row's.
private struct MacSourceBelow: View {
    let candidate: Candidate
    let open: Bool
    let line: String?
    let list: Sources.MissingList?
    let listOpen: Bool
    /// (F4c) Why this person is left out of a search for another copy.
    let leftOut: String?
    let toggle: () -> Void

    /// The drawing's numbers.
    private enum Drawn {
        static let inset: CGFloat = 72          // drawn: both the open part's and the note's padding-left
        static let side: CGFloat = 10           // drawn: both padding-right
        static let openAbove: CGFloat = 8       // drawn: MacSourcesPage open part padding-top
        static let openBelow: CGFloat = 9       // drawn: MacSourcesPage open part padding-bottom
        static let chipGap: CGFloat = 5         // drawn: MacSourcesPage open part gap
        static let lineBelow: CGFloat = 8       // drawn: both the note's padding-bottom
        static let caretGap: CGFloat = 8        // as the card's (SourceCardLook.lineGap)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if open {
                reasons
            }
            if let line {
                missing(line)
            }
            if let leftOut {
                Text(leftOut)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.amberText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(EdgeInsets(top: 0, leading: Drawn.inset, bottom: Drawn.lineBelow, trailing: Drawn.side))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // (App Design's ruling 3) open, a click in here, but on a button of its own, is nobody's: never the row's -
        // closed, the missing line's click the row's, opening it (the review); its button's its own either way
        .contentShape(Rectangle())
        .gesture(TapGesture(), including: open ? GestureMask.all : GestureMask.subviews)
    }

    private var reasons: some View {
        let tags = Sources.editionTags(candidate)
        let chips = Sources.signalChips(candidate)
        return Wrap(spacing: Drawn.chipGap) {
            ForEach(tags.indices, id: \.self) { (at: Int) in
                DWChip(words: tags[at].tag, tone: SourceCardView.tone(tags[at].tone))
            }
            ForEach(chips) { (chip: Sources.SignalChip) in
                DWChip(words: "\(chip.label) \(SourcesWords.percent(chip.value))", tone: SourceCardView.tone(chip.band))
                    .help(chip.meaning)
            }
        }
        .padding(EdgeInsets(top: Drawn.openAbove, leading: Drawn.inset, bottom: Drawn.openBelow, trailing: Drawn.side))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func missing(_ line: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let list {
                Button(action: toggle) {
                    HStack(alignment: .firstTextBaseline, spacing: Drawn.caretGap) {
                        Text(listOpen ? list.line : line)
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.amberText)
                            .fixedSize(horizontal: false, vertical: true)
                        DWCaret(colour: DWPalette.amberText)
                            .rotationEffect(.degrees(listOpen ? 180 : 0))
                            .centredOnWords(CGFloat(Typeface.Mac.Size.small.rawValue))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(listOpen ? list.line : SourcesWords.missingHint)
                if listOpen {
                    tracks(list)
                }
            } else {
                Text(line)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.amberText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(EdgeInsets(top: 0, leading: Drawn.inset, bottom: Drawn.lineBelow, trailing: Drawn.side))
    }

    /// Every missing track, as the card lists them: a heading a disc where there are some, each track's number in the
    /// readout face right-aligned in its column, its title on one line, and what an older server counted unnamed.
    private func tracks(_ list: Sources.MissingList) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(list.discs) { (disc: Sources.MissingDisc) in
                if list.headings {
                    Text(SourcesWords.disc(disc.number).titled)
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.t3)
                        .padding(.top, disc.id == 0 ? 0 : SourceCardLook.discAbove)
                        .padding(.bottom, SourceCardLook.discBelow)
                }
                ForEach(disc.rows) { (row: Sources.MissingRow) in
                    HStack(alignment: .firstTextBaseline, spacing: SourceCardLook.numberGap) {
                        Text(row.shownNumber)
                            .font(Typeface.Mac.mono(.label))
                            .foregroundStyle(DWPalette.t3)
                            .fixedSize()
                            .frame(minWidth: SourceCardLook.numberColumn, alignment: .trailing)
                        Text(row.title)
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.text)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .help(row.title)
                    }
                    .frame(height: CGFloat(SourceCardLook.missingRow))
                }
            }
            if list.unnamed > 0 {
                Text(SourcesWords.andMore(list.unnamed))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t3)
                    .padding(.leading, SourceCardLook.numberColumn + SourceCardLook.numberGap)
                    .frame(height: CGFloat(SourceCardLook.missingRow))
            }
        }
    }
}
