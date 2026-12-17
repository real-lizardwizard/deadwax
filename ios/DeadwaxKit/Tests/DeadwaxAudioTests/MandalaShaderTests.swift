#if canImport(Metal)
@testable import DeadwaxCore
import Foundation
import Metal
import Testing

/// The Mandala's shaders (V3c, notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)"), compiled at run time from
/// Core's source as the App compiles them, drawn 64 x 64 from made pictures: a remake that moves nothing gives its
/// picture back unflipped; both passes mirror theta onto -theta at 8 mirrors and at 7; the sound's rows read as index's
/// LINEAR, CLAMP_TO_EDGE texture reads them; and the made worst frame timed at the show's cap, 2,880 x 1,864.
@Suite struct MandalaShaderTests {
    typealias Feed = MandalaMotion.Feed
    typealias Show = MandalaMotion.Show
    let device: MTLDevice?, queue: MTLCommandQueue?

    init() { (device, queue) = (MTLCreateSystemDefaultDevice(), MTLCreateSystemDefaultDevice()?.makeCommandQueue()) }

    /// The feed's and the show's pipelines (rgba8Unorm targets), from the source and `extra` (a test's kernel) after it -
    /// the Mandala's, or (V3d) another drawing's named.
    static func made(_ device: MTLDevice, extra: String = "", _ names: [String] = ["mandalaFeed", "mandalaShow"]) throws
        -> (feed: MTLRenderPipelineState, show: MTLRenderPipelineState, library: MTLLibrary) {
        let library = try device.makeLibrary(source: VisualShaders.feedback + extra, options: nil)
        func pipeline(_ name: String) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            (d.vertexFunction, d.fragmentFunction) = (library.makeFunction(name: "mandalaVertex"), library.makeFunction(name: name))
            d.colorAttachments[0].pixelFormat = .rgba8Unorm
            return try device.makeRenderPipelineState(descriptor: d)
        }
        return (try pipeline(names[0]), try pipeline(names[1]), library)
    }

    /// A picture `width` x `height`, its rows top first: `pixels`, or none yet.
    static func picture(_ device: MTLDevice, _ width: Int, _ height: Int, _ pixels: [UInt8]? = nil) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        let made = try #require(device.makeTexture(descriptor: d))
        if let pixels { made.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: pixels, bytesPerRow: width * 4) }
        return made
    }

    /// One pass into `target`, reading `from` with `u` (and, for the feed, `sound`).
    static func pass<U>(_ commands: MTLCommandBuffer, _ pipeline: MTLRenderPipelineState, into target: MTLTexture, from: MTLTexture,
                        _ u: U, sound: [UInt8]? = nil) {
        let d = MTLRenderPassDescriptor()
        (d.colorAttachments[0].texture, d.colorAttachments[0].loadAction, d.colorAttachments[0].storeAction) = (target, .dontCare, .store)
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: d) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentTexture(from, index: 0)
        withUnsafeBytes(of: u) { (bytes: UnsafeRawBufferPointer) -> Void in encoder.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 0) }
        sound?.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Void in encoder.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 1) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    /// The passes `encode` adds, run; `target`'s pixels after (top row first).
    func drawn(_ target: MTLTexture, _ encode: (MTLCommandBuffer) -> Void) throws -> [UInt8] {
        let (w, h) = (target.width, target.height), commands = try #require(queue?.makeCommandBuffer())
        let buffer = try #require(device?.makeBuffer(length: w * h * 4, options: .storageModeShared))
        encode(commands)
        let blit = try #require(commands.makeBlitCommandEncoder())
        blit.copy(from: target, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: w, height: h, depth: 1),
                  to: buffer, destinationOffset: 0, destinationBytesPerRow: w * 4, destinationBytesPerImage: w * h * 4)
        blit.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        #expect(commands.status == .completed, "\(String(describing: commands.error))")
        return [UInt8](UnsafeBufferPointer(start: buffer.contents().assumingMemoryBound(to: UInt8.self), count: w * h * 4))
    }

    /// A 64 x 64 picture whose every pixel differs from its mirror's and its neighbours'.
    static let made64: [UInt8] = (0..<64 * 64).flatMap { (i: Int) -> [UInt8] in [UInt8(i % 64 * 4), UInt8(i / 64 * 4), UInt8((i * 37) & 255), 255] }
    /// Two jagged rows of sound, the waveform's and the rings'.
    static let sound: [UInt8] = (0..<512).map { (i: Int) -> UInt8 in UInt8(i < 256 ? (i * 37 + 11) & 255 : (255 - i * 3) & 255) }

    /// A remake that moves nothing (no bend, no decay, no cut, nothing stamped) gives its picture back - not flipped: the
    /// picture's rows are read at 1 - y, as Metal's run down (each remake would flip it otherwise). Within 1 of 255.
    @Test func aRemakeThatMovesNothingGivesThePictureBack() throws {
        guard let device else { return SpectrographShaderTests.skipped("The Mandala's remake drawn") }
        let pipelines = try Self.made(device), from = try Self.picture(device, 64, 64, Self.made64), target = try Self.picture(device, 64, 64)
        var u = Feed()
        (u.res, u.thin) = (SIMD2<Float>(64, 64), Float(0.02))
        let pixels = try drawn(target) { Self.pass($0, pipelines.feed, into: target, from: from, u, sound: Self.sound) }
        let worst = zip(pixels, Self.made64).map { abs(Int($0) - Int($1)) }.max() ?? 255
        print("Mandala's remake on \(device.name): 64x64, the picture back within \(worst)")
        #expect(worst <= 1)
    }

    /// Mirrors by form: each pass's pixel at theta is its pixel at -theta (rows y and 63 - y of a square), within 1 of 255,
    /// at 8 mirrors and at 7 (an even count can pass by its own symmetry) - the show from a made picture bent every way,
    /// faded between two counts too, and the feed's stamps from black.
    @Test(arguments: [8, 7]) func thetaMirrorsMinusTheta(mirrors: Int) throws {
        guard let device else { return SpectrographShaderTests.skipped("The Mandala's mirrors") }
        let pipelines = try Self.made(device), picture = try Self.picture(device, 64, 64, Self.made64)
        let black = try Self.picture(device, 64, 64, [UInt8](repeating: 0, count: 64 * 64 * 4))
        let bend = MandalaMotion.Bend(zoom: 0.97, rot: 0.3, swirl: 0.5, petal: 0.2, ripple: 0.1, time: 1, n: Float(mirrors))
        var show = Show(), mixed = Show(), feed = Feed()
        (show.res, show.bend, show.na, show.nb) = (SIMD2<Float>(64, 64), bend, Float(mirrors), Float(mirrors))
        (mixed.res, mixed.bend, mixed.na, mixed.nb) = (SIMD2<Float>(64, 64), bend, Float(mirrors), Float(6))
        mixed.mix = 0.5
        (feed.res, feed.bend, feed.decay, feed.thin) = (SIMD2<Float>(64, 64), bend, Float(0.97), Float(0.05))
        let made: [Float] = [0.4, 0.2, 1, 0.55, 0.25, 0.3, 1, 0.6, 0.2, 1]
        (feed.waveR, feed.waveAmp, feed.waveGain, feed.specAmp, feed.polyR) = (made[0], made[1], made[2], made[3], made[4])
        (feed.polyA, feed.polyGain, feed.dotR, feed.dotA, feed.dotGain) = (made[5], made[6], made[7], made[8], made[9])
        feed.c0 = SIMD4<Float>(1, 0.2, 0.1, 1)
        feed.c1 = SIMD4<Float>(0.1, 0.9, 0.3, 1)
        feed.c2 = SIMD4<Float>(0.2, 0.3, 1, 1)
        let target = try Self.picture(device, 64, 64)
        let passes: [(String, [UInt8])] = [
            ("show", try drawn(target) { Self.pass($0, pipelines.show, into: target, from: picture, show) }),
            ("show mid-fade", try drawn(target) { Self.pass($0, pipelines.show, into: target, from: picture, mixed) }),
            ("feed", try drawn(target) { Self.pass($0, pipelines.feed, into: target, from: black, feed, sound: Self.sound) })]
        for (name, pixels) in passes {
            var worst = 0, lit = 0
            for y in 0..<32 {
                for x in 0..<64 {
                    for c in 0..<3 {
                        let a = Int(pixels[(y * 64 + x) * 4 + c]), b = Int(pixels[((63 - y) * 64 + x) * 4 + c])
                        (worst, lit) = (Swift.max(worst, abs(a - b)), lit + (a > 40 ? 1 : 0))
                    }
                }
            }
            print("Mandala's \(name) at \(mirrors) mirrors on \(device.name): theta against -theta within \(worst), \(lit) bright")
            #expect(worst <= 1 && lit > 100, "\(name) at \(mirrors): \(worst)")
        }
    }

    /// (V3c's review) The middle: atan2 at exactly (0, 0) is the GPU's to answer, so the shaders' angle is 0 there
    /// (`angle`). Feed and show at 65 x 65 - the centre texel the very middle - from a picture dark at the middle and
    /// brighter outward: the centre no brighter than the brightest of its eight neighbours plus 1 of 255, each channel.
    @Test func theMiddleIsNoBrighterThanAroundIt() throws {
        guard let device else { return SpectrographShaderTests.skipped("The Mandala's middle") }
        let rings = (0..<65 * 65).flatMap { (i: Int) -> [UInt8] in
            let dx = Double(i % 65 - 32), dy = Double(i / 65 - 32)
            let v = UInt8(Swift.min(255, Int((dx * dx + dy * dy).squareRoot() * 8)))
            return [v, v, v, 255]
        }
        let pipelines = try Self.made(device), picture = try Self.picture(device, 65, 65, rings), target = try Self.picture(device, 65, 65)
        let bend = MandalaMotion.Bend(zoom: 0.97, rot: 0.3, swirl: 0.5, petal: 0.2, ripple: 0.1, time: 1, n: 8)
        var show = Show(), feed = Feed()
        (show.res, show.bend, show.na, show.nb, show.mix) = (SIMD2<Float>(65, 65), bend, Float(6), Float(8), Float(0.5))
        (feed.res, feed.bend, feed.decay, feed.thin) = (SIMD2<Float>(65, 65), bend, Float(1), Float(0.05))
        let made: [Float] = [0.4, 0.2, 1, 0.55, 0.25, 0.3, 1]
        (feed.waveR, feed.waveAmp, feed.waveGain, feed.specAmp) = (made[0], made[1], made[2], made[3])
        (feed.polyR, feed.polyA, feed.polyGain) = (made[4], made[5], made[6])
        (feed.c0, feed.c1, feed.c2) = (SIMD4<Float>(1, 0.2, 0.1, 1), SIMD4<Float>(0.1, 0.9, 0.3, 1), SIMD4<Float>(0.2, 0.3, 1, 1))
        let passes: [(String, [UInt8])] = [
            ("show", try drawn(target) { Self.pass($0, pipelines.show, into: target, from: picture, show) }),
            ("feed", try drawn(target) { Self.pass($0, pipelines.feed, into: target, from: picture, feed, sound: Self.sound) })]
        let around: [(Int, Int)] = [(31, 31), (32, 31), (33, 31), (31, 32), (33, 32), (31, 33), (32, 33), (33, 33)]
        for (name, pixels) in passes {
            var over = -255
            for c in 0..<3 {
                let lit = { (x: Int, y: Int) -> Int in Int(pixels[(y * 65 + x) * 4 + c]) }
                over = Swift.max(over, lit(32, 32) - (around.map { (at: (Int, Int)) -> Int in lit(at.0, at.1) }.max() ?? 0))
            }
            print("Mandala's \(name) on \(device.name): the middle against its brightest neighbour \(over) of 255")
            #expect(over <= 1, "\(name): \(over)")
        }
    }

    /// The sound's rows as the shader reads them (`row`, through a kernel added after the source) against index's texture
    /// read as GL's LINEAR, CLAMP_TO_EDGE: at u, texels floor(u x 256 - 0.5) and the next, clamped, mixed - each row on its
    /// own (index reads only at v = 0.25 and 0.75, the rows' centres: never between them). 1,024 places, both ends
    /// included, within 1 of 255.
    @Test func theRowsAreReadAsIndexsTexture() throws {
        guard let device else { return SpectrographShaderTests.skipped("The Mandala's rows read") }
        let kernel = """
        kernel void rowsAt(constant uchar *sound [[buffer(0)]], device float *out [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            float u = float(i) / 1023.0; out[i] = row(sound, 0, u, 256); out[1024 + i] = row(sound, 256, u, 256);
        }
        """
        let library = try Self.made(device, extra: kernel).library, function = try #require(library.makeFunction(name: "rowsAt"))
        let pipeline = try device.makeComputePipelineState(function: function), commands = try #require(queue?.makeCommandBuffer())
        let out = try #require(device.makeBuffer(length: 2_048 * 4, options: .storageModeShared)), encoder = try #require(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        Self.sound.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Void in encoder.setBytes(bytes.baseAddress!, length: 512, index: 0) }
        encoder.setBuffer(out, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: 1_024, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let read = UnsafeBufferPointer(start: out.contents().assumingMemoryBound(to: Float.self), count: 2_048)
        var worst = 0.0
        for row in 0..<2 {
            for i in 0..<1_024 {
                let f = Double(i) / 1_023 * 256 - 0.5, t = f.rounded(.down), w = f - t
                let at = { (k: Double) -> Double in Double(Self.sound[row * 256 + Swift.min(255, Swift.max(0, Int(k)))]) }
                worst = Swift.max(worst, abs(Double(read[row * 1_024 + i]) * 255 - (at(t) * (1 - w) + at(t + 1) * w)))
            }
        }
        print("Mandala's rows on \(device.name): 2 x 1,024 places against GL's linear read, worst \(worst) of 255")
        #expect(worst <= 1)
    }

    /// The made worst frame (V3c's measure): three remakes at the capped 2,048 x 1,280 and the show mid-fade (two looks)
    /// at 2,880 x 1,864 (the show's drawable capped, the App's FeedbackHost.longest), 240 frames: the GPU's time a frame,
    /// mean, 99th and worst printed, and the encoding's CPU time; held to 4 ms (mean) in a release build on this Mac (not
    /// on GitHub's virtual one).
    @Test func theWorstFramesTime() throws {
        guard let device, let queue else { return SpectrographShaderTests.skipped("The Mandala's GPU time a frame") }
        let pipelines = try Self.made(device), clock = ContinuousClock()
        var pair = [try Self.picture(device, 2_048, 1_280), try Self.picture(device, 2_048, 1_280)]
        let target = try Self.picture(device, 2_880, 1_864)   // (V3c) FeedbackHost.longest at full screen, as the app draws
        var feed = Feed(), show = Show(), gpu: [Double] = [], cpu: [Double] = []
        let made: [Float] = [0.967, 0.012, 0.35, 0.15, 0.8, 0.12, 1, 0.2, 0.6]   // a remake that stamps all three
        (feed.res, feed.decay, feed.thin, feed.waveR, feed.waveAmp) = (SIMD2<Float>(2_048, 1_280), made[0], made[1], made[2], made[3])
        (feed.waveGain, feed.polyR, feed.polyGain, feed.dotR, feed.dotGain) = (made[4], made[5], made[6], made[7], made[8])
        (show.res, show.na, show.nb, show.mix, show.fade) = (SIMD2<Float>(2_880, 1_864), Float(6), Float(8), Float(0.5), Float(0.98))
        for f in 0..<240 {
            (feed.bend, show.bend) = (MandalaMotion.Bend(zoom: 0.96, rot: 0.01, swirl: 0.02, petal: 0.01, ripple: 0.02, time: Float(f) / 10, n: 8),
                                      MandalaMotion.Bend(zoom: 0.98, rot: 0.005, swirl: 0.01, petal: 0, ripple: 0.01, time: Float(f) / 10, n: 8))
            let commands = try #require(queue.makeCommandBuffer())
            let took = clock.measure {
                for _ in 0..<3 {
                    Self.pass(commands, pipelines.feed, into: pair[1], from: pair[0], feed, sound: Self.sound)
                    pair.swapAt(0, 1)
                }
                Self.pass(commands, pipelines.show, into: target, from: pair[0], show)
                commands.commit()
            }
            commands.waitUntilCompleted()
            gpu.append((commands.gpuEndTime - commands.gpuStartTime) * 1_000)
            cpu.append(Double(took.components.seconds) * 1_000 + Double(took.components.attoseconds) / 1e15)
        }
        let rest = gpu.dropFirst().sorted(), mean = rest.reduce(0, +) / Double(rest.count), p99 = rest[rest.count * 99 / 100]
        let encode = cpu.dropFirst().reduce(0, +) / Double(cpu.count - 1)
        print("Mandala's made worst frame at 2,880x1,864 on \(device.name): GPU " + String(format: "mean %.3f ms, 99th %.3f ms, worst %.3f ms; encoding mean %.3f ms", mean, p99, rest.last ?? 0, encode))
        #if !DEBUG
        if ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] != "true" { #expect(mean < 4 && encode < 4, "GPU mean \(mean), encoding \(encode)") }
        #endif
    }
}
#endif
