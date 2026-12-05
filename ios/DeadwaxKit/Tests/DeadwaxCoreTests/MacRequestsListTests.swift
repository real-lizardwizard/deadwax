import Foundation
import Testing
@testable import DeadwaxCore

/// Requests on the shared list (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)"; u6c-build.md, App Design's
/// answers of 5 Dec): Album, Artist and From sorting within each heading - the headings in the board's order, no row
/// leaving its own, Progress and Speed never sorting, the board's own order the default and kept as nothing - the one
/// Another source in the accent the first one drawn, the least a list that scrolls sideways is laid over, the row's note's
/// room, and View > Columns' Default Order. Over the web's 100 boards (Fixtures/requests/requests-vectors.json) as well
/// as boards made here.
@Suite struct MacRequestsListTests {
    typealias Sorted = MacColumns.Sorted
    static let now: Int64 = 1_795_564_800_000     // 25 Nov 2026, midnight UTC

    static func up(_ key: String) -> Sorted { Sorted(key: key, direction: .ascending) }
    static func down(_ key: String) -> Sorted { Sorted(key: key, direction: .descending) }

    /// Every board the web's vectors hold, as the Mac makes it.
    static func boards() throws -> [RequestsView] {
        try RequestsVectors.load().boards.map { (each: RequestsVectors.Board) -> RequestsView in
            RequestsView.make(each.input.input, now: each.now)
        }
    }

    static func byKey(_ board: RequestsView) -> [String: RequestRow] {
        var rows: [String: RequestRow] = [:]
        for section in RequestSection.allCases {
            for row in board.rows(section) where rows[row.key] == nil { rows[row.key] = row }
        }
        return rows
    }

    /// The lines as runs: each heading's words and the rows under it, in order.
    static func runs(_ lines: [MacTable.Line<String>]) -> [(heading: String, rows: [String])] {
        var runs: [(heading: String, rows: [String])] = []
        for line in lines {
            switch line {
            case .group(let title): runs.append((title, []))
            case .row(let key): runs[runs.count - 1].rows.append(key)
            }
        }
        return runs
    }

    /// A board under every heading, two or more rows under each, made for the order: titles, artists and sources out of
    /// order, cases and accents mixed, one source unknown (a request not yet a job).
    static func mixed() -> RequestsView {
        let jobs = [
            DownloadJob(id: 1, status: "downloading", artist: "portishead", album: "Dummy", username: "zed",
                        progress: 40, filesDone: 3, filesTotal: 11),
            DownloadJob(id: 2, status: "downloading", artist: "Air", album: "Moon Safari", username: "Beta",
                        progress: 10, filesDone: 1, filesTotal: 11),
            DownloadJob(id: 3, status: "downloading", artist: "Björk", album: "\u{00C9}lan", username: "alpha",
                        progress: 10, filesDone: 1, filesTotal: 11),
            DownloadJob(id: 4, status: "queued", artist: "Tricky", album: "Maxinquaye", username: "mid",
                        queuePosition: 4, progress: 0, filesDone: 0, filesTotal: 10),
            DownloadJob(id: 5, status: "failed", artist: "Goldfrapp", album: "Felt Mountain", username: "lovely",
                        failureReason: "rejected", alternativesLeft: 2),
            DownloadJob(id: 6, status: "failed", artist: "Arca", album: "Arca", username: "kiki",
                        failureReason: "rejected", alternativesLeft: 1),
            DownloadJob(id: 7, status: "failed", artist: "Burial", album: "Untrue", username: "aa",
                        failureReason: "rejected", alternativesLeft: 0),
            DownloadJob(id: 8, status: "completed", artist: "Lamb", album: "Fear of Fours", username: "joga",
                        updatedAt: "2026-11-24T10:00:00+00:00", outcome: "filed"),
            DownloadJob(id: 9, status: "completed", artist: "Sneaker Pimps", album: "Becoming X", username: "six",
                        updatedAt: "2026-11-24T09:00:00+00:00", outcome: "filed"),
        ]
        let pending = [PendingDownload(key: "p1", artist: "Morcheeba", album: "Big Calm", username: "")]
        return RequestsView.make(RequestsInput(jobs: jobs, pending: pending), now: now)
    }

