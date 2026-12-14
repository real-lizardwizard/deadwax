import DeadwaxCore
import SwiftUI

/// Search on the Mac (the Mac redesign - notes/ios.md "The Mac redesign, slice R1: the frame and the shared pieces"):
/// the Search tab's root and the album you don't have (Get). (R7 - notes/ios.md "The redesign, slice R7: Search, Get and
/// Sources (2026-11-25)") The root is MacSearchPage (Search.dc.html's one grouped table) and Get is MacGetPage
/// (Get.dc.html), each SearchScreen's or GroupView's own model and actions drawn as the Mac's (their `desk`). (14 Dec) A
/// MusicBrainz artist's page is MacArtist's (MacArtistOpen).
@MainActor
enum MacSearch {
    enum Page: Hashable {
        case group(GroupRoute)
    }

    /// The Search tab's root: its field is the sidebar's on the Mac (Platform's searchField), its page the table.
    static func root() -> some View {
        SearchScreen { MacSearchPage() }
    }

    @ViewBuilder static func page(for page: Page) -> some View {
        switch page {
        case .group(let group): GroupView(route: group) { (desk: GroupDesk) in MacGetPage(desk: desk) }
        }
    }
}
