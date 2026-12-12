import DeadwaxCore
import SwiftUI

/// Albums on the Mac (the redesign, slice R2 - Albums.dc.html; notes/ios.md "The redesign, slice R2: Albums and
/// Artists, and the Library's top"): a scope's albums - Your albums at the Library's root, the collection's from the
/// sidebar's All music - under the page's toolbar, as a column list or as tiles (LibraryModel.layout, kept on this Mac).
///
/// - The toolbar (.bar): Play, Shuffle, the groove, Sort and its pop-up (LibraryModel.sort, shared with the phone's
///   page), Grid | List, and Find in albums at its end, 230 wide.
/// - The list (MacColumnList): Album (its cover, its title, the New mark and - the album playing - the accent's ▶),
///   Artist (with the album's download mark, as the rows before R2 had it), Year and Songs - the album index's own
///   facts, nothing asked for them. A click selects, a double-click or Return opens the album's page; a right-click is
///   the album page's •••'s items (AlbumRightClick), as the tiles' is. (The Mac's Row Size) The rows and their covers
///   are View > Row Size's: 30 with a 20 cover, 40 with 28, 52 with 40.
/// - (U5c, notes/ios.md "Sorting from the header (U5c)") Every column sorts from its header, joined to Sort: a click
///   landing on an order the pop-up names (Title, Artist, Year either way) chooses it there - shared with the phone - and
///   any other (Title or Artist Z to A, Songs) is this Mac's own, kept beside it (`macOrder`) and ticked at the pop-up's
///   foot under a line, its face's words; choosing any item above drops it. The Grid reads the same order.
/// - (U6b - notes/ios.md "The Mac's pointer (U6b)", reversing R2's review) One selection in List and in Grid, kept as
///   the layout changes, while its album is listed: a click on a tile's words selects it, as a row's click does, and a
///   double-click there opens it (MacTileWords); its ▶ plays (U3a); with VoiceOver on, a tile's action opens it, as
///   before. Info, the status bar and Play read it in both, and Escape or a click on the Grid's ground lets it go. Grid
///   takes no keys. (7 Dec - James: "Library only"; notes/ios.md "The Library's covers don't open full size (7 Dec)")
///   A cover is the tile's or the row's own click, as its words are: a click selects, a double-click opens - never the
///   cover viewer (U7a's, everywhere outside the Library).
/// - Play plays the album selected once its songs are in hand: they are asked once the selection has rested (200 ms -
///   ↑ and ↓ passing rows ask for none of them), as its page asks (AlbumModel), and Play is dimmed until they come - the
///   tap calls the player with them, nothing awaited. The album's levels wanted as they come (PlayerModel.albumShown)
///   are let go as the selection leaves it (albumLeft), as its page's are when it goes.
/// - Shuffle is the scope's Library Shuffle (ShuffleModel - the collection's All songs' with a library of your own),
///   its first page asked ahead as the page shows.
/// - The status bar: how many albums and songs are listed, and "1 selected"; the selection is Info's (MacSelection).
/// - While deadwax can't be reached, an album with nothing on this Mac is dimmed and opens nothing, as the phone's.
///
/// - (C1 - notes/ios.md "More columns to tick (C1)") Genre, Length, Plays, Last Played and Added, hidden until ticked,
///   sorting from their headers as Mac-only orders - the album index's own facts too, read against a `now` as Artists'.
/// - (notes/ios.md "Albums' Format, Quality and Size (12 Dec)") Format, Quality and Size, hidden until ticked and offered
///   only by a deadwax of 3.0.7 or later (/me's version): asked of the server (MacAlbumFiles) after the index, while one
///   is ticked or the Mac-only order is on one - blank until it answers.
///
/// Left out, as the build plan's R2 says nothing can draw it yet: the library's size, and "Navidrome up to date".
struct MacAlbumsPage: View {
    let scope: AlbumScope

