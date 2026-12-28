import Foundation
import Testing
@testable import DeadwaxCore

/// (28 Dec) What the player does about a song that won't play because Navidrome is down, or hangs, behind a deadwax that is
/// there - and that everything else is done as it was (Core's MusicDown).
@Suite struct MusicDownTests {
    private static let up = NavidromeStatus(configured: true, ok: true, server: "Navidrome 0.64.2")
    private static let down = NavidromeStatus(configured: true, ok: false, problem: "Can't reach Navidrome")
    private static let unset = NavidromeStatus(configured: false, ok: false)

    private func after(_ status: Int?, failure: PlayerWords.Failure = .unsupported, known: Bool = false, intends: Bool = true,
                       retried: Bool = true, on device: Device = .iPhone) -> MusicDown.After {
        MusicDown.after(failure, status: status, known: known, intendsToPlay: intends, retried: retried, device: device)
    }

    @Test func aSongIsAskedForAgainBeforeAnythingIsAskedAboutIt() {
        for device in Device.allCases {
            for status in [502, 503] {
                #expect(after(status, retried: false, on: device) == .usual(.retry))
                #expect(after(status, on: device) == .ask)
            }
        }
    }

    /// (Q12, row A) Nothing takes the connection deadwax makes: a 502 once it gives up, 10 s on, twice over - and the ask, deadwax
    /// waiting its 10 s again, gets nothing in its 3 s.
    @Test func aNavidromeThatTakesNoConnectionStopsTheRunAtTheFirstSong() {
        for device in Device.allCases {
            #expect(after(502, retried: false, on: device) == .usual(.retry))
            #expect(after(502, on: device) == .ask)
        }
        #expect(MusicDown.after(asking: .silence) == .away(sure: false))
    }

    /// (Q12, row B) It takes the connection and says nothing: the fetch gives up with no status, the network's failure, twice over.
    /// Said to be down a moment ago, it is neither asked for again nor asked about. The Apple TV stops at such a song by itself.
    @Test func aNavidromeThatSaysNothingStopsTheRunAtTheFirstSong() {
        for device in Device.allCases {
            #expect(after(nil, failure: .network, retried: false, on: device) == .usual(.retry))
            #expect(after(nil, failure: .network, on: device) == (device == .tv ? .usual(.stop) : .ask))
            #expect(after(nil, failure: .network, known: true, on: device) == .away(sure: true))
            #expect(after(nil, failure: .network, known: true, retried: false, on: device) == .away(sure: true))
        }
        #expect(MusicDown.after(asking: .silence) == .away(sure: false))
    }

