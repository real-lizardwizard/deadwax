import DeadwaxCore
import SwiftUI

/// Downloaded on the Mac (the redesign, slice R9 - Downloaded.dc.html; notes/ios.md "The redesign, slice R9"): what is
/// on this Mac, as a column list under the page's toolbar - the sidebar's Downloaded, and This Mac's Show Downloaded.
///
/// - The toolbar: Albums | Playlists (the drawing's segments; its Songs has no list of its own here, and its Play and
///   Shuffle are an album's page's), Remove all… - Settings > Downloads' own question and call (DownloadModel.removeAll),
///   asked first, said once done - and (R9's review) Find at its end, 230 wide, as the Albums page's: every word typed
///   in an album's name or artist, a playlist's name (MacDownloaded.finds).
/// - (R9's review) Over the albums, the first ask (FirstAskCard, the phone's Downloaded's own: Download your library?),
///   once deadwax has answered with albums of the Library's, while nothing is typed into Find.
/// - The list (MacColumnList, Core's MacDownloaded columns at the drawing's widths): Album (its cover and name), Artist,
///   Songs ("7 of 13" when not all of it is here), Size, and On this Mac - the meter and its line while it downloads,
///   amber while some of it didn't, else the day its last song came (today, yesterday, 4 days ago, 21 Nov - read against
///   a `now` taken again at a day's change). Playlists: Playlist, Songs, Size, On this Mac. Every row and number is
///   DownloadShelf's - the records Settings > Downloads draws - albums that are coming first, then those that didn't
///   come, then those here, largest first. A click selects, a double-click or Return opens the album's (the
///   playlist's) page; a right-click is that page's •••'s items (AlbumRightClick, PlaylistRightClick), Remove Download
///   among them. Its rows as tall as View > Row Size says, the cover with them.
/// - (U5c, notes/ios.md "Sorting from the header (U5c)") Every column sorts from its header, each tab its own order kept
///   on this Mac (`orders`); On This Mac, Coming First - the order above - until one is clicked, and Here First its
///   reverse: here, then didn't come, then coming, each as before beneath.
/// - The status bar: the albums, songs and size here, how many are downloading, and the free space (MacDownloaded's).
///
/// Progress moves while the page shows (DownloadModel.followProgress), as on Settings > Downloads.
struct MacDownloadedPage: View {
    var tab: MacDownloaded.Tab = .albums

    @Environment(DownloadModel.self) private var downloads
    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(AppNavigation.self) private var navigation
    @Environment(LibraryModel.self) private var library
    @Environment(Reachability.self) private var reachability
    /// (The Mac's Row Size) The cover grows with the rows.
    @Environment(\.macRowSize) private var rowSize
    @State private var shown: MacDownloaded.Tab = .albums
    @State private var selected: String?
    /// (U6a) One more each time Find hands the tab's list the keyboard (Return, ↓).
    @State private var focusAsked = 0
    /// Find's words - the page's own, let go with a change of tab.
    @State private var typed = ""
    @State private var askingRemoveAll = false
    @State private var free: Int64? = DownloadStore.freeSpace()
    /// The day On this Mac is read against: taken again at a day's change.
    @State private var now = ArtistTotals.now()
    /// (U5c) Each tab's order from the header, kept on this Mac (one value, the tab in it - U5): On This Mac, coming
    /// first - today's order - until a header is clicked.
    @AppStorage(MacListOrders.Downloaded.storageKey) private var orders = ""
    /// (U5c) Each tab's rows' places in its order, made once per rows, their facts in the sorted column and order -
    /// never as the page is drawn.
    @State private var sortingAlbums = MacListOrders.Kept<SortedKey, [Int]>()
    @State private var sortingPlaylists = MacListOrders.Kept<SortedKey, [Int]>()

    /// (U5c) What a tab's places in its order are made from: its rows' ids in today's order (and Find's), their facts
    /// in the sorted column, and the order.
    struct SortedKey: Equatable {
        let ids: [String]
        let facts: [MacListOrders.Fact]
        let sorted: MacColumns.Sorted
    }

    init(tab: MacDownloaded.Tab = .albums) {
        self.tab = tab
        _shown = State(initialValue: tab)
    }