    // MARK: within each heading (answer 4)

    @Test func onlyAlbumArtistAndFromSortAndTheDefaultHasNoColumn() {
        #expect(MacListOrders.Requests.kinds == ["album": .text, "artist": .text, "from": .text])
        #expect(MacListOrders.Requests.kinds["progress"] == nil && MacListOrders.Requests.kinds["speed"] == nil)
        #expect(MacListOrders.Requests.kinds["actions"] == nil)
        // each key is the column's own, so what's kept of its width and the order name the same column
        for key in MacListOrders.Requests.kinds.keys {
            #expect(RequestColumns.Column(rawValue: key) != nil, "\(key)")
        }
        #expect(MacListOrders.Requests.storageKey == "deadwax-mac-requests-order")
        // the default is nothing kept, and anything unreadable - Progress, Speed, a column gone, a word mistyped - reads
        // as the default
        #expect(MacListOrders.Requests.order("") == nil)
        for saved in ["progress:ascending", "speed:descending", "actions:ascending", "album", "album:up", "title:ascending"] {
            #expect(MacListOrders.Requests.order(saved) == nil, "\(saved)")
        }
        for key in ["album", "artist", "from"] {
            for direction in MacColumns.Direction.allCases {
                let sorted = Sorted(key: key, direction: direction)
                #expect(MacListOrders.Requests.order(MacListOrders.written(sorted)) == sorted)
            }
        }
        // the click: A to Z first, then its reverse, then A to Z again - U5c's, no third-click rule
        let first = MacListOrders.clicked("from", kind: .text, now: nil)
        #expect(first == Self.up("from"))
        let second = MacListOrders.clicked("from", kind: .text, now: first)
        #expect(second == Self.down("from"))
        #expect(MacListOrders.clicked("from", kind: .text, now: second) == first)
        #expect(MacListOrders.clicked("album", kind: .text, now: second) == Self.up("album"))
    }

