import Foundation

// The Requests tab's overlays, speeds and per-person words (phase6-get-requests.md 2.2-2.4): ui/src/lib/
// downloadOverlay.ts, ui/src/lib/speed.ts, ui/src/lib/perPerson.ts and myLibrary.ts's grantWords and partlyWords, each
// ported to the character and held to them by Fixtures/requests/requests-vectors.json.

// MARK: the overlays (downloadOverlay.ts)

/// A download asked for and not yet a job: its row is up from the tap, and becomes the real row when the job shows in a
/// poll (`jobId` set and seen) - or says why when it was refused (`error` set), staying until Clear done.
public struct PendingDownload: Sendable, Equatable, Decodable {
    public var key: String
    public var artist: String
    public var album: String
    public var username: String
    public var jobId: Int?
    /// Refused: why, in a listener's words - its being here is what makes the row a refusal.
    public var error: String?
    /// ...and the error's own words, for whoever runs deadwax.
    public var detail: String?
    /// (The phone's own - slice 2's review, finding 2) What the request was for - its pressing and its folder - and the
    /// jobs listed as it was asked, so a poll can find its job when deadwax's answer never came (`claimed`). Nil in the
    /// web's vectors, which have none of it.
    public var releaseMbid: String?
    public var directory: String?
    public var listedBefore: [Int]?
    /// The phone stopped waiting for deadwax's answer (`RequestOverlays.unanswered`): the row stays "starting…" while
    /// the poll looks for its job - and, given up on after `unansweredSeconds`, says it may have started.
    public var unanswered: Bool?
    /// (Manual search, slice A1) Asked for from Search Soulseek: its row marked "manual search" from the tap, as its job's
    /// will be. Nil in the web's vectors.
    public var manual: Bool?
    /// (F4c - the apps' own) Asked for to take the place of a copy held: its row says so from the tap, as its job's will
    /// (`ReplaceCopy.toReplace`) - the web's says it once the job is listed. Nil in the web's vectors.
    public var replaces: Bool?

    public init(key: String, artist: String, album: String, username: String, jobId: Int? = nil, error: String? = nil,
                detail: String? = nil, releaseMbid: String? = nil, directory: String? = nil, listedBefore: [Int]? = nil,
                unanswered: Bool? = nil, manual: Bool? = nil, replaces: Bool? = nil) {
        self.key = key
        self.artist = artist
        self.album = album
        self.username = username
        self.jobId = jobId
        self.error = error
        self.detail = detail
        self.releaseMbid = releaseMbid
        self.directory = directory
        self.listedBefore = listedBefore
        self.unanswered = unanswered
        self.manual = manual
        self.replaces = replaces
    }

    /// Given up on with no answer: it may have started all the same (`RequestOverlays.gaveUp`).
    public var mayHaveStarted: Bool { unanswered == true && error != nil }

    /// Still waiting on slskd - it counts as active; a refused one doesn't.
    public var isWaiting: Bool { error == nil }
}

/// Predictions laid over the polled jobs, never edits of them - each dropped the moment a poll agrees (`reconcile`), or
/// after `RequestOverlays.ttlSeconds` when it never does.
public struct RequestOverlays: Sendable, Equatable {
    /// Cancels asked for, not yet confirmed.
    public var cancelling: Set<Int>
    /// Finished jobs taken away by Clear done, not yet gone from the server's list.
    public var cleared: Set<Int>
    /// Downloads asked for that aren't jobs yet, newest first.
    public var pending: [PendingDownload]
    /// Failed or cancelled jobs starting again, until a poll shows them active.
    public var retrying: Set<Int>
    /// (F4c) Answers to a download that replaces a copy, pressed and not yet seen in its row, by job
    /// (useDownloadJobs.ts `answering`): every button of the row waits while one is here.
    public var answering: [Int: Answering]
    /// (The phone's own) Why a job's Another source, Same source again or answer didn't take, by job: its row's line, until
    /// it is asked again.
    public var problems: [Int: RetryProblem]
    /// (F4c - the apps' own) What a replace's row showed as the press that failed was made, by job: its line in `problems`
    /// is the row's while it shows that, and goes once it moves on.
    public var refusedIn: [Int: ReplaceSeen]
    /// (F4c - the apps' own) The jobs whose line says the download has changed since it was looked at (`Answering.
    /// changedSince`). Said although the row has moved, so its `refusedIn` is what the NEXT look shows, set by it.
    var changed: Set<Int> = []
    /// (F4c - the apps' own) How many answers have been pressed, so each has a number of its own (`Answering.press`).
    var presses = 0

