import DeadwaxCore
import SwiftUI

// A right-click on an album's tile or row, or a playlist's row (the Mac app, slice 2 - notes/ios.md "The Mac app, slice
// 2: menus, keys, right-click and the window"): the ••• of the page it opens, drawn from the same items
// (QueueMenuItems) and the same request (QueueMenuRequest.album, .playlist) - less the page's Refresh, which is the page's
// own (⌘R there). A song's row needs none of this: its own •••'s request is in hand (Platform's `macContextMenu`).
//
// The album's songs, or the playlist's, are what the menu queues, and a tile hasn't got them: they are asked for each
// time the pointer rests on it (a quarter of a second - not for every tile the pointer crosses), as the page asks them -
// the answer kept with a download drawn meanwhile, then deadwax's. An album deadwax says is gone while songs of it are
// on this Mac is the page's "gone but here" one, its menu the page's then (`gone`: Add to Queue and Album info, no Add
// to a playlist…, Edit album or Download). Whatever was answered is let go the moment it may be out of date - Edit album
// wrote to the album (AppNavigation's albumWrites), or an apply gave it a new id, which is asked for from then on
// (AppNavigation.albumId); a write here changed the playlist (PlaylistsModel.lastChange) - so the menu never queues songs
// that are no longer there. With no answer yet the menu says Loading - a right-click before the rest is over, or
// while the ask is out - whenever one can come; with deadwax out of reach and none kept, and once deadwax has said
// there is nothing, there is no menu. Only on the Mac (Platform's `albumRightClick`, `playlistRightClick`).
//
// Play in one action (U3a, 3 Dec - notes/ios.md "Play in one action (U3a)"; App Design's answers 2, 3, 5 and 6):
// - an album's menu opens with Play and Shuffle, then a divider, then the ••• items in their order (AlbumPlayItems) -
//   dimmed until the songs are in hand, played in the click. Never on the album page's own ••• or its hero.
// - a Grid tile's (Platform's `albumRightClick(_:tile:)`): the play button on its cover while the pointer is over it,
//   on this rest and this ask (`cover`, drawn by the Mac's MacCoverPlay), and the tile's VoiceOver actions Play and
//   Shuffle - (the review, App Design's ruling of 3 Dec) always offered, VoiceOver's focus on the tile starting the
//   same ask on the same rest, an action before the songs are in hand saying Loading and playing nothing.
// - Add to a Playlist is a submenu in every right-click (QueueMenuItems' `rightClick`, PlaylistSubmenu) - its list asked
//   for at the rest while none is in hand.
// - The earlier "the iPhone's tiles and rows have no long press" is taken back (answer 7): the phone's long press on its
//   album tiles and rows is AlbumLongPress.swift's, on this same ask (AlbumMenuAsk).

/// How long the pointer rests on a tile or row - (U3a) or a finger presses an album's tile or row on the phone - before
/// its songs are asked for.
let menuRest: Duration = .milliseconds(250)

/// What a tile or row's ask is keyed on: the pointer over it (or the phone's finger on it), and what it asks for - an
/// answer for one of these is never drawn for another.
struct MenuAsking: Hashable {
    let over: Bool
    let stamp: MenuStamp
}

/// What the answer in hand was asked for: who asked, the album's id now and how many writes it had had - or the
/// playlist's, and how many changes here it had had.
struct MenuStamp: Hashable {
    let person: Int
    let id: String
    let writes: Int
}

/// An album's menu away from its page - the Mac's right-click (AlbumRightClick, below) and (U3a) the phone's long press
/// (AlbumLongPress): its songs asked for as its page asks them (AlbumModel.askAlbum), and the answer kept for what it was
/// asked for alone.
@MainActor @Observable
final class AlbumMenuAsk {
    /// What a menu draws for one stamp: the album (its songs with it, nil while none is in hand), whether deadwax said
    /// it is gone with songs of it here (the page's goneButHere), and whether deadwax said there is no such album and
    /// none of it is here (no menu).
    struct Shown {
        let album: Album?
        let gone: Bool
        let nothing: Bool
    }

    private var album: Album?
    private var gone = false
    private var nothing = false
    /// What `album` was asked for: an answer for anything else is let go.
    private(set) var answered: MenuStamp?
    /// (11 Dec) The ask out, if any, answering its failure (`ask`) - which a cover's click awaits (AlbumRightClick).
    @ObservationIgnored private(set) var out: Task<(any Error)?, Never>?
    /// An ask is out: a rest meanwhile asks nothing more.
    var asking: Bool { out != nil }

    /// The album's id now - an apply may have given it a new one - and its writes, for whoever is signed in.
    static func stamp(_ route: AlbumRoute, server: ServerModel, navigation: AppNavigation) -> MenuStamp {
        let id = navigation.albumId(route.id)
        return MenuStamp(person: server.person, id: id, writes: navigation.albumWrites[id] ?? 0)
    }

