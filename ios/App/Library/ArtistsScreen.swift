import DeadwaxCore
import SwiftUI

/// One Artists screen (Phase 4, slice 4 - phase4-library.md 2.6, 3.1; the web's LibrarySection.tsx ArtistSection): every
/// artist of a list - Your artists (with a library of your own: the artists of your albums, counting yours), All artists
/// (the collection's), or Artists without a library of your own - in the order chosen (Name, Most albums), under Name's
/// letters, Find in place, the index down the edge for a long list. A row is the artist's round picture, their name and
/// how many albums of theirs ("2 albums in the collection" on All artists with a library of your own, the count alone
/// inside your own list), and opens their page - nothing here plays but the pull. Rows, as the web's (its Shelf's
/// `list`): the Albums page's tiles or rows is the albums'. Every rule and word is Core's (ArtistShelf, YourArtists,
/// ArtistWords, Find); ArtistsModel makes what is drawn once per list, order and Find.
///
/// Two ways it is drawn, as AlbumsScreen is. As the Library's Artists page (`page`), under the switch: the person's scope
/// (Your artists, or Artists), the switch's Find, bar and ••• (the order is the •••'s, question 26), and a pull that
/// shuffled (3.5) and since 2 Dec plays a random album on the iPhone (RandomPullBandView; the Mac's still shuffles), never refreshes. Pushed on the tab's path (All music's All artists, AppRoute.artists): its own title,
/// Find and order, and pull to refresh.
///
/// The list is asked as the screen shows and each time it shows again (the page the switch shows, the app back in front
/// on it, a page over it gone) - as the web's - and Your artists' albums with it (LibraryModel's, kept and shared); drawn
/// meanwhile from what is in hand. A failure with a list in hand leaves the list and says so at the top; with none,
/// why, and Try again - Your artists' albums failing among them (ArtistsWaiting). Choosing an order or typing into Find goes back to the top; tapping the Library tab again scrolls
/// the page shown to its top.
///
/// While deadwax can't be reached (3.1's rule) nothing is asked: the list in hand draws, an artist with nothing on this
/// phone dimmed (it opens nothing); with no list in hand, the artists of the albums on this phone stand in, under
/// ArtistWords.offlineList. A pushed list's pull asks whether deadwax is back.
struct ArtistsScreen: View {
    /// The Library's Artists page: what the switch hands it.
    struct Page {
        /// Find's words - the switch's field, this page's own text in it.
        let typed: Binding<String>
        /// The page the switch shows.
        let current: Bool
        /// (2 Dec) Its pull: a random album - the Mac's borrowed page keeping the Library's Shuffle (after review);
        /// nil on iOS 17.
        let pull: LibraryPagePull?
        /// (R2) The top's All: the collection's artists, in the page's place - nil for the person's scope.
        var scope: AlbumScope?
        /// (R2b) Yours | All at the end of its line, where it shows.
        var sides: LibrarySideChoice? = nil
    }

    /// The list's scope pushed; nil for the Library's page, whose scope is the person's (LibraryModel.scope).
    let scope: AlbumScope?
    let page: Page?

    /// An artists list pushed (All music's All artists).
    init(scope: AlbumScope) {
        self.scope = scope
        page = nil
    }

    /// The Library's Artists page.
    init(page: Page) {
        scope = nil
        self.page = page
    }

    @Environment(ArtistsModel.self) private var artists
    @Environment(LibraryModel.self) private var library
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability
    @Environment(\.scenePhase) private var scenePhase
    /// (Pins in the apps, 27 Nov) The person's pins - the Pinned part at the top of the phone's Artists page.
    @Environment(PinsModel.self) private var pins
    @Environment(PlayerModel.self) private var player
    /// What is typed into a pushed screen's Find - the screen's own: leaving it clears it.
    @State private var ownTyped = ""
    /// On screen (not covered by a page pushed over it).
    @State private var shown = false
    /// The list's momentum, stopped by the index before it jumps (notes/ios.md "The letter bar beats momentum").
    @State private var momentum = MomentumStop()
    /// (R2) Each artist's totals over the scope's album index, made once per answer (ArtistTotals) - the rows' songs.
    @State private var totals: [String: ArtistTotal] = [:]