    public init(cancelling: Set<Int> = [], cleared: Set<Int> = [], pending: [PendingDownload] = [], retrying: Set<Int> = [],
                answering: [Int: Answering] = [:], problems: [Int: RetryProblem] = [:],
                refusedIn: [Int: ReplaceSeen] = [:]) {
        self.cancelling = cancelling
        self.cleared = cleared
        self.pending = pending
        self.retrying = retrying
        self.answering = answering
        self.problems = problems
        self.refusedIn = refusedIn
    }

    public static let none = RequestOverlays()

    /// How long an overlay the server never confirms stands (useDownloadJobs.ts OPTIMISTIC_TTL_MS).
    public static let ttlSeconds: Double = 15

    /// A request's answer: its job, or why it was refused.
    public enum Settled: Sendable, Equatable {
        case job(Int)
        case refused(error: String, detail: String?)
    }

    public func withPending(_ pending: PendingDownload) -> RequestOverlays {
        var next = self
        next.pending.insert(pending, at: 0)
        return next
    }

    /// slskd's answer recorded on one request.
    public func settlePending(_ key: String, _ outcome: Settled) -> RequestOverlays {
        var next = self
        next.pending = pending.map { (each: PendingDownload) -> PendingDownload in
            guard each.key == key else { return each }
            var settled = each
            switch outcome {
            case .job(let id):
                settled.jobId = id
            case .refused(let error, let detail):
                settled.error = error
                if let detail { settled.detail = detail }
            }
            return settled
        }
        return next
    }

    /// Clear done takes the refused requests with it; the ones still waiting stay.
    public func withoutRefused() -> RequestOverlays {
        var next = self
        next.pending = pending.filter { $0.isWaiting }
        return next
    }

    /// The jobs to draw: the cleared ones gone. A cancelling one stays - it really is running until slskd stops it.
    public func visibleJobs(_ jobs: [DownloadJob]) -> [DownloadJob] {
        cleared.isEmpty ? jobs : jobs.filter { !cleared.contains($0.id) }
    }

    /// The old badge's count: active jobs not being cancelled, failed ones being retried, requests still asking.
    public func activeCount(_ jobs: [DownloadJob]) -> Int {
        jobs.filter { (job: DownloadJob) -> Bool in
            job.isActive ? !cancelling.contains(job.id) : retrying.contains(job.id)
        }.count + pending.filter { $0.isWaiting }.count
    }

    /// The requests to draw: not yet a job in the list.
    public func visiblePending(_ jobs: [DownloadJob]) -> [PendingDownload] {
        guard !pending.isEmpty else { return [] }
        let ids = Set(jobs.map { $0.id })
        return pending.filter { (each: PendingDownload) -> Bool in each.jobId.map { !ids.contains($0) } ?? true }
    }