    @Environment(LibraryModel.self) private var library
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player
    @Environment(DownloadModel.self) private var downloads
    @Environment(ShuffleModel.self) private var shuffles
    /// (The Mac's Row Size) The rows' size: the cover's, the list's own row.
    @Environment(\.macRowSize) private var rowSize
    /// Find's words - the page's own.
    @State private var typed = ""
    /// The album selected, by id - (U6b) List's and Grid's, one selection.
    @State private var selected: String?
    /// (U6a) One more each time Find hands the list the keyboard (Return, ↓).
    @State private var focusAsked = 0
    /// The selected album's answer, asked once the selection rests: Play's songs.
    @State private var chosen: AlbumModel?
    /// (U5c) The Mac-only order - a header's that the Sort pop-up doesn't name, "songs:descending" - kept on this Mac
    /// beside the shared order (LibraryModel.sort), never read by a phone: "" for none.
    @AppStorage(MacListOrders.Albums.storageKey) private var macOrder = ""
    /// (U5c) The albums in the Mac-only order, made once per list, Find's words and order - never as the page is drawn.
    @State private var sorting = MacListOrders.Kept<SortedKey, [IndexAlbum]>()
    /// (U6b) The tile whose words the pointer is over: read only by the tiles' grounds (MacTileWords).
    @State private var pointer = MacHover()
    /// (U6b) The Grid's height: its ground at least that tall, so a click under the last tiles is the ground's.
    @State private var tall: CGFloat = 0
    /// (U6b, App Design's answer of 4 Dec, 2 (a)) With VoiceOver on, a tile's action opens its album, as before; with it
    /// off, a click on the tile's words selects it.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// (C1) The day Last Played and Added are read against: taken as the page shows and at a day's change.
    @State private var now = ArtistTotals.now()

    /// How long the selection rests before its album is asked for: 200 ms.
    private static let rest: UInt64 = 200_000_000

    /// The columns: Album takes what the others leave (Albums.dc.html's widths) - (U5a) each by its key in what this Mac
    /// keeps of the list; (C1) five more hidden until ticked, and the files' three after Length - the songs' own widths.
    private static let columns = [
        MacListColumn(title: LibraryColumnWords.album, width: .flexible, key: "album"),
        MacListColumn(title: LibraryColumnWords.artist, width: .fixed(150), key: "artist"),
        MacListColumn(title: LibraryColumnWords.year, width: .fixed(54), key: "year"),
        MacListColumn(title: LibraryColumnWords.genre, width: .fixed(110), key: "genre", startsHidden: true),
        MacListColumn(title: LibraryColumnWords.songs, width: .fixed(58), key: "songs"),
        MacListColumn(title: MacAlbumFacts.Words.length, width: .fixed(66), key: "length", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.format, width: .fixed(64), key: "format", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.quality, width: .fixed(80), key: "quality", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.size, width: .fixed(66), key: "size", startsHidden: true),
        MacListColumn(title: LibraryColumnWords.plays, width: .fixed(70), key: "plays", startsHidden: true),
        MacListColumn(title: LibraryColumnWords.lastPlayed, width: .fixed(124), key: "lastPlayed", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.added, width: .fixed(100), key: "added", startsHidden: true),
    ]

    /// What the album list is asked again on: who is signed in, and the scope's generation.
    private struct LoadKey: Equatable {
        let person: Int
        let generation: Int
    }

    /// What the selected album is asked on: who, which album, and deadwax in reach.
    private struct ChosenKey: Equatable {
        let person: Int
        let selected: String?
        let online: Bool
    }

    /// (U5c) What the albums in a Mac-only order are made from: who is signed in, the scope's list (its serial), the
    /// shared order and Find's words it was drawn in (LibraryModel.drawn's own key), and the order. (Its review) The
    /// person first: a sign-out empties LibraryModel's serials, so the next person's first list is serial 1 again, and
    /// the page - kept under the sign-in, never made again - would hand back the last person's albums.
    struct SortedKey: Equatable {
        let person: Int
        let scope: AlbumScope
        let serial: Int
        let sort: AlbumSort
        let typed: String
        let mac: MacColumns.Sorted
        /// (Albums' Format, Quality and Size) the files' answer's serial, sorted by one of the three
        let files: Int
    }

    /// (Albums' Format, Quality and Size) What the files are asked on: who, the scope's generation, and whether they're
    /// wanted, offered and deadwax in reach.
    private struct FilesKey: Equatable {
        let person: Int
        let scope: AlbumScope
        let generation: Int
        let asks: Bool
    }

