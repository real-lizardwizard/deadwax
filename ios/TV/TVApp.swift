import DeadwaxAudio
import DeadwaxCore
import SwiftUI

/// deadwax for Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays", then "The Apple TV, T1"): the iPhone's
/// models and its engine, the TV's own screens.
///
/// What DeadwaxApp makes and wires for the phone, made here for what these screens use, in the same order and for the same
/// reasons (there): the damaged songs' leftovers swept first, the transport's word to Reachability, the covers told when
/// deadwax is out of reach, a new person starting from nothing. Not made, so nothing of theirs is asked or written: the
/// downloads (and with them play history, kept in their store - the player is told of deadwax's reach alone), the EQ, the lyrics, the turntable's deck,
/// playlists, Search, Requests and everything that manages. The saved play queue is left alone by
/// PlayerModel.serverChanged (Core's Resume.follows).
@main
struct DeadwaxTVApp: App {
    @State private var server: ServerModel
    @State private var player: PlayerModel
    @State private var library: LibraryModel
    @State private var artists: ArtistsModel
    @State private var pins: PinsModel
    @State private var home: TVHomeModel
    @State private var navigation: AppNavigation
    @State private var reachability: Reachability

    init() {
        FLACCut.sweep()
        let transport = URLSessionTransport()
        let server = ServerModel(transport: transport)
        let reachability = Reachability(server: server)
        transport.listen { [weak reachability] answered in reachability?.heard(answered: answered) }
        reachability.whenChanged { [weak reachability] in CoverCache.shared.reach(online: reachability?.online ?? true) }
        let player = PlayerModel(server: server, files: SongFiles())
        player.connect(downloads: nil, reachability: reachability)
        let library = LibraryModel(server: server)
        let artists = ArtistsModel(server: server)
        let pins = PinsModel(server: server)
        let home = TVHomeModel(server: server)
        let navigation = AppNavigation()
        reachability.start()
        server.whenPersonChanges {
            player.reset()
            navigation.reset()
            library.reset()
            artists.reset()
            pins.reset()
            home.reset()
        }
        _server = State(initialValue: server)
        _player = State(initialValue: player)
        _library = State(initialValue: library)
        _artists = State(initialValue: artists)
        _pins = State(initialValue: pins)
        _home = State(initialValue: home)
        _navigation = State(initialValue: navigation)
        _reachability = State(initialValue: reachability)
    }

    var body: some Scene {
        WindowGroup {
            TVScreen()
                .environment(server)
                .environment(player)
                .environment(library)
                .environment(artists)
                .environment(pins)
                .environment(home)
                .environment(navigation)
                .environment(reachability)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
                .font(TVType.words(.body))
                .heldLines()
        }
    }
}
