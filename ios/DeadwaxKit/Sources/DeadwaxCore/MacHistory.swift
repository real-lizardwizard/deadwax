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

public struct MacHistory<Page: Equatable>: Equatable {
    /// The pages Forward pushes back, the next one last.
    public private(set) var forward: [Page] = []

    public init() {}

    /// The page Forward pushes now - nil: Forward dimmed.
    public var next: Page? { forward.last }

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

    /// Signed out: nothing kept for the next person.
    public mutating func clear() {
        forward = []
    }
}

extension MacHistory: Sendable where Page: Sendable {}
