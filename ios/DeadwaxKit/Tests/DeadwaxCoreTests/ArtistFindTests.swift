import Foundation
import Testing
@testable import DeadwaxCore

/// (A4a) The artist page's own search (ArtistFind) against the web's own answers - artist-vectors.json's `find`, written
/// by ios/scripts/export-artist-vectors.cjs from lib/artistPage.ts and lib/searchQuery.ts - and its halves, its reading
/// and the session's keeping of it (notes/ios.md "The artist's own search, A4a (9 Dec)").
enum ArtistFindVectors {
    struct File: Decodable { let find: Find }
    struct Find: Decodable {
        let titleWords: [Words]
        let holds: [Holds]
        let called: [Called]
        let places: [Place]
        let inPlace: [InPlace]
        let songs: [Song]
        let by: [By]
        let queries: [Query]
        let words: Said
    }
    struct Words: Decodable { let text: String?; let words: [String] }
    struct Holds: Decodable { let title: String?; let typed: [String]; let holds: Bool }
    struct Called: Decodable { let text: String; let keys: [String] }
    struct Place: Decodable { let key: String; let albumId: String?; let place: String }
    struct InPlace: Decodable { let text: String?; let drawn: [String]; let keys: [String] }
    struct Artist: Decodable { let id: String?; let name: String? }
    struct By: Decodable { let artist: Artist; let ids: [String] }
    struct Query: Decodable { let mbid: String?; let text: String; let entered: Bool; let query: String? }
    struct Said: Decodable {
        struct Label: Decodable { let name: String?; let label: String }
        struct Personal: Decodable { let personal: Bool; let text: String }
        struct Known: Decodable { let known: Bool; let personal: Bool; let text: String }
        struct Cut: Decodable { let albums: Bool; let singles: Bool; let text: String }
        let placeholder: String
        let labels: [Label]
        let onlyHeld: [Personal]
        let noAlbums, noSongs: [Known]
        let onNoAlbum, typeMore, albumsAway, singlesAway, songsAway, moreSongs: String
        let cuts: [Cut]
    }

    /// A row as the exporter makes them: an album of yours, or one of theirs (some with an album id).
    struct Row { let key: String; let albumId: String?; let title: String }

    static func load() throws -> Find {
        try JSONDecoder().decode(File.self, from: Fixtures.data("artists/artist-vectors.json")).find
    }

    /// The rows the exporter searched: its titles, in order, keyed as it keys them.
    static func rows(_ find: Find) -> [Row] {
        find.places.enumerated().map { (at: Int, place: Place) -> Row in
            Row(key: place.key, albumId: place.albumId, title: find.titleWords.indices.contains(at) ? find.titleWords[at].text ?? "" : "")
        }
    }
}

@Suite struct ArtistFindTests {
    private static let mbid = "b1a9c0e9-d987-4042-ae91-78d6a3267d69"
    private static let other = "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11"

    // MARK: the web's own answers

