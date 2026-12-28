import DeadwaxAudio
import DeadwaxCore
import SwiftUI

/// deadwax for Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays", then "The Apple TV, T1"): the iPhone's
/// models and its engine, the TV's own screens.
///
/// What DeadwaxApp makes and wires for the phone, made here for what these screens use, in the same order and for the same
/// reasons (there): the damaged songs' leftovers swept first, the transport's word to Reachability, the covers told when
/// deadwax is out of reach, a new person starting from nothing. Not made, so nothing of theirs is asked or written: the
/// downloads (what of them play history needs is TVKeeper's), the EQ, the turntable's deck, the phone's
/// Search (TVSearchModel asks the library alone), Requests and everything that manages: playlists are read, played and
/// added to (TVPlaylistPick) and made (TVNewPlaylistPage), and nothing here edits one or deletes one. The saved play queue is picked up and saved as the phone's is, by PlayerModel.
@main
struct DeadwaxTVApp: App {
    @State private var server: ServerModel
    @State private var player: PlayerModel
    @State private var library: LibraryModel
    @State private var artists: ArtistsModel
    @State private var playlists: PlaylistsModel
    @State private var search: TVSearchModel
    @State private var pins: PinsModel
    @State private var home: TVHomeModel
    @State private var history: HistoryModel
    /// Held here alone: the player and the history know it weakly.
    @State private var keeper: TVKeeper
    @State private var shelf: TVTopShelf
    @State private var lyrics: LyricsModel
    @State private var navigation: AppNavigation
    @State private var reachability: Reachability

    init() {
        FLACCut.sweep()
        let transport = URLSessionTransport()
        let server = ServerModel(transport: transport)
        let reachability = Reachability(server: server)
        // before anything else that hears of another person
        let shelf = TVTopShelf(server: server, reachability: reachability)
        transport.listen { [weak reachability] answered in reachability?.heard(answered: answered) }
        reachability.whenChanged { [weak reachability] in CoverCache.shared.reach(online: reachability?.online ?? true) }
        let player = PlayerModel(server: server, files: SongFiles())
        let keeper = TVKeeper(server: server, reachability: reachability)
        player.connect(downloads: nil, plays: keeper, reachability: reachability)
        let history = HistoryModel(server: server, reachability: reachability)
        history.downloads = keeper
        player.history = history
        let lyrics = LyricsModel(server: server, player: player, downloads: nil, reachability: reachability)
        // the pane Now Playing opens on the first time; then the one last on, for the app's run (TVPanes)
        lyrics.showing = true
        let library = LibraryModel(server: server)
        let artists = ArtistsModel(server: server)
        let playlists = PlaylistsModel(server: server)
        let search = TVSearchModel(server: server, library: library, reachability: reachability)
        let pins = PinsModel(server: server)
        let home = TVHomeModel(server: server)
        shelf.follow(home)
        keeper.counted = { [weak home] in home?.counted() }
        let navigation = AppNavigation()
        reachability.start()
        server.whenPersonChanges {
            player.reset()
            navigation.reset()
            library.reset()
            lyrics.reset()
            artists.reset()
            playlists.reset()
            search.reset()
            pins.reset()
            home.reset()
            history.reset()
        }
        _server = State(initialValue: server)
        _player = State(initialValue: player)
        _library = State(initialValue: library)
        _artists = State(initialValue: artists)
        _playlists = State(initialValue: playlists)
        _search = State(initialValue: search)
        _pins = State(initialValue: pins)
        _home = State(initialValue: home)
        _history = State(initialValue: history)
        _keeper = State(initialValue: keeper)
        _shelf = State(initialValue: shelf)
        _lyrics = State(initialValue: lyrics)
        _navigation = State(initialValue: navigation)
        _reachability = State(initialValue: reachability)
    }

    var body: some Scene {
        WindowGroup {
            TVScreen(shelf: shelf)
                .environment(server)
                .environment(player)
                .environment(library)
                .environment(artists)
                .environment(playlists)
                .environment(search)
                .environment(pins)
                .environment(home)
                .environment(history)
                .environment(shelf)
                .environment(lyrics)
                .environment(navigation)
                .environment(reachability)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
                .font(TVType.text(.body))
                .heldLines()
        }
    }
}
