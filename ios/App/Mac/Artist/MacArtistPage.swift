import DeadwaxCore
import SwiftUI

/// An artist's page on the Mac (the redesign, slice R6 - Artist.dc.html; notes/ios.md "The redesign, slice R6: an
/// artist"), drawn in ArtistView's place by MacArtist.page(for:): ArtistView keeps the page's model and every ask, wait
/// and letting go, and hands this its rows and its calls (ArtistDesk) - so the Mac draws and does nothing the phone's
/// page doesn't.
///
/// - The toolbar (.bar): Play (the accent's), Shuffle, the groove and Studio only | Everything once their discography is
///   asked (who they are known, deadwax in reach) - and after it (A2 - notes/ios.md "Singles & EPs on the artist page
///   (A2)") the Singles & EPs checkbox, in both of the toolbar's fits; at its end the managers' Artist images…, Move
///   albums… and Which artist is this? - each only as the phone offers it (ArtistManage.offered: its permission,
///   deadwax in reach). Where
///   they don't fit (a window of 880) the three fold into a •••. The drawing's ‹ Artists is the window's own back.
///   (Pins, 27 Nov) **Pin** last, reading "Pinned" and lit once pinned (MacPinButton) - folded, Pin or Unpin in the •••.
/// - The band (559): their round picture (88), their name (.h1), who they are on MusicBrainz ("Group · Sydney · since
///   1973"), their listeners on Last.fm, who they are chosen here - and at its end the chips: "6 in your library", "10
///   more to get" (ArtistPageFacts.chips). (About at the top, 2 Dec - notes/ios.md "About at the top (2 Dec)") Under the
///   name's lines, the drawing's description: slice A4's About, at the page's foot until then - its heading, Wikidata's
///   line, three lines and More, the link - or the room it takes while it comes (AboutPlace), the band growing to hold
///   it. Only while the page draws theirs (`standing`): never beside a failure.
/// - The page is one lazy stack in one scroll view (R6's review): each list a section of it (MacColumnList's `flow`),
///   its rows made only as they come into view - and only then their covers asked, so Everything's hundreds ask a
///   screenful, never past the relay's 64 under way. The page hears ↑ ↓ Home End and Return for the list a click last
///   went to, and brings the row selected into its own view (`pressed`, `keep`).
/// - Top Songs (560): A1's, all ten, in a list of the Mac's own (MacColumnList: #, Title with its cover, Album) - (T1,
///   10 Dec) first under the band, always: an answer later than the wait goes in there too, eased, once its place is
///   on screen (TopSongsMark, read back to the page through `desk.placeAbove`), as the phone's page has it; "From
///   Last.fm" under it. A double-click or Return plays every top song you have from
///   that one, as TopSongRow's tap (ArtistView's playTop) - or, for one you don't have, opens the album you don't have
///   (openTop, the spinner in its row while it's asked); a right-click on one you have is the song's •••. A row whose
///   songs aren't in hand waits, doing nothing; one not on this Mac while deadwax can't be reached is dimmed.
/// - The discography (561, MacColumnList at View > Row Size's height): Album (its cover and title), Year, (A2,
///   ArtistSingles.dc.html) Type - groupKind's words, "Album", "Single", "Live ep", empty for an album of yours none of
///   MusicBrainz's groups claims - Songs, In your library (the chip, and the album's format - Album info's Format of
///   its songs in hand - or "2 pressings" for one of theirs the library holds, "not in your library" for one nobody
///   holds) and the buttons: Play and Open an album you
///   have, Get one nobody holds (ArtistPageFacts.offersGet - and only for someone who may get albums: else Open), Open
///   one of theirs the library holds. A double-click or Return opens the row - a double-click on its buttons is
///   theirs alone (`controls`); a right-click on an album you have is its page's •••. VoiceOver reads a row as one,
///   its buttons its actions (`voice`). While deadwax can't be reached an album with nothing on this Mac is dimmed and
///   does nothing. Over it "Albums", the phone's heading, and at its end (Last.fm, slice A2) the albums' order - a
///   pop-up, "Newest first" or "Most played" (AlbumOrderItems, the phone's items), its room held while Last.fm's answer
///   may yet offer Most played; in Most played order each row's plays ("4.1M plays") at the end of In your library, and
///   in what VoiceOver reads of it. Under it MusicBrainz's word (ArtistTheirFoot). (U5c, notes/ios.md "Sorting from
///   the header (U5c)") Every titled column sorts from its header, joined to that pop-up: Year, Newest First is Newest
///   first, chosen there - shared with the phone - and any other (Album, Year Oldest First, Songs, In Your Library -
///   yours first, the rest after) is this Mac's own for every artist, kept beside it (`macOrder`) and ticked at the
///   pop-up's foot under a line; choosing either item above drops it. Where the pop-up isn't drawn the arrow alone says
///   the order; a sort leaves the page where it is (the list flows in it).
/// - Your most played (560; "Most played" until slice A2 - James, 26 Nov: so it never reads as the albums' order): the
///   songs of their albums you have played most (MostPlayedSongs) - each song once across its pressings, its plays its
///   most-played take's, the number its album's page shows under Plays - in the same list with Plays at its end. A
///   double-click or Return plays the list from the song (playMost); a right-click is its •••.
/// - (Last.fm, slice A2) Similar Artists, at the page's foot: the phone's tiles (SimilarArtistTile) in the Mac's faces,
///   one row that a trackpad scrolls sideways, four always in view at the narrowest page - and past four See All, the
///   phone's grid (SimilarArtistsScreen), where a mouse reaches every one. A click opens their page, or their
///   MusicBrainz page; no right-click (a tile has no •••). "From Last.fm" under it.
/// - The status bar: "16 albums", (A2) "58 singles and EPs" once the switch is on and answered, "6 in your library"
///   (every row listed), "59 songs". The drawing's "MusicBrainz asked 4 minutes ago" is left out (the page keeps no time
///   for its answer).
/// - (A4b - notes/ios.md "The artist's own search on the Mac, A4b (10 Dec)") The page's own search: its box last in the
///   toolbar, after what folds (MacArtistFindBox); with words in it the switches dimmed (`switchesOff`) and, under the
///   band, what it found in place of the page - the discography's own table, then Search's song rows
///   (MacArtistFoundSongs).
struct MacArtistPage: View {
    let desk: ArtistDesk

    @Environment(DownloadModel.self) private var downloads
    /// (The Mac's Row Size) The rows' height, which the discography's table adds up as MacColumnList draws them.
    @Environment(\.macRowSize) private var rowSize
    /// The discography's row selected, by its key - and Top Songs' and Most played's.
    @State private var selected: String?
    @State private var selectedTop: String?
    @State private var selectedMost: String?
    /// (R6's review) The list the keys move through - the one a click last went to - and the page's width, which the
    /// lists' columns are laid over.
    @State private var keysFor: Table?
    @FocusState private var keysHere: Bool
    @State private var width: Double = 0
    /// (U6a) The word typed so far on the page - held, never drawn from.
    @State private var word = MacTypedWord()
    /// (U6a) The page's height in the window: its ground reaches its foot.
    @State private var tall: Double = 0
    /// (U5c) The discography's Mac-only order - a header's that the Albums heading's pop-up doesn't name,
    /// "songs:descending" - kept on this Mac for every artist, beside the shared order (AlbumOrder), never read by a
    /// phone: "" for none.
    @AppStorage(MacListOrders.Discography.storageKey) private var macOrder = ""
    /// (U5c) The discography's places in the Mac-only order, made once per rows, their facts in its column and order -
    /// never as the page is drawn.
    @State private var sorting = MacListOrders.Kept<SortedKey, [Int]>()
    /// (A4b) The box's cursor; the albums found's row selected, and the songs table's - its selection, Return and pointer
    /// Search's own (MacSearchTable); one more each time the box hands the keyboard over (Return, ↓).
    @FocusState private var boxHere: Bool
    @State private var selectedFound: String?
    @State private var songs = MacSearchTable()
    @State private var keysAsked = 0

    /// The page's lists, by name: their rows' keys in the page's scroll view (MacListFlow), and the keys'. (A4b) The
    /// albums and the songs the box found too.
    private enum Table: String {
        case top, discography, most, found, songs
    }

    /// (U5c) What the discography's places in a Mac-only order are made from: its rows' keys in the page's order, their
    /// facts in the sorted column, and the order.
    struct SortedKey: Equatable {
        let ids: [String]
        let facts: [MacListOrders.Fact]
        let mac: MacColumns.Sorted
    }

