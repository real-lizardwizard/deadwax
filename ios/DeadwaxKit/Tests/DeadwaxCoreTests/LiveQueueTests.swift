import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import DeadwaxCore

// Live queue pick-up (server 3.0.30): ui/src/lib/liveQueue.ts's rule as ui/test/resume.sim.cjs's "live" section tests it, the
// stream's life on waits that take no time, and the two things ResumeController is told (useResume.ts listen and openStream).

struct LiveQueueTests {
    // MARK: the rule

    /// listensLive: paused, in sight, the queue not everyone's - and not one of them missing. A Mac is never out of sight (LA-5).
    @Test func heardOfOnlyWhileAPokeCouldChangeAnything() {
        #expect(LiveQueue.listens(on: .iPhone, inFront: true, playing: false, mine: true))
        #expect(!LiveQueue.listens(on: .iPhone, inFront: false, playing: false, mine: true), "behind another app, or locked")
        #expect(LiveQueue.listens(on: .mac, inFront: false, playing: false, mine: true), "its window behind another")
        for device in [Device.iPhone, .mac] {
            #expect(!LiveQueue.listens(on: device, inFront: true, playing: true, mine: true), "a player playing keeps its queue")
            #expect(!LiveQueue.listens(on: device, inFront: true, playing: false, mine: false), "logins off, or break-glass")
        }
    }

    /// Whose queue it is comes from /me (Access.hasLibrary): with logins off, or signed in as the break-glass admin, no stream is
    /// ever opened - by whatever device, in front and paused.
    @Test func loginsOffAndTheBreakGlassAdminNeverOpenAStream() {
        let off = Access(me: Me(user: "local", admin: true, auth: "off"))
        let breakGlass = Access(me: Me(user: Access.breakGlassUser, admin: true, auth: "on"))
        let sam = Access(me: Me(user: "sam", admin: false, auth: "on"))
        for device in Device.allCases {
            for access in [off, breakGlass] {
                #expect(!LiveQueue.listens(on: device, inFront: true, playing: false, mine: access.hasLibrary))
            }
        }
        #expect(LiveQueue.listens(on: .iPhone, inFront: true, playing: false, mine: sam.hasLibrary))
    }

    /// pokeAsks, the sim's own nine: another device's always, this one's only when it isn't this app's own.
    @Test func whichSavesAreAskedAfter() {
        let mine = "phone-device-1"
        func asks(_ data: String, _ lastRev: Int?, _ flying: Int) -> Bool {
            LiveQueue.asks(data, device: mine, lastRev: lastRev, flying: flying)
        }
        #expect(asks(#"{"rev":4,"device":"desk-device-2"}"#, 4, 1), "another device's, whatever is out here")
        #expect(!asks(#"{"rev":4,"device":"phone-device-1"}"#, 4, 0), "the one last saved or taken")
        #expect(!asks(#"{"rev":5,"device":"phone-device-1"}"#, 4, 1), "a save still out: it may be that one")
        #expect(asks(#"{"rev":5,"device":"phone-device-1"}"#, 4, 0))
        #expect(asks(#"{"rev":5,"device":"phone-device-1"}"#, nil, 0))
        for unread in [#"{"rev":4}"#, "not json", "null", "", #"{"device":"phone-device-1"}"#] {
            #expect(asks(unread, 4, 0), "one that doesn't read is asked after: \(unread)")
        }
    }

    /// retryAfter: 30 s, then twice the last, 10 minutes at most.
    @Test func refusedItWaitsLongerEachTime() {
        #expect([1, 2, 3, 4, 5, 6, 400, 0].map(LiveQueue.retryAfter) == [30, 60, 120, 240, 480, 600, 600, 30])
        #expect(LiveQueue.settle == 2)
    }

    // MARK: the stream's life

    private struct Done: Error {}

    /// What `listen` did, a line for each thing, with each ask answered by the next of `answers` and stopped after `waits` waits.
    @MainActor
    private func life(_ answers: [Result<[EventStream.Frame], any Error>], waits: Int) async -> [String] {
        var did: [String] = []
        var asked = 0, waited = 0
        do {
            try await LiveQueue.listen(stream: {
                did.append("ask")
                defer { asked += 1 }
                let frames = try answers[min(asked, answers.count - 1)].get()
                return AsyncThrowingStream { (stream: AsyncThrowingStream<EventStream.Frame, any Error>.Continuation) in
                    for frame in frames { stream.yield(frame) }
                    stream.finish()
                }
            }, opened: { did.append($0 ? "opened first" : "opened") }, changed: { did.append($0) }, wait: {
                waited += 1
                if waited > waits { throw Done() }
                did.append("wait \(Int($0))")
            })
        } catch {
            did.append(error is Done ? "stopped" : "\(error)")
        }
        return did
    }

    private static func refusal(_ status: Int) -> APIFailure {
        .answered(.init(status: status, method: "GET", path: "/me/queue/changes", detail: nil))
    }

