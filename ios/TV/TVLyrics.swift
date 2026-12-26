import DeadwaxCore
import SwiftUI

/// Now Playing's two panes (T3): Lyrics, then Queue, at the left; at the right what the one showing has there - "synced"
/// while the song's lyrics are, or the Queue's History and Clear. It opens on the pane last on in this run of the app, Lyrics
/// the first time, and never changes by itself: that is LyricsModel's `showing`, which the phone keeps as long. The words
/// are the same ones whichever pane is under them, so the remote stays on the one pressed.
struct TVPanes: View {
    @FocusState.Binding var stop: TVNowStop?
    @Binding var behind: Bool
    /// Info is on, over whichever of the other two was: its own, so Now Playing opens on that one again.
    @Binding var info: Bool
    let last: TVNowStop
    let leave: (TVNowStop) -> Void
    /// The song's synced lines as they are drawn, and what is lit of them now.
    let lines: [LyricLine]
    let lit: Lit
    /// The remote is on one of the lines - or was, as the screen went quiet.
    let held: Bool
    let pressed: () -> Void
    let playFrom: (Double) -> Void

    @Environment(PlayerModel.self) private var player
    @Environment(HistoryModel.self) private var history
    @Environment(LyricsModel.self) private var lyrics

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            words
            if info {
                TVInfoPane(stop: $stop, last: last, pressed: pressed, leave: leave)
            } else if lyrics.showing {
                TVLyricsPane(stop: $stop, lines: lines, lit: lit, held: held, pressed: pressed, playFrom: playFrom)
            } else {
                TVQueuePane(stop: $stop, behind: $behind, pressed: pressed)
            }
        }
    }

    private var words: some View {
        let queue = !info && !lyrics.showing
        return HStack(spacing: TVLook.wordGap) {
            TVWord(words: LyricsWords.lyrics.titled, kind: info || queue ? .opens : .on) {
                pressed()
                info = false
                lyrics.showing = true
            }
            .focused($stop, equals: .lyrics)
            TVWord(words: UpNextWords.title.titled, kind: queue ? .on : .opens) {
                pressed()
                info = false
                behind = false
                lyrics.showing = false
            }
            .focused($stop, equals: .queue)
            TVWord(words: InfoWords.title.titled, kind: info ? .on : .opens) {
                pressed()
                info = true
            }
            .focused($stop, equals: .info)
            Spacer(minLength: 0)
            if queue {
                TVWord(words: UpNextWords.history.titled, kind: behind ? .on : .opens) {
                    pressed()
                    if !behind { history.opened() }
                    behind.toggle()
                }
                .focused($stop, equals: .history)
                // the phone's Clear: the songs added to play next, and there only while there are any
                if !behind, !player.upNext.added.isEmpty {
                    TVWord(words: UpNextWords.clear.titled) {
                        pressed()
                        player.clearPlayingNext()
                        // it goes with what it took out, from under the remote
                        stop = .history
                    }
                    .focused($stop, equals: .clear)
                }
            } else if !info, lyrics.face == .synced {
                HStack(spacing: TVLook.dotGap) {
                    Circle().frame(width: TVLook.dot, height: TVLook.dot)
                    Text(MacDock.Words.synced)
                }
                .font(TVType.text(.small, .semibold))
                .foregroundStyle(DWPalette.greenText)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, TVLook.paneAbove)
        .padding(.bottom, TVLook.paneBelow)
        .focusSection()
    }
}

/// The Lyrics pane: the song's lines, or why there are none, in the phone's words. LyricsModel asks as each song comes, and
/// again by itself as deadwax comes back - so out of reach with no answer in hand it says so, and there is nothing to press.
private struct TVLyricsPane: View {
    @FocusState.Binding var stop: TVNowStop?
    let lines: [LyricLine]
    let lit: Lit
    let held: Bool
    let pressed: () -> Void
    let playFrom: (Double) -> Void