    /// The answer for what is asked for now; else the one kept with a download, as the page draws it meanwhile.
    func shown(_ stamp: MenuStamp, downloads: DownloadModel) -> Shown {
        let shown = answered == stamp ? album : downloads.keptAlbum(stamp.id)
        return Shown(album: shown, gone: answered == stamp && gone, nothing: answered == stamp && nothing)
    }

    /// The rest is over: asked, unless an ask is out - and not called off when the pointer leaves or the finger lifts (a
    /// menu opening over the tile takes either away).
    func rested(_ route: AlbumRoute, server: ServerModel, reachability: Reachability, downloads: DownloadModel,
                navigation: AppNavigation) {
        guard !asking else { return }
        let asked = Self.stamp(route, server: server, navigation: navigation)
        out = Task { @MainActor in
            let failure = await ask(asked, route: route, server: server, reachability: reachability, downloads: downloads,
                                    navigation: navigation)
            out = nil
            return failure
        }
    }

    /// The album as its page asks it (AlbumModel.askAlbum): deadwax's answer; gone, the kept answer stays with songs of
    /// it here; any other failure keeps what is in hand - and (11 Dec) is answered, for a cover's click to say. Let go
    /// should someone else have signed in meanwhile, or the album have been written to or moved.
    private func ask(_ asked: MenuStamp, route: AlbumRoute, server: ServerModel, reachability: Reachability,
                     downloads: DownloadModel, navigation: AppNavigation) async -> (any Error)? {
        guard reachability.online, let client = server.client else { return nil }
        let person = server.person
        let had = answered == asked ? album : downloads.keptAlbum(asked.id)
        do {
            let (found, _) = try await client.albumAnswered(id: asked.id)
            guard person == server.person, Self.stamp(route, server: server, navigation: navigation) == asked else {
                return nil
            }
            if let found {
                settle(asked, album: found, gone: false)
            } else {
                answeredGone(asked, had: had, downloads: downloads)
            }
        } catch {
            guard person == server.person, Self.stamp(route, server: server, navigation: navigation) == asked,
                  !APIFailure.isCancellation(error) else { return nil }
            guard AlbumGone.isGone(empty: false, failure: error) else { return error }
            answeredGone(asked, had: had, downloads: downloads)
        }
        return nil
    }

    /// deadwax says the album is gone: the answer in hand stays, as gone, while it is kept with a download and songs of
    /// it are here (AlbumModel.keepsKept); otherwise nothing.
    private func answeredGone(_ asked: MenuStamp, had: Album?, downloads: DownloadModel) {
        if let had, downloads.keptAlbum(had.id) != nil, downloads.here(had.song ?? []).count > 0 {
            settle(asked, album: had, gone: true)
        } else {
            settle(asked, album: nil, gone: false)
        }
    }

    private func settle(_ asked: MenuStamp, album: Album?, gone: Bool) {
        self.album = album
        self.gone = gone
        nothing = album == nil
        answered = asked
    }
}

/// (U3a) What the Mac's play button on a Grid tile's cover is given (MacCoverPlay draws it): the play - the album from its
/// first song, in the click, or (11 Dec) once its songs come (AlbumRightClick's `clicked`) - and whether this tile's
/// click is the one waiting for them (drawn dimmed meanwhile, as taken).
struct CoverPlay {
    let waiting: Bool
    let play: @MainActor () -> Void
}

/// (11 Dec) The one cover click waiting for its album's songs, across the app: each click a new number, the last one
/// winning; a click on the album already waiting takes none. `waiting` observed by the tile under the pointer alone.
@MainActor @Observable
final class CoverClick {
    static let shared = CoverClick()
    @ObservationIgnored private var number = 0
    private(set) var waiting: MenuStamp?

    func take(_ stamp: MenuStamp) -> Int? {
        guard waiting != stamp else { return nil }
        waiting = stamp
        number += 1
        return number
    }

    /// Whether click `taken` is still the last - waiting no more, either way.
    func done(_ taken: Int) -> Bool {
        guard taken == number else { return false }
        waiting = nil
        return true
    }
}

extension EnvironmentValues {
    /// (U3a) The play button a Grid tile's right-click gives its cover while the pointer is over the tile
    /// (AlbumRightClick, on the Mac) - nil everywhere else, the phone always.
    @Entry var coverPlay: AnyView? = nil
}

/// (U3a) Where a tile's cover draws the play button its right-click gives it (LibraryTile, the cover's bottom-left) - an
/// overlay in the cover's own place, so nothing is measured: nothing at all on the phone, nor on the Mac while the
/// pointer is elsewhere.
struct TileCoverPlay: View {
    @Environment(\.coverPlay) private var coverPlay

    var body: some View {
        coverPlay
    }
}