    /// Every overlay the freshly polled jobs now agree with, dropped: a cancel once its job stops being active or goes, a
    /// clear once it goes, a retry once it is moving again or gone, a request once its job is listed - (F4c) an answer to a
    /// replace once its row shows it was taken (`Answering.taken`) or is gone, and the line of one refused once its row has
    /// moved on. An answer deadwax never replied to that these jobs show wasn't taken - the row where it stood, taking the
    /// same answer - gives its row its buttons back, and says the reply never came.
    public func reconcile(_ jobs: [DownloadJob]) -> RequestOverlays {
        var byId: [Int: DownloadJob] = [:]
        for job in jobs { byId[job.id] = job }
        var next = self
        next.cancelling = cancelling.filter { (id: Int) -> Bool in byId[id]?.isActive == true }
        next.cleared = cleared.filter { byId[$0] != nil }
        next.retrying = retrying.filter { (id: Int) -> Bool in
            guard let job = byId[id] else { return false }
            return !job.isActive
        }
        next.pending = pending.filter { (each: PendingDownload) -> Bool in
            each.jobId.map { byId[$0] == nil } ?? true
        }
        next.answering = answering.filter { (id: Int, pressed: Answering) -> Bool in
            guard let job = byId[id] else { return false }
            return !pressed.taken(by: job)
        }
        for (id, seen) in refusedIn where byId[id]?.replaceSeen != seen { next = next.unsaid(id) }
        for id in changed where refusedIn[id] == nil {
            guard let now = byId[id]?.replaceSeen else {
                next = next.unsaid(id)
                continue
            }
            next.refusedIn[id] = now
        }
        for (id, pressed) in next.answering {
            guard let unheard = pressed.unheard else { continue }
            next.answering[id] = nil
            next = next.saying(unheard, on: id, seen: pressed.seen, jobs: jobs)
        }
        return next
    }

    /// The finished jobs Clear done would remove - (F4c) never a replace that waits for an answer, whose row the server
    /// keeps: hiding it would take away the only way to answer it.
    public static func finishedIds(_ jobs: [DownloadJob]) -> [Int] {
        jobs.filter { (job: DownloadJob) -> Bool in !job.isActive && !ReplaceCopy.staysListed(job) }.map { $0.id }
    }

    /// The jobs a Clear done takes now: the finished ones still drawn (`finishedIds` of `visibleJobs`). A clear's own
    /// rows, hidden while it waits for a poll to agree, aren't taken again, so a second Clear done that fails gives
    /// back only what it took - not the first clear's rows (slice 1's review, finding 5). The phone's own rule: the
    /// web's clearFinished (useDownloadJobs.ts) takes `finishedIds` of every job polled, and a second clear that fails
    /// there brings the first one's rows back until the next poll.
    public func toClear(_ polled: [DownloadJob]) -> [Int] {
        Self.finishedIds(visibleJobs(polled))
    }
}

// MARK: a Get whose answer never came - the phone's own (slice 2's review, finding 2)

/// deadwax puts no bound on an enqueue: it waits for the release's lock, then for slskd's enqueue, which answers only once
/// the peer is reached - and the web's fetch waits as long. The phone's request can't wait for ever, and when it gives
/// up - or loses its connection - the download may well have started: so the row isn't settled as refused. It stays "starting…" while the poll
/// looks for its job (`claimed`), and only after `unansweredSeconds` from the tap says it may have started
/// (`gaveUp`). The web has no such case - its request has no time limit - so these are held by hand (GetTests).
extension RequestOverlays {
    /// How long from its tap a Get whose answer never came is looked for, before its row says it may have started.
    public static let unansweredSeconds: Double = 600

    /// An enqueue's failure that leaves its outcome unknown - the phone stopped waiting, a proxy between gave up (a 408 or
    /// 504: `ErrorWords.kind` .timeout), or the connection dropped with the ask or its answer on the way
    /// (`NoAnswer.lost`) - rather than a refusal, or a connection never made. A Join's, an Add's and an answer's too.
    public static func unanswered(_ error: any Error) -> Bool {
        if case .offline(let none)? = error as? APIFailure { return none.lost }
        return ErrorWords.kind(of: error) == .timeout || (error as? URLError)?.code == .networkConnectionLost
    }

