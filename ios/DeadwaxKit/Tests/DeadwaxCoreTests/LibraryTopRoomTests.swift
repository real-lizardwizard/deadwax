import Foundation
import Testing
@testable import DeadwaxCore

/// (1 Dec) The iPhone's Library row, placed by its window (LibraryTopRoom): padded down by what of the window's top
/// inset its container's top doesn't clear - from the numbers James's phone gave (Debug, 20 and 25 Nov) - held while
/// something is presented, written only when it changed, and never fed by its own padding.
@Suite struct LibraryTopRoomTests {
    /// Laid out as it should be - the container at the window's top edge - the row comes down the whole inset: an
    /// iPhone 17 Pro's 62, a Home button's 20, none without an inset.
    @Test func aContainerAtTheTopComesDownTheWholeInset() {
        #expect(LibraryTopRoom.padding(windowTop: 62, containerTop: 0) == 62)
        #expect(LibraryTopRoom.padding(windowTop: 20, containerTop: 0) == 20)
        #expect(LibraryTopRoom.padding(windowTop: 0, containerTop: 0) == 0)
    }

    /// 25 Nov's container 15 above the window's edge, read after read ("row -15 · window 62 · SwiftUI -15"), and 20
    /// Nov's -117.3: the padding subtracts where the container is, so the row's top lands on the inset's foot - never
    /// the window's inset alone, which left the row in the island.
    @Test func aContainerAboveTheEdgeComesDownWhatItIsAboveItToo() {
        #expect(LibraryTopRoom.padding(windowTop: 62, containerTop: -15) == 77)
        #expect(LibraryTopRoom.padding(windowTop: 62, containerTop: -15) != 62, "the inset alone is 15 short")
        #expect(abs(LibraryTopRoom.padding(windowTop: 62, containerTop: -117.3) - 179.3) < 1e-9)
        for (windowTop, containerTop) in [(62.0, -15.0), (62, 0), (62, -117.3), (20, -4), (62, 30), (62, 62), (0, -10)] {
            let padding = LibraryTopRoom.padding(windowTop: windowTop, containerTop: containerTop)
            // where the row's top lands in the window: the container's top and the padding - at the inset's foot, or
            // lower where the container is lower still
            #expect(abs(containerTop + padding - max(windowTop, containerTop)) < 1e-9, "\(windowTop), \(containerTop)")
        }
    }

    /// A container already under the inset (the Mac's page under its title strip; a phone laid out lower) needs no
    /// padding - never a negative one.
    @Test func aContainerBelowTheInsetNeedsNone() {
        #expect(LibraryTopRoom.padding(windowTop: 62, containerTop: 62) == 0)
        #expect(LibraryTopRoom.padding(windowTop: 62, containerTop: 100) == 0)
        #expect(LibraryTopRoom.padding(windowTop: 28, containerTop: 52) == 0)
    }

    /// One way only: the padding is the reading's alone. The ground read is sized and placed by the container, so
    /// whatever padding was written, the next reading is the same numbers and writes nothing - one step, then still,
    /// for any container and inset (the loop that froze the app on 26 Nov fed the row's own frame back into its room).
    @Test func thePaddingNeverFeedsWhatIsRead() {
        for (windowTop, containerTop) in [(62.0, 0.0), (62, -15), (62, -117.3), (20, 0), (59, -1.5)] {
            var last: LibraryTopRoom.Reading?
            var writes = 0
            var padding = 0.0
            for _ in 0..<40 {
                // the ground's top is the container's, whatever the row's padding: the reader is handed the same two
                // numbers each time it reads
                switch LibraryTopRoom.take(windowTop: windowTop, containerTop: containerTop, presented: false, last: last) {
                case .new(let reading):
                    last = reading
                    padding = reading.padding
                    writes += 1
                case .same, .held:
                    break
                }
            }
            #expect(writes == 1, "\(windowTop), \(containerTop): written once, then nothing")
            #expect(padding == LibraryTopRoom.padding(windowTop: windowTop, containerTop: containerTop))
        }
    }