    /// The discography's buttons' column: a double-click there is theirs, never the row's.
    static let buttonsColumn = 5

    /// The discography's columns (Artist.dc.html's .cols): Album and In your library share what the others leave - its
    /// 250 for In your library shared, so a window of 880 keeps both readable. (A2, ArtistSingles.dc.html) Type after
    /// Year, 120 wide, which R6 had left out while the page listed albums alone. What a Mac keeps of these is by key
    /// (MacColumns.Kept), the order the page's own: a Mac that kept its columns before A2 has Type shown here, after
    /// Year, at 120 (SinglesAndEPsTests.columnsSavedBeforeA2ComeBackWithTypeAfterYear).
    static let columns = [
        MacListColumn(title: ArtistPageFacts.Words.album, width: .flexible, key: "album"),
        MacListColumn(title: ArtistPageFacts.Words.year, width: .fixed(Drawn.year), key: "year"),
        MacListColumn(title: ArtistPageFacts.Words.type, width: .fixed(Drawn.type), key: "type"),
        MacListColumn(title: ArtistPageFacts.Words.songs, width: .fixed(Drawn.songs), key: "songs"),
        MacListColumn(title: ArtistPageFacts.Words.inYourLibrary, width: .flexible, key: "inYourLibrary"),
        MacListColumn(title: ArtistPageFacts.Words.actions, width: .fixed(Drawn.actions), key: "actions"),
    ]

    /// Top Songs' columns (an album page's song rows, Album.dc.html's): the rank, the song with its cover, its album -
    /// the two sharing what the rank leaves. Most played's the same, with Plays at the end as the album page's.
    static let topColumns = [
        MacListColumn(title: MacAlbumFacts.Words.number, width: .fixed(Drawn.number), key: "number"),
        MacListColumn(title: MacAlbumFacts.Words.title, width: .flexible, key: "title"),
        MacListColumn(title: ArtistPageFacts.Words.album, width: .flexible, key: "album"),
    ]
    static let mostColumns = topColumns + [MacListColumn(title: MacAlbumFacts.Words.plays, width: .fixed(Drawn.plays),
                                                         key: "plays")]

    /// The drawing's numbers: the band 132 tall at least, its picture 88 and 18 from the words, 22 in; the page's
    /// sections 22 in, 20 under each, a section's heading 18 above its list and 8 over it; the columns' widths. (About
    /// at the top's review) The picture where the drawing sets it against the name: 22 under the band's top (its 132
    /// centring the 88), and its centre 12 under the name's lines' own - the drawing's picture is centred on those lines
    /// and About's one line under them (8 above it, 12 at 1.35) - whatever About holds, so nothing above About moves.
    enum Drawn {
        static let band: CGFloat = 132
        static let picture: CGFloat = 88
        static let bandTop: CGFloat = 22
        static let pictureDrop: CGFloat = 12
        static let bandGap: CGFloat = 18
        static let side: CGFloat = 22
        static let chipGap: CGFloat = 6
        static let below: CGFloat = 20
        static let headAbove: CGFloat = 18
        static let headBelow: CGFloat = 8
        static let number: Double = 46
        static let plays: Double = 70
        static let year: Double = 56
        static let type: Double = 120
        static let songs: Double = 60
        static let actions: Double = 140
    }

    /// The toolbar as drawn, or folded - (A4b, App Design's third fit) or, where even that won't fit (beside a side
    /// panel), its switches folded into the ••• too.
    private enum Fit {
        case full, folded, tight
    }

    /// What the page has under the band: nothing of theirs in hand and deadwax out of reach (a state, not a failure -
    /// nothing was asked), the artist gone, their answer failed with nothing in hand - or theirs to draw. (About at the
    /// top) The band holds About's place only for the last, as the phone's page draws it only beside their albums.
    private enum Standing {
        case outOfReach, gone, failed(any Error), theirs
    }

    private var standing: Standing {
        let model = desk.model
        if model.answer == nil && !desk.online && desk.rows.isEmpty { return .outOfReach }
        if model.gone { return .gone }
        if let failure = model.failure, model.answer == nil, desk.online { return .failed(failure) }
        return .theirs
    }

