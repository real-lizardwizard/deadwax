import Foundation
import Testing
@testable import DeadwaxCore

// The player and the album page while deadwax can't be reached (spec 3.7, 7.3), and Now Playing's ••• name (4.1).

@Suite struct OfflinePlayTests {
    // MARK: a song not on this phone

    @Test func aSongNotHereIsPassedOverToOneThatIs() {
        #expect(OfflinePlay.after(intendsToPlay: true, hereAfter: true, chosen: false, device: .iPhone) == .skip)
    }

    @Test func withNothingHereStillToComeThePlayerStopsOnIt() {
        #expect(OfflinePlay.after(intendsToPlay: true, hereAfter: false, chosen: false, device: .iPhone) == .stop)
    }

    @Test func theOneTappedInUpNextStopsOnItself() {
        //? the listener chose it: passing over it would play something they didn't ask for
        #expect(OfflinePlay.after(intendsToPlay: true, hereAfter: true, chosen: true, device: .iPhone) == .stop)
    }

    @Test func pausedItStops() {
        for here in [true, false] {
            #expect(OfflinePlay.after(intendsToPlay: false, hereAfter: here, chosen: false, device: .iPhone) == .stop)
        }
    }

    @Test func itIsNeverAskedForAgain() {
        //? no .retry in any case: nothing would answer
        for intends in [true, false] {
            for here in [true, false] {
                for chosen in [true, false] {
                    #expect(OfflinePlay.after(intendsToPlay: intends, hereAfter: here, chosen: chosen, device: .iPhone) != .retry)
                }
            }
        }
    }

    // MARK: the skip's notice

    @Test func oneSkipIsNamed() {
        var run = OfflinePlay.SkipRun()
        #expect(run.skipped(title: "Roads", now: 100, device: .iPhone) == "Skipped \"Roads\" - it isn't on this phone")
        #expect(run.count == 1)
    }

    @Test func aRunWithinTheNoticesTimeIsCounted() {
        var run = OfflinePlay.SkipRun()
        _ = run.skipped(title: "Roads", now: 100, device: .iPhone)
        #expect(run.skipped(title: "Undenied", now: 100.2, device: .iPhone) == "Skipped 2 songs that aren't on this phone")
        #expect(run.skipped(title: "Humming", now: 104.9, device: .iPhone) == "Skipped 3 songs that aren't on this phone")
        //? past the notice's 5 s, a new run
        #expect(run.skipped(title: "Mysterons", now: 110, device: .iPhone) == "Skipped \"Mysterons\" - it isn't on this phone")
    }

    /// (Q10) Several passed over in one move are said at once, and counted with a run's.
    @Test func severalAtOnceAreCounted() {
        var run = OfflinePlay.SkipRun()
        #expect(run.skipped(title: "Roads", songs: 1, now: 100, device: .iPhone) == "Skipped \"Roads\" - it isn't on this phone")
        #expect(run.skipped(title: "Undenied", songs: 5, now: 104, device: .iPhone) == "Skipped 6 songs that aren't on this phone")
        #expect(run.skipped(title: "Humming", songs: 5, now: 120, device: .mac) == "Skipped 5 songs that aren't on this Mac")
    }

    @Test func aSongWithNoTitleIsASong() {
        var run = OfflinePlay.SkipRun()
        #expect(run.skipped(title: "", now: 0, device: .iPhone) == "Skipped \"a song\" - it isn't on this phone")
        var again = OfflinePlay.SkipRun()
        #expect(again.skipped(title: nil, now: 0, device: .iPhone) == "Skipped \"a song\" - it isn't on this phone")
    }

    // MARK: the album page

    @Test func offlineTheAlbumPlaysWhatIsHereInItsOrder() {
        let songs = ["a", "b", "c", "d"].map { Song(id: $0) }
        let here: Set<String> = ["d", "b"]
        #expect(OfflineAlbum.playable(songs, here: { here.contains($0) }).map(\.id) == ["b", "d"])
        #expect(OfflineAlbum.playable(songs, here: { _ in false }).isEmpty)
    }

    @Test func thePagesOwnLine() {
        #expect(OfflineAlbum.note(online: true, haveSongs: true, gone: true, anyHere: true, device: .iPhone) == DownloadWords.albumGoneHere(.iPhone))
        #expect(OfflineAlbum.note(online: false, haveSongs: true, gone: true, anyHere: true, device: .iPhone) == DownloadWords.albumGoneHere(.iPhone))
        #expect(OfflineAlbum.note(online: false, haveSongs: false, gone: false, anyHere: false, device: .iPhone) == DownloadWords.albumNotHere(.iPhone))
        //? nothing of it here, gone: Phase 1's own gone line, not this one
        #expect(OfflineAlbum.note(online: true, haveSongs: false, gone: true, anyHere: false, device: .iPhone) == nil)
        #expect(OfflineAlbum.note(online: false, haveSongs: true, gone: false, anyHere: true, device: .iPhone) == nil)
        #expect(OfflineAlbum.note(online: true, haveSongs: true, gone: false, anyHere: false, device: .iPhone) == nil)
    }

    // MARK: Now Playing's •••

    @Test func nowPlayingsMoreSaysDownload() {
        #expect(NowPlayingWords.more(hasAlbum: true, download: true) == "More: info, go to album, download")
        #expect(NowPlayingWords.more(hasAlbum: false, download: true) == "More: info, download")
        #expect(NowPlayingWords.more(hasAlbum: true) == "More: info, go to album", "Phase 1's words, with no downloads")
    }
}
