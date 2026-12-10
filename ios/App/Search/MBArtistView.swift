import DeadwaxCore
import SwiftUI

/// A MusicBrainz artist's page (Phase 5, slice 3 - question 9; the web's ArtistPage.tsx for an artist known by
/// MusicBrainz, with artistPage.ts' rules in Core's MBArtistPage): pushed on the tab's stack from Search's MusicBrainz
/// artists and the album you don't have's credit. Top to bottom: their picture's place (round, empty - MusicBrainz's
/// artists have no picture route) and their name; who they are in a line ("Group · Bristol · since 1991"), its line held
/// while it loads; Albums with Studio only (on unless turned off for them); their albums, newest first, each its cover,
/// title and "1994 · in your library" with the tick for one held (yours, with a library of your own) - a row opens the
/// album you don't have, or yours through the id bridge. "Loading their albums…" while they come, their trouble with Try
/// again, "Showing their first 500 albums." at the cut, and why there are none. (A2 - notes/ios.md "Singles & EPs on
/// the artist page (A2)") Beside Studio only, Singles & EPs (off for every artist to begin with): their singles and EPs
/// mixed in by year, each row saying its kind ("2020 · Single · not in your library"), and their own word under the
/// albums' (ArtistSinglesFoot).
///
/// No description, no links and no Play (question 9: Phase 7's). Nothing is asked, and none of their albums drawn, while
/// deadwax can't be reached: "Their albums show once deadwax is back." - the page asks once it is.
///
/// (The panel review's R19 - notes/ios.md "The panel review, R19: Get, and old type left in redrawn pages
/// (2026-11-27)") In the look's type and colours on both devices (the Mac borrows this page): no old palette, corners or
/// system text styles, no shadow under the picture (as the artist page's hero), Studio only and Try again the look's
/// buttons, each row's line a hairline. Every word, row and action is as it was.
///
/// (A4a - notes/ios.md "The artist's own search, A4a (9 Dec)") Under the top, the artist's own search's box
/// (ArtistFindBox), kept for the session by their MusicBrainz id: with words in it, Albums - their every album and
/// single and EP, the switches aside - then Songs, in place of the albums. On the iPhone the box with the cursor folds
/// the top away as the library's artist page does, Cancel at the bar's end; on the Mac the top stays, and Escape empties
/// the words, then lets the cursor go.
struct MBArtistView: View {
    let route: MBArtistRoute

    @Environment(ServerModel.self) private var server
    @Environment(SearchModel.self) private var search
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(ArtistsModel.self) private var artists
    @State private var model: MBArtistModel
    /// The hero's name has scrolled away: the bar shows it.
    @State private var nameInBar = false
    /// (A4a) The page's own search, and whether its box has the cursor.
    @State private var find: ArtistFindModel
    @FocusState private var findFocused: Bool

    private static let pictureSide: CGFloat = 200
    private static let edge: CGFloat = 16

    init(route: MBArtistRoute) {
        self.route = route
        _model = State(initialValue: MBArtistModel(route: route))
        _find = State(initialValue: ArtistFindModel(page: ArtistFind.Session.page(mbid: route.mbid)))
    }

    /// Who and which artist: a new person asks everything again.
    private var taskKey: String { "\(server.person)|\(route.mbid)" }