/// An album's tile or row: the album page's •••, on a right-click - (U3a) with Play and Shuffle first.
struct AlbumRightClick: ViewModifier {
    let route: AlbumRoute
    /// (U3a) A Grid tile's: its play button, drawn while the pointer is over the tile (Platform's Mac half gives the
    /// Mac's MacCoverPlay) - nil for a list's row.
    var cover: (@MainActor (CoverPlay) -> AnyView)? = nil

    @Environment(ServerModel.self) private var server
    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(PlayerModel.self) private var player

    /// The answer in hand, and what it was asked for.
    @State private var ask = AlbumMenuAsk()
    @State private var over = false
    /// (U3a's review - App Design's ruling, 3 Dec) VoiceOver's focus on the tile: a Grid tile's songs are asked for as it
    /// lands there, on the pointer's rest - VoiceOver never hovers.
    @AccessibilityFocusState private var focused: Bool
    /// Album info, from the menu: its sheet over the tile's page, as the album page's is over it.
    @State private var info: Album?

    func body(content: Content) -> some View {
        let stamp = AlbumMenuAsk.stamp(route, server: server, navigation: navigation)
        let shown = ask.shown(stamp, downloads: downloads)
        // the pointer over the tile or row - or (a Grid tile's) VoiceOver's focus on it: either starts the one ask
        let resting = over || (cover != nil && focused)
        content
            // (U3a) the tile's play button on its cover (TileCoverPlay), while the pointer is over the tile - (11 Dec) at
            // full strength from the first
            .environment(\.coverPlay, over ? cover?(CoverPlay(waiting: CoverClick.shared.waiting == stamp,
                                                                   play: { clicked(stamp) })) : nil)
            .contextMenu {
                if let album = shown.album, let request = request(album, gone: shown.gone) {
                    AlbumPlayItems(album: album, gone: shown.gone)
                    QueueMenuItems(request: request, rightClick: true)
                } else if shown.album == nil, !shown.nothing, reachability.online, server.client != nil {
                    AlbumPlayItems(album: nil)
                    Text(AlbumPageLines.loading)
                }
            }
            // (U3a) the tile's VoiceOver actions: Play and Shuffle, as its right-click has them - (the review, App
            // Design's ruling) always offered, played once the songs are in hand, Loading said until then
            .accessibilityActions {
                if cover != nil {
                    Button(PlaylistWords.play.titled) { spoken(shown, shuffle: false) }
                    Button(ShuffleWords.shuffle.titled) { spoken(shown, shuffle: true) }
                }
            }
            .accessibilityFocused($focused)
            .onHover { (inside: Bool) -> Void in over = inside }
            .task(id: MenuAsking(over: resting, stamp: stamp)) {
                guard resting, !ask.asking else { return }
                try? await Task.sleep(for: menuRest)
                guard !Task.isCancelled else { return }
                ask.rested(route, server: server, reachability: reachability, downloads: downloads,
                           navigation: navigation)
                // (U3a) the submenu's playlists, while none are in hand
                if reachability.online, playlists.list == nil { Task { await playlists.ask(fresh: false) } }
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

    /// (U3a) What the button and the actions play: the album page's rule (PlayInOneAction.songs), as the menu's items.
    private func playable(_ shown: AlbumMenuAsk.Shown) -> [Song] {
        PlayInOneAction.songs(shown.album?.song ?? [], online: reachability.online, gone: shown.gone,
                              here: downloads.isHere)
    }

    /// (U3a) The button's click and the actions: the menu's own play (AlbumPlayItems.play), the songs in hand.
    private func play(_ shown: AlbumMenuAsk.Shown, shuffle: Bool) {
        AlbumPlayItems.play(shown.album, songs: playable(shown), shuffle: shuffle, player: player)
    }

    /// (11 Dec) The cover's button: with the songs in hand, played in the click; else the click kept (CoverClick), the
    /// ask out awaited or made at once, and the album played from its first song when it answers - in this Task, so
    /// the pointer leaving or the tile going calls nothing off. Dropped without a word should the stamp (whoever is
    /// signed in, the album) have changed meanwhile, or another play have begun (PlayerModel's `playsBegun`) - the
    /// newer act wins; else nothing playable, or a failed ask, said.
    private func clicked(_ stamp: MenuStamp) {
        let shown = ask.shown(stamp, downloads: downloads)
        guard playable(shown).isEmpty else { return play(shown, shuffle: false) }
        guard let number = CoverClick.shared.take(stamp) else { return }
        let (ask, begun) = (ask, player.playsBegun)
        Task { @MainActor in
            ask.rested(route, server: server, reachability: reachability, downloads: downloads, navigation: navigation)
            var failure = await ask.out?.value ?? nil
            // the ask awaited was for an older stamp (the album written to meanwhile): once more, for this one
            if failure == nil, ask.answered != stamp {
                ask.rested(route, server: server, reachability: reachability, downloads: downloads, navigation: navigation)
                failure = await ask.out?.value ?? nil
            }
            guard CoverClick.shared.done(number), player.playsBegun == begun,
                  AlbumMenuAsk.stamp(route, server: server, navigation: navigation) == stamp else { return }
            let now = ask.shown(stamp, downloads: downloads)
            if !playable(now).isEmpty {
                play(now, shuffle: false)
            } else {
                player.say(failure.map { ErrorWords.of($0, admin: server.access.seesDetail).said }
                           ?? RandomPullWords.nothingHere(Platform.device))
            }
        }
    }

    /// (U3a's review - App Design's ruling, 3 Dec) A Grid tile's VoiceOver Play or Shuffle, always offered, as the random
    /// pull's VoiceOver action is (LibraryView's playRandomAsked): with the songs in hand, played in the action, nothing
    /// awaited; while they are still to come - the menu's Loading - that word said, nothing played, and the ask made
    /// should VoiceOver's focus not have made it yet (as the pull's action looks again); with none to come (deadwax
    /// can't be reached and none of the album is here, or it is gone), the random pull's words for nothing to play here.
    private func spoken(_ shown: AlbumMenuAsk.Shown, shuffle: Bool) {
        if !playable(shown).isEmpty {
            play(shown, shuffle: shuffle)
        } else if shown.album == nil, !shown.nothing, reachability.online, server.client != nil {
            Notice.announce(AlbumPageLines.loading)
            ask.rested(route, server: server, reachability: reachability, downloads: downloads, navigation: navigation)
        } else {
            Notice.announce(RandomPullWords.nothingHere(Platform.device))
        }
    }
}

/// A playlist's row: its page's •••, on a right-click.
struct PlaylistRightClick: ViewModifier {
    let route: PlaylistRoute

    @Environment(ServerModel.self) private var server
    @Environment(DownloadModel.self) private var downloads
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation

    /// deadwax's answer, or nil with `nothing` (a 404: gone) - for `answered`'s stamp alone.
    @State private var answer: PlaylistWithSongs?
    @State private var nothing = false
    @State private var answered: MenuStamp?
    @State private var over = false
    @State private var asking = false
    /// One more at each write here that changed this playlist (PlaylistsModel.lastChange - its page asks again at each).
    @State private var changes = 0

    private var stamp: MenuStamp {
        MenuStamp(person: server.person, id: route.id, writes: changes)
    }

    func body(content: Content) -> some View {
        let stamp = self.stamp
        // the answer for now; else the one kept with a download or from its page (a write here keeps that one new)
        let shown = answered == stamp ? answer : downloads.keptPlaylist(route.id) ?? playlists.kept(route.id)
        let nothing = answered == stamp && self.nothing
        content
            .contextMenu {
                if let request = request(shown) {
                    QueueMenuItems(request: request, rightClick: true)
                } else if shown == nil, !nothing, reachability.online, server.client != nil {
                    Text(AlbumPageLines.loading)
                }
            }
            .onHover { (inside: Bool) -> Void in over = inside }
            .task(id: MenuAsking(over: over, stamp: stamp)) {
                guard over, !asking else { return }
                try? await Task.sleep(for: menuRest)
                guard !Task.isCancelled else { return }
                asking = true
                Task { @MainActor in
                    await ask(stamp)
                    asking = false
                }
                // (U3a) the submenu's playlists, while none are in hand
                if reachability.online, playlists.list == nil { Task { await playlists.ask(fresh: false) } }
            }
            .onChange(of: playlists.lastChange) { (_: PlaylistsModel.Change?, change: PlaylistsModel.Change?) -> Void in
                if change?.id == route.id { changes += 1 }
            }
    }

    /// As the page's bar has it: nothing while that page's Edit is open.
    private func request(_ shown: PlaylistWithSongs?) -> QueueMenuRequest? {
        guard let shown, navigation.editingPlaylist != route.id else { return nil }
        return QueueMenuRequest.playlist(shown, name: shown.playlist.name, songs: shown.songs)
    }

    /// The playlist as its page asks it: deadwax's answer; a 404 is gone, and has no menu, as the page's ••• hasn't; any
    /// other failure keeps what is in hand.
    private func ask(_ asked: MenuStamp) async {
        guard reachability.online, let client = server.client else { return }
        let person = server.person
        do {
            let found = try await client.playlist(id: route.id)
            guard person == server.person, stamp == asked else { return }
            answer = found
            nothing = false
            answered = asked
        } catch {
            guard person == server.person, stamp == asked, !APIFailure.isCancellation(error),
                  AlbumGone.isGone(empty: false, failure: error) else { return }
            answer = nil
            nothing = true
            answered = asked
        }
    }
}