    var body: some View {
        let rows = self.rows
        // (R2's review) the album playing, read once for every row: the player's song's album
        let playing = player.current?.track.albumId
        let shown = offeredColumns
        let files = MacAlbumFiles.shared.albums(scope, person: server.person)
        MacPage {
            tools
        } content: {
            if library.layout == .list {
                // (U5a) its rules drag and its columns hide, kept on this Mac - Yours and All one list
                // (U5c) and its order from the header: every column, joined to the Sort pop-up's
                // (U6a) its rows named for type to select, its selection one Escape lets go, Find's Return its keyboard
                MacColumnList(columns: shown, rows: rows, key: "albums", hideable: true, sort: listSort,
                              named: { (album: IndexAlbum) -> String in album.name ?? "" }, letsGo: true,
                              focusAsked: focusAsked, selected: $selected,
                              open: { (album: IndexAlbum) -> Void in open(album) },
                              menu: { (album: IndexAlbum) -> AlbumRightClick in
                                  // (7 Dec) no Show Cover Full Screen among its VoiceOver actions: its cover opens
                                  // nothing
                                  AlbumRightClick(route: AlbumRoute(album))
                              }
                ) { (album: IndexAlbum, column: Int) in
                    cell(album, shown[column].key, playing: playing, files: files)
                }
            } else {
                tiles(rows)
            }
        }
        .macStatus(MacStatusItems.Items(leading: status(rows)))
        .macSelects(selectedAlbum(rows).map { (album: IndexAlbum) -> MacSelection.Subject in .album(AlbumRoute(album)) })
        .task(id: LoadKey(person: server.person, generation: library.generations[scope] ?? 0)) {
            await library.load(scope)
        }
        // (Albums' Format, Quality and Size) after the index - its one request, shared - so never before it or beside it
        .task(id: FilesKey(person: server.person, scope: scope, generation: library.generations[scope] ?? 0,
                           asks: filesWanted && filesOffered && reachability.online)) {
            guard filesWanted && filesOffered && reachability.online else { return }
            await library.load(scope)
            guard !Task.isCancelled else { return }
            await MacAlbumFiles.shared.load(scope, generation: library.generations[scope] ?? 0, server: server)
        }
        .task(id: ChosenKey(person: server.person, selected: selected, online: reachability.online)) {
            // (R2's review) asked once the selection has rested: ↑ and ↓ passing rows ask for none of them
            if selected != nil {
                try? await Task.sleep(nanoseconds: Self.rest)
                guard !Task.isCancelled else { return }
            }
            await choose(selectedAlbum(self.rows))
        }
        // (U6b) the selection kept across Grid | List, and while its album is listed (MacTable.kept, as the list keeps
        // it): one Find's words leave out, let go in Grid too
        .onChange(of: selected != nil && selectedAlbum(rows) == nil) { (_: Bool, gone: Bool) -> Void in
            if gone { selected = nil }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = ArtistTotals.now()
        }
        .onAppear {
            now = ArtistTotals.now()
            if reachability.online {
                library.refreshIfOld(scope)
                shuffles.shown(shuffleOf, library.scope)
            }
            // shown again (a page over it gone): the selected album's levels wanted again, as its page's are
            if let album = chosen?.album { player.albumShown(album) }
        }
        .onDisappear {
            if let chosen { player.albumLeft(id: chosen.route.id) }
        }
    }

    // MARK: the toolbar

    @ViewBuilder private var tools: some View {
        @Bindable var library = library
        let songs = playable
        Button(action: play) {
            HStack(spacing: 6) {
                SharpSymbol(.play)
                Text(PlaylistWords.play.titled)
            }
        }
        .buttonStyle(DWButtonStyle(kind: .pri))
        .disabled(songs.isEmpty)
        .help(songs.isEmpty ? LibraryColumnWords.playHelp(selected: selected != nil, artist: false) : "")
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
        DWPopUp(words: (foot(mac) ?? library.sort.label).titled) {
            Picker(LibraryWords.sortLabel, selection: Binding(get: { () -> AlbumSort? in mac == nil ? library.sort : nil },
                                                              set: { (sort: AlbumSort?) -> Void in chooseSort(sort) })) {
                ForEach(AlbumSort.allCases, id: \.self) { (sort: AlbumSort) in
                    Text(sort.label.titled).tag(Optional(sort))
                }
            }
            .pickerStyle(.inline)
            if let words = foot(mac) {
                Divider()
                Toggle(words.titled, isOn: .constant(true))
            }
        }
        .accessibilityLabel(LibraryWords.sortLabel)
        .accessibilityValue(spoken(mac) ?? library.sort.label)
        DWSegmented(options: LibraryLayout.allCases,
                    words: { (layout: LibraryLayout) -> String in
                        layout == .grid ? LibrarySwitchWords.grid : LibrarySwitchWords.list
                    },
                    chosen: $library.layout, spoken: LibraryColumnWords.layout, large: true)
        Spacer(minLength: 0)
        // (U6a) the page's Find: ⌘F's here, and Return and ↓ hand the List its keyboard - nothing found, or the Grid
        // (which takes no keys), and the field keeps the cursor
        DWField(prompt: LibraryWords.findPlaceholder, text: $typed, find: FindHooks {
            guard library.layout == .list, !rows.isEmpty else { return false }
            focusAsked += 1
            return true
        })
            .frame(width: 230)
    }

