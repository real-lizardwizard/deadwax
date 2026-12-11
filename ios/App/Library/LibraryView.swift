import DeadwaxCore
import SwiftUI

/// The Library tab's root (D2; since Phase 4 slice 3b the switch - phase4-library.md 2.8, 3.1). James: "I like just
/// opening library to your albums", with a switch at the top - Albums | Playlists | Artists (slice 4) | Songs (slice 5,
/// only where the collection is the Library: with a library of your own it is All music's All songs, question 32) -
/// "and I would also like to be able to swipe left and right between them, and maybe a way to rearrange the order". So
/// the top holds the switch (the pages shown in the order kept on this phone, LibraryPages) and the Library's •••
/// (LibraryMenu: Shuffle; the page's own order, and Albums' Show as list or grid - in the ••• since slice 4, question
/// 26, so three pages and more fit - and Playlists' New playlist; Downloaded or the way back to the albums, All
/// music's submenu - All albums, All artists, All songs; Refresh, Edit order); and under them the pages side by side, a
/// swipe moving between them as the switch does - each following the other. The Library opens on the
/// first page of the order, and on it again for a new person; after that, on the one last shown. Pulling a page down
/// shuffled your library (2.8's PullShuffle; 3.5's graphic); since 2 Dec (notes/ios.md "The Library's pull plays a
/// random album (2 Dec)") it plays a random album from the side shown, shown in a band before the release
/// (RandomPullBandView, RandomAlbumModel) - the iPhone's alone, VoiceOver's way to it an action (Play a Random Album);
/// the Mac's borrowed phone pages still shuffle (after review, App Design's ruling). It never refreshes: the Library
/// refreshes itself as it shows, and the •••'s Refresh asks now.
///
/// THE TOP (the squared look, 14 Nov - LibraryTop): James, "the search bar is kinda in the way". Since the redesign's
/// slice R2b (notes/ios.md "The redesign, slice R2b: the Library's top, one row again"; James, 25 Nov: "The top of the
/// library on iOS is actually kinda a mess, can we streamline it a bit?") it is one row again, iLibrary's .ltop: Find's
/// glyph, the switch of the pages (the pages in the order kept, the page shown lit) and the •••'s glyph; the offline
/// banner under it. On both devices iOS's navigation bar is hidden over the pages and the row is the Library's own
/// (LibraryTop) - again on the iPhone since 1 Dec (notes/ios.md "The Library's hang on open, and its top out of iOS's
/// bar (1 Dec)"): from 27 Nov its three were in iOS's bar, and the pager under that visible bar froze the app on open.
/// The phone's row comes down by what of its window's top inset the Library's container doesn't clear, read by UIKit
/// in the root's ground (libraryGround), one way only (`rowRoom`). Each page's
/// quiet line is its own (PhoneMeta): its count, its order (out of the •••) or Playlists' New playlist…, and at its end
/// Albums' Grid and List, then Yours | All with a library of your own (LibraryLineEnd - All: All music's albums,
/// artists and songs as the pages, where the •••'s All music pushed them). Downloaded is the •••'s again. R2 (the same
/// day) had drawn it as a titled top - "Library", Yours | All, Find and the •••, square - over a strip of the pages
/// and Downloaded. Find is shown only once the magnifying glass is tapped: its field under the row for the page shown,
/// focused, the keyboard up; each page keeps its own words while it is open, a swipe or the switch showing the next
/// page's; Cancel hides it and clears every page's words, so a hidden Find never filters a list unseen. A new person
/// closes it too.
///
/// (R2) On the Mac its Albums and Artists at the root are the Mac's own column lists (`desk`, from MacLibrary.root());
/// the iPhone's Library has none.
///
/// The Albums page is the Albums list of the person's scope - "Your albums" with a library of your own, "Albums" with
/// logins off and for the break-glass admin - or, when a check finds deadwax has no Navidrome that answers, the Navidrome
/// gate in the switch's place (NavidromeGate). While deadwax can't be reached (phase2-downloads.md 5.4) the Albums page
/// is Downloaded - what is on this phone - and the gate isn't consulted; its check runs again when deadwax answers. The
/// page never swaps under a finger: Core's LibraryRoot changes it only while it isn't on screen (another tab, a page
/// pushed over it, the app in the background), and the app opening starts on the list it should - so the first look
/// waits for the phone's path to be known, a moment at launch.
///
/// As the tab comes into view - picked, the app back in front on it, a new person - its lists are asked again if over a
/// minute old, your library is asked for its New marks (App.tsx's libraryShown), and the Shuffle's first page is asked
/// ahead when it should be (ShuffleModel), whichever page of the tab is on top: the root stays in the tab's stack under
/// its pages, so it hears the tab and the scene change.
struct LibraryView<Desk: View>: View {
    @Environment(LibraryModel.self) private var library
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(ShuffleModel.self) private var shuffles
    @Environment(PlayerModel.self) private var player
    @Environment(DownloadModel.self) private var downloads
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(ArtistsModel.self) private var artists
    @Environment(SongsModel.self) private var songs
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// (11 Dec) The phone's pager pages' room at their foot, theirs alone (`pageFoot`): the notice's and the bar's over
    /// the window's foot - the pager takes none of the stack's (`pagerToFoot`). Unread on the Mac.
    @Environment(\.playerClearance) private var playerClearance
    @Environment(\.screenFoot) private var screenFoot
    @State private var shownOnce = false
    /// Which list the Albums page is (Core's rule, kept here: changed only off screen).
    @State private var rootRule = LibraryRoot()
    @State private var rootList: LibraryRootList?
    /// The pages' order, as this phone keeps it (LibraryPages: read with care).
    @AppStorage(LibraryPages.storageKey) private var savedOrder = ""
    /// The page shown - nil until the Library first draws, when it is the first of the order. The settled page (slice
    /// 3b's review): a swipe changes it only once the pager is at rest, so the switch, the bar, Find and the pulls never
    /// change under a finger, and a half swipe let go changes nothing.
    @State private var page: LibraryPage?
    /// The page at the pager's centre as it scrolls (its scrollPosition) - `page` follows it once at rest.
    @State private var scrolled: LibraryPage?
    /// The pager is moving: a finger on it, or settling (iOS 18's scroll phase; never on iOS 17, where `page` follows
    /// `scrolled` at once - at the swipe's halfway, the centre anchor's).
    @State private var paging = false
    /// Find is open (the magnifying glass): its field under the switch, the page shown's words in it.
    @State private var finding = false
    @FocusState private var findFocused: Bool
    /// Each page's own words in Find.
    @State private var findAlbums = ""
    @State private var findPlaylists = ""
    @State private var findArtists = ""
    @State private var findSongs = ""
    /// Each page's pull.
    @State private var albumsPull = ShufflePull()
    @State private var playlistsPull = ShufflePull()
    @State private var artistsPull = ShufflePull()
    @State private var songsPull = ShufflePull()
    /// (2 Dec) The album every page's pull plays: picked, and its songs asked, ahead (RandomAlbumModel) - the phone's.
    @State private var randomAlbum = RandomAlbumModel()
    @State private var editingOrder = false
    /// New playlist's sheet (the Playlists page's +), while it is up.
    @State private var newPlaylist: PlaylistsPage.NewSheet?
    /// (Phase 8, slice 8) Set up Navidrome's sheet is up: held here, above the gate, so the gate giving way - deadwax
    /// going out of reach opens it, a save mid-way included - never takes the sheet with it.
    @State private var settingUp = false
    @Environment(ServerSettingsModel.self) private var serverSettings
    @Environment(DebugModel.self) private var debug
    /// (1 Dec) The window's last reading for the phone's row (libraryGround's LibraryWindowTop): its top inset, and where
    /// the Library's container stands in it - nil before the first, and on the Mac, which reads none.
    @State private var rowReading: LibraryTopRoom.Reading?
    /// (1 Dec, after App Design's look) The window's top inset this phone last gave (LibraryTopRoom.keptKey): a cold
    /// open's row starts from it (LibraryTopRoom.seed), in place on its first frame, until this launch's first reading
    /// replaces it. Written only by `took`, from a reading - never from the row.
    @AppStorage(LibraryTopRoom.keptKey) private var keptWindowTop: Double = 0
    /// (R2) Yours | All's choice - Yours for a new person, and whenever the switch isn't shown (`side`).
    @State private var chosenSide: LibrarySide = .yours
    /// (R2) The Mac's own page for Albums or Artists at the root, in the scope given - nil on the iPhone.
    private let desk: ((LibraryPage, AlbumScope) -> Desk)?

