import DeadwaxAudio
import DeadwaxCore
import MetalKit
import SwiftUI

/// The Spectrograph (notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16 Dec)", checks 1232-1238):
/// the Metal picture under the frequency axis and the pointer's readout, drawn in Canvas as index's 2D canvas over its
/// WebGL one (index.html:510-528) - Log, Magma, Normal speed, the prototype's defaults; (V4b) its Scale, Colour and Speed
/// the options', the axis drawn by Scale at once, as the picture begins again.
struct SpectrographPage: View {
    let drawn: VisualDrawn
    let host: SpectrographHost
    let tap: () -> VisualTap?
    @Environment(\.displayScale) private var scale
    @State private var tip: (at: CGPoint, words: String)?

    var body: some View {
        GeometryReader { (box: GeometryProxy) in
            ZStack(alignment: .topLeading) {
                VisualMetal(host: host, tap: tap)
                // the axis follows the song's rate, so it is looked at again twice a second - and Scale at once
                let log = !VisualAsks.shared.options.linear
                TimelineView(.periodic(from: .now, by: 0.5)) { (_: TimelineViewDefaultContext) in Canvas { axis(&$0, $1, log: log) } }
                if let tip, !VisualAsks.shared.bare {   // (V4c) none with the bars gone and the pointer hidden
                    Text(tip.words).font(Typeface.readout(.caption)).foregroundStyle(Color(red: 228 / 255, green: 228 / 255, blue: 236 / 255))
                        .padding(.vertical, 3).padding(.horizontal, 7).background(VisualDrawn.ground.opacity(0.85))
                        .border(Color(red: 44 / 255, green: 42 / 255, blue: 54 / 255)).fixedSize()
                        .offset(x: min(max(0, tip.at.x + 14), box.size.width - 190), y: min(max(0, tip.at.y - 26), box.size.height - 24))
                }
            }
            // index's tipAt: said again on each move of the pointer only, hidden outside 20 Hz to the top - (V4c) and each
            // move told the cover too, in the window's space, whichever hover fires
            .contentShape(Rectangle()).onContinuousHover(coordinateSpace: .global) { (phase: HoverPhase) -> Void in
                VisualAsks.shared.hovered(phase)
                let place = box.frame(in: .global)
                guard case .active(let seen) = phase, let c = drawn.feeds.columns else { tip = nil; return }
                let at = CGPoint(x: seen.x - place.minX, y: seen.y - place.minY)
                guard let words = c.readout(SpectrographColumn.frequency(1 - at.y / box.size.height, log: c.log, top: c.top), drawn.feeds.reader.spectrum?.long)
                else { tip = nil; return }
                tip = (at, words)
            }
        }
    }

    /// index's drawAxis: a strip 54 pt wide, a faint line a pixel high across at each tick, its label at the strip's left.
    private func axis(_ g: inout GraphicsContext, _ size: CGSize, log: Bool) {
        guard let c = drawn.feeds.columns else { return }
        g.fill(Path(CGRect(x: 0, y: 0, width: 54, height: size.height)), with: .color(VisualDrawn.ground.opacity(0.62)))
        let ticks: [Double] = log ? [50, 100, 200, 500, 1_000, 2_000, 5_000, 10_000, 20_000] : (1...10).map { Double($0) * 2_000 }
        for f in ticks where f <= c.top {
            let y = (((1 - SpectrographColumn.place(f, log: log, top: c.top)) * size.height * scale).rounded() + 0.5) / scale
            g.stroke(Path { $0.addLines([CGPoint(x: 54, y: y), CGPoint(x: size.width, y: y)]) }, with: .color(.white.opacity(0.1)), lineWidth: 1 / scale)
            g.draw(Text(verbatim: f >= 1_000 ? "\(Int(f / 1_000)) kHz" : "\(Int(f)) Hz").font(Typeface.readout(.caption2))
                    .foregroundStyle(Color(red: 188 / 255, green: 188 / 255, blue: 207 / 255)),
                   at: CGPoint(x: 6, y: min(max(y, 8), size.height - 8)), anchor: .leading)
        }
    }
}

/// What draws a picture's view (V3c): the Spectrograph's host or a feedback drawing's (the Mandala's, V3d's Burst), each the cover's.
@MainActor protocol VisualMetalHost: MTKViewDelegate {
    var device: MTLDevice? { get }
    var tap: () -> VisualTap? { get set }
}

