import DeadwaxCore
import Foundation
import Observation

/// (Credits, slice C2 - notes/ios.md "Credits on Info, slice C2 (27 Nov)") One Info's credits: the song it shows asked
/// for as it shows it (`GET /deadwax/credits/song/{song_id}`), by Core's rules (CreditsAsk).
///
/// Info hands it the song whenever that, the person or whether deadwax can be reached changes - its `.task(id:)` keyed
/// on all three. What it draws (`state(for:)`) is that song's alone: an answer kept is drawn at once and nothing is
/// asked; else, online, "Loading credits" while the rest of Info draws, then the answer - only the newest ask's, for the
/// song shown (CreditsAsk.Showing), so a song changed mid-ask never shows the last one's credits.
///
/// The answers are kept per song id for the app's run, one person's at a time (`session`) - every Info's, so Back,
/// the next song and Info opened again draw at once - but `unavailable` and a failure never (CreditsAsk.Kept), so
/// they are asked again on the next open. One ask out to deadwax per song, shared by every Info asking it and never
/// called off: an Info closed before its answer came finds it kept when it opens again. Nothing is asked while deadwax
/// can't be reached - an answer kept is drawn, else no block. On the Mac, where Info follows the selection, the ask
/// waits for the selection to rest (`rest`, as the Library's lists do), so a row passed with ↑↓ is never asked for.
@MainActor
@Observable
final class CreditsModel {
    /// What the block shows, for which song.
    private(set) var showing = CreditsAsk.Showing()

    /// The session's answers and the asks out - one person's: another's begins it again.
    private struct Session {
        var person: Int?
        var kept = CreditsAsk.Kept()
        var out: [String: Task<SongCredits?, Never>] = [:]
    }

    private static var session = Session()

    /// A selection's rest before it is asked for (the Library's lists' 200 ms).
    private static let rest: UInt64 = 200_000_000

    /// What the block shows for `songID`: what was shown it, else what the session keeps of it, else "Loading credits"
    /// - the moment between Info drawing a song and its task beginning, so the last song's credits are never drawn
    /// under this one's name.
    func state(for songID: String) -> CreditsAsk.State {
        showing.state(for: songID) ?? Self.session.kept.answer(songID).map(CreditsAsk.State.answered) ?? .asking
    }

    /// Info shows `songID` now: what the session keeps for it drawn at once; else - online - asked of deadwax (the one
    /// ask out for it, if there is one), after `rests` the selection's rest. Its answer lands only if this is still the
    /// newest ask.
    func show(songID: String, person: Int, client: DeadwaxClient?, online: Bool, rests: Bool) async {
        Self.belong(to: person)
        guard let asked = showing.show(songID, kept: Self.session.kept.answer(songID), online: online && client != nil),
              let client else { return }
        if rests {
            try? await Task.sleep(nanoseconds: Self.rest)
            guard !Task.isCancelled else { return }
        }
        let out = Self.session.out[songID] ?? Self.begin(songID, client: client, person: person)
        let answer = await out.value
        showing.land(asked, songID: songID, answer)
    }

    /// The session for `person`: another person's let go.
    private static func belong(to person: Int) {
        if session.person != person { session = Session(person: person) }
    }

    /// The one ask out for `songID`: its answer - nil for a failure - kept when it comes (for the person who asked: a
    /// session begun again since keeps nothing of it), whoever is still waiting.
    private static func begin(_ songID: String, client: DeadwaxClient, person: Int) -> Task<SongCredits?, Never> {
        let asking = Task { @MainActor () -> SongCredits? in
            let answer = try? await client.call(Routes.songCredits, as: SongCredits.self, path: ["song_id": songID])
            if session.person == person {
                session.kept.keep(songID, answer)
                session.out[songID] = nil
            }
            return answer
        }
        session.out[songID] = asking
        return asking
    }
}
