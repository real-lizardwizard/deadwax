import DeadwaxCore
import SwiftUI

/// An album's page (T1, tvAlbum.dc.html): its cover on the left with whose it is and its pressing under it; its name,
/// artist, facts, Play, Shuffle and songs on the right, which scroll. Select on a song plays the album from it. No Pin,
/// no ••• and no Up Next: listening alone. AlbumModel is the phone's, with no downloads to read.
///
/// Opening it doesn't clear the album's New mark (LibraryModel.opened is never called): the TV draws none, and whoever is
/// in the room browses it - the mark is the person's own reminder, on their phone (App Design, 25 Dec).
struct TVAlbumPage: View {
    let route: AlbumRoute

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(LibraryModel.self) private var library
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var model: AlbumModel
    /// The page opens on Play, though the artist's name over it is a stop too.
    @FocusState private var onPlay: Bool

    init(route: AlbumRoute) {
        self.route = route
        _model = State(initialValue: AlbumModel(route: route))
    }

    /// Who and which album the answers are for, as the phone's page keys them.
    private var key: String { "\(server.person)|\(server.access.hasLibrary)|\(route.id)" }
    private var kept: KeptAnswers<Album>.Stamp { KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library) }
    private var songs: [Song] { model.gone ? [] : model.songs }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            held
                .frame(width: TVLook.hero, alignment: .leading)
                .padding(.leading, TVLook.side)
                .padding(.top, TVLook.pageTop)
            // begins short of the column by the room Play's ring takes, which a scroll view would cut off
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    buttons
                        .padding(.top, TVLook.playAbove)
                        .padding(.bottom, TVLook.playBelow)
                    TVAlbumSongs(songs: songs, headings: model.headings, artist: model.album?.artist, play: play(at:))
                    missing
                }
                .frame(width: TVLook.columnWidth, alignment: .leading)
                .padding(.leading, Self.room)
            }
            .contentMargins(.top, TVLook.pageTop, for: .scrollContent)
            .contentMargins(.bottom, TVLook.foot, for: .scrollContent)
            .padding(.leading, TVLook.column - TVLook.side - TVLook.hero - Self.room)
            .focusSection()
        }
        .defaultFocus($onPlay, true)
        .task(id: key) { await load() }
        .onChange(of: reachability.online) { _, online in
            model.online = online
            if online { Task { await load() } }
        }
        .onAppear { if let album = model.album { player.albumShown(album) } }
        .onDisappear { player.albumLeft(id: route.id) }
    }

    private static let room: CGFloat = 40

    private func load() async {
        model.online = reachability.online
        await model.load(key: key, client: server.client, personal: server.access.hasLibrary, player: player, downloads: nil,
                         kept: kept)
    }

    /// The cover's column: the cover, whose the album is, its pressing - and why a play failed, as this page has no bar to
    /// say it on.
    private var held: some View {
        VStack(alignment: .leading, spacing: 6) {
            TVCover(id: model.coverArt, side: TVLook.hero, pixels: CoverSize.hero)
                .padding(.bottom, TVLook.heroWords - 6)
            if model.badgeShown { TVWhose(words: model.mine.badge, yours: model.mine.yours == true) }
            if let edition = TVWords.edition(model.store) {
                Text(edition)
            }
            if let said = player.errorLine ?? player.notice {
                Text(said)
                    .foregroundStyle(DWPalette.amberText)
            }
        }
        .font(TVType.text(.line))
        .foregroundStyle(DWPalette.t2)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.name)
                .font(TVType.text(.title, .bold))
                .foregroundStyle(DWPalette.text)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            if !model.artist.isEmpty { artist }
            // its line held while it is empty, so nothing below moves as it fills
            let facts = TVWords.albumFacts(year: model.album?.year ?? route.year, songs: songs)
            Text(facts.isEmpty ? " " : facts)
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
                .accessibilityHidden(facts.isEmpty)
        }
    }

    /// The way to the artist's page, as the phone's page has it (Core's ArtistLink).
    @ViewBuilder private var artist: some View {
        switch model.artistLink {
        case .link(let id):
            Button {
                navigation.open(.artist(ArtistRoute(id: id, preview: Artist(id: id, name: model.artist))))
            } label: { TVArtistFace(name: model.artist, opens: true) }
                .buttonStyle(TVPlainStyle())
        case .pending: TVArtistFace(name: model.artist, opens: true)
        case .plain: TVArtistFace(name: model.artist, opens: false)
        }
    }

    private var buttons: some View {
        HStack(spacing: TVLook.rowGap) {
            TVButton(words: PlayerWords.playPause(playing: false), symbol: "play.fill", filled: true, ready: !songs.isEmpty) {
                play(at: 0)
            }
            .focused($onPlay)
            TVButton(words: ShuffleWords.shuffle.titled, ready: !songs.isEmpty) { play(at: nil) }
        }
    }

    /// Why there are no songs: gone, not to be had just now, deadwax out of reach (nothing was asked), or on their way.
    @ViewBuilder private var missing: some View {
        if model.gone {
            Text(ErrorWords.albumGone)
                .foregroundStyle(DWPalette.t2)
        } else if let failure = model.failure {
            TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music, gone: ErrorWords.albumGone,
                                          retry: true))
            tryAgain
        } else if model.album == nil, let away = DownloadWords.banner(reachability.reach, device: Platform.device) {
            Text(away.line)
            Text(away.more)
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
            tryAgain
        } else if model.album == nil {
            ProgressView()
                .accessibilityLabel(AlbumPageLines.loading)
        }
    }

    /// The album asked for again - or, while deadwax can't be reached, whether it is back: the page then fills by itself.
    private var tryAgain: some View {
        TVWord(words: LibraryWords.tryAgain.titled) {
            guard reachability.online else {
                reachability.tryNow()
                return
            }
            Task { await model.refresh(client: server.client, player: player, downloads: nil, kept: kept) }
        }
        .padding(.leading, -TVLook.wordSide)
    }

    /// From the song at `index`, in the album's order - or, with none, all of it shuffled. In the press, nothing awaited.
    private func play(at index: Int?) {
        guard let album = model.album, !songs.isEmpty else { return }
        player.play(songs: songs, album: album, at: index, shuffle: index == nil)
        navigation.played(player)
    }
}

