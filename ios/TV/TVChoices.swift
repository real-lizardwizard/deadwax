import DeadwaxCore
import Observation
import SwiftUI

/// What the remote can be held down on: a song of a list, an album's tile or a playlist's.
struct TVThing {
    enum Kind {
        /// With the album it was drawn from, where the list has that in hand.
        case song(Song, of: Album?)
        case album(AlbumRoute)
        case playlist(Playlist)
        /// In the Queue: a song still to come, and whether it is the next one.
        case waiting(UpNextRow, next: Bool)
        /// In its History.
        case heard(Song)
    }

    let kind: Kind
    /// On its own album's page.
    var onAlbum = false
    /// Whose page it is on, an artist's.
    var onArtist: String?
    /// Its row is about to leave the list, by its choice: the remote is to be off it.
    var leaves: @MainActor () -> Void = {}

    var name: String {
        switch kind {
        case .song(let song, _): return song.title ?? ""
        case .album(let route): return route.name ?? ""
        case .playlist(let playlist): return playlist.name
        case .waiting(let row, _): return row.track.title
        case .heard(let song): return song.title ?? ""
        }
    }

    var line: String {
        switch kind {
        case .song(let song, _): return TVWords.heldLine(song)
        case .album(let route): return route.artist ?? ""
        case .playlist(let playlist): return PlaylistRules.songCount(playlist.songCount)
        case .waiting(let row, _): return TVWords.heldLine(Song(queued: row.track))
        case .heard(let song): return TVWords.heldLine(song)
        }
    }

    /// Its choices, by Core's rule. `album`: the album as deadwax answered, for one whose tile didn't know its artist (a pin).
    func choices(lastfm: LastfmState, online: Bool, album: Album? = nil) -> [TVChoice] {
        switch kind {
        case .song(let song, _): return TVChoice.song(song, lastfm: lastfm, online: online, onAlbum: onAlbum, onArtist: onArtist)
        case .album(let route): return TVChoice.album(artist: route.artistId ?? album?.artistId, onArtist: onArtist)
        case .playlist: return TVChoice.playlist
        case .waiting(_, let next): return TVChoice.waiting(next: next)
        case .heard: return TVChoice.heard(online: online)
        }
    }

    /// What Play, Shuffle, Add to Queue and Add to a Playlist take, as the phone's menus make it: nil until an album's or a playlist's songs are in hand.
    private func pick(_ songs: TVHeldSongs.Songs?) -> QueuePick<Song>? {
        switch (kind, songs) {
        case (.song(let song, let album?), _): return QueuePick.song(song, of: album)
        case (.song(let song, nil), _), (.heard(let song), _): return PlaylistPlay.pick(song: song)
        case (.album, .album(let album)?): return QueuePick.album(album)
        case (.playlist(let playlist), .playlist(let songs)?): return PlaylistPlay.pick(name: playlist.name, songs: songs)
        default: return nil
        }
    }

    func playlistPick(_ songs: TVHeldSongs.Songs?) -> PlaylistPick? { pick(songs).map { PlaylistPick($0) } }

    /// Whether a choice can be done now.
    func ready(_ choice: TVChoice, songs: TVHeldSongs.Songs?, lastfm: LastfmState, online: Bool) -> Bool {
        switch choice {
        case .play, .shuffle, .addToQueue, .addToPlaylist: return TVChoice.adds(pick(songs), online: online) != nil
        case .startRadio: return TVChoice.radio(lastfm, online: online)
        case .playNext, .goToAlbum, .goToArtist, .remove: return true
        }
    }

