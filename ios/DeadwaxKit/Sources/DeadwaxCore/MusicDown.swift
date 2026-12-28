import Foundation

/// (28 Dec - notes/ios.md "Navidrome down: the queue isn't gone through (28 Dec)") A song that won't play with deadwax there
/// but Navidrome behind it down. deadwax answers each song with a 502, the player's kind for a file it can't play, so every
/// song was asked for twice and passed over, to the queue's end. A 502 is deadwax's answer for one song of a Navidrome that is
/// up, too, so it is asked which. (Q12) A Navidrome that hangs gives no answer at all, to the song or to the ask, and silence
/// is acted on as its word is.
public enum MusicDown {
    /// deadwax's answers for a song that Navidrome being down gives (503: none is set up) - among other things.
    public static let statuses: Set<Int> = [502, 503]

    /// What the player does about a song that won't play.
    public enum After: Sendable, Equatable {
        /// as for any other failure (PlayerWords.afterEngineFailure)
        case usual(PlayerWords.AfterFailure)
        /// ask deadwax whether Navidrome is there (`DeadwaxClient.musicStatus`), then `after(asking:)`
        case ask
        /// as with deadwax out of reach (OfflinePlay.after): on to the next song on this device, else stopped at this one. `sure`
        /// by deadwax's own word, or by the song after a silence failing too (`Word`)
        case away(sure: Bool)
    }

    /// `known`: Navidrome was taken to be down a moment ago (`Word`), so a song is neither asked for twice nor asked about.
    public static func after(_ failure: PlayerWords.Failure, status: Int?, known: Bool, intendsToPlay: Bool, retried: Bool,
                             device: Device) -> After {
        let usual = PlayerWords.afterEngineFailure(failure, intendsToPlay: intendsToPlay, retried: retried, device: device)
        // no status and the network's failure: the song stopped arriving, or never began - as with a Navidrome that hangs
        let mayBeDown = status.map { statuses.contains($0) } ?? (failure == .network)
        guard intendsToPlay, mayBeDown else { return .usual(usual) }
        if known { return .away(sure: true) }
        return usual == .skip ? .ask : .usual(usual)
    }

    /// What asking gave.
    public enum Answer: Sendable, Equatable {
        /// deadwax's word on Navidrome
        case said(NavidromeStatus)
        /// nothing answered in time (`APIFailure` offline or timeout): deadwax waits for a Navidrome that hangs, or is gone too
        case silence
        /// any other answer: a refusal, a sign-in that has ended, one that couldn't be read - or an ask let go
        case other
    }

    /// Once asked: down, and silence, are away - the music isn't to be had, whichever of the two is gone. Anything else is
    /// what it always was.
    public static func after(asking answer: Answer) -> After {
        switch answer {
        case .said(let status): return status.ok ? .usual(.skip) : .away(sure: true)
        case .silence: return .away(sure: false)
        case .other: return .usual(.skip)
        }
    }

    /// Whether an answer, or a retry's turn, `after` seconds is too late to act on: each has its few seconds, so a longer wait
    /// was the device asleep or the app put to sleep with it out, and nothing starts by itself then - the queue stops at the song.
    public static func tooLate(after seconds: Double) -> Bool { seconds > OfflineRule.probeTimeout + 2 }

    /// That Navidrome is down, good for the run of songs passed over: said again at each, and gone `lasts` after the last, or as a
    /// song plays or the listener plays one - so the song is then asked for, and about, afresh. Until then a song that isn't here
    /// isn't asked for at all (the App's `ReachBox`): of a Navidrome that hangs, each would be waited for longer than that.
    ///
    /// Silence alone is a guess: one song slow enough can give it with Navidrome well, and the whole way to a song that is here
    /// would be passed over for it. So the next song is asked for, once, and its failing too makes the guess the word.
    public struct Word: Sendable, Equatable {
        public static let lasts: Double = 5
        private var at: Double = -.infinity
        private var guessed = false

        public init() {}

        /// Said, or acted on, at `now` (seconds on any clock that only goes forward) - or, not `sure`, guessed.
        public mutating func said(now: Double, sure: Bool) {
            if sure { at = now } else { guessed = true }
        }
        /// The next failure is taken for Navidrome's, being down.
        public func stands(now: Double) -> Bool { guessed || now <= until }
        /// The last second no song that isn't here is asked for: a guess has none.
        public var until: Double { at + Self.lasts }
        /// A song plays, or the listener plays one: Play, a play that starts a queue, a row tapped.
        public mutating func over() { self = Word() }
    }
}

extension DeadwaxClient {
    /// Navidrome's status as the player asks it of a song that won't play: the probe's 3 s to answer.
    public func musicStatus() async -> MusicDown.Answer {
        var asked = request(Routes.navidromeStatus)
        asked.timeout = OfflineRule.probeTimeout
        do {
            let response = try await answer(asked)
            return .said(try decode(NavidromeStatus.self, response))
        } catch let failure as APIFailure {
            switch failure {
            case .offline, .timeout: return .silence
            case .answered, .other: return .other
            }
        } catch {
            return .other
        }
    }
}
