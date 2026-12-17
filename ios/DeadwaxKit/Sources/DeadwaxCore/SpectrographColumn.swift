import Foundation

/// The Spectrograph's columns (notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16 Dec)"), the
/// prototype's `buildRows`, `feedSpec`, `ramp` and `tipAt` as written (index.html:457-528): 512 rows from 20 Hz to the
/// top (20 kHz, or the Nyquist) on a log or a linear scale, each the loudest long-FFT bin it spans or two bins' dB
/// between, -100 to -8 dB as 0-255; Speed's columns a second on time (VisualFrame's dt, which stops a pause), at most 8
/// a frame, the newest written that many times into a 2,048-column picture, wrapped. Allocates only as it is made.
public struct SpectrographColumn: Sendable {
    public static let width = 2_048, height = 512, most = 8, speed = 90.0
    /// The widest span drawn, in columns (ruled, a departure from index's 2,048): the columns a frame samples never reach
    /// the next 24 written - three frames in flight (the App's semaphore) at `most` each - with the linear filter's one,
    /// so a frame still on the GPU never reads a column being written. Over 2,016 pt the picture stretches, 1.6% at most.
    public static let widest = 2_016.0
    public let rate: Double, log: Bool, top: Double, hz: Double
    /// Each row's edges, in the long FFT's bins.
    public let rows: [SIMD2<Double>]
    /// The newest column, its lowest row first.
    public private(set) var column: [UInt8]
    /// Where the next column goes, and how many the last frame added: the columns just before `head`.
    public private(set) var head = 0, added = 0
    private var due = 0.0

    public init(rate: Double, long: Int, log: Bool = true) {
        let top = Swift.min(20_000, rate / 2), hz = rate / Double(long), at = { (y: Int) in Self.frequency(Double(y) / 512, log: log, top: top) / hz }
        (self.rate, self.log, self.top, self.hz, rows) = (rate, log, top, hz, (0..<Self.height).map { SIMD2(at($0), at($0 + 1)) })
        column = [UInt8](repeating: 0, count: Self.height)
    }

    /// The frequency `t` of the way up (0 to 1), and the way up of `f`.
    public static func frequency(_ t: Double, log: Bool, top: Double) -> Double { log ? 20 * pow(top / 20, t) : top * t }
    public static func place(_ f: Double, log: Bool, top: Double) -> Double { log ? Foundation.log(f / 20) / Foundation.log(top / 20) : f / top }

    /// One frame, `dt` s after the last: Speed's columns due, the newest made from the long FFT's power per bin (nil:
    /// none yet, the column as it was).
    public mutating func feed(_ long: UnsafeMutableBufferPointer<Float>?, dt: Double, speed: Double = Self.speed) {
        due += dt * speed
        let whole = due.rounded(.down)
        (added, due) = (Int(Swift.min(Double(Self.most), whole)), due - whole)
        guard added > 0 else { return }
        if let long {
            for y in 0..<Self.height {
                let (b0, b1) = (rows[y].x, rows[y].y)
                var v = -200.0
                if b1 - b0 >= 1 {
                    for i in stride(from: Int(b0.rounded(.down)), through: Swift.min(long.count - 1, Int(b1.rounded(.up))), by: 1) { v = Swift.max(v, Self.db(long, i)) }
                } else {
                    let c = (b0 + b1) / 2, i = Swift.min(long.count - 2, Int(c.rounded(.down))), f = c - Double(i)
                    v = Self.db(long, i) * (1 - f) + Self.db(long, i + 1) * f
                }
                column[y] = UInt8(Swift.min(1, Swift.max(0, (v + 100) / 92)) * 255)
            }
        }
        head = (head + added) % Self.width
    }

    /// A bin's dB as the prototype's Float32Array holds it.
    static func db(_ power: UnsafeMutableBufferPointer<Float>, _ i: Int) -> Double { Double(Float(10 * log10(Double(power[i])))) }

    /// The shader's two numbers for a view `points` wide: the newest column's centre, and the span (capped, `widest`).
    public func shader(points: Double) -> SIMD2<Float> {
        SIMD2(Float((Double(head) - 0.5) / Double(Self.width)), Float(Swift.min(Self.widest, points) / Double(Self.width)))
    }

    /// The pointer's readout at `f` Hz (index.html:520-528): the frequency, its note and the long FFT's dB at its bin -
    /// nil outside 20 Hz to the top.
    public func readout(_ f: Double, _ long: UnsafeMutableBufferPointer<Float>?) -> String? {
        guard f >= 20, f <= top else { return nil }
        let m = Int(JSMath.round(69 + 12 * log2(f / 440))), names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
        let db = long.map { Self.db($0, Swift.min($0.count - 1, Swift.max(0, Int(JSMath.round(f / hz))))) } ?? -140
        let hertz = f >= 1_000 ? String(format: "%.2f kHz", f / 1_000) : "\(Int(JSMath.round(f))) Hz"
        return "\(hertz) · \(names[(m % 12 + 12) % 12])\(Int((Double(m) / 12).rounded(.down)) - 1) · " + (db > -140 ? "\(Int(JSMath.round(db))) dB" : "silent")
    }

    /// The colour ramps (index.html:457-462, and Cover's from the song's three colours, :467) - (V4b) each its name.
    public enum Ramp: String, Codable, CaseIterable, Sendable { case magma = "Magma", cover = "Cover", purple = "Purple", ice = "Ice", grey = "Grey" }
    public static func stops(_ ramp: Ramp, cover c: [CoverColours.RGB] = CoverColours.purple) -> [CoverColours.RGB] {
        switch ramp {
        case .magma: [[0, 0, 4], [20, 14, 54], [59, 15, 112], [100, 26, 128], [140, 41, 129], [183, 55, 121], [222, 73, 104], [247, 112, 92],
                      [254, 159, 109], [254, 206, 145], [252, 253, 191]]
        case .cover: [[0, 0, 0], c[0] * 0.16, c[0] * 0.5, c[0], c[1] + (255 - c[1]) * 0.2, c[2] + (255 - c[2]) * 0.55, [255, 255, 255]]
        case .purple: [[0, 0, 0], [16, 10, 34], [46, 24, 96], [98, 44, 196], [150, 86, 240], [192, 132, 252], [226, 196, 255], [255, 255, 255]]
        case .ice: [[0, 0, 0], [6, 16, 48], [10, 50, 110], [16, 110, 160], [50, 180, 200], [150, 232, 232], [255, 255, 255]]
        case .grey: [[0, 0, 0], [255, 255, 255]]
        }
    }

    /// A ramp's 256 RGBA (index.html:464-470): t = (i / 255)^0.85 across the stops.
    public static func ramp(_ stops: [CoverColours.RGB]) -> [UInt8] {
        var out = [UInt8](repeating: 255, count: 1_024)
        for i in 0..<256 {
            let t = pow(Double(i) / 255, 0.85) * Double(stops.count - 1), k = Swift.min(stops.count - 2, Int(t)), f = t - Double(k)
            let v = stops[k] + (stops[k + 1] - stops[k]) * f
            (out[i * 4], out[i * 4 + 1], out[i * 4 + 2]) = (UInt8(JSMath.round(v.x)), UInt8(JSMath.round(v.y)), UInt8(JSMath.round(v.z)))
        }
        return out
    }
}