    /// Does it, in the press with nothing awaited. What comes back is for once the remote is on the row or the tile again: it opens
    /// the page a choice leads to, so Back from that page finds it, and takes a row of the Queue's from its place.
    @MainActor
    func does(_ choice: TVChoice, songs: TVHeldSongs.Songs?, player: PlayerModel, navigation: AppNavigation) -> @MainActor () -> Void {
        switch choice {
        case .play, .shuffle:
            let shuffle = choice == .shuffle
            switch songs {
            case .album(let album)?: player.play(songs: album.song ?? [], album: album, at: shuffle ? nil : 0, shuffle: shuffle)
            case .playlist(let songs)?: player.play(playlist: songs, at: shuffle ? nil : 0, shuffle: shuffle)
            case nil: return {}
            }
            return { navigation.played(player) }
        case .startRadio:
            guard case .song(let song, _) = kind else { return {} }
            player.startRadio(song)
            return { navigation.played(player) }
        case .addToQueue:
            add(songs, to: player)
            return {}
        case .addToPlaylist:
            // opens the list in the choices' place (TVOpened.list): nothing is done yet
            return {}
        case .goToAlbum:
            guard let route = albumRoute else { return {} }
            return { navigation.open(.album(route)) }
        case .goToArtist:
            guard let route = artistRoute(songs) else { return {} }
            return { navigation.open(.artist(route)) }
        case .playNext:
            guard case .waiting(let row, _) = kind else { return {} }
            return {
                leaves()
                // the list's top, where it is now, may be out of view. Not said of one that began to play as it was asked
                if player.playNext(key: row.key) { player.say(queuedWords(.next, label: row.track.title)) }
            }
        case .remove:
            guard case .waiting(let row, _) = kind else { return {} }
            return {
                leaves()
                player.remove(key: row.key)
                Notice.announce(UpNextWords.removedSaid(row.track.title))
            }
        }
    }

    /// The phone says that something was added only while other music plays: added to none it is what plays, and its mini player
    /// shows it. Most pages here have nothing that would, so the TV says it all the same (App Design, 26 Dec).
    @MainActor
    private func add(_ songs: TVHeldSongs.Songs?, to player: PlayerModel) {
        guard let pick = pick(songs) else { return }
        let album: Album?
        switch (kind, songs) {
        case (.song(_, let its), _): album = its
        case (_, .album(let its)?): album = its
        default: album = nil
        }
        guard player.addToQueue(pick, album: album),
              let words = pick.notice(AddToQueue.choice, started: false), player.notice != words else { return }
        player.say(words)
    }

    private var albumRoute: AlbumRoute? {
        guard case .song(let song, let album) = kind else { return nil }
        if let album { return AlbumRoute(album) }
        guard let id = song.albumId, !id.isEmpty else { return nil }
        return AlbumRoute(id: id, name: song.album, artist: song.artist, coverArt: song.coverArt)
    }

    private func artistRoute(_ songs: TVHeldSongs.Songs?) -> ArtistRoute? {
        var id: String?, name: String?
        switch kind {
        case .song(let song, _): (id, name) = (song.artistId, song.artist)
        case .album(let route):
            (id, name) = (route.artistId, route.artist)
            if id == nil, case .album(let album)? = songs { (id, name) = (album.artistId, album.artist) }
        case .playlist, .waiting, .heard: break
        }
        guard let id, !id.isEmpty else { return nil }
        return ArtistRoute(id: id, preview: Artist(id: id, name: name))
    }
}

/// An album's or a playlist's songs, for its choices: what was kept of it at once, and deadwax asked behind that as its page asks -
/// as the choices open, never as the remote comes by a tile.
@MainActor
@Observable
final class TVHeldSongs {
    enum Songs {
        case album(Album)
        case playlist([Song])
    }

    private(set) var songs: Songs?
    private(set) var failure: (any Error)?
    /// deadwax says it isn't there.
    private(set) var gone = false

    static func kept(_ thing: TVThing, stamp: KeptAnswers<Album>.Stamp, playlists: PlaylistsModel) -> Songs? {
        switch thing.kind {
        case .song, .waiting, .heard: return nil
        case .album(let route): return KeptAlbumAnswers.shared.answer(route.id, stamp: stamp).map { .album($0) }
        case .playlist(let playlist): return playlists.kept(playlist.id).map { .playlist($0.songs) }
        }
    }

