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
/// MusicBrainz, looked for in the library first (ArtistOpener, the phone's too): their own page when it has them, else the
/// page for an artist you don't have - the same ArtistView and MacArtistPage, by their MusicBrainz id alone (ArtistRoute's
/// `musicBrainz`). Nothing under the toolbar while it waits.
struct MacArtistOpen: View {
    let route: MBArtistRoute

    var body: some View {
        ArtistOpener(route: route) { shown, waited in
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
    }
}
