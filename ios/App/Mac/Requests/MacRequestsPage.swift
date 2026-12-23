import DeadwaxCore
import SwiftUI

/// Requests on the Mac (the redesign, slice R8 - notes/ios.md "The redesign, slice R8: Requests"; Requests.dc.html): a
/// table of every download, under the toolbar's Search Soulseek and All | Active | Done, the status bar saying how many
/// there are and how fast they come.
///
/// - **The toolbar** (RequestTools): (with Get albums) "Search Soulseek", Artist and Album, and Search - the phone's
///   boxes' fields in the bar (RequestSearchFields), Return in Artist moving to Album and Return in Album searching, Tab
///   between them. (U8d - notes/ios.md "Search Soulseek in the side panel, on the Mac (U8d)"; App Design's Q18) Search
///   opens Sources (AppNavigation.getManual) - (S3) under the toolbar, Downloads | Sources, the
///   table kept under Downloads. It lasts while Requests' root is in front; a new Search
///   replaces it. The words are kept until a download is asked for from it - a card's Get, a pick or a Join - which
///   empties them, that search done; Sources ended any other way (another tab, a Done row's album opened, a new
///   Search) leaves them (Core's ManualSearch.Words, as the phone's boxes have it). Then All | Active | Done, and Clear
///   done at the right. Where the page is narrower it folds (the first that fits): the label goes and the fields narrow,
///   then All | Active | Done and Clear done become one pop-up - so every control is in reach from the smallest window
///   up, and beside a side panel.
/// - **The table** (MacTable's rules, Core's RequestFilter, RequestColumns and RequestAction): Album, Artist, From,
///   Progress, Speed and the row's buttons, grouped Downloading, Waiting, Needs attention and Done - each heading only
///   over rows. Progress is a download's meter and its files, a place in the queue, why it stopped (in red), or how it
///   ended in a chip's few words (the whole sentence its help, and what VoiceOver hears) and when; nothing in it draws
///   past its cell. Speed is the rate as measured here, a dash for none. A click selects a row; ↑ ↓ Home End move the
///   selection; a double click or Return opens one done. In a window as it first opens the table fits its page. (The
///   Mac's Row Size) Its rows are View > Row Size's - Small its drawing's 34 with a 22 cover, Medium and Large every
///   list's 40 with 28 and 52 with 40 (MacRowSize.requestRowHeight and requestCover) - the meter as it is, centred;
///   the album's least grows with the cover (RequestColumns.albumLeast(_:)), so its title keeps its room.
/// - **On the shared list** (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)"; u6c-build.md, App Design's
///   answers of 5 Dec): the table is a MacColumnList under `requests`, so it has every list's ways - its columns drag
///   and hide (all but Album and the buttons; the header's right-click and View > Columns), what's kept kept on this
///   Mac; type to select on the album's title, Escape and a click on the ground let the selection go; a row lights under
///   the pointer, letting go as the rows move. Album, Artist and From sort within each heading - the headings keep
///   their order, Progress and Speed never sort - kept on this Mac (`deadwax-mac-requests-order`), Default Order putting
///   the board's own back, and the status bar naming an order whose column is hidden. The one Another source in the
///   accent is the first drawn (RequestColumns.primary). Artist and From have their whole words in their help. Its
///   cells, buttons, note and selected line are the page's own; narrower than its columns' least it scrolls sideways.
/// - **The buttons** (RequestAction.buttons): a row's main one - Cancel (asking first with Confirm before cancelling on,
///   as the phone's ✕ does, and then cancelling only the row as it is by then), Another source - and a done row's Play
///   (its album from the first song, in the click, when its songs are in hand, else Open's) and Open. A refused row's
///   Same source again is its •••; every row's actions are its right-click too.
/// - **A row is one element for VoiceOver**: everything it shows, who asked and which try included
///   (RequestSpoken.row), its actions named as its buttons are.
/// - **What happened** (U2c - notes/ios.md "Requests say what happened (U2c)"): a download's Progress says its time
///   left after its files ("3 of 11 · 6 min left"); a row's note under its cells, part of the row, holds the server's
///   notice - in red where it is, or begins with, the row's error, its Progress cell then empty - and on a refused
///   row the next source Another source would take (RequestNote); a row with neither is as tall as before. Above the
///   status bar, the selected download's line (RequestSelected): who, where from, its quality and size, which try and
///   who it came from before. Its quality and size are in its help and what VoiceOver hears too.
/// - **A download that replaces a copy** (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23 Dec)"): the
///   sentence of a copy that waits for an answer, its counts and what the download is for in the row's note, its Progress
///   cell empty; the row's button its main answer, the rest its •••, for someone with Look After the Library. Replace
///   Anyway asks first, in the note, Not Now and Replace Anyway in the buttons' place, until the row stops offering it.
///   Done, its chip says Replaced, Kept yours or Nothing replaced, deadwax's own sentence its help.
/// - **The status bar**: "1 downloading", "2 waiting", "1 needs attention", "3 done", and the speed summed.
/// - The edges as the phone has them: deadwax out of reach, a look that failed (the rows below as last answered),
///   downloads not kept track of, nothing yet.
///
/// Left out: Other sources on a download's row (James: "just leave it out") and the drawing's Files, Other sources and
/// Log tabs (no route gives what they show); "slskd connected" (nothing says it); a done row's speed (deadwax doesn't
/// keep one).
struct MacRequestsPage: View {
    @Environment(RequestsModel.self) private var requests
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player
    /// (U8d) Search's Get (AppNavigation.getManual) - (S3) under the toolbar - and how it ended (`manualEnded`).
    @Environment(AppNavigation.self) private var navigation
    /// (The Mac's Row Size) The rows' height and their cover, and the album's least - View > Row Size's.
    @Environment(\.macRowSize) private var rowSize