    @Environment(PlayerModel.self) private var player
    @Environment(LyricsModel.self) private var lyrics
    @Environment(Reachability.self) private var reachability
    @Environment(ServerModel.self) private var server

    var body: some View {
        if let shown = lyrics.shown, !shown.lines.isEmpty {
            TVLyricsLines(stop: $stop, synced: shown.synced, lines: shown.synced ? lines : shown.lines, lit: lit, held: held,
                          pressed: pressed, playFrom: playFrom)
                // made afresh for each song: a new song's lines start at their top
                .id(player.current?.track.id)
        } else {
            Group {
                if lyrics.shown != nil {
                    Text(LyricsWords.noLyrics)
                } else if !reachability.online {
                    Text(LyricsWords.failed)
                } else if case .failed(let again) = lyrics.face, let failure = lyrics.failure {
                    failed(failure, again: again)
                } else {
                    ProgressView()
                        .accessibilityLabel(LyricsWords.loading)
                }
            }
            .lineLimit(nil)
            .font(TVType.text(.small))
            .foregroundStyle(DWPalette.t2)
            .padding(.horizontal, TVLook.rowSide)
            .padding(.top, TVLook.headBelow)
        }
    }

    private func failed(_ failure: any Error, again: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, gone: LyricsWords.songGone,
                                          failed: LyricsWords.failed, retry: true))
            if again {
                TVWord(words: LibraryWords.tryAgain.titled) {
                    pressed()
                    lyrics.retry()
                    // it goes as it is pressed, from under the remote
                    stop = .lyrics
                }
                .focused($stop, equals: .again)
                .padding(.leading, -TVLook.wordSide)
            }
        }
    }
}

/// The lines themselves (`.t-ly`). Synced, the one being sung is lit and held a third of the way down, those sung dimmer - but
/// while the remote is on one of them the list goes where the remote goes, and nothing here moves it: it follows the song
/// again at once when the remote leaves (Core's `follows`; there is no wait, the remote being the only finger here). A line
/// pressed plays from there. Unsynced, they are plain lines the remote moves through, and a press does nothing.
private struct TVLyricsLines: View {
    @FocusState.Binding var stop: TVNowStop?
    let synced: Bool
    let lines: [LyricLine]
    let lit: Lit
    let held: Bool
    let pressed: () -> Void
    let playFrom: (Double) -> Void

