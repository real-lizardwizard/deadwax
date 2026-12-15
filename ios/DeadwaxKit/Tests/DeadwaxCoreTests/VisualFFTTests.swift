import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): the FFT held to the Web
/// Audio spec's formulas, the sizes to their table, and the bands to where a sine lands.
@Suite struct VisualFFTTests {
    /// The spec's AnalyserNode, written out plainly: Blackman, the DFT with 1/N, |X[k]|.
    static func spec(_ x: [Float], _ k: Int) -> Double {
        let n = Double(x.count)
        var re = 0.0, im = 0.0
        for (j, v) in x.enumerated() {
            let w = 0.42 - 0.5 * cos(2 * Double.pi * Double(j) / n) + 0.08 * cos(4 * Double.pi * Double(j) / n)
            let a = -2 * Double.pi * Double(k) * Double(j) / n
            (re, im) = (re + Double(v) * w * cos(a), im + Double(v) * w * sin(a))
        }
        return (re * re + im * im).squareRoot() / n
    }

    static func transform(_ x: [Float]) -> [Float] {
        let fft = SoundFFT(size: x.count)
        for (i, v) in x.enumerated() { fft.input[i] = v }
        fft.transform()
        return Array(fft.power)
    }

    @Test func theFFTIsTheSpecsTransform() {
        for n in [4, 64, 128, 256, 512, 1_024] {
            let x = MadeSignals.noise(n, seed: UInt32(n)), power = Self.transform(x)
            #expect(power.count == n / 2)
            let worst = (0..<n / 2).map { abs(Double(power[$0]).squareRoot() - Swift.max(1e-7, Self.spec(x, $0))) }.max() ?? 1
            #expect(worst < 1e-5, "N = \(n): \(worst) at worst")
        }
    }

    @Test func aBinCentredSineReadsAsTheSpecSaysAndSilenceReadsMinus140() {
        for amplitude in [1.0, 0.1, 0.001] {
            let x = (0..<2_048).map { Float(amplitude * sin(2 * Double.pi * 100 * Double($0) / 2_048)) }
            let db = 10 * log10(Double(Self.transform(x)[100]))
            #expect(abs(db - 20 * log10(0.21 * amplitude)) < 0.01, "\(amplitude): \(db) dB")
        }
        let silent = Self.transform([Float](repeating: 0, count: 2_048))
        #expect(silent.allSatisfy { 10 * log10(Double($0)) > -140.001 && 10 * log10(Double($0)) < -139.999 })
    }

    @Test func sizesScaleWithTheRateByPowersOfTwo() {
        let table: [(rate: Double, scale: Double, short: Int, long: Int)] = [
            (8_000, 0.25, 512, 2_048), (11_025, 0.25, 512, 2_048), (22_050, 0.5, 1_024, 4_096), (32_000, 0.5, 1_024, 4_096),
            (44_100, 1, 2_048, 8_192), (48_000, 1, 2_048, 8_192), (64_000, 1, 2_048, 8_192), (88_200, 2, 4_096, 16_384),
            (96_000, 2, 4_096, 16_384), (176_400, 4, 8_192, 32_768), (192_000, 4, 8_192, 32_768),
            (352_800, 4, 8_192, 32_768), (384_000, 4, 8_192, 32_768),
        ]
        for row in table {
            let s = SoundSizes(rate: row.rate)
            #expect((s.scale, s.short, s.long) == (row.scale, row.short, row.long), "\(row.rate)")
            // ten minutes of hops: each ends on a whole frame, a hop's length within a frame of rate / 100, none lost
            var last: Int64 = 0, lengths = Set<Int64>()
            for k in Int64(1)...60_000 { (_, last) = (lengths.insert(s.hop(k) - last), s.hop(k)) }
            #expect(last == Int64(row.rate * 600), "\(row.rate)")
            #expect(lengths.isSubset(of: [Int64(row.rate / 100), Int64((row.rate / 100).rounded(.up))]), "\(row.rate): \(lengths)")
        }
        // 22.05 kHz isn't whole: the half rounds up
        #expect((1...4).map { SoundSizes(rate: 22_050).hop($0) } == [221, 441, 662, 882])
    }

    @Test func the48And96KHzFamiliesShareTheirBands() {
        #expect(SoundBands(rate: 48_000, size: 2_048) == SoundBands(rate: 96_000, size: 4_096))
        #expect(SoundBands(rate: 48_000, size: 2_048) == SoundBands(rate: 192_000, size: 8_192))
        #expect(SoundBands(rate: 44_100, size: 2_048) == SoundBands(rate: 176_400, size: 8_192))
        let bands = SoundBands(rate: 48_000, size: 2_048)
        #expect(bands.first[0] == 1 && bands.past[39] == 683 && abs(bands.edges[40] - 16_000 / 23.4375) < 1e-9)
        // past the Nyquist at 22.05 kHz the top bands are capped to nothing, and read 0 rather than the prototype's NaN
        let low = SoundBands(rate: 22_050, size: 1_024), power = UnsafeMutableBufferPointer<Float>.allocate(capacity: 512)
        defer { power.deallocate() }
        power.initialize(repeating: 1)
        #expect(low.past[39] <= low.first[39] && low.mean(39, power) == 0 && low.mean(0, power) == 1)
    }

    @Test func aSineLandsInItsBandAtEveryRate() {
        for rate in [44_100.0, 48_000, 88_200, 96_000, 176_400, 192_000] {
            let sizes = SoundSizes(rate: rate), bands = SoundBands(rate: rate, size: sizes.short), fft = SoundFFT(size: sizes.short)
            for b in [1, 4, 9, 15, 22, 29, 36, 39] {
                let hz = 30 * pow(16_000.0 / 30, (Double(b) + 0.5) / 40)
                for i in 0..<sizes.short { fft.input[i] = Float(0.5 * sin(2 * Double.pi * hz * Double(i) / rate)) }
                fft.transform()
                let levels = (0..<40).map { bands.mean($0, fft.power) }, loudest = levels.indices.max { levels[$0] < levels[$1] }!
                // below about 300 Hz a band is a bin or two wide, overlapping the next (buildBands' own): the loudest
                // band there is one holding the sine's nearest bin; above, it is the sine's own band
                let nearest = Int((hz * Double(sizes.short) / rate).rounded())
                #expect(b >= 15 ? loudest == b : bands.first[loudest] <= nearest && nearest < bands.past[loudest],
                        "\(rate): \(Int(hz)) Hz in band \(b), the loudest \(loudest)")
            }
        }
    }
}