    var body: some View {
        let counts = ArtistPageFacts.counts(desk.rows, personal: desk.personal)
        MacPage {
            // (A4b's fix round, App Design's Q3 re-ruled (a)) the box one, last, after what folds: its 250 and its gap
            // taken from what the fits are offered, so a fit changing - the switches arriving with who they are, a
            // resize - never makes it again and the cursor and the words stay. Nothing reads which fit was chosen.
            HStack(spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    tools(.full)
                    tools(.folded)
                    tools(.tight)
                }
                if boxShown {
                    MacArtistFindBox(find: desk.find, name: desk.model.name, hooks: hooks, focused: $boxHere)
                }
            }
        } content: {
            ScrollViewReader { (proxy: ScrollViewProxy) in
                ScrollView(.vertical) {
                    // (R6's review) one lazy stack: the band, then each list's header and rows as lines of it
                    LazyVStack(alignment: .leading, spacing: 0) {
                        band(counts)
                        page
                    }
                    .id(ShelfAnchor.top)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    // (U6a, App Design's answer 2) the page's ground beside and under its lists: a plain click there lets
                    // the three lists' selections go, the keyboard the page's - each row's, heading's and button's own
                    // click in front of it - the page's height at least, so a short page's foot is ground too
                    .frame(minHeight: CGFloat(tall), alignment: .top)
                    .background { MacListGround { groundClicked() } }
                    .onGeometryChange(for: Double.self) { (page: GeometryProxy) -> Double in
                        Double(page.size.width)
                    } action: { (now: Double) -> Void in
                        width = now
                    }
                }
                // (U6a) the page's height, for its ground: measured as the window changes, never as it scrolls
                .onGeometryChange(for: Double.self) { (view: GeometryProxy) -> Double in
                    Double(view.size.height)
                } action: { (now: Double) -> Void in
                    tall = now
                }
                // the keys of the list a click last went to (MacListFlow), heard here - the page's own scroll view,
                // which every row is in
                .focusable()
                .focused($keysHere)
                .focusEffectDisabled()
                .listKeys { (key: ListKey) -> KeyPress.Result in pressed(key) }
                // (U6a, answer 3) type to select in the list a click last went to, as ↑ and ↓ move through it
                .typeSelects { (characters: String, held: MacMenu.Modifiers) -> KeyPress.Result in
                    typed(characters, held: held)
                }
                // a list's row selected by ↑ and ↓ (or a click): brought into the page's view, by its key - a row not
                // yet made included, the ForEach's own identity
                .onChange(of: selected) { (_: String?, now: String?) -> Void in bring(.discography, now, proxy) }
                .onChange(of: selectedTop) { (_: String?, now: String?) -> Void in bring(.top, now, proxy) }
                .onChange(of: selectedMost) { (_: String?, now: String?) -> Void in bring(.most, now, proxy) }
                .onChange(of: selectedFound) { (_: String?, now: String?) -> Void in bring(.found, now, proxy) }
                .onChange(of: songs.selected) { (_: String?, now: String?) -> Void in bring(.songs, now, proxy) }
                // (A4b, R3) words beginning: the page from its top, the band and both tables in view - nothing of Top
                // Songs is in the tree while they stand (T1's "writes no scroll" holds of it)
                .onChange(of: desk.find.searching) { (_: Bool, now: Bool) -> Void in
                    if now { proxy.scrollTo(ShelfAnchor.top, anchor: .top) }
                }
                // (the Mac's Row Size) rows taller or shorter move the one selected: brought back into view
                .onChange(of: rowSize) { (_: MacRowSize, _: MacRowSize) -> Void in
                    guard let table = keysFor else { return }
                    bring(table, selection(table), proxy)
                }
            }
        }
        // each list's selection kept while its row is listed, else none - never another row in its place
        .onChange(of: ids(.discography)) { (_: [String], now: [String]) -> Void in keep(.discography, in: now) }
        .onChange(of: ids(.top)) { (_: [String], now: [String]) -> Void in keep(.top, in: now) }
        .onChange(of: ids(.most)) { (_: [String], now: [String]) -> Void in keep(.most, in: now) }
        // (A4b, as Search's table - U6c-2) the songs' rows coming, going or moving under a still pointer - the albums
        // found over them changing moves them too: its light lets go
        .onChange(of: ids(.found)) { (_: [String], now: [String]) -> Void in
            songs.pointer.clear()
            keep(.found, in: now)
        }
        .onChange(of: ids(.songs)) { (_: [String], now: [String]) -> Void in
            songs.pointer.clear()
            keep(.songs, in: now)
        }
        // (A4b) the box handing the keyboard over, and a song's click taking it, as the page's other lists'
        .onChange(of: keysAsked) { (_: Int, _: Int) -> Void in keysHere = true }
        .onChange(of: songs.clicks) { (_: Int, _: Int) -> Void in flow(.songs).clicked() }
        // (U5c's review) and the discography's order, while nothing else names it - (A4b) what the box found instead,
        // while its tables are drawn
        .macStatus(MacStatusItems.Items(leading: foundDrawn.map { (found: ArtistFound) -> [String] in
            ArtistFind.macStatus(found.rows, songs: found.reading.rows.count, mine: found.reading.mine,
                                 personal: desk.personal)
        } ?? ArtistPageFacts.status(counts, songs: desk.songs) + unseenOrder))
        // (U6a, answer 1) the lists' selections, one Escape lets go
        .macLetsGo(true, holding: selected != nil || selectedTop != nil || selectedMost != nil || selectedFound != nil
                   || songs.selected != nil) { letGo() }
    }

    // MARK: the keys (R6's review)

    /// A list's section of the page: the page's width, its name, and a click on a row giving it the keyboard.
    private func flow(_ table: Table) -> MacListFlow {
        MacListFlow(width: width, name: table.rawValue) {
            keysFor = table
            keysHere = true
        }
    }

    /// A list's rows' keys, in the order drawn.
    private func ids(_ table: Table) -> [String] {
        switch table {
        case .top: return desk.top.map { (row: TopSongs.Row) -> String in TopLine(row: row).id }
        case .discography: return rows.map(\.id)
        case .most: return desk.mostPlayed.map(\.id)
        case .found: return foundDrawn?.rows.map(\.id) ?? []
        case .songs: return ArtistFind.songLines(foundDrawn?.reading.rows ?? [])
        }
    }

    private func selection(_ table: Table) -> String? {
        switch table {
        case .top: return selectedTop
        case .discography: return selected
        case .most: return selectedMost
        case .found: return selectedFound
        case .songs: return songs.selected
        }
    }

    private func select(_ table: Table, _ id: String?) {
        switch table {
        case .top: selectedTop = id
        case .discography: selected = id
        case .most: selectedMost = id
        case .found: selectedFound = id
        case .songs: songs.selected = id
        }
    }

    /// A key on the page, for the list a click last went to: ↑ ↓ Home End move its selection, Return opens its row -
    /// looked up again by its key as it opens. With no list chosen, the scroll view's own.
    private func pressed(_ key: ListKey) -> KeyPress.Result {
        guard let table = keysFor else { return .ignored }
        switch MacListKeys.pressed(key, selected: selection(table), in: ids(table)) {
        case .moved(let now):
            select(table, now)
            return .handled
        case .open(let id):
            switch table {
            case .top:
                guard let row = desk.top.first(where: { (row: TopSongs.Row) -> Bool in TopLine(row: row).id == id })
                else { return .ignored }
                openTop(row)
            case .discography, .found:
                let listed = table == .found ? foundDrawn?.rows ?? [] : rows
                guard let row = listed.first(where: { (row: ArtistJoin.Row) -> Bool in row.id == id })
                else { return .ignored }
                open(row)
            case .songs:
                // Search's row does its first button's, as Return on Search's table
                songs.open(id)
            case .most:
                guard let row = desk.mostPlayed.first(where: { (row: MostPlayedSongs.Row) -> Bool in row.id == id })
                else { return .ignored }
                openMost(row)
            }
            return .handled
        case .ignored:
            return .ignored
        }
    }

    /// (U6a) A press on the page: the word it makes selects the first row so named in the list a click last went to, as
    /// ↑ and ↓ move - none, and the selection stays; with no list chosen, the page's own.
    private func typed(_ characters: String, held: MacMenu.Modifiers) -> KeyPress.Result {
        guard let table = keysFor, let typed = word.typed(characters, held: held) else { return .ignored }
        if case .moved(let now) = MacListKeys.typed(typed, in: ids(table), names: names(table)) { select(table, now) }
        return .handled
    }

    /// (U6a) A list's rows' names, in the order of `ids`: each row's first words column - a song's title, an album's.
    private func names(_ table: Table) -> [String] {
        switch table {
        case .top: return desk.top.map(\.title)
        case .discography: return rows.map { (row: ArtistJoin.Row) -> String in ArtistPageFacts.title(row) }
        case .most: return desk.mostPlayed.map(\.title)
        case .found: return (foundDrawn?.rows ?? []).map { (row: ArtistJoin.Row) -> String in ArtistPageFacts.title(row) }
        case .songs: return (foundDrawn?.reading.rows ?? []).map(\.title)
        }
    }

    /// (U6a) Escape, or a click on the ground: every list's selection let go.
    private func letGo() {
        selected = nil
        selectedTop = nil
        selectedMost = nil
        selectedFound = nil
        songs.selected = nil
    }

    /// (U6a) A plain click on the page's ground: the selections let go, and the keyboard the page's - for the list a
    /// click last went to.
    private func groundClicked() {
        letGo()
        keysHere = true
    }

    /// The row selected in a list, brought into the page's view by its key.
    private func bring(_ table: Table, _ id: String?, _ proxy: ScrollViewProxy) {
        guard let id else { return }
        // (A4b) the songs' rows, Search's, light by the page's MacSearchTable: moved with no scroll event, it lets go first
        if table == .songs { songs.pointer.clear() }
        proxy.scrollTo(MacListFlow.key(table.rawValue, id))
    }

    /// A list's selection, kept while its row is listed.
    private func keep(_ table: Table, in ids: [String]) {
        let kept = MacTable.kept(selection(table), in: ids)
        if kept != selection(table) { select(table, kept) }
    }

    // MARK: the toolbar

    @ViewBuilder private func tools(_ fit: Fit) -> some View {
        HStack(spacing: 6) {
            // (One artist page on the Mac) none of Play, Shuffle or the groove for an artist you don't have
            if desk.library {
                Button(action: desk.play) {
                    HStack(spacing: 6) {
                        SharpSymbol(.play)
                        Text(PlaylistWords.play.titled)
                    }
                }
                .buttonStyle(DWButtonStyle(kind: .pri))
                .disabled(!desk.playable)
                Button(ShuffleWords.shuffle.titled, action: desk.shuffle)
                    .buttonStyle(DWButtonStyle())
                    .disabled(!desk.playable)
            }
            if let theirs = desk.theirs, fit != .tight {
                if desk.library { MacGroove() }
                DWSegmented(options: [true, false],
                            words: { (studio: Bool) -> String in
                                studio ? ArtistPageFacts.Words.studioOnly : ArtistPageFacts.Words.everything
                            },
                            chosen: Binding(get: { theirs.studioOnly },
                                            set: { (studio: Bool) -> Void in desk.studio(studio) }),
                            spoken: ArtistPageFacts.Words.studioLabel, large: true)
                    .disabled(switchesOff)
                    .opacity(switchesOff ? DWPalette.off : 1)
                // (A2) their singles and EPs mixed in - off for every artist to begin with; the look's checkbox (R11),
                // MacCheckbox's box and words on the Mac
                DWCheckbox(words: ArtistPageFacts.Words.singlesAndEPs.titled,
                           on: Binding(get: { theirs.singlesOn }, set: { (_: Bool) -> Void in desk.singles() }))
                    .fixedSize()
                    .padding(.leading, 6)
                    .disabled(switchesOff)
                    .opacity(switchesOff ? DWPalette.off : 1)
            }
            Spacer(minLength: 0)
            switch fit {
            case .full:
                if desk.offered.images {
                    Button(ArtistPageFacts.Words.images.titled) { desk.tool(.images) }
                        .buttonStyle(DWButtonStyle())
                        // their folder known first: the sheet asks by it
                        .disabled(!desk.managing.known)
                }
                if desk.offered.move, let current = desk.managing.current {
                    Button(ArtistPageFacts.Words.moveAlbums.titled) { desk.tool(.move) }
                        .buttonStyle(DWButtonStyle())
                        .help(ArtistManageWords.moveItem(current))
                        .accessibilityLabel(ArtistManageWords.moveItem(current))
                }
                if desk.offered.who {
                    Button(ArtistManageWords.whoItem) { desk.tool(.who) }
                        .buttonStyle(DWButtonStyle())
                }
                // (Pins) Pin, or Pinned lit
                MacPinButton(target: pinTarget)
            case .folded, .tight:
                if desk.offered.any || pinTarget != nil || (fit == .tight && desk.theirs != nil) {
                    Menu {
                        if fit == .tight { switchItems }
                        toolItems
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .buttonStyle(DWButtonStyle())
                    .fixedSize()
                    .accessibilityLabel(ArtistManageWords.more)
                }
            }
        }
    }

    /// (A4b, App Design's third fit) The two switches in the •••: Studio Only and Everything a picker, the chosen one
    /// checked, then Singles & EPs - only where the toolbar would draw them (who they are known on MusicBrainz), off by the
    /// toolbar's own rule (`switchesOff`) - then a line over the •••'s own.
    @ViewBuilder private var switchItems: some View {
        if let theirs = desk.theirs {
            Group {
                Picker(ArtistPageFacts.Words.studioLabel,
                       selection: Binding(get: { theirs.studioOnly }, set: { (studio: Bool) -> Void in desk.studio(studio) })) {
                    Text(ArtistPageFacts.Words.studioOnly.titled).tag(true)
                    Text(ArtistPageFacts.Words.everything.titled).tag(false)
                }
                .pickerStyle(.inline)
                Toggle(ArtistPageFacts.Words.singlesAndEPs.titled,
                       isOn: Binding(get: { theirs.singlesOn }, set: { (_: Bool) -> Void in desk.singles() }))
            }
            .disabled(switchesOff)
            // a line only over the •••'s own items
            if desk.offered.any || pinTarget != nil { Divider() }
        }
    }

    /// (A4b) The one rule the switches are off by, in the toolbar and in the •••: words in the box - its search is of
    /// all of theirs whatever they say.
    private var switchesOff: Bool { desk.find.searching }

    /// (A4b, R5) The box: while the page is drawn whole (none of the three states standing in for it), or it holds words
    /// - (the fix round) or has the cursor, so one Escape never both empties it and lets it go.
    private var boxShown: Bool {
        if case .theirs = standing { return true }
        return !desk.find.text.isEmpty || boxHere
    }

    /// (A4b) What the box found while its tables are drawn: the page whole and words in the box - the status bar's, as
    /// the page's, and (the second round) the keys': the only read of `desk.found`, so ↑ ↓, Return and type-to-select
    /// never reach a table that isn't drawn - the page fallen into a state with rows found, their ids go empty, the
    /// selections let go (`keep`) and Return keeps the cursor in the box.
    private var foundDrawn: ArtistFound? {
        guard case .theirs = standing else { return nil }
        return desk.found
    }

    /// (A4b) The box's keys (FindKeys): Return asks both halves at once and, as ↓, hands the keyboard to the albums found,
    /// else the songs (R4) - on the row it takes it on (MacTable.entering) - nothing found, the cursor kept; Escape
    /// empties the words, the cursor kept, and only empty lets it go (App Design's Q1, B).
    private var hooks: FindHooks {
        FindHooks(enter: { () -> Bool in
            guard let table = [Table.found, .songs].first(where: { (table: Table) -> Bool in !ids(table).isEmpty })
            else { return false }
            keysFor = table
            select(table, MacTable.entering(selection(table), in: ids(table)))
            keysAsked += 1
            return true
        }, submit: { desk.find.submit() }, escape: { () -> Bool in
            guard !desk.find.text.isEmpty else { return false }
            desk.find.clear()
            return true
        })
    }

    /// (Pins) What the page's Pin pins - ArtistView's own rule (PinTarget.artistPage).
    private var pinTarget: PinTarget? { PinTarget.artistPage(desk.model, route: desk.route, mbid: desk.mbid) }

    /// The folded •••: the managers' three, as the phone's page offers them - (Pins) and Pin or Unpin.
    @ViewBuilder private var toolItems: some View {
        if let pinTarget {
            PinMenuItem(target: pinTarget)
        }
        if desk.offered.images {
            Button(ArtistManageWords.imagesItem.titled, systemImage: "photo.on.rectangle") { desk.tool(.images) }
                .disabled(!desk.managing.known)
        }
        if desk.offered.move, let current = desk.managing.current {
            Button(TitleCase.named(current) { ArtistManageWords.moveItem($0) }, systemImage: "folder") { desk.tool(.move) }
        }
        if desk.offered.who {
            Button(ArtistManageWords.whoItem, systemImage: "person.crop.circle.badge.questionmark") { desk.tool(.who) }
        }
    }

    // MARK: the band (559)

    private func band(_ counts: ArtistPageFacts.Counts) -> some View {
        let model = desk.model
        let lastfm = desk.lastfm
        let facts = MBArtistPage.factsLine(model.facts)
        // (About at the top's review) set on the name's lines, never centred on the words column - About under them
        // changes its height as it comes and goes, and the picture, the name and the chips stay where they are
        return HStack(alignment: .nameLines, spacing: Drawn.bandGap) {
            ArtistHeroPicture(managing: desk.managing, coverArt: model.coverArt, side: Drawn.picture,
                              pixels: CoverSize.tile, name: model.name)
                .alignmentGuide(.nameLines) { (picture: ViewDimensions) -> CGFloat in
                    picture[VerticalAlignment.center] - Drawn.pictureDrop
                }
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.name)
                        .font(Typeface.Mac.text(.h1).weight(.bold))
                        .foregroundStyle(DWPalette.text)
                        .lineLimit(2)
                        .help(model.name)
                        .accessibilityAddTraits(.isHeader)
                    if !facts.isEmpty {
                        Text(facts)
                            .font(Typeface.Mac.text(.base))
                            .foregroundStyle(DWPalette.head)
                            .lineLimit(1)
                            .help(facts)
                    }
                    // (Last.fm) "2.3M listeners": its line there from the first frame whenever it can be drawn, blank
                    // until (and unless) the answer says - so nothing under it moves
                    if lastfm.heroLine {
                        Text(lastfm.listeners ?? " ")
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.t2)
                            .lineLimit(1)
                            .accessibilityHidden(lastfm.listeners == nil)
                    }
                    if desk.byChoice {
                        Text(ArtistManageWords.chosen)
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .alignmentGuide(.nameLines) { (lines: ViewDimensions) -> CGFloat in lines[VerticalAlignment.center] }
                // (About at the top's review) VoiceOver reads the name's lines, then the chips, then About - as it
                // did before About came into the band
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(2)
                // (About at the top) About, under the name's lines - while the page draws theirs
                if case .theirs = standing { about }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: Drawn.chipGap) {
                ForEach(ArtistPageFacts.chips(counts, mayGet: desk.mayGet)) { (chip: ArtistPageFacts.Chip) in
                    DWChip(words: chip.words, tone: chip.yours ? .good : .plain)
                }
            }
            .fixedSize()
            // centred with the picture, as the drawing's chips are on its band
            .alignmentGuide(.nameLines) { (chips: ViewDimensions) -> CGFloat in
                chips[VerticalAlignment.center] - Drawn.pictureDrop
            }
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(1)
        }
        // the band's own order for VoiceOver: the sort above holds inside it
        .accessibilityElement(children: .contain)
        .padding(.horizontal, Drawn.side)
        .padding(.top, Drawn.bandTop)
        .padding(.bottom, 12)
        // (About at the top's review) from the band's top: as About grows the band it grows downward only
        .frame(maxWidth: .infinity, minHeight: Drawn.band, alignment: .topLeading)
        .background(DWPalette.card)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.frame) }
    }

    // MARK: the page under the band

    @ViewBuilder private var page: some View {
        let model = desk.model
        switch standing {
        case .outOfReach:
            // nothing of theirs in hand, and deadwax out of reach: a state, not a failure - nothing was asked
            quiet(desk.library ? DownloadWords.onlyDownloadedPlay : MBArtistPage.offline)
        case .gone:
            ErrorNote(text: ErrorWords.artistGone)
                .padding(Drawn.side)
        case .failed(let failure):
            VStack(alignment: .leading, spacing: 8) {
                ErrorNote(failure, gone: ErrorWords.artistGone, retry: true)
                Button(LibraryWords.tryAgain.titled, action: desk.reload)
                    .buttonStyle(DWButtonStyle())
            }
            .padding(Drawn.side)
        case .theirs where foundDrawn != nil:
            // (A4b) what the box found, in place of all under the band while it holds words
            if let found = foundDrawn { foundTables(found) }
        case .theirs:
            if !desk.line.isEmpty || (desk.online && model.asks.someMissing) {
                HStack(spacing: 10) {
                    if !desk.line.isEmpty {
                        Text(desk.line)
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.t3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if desk.online && model.asks.someMissing {
                        Button(LibraryWords.tryAgain.titled, action: desk.tryAgain)
                            .buttonStyle(DWButtonStyle(size: .small))
                    }
                }
                .padding(.horizontal, Drawn.side)
                .padding(.top, 12)
            }
            if !desk.arrival.holding {
                // (T1) Top Songs' one place, its rows handed once in; the scroll view starts under the toolbar
                TopSongsMark(top: 0, above: desk.placeAbove)
                if !desk.top.isEmpty { topSongs }
                discography
                if !desk.mostPlayed.isEmpty { mostPlayed }
                // (A2) Similar Artists, at the foot
                if desk.similar.shows { similarArtists }
            }
            if let foot = desk.lastfm.foot { lastfmFoot(foot) }
            Color.clear
                .frame(height: Drawn.side)
                .accessibilityHidden(true)
        }
    }

    private func quiet(_ words: String) -> some View {
        Text(words)
            .font(Typeface.Mac.text(.base))
            .foregroundStyle(DWPalette.t2)
            .padding(Drawn.side)
    }

    // MARK: Top Songs and Most played (560)

    /// Top Songs: its heading, all ten in the Mac's list - its header and rows lines of the page's lazy stack, the
    /// last row's rule the list's foot - and "From Last.fm" under them.
    @ViewBuilder private var topSongs: some View {
        let lines = desk.top.map { (row: TopSongs.Row) -> TopLine in TopLine(row: row) }
        sectionHead(LastfmWords.topSongs)
        MacColumnList(columns: Self.topColumns, rows: lines, flow: flow(.top), key: "artist.top", selected: $selectedTop,
                      open: { (line: TopLine) -> Void in openTop(line.row) },
                      menu: { (line: TopLine) -> ModifiedContent<SongRightClickIfHeld, FullSizeAction> in
                          // (U7a) and its cover's VoiceOver action, Show Cover Full Screen - a song you have's
                          SongRightClickIfHeld(menu: line.menu)
                              .concat(FullSizeAction(source: .navidrome(Self.cover(line.row) ?? ""),
                                                     album: Self.album(line.row)?.name ?? "",
                                                     artist: Self.album(line.row)?.artist ?? ""))
                      }
        ) { (line: TopLine, column: Int) in
            topCell(line.row, column)
        }
        LastfmCredit(lastfmPage: desk.model.lastfm?.url, font: Typeface.Mac.text(.small), above: Drawn.headBelow)
            .padding(.horizontal, Drawn.side)
            .padding(.bottom, Drawn.below)
    }

    /// Your most played: its heading and the songs you have played most, in the Mac's list with Plays at its end - lines
    /// of the page's lazy stack, as Top Songs'. Never drawn with no plays at all (desk.mostPlayed empty).
    @ViewBuilder private var mostPlayed: some View {
        sectionHead(ArtistPageFacts.Words.yourMostPlayed)
        MacColumnList(columns: Self.mostColumns, rows: desk.mostPlayed, flow: flow(.most), key: "artist.most",
                      selected: $selectedMost,
                      open: { (row: MostPlayedSongs.Row) -> Void in openMost(row) },
                      menu: { (row: MostPlayedSongs.Row) -> ModifiedContent<SongRightClick, FullSizeAction> in
                          SongRightClick(menu: QueueMenuRequest(pick: QueuePick.song(row.song, of: row.album),
                                                                album: row.album))
                              // (U7a) and its cover's VoiceOver action, Show Cover Full Screen
                              .concat(FullSizeAction(source: .navidrome(row.album.coverArt ?? ""),
                                                     album: row.album.name ?? "", artist: row.album.artist ?? ""))
                      }
        ) { (row: MostPlayedSongs.Row, column: Int) in
            mostCell(row, column)
        }
        below
    }

    /// A section's heading (.h3): 18 above its list, 8 over it, 22 in - a row, its end where a section's own control
    /// goes (`trailing`: A2's albums order at the Albums heading's, Similar Artists' See All). A header to VoiceOver.
    private func sectionHead<Trailing: View>(_ words: String, asIs: Bool = false,
                                             @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(asIs ? words : words.titled)
                .font(Typeface.Mac.text(.h3).weight(.semibold))
                .foregroundStyle(DWPalette.head)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, Drawn.side)
        .padding(.top, Drawn.headAbove)
        .padding(.bottom, Drawn.headBelow)
    }

    /// A heading with nothing at its end.
    private func sectionHead(_ words: String) -> some View {
        sectionHead(words) { EmptyView() }
    }

    /// The room under a section, 20: a line of its own in the page's stack.
    private var below: some View {
        Color.clear
            .frame(height: Drawn.below)
            .accessibilityHidden(true)
    }

    /// A song that plays now: deadwax in reach, or the song on this Mac.
    private func plays(_ song: Song) -> Bool {
        desk.online || downloads.isHere(song.id)
    }

    /// A top song opened - a double-click, Return, VoiceOver's action: one you have played from (every top song you
    /// have that plays now, from it), one you don't have's album asked for; one waiting, or maybe yours, does nothing.
    private func openTop(_ row: TopSongs.Row) {
        switch row.kind {
        case .have(let song, _):
            guard plays(song) else { return }
            desk.playTop(desk.top, row)
        case .missing:
            desk.openTop(row)
        case .waiting, .unknown:
            return
        }
    }

    /// A most-played song opened: the list played from it, while it plays now.
    private func openMost(_ row: MostPlayedSongs.Row) {
        guard plays(row.song) else { return }
        desk.playMost(desk.mostPlayed, row)
    }

    /// A top song dimmed: maybe yours (its album's songs not in hand), or not on this Mac, or - one you don't have -
    /// deadwax out of reach.
    private func dimmed(_ row: TopSongs.Row) -> Bool {
        switch row.kind {
        case .have(let song, _): return !plays(song)
        case .missing: return !desk.online
        case .unknown: return true
        case .waiting: return false
        }
    }

    @ViewBuilder
    private func topCell(_ row: TopSongs.Row, _ column: Int) -> some View {
        let opener = desk.model.opener
        let missing = row.kind == .missing
        Group {
            switch column {
            case 0:
                // Last.fm's place, from 1 as the drawing counts
                Text(String(row.rank + 1))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t3)
            case 1:
                HStack(spacing: 8) {
                    songCover(Self.cover(row), album: Self.album(row)?.name ?? "", artist: Self.album(row)?.artist ?? "")
                    Text(row.title)
                        .help(row.title)
                    if missing && opener.opening == TopSongOpener.key(row.top) {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel(SearchWords.loading)
                    }
                }
            default:
                // a song you don't have: why its album didn't open, for the visit, in its line's place
                let line = (missing ? opener.trouble(row.top) : nil) ?? row.line
                Text(line)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .help(line)
            }
        }
        .opacity(dimmed(row) ? DWPalette.off : 1)
    }

    @ViewBuilder
    private func mostCell(_ row: MostPlayedSongs.Row, _ column: Int) -> some View {
        Group {
            switch column {
            case 0:
                Text(String(row.rank + 1))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t3)
            case 1:
                HStack(spacing: 8) {
                    songCover(row.album.coverArt, album: row.album.name ?? "", artist: row.album.artist ?? "")
                    Text(row.title)
                        .help(row.title)
                }
            case 2:
                Text(row.line)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .help(row.line)
            default:
                Text(row.playsWords)
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
                    .accessibilityLabel(ArtistPageFacts.Words.plays(row.plays))
            }
        }
        .opacity(plays(row.song) ? 1 : DWPalette.off)
    }

    /// A top song's cover: its album's, for one you have.
    private static func cover(_ row: TopSongs.Row) -> String? {
        guard case .have(_, let album) = row.kind else { return nil }
        return album.coverArt
    }

    /// (U7a) A top song's album, for one you have: what the cover viewer names its cover.
    private static func album(_ row: TopSongs.Row) -> Album? {
        guard case .have(_, let album) = row.kind else { return nil }
        return album
    }

    /// A song's cover at the rows' size, square and blank for a song you don't have - (U7a) a click on it shown opens
    /// it full size, and neither selects nor plays the row.
    private func songCover(_ id: String?, album: String, artist: String) -> some View {
        LibraryCover(id: id, pixels: CoverSize.row)
            .frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))
            .clipShape(DWCorners.coverShape)
            .accessibilityHidden(true)
            .coverClick(.navidrome(id ?? ""), album: album, artist: artist)
    }

    /// The foot line, for whoever runs deadwax while Last.fm is off or refused - and Server settings, to its Connections.
    private func lastfmFoot(_ words: String) -> some View {
        MacLastfmFoot(words: words)
            .padding(.horizontal, Drawn.side)
            .padding(.bottom, Drawn.below)
    }

    // MARK: the discography (561)

    /// "Albums", the table - its header and rows lines of the page's lazy stack, the last row's rule its foot - and
    /// MusicBrainz's word under it.
    @ViewBuilder private var discography: some View {
        let rows = self.rows
        if !rows.isEmpty || desk.theirs != nil { albumsHead }
        if !rows.isEmpty {
            // (U5a) its rules drag and its columns hide, kept on this Mac - every artist's one list - (U5c) and its order
            // from the header, every titled column, joined to the Albums heading's: where that pop-up isn't drawn the
            // arrow alone says it (U4). A section of the page (flow): a sort leaves the page where it is.
            MacColumnList(columns: Self.columns, rows: rows, controls: [Self.buttonsColumn],
                          voice: { (row: ArtistJoin.Row) -> MacRowVoice in voice(row) }, flow: flow(.discography),
                          key: "artist.discography", hideable: true, sort: listSort, selected: $selected,
                          open: { (row: ArtistJoin.Row) -> Void in open(row) },
                          menu: { (row: ArtistJoin.Row) -> ModifiedContent<DiscographyRightClick, FullSizeAction> in
                              rightClick(row)
                          }
            ) { (row: ArtistJoin.Row, column: Int) in
                cell(row, column)
            }
        }
        if let theirs = desk.theirs {
            ArtistTheirFoot(theirs: theirs, holding: desk.holding, rows: rows.count, font: Typeface.Mac.text(.base),
                            singlesAgain: desk.singlesAgain, again: desk.theirsAgain)
                .padding(.horizontal, Drawn.side)
                .padding(.bottom, Drawn.below)
        } else if !rows.isEmpty {
            below
        }
    }

    /// A discography row's right-click (and the albums found's): an album of yours its page's •••, and (U7a) its cover's
    /// VoiceOver action, Show Cover Full Screen.
    private func rightClick(_ row: ArtistJoin.Row) -> ModifiedContent<DiscographyRightClick, FullSizeAction> {
        DiscographyRightClick(route: Self.route(row))
            .concat(FullSizeAction(source: Self.coverSource(row), album: ArtistPageFacts.title(row),
                                   artist: desk.model.name))
    }

    // MARK: what the box found (A4b)

    /// Under the band while the box holds words: (R1) that only what is here of theirs is searched, for an artist with no
    /// MusicBrainz id; "Albums, Singles and EPs for “back”" - the discography's own table (its columns, cells, buttons
    /// and right-click; its key, so widths and hidden columns are shared; no order of its own, App Design's Q5) - and what
    /// is said under it; "Songs for “back”" (MacArtistFoundSongs); the quiet line. Headings titled with the words as typed.
    @ViewBuilder private func foundTables(_ found: ArtistFound) -> some View {
        let words = desk.find.words
        if found.onlyHeld { quiet(ArtistFindWords.onlyHeld(personal: desk.personal)) }
        sectionHead(TitleCase.named(words) { ArtistFindWords.albumsFor($0) }, asIs: true) { EmptyView() }
        if !found.rows.isEmpty {
            MacColumnList(columns: Self.columns, rows: found.rows, controls: [Self.buttonsColumn],
                          voice: { (row: ArtistJoin.Row) -> MacRowVoice in voice(row) }, flow: flow(.found),
                          key: "artist.discography", hideable: true, selected: $selectedFound,
                          open: { (row: ArtistJoin.Row) -> Void in open(row) },
                          menu: { (row: ArtistJoin.Row) -> ModifiedContent<DiscographyRightClick, FullSizeAction> in
                              rightClick(row)
                          }
            ) { (row: ArtistJoin.Row, column: Int) in
                cell(row, column)
            }
        }
        ArtistFindAlbumsFoot(foot: found.foot, font: Typeface.Mac.text(.base), again: desk.findAgain)
            .padding(.horizontal, Drawn.side)
        sectionHead(TitleCase.named(words) { ArtistFindWords.songsFor($0) }, asIs: true) { EmptyView() }
        MacArtistFoundSongs(find: desk.find, found: found, table: songs, flow: flow(.songs))
        quiet(ArtistFindWords.macQuiet(known: desk.mbid != nil))
    }

    /// "Albums" over the discography (R6's review), as the phone's Albums heading - and (A2) at its end the albums'
    /// order: a pop-up showing the order drawn, the phone's items in it, "Sort albums" to VoiceOver and the pointer.
    private var albumsHead: some View {
        // (U5c) the phone's items, none ticked while a Mac-only order is the order (`footed`) - which is the one ticked
        // item at its foot, under a line, and its face's words; choosing either item above it drops it
        let mac = self.mac
        let choice = macChoice(mac)
        return sectionHead(ArtistWords.albumsHeading) {
            DWPopUp(words: (foot(mac) ?? desk.albumOrder.shown.words).titled, size: .small) {
                AlbumOrderItems(choice: choice)
                if let words = foot(mac) {
                    Divider()
                    Toggle(words.titled, isOn: .constant(true))
                }
            }
            .help(LastfmWords.sortAlbums)
            .accessibilityLabel(LastfmWords.sortAlbums)
            .accessibilityValue(spoken(mac) ?? desk.albumOrder.shown.words)
            .albumOrderRoom(desk.albumOrder)
        }
    }

    // MARK: the discography's order (U5c)

    /// The discography as listed: the page's rows (desk.rows, in the order the Albums heading has drawn), or with a
    /// Mac-only order those same rows in it - ties in the page's order - their places made once (`sorting`). The list,
    /// its keys (↑ ↓ Home End, Return) and the selection kept read these.
    private var rows: [ArtistJoin.Row] {
        let drawn = desk.rows
        guard let mac else { return drawn }
        let facts = MacListOrders.Discography.facts(drawn, songs: mac.key == "songs" ? songCounts : [:],
                                                    personal: desk.personal, key: mac.key)
        let places = sorting.value(SortedKey(ids: drawn.map(\.id), facts: facts, mac: mac)) {
            MacListOrders.order(facts, mac.direction)
        }
        return places.map { (place: Int) -> ArtistJoin.Row in drawn[place] }
    }

    /// Each album of yours's songs as Navidrome counts them (Songs' cells), by its id.
    private var songCounts: [String: Int] {
        var counts: [String: Int] = [:]
        for album in desk.model.answer?.album ?? [] where counts[album.id] == nil {
            if let count = album.songCount { counts[album.id] = count }
        }
        return counts
    }

    /// The Mac-only order kept: none while the value is empty, unreadable or Newest First (the pop-up's).
    private var mac: MacColumns.Sorted? { MacListOrders.Discography.mac(macOrder) }

    /// The header's order: the arrow on the Mac-only order's column, else Newest First's on Year - none for Most
    /// Played - and a column's click choosing the next.
    private var listSort: MacListSort {
        let mac = self.mac
        return MacListSort(kinds: MacListOrders.Discography.kinds,
                           sorted: mac ?? MacListOrders.Discography.arrow(desk.albumOrder.shown),
                           clicked: { (key: String) -> Void in clicked(key) })
    }

    /// A header clicked: Newest First (the Mac-only order cleared, and chosen as the pop-up chooses it - (its review)
    /// only when it isn't the order shown, so Most Played stored while this artist offers none stays stored) or a
    /// Mac-only order (kept, the shared order left as it was) - Core's Discography.click.
    private func clicked(_ key: String) {
        guard let click = MacListOrders.Discography.click(key, shown: desk.albumOrder.shown, mac: mac) else { return }
        macOrder = click.macOrder
        if let order = click.choose { desk.albumOrder.choose(order) }
    }

    /// (Its review) The status bar's item for the discography's order while nothing else names it: a Mac-only order
    /// whose column is hidden, with the Albums heading's pop-up not drawn (it's Last.fm's, A2 - its face names the
    /// order when it is). Read from the order kept and the list's hidden columns alone.
    private var unseenOrder: [String] {
        guard !desk.rows.isEmpty,
              let words = MacListOrders.unseen(mac, standing: nil, popUp: desk.albumOrder.offered,
                                               kinds: MacListOrders.Discography.kinds,
                                               hidden: { () -> Set<String> in
                                                   MacColumnStore.shared.kept("artist.discography").hidden
                                               },
                                               title: { (key: String) -> String in Self.title(key) })
        else { return [] }
        return [words]
    }

    /// The pop-up's choice on the Mac: the page's, its items unticked while a Mac-only order is the order, and either
    /// item chosen - the one drawn too - dropping it.
    private func macChoice(_ mac: MacColumns.Sorted?) -> AlbumOrderChoice {
        let page = desk.albumOrder
        return AlbumOrderChoice(shown: page.shown, offered: page.offered, room: page.room,
                                choose: { (order: AlbumOrder) -> Void in
                                    macOrder = ""
                                    page.choose(order)
                                },
                                footed: mac != nil)
    }

    /// The pop-up's foot item, and its face, while a Mac-only order is the order: "Songs, Most First".
    private func foot(_ mac: MacColumns.Sorted?) -> String? {
        guard let mac, let kind = MacListOrders.Discography.kinds[mac.key] else { return nil }
        return MacListOrders.foot(Self.title(mac.key), kind, mac.direction)
    }

    /// The same to VoiceOver: "Songs, most first".
    private func spoken(_ mac: MacColumns.Sorted?) -> String? {
        guard let mac, let kind = MacListOrders.Discography.kinds[mac.key] else { return nil }
        return MacListOrders.spoken(Self.title(mac.key), kind, mac.direction)
    }

    /// A column's title, by its key.
    private static func title(_ key: String) -> String {
        columns.first { (column: MacListColumn) -> Bool in column.key == key }?.title ?? ""
    }

    // MARK: Similar Artists (Last.fm, slice A2)

    /// Similar Artists: its heading with See All past four, one row of the phone's tiles in the Mac's faces - a trackpad
    /// scrolls it sideways, and four are in view at the narrowest page - its room held, blank, until the tiles are drawn;
    /// "From Last.fm" under it.
    @ViewBuilder private var similarArtists: some View {
        let similar = desk.similar
        let side = CGFloat(SimilarArtists.gridMin)
        sectionHead(LastfmWords.similarArtists) {
            if similar.seesAll {
                Button(LastfmWords.seeAll.titled, action: desk.seeAllSimilar)
                    .buttonStyle(DWButtonStyle(size: .small))
            }
        }
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: MacSimilarDrawn.gap) {
                if similar.drawn {
                    ForEach(similar.tiles) { (tile: SimilarArtists.Tile) in
                        SimilarArtistTile(tile: tile, side: side, name: MacSimilarDrawn.name, line: MacSimilarDrawn.line) {
                            desk.openSimilar(tile)
                        }
                    }
                } else {
                    SimilarArtistTile.room(side: side, lines: 1, name: MacSimilarDrawn.name, line: MacSimilarDrawn.line)
                }
            }
            .padding(.horizontal, Drawn.side)
        }
        LastfmCredit(lastfmPage: desk.model.lastfm?.url, font: Typeface.Mac.text(.small), above: Drawn.headBelow)
            .padding(.horizontal, Drawn.side)
            .padding(.bottom, Drawn.below)
    }

    // MARK: (Last.fm, slice A4) About

    /// (About at the top) About in the band, where Artist.dc.html draws the description: under the name's lines, 8
    /// below them, at most 640 wide - its heading in the legend's face (MacAboutHeading: a header of its own, so
    /// VoiceOver's Headings stop there as they did at the page's foot), then the words one element (AboutSpoken) at the
    /// drawing's small size - Wikidata's line, three lines and More, the link - or the room they take while they come.
    /// The page scrolls, so More opens the words where they stand, the band growing with them.
    private var about: some View {
        AboutPlace(slot: desk.about, faces: MacAboutDrawn.faces) { (words: AboutWordsElement) in
            VStack(alignment: .leading, spacing: AboutDrawn.gap) {
                MacAboutHeading()
                words
            }
            .padding(.top, AboutDrawn.macArtistAbove)
        }
    }

    /// (R6's review) A row as VoiceOver reads it: one element, its cells' words in order (ArtistPageFacts.spoken), its
    /// buttons its actions in their own words - Play and Open an album of yours, Get (or Open) one of theirs - each only
    /// as its button is drawn and does something; none while its album is asked for, or dimmed.
    private func voice(_ row: ArtistJoin.Row) -> MacRowVoice {
        var actions: [MacRowAction] = []
        let format: String
        switch row {
        case .yours(let mine):
            format = ArtistPageFacts.format(desk.model.asks.ready[mine.albumId])
            if !dimmed(row) {
                if desk.playsAlbum(mine.albumId) {
                    actions.append(MacRowAction(words: ArtistPageFacts.Words.play) { desk.playAlbum(mine.albumId) })
                }
                actions.append(MacRowAction(words: ArtistPageFacts.Words.open) { open(row) })
            }
        case .theirs(let other):
            format = ""
            if desk.theirs?.opening != other.key {
                let get = ArtistPageFacts.offersGet(other, mayGet: desk.mayGet)
                actions.append(MacRowAction(words: get ? ArtistPageFacts.Words.get : ArtistPageFacts.Words.open) {
                    open(row)
                })
            }
        }
        // (A2) in Most played order its plays last, as the cell draws them
        let spoken = ArtistPageFacts.spoken(row, personal: desk.personal, format: format)
        let label = desk.plays[row.key].map { (plays: String) -> String in "\(spoken), \(plays)" } ?? spoken
        return MacRowVoice(label: label, actions: actions)
    }

    /// An album of yours as a right-click opens its page's •••; nil for one of theirs.
    private static func route(_ row: ArtistJoin.Row) -> AlbumRoute? {
        guard case .yours(let mine) = row else { return nil }
        return AlbumRoute(id: mine.albumId, name: mine.title, coverArt: mine.coverArt)
    }

    /// An album of yours with nothing on this Mac while deadwax can't be reached: dimmed, doing nothing.
    private func dimmed(_ row: ArtistJoin.Row) -> Bool {
        guard case .yours(let mine) = row else { return false }
        return !desk.online && !downloads.album(id: mine.albumId).hasSongsHere
    }

    /// A row opened - a double-click, Return, VoiceOver's action, its Open: its album's page, or the album you don't have.
    private func open(_ row: ArtistJoin.Row) {
        guard !dimmed(row) else { return }
        switch row {
        case .yours(let mine): desk.open(mine)
        case .theirs(let other): desk.openTheirs(other)
        }
    }

    @ViewBuilder
    private func cell(_ row: ArtistJoin.Row, _ column: Int) -> some View {
        Group {
            switch column {
            case 0:
                HStack(spacing: 8) {
                    cover(row)
                        .frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))
                        .clipShape(DWCorners.coverShape)
                        .accessibilityHidden(true)
                        // (U7a) a click on the cover shown opens it full size, and neither selects nor opens the row
                        .coverClick(Self.coverSource(row), album: ArtistPageFacts.title(row), artist: desk.model.name)
                    Text(ArtistPageFacts.title(row))
                        .help(ArtistPageFacts.title(row))
                }
            case 1:
                Text(ArtistPageFacts.year(row))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
            case 2:
                // (A2) its Type, groupKind's words - nothing for an album of yours MusicBrainz doesn't list
                Text(ArtistPageFacts.type(row))
                    .foregroundStyle(DWPalette.t2)
                    .help(ArtistPageFacts.type(row))
            case 3:
                Text(songs(row))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
            case 4:
                inYourLibrary(row)
                    // (Singles & EPs' fix round) the cell's whole width, and nothing past it: a chip wider than its
                    // column (the collection's, beside a side panel with Type shown) is cut at the column's padding,
                    // never drawn on toward Play - DWChip keeps its words whole (`.fixedSize()`)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()
            default:
                buttons(row)
            }
        }
        .opacity(dimmed(row) ? DWPalette.off : 1)
    }

    /// (U7a) Where a row's cover is whole: an album of yours, Navidrome's; one of theirs, the Archive's front.
    private static func coverSource(_ row: ArtistJoin.Row) -> CoverSource {
        switch row {
        case .yours(let mine): return .navidrome(mine.coverArt ?? "")
        case .theirs(let other): return .archive(ArchiveCoverID.addresses(release: nil, group: other.group.id))
        }
    }

    @ViewBuilder private func cover(_ row: ArtistJoin.Row) -> some View {
        switch row {
        case .yours(let mine):
            LibraryCover(id: mine.coverArt, pixels: CoverSize.row)
        case .theirs(let other):
            ArchiveCover(addresses: ArchiveCoverID.addresses(release: nil, group: other.group.id),
                         size: ArchiveCoverSize.row)
        }
    }

    /// Songs: an album of yours as Navidrome counts it; nothing for one of theirs (MusicBrainz's group carries none).
    private func songs(_ row: ArtistJoin.Row) -> String {
        guard case .yours(let mine) = row else { return "" }
        let album = desk.model.answer?.album.first { (album: Album) -> Bool in album.id == mine.albumId }
        return ArtistTotals.number(album?.songCount)
    }

    /// The In your library cell: whether the library holds it - and (A2) in Most played order its plays at the cell's
    /// end, kept whole while the format gives way.
    @ViewBuilder private func inYourLibrary(_ row: ArtistJoin.Row) -> some View {
        if let plays = desk.plays[row.key] {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                held(row)
                Text(plays)
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
                    .layoutPriority(1)
                    .help(plays)
            }
        } else {
            held(row)
        }
    }

    /// In your library: whose it is in a chip, with its format (its songs in hand) or its pressings - or "not in your
    /// library" for one nobody holds, nothing while the library hasn't said.
    @ViewBuilder private func held(_ row: ArtistJoin.Row) -> some View {
        switch row {
        case .yours(let mine):
            let format = ArtistPageFacts.format(desk.model.asks.ready[mine.albumId])
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                DWChip(words: Whose.heldLabel(personal: desk.personal, yours: mine.yours),
                       tone: ArtistPage.marked(mine, personal: desk.personal) ? .good : .plain)
                Text(format)
                    .font(Typeface.Mac.mono(.label))
                    .foregroundStyle(DWPalette.t3)
                    .help(format)
            }
        case .theirs(let other):
            if other.held == true {
                let pressings = ArtistPageFacts.pressings(other)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    DWChip(words: Whose.heldLabel(personal: desk.personal, yours: other.yours),
                           tone: MBArtistPage.marked(other, personal: desk.personal) ? .good : .plain)
                    Text(pressings)
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(DWPalette.t3)
                }
            } else if other.held == false {
                Text(ArtistPageFacts.Words.notInYourLibrary)
                    .foregroundStyle(DWPalette.t3)
            }
        }
    }

    /// The row's buttons: Play and Open for an album you have; Get for one nobody holds, Open for one of theirs the
    /// library holds - the spinner while the id bridge is asked for it.
    @ViewBuilder private func buttons(_ row: ArtistJoin.Row) -> some View {
        HStack(spacing: 6) {
            Spacer(minLength: 0)
            switch row {
            case .yours(let mine):
                Button {
                    desk.playAlbum(mine.albumId)
                } label: {
                    HStack(spacing: 4) {
                        SharpSymbol(.play)
                        Text(ArtistPageFacts.Words.play.titled)
                    }
                }
                .buttonStyle(DWButtonStyle(size: .small))
                .disabled(!desk.playsAlbum(mine.albumId))
                .accessibilityLabel(ArtistPageFacts.Words.playLabel(mine.title))
                Button(ArtistPageFacts.Words.open.titled) { open(row) }
                    .buttonStyle(DWButtonStyle(size: .small))
                    .accessibilityLabel(ArtistPageFacts.Words.openLabel(mine.title))
            case .theirs(let other):
                if desk.theirs?.opening == other.key {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(SearchWords.loading)
                } else if ArtistPageFacts.offersGet(other, mayGet: desk.mayGet) {
                    Button(ArtistPageFacts.Words.get.titled) { open(row) }
                        .buttonStyle(DWButtonStyle(kind: .on, size: .small))
                        .accessibilityLabel(ArtistPageFacts.Words.getLabel(other.title))
                } else {
                    Button(ArtistPageFacts.Words.open.titled) { open(row) }
                        .buttonStyle(DWButtonStyle(size: .small))
                        .accessibilityLabel(ArtistPageFacts.Words.openLabel(other.title))
                }
            }
        }
        .disabled(dimmed(row))
    }
}

