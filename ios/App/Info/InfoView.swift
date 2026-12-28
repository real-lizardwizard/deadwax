import DeadwaxCore
import SwiftUI

/// Info (ui/src/app/InfoSheet.tsx, D8), for the song playing: on the phone a tab of Now Playing's sheet, in the Mac's
/// side panel the dock's Info tab.
///
/// About, for everyone: The song (its title, artist, "Track 4 of 10 · 7:05 · played 12 times", the disc line,
/// "Written by …"), The album (its cover, "1973 · Harvest · FLAC · 10 songs", "This pressing: …" - going to the
/// album when the queue knows its id), The artist (the name, Phase 1), Sound (Format, Gapless On, Normalization in
/// a listener's words, as the queue settled the entry's level), and last, for an admin, On the server - the
/// album's folder, to copy. Every line is Core's: AboutCard.about on the queue's entry and the album it was played
/// from, LevelWords.soundRows.
///
/// Debug, an admin's alone (InfoTab.tabs): The file, Sent to this device (Sent as, Normalization in Debug's words,
/// Gapless, then the engine's own rows, read again each second while Debug is the tab chosen and can be seen - in the
/// Mac's side panel not while the panel keeps Info hidden under another tab (`dockTabShown`, Speed B's review), read
/// afresh as it shows) and Fields from Navidrome, on the album answer as Navidrome sent it - asked again only for an
/// album the queue was played from, "Not known" otherwise, as the web's is with no album in hand. A tab strip only
/// where there is a choice; the role going while Debug shows draws About, and coming back opens on About. Each tab
/// opens at its top.
///
/// Phase 2 (phase2-downloads.md 4.4): Sound gains "Plays from" after the web's three rows - this phone, and how its copy
/// was checked, or streamed (what is heard: with Debug's "Stream even when downloaded" on, streamed) - and Debug's Sent
/// to this device gains "On this phone", the check and STREAMINFO's facts in Debug's words.
///
/// The EQ (eq.md 3.1, app 0.5): Sound gains "EQ" after Plays from while it is on - "Bass Boost on James's AirPods Pro,
/// preamp -6.1 dB" - and Debug's Sent to this device gains "EQ" after the engine's rows: what its unit does with the
/// sound now.
///
/// Album info (notes/ios.md "Album info"): The album gains an "Album info" row under its card while the queue knows the
/// album's id - everything known of the album, pushed here (AlbumInfoList, by value: AlbumInfoPush), its Back to Info
/// and Info's own Done. It stays on the album it was opened for when the song changes; Back is Info for the song playing.
///
/// (The redesign, slice R3b - notes/ios.md "The redesign, slice R3b: the Queue, Info and the EQ inside"; iInfo.dc.html)
/// On the phone, in the sheet (`sheet`), iInfo: the song's row (its cover, title, artist in the accent, "Album · Year"),
/// then This song and The album as groups of kv rows (AboutCard.facts - Played "19 times · today", the day only where the
/// song's answer has a date; Sound's rows in This song, its Format first), Album info the album's last row, and Go to
/// album and Go to artist under them. An admin's About or Debug is a segmented control under the song's row, the choice
/// the sheet's (`picked`), so the strip's taps keep it; Debug's sections are groups too.
///
/// (The panel review's R16 - notes/ios.md "The panel review, R16: the Mac's dock tabs (2026-11-26)"; Albums.dc.html's
/// panel, for a song) In the Mac's dock no bar, no title, no Done - Escape is the panel's (MacPanel): the song's cover
/// (112, a cover's corners) beside its title (18, bold), its artist in the accent, "Album · Year" and its facts in M PLUS
/// 1 Code ("FLAC 16/44.1 · 24 MB · 921 kbps"); an admin's About or Debug in the look's segmented control; About's Go to
/// album (the primary), Go to artist and Album info as a row of the look's buttons; then the same facts as the phone's
/// in `.group`s - Properties (the song's, Sound's, Plays from and the EQ), The album - each a `.kv` of DockFact, a
/// number, a time or a path in M PLUS 1 Code; Debug's sections as groups too. Album info is pushed with `‹ Info`
/// (DockBack) in the bar's place.
///
/// (Credits, slice C2 - notes/ios.md "Credits on Info, slice C2 (27 Nov)"; deadwax-plans/credits.md) Credits, the song's
/// from MusicBrainz (CreditsModel asks, CreditsGroup draws, Core's CreditsBlock words): on the phone a group between This
/// song and The album, on the Mac a box between the ways on and Properties. The rest of Info never waits for them.
/// And Info for any song of an album page, not only the one playing (`about`, InfoSong): its row's ••• "Song info" - on
/// the phone this page in a sheet of its own (`done`: its bar titled Info, its Done), on the Mac the side panel's Info,
/// following the row selected. About such a song is a playing song's but Sound's Format alone, no EQ, no Debug and no
/// Go to album (the album is the page it came from); Go to artist and a performer's row put the sheet down first.
///
/// (Info sorted, 2 Dec - notes/ios.md "Info, sorted (2 Dec)"; iInfoSorted.dc.html, MacInfoHeads.dc.html. James, 1 Dec:
/// "the info in "about" could be organized a bit better overall, it's not easy to find what i'm looking for") About, on
/// both, top to bottom: the song's row (the Mac's head no longer has its facts line - each is a row below); About or
/// Debug; Go to album and Go to artist, moved up from the foot; Credits; The song (Track, Disc, Length, Played - Written
/// by only when the credits give no writers, AboutFacts.songRows); The album (Released, Label, Songs, This pressing, then
/// Album info - on the Mac a small button in its box, moved out of the ways on); Sound (Format, Size, Plays from,
/// Normalization, Gapless, the EQ while it is on - AboutFacts.sound); and an admin's On the server (Folder, moved out of
/// The album). The phone's group headings white at 16, with more room above (PhoneGroup's `loud`, InfoGroups); the Mac's
/// boxes loud (`.dw.loud`: MacGroupBox's, DockFact's and the Credits box's heads). Debug's groups are Info's too, and
/// as loud. Every fact's value in the words' face but a path's (InfoRow's `path`: the Folder), "a fact row has one
/// typeface".
struct InfoView: View {
    @Environment(PlayerModel.self) private var player
    @Environment(EQModel.self) private var eq
    @Environment(ServerModel.self) private var server
    @Environment(DownloadModel.self) private var downloads
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    /// (The Mac app, slice 3) Drawn in the desktop frame's side panel - (R16) Album info pushed with `‹ Info` there.
    @Environment(\.inSidePanel) private var inSidePanel
    @Environment(\.dynamicTypeSize) private var typeSize
    /// (Speed B's review, finding 2) Info's tab is the one showing in the Mac's side panel - false while the panel keeps
    /// Info hidden under another tab (MacPanel's DockLayer); true everywhere else, the phone's Info included.
    @Environment(\.dockTabShown) private var tabShown
    /// (R3b) In Now Playing's sheet: its top (`‹ Now Playing`, the strip) - nil in the Mac's side panel.
    private let sheet: SheetTop?
    /// (R3b) About or Debug, the sheet's when it hands one over (kept while another tab shows), else this page's own.
    private let handed: Binding<InfoTab>?
    /// (C2) A song of an album page, shown in place of the one playing - nil: the song playing.
    private let about: InfoSong?
    /// (C2) This page's own sheet's Done (SongInfoSheet) - nil in Now Playing's sheet and the Mac's side panel.
    private let done: (() -> Void)?
    @State private var own: InfoTab = .about
    /// (C2) The song's credits, asked as it shows.
    @State private var credits = CreditsModel()
    /// (C2) "Choose a release in Edit album" on the phone: Edit album over this page.
    @State private var editing: AlbumEditRequest?
    @State private var said: InfoAsk.Said?
    @State private var raw: (albumID: String, answer: RawJSON?)?
    /// Debug's second hand: the engine's rows are read again as it moves.
    @State private var tick = 0
    /// (R3b) The day Played's words are said against: moved at midnight and whenever Info comes up.
    @State private var now = ArtistTotals.now()

