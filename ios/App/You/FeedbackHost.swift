import DeadwaxAudio
import DeadwaxCore
import MetalKit

/// A feedback drawing's Metal: the Mandala's (notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)", checks
/// 1239-1247) or (V3d, "Mac visualizers, V3d: the Burst (16 Dec)", checks from 1249) the Burst's, by `kind`. Index's two
/// pictures (index.html:678-753, :804-866), each remade from the other on the motion's clock (its feeds) and shown every
/// frame (its show), capped at the drawing's own size (the Mandala's 2,048 a side, the Burst's 1,024). A new size keeps
/// the picture (index's go black): a remake makes the new pair and reads the old picture into it - about 20 pairs a
/// second (`pairEvery`, ruled: the Mandala's 1/20 s clock gave that free, the Burst's 1/60 s would make one a frame, each
/// another resample of the picture), a pause none - and until then the show stretches the old. The cover's, as long as
/// it is open: a return to its key finds the picture as it was left. Three frames in flight, as the Spectrograph's; per
/// frame it makes nothing of its own (Metal's command buffer and the completion handler's context, one each).
@MainActor final class FeedbackHost: NSObject, VisualMetalHost {
    /// (Ruled) the show's drawable at most 2,880 pixels on its longer side: this Mac's panel at full screen, where a scaled
    /// mode's backing (3,840 x 2,486) made the show draw 9.5 Mpx for 5.4 on the screen. The pictures stay at their own.
    static let longest: CGFloat = 2_880
    /// (V3d, ruled) a new pair no sooner than this, in seconds, after the last one made (`madeAt`, the system's uptime); the first at once
    static let pairEvery = 0.046   // (the review, ruled) 0.05 s less 4 ms: frames land just either side of 0.05 s by uptime, so about half of 60 Hz's 3-frame gaps were refused
    let drawn: VisualDrawn, device: MTLDevice?, kind: VisualFrame.Shown   // .mandala or (V3d) .burst
    var tap: () -> VisualTap?
    private let queue: MTLCommandQueue?, inFlight = DispatchSemaphore(value: 3), remake = MTLRenderPassDescriptor(), times: GPUFrameTimes
    private var feed: MTLRenderPipelineState?, show: MTLRenderPipelineState?
    /// the pair, the size it is made at, and the picture shown - one of the pair, or the old size's until a remake
    private var pair: [MTLTexture] = [], size = (0, 0), shown: MTLTexture?, madeAt = -Double.infinity
    /// the sound until a window brings some: the middle
    private let quiet = [UInt8](repeating: 128, count: 512)

    init(drawn: VisualDrawn, tap: @escaping () -> VisualTap?, kind: VisualFrame.Shown) {
        let device = MTLCreateSystemDefaultDevice()
        (self.drawn, self.tap, self.device, self.kind, queue) = (drawn, tap, device, kind, device?.makeCommandQueue())
        times = kind == .burst ? GPUFrameTimes.burst : GPUFrameTimes.mandala
        super.init()
        (remake.colorAttachments[0].loadAction, remake.colorAttachments[0].storeAction) = (.dontCare, .store)
        guard let device else { times.said("No Metal here"); return }
        Task.detached(priority: .userInitiated) { [times] in
            let made = Self.compile(device, burst: kind == .burst, times)
            await MainActor.run { (self.feed, self.show) = made }
        }
    }