    var body: some View {
        let shelf = DownloadShelf(downloads, server: server)
        let albums = Self.albums(shelf)
        let playlists = Self.playlists(shelf)
        MacPage {
            tools(shelf)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                // the phone's Downloaded's first ask, over the albums
                if shown == .albums, !Find.finding(typed), reachability.online,
                   library.albums(library.scope)?.albums.isEmpty == false {
                    FirstAskCard(macRoom: EdgeInsets(top: 16, leading: 22, bottom: 0, trailing: 22))
                }
                content(albums: albums, playlists: playlists)
            }
        }
        .macStatus(status(shelf, listed: shown == .albums ? !albums.isEmpty : !playlists.isEmpty))
        .onChange(of: shown) { _, _ in
            selected = nil
            typed = ""
        }
        .task { await downloads.followProgress() }
        .task(id: downloads.bytesHere) { free = DownloadStore.freeSpace() ?? free }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = ArtistTotals.now()
        }
        .onAppear { now = ArtistTotals.now() }
    }

    // MARK: the toolbar

    @ViewBuilder private func tools(_ shelf: DownloadShelf) -> some View {
        DWSegmented(options: MacDownloaded.Tab.allCases,
                    words: { (tab: MacDownloaded.Tab) -> String in MacDownloaded.tabWords(tab) },
                    chosen: $shown, spoken: DownloadWords.downloadedHeader, large: true)
        Spacer(minLength: 8)
        Button(MacDownloaded.removeAll.titled) { askingRemoveAll = true }
            .buttonStyle(DWButtonStyle())
            .disabled(shelf.isEmpty || downloads.storeProblem != nil)
            .confirmationDialog(DownloadWords.removeAllTitle, isPresented: $askingRemoveAll, titleVisibility: .visible) {
                Button(DownloadWords.removeAll.titled, role: .destructive) {
                    downloads.removeAll()
                    player.say(DownloadWords.removedAll)
                }
                Platform.dialogCancel()
            } message: {
                Text(shelf.removeAllMessage(downloads, server: server))
            }
        // (U6a) the page's Find: ⌘F's here, and Return and ↓ hand the tab's list its keyboard - nothing found, and the
        // field keeps the cursor
        DWField(prompt: shown == .albums ? LibraryWords.findPlaceholder : LibrarySwitchWords.findPlaylists, text: $typed,
                find: FindHooks {
                    guard downloads.storeProblem == nil, finds(shelf) else { return false }
                    focusAsked += 1
                    return true
                })
            .frame(width: 230)
    }

    // MARK: the rows

    /// An album's row: what DownloadShelf's sections hold of it, one row however many of them it is in.
    struct AlbumRow: Identifiable {
        enum Standing {
            case going(line: String, fraction: Double?)
            case failed(String)
            case here([Int64?])
        }

        let id: String
        let album: Album?
        var songs = ""
        /// (U5c) Its songs here, as Songs counts them first - nil for one with none here yet.
        var here: Int?
        var bytes: Int64?
        var state: Standing

        /// (U5c) Its group in On This Mac: coming, didn't come, here.
        var group: MacListOrders.Downloaded.Group {
            switch state {
            case .going: return .coming
            case .failed: return .failed
            case .here: return .here
            }
        }

        /// (U5c) Its fact in a column, as the column draws it.
        func fact(_ key: String) -> MacListOrders.Fact {
            switch MacDownloaded.Column(rawValue: key) {
            case .name: return .words(album?.name)
            case .artist: return .words(album?.artist)
            case .songs: return .number(here.map(Double.init))
            case .size: return .number(bytes.map(Double.init))
            case .here: return .group(group.rawValue)
            case nil: return .group(0)
            }
        }
    }

    struct PlaylistRow: Identifiable {
        let id: String
        let name: String
        let coverArt: String?
        var songs = ""
        /// (U5c) Its songs here - nil for one with none here yet.
        var here: Int?
        var bytes: Int64?
        /// Its line and meter while songs of it are to come.
        var going: (line: String, fraction: Double?)?

        /// (U5c) Its fact in a column, as the column draws it - On This Mac coming, else here.
        func fact(_ key: String) -> MacListOrders.Fact {
            switch MacDownloaded.Column(rawValue: key) {
            case .name: return .words(name)
            case .songs: return .number(here.map(Double.init))
            case .size: return .number(bytes.map(Double.init))
            case .here: return .group((going == nil ? MacListOrders.Downloaded.Group.here : .coming).rawValue)
            case .artist, nil: return .group(0)
            }
        }
    }

    /// The albums: coming first, then those that didn't come, then those here, largest first - each once, its songs and
    /// size those here.
    static func albums(_ shelf: DownloadShelf) -> [AlbumRow] {
        var order: [String] = []
        var rows: [String: AlbumRow] = [:]
        for going in shelf.downloading where rows[going.id] == nil {
            order.append(going.id)
            rows[going.id] = AlbumRow(id: going.id, album: going.album,
                                      state: .going(line: going.line, fraction: going.fraction))
        }
        for failed in shelf.failed where rows[failed.id] == nil {
            order.append(failed.id)
            rows[failed.id] = AlbumRow(id: failed.id, album: failed.album,
                                       state: .failed(DownloadWords.didntDownload(failed.records.count)))
        }
        for here in shelf.downloaded {
            if rows[here.id] == nil {
                order.append(here.id)
                rows[here.id] = AlbumRow(id: here.id, album: here.album, state: .here(here.doneAt))
            }
            rows[here.id]?.songs = MacDownloaded.songs(here: here.songs, of: here.total)
            rows[here.id]?.here = here.songs
            rows[here.id]?.bytes = here.bytes
        }
        return order.compactMap { (id: String) -> AlbumRow? in rows[id] }
    }

    /// The downloaded playlists: coming first, then those here - each once.
    static func playlists(_ shelf: DownloadShelf) -> [PlaylistRow] {
        var order: [String] = []
        var rows: [String: PlaylistRow] = [:]
        for going in shelf.playlistsGoing where rows[going.id] == nil {
            order.append(going.id)
            rows[going.id] = PlaylistRow(id: going.id, name: going.name, coverArt: going.coverArt,
                                         going: (going.line, going.fraction))
        }
        for here in shelf.playlistsHere {
            if rows[here.id] == nil {
                order.append(here.id)
                rows[here.id] = PlaylistRow(id: here.id, name: here.name, coverArt: here.coverArt)
            }
            rows[here.id]?.songs = MacDownloaded.songs(here: here.songs, of: here.total)
            rows[here.id]?.here = here.songs
            rows[here.id]?.bytes = here.bytes
        }
        return order.compactMap { (id: String) -> PlaylistRow? in rows[id] }
    }

    // MARK: the order (U5c)

    /// A tab's order: the one kept for it, else today's.
    private func order(_ tab: MacDownloaded.Tab) -> MacColumns.Sorted {
        MacListOrders.Downloaded.order(orders, tab: tab)
    }

    /// A tab's header: the arrow on its order's column, and a column's click choosing the next - kept for that tab.
    private func listSort(_ tab: MacDownloaded.Tab) -> MacListSort {
        let kinds = MacListOrders.Downloaded.kinds(tab)
        return MacListSort(kinds: kinds, sorted: order(tab), clicked: { (key: String) -> Void in
            guard let kind = kinds[key] else { return }
            let next = MacListOrders.clicked(key, kind: kind, now: order(tab))
            orders = MacListOrders.Downloaded.written(orders, tab: tab, next)
        })
    }

    /// Rows in their tab's order - today's (On This Mac, coming first) as they come; any other, their places made
    /// once (`kept`), ties in today's order.
    private static func ordered<Row: Identifiable>(_ rows: [Row], by sorted: MacColumns.Sorted,
                                                   kept: MacListOrders.Kept<SortedKey, [Int]>,
                                                   fact: (Row, String) -> MacListOrders.Fact) -> [Row] where Row.ID == String {
        guard sorted != MacListOrders.Downloaded.standing else { return rows }
        let facts = rows.map { (row: Row) -> MacListOrders.Fact in fact(row, sorted.key) }
        let places = kept.value(SortedKey(ids: rows.map(\.id), facts: facts, sorted: sorted)) {
            MacListOrders.order(facts, sorted.direction)
        }
        return places.map { (place: Int) -> Row in rows[place] }
    }

    private func columns(_ tab: MacDownloaded.Tab) -> [MacListColumn] {
        MacDownloaded.columns(tab).map { (column: MacDownloaded.Column) -> MacListColumn in
            MacListColumn(title: MacDownloaded.title(column, tab: tab, device: Platform.device),
                          width: MacDownloaded.width(column), key: column.rawValue)
        }
    }

    /// (U5a) A tab's list in what this Mac keeps: the two tabs apart.
    private static func list(_ tab: MacDownloaded.Tab) -> String {
        "downloaded.\(tab.rawValue)"
    }

    /// (U6a) Find finds a row of the tab shown - read as Find's Return is pressed, never as the page is drawn.
    private func finds(_ shelf: DownloadShelf) -> Bool {
        if shown == .albums {
            return Self.albums(shelf).contains { (row: AlbumRow) -> Bool in
                MacDownloaded.finds(typed, name: row.album?.name, artist: row.album?.artist)
            }
        }
        return Self.playlists(shelf).contains { (row: PlaylistRow) -> Bool in MacDownloaded.finds(typed, name: row.name) }
    }

    @ViewBuilder private func content(albums all: [AlbumRow], playlists allPlaylists: [PlaylistRow]) -> some View {
        // (U5c) what Find finds, in the tab's order
        let albums = Self.ordered(all.filter { (row: AlbumRow) -> Bool in
            MacDownloaded.finds(typed, name: row.album?.name, artist: row.album?.artist)
        }, by: order(.albums), kept: sortingAlbums) { (row: AlbumRow, key: String) -> MacListOrders.Fact in row.fact(key) }
        let playlists = Self.ordered(allPlaylists.filter { (row: PlaylistRow) -> Bool in
            MacDownloaded.finds(typed, name: row.name)
        }, by: order(.playlists), kept: sortingPlaylists) { (row: PlaylistRow, key: String) -> MacListOrders.Fact in
            row.fact(key)
        }
        if let problem = downloads.storeProblem {
            ErrorNote(text: DownloadWords.storeUnreadable(Platform.device), detail: problem)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.amberText)
                .padding(22)
        } else if shown == .albums ? (albums.isEmpty && !all.isEmpty) : (playlists.isEmpty && !allPlaylists.isEmpty) {
            // Find found none of them
            Text(shown == .albums ? Find.noMatchText("albums", typed: typed) : LibrarySwitchWords.noPlaylistMatch(typed))
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(22)
        } else if shown == .albums ? albums.isEmpty : playlists.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(shown == .albums ? DownloadWords.nothingYet : PlaylistDownloadWords.noneYet)
                    .font(Typeface.Mac.text(.base))
                    .foregroundStyle(DWPalette.text)
                Text(shown == .albums ? DownloadWords.nothingYetHow : PlaylistDownloadWords.noneYetHow(Platform.device))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(22)
            .accessibilityElement(children: .combine)
        } else if shown == .albums {
            let tab = MacDownloaded.Tab.albums
            let shownColumns = MacDownloaded.columns(tab)
            // (U5c) its order from the header, every titled column - the tab's own; (U6a) its rows named for type to
            // select, its selection one Escape lets go, Find's Return its keyboard - both tabs
            MacColumnList(columns: columns(tab), rows: albums, key: Self.list(tab), hideable: true, sort: listSort(tab),
                          named: { (row: AlbumRow) -> String in row.album?.name ?? "" }, letsGo: true,
                          focusAsked: focusAsked, selected: $selected,
                          open: { (row: AlbumRow) -> Void in open(row) },
                          menu: { (row: AlbumRow) -> ModifiedContent<AlbumRightClick, FullSizeAction> in
                              // (U7a) and its cover's VoiceOver action, Show Cover Full Screen
                              AlbumRightClick(route: route(row))
                                  .concat(FullSizeAction(source: .navidrome(row.album?.coverArt ?? ""),
                                                         album: row.album?.name ?? "", artist: row.album?.artist ?? ""))
                          }
            ) { (row: AlbumRow, column: Int) in
                if shownColumns.indices.contains(column) { cell(row, shownColumns[column]) }
            }
        } else {
            let tab = MacDownloaded.Tab.playlists
            let shownColumns = MacDownloaded.columns(tab)
            MacColumnList(columns: columns(tab), rows: playlists, key: Self.list(tab), hideable: true, sort: listSort(tab),
                          named: { (row: PlaylistRow) -> String in row.name }, letsGo: true, focusAsked: focusAsked,
                          selected: $selected,
                          open: { (row: PlaylistRow) -> Void in navigation.open(.playlist(PlaylistRoute(id: row.id))) },
                          menu: { (row: PlaylistRow) -> PlaylistRightClick in
                              PlaylistRightClick(route: PlaylistRoute(id: row.id))
                          }
            ) { (row: PlaylistRow, column: Int) in
                if shownColumns.indices.contains(column) { cell(row, shownColumns[column]) }
            }
        }
    }

    private func route(_ row: AlbumRow) -> AlbumRoute {
        row.album.map { (album: Album) -> AlbumRoute in AlbumRoute(album) } ?? AlbumRoute(id: row.id)
    }

    private func open(_ row: AlbumRow) {
        navigation.open(.album(route(row)))
    }

    @ViewBuilder private func cell(_ row: AlbumRow, _ column: MacDownloaded.Column) -> some View {
        switch column {
        case .name:
            HStack(spacing: 8) {
                CoverImage(id: row.album?.coverArt, size: CGFloat(rowSize.cover))
                    .frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))
                    .clipShape(DWCorners.coverShape)
                    .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                    .accessibilityHidden(true)
                    // (U7a) a click on the cover shown opens it full size, and doesn't select the row
                    .coverClick(.navidrome(row.album?.coverArt ?? ""), album: row.album?.name ?? "",
                                artist: row.album?.artist ?? "")
                Text(row.album?.name ?? PlayerWords.untitled)
                    // (U6b, Q12) the whole words under the pointer, however narrow the column
                    .help(row.album?.name ?? PlayerWords.untitled)
            }
        case .artist:
            Text(row.album?.artist ?? "")
                .foregroundStyle(DWPalette.t2)
                // (U6b's review, Q12) the whole artist under the pointer, however narrow the column
                .help(row.album?.artist ?? "")
        case .songs:
            Text(row.songs)
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case .size:
            Text(row.bytes.map { (bytes: Int64) -> String in Bytes.words(bytes) } ?? "")
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case .here:
            switch row.state {
            case .going(let line, let fraction):
                going(line: line, fraction: fraction)
            case .failed(let words):
                Text(words)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.amberText)
            case .here(let doneAt):
                Text(MacDownloaded.when(doneAt, now: now))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
            }
        }
    }

    @ViewBuilder private func cell(_ row: PlaylistRow, _ column: MacDownloaded.Column) -> some View {
        switch column {
        case .name:
            HStack(spacing: 8) {
                PlaylistCover(id: row.coverArt, side: CGFloat(rowSize.cover), pixels: CoverSize.row)
                    .frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))
                    .clipShape(DWCorners.coverShape)
                    .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                    .accessibilityHidden(true)
                Text(row.name)
                    // (U6b, Q12) the whole words under the pointer, however narrow the column
                    .help(row.name)
            }
        case .artist:
            EmptyView()
        case .songs:
            Text(row.songs)
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case .size:
            Text(row.bytes.map { (bytes: Int64) -> String in Bytes.words(bytes) } ?? "")
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        case .here:
            if let going = row.going {
                self.going(line: going.line, fraction: going.fraction)
            } else {
                DWChip(words: MacAlbumFacts.Words.onDevice(Platform.device))
            }
        }
    }

    /// On this Mac while it downloads: the meter while songs of it fetch, and its line.
    private func going(line: String, fraction: Double?) -> some View {
        HStack(spacing: 8) {
            if let fraction {
                DWMeter(fraction: fraction)
                    .frame(width: 48)
            }
            Text(line)
                .font(Typeface.Mac.text(.label))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
        }
    }

    // MARK: the status bar

    /// (U5c's review) And, after the counts, the shown tab's order while nothing else names it: one that isn't On This
    /// Mac, Coming First (today's, named nowhere), its column hidden - read from the order kept and the tab's hidden
    /// columns alone, while the tab lists anything.
    private func status(_ shelf: DownloadShelf, listed: Bool) -> MacStatusItems.Items {
        let said: (leading: [String], trailing: [String])
        if shown == .albums {
            said = MacDownloaded.status(albums: shelf.albumsHere, songs: shelf.songsHere, bytes: downloads.bytesHere,
                                        downloading: shelf.downloading.count, free: free, device: Platform.device)
        } else {
            let here = shelf.playlistsHere
            said = MacDownloaded.playlistsStatus(playlists: here.count,
                                                 songs: here.reduce(0) { (sum: Int, row: DownloadShelf.PlaylistLine) -> Int in sum + row.songs },
                                                 bytes: here.reduce(Int64(0)) { (sum: Int64, row: DownloadShelf.PlaylistLine) -> Int64 in sum + row.bytes },
                                                 free: free, device: Platform.device)
        }
        let outOfSight = listed ? unseenOrder(shown).map { (words: String) -> [String] in [words] } ?? [] : []
        return MacStatusItems.Items(leading: said.leading + outOfSight, trailing: said.trailing)
    }

    /// The tab's order in the status bar's words while nothing else names it (Core's MacListOrders.unseen).
    private func unseenOrder(_ tab: MacDownloaded.Tab) -> String? {
        MacListOrders.unseen(order(tab), standing: MacListOrders.Downloaded.standing, popUp: false,
                             kinds: MacListOrders.Downloaded.kinds(tab),
                             hidden: { () -> Set<String> in MacColumnStore.shared.kept(Self.list(tab)).hidden },
                             title: { (key: String) -> String in
                                 MacDownloaded.Column(rawValue: key).map { (column: MacDownloaded.Column) -> String in
                                     MacDownloaded.title(column, tab: tab, device: Platform.device)
                                 } ?? ""
                             })
    }
}
