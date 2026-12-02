import Foundation
import Testing
@testable import DeadwaxCore

/// (Last.fm, slice A4 - lastfm.md 3.9 and 4's A4) About at the foot of the artist and album pages: describe.sim's rules
/// that apply, ported - the words, the link only to its own host, the kept minute, the newest answer - and the app's
/// own: the answer read loosely, what each page asks by and when, and the route asked with only what it takes. (Info's
/// About is AboutTests'; this block is AboutBlock.)
@Suite struct AboutBlockTests {
    static let artist = "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11"
    static let group = "48140466-cff6-3222-bd55-63c27e43190d"
    static let release = "a0f0dbb7-4ea8-4b04-a3cb-0d8a1a8e3b26"

    static func drawn(_ text: String?, _ source: AboutBlock.Source? = .lastfm, url: String? = nil,
                      subtitle: String? = nil) -> AboutBlock.Drawn {
        AboutBlock.Drawn(paragraph: text.map { AboutBlock.Paragraph(text: $0, source: source ?? .lastfm, url: url) },
                         subtitle: subtitle)
    }

    static func read(_ json: String) throws -> DescribeAnswer {
        try JSONDecoder().decode(DescribeAnswer.self, from: Data(json.utf8))
    }

    // MARK: the words (describe.sim: SOURCE_WORDS, MORE, LESS)