    func ask(_ thing: TVThing, client: DeadwaxClient?, online: Bool, stamp: KeptAnswers<Album>.Stamp, playlists: PlaylistsModel) async {
        if songs == nil { songs = Self.kept(thing, stamp: stamp, playlists: playlists) }
        guard online, let client else { return }
        do {
            switch thing.kind {
            case .song, .waiting, .heard: return
            case .album(let route):
                let album = try await client.album(id: route.id)
                guard !Task.isCancelled else { return }
                guard let album else { return notThere(thing, playlists) }
                KeptAlbumAnswers.shared.keep(album, stamp: stamp)
                songs = .album(album)
            case .playlist(let playlist):
                let asked = playlists.generation
                let found = try await client.playlist(id: playlist.id)
                guard !Task.isCancelled, playlists.keep(found, asked: asked) else { return }
                songs = .playlist(found.songs)
            }
            failure = nil
            gone = false
        } catch {
            guard !Task.isCancelled, !APIFailure.isCancellation(error) else { return }
            if ErrorWords.kind(of: error) == .notFound { notThere(thing, playlists) } else if songs == nil { failure = error }
        }
    }

    private func notThere(_ thing: TVThing, _ playlists: PlaylistsModel) {
        switch thing.kind {
        case .song, .waiting, .heard: break
        case .album(let route): KeptAlbumAnswers.shared.forget(route.id)
        case .playlist(let playlist): playlists.forget(playlist.id)
        }
        songs = nil
        failure = nil
        gone = true
    }
}

/// The choices open on a page, from Select held long enough until the remote is back where it was - and, in their place, Add to a
/// Playlist's list and its question (TVPlaylistPick).
@MainActor
@Observable
final class TVOpened {
    let thing: TVThing
    /// As it opened: none goes from under the remote.
    let choices: [TVChoice]
    /// The row or the tile, on the screen.
    var box: CGRect?
    /// Select is let go: the choices have the remote, and the page behind takes no press.
    var takes = false
    /// One was chosen, or Back: the remote is on its way back, and they go once it is there.
    private(set) var closing = false
    /// Add to a Playlist, the phone's: its list or its question is drawn, and not the choices.
    private(set) var adding: PlaylistPickerModel?
    /// The choice the remote starts on: the first, or the one that opened the list, Back from it.
    private(set) var start: TVChoice?
    @ObservationIgnored private var then: @MainActor () -> Void = {}

    init(thing: TVThing, choices: [TVChoice]) {
        self.thing = thing
        self.choices = choices
        start = choices.first
    }

    func list(_ pick: PlaylistPick) {
        guard !closing else { return }
        adding = PlaylistPickerModel(flow: PlaylistPickerFlow(pick: pick))
    }

    /// Back: from the question to the list, from the list to the choices, and from those to the page.
    func back() {
        guard let adding, !closing else { return close() }
        if adding.question != nil { return adding.back() }
        unlisted()
        self.adding = nil
        start = .addToPlaylist
    }

    /// No longer drawn: what becomes of an add that is out, which nothing calls off, is for the player to say.
    private func unlisted() { adding?.shown = false }

    func close(then: @escaping @MainActor () -> Void = {}) {
        guard !closing else { return }
        self.then = then
        closing = true
        unlisted()
    }

    func closed() {
        unlisted()
        then()
        then = {}
    }
}

/// Where a page's rows and tiles say what is open, for the page to draw it over all of itself (TVHolds).
@MainActor
@Observable
final class TVMenu {
    var opened: TVOpened?
    /// One more each time what they were open for has gone, and they with it: the remote is where tvOS sent it.
    private(set) var lost = 0

    func lose() { lost += 1 }
}

/// A row or a tile that can be held (T6, tvSongMenu and tvAlbumMenu.dc.html): the button it always was, and with Select held down
/// half a second, what can be done with the thing. By the press the button's own style is told of, never by a gesture: one on a
/// Button can take the short press from it.
struct TVHoldButton<Face: View>: View {
    let thing: TVThing
    let press: () -> Void
    @ViewBuilder let face: Face

    @Environment(TVMenu.self) private var menu
    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(LibraryModel.self) private var library
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var hold = TVHold()
    @State private var opened: TVOpened?
    /// It has been held once.
    @State private var reached = false
    @FocusState private var on: Bool

