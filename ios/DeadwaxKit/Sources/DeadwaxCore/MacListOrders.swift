import Foundation

// Sorting from the header (U5c - notes/ios.md "Sorting from the header (U5c)"; deadwax-plans/u5-build.md "U5c: what to
// build", App Design's answers 9-12 and 19 and its U1-U6 of 4 Dec). The Mac's five sorted lists - Albums, Artists, an
// artist's Albums, Downloaded (each tab) and Playlists - take their order from a click on a column's header, every
// titled data column on each: the first click its first order, the next its reverse, the next its first again.
//
// - Albums, Artists and the discography are joined to the order their Sort pop-up keeps (AlbumSort, ArtistOrder,
//   AlbumOrder - the phone's own, its cases and vectors untouched). A click that lands on one of those sets it; any
//   other is a Mac-only order kept beside it, on this Mac alone, never read by a phone.
// - Downloaded and Playlists have Mac-only orders alone, each defaulting to today's order.
// - A Mac-only order is total: missing values last whichever way it runs (U6), and a tie in the order the list had
//   before it - the shared order's, the discography's, DownloadShelf's, PlaylistRules.groups' - so nothing shuffles.
//
// Everything here is pure; the pages hold the orders (small @AppStorages) and keep what they sort (`Kept`), so nothing
// sorts as a page is drawn.

/// The Mac's lists' orders as their headers choose them (U5c).
public enum MacListOrders {
    public typealias Sorted = MacColumns.Sorted
    public typealias Kind = MacColumns.Kind
    public typealias Direction = MacColumns.Direction

    // MARK: the click (answer 9)

    /// A column's first order: text A to Z; counts, sizes, lengths, dates and years the most, the largest, the longest
    /// or the newest first; a grouped column its first group first (its arrow down - answer 11).
    public static func first(_ kind: Kind) -> Direction {
        if case .text = kind { return .ascending }
        return .descending
    }

    /// The order a click on `key` makes from the one shown now: the sorted column's reverse, any other column's first
    /// order - so a third click is the first again.
    public static func clicked(_ key: String, kind: Kind, now: Sorted?) -> Sorted {
        guard let now, now.key == key else { return Sorted(key: key, direction: first(kind)) }
        return Sorted(key: key, direction: now.direction == .ascending ? .descending : .ascending)
    }

    /// Where a click on a list joined to a shared order lands: on the shared order (which it sets, clearing the Mac-only
    /// one) or on a Mac-only order (which it sets, the shared order left as it was).
    public enum Landed<Shared: Equatable & Sendable>: Equatable, Sendable {
        case shared(Shared)
        case macOnly(Sorted)
    }

    /// A click on `key` of a joined list: nil for a column that doesn't sort. `now` is the arrow shown - the Mac-only
    /// order while there is one, else the shared order's column.
    static func landed<Shared>(_ key: String, kinds: [String: Kind], now: Sorted?,
                               named: (Sorted) -> Shared?) -> Landed<Shared>? {
        guard let kind = kinds[key] else { return nil }
        let next = clicked(key, kind: kind, now: now)
        if let shared = named(next) { return .shared(shared) }
        return .macOnly(next)
    }

    // MARK: the pop-up's foot item

    /// The Sort pop-up's foot item while a Mac-only order is the order, and its face: the column's title, a comma, and
    /// its direction's words - "Last played, Newest First", drawn in the pop-up's own style (`.titled`).
    public static func foot(_ title: String, _ kind: Kind, _ direction: Direction) -> String {
        "\(title), \(MacColumns.words(kind, direction))"
    }

    /// The pop-up's value to VoiceOver with that order: "Last played, newest first", as the header says its order.
    public static func spoken(_ title: String, _ kind: Kind, _ direction: Direction) -> String {
        "\(title), \(MacColumns.words(kind, direction).lowercased())"
    }

    // MARK: an order out of sight, in the status bar (its review)

