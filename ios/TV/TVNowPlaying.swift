import DeadwaxCore
import SwiftUI

/// Now Playing (T2, tvNowPlaying.dc.html): the cover, the song and its facts, and Lyrics, the Queue or Info under them (TVPanes);
/// the meter, a stop of its own; the five keys under it, by the phone's rules and in the press. It opens on Play or Pause,
/// over the page a play was pressed on - Back is there again - and left alone while a song plays it goes quiet (Core's TVQuiet).
struct TVNowPlaying: View {
    @Environment(PlayerModel.self) private var player
    @Environment(LyricsModel.self) private var lyrics
    @Environment(TVMenu.self) private var menu
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var stop: TVNowStop?
    /// Where the remote was, for the screen to come back on.
    @State private var last = TVNowStop.play
    @State private var quiet = TVQuiet()
    @State private var move = TVMove()
    /// The Queue shows the songs behind the one playing.
    @State private var behind = false
    /// The pane is Info, over the one LyricsModel has on: never as Now Playing opens.
    @State private var info = false
    /// What is lit now of the song's synced lyrics (TVLitClock).
    @State private var lit = Lit.unlit

    /// The song's synced lines as they are drawn, an intro's break with them (Core's `withIntro`); none for any other lyrics.
    private var lines: [LyricLine] { lyrics.shown.map { $0.synced ? Lyrics.withIntro($0.lines) : [] } ?? [] }
    /// The remote is on a line, or was as the screen went quiet.
    private var onLine: Bool { if case .line = last { true } else { false } }
    /// Ten seconds more and it goes quiet: while a song plays, never with VoiceOver on, nor with a song's choices open (T6) - nor
    /// with the remote on a line of lyrics that don't follow the song, where somebody is reading (T3's ruling 8).
    private var mayQuiet: Bool { player.isPlaying && !voiceOver && menu.opened == nil && !(onLine && lyrics.face == .plain) }

    private struct Wait: Hashable {
        let presses: Int
        let playing: Bool
    }

    private struct Landing: Hashable {
        let presses: Int
        let held: Bool?
    }

    var body: some View {
        let lines = lines
        ZStack(alignment: .topLeading) {
            (quiet.on ? TVLook.quietGround : TVLook.nowGround)
            // there under it all the while, so it comes back as it was - and nothing of it can hold the remote meanwhile
            screen(lines)
                .opacity(quiet.on ? 0 : 1)
                .disabled(quiet.on)
                .accessibilityHidden(quiet.on)
                .defaultFocus($stop, last)
            if quiet.on { TVQuietNow(said: Lyrics.quiet(lines, lit)) { quiet.pressed() }.focused($stop, equals: .quiet) }
        }
        .background {
            TVLitClock(lines: lines, runs: !lines.isEmpty && Lyrics.clockRuns(shows: lyrics.showing && !info || quiet.on, playing: player.isPlaying,
                                                                              covered: false, visible: scenePhase == .active)) {
                lit = $0
            }
        }
        // lyrics that couldn't be had are asked for again, as the phone's Now Playing does as it opens
        .onAppear { lyrics.opened() }
        .onExitCommand(perform: back)
        .onChange(of: quiet.on) { _, on in stop = on ? .quiet : last }
        // a song's end takes a row from the list and moves the rest up: what the remote was on may not be drawn
        .onChange(of: player.current?.key) { if quiet.on, !last.stays { last = .play } }
        // another song's lines are not these: the remote goes to the word over them, from where the new song's are followed
        // - nor are the same song's, where its answer has changed since it was last asked for. Its facts are not these either
        .onChange(of: player.current?.track.id) {
            leaveLines()
            if case .fact = last { leave(to: .info) }
        }
        .onChange(of: lyrics.shown) { leaveLines() }
        // another queue put back while presses wait on the meter: they were for the song before (an entry's key starts again at
        // each queue)
        .onChange(of: player.queue.upNext?.id) { move = TVMove() }
        // the remote moving from one stop to another is a press as any other
        .onChange(of: stop) { was, now in
            if now != .meter { move.holding(nil) }
            // Try Again gone with nobody pressing it, deadwax having come back or gone, or the song ended
            if was == .again, now == nil { stop = last }
            guard let now, now != .quiet else { return }
            // into the lines from outside, the remote goes to the one being sung, not to whichever is nearest
            if case .line(let line) = now, !onLine, let sung = Lyrics.entered(lines, lit), sung != line {
                stop = .line(sung)
                return
            }
            // Try Again may go while it is quiet, a page or an answer having come: the word over it stays
            last = now == .again ? (lyrics.showing ? .lyrics : .history) : now
            quiet.pressed()
        }
        // a pause or a play begins the wait again too, wherever it was asked
        .task(id: Wait(presses: quiet.presses, playing: mayQuiet)) {
            guard mayQuiet else { return quiet.stopped() }
            try? await Task.sleep(for: .seconds(TVQuiet.after))
            if !Task.isCancelled { quiet.waited(playing: player.isPlaying) }
        }
        // the sound follows the last press, never one still held - or the screen going, by Back
        .task(id: Landing(presses: move.presses, held: move.held)) {
            guard move.target != nil, move.held == nil else { return }
            try? await Task.sleep(for: .seconds(TVMove.settle))
            if !Task.isCancelled { land() }
        }
        .onDisappear { land() }
    }

