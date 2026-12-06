import Foundation

// (U8a - notes/ios.md "A row's Get starts Sources (U8a) (5 Dec)"; deadwax-plans/u8-build.md, App Design's answers Q1-Q6)
// A Search row's Get - the word at the end of a MusicBrainz album's row on the phone, the row's Get button on the Mac -
// opens the album you don't have's page and starts Sources on it, as Get the Album would. The rest of the row opens the
// page alone (Q2: looking at an album must never start a Soulseek search). The page is told by a one-shot wish
// (AppNavigation.getWanted, never a field of the page's route, which is the page's identity): the page spends it the
// first moment it could Get by hand, and it lapses as the page leaves the front - so coming back never starts it, and no
// timer ever does (Q3). The page's route is generic here (`Page`), as MacDock.getLasts takes it.

public enum GetWish {
    /// Whether the wish lasts as the front moves: only while the page it was made for (`wanted`) is the one in front of
    /// the tab shown (`front`) with Now Playing not over it (`covered`). Anything else - another tab, a page pushed over
    /// it, its page popped, Now Playing opened - lapses it, so the page come back to never starts Sources by itself.
    public static func lasts<Page: Equatable>(_ wanted: Page, front: Page?, covered: Bool) -> Bool {
        !covered && front == wanted
    }

    /// Whether `page` starts Sources for the wish now: the wish is its own, and it is the first moment the page could Get
    /// by hand - a pressing chosen (`chosen`), Get albums (`allowed`), deadwax in reach (`online`) - the page the one
    /// shown (`shown`) and the app in front (`active`). Pressings that come later - loaded, or failed and asked again with
    /// Try Again - start it as they land, while the wish lasts. The store's line is never waited for (Q6): Sources' own
    /// box says Join or Add.
    public static func starts<Page: Equatable>(_ wanted: Page?, page: Page, chosen: Bool, allowed: Bool, online: Bool,
                                               shown: Bool, active: Bool) -> Bool {
        wanted == page && chosen && allowed && online && shown && active
    }

    /// The wish once Sources has started on `page` - by the wish, or by Get the Album by hand: spent, when it was that
    /// page's; another page's is left as it is.
    public static func spent<Page: Equatable>(_ wanted: Page?, startedOn page: Page) -> Page? {
        wanted == page ? nil : wanted
    }

    /// (U8a's fix round) Whether a Get on the page already in front - a quick second tap, its push declined
    /// (SearchModel's `openGroup`) - wishes for it: only while no Sources has started on it since it came to the front
    /// (`started`, which lapses as a wish does - `lasts`). So a double tap on Get starts Sources once, and a tap on the
    /// row then on its Get starts it.
    public static func again<Page: Equatable>(_ page: Page, startedOn started: Page?) -> Bool {
        started != page
    }
}
