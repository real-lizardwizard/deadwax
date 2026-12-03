import DeadwaxCore
import SwiftUI

/// (2 Dec, after review - App Design's ruling, iphone-redesign.md "The random-album pull, ruled 2 Dec from its build") A
/// page of the Library's switch's pull, as the switch hands it: on the iPhone (iOS 18) the random album; on the Mac's
/// borrowed phone pages (Songs without a library of your own, Albums and Artists while Albums is Downloaded) the Library's
/// Shuffle exactly as before 2 Dec - 3.5's ring and `.library`'s words, armed by what the Shuffle can do, the release the
/// •••'s Shuffle. Nil on an iPhone on iOS 17, which reads no pull.
enum LibraryPagePull {
    case random(LibraryPull)
    case shuffle(state: ShufflePull, can: ShuffleCan, on: Bool, start: () -> Void)

    /// What the page's scroll view pulls by.
    @MainActor var pulling: PullShuffling {
        switch self {
        case .random(let pull): return pull.pulling
        case .shuffle(let state, let can, let on, let start):
            return PullShuffling(state: state, can: can, on: on, start: start)
        }
    }
}

/// What a page draws in the room its pull opens above the first row: the band, or the Mac's shuffle ring.
struct LibraryPullGraphic: View {
    let pull: LibraryPagePull

    var body: some View {
        switch pull {
        case .random(let random): RandomPullBandView(pull: random)
        case .shuffle(let state, let can, _, _): PullShuffleGraphic(state: state, can: can)
        }
    }
}

/// (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)") A page of the Library's switch's random pull,
/// as the switch hands it on the iPhone: the page's own ShufflePull, the Library's one random album (RandomAlbumModel -
/// every page plays an album, from the side shown), whether it pulls now (the page shown, on screen), the release's play,
/// what a pull starting does (after review: a pick that failed looked at again) and VoiceOver's Play a Random Album.
struct LibraryPull {
    let state: ShufflePull
    let random: RandomAlbumModel
    let on: Bool
    /// The album played, in the lift that releases the pull - nothing awaited first.
    let start: () -> Void
    /// A pull starting: a pick that failed, or was given up on, is looked at again (LibraryView's retryRandom).
    let began: () -> Void
    /// VoiceOver's Play a Random Album: the release's play with the pick in hand, else the band's line said.
    let asked: () -> Void

    /// What the page's scroll view pulls by: armed only when the band has an album with its songs in hand.
    @MainActor var pulling: PullShuffling { PullShuffling(state: state, band: random.band, on: on, start: start) }
}

extension View {
    /// (2 Dec, after review - App Design's ruling) VoiceOver's way to the random album, the band being hidden from it: an
    /// action on a page with the random pull, "Play a Random Album" (a menu item's words, titled), which does what a
    /// release does with the pick in hand, or says the band's line and plays nothing. Nothing drawn; the phone's alone -
    /// the Mac's shuffle pull, and a page with no pull, carry none.
    @ViewBuilder
    func randomAlbumAction(_ pull: LibraryPagePull?) -> some View {
        if case .random(let random) = pull {
            accessibilityAction(named: Text(RandomPullWords.playRandomAlbum.titled)) { random.asked() }
        } else {
            self
        }
    }
}

/// The band (iLibraryPull.dc.html; App Design's rule, iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a
/// random album"): drawn above a page's first row, from its foot up, in the room the pull opens. The album a release
/// plays - its cover (80), "Pull to play a random album" until the pull is far enough, then "Release to play" in the
/// accent, over the album's name and "artist · year · N songs" - or, words with no cover, why nothing plays: "Finding an
/// album…", "No albums here to play", "Nothing on this iPhone to play". It fades in with the pull as the shuffle's
/// graphic did, and holds the album played while the page settles from a release (none after a lift that played
/// nothing). VoiceOver doesn't read it: the page's Play a Random Album action (`randomAlbumAction`) is its way there.
struct RandomPullBandView: View {
    let pull: LibraryPull

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let phase = pull.state.pull.phase
        let band = pull.random.face(phase)
        let line = RandomPullWords.line(phase, band: band, device: Platform.device)
        let accent = RandomPullWords.accent(phase, band: band)
        HStack(spacing: RandomPullLook.gap) {
            if case .album(let album) = band {
                CoverImage(id: album.coverArt, size: RandomPullLook.cover)
                    .frame(width: RandomPullLook.cover, height: RandomPullLook.cover)
                    .clipShape(DWCorners.coverShape)
            }
            VStack(alignment: .leading, spacing: RandomPullLook.wordsGap) {
                Text(line)
                    .font(Typeface.Phone.text(.small).weight(.semibold))
                    .foregroundStyle(accent ? DWPalette.acc : DWPalette.t2)
                    .lineLimit(2)
                if case .album(let album) = band {
                    Text(album.name)
                        .font(Typeface.Phone.text(.topName).weight(.semibold))
                        .foregroundStyle(DWPalette.text)
                        .lineLimit(1)
                    Text(album.facts)
                        .font(Typeface.Phone.text(.small))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: RandomPullLook.height, alignment: .leading)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowRule) }
        .opacity(phase == .idle ? 0 : min(1, 0.3 + pull.state.pull.progress))
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: accent)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // (after review) a pull starting while the pick has failed looks again - its songs may land before the line
        .onChange(of: phase == .idle) { (_: Bool, idle: Bool) -> Void in
            if !idle { pull.began() }
        }
    }
}

/// (2 Dec) What the pull's pick hangs on, watched in a body of its own beside the Library's (LibraryView's background),
/// so the album playing changing redraws this and not the Library: where it is picked from (`from`, the Library's), that
/// list as the Library holds it (its kept shelf's serial) - offline, what is on this phone - and the album playing. Each
/// change looks at the pick again (`look`): kept while it may still be played, else another. (After review) A look that
/// changes nothing the band shows writes nothing the pages observe (RandomAlbumModel's `shown`), so no page redraws
/// either.
struct RandomPickWatch: View {
    let from: AlbumList
    let look: () -> Void

    @Environment(LibraryModel.self) private var library
    @Environment(DownloadModel.self) private var downloads
    @Environment(PlayerModel.self) private var player

    private struct Key: Equatable {
        let from: AlbumList
        let list: Int?
        let albumsHere: Int
        let songsHere: Int
        let playing: String?
    }

    var body: some View {
        Color.clear
            .onChange(of: key) { (_: Key, _: Key) -> Void in look() }
    }

    /// What is on this phone read only offline (as the Library's Shuffle reads it), so a download coming in online
    /// looks at nothing.
    private var key: Key {
        let offline = from == .downloaded
        var list: Int?
        if case .scope(let scope) = from { list = library.shelves[scope]?.serial }
        return Key(from: from, list: list, albumsHere: offline ? downloads.albumCount : 0,
                   songsHere: offline ? downloads.songsHere.count : 0, playing: player.current?.track.albumId)
    }
}

/// The band's sizes, as iLibraryPull.dc.html draws them (the page's own sides, 16, are the page's padding).
enum RandomPullLook {
    static let height: CGFloat = 112            // drawn: iLibraryPull band height
    static let cover: CGFloat = 80              // drawn: iLibraryPull band .cover width and height
    static let gap: CGFloat = 14                // drawn: iLibraryPull band gap
    static let wordsGap: CGFloat = 2            // drawn: iLibraryPull band .col gap
}
