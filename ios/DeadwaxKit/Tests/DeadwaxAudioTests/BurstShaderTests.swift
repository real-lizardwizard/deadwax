#if canImport(Metal)
@testable import DeadwaxCore
import Foundation
import Metal
import Testing

/// The Burst's shaders (V3d, notes/ios.md "Mac visualizers, V3d: the Burst (16 Dec)"), compiled at run time from Core's
/// source as the App compiles them (MandalaShaderTests' helpers): a remake that moves nothing gives its picture back
/// unflipped; at a turn of 0 and silence the line is centred and of even thickness edge to edge, in both passes; a row
/// 512 long read as index's LINEAR, CLAMP_TO_EDGE texture reads it; and the made worst frame timed at the show's cap.
@Suite struct BurstShaderTests {
    typealias Feed = BurstMotion.Feed
    typealias Show = BurstMotion.Show
    static let names: [String] = ["burstFeed", "burstShow"]
    let device: MTLDevice?, metal: MandalaShaderTests

    init() { (device, metal) = (MTLCreateSystemDefaultDevice(), MandalaShaderTests()) }

    /// A jagged row of sound, 512 long: the Burst's line.
    static let sound: [UInt8] = (0..<512).map { (i: Int) -> UInt8 in UInt8((i * 37 + 11) & 255) }
    /// Silence: every byte the middle.
    static let quiet = [UInt8](repeating: 128, count: 512)

    /// A remake that moves nothing (no flight, no fade, a line too thin to light a pixel) gives its picture back - not
    /// flipped (each remake would flip it otherwise): the picture's red within 1 of 255 (index's 0.002 taken off).
    @Test func aRemakeThatMovesNothingGivesThePictureBack() throws {
        guard let device else { return SpectrographShaderTests.skipped("The Burst's remake drawn") }
        let made = (0..<64 * 64).flatMap { (i: Int) -> [UInt8] in [UInt8((i % 64 * 3 + i / 64 * 61 + 7) & 255), 0, 0, 255] }
        let pipelines = try MandalaShaderTests.made(device, Self.names), from = try MandalaShaderTests.picture(device, 64, 64, made)
        let target = try MandalaShaderTests.picture(device, 64, 64)
        var u = Feed()
        (u.res, u.band) = (SIMD2<Float>(64, 64), Float(0.001))
        let pixels = try metal.drawn(target) { MandalaShaderTests.pass($0, pipelines.feed, into: target, from: from, u, sound: Self.quiet) }
        let worst = stride(from: 0, to: made.count, by: 4).map { (i: Int) -> Int in abs(Int(pixels[i]) - Int(made[i])) }.max() ?? 255
        print("Burst's remake on \(device.name): 64x64, the picture back within \(worst)")
        #expect(worst <= 1)
    }

    /// (Ruled) The line at a turn of 0 and silence, from black, 320 x 200: in every column, edge to edge, its light (the
    /// show's white over a black field, the feed's grey) centred on the middle within a tenth of a pixel, and as much of
    /// it as in every other column, within 1%.
    @Test func theLineIsCentredAndEven() throws {
        guard let device else { return SpectrographShaderTests.skipped("The Burst's line") }
        let pipelines = try MandalaShaderTests.made(device, Self.names), target = try MandalaShaderTests.picture(device, 320, 200)
        let black = try MandalaShaderTests.picture(device, 320, 200, [UInt8](repeating: 0, count: 320 * 200 * 4))
        let go = BurstMotion.Go(rate: 0, rot: 0, swirl: 0, amp: 0.06, turn: 0)
        var show = Show(), feed = Feed()
        (show.res, show.go, show.thin) = (SIMD2<Float>(320, 200), go, Float(0.03))
        (feed.res, feed.go, feed.decay, feed.band) = (SIMD2<Float>(320, 200), go, Float(1), Float(0.03))
        let passes: [(String, [UInt8])] = [
            ("show", try metal.drawn(target) { MandalaShaderTests.pass($0, pipelines.show, into: target, from: black, show, sound: Self.quiet) }),
            ("feed", try metal.drawn(target) { MandalaShaderTests.pass($0, pipelines.feed, into: target, from: black, feed, sound: Self.quiet) })]
        for (name, pixels) in passes {
            var off = 0.0, sums: [Double] = []
            for x in 0..<320 {
                var sum = 0.0, moment = 0.0
                for y in 0..<200 {
                    let light = Double(pixels[(y * 320 + x) * 4])
                    (sum, moment) = (sum + light, moment + Double(y) * light)
                }
                (off, sums) = (Swift.max(off, abs(moment / Swift.max(1, sum) - 99.5)), sums + [sum])
            }
            let spread = ((sums.max() ?? 0) - (sums.min() ?? 0)) / Swift.max(1, sums.max() ?? 0)
            print("Burst's \(name) line on \(device.name): centred within \(off) px, its light alike within \(spread * 100)%, \(sums[0]) a column")
            #expect(off < 0.1 && spread < 0.01 && (sums.min() ?? 0) > 500, "\(name): \(off) px, \(spread)")
        }
    }

