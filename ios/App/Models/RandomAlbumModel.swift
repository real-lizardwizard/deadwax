import DeadwaxCore
import Foundation
import Observation
import UIKit

/// The Library's pull's album (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)"; App Design's rule,
/// iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album"): Core's RandomAlbumAhead kept here,
/// held by the Library's root (LibraryView) - the iPhone's alone, the Mac's borrowed pages keeping the Library's Shuffle.
/// The album is picked as the Library shows (`look`) and its songs asked of deadwax at once, as the person signed in (the
/// album route, as the album page asks) - so the band shows it, and the release plays songs already in hand, nothing
/// awaited (`take`, which picks the next and asks its songs in the same call). While deadwax can't be reached the pick is
/// from the albums downloaded on this phone, its songs those of it here, in hand at once (`here`). As ShuffleModel asks
/// the Shuffle's first page ahead.
///
/// (After review) What the pages draw and arm by (`shown`) is the only thing they observe, written only when it changes:
/// a look writes what the pick hangs on - the album playing among it - into `ahead`, which nothing draws, so a song
/// changing redraws no page. A failed ask is tried once more after RandomAlbumAhead.retryAfter, while the Library shows
/// (`again`, LibraryView's).
@MainActor
@Observable
final class RandomAlbumModel {
    @ObservationIgnored private(set) var ahead = RandomAlbumAhead()
    /// What the pages draw and arm by: written only when it changes.
    private(set) var shown = RandomAlbumAhead.Shown()

    /// What the band shows now: the album a release would play, or why none.
    var band: RandomPullBand { shown.band }

    /// The band as a page draws it at `phase`: the album the release played while the page settles from it.
    func face(_ phase: PullShuffle.Phase) -> RandomPullBand { shown.face(phase) }

    /// The pick failed, or was given up on: nothing arms until a look picks again.
    var stalled: Bool { ahead.stalled }

    /// The Library shown, or something the pick hangs on changed: the pick kept while it may still be played, else a new
    /// one, its songs asked. `here` is the songs of a downloaded album on this phone (`downloaded`'s albums only);
    /// `again` the one look after a failed ask's wait; `retrying`, this look being it.
    func look(from: AlbumList, albums: [IndexAlbum]?, playing: String?, client: DeadwaxClient?, player: PlayerModel,
              here: @escaping (IndexAlbum) -> (Album, [Song])?, again: @escaping () -> Void, retrying: Bool = false) {
        let inHand = Self.inHand(from, here: here)
        let ask = change { (ahead: inout RandomAlbumAhead) -> RandomAlbumAhead.Ask? in
            ahead.look(from: from, albums: albums, playing: playing, now: Self.now(), random: Self.chance,
                       inHand: inHand, retrying: retrying)
        }
        guard let ask else { return }
        send(ask, client: client, player: player, inHand: inHand, again: again)
    }

    /// The release (or VoiceOver's Play a Random Album): the album in hand and its songs, to play from the first in this
    /// same call - and the next pick made, its songs asked now. Nil when there are none in hand (the pull never armed).
    func take(from: AlbumList, client: DeadwaxClient?, player: PlayerModel,
              here: @escaping (IndexAlbum) -> (Album, [Song])?,
              again: @escaping () -> Void) -> RandomAlbumAhead.Taken? {
        let inHand = Self.inHand(from, here: here)
        let taken = change { (ahead: inout RandomAlbumAhead) -> RandomAlbumAhead.Taken? in
            ahead.take(now: Self.now(), random: Self.chance, inHand: inHand)
        }
        guard let taken else { return nil }
        if let next = taken.next { send(next, client: client, player: player, inHand: inHand, again: again) }
        return taken
    }

    /// A new person: nothing picked, and nothing asked before lands.
    func reset() {
        change { (ahead: inout RandomAlbumAhead) -> Void in ahead.reset() }
    }

    /// `ahead` changed, and what the pages draw written only when it is different.
    private func change<Result>(_ body: (inout RandomAlbumAhead) -> Result) -> Result {
        let result = body(&ahead)
        let now = ahead.shown
        if now != shown { shown = now }
        return result
    }

    private func send(_ ask: RandomAlbumAhead.Ask, client: DeadwaxClient?, player: PlayerModel,
                      inHand: @escaping (IndexAlbum) -> (Album, [Song])?, again: @escaping () -> Void) {
        guard let client else {
            failed(ask, again: again)
            return
        }
        // an unstructured task: the Library left before the answer doesn't call off the ask the release will play
        Task { [weak self] in
            do {
                let album = try await client.album(id: ask.album)
                guard let self else { return }
                let next = self.change { (ahead: inout RandomAlbumAhead) -> RandomAlbumAhead.Ask? in
                    ahead.answered(ask, album: album, now: Self.now(), random: Self.chance, inHand: inHand)
                }
                if let next {
                    self.send(next, client: client, player: player, inHand: inHand, again: again)
                } else if let album, self.ahead.pick?.serial == ask.serial, self.shown.band.armable {
                    // in hand: kept for Info, and its levels warmed when Normalization will level them - as the album
                    // page's Play has them
                    player.albumShown(album)
                }
            } catch {
                self?.failed(ask, again: again)
            }
        }
    }

    /// The ask failed: tried once more after a short wait (RandomAlbumAhead.retryAfter) - `again`, which looks only
    /// while the Library shows - unless another pick was made meanwhile, or this was that one more try. (Second review)
    /// Nor with the app in the background, read as the wait ends: `again` holds the Library's view as it was, its
    /// scenePhase with it.
    private func failed(_ ask: RandomAlbumAhead.Ask, again: @escaping () -> Void) {
        let tryAgain = change { (ahead: inout RandomAlbumAhead) -> Bool in ahead.failed(ask) }
        guard tryAgain else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(RandomAlbumAhead.retryAfter))
            guard let self, self.ahead.pick?.serial == ask.serial, self.ahead.stalled,
                  UIApplication.shared.applicationState != .background else { return }
            again()
        }
    }

    /// What is in hand at a pick: offline the songs of it on this phone; online nothing - deadwax is asked.
    private static func inHand(_ from: AlbumList,
                               here: @escaping (IndexAlbum) -> (Album, [Song])?) -> (IndexAlbum) -> (Album, [Song])? {
        from == .downloaded ? here : { _ in nil }
    }

    /// Plain chance: an index under `count`, the system's generator.
    private static func chance(_ count: Int) -> Int { Int.random(in: 0..<max(count, 1)) }

    /// Seconds, by the wall clock - a pick older than the Shuffle's first page may be is picked again.
    private static func now() -> Double { Date().timeIntervalSince1970 }
}
