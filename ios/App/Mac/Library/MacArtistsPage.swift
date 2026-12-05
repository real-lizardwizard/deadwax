import DeadwaxCore
import SwiftUI
import UIKit

/// Artists on the Mac (the redesign, slice R2 - Artists.dc.html; notes/ios.md "The redesign, slice R2: Albums and
/// Artists, and the Library's top"): a scope's artists - Your artists at the Library's root, the collection's from the
/// sidebar's All music - under the page's toolbar, as a column list or as tiles (LibraryModel.layout, the Albums
/// page's choice: one Grid | List for the Library on this Mac).
///
/// - The toolbar: Play, Shuffle, the groove, Sort and its pop-up (ArtistsModel.order, shared with the phone's page),
///   Grid | List, and Find in artists at its end.
/// - The list (MacColumnList): Artist (their round picture - 20, 28 or 40 by View > Row Size, the rows 30, 40 or 52 -
///   and their name), Albums (Navidrome's count, as the
///   phone's row says it), and Songs, Plays and Last played - each summed from the scope's album index by Core's
///   ArtistTotals (its albums whose album artist is theirs), made once per answer, never in the body; nothing is asked
///   for them. A click selects, a double-click or Return opens their page. Last played's words are read against a
///   `now` set as the page shows and again at each day's change (R2's review), never once per cell.
/// - (U5c, notes/ios.md "Sorting from the header (U5c)") Every column sorts from its header, joined to Sort: Artist A to
///   Z is Name and Albums Most First is Most Albums - chosen there, shared with the phone - and any other (Artist Z to
///   A, Albums Fewest First, Songs, Plays, Last Played) is this Mac's own, kept beside it (`macOrder`) and ticked at
///   the pop-up's foot under a line, its face's words; choosing any item above drops it. The Grid reads the same order.
/// - (U6b - notes/ios.md "The Mac's pointer (U6b)", reversing R2's review) One selection in List and in Grid, kept as
///   the layout changes, while its artist is listed: a click on a tile's name or line selects them, a double-click
///   there opens their page (MacTileWords), a click on their picture shown opens it full size (U7a-3); with VoiceOver
///   on, a tile's action opens their page, as before. Info, the status bar and Play read it in both, and Escape or a
///   click on the Grid's ground lets it go. Grid takes no keys.
/// - Play plays every album of theirs once their songs are in hand: asked once the selection has rested (200 ms), as
///   their page asks (ArtistPageModel), Play dimmed until they are settled - the tap calls the player with them,
///   nothing awaited. Only while deadwax can be reached.
/// - Shuffle and the status bar as the Albums page's: how many artists are listed, the index's albums under them (each
///   once - R2's review: the Albums column counts a split album under each of its artists, its Songs and Plays only
///   under the one whose artistId it has), and "1 selected".
///
/// - (Pins, 27 Nov) A right-click on an artist's row or tile: Pin or Unpin (ArtistPinRightClick) - the one item it has;
///   their page's ••• is its own.
///
/// Left out: "Navidrome up to date", which nothing can say yet.
struct MacArtistsPage: View {
    let scope: AlbumScope

