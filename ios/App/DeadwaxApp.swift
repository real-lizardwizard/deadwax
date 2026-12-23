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

/// The app's few colours, in code: there is no asset catalog (James's Mac has no Simulator
/// runtime, and actool needs one). The web app's brand purple, and the few colours of its theme
/// (interface/styles/theme.css) the screens share, each named by its token.
enum Palette {
    static let accent = Color(red: 0xC0 / 255, green: 0x84 / 255, blue: 0xFC / 255)
    static let quiet = Color.secondary
    /// A cover's square while it loads, and where there is none.
    static let coverEmpty = Color(white: 0.16)
    /// --dw-avatar #3b3547: the avatar's round tile (the sign-in's "d", You's initial).
    static let avatar = Color(red: 0x3B / 255, green: 0x35 / 255, blue: 0x47 / 255)
    /// --dw-amber-text #fcd34d: why the sign-in is showing, You's UNVERIFIED line.
    static let amber = Color(red: 0xFC / 255, green: 0xD3 / 255, blue: 0x4D / 255)
    /// --dw-badge-amber-bg rgba(251, 191, 36, 0.14).
    static let amberFill = Color(red: 251 / 255, green: 191 / 255, blue: 36 / 255).opacity(0.14)
    /// --dw-badge-amber-border rgba(252, 211, 77, 0.3).
    static let amberEdge = Color(red: 252 / 255, green: 211 / 255, blue: 77 / 255).opacity(0.3)
    /// --dw-danger-text #fca5a5: what went wrong on the sign-in, Sign out, an Add or Remove refused.
    static let danger = Color(red: 0xFC / 255, green: 0xA5 / 255, blue: 0xA5 / 255)
    /// --dw-badge-green-text #6ee7b7: the album page's "In your library".
    static let held = Color(red: 0x6E / 255, green: 0xE7 / 255, blue: 0xB7 / 255)
    /// --dw-badge-green-bg rgba(52, 211, 153, 0.14).
    static let heldFill = Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255).opacity(0.14)
    /// --dw-badge-green-border rgba(110, 231, 183, 0.28).
    static let heldEdge = Color(red: 110 / 255, green: 231 / 255, blue: 183 / 255).opacity(0.28)
    /// --dw-amber-icon #fbbf24: a download that didn't arrive, its mark (an amber the listener can act on).
    static let amberIcon = Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    /// --dw-green-icon #34d399: a connection that answered, its dot (.app-dot.is-ok - Server settings' Connections).
    static let greenIcon = Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
    /// --app-pin-off 0.45, an opacity: "a pin, or an Edit button, that can't be used just now" - a song or an album not
    /// on this phone while deadwax can't be reached.
    static let off: Double = 0.45
    /// --app-job-dimmed 0.55, an opacity: a download being cancelled, until the server agrees - its cover, title, bar and
    /// line (Requests); and a Done row whose album is being looked up for its tap.
    static let dimmed: Double = 0.55
    /// --dw-track #121117, --dw-border #2c2a36 and --dw-bar-purple (#b56af5 to #9333ea, top to bottom): the Requests
    /// board's bar (app.css .app-bar), You > Downloads' bars - a download on the phone looks like one on the web.
    /// Named `bar…`: in a music app a track is a song.
    static let barTrack = Color(red: 0x12 / 255, green: 0x11 / 255, blue: 0x17 / 255)
    static let barEdge = Color(red: 0x2C / 255, green: 0x2A / 255, blue: 0x36 / 255)
    static let barFill = LinearGradient(colors: [Color(red: 0xB5 / 255, green: 0x6A / 255, blue: 0xF5 / 255),
                                                 Color(red: 0x93 / 255, green: 0x33 / 255, blue: 0xEA / 255)],
                                        startPoint: .top, endPoint: .bottom)
    /// --dw-text-3 #8e8ea3: the EQ's 0 dB lines, and its gridlines under Increase Contrast (eq.md 3.18).
    static let textTertiary = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0xA3 / 255)
    /// --dw-accent-text #d8b4fe: the EQ curve's right ear.
    static let accentText = Color(red: 0xD8 / 255, green: 0xB4 / 255, blue: 0xFE / 255)
    /// --dw-toggled-bg rgba(168, 85, 247, 0.18): the fill under the EQ's curve, and the speed chip's face.
    static let toggledFill = Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.18)
    /// --dw-toggled-border: the speed chip's edge (turntable.md 5.1).
    static let toggledEdge = colour(TurntablePalette.toggledEdge)
    /// --dw-pressed rgba(255, 255, 255, 0.06): the speed chip's face under a finger (app.css .app-speed-chip:active).
    static let pressed = Color.white.opacity(0.06)
    /// --dw-bg #000, the page on a phone - the darkest of the app's grounds: the cover viewer's, under the cover full
    /// screen (notes/ios.md "The cover, full screen").
    static let page = Color(red: 0x00 / 255, green: 0x00 / 255, blue: 0x00 / 255)

    // The app's own bars (the squared look, 14 Nov): the tab bar along the foot, as the web's .app-tabbar, and the
    // Library's top with its switch, as the web's .app-segmented. (The redesign's R4: the tab bar's fill and its tabs'
    // grey, --dw-tab-bar and --dw-tab-inactive, are DWPalette's tabBarFace and tabItemText now, and the Mac's bar
    // MacPalette's playerFace - the old three, read by nothing, are gone.)

    /// --dw-border #2c2a36: the hairline along the tab bar's top and the Library's top's foot, the switch's edge.
    static let border = Color(red: 0x2C / 255, green: 0x2A / 255, blue: 0x36 / 255)
    /// (The Mac app, slice 3) The desktop frame's own, theme.css's: --dw-sidebar #111018 down the left, --dw-side-panel
    /// #131219 a panel beside the page, and --dw-frame-border #22202b the rules between them.
    static let sidebar = Color(red: 0x11 / 255, green: 0x10 / 255, blue: 0x18 / 255)
    static let sidePanel = Color(red: 0x13 / 255, green: 0x12 / 255, blue: 0x19 / 255)
    static let frameBorder = Color(red: 0x22 / 255, green: 0x20 / 255, blue: 0x2B / 255)
    /// --dw-selection-bg, --dw-selection-border, --dw-selected-text: the sidebar's row for where the app is - a faint
    /// gradient of rgba(168, 85, 247) from 0.2 to 0.1, in an edge of rgba(192, 132, 252, 0.5), its words #e9d5ff.
    static let selectionFill = LinearGradient(colors: [Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.2),
                                                       Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.1)],
                                              startPoint: .top, endPoint: .bottom)
    static let selectionEdge = Color(red: 192 / 255, green: 132 / 255, blue: 252 / 255).opacity(0.5)
    static let selectedText = Color(red: 0xE9 / 255, green: 0xD5 / 255, blue: 0xFE / 255)
    /// --dw-well rgba(0, 0, 0, 0.2): the switch's well.
    static let well = Color.black.opacity(0.2)
    /// --dw-badge-purple-bg rgba(168, 85, 247, 0.16): a purple chip's face - Requests' count on the tab bar until R4
    /// (Phase 6), and still a source's purple chip and the release page's.
    static let badgeFill = Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.16)
    /// --dw-badge-purple-border rgba(192, 132, 252, 0.4): its edge.
    static let badgeEdge = Color(red: 192 / 255, green: 132 / 255, blue: 252 / 255).opacity(0.4)
    /// --dw-text-2 #a3a3b8: a segment of the switch not chosen.
    static let text2 = Color(red: 0xA3 / 255, green: 0xA3 / 255, blue: 0xB8 / 255)

    // The Sources sheet's (Phase 6, slice 2 - app.css .app-source, .app-store-box, as the web draws them).

    /// --dw-card #24222c: a source's card, and the store line's box.
    static let card = Color(red: 0x24 / 255, green: 0x22 / 255, blue: 0x2C / 255)
    /// --dw-text-label-color #9d9db2: a source's Speed, Tracks, Quality, Size and Starts, the query's Search for.
    static let label = Color(red: 0x9D / 255, green: 0x9D / 255, blue: 0xB2 / 255)
    /// --dw-best #7e4bb8: the best match's card edge.
    static let best = Color(red: 0x7E / 255, green: 0x4B / 255, blue: 0xB8 / 255)
    /// --dw-bar-green (#5ee39a to #34c47f, top to bottom): a speed deadwax measured, its bar.
    static let barGreen = LinearGradient(colors: [Color(red: 0x5E / 255, green: 0xE3 / 255, blue: 0x9A / 255),
                                                  Color(red: 0x34 / 255, green: 0xC4 / 255, blue: 0x7F / 255)],
                                         startPoint: .top, endPoint: .bottom)
    /// --dw-bar-grey (#c8c8d4 to #9a9aa8, top to bottom): a peer's usual speed, its bar.
    static let barGrey = LinearGradient(colors: [Color(red: 0xC8 / 255, green: 0xC8 / 255, blue: 0xD4 / 255),
                                                 Color(red: 0x9A / 255, green: 0x9A / 255, blue: 0xA8 / 255)],
                                        startPoint: .top, endPoint: .bottom)
    /// --dw-badge-red-bg rgba(248, 113, 113, 0.14): a signal under 40, a red edition word.
    static let dangerFill = Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255).opacity(0.14)
    /// --dw-badge-red-border rgba(252, 165, 165, 0.3).
    static let dangerEdge = Color(red: 252 / 255, green: 165 / 255, blue: 165 / 255).opacity(0.3)

    // The turntable's look button (turntable.md 2.1, 2.14), from Core's TurntablePalette - the web's tokens' values,
    // held to theme.css there. The plinth's own colours are drawn by DeadwaxTurntable from the same table.

    /// --dw-secondary-bg, top to bottom; --dw-secondary-bg-active, the same reversed.
    static let secondaryFill = LinearGradient(colors: [colour(TurntablePalette.secondaryFillTop),
                                                       colour(TurntablePalette.secondaryFillBottom)],
                                              startPoint: .top, endPoint: .bottom)
    static let secondaryFillPressed = LinearGradient(colors: [colour(TurntablePalette.secondaryFillBottom),
                                                              colour(TurntablePalette.secondaryFillTop)],
                                                     startPoint: .top, endPoint: .bottom)
    /// --dw-secondary-border.
    static let secondaryEdge = colour(TurntablePalette.secondaryEdge)
    /// --dw-text-on-secondary: the look button's glyph.
    static let onSecondary = colour(TurntablePalette.onSecondary)
    /// --dw-highlight: a 1 pt line inside the top edge.
    static let highlight = colour(TurntablePalette.highlight)

    /// Add to Queue's swipe (notes/ios.md "Add to Queue: the swipe, and the menus' one item"): its purple, the primary
    /// button's (Core's AddToQueue.fill), and the white symbol on it - the tint under white is too faint to read.
    static let queueSwipe = colour(AddToQueue.fill)
    static let onQueueSwipe = colour(AddToQueue.glyph)

    static func colour(_ rgba: DeckRGBA) -> Color {
        Color(.sRGB, red: Double(rgba.red) / 255, green: Double(rgba.green) / 255, blue: Double(rgba.blue) / 255,
              opacity: rgba.alpha)
    }
}