    private static let edge: CGFloat = 16

    /// What the screen's ask is keyed on: a new person, deadwax back, the page shown again, your albums' generation.
    private struct AskKey: Equatable {
        let person: Int
        let online: Bool
        let current: Bool
        let generation: Int
    }

    private var shownScope: AlbumScope { scope ?? page?.scope ?? library.scope }
    /// The list is Your artists: a library of your own, and its scope.
    private var yours: Bool { server.access.hasLibrary && shownScope == .yours }
    private var typed: String { page?.typed.wrappedValue ?? ownTyped }
    private var current: Bool { page?.current ?? true }
    /// (Pins) The page draws a Pinned part: the phone's Library Artists page - Yours or All - never a pushed list or the
    /// Mac (whose pins are the sidebar's).
    private var pinsHere: Bool { page != nil && !Platform.mac }

    var body: some View {
        let personal = server.access.hasLibrary
        Group {
            if let page {
                shelf(personal: personal, page: page)
            } else {
                shelf(personal: personal, page: nil)
                    .navigationTitle(ArtistWords.title(shownScope, personal: personal).titled)
                    // large, as it was: pushed over the Library's root, whose bar (27 Nov) is inline, `.automatic`
                    // would take the root's
                    .navigationBarTitleDisplayMode(Platform.mac ? .automatic : .large)
                    .searchable(text: $ownTyped, placement: .navigationBarDrawer(displayMode: .always),
                                prompt: Text(ArtistWords.findPlaceholder))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            ArtistOrderMenu()
                        }
                    }
                    .pullToRefresh { await pulled() }
            }
        }
        .task(id: AskKey(person: server.person, online: reachability.online, current: current,
                         generation: yours ? library.generations[.yours] ?? 0 : 0)) {
            // shown (and shown again): asked - (Speed A) the artists only once the list in hand is over a minute old;
            // nothing while deadwax can't be reached
            guard reachability.online, current else { return }
            await ask(fresh: false)
        }
        .onChange(of: scenePhase) { _, phase in
            // the app back in front is the screen shown again (the web's): asked, by the same rule
            guard phase == .active, shown, current, reachability.online else { return }
            Task { await ask(fresh: false) }
            // (Pins) and the pins afresh, as the page shown again asks them
            if pinsHere { pins.ask(fresh: true, online: reachability.online) }
        }
        .onAppear {
            shown = true
            if yours, reachability.online { library.refreshIfOld(.yours) }
        }
        .onDisappear { shown = false }
        // (Pins) asked afresh each time the page shows, as the Albums page asks
        .task(id: PinsPageAsk(person: server.person, online: reachability.online, showing: shown && current)) {
            guard pinsHere, shown, current else { return }
            pins.ask(fresh: true, online: reachability.online)
        }
        .task(id: ArtistTotalsKey(scope: shownScope, serial: library.shelves[shownScope]?.serial)) {
            // (R2) the rows' songs: the scope's album index summed once per answer, never in the body
            totals = ArtistTotals.of(library.albums(shownScope)?.albums ?? [])
        }
    }

    /// The artists asked - and, for Your artists, your albums with them (the web's Promise.all of the two). (Speed A,
    /// fix 4) As the screen shows, the artists only when the list in hand is over a minute old or a write was told of
    /// since it was asked (ArtistsModel.askIfOld); `fresh`, a pull, at once.
    private func ask(fresh: Bool) async {
        let artists = self.artists
        let writes = KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library).writes
        guard yours else {
            if fresh { await artists.ask() } else { await artists.askIfOld(writes: writes) }
            return
        }
        let library = self.library
        await withTaskGroup(of: Void.self) { group in
            group.addTask { if fresh { await artists.ask() } else { await artists.askIfOld(writes: writes) } }
            group.addTask { await library.load(.yours) }
        }
    }

    /// A pushed list's pull: asked again now - or, while deadwax can't be reached, whether it is back.
    private func pulled() async {
        guard reachability.online else {
            reachability.tryNow()
            return
        }
        await ask(fresh: true)
    }

    /// The list drawn: Your artists or the collection's, from what is in hand - or, offline with none, the artists of
    /// the albums on this phone.
    private func drawn(online: Bool) -> DrawnArtists? {
        if artists.list != nil {
            if !yours { return artists.drawnAll(typed: typed) }
            if let mine = artists.drawnYours(library.shelves[.yours], typed: typed) { return mine }
        }
        return online ? nil : artists.drawnHere(downloads.downloadedAlbums, typed: typed)
    }

    /// The artists with something of theirs on this phone (an album naming them as album artist with a song here) -
    /// read only while deadwax can't be reached, so a download coming in doesn't redraw the list online.
    private func artistsHere() -> Set<String> {
        var here = Set<String>()
        for album in downloads.downloadedAlbums {
            guard let id = album.artistId, downloads.album(id: album.id).hasSongsHere else { continue }
            here.insert(id)
        }
        return here
    }

    @ViewBuilder
    private func shelf(personal: Bool, page: Page?) -> some View {
        let online = reachability.online
        let drawn = self.drawn(online: online)
        let entries = drawn?.view.index ?? []

        VStack(spacing: 0) {
            // (R2) the page's meta line - since R2b under the Library's one row: the count, the order, Yours | All
            if page != nil {
                meta(drawn)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        Color.clear
                            .frame(height: 0)
                            .id(ShelfAnchor.top)
                            .overlay(alignment: .bottom) {
                                // (2 Dec) the pull's band, in the room the pull opens above the first row
                                if let pull = page?.pull {
                                    LibraryPullGraphic(pull: pull)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        content(drawn, personal: personal, online: online)
                    }
                    .stopsMomentum(momentum)
                    .padding(.leading, Self.edge)
                    .padding(.trailing, entries.isEmpty ? Self.edge : ShelfIndexStrip.width(years: false) + 4)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(entries.isEmpty ? .automatic : .hidden)
                .pullsToShuffle(page?.pull?.pulling)
                .randomAlbumAction(page?.pull)
                .overlay(alignment: .trailing) {
                    if !entries.isEmpty {
                        ShelfIndexStrip(entries: entries, years: false, momentum: momentum) { (group: Int) -> Void in
                            jump(proxy, to: .group(group))
                        }
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    }
                }
                .onChange(of: typed) { _, _ in jump(proxy, to: .top) }
                .onChange(of: artists.order) { _, _ in jump(proxy, to: .top) }
                .onChange(of: navigation.libraryScrollToTop) { _, _ in
                    // the Library tab tapped at its root: the page shown goes to its top
                    guard shown, page?.current == true else { return }
                    jump(proxy, to: .top, animated: true)
                }
            }
        }
    }

    /// (R2) The page's meta line (iArtists' .meta): the count - "22 artists", "3 of 22 artists" while Find finds - and
    /// the order, a purple link opening its menu (out of the •••); at its end (R2b) Yours | All where it shows
    /// (LibraryLineEnd).
    private func meta(_ drawn: DrawnArtists?) -> some View {
        @Bindable var artists = artists
        let count = drawn.map { (drawn: DrawnArtists) -> String in
            drawn.standIn || drawn.artists.isEmpty ? "" : drawn.view.countText
        } ?? ""
        return PhoneMeta(count: count) {
            Menu {
                Picker(ArtistWords.sortLabel, selection: $artists.order) {
                    ForEach(ArtistOrder.allCases, id: \.self) { (order: ArtistOrder) in
                        Text(order.label.titled).tag(order)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                PhoneMetaLink(words: artists.order.label)
            }
            .menuIndicator(.hidden)
            .accessibilityLabel(ArtistWords.sortLabel)
            .accessibilityValue(artists.order.label)
        } trailing: {
            LibraryLineEnd(page: .artists, sides: page?.sides)
        }
    }

    @ViewBuilder
    private func content(_ drawn: DrawnArtists?, personal: Bool, online: Bool) -> some View {
        if let drawn {
            if drawn.standIn {
                Text(ArtistWords.offlineList)
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
            } else if page == nil, !drawn.artists.isEmpty, !drawn.view.countText.isEmpty {
                // a pushed list's count, in its flow - a page's is its meta line's
                Text(drawn.view.countText)
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.quiet)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }
            if online, let failure = artists.failure {
                RefreshProblemNote(failure: failure) { Task { await ask(fresh: true) } }
                    .padding(.vertical, 8)
            }
            // (Pins) the Pinned part above the list - and above an empty one, Yours and All alike - as an optional
            // sibling before it: the list stays where it is as the part comes or goes. Nothing of it with nothing
            // pinned, words in Find, or the artists of this phone standing in.
            let pinned = pinsHere && !drawn.standIn
                ? PinShelf.artists(pins.pins, in: drawn.artists, finding: Find.finding(typed)) : []
            if !pinned.isEmpty {
                LibraryPinnedPart(kind: .artist, shown: pinned.map(\.pin), personal: personal, online: online) {
                    pinnedArtists(pinned, personal: personal, online: online)
                }
            }
            if drawn.artists.isEmpty {
                if drawn.standIn {
                    EmptyView()
                } else if yours {
                    EmptyLibraryNote(lead: ArtistWords.noArtistsOfYours)
                } else {
                    ShelfNote(ArtistWords.noArtists)
                }
            } else if drawn.view.found.isEmpty {
                ShelfNote(ArtistWords.noMatch(typed))
            } else {
                rows(drawn, personal: personal, online: online)
            }
        } else if let failure = ArtistsWaiting.failure(artists: artists.failure, yourAlbums: library.failures[.yours],
                                                       yours: yours) {
            // nothing to draw and an ask failed - the artists', or (Your artists) your albums': a first sign-in's
            // failed album index would otherwise leave the spinner for ever, the pull shuffling
            VStack(alignment: .leading, spacing: 10) {
                ErrorNote(failure, retry: true)
                Button(LibraryWords.tryAgain.titled) {
                    if reachability.online { Task { await ask(fresh: true) } } else { reachability.tryNow() }
                }
                .disabled(reachability.probing)
            }
            .padding(.top, 8)
        } else {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, 48)
                .accessibilityLabel(LibraryWords.loading)
        }
    }

    @ViewBuilder
    private func rows(_ drawn: DrawnArtists, personal: Bool, online: Bool) -> some View {
        let place = ArtistWords.countPlace(shownScope, personal: personal)
        let here: Set<String>? = online ? nil : artistsHere()
        ForEach(drawn.groups) { (group: DrawnArtistGroup) in
            if let label = group.label {
                LibraryHeader(label: label)
                    .id(ShelfAnchor.group(group.id))
            } else {
                Color.clear
                    .frame(height: 0)
                    .id(ShelfAnchor.group(group.id))
            }
            ForEach(group.artists) { (artist: Artist) in
                ArtistRow(artist: artist,
                          line: ArtistTotals.rowLine(albums: artist.albumCount, songs: totals[artist.id]?.songs, place: place),
                          dimmed: here.map { (ids: Set<String>) -> Bool in !ids.contains(artist.id) } ?? false)
            }
        }
    }

    /// (Pins) The pinned artists, as rows, in the person's order: the list's own artist (its line the list's) where it
    /// has them, else the pin's kept name and picture over "Artist". A row opens their page - by Navidrome's id, else by
    /// their MusicBrainz id (the page of an artist you don't have) - as the list's row does.
    @ViewBuilder
    private func pinnedArtists(_ pinned: [PinShelf.PinnedArtist], personal: Bool, online: Bool) -> some View {
        let place = ArtistWords.countPlace(shownScope, personal: personal)
        let here: Set<String>? = online ? nil : artistsHere()
        VStack(alignment: .leading, spacing: 0) {
            ForEach(pinned) { (one: PinShelf.PinnedArtist) in
                let line = one.listed
                    ? ArtistTotals.rowLine(albums: one.artist.albumCount, songs: totals[one.artist.id]?.songs, place: place)
                    : PinWords.artist
                PinnedArtistRow(artist: one.artist, line: line,
                                dimmed: here.map { (ids: Set<String>) -> Bool in !ids.contains(one.artist.id) } ?? false) {
                    openPinned(one, personal: personal)
                }
            }
        }
    }

    /// A pinned artist's tap: their page - or, for a pin that names nobody to open, why.
    private func openPinned(_ one: PinShelf.PinnedArtist, personal: Bool) {
        if one.listed {
            navigation.open(.artist(ArtistRoute(one.artist)))
        } else if let id = one.pin.navidromeId {
            navigation.open(.artist(ArtistRoute(id: id, preview: one.artist)))
        } else if let mbid = one.pin.mbid {
            navigation.open(.mbArtist(MBArtistRoute(mbid: mbid, name: one.pin.label)))
        } else {
            player.say(PinWords.wontOpen(one.pin, personal: personal))
        }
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

/// One artist's row (LibraryViews.tsx ArtistRow; since R2 iArtists' tall row, LibraryListRow): their round picture,
/// their name and the line under it - how many albums of theirs and (R2) the songs on them, once the album index has
/// them ("6 albums · 59 songs") - and the chevron: their page pushed on the tab's path. Read as one: "Portishead, 2
/// albums · 23 songs". Dimmed, and opening nothing, while deadwax can't be reached and nothing of theirs is on this phone.
struct ArtistRow: View {
    let artist: Artist
    let line: String
    var dimmed = false

    var body: some View {
        NavigationLink(value: AppRoute.artist(ArtistRoute(artist))) {
            LibraryListRow(title: artist.name ?? "", line: line) {
                ArtistPicture(id: artist.coverArt, side: LibraryLook.rowCover, pixels: CoverSize.row)
            } trailing: {
                LibraryChevron()
            }
            .contentShape(Rectangle())
            .opacity(dimmed ? DWPalette.off : 1)
        }
        .buttonStyle(.plain)
        .disabled(dimmed)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([artist.name ?? "", line].filter { (part: String) -> Bool in !part.isEmpty }
            .joined(separator: ", "))
        .accessibilityValue(dimmed ? DownloadWords.notOnDevice(Platform.device) : "")
    }
}

/// (Pins) A pinned artist's row: the list's row (ArtistRow's face - their round picture, name, line and chevron), its tap
/// the Pinned part's own - a pin may name an artist the list hasn't.
struct PinnedArtistRow: View {
    let artist: Artist
    let line: String
    var dimmed = false
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            LibraryListRow(title: artist.name ?? "", line: line) {
                ArtistPicture(id: artist.coverArt, side: LibraryLook.rowCover, pixels: CoverSize.row)
            } trailing: {
                LibraryChevron()
            }
            .contentShape(Rectangle())
            .opacity(dimmed ? DWPalette.off : 1)
        }
        .buttonStyle(.plain)
        .disabled(dimmed)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([artist.name ?? "", line].filter { (part: String) -> Bool in !part.isEmpty }
            .joined(separator: ", "))
        .accessibilityValue(dimmed ? DownloadWords.notOnDevice(Platform.device) : "")
    }
}

