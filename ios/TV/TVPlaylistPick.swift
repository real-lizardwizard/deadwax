import DeadwaxCore
import SwiftUI

/// Add to a Playlist (T7, tvPlaylistPick and tvPlaylistAsk), in the long press's panel where its choices were: your playlists, a row
/// each, and the question where some of the songs are in one already. PlaylistPickerModel is the phone's and does all of it; what is
/// said once this isn't drawn is the player's to say. New Playlist… is over them, and a page of its own (TVNewPlaylistPage).
///
/// The remote always has a row: "Loading", Try Again, or New Playlist… alone. And no row moves under it (Core's TVPlaylistRows).
struct TVPlaylistPick: View {
    let opened: TVOpened
    let model: PlaylistPickerModel

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var rows: TVPlaylistRows
    /// The playlist pressed last: the remote comes back to it from the question.
    @State private var pressed: String?
    /// One more each time the row the remote was on has gone: it goes to `pressed`, the one beside it.
    @State private var moved = 0
    /// The question answered with an add, drawn until the panel has gone: the remote is on its answer till it is back on the page.
    @State private var settled: PlaylistPickerFlow.Asked?
    /// VoiceOver has said what this is.
    @State private var named = false
    @FocusState private var on: Stop?

    private enum Stop: Hashable {
        case loading, again, new, yes, no
        case playlist(String)
    }

    /// `list`: what is held of them, drawn while they are asked for.
    init(opened: TVOpened, model: PlaylistPickerModel, list: [Playlist]?) {
        self.opened = opened
        self.model = model
        _rows = State(initialValue: TVPlaylistRows(list, at: Self.now))
    }

    private static var now: Double { ProcessInfo.processInfo.systemUptime }

    var body: some View {
        ScrollViewReader { (list: ScrollViewProxy) in
            VStack(spacing: 0) {
                if let question { asks(question) } else { offers }
            }
            .task(id: Landing(drawn: drawn, moved: moved, takes: opened.takes)) { await take(list) }
        }
        .task(id: reachability.online) { if reachability.online { await playlists.ask(fresh: true) } }
        .onChange(of: playlists.list) { _, list in
            guard let list else { return }
            var on: String?
            if case .playlist(let id)? = self.on { on = id }
            guard let next = rows.answered(list, on: on, at: Self.now) else { return }
            pressed = next
            moved += 1
        }
        .onChange(of: model.question != nil) { _, asking in
            rows.shown(at: Self.now)
            if !asking, !model.finished { settled = nil }
        }
        .onChange(of: model.finished) { _, finished in if finished { opened.close() } }
    }

    // MARK: the list

    @ViewBuilder private var offers: some View {
        TVMenuHead(name: PlaylistWords.addToAPlaylist.titled, line: PlaylistRules.pickLine(model.pick), why: refused ?? away ?? unlisted ?? empty)
        if let all = rows.all {
            ScrollView {
                LazyVStack(spacing: 0) {
                    row(PlaylistWords.newPlaylistRow.titled, last: all.isEmpty, waits: !ready, at: .new) { make() }
                    ForEach(all) { (playlist: Playlist) in
                        let adding = playlists.writes.adding(playlist.id) != nil
                        row(playlist.name, value: adding ? PlaylistWords.adding : PlaylistRules.songCount(playlist.songCount),
                            last: playlist.id == all.last?.id, waits: !adding && !ready, at: .playlist(playlist.id)) { add(to: playlist) }
                    }
                }
            }
            .frame(height: TVLook.row * CGFloat(min(all.count + 1, TVLook.menuRows)))
        } else if failed {
            row(PlaylistWords.tryAgain.titled, at: .again) { Task { await playlists.ask(fresh: true) } }
        } else {
            row(PlaylistWords.loading, at: .loading) {}
        }
    }

    /// None in hand, and none on their way.
    private var failed: Bool { rows.all == nil && (playlists.failure != nil || !reachability.online) }

    /// An add can be sent: deadwax is in reach, and none is out - from here, or from a panel closed since.
    private var ready: Bool { reachability.online && !playlists.writes.busy }

    private func add(to playlist: Playlist) {
        guard !opened.closing, ready, rows.takes(at: Self.now) else { return }
        pressed = playlist.id
        send(to: playlist, .ask)
    }

    /// New Playlist's page over this one, with these songs, once the remote is back on what they were held on.
    private func make() {
        guard !opened.closing, ready, rows.takes(at: Self.now) else { return }
        let making = TVMaking(pick: model.pick)
        opened.close { navigation.open(.newPlaylist(making)) }
    }

