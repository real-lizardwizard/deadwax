#if canImport(Metal)
import DeadwaxCore
import Foundation
import Metal
import Testing

/// The Spectrograph's shader (V3b, notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16 Dec)"),
/// compiled at run time from Core's source as the App compiles it (ruled, way A: `makeLibrary(source:options:)`), then
/// drawn 64x64 from fixed inputs, and timed a frame at 2,560x1,600. Here because Core's tests run on Linux too; skipped
/// only where GitHub's runner has no Metal device.
@Suite struct SpectrographShaderTests {
    let device: MTLDevice?

    init() { device = MTLCreateSystemDefaultDevice() }

    /// (V3b's review) No Metal device: skipped, saying so, on GitHub's runner alone - anywhere else a missing device fails.
    static func skipped(_ test: String) {
        #expect(ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] == "true", "no Metal device on this Mac")
        print("\(test): skipped, for want of a Metal device on GitHub's runner")
    }

    /// The picture's byte at column `c`, in the upper half or the lower: each column of the 64 drawn its own.
    static func byte(_ c: Int, upper: Bool) -> UInt8 { UInt8((c * 3 + (upper ? 128 : 0)) & 255) }

    /// The pipeline, the picture (2,048 x 512, every column its own and its two halves apart) and an identity ramp (red
    /// up, green down).
    func made(_ device: MTLDevice) throws -> (MTLRenderPipelineState, MTLTexture, MTLTexture) {
        let library = try device.makeLibrary(source: VisualShaders.spectrograph, options: nil), d = MTLRenderPipelineDescriptor()
        (d.vertexFunction, d.fragmentFunction) = (library.makeFunction(name: "spectrographVertex"), library.makeFunction(name: "spectrographFragment"))
        d.colorAttachments[0].pixelFormat = .rgba8Unorm
        let pipeline = try device.makeRenderPipelineState(descriptor: d)
        let pd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: 2_048, height: 512, mipmapped: false)
        let rd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 256, height: 1, mipmapped: false)
        let picture = try #require(device.makeTexture(descriptor: pd)), ramp = try #require(device.makeTexture(descriptor: rd))
        // typed: inline, `withBytes:` takes the closure as the deprecated optional flatMap's, and is handed arrays' addresses
        let bytes: [UInt8] = (0..<512 * 2_048).map { Self.byte($0 % 2_048, upper: $0 / 2_048 >= 256) }
        let identity: [UInt8] = (0..<256).flatMap { (i: Int) -> [UInt8] in [UInt8(i), UInt8(255 - i), 0, 255] }
        picture.replace(region: MTLRegionMake2D(0, 0, 2_048, 512), mipmapLevel: 0, withBytes: bytes, bytesPerRow: 2_048)
        ramp.replace(region: MTLRegionMake2D(0, 0, 256, 1), mipmapLevel: 0, withBytes: identity, bytesPerRow: 1_024)
        return (pipeline, picture, ramp)
    }

    /// One frame drawn into a `width` x `height` target with `u`: its GPU seconds, and (when `read`) its pixels.
    func draw(_ device: MTLDevice, _ made: (MTLRenderPipelineState, MTLTexture, MTLTexture), width: Int, height: Int,
              u: SIMD2<Float>, read: Bool) throws -> (gpu: Double, pixels: [UInt8]) {
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        (td.usage, td.storageMode) = (.renderTarget, .private)
        let target = try #require(device.makeTexture(descriptor: td)), queue = try #require(device.makeCommandQueue())
        let buffer = try #require(device.makeBuffer(length: width * height * 4, options: .storageModeShared))
        let pass = MTLRenderPassDescriptor()
        (pass.colorAttachments[0].texture, pass.colorAttachments[0].loadAction, pass.colorAttachments[0].storeAction) = (target, .clear, .store)
        let commands = try #require(queue.makeCommandBuffer()), encoder = try #require(commands.makeRenderCommandEncoder(descriptor: pass))
        var u = u
        encoder.setRenderPipelineState(made.0)
        encoder.setFragmentTexture(made.1, index: 0)
        encoder.setFragmentTexture(made.2, index: 1)
        encoder.setFragmentBytes(&u, length: MemoryLayout<SIMD2<Float>>.size, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        if read, let blit = commands.makeBlitCommandEncoder() {
            blit.copy(from: target, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: width, height: height, depth: 1),
                      to: buffer, destinationOffset: 0, destinationBytesPerRow: width * 4, destinationBytesPerImage: width * height * 4)
            blit.endEncoding()
        }
        commands.commit()
        commands.waitUntilCompleted()
        #expect(commands.status == .completed, "\(String(describing: commands.error))")
        let pixels = read ? [UInt8](UnsafeBufferPointer(start: buffer.contents().assumingMemoryBound(to: UInt8.self), count: width * height * 4)) : []
        return (commands.gpuEndTime - commands.gpuStartTime, pixels)
    }

    /// 64 x 64 with the span 64 columns and the newest at 40 (u.x a whole number of columns, so every pixel samples one
    /// column's centre): pixel x is column 40 - 64 + x, wrapped round the picture's end; its top half the picture's upper
    /// rows; through the ramp, the picture's byte (its place on a 256-wide ramp, within 2).
    @Test func theShaderCompilesAndDrawsTheColumnsInPlace() throws {
        guard let device else { return Self.skipped("The Spectrograph's shader drawn") }
        let (_, pixels) = try draw(device, try made(device), width: 64, height: 64, u: SIMD2(40.0 / 2_048, 64.0 / 2_048), read: true)
        var worst = 0.0
        for y in 0..<64 {
            for x in 0..<64 {
                let b = Double(Self.byte((40 - 64 + x + 2_048) % 2_048, upper: y < 32)), p = Swift.min(255, Swift.max(0, b - 0.5 + b / 255))
                let at = (y * 64 + x) * 4
                worst = Swift.max(worst, abs(Double(pixels[at]) - p), abs(Double(pixels[at + 1]) - (255 - p)), Double(pixels[at + 2]), abs(Double(pixels[at + 3]) - 255))
            }
        }
        print("Spectrograph shader on \(device.name): 64x64 drawn, worst \(worst) from the picture's column through the ramp")
        #expect(worst <= 2, "worst \(worst)")
    }

    /// GPU time a frame at 2,560 x 1,600 (the widest span), 240 frames with the newest moving on 1 or 2 columns: mean, 99th and
    /// worst printed; held to 4 ms (mean and 99th) in a release build on this Mac (not on GitHub's virtual one).
    @Test func theGPUTimeAFrame() throws {
        guard let device else { return Self.skipped("The Spectrograph's GPU time a frame") }
        let made = try made(device)
        var times: [Double] = []
        for f in 0..<240 {
            let u = SIMD2<Float>(Float((Double(f * 3 / 2 % 2_048) - 0.5) / 2_048), Float(SpectrographColumn.widest / 2_048))
            times.append(try draw(device, made, width: 2_560, height: 1_600, u: u, read: false).gpu * 1_000)
        }
        let rest = times.dropFirst().sorted(), mean = rest.reduce(0, +) / Double(rest.count), p99 = rest[rest.count * 99 / 100]
        print("Spectrograph GPU time a frame at 2,560x1,600 on \(device.name): " + String(format: "mean %.3f ms, 99th %.3f ms, worst %.3f ms", mean, p99, rest.last ?? 0))
        #if !DEBUG
        if ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] != "true" { #expect(mean < 4 && p99 < 4, "mean \(mean), 99th \(p99)") }
        #endif
    }
}
#endif