    /// (Q28) A connection never made: nothing was sent, so nothing was done - said as can't connect, never as maybe done.
    public static func neverMade(_ error: any Error) -> Bool {
        if case .offline(let none)? = error as? APIFailure { return !none.lost }
        return false
    }

    /// The phone stopped waiting for `key`'s answer: still "starting…", now looked for in every poll.
    public func stoppedWaiting(_ key: String) -> RequestOverlays {
        var next = self
        next.pending = pending.map { (each: PendingDownload) -> PendingDownload in
            guard each.key == key, each.jobId == nil, each.error == nil else { return each }
            var waiting = each
            waiting.unanswered = true
            return waiting
        }
        return next
    }

    /// `unansweredSeconds` on, no job found for `key`: its row says it may have started (RequestWords.mayHaveStarted),
    /// under Needs attention, until Clear done - or its job shows after all.
    public func gaveUp(_ key: String) -> RequestOverlays {
        var next = self
        next.pending = pending.map { (each: PendingDownload) -> PendingDownload in
            guard each.key == key, each.jobId == nil, each.error == nil, each.unanswered == true else { return each }
            var given = each
            given.error = RequestWords.mayHaveStarted
            return given
        }
        return next
    }

    /// (U8e's fix round - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)") deadwax refused the Get whose row is
    /// `key`, or it failed - its row "didn't start" until Clear done; never one given up on (`mayHaveStarted`), which may
    /// have started. (U8e's second fix round) What the phone's sheet, once it has gone, says of a Get it held
    /// (SheetHold.gone): "didn't start" if this, else "on its way".
    public func refused(_ key: String) -> Bool {
        pending.contains { $0.key == key && $0.error != nil && !$0.mayHaveStarted }
    }

    /// A request whose answer never came is still being looked for: the poll goes on for it, though nothing else is
    /// active.
    public var looksForAJob: Bool {
        pending.contains { $0.jobId == nil && $0.error == nil && $0.unanswered == true }
    }

    /// Requests whose answer never came, given their job once a poll lists one: a job not listed when the request was
    /// asked, for the same pressing - the one of its own folder from its own peer first, else any (with logins on, the
    /// download somebody else asked for, which deadwax joined). One asked with no release - a manual search's - only by a
    /// job with none, of its own folder from its own peer. A job goes to one request; once given, `reconcile` drops the
    /// row for it, as it would for an answer.
    public func claimed(_ jobs: [DownloadJob]) -> RequestOverlays {
        guard pending.contains(where: { $0.jobId == nil && $0.unanswered == true }) else { return self }
        var taken = Set(pending.compactMap(\.jobId))
        var next = self
        next.pending = pending.map { (each: PendingDownload) -> PendingDownload in
            guard each.jobId == nil, each.unanswered == true else { return each }
            let release = each.releaseMbid ?? ""
            let before = Set(each.listedBefore ?? [])
            let new = jobs.filter { (job: DownloadJob) -> Bool in
                !before.contains(job.id) && !taken.contains(job.id) && WebText.same(job.releaseMbid ?? "", release)
            }
            let own = new.first { (job: DownloadJob) -> Bool in
                WebText.same(job.directory ?? "", each.directory ?? "") && WebText.same(job.username ?? "", each.username)
            }
            guard let job = own ?? (release.isEmpty ? nil : new.first) else { return each }
            taken.insert(job.id)
            var found = each
            found.jobId = job.id
            found.error = nil
            return found
        }
        return next
    }
}

// MARK: an answer to a replace - the apps' own (F4c)

