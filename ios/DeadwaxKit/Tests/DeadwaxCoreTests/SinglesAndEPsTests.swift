import Foundation
import Testing
@testable import DeadwaxCore

/// (A2 - notes/ios.md "Singles & EPs on the artist page (A2)") The Singles & EPs switch, as far as Core holds it: the
/// browse it asks and the question each answer is kept under; each list's own state (one's trouble never the other's - an
/// older deadwax refusing the singles' question leaves the albums as they are; only the newest answer lands); the session
/// (off to begin with, an answer kept when the switch is turned off, let go with the artist); the join's name rule by
/// hand; what the page counts and says; the Mac's Type and its sort; a Mac's columns saved before A2; and Most played.
/// The web's own answers are ArtistVectorTests' (`joined`, with `more`) and SearchSongsVectorTests' words.
@Suite struct SinglesAndEPsTests {
    static let mbid = "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11"
    static func group(_ n: Int, _ title: String, _ date: String, _ primary: String, _ secondary: [String] = [])
        -> ReleaseGroup {
        ReleaseGroup(id: "aaaaaaaa-0000-4000-8000-\(String(format: "%012d", n))", title: title, firstReleaseDate: date,
                     primaryType: primary, secondaryTypes: secondary)
    }

    static let dummy = group(1, "Dummy", "1994-08-22", "Album")
    static let dummySingle = group(41, "Dummy", "1994-08", "Single")
    static let thriller = group(48, "Thriller", "1983", "Single")
    static let realize = group(40, "Realize", "2020-01-01", "Single")
    static let liveEp = group(42, "Roseland EP", "1998", "EP", ["Live"])

    // MARK: asking