    /// (R2) The Mac's Library: its Albums and Artists drawn by `desk`.
    init(desk: @escaping (LibraryPage, AlbumScope) -> Desk) {
        self.desk = desk
    }

    /// (3 Dec - notes/ios.md "LibraryView type-checks in time on Xcode 26 (3 Dec)") One chain of modifiers, as it has
    /// been, drawn in five parts so that each is an expression of its own to type-check: Xcode 26.6's solver gave the
    /// chain up whole as too long (GitHub's run 47035420329). Each part is the one before it with its own modifiers
    /// after, in the chain's order - `grounded`, `appearing`, `lookedAgain`, `pageFollowed`, `personFollowed` - the
    /// same observers in the same order with the same closures.
    var body: some View {
        personFollowed
    }

    /// The root on its ground, Set up Navidrome's sheet over it, and the pull's watch behind it.
    private var grounded: some View {
        // a ZStack over the root's switch, so what is attached below stays on one view whichever list is drawn
        ZStack { root }
            // (1 Dec) the phone's ground, full bleed, under every moment of the root - so the window is read before the
            // pages first draw: the page's black, and the window's reading in that same layer, never in the row
            .libraryGround { (reading: LibraryTopRoom.Reading) -> Void in took(reading) }
            // Server settings' Connections page over the Library; it goes when Close says so, or Navidrome answers
            .appSheet(isPresented: $settingUp) {
                SetUpNavidromeSheet()
                    .macSheet()
            }
            .onChange(of: navidromeAnswers) { _, _ in setUpDone() }
            .onChange(of: serverSettings.flow.saving) { _, _ in setUpDone() }
            .background {
                // (2 Dec) the pull's album looked at again as what it hangs on changes - in a view of its own, so the
                // album playing changing redraws it and not the Library
                if pullsHere {
                    RandomPickWatch(from: randomFrom) { lookRandom() }
                }
            }
    }

    /// The Library appearing, and the root drawn anyway should the phone's path never be known.
    private var appearing: some View {
        grounded
            .onAppear {
                look()
                lookRandom()
                // (the Mac app, slice 2) the Mac's window opened again: on the page it showed (never set on the iPhone)
                if page == nil { show(navigation.macLibraryPage ?? LibraryPages.first(shownOrder)) }
                guard !shownOnce else { return }
                shownOnce = true
                if reachability.online { shown() }
            }
            .task {
                // the path is known within moments of the start; should the monitor never say, the root is drawn anyway
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if rootList == nil { look(known: true) }
            }
    }

    /// The root's list looked at again as what decides it changes - the tab, the app's scene, the pages pushed over it,
    /// the phone's path, deadwax's reach - and the Library shown as it comes into view.
    private var lookedAgain: some View {
        appearing
            .onChange(of: navigation.tab) { _, tab in
                look()
                if tab == .library, reachability.online { shown() }
                if tab == .library { lookRandom() }
            }
            .onChange(of: scenePhase) { _, phase in
                look()
                if phase == .active, navigation.tab == .library, reachability.online { shown() }
                if phase == .active, navigation.tab == .library { lookRandom() }
            }
            .onChange(of: navigation.library.count) { _, _ in look() }
            .onChange(of: reachability.pathKnown) { _, _ in look() }
            .onChange(of: reachability.online) { _, online in
                look()
                // back: Navidrome asked again - a check that failed while deadwax was away says nothing of it
                if online { shown() }
            }
    }

