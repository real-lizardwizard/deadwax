import Foundation
import Testing
@testable import DeadwaxCore

/// Credits on Info (slice C2 - notes/ios.md "Credits on Info, slice C2 (27 Nov)"): Fixtures/credits/answers.json is the
/// server's own route's answers, one for each level and each way the app words one (ios/scripts/credits_answers.py,
/// held to the route by tests/test_ios_credits_contract.py) - each decoded here as SongCredits and said as each device
/// says it, word for word as credits.md gives them.
enum CreditsAnswers {
    struct File: Decodable {
        struct Case: Decodable {
            let name: String
            let answer: SongCredits
        }
        let cases: [Case]
    }

    static func all() throws -> [File.Case] {
        try JSONDecoder().decode(File.self, from: Fixtures.data("credits/answers.json")).cases
    }

    /// The case whose name begins `prefix`.
    static func named(_ prefix: String) throws -> SongCredits {
        let found = try all().filter { $0.name.hasPrefix(prefix) }
        #expect(found.count == 1, "\(prefix): \(found.count) cases")
        return try #require(found.first).answer
    }

    static func rows(_ rows: [CreditsRow]) -> [String] {
        rows.map { $0.did.isEmpty ? $0.name : "\($0.name): \($0.did)" }
    }

    static func lines(_ lines: [CreditsLine]) -> [String] {
        lines.map { "\($0.label): \($0.names)" }
    }
}

@Suite struct CreditsTests {
    typealias A = CreditsAnswers

    @Test func everyLevelTheRouteAnswersIsDecoded() throws {
        let cases = try A.all()
        #expect(cases.count == 11)
        #expect(Set(cases.map(\.answer.level)) == Set(SongCredits.Level.allCases))
        #expect(SongCredits.Level.allCases.map(\.rawValue) == ["song", "album", "band", "none", "unmatched", "unavailable"])
    }