    @Environment(ArtistsModel.self) private var artists
    @Environment(LibraryModel.self) private var library
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player
    @Environment(DownloadModel.self) private var downloads
    @Environment(ShuffleModel.self) private var shuffles
    /// (The Mac's Row Size) The rows' size: the picture's, the list's own row.
    @Environment(\.macRowSize) private var rowSize
    /// Find's words - the page's own.
    @State private var typed = ""
    /// The artist selected, by id - (U6b) List's and Grid's, one selection.
    @State private var selected: String?
    /// (U6a) One more each time Find hands the list the keyboard (Return, ↓).
    @State private var focusAsked = 0
    /// The selected artist's albums and their songs, asked as they are selected: Play's.
    @State private var chosen: ArtistPageModel?
    /// (U6b) The tile whose words the pointer is over: read only by the tiles' grounds (MacTileWords).
    @State private var pointer = MacHover()
    /// (U6b) The Grid's height: its ground at least that tall, so a click under the last tiles is the ground's.
    @State private var tall: CGFloat = 0
    /// (U6b, App Design's answer of 4 Dec, 2 (a)) With VoiceOver on, a tile's action opens their page, as before; with
    /// it off, a click on the tile's words selects them.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Each artist's totals over the scope's album index (ArtistTotals), made once per answer.
    @State private var totals: [String: ArtistTotal] = [:]
    /// (U5c) The answer `totals` were made from - what the artists in a Mac-only order are made again on.
    @State private var totalsOf: ArtistTotalsKey?
    /// (U5c) The Mac-only order - a header's that the Sort pop-up doesn't name, "plays:descending" - kept on this Mac
    /// beside the shared order (ArtistsModel.order), never read by a phone: "" for none.
    @AppStorage(MacListOrders.Artists.storageKey) private var macOrder = ""
    /// (U5c) The artists in the Mac-only order, made once per list drawn, totals and order - never as the page is drawn.
    @State private var sorting = MacListOrders.Kept<SortedKey, [Artist]>()
    /// (R2's review) Now, for Last played's words: read as the page shows and again at each day's change - and a
    /// clock's or a time zone's (UIKit's significant time change) - so a list left open overnight never says "today" of
    /// yesterday's plays.
    @State private var now = ArtistTotals.now()

    /// How long the selection rests before its artist is asked for: 200 ms.
    private static let rest: UInt64 = 200_000_000

    /// The columns: Artist takes what the others leave (Artists.dc.html's widths) - (U5a) each by its key in what this
    /// Mac keeps of the list.
    private static let columns = [
        MacListColumn(title: LibraryColumnWords.artist, width: .flexible, key: "artist"),
        MacListColumn(title: LibraryColumnWords.albums, width: .fixed(76), key: "albums"),
        MacListColumn(title: LibraryColumnWords.songs, width: .fixed(76), key: "songs"),
        MacListColumn(title: LibraryColumnWords.plays, width: .fixed(70), key: "plays"),
        MacListColumn(title: LibraryColumnWords.lastPlayed, width: .fixed(124), key: "lastPlayed"),
    ]

    /// What the artists are asked again on: who is signed in, deadwax in reach, and the scope's generation.
    private struct AskKey: Equatable {
        let person: Int
        let online: Bool
        let generation: Int
    }

    /// What the selected artist is asked on: who, which artist, and deadwax in reach.
    private struct ChosenKey: Equatable {
        let person: Int
        let selected: String?
        let online: Bool
    }

    /// (U5c) What the artists in a Mac-only order are made from: who is signed in, the artists drawn (ArtistsModel's,
    /// kept there - so the same arrays while nothing changed, compared at once), what's found of them in the shared
    /// order, the totals' answer, and the order. (Its review) The person first: the totals' key starts at serial 1
    /// again for the next person, whose plays differ over the same artists.
    struct SortedKey: Equatable {
        let person: Int
        let artists: [Artist]
        let found: [Int]
        let totals: ArtistTotalsKey?
        let mac: MacColumns.Sorted
    }

    /// Their own artists - Your artists - with a library of your own on your scope.
    private var yours: Bool { server.access.hasLibrary && scope == .yours }

