import DeadwaxCore
import SwiftUI

/// The dock's Sources tab on the Mac (the redesign's slice R7 - notes/ios.md "The redesign, slice R7: Search, Get and
/// Sources (2026-11-25)"; Get.dc.html's panel): Choose a source for the Get the album you don't have asked for
/// (AppNavigation.macSources), beside its page rather than over it as the phone's sheet is. It is SourcesPage, the
/// sheet's very page, given the Get's own chips and sort (`kept`) so a tab switched away from and back finds it as it
/// was; a download asked for from it ends the Get as the sheet closes (AppNavigation.sourcesQueued) - (U8e) the album's
/// page staying in front, where until U8e Requests showed; (U8e's fix round) a card's Get or a pick said by the app's
/// notice once the Get has ended (RequestWords.gotten, PlayerModel.say), a Join saying nothing more than its box. Its page
/// leaving the front ends the Get, and the tab goes with it.
///
/// (The panel review's R19 - notes/ios.md "The panel review, R19: Get, and old type left in redrawn pages
/// (2026-11-27)"; James, 26 Nov: "The dock's system bar and Done go") No bar: the page starts under the folder tabs, its
/// Search again in the dock's header (SourcesPage's `dockHeader`). Its Close is the dock's own - Escape (MacPanel's key
/// through MacFrame.escape, which a field with the cursor answers first) or a click on its open folder tab
/// (MacDock.clicked) - and the panel put away is the Get over, as Close was: its search let go and Sources gone
/// (`endSources`), so nothing is picked for a page no longer looked at. A tab switched to keeps the Get, as before.
/// While its words to search with are edited, the tab holds Escape (`dockHoldsEscape`) and neither does anything, as
/// Close's Escape did: putting the panel away would throw the edited words away unasked.
///
/// (Speed B, fix 8 - notes/ios.md "Speed B: what's redrawn (4 Dec)") Kept, hidden, under another tab while its search
/// stands as it was (MacDock.Kept): it holds Escape only while it shows (`dockHoldsEscape`), and the panel put away from
/// another tab keeps the Get, as it did when this tab wasn't drawn at all - only the panel put away with Sources
/// showing ends it.
///
/// (Mac Sources on the page, S1 - notes/ios.md "Sources on the album's page (S1, S2)") A manual search's alone, from
/// Requests' Search: Get the Album's is drawn on its own page (MacGetSources) and never here.
struct MacSourcesTab: View {
    @Environment(AppNavigation.self) private var navigation
    /// (U8e's fix round) The app's notice (`say`), for a card's Get or a pick.
    @Environment(PlayerModel.self) private var player
    /// (Speed B) Its tab is the one showing - false while the panel keeps it hidden under another.
    @Environment(\.dockTabShown) private var shown

    var body: some View {
        if let get = navigation.macSources, get.from == .requests {
            NavigationStack {
                SourcesPage(request: get.request, pushed: false, kept: get.choices, onJoined: {
                    // (U8e's fix round) a Join: the Get over, nothing said after its box's own words
                    navigation.sourcesQueued(get.request.id)
                }) {
                    // a card's Get or a pick: the Get over, and the notice says so - only while the dock still showed it
                    guard navigation.sourcesQueued(get.request.id) else { return }
                    player.say(RequestWords.gotten(get.request.release.album))
                }
            }
            // one Get's page at a time: another Get is a page afresh
            .id(get.request.id)
            // edited words: Escape is no Close
            .dockHoldsEscape(get.request.search.edited)
            // the panel put away with Sources showing - Escape, however it closed: the Get over (another tab chosen
            // keeps it; a Get already over is nothing to end) - (Speed B) never from a tab kept hidden under another
            .onDisappear {
                if shown && navigation.macPanel == nil { navigation.endSources() }
            }
        }
    }
}
