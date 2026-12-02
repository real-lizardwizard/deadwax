import DeadwaxCore
import Foundation
import Observation

/// The Library's pull's album (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)"; App Design's rule,
/// iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album"): Core's RandomAlbumAhead kept here,
/// held by the Library's root (LibraryView) - the phone's alone, the Mac having no pull. The album is picked as the
/// Library shows (`look`) and its songs asked of deadwax at once, as the person signed in (the album route, as the album
/// page asks) - so the band shows it, and the release plays songs already in hand, nothing awaited (`take`, which picks
/// the next and asks its songs in the same call). While deadwax can't be reached the pick is from the albums downloaded on
/// this phone, its songs those of it here, in hand at once (`here`). As ShuffleModel asks the Shuffle's first page ahead.
@MainActor
@Observable
final class RandomAlbumModel {
    private(set) var ahead = RandomAlbumAhead()

    /// What the band shows now: the album a release would play, or why none.
    var band: RandomPullBand { ahead.band }

    /// The band as a page draws it at `phase`: the album the release played while the page settles from it.
    func face(_ phase: PullShuffle.Phase) -> RandomPullBand { ahead.face(phase) }

    /// The Library shown, or something the pick hangs on changed: the pick kept while it may still be played, else a new
    /// one, its songs asked. `here` is the songs of a downloaded album on this phone (`downloaded`'s albums only).
    func look(from: AlbumList, albums: [IndexAlbum]?, playing: String?, client: DeadwaxClient?, player: PlayerModel,
              here: @escaping (IndexAlbum) -> (Album, [Song])?) {
        let inHand = Self.inHand(from, here: here)
        guard let ask = ahead.look(from: from, albums: albums, playing: playing, now: Self.now(), random: Self.chance,
                                   inHand: inHand) else { return }
        send(ask, client: client, player: player, inHand: inHand)
    }

    /// The release: the album in hand and its songs, to play from the first in this same call - and the next pick made,
    /// its songs asked now. Nil when there are none in hand (the pull never armed).
    func take(from: AlbumList, client: DeadwaxClient?, player: PlayerModel,
              here: @escaping (IndexAlbum) -> (Album, [Song])?) -> RandomAlbumAhead.Taken? {
        let inHand = Self.inHand(from, here: here)
        guard let taken = ahead.take(now: Self.now(), random: Self.chance, inHand: inHand) else { return nil }
        if let next = taken.next { send(next, client: client, player: player, inHand: inHand) }
        return taken
    }

    /// A new person: nothing picked, and nothing asked before lands.
    func reset() {
        ahead.reset()
    }

    private func send(_ ask: RandomAlbumAhead.Ask, client: DeadwaxClient?, player: PlayerModel,
                      inHand: @escaping (IndexAlbum) -> (Album, [Song])?) {
        guard let client else {
            ahead.failed(ask)
            return
        }
        // an unstructured task: the Library left before the answer doesn't call off the ask the release will play
        Task { [weak self] in
            do {
                let album = try await client.album(id: ask.album)
                guard let self else { return }
                if let again = self.ahead.answered(ask, album: album, now: Self.now(), random: Self.chance,
                                                   inHand: inHand) {
                    self.send(again, client: client, player: player, inHand: inHand)
                } else if let album, self.ahead.pick?.serial == ask.serial, self.ahead.band.armable {
                    // in hand: kept for Info, and its levels warmed when Normalization will level them - as the album
                    // page's Play has them
                    player.albumShown(album)
                }
            } catch {
                self?.ahead.failed(ask)
            }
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
