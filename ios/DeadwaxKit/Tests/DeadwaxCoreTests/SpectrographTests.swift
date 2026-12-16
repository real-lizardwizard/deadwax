import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' Spectrograph, V3b (notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16
/// Dec)"): its columns and ramps held to the approved prototype's own (Fixtures/visualizer/visualizer-vectors.json), its
/// scroll stopped by a pause, its span kept clear of the columns being written, its readout, and its shader's source.
@Suite struct SpectrographTests {
    let fixture: JSONValue

    init() throws { fixture = try Fixtures.json("visualizer/visualizer-vectors.json") }

    /// `buildRows` and `feedSpec` frame by frame: each frame's columns and head equal, each kept column within 1 of 255
    /// at every row (the prototype's dB went through a Float32Array; these through a Float power) - and nearly all equal.
    @Test func theColumnsAreFeedSpec() throws {
        let runs = fixture["spectrograph"]?.array ?? []
        #expect(runs.count == 5)
        for run in runs {
            let rate = run["rate"]?.double ?? 0, long = Int(run["long"]?.double ?? 0), fps = run["fps"]?.double ?? 0
            var columns = SpectrographColumn(rate: rate, long: long, log: run["scale"]?.string == "log")
            let power = UnsafeMutableBufferPointer<Float>.allocate(capacity: long / 2)
            defer { power.deallocate() }
            var (kept, apart, unequal) = (0, 0, 0)
            for (f, frame) in (run["frames"]?.array ?? []).enumerated() {
                for (i, db) in VisualDrawingTests.madeBarsDb(f, long / 2, 0).enumerated() { power[i] = Float(pow(10, Swift.max(-140, Double(db)) / 10)) }
                columns.feed(power, dt: 1 / fps)
                let want = VisualVectorTests.numbers(frame)
                #expect(Double(columns.added) == want[0] && Double(columns.head) == want[1], "\(Int(rate)) Hz at \(fps) fps, frame \(f)")
                guard let shown = frame.array?.last?.string else { continue }
                let bytes = try #require(Data(base64Encoded: shown))
                kept += 1
                apart = zip(columns.column, bytes).reduce(apart) { Swift.max($0, abs(Int($1.0) - Int($1.1))) }
                unequal += zip(columns.column, bytes).filter { $0 != $1 }.count
            }
            print("Spectrograph columns at \(Int(rate)) Hz, \(run["scale"]?.string ?? ""), \(Int(fps)) fps: \(unequal) of \(kept * 512) bytes 1 apart")
            #expect(kept >= 6 && apart <= 1 && unequal <= kept * 2, "\(Int(rate)) Hz \(run["scale"]?.string ?? ""): \(unequal) bytes 1 apart in \(kept) columns")
        }
    }

    @Test func theRampsAreRamp() throws {
        let rows = fixture["ramps"]?.array ?? []
        #expect(rows.count == 10)
        let names: [String: SpectrographColumn.Ramp] = ["magma": .magma, "purple": .purple, "ice": .ice, "grey": .grey, "cover": .cover]
        for row in rows {
            let colours = (row["colours"]?.array ?? []).map { VisualVectorTests.numbers($0) }.map { CoverColours.RGB($0[0], $0[1], $0[2]) }
            let first: [CoverColours.RGB] = [[192, 132, 252], [244, 114, 182], [125, 211, 252]]   // the page's COVER before any cover
            let ramp = try #require(names[row["name"]?.string ?? ""])
            let want = try #require(Data(base64Encoded: row["rgba"]?.string ?? "")).map { $0 }
            #expect(SpectrographColumn.ramp(SpectrographColumn.stops(ramp, cover: colours.isEmpty ? first : colours)) == want, "\(ramp) \(colours)")
        }
    }

