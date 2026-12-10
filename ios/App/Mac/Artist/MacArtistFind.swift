import DeadwaxCore
import SwiftUI

/// (A4b - notes/ios.md "The artist's own search on the Mac, A4b (10 Dec)") The artist page's box on the Mac, last in its
/// toolbar after what folds (one, outside the fits): DWField's well, 250 wide in every fit, the magnifying glass,
/// "Search their albums and songs" - "Search AC/DC's albums and songs" to VoiceOver - and ✕ while it holds words. Each
/// keystroke the find's `type`; its keys a page's Find's (FindKeys, through the page's `hooks`): ⌘F, Return asking both
/// halves and handing the keyboard to what was found, ↓ the same, and Escape's two steps (App Design's Q1, B).
struct MacArtistFindBox: View {
    let find: ArtistFindModel
    let name: String
    let hooks: FindHooks
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DWPalette.t3)
                .accessibilityHidden(true)
            TextField(ArtistFindWords.placeholder,
                      text: Binding(get: { find.text }, set: { (typed: String) -> Void in find.type(typed) }),
                      prompt: Text(ArtistFindWords.placeholder).foregroundStyle(DWPalette.t3))
                .textFieldStyle(.plain)
                .font(Typeface.Look.text(.field))
                .foregroundStyle(DWPalette.fieldText)
                .autocorrectionDisabled()
                .focused(focused)
                .focusEffectDisabled()
                .findKeys(hooks, focused: focused)
                .accessibilityLabel(ArtistFindWords.label(name))
            if !find.text.isEmpty {
                Button {
                    find.clear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DWPalette.t3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(SearchWords.clear)
            }
        }
        .padding(.horizontal, 8)
        .lookHeight(DWLook.here.fieldHeight)
        .background {
            DWWell(focused: focused.wrappedValue)
                .contentShape(DWTarget(face: DWCorners.buttonShape))
                .onTapGesture { focused.wrappedValue = true }
        }
        .frame(width: MacArtistFindDrawn.box)
    }
}

/// (A4b) "Songs for “back”"'s table: a header of its own, fixed (App Design's Q5 - no key: nothing kept, dragged or
/// hidden) - Song, Album 260, Year 64, In Your Library 250, the buttons 150 - over Search's own rows (SearchRowView, as
/// Search's table draws them: MacSearchTableRow through a SearchTableDesk), the find's song doors and the page's
/// MacSearchTable (its selection, Return and pointer) in their environment; the songs' foot under them. A row's Album
/// rides in Search's Kind slot (App Design's Q4 - ArtistFind.songAlbums), never its Artist cell; what VoiceOver reads
/// is the row's own line, Search's. Each line a line of the page's lazy stack, keyed in its scroll view (`flow`).
struct MacArtistFoundSongs: View {
    let find: ArtistFindModel
    let found: ArtistFound
    let table: MacSearchTable
    let flow: MacListFlow

    @Environment(\.macRowSize) private var rowSize
    @GestureState private var drag: MacColumnDrag? = nil
    @State private var hover = MacColumnHover()
    @State private var front = MacColumnsFront()

    /// Search's columns, the Kind's slot titled Album.
    static let columns: [SearchTable.Column] = [.name, .kind, .year, .place, .actions]

    var body: some View {
        let rows = found.reading.rows
        let head = MacColumnHeader(columns: Self.columns.map(Self.column), controls: [Self.columns.count - 1], key: nil,
                                   hideable: false, sort: nil, coverGrowth: rowSize.requestCoverGrowth, rowSize: rowSize,
                                   scrollsAtLeast: false, drag: $drag, hover: hover, front: front)
        let fit = head.fit(flow.width)
        let layout = MacSearchColumns(columns: fit.shown.map { (index: Int) -> SearchTable.Column in Self.columns[index] },
                                      widths: fit.widths.map { (width: Double) -> CGFloat in CGFloat(width) },
                                      striped: ArtistFind.songStripes(rows))
        let albums = ArtistFind.songAlbums(rows, found.marks)
        let desk = SearchTableDesk(row: { (row: SearchTableRow) -> AnyView in
            AnyView(MacSearchTableRow(row: Self.album(row, albums[row.id])))
        }, heading: { (_: String) -> AnyView in AnyView(EmptyView()) },
                                   rowHeight: rowSize.requestRowHeight, indent: MacSearchLook.indent)
        if !rows.isEmpty { head.header(fit) }
        ForEach(rows.map { (row: SearchRow) -> FoundSongLine in FoundSongLine(row: row, flow: flow) }) { (line: FoundSongLine) in
            SearchRowView(row: line.row, marks: found.marks, top: false)
                .padding(.horizontal, SearchLook.side)
                .environment(\.searchTable, desk)
                .environment(\.macSearchColumns, layout)
                .environment(table)
                .environment(find.doors)
        }
        ArtistFindSongsFoot(find: find, reading: found.reading, personal: found.marks.personal,
                            font: Typeface.Mac.text(.base))
            .padding(.horizontal, MacArtistFindDrawn.side)
    }

    /// A column's heading and width: the song taking what the rest leave.
    private static func column(_ column: SearchTable.Column) -> MacListColumn {
        switch column {
        case .name: return MacListColumn(title: ArtistFindWords.songColumn, width: .flexible, key: "song")
        case .kind: return MacListColumn(title: ArtistPageFacts.Words.album, width: .fixed(MacArtistFindDrawn.album),
                                         key: "album")
        case .year: return MacListColumn(title: ArtistPageFacts.Words.year, width: .fixed(MacArtistFindDrawn.year),
                                         key: "year")
        case .place: return MacListColumn(title: ArtistPageFacts.Words.inYourLibrary,
                                          width: .fixed(MacArtistFindDrawn.place), key: "inYourLibrary")
        case .artist, .actions: return MacListColumn(title: ArtistPageFacts.Words.actions,
                                                     width: .fixed(MacArtistFindDrawn.buttons), key: "actions")
        }
    }

    /// A song's row with its album's words in the Kind slot, the rest - its Artist cell among them - as Search made it;
    /// one with none here (an album under its song) as it was, its Kind its kind.
    static func album(_ row: SearchTableRow, _ album: String?) -> SearchTableRow {
        guard let album else { return row }
        let made = row.cells
        return SearchTableRow(id: row.id, title: row.title,
                              cells: SearchTable.Cells(kind: album, artist: made.artist, year: made.year, place: made.place,
                                                       held: made.held, about: made.about),
                              actions: row.actions, spoken: row.spoken, picture: row.picture, stripedAs: row.stripedAs,
                              dimmed: row.dimmed, busy: row.busy, disabled: row.disabled, indented: row.indented,
                              disclosure: row.disclosure, act: row.act)
    }
}

/// A song's line in the page's lazy stack, by its key in the page's scroll view: ↑ and ↓ bring it into view as they do
/// the page's other lists' rows.
private struct FoundSongLine: Identifiable {
    let row: SearchRow
    let flow: MacListFlow
    var id: String { flow.key(SearchTable.lineID(row, top: false)) }
}

/// (A4b) As drawn (ArtistSearch): the box 250 in every fit; the songs' columns; the page's 22 in.
enum MacArtistFindDrawn {
    static let box: CGFloat = 250
    static let album: Double = 260
    static let year: Double = 64
    static let place: Double = 250
    static let buttons: Double = 150
    static let side: CGFloat = 22
}
