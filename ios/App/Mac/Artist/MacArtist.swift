import DeadwaxCore
import SwiftUI

/// An artist's page and their Top Songs on the Mac (the Mac redesign - notes/ios.md "The Mac redesign, slice R1: the
/// frame and the shared pieces"). Since R6 (notes/ios.md "The redesign, slice R6: an artist") the artist's is the
/// phone's page - its model, its asks and its leaving - drawing the Mac's own (MacArtistPage) in its ScrollView's place;
/// Top Songs is still the phone's page, exactly as appRoutes draws it (the Mac's artist page shows all ten itself) - and
/// (Last.fm, slice A2) Similar Artists' See All, the phone's grid, so a mouse reaches every tile. (14 Dec) And an artist
/// known by MusicBrainz, looked for in the library first (MacArtistOpen).
@MainActor
enum MacArtist {
    enum Page: Hashable {
        case artist(ArtistRoute)
        case topSongs(ArtistRoute)
        case similarArtists(ArtistRoute)
        case mbArtist(MBArtistRoute)
    }

    @ViewBuilder static func page(for page: Page) -> some View {
        switch page {
        case .artist(let artist): ArtistView(route: artist, desk: MacArtistPage.init(desk:))
        case .topSongs(let artist): TopSongsScreen(route: artist).readableOnMac()
        case .similarArtists(let artist): SimilarArtistsScreen(route: artist).readableOnMac()
        case .mbArtist(let artist): MacArtistOpen(route: artist)
        }
    }
}

/// (One artist page on the Mac, 14 Dec - notes/ios.md "One artist page on the Mac (14 Dec)") An artist known by
/// MusicBrainz - Search's rows, a credit, a Similar Artists tile, Info's Credits, a pin with no Navidrome id - looked
/// for in the library first, by the web's rule (Core's ArtistOpen): their own page when it has them, else the page for
/// an artist you don't have - the same ArtistView and MacArtistPage, by their MusicBrainz id alone (ArtistRoute's
/// `musicBrainz`). Decided at once with the library's artists and `/library/owned` in hand, else once they come or
/// `SearchPacing.ownedWaitMs` has passed, nothing under the toolbar meanwhile; kept for the visit - never swapped under
/// the pointer - and decided again each time the page is shown.
struct MacArtistOpen: View {
    let route: MBArtistRoute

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
        ZStack {
            switch shown {
            case .library(let artist)?:
                ArtistView(route: ArtistRoute(artist), desk: MacArtistPage.init(desk:), ownedWaited: waited)
                    .id(artist.id)
            case .theirs?:
                ArtistView(route: ArtistRoute(musicBrainz: route), desk: MacArtistPage.init(desk:), ownedWaited: waited)
            case nil:
                MacPage { EmptyView() } content: { Color.clear }
            }
        }
        // decided once; read only until it is, so nothing redraws it mid-visit
        .onChange(of: shown == nil ? now : nil, initial: true) { (_: ArtistOpen.Page?, now: ArtistOpen.Page?) -> Void in
            if shown == nil, let now { shown = now }
        }
        // shown again (back from a page over it, another tab and back): decided again
        .onAppear { if let now { shown = now } }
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
