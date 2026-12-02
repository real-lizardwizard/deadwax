import Foundation

// The queue's covers come sooner (2 Dec - iphone-redesign.md "The queue's covers come sooner", App Design's rule, both
// apps; notes/ios.md "The queue's covers come sooner (2 Dec)"). James, of the queue's covers: "they're just a little
// slow to load". A queue row asked its cover only as it came into view, at a list row's 128, and drew nothing while a
// larger size of the same cover was already held. Now what is kept draws at once (`standIns`), and the covers of the
// song playing and of the rows to come are asked ahead (`ahead`), two at a time, behind everything else asked of the
// cover cache (`CoversAhead`). The app's CoverCache makes the fetches; which, in what order and when is decided here.

/// Which of the queue's covers are asked ahead, and what may stand in for a row's own while it comes.
public enum QueueCovers {
    /// How many rows to come have their covers asked ahead - App Design's number. A row past it asks as it comes into
    /// view, as before.
    public static let rowsAhead = 24
    /// How many of those fetches are out at once - App Design's number.
    public static let atOnce = 2

    /// The cover ids asked ahead when the queue or the place in it changes, in the order they're drawn: the song
    /// playing's, then the first `rowsAhead` rows to come - Playing Next's, then the list's (Autoplay's among them, at
    /// its tail), as Up Next draws them - each id once (one album's songs mostly share one), an empty one left out, and
    /// one `held` - drawn without the network: in the cache at the size asked, or kept with a download - left out.
    /// None while deadwax can't be reached: nothing would answer (the cover cache's own rule).
    public static func ahead(_ view: UpNextView, online: Bool, held: (String) -> Bool) -> [String] {
        guard online else { return [] }
        let toCome = (view.added + (view.list?.rows ?? [])).prefix(rowsAhead).map(\.track.coverArt)
        var seen = Set<String>()
        var ids: [String] = []
        for id in [view.playing?.coverArt] + toCome {
            guard let id, !id.isEmpty, seen.insert(id).inserted, !held(id) else { continue }
            ids.append(id)
        }
        return ids
    }

    /// The sizes that may stand in for a cover asked at `step` while it comes - a queue row's alone: each LARGER size
    /// asked (CoverSize.steps), nearest first, drawn down. Never a smaller one drawn up: soft where the row's own isn't.
    public static func standIns(for step: Int) -> [Int] {
        CoverSize.steps.filter { $0 > step }
    }
}

/// The queue's covers asked ahead, as they go: what waits, in order, and what is out - `QueueCovers.atOnce` at most -
/// behind every other ask of the cover cache. The app's CoverCache starts the fetches `start` names, calls off the ones
/// `want` hands back and tells `ended` of each end; nothing here fetches.
public struct CoversAhead: Sendable, Equatable {
    /// The last list wanted, as it was asked (`want`).
    public private(set) var wanted: [String] = []
    /// Not asked yet, in the order they're drawn.
    public private(set) var waiting: [String] = []
    /// Out now, in the order they were started.
    public private(set) var out: [String] = []

    public init() {}

    /// A newer queue or place: its list replaces what waits. A fetch out for a cover still wanted runs on - never asked
    /// twice - and one no longer wanted is called off: handed back, for the app to cancel. The same list again changes
    /// nothing.
    public mutating func want(_ ids: [String]) -> [String] {
        guard ids != wanted else { return [] }
        return again(ids)
    }

    /// (After review) deadwax is back: the list the queue wants now asked again whole, even the same list - a change
    /// made while deadwax couldn't be reached wanted nothing (`QueueCovers.ahead`, offline), and a fetch that failed as
    /// it went away has ended, so `want` alone would ask neither again. A fetch out for a cover still wanted runs on -
    /// never asked twice - and one no longer wanted is handed back to be called off.
    public mutating func again(_ ids: [String]) -> [String] {
        wanted = ids
        let keep = Set(ids)
        let off = out.filter { !keep.contains($0) }
        out.removeAll { !keep.contains($0) }
        waiting = ids.filter { !out.contains($0) }
        return off
    }

    /// The fetches to start now, from the front of what waits: none while anything else is asking the cache - a view on
    /// screen goes first, always - nor while deadwax can't be reached; a cover held by now (a view asked it meanwhile)
    /// let go unasked; never more than `QueueCovers.atOnce` out.
    public mutating func start(othersAsking: Bool, online: Bool, held: (String) -> Bool) -> [String] {
        guard online, !othersAsking else { return [] }
        var started: [String] = []
        while out.count < QueueCovers.atOnce, !waiting.isEmpty {
            let id = waiting.removeFirst()
            if held(id) { continue }
            out.append(id)
            started.append(id)
        }
        return started
    }

    /// A fetch ended - landed or failed. (One `want` called off is out of `out` already.)
    public mutating func ended(_ id: String) {
        out.removeAll { $0 == id }
    }
}