/// (R2) What the artists' totals are made again on: the scope, and its album index's answer (LibraryModel's serial).
struct ArtistTotalsKey: Equatable {
    let scope: AlbumScope
    let serial: Int?
}

/// An artist's picture, round: Navidrome's artist image (the `artist.*` deadwax writes) at exactly `pixels`
/// (LibraryCover), or - for an artist with none - the person mark on the empty cover's circle.
struct ArtistPicture: View {
    let id: String?
    let side: CGFloat
    let pixels: Int

    var body: some View {
        Group {
            if let id {
                LibraryCover(id: id, pixels: pixels)
            } else {
                ZStack {
                    Palette.coverEmpty
                    Image(systemName: "person.fill")
                        .font(Typeface.symbol(size: side * 0.42, weight: .regular))
                        .foregroundStyle(Palette.quiet)
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// The artist order (ARTIST_ORDERS, the web's labels), saved per device - a pushed list's bar's, as LibrarySortMenu is
/// the albums'. On the Library's page it is the •••'s (question 26).
struct ArtistOrderMenu: View {
    @Environment(ArtistsModel.self) private var artists

    var body: some View {
        @Bindable var artists = artists
        Menu {
            Picker(ArtistWords.sortLabel, selection: $artists.order) {
                ForEach(ArtistOrder.allCases, id: \.self) { (order: ArtistOrder) in
                    Text(order.label.titled).tag(order)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label(ArtistWords.sortLabel.titled, systemImage: "arrow.up.arrow.down")
        }
        .accessibilityLabel(ArtistWords.sortLabel)
        .accessibilityValue(artists.order.label)
    }
}
