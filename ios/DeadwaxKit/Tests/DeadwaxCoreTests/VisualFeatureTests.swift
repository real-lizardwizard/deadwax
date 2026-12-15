import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): the timbre on made sound -
/// noise noisy, tones tonal, brightness rising with pitch - and silence inventing nothing.
@Suite struct VisualFeatureTests {
    /// The reading after `sound`, read a tenth of a second at a time.
    static func reading(_ sound: [Float], rate: Double = 48_000) -> VisualReading {
        let tap = MadeTap(sound, rate: rate), reader = VisualReader()
        var last = VisualReading()
        tap.read(reader, at: tap.ends(every: Int(rate / 10))) { last = $1 }
        return last
    }

    /// Pink noise: the LCG's white through Paul Kellet's filter (-3 dB an octave).
    static func pink(seconds: Double, rate: Double = 48_000) -> [Float] {
        var b = [Double](repeating: 0, count: 7)
        return MadeSignals.noise(Int(seconds * rate), seed: 99).map { (w: Float) -> Float in
            let white = Double(w)
            b[0] = 0.99886 * b[0] + white * 0.0555179; b[1] = 0.99332 * b[1] + white * 0.0750759
            b[2] = 0.96900 * b[2] + white * 0.1538520; b[3] = 0.86650 * b[3] + white * 0.3104856
            b[4] = 0.55000 * b[4] + white * 0.5329522; b[5] = -0.7616 * b[5] - white * 0.0168980
            let out = b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + white * 0.5362
            b[6] = white * 0.115926
            return Float(out * 0.11)
        }
    }

    @Test func noiseIsNoisyAndTonesAreTonal() {
        let white = Self.reading(MadeSignals.noise(96_000, seed: 3, amplitude: 0.5)), pink = Self.reading(Self.pink(seconds: 2))
        let sine = Self.reading(MadeSignals.sine(440, seconds: 2, rate: 48_000))
        let chord = Self.reading(MadeSignals.sum(MadeSignals.sine(261.63, amplitude: 0.2, seconds: 2, rate: 48_000),
                                                 MadeSignals.sine(329.63, amplitude: 0.2, seconds: 2, rate: 48_000),
                                                 MadeSignals.sine(392.0, amplitude: 0.2, seconds: 2, rate: 48_000)))
        print("Visual noisiness: white \(white.noisy), pink \(pink.noisy), a sine \(sine.noisy), a chord \(chord.noisy)")
        #expect(white.noisy >= 0.9 && pink.noisy >= 0.7 && sine.noisy <= 0.1 && chord.noisy <= 0.3)
    }

    @Test func brightnessRisesWithPitch() {
        let bright = [100.0, 300, 1_000, 3_000, 5_000].map { Self.reading(MadeSignals.sine($0, seconds: 2, rate: 48_000)).bright }
        print("Visual brightness, sines at 100 Hz to 5 kHz: \(bright)")
        #expect(bright[0] < 0.2 && bright[4] > 0.999)
        #expect(zip(bright, bright.dropFirst()).allSatisfy { $0 < $1 || $1 > 0.999 })
    }

    /// Ruled: under the -95 dB gate brightness and noisiness HOLD (the prototype let silence read as noisy).
    @Test func silenceInventsNothing() {
        let rate = 48_000.0, tap = MadeTap(MadeSignals.sum(Self.pink(seconds: 4), MadeSignals.clicks(bpm: 120, seconds: 4, rate: rate),
                                                            [Float](repeating: 0, count: Int(rate * 20))), rate: rate)
        let reader = VisualReader()
        var readings: [Int: VisualReading] = [:]
        tap.read(reader, at: tap.ends(every: 4_800)) { readings[$0] = $1 }
        let loud = readings[192_000]!, early = readings[216_000]!, late = readings[tap.count]!
        let letGo = readings.keys.sorted().first { $0 > 192_000 && !readings[$0]!.locked }.map { Double($0) / rate - 4 }
        print("Visual silence: at 4 s \(loud); at 4.5 s \(early); at 20 s \(late); the tempo let go \(letGo ?? -1) s into it")
        #expect(loud.level > 0.5 && loud.locked)
        #expect(early.bright == late.bright && early.noisy == late.noisy, "held under the gate")
        #expect(late.level < 0.001 && late.punch < 0.001 && !late.locked && late.confidence == 0)
        for r in readings.values {
            #expect([r.level, r.bright, r.noisy, r.low, r.mid, r.high, r.punch].allSatisfy { $0.isFinite })
            #expect(r.bpm.isFinite && r.beat.isFinite && r.confidence.isFinite)
        }
    }
}
