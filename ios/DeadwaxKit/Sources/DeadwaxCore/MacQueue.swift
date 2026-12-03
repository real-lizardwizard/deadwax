import Foundation

// (U3b - deadwax-plans/u3-build.md, App Design's answer 8 and "U3b: App Design's word and pins (3 Dec)"; notes/ios.md
// "The Mac's queue without Edit (U3b)") The Mac's queue in the side panel has no Edit: its rows work as the Mac's other
// lists' do (MacTable) - a click selects one row, a double-click or Return plays it, ↑ ↓ Home End move the selection -
// and Delete or a right-click's Remove takes a song to come out. These are its rules, tested on Linux; the phone's queue
// keeps Edit and none of this.

public enum MacQueue {
    /// A row the Mac's queue selects: one of the queue's own by its entry's key (History's and the songs to come), or a
    /// song played before, above History, by its play's key (PastRow.key) - the ids the queue's List draws them by.
    public enum Row: Hashable, Sendable {
        case entry(Int)
        case past(String)
    }

    /// The lists' own rules (MacTable), under the queue's names. UpNextScreen is both devices' file, and MacTable one of
    /// the Mac's pieces that only the Mac's own files name (tests/test_ios_mac_reach.py): the queue's Mac half reaches the
    /// lists' rules through these, the very same rules - nothing of the Mac's look comes with them.
    public typealias Key = MacTable.Key
    public typealias Click = MacTable.Click<Row>

    /// A click on `row`: one selects it, two open it - here, play it (MacTable.clicked).
    public static func clicked(_ row: Row, count: Int) -> Click { MacTable.clicked(row, count: count) }

    /// The selection after the rows changed: kept while its row is drawn, else none - never another row in its place
    /// (MacTable.kept).
    public static func kept(_ selected: Row?, in rows: [Row]) -> Row? { MacTable.kept(selected, in: rows) }

    /// The row Return plays: the selection, while it is drawn (MacTable.returned).
    public static func returned(_ selected: Row?, in rows: [Row]) -> Row? { MacTable.returned(selected, in: rows) }

    /// The rows a click selects and ↑ ↓ Home End move through, in the order drawn: the songs played before (oldest
    /// first), History's, then the songs to come - Playing Next's, the list's, Autoplay's. Never the song playing: it
    /// is the list's card, not a row of it. Nothing with nothing playing (nothing is drawn).
    public static func rows(past: [String], _ view: UpNextView) -> [Row] {
        guard view.playing != nil else { return [] }
        return past.map(Row.past) + view.history.map { .entry($0.key) } + toCome(view).map(Row.entry)
    }

    /// Where the songs to come begin in `rows(past:_:)`: how many rows are drawn above the song playing.
    public static func card(past: [String], _ view: UpNextView) -> Int {
        view.playing == nil ? 0 : past.count + view.history.count
    }

    /// The songs to come, by their keys in the order drawn: exactly the rows Edit gave a (-) and a handle - Playing
    /// Next's, the list's and Autoplay's - so exactly what Delete and the right-click's Remove take out and a drag
    /// moves. Never the song playing, History's or a song played before.
    public static func toCome(_ view: UpNextView) -> [Int] {
        guard view.playing != nil else { return [] }
        return view.added.map(\.key) + (view.list?.rows ?? []).map(\.key)
    }

    /// The key Delete takes out with `selected` selected: its own, while it is a song to come still drawn - else none
    /// (nothing selected, History's row, a song played before, or a row gone), and Delete does nothing. (After review,
    /// App Design's ruling of 3 Dec) And only with the pointer over the queue (`pointerOver`): with it anywhere else -
    /// on an album's tile, the player bar - Delete takes nothing out, whatever the keyboard's focus. A guard chosen
    /// because nobody could run the app to see where the keyboard really goes; to be looked at again after James's
    /// checks. A right-click's Remove and VoiceOver's are not Delete and don't ask this.
    public static func removing(_ selected: Row?, in view: UpNextView, pointerOver: Bool) -> Int? {
        guard pointerOver else { return nil }
        guard case .entry(let key)? = selected, toCome(view).contains(key) else { return nil }
        return key
    }

    /// ↑ ↓ Home End from `selected` (MacTable.moved, the Mac's lists' rule): ↓ the next row and ↑ the one before,
    /// staying put at either end; Home the first row and End the last. Where the lists' rule doesn't fit: with nothing
    /// selected (or a selection no longer drawn) the lists take their first row for ↓ and their last for ↑ - a list
    /// opened at its top. The queue opens at the song playing, with every song played before far above it, so here ↓
    /// takes the first song to come and ↑ the last row before the song playing - the rows either side of it, in view
    /// (`card`: where the songs to come begin) - and either takes the other side's when its own side has none.
    public static func moved(_ selected: Row?, _ key: Key, in rows: [Row], card: Int) -> Row? {
        guard !rows.isEmpty else { return nil }
        if let selected, rows.contains(selected) { return MacTable.moved(selected, key, in: rows) }
        let at = min(max(card, 0), rows.count)
        switch key {
        case .home, .end: return MacTable.moved(nil, key, in: rows)
        case .down: return at < rows.count ? rows[at] : rows[at - 1]
        case .up: return at > 0 ? rows[at - 1] : rows[at]
        }
    }

    /// The song selected after Delete (or Remove on the row selected) took `removed` out: the next song to come after it
    /// that is still to come, or - none after it left - the new last one - so a second Delete takes the next one out,
    /// and the selection never lands on the song playing that way. None with none left. `before` and `now` are the songs
    /// to come (`toCome`) as drawn before the removal and after it. (After review) Chosen by key, never by place: in a
    /// song's last moments the queue holds a removal for the next song, the row still drawn meanwhile, so `takenOut` -
    /// the keys taken out since the rows last changed - are passed by as if gone; and the queue catching up with the
    /// player first (a song begun, the rows shifting up) moves nothing.
    public static func afterRemoving(_ removed: Int, before: [Int], now: [Int], takenOut: Set<Int>) -> Int? {
        guard let at = before.firstIndex(of: removed) else { return nil }
        let out = takenOut.union([removed])
        let left = now.filter { !out.contains($0) }
        //? the first song after it, as drawn before, still to come
        if let next = before[(at + 1)...].first(where: { left.contains($0) }) { return next }
        //? none after it left: the song now after the last one before it that is (a song from past the hundred drawn,
        //? come into view in its place), else that one - the new last; with none before it either, the first left
        guard let prior = before[..<at].last(where: { left.contains($0) }), let place = left.firstIndex(of: prior) else {
            return left.first
        }
        return place + 1 < left.count ? left[place + 1] : prior
    }
}
