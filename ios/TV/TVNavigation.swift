import DeadwaxCore
import Observation
import SwiftUI

/// What App/Models asks of the app's navigation (Shared/Routes.swift's AppTab, AppRoute and AppNavigation), for the Apple
/// TV - so that folder is one folder for all three, whole. That file names the phone's four tabs and every page of its
/// four stacks, and none of them is the TV's.
///
/// T0 has one screen and makes no AppNavigation: nothing it does opens a page. The TV's own pages (T1) are decided here.
enum AppTab: Hashable {
    case library
}

enum AppRoute: Hashable {
    case album(AlbumRoute)
    case artist(ArtistRoute)
    case mbArtist(MBArtistRoute)
    case group(GroupRoute)
}

@MainActor
@Observable
final class AppNavigation {
    var tab: AppTab = .library
    var library: [AppRoute] = []
    var search: [AppRoute] { library }
    var shownStack: [AppRoute] { library }
    var nowPlayingShown = false
    /// What an album's kept answer is stamped with (AlbumModel.stamp): one more for each person, each album written, each
    /// run of the managing pages. A TV writes none of them.
    var session = 0
    var albumWrites: [String: Int] = [:]
    var managingWrites = 0

    func open(_ route: AppRoute) { library.append(route) }
    /// Sources asked to start on the album you don't have's page: a TV gets no albums.
    func wantGet(_ page: GroupRoute) {}
    func wantGetAgain(_ page: GroupRoute) {}
}
