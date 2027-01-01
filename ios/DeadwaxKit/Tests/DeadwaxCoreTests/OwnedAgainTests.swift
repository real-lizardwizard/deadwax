import Testing
@testable import DeadwaxCore

/// (1 Jan - notes/ios.md "The artist page's four (1 Jan)") When an artist page asks for the library's word again by itself.
@Suite("The library's word asked for again")
struct OwnedAgainTests {
    /// The waits it gives as every ask fails, the page in reach all along - `most` a stop for a rule that never ends.
    private func waits(_ rule: OwnedAgain, most: Int = 20) -> [Int] {
        var (rule, waits) = (rule, [Int]())
        while waits.count < most, let wait = rule.wait(online: true, known: false, out: false) {
            waits.append(wait)
            rule.asked()
        }
        return waits
    }

    @Test("An ask that fails is made again after 2, 5 and 15 seconds, then no more")
    func threeThenNone() {
        #expect(OwnedAgain.waitsMs == [2_000, 5_000, 15_000])
        #expect(waits(OwnedAgain()) == [2_000, 5_000, 15_000])
    }

    @Test("An ask dropped under one already out is made as that one ends - and is none of the three")
    func theDroppedOneFirst() {
        #expect(waits(OwnedAgain(dropped: true)) == [0, 2_000, 5_000, 15_000])
    }

    @Test("Nothing while it is known, out of reach, or one is out - and none of the three is spent by looking")
    func notNow() {
        for rule in [OwnedAgain(), OwnedAgain(dropped: true)] {
            #expect(rule.wait(online: false, known: false, out: false) == nil)
            #expect(rule.wait(online: true, known: true, out: false) == nil)
            #expect(rule.wait(online: true, known: false, out: true) == nil)
        }
        #expect(OwnedAgain().wait(online: true, known: false, out: false) == 2_000)
        #expect(OwnedAgain(dropped: true).wait(online: true, known: false, out: false) == 0)
    }
}