/// Every rule of an answer from its press to its end; RequestsModel only sends it, keeps its clock and asks for the looks.
extension RequestOverlays {
    /// What a press comes to.
    public enum Pressed: Sendable, Equatable {
        /// Send it: the overlays with it laid over its row, and the press (its `seen` is what the person was looking at).
        case send(RequestOverlays, Answering)
        /// The row pressed isn't how the download stands now - a menu left open held an older one: nothing is sent, since
        /// the same answer may mean another thing by now (`replace` is Try again of a copy that couldn't be placed, and
        /// Replace anyway of one the check wasn't sure of). A look is asked for instead, and these overlays laid down: the
        /// row says the download has changed (`saysChanged`), or a menu's Keep what I have could seem to have worked.
        case stale(RequestOverlays)
        /// Nothing to send: not a row to answer, or one already busy.
        case ignored
    }

    /// An answer pressed on `row`, as it was drawn, against the downloads as last listed. `question`: the one it is the yes
    /// to, whose own `seen` the answer is about.
    public func press(_ answer: ReplaceAnswer, on row: RequestRow, over question: ReplaceQuestion? = nil,
                      jobs: [DownloadJob]) -> Pressed {
        guard let id = row.jobId, let shown = row.replace?.seen, !row.busy, answering[id] == nil, !retrying.contains(id) else {
            return .ignored
        }
        let seen: ReplaceSeen = question?.seen ?? shown
        guard Self.takes(answer, id, seen, jobs) else { return .stale(foundChanged(id, jobs)) }
        var next = asked(id)
        next.presses += 1
        let pressed = Answering(answer: answer, seen: seen, press: next.presses)
        next.answering[id] = pressed
        return .send(next, pressed)
    }

    /// What asking before an answer comes to: `Pressed`'s three, its question in place of a press.
    public enum Asked: Sendable, Equatable {
        case ask(ReplaceQuestion)
        case stale(RequestOverlays)
        case ignored
    }

    /// The question before Replace anyway, opened over `row` as it was drawn - none about a copy that has gone.
    public func question(_ row: RequestRow, jobs: [DownloadJob]) -> Asked {
        guard let id = row.jobId, let question = ReplaceQuestion(row), !row.busy, answering[id] == nil,
              !retrying.contains(id) else { return .ignored }
        return Self.takes(question.answer, id, question.seen, jobs) ? .ask(question) : .stale(foundChanged(id, jobs))
    }

    /// Whether the download stands where `seen` was shown, and takes `answer`.
    private static func takes(_ answer: ReplaceAnswer, _ id: Int, _ seen: ReplaceSeen, _ jobs: [DownloadJob]) -> Bool {
        guard let job = job(id, in: jobs), job.replaceSeen == seen else { return false }
        return job.replaces?.answers.contains(answer) == true
    }

    /// A press on a row the app itself knows is out of date: said in deadwax's own words for it, though nothing was sent -
    /// but not of a download that is gone or replaces nothing any more, which has no row to say it on.
    private func foundChanged(_ id: Int, _ jobs: [DownloadJob]) -> RequestOverlays {
        guard Self.job(id, in: jobs)?.replaceSeen != nil else { return self }
        return saysChanged(id, .said(text: ReplaceCopy.changedSince, detail: nil))
    }

    /// The row's buttons back, and a line saying its download has changed since it was looked at: tied to what the NEXT
    /// look shows (`reconcile`), and gone as the other rules say (`asked`, `left`).
    private func saysChanged(_ id: Int, _ problem: RetryProblem) -> RequestOverlays {
        var next = unsaid(id)
        next.answering[id] = nil
        next.problems[id] = problem
        next.changed.insert(id)
        return next
    }

    /// Asked again - an answer, Another source or Same source again: what the last try said is no longer the row's.
    public func asked(_ id: Int) -> RequestOverlays {
        unsaid(id)
    }

    /// The row's line gone, and what it was tied to.
    private func unsaid(_ id: Int) -> RequestOverlays {
        var next = self
        next.problems[id] = nil
        next.refusedIn[id] = nil
        next.changed.remove(id)
        return next
    }