    @State private var filter: RequestFilter = .all
    @State private var selected: String?
    /// The row whose Cancel is asking first - kept as the board has it now (RequestFilter.cancellable), and let go
    /// once it can't be cancelled any more.
    @State private var confirming: RequestRow?
    /// (F4c) The question before Replace Anyway: its row, and the copy it was opened over - never the cancel question's -
    /// and let go once the row stops offering it or is another's copy (RequestsView.questioned).
    @State private var replacing: ReplaceQuestion?
    /// (U8d) The words in the toolbar's Artist and Album boxes - kept here, so they outlast Sources ended without a
    /// download asked for, and emptied after one (`manualEnded`); handed to the fields as a binding, so a letter typed
    /// redraws the fields, never the table. (Its fix round) Named for the boxes: no other name on the page is it.
    @State private var boxes = ManualSearch.Words()
    /// (U8d's fix round) The words Search last asked with, exactly as typed: written by `search()`, read only as its Get
    /// ends - the boxes emptied by a download asked for only while they still read these (ManualSearch.Words.ended).
    @State private var searchedWith = ManualSearch.Words()
    /// The toolbar's field with the cursor - read by the fields alone (RequestSearchFields), so the cursor moving draws
    /// the table no more than a letter typed does.
    @FocusState private var focused: RequestSearchFields.Field?
    /// (U6c-1) The order from the header, kept on this Mac: "" - the board's own - until a header is clicked.
    @AppStorage(MacListOrders.Requests.storageKey) private var orderKept = ""
    /// (U6c-1) The table's lines in that order, made once per answer and order - never as the page is drawn.
    @State private var sorting = MacListOrders.Kept<SortedKey, [MacTable.Line<String>]>()

    /// (U6c-1) What the sorted lines are made from: the filter's lines in the board's order, each row's fact in the
    /// sorted column, and the order.
    struct SortedKey: Equatable {
        let lines: [MacTable.Line<String>]
        let facts: [MacListOrders.Fact]
        let sorted: MacColumns.Sorted
    }

    var body: some View {
        let board = requests.board
        let mine = manualGet
        MacPage {
            tools(board, downloads: mine?.tab != .sources)
        } content: {
            // (S3) your own search's Downloads | Sources under the toolbar, the one not shown kept installed and hidden
            // (DockLayer) as the album page keeps its tracklist: the table keeps its selection, Sources its search
            // and the words edited in Search Again
            VStack(alignment: .leading, spacing: 0) {
                if let mine {
                    MacGetTabs(get: mine, inset: Drawn.tabsInset)
                }
                ZStack(alignment: .topLeading) {
                    content(board)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .modifier(DockLayer(shown: mine?.tab != .sources))
                    if let mine {
                        MacGetSources(get: mine)
                            .padding(Drawn.list)
                            .modifier(DockLayer(shown: mine.tab == .sources))
                    }
                }
            }
        }
        // the downloads' speed in the readout face (25 Nov): it changes with every poll
        // (U6c-1) and the order, where nothing else names it - its column hidden
        .macStatus(MacStatusItems.Items(leading: reachability.online ? RequestFilter.status(board) + unseenOrder(board) : [],
                                        readouts: [RequestWords.speed(RequestFilter.speed(board))]))
        // (U8d) Search's Get over: the toolbar's words emptied after a download asked for from it, else
        // kept - Core's rule, the phone's boxes' own; (its fix round) and kept if edited since that search was asked
        .onChange(of: navigation.manualEnded) { (_: ManualGetEnded, ended: ManualGetEnded) -> Void in
            boxes.ended(got: ended.got, askedWith: searchedWith)
        }
        .confirmationDialog(confirming?.cancelWords.question ?? "",
                            isPresented: Binding(get: { confirming != nil }, set: { (up: Bool) -> Void in
                                if !up { confirming = nil }
                            }), titleVisibility: .visible, presenting: confirming) { (row: RequestRow) in
            Button(row.cancelWords.action.titled, role: .destructive) { confirmed(row.key) }
            Button(RequestWords.keepIt.titled, role: .cancel) {}
                .returnCancels()
        }
        .onChange(of: board) { (_: RequestsView, now: RequestsView) -> Void in
            selected = MacTable.kept(selected, in: MacTable.rows(filter.lines(now)))
            // a question asked over a row that has moved on since (being filed, filed, gone) goes with it
            if let asked = confirming {
                confirming = RequestFilter.cancellable(asked.key, in: now)
            }
            if questioned(now) == nil { replacing = nil }
        }
        .onChange(of: filter) { (_: RequestFilter, now: RequestFilter) -> Void in
            // a selection the filter hides is let go, so Return never opens a row out of sight
            selected = MacTable.kept(selected, in: MacTable.rows(now.lines(requests.board)))
        }
    }

    /// (Mac Sources on the page, S3) Your own search's Get (AppNavigation.getManual), while there is one.
    private var manualGet: MacSourcesGet? {
        guard let get = navigation.macSources, get.from == .requests else { return nil }
        return get
    }

    /// (S3) MacSourcesRequests.dc.html's numbers.
    private enum Drawn {
        static let tabsInset: CGFloat = 10      // drawn: .tabs padding 0 10px
        static let list: CGFloat = 12           // drawn: .list padding 0 12px, filters margin-top 12px; the foot own
    }

    // MARK: the toolbar