    /// The page shown, kept for the Mac's window, and the page a row of the Mac's sidebar asks for.
    private var pageFollowed: some View {
        lookedAgain
            .onChange(of: page) { (_: LibraryPage?, now: LibraryPage?) -> Void in
                // (the Mac app, slice 2) kept beside the tab for the window closed and opened again - the Mac's alone
                if Platform.mac { navigation.macLibraryPage = now }
            }
            .onChange(of: navigation.macLibraryPage) { (_: LibraryPage?, asked: LibraryPage?) -> Void in
                // (the Mac app, slice 3) a sidebar row's page of the Library, shown - the page the switch has already
                // is let be (it wrote it). Never on the iPhone, where nothing writes it
                if let asked, asked != page { show(LibraryPages.showing(asked, in: shownOrder)) }
            }
    }

    /// A new person, their scope coming in, a library of their own, Yours | All, and signed in again.
    private var personFollowed: some View {
        pageFollowed
            .onChange(of: server.person) { _, _ in
                // a new person opens on the first page of Yours, Find closed and empty - and no Set up Navidrome left up
                chosenSide = .yours
                show(LibraryPages.first(shownOrder))
                finding = false
                settingUp = false
                clearFind()
                shown()
                // (2 Dec) nothing of the last person's pick, nor its ask, lands
                randomAlbum.reset()
                lookRandom()
            }
            .onChange(of: library.scope) { _, scope in
                // who the person is came in (or changed): the Shuffle of their scope
                if reachability.online { shuffles.shown(.library, scope) }
            }
            .onChange(of: server.access.hasLibrary) { _, _ in
                // (slice 5) a library of your own came in, or went: Songs shown or not - the page kept while it still is
                show(LibraryPages.showing(page, in: shownOrder))
            }
            .onChange(of: side) { _, _ in
                // (R2) Yours | All: the other side's pages - the page kept where that side has it, else its first
                show(LibraryPages.showing(page, in: shownOrder))
            }
            .onChange(of: server.signInOver == nil) { _, gone in
                // signed in again over the app, as the same person: what failed while signed out is asked again
                if gone { library.signedInAgain() }
            }
    }

    /// The Library came into view: its lists, your library's New marks, and the Shuffle's first page - (R2) on All, the
    /// collection's too.
    private func shown() {
        library.libraryShown()
        shuffles.shown(.library, library.scope)
        if side == .all { shuffles.shown(.allSongs, library.scope) }
    }

    /// The root on screen: its tab chosen, nothing pushed over it, the app not in the background.
    private var onScreen: Bool {
        navigation.tab == .library && navigation.library.isEmpty && scenePhase != .background
    }

    /// The root's list looked at again (LibraryRoot.look): taken as it should be off screen, kept as it is on screen.
    private func look(known: Bool = false) {
        guard reachability.pathKnown || known else { return }
        var rule = rootRule
        let list = rule.look(online: reachability.online, onScreen: onScreen && rootList != nil)
        if rule != rootRule { rootRule = rule }
        if rootList != list { rootList = list }
    }

    @ViewBuilder private var root: some View {
        switch rootList {
        case nil:
            // the moment before the phone's path is known: nothing drawn rather than the wrong list
            Color.clear
                .navigationTitle("Library")
                .libraryRootTitle()
                .showsOfflineBanner()
        case .downloaded:
            pager(albums: .downloaded)
        case .albums:
            switch gate {
            case .open:
                pager(albums: .scope(library.scope))
            case .connecting:
                ProgressView()
                    .controlSize(.large)
                    .accessibilityLabel(NavidromeGate.connecting)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .libraryRootTitle()
                    .showsOfflineBanner()
            case .closed(let closed):
                NavidromeGateView(closed: closed) { settingUp = true }
                    .showsOfflineBanner()
            }
        }
    }

    /// The gate, consulted only while deadwax answers (5.4) - and not on a check that failed because deadwax itself
    /// didn't answer: that one is asked again as deadwax comes back, and the albums kept on disk draw meanwhile.
    private var gate: NavidromeGate.Shown {
        guard NavidromeGate.consulted(reachability.reach), library.navidrome?.offline != true else { return .open }
        return NavidromeGate.shownOnPhone(library.navidrome, access: server.access, device: Platform.device)
    }

    /// Navidrome really answers - not the gate merely giving way: deadwax in reach, and the newest check (only the
    /// newest lands - LibraryModel.checkNavidrome) one deadwax answered, finding Navidrome there. The sheet only ever
    /// opens over a closed gate, whose check said otherwise, so this turns true only on a check that landed since.
    private var navidromeAnswers: Bool {
        guard NavidromeGate.consulted(reachability.reach), let checked = library.navidrome else { return false }
        return !checked.offline && checked.status.ok
    }

    /// Set up Navidrome done: the sheet put away once Navidrome answers - never during a save (the sheet can't be
    /// closed then; it goes as the save ends), and never only because deadwax went out of reach.
    private func setUpDone() {
        guard settingUp, navidromeAnswers, !serverSettings.flow.saving else { return }
        settingUp = false
    }

    // MARK: the switch (slice 3b; R2's strip, the row's switch again since R2b)

    /// The pages in the order kept.
    private var order: [LibraryPage] { LibraryPages.read(savedOrder) }

    /// (R2) Yours | All shows - (R2b) at the end of each page's line: with a library of your own, on your albums, where
    /// the •••'s All music was - while deadwax can be reached, or (its review) while All is the side chosen, so deadwax
    /// dropping out never turns a chosen All back into Yours on screen: All's pages stay, drawing what is in hand. Never
    /// on the Mac, whose sidebar has All music's lists.
    private var sides: Bool {
        !Platform.mac && LibraryPages.sides(personal: server.access.hasLibrary, scope: library.scope,
                                            online: reachability.online, chosen: chosenSide)
    }

    /// (R2) The side drawn: the one chosen while Yours | All shows, Yours otherwise.
    private var side: LibrarySide { LibraryPages.side(chosenSide, sides: sides) }

