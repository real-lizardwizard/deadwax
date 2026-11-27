import Testing
@testable import DeadwaxCore

/// The app's own back on a page pushed on the phone's tabs (notes/ios.md "No circles in the bars (27 Nov)"): when its
/// swipe may begin, when it is drawn at all, the name it takes from the page under, and its words.
@Suite struct PhoneBackRuleTests {
    @Test func theSwipeNeedsAPageUnderAndNothingMoving() {
        #expect(PhoneBackRule.swipeBegins(pages: 2, moving: false, hidden: false))
        #expect(PhoneBackRule.swipeBegins(pages: 5, moving: false, hidden: false))
        // the root is never popped: a swipe on one controller would leave the stack with none
        #expect(!PhoneBackRule.swipeBegins(pages: 1, moving: false, hidden: false))
        #expect(!PhoneBackRule.swipeBegins(pages: 0, moving: false, hidden: false))
        // never over a push or a pop already under way
        #expect(!PhoneBackRule.swipeBegins(pages: 3, moving: true, hidden: false))
        // never while the page has put its way back away (People, Change password while they write)
        #expect(!PhoneBackRule.swipeBegins(pages: 3, moving: false, hidden: true))
    }

    @Test func theAppsBackOnlyWhereItsSwipeIsGated() {
        // the page's own look decides once it has looked
        #expect(PhoneBackRule.drawsOwn(page: .gated, stack: false))
        #expect(PhoneBackRule.drawsOwn(page: .gated, stack: true))
        // no gate on its stack: iOS's own back stays, and its swipe with it - even when the tab's first page saw one
        #expect(!PhoneBackRule.drawsOwn(page: .ungated, stack: true))
        #expect(!PhoneBackRule.drawsOwn(page: .ungated, stack: false))
        // before it has looked: what the tab's first page found of the same stack
        #expect(PhoneBackRule.drawsOwn(page: .unasked, stack: true))
        #expect(!PhoneBackRule.drawsOwn(page: .unasked, stack: false))
    }

    @Test func theNameIsTheOneIOSsBackTakes() {
        #expect(PhoneBackRule.name(backItem: nil, backTitle: nil, title: "Library") == "Library")
        #expect(PhoneBackRule.name(backItem: nil, backTitle: "Albums", title: "Library") == "Albums")
        #expect(PhoneBackRule.name(backItem: "Back in Black", backTitle: "Albums", title: "Library") == "Back in Black")
        // words, not blanks
        #expect(PhoneBackRule.name(backItem: " ", backTitle: "", title: "AC/DC") == "AC/DC")
        #expect(PhoneBackRule.name(backItem: nil, backTitle: nil, title: "  ") == nil)
        #expect(PhoneBackRule.name(backItem: nil, backTitle: nil, title: nil) == nil)
    }

    @Test func aLongNameGivesWayToBack() {
        #expect(PhoneBackRule.words(.read("Library"), nameWidth: 52, pageWidth: 390) == "Library")
        // a third of the page, and no more
        #expect(PhoneBackRule.words(.read("Dance Gavin Dance"), nameWidth: 130, pageWidth: 390) == "Dance Gavin Dance")
        #expect(PhoneBackRule.words(.read("Dance Gavin Dance"), nameWidth: 131, pageWidth: 390) == "Back")
        // read, and no name, or none with words: Back
        #expect(PhoneBackRule.words(.read(nil), nameWidth: 0, pageWidth: 390) == "Back")
        #expect(PhoneBackRule.words(.read(" "), nameWidth: 4, pageWidth: 390) == "Back")
        // the page not measured yet: the name
        #expect(PhoneBackRule.words(.read("Library"), nameWidth: 52, pageWidth: 0) == "Library")
    }

    @Test func beforeTheNameIsReadTheChevronAlone() {
        // no words at all - never a "Back" that turns into the name a frame later
        #expect(PhoneBackRule.words(.unread, nameWidth: 0, pageWidth: 390) == "")
        #expect(PhoneBackRule.words(.unread, nameWidth: 0, pageWidth: 0) == "")
        #expect(PhoneBackRule.Under.unread.name == nil)
        #expect(PhoneBackRule.Under.read(nil).name == nil)
        #expect(PhoneBackRule.Under.read("Library").name == "Library")
        #expect(PhoneBackRule.Under.unread != .read(nil))
    }

    @Test func voiceOverSaysThePageThenBack() {
        #expect(PhonePieceWords.back(to: "Library") == "Library, Back")
        #expect(PhonePieceWords.back(to: "") == "Back")
        #expect(PhonePieceWords.back(to: "  ") == "Back")
        #expect(PhonePieceWords.backAlone == "Back")
    }
}