/// The picture's view: Catalyst's MTKView, drawn by its host at the display's rate (120 a second at most) - (V3b's
/// review) the cover's host, never its own, and stopped as it is taken off: a view gone never draws or reads the tap
/// again (a second reader would take the Spectrum's and the Wave's fresh frames). (V3c) The Mandala's too, and (V3d) the Burst's.
struct VisualMetal<Host: VisualMetalHost>: UIViewRepresentable {
    let host: Host
    let tap: () -> VisualTap?
    /// (V3c) The drawable's longer side at most, in pixels - the Mandala's and (V3d) the Burst's (FeedbackHost.longest); none, the view's own.
    var longest: CGFloat? = nil

    func makeCoordinator() -> Host { host }

    func makeUIView(context: Context) -> MTKView {
        let view = CappedMetalView(frame: .zero, device: context.coordinator.device)
        view.longest = longest
        (view.colorPixelFormat, view.framebufferOnly, view.preferredFramesPerSecond) = (.bgra8Unorm, true, 120)
        (view.backgroundColor, view.delegate) = (UIColor(VisualDrawn.ground), context.coordinator)   // the dark page until the shader is ready
        (view.layer as? CAMetalLayer)?.colorspace = CGColorSpace(name: CGColorSpace.sRGB)   // the ramp's bytes as a browser shows them
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) { context.coordinator.tap = tap }

    static func dismantleUIView(_ view: MTKView, coordinator: Host) {
        view.isPaused = true
        view.delegate = nil
    }
}

/// (V3c, ruled) An MTKView whose drawable is at most `longest` pixels on its longer side, both sides by the one factor:
/// set here alone, as the view's size or the display's scale changes - never a frame. With none, MTKView's own sizing.
final class CappedMetalView: MTKView {
    var longest: CGFloat? {
        didSet {
            autoResizeDrawable = longest == nil
            guard longest != nil else { return }   // the other drawings' views: MTKView's own, nothing more
            registerForTraitChanges([UITraitDisplayScale.self]) { (view: CappedMetalView, _: UITraitCollection) in view.setNeedsLayout() }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let longest else { return }
        let (w, h) = (bounds.width * traitCollection.displayScale, bounds.height * traitCollection.displayScale), k = min(1, longest / max(w, h, 1))
        let size = CGSize(width: max(1, (w * k).rounded()), height: max(1, (h * k).rounded()))
        if size != drawableSize { drawableSize = size }
    }
}

/// The Spectrograph's Metal (ruled, way A): the picture (2,048 x 512, one byte a texel) and the ramp, the shader compiled
/// from Core's source off the main thread, and one draw a frame - the frame's feed, its new columns written, the picture
/// drawn through the ramp. SpectrographColumn.widest rests on two limits: 8 columns a frame (Core's feed) and, here, three
/// frames in flight at most.
@MainActor final class SpectrographHost: NSObject, VisualMetalHost {
    let drawn: VisualDrawn, device: MTLDevice?
    var tap: () -> VisualTap?
    private let queue: MTLCommandQueue?, picture: MTLTexture?, inFlight = DispatchSemaphore(value: 3)
    private var pipeline: MTLRenderPipelineState?, madeFor: (rate: Double, log: Bool)?
    /// (V4b) The ramp, and the Colour and the song's colours it was made from: a NEW texture at each change (Cover's
    /// follows the song) - never `replace` on one a frame in flight may read.
    private var ramp: MTLTexture?, rampOf: (SpectrographColumn.Ramp, [CoverColours.RGB])?
    private lazy var blank = [UInt8](repeating: 0, count: SpectrographColumn.width * SpectrographColumn.height)