    @Test func theSinglesAreAskedForAsTheWebAsksThem() async throws {
        let (deadwax, transport) = client(session: "s.1")
        transport.answer("/deadwax/search_musicbrainz/discography", 200, #"{"release-groups":[],"truncated":false,"problem":null}"#)
        _ = try await deadwax.discography(mbid: Self.mbid, studioOnly: true, kinds: .singles)
        #expect(SearchSongsTests.query(transport) == ["artist_mbid=\(Self.mbid)", "types=single,ep", "studio_only=true"])
        _ = try await deadwax.discography(mbid: Self.mbid, studioOnly: false, kinds: .singles)
        #expect(SearchSongsTests.query(transport) == ["artist_mbid=\(Self.mbid)", "types=single,ep"])
        // the albums as ever
        _ = try await deadwax.discography(mbid: Self.mbid, studioOnly: false)
        #expect(SearchSongsTests.query(transport) == ["artist_mbid=\(Self.mbid)", "types=album"])
    }

    @Test func eachListsQuestionHoldsStudioOnly() {
        let keys = [true, false].flatMap { (studio: Bool) -> [String] in
            MBArtistPage.Kinds.allCases.map { MBArtistPage.key(Self.mbid, studio: studio, kinds: $0) }
        }
        #expect(Set(keys).count == 4)
        #expect(MBArtistPage.key(Self.mbid, studio: true, kinds: .singles) == "\(Self.mbid)|true|single,ep")
        // flipping Studio only asks the other question: an answer to one is never shown as the other's
        var singles = MBArtistPage.List()
        let studioKey = MBArtistPage.key(Self.mbid, studio: true, kinds: .singles)
        singles.kept(MBArtistPage.Answer(groups: [Self.realize], truncated: false), key: studioKey)
        #expect(singles.shown(studioKey)?.groups == [Self.realize])
        #expect(singles.shown(MBArtistPage.key(Self.mbid, studio: false, kinds: .singles)) == nil)
    }

    // MARK: each list's own state

    /// An older deadwax (before 2.1.79) sends the singles' two types as MusicBrainz refuses them; its browse answers
    /// that as a list broken off (`problem`) - or, were it to throw, a failure. Either is the singles' own trouble: the
    /// albums' answer, drawn, stays as it was, with no trouble of its own.
    @Test func anOlderDeadwaxRefusingTheSinglesNeverTakesTheAlbums() async throws {
        let (deadwax, transport) = client(session: "s.1")
        let albumsKey = MBArtistPage.key(Self.mbid, studio: true)
        let singlesKey = MBArtistPage.key(Self.mbid, studio: true, kinds: .singles)
        var albums = MBArtistPage.List()
        var singles = MBArtistPage.List()
        transport.answer("/deadwax/search_musicbrainz/discography", 200,
                         #"{"release-groups":[{"id":"g1","title":"Dummy","primary-type":"Album"}],"truncated":false,"problem":null}"#)
        let first = albums.begin(albumsKey)
        let drawn = albums.answered(first, try await deadwax.discography(mbid: Self.mbid, studioOnly: true), key: albumsKey)
        #expect(drawn?.groups.map(\.id) == ["g1"])
        // what an older deadwax answers the singles' question with: MusicBrainz's refusal as the browse's problem
        transport.answer("/deadwax/search_musicbrainz/discography", 200,
                         #"{"release-group-count":0,"release-groups":[],"truncated":false,"problem":"MusicBrainz said: ARRAY(0x55d) is not a recognized release-group type."}"#)
        let asked = singles.begin(singlesKey)
        #expect(singles.asking && !albums.asking)
        let refused = singles.answered(asked, try await deadwax.discography(mbid: Self.mbid, studioOnly: true,
                                                                            kinds: .singles), key: singlesKey)
        #expect(refused == nil && !singles.asking && singles.shown(singlesKey) == nil)
        guard case .unavailable? = singles.trouble else {
            Issue.record("the singles' trouble is MusicBrainz's")
            return
        }
        #expect(albums.trouble == nil && albums.shown(albumsKey)?.groups.map(\.id) == ["g1"])
        // a refusal as a failure (a 503, or anything else) is theirs too
        for (status, away) in [(503, true), (500, false)] {
            transport.answer("/deadwax/search_musicbrainz/discography", status, #"{"detail":"Error browsing MusicBrainz"}"#)
            let again = singles.begin(singlesKey)
            do {
                _ = try await deadwax.discography(mbid: Self.mbid, studioOnly: true, kinds: .singles)
                Issue.record("a \(status) is a failure")
            } catch {
                singles.failed(again, error, key: singlesKey)
            }
            switch singles.trouble {
            case .unavailable?: #expect(away, "\(status)")
            case .failed?: #expect(!away, "\(status)")
            case nil: Issue.record("\(status): no trouble")
            }
            #expect(albums.trouble == nil && albums.shown(albumsKey)?.groups.map(\.id) == ["g1"], "\(status)")
        }
    }

    @Test func onlyTheNewestAnswerLands() {
        let key = MBArtistPage.key(Self.mbid, studio: true, kinds: .singles)
        var singles = MBArtistPage.List()
        #expect(singles.state(key) == .idle)
        let old = singles.begin(key)
        let new = singles.begin(key)
        #expect(singles.state(key) == .asking)
        #expect(singles.answered(old, DiscographyAnswer(releaseGroups: [Self.realize]), key: key) == nil)
        #expect(singles.asking && singles.answer == nil)
        #expect(singles.answered(new, DiscographyAnswer(releaseGroups: [Self.liveEp]), key: key)?.groups == [Self.liveEp])
        #expect(singles.state(key) == .done)
        // the switch turned off with an ask out: its answer, coming, lands nowhere
        let out = singles.begin(key)
        singles.letGo()
        #expect(!singles.asking)
        #expect(singles.answered(out, DiscographyAnswer(releaseGroups: [Self.realize]), key: key) == nil)
        #expect(singles.shown(key)?.groups == [Self.liveEp])
        // a failure keeps what was drawn only when it answered the same question
        let other = MBArtistPage.key(Self.mbid, studio: false, kinds: .singles)
        let failing = singles.begin(other)
        // while the other question is asked, the last answer stays drawn (busy) - but is never this question's
        #expect(singles.answer?.groups == [Self.liveEp] && singles.shown(other) == nil && singles.state(other) == .asking)
        #expect(singles.state(key) == .idle)
        singles.failed(failing, APIFailure.other("refused"), key: other)
        #expect(singles.answer == nil && singles.key == nil && singles.state(other) == .failed)
        // a cancelled ask says nothing
        let cancelled = singles.begin(key)
        singles.failed(cancelled, CancellationError(), key: key)
        #expect(singles.asking && singles.trouble == nil)
    }

    // MARK: the session

    @Test func theSwitchStartsOffAndAnAnswerOutlivesItsTurningOff() {
        var session = MBArtistPage.Session()
        #expect(!session.singlesOn(Self.mbid) && session.studioOnly(Self.mbid))
        session.keep(singles: true, for: Self.mbid)
        let key = MBArtistPage.key(Self.mbid, studio: true, kinds: .singles)
        session.keep(MBArtistPage.Answer(groups: [Self.realize], truncated: true), key: key, for: Self.mbid)
        // off: the list drops them, the session keeps their answer - on again draws it at once
        session.keep(singles: false, for: Self.mbid)
        #expect(!session.singlesOn(Self.mbid) && session.answers[key]?.groups == [Self.realize])
        // another artist begins off, whatever this one says
        #expect(!session.singlesOn("cccccccc-0000-4000-8000-000000000002"))
        // the oldest artist let go past the session's twenty: every answer of theirs, both switches
        session.keep(singles: true, for: Self.mbid)
        session.keep(MBArtistPage.Answer(groups: [Self.dummy], truncated: false),
                     key: MBArtistPage.key(Self.mbid, studio: false, kinds: .singles), for: Self.mbid)
        for n in 0..<MBArtistPage.kept {
            session.keep(studio: false, for: "dddddddd-0000-4000-8000-\(String(format: "%012d", n))")
        }
        #expect(!session.singlesOn(Self.mbid) && session.studioOnly(Self.mbid))
        #expect(session.answers.isEmpty)
    }

    // MARK: the join, by hand (the web's own answers are the `joined` vectors)

    @Test func theNameRuleBothWays() {
        let rip = [Album(id: "a-dummy-rip", name: "Dummy", year: 1994)]
        // an untagged Dummy stays the album's when a single called Dummy joins the list
        let both = ArtistJoin.rows(albums: rip, groups: [Self.dummy], index: OwnedIndex([]), more: [Self.dummySingle])
        #expect(both.map(\.key) == ["group:\(Self.dummySingle.id)", "album:a-dummy-rip"]
                || both.map(\.key) == ["album:a-dummy-rip", "group:\(Self.dummySingle.id)"])
        #expect(both.first { $0.key == "album:a-dummy-rip" }?.type == "Album")
        let thrillerRip = [Album(id: "a-thriller", name: "Thriller", year: 1983)]
        // with the albums' answer out a single's name claims nothing ...
        let out = ArtistJoin.rows(albums: thrillerRip, groups: nil, index: OwnedIndex([]), more: [Self.thriller])
        #expect(out.contains { $0.key == "group:\(Self.thriller.id)" })
        #expect(out.first { $0.key == "album:a-thriller" }?.type == "")
        // ... and once they're in, with no album of that title, it does: the row of yours says what it is
        let claimed = ArtistJoin.rows(albums: thrillerRip, groups: [Self.dummy], index: OwnedIndex([]), more: [Self.thriller])
        #expect(!claimed.contains { $0.key == "group:\(Self.thriller.id)" })
        guard case .yours(let mine)? = claimed.first(where: { $0.key == "album:a-thriller" }) else {
            Issue.record("Thriller is yours")
            return
        }
        #expect(mine.single && mine.type == "Single")
        #expect(ArtistPage.line(mine, personal: false) == "1983 \u{00B7} Single \u{00B7} in your library")
        // two albums of the title: neither claims it by name - nor, the albums holding the title, does the single
        let numb = [Album(id: "a-numb", name: "Numb", year: 1994)]
        let shared = ArtistJoin.rows(albums: numb, groups: [Self.group(51, "Numb", "1994", "Album"),
                                                            Self.group(52, "Numb", "1995", "Album", ["Live"])],
                                     index: OwnedIndex([]), more: [Self.group(47, "Numb", "1994", "Single")])
        #expect(shared.filter { $0.key.hasPrefix("group:") }.count == 3)
        #expect(shared.first { $0.key == "album:a-numb" }?.type == "")
        // two singles of the title: nobody's by name
        let twins = ArtistJoin.rows(albums: thrillerRip, groups: [], index: OwnedIndex([]),
                                    more: [Self.thriller, Self.group(49, "Thriller", "1983", "EP")])
        #expect(twins.filter { $0.key.hasPrefix("group:") }.count == 2)
        // the switch off: as before A2, a row of its own saying nothing of a kind
        let off = ArtistJoin.rows(albums: thrillerRip, groups: [Self.dummy], index: OwnedIndex([]))
        #expect(off.first { $0.key == "album:a-thriller" }.map { $0.single || !$0.type.isEmpty } == false)
    }

    // MARK: what the page counts and says

    static func theirs(_ group: ReleaseGroup, single: Bool, held: Bool? = false) -> ArtistJoin.Row {
        .theirs(MBArtistPage.Row(key: "group:\(group.id)", title: group.title ?? "", year: SearchAlbums.year(group),
                                 group: group, held: held, yours: held == true ? true : nil, editions: held == true ? 1 : 0,
                                 releases: [], kind: SearchAlbums.word(group).isEmpty ? nil : SearchAlbums.word(group),
                                 single: single))
    }

    @Test func theCountsHoldEveryRowListed() {
        let mine = ArtistPage.Row(key: "album:a1", title: "Shot in the Dark", year: "2020", albumId: "a1", coverArt: nil,
                                  yours: true, type: "Single", single: true)
        let rows: [ArtistJoin.Row] = [.yours(mine), Self.theirs(Self.realize, single: true),
                                      Self.theirs(Self.dummy, single: false), Self.theirs(Self.liveEp, single: true)]
        let counts = ArtistPageFacts.counts(rows, personal: false)
        #expect(counts == ArtistPageFacts.Counts(albums: 4, yours: 1, collection: 0, toGet: 3, singles: 3))
        // the phone's heading counts every row; spoken with the switch on, as what they may be
        #expect(ArtistPageFacts.heading(counts) == "4 \u{00B7} 1 yours")
        #expect(ArtistPageFacts.headingSpoken(counts, singles: true) == "4 albums, singles and EPs, 1 yours")
        #expect(ArtistPageFacts.headingSpoken(counts) == "4 albums, 1 yours")
        let one = ArtistPageFacts.Counts(albums: 1, yours: 0, collection: 0, toGet: 1, singles: 1)
        #expect(ArtistPageFacts.headingSpoken(one, singles: true) == "1 album, single or EP")
        // the Mac's status bar: the albums, their singles and EPs apart, and "in your library" of every row
        #expect(ArtistPageFacts.status(counts, songs: 3) == ["1 album", "3 singles and EPs", "1 in your library", "3 songs"])
        #expect(ArtistPageFacts.status(one, songs: 0) == ["1 single or EP"])
        // the band's chips: every row listed
        #expect(ArtistPageFacts.chips(counts, mayGet: true).map(\.words) == ["1 in your library", "3 more to get"])
        // a row's line says its kind as a live album's does
        if case .theirs(let row) = Self.theirs(Self.realize, single: true) {
            #expect(MBArtistPage.line(row, personal: false) == "2020 \u{00B7} Single \u{00B7} not in your library")
        }
        if case .theirs(let row) = Self.theirs(Self.liveEp, single: true) {
            #expect(MBArtistPage.line(row, personal: false) == "1998 \u{00B7} Live ep \u{00B7} not in your library")
        }
        // the switch's name, titled as a toggle is
        #expect(ArtistPageFacts.Words.singlesAndEPs.titled == "Singles & EPs")
        #expect(ArtistPageFacts.Words.type.titled == "Type")
    }

    @Test func theSinglesSayTheirOwnWordUnderTheAlbums() {
        func foot(asking: Bool = false, albumsLoading: Bool = false, holding: Bool = false, answered: Bool = true,
                  failed: Bool = false, truncated: Bool = false, empty: Bool = false, rows: Int = 3) -> ArtistJoin.SinglesFoot {
            ArtistJoin.singlesFoot(asking: asking, albumsLoading: albumsLoading, holding: holding, answered: answered,
                                   failed: failed, truncated: truncated, empty: empty, rows: rows)
        }
        #expect(foot(asking: true) == .loading)
        // nothing while the rows wait a moment for the library (the web's drawRows)
        #expect(foot(holding: true, answered: false, failed: true) == .nothing)
        // only once the albums' own "Loading their albums…" has gone
        #expect(foot(asking: true, albumsLoading: true) == .nothing)
        #expect(foot(answered: false, failed: true) == .trouble)
        #expect(foot(truncated: true) == .truncated)
        #expect(foot(empty: true) == .noSingles)
        // none to add to no list says nothing: the albums' nothingFound says it, singles and all
        #expect(foot(empty: true, rows: 0) == .nothing)
        #expect(foot(answered: false) == .nothing)
        #expect(foot() == .nothing)
    }

    // MARK: the Mac's Type

    @Test func theTypeIsGroupKindsWordsAndSorts() {
        let mine = ArtistPage.Row(key: "album:a1", title: "Mine", year: "1999", albumId: "a1", coverArt: nil, yours: true)
        let rows: [ArtistJoin.Row] = [Self.theirs(Self.realize, single: true), .yours(mine),
                                      Self.theirs(Self.liveEp, single: true), Self.theirs(Self.dummy, single: false)]
        #expect(rows.map(ArtistPageFacts.type) == ["Single", "", "Live ep", "Album"])
        #expect(MacListOrders.Discography.kinds["type"] == .text)
        let facts = MacListOrders.Discography.facts(rows, songs: [:], personal: false, key: "type")
        #expect(facts == [.words("Single"), .words(nil), .words("Live ep"), .words("Album")])
        // A to Z, a row of yours MusicBrainz doesn't list last whichever way
        #expect(MacListOrders.order(facts, .ascending) == [3, 2, 0, 1])
        #expect(MacListOrders.order(facts, .descending) == [0, 2, 3, 1])
        // a Type order kept is one of the list's own
        #expect(MacListOrders.Discography.mac("type:descending") == MacColumns.Sorted(key: "type", direction: .descending))
        // VoiceOver reads the Type as the cells run: after the year
        #expect(ArtistPageFacts.spoken(Self.theirs(Self.realize, single: true), personal: false, format: "")
                == "Realize, 2020, Single, not in your library")
    }

    /// App Design's fourth condition: a Mac that saved the discography's columns before A2 comes back with Type shown in
    /// its drawn place, after Year, at its drawn width - what's kept is by each column's key (MacColumns.Kept), the order
    /// the page's own, so a key it never saw is simply drawn as drawn. The columns here are MacArtistPage.columns' keys
    /// and widths, which tests/test_ios_artist_singles.py holds to the page.
    @Test func columnsSavedBeforeA2ComeBackWithTypeAfterYear() throws {
        let columns = [
            MacColumns.Column(key: "album", title: "Album", width: .flexible, control: false),
            MacColumns.Column(key: "year", title: "Year", width: .fixed(56), control: false),
            MacColumns.Column(key: "type", title: "Type", width: .fixed(120), control: false),
            MacColumns.Column(key: "songs", title: "Songs", width: .fixed(60), control: false),
            MacColumns.Column(key: "inYourLibrary", title: "In your library", width: .flexible, control: false),
            MacColumns.Column(key: "actions", title: "", width: .fixed(140), control: true),
        ]
        // as a Mac before A2 wrote it (MacColumns.Prefs.saved): Year dragged wider, the two shares moved, Songs hidden
        let before = #"{"lists":{"artist.discography":{"hidden":["songs"],"points":{"year":70},"shares":{"album":1.4,"inYourLibrary":0.6}}},"version":1}"#
        let kept = try #require(MacColumns.Prefs.lists(saved: before)["artist.discography"])
        // the very string Prefs.saved writes for it (MacColumns.swift has no diff in A2, so a5e49f9e's Mac wrote this)
        #expect(MacColumns.Prefs.saved(["artist.discography": kept]) == before)
        let shown = MacColumns.shown(columns, hidden: kept.hidden)
        #expect(shown.map { columns[$0].key } == ["album", "year", "type", "inYourLibrary", "actions"])
        let drawn = shown.map { columns[$0] }
        let widths = MacColumns.widths(drawn, kept: kept, total: 1000, grow: 0)
        #expect(widths[1] == 70 && widths[2] == 120 && widths[4] == 140)
        #expect(abs(widths[0] / widths[3] - 1.4 / 0.6) < 0.0001)
        // its menu offers Type, ticked; the old order kept reads as it did
        #expect(MacColumns.menu(columns, words: columns.map(\.key), kept: kept).choices.map(\.key)
                == ["year", "type", "songs", "inYourLibrary"])
        #expect(MacColumns.menu(columns, words: columns.map(\.key), kept: kept).choices.first { $0.key == "type" }?.shown
                == true)
        #expect(MacListOrders.Discography.mac("songs:descending") == MacColumns.Sorted(key: "songs", direction: .descending))
        // and nothing kept at all: the page's own fit, Type at 120
        let fresh = MacColumns.widths(columns, kept: MacColumns.Kept(), total: 1000, grow: 0)
        #expect(fresh[2] == 120)
    }

