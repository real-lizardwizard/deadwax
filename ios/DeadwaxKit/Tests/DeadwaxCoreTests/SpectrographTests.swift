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