    private func screen(_ lines: [LyricLine]) -> some View {
        ZStack(alignment: .topLeading) {
            TVWholeCover(id: player.current?.track.coverArt, side: TVLook.playCover)
                .padding(.leading, TVLook.side)
                .padding(.top, TVLook.pageTop)
            words(lines)
                .frame(width: TVLook.playWidth, height: TVLook.playCover, alignment: .topLeading)
                .padding(.leading, TVLook.playColumn)
                .padding(.top, TVLook.pageTop)
            meter
                .padding(.leading, TVLook.side)
                .padding(.top, TVLook.meterTop)
            keys
                .padding(.leading, TVLook.side)
                .padding(.top, TVLook.keysTop)
        }
    }

    /// The song, whose it is and its facts - or, in their place, why it isn't playing.
    private func words(_ lines: [LyricLine]) -> some View {
        let track = player.current?.track
        return VStack(alignment: .leading, spacing: 0) {
            if let track {
                Text(track.title)
                    .font(TVType.text(.title, .bold))
                    .foregroundStyle(DWPalette.text)
                    .frame(height: TVLook.titleLine)
                    .accessibilityAddTraits(.isHeader)
                Text(PlayerWords.byline(artist: track.artist, album: track.album))
                    .font(TVType.text(.byline))
                    .foregroundStyle(DWPalette.acc)
                    .frame(height: TVLook.byLine)
            }
            if player.errorLine != nil || player.notice != nil {
                TVPlayerSays()
                    .font(TVType.text(.line))
                    .lineLimit(2)
            } else if let facts = BarDisplay.readout(player.queue) {
                Text(facts)
                    .font(TVType.mono(.line))
                    .foregroundStyle(DWPalette.t3)
                    .frame(height: TVLook.timeLine)
                    .accessibilityLabel(BarDisplay.readoutSpoken(player.queue) ?? facts)
            }
            if track != nil {
                TVPanes(stop: $stop, behind: $behind, info: $info, last: last, leave: leave(to:), lines: lines, lit: lit,
                        held: onLine, pressed: { quiet.pressed() }, playFrom: play(from:))
            }
        }
        .lineLimit(1)
    }

    /// Back, while quiet, is a press as any other. In a pane's list, however far down it, it goes to the pane's word (App
    /// Design, 26 Dec) - History's rows to the Queue's, so that one more always leaves. Anywhere else it is the pages' own.
    private var back: (() -> Void)? {
        if quiet.on { return { quiet.pressed() } }
        let word: TVNowStop
        switch stop {
        case .line?: word = .lyrics
        case .fact?: word = .info
        case .playing?, .row?, .past?: word = .queue
        // under History's rows; the lyrics' own has no list over it
        case .again? where !lyrics.showing: word = .queue
        default: return nil
        }
        return { stop = word }
    }

    private func leaveLines() { if onLine { leave(to: .lyrics) } }

    private func leave(to word: TVNowStop) {
        last = word
        if !quiet.on { stop = word }
    }

    /// A line pressed: from there, playing, in the press - the phone's tap. Presses waiting on the meter are let go, or they
    /// would seek away from it.
    private func play(from seconds: Double) {
        move = TVMove()
        player.seek(to: seconds)
        if !player.isPlaying { player.toggle() }
    }

    // MARK: moving through the song

    private var meter: some View {
        // Select there: the sound follows now
        Button {
            quiet.pressed()
            land()
        } label: {
            TVMeter(target: move.shown(entry: player.current?.key), still: quiet.on)
        }
        .buttonStyle(TVPlainStyle())
        .focused($stop, equals: .meter)
        .onMoveCommand { (way: MoveCommandDirection) in
            switch way {
            case .left, .right: moved { $0.pressed(forward: way == .right, entry: $1, position: $2, length: $3) }
            case .down: stop = .play
            default: quiet.pressed()
            }
        }
        .background { TVArrowHold(on: stop == .meter) { move.holding($0) } }
        .task(id: move.held) {
            while move.held != nil, !Task.isCancelled {
                moved { $0.heldOn(entry: $1, position: $2, length: $3) }
                try? await Task.sleep(for: .seconds(TVMove.again))
            }
        }
    }

