import DeadwaxCore
import SwiftUI

/// An album's page on the Mac (the redesign, slice R5 - Album.dc.html; notes/ios.md "The redesign, slice R5: an album,
/// Playlists, a playlist"), drawn in AlbumView's place by MacAlbum.page(for:): AlbumView keeps the page's model and
/// every load, wait, level warmed and let go, New mark seen and announcement, and hands this its actions (AlbumDesk) -
/// so the Mac draws and does nothing the phone's page doesn't.
///
/// - The toolbar (.bar): Play (the accent's), Shuffle, the groove, Add to Queue, Add to a playlist…, Download, then
///   Edit at its end for whoever may edit the album. Every one an existing call: Play and Shuffle AlbumView's own,
///   Add to Queue and Add to a playlist… the right-click's (QueueMenuItems), Download the album's control's
///   (AlbumDownloadMenu), Edit the •••'s Edit album. It fits every page down to the one beside the side panel's column;
///   should it ever not (a long download state in the pop-up), it folds: Play, Shuffle and the album's ••• (the
///   right-click's items, Edit album among them). The drawing's ‹ Albums is the window's own back; Play next and
///   Play last are the one Add to Queue (James, 16 Nov - the right-click offers that alone); Other pressings is left out
///   (the app has no pressings to offer). (Pins, 27 Nov) **Pin** last, reading "Pinned" and lit (DWButtonStyle's `.on`)
///   once pinned (MacPinButton) - and folded, Pin or Unpin in the •••.
/// - The hero: the cover (132), the title (.h1), the artist in the accent - a link to their page - the meta line, when
///   it was last played and how often ("Played yesterday · 12 times", MacAlbumFacts - Albums' Info says the same,
///   check 555), the chips (whose it is, and on this Mac), the mine block's Add or Remove, and the quiet lines. A
///   right-click on it is the album's ••• (as a tile's).
/// - The songs (MacColumnList): #, Title, Plays, Length, •••. A click selects, a double-click or Return plays the album
///   from the song; a right-click and the row's ••• are the song's own items. The song playing has the accent's ▶ in
///   its #. (R5's review) A disc's heading row above its first song wherever the phone's page draws one - more than one
///   disc, or a disc with a title - carrying its title (MacAlbumFacts.songLines); # is the song's own track number. A
///   nil play count is a blank, never 0. While deadwax can't be reached (or the album is gone), a song not on this Mac
///   is dimmed. The box is as tall as its rows, scrolling inside once there isn't room - (the Mac's Row Size) its rows
///   added up at View > Row Size's height (30, 40 or 52), as the list draws them. (C1 - notes/ios.md "More columns to
///   tick (C1)") Artist, Year, Format, Quality and Size, hidden until ticked, never sorting; with Artist ticked, the
///   Title's artist left out.
/// - Properties (.group): Released, Added, Format, Size (every disc's, or none), and Album info's Folder or Folders -
///   whenever Album info would show it (AlbumInfo.server, for whoever may see folders): the id bridge's answer, asked
///   here when the page's model hasn't it (with logins off, or break-glass, the model asks it for nobody's library).
/// - (Last.fm, slice A4 - lastfm.md 3.9) About: deadwax's description of the album, Wikidata's subtitle, its lines and
///   More, the link; the words one VoiceOver element, its heading a header of its own. (About at the top, 2 Dec -
///   notes/ios.md "About at the top (2 Dec)") In the hero, as Album.dc.html draws the description: the last of the
///   words beside the cover, 10 under the status words, at most 420 wide - its heading in the legend's face
///   (MacAboutHeading), then three lines - or, while an answer is still to come, the room they take (AboutPlace). (A4's
///   review, kept) The page doesn't scroll, and the songs' box's least always wins: the hero is laid out before the box
///   (its priority) and About last in it (its own), in what the box's least leaves - the lines, never grown in place,
///   when they fit, else one row, its heading and More… (a short window). (App Design's amendment, 2 Dec) And the
///   lines only when the songs' box loses nothing by them against the page as A4 drew it (`aboutUnfolds`): in the
///   windows between, the row. More, in the block or the row, opens the whole words beside the page (AboutWhole, a
///   popover: scrolling inside past 360, the link in it). The row's height (`aboutLeast`) is counted in the hero's
///   least, so the row is never pushed off the page nor drawn a sliver.
/// - The status bar: the songs, their length and their size.
/// - "Yesterday" is the calendar's, read against a `now` taken again at a day's change.
struct MacAlbumPage: View {
    let desk: AlbumDesk

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    /// (The Mac's Row Size) The rows' height, which the songs' box adds up as MacColumnList draws them.
    @Environment(\.macRowSize) private var rowSize
    /// The song row selected, by its place and id.
    @State private var selected: String?
    /// The day "Played yesterday" is read against: taken again at a day's change (midnight crossed).
    @State private var now = ArtistTotals.now()
    /// (R5's review) The id bridge's answer for Properties' folder, asked here when the page's model asked none.
    @State private var bridged: StoreAlbum?
    /// (The Mac's Row Size, after review) The page as tall as the window gives it, the hero and Properties as drawn:
    /// what the songs' box has left (`boxRoom`). 0 until measured. (About at the top) The hero's words above About -
    /// never About itself, whose lines or row turn on what the box leaves (`heroLeast`).
    @State private var pageTall: Double = 0
    @State private var wordsTall: Double = 0
    @State private var propertiesTall: Double = 0
    /// (About at the top's second review) What About draws - its lines (true) or its row - following `aboutUnfolds`:
    /// nil until the page, the hero's words and Properties are measured, About drawn unseen till then, so the first
    /// it shows is the page's own choice; the first choice at once, every flip after it (a window dragged across the
    /// height, the Played line or the chips coming in near it) eased as About's other changes are.
    @State private var aboutFolding: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The columns (Album.dc.html's .cols): Title takes what the others leave - (U5a) each by its key in what this Mac
    /// keeps of the list, the ••• (untitled) by its own word, last; (C1) five more hidden until ticked.
    static let columns = [
        MacListColumn(title: MacAlbumFacts.Words.number, width: .fixed(46), key: "number"),
        MacListColumn(title: MacAlbumFacts.Words.title, width: .flexible, key: "title"),
        MacListColumn(title: LibraryColumnWords.artist, width: .fixed(150), key: "artist", startsHidden: true),
        MacListColumn(title: LibraryColumnWords.year, width: .fixed(54), key: "year", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.plays, width: .fixed(70), key: "plays"),
        MacListColumn(title: MacAlbumFacts.Words.length, width: .fixed(66), key: "length"),
        MacListColumn(title: MacAlbumFacts.Words.format, width: .fixed(64), key: "format", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.quality, width: .fixed(80), key: "quality", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.size, width: .fixed(66), key: "size", startsHidden: true),
        MacListColumn(title: MacAlbumFacts.Words.more, width: .fixed(44), key: "more"),
    ]

    /// The drawing's numbers: the page 20 down and 22 in, the cover 132 and 18 from the words, the songs' box 18 under
    /// the hero, Properties 22 under the box with its columns 28 apart and their labels 70 and 60 wide.
    private enum Drawn {
        static let top: CGFloat = 20
        static let side: CGFloat = 22
        static let cover: CGFloat = 132
        static let coverGap: CGFloat = 18
        static let boxAbove: CGFloat = 18
        static let propertiesAbove: CGFloat = 22
        static let propertiesGap: CGFloat = 28
        static let leftLabel: CGFloat = 70
        static let rightLabel: CGFloat = 60
        static let bottom: CGFloat = 16
    }

    /// One song of the list: its place on the album, the song.
    struct Line: Identifiable {
        let index: Int
        let song: Song

        var id: String { MacAlbumFacts.lineID(index, song) }
    }

    /// What the folder ask waits on: who, which album, deadwax in reach, the model's own answer.
    private struct BridgeKey: Equatable {
        let person: Int
        let album: String
        let online: Bool
        let modelHasIt: Bool
    }

    /// The toolbar as drawn, or folded.
    private enum Fit {
        case full, folded
    }

    /// (The Mac's Row Size, after review) What the songs' box has left on the page: the page's height less its edges,
    /// the gap above the box, the hero and Properties, as they are drawn now (MacRowSize.boxRoom) - nil until measured.
    /// (About at the top) The hero at its least (`heroLeast`): About's one row counted in it, so the box's least never
    /// takes the room that row needs, and what is left over the least is About's lines' when they fit.
    private var boxRoom: Double? {
        MacRowSize.boxRoom(page: pageTall,
                           around: Double(Drawn.top + Drawn.bottom + Drawn.boxAbove) + heroLeast + propertiesTall)
    }

    /// (About at the top) The least the hero takes: the cover, or the words beside it and About's least under them,
    /// whichever is taller. The words are measured, About's least is a number - never About as drawn, so its lines or
    /// its row never feed back into the room they are chosen by.
    private var heroLeast: Double {
        max(Double(Drawn.cover), wordsTall + aboutLeast)
    }

    /// (A4's review) The least About takes on the page - its one row (MacAlbumAboutDrawn.rowTall) - none without one:
    /// (About at the top) while its place holds the words or the room, beside an album in hand.
    private var aboutLeast: Double {
        aboutShown ? MacAlbumAboutDrawn.rowTall : 0
    }

    /// (About at the top) Whether the hero draws About's place: the album in hand, and its words or the room for them.
    private var aboutShown: Bool {
        desk.model.album != nil && desk.about != .absent
    }

    /// (About at the top - App Design's amendment, 2 Dec) Whether About may unfold - its lines - or stays folded to its
    /// row: unfolded only when the songs' box loses nothing by it against the page as A4 drew it, and keeps its least
    /// (AboutBlock.MacAlbumRoom). Worked from the page, the hero's words above About, Properties and the box's rows -
    /// nothing that turns on the choice - so a window dragged taller or shorter flips it once, at one height. Nil
    /// until the page is measured (`aboutFolding`: About unseen till then) - (About at the top's third review)
    /// Properties only when it draws its box: with no facts it draws nothing and is never measured, and About must
    /// not wait on it for the page's life.
    private var aboutUnfolds: Bool? {
        guard pageTall > 0, wordsTall > 0, propertiesTall > 0 || !propertiesDrawn else { return nil }
        let songs = desk.model.songs.count
        let headings = MacAlbumFacts.songLines(desk.model.songs, headings: desk.model.headings).count - songs
        let room = AboutBlock.MacAlbumRoom(page: pageTall, edges: Double(Drawn.top + Drawn.bottom + Drawn.boxAbove),
                                           cover: Double(Drawn.cover), words: wordsTall, properties: propertiesTall,
                                           whole: rowSize.boxHeight(rows: songs, headings: headings),
                                           least: rowSize.boxLeast(rows: songs, headings: headings))
        return room.unfolds(block: MacAlbumAboutDrawn.block,
                            before: (block: MacAlbumAboutDrawn.before, row: MacAlbumAboutDrawn.beforeRow))
    }

    /// (About at the top's third review) Whether Properties draws its box - only with facts to show
    /// (`propertyFacts`, as `properties` draws them): none, and there's nothing of it to measure.
    private var propertiesDrawn: Bool {
        guard let album = desk.model.album else { return false }
        return !propertyFacts(album).isEmpty
    }

    var body: some View {
        let model = desk.model
        MacPage {
            ViewThatFits(in: .horizontal) {
                tools(.full)
                tools(.folded)
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                // (About at the top) the hero, About in it, laid out before the songs' box - in what the box's least
                // leaves it
                hero
                    .layoutPriority(2)
                if let album = model.album {
                    songs(album)
                        .padding(.top, Drawn.boxAbove)
                        .layoutPriority(1)
                    properties(album)
                        .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                            Double(frame.size.height)
                        } action: { (now: Double) -> Void in
                            propertiesTall = now
                        }
                } else {
                    waiting
                        .padding(.top, Drawn.boxAbove)
                }
            }
            .padding(EdgeInsets(top: Drawn.top, leading: Drawn.side, bottom: Drawn.bottom, trailing: Drawn.side))
            // (the Mac's Row Size, after review) the whole page the window gives it - MacPage's own frame, so nothing
            // moves - measured for what the songs' box has left
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                Double(frame.size.height)
            } action: { (now: Double) -> Void in
                pageTall = now
            }
            // (About at the top's second review) About's lines or row: the first measured choice at once, a flip after
            // it eased - at once with Reduce Motion
            .onChange(of: aboutUnfolds, initial: true) { (_: Bool?, now: Bool?) -> Void in
                guard let now, aboutFolding != nil else {
                    aboutFolding = now
                    return
                }
                withAnimation(reduceMotion ? nil : AboutDrawn.settle) { aboutFolding = now }
            }
        }
        .macStatus(MacStatusItems.Items(leading: MacAlbumFacts.status(model.songs)))
        // (C2) the song row selected is what the side panel's Info shows - selection, else playing
        .macSelects(selectedSong)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = ArtistTotals.now()
        }
        .onAppear { now = ArtistTotals.now() }
        .task(id: BridgeKey(person: server.person, album: model.route.id, online: reachability.online,
                            modelHasIt: model.store != nil)) {
            await bridge()
        }
    }

    /// (R5's review) Properties' folder as Album info has it: the id bridge's answer - the model's, or asked here (the
    /// call Album info asks, AlbumInfoAsk's) for whoever may see folders while the model has none. Nothing asked for
    /// anyone else, or while deadwax can't be reached.
    private func bridge() async {
        let model = desk.model
        guard model.store == nil, server.access.isAdmin, reachability.online, let client = server.client else { return }
        let answer = try? await client.storeAlbum(navidromeID: model.route.id)
        guard !Task.isCancelled else { return }
        bridged = answer
    }

    // MARK: the toolbar

    @ViewBuilder private func tools(_ fit: Fit) -> some View {
        HStack(spacing: 6) {
            Button(action: play) {
                HStack(spacing: 6) {
                    SharpSymbol(.play)
                    Text(PlaylistWords.play.titled)
                }
            }
            .buttonStyle(DWButtonStyle(kind: .pri))
            .disabled(desk.playable.isEmpty)
            Button(ShuffleWords.shuffle.titled, action: shuffle)
                .buttonStyle(DWButtonStyle())
                .disabled(desk.playable.isEmpty)
            switch fit {
            case .full:
                MacGroove()
                Button(AddToQueue.words.titled) { addToQueue() }
                    .buttonStyle(DWButtonStyle())
                    .disabled(queuePick == nil)
                Button(PlaylistWords.addToAPlaylistRow.titled) { addToPlaylist() }
                    .buttonStyle(DWButtonStyle())
                    .disabled(!playlistable)
                download
                Spacer(minLength: 0)
                if Managing.albumEdit(server.access.permissions).shown {
                    Button(PlaylistWords.edit.titled) { desk.edit?() }
                        .buttonStyle(DWButtonStyle())
                        .disabled(desk.edit == nil)
                        .accessibilityLabel(EditWords.menuItem)
                }
                // (Pins) Pin, or Pinned lit - the page's own pin, the •••'s (AlbumView.albumMenu)
                MacPinButton(target: desk.menu?.pin)
            case .folded:
                Spacer(minLength: 0)
                // the album's ••• - the right-click's items, Download and Edit album among them
                QueueMenu(request: desk.menu) {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(DWButtonStyle())
                .fixedSize()
                .accessibilityLabel(AlbumPageLines.moreForAlbum)
            }
        }
    }

    /// Add to Queue's songs, as the right-click has them (AddToQueue.pick) - nil, the button dimmed, without.
    private var queuePick: QueuePick<Song>? {
        guard let request = desk.menu else { return nil }
        return AddToQueue.pick(request.pick, online: reachability.online, gone: request.gone, here: downloads.isHere)
    }

    /// Add to Queue: the album after what is queued - the right-click's call.
    private func addToQueue() {
        guard let pick = queuePick else { return }
        player.addToQueue(pick, album: desk.menu?.album)
    }

    /// Add to a playlist… is offered as the right-click offers it: deadwax in reach, the album in the collection.
    private var playlistable: Bool {
        guard let request = desk.menu else { return false }
        return reachability.online && !request.gone && !request.pick.tracks.isEmpty
    }

    /// Add to a playlist…: the picker, with the album's songs - the right-click's call.
    private func addToPlaylist() {
        guard playlistable, let request = desk.menu else { return }
        navigation.playlistPick = PlaylistPickRequest(PlaylistPick(request.pick))
    }

    /// Download: the album's control in words. With nothing of it here (or a part), a click downloads it at once, as
    /// the control's arrow; otherwise a pop-up headed with the download's state, its items the control's own.
    @ViewBuilder private var download: some View {
        let album = desk.model.album
        let songs = desk.model.songs
        let state = desk.download
        let gone = desk.model.goneButHere
        Group {
            if !gone && Self.arrow(state) {
                Button(DownloadWords.controlLabel.titled) {
                    guard let album else { return }
                    downloads.download(album: album)
                    desk.asked()
                }
                .buttonStyle(DWButtonStyle())
            } else {
                DWPopUp(words: DownloadWords.controlLabel.titled) {
                    Section(AlbumDownloadMenu.title(state, songs: songs, album: album, downloads: downloads, server: server)) {
                        ForEach(AlbumDownloadMenu.items(state, songs: songs, gone: gone, downloads: downloads),
                                id: \.self) { (choice: DownloadChoice) in
                            Button(choice.label.titled, systemImage: choice.symbol, role: choice.isDestructive ? .destructive : nil) {
                                act(choice)
                            }
                        }
                    }
                }
            }
        }
        .disabled(album == nil || !downloads.isOpen || (gone && state == .none))
        .accessibilityValue(DownloadWords.controlValue(state, device: Platform.device) ?? "")
    }

    /// The control's arrow states: nothing here, or a part.
    private static func arrow(_ state: AlbumDownload) -> Bool {
        switch state {
        case .none, .partial: return true
        default: return false
        }
    }

    /// A Download pop-up's item, as the control carries it out.
    private func act(_ choice: DownloadChoice) {
        guard let album = desk.model.album else { return }
        switch choice {
        case .download, .downloadAgain:
            downloads.download(album: album)
            desk.asked()
        case .remove:
            downloads.remove(album: album.id)
            player.say(DownloadWords.removed(album.name ?? "", device: Platform.device))
        }
    }

    // MARK: the hero

    private var hero: some View {
        let model = desk.model
        // a right-click on it: the album's own •••, as a tile's
        let menu = desk.menu
        return HStack(alignment: .top, spacing: Drawn.coverGap) {
            CoverImage(id: model.coverArt, size: Drawn.cover)
                .frame(width: Drawn.cover, height: Drawn.cover)
                .clipShape(DWCorners.coverShape)
                .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                .accessibilityHidden(true)
                // (U7a) a click on the cover shown opens it full size; VoiceOver's button of its own
                .opensFullSize(.navidrome(model.coverArt ?? ""), album: model.name, artist: model.artist)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.name)
                        .font(Typeface.Mac.text(.h1).weight(.bold))
                        .foregroundStyle(DWPalette.text)
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                    if !model.artist.isEmpty {
                        artistLine
                            .padding(.top, 4)
                    }
                    if !model.meta.isEmpty {
                        Text(model.meta)
                            .font(Typeface.Mac.text(.base))
                            .foregroundStyle(DWPalette.t2)
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                    if let album = model.album, let played = MacAlbumFacts.played(album, now: now) {
                        Text(played)
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.t3)
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                    chips
                        .padding(.top, 10)
                    mine
                    lines
                }
                .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                    Double(frame.size.height)
                } action: { (now: Double) -> Void in
                    wordsTall = now
                }
                // (About at the top) About, the last of the hero's words - laid out after them, in what they leave
                if aboutShown {
                    // (About at the top's second review) unseen, untouchable and unread until the page is measured
                    About(slot: desk.about, unfolds: aboutFolding ?? true)
                        .opacity(aboutFolding == nil ? 0 : 1)
                        .allowsHitTesting(aboutFolding != nil)
                        .accessibilityHidden(aboutFolding == nil)
                        .layoutPriority(-1)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .macContextMenu { QueueMenuItems(request: menu, rightClick: true) }
    }

    /// The artist: a link to their page in the accent (AlbumHero's rule), the accent unlinked while it may still become
    /// one, the second colour once the album named nobody to go to.
    @ViewBuilder private var artistLine: some View {
        let model = desk.model
        let words = Text(model.artist)
            .font(Typeface.Mac.text(.h3))
            .lineLimit(1)
        switch model.artistLink {
        case .link(let id):
            Button {
                navigation.open(.artist(ArtistRoute(id: id, preview: Artist(id: id, name: model.artist))))
            } label: {
                words.foregroundStyle(DWPalette.acc)
            }
            .buttonStyle(.plain)
        case .pending:
            words.foregroundStyle(DWPalette.acc)
        case .plain:
            words.foregroundStyle(DWPalette.t2)
        }
    }

    /// Whose it is (its place held while that's still to come) and how much of it is on this Mac.
    private var chips: some View {
        let model = desk.model
        return HStack(spacing: 6) {
            DWChip(words: model.mine.badge, tone: model.mine.yours == true ? .good : .plain)
                .opacity(model.badgeShown ? 1 : 0)
                .accessibilityHidden(!model.badgeShown)
            if let words = Self.downloadChip(desk.download) {
                DWChip(words: words, tone: Self.downloadTone(desk.download))
            }
        }
    }

    /// The download's chip: "On this Mac" once it is all here, else the album's line ("Downloading - 4 of 12") -
    /// nothing for none.
    private static func downloadChip(_ download: AlbumDownload) -> String? {
        if case .downloaded = download { return MacAlbumFacts.Words.onDevice(Platform.device) }
        return DownloadWords.albumLine(download, device: Platform.device)
    }

    private static func downloadTone(_ download: AlbumDownload) -> DWChip.Tone {
        switch download {
        case .failed: return .caution
        default: return .plain
        }
    }

    /// The mine block's Add to my library or Remove from my library, its line and a refusal - as the phone's page
    /// offers them (logins on, with a library of your own).
    @ViewBuilder private var mine: some View {
        let model = desk.model
        if model.mineBlockShown {
            VStack(alignment: .leading, spacing: 6) {
                if let note = mineLine, !note.isEmpty {
                    Text(note)
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityFocused(desk.noteFocused)
                }
                if let action = model.mine.action {
                    Button(Whose.button(action, busy: model.busy).titled) {
                        if !model.busy { desk.change(action) }
                    }
                    .buttonStyle(DWButtonStyle(kind: action == .add ? .pri : .normal))
                    .opacity(model.busy ? DWPalette.off : 1)
                }
                if let unheard = model.unheard {
                    Text(unheard)
                        .font(Typeface.Look.text(.smallButton))
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let refused = model.refused {
                    ErrorNote(refused)
                }
            }
            .padding(.top, 10)
        }
    }

    /// Whose line - with its download going from this Mac too, while Remove would take it (MineBlock's rule).
    private var mineLine: String? {
        let mine = desk.model.mine
        guard desk.goesToo, mine.action == .remove else { return mine.note }
        return [mine.note, AutoDownloadWords.goesToo(Platform.device)].compactMap { $0 }
            .filter { (line: String) -> Bool in !line.isEmpty }.joined(separator: " ")
    }

    /// The phone page's quiet lines: the album gone from the collection with songs of it here, and what your library
    /// says of it.
    @ViewBuilder private var lines: some View {
        let model = desk.model
        let said = [model.goneButHere ? desk.note : nil, desk.libraryLine].compactMap { $0 }
        ForEach(said, id: \.self) { (line: String) in
            Text(line)
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.t3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
    }

    /// No album to draw yet: its wait, its failure (Try again), or why nothing was asked.
    @ViewBuilder private var waiting: some View {
        let model = desk.model
        if model.empty {
            ErrorNote(text: ErrorWords.albumGone)
        } else if let failure = model.failure {
            let retry = !model.gone
            VStack(alignment: .leading, spacing: 8) {
                ErrorNote(failure, gone: ErrorWords.albumGone, retry: retry)
                if retry {
                    Button(LibraryWords.tryAgain.titled, action: desk.refresh)
                        .buttonStyle(DWButtonStyle())
                }
            }
        } else if let note = desk.note {
            Text(note)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
        } else {
            ProgressView()
                .accessibilityLabel(AlbumPageLines.loading)
        }
    }

    // MARK: the songs

    private func songs(_ album: Album) -> some View {
        let songs = desk.model.songs
        let rows = songs.enumerated().map { (index: Int, song: Song) -> Line in Line(index: index, song: song) }
        // (R5's review) a disc's heading row above its first song, as the phone's page draws its headings
        let drawn = MacAlbumFacts.songLines(songs, headings: desk.model.headings)
        let headings = drawn.count - rows.count
        let heard = player.current?.track
        // (C1) an MP4 called ALAC or AAC once for the album, as Properties; the Title's artist left to Artist ticked
        let alac = MacColumnFacts.alac(songs)
        let byArtist = MacColumnStore.shared.kept("album").ticked.contains("artist")
        // the box as tall as its rows, its headings and its edge while there is room, scrolling within it once there
        // isn't - never asked to be shorter than three rows unless it is shorter still. (The Mac's Row Size) Each row at
        // the height the list draws it (MacRowSize.boxHeight), the headings' and the header's as they are - and (after
        // review) its least never more than the page has left for it, so a short window at Large keeps Properties on
        // the page
        let tall = CGFloat(rowSize.boxHeight(rows: rows.count, headings: headings))
        let least = CGFloat(rowSize.boxLeast(rows: rows.count, headings: headings, room: boxRoom))
        // (R6's review) a double-click on a song's ••• is the menu's, never the song played as well (MacTable.opens)
        // (U5a) its rules drag and its columns hide, kept on this Mac - every album one list
        // (U6a) its songs named for type to select, its selection one Escape lets go
        return MacColumnList(columns: Self.columns, rows: rows, lines: drawn, controls: [Self.columns.count - 1],
                             key: "album", hideable: true,
                             named: { (line: Line) -> String in line.song.title ?? "" }, letsGo: true,
                             selected: $selected,
                             open: { (line: Line) -> Void in open(line) },
                             menu: { (line: Line) -> SongRightClick in SongRightClick(menu: row(line, album)) }
        ) { (line: Line, column: Int) in
            cell(line, column, album: album, heard: heard, alac: alac, byArtist: byArtist)
        }
        .frame(minHeight: least, maxHeight: tall)
        .clipShape(DWCorners.boxShape)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.frame, lineWidth: 1))
    }

    /// (Credits, C2) A song's own items - its right-click's and its •••'s - with Song info: the row selected, and Info
    /// shown in the side panel, which follows the selection (`selectedSong`).
    private func row(_ line: Line, _ album: Album) -> QueueMenuRequest {
        var request = desk.row(line.song, album)
        request.songInfo = {
            selected = line.id
            navigation.showPanel(.info)
        }
        return request
    }

    /// (C2) The song row selected, as the side panel's Info shows it - the song with its album; none while no row is.
    private var selectedSong: MacSelection.Subject? {
        let songs = desk.model.songs
        guard let selected, let album = desk.model.album,
              let index = songs.indices.first(where: { (index: Int) -> Bool in
                  MacAlbumFacts.lineID(index, songs[index]) == selected
              }) else { return nil }
        return .song(InfoSong(song: songs[index], album: album))
    }

    /// A song not on this Mac while deadwax can't be reached (or the album is gone): dimmed, playing nothing.
    private func dimmed(_ song: Song) -> Bool {
        desk.offline && !downloads.state(song.id).isHere
    }

    @ViewBuilder
    private func cell(_ line: Line, _ column: Int, album: Album, heard: QueueTrack?, alac: Bool, byArtist: Bool) -> some View {
        let song = line.song
        Group {
            // (C1) by key, so a column put in never moves another's cell
            switch Self.columns[column].key {
            case "number":
                if PlayingBars.marks(song, heard: heard) {
                    // the song playing: the accent's ▶ in its number's place, read from the player, never a play
                    SharpSymbol(.play)
                        .foregroundStyle(DWPalette.acc)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(LibraryColumnWords.playing)
                } else {
                    // the song's own track number - its disc is the heading row above it
                    Text(AlbumPageLines.number(song))
                        .font(Typeface.Mac.mono(.small))
                        .foregroundStyle(DWPalette.t2)
                }
            case "title":
                HStack(spacing: 6) {
                    Text(song.title ?? "")
                        // (U6b, Q12) the whole words under the pointer, however narrow the column - the title's, and the artist's
                        .help(song.title ?? "")
                    if !byArtist, let artist = AlbumPageLines.artistShown(song, albumArtist: album.artist) {
                        Text(artist)
                            .foregroundStyle(DWPalette.t2)
                            .help(artist)
                    }
                    let state = downloads.state(song.id)
                    if let mark = DownloadWords.mark(state) {
                        DownloadMark(mark: mark, fraction: DownloadWords.Mark.fraction(state),
                                     font: Typeface.symbol(.caption2))
                            .fixedSize()
                    }
                }
            case "artist":
                MacSongArtist(song: song)
            case "year":
                MacReadout(words: MacColumnFacts.year(song))
            case "plays":
                Text(MacAlbumFacts.plays(song.playCount))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t3)
            case "length":
                Text(Format.trackTime(song.duration))
                    .font(Typeface.Mac.mono(.small))
                    .foregroundStyle(DWPalette.t2)
            case "format":
                MacReadout(words: MacColumnFacts.format(song, alac: alac))
            case "quality":
                MacReadout(words: MacColumnFacts.quality(song, alac: alac))
                    .accessibilityLabel(MacColumnFacts.quality(song, alac: alac, spoken: true))
            case "size":
                MacReadout(words: MacColumnFacts.size(song))
            default:
                QueueMenu(request: row(line, album)) {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(DWPalette.t3)
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.plain)
                .accessibilityLabel(AlbumPageLines.moreForSong(song.title ?? ""))
            }
        }
        .opacity(dimmed(song) ? DWPalette.off : 1)
    }

    /// A song opened - a double-click, Return, VoiceOver's action: the album from it, as a row's tap on the phone - (C2,
    /// App Design's ruling of 1 Dec) the page's song selection let go first, so Info goes back to Playing.
    private func open(_ line: Line) {
        guard !dimmed(line.song) else { return }
        selected = nil
        desk.playFrom(line.song)
    }

    /// (C2, App Design's ruling of 1 Dec) The toolbar's Play and Shuffle: the page's song selection let go first, as a
    /// song opened lets it go - playback begun from the page, Info goes back to Playing. A click still selects a song to
    /// look at.
    private func play() {
        selected = nil
        desk.play()
    }

    private func shuffle() {
        selected = nil
        desk.shuffle()
    }

    // MARK: Properties

    @ViewBuilder private func properties(_ album: Album) -> some View {
        let facts = propertyFacts(album)
        let left: Set<String> = [MacAlbumFacts.Words.released, MacAlbumFacts.Words.added]
        if !facts.isEmpty {
            MacGroupBox(legend: MacAlbumFacts.Words.properties, ground: DWPalette.bg) {
                HStack(alignment: .top, spacing: Drawn.propertiesGap) {
                    factColumn(facts.filter { (fact: MacAlbumFacts.Fact) -> Bool in left.contains(fact.label) },
                               label: Drawn.leftLabel)
                    factColumn(facts.filter { (fact: MacAlbumFacts.Fact) -> Bool in !left.contains(fact.label) },
                               label: Drawn.rightLabel)
                }
            }
            .padding(.top, Drawn.propertiesAbove)
        }
    }

    /// Properties' facts: the album's, its songs', and Album info's own row, by its rule - "Folder" or "Folders" -
    /// from the model's bridge answer or this page's. (About at the top's third review) One place, so the box and
    /// `propertiesDrawn` never disagree.
    private func propertyFacts(_ album: Album) -> [MacAlbumFacts.Fact] {
        let folder = AlbumInfo.server(store: desk.model.store ?? bridged, folders: server.access.isAdmin).first
        return MacAlbumFacts.properties(album, songs: desk.model.songs, folder: folder)
    }

    // MARK: (Last.fm, slice A4) About

    /// (About at the top) About in the hero, on the page that doesn't scroll: 10 under the status words, its heading in
    /// the legend's face (MacAboutHeading) and 6 under it the words, at most 420 wide - its lines, their height their
    /// own (never grown in place), when the hero has room for them; else (ViewThatFits) one row, its heading and More….
    /// While an answer is still to come, the same place held unseen (AboutPlace's room; the row's room the row). More,
    /// in either, opens the whole words beside the page (AboutWhole, in a popover). The words ONE VoiceOver element
    /// (AboutSpoken), the heading a header of its own. (App Design's amendment, 2 Dec) The lines only where the page
    /// says the songs lose nothing by them (`unfolds`, MacAlbumPage's aboutUnfolds); else the row whatever the room.
    private struct About: View {
        let slot: AboutBlock.Slot
        let unfolds: Bool

        /// The whole words open beside the page.
        @State private var whole = false

        var body: some View {
            Group {
                if unfolds {
                    ViewThatFits(in: .vertical) {
                        block
                        row
                    }
                } else {
                    row
                }
            }
            .appPopover(isPresented: $whole) {
                if let drawn = slot.drawn {
                    AboutWhole(drawn: drawn, faces: MacAlbumAboutDrawn.faces)
                }
            }
            .onChange(of: slot) { (_: AboutBlock.Slot, _: AboutBlock.Slot) -> Void in whole = false }
        }

        /// About's lines: its heading, 6, the words - or the room they take, held.
        private var block: some View {
            AboutPlace(slot: slot, faces: MacAlbumAboutDrawn.faces,
                       opens: { () -> Void in whole = true }) { (words: AboutWordsElement) in
                VStack(alignment: .leading, spacing: AboutDrawn.gap) {
                    MacAboutHeading()
                    words
                }
                .padding(.top, AboutDrawn.macAlbumAbove)
            }
            .fixedSize(horizontal: false, vertical: true)
        }

        /// The hero too short for the lines, or the songs losing by them: About's heading and More… beside it - held
        /// unseen as the room is.
        @ViewBuilder private var row: some View {
            let drawn = HStack(alignment: .center, spacing: AboutDrawn.macRowGap) {
                MacAboutHeading()
                Button(AboutWords.moreWords.titled) { whole = true }
                    .buttonStyle(DWButtonStyle(size: .small))
                Spacer(minLength: 0)
            }
            .padding(.top, AboutDrawn.macAlbumAbove)
            switch slot {
            case .words:
                drawn
                    .transition(.opacity)
            case .room:
                drawn
                    .hidden()
                    .accessibilityHidden(true)
                    .transition(.opacity)
            case .absent:
                EmptyView()
            }
        }
    }

    /// (Info sorted, 2 Dec: "a fact row has one typeface") Each value in the words' face at the row's 11.5, the Folder
    /// alone (a path) in M PLUS 1 Code - a row as tall as before in either face: its label's 12 sets it.
    private func factColumn(_ facts: [MacAlbumFacts.Fact], label: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(facts) { (fact: MacAlbumFacts.Fact) in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(fact.label)
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(DWPalette.t2)
                        .frame(width: label, alignment: .leading)
                    (fact.path ? Text(fact.value).font(Typeface.Mac.mono(.label))
                               : Text(fact.value).font(Typeface.Mac.text(.label)))
                        .foregroundStyle(DWPalette.head)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// (A4) About's faces on the Mac's album page: the subtitle and the link small (12) - (About at the top) and the
/// paragraph too, Album.dc.html's description (`.s`; the base, 13, under Properties until then) - at its measure (420).
/// (A4's review) Its foot always drawn under words, a small button's 22 tall - so the lines' height never waits on
/// whether they run past (More), and the page's choice of them or the row never turns on a measure. The row: 10 under
/// the status words, a small button tall (MacLook's 22 - the heading's 11.5 shorter).
private enum MacAlbumAboutDrawn {
    static let faces = AboutFaces(subtitle: Typeface.Mac.text(.small), words: Typeface.Mac.text(.small),
                                  credit: Typeface.Mac.text(.small), gap: AboutDrawn.gap, target: 0,
                                  measure: AboutDrawn.macAlbumMeasure, footLeast: CGFloat(MacLook.smallButtonHeight))
    static let rowTall = Double(AboutDrawn.macAlbumAbove) + MacLook.smallButtonHeight

    /// (About at the top - App Design's amendment, 2 Dec) A line of the Mac's words as drawn, a multiple of its size:
    /// held at 1.35 (Typeface.lineHeight, macOS 26 on), else M PLUS 1's own - its ascender 1160 and descender 288 of
    /// 1000, every weight (Typeface's wordsBaselineUnderCentre takes the same).
    static var line: Double {
        if #available(iOS 26.0, *) {
            return Double(Typeface.lineHeight)
        }
        return 1.448
    }

    /// About unfolded, as its room is laid out (AboutBlock.room): 10 under the status words, the heading's line (the
    /// label's 11.5), 6, a subtitle's line, 6, the paragraph's lines (12), 6, the foot, a small button tall.
    static var block: Double {
        Double(AboutDrawn.macAlbumAbove) + line * Typeface.Mac.Size.label.rawValue + gap + line * small + gap
            + Double(AboutBlock.lines) * line * small + gap + MacLook.smallButtonHeight
    }

    /// About as A4 drew it - under Properties, kept only to be measured against: its group box 22 under Properties,
    /// 14 over a subtitle's line (12), 6, four lines of the paragraph (13), 6, the foot (22), 12 under it; or its row,
    /// 12 under Properties, a small button tall.
    static var before: Double {
        22 + 14 + line * small + 6 + 4 * line * Typeface.Mac.Size.base.rawValue + 6 + MacLook.smallButtonHeight + 12
    }
    static let beforeRow = 12 + MacLook.smallButtonHeight

    private static var small: Double { Typeface.Mac.Size.small.rawValue }
    private static var gap: Double { Double(AboutDrawn.gap) }
}

/// (C1) A cell of a new column in the readout's face, small, in t2: Length, Plays, Year, Format, Quality, Size.
struct MacReadout: View {
    let words: String

    var body: some View {
        Text(words).font(Typeface.Mac.mono(.small)).foregroundStyle(DWPalette.t2)
    }
}

/// (C1) A song's Artist cell: the base face in t2, the whole name under the pointer however narrow (Q12).
struct MacSongArtist: View {
    let song: Song

    var body: some View {
        Text(song.artist ?? "").help(song.artist ?? "").foregroundStyle(DWPalette.t2)
    }
}

/// A song row's right-click (MacColumnList's `menu`): the song's own ••• items, as its ••• offers them.
struct SongRightClick: ViewModifier {
    let menu: QueueMenuRequest

    func body(content: Content) -> some View {
        content.macContextMenu { QueueMenuItems(request: menu, rightClick: true) }
    }
}