    /// Only when it changed: the same two numbers write nothing; either one moved, the new reading.
    @Test func aReadingIsWrittenOnlyWhenItChanged() {
        let kept = LibraryTopRoom.Reading(windowTop: 62, containerTop: 0)
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: 0, presented: false, last: nil) == .new(kept),
                "the first reading is written")
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: 0, presented: false, last: kept) == .same)
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: -15, presented: false, last: kept)
            == .new(LibraryTopRoom.Reading(windowTop: 62, containerTop: -15)))
        #expect(LibraryTopRoom.take(windowTop: 20, containerTop: 0, presented: false, last: kept)
            == .new(LibraryTopRoom.Reading(windowTop: 20, containerTop: 0)))
    }

    /// Held while something is presented over the window or the Library: nothing is taken, whatever the numbers - a
    /// page sheet scales and moves what it covers, so its reading is the card's - and the last value stands. Once it has
    /// gone, the reading is taken as any other.
    @Test func underAPresentationNothingIsTaken() {
        let kept = LibraryTopRoom.Reading(windowTop: 62, containerTop: 0)
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: 0, presented: true, last: kept) == .held)
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: 41.5, presented: true, last: kept) == .held,
                "the card's top under a page sheet")
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: -117.3, presented: true, last: kept) == .held)
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: 10, presented: true, last: nil) == .held,
                "not even a first reading")
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: 0, presented: false, last: kept) == .same,
                "gone: read again, and the same place writes nothing")
        #expect(LibraryTopRoom.take(windowTop: 62, containerTop: -15, presented: false, last: kept)
            == .new(LibraryTopRoom.Reading(windowTop: 62, containerTop: -15)))
    }

    /// Debug's line: the window's inset, the container's top and the padding - whole when whole, else to a tenth.
    @Test func debugSaysTheTwoNumbersAndThePadding() {
        #expect(LibraryTopRoom.Reading(windowTop: 62, containerTop: 0).line == "window 62 \u{00B7} container 0 \u{00B7} down 62")
        #expect(LibraryTopRoom.Reading(windowTop: 62, containerTop: -15).line
            == "window 62 \u{00B7} container -15 \u{00B7} down 77")
        #expect(LibraryTopRoom.Reading(windowTop: 62, containerTop: -117.3).line
            == "window 62 \u{00B7} container -117.3 \u{00B7} down 179.3")
        #expect(LibraryTopRoom.Reading(windowTop: 20, containerTop: 52).line == "window 20 \u{00B7} container 52 \u{00B7} down 0")
        #expect(LibraryTopRoom.Reading(windowTop: 61.66, containerTop: 0).line
            == "window 61.7 \u{00B7} container 0 \u{00B7} down 61.7")
    }

    /// (After App Design's look) A cold open draws the row where the phone's window last put it: the kept inset, the
    /// container taken as at the top - 62 down on an iPhone 17 Pro from the first frame. Nothing kept (the first open
    /// after an install), or a kept 0 or nonsense, seeds nothing and the row waits for its first reading.
    @Test func aColdOpenStartsFromTheInsetLastKept() {
        #expect(LibraryTopRoom.seed(keptWindowTop: 62) == LibraryTopRoom.Reading(windowTop: 62, containerTop: 0))
        #expect(LibraryTopRoom.seed(keptWindowTop: 62)?.padding == 62)
        #expect(LibraryTopRoom.seed(keptWindowTop: 20)?.padding == 20)
        #expect(LibraryTopRoom.seed(keptWindowTop: 0) == nil)
        #expect(LibraryTopRoom.seed(keptWindowTop: -3) == nil)
        #expect(LibraryTopRoom.seed(keptWindowTop: .nan) == nil)
        #expect(LibraryTopRoom.seed(keptWindowTop: .infinity) == nil)
        #expect(LibraryTopRoom.keptKey == "deadwax.libraryRow.windowTop")
    }
}
