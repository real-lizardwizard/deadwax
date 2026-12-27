import DeadwaxCore
import Observation
import SwiftUI

/// Home (T1, tvHome.dc.html), which the app opens on: Pinned, Recently Added and Recently Played, each a row of its own. A
/// shelf with nothing in it isn't there.
///
/// Pinned is the phone's PinsModel, drawn from what it kept last time. Recently Added is made of the library's own list - the
/// person's, whichever side Albums is on. What is new in any of them is drawn while the remote is out of them
/// (TVHomeModel.held).
struct TVHome: View {
    @Environment(ServerModel.self) private var server
    @Environment(LibraryModel.self) private var library
    @Environment(ArtistsModel.self) private var artists
    @Environment(PinsModel.self) private var pins
    @Environment(TVHomeModel.self) private var home
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(\.scenePhase) private var scenePhase
    /// The row the remote is in. Read alone, never set: every tile of a row has the same.
    @FocusState private var on: HomeRow?

    /// Whose Home, and whether deadwax can be reached for it.
    private struct Look: Hashable {
        let person: Int
        let online: Bool
    }

    var body: some View {
        let scope = library.scope
        let rows = home.rows(pins: pins.pins, artists: artists.list ?? [], scope: scope, list: library.shelves[scope])
        let looksForArtists = reachability.online && HomeShelves.looksForArtists(pins.pins)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !rows.pinned.isEmpty {
                    shelf(PinWords.pinned) {
                        ForEach(rows.pinned) { (pin: Pin) in tile(pin).focused($on, equals: .pinned) }
                    }
                }
                TVAlbumList(scope: scope) {
                    if !rows.added.isEmpty { albums(LibraryWords.recentlyAdded, rows.added, row: .added) }
                } last: {
                    if !rows.played.isEmpty {
                        albums(TVWords.recentlyPlayed, rows.played, row: .played)
                            // another order starts at its beginning
                            .id(rows.played.map(\.id))
                    }
                }
            }
        }
        .contentMargins(.bottom, TVLook.foot, for: .scrollContent)
        .task(id: Look(person: server.person, online: reachability.online)) { await ask() }
        .task(id: Look(person: server.person, online: looksForArtists)) {
            guard looksForArtists else { return }
            await artists.askIfOld(writes: KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library).writes)
        }
        .onChange(of: on) { _, now in if let now { home.held = now } }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // what came while the app was away is drawn, and then the remote's row is held again
                Task {
                    await ask()
                    if let on { home.held = on }
                }
            case .background:
                // but with a page over Home, Back is still to find the tile that opened it
                if navigation.pages.isEmpty { home.held = nil }
            default:
                break
            }
        }
    }

    /// What was pinned and played since, asked for each time Home comes to the front.
    private func ask() async {
        pins.ask(fresh: true, online: reachability.online)
        if reachability.online { await home.ask() }
    }

    private func shelf<Tiles: View>(_ words: String, @ViewBuilder tiles: () -> Tiles) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            TVHeading(words: words.titled)
                .padding(.horizontal, TVLook.side)
            TVShelf(tiles: tiles)
        }
    }

    private func albums(_ words: String, _ albums: [IndexAlbum], row: HomeRow) -> some View {
        shelf(words) {
            ForEach(albums) { (album: IndexAlbum) in
                TVAlbumTile(album: album, side: TVLook.shelfTile).focused($on, equals: row)
            }
        }
    }

    /// A pin with its page, as the pin itself has it: an album over its artist, or an artist's picture, round.
    @ViewBuilder private func tile(_ pin: Pin) -> some View {
        let face = TVTile(title: pin.label, line: PinRules.line(pin, personal: server.access.hasLibrary), cover: pin.cover,
                          side: TVLook.shelfTile, round: pin.kind == .artist)
        if pin.kind == .album, let id = pin.navidromeId {
            let route = AlbumRoute(id: id, name: pin.label, artist: pin.sub, coverArt: pin.cover, musicBrainzId: pin.releaseMbid)
            TVHoldButton(thing: TVThing(kind: .album(route))) { navigation.open(.album(route)) } face: { face }
        } else {
            Button { open(pin) } label: { face }
                .buttonStyle(TVPlainStyle())
        }
    }

    private func open(_ pin: Pin) {
        guard pin.kind == .artist, let id = pin.navidromeId else { return }
        navigation.open(.artist(ArtistRoute(id: id, preview: Artist(id: id, name: pin.label, coverArt: pin.cover,
                                                                    musicBrainzId: pin.mbid))))
    }
}

/// What Home keeps between its showings: Recently Played as Navidrome last said it, and its rows as last drawn.
@MainActor
@Observable
final class TVHomeModel {
    /// Empty before an answer has come. An ask that fails leaves it as it was: why is said by the list over it.
    private(set) var played: [IndexAlbum] = []
    /// The row the remote is in, or went from to a page and comes back to: the rows stay as they are drawn (HomeRows.next)
    /// until it is on the bar, or the app is left. An album played from here goes to the front of the last row, one unpinned
    /// elsewhere out of the first - not from under the remote.
    var held: HomeRow?
    /// Told each answer as it comes: the Top Shelf (TVTopShelf).
    @ObservationIgnored var answered: (([IndexAlbum]) -> Void)?
    /// A play has been counted since the last ask that was answered went out, so Recently Played has moved on.
    var playedSince: Bool { counts != countsAsked }

    private let server: ServerModel
    /// Only the newest answer counts, and none asked for the person before.
    @ObservationIgnored private var asks = 0
    @ObservationIgnored private var counts = 0
    @ObservationIgnored private var countsAsked = 0
    @ObservationIgnored private var drawn = HomeRows()
    @ObservationIgnored private var made: (scope: AlbumScope, serial: Int, albums: [IndexAlbum])?

    init(server: ServerModel) {
        self.server = server
    }

    func ask() async {
        guard let client = server.client else { return }
        asks += 1
        let asked = asks, counted = counts
        guard let albums = try? await client.recentlyPlayed(), asked == asks else { return }
        played = albums
        countsAsked = counted
        answered?(albums)
    }

    /// A play counted.
    func counted() { counts += 1 }

    func album(_ id: String) -> IndexAlbum? { played.first { (album: IndexAlbum) -> Bool in album.id == id } }

    /// The rows to draw, of what is in hand.
    func rows(pins: [Pin]?, artists: [Artist], scope: AlbumScope, list: KeptShelf?) -> HomeRows {
        let now = HomeRows(pinned: HomeShelves.pinned(pins, artists: artists), added: list.map { added(scope, in: $0) } ?? [],
                           played: played)
        drawn = drawn.next(now, held: held)
        return drawn
    }

    /// The newest of the list in hand, put in order once for each list.
    private func added(_ scope: AlbumScope, in list: KeptShelf) -> [IndexAlbum] {
        if let made, made.scope == scope, made.serial == list.serial { return made.albums }
        let albums = HomeShelves.added(list.shelf, by: scope.addedBy)
        made = (scope, list.serial, albums)
        return albums
    }

    /// Someone else: what the last person played and had is let go.
    func reset() {
        asks += 1
        countsAsked = counts
        played = []
        drawn = HomeRows()
        made = nil
        held = nil
    }
}