    /// (slice 5, question 32; R2) The pages the switch shows, in the order kept: Songs only without a library of your
    /// own - never beside your own albums - and on All, All music's albums, artists and songs.
    private var shownOrder: [LibraryPage] {
        LibraryPages.shown(order, personal: server.access.hasLibrary, side: side)
    }

    /// The page shown - always one the switch shows.
    private var shownPage: LibraryPage { LibraryPages.showing(page, in: shownOrder) }

    /// (R2) Whose Shuffle the pulls and the •••'s are: the Library's, or on All the collection's (All songs').
    private var shuffleOf: ShuffleOf { side.shuffle }

    /// What the Shuffle can do now (ShuffleCan): play the first page in hand, shuffle the downloads, or why not. The
    /// songs on this phone are read only while deadwax can't be reached (slice 3b's review), so a download coming in
    /// doesn't redraw the pager online - and they are the very list the shuffle plays, so a pull never arms with
    /// nothing to play.
    private var shuffleCan: ShuffleCan {
        let online = reachability.online
        let which = shuffleOf
        return ShuffleCan.of(online: online, ready: shuffles.ready(which), empty: shuffles.empty(which),
                             failed: shuffles.failure(which), songsHere: online ? 0 : downloads.songsHere.count)
    }

    /// The page shown set, the pager moved to it with it (the switch's tap, the first draw, a new person).
    private func show(_ chosen: LibraryPage) {
        page = chosen
        scrolled = chosen
    }

    /// The pager at rest (iOS 18): the page is the one at its centre.
    private func settled() {
        if let scrolled, scrolled != page { page = scrolled }
    }

