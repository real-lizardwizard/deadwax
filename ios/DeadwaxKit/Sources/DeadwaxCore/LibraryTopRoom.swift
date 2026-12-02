import Foundation

/// (1 Dec - notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1 Dec)") How far the iPhone's
/// Library row comes down from the top of its container: what of its window's top safe area (the status bar, the
/// Dynamic Island) the container's top doesn't already clear.
///
/// The Library's root hides iOS's navigation bar again - the pager under a visible bar was an endless layout pass on
/// open (27 Nov to 1 Dec) - and draws its own row (LibraryTop). The root ignores SwiftUI's top safe area there, which was
/// the short one (0 where the window's was 62, 15 to 25 Nov), so the row stands at the container's top and is padded
/// down by this. Both numbers are UIKit's, read in the container's own window by a view in the root's full-bleed ground
/// (LibraryWindowTop): the window's top inset, and where the container's top is in that window - not always 0 (25 Nov:
/// -15, read after read; 20 Nov: -117.3 for a moment). So the padding subtracts where the container is, never the
/// window's inset alone.
///
/// ONE WAY ONLY: what is read is the ground's frame - sized and placed by the container, never by the row or this
/// padding - and its window's inset. Nothing the row does can change either, so a padding can never be read back and
/// padded again: no loop (LibraryTopRoomTests; tests/test_ios_palette.py's
/// test_the_librarys_row_is_placed_by_the_window_one_way holds where each is read and applied).
public enum LibraryTopRoom {
    /// The row's top padding: the window's top inset (`windowTop`) less where the container's top stands in that window
    /// (`containerTop`) - never less than 0, for a container already under the inset needs none.
    public static func padding(windowTop: Double, containerTop: Double) -> Double {
        max(0, windowTop - containerTop)
    }

    /// One reading, in the window's points: its top safe area, and where the container's top is in it.
    public struct Reading: Sendable, Equatable {
        public let windowTop: Double
        public let containerTop: Double

        public init(windowTop: Double, containerTop: Double) {
            self.windowTop = windowTop
            self.containerTop = containerTop
        }

        /// The row's padding for it.
        public var padding: Double {
            LibraryTopRoom.padding(windowTop: windowTop, containerTop: containerTop)
        }

        /// Settings > This phone > Debug > Library's **Row** line: the two numbers and the padding - "window 62 ·
        /// container 0 · down 62", "window 62 · container -15 · down 77".
        public var line: String {
            ["window \(Self.points(windowTop))", "container \(Self.points(containerTop))",
             "down \(Self.points(padding))"].joined(separator: " \u{00B7} ")
        }

        /// Points as Debug says them: whole when whole, else to a tenth ("62", "-117.3").
        static func points(_ value: Double) -> String {
            guard value.isFinite else { return "?" }
            let tenths = (value * 10).rounded() / 10
            if abs(tenths) < 1e9, tenths == tenths.rounded() { return String(Int(tenths)) }
            return String(format: "%.1f", tenths)
        }
    }

    /// What a reading does.
    public enum Taken: Sendable, Equatable {
        /// Something is presented over the window or the Library (a sheet, a cover, Now Playing, a popover): nothing is
        /// taken and the last value is kept - iOS scales and moves what is under a page sheet, so a reading then would be
        /// the card's, not the page's. The reader looks again until it has gone.
        case held
        /// The same as the last value: nothing is written.
        case same
        /// A new value: written, once.
        case new(Reading)
    }

    /// (1 Dec, after App Design's look) Where the row's window inset is kept between launches (the phone's own
    /// UserDefaults): the window's top inset of the last reading, so a cold open draws the row in place on its first
    /// frame instead of at the container's top under the island, dropping a turn later as the first reading lands.
    public static let keptKey = "deadwax.libraryRow.windowTop"

    /// (1 Dec) The row's first value before any reading this launch: the window inset this phone last gave, with the
    /// container taken as at the window's top (0) - nil when none was kept (the first open after an install), when the
    /// row comes down only once its first reading lands. A seed is the window's as last read, never the row's: the first
    /// reading of this launch replaces it, one way as every reading is.
    public static func seed(keptWindowTop: Double) -> Reading? {
        guard keptWindowTop.isFinite, keptWindowTop > 0 else { return nil }
        return Reading(windowTop: keptWindowTop, containerTop: 0)
    }

    /// A reading taken - `presented`: something is presented over the window or the Library; `last`: the value last
    /// written (nil before the first).
    public static func take(windowTop: Double, containerTop: Double, presented: Bool, last: Reading?) -> Taken {
        guard !presented else { return .held }
        let reading = Reading(windowTop: windowTop, containerTop: containerTop)
        return reading == last ? .same : .new(reading)
    }
}