    init(drawn: VisualDrawn, tap: @escaping () -> VisualTap?) {
        let device = MTLCreateSystemDefaultDevice(), texture = { (format: MTLPixelFormat, width: Int, height: Int) -> MTLTexture? in
            device?.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false))
        }
        (self.drawn, self.tap, self.device, queue) = (drawn, tap, device, device?.makeCommandQueue())
        picture = texture(.r8Unorm, SpectrographColumn.width, SpectrographColumn.height)
        super.init()
        guard let device else { GPUFrameTimes.shared.said("No Metal here"); return }
        Task.detached(priority: .userInitiated) {
            let made = Self.compile(device)
            await MainActor.run { self.pipeline = made }
        }
    }

    /// Core's shader compiled at run time - off the main thread, as its first takes half a second.
    nonisolated static func compile(_ device: MTLDevice) -> MTLRenderPipelineState? {
        let made = MTLRenderPipelineDescriptor(), library = try? device.makeLibrary(source: VisualShaders.spectrograph, options: nil)
        (made.vertexFunction, made.fragmentFunction) = (library?.makeFunction(name: "spectrographVertex"), library?.makeFunction(name: "spectrographFragment"))
        made.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard made.fragmentFunction != nil, let pipeline = try? device.makeRenderPipelineState(descriptor: made) else { GPUFrameTimes.shared.said("The shader didn't compile"); return nil }
        return pipeline
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        drawn.frame(at: Date(), tap: tap(), shown: .spectrograph)
        let r = drawn.feeds.options.ramp, of = r == .cover ? drawn.colours : []
        if rampOf?.0 != r || rampOf?.1 != of {
            ramp = device?.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 256, height: 1, mipmapped: false))
            ramp?.replace(region: MTLRegionMake2D(0, 0, 256, 1), mipmapLevel: 0, withBytes: SpectrographColumn.ramp(SpectrographColumn.stops(r, cover: drawn.colours)), bytesPerRow: 1_024)
            rampOf = (r, of)
        }
        guard let picture, let ramp, let commands = queue?.makeCommandBuffer() else { return }
        // three frames in flight at most: a frame still on the GPU never samples the columns written below (widest)
        inFlight.wait()
        if let c = drawn.feeds.columns {
            if madeFor?.rate != c.rate || madeFor?.log != c.log {   // a new picture for a new rate (index's never changes)
                picture.replace(region: MTLRegionMake2D(0, 0, SpectrographColumn.width, SpectrographColumn.height), mipmapLevel: 0, withBytes: blank, bytesPerRow: SpectrographColumn.width)
                madeFor = (c.rate, c.log)
            }
            c.column.withUnsafeBytes { (column: UnsafeRawBufferPointer) -> Void in
                for k in 0..<c.added {   // the frame's own, 8 at most (SpectrographColumn.most)
                    let x = (c.head - c.added + k + SpectrographColumn.width) % SpectrographColumn.width
                    picture.replace(region: MTLRegionMake2D(x, 0, 1, SpectrographColumn.height), mipmapLevel: 0, withBytes: column.baseAddress!, bytesPerRow: 1)
                }
            }
        }
        var drew = false
        if madeFor != nil, let pipeline, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
           let encoder = commands.makeRenderCommandEncoder(descriptor: pass), var u = drawn.feeds.columns?.shader(points: view.bounds.width) {
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentTexture(picture, index: 0)
            encoder.setFragmentTexture(ramp, index: 1)
            encoder.setFragmentBytes(&u, length: MemoryLayout<SIMD2<Float>>.size, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            commands.present(drawable)
            drew = true
        }
        commands.addCompletedHandler { [inFlight, drew] (done: MTLCommandBuffer) -> Void in
            if drew { GPUFrameTimes.shared.add(done.gpuEndTime - done.gpuStartTime) }
            inFlight.signal()
        }
        commands.commit()
    }
}

/// The Spectrograph's GPU time a frame, for Debug (check 1235): the last 240 frames', written by Metal's completion
/// handlers, read by Debug ten times a second. (V3c) The Mandala's, `mandala`, and (V3d) the Burst's, `burst`, each its own row.
final class GPUFrameTimes: @unchecked Sendable {
    static let shared = GPUFrameTimes(), mandala = GPUFrameTimes(), burst = GPUFrameTimes()
    private let lock = NSLock()
    private var last = [Double](), next = 0, why: String?

    func add(_ seconds: Double) {
        lock.withLock { if last.count < 240 { last.append(seconds) } else { last[next % 240] = seconds }; next += 1 }
    }

    func said(_ words: String) { lock.withLock { why = words } }

    var words: String {
        let (kept, reason): ([Double], String?) = lock.withLock { (last.sorted(), self.why) }
        guard !kept.isEmpty else { return reason ?? "Nothing yet" }
        return String(format: "%.2f ms, 99th %.2f ms (the last %d frames)", kept.reduce(0, +) / Double(kept.count) * 1_000, kept[kept.count * 99 / 100] * 1_000, kept.count)
    }
}
