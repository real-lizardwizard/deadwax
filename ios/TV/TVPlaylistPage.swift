import DeadwaxCore
import SwiftUI

/// A playlist's page (T4, tvPlaylist.dc.html), laid out as an album's: its picture on the left; its name, how many songs -
/// whose it is with them when that is somebody else - Play, Shuffle and the songs on the right, each with its own cover.
/// Select on a song plays the playlist from it. PlaylistPageModel is the phone's, and only what reads is called: no Edit, no
/// Delete, no ••• and no picture to set.
///
/// It is asked for each time it shows, Back from Now Playing and the app in front again among them, over the answer in hand.
struct TVPlaylistPage: View {
    let route: PlaylistRoute

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: PlaylistPageModel
    /// The songs as they were when the remote went in among them: an answer with others is drawn once it is on Play or
    /// Shuffle, never under it.
    @State private var held: [Song]?
    @FocusState private var on: Stop?

    /// Where the remote is on the page; every song is the one stop.
    private enum Stop {
        case play, shuffle, songs
    }

    /// A playlist with no picture, as the phone marks it.
    static let mark = "music.note.list"

    init(route: PlaylistRoute) {
        self.route = route
        _model = State(initialValue: PlaylistPageModel(route: route))
    }

    /// Who and which playlist the answers are for, as the phone's page keys them.
    private var key: String { "\(server.person)|\(route.id)" }
    private var songs: [Song] { held ?? model.songs }

    var body: some View {
        TVSongsPage {
            beside
        } column: {
            heading
            HStack(spacing: TVLook.rowGap) {
                TVButton(words: PlayerWords.playPause(playing: false), symbol: "play.fill", filled: true, ready: !songs.isEmpty) {
                    play(at: 0)
                }
                .focused($on, equals: .play)
                TVButton(words: ShuffleWords.shuffle.titled, ready: !songs.isEmpty) { play(at: nil) }
                    .focused($on, equals: .shuffle)
            }
            .padding(.top, TVLook.playAbove)
            .padding(.bottom, TVLook.playBelow)
            rows
            if songs.isEmpty { missing }
        }
        .defaultFocus($on, .play)
        .task(id: key) { await load() }
        .onChange(of: reachability.online) { _, online in
            model.online = online
            if online { Task { await load() } }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await load() } } }
        // a song added to it from here, by a long press
        .onChange(of: playlists.lastChange) { _, change in
            guard let change else { return }
            Task { await model.changedHere(change, client: server.client, playlists: playlists) }
        }
        // on nothing is a page over this one, or a moment between two stops: the songs stay as they are
        .onChange(of: on) { _, now in if let now { held = now == .songs ? songs : nil } }
    }

    private func load() async {
        model.online = reachability.online
        await model.load(key: key, client: server.client, playlists: playlists)
    }

    /// The picture's column, where what comes and goes moves nothing on the right: the songs that aren't in the library just
    /// now, that the playlist is gone with the remote still among them, or is as it was, and what the player says.
    @ViewBuilder private var beside: some View {
        TVCover(id: model.playlist?.coverArt, side: TVLook.hero, pixels: CoverSize.hero, mark: Self.mark)
            .padding(.bottom, TVLook.heroWords - 6)
        if model.hidden > 0 { Text(PlaylistRules.hiddenWords(model.hidden)) }
        if model.gone, !songs.isEmpty { Text(PlaylistWords.playlistGone) }
        if model.answer != nil, !model.gone, reachability.online, let failure = model.failure {
            TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, retry: false),
                      saying: PlaylistWords.refreshFailed)
        }
        TVPlayerSays()
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.name)
                .font(TVType.text(.title, .bold))
                .foregroundStyle(DWPalette.text)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            // its line held while it is empty, so nothing below moves as it fills
            let facts = model.gone ? "" : TVWords.playlistFacts(model.playlist, songs: model.answer == nil ? nil : songs)
            Text(facts.isEmpty ? " " : facts)
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
                .accessibilityHidden(facts.isEmpty)
        }
    }

    /// The songs in the playlist's order: one that is in it twice is two rows. The song playing is in the accent.
    private var rows: some View {
        let heard = player.current?.track
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(songs.enumerated()), id: \.offset) { (index: Int, song: Song) in
                TVHoldButton(thing: TVThing(kind: .song(song, of: nil))) { play(at: index) } face: {
                    TVSongFace(title: song.title ?? "", line: PlaylistRules.songLine(song),
                               length: Format.trackTime(song.duration), playing: PlayingBars.marks(song, heard: heard)) {
                        TVCover(id: song.coverArt, side: TVLook.rowCover, pixels: CoverSize.row)
                    }
                }
                .focused($on, equals: .songs)
            }
        }
    }

    /// Why there are no songs: gone, none in it, not to be had just now, deadwax out of reach (nothing was asked), or on
    /// their way. What failed is said before that deadwax is away, as on an album's page: found away a moment after an ask
    /// failed, Try Again stays where the remote is.
    @ViewBuilder private var missing: some View {
        if model.gone {
            Text(PlaylistWords.playlistGone)
                .foregroundStyle(DWPalette.t2)
        } else if model.answer != nil {
            Text(TVWords.playlistEmpty)
                .foregroundStyle(DWPalette.t2)
        } else if let failure = model.failure {
            TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, retry: true), saying: PlaylistWords.openFailed)
            tryAgain
        } else if !reachability.online {
            Text(PlaylistWords.offlinePage)
            tryAgain
        } else {
            ProgressView()
                .accessibilityLabel(PlaylistWords.loading)
        }
    }

    /// The playlist asked for again - or, while deadwax can't be reached, whether it is back: the page then fills by itself.
    private var tryAgain: some View {
        TVWord(words: PlaylistWords.tryAgain.titled) {
            guard reachability.online else {
                reachability.tryNow()
                return
            }
            Task { await load() }
        }
        .padding(.leading, -TVLook.wordSide)
    }

    /// The playlist from the song at `index` - or, with none, all of it shuffled. In the press, nothing awaited.
    private func play(at index: Int?) {
        guard !songs.isEmpty else { return }
        player.play(playlist: songs, at: index, shuffle: index == nil)
        navigation.played(player)
    }
}