    var body: some View {
        let rows = self.rows
        MacPage {
            tools
        } content: {
            if library.layout == .list {
                // (Pins) a right-click is Pin or Unpin alone: an artist's row had none before, and their page's ••• is
                // its own - (U7a-3) and its picture's VoiceOver action, Show Picture Full Screen
                // (U5a) its rules drag and its columns hide, kept on this Mac - Yours and All one list
                // (U5c) and its order from the header: every column, joined to the Sort pop-up's
                // (U6a) its rows named for type to select, its selection one Escape lets go, Find's Return its keyboard
                MacColumnList(columns: Self.columns, rows: rows, key: "artists", hideable: true, sort: listSort,
                              named: { (artist: Artist) -> String in artist.name ?? "" }, letsGo: true,
                              focusAsked: focusAsked, selected: $selected,
                              open: { (artist: Artist) -> Void in open(artist) },
                              menu: { (artist: Artist) -> ModifiedContent<ArtistPinRightClick, FullSizeAction> in
                                  ArtistPinRightClick(artist: artist)
                                      .concat(FullSizeAction(source: .artist(artist.coverArt ?? ""), album: "",
                                                             artist: artist.name ?? ""))
                              }
                ) { (artist: Artist, column: Int) in
                    cell(artist, column, now: now)
                }
            } else {
                tiles(rows)
            }
        }
        .macStatus(MacStatusItems.Items(leading: status(rows)))
        .macSelects(selectedArtist(rows).map { (artist: Artist) -> MacSelection.Subject in .artist(ArtistRoute(artist)) })
        .task(id: AskKey(person: server.person, online: reachability.online,
                         generation: library.generations[scope] ?? 0)) {
            guard reachability.online else { return }
            // the artists, and the scope's albums the totals are summed from (the phone's Your artists asks both too) -
            // (Speed A, fix 4) the artists only once the list in hand is over a minute old, or a write was told of
            let artists = self.artists
            let library = self.library
            let scope = self.scope
            let writes = KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library).writes
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await artists.askIfOld(writes: writes) }
                group.addTask { await library.load(scope) }
            }
        }
        .task(id: ArtistTotalsKey(scope: scope, serial: library.shelves[scope]?.serial)) {
            totals = ArtistTotals.of(library.albums(scope)?.albums ?? [])
            totalsOf = ArtistTotalsKey(scope: scope, serial: library.shelves[scope]?.serial)
        }
        .task(id: ChosenKey(person: server.person, selected: selected, online: reachability.online)) {
            // (R2's review) asked once the selection has rested: ↑ and ↓ passing rows ask for none of them
            if selected != nil {
                try? await Task.sleep(nanoseconds: Self.rest)
                guard !Task.isCancelled else { return }
            }
            await choose(selectedArtist(self.rows))
        }
        // (U6b) the selection kept across Grid | List, and while its artist is listed (MacTable.kept, as the list keeps
        // it): one Find's words leave out, let go in Grid too
        .onChange(of: selected != nil && selectedArtist(rows) == nil) { (_: Bool, gone: Bool) -> Void in
            if gone { selected = nil }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = ArtistTotals.now()
        }
        .onAppear {
            now = ArtistTotals.now()
            if reachability.online { shuffles.shown(shuffleOf, library.scope) }
        }
    }

    // MARK: the toolbar

    @ViewBuilder private var tools: some View {
        @Bindable var artists = artists
        @Bindable var library = library
        Button(action: play) {
            HStack(spacing: 6) {
                SharpSymbol(.play)
                Text(PlaylistWords.play.titled)
            }
        }
        .buttonStyle(DWButtonStyle(kind: .pri))
        .disabled(!playable)
        .help(playable ? "" : LibraryColumnWords.playHelp(selected: selected != nil, artist: true))
        Button(ShuffleWords.shuffle.titled, action: shuffle)
            .buttonStyle(DWButtonStyle())
            .disabled(!shuffleCan.starts)
        MacGroove()
        Text(LibraryColumnWords.sort)
            .font(Typeface.Mac.text(.small))
            .foregroundStyle(DWPalette.t2)
            .accessibilityHidden(true)
        // (U5c) its items as before, none ticked while a Mac-only order is the order - which is the one ticked item at
        // its foot, under a line, and its face's words; choosing any item above it (the one stored too) drops it
        let mac = self.mac
        DWPopUp(words: (foot(mac) ?? artists.order.label).titled) {
            Picker(ArtistWords.sortLabel, selection: Binding(get: { () -> ArtistOrder? in mac == nil ? artists.order : nil },
                                                             set: { (order: ArtistOrder?) -> Void in chooseSort(order) })) {
                ForEach(ArtistOrder.allCases, id: \.self) { (order: ArtistOrder) in
                    Text(order.label.titled).tag(Optional(order))
                }
            }
            .pickerStyle(.inline)
            if let words = foot(mac) {
                Divider()
                Toggle(words.titled, isOn: .constant(true))
            }
        }
        .accessibilityLabel(ArtistWords.sortLabel)
        .accessibilityValue(spoken(mac) ?? artists.order.label)
        DWSegmented(options: LibraryLayout.allCases,
                    words: { (layout: LibraryLayout) -> String in
                        layout == .grid ? LibrarySwitchWords.grid : LibrarySwitchWords.list
                    },
                    chosen: $library.layout, spoken: LibraryColumnWords.layout, large: true)
        Spacer(minLength: 0)
        // (U6a) the page's Find: ⌘F's here, and Return and ↓ hand the List its keyboard - nothing found, or the Grid
        // (which takes no keys), and the field keeps the cursor
        DWField(prompt: ArtistWords.findPlaceholder, text: $typed, find: FindHooks {
            guard library.layout == .list, !rows.isEmpty else { return false }
            focusAsked += 1
            return true
        })
            .frame(width: 230)
    }

    // MARK: the list

    /// The artists drawn: Your artists or the collection's, in the order chosen, found by Find's words - or, offline
    /// with none in hand, those with albums on this Mac.
    private var drawn: DrawnArtists? {
        if artists.list != nil {
            if !yours { return artists.drawnAll(typed: typed) }
            if let mine = artists.drawnYours(library.shelves[.yours], typed: typed) { return mine }
        }
        return reachability.online ? nil : artists.drawnHere(downloads.downloadedAlbums, typed: typed)
    }

    /// The artists listed - the groups' runs one after another. (U5c) With a Mac-only order, those same artists in it -
    /// ties in the order chosen - made once (`sorting`). The Grid, Play, the status bar and Info read these rows, as the
    /// list does.
    private var rows: [Artist] {
        guard let drawn else { return [] }
        guard let mac else { return drawn.groups.flatMap { (group: DrawnArtistGroup) -> [Artist] in group.artists } }
        let totals = self.totals
        let key = SortedKey(person: server.person, artists: drawn.artists, found: drawn.view.found, totals: totalsOf,
                            mac: mac)
        return sorting.value(key) {
            MacListOrders.Artists.sorted(drawn.artists, found: drawn.view.found, totals: totals, by: mac)
                .map { (place: Int) -> Artist in drawn.artists[place] }
        }
    }

    // MARK: the order (U5c)

    /// The Mac-only order kept: none while the value is empty, unreadable or one the pop-up names.
    private var mac: MacColumns.Sorted? { MacListOrders.Artists.mac(macOrder) }

    /// The header's order: the arrow on the Mac-only order's column, else the shared order's, and a column's click
    /// choosing the next.
    private var listSort: MacListSort {
        let mac = self.mac
        return MacListSort(kinds: MacListOrders.Artists.kinds, sorted: mac ?? MacListOrders.Artists.arrow(artists.order),
                           clicked: { (key: String) -> Void in clicked(key) })
    }

    /// A header clicked: the shared order it lands on (set, the Mac-only one cleared) or a Mac-only one (kept, the
    /// shared order left as it was).
    private func clicked(_ key: String) {
        switch MacListOrders.Artists.landed(key, order: artists.order, mac: mac) {
        case .shared(let order):
            artists.order = order
            macOrder = ""
        case .macOnly(let sorted):
            macOrder = MacListOrders.written(sorted)
        case nil:
            break
        }
    }

    /// An item of the pop-up chosen - the one stored too: it, and no Mac-only order.
    private func chooseSort(_ order: ArtistOrder?) {
        guard let order else { return }
        if artists.order != order { artists.order = order }
        macOrder = ""
    }

    /// The pop-up's foot item, and its face, while a Mac-only order is the order: "Plays, Most First".
    private func foot(_ mac: MacColumns.Sorted?) -> String? {
        guard let mac, let kind = MacListOrders.Artists.kinds[mac.key] else { return nil }
        return MacListOrders.foot(Self.title(mac.key), kind, mac.direction)
    }

    /// The same to VoiceOver: "Plays, most first".
    private func spoken(_ mac: MacColumns.Sorted?) -> String? {
        guard let mac, let kind = MacListOrders.Artists.kinds[mac.key] else { return nil }
        return MacListOrders.spoken(Self.title(mac.key), kind, mac.direction)
    }

    /// A column's title, by its key.
    private static func title(_ key: String) -> String {
        columns.first { (column: MacListColumn) -> Bool in column.key == key }?.title ?? ""
    }

    /// The artist selected, while they are listed - (U6b) in List or in Grid.
    private func selectedArtist(_ rows: [Artist]) -> Artist? {
        guard let selected else { return nil }
        return rows.first { (artist: Artist) -> Bool in artist.id == selected }
    }

    @ViewBuilder
    private func cell(_ artist: Artist, _ column: Int, now: Int64) -> some View {
        let total = totals[artist.id]
        switch column {
        case 0:
            HStack(spacing: 8) {
                ArtistPicture(id: artist.coverArt, side: CGFloat(rowSize.cover), pixels: CoverSize.row)
                    .accessibilityHidden(true)
                    // (U7a-3) a click on the picture shown opens it full size, and doesn't select the row
                    .coverClick(.artist(artist.coverArt ?? ""), album: "", artist: artist.name ?? "")
                Text(artist.name ?? "")
                    // (U6b, Q12) the whole name under the pointer, however narrow the column
                    .help(artist.name ?? "")
            }
        case 1:
            Text(ArtistTotals.number(artist.albumCount))
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case 2:
            Text(total.map { (total: ArtistTotal) -> String in ArtistTotals.number(total.songs) } ?? "")
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case 3:
            Text(ArtistTotals.plays(total?.plays ?? 0))
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        default:
            Text(ArtistTotals.lastPlayedWords(total?.lastPlayed, now: now))
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.t2)
        }
    }

    /// Grid: each artist's picture and name, MacFrame.tileMin wide at least - (U6b) a click on a tile's name or line
    /// selects them and a double-click there opens their page (MacTileWords), drawn selected as dw.css's `.mtile.on`, the
    /// picture's edge lit round it; (U7a-3) a click on their picture shown, the picture full size (MacArtistTile); a
    /// right-click is Pin or Unpin and leaves the selection as it is (as a row's). With VoiceOver on, a tile's action
    /// opens their page, as before. The ground between and under the tiles is a plain click's that lets the selection go
    /// (MacListGround), as Escape does.
    private func tiles(_ rows: [Artist]) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(MacFrame.tileMin)), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(rows) { (artist: Artist) in
                    let on = selected == artist.id
                    Button {
                        // (U6b, answer 2 (a)) VoiceOver's activation opens, as before; a click on the words selects
                        if voiceOver { open(artist) } else { selected = artist.id }
                    } label: {
                        // (U6b) .mtile > .w's margin-top: the words MacLook.tileWordsGap under the picture
                        VStack(spacing: CGFloat(MacLook.tileWordsGap)) {
                            ArtistPicture(id: artist.coverArt, side: CGFloat(MacFrame.tileMin), pixels: CoverSize.tile)
                            // the name and their line 7 apart, as before
                            VStack(spacing: 7) {
                                Text(artist.name ?? "")
                                    .font(Typeface.Mac.text(.base).weight(.semibold))
                                    // (U6b) the selected tile's words in the selection's colour (.mtile.on > .w .b)
                                    .foregroundStyle(on ? DWPalette.selt : DWPalette.head)
                                    .lineLimit(1)
                                    // (U6b, Q12) the whole name under the pointer
                                    .help(artist.name ?? "")
                                Text(ArtistTotals.rowLine(albums: artist.albumCount, songs: totals[artist.id]?.songs))
                                    .font(Typeface.Mac.text(.small))
                                    .foregroundStyle(on ? DWPalette.selt : DWPalette.t2)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(artist.name ?? "")
                    .artistTileOpens(.artist(artist.coverArt ?? ""), artist: artist.name ?? "",
                                     side: CGFloat(MacFrame.tileMin))
                    .modifier(ArtistPinRightClick(artist: artist))
                    // (U6b) outside the right-click, as the album's tile has it
                    .modifier(MacTileWords(key: artist.id, selected: on, hover: pointer, cover: CGFloat(MacFrame.tileMin),
                                           round: true) { open(artist) })
                }
            }
            .padding(16)
            // (U6b, Q2) the ground between and under the tiles, the Grid's height at least: a plain click lets go
            .frame(minHeight: tall, alignment: .top)
            .background { MacListGround { selected = nil } }
        }
        .onGeometryChange(for: CGFloat.self) { (proxy: GeometryProxy) -> CGFloat in
            proxy.size.height
        } action: { (now: CGFloat) -> Void in
            tall = now
        }
        // (U6b, Q1) Escape lets the selection go, as List's does
        .macLetsGo(true, holding: selected != nil) { selected = nil }
    }

    /// The status bar's facts: the artists listed and their albums - (R2's review) the index's albums under them, each
    /// once, never the Albums column summed - and the selection.
    private func status(_ rows: [Artist]) -> [String] {
        let listed = Set(rows.map { (artist: Artist) -> String in artist.id })
        let albums = ArtistTotals.albumCount(of: listed, in: library.albums(scope)?.albums ?? [])
        var items = [ArtistTotals.artists(rows.count), ArtistTotals.albums(albums)]
        if selectedArtist(rows) != nil { items.append(ArtistTotals.oneSelected) }
        return items
    }

    // MARK: doing

    /// An artist opened (a double-click, Return - (U6b) a double-click on a tile's words, VoiceOver's activation of a
    /// tile): their page.
    private func open(_ artist: Artist) {
        navigation.open(.artist(ArtistRoute(artist)))
    }

    /// The selected artist asked for, as their page asks - their albums' songs Play's once settled; none with nothing
    /// selected.
    private func choose(_ artist: Artist?) async {
        guard let artist else {
            chosen = nil
            return
        }
        let model: ArtistPageModel
        if let chosen, chosen.route.id == artist.id {
            model = chosen
        } else {
            model = ArtistPageModel(route: ArtistRoute(artist))
        }
        chosen = model
        await model.load(key: "\(server.person)|\(artist.id)", client: server.client, online: reachability.online,
                         artists: artists,
                         kept: KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library))
    }

    /// Play can: the selected artist's albums all asked, some with songs in hand, deadwax in reach - (U6b) in Grid as in
    /// List.
    private var playable: Bool {
        guard reachability.online, let chosen, chosen.route.id == selected else { return false }
        return chosen.asks.playable
    }

    /// Play: every album of theirs in hand, in their page's order, in the tap - nothing awaited.
    private func play() {
        guard playable, let chosen else { return }
        player.play(artist: chosen.asks.answers, shuffle: false)
    }

    /// Whose Shuffle: the Library's, or the collection's (All songs') for the collection's artists with a library of
    /// your own.
    private var shuffleOf: ShuffleOf { scope == library.scope ? .library : .allSongs }

    private var shuffleCan: ShuffleCan {
        let online = reachability.online
        return ShuffleCan.of(online: online, ready: shuffles.ready(shuffleOf), empty: shuffles.empty(shuffleOf),
                             failed: shuffles.failure(shuffleOf), songsHere: online ? 0 : downloads.songsHere.count)
    }

    /// Shuffle, in the tap: the first page in hand - or, offline, every song on this Mac.
    private func shuffle() {
        switch shuffleCan {
        case .ready:
            guard let taken = shuffles.take(shuffleOf, level: PlaylistPlay.songsLevel(player.normalization)) else { return }
            player.play(shuffled: taken)
        case .downloads:
            let here = downloads.songsHere
            guard !here.isEmpty else { return }
            player.play(playlist: here, at: nil, shuffle: true)
        case .gettingReady, .failed, .nothingHere, .none:
            break
        }
    }
}

/// The Library's root on the Mac (R2): Albums and Artists as the Mac's own pages, in the person's scope - what
/// LibraryView draws in the pager's place for them (MacLibrary.root()). (R5) And Playlists, the Mac's own list.
struct MacLibraryDesk: View {
    let page: LibraryPage
    let scope: AlbumScope

    var body: some View {
        switch page {
        case .artists:
            MacArtistsPage(scope: scope)
        case .playlists:
            MacPlaylistsPage()
        default:
            MacAlbumsPage(scope: scope)
        }
    }
}
