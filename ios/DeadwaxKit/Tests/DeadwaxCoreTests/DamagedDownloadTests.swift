import Foundation
import Testing
@testable import DeadwaxCore

// (27 Nov, notes/ios.md "A damaged song stops looping") A downloaded song whose sound fails the check three times is the
// server's copy damaged: fetching it again brings the same bytes. It stays given up on across launches, and is asked for
// again only when deadwax gives its file another size (the server copy's identity) or a person taps Try again. Every
// other failure keeps its own rule.

private func song(size: Int64? = 1_000, format: String = "raw") -> DownloadRecord {
    DownloadRecord(id: "s1", albumID: "al-1", disc: 1, track: 1, format: format, suffix: format == "raw" ? "flac" : "mp3",
                   sizeExpected: format == "raw" ? size : nil, duration: 200, wantedAt: 1)
}

/// The record after `maxTries` copies arrived at their length and failed the sound check, as DownloadModel's `checked`
/// applies it.
private func damaged(size: Int64 = 1_000) -> DownloadRecord {
    var r = song(size: size)
    for at in 1...DownloadRules.maxTries {
        r = DownloadRules.apply(.taskMade("t\(at)"), to: r)
        r = DownloadRules.apply(.arrived(bytes: size, check: .unchecked, flac: nil, at: Int64(at)), to: r)
        r = DownloadRules.apply(.soundMismatch, to: r)
    }
    return r
}

/// A record given up on with `failure`, as `tried` leaves one.
private func failed(_ failure: DownloadFailure) -> DownloadRecord {
    var r = song()
    r.state = .failed
    r.tries = DownloadRules.maxTries
    r.failure = failure
    return r
}

@Suite struct DamagedDownloadTests {
    @Test func aDamagedSongStaysGivenUpOnAcrossLaunches() {
        let r = damaged()
        #expect(r.state == .failed && r.failure == .soundMismatch && r.tries == DownloadRules.maxTries)
        #expect(DownloadRules.isDamaged(r))
        var launched = r
        for _ in 0..<5 { launched = DownloadRules.apply(.launched, to: launched) }
        #expect(launched == r, "five launches: still given up on, and no try spent")
        #expect(DownloadRules.state(launched) == .failed(.soundMismatch))
        // short of the last try, a sound that didn't match is a try like any other
        var once = DownloadRules.apply(.arrived(bytes: 1_000, check: .unchecked, flac: nil, at: 1), to: song())
        once = DownloadRules.apply(.soundMismatch, to: once)
        #expect(once.state == .wanted && once.tries == 1 && !DownloadRules.isDamaged(once))
    }

    @Test func itIsAskedForAgainWhenTheServersCopyChanges() {
        let r = damaged(size: 1_000)
        #expect(DownloadRules.apply(.sizeAnswered(1_000), to: r) == r, "the same size: the same copy, still given up on")
        let changed = DownloadRules.apply(.sizeAnswered(994), to: r)
        #expect(changed.state == .wanted && changed.tries == 0 && changed.failure == nil && changed.wait == nil)
        #expect(changed.sizeExpected == 994, "fetched at the size deadwax gives now")
        #expect(!DownloadRules.isDamaged(changed))
        #expect(DownloadRules.apply(.sizeAnswered(0), to: r) == r, "no size is no answer")
        // a launch reads its album again, for that size
        #expect(DownloadRules.readsAgainAtLaunch(r))
    }

    @Test func tryAgainAsksItAfresh() {
        let r = damaged()
        let retried = DownloadRules.apply(.retry, to: r)
        #expect(retried.state == .wanted && retried.tries == 0 && retried.failure == nil)
        // a person's Download or Download Again asks it afresh; your library's or a playlist's ask leaves it
        #expect(DownloadRules.asked(r, byHand: true) == retried)
        #expect(DownloadRules.asked(r, byHand: false) == r)
        // asking a song that isn't given up on changes nothing
        let wanted = song()
        #expect(DownloadRules.asked(wanted, byHand: true) == wanted && DownloadRules.asked(wanted, byHand: false) == wanted)
    }