    /// (R3b) The phone's: the song's row's cover (iInfo's 64), its gap, the page's sides, the room above the two ways on
    /// (Info sorted: 10, iInfoSorted's - 18 at the foot, until then) and between them (8), and under the page (34, the
    /// drawing's foot). (Info sorted) The Mac's Album info button 10 under The album's rows (the box's 5 taken off).
    private static let songCover: CGFloat = 64
    private static let songGap: CGFloat = 12
    private static let side: CGFloat = 16
    private static let goesAbove: CGFloat = 10
    private static let goesGap: CGFloat = 8
    private static let foot: CGFloat = 34
    private static let macAlbumInfoAbove: CGFloat = 10 - DockLook.factRows

    init(sheet: SheetTop? = nil, picked: Binding<InfoTab>? = nil, about: InfoSong? = nil, done: (() -> Void)? = nil) {
        self.sheet = sheet
        handed = picked
        self.about = about
        self.done = done
    }

    /// About or Debug, wherever it is kept.
    private var picked: Binding<InfoTab> { handed ?? $own }

    /// (C2) The song shown: the album page's, else the one playing.
    private var shown: QueueEntry? { about?.entry ?? player.current }

    var body: some View {
        let admin = server.access.isAdmin
        //? (C2) Debug is the song playing's - how it is sent, the engine - so a song of an album page has About alone
        let tabs = InfoTab.tabs(admin: admin && about == nil)
        let tab = InfoTab.shown(picked.wrappedValue, admin: admin && about == nil)
        NavigationStack {
            page(tabs: tabs, tab: tab, admin: admin)
                //? by value, on the stack's root rather than the List (drawn afresh for each song): the page stays on the
                //? album it was opened for when the song changes under it
                .navigationDestination(for: AlbumInfoPush.self) { push in
                    //? (Info sorted's review) in the Mac's Info tab, as loud as the rest of it
                    AlbumInfoList(album: push.album, loud: true)
                        //? (R16) in the Mac's dock, `‹ Info` in the bar's place; the phone's bar and Back as they were
                        .dockBack(inSidePanel ? InfoWords.title : nil)
                }
        }
        .task(id: shown?.track.id) { await askDetails() }
        //? (C2) the credits: asked again for another song, another person, or deadwax come back - (its review) or the
        //? song's album written (Edit album: a release chosen), whose kept answers are let go
        .task(id: "\(server.person)|\(shown?.track.id ?? "")|\(reachability.online)|\(creditsWrites)") {
            await askCredits()
        }
        .task(id: rawAsk(tab)) { await askRaw(tab) }
        //? (C2) "Choose a release in Edit album" on the phone: over this page, which is over the tabs (Now Playing's
        //? cover, or a song's sheet) - the Mac's is Settings' Edit an album page (AppNavigation.editAlbum)
        .appSheet(item: $editing) { (request: AlbumEditRequest) in
            EditAlbumSheet(request: request)
                .macSheet()
        }
        //? Debug's second hand, while it can be seen: (Speed B's review) stopped while the Mac's panel keeps Info hidden,
        //? and started again as it shows - its rows read afresh then, the body drawn again as `tabShown` changes. On the
        //? phone `tabShown` is always true: started again as `tab` changes, as it was
        .task(id: "\(tab)|\(tabShown)") { await ticking(tab, shown: tabShown) }
        .onChange(of: admin) { _, now in
            //? the role gone: About, and the Debug chosen before forgotten when it comes back
            if !now { picked.wrappedValue = .about }
        }
        //? (R3b) "today" moves at midnight, and with the clock or the zone changed
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = ArtistTotals.now()
        }
        .onAppear { now = ArtistTotals.now() }
    }

    /// The page: the phone's in the sheet, under its top; the Mac's in the side panel, with no bar (R16).
    @ViewBuilder
    private func page(tabs: [InfoTab], tab: InfoTab, admin: Bool) -> some View {
        if let sheet {
            phonePage(tabs: tabs, tab: tab, admin: admin)
                .sheetTop(sheet) {}
        } else if let done, !inSidePanel {
            //? (C2) a song of an album page, in a sheet of its own: the phone's page under the sheet's bar (SongInfoSheet's)
            //? - (its review) on the panel's ground, as Now Playing's Info is presented, so the page shows one ground
            phonePage(tabs: tabs, tab: tab, admin: admin)
                .background(DWPalette.panel)
                .songInfoBar(done)
        } else {
            macPage(tabs: tabs, tab: tab, admin: admin)
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: the phone's page (R3b)

    @ViewBuilder
    private func phonePage(tabs: [InfoTab], tab: InfoTab, admin: Bool) -> some View {
        if let entry = shown {
            let facts = aboutFacts(entry, folders: admin)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    songRow(entry, facts: facts)
                    if tabs.count > 1 {
                        DWSegmented(options: tabs, words: { (each: InfoTab) -> String in each.label }, chosen: picked,
                                    spoken: InfoWords.title, large: true)
                            .padding(.top, Self.songGap)
                    }
                    switch tab {
                    case .about: phoneAbout(entry, facts: facts)
                    case .debug: phoneDebug(entry)
                    }
                }
                .padding(.horizontal, Self.side)
                .padding(.top, CGFloat(PhoneLook.topGap) / 2)
                .padding(.bottom, Self.foot)
            }
            .scrollContentBackground(.hidden)
            //? each tab, and each song, from its top
            //? (C2) and by the song's id too: an album page's songs share one key, and Credits' "N more credits" folds again
            .id("\(tab.rawValue)|\(entry.key)|\(entry.track.id)")
        } else {
            Spacer()
        }
    }

    /// The song's row (iInfo's top): its cover, its title, its artist in the accent and "Wilco (The Album) · 2009" -
    /// one element, as About's song card was; every line wraps, as they did.
    private func songRow(_ entry: QueueEntry, facts: AboutFacts) -> some View {
        let track = entry.track
        return HStack(spacing: Self.songGap) {
            CoverImage(id: track.coverArt, size: Self.songCover)
                .frame(width: Self.songCover, height: Self.songCover)
                .clipShape(Corners.artShape)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(Typeface.Phone.text(.row).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                if !track.artist.isEmpty {
                    Text(track.artist)
                        .font(Typeface.Phone.text(.row))
                        .foregroundStyle(DWPalette.acc)
                }
                if !facts.line.isEmpty {
                    Text(facts.line)
                        .font(Typeface.Phone.text(.small))
                        .foregroundStyle(DWPalette.t2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// iInfoSorted's About (Info sorted, 2 Dec): the two ways on, then Info's groups - (C2) Credits, The song, The album
    /// (Album info its last row), Sound and an admin's On the server.
    @ViewBuilder
    private func phoneAbout(_ entry: QueueEntry, facts: AboutFacts) -> some View {
        let track = entry.track
        let song = songShown(entry)
        let state = credits.state(for: track.id, online: creditsReach)
        let card = AboutCard.about(track: AboutTrack(entry: track), album: playedAbout(track), details: saidDetails(track)).album
        let id = card?.id.flatMap { $0.isEmpty ? nil : $0 }
        //? Written by only when the credits give no writers: said once
        let mine = facts.songRows(credited: CreditsBlock.writes(state))

        goes(entry, card: card, artistID: facts.artistID ?? song.artistId.flatMap { $0.isEmpty ? nil : $0 })

        InfoGroups {
            // (C2) Credits, the first group under the ways on (iInfoSorted)
            PhoneCreditsGroup(state: state, canEdit: canEdit(entry),
                              goToArtist: { (row: CreditsRow) -> Void in goToCredited(row) },
                              chooseRelease: { chooseRelease(entry) })

            if !mine.isEmpty {
                PhoneGroup(legend: AboutFactWords.theSong, loud: true) {
                    ForEach(mine, id: \.label) { (row: InfoRow) in
                        InfoKV(row: row)
                    }
                }
            }

            if !facts.album.isEmpty || id != nil {
                PhoneGroup(legend: AboutFactWords.theAlbum, loud: true) {
                    ForEach(facts.album, id: \.label) { (row: InfoRow) in
                        InfoKV(row: row)
                    }
                    if let id, let card {
                        //? the album as it was played from - or, for a playlist's songs, a stub Album info asks the whole
                        //? of - (C2) or the album page's, for one of its songs
                        let album = about?.album ?? player.playedAlbum(id: id)
                            ?? Album(id: id, name: card.title, artist: track.artist, coverArt: card.coverArt, partial: true)
                        NavigationLink(value: AlbumInfoPush(album: album)) {
                            PhoneGo {
                                Text(AlbumInfoWords.title.titled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                PhoneChevron()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            PhoneGroup(legend: AboutFactWords.sound, loud: true) {
                ForEach(facts.sound(soundRows(entry), playsFrom: playsFrom(track.id)), id: \.label) { (row: InfoRow) in
                    InfoKV(row: row)
                }
                // the EQ, only while it is on - a view of its own, so the EQ's changes redraw it alone - and (C2) only
                // for the song playing, whose sound it is
                if about == nil { InfoEQRow() }
            }

            if !facts.server.isEmpty {
                PhoneGroup(legend: AboutFactWords.onTheServer, loud: true) {
                    ForEach(facts.server, id: \.label) { (row: InfoRow) in
                        InfoKV(row: row)
                    }
                }
            }
        }
    }

    /// Go to album and Go to artist (iInfoSorted's two under the song's row, moved up from the foot): each only where
    /// there is somewhere to go, side by side and filling - stacked at the accessibility sizes, each one's words in three
    /// lines at most.
    @ViewBuilder
    private func goes(_ entry: QueueEntry, card: About.AlbumCard?, artistID: String?) -> some View {
        let track = entry.track
        //? (C2) no Go to album for a song of an album page: that page is under this one
        let route = about == nil ? card.flatMap { PlayedAlbum.route(id: $0.id, track: track, player: player) } : nil
        if route != nil || artistID != nil {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Self.goesGap))
                                                      : AnyLayout(HStackLayout(spacing: Self.goesGap))
            layout {
                if let route {
                    Button {
                        navigation.openAlbum(route)
                    } label: {
                        InfoButtonWords(words: AboutFactWords.goToAlbum)
                    }
                    .buttonStyle(DWButtonStyle(fills: true))
                }
                if let artistID {
                    Button {
                        goToArtist(artistID, name: track.artist)
                    } label: {
                        InfoButtonWords(words: AboutFactWords.goToArtist)
                    }
                    .buttonStyle(DWButtonStyle(fills: true))
                }
            }
            .padding(.top, Self.goesAbove)
        }
    }

    /// Go to artist: Now Playing put down, the artist's page pushed on the tab shown - never twice over itself, as Go to
    /// album's own (AppNavigation.openAlbum).
    private func goToArtist(_ id: String, name: String) {
        done?()
        navigation.nowPlayingShown = false
        if case .artist(let shown)? = navigation.shownStack.last, shown.id == id { return }
        navigation.open(.artist(ArtistRoute(id: id, preview: Artist(id: id, name: name))))
    }

    // MARK: Credits (C2)

    /// A performer's row: their page by their MusicBrainz id (ArtistOpener: their own, if you have them) on the tab shown -
    /// Now Playing or the song's sheet put down first, never pushed twice over itself.
    private func goToCredited(_ row: CreditsRow) {
        guard let mbid = row.id else { return }
        done?()
        navigation.nowPlayingShown = false
        if case .mbArtist(let shown)? = navigation.shownStack.last, shown.mbid == mbid { return }
        navigation.open(.mbArtist(MBArtistRoute(mbid: mbid, name: row.name)))
    }

    /// Whether "Choose a release in Edit album" is offered: to someone the album's editors are given (Managing.albumEdit's
    /// `editors`, Edit albums) - (C2's review) never `shown`, which Look after the library alone gives, and Edit album
    /// then opens with its Delete alone - while deadwax can be reached and the song's album is known.
    private func canEdit(_ entry: QueueEntry) -> Bool {
        Managing.albumEdit(server.access.permissions).editors && reachability.online && editRequest(entry) != nil
    }

    /// Edit album for the song's album: the album page's, else the album the queue was played from, else what the
    /// entry says of it (Edit album asks the rest).
    private func editRequest(_ entry: QueueEntry) -> AlbumEditRequest? {
        if let album = about?.album ?? entry.track.albumId.flatMap({ (id: String) -> Album? in player.playedAlbum(id: id) }) {
            return AlbumEditRequest(target: .album(AlbumEdit.Subject(album)))
        }
        guard let id = entry.track.albumId, !id.isEmpty else { return nil }
        return AlbumEditRequest(target: .album(AlbumEdit.Subject(id: id, name: entry.track.album, artist: entry.track.artist)))
    }

    /// "Choose a release in Edit album": Edit album - over this page on the phone, Settings' Edit an album on the Mac.
    private func chooseRelease(_ entry: QueueEntry) {
        guard let request = editRequest(entry) else { return }
        if MacFrame.drawsDesktop(Platform.device) {
            navigation.editAlbum(request)
        } else {
            editing = request
        }
    }

    /// iInfo's Debug: its sections as groups, each row its label, its value and its note - (Info sorted) Info's groups,
    /// as About's.
    private func phoneDebug(_ entry: QueueEntry) -> some View {
        InfoGroups {
            ForEach(Array(debugSections(entry).enumerated()), id: \.offset) { _, section in
                PhoneGroup(legend: section.title, loud: true) {
                    ForEach(Array(section.rows.enumerated()), id: \.offset) { _, row in
                        InfoDebugRow(row: row)
                    }
                }
            }
        }
    }

    // MARK: About

    /// The album the queue was played from, as About reads it - (C2) the album page's, for one of its songs.
    private func playedAbout(_ track: QueueTrack) -> AboutAlbum? {
        if let about { return AboutAlbum(album: about.album) }
        return track.albumId.flatMap { player.playedAlbum(id: $0) }.map(AboutAlbum.init(album:))
    }

    /// (C2) The song as Navidrome sent it: the album page's, else the player's, else as its entry says.
    private func songShown(_ entry: QueueEntry) -> Song {
        about?.song ?? player.song(for: entry) ?? Song(queued: entry.track)
    }

    /// What has been said of the song playing.
    private func saidDetails(_ track: QueueTrack) -> AboutDetails? {
        said.flatMap { $0.songID == track.id ? $0.details : nil }
    }

    /// (R3b) The facts as rows (AboutCard.facts), against the day `now` says - (R3b's review) the file's size and bit
    /// rate from the song as the player has it (Navidrome's song; nil for a queue put back, which says none).
    private func aboutFacts(_ entry: QueueEntry, folders: Bool) -> AboutFacts {
        let track = entry.track
        let song = about?.song ?? player.song(for: entry)
        return AboutCard.facts(track: AboutTrack(entry: track), album: playedAbout(track), details: saidDetails(track),
                               folders: folders, size: song?.size, bitRate: song?.bitRate, now: now)
    }

    // MARK: the Mac's page (R16)

    @ViewBuilder
    private func macPage(tabs: [InfoTab], tab: InfoTab, admin: Bool) -> some View {
        if let entry = shown {
            let facts = aboutFacts(entry, folders: admin)
            ScrollView {
                VStack(alignment: .leading, spacing: DockLook.gap) {
                    macSong(entry, facts: facts)
                    if tabs.count > 1 {
                        DWSegmented(options: tabs, words: { (each: InfoTab) -> String in each.label }, chosen: picked,
                                    spoken: InfoWords.title)
                    }
                    switch tab {
                    case .about: macAbout(entry, facts: facts)
                    case .debug: macDebug(entry)
                    }
                }
                .padding(DockLook.side)
            }
            .scrollContentBackground(.hidden)
            //? each tab, and each song, from its top
            //? (C2) and by the song's id too: an album page's songs share one key, and Credits' "N more credits" folds again
            .id("\(tab.rawValue)|\(entry.key)|\(entry.track.id)")
        } else {
            Spacer()
        }
    }

    /// The song's head (Albums.dc.html's, for a song): its cover, its title, its artist in the accent and "Album · Year" -
    /// one element, every line wrapping. (Info sorted, 2 Dec) No facts line under them: its Format and Size are Sound's
    /// rows below.
    private func macSong(_ entry: QueueEntry, facts: AboutFacts) -> some View {
        let track = entry.track
        let cover = CoverSource.navidrome(track.coverArt ?? "")
        return HStack(alignment: .top, spacing: DockLook.gap) {
            CoverImage(id: track.coverArt, size: DockLook.cover)
                .frame(width: DockLook.cover, height: DockLook.cover)
                .clipShape(DWCorners.coverShape)
                .accessibilityHidden(true)
                // (U7a) a click opens it full size
                .coverClick(cover, album: track.album, artist: track.artist)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(DockType.title)
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
                if !track.artist.isEmpty {
                    Text(track.artist)
                        .font(DockType.words)
                        .foregroundStyle(DWPalette.acc)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !facts.line.isEmpty {
                    Text(facts.line)
                        .font(DockType.small)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        // (U7a) one element: the cover is its action, Show Cover Full Screen
        .coverAction(cover, album: track.album, artist: track.artist)
    }

    /// Sound's rows for the queue's entry (LevelWords.soundRows): Format, Gapless, Normalization - (C2) for a song of an
    /// album page its Format alone: how it would be sent is the queue's to settle once it is queued.
    private func soundRows(_ entry: QueueEntry) -> [InfoRow] {
        let track = entry.track
        let rows = LevelWords.soundRows(song: songShown(entry), level: track.level, key: entry.key,
                                        decisions: player.levelDecisions,
                                        live: track.albumId.flatMap { player.loudness(albumID: $0) })
            //? (Title Case, App Design's correction - notes/ios.md) a fact row's value is never titled: Normalization's
            //? says what happened to this song, a statement, so it is drawn as Core holds it, as every fact's is
            .map { InfoRow(label: $0.label, value: $0.value) }
        return about == nil ? rows : Array(rows.prefix(1))
    }

    /// The Mac's About (Info sorted, 2 Dec - MacInfoHeads.dc.html, the phone's order): Info's ways on as a row of the
    /// look's buttons - Go to album the primary, then Go to artist - each only where there is somewhere to go; then its
    /// boxes, loud (`.dw.loud`): (C2) Credits, The song, The album (Album info a small button under its rows), Sound
    /// (the EQ while it is on) and an admin's On the server.
    @ViewBuilder
    private func macAbout(_ entry: QueueEntry, facts: AboutFacts) -> some View {
        let track = entry.track
        let song = songShown(entry)
        let state = credits.state(for: track.id, online: creditsReach)
        let card = AboutCard.about(track: AboutTrack(entry: track), album: playedAbout(track), details: saidDetails(track)).album
        //? (C2) no Go to album for a song of an album page: that page is beside this one
        let route = about == nil ? card.flatMap { PlayedAlbum.route(id: $0.id, track: track, player: player) } : nil
        let artistID = facts.artistID ?? song.artistId.flatMap { $0.isEmpty ? nil : $0 }
        let id = card?.id.flatMap { $0.isEmpty ? nil : $0 }
        //? Written by only when the credits give no writers: said once
        let mine = facts.songRows(credited: CreditsBlock.writes(state))
        if route != nil || artistID != nil {
            HStack(spacing: DockLook.headerGap) {
                if let route {
                    Button(AboutFactWords.goToAlbum.titled) { navigation.openAlbum(route) }
                        .buttonStyle(DWButtonStyle(kind: .pri))
                }
                if let artistID {
                    Button(AboutFactWords.goToArtist.titled) { goToArtist(artistID, name: track.artist) }
                        .buttonStyle(DWButtonStyle())
                }
                Spacer(minLength: 0)
            }
        }

        // (C2) Credits, the first box under the ways on (MacInfoHeads)
        MacCreditsGroup(state: state, canEdit: canEdit(entry),
                        goToArtist: { (row: CreditsRow) -> Void in goToCredited(row) },
                        chooseRelease: { chooseRelease(entry) })

        if !mine.isEmpty {
            DockGroup(legend: AboutFactWords.theSong, loud: true) {
                ForEach(mine, id: \.label) { (row: InfoRow) in
                    DockFact(label: row.label, value: row.value, mono: row.path, loud: true)
                }
            }
        }

        if !facts.album.isEmpty || id != nil {
            DockGroup(legend: AboutFactWords.theAlbum, loud: true) {
                ForEach(facts.album, id: \.label) { (row: InfoRow) in
                    DockFact(label: row.label, value: row.value, mono: row.path, loud: true)
                }
                if let id, let card {
                    //? the album as it was played from - or, for a playlist's songs, a stub Album info asks the whole of -
                    //? (C2) or the album page's, for one of its songs
                    let album = about?.album ?? player.playedAlbum(id: id)
                        ?? Album(id: id, name: card.title, artist: track.artist, coverArt: card.coverArt, partial: true)
                    NavigationLink(value: AlbumInfoPush(album: album)) {
                        Text(AlbumInfoWords.title.titled)
                    }
                    .buttonStyle(DWButtonStyle(size: .small))
                    .padding(.top, facts.album.isEmpty ? 0 : Self.macAlbumInfoAbove)
                }
            }
        }

        DockGroup(legend: AboutFactWords.sound, loud: true) {
            ForEach(facts.sound(soundRows(entry), playsFrom: playsFrom(track.id)), id: \.label) { (row: InfoRow) in
                DockFact(label: row.label, value: row.value, mono: row.path, loud: true)
            }
            // the EQ, only while it is on - a view of its own, so the EQ's changes redraw it alone - and (C2) only for
            // the song playing, whose sound it is
            if about == nil { InfoEQFact() }
        }

        if !facts.server.isEmpty {
            DockGroup(legend: AboutFactWords.onTheServer, loud: true) {
                ForEach(facts.server, id: \.label) { (row: InfoRow) in
                    DockFact(label: row.label, value: row.value, mono: row.path, loud: true)
                }
            }
        }
    }

    /// The Mac's Debug: its sections as groups, each row its label, its value and its note - (Info sorted) Info's boxes,
    /// as loud as About's.
    @ViewBuilder
    private func macDebug(_ entry: QueueEntry) -> some View {
        ForEach(Array(debugSections(entry).enumerated()), id: \.offset) { _, section in
            DockGroup(legend: section.title, loud: true) {
                ForEach(Array(section.rows.enumerated()), id: \.offset) { _, row in
                    DockFact(label: row.label, value: row.value, mono: row.path, note: row.note, loud: true)
                }
            }
        }
    }

    // MARK: Debug

    /// Debug's sections, the copy on this phone in Sent to this device (Phase 2).
    private func debugSections(_ entry: QueueEntry) -> [InfoSection] {
        let track = entry.track
        let song = player.song(for: entry) ?? Song(queued: track)
        let album = raw.flatMap { $0.albumID == track.albumId ? $0.answer : nil }
        //? the engine's rows move as it plays: read again at each tick (`tick` read so the rows are drawn again)
        let _ = tick
        let engine = InfoDebug.Engine(player.engineDebug(), outputName: player.outputName, readout: player.conversion,
                                      eq: eq.infoDebug)
        return InfoDebug.sections(song: song, level: track.level, key: entry.key, decisions: player.levelDecisions,
                                  live: track.albumId.flatMap { player.loudness(albumID: $0) },
                                  engine: engine, album: album, device: Platform.device).map { section in
            //? Sent to this device gains the copy on this phone (Phase 2)
            guard section.title == Self.sentTitle else { return section }
            let onPhone = InfoRow(label: DownloadWords.onThisDevice(Platform.device),
                                  value: DownloadWords.debugOnPhone(downloads.records[track.id], channels: song.channelCount))
            return InfoSection(title: section.title, rows: section.rows + [onPhone])
        }
    }

    /// Debug's section the copy on this phone is said in.
    private static let sentTitle = "Sent to this device"

    /// Sound's Plays from: this phone and its check, or streamed - what is heard.
    private func playsFrom(_ songID: String) -> String {
        guard let record = downloads.records[songID], record.state == .done, !downloads.streamEvenWhenDownloaded else {
            return DownloadWords.streamed
        }
        return DownloadWords.playsFrom(record.check ?? .unchecked, isFLAC: record.suffix.lowercased() == "flac", device: Platform.device)
    }

    /// Debug's clock: a tick each second while it shows, none otherwise.
    private func ticking(_ tab: InfoTab, shown: Bool) async {
        guard tab == .debug, shown else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            tick &+= 1
        }
    }

    // MARK: asking

    /// (C2) A song of an album page in the Mac's side panel, which follows the selection: its asks wait for the
    /// selection to rest (the Library's lists' 200 ms), so a row passed with ↑↓ asks nothing.
    private var rests: Bool { about != nil && inSidePanel }

    /// The song's details and its album's folders, for the song shown (InfoAsk.details).
    private func askDetails() async {
        guard let track = shown?.track, let client = server.client else { return }
        let songID = track.id
        said = said.flatMap { $0.songID == songID ? $0 : nil }
        if rests {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
        }
        await InfoAsk.details(songID: songID, albumID: track.albumId, bridge: server.access.hasLibrary, client: client) { details in
            said = InfoAsk.Said(songID: songID, details: details)
        }
    }

    /// (C2) The song's credits (CreditsModel): what the session keeps drawn at once, else asked - never holding the rest.
    private func askCredits() async {
        guard let track = shown?.track else { return }
        await credits.show(songID: track.id, album: track.albumId, writes: creditsWrites, person: server.person,
                           client: server.client, online: reachability.online, rests: rests)
    }

    /// (C2's review) Whether the credits can be asked for: deadwax in reach, and signed in to it - out of reach with
    /// nothing kept, no block from the first frame.
    private var creditsReach: Bool { reachability.online && server.client != nil }

    /// (C2's review) The shown song's album's writes this session (AppNavigation.albumWrites): each one lets go of the
    /// credits kept for its songs.
    private var creditsWrites: Int {
        shown?.track.albumId.flatMap { (id: String) -> Int? in navigation.albumWrites[id] } ?? 0
    }

    /// What Debug's raw album is asked for: the album the queue was played from, while Debug shows - nil otherwise.
    private func rawAsk(_ tab: InfoTab) -> String? {
        guard tab == .debug, let id = player.current?.track.albumId, !id.isEmpty, player.playedAlbum(id: id) != nil else { return nil }
        return id
    }

    private func askRaw(_ tab: InfoTab) async {
        guard let id = rawAsk(tab), raw?.albumID != id, let client = server.client else { return }
        let answer = await InfoAsk.rawAlbum(id: id, client: client)
        if Task.isCancelled { return }
        raw = (id, answer)
    }
}

/// (R16) Sound's EQ row in the Mac's dock (Properties' until Info sorted), only while the EQ is on - a view of its own,
/// as the phone's InfoEQRow is.
private struct InfoEQFact: View {
    @Environment(EQModel.self) private var eq

    var body: some View {
        if let sound = eq.infoSound {
            DockFact(label: EQWords.Info.label, value: sound, loud: true)
        }
    }
}

/// (Info sorted, 2 Dec) Info's groups on the phone, one under another (iInfoSorted.dc.html): 40 above the first - under
/// the ways on, or About or Debug - and 52 above each after it, each group's heading standing 29 above it in that room
/// (PhoneGroup's `loud`). A group with nothing to say (Credits out of reach, On the server for anyone but an admin) draws
/// nothing and takes no room. (Info sorted's review) The 40 and the 52 are to the group's rows, its heading standing in
/// them by its baseline (PhoneLegend.legendPlace): what the stack leaves above a group is the room less the heading's `above`.
private struct InfoGroups<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        let place = PhoneLegend.legendPlace(loud: true)
        VStack(alignment: .leading, spacing: CGFloat(PhoneLook.infoGroupAbove - place.above)) {
            content
        }
        .padding(.top, CGFloat(PhoneLook.infoFirstAbove - place.above))
    }
}

/// (R3b) One of iInfo's facts (`.kv`): its label white at the row's 16, 116 wide at least, its value at the right in the
/// second colour at the small 13 - (Info sorted, 2 Dec: "a fact row has one typeface") in the words' face, a path alone
/// (the Folder, `.mono.s`) in the readout face - and selectable, to copy - 42 tall at least on its hairline, as PhoneKV
/// is - on its label's baseline, as `.kv` is (25 Nov: centred, a readout's shorter line set it higher). At the
/// accessibility sizes the value goes under its label, where a long label and its value both have the page's width. One
/// element for VoiceOver: its label, then its value.
private struct InfoKV: View {
    let row: InfoRow

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CGFloat(PhoneLook.kvGap) / 2))
                             : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CGFloat(PhoneLook.kvGap)))
        layout {
            Text(row.label)
                .font(Typeface.Phone.text(.row))
                .foregroundStyle(DWPalette.kvLabel)
                .frame(minWidth: stacked ? nil : CGFloat(PhoneLook.kvLabelWidth), alignment: .leading)
            if !stacked { Spacer(minLength: 0) }
            Text(row.value)
                .font(row.path ? Typeface.Phone.mono(.small) : Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.t2)
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, stacked ? CGFloat(PhoneLook.kvGap) / 2 : 0)
        .lookHeight(PhoneLook.kvRow)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        .accessibilityElement(children: .combine)
    }
}

/// (R3b) Sound's EQ row (This song's until Info sorted), only while the EQ is on (EQWords.Info: "Bass Boost on James's AirPods Pro, preamp -6.1 dB") -
/// a view of its own, so the EQ's changes redraw this row alone, never the page.
private struct InfoEQRow: View {
    @Environment(EQModel.self) private var eq

    var body: some View {
        if let sound = eq.infoSound {
            InfoKV(row: InfoRow(label: EQWords.Info.label, value: sound))
        }
    }
}

/// (R3b) One of Debug's rows on the phone: its label white at the row's 16, its value under it in the second colour at
/// the small 13 (Info sorted: in the words' face, a path alone in the readout face) and its note under that at the
/// extra-small, in the words' face, both selectable - on the group's hairline, 42 tall at least. One element.
private struct InfoDebugRow: View {
    let row: InfoRow

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(row.label)
                .font(Typeface.Phone.text(.row))
                .foregroundStyle(DWPalette.kvLabel)
            Text(row.value)
                .font(row.path ? Typeface.Phone.mono(.small) : Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.t2)
                .textSelection(.enabled)
            if let note = row.note, !note.isEmpty {
                Text(note)
                    .font(Typeface.Phone.text(.extraSmall))
                    .foregroundStyle(DWPalette.t3)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CGFloat(PhoneLook.kvGap) / 2)
        .lookHeight(PhoneLook.kvRow)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        .accessibilityElement(children: .combine)
    }
}

/// (R3b) A way on's words (Go to album, Go to artist): one line, three at the accessibility sizes, centred.
private struct InfoButtonWords: View {
    let words: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(words.titled)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.center)
    }
}
