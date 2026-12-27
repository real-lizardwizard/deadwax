import DeadwaxCore
import SwiftUI

/// An artist's page (T1, tvArtist.dc.html): their picture, their name and how many albums, Play and Shuffle of all of them,
/// the albums newest first, and under those the top songs of theirs you have, from Last.fm. ArtistPageModel is the phone's,
/// with no downloads to read, and asked for less: no About, no Similar Artists, nothing of MusicBrainz's.
///
/// Last.fm's answer is waited for by nothing: its part is the page's last, so it comes in under what is there.
struct TVArtistPage: View {
    let route: ArtistRoute

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(LibraryModel.self) private var library
    @Environment(ArtistsModel.self) private var artists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var model: ArtistPageModel
    /// Try Again pressed for the albums that didn't come: it and its words stay while they are asked for.
    @State private var asking = false
    /// Top Songs as last drawn, kept while albums of theirs are asked for again: none has its song until all have come.
    @State private var topKept: [TopSongs.Row] = []

    init(route: ArtistRoute) {
        self.route = route
        _model = State(initialValue: ArtistPageModel(route: route))
    }

    /// Who and which artist the answers are for, as the phone's page keys them.
    private var key: String { "\(server.person)|\(route.id)" }
    private var kept: KeptAnswers<Album>.Stamp { KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library) }

    /// Who Last.fm is asked about: by Navidrome's MusicBrainz id for them, else by name alone - the phone also reads the
    /// library's folders for the id, through Search, which isn't here.
    private var lastfmAsk: LastfmPage.Ask? {
        guard let answer = model.answer else { return nil }
        return LastfmPage.Ask(mbid: model.mbid(index: nil, version: 0), name: answer.name)
    }

    var body: some View {
        let albums = model.albums(online: reachability.online, downloads: nil)
        let rows = ArtistPage.rows(albums)
        let found = topSongs(rows)
        let top = found.isEmpty && !model.asks.settled ? topKept : found
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero(rows)
                if !rows.isEmpty {
                    TVHeading(words: ArtistWords.albumsHeading)
                    shelf(rows, albums: albums)
                }
                if !top.isEmpty { songs(top) }
                missing(rows)
            }
            .padding(.horizontal, TVLook.side)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentMargins(.top, TVLook.pageTop, for: .scrollContent)
        .contentMargins(.bottom, saying ? TVLook.foot + TVLook.line : TVLook.foot, for: .scrollContent)
        .overlay(alignment: .bottom) { says }
        .task(id: key) { await load() }
        .task(id: [key, lastfmAsk?.key ?? "", "\(server.access.lastfm)", "\(reachability.online)"]) {
            model.askLastfm(page: key, ask: lastfmAsk, inHand: model.answered, state: server.access.lastfm, client: server.client,
                            online: reachability.online, artists: artists)
        }
        .onChange(of: reachability.online) { _, online in
            guard online else { return }
            Task {
                await load()
                if model.asks.someMissing { model.again(client: server.client, kept: kept) }
            }
        }
        .onChange(of: found, initial: true) { _, found in if !found.isEmpty { topKept = found } }
        .onChange(of: model.asks.settled) { _, settled in if settled { asking = false } }
    }

    private func load(again: Bool = false) async {
        await model.load(key: key, client: server.client, online: reachability.online, artists: artists, again: again, kept: kept)
    }

    /// What the player says, at the screen's foot and over the page: there is no bar here to say it on, and a song pressed can be
    /// far below the top. Nothing to say, no strip - and with one, the page goes up as far again, so its last line is never under it.
    @ViewBuilder private var says: some View {
        if saying {
            TVPlayerSays()
                .font(TVType.text(.line))
                .lineLimit(1)
                .padding(.horizontal, TVLook.side)
                .frame(maxWidth: .infinity, minHeight: TVLook.line, alignment: .leading)
                .padding(.bottom, TVLook.foot)
                .background(DWPalette.bg)
        }
    }

    private var saying: Bool { player.errorLine != nil || player.notice != nil }

    // MARK: whose page it is

    private func hero(_ rows: [ArtistPage.Row]) -> some View {
        HStack(alignment: .top, spacing: TVLook.faceGap) {
            TVCover(id: model.coverArt, side: TVLook.face, pixels: CoverSize.tile, round: true)
            VStack(alignment: .leading, spacing: 0) {
                Text(model.name)
                    .font(TVType.text(.title, .bold))
                    .foregroundStyle(DWPalette.text)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, TVLook.nameAbove)
                // its line held while it is empty, so nothing below moves as it fills
                let facts = TVWords.artistFacts(rows, personal: server.access.hasLibrary)
                Text(facts.isEmpty ? " " : facts)
                    .font(TVType.text(.line))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(1)
                    .accessibilityHidden(facts.isEmpty)
                buttons(rows)
                    .padding(.top, TVLook.playUnder)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusSection()
    }

    /// Play from the first of their newest album, Shuffle all of them - once each album's songs have come or failed, as the
    /// phone's. Beside them, so nothing below moves: why nothing of theirs plays out of reach, or what does when some didn't
    /// come, with Try Again for either.
    private func buttons(_ rows: [ArtistPage.Row]) -> some View {
        let away = model.answer == nil || model.asks.playable ? nil : DownloadWords.banner(reachability.reach, device: Platform.device)
        let short = !rows.isEmpty && (away != nil || model.asks.someMissing || asking)
        return HStack(spacing: TVLook.rowGap) {
            TVButton(words: PlayerWords.playPause(playing: false), symbol: "play.fill", filled: true, ready: model.asks.playable) {
                player.play(artist: model.asks.answers, shuffle: false)
                navigation.played(player)
            }
            TVButton(words: ShuffleWords.shuffle.titled, ready: model.asks.playable) {
                player.play(artist: model.asks.answers, shuffle: true)
                navigation.played(player)
            }
            if short {
                Text(away?.line ?? model.asks.line(library: model.library, personal: server.access.hasLibrary))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(2)
                TVWord(words: LibraryWords.tryAgain.titled) {
                    asking = true
                    if reachability.online { model.again(client: server.client, kept: kept) } else { reachability.tryNow() }
                }
            }
        }
        .font(TVType.text(.line))
        .frame(height: TVLook.button)
    }

    // MARK: their albums

    private func shelf(_ rows: [ArtistPage.Row], albums: [Album]) -> some View {
        TVShelf {
            ForEach(rows) { (row: ArtistPage.Row) in
                let album = albumRoute(row, albums: albums)
                TVHoldButton(thing: TVThing(kind: .album(album), onArtist: route.id)) { navigation.open(.album(album)) } face: {
                    TVTile(title: row.title, line: row.year ?? "", cover: row.coverArt, side: TVLook.shelfTile)
                }
            }
        }
        // out of the page's sides, which its own keep
        .padding(.horizontal, -TVLook.side)
    }

    /// Its page, what their answer knew of it drawn at once - the artist's name on it their link, as from the phone's.
    private func albumRoute(_ row: ArtistPage.Row, albums: [Album]) -> AlbumRoute {
        var album = albums.first { $0.id == row.albumId }.map { AlbumRoute($0) }
            ?? AlbumRoute(id: row.albumId, name: row.title, coverArt: row.coverArt)
        album.artist = album.artist ?? model.name
        album.artistId = album.artistId ?? route.id
        return album
    }

    // MARK: Top Songs

    /// Those of Last.fm's ten in their albums here, in its order (App Design, 25 Dec): none until every album's songs have
    /// come, and none at all when Last.fm is off or has none.
    private func topSongs(_ rows: [ArtistPage.Row]) -> [TopSongs.Row] {
        let state = LastfmPage.state(me: server.access.lastfm, answer: model.lastfm)
        guard LastfmPage.shown(state: state, online: reachability.online, answer: model.lastfm, seesDetail: false).topSongs
        else { return [] }
        return model.topRows(rows, online: reachability.online, downloads: nil).filter { $0.song != nil }
    }

    @ViewBuilder private func songs(_ top: [TopSongs.Row]) -> some View {
        let heard = player.current?.track
        TVHeading(words: LastfmWords.topSongs)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(top) { (row: TopSongs.Row) in
                if case .have(let song, let album) = row.kind {
                    TVHoldButton(thing: TVThing(kind: .song(song, of: album), onArtist: route.id)) { play(top, from: row.rank) } face: {
                        TVSongFace(title: row.title, line: album.name ?? "", length: Format.trackTime(song.duration),
                                   playing: PlayingBars.marks(song, heard: heard)) {
                            TVCover(id: album.coverArt ?? song.coverArt, side: TVLook.rowCover, pixels: CoverSize.row)
                        }
                    }
                }
            }
        }
        .focusSection()
        Text(LastfmWords.credit)
            .font(TVType.text(.small))
            .foregroundStyle(DWPalette.t2)
            .padding(.horizontal, TVLook.rowSide)
            .padding(.top, TVLook.headBelow)
    }

    /// The songs here from the one pressed, in Last.fm's order (Core's TopSongs.play). In the press, nothing awaited.
    private func play(_ top: [TopSongs.Row], from rank: Int) {
        guard let plan = TopSongs.play(top, from: rank, playable: { _ in true }) else { return }
        player.play(playlist: plan.songs, at: plan.at)
        navigation.played(player)
    }

    // MARK: why there is nothing

    /// They are gone, not to be had just now, deadwax out of reach (nothing was asked), on their way, or have nothing here.
    private func missing(_ rows: [ArtistPage.Row]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.gone {
                Text(ErrorWords.artistGone)
            } else if let failure = model.failure {
                TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music,
                                              gone: ErrorWords.artistGone, retry: true))
                tryAgain
            } else if model.answer == nil, let away = DownloadWords.banner(reachability.reach, device: Platform.device) {
                Text(away.line)
                Text(away.more)
                tryAgain
            } else if model.answer == nil {
                ProgressView()
                    .accessibilityLabel(LibraryWords.loading)
            } else if rows.isEmpty {
                Text(model.asks.line(library: model.library, personal: server.access.hasLibrary))
            }
        }
        .font(TVType.text(.line))
        .foregroundStyle(DWPalette.t2)
        .padding(.top, TVLook.headAbove)
    }

    /// They are asked for again - or, while deadwax can't be reached, whether it is back: the page then fills by itself.
    private var tryAgain: some View {
        TVWord(words: LibraryWords.tryAgain.titled) {
            guard reachability.online else {
                reachability.tryNow()
                return
            }
            Task { await load(again: true) }
        }
        .padding(.leading, -TVLook.wordSide)
    }
}
