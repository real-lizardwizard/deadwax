import DeadwaxAudio
import DeadwaxCore
import SwiftUI

/// deadwax for Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): the iPhone's models and its engine,
/// the TV's own screen. T0 is the proof - one plain screen (TVScreen): sign in, your albums, one played.
///
/// What DeadwaxApp makes and wires for the phone, made here for what this screen uses, in the same order and for the same
/// reasons (there): the damaged songs' leftovers swept first, the transport's word to Reachability, the covers told when
/// deadwax is out of reach, a new person starting from nothing. Not made, so nothing of theirs is asked or written: the
/// downloads (and with them play history, kept in their store), the EQ, the lyrics, the turntable's deck, pins,
/// playlists, Search, Requests and everything that manages. The saved play queue is left alone by
/// PlayerModel.serverChanged (Core's Resume.follows).
@main
struct DeadwaxTVApp: App {
    @State private var server: ServerModel
    @State private var player: PlayerModel
    @State private var library: LibraryModel
    @State private var reachability: Reachability

    init() {
        FLACCut.sweep()
        let transport = URLSessionTransport()
        let server = ServerModel(transport: transport)
        let reachability = Reachability(server: server)
        transport.listen { [weak reachability] answered in reachability?.heard(answered: answered) }
        reachability.whenChanged { [weak reachability] in CoverCache.shared.reach(online: reachability?.online ?? true) }
        let player = PlayerModel(server: server, files: SongFiles())
        let library = LibraryModel(server: server)
        reachability.start()
        server.whenPersonChanges {
            player.reset()
            library.reset()
        }
        _server = State(initialValue: server)
        _player = State(initialValue: player)
        _library = State(initialValue: library)
        _reachability = State(initialValue: reachability)
    }

    var body: some Scene {
        WindowGroup {
            TVScreen()
                .environment(server)
                .environment(player)
                .environment(library)
                .environment(reachability)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
                .font(TVType.words(.body))
                .heldLines()
        }
    }
}

/// The app's face at tvOS's own sizes - a text style's here is what a Text of the system's would be (body 29), where
/// Typeface's are the phone's points (body 17), too small across a room. T0's alone: the TV's type is T1's to draw.
enum TVType {
    static func words(_ style: UIFont.TextStyle) -> Font {
        .custom(Typeface.family, fixedSize: UIFont.preferredFont(forTextStyle: style).pointSize)
    }
}