    private func moved(_ how: (inout TVMove, Int?, Double, Double) -> Void) {
        quiet.pressed()
        how(&move, player.current?.key, player.barPosition(at: Monotonic.seconds()), player.duration)
    }

    /// The one seek for the presses made, if any wait.
    private func land() {
        if let seconds = move.landed(entry: player.current?.key) { player.seek(to: seconds) }
    }

    // MARK: the keys

    private var keys: some View {
        let held = player.hasQueue
        let shuffles = held && player.paged == nil && !player.stationHoldsShuffle
        let mode = player.repeatMode
        return HStack(spacing: TVLook.keyGap) {
            key(.shuffle, shuffleLabel(player.paged?.scope), on: player.shuffle, ready: shuffles) { player.toggleShuffle() }
            key(.previous, NowPlayingWords.previous, ready: held) { player.previous() }
            key(.play, PlayerWords.playPause(playing: player.isPlaying), ready: held) { player.toggle() }
            key(.next, PlayerWords.next, ready: held && player.hasSongAfter) { player.next() }
            key(.repeats, repeatLabel(mode), on: mode != .off, ready: held) { player.setRepeat(nextRepeat(mode)) }
        }
        .frame(width: TVLook.whole, height: TVLook.keyMain)
        .focusSection()
    }