    @Test @MainActor func itIsAskedForAfterAMomentAndHandsOnEveryChange() async {
        let frames: [EventStream.Frame] = [.comment(""), .message(type: "changed", data: "a", id: ""), .comment(""),
                                           .message(type: "message", data: "never", id: ""), .message(type: "changed", data: "b", id: "")]
        #expect(await life([.success(frames)], waits: 1) == ["wait 2", "ask", "opened first", "a", "b", "stopped"])
    }

    /// Ended by deadwax, or no answer at all: lost, so asked again in 5 s, however often.
    @Test @MainActor func lostItIsAskedForAgainInFiveSeconds() async {
        #expect(await life([.success([]), .failure(APIFailure.other("")), .failure(URLError(.networkConnectionLost)), .success([])], waits: 4)
                == ["wait 2", "ask", "opened first", "wait 5", "ask", "wait 5", "ask", "wait 5", "ask", "opened", "stopped"])
    }

    /// Refused - a status, or an answer that isn't a stream: 30 s, 60, 120... and from 30 again once one has opened. One lost in
    /// between waits its 5 s and forgets nothing.
    @Test @MainActor func refusedItIsAskedForLessAndLess() async {
        let page = EventStream.NotTheStream(contentType: "text/html")
        let did = await life([.failure(Self.refusal(429)), .failure(page), .failure(URLError(.timedOut)), .failure(Self.refusal(502)),
                              .success([]), .failure(Self.refusal(401))], waits: 7)
        #expect(did.filter { $0.hasPrefix("wait") } == ["wait 2", "wait 30", "wait 60", "wait 5", "wait 120", "wait 5", "wait 30"])
    }

    /// Called off while it reads, it opens nothing more.
    @Test @MainActor func calledOffItEnds() async {
        var asked = 0
        let listening = Task { @MainActor in
            try await LiveQueue.listen(stream: {
                asked += 1
                return AsyncThrowingStream { _ in }
            }, opened: { _ in }, changed: { _ in }, wait: { _ in })
        }
        while asked == 0 { await Task.yield() }
        listening.cancel()
        await #expect(throws: CancellationError.self) { try await listening.value }
        #expect(asked == 1)
    }

    // MARK: the client's

    @Test func itIsAskedAsTheLogsStreamIsAndSaysNothingOfReach() async throws {
        let transport = FakeLineTransport()
        let heard = SignedOutHeard()
        let deadwax = DeadwaxClient(server: EventStreamTests.server, session: "s3ss10n", transport: transport,
                                    device: .iPhone) { failure, under in heard.hear(failure, under) }
        transport.answer(200, "text/event-stream; charset=utf-8",
                         [":", "", "event: changed", #"data: {"rev":7,"device":"desk-device-2"}"#, "", ":", ""])
        var frames: [EventStream.Frame] = []
        for try await frame in try await deadwax.queueChanges() { frames.append(frame) }
        #expect(frames == [.comment(""), .message(type: "changed", data: #"{"rev":7,"device":"desk-device-2"}"#, id: ""), .comment("")])
        let sent = try #require(transport.last)
        #expect(sent.method == "GET" && sent.url.path == "/deadwax/me/queue/changes" && sent.url.query == nil)
        #expect(sent.headers["Accept"] == "text/event-stream" && sent.headers["Cookie"] == SessionCookie.header("s3ss10n"))
        #expect(sent.timeout == EventStream.silence && sent.quiet)
        #expect(!deadwax.request(Routes.logStream).quiet && !deadwax.request(Routes.queue).quiet, "nothing else is")
        // a 401 is the session's end, as every route's is
        transport.answer(401, "application/json", [], body: #"{"detail":"Not signed in."}"#)
        await #expect(throws: APIFailure.self) { _ = try await deadwax.queueChanges() }
        #expect(heard.all.count == 1)
    }

    // MARK: what resume does of it

    private static let elsewhere = #"{"rev":9,"device":"desk-device-2"}"#
    private static func other(_ rev: Int = 9) -> QueueAnswer {
        answerOf(["1", "2", "3"], 2, 12, kept: keptOf(["1", "2", "3"], 2, 12, rev: rev))
    }

    /// A save heard of is asked after at once, the front's 15 s aside, and taken by the rules it always was.
    @Test func aSaveElsewhereIsAskedAfterAtOnceAndTaken() {
        let p = ResumePage(answer: answerOf(["1", "2"], 1, 30, kept: keptOf(["1", "2"], 1, 30)))
        #expect(p.asked(.get).count == 1 && p.player.restored.count == 1 && p.said.count == 1)
        p.focus()
        #expect(p.asked(.get).count == 1, "the front's own spacing")
        p.controller.poked(Self.elsewhere)
        p.ask(.get, 1).answer(Self.other())
        p.run(10)
        #expect(p.restored(1)?.ids == ["1", "2", "3"] && p.restored(1)?.index == 2 && p.restored(1)?.position == 12)
        #expect(!p.player.playing && p.said == ["Picked up from your Mac", "Picked up from your Mac"], "other songs: said")
        // the same songs, the Mac one further on: taken, and not said again
        p.controller.poked(#"{"rev":10,"device":"desk-device-2"}"#)
        p.ask(.get, 2).answer(answerOf(["1", "2", "3"], 0, 40, kept: keptOf(["1", "2", "3"], 0, 40, rev: 10)))
        p.run(10)
        #expect(p.restored(2)?.index == 0 && p.restored(2)?.position == 40 && p.said.count == 2)
        // and the next, straight after
        p.controller.poked(#"{"rev":11,"device":"desk-device-2"}"#)
        #expect(p.asked(.get).count == 4)
    }

    @Test func itsOwnSavesAndOnesWhilePlayingAskNothing() {
        let p = ResumePage(answer: answerOf(["1", "2"], 1, 30, kept: keptOf(["1", "2"], 1, 30, rev: 5)))
        p.controller.poked(#"{"rev":5,"device":"phone-device-1"}"#)
        #expect(p.asked(.get).count == 1, "the one it took")
        p.set(p.player.queue, playing: true)
        p.controller.poked(Self.elsewhere)
        p.controller.streamOpened(first: true)
        #expect(p.asked(.get).count == 1, "a player playing keeps its own queue")
        // its own pause, saved and heard of before it is answered
        p.play(5_000)
        p.set(p.player.queue, playing: false)
        p.run(10)
        #expect(p.controller.flying == 1)
        p.controller.poked(#"{"rev":6,"device":"phone-device-1"}"#)
        #expect(p.asked(.get).count == 1)
    }

    /// Changes not saved yet are saved, never replaced.
    @Test func changesHereAreSavedNotReplaced() {
        let p = ResumePage(answer: answerOf(["1", "2"], 1, 30, kept: keptOf(["1", "2"], 1, 30)))
        p.set(withNext(p.player.queue, queueOf(["9"])))
        p.controller.poked(Self.elsewhere)
        #expect(p.asked(.full).count == 1 && p.asked(.get).count == 1)
    }

    /// (LA-12) The Mac paused a second after the phone came to the front, before the stream was open: a paused Mac never saves
    /// again, so the first opening looks whatever was asked just before. One opened again after a loss is held to the 15 s.
    @Test func theFirstOpeningLooksAtOnceAndOneAfterALossUnderTheSpacing() {
        let p = ResumePage(answer: answerOf(["1", "2"], 1, 30, kept: keptOf(["1", "2"], 1, 30)))
        p.run(16_000)
        p.focus()
        p.ask(.get, 1).answer(answerOf(["1", "2"], 1, 30, kept: keptOf(["1", "2"], 1, 30)))
        p.run(2_200)
        p.controller.streamOpened(first: true)
        p.ask(.get, 2).answer(Self.other())
        p.run(10)
        #expect(p.restored(1)?.ids == ["1", "2", "3"] && p.restored(1)?.position == 12)
        p.run(5_000)
        p.controller.streamOpened(first: false)
        #expect(p.asked(.get).count == 3, "a proxy ending each stream at once: not asked every 5 s")
        p.run(10_000)
        p.controller.streamOpened(first: false)
        #expect(p.asked(.get).count == 4)
        p.controller.stop()
        p.controller.streamOpened(first: true)
        p.controller.poked(Self.elsewhere)
        #expect(p.asked(.get).count == 4, "signed out: nothing")
    }

    /// (LA-13) Repeat One here puts two copies after the song playing, so the queue in hand is other songs at each song the Mac
    /// moves to; the queue deadwax holds isn't, and the pick-up is said once.
    @Test(arguments: [Repeat.off, .one, .all]) func theSamePickUpIsSaidOnceWhateverRepeatIsHere(_ mode: Repeat) {
        let p = ResumePage()
        p.player.repeats = mode
        p.ask(.get, 0).answer(answerOf(["1", "2", "3"], 0, 3, kept: keptOf(["1", "2", "3"], 0, 3, rev: 5)))
        p.run(10)
        for (rev, index) in [(6, 1), (7, 2)] {
            p.controller.poked(#"{"rev":\#(rev),"device":"desk-device-2"}"#)
            p.asked(.get).last?.answer(answerOf(["1", "2", "3"], index, 9, kept: keptOf(["1", "2", "3"], index, 9, rev: rev)))
            p.run(10)
        }
        #expect(p.player.restored.count == 3 && p.player.queue.current?.id == "3")
        #expect(p.said == ["Picked up from your Mac"])
    }

    /// (LA-11) Refused by the player - a hand on the record - it is taken at the next look, not lost.
    @Test func oneThePlayerRefusesIsTakenAtTheNextLook() {
        let p = ResumePage(answer: answerOf(["1", "2"], 1, 30, kept: keptOf(["1", "2"], 1, 30)))
        p.player.playing = true // the player's own no; the controller still has it paused
        p.controller.poked(Self.elsewhere)
        p.ask(.get, 1).answer(Self.other())
        p.run(10)
        #expect(p.player.restored.count == 1 && p.said.count == 1)
        p.player.playing = false
        p.run(16_000)
        p.focus()
        p.ask(.get, 2).answer(Self.other())
        p.run(10)
        #expect(p.restored(1)?.ids == ["1", "2", "3"] && p.said.count == 2, "the very same save")
    }
}
