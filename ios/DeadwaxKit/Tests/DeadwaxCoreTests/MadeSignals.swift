import Foundation
@testable import DeadwaxCore

/// Made sound for the Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): integer
/// recipes on a seeded LCG - the one ios/scripts/export-visualizer-vectors.cjs uses - so a run on Linux and on the Mac
/// makes the same samples. Clicks are 5 ms of decaying noise; a kick is the prototype's demo's (index.html:176), 160 to
/// 45 Hz in 0.12 s; the bass is the demo's dotted line (steps 0, 3, 6, 8, 11 and 14 of 16 at 112 BPM).
enum MadeSignals {
    static func lcg(_ s: UInt32) -> UInt32 { s &* 1_664_525 &+ 1_013_904_223 }

    /// Noise in -1..<1 from the LCG at `seed`.
    static func noise(_ count: Int, seed: UInt32, amplitude: Float = 1) -> [Float] {
        var s = seed
        return (0..<count).map { (_: Int) -> Float in
            s = lcg(s)
            return Float(Double(s) / 2_147_483_648 - 1) * amplitude
        }
    }

    static func sine(_ hz: Double, amplitude: Double = 0.5, seconds: Double, rate: Double) -> [Float] {
        (0..<Int(seconds * rate)).map { Float(amplitude * sin(2 * Double.pi * hz * Double($0) / rate)) }
    }

    /// A click (5 ms of noise decaying with 1.5 ms) at each beat of `bpm`, from `from` s, each `gain` times 0.8.
    static func clicks(bpm: Double, seconds: Double, rate: Double, from: Double = 0, gain: Float = 1) -> [Float] {
        var out = [Float](repeating: 0, count: Int(seconds * rate))
        let click = noise(Int(0.005 * rate), seed: 7).enumerated().map { (i: Int, v: Float) -> Float in
            v * 0.8 * gain * Float(exp(-Double(i) / rate / 0.0015))
        }
        for j in 0... {
            let at = Int(((from + Double(j) * 60 / bpm) * rate).rounded())
            if at >= out.count { return out }
            for (i, v) in click.enumerated() where at + i < out.count { out[at + i] += v }
        }
        return out
    }

    /// The prototype's demo's kick at `at` frames: a sine sweeping 160 to 45 Hz in 0.12 s, up in 4 ms and down in
    /// 0.26 s, exponentially, as Web Audio's ramps (export-visualizer-vectors.cjs `madeKicks` writes the same).
    static func kick(into out: inout [Float], at from: Int, amplitude: Double, rate: Double) {
        for i in 0..<Int(0.3 * rate) where from + i < out.count {
            out[from + i] = Float(Double(out[from + i]) + kick(i, amplitude: amplitude, rate: rate))
        }
    }

    /// The kick's sample i.
    static func kick(_ i: Int, amplitude: Double, rate: Double) -> Double {
        let r = 45.0 / 160, k = 2 * Double.pi * 160 * 0.12 / log(r), t = Double(i) / rate
        let phase = t <= 0.12 ? k * (pow(r, t / 0.12) - 1) : k * (r - 1) + 2 * Double.pi * 45 * (t - 0.12)
        let env = t < 0.004 ? 0.0001 * pow(9_500, t / 0.004) : t < 0.264 ? 0.95 * pow(0.0001 / 0.95, (t - 0.004) / 0.26) : 0
        return amplitude * env * sin(phase)
    }

    /// The demo's dotted bass at 112 BPM: a 55 Hz saw through a one-pole low pass, each note up in 10 ms and down over
    /// 1.6 sixteenths; with `kick`, the demo's kick on every beat at half the bass's level.
    static func dotted(seconds: Double, rate: Double, kick: Bool) -> [Float] {
        var out = [Float](repeating: 0, count: Int(seconds * rate))
        let sixteenth = 60.0 / 112 / 4, a = 1 - exp(-2 * Double.pi * 400 / rate)
        for step in 0... {
            let from = Int((Double(step) * sixteenth * rate).rounded())
            if from >= out.count { return out }
            if [0, 3, 6, 8, 11, 14].contains(step % 16) {
                var y = 0.0
                for i in 0..<Int(sixteenth * 1.6 * rate) where from + i < out.count {
                    let t = Double(i) / rate, saw = 2 * (55 * t - (55 * t).rounded(.down)) - 1
                    y += a * (saw - y)
                    out[from + i] += Float(0.34 * y * Swift.min(1, t / 0.01) * exp(-t / (sixteenth * 0.5)))
                }
            }
            if kick && step % 4 == 0 { Self.kick(into: &out, at: from, amplitude: 0.17, rate: rate) }
        }
        return out
    }

