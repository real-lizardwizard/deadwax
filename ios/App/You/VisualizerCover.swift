import DeadwaxAudio
import DeadwaxCore
import SwiftUI
import UIKit

/// Listen's one owner (notes/ios.md "Mac visualizers, V3a"): Debug's switch or the cover keeps it on, written to the tap
/// only here, while the app is in front. With Debug's comparison for the Wave (check 1222).
@MainActor @Observable final class VisualAsks {
    static let shared = VisualAsks()
    var debug = false
    var cover = false
    var prototypeSpan = false
    /// (V3c) Beat Offset, in ms: added to the latency every drawing is placed by (the cover's `place`); 0 at each start.
    var offset = 0
    /// (V4b, notes/ios.md "Mac visualizers, V4b: the options (17 Dec)") The options and the row's open, kept on this Mac
    /// as each changes - while a slider is held, as it is let go: the drawings read them here, Debug's too.
    var options = VisualOptions.read(UserDefaults.standard.data(forKey: VisualOptions.key)) { didSet { keep() } }
    var holding = false { didSet { keep() } }
    var wave: VisualFrame.Shown { .wave(prototypeSpan: prototypeSpan, twoLines: options.twoLines) }
    /// (V4c, notes/ios.md "Mac visualizers, V4c") Full screen's bare picture: the strip, the title strip and the player bar
    /// gone (VisualCover.bare). And the pointer over the picture - where it last moved to and when, nil off it - told by the
    /// cover's hover and the Spectrograph's own, whichever fires.
    var bare = false
    @ObservationIgnored var pointer: (at: CGPoint, when: Date)?

    func apply(_ tap: VisualTap?, active: Bool) { tap?.listening = active && (debug || cover) }
    private func keep() { if !holding { UserDefaults.standard.set(options.data, forKey: VisualOptions.key) } }

    /// (V4c) A hover over the picture, in the window's space: a move (half a point or more) brings the bars back at once.
    func hovered(_ phase: HoverPhase) {
        guard case .active(let at) = phase else { pointer = nil; return }
        if let was = pointer?.at, abs(was.x - at.x) < 0.5, abs(was.y - at.y) < 0.5 { return }
        pointer = (at, Date())
        show(bare: false)
    }

    /// (V4c) The bars going or coming back, with no fade under Reduce Motion - the pointer hidden as they go, until it moves.
    func show(bare now: Bool) {
        guard now != bare else { return }
        if now { Platform.hidePointerUntilMoved() }
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut(duration: 0.25)) { bare = now }
    }
}

extension View {
    /// (V4c) Gone from full screen's bare picture but kept for its keys (1 to 5, Esc), as DeselectKey is: no height,
    /// transparent (so no hits), not VoiceOver's.
    func bared(_ bare: Bool) -> some View { gone(bare).accessibilityHidden(bare) }
    /// (V4c's review) The height and the opacity alone: the title strip's, hidden from VoiceOver by itself always.
    func gone(_ bare: Bool) -> some View { frame(height: bare ? 0 : nil, alignment: .top).opacity(bare ? 0 : 1) }
}

