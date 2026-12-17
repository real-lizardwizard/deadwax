import DeadwaxAudio
import DeadwaxCore
import MetalKit

/// The Mandala's Metal (notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)", checks 1239-1247): index's two
/// pictures (index.html:678-753), each remade from the other on MandalaMotion's clock (its feeds) and shown folded
/// every frame (its show), capped at 2,048 a side. A new size keeps the picture (index's go black): the next remake
/// makes the new pair and reads the old picture into it - so a drag makes 20 pairs a second at most, a pause none - and
/// until then the show stretches the old. The cover's, as long as it is open: a return to key 4 finds the picture as it
/// was left. Three frames in flight, as the Spectrograph's; per frame it makes nothing of its own (Metal's command
/// buffer and the completion handler's context, one each, as the Spectrograph's).
@MainActor final class FeedbackHost: NSObject, VisualMetalHost {
    /// (Ruled) the show's drawable at most 2,880 pixels on its longer side: this Mac's panel at full screen, where a scaled
    /// mode's backing (3,840 x 2,486) made the show draw 9.5 Mpx for 5.4 on the screen. The pictures stay at 2,048.
    static let longest: CGFloat = 2_880
    let drawn: VisualDrawn, device: MTLDevice?
    var tap: () -> VisualTap?
    private let queue: MTLCommandQueue?, inFlight = DispatchSemaphore(value: 3), remake = MTLRenderPassDescriptor()
    private var feed: MTLRenderPipelineState?, show: MTLRenderPipelineState?
    /// the pair, the size it is made at, and the picture shown - one of the pair, or the old size's until a remake
    private var pair: [MTLTexture] = [], size = (0, 0), shown: MTLTexture?
    /// the sound until a window brings some: the middle
    private let quiet = [UInt8](repeating: 128, count: 512)

    init(drawn: VisualDrawn, tap: @escaping () -> VisualTap?) {
        let device = MTLCreateSystemDefaultDevice()
        (self.drawn, self.tap, self.device, queue) = (drawn, tap, device, device?.makeCommandQueue())
        super.init()
        (remake.colorAttachments[0].loadAction, remake.colorAttachments[0].storeAction) = (.dontCare, .store)
        guard let device else { GPUFrameTimes.mandala.said("No Metal here"); return }
        Task.detached(priority: .userInitiated) {
            let made = Self.compile(device)
            await MainActor.run { (self.feed, self.show) = made }
        }
    }

    /// Core's two shaders compiled at run time, off the main thread: the feed into the pictures, the show onto the screen.
    nonisolated static func compile(_ device: MTLDevice) -> (MTLRenderPipelineState?, MTLRenderPipelineState?) {
        let library = try? device.makeLibrary(source: VisualShaders.mandala, options: nil)
        func pipeline(_ name: String, _ format: MTLPixelFormat) -> MTLRenderPipelineState? {
            let made = MTLRenderPipelineDescriptor()
            (made.vertexFunction, made.fragmentFunction) = (library?.makeFunction(name: "mandalaVertex"), library?.makeFunction(name: name))
            made.colorAttachments[0].pixelFormat = format
            return made.fragmentFunction == nil ? nil : try? device.makeRenderPipelineState(descriptor: made)
        }
        let feed = pipeline("mandalaFeed", .rgba8Unorm), show = pipeline("mandalaShow", .bgra8Unorm)
        if feed == nil || show == nil { GPUFrameTimes.mandala.said("The shader didn't compile") }
        return (feed, show)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        drawn.frame(at: Date(), tap: tap(), shown: .mandala)
        let (w, h) = (view.drawableSize.width, view.drawableSize.height), k = min(1, 2_048 / max(w, h, 1))
        let (bw, bh) = (max(2, Int((w * k).rounded())), max(2, Int((h * k).rounded())))
        guard let device, let feed, let show, let commands = queue?.makeCommandBuffer() else { return }
        inFlight.wait()
        let m = drawn.feeds.mandala, rows = drawn.feeds.rows
        if m.remakes > 0, size != (bw, bh), min(bw, bh) >= 16 {   // the one place a pair is made: a remake's, at a new size of 16 up - never the show's
            let made = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: bw, height: bh, mipmapped: false)
            (made.usage, made.storageMode) = ([.renderTarget, .shaderRead], .private)
            let two = [device.makeTexture(descriptor: made), device.makeTexture(descriptor: made)].compactMap { $0 }
            if two.count == 2 { (pair, size) = (two, (bw, bh)) }   // both or neither: else the old pair, at its own size, until a remake makes two
            if shown == nil, pair.count == 2 {
                let black = MTLRenderPassDescriptor()
                (black.colorAttachments[0].texture, black.colorAttachments[0].loadAction) = (pair[0], .clear)
                (black.colorAttachments[0].clearColor, black.colorAttachments[0].storeAction) = (MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1), .store)
                commands.makeRenderCommandEncoder(descriptor: black)?.endEncoding()
                shown = pair[0]
            }
        }
        for i in 0..<m.remakes where pair.count == 2 {   // each read from the last into the other of the pair
            let into = pair[shown === pair[0] ? 1 : 0]
            remake.colorAttachments[0].texture = into
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: remake) else { break }
            var u = m.feeds[i]
            u.res = SIMD2(Float(size.0), Float(size.1))   // the pair's own size, which this frame's may not be
            encoder.setRenderPipelineState(feed)
            encoder.setFragmentTexture(shown, index: 0)
            encoder.setFragmentBytes(&u, length: MemoryLayout<MandalaMotion.Feed>.stride, index: 0)
            if let rows { encoder.setFragmentBytes(rows.bytes.baseAddress!, length: rows.bytes.count, index: 1) } else { encoder.setFragmentBytes(quiet, length: quiet.count, index: 1) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            shown = into
        }
        var drew = false
        if let shown, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable, let encoder = commands.makeRenderCommandEncoder(descriptor: pass) {
            var u = m.show
            u.res = SIMD2(Float(w), Float(h))
            encoder.setRenderPipelineState(show)
            encoder.setFragmentTexture(shown, index: 0)
            encoder.setFragmentBytes(&u, length: MemoryLayout<MandalaMotion.Show>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            commands.present(drawable)
            drew = true
        }
        commands.addCompletedHandler { [inFlight, drew] (done: MTLCommandBuffer) -> Void in
            if drew { GPUFrameTimes.mandala.add(done.gpuEndTime - done.gpuStartTime) }
            inFlight.signal()
        }
        commands.commit()
    }
}