    /// export-visualizer-vectors.cjs `madeKicks`: 3.5 s at 48 kHz of low noise (the LCG through a one-pole of 0.02)
    /// and a kick each 0.5 s from 0.25 s at each of `kicks`' amplitudes.
    static func kicks(_ kicks: [Double], noise level: Double, rate: Double) -> [Float] {
        var out = [Float](repeating: 0, count: Int(rate * 3.5)), s: UInt32 = 12_345, y = 0.0
        var made = [Double](repeating: 0, count: out.count)
        for i in made.indices {
            s = lcg(s)
            y += 0.02 * (Double(s) / 2_147_483_648 - 1 - y)
            made[i] = y * level
        }
        for (j, a) in kicks.enumerated() {
            let from = Int(JSMath.round((0.25 + 0.5 * Double(j)) * rate))
            for i in 0..<Int(0.3 * rate) { made[from + i] += kick(i, amplitude: a, rate: rate) }
        }
        for i in out.indices { out[i] = Float(made[i]) }
        return out
    }

    static func sum(_ parts: [Float]...) -> [Float] {
        var out = [Float](repeating: 0, count: parts.map(\.count).max() ?? 0)
        for part in parts { for (i, v) in part.enumerated() { out[i] += v } }
        return out
    }
}

/// A long made sound read as VisualTap hands it: the newest 65,536 frames (fewer at first) up to `end`, oldest first,
/// with `since` from the last break at or before `end`, and the rate of the stretch `end` falls in.
struct MadeTap {
    var left: [Float], right: [Float]
    /// where each stretch begins and its rate; a stretch's start is a break
    var stretches: [(from: Int, rate: Double)]
    /// breaks at the same rate (a drop, Listen off and on)
    var breaks: [Int] = []

    init(_ left: [Float], right: [Float]? = nil, rate: Double) {
        (self.left, self.right, stretches) = (left, right ?? left, [(0, rate)])
    }

    var count: Int { left.count }

    func window<T>(to end: Int, _ body: (SoundWindow) -> T) -> T {
        let n = Swift.min(end, VisualTapWindow.frames), last = stretches.last { $0.from < end } ?? stretches[0]
        let broke = Swift.max(last.from, breaks.filter { $0 < end }.max() ?? 0)
        return left.withUnsafeBufferPointer { (l: UnsafeBufferPointer<Float>) -> T in
            right.withUnsafeBufferPointer { (r: UnsafeBufferPointer<Float>) -> T in
                body(SoundWindow(rate: last.rate, left: UnsafeBufferPointer(rebasing: l[end - n..<end]),
                                 right: UnsafeBufferPointer(rebasing: r[end - n..<end]), end: Int64(end),
                                 since: Swift.min(n, end - broke), renderSample: nil, renderHost: nil, received: 0))
            }
        }
    }

    /// Reads it through `reader` at each of `ends`, handing each reading on.
    func read(_ reader: VisualReader, at ends: [Int], _ each: (Int, VisualReading) -> Void = { _, _ in }) {
        for end in ends { each(end, window(to: end) { reader.read($0) }) }
    }

    /// Every `piece` frames from `from` to the end (the last piece cut short).
    func ends(every piece: Int, from: Int = 0, to: Int? = nil) -> [Int] {
        let to = to ?? count
        return Array(stride(from: from + piece, to: to, by: piece)) + [to]
    }
}

/// VisualTap's window, in frames (DeadwaxAudio's `VisualTap.windowFrames`, which Core can't see).
enum VisualTapWindow { static let frames = 65_536 }