    /// Core's two shaders compiled at run time, off the main thread: the feed into the pictures, the show onto the screen.
    nonisolated static func compile(_ device: MTLDevice, burst: Bool, _ times: GPUFrameTimes) -> (MTLRenderPipelineState?, MTLRenderPipelineState?) {
        let library = try? device.makeLibrary(source: VisualShaders.feedback, options: nil)
        func pipeline(_ name: String, _ format: MTLPixelFormat) -> MTLRenderPipelineState? {
            let made = MTLRenderPipelineDescriptor()
            (made.vertexFunction, made.fragmentFunction) = (library?.makeFunction(name: "mandalaVertex"), library?.makeFunction(name: name))
            made.colorAttachments[0].pixelFormat = format
            return made.fragmentFunction == nil ? nil : try? device.makeRenderPipelineState(descriptor: made)
        }
        let feed = pipeline(burst ? "burstFeed" : "mandalaFeed", .rgba8Unorm), show = pipeline(burst ? "burstShow" : "mandalaShow", .bgra8Unorm)
        if feed == nil || show == nil { times.said("The shader didn't compile") }
        return (feed, show)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = ProcessInfo.processInfo.systemUptime, burst = kind == .burst
        drawn.frame(at: Date(), tap: tap(), shown: kind)
        let (w, h) = (view.drawableSize.width, view.drawableSize.height), k = min(1, (burst ? 1_024 : 2_048) / max(w, h, 1))
        let (bw, bh) = (max(2, Int((w * k).rounded())), max(2, Int((h * k).rounded())))
        guard let device, let feed, let show, let commands = queue?.makeCommandBuffer() else { return }
        inFlight.wait()
        let (m, b) = (drawn.feeds.mandala, drawn.feeds.burst), rows = burst ? drawn.feeds.line : drawn.feeds.rows
        let remakes = burst ? b.remakes : m.remakes
        if remakes > 0, size != (bw, bh), min(bw, bh) >= 16, now - madeAt >= Self.pairEvery {   // the one place a pair is made: a remake's, at a new size of 16 up, about 20 a second - never the show's
            let made = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: bw, height: bh, mipmapped: false)
            (made.usage, made.storageMode) = ([.renderTarget, .shaderRead], .private)
            let two = [device.makeTexture(descriptor: made), device.makeTexture(descriptor: made)].compactMap { $0 }
            if two.count == 2 { (pair, size, madeAt) = (two, (bw, bh), now) }   // both or neither: else the old pair, at its own size, until a remake makes two
            if shown == nil, pair.count == 2 {
                let black = MTLRenderPassDescriptor()
                (black.colorAttachments[0].texture, black.colorAttachments[0].loadAction) = (pair[0], .clear)
                (black.colorAttachments[0].clearColor, black.colorAttachments[0].storeAction) = (MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1), .store)
                commands.makeRenderCommandEncoder(descriptor: black)?.endEncoding()
                shown = pair[0]
            }
        }
        for i in 0..<remakes where pair.count == 2 {   // each read from the last into the other of the pair
            let into = pair[shown === pair[0] ? 1 : 0], res = SIMD2(Float(size.0), Float(size.1))   // the pair's own size, which this frame's may not be
            remake.colorAttachments[0].texture = into
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: remake) else { break }
            encoder.setRenderPipelineState(feed)
            encoder.setFragmentTexture(shown, index: 0)
            if burst { uniforms(encoder, b.feeds[i], \.res, res) } else { uniforms(encoder, m.feeds[i], \.res, res) }
            if let rows { encoder.setFragmentBytes(rows.bytes.baseAddress!, length: rows.bytes.count, index: 1) } else { encoder.setFragmentBytes(quiet, length: quiet.count, index: 1) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            shown = into
        }
        var drew = false
        if let shown, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable, let encoder = commands.makeRenderCommandEncoder(descriptor: pass) {
            let res = SIMD2(Float(w), Float(h))
            encoder.setRenderPipelineState(show)
            encoder.setFragmentTexture(shown, index: 0)
            if burst { uniforms(encoder, b.show, \.res, res) } else { uniforms(encoder, m.show, \.res, res) }
            // (V3d, ruled) the sound for the show too: the Burst's line is drawn sharp here, at the screen's own size
            if let rows { encoder.setFragmentBytes(rows.bytes.baseAddress!, length: rows.bytes.count, index: 1) } else { encoder.setFragmentBytes(quiet, length: quiet.count, index: 1) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            commands.present(drawable)
            drew = true
        }
        commands.addCompletedHandler { [inFlight, drew, times] (done: MTLCommandBuffer) -> Void in
            if drew { times.add(done.gpuEndTime - done.gpuStartTime) }
            inFlight.signal()
        }
        commands.commit()
    }

    /// A pass's uniforms at index 0, `res` set: all their bytes (each motion's structs are their shaders' size, padding made real).
    private func uniforms<U>(_ encoder: MTLRenderCommandEncoder, _ made: U, _ res: WritableKeyPath<U, SIMD2<Float>>, _ at: SIMD2<Float>) {
        var u = made
        u[keyPath: res] = at
        withUnsafeBytes(of: u) { (bytes: UnsafeRawBufferPointer) -> Void in encoder.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 0) }
    }
}