    /// Requests has been left. A line saying a download has changed since it was looked at goes once a look has landed and
    /// the person has had the row as it now stands in front of them: come back later, it wouldn't be true. Before that look
    /// it stays, and so does every other line.
    public func left() -> RequestOverlays {
        changed.filter { (id: Int) -> Bool in refusedIn[id] != nil }
            .reduce(self) { (next: RequestOverlays, id: Int) -> RequestOverlays in next.unsaid(id) }
    }

    /// `pressed` failed with `error`, said as `problem`. A refusal gives the row its buttons back; a reply that never came
    /// (`Answering.unheard`) leaves it waiting, for the next look to say (`reconcile`). A press no longer the row's own - a
    /// look showed it taken, or it was let go - changes nothing. One refused since the download had changed
    /// (`Answering.changedSince`) is said whatever a look has shown meanwhile, moving being what it is about - only never
    /// over an answer pressed since.
    public func answerFailed(_ id: Int, _ pressed: Answering, _ error: any Error, saying problem: RetryProblem,
                             jobs: [DownloadJob]) -> RequestOverlays {
        let pressedNow: Int? = answering[id]?.press
        if Answering.changedSince(error), pressedNow == nil || pressedNow == pressed.press {
            return saysChanged(id, problem)
        }
        guard pressedNow == pressed.press else { return self }
        var next = self
        if Answering.unheard(error) {
            next.answering[id]?.unheard = problem
            return next
        }
        next.answering[id] = nil
        return next.saying(problem, on: id, seen: pressed.seen, jobs: jobs)
    }

    /// Another source or Same source again didn't take, pressed on a row that showed `seen` (nil for a download that
    /// replaces nothing): its buttons back, and why.
    public func retryFailed(_ id: Int, saying problem: RetryProblem, seen: ReplaceSeen?,
                            jobs: [DownloadJob]) -> RequestOverlays {
        var next = self
        next.retrying.remove(id)
        return next.saying(problem, on: id, seen: seen, jobs: jobs)
    }

    /// Why a press failed, on its row - on a download that replaces a copy only while the row shows what it showed as it
    /// was pressed, with nothing pressed on it since: moved on, the line would be about something no longer there.
    private func saying(_ problem: RetryProblem, on id: Int, seen: ReplaceSeen?, jobs: [DownloadJob]) -> RequestOverlays {
        var next = self
        if let seen {
            guard answering[id] == nil, Self.job(id, in: jobs)?.replaceSeen == seen else { return self }
            next.refusedIn[id] = seen
        }
        next.problems[id] = problem
        return next
    }

    /// The press no look has confirmed `ttlSeconds` after deadwax took it, let go - that press alone, never a later one
    /// of the same answer in the same state.
    public func letGo(_ pressed: Answering) -> RequestOverlays {
        var next = self
        next.answering = answering.filter { (_: Int, each: Answering) -> Bool in each.press != pressed.press }
        return next
    }

    private static func job(_ id: Int, in jobs: [DownloadJob]) -> DownloadJob? {
        jobs.first { (job: DownloadJob) -> Bool in job.id == id }
    }
}

/// (U8e's second fix round - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)") What the phone's Sources sheet
/// handed over, held (RequestsModel.held) until the sheet has gone, so its one line is said then: a line said during the
/// sheet's slide is likely cut off as VoiceOver's focus moves with it. The Mac's Sources have no slide, and hold nothing -
/// but (F4c) a copy to replace one is asked for from a question's sheet on either device: held from its red button's press.
public struct SheetHold: Sendable, Equatable {
    public enum Handed: Sendable, Equatable {
        /// A card's Get or a pick: the row it laid down in Requests (PendingDownload.key) and its album.
        case get(row: String, album: String)
        /// A Join from the store's box.
        case joined
    }

    public private(set) var handed: Handed?

    public init() {}

    /// The sheet handed this over and is going: held until it has gone.
    public mutating func hold(_ handed: Handed) {
        self.handed = handed
    }