    @Test func theWordsAreDescribesOwn() {
        #expect(AboutWords.heading == "About")
        #expect(AboutWords.more == "More")
        #expect(AboutWords.less == "Less")
        #expect(AboutWords.source(.wikipedia) == "From Wikipedia")
        #expect(AboutWords.source(.lastfm) == "More on Last.fm")
        #expect(AboutWords.moreWords == "More\u{2026}")
        // VoiceOver: every word - the lines hide only what is drawn; (A4's review) the heading is an element of
        // its own, a header, so the words don't say it again
        let whole = Self.drawn("Portishead are an English band formed in 1991 in Bristol.", subtitle: "English band")
        #expect(AboutWords.spoken(whole) == "English band, Portishead are an English band formed in 1991 in Bristol.")
        #expect(AboutWords.spoken(Self.drawn("Words.")) == "Words.")
        #expect(AboutWords.spoken(Self.drawn(nil, subtitle: "1994 studio album by Portishead"))
            == "1994 studio album by Portishead")
        // Wikipedia's credit read with the words when it is words; a link is an action of its own, said by its name
        #expect(AboutWords.spoken(Self.drawn("Words.", .wikipedia)) == "Words., From Wikipedia")
        #expect(AboutWords.spoken(Self.drawn("Words.", .wikipedia, url: "https://en.wikipedia.org/wiki/X")) == "Words.")
        #expect(AboutWords.spoken(Self.drawn("Words.", .lastfm, url: "https://www.last.fm/music/X")) == "Words.")
    }

    // MARK: (A4's review) the credit: Wikipedia's always, Last.fm's only with its link

    @Test func wikipediasCreditIsNeverLeftOut() {
        let wikipedia = "https://en.wikipedia.org/wiki/Dummy_(album)"
        #expect(AboutBlock.credited(Self.drawn("W.", .wikipedia, url: wikipedia).paragraph) == .wikipedia)
        // no link, or one that wouldn't go where it says: the credit still drawn, as words
        #expect(AboutBlock.credited(Self.drawn("W.", .wikipedia).paragraph) == .wikipedia)
        #expect(AboutBlock.credited(Self.drawn("W.", .wikipedia, url: "https://evil.example/wiki/X").paragraph)
            == .wikipedia)
        // Last.fm's only with its link: Navidrome's words come as `lastfm` too, and may be Deezer's
        #expect(AboutBlock.credited(Self.drawn("W.", .lastfm, url: "https://www.last.fm/music/X").paragraph) == .lastfm)
        #expect(AboutBlock.credited(Self.drawn("W.", .lastfm).paragraph) == nil)
        #expect(AboutBlock.credited(Self.drawn("W.", .lastfm, url: "https://evil.example/").paragraph) == nil)
        #expect(AboutBlock.credited(nil) == nil)
        #expect(AboutBlock.credited(Self.drawn(nil, subtitle: "English band").paragraph) == nil)
    }

    // MARK: what is drawn of an answer (describe.sim: descriptionOf)

    @Test func anAnswerWithNoWordsDrawsNoBlock() {
        #expect(AboutBlock.of(nil) == nil)
        #expect(AboutBlock.of(DescribeAnswer()) == nil)
        #expect(AboutBlock.of(DescribeAnswer(text: "  \n ", source: "lastfm", subtitle: " ")) == nil)
        // words of a source this doesn't know, with no subtitle: nothing to draw
        #expect(AboutBlock.of(DescribeAnswer(text: "Words.", source: "deezer")) == nil)
        #expect(AboutBlock.of(DescribeAnswer(text: "Words.", source: nil)) == nil)
        // the subtitle alone heads a block of its own; words of an unknown source are left out of it
        #expect(AboutBlock.of(DescribeAnswer(text: "Words.", source: "deezer", subtitle: " English band "))
            == Self.drawn(nil, subtitle: "English band"))
        // trimmed as the web trims
        #expect(AboutBlock.of(DescribeAnswer(text: "\n Portishead are a band. \t", source: "wikipedia",
                                             url: "https://en.wikipedia.org/wiki/Portishead_(band)"))
            == Self.drawn("Portishead are a band.", .wikipedia, url: "https://en.wikipedia.org/wiki/Portishead_(band)"))
    }

    // MARK: the link only to its own host (describe.sim: linkFits)

    @Test func theLinkGoesOnlyToItsOwnHost() {
        let lastfm = ["https://www.last.fm/music/Portishead", "https://last.fm/music/Portishead",
                      "https://www.last.fm/music/Sigur+R%C3%B3s", "https://www.last.fm:443/music/X"]
        for link in lastfm { #expect(AboutBlock.link(.lastfm, link) == link, "\(link)") }
        // (A4's review) an `@` in the title is the page's own; only a name or password before the host is refused
        let wikipedia = ["https://en.wikipedia.org/wiki/Dummy_(album)", "https://en.wikipedia.org/wiki/Sigur_R%C3%B3s",
                         "https://EN.Wikipedia.org/wiki/Dummy_(album)", "https://en.wikipedia.org/wiki/@Home",
                         "https://en.wikipedia.org/wiki/Me@Home_(album)"]
        for link in wikipedia { #expect(AboutBlock.link(.wikipedia, link) == link, "\(link)") }
        // each source's link to the other's host, or anyone else's, is no link
        let refused: [(AboutBlock.Source, String)] = [
            (.lastfm, "https://en.wikipedia.org/wiki/Portishead_(band)"),
            (.wikipedia, "https://www.last.fm/music/Portishead"),
            (.lastfm, "http://www.last.fm/music/Portishead"), (.wikipedia, "http://en.wikipedia.org/wiki/Dummy"),
            (.lastfm, "https://notlast.fm/x"), (.lastfm, "https://a@last.fm/x"),
            (.lastfm, "https://evil.com%2elast.fm/"), (.lastfm, "https://%6Cast.fm/x"),
            (.wikipedia, "https://de.wikipedia.org/wiki/Portishead"), (.wikipedia, "https://en.m.wikipedia.org/wiki/Dummy"),
            (.wikipedia, "https://wikipedia.org/wiki/Dummy"), (.wikipedia, "https://en.wikipedia.org.evil.com/wiki/Dummy"),
            (.wikipedia, "https://en.wikipedia.org@evil.com/wiki/Dummy"), (.wikipedia, "https://evil.com/en.wikipedia.org"),
            (.wikipedia, "https://someone@en.wikipedia.org/wiki/Dummy"),
            (.wikipedia, "https://someone:secret@en.wikipedia.org/wiki/Dummy"),
            (.wikipedia, "https://:secret@en.wikipedia.org/wiki/Dummy"), (.wikipedia, "https://@en.wikipedia.org/wiki/X"),
            (.wikipedia, "https://evil.example\\.en.wikipedia.org/x"), (.wikipedia, "https://en%2ewikipedia.org/x"),
            (.wikipedia, "https://en.wikipedia.org/wiki/Sigur_Rós"), (.wikipedia, "javascript:alert(1)"),
            (.wikipedia, "https://en.wikipedia.org/" + String(repeating: "a", count: AboutBlock.linkMost)),
            (.wikipedia, ""), (.lastfm, ""),
        ]
        for (source, link) in refused { #expect(AboutBlock.link(source, link) == nil, "\(source) \(link)") }
        #expect(AboutBlock.link(.wikipedia, nil) == nil)
        // the paragraph is still drawn - without its link
        let drawn = AboutBlock.of(DescribeAnswer(text: "Words.", source: "wikipedia", url: "https://evil.example/wiki/X"))
        #expect(drawn == Self.drawn("Words.", .wikipedia, url: nil))
        #expect(AboutBlock.url(drawn?.paragraph) == nil)
        let opened = AboutBlock.of(DescribeAnswer(text: "Words.", source: "lastfm", url: "https://www.last.fm/music/Portishead"))
        #expect(AboutBlock.url(opened?.paragraph) == URL(string: "https://www.last.fm/music/Portishead"))
        // a paragraph made by hand with a link to elsewhere opens nothing either: url() checks again
        #expect(AboutBlock.url(AboutBlock.Paragraph(text: "x", source: .lastfm, url: "https://evil.example/")) == nil)
        #expect(AboutBlock.linkMost == 2048)
    }

    // MARK: the answer, read loosely

    @Test func theAnswerIsReadLoosely() throws {
        let whole = try Self.read(#"{"text": "Words.", "source": "lastfm", "url": "https://www.last.fm/music/X", "subtitle": "English band", "unavailable": false}"#)
        #expect(whole == DescribeAnswer(text: "Words.", source: "lastfm", url: "https://www.last.fm/music/X",
                                        subtitle: "English band", unavailable: false))
        // src/descriptions.py NONE: every field null - a sure "none"
        let none = try Self.read(#"{"text": null, "source": null, "url": null, "subtitle": null, "unavailable": false}"#)
        #expect(none == DescribeAnswer())
        #expect(AboutBlock.of(none) == nil)
        // a part of another type is absent; an answer that doesn't say it is whole is taken as not
        let odd = try Self.read(#"{"text": 12, "source": ["lastfm"], "url": {}, "subtitle": true}"#)
        #expect(odd == DescribeAnswer(unavailable: true))
        #expect(try Self.read(#"{"unavailable": "no"}"#).unavailable)
        #expect(try Self.read(#"{"text": "x", "source": "wikipedia", "unavailable": true}"#).unavailable)
    }

    // MARK: what is asked

    @Test func theAskTakesOnlyWhatTheRouteTakes() throws {
        let ask = try #require(AboutBlock.Ask(kind: .artist, mbid: " 8F6BD1E4-FBE1-4F50-AA9B-94C450EC0F11 ",
                                              navidromeId: "  ar-1  "))
        #expect(ask.mbid == Self.artist)
        #expect(ask.navidromeId == "ar-1")
        #expect(ask.key == "artist|\(Self.artist)|ar-1")
        #expect(ask.query.map(\.0) == ["mbid", "navidrome_id"])
        #expect(ask.query.map(\.1) == [Self.artist, "ar-1"])
        // a part the route wouldn't take is left out, never sent
        let idOnly = try #require(AboutBlock.Ask(kind: .album, mbid: "not-an-id", navidromeId: "al-9"))
        #expect(idOnly.mbid == nil && idOnly.query.map(\.0) == ["navidrome_id"])
        #expect(idOnly.key == "album||al-9")
        let long = String(repeating: "x", count: AboutBlock.idMost + 1)
        let mbidOnly = try #require(AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: long))
        #expect(mbidOnly.navidromeId == nil && mbidOnly.query.map(\.0) == ["mbid"])
        #expect(AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: String(repeating: "x", count: AboutBlock.idMost))?
            .navidromeId?.count == AboutBlock.idMost)
        // with neither, nothing is asked
        #expect(AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: nil) == nil)
        #expect(AboutBlock.Ask(kind: .album, mbid: "", navidromeId: "   ") == nil)
        #expect(AboutBlock.Ask(kind: .album, mbid: "x", navidromeId: long) == nil)
        // the same ids under the other kind are another question
        #expect(AboutBlock.Ask(kind: .artist, mbid: Self.group, navidromeId: nil)?.key
            != AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: nil)?.key)
    }

    @Test func theRouteIsAskedWithOnlyWhatThereIs() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/describe/artist", 200,
                         #"{"text": "Words.", "source": "lastfm", "url": null, "subtitle": null, "unavailable": false}"#)
        transport.answer("/deadwax/describe/album", 200,
                         #"{"text": null, "source": null, "url": null, "subtitle": "1994 studio album", "unavailable": true}"#)
        let artist = try await deadwax.describe(try #require(AboutBlock.Ask(kind: .artist, mbid: Self.artist,
                                                                            navidromeId: "ar-1")))
        #expect(artist.text == "Words." && !artist.unavailable)
        let sent = try #require(transport.last)
        #expect(sent.method == "GET")
        #expect(sent.url.path == "/deadwax/describe/artist")
        #expect(URLComponents(url: sent.url, resolvingAgainstBaseURL: false)?.queryItems
            == [URLQueryItem(name: "mbid", value: Self.artist), URLQueryItem(name: "navidrome_id", value: "ar-1")])
        let album = try await deadwax.describe(try #require(AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-9")))
        #expect(album.subtitle == "1994 studio album" && album.unavailable)
        #expect(try #require(transport.last).url.path == "/deadwax/describe/album")
        #expect(try #require(transport.last).url.query == "navidrome_id=al-9")
        #expect(Routes.all.contains(Routes.describeArtist) && Routes.all.contains(Routes.describeAlbum))
        // nothing waits on the block: it is given the facts' time to land late rather than fail
        #expect(deadwax.request(Routes.describeArtist).timeout == Routes.timeouts[Routes.artistFacts])
        #expect(deadwax.request(Routes.describeAlbum).timeout == Routes.timeouts[Routes.artistFacts])
    }

    // MARK: when each page asks

    @Test func theArtistPageAsksOnceWhoTheyAreIsSettled() {
        func question(answered: Bool = true, gone: Bool = false, mbid: String? = Self.artist, indexKnown: Bool = true,
                      waited: Bool = false, factsSettled: Bool = true) -> AboutBlock.Question {
            AboutBlock.artist(answered: answered, gone: gone, navidromeId: "ar-1", mbid: mbid, indexKnown: indexKnown,
                              waited: waited, factsSettled: factsSettled)
        }
        let both = AboutBlock.Question.ask(AboutBlock.Ask(kind: .artist, mbid: Self.artist, navidromeId: "ar-1")!)
        #expect(question() == both)
        // their answer not in hand: unsettled; gone from Navidrome: nothing
        #expect(question(answered: false) == .unsettled)
        #expect(question(gone: true) == .nothing)
        // an id known: asked once MusicBrainz has said who they are (or failed to) - the lookup deadwax shares
        #expect(question(factsSettled: false) == .unsettled)
        #expect(question(indexKnown: false, factsSettled: true) == both)
        // no id: the library's folders may still say, until they answer or have been waited for
        #expect(question(mbid: nil, indexKnown: false) == .unsettled)
        let byId = AboutBlock.Question.ask(AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: "ar-1")!)
        #expect(question(mbid: nil, indexKnown: false, waited: true) == byId)
        #expect(question(mbid: nil, factsSettled: false) == byId)
        #expect(question(mbid: "not-one", indexKnown: true) == byId)
        #expect(AboutBlock.artist(answered: true, gone: false, navidromeId: " ", mbid: nil, indexKnown: true,
                                  waited: false, factsSettled: true) == .nothing)
    }

    @Test func theAlbumPageAsksByItsReleaseGroupAndNavidromesId() {
        let index = OwnedIndex([
            OwnedAlbum(path: "P/Dummy (no group)", releaseMbid: Self.release),
            OwnedAlbum(path: "P/Dummy", releaseMbid: Self.release, releaseGroupMbid: Self.group.uppercased()),
            OwnedAlbum(path: "P/Other", releaseMbid: "11111111-2222-3333-4444-555555555555",
                       releaseGroupMbid: "66666666-7777-8888-9999-000000000000"),
        ])
        func question(answered: Bool = true, gone: Bool = false, id: String? = "al-9", release: String? = Self.release,
                      storeGroup: String? = nil, index: OwnedIndex? = index,
                      ownedSettled: Bool = false) -> AboutBlock.Question {
            AboutBlock.album(answered: answered, gone: gone, navidromeId: id, release: release, storeGroup: storeGroup,
                             index: index, ownedSettled: ownedSettled)
        }
        // the group the first folder naming one says, lowercased as the route takes it, and Navidrome's id
        #expect(question() == .ask(AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: "al-9")!))
        #expect(question(ownedSettled: true) == question())
        #expect(question(release: Self.release.uppercased()) == question())
        #expect(question(answered: false) == .unsettled)
        #expect(question(gone: true) == .nothing)
        // (A4's review) a pressing to look up and no word of the folders in hand - /library/owned still out, or not yet
        // asked: unsettled, however long; asked by Navidrome's id alone only once it has answered without one, or failed
        #expect(question(index: nil) == .unsettled)
        let byId = AboutBlock.Question.ask(AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-9")!)
        #expect(question(index: nil, ownedSettled: true) == byId)
        // the id bridge's group, the web's own source, first - at once, the folders unasked, or naming another
        let bridged = "77777777-7777-7777-7777-777777777777"
        let byBridge = AboutBlock.Question.ask(AboutBlock.Ask(kind: .album, mbid: bridged, navidromeId: "al-9")!)
        #expect(question(storeGroup: bridged.uppercased(), index: nil) == byBridge)
        #expect(question(storeGroup: bridged) == byBridge)
        #expect(question(release: nil, storeGroup: bridged, index: nil) == byBridge)
        // a bridge with no group, or one not of MusicBrainz's shape, says nothing: the folders as before
        #expect(question(storeGroup: "", index: nil) == .unsettled)
        #expect(question(storeGroup: "not-one") == question())
        #expect(question(answered: false, storeGroup: bridged) == .unsettled)
        #expect(question(gone: true, storeGroup: bridged) == .nothing)
        // no pressing: nothing to wait for
        #expect(question(release: nil, index: nil) == byId)
        #expect(question(release: "22222222-2222-2222-2222-222222222222") == byId)
        // with neither id, nothing is asked
        #expect(question(id: nil, release: nil) == .nothing)
        #expect(question(id: "", release: "22222222-2222-2222-2222-222222222222") == .nothing)
        #expect(question(id: nil) == .ask(AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: nil)!))
    }

    /// (A4's review) The album page as it settles - the album, then the library's folders after their ask - draws
    /// one answer, never Navidrome's words and then Last.fm's in their place.
    @Test func theAlbumPageDrawsOneAnswerNeverTwo() {
        let index = OwnedIndex([OwnedAlbum(path: "P/Dummy", releaseMbid: Self.release, releaseGroupMbid: Self.group)])
        let byGroup = AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: "al-9")!
        let byId = AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-9")!
        let answers = [byGroup.key: Self.drawn("Last.fm's words.", subtitle: "1994 studio album by Portishead"),
                       byId.key: Self.drawn("Navidrome's words.")]
        // each moment: the album in hand, the folders' word (none yet; asked and out; answered), the bridge's group
        typealias Moment = (album: Bool, index: OwnedIndex?, settled: Bool, bridge: String?)
        func run(_ moments: [Moment]) -> (asked: [String], drawn: [AboutBlock.Drawn]) {
            var kept = AboutBlock.Kept()
            var showing = AboutBlock.Showing()
            var asked: [String] = []
            var drawn: [AboutBlock.Drawn] = []
            for (n, moment) in moments.enumerated() {
                let now = Double(n)
                let question = AboutBlock.album(answered: moment.album, gone: false, navidromeId: "al-9",
                                                release: moment.album ? Self.release : nil, storeGroup: moment.bridge,
                                                index: moment.index, ownedSettled: moment.settled)
                showing.update(page: "me|al-9", question: question, kept: &kept, own: nil, now: now)
                if let ask = AboutBlock.asks(question, kept: &kept, now: now) {
                    // deadwax answers before the next moment
                    asked.append(ask.key)
                    kept.keep(ask.key, answers[ask.key], unsure: false, now: now)
                    showing.update(page: "me|al-9", question: question, kept: &kept, own: (ask.key, answers[ask.key]),
                                   now: now)
                }
                if let now = showing.drawn(for: "me|al-9"), drawn.last != now { drawn.append(now) }
            }
            return (asked, drawn)
        }
        // opened cold: the album lands, /library/owned is asked and out for longer than the old 1.5 s, then answers
        let cold = run([(false, nil, false, nil), (true, nil, false, nil), (true, nil, false, nil),
                        (true, nil, false, nil), (true, index, true, nil), (true, index, true, nil)])
        #expect(cold.asked == [byGroup.key])
        #expect(cold.drawn == [answers[byGroup.key]!])
        // the bridge's group in hand: asked at once, and the folders landing later ask nothing more
        let bridged = run([(true, nil, false, Self.group), (true, index, true, Self.group)])
        #expect(bridged.asked == [byGroup.key] && bridged.drawn == [answers[byGroup.key]!])
        // the folders' ask failed (or named no group): Navidrome's id alone, once
        let failed = run([(true, nil, false, nil), (true, nil, true, nil), (true, nil, true, nil)])
        #expect(failed.asked == [byId.key] && failed.drawn == [answers[byId.key]!])
    }

    /// (A4's review) Each question has its own token - the page's task asks again on a new one - an ask's its key.
    @Test func eachQuestionHasATokenOfItsOwn() {
        let one = AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: "al-9")!
        let other = AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-9")!
        let artist = AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: "al-9")!
        let tokens = [AboutBlock.Question.unsettled, .nothing, .ask(one), .ask(other), .ask(artist)].map(\.token)
        #expect(Set(tokens).count == tokens.count)
        #expect(AboutBlock.Question.ask(one).token == one.key)
        #expect(AboutBlock.Question.ask(other).token == other.key)
        #expect(AboutBlock.Question.ask(one).key == one.key)
        #expect(AboutBlock.Question.unsettled.key == nil && AboutBlock.Question.nothing.key == nil)
    }

    // MARK: the kept minute (describe.sim: keepDescription, keptDescription, UNSURE_KEPT_MS)

    @Test func anUnsureAnswerIsKeptAMinuteAndASureOneTheSession() {
        #expect(AboutBlock.unsureKeptMs == 60_000)
        #expect(AboutBlock.kept == 200)
        var kept = AboutBlock.Kept()
        let words = Self.drawn("Words.")
        kept.keep("sure", words, unsure: false, now: 1_000)
        kept.keep("unsure", words, unsure: true, now: 1_000)
        kept.keep("failed", nil, unsure: true, now: 1_000)
        kept.keep("none", nil, unsure: false, now: 1_000)
        let ask = AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: "ar-1")!
        kept.keep(ask.key, words, unsure: true, now: 1_000)
        #expect(kept.found("unsure", now: 60_999) == .some(words))
        #expect(kept.found("failed", now: 60_999) == .some(nil))
        #expect(AboutBlock.asks(.ask(ask), kept: &kept, now: 60_999) == nil)
        // its minute over: as if never kept - asked again
        #expect(kept.found("unsure", now: 61_000) == nil)
        #expect(kept.found("failed", now: 61_000) == nil)
        #expect(AboutBlock.asks(.ask(ask), kept: &kept, now: 61_000) == ask)
        // a sure answer - a description or "none" - for the session
        #expect(kept.found("sure", now: 1_000_000_000) == .some(words))
        #expect(kept.found("none", now: 1_000_000_000) == .some(nil))
        #expect(kept.found("never", now: 0) == nil)
        // a sure answer over an unsure one is kept for the session; an unsure one over a sure one a minute
        kept.keep("unsure", words, unsure: false, now: 2_000)
        #expect(kept.found("unsure", now: 1_000_000) == .some(words))
        kept.keep("sure", nil, unsure: true, now: 2_000)
        #expect(kept.found("sure", now: 62_000) == nil)
    }

    @Test func theSessionKeepsTheMostRecentlyUsed() {
        var kept = AboutBlock.Kept()
        for n in 0..<AboutBlock.kept { kept.keep("k\(n)", nil, unsure: false, now: 0) }
        // read: the most recently used, so the oldest unread goes first
        #expect(kept.found("k0", now: 0) == .some(nil))
        kept.keep("new", nil, unsure: false, now: 0)
        #expect(kept.count == AboutBlock.kept)
        #expect(kept.found("k0", now: 0) != nil)
        #expect(kept.found("k1", now: 0) == nil)
        // each page's last question, the most recent `kept` pages
        kept.remember(page: "p0", key: "a")
        kept.remember(page: "p0", key: "b")
        #expect(kept.pageKey("p0") == "b")
        for n in 1...AboutBlock.kept { kept.remember(page: "p\(n)", key: "x") }
        #expect(kept.pageKey("p0") == nil)
        #expect(kept.pageKey("p\(AboutBlock.kept)") == "x")
    }

    // MARK: the newest answer (describe.sim: useDescription's rules)

    @Test func onlyTheAnswerToThePagesQuestionNowDraws() {
        var kept = AboutBlock.Kept()
        var showing = AboutBlock.Showing()
        let first = AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: "ar-1")!
        let second = AboutBlock.Ask(kind: .artist, mbid: Self.artist, navidromeId: "ar-1")!
        let old = Self.drawn("By Navidrome's id.")
        let new = Self.drawn("By their MusicBrainz id.")
        // asked: nothing yet, not settled
        showing.update(page: "me|ar-1", question: .ask(first), kept: &kept, own: nil, now: 0)
        #expect(showing.drawn == nil && !showing.settled)
        #expect(AboutBlock.asks(.ask(first), kept: &kept, now: 0) == first)
        // the question changed while the first was out: its answer, landing late, draws nothing
        showing.update(page: "me|ar-1", question: .ask(second), kept: &kept, own: (first.key, old), now: 1)
        #expect(showing.drawn == nil && !showing.settled)
        // the newest question's own answer draws
        showing.update(page: "me|ar-1", question: .ask(second), kept: &kept, own: (second.key, new), now: 2)
        #expect(showing.drawn == new && showing.settled)
        // a question that changes again keeps what is drawn until its answer replaces it - never gone and back
        showing.update(page: "me|ar-1", question: .unsettled, kept: &kept, own: (second.key, new), now: 3)
        #expect(showing.drawn == new)
        showing.update(page: "me|ar-1", question: .ask(first), kept: &kept, own: (second.key, new), now: 4)
        #expect(showing.drawn == new && !showing.settled)
        kept.keep(first.key, old, unsure: false, now: 5)
        showing.update(page: "me|ar-1", question: .ask(first), kept: &kept, own: (second.key, new), now: 5)
        #expect(showing.drawn == old)
        #expect(AboutBlock.asks(.ask(first), kept: &kept, now: 5) == nil)
        // nothing to ask by: no block
        showing.update(page: "me|ar-1", question: .nothing, kept: &kept, own: (second.key, new), now: 6)
        #expect(showing.drawn == nil && showing.settled)
        #expect(AboutBlock.asks(.nothing, kept: &kept, now: 6) == nil)
        #expect(AboutBlock.asks(.unsettled, kept: &kept, now: 6) == nil)
        // another page starts with nothing, whatever this one drew
        showing.update(page: "me|ar-1", question: .ask(first), kept: &kept, own: nil, now: 7)
        #expect(showing.drawn(for: "me|ar-1") == old)
        #expect(showing.drawn(for: "me|ar-2") == nil)
        showing.update(page: "me|ar-2", question: .unsettled, kept: &kept, own: nil, now: 8)
        #expect(showing.drawn == nil && showing.page == "me|ar-2")
    }

    @Test func aPageComeBackToDrawsItsKeptAnswerWhileItsIdsSettle() {
        var kept = AboutBlock.Kept()
        let ask = AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: "al-9")!
        let words = Self.drawn("Dummy is the debut album.", subtitle: "1994 studio album by Portishead")
        var visit = AboutBlock.Showing()
        visit.update(page: "me|al-9", question: .ask(ask), kept: &kept, own: nil, now: 0)
        kept.keep(ask.key, words, unsure: false, now: 1)
        visit.update(page: "me|al-9", question: .ask(ask), kept: &kept, own: (ask.key, words), now: 1)
        #expect(visit.drawn == words)
        // the page opened again: its release group not yet looked up - what it was answered last time, at once
        var again = AboutBlock.Showing()
        again.update(page: "me|al-9", question: .unsettled, kept: &kept, own: nil, now: 2)
        #expect(again.drawn == words && again.settled)
        // ...but never another page's
        var other = AboutBlock.Showing()
        other.update(page: "me|al-10", question: .unsettled, kept: &kept, own: nil, now: 2)
        #expect(other.drawn == nil && !other.settled)
        // offline with nothing kept: nothing; an unsure answer past its minute is not drawn on a new visit
        kept.keep(ask.key, words, unsure: true, now: 10)
        var late = AboutBlock.Showing()
        late.update(page: "me|al-9", question: .ask(ask), kept: &kept, own: nil, now: 60_010)
        #expect(late.drawn == nil && !late.settled)
    }

    // MARK: (About at the top, 2 Dec) the place held - describe.sim's holdsRoom and NOTHING_TO_ASK, ported

    /// Three lines under the subtitle, as the web's --app-about-lines: at the top it never pushes the songs off the
    /// first screen. And the room is laid out with a block that has every part - a subtitle, words past the lines (so
    /// More), a link that goes where it says (so the foot is the link's height) - so it is never shorter than words.
    @Test func theLinesAreThreeAndTheRoomHasEveryPart() {
        #expect(AboutBlock.lines == 3)
        // (App Design's amendment) the phone's album page's short About: two
        #expect(AboutBlock.shortLines == 2)
        let room = AboutBlock.room
        #expect(room.subtitle?.isEmpty == false)
        #expect((room.paragraph?.text.count ?? 0) > 600)
        #expect(AboutBlock.credited(room.paragraph) == .lastfm)
        #expect(AboutBlock.Slot.words(room).drawn == room)
        #expect(AboutBlock.Slot.room.drawn == nil && AboutBlock.Slot.absent.drawn == nil)
        // no ask's key is the "nothing to ask" a page remembers
        let ask = AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: "ar-1")!
        #expect(ask.key != AboutBlock.nothingToAsk)
    }

    /// (About at the top's second review) The subtitle alone - Wikidata's line, no words (an album with a Wikidata
    /// entry and no Wikipedia summary) - is the whole block on every page: drawn closed even where the page holds the
    /// subtitle back for More (the phone's album page), and no More, drawn or spoken, that would open nothing.
    @Test func theSubtitleAloneIsDrawnAndOffersNoMore() {
        let alone = Self.drawn(nil, subtitle: "1994 album by Portishead")
        let both = Self.drawn("Dummy is the debut album.", subtitle: "1994 album by Portishead")
        let words = Self.drawn("Dummy is the debut album.")
        // drawn closed on every page, the short one too
        for closed in [true, false] {
            #expect(AboutBlock.subtitleShown(alone, closedSubtitle: closed, open: false))
            #expect(AboutBlock.subtitleShown(alone, closedSubtitle: closed, open: true))
            for overflows in [true, false] {
                #expect(!AboutBlock.moreShown(alone, closedSubtitle: closed, overflows: overflows, open: false))
            }
        }
        // with words: the short page holds the subtitle back until opened, and offers More for it even where the
        // words fit their lines; every other page draws it closed and offers More only past the lines
        #expect(!AboutBlock.subtitleShown(both, closedSubtitle: false, open: false))
        #expect(AboutBlock.subtitleShown(both, closedSubtitle: false, open: true))
        #expect(AboutBlock.subtitleShown(both, closedSubtitle: true, open: false))
        #expect(AboutBlock.moreShown(both, closedSubtitle: false, overflows: false, open: false))
        #expect(!AboutBlock.moreShown(both, closedSubtitle: true, overflows: false, open: false))
        #expect(AboutBlock.moreShown(both, closedSubtitle: true, overflows: true, open: false))
        #expect(AboutBlock.moreShown(both, closedSubtitle: true, overflows: false, open: true))
        // words with no subtitle: More only past the lines (or open) on either page
        #expect(!AboutBlock.moreShown(words, closedSubtitle: false, overflows: false, open: false))
        #expect(AboutBlock.moreShown(words, closedSubtitle: false, overflows: true, open: false))
        // the room has every part: More, and its subtitle held back on the short page, as a block with words would
        #expect(AboutBlock.moreShown(AboutBlock.room, closedSubtitle: false, overflows: true, open: false))
        #expect(!AboutBlock.subtitleShown(AboutBlock.room, closedSubtitle: false, open: false))
    }

    /// The room is held while an answer is still to come; an answer of none closes it once, and it never comes back
    /// for the page's life - however its question changes under it - while words that come after all are drawn.
    @Test func noneClosesTheRoomOnceForThePagesLife() {
        var kept = AboutBlock.Kept()
        var showing = AboutBlock.Showing()
        let first = AboutBlock.Ask(kind: .artist, mbid: nil, navidromeId: "ar-1")!
        let second = AboutBlock.Ask(kind: .artist, mbid: Self.artist, navidromeId: "ar-1")!
        // another page's state answers nothing for this one: its first frame is `first`'s
        #expect(showing.slot(for: "me|ar-1", online: true) == nil)
        showing.update(page: "me|ar-1", question: .ask(first), kept: &kept, own: nil, now: 0)
        #expect(showing.slot(for: "me|ar-1", online: true) == .room)
        #expect(!showing.closed)
        // answered none: closed
        showing.update(page: "me|ar-1", question: .ask(first), kept: &kept, own: (first.key, nil), now: 1)
        #expect(showing.slot(for: "me|ar-1", online: true) == .absent)
        #expect(showing.closed)
        // the question changes (their MusicBrainz id lands): still unanswered, but the room stays closed - once
        showing.update(page: "me|ar-1", question: .ask(second), kept: &kept, own: (first.key, nil), now: 2)
        #expect(!showing.settled)
        #expect(showing.slot(for: "me|ar-1", online: true) == .absent)
        showing.update(page: "me|ar-1", question: .unsettled, kept: &kept, own: (first.key, nil), now: 3)
        #expect(showing.slot(for: "me|ar-1", online: true) == .absent)
        // words after all: drawn in a place they open for themselves
        let words = Self.drawn("Portishead are an English band.")
        showing.update(page: "me|ar-1", question: .ask(second), kept: &kept, own: (second.key, words), now: 4)
        #expect(showing.slot(for: "me|ar-1", online: true) == .words(words))
        // another page starts open
        showing.update(page: "me|ar-2", question: .unsettled, kept: &kept, own: nil, now: 5)
        #expect(!showing.closed)
        #expect(showing.slot(for: "me|ar-2", online: true) == .room)
        #expect(showing.slot(for: "me|ar-1", online: true) == nil)
    }

    /// Nothing to ask by - their page gone, or an album with no ids - holds no room, and a page remembered so holds
    /// none when it is come back to while who it is settles again. Out of reach the room closes as a "none" does.
    @Test func nothingToAskAndOutOfReachHoldNoRoom() {
        var kept = AboutBlock.Kept()
        var showing = AboutBlock.Showing()
        showing.update(page: "me|al-9", question: .nothing, kept: &kept, own: nil, now: 0)
        #expect(showing.slot(for: "me|al-9", online: true) == .absent)
        #expect(showing.closed)
        #expect(kept.pageKey("me|al-9") == AboutBlock.nothingToAsk)
        // come back to: unsettled, remembered with nothing to ask by - no room, from its first frame on
        #expect(AboutBlock.first(.unsettled, page: "me|al-9", kept: kept, online: true, now: 1) == .absent)
        var again = AboutBlock.Showing()
        again.update(page: "me|al-9", question: .unsettled, kept: &kept, own: nil, now: 1)
        #expect(again.settled)
        #expect(again.slot(for: "me|al-9", online: true) == .absent)
        // deadwax out of reach: nothing is asked, so nothing is held - closed, and the room stays closed back in reach
        let ask = AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: "al-10")!
        var away = AboutBlock.Showing()
        away.update(page: "me|al-10", question: .ask(ask), kept: &kept, own: nil, now: 2, online: false)
        #expect(away.slot(for: "me|al-10", online: false) == .absent)
        #expect(away.closed)
        away.update(page: "me|al-10", question: .ask(ask), kept: &kept, own: nil, now: 3, online: true)
        #expect(away.slot(for: "me|al-10", online: true) == .absent)
        // ...until its words come
        let words = Self.drawn("Dummy is the debut album.")
        away.update(page: "me|al-10", question: .ask(ask), kept: &kept, own: (ask.key, words), now: 4)
        #expect(away.slot(for: "me|al-10", online: true) == .words(words))
        // and the room is never held without deadwax, closed or not
        var fresh = AboutBlock.Showing()
        let other = AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-11")!
        fresh.update(page: "me|al-11", question: .ask(other), kept: &kept, own: nil, now: 5)
        #expect(fresh.slot(for: "me|al-11", online: true) == .room)
        #expect(fresh.slot(for: "me|al-11", online: false) == .absent)
    }

    /// A page's very first frame - before its own update has run - draws the session's answer at once: words for a
    /// kept description, nothing for a kept "none", the room while there is nothing kept and deadwax can be reached.
    /// Read without using the session's answers (peek): nothing moves in their order.
    @Test func aPagesFirstFrameDrawsWhatIsKeptAtOnce() {
        var kept = AboutBlock.Kept()
        let ask = AboutBlock.Ask(kind: .album, mbid: Self.group, navidromeId: "al-9")!
        let none = AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-10")!
        let cold = AboutBlock.Ask(kind: .album, mbid: nil, navidromeId: "al-11")!
        let words = Self.drawn("Dummy is the debut album.", subtitle: "1994 studio album by Portishead")
        kept.keep(ask.key, words, unsure: false, now: 0)
        kept.keep(none.key, nil, unsure: false, now: 0)
        #expect(AboutBlock.first(.ask(ask), page: "me|al-9", kept: kept, online: true, now: 1) == .words(words))
        #expect(AboutBlock.first(.ask(ask), page: "me|al-9", kept: kept, online: false, now: 1) == .words(words))
        #expect(AboutBlock.first(.ask(none), page: "me|al-10", kept: kept, online: true, now: 1) == .absent)
        #expect(AboutBlock.first(.ask(cold), page: "me|al-11", kept: kept, online: true, now: 1) == .room)
        #expect(AboutBlock.first(.ask(cold), page: "me|al-11", kept: kept, online: false, now: 1) == .absent)
        #expect(AboutBlock.first(.nothing, page: "me|al-11", kept: kept, online: true, now: 1) == .absent)
        // who it is still settling: the question the page asked last time
        #expect(AboutBlock.first(.unsettled, page: "me|al-9", kept: kept, online: true, now: 1) == .room)
        kept.remember(page: "me|al-9", key: ask.key)
        #expect(AboutBlock.first(.unsettled, page: "me|al-9", kept: kept, online: true, now: 1) == .words(words))
        // an unsure answer past its minute: not drawn, the room held
        kept.keep(cold.key, words, unsure: true, now: 0)
        #expect(AboutBlock.first(.ask(cold), page: "me|al-11", kept: kept, online: true, now: 1) == .words(words))
        #expect(AboutBlock.first(.ask(cold), page: "me|al-11", kept: kept, online: true, now: 60_001) == .room)
        // peek reads as found does, and leaves the order alone: the oldest still goes first
        var order = AboutBlock.Kept()
        for n in 0..<AboutBlock.kept {
            order.keep("k\(n)", Self.drawn("\(n)"), unsure: false, now: 0)
        }
        #expect(order.peek("k0", now: 1) == .some(Self.drawn("0")))
        #expect(order.peek("gone", now: 1) == nil)
        order.keep("one more", nil, unsure: false, now: 1)
        #expect(order.peek("k0", now: 1) == nil)
        #expect(order.peek("k1", now: 1) == .some(Self.drawn("1")))
    }

    // MARK: (About at the top - App Design's amendment, 2 Dec) the Mac album page: unfolded, or its row

    /// The drawing's album, its lines held at 1.35: the page's edges (20 + 16 + 18), the cover, the hero's words (the
    /// title, artist, meta and played lines, the chips: 136.85), Properties at four lines; About unfolded as its room is
    /// laid out (130.325), and A4's block under Properties (168.4) and its row (34).
    static func macAlbum(page: Double, rows: Double = 30, songs: Int = 20, properties: Double = 100,
                         words: Double = 136.85) -> AboutBlock.MacAlbumRoom {
        let whole = 24 + rows * Double(songs) + 2
        return AboutBlock.MacAlbumRoom(page: page, edges: 54, cover: 132, words: words, properties: properties,
                                       whole: whole, least: min(24 + rows * 3, whole))
    }
    static let block = 130.325
    static let before = (block: 168.4, row: 34.0)

    /// The first whole page height at which About unfolds - nil if it never does under 1000.
    static func flip(rows: Double = 30, songs: Int = 20, properties: Double = 100, words: Double = 136.85) -> Int? {
        (300...1000).first { (page: Int) -> Bool in
            macAlbum(page: Double(page), rows: rows, songs: songs, properties: properties, words: words)
                .unfolds(block: block, before: before)
        }
    }

    /// Unfolded only where the songs lose nothing against A4's page: the drawing's album of 20 flips at 574 at Small,
    /// 604 at Medium, 640 at Large (A4's block fitting under Properties there, and costing the songs more than About's
    /// lines in the hero do) - 38 over where the lines first fit beside the cover (536, 566, 602); an album of three
    /// whose box is whole once its least is (Small's 114 and 116), at 538. Unfolded at the opening window's 662 at each
    /// size; the row at the smallest window's 442.
    @Test func theMacAlbumUnfoldsOnlyWhereTheSongsLoseNothing() {
        #expect(Self.flip(rows: 30) == 574)
        #expect(Self.flip(rows: 40) == 604)
        #expect(Self.flip(rows: 52) == 640)
        #expect(Self.flip(rows: 30, songs: 3) == 538)
        #expect(Self.flip(rows: 30, properties: 112) == 586)
        for rows in [30.0, 40, 52] {
            #expect(Self.macAlbum(page: 662, rows: rows).unfolds(block: Self.block, before: Self.before))
            #expect(!Self.macAlbum(page: 442, rows: rows).unfolds(block: Self.block, before: Self.before))
        }
        // where it unfolds the box is never shorter than A4's, nor under its least; where it folds, About's row (32)
        // leaves the box at least what A4's page did
        for page in stride(from: 400.0, through: 900, by: 1) {
            let room = Self.macAlbum(page: page)
            let before = room.songsBefore(block: Self.before.block, row: Self.before.row)
            if room.unfolds(block: Self.block, before: Self.before) {
                #expect(room.songs(about: Self.block) >= before && room.songs(about: Self.block) >= room.least)
            } else {
                #expect(room.songs(about: 32) >= before)
            }
        }
        // the songs' box whole either way: nothing to lose, About unfolds
        #expect(Self.macAlbum(page: 900, songs: 3).unfolds(block: Self.block, before: Self.before))
    }

    /// As a window is dragged taller the choice flips once, from the row to the lines, and never back: it turns only
    /// on the page, the hero's words, Properties and the box's rows - never on the box it leaves.
    @Test func theMacAlbumFlipsOnceAsAWindowGrows() {
        for rows in [30.0, 40, 52] {
            for songs in [1, 3, 8, 20, 40] {
                for properties in [100.0, 112] {
                    for words in [66.8, 116.65, 136.85, 174.65] {
                        var flips = 0
                        var last = false
                        for page in stride(from: 300.0, through: 1200, by: 0.5) {
                            let now = Self.macAlbum(page: page, rows: rows, songs: songs, properties: properties,
                                                    words: words).unfolds(block: Self.block, before: Self.before)
                            if now != last { flips += 1 }
                            #expect(!(last && !now), "folded again at \(page)")
                            last = now
                        }
                        #expect(flips == 1)
                    }
                }
            }
        }
    }
}
