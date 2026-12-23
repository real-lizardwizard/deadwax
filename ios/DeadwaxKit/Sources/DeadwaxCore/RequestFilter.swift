import Foundation

// Requests' filter, its counts and its speed (the Mac and iPhone redesign, slice R8 - notes/ios.md "The redesign, slice
// R8: Requests"; the drawings Requests.dc.html and iRequests.dc.html). The Mac's Requests is a table under a toolbar's
// All | Active | Done, grouped Downloading, Waiting, Needs attention and Done, its status bar saying how many there are
// of each and how fast they come all together; the phone's is the same four headings over cards. What both draw from
// the board (RequestsView) is said here, tested on Linux:
//
// - which headings a filter shows - each only with a row under it, on both devices: never a heading over nothing;
// - how many rows each heading and each filter holds;
// - the speed summed: every downloading row's rate as measured here, never a finished download's (nor a waiting one's,
//   nor one being cancelled or filed, whose data line says no rate either);
// - the status bar's words, and the Mac's table as Requests.dc.html draws it.
//
// None of it is new data: the board's rows, and the rate RequestsModel already measures for each (RequestRow.speed).
//
// (R8's review) And what a row offers to be done (RequestAction - the Mac's buttons, its ••• and right-click, and
// VoiceOver's actions on both devices), what VoiceOver hears of a row as one element (RequestSpoken), the row a Cancel
// that asked first acts on (RequestFilter.cancellable - the row as it is now, never as it was when Cancel was clicked),
// and the Mac's toolbar folding to its page (RequestTools).

/// The Mac toolbar's All | Active | Done: which headings the table shows.
public enum RequestFilter: String, CaseIterable, Sendable, Hashable {
    /// Every heading.
    case all
    /// What isn't done yet - downloading, waiting, and needing attention: everything still to finish one way or another.
    case active
    /// Done alone.
    case done

    /// The segment's words.
    public var label: String {
        switch self {
        case .all: return "All"
        case .active: return "Active"
        case .done: return RequestWords.title(.done)
        }
    }

    /// What VoiceOver calls the control.
    public static let spoken = "Show"

    /// The headings this filter takes, in the board's order.
    public var sections: [RequestSection] {
        switch self {
        case .all: return RequestSection.allCases
        case .active: return [.downloading, .waiting, .attention]
        case .done: return [.done]
        }
    }

    /// The headings drawn: this filter's, each only with a row under it.
    public func shown(_ board: RequestsView) -> [RequestSection] {
        sections.filter { (section: RequestSection) -> Bool in !board.rows(section).isEmpty }
    }

    /// What the Mac's table draws, line by line: each heading shown, then its rows by key (MacTable's lines - the
    /// stripes start again under each heading).
    public func lines(_ board: RequestsView) -> [MacTable.Line<String>] {
        shown(board).flatMap { (section: RequestSection) -> [MacTable.Line<String>] in
            [MacTable.Line<String>.group(RequestWords.title(section))]
                + board.rows(section).map { (row: RequestRow) -> MacTable.Line<String> in .row(row.key) }
        }
    }

    /// How many rows it shows.
    public func count(_ board: RequestsView) -> Int {
        sections.reduce(0) { (sum: Int, section: RequestSection) -> Int in sum + board.rows(section).count }
    }

    /// What the table says where this filter shows nothing, on a board that has something.
    public var nothing: String {
        switch self {
        case .all: return RequestWords.nothingYet
        case .active: return "Nothing on its way"
        case .done: return "Nothing done yet"
        }
    }

    // MARK: the speed

    /// A row's rate where it counts: a downloading row's, while it can be cancelled - not one being cancelled or filed
    /// (its data line says no rate then), nor a waiting, refused or finished one's, whatever was measured for it. Bytes
    /// a second; nil for none.
    public static func rate(_ row: RequestRow) -> Double? {
        guard row.section == .downloading, row.cancel == .ready, let speed = row.speed, speed.isFinite,
              speed > 0 else { return nil }
        return speed
    }

