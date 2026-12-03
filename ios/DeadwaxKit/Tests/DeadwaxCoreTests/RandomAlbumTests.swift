import Testing
@testable import DeadwaxCore

/// The Library's pull plays a random album (notes/ios.md "The Library's pull plays a random album (2 Dec)"; App Design's
/// rule, iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album"): which album is picked - never
/// the one playing, never the one the pull played last, giving way at one album and at two, from the side's albums or
/// the downloaded ones offline, the chance handed in - and the pick asked ahead: the band's states, its words and the
/// accent, and a pull that never arms without the album's songs in hand. (After review) A failed pick tried again, what
/// the pages draw changed only when it changes, a side change replacing a pick on both sides, a lift with nothing to take,
/// and "the last" the album played. Every mutating call is made before its `#expect`, never inside one.
@Suite struct RandomAlbumTests {
    // MARK: helpers

    private static func index(_ id: String, name: String? = nil, artist: String? = nil, year: Int? = nil) -> IndexAlbum {
        IndexAlbum(id: id, name: name ?? "Album \(id)", artist: artist ?? "Artist \(id)", coverArt: "al-\(id)",
                   year: year)
    }

    private static func songs(_ album: String, _ count: Int) -> [Song] {
        (1...max(count, 1)).prefix(count).map { (n: Int) -> Song in
            Song(id: "\(album)-\(n)", title: "Song \(n)", albumId: album, track: n)
        }
    }

    private static func answer(_ album: IndexAlbum, songs count: Int) -> Album {
        Album(id: album.id, name: album.name, artist: album.artist, coverArt: album.coverArt, songCount: count,
              year: album.year, song: songs(album.id, count))
    }

    /// Every pick the chance can make: each index under the choices' count.
    private static func everyPick(_ ids: [String], playing: String?, last: String?) -> Set<String> {
        let count = RandomAlbumPick.choices(ids, playing: playing, last: last).count
        var picked = Set<String>()
        for at in 0..<max(count, 1) {
            if let id = RandomAlbumPick.pick(ids, playing: playing, last: last, random: { _ in at }) { picked.insert(id) }
        }
        return picked
    }

    /// Online: nothing in hand, every pick asked of deadwax.
    private static func nothingInHand(_ album: IndexAlbum) -> (Album, [Song])? { nil }

    // MARK: the pick

    @Test func thePlayingAlbumIsNeverPickedFromThreeOrMore() {
        #expect(Self.everyPick(["a", "b", "c"], playing: "a", last: nil) == ["b", "c"])
        #expect(Self.everyPick(["a", "b", "c", "d", "e"], playing: "c", last: nil) == ["a", "b", "d", "e"])
        // with a last pick too: the one left
        #expect(Self.everyPick(["a", "b", "c"], playing: "a", last: "b") == ["c"])
    }

    @Test func theLastPickIsNeverRepeated() {
        #expect(Self.everyPick(["a", "b", "c"], playing: nil, last: "b") == ["a", "c"])
        #expect(Self.everyPick(["a", "b", "c", "d"], playing: "x", last: "d") == ["a", "b", "c"])
    }

    @Test func oneAlbumIsPickedEvenWhileItPlays() {
        #expect(Self.everyPick(["a"], playing: "a", last: "a") == ["a"])
        #expect(Self.everyPick(["a"], playing: "a", last: nil) == ["a"])
        #expect(Self.everyPick(["a"], playing: nil, last: "a") == ["a"])
    }

    @Test func withTwoAlbumsNeverTheOnePlaying() {
        // the last pick gives way, the one playing never does
        #expect(Self.everyPick(["a", "b"], playing: "a", last: "b") == ["b"])
        #expect(Self.everyPick(["a", "b"], playing: "a", last: nil) == ["b"])
        #expect(Self.everyPick(["a", "b"], playing: nil, last: "a") == ["b"])
        // nothing of theirs playing, neither picked last: either
        #expect(Self.everyPick(["a", "b"], playing: "x", last: nil) == ["a", "b"])
    }

    @Test func aPickAlreadyMadeIsKeptOnlyWhileItCouldBeMade() {
        #expect(RandomAlbumPick.keeps("b", ["a", "b", "c"], playing: "a"))
        #expect(!RandomAlbumPick.keeps("a", ["a", "b", "c"], playing: "a"), "it is playing now")
        #expect(!RandomAlbumPick.keeps("z", ["a", "b", "c"], playing: nil), "no longer among the albums")
        #expect(RandomAlbumPick.keeps("a", ["a"], playing: "a"), "the only album")
        #expect(!RandomAlbumPick.keeps("a", ["a", "b"], playing: "a"))
    }