    /// A pause stops the scroll: through VisualFrame, at 60 and 120 Hz, sound and then 5 s with nothing new (the window as
    /// it was at 60, none at 120) - from 0.1 s on (one frame allowed) no column is added and the head stands; sound again
    /// adds Speed's columns once more.
    @Test(arguments: [60.0, 120.0]) func aPauseStopsTheScroll(fps: Double) {
        let piece = Int(48_000 / fps), dt = 1 / fps, firm = Int((0.1 * fps).rounded(.up)) + 1
        let tap = MadeTap(MadeSignals.noise(96_000, seed: 9, amplitude: 0.5), rate: 48_000), frame = VisualFrame()
        for end in stride(from: piece, through: 48_000, by: piece) { tap.window(to: end) { frame.read($0, shows: 0, dt: dt, shown: .spectrograph) } }
        var head = -1, moved: [Int] = []
        for f in 1...Int(5 * fps) {
            if fps == 60 { tap.window(to: 48_000) { frame.read($0, shows: 0, dt: dt, shown: .spectrograph) } } else { frame.read(nil, shows: 0, dt: dt, shown: .spectrograph) }
            if f == firm { head = frame.columns?.head ?? -1 }
            if f > firm && (frame.columns?.added != 0 || frame.columns?.head != head) { moved.append(f) }
        }
        #expect(head >= 0 && moved.isEmpty, "at \(fps) Hz: moved at \(moved.prefix(3)) of \(moved.count) frames")
        var added = 0
        for end in stride(from: 48_000 + piece, through: 72_000, by: piece) {
            tap.window(to: end) { frame.read($0, shows: 0, dt: dt, shown: .spectrograph) }
            added += frame.columns?.added ?? 0
        }
        #expect(added >= 44 && added <= 46 && frame.columns?.column.contains { $0 > 0 } == true, "at \(fps) Hz: \(added) columns in the half second after")
    }

    /// The span's cap (ruled): at any width, the columns a frame samples - from its left edge's (the linear filter's lower
    /// texel there) to the newest - never reach the next 24 written (three frames in flight at 8 each), whatever the head.
    @Test func theSpanNeverReachesTheColumnsBeingWritten() {
        let w = SpectrographColumn.width
        var columns = SpectrographColumn(rate: 48_000, long: 8_192)
        for points in stride(from: 1.0, through: 6_000, by: 7.25) {
            columns.feed(nil, dt: 0.037)
            let u = columns.shader(points: points)
            // the left edge's place as the shader reckons it, in Float and unwrapped: the oldest texel the filter reads
            // there, and how far behind the head it is - the next 24 written are the head and the 23 after, so 2,048 -
            // 24 behind it at most
            let oldest = Int((Double(u.x - u.y) * Double(w) - 0.5).rounded(.down)), behind = columns.head - oldest
            #expect(behind <= w - SpectrographColumn.most * 3, "\(points) pt at head \(columns.head): the oldest read \(behind) behind it")
        }
        #expect(SpectrographColumn(rate: 48_000, long: 8_192).shader(points: 4_000).y == Float(2_016.0 / 2_048))
    }

    /// (Review round) The span's newest end: at every head, 0 included (wrapped through the shader's fract), u.x is the
    /// newest column's centre (head - 0.5), and the right edge's pixels, at 1x and 2x, read texels up to head - 1 and
    /// never `head` itself - the column the next frame writes while this one may still be on the GPU.
    @Test func theNewestEndIsTheNewestColumnsCentre() {
        let w = SpectrographColumn.width
        var columns = SpectrographColumn(rate: 48_000, long: 8_192), heads = Set<Int>(), wrong: [String] = []
        for _ in 0...w {
            let head = columns.head
            heads.insert(head)
            for points in [300.0, 1_280, 2_016, 3_000] {
                let u = columns.shader(points: points)
                if Double(u.x) * Double(w) != Double(head) - 0.5 || Double(u.x - u.x.rounded(.down)) * Double(w) != Double((head + w - 1) % w) + 0.5 {
                    wrong.append("u.x \(u.x) at head \(head)")
                }
                for scale in [1.0, 2.0] {
                    // the right-most pixel's centre, unwrapped as the shader reckons it in Float; the linear filter's upper texel
                    let uv = Float(1 - 0.5 / (points * scale)), at = Double(u.x - (1 - uv) * u.y) * Double(w)
                    let newest = Int((at - 0.5).rounded(.down)) + 1
                    if newest > head - 1 { wrong.append("\(points) pt at \(scale)x, head \(head): reads texel \(newest)") }
                }
            }
            columns.feed(nil, dt: 1, speed: 1)
        }
        #expect(heads.count == w && wrong.isEmpty, "\(wrong.prefix(3)) of \(wrong.count)")
    }

    /// (Review round) The cap of 8 columns a frame, as a frame of 0.5 s and of 3 s feeds it: 8 added and the head on by 8, the
    /// rest dropped as index's `spAcc -= floor` drops it - the frames after at 1/60 s add 1 or 2 again, never a backlog.
    @Test(arguments: [0.5, 3.0]) func aLongFrameAddsEightAndDropsTheRest(dt: Double) {
        var columns = SpectrographColumn(rate: 48_000, long: 8_192)
        columns.feed(nil, dt: 1.0 / 60)
        let before = columns.head
        columns.feed(nil, dt: dt)
        #expect(columns.added == 8 && columns.head == (before + 8) % SpectrographColumn.width, "\(columns.added) added")
        var after: [Int] = []
        for _ in 0..<4 {
            columns.feed(nil, dt: 1.0 / 60)
            after.append(columns.added)
        }
        #expect(after.allSatisfy { $0 == 1 || $0 == 2 } && after.reduce(0, +) <= 6, "after: \(after)")
    }