    /// The speed summed over the whole board: every row's rate that counts (`rate`) - bytes a second, 0 with none.
    public static func speed(_ board: RequestsView) -> Double {
        RequestSection.allCases
            .flatMap { (section: RequestSection) -> [RequestRow] in board.rows(section) }
            .compactMap { (row: RequestRow) -> Double? in rate(row) }
            .reduce(0, +)
    }

    /// A row's Speed column: its rate as the data line writes it ("244 KB/s"), or a dash for none.
    public static func speedText(_ row: RequestRow) -> String {
        rate(row).map { (speed: Double) -> String in RequestWords.speed(speed) } ?? RequestColumns.none
    }

    // MARK: a cancel that asked first

    /// (R8's review) The row a Cancel asked about, as the board has it now - while it can still be cancelled: a job
    /// downloading or waiting, its cancel ready. Nil once it has moved on (being filed, filed, refused, already being
    /// cancelled, gone), so a question answered late cancels nothing it didn't ask about: deadwax's cancel route takes
    /// a job whatever it is doing, and a filing cancelled, or an album filed marked cancelled, can't be put back.
    public static func cancellable(_ key: String, in board: RequestsView) -> RequestRow? {
        for section in [RequestSection.downloading, .waiting] {
            if let row = board.rows(section).first(where: { (row: RequestRow) -> Bool in row.key == key }) {
                return row.jobId != nil && row.cancel == .ready ? row : nil
            }
        }
        return nil
    }

    // MARK: the status bar

    /// The Mac's status bar: how many under each heading that has any - "1 downloading", "2 waiting", "1 needs
    /// attention", "3 done" - then the speed summed while anything comes ("244 KB/s"). Nothing for an empty board.
    public static func status(_ board: RequestsView) -> [String] {
        let counts = RequestCounts(board)
        var facts: [String] = []
        if counts.downloading > 0 { facts.append("\(counts.downloading) downloading") }
        if counts.waiting > 0 { facts.append("\(counts.waiting) waiting") }
        if counts.attention > 0 { facts.append("\(counts.attention) \(counts.attention == 1 ? "needs" : "need") attention") }
        if counts.done > 0 { facts.append("\(counts.done) done") }
        let speed = speed(board)
        if speed > 0 { facts.append(RequestWords.speed(speed)) }
        return facts
    }
}

/// How many rows are under each heading.
public struct RequestCounts: Equatable, Sendable {
    public var downloading: Int
    public var waiting: Int
    public var attention: Int
    public var done: Int

    public init(downloading: Int, waiting: Int, attention: Int, done: Int) {
        self.downloading = downloading
        self.waiting = waiting
        self.attention = attention
        self.done = done
    }

    /// The board's.
    public init(_ board: RequestsView) {
        self.init(downloading: board.rows(.downloading).count, waiting: board.rows(.waiting).count,
                  attention: board.rows(.attention).count, done: board.rows(.done).count)
    }

    /// Under one heading.
    public func of(_ section: RequestSection) -> Int {
        switch section {
        case .downloading: return downloading
        case .waiting: return waiting
        case .attention: return attention
        case .done: return done
        }
    }

    /// What a filter shows.
    public func of(filter: RequestFilter) -> Int {
        filter.sections.reduce(0) { (sum: Int, section: RequestSection) -> Int in sum + of(section) }
    }
}

/// The Mac's table as Requests.dc.html draws it: its columns, their words and widths, its rows' height and covers.
/// tests/test_ios_requests_look.py holds each drawn number to the drawing.
public enum RequestColumns {
    public enum Column: String, CaseIterable, Sendable {
        case album, artist, from, progress, speed, actions
    }

    /// A column's heading - none over the buttons.
    public static func title(_ column: Column) -> String {
        switch column {
        case .album: return "Album"
        case .artist: return "Artist"
        case .from: return "From"
        case .progress: return "Progress"
        case .speed: return "Speed"
        case .actions: return ""
        }
    }