    /// The status bar's item for an order nothing else names: "Sorted by", the column's title as its header draws it
    /// (titled), a comma, and its direction's words in the status bar's sentence case - "Sorted by Size, largest
    /// first", "Sorted by In Your Library, yours last". A single letter (A to Z) and the Mac's name keep their capital.
    public static func sortedBy(_ title: String, _ kind: Kind, _ direction: Direction) -> String {
        let words = MacColumns.words(kind, direction).split(separator: " ").map { (word: Substring) -> String in
            word.count == 1 || word == Device.mac.noun ? String(word) : word.lowercased()
        }
        return "Sorted by \(title.titled), \(words.joined(separator: " "))"
    }

    /// (App Design's ruling, James's to overrule) Whether the status bar names the order, and its words: only an
    /// order that isn't the list's default (`standing` - a default whose column isn't drawn is named nowhere), whose
    /// column isn't drawn (`hidden`, asked only then - so a list in its default order never reads what this Mac keeps)
    /// and that no pop-up drawn names (`popUp`); nil otherwise. Nothing sorts or measures for it.
    public static func unseen(_ sorted: Sorted?, standing: Sorted?, popUp: Bool, kinds: [String: Kind],
                              hidden: () -> Set<String>, title: (String) -> String) -> String? {
        guard let sorted, sorted != standing, !popUp, let kind = kinds[sorted.key], hidden().contains(sorted.key)
        else { return nil }
        return sortedBy(title(sorted.key), kind, sorted.direction)
    }

    // MARK: what's kept on this Mac

    /// A kept order as written: the column's key and its direction, "plays:descending"; nothing for none.
    public static func written(_ sorted: Sorted?) -> String {
        guard let sorted else { return "" }
        return "\(sorted.key):\(sorted.direction.rawValue)"
    }

    /// A kept order read back: one of the list's own columns and a direction - nil for anything else (nothing, an old
    /// column, a value mistyped).
    public static func read(_ saved: String, kinds: [String: Kind]) -> Sorted? {
        let parts = saved.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, kinds[String(parts[0])] != nil,
              let direction = Direction(rawValue: String(parts[1])) else { return nil }
        return Sorted(key: String(parts[0]), direction: direction)
    }

    // MARK: ordering

    /// One row's value in the column a Mac-only order sorts: its words, a number (a count, a size in bytes, seconds, a
    /// date or a year), or its group's place (0 the column's first group). nil words (or words that fold to nothing)
    /// and a nil number are missing - no year, never played, no size known - and come last whichever way the order
    /// runs (U6).
    public enum Fact: Equatable, Sendable {
        case words(String?)
        case number(Double?)
        case group(Int)
    }

    /// What a fact compares by, made once per row - never inside the comparator.
    private enum Key {
        /// The folded words, and whether they begin with anything but a letter (`#` - after the letters, as the Library's
        /// names go).
        case words(FoldKey, other: Bool)
        case number(Double)
        case group(Int)
        case missing

        init(_ fact: Fact) {
            switch fact {
            case .words(let words):
                let key = FoldKey(Fold.key(words))
                self = key.units.isEmpty ? .missing : .words(key, other: key.initial == Fold.otherInitial)
            case .number(let number):
                self = number.map { (value: Double) -> Key in value.isNaN ? .missing : .number(value) } ?? .missing
            case .group(let place):
                self = .group(place)
            }
        }
    }

    /// -1, 0 or 1: `a` before, beside or after `b` in `direction`. Words A to Z are the Library's names' order -
    /// letters first, then the rest (`#`) - and Z to A its exact reverse; a grouped column runs its groups first to last
    /// descending (its first order) and last to first ascending. Missing values last both ways.
    private static func compare(_ a: Key, _ b: Key, _ direction: Direction) -> Int {
        let up = direction == .ascending
        switch (a, b) {
        case (.missing, .missing): return 0
        case (.missing, _): return 1
        case (_, .missing): return -1
        case let (.words(x, xOther), .words(y, yOther)):
            let named = xOther != yOther ? (xOther ? 1 : -1) : (x < y ? -1 : (y < x ? 1 : 0))
            return up ? named : -named
        case let (.number(x), .number(y)):
            if x == y { return 0 }
            return (x < y) == up ? -1 : 1
        case let (.group(x), .group(y)):
            if x == y { return 0 }
            return (x < y) == !up ? -1 : 1
        default:
            return 0
        }
    }

