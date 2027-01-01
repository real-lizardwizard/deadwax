import Foundation

/// (1 Jan - notes/ios.md "The artist page's four (1 Jan)") When an artist page showing with no word of the library's folders
/// (`/library/owned`) asks for it again by itself: an ask of its own dropped because one was out already is made as that
/// one ends; one that failed `waitsMs` after it ended, each wait once. Then nothing, until the page asks afresh - shown,
/// deadwax back, Try Again, a pull - each of which begins one of these. The page's task drives it, and goes with the page.
public struct OwnedAgain: Equatable, Sendable {
    public static let waitsMs = [2_000, 5_000, 15_000]

    private var made = 0
    private var dropped: Bool

    /// The page asking afresh - `dropped`: one from before was still out, so nothing was asked for it.
    public init(dropped: Bool = false) {
        self.dropped = dropped
    }

    /// How long until it is asked again, in ms - nil for not at all: out of reach, the folders known, one out (its end
    /// is looked at then), or every wait spent.
    public func wait(online: Bool, known: Bool, out: Bool) -> Int? {
        guard online, !known, !out else { return nil }
        if dropped { return 0 }
        return made < Self.waitsMs.count ? Self.waitsMs[made] : nil
    }

    /// Asked again: the dropped ask made at last, or one wait more spent.
    public mutating func asked() {
        if dropped { dropped = false } else { made += 1 }
    }
}
