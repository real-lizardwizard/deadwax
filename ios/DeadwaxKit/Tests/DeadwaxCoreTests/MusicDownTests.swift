import Foundation
import Testing
@testable import DeadwaxCore

/// (28 Dec) What the player does about a song that won't play because Navidrome is down behind a deadwax that is there -
/// and that everything else is done as it was (Core's MusicDown).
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

    /// Every failure but a 502 or a 503 of a song meant to play: what the engine's own rule says, one for one.
    @Test func everyOtherFailureIsWhatItWas() {
        for device in Device.allCases {
            for failure in PlayerWords.Failure.allCases {
                for intends in [true, false] {
                    for retried in [true, false] {
                        let was = MusicDown.After.usual(PlayerWords.afterEngineFailure(failure, intendsToPlay: intends,
                                                                                       retried: retried, device: device))
                        for known in [true, false] {
                            for status in [nil, 200, 401, 404, 415, 416, 500, 504] as [Int?] {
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

    @Test func onlyAPlainWordThatItIsDownChangesAnything() {
        #expect(MusicDown.after(asking: Self.down) == .away)
        #expect(MusicDown.after(asking: Self.unset) == .away, "none set up: none there")
        #expect(MusicDown.after(asking: Self.up) == .usual(.skip))
        #expect(MusicDown.after(asking: nil) == .usual(.skip), "no answer is no word")
    }

    /// The run of songs passed over on the way to one on this phone: each fails once, and is neither asked for again nor
    /// asked about.
    @Test func saidOnceItStandsForTheRun() {
        #expect(after(502, known: true, retried: false) == .away)
        #expect(after(502, known: true) == .away)
        var word = MusicDown.Word()
        #expect(!word.stands(now: 0))
        word.said(now: 100)
        #expect(word.stands(now: 100) && word.stands(now: 105) && !word.stands(now: 105.1))
        word.said(now: 104)
        #expect(word.stands(now: 109), "said again at each")
        word.over()
        #expect(!word.stands(now: 104))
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

    @Test func anAnswerHoursLateStartsNothing() {
        #expect(!MusicDown.tooLate(after: 0) && !MusicDown.tooLate(after: 3) && !MusicDown.tooLate(after: 5))
        #expect(MusicDown.tooLate(after: 5.1) && MusicDown.tooLate(after: 7200))
    }

    // MARK: the ask

    private func answered(_ status: Int, _ body: String) async -> (NavidromeStatus?, FakeTransport) {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/navidrome/status", status, body)
        return (await deadwax.musicStatus(), transport)
    }

    @Test func itIsAskedOnceForThreeSecondsAtMost() async {
        let (answer, transport) = await answered(200, #"{"configured":true,"ok":false,"server":null,"problem":"refused"}"#)
        #expect(answer?.ok == false)
        #expect(transport.sent.map(\.url.path) == ["/deadwax/navidrome/status"] && transport.last?.timeout == 3)
        #expect(transport.last?.method == "GET")
    }

    @Test func whatCantBeReadIsNoAnswer() async {
        for (status, body) in [(200, "<html>"), (200, #"{"configured":true}"#), (401, #"{"detail":"signed out"}"#), (500, "{}"),
                               (502, #"{"configured":true,"ok":false}"#)] {
            let (answer, _) = await answered(status, body)
            #expect(answer == nil, "\(status) \(body)")
        }
        for code in [URLError.Code.timedOut, .cannotConnectToHost, .cancelled] {
            let (deadwax, transport) = client()
            transport.fail(code)
            let answer = await deadwax.musicStatus()
            #expect(answer == nil)
        }
    }
}