    /// The rows' places in a Mac-only order: a new list of the places of `facts` (one per row, in the order the list
    /// has now), ties kept in that order - total, so nothing shuffles.
    public static func order(_ facts: [Fact], _ direction: Direction) -> [Int] {
        let keys = facts.map(Key.init)
        return facts.indices.sorted { (a: Int, b: Int) -> Bool in
            let c = compare(keys[a], keys[b], direction)
            return c != 0 ? c < 0 : a < b
        }
    }

    /// (U6c-1) A list under headings in a Mac-only order within each heading (Requests'): every heading where it was,
    /// and each run of rows under one put in `direction`'s order of their facts (`facts`, asked once a run, for its rows
    /// in the order they have now) - ties, and missing values last, as `order` keeps them. No row ever moves to another
    /// heading.
    public static func withinHeadings<ID: Hashable & Sendable>(_ lines: [MacTable.Line<ID>], direction: Direction,
                                                               facts: ([ID]) -> [Fact]) -> [MacTable.Line<ID>] {
        var sorted: [MacTable.Line<ID>] = []
        var run: [ID] = []
        func close() {
            guard !run.isEmpty else { return }
            let held = run
            sorted += order(facts(held), direction).map { (at: Int) -> MacTable.Line<ID> in .row(held[at]) }
            run = []
        }
        for line in lines {
            switch line {
            case .group:
                close()
                sorted.append(line)
            case .row(let id):
                run.append(id)
            }
        }
        close()
        return sorted
    }

    /// A Mac-only order's rows kept between a page's draws (its `@State`): made again only when what they were made
    /// from or the order changes (`Key` - the answer, what's typed, the order) - never as the page is drawn. `sorts`
    /// counts the times they were made, for the tests.
    public final class Kept<Key: Equatable, Value> {
        public private(set) var sorts = 0
        private var held: (key: Key, value: Value)?

        public init() {}

        /// The value made for `key`: the one kept while its key is the same, else `make()`'s (and kept).
        public func value(_ key: Key, make: () -> Value) -> Value {
            if let held, held.key == key { return held.value }
            let made = make()
            sorts += 1
            held = (key, made)
            return made
        }
    }

    // MARK: Albums

    /// Albums (MacAlbumsPage): Album, Artist, Year and Songs, joined to the Sort pop-up's AlbumSort - and (C1) Genre,
    /// Length, Plays, Last Played and Added, Mac-only orders all (Added never Recently Added, which in Your albums is
    /// your star's order), and (Albums' Format, Quality and Size) the files' three: Format A to Z, Quality Highest First,
    /// Size Largest First.
    public enum Albums {
        public static let kinds: [String: Kind] = ["album": .text, "artist": .text, "year": .date, "songs": .count,
                                                   "genre": .text, "length": .length, "plays": .count,
                                                   "lastPlayed": .date, "added": .date, "format": .text,
                                                   "quality": .grouped(first: MacColumns.Words.highestFirst,
                                                                       last: MacColumns.Words.lowestFirst),
                                                   "size": .size]
        /// Where the Mac-only order is kept on this Mac - one for Yours and All, as the shared order is.
        public static let storageKey = "deadwax-mac-albums-order"

        /// The shared order a header order is, where the pop-up names it: Album A to Z is Title, Artist A to Z is
        /// Artist, Year either way is Year, Newest First or Oldest First.
        public static func named(_ sorted: Sorted) -> AlbumSort? {
            switch (sorted.key, sorted.direction) {
            case ("album", .ascending): return .alphabeticalByName
            case ("artist", .ascending): return .alphabeticalByArtist
            case ("year", .descending): return .byYearDesc
            case ("year", .ascending): return .byYearAsc
            default: return nil
            }
        }

        /// The arrow a shared order draws: its column and direction - none for Recently Added, which has no column.
        public static func arrow(_ sort: AlbumSort) -> Sorted? {
            switch sort {
            case .alphabeticalByName: return Sorted(key: "album", direction: .ascending)
            case .alphabeticalByArtist: return Sorted(key: "artist", direction: .ascending)
            case .byYearDesc: return Sorted(key: "year", direction: .descending)
            case .byYearAsc: return Sorted(key: "year", direction: .ascending)
            case .newest: return nil
            }
        }

