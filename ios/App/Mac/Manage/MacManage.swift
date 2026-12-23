import DeadwaxCore
import SwiftUI

/// Manage's pages on the Mac (the Mac redesign - notes/ios.md "The Mac redesign, slice R1: the frame and the shared
/// pieces"): Needs a look (R12), Library care and In nobody's library, the event log (R13), People, a person, Server
/// settings and a group of them (R14). Until each slice redraws its page, each is the phone's, at the readable width
/// exactly as appRoutes draws it. (R13) Library care and the event log are the Mac's own pages; In nobody's library is
/// drawn in Library care's boxes, so its route opens Library care - (F3a) as Fake FLACs' does, a box there too. (R14)
/// People and a person are MacPeoplePage - the list and the person chosen side by side; Server settings and a group of
/// them MacServerSettingsPage, opened at the group's tab. (R12) Needs a look is MacNeedsALook - the queue and the
/// album's editor beside it. (F4c) Find Another Copy's sources, put over the one of them its button is on, are
/// MacAnotherCopyPage.
@MainActor
enum MacManage {
    enum Page: Hashable {
        case needsALook
        case libraryCare
        case heldByNobody
        case fakeFlacs
        case eventLog
        case people
        case person(String)
        case serverSettings
        case serverSettingsGroup(String)
        case anotherCopy(AnotherCopyRoute)
    }

    @ViewBuilder static func page(for page: Page) -> some View {
        switch page {
        case .needsALook: MacNeedsALook()
        case .libraryCare: MacLibraryCarePage()
        case .heldByNobody: MacLibraryCarePage()
        case .fakeFlacs: MacLibraryCarePage()
        case .eventLog: MacEventLogPage()
        case .people: MacPeoplePage()
        case .person(let id): MacPeoplePage(chosen: id)
        case .serverSettings: MacServerSettingsPage()
        case .serverSettingsGroup(let id): MacServerSettingsPage(tab: ServerSettings.tab(forGroup: id))
        case .anotherCopy(let another): MacAnotherCopyPage(route: another)
        }
    }
}
