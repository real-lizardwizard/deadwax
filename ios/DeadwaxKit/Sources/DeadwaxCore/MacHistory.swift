import Foundation

// (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answer 7 of 4 Dec) Forward's pages for one of
// the app's sections - a tab's stack (AppNavigation's library, search, requests and you, root first left out), the Mac's
// View > Back (⌘[) and Forward (⌘]). Generic over the page, so it is tested here on its own: the App keeps one per section
// in memory (MacHistoryStore), watching the four stacks, and clears them all as the person changes.
//
// - A pop - Back, the bar's back, or several pages at once - leaves the pages it took as Forward's: the one just above
//   the page now on top is pushed first, as a browser's Forward does.
// - A push of the page Forward would push next takes it: Forward's own push, or that very page opened again.
// - Anything else - another page pushed, a page replaced, the stack rebuilt - clears them.
//
// (U6a's review, H2 and App Design's ruling of 4 Dec) The App moves it under a stamp (`moved(from:to:under:)`): the
// person's session and, for the Library, its root page (MacHistoryStamp). A move under another stamp than the last
// clears the pages and records nothing, then takes the new stamp; `next(under:)` is nil under any other stamp. So a
// sign-in over the app - every stack emptied and the session moved in one change - never leaves the last person's pages
// as Forward's, whichever of the App's handlers (the session's, each stack's) runs first; and a new Library page (a
// sidebar row) clears the Library's, even when its stack's pop is seen after it. Forward is only ever lit by going back.

public struct MacHistory<Page: Equatable>: Equatable {
    /// The pages Forward pushes back, the next one last.
    public private(set) var forward: [Page] = []
    /// (U6a's review) What the pages were kept under - nil before the first stamped move.
    public private(set) var stamp: MacHistoryStamp?

    public init() {}

    /// The page Forward pushes now - nil: Forward dimmed.
    public var next: Page? { forward.last }

    /// (U6a's review) The page Forward pushes now under `stamp`: nil under any other than the pages were kept under.
    public func next(under stamp: MacHistoryStamp) -> Page? {
        self.stamp == stamp ? next : nil
    }

    /// (U6a's review) The section's stack moved under `stamp`: as `moved(from:to:)` while the stamp is the one the
    /// pages were kept under; else the pages cleared, nothing recorded - the move is the person's or the root's
    /// changing, never a step back - and the stamp taken.
    public mutating func moved(from old: [Page], to now: [Page], under stamp: MacHistoryStamp) {
        guard self.stamp == stamp else {
            forward = []
            self.stamp = stamp
            return
        }
        moved(from: old, to: now)
    }

    /// The section's stack moved from `old` to `now`.
    public mutating func moved(from old: [Page], to now: [Page]) {
        guard now != old else { return }
        if now.count < old.count, Array(old.prefix(now.count)) == now {
            forward += old[now.count...].reversed()
        } else if now.count == old.count + 1, Array(now.prefix(old.count)) == old, let next, now.last == next {
            forward.removeLast()
        } else {
            forward = []
        }
    }

    /// Signed out, or (U6a's review) the Library's root page changed: nothing kept. The stamp stays, so a move seen
    /// after it under a new one still records nothing.
    public mutating func clear() {
        forward = []
    }

    /// (U6a's review, H2) The person changed to `session`: the pages dropped unless they were kept under it already
    /// (the section's own stack seen to empty first, its stamp taken) - the stamp left either way.
    public mutating func personChanged(to session: Int) {
        if stamp?.session != session { clear() }
    }
}

/// (U6a's review, H2) What a section's Forward pages are kept under: the person's session (AppNavigation's, one more at
/// each change of person) and - the Library's alone - its root page (the sidebar's row, the Library switch's); nil
/// for the other sections.
public struct MacHistoryStamp: Sendable, Equatable {
    public let session: Int
    public let root: LibraryPage?

    public init(session: Int, root: LibraryPage? = nil) {
        self.session = session
        self.root = root
    }
}

extension MacHistory: Sendable where Page: Sendable {}