    // MARK: Most played

    static let lastfm = [LastfmAlbum(title: "Dummy", mbid: nil, plays: 900, counted: .plays),
                         LastfmAlbum(title: "Roseland EP", mbid: nil, plays: 10, counted: .plays),
                         LastfmAlbum(title: "Dummy", mbid: "dddddddd-0000-4000-8000-000000000041", plays: 7,
                                     counted: .plays)]

    /// (A2's fix round, App Design's ruling) A single titled as an album has none of the album's plays - no number is
    /// the honest answer - and sorts with the rows that have none; the album keeps them.
    @Test func aSingleTitledAsAnAlbumHasNoneOfItsPlays() {
        let rows: [ArtistJoin.Row] = [Self.theirs(Self.realize, single: true), Self.theirs(Self.dummySingle, single: true),
                                      Self.theirs(Self.dummy, single: false), Self.theirs(Self.liveEp, single: true)]
        let plays = AlbumPlays.of(rows, lastfm: Self.lastfm, albums: [])
        // Dummy the album's 900, the Roseland EP its own (no album has its title); the Dummy single and Realize none
        #expect(plays == ["group:\(Self.dummy.id)": 900, "group:\(Self.liveEp.id)": 10])
        #expect(AlbumPlays.ordered(rows, plays: plays).map(\.key)
                == [Self.dummy, Self.liveEp, Self.realize, Self.dummySingle].map { "group:\($0.id)" })
    }

    @Test func theRuleIsJudgedOnTheRowsGiven() {
        let liveSingle = Self.group(43, "dummy", "1995", "Single", ["Live"])
        #expect(SearchAlbums.kind(liveSingle) == "Live single" && SearchAlbums.kind(Self.liveEp) == "Live ep")
        // a Live single folds to the album's title: none of its plays; two singles of a title no album has keep theirs
        let roseland = Self.group(44, "Roseland EP", "1999", "EP")
        let rows: [ArtistJoin.Row] = [Self.theirs(Self.dummy, single: false), Self.theirs(liveSingle, single: true),
                                      Self.theirs(Self.liveEp, single: true), Self.theirs(roseland, single: true)]
        #expect(AlbumPlays.of(rows, lastfm: Self.lastfm, albums: [])
                == ["group:\(Self.dummy.id)": 900, "group:\(Self.liveEp.id)": 10, "group:\(roseland.id)": 10])
        // the albums' answer out: no album in hand, so the Dummy single takes its title's plays
        #expect(AlbumPlays.of([Self.theirs(Self.dummySingle, single: true)], lastfm: Self.lastfm, albums: [])
                == ["group:\(Self.dummySingle.id)": 900])
        // an album of yours no group claims counts as an album: the Dummy single beside it has none, it has 900
        let rip = ArtistPage.Row(key: "album:rip", title: "Dummy", year: "1994", albumId: "rip", coverArt: nil, yours: true)
        #expect(AlbumPlays.of([.yours(rip), Self.theirs(Self.dummySingle, single: true)], lastfm: Self.lastfm, albums: [])
                == ["album:rip": 900])
        // a single of yours: by its release's id first (Last.fm's 7 for it), else - beside the album - none
        let mine = ArtistPage.Row(key: "album:s1", title: "Dummy", year: "1994", albumId: "s1", coverArt: nil, yours: true,
                                  type: "Single", single: true)
        let tagged = [Album(id: "s1", name: "Dummy", musicBrainzId: "dddddddd-0000-4000-8000-000000000041")]
        let both: [ArtistJoin.Row] = [.yours(mine), Self.theirs(Self.dummy, single: false)]
        #expect(AlbumPlays.of(both, lastfm: Self.lastfm, albums: tagged)
                == ["album:s1": 7, "group:\(Self.dummy.id)": 900])
        #expect(AlbumPlays.of(both, lastfm: Self.lastfm, albums: []) == ["group:\(Self.dummy.id)": 900])
    }
}