    /// One that can do nothing now is dimmed and stays under the remote, as TVButton.
    private func key(_ which: TVNowStop, _ words: String, on: Bool = false, ready: Bool, press: @escaping () -> Void) -> some View {
        Button {
            quiet.pressed()
            if ready { press() }
        } label: {
            TVKeyFace(which: which, on: on, playing: player.isPlaying, loading: player.isLoading, one: player.repeatMode == .one)
                .opacity(ready ? 1 : DWPalette.off)
        }
        .buttonStyle(TVPlainStyle())
        .focused($stop, equals: which)
        .accessibilityLabel(words)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// What the remote can be on.
enum TVNowStop: Hashable {
    case meter
    case shuffle, previous, play, next, repeats
    case lyrics, queue, info, history, clear
    /// A line of the lyrics, by its place among those drawn. Repeat One's next time through has the same ones, so it stays;
    /// another song's are the page's to answer.
    case line(Int)
    /// One of Info's facts, by Core's id for it; another song's are the page's to answer, as a line is.
    case fact(String)
    /// The song playing, first in the Queue; and any other song there, by its key.
    case playing, row(Int)
    /// In History: a song played before this queue, by its row's latest start; and Try Again, under them or for the lyrics.
    case past(song: String, at: Int64), again
    /// The whole screen, while it is quiet.
    case quiet

    /// It is on the screen whichever song plays.
    var stays: Bool {
        switch self {
        case .row, .clear, .past, .again: false
        default: true
        }
    }
}

/// Left alone (tvNowPlayingQuiet.dc.html): the cover, the song, whose it is, a thin line of its progress along the foot - and
/// the line being sung, large, with synced lyrics, whichever pane was on.
/// The whole screen is one stop: any press is `wake` and nothing else - but Play/Pause, whose toggle is the page's (tvPage):
/// it pauses, and paused the screen is back.
private struct TVQuietNow: View {
    let said: QuietLyrics?
    let wake: () -> Void

    @Environment(PlayerModel.self) private var player

    var body: some View {
        let track = player.current?.track
        Button(action: wake) {
            ZStack(alignment: .topLeading) {
                Color.clear
                TVWholeCover(id: track?.coverArt, side: TVLook.quietCover)
                    .padding(.leading, TVLook.quietSide)
                    .padding(.top, TVLook.quietTop)
                VStack(alignment: .leading, spacing: 0) {
                    Text(track?.title ?? "")
                        .font(TVType.text(.brand, .semibold))
                        .foregroundStyle(DWPalette.text)
                        .frame(height: TVLook.byLine)
                    Text(PlayerWords.byline(artist: track?.artist, album: track?.album))
                        .font(TVType.text(.tile))
                        .foregroundStyle(DWPalette.t2)
                        .frame(height: TVLook.timeLine)
                }
                .lineLimit(1)
                .frame(width: TVLook.quietCover, alignment: .leading)
                .padding(.leading, TVLook.quietSide)
                .padding(.top, TVLook.quietWords)
                if let said { TVQuietLines(said: said) }
            }
            .overlay(alignment: .bottom) {
                TVProgress { (part: CGFloat, _: Double) in
                    Rectangle().fill(DWPalette.stripRule)
                        .overlay { Rectangle().fill(DWPalette.acc).scaleEffect(x: part, anchor: .leading) }
                }
                .frame(height: TVLook.quietLine)
            }
        }
        .buttonStyle(TVPlainStyle())
        .onMoveCommand { _ in wake() }
    }
}

/// The line being sung, large, where it stays; the one before it over it, and the two after under it, dimmer. Each is as many
/// lines high as it needs, and cut off at the foot of the screen.
private struct TVQuietLines: View {
    let said: QuietLyrics

    var body: some View {
        VStack(alignment: .leading, spacing: TVLook.quietGap) {
            Text(said.before ?? "")
                .foregroundStyle(DWPalette.t3.opacity(DWPalette.off))
                .fixedSize(horizontal: false, vertical: true)
                .frame(height: TVLook.quietSung - TVLook.quietGap - TVLook.quietTop, alignment: .bottomLeading)
            VStack(alignment: .leading, spacing: TVLook.quietGap) {
                if said.now.isEmpty {
                    TVDots(count: said.dots, side: TVLook.quietDot)
                        .frame(height: TVLook.titleLine)
                } else {
                    ForEach(said.now.indices, id: \.self) { (one: Int) in
                        Text(said.now[one])
                            .font(TVType.text(.title, .semibold))
                            .foregroundStyle(DWPalette.selt)
                    }
                }
                ForEach(said.after.indices, id: \.self) { (one: Int) in
                    Text(said.after[one])
                        .foregroundStyle(DWPalette.t3.opacity(one == 0 ? 0.7 : DWPalette.off))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: TVLook.quietFoot, alignment: .topLeading)
            .clipped()
        }
        .font(TVType.text(.brand))
        .lineLimit(nil)
        .multilineTextAlignment(.leading)
        .frame(width: TVLook.quietWidth, alignment: .leading)
        .padding(.leading, TVLook.quietColumn)
        .padding(.top, TVLook.quietTop)
    }
}

/// The meter and its two times (`.t-meter`, `.t-time`): where the presses waiting have got to, else where the song is.
private struct TVMeter: View {
    let target: Double?
    /// Not drawn just now: quiet's own line runs instead.
    let still: Bool

    @Environment(PlayerModel.self) private var player

    var body: some View {
        let shown = target ?? player.shownPosition
        TVProgress(target: target, still: still) { (part: CGFloat, seconds: Double) in
            VStack(spacing: TVLook.timesAbove) {
                Rectangle().fill(DWPalette.well)
                    .overlay {
                        Rectangle().fill(TVLook.meterFill)
                            .scaleEffect(x: part, anchor: .leading)
                            .padding(1)
                    }
                    .overlay { Rectangle().strokeBorder(DWPalette.line, lineWidth: 1) }
                    .frame(height: TVLook.meter)
                    .tvFocus(.box)
                HStack(spacing: 0) {
                    Text(PlayerWords.elapsed(shown: seconds))
                    Spacer()
                    Text(PlayerWords.remaining(shown: seconds, length: player.duration))
                }
                .font(TVType.mono(.line))
                .foregroundStyle(DWPalette.t2)
                .frame(height: TVLook.timeLine)
            }
        }
        .frame(width: TVLook.whole)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PlayerWords.scrubberName)
        .accessibilityValue(PlayerWords.scrubberValue(shown: shown, length: player.duration))
    }
}

/// How far through the song it is, 0 to 1, and its seconds - drawn again as the phone's bars are (PlayClock) while a song
/// plays, and held at `target` while presses wait.
private struct TVProgress<Face: View>: View {
    var target: Double?
    var still = false
    @ViewBuilder let face: (CGFloat, Double) -> Face

    @Environment(PlayerModel.self) private var player

    var body: some View {
        TimelineView(.animation(minimumInterval: PlayClock.frame, paused: !player.barsRun || still || target != nil)) {
            (_: TimelineViewDefaultContext) in
            let length = player.duration
            let seconds = Scrub.shownTime(nil, position: target ?? player.barPosition(at: Monotonic.seconds()), length: length)
            face(CGFloat(min(max(PlayerWords.progress(position: seconds, duration: length), 0), 1)), seconds)
        }
    }
}

/// A key (`.t-key`): Play or Pause the largest, Shuffle and Repeat quiet until they are on.
private struct TVKeyFace: View {
    let which: TVNowStop
    let on: Bool
    let playing: Bool
    let loading: Bool
    let one: Bool

    @Environment(\.isFocused) private var focused

    var body: some View {
        let side = which == .play ? TVLook.keyMain : TVLook.key
        ZStack {
            switch which {
            case .shuffle: soft("shuffle")
            case .repeats: soft(one ? "repeat.1" : "repeat")
            case .previous: glyph(.previous, TVLook.keyGlyph)
            case .next: glyph(.next, TVLook.keyGlyph)
            default:
                glyph(playing ? .pause : .play, TVLook.keyMainGlyph)
                    .opacity(loading ? 0.35 : 1)
                if loading { ProgressView() }
            }
        }
        .foregroundStyle(on ? DWPalette.acc : DWPalette.text)
        .frame(width: side, height: side)
        .tvFocus(.box)
    }

    private func soft(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(Typeface.symbol(size: TVLook.keySoft, weight: .semibold))
            .opacity(on || focused ? 1 : 0.7)
    }

    private func glyph(_ shape: TVGlyph, _ side: CGFloat) -> some View {
        shape.frame(width: side, height: side)
    }
}

/// The drawings' own keys, in their box of 24.
enum TVGlyph: Shape {
    case play, pause, previous, next

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for corners in outlines {
            path.addLines(corners.map { (x: CGFloat, y: CGFloat) -> CGPoint in
                CGPoint(x: rect.minX + x / 24 * rect.width, y: rect.minY + y / 24 * rect.height)
            })
            path.closeSubpath()
        }
        return path
    }

    private var outlines: [[(CGFloat, CGFloat)]] {
        switch self {
        case .play: return [[(5, 3), (5, 21), (21.5, 12)]]
        case .pause: return [[(5, 3), (10, 3), (10, 21), (5, 21)], [(14, 3), (19, 3), (19, 21), (14, 21)]]
        case .previous: return [[(12, 4.5), (12, 19.5), (2, 12)], [(22, 4.5), (22, 19.5), (12, 12)]]
        case .next: return [[(2, 4.5), (2, 19.5), (12, 12)], [(12, 4.5), (12, 19.5), (22, 12)]]
        }
    }
}

/// The song's cover whole, whatever its shape, inside the square: every other cover here fills its square and is cut off at
/// the edges (CoverImage). It is that one, asked for at the album page's size and read back, so one copy serves both.
private struct TVWholeCover: View {
    let id: String?
    let side: CGFloat

