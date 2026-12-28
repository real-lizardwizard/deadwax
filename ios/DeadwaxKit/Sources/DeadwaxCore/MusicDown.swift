import Foundation

/// (28 Dec - notes/ios.md "Navidrome down: the queue isn't gone through (28 Dec)") A song that won't play with deadwax there
/// but Navidrome behind it down. deadwax answers each song with a 502, the player's kind for a file it can't play, so every
/// song was asked for twice and passed over, to the queue's end. A 502 is deadwax's answer for one song of a Navidrome that is
/// up, too, so it is asked which: only its plain word that Navidrome is down is acted on.
public enum MusicDown {
    /// deadwax's answers for a song that Navidrome being down gives (503: none is set up) - among other things.
    public static let statuses: Set<Int> = [502, 503]

    /// What the player does about a song that won't play.
    public enum After: Sendable, Equatable {
        /// as for any other failure (PlayerWords.afterEngineFailure)
        case usual(PlayerWords.AfterFailure)
        /// ask deadwax whether Navidrome is there (`DeadwaxClient.musicStatus`), then `after(asking:)`
        case ask
        /// as with deadwax out of reach (OfflinePlay.after): on to the next song on this device, else stopped at this one
        case away
    }

    /// `known`: Navidrome was said to be down a moment ago (`Word`), so a song is neither asked for twice nor asked about.
    public static func after(_ failure: PlayerWords.Failure, status: Int?, known: Bool, intendsToPlay: Bool, retried: Bool,
                             device: Device) -> After {
        let usual = PlayerWords.afterEngineFailure(failure, intendsToPlay: intendsToPlay, retried: retried, device: device)
        guard intendsToPlay, let status, statuses.contains(status) else { return .usual(usual) }
        if known { return .away }
        return usual == .skip ? .ask : .usual(usual)
    }

    /// Once asked: nil for no answer, or one that couldn't be read. Anything but "it is down" is what it always was.
    public static func after(asking answer: NavidromeStatus?) -> After {
        answer?.ok == false ? .away : .usual(.skip)
    }

    /// Whether an answer `after` seconds is too late to act on: the ask has its few seconds, so a longer wait was the device
    /// asleep or the app put to sleep with it out, and nothing starts by itself then - the queue stops at the song.
    public static func tooLate(after seconds: Double) -> Bool { seconds > OfflineRule.probeTimeout + 2 }

    /// deadwax's word that Navidrome is down, good for the run of songs passed over: said again at each, and gone `lasts`
    /// after the last, or as a song plays or Play is pressed - so the song is then asked for, and about, afresh.
    public struct Word: Sendable, Equatable {
        public static let lasts: Double = 5
        private var at: Double = -.infinity

        public init() {}

        /// Said, or acted on, at `now` (seconds on any clock that only goes forward).
        public mutating func said(now: Double) { at = now }
        public func stands(now: Double) -> Bool { now - at <= Self.lasts }
        /// A song plays, or Play is pressed.
        public mutating func over() { at = -.infinity }
    }
}

extension DeadwaxClient {
    /// Navidrome's status as the player asks it of a song that won't play: the probe's 3 s to answer, nil for no answer.
    public func musicStatus() async -> NavidromeStatus? {
        var asked = request(Routes.navidromeStatus)
        asked.timeout = OfflineRule.probeTimeout
        guard let response = try? await answer(asked) else { return nil }
        return try? decode(NavidromeStatus.self, response)
    }
}