    private enum Stage { case still, down, back }
    private var stage: Stage { opened?.closing == true ? .back : hold.down ? .down : .still }

    var body: some View {
        // not a stack: a list's own focus on this is then on the button itself, as it was before a row could be held
        Group {
            // a focus of its own, to be sent back by, only from the first time it is held: one on each of a long list's rows is said
            // to slow an Apple TV to a crawl (TVLetters). Made anew by it as Select is let go, the button has nothing to lose
            if reached { button.focused($on) } else { button }
        }
        .background { if let opened { TVHeldBox(opened: opened) } }
        .task(id: stage) {
            switch stage {
            case .still: break
            case .down: await wait()
            case .back: await back()
            }
        }
        .onDisappear {
            // closing too: a choice that starts the music takes History's rows with it. One that is done has none open by now
            if opened != nil { menu.lose() }
            close()
            // gone with Select down on it: drawn again, it isn't held
            hold.close()
        }
    }

    private var button: some View {
        Button { if hold.acts() { press() } } label: {
            face.environment(\.tvHeld, hold.open)
        }
        .buttonStyle(TVHoldStyle(open: hold.open, pressed: pressed))
        .accessibilityActions {
            ForEach(choices, id: \.self) { (choice: TVChoice) in Button(choice.words) { asked(choice) } }
        }
    }

    private var choices: [TVChoice] { thing.choices(lastfm: server.access.lastfm, online: reachability.online) }

    private func pressed(_ down: Bool) {
        hold.press(down)
        take()
    }

    private func wait() async {
        try? await Task.sleep(for: .seconds(TVHold.time))
        guard !Task.isCancelled, !choices.isEmpty, hold.held() else { return }
        show()
    }

    /// `pick`: on the list, with these songs.
    private func show(adding pick: PlaylistPick? = nil) {
        let opened = TVOpened(thing: thing, choices: choices)
        if let pick { opened.list(pick) }
        self.opened = opened
        menu.opened = opened
        take()
    }

    private func take() {
        guard let opened, hold.takes else { return }
        reached = true
        opened.takes = true
    }

    /// The remote put back here before the choices go: they gone first, tvOS would send it wherever it liked, and to the bar is out of
    /// Home's rows (TVFrame). Asked again until it is, a quarter of a second at most.
    private func back() async {
        for _ in 0 ..< 5 {
            on = true
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled || on { break }
        }
        close()
    }

    private func close() {
        guard let opened else { return }
        hold.close()
        self.opened = nil
        if menu.opened === opened { menu.opened = nil }
        opened.closed()
    }

    /// VoiceOver's way to each, with nothing held. One whose songs aren't in hand opens the choices, where they come.
    private func asked(_ choice: TVChoice) {
        let songs = TVHeldSongs.kept(thing, stamp: KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library),
                                     playlists: playlists)
        let ready = thing.ready(choice, songs: songs, lastfm: server.access.lastfm, online: reachability.online)
        if ready, choice != .addToPlaylist {
            thing.does(choice, songs: songs, player: player, navigation: navigation)()
        } else if opened == nil {
            hold.show()
            show(adding: ready ? thing.playlistPick(songs) : nil)
        }
    }
}

/// TVPlainStyle, telling as Select goes down on it and is let go - and with no dip once its choices are open.
private struct TVHoldStyle: ButtonStyle {
    let open: Bool
    let pressed: @MainActor (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed && !open ? 0.7 : 1)
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, now in pressed(now) }
    }
}

/// Where the row or the tile is, told while its choices are open.
private struct TVHeldBox: View {
    let opened: TVOpened

    var body: some View {
        GeometryReader { (geometry: GeometryProxy) in
            Color.clear.onChange(of: geometry.frame(in: .global), initial: true) { _, box in opened.box = box }
        }
    }
}

extension EnvironmentValues {
    /// The row or the tile this is in has its choices open (`.t-held`): lit, with no outline.
    @Entry var tvHeld = false
}