    /// A refusal of the Get whose row is `key` has landed: whether the notice says it now - not while the sheet holds
    /// that row, whose line says it once the sheet has gone.
    public func saysRefusalNow(_ key: String) -> Bool {
        if case .get(let row, _) = handed { return row != key }
        return true
    }

    /// The sheet has gone: its one line, and the hold let go - a Get's "didn't start" if deadwax has refused it by now
    /// (`refused`, RequestOverlays.refused), else "on its way" (a refusal after this the notice's, after it, as on the
    /// Mac); a Join's, its box's words. nil: nothing held.
    public mutating func gone(refused: (String) -> Bool) -> String? {
        guard let handed else { return nil }
        self.handed = nil
        switch handed {
        case .get(let row, let album):
            return refused(row) ? RequestWords.didntStart(album) : RequestWords.gotten(album)
        case .joined:
            return StoreWords.joined
        }
    }
}

// MARK: speeds (speed.ts)

/// A real transfer rate from byte counts. slskd's `averageSpeed` is cumulative and never says what is happening now, so
/// the rate is measured here over a window of a second or more, the last one kept across quiet polls for 6 s.
public struct SpeedSamples: Sendable, Equatable {
    struct Sample: Sendable, Equatable {
        var bytes: Double
        var at: Double
        var rate: Double?
        var rateAt: Double
    }

    /// How long the last measured rate is still said once the counter goes quiet (wall time, not polls).
    public static let staleRateMs: Double = 6000
    /// The shortest window a rate is measured over - and so how often the figure changes.
    public static let updateMs: Double = 1000

    var samples: [Int: Sample] = [:]

    public init() {}

    /// Nothing measured.
    public var isEmpty: Bool { samples.isEmpty }

    public mutating func clear() { samples.removeAll() }

    /// `sampleSpeeds`: a fresh poll folded in (`now` in milliseconds on a clock that only goes forward), and the rates
    /// it supports, by job id. A job missing has no measurable rate yet; one no longer active starts afresh.
    public mutating func sample(_ jobs: [DownloadJob], now: Double) -> [Int: Double] {
        var speeds: [Int: Double] = [:]
        var live = Set<Int>()
        for job in jobs {
            guard job.isActive else {
                samples[job.id] = nil
                continue
            }
            live.insert(job.id)
            let bytes = job.bytesTransferred ?? 0
            guard let previous = samples[job.id] else {
                samples[job.id] = Sample(bytes: bytes, at: now, rate: nil, rateAt: now)
                continue
            }
            let elapsed = now - previous.at
            let delta = bytes - previous.bytes
            //? a negative delta: slskd restarted or requeued it - everything known about it dropped
            if elapsed <= 0 || delta < 0 {
                samples[job.id] = Sample(bytes: bytes, at: now, rate: nil, rateAt: now)
                continue
            }
            //? nothing new to publish yet: the window's anchor kept, so the next bytes are measured over all of it
            if elapsed < Self.updateMs || delta == 0 {
                if let rate = previous.rate, now - previous.rateAt <= Self.staleRateMs { speeds[job.id] = rate }
                continue
            }
            let rate = delta / (elapsed / 1000)
            samples[job.id] = Sample(bytes: bytes, at: now, rate: rate, rateAt: now)
            speeds[job.id] = rate
        }
        //? jobs gone from the answer altogether
        for id in Array(samples.keys) where !live.contains(id) { samples[id] = nil }
        return speeds
    }
}

// MARK: who asked (perPerson.ts, myLibrary.ts)

/// What the ✕'s question says, and its answer's button - and whether the cancel only LEAVES the download.
public struct CancelWords: Sendable, Equatable, Decodable {
    public let question: String
    public let action: String
    public let leaves: Bool

    public init(question: String, action: String, leaves: Bool) {
        self.question = question
        self.action = action
        self.leaves = leaves
    }
}