    @Environment(PlayerModel.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var height: CGFloat = 0
    /// Opened, and gone to the line being sung: until then nothing is scrolled to, only gone to.
    @State private var placed = false

    /// Over the first line: where following goes before any is lit.
    private static let top = -1

    var body: some View {
        ScrollViewReader { (list: ScrollViewProxy) in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 0).id(Self.top)
                    if !synced {
                        Text(LyricsWords.notSynced)
                            .lineLimit(nil)
                            .font(TVType.text(.small))
                            .foregroundStyle(DWPalette.t3)
                            .padding(.horizontal, TVLook.rowSide)
                            .padding(.bottom, TVLook.lyricWrap)
                    }
                    ForEach(lines.indices, id: \.self) { (index: Int) in
                        row(index).id(index)
                    }
                    // the room for the last line to be held as high as the rest
                    if synced { Color.clear.frame(height: height * (1 - TVLook.lyricAnchor)) }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { new in
                height = new
                follow(list, smooth: false)
            }
            .focusSection()
            // once they are laid out, or there is no line to go to yet - and from the change, not the async itself, which has what
            // was lit as this was made: nothing, or the song before's last line
            .onAppear { DispatchQueue.main.async { placed = true } }
            .onChange(of: placed) { follow(list, smooth: false) }
            .onChange(of: lit.range?.first) { follow(list, smooth: placed) }
            .onChange(of: held) { follow(list, smooth: true) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(LyricsWords.lyrics)
    }

    private func follow(_ list: ScrollViewProxy, smooth: Bool) {
        guard synced, Lyrics.follows(now: 0, heldAt: nil, playing: player.isPlaying, focused: held) else { return }
        let line = lit.range?.first
        withAnimation(smooth && !reduceMotion ? .spring(response: 0.5, dampingFraction: 0.9) : nil) {
            list.scrollTo(line ?? Self.top, anchor: line == nil ? .top : UnitPoint(x: 0, y: TVLook.lyricAnchor))
        }
    }

    @ViewBuilder private func row(_ index: Int) -> some View {
        let line = lines[index]
        let sung = lit.range?.contains(index) ?? false
        if !Lyrics.sung(line) {
            TVDots(count: lit.range?.first == index ? lit.dots : 0, side: TVLook.dot)
                .padding(.horizontal, TVLook.rowSide)
                .frame(height: TVLook.lyricBreak)
        } else {
            Button {
                pressed()
                if let time = line.time { playFrom(time) }
            } label: {
                TVLineFace(words: line.text, lit: sung, past: index < lit.range?.first ?? 0, plain: !synced)
            }
            .buttonStyle(TVPlainStyle())
            .focused($stop, equals: .line(index))
            .accessibilityValue(line.time.map { LyricsWords.lineValue($0, lit: sung) } ?? "")
            .accessibilityHint(line.time == nil ? "" : LyricsWords.lineHint)
        }
    }
}

/// One line, as many lines high as its words need. Lit it changes its colour and its ground, never its size or its weight: the
/// words would wrap elsewhere, and everything under them move.
private struct TVLineFace: View {
    let words: String
    let lit: Bool
    let past: Bool
    let plain: Bool

    @Environment(\.isFocused) private var focused

    var body: some View {
        Text(words)
            .font(TVType.text(.body, .medium))
            .foregroundStyle(plain || focused ? DWPalette.text : lit ? DWPalette.selt : past ? DWPalette.t3.opacity(0.7) : DWPalette.t2)
            .lineLimit(nil)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, TVLook.rowSide)
            .padding(.vertical, TVLook.lyricWrap)
            .frame(maxWidth: .infinity, minHeight: TVLook.lyric, alignment: .leading)
            .background { if lit { TVLook.wash(0.14) } }
            .tvFocus(.row)
    }
}

/// A break's three dots, as many lit as Core says; none drawn at 0, their room kept.
struct TVDots: View {
    let count: Int
    let side: CGFloat

    var body: some View {
        HStack(spacing: side) {
            ForEach(1 ... 3, id: \.self) { (dot: Int) in
                Circle()
                    .fill(dot <= count ? DWPalette.selt : DWPalette.t3.opacity(DWPalette.off))
                    .frame(width: side, height: side)
            }
        }
        .opacity(count > 0 ? 1 : 0)
        .accessibilityHidden(true)
    }
}

/// What is lit, as the player says now: read ten times a second while it runs, and else as its position moves or a seek is
/// made - the phone's LitClock. Read in a view of its own, so Now Playing is drawn again as a line is lit, not ten times a
/// second. It asks for the next song's lyrics too, near this one's end (LyricsModel.ahead).
struct TVLitClock: View {
    let lines: [LyricLine]
    let runs: Bool
    let changed: (Lit) -> Void

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !runs)) { (moment: TimelineViewDefaultContext) in
            TVLitNow(lines: lines, moment: moment.date, changed: changed)
        }
        .accessibilityHidden(true)
    }
}

private struct TVLitNow: View {
    let lines: [LyricLine]
    /// A new one each time, so this is read again.
    let moment: Date
    let changed: (Lit) -> Void

    @Environment(PlayerModel.self) private var player
    @Environment(LyricsModel.self) private var lyrics

    var body: some View {
        let now = lines.isEmpty ? .unlit : Lyrics.litAt(lines, at: player.clock())
        Color.clear
            .onAppear { changed(now) }
            .onChange(of: now) { _, new in changed(new) }
            .onChange(of: player.position) { lyrics.ahead() }
    }
}