    // MARK: the list

    /// The albums listed: the scope's, in the sort chosen, found by Find's words - the groups' runs one after another.
    /// (U5c) With a Mac-only order, those same albums in it - ties in the sort chosen - made once (`sorting`). The Grid,
    /// Play, the status bar and Info read these rows, as the list does.
    private var rows: [IndexAlbum] {
        guard let drawn = library.drawn(scope, typed: typed) else { return [] }
        guard let mac else { return drawn.groups.flatMap { (group: DrawnGroup) -> [IndexAlbum] in group.albums } }
        let byFiles = AlbumFilesWords.keys.contains(mac.key)
        let key = SortedKey(person: server.person, scope: scope, serial: drawn.serial, sort: drawn.sort,
                            typed: drawn.typed, mac: mac, files: byFiles ? MacAlbumFiles.shared.state.serial(scope.rawValue) : 0)
        return sorting.value(key) {
            MacListOrders.Albums.sorted(drawn.albums, found: drawn.view.found, by: mac,
                                        files: byFiles ? MacAlbumFiles.shared.albums(scope, person: server.person) : nil)
                .map { (place: Int) -> IndexAlbum in drawn.albums[place] }
        }
    }

    // MARK: the order (U5c)

    /// The Mac-only order kept: none while the value is empty, unreadable or one the pop-up names - (Albums' Format,
    /// Quality and Size) or one of the files' three while the server doesn't offer them.
    private var mac: MacColumns.Sorted? { MacListOrders.Albums.mac(macOrder, files: filesOffered) }

    // MARK: the files' three (Albums' Format, Quality and Size)

    /// Offered by this server: /me's version 3.0.7 or later, and no 404 under it.
    private var filesOffered: Bool { MacAlbumFiles.shared.state.offered(version: server.me?.version) }

    /// The columns drawn and in the menus: the files' three only while offered - a tick kept for them drawn nowhere.
    private var offeredColumns: [MacListColumn] {
        filesOffered ? Self.columns : Self.columns.filter { !AlbumFilesWords.keys.contains($0.key) }
    }

    /// Wanted: one of the three ticked, or the Mac-only order on one.
    private var filesWanted: Bool {
        !MacColumnStore.shared.kept("albums").ticked.isDisjoint(with: AlbumFilesWords.keys)
            || AlbumFilesWords.keys.contains(mac?.key ?? "")
    }

    /// A files cell: its words, VoiceOver's ("FLAC, and 1 more") and, with either cell marked, every kind under the pointer.
    private func readout(_ cell: AlbumFilesWords.Cell) -> some View {
        MacReadout(words: cell.words)
            .help(cell.help)
            .accessibilityLabel(cell.spoken)
    }

    /// The header's order: the arrow on the Mac-only order's column, else the shared order's (none for Recently Added),
    /// and a column's click choosing the next.
    private var listSort: MacListSort {
        let mac = self.mac
        return MacListSort(kinds: MacListOrders.Albums.kinds, sorted: mac ?? MacListOrders.Albums.arrow(library.sort),
                           clicked: { (key: String) -> Void in clicked(key) })
    }

    /// A header clicked: the shared order it lands on (set, the Mac-only one cleared) or a Mac-only one (kept, the
    /// shared order left as it was).
    private func clicked(_ key: String) {
        switch MacListOrders.Albums.landed(key, sort: library.sort, mac: mac) {
        case .shared(let sort):
            library.sort = sort
            macOrder = ""
        case .macOnly(let sorted):
            macOrder = MacListOrders.written(sorted)
        case nil:
            break
        }
    }