/// Settings > This Mac > Debug > Visualizer > Show Visualizer… (V3a, checks 1220-1225): the window covered by Spectrum,
/// Wave and (V3b, checks 1232-1238) the Spectrograph (keys 1, 2 and 3, Esc back) at the prototype's defaults, (V3c,
/// checks 1239-1247) the Mandala on key 4 and (V3d, checks from 1249) the Burst on key 5, Beat Offset on their bar. Play
/// and pause work over it (the menus'). Mac only. (V4a - notes/ios.md "Mac visualizers, V4a: the button", checks from
/// 1258) And the frame's (`debug` false): the same drawings and hosts over DesktopFrame's page, from the bar's button or
/// ⌥⌘V, opening on the drawing last shown there (kept on this Mac), its keys aside while typing or under a sheet, Escape
/// through MacFrame.escape. Beat offset and opening on Spectrum are Debug's alone. The names a strip, Done a button.
/// (V4b, checks from 1272) The frame's has Options left of Done: the shown drawing's options in a row under the strip.
/// (V4c, checks from 1285) And words when it can't draw, and the bars gone in full screen with the pointer at rest.
struct VisualizerCover: View {
    let debug: Bool
    @Environment(PlayerModel.self) private var player
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var tab: Int
    @State private var drawn = VisualDrawn()
    @State private var asks = VisualAsks.shared
    /// (V3b's review) The Spectrograph's Metal, as long as the cover: made as it opens (the shader compiled then, off the
    /// main thread), handed to each page of key 3 - so a return to 3 finds the picture as it was left.
    @State private var metal: SpectrographHost?
    /// (V3c) The Mandala's Metal, the same way; and its bar's readout of the latency and the hold, on the 0.25 s loop.
    @State private var mandala: FeedbackHost?
    @State private var burst: FeedbackHost?   // (V3d) the Burst's, its own (@State takes one name a line)
    @State private var heard = ""
    @State private var words: String?   // (V4c) over the picture, on the 0.25 s loop
    @State private var deaf = false   // (V4c) the output can't be heard: the ground and the words alone
    @State private var reading = false   // (V4c) VoiceOver on: the loop's copy of the view can't read it now
    /// (V4a) The frame's drawing last shown, kept on this Mac: Debug's never reads or writes it.
    static let kept = "macVisualizerDrawing"

    init(debug: Bool) {
        self.debug = debug
        let kept = UserDefaults.standard.integer(forKey: Self.kept)   // (V4c) never the Mandala or the Burst under Reduce Motion
        _tab = State(initialValue: debug ? 0 : VisualCover.opening(kept, reduceMotion: UIAccessibility.isReduceMotionEnabled))
    }