    @Test func theRulesAreTheWebs() throws {
        let find = try ArtistFindVectors.load()
        for each in find.titleWords {
            #expect(ArtistFind.titleWords(each.text) == each.words, "\(String(describing: each.text))")
        }
        for each in find.holds {
            #expect(ArtistFind.titleHolds(each.title, each.typed) == each.holds, "\(String(describing: each.title)) \(each.typed)")
        }
        let rows = ArtistFindVectors.rows(find)
        for each in find.places {
            #expect(ArtistFind.rowPlace(key: each.key, albumId: each.albumId) == each.place)
        }
        for each in find.called {
            #expect(ArtistFind.rowsCalled(rows, each.text, title: \.title).map(\.key) == each.keys, "\(each.text)")
        }
        let place = { (row: ArtistFindVectors.Row) -> String in ArtistFind.rowPlace(key: row.key, albumId: row.albumId) }
        for each in find.inPlace {
            let found = each.text.map { ArtistFind.rowsCalled(rows, $0, title: \.title) } ?? rows
            #expect(ArtistFind.rowsInPlace(found, drawn: each.drawn, place: place).map(\.key) == each.keys,
                    "\(String(describing: each.text)) \(each.drawn)")
        }
        for each in find.by {
            #expect(ArtistFind.songsBy(find.songs, id: each.artist.id, name: each.artist.name).map(\.id) == each.ids,
                    "\(String(describing: each.artist.id)) \(String(describing: each.artist.name))")
        }
        for each in find.queries {
            #expect(ArtistFind.songQuery(mbid: each.mbid, each.text, entered: each.entered) == each.query,
                    "\(String(describing: each.mbid)) \(each.text) \(each.entered)")
        }
        #expect(find.queries.count > 100 && find.called.contains { !$0.keys.isEmpty } && find.holds.contains(where: \.holds))
    }

    @Test func theWordsAreTheWebs() throws {
        let said = try ArtistFindVectors.load().words
        #expect(ArtistFindWords.placeholder == said.placeholder)
        for each in said.labels { #expect(ArtistFindWords.label(each.name) == each.label) }
        for each in said.onlyHeld { #expect(ArtistFindWords.onlyHeld(personal: each.personal) == each.text) }
        for each in said.noAlbums {
            #expect(ArtistFindWords.noAlbums("back \u{201C}in\u{201D}", known: each.known, personal: each.personal) == each.text)
        }
        for each in said.noSongs {
            #expect(ArtistFindWords.noSongs("back \u{201C}in\u{201D}", known: each.known, personal: each.personal) == each.text)
        }
        #expect(ArtistFindWords.songsOnNoAlbum("glory") == said.onNoAlbum)
        #expect(ArtistFindWords.typeMore == said.typeMore && ArtistFindWords.moreSongs == said.moreSongs)
        #expect(ArtistFindWords.albumsAway == said.albumsAway && ArtistFindWords.singlesAway == said.singlesAway)
        #expect(ArtistFindWords.songsAway == said.songsAway)
        for each in said.cuts { #expect(ArtistFindWords.cut(albums: each.albums, singles: each.singles) == each.text) }
        #expect(ArtistFindWords.songsCount(3, yours: 1) == "3 \u{00B7} 1 yours" && ArtistFindWords.songsCount(3, yours: 3) == "3")
        #expect(ArtistFindWords.songsSpoken(3, yours: 1) == "3 songs, 1 yours" && ArtistFindWords.songsCount(0, yours: 0).isEmpty)
    }

    // MARK: the halves

    private static func song(_ id: String, _ title: String, artist: String = "Portishead") -> Song {
        Song(id: id, title: title, album: "Dummy", albumId: "al-1", artist: artist, artistId: "ar-p")
    }

    private static func answer(_ titles: [String], count: Int? = nil) -> SongSearchAnswer {
        SongSearchAnswer(recordings: titles.enumerated().map { (at: Int, title: String) -> MBRecording in
            SearchSongsTests.recording("rec-\(at)-\(title)", title, group: SinglesAndEPsTests.group(at + 1, title, "1994", "Album"))
        }, count: count)
    }

    @Test func eachHalfIsLatestOnly() throws {
        var halves = ArtistFind.Halves()
        let v1 = halves.askYours("glory")
        let first = try #require(v1)
        // asked once for the words: again only after a failure, and by `again`
        let v2 = halves.askYours("glory")
        #expect(v2 == nil)
        let v3 = halves.askYours("glory box")
        let second = try #require(v3)
        let v4 = halves.yoursAnswered(first, [Self.song("s1", "Sour Times")])
        #expect(!v4)
        #expect(halves.yours.state == .asking && halves.yours.text == "glory box")
        let v5 = halves.yoursAnswered(second, [Self.song("s2", "Glory Box")])
        #expect(v5)
        let v6 = halves.askYours("glory box")
        #expect(v6 == nil)
        // a failure asked again only by `again`
        let v7 = halves.askYours("roads")
        let failing = try #require(v7)
        let v8 = halves.yoursFailed(failing, APIFailure.other("down"))
        #expect(v8)
        let v9 = halves.askYours("roads")
        let v10 = halves.askYours("roads", again: true)
        #expect(v9 == nil && v10 != nil)
        // MusicBrainz's: an older ask lands nowhere, a kept answer lets any ask out go
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        let v11 = halves.askTheirs("glory", query: query)
        let old = try #require(v11)
        let v12 = halves.askTheirs("glory", query: query)
        #expect(v12 == nil)
        let v13 = halves.askTheirs("glory", query: query, again: true)
        let newer = try #require(v13)
        let v14 = halves.take("glory", query: query, Self.answer(["Glory Box"]), ask: old)
        #expect(!v14)
        let v15 = halves.take("glory", query: query, Self.answer(["Glory Box"]), ask: newer)
        #expect(v15)
        let v16 = halves.askTheirs("roads", query: "arid:\(Self.mbid) AND recording:(roads*)")
        let out = try #require(v16)
        let v17 = halves.take("glory", query: query, Self.answer(["Glory Box"]))
        #expect(v17)
        let v18 = halves.take("roads", query: "x", Self.answer(["Roads"]), ask: out)
        #expect(!v18)
        let v19 = halves.theirsFailed(out, APIFailure.other("late"))
        #expect(!v19)
        #expect(halves.theirs.state == .done && halves.theirs.text == "glory")
        // let go: nothing out lands
        let v20 = halves.askTheirs("sour", query: "q")
        let lost = try #require(v20)
        halves.dropTheirs()
        let v21 = halves.take("sour", query: "q", Self.answer(["Sour Times"]), ask: lost)
        #expect(!v21 && halves.theirs.state == .idle)
    }

    @Test func onlyThisArtistsQuestionIsDrawn() throws {
        var halves = ArtistFind.Halves()
        let query = try #require(ArtistFind.songQuery(mbid: Self.other, "glory"))
        let v22 = halves.take("glory", query: query, Self.answer(["Glory Box"]))
        #expect(v22)
        // another artist chosen ("Which artist is this?"): the answer kept for the other id is never drawn under this one
        let theirs = halves.read("glory", mbid: Self.mbid, yoursAsked: false, yoursLate: false, laid: nil, index: nil, pressings: [:])
        // (this artist's own question is still to be asked: "Searching their songs…")
        #expect(theirs.rows.isEmpty && theirs.foot == .asking)
        let own = halves.read("glory", mbid: Self.other.uppercased(), yoursAsked: false, yoursLate: false, laid: nil,
                              index: nil, pressings: [:])
        #expect(own.rows.count == 1)
        // nor for other words
        #expect(halves.read("glor", mbid: Self.other, yoursAsked: false, yoursLate: false, laid: nil, index: nil,
                            pressings: [:]).rows.isEmpty)
        #expect(ArtistFind.isTheirs("arid:\(Self.mbid) AND recording:(x)", mbid: Self.mbid.uppercased()))
        #expect(!ArtistFind.isTheirs("arid:\(Self.mbid)x AND", mbid: Self.mbid) && !ArtistFind.isTheirs("arid: x", mbid: nil))
    }

    @Test func yoursComeFirstAndALateLibraryGoesUnder() throws {
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "s"))
        var halves = ArtistFind.Halves()
        let v23 = halves.askYours("s")
        let yours = try #require(v23)
        let v24 = halves.take("s", query: query, Self.answer(["Sour Times", "Strangers"]))
        #expect(v24)
        // MusicBrainz's wait for the library
        var read = halves.read("s", mbid: Self.mbid, yoursAsked: true, yoursLate: false, laid: nil, index: nil, pressings: [:])
        #expect(read.rows.isEmpty && read.asking && read.foot == .asking && read.laid == nil)
        // ...until it is late: drawn without it, and it goes under them for these words
        read = halves.read("s", mbid: Self.mbid, yoursAsked: true, yoursLate: true, laid: nil, index: nil, pressings: [:])
        #expect(read.rows.count == 2 && read.laid == ArtistFind.Laid(text: "s", yoursLast: true))
        let v25 = halves.yoursAnswered(yours, [Self.song("s1", "Sour Times")])
        #expect(v25)
        let later = halves.read("s", mbid: Self.mbid, yoursAsked: true, yoursLate: false, laid: read.laid, index: nil,
                                pressings: [:])
        #expect(later.rows.map(\.key).last == "song:s1" && later.mine == 1 && later.rows.count == 3)
        // in time: yours first, and MusicBrainz's less those
        let first = halves.read("s", mbid: Self.mbid, yoursAsked: true, yoursLate: false, laid: nil, index: nil, pressings: [:])
        #expect(first.rows.first?.key == "song:s1" && first.rows.count == 2 && first.laid?.yoursLast == false)
    }

    @Test func theSongsFootSaysWhatEachHalfHas() throws {
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        func read(_ halves: ArtistFind.Halves, mbid: String? = Self.mbid) -> ArtistFind.Reading {
            halves.read("glory", mbid: mbid, yoursAsked: false, yoursLate: false, laid: nil, index: nil, pressings: [:])
        }
        var halves = ArtistFind.Halves()
        #expect(read(halves).foot == .asking)
        #expect(read(halves, mbid: nil).foot == .none(known: false))
        let v26 = halves.take("glory", query: query, Self.answer(["Glory Box"], count: 60))
        #expect(v26)
        #expect(read(halves).foot == .moreSongs)
        let v27 = halves.take("glory", query: query, Self.answer(["Glory Box"], count: 1))
        #expect(v27)
        #expect(read(halves).foot == .quiet)
        let v28 = halves.take("glory", query: query, SongSearchAnswer(recordings: [], count: 0))
        #expect(v28)
        #expect(read(halves).foot == .none(known: true))
        for (status, busy, foot) in [(503, true, ArtistFind.SongsFoot.away(busy: true)), (503, false, .away(busy: false)),
                                     (422, false, .failed(retry: false)), (500, false, .failed(retry: true))] {
            let v29 = halves.askTheirs("glory", query: query, again: true)
            let ask = try #require(v29)
            let failure = APIFailure.answered(.init(status: status, method: "GET", path: "/songs", busy: busy))
            let v30 = halves.theirsFailed(ask, failure)
            #expect(v30)
            #expect(read(halves).foot == foot)
        }
        // too little typed: said, never "no songs"
        let short = halves.read("gl", mbid: Self.mbid, yoursAsked: false, yoursLate: false, laid: nil, index: nil, pressings: [:])
        #expect(short.foot == .typeMore && !short.asking)
    }

    @Test func theBoxChangingStepsMusicBrainzsHalf() throws {
        var halves = ArtistFind.Halves()
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        #expect(halves.step("glory", query: nil, mbid: Self.mbid, sameBox: false) == .drop)
        #expect(halves.step("glory", query: query, mbid: Self.mbid, sameBox: false) == .ask)
        _ = halves.askTheirs("glory", query: query)
        #expect(halves.step("glory", query: query, mbid: Self.mbid, sameBox: false) == .stand)
        // Return's question, the box as it was: it stands rather than being asked over as typing's
        let entered = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory", entered: true))
        _ = halves.askTheirs("glory", query: entered)
        #expect(halves.step("glory", query: query, mbid: Self.mbid, sameBox: true) == .stand)
        #expect(halves.step("glory", query: query, mbid: Self.mbid, sameBox: false) == .ask)
    }

    @Test func thePageComeBackToAsksOnlyWhatWasntInHand() throws {
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        var halves = ArtistFind.Halves()
        let v31 = halves.askYours("glory")
        let yours = try #require(v31)
        let v32 = halves.yoursAnswered(yours, [])
        #expect(v32)
        let v33 = halves.take("glory", query: query, Self.answer(["Glory Box"]))
        #expect(v33)
        let inHand = halves.cameBack("glory", mbid: Self.mbid)
        #expect(!inHand.yours && inHand.theirs == nil)
        // a half still out as the page was left: asked again - MusicBrainz's only as this artist's and these words'
        _ = halves.askTheirs("glory", query: query, again: true)
        let v34 = halves.askYours("glory b")
        let failed = try #require(v34)
        let v35 = halves.yoursFailed(failed, APIFailure.other("down"))
        #expect(v35)
        var back = halves
        let again = back.cameBack("glory", mbid: Self.mbid)
        #expect(again.yours && again.theirs == query)
        var another = halves
        let v36 = another.cameBack("glory", mbid: Self.other)
        #expect(v36.theirs == nil && another.theirs.state == .idle)
    }

    /// (A4a's fix round) The web's `yoursBack` and `theirsBack` (ArtistPage.tsx - file-local to the component, so not
    /// in the vectors): what IS asked as a page comes back, not only what `cameBack` says.
    @Test func aHalfStillOutOrFailedIsAskedAgainAsThePageComesBack() throws {
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory", entered: true))
        // Return with both halves still out as the page was left
        var left = ArtistFind.Halves()
        let v41 = left.askYours("glory", again: true)
        #expect(v41 != nil)
        let v42 = left.askTheirs("glory", query: query)
        #expect(v42 != nil)
        // a page made afresh from the session begins as the web's does: yours not in hand is nothing, theirs out is asked
        var made = left
        made.resume()
        #expect(made.yours.state == .idle && made.yours.text.isEmpty)
        #expect(made.theirs.state == .asking && made.theirs.text == "glory" && made.theirs.query == query)
        // ...and as it comes, each half IS asked again - your library's and MusicBrainz's alike
        let back = made.cameBack("glory", mbid: Self.mbid)
        #expect(back.yours && back.theirs == query)
        let v43 = made.askYours("glory", again: true)
        #expect(v43 != nil)
        let v44 = made.askTheirs("glory", query: query, again: true)
        #expect(v44 != nil)
        // the page come back to with its model alive (Back to it): cameBack alone does the same
        var alive = left
        _ = alive.cameBack("glory", mbid: Self.mbid)
        let v45 = alive.askYours("glory", again: true)
        #expect(v45 != nil)
        // MusicBrainz's half that FAILED - two letters, asked by Return - is asked again at once, its question as it was
        let short = try #require(ArtistFind.songQuery(mbid: Self.mbid, "gl", entered: true))
        var failed = ArtistFind.Halves()
        let v46 = failed.askTheirs("gl", query: short)
        let ask = try #require(v46)
        let v47 = failed.theirsFailed(ask, APIFailure.other("down"))
        #expect(v47)
        let v48 = failed.cameBack("gl", mbid: Self.mbid)
        #expect(v48.theirs == short && failed.theirs.state == .asking && failed.theirs.error == nil)
        let v49 = failed.askTheirs("gl", query: short, again: true)
        #expect(v49 != nil)
        // the web's two rules, state by state
        #expect(ArtistFind.yoursBack(ArtistFind.Yours(state: .failed, text: "x")).state == .idle)
        #expect(ArtistFind.yoursBack(ArtistFind.Yours(state: .asking, text: "x")).text.isEmpty)
        #expect(ArtistFind.yoursBack(ArtistFind.Yours(state: .done, text: "x")).state == .done)
        #expect(ArtistFind.theirsBack(ArtistFind.Theirs(state: .idle, text: "x")).text.isEmpty)
        let was = ArtistFind.Theirs(state: .failed, text: "x", query: "q", songs: nil, recordings: 2, count: 5,
                                    error: APIFailure.other("down"))
        let now = ArtistFind.theirsBack(was)
        #expect(now.state == .asking && now.text == "x" && now.query == "q" && now.recordings == 2 && now.count == 5)
        #expect(ArtistFind.theirsBack(ArtistFind.Theirs(state: .done, text: "x")).state == .done)
    }

    // MARK: the albums

    /// (A4a's fix round) The library's artist's albums found: none drawn until they can be laid, and "Searching their
    /// albums…" - never "none of their albums" - until then; the heading's count the rows alone, as drawn.
    @Test func albumsFoundWaitToBeLaidAndTheHeadingCountsThemAlone() {
        #expect(ArtistFind.drawsFound(online: false, theirs: false, known: false))
        #expect(!ArtistFind.drawsFound(online: true, theirs: false, known: true))
        #expect(!ArtistFind.drawsFound(online: true, theirs: true, known: false))
        #expect(ArtistFind.drawsFound(online: true, theirs: true, known: true))
        #expect(ArtistFind.findBusy(online: true, draws: false, settled: true))
        #expect(ArtistFind.findBusy(online: true, draws: true, settled: false))
        #expect(!ArtistFind.findBusy(online: true, draws: true, settled: true))
        #expect(!ArtistFind.findBusy(online: false, draws: true, settled: false))
        // the library's artist still loading: busy, so the foot is the asking line
        let loading = ArtistFind.drawsFound(online: true, theirs: true, known: false)
        #expect(ArtistFind.albumsFoot("back", busy: ArtistFind.findBusy(online: true, draws: loading, settled: true),
                                      albums: nil, singles: nil, found: 0, known: false, personal: false,
                                      cutAlbums: false, cutSingles: false) == .asking)
        #expect(ArtistFindWords.albumsCount(3) == "3" && ArtistFindWords.albumsCount(0).isEmpty)
        #expect(ArtistFindWords.albumsSpoken(3) == "3 albums, singles and EPs")
        #expect(ArtistFindWords.albumsSpoken(1) == "1 album, single or EP" && ArtistFindWords.albumsSpoken(0).isEmpty)
    }

    @Test func albumsFoundKeepTheirPlaceAsListsLand() {
        let mine = ArtistJoin.Row.yours(ArtistPage.Row(key: "album:al-1", title: "Dummy", year: "1994", albumId: "al-1",
                                                       coverArt: nil, yours: true))
        let theirs = MBArtistPage.rows([SinglesAndEPsTests.group(2, "Dumb", "1990", "Album"),
                                        SinglesAndEPsTests.group(3, "Dummy Run", "2001", "Single")], index: nil)
            .map(ArtistJoin.Row.theirs)
        let drawn = ArtistFind.found([mine], words: "dum", before: nil)
        #expect(drawn.rows.map(\.key) == ["album:al-1"] && drawn.laid.ids == ["album:al-1"])
        // a list lands with rows that sort above: they go under what was drawn
        let landed = ArtistFind.found(theirs + [mine], words: "dum", before: drawn.laid)
        #expect(landed.rows.first?.key == "album:al-1" && landed.rows.count == 3)
        // new words: the page's order (theirs newest first: Dummy Run, 2001)
        let run = theirs.first { $0.title == "Dummy Run" }?.key
        #expect(ArtistFind.found(theirs + [mine], words: "dumm", before: landed.laid).rows.map(\.key) == [run, "album:al-1"])
    }

    @Test func theAlbumsFootSaysWhatWasLookedThrough() {
        func foot(busy: Bool = false, albums: MBArtistPage.List.Trouble? = nil, singles: MBArtistPage.List.Trouble? = nil,
                  found: Int = 0, known: Bool = true, cut: (Bool, Bool) = (false, false)) -> ArtistFind.AlbumsFoot {
            ArtistFind.albumsFoot("back", busy: busy, albums: albums, singles: singles, found: found, known: known,
                                  personal: false, cutAlbums: cut.0, cutSingles: cut.1)
        }
        #expect(foot(busy: true, albums: .unavailable) == .asking)
        #expect(foot(albums: .unavailable, singles: .unavailable) == .away(albums: true))
        #expect(foot(singles: .unavailable) == .away(albums: false))
        #expect(foot(singles: .failed(APIFailure.other("x"))) == .failed(APIFailure.other("x")))
        #expect(foot() == .said([ArtistFindWords.noAlbums("back", known: true)]))
        #expect(foot(known: false) == .said(["None of their albums you have for \u{201C}back\u{201D}."]))
        #expect(foot(found: 2, cut: (true, false)) == .said([ArtistFindWords.cut(albums: true, singles: false)]))
    }

    // MARK: the session

    @Test func theSessionKeepsTwentyArtistsAndAnEmptiedBoxLetsGo() {
        var session = ArtistFind.Session()
        let kept = ArtistFind.Kept(text: "glory", halves: ArtistFind.Halves(), openSongs: ["k"], openFolds: [],
                                   laid: nil, found: nil)
        for at in 0..<21 { session.keep(kept, for: ArtistFind.Session.page(navidrome: "ar-\(at)")) }
        #expect(session.finds.count == MBArtistPage.kept && session.kept("navidrome:ar-0") == nil)
        #expect(session.kept("navidrome:ar-20")?.openSongs == ["k"])
        // touched again: the newest, so the next one past twenty lets another go
        session.keep(kept, for: "navidrome:ar-1")
        session.keep(kept, for: ArtistFind.Session.page(mbid: Self.mbid))
        #expect(session.kept("navidrome:ar-1") != nil && session.kept("navidrome:ar-2") == nil)
        // a box emptied: that artist's let go, nothing else
        session.keep(nil, for: "navidrome:ar-1")
        #expect(session.kept("navidrome:ar-1") == nil && session.finds.count == MBArtistPage.kept - 1)
        #expect(ArtistFind.Session.page(navidrome: "x") != ArtistFind.Session.page(mbid: "x"))
    }
}
