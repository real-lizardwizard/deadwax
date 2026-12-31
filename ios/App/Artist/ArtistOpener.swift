import DeadwaxCore
import SwiftUI

/// An artist known by MusicBrainz - Search's rows, a credit, a Similar Artists tile, Info's Credits, a pin with no
/// Navidrome id - looked for in the library first, by the web's rule (Core's ArtistOpen), on both devices: their own page
/// when it has them, else the page for an artist you don't have. Decided at once with the library's artists and
/// `/library/owned` in hand, or out of reach, else once they come or `SearchPacing.ownedWaitMs` has passed; kept for the
/// visit - never swapped under a finger or the pointer - and decided again each time the page is shown.
///
/// (The Mac's MacArtistOpen until 27 Dec - notes/ios.md "The phone's page for an artist you have (27 Dec)") `page` draws
/// what was decided - nil while it waits - and is told whether the wait was spent, so the page it draws doesn't wait for
/// `/library/owned` a second time.
struct ArtistOpener<Page: View>: View {
    let route: MBArtistRoute
    @ViewBuilder let page: (_ shown: ArtistOpen.Page?, _ waited: Bool) -> Page

    @Environment(ServerModel.self) private var server
    @Environment(ArtistsModel.self) private var artists
    @Environment(SearchModel.self) private var search
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(LibraryModel.self) private var library
    @State private var waited = false
    /// The page as decided for this showing - nil while waiting.
    @State private var shown: ArtistOpen.Page?

    private var now: ArtistOpen.Page? {
        ArtistOpen.page(artists.list, index: search.ownedIndex, mbid: route.mbid, name: route.name,
                        online: reachability.online, waited: waited)
    }

    var body: some View {
        ZStack { page(shown, waited) }
        // decided once; read only until it is, so nothing redraws it mid-visit
        .onChange(of: shown == nil ? now : nil, initial: true) { (_: ArtistOpen.Page?, now: ArtistOpen.Page?) -> Void in
            if shown == nil, let now {
                shown = now
                navigation.artistDrawn(now, for: route.mbid)
            }
        }
        // shown again (back from a page over it, another tab and back): decided again
        .onAppear {
            if let now {
                shown = now
                navigation.artistDrawn(now, for: route.mbid)
            }
        }
        .task {
            // the library's artists as the Artists page asks them (in hand under a minute old: none), and which albums
            // are yours - then the wait
            let writes = KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library).writes
            let artists = self.artists
            if reachability.online { Task { await artists.askIfOld(writes: writes) } }
            search.refreshOwned()
            try? await Task.sleep(nanoseconds: UInt64(SearchPacing.ownedWaitMs) * 1_000_000)
            if !Task.isCancelled { waited = true }
        }
    }
}

/// The phone's: your artist's own page - or, (one artist page on the phone, 31 Dec - notes/ios.md "The phone's one artist
/// page (31 Dec)") for one you don't have, the same page by their MusicBrainz id alone, as the Mac's. While it waits, the
/// page's own ground under the bar and Back.
struct PhoneArtistOpen: View {
    let route: MBArtistRoute

    var body: some View {
        ArtistOpener(route: route) { shown, waited in
            switch shown {
            case .library(let artist)?:
                ArtistView(route: ArtistRoute(artist), ownedWaited: waited)
                    .id(artist.id)
            case .theirs?:
                ArtistView(route: ArtistRoute(musicBrainz: route), ownedWaited: waited)
                    .id(route.mbid)
            case nil:
                Color.clear
                    .navigationTitle("")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}