    var body: some View {
        let keys = debug || !(TextEditing.shared.typing || MacRefresh.shared.sheetUp)   // (V4a) the frame's 1-5 stand aside
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: -1) {   // (V4a) the bar's joined strip
                    ForEach(Array(["Spectrum", "Wave", "Spectrograph", "Mandala", "Burst"].enumerated()), id: \.offset) { (i: Int, name: String) in
                        Button(name) { tab = i }.pressedBy(Character("\(i + 1)"), keys).zIndex(tab == i ? 1 : 0)
                            .buttonStyle(MacStripButtonStyle(place: i == 0 ? .first : i == 4 ? .last : .middle, on: tab == i))
                            .accessibilityAddTraits(tab == i ? .isSelected : [])   // (V4a's review) as the bar's strip
                    }
                }.fixedSize()
                Spacer()
                if debug && tab >= 3 {   // (V3c) on the beat's tabs alone (V3d: 4 and 5) - (V4a) and in Debug's alone
                    ViewThatFits(in: .horizontal) {   // (V3d, ruled) where the bar is short the readout goes first, never Done or a name
                        HStack(alignment: .firstTextBaseline) {   // the readout on the stepper's words' baseline
                            beat
                            Text(heard).font(Typeface.readout(.caption))
                        }
                        beat
                    }
                }
                if !debug {   // (V4b) no key, no menu item
                    Button("Options") { asks.options.open.toggle() }.buttonStyle(DWButtonStyle(kind: asks.options.open ? .on : .normal)).fixedSize()
                        .accessibilityAddTraits(asks.options.open ? .isSelected : [])   // VoiceOver: lit while the row shows
                }
                Button("Done") { if debug { dismiss() } else { navigation.macVisualizer = false } }.buttonStyle(DWButtonStyle()).fixedSize()
                    .escapeCloses(keys && (debug || MacFrame.escape(typing: TextEditing.shared.typing, visualizer: true,
                                                                    selected: Platform.selectionLetsGo, panel: navigation.macPanel) == .visualizer))
            }
            .foregroundStyle(.white)
            .padding(12)
            .bared(!debug && asks.bare)
            if !debug && asks.options.open {
                VisualizerOptionsRow(tab: tab, playing: player.isPlaying, morph: { drawn.feeds.mandala.morphNow() }, asks: asks)
            }
            ZStack {
                if deaf {
                    VisualDrawn.ground   // (V4c) no picture under the words: readable over anything
                } else if tab == 2, let metal {
                    SpectrographPage(drawn: drawn, host: metal, tap: { player.visualTap })   // Metal's, drawn at the display's rate by its own view
                } else if tab == 3, let mandala {
                    VisualMetal(host: mandala, tap: { player.visualTap }, longest: FeedbackHost.longest)   // (V3c) Metal's too, capped
                } else if tab == 4, let burst {
                    VisualMetal(host: burst, tap: { player.visualTap }, longest: FeedbackHost.longest)   // (V3d) the same cap
                } else {
                    TimelineView(.animation) { (time: TimelineViewDefaultContext) in
                        Canvas { (g: inout GraphicsContext, size: CGSize) in
                            drawn.frame(at: time.date, tap: player.visualTap, shown: tab == 1 ? asks.wave : .spectrum)
                            if tab == 0 { drawn.spectrum(&g, size) } else { drawn.wave(&g, size) }
                        }
                    }
                }
                if let words {   // (V4c) in the middle of the picture's own room, the Options row's taken
                    Text(words).font(Typeface.Look.text(.field)).foregroundStyle(DWPalette.t2).multilineTextAlignment(.center).padding(24)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .global) { (phase: HoverPhase) -> Void in asks.hovered(phase) }
        }
        .background(VisualDrawn.ground)
        .onAppear {
            asks.cover = true
            if metal == nil { metal = SpectrographHost(drawn: drawn, tap: { player.visualTap }) }
            if mandala == nil { mandala = FeedbackHost(drawn: drawn, tap: { player.visualTap }, kind: .mandala) }
            if burst == nil { burst = FeedbackHost(drawn: drawn, tap: { player.visualTap }, kind: .burst) }
        }
        .onDisappear {
            asks.cover = false; asks.apply(player.visualTap, active: phase == .active)
            (asks.bare, asks.pointer) = (false, nil)
            ScreenAwake.keep(false, for: .visualizer)
        }
        .task(id: phase) {
            while !Task.isCancelled {
                asks.apply(player.visualTap, active: phase == .active)
                place()
                look()
                try? await Task.sleep(for: .seconds(0.25))
            }
        }
        // (V4c) the display kept on while the frame's is up, in front and playing - (its review) not under the can't-hear words
        .onChange(of: !debug && phase == .active && player.isPlaying && !deaf, initial: true) { (_: Bool, on: Bool) -> Void in
            ScreenAwake.keep(on, for: .visualizer)
        }
        .onChange(of: player.isPlaying) { look() }   // a pause: the bars and the words at once
        .onChange(of: voiceOver, initial: true) { (_: Bool, on: Bool) -> Void in reading = on; look() }
        .onChange(of: asks.offset) { place() }   // at once, not up to 0.25 s later
        .onChange(of: tab) { if !debug { UserDefaults.standard.set(tab, forKey: Self.kept) }; look() }
        .onChange(of: player.engineState.key) { drawn.feeds.reader.reset() }   // (V3c) each song read afresh, as Debug's
        .task(id: player.current?.track.coverArt) { let colours = await coverColours(); if !Task.isCancelled { drawn.colours = colours } }
    }

    /// Beat Offset's stepper: -120 to +120 ms, 10 ms a step.
    private var beat: some View { Stepper("Beat offset \(asks.offset) ms", value: $asks.offset, in: -120...120, step: 10).fixedSize() }

    /// The ear behind the window's renderHost - the output's own latency (renderHost is past the IO buffer) and (V3c) Beat
    /// Offset, one number for every drawing - set here alone; and the bar's readout of the latency and the hold.
    private func place() {
        let out = AudioSessionController.latency() - AudioSessionController.ioBuffer()
        drawn.feeds.latency = out + Double(asks.offset) / 1_000
        heard = "Latency \(Int((out * 1_000).rounded())) ms \u{00B7} Held \(Int((drawn.feeds.held * 1_000).rounded())) ms"
    }

    /// (V4c) On the 0.25 s loop, never a frame - the frame's alone: the words over the picture, the output's that can't be
    /// heard first; and whether the bars go.
    private func look() {
        guard !debug else { return }
        let shown: [VisualFrame.Shown] = [.spectrum, asks.wave, .spectrograph, .mandala, .burst]
        let cant = VisualTapWords.cantHear(player.visualStatus())
        let waits = drawn.feeds.blank(shown[tab]) && !player.isPlaying ? VisualTapWords.waits : nil
        if words != cant ?? waits || deaf != (cant != nil) { (deaf, words) = (cant != nil, cant ?? waits) }
        let free = VisualCover.bare(fullScreen: Platform.fullScreen, inFront: phase == .active, playing: player.isPlaying,
                                    rested: VisualCover.rest, options: asks.options.open || cant != nil, holding: asks.holding,
                                    sheet: MacRefresh.shared.sheetUp, voiceOver: reading)   // all but the rest; the words as the row
        if phase != .active { asks.pointer = nil }   // (V4c's review) back in front, a move over the picture first
        if !free, let p = asks.pointer { asks.pointer = (p.at, Date()) }   // the 3 s once nothing else keeps the bars
        let rested: Double? = asks.pointer.map { (p: (at: CGPoint, when: Date)) -> Double in Date().timeIntervalSince(p.when) }
        asks.show(bare: free && (rested ?? 0) >= VisualCover.rest)
    }

    /// The song's cover drawn at 64 x 64 (its middle square), read by Core's CoverColours - Purple with none.
    private func coverColours() async -> [CoverColours.RGB] {
        guard let id = player.current?.track.coverArt, let client = server.client,
              let image = await CoverCache.shared.load(client: client, id: id, size: CoverSize.row)?.cgImage
        else { return CoverColours.purple }
        let (w, h) = (Double(image.width), Double(image.height)), k = 64 / min(w, h)
        var px = [UInt8](repeating: 0, count: 64 * 64 * 4)
        px.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) -> Void in
            CGContext(data: raw.baseAddress, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(image, in: CGRect(x: (64 - w * k) / 2, y: (64 - h * k) / 2, width: w * k, height: h * k))
        }
        return CoverColours.of(px)
    }
}