    private func send(to playlist: Playlist, _ mode: PlaylistDuplicates) {
        model.add(to: playlist, mode: mode, playlists: playlists, player: player, admin: server.access.seesDetail)
    }

    /// Why the last add wasn't taken, which the model has said to VoiceOver.
    private var refused: String? {
        model.failure.map { ErrorWords.of($0, admin: server.access.seesDetail).said }
    }

    /// deadwax out of reach, which Reachability has said to VoiceOver.
    private var away: String? { DownloadWords.banner(reachability.reach, device: Platform.device)?.line }

    /// Why there is no list.
    private var unlisted: String? {
        guard failed, let failure = playlists.failure else { return nil }
        return PlaylistWords.listFailed(ErrorWords.of(failure, admin: server.access.seesDetail, retry: true).said)
    }

    /// That there are none, New Playlist… being all there is to press.
    private var empty: String? { rows.all?.isEmpty == true ? PlaylistWords.playlistsEmpty : nil }

    // MARK: the question

    private var question: PlaylistPickerFlow.Asked? { model.question ?? (model.finished ? settled : nil) }

    private var asked: PlaylistQuestion? {
        question.map {
            PlaylistRules.duplicateQuestion(already: $0.already, asked: $0.asked, pick: model.pick, name: $0.playlist.name)
        }
    }

    @ViewBuilder private func asks(_ question: PlaylistPickerFlow.Asked) -> some View {
        if let asked {
            TVMenuHead(question: asked.text, why: away)
            answer(asked.yes, to: question.playlist, last: false, at: .yes)
            answer(asked.no, to: question.playlist, last: true, at: .no)
        }
    }

    /// One with nothing to send is Cancel, which can always be pressed.
    private func answer(_ choice: PlaylistQuestion.Choice, to playlist: Playlist, last: Bool, at stop: Stop) -> some View {
        let adding = choice.mode != nil && playlists.writes.adding(playlist.id) == choice.mode
        return row(choice.label.titled, value: adding ? PlaylistWords.adding : nil, last: last,
                   waits: choice.mode != nil && !adding && !ready, at: stop) {
            guard !opened.closing else { return }
            guard let mode = choice.mode else { return opened.back() }
            guard ready, rows.takes(choice, at: Self.now) else { return }
            settled = model.question
            send(to: playlist, mode)
        }
    }

    // MARK: a row, and the remote

    private func row(_ words: String, value: String? = nil, last: Bool = true, waits: Bool = false, at stop: Stop,
                     press: @escaping () -> Void) -> some View {
        Button(action: press) {
            TVMenuFace(words: words, value: value, last: last)
                .opacity(waits ? DWPalette.off : 1)
        }
        .buttonStyle(TVPlainStyle())
        .focused($on, equals: stop)
    }

    private enum Drawn { case loading, again, empty, list, question }
    private var drawn: Drawn {
        if question != nil { return .question }
        guard let all = rows.all else { return failed ? .again : .loading }
        return all.isEmpty ? .empty : .list
    }

    /// Where the remote goes as something else is drawn, and only then: the first playlist, or the one pressed, New Playlist… being a
    /// press up from it - and of the question's two answers the one that adds nothing twice.
    private var start: Stop {
        switch drawn {
        case .loading: return .loading
        case .again: return .again
        case .empty: return .new
        case .question: return .no
        case .list:
            let ids = (rows.all ?? []).map(\.id)
            return .playlist(ids.first { $0 == pressed } ?? ids.first ?? "")
        }
    }

    private struct Landing: Hashable {
        let drawn: Drawn
        let moved: Int
        let takes: Bool
    }

    /// Asked again until the remote is on it, a quarter of a second at most - and never once the panel is closing, when what it was
    /// opened for asks for the remote.
    private func take(_ list: ScrollViewProxy) async {
        guard opened.takes else { return }
        let start = self.start
        for _ in 0 ..< 5 {
            guard !opened.closing else { return }
            if case .playlist(let id) = start { list.scrollTo(id) }
            on = start
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled { return }
            if on == start { break }
        }
        if !opened.closing, let said = spoken { Notice.announce(said) }
        named = true
    }

    /// For VoiceOver once the remote is there, since its word of the row it comes to would cut this off.
    private var spoken: String? {
        switch drawn {
        case .question: return asked?.text
        case .again where unlisted != nil: return unlisted
        case .empty where !named: return empty
        case .loading, .again, .empty, .list: return refused ?? (named ? nil : PlaylistWords.addToAPlaylist)
        }
    }
}