    var body: some View {
        // (A4a) the phone's box with the cursor, or words in it: the top folds away
        let finding = !Platform.mac && (findFocused || !find.text.isEmpty)
        ScrollViewReader { (proxy: ScrollViewProxy) in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if !finding {
                    hero
                        .onAppear { nameInBar = false }
                        .onDisappear { nameInBar = true }
                }
                ArtistFindBox(find: find, name: route.name, focused: $findFocused)
                    .padding(.top, finding ? 8 : 16)
                    .id(ArtistFindAnchor.box)
                if find.searching {
                    findResults
                } else {
                    albumsHead
                    albums
                }
            }
            .padding(.horizontal, Self.edge)
            .padding(.bottom, 24)
        }
        .onChange(of: finding) { (_: Bool, now: Bool) -> Void in
            if now { proxy.scrollTo(ArtistFindAnchor.box, anchor: .top) }
        }
        // (A4b's fix round) ⌘F on the Mac, registered by the page - the box is a line of the lazy stack, gone once
        // scrolled away: the box brought into view, then the cursor in it
        .modifier(ArtistFindCommandF(focused: $findFocused) { proxy.scrollTo(ArtistFindAnchor.box) })
        }
        .navigationTitle(route.name)
        .navigationBarTitleDisplayMode(.inline)
        // (27 Nov - notes/ios.md "No circles in the bars (27 Nov)") with no glass behind it on iOS 26 and later
        .flatToolbar {
            ToolbarItem(placement: .principal) {
                Text(route.name)
                    .font(Platform.mac ? Typeface.Look.text(.field).weight(.semibold)
                          : Typeface.Phone.text(.topName).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .lineLimit(1)
                    // (A4a's fix round) and whenever the top is folded, a page opened already searching included
                    .opacity(nameInBar || finding ? 1 : 0)
                    .accessibilityHidden(!(nameInBar || finding))
            }
            if finding {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        find.clear()
                        findFocused = false
                    } label: {
                        Text(LibrarySwitchWords.cancelFind.titled)
                            .font(Typeface.Phone.text(.back))
                            .foregroundStyle(DWPalette.acc)
                            .contentShape(DWTarget(face: Rectangle()))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        // (A4a) the search: who they are, your songs by them kept to their id in the library - and their every album
        // asked as words come (the library's artists with them, to find that id)
        .modifier(ArtistFindHooks(find: find, context: findContext,
                                  everyKey: "\(find.searching)|\(reachability.online)") {
            model.searchEvery(client: server.client, online: reachability.online)
            if reachability.online && artists.list == nil { Task { await artists.ask() } }
        })
        .task(id: taskKey) {
            search.refreshOwned()
            await model.load(client: server.client, online: reachability.online)
        }
        .onChange(of: reachability.online) { _, online in
            // back: what couldn't be asked is asked now
            guard online else { return }
            Task { await model.load(client: server.client, online: true) }
        }
        .onChange(of: navigation.tab) { _, _ in model.standDown() }
        .onChange(of: navigation.nowPlayingShown) { _, shown in
            if shown { model.standDown() }
        }
        .onDisappear { model.standDown() }
    }

    // MARK: the search (A4a)

    private var findContext: ArtistFindModel.Context {
        let held = SearchAlbums.libraryArtist(artists.list ?? [], mbid: route.mbid, index: search.ownedIndex,
                                              name: route.name)
        return ArtistFindModel.Context(mbid: route.mbid, libraryId: held?.id, name: route.name,
                                       online: reachability.online, navidromeOk: search.navidromeAway == nil,
                                       settled: true)
    }

    /// What the search found: their every album and single and EP for the words - the page's rows, what was drawn kept
    /// in its place - and what it says under them; then Songs, then the quiet line. Offline, nothing of theirs.
    @ViewBuilder private var findResults: some View {
        let personal = server.access.hasLibrary
        let font = Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row)
        if !reachability.online {
            ShelfNote(MBArtistPage.offline)
        } else {
            let rows = find.found(MBArtistPage.rows(model.every(.albums)?.groups ?? (model.shown ?? model.albums)?.groups ?? [],
                                                    more: model.every(.singles)?.groups ?? model.singles,
                                                    index: search.ownedIndex))
            ArtistSectionHead(words: ArtistWords.albumsHeading,
                              count: rows.isEmpty ? nil : ArtistFindWords.albumsCount(rows.count),
                              spoken: ArtistFindWords.albumsSpoken(rows.count)) { EmptyView() }
                .padding(.top, 8)
            ForEach(rows) { (row: MBArtistPage.Row) in
                MBArtistAlbumRow(row: row, line: MBArtistPage.line(row, personal: personal),
                                 marked: MBArtistPage.marked(row, personal: personal),
                                 busy: model.opening == row.key) {
                    model.open(row, client: server.client, online: reachability.online, navigation: navigation)
                }
            }
            ArtistFindAlbumsFoot(foot: ArtistFind.albumsFoot(find.words, busy: !model.everySettled,
                                                             albums: model.everyTrouble(.albums),
                                                             singles: model.everyTrouble(.singles), found: rows.count,
                                                             known: true, personal: personal,
                                                             cutAlbums: model.every(.albums)?.truncated == true,
                                                             cutSingles: model.every(.singles)?.truncated == true),
                                 font: font) {
                model.searchEvery(client: server.client, online: reachability.online, again: true)
            }
        }
        ArtistFindSongs(find: find, reading: find.reading(index: search.ownedIndex, page: findContext),
                        marks: SearchMarks(personal: personal, index: search.ownedIndex, known: find.doors.ready,
                                           evidence: find.evidence),
                        font: font)
        ArtistFindWhatever(font: font)
    }

    // MARK: the hero

    private var hero: some View {
        let about: String = MBArtistPage.factsLine(model.facts)
        return VStack(spacing: 0) {
            ArtistPicture(id: nil, side: Self.pictureSide, pixels: CoverSize.hero)
                .padding(.top, 8)
                .accessibilityHidden(true)
            // iArtist's name, 28/700 - Typeface's one 28 (the artist page's hero draws it so too)
            Text(route.name)
                .font(Typeface.title.bold())
                .foregroundStyle(DWPalette.text)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.top, 18)
                .accessibilityAddTraits(.isHeader)
            // who they are: wrapping as the web's line does, its two lines held from the first (at any text size), so
            // nothing below moves as it lands or as it turns out longer than one
            Text(about.isEmpty ? " " : about)
                .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.t2)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
                .padding(.top, 4)
                .accessibilityHidden(about.isEmpty)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: their albums

    private var albumsHead: some View {
        HStack(alignment: .firstTextBaseline) {
            // the artist page's heading (ArtistSectionHead's): semibold, in the heading's colour
            Text(ArtistWords.albumsHeading.titled)
                .font(Platform.mac ? Typeface.Look.text(.field).weight(.semibold)
                      : Typeface.Phone.text(.strip).weight(.semibold))
                .foregroundStyle(DWPalette.head)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if reachability.online {
                // (A2) the two switches side by side - one above the other where they don't fit
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { switches }
                    VStack(alignment: .trailing, spacing: 6) { switches }
                }
            }
        }
        .padding(.top, 24)
        .padding(.bottom, 4)
    }

    /// Studio only and (A2) Singles & EPs: each still a toggle (said as one, on or off), drawn as the look's small
    /// button - lit while on.
    @ViewBuilder private var switches: some View {
        Toggle(MBArtistPage.studioOnly.titled, isOn: Binding(get: { model.studioOnly }, set: { (_: Bool) -> Void in
            model.toggleStudio(client: server.client, online: reachability.online)
        }))
        .toggleStyle(.button)
        .buttonStyle(DWButtonStyle(kind: model.studioOnly ? .on : .normal, size: .small))
        .fixedSize()
        Toggle(MBArtistPage.singlesAndEPs.titled, isOn: Binding(get: { model.singlesOn }, set: { (_: Bool) -> Void in
            model.toggleSingles(client: server.client, online: reachability.online)
        }))
        .toggleStyle(.button)
        .buttonStyle(DWButtonStyle(kind: model.singlesOn ? .on : .normal, size: .small))
        .fixedSize()
    }

    @ViewBuilder private var albums: some View {
        let personal = server.access.hasLibrary
        if !reachability.online {
            ShelfNote(MBArtistPage.offline)
        } else {
            // their albums - and (A2) their singles and EPs, the switch on - newest first, each once
            let rows = MBArtistPage.rows((model.shown ?? model.albums)?.groups ?? [], more: model.singles,
                                         index: search.ownedIndex)
            ForEach(rows) { (row: MBArtistPage.Row) in
                MBArtistAlbumRow(row: row, line: MBArtistPage.line(row, personal: personal),
                                 marked: MBArtistPage.marked(row, personal: personal),
                                 busy: model.opening == row.key) {
                    model.open(row, client: server.client, online: reachability.online, navigation: navigation)
                }
            }
            foot(shown: model.shown, rows: rows)
            // (A2) their singles and EPs' own word, under the albums' - Try again asking them alone
            ArtistSinglesFoot(theirs: model, holding: false, albumsLoading: albumsLoading, rows: rows.count,
                              font: Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row)) {
                if reachability.online {
                    Task { await model.browseSingles(client: server.client, online: true, again: true) }
                } else {
                    reachability.tryNow()
                }
            }
        }
    }

    /// Their albums are being asked, or not yet in hand with no trouble: "Loading their albums…".
    private var albumsLoading: Bool { model.asking || (model.shown == nil && model.trouble == nil) }

    /// Under the rows: asking, the trouble with Try again, the cut, or why there are none.
    @ViewBuilder private func foot(shown: MBArtistModel.Albums?, rows: [MBArtistPage.Row]) -> some View {
        if albumsLoading {
            HStack(spacing: 10) {
                ProgressView()
                Text(MBArtistPage.loading)
                    .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row))
                    .foregroundStyle(DWPalette.t2)
            }
            .accessibilityElement(children: .combine)
            .padding(.top, 12)
        } else if let trouble = model.trouble {
            VStack(alignment: .leading, spacing: 10) {
                switch trouble {
                case .unavailable:
                    ErrorNote(text: MBArtistPage.away)
                case .failed(let error):
                    ErrorNote(error, retry: true)
                }
                Button(SearchWords.tryAgain.titled) {
                    if reachability.online {
                        Task { await model.browse(client: server.client, online: true, again: true) }
                    } else {
                        reachability.tryNow()
                    }
                }
                // (Singles & EPs' fix round) small, as the singles' own under it and as the artist page draws its pair
                // (ArtistTheirFoot, ArtistSinglesFoot): MusicBrainz's trouble drawn one way on both pages
                .buttonStyle(DWButtonStyle(size: .small))
                .disabled(reachability.probing)
            }
            .padding(.top, 12)
        } else if shown?.truncated == true {
            ShelfNote(MBArtistPage.truncated)
        } else if rows.isEmpty {
            // (A2) singles and all, once their answer is in
            ShelfNote(MBArtistPage.none(studio: model.studioOnly, singles: model.singlesState == .done))
        }
    }
}