        /// A header's click, from the order shown.
        public static func landed(_ key: String, sort: AlbumSort, mac: Sorted?) -> Landed<AlbumSort>? {
            MacListOrders.landed(key, kinds: kinds, now: mac ?? arrow(sort), named: named)
        }

        /// The Mac-only order kept: nil for none, anything unreadable, or an order the pop-up names - and one of the
        /// files' three while the server doesn't offer them (`files`), the value kept as it was.
        public static func mac(_ saved: String, files: Bool = true) -> Sorted? {
            guard let sorted = read(saved, kinds: kinds), named(sorted) == nil,
                  files || !AlbumFilesWords.keys.contains(sorted.key) else { return nil }
            return sorted
        }

        /// The albums' facts in a column.
        public static func facts(_ albums: [IndexAlbum], key: String) -> [Fact] {
            albums.map { (album: IndexAlbum) -> Fact in
                switch key {
                case "album": return .words(album.name)
                case "artist": return .words(album.artist)
                case "year": return .number((album.year ?? 0) > 0 ? album.year.map(Double.init) : nil)
                case "songs": return .number(album.songCount.map(Double.init))
                // (C1) none, 0 or never missing - last both ways
                case "genre": return .words(album.genre)
                case "length": return .number((album.duration ?? 0) > 0 ? album.duration : nil)
                case "plays": return .number((album.playCount ?? 0) > 0 ? album.playCount.map(Double.init) : nil)
                case "lastPlayed": return .number(ArtistTotals.playedAt(album).map(Double.init))
                case "added": return .number(MacColumnFacts.addedAt(album).map(Double.init))
                default: return .group(0)
                }
            }
        }

        /// The places in `albums` of those listed (`found`, in the shared order and what Find keeps) in a Mac-only
        /// order - ties in the shared order. The files' three by `files`, the scope's answer (nil: every one missing).
        public static func sorted(_ albums: [IndexAlbum], found: [Int], by mac: Sorted,
                                  files: [String: AlbumFilesEntry]? = nil) -> [Int] {
            let listed = found.map { (place: Int) -> IndexAlbum in albums[place] }
            let column = !AlbumFilesWords.keys.contains(mac.key) ? facts(listed, key: mac.key)
                : listed.map { (album: IndexAlbum) -> Fact in AlbumFilesWords.fact(files?[album.id], key: mac.key) }
            return order(column, mac.direction).map { (at: Int) -> Int in found[at] }
        }
    }

    // MARK: Artists

    /// Artists (MacArtistsPage): Artist, Albums, Songs, Plays and Last Played, joined to the pop-up's ArtistOrder.
    public enum Artists {
        public static let kinds: [String: Kind] = ["artist": .text, "albums": .count, "songs": .count, "plays": .count,
                                                   "lastPlayed": .date]
        public static let storageKey = "deadwax-mac-artists-order"

        /// Artist A to Z is Name; Albums most first is Most Albums.
        public static func named(_ sorted: Sorted) -> ArtistOrder? {
            switch (sorted.key, sorted.direction) {
            case ("artist", .ascending): return .name
            case ("albums", .descending): return .albums
            default: return nil
            }
        }

        public static func arrow(_ order: ArtistOrder) -> Sorted? {
            switch order {
            case .name: return Sorted(key: "artist", direction: .ascending)
            case .albums: return Sorted(key: "albums", direction: .descending)
            }
        }

        public static func landed(_ key: String, order: ArtistOrder, mac: Sorted?) -> Landed<ArtistOrder>? {
            MacListOrders.landed(key, kinds: kinds, now: mac ?? arrow(order), named: named)
        }

        public static func mac(_ saved: String) -> Sorted? {
            guard let sorted = read(saved, kinds: kinds), named(sorted) == nil else { return nil }
            return sorted
        }

        /// The artists' facts in a column: Plays missing for one never played (the column draws nothing), Songs and
        /// Last Played for one the album index has nothing of.
        public static func facts(_ artists: [Artist], totals: [String: ArtistTotal], key: String) -> [Fact] {
            artists.map { (artist: Artist) -> Fact in
                let total = totals[artist.id]
                switch key {
                case "artist": return .words(artist.name)
                case "albums": return .number(artist.albumCount.map(Double.init))
                case "songs": return .number(total.map { (total: ArtistTotal) -> Double in Double(total.songs) })
                case "plays": return .number(total.flatMap { (total: ArtistTotal) -> Double? in
                    total.plays > 0 ? Double(total.plays) : nil
                })
                case "lastPlayed": return .number(total?.lastPlayed.map(Double.init))
                default: return .group(0)
                }
            }
        }

