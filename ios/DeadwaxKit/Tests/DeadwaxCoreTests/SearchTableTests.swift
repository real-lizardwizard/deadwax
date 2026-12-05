import Foundation
import Testing
@testable import DeadwaxCore

/// The redesign's slice R7 (notes/ios.md "The redesign, slice R7: Search, Get and Sources (2026-11-25)"): the Mac's
/// Search table - its columns at the widths the review fits (1280's page 1060, 880's 660, beside the panel 589), what a
/// row says in them, its buttons and the status bar's counts - and the Get page's and Sources' words.
@Suite struct SearchTableTests {
    static let held = OwnedIndex([OwnedAlbum(path: "P/Third", artist: "Portishead", album: "Third",
                                             releaseGroupMbid: SearchAlbumsTests.third.id)])
    static let marks = SearchMarks(personal: false, index: held)
    static let unanswered = SearchMarks(personal: false, index: nil)

    // MARK: the columns

    @Test func everyColumnAtAWindowAsItFirstOpens() {
        let shown = SearchTable.columns(1060)
        #expect(shown == SearchTable.Column.allCases)
        #expect(shown.map(SearchTable.title) == ["Name", "Kind", "Artist", "Year", "In your library", ""])
        let widths = SearchTable.widths(shown, 1060)
        #expect(widths == [336, 100, 190, 64, 200, 170])
        #expect(widths.reduce(0, +) == 1060, "nothing scrolls sideways at 1280")
    }

    @Test func theYearThenTheKindThenTheArtistGiveWay() {
        #expect(SearchTable.columns(884) == SearchTable.Column.allCases)
        #expect(SearchTable.columns(883) == [.name, .kind, .artist, .place, .actions])
        #expect(SearchTable.columns(820) == [.name, .kind, .artist, .place, .actions])
        #expect(SearchTable.columns(819) == [.name, .artist, .place, .actions])
        #expect(SearchTable.columns(719) == [.name, .place, .actions])
        // 880's page, and the page beside the side panel at 1280: the name, the place and the buttons, none scrolling
        for page in [660.0, 589] {
            let shown = SearchTable.columns(page)
            #expect(shown == [.name, .place, .actions])
            #expect(SearchTable.tableWidth(shown, page) == page)
            #expect(SearchTable.widths(shown, page).first! >= SearchTable.nameLeast)
        }
        // narrower than even those: the table keeps the name's least and scrolls
        #expect(SearchTable.tableWidth([.name, .place, .actions], 400) == 530)
    }

    @Test func theNamesLeastGrowsWithTheRowsCover() {
        #expect(SearchTable.nameLeast(.small) == 160)
        #expect(SearchTable.nameLeast(.large) == 160 + MacRowSize.large.requestCoverGrowth)
        // a larger row gives up the year sooner
        #expect(SearchTable.columns(884, size: .small) == SearchTable.Column.allCases)
        #expect(SearchTable.columns(884, size: .large) != SearchTable.Column.allCases)
    }

    // MARK: the columns as this Mac keeps them (U6c-2)

    /// (U6c-2 - notes/ios.md "Search's columns (U6c-2)") The columns as the shared list's rules see them: keyed by their
    /// case's name, every one but the buttons sizeable, the name the list's name - never hidden - and each rule between
    /// two of the five dragging, the one before the buttons not.
    @Test func theColumnsAsTheSharedRulesSeeThem() {
        let rules = SearchTable.Column.allCases.map(SearchTable.rule)
        #expect(rules.map(\.key) == ["name", "kind", "artist", "year", "place", "actions"])
        #expect(rules.map(\.sizeable) == [true, true, true, true, true, false])
        #expect(MacColumns.name(rules) == 0)
        #expect(MacColumns.hideable(rules) == [1, 2, 3, 4], "Kind, Artist, Year and In your library hide - never Name")
        #expect(MacColumns.drags(rules) == [true, true, true, true, false])
        #expect(rules.map(\.width) == SearchTable.Column.allCases.map(SearchTable.width))
    }