/// On every page (tvPage): the choices of what is held on it, over the whole of it - the page dimmed behind and, once they have the
/// remote, taking no press. The app left with them open closes them: Home and Playlists let their rows change while it is away.
struct TVHolds: ViewModifier {
    @State private var menu = TVMenu()
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        let opened = menu.opened
        content
            .disabled(opened?.takes == true && opened?.closing == false)
            .environment(menu)
            .onChange(of: scenePhase) { _, phase in if phase == .background { menu.opened?.close() } }
            .overlay {
                if let opened { TVChoicesOver(opened: opened).id(ObjectIdentifier(opened)) }
            }
    }
}

private struct TVChoicesOver: View {
    let opened: TVOpened

    var body: some View {
        GeometryReader { (page: GeometryProxy) in
            if let held = opened.box {
                let whole = page.frame(in: .global)
                let box = held.offsetBy(dx: -whole.minX, dy: -whole.minY)
                ZStack(alignment: .topLeading) {
                    // all but the thing itself, which stays lit
                    Path { (path: inout Path) in
                        path.addRect(CGRect(origin: .zero, size: whole.size))
                        path.addRect(box)
                    }
                    .fill(TVLook.scrim, style: FillStyle(eoFill: true))
                    TVMenuLayout(box: box, row: row) { TVChoicesPanel(opened: opened) }
                }
            }
        }
    }

    private var row: Bool {
        switch opened.thing.kind {
        case .song, .waiting, .heard: return true
        case .album, .playlist: return false
        }
    }
}

/// The panel at Core's place for it, by its own height.
private struct TVMenuLayout: Layout {
    let box: CGRect
    let row: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for panel in subviews {
            let size = panel.sizeThatFits(.unspecified)
            let thing = TVMenuPlace.Box(x: box.minX, y: box.minY, width: box.width, height: box.height)
            let screen = TVMenuPlace.Box(x: 0, y: 0, width: bounds.width, height: bounds.height)
            let place = row
                ? TVMenuPlace(row: thing, width: size.width, height: size.height, screen: screen, foot: TVLook.foot)
                : TVMenuPlace(tile: thing, width: size.width, height: size.height, screen: screen, side: TVLook.side, foot: TVLook.foot)
            panel.place(at: CGPoint(x: bounds.minX + place.x, y: bounds.minY + place.y), proposal: ProposedViewSize(size))
        }
    }
}

/// The choices (`.t-menu`): the thing's name with a line under it, and what can be done, a row each. The remote starts on the first;
/// Select does one and closes, Back closes. One that can't be done yet, its songs still on their way, is dimmed and a stop all the
/// same: pressed, it does nothing, then or later. Add to a Playlist… alone doesn't close: its list takes their place.
private struct TVChoicesPanel: View {
    let opened: TVOpened

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(LibraryModel.self) private var library
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var held = TVHeldSongs()
    @FocusState private var on: TVChoice?

