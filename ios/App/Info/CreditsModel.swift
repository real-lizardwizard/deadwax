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
/// can't be reached - an answer kept is drawn, else no block, from the first frame (CreditsAsk.drawn). On the Mac, where
/// Info follows the selection, the ask waits for the selection to rest (`rest`, as the Library's lists do), so a row
/// passed with ↑↓ is never asked for.
///
/// (C2's review) Each answer is kept with its song's album and that album's writes when it was asked
/// (AppNavigation.albumWrites): Info hands the album's writes now with every song it shows, and an album written since
/// lets go of every answer kept for its songs (CreditsAsk.Kept.written) - so "Choose a release in Edit album" and its
/// note never outlive the release chosen. An ask is one per song AND per writes, so one begun before a write is never
/// shared by an Info after it.
@MainActor
@Observable
final class CreditsModel {
    /// What the block shows, for which song.
    private(set) var showing = CreditsAsk.Showing()

    /// The session's answers and the asks out - one person's: another's begins it again.
    private struct Session {
        var person: Int?
        var kept = CreditsAsk.Kept()
        /// The asks out, by song id and its album's writes when asked (`outKey`).
        var out: [String: Task<SongCredits?, Never>] = [:]
    }

    private static var session = Session()

    /// A selection's rest before it is asked for (the Library's lists' 200 ms).
    private static let rest: UInt64 = 200_000_000

    /// What the block shows for `songID` from Info's first frame (CreditsAsk.drawn): what was shown it, else what the
    /// session keeps of it, else "Loading credits" - the moment between Info drawing a song and its task beginning, so
    /// the last song's credits are never drawn under this one's name - but out of reach (`online` false), no block.
    func state(for songID: String, online: Bool) -> CreditsAsk.State {
        CreditsAsk.drawn(shown: showing.state(for: songID), kept: Self.session.kept.answer(songID), online: online)
    }

    /// Info shows `songID` now, of the album `album` written `writes` times: what the session keeps for it drawn at
    /// once - an album written since letting go of its songs' first; else - online - asked of deadwax (the one ask out
    /// for it, if there is one), after `rests` the selection's rest. Its answer lands only if this is still the newest
    /// ask.
    func show(songID: String, album: String?, writes: Int, person: Int, client: DeadwaxClient?, online: Bool,
              rests: Bool) async {
        Self.belong(to: person)
        if let album { Self.session.kept.written(album: album, writes: writes) }
        guard let asked = showing.show(songID, kept: Self.session.kept.answer(songID), online: online && client != nil),
              let client else { return }
        if rests {
            try? await Task.sleep(nanoseconds: Self.rest)
            guard !Task.isCancelled else { return }
        }
        let key = Self.outKey(songID, writes: writes)
        let out = Self.session.out[key] ?? Self.begin(songID, album: album, writes: writes, client: client, person: person)
        let answer = await out.value
        showing.land(asked, songID: songID, answer)
    }

    /// The session for `person`: another person's let go.
    private static func belong(to person: Int) {
        if session.person != person { session = Session(person: person) }
    }

    /// An ask's key: its song and its album's writes when asked.
    private static func outKey(_ songID: String, writes: Int) -> String {
        "\(writes)|\(songID)"
    }

    /// The one ask out for `songID` at its album's `writes`: its answer - nil for a failure - kept when it comes, with
    /// its album and those writes (for the person who asked: a session begun again since keeps nothing of it), whoever
    /// is still waiting.
    private static func begin(_ songID: String, album: String?, writes: Int, client: DeadwaxClient,
                              person: Int) -> Task<SongCredits?, Never> {
        let key = outKey(songID, writes: writes)
        let asking = Task { @MainActor () -> SongCredits? in
            let answer = try? await client.call(Routes.songCredits, as: SongCredits.self, path: ["song_id": songID])
            if session.person == person {
                session.kept.keep(songID, answer, album: album, writes: writes)
                session.out[key] = nil
            }
            return answer
        }
        session.out[key] = asking
        return asking
    }
}