    /// An item of the pop-up chosen - the one stored too: it, and no Mac-only order.
    private func chooseSort(_ sort: AlbumSort?) {
        guard let sort else { return }
        if library.sort != sort { library.sort = sort }
        macOrder = ""
    }

    /// The pop-up's foot item, and its face, while a Mac-only order is the order: "Songs, Most First".
    private func foot(_ mac: MacColumns.Sorted?) -> String? {
        guard let mac, let kind = MacListOrders.Albums.kinds[mac.key] else { return nil }
        return MacListOrders.foot(Self.title(mac.key), kind, mac.direction)
    }

    /// The same to VoiceOver: "Songs, most first".
    private func spoken(_ mac: MacColumns.Sorted?) -> String? {
        guard let mac, let kind = MacListOrders.Albums.kinds[mac.key] else { return nil }
        return MacListOrders.spoken(Self.title(mac.key), kind, mac.direction)
    }

    /// A column's title, by its key.
    private static func title(_ key: String) -> String {
        columns.first { (column: MacListColumn) -> Bool in column.key == key }?.title ?? ""
    }

    /// The album selected, while it is listed - (U6b) in List or in Grid.
    private func selectedAlbum(_ rows: [IndexAlbum]) -> IndexAlbum? {
        guard let selected else { return nil }
        return rows.first { (album: IndexAlbum) -> Bool in album.id == selected }
    }

    /// While deadwax can't be reached, an album with nothing on this Mac: dimmed, opening nothing.
    private func notHere(_ download: AlbumDownload) -> Bool {
        !reachability.online && !download.hasSongsHere
    }