    /// The pages side by side under the Library's top (since R2b iLibrary's one row - Find, the switch, the •••), a
    /// swipe between them; the offline banner between the top and the pages.
    ///
    /// (1 Dec) On the iPhone the row is the Library's own again, over the banner and the pager, iOS's bar hidden - the
    /// page's `top`. The pager itself (its scrollPosition, containerRelativeFrame, pagerPhase and the settled page) is as
    /// it has been since 14 Nov: under a hidden bar it never looped.
    ///
    /// (R2) On the Mac, Albums and Artists at the root are the Mac's own pages (MacLibrary's - `desk`), drawn in the
    /// pager's place under their own toolbar; its Playlists and Songs are the phone's, borrowed - under its own row
    /// (LibraryTop), iOS's bar hidden, as before.
    private func pager(albums: AlbumList) -> some View {
        let order = shownOrder
        let can = shuffleCan
        let room = playerClearance + screenFoot
        let shownPage = self.shownPage
        // (R2) All's albums are the collection's - (its review) always, Downloaded being Yours' stand-in alone
        let list = side.albums(albums)
        // (R5) and Playlists, the Mac's own list - whatever the side, playlists being no scope's
        let desk = Platform.mac && (list != .downloaded && (shownPage == .albums || shownPage == .artists)
            || shownPage == .playlists) ? self.desk : nil
        let pages = VStack(spacing: 0) {
            // the banner under the top, not over it: TabStack leaves the Library's to it
            OfflineBanner()
            if let desk {
                desk(shownPage, library.scope)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        // identified by the page itself, not its `id` string: scrollPosition(id:) matches the views' ids
                        // against its binding's type, LibraryPage
                        ForEach(order, id: \.self) { (each: LibraryPage) in
                            pageView(each, albums: list, can: can, current: each == shownPage)
                                .pageFoot(room)
                                .containerRelativeFrame([.horizontal, .vertical])
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                // the page at the centre, not the leading edge: a sliver of the next one isn't it
                .scrollPosition(id: $scrolled, anchor: .center)
                // the pager's own indicator only: the pages' lists keep theirs (the environment would carry it to them)
                .scrollIndicators(.hidden, axes: .horizontal)
                // (11 Dec) on the phone, to the window's foot: each page's room its own (pageFoot), never the stack's too
                .pagerToFoot()
                .pagerPhase(moving: $paging, settled: settled)
                .onChange(of: scrolled) { (_: LibraryPage?, now: LibraryPage?) -> Void in
                    // at rest - iOS 17 always, iOS 18 a move no finger made (a layout's) - the page follows at once
                    guard !paging, let now, now != page else { return }
                    page = now
                }
            }
        }
        return top(over: pages, order: order, list: list, can: can, shownPage: shownPage, macsOwn: desk != nil)
            // the title the pages pushed over it go back to - never drawn on the root itself, whose bar is hidden
            .navigationTitle("Library")
            // (the Mac app, slice 2) ⌘R: the •••'s Refresh, while the Library shows; nothing on the iPhone, where the
            // pull shuffles and the ••• has it
            .refreshCommand { refresh() }
            .appSheet(isPresented: $editingOrder) {
                EditOrderSheet(saved: $savedOrder, personal: server.access.hasLibrary)
                    .macSheet()
            }
    }

    /// The Library's top over `pages`: its own row (LibraryTop - Find, the switch, the •••, the switch folded onto a row
    /// of its own under the glyphs where it doesn't fit between them, and Find's field under them while it is open),
    /// iOS's bar hidden. On the Mac over the phone's pages it draws, as it was - none over its own (`desk`).
    ///
    /// (1 Dec) On the iPhone the same row over every page, in a stack top-aligned in the root's whole height - the row,
    /// then the banner, then the pager: a stack taller than its room runs off the foot, never centred up past the top
    /// (25 Nov's "-53.5 for a centred container"; `minHeight: 0` holds the frame to its room, so no parent centres it).
    /// The stack ignores the top safe area - SwiftUI's there was the short one - so the row's place is the window's
    /// reading alone: it comes down `rowRoom` inside itself.
    @ViewBuilder
    private func top(over pages: some View, order: [LibraryPage], list: AlbumList, can: ShuffleCan,
                     shownPage: LibraryPage, macsOwn: Bool) -> some View {
        let words = order.map { (each: LibraryPage) -> String in each.title }
        if Platform.mac {
            VStack(spacing: 0) {
                if !macsOwn {
                    LibraryTop(finding: finding, findLabel: findPrompt(shownPage), openFind: { openFind() },
                               pages: words) {
                        findField(shownPage)
                    } switcher: {
                        switcher(order)
                    } more: {
                        more(albums: list, can: can)
                    }
                }
                pages
            }
            .toolbar(.hidden, for: .navigationBar)
        } else {
            VStack(spacing: 0) {
                LibraryTop(finding: finding, findLabel: findPrompt(shownPage), openFind: { openFind() }, pages: words,
                           above: rowRoom) {
                    findField(shownPage)
                } switcher: {
                    switcher(order)
                } more: {
                    more(albums: list, can: can)
                }
                pages
            }
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container, edges: .top)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// (1 Dec) How far the phone's row comes down inside itself, under the status bar and the Dynamic Island: Core's
    /// LibraryTopRoom padding of the window's last reading - its top inset less where the Library's container stands in
    /// it, so a container at -15 (25 Nov) comes down 77, not 62 - and 0 before the first reading.
    ///
    /// WHY THIS CAN'T LOOP: what is read is the root's ground (libraryGround) - a background of the root, full bleed,
    /// sized and placed by the Library's container, never by the row, nor by anything in it - and that ground's
    /// window's top inset. This padding is applied inside the row (LibraryTop's `above`), never to the ground: it moves
    /// the row's contents and the pages under them, and neither the ground nor the window. So nothing it changes is ever
    /// read back, and a reading is delivered on the main loop's next turn, only when it changed. The value flows one
    /// way: window -> reading -> padding. (tests/test_ios_palette.py's test_the_librarys_row_is_placed_by_the_window_one_way,
    /// and LibraryTopRoomTests' thePaddingNeverFeedsWhatIsRead.)
    ///
    /// Before this launch's first reading, the seed: the window's inset as this phone last gave it, the container taken
    /// as at its top (LibraryTopRoom.seed) - the window's, as last read, never the row's - so a cold open draws the row
    /// in place rather than under the island for a turn. 0 with nothing kept (the first open after an install).
    private var rowRoom: CGFloat {
        let reading = rowReading ?? LibraryTopRoom.seed(keptWindowTop: keptWindowTop)
        return CGFloat(reading.map { (reading: LibraryTopRoom.Reading) -> Double in reading.padding } ?? 0)
    }

    /// (1 Dec) The window's reading, told on (on the main loop's next turn, only when it changed, never while something
    /// is presented): kept for the row's padding, for Settings > This phone > Debug's Library Row line, and (its window
    /// inset) for the next cold open's seed.
    private func took(_ reading: LibraryTopRoom.Reading) {
        rowReading = reading
        debug.libraryRow = reading
        // kept for the next cold open's first frame (LibraryTopRoom.seed) - only a real inset
        if reading.windowTop > 0, reading.windowTop != keptWindowTop { keptWindowTop = reading.windowTop }
    }

    @ViewBuilder
    private func pageView(_ each: LibraryPage, albums: AlbumList, can: ShuffleCan, current: Bool) -> some View {
        let pulls = current && onScreen
        // (R2b) Yours | All at the end of each page's line, where it shows
        let sides = sideChoice
        switch each {
        case .albums:
            ZStack {
                AlbumsScreen(list: albums, page: AlbumsScreen.Page(typed: $findAlbums, current: current,
                                                                   pull: pull(albumsPull, on: pulls, can: can),
                                                                   sides: sides))
                    // another scope (or Downloaded) is another list: its own place in it
                    .id(albums)
            }
        case .playlists:
            PlaylistsPage(typed: $findPlaylists, current: current, pull: pull(playlistsPull, on: pulls, can: can),
                          newSheet: $newPlaylist, sides: sides)
        case .artists:
            // (R2) on All, the collection's artists
            ArtistsScreen(page: ArtistsScreen.Page(
                typed: $findArtists, current: current, pull: pull(artistsPull, on: pulls, can: can),
                scope: side.artistsScope, sides: sides))
                .id(side)
        case .songs:
            SongsScreen(page: SongsScreen.Page(
                typed: $findSongs, current: current, pull: pull(songsPull, on: pulls, can: can), sides: sides))
        }
    }

    /// (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)") A page's pull: on the iPhone, on every
    /// page of the switch, the one random album from the side shown, played in the lift that releases it (nil on iOS 17,
    /// which reads no pull). (After review - App Design's ruling, iphone-redesign.md "The random-album pull, ruled 2 Dec
    /// from its build") On the Mac, its borrowed phone pages keep the Library's Shuffle exactly as before 2 Dec: the
    /// ring, `.library`'s words, armed by what the Shuffle `can` do, the release the •••'s Shuffle - and nothing random
    /// is drawn or asked ahead there.
    private func pull(_ state: ShufflePull, on: Bool, can: ShuffleCan) -> LibraryPagePull? {
        if Platform.mac { return .shuffle(state: state, can: can, on: on, start: shuffleNow) }
        guard pullsHere else { return nil }
        return .random(LibraryPull(state: state, random: randomAlbum, on: on, start: playRandom,
                                   began: { retryRandom() }, asked: playRandomAsked))
    }

    /// (2 Dec) The Library's pages pull a random album here: the iPhone, on iOS 18.
    private var pullsHere: Bool { !Platform.mac && PullShuffling.available }

    /// (2 Dec) Where the pull's album is picked from (Core's RandomAlbumPick.from): while deadwax answers, the side
    /// shown's albums - your library on Yours (the collection's with no library of your own), the collection's on All -
    /// else the albums downloaded on this phone.
    private var randomFrom: AlbumList {
        RandomAlbumPick.from(online: reachability.online, scope: side == .all ? .store : library.scope)
    }

    /// (2 Dec) The pull's album looked at again - the Library shown (it appearing, its tab picked, the app back in front
    /// on it, a new person), or what it hangs on changed (RandomPickWatch): kept while it may still be played, else
    /// another picked and its songs asked. The side's albums as the Library holds them, or, offline, the downloaded ones
    /// with a song here to play - never the side's (Core's RandomAlbumPick.albums). (After review) ••• > Refresh looks
    /// too; `retrying`, the one try after a failed ask's wait.
    private func lookRandom(retrying: Bool = false) {
        guard pullsHere else { return }
        let from = randomFrom
        let albums = RandomAlbumPick.albums(from, side: library.albums(side == .all ? .store : library.scope)?.albums,
                                            downloaded: from == .downloaded ? downloads.downloadedAlbums : [],
                                            playable: { (id: String) -> Bool in hereToPlay(id) != nil })
        randomAlbum.look(from: from, albums: albums, playing: player.current?.track.albumId, client: server.client,
                         player: player, here: { (album: IndexAlbum) -> (Album, [Song])? in hereToPlay(album.id) },
                         again: { retryRandom(retrying: true) }, retrying: retrying)
    }

    /// (After review) The pull's album looked at again after its ask failed, or it was given up on - a pull starting,
    /// VoiceOver's Play a Random Album, or (`retrying`) the one try after a failed ask's wait (RandomAlbumModel) - only
    /// while the Library shows and the pick has failed. The band keeps saying "Finding an album…" meanwhile.
    private func retryRandom(retrying: Bool = false) {
        guard onScreenNow, randomAlbum.stalled else { return }
        lookRandom(retrying: retrying)
    }

    /// (Second review) `onScreen` as it is at the moment: the wait's `again` holds this view as it was when the pick
    /// was looked at, and its scenePhase with it - so only the navigation is read here (an object, live), and the app
    /// in the background is read by RandomAlbumModel as the wait ends (`failed`).
    private var onScreenNow: Bool {
        navigation.tab == .library && navigation.library.isEmpty
    }

    /// (2 Dec) A downloaded album's kept answer and its songs on this phone, in its order (OfflineAlbum.playable, as its
    /// page's Play takes them offline) - nil with none here.
    private func hereToPlay(_ id: String) -> (Album, [Song])? {
        guard let kept = downloads.keptAlbum(id) else { return nil }
        let songs = OfflineAlbum.playable(kept.song ?? [], here: downloads.isHere)
        return songs.isEmpty ? nil : (kept, songs)
    }

    /// Each page's own words in Find.
    private func find(_ page: LibraryPage) -> Binding<String> {
        switch page {
        case .albums: return $findAlbums
        case .playlists: return $findPlaylists
        case .artists: return $findArtists
        case .songs: return $findSongs
        }
    }

    private func findPrompt(_ page: LibraryPage) -> String {
        switch page {
        case .albums: return LibraryWords.findPlaceholder
        case .playlists: return LibrarySwitchWords.findPlaylists
        case .artists: return ArtistWords.findPlaceholder
        case .songs: return SongWords.findPlaceholder
        }
    }

    // MARK: Find (the squared look; since R2 in the look's well)

    /// Find's field under the top, for the page shown - its own words, its own prompt - and Cancel. Typing finds as it
    /// did in the bar's drawer; the keyboard's Search puts the keyboard away and leaves the words. (R2) In the look's
    /// field: its well, the accent's edge while it has the cursor, the words in the field's white, Cancel in the accent.
    private func findField(_ page: LibraryPage) -> some View {
        HStack(spacing: CGFloat(PhoneLook.topGap)) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(DWPalette.t3)
                    .accessibilityHidden(true)
                TextField(findPrompt(page), text: find(page), prompt: Text(findPrompt(page)).foregroundStyle(DWPalette.t3))
                    .textFieldStyle(.plain)
                    .font(Typeface.Look.text(.field))
                    .foregroundStyle(DWPalette.fieldText)
                    .focused($findFocused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { findFocused = false }
            }
            .padding(.horizontal, 8)
            .lookHeight(DWLook.here.fieldHeight)
            .background {
                DWWell(focused: findFocused)
            }
            .task {
                // focused once it is drawn: a focus asked before the field exists is lost
                findFocused = true
            }
            Button(action: closeFind) {
                Text(LibrarySwitchWords.cancelFind.titled)
                    .font(Typeface.Phone.text(.back))
                    .foregroundStyle(DWPalette.acc)
                    .contentShape(DWTarget(face: Rectangle()))
            }
            .buttonStyle(.plain)
        }
    }

    /// The magnifying glass: Find opened, focused, the keyboard up - or, open already, its field focused again.
    private func openFind() {
        if !finding {
            if reduceMotion {
                finding = true
            } else {
                withAnimation(.snappy) { finding = true }
            }
        }
        findFocused = true
    }

    /// Cancel: Find hidden, and every page's words cleared - a hidden Find never filters a list unseen.
    private func closeFind() {
        findFocused = false
        clearFind()
        if reduceMotion {
            finding = false
        } else {
            withAnimation(.snappy) { finding = false }
        }
    }

    private func clearFind() {
        findAlbums = ""
        findPlaylists = ""
        findArtists = ""
        findSongs = ""
    }

    /// (R2b) The row's switch (iLibrary's .seg.lg, DWSegmented large): the pages in the order kept, each an equal
    /// segment, the page shown lit. A tap moves the pager to its page - moving as the Library's swipe does, at once under
    /// Reduce Motion - and a swipe settling lights its segment. "Library pages" to VoiceOver, each page a button, the
    /// one shown selected.
    private func switcher(_ order: [LibraryPage]) -> some View {
        let shownPage = self.shownPage
        return DWSegmented(options: order, words: { (each: LibraryPage) -> String in each.title },
                           chosen: Binding(get: { shownPage }, set: { (each: LibraryPage) -> Void in chose(each) }),
                           spoken: LibrarySwitchWords.switchLabel, large: true)
    }

    /// A page's segment tapped: its page shown, the pager moved to it.
    private func chose(_ chosen: LibraryPage) {
        withAnimation(reduceMotion ? nil : .snappy) { show(chosen) }
    }

    /// (R2, James's answer 1; since R2b at the end of each page's line - LibraryLineEnd) Yours | All, with a library of
    /// your own: All shows All music's albums, artists and songs as the pages, in the •••'s All music's place. nil where
    /// it isn't shown.
    private var sideChoice: LibrarySideChoice? {
        sides ? LibrarySideChoice(side: side, choose: { (chosen: LibrarySide) -> Void in choose(chosen) }) : nil
    }

    /// A side chosen: its pages drawn (`.onChange(of: side)` keeps the page where it has it), and on All the
    /// collection's Shuffle asked ahead.
    private func choose(_ chosen: LibrarySide) {
        guard chosen != chosenSide else { return }
        chosenSide = chosen
        if chosen == .all, reachability.online { shuffles.shown(.allSongs, library.scope) }
    }

    /// The Library's ••• (Core's LibraryMenu.topSections since R2): the Shuffle; (R2b) Downloaded - or the way back to
    /// the albums while the Albums page is Downloaded - as the old ••• had them; Refresh and Edit order - the rest moved to
    /// each page's line. A circle, as the magnifying glass is (PhoneCircleStyle).
    private func more(albums: AlbumList, can: ShuffleCan) -> some View {
        let personal = server.access.hasLibrary
        let sections = LibraryMenu.topSections(shuffle: can, albumsPage: albums == .downloaded ? .downloaded : .albums,
                                               scope: library.scope)
        return Menu {
            ForEach(sections.indices, id: \.self) { (section: Int) in
                Section {
                    ForEach(sections[section].indices, id: \.self) { (index: Int) in
                        menuItem(sections[section][index], personal: personal)
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        // a circle, as the magnifying glass is: the label takes the button style as a button menu's
        .menuStyle(.button)
        .buttonStyle(PhoneCircleStyle())
        .menuIndicator(.hidden)
        .accessibilityLabel(LibrarySwitchWords.more)
        .accessibilityShowsLargeContentViewer {
            Label(LibrarySwitchWords.more, systemImage: "ellipsis")
        }
    }

    @ViewBuilder
    private func menuItem(_ item: LibraryMenuItem, personal: Bool) -> some View {
        let words = item.words(personal: personal).titled
        switch item {
        case .shuffle:
            Button(action: shuffleNow) { Label(words, systemImage: "shuffle") }
                .disabled(!item.enabled)
        case .downloaded:
            // (R2b) pushed on the tab's path, as the old •••'s Downloaded and R2's strip's were
            Button { navigation.open(.downloaded) } label: { Label(words, systemImage: DownloadWords.downloadSymbol) }
        case .albums(let scope):
            Button { navigation.open(.albums(scope)) } label: { Label(words, systemImage: "square.stack") }
        case .refresh:
            Button(action: refresh) { Label(words, systemImage: "arrow.clockwise") }
        case .editOrder:
            Button { editingOrder = true } label: { Label(words, systemImage: "line.3.horizontal") }
        }
    }

    // MARK: doing

    /// The Shuffle - the •••'s tap (and a pull's release: the iPhone's until 2 Dec, the Mac's still) - started here, in
    /// that call, nothing awaited first: the first page in hand played as a library's shuffle at the songs level (2.8) -
    /// on All (R2) the collection's, All songs' - or, while deadwax can't be reached, every song on this phone shuffled
    /// as a playlist's Shuffle is (question 22). Nothing when neither can.
    private func shuffleNow() {
        switch shuffleCan {
        case .ready:
            guard let taken = shuffles.take(shuffleOf, level: PlaylistPlay.songsLevel(player.normalization)) else { return }
            player.play(shuffled: taken)
        case .downloads:
            // the list the readiness counted; should it have emptied since (a removal), said, as the pull would
            let here = downloads.songsHere
            guard !here.isEmpty else {
                player.say(PullShuffleWords.nothingHere(Platform.device))
                return
            }
            player.play(playlist: here, at: nil, shuffle: true)
        case .gettingReady, .failed, .nothingHere, .none:
            break
        }
    }

    /// (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)") A page's pull released: the album its band
    /// showed played from its first song, in order, not shuffled - an album, as its page's Play plays it - in this call,
    /// nothing awaited first, with the songs already in hand (the pull armed only with them); and the next album picked
    /// as this one is taken, its songs asked now. Nothing when none are in hand.
    private func playRandom() {
        guard let taken = randomAlbum.take(from: randomFrom, client: server.client, player: player,
                                           here: { (album: IndexAlbum) -> (Album, [Song])? in hereToPlay(album.id) },
                                           again: { retryRandom(retrying: true) })
        else { return }
        player.play(songs: taken.songs, album: taken.album, at: 0, shuffle: false)
    }

    /// (After review - App Design's ruling) VoiceOver's Play a Random Album, on a page with the random pull: with the
    /// pick's songs in hand, what a release does - the same take and play, in this call, nothing awaited first; without,
    /// the band's line said ("Finding an album…", "No albums here to play", "Nothing on this iPhone to play") and nothing
    /// played - and a pick that failed looked at again, as a pull starting does.
    private func playRandomAsked() {
        let band = randomAlbum.band
        guard band.armable else {
            Notice.announce(RandomPullWords.line(.idle, band: band, device: Platform.device))
            retryRandom()
            return
        }
        playRandom()
    }

    /// The •••'s Refresh: the side's albums, the playlists and the artists asked now, whatever their age - and (slice
    /// 5) the Songs page's first page, once it has been shown - or, while deadwax can't be reached, whether it is back
    /// (a probe at once).
    private func refresh() {
        // (after review) the pull's album too: a pick that failed, or was given up on, is picked again
        lookRandom()
        guard reachability.online else {
            reachability.tryNow()
            return
        }
        let scope = side == .all ? AlbumScope.store : library.scope
        Task { await library.refresh(scope) }
        Task { await playlists.ask(fresh: true) }
        Task { await artists.ask() }
        if !server.access.hasLibrary || side == .all, songs.paging.query != nil { songs.refresh(findSongs) }
        shuffles.shown(shuffleOf, library.scope)
    }
}

extension LibraryView where Desk == EmptyView {
    /// The iPhone's Library, and the Mac's before R2: the pager on every page.
    init() {
        desk = nil
    }
}

/// Edit order (3.5): the pages the switch shows as rows, each with its drag handle - a List held in edit mode, no
/// deletions - kept as each move is made; the footer says the Library opens on the first. (slice 5) With a library of
/// your own, Songs isn't a page of the switch: it isn't listed, and keeps its place in the order kept.
///
/// (R18 - notes/ios.md "The panel review, R18: sheets, faces and banners (2026-11-26)") Still a List - a List in edit
/// mode is what draws the drag handles and moves a row under VoiceOver - but flat: plain, its ground the sheet's own
/// (the phone's black, the Mac's window ground) with no cell's grey, each page's name in the rows' words on the row's
/// hairline; the footer a row of its own in the small grey words (a plain List's footer would float on a material).
private struct EditOrderSheet: View {
    @Binding var saved: String
    let personal: Bool

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let order = LibraryPages.read(saved)
        NavigationStack {
            List {
                ForEach(LibraryPages.shown(order, personal: personal)) { (page: LibraryPage) in
                    Text(page.title)
                        .font(SheetLook.words)
                        .foregroundStyle(DWPalette.text)
                        .listRowBackground(SheetLook.ground)
                        .listRowSeparatorTint(SheetLook.rule)
                }
                .onMove { (from: IndexSet, to: Int) -> Void in
                    saved = LibraryPages.saved(LibraryPages.moved(order, personal: personal, from: from, to: to))
                }
                Text(LibrarySwitchWords.orderFooter)
                    .font(SheetLook.small)
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(SheetLook.ground)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(SheetLook.ground)
            .environment(\.editMode, .constant(.active))
            .navigationTitle(LibrarySwitchWords.orderTitle.titled)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(LibrarySwitchWords.done.titled) { dismiss() }
                        .escapeCloses()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(SheetLook.ground)
    }
}

/// The Navidrome gate drawn (app/NeedsNavidrome.tsx): why the Library has no albums to show, in the words Core's
/// NavidromeGate gives this reader, Try again (asks Navidrome again - also on a pull) and, for an admin, Set up
/// Navidrome - since Phase 8, slice 8 the app's own Server settings, its Connections group page in a sheet over the
/// Library (SetUpNavidromeSheet) - held and drawn by LibraryView, above the gate, so the gate giving way never takes
/// it. Saved, the Library asks Navidrome again, and the sheet goes once Navidrome
/// answers. Navidrome's own words, for whoever runs deadwax, can be selected to copy. (R18) In the look's words and
/// greys (SheetLook: the phone's sizes, the Mac's on the Mac), Try again and Set up Navidrome the look's purple
/// buttons - each across the page at the largest text sizes - and On this phone's row on its hairline.
struct NavidromeGateView: View {
    let closed: NavidromeGate.Closed
    /// Set up Navidrome pressed: LibraryView's sheet put up.
    let setUp: () -> Void

    @Environment(LibraryModel.self) private var library
    @Environment(DownloadModel.self) private var downloads
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(closed.title)
                    .font(SheetLook.title)
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ForEach(closed.lines, id: \.self) { line in
                    Text(line)
                        .font(SheetLook.words)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                if closed.tryAgain {
                    Button {
                        Task { await library.checkNavidrome() }
                    } label: {
                        if library.checkingNavidrome {
                            ProgressView()
                                .tint(DWPalette.text)
                        } else {
                            SheetButtonWords(NavidromeGate.tryAgain)
                        }
                    }
                    .buttonStyle(DWButtonStyle(kind: .pri, fills: stacked))
                    .disabled(library.checkingNavidrome)
                    .accessibilityLabel(NavidromeGate.tryAgain)
                }
                if closed.setUp {
                    Button { setUp() } label: {
                        SheetButtonWords(NavidromeGate.setUp)
                    }
                    .buttonStyle(DWButtonStyle(kind: .pri, fills: stacked))
                }
                if NavidromeGate.showsDownloaded(.closed(closed), anythingHere: downloads.anythingHere) {
                    // Navidrome down is no reason to hide what plays from this phone (5.4)
                    PlaceGroup(title: DownloadWords.onThisDevice(Platform.device)) {
                        PlaceRow(symbol: DownloadWords.downloadSymbol, label: DownloadWords.downloadedTitle,
                                 count: downloads.albumCount, route: .downloaded)
                    }
                    .padding(.top, 14)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .navigationTitle("Library")
        .libraryRootTitle()
        .pullToRefresh { await library.checkNavidrome() }
    }
}

private extension View {
    /// (slice 3b's review) The pager's scroll phase, iOS 18's: `moving` while a finger is on it or it settles, and
    /// `settled` called as it comes to rest. iOS 17 has no phase: neither is touched, and the page follows the centre
    /// at once.
    @ViewBuilder
    func pagerPhase(moving: Binding<Bool>, settled: @escaping () -> Void) -> some View {
        if #available(iOS 18.0, *) {
            onScrollPhaseChange { (_: ScrollPhase, now: ScrollPhase) -> Void in
                moving.wrappedValue = now != .idle
                if now == .idle { settled() }
            }
        } else {
            self
        }
    }

    /// (27 Nov) The root's moments before its pages - the phone's path not yet known, Navidrome being asked, its gate -
    /// drawn with their title inline: a cold start never shows a large "Library" that jumps as the pages come. (1 Dec)
    /// They keep iOS's bar, as they did before 27 Nov - no pager under it, and their content in SwiftUI's own safe area
    /// under a visible bar; the pages' root hides it. The Mac's as it was.
    func libraryRootTitle() -> some View {
        navigationBarTitleDisplayMode(Platform.mac ? .automatic : .inline)
    }
}
