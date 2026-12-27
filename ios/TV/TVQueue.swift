import DeadwaxCore
import SwiftUI

/// Now Playing's Queue (T2's slice B, tvNowPlayingQueue.dc.html): the song playing first, lit, and what plays after it, a
/// song pressed playing at once with nothing dropped. History, at the right, is the songs behind it instead, the last heard
/// first, then every song the person has played, here and on their other devices, older and older as it is gone down
/// (HistoryModel). Held, a song still to come can be played next or removed, and one of History's added again (T6). Its words, and
/// Clear with them, are TVPanes'.
struct TVQueuePane: View {
    @FocusState.Binding var stop: TVNowStop?
    @Binding var behind: Bool
    let pressed: () -> Void

    @Environment(PlayerModel.self) private var player
    @Environment(HistoryModel.self) private var history
    @Environment(Reachability.self) private var reachability
    @Environment(ServerModel.self) private var server
    @Environment(\.scenePhase) private var scenePhase
    @Environment(TVMenu.self) private var menu
    /// The older plays as rows, the oldest first: read again as the plays or the queue change, not at each move of the remote.
    @State private var past: [PastRow] = []

    private struct Read: Equatable {
        let plays: [Played]
        let queue: UpNextQueue
    }

    var body: some View {
        let next = player.upNext
        let waiting = Self.waiting(next)
        // the oldest drawn, whichever list they are in: one of them coming into view asks for the page before
        let near = Set((past.prefix(HistoryAsking.near).map(\.place)
                        + next.history.prefix(HistoryAsking.near).map { .row($0.key) }).prefix(HistoryAsking.near))
        ScrollViewReader { (list: ScrollViewProxy) in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if behind {
                        ForEach(next.history.reversed(), id: \.key) { (row: UpNextRow) in
                            held(heard(row.track), row.track, .row(row.key),
                                 says: UpNextWords.playAgain(row.track.title)) { play(row, list) }
                                .onAppear { if near.contains(.row(row.key)) { history.older() } }
                        }
                        ForEach(past.reversed(), id: \.place) { (row: PastRow) in
                            held(heard(row.track), row.track, row.place,
                                 says: UpNextWords.playAgain(row.track.title)) { play(row, list) }
                                .onAppear { if near.contains(row.place) { history.older() } }
                        }
                        earlier(under: past.first?.place ?? next.history.first.map { .row($0.key) } ?? .history)
                    } else {
                        if let playing = next.playing {
                            // its place is the song playing's, whichever that is: the remote stays on it from song to song
                            Button { pressed() } label: { face(playing, .playing) }
                                .buttonStyle(TVPlainStyle())
                                .focused($stop, equals: .playing)
                                .accessibilityLabel(playing.title)
                                .id(TVNowStop.playing)
                        }
                        ForEach(waiting, id: \.key) { (row: UpNextRow) in
                            let thing = TVThing(kind: .waiting(row, next: row.key == waiting.first?.key)) { leave(row.key) }
                            held(thing, row.track, .row(row.key), says: UpNextWords.playNow(row.track.title)) { play(row, list) }
                        }
                        foot(next)
                    }
                }
            }
            .focusSection()
            // it began to play with its choices open, or its row went another way
            .onChange(of: menu.lost) { if behind { stop = .history } else { played(list) } }
        }
        .onChange(of: Read(plays: history.plays, queue: player.queue), initial: true) { read() }
        // a page that added no row brings none into view to ask for the next
        .onChange(of: history.landed) { if let stop, near.contains(stop) { history.older() } }
        // what was played elsewhere meanwhile
        .onChange(of: scenePhase) { _, phase in if behind, phase == .active { history.refresh() } }
        .onChange(of: reachability.online) { _, online in if behind, online { history.refresh() } }
    }

    /// The song pressed plays, in the press.
    private func play(_ row: UpNextRow, _ list: ScrollViewProxy) {
        if player.jump(to: row.key) { played(list) }
    }

    /// One played before this queue: the phone's roll-back to it, everything heard since to come again.
    private func play(_ row: PastRow, _ list: ScrollViewProxy) {
        let handed = PlayHistory.brought(history.plays, queue: player.queue, key: row.key, setting: player.normalization)
        if player.rollBack(handed.rows, floor: handed.floor) { played(list) }
    }

    /// The list is the queue again from the song now playing, the remote on it. The list has to be drawn again first, and from
    /// its top: a row far down it has no top row to go to until then, and a stop named before it is drawn puts the remote
    /// nowhere. So it is asked again until the remote is there, a quarter of a second at most.
    private func played(_ list: ScrollViewProxy) {
        behind = false
        Task {
            for ask in 0 ..< 5 {
                try? await Task.sleep(for: .milliseconds(50))
                if ask > 0, stop == .playing { return }
                list.scrollTo(TVNowStop.playing, anchor: .top)
                stop = .playing
            }
        }
    }

    /// The songs still to come, in the order they are drawn.
    private static func waiting(_ next: UpNextView) -> [UpNextRow] { next.added + (next.list?.rows ?? []) }

    /// The remote to the row beside one about to go, by the queue as it is now: a song may have begun to play while the choices were
    /// open. Asked again until it is there, a quarter of a second at most, as `played` asks.
    private func leave(_ key: Int) {
        let place = TVChoice.beside(key, of: Self.waiting(player.upNext).map(\.key)).map { TVNowStop.row($0) } ?? .playing
        stop = place
        Task {
            for _ in 0 ..< 5 {
                try? await Task.sleep(for: .milliseconds(50))
                if stop == place { return }
                stop = place
            }
        }
    }

    private func read() { past = PlayHistory.pastRows(history.plays, queue: player.queue) }

    /// Under the oldest song drawn: why a page didn't come, and that the one before it is on its way, asked for from here too.
    /// The newest page's failure never stops the older ones (HistoryAsking). Try Again goes as it is pressed, so the remote is
    /// put on the row over it (`above`).
    @ViewBuilder private func earlier(under above: TVNowStop) -> some View {
        if let failure = history.failure {
            VStack(alignment: .leading, spacing: 0) {
                TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, failed: UpNextWords.earlierFailed, retry: true))
                TVWord(words: UpNextWords.tryAgain.titled) {
                    pressed()
                    history.retry()
                    stop = above
                }
                .focused($stop, equals: .again)
                .padding(.leading, -TVLook.wordSide)
            }
            .lineLimit(nil)
            .font(TVType.text(.small))
            .foregroundStyle(DWPalette.t2)
            .padding(.horizontal, TVLook.rowSide)
            .padding(.top, TVLook.headBelow)
        }
        if history.mayAskOlder || history.loading {
            small(UpNextWords.loadingEarlier)
                // and again when a page lands with this still in view: it added no row, or too few
                .task(id: history.landed) { history.older() }
        }
    }

    /// A song heard, as a song: the player's own where it still has it, else what its entry says - one played elsewhere is no more.
    private func heard(_ track: QueueTrack) -> TVThing {
        // the player looks it up by its id alone
        TVThing(kind: .heard(player.song(for: QueueEntry(key: 0, track: track)) ?? Song(queued: track)))
    }

    private func held(_ thing: TVThing, _ track: QueueTrack, _ place: TVNowStop, says: String,
                      press: @escaping () -> Void) -> some View {
        TVHoldButton(thing: thing) {
            pressed()
            press()
        } face: {
            face(track, place)
        }
        .focused($stop, equals: place)
        .accessibilityLabel(says)
    }

    private func face(_ track: QueueTrack, _ place: TVNowStop) -> some View {
        TVSongFace(title: track.title, line: UpNextWords.songLine(artist: track.artist, album: track.album),
                   length: Format.trackTime(track.duration), playing: place == .playing) {
            TVCover(id: track.coverArt, side: TVLook.rowCover, pixels: CoverSize.row)
        }
    }

    /// How many more there are than are drawn, and what comes after the last.
    @ViewBuilder private func foot(_ next: UpNextView) -> some View {
        let more = next.list.flatMap { $0.more > 0 ? UpNextWords.more($0.more) : nil }
        let said = [next.repeatOne ? UpNextWords.repeatingOne : nil, more, next.then].compactMap { $0 }
        if !said.isEmpty { small(said.joined(separator: " ")) }
    }

    private func small(_ words: String) -> some View {
        Text(words)
            .lineLimit(nil)
            .font(TVType.text(.small))
            .foregroundStyle(DWPalette.t2)
            .padding(.horizontal, TVLook.rowSide)
            .padding(.top, TVLook.headBelow)
    }
}

private extension PastRow {
    /// Its place by its latest start, not its key, which is its oldest's: a page landing may begin with the same song, one row
    /// with it, and the remote is on the oldest row as pages land.
    var place: TVNowStop { .past(song: track.id, at: starts.last ?? 0) }
}
