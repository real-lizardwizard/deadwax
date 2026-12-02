import DeadwaxCore
import SwiftUI

/// One Albums screen (app/LibrarySection.tsx AlbumSection, D2): every album of a list - yours, the store's, or what is
/// on this phone (Downloaded, phase2-downloads.md 5.1) - in the order chosen, under its headers, as tiles or rows; Find
/// in place; the index down the edge; the New marks, and each album's download mark. What it draws is Core's: the body
/// by AlbumListBody, the order, headers, Find, count and index by Shelf.view (through LibraryModel.drawn, made once per
/// list, sort and Find), the words LibraryWords' and DownloadWords'.
///
/// Two ways it is drawn (Phase 4, slice 3b - phase4-library.md 2.8, 3.1). As the Library's Albums page (`page`), under
/// the switch: the albums alone from the top, their count and then the albums - no rows above them (James: "I like
/// just opening library to your albums") - with the switch's Find, bar and •••, and a pull that shuffles (3.5), never
/// refreshes. Pushed on the tab's path (All albums, Downloaded - AppRoute.albums, .downloaded): its own title, Find,
/// sort and layout, and pull to refresh.
///
/// A scope's list is the model's, shared by every screen of the scope and kept on disk; this screen asks for it as it
/// shows and again whenever its generation moves (an Add or a Remove, the starred count, older than a minute). A list
/// asked again swaps in where the old one was - never emptied, the scroll kept. Downloaded is never asked of deadwax: it
/// is DownloadModel's albums, its Recently added the moment each arrived; at its top, the first ask's card (question
/// 17) and Downloaded playlists. Choosing a sort or typing into Find goes back to the top. Tapping the Library tab again
/// scrolls the page shown to its top; the pushed lists are pages of the tab's own, so the tab's tap pops them with
/// whatever album is over them. Nothing here plays but the pull (the gesture rule): a tile opens its album.
///
/// While deadwax can't be reached (5.4) the Albums page is Downloaded, named at its top, with "Only downloaded albums play
/// until deadwax is back."; an album with nothing on this phone is dimmed and opens nothing, a list that couldn't be
/// asked again says nothing of it (the banner says it once for every page), and a pushed list's pull asks whether
/// deadwax is back.
struct AlbumsScreen: View {
    /// The Library's Albums page (slice 3b): what the switch hands it.
    struct Page {
        /// Find's words - the switch's field, this page's own text in it.
        let typed: Binding<String>
        /// The page the switch shows: the tab's tap scrolls it to its top.
        let current: Bool
        /// It pulls to shuffle: the page shown, on screen.
        let pulls: Bool
        let pull: ShufflePull
        let shuffle: ShuffleCan
        /// The shuffle, started in the lift that releases the pull.
        let start: () -> Void
        /// (R2b) Yours | All at the end of its line, where it shows.
        var sides: LibrarySideChoice? = nil
    }

    let list: AlbumList
    /// nil: a screen pushed on the tab's path.
    let page: Page?

    /// A scope's albums, pushed (All music's All albums, the way back to your albums).
    init(scope: AlbumScope) {
        self.init(list: .scope(scope))
    }

    init(list: AlbumList, page: Page? = nil) {
        self.list = list
        self.page = page
    }

    @Environment(LibraryModel.self) private var library
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability
    /// (Pins in the apps, 27 Nov) The person's pins - the Pinned part at the top of the phone's Albums page.
    @Environment(PinsModel.self) private var pins
    @Environment(PlayerModel.self) private var player
    @Environment(\.scenePhase) private var scenePhase
    /// What is typed into a pushed screen's Find - the screen's own: leaving it clears it.
    @State private var ownTyped = ""
    /// On screen (not covered by a page pushed over it).
    @State private var shown = false
    /// The list's momentum, stopped by the index before it jumps (notes/ios.md "The letter bar beats momentum").
    @State private var momentum = MomentumStop()

    /// The tiles' gap, and the screen's side margins.
    private static let gap: CGFloat = 14
    private static let edge: CGFloat = 16

    /// The grid's columns: two on the iPhone; (the Mac app, slice 3) in the desktop frame as many as fit, none
    /// narrower than MacFrame.tileMin (150, the web's --app-desk-tile-min).
    private static var columns: [GridItem] {
        if Platform.mac {
            return [GridItem(.adaptive(minimum: CGFloat(MacFrame.tileMin)), spacing: gap, alignment: .top)]
        }
        return [GridItem(.flexible(), spacing: gap, alignment: .top), GridItem(.flexible(), spacing: gap, alignment: .top)]
    }