    /// (Review round) A new rate's picture begins with its own sound: the last song loud noise at 48 kHz, the next silence
    /// at 44.1 kHz, the cut held at the break for the output's latency (50 ms, the render 12 ms ahead) - and not one column
    /// of the new rate's picture is lit by the last song's sound.
    @Test func aNewRatesPictureBeginsWithItsOwnSound() {
        let b = 96_000
        var tap = MadeTap(MadeSignals.noise(b, seed: 11, amplitude: 0.8) + [Float](repeating: 0, count: 88_200), rate: 48_000)
        tap.stretches.append((b, 44_100))
        let frame = VisualFrame()
        frame.latency = 0.05
        var (old, new, lit) = (0, 0, 0)
        for f in 0..<120 {
            let shows = UInt64(f) * 16_666_667
            tap.window(to: 50_000 + 800 * f) { (w: SoundWindow) -> Void in
                let timed = SoundWindow(rate: w.rate, left: w.left, right: w.right, end: w.end, since: w.since, renderSample: nil,
                                        renderHost: shows + 12_000_000, received: 0)
                frame.read(timed, shows: shows, dt: 1.0 / 60, shown: .spectrograph)
            }
            guard let c = frame.columns, c.added > 0 else { continue }
            if c.rate == 48_000 { old += 1 } else if c.column.contains(where: { $0 > 0 }) { lit += 1 } else { new += 1 }
        }
        #expect(old > 40 && new > 40 && lit == 0, "\(old) frames of the last song's, \(new) of the new rate's, \(lit) of them lit")
    }

    /// (Review round) A return to the Spectrograph carries on where it stopped: frames of the Spectrum between leave its
    /// columns as they were - the head where it was, nothing remade - and the next frame of its own goes on from there.
    @Test func aReturnCarriesOnWhereItStopped() {
        let tap = MadeTap(MadeSignals.noise(96_000, seed: 3, amplitude: 0.5), rate: 48_000), frame = VisualFrame()
        for end in stride(from: 800, through: 24_000, by: 800) { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrograph) } }
        let stopped = frame.columns?.head ?? -1
        for end in stride(from: 24_800, through: 48_000, by: 800) { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrum) } }
        #expect(frame.columns?.head == stopped && stopped > 30)
        tap.window(to: 48_800) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrograph) }
        let added = frame.columns?.added ?? 0
        #expect(added >= 1 && frame.columns?.head == stopped + added, "head \(frame.columns?.head ?? -1) after \(stopped)")
    }

    @Test func theReadoutIsTipAt() {
        let columns = SpectrographColumn(rate: 48_000, long: 8_192), power = UnsafeMutableBufferPointer<Float>.allocate(capacity: 4_096)
        defer { power.deallocate() }
        power.initialize(repeating: 1e-14)
        power[75] = 1e-3   // 440 Hz is bin 75.09 of 5.86 Hz
        #expect(columns.readout(440, power) == "440 Hz · A4 · -30 dB")
        #expect(columns.readout(1_234.5, power) == "1.23 kHz · D♯6 · silent")
        #expect(columns.readout(27.5, nil) == "28 Hz · A0 · silent")
        #expect(columns.readout(19.9, power) == nil && columns.readout(20_000.5, power) == nil)
    }

    /// The shader's source, pinned where it is kept (it is compiled and drawn by DeadwaxAudioTests' SpectrographShaderTests).
    @Test func theShaderIsIndexs() {
        let s = VisualShaders.spectrograph
        #expect(s.contains("vertex Place spectrographVertex(uint id [[vertex_id]])") && s.contains("fragment float4 spectrographFragment("))
        #expect(s.contains("p.uv = a * 0.5 + 0.5;") && s.contains("float2(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0)"))
        #expect(s.contains("picture.sample(wrap, float2(fract(u.x - (1.0 - in.uv.x) * u.y), in.uv.y)).r"))
        #expect(s.contains("constexpr sampler wrap(filter::linear, s_address::repeat, t_address::clamp_to_edge);"))
        #expect(s.contains("return ramp.sample(edge, float2(v, 0.5));") && !s.contains("#include \"") && !s.contains("[[function_constant"))
    }
}