/// Downloads per person: who asked, what a cancel does, what a filing gave them. With logins off the server sends none of
/// `mine`, `shared`, `requested_by` or `library`, and every word is the one it always was.
public enum PerPerson {
    public static let sharedText = "Someone else asked for it too"
    public static let nobodyText = "Nobody is waiting for this any more"

    public static let cancelDefault = CancelWords(
        question: "Cancel this download? You'll lose your place in their queue.", action: "Cancel download", leaves: false)

    /// "a", "a and b", "a, b and c".
    static func listed(_ items: [String]) -> String {
        if items.count < 2 { return items.first ?? "" }
        return "\(items.dropLast().joined(separator: ", ")) and \(items[items.count - 1])"
    }

    /// A cancel only withdraws your request: somebody else waits for it too, and you're no admin (an admin's rows carry
    /// `requested_by`).
    public static func leavesOnCancel(shared: Bool?, requestedBy: [String]?) -> Bool {
        shared == true && requestedBy == nil
    }

    /// Who asked, on an admin's row ("Asked by ethan", "Asked by you and ethan"); a user's shared row
    /// `sharedText`; a row nobody waits for `nobodyText`; else nil.
    public static func askedByText(mine: Bool?, shared: Bool?, requestedBy: [String]?) -> String? {
        guard let others = requestedBy else { return shared == true ? sharedText : nil }
        if others.isEmpty { return mine == true ? nil : nobodyText }
        return "Asked by \(listed(mine == true ? ["you"] + others : others))"
    }

    /// The ✕'s question for a row.
    public static func cancelWords(mine: Bool?, shared: Bool?, requestedBy: [String]?) -> CancelWords {
        guard shared == true else { return cancelDefault }
        if leavesOnCancel(shared: shared, requestedBy: requestedBy) {
            return CancelWords(question: "Leave this download? Someone else asked for it too, so it carries on for them.",
                               action: "Leave it", leaves: true)
        }
        let names = listed(requestedBy ?? [])
        return CancelWords(
            question: "Cancel this download for everyone? \(names.isEmpty ? "Someone else" : names) asked for it\(mine == true ? " too" : "").",
            action: "Cancel for everyone", leaves: false)
    }

    /// "2 files couldn't be added", from a partly filed download's words; "some files couldn't be added" without a count.
    public static func partlyWords(_ error: String?) -> String {
        let text = JSText.trim(error ?? "")
        let digits = text.unicodeScalars.prefix { $0.value >= 0x30 && $0.value <= 0x39 }
        guard !digits.isEmpty,
              String(text.unicodeScalars.dropFirst(digits.count)).utf16.starts(with: " file(s) failed to organize".utf16)
        else { return "some files couldn't be added" }
        let number = Double(String(String.UnicodeScalarView(digits))) ?? 0
        let n = RequestWords.webNumber(number)
        return "\(n) \(number == 1 ? "file couldn't" : "files couldn't") be added"
    }

    /// What a finished download's filing gave those who asked (logins on) - nil for the words it always had.
    public static func grantWords(_ job: DownloadJob) -> (text: String, tone: RequestTone, detail: String?)? {
        let whose = job.mine == false ? "their" : "your"
        if job.outcome == "filed" && job.library == "added" {
            return (job.mine == false ? "In their library" : "In your library", .plain, nil)
        }
        if job.outcome == "already_there" {
            if job.library == "added" { return ("Already in the collection, added to \(whose) library", .plain, nil) }
            if job.library == "flagged" {
                return ("Not added - the collection's copy may be another pressing, so an admin has been asked to check it", .warning, nil)
            }
            if job.library == "looked" {
                return ("Not added - the collection's copy may be another pressing; an admin has checked it", .warning, nil)
            }
        }
        if job.outcome == "partly_filed" && job.library == "incomplete" {
            let error = job.error ?? ""
            return ("In \(whose) library - \(partlyWords(job.error))", .warning, error.isEmpty ? nil : error)
        }
        return nil
    }
}