    var body: some View {
        Group {
            if let adding = opened.adding {
                TVPlaylistPick(opened: opened, model: adding, list: playlists.list).id(ObjectIdentifier(adding))
            } else {
                rows
            }
        }
        .frame(width: TVLook.menu)
        .background { Rectangle().fill(DWPalette.panel).shadow(color: DWPalette.page.opacity(0.6), radius: 18, y: 16) }
        .overlay { Rectangle().strokeBorder(DWPalette.line, lineWidth: 1) }
        .disabled(!opened.takes)
        .focusSection()
        .onExitCommand { opened.back() }
        .task(id: reachability.online) {
            await held.ask(opened.thing, client: server.client, online: reachability.online,
                           stamp: KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library), playlists: playlists)
        }
        .onAppear { Notice.announce(opened.thing.name) }
        .onChange(of: why) { _, why in if opened.adding == nil, let why { Notice.announce(why) } }
    }

    private var rows: some View {
        let choices = self.choices
        return VStack(spacing: 0) {
            TVMenuHead(name: opened.thing.name, line: opened.thing.line, why: why)
            ForEach(choices, id: \.self) { (choice: TVChoice) in
                Button { press(choice) } label: {
                    TVMenuFace(words: choice.words, last: choice == choices.last)
                        .opacity(ready(choice) ? 1 : DWPalette.off)
                }
                .buttonStyle(TVPlainStyle())
                .focused($on, equals: choice)
            }
        }
        .task(id: opened.takes) { await take() }
    }

    /// Those it opened with, and under them the way to an artist only the album's answer knew.
    private var choices: [TVChoice] {
        guard case .album(let album)? = held.songs else { return opened.choices }
        let now = opened.thing.choices(lastfm: server.access.lastfm, online: reachability.online, album: album)
        return opened.choices + now.filter { !opened.choices.contains($0) }
    }

    /// Why it can't be played, in place of its line: gone, not to be had just now, deadwax out of reach, or a playlist with none in it.
    private var why: String? {
        switch opened.thing.kind {
        case .album where held.gone: return ErrorWords.albumGone
        case .playlist where held.gone: return PlaylistWords.playlistGone
        default: break
        }
        if let failure = held.failure {
            return ErrorWords.of(failure, admin: server.access.seesDetail, service: isAlbum ? .music : nil).said
        }
        if let away = DownloadWords.banner(reachability.reach, device: Platform.device) { return away.line }
        if case .playlist(let songs)? = held.songs, songs.isEmpty { return TVWords.playlistEmpty }
        return nil
    }

    private var isAlbum: Bool {
        if case .album = opened.thing.kind { return true }
        return false
    }

    private func ready(_ choice: TVChoice) -> Bool {
        opened.thing.ready(choice, songs: held.songs, lastfm: server.access.lastfm, online: reachability.online)
    }

    private func press(_ choice: TVChoice) {
        guard !opened.closing, ready(choice) else { return }
        if choice == .addToPlaylist, let pick = opened.thing.playlistPick(held.songs) { return opened.list(pick) }
        opened.close(then: opened.thing.does(choice, songs: held.songs, player: player, navigation: navigation))
    }

    /// Asked again until the remote is on one of them, a quarter of a second at most.
    private func take() async {
        guard opened.takes else { return }
        for _ in 0 ..< 5 {
            on = opened.start
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled || on == opened.start { return }
        }
    }
}

/// The panel's head (`.hd`): a name with a line under it, or why not in the line's place. A question is its text alone, whole.
struct TVMenuHead: View {
    var name: String?
    var question: String?
    var line = ""
    var why: String?

    var body: some View {
        VStack(alignment: .leading, spacing: TVLook.menuGap) {
            Text(question ?? name ?? "")
                .font(TVType.text(.tile, question == nil ? .semibold : .medium))
                .foregroundStyle(DWPalette.text)
                .lineLimit(question == nil ? 1 : nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: TVLook.menuTitle)
                .accessibilityAddTraits(.isHeader)
            if question == nil || why != nil {
                Text(why ?? line)
                    .font(TVType.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(why == nil ? 1 : nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: TVLook.menuLine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, TVLook.menuTop)
        .padding(.horizontal, TVLook.menuSide)
        .padding(.bottom, TVLook.menuFoot)
        .overlay(alignment: .bottom) { Rectangle().fill(DWPalette.line).frame(height: 1) }
    }
}

/// One of the panel's rows, `value` at its right end (`.val`).
struct TVMenuFace: View {
    let words: String
    var value: String?
    /// A sentence, drawn whole.
    var wraps = false
    let last: Bool
    @Environment(\.isFocused) private var focused

    var body: some View {
        TVRow(ruled: !last) {
            Text(words)
                .foregroundStyle(focused ? DWPalette.text : DWPalette.head)
                .lineLimit(wraps ? nil : 1)
                .fixedSize(horizontal: false, vertical: wraps)
                .padding(.vertical, wraps ? TVLook.menuFoot : 0)
            if let value {
                Spacer(minLength: 0)
                Text(value)
                    .font(TVType.text(.line))
                    .foregroundStyle(focused ? DWPalette.selt : DWPalette.t2)
                    .fixedSize()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