/// One of their albums (ArtistPage.tsx's row, MusicBrainz's): its cover through deadwax's relay, its title, and "1994 ·
/// in your library · 2 pressings" with the tick for one marked (MBArtistPage.marked). Read as one; busy while the id
/// bridge is asked. The library's artist page draws their albums you don't have with it too (15 Nov). (R19) In the
/// look's type and colours: the cover square on both devices (the look's cover corner, 1 Dec), the tick green,
/// the line the second colour, the chevron the third, the row's hairline under its words.
struct MBArtistAlbumRow: View {
    let row: MBArtistPage.Row
    let line: String
    let marked: Bool
    let busy: Bool
    let open: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: open) {
                HStack(spacing: 12) {
                    ArchiveCover(addresses: ArchiveCoverID.addresses(release: nil, group: row.group.id),
                                 size: ArchiveCoverSize.row)
                        .frame(width: LibraryRow.cover, height: LibraryRow.cover)
                        .clipShape(DWCorners.coverShape)
                        // (U7a) the Mac's: a click opens the Archive's front full size, never the album; nothing on the
                        // phone
                        .coverClick(.archive(ArchiveCoverID.addresses(release: nil, group: row.group.id)),
                                    album: row.title, artist: "")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title)
                            .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.body)
                            .foregroundStyle(DWPalette.text)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            if marked {
                                Image(systemName: "checkmark")
                                    .font(Typeface.symbol(.caption2).weight(.bold))
                                    .foregroundStyle(DWPalette.greenText)
                                    .accessibilityHidden(true)
                            }
                            Text(line.isEmpty ? " " : line)
                                .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                                .foregroundStyle(DWPalette.t2)
                        }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 8)
                    if busy {
                        ProgressView()
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(Typeface.symbol(.footnote).weight(.semibold))
                            .foregroundStyle(DWPalette.t3)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .accessibilityElement(children: .combine)
            .accessibilityLabel([row.title, line].filter { (part: String) -> Bool in !part.isEmpty }.joined(separator: ", "))
            .accessibilityValue(busy ? SearchWords.loading : "")
            // (U7a) its cover's VoiceOver action, the Mac's
            .coverAction(.archive(ArchiveCoverID.addresses(release: nil, group: row.group.id)), album: row.title, artist: "")
            DWRule(colour: Platform.mac ? DWPalette.rowline : DWPalette.rowRule)
                .padding(.leading, LibraryRow.textInset)
        }
    }
}
