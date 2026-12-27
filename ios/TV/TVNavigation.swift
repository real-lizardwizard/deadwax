import DeadwaxCore
import Observation
import SwiftUI

/// What App/Models asks of the app's navigation (Shared/Routes.swift's AppTab, AppRoute and AppNavigation), for the Apple
/// TV - so that folder is one folder for all three, whole. That file names the phone's four tabs and every page of its
/// four stacks; these are the TV's own (T1): a tab for each word on its bar, and one stack of pages over whichever is on.
enum AppTab: Hashable, CaseIterable {
    case home
    case albums
    case artists
    case playlists
    case search
    case settings

    var title: String {
        switch self {
        case .home: return TVWords.home
        case .albums: return LibraryPage.albums.title
        case .artists: return LibraryPage.artists.title
        case .playlists: return LibraryPage.playlists.title
        case .search: return SearchWords.title
        case .settings: return YouWords.title
        }
    }
}

enum AppRoute: Hashable {
    case album(AlbumRoute)
    case artist(ArtistRoute)
    case playlist(PlaylistRoute)
    /// Now Playing, from the bar's right end or a play begun by Select - the TV's own.
    case playing
    // the shared models' own ways to a page the TV hasn't: nothing here opens one
    case mbArtist(MBArtistRoute)
    case group(GroupRoute)
}

@MainActor
@Observable
final class AppNavigation {
    /// The tab on - the app opens on Home.
    var tab: AppTab = .home
    /// The pages over it. A page has no bar; the remote's Back takes one off.
    var pages: [AppRoute] = []
    /// Yours | All, with a library of your own (Core's LibrarySide): one choice for Albums and Artists, as the phone has it.
    var side: LibrarySide = .yours
    /// The order's choices are open, under their word on Albums. Here for the bar to close them (TVFrame).
    var ordering = false
    /// Sign Out's question is open, beside its row on Settings. Here for the same.
    var signingOut = false
    /// Playlists' list as it was drawn when the remote went in among its tiles, until it is on the bar (TVFrame) or the app is
    /// left; nil while it is out of them.
    var heldPlaylists: [Playlist]?
    var search: [AppRoute] { pages }
    var shownStack: [AppRoute] { pages }
    var nowPlayingShown = false
    /// What an album's kept answer is stamped with (KeptAlbumAnswers.stamp): one more for each person, each album written,
    /// each run of the managing pages. A TV writes none of them.
    private(set) var session = 0
    var albumWrites: [String: Int] = [:]
    var managingWrites = 0

    func open(_ route: AppRoute) { pages.append(route) }
    /// A play begun by Select opens the song playing over the page it was pressed on (App Design, 25 Dec) - once it has: an
    /// engine that couldn't be made keeps no queue, and the page itself says so. The remote's Play/Pause opens nothing.
    func played(_ player: PlayerModel) { if player.hasQueue { open(.playing) } }
    /// An album pressed on the Top Shelf (T8): its page is what is seen, over the tab that was on, whatever was over that. The music
    /// plays on. One already at the front stays as it is.
    func openFromShelf(_ album: AlbumRoute) {
        ordering = false
        signingOut = false
        if case .album(let front)? = pages.last, front.id == album.id { return }
        pages = [.album(album)]
    }
    /// Sources asked to start on the album you don't have's page: a TV gets no albums.
    func wantGet(_ page: GroupRoute) {}
    func wantGetAgain(_ page: GroupRoute) {}

    /// Someone else: the pages and the choice of side were the last person's.
    func reset() {
        pages = []
        tab = .home
        side = .yours
        ordering = false
        signingOut = false
        heldPlaylists = nil
        session += 1
    }
}
