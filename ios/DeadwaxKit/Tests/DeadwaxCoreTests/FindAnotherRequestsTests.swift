import Foundation
import Testing
@testable import DeadwaxCore

/// Requests for a download that replaces a copy (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23
/// Dec)"), where the web's TypeScript doesn't hold it (ReplaceVectorTests holds the rest): what is decoded leniently, the
/// answer's route, an answer whose reply never came, the refusal's line that goes as the row moves on, who may press what,
/// and the question before Replace anyway.
@Suite struct FindAnotherRequestsTests {
    static let now: Int64 = 1_795_564_800_000
    static let heldWords = "This copy is waiting for you: 1 of its 10 songs looks like a fake FLAC, too few to refuse it."
    static let refusedWords = "The copy from bob is the same copy you have and there is no other source."

    static func job(_ id: Int, _ replaces: JobReplaces?, status: String = "complete", error: String? = nil,
                    notice: DownloadNotice? = nil, outcome: String? = nil, left: Int? = nil) -> DownloadJob {
        DownloadJob(id: id, status: status, artist: "Air", album: "Moon Safari", username: "bob", error: error,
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
        if let answering, let state = job.replaces?.state { on[job.id] = Answering(answer: answering, state: state) }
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
        let answer: ReplacementAnswer = try await deadwax.answerReplacement(12, .keep)
        #expect(answer == ReplacementAnswer(answer: .keep))
        #expect(transport.last?.method == "POST" && transport.last?.timeout == 60)
        #expect(transport.last?.url.path == "/deadwax/download/jobs/12/replacement")
        #expect(try sentJSON(transport.last) == ["answer": .string("keep")])
        // refused in words: the row says them
        transport.answer("/deadwax/download/jobs/12/replacement", 409,
                         #"{"detail":"That answer isn't open for this download as it stands now. Look at it again."}"#)
        do {
            _ = try await deadwax.answerReplacement(12, .replace)
            Issue.record("expected a failure")
        } catch {
            #expect(!RequestOverlays.unanswered(error), "a refusal is an answer")
            let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.retryBroke)
            #expect(words.text == "That answer isn't open for this download as it stands now. Look at it again.")
        }
        #expect(RequestOverlays.unanswered(URLError(.timedOut)))
    }

    // MARK: an answer on its way

    @Test func anAnswerWaitsUntilTheRowShowsItWasTaken() {
        let pressed = Answering(answer: .replace, state: .held)
        let overlays = RequestOverlays(answering: [1: pressed, 2: pressed, 3: pressed, 4: pressed])
        let taking = JobReplaces(state: .replacing)
        let narrower = JobReplaces(state: .held, answers: [.keep])
        let next = overlays.reconcile([Self.job(1, Self.held), Self.job(2, taking), Self.job(3, narrower)])
        #expect(next.answering == [1: pressed], "still held and still taking it; moved on; no longer taking it; gone")
        #expect(next.answersLost == [], "deadwax answered: it is only not seen yet")
    }

    @Test func anAnswerWithNoReplyWaitsForTheNextLookAndComesBackIfItWasntTaken() {
        let pressed = Answering(answer: .keep, state: .held)
        let unheard = RequestOverlays(answering: [1: pressed]).answerUnheard(1)
        #expect(unheard.answering[1]?.unanswered == true && unheard.answerUnheard(9) == unheard)
        // the look: where it stood, taking the same answers - lost, for the model to say so
        #expect(unheard.reconcile([Self.job(1, Self.held)]).answersLost == [1])
        // the look: kept - it was taken after all, and nothing is said
        let kept = unheard.reconcile([Self.job(1, JobReplaces(state: .kept))])
        #expect(kept.answersLost == [] && kept.answering.isEmpty)
    }

    @Test func aRefusalsLineGoesOnceTheRowMovesOn() {
        let overlays = RequestOverlays(refusedIn: [1: .held, 2: .held, 3: .held])
        let next = overlays.reconcile([Self.job(1, Self.held), Self.job(2, Self.paused)])
        #expect(next.refusedIn == [1: .held], "kept where it stands; moved on; gone")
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
    }

    // MARK: the question before Replace anyway

    @Test func theQuestionStaysOnlyWhileTheRowTakesTheAnswer() throws {
        let held = Self.board([Self.job(1, Self.held)])
        let key = RequestRow.key(job: 1)
        #expect(held.questioned(key, gets: false, looksAfter: true)?.key == key, "a replace is no download of its own")
        #expect(held.questioned(key, gets: true, looksAfter: true)?.question(gets: true, looksAfter: true)?.answer == .replace)
        #expect(held.questioned(nil, gets: true, looksAfter: true) == nil)
        #expect(held.questioned("job-9", gets: true, looksAfter: true) == nil)
        #expect(held.questioned(key, gets: true, looksAfter: false) == nil, "no longer allowed")
        // an answer on its way, moved on, or paused (whose Try again asks nothing first)
        let pressed = Self.board([Self.job(1, Self.held)], answering: [1: Answering(answer: .keep, state: .held)])
        #expect(pressed.questioned(key, gets: true, looksAfter: true) == nil)
        for state in [Self.paused, Self.stopped, JobReplaces(state: .replacing), JobReplaces(state: .kept)] {
            #expect(Self.board([Self.job(1, state)]).questioned(key, gets: true, looksAfter: true) == nil, "\(state.state)")
        }
    }
}