    /// Each column's width, in Column's order: the album takes what the rest leave. The buttons' 240 holds a row's main
    /// action and its ••• (RequestAction.buttons): the app's own words, "Another source · 12 left", are longer than the
    /// drawing's "Next peer · 2 left", so the second way on goes in the ••• rather than the column growing past the page.
    public static let widths: [MacTable.Width] = [
        .flexible,      // drawn: Requests .cols > div.grow
        .fixed(160),    // drawn: Requests .cols > div width 2
        .fixed(124),    // drawn: Requests .cols > div width 3
        .fixed(226),    // drawn: Requests .cols > div width 4
        .fixed(92),     // drawn: Requests .cols > div width 5
        .fixed(240),    // drawn: Requests .cols > div width 6
    ]

    /// The album's least width: narrower than the columns need, the table scrolls sideways rather than squeeze them -
    /// in a window as it first opens (1280, the page 1060 beside the sidebar) it never does: 842 and 160 are 1002.
    public static let albumLeast: Double = 160

    /// (The Mac's Row Size) The album's least at a row size: its cover's growth on top of the 160, so the title keeps
    /// the room it has at Small - 166 at Medium, 178 at Large, whose 1020 still fits a window as it first opens (1060).
    public static func albumLeast(_ size: MacRowSize) -> Double {
        albumLeast + size.requestCoverGrowth
    }

    /// The table's width in a page `total` wide: the page's, or the least the columns take where the page is narrower -
    /// (the Mac's Row Size) its album's least at the rows' size.
    public static func width(_ total: Double, size: MacRowSize = .standard) -> Double {
        let fixed = widths.reduce(0.0) { (sum: Double, width: MacTable.Width) -> Double in
            if case .fixed(let points) = width { return sum + points }
            return sum
        }
        return max(total, fixed + albumLeast(size))
    }

    /// The columns' widths in a page `total` wide, at the rows' size.
    public static func widths(_ total: Double, size: MacRowSize = .standard) -> [Double] {
        MacTable.widths(widths, total: width(total, size: size))
    }

    /// A row (the drawing's 34, over dw.css's .row 30: a cover and a meter in it) and its cover - (the Mac's Row Size)
    /// Small's: the page draws MacRowSize's `requestRowHeight` and `requestCover`, these at Small.
    public static let rowHeight: Double = 34        // drawn: Requests .row height
    public static let cover: Double = 22            // drawn: Requests .cover width

    /// (R8's review) A download's meter, never narrower: its words beside it are cut short first (their whole in the
    /// help and in what VoiceOver hears) - dw.css's .meter has min-width 0, which in a cell would let a long line
    /// squeeze it away.
    public static let meterLeast: Double = 48

    /// A cell with nothing to say: a waiting row's speed, a done one's.
    public static let none = "\u{2014}"

    // MARK: (U2c) the time left, and the row's note - notes/ios.md "Requests say what happened (U2c)"

    /// (U2c) A downloading row's Progress words beside its meter: "3 of 11 · 6 min left" while there is a time left,
    /// else as before ("3 of 11 files") - cut first either way, their whole the cell's help (`progressHelp`).
    public static func progressText(_ row: RequestRow) -> String {
        row.progressLeft ?? row.progressWords ?? ""
    }

    /// (U2c) The Progress cell's help on a download, whole: "3 of 11 files · 6 min left".
    public static func progressHelp(_ row: RequestRow) -> String {
        [row.progressWords, row.timeLeft].compactMap { $0 }.joined(separator: " \u{00B7} ")
    }

    /// (U2c) Where the row's note starts: at the album's words - its cell's 10 in, the cover, and the 8 after it (the
    /// drawing's 40 at Small).
    public static func noteLeading(_ size: MacRowSize) -> Double {
        10 + size.requestCover + 8
    }