/// (About at the top's review) The band's line across: the name's lines' centre (the words column takes it from them,
/// About under them adding none), the picture and the chips set by it - so About coming, growing or going moves
/// nothing beside or above it. Anything not set by it sits on its centre.
private extension VerticalAlignment {
    enum NameLines: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat { dimensions[VerticalAlignment.center] }
    }

    static let nameLines = VerticalAlignment(NameLines.self)
}

/// (Last.fm, slice A2) Similar Artists' row on the Mac: 16 between tiles, as the Artists grid's; the name in the
/// window's words, semibold, the line in the small ones (the Artists grid's faces).
private enum MacSimilarDrawn {
    static let gap: CGFloat = 16
    static let name = Typeface.Mac.text(.base).weight(.semibold)
    static let line = Typeface.Mac.text(.small)
}

/// (About at the top, 2 Dec) About's heading in the Mac's headers - the artist page's band and the album page's hero
/// (MacAlbumPage's About): "About" in a group box legend's face (the label's size, semibold, the label's colour), one
/// line - quieter than the page's title above it, as the drawings' description has no heading of its own - and a
/// header, so VoiceOver's Headings stop at About as they did at the pages' foot.
struct MacAboutHeading: View {
    var body: some View {
        Text(AboutWords.heading.titled)
            .font(Typeface.Mac.text(.label).weight(.semibold))
            .foregroundStyle(DWPalette.label)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// (A4) About's faces on the Mac's artist page: the subtitle and the link small (12) - (About at the top) and the
/// paragraph too, as Artist.dc.html's description in the band (`.s`; the base, 13, at the page's foot until then) - in
/// the drawing's measure (640); the page scrolls, so the opened words grow in place and have no bound of their own.
private enum MacAboutDrawn {
    static let faces = AboutFaces(subtitle: Typeface.Mac.text(.small), words: Typeface.Mac.text(.small),
                                  credit: Typeface.Mac.text(.small), gap: AboutDrawn.gap, target: 0,
                                  measure: AboutDrawn.macMeasure)
}

/// (R6) A discography row's right-click (MacColumnList's `menu`): an album of yours its page's ••• (AlbumRightClick, as
/// a tile's); nothing for one of theirs.
struct DiscographyRightClick: ViewModifier {
    let route: AlbumRoute?

    @ViewBuilder func body(content: Content) -> some View {
        if let route {
            content.modifier(AlbumRightClick(route: route))
        } else {
            content
        }
    }
}

/// (R6) A top song as Top Songs' list holds it (MacColumnList's rows are keyed by text): its rank, and - for one you
/// have - its •••'s request.
private struct TopLine: Identifiable {
    let row: TopSongs.Row
    var id: String { "top:\(row.rank)" }
    var menu: QueueMenuRequest? {
        guard case .have(let song, let album) = row.kind else { return nil }
        return QueueMenuRequest(pick: QueuePick.song(song, of: album), album: album)
    }
}

/// (R6) A top song's right-click: the song's ••• for one you have (SongRightClick), nothing for the rest.
struct SongRightClickIfHeld: ViewModifier {
    let menu: QueueMenuRequest?

    @ViewBuilder func body(content: Content) -> some View {
        if let menu {
            content.modifier(SongRightClick(menu: menu))
        } else {
            content
        }
    }
}

/// (R6) The foot line on the Mac, for whoever runs deadwax while Last.fm is off or refused - and Server settings, to
/// its Connections, where LASTFM_API_KEY is.
private struct MacLastfmFoot: View {
    let words: String

    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(words)
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
            Button(LastfmWords.serverSettings.titled) {
                navigation.open(.serverSettingsGroup(ServerSettings.connectionsGroup))
            }
            .buttonStyle(DWButtonStyle(size: .small))
        }
    }
}
