import Foundation
import Testing
@testable import DeadwaxCore

/// (Speed B, fix 8) The side panel keeps Lyrics, Info and Sources hidden while another tab shows (MacDockKept.swift;
/// notes/ios.md "Speed B: what's redrawn (4 Dec)") - and only while each is about what it was as it last showed: a
/// hidden tab whose song, selection or search has moved on is let go, and made afresh when it shows again.
@Suite struct MacDockKeptTests {
    private typealias Moment = MacDock.Kept.Moment

    /// Info about the song playing, nothing selected.
    private static func playing(_ song: String, person: Int = 1, online: Bool = true, written: Int = 0) -> String? {
        MacDock.About.info(.playing, id: song, person: person, online: online, written: written)
    }

    /// What each kept tab is about with `song` playing and nothing selected, and no Get.
    private static func about(_ song: String) -> [MacDock.Tab: String] {
        var about: [MacDock.Tab: String] = [.lyrics: MacDock.About.lyrics(song: song)]
        about[.info] = playing(song)
        return about
    }

    /// The panel moved to `moment`, as MacPanel's onChange does.
    private static func move(_ kept: inout MacDock.Kept, _ was: Moment, _ moment: Moment, typing: Bool = false) {
        kept.moved(from: was, to: moment, typing: typing)
    }

    @Test func lyricsInfoAndSourcesAreKeptTheQueueAndTheEQAreNot() {
        #expect(MacDock.Tab.allCases.filter(MacDock.keeps) == [.sources, .lyrics, .info])
        // the Queue shown then hidden: never drawn hidden, made again as it is shown, as before
        var kept = MacDock.Kept()
        let queue = Moment(showing: .upNext, about: Self.about("a"))
        Self.move(&kept, queue, queue)
        let lyrics = Moment(showing: .lyrics, about: Self.about("a"))
        Self.move(&kept, queue, lyrics)
        #expect(kept.drawn(lyrics) == [.lyrics])
        let eq = Moment(showing: .eq, about: Self.about("a"))
        Self.move(&kept, lyrics, eq)
        // Lyrics kept under the EQ; the EQ hidden under Info is not
        #expect(kept.drawn(eq) == [.lyrics, .eq])
        let info = Moment(showing: .info, about: Self.about("a"))
        Self.move(&kept, eq, info)
        #expect(kept.drawn(info) == [.lyrics, .info])
    }

    @Test func aTabSwitchedAwayFromAndBackIsTheOneItWas() {
        var kept = MacDock.Kept()
        let info = Moment(showing: .info, about: Self.about("a"))
        Self.move(&kept, info, info)
        #expect(kept.drawn(info) == [.info] && kept.about == [.info: Self.playing("a")!])
        // switched to Lyrics: Info drawn still, hidden under it
        let lyrics = Moment(showing: .lyrics, about: Self.about("a"))
        #expect(kept.drawn(lyrics) == [.lyrics, .info])
        Self.move(&kept, info, lyrics)
        #expect(kept.drawn(lyrics) == [.lyrics, .info])
        // and back: both drawn, neither made again - the same layers, in the folder tabs' order
        Self.move(&kept, lyrics, info)
        #expect(kept.drawn(info) == [.lyrics, .info])
        #expect(kept.about == [.info: Self.playing("a")!, .lyrics: MacDock.About.lyrics(song: "a")])
    }