    /// What the screen's ask is keyed on: a new person or a new generation is a new look.
    private struct LoadKey: Equatable {
        let person: Int
        let generation: Int
    }

    /// The scope asked of deadwax - nil for Downloaded.
    private var scope: AlbumScope? {
        if case .scope(let scope) = list { return scope }
        return nil
    }

    /// Find's words: the switch's for the page, the screen's own pushed.
    private var typed: String { page?.typed.wrappedValue ?? ownTyped }

    /// Showing: on screen, and - as a page - the one the switch shows.
    private var showing: Bool { shown && (page?.current ?? true) }

    /// (Pins) The page draws a Pinned part: the phone's Library Albums page of a scope - Yours or All - never a pushed
    /// list, Downloaded, or the Mac (whose pins are the sidebar's).
    private var pinsHere: Bool { page != nil && !Platform.mac && scope != nil }

    var body: some View {
        let personal = server.access.hasLibrary
        Group {
            if let page {
                shelf(personal: personal, page: page)
            } else {
                shelf(personal: personal, page: nil)
                    .navigationTitle(title(personal: personal).titled)
                    // large, as it was: pushed over the Library's root, whose bar (27 Nov) is inline, `.automatic`
                    // would take the root's
                    .navigationBarTitleDisplayMode(Platform.mac ? .automatic : .large)
                    .searchable(text: $ownTyped, placement: .navigationBarDrawer(displayMode: .always),
                                prompt: Text(LibraryWords.findPlaceholder))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .toolbar {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            LibrarySortMenu()
                            LibraryLayoutSwitch()
                        }
                    }
                    .pullToRefresh { await pulled() }
            }
        }
        .task(id: LoadKey(person: server.person, generation: scope.map { library.generations[$0] ?? 0 } ?? 0)) {
            guard let scope else { return }
            await library.load(scope)
        }
        // a ring moves only while it shows: the root stays in the tab's stack under its pages
        .task(id: showing) {
            guard showing else { return }
            await downloads.followProgress()
        }
        .onAppear {
            shown = true
            if let scope, reachability.online { library.refreshIfOld(scope) }
        }
        .onDisappear { shown = false }
        // (Pins) asked afresh each time the page shows: the server checks each album as it answers
        .task(id: PinsPageAsk(person: server.person, online: reachability.online, showing: showing)) {
            guard pinsHere, showing else { return }
            pins.ask(fresh: true, online: reachability.online)
        }
        .onChange(of: scenePhase) { _, phase in
            // (Pins) the app back in front is the page shown again (as Artists asks its own list): asked afresh, so a
            // pin made on another device meanwhile is here
            guard phase == .active, pinsHere, showing, reachability.online else { return }
            pins.ask(fresh: true, online: reachability.online)
        }
    }

    @ViewBuilder
    private func shelf(personal: Bool, page: Page?) -> some View {
        let online = reachability.online
        let drawn = self.drawn
        let failure = scope.flatMap { library.failures[$0] }
        let finding = Find.finding(typed)
        let entries = drawn?.view.index ?? []
        let years = ShelfIndex.kind(library.sort) == .decades

        VStack(spacing: 0) {
            // (R2) the page's meta line - since R2b under the Library's one row: the count, the sort, Grid and List,
            // Yours | All
            if page != nil {
                meta(drawn)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: LibraryLook.tilesTop) {
                        Color.clear
                            .frame(height: 0)
                            .id(ShelfAnchor.top)
                            .overlay(alignment: .bottom) {
                                // the pull's graphic, in the room the pull opens above the first row (3.5)
                                if let page {
                                    PullShuffleGraphic(state: page.pull, can: page.shuffle)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        // Downloaded's own top (slice 3: its downloaded playlists; 3b: the first ask's card)
                        if list == .downloaded && !finding {
                            downloadedTop(page: page, online: online)
                        }
                        // a pushed list's count, in its flow - a page's is its meta line's
                        if page == nil, let drawn, !drawn.view.countText.isEmpty,
                           !(list == .downloaded && drawn.albums.isEmpty) {
                            Text(drawn.view.countText)
                                .font(Typeface.footnote)
                                .foregroundStyle(DWPalette.t3)
                        }
                        if online, drawn != nil, let failure, let scope {
                            RefreshProblemNote(failure: failure) { Task { await library.load(scope) } }
                        }
                        if drawn?.truncated == true {
                            Text(LibraryWords.truncated)
                                .font(Typeface.footnote)
                                .foregroundStyle(DWPalette.t3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        content(drawn, failure: failure, personal: personal, online: online)
                    }
                    .stopsMomentum(momentum)
                    .padding(.leading, Self.edge)
                    .padding(.trailing, entries.isEmpty ? Self.edge : ShelfIndexStrip.width(years: years) + 4)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(entries.isEmpty ? .automatic : .hidden)
                .pullsToShuffle(page.map { (page: Page) -> PullShuffling in
                    PullShuffling(state: page.pull, can: page.shuffle, on: page.pulls, start: page.start)
                })
                .overlay(alignment: .trailing) {
                    if !entries.isEmpty {
                        ShelfIndexStrip(entries: entries, years: years, momentum: momentum) { group in
                            jump(proxy, to: .group(group))
                        }
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    }
                }
                .onChange(of: typed) { _, _ in jump(proxy, to: .top) }
                .onChange(of: library.sort) { _, _ in jump(proxy, to: .top) }
                .onChange(of: navigation.libraryScrollToTop) { _, _ in
                    // the Library tab tapped at its root: the page shown goes to its top
                    guard shown, page?.current == true else { return }
                    jump(proxy, to: .top, animated: true)
                }
            }
        }
    }

    /// (R2) The page's meta line (iLibrary's .meta): the count - "140 albums", "12 of 140 albums" while Find finds - the
    /// sort, a purple link opening its menu (out of the •••, where slice 4 had put it), and at its end (R2b) Grid and
    /// List as two bare glyphs, then Yours | All where it shows (LibraryLineEnd). The layout is LibraryModel's, kept per
    /// device as it always was. Short of room, the count gives way first ("140 · Recently added" - PhoneMeta).
    private func meta(_ drawn: DrawnShelf?) -> some View {
        @Bindable var library = library
        let count = drawn.map { (drawn: DrawnShelf) -> String in
            list == .downloaded && drawn.albums.isEmpty ? "" : drawn.view.countText
        } ?? ""
        return PhoneMeta(count: count) {
            Menu {
                Picker(LibraryWords.sortLabel, selection: $library.sort) {
                    ForEach(AlbumSort.allCases, id: \.self) { (sort: AlbumSort) in
                        Text(sort.label.titled).tag(sort)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                PhoneMetaLink(words: library.sort.label)
            }
            .menuIndicator(.hidden)
            .accessibilityLabel(LibraryWords.sortLabel)
            .accessibilityValue(library.sort.label)
        } trailing: {
            LibraryLineEnd(page: .albums, sides: page?.sides)
        }
    }

    /// The list drawn: a scope's from the model's kept list, Downloaded from the albums on this phone.
    private var drawn: DrawnShelf? {
        switch list {
        case .scope(let scope): return library.drawn(scope, typed: typed)
        case .downloaded: return library.drawnDownloaded(downloads.downloadedAlbums, typed: typed)
        }
    }

    private func title(personal: Bool) -> String {
        switch list {
        case .scope(let scope): return LibraryWords.title(scope, personal: personal)
        case .downloaded: return DownloadWords.downloadedTitle
        }
    }

    /// A pushed list's pull: asked again now - or, while deadwax can't be reached, whether it is back (a probe at once).
    private func pulled() async {
        guard reachability.online else {
            reachability.tryNow()
            return
        }
        guard let scope else { return }
        await library.refresh(scope)
    }

    // MARK: Downloaded's top (5.2, 5.4; slice 3b)

    @ViewBuilder
    private func downloadedTop(page: Page?, online: Bool) -> some View {
        // the playlists its screen lists (the shelf: those whose answer can be read), never an unreadable row's
        let downloadedPlaylists = PlaylistDownloads.shelf(downloads.playlists.kept).count
        let offlinePage = page != nil && !online
        VStack(alignment: .leading, spacing: 0) {
            if page != nil {
                // the Albums page while deadwax can't be reached is Downloaded: named here, the switch holding the bar
                Text(DownloadWords.downloadedTitle.titled)
                    .font(Typeface.title2.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 6)
            }
            // the first ask (phase3-autodownload.md 3.2; question 17): no longer over the albums - here, once deadwax
            // answered with albums of the Library's to download
            if online, library.albums(library.scope)?.albums.isEmpty == false {
                FirstAskCard()
            }
            // (slice 3) the playlists downloaded to this phone, under Downloaded
            if downloadedPlaylists > 0 {
                PlaceRow(symbol: "music.note.list", label: PlaylistDownloadWords.place,
                         count: downloadedPlaylists, counted: PlaylistDownloadWords.count,
                         route: .downloadedPlaylists, divider: !offlinePage)
            }
            if offlinePage {
                Text(DownloadWords.onlyDownloadedPlay)
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 10)
                Divider()
            }
        }
    }

    // MARK: the body (AlbumListBody)

    @ViewBuilder
    private func content(_ drawn: DrawnShelf?, failure: APIFailure?, personal: Bool, online: Bool) -> some View {
        if list == .downloaded, drawn?.albums.isEmpty != false {
            // (slice 3) an empty playlist downloaded has no album: its row above says what is here
            if downloads.playlists.kept.isEmpty { NothingDownloadedNote() }
        } else {
            let listState = AlbumListBody.of(scope ?? .store, list: drawn?.albums, failed: failure != nil,
                                             found: drawn?.view.found.count ?? 0, typed: typed)
            // (Pins) the Pinned part above the list - and above an empty one, Yours and All alike (PinShelf.drawnAbove)
            // - as an optional sibling before it, never a branch around it: the list stays where it is in the page as
            // the part comes or goes, only its top moving. Nothing of it with nothing pinned or words in Find.
            let pinned = pinsHere && PinShelf.drawnAbove(listState)
                ? PinShelf.albums(pins.pins, in: drawn?.albums ?? [], finding: Find.finding(typed)) : []
            VStack(alignment: .leading, spacing: 0) {
                if !pinned.isEmpty {
                    LibraryPinnedPart(kind: .album, shown: pinned.map(\.pin), personal: personal, online: online) {
                        pinnedAlbums(pinned, personal: personal, online: online)
                    }
                }
                listBody(listState, drawn: drawn, failure: failure, personal: personal, online: online)
                    .padding(.top, pinned.isEmpty ? 0 : PinnedLook.shelfTop)
            }
        }
    }

    /// The page's body under any Pinned part (AlbumListBody): a spinner, a failure and Try again, an empty library or
    /// list, Find's nothing, or the albums - each in one place whatever is above it.
    @ViewBuilder
    private func listBody(_ listState: AlbumListBody, drawn: DrawnShelf?, failure: APIFailure?, personal: Bool,
                          online: Bool) -> some View {
        switch listState {
        case .loading:
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, 48)
                .accessibilityLabel(LibraryWords.loading)
        case .failed:
            VStack(alignment: .leading, spacing: 10) {
                if let failure { ErrorNote(failure, retry: true) }
                Button(LibraryWords.tryAgain.titled) {
                    if online, let scope { Task { await library.load(scope) } } else { reachability.tryNow() }
                }
                .disabled(reachability.probing)
            }
            .padding(.top, 8)
        case .emptyLibrary:
            EmptyLibraryNote()
        case .noAlbums:
            ShelfNote(LibraryWords.noAlbums)
        case .noMatch(let words):
            ShelfNote(words)
        case .albums:
            if let drawn {
                albums(drawn, personal: personal, online: online)
            }
        }
    }

    @ViewBuilder
    private func albums(_ drawn: DrawnShelf, personal: Bool, online: Bool) -> some View {
        let marks = library.marks
        let lines = list == .downloaded
        switch library.layout {
        case .grid:
            LazyVGrid(columns: Self.columns, alignment: .leading, spacing: LibraryLook.tileRowGap) {
                ForEach(drawn.groups) { group in
                    Section {
                        ForEach(group.albums) { album in
                            let download = downloads.album(id: album.id)
                            LibraryTile(album: album, isNew: personal && marks.isNew(album), download: download,
                                        line: lines ? line(album, download) : nil,
                                        dimmed: !online && !download.hasSongsHere) { open(album) }
                        }
                    } header: {
                        Group {
                            header(group)
                        }
                        .font(Typeface.footnote)
                    }
                }
            }
        case .list:
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(drawn.groups) { group in
                    Section {
                        ForEach(group.albums) { album in
                            let download = downloads.album(id: album.id)
                            LibraryRow(album: album, isNew: personal && marks.isNew(album), download: download,
                                       line: lines ? line(album, download) : nil,
                                       dimmed: !online && !download.hasSongsHere) { open(album) }
                        }
                    } header: {
                        Group {
                            header(group)
                        }
                        .font(Typeface.footnote)
                    }
                }
            }
        }
    }

    /// (Pins) The pinned albums, drawn as the list is - tiles in Grid, rows in List - in the person's order: the list's
    /// own album where it has it, else the pin's kept card (a gone one's line saying why).
    @ViewBuilder
    private func pinnedAlbums(_ pinned: [PinShelf.PinnedAlbum], personal: Bool, online: Bool) -> some View {
        let marks = library.marks
        switch library.layout {
        case .grid:
            LazyVGrid(columns: Self.columns, alignment: .leading, spacing: LibraryLook.tileRowGap) {
                ForEach(pinned) { (one: PinShelf.PinnedAlbum) in
                    let album = one.drawn(personal: personal)
                    let download = downloads.album(id: album.id)
                    LibraryTile(album: album, isNew: one.listed && personal && marks.isNew(album), download: download,
                                dimmed: one.opens && !online && !download.hasSongsHere) {
                        openPinned(one, personal: personal)
                    }
                    .opacity(one.opens ? 1 : DWPalette.off)
                }
            }
        case .list:
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(pinned) { (one: PinShelf.PinnedAlbum) in
                    let album = one.drawn(personal: personal)
                    let download = downloads.album(id: album.id)
                    LibraryRow(album: album, isNew: one.listed && personal && marks.isNew(album), download: download,
                               dimmed: one.opens && !online && !download.hasSongsHere) {
                        openPinned(one, personal: personal)
                    }
                    .opacity(one.opens ? 1 : DWPalette.off)
                }
            }
        }
    }

    /// A pinned album's tap: its page, as a tile's - or, for one that won't open (gone, its folder missing, not in
    /// Navidrome yet), why, in a listener's words in the app's notice.
    private func openPinned(_ one: PinShelf.PinnedAlbum, personal: Bool) {
        guard one.opens else {
            player.say(PinWords.wontOpen(one.pin, personal: personal))
            return
        }
        if one.listed {
            open(one.album)
        } else {
            navigation.open(.album(AlbumRoute(one.drawn(personal: personal))))
        }
    }

    /// Downloaded's third line (5.1): "12 songs", "3 of 12 songs", "Downloading", "Waiting", "Didn't download".
    private func line(_ album: IndexAlbum, _ download: AlbumDownload) -> String {
        let count = album.songCount ?? downloads.songIDs(album: album.id)?.count ?? 0
        return DownloadWords.tileLine(download, songCount: count) ?? ""
    }

    /// A group's header, in the flow (never pinned: Shelf.tsx) - what the index scrolls to.
    @ViewBuilder
    private func header(_ group: DrawnGroup) -> some View {
        if let label = group.label {
            LibraryHeader(label: label)
                .id(ShelfAnchor.group(group.id))
        }
    }

    // MARK: doing

    /// A tile's tap: its album's page, the New mark gone (MyLibraryState.opened - deadwax told).
    private func open(_ album: IndexAlbum) {
        library.opened(album)
        navigation.open(.album(AlbumRoute(album)))
    }

    private func jump(_ proxy: ScrollViewProxy, to anchor: ShelfAnchor, animated: Bool = false) {
        if animated {
            withAnimation { proxy.scrollTo(anchor, anchor: .top) }
        } else {
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { proxy.scrollTo(anchor, anchor: .top) }
        }
    }
}