    var body: some View {
        TVCover(id: id, side: side, pixels: CoverSize.hero)
            .opacity(0)
            .overlayPreferenceValue(ShownCover.self) { (image: UIImage?) in
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .overlay { Rectangle().strokeBorder(TVLook.coverEdge, lineWidth: 1) }
                } else {
                    Rectangle().fill(Palette.coverEmpty)
                }
            }
            .accessibilityHidden(true)
    }
}

/// Whether left or right is held down, which SwiftUI doesn't say: it hands over a press's move and never its end. The
/// window hears the remote's arrows for it while the meter has the remote, and takes nothing from anyone else.
private struct TVArrowHold: UIViewRepresentable {
    let on: Bool
    /// True for right, nil for let go.
    let changed: (Bool?) -> Void

    func makeUIView(context: Context) -> Ear { Ear() }

    func updateUIView(_ ear: Ear, context: Context) {
        ear.changed = changed
        ear.arrows.forEach { $0.isEnabled = on }
    }

    final class Ear: UIView, UIGestureRecognizerDelegate {
        var changed: ((Bool?) -> Void)?
        private(set) lazy var arrows: [UILongPressGestureRecognizer] = [arrow(.leftArrow), arrow(.rightArrow)]

        private func arrow(_ press: UIPress.PressType) -> UILongPressGestureRecognizer {
            let made = UILongPressGestureRecognizer(target: self, action: #selector(heard))
            made.allowedPressTypes = [NSNumber(value: press.rawValue)]
            // a thumb resting on the remote's touch surface is no press
            made.allowedTouchTypes = []
            made.minimumPressDuration = TVMove.hold
            made.cancelsTouchesInView = false
            made.delegate = self
            made.isEnabled = false
            return made
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            for arrow in arrows {
                arrow.view?.removeGestureRecognizer(arrow)
                window?.addGestureRecognizer(arrow)
            }
        }

        @objc private func heard(_ arrow: UILongPressGestureRecognizer) {
            switch arrow.state {
            case .began: changed?(arrow === arrows[1])
            case .ended, .cancelled, .failed: changed?(nil)
            default: break
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