    /// App Design's (4 Dec): a kept tab is never the last song's Info. Info about the song playing, hidden while the song
    /// changes, is let go at once - not drawn even in the redraw before the change is heard - and is made afresh, about
    /// the song playing now, when it shows again; not kept again by the song coming back.
    @Test func aKeptInfoIsNeverTheLastSongs() {
        var kept = MacDock.Kept()
        let info = Moment(showing: .info, about: Self.about("a"))
        Self.move(&kept, info, info)
        let lyrics = Moment(showing: .lyrics, about: Self.about("a"))
        Self.move(&kept, info, lyrics)
        #expect(kept.drawn(lyrics) == [.lyrics, .info])
        // the next song, Info hidden: never drawn with song a's page
        let next = Moment(showing: .lyrics, about: Self.about("b"))
        #expect(kept.drawn(next) == [.lyrics])
        Self.move(&kept, lyrics, next)
        #expect(kept.drawn(next) == [.lyrics] && kept.about[.info] == nil)
        // song a again, still hidden: let go is for good
        let back = Moment(showing: .lyrics, about: Self.about("a"))
        Self.move(&kept, next, back)
        #expect(kept.drawn(back) == [.lyrics] && kept.about[.info] == nil)
        // shown: drawn (made afresh), about the song playing now
        let shown = Moment(showing: .info, about: Self.about("a"))
        #expect(kept.drawn(shown) == [.lyrics, .info])
        Self.move(&kept, back, shown)
        #expect(kept.about[.info] == Self.playing("a"))
    }

    /// Info about a row selected is about that row, not the song playing: the song changing keeps it - and another row
    /// selected, or the selection gone (Info about the song playing again), lets it go.
    @Test func aKeptInfoAboutTheSelectionFollowsTheSelection() {
        func album(_ id: String) -> String? {
            MacDock.About.info(.selected(.album), id: id, person: 1, online: true, written: 0)
        }
        var kept = MacDock.Kept()
        let info = Moment(showing: .info, about: [.info: album("x")!, .lyrics: MacDock.About.lyrics(song: "a")])
        Self.move(&kept, info, info)
        let lyrics = Moment(showing: .lyrics, about: info.about)
        Self.move(&kept, info, lyrics)
        let next = Moment(showing: .lyrics, about: [.info: album("x")!, .lyrics: MacDock.About.lyrics(song: "b")])
        Self.move(&kept, lyrics, next)
        #expect(kept.drawn(next) == [.lyrics, .info])
        let other = Moment(showing: .lyrics, about: [.info: album("y")!, .lyrics: MacDock.About.lyrics(song: "b")])
        #expect(kept.drawn(other) == [.lyrics])
        Self.move(&kept, next, other)
        #expect(kept.about[.info] == nil)
        // the same album id as a song's or an artist's is another subject
        #expect(album("x") != MacDock.About.info(.selected(.artist), id: "x", person: 1, online: true, written: 0))
        #expect(album("x") != MacDock.About.info(.selected(.song), id: "x", person: 1, online: true, written: 0))
        #expect(MacDock.About.info(.playing, id: "x", person: 1, online: true, written: 0) != album("x"))
    }

    /// What Info's answers are asked by: another person, deadwax gone or back, the album written (Edit album) or any
    /// managing write - each lets a hidden Info go, so it asks again as it shows. With nothing to be about, nothing kept.
    @Test func aKeptInfoIsLetGoAsItsAnswersWouldBeAskedAgain() {
        let first = Self.playing("a")
        for other in [Self.playing("a", person: 2), Self.playing("a", online: false), Self.playing("a", written: 1),
                      Self.playing("b")] {
            #expect(other != first)
        }
        #expect(MacDock.About.info(.nothing, id: nil, person: 1, online: true, written: 0) == nil)
        var kept = MacDock.Kept()
        let nothing = Moment(showing: .info, about: [.lyrics: MacDock.About.lyrics(song: nil)])
        Self.move(&kept, nothing, nothing)
        #expect(kept.about[.info] == nil)
        let lyrics = Moment(showing: .lyrics, about: nothing.about)
        Self.move(&kept, nothing, lyrics)
        #expect(kept.drawn(lyrics) == [.lyrics])
    }