/// What a screen scrolls to: its top, or a group's header by its place among the groups.
enum ShelfAnchor: Hashable {
    case top
    case group(Int)
}

/// The Albums screens' order (ALBUM_SORTS, the web's labels), one choice for both scopes, saved per device.
struct LibrarySortMenu: View {
    @Environment(LibraryModel.self) private var library

    var body: some View {
        @Bindable var library = library
        Menu {
            Picker(LibraryWords.sortLabel, selection: $library.sort) {
                ForEach(AlbumSort.allCases, id: \.self) { sort in
                    Text(sort.label.titled).tag(sort)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label(LibraryWords.sortLabel.titled, systemImage: "arrow.up.arrow.down")
        }
        .accessibilityLabel(LibraryWords.sortLabel)
        .accessibilityValue(library.sort.label)
    }
}

/// Tiles or rows, per device (the phone's own: the web has only tiles).
struct LibraryLayoutSwitch: View {
    @Environment(LibraryModel.self) private var library

    var body: some View {
        Button {
            library.layout = library.layout == .grid ? .list : .grid
        } label: {
            Label(library.layout.switchLabel.titled, systemImage: library.layout.switchSymbol)
        }
    }
}

/// The first ask (phase3-autodownload.md 3.2, open question 1): a card at the top of the Library's Downloaded (Phase 4,
/// slice 3b, question 17 - it was over the root's albums until the switch), once per phone, not a dialog at launch - the
/// app opens to music. Its title, its line with the storage limit, Turn On (the
/// accent) and Not Now; either answer puts it away for good (AutoDownload.askedKey). Not shown while downloads can't be
/// used, or with the switch already on. The setting is in You > Downloads either way.
///
/// (R1c's review - notes/ios.md "The redesign, slice R1c: the phone is flat (2026-11-25)") On the phone no face: a card
/// of the page's (PhoneCard - 14 above and below, a hairline under it), Turn On the purple and Not Now a flat button's
/// words in the accent. (R18 - notes/ios.md "The panel review, R18: sheets, faces and banners (2026-11-26)") On the Mac's
/// Downloaded page, which borrows it, a box (dw.css's `.box`: the raised ground, the line's edge, a box's corners - not
/// the old toggled fill), its words in the Mac's sizes, Turn On the Mac's purple `.btn.pri` and Not Now its `.btn` - the
/// look's buttons on both devices, PrimaryFace and SecondaryPill gone.
struct FirstAskCard: View {
    /// (R9's review) Room round the card on the Mac - its Downloaded page's sides - drawn only with the card.
    var macRoom = EdgeInsets()

    @Environment(DownloadModel.self) private var downloads
    @AppStorage(AutoDownload.askedKey) private var asked = false

    var body: some View {
        if !asked, downloads.isOpen, !downloads.follower.on {
            if Platform.mac {
                ask
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DWPalette.card, in: DWCorners.boxShape)
                    .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
                    .accessibilityElement(children: .contain)
                    .padding(.bottom, 12)
                    .padding(macRoom)
            } else {
                PhoneCard {
                    ask
                }
                .accessibilityElement(children: .contain)
                .padding(.bottom, 12)
            }
        }
    }

    /// The ask itself: its title, its line, its two buttons - side by side where they fit, one over the other (each
    /// across the card, its words up to three lines) at the largest text sizes.
    private var ask: some View {
        let scope = downloads.libraryScope
        return VStack(alignment: .leading, spacing: 10) {
            Text(AutoDownloadWords.askTitle(scope, device: Platform.device))
                .font(SheetLook.title)
                .foregroundStyle(DWPalette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(AutoDownloadWords.askLine(scope, limit: downloads.storageLimit, device: Platform.device))
                .font(SheetLook.small)
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
            SheetButtons { (stacked: Bool) in
                buttons(stacked)
            }
        }
    }

    @ViewBuilder
    private func buttons(_ stacked: Bool) -> some View {
        Button {
            asked = true
            downloads.follower.on = true
        } label: {
            SheetButtonWords(AutoDownloadWords.turnOn)
        }
        .buttonStyle(DWButtonStyle(kind: .pri, fills: stacked))
        // (R1c's review) a flat button on the phone: its words in the accent, no face - (R18) the Mac's `.btn`
        Button { asked = true } label: {
            SheetButtonWords(AutoDownloadWords.notNow)
        }
        .buttonStyle(DWButtonStyle(fills: stacked))
    }
}

/// One group of places (app/LibraryHome.tsx's groups): a header and its rows - since slice 3b only the Navidrome gate's
/// On this phone, the switch and its ••• holding the rest. (R18) The header a group's legend (SheetLook's: the phone's
/// `.dw.ph .group > .legend`, the Mac's `.navh`), the rows on their hairlines.
struct PlaceGroup<Rows: View>: View {
    let title: String
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.titled)
                .font(SheetLook.legend)
                .foregroundStyle(SheetLook.legendColour)
                .accessibilityAddTraits(.isHeader)
            rows()
        }
    }
}