    /// (U2c) How wide the note is in a table whose columns are `widths` (`widths(_:size:)`): from the album's words to
    /// the end of the Speed column, a cell's 10 short of it - every column but the buttons'.
    public static func noteWidth(_ widths: [Double], size: MacRowSize) -> Double {
        let before = widths.prefix(Column.allCases.count - 1).reduce(0, +)
        return max(0, before - noteLeading(size) - noteTrailing)
    }

    /// (U6c-1) The note's room after its words: a cell's 10, short of the buttons - on the shared list (MacColumnList's
    /// `below`, laid as wide as the columns shown before the buttons: a column hidden gives its room up), `noteLeading`
    /// before the words and this after them make `noteWidth` with every column shown.
    public static let noteTrailing: Double = 10

    /// (U2c) Under the note, before the row's rule.
    public static let noteBelow: Double = 9         // drawn: Requests .note padding-bottom

    /// (U2c) The selected download's line (RequestSelected): its room above and below its words, and either side.
    public static let selectedAbove: Double = 9     // drawn: Requests selected line padding 9px
    public static let selectedSide: Double = 10     // drawn: Requests selected line padding 10px

    // MARK: the row's buttons

    /// (U6c-1 - App Design's answer 6 of 5 Dec) The one Another source in the accent on the Mac: the first row under
    /// Needs attention offering it as the table DRAWS its lines - in the order chosen from the header, within its heading
    /// - so the solid button is always the topmost one. In the board's own order the very row the board marks
    /// (`RequestRow.NextPeer.primary`, the phone's, untouched). nil where none is drawn (a filter without Needs attention,
    /// no row offering it). (F4c) Or the first replace's main answer (Replace anyway, Try again, Finish replacing),
    /// whichever is drawn first - each only where the person may press it (`gets`, Get albums; `looksAfter`, Look after
    /// the library): a button not drawn never takes the accent from one that is.
    public static func primary(_ lines: [MacTable.Line<String>], rows: [String: RequestRow], gets: Bool = true,
                               looksAfter: Bool = false) -> String? {
        for line in lines {
            guard case .row(let key) = line, let row = rows[key], row.section == .attention else { continue }
            let ways = row.ways(gets: gets, looksAfter: looksAfter)
            let main = ways.answers.contains { (button: ReplaceCopy.Button) -> Bool in button.kind == .main }
            if ways.nextPeer || main { return key }
        }
        return nil
    }

    /// A download's Cancel - Leave where it only withdraws your request (VoiceOver: RequestWords.cancelLabel).
    public static func cancel(_ row: RequestRow) -> String { row.cancelWords.leaves ? "Leave" : "Cancel" }
    /// A done row's: its album played from the first song, and its album opened.
    public static let play = "Play"
    public static let open = "Open"
}

/// (U2c) The Mac's row note: a line under a row's cells, part of the row (one selection, one stripe, one element for
/// VoiceOver), from the album's words to the end of the Speed column, wrapped whole. It holds the notice - in the second
/// colour, or in red where it is, or begins with, the row's error (its Progress cell then empty, so it is drawn once) -
/// and on a Needs attention row with Another source, the next source: "lead - summary". Nil, and the row as tall as
/// before, with neither. (F4c) And what a download that replaces a copy says, whole: what it is for, the sentence of a
/// copy that waits for an answer with its counts, that the next source is being asked, what the person may not press -
/// and Replace anyway's question, asked here before anything is sent, its two answers in the row's buttons.
public struct RequestNote: Sendable, Equatable {
    /// The notice, as sent - nil for none.
    public var notice: String?
    /// The notice is, or begins with, the row's error: drawn in red, and the Progress cell says nothing.
    public var red: Bool
    /// The next source's lead (the first text colour) and its summary (the second), as sent.
    public var lead: String?
    public var summary: String?
    /// (F4c) What the download is for: "To replace the copy in your library" - before what became of it.
    public var purpose: String?
    /// (F4c) The sentence of a copy held, paused or stopped, in the warning amber; its counts; and, for whoever runs
    /// deadwax, the plan's own words.
    public var waiting: String?
    public var counts: String?
    public var detail: String?
    /// (F4c) "Asking the next source\u{2026}".
    public var asking: String?
    /// (F4c) What stands in the place of buttons this person may not press, on a replace's row.
    public var off: [String] = []
    /// (F4c) Replace anyway's question, while the row asks it.
    public var question: String?