    /// Every failure but a 502, a 503 or the network's own with no status, of a song meant to play: what the engine's own rule
    /// says, one for one.
    @Test func everyOtherFailureIsWhatItWas() {
        for device in Device.allCases {
            for failure in PlayerWords.Failure.allCases {
                for intends in [true, false] {
                    for retried in [true, false] {
                        let was = MusicDown.After.usual(PlayerWords.afterEngineFailure(failure, intendsToPlay: intends,
                                                                                       retried: retried, device: device))
                        for known in [true, false] {
                            for status in [nil, 200, 401, 404, 415, 416, 500, 504] as [Int?] {
                                if status == nil, failure == .network, intends { continue }
                                #expect(after(status, failure: failure, known: known, intends: intends, retried: retried,
                                              on: device) == was)
                            }
                            #expect(after(502, failure: failure, known: known, intends: false, retried: retried, on: device)
                                    == .usual(PlayerWords.afterEngineFailure(failure, intendsToPlay: false, retried: retried,
                                                                             device: device)), "paused: nothing is asked")
                        }
                        // the queue stopped, or the song to be asked for again: as it was, whatever the status
                        if was != .usual(.skip) { #expect(after(502, failure: failure, intends: intends, retried: retried, on: device) == was) }
                    }
                }
            }
        }
    }

    @Test func deadwaxsWordThatItIsDownIsAway() {
        #expect(MusicDown.after(asking: .said(Self.down)) == .away(sure: true))
        #expect(MusicDown.after(asking: .said(Self.unset)) == .away(sure: true), "none set up: none there")
    }

    @Test func silenceIsAway() {
        #expect(MusicDown.after(asking: .silence) == .away(sure: false))
    }

    @Test func anyOtherAnswerIsWhatItAlwaysWas() {
        #expect(MusicDown.after(asking: .said(Self.up)) == .usual(.skip))
        #expect(MusicDown.after(asking: .other) == .usual(.skip))
    }

    /// The run of songs passed over on the way to one on this phone: each fails once, and is neither asked for again nor
    /// asked about.
    @Test func saidOnceItStandsForTheRun() {
        #expect(after(502, known: true, retried: false) == .away(sure: true))
        #expect(after(502, known: true) == .away(sure: true))
        var word = MusicDown.Word()
        #expect(!word.stands(now: 0))
        word.said(now: 100, sure: true)
        #expect(word.stands(now: 100) && word.stands(now: 105) && !word.stands(now: 105.1))
        word.said(now: 104, sure: true)
        #expect(word.stands(now: 109) && word.until == 109, "said again at each")
        word.over()
        #expect(!word.stands(now: 104) && !word.stands(now: 0) && word.until < 0)
    }

    /// (Q12's second look) Silence is a guess: the song after is asked for, and only its failing too shuts the rest of the way.
    /// However long that one takes to fail, and its first failure is enough. A song that plays, or that the listener plays, ends it.
    @Test func silenceIsAGuessUntilTheNextSongFailsToo() {
        var word = MusicDown.Word()
        word.said(now: 100, sure: false)
        #expect(word.until < 0, "the next song is asked for")
        #expect(word.stands(now: 120))
        #expect(after(nil, failure: .network, known: word.stands(now: 120), retried: false) == .away(sure: true))
        word.said(now: 120, sure: true)
        #expect(word.until == 125 && word.stands(now: 121))
        for sure in [true, false] {
            word.said(now: 130, sure: sure)
            word.over()
            #expect(word == MusicDown.Word() && !word.stands(now: 130) && word.until < 0)
        }
    }

    /// Then as with deadwax out of reach: the phone and the Mac go on to a song that is here, the Apple TV stops. Only a song
    /// after this one counts, Repeat All or not: the queue isn't gone through on the way round to one before it.
    @Test func awayIsTheOutOfReachRule() {
        func away(_ here: [Bool], at index: Int, on device: Device) -> PlayerWords.AfterFailure {
            OfflinePlay.after(intendsToPlay: true, hereAfter: OfflinePlay.hereAfter(here, index: index, repeatAll: false), chosen: false,
                              device: device)
        }
        for device in Device.allCases {
            #expect(away([true, false, false, true], at: 1, on: device) == (device == .tv ? .stop : .skip))
            #expect(away([true, false, false, false], at: 1, on: device) == .stop)
        }
        #expect(NavidromeGate.musicUnavailable == "Your music isn't available right now")
    }

    /// The ask's answer, and (Q12-6) the retry's turn, which comes 1.5 s after the failure.
    @Test func anAnswerOrARetryHoursLateStartsNothing() {
        #expect(!MusicDown.tooLate(after: 0) && !MusicDown.tooLate(after: 3) && !MusicDown.tooLate(after: 5))
        #expect(!MusicDown.tooLate(after: PlayerWords.retryDelaySeconds))
        #expect(MusicDown.tooLate(after: 5.1) && MusicDown.tooLate(after: 7200))
    }

    // MARK: the ask

    private func answered(_ status: Int, _ body: String) async -> (MusicDown.Answer, FakeTransport) {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/navidrome/status", status, body)
        return (await deadwax.musicStatus(), transport)
    }

    @Test func itIsAskedOnceForThreeSecondsAtMost() async {
        let (answer, transport) = await answered(200, #"{"configured":true,"ok":false,"server":null,"problem":"refused"}"#)
        #expect(answer == .said(NavidromeStatus(configured: true, ok: false, problem: "refused")))
        #expect(transport.sent.map(\.url.path) == ["/deadwax/navidrome/status"] && transport.last?.timeout == 3)
        #expect(transport.last?.method == "GET")
    }

    /// deadwax answered, though not what was asked, a sign-in that has ended (the 401) among them; and a connection refused for
    /// what it is (a certificate's) is no silence.
    @Test func anAnswerThatIsNoWordIsNoSilence() async {
        for (status, body) in [(200, "<html>"), (200, #"{"configured":true}"#), (401, #"{"detail":"signed out"}"#), (500, "{}"),
                               (502, #"{"configured":true,"ok":false}"#)] {
            let (answer, _) = await answered(status, body)
            #expect(answer == .other, "\(status) \(body)")
        }
        for code in [URLError.Code.serverCertificateUntrusted, .badServerResponse, .cancelled] { #expect(await failed(code) == .other, "\(code)") }
    }

    @Test func nothingInTimeIsSilence() async {
        for code in [URLError.Code.timedOut, .cannotConnectToHost, .networkConnectionLost, .notConnectedToInternet] {
            #expect(await failed(code) == .silence, "\(code)")
        }
    }

    private func failed(_ code: URLError.Code) async -> MusicDown.Answer {
        let (deadwax, transport) = client()
        transport.fail(code)
        return await deadwax.musicStatus()
    }
}