/// A place's row: the accent mark, its name, a count (albums, quiet), the chevron and the hairline - a page pushed on
/// the tab's path (AppRoute), so the tab's tap pops it like any page. (R18) A row of the look's (SheetLook's words and
/// its least height: the phone's 48, growing with the text; the Mac's 30) on the row's hairline, not the system's
/// Divider.
struct PlaceRow: View {
    let symbol: String
    let label: String
    var count: Int?
    /// The count, spoken - albums, unless the place holds something else (slice 3's playlists).
    var counted: (Int) -> String = { (n: Int) -> String in Find.countText(n, one: "album", many: "albums") }
    let route: AppRoute
    var divider = true

    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .foregroundStyle(DWPalette.acc)
                    .accessibilityHidden(true)
                Text(label.titled)
                    .foregroundStyle(DWPalette.text)
                Spacer(minLength: 8)
                if let count {
                    Text("\(count)")
                        .foregroundStyle(DWPalette.t2)
                        .accessibilityHidden(true)
                }
                Image(systemName: "chevron.right")
                    .font(Typeface.symbol(.footnote).weight(.semibold))
                    .foregroundStyle(DWPalette.t3)
                    .accessibilityHidden(true)
            }
            .font(SheetLook.words)
            .frame(maxWidth: .infinity, minHeight: SheetLook.rowHeight)
            .overlay(alignment: .bottom) {
                if divider { DWRule(colour: SheetLook.rule) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(count.map(counted) ?? "")
    }
}

