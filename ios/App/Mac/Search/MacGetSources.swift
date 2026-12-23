import DeadwaxCore
import SwiftUI

/// (Mac Sources on the page, slice A's S1 - notes/ios.md "Sources on the album's page (S1, S2)"; App Design's brief of
/// 15 Dec, MacSourcesPage.dc.html) The Get on the album you don't have's own page, where it was the side panel's Sources
/// tab: MacGetPage draws its tab row under the hero (`MacGetTabs`) and its
/// sources under that (`MacGetSources`) while the page's Get is open (AppNavigation.macSources) - with none, the page is
/// as it was, with no tab row. (S3 - MacSourcesRequests.dc.html) And your own search's on Requests, under its toolbar:
/// Downloads | Sources, the downloads kept under Sources as the tracklist is, what it is at the filters' right.
///
/// - Tracklist | Sources, the page's `.tabs.onbg` (MacFolderTabs over the page's ground, in 22 as the page's words are):
///   the tab shown is the Get's (MacSourcesGet's `tab`, AppNavigation.showGetTab) - it begins on Sources, and another
///   pressing chosen keeps it. Sources' number is the folders found, once Soulseek has answered (MacGet.found).
/// - Search Again at the row's right, while Sources shows and folders found are shown (MacGet.searchesAgain): lit while
///   its words are open above the filters (SourcesChoices' `againOpen`), the one Search Again on the page.
/// - Under Tracklist the sources stay installed, hidden as the side panel hid a tab (DockLayer - `dockTabShown` false:
///   nothing said to VoiceOver), so a search goes on and a pick still lands: a pressing chosen there begins its new
///   search at once, as its layer is installed hidden (onAppear fires for it - seen in a scratch build, 16 Dec).
/// - (S2) The sources a table, not cards: SourcesPage hands its parts to MacSourcesOnPage (its `list`) - see
///   MacSourcesTable.swift.
/// - Escape is no longer Sources': the panel's if one is open, the page's otherwise. Nothing done to the side panel
///   touches the Get; its page leaving the front, a download asked for, another Get or a sign-out ends it, and the tab
///   row goes with it.
struct MacGetTabs: View {
    let get: MacSourcesGet
    /// The tabs in from the row's edges: the page's own inset.
    let inset: CGFloat

    @Environment(AppNavigation.self) private var navigation
    @Environment(ServerModel.self) private var server
    @Environment(GetSettingsModel.self) private var settings

    var body: some View {
        let found = number
        let mine = get.from == .requests
        MacFolderTabs(tabs: MacGet.Tab.allCases, words: mine ? MacGet.Words.requestsTab : MacGet.Words.tab,
                      chosen: Binding(get: { get.tab }, set: { (tab: MacGet.Tab) -> Void in navigation.showGetTab(tab) }),
                      spoken: mine ? MacGet.Words.spokenRequests : MacGet.Words.spoken, ground: DWPalette.bg,
                      count: { (tab: MacGet.Tab) -> Int? in tab == .sources ? found : nil }, inset: inset,
                      trailing: get.tab == .sources && MacGet.searchesAgain(found) ? AnyView(searchAgain) : nil)
    }

    /// Sources' number.
    private var number: Int? {
        // `return`: `get` first in a computed property is read as its getter
        return get.foldersFound(floor: settings.floorNow, joins: server.access.can(.request))
    }

    private var searchAgain: some View { MacSearchAgain(get: get) }
}

extension MacSourcesGet {
    /// How many folders this Get found, once Soulseek has answered: read from the search alone (never its words being
    /// typed - Speed B), the store's box as SourcesPage draws it.
    func foldersFound(floor: QualityFloor, joins: Bool) -> Int? {
        guard let search = request.search.search else { return nil }
        let boxed = search.found.map { (found: SourcesFound) -> Bool in found.stands(floor: floor, joins: joins) } ?? false
        return MacGet.found(pending: search.pending, failed: search.error != nil,
                            folders: search.answer?.candidates.count, boxed: boxed)
    }
}

/// Search Again (MacSourcesPage's `.btn.sm`): its words to change opened above the filters, or closed.
struct MacSearchAgain: View {
    let get: MacSourcesGet

    var body: some View {
        let open = get.choices.againOpen
        return Button(SourcesWords.searchAgain.titled) { get.choices.againOpen.toggle() }
            .buttonStyle(DWButtonStyle(kind: open ? .on : .normal, size: .small))
            .fixedSize()
            .accessibilityValue(open ? SourcesWords.expanded : SourcesWords.collapsed)
    }
}

/// The page's Get's sources: SourcesPage on the page path (`onPage`), the Get's own chips and sort (`kept`), its search
/// begun once and let go only as the Get ends (AppNavigation.endSources). A new Get - another pressing's - is a page
/// afresh (`.id`). A download asked for ends the Get (AppNavigation.sourcesQueued) and - a Get or a pick, not a Join -
/// has the app's notice say it is on its way, as the dock's did (U8e's fix round). (F4c) A copy to replace one is asked for
/// by its question's sheet, whose slide deadwax's refusal can land in: its line is the one held since the press, as the
/// phone's is (RequestsModel.sheetGone) - "on its way", or that it didn't start, and never both.
struct MacGetSources: View {
    let get: MacSourcesGet

    @Environment(AppNavigation.self) private var navigation
    @Environment(PlayerModel.self) private var player
    @Environment(RequestsModel.self) private var requests

    var body: some View {
        let aside = get.from == .requests ? get.request.subtitle : nil
        SourcesPage(request: get.request, kept: get.choices, onPage: true,
                    onJoined: { navigation.sourcesQueued(get.request.id) },
                    list: { (parts: SourcesOnPage) -> AnyView in
                        AnyView(MacSourcesOnPage(parts: parts, aside: aside))
                    }) {
            if get.request.search.find.replaces {
                // said whatever became of its page meanwhile: the question's sheet has gone, and nothing else would say it
                navigation.sourcesQueued(get.request.id)
                if let line = requests.sheetGone() { player.say(line) }
                return
            }
            guard navigation.sourcesQueued(get.request.id) else { return }
            player.say(RequestWords.gotten(get.request.release.album))
        }
        .id(get.request.id)
    }
}