    @ViewBuilder
    private func cell(_ album: IndexAlbum, _ key: String, playing: String?, files: [String: AlbumFilesEntry]?) -> some View {
        let download = downloads.album(id: album.id)
        Group {
            // (C1) by key, so a column put in never moves another's cell - (Albums' Format, Quality and Size) the key of the
            // columns drawn, the files' three left out on an older server
            switch key {
            case "album":
                HStack(spacing: 8) {
                    LibraryCover(id: album.coverArt, pixels: CoverSize.row)
                        .frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))
                        .clipShape(DWCorners.coverShape)
                        .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                        .accessibilityHidden(true)
                    Text(album.name ?? "")
                        // (U6b, Q12) the whole title under the pointer, however narrow the column
                        .help(album.name ?? "")
                    // (R2's review) the album playing (Albums.dc.html's a.playing): the accent's ▶, read from the
                    // player, never a play
                    if playing == album.id {
                        SharpSymbol(.play)
                            .foregroundStyle(DWPalette.acc)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(LibraryColumnWords.playing)
                    }
                    if server.access.hasLibrary && library.marks.isNew(album) { LibraryNewMark() }
                }
            case "artist":
                HStack(spacing: 4) {
                    Text(album.artist ?? "")
                        // (U6b's review, Q12) the whole artist under the pointer, however narrow the column
                        .help(album.artist ?? "")
                    // the download mark at the artist's end, as the rows before R2 had it
                    if let mark = DownloadWords.mark(download) {
                        DownloadMark(mark: mark, fraction: DownloadWords.Mark.fraction(download),
                                     font: Typeface.symbol(.caption2))
                            .fixedSize()
                    }
                }
                .foregroundStyle(DWPalette.t2)
            case "year":
                Text(album.year.map { (year: Int) -> String in String(year) } ?? "")
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
            case "genre":
                // (C1, Q12) the whole genre under the pointer, however narrow the column
                Text(album.genre ?? "")
                    .help(album.genre ?? "")
                    .foregroundStyle(DWPalette.t2)
            case "songs":
                Text(ArtistTotals.number(album.songCount))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
            case "length":
                MacReadout(words: MacColumnFacts.length(album))
            // blank while nothing is kept for the scope, and for an album the answer doesn't name
            case "format":
                readout(AlbumFilesWords.format(files?[album.id]))
            case "quality":
                readout(AlbumFilesWords.quality(files?[album.id]))
            case "size":
                MacReadout(words: AlbumFilesWords.size(files?[album.id]))
            case "plays":
                MacReadout(words: MacAlbumFacts.plays(album.playCount))
            case "lastPlayed":
                Text(ArtistTotals.lastPlayedWords(ArtistTotals.playedAt(album), now: now))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
            default:
                Text(ArtistTotals.lastPlayedWords(MacColumnFacts.addedAt(album), now: now))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
            }
        }
        .opacity(notHere(download) ? DWPalette.off : 1)
    }

    /// Grid: the albums' tiles, as the Mac drew them before R2 (MacFrame.tileMin wide at least) - (U6b) a click on a
    /// tile's words selects it and a double-click there opens it (MacTileWords), drawn selected as dw.css's `.mtile.on`;
    /// (7 Dec) its cover's the same, the tile's own click; its ▶ plays (U3a), a right-click is its menu and leaves the
    /// selection as it is (as a row's). With VoiceOver on, a tile's action opens it, as before. The ground between and
    /// under the tiles is a plain click's that lets the selection go (MacListGround), as Escape does.
    private func tiles(_ rows: [IndexAlbum]) -> some View {
        let personal = server.access.hasLibrary
        let marks = library.marks
        return ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(MacFrame.tileMin)), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(rows) { (album: IndexAlbum) in
                    let download = downloads.album(id: album.id)
                    let on = selected == album.id
                    LibraryTile(album: album, isNew: personal && marks.isNew(album), download: download,
                                dimmed: notHere(download), selected: on) {
                        // (U6b, answer 2 (a)) VoiceOver's activation opens, as before; a click on the words selects
                        if voiceOver { open(album) } else { selected = album.id }
                    }
                    .modifier(MacTileWords(key: album.id, selected: on, hover: pointer, play: true) { open(album) })
                    // (U6b, Q12) the whole title under the pointer - (7 Dec) over the cover too, which has none of
                    // its own
                    .help(album.name ?? "")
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

    /// The status bar's facts: the albums listed and their songs, and the selection.
    private func status(_ rows: [IndexAlbum]) -> [String] {
        let songs = rows.reduce(0) { (sum: Int, album: IndexAlbum) -> Int in sum + max(album.songCount ?? 0, 0) }
        var items = [ArtistTotals.albums(rows.count), ArtistTotals.songs(songs)]
        if selectedAlbum(rows) != nil { items.append(ArtistTotals.oneSelected) }
        return items
    }

    // MARK: doing

    /// An album opened (a double-click, Return - (U6b) a double-click on a tile's words, VoiceOver's activation of a
    /// tile): its page, the New mark gone - not one with nothing on this Mac while deadwax can't be reached.
    private func open(_ album: IndexAlbum) {
        guard !notHere(downloads.album(id: album.id)) else { return }
        library.opened(album)
        navigation.open(.album(AlbumRoute(album)))
    }

    /// The selected album asked for, as its page asks - its songs Play's once they come; none with nothing selected.
    /// The album the selection leaves is let go (`leave`) - and one whose answer came only after the selection had
    /// left it (its albumShown late) is let go then.
    private func choose(_ album: IndexAlbum?) async {
        guard let album else {
            leave()
            return
        }
        let model: AlbumModel
        if let chosen, chosen.route.id == album.id {
            model = chosen
        } else {
            leave()
            model = AlbumModel(route: AlbumRoute(album))
        }
        model.online = reachability.online
        chosen = model
        await model.load(key: "\(server.person)|\(album.id)", client: server.client, personal: false, player: player,
                         downloads: downloads,
                         kept: KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library))
        if chosen !== model { player.albumLeft(id: album.id) }
    }

    /// (R2's review) The album the selection left: its levels no longer wanted for it (PlayerModel.albumLeft), each
    /// albumShown its answer made paired, as its page's leaving pairs its own.
    private func leave() {
        guard let chosen else { return }
        player.albumLeft(id: chosen.route.id)
        self.chosen = nil
    }

    /// What Play takes: the selected album's songs, once in hand - offline, those on this Mac - (U6b) in Grid as in List.
    private var playable: [Song] {
        guard let chosen, chosen.route.id == selected else { return [] }
        guard !reachability.online || chosen.goneButHere else { return chosen.songs }
        return OfflineAlbum.playable(chosen.songs, here: downloads.isHere)
    }

    /// Play: the selected album from its first song, in the tap - the songs already in hand, nothing awaited.
    private func play() {
        let songs = playable
        guard let album = chosen?.album, !songs.isEmpty else { return }
        player.play(songs: songs, album: album, at: nil)
    }

    /// Whose Shuffle: the Library's, or the collection's (All songs') for the collection's albums with a library of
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
