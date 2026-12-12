import Foundation
import Testing
@testable import DeadwaxCore

/// Sorting from the header (U5c - notes/ios.md "Sorting from the header (U5c)"; deadwax-plans/u5-build.md "U5c: what to
/// build" and App Design's U1-U6): the click rule, each joined list's table row by row, the arrows of the shared orders,
/// the Mac-only orders' comparators (total, ties in the list's own order, missing values last - U6), the defaults against
/// today's orders, the kept values' codecs, and the sorted rows kept between draws.
@Suite struct MacListOrdersTests {
    typealias Sorted = MacColumns.Sorted
    typealias Fact = MacListOrders.Fact

    static let utc = TimeZone(identifier: "UTC")!

    static func up(_ key: String) -> Sorted { Sorted(key: key, direction: .ascending) }
    static func down(_ key: String) -> Sorted { Sorted(key: key, direction: .descending) }

    // MARK: the click, and the new words (U1, U3)

    @Test func aClickIsTheFirstOrderThenItsReverseThenTheFirstAgain() {
        let kinds: [MacColumns.Kind] = [.text, .count, .size, .date, .length, .grouped(first: "Yours First", last: "Yours Last")]
        for kind in kinds {
            let first = MacListOrders.clicked("c", kind: kind, now: nil)
            #expect(first.direction == (kind == .text ? .ascending : .descending), "\(kind): its first order")
            let second = MacListOrders.clicked("c", kind: kind, now: first)
            #expect(second.key == "c" && second.direction != first.direction, "\(kind): its reverse")
            #expect(MacListOrders.clicked("c", kind: kind, now: second) == first, "\(kind): the first again")
            // another column sorted: this one's first order, whichever way that one ran
            #expect(MacListOrders.clicked("c", kind: kind, now: Self.up("other")) == first)
            #expect(MacListOrders.clicked("c", kind: kind, now: Self.down("other")) == first)
        }
    }

