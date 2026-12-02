import Foundation
import Testing
@testable import DeadwaxCore

/// The queue's covers come sooner (2 Dec - notes/ios.md "The queue's covers come sooner (2 Dec)"; iphone-redesign.md's
/// rule of that name): which covers are asked ahead (QueueCovers.ahead), what stands in for a row's own while it comes
/// (QueueCovers.standIns), the fetches ahead as they go (CoversAhead) - and the fetches counted, before and after,
/// against a fake Navidrome that counts them.
@Suite struct QueueCoversTests {
    static func song(_ id: String, cover: String?, album: String = "Mezzanine") -> QueueTrack {
        QueueTrack(id: id, title: id, artist: "Massive Attack", album: album, albumId: album, coverArt: cover,
                   duration: 200)
    }

    /// An album played from its first song: Up Next as the queue draws it.
    static func album(_ covers: [String?]) -> UpNextView {
        let tracks = covers.enumerated().map { song("s\($0.offset)", cover: $0.element) }
        return upNextView(startUpNext(tracks, start: 0, id: "q"), .off)
    }

    /// Nothing held.
    static func none(_ id: String) -> Bool { false }

    // MARK: which covers

    /// The song playing's first, then the rows to come as they're drawn - Playing Next's, then the list's - each cover
    /// once: an album's songs sharing one are one fetch.
    @Test func theSongPlayingFirstThenTheRowsInOrderEachOnce() {
        let tracks = [Self.song("s0", cover: "al-1"), Self.song("s1", cover: "al-1"), Self.song("s2", cover: "mf-2"),
                      Self.song("s3", cover: "al-1"), Self.song("s4", cover: "mf-4")]
        var queue = startUpNext(tracks, start: 0, id: "q")
        queue = withLast(queue, [Self.song("added", cover: "al-9", album: "Blue Lines"), Self.song("again", cover: "mf-2")])
        let view = upNextView(queue, .off)
        #expect(view.added.map(\.track.coverArt) == ["al-9", "mf-2"])
        #expect(QueueCovers.ahead(view, online: true, held: Self.none) == ["al-1", "al-9", "mf-2", "mf-4"])
    }

    /// 24 rows to come, and the song playing: the 25th row's cover isn't asked - it asks as it comes into view. The cap
    /// counts rows, not covers.
    @Test func cappedAtTwentyFourRowsToCome() {
        #expect(QueueCovers.rowsAhead == 24)
        let view = Self.album((0..<40).map { "mf-\($0)" })
        let ids = QueueCovers.ahead(view, online: true, held: Self.none)
        #expect(ids == (0...24).map { "mf-\($0)" })
        #expect(ids.count == 1 + QueueCovers.rowsAhead)
        #expect(!ids.contains("mf-25"))
        // 24 rows of one cover, then a 25th of its own: one cover asked, and not the 25th's
        let shared = Self.album(Array(repeating: "al-1", count: 25) + ["mf-25", "mf-26"])
        #expect(QueueCovers.ahead(shared, online: true, held: Self.none) == ["al-1"])
        // fewer than 24 to come: every one
        #expect(QueueCovers.ahead(Self.album(["al-1", "mf-1", "mf-2"]), online: true, held: Self.none) == ["al-1", "mf-1", "mf-2"])
    }

    /// Autoplay's rows are the list's tail (Station.split draws them under their own heading): within the 24, theirs too.
    @Test func theListsTailCountsAsItsRows() {
        let tracks = (0..<5).map { Self.song("s\($0)", cover: "al-1") }
        let queue = withStation(startUpNext(tracks, start: 0, id: "q"),
                                [Self.song("radio", cover: "al-radio", album: "Protection")], .off)
        #expect(QueueCovers.ahead(upNextView(queue, .off), online: true, held: Self.none) == ["al-1", "al-radio"])
    }

    /// A cover held - in the cache at the size asked, or kept with a download - is left out, wherever it is; the rest
    /// keep their order.
    @Test func heldCoversAreLeftOut() {
        let view = Self.album(["mf-0", "mf-1", "mf-2", "mf-3"])
        #expect(QueueCovers.ahead(view, online: true, held: { $0 == "mf-0" || $0 == "mf-2" }) == ["mf-1", "mf-3"])
        #expect(QueueCovers.ahead(view, online: true, held: { _ in true }).isEmpty)
    }