    @Test func everyOtherFailureKeepsItsRule() {
        let others: [DownloadFailure] = [.wrongSize, .unreadable, .unsaved, .offline(reason: "lost"),
                                         .timeout(reason: "slow"), .answered(status: 500, detail: nil)]
        for failure in others {
            let r = failed(failure)
            #expect(!DownloadRules.isDamaged(r), "\(failure.code)")
            let launched = DownloadRules.apply(.launched, to: r)
            #expect(launched.state == .wanted && launched.tries == r.tries, "\(failure.code): a launch's one more try")
            #expect(DownloadRules.asked(r, byHand: false).state == .wanted, "\(failure.code): any ask retries it")
            let sized = DownloadRules.apply(.sizeAnswered(990), to: r)
            #expect(sized.state == .failed && sized.tries == r.tries && sized.sizeExpected == 990,
                    "\(failure.code): a new size is kept, nothing else")
        }
        // a cancel and a wait are no try at all
        let out = DownloadRules.apply(.taskMade("t"), to: song())
        let cancelled = DownloadRules.apply(.cancelled(resume: nil), to: out)
        #expect(cancelled.state == .wanted && cancelled.tries == 0 && !DownloadRules.isDamaged(cancelled))
        let away = DownloadRules.apply(.noAnswer(.offline(reason: "lost"), resume: nil, counts: false), to: out)
        #expect(away.state == .wanted && away.tries == 0)
    }

    @Test func aSizeAnswerDoesWhatItDidForEverySongElse() {
        // a copy here of another length isn't the file deadwax has now: asked for again
        let here = DownloadRules.apply(.arrived(bytes: 1_000, check: .matched, flac: nil, at: 5), to: song())
        let replaced = DownloadRules.apply(.sizeAnswered(1_200), to: here)
        #expect(replaced.state == .wanted && replaced.bytes == nil && replaced.sizeExpected == 1_200 && replaced.tries == 0)
        // a copy whose length it is stays, the size learned
        let unsized = DownloadRules.apply(.arrived(bytes: 1_000, check: .matched, flac: nil, at: 5), to: song(size: nil))
        let learned = DownloadRules.apply(.sizeAnswered(1_000), to: unsized)
        #expect(learned.state == .done && learned.bytes == 1_000 && learned.sizeExpected == 1_000)
        // waiting: the size learned
        #expect(DownloadRules.apply(.sizeAnswered(1_200), to: song(size: nil)).sizeExpected == 1_200)
        // a transcode has no size
        let transcode = song(format: "mp3")
        #expect(DownloadRules.apply(.sizeAnswered(1_200), to: transcode) == transcode)
    }

    @Test func aLaunchReadsAgainOnlyTheAlbumsOfSongsInTrouble() {
        #expect(!DownloadRules.readsAgainAtLaunch(song()), "asked for, no try spent")
        var tried = song()
        tried.tries = 1
        #expect(DownloadRules.readsAgainAtLaunch(tried))
        #expect(DownloadRules.readsAgainAtLaunch(failed(.wrongSize)))
        var here = DownloadRules.apply(.arrived(bytes: 1_000, check: .matched, flac: nil, at: 5), to: song())
        here.tries = 2
        #expect(!DownloadRules.readsAgainAtLaunch(here), "here")
        var transcode = song(format: "mp3")
        transcode.tries = 1
        #expect(!DownloadRules.readsAgainAtLaunch(transcode), "a transcode has no size to compare")
    }

    @Test func itSaysSoInAListenersWords() {
        let server = try? ServerAddress.parse("10.0.0.2:8090").get()
        for admin in [false, true] {
            for device in [Device.iPhone, .mac] {
                let line = DownloadWords.failure(damaged().failure!, songID: "s1", server: server, admin: admin, device: device)
                #expect(line.text == "Can't keep this song: the copy on the server is damaged.")
                // the check's own words are for whoever runs deadwax alone
                #expect((line.detail != nil) == admin)
            }
        }
    }
}