/// Downloaded with nothing on it (5.1): what is empty and how to fill it, left aligned in the list's flow under the
/// title, as Your albums' empty note is.
private struct NothingDownloadedNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(DownloadWords.nothingYet)
            Text(DownloadWords.nothingYetHow)
                .foregroundStyle(Palette.quiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 8)
    }
}

/// The way to the store's albums - All music's row, and an empty library's See All music: the store's Albums screen
/// pushed on the tab's path (AppRoute.albums), so the tab's tap pops it like any page.
private struct StoreAlbumsLink<Content: View>: View {
    @ViewBuilder let label: () -> Content

    var body: some View {
        NavigationLink(value: AppRoute.albums(.store)) {
            label()
        }
    }
}

/// Your library empty (EmptyLibrary): what is empty - `lead`, your albums' or (slice 4) your artists' - how to fill it,
/// and See All music. (R1c's review) On the phone See All music is a flat button's words in the accent, no face (it was
/// the system's bordered grey). (R18 - notes/ios.md "The panel review, R18: sheets, faces and banners (2026-11-26)") On
/// the Mac, should it ever be drawn there, the Mac's `.btn` - the look's button on both devices, the system's bordered
/// one gone - and the words in the look's sizes and greys.
struct EmptyLibraryNote: View {
    var lead = LibraryWords.emptyLibrary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lead)
                .font(SheetLook.words)
                .foregroundStyle(DWPalette.text)
            Text(LibraryWords.emptyLibraryHow)
                .font(SheetLook.small)
                .foregroundStyle(DWPalette.t2)
            StoreAlbumsLink {
                Text(LibraryWords.seeAllMusic.titled)
            }
            .buttonStyle(DWButtonStyle())
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 8)
    }
}

/// A list that couldn't be asked again, drawn as it was (COULDNT_REFRESH), with the error and Try again. (R1c - notes/ios.md
/// "The redesign, slice R1c: the phone is flat (2026-11-25)") On the phone a card with no face (PhoneCard: 14 above and
/// below, a hairline under it); on the Mac's Downloaded and Songs pages, which borrow it, R2's card as it was.
struct RefreshProblemNote: View {
    let failure: any Error
    let retry: () -> Void

    var body: some View {
        if Platform.mac {
            words
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DWPalette.macCardFace, in: DWCorners.boxShape)
        } else {
            PhoneCard {
                words
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LibraryWords.couldntRefresh)
                .font(Typeface.callout.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
            ErrorNote(failure, retry: true)
            Button(LibraryWords.tryAgain.titled, action: retry)
        }
    }
}

/// One line in place of the albums or the artists ("No albums yet.", "No artists match “…”.").
struct ShelfNote: View {
    let words: String

    init(_ words: String) {
        self.words = words
    }

    var body: some View {
        Text(words)
            .foregroundStyle(Palette.quiet)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
    }
}
