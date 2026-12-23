import Foundation
import Testing
@testable import DeadwaxCore

/// Requests for a download that replaces a copy (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23
/// Dec)"), where the web's TypeScript doesn't hold it (ReplaceVectorTests holds the rest): what is decoded leniently, the
/// answer's route, an answer whose reply never came, the refusal's line that goes as the row moves on, who may press what,
/// the question before Replace anyway, and the Mac's row - its button, its •••, its note, its chip and its accent.
@Suite struct FindAnotherRequestsTests {
    static let now: Int64 = 1_795_564_800_000
    static let heldWords = "This copy is waiting for you: 1 of its 10 songs looks like a fake FLAC, too few to refuse it."
    static let refusedWords = "The copy from bob is the same copy you have and there is no other source."

    static func job(_ id: Int, _ replaces: JobReplaces?, status: String = "complete", error: String? = nil,
                    notice: DownloadNotice? = nil, outcome: String? = nil, left: Int? = nil,
                    peer: String = "bob") -> DownloadJob {
        DownloadJob(id: id, status: status, artist: "Air", album: "Moon Safari", username: peer, error: error,
                    updatedAt: "2026-11-24T10:00:00+00:00", releaseMbid: "r1", outcome: outcome, filesDone: 10,
                    filesTotal: 10, matched: true, alternativesLeft: left, notice: notice, replaces: replaces)
    }

    static let held = JobReplaces(state: .held, path: "Air/Moon Safari (1998)", why: "findings",
                                  evidence: AudioCheckAlbum(flacs: 10, judged: 10, lossy: 1), words: heldWords,
                                  answers: [.replace, .another, .keep], sourcesLeft: 2)
    static let paused = JobReplaces(state: .paused, words: "It couldn't be put in place yet.", detail: "96 MB free",
                                    answers: [.replace, .keep])
    static let stopped = JobReplaces(state: .stopped, words: "The replace didn't finish.", answers: [.finish])
    static let failed = JobReplaces(state: .failed, answers: [.another])

    static func board(_ jobs: [DownloadJob], answering: [Int: Answering] = [:]) -> RequestsView {
        RequestsView.make(RequestsInput(jobs: jobs, answering: answering), now: now)
    }

    static func row(_ job: DownloadJob, answering: ReplaceAnswer? = nil) throws -> RequestRow {
        var on: [Int: Answering] = [:]
        if let answering, let seen = job.replaceSeen { on[job.id] = Answering(answer: answering, seen: seen) }
        let board = Self.board([job], answering: on)
        return try #require(RequestSection.allCases.lazy.compactMap { board.rows($0).first }.first)
    }

    static func labels(_ ways: RequestWays) -> [String] {
        ways.answers.map { (button: ReplaceCopy.Button) -> String in button.label }
    }

    // MARK: what is decoded