    /// The toolbar as drawn where it fits, then narrower, then folded (RequestTools) - (S3) with `downloads` false
    /// (your own search's Sources showing), the fields and Search alone seen: All | Active | Done and Clear Done are
    /// the downloads'. (Slice B's review) Hidden, never left out (DockLayer): each fit measures the same on both tabs,
    /// so no switch moves the toolbar to another fit, whose fields would be made again - the cursor lost, the boxes
    /// moved.
    private func tools(_ board: RequestsView, downloads: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            toolbar(board, .full, downloads: downloads)
            toolbar(board, .compact, downloads: downloads)
            toolbar(board, .folded, downloads: downloads)
        }
    }

    private func toolbar(_ board: RequestsView, _ fit: RequestTools.Fit, downloads: Bool) -> some View {
        HStack(spacing: 6) {
            if server.access.can(.request) {
                // (U8d) the label, the two fields and Search, a view of their own handed the words as a binding: a
                // letter typed draws them alone, never the table
                RequestSearchFields(words: $boxes, focused: $focused, fit: fit, online: reachability.online,
                                    search: search)
                if !RequestTools.folds(fit) {
                    MacGroove().modifier(DockLayer(shown: downloads))
                }
            }
            if RequestTools.folds(fit) {
                Spacer(minLength: 0)
                shownMenu(board).modifier(DockLayer(shown: downloads))
            } else {
                DWSegmented(options: RequestFilter.allCases, words: { (option: RequestFilter) -> String in option.label },
                            chosen: $filter, spoken: RequestFilter.spoken, large: true)
                    .modifier(DockLayer(shown: downloads))
                Spacer(minLength: 0)
                Button(RequestWords.clearDone.titled) { clear() }
                    .buttonStyle(DWButtonStyle())
                    .disabled(!clearable(board))
                    .modifier(DockLayer(shown: downloads))
            }
        }
    }

    /// The folded toolbar's pop-up, named for what the table shows: All, Active or Done, and Clear done under them.
    private func shownMenu(_ board: RequestsView) -> some View {
        DWPopUp(words: filter.label.titled) {
            Picker(RequestFilter.spoken, selection: $filter) {
                ForEach(RequestFilter.allCases, id: \.self) { (option: RequestFilter) in
                    Text(option.label.titled).tag(option)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button(RequestWords.clearDone.titled) { clear() }
                .disabled(!clearable(board))
        }
        .accessibilityLabel(RequestFilter.spoken)
        .accessibilityValue(filter.label)
    }

    private func clearable(_ board: RequestsView) -> Bool {
        board.clearable && reachability.online
    }

    private func clear() {
        confirming = nil
        requests.clear()
    }

    /// Search, from the button or Return in Album: the words as typed, a new search each time - (U8d, S3) under
    /// Requests' Sources (AppNavigation.getManual), in place of any before it, numbered as every Get's. Nothing while a
    /// field is blank or deadwax is out of reach - and never a Get: only a card's. (Its fix round) The words it asks
    /// with remembered, as typed.
    private func search() {
        guard boxes.searchable, reachability.online else { return }
        searchedWith = boxes
        navigation.getManual(GetRequest(id: GetRequest.numbered(),
                                        release: GetRelease.manual(artist: boxes.artist, album: boxes.album),
                                        subtitle: ManualSearch.subtitle, search: SourcesSearch()))
    }

    // MARK: the page

    @ViewBuilder private func content(_ board: RequestsView) -> some View {
        if !reachability.online {
            note(RequestWords.offline)
        } else if !requests.trackingEnabled {
            notice(RequestWords.untracked,
                   line: server.access.seesDetail ? RequestWords.untrackedRuns : RequestWords.untrackedText)
        } else if board.empty && !requests.answered {
            ProgressView()
                .padding(20)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(AlbumPageLines.loading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if let failure = requests.failure {
                    unreached(failure, empty: board.empty)
                }
                if board.empty {
                    if requests.failure == nil {
                        notice(RequestWords.nothingYet,
                               line: RequestWords.emptyLine(gets: server.access.can(.request), device: Platform.device))
                    }
                } else {
                    table(board)
                    // (U2c) the selected download's line, above the status bar: a done row's, or none, says nothing
                    if let line = RequestSelected.of(selected.flatMap { (key: String) -> RequestRow? in
                        Self.byKey(board)[key]
                    }) {
                        selectedLine(line)
                    }
                }
            }
        }
    }

    /// (U2c) The selected download's line (RequestSelected): "Dummy · Portishead · from glassbeads · FLAC 16/44.1 · 318
    /// MB · 2nd try · Earlier: …" - the words' face at .s in the second colour, its quality and size in the readout face,
    /// as the drawing's panel header has them - wrapped rather than cut, on the frame's rule.
    private func selectedLine(_ line: RequestSelected) -> some View {
        let dot = " \u{00B7} "
        var said = Text(line.lead)
        if let facts = line.facts {
            said = Text("\(said)\(Text(verbatim: dot))\(Text(facts).font(Typeface.Mac.mono(.small)))")
        }
        if let rest = line.rest {
            said = Text("\(said)\(Text(verbatim: dot + rest))")
        }
        return said
            .font(Typeface.Mac.text(.small))
            .foregroundStyle(DWPalette.t2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, CGFloat(RequestColumns.selectedAbove))
            .padding(.horizontal, CGFloat(RequestColumns.selectedSide))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { DWRule(colour: DWPalette.frame) }
    }

    private func note(_ words: String) -> some View {
        Text(words)
            .font(Typeface.Mac.text(.base))
            .foregroundStyle(DWPalette.t2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(20)
    }

    private func notice(_ title: String, line: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Typeface.Mac.text(.h3).weight(.semibold))
                .foregroundStyle(DWPalette.head)
            Text(line)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
    }

    /// A look that failed: what went wrong in a listener's words, the rows under it as the last answer had them.
    private func unreached(_ failure: any Error, empty: Bool) -> some View {
        let line = ErrorWords.of(failure, admin: server.access.seesDetail, service: .downloads)
        return VStack(alignment: .leading, spacing: 6) {
            Text(RequestWords.unreached)
                .font(Typeface.Mac.text(.h3).weight(.semibold))
                .foregroundStyle(DWPalette.head)
            ErrorNote(text: line.text, detail: line.detail)
            Text(RequestWords.keepsAsking(empty: empty))
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
    }

    // MARK: the table (U6c-1: the shared list)

    /// (U6c-1) The table's name in what this Mac keeps of its widths and hidden columns (MacColumnStore).
    static let list = "requests"

    /// The table's columns, Requests.dc.html's (RequestColumns): each by its column's key - what this Mac keeps of it
    /// and its order are kept under it - the buttons' untitled, so it never drags, hides or sorts.
    private static let columns: [MacListColumn] = RequestColumns.Column.allCases.enumerated().map {
        (index: Int, column: RequestColumns.Column) -> MacListColumn in
        MacListColumn(title: RequestColumns.title(column), width: RequestColumns.widths[index], key: column.rawValue)
    }

    /// The buttons' column: its cells are buttons, so a double-click there is theirs.
    private static let buttonsColumn = RequestColumns.Column.allCases.count - 1

    /// (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)") The table, on the shared list (MacColumnList) under
    /// `requests`: its columns drag and hide (all but Album and the buttons), Album, Artist and From sort within each
    /// heading, a row lights under the pointer, and the keys, type to select, Escape and the ground's click are the
    /// list's. Its cells, buttons, note and selected line are the page's; its rows View > Row Size's own (34 with a 22
    /// cover at Small), its note under a row's cells inside the row, the row dimmed whole while it's being cancelled, and
    /// narrower than its columns' least it scrolls sideways, header and rows together.
    private func table(_ board: RequestsView) -> some View {
        let rows = Self.byKey(board)
        let lines = drawnLines(board, rows: rows)
        let drawn = MacTable.rows(lines).compactMap { (key: String) -> RequestRow? in rows[key] }
        // (U6c-1, App Design's answer 6) the one Another source in the accent: the first drawn
        // - (F4c) or a replace's main answer - of those this person may press
        let gets = server.access.can(.request)
        let looksAfter = server.access.can(.library)
        let primary = RequestColumns.primary(lines, rows: rows, gets: gets, looksAfter: looksAfter)
        let runs = server.access.seesDetail
        let asked = questioned(board)?.key
        return MacColumnList(columns: Self.columns, rows: drawn, lines: Self.headed(lines),
                             controls: [Self.buttonsColumn],
                             voice: { (row: RequestRow) -> MacRowVoice in voice(row) },
                             key: Self.list, hideable: true, sort: listSort,
                             named: { (row: RequestRow) -> String in row.title }, letsGo: true,
                             rowHeight: rowSize.requestRowHeight, coverGrowth: rowSize.requestCoverGrowth,
                             below: { (row: RequestRow, on: Bool) -> AnyView? in
                                 // (U2c) what happened, under the row's cells and part of the row: with none, the row
                                 // is as tall as it was
                                 RequestNote.of(row, gets: gets, looksAfter: looksAfter, runs: runs,
                                                asking: row.key == asked).map { (note: RequestNote) -> AnyView in
                                     AnyView(rowNote(note, on: on))
                                 }
                             },
                             scrollsAtLeast: true,
                             dimmed: { (row: RequestRow) -> Bool in row.dimmed },
                             selected: $selected,
                             // a double click or Return opens a done row's album
                             open: { (row: RequestRow) -> Void in
                                 if row.opens != nil { requests.open(row) }
                             },
                             menu: { (row: RequestRow) -> RequestRowMenu in
                                 RequestRowMenu(row: row, offered: offered(row), act: act)
                             }
        ) { (row: RequestRow, column: Int) in
            cell(row, column, primary: primary)
        }
        // what this filter shows nothing of, under the header
        .overlay(alignment: .topLeading) {
            if lines.isEmpty {
                note(filter.nothing)
                    .padding(.top, CGFloat(MacLook.headerHeight))
                    .allowsHitTesting(false)
            }
        }
    }

    /// Every row on the board by its key.
    private static func byKey(_ board: RequestsView) -> [String: RequestRow] {
        let all = RequestSection.allCases.flatMap { (section: RequestSection) -> [RequestRow] in board.rows(section) }
        return Dictionary(all.map { (row: RequestRow) -> (String, RequestRow) in (row.key, row) },
                          uniquingKeysWith: { (first: RequestRow, _: RequestRow) -> RequestRow in first })
    }

    /// The headings in the header's style (titled), as every list's heading is drawn.
    private static func headed(_ lines: [MacTable.Line<String>]) -> [MacTable.Line<String>] {
        lines.map { (line: MacTable.Line<String>) -> MacTable.Line<String> in
            if case .group(let title) = line { return .group(title.titled) }
            return line
        }
    }

    // MARK: the order (U6c-1)

    /// The order kept on this Mac: nil - the board's own - until a header is clicked, and again after Default Order.
    private var listOrder: MacColumns.Sorted? { MacListOrders.Requests.order(orderKept) }

    /// (U6c-1, App Design's answer 4) The table's lines: the filter's headings each over its rows - in the board's
    /// order, or the header's within each heading (MacListOrders.Requests), made once per answer and order (`sorting`)
    /// and never as the page is drawn. A poll moves nothing: what the order reads (an album's words, its artist, its
    /// source) never changes with a download's progress.
    private func drawnLines(_ board: RequestsView, rows: [String: RequestRow]) -> [MacTable.Line<String>] {
        let lines = filter.lines(board)
        guard let sorted = listOrder else { return lines }
        let facts = MacTable.rows(lines).map { (key: String) -> MacListOrders.Fact in
            rows[key].map { (row: RequestRow) -> MacListOrders.Fact in
                MacListOrders.Requests.fact(row, key: sorted.key)
            } ?? .words(nil)
        }
        return sorting.value(SortedKey(lines: lines, facts: facts, sorted: sorted)) {
            MacListOrders.Requests.lines(lines, rows: rows, by: sorted)
        }
    }

    /// (U6c-1, answers 4 and 5) The header: the arrow on the order's column (none in the board's own order), Album,
    /// Artist and From's clicks choosing the next - A to Z, then its reverse - and Default Order putting the board's own
    /// back.
    private var listSort: MacListSort {
        let kinds = MacListOrders.Requests.kinds
        let now = listOrder
        return MacListSort(kinds: kinds, sorted: now, clicked: { (key: String) -> Void in
            guard let kind = kinds[key] else { return }
            orderKept = MacListOrders.written(MacListOrders.clicked(key, kind: kind, now: now))
        }, defaultOrder: { orderKept = "" })
    }

    /// (U6c-1) The status bar's item for the order while nothing else names it (U5c's rule): one that isn't the board's
    /// own, its column hidden - read from the order kept and the table's hidden columns alone.
    private func unseenOrder(_ board: RequestsView) -> [String] {
        guard !board.empty,
              let words = MacListOrders.unseen(listOrder, standing: nil, popUp: false,
                                               kinds: MacListOrders.Requests.kinds,
                                               hidden: { () -> Set<String> in
                                                   MacColumnStore.shared.kept(Self.list).hidden
                                               },
                                               title: { (key: String) -> String in
                                                   RequestColumns.Column(rawValue: key).map(RequestColumns.title) ?? ""
                                               })
        else { return [] }
        return [words]
    }

    // MARK: a row

    /// (U6c-1, App Design's answer 15) A row as VoiceOver reads it, one element: everything it shows, who asked and
    /// which try included (RequestSpoken.row), its actions named as its buttons are - a button only where its activation
    /// does something (a done row, which opens).
    private func voice(_ row: RequestRow) -> MacRowVoice {
        var actions = offered(row).map { (action: RequestAction) -> MacRowAction in
            MacRowAction(words: action.words(row)) { act(action, row) }
        }
        // (F4c) while it asks before Replace Anyway, the question's two answers
        let asked = askedAnswer(row)
        if let asked {
            actions = [MacRowAction(words: ReplaceCopy.notNow) { replacing = nil },
                       MacRowAction(words: asked.label) { replaceNow() }]
        }
        return MacRowVoice(label: RequestSpoken.row(row, runs: server.access.seesDetail,
                                                    gets: server.access.can(.request),
                                                    looksAfter: server.access.can(.library), asking: asked != nil,
                                                    note: openNote(row)),
                           actions: actions, button: row.opens != nil)
    }

    /// Everything a row offers: its buttons', its •••'s, its right-click's and VoiceOver's.
    private func offered(_ row: RequestRow) -> [RequestAction] {
        RequestAction.offered(row, gets: server.access.can(.request), online: reachability.online,
                              looksAfter: server.access.can(.library))
    }

    /// A row's cell in the column at `column` (RequestColumns.Column's order): the list lays it out, 10 in either side
    /// at its column's width, cut short with its whole in its help.
    @ViewBuilder private func cell(_ row: RequestRow, _ column: Int, primary: String?) -> some View {
        let on = selected == row.key
        switch RequestColumns.Column.allCases[column] {
        case .album:
            albumCell(row)
        case .artist:
            // (U6c-1, answer 11) the whole words in its help
            Text(row.artist)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(on ? DWPalette.selt : DWPalette.t2)
                .lineLimit(1)
                .help(row.artist)
        case .from:
            Text(row.from ?? "")
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(on ? DWPalette.selt : DWPalette.t2)
                .lineLimit(1)
                .help(row.from ?? "")
        case .progress:
            progressCell(row)
        case .speed:
            speedCell(row)
        case .actions:
            actionsCell(row, primary: primary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// (U2c) A row's note (RequestNote), under its cells inside the row - the list lays it as wide as the columns before
    /// the buttons: its words from the album's (RequestColumns.noteLeading) to a cell's 10 short of that end
    /// (noteTrailing) - to the end of the Speed column with every column shown - in the words' face at .s, wrapped whole
    /// and never cut: the notice as the server sent it in the second colour (in red where it is, or begins with, the
    /// row's error, its Progress cell then empty, so it is drawn once), and the next source's lead in the first text
    /// colour, " - ", its summary in the second. (F4c) A replace's: what it is for before what became of it; the sentence
    /// of a copy that waits in the warning amber, its counts, and the plan's own words for whoever runs deadwax; that the
    /// next source is being asked, what this person may not press, and Replace Anyway's question while the row asks it.
    private func rowNote(_ note: RequestNote, on: Bool) -> some View {
        let quiet = on ? DWPalette.selt : DWPalette.t2
        return VStack(alignment: .leading, spacing: 2) {
            if let purpose = note.purpose {
                Text(purpose).foregroundStyle(quiet)
            }
            if let notice = note.notice {
                Text(notice)
                    .foregroundStyle(note.red ? DWPalette.redChipText : on ? DWPalette.selt : DWPalette.t2)
            }
            if let waiting = note.waiting {
                Text(waiting).foregroundStyle(DWPalette.amberText)
            }
            if let counts = note.counts {
                Text(counts).foregroundStyle(quiet)
            }
            if let detail = note.detail {
                Text(detail).foregroundStyle(quiet)
            }
            if let next = nextWords(note, on: on) {
                // one Text, so it wraps as a sentence
                next
            }
            if let asking = note.asking {
                Text(asking).foregroundStyle(quiet)
            }
            ForEach(note.off, id: \.self) { (words: String) in
                Text(words).foregroundStyle(quiet)
            }
            if let question = note.question {
                Text(question).foregroundStyle(on ? DWPalette.selt : DWPalette.head)
            }
        }
        .font(Typeface.Mac.text(.small))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, CGFloat(RequestColumns.noteLeading(rowSize)))
        .padding(.trailing, CGFloat(RequestColumns.noteTrailing))
        .padding(.bottom, CGFloat(RequestColumns.noteBelow))
    }

    /// (U2c) The note's next source: "lead - summary", each as sent - the lead in the first text colour, the dash in the
    /// third, the summary in the second; either alone where only it was sent.
    private func nextWords(_ note: RequestNote, on: Bool) -> Text? {
        let lead = note.lead.map { (words: String) -> Text in
            Text(words).foregroundStyle(on ? DWPalette.selt : DWPalette.text)
        }
        let summary = note.summary.map { (words: String) -> Text in
            Text(words).foregroundStyle(on ? DWPalette.selt : DWPalette.t2)
        }
        guard let lead, let summary else { return lead ?? summary }
        return Text("\(lead)\(Text(verbatim: " - ").foregroundStyle(on ? DWPalette.selt : DWPalette.t3))\(summary)")
    }

    /// The cover (.cover: its 1 point edge, square) and the title, the title's whole, which try and who asked
    /// its help.
    private func albumCell(_ row: RequestRow) -> some View {
        HStack(spacing: 8) {
            let addresses = row.cover.map { [ArchiveCoverID(.release, $0.lowercased())] } ?? []
            ArchiveCover(addresses: addresses, size: ArchiveCoverSize.row)
                .frame(width: CGFloat(rowSize.requestCover), height: CGFloat(rowSize.requestCover))
                .clipShape(DWCorners.coverShape)
                .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                .accessibilityHidden(true)
                // (U7a) a click on the cover shown opens the pressing's front full size, and doesn't select the row
                .coverClick(.archive(addresses), album: row.title, artist: row.artist)
            Text(row.title)
                .font(Typeface.Mac.text(.base))
                .lineLimit(1)
        }
        .help(RequestSpoken.help(row))
    }

    /// The Progress column: whatever a row says here is cut short in its cell, never past it - the whole of it the
    /// cell's help, and in what VoiceOver hears. A download's meter keeps its least width; its words beside it give way.
    @ViewBuilder private func progressCell(_ row: RequestRow) -> some View {
        switch row.section {
        case .downloading:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // centred on the row's words, as it was while the row was centred (25 Nov)
                DWMeter(fraction: row.progress / 100)
                    .frame(minWidth: CGFloat(RequestColumns.meterLeast))
                    .centredOnWords(CGFloat(Typeface.Mac.Size.base.rawValue))
                // (U2c) "3 of 11 · 6 min left" while there is a time left: cut first, whole in the help
                Text(RequestColumns.progressText(row))
                    .font(Typeface.Mac.mono(.label))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            .help(RequestColumns.progressHelp(row))
        case .waiting:
            let words = row.progressWords ?? row.brief
            Text(words)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(row.lineTone == .warning ? DWPalette.amberText : DWPalette.t2)
                .lineLimit(1)
                .help(words)
        case .attention:
            let runs = server.access.seesDetail
            let reason = RequestSpoken.reason(row, runs: runs)
            // (U2c) a notice that is the error, or begins with it, is the row's note, in red: drawn there, once
            Text(row.problem ?? (row.noticeIsReason ? nil : reason) ?? "")
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.redChipText)
                .lineLimit(1)
                .help(attentionHelp(row, reason: reason, runs: runs))
        case .done:
            // the chip's few words - what it means first (RequestWords.chipWords) - and when, or why it couldn't open,
            // beside it, cut short where the chip leaves too little
            let note = openNote(row)
            HStack(spacing: 8) {
                DWChip(words: row.chip ?? row.progressWords ?? row.line, tone: row.lineTone == .plain ? .good : .caution)
                    .layoutPriority(1)
                if let note {
                    Text(note)
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.amberText)
                        .lineLimit(1)
                } else if let when = row.when {
                    Text(when)
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.t3)
                        .lineLimit(1)
                }
            }
            .help(doneHelp(row, note: note))
        }
    }

    /// Why a done row's Open couldn't open it, while it says so.
    private func openNote(_ row: RequestRow) -> String? {
        row.opens.flatMap { requests.notes[$0.key] }
    }

    /// What a refused row's line leaves out, over it: the reason under a retry's refusal, and for whoever runs deadwax
    /// the errors' own words.
    private func attentionHelp(_ row: RequestRow, reason: String?, runs: Bool) -> String {
        let shown = row.problem ?? reason
        var said = [row.problem != nil ? reason : nil, row.tries, row.askedBy]
        if runs { said += [row.reasonDetail, row.problemDetail] }
        let ways = row.ways(gets: server.access.can(.request), looksAfter: server.access.can(.library))
        // (F4c) a replace's row says it in its note
        if ways.getOff && row.replace == nil { said.append(RequestWords.getOff) }
        return ([shown] + said).compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    /// A done row's line in full - how it ended, the whole sentence, and when - how it was filed (a manual search's),
    /// and the rest the phone says under it.
    private func doneHelp(_ row: RequestRow, note: String?) -> String {
        let runs = server.access.seesDetail
        let said: [String?] = [row.line, ManualSearch.doneLine(row, edits: server.access.can(.edit)),
                               runs ? row.reasonDetail : nil, !runs && row.reasonTell ? ErrorWords.tell : nil,
                               row.askedBy, note]
        return said.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private func speedCell(_ row: RequestRow) -> some View {
        let rate = RequestFilter.rate(row)
        return Text(RequestFilter.speedText(row))
            .font(Typeface.Mac.mono(.small))
            .foregroundStyle(rate == nil ? DWPalette.t3 : DWPalette.head)
            .lineLimit(1)
    }

    /// The buttons column (240): the row's buttons - (F4c) while it asks before Replace Anyway, the question's two answers
    /// in their place.
    @ViewBuilder private func actionsCell(_ row: RequestRow, primary: String?) -> some View {
        if let asked = askedAnswer(row) {
            HStack(spacing: 6) {
                Button(ReplaceCopy.notNow.titled) { replacing = nil }
                    .buttonStyle(DWButtonStyle(size: .small))
                Button(asked.label.titled) { replaceNow() }
                    .buttonStyle(DWButtonStyle(kind: .danger, size: .small))
            }
        } else {
            buttons(row, primary: primary)
        }
    }

    /// The row's main action - a done row's Play and Open - and its ••• for the rest. `primary`: the row whose Another
    /// source - (F4c) or main answer - is the accent's (RequestColumns.primary).
    private func buttons(_ row: RequestRow, primary: String?) -> some View {
        let gets = server.access.can(.request)
        let looksAfter = server.access.can(.library)
        let more = RequestAction.more(row, gets: gets, looksAfter: looksAfter)
        return HStack(spacing: 6) {
            ForEach(RequestAction.buttons(row, gets: gets, looksAfter: looksAfter), id: \.self) { (action: RequestAction) in
                button(action, row, primary: primary)
            }
            if !more.isEmpty {
                Menu {
                    ForEach(more, id: \.self) { (action: RequestAction) in
                        Button(action.words(row).titled) { act(action, row) }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(Typeface.symbol(.caption2).weight(.semibold))
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(DWButtonStyle(size: .small))
                .fixedSize()
            }
        }
        .disabled(row.busy)
    }

    @ViewBuilder private func button(_ action: RequestAction, _ row: RequestRow, primary: String?) -> some View {
        switch action {
        case .cancel:
            Button(action.words(row).titled) { act(.cancel, row) }
                .buttonStyle(DWButtonStyle(size: .small))
                .disabled(row.cancel == .cancelling || !reachability.online)
                // Leave's reason: who else asked for it
                .help([RequestWords.cancelLabel(row), row.askedBy].compactMap { $0 }.joined(separator: "\n"))
        case .nextPeer, .replace, .another, .keep, .finish:
            Button(action.words(row).titled) { act(action, row) }
                .buttonStyle(DWButtonStyle(kind: Self.nextKind(action, row, primary: primary), size: .small))
        case .askAgain:
            Button(action.words(row).titled) { act(.askAgain, row) }
                .buttonStyle(DWButtonStyle(size: .small))
        case .play:
            Button {
                play(row)
            } label: {
                HStack(spacing: 6) {
                    SharpSymbol(.play)
                        .font(Typeface.symbol(.caption2))
                    Text(action.words(row).titled)
                }
            }
            .buttonStyle(DWButtonStyle(size: .small))
        case .open:
            Button(action.words(row).titled) { act(.open, row) }
                .buttonStyle(DWButtonStyle(size: .small))
                .opacity(requests.opening == row.key ? DWPalette.off : 1)
        }
    }

    /// Another source in the accent when it's the way on - (U6c-1, App Design's answer 6) the first the table draws
    /// (RequestColumns.primary: in the board's own order the board's own, `NextPeer.primary`) - plain otherwise. (F4c) Or
    /// a replace's main answer.
    private static func nextKind(_ action: RequestAction, _ row: RequestRow, primary: String?) -> DWButtonStyle.Kind {
        guard action.leads(row), row.key == primary else { return .normal }
        return .pri
    }

    // MARK: what the buttons do

    /// An action, from its button, its •••, the right-click or VoiceOver.
    private func act(_ action: RequestAction, _ row: RequestRow) {
        switch action {
        case .cancel: tappedCancel(row)
        case .nextPeer: requests.retry(row, same: false)
        case .askAgain: requests.retry(row, same: true)
        case .play: play(row)
        case .open: requests.open(row)
        case .replace, .another, .keep, .finish: answered(action, row)
        }
    }

    /// (F4c) The row Replace Anyway's question is on, as `board` has it, while it can still be asked it.
    private func questioned(_ board: RequestsView) -> RequestRow? {
        board.questioned(replacing, gets: server.access.can(.request), looksAfter: server.access.can(.library))
    }

    /// (F4c) The answer `row` is asking about - Replace Anyway - while it asks.
    private func askedAnswer(_ row: RequestRow) -> ReplaceCopy.Button? {
        row.question(replacing, gets: server.access.can(.request), looksAfter: server.access.can(.library))
    }

    /// (F4c) An answer to a download that replaces a copy: sent, or - Replace Anyway - asked in its row first, the
    /// question said as it takes the buttons' place.
    private func answered(_ action: RequestAction, _ row: RequestRow) {
        let ways = row.ways(gets: server.access.can(.request), looksAfter: server.access.can(.library))
        guard !row.busy, let button = ways.answers.first(where: { $0.answer == action.answer }) else { return }
        if button.asks {
            guard let question = requests.asking(over: row) else { return }
            replacing = question
            Notice.announce(ReplaceCopy.replaceAnywayQuestion)
        } else {
            requests.answer(row, button.answer)
        }
    }

    /// (F4c) The question's Replace Anyway: an answer to the copy the question was opened over, on its row as the board has
    /// it now - sent only while that row still shows that copy, and said to have changed where it doesn't (Core's
    /// RequestOverlays.press).
    private func replaceNow() {
        let asked = replacing
        replacing = nil
        guard let asked, server.access.can(.library), let row = requests.board.pressed(asked) else { return }
        requests.answer(row, asked.answer, over: asked)
    }

    /// Cancel: at once, or with Confirm before cancelling on, asking first.
    private func tappedCancel(_ row: RequestRow) {
        guard row.jobId != nil, row.cancel == .ready else { return }
        if ConfirmCancel.read(UserDefaults.standard.string(forKey: ConfirmCancel.storageKey)) {
            confirming = row
        } else {
            confirmed(row.key)
        }
    }

    /// The cancel itself: of the row as the board has it now, and only while it can still be cancelled - a question
    /// answered after its download moved on (being filed, filed) cancels nothing.
    private func confirmed(_ key: String) {
        confirming = nil
        guard let live = RequestFilter.cancellable(key, in: requests.board) else { return }
        requests.cancel(live)
    }

    /// A done row's Play: its album from the first song, in the click with nothing awaited, when its songs are in hand -
    /// otherwise Open's.
    private func play(_ row: RequestRow) {
        if let plays = requests.plays(row) {
            player.play(songs: plays.songs, album: plays.album, at: 0)
        } else {
            requests.open(row)
        }
    }
}

/// (U8d - notes/ios.md "Search Soulseek in the side panel, on the Mac (U8d)") Requests' toolbar's Search Soulseek, as
/// Requests.dc.html draws it: "Search Soulseek" where the toolbar has room for it (RequestTools.labelled), the Artist and
/// Album fields in their wells at the fit's widths, and Search - off until both fields have words, and while deadwax
/// can't be reached. Return in Artist moves to Album, Return in Album searches, Tab goes between them; nothing puts the
/// cursor in a field on its own but Search's "Search Soulseek by hand…" (AppNavigation.manualSearch).
///
/// A view of its own, handed Requests' words and cursor as bindings: a letter typed, or the cursor moved, draws this and
/// never the table under it (Speed B - tests/test_ios_manual_search.py's keystroke pin for the Mac).
///
/// (U8d's fix round) Escape while a box has the cursor lets the cursor go and does nothing else - the words kept - as a
/// page's Find does (FindKeys): MacFrame.escape answers `.field` then, so the window's other Escapes (DeselectKey,
/// DockEscapeKey) stand aside; the next Escape is theirs - a selected row, then the side panel.
private struct RequestSearchFields: View {
    /// The toolbar's two fields.
    enum Field: Hashable {
        case artist, album
    }

    /// The fields in the order the toolbar draws them: Tab's.
    static let order: [Field] = [.artist, .album]

    /// Requests' words (ManualSearch.Words): written here by typing alone.
    @Binding var words: ManualSearch.Words
    /// Requests' cursor in its toolbar.
    @FocusState.Binding var focused: Field?
    let fit: RequestTools.Fit
    let online: Bool
    /// Requests' Search: Sources - (S3) under the toolbar - for the words as they are.
    let search: () -> Void

    /// (R7) Search's "Search Soulseek by hand…" asks for the Artist field (AppNavigation.manualSearch).
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        HStack(spacing: 6) {
            if RequestTools.labelled(fit) {
                Text(ManualSearch.title)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            field(ManualSearch.artistField, text: $words.artist, .artist, width: RequestTools.artistField(fit))
            field(ManualSearch.albumField, text: $words.album, .album, width: RequestTools.albumField(fit))
            Button(ManualSearch.search.titled) { search() }
                .buttonStyle(DWButtonStyle())
                .disabled(!searchable)
                .accessibilityLabel(ManualSearch.title)
        }
        .background {
            Button(action: { focused = nil }) {
                Color.clear
            }
            .escapeCloses(focused != nil)
            .focusable(false)
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    private var searchable: Bool {
        online && words.searchable
    }

    /// A search field in its well (DWField's look), with the toolbar's own cursor: Return in Artist moves to Album, Return
    /// in Album searches, and Tab goes between them.
    private func field(_ prompt: String, text: Binding<String>, _ which: Field, width: Double) -> some View {
        TextField(prompt, text: text, prompt: Text(prompt).foregroundStyle(DWPalette.t3))
            .textFieldStyle(.plain)
            .font(Typeface.Look.text(.field))
            .foregroundStyle(DWPalette.fieldText)
            .autocorrectionDisabled()
            .focused($focused, equals: which)
            .tabs($focused, in: Self.order)
            .focusEffectDisabled()
            .onSubmit { submitted(which) }
            // (R7's review) Search's "Search Soulseek by hand…": the Artist field takes the cursor as it is drawn, or as
            // it is asked while drawn - from the field's own change, no timer - and the ask is taken whatever happens
            .onChange(of: navigation.manualSearchWanted, initial: true) { (_: Bool, wanted: Bool) -> Void in
                guard wanted, which == .artist else { return }
                defer { navigation.manualSearchTaken() }
                focused = .artist
            }
            // .in: padding 0 8px
            .padding(.horizontal, 8)
            .lookHeight(DWLook.here.fieldHeight)
            .background {
                DWWell(focused: focused == which)
                    .contentShape(DWTarget(face: DWCorners.buttonShape))
                    .onTapGesture { focused = which }
            }
            .frame(width: CGFloat(width))
    }

    private func submitted(_ which: Field) {
        if which == .artist {
            focused = .album
        } else {
            search()
        }
    }
}

/// (U6c-1) What Requests hangs on each row of its list (MacColumnList's `menu`), on the row's whole height and every
/// column: its right-click - everything it offers, its buttons' and its •••'s - and (U7a) its cover's VoiceOver action,
/// Show Cover Full Screen, on the row's one element.
private struct RequestRowMenu: ViewModifier {
    let row: RequestRow
    let offered: [RequestAction]
    let act: (RequestAction, RequestRow) -> Void

    func body(content: Content) -> some View {
        content
            // the right-click: everything the row offers, its buttons' and its •••'s
            .macContextMenu {
                ForEach(offered, id: \.self) { (action: RequestAction) in
                    Button(action.words(row).titled) { act(action, row) }
                }
            }
            // (U7a) its cover's VoiceOver action, Show Cover Full Screen
            .coverAction(.archive(row.cover.map { [ArchiveCoverID(.release, $0.lowercased())] } ?? []),
                         album: row.title, artist: row.artist)
    }
}
