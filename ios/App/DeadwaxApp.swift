import DeadwaxAudio
import DeadwaxCore
import SwiftUI

/// deadwax for iPhone (app 0.2, Phase 1's shell; Phase 2's downloads): the server and its gates, two tabs, and the
/// models every screen reads from the environment - see docs/ios.md and notes/ios.md.
///
/// The EQ (app 0.5, notes/ios-specs/eq.md): EQModel is made before the player, kept on this phone and never reset when
/// the person changes - an output's EQ is the phone's, not the account's - and handed to the player, which gives it
/// each engine it makes.
///
/// Downloads go through one background URLSession (DownloadSession), made at every launch - a background relaunch for
/// its events included, which `.backgroundTask(.urlSession(...))` holds open until the store has them, and (Phase 3,
/// slice 3) until the plan has handed over the next batch.
///
/// Your library in the background (app 0.9, phase3-autodownload.md 2.9): the app delegate registers BackgroundWork's
/// two tasks as the launch ends - SwiftUI's own background task for them is iOS 27's.
@main
struct DeadwaxApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var server: ServerModel
    @State private var player: PlayerModel
    @State private var navigation: AppNavigation
    @State private var library: LibraryModel
    @State private var debug: DebugModel
    @State private var reachability: Reachability
    @State private var downloads: DownloadModel
    @State private var lyrics: LyricsModel
    @State private var eq: EQModel
    @State private var deck: DeckController
    @State private var history: HistoryModel
    @State private var playlists: PlaylistsModel
    @State private var shuffles: ShuffleModel
    @State private var artists: ArtistsModel
    @State private var songs: SongsModel
    @State private var search: SearchModel
    @State private var requests: RequestsModel
    @State private var getSettings: GetSettingsModel
    @State private var queueCount: QueueCountModel
    @State private var care: CareRunModel
    @State private var serverSettings: ServerSettingsModel
    @State private var eventLog: EventLogModel
    @State private var people: PeopleModel
    @State private var pins: PinsModel
    @State private var another: FindAnotherModel

    /// The one background session, made before anything else can ask it.
    private static let downloadSession = DownloadSession()

    init() {
        // (27 Nov, notes/ios.md "A damaged song stops looping", the third commit) the clones a check or a song cut before
        // its tags (FLACCut) that a force-quit or iOS left in tmp - first, before a check or the player opens anything
        FLACCut.sweep()
        let transport = URLSessionTransport()
        let server = ServerModel(transport: transport)
        let reachability = Reachability(server: server)
        transport.listen { [weak reachability] answered in reachability?.heard(answered: answered) }
        reachability.whenChanged { [weak reachability] in CoverCache.shared.reach(online: reachability?.online ?? true) }
        let files = SongFiles()
        let eq = EQModel()
        let player = PlayerModel(server: server, files: files)
        player.eq = eq
        let navigation = AppNavigation()
        let library = LibraryModel(server: server)
        // Phase 4: the person's playlists, as they are on Navidrome
        let playlists = PlaylistsModel(server: server)
        // Phase 4, slice 3b: the Library's Shuffle's first page, asked ahead
        let shuffles = ShuffleModel(server: server)
        // Phase 4, slice 4: the Library's artists, and the artist pages' answers kept
        let artists = ArtistsModel(server: server)
        // Phase 4, slice 5: every song of the collection, a page at a time
        let songs = SongsModel(server: server)
        // Phase 5: Search - your library's half (slice 1), MusicBrainz's albums and the album you don't have (slice 2)
        let search = SearchModel(server: server, library: library, artists: artists, reachability: reachability,
                                 navigation: navigation)
        // (28 Dec) an artist's page never twice over itself: whether a MusicBrainz id and one of Navidrome's are one artist, by
        // what the artist's page is decided by (ArtistOpener)
        navigation.sameArtist = { [weak artists, weak search, weak navigation] (top: ArtistOpen.Asked, asked: ArtistOpen.Asked) -> Bool in
            ArtistOpen.same(top, asked, artists: artists?.list, index: search?.ownedIndex,
                            kept: { (id: String) -> String? in artists?.keptArtist(id)?.musicBrainzId },
                            drew: { (mbid: String) -> String? in navigation?.artistsDrawn[mbid] })
        }
        // Phase 6: Requests - the one poll of the downloads, the board, its writes and the Done rows' albums
        let requests = RequestsModel(server: server, reachability: reachability, navigation: navigation, library: library,
                                     search: search)
        reachability.whenChanged { [weak requests] in requests?.reachChanged() }
        // (U8e's fix round) a Get deadwax refused, said by the app's notice where its row isn't in view
        requests.notice = { [weak player] (words: String) -> Void in player?.say(words) }
        // Phase 6, slice 2: You > Getting albums as kept on deadwax - the Format a search is scored by, the floor
        let getSettings = GetSettingsModel(server: server)
        // Phase 8, slice 6: Needs a look's count, Settings > Manage's value
        let queueCount = QueueCountModel(server: server)
        // Phase 8, slice 7: Library care's scan and runs - the app's, so leaving its page doesn't stop a run
        let care = CareRunModel(server: server, reachability: reachability, navigation: navigation)
        reachability.whenChanged { [weak care] in care?.reachChanged() }
        // Phase 8, slice 8: Server settings' drafts, saved answers, Re-time and Connections - the app's, so the drafts
        // outlive a page and a run its page; a save of Navidrome's settings asks the Library's gate again
        let serverSettings = ServerSettingsModel(server: server, reachability: reachability, library: library)
        reachability.whenChanged { [weak serverSettings] in serverSettings?.reachChanged() }
        // Phase 8, slice 9: the event log's lines and its stream - the app's, so the lines outlive the page (the stream
        // only while the page shows); out of reach the stream is called off, back it rejoins from the last line held
        let eventLog = EventLogModel(server: server, reachability: reachability, navigation: navigation)
        reachability.whenChanged { [weak eventLog] in eventLog?.recheck() }
        // Phase 8, slice 11: People - the answer, the write out and what's typed, shared by the list and each person's
        // page; out of reach nothing writes until a read lands again, back it reads again
        let people = PeopleModel(server: server, reachability: reachability, navigation: navigation)
        reachability.whenChanged { [weak people] in people?.reachChanged() }
        // (pins in the apps, 27 Nov) the person's pins - one model, asked once and shared by the Library's Albums and
        // Artists, the Mac's sidebar and every Pin control, as the web's usePins is
        let pins = PinsModel(server: server)
        // (F4c) Find Another Copy's look-up of an album's own pressing: one out at a time, whichever page asked
        let another = FindAnotherModel(server: server)
        let downloads = DownloadModel(server: server, reachability: reachability, files: files, session: Self.downloadSession)
        player.connect(downloads: downloads, reachability: reachability)
        // Phase 4, slice 3: a write here to a downloaded playlist keeps it in step at once
        playlists.wrote = { [weak downloads] (id: String, kind: PlaylistsModel.Wrote) -> Void in
            downloads?.playlistWritten(id, kind)
        }
        // play history (app 0.8): each song begun recorded by the player, kept and sent through the person's store
        let history = HistoryModel(server: server, reachability: reachability)
        history.downloads = downloads
        player.history = history
        // the background tasks run DownloadModel's own (slice 3): set before the delegate registers them
        BackgroundWork.shared.downloads = downloads
        let debug = DebugModel(server: server, player: player, downloads: downloads)
        let lyrics = LyricsModel(server: server, player: player, downloads: downloads, reachability: reachability)
        // the turntable's deck (turntable.md 2.1): beside the player for the app's run, as Now Playing's cover comes and goes
        let deck = DeckController(player: player, server: server, files: files, reachability: reachability, eq: eq)
        reachability.start()
        // a new person (signed out, someone else signed in, another server): nothing of the last one's kept
        server.whenPersonChanges {
            player.reset()
            navigation.reset()
            library.reset()
            debug.reset()
            lyrics.reset()
            history.reset()
            playlists.reset()
            shuffles.reset()
            artists.reset()
            songs.reset()
            search.reset()
            ArtistFindModel.reset()
            requests.reset()
            getSettings.reset()
            queueCount.reset()
            care.reset()
            serverSettings.reset()
            eventLog.reset()
            people.reset()
            pins.reset()
            another.reset()
        }
        _server = State(initialValue: server)
        _player = State(initialValue: player)
        _navigation = State(initialValue: navigation)
        _library = State(initialValue: library)
        _debug = State(initialValue: debug)
        _reachability = State(initialValue: reachability)
        _downloads = State(initialValue: downloads)
        _lyrics = State(initialValue: lyrics)
        _eq = State(initialValue: eq)
        _deck = State(initialValue: deck)
        _history = State(initialValue: history)
        _playlists = State(initialValue: playlists)
        _shuffles = State(initialValue: shuffles)
        _artists = State(initialValue: artists)
        _songs = State(initialValue: songs)
        _search = State(initialValue: search)
        _requests = State(initialValue: requests)
        _getSettings = State(initialValue: getSettings)
        _queueCount = State(initialValue: queueCount)
        _care = State(initialValue: care)
        _serverSettings = State(initialValue: serverSettings)
        _eventLog = State(initialValue: eventLog)
        _people = State(initialValue: people)
        _pins = State(initialValue: pins)
        _another = State(initialValue: another)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(server)
                .environment(player)
                .environment(navigation)
                .environment(library)
                .environment(debug)
                .environment(reachability)
                .environment(downloads)
                .environment(lyrics)
                .environment(eq)
                .environment(deck)
                .environment(history)
                .environment(playlists)
                .environment(shuffles)
                .environment(artists)
                .environment(songs)
                .environment(search)
                .environment(requests)
                .environment(getSettings)
                .environment(queueCount)
                .environment(care)
                .environment(serverSettings)
                .environment(eventLog)
                .environment(people)
                .environment(pins)
                .environment(another)
                // (the Mac app) the same models as one value, which a sheet's presenter hands on to the page in it on the
                // Mac - where a presentation starts with an empty environment (Shared/Presenting.swift)
                .environment(\.appModels, AppModels(
                    server: server,
                    player: player,
                    navigation: navigation,
                    library: library,
                    debug: debug,
                    reachability: reachability,
                    downloads: downloads,
                    lyrics: lyrics,
                    eq: eq,
                    deck: deck,
                    history: history,
                    playlists: playlists,
                    shuffles: shuffles,
                    artists: artists,
                    songs: songs,
                    search: search,
                    requests: requests,
                    getSettings: getSettings,
                    queueCount: queueCount,
                    care: care,
                    serverSettings: serverSettings,
                    eventLog: eventLog,
                    people: people,
                    pins: pins,
                    another: another))
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
                // (Noto Sans, 15 Nov) the words of every Text and control that sets no font of its own
                .font(Typeface.body)
                // (M PLUS 1, 1 Dec) and every line held at the boards' 1.35 of its size, not the face's own 1.448
                .heldLines()
                // (the Mac app, slice 2) one window: a file or link opened comes to it, never a second; the window
                // closed, the app and the music go on (UIApplicationSupportsMultipleScenes, Info-Mac.plist) and the
                // Dock's icon opens it again on the page it showed - every model is the app's, here, not the window's
                .oneWindow()
        }
        .backgroundTask(.urlSession(DownloadSession.identifier)) {
            let began = ContinuousClock().now
            await Self.downloadSession.eventsDelivered()
            // the events and the plan after them within one budget (slice 3's review)
            await BackgroundWork.shared.eventsHandled(began: began)
        }
        // (the Mac app, slice 1) on the Mac, its window: phone-sized, no New Window, no Help - and (slice 2) deadwax's
        // menus and keys, drawn from the player and the window (MacCommands). Nothing on the iPhone
        .macWindow(MacCommands(player: player, navigation: navigation, server: server, lyrics: lyrics,
                                serverSettings: serverSettings, reachability: reachability))
    }
}

/// The app delegate, for BGTaskScheduler's one rule SwiftUI can't keep before iOS 27: every task registered before the
/// launch ends (2.9). And (Noto Sans) the faces UIKit draws its bars and fields in, set before any is made.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        BackgroundWork.shared.register()
        Typeface.configureUIKit()
        // (the Mac app, slice 1) the Mac's window shaped as it opens; nothing on the iPhone
        Platform.launching()
        return true
    }
}