/// The cover's drawing: Core's VisualFrame (one read a frame, placed at what the ear hears, the shown one's feed), the
/// colours and the frame clock - a class, so nothing is copied a frame.
@MainActor final class VisualDrawn {
    static let ground = Color(red: 9 / 255, green: 8 / 255, blue: 13 / 255)
    /// Made at the first frame: each redraw of Debug makes a VisualDrawn that SwiftUI throws away (it keeps the first).
    lazy var feeds: VisualFrame = { let made = VisualFrame(); made.secondsPerTick = Self.tick; return made }()
    static let tick: Double = { var base = mach_timebase_info_data_t(); mach_timebase_info(&base); return Double(base.numer) / Double(base.denom) / 1e9 }()
    var colours = CoverColours.purple { didSet { (feeds.mandala.colours, feeds.burst.colours) = (colours, colours) } }
    private var last: Date?

    func frame(at date: Date, tap: VisualTap?, shown: VisualFrame.Shown) {
        let dt = last.map { min(0.1, max(0.001, date.timeIntervalSince($0))) } ?? 1.0 / 60
        (last, feeds.options) = (date, VisualAsks.shared.options)
        var read = false
        _ = tap?.latest { (w: SoundWindow) -> Void in
            read = true
            // shown about a frame after it is drawn (Core Animation's next refresh)
            feeds.read(w, shows: mach_absolute_time() + UInt64(min(dt, 0.034) / feeds.secondsPerTick), dt: dt, shown: shown)
        }
        if !read { feeds.read(nil, shows: 0, dt: dt, shown: shown) }
    }

