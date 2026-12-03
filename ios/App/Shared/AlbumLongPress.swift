import DeadwaxCore
import SwiftUI

/// The phone's long press on an album's tile or row (Play in one action, U3a - App Design's answer 7 of 3 Dec;
/// notes/ios.md "Play in one action (U3a)"): iOS's own context menu, through Platform's `albumLongPress` - on the
/// Library's tiles and rows (LibraryTile, LibraryRow), an artist's albums (ArtistAlbumRow) and Search's album rows, and
/// nowhere else. It takes back the earlier "the iPhone's tiles and rows have no long press" (the Mac app's slice 2): that
/// was a builder's decision beyond the plan's words, not James's; the audit he released asks for one, and the plan has
/// it.
///
/// - **Its items** are the album page's ••• items (QueueMenuItems, from the request its ••• is built by,
///   QueueMenuRequest.album), with Play and Shuffle first and a divider under them (AlbumPlayItems) - Add to a playlist…
///   opening the sheet, as the phone's ••• does. Play and Shuffle are dimmed until the songs are in hand, then played in
///   the tap.
/// - **The press starts the ask**: a finger held on the tile or row for the right-click's own rest (`menuRest`, a quarter
///   of a second - not every tile a scroll touches), then the album's songs asked for as the right-click asks them
///   (AlbumMenuAsk, MacRightClick.swift) - the answer kept with a download drawn meanwhile. Until they come the menu
///   reads Loading under the dimmed Play and Shuffle. Whether a menu already open redraws as the answer lands is the
///   phone's to show (a device check - not verified).
/// - **A tap still opens the album** (the tile's or row's own button, untouched), and the Library's pull is the
///   scroll view's, untouched.
///
/// The Mac's tiles and rows have their right-click instead (AlbumRightClick); on the Mac this is nothing.
struct AlbumLongPress: ViewModifier {
    let route: AlbumRoute

    @Environment(ServerModel.self) private var server
    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation

    /// The answer in hand, and what it was asked for.
    @State private var ask = AlbumMenuAsk()
    /// A finger on the tile or row: true from the touch until it lifts or moves away (LongPressGesture's own reading),
    /// or the gesture's time is up.
    @GestureState private var pressing = false
    /// Album info, from the menu: its sheet over the tile's page, as the album page's is over it.
    @State private var info: Album?

    /// How long the press is watched for: longer than the rest, so the rest is over while the finger is still down.
    private static let watched: Double = 1

    func body(content: Content) -> some View {
        let stamp = AlbumMenuAsk.stamp(route, server: server, navigation: navigation)
        let shown = ask.shown(stamp, downloads: downloads)
        content
            .contextMenu {
                if let album = shown.album, let request = request(album, gone: shown.gone) {
                    AlbumPlayItems(album: album, gone: shown.gone)
                    QueueMenuItems(request: request)
                } else if shown.album == nil, !shown.nothing, reachability.online, server.client != nil {
                    AlbumPlayItems(album: nil)
                    Text(AlbumPageLines.loading)
                }
            }
            // beside the tap and the scroll, never instead of them: the button still opens the album
            .simultaneousGesture(
                LongPressGesture(minimumDuration: Self.watched)
                    .updating($pressing) { (now: Bool, state: inout Bool, _: inout Transaction) -> Void in
                        state = now
                    }
            )
            .task(id: MenuAsking(over: pressing, stamp: stamp)) {
                guard pressing, !ask.asking else { return }
                try? await Task.sleep(for: menuRest)
                guard !Task.isCancelled else { return }
                ask.rested(route, server: server, reachability: reachability, downloads: downloads,
                           navigation: navigation)
            }
            .appSheet(item: $info) { (album: Album) in
                AlbumInfoSheet(album: album)
                    .macSheet()
            }
    }

    private func request(_ album: Album, gone: Bool) -> QueueMenuRequest? {
        QueueMenuRequest.album(album, gone: gone, permissions: server.access.permissions, navigation: navigation,
                               info: { info = album })
    }
}
