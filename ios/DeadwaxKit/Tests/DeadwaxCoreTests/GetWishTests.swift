import Foundation
import Testing
@testable import DeadwaxCore

/// (U8a - notes/ios.md "A row's Get starts Sources (U8a) (5 Dec)") A Search row's Get opens the album you don't have's
/// page with Sources starting: the one-shot wish (GetWish) spent the first time Sources starts, lapsing as its page leaves
/// the front, never started again on coming back - and a row's own action, its double-click, Return and VoiceOver's
/// default, opening the page alone (SearchTable.opening).
@Suite struct GetWishTests {
    /// Each condition of the first moment the page could Get by hand, on its own.
    private struct Can {
        var chosen = true
        var allowed = true
        var online = true
        var shown = true
        var active = true

        func starts(_ wanted: String?, page: String = "group:dummy") -> Bool {
            GetWish.starts(wanted, page: page, chosen: chosen, allowed: allowed, online: online, shown: shown,
                           active: active)
        }
    }

    @Test func theWishLastsOnlyWhileItsPageIsInFrontWithNowPlayingNotOverIt() {
        #expect(GetWish.lasts("group:dummy", front: "group:dummy", covered: false))
        #expect(!GetWish.lasts("group:dummy", front: "artist:portishead", covered: false), "a page pushed over it")
        #expect(!GetWish.lasts("group:dummy", front: "group:third", covered: false), "another album's page")
        #expect(!GetWish.lasts("group:dummy", front: nil, covered: false), "popped, or another tab at its root")
        #expect(!GetWish.lasts("group:dummy", front: "group:dummy", covered: true), "Now Playing over it")
    }

    @Test func itStartsTheFirstMomentThePageCouldGetByHand() {
        #expect(Can().starts("group:dummy"))
        #expect(!Can().starts(nil), "no wish: the rest of the row, an artist's page, Back, a tab come back to")
        #expect(!Can().starts("group:third"), "another page's wish")
        #expect(!Can(chosen: false).starts("group:dummy"), "the pressings not in, or none chosen")
        #expect(!Can(allowed: false).starts("group:dummy"), "without Get albums")
        #expect(!Can(online: false).starts("group:dummy"), "deadwax out of reach")
        #expect(!Can(shown: false).starts("group:dummy"), "the page not the one shown")
        #expect(!Can(active: false).starts("group:dummy"), "the app not in front")
    }

    @Test func itIsSpentTheFirstTimeSourcesStarts() {
        #expect(GetWish.spent("group:dummy", startedOn: "group:dummy") == nil)
        #expect(GetWish.spent("group:dummy", startedOn: "group:third") == "group:dummy", "another page's is kept")
        #expect(GetWish.spent(nil as String?, startedOn: "group:dummy") == nil)
    }

    /// The page's life with a wish, step by step: the pressings loading, then failing and asked again with Try Again,
    /// Sources started once, then closed, the page left and come back to - never again by itself.
    @Test func onceAndNeverOnComingBack() {
        var wanted: String? = "group:dummy"
        var can = Can(chosen: false)
        #expect(!can.starts(wanted), "the pressings loading")
        // they failed: the page says why with Try Again, still in front - the wish lasts
        #expect(GetWish.lasts("group:dummy", front: "group:dummy", covered: false))
        #expect(!can.starts(wanted))
        // Try Again's pressings land: it starts then
        can.chosen = true
        #expect(can.starts(wanted))
        wanted = GetWish.spent(wanted, startedOn: "group:dummy")
        #expect(wanted == nil && !can.starts(wanted), "spent: Cancel leaves the page, nothing starts again")
        // a wish not yet spent, its page left (another tab) and come back to: it lapsed as the page left
        var pending: String? = "group:dummy"
        if let shown = pending, !GetWish.lasts(shown, front: nil, covered: false) { pending = nil }
        #expect(pending == nil && !can.starts(pending), "come back to, it doesn't start")
    }

    /// (U8a's fix round) Two views of one route - the same page pushed twice, or drawn twice in one pass: both see the
    /// wish start in the same draw, and each acts only while the wish is still its own (GroupView's `if starts,
    /// navigation.getWanted == route`) - the first spends it, so the second does nothing.
    @Test func twoViewsOfOneRouteStartSourcesOnce() {
        let route = "group:dummy"
        var wanted: String? = route
        let seen = [Can().starts(wanted, page: route), Can().starts(wanted, page: route)]
        #expect(seen == [true, true], "both views see it start in the same draw")
        var started = 0
        for starts in seen where starts && wanted == route {
            started += 1
            wanted = GetWish.spent(wanted, startedOn: route)
        }
        #expect(started == 1 && wanted == nil)
    }

    /// (U8a's fix round) A Get on the page already in front - a quick second tap, its push declined (`openGroup`): wished
    /// only while no Sources has started on that page since it came to the front. One page, one Sources.
    @Test func aGetOnThePageInFrontStartsSourcesOnce() {
        #expect(!GetWish.again("group:dummy", startedOn: "group:dummy"), "a double tap on Get, the first's started")
        #expect(GetWish.again("group:dummy", startedOn: nil), "the row's tap, then its Get: nothing started yet")
        #expect(GetWish.again("group:dummy", startedOn: "group:third"), "Sources last started on another page")
        // a double tap on Get with the pressings still loading: the second wishes the same page again - one wish
        var wanted: String? = "group:dummy"
        var started: String?
        if GetWish.again("group:dummy", startedOn: started) { wanted = "group:dummy" }
        #expect(wanted == "group:dummy")
        // the pressings land: it starts once, spent; a later tap on the same page in front wishes nothing
        wanted = GetWish.spent(wanted, startedOn: "group:dummy")
        started = "group:dummy"
        #expect(wanted == nil && !GetWish.again("group:dummy", startedOn: started))
    }

    /// (Q2) A row's own action opens the page alone: its double-click, Return and VoiceOver's default never Get. Every
    /// other row's is its main button's, as before.
    @Test func aRowsOwnActionOpensAGetRowsPageAlone() {
        #expect(SearchTable.opening([.get]) == .open)
        #expect(SearchTable.opening([.open]) == .open)
        #expect(SearchTable.opening([.play, .open]) == .play, "a song still plays from its double-click")
        #expect(SearchTable.opening([]) == nil)
        let roseland = SearchTable.actions(.group(SearchAlbumsTests.roseland), plays: false, held: false)
        #expect(roseland == [.get] && SearchTable.opening(roseland) == .open, "the album you don't have: its button Gets")
        let third = SearchTable.actions(.group(SearchAlbumsTests.third), plays: false, held: true)
        #expect(SearchTable.opening(third) == .open, "a row that says Open is unchanged")
    }
}
