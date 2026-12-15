import Foundation

/// The reading's onset curve (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"; index.html:256-260): 1,200
/// slots of 100 Hz, 12 s, one a hop - the flux above 1.1 times its own running mean, never below 0. The mean is eased
/// with 0.325 s, the prototype's 0.05 a frame at 60 fps as a time constant; a slot is the sound's, not the display's.
public struct OnsetCurve: Sendable {
    public static let count = 1_200
    static let ease = 1 - exp(-0.01 / 0.325)
    /// The slots as a ring, `at` the next to write.
    public private(set) var slots = [Float](repeating: 0, count: OnsetCurve.count), at = 0
    public private(set) var mean = 0.0

    public init() {}

    /// A hop's flux, as its slot.
    public mutating func push(flux: Double) {
        mean += (flux - mean) * Self.ease
        put(Float(Swift.max(0, flux - mean * 1.1)))
    }

    /// A slot as it is: a hop lost or across a break is 0.
    public mutating func put(_ slot: Float) {
        slots[at] = slot
        at = (at + 1) % Self.count
    }

    /// Slot i, the oldest first.
    public func oldest(_ i: Int) -> Float { slots[(at + i) % Self.count] }

    /// A new song (the prototype's `resetTempo`): the curve emptied.
    public mutating func reset() {
        for i in 0..<Self.count { slots[i] = 0 }
        (at, mean) = (0, 0)
    }
}