    public init(notice: String?, red: Bool = false, lead: String? = nil, summary: String? = nil) {
        self.notice = notice
        self.red = red
        self.lead = lead
        self.summary = summary
    }

    /// Nothing to say.
    var isEmpty: Bool {
        let lines = [notice, lead, summary, purpose, waiting, counts, detail, asking, question]
        return off.isEmpty && lines.allSatisfy { (line: String?) -> Bool in line == nil }
    }

    /// The note `row` takes - `gets`: Get albums (Access `.request`), as Another source is offered; (F4c) `looksAfter`:
    /// Look after the library, `runs`: whoever runs deadwax, `asking`: the row is asking before Replace anyway.
    public static func of(_ row: RequestRow, gets: Bool, looksAfter: Bool = false, runs: Bool = false,
                          asking: Bool = false) -> RequestNote? {
        let next = RequestWords.nextLine(row, gets: gets)
        var note = RequestNote(notice: row.notice, red: row.notice != nil && row.noticeIsReason,
                               lead: next?.lead, summary: next?.summary)
        if let replace = row.replace, row.section != .done {
            let ways = row.ways(gets: gets, looksAfter: looksAfter)
            note.purpose = replace.purpose
            note.waiting = replace.waiting
            note.counts = replace.counts
            note.detail = runs ? replace.waitingDetail : nil
            note.asking = replace.asking
            if ways.getOff { note.off.append(RequestWords.getOff) }
            if ways.replaceOff { note.off.append(ReplaceCopy.replaceOff) }
            if asking { note.question = ReplaceCopy.replaceAnywayQuestion }
        }
        return note.isEmpty ? nil : note
    }

    /// The next source's line in words: "Next: sofaking · FLAC 16/44.1 · 95% - Same quality, songs and edition.".
    public var next: String? {
        let parts = [lead, summary].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " - ")
    }
}

/// (U2c) The Mac's selected download's line, above the status bar, while a row under Downloading, Waiting or Needs
/// attention is selected: "Dummy · Portishead · from glassbeads · FLAC 16/44.1 · 318 MB · 2nd try · Earlier: …" - the
/// quality and size (`facts`) in the readout face, the rest in the words'. Nothing with no selection, or a done row's.
public struct RequestSelected: Sendable, Equatable {
    /// "Dummy · Portishead · from glassbeads".
    public var lead: String
    /// "FLAC 16/44.1 · 318 MB" - nil with neither.
    public var facts: String?
    /// "2nd try · Earlier: glassbeads" - nil with neither.
    public var rest: String?

    public init(lead: String, facts: String?, rest: String?) {
        self.lead = lead
        self.facts = facts
        self.rest = rest
    }

    /// The line for the row selected - nil with none, and for a done one.
    public static func of(_ row: RequestRow?) -> RequestSelected? {
        guard let row, row.section != .done else { return nil }
        let lead = [row.title, row.artist, row.from.map { (peer: String) -> String in "from \(peer)" }]
            .compactMap { $0 }
            .filter { (words: String) -> Bool in !words.isEmpty }
            .joined(separator: " \u{00B7} ")
        let rest = [row.tries, row.earlier].compactMap { $0 }
        return RequestSelected(lead: lead, facts: row.facts,
                               rest: rest.isEmpty ? nil : rest.joined(separator: " \u{00B7} "))
    }