/// Whose the album is (`.t-dot`): green with its dot when it is in your library, quiet and without for the collection's.
private struct TVWhose: View {
    let words: String
    let yours: Bool

    var body: some View {
        HStack(spacing: TVLook.dotGap) {
            if yours { Circle().fill(DWPalette.greenText).frame(width: TVLook.dot, height: TVLook.dot) }
            Text(words)
        }
        .font(TVType.text(.small, .semibold))
        .foregroundStyle(yours ? DWPalette.greenText : DWPalette.t2)
        .accessibilityElement(children: .combine)
    }
}

/// An album's songs, a disc's heading over the first of each when the album shows them: the number, the title with the
/// song's own artist under it when that isn't the album's, the length. The song playing is in the accent.
private struct TVAlbumSongs: View {
    let songs: [Song]
    let headings: [String?]
    let artist: String?
    let play: (Int) -> Void

    @Environment(PlayerModel.self) private var player

    var body: some View {
        let heard = player.current?.track
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(songs.enumerated()), id: \.offset) { (index: Int, song: Song) in
                if headings.indices.contains(index), let heading = headings[index] {
                    Text(heading)
                        .font(TVType.text(.small, .semibold))
                        .foregroundStyle(DWPalette.t2)
                        .padding(.horizontal, TVLook.rowSide)
                        .padding(.bottom, TVLook.groupFoot)
                        .frame(height: TVLook.group, alignment: .bottom)
                        .accessibilityAddTraits(.isHeader)
                }
                Button { play(index) } label: {
                    TVSongFace(title: song.title ?? "", line: AlbumPageLines.artistShown(song, albumArtist: artist),
                               length: Format.trackTime(song.duration), playing: PlayingBars.marks(song, heard: heard)) {
                        TVSongNumber(number: AlbumPageLines.number(song))
                    }
                }
                .buttonStyle(TVPlainStyle())
            }
        }
    }
}

private struct TVSongNumber: View {
    let number: String
    @Environment(\.isFocused) private var focused

    var body: some View {
        Text(number)
            .font(TVType.mono(.line))
            .foregroundStyle(focused ? DWPalette.selt : DWPalette.t3)
            .frame(width: TVLook.number, alignment: .leading)
    }
}

/// The album's artist (`.t-by`): in the accent as the way to their page - and while it may yet be one - else quiet.
private struct TVArtistFace: View {
    let name: String
    let opens: Bool
    @Environment(\.isFocused) private var focused

    var body: some View {
        Text(name)
            .font(TVType.text(.brand))
            .foregroundStyle(focused ? DWPalette.text : opens ? DWPalette.acc : DWPalette.t2)
            .lineLimit(1)
            .tvFocus(.box)
    }
}