    @Test func whatAReplaceSaysIsReadLeniently() throws {
        let json = #"""
        {"jobs":[
        {"id":1,"status":"complete","replaces":{"path":"Air/Moon Safari (1998)","state":"held","why":"findings",
         "evidence":{"flacs":10,"checked":9,"unchecked":1,"judged":9,"unreadable":0,"lossy":1,"padded":0,"upsampled":0,
         "suspect":1,"borderline":2,"flagged":false,"issues":[],"evidence":{}},
         "words":"W","answers":["replace","undo","keep"],"sources_left":2},
         "earlier_sources":[{"username":"ann","directory":"d","refused":"7 of 10 songs"}],
         "notice":{"kind":"refused","text":"T.","said":"S","from":"ann","to":"bob","reason":"R"}},
        {"id":2,"status":"complete","replaces":{"state":"weighing","answers":null,"detail":7}},
        {"id":3,"status":"complete","replaces":{"answers":"keep"}},
        {"id":4,"status":"complete","replaces":null},
        {"id":5,"status":"complete"},
        {"id":6,"status":"complete","replaces":"yes"}
        ],"tracking_enabled":true}
        """#
        let jobs = try JSONDecoder().decode(JobsAnswer.self, from: Data(json.utf8)).jobs
        #expect(jobs.map { $0.id } == [1, 2, 3, 4, 5, 6])
        let first = try #require(jobs[0].replaces)
        #expect(first.state == .held && first.why == "findings" && first.words == "W" && first.detail == nil)
        #expect(first.answers == [.replace, .keep], "an answer this app doesn't know is no button")
        #expect(first.sourcesLeft == 2 && first.evidence?.lossy == 1 && first.evidence?.borderline == 2)
        #expect(jobs[0].earlierSources?.first?.refused == "7 of 10 songs")
        #expect(jobs[0].notice?.kind == "refused" && jobs[0].notice?.said == "S")
        // a state no server sends yet is kept, and drawn where the web draws it; one of another shape is unknown
        #expect(jobs[1].replaces?.state == ReplaceState(rawValue: "weighing"))
        #expect(jobs[1].replaces?.answers == [] && jobs[1].replaces?.detail == nil)
        #expect(ReplaceCopy.section(ReplaceState(rawValue: "weighing")) == .attention)
        #expect(jobs[2].replaces?.state == ReplaceState(rawValue: "") && jobs[2].replaces?.answers == [])
        // a server from before 3.0.14, and every other download: nothing
        #expect(jobs[3].replaces == nil && jobs[4].replaces == nil && jobs[5].replaces == nil)
    }

    @Test func findsAnswerSaysWhoIsLeftOut() throws {
        let json = #"""
        {"path":"Air/Moon Safari (1998)","known":false,"words":"deadwax doesn't know who this copy came from.",
         "people":[{"username":"bob","reason":"refused","why":"lossy","words":"Their copy looked lossy, 20 Dec","at":"2026-12-20"}]}
        """#
        let replaces = try JSONDecoder().decode(FindReplaces.self, from: Data(json.utf8))
        #expect(replaces.path == "Air/Moon Safari (1998)" && !replaces.known && replaces.people.count == 1)
        let left = try #require(replaces.people.first)
        #expect(left.username == "bob" && left.leftOut.reason == "refused" && left.leftOut.why == "lossy")
        #expect(ReplaceCopy.leftOutWords(left.leftOut) == "Their copy looked lossy, 20 Dec")
        #expect(ReplaceCopy.sourcesHead(replaces) == [ReplaceCopy.flacOnly, "deadwax doesn't know who this copy came from."])
    }

    // MARK: the route

    @Test func anAnswerIsTheRouteItNames() async throws {
        let (deadwax, transport) = client(session: "s.1")
        transport.answer("/deadwax/download/jobs/12/replacement", 200, #"{"status":"ok","answer":"keep"}"#)
        let answer: ReplacementAnswer = try await deadwax.answerReplacement(12, .keep, seen: ReplaceSeen(state: .held, peer: "bob"))
        #expect(answer == ReplacementAnswer(answer: .keep))
        #expect(transport.last?.method == "POST" && transport.last?.timeout == 60)
        #expect(transport.last?.url.path == "/deadwax/download/jobs/12/replacement")
        #expect(try sentJSON(transport.last) == ["answer": .string("keep"), "state": .string("held"), "peer": .string("bob")])
        // both, always: "" for a download with no peer, and a state this app doesn't know as it came
        _ = try await deadwax.answerReplacement(12, .another, seen: ReplaceSeen(state: ReplaceState(rawValue: "weighing"), peer: ""))
        #expect(try sentJSON(transport.last) == ["answer": .string("another"), "state": .string("weighing"), "peer": .string("")])
        // refused in words: the row says them
        transport.answer("/deadwax/download/jobs/12/replacement", 409,
                         #"{"detail":"That answer isn't open for this download as it stands now. Look at it again."}"#)
        do {
            _ = try await deadwax.answerReplacement(12, .replace, seen: ReplaceSeen(state: .held, peer: "bob"))
            Issue.record("expected a failure")
        } catch {
            #expect(!RequestOverlays.unanswered(error), "a refusal is an answer")
            let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.retryBroke)
            #expect(words.text == "That answer isn't open for this download as it stands now. Look at it again.")
            #expect(!Answering.changedSince(error))
        }
        // and the one that says the row had changed: told by its words, and drawn as sent
        transport.answer("/deadwax/download/jobs/12/replacement", 409,
                         #"{"detail":"This download has changed since you looked. Look again, then answer."}"#)
        do {
            _ = try await deadwax.answerReplacement(12, .replace, seen: ReplaceSeen(state: .held, peer: "bob"))
            Issue.record("expected a failure")
        } catch {
            #expect(Answering.changedSince(error) && !Answering.unheard(error))
            let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.retryBroke)
            #expect(words.text == ReplaceCopy.changedSince)
        }
        #expect(RequestOverlays.unanswered(URLError(.timedOut)))
    }

    // MARK: an answer, from its press to its end

    static let problem = RetryProblem.said(text: "It took too long.", detail: nil)
    static let refusal = APIFailure.answered(APIFailure.Answer(
        status: 409, method: "POST", path: "/download/jobs/1/replacement", detail: "That answer isn't open."))

    static let changed = APIFailure.answered(APIFailure.Answer(
        status: 409, method: "POST", path: "/download/jobs/1/replacement", detail: ReplaceCopy.changedSince))
    static let changedLine = RetryProblem.said(text: ReplaceCopy.changedSince, detail: nil)

    /// Nothing answered: the connection dropped on the way (`lost`), or was never made.
    static func offline(lost: Bool) throws -> APIFailure {
        let address = try ServerAddress.parse("http://deadwax.test").get()
        var none = APIFailure.NoAnswer(server: address, method: "POST", path: "/download/jobs/1/replacement",
                                       reason: "The network connection was lost.", device: .iPhone)
        none.lost = lost
        return .offline(none)
    }

    /// `answer` pressed on `job`'s own row, laid over it.
    static func pressing(_ answer: ReplaceAnswer, on job: DownloadJob,
                         over overlays: RequestOverlays = .none) throws -> (overlays: RequestOverlays, pressed: Answering) {
        let row = try Self.row(job)
        guard case .send(let laid, let pressed) = overlays.press(answer, on: row, jobs: [job]) else {
            throw NotSent()
        }
        return (laid, pressed)
    }
    struct NotSent: Error {}

    /// What a stale press, or a stale ask, leaves over the rows; nil for one that wasn't stale.
    static func stale(_ pressed: RequestOverlays.Pressed) -> RequestOverlays? {
        guard case .stale(let said) = pressed else { return nil }
        return said
    }
    static func stale(_ asked: RequestOverlays.Asked) -> RequestOverlays? {
        guard case .stale(let said) = asked else { return nil }
        return said
    }

    @Test func anAnswerIsSentForTheRowAsItWasPressed() throws {
        let held = Self.job(1, Self.held)
        let row = try Self.row(held)
        var before = RequestOverlays(problems: [1: Self.problem, 2: Self.problem], refusedIn: [1: ReplaceSeen(state: .held, peer: "bob")])
        guard case .send(let laid, let pressed) = before.press(.keep, on: row, jobs: [held]) else {
            Issue.record("it was sent")
            return
        }
        #expect(pressed.answer == .keep && pressed.seen == ReplaceSeen(state: .held, peer: "bob"))
        #expect(laid.answering == [1: pressed] && laid.problems == [2: Self.problem] && laid.refusedIn.isEmpty,
                "what the last try said is no longer the row's")
        // once: not again while it is on its way, nor while the row starts again
        #expect(laid.press(.keep, on: row, jobs: [held]) == .ignored)
        before.retrying = [1]
        #expect(before.press(.keep, on: row, jobs: [held]) == .ignored)
        #expect(RequestOverlays.none.press(.keep, on: try Self.row(held, answering: .keep), jobs: [held]) == .ignored, "a busy row")
        // a download that replaces nothing has no answers
        let plain = Self.job(3, nil, status: "failed", error: "x", left: 2)
        #expect(RequestOverlays.none.press(.another, on: try Self.row(plain), jobs: [plain]) == .ignored)
    }

    @Test func aRowThatIsntHowTheDownloadStandsNowSendsNothing() throws {
        // Try again of a copy that couldn't be placed is the very answer that replaces one the check wasn't sure of
        let paused = try Self.row(Self.job(1, Self.paused))
        #expect(paused.replace?.buttons.first?.answer == .replace && paused.replace?.buttons.first?.asks == false)
        #expect(RequestOverlays.none.press(.replace, on: paused, jobs: [Self.job(1, Self.held)]).isStale)
        // the same state, and another peer's copy
        let held = try Self.row(Self.job(1, Self.held))
        #expect(RequestOverlays.none.press(.keep, on: held, jobs: [Self.job(1, Self.held, peer: "ann")]).isStale)
        // no longer taking that answer; gone
        let narrower = JobReplaces(state: .held, answers: [.keep])
        #expect(RequestOverlays.none.press(.replace, on: held, jobs: [Self.job(1, narrower)]).isStale)
        #expect(RequestOverlays.none.press(.replace, on: held, jobs: []).isStale)
        // and no question is opened over it, nor over one already answered
        let question = try #require(ReplaceQuestion(held))
        #expect(question.seen == ReplaceSeen(state: .held, peer: "bob"))
        #expect(RequestOverlays.none.question(held, jobs: [Self.job(1, Self.held)]) == .ask(question))
        #expect(RequestOverlays.none.question(held, jobs: [Self.job(1, Self.held, peer: "ann")]).isStale)
        #expect(RequestOverlays.none.question(held, jobs: [Self.job(1, Self.paused)]).isStale)
        #expect(RequestOverlays.none.question(held, jobs: [Self.job(1, narrower)]).isStale)
        let going = try Self.pressing(.keep, on: Self.job(1, Self.held)).overlays
        #expect(going.question(held, jobs: [Self.job(1, Self.held)]) == .ignored)
    }

    @Test func aStalePressSaysTheDownloadHasChanged() throws {
        // a menu left open over bob's copy, and the download at ann's by now: Keep what I have sends nothing, and says so
        let bobs = try Self.row(Self.job(1, Self.held)), anns = Self.job(1, Self.held, peer: "ann")
        let before = RequestOverlays(problems: [1: Self.problem, 2: Self.problem], refusedIn: [1: ReplaceSeen(state: .held, peer: "bob")])
        let asked = try #require(ReplaceQuestion(bobs))
        // a press, a question that can't be opened, and the yes of one that has just stopped standing
        let said: [RequestOverlays?] = [Self.stale(before.press(.keep, on: bobs, jobs: [anns])),
                                        Self.stale(before.question(bobs, jobs: [anns])),
                                        Self.stale(before.press(asked.answer, on: try Self.row(anns), over: asked, jobs: [anns]))]
        for each in said {
            let line = try #require(each)
            #expect(line.problems == [1: Self.changedLine, 2: Self.problem] && line.answering.isEmpty)
            // it goes by the same rule as deadwax's own: not at the next look, nor before it, but as Requests is left
            // after it, once the row moves on again, and at the next press
            let looked = line.reconcile([anns, Self.job(2, nil)])
            #expect(line.left() == line && looked.problems[1] == Self.changedLine)
            #expect(looked.left().problems == [2: Self.problem])
            #expect(looked.reconcile([Self.job(1, Self.paused, peer: "ann"), Self.job(2, nil)]).problems == [2: Self.problem])
            #expect(try Self.pressing(.keep, on: anns, over: looked).overlays.problems == [2: Self.problem])
        }
        // gone, or replacing nothing any more: nobody to tell, and nothing laid down
        let nobody: [[DownloadJob]] = [[], [Self.job(1, nil)]]
        for jobs in nobody {
            #expect(before.press(.keep, on: bobs, jobs: jobs) == .stale(before))
            #expect(before.question(bobs, jobs: jobs) == .stale(before))
        }
        // over an answer already on its way, or a row starting again: nothing, whatever the older row showed
        let going = try Self.pressing(.keep, on: anns).overlays
        #expect(going.press(.replace, on: bobs, jobs: [anns]) == .ignored && going.question(bobs, jobs: [anns]) == .ignored)
        let again = RequestOverlays(retrying: [1])
        #expect(again.press(.keep, on: bobs, jobs: [anns]) == .ignored && again.question(bobs, jobs: [anns]) == .ignored)
        // and a busy row
        let busy = try Self.row(Self.job(1, Self.held), answering: .keep)
        #expect(before.press(.replace, on: busy, jobs: [anns]) == .ignored && before.question(busy, jobs: [anns]) == .ignored)
    }

    @Test func anAnswerWaitsUntilTheRowShowsItWasTaken() throws {
        let pressed = Answering(answer: .replace, seen: ReplaceSeen(state: .held, peer: "bob"))
        let overlays = RequestOverlays(answering: [1: pressed, 2: pressed, 3: pressed, 4: pressed, 5: pressed])
        let narrower = JobReplaces(state: .held, answers: [.keep])
        let next = overlays.reconcile([Self.job(1, Self.held), Self.job(2, JobReplaces(state: .replacing)), Self.job(3, narrower),
                                       Self.job(5, Self.held, peer: "ann")])
        #expect(next.answering == [1: pressed], "still held and taking it; moved on; no longer taking it; gone; another's copy")
        #expect(next.problems.isEmpty, "deadwax answered: it is only not seen yet")
    }

    @Test func whichFailuresLeaveTheAnswerUnheard() throws {
        // a dropped connection may have carried the answer there; one never made can't have
        let dropped = try Self.offline(lost: true), none = try Self.offline(lost: false)
        #expect(Answering.unheard(dropped) && !Answering.unheard(none))
        #expect(Answering.unheard(URLError(.timedOut)) && Answering.unheard(URLError(.networkConnectionLost)))
        #expect(!Answering.unheard(URLError(.notConnectedToInternet)) && !Answering.unheard(Self.refusal))
        // an answer's rule alone: a Get and an ordinary download take a dropped connection as they always have
        #expect(!RequestOverlays.unanswered(dropped) && !RequestOverlays.unanswered(URLError(.networkConnectionLost)))
    }

    @Test func anAnswerWithNoReplyWaitsForTheNextLookAndComesBackIfItWasntTaken() throws {
        let held = Self.job(1, Self.held)
        for error in [try Self.offline(lost: true) as any Error, URLError(.timedOut)] {
            let sent = try Self.pressing(.keep, on: held)
            let unheard = sent.overlays.answerFailed(1, sent.pressed, error, saying: Self.problem, jobs: [held])
            #expect(unheard.answering[1]?.unheard == Self.problem && unheard.problems.isEmpty, "the row goes on waiting")
            // the look: where it stood, taking the same answers - its buttons back, and why
            let back = unheard.reconcile([held])
            #expect(back.answering.isEmpty && back.problems == [1: Self.problem])
            #expect(back.refusedIn == [1: sent.pressed.seen], "said while the row stands there")
            // the look: kept - it was taken after all, and nothing is said
            let kept = unheard.reconcile([Self.job(1, JobReplaces(state: .kept))])
            #expect(kept.answering.isEmpty && kept.problems.isEmpty && kept.refusedIn.isEmpty)
            // the look: held again, by another peer's copy - taken after all
            let another = unheard.reconcile([Self.job(1, Self.held, peer: "ann")])
            #expect(another.answering.isEmpty && another.problems.isEmpty)
        }
    }

    @Test func aRefusalIsSaidWhereItWasPressedAndNowhereElse() throws {
        let held = Self.job(1, Self.held)
        let sent = try Self.pressing(.keep, on: held)
        for error in [Self.refusal, try Self.offline(lost: false)] {
            let refused = sent.overlays.answerFailed(1, sent.pressed, error, saying: Self.problem, jobs: [held])
            #expect(refused.answering.isEmpty && refused.problems == [1: Self.problem] && refused.refusedIn == [1: sent.pressed.seen])
            // it goes once the row moves on: another state, another's copy, gone
            #expect(refused.reconcile([held]) == refused)
            let movedOn: [[DownloadJob]] = [[Self.job(1, Self.paused)], [Self.job(1, Self.held, peer: "ann")], []]
            for jobs in movedOn {
                let next = refused.reconcile(jobs)
                #expect(next.problems.isEmpty && next.refusedIn.isEmpty)
            }
        }
        // a look has already shown the row moved on - narrower answers keep the press, so it is still the row's - and the
        // refusal comes after: its buttons back, and nothing said about what is no longer there
        for now in [Self.job(1, Self.paused), Self.job(1, Self.held, peer: "ann")] {
            let late = sent.overlays.answerFailed(1, sent.pressed, Self.refusal, saying: Self.problem, jobs: [now])
            #expect(late.answering.isEmpty && late.problems.isEmpty && late.refusedIn.isEmpty)
        }
        // the look took the press down first, and another answer is on its way by now: that one is left alone
        let looked = sent.overlays.reconcile([Self.job(1, Self.paused)])
        let next = try Self.pressing(.replace, on: Self.job(1, Self.paused), over: looked)
        #expect(next.overlays.answerFailed(1, sent.pressed, Self.refusal, saying: Self.problem, jobs: [Self.job(1, Self.paused)])
                == next.overlays)
    }

    @Test func aDownloadThatHadChangedIsSaidUntilItHasBeenSeenAsItIs() throws {
        let bobs = Self.job(1, Self.held), anns = Self.job(1, Self.held, peer: "ann")
        let sent = try Self.pressing(.keep, on: bobs)
        // refused on the row as it was drawn: its buttons back, and the sentence
        let refused = sent.overlays.answerFailed(1, sent.pressed, Self.changed, saying: Self.changedLine, jobs: [bobs])
        #expect(refused.answering.isEmpty && refused.problems == [1: Self.changedLine])
        #expect(refused.left() == refused, "Requests left before the look: nobody has seen the row as it is")
        // the very look that shows the change: still said, over the copy it is at now, and at every look like it
        let looked = refused.reconcile([anns])
        #expect(looked.problems == [1: Self.changedLine] && looked.refusedIn == [1: ReplaceSeen(state: .held, peer: "ann")])
        #expect(looked.reconcile([anns]) == looked)
        // it goes as Requests is left, once the row has moved on again, and at the next press
        #expect(looked.left().problems.isEmpty && looked.left().refusedIn.isEmpty)
        #expect(looked.left().reconcile([anns]).problems.isEmpty, "and doesn't come back")
        let others: [DownloadJob] = [Self.job(1, Self.paused, peer: "ann"), bobs, Self.job(1, nil), Self.job(2, Self.held)]
        for moved in others {
            #expect(looked.reconcile([moved]).problems.isEmpty)
        }
        #expect(try Self.pressing(.keep, on: anns, over: looked).overlays.problems.isEmpty)
        // a row gone, or no longer a replace, by that first look has nobody to tell
        #expect(refused.reconcile([]).problems.isEmpty && refused.reconcile([Self.job(1, nil)]).problems.isEmpty)
        #expect(refused.reconcile([]).changed.isEmpty && refused.reconcile([Self.job(1, nil)]).changed.isEmpty)
    }

    @Test func aChangeALookHasAlreadyShownIsSaidAllTheSame() throws {
        // the look came first and took the press down; then the refusal: the row has moved, and that is what it says
        let anns = Self.job(1, Self.held, peer: "ann")
        let sent = try Self.pressing(.keep, on: Self.job(1, Self.held))
        let looked = sent.overlays.reconcile([anns])
        #expect(looked.answering.isEmpty)
        let refused = looked.answerFailed(1, sent.pressed, Self.changed, saying: Self.changedLine, jobs: [anns])
        #expect(refused.problems == [1: Self.changedLine] && refused.reconcile([anns]).problems == [1: Self.changedLine])
        // an answer pressed since on the row as it is now is left alone: it gets a reply of its own
        let next = try Self.pressing(.keep, on: anns, over: looked)
        #expect(next.overlays.answerFailed(1, sent.pressed, Self.changed, saying: Self.changedLine, jobs: [anns]) == next.overlays)
        // leaving Requests takes no other line
        let other = next.overlays.answerFailed(1, next.pressed, Self.refusal, saying: Self.problem, jobs: [anns])
        #expect(other.problems == [1: Self.problem] && other.left() == other)
    }

    @Test func theYesIsAboutTheCopyItsQuestionWasOpenedOver() throws {
        let bobs = Self.job(1, Self.held), anns = Self.job(1, Self.held, peer: "ann")
        let asked = try #require(ReplaceQuestion(try Self.row(bobs)))
        #expect(asked.answer == .replace)
        guard case .send(_, let pressed) = RequestOverlays.none.press(asked.answer, on: try Self.row(bobs), over: asked, jobs: [bobs]) else {
            Issue.record("it was sent")
            return
        }
        #expect(pressed.answer == .replace && pressed.seen == asked.seen)
        // the yes finds its row by its key, whatever it shows by now, and none that has left Needs attention
        #expect(Self.board([anns]).pressed(asked)?.replace?.peer == "ann")
        #expect(Self.board([Self.job(1, JobReplaces(state: .replacing))]).pressed(asked) == nil)
        // the row and the download both at ann's by now, agreeing with each other and not with the question
        #expect(RequestOverlays.none.press(.replace, on: try Self.row(anns), over: asked, jobs: [anns]).isStale)
    }

    @Test func theTimerLetsGoOfItsOwnPressAlone() throws {
        let held = Self.job(1, Self.held)
        let first = try Self.pressing(.keep, on: held)
        // refused, and the same answer pressed again in the same state: another press
        let refused = first.overlays.answerFailed(1, first.pressed, Self.refusal, saying: Self.problem, jobs: [held])
        let second = try Self.pressing(.keep, on: held, over: refused)
        #expect(second.pressed.answer == first.pressed.answer && second.pressed.seen == first.pressed.seen)
        #expect(second.pressed != first.pressed)
        #expect(second.overlays.letGo(first.pressed) == second.overlays, "the first press's time is up: not the second's")
        #expect(second.overlays.letGo(second.pressed).answering.isEmpty)
    }

    @Test func sameSourceAgainOnAReplaceIsSaidByTheSameRule() throws {
        let failed = Self.job(1, Self.failed, status: "failed", error: "x")
        let seen = try #require(failed.replaceSeen)
        let going = RequestOverlays(retrying: [1, 2])
        let refused = going.retryFailed(1, saying: Self.problem, seen: seen, jobs: [failed])
        #expect(refused.retrying == [2] && refused.problems == [1: Self.problem] && refused.refusedIn == [1: seen])
        let moved = going.retryFailed(1, saying: Self.problem, seen: seen, jobs: [Self.job(1, JobReplaces(state: .coming), status: "queued")])
        #expect(moved.retrying == [2] && moved.problems.isEmpty)
        // an ordinary download's stays until it is asked again, wherever it stands
        let plain = going.retryFailed(2, saying: Self.problem, seen: nil, jobs: [])
        #expect(plain.retrying == [1] && plain.problems == [2: Self.problem] && plain.refusedIn.isEmpty)
        #expect(plain.reconcile([Self.job(2, nil, status: "downloading")]).problems == [2: Self.problem])
        #expect(plain.asked(2).problems.isEmpty)
    }

    @Test func clearDoneNeverTakesARowThatWaitsForAnAnswer() {
        let jobs = [Self.job(1, Self.held), Self.job(2, Self.paused), Self.job(3, Self.stopped),
                    Self.job(4, JobReplaces(state: .checking)), Self.job(5, JobReplaces(state: .replacing)),
                    Self.job(6, Self.failed, status: "failed"), Self.job(7, JobReplaces(state: .kept)),
                    Self.job(8, nil, status: "organized", outcome: "filed")]
        #expect(RequestOverlays.finishedIds(jobs) == [6, 7, 8])
        #expect(RequestOverlays.none.toClear(jobs).sorted() == [6, 7, 8])
        #expect(Self.board(Array(jobs.prefix(5))).clearable == false)
        #expect(Self.board(jobs).clearable)
    }

    // MARK: who may press what

    @Test func eachPersonMayPressWhatTheirPermissionsAllow() throws {
        let row = try Self.row(Self.job(1, Self.held))
        let both = row.ways(gets: true, looksAfter: true)
        #expect(Self.labels(both) == ["Replace anyway", "Try another source", "Keep what I have"])
        #expect(!both.nextPeer && !both.askAgain && !both.getOff && !both.replaceOff && both.asks?.answer == .replace)
        // without Get albums: every answer but the one that starts a download - and why
        let looks = row.ways(gets: false, looksAfter: true)
        #expect(Self.labels(looks) == ["Replace anyway", "Keep what I have"] && looks.getOff && !looks.replaceOff)
        // without Look after the library: nothing to press, and why
        let gets = row.ways(gets: true, looksAfter: false)
        #expect(gets.none && gets.replaceOff && !gets.getOff)
        // one stopped as any download stops: Same source again needs both
        let stopped = try Self.row(Self.job(2, Self.failed, status: "failed", error: "the transfer errored", left: 2))
        #expect(stopped.nextPeer == nil, "never an ordinary Another source")
        #expect(stopped.ways(gets: true, looksAfter: true).askAgain)
        #expect(!stopped.ways(gets: true, looksAfter: false).askAgain && stopped.ways(gets: true, looksAfter: false).replaceOff)
        #expect(!stopped.ways(gets: false, looksAfter: true).askAgain && stopped.ways(gets: false, looksAfter: true).getOff)
        // an ordinary one never minds Look after the library
        let plain = try Self.row(Self.job(3, nil, status: "failed", error: "the transfer errored", left: 2))
        for looksAfter in [false, true] {
            let ways = plain.ways(gets: true, looksAfter: looksAfter)
            #expect(ways.nextPeer && ways.askAgain && ways.answers.isEmpty && !ways.replaceOff && !ways.getOff)
            #expect(plain.ways(gets: false, looksAfter: looksAfter).getOff)
        }
    }

    @Test func aCopyTheCheckRefusedNeverOffersTheSameSourceAgain() throws {
        let notice = DownloadNotice(text: Self.refusedWords, kind: "refused", said: "S", from: "bob")
        let refused = JobReplaces(state: .failed, words: Self.refusedWords, answers: [])
        let row = try Self.row(Self.job(1, refused, status: "failed", error: Self.refusedWords, notice: notice, left: 0))
        #expect(row.askAgain == nil && row.nextPeer == nil && row.ways(gets: true, looksAfter: true).none)
        // its reason once, as sent, in the notice's place - the phone's one red line, the Mac's note
        #expect(row.reason == Self.refusedWords && row.noticeIsReason && row.notice == Self.refusedWords)
        #expect(!row.reasonTell && row.reasonDetail == nil)
        let spoken = RequestSpoken.card(row, runs: true, gets: true, looksAfter: true)
        #expect(spoken.components(separatedBy: Self.refusedWords).count == 2, "said once")
    }

    // MARK: the question before Replace anyway

    @Test func theQuestionStaysOnlyWhileTheRowTakesTheAnswer() throws {
        let held = Self.board([Self.job(1, Self.held)])
        let asked = try #require(ReplaceQuestion(try Self.row(Self.job(1, Self.held))))
        #expect(asked.key == RequestRow.key(job: 1) && asked.seen == ReplaceSeen(state: .held, peer: "bob"))
        #expect(held.questioned(asked, gets: false, looksAfter: true)?.key == asked.key, "a replace is no download of its own")
        #expect(held.questioned(asked, gets: true, looksAfter: true)?
            .question(asked, gets: true, looksAfter: true)?.answer == .replace)
        #expect(held.questioned(nil, gets: true, looksAfter: true) == nil)
        #expect(held.questioned(asked, gets: true, looksAfter: false) == nil, "no longer allowed")
        #expect(Self.board([Self.job(9, Self.held)]).questioned(asked, gets: true, looksAfter: true) == nil, "another row")
        // an answer on its way, moved on, or paused (whose Try again asks nothing first)
        let pressed = Self.board([Self.job(1, Self.held)], answering: [1: Answering(answer: .keep, seen: asked.seen)])
        #expect(pressed.questioned(asked, gets: true, looksAfter: true) == nil)
        for state in [Self.paused, Self.stopped, JobReplaces(state: .replacing), JobReplaces(state: .kept)] {
            #expect(Self.board([Self.job(1, state)]).questioned(asked, gets: true, looksAfter: true) == nil, "\(state.state)")
        }
        // an ordinary row has none to ask
        #expect(ReplaceQuestion(try Self.row(Self.job(3, nil, status: "failed", error: "x", left: 2))) == nil)
    }

    @Test func theQuestionIsAboutOnePeersCopy() throws {
        // asked over bob's; answered on the web while the app was away, and the next source's copy waits on the same row
        let asked = try #require(ReplaceQuestion(try Self.row(Self.job(1, Self.held))))
        let anns = Self.board([Self.job(1, Self.held, peer: "ann")])
        #expect(anns.rows(.attention).map { $0.key } == [asked.key], "the same row")
        #expect(anns.questioned(asked, gets: true, looksAfter: true) == nil)
        #expect(anns.rows(.attention).first?.question(asked, gets: true, looksAfter: true) == nil)
        // and asking again is about hers
        let again = try #require(ReplaceQuestion(try Self.row(Self.job(1, Self.held, peer: "ann"))))
        #expect(anns.questioned(again, gets: true, looksAfter: true)?.key == asked.key)
    }

    // MARK: the Mac's row

    @Test func theMacsButtonIsTheMainAnswerAndTheRestItsMore() throws {
        let row = try Self.row(Self.job(1, Self.held))
        #expect(RequestAction.buttons(row, gets: true, looksAfter: true) == [.replace])
        #expect(RequestAction.more(row, gets: true, looksAfter: true) == [.another, .keep])
        #expect(RequestAction.offered(row, gets: true, online: true, looksAfter: true) == [.replace, .another, .keep])
        #expect(RequestAction.offered(row, gets: true, online: true).isEmpty, "without Look after the library")
        #expect(RequestAction.replace.words(row) == "Replace anyway" && RequestAction.keep.words(row) == "Keep what I have")
        #expect(RequestAction.finish.words(row) == "", "one the row doesn't take")
        #expect(RequestAction.replace.leads(row) && !RequestAction.keep.leads(row) && !RequestAction.nextPeer.leads(row))
        // while an answer is on its way: the one pressed says what it does, and nothing else is offered
        let going = try Self.row(Self.job(1, Self.held), answering: .keep)
        #expect(going.busy && RequestAction.buttons(going, gets: true, looksAfter: true) == [.keep])
        #expect(RequestAction.keep.words(going) == "Keeping yours\u{2026}")
        #expect(RequestAction.more(going, gets: true, looksAfter: true).isEmpty)
        // stopped part way: Finish replacing alone; failed: its one answer the main, Same source again its •••
        #expect(RequestAction.buttons(try Self.row(Self.job(2, Self.stopped)), gets: true, looksAfter: true) == [.finish])
        let failed = try Self.row(Self.job(3, Self.failed, status: "failed", error: "the transfer errored"))
        #expect(RequestAction.buttons(failed, gets: true, looksAfter: true) == [.another])
        #expect(RequestAction.more(failed, gets: true, looksAfter: true) == [.askAgain])
        #expect(RequestAction.another.leads(failed))
        #expect(RequestAction.allCases.allSatisfy { (action: RequestAction) -> Bool in
            action.answer.map { (answer: ReplaceAnswer) -> Bool in RequestAction.of(answer) == action } ?? true
        })
        #expect(ReplaceAnswer.allCases.allSatisfy { (answer: ReplaceAnswer) -> Bool in RequestAction.of(answer).answer == answer })
    }

    @Test func theMacsAccentIsTheFirstThisPersonMayPress() {
        let board = Self.board([Self.job(1, Self.held), Self.job(2, nil, status: "failed", error: "x", left: 2)])
        var rows: [String: RequestRow] = [:]
        for row in board.rows(.attention) { rows[row.key] = row }
        let lines = RequestFilter.all.lines(board)
        #expect(RequestColumns.primary(lines, rows: rows, gets: true, looksAfter: true) == "job-1")
        #expect(RequestColumns.primary(lines, rows: rows, gets: true, looksAfter: false) == "job-2", "a button not drawn takes none")
        #expect(RequestColumns.primary(lines, rows: rows, gets: false, looksAfter: true) == "job-1")
        #expect(RequestColumns.primary(lines, rows: rows, gets: false, looksAfter: false) == nil)
        // the phone's is the board's, whoever looks: the web's rule
        #expect(board.rows(.attention).map { $0.replacePrimary } == [true, false])
        #expect(board.rows(.attention).map { $0.nextPeer?.primary ?? false } == [false, false])
    }

    @Test func theMacsNoteHoldsWhatTheRowSaysAndItsProgressCellStaysEmpty() throws {
        let held = try Self.row(Self.job(1, Self.held))
        let note = try #require(RequestNote.of(held, gets: true, looksAfter: true))
        #expect(note.waiting == Self.heldWords && note.counts == "Of its 10 songs: 1 looks lossy.")
        #expect(note.purpose == nil && note.detail == nil && note.notice == nil && note.question == nil && note.off.isEmpty)
        #expect(held.reason == nil && held.problem == nil, "nothing for the Progress cell")
        let asking = RequestNote.of(held, gets: true, looksAfter: true, asking: true)
        #expect(asking?.question == ReplaceCopy.replaceAnywayQuestion)
        #expect(RequestNote.of(held, gets: true, looksAfter: false)?.off == [ReplaceCopy.replaceOff])
        #expect(RequestNote.of(held, gets: false, looksAfter: true)?.off == [RequestWords.getOff])
        // the plan's own words only for whoever runs deadwax
        let paused = try Self.row(Self.job(2, Self.paused))
        #expect(RequestNote.of(paused, gets: true, looksAfter: true)?.detail == nil)
        #expect(RequestNote.of(paused, gets: true, looksAfter: true, runs: true)?.detail == "96 MB free")
        // on its way: what it is for; being checked: nothing under it, no cancel, and its words in the cell
        let coming = try Self.row(Self.job(3, JobReplaces(state: .coming), status: "downloading"))
        #expect(coming.section == .downloading && coming.cancel == .ready)
        #expect(RequestNote.of(coming, gets: false)?.purpose == ReplaceCopy.toReplace)
        #expect(RequestNote.of(coming, gets: false)?.off == [])
        let checking = try Self.row(Self.job(4, JobReplaces(state: .checking), status: "organizing"))
        #expect(checking.section == .downloading && checking.cancel == nil && RequestNote.of(checking, gets: true) == nil)
        #expect(RequestColumns.progressText(checking) == ReplaceCopy.checking)
        #expect(RequestColumns.progressHelp(checking).contains(ReplaceCopy.checking))
        // refused, the next source being asked
        let notice = DownloadNotice(text: "The copy from bob looks lossy.", kind: "refused", from: "bob", moving: true)
        let moving = try Self.row(Self.job(5, JobReplaces(state: .moving, words: "The copy from bob looks lossy."),
                                           status: "failed", error: "The copy from bob looks lossy.", notice: notice))
        let asked = try #require(RequestNote.of(moving, gets: true, looksAfter: true))
        #expect(asked.red && asked.notice == "The copy from bob looks lossy." && asked.asking == ReplaceCopy.askingNext)
        // an ordinary refused row says nothing more than it did, whoever looks
        let plain = try Self.row(Self.job(6, nil, status: "failed", error: "x", left: 2))
        #expect(RequestNote.of(plain, gets: false) == nil && RequestNote.of(plain, gets: true, looksAfter: true, runs: true) == nil)
    }

    @Test func aSettledReplacesChipNeverSaysInYourLibrary() throws {
        let ended = "Nothing was replaced. This album isn't as it was when you asked."
        let cases: [(JobReplaces, String, RequestTone, String)] = [
            (JobReplaces(state: .replaced, words: "Replaced 10 songs with the copy from bob."), "Replaced", .plain,
             "Replaced 10 songs with the copy from bob"),
            (JobReplaces(state: .kept, words: "You kept the copy you have."), "Kept yours", .plain, "You kept the copy you have"),
            (JobReplaces(state: .ended, words: ended), "Nothing replaced", .warning, String(ended.dropLast())),
        ]
        for (replaces, chip, tone, line) in cases {
            // whatever its status and outcome would have said of an ordinary download
            let row = try Self.row(Self.job(1, replaces, status: "organized", outcome: "filed"))
            #expect(row.section == .done && row.chip == chip && row.lineTone == tone)
            #expect(row.line.hasPrefix(line), "\(row.line)")
            #expect(!row.line.contains("In your library"))
            #expect((row.opens != nil) == (replaces.state == .replaced))
            #expect(chip.count <= 23)
        }
    }

    @Test func voiceOverHearsWhatTheRowShows() throws {
        let held = try Self.row(Self.job(1, Self.held))
        let mac = RequestSpoken.row(held, runs: false, gets: true, looksAfter: true)
        #expect(mac == "Moon Safari, Air, from bob, \(Self.heldWords), Of its 10 songs: 1 looks lossy.")
        #expect(RequestSpoken.row(held, runs: false, gets: true, looksAfter: true, asking: true)
                == "\(mac), \(ReplaceCopy.replaceAnywayQuestion)")
        #expect(RequestSpoken.row(held, runs: false, gets: true).hasSuffix(ReplaceCopy.replaceOff))
        #expect(RequestSpoken.card(held, runs: false, gets: true, looksAfter: true)
                == "Moon Safari, Air \u{00B7} from bob, \(Self.heldWords), Of its 10 songs: 1 looks lossy.")
        #expect(RequestSpoken.card(held, runs: false, gets: true, looksAfter: false).hasSuffix(ReplaceCopy.replaceOff))
        let failed = try Self.row(Self.job(2, Self.failed, status: "failed", error: "the transfer errored"))
        let card = RequestSpoken.card(failed, runs: false, gets: true, looksAfter: true)
        let purpose = try #require(card.range(of: ReplaceCopy.toReplace))
        let reason = try #require(card.range(of: failed.reason ?? "-"))
        #expect(purpose.lowerBound < reason.lowerBound, "what it is for, then what became of it")
        #expect(card.components(separatedBy: ReplaceCopy.toReplace).count == 2)
        let row = RequestSpoken.row(failed, runs: false, gets: true, looksAfter: true)
        #expect(row.components(separatedBy: ReplaceCopy.toReplace).count == 2, "\(row)")
    }
}

private extension RequestOverlays.Pressed {
    var isStale: Bool { FindAnotherRequestsTests.stale(self) != nil }
}

private extension RequestOverlays.Asked {
    var isStale: Bool { FindAnotherRequestsTests.stale(self) != nil }
}