    /// Across a drawing, left to right: `stops` (the cover's three unless given) at `alpha`.
    private func across(_ x0: Double, _ x1: Double, _ alpha: Double, _ stops: [CoverColours.RGB]? = nil) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: (stops ?? colours).map { Color(red: $0.x / 255, green: $0.y / 255, blue: $0.z / 255).opacity(alpha) }),
                        startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x1, y: 0))
    }

    /// The Spectrum (index.html:403-440): Smooth, one line through the levels, its corners a little rounded - or (V4b)
    /// Bars, each a slot's rectangle on whole pixels - in its Colour, with or without its Peaks.
    func spectrum(_ g: inout GraphicsContext, _ size: CGSize) {
        guard let bars = feeds.bars else { return }
        let (w, h, n, padX, foot, room) = (size.width, size.height, bars.now.count, 18.0, 26.0, 16.0)
        let tall = h - foot - room, base = room + tall, slot = (w - 2 * padX) / Double(n)
        let (o, d) = (feeds.options, g.environment.displayScale), paint = VisualOptions.across(o.spectrumColour, cover: colours)
        for k in 1...4 { g.fill(Path(CGRect(x: padX, y: (room + tall * Double(4 - k) / 4).rounded(), width: w - 2 * padX, height: 1)), with: .color(.white.opacity(0.055))) }
        if o.bars {   // index.html:416-422: each as bright as it is loud, its cap 2 pt over it
            let full = across(padX, w - padX, 1, paint)
            for b in 0..<n {
                let (x, width) = VisualOptions.bar(b, of: n, across: w, scale: d), v = Double(bars.now[b]), high = max(1, v * tall)
                var bar = g
                bar.opacity = 0.6 + 0.4 * v
                bar.fill(Path(CGRect(x: x, y: base - high, width: width, height: high)), with: full)
                guard o.peaks && bars.cap[b] > 0.012 else { continue }
                g.fill(Path(CGRect(x: x, y: ((base - Double(bars.cap[b]) * tall) * d).rounded() / d - 2, width: width, height: 2)), with: .color(.white.opacity(0.85)))
            }
        } else { smooth(&g, size, bars, o.peaks, paint, padX: padX, room: room, tall: tall, slot: slot) }
        g.fill(Path(CGRect(x: padX, y: base, width: w - 2 * padX, height: 1)), with: .color(.white.opacity(0.14)))
        for f in [50.0, 100, 200, 500, 1_000, 2_000, 5_000, 10_000] where f < (bars.slices.last?.f ?? 0) * 1.02 {
            g.draw(Self.mark(f >= 1_000 ? "\(Int(f / 1_000)) kHz" : "\(Int(f)) Hz"),
                   at: CGPoint(x: padX + (w - 2 * padX) * log(f / 32) / log(bars.top / 32), y: h - foot / 2))
        }
    }

    private func smooth(_ g: inout GraphicsContext, _ size: CGSize, _ bars: SpectrumBars, _ peaks: Bool, _ paint: [CoverColours.RGB],
                        padX: Double, room: Double, tall: Double, slot: Double) {
        let (w, n, base) = (size.width, bars.now.count, room + tall)
        func curve(_ v: [Float], closed: Bool) -> Path {
            let y = { (b: Int) in base - max(0.004, Double(0.14 * v[max(0, b - 1)] + 0.72 * v[b] + 0.14 * v[min(n - 1, b + 1)])) * tall }
            let x = { (b: Int) in padX + (Double(b) + 0.5) * slot }, t = 0.26
            var p = Path()
            p.addLines([CGPoint(x: padX, y: closed ? base : y(0)), CGPoint(x: padX, y: y(0)), CGPoint(x: x(0), y: y(0))])
            for b in 1..<n - 1 {
                let (vx, vy) = (x(b), y(b))
                p.addLine(to: CGPoint(x: vx + (x(b - 1) - vx) * t, y: vy + (y(b - 1) - vy) * t))
                p.addQuadCurve(to: CGPoint(x: vx + (x(b + 1) - vx) * t, y: vy + (y(b + 1) - vy) * t), control: CGPoint(x: vx, y: vy))
            }
            for end in [CGPoint(x: x(n - 1), y: y(n - 1)), CGPoint(x: w - padX, y: y(n - 1))] + (closed ? [CGPoint(x: w - padX, y: base)] : []) { p.addLine(to: end) }
            return p
        }
        let body = curve(bars.now, closed: true), top = curve(bars.now, closed: false)
        let round = { (width: Double) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        g.fill(body, with: across(padX, w - padX, 0.62, paint))
        g.drawLayer { (layer: inout GraphicsContext) -> Void in
            layer.clip(to: body)
            layer.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Self.ground.opacity(0), Self.ground.opacity(0.82)]), startPoint: CGPoint(x: 0, y: room), endPoint: CGPoint(x: 0, y: base)))
        }
        var lit = g
        lit.blendMode = .plusLighter
        lit.stroke(top, with: across(padX, w - padX, 0.22, paint), style: round(10))
        lit.stroke(top, with: across(padX, w - padX, 1, paint), style: round(2.4))
        if peaks { g.stroke(curve(bars.cap, closed: false), with: .color(.white.opacity(0.38)), style: round(1)) }
    }

    /// The Wave (index.html:541-590): its trail, then the line in three widening glows and a thin white core - (V4b)
    /// Purple and By Sound one colour across, their glows the plain line's (:583-585), no core.
    func wave(_ g: inout GraphicsContext, _ size: CGSize) {
        let (w, h) = (size.width, size.height), p = WaveTrace.points, one = feeds.sound
        let plain = { (c: CoverColours.RGB, a: Double) in GraphicsContext.Shading.color(Color(red: c.x.rounded(.down) / 255, green: c.y.rounded(.down) / 255, blue: c.z.rounded(.down) / 255).opacity(a)) }
        g.fill(Path(CGRect(x: 0, y: (h / 2).rounded(), width: w, height: 1)), with: .color(.white.opacity(0.05)))
        guard let trace = feeds.trace else { return }
        var lit = g
        lit.blendMode = .plusLighter
        let placings: [(Double, Double)] = trace.lines == 2 ? [(0.29, 0.5), (0.71, 0.5)] : [(0.5, 1.0)]
        for (line, place) in placings.enumerated() {
            let (at, scale) = place
            let amp = h * 0.4 * scale, y0 = h * at, x = { (k: Int) in Double(k) / Double(p) * w }
            trace.trail(line) { (shape: UnsafeMutableBufferPointer<Float>, alpha: Double) -> Void in
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y0 - Double(shape[0]) * amp))
                for k in stride(from: 2, through: p, by: 2) { path.addLine(to: CGPoint(x: x(k), y: y0 - Double(shape[k]) * amp)) }
                let shading: GraphicsContext.Shading
                if let one { shading = plain(one, alpha) } else { shading = across(0, w, alpha) }
                lit.stroke(path, with: shading, style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
            }
            let d = trace.line(line), y = { (k: Int) in y0 - Double(d[k]) * amp }
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y(0)))
            for k in 1..<p { path.addQuadCurve(to: CGPoint(x: (x(k) + x(k + 1)) / 2, y: (y(k) + y(k + 1)) / 2), control: CGPoint(x: x(k), y: y(k))) }
            path.addLine(to: CGPoint(x: w, y: y(p)))
            let glows: [(Double, GraphicsContext.Shading)]
            if let one {
                glows = [(14.0, plain(one, 0.16)), (6, plain(one, 0.34)), (2.2, plain(pointwiseMin(one + [60, 70, 20], [255, 255, 255]), 0.95))]
            } else {
                glows = [(14.0, across(0, w, 0.16)), (6, across(0, w, 0.36)), (2.2, across(0, w, 1)), (0.9, .color(.white.opacity(0.35)))]
            }
            for (width, shading) in glows {
                lit.stroke(path, with: shading, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            if trace.lines == 2 { g.draw(Self.mark(line == 0 ? "L" : "R"), at: CGPoint(x: 10, y: Double(line) * h / 2 + 16), anchor: .leading) }
        }
    }

    /// The prototype's marks: 11 px mono, #a8a8bc.
    static func mark(_ words: String) -> Text { Text(words).font(Typeface.readout(.caption2)).foregroundStyle(Color(red: 168 / 255, green: 168 / 255, blue: 188 / 255)) }
}