    /// Lyrics are the song playing's: hidden while the song changes, let go - made afresh as they show, their lines
    /// from the top and asked as they always were (LyricsModel follows the song whether they show or not).
    @Test func aKeptLyricsIsTheSongPlayings() {
        var kept = MacDock.Kept()
        let lyrics = Moment(showing: .lyrics, about: Self.about("a"))
        Self.move(&kept, lyrics, lyrics)
        let queue = Moment(showing: .upNext, about: Self.about("a"))
        Self.move(&kept, lyrics, queue)
        #expect(kept.drawn(queue) == [.upNext, .lyrics])
        let next = Moment(showing: .upNext, about: Self.about("b"))
        #expect(kept.drawn(next) == [.upNext])
        Self.move(&kept, queue, next)
        #expect(kept.about[.lyrics] == nil)
        // nothing playing is a subject of its own: the song stopping lets hidden Lyrics go too
        #expect(MacDock.About.lyrics(song: nil) == "song|" && MacDock.About.lyrics(song: "a") == "song|a")
    }

    /// Sources is its Get and how its search stands: every part its page says or does something by - an answer landing,
    /// a failure, the Format, why no pick, deadwax back, the floor's word, who asks - lets a hidden Sources go, so
    /// nothing hidden speaks or searches again. No Get, nothing kept.
    @Test func aKeptSourcesIsLetGoAsItsSearchMoves() {
        func sources(get: Int? = 7, pending: Bool = false, landed: Int = 1, failed: Bool = false,
                     format: String? = "lossless", notPicked: String? = nil, online: Bool = true,
                     floor: String? = "cd", person: Int = 1, seesDetail: Bool = true, joins: Bool = true) -> String? {
            MacDock.About.sources(get: get, pending: pending, landed: landed, failed: failed, format: format,
                                  notPicked: notPicked, online: online, floor: floor, person: person,
                                  seesDetail: seesDetail, joins: joins)
        }
        let first = sources()
        #expect(first != nil && sources(get: nil) == nil)
        let others = [sources(get: 8), sources(pending: true), sources(landed: 2), sources(failed: true),
                      sources(format: nil), sources(notPicked: "No source - choose a source yourself."),
                      sources(online: false), sources(floor: "hiRes"), sources(person: 2), sources(seesDetail: false),
                      sources(joins: false)]
        for other in others {
            #expect(other != first)
        }
        #expect(Set(others.compactMap { $0 }).count == others.count)
        var kept = MacDock.Kept()
        let shown = Moment(showing: .sources, about: [.sources: first!])
        Self.move(&kept, shown, shown)
        let info = Moment(showing: .info, about: [.sources: first!])
        Self.move(&kept, shown, info)
        #expect(kept.drawn(info) == [.sources, .info])
        let landed = Moment(showing: .info, about: [.sources: sources(landed: 2)!])
        #expect(kept.drawn(landed) == [.info])
        Self.move(&kept, info, landed)
        #expect(kept.about[.sources] == nil)
        // the Get over while hidden: nothing to be about, let go
        var ended = MacDock.Kept()
        Self.move(&ended, shown, shown)
        Self.move(&ended, shown, info)
        let over = Moment(showing: .info, about: [:])
        #expect(ended.drawn(over) == [.info])
        Self.move(&ended, info, over)
        #expect(ended.about[.sources] == nil)
    }

    /// A field with the cursor as its tab is hidden (Sources' Search again): the tab is let go, so no hidden page holds
    /// the cursor or hears the keys typed. Without one, it is kept.
    @Test func aTabHiddenWithAFieldTypedInIsLetGo() {
        let get = MacDock.About.sources(get: 1, pending: false, landed: 1, failed: false, format: nil, notPicked: nil,
                                        online: true, floor: nil, person: 1, seesDetail: false, joins: false)!
        var kept = MacDock.Kept()
        let sources = Moment(showing: .sources, about: [.sources: get])
        Self.move(&kept, sources, sources)
        let info = Moment(showing: .info, about: [.sources: get])
        Self.move(&kept, sources, info, typing: true)
        #expect(kept.drawn(info) == [.info] && kept.about[.sources] == nil)
        // typing with no tab changing lets nothing go
        var still = MacDock.Kept()
        Self.move(&still, sources, sources)
        Self.move(&still, sources, sources, typing: true)
        Self.move(&still, sources, info)
        #expect(still.drawn(info) == [.sources, .info])
    }
}
