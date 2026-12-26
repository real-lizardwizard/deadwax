import Foundation

// The Apple TV's Now Playing (notes/ios.md "The Apple TV, T2"): the two rules no other device has - moving through the song
// a press at a time, and going quiet when the remote is left alone.

/// Moving through the song with the remote on the meter (App Design's ruling 3, 25 Dec): left and right are `step` seconds
/// a press, and held down they go on. The times follow each press; the sound follows once, when the presses stop for
/// `settle` seconds - an engine's seek stops what is playing and opens the song again, so one a press would be a run of
/// gaps.
public struct TVMove: Sendable, Equatable {
    /// What a press moves by, in seconds.
    public static let step = 10.0
    /// How long after the last press the sound follows, in seconds.
    public static let settle = 0.6
    /// A press held this long goes on by itself, and then moves this often. Both under `settle`: a hold is one run.
    public static let hold = 0.5
    public static let again = 0.2
    /// Right stops this short of the song's end: Next is the way out of it.
    public static let endRoom = 1.0

    /// Where the presses have got to, in the entry they began in - nil with none waiting.
    public private(set) var target: Double?
    public private(set) var entry: Int?
    /// One more at each press, one at the song's end too: what the wait of `settle` starts again at.
    public private(set) var presses = 0
    /// Held down past `hold`: true for right. Its steps are timed here, so tvOS's own repeats, if it makes any, are left out.
    public private(set) var held: Bool?
    /// The entry the press held began in - nil till its first step, when no press said.
    private var heldIn: Int?

    public init() {}

    /// A press as tvOS hands it over (a swipe is one).
    public mutating func pressed(forward: Bool, entry: Int?, position: Double, length: Double) {
        guard held == nil else { return }
        move(forward: forward, entry: entry, position: position, length: length)
    }

    /// Held down past `hold`, or let go (nil).
    public mutating func holding(_ forward: Bool?) {
        held = forward
        heldIn = forward == nil ? nil : entry
    }

    /// The next step of a press held - in the song it began in: held on into the next, it goes no further until let go.
    public mutating func heldOn(entry: Int?, position: Double, length: Double) {
        guard let held, heldIn == nil || heldIn == entry else { return }
        heldIn = entry
        move(forward: held, entry: entry, position: position, length: length)
    }

    private mutating func move(forward: Bool, entry: Int?, position: Double, length: Double) {
        guard let entry, length > 0 else { return }
        let from = shown(entry: entry) ?? min(max(position, 0), length)
        self.entry = entry
        //? past the room at the end already: right goes nowhere, never back
        target = forward ? max(from, min(from + Self.step, length - Self.endRoom)) : max(from - Self.step, 0)
        presses += 1
    }

    /// Where the meter and its times are while presses wait: nil for another song than the one they began in.
    public func shown(entry: Int?) -> Double? {
        entry != nil && entry == self.entry ? target : nil
    }

    /// The presses have stopped: the one seek to make, once - none when the song has changed under them.
    public mutating func landed(entry: Int?) -> Double? {
        let to = shown(entry: entry)
        target = nil
        self.entry = nil
        return to
    }
}

/// Now Playing left alone (ruling 5): `after` seconds with no press while a song plays, and only the cover, the song and a
/// thin line of its progress are left. Any press brings the screen back, and does no more than that. Never while paused.
public struct TVQuiet: Sendable, Equatable {
    /// How long with no press, in seconds.
    public static let after = 10.0

    public private(set) var on = false
    /// One more at each press: what the wait starts again at.
    public private(set) var presses = 0

    public init() {}

    public mutating func pressed() {
        presses += 1
        on = false
    }

    /// The wait ended with no press in it.
    public mutating func waited(playing: Bool) { on = playing }

    /// Paused, stopped or failed: the screen is there to say so.
    public mutating func stopped() { on = false }
}