    /// While deadwax can't be reached, nothing: nothing would answer.
    @Test func offlineNothing() {
        let view = Self.album(["mf-0", "mf-1", "mf-2"])
        #expect(QueueCovers.ahead(view, online: false, held: Self.none).isEmpty)
    }

    /// A song with no cover, or an empty one, asks nothing; nothing playing, nothing at all.
    @Test func noCoverAndNothingPlayingAskNothing() {
        #expect(QueueCovers.ahead(Self.album([nil, "", "mf-2", nil]), online: true, held: Self.none) == ["mf-2"])
        #expect(QueueCovers.ahead(upNextView(.empty, .off), online: true, held: Self.none).isEmpty)
    }

    // MARK: what stands in

    /// A larger size held stands in, nearest first - never a smaller one drawn up.
    @Test func onlyALargerSizeStandsIn() {
        #expect(QueueCovers.standIns(for: CoverSize.row) == [CoverSize.tile, CoverSize.hero])
        #expect(QueueCovers.standIns(for: CoverSize.tile) == [CoverSize.hero])
        #expect(QueueCovers.standIns(for: CoverSize.hero).isEmpty)
        for step in CoverSize.steps {
            #expect(QueueCovers.standIns(for: step).allSatisfy { $0 > step })
            #expect(!QueueCovers.standIns(for: step).contains(step))
        }
    }

    // MARK: as they go