    /// The whole line, in words.
    public var words: String {
        [lead, facts, rest].compactMap { $0 }.filter { (words: String) -> Bool in !words.isEmpty }
            .joined(separator: " \u{00B7} ")
    }
}

/// (R8's review) What can be done to a row, each in the app's own words: the Mac's buttons, its ••• and right-click, and
/// VoiceOver's actions on a row (the Mac's) or a card (the phone's), each one element.
public enum RequestAction: String, CaseIterable, Sendable, Hashable {
    case cancel, nextPeer, askAgain, play, open
    /// (F4c) An answer to a download that replaces a copy, each the server's own (ReplaceAnswer).
    case replace, another, keep, finish

    /// (F4c) The answer it sends, for one that is an answer.
    public var answer: ReplaceAnswer? { ReplaceAnswer(rawValue: rawValue) }
    /// (F4c) An answer's action.
    public static func of(_ answer: ReplaceAnswer) -> RequestAction {
        switch answer {
        case .replace: return .replace
        case .another: return .another
        case .keep: return .keep
        case .finish: return .finish
        }
    }

    /// Its words on `row`: Cancel or Leave; "Another source · 2 left" or "Trying another source…"; Same source again;
    /// Play; Open; (F4c) an answer's - "Replace anyway", and "Replacing\u{2026}" while it is on its way.
    public func words(_ row: RequestRow) -> String {
        switch self {
        case .cancel: return RequestColumns.cancel(row)
        case .nextPeer: return row.nextPeer?.label ?? RequestWords.anotherSource(0)
        case .askAgain: return row.askAgain?.label ?? RequestWords.sameSource
        case .play: return RequestColumns.play
        case .open: return RequestColumns.open
        case .replace, .another, .keep, .finish:
            let sent = answer
            let drawn = row.replace?.buttons.first { (button: ReplaceCopy.Button) -> Bool in button.answer == sent }
            guard let drawn else { return "" }
            return row.replace?.answering == drawn.answer ? drawn.busy : drawn.label
        }
    }

    /// Whether it is the row's way on, which the table may draw in the accent (RequestColumns.primary): Another source - or
    /// (F4c) a replace's main answer.
    public func leads(_ row: RequestRow) -> Bool {
        guard let sent = answer else { return self == .nextPeer && row.nextPeer != nil }
        return (row.replace?.buttons ?? []).contains { (button: ReplaceCopy.Button) -> Bool in
            button.answer == sent && button.kind == .main
        }
    }

    /// What can be done to `row` now, in its buttons' order - VoiceOver's actions and the right-click's items: a cancel
    /// only while it can be (a job, not being cancelled or filed) and deadwax is in reach; the two ways on only with
    /// Get albums (`gets`) and while neither runs; Play where it plays; Open where it opens. (F4c) On a download that
    /// replaces a copy, the answers the server lists in its order, then Same source again - each as the person may
    /// (`looksAfter`: Look after the library), and none while one is on its way (RequestRow.ways).
    public static func offered(_ row: RequestRow, gets: Bool, online: Bool, looksAfter: Bool = false) -> [RequestAction] {
        switch row.section {
        case .downloading, .waiting:
            return row.jobId != nil && row.cancel == .ready && online ? [.cancel] : []
        case .attention:
            guard !row.busy else { return [] }
            return all(row, gets: gets, looksAfter: looksAfter)
        case .done:
            guard row.opens != nil else { return [] }
            return row.plays ? [.play, .open] : [.open]
        }
    }

    /// (F4c) Every way on a row that needs attention has, whether or not one runs: a replace's answers in the server's
    /// order, Another source, Same source again.
    private static func all(_ row: RequestRow, gets: Bool, looksAfter: Bool) -> [RequestAction] {
        let ways = row.ways(gets: gets, looksAfter: looksAfter)
        var actions = ways.answers.map { (button: ReplaceCopy.Button) -> RequestAction in of(button.answer) }
        if ways.nextPeer { actions.append(.nextPeer) }
        if ways.askAgain { actions.append(.askAgain) }
        return actions
    }