    /// The Burst's row, 512 long, as the shader reads it (`row(..., 512)`, through a kernel added after the source) against
    /// GL's LINEAR, CLAMP_TO_EDGE read: texels floor(u x 512 - 0.5) and the next, clamped to 511, mixed. 2,048 places,
    /// both ends included, within 1 of 255.
    @Test func theRowIsReadAsIndexsTexture() throws {
        guard let device, let queue = metal.queue else { return SpectrographShaderTests.skipped("The Burst's row read") }
        let kernel = """
        kernel void lineAt(constant uchar *sound [[buffer(0)]], device float *out [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            out[i] = row(sound, 0, float(i) / 2047.0, 512);
        }
        """
        let library = try MandalaShaderTests.made(device, extra: kernel).library, function = try #require(library.makeFunction(name: "lineAt"))
        let pipeline = try device.makeComputePipelineState(function: function), commands = try #require(queue.makeCommandBuffer())
        let out = try #require(device.makeBuffer(length: 2_048 * 4, options: .storageModeShared)), encoder = try #require(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        Self.sound.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Void in encoder.setBytes(bytes.baseAddress!, length: 512, index: 0) }
        encoder.setBuffer(out, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: 2_048, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let read = UnsafeBufferPointer(start: out.contents().assumingMemoryBound(to: Float.self), count: 2_048)
        var worst = 0.0
        for i in 0..<2_048 {
            let f = Double(i) / 2_047 * 512 - 0.5, t = f.rounded(.down), w = f - t
            let at = { (k: Double) -> Double in Double(Self.sound[Swift.min(511, Swift.max(0, Int(k)))]) }
            worst = Swift.max(worst, abs(Double(read[i]) * 255 - (at(t) * (1 - w) + at(t + 1) * w)))
        }
        print("Burst's row on \(device.name): 2,048 places against GL's linear read, worst \(worst) of 255")
        #expect(worst <= 1)
    }

    /// The made worst frame (V3d's measure): four remakes (the most a frame) at the Burst's capped 1,024 x 663 and the show
    /// with its line at 2,880 x 1,864 (the show's drawable capped), 240 frames: the GPU's time a frame, mean, 99th and
    /// worst printed, and the encoding's CPU time; held to 4 ms (mean) in a release build on this Mac.
    @Test func theWorstFramesTime() throws {
        guard let device, let queue = metal.queue else { return SpectrographShaderTests.skipped("The Burst's GPU time a frame") }
        let pipelines = try MandalaShaderTests.made(device, Self.names), clock = ContinuousClock()
        var pair = [try MandalaShaderTests.picture(device, 1_024, 663), try MandalaShaderTests.picture(device, 1_024, 663)]
        let target = try MandalaShaderTests.picture(device, 2_880, 1_864)
        var feed = Feed(), show = Show(), gpu: [Double] = [], cpu: [Double] = []
        (feed.res, feed.decay, feed.band, show.res) = (SIMD2<Float>(1_024, 663), Float(0.985), Float(0.04), SIMD2<Float>(2_880, 1_864))
        (show.p0, show.p1, show.p2) = (SIMD4<Float>(0.07, 0.05, 0.1, 1), SIMD4<Float>(0.75, 0.52, 0.99, 1), SIMD4<Float>(0.96, 0.93, 1, 1))
        for f in 0..<240 {
            let go = BurstMotion.Go(rate: 0.06, rot: 0.005, swirl: 0.03, amp: 0.3, turn: Float(f) / 50)
            (feed.go, show.go) = (go, go)
            let commands = try #require(queue.makeCommandBuffer())
            let took = clock.measure {
                for _ in 0..<4 {
                    MandalaShaderTests.pass(commands, pipelines.feed, into: pair[1], from: pair[0], feed, sound: Self.sound)
                    pair.swapAt(0, 1)
                }
                MandalaShaderTests.pass(commands, pipelines.show, into: target, from: pair[0], show, sound: Self.sound)
                commands.commit()
            }
            commands.waitUntilCompleted()
            gpu.append((commands.gpuEndTime - commands.gpuStartTime) * 1_000)
            cpu.append(Double(took.components.seconds) * 1_000 + Double(took.components.attoseconds) / 1e15)
        }
        let rest = gpu.dropFirst().sorted(), mean = rest.reduce(0, +) / Double(rest.count), p99 = rest[rest.count * 99 / 100]
        let encode = cpu.dropFirst().reduce(0, +) / Double(cpu.count - 1)
        print("Burst's made worst frame at 2,880x1,864 on \(device.name): GPU " + String(format: "mean %.3f ms, 99th %.3f ms, worst %.3f ms; encoding mean %.3f ms", mean, p99, rest.last ?? 0, encode))
        #if !DEBUG
        if ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] != "true" { #expect(mean < 4 && encode < 4, "GPU mean \(mean), encoding \(encode)") }
        #endif
    }
}
#endif