    /// (U6c-2) Nothing kept: the year, the kind and the artist give way exactly where they did - at every page width
    /// and every row size - and the shared fit lays them over the very width and widths the table drew before it.
    @Test func withNothingKeptTheColumnsGiveWayAndAreLaidAsBefore() {
        let nothing = MacColumns.Kept()
        for size in MacRowSize.allCases {
            for page in stride(from: 300.0, through: 1400, by: 1) {
                var before = SearchTable.Column.allCases
                for column in SearchTable.givenUp
                where SearchTable.fixed(before) + SearchTable.nameLeast(size) > page {
                    before.removeAll { $0 == column }
                }
                let shown = SearchTable.columns(page, size: size)
                #expect(shown == before)
                #expect(SearchTable.handed(page, size: size, kept: nothing) == before)
                // MacColumnHeader's fit, as the table asks it: `scrollsAtLeast`, the request cover's growth
                let rules = shown.map(SearchTable.rule)
                let grow = size.requestCoverGrowth
                let laid = max(page, MacColumns.leastTotal(rules, kept: nothing, grow: grow))
                #expect(laid == SearchTable.tableWidth(shown, page, size: size))
                #expect(MacColumns.widths(rules, kept: nothing, total: laid, grow: grow)
                        == SearchTable.widths(shown, page, size: size))
            }
        }
    }

    /// (U6c-2, App Design's answer 12) A column hidden stays hidden however wide the page - handed to the header still,
    /// which hides it and offers it back - and the name and the buttons never hide, whatever was kept.
    @Test func aHiddenColumnStaysHiddenAndIsHandedOn() {
        let hidden = MacColumns.Kept(hidden: ["kind", "place"])
        #expect(SearchTable.columns(2000, kept: hidden) == [.name, .artist, .year, .actions])
        #expect(SearchTable.handed(2000, kept: hidden) == SearchTable.Column.allCases)
        // its room given up: the year stays at a page that gave it up with Kind shown (883)
        #expect(SearchTable.columns(883, kept: MacColumns.Kept(hidden: ["kind"]))
                == [.name, .artist, .year, .place, .actions])
        let never = MacColumns.Kept(hidden: ["name", "actions"])
        #expect(SearchTable.columns(2000, kept: never) == SearchTable.Column.allCases)
    }

    /// (U6c-2, answer 12) The give-way on kept widths: a column widened gives up the next sooner, one narrowed later -
    /// and one given up for room comes back once there's room, never handed on while it's away (not hidden: View >
    /// Columns doesn't name it).
    @Test func theColumnsGiveWayAtTheirKeptWidthsAndComeBack() {
        let wide = MacColumns.Kept(points: ["artist": 300])
        // 100 + 300 + 64 + 200 + 170 and the name's 160: 994
        #expect(SearchTable.columns(994, kept: wide) == SearchTable.Column.allCases)
        #expect(SearchTable.columns(993, kept: wide) == [.name, .kind, .artist, .place, .actions])
        #expect(SearchTable.columns(884, kept: wide) == [.name, .artist, .place, .actions])
        #expect(SearchTable.handed(884, kept: wide) == [.name, .artist, .place, .actions])
        // narrowed to its least (190 x 0.6): everything still at 883, where nothing kept gave up the year
        let narrow = MacColumns.Kept(points: ["artist": 114])
        #expect(SearchTable.columns(883, kept: narrow) == SearchTable.Column.allCases)
        // a name held where a drag let it go on a table scrolling counts at that width: the year gives way for it
        let held = MacColumns.Kept(points: ["name": 400])
        #expect(SearchTable.columns(1124, kept: held) == SearchTable.Column.allCases)
        #expect(SearchTable.columns(1060, kept: held) == [.name, .kind, .artist, .place, .actions])
        // past the three: the name, the place and the buttons at their kept widths, the table scrolling sideways
        #expect(SearchTable.columns(400, kept: wide) == [.name, .place, .actions])
    }

    // MARK: a name held while the table scrolls (U6c-2's fix round)

    /// The table as MacColumnHeader's fit lays it for Search: the columns shown, the width it's laid over
    /// (`scrollsAtLeast`) and their widths.
    private struct Laid: Equatable {
        let shown: [SearchTable.Column]
        let laid: Double
        let widths: [Double]
    }

    /// The table laid at a page, at Small (no cover's growth), as MacColumnHeader's fit lays it for Search.
    private static func fit(_ page: Double, _ kept: MacColumns.Kept) -> Laid {
        let shown = SearchTable.columns(page, size: .small, kept: kept)
        let rules = shown.map(SearchTable.rule)
        let laid = max(page, MacColumns.leastTotal(rules, kept: kept, grow: 0))
        return Laid(shown: shown, laid: laid, widths: MacColumns.widths(rules, kept: kept, total: laid, grow: 0))
    }

    /// A drag of the rule after drawn column `rule`, `by` points, let go: what the table keeps, as MacColumnHeader's
    /// `dragged` keeps it - the name held only on a table scrolling as it's let go (`holdsName: scrollsAtLeast`,
    /// `scrolling: fit.scrolls`).
    private static func letGo(_ page: Double, _ kept: MacColumns.Kept, rule: Int,
                              by delta: Double) -> MacColumns.Kept {
        let laid = fit(page, kept)
        let rules = laid.shown.map(SearchTable.rule)
        let now = MacColumns.dragged(laid.widths, rule: rule, by: delta, leasts: MacColumns.leasts(rules, grow: 0),
                                     mosts: MacColumns.mosts(rules))
        return MacColumns.keeping(now, rule: rule, of: rules, into: kept, holdsName: true,
                                  scrolling: laid.laid > page)
    }

    /// (U6c-2's fix round - notes/ios.md "Search's columns (U6c-2)", "Its fix round"; App Design's ruling of 5 Dec,
    /// after the builder's numbers) Case 2: a name held while the table scrolls counts at its held width in the
    /// give-way, so a wider window gives up the year for it - chosen: the buttons never go off the page's edge for a
    /// hold - until a drag beside it on a page not scrolling lets it go. And case 1, the review's own steps, which
    /// don't reproduce: the 80 Name takes comes out of In your library, so the least is 884 as before.
    @Test func aNameHeldWhileTheTableScrollsGivesUpTheYearOnAWiderWindowUntilLetGo() {
        // case 1: from nothing kept, on a page of 500 (the table scrolling at its least, 530), Name | In your library
        // dragged 80 to the right: Name held at 240, In your library 120 - every column still shows at 960
        #expect(Self.fit(500, MacColumns.Kept())
                == Laid(shown: [.name, .place, .actions], laid: 530, widths: [160, 200, 170]))
        let review = Self.letGo(500, MacColumns.Kept(), rule: 0, by: 80)
        #expect(review.points == ["name": 240, "place": 120])
        #expect(Self.fit(960, review)
                == Laid(shown: SearchTable.Column.allCases, laid: 960, widths: [316, 100, 190, 64, 120, 170]))
        // case 2: at 880 (its page 660, not scrolling), Name | In your library dragged 80 to the left - In your library
        // kept at 280, Name not held
        #expect(Self.fit(660, MacColumns.Kept())
                == Laid(shown: [.name, .place, .actions], laid: 660, widths: [290, 200, 170]))
        let wider = Self.letGo(660, MacColumns.Kept(), rule: 0, by: -80)
        #expect(wider.points == ["place": 280])
        // beside the side panel at 1280 (its page 589) the table scrolls (160 + 280 + 170 = 610): the same line dragged
        // 80 to the right holds Name at 240, In your library back at 200
        #expect(Self.fit(589, wider) == Laid(shown: [.name, .place, .actions], laid: 610, widths: [160, 280, 170]))
        let held = Self.letGo(589, wider, rule: 0, by: 80)
        #expect(held.points == ["name": 240, "place": 200])
        // the panel closed at 1180 (its page 960): 240 + 724 = 964, so the year gives way - no scroll, the buttons on
        // the page - where nothing held gave it up only under 884; at 964 every column, the table its page's width
        #expect(Self.fit(960, held)
                == Laid(shown: [.name, .kind, .artist, .place, .actions], laid: 960, widths: [300, 100, 190, 200, 170]))
        #expect(Self.fit(964, held)
                == Laid(shown: SearchTable.Column.allCases, laid: 964, widths: [240, 100, 190, 64, 200, 170]))
        #expect(SearchTable.handed(960, size: .small, kept: held) == [.name, .kind, .artist, .place, .actions])
        // let go: a drag of the line beside Name on that page, which isn't scrolling, keeps no hold - the year back
        let unheld = Self.letGo(960, held, rule: 0, by: -10)
        #expect(unheld.points["name"] == nil && unheld.points["kind"] == 110)
        #expect(Self.fit(960, unheld).shown == SearchTable.Column.allCases)
        // and Reset Columns
        #expect(Self.fit(960, MacColumns.Kept()).shown == SearchTable.Column.allCases)
    }

    /// (U6c-2's fix round, App Design's ruling of 5 Dec) Case 4 at 1280, the largest hold: In your library kept at
    /// its most (500, dragged with Kind, Artist and Year hidden), shown again, and Name dragged as far right as it goes
    /// beside the side panel - held at 540. With the panel closed at 1280 (its page 1060) the year and the kind give
    /// way and the table fits its page, the buttons on it - where counting Name at its least instead (the rule ruled
    /// and withdrawn) would show every column over 1184, the buttons 124 of their 170 past the page's edge.
    @Test func theLargestHoldAt1280GivesUpTheYearAndTheKindAndKeepsTheButtonsOnThePage() {
        let hidden = MacColumns.Kept(hidden: ["kind", "artist", "year"])
        #expect(Self.fit(1060, hidden) == Laid(shown: [.name, .place, .actions], laid: 1060, widths: [690, 200, 170]))
        var widest = Self.letGo(1060, hidden, rule: 0, by: -300)
        #expect(widest.points == ["place": 500])
        widest.hidden = []
        // beside the panel (589) the three give way and the table scrolls: 160 + 500 + 170 = 830
        #expect(Self.fit(589, widest) == Laid(shown: [.name, .place, .actions], laid: 830, widths: [160, 500, 170]))
        let held = Self.letGo(589, widest, rule: 0, by: 380)
        #expect(held.points == ["name": 540, "place": 120])
        // the panel closed at 1280: 540 + 644 = 1184 is past 1060 - the year, then the kind, give way; 1020 fits
        #expect(Self.fit(1060, held)
                == Laid(shown: [.name, .artist, .place, .actions], laid: 1060, widths: [580, 190, 120, 170]))
        #expect(Self.fit(1060, held).widths.reduce(0, +) == 1060, "the buttons on the page, nothing scrolling")
        // what the withdrawn rule would have laid: every column over Name's least fits (804), laid over the hold
        let every = SearchTable.Column.allCases.map(SearchTable.rule)
        var atLeast = held
        atLeast.points["name"] = nil
        #expect(MacColumns.leastTotal(every, kept: atLeast, grow: 0) == 804)
        #expect(MacColumns.leastTotal(every, kept: held, grow: 0) == 1184)
        // from a page of 1184 (a window about 1404 wide) every column shows, the hold and all
        #expect(Self.fit(1184, held).shown == SearchTable.Column.allCases)
        #expect(Self.fit(1183, held).shown == [.name, .kind, .artist, .place, .actions])
    }

    // MARK: a row's cells

    @Test func aRowSaysItsKindArtistYearAndPlace() {
        let artist = SearchTable.cells(.artist(SearchAlbumsTests.portishead), Self.marks)
        #expect(artist.kind == "Artist" && artist.artist == "" && artist.year == "")
        #expect(artist.place == "3 albums in your library" && artist.held)
        let album = SearchTable.cells(.album(SearchAlbumsTests.dummy), Self.marks)
        #expect(album == SearchTable.Cells(kind: "Album", artist: "Portishead", year: "1994", place: "in your library",
                                           held: true))
        let song = SearchTable.cells(.song(SearchAlbumsTests.roads), Self.marks)
        #expect(song.kind == "Song" && song.artist == "Portishead" && song.held)
        // MusicBrainz's: held by the index, or said not to be once the library has answered - nothing before it has
        let third = SearchTable.cells(.group(SearchAlbumsTests.third), Self.marks)
        #expect(third == SearchTable.Cells(kind: "Album", artist: "Portishead", year: "2008", place: "in your library",
                                           held: true))
        let live = SearchTable.cells(.group(SearchAlbumsTests.roseland), Self.marks)
        #expect(live.kind == "Live album" && live.year == "1998" && live.place == "not in your library" && !live.held)
        #expect(SearchTable.cells(.group(SearchAlbumsTests.roseland), Self.unanswered).place == "")
        let match = MBArtistMatch(mbid: "m", name: "Portishead", disambiguation: "UK trip hop band", country: "GB",
                                  type: "Group", matchedAs: "")
        let mb = SearchTable.cells(.mbArtist(match), Self.marks)
        #expect(mb.kind == "Artist" && mb.place == "" && !mb.held && mb.about == match.line)
    }

    // MARK: a row's buttons

    @Test func aRowsButtonsAreWhatItCanDoItsMainOneFirst() {
        let roads = SearchRow.song(SearchAlbumsTests.roads)
        #expect(SearchTable.actions(roads, plays: true, held: true) == [.play, .open])
        #expect(SearchTable.actions(roads, plays: false, held: true) == [.open])
        #expect(SearchTable.actions(roads, plays: false, held: true, opens: false) == [])
        #expect(SearchTable.actions(.artist(SearchAlbumsTests.portishead), plays: true, held: true) == [.open])
        #expect(SearchTable.actions(.album(SearchAlbumsTests.dummy), plays: true, held: true) == [.open],
                "no album Play: its songs aren't in hand")
        #expect(SearchTable.actions(.group(SearchAlbumsTests.third), plays: false, held: true) == [.open])
        #expect(SearchTable.actions(.group(SearchAlbumsTests.roseland), plays: false, held: false) == [.get])
        #expect(SearchTable.Action.allCases.map(\.words) == ["Play", "Open", "Get"])
        #expect(SearchTable.Action.get.spoken("Roseland NYC Live") == "Get Roseland NYC Live")
        #expect(SearchTable.Action.play.spoken("") == "Play")
    }

    // MARK: the status bar and the toolbar

    @Test func theStatusCountsTheRowsDrawnAndThoseHeld() {
        let rows: [SearchRow] = [.artist(SearchAlbumsTests.portishead), .album(SearchAlbumsTests.dummy),
                                 .group(SearchAlbumsTests.third), .group(SearchAlbumsTests.roseland),
                                 .song(SearchAlbumsTests.roads)]
        #expect(SearchTable.status(rows, Self.marks) == ["1 artist", "3 albums", "1 song", "4 in your library"])
        #expect(SearchTable.status([], Self.marks) == [])
        #expect(SearchTable.status([.group(SearchAlbumsTests.roseland)], Self.marks) == ["1 album"])
    }

    @Test func theTablesLinesAreInTheOrderDrawn() {
        let artist = SearchRow.artist(SearchAlbumsTests.portishead)
        let dummy = SearchRow.album(SearchAlbumsTests.dummy)
        let third = SearchRow.group(SearchAlbumsTests.third)
        let drawn = SearchList.Drawn(text: "portishead", top: [artist, dummy],
                                     sections: [.init(kind: .artists, rows: [artist]),
                                                .init(kind: .albums, rows: [dummy, third, dummy])],
                                     failed: false, counts: [:])
        // Top results' lines apart from the same rows again in their sections; a row drawn twice in one, once
        #expect(SearchTable.order(drawn, online: true)
                == ["top|artist:ar-p", "top|album:nd-dummy", "artist:ar-p", "album:nd-dummy", third.key])
        // MusicBrainz's left out while deadwax can't be reached, as the list leaves them out
        #expect(SearchTable.order(drawn, online: false)
                == ["top|artist:ar-p", "top|album:nd-dummy", "artist:ar-p", "album:nd-dummy"])
        #expect(SearchTable.lineID(third, top: true) == "top|" + third.key)
        // (U6a) type to select's names: each line's row's title, in the very order of its line - online or not
        for online in [true, false] {
            let names = SearchTable.names(drawn, online: online)
            #expect(names.count == SearchTable.order(drawn, online: online).count)
            #expect(names == [artist, dummy, artist, dummy, third].prefix(names.count).map(\.title), "\(online)")
        }
    }

    @Test func theToolbarsHeadingAndWayToRequests() {
        #expect(SearchTable.heading("portishead ") == "Results for \u{201C}portishead\u{201D}")
        #expect(SearchTable.heading("  ") == "Search")
        #expect(SearchTable.byHand == "Search Soulseek by hand\u{2026}")
    }

    // MARK: the Get page

    @Test func theGetPagesLines() {
        #expect(GetPageWords.pressings(7) == "7 pressings" && GetPageWords.pressings(1) == "1 pressing")
        #expect(GetPageWords.factsLine("Official \u{00B7} Cat. no. 539 189-2", pressings: 7)
                == "Official \u{00B7} Cat. no. 539 189-2 \u{00B7} 7 pressings")
        #expect(GetPageWords.factsLine("Official", pressings: 1) == "Official")
        #expect(GetPageWords.factsLine("", pressings: 3) == "3 pressings")
        func track(_ length: String) -> PressingTrack {
            PressingTrack(key: length, heading: nil, number: "1", title: "t", length: length, mark: nil)
        }
        #expect(GetPageWords.songsLine([track("4:38"), track("3:59"), track("4:18")]) == "3 songs \u{00B7} 13 min")
        #expect(GetPageWords.songsLine([track("4:38"), track("")]) == "2 songs", "a length missing: no total")
        #expect(GetPageWords.songsLine([track("0:20")]) == "1 song \u{00B7} 1 min")
        #expect(GetPageWords.songsLine([track("1:02:00"), track("10:00")]) == "2 songs \u{00B7} 1 hr 12 min")
        #expect(GetPageWords.songsLine([]) == "")
        #expect(GetPageWords.seconds("4:x8") == nil && GetPageWords.seconds("438") == nil)
        #expect(GetPageWords.minutes(3600) == "1 hr")
        #expect(GetPageWords.status([track("4:38")], pressing: "CD \u{00B7} 1997") == ["1 song \u{00B7} 5 min", "CD \u{00B7} 1997"])
        #expect(GetPageWords.status([], pressing: "") == [])
        // the Mac's third column: a mark's note, else the same - where there is a usual tracklist to say it against
        let bonus = PressingTrack.Mark(kind: .bonus, chip: "Bonus", note: "Only on this pressing")
        #expect(GetPageWords.against(bonus, compared: true) == "Only on this pressing")
        #expect(GetPageWords.against(nil, compared: true) == "the same")
        #expect(GetPageWords.against(nil, compared: false) == "")
    }

    @Test func sourcesWords() {
        #expect(SourcesLook.close == "Close" && SourcesLook.found(14) == "14 found" && SourcesLook.sort == "Sort")
        // (R7's review) the filters hiding some: how many of them are shown - the foot's two numbers
        #expect(SourcesLook.found(14, shown: 14) == "14 found")
        #expect(SourcesLook.found(14, shown: 3) == "3 of 14")
        #expect(SourcesLook.found(14, shown: 13) == "13 of 14", "one hidden")
        #expect(SourcesLook.found(14, shown: 0) == "0 of 14", "none through the filters")
        #expect(SourcesLook.found(1, shown: 1) == "1 found")
        let folders = (0..<14).map { (at: Int) -> Candidate in Candidate(username: "p\(at)", score: 0.9) }
        let answer = FindCandidatesAnswer(query: "Portishead Third", candidates: folders)
        #expect(Sources.searchedLine(answer, shown: 3).contains("14 sources, 3 match your filters"))
    }

    /// (R7's review) Sample rate ▾ beside the sort: the web panel's floors, in its words, laid on the chips' filters.
    @Test func theSampleRateFloor() {
        #expect(SourcesLook.sampleRates.map(\.value) == [0, 44100, 48000, 88200, 96000])
        #expect(SourcesLook.sampleRates.map(\.chip) == ["Sample rate", "44.1 kHz+", "48 kHz+", "88.2 kHz+", "96 kHz+"])
        #expect(SourcesLook.sampleRates.map(\.label)
                == ["Any sample rate", "44.1 kHz or more", "48 kHz or more", "88.2 kHz or more", "96 kHz or more"])
        #expect(SourcesLook.sampleRate(48000).chip == "48 kHz+" && SourcesLook.sampleRate(12345).value == 0)
        // laid on what the chips ask, nothing else changed
        var chips = SourceFilters.none
        chips.lossless = true
        var expected = GetSettings.candidateFilters(chips)
        expected.quality.minSampleRate = 96000
        #expect(SourcesLook.filters(chips, minSampleRate: 96000) == expected)
        #expect(SourcesLook.filters(chips, minSampleRate: 0) == GetSettings.candidateFilters(chips))
        // a folder judged by its WORST file, and one reporting none never passes a floor
        let mixed = Candidate(username: "a", score: 0.9, sampleRates: [96000, 44100])
        let hiRes = Candidate(username: "b", score: 0.9, sampleRates: [96000, 96000])
        let silent = Candidate(username: "c", score: 0.9)
        let floor = SourcesLook.filters(.none, minSampleRate: 96000)
        #expect(!Sources.passes(mixed, floor) && Sources.passes(hiRes, floor) && !Sources.passes(silent, floor))
        #expect(Sources.passes(silent, SourcesLook.filters(.none, minSampleRate: 0)))
        // the floor is one more filter on: Clear filters shows for it alone
        #expect(SourcesLook.pressed(.none, minSampleRate: 0) == 0)
        #expect(SourcesLook.pressed(.none, minSampleRate: 48000) == 1)
        #expect(SourcesLook.pressed(chips, minSampleRate: 48000) == 2)
    }

    /// (R7's review) The Mac's foot: the drawing's words while every speed shown is the peer's own average.
    @Test func theSpeedsNoteSaysWhatTheSpeedsAre() {
        let own = Candidate(username: "a", score: 0.9, uploadSpeed: 1_000_000)
        let measured = Candidate(username: "b", score: 0.9, uploadSpeed: 1_000_000, measuredSpeed: 500_000)
        #expect(SourcesLook.speeds([own]) == "Speeds are each peer's own average.")
        #expect(SourcesLook.speeds([own, measured]) == "Speeds are what you got from a peer before, else its own average.")
        #expect(SourcesLook.speeds([]) == SourcesLook.speedsOwn)
    }

    /// (R7's review) The table's stripes: every other row, starting again only under a heading - a kind view's runs
    /// one run.
    @Test func theStripesRunOnUnderEachHeading() {
        let artist = SearchRow.artist(SearchAlbumsTests.portishead)
        let dummy = SearchRow.album(SearchAlbumsTests.dummy)
        let third = SearchRow.group(SearchAlbumsTests.third)
        let drawn = SearchList.Drawn(text: "portishead", top: [artist, dummy],
                                     sections: [.init(kind: .artists, rows: [artist]),
                                                .init(kind: .albums, rows: [dummy, third])],
                                     failed: false, counts: [:])
        // Top results' second; the Artists' one unstriped, starting again; the Albums' second
        #expect(SearchTable.striped(drawn, online: true) == ["top|album:nd-dummy", third.key])
        #expect(SearchTable.striped(drawn, online: false) == ["top|album:nd-dummy"])
    }
}