    /// Two out at most, however many wait; each end lets the next go.
    @Test func atMostTwoOutAtOnce() {
        #expect(QueueCovers.atOnce == 2)
        var ahead = CoversAhead()
        #expect(ahead.want(["a", "b", "c", "d", "e"]).isEmpty)
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["a", "b"])
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none).isEmpty)
        ahead.ended("a")
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["c"])
        #expect(ahead.out == ["b", "c"] && ahead.waiting == ["d", "e"])
        var most = 0
        while !ahead.out.isEmpty {
            ahead.ended(ahead.out[0])
            _ = ahead.start(othersAsking: false, online: true, held: Self.none)
            most = max(most, ahead.out.count)
        }
        #expect(most == 2 && ahead.waiting.isEmpty)
    }

    /// While anything else asks the cache - a view on screen - no fetch ahead begins; once nothing does, they go.
    @Test func aViewsAskGoesFirst() {
        var ahead = CoversAhead()
        _ = ahead.want(["a", "b", "c"])
        #expect(ahead.start(othersAsking: true, online: true, held: Self.none).isEmpty)
        #expect(ahead.out.isEmpty && ahead.waiting == ["a", "b", "c"])
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["a", "b"])
        // one out ends while a view asks: the next waits for the view
        ahead.ended("a")
        #expect(ahead.start(othersAsking: true, online: true, held: Self.none).isEmpty)
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["c"])
    }

    /// A newer queue or place: a fetch out for a cover no longer wanted is called off, one still wanted runs on (never
    /// asked twice), and what waits is the new list's.
    @Test func aSupersededPrefetchIsCalledOff() {
        var ahead = CoversAhead()
        _ = ahead.want(["a", "b", "c", "d"])
        _ = ahead.start(othersAsking: false, online: true, held: Self.none)
        #expect(ahead.want(["b", "x", "y"]) == ["a"])
        #expect(ahead.out == ["b"] && ahead.waiting == ["x", "y"])
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["x"])
        // nothing wanted (the queue stopped, or deadwax went away): everything out called off, nothing waits
        #expect(ahead.want([]) == ["b", "x"])
        #expect(ahead.out.isEmpty && ahead.waiting.isEmpty)
    }

    /// The same list again (a change that moved no row's cover) changes nothing: what ended isn't asked again.
    @Test func theSameListAgainChangesNothing() {
        var ahead = CoversAhead()
        _ = ahead.want(["a", "b", "c"])
        _ = ahead.start(othersAsking: false, online: true, held: Self.none)
        ahead.ended("a")
        let before = ahead
        #expect(ahead.want(["a", "b", "c"]).isEmpty)
        #expect(ahead == before)
    }

    /// A cover held by the time its turn comes - a view asked it meanwhile - is let go unasked.
    @Test func aCoverHeldByNowIsLetGo() {
        var ahead = CoversAhead()
        _ = ahead.want(["a", "b", "c"])
        #expect(ahead.start(othersAsking: false, online: true, held: { $0 == "a" }) == ["b", "c"])
        #expect(ahead.waiting.isEmpty)
    }

    /// While deadwax can't be reached, nothing begins; what waits goes once it can.
    @Test func offlineStartsNothing() {
        var ahead = CoversAhead()
        _ = ahead.want(["a", "b"])
        #expect(ahead.start(othersAsking: false, online: false, held: Self.none).isEmpty)
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["a", "b"])
    }

    /// (After review) deadwax went away with fetches out, and they failed: as it's back, the queue as it was last asked
    /// is asked again whole - the same list again would ask nothing of what failed (`want`), `again` does - while a
    /// fetch still out runs on, never asked twice. A change made while it was away wanted nothing; back, what the queue
    /// wants now. (The cover cache asks `again` as deadwax comes back - CoverCache.reach.)
    @Test func askedAgainOnceBack() {
        let view = Self.album(["mf-0", "mf-1", "mf-2"])
        var ahead = CoversAhead()
        _ = ahead.want(QueueCovers.ahead(view, online: true, held: Self.none))
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["mf-0", "mf-1"])
        // deadwax goes away: both fail
        ahead.ended("mf-0")
        ahead.ended("mf-1")
        #expect(ahead.start(othersAsking: false, online: false, held: Self.none).isEmpty)
        // back, the queue as it was: the same list wanted again asks nothing of what failed...
        var same = ahead
        #expect(same.want(QueueCovers.ahead(view, online: true, held: Self.none)).isEmpty)
        #expect(same.start(othersAsking: false, online: true, held: Self.none) == ["mf-2"])
        // ...asked again, it does
        #expect(ahead.again(QueueCovers.ahead(view, online: true, held: Self.none)).isEmpty)
        #expect(ahead.start(othersAsking: false, online: true, held: Self.none) == ["mf-0", "mf-1"])
        // a fetch out as it's asked again runs on, never asked twice; one no longer wanted is called off
        #expect(ahead.again(["mf-1", "mf-2"]) == ["mf-0"])
        #expect(ahead.out == ["mf-1"] && ahead.waiting == ["mf-2"])

        // the queue moved on while deadwax was away: nothing wanted then, what was out called off...
        var moved = CoversAhead()
        _ = moved.want(QueueCovers.ahead(view, online: true, held: Self.none))
        _ = moved.start(othersAsking: false, online: true, held: Self.none)
        let next = Self.album(["mf-1", "mf-2", "mf-3"])
        #expect(moved.want(QueueCovers.ahead(next, online: false, held: Self.none)) == ["mf-0", "mf-1"])
        #expect(moved.out.isEmpty && moved.waiting.isEmpty)
        // ...back, the queue's list as it is now
        #expect(moved.again(QueueCovers.ahead(next, online: true, held: Self.none)).isEmpty)
        #expect(moved.start(othersAsking: false, online: true, held: Self.none) == ["mf-1", "mf-2"])
    }

    // MARK: the fetches counted, before and after

    /// A fake Navidrome that counts every cover fetch asked of it - each answered `latency` ms after it was asked - under
    /// the cover cache's own sharing (one fetch per cover while it is held or on its way), with the queue's rows asking
    /// theirs as they come into view (before), and the prefetch (after). Time is the fake's, in ms - not a device's.
    struct CountingNavidrome {
        let latency: Int
        let ahead: Bool
        var now = 0
        /// in the cache at a row's 128
        var held: Set<String> = []
        /// in the cache at a larger size: the song playing's, at Now Playing's 1024 (and the mini player's 400)
        var heldLarger: Set<String> = []
        /// on its way, and when it lands
        var landing: [String: Int] = [:]
        var viewsWaiting: [String: Int] = [:]
        var fetches: [(id: String, at: Int)] = []
        var schedule = CoversAhead()

        init(latency: Int, ahead: Bool) {
            self.latency = latency
            self.ahead = ahead
        }

        mutating func fetch(_ id: String) {
            fetches.append((id, now))
            landing[id] = now + latency
        }

        /// The queue set, or the place in it moved.
        mutating func queueSet(_ view: UpNextView) {
            if let playing = view.playing?.coverArt { heldLarger.insert(playing) }
            guard ahead else { return }
            let held = self.held
            // called off: gone, unless a view waits on it too (the cache's fetch runs on for it)
            for id in schedule.want(QueueCovers.ahead(view, online: true, held: { held.contains($0) }))
            where viewsWaiting[id] == nil {
                landing[id] = nil
            }
            pump()
        }

        mutating func pump() {
            let held = self.held
            let started = schedule.start(othersAsking: viewsWaiting.values.reduce(0, +) > 0, online: true,
                                         held: { held.contains($0) })
            for id in started where landing[id] == nil { fetch(id) }
        }

        /// Rows come into view, each asking its cover: how many are drawn at once - held, or (after) a larger size held
        /// standing in.
        mutating func show(_ covers: [String]) -> Int {
            var atOnce = 0
            for id in covers {
                if held.contains(id) || (ahead && heldLarger.contains(id)) { atOnce += 1 }
                guard !held.contains(id) else { continue }
                if landing[id] == nil { fetch(id) }
                viewsWaiting[id, default: 0] += 1
            }
            return atOnce
        }

        /// Time passes to `time`: each fetch lands when it does, and the prefetch moves on.
        mutating func run(until time: Int) {
            while let next = landing.values.min(), next <= time {
                now = next
                for (id, at) in landing where at == next {
                    landing[id] = nil
                    viewsWaiting[id] = nil
                    held.insert(id)
                    schedule.ended(id)
                }
                pump()
            }
            now = time
        }

        func asked(before time: Int) -> Int { fetches.filter { $0.at < time }.count }
        func askedTwice() -> Bool { Set(fetches.map(\.id)).count != fetches.count }
    }

    struct Counted: Equatable {
        /// fetches asked in the first second after the queue was set, the queue not open
        let firstSecond: Int
        /// covers in the cache one second after the queue was set
        let inCacheAtOneSecond: Int
        /// fetches in all for the song playing and the first 24 rows, scrolled through
        let firstRows: Int
        /// of the first 10 rows (the song playing and 9), drawn at once when the queue is opened a second after it was set
        let drawnAtOnceOpenedAtOneSecond: Int
        /// fetches asked in the first second when the queue is open as it's set (a row tapped): its 10 rows' first
        let firstSecondOpen: Int
    }

    static let latency = 250
    static let inView = 10

    static func count(_ view: UpNextView, ahead: Bool) -> Counted {
        let rows = [view.playing?.coverArt].compactMap { $0 }
            + (view.added + (view.list?.rows ?? [])).compactMap(\.track.coverArt)
        let firstRows = Array(rows.prefix(1 + QueueCovers.rowsAhead))
        let inView = Array(rows.prefix(Self.inView))

        // the queue set, not open: a second goes by, then the first 24 rows are scrolled through
        var closed = CountingNavidrome(latency: latency, ahead: ahead)
        closed.queueSet(view)
        closed.run(until: 1000)
        let firstSecond = closed.asked(before: 1000)
        let inCache = closed.held.count
        _ = closed.show(firstRows)
        closed.run(until: 60_000)
        #expect(!closed.askedTwice())

        // the queue opened a second after it was set: its first rows in view
        var opened = CountingNavidrome(latency: latency, ahead: ahead)
        opened.queueSet(view)
        opened.run(until: 1000)
        let atOnce = opened.show(inView)
        opened.run(until: 60_000)
        _ = opened.show(firstRows)
        opened.run(until: 120_000)
        #expect(!opened.askedTwice())

        // the queue open as it's set: its rows in view ask at once, the prefetch behind them
        var open = CountingNavidrome(latency: latency, ahead: ahead)
        open.queueSet(view)
        _ = open.show(inView)
        open.run(until: 1000)
        let firstSecondOpen = open.asked(before: 1000)
        // every row in view asked at once; a fetch for a row out of view (one ahead) only once theirs had landed
        #expect(open.fetches.filter { inView.contains($0.id) }.allSatisfy { $0.at == 0 })
        #expect(open.fetches.filter { !inView.contains($0.id) }.allSatisfy { $0.at >= latency })
        open.run(until: 60_000)
        _ = open.show(firstRows)
        open.run(until: 120_000)
        #expect(!open.askedTwice())

        return Counted(firstSecond: firstSecond, inCacheAtOneSecond: inCache, firstRows: closed.fetches.count,
                       drawnAtOnceOpenedAtOneSecond: atOnce, firstSecondOpen: firstSecondOpen)
    }

    /// (After review) A view's ask starts at once, ahead of the fetches waiting ahead: a row far down shown while two are
    /// out is fetched as it's shown - not after the nine covers waiting before its own - and nothing more ahead begins
    /// until it has landed; its cover, when its turn ahead comes, is held, so let go unasked.
    @Test func aViewsAskStartsBeforeTheFetchesWaitingAhead() {
        var navidrome = CountingNavidrome(latency: Self.latency, ahead: true)
        navidrome.queueSet(Self.album((1...12).map { "mf-\($0)" }))
        #expect(navidrome.fetches.map(\.id) == ["mf-1", "mf-2"])
        #expect(navidrome.schedule.waiting.first == "mf-3" && navidrome.schedule.waiting.contains("mf-12"))
        navidrome.run(until: 100)
        _ = navidrome.show(["mf-12"])
        navidrome.run(until: 1000)
        let order = navidrome.fetches.prefix(5).map { "\($0.id)@\($0.at)" }
        #expect(order == ["mf-1@0", "mf-2@0", "mf-12@100", "mf-3@350", "mf-4@350"])
        navidrome.run(until: 60_000)
        #expect(navidrome.fetches.count == 12)
        #expect(!navidrome.askedTwice())
    }

    /// The numbers in notes/ios.md "The queue's covers come sooner (2 Dec)": a one-album queue of 12 songs with and
    /// without per-song pictures, and a shuffled queue of 50 songs from 23 albums - each fetch taking the fake 250 ms, the
    /// queue's first 10 rows in view.
    @Test func fetchesCountedBeforeAndAfter() {
        // one album, every song its album's cover
        let shared = Self.album(Array(repeating: "al-mezzanine", count: 12))
        #expect(Self.count(shared, ahead: false) == Counted(firstSecond: 0, inCacheAtOneSecond: 0, firstRows: 1,
                                                            drawnAtOnceOpenedAtOneSecond: 0, firstSecondOpen: 1))
        #expect(Self.count(shared, ahead: true) == Counted(firstSecond: 1, inCacheAtOneSecond: 1, firstRows: 1,
                                                           drawnAtOnceOpenedAtOneSecond: 10, firstSecondOpen: 1))

        // one album, every song a picture of its own
        let own = Self.album((1...12).map { "mf-\($0)" })
        #expect(Self.count(own, ahead: false) == Counted(firstSecond: 0, inCacheAtOneSecond: 0, firstRows: 12,
                                                         drawnAtOnceOpenedAtOneSecond: 0, firstSecondOpen: 10))
        #expect(Self.count(own, ahead: true) == Counted(firstSecond: 8, inCacheAtOneSecond: 8, firstRows: 12,
                                                        drawnAtOnceOpenedAtOneSecond: 8, firstSecondOpen: 12))

        // shuffled: 50 songs from 23 albums, each its album's cover - the 24th and 25th songs' albums the 1st's and 2nd's
        let shuffled = upNextView(startUpNext((0..<50).map { Self.song("s\($0)", cover: "al-\(($0 * 7) % 23)") },
                                              start: 0, id: "q"), .off)
        #expect(Set(([shuffled.playing!] + shuffled.list!.rows.prefix(24).map(\.track)).compactMap(\.coverArt)).count == 23)
        #expect(Self.count(shuffled, ahead: false) == Counted(firstSecond: 0, inCacheAtOneSecond: 0, firstRows: 23,
                                                              drawnAtOnceOpenedAtOneSecond: 0, firstSecondOpen: 10))
        #expect(Self.count(shuffled, ahead: true) == Counted(firstSecond: 8, inCacheAtOneSecond: 8, firstRows: 23,
                                                             drawnAtOnceOpenedAtOneSecond: 8, firstSecondOpen: 16))
    }
}