    @Test func theChanceIsHandedIn() {
        var asked: [Int] = []
        let first = RandomAlbumPick.pick(["a", "b", "c", "d"], playing: "a", last: nil) { (n: Int) -> Int in
            asked.append(n)
            return 0
        }
        #expect(first == "b" && asked == [3], "asked for an index under the choices' count, plain chance over them")
        #expect(RandomAlbumPick.pick(["a", "b", "c", "d"], playing: "a", last: nil, random: { $0 - 1 }) == "d")
        // a generator out of its range is held to it
        #expect(RandomAlbumPick.pick(["a", "b"], playing: nil, last: nil, random: { _ in 9 }) == "b")
        #expect(RandomAlbumPick.pick(["a", "b"], playing: nil, last: nil, random: { _ in -1 }) == "a")
        // each album once, however often listed
        #expect(RandomAlbumPick.choices(["a", "b", "a", "b", "c"], playing: nil, last: nil) == ["a", "b", "c"])
        #expect(RandomAlbumPick.pick([], playing: nil, last: nil, random: { _ in 0 }) == nil)
    }

    @Test func theSidesAlbumsOrTheDownloadedOnesOffline() {
        #expect(RandomAlbumPick.from(online: true, scope: .yours) == .scope(.yours))
        #expect(RandomAlbumPick.from(online: true, scope: .store) == .scope(.store))
        #expect(RandomAlbumPick.from(online: false, scope: .yours) == .downloaded)
        #expect(RandomAlbumPick.from(online: false, scope: .store) == .downloaded)
        let side = [Self.index("a"), Self.index("b")]
        let downloaded = [Self.index("d"), Self.index("e"), Self.index("f")]
        let here: (String) -> Bool = { $0 != "e" }
        #expect(RandomAlbumPick.albums(.scope(.store), side: side, downloaded: downloaded, playable: here) == side)
        #expect(RandomAlbumPick.albums(.scope(.yours), side: nil, downloaded: downloaded, playable: here) == nil,
                "the side's albums not in hand yet")
        // offline: the downloaded ones with a song here to play - never the side's
        #expect(RandomAlbumPick.albums(.downloaded, side: side, downloaded: downloaded, playable: here)
                == [Self.index("d"), Self.index("f")])
        #expect(RandomAlbumPick.albums(.downloaded, side: side, downloaded: [], playable: here) == [])
    }

    // MARK: asked ahead

    @Test func aPickIsAskedForAndArmsOnlyWithItsSongsInHand() {
        let albums = [Self.index("a"), Self.index("b", name: "Wish You Were Here", artist: "Pink Floyd", year: 1975),
                      Self.index("c")]
        var ahead = RandomAlbumAhead()
        #expect(ahead.band == .finding && !ahead.band.armable, "nothing looked at yet")
        // playing a, chance on the first choice: b
        let ask = ahead.look(from: .scope(.yours), albums: albums, playing: "a", now: 0, random: { _ in 0 },
                             inHand: Self.nothingInHand)
        #expect(ask?.album == "b" && ahead.pick?.album.id == "b")
        #expect(ahead.band == .finding && !ahead.band.armable, "asked, its songs not in hand")
        // nothing to take before they come
        let early = ahead.take(now: 1, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(early == nil)
        let landed = ahead.answered(ask!, album: Self.answer(albums[1], songs: 5), now: 2, random: { _ in 0 },
                                    inHand: Self.nothingInHand)
        #expect(landed == nil)
        #expect(ahead.band == .album(RandomPullAlbum(id: "b", name: "Wish You Were Here", coverArt: "al-b",
                                                     facts: "Pink Floyd · 1975 · 5 songs")))
        #expect(ahead.band.armable)
        // looked at again, the same: kept, nothing asked
        let again = ahead.look(from: .scope(.yours), albums: albums, playing: "a", now: 60, random: { _ in 1 },
                               inHand: Self.nothingInHand)
        #expect(again == nil && ahead.pick?.album.id == "b" && ahead.band.armable)
    }

    @Test func theReleasePlaysTheAlbumInOrderAndPicksTheNextAtOnce() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.store), albums: albums, playing: nil, now: 0,
                                 random: { _ in 1 }, inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        #expect(ask.album == "b")
        _ = ahead.answered(ask, album: Self.answer(albums[1], songs: 3), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        let madeTaken = ahead.take(now: 2, random: { _ in 0 }, inHand: Self.nothingInHand)
        let taken = try #require(madeTaken)
        // from its first song, in the album's order
        #expect(taken.album.id == "b" && taken.songs.map(\.id) == ["b-1", "b-2", "b-3"])
        // the next pick made in the same call: never the one just taken (playing now, and the last picked)
        #expect(taken.next?.album == "a" && ahead.last == "b" && ahead.pick?.album.id == "a")
        #expect(ahead.band == .finding, "its songs asked")
        // the page settling from the release still shows the album played
        #expect(ahead.face(.released) == .album(RandomPullAlbum(id: "b", name: "Album b", coverArt: "al-b",
                                                                facts: "Artist b · 3 songs")))
        #expect(ahead.face(.idle) == .finding && ahead.face(.armed) == .finding)
        // whatever the chance, never b next
        for at in 0..<2 {
            var other = RandomAlbumAhead()
            let first = other.look(from: .scope(.store), albums: albums, playing: nil, now: 0, random: { _ in 1 },
                                   inHand: Self.nothingInHand)!
            _ = other.answered(first, album: Self.answer(albums[1], songs: 2), now: 0, random: { _ in 0 },
                               inHand: Self.nothingInHand)
            let next = other.take(now: 0, random: { _ in at }, inHand: Self.nothingInHand)?.next
            #expect(next != nil && next?.album != "b")
        }
    }

    @Test func aSmallLibraryGivesWay() throws {
        // one album, playing: picked again after each release
        let one = [Self.index("a")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: one, playing: "a", now: 0, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        #expect(ask.album == "a")
        _ = ahead.answered(ask, album: Self.answer(one[0], songs: 2), now: 0, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        let madeTaken = ahead.take(now: 0, random: { _ in 0 }, inHand: Self.nothingInHand)
        let taken = try #require(madeTaken)
        #expect(taken.album.id == "a" && taken.next?.album == "a")
        // two: never the one playing, so turn and turn about
        let two = [Self.index("a"), Self.index("b")]
        var pair = RandomAlbumAhead()
        let madeFirst = pair.look(from: .scope(.yours), albums: two, playing: "a", now: 0,
                                  random: { _ in 0 }, inHand: Self.nothingInHand)
        let first = try #require(madeFirst)
        #expect(first.album == "b")
        _ = pair.answered(first, album: Self.answer(two[1], songs: 2), now: 0, random: { _ in 0 },
                          inHand: Self.nothingInHand)
        let madePlayed = pair.take(now: 0, random: { _ in 0 }, inHand: Self.nothingInHand)
        let played = try #require(madePlayed)
        #expect(played.album.id == "b" && played.next?.album == "a")
    }

    @Test func thePickIsMadeAgainWhenItCouldNoLongerBe() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0,
                                 random: { _ in 1 }, inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        _ = ahead.answered(ask, album: Self.answer(albums[1], songs: 4), now: 0, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        // b began playing some other way: never b
        let playing = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 10, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        #expect(playing?.album == "a" && ahead.last == nil && !ahead.band.armable, "b was never played by the pull")
        // an older ask's answer lands: dropped
        _ = ahead.answered(ask, album: Self.answer(albums[1], songs: 4), now: 11, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        #expect(ahead.pick?.album.id == "a" && ahead.band == .finding)
        _ = ahead.answered(playing!, album: Self.answer(albums[0], songs: 1), now: 12, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        #expect(ahead.band.armable)
        // as old as the Shuffle's first page lets one be: picked again
        let old = ahead.look(from: .scope(.yours), albums: albums, playing: "b",
                             now: 12 + Double(ShuffleAhead.freshSeconds), random: { _ in 1 }, inHand: Self.nothingInHand)
        #expect(old != nil && old?.serial != playing?.serial && old?.album == "c", "asked anew, never b (playing)")
        // the other side: from its albums
        let all = [Self.index("x"), Self.index("y")]
        let side = ahead.look(from: .scope(.store), albums: all, playing: "b", now: 700, random: { _ in 0 },
                              inHand: Self.nothingInHand)
        #expect(side?.album == "x" && ahead.pick?.from == .scope(.store))
        // the albums gone from the list
        let gone = ahead.look(from: .scope(.store), albums: [Self.index("y")], playing: nil, now: 701,
                              random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(gone?.album == "y")
    }

    @Test func aFailureOrAnEmptyAlbumFindsAnother() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c"), Self.index("d")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0,
                                 random: { _ in 0 }, inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        // gone from the collection (`{}`): another, at once
        let madeNext = ahead.answered(ask, album: nil, now: 1, random: { _ in 0 }, inHand: Self.nothingInHand)
        let next = try #require(madeNext)
        #expect(next.album != ask.album && !ahead.band.armable)
        // no songs: another again - then, a third in a row, it gives up until the Library next shows
        let madeThird = ahead.answered(next, album: Self.answer(albums[1], songs: 0), now: 2,
                                       random: { _ in 0 }, inHand: Self.nothingInHand)
        let third = try #require(madeThird)
        let gaveUp = ahead.answered(third, album: nil, now: 3, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(gaveUp == nil && ahead.pick?.failed == true && ahead.stalled && ahead.band == .finding)
        // each passed over is never "the last": that is the album the pull played
        #expect(ahead.last == nil)
        let shown = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 4, random: { _ in 0 },
                               inHand: Self.nothingInHand)
        #expect(shown != nil, "picked again as the Library shows")
        // an ask that failed: nothing to arm with, and picked again at the next look
        ahead.failed(shown!)
        #expect(ahead.band == .finding && !ahead.band.armable)
        let after = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 5, random: { _ in 0 },
                               inHand: Self.nothingInHand)
        #expect(after != nil && after?.album != shown?.album)
    }

    @Test func offlineTheSongsOnThisPhoneAreInHandAtOnce() throws {
        let downloaded = [Self.index("d"), Self.index("e")]
        let kept: [String: Album] = ["d": Self.answer(downloaded[0], songs: 4), "e": Self.answer(downloaded[1], songs: 2)]
        // d has its first and third songs here
        let here: (IndexAlbum) -> (Album, [Song])? = { (album: IndexAlbum) in
            guard let answer = kept[album.id] else { return nil }
            return (answer, OfflineAlbum.playable(answer.song ?? []) { $0 == "d-1" || $0 == "d-3" || $0.hasPrefix("e-") })
        }
        var ahead = RandomAlbumAhead()
        let ask = ahead.look(from: .downloaded, albums: downloaded, playing: nil, now: 0, random: { _ in 0 }, inHand: here)
        #expect(ask == nil, "deadwax is never asked")
        #expect(ahead.band == .album(RandomPullAlbum(id: "d", name: "Album d", coverArt: "al-d",
                                                     facts: "Artist d · 2 songs")))
        let madeTaken = ahead.take(now: 1, random: { _ in 0 }, inHand: here)
        let taken = try #require(madeTaken)
        #expect(taken.songs.map(\.id) == ["d-1", "d-3"] && taken.next == nil)
        #expect(ahead.pick?.album.id == "e" && ahead.band.armable)
        // a downloaded album with nothing of it here after all: not asked, not armed
        var none = RandomAlbumAhead()
        let asked = none.look(from: .downloaded, albums: [Self.index("z")], playing: nil, now: 0, random: { _ in 0 },
                              inHand: { _ in nil })
        #expect(asked == nil && none.band == .finding)
    }

    @Test func withNothingToPickTheBandSaysWhy() {
        var ahead = RandomAlbumAhead()
        _ = ahead.look(from: .downloaded, albums: [], playing: nil, now: 0, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(ahead.band == .nothingHere && !ahead.band.armable)
        _ = ahead.look(from: .scope(.yours), albums: [], playing: nil, now: 0, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(ahead.band == .noAlbums && !ahead.band.armable)
        _ = ahead.look(from: .scope(.store), albums: nil, playing: nil, now: 0, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(ahead.band == .finding && !ahead.band.armable)
        // and back online with the list in hand: a pick
        let ask = ahead.look(from: .scope(.store), albums: [Self.index("a")], playing: nil, now: 0, random: { _ in 0 },
                             inHand: Self.nothingInHand)
        #expect(ask?.album == "a")
    }

    @Test func aNewPersonLetsEveryAskGo() throws {
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: [Self.index("a"), Self.index("b")],
                                 playing: nil, now: 0, random: { _ in 0 }, inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        ahead.reset()
        #expect(ahead.pick == nil && ahead.last == nil && ahead.band == .finding)
        let madeNext = ahead.look(from: .scope(.store), albums: [Self.index("x")], playing: nil, now: 1,
                                  random: { _ in 0 }, inHand: Self.nothingInHand)
        let next = try #require(madeNext)
        #expect(next.serial != ask.serial)
        // the first person's answer, landing late: dropped
        _ = ahead.answered(ask, album: Self.answer(Self.index("a"), songs: 2), now: 2, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        #expect(ahead.pick?.album.id == "x" && ahead.band == .finding)
    }

    // MARK: the band and the arm

    @Test func thePullNeverArmsWithoutTheSongs() throws {
        let albums = [Self.index("a"), Self.index("b")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0,
                                 random: { _ in 0 }, inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        // pulled past the line while the songs are asked: never armed, and the lift plays nothing
        var pull = PullShuffle()
        var events: [PullShuffle.Event] = []
        for move in [20.0, 80, 120, 150] {
            if let event = pull.moved(move, touching: true, ready: ahead.band.armable) { events.append(event) }
        }
        #expect(events.isEmpty && pull.phase == .pulling(1))
        let lift = pull.lifted(ready: ahead.band.armable)
        #expect(lift == nil)
        // they came: the next pull arms, and its lift plays
        _ = ahead.answered(ask, album: Self.answer(albums[0], songs: 2), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        pull.reset()
        events = []
        for move in [20.0, 80, 120] {
            if let event = pull.moved(move, touching: true, ready: ahead.band.armable) { events.append(event) }
        }
        #expect(events == [.armed])
        let played = pull.lifted(ready: ahead.band.armable)
        #expect(played == .shuffle)
        // each "nothing" band never arms
        for band in [RandomPullBand.finding, .noAlbums, .nothingHere] {
            var other = PullShuffle()
            let armed = other.moved(130, touching: true, ready: band.armable)
            #expect(armed == nil && other.phase == .pulling(1), "\(band)")
        }
    }

    @Test func theBandsWords() {
        let album = RandomPullBand.album(RandomPullAlbum(id: "b", name: "Wish You Were Here", coverArt: nil,
                                                         facts: "Pink Floyd · 1975 · 5 songs"))
        #expect(RandomPullWords.pull == "Pull to play a random album")
        #expect(RandomPullWords.release == "Release to play")
        #expect(RandomPullWords.finding == "Finding an album\u{2026}")
        #expect(RandomPullWords.noAlbums == "No albums here to play")
        #expect(RandomPullWords.nothingHere(.iPhone) == "Nothing on this iPhone to play")
        #expect(RandomPullWords.nothingHere(.mac) == "Nothing on this Mac to play")
        for device in Device.allCases {
            #expect(RandomPullWords.line(.idle, band: album, device: device) == RandomPullWords.pull)
            #expect(RandomPullWords.line(.pulling(0.5), band: album, device: device) == RandomPullWords.pull)
            #expect(RandomPullWords.line(.pulling(1), band: album, device: device) == RandomPullWords.pull)
            #expect(RandomPullWords.line(.armed, band: album, device: device) == RandomPullWords.release)
            #expect(RandomPullWords.line(.released, band: album, device: device) == RandomPullWords.release)
            for phase in [PullShuffle.Phase.idle, .pulling(0.5), .armed, .released] {
                #expect(RandomPullWords.line(phase, band: .finding, device: device) == RandomPullWords.finding)
                #expect(RandomPullWords.line(phase, band: .noAlbums, device: device) == RandomPullWords.noAlbums)
                #expect(RandomPullWords.line(phase, band: .nothingHere, device: device)
                        == RandomPullWords.nothingHere(device))
            }
        }
        // the album's line: its artist and year where it has them, and the songs a release plays
        #expect(RandomPullWords.facts(artist: "Pink Floyd", year: 1975, songs: 5) == "Pink Floyd · 1975 · 5 songs")
        #expect(RandomPullWords.facts(artist: "Pink Floyd", year: nil, songs: 1) == "Pink Floyd · 1 song")
        #expect(RandomPullWords.facts(artist: "", year: 0, songs: 2) == "2 songs")
        // (after review) VoiceOver's action: a menu item's words, which the app titles
        #expect(RandomPullWords.playRandomAlbum == "Play a random album")
        #expect(RandomPullWords.playRandomAlbum.titled == "Play a Random Album")
        // sentence case, never titled: each word as App Design wrote it
        for word in [RandomPullWords.pull, RandomPullWords.release, RandomPullWords.finding, RandomPullWords.noAlbums,
                     RandomPullWords.nothingHere(.iPhone)] {
            #expect(word.titled != word, "\(word) is drawn as written, not as titled")
        }
    }

    @Test func theAccentIsOnReleaseToPlayAlone() {
        let album = RandomPullBand.album(RandomPullAlbum(id: "b", name: "B", coverArt: nil, facts: "1 song"))
        #expect(RandomPullWords.accent(.armed, band: album))
        #expect(RandomPullWords.accent(.released, band: album))
        #expect(!RandomPullWords.accent(.idle, band: album))
        #expect(!RandomPullWords.accent(.pulling(0.9), band: album))
        #expect(!RandomPullWords.accent(.pulling(1), band: album))
        for band in [RandomPullBand.finding, .noAlbums, .nothingHere] {
            for phase in [PullShuffle.Phase.idle, .pulling(0.5), .pulling(1), .armed, .released] {
                #expect(!RandomPullWords.accent(phase, band: band), "\(band) \(phase)")
            }
        }
    }

    // MARK: after review

    @Test func aFailedPickIsTriedOnceMoreThenWaitsForALook() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let madeFirst = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0, random: { _ in 0 },
                                   inHand: Self.nothingInHand)
        let first = try #require(madeFirst)
        #expect(!ahead.stalled)
        // the ask failed (a cold open over WireGuard): "Finding an album…", nothing arms - and one more try, after a
        // short wait
        let tryAgain = ahead.failed(first)
        #expect(tryAgain && ahead.stalled && ahead.band == .finding && !ahead.band.armable)
        #expect(RandomAlbumAhead.retryAfter > 0 && RandomAlbumAhead.retryAfter <= 10)
        // that try: another album, never the one that failed while there is another
        let madeRetry = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 5, random: { _ in 0 },
                                   inHand: Self.nothingInHand, retrying: true)
        let retry = try #require(madeRetry)
        #expect(retry.album != first.album && !ahead.stalled)
        // it failed too: no further try of its own - the band waits for a look
        let tryOnce = ahead.failed(retry)
        #expect(!tryOnce && ahead.stalled)
        // a look the person starts - a pull starting, ••• > Refresh, the Library shown - picks again, with its own try
        let madePulled = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 9, random: { _ in 0 },
                                    inHand: Self.nothingInHand)
        let pulled = try #require(madePulled)
        #expect(!ahead.stalled)
        let tryAfterPull = ahead.failed(pulled)
        #expect(tryAfterPull)
        // its try lands: the songs in hand, and the next failure has its try again
        let madeLanded = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 14, random: { _ in 0 },
                                    inHand: Self.nothingInHand, retrying: true)
        let landed = try #require(madeLanded)
        _ = ahead.answered(landed, album: Self.answer(albums.first { $0.id == landed.album }!, songs: 2), now: 15,
                           random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(ahead.band.armable && !ahead.stalled)
        let madeTaken = ahead.take(now: 16, random: { _ in 0 }, inHand: Self.nothingInHand)
        let next = try #require(madeTaken?.next)
        let tryNext = ahead.failed(next)
        #expect(tryNext)
        // an ask no longer the newest: nothing tried
        let stale = ahead.failed(first)
        #expect(!stale)
        // given up after empty albums in a row: stalled, and a look picks again
        var empty = RandomAlbumAhead()
        let madeEmpty = empty.look(from: .scope(.yours), albums: albums, playing: nil, now: 0, random: { _ in 0 },
                                   inHand: Self.nothingInHand)
        var ask = try #require(madeEmpty)
        for at in 1..<RandomAlbumAhead.tries {
            let madeNext = empty.answered(ask, album: nil, now: Double(at), random: { _ in 0 }, inHand: Self.nothingInHand)
            ask = try #require(madeNext)
        }
        let gaveUp = empty.answered(ask, album: nil, now: 9, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(gaveUp == nil && empty.stalled && empty.band == .finding)
        let again = empty.look(from: .scope(.yours), albums: albums, playing: nil, now: 10, random: { _ in 0 },
                               inHand: Self.nothingInHand)
        #expect(again != nil && !empty.stalled)
    }

    @Test func aLookThatChangesNothingChangesNothingThePagesDraw() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        #expect(ahead.shown == RandomAlbumAhead.Shown(), "nothing looked at: Finding, no album played")
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: "a", now: 0, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        _ = ahead.answered(ask, album: Self.answer(albums[1], songs: 3), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        let before = ahead.shown
        #expect(before.band.armable)
        // a song changing (another album playing, not the pick), the same list looked at again, a minute on: the pick
        // kept, and what the pages draw the same
        let songChanged = ahead.look(from: .scope(.yours), albums: albums, playing: "c", now: 30, random: { _ in 2 },
                                     inHand: Self.nothingInHand)
        #expect(songChanged == nil && ahead.shown == before)
        let same = ahead.look(from: .scope(.yours), albums: albums, playing: "c", now: 60, random: { _ in 2 },
                              inHand: Self.nothingInHand)
        #expect(same == nil && ahead.shown == before)
        // the pick starting to play some other way: it changes
        let replaced = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 90, random: { _ in 0 },
                                  inHand: Self.nothingInHand)
        #expect(replaced != nil && ahead.shown != before && ahead.shown.band == .finding)
    }

    @Test func aPickOnBothSidesIsReplacedWhenTheSideChanges() throws {
        // Yours is within All: the pick, a, is on both sides
        let yours = [Self.index("a"), Self.index("b")]
        let all = [Self.index("a"), Self.index("b"), Self.index("c"), Self.index("d")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: yours, playing: nil, now: 0, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        #expect(ask.album == "a")
        _ = ahead.answered(ask, album: Self.answer(yours[0], songs: 2), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        #expect(ahead.band.armable)
        // All chosen, its albums not in hand yet: Yours' pick is never shown or played there
        let waiting = ahead.look(from: .scope(.store), albums: nil, playing: nil, now: 2, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        #expect(waiting == nil && ahead.band == .finding && !ahead.band.armable)
        let early = ahead.take(now: 3, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(early == nil)
        // back on Yours before All's albums came: its pick, kept, arms at once
        let back = ahead.look(from: .scope(.yours), albums: yours, playing: nil, now: 3, random: { _ in 1 },
                              inHand: Self.nothingInHand)
        #expect(back == nil && ahead.band.armable && ahead.pick?.serial == ask.serial)
        // All again, its albums in hand: a is among them, and still the pick is made anew, from All - asked again
        _ = ahead.look(from: .scope(.store), albums: nil, playing: nil, now: 4, random: { _ in 0 },
                       inHand: Self.nothingInHand)
        let madeAll = ahead.look(from: .scope(.store), albums: all, playing: nil, now: 4, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let fromAll = try #require(madeAll)
        #expect(fromAll.serial != ask.serial && ahead.pick?.from == .scope(.store) && ahead.band == .finding)
    }

    @Test func aLiftThatPlayedNothingShowsNoAlbum() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        _ = ahead.answered(ask, album: Self.answer(albums[0], songs: 2), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        let madeFirst = ahead.take(now: 2, random: { _ in 0 }, inHand: Self.nothingInHand)
        _ = try #require(madeFirst)
        #expect(ahead.face(.released) == .album(RandomPullAlbum(id: "a", name: "Album a", coverArt: "al-a",
                                                                facts: "Artist a · 2 songs")))
        // the next pick's songs not in hand, and a lift that takes nothing (the band changed under the finger): the page
        // settles with no album, and no accent
        let nothing = ahead.take(now: 3, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(nothing == nil && ahead.taken == nil)
        #expect(ahead.face(.released) == .finding)
        #expect(!RandomPullWords.accent(.released, band: ahead.face(.released)))
        #expect(RandomPullWords.line(.released, band: ahead.face(.released), device: .iPhone) == RandomPullWords.finding)
    }

    @Test func theLastIsTheAlbumThePullPlayed() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        _ = ahead.answered(ask, album: Self.answer(albums[0], songs: 2), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        // released: a plays, and is the last; the next pick b
        let madeTaken = ahead.take(now: 2, random: { _ in 0 }, inHand: Self.nothingInHand)
        let taken = try #require(madeTaken)
        #expect(taken.album.id == "a" && ahead.last == "a" && taken.next?.album == "b")
        // b played from its own page: b replaced - and a, played by the pull last, still not picked straight back
        let replaced = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 3, random: { _ in 0 },
                                  inHand: Self.nothingInHand)
        #expect(replaced?.album == "c" && ahead.last == "a", "never a straight back: it is the last the pull played")
    }

    // MARK: second review

    /// A pick whose songs are in hand, released: the album played, and the next pick's ask.
    private static func played(_ ahead: inout RandomAlbumAhead, _ albums: [IndexAlbum], first: Int,
                               then: Int) throws -> RandomAlbumAhead.Ask {
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0, random: { _ in first },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        _ = ahead.answered(ask, album: Self.answer(albums.first { $0.id == ask.album }!, songs: 2), now: 1,
                           random: { _ in 0 }, inHand: Self.nothingInHand)
        let madeTaken = ahead.take(now: 2, random: { _ in then }, inHand: Self.nothingInHand)
        return try #require(madeTaken?.next)
    }

    @Test func aRetryInTwoAlbumsNeverPicksTheOnePlaying() throws {
        // [a, b]: the pull plays b (the last, and playing); the next pick, a, fails - its retry is a again, never b
        let albums = [Self.index("a"), Self.index("b")]
        var ahead = RandomAlbumAhead()
        let next = try Self.played(&ahead, albums, first: 1, then: 0)
        #expect(ahead.last == "b" && next.album == "a")
        ahead.failed(next)
        let madeRetry = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 7, random: { _ in 0 },
                                   inHand: Self.nothingInHand, retrying: true)
        let retry = try #require(madeRetry)
        #expect(retry.album == "a", "the failed album gives way before the one playing")
        _ = ahead.answered(retry, album: Self.answer(albums[0], songs: 2), now: 8, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        #expect(ahead.band.armable && ahead.pick?.album.id == "a")
    }

    @Test func aRetryInThreeAlbumsNeverPicksTheLastPlayed() throws {
        // [a, b, c]: the pull played c (the last), b was started from its page (playing); a fails - its retry is a
        // again, never c, the album the pull last played
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let next = try Self.played(&ahead, albums, first: 2, then: 1)
        #expect(ahead.last == "c" && next.album == "b")
        // b played from its page: replaced - by a, the only album neither playing nor the last
        let madeA = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 3, random: { _ in 0 },
                               inHand: Self.nothingInHand)
        let a = try #require(madeA)
        #expect(a.album == "a")
        ahead.failed(a)
        let madeRetry = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 8, random: { _ in 1 },
                                   inHand: Self.nothingInHand, retrying: true)
        let retry = try #require(madeRetry)
        #expect(retry.album == "a", "the failed album gives way before the last played")
        // with a fourth album, the one passed over is not asked straight again
        let four = albums + [Self.index("d")]
        ahead.failed(retry)
        let madeOther = ahead.look(from: .scope(.yours), albums: four, playing: "b", now: 9, random: { _ in 0 },
                                   inHand: Self.nothingInHand)
        #expect(madeOther?.album == "d")
    }

    @Test func anEmptyAlbumGivesWayBeforeTheLastPlayedAndThePlaying() throws {
        // [a, b, c]: the pull played c, b plays; a comes back with no songs - asked again, never c or b, until the
        // tries are spent
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        _ = try Self.played(&ahead, albums, first: 2, then: 1)
        let madeA = ahead.look(from: .scope(.yours), albums: albums, playing: "b", now: 3, random: { _ in 0 },
                               inHand: Self.nothingInHand)
        var ask = try #require(madeA)
        #expect(ask.album == "a")
        for at in 1..<RandomAlbumAhead.tries {
            let madeNext = ahead.answered(ask, album: Self.answer(albums[0], songs: 0), now: Double(3 + at),
                                          random: { _ in 1 }, inHand: Self.nothingInHand)
            ask = try #require(madeNext)
            #expect(ask.album == "a", "the empty album gives way before the last played and the one playing")
        }
        let gaveUp = ahead.answered(ask, album: nil, now: 9, random: { _ in 1 }, inHand: Self.nothingInHand)
        #expect(gaveUp == nil && ahead.stalled)
        // the rule itself: passing gives way first, then the last played, then the one playing
        #expect(RandomAlbumPick.choices(["a", "b", "c"], playing: "b", last: "c", passing: "a") == ["a"])
        #expect(RandomAlbumPick.choices(["a", "b"], playing: "b", last: "b", passing: "a") == ["a"])
        #expect(RandomAlbumPick.choices(["a", "b", "c", "d"], playing: "b", last: "c", passing: "a") == ["d"])
        #expect(RandomAlbumPick.choices(["a", "b"], playing: "a", last: "b", passing: "b") == ["b"])
        #expect(RandomAlbumPick.choices(["a"], playing: "a", last: "a", passing: "a") == ["a"])
    }

    @Test func aPickThatBeginsPlayingIsLetGoWhileTheAlbumsAreAsked() throws {
        let albums = [Self.index("a"), Self.index("b"), Self.index("c")]
        var ahead = RandomAlbumAhead()
        let madeAsk = ahead.look(from: .scope(.yours), albums: albums, playing: nil, now: 0, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        let ask = try #require(madeAsk)
        _ = ahead.answered(ask, album: Self.answer(albums[0], songs: 2), now: 1, random: { _ in 0 },
                           inHand: Self.nothingInHand)
        #expect(ahead.band.armable)
        // the side's albums being asked again (not in hand), and a started from its page: never offered, never played
        let waiting = ahead.look(from: .scope(.yours), albums: nil, playing: "a", now: 2, random: { _ in 0 },
                                 inHand: Self.nothingInHand)
        #expect(waiting == nil && ahead.pick == nil && ahead.band == .finding && !ahead.band.armable)
        let early = ahead.take(now: 3, random: { _ in 0 }, inHand: Self.nothingInHand)
        #expect(early == nil)
        // the albums back: another
        let back = ahead.look(from: .scope(.yours), albums: albums, playing: "a", now: 4, random: { _ in 0 },
                              inHand: Self.nothingInHand)
        #expect(back != nil && back?.album != "a")
        // one not playing is kept while they're asked, as before
        let kept = ahead.pick?.serial
        _ = ahead.look(from: .scope(.yours), albums: nil, playing: "a", now: 5, random: { _ in 0 },
                       inHand: Self.nothingInHand)
        #expect(ahead.pick?.serial == kept)
    }
}
