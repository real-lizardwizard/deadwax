import DeadwaxCore
import SwiftUI

/// Now Playing's Queue (T2's slice B, tvNowPlayingQueue.dc.html): the song playing first, lit, and what plays after it, a
/// song pressed playing at once with nothing dropped. History, at the right, is the songs behind it instead, the last heard
/// first. Clear is the phone's: it takes out the songs added to play next, and is there only while there are any. Nothing
/// else here moves or removes a song.
struct TVQueuePane: View {
    @FocusState.Binding var stop: TVNowStop?
    @Binding var behind: Bool
    let pressed: () -> Void

    @Environment(PlayerModel.self) private var player

    var body: some View {
        let next = player.upNext
        VStack(alignment: .leading, spacing: 0) {
            words(clears: !behind && !next.added.isEmpty)
            ScrollViewReader { (list: ScrollViewProxy) in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if behind {
                            ForEach(next.history.reversed(), id: \.key) { (row: UpNextRow) in
                                song(row.track, .row(row.key), says: UpNextWords.playAgain(row.track.title)) { play(row, list) }
                            }
                        } else {
                            if let playing = next.playing {
                                // its place is the song playing's, whichever that is: the remote stays on it from song to song
                                song(playing, .playing, says: nil) {}
                                    .id(TVNowStop.playing)
                            }
                            ForEach(next.added + (next.list?.rows ?? []), id: \.key) { (row: UpNextRow) in
                                song(row.track, .row(row.key), says: UpNextWords.playNow(row.track.title)) { play(row, list) }
                            }
                            foot(next)
                        }
                    }
                }
                .focusSection()
            }
        }
    }

    private func words(clears: Bool) -> some View {
        HStack(spacing: TVLook.wordGap) {
            TVWord(words: UpNextWords.title.titled, kind: .on) { show(behind: false) }
                .focused($stop, equals: .queue)
            Spacer(minLength: 0)
            TVWord(words: UpNextWords.history.titled, kind: behind ? .on : .opens) { show(behind: !behind) }
                .focused($stop, equals: .history)
            if clears {
                TVWord(words: UpNextWords.clear.titled) {
                    pressed()
                    player.clearPlayingNext()
                    // it goes with what it took out, from under the remote
                    stop = .history
                }
                .focused($stop, equals: .clear)
            }
        }
        .padding(.top, TVLook.paneAbove)
        .padding(.bottom, TVLook.paneBelow)
        .focusSection()
    }

    /// The song pressed plays, in the press, and the list is the queue again from it, the remote on it. The list has to be
    /// drawn again first, and from its top: a row far down it has no top row to go to until then, and a stop named before it
    /// is drawn puts the remote nowhere. So it is asked again until the remote is there, a quarter of a second at most.
    private func play(_ row: UpNextRow, _ list: ScrollViewProxy) {
        guard player.jump(to: row.key) else { return }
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

    private func show(behind: Bool) {
        pressed()
        self.behind = behind
    }

    private func song(_ track: QueueTrack, _ place: TVNowStop, says: String?, press: @escaping () -> Void) -> some View {
        Button {
            pressed()
            press()
        } label: {
            TVSongFace(title: track.title, line: UpNextWords.songLine(artist: track.artist, album: track.album),
                       length: Format.trackTime(track.duration), playing: place == .playing) {
                TVCover(id: track.coverArt, side: TVLook.rowCover, pixels: CoverSize.row)
            }
        }
        .buttonStyle(TVPlainStyle())
        .focused($stop, equals: place)
        .accessibilityLabel(says ?? track.title)
    }

    /// How many more there are than are drawn, and what comes after the last.
    @ViewBuilder private func foot(_ next: UpNextView) -> some View {
        let more = next.list.flatMap { $0.more > 0 ? UpNextWords.more($0.more) : nil }
        let said = [next.repeatOne ? UpNextWords.repeatingOne : nil, more, next.then].compactMap { $0 }
        if !said.isEmpty {
            Text(said.joined(separator: " "))
                .lineLimit(nil)
                .font(TVType.text(.small))
                .foregroundStyle(DWPalette.t2)
                .padding(.horizontal, TVLook.rowSide)
                .padding(.top, TVLook.headBelow)
        }
    }
}
