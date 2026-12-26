import DeadwaxCore
import SwiftUI

/// Search (T4, tvSearch.dc.html): a field over what the library has for its words - the artists and albums on the left, four
/// across, and the songs beside them. Whose is what Albums shows: your library, or everyone's on All. Select on a song plays
/// its album from it. Nothing of MusicBrainz's is asked for or drawn: a TV gets no albums.
///
/// The field is a plain one, so typing is the system's own keyboard, the whole screen of it, over this.
struct TVSearch: View {
    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(LibraryModel.self) private var library
    @Environment(TVSearchModel.self) private var search
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var typing: Bool

    /// For the outline and ring of the last of a row of tiles, which a scroll view would cut off: half of what is between the
    /// two.
    private static let room = TVLook.searchGap / 2

    var body: some View {
        let scope = TVShown(server: server, library: library, navigation: navigation, reachability: reachability).scope
        VStack(alignment: .leading, spacing: 0) {
            field(TVWords.searchField(collection: server.access.hasLibrary && scope == .store).titled)
                .padding(.top, TVLook.fieldAbove)
                .padding(.horizontal, TVLook.side)
                .focusSection()
            if !TVFound.words(search.text).isEmpty { results(scope) }
        }
        .onChange(of: scope, initial: true) { _, scope in search.shows(scope) }
        .onChange(of: scenePhase) { _, phase in if phase == .active { search.shows(scope) } }
    }

    // MARK: the field

    /// What it searches is in it until there are words, and then at its end.
    private func field(_ says: String) -> some View {
        HStack(spacing: TVLook.fieldGap) {
            Image(systemName: "magnifyingglass")
                .font(Typeface.symbol(size: TVLook.fieldGlyph))
                .foregroundStyle(DWPalette.t3)
                .accessibilityHidden(true)
            TextField(says, text: Binding(get: { search.text }, set: { search.type($0) }),
                      prompt: Text(says).foregroundStyle(DWPalette.t3))
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($typing)
                .font(TVType.text(.body))
                .foregroundStyle(DWPalette.text)
            if !search.text.isEmpty {
                Text(says)
                    .font(TVType.text(.line))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, TVLook.fieldSide)
        .frame(height: TVLook.field)
        .background {
            Rectangle().fill(DWPalette.well.shadow(.inner(color: DWPalette.wellShade, radius: 1, x: 0, y: 1)))
                .overlay { Rectangle().strokeBorder(DWPalette.line, lineWidth: 1) }
        }
        .modifier(TVFocus(kind: .field, on: typing))
    }

    // MARK: what was found

    @ViewBuilder private func results(_ scope: AlbumScope) -> some View {
        if let found = search.found {
            if found.isEmpty {
                TVSaid {
                    Text(SearchWords.nothing(.all, found.words))
                    Text(SearchWords.checkSpelling)
                }
            } else {
                columns(found)
            }
        } else if search.failure != nil || search.away {
            // one block for both, so Try Again is the same button as one gives way to the other - and there until the answer is
            TVSaid {
                if let failure = search.failure {
                    TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music, retry: true))
                } else {
                    Text(SearchWords.offline)
                }
                again
            }
        } else {
            TVSaid { Text(SearchWords.searching(personal: server.access.hasLibrary && scope == .store)) }
        }
    }

    /// Each scrolls by itself and leads the remote by itself. With one of them empty the other is alone, at the left.
    private func columns(_ found: TVFound) -> some View {
        let tiles = !found.artists.isEmpty || !found.albums.isEmpty
        return HStack(alignment: .top, spacing: 0) {
            if tiles {
                column(TVWords.heading(found).titled) { self.tiles(found) }
                    .padding(.leading, TVLook.side)
                    .padding(.trailing, Self.room)
                    .modifier(TVFoundColumn(width: TVLook.side + TVLook.searchTiles + Self.room))
            }
            if !found.songs.isEmpty {
                column(SearchWords.section(.songs)) { songs(found.songs) }
                    .padding(.leading, tiles ? Self.room : TVLook.side)
                    .padding(.trailing, TVLook.side)
                    .modifier(TVFoundColumn(width: nil))
            }
        }
    }

    private func column<Rows: View>(_ heading: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            TVHeading(words: heading)
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The artists first, then the albums, in rows of four: a press right is never far from the songs.
    private func tiles(_ found: TVFound) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(TVLook.shelfTile), spacing: TVLook.shelfGap, alignment: .top),
                                 count: TVLook.searchAcross),
                  alignment: .leading, spacing: TVLook.gridRow) {
            ForEach(found.artists) { (artist: Artist) in
                Button { navigation.open(.artist(ArtistRoute(artist))) } label: {
                    TVTile(title: artist.name ?? "", line: TVWords.artist, cover: artist.coverArt, side: TVLook.shelfTile, round: true)
                }
                .buttonStyle(TVPlainStyle())
            }
            ForEach(found.albums) { (album: Album) in
                Button { navigation.open(.album(AlbumRoute(album))) } label: {
                    TVTile(title: album.name ?? "", line: TVWords.albumFacts(album), cover: album.coverArt, side: TVLook.shelfTile)
                }
                .buttonStyle(TVPlainStyle())
            }
        }
    }

    private func songs(_ songs: [Song]) -> some View {
        let heard = player.current?.track
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(songs) { (song: Song) in
                Button { pressed(song) } label: {
                    TVSongFace(title: song.title ?? "", line: TVWords.songFacts(song), length: Format.trackTime(song.duration),
                               playing: PlayingBars.marks(song, heard: heard)) {
                        TVCover(id: song.coverArt, side: TVLook.rowCover, pixels: CoverSize.row)
                    }
                }
                .buttonStyle(TVPlainStyle())
            }
        }
    }

    /// Its album from it, in the press with nothing awaited; while that is still on its way, or couldn't be had, its page.
    private func pressed(_ song: Song) {
        if let plays = search.plays(song) {
            player.play(songs: plays.songs, album: plays.album, at: plays.at)
            navigation.played(player)
        } else if let id = song.albumId, !id.isEmpty {
            navigation.open(.album(AlbumRoute(id: id, name: song.album, artist: song.artist, coverArt: song.coverArt)))
        }
    }

    // MARK: why there is nothing

    /// Try Again, and Change Address beside it, as over Albums' list - or, while deadwax can't be reached, whether it is back.
    private var again: some View {
        HStack(spacing: TVLook.lineGap) {
            TVWord(words: SearchWords.tryAgain.titled) {
                if reachability.online { search.again() } else { reachability.tryNow() }
            }
            TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() }
        }
        .padding(.leading, -TVLook.wordSide)
    }
}

/// One of the two columns of what was found: it scrolls, and is a section of its own.
private struct TVFoundColumn: ViewModifier {
    /// nil: whatever is left.
    let width: CGFloat?

    func body(content: Content) -> some View {
        // room over a tile scrolled back up to, for its outline and ring; out of what the heading has over it, so nothing is
        // lower than drawn
        ScrollView { content.padding(.top, -TVLook.tileRing) }
            .contentMargins(.top, TVLook.tileRing, for: .scrollContent)
            .contentMargins(.bottom, TVLook.foot, for: .scrollContent)
            .frame(width: width)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .focusSection()
    }
}