    @Test func eachHeadingIsSortedAndTheHeadingsKeepTheBoardsOrder() {
        let board = Self.mixed()
        let rows = Self.byKey(board)
        let lines = RequestFilter.all.lines(board)
        #expect(Self.runs(lines).map(\.heading) == ["Downloading", "Waiting", "Needs attention", "Done"])
        #expect(rows["p1"]?.from == nil && rows["job-4"]?.from == "mid", "a request no source has taken says none")
        // the board's own, for no order: the lines as they are
        #expect(MacListOrders.Requests.lines(lines, rows: rows, by: nil) == lines)

        let albums = MacListOrders.Requests.lines(lines, rows: rows, by: Self.up("album"))
        #expect(albums == [
            .group("Downloading"), .row("job-1"), .row("job-3"), .row("job-2"),        // Dummy, Élan, Moon Safari
            .group("Waiting"), .row("p1"), .row("job-4"),                              // Big Calm, Maxinquaye
            .group("Needs attention"), .row("job-6"), .row("job-5"), .row("job-7"),    // Arca, Felt Mountain, Untrue
            .group("Done"), .row("job-9"), .row("job-8"),                              // Becoming X, Fear of Fours
        ])
        let artistsDown = MacListOrders.Requests.lines(lines, rows: rows, by: Self.down("artist"))
        #expect(artistsDown == [
            .group("Downloading"), .row("job-1"), .row("job-3"), .row("job-2"),        // portishead, Björk, Air
            .group("Waiting"), .row("job-4"), .row("p1"),                              // Tricky, Morcheeba
            .group("Needs attention"), .row("job-5"), .row("job-7"), .row("job-6"),    // Goldfrapp, Burial, Arca
            .group("Done"), .row("job-9"), .row("job-8"),                              // Sneaker Pimps, Lamb
        ])
        // a source not known yet (a request no source has taken) last, whichever way
        let fromUp = MacListOrders.Requests.lines(lines, rows: rows, by: Self.up("from"))
        let fromDown = MacListOrders.Requests.lines(lines, rows: rows, by: Self.down("from"))
        #expect(Self.runs(fromUp)[0].rows == ["job-3", "job-2", "job-1"])           // alpha, Beta, zed
        #expect(Self.runs(fromDown)[0].rows == ["job-1", "job-2", "job-3"])
        #expect(Self.runs(fromUp)[1].rows == ["job-4", "p1"] && Self.runs(fromDown)[1].rows == ["job-4", "p1"])
    }

    @Test func overEveryVectorBoardNoRowLeavesItsHeadingAndEachIsInOrder() throws {
        let boards = try Self.boards()
        #expect(boards.count == 100)
        var sorted = 0
        for (index, board) in boards.enumerated() {
            let rows = Self.byKey(board)
            for filter in RequestFilter.allCases {
                let lines = filter.lines(board)
                let before = Self.runs(lines)
                for key in ["album", "artist", "from"] {
                    for direction in MacColumns.Direction.allCases {
                        let order = Sorted(key: key, direction: direction)
                        let now = MacListOrders.Requests.lines(lines, rows: rows, by: order)
                        let after = Self.runs(now)
                        #expect(now.count == lines.count, "board \(index): \(filter), \(key)")
                        // the headings where they were, each with the very rows it had
                        #expect(after.map(\.heading) == before.map(\.heading), "board \(index): \(filter), \(key)")
                        for (was, run) in zip(before, after) {
                            #expect(Set(run.rows) == Set(was.rows) && run.rows.count == was.rows.count,
                                    "board \(index): \(filter), \(key): \(run.heading)")
                            // in order under the heading: each run the order of its own rows, ties as the board had them
                            let facts = MacListOrders.Requests.facts(was.rows.map { rows[$0]! }, key: key)
                            let places = MacListOrders.order(facts, direction)
                            #expect(run.rows == places.map { was.rows[$0] }, "board \(index): \(filter), \(key)")
                            if run.rows != was.rows { sorted += 1 }
                        }
                    }
                }
            }
        }
        #expect(sorted > 0, "the vectors hold headings an order changes")
    }

    @Test func aPollsProgressMovesNothing() {
        // the same board a poll later: progress, speed and queue places changed, and the order is the same
        let jobs = [
            DownloadJob(id: 1, status: "downloading", artist: "B", album: "Bee", username: "u", progress: 10,
                        filesDone: 1, filesTotal: 10),
            DownloadJob(id: 2, status: "downloading", artist: "A", album: "Ay", username: "v", progress: 80,
                        filesDone: 8, filesTotal: 10),
            DownloadJob(id: 3, status: "queued", artist: "C", album: "Sea", username: "w", queuePosition: 9),
        ]
        let later = [
            DownloadJob(id: 1, status: "downloading", artist: "B", album: "Bee", username: "u", progress: 90,
                        filesDone: 9, filesTotal: 10),
            DownloadJob(id: 2, status: "downloading", artist: "A", album: "Ay", username: "v", progress: 81,
                        filesDone: 8, filesTotal: 10),
            DownloadJob(id: 3, status: "queued", artist: "C", album: "Sea", username: "w", queuePosition: 2),
        ]
        let before = RequestsView.make(RequestsInput(jobs: jobs, speeds: [1: 10, 2: 20_000]), now: Self.now)
        let after = RequestsView.make(RequestsInput(jobs: later, speeds: [1: 90_000, 2: 5]), now: Self.now)
        for key in ["album", "artist", "from"] {
            for direction in MacColumns.Direction.allCases {
                let order = Sorted(key: key, direction: direction)
                #expect(MacListOrders.Requests.lines(RequestFilter.all.lines(before), rows: Self.byKey(before), by: order)
                        == MacListOrders.Requests.lines(RequestFilter.all.lines(after), rows: Self.byKey(after), by: order))
                for row in RequestSection.allCases.flatMap({ before.rows($0) }) {
                    let then = MacListOrders.Requests.facts([row], key: key)
                    let now = MacListOrders.Requests.facts([Self.byKey(after)[row.key]!], key: key)
                    #expect(then == now, "\(row.key): \(key)")
                }
            }
        }
    }

    @Test func withinHeadingsSortsEachRunAloneAndTheRowsBeforeAnyHeading() {
        typealias Line = MacTable.Line<Int>
        let lines: [Line] = [.row(3), .row(1), .group("A"), .row(9), .row(2), .group("B"), .group("C"), .row(5), .row(4)]
        let sorted = MacListOrders.withinHeadings(lines, direction: .ascending) { (ids: [Int]) -> [MacListOrders.Fact] in
            ids.map { MacListOrders.Fact.number(Double($0)) }
        }
        #expect(sorted == [.row(1), .row(3), .group("A"), .row(2), .row(9), .group("B"), .group("C"), .row(4), .row(5)])
        var asked: [[Int]] = []
        _ = MacListOrders.withinHeadings(lines, direction: .descending) { (ids: [Int]) -> [MacListOrders.Fact] in
            asked.append(ids)
            return ids.map { MacListOrders.Fact.number(Double($0)) }
        }
        #expect(asked == [[3, 1], [9, 2], [5, 4]], "each run's facts asked once, in the order the run has")
        #expect(MacListOrders.withinHeadings([Line](), direction: .ascending) { _ in [] } == [])
    }

    // MARK: the one Another source in the accent (answer 6)

    @Test func theAccentsAnotherSourceIsTheFirstDrawn() throws {
        let board = Self.mixed()
        let rows = Self.byKey(board)
        let lines = RequestFilter.all.lines(board)
        // the board's own order: the board's own mark
        let marked = board.rows(.attention).first { $0.nextPeer?.primary == true }?.key
        #expect(marked == "job-5")
        #expect(RequestColumns.primary(lines, rows: rows) == marked)
        // Album A to Z draws Arca first: its Another source is the solid one now - Untrue offers none
        #expect(RequestColumns.primary(MacListOrders.Requests.lines(lines, rows: rows, by: Self.up("album")), rows: rows)
                == "job-6")
        // none under Done alone; none on a board offering none
        #expect(RequestColumns.primary(RequestFilter.done.lines(board), rows: rows) == nil)
        #expect(RequestColumns.primary([], rows: rows) == nil)
        // the phone's board is as it was: one row marked, the first in the board's order
        #expect(board.rows(.attention).filter { $0.nextPeer?.primary == true }.map(\.key) == ["job-5"])
        // only under Needs attention: a row under another heading drawn above it never takes the accent, even offering
        // Another source (the board gives one only to a row needing attention - this holds the rule, not the board)
        var stray = rows
        stray["job-1"]?.nextPeer = RequestRow.NextPeer(left: 1, primary: false, label: RequestWords.anotherSource(1))
        #expect(stray["job-1"]?.section == .downloading)
        #expect(RequestColumns.primary(lines, rows: stray) == marked)
        #expect(RequestColumns.primary(RequestFilter.active.lines(board), rows: stray) == marked)

        // over every vector board and filter: the default order's is the board's own mark (where the filter shows it),
        // and any order's is the first row drawn offering Another source - exactly one, the topmost
        for (index, board) in try Self.boards().enumerated() {
            let rows = Self.byKey(board)
            let mark = board.rows(.attention).first { $0.nextPeer?.primary == true }?.key
            #expect(board.rows(.attention).filter { $0.nextPeer?.primary == true }.count <= 1, "board \(index)")
            for filter in RequestFilter.allCases {
                let lines = filter.lines(board)
                #expect(RequestColumns.primary(lines, rows: rows) == (filter.sections.contains(.attention) ? mark : nil),
                        "board \(index): \(filter)")
                for key in ["album", "artist", "from"] {
                    for direction in MacColumns.Direction.allCases {
                        let drawn = MacListOrders.Requests.lines(lines, rows: rows,
                                                                 by: Sorted(key: key, direction: direction))
                        let first = MacTable.rows(drawn).first { (key: String) -> Bool in
                            rows[key]!.section == .attention && rows[key]!.nextPeer != nil
                        }
                        #expect(RequestColumns.primary(drawn, rows: rows) == first, "board \(index): \(filter), \(key)")
                    }
                }
            }
        }
    }

    // MARK: the list that scrolls sideways (answer 8), and the row's note (answer 7)

    static func columns() -> [MacColumns.Column] {
        RequestColumns.Column.allCases.enumerated().map { (index: Int, column: RequestColumns.Column) -> MacColumns.Column in
            MacColumns.Column(key: column.rawValue, title: RequestColumns.title(column),
                              width: RequestColumns.widths[index], control: column == .actions)
        }
    }

    @Test func theLeastItIsLaidOverIsRequestsOwnAndAHiddenColumnGivesItsRoomUp() {
        let columns = Self.columns()
        // with nothing kept and nothing hidden, at every row size: RequestColumns.width's least - its fixed columns and
        // the album's least as the rows' cover grows it - so the table scrolls from the very width it did
        for size in MacRowSize.allCases {
            let least = MacColumns.leastTotal(columns, kept: MacColumns.Kept(), grow: size.requestCoverGrowth)
            #expect(least == RequestColumns.width(0, size: size), "\(size)")
            for total in [0.0, 800, 1001, 1002, 1060, 1500] {
                let laid = max(total, least)
                #expect(laid == RequestColumns.width(total, size: size), "\(size): \(total)")
                #expect(MacColumns.widths(columns, kept: MacColumns.Kept(), total: laid, grow: size.requestCoverGrowth)
                        == RequestColumns.widths(total, size: size), "\(size): \(total)")
            }
        }
        // From and Speed hidden: their room given up - beside a side panel, the rest fit
        let hidden = MacColumns.Kept(hidden: ["from", "speed"])
        let shown = MacColumns.shown(columns, hidden: hidden.hidden).map { columns[$0] }
        #expect(shown.map(\.key) == ["album", "artist", "progress", "actions"])
        #expect(MacColumns.leastTotal(shown, kept: hidden, grow: 0) == 1002 - 124 - 92)
        // a width kept: as kept, never squeezed - the page scrolls over it instead
        let wider = MacColumns.Kept(points: ["artist": 300])
        #expect(MacColumns.leastTotal(columns, kept: wider, grow: 0) == 1002 + 140)
        let laid = MacColumns.widths(columns, kept: wider, total: 1142, grow: 0)
        #expect(laid == [160, 300, 124, 226, 92, 240])
        // the album's least is the name's: 160 and the cover's growth
        #expect(MacColumns.leastTotal([columns[0]], kept: MacColumns.Kept(), grow: 6) == 166)
        // (its fix round) the album held at a width kept for it, never under its least
        #expect(MacColumns.leastTotal(columns, kept: MacColumns.Kept(points: ["album": 200]), grow: 0) == 1042)
        #expect(MacColumns.leastTotal(columns, kept: MacColumns.Kept(points: ["album": 100]), grow: 0) == 1002)
    }

    /// MacColumnList's fit on a list that scrolls sideways (`scrollsAtLeast`): laid over the page, or over its columns'
    /// least where that's wider - then the widths over that.
    static func fitted(_ columns: [MacColumns.Column], kept: MacColumns.Kept, page: Double,
                       grow: Double = 0) -> (laid: Double, widths: [Double]) {
        let laid = max(page, MacColumns.leastTotal(columns, kept: kept, grow: grow))
        return (laid, MacColumns.widths(columns, kept: kept, total: laid, grow: grow))
    }

    @Test func theRuleBesideAlbumDrawsAgainWhereItWasLetGo() throws {
        // (U6c-1's fix round, App Design's 2 of 5 Dec - the reviewer's case) Small, beside the panel at 1280: the page
        // 659 wide, the table laid over its least, 1002
        let columns = Self.columns()
        let leasts = MacColumns.leasts(columns, grow: 0)
        let mosts = MacColumns.mosts(columns)
        let before = Self.fitted(columns, kept: MacColumns.Kept(), page: 659)
        #expect(before.laid == 1002)
        #expect(before.widths == [160, 160, 124, 226, 92, 240])
        // Album | Artist dragged 40 to the right: drawn as it's let go...
        let letGo = MacColumns.dragged(before.widths, rule: 0, by: 40, leasts: leasts, mosts: mosts)
        #expect(letGo == [200, 120, 124, 226, 92, 240])
        // ...and the next fit draws it there: the album held at 200, the table wider and scrolling
        let kept = MacColumns.keeping(letGo, rule: 0, of: columns, into: MacColumns.Kept(), holdsName: true)
        #expect(kept.points == ["album": 200, "artist": 120])
        let after = Self.fitted(columns, kept: kept, page: 659)
        #expect(after.laid == 1002)
        #expect(after.widths == letGo)
        // as it was before the fix: the album counted at its least, the table laid at 962 and the album back at 160
        let was = MacColumns.keeping(letGo, rule: 0, of: columns, into: MacColumns.Kept())
        #expect(Self.fitted(columns, kept: was, page: 659).laid == 962)
        #expect(Self.fitted(columns, kept: was, page: 659).widths == [160, 120, 124, 226, 92, 240])

        // dragged back down to its least, and on past it: the album at 160 and no narrower, drawn again there
        for by in [-40.0, -100] {
            let back = MacColumns.dragged(after.widths, rule: 0, by: by, leasts: leasts, mosts: mosts)
            #expect(back == [160, 160, 124, 226, 92, 240], "\(by)")
            let held = MacColumns.keeping(back, rule: 0, of: columns, into: kept, holdsName: true)
            #expect(held.points == ["album": 160, "artist": 160], "\(by)")
            let fit = Self.fitted(columns, kept: held, page: 659)
            #expect(fit.laid == 1002 && fit.widths == back, "\(by)")
        }

        // VoiceOver's adjust, four steps wider on Album's header: the same rule, kept and drawn the same way
        let drags = MacColumns.drags(columns)
        let rule = try #require(MacColumns.rule(adjusting: 0, drags: drags))
        #expect(rule == 0)
        let adjusted = try #require(MacColumns.adjusted(before.widths, column: 0, by: 4 * MacLook.columnStep,
                                                        drags: drags, leasts: leasts, mosts: mosts))
        #expect(adjusted == letGo)
        let voiced = MacColumns.keeping(adjusted, rule: rule, of: columns, into: MacColumns.Kept(), holdsName: true)
        #expect(voiced == kept)
        #expect(Self.fitted(columns, kept: voiced, page: 659).widths == letGo)

        // a page wider than the least: the album let go at what it was drawn, then held there as the panel narrows the
        // page - scrolling - and filling a wider page again, as a flexible column does
        let wide = Self.fitted(columns, kept: MacColumns.Kept(), page: 1100)
        #expect(wide.laid == 1100 && wide.widths[0] == 258)
        let wider = MacColumns.dragged(wide.widths, rule: 0, by: 40, leasts: leasts, mosts: mosts)
        let keptWide = MacColumns.keeping(wider, rule: 0, of: columns, into: MacColumns.Kept(), holdsName: true)
        #expect(Self.fitted(columns, kept: keptWide, page: 1100).widths == wider)
        #expect(Self.fitted(columns, kept: keptWide, page: 659).laid == 1100)
        #expect(Self.fitted(columns, kept: keptWide, page: 659).widths == wider)
        #expect(Self.fitted(columns, kept: keptWide, page: 1500).widths[0] == 698)

        // at every row size: the album's least grown with the cover, dragged 40 and drawn again there
        for size in MacRowSize.allCases {
            let grow = size.requestCoverGrowth
            let sized = MacColumns.leasts(columns, grow: grow)
            let start = Self.fitted(columns, kept: MacColumns.Kept(), page: 659, grow: grow)
            #expect(start.widths[0] == 160 + grow, "\(size)")
            let moved = MacColumns.dragged(start.widths, rule: 0, by: 40, leasts: sized, mosts: mosts)
            let held = MacColumns.keeping(moved, rule: 0, of: columns, into: MacColumns.Kept(), holdsName: true)
            #expect(Self.fitted(columns, kept: held, page: 659, grow: grow).widths == moved, "\(size)")
        }

        // a drag elsewhere keeps no album width: the album as it was
        let other = MacColumns.dragged(before.widths, rule: 1, by: 20, leasts: leasts, mosts: mosts)
        let elsewhere = MacColumns.keeping(other, rule: 1, of: columns, into: MacColumns.Kept(), holdsName: true)
        #expect(elsewhere.points == ["artist": 180, "from": 104])
        #expect(Self.fitted(columns, kept: elsewhere, page: 659).widths == other)
    }

    @Test func theNotesRoomIsAsBeforeWithEveryColumnShown() {
        // the list lays the note as wide as the columns before the buttons; its words `noteLeading` in and
        // `noteTrailing` short of their end - RequestColumns.noteWidth with every column shown
        for size in MacRowSize.allCases {
            for total in [800.0, 1060, 1500] {
                let widths = RequestColumns.widths(total, size: size)
                let span = widths.prefix(RequestColumns.Column.allCases.count - 1).reduce(0, +)
                #expect(span - RequestColumns.noteLeading(size) - RequestColumns.noteTrailing
                        == RequestColumns.noteWidth(widths, size: size), "\(size): \(total)")
            }
        }
        #expect(RequestColumns.noteTrailing == 10)
    }

    // MARK: Default Order in View > Columns (answer 5)

    @Test func defaultOrderIsOnlyAListsWhoseDefaultHasNoColumnAndDimmedWhileItIsTheOrder() {
        let choices = [MacMenu.Columns.Choice(key: "artist", words: "Artist", shown: true)]
        // every list but Requests: no item
        let other = MacMenu.State(columns: MacMenu.Columns(choices: choices, kept: true))
        #expect(MacMenu.defaultOrder(other) == nil)
        #expect(MacMenu.Columns(choices: choices, kept: false).defaultOrder == nil)
        // Requests in another order: the item, under Reset Columns, no key of its own
        let sorted = MacMenu.State(columns: MacMenu.Columns(choices: choices, kept: false, defaultOrder: true))
        let item = MacMenu.defaultOrder(sorted)
        #expect(item?.command == .defaultOrder && item?.words == "Default Order" && item?.enabled == true)
        #expect(item?.shortcut == nil && item?.ticked == false && MacMenu.key(.defaultOrder) == nil)
        #expect(MacMenu.Words.defaultOrder == "Default Order" && MacMenu.Words.defaultOrder.titled == "Default Order")
        // in its default order: drawn, dimmed
        let standing = MacMenu.State(columns: MacMenu.Columns(choices: choices, kept: false, defaultOrder: false))
        #expect(MacMenu.defaultOrder(standing)?.enabled == false)
        // as View > Columns is: dimmed with Now Playing over the tabs, or no tabs
        let covered = MacMenu.State(nowPlaying: true,
                                    columns: MacMenu.Columns(choices: choices, kept: false, defaultOrder: true))
        #expect(MacMenu.defaultOrder(covered)?.enabled == false)
        // Reset Columns as before beside it
        #expect(MacMenu.columns(sorted).reset.enabled == false && MacMenu.columns(other).reset.enabled)
        #expect(MacMenu.doing(.defaultOrder, sorted) == .defaultOrder)
    }
}