    @Test func lengthAndTheGroupedColumnsHaveTheirOwnPairs() {
        #expect(MacColumns.words(.length, .descending) == "Longest First")
        #expect(MacColumns.words(.length, .ascending) == "Shortest First")
        let here = MacListOrders.Downloaded.here
        #expect(MacColumns.words(here, .descending) == "Coming First" && MacColumns.words(here, .ascending) == "Here First")
        let whose = MacListOrders.Playlists.kinds(device: .mac)["whose"]!
        #expect(MacColumns.words(whose, .descending) == "Yours First" && MacColumns.words(whose, .ascending) == "Yours Last")
        #expect(MacListOrders.Discography.kinds["inYourLibrary"] == whose, "In Your Library words as Whose")
        // On This Mac follows the device, as the column's title does
        #expect(MacColumns.words(MacListOrders.Playlists.kinds(device: .mac)["onDevice"]!, .descending) == "On This Mac First")
        #expect(MacColumns.words(MacListOrders.Playlists.kinds(device: .mac)["onDevice"]!, .ascending) == "On This Mac Last")
        #expect(MacColumns.words(MacListOrders.Playlists.kinds(device: .iPhone)["onDevice"]!, .descending)
                == "On This Phone First")
        // the grouped defaults point down (answer 11), their reverse up; VoiceOver says them as the header does
        #expect(!MacColumns.pointsUp(MacListOrders.first(here)))
        #expect(MacColumns.said(here, .descending) == "sorted, coming first")
        #expect(MacColumns.said(.length, .ascending) == "sorted, shortest first")
        // every new word reads as Title Case already, as answer 9's do
        for words in ["Longest First", "Shortest First", "Coming First", "Here First", "Yours First", "Yours Last",
                      "On This Mac First", "On This Mac Last"] {
            #expect(words.titled == words)
        }
    }

    @Test func theFootItemSaysTheColumnAndItsDirection() {
        #expect(MacListOrders.foot("Plays", .count, .descending) == "Plays, Most First")
        #expect(MacListOrders.foot("Last played", .date, .descending).titled == "Last Played, Newest First")
        #expect(MacListOrders.foot("Songs", .count, .ascending).titled == "Songs, Fewest First")
        #expect(MacListOrders.foot("Artist", .text, .descending).titled == "Artist, Z to A")
        #expect(MacListOrders.foot("In your library", MacListOrders.Discography.kinds["inYourLibrary"]!, .ascending).titled
                == "In Your Library, Yours Last")
        #expect(MacListOrders.spoken("Last played", .date, .descending) == "Last played, newest first")
    }

    // MARK: the joined lists, row by row (the brief's table)

    @Test func albumsTableRowByRow() {
        typealias A = MacListOrders.Albums
        // Album: Title, then Album Z to A (this Mac's), then Title again
        #expect(A.landed("album", sort: .alphabeticalByArtist, mac: nil) == .shared(.alphabeticalByName))
        #expect(A.landed("album", sort: .alphabeticalByName, mac: nil) == .macOnly(Self.down("album")))
        #expect(A.landed("album", sort: .alphabeticalByName, mac: Self.down("album")) == .shared(.alphabeticalByName))
        // Artist: Artist, then Artist Z to A
        #expect(A.landed("artist", sort: .alphabeticalByName, mac: nil) == .shared(.alphabeticalByArtist))
        #expect(A.landed("artist", sort: .alphabeticalByArtist, mac: nil) == .macOnly(Self.down("artist")))
        // Year: both shared, newest first then oldest first then newest again
        #expect(A.landed("year", sort: .alphabeticalByArtist, mac: nil) == .shared(.byYearDesc))
        #expect(A.landed("year", sort: .byYearDesc, mac: nil) == .shared(.byYearAsc))
        #expect(A.landed("year", sort: .byYearAsc, mac: nil) == .shared(.byYearDesc))
        // Songs: this Mac's both ways
        #expect(A.landed("songs", sort: .alphabeticalByArtist, mac: nil) == .macOnly(Self.down("songs")))
        #expect(A.landed("songs", sort: .alphabeticalByArtist, mac: Self.down("songs")) == .macOnly(Self.up("songs")))
        #expect(A.landed("songs", sort: .alphabeticalByArtist, mac: Self.up("songs")) == .macOnly(Self.down("songs")))
        // from a Mac-only order a click on a shared order's column lands on the shared order
        #expect(A.landed("artist", sort: .alphabeticalByArtist, mac: Self.down("songs")) == .shared(.alphabeticalByArtist))
        #expect(A.landed("year", sort: .newest, mac: Self.up("songs")) == .shared(.byYearDesc))
        // from Recently Added (no arrow) every column's first order
        #expect(A.landed("songs", sort: .newest, mac: nil) == .macOnly(Self.down("songs")))
        #expect(A.landed("nothing", sort: .newest, mac: nil) == nil)
        // the arrow of every shared order; Recently Added none
        #expect(AlbumSort.allCases.map(A.arrow) == [Self.up("artist"), Self.up("album"), nil, Self.down("year"),
                                                    Self.up("year")])
        for sort in AlbumSort.allCases {
            if let arrow = A.arrow(sort) { #expect(A.named(arrow) == sort, "\(sort): its arrow names it") }
        }
    }

    @Test func artistsTableRowByRow() {
        typealias A = MacListOrders.Artists
        #expect(A.landed("artist", order: .albums, mac: nil) == .shared(.name))
        #expect(A.landed("artist", order: .name, mac: nil) == .macOnly(Self.down("artist")))
        #expect(A.landed("artist", order: .name, mac: Self.down("artist")) == .shared(.name))
        #expect(A.landed("albums", order: .name, mac: nil) == .shared(.albums))
        #expect(A.landed("albums", order: .albums, mac: nil) == .macOnly(Self.up("albums")))
        #expect(A.landed("albums", order: .albums, mac: Self.up("albums")) == .shared(.albums))
        for key in ["songs", "plays"] {
            #expect(A.landed(key, order: .name, mac: nil) == .macOnly(Self.down(key)))
            #expect(A.landed(key, order: .name, mac: Self.down(key)) == .macOnly(Self.up(key)))
        }
        #expect(A.landed("lastPlayed", order: .albums, mac: nil) == .macOnly(Self.down("lastPlayed")))
        #expect(A.landed("lastPlayed", order: .albums, mac: Self.down("lastPlayed")) == .macOnly(Self.up("lastPlayed")))
        #expect(A.landed("plays", order: .albums, mac: Self.up("lastPlayed")) == .macOnly(Self.down("plays")))
        #expect(A.landed("artist", order: .albums, mac: Self.down("plays")) == .shared(.name))
        #expect(ArtistOrder.allCases.map(A.arrow) == [Self.up("artist"), Self.down("albums")])
    }

    @Test func theDiscographysTableRowByRow() {
        typealias D = MacListOrders.Discography
        // Album: this Mac's both ways - A to Z first
        #expect(D.landed("album", order: .newest, mac: nil) == .macOnly(Self.up("album")))
        #expect(D.landed("album", order: .newest, mac: Self.up("album")) == .macOnly(Self.down("album")))
        // Year: Newest First is the shared order; its reverse this Mac's; again Newest First
        #expect(D.landed("year", order: .played, mac: nil) == .shared(.newest))
        #expect(D.landed("year", order: .newest, mac: nil) == .macOnly(Self.up("year")))
        #expect(D.landed("year", order: .newest, mac: Self.up("year")) == .shared(.newest))
        #expect(D.landed("songs", order: .newest, mac: nil) == .macOnly(Self.down("songs")))
        #expect(D.landed("songs", order: .newest, mac: Self.down("songs")) == .macOnly(Self.up("songs")))
        // (U2) In Your Library sorts, yours first
        #expect(D.landed("inYourLibrary", order: .played, mac: nil) == .macOnly(Self.down("inYourLibrary")))
        #expect(D.landed("inYourLibrary", order: .played, mac: Self.down("inYourLibrary")) == .macOnly(Self.up("inYourLibrary")))
        // the buttons' column never sorts
        #expect(D.landed("actions", order: .newest, mac: nil) == nil && D.kinds["actions"] == nil)
        // Newest First's arrow is Year's, pointing down; Most Played has none
        #expect(D.arrow(.newest) == Self.down("year") && D.arrow(.played) == nil)
    }

    /// (C1 - notes/ios.md "More columns to tick (C1)") Albums' five new columns: each a Mac-only order - none the pop-up
    /// names, Added never Recently Added - Genre A to Z first, Length Longest First, Plays Most First, Last Played and
    /// Added Newest First, then each reversed; the foot names them.
    @Test func albumsNewColumnsAreMacOnlyOrders() {
        typealias A = MacListOrders.Albums
        let firsts = ["genre": Self.up("genre"), "length": Self.down("length"), "plays": Self.down("plays"),
                      "lastPlayed": Self.down("lastPlayed"), "added": Self.down("added")]
        for (key, first) in firsts {
            for sort in AlbumSort.allCases {
                #expect(A.landed(key, sort: sort, mac: nil) == .macOnly(first), "\(key) from \(sort)")
            }
            let back = Sorted(key: key, direction: first.direction == .ascending ? .descending : .ascending)
            #expect(A.landed(key, sort: .newest, mac: first) == .macOnly(back))
            #expect(A.landed(key, sort: .newest, mac: back) == .macOnly(first))
            #expect(A.named(first) == nil && A.named(back) == nil)
            #expect(A.mac(MacListOrders.written(first)) == first && A.mac(MacListOrders.written(back)) == back)
        }
        #expect(A.kinds["length"] == .length && A.kinds["genre"] == .text && A.kinds["plays"] == .count
                && A.kinds["lastPlayed"] == .date && A.kinds["added"] == .date)
        #expect(MacListOrders.foot("Added", A.kinds["added"]!, .descending) == "Added, Newest First")
        #expect(MacListOrders.foot("Length", A.kinds["length"]!, .descending) == "Length, Longest First")
        // Recently Added still draws no arrow - Added's isn't its
        #expect(A.arrow(.newest) == nil)
    }

    /// (C1) Their facts: none, 0 or never missing, last both ways - Genre and Length over albums of their own (the
    /// fixtures carry neither), Navidrome's zero time never a date.
    @Test func albumsNewFactsMissingLastBothWays() {
        let albums = [IndexAlbum(id: "a", genre: "Rock", created: "2025-11-12T10:00:00Z", played: "2026-12-01T09:00:00Z",
                                 playCount: 12, duration: 2_880),
                      IndexAlbum(id: "b", genre: "", created: nil, played: "0001-01-01T00:00:00Z", playCount: 0,
                                 duration: 0),
                      IndexAlbum(id: "c", genre: "ambient", created: "2024-01-02T00:00:00Z", played: nil, playCount: nil,
                                 duration: nil),
                      IndexAlbum(id: "d", genre: nil, created: "2026-03-04T00:00:00Z", played: "2025-06-01T00:00:00Z",
                                 playCount: 1_411, duration: 600)]
        typealias A = MacListOrders.Albums
        #expect(A.facts(albums, key: "genre") == [.words("Rock"), .words(""), .words("ambient"), .words(nil)])
        #expect(A.facts(albums, key: "length") == [.number(2_880), .number(nil), .number(nil), .number(600)])
        #expect(A.facts(albums, key: "plays") == [.number(12), .number(nil), .number(nil), .number(1_411)])
        #expect(A.facts(albums, key: "lastPlayed")[1] == .number(nil) && A.facts(albums, key: "lastPlayed")[2] == .number(nil))
        #expect(A.facts(albums, key: "added")[1] == .number(nil))
        let found = [0, 1, 2, 3]
        func ids(_ sorted: Sorted) -> [String] { A.sorted(albums, found: found, by: sorted).map { albums[$0].id } }
        #expect(ids(Self.up("genre")) == ["c", "a", "b", "d"] && ids(Self.down("genre")) == ["a", "c", "b", "d"])
        #expect(ids(Self.down("length")) == ["a", "d", "b", "c"] && ids(Self.up("length")) == ["d", "a", "b", "c"])
        #expect(ids(Self.down("plays")) == ["d", "a", "b", "c"] && ids(Self.up("plays")) == ["a", "d", "b", "c"])
        #expect(ids(Self.down("lastPlayed")) == ["a", "d", "b", "c"] && ids(Self.up("lastPlayed")) == ["d", "a", "b", "c"])
        #expect(ids(Self.down("added")) == ["d", "a", "c", "b"] && ids(Self.up("added")) == ["c", "a", "d", "b"])
    }

    @Test func aKeptMacOnlyOrderIsOneThePopUpDoesntName() {
        #expect(MacListOrders.Artists.mac("plays:descending") == Self.down("plays"))
        #expect(MacListOrders.Artists.mac(MacListOrders.written(Self.down("lastPlayed"))) == Self.down("lastPlayed"))
        // an order the pop-up names is never a Mac-only one
        #expect(MacListOrders.Artists.mac("artist:ascending") == nil)
        #expect(MacListOrders.Albums.mac("year:ascending") == nil)
        #expect(MacListOrders.Discography.mac("year:descending") == nil)
        #expect(MacListOrders.Discography.mac("year:ascending") == Self.up("year"))
        // nothing, another list's column (Artists' Albums), a direction mistyped, garbage: none
        for bad in ["", "plays", "plays:down", "plays:descending:x", "albums:descending", "{}"] {
            #expect(MacListOrders.Albums.mac(bad) == nil, "\(bad)")
        }
        #expect(MacListOrders.written(nil) == "")
        // the keys are this Mac's, none of them a phone's
        let keys = [MacListOrders.Albums.storageKey, MacListOrders.Artists.storageKey,
                    MacListOrders.Discography.storageKey, MacListOrders.Downloaded.storageKey,
                    MacListOrders.Playlists.storageKey]
        #expect(keys == ["deadwax-mac-albums-order", "deadwax-mac-artists-order", "deadwax-mac-artist-albums-order",
                         "deadwax-mac-downloaded-order", "deadwax-mac-playlists-order"])
        #expect(!keys.contains(LibraryModelKeys.sort) && !keys.contains(ArtistOrder.storageKey)
                && !keys.contains(AlbumOrder.storageKey))
    }

    /// The phone's album order's key (LibraryModel.sortKey, in the app).
    enum LibraryModelKeys {
        static let sort = "deadwax-player-order"
    }

    // MARK: the comparators: total, ties in today's order, missing last (U6)

    @Test func wordsSortAsTheLibrarysNamesBlanksLastBothWays() {
        let facts: [Fact] = [.words("b"), .words(nil), .words("A"), .words(""), .words("1999"), .words("a"),
                             .words("The Zombies")]
        // A to Z: letters first (a "The" folded away), then the rest (#), the blanks last; "A" and "a" tie, in place
        #expect(MacListOrders.order(facts, .ascending) == [2, 5, 0, 6, 4, 1, 3])
        // Z to A: the exact reverse but the blanks, last again - and the tie still in place, never turned round
        #expect(MacListOrders.order(facts, .descending) == [4, 6, 0, 2, 5, 1, 3])
    }

    @Test func numbersAndGroupsMissingLastBothWays() {
        let numbers: [Fact] = [.number(3), .number(nil), .number(10), .number(3), .number(Double.nan), .number(0)]
        #expect(MacListOrders.order(numbers, .descending) == [2, 0, 3, 5, 1, 4])
        #expect(MacListOrders.order(numbers, .ascending) == [5, 0, 3, 2, 1, 4])
        let groups: [Fact] = [.group(1), .group(0), .group(2), .group(0), .group(1)]
        #expect(MacListOrders.order(groups, .descending) == [1, 3, 0, 4, 2], "the first group first")
        #expect(MacListOrders.order(groups, .ascending) == [2, 0, 4, 1, 3], "the last first, each in place")
        #expect(MacListOrders.order([], .ascending).isEmpty)
    }

    /// (U6) Where a shared order and its Mac-only reverse disagree about blanks: Title (and Artist, and Artists' Name)
    /// put a blank among the `#` names - first of them - while Z to A puts it last; Most Albums counts an artist
    /// Navidrome didn't count as none, while Fewest First puts them last. Year's two are both shared, and agree.
    @Test func whereASharedOrderAndItsMacReverseDisagreeAboutBlanks() {
        let albums = [IndexAlbum(id: "z", name: "Zed"), IndexAlbum(id: "blank", name: ""),
                      IndexAlbum(id: "n", name: "1999"), IndexAlbum(id: "a", name: "Abba")]
        let shelf = Shelf(albums, zone: Self.utc)
        let title = shelf.sorted(.alphabeticalByName)
        #expect(title.map { albums[$0].id } == ["a", "z", "blank", "n"], "Title: the blank first of the # names")
        let back = MacListOrders.Albums.sorted(albums, found: title, by: Self.down("album"))
        #expect(back.map { albums[$0].id } == ["n", "z", "a", "blank"], "Album, Z to A: the blank last")
        let artists = [Artist(id: "x", name: "X", albumCount: nil), Artist(id: "y", name: "Y", albumCount: 0),
                       Artist(id: "w", name: "W", albumCount: 3)]
        let most = ArtistShelf(artists).sorted(.albums)
        #expect(most.map { artists[$0].id } == ["w", "x", "y"], "Most Albums: no count as none, in place")
        let fewest = MacListOrders.Artists.sorted(artists, found: most, totals: [:], by: Self.up("albums"))
        #expect(fewest.map { artists[$0].id } == ["y", "w", "x"], "Albums, Fewest First: no count last")
    }

    @Test func artistsFactsReadTheColumnsAsTheyAreDrawn() {
        let artists = [Artist(id: "a", name: "Abba", albumCount: 2), Artist(id: "b", name: "Blur", albumCount: 5),
                       Artist(id: "c", name: "Can", albumCount: nil)]
        let totals = ["a": ArtistTotal(songs: 20, plays: 0, lastPlayed: nil),
                      "b": ArtistTotal(songs: 50, plays: 7, lastPlayed: 1_000)]
        typealias A = MacListOrders.Artists
        #expect(A.facts(artists, totals: totals, key: "plays") == [.number(nil), .number(7), .number(nil)],
                "never played (the column draws nothing) is missing")
        #expect(A.facts(artists, totals: totals, key: "songs") == [.number(20), .number(50), .number(nil)])
        #expect(A.facts(artists, totals: totals, key: "lastPlayed") == [.number(nil), .number(1_000), .number(nil)])
        let found = [0, 1, 2]
        #expect(A.sorted(artists, found: found, totals: totals, by: Self.down("plays")) == [1, 0, 2])
        #expect(A.sorted(artists, found: found, totals: totals, by: Self.up("plays")) == [1, 0, 2], "missing last")
        #expect(A.sorted(artists, found: found, totals: totals, by: Self.up("songs")) == [0, 1, 2])
        #expect(A.sorted(artists, found: [2, 1], totals: totals, by: Self.down("artist")) == [2, 1], "only those found")
    }

    // MARK: over the fixtures

    /// Every list of the Library's fixtures, every sort and every Find: the phone's drawn rows as before (the shared
    /// order, the fixture's own vectors), and each Mac-only order a reordering of exactly those rows - sorted by its
    /// column, missing last, ties in the phone's order - that leaves the phone's untouched.
    @Test func overTheLibrarysFixturesThePhonesDrawnIsUnchanged() throws {
        let fixture = try LibraryFixtures.load("shelves", as: ShelvesFixture.self)
        var checked = 0
        for list in fixture.lists {
            let shelf = Shelf(list.albums, zone: Self.utc)
            // the fixture's albums carry no song count: Songs is sorted over the same albums given counts - ties among
            // them and some missing - so its two orders are checked against values, not a column all missing
            let counted = list.albums.enumerated().map { (at: Int, album: IndexAlbum) -> IndexAlbum in
                IndexAlbum(id: album.id, name: album.name, artist: album.artist, year: album.year,
                           songCount: at % 7 == 6 ? nil : (at * 5) % 13)
            }
            for case_ in list.sorts {
                let sort = try #require(AlbumSort(rawValue: case_.sort))
                let by = try #require(AddedBy(rawValue: case_.by))
                let sorted = shelf.sorted(sort, by: by)
                #expect(sorted == case_.order, "\(list.name) \(case_.sort): the phone's order")
                for (n, typed) in list.typed.enumerated() {
                    let before = shelf.view(sort, by: by, typed: typed, sorted: sorted)
                    #expect(before.found == case_.finds[n].found, "\(list.name) \(case_.sort) \(typed): the phone's found")
                    //? (C1) and the new columns the fixtures carry: Plays, Last Played and Added, both ways
                    for mac in [Self.down("album"), Self.down("artist"), Self.down("songs"), Self.up("songs"),
                                Self.down("plays"), Self.up("lastPlayed"), Self.down("added")] {
                        let albums = mac.key == "songs" ? counted : list.albums
                        let places = MacListOrders.Albums.sorted(albums, found: before.found, by: mac)
                        #expect(places.sorted() == before.found.sorted(), "\(list.name): the same rows")
                        let facts = MacListOrders.Albums.facts(places.map { albums[$0] }, key: mac.key)
                        let rank = Dictionary(uniqueKeysWithValues: before.found.enumerated().map { ($1, $0) })
                        #expect(Self.inOrder(facts, places.map { rank[$0]! }, mac.direction), "\(list.name) \(mac)")
                        checked += 1
                    }
                    #expect(shelf.view(sort, by: by, typed: typed, sorted: sorted) == before, "the phone's untouched")
                }
            }
        }
        #expect(checked > 1000)
    }

    /// Whether `facts` (each row's, as placed) run in `direction` - words by their folded key, letters before the rest,
    /// numbers by value, the missing last - each tie in `ranks`' order (the phone's order before): checked pair by pair,
    /// apart from the comparator itself.
    static func inOrder(_ facts: [Fact], _ ranks: [Int], _ direction: MacColumns.Direction) -> Bool {
        func value(_ fact: Fact) -> (missing: Bool, other: Bool, key: FoldKey?, number: Double?) {
            switch fact {
            case .words(let words):
                let key = FoldKey(Fold.key(words))
                return (key.units.isEmpty, key.initial == Fold.otherInitial, key, nil)
            case .number(let number):
                return (number == nil, false, nil, number)
            case .group(let place):
                return (false, false, nil, Double(place))
            }
        }
        for at in facts.indices.dropLast() {
            let a = value(facts[at])
            let b = value(facts[at + 1])
            if a.missing {
                if !(b.missing && ranks[at] < ranks[at + 1]) { return false }
                continue
            }
            if b.missing { continue }
            var c = 0
            if let x = a.key, let y = b.key { c = a.other != b.other ? (a.other ? 1 : -1) : (x < y ? -1 : (y < x ? 1 : 0)) }
            if let x = a.number, let y = b.number { c = x < y ? -1 : (y < x ? 1 : 0) }
            if direction == .descending { c = -c }
            if c > 0 || (c == 0 && ranks[at] > ranks[at + 1]) { return false }
        }
        return true
    }

    @Test func overTheArtistsFixturesTheOrderIsTotalAndTiesKeepThePhonesOrder() throws {
        for each in try ArtistVectors.load().lists {
            let shelf = ArtistShelf(each.list)
            for order in ArtistOrder.allCases {
                let found = shelf.sorted(order)
                for mac in [Self.down("artist"), Self.up("albums"), Self.down("songs"), Self.down("plays"),
                            Self.up("lastPlayed")] {
                    let places = MacListOrders.Artists.sorted(each.list, found: found, totals: [:], by: mac)
                    #expect(places.sorted() == found.sorted(), "\(each.name)")
                    #expect(MacListOrders.Artists.sorted(each.list, found: found, totals: [:], by: mac) == places,
                            "\(each.name): the same order every time")
                    if mac.key == "plays" || mac.key == "songs" || mac.key == "lastPlayed" {
                        // with no totals every value is missing: the phone's order, untouched
                        #expect(places == found, "\(each.name) \(mac.key)")
                    }
                }
            }
        }
    }

    /// The discography (U2): In Your Library yours first, the rest after, each group in the page's order; its reverse
    /// the rest first. Year Oldest First the undated last.
    @Test func theDiscographysFactsOverItsFixtures() throws {
        var checked = 0
        for each in try ArtistVectors.load().joined {
            let index = each.folders.map { OwnedIndex($0) }
            let rows = ArtistJoin.rows(albums: each.held, groups: each.groups, index: index)
            for personal in [false, true] {
                let facts = MacListOrders.Discography.facts(rows, songs: [:], personal: personal, key: "inYourLibrary")
                let mine = rows.indices.filter { (at: Int) -> Bool in
                    switch rows[at] {
                    case .yours(let row): return ArtistPage.marked(row, personal: personal)
                    case .theirs(let row): return MBArtistPage.marked(row, personal: personal)
                    }
                }
                let rest = rows.indices.filter { !mine.contains($0) }
                #expect(MacListOrders.order(facts, .descending) == mine + rest, "\(each.name): yours first")
                #expect(MacListOrders.order(facts, .ascending) == rest + mine, "\(each.name): the rest first")
                checked += 1
            }
            let years = MacListOrders.Discography.facts(rows, songs: [:], personal: true, key: "year")
            let oldest = MacListOrders.order(years, .ascending)
            let dated = oldest.filter { rows[$0].year != nil }
            #expect(oldest.prefix(dated.count).allSatisfy { rows[$0].year != nil }, "\(each.name): undated last")
            // theirs have no song count: last both ways
            let songs = MacListOrders.Discography.facts(rows, songs: ["x": 1], personal: true, key: "songs")
            #expect(songs.allSatisfy { $0 == .number(nil) || $0 == .number(1) })
        }
        #expect(checked > 100)
    }

    // MARK: Downloaded and Playlists: their defaults are today's orders

    @Test func playlistsDefaultIsPlaylistRulesGroupsOwnOrder() throws {
        let vectors = try PlaylistVectors.load()
        let byId = Dictionary(vectors.playlists.map { ($0.playlist.id, $0.playlist) }, uniquingKeysWith: { first, _ in first })
        let standing = MacListOrders.Playlists.standing
        #expect(standing == Self.down("whose"))
        #expect(!vectors.groups.isEmpty)
        for one in vectors.groups {
            let groups = PlaylistRules.groups(one.ids.compactMap { byId[$0] })
            let today = groups.yours + groups.shared + groups.files
            let facts = MacListOrders.Playlists.facts(today, key: standing.key, onDevice: { _ in 2 })
            #expect(MacListOrders.order(facts, standing.direction) == Array(today.indices), "\(one.name): today's order")
            // its reverse: files, then shared, then yours - each in Navidrome's order
            let back = MacListOrders.order(facts, .ascending).map { today[$0].id }
            #expect(back == (groups.files + groups.shared + groups.yours).map(\.id), "\(one.name): reversed by group")
        }
    }

    @Test func playlistsFactsAndCodec() {
        let lists = [Playlist(id: "a", name: "Zz", songCount: 3, duration: 0, changed: ""),
                     Playlist(id: "b", name: "aa", songCount: 9, duration: 600, changed: "2026-11-01T10:00:00Z"),
                     Playlist(id: "c", name: "", songCount: 0, duration: 60, changed: "2026-12-01T10:00:00Z")]
        typealias P = MacListOrders.Playlists
        #expect(P.facts(lists, key: "length", onDevice: { _ in 2 }) == [.number(nil), .number(600), .number(60)],
                "no length drawn is missing")
        #expect(MacListOrders.order(P.facts(lists, key: "changed", onDevice: { _ in 2 }), .descending) == [2, 1, 0])
        #expect(MacListOrders.order(P.facts(lists, key: "changed", onDevice: { _ in 2 }), .ascending) == [1, 2, 0])
        #expect(MacListOrders.order(P.facts(lists, key: "playlist", onDevice: { _ in 2 }), .ascending) == [1, 0, 2])
        #expect(MacListOrders.order(P.facts(lists, key: "songs", onDevice: { _ in 2 }), .descending) == [1, 0, 2])
        let onDevice = ["a": 1, "b": 2, "c": 0]
        #expect(MacListOrders.order(P.facts(lists, key: "onDevice", onDevice: { onDevice[$0]! }), .descending) == [2, 0, 1])
        #expect(P.onDevice(.downloaded(checking: false)) == 0 && P.onDevice(.partial(here: 1, of: 3)) == 1)
        #expect(P.onDevice(AlbumDownload.none) == 2 && P.onDevice(nil) == 2)
        // the kept value: its own, else today's
        #expect(P.order("") == P.standing && P.order("whose:sideways") == P.standing && P.order("size:ascending") == P.standing)
        #expect(P.order(MacListOrders.written(Self.up("changed"))) == Self.up("changed"))
        #expect(P.order("onDevice:descending") == Self.down("onDevice"))
    }

    @Test func downloadedEachTabKeepsItsOwnOrderDefaultingToTodays() {
        typealias D = MacListOrders.Downloaded
        #expect(D.standing == Self.down("here"))
        #expect(D.kinds(.albums).keys.sorted() == ["artist", "here", "name", "size", "songs"])
        #expect(D.kinds(.playlists).keys.sorted() == ["here", "name", "size", "songs"], "no Artist on Playlists")
        // every titled column of each tab sorts - MacDownloaded.columns' own
        for tab in MacDownloaded.Tab.allCases {
            #expect(Set(D.kinds(tab).keys) == Set(MacDownloaded.columns(tab).map(\.rawValue)), "\(tab)")
        }
        #expect(Set(MacListOrders.Playlists.kinds(device: .mac).keys)
                == Set(MacAlbumFacts.PlaylistColumn.allCases.map(\.rawValue)))
        #expect(D.order("", tab: .albums) == D.standing && D.order("not json", tab: .playlists) == D.standing)
        let one = D.written("", tab: .albums, Self.up("size"))
        #expect(D.order(one, tab: .albums) == Self.up("size") && D.order(one, tab: .playlists) == D.standing)
        let both = D.written(one, tab: .playlists, Self.down("name"))
        #expect(D.order(both, tab: .albums) == Self.up("size") && D.order(both, tab: .playlists) == Self.down("name"))
        // a column the tab hasn't is the default; a tab nobody knows is dropped as the value is written again
        #expect(D.order(D.written("", tab: .playlists, Self.up("artist")), tab: .playlists) == D.standing)
        #expect(!D.written("{\"gone\":\"name:ascending\"}", tab: .albums, Self.up("name")).contains("gone"))
        // today's order - coming, then didn't come, then here (largest first) - is the default's, untouched
        let today: [Fact] = [.group(D.Group.coming.rawValue), .group(D.Group.coming.rawValue), .group(D.Group.failed.rawValue),
                             .group(D.Group.here.rawValue), .group(D.Group.here.rawValue), .group(D.Group.here.rawValue)]
        #expect(MacListOrders.order(today, D.standing.direction) == [0, 1, 2, 3, 4, 5])
        #expect(MacListOrders.order(today, .ascending) == [3, 4, 5, 2, 0, 1], "Here First, each group as it was")
    }

    // MARK: kept between draws

    @Test func theSortedRowsAreMadeOncePerAnswerAndOrder() {
        let kept = MacListOrders.Kept<Sorted, [Int]>()
        var made = 0
        let make = { () -> [Int] in
            made += 1
            return [made]
        }
        #expect(kept.value(Self.down("songs"), make: make) == [1])
        #expect(kept.value(Self.down("songs"), make: make) == [1], "drawn again: nothing made")
        #expect(kept.value(Self.down("songs"), make: make) == [1])
        #expect(kept.sorts == 1 && made == 1)
        #expect(kept.value(Self.up("songs"), make: make) == [2], "a new order")
        #expect(kept.sorts == 2)
    }

    // MARK: its review

    /// (Finding 2) The traced case: Most Played stored on the device, an artist with no plays - so Newest First shown -
    /// and Year clicked twice. The first click is this Mac's Year, Oldest First; the second lands back on Newest First,
    /// which clears it and chooses nothing: Most Played is still stored, and the list reads Newest First.
    @Test func aHeaderClickNeverRewritesAChoiceMadeElsewhere() {
        typealias D = MacListOrders.Discography
        var stored = AlbumOrder.played
        var macOrder = ""
        // no plays: Most Played isn't offered, so the page shows Newest First whatever is stored
        func shown() -> AlbumOrder { .newest }
        func header(_ key: String) {
            guard let applied = D.click(key, shown: shown(), mac: D.mac(macOrder)) else { return }
            macOrder = applied.macOrder
            if let order = applied.choose { stored = order }
        }
        header("year")
        #expect(macOrder == "year:ascending" && stored == .played, "Year, Oldest First: this Mac's")
        header("year")
        #expect(macOrder == "" && D.mac(macOrder) == nil, "the Mac-only order cleared")
        #expect(stored == .played, "Most Played still stored")
        #expect(shown() == .newest && D.arrow(shown()) == Self.down("year"), "the list reads Newest First")
        // a click landing on an order other than the one shown still chooses it, as the pop-up does
        #expect(D.click("year", shown: .played, mac: nil) == D.Click(macOrder: "", choose: .newest))
        #expect(D.click("songs", shown: .played, mac: nil) == D.Click(macOrder: "songs:descending", choose: nil))
        #expect(D.click("actions", shown: .newest, mac: nil) == nil)
    }

    /// (Finding 3b) The status bar's words for an order nothing else names - one of each list's.
    @Test func anOrderOutOfSightIsNamedInTheStatusBar() {
        #expect(MacListOrders.sortedBy("Size", .size, .descending) == "Sorted by Size, largest first")
        #expect(MacListOrders.sortedBy(ArtistPageFacts.Words.inYourLibrary,
                                       MacListOrders.Discography.kinds["inYourLibrary"]!, .ascending)
                == "Sorted by In Your Library, yours last")
        #expect(MacListOrders.sortedBy("Changed", .date, .ascending) == "Sorted by Changed, oldest first")
        #expect(MacListOrders.sortedBy("Artist", .text, .descending) == "Sorted by Artist, Z to A")
        #expect(MacListOrders.sortedBy("On this Mac", MacListOrders.Downloaded.here, .ascending)
                == "Sorted by On This Mac, here first")
        let onDevice = MacListOrders.Playlists.kinds(device: .mac)["onDevice"]!
        #expect(MacListOrders.sortedBy("On this Mac", onDevice, .descending) == "Sorted by On This Mac, on this Mac first")
        #expect(MacListOrders.sortedBy("Length", .length, .ascending) == "Sorted by Length, shortest first")

        // when: not the default, its column not drawn, no pop-up drawn naming it - the hidden columns asked only then
        var asked = 0
        func hidden(_ keys: Set<String>) -> () -> Set<String> { { asked += 1; return keys } }
        let kinds = MacListOrders.Downloaded.kinds(.albums)
        let standing = MacListOrders.Downloaded.standing
        let title = { (key: String) -> String in key == "size" ? "Size" : key }
        #expect(MacListOrders.unseen(Self.down("size"), standing: standing, popUp: false, kinds: kinds,
                                     hidden: hidden(["size"]), title: title) == "Sorted by Size, largest first")
        #expect(MacListOrders.unseen(Self.down("size"), standing: standing, popUp: false, kinds: kinds,
                                     hidden: hidden(["artist"]), title: title) == nil, "drawn: the arrow names it")
        #expect(asked == 2)
        #expect(MacListOrders.unseen(standing, standing: standing, popUp: false, kinds: kinds,
                                     hidden: hidden(["here"]), title: title) == nil, "the default: named nowhere")
        #expect(MacListOrders.unseen(nil, standing: nil, popUp: false, kinds: kinds,
                                     hidden: hidden(["here"]), title: title) == nil, "no order")
        #expect(MacListOrders.unseen(Self.up("year"), standing: nil, popUp: true, kinds: MacListOrders.Discography.kinds,
                                     hidden: hidden(["year"]), title: title) == nil, "the pop-up's face names it")
        #expect(asked == 2, "a list in its default order, or with its pop-up drawn, never asks what's hidden")
        #expect(MacListOrders.unseen(Self.up("year"), standing: nil, popUp: false, kinds: MacListOrders.Discography.kinds,
                                     hidden: hidden(["year"]), title: { _ in "Year" }) == "Sorted by Year, oldest first")
    }
}