    @Test func caseOneTheSongsOwnCredits() throws {
        let credits = try A.named("song: the real sample")
        #expect(credits.year == 1980 && credits.dated == nil && credits.othersCredited)
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(phone.legend == "Credits · on this song")
        // the server's order, each credited instrument as printed
        #expect(A.rows(phone.performers) == ["Brian Johnson: lead vocals", "Phil Rudd: drums", "Cliff Williams: bass guitar",
                                             "Angus Young: lead guitar", "Malcolm Young: rhythm guitar"])
        #expect(phone.performers.allSatisfy { $0.id != nil }, "every one goes to their page")
        // Written by and Produced by, a line each; the engineers, mix and mastering held back
        let producer = credits.production[0].people.map(\.name).joined(separator: ", ")
        #expect(A.lines(phone.lines) == ["Written by: Brian Johnson, Angus Young, Malcolm Young", "Produced by: \(producer)"])
        #expect(phone.note == "From MusicBrainz" && phone.more == "5 more credits" && phone.action == nil)
        // opened in place: the rest after Produced by, the button gone
        let opened = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: true))
        #expect(A.lines(opened.lines) == A.lines(phone.lines) + [
            "Engineer: Tony Platt", "Assistant engineer: Benjamin Armbrister, Jack Nuber", "Mix: Brad Samuelsohn",
            "Remastering: George Marino"])
        #expect(opened.more == nil && opened.performers == phone.performers && opened.legend == phone.legend)
        // the Mac: everything, nothing folded away, Recorded last
        let mac = try #require(CreditsBlock.mac(.answered(credits), canEdit: true))
        #expect(mac.legend == "Credits" && mac.head == "On this song" && mac.performers == phone.performers)
        #expect(A.lines(mac.written) == ["Written by: Brian Johnson, Angus Young, Malcolm Young"])
        #expect(mac.production.map(\.label) == ["Producer", "Engineer", "Assistant engineer", "Mix", "Remastering"])
        #expect(mac.recorded == "April to May 1980" && mac.note == "From MusicBrainz" && mac.action == nil)
    }

    @Test func aSongWithWritersAndProductionAlone() throws {
        let credits = try A.named("song: its writers and production")
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: false, opened: false))
        #expect(phone.legend == "Credits · on this song" && phone.performers.isEmpty)
        #expect(phone.lines.map(\.label) == ["Written by", "Produced by"] && phone.more == "5 more credits")
        let mac = try #require(CreditsBlock.mac(.answered(credits), canEdit: false))
        #expect(mac.head == nil && mac.recorded == nil && mac.production.count == 5)
    }

    @Test func caseTwoTheAlbumsCredits() throws {
        let credits = try A.named("album: the release's performers")
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(phone.legend == "Credits · on the album")
        #expect(phone.note == "MusicBrainz lists these for the whole album, not song by song.")
        // several credits joined with commas, guest and solo kept as words, the orchestra and conductor last
        #expect(A.rows(phone.performers) == ["Ada Singer: lead vocals", "Ben Player: guitar, background vocals",
                                             "Cy Drummer: drums", "Di Keys: piano (guest)", "Eve Reed: saxophone (solo)",
                                             "Fay Baton: conductor", "The Made Strings: orchestra"])
        // a work that separates them: Music by and Words by, two lines
        #expect(A.lines(phone.lines) == ["Music by: Ada Singer, Lu Notes", "Words by: Ada Singer", "Produced by: Gus Knobs"])
        #expect(phone.more == "4 more credits")
        let mac = try #require(CreditsBlock.mac(.answered(credits), canEdit: true))
        #expect(mac.head == "On the album" && mac.recorded == "March to April 1999")
        #expect(mac.written.map(\.label) == ["Music by", "Words by"])
        #expect(mac.production.map(\.label) == ["Producer", "Executive producer", "Engineer", "Mix", "Mastering"])
    }

    @Test func theAlbumsProductionAlone() throws {
        let credits = try A.named("album: the release's own production alone")
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(phone.legend == "Credits · on the album" && phone.performers.isEmpty && phone.lines.isEmpty)
        #expect(phone.more == "3 more credits")
        let opened = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: true))
        #expect(opened.lines.map(\.label) == ["Additional engineer", "Remastering"] && opened.more == nil)
        #expect(CreditsWords.more(1) == "1 more credit" && CreditsWords.more(2) == "2 more credits")
    }

    @Test func caseThreeTheBandNeverOnThisSong() throws {
        let credits = try A.named("band: its members on the album's day")
        #expect(credits.dated == true && credits.year == 1978 && !credits.othersCredited)
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(phone.legend == "The band in 1978")
        #expect(phone.note == "MusicBrainz has no credits for this album. These were the band's members that year; "
            + "others may have played.")
        // a member nothing is known of what he played: his name alone
        #expect(A.rows(phone.performers).last == "Tam Unknown")
        let mac = try #require(CreditsBlock.mac(.answered(credits), canEdit: true))
        #expect(mac.legend == "Credits" && mac.head == "The band in 1978" && mac.recorded == nil)
        for said in [phone.legend, phone.note, mac.legend, mac.head ?? "", mac.note] {
            #expect(!said.lowercased().contains("on this song"), "\(said)")
        }
        // ruling 3: with other songs credited (the server never says so for a band, but if it did) the note is the song's
        let others = SongCredits(level: .band, year: 1978, dated: true, othersCredited: true, performers: credits.performers)
        #expect(CreditsBlock.phone(.answered(others), canEdit: true, opened: false)?.note
            == "MusicBrainz has no credits for this song. These were the band's members that year; others may have played.")
    }

    @Test func theBandWithTheYearAloneSaysWhoJoinedOrLeft() throws {
        let credits = try A.named("band: the album's year alone")
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(phone.legend == "The band in 1978")
        #expect(A.rows(phone.performers) == ["Nan Voice: lead vocals", "Rae Beat: drums, background vocals",
                                             "Pat Low: bass guitar · left 1978", "Uma Gone: guitar", "Ole Strings: guitar",
                                             "Quin Low: bass guitar · joined 1978",
                                             "Vic Guest: saxophone (additional) · joined 1978 · left 1978", "Tam Unknown"])
        #expect(CreditsWords.spoken(phone.performers[2]) == "Pat Low, bass guitar · left 1978")
        #expect(CreditsWords.spoken(phone.performers[7]) == "Tam Unknown")
    }

    @Test func theBandUndatedIsTheBandsMembers() throws {
        let credits = try A.named("band: no member's time in it dated")
        #expect(credits.dated == false)
        let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(phone.legend == "The band's members")
        // App Design's ruling (1 Dec), word for word - with other songs credited too
        let undated = "MusicBrainz has no credits for this album, and doesn't say when each member was in the band. "
            + "Everyone listed has been a member at some time; not all of them will have played on this."
        #expect(phone.note == undated)
        let mac = try #require(CreditsBlock.mac(.answered(credits), canEdit: true))
        #expect(mac.head == "The band's members" && mac.note == undated)
        let others = SongCredits(level: .band, year: 1978, dated: false, othersCredited: true, performers: credits.performers)
        #expect(CreditsBlock.phone(.answered(others), canEdit: true, opened: false)?.note == undated)
        for said in [phone.legend, phone.note, mac.legend, mac.head ?? "", mac.note] {
            #expect(!said.lowercased().contains("on this song"), "\(said)")
        }
        // a year unknown, dated or not: never "The band in" nothing
        let yearless = SongCredits(level: .band, year: nil, dated: true, performers: credits.performers)
        #expect(CreditsBlock.phone(.answered(yearless), canEdit: true, opened: false)?.legend == "The band's members")
    }

    @Test func caseFourANothingAndTheLinkBesideTheApp() throws {
        let credits = try A.named("none: nothing on the album")
        for canEdit in [false, true] {
            let phone = try #require(CreditsBlock.phone(.answered(credits), canEdit: canEdit, opened: false))
            #expect(phone.legend == "Credits" && phone.performers.isEmpty && phone.lines.isEmpty && phone.more == nil)
            #expect(phone.note == "MusicBrainz has no credits for this album yet.")
            let link = try #require(URL(string: "https://musicbrainz.org/release/c0000004-0000-4000-8000-0000000000c4"))
            #expect(phone.action == .add(link) && phone.action?.words == "Add them on MusicBrainz")
            #expect(phone.action?.page == link)
            #expect(CreditsBlock.mac(.answered(credits), canEdit: canEdit)?.action == .add(link))
        }
        // ruling 3: nothing on the song, though the album's other songs have credits
        let song = try A.named("none: nothing on the song")
        let phone = try #require(CreditsBlock.phone(.answered(song), canEdit: false, opened: false))
        #expect(phone.note == "MusicBrainz has no credits for this song yet, though it has them for other songs on this album.")
        #expect(phone.action?.words == "Add them on MusicBrainz")
    }

    @Test func caseFourBChooseAReleaseOnlyForWhoeverMayEdit() throws {
        let credits = try A.named("unmatched:")
        let editor = try #require(CreditsBlock.phone(.answered(credits), canEdit: true, opened: false))
        #expect(editor.legend == "Credits")
        #expect(editor.note == "This album isn't matched to a release, so its credits can't be looked up.")
        #expect(editor.action == .chooseRelease && editor.action?.words == "Choose a release in Edit album")
        #expect(editor.action?.page == nil)
        #expect(CreditsBlock.mac(.answered(credits), canEdit: true)?.action == .chooseRelease)
        // someone who may not edit: the note alone
        #expect(CreditsBlock.phone(.answered(credits), canEdit: false, opened: false)?.action == nil)
        #expect(CreditsBlock.mac(.answered(credits), canEdit: false)?.action == nil)
        // and no other case ever offers it
        for each in try A.all() where each.answer.level != .unmatched {
            for opened in [false, true] {
                #expect(CreditsBlock.phone(.answered(each.answer), canEdit: true, opened: opened)?.action != .chooseRelease)
            }
            #expect(CreditsBlock.mac(.answered(each.answer), canEdit: true)?.action != .chooseRelease)
        }
    }

    @Test func unavailableAndAFailureSayTheyCouldntBeLookedUp() throws {
        let credits = try A.named("unavailable:")
        #expect(CreditsAsk.state(of: credits) == .failed && CreditsAsk.state(of: nil) == .failed)
        #expect(!CreditsAsk.keeps(credits))
        for state in [CreditsAsk.state(of: credits), .failed] {
            let phone = try #require(CreditsBlock.phone(state, canEdit: true, opened: false))
            #expect(phone.legend == "Credits" && phone.note == "Credits couldn't be looked up just now.")
            #expect(phone.action == nil && phone.more == nil)
            #expect(CreditsBlock.mac(state, canEdit: true)?.note == "Credits couldn't be looked up just now.")
        }
        // on their way: the block says so, the rest of Info drawn; out of reach with nothing kept: no block
        #expect(CreditsBlock.phone(.asking, canEdit: true, opened: false)?.note == "Loading credits")
        #expect(CreditsBlock.mac(.asking, canEdit: true)?.note == "Loading credits")
        #expect(CreditsBlock.phone(.offline, canEdit: true, opened: false) == nil)
        #expect(CreditsBlock.mac(.offline, canEdit: true) == nil)
    }

    @Test func onlyTheSongsOwnCreditsSayOnThisSong() throws {
        for each in try A.all() {
            for canEdit in [false, true] {
                for opened in [false, true] {
                    let phone = try #require(CreditsBlock.phone(CreditsAsk.state(of: each.answer), canEdit: canEdit,
                                                                opened: opened))
                    #expect(phone.legend.contains("on this song") == (each.answer.level == .song), "\(each.name)")
                    #expect(!phone.note.contains("on this song"), "\(each.name)")
                }
                let mac = try #require(CreditsBlock.mac(CreditsAsk.state(of: each.answer), canEdit: canEdit))
                #expect((mac.head == "On this song") == (each.answer.level == .song && !each.answer.performers.isEmpty),
                        "\(each.name)")
            }
        }
    }

    @Test func theWordsAreCreditsMds() {
        #expect(CreditsWords.credits == "Credits")
        #expect(CreditsWords.onThisSong == "Credits · on this song" && CreditsWords.onTheAlbum == "Credits · on the album")
        #expect(CreditsWords.bandIn(1980) == "The band in 1980" && CreditsWords.bandsMembers == "The band's members")
        #expect(CreditsWords.songsOwn == "On this song" && CreditsWords.production == "Production")
        #expect(CreditsWords.producedBy == "Produced by" && CreditsWords.recorded == "Recorded")
        #expect(CreditsWords.fromMusicBrainz == "From MusicBrainz")
        #expect(CreditsWords.albumWide == "MusicBrainz lists these for the whole album, not song by song.")
        #expect(CreditsWords.bandForTheAlbum
            == "MusicBrainz has no credits for this album. These were the band's members that year; others may have played.")
        #expect(CreditsWords.bandForTheSong
            == "MusicBrainz has no credits for this song. These were the band's members that year; others may have played.")
        #expect(CreditsWords.bandUndated == "MusicBrainz has no credits for this album, and doesn't say when each member "
            + "was in the band. Everyone listed has been a member at some time; not all of them will have played on this.")
        #expect(CreditsWords.nothingOnTheAlbum == "MusicBrainz has no credits for this album yet.")
        #expect(CreditsWords.nothingOnTheSong
            == "MusicBrainz has no credits for this song yet, though it has them for other songs on this album.")
        #expect(CreditsWords.unmatched == "This album isn't matched to a release, so its credits can't be looked up.")
        #expect(CreditsWords.unavailable == "Credits couldn't be looked up just now.")
        #expect(CreditsWords.addThem == "Add them on MusicBrainz")
        #expect(CreditsWords.chooseRelease == "Choose a release in Edit album")
        #expect(CreditsWords.joined(1980) == "joined 1980" && CreditsWords.left(1980) == "left 1980")
        #expect(SongInfoWords.songInfo == "Song info" && SongInfoWords.symbol == AlbumInfoWords.symbol)
    }

    @Test func theAnswerIsReadLeniently() throws {
        func read(_ json: String) throws -> SongCredits {
            try JSONDecoder().decode(SongCredits.self, from: Data(json.utf8))
        }
        // a level this app doesn't know is no answer: asked again next open, as a failure is
        #expect(throws: (any Error).self) { try read(#"{"level": "track", "performers": []}"#) }
        #expect(throws: (any Error).self) { try read(#"{"performers": []}"#) }
        let said = try read(#"""
            {"level": "song", "year": 1980, "dated": null, "others_credited": true,
             "performers": [{"id": "not-an-id", "name": " Ada ", "did": ["vocals", " "], "joined": null, "left": null},
                            {"id": "AAAAAAAA-0000-4000-8000-000000000001", "name": "  ", "did": []},
                            {"id": "aaaaaaaa-0000-4000-8000-000000000001", "name": "Ben", "did": ["drums"], "joined": 1980},
                            7],
             "written": [{"job": "Written by", "people": []}, {"job": "Written by", "people": [{"id": null, "name": "Ada"}]}],
             "production": [{"job": " ", "people": [{"id": null, "name": "Cy"}]}],
             "recorded": {"begin": "1980-04", "end": null, "words": "  "},
             "source_url": "https://musicbrainz.org/release/x"}
            """#)
        #expect(said.performers == [CreditPerformer(id: nil, name: "Ada", did: ["vocals"]),
                                    CreditPerformer(id: "aaaaaaaa-0000-4000-8000-000000000001", name: "Ben", did: ["drums"],
                                                    joined: 1980)])
        #expect(said.written == [CreditJob(job: "Written by", people: [CreditPerson(name: "Ada")])])
        #expect(said.production.isEmpty && said.recorded?.words == nil && said.recorded?.begin == "1980-04")
        #expect(said.sourceURL == "https://musicbrainz.org/release/x")
        // the link only an https address on musicbrainz.org itself
        for refused in ["http://musicbrainz.org/release/x", "https://musicbrainz.org.evil.com/x", "https://evil.com/x",
                        "https://me@musicbrainz.org/x", "https://me:pw@musicbrainz.org/x", "musicbrainz.org/x",
                        "https://musicbrainz%2Eorg/x", "javascript:alert(1)", ""] {
            #expect(CreditsLink.checked(refused) == nil, "\(refused)")
        }
        #expect(CreditsLink.checked("https://MusicBrainz.org/release/x") == "https://MusicBrainz.org/release/x")
        let away = SongCredits(level: .none, sourceURL: "https://evil.com/release/x")
        #expect(away.sourceURL == nil && CreditsBlock.phone(.answered(away), canEdit: true, opened: false)?.action == nil)
    }

    @Test func onlyTheNewestAskDrawsForTheSongShown() throws {
        let first = try A.named("song: the real sample")
        let second = try A.named("album: the release's performers")
        // (each mutating call made outside the macros, which take what they check as values)
        var showing = CreditsAsk.Showing()
        let aAsked = showing.show("so-a", kept: nil, online: true)
        let a = try #require(aAsked)
        #expect(showing.state(for: "so-a") == .asking && showing.state(for: "so-b") == nil)
        // the song changed mid-ask: the new one asked
        let bAsked = showing.show("so-b", kept: nil, online: true)
        let b = try #require(bAsked)
        #expect(a != b && showing.state(for: "so-a") == nil && showing.state(for: "so-b") == .asking)
        // the old song's answer, come late, never draws
        var landed = showing.land(a, songID: "so-a", first)
        #expect(!landed)
        #expect(showing.state(for: "so-b") == .asking && showing.state(for: "so-a") == nil)
        // nor an answer for another song under the newest ask's number
        landed = showing.land(b, songID: "so-a", first)
        #expect(!landed)
        landed = showing.land(b, songID: "so-b", second)
        #expect(landed)
        #expect(showing.state(for: "so-b") == .answered(second))
        // a later answer to the old ask still never replaces it
        landed = showing.land(a, songID: "so-a", first)
        #expect(!landed && showing.state(for: "so-b") == .answered(second))
        // a failure draws as one
        let cAsked = showing.show("so-c", kept: nil, online: true)
        let c = try #require(cAsked)
        landed = showing.land(c, songID: "so-c", nil)
        #expect(landed && showing.state(for: "so-c") == .failed)
        // kept: drawn at once, nothing asked; out of reach with nothing kept: no block, nothing asked
        var asked = showing.show("so-a", kept: first, online: false)
        #expect(asked == nil && showing.state(for: "so-a") == .answered(first))
        asked = showing.show("so-d", kept: nil, online: false)
        #expect(asked == nil && showing.state(for: "so-d") == .offline)
        // an ask begun before a kept answer was drawn lands nothing over it
        let eAsked = showing.show("so-e", kept: nil, online: true)
        let e = try #require(eAsked)
        asked = showing.show("so-e", kept: second, online: true)
        #expect(asked == nil)
        landed = showing.land(e, songID: "so-e", first)
        #expect(!landed && showing.state(for: "so-e") == .answered(second))
    }

    @Test func everyAnswerIsKeptForTheRunButUnavailableAndAFailure() throws {
        var kept = CreditsAsk.Kept()
        for each in try A.all() {
            kept.keep(each.name, each.answer)
            #expect((kept.answer(each.name) == nil) == (each.answer.level == .unavailable), "\(each.name)")
        }
        kept.keep("failed", nil)
        #expect(kept.answer("failed") == nil && kept.count == 10)
        // an answer kept again stays one entry; the newest `most` kept, the oldest let go first
        let answer = SongCredits(level: .none)
        var many = CreditsAsk.Kept()
        for index in 0...CreditsAsk.Kept.most {
            many.keep("so-\(index)", answer)
        }
        many.keep("so-\(CreditsAsk.Kept.most)", answer)
        #expect(many.count == CreditsAsk.Kept.most && many.answer("so-0") == nil && many.answer("so-1") == answer)
    }

    /// (C2's review) Out of reach with nothing kept: no block from Info's first frame - never "Loading credits" until
    /// the task begins.
    @Test func outOfReachWithNothingKeptDrawsNoBlockFromTheFirstFrame() throws {
        let kept = try A.named("song: the real sample")
        let other = try A.named("album: the release's performers")
        #expect(CreditsAsk.drawn(shown: nil, kept: nil, online: false) == .offline)
        #expect(CreditsBlock.phone(CreditsAsk.drawn(shown: nil, kept: nil, online: false), canEdit: true, opened: false) == nil)
        #expect(CreditsBlock.mac(CreditsAsk.drawn(shown: nil, kept: nil, online: false), canEdit: true) == nil)
        // in reach: "Loading credits" until the answer, as before
        #expect(CreditsAsk.drawn(shown: nil, kept: nil, online: true) == .asking)
        // an answer kept is drawn at once, in reach or not
        for online in [false, true] {
            #expect(CreditsAsk.drawn(shown: nil, kept: kept, online: online) == .answered(kept))
        }
        // what this Info showed the song stands - but its asking, out of reach now, is no block (or what is kept)
        #expect(CreditsAsk.drawn(shown: .answered(other), kept: kept, online: false) == .answered(other))
        #expect(CreditsAsk.drawn(shown: .failed, kept: nil, online: false) == .failed)
        #expect(CreditsAsk.drawn(shown: .asking, kept: nil, online: true) == .asking)
        #expect(CreditsAsk.drawn(shown: .asking, kept: nil, online: false) == .offline)
        #expect(CreditsAsk.drawn(shown: .asking, kept: kept, online: false) == .answered(kept))
    }

    /// (C2's review) An album written (Edit album - a release chosen, its tags) lets go of every answer kept for its
    /// songs: an "isn't matched" note never outlives the release chosen, nor a release's credits the one after it.
    @Test func anAlbumWrittenLetsGoOfItsSongsAnswers() throws {
        let unmatched = try A.named("unmatched:")
        let song = try A.named("song: the real sample")
        var kept = CreditsAsk.Kept()
        kept.keep("so-1", unmatched, album: "al-1", writes: 0)
        kept.keep("so-2", unmatched, album: "al-1", writes: 0)
        kept.keep("so-3", song, album: "al-2", writes: 0)
        kept.keep("so-4", song)
        // the album's writes as they were: nothing let go
        kept.written(album: "al-1", writes: 0)
        #expect(kept.answer("so-1") == unmatched && kept.count == 4)
        // written: its songs' answers let go, another album's and a song kept with none kept
        kept.written(album: "al-1", writes: 1)
        #expect(kept.answer("so-1") == nil && kept.answer("so-2") == nil)
        #expect(kept.answer("so-3") == song && kept.answer("so-4") == song && kept.count == 2)
        // an ask begun before the write, answered after it: from before it, not kept
        kept.keep("so-1", unmatched, album: "al-1", writes: 0)
        #expect(kept.answer("so-1") == nil)
        // asked after it: kept, until the album is written again (Edit album's second, once Navidrome has scanned)
        kept.keep("so-1", song, album: "al-1", writes: 1)
        #expect(kept.answer("so-1") == song)
        kept.written(album: "al-1", writes: 2)
        #expect(kept.answer("so-1") == nil && kept.count == 2)
        // and the oldest let go first still counts only what is kept
        var many = CreditsAsk.Kept()
        for index in 0..<CreditsAsk.Kept.most {
            many.keep("so-\(index)", song, album: index == 0 ? "al-1" : "al-2", writes: 0)
        }
        many.written(album: "al-1", writes: 1)
        many.keep("so-new", song, album: "al-2", writes: 0)
        #expect(many.count == CreditsAsk.Kept.most && many.answer("so-1") == song && many.answer("so-new") == song)
    }
}