        /// The places in `artists` of those listed (`found`, in the shared order) in a Mac-only order.
        public static func sorted(_ artists: [Artist], found: [Int], totals: [String: ArtistTotal],
                                  by mac: Sorted) -> [Int] {
            let listed = found.map { (place: Int) -> Artist in artists[place] }
            return order(facts(listed, totals: totals, key: mac.key), mac.direction).map { (at: Int) -> Int in found[at] }
        }
    }

    // MARK: an artist's Albums

    /// An artist's Albums, the discography (MacArtistPage): Album, Year, Songs and In Your Library, joined to the
    /// Albums heading's AlbumOrder. Newest First is Year's first order; Most Played has no column.
    public enum Discography {
        public static let kinds: [String: Kind] = [
            "album": .text, "year": .date, "type": .text, "songs": .count,
            "inYourLibrary": .grouped(first: MacColumns.Words.yoursFirst, last: MacColumns.Words.yoursLast),
        ]
        public static let storageKey = "deadwax-mac-artist-albums-order"

        public static func named(_ sorted: Sorted) -> AlbumOrder? {
            sorted.key == "year" && sorted.direction == .descending ? .newest : nil
        }

        public static func arrow(_ order: AlbumOrder) -> Sorted? {
            order == .newest ? Sorted(key: "year", direction: .descending) : nil
        }

        public static func landed(_ key: String, order: AlbumOrder, mac: Sorted?) -> Landed<AlbumOrder>? {
            MacListOrders.landed(key, kinds: kinds, now: mac ?? arrow(order), named: named)
        }

        /// (Its review) A header's click as the page applies it: the Mac-only order kept after it ("" for none), and
        /// the shared order to choose - only one that isn't the order shown. Newest First is shown while this artist
        /// offers no Most Played though the device has Most Played stored: a click landing back on Newest First clears
        /// the Mac-only order and chooses nothing, so it never writes Newest First over a choice made elsewhere.
        public struct Click: Equatable, Sendable {
            public let macOrder: String
            public let choose: AlbumOrder?
        }

        public static func click(_ key: String, shown: AlbumOrder, mac: Sorted?) -> Click? {
            switch landed(key, order: shown, mac: mac) {
            case .shared(let order): return Click(macOrder: "", choose: order != shown ? order : nil)
            case .macOnly(let sorted): return Click(macOrder: MacListOrders.written(sorted), choose: nil)
            case nil: return nil
            }
        }

        public static func mac(_ saved: String) -> Sorted? {
            guard let sorted = read(saved, kinds: kinds), named(sorted) == nil else { return nil }
            return sorted
        }

        /// The rows' facts in a column. (A2) Type: groupKind's words, missing for a row of yours none claims. Songs: an
        /// album of yours as Navidrome counts it (`songs`, by its id), missing for one of theirs. In Your Library (U2):
        /// yours first - the rows the column marks as yours (ArtistPage.marked, MBArtistPage.marked) - then the rest.
        public static func facts(_ rows: [ArtistJoin.Row], songs: [String: Int], personal: Bool, key: String) -> [Fact] {
            rows.map { (row: ArtistJoin.Row) -> Fact in
                switch key {
                case "album": return .words(row.title)
                case "year": return .number(row.year.flatMap { (year: String) -> Double? in Double(year) })
                //? (A2) its Type's words - none (last, either way) for an album of yours MusicBrainz doesn't list
                case "type": return .words(row.type.isEmpty ? nil : row.type)
                case "songs":
                    guard case .yours(let mine) = row else { return .number(nil) }
                    return .number(songs[mine.albumId].map(Double.init))
                case "inYourLibrary":
                    switch row {
                    case .yours(let mine): return .group(ArtistPage.marked(mine, personal: personal) ? 0 : 1)
                    case .theirs(let other): return .group(MBArtistPage.marked(other, personal: personal) ? 0 : 1)
                    }
                default: return .group(0)
                }
            }
        }
    }

