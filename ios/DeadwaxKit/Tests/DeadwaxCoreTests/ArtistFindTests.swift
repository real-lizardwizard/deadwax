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
        for back in [ArtistFind.Back.made, .shown] {
            var inHand = halves
            let asks = inHand.cameBack(back, "glory", mbid: Self.mbid)
            #expect(!asks.yours && asks.theirs == nil && inHand.theirs.state == .done)
        }
        // made afresh: your songs not in hand are asked again at once; MusicBrainz's question never is here
        let v34 = halves.askYours("glory b")
        let failed = try #require(v34)
        let v35 = halves.yoursFailed(failed, APIFailure.other("down"))
        #expect(v35)
        var back = halves
        let again = back.cameBack(.made, "glory", mbid: Self.mbid)
        #expect(again.yours && again.theirs == nil)
    }

    /// (A4a's second fix round) MusicBrainz's half is `.asking` only while a request is out: only `askTheirs` giving a
    /// number makes it so. Every state a page can keep - made afresh (`theirsBack`, `resume`) - comes out not asking;
    /// come back to (`cameBack(.made, …)`, `cameBack(.shown, …)`), who they are known or not, asking exactly if it was
    /// out. This holds it for Core; the model's ends of a request are test_ios_artist_find's pins.
    @Test func theirSongsAreAskingOnlyWhileARequestIsOut() throws {
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        var idle = ArtistFind.Halves()
        var out = ArtistFind.Halves()
        let v50 = out.askTheirs("glory", query: query)
        #expect(v50 != nil && out.theirs.state == .asking)
        var done = ArtistFind.Halves()
        let v51 = done.take("glory", query: query, Self.answer(["Glory Box"]))
        #expect(v51)
        var kept: [(name: String, halves: ArtistFind.Halves, out: Bool)] = [("idle", idle, false), ("out", out, true),
                                                                           ("done", done, false)]
        for status in [500, 503, 422] {
            var failed = ArtistFind.Halves()
            let v52 = failed.askTheirs("glory", query: query)
            let ask = try #require(v52)
            let v53 = failed.theirsFailed(ask, APIFailure.answered(.init(status: status, method: "GET", path: "/songs")))
            #expect(v53)
            kept.append(("failed \(status)", failed, false))
        }
        for one in kept {
            #expect(ArtistFind.theirsBack(one.halves.theirs).state != .asking, "theirsBack, \(one.name)")
            var made = one.halves
            made.resume()
            #expect(made.theirs.state != .asking, "resume, \(one.name)")
            // the model never hands `cameBack` the kept halves raw (its init resumes them), so a request out here is
            // one this page asked - Return before its answer is in - and it is kept, not wiped
            for mbid in [Self.mbid, nil] {
                var back = one.halves
                let asks = back.cameBack(.made, "glory", mbid: mbid)
                #expect((back.theirs.state == .asking) == one.out && asks.theirs == nil, "made, \(one.name)")
                var shown = one.halves
                _ = shown.cameBack(.shown, "glory", mbid: mbid)
                #expect((shown.theirs.state == .asking) == one.out, "shown, \(one.name)")
            }
        }
        // the one way there: an ask given a number - one not given any leaves the half as it was
        let v54 = idle.askTheirs("glory", query: query)
        #expect(v54 != nil && idle.theirs.state == .asking)
        let v55 = done.askTheirs("glory", query: query)
        #expect(v55 == nil && done.theirs.state == .done)
    }

    /// (A4a's fix rounds) A page made afresh whose halves were out, or had failed, as it was left never spins: your songs
    /// asked again at once; MusicBrainz's question let go and asked as freshly typed words are (the pacing: after the
    /// settle, or at once from Search's kept answers) - two letters Return had asked waiting for Return again. The first
    /// fix round's blocker, held now by `theirsBack`'s rule rather than by `resume()` asking.
    @Test func aRebuiltPageAsksWhatWasOutOrFailedAsFreshlyTypedWords() throws {
        let entered = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory", entered: true))
        let typed = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        // Return with both halves still out as the page was left
        var made = ArtistFind.Halves()
        let v41 = made.askYours("glory", again: true)
        #expect(v41 != nil)
        let v42 = made.askTheirs("glory", query: entered)
        #expect(v42 != nil)
        made.resume()
        #expect(made.yours.state == .idle && made.yours.text.isEmpty)
        #expect(made.theirs.state == .idle && made.theirs.text.isEmpty)
        // in reach: yours asked at once...
        let back = made.cameBack(.made, "glory", mbid: Self.mbid)
        #expect(back.yours && back.theirs == nil)
        let v43 = made.askYours("glory", again: true)
        #expect(v43 != nil)
        // ...and MusicBrainz's paced as typed words, the box as it was: asked, never stood
        #expect(made.step("glory", query: typed, mbid: Self.mbid, sameBox: true) == .ask)
        let v44 = made.askTheirs("glory", query: typed)
        #expect(v44 != nil)
        // the same with MusicBrainz's half failed
        var failed = ArtistFind.Halves()
        let v45 = failed.askTheirs("glory", query: entered)
        let ask = try #require(v45)
        let v46 = failed.theirsFailed(ask, APIFailure.other("down"))
        #expect(v46)
        failed.resume()
        #expect(failed.step("glory", query: typed, mbid: Self.mbid, sameBox: true) == .ask)
        // two letters Return had asked: not asked again - "Type a little more, or press Search", and Return asks them
        let short = try #require(ArtistFind.songQuery(mbid: Self.mbid, "gl", entered: true))
        var two = ArtistFind.Halves()
        let v47 = two.askTheirs("gl", query: short)
        let twoAsk = try #require(v47)
        let v48 = two.theirsFailed(twoAsk, APIFailure.other("down"))
        #expect(v48)
        two.resume()
        let read = two.read("gl", mbid: Self.mbid, yoursAsked: false, yoursLate: false, laid: nil, index: nil, pressings: [:])
        #expect(read.foot == .typeMore && !read.asking)
        let v49 = two.askTheirs("gl", query: short)
        #expect(v49 != nil)
        // the two rules, state by state
        #expect(ArtistFind.yoursBack(ArtistFind.Yours(state: .failed, text: "x")).state == .idle)
        #expect(ArtistFind.yoursBack(ArtistFind.Yours(state: .asking, text: "x")).text.isEmpty)
        #expect(ArtistFind.yoursBack(ArtistFind.Yours(state: .done, text: "x")).state == .done)
        for state in [ArtistFind.State.idle, .asking, .failed] {
            let now = ArtistFind.theirsBack(ArtistFind.Theirs(state: state, text: "x", query: "q", recordings: 2, count: 5))
            #expect(now.state == .idle && now.text.isEmpty && now.query.isEmpty && now.count == nil)
        }
        #expect(ArtistFind.theirsBack(ArtistFind.Theirs(state: .done, text: "x", query: "q")).query == "q")
    }

    /// (A4a's second fix round) A page shown again with its model alive asks, deadwax in reach, just what its Try Again
    /// offers: a half failed for the words - never MusicBrainz refusing them (422), whose foot offers none, by Try Again
    /// or by the pacing (`refused`) - and nothing out, whose answer still lands. Out of reach, nothing until it is back.
    @Test func aPageShownAgainAsksWhatTryAgainOffersAndLeavesWhatIsOutAlone() throws {
        let query = try #require(ArtistFind.songQuery(mbid: Self.mbid, "glory"))
        // both out: nothing asked, and their answers still land
        var out = ArtistFind.Halves()
        let v60 = out.askYours("glory")
        let yourAsk = try #require(v60)
        let v61 = out.askTheirs("glory", query: query)
        let theirAsk = try #require(v61)
        let none = out.cameBack(.shown, "glory", mbid: Self.mbid)
        #expect(!none.yours && none.theirs == nil)
        let v62 = out.yoursAnswered(yourAsk, [])
        let v63 = out.take("glory", query: query, Self.answer(["Glory Box"]), ask: theirAsk)
        #expect(v62 && v63)
        // failed: as the foot's Try Again has it, case by case
        for (status, offered) in [(500, true), (503, true), (422, false)] {
            var halves = ArtistFind.Halves()
            let v64 = halves.askYours("glory")
            let yours = try #require(v64)
            let v65 = halves.yoursFailed(yours, APIFailure.other("down"))
            #expect(v65)
            let v66 = halves.askTheirs("glory", query: query)
            let theirs = try #require(v66)
            let v67 = halves.theirsFailed(theirs, APIFailure.answered(.init(status: status, method: "GET", path: "/songs")))
            #expect(v67)
            let read = halves.read("glory", mbid: Self.mbid, yoursAsked: true, yoursLate: false, laid: nil, index: nil,
                                   pressings: [:])
            let footOffers: Bool
            switch read.foot {
            case .away, .failed(retry: true): footOffers = true
            default: footOffers = false
            }
            var shown = halves
            let again = shown.cameBack(.shown, "glory", mbid: Self.mbid)
            #expect(again.yours && read.yoursFailed != nil, "\(status)")
            #expect((again.theirs == query) == offered && footOffers == offered, "\(status)")
            #expect(shown.yours.state == .failed && shown.theirs.state == .failed, "\(status)")
            // other words, another artist: nothing
            let words = halves.tryAgain("glory box", mbid: Self.mbid)
            #expect(!words.yours && words.theirs == nil)
            #expect(halves.tryAgain("glory", mbid: Self.other).theirs == nil)
            // the pacing asks a failed half again (three letters or more), so a page shown again stands a refusal first
            #expect(halves.step("glory", query: query, mbid: Self.mbid, sameBox: true) == .ask)
            #expect(halves.refused("glory", mbid: Self.mbid) == !offered, "\(status)")
            #expect(!halves.refused("glory", mbid: Self.other) && !halves.refused("glory box", mbid: Self.mbid))
        }
        // deadwax out of reach: a page come back to is left for the first pacing in reach
        for back in [ArtistFind.Back.made, .shown] {
            let off = ArtistFind.pacing(back, online: false)
            #expect(off.now == nil && off.left == back)
            let on = ArtistFind.pacing(off.left, online: true)
            #expect(on.now == back && on.left == nil)
        }
        let neither = ArtistFind.pacing(nil, online: true)
        #expect(neither.now == nil && neither.left == nil)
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