    /// The Mac's buttons column (240): a row's main action - drawn, faded, while it can't be used (being cancelled, a
    /// way on running) - and a done row's Open beside its Play, as drawn (both fit). A refused row's second way on is
    /// its ••• (`more`). (F4c) A replace's is its main answer, the rest in its •••: with an answer on its way, the one
    /// pressed, saying what it does.
    public static func buttons(_ row: RequestRow, gets: Bool, looksAfter: Bool = false) -> [RequestAction] {
        switch row.section {
        case .downloading, .waiting:
            return row.cancel != nil ? [.cancel] : []
        case .attention:
            let ways = row.ways(gets: gets, looksAfter: looksAfter)
            let pressed = ways.answers.first { (button: ReplaceCopy.Button) -> Bool in button.answer == row.replace?.answering }
            let main = ways.answers.first { (button: ReplaceCopy.Button) -> Bool in button.kind == .main }
            if let answer = pressed ?? main ?? ways.answers.first { return [of(answer.answer)] }
            if ways.nextPeer { return [.nextPeer] }
            return ways.askAgain ? [.askAgain] : []
        case .done:
            guard row.opens != nil else { return [] }
            return row.plays ? [.play, .open] : [.open]
        }
    }

    /// What the row's ••• holds: what it offers that its buttons don't show - a refused row's Same source again beside
    /// Another source. Nothing, and no •••, for every other row.
    /// (F4c) And a replace's other answers, in the server's order.
    public static func more(_ row: RequestRow, gets: Bool, looksAfter: Bool = false) -> [RequestAction] {
        let shown = buttons(row, gets: gets, looksAfter: looksAfter)
        return offered(row, gets: gets, online: true, looksAfter: looksAfter)
            .filter { (action: RequestAction) -> Bool in !shown.contains(action) }
    }
}

/// (R8's review) What VoiceOver hears of a row read as one element - its words in the order they're drawn - with its
/// actions (RequestAction.offered) named after it. Nothing a row shows is left out of it: who asked and which try
/// included, which on the Mac are its help.
public enum RequestSpoken {
    /// A refusal's reason as the row says it: with "Tell whoever runs deadwax." where it would, for anyone else.
    public static func reason(_ row: RequestRow, runs: Bool) -> String? {
        row.reason.map { (reason: String) -> String in row.reasonTell && !runs ? "\(reason) \(ErrorWords.tell)" : reason }
    }

    /// The Mac's row, its columns in order: "Dummy, Portishead, from glassbeads, FLAC 16/44.1 · 318 MB, 3 of 11 files ·
    /// 6 min left, 244 KB/s" - (U2c) its quality and size after who it comes from, a download's time left after its
    /// files - then its note (RequestNote: the notice, unless it is the reason already said; the next source, with Get
    /// albums - `gets`), which try and who asked. A done one says how it ended in full ("Downloaded, but not added to
    /// your library · 2 hours ago"), and `note` (why it couldn't open) after. (F4c) A replace's says what it is for before
    /// what became of it, then the rest of its note.
    public static func row(_ row: RequestRow, runs: Bool, gets: Bool = false, looksAfter: Bool = false,
                           asking: Bool = false, note: String? = nil) -> String {
        let shown = RequestNote.of(row, gets: gets, looksAfter: looksAfter, runs: runs, asking: asking)
        var said: [String?] = [row.title, row.artist, row.from.map { (peer: String) -> String in "from \(peer)" },
                               row.facts]
        switch row.section {
        case .downloading:
            said += [RequestColumns.progressHelp(row),
                     RequestFilter.rate(row).map { (speed: Double) -> String in RequestWords.speed(speed) }]
        case .waiting:
            said.append(row.progressWords ?? row.brief)
        case .attention:
            said += [shown?.purpose, row.problem, reason(row, runs: runs)]
        case .done:
            said += [row.line, note]
        }
        if let shown {
            said += [row.section == .attention ? nil : shown.purpose, shown.red ? nil : shown.notice]
            said += [shown.waiting, shown.counts, shown.detail, shown.lead, shown.summary, shown.asking]
            said += shown.off.map { (words: String) -> String? in words }
            said.append(shown.question)
        }
        said += [row.tries, row.askedBy]
        return joined(said)
    }