    // MARK: Downloaded

    /// Downloaded (MacDownloadedPage): each tab's own order (U5), all in one value kept on this Mac.
    public enum Downloaded {
        public static let storageKey = "deadwax-mac-downloaded-order"
        /// On This Mac's pair (U3).
        public static let here = Kind.grouped(first: MacColumns.Words.comingFirst, last: MacColumns.Words.hereFirst)

        /// A tab's columns that sort - every titled one (MacDownloaded.columns).
        public static func kinds(_ tab: MacDownloaded.Tab) -> [String: Kind] {
            var kinds: [String: Kind] = [MacDownloaded.Column.name.rawValue: .text,
                                         MacDownloaded.Column.songs.rawValue: .count,
                                         MacDownloaded.Column.size.rawValue: .size,
                                         MacDownloaded.Column.here.rawValue: here]
            if tab == .albums { kinds[MacDownloaded.Column.artist.rawValue] = .text }
            return kinds
        }

        /// The default, today's order (answer 10): On This Mac, coming first - then those that didn't come, then those
        /// here, largest first, as DownloadShelf lists them.
        public static let standing = Sorted(key: MacDownloaded.Column.here.rawValue, direction: .descending)

        /// A tab's group in On This Mac: coming 0, didn't come 1, here 2.
        public enum Group: Int, Sendable {
            case coming, failed, here
        }

        /// A tab's order kept: its own, else the default.
        public static func order(_ saved: String, tab: MacDownloaded.Tab) -> Sorted {
            orders(saved)[tab.rawValue].flatMap { (one: String) -> Sorted? in read(one, kinds: kinds(tab)) } ?? standing
        }

        /// The value kept with `tab`'s order now `sorted`, the other tab's as it was.
        public static func written(_ saved: String, tab: MacDownloaded.Tab, _ sorted: Sorted) -> String {
            var all = orders(saved).filter { (name: String, _: String) -> Bool in MacDownloaded.Tab(rawValue: name) != nil }
            all[tab.rawValue] = MacListOrders.written(sorted)
            guard let data = try? JSONSerialization.data(withJSONObject: all, options: [.sortedKeys]),
                  let text = String(data: data, encoding: .utf8) else { return saved }
            return text
        }

        /// Each tab's order as written, by the tab's name - nothing for a value that isn't a JSON object of strings.
        static func orders(_ saved: String) -> [String: String] {
            guard let data = saved.data(using: .utf8),
                  let all = try? JSONSerialization.jsonObject(with: data) as? [String: String] else { return [:] }
            return all
        }
    }

    // MARK: Playlists

    /// Playlists (MacPlaylistsPage): every titled column, the default Whose (answer 10).
    public enum Playlists {
        public static let storageKey = "deadwax-mac-playlists-order"
        public static let standing = Sorted(key: MacAlbumFacts.PlaylistColumn.whose.rawValue, direction: .descending)

        /// The columns that sort - On This Mac's words following the device, as its title does.
        public static func kinds(device: Device) -> [String: Kind] {
            [MacAlbumFacts.PlaylistColumn.playlist.rawValue: .text,
             MacAlbumFacts.PlaylistColumn.songs.rawValue: .count,
             MacAlbumFacts.PlaylistColumn.length.rawValue: .length,
             MacAlbumFacts.PlaylistColumn.whose.rawValue: .grouped(first: MacColumns.Words.yoursFirst,
                                                                   last: MacColumns.Words.yoursLast),
             MacAlbumFacts.PlaylistColumn.changed.rawValue: .date,
             MacAlbumFacts.PlaylistColumn.onDevice.rawValue: .grouped(first: MacColumns.Words.onDeviceFirst(device),
                                                                      last: MacColumns.Words.onDeviceLast(device))]
        }

        /// The order kept, else the default.
        public static func order(_ saved: String) -> Sorted {
            read(saved, kinds: kinds(device: .mac)) ?? standing
        }

        /// On This Mac's group for a playlist's download: here 0, on its way (or some of it) 1, none 2.
        public static func onDevice(_ state: AlbumDownload?) -> Int {
            guard let state else { return 2 }
            switch state {
            case .downloaded: return 0
            case .none: return 2
            default: return 1
            }
        }

        /// The playlists' facts in a column - On This Mac's by `onDevice` (its group, by the playlist's id). Length is
        /// missing where the column draws none (no seconds), Changed where Navidrome said no time.
        public static func facts(_ playlists: [Playlist], key: String, onDevice: (String) -> Int) -> [Fact] {
            playlists.map { (playlist: Playlist) -> Fact in
                switch key {
                case MacAlbumFacts.PlaylistColumn.playlist.rawValue: return .words(playlist.name)
                case MacAlbumFacts.PlaylistColumn.songs.rawValue: return .number(Double(playlist.songCount))
                case MacAlbumFacts.PlaylistColumn.length.rawValue:
                    return .number(JSNumber.truthy(playlist.duration) ? playlist.duration : nil)
                case MacAlbumFacts.PlaylistColumn.whose.rawValue:
                    switch PlaylistRules.group(of: playlist) {
                    case .yours: return .group(0)
                    case .shared: return .group(1)
                    case .files: return .group(2)
                    }
                case MacAlbumFacts.PlaylistColumn.changed.rawValue:
                    let ms = AlbumTime.ms(playlist.changed, zone: .current).flatMap { (ms: Int64) -> Double? in
                        ms > 0 ? Double(ms) : nil
                    }
                    return .number(ms)
                case MacAlbumFacts.PlaylistColumn.onDevice.rawValue: return .group(onDevice(playlist.id))
                default: return .group(0)
                }
            }
        }
    }

    // MARK: Requests (U6c-1)

    /// (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)"; u6c-build.md, App Design's answers 4-6 of 5 Dec)
    /// Requests (MacRequestsPage): Album, Artist and From sort within each heading - the headings keep the board's order
    /// (Downloading, Waiting, Needs attention, Done) and no row leaves its own - and Progress and Speed never sort. The
    /// default is the board's own order, which has no column: nothing kept, no arrow, and Default Order (the header's
    /// right-click, View > Columns) dimmed. No third-click rule: a click on a sorted column is its reverse, as on every
    /// list. A poll moves nothing: an album's words and its artist never change under its row, and its source only as
    /// it moves to another (a retry, or the server moving a damaged copy on) - never with its progress or speed.
    public enum Requests {
        public static let kinds: [String: Kind] = [RequestColumns.Column.album.rawValue: .text,
                                                   RequestColumns.Column.artist.rawValue: .text,
                                                   RequestColumns.Column.from.rawValue: .text]
        /// Where the order is kept on this Mac - "" for the default.
        public static let storageKey = "deadwax-mac-requests-order"

        /// The order kept: nil - the board's own - for nothing kept, or anything unreadable (Progress, Speed, a value
        /// mistyped).
        public static func order(_ saved: String) -> Sorted? {
            read(saved, kinds: kinds)
        }

        /// The rows' facts in a column, as the cells draw them: the album's words (its title, with its edition), the
        /// artist, the source - missing for a request no source has taken yet, last whichever way the order runs.
        public static func facts(_ rows: [RequestRow], key: String) -> [Fact] {
            rows.map { (row: RequestRow) -> Fact in fact(row, key: key) }
        }

        /// One row's fact in a column.
        public static func fact(_ row: RequestRow, key: String) -> Fact {
            switch key {
            case RequestColumns.Column.album.rawValue: return .words(row.title)
            case RequestColumns.Column.artist.rawValue: return .words(row.artist)
            case RequestColumns.Column.from.rawValue: return .words(row.from)
            default: return .group(0)
            }
        }

        /// The table's lines (RequestFilter.lines) in `sorted`'s order within each heading - as they are for nil, the
        /// board's own. `rows`: every row by its key (a key with no row has nothing to say, last).
        public static func lines(_ lines: [MacTable.Line<String>], rows: [String: RequestRow],
                                 by sorted: Sorted?) -> [MacTable.Line<String>] {
            guard let sorted else { return lines }
            return withinHeadings(lines, direction: sorted.direction) { (keys: [String]) -> [Fact] in
                keys.map { (key: String) -> Fact in
                    rows[key].map { (row: RequestRow) -> Fact in fact(row, key: sorted.key) } ?? .words(nil)
                }
            }
        }
    }
}