    /// The phone's card, its lines in order: the title, its line ("Portishead · from glassbeads · 2nd try"), (U2c) its
    /// quality and size, who it came from before, who asked, a download's data line (its time left last), a refusal's
    /// reason and a retry's refusal - without Get albums, the line saying so - (U2c) the notice under the card, unless
    /// the reason said it, and on a refused one the next source (with Get albums); and a done one's `filed` and `note`.
    /// (F4c) A replace's says what it is for, or the sentence of a copy that waits with its counts, before what became of
    /// it, then that the next source is being asked, and what the person may not press.
    public static func card(_ row: RequestRow, runs: Bool, gets: Bool, looksAfter: Bool = false, filed: String? = nil,
                            note: String? = nil) -> String {
        var said: [String?] = [row.title, row.line, row.facts, row.earlier, row.askedBy]
        let ways = row.ways(gets: gets, looksAfter: looksAfter)
        if row.section != .done { said += [row.replace?.waiting, row.replace?.counts, row.replace?.purpose] }
        switch row.section {
        case .downloading:
            said.append(row.dataLine)
        case .waiting:
            break
        case .attention:
            said += [reason(row, runs: runs), row.problem, row.replace?.asking]
            said += [ways.getOff ? RequestWords.getOff : nil, ways.replaceOff ? ReplaceCopy.replaceOff : nil]
        case .done:
            said += [filed, !runs && row.reasonTell ? ErrorWords.tell : nil, note]
        }
        if !row.noticeIsReason { said.append(row.notice) }
        if let next = RequestWords.nextLine(row, gets: gets) { said += [next.lead, next.summary] }
        return joined(said)
    }

    /// The Mac's help over a row's album: its whole title (the cell cuts it short), (U2c) its quality and size, which
    /// try, and who asked - one a line.
    public static func help(_ row: RequestRow) -> String {
        [row.title, row.facts, row.tries, row.askedBy].compactMap { $0 }.joined(separator: "\n")
    }

    static func joined(_ said: [String?]) -> String {
        said.compactMap { $0 }
            .map { (words: String) -> String in JSText.trim(words) }
            .filter { (words: String) -> Bool in !words.isEmpty }
            .joined(separator: ", ")
    }
}

/// (R8's review) The Mac's toolbar, folding to its page: as drawn where it fits (Search Soulseek's label, the fields
/// 170 and 210, Search, All | Active | Done, Clear done at the right - about 855 points); then without the label and
/// with narrower fields (`compact`, about 630 - the smallest window's page is 660); then with All | Active | Done and
/// Clear done folded into one pop-up (`folded`, about 440 - the least page beside a side panel's column is 589). The
/// page draws the first that fits (ViewThatFits); tests/test_ios_requests_look.py adds each up.
public enum RequestTools {
    public enum Fit: String, CaseIterable, Sendable {
        case full, compact, folded
    }

    /// The Artist field's width.
    public static func artistField(_ fit: Fit) -> Double {
        fit == .full ? 170 : 120    // drawn: Requests .bar .in width 1
    }

    /// The Album field's width.
    public static func albumField(_ fit: Fit) -> Double {
        fit == .full ? 210 : 140    // drawn: Requests .bar .in width 2
    }

    /// Whether "Search Soulseek" stands before the fields (the fields' prompts and VoiceOver name them without it).
    public static func labelled(_ fit: Fit) -> Bool { fit == .full }

    /// Whether All | Active | Done and Clear done are one pop-up, named for what it shows.
    public static func folds(_ fit: Fit) -> Bool { fit == .folded }
}
