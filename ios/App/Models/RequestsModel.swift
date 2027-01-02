import DeadwaxCore
import Foundation
import Observation

/// The Requests tab (Phase 6, slice 1 - notes/ios-specs/phase6-get-requests.md 2.1-2.7, 3.1-3.3; the web's
/// hooks/useDownloadJobs.ts and app/Requests.tsx): the one poll of `/download/jobs`, the overlays laid over its answer,
/// the four writes, the Done rows' albums looked for ahead, and what VoiceOver hears as the board changes. Every rule
/// is Core's (RequestsView, RequestOverlays, SpeedSamples, RequestsWatch, RequestsPolling, RequestChanges, DoneLooks);
/// this makes the requests, keeps their tasks and clocks, and redraws the board from what landed.
///
/// - What the app watches (`watching`, set by MainTabs: the scene, the tab, its pages, Now Playing over it) decides the
///   pace: every 0.5 s while Requests' root shows (or a failed look stalls with something on its way), 1 s while an
///   album is being filed, 5 s while anything is on its way, none otherwise - and none in the background, none while
///   deadwax can't be reached, each asked once on the way back (question 3). A turn of `open` asks at once, as an
///   answered write does.
/// - Each look is its own task: a look begun before a newer one, or before the person changed, lands nothing.
/// - Offline (question 4): nothing asked, the screen draws none of the last answer; back, what failed while deadwax was
///   away is forgotten, the last answer drawn again at once and a look asked.
/// - The overlays are set before a write goes out and dropped when a poll agrees, or after 15 s; a cancel or a clear
///   that fails is only rolled back, as the web's (its error goes to the console there).
/// - A look that sees an album newly filed asks Search's owned index again (question 8), and counts it (`filed`), so
///   the album you don't have asks the store again (slice 2 - the web's announceAlbumsFiled).
/// - (Slice 2) A source's Get (`enqueue`) lays its row down in the tap - "starting…" in Waiting - before the request
///   goes out: deadwax's job settles it (gone once a poll lists the job, or after 15 s), a refusal stays on it in a
///   listener's words until Clear done (useDownloadJobs.ts `enqueue`). An answer that never comes isn't a refusal
///   (slice 2's review, finding 2): the row stays "starting…", the poll goes on looking for its job (`claimed`), and only
///   RequestOverlays.unansweredSeconds after the tap does it say the download may have started.
/// - (U8e) Once deadwax has answered a Get or a Join - however it ended - it is counted (`downloadsAsked`), so the album
///   you don't have, which stays in front after one now, asks the store again (the web's onDownloadAsked, 2.1.75); and
///   (U8e's fix round) once a look finds the job of a Get whose answer never came. A Get deadwax refused, or that
///   failed, is said by the app's notice (`notice`) wherever the person is, but Requests' root (RequestWords.refusalSaid)
///   - and (U8e's second fix round) but a Get the phone's Sources sheet still holds (`held`), or (F4c) a copy to replace
///   one, held on either device from its question's red button, said once the sheet has gone (`sheetGone`).
/// - The Done rows' albums are looked for only while Requests' root shows; leaving it, or deadwax going out of reach,
///   lets every look go - each out of flight at once, so the next look asks again (DoneLooks.InFlight). A tapped row's
///   album opens only while the root is still what shows when the answer comes; its songs are asked on their own, and
///   land wherever the app is by then (the tap's own push leaves the root).
///
/// - (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23 Dec)") An answer to a download that replaces a
///   copy (`answer`) is laid over its row in the tap - every button of the row waiting, the one pressed saying what it does
///   - until a look shows it was taken; refused, its words on the row until the row moves on. deadwax's reply never coming
///   is no refusal: the row goes on waiting, a look is asked at once, and only one that shows the row where it stood
///   brings the buttons back.
///
/// `reset()` - a new person - lets everything go, and nothing asked before it lands after it.
@MainActor
@Observable
final class RequestsModel {
    /// The board as drawn: the last answer with the overlays over it.
    private(set) var board: RequestsView = .nothing
    /// deadwax has answered once, or failed to (App.tsx `answered`): until then the board knows nothing, empty or not.
    private(set) var answered = false
    /// deadwax can keep track of downloads (false: its database can't be written).
    private(set) var trackingEnabled = true
    /// Why the last look failed - nil once one answers, and once deadwax is back after being out of reach.
    private(set) var failure: (any Error)?
    /// Why a tapped Done row couldn't open, by its album's key (DoneAlbum.key: the release, or a manual search's job) -
    /// gone once a later look finds its album. Every Done row's look below is kept by that key too.
    private(set) var notes: [String: String] = [:]
    /// The Done row whose album is being looked up for its tap, by key.
    private(set) var opening: String?
    /// What the app is looking at, as far as downloads go.
    private(set) var watching: Watching = .hidden
    /// (Slice 2) One more each time a look sees an album newly filed: the album you don't have asks the store again.
    private(set) var filed = 0
    /// (1 Jan) When the last was seen (Monotonic ms): an artist's page asks for their albums again by it.
    @ObservationIgnored private(set) var filedAt: Int64?
    /// (U8e - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)") One more each time deadwax has answered a Get or
    /// a Join asked for here - queued or refused, or the phone given up waiting (the web's onDownloadAsked since 2.1.75):
    /// the album you don't have, which stays in front after one now, asks the store again then, so its line says the
    /// download is yours. Never at the tap: deadwax records a download only once slskd has taken it, so the store asked
    /// then wouldn't know of it. (U8e's fix round, finding 4) And once a look finds the job of a Get whose answer never
    /// came (RequestOverlays.claimed), counted at the give-up before that job may have existed.
    private(set) var downloadsAsked = 0
    /// (U8e's fix round) The app's notice - PlayerModel.say, the capsule and its one announcement, set by DeadwaxApp: a
    /// Get deadwax refused, or that failed, said where its row isn't in view (RequestWords.refusalSaid).
    @ObservationIgnored var notice: ((String) -> Void)?
    /// (U8e's fix round) The last Get's row (`enqueue`'s key), held in the tap that asked for it (`holdGet`).
    @ObservationIgnored private(set) var lastAsked: String?
    /// (U8e's second fix round) What the phone's Sources sheet handed over - a card's Get or a pick, or a Join - held until
    /// it has gone (`sheetGone`), its one line said then: a Get's refusal landing during the sheet's slide waits for it
    /// rather than being said by the notice (and likely cut off as VoiceOver's focus moves). (F4c) And a copy to replace
    /// one, on either device, from the press on its question's red button until that sheet - the phone's Sources after it -
    /// has gone. Cleared by `reset()`, so a held Get's row can't match a new row's key once pendingKeys restarts.
    @ObservationIgnored private(set) var held = SheetHold()

    private let server: ServerModel
    private let reachability: Reachability
    private let navigation: AppNavigation
    private let library: LibraryModel
    private let search: SearchModel

    /// One more at every reset: nothing begun for the person before lands after.
    @ObservationIgnored private var epoch = 0
    /// The last answer's jobs, as deadwax sent them.
    @ObservationIgnored private var polled: [DownloadJob] = []
    @ObservationIgnored private var overlays = RequestOverlays.none
    @ObservationIgnored private var retryingSame: Set<Int> = []
    @ObservationIgnored private var samples = SpeedSamples()
    @ObservationIgnored private var speeds: [Int: Double] = [:]
    /// Each job's status at the last look - nil before the first, so nothing filed before the app asked is news.
    @ObservationIgnored private var statuses: [Int: String]?
    /// The board VoiceOver last heard about (nil until the first answer: nothing is news then).
    @ObservationIgnored private var spoken: RequestsView?
    /// Whether the poll was open at the last look at it - a turn either way asks at once.
    @ObservationIgnored private var wasOpen = false
    @ObservationIgnored private var wasOnline = true

    /// The poll: one loop, one more `looks` at each start - a loop whose number isn't the newest lands nothing.
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var looks = 0
    /// The writes out (each its own), and the overlays' clocks.
    @ObservationIgnored private var writes: [UUID: Task<Void, Never>] = [:]
    /// (Slice 2) One more for each Get asked for here: a pending row's key, `pending-N` (the web's pendingKey).
    @ObservationIgnored private var pendingKeys = 0

    // the Done rows' albums (Requests.tsx's)
    /// When each Done row first showed as done, by this phone's clock (ms) - 0 for one done in deadwax's first answer.
    @ObservationIgnored private var doneSince: [String: Double] = [:]
    @ObservationIgnored private var baseline = false
    /// Navidrome's album id for a Done row's album (by DoneAlbum.key), once the id bridge found it.
    @ObservationIgnored private var albumIds: [String: String] = [:]
    /// An album's songs in hand, and when they were asked for - what a ▶ plays.
    @ObservationIgnored private var ready: [String: (album: Album, at: Double)] = [:]
    @ObservationIgnored private var misses: [String: DoneLooks.Miss] = [:]
    /// The asks out, by DoneAlbum.key, each with its ticket: every way an ask ends takes it out.
    @ObservationIgnored private var inFlight = DoneLooks.InFlight()
    /// When Requests' root last came into view (ms).
    @ObservationIgnored private var activeSince: Double = 0
    /// One more each time Requests' root comes into view or leaves it: a look of an older period lands nothing.
    @ObservationIgnored private var period = 0
    /// The period's looks out, by ticket - each gone as it ends, all let go as the period ends.
    @ObservationIgnored private var lookTasks: [Int: (release: String, task: Task<Void, Never>)] = [:]
    /// A tapped row's songs asks, by ticket: outside the period, so its own push off the root doesn't let it go.
    @ObservationIgnored private var tappedSongs: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var dueClock: Task<Void, Never>?
    @ObservationIgnored private var openTask: Task<Void, Never>?

    init(server: ServerModel, reachability: Reachability, navigation: AppNavigation, library: LibraryModel,
         search: SearchModel) {
        self.server = server
        self.reachability = reachability
        self.navigation = navigation
        self.library = library
        self.search = search
        wasOnline = reachability.online
    }

    /// The badge's count: none while deadwax can't be reached (3.1).
    var badgeCount: Int { reachability.online ? board.arriving.count : 0 }

    /// (U8e's second fix round) A sheet asked for a download and is going: held until it has gone. Called in the very tap
    /// `enqueue` laid the row down in, nothing awaited between, so `lastAsked` is that row and no refusal has landed: a
    /// card's Get or a pick as the phone's Sources sheet hands it over, and (F4c) a copy to replace one as its question's
    /// red button is pressed, on either device - not once that sheet has gone, by when it may have been refused.
    func holdGet(_ album: String) {
        guard let lastAsked else { return }
        held.hold(.get(row: lastAsked, album: album))
    }

    /// (U8e's second fix round) The phone's Sources sheet handed over a Join and is going: held until it has gone.
    func holdJoin() { held.hold(.joined) }

    /// (U8e's second fix round) The phone's Sources sheet has gone - (F4c) or, on the Mac, a replace's question: the one
    /// line of what it handed over - a Get's "didn't start" if deadwax has refused it by now, else "on its way"; a Join's
    /// box's words - and the hold let go. nil: nothing held (nothing handed over, or a reset since).
    func sheetGone() -> String? {
        held.gone(refused: { (key: String) -> Bool in self.overlays.refused(key) })
    }

    /// The poll is open: Requests' root shows, or the last look failed with something on its way (`stallsOn`).
    private var open: Bool {
        watching == .requests
            || RequestsWatch.stallsOn(watching, error: failure.map { _ in "failed" }, arriving: board.arriving.count)
    }

    /// A Done row's album with its songs in hand - what its ▶ plays in the tap; nil: the row's tap is done instead.
    func plays(_ row: RequestRow) -> (songs: [Song], album: Album)? {
        guard row.plays, let key = row.opens?.key, let held = ready[key], let songs = held.album.song,
              !songs.isEmpty else { return nil }
        return (songs, held.album)
    }

    // MARK: what the app watches

    /// What the app is looking at now (MainTabs): Requests' root coming into view starts a period of looking, leaving it
    /// lets every look go; the background asks nothing; a turn of `open` or `asksAgain` asks once.
    func watch(_ now: Watching) {
        let before = watching
        guard now != before else { return }
        watching = now
        if now == .requests {
            period += 1
            activeSince = Self.nowMs()
        } else if before == .requests {
            period += 1
            letLooksGo()
            // (F4c) a line saying a download has changed, once the person has seen it as it stands now
            let left = overlays.left()
            if left != overlays {
                overlays = left
                redraw()
            }
        }
        if now == .hidden {
            // nothing asked in the background - the look out let go too
            stopPolling()
        }
        let asked = RequestsWatch.asksAgain(before, now)
        if !checkOpen(), asked { kick() }
        if now == .requests { runLooks() }
    }

    /// deadwax came into reach, or went out of it (Reachability.whenChanged).
    func reachChanged() {
        let online = reachability.online
        guard online != wasOnline else { return }
        wasOnline = online
        if online {
            // what failed while deadwax was away says nothing now: the last answer drawn again, and a look asked
            failure = nil
            redraw()
            wasOpen = open
            kick()
        } else {
            stopPolling()
            letLooksGo()
        }
    }

    /// A new person: everything let go - and their first look asked once the new session is in hand.
    func reset() {
        epoch += 1
        stopPolling()
        letLooksGo()
        for task in tappedSongs.values { task.cancel() }
        tappedSongs.removeAll()
        inFlight.clear()
        for task in writes.values { task.cancel() }
        writes.removeAll()
        polled = []
        overlays = .none
        retryingSame = []
        pendingKeys = 0
        lastAsked = nil
        held = SheetHold()
        samples = SpeedSamples()
        speeds = [:]
        statuses = nil
        filedAt = nil
        spoken = nil
        answered = false
        trackingEnabled = true
        failure = nil
        doneSince = [:]
        baseline = false
        albumIds = [:]
        ready = [:]
        misses = [:]
        notes = [:]
        board = .nothing
        wasOpen = open
        let epoch = self.epoch
        Task { @MainActor [weak self] in
            guard let self, epoch == self.epoch else { return }
            self.kick()
        }
    }

    /// (Slice 3) Join this download - from the store line, on the album page or in the Sources sheet
    /// (`POST /download/jobs/{id}/join`): once deadwax has it, a look now, as an answered write asks one, so the download
    /// is on the board as the person's own (the web's joinDownload, which every downloads list hears). Nothing is laid
    /// over the board: deadwax's next answer lists the job as theirs. Throws deadwax's refusal ("that download has been
    /// cleared from the list since - get it again") for the line to say. Not a page's request: it runs to its answer.
    /// (Slice 3's review) The look is asked however it ends: a refusal may mean the board has moved on, and an answer
    /// that never came may hide a join that landed (StoreWords.joinUnanswered).
    @discardableResult
    func join(_ jobId: Int) async throws -> JoinAnswer {
        guard let client = server.client else { throw URLError(.notConnectedToInternet) }
        let epoch = self.epoch
        //? (U8e) and the album you don't have asks the store again, however it ended
        defer {
            if epoch == self.epoch {
                downloadsAsked += 1
                kick()
            }
        }
        return try await client.joinJob(jobId)
    }

    // MARK: the poll

    /// May a look go out now: deadwax in reach, the app on screen, someone signed in with nothing over the app.
    private var asks: Bool {
        RequestsPolling.asks(online: reachability.online, watching: watching)
            && server.launch == .ready && server.signInOver == nil && server.client != nil
    }

    /// A look now, the loop after it at the pace its answer says - the one before let go.
    private func kick() {
        stopPolling()
        guard asks else { return }
        let epoch = self.epoch
        let look = looks
        loop = Task { [weak self] in
            await self?.poll(epoch: epoch, look: look)
        }
    }

    private func stopPolling() {
        loop?.cancel()
        loop = nil
        looks += 1
    }

    private func poll(epoch: Int, look: Int) async {
        while !Task.isCancelled {
            guard epoch == self.epoch, look == looks, asks, let client = server.client else { return }
            var hasActive = false
            var filing = false
            do {
                let answer = try await client.jobs()
                guard !Task.isCancelled, epoch == self.epoch, look == looks else { return }
                filing = answer.jobs.contains { $0.status == "organizing" }
                land(answer)
                //? a Get whose answer never came is looked for as an active download is (the phone's own)
                hasActive = answer.jobs.contains { $0.isActive } || overlays.looksForAJob
            } catch {
                guard !Task.isCancelled, epoch == self.epoch, look == looks, !APIFailure.isCancellation(error) else { return }
                // keep asking rather than dying on one bad answer
                failure = error
                if !answered { answered = true }
                redraw()
            }
            // a turn of `open` asked again at once (this loop let go)
            if checkOpen() { return }
            guard !Task.isCancelled,
                  let delay = RequestsPolling.delay(open: open, hasActive: hasActive, filing: filing,
                                                    online: reachability.online, watching: watching) else { return }
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
    }

    /// The poll's openness looked at again: a turn asks at once (`kick`). Says whether it turned.
    @discardableResult
    private func checkOpen() -> Bool {
        let now = open
        guard now != wasOpen else { return false }
        wasOpen = now
        kick()
        return true
    }

    private func land(_ answer: JobsAnswer) {
        let jobs = answer.jobs
        speeds = samples.sample(jobs, now: Monotonic.seconds() * 1000)
        polled = jobs
        // the Done rows' times kept only for the jobs listed (a row a clear hides among them)
        doneSince = DoneLooks.kept(doneSince, listed: jobs)
        //? the album a look sees filed: Search's owned marks asked again, so the album you don't have says you have it
        let filed = RequestsWatch.newlyFiled(statuses, jobs)
        statuses = RequestsWatch.statuses(jobs)
        if !filed.isEmpty {
            search.refreshOwned()
            filedAt = Int64(Monotonic.seconds() * 1000)
            self.filed += 1
        }
        let claimed = overlays.claimed(jobs)
        //? (U8e's fix round, finding 4) a Get whose answer never came, its job found at last (`claimed` changes nothing
        //? else): the album you don't have asks the store again, so its line says the download is yours
        if claimed != overlays { downloadsAsked += 1 }
        overlays = claimed.reconcile(jobs)
        // (Speed A, fix 6) set only when they change: an observed property set to what it holds still redraws
        if trackingEnabled != answer.trackingEnabled { trackingEnabled = answer.trackingEnabled }
        if failure != nil { failure = nil }
        if !answered { answered = true }
        redraw()
    }

    /// The board made again from the last answer and the overlays - and what changed said, while Requests' root shows.
    private func redraw() {
        let input = RequestsInput(
            jobs: overlays.visibleJobs(polled), pending: overlays.visiblePending(polled), speeds: speeds,
            cancelling: overlays.cancelling, retrying: overlays.retrying, retryingSame: retryingSame,
            retryProblems: overlays.problems, personal: server.access.hasLibrary, answering: overlays.answering)
        let next = RequestsView.make(input, now: Int64(Self.nowMs()))
        if answered {
            if spoken != nil {
                let said = RequestChanges.changes(before: spoken, now: next).said
                if !said.isEmpty, watching == .requests { Notice.announce(said) }
            }
            spoken = next
        }
        // when each Done row first showed as done: 0 for those of the first answer
        let now = Self.nowMs()
        for row in next.rows(.done) where doneSince[row.key] == nil {
            doneSince[row.key] = answered && baseline ? now : 0
        }
        if answered { baseline = true }
        // (Speed A, fix 6) the same board as the last look's - nothing moving - draws nothing again
        if board != next { board = next }
        runLooks()
    }

    // MARK: the writes

    /// The ✕ (or its question's answer): the overlay up before the request goes out, rolled back if it fails.
    func cancel(_ row: RequestRow) {
        guard let id = row.jobId, row.cancel == .ready, reachability.online, let client = server.client else { return }
        overlays.cancelling.insert(id)
        redraw()
        expire(cancelling: [id])
        write { [weak self] epoch in
            do {
                _ = try await client.cancelJob(id)
                guard let self, epoch == self.epoch else { return }
                self.kick()
            } catch {
                guard let self, epoch == self.epoch, !APIFailure.isCancellation(error) else { return }
                //? rolled back, so the row stops claiming something that did not happen
                self.overlays.cancelling.remove(id)
                self.redraw()
            }
        }
    }

    /// Another source (`same` false) or Same source again: the row busy until a poll shows it moving, or its refusal
    /// said under its reason.
    func retry(_ row: RequestRow, same: Bool) {
        guard let id = row.jobId, !row.busy, overlays.answering[id] == nil, reachability.online,
              let client = server.client else { return }
        let seen = row.replace?.seen
        overlays = overlays.asked(id)
        overlays.retrying.insert(id)
        if same { retryingSame.insert(id) } else { retryingSame.remove(id) }
        redraw()
        write { [weak self] epoch in
            var problem: RetryProblem?
            do {
                if same {
                    let outcome = try await client.retryJobSame(id)
                    if !outcome.retried { problem = .words(outcome.problem ?? RequestWords.sameRefused) }
                } else {
                    let outcome = try await client.retryJob(id)
                    if !outcome.moved { problem = .words(outcome.problem ?? RequestWords.nextRefused) }
                }
            } catch {
                guard !APIFailure.isCancellation(error) else { return }
                //? said in a listener's words, the error's own beside them for whoever runs deadwax
                let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.retryBroke)
                problem = .said(text: words.text, detail: words.detail)
            }
            guard let self, epoch == self.epoch else { return }
            if let problem {
                self.overlays = self.overlays.retryFailed(id, saying: problem, seen: seen, jobs: self.polled)
                self.redraw()
            } else {
                self.kick()
            }
        }
    }

    /// (F4c) An answer to a download that replaces a copy (useDownloadJobs.ts `answer`): over its row before the request
    /// goes out, every button of it waiting until a look shows the answer taken (dropped after 15 s if none does). Every
    /// rule of it is Core's (RequestOverlays.press, answerFailed, reconcile, letGo): what may be sent, what a failure does,
    /// what the row then says. `row` is the row as it was pressed, which a menu left open may have drawn a while ago: one
    /// that isn't how the download stands now sends nothing, says so, and a look is asked for. `question`: the one it is the yes to.
    func answer(_ row: RequestRow, _ answer: ReplaceAnswer, over question: ReplaceQuestion? = nil) {
        guard let id = row.jobId, reachability.online, let client = server.client else { return }
        let pressed: Answering
        switch overlays.press(answer, on: row, over: question, jobs: polled) {
        case .ignored:
            return
        case .stale(let said):
            lookAgain(said)
            return
        case .send(let laid, let press):
            overlays = laid
            pressed = press
        }
        redraw()
        write { [weak self] epoch in
            do {
                _ = try await client.answerReplacement(id, pressed.answer, seen: pressed.seen)
                guard let self, epoch == self.epoch else { return }
                self.kick()
                self.expire(answering: pressed)
            } catch {
                guard let self, epoch == self.epoch, !APIFailure.isCancellation(error) else { return }
                //? in a listener's words, the error's own beside them for whoever runs deadwax
                let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.retryBroke)
                let problem = RetryProblem.said(text: words.text, detail: words.detail)
                self.overlays = self.overlays.answerFailed(id, pressed, error, saying: problem, jobs: self.polled)
                self.redraw()
                self.kick()
            }
        }
    }

    /// (F4c) The question before Replace Anyway, for `row` as it was pressed; nil when there is none to ask - the row busy,
    /// or its download standing elsewhere by now, which the row then says and a look is asked for.
    func asking(over row: RequestRow) -> ReplaceQuestion? {
        switch overlays.question(row, jobs: polled) {
        case .ask(let question):
            return question
        case .stale(let said):
            lookAgain(said)
            return nil
        case .ignored:
            return nil
        }
    }

    /// (F4c) A row pressed that isn't how its download stands: the board drawn as it is, with what Core says of it, and
    /// deadwax asked now.
    private func lookAgain(_ said: RequestOverlays) {
        overlays = said
        redraw()
        kick()
    }

    /// Clear done: the finished jobs still drawn and the refused requests off the list at once, the jobs back if it
    /// fails - only those it took, so a second clear failing never brings back a first one's (RequestOverlays.toClear).
    func clear() {
        guard reachability.online, let client = server.client else { return }
        let ids = overlays.toClear(polled)
        overlays = overlays.withoutRefused()
        guard !ids.isEmpty else {
            redraw()
            return
        }
        overlays.cleared.formUnion(ids)
        redraw()
        expire(cleared: ids)
        write { [weak self] epoch in
            do {
                _ = try await client.clearJobs()
                guard let self, epoch == self.epoch else { return }
                self.samples.clear()
                self.kick()
            } catch {
                guard let self, epoch == self.epoch, !APIFailure.isCancellation(error) else { return }
                self.overlays.cleared.subtract(ids)
                self.redraw()
            }
        }
    }

    /// (Slice 2) A source's Get, in the tap (useDownloadJobs.ts `enqueue`): its row up in Requests before the request
    /// goes out, settled by deadwax's job (dropped after 15 s if no poll has listed it by then) or gone with no job to
    /// show; refused - deadwax's 409, slskd's 502, deadwax out of reach - its words on the row, the error's own for
    /// whoever runs deadwax, until Clear done. The poll asked at once once deadwax has it. An answer that never came
    /// (the phone stopped waiting, or its connection dropped: RequestOverlays.unanswered) leaves the row "starting…",
    /// looked for in every poll, and only RequestOverlays.unansweredSeconds after the tap says it may have started
    /// (`gaveUp`).
    ///
    /// False when it couldn't be asked at all - no deadwax to ask - and nothing was laid down: the sheet stays, and says so.
    @discardableResult
    func enqueue(_ body: EnqueueBody) -> Bool {
        guard let client = server.client else { return false }
        pendingKeys += 1
        let key = "pending-\(pendingKeys)"
        lastAsked = key
        let asked = Monotonic.seconds()
        //? (manual search) its row marked "manual search" from the tap, as its job's will be
        overlays = overlays.withPending(PendingDownload(key: key, artist: body.release.artist, album: body.release.album,
                                                        username: body.username, releaseMbid: body.release.releaseMbid,
                                                        directory: body.directory, listedBefore: polled.map(\.id),
                                                        manual: body.release.manual ? true : nil,
                                                        replaces: body.replaces == nil ? nil : true))
        redraw()
        write { [weak self] epoch in
            do {
                let answer = try await client.enqueue(body)
                guard let self, epoch == self.epoch else { return }
                if let id = answer.jobId {
                    self.overlays = self.overlays.settlePending(key, .job(id))
                    self.expire(pending: [key])
                } else {
                    self.overlays.pending.removeAll { $0.key == key }
                }
                //? (U8e) deadwax has it: the album you don't have asks the store again
                self.downloadsAsked += 1
                self.redraw()
                self.kick()
            } catch {
                guard let self, epoch == self.epoch, !APIFailure.isCancellation(error) else { return }
                //? (U8e) refused, or no answer in time: the store may say something new all the same
                self.downloadsAsked += 1
                if RequestOverlays.unanswered(error) {
                    //? no answer is no refusal: deadwax may still be waiting on slskd, so the poll looks for its job
                    self.overlays = self.overlays.stoppedWaiting(key)
                    self.redraw()
                    self.kick()
                    self.giveUp(key, asked: asked)
                    return
                }
                //? slskd's refusal, or deadwax's 409 ("already downloading from bob"), on its row: "didn't start"
                let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.enqueueBroke)
                self.overlays = self.overlays.settlePending(key, .refused(error: words.text, detail: words.detail))
                self.redraw()
                //? (U8e's fix round) and said by the app's notice, wherever the person is by then - but Requests' root,
                //? whose row says it, and a manual search's, as it was. (U8e's second fix round) A Get the phone's sheet
                //? still holds is said once the sheet has gone (`sheetGone`), not now
                let said = RequestWords.refusalSaid(body.release.album, manual: body.release.manual,
                                                    watching: self.watching)
                if let said, self.held.saysRefusalNow(key) { self.notice?(said) }
            }
        }
        return true
    }

    /// A Get whose answer never came, said as possibly started once RequestOverlays.unansweredSeconds have passed since
    /// its tap with no job found for it (a job found meanwhile has already taken the row away).
    private func giveUp(_ key: String, asked: Double) {
        write { [weak self] epoch in
            let left = max(0, RequestOverlays.unansweredSeconds - (Monotonic.seconds() - asked))
            try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000))
            guard !Task.isCancelled, let self, epoch == self.epoch else { return }
            self.overlays = self.overlays.gaveUp(key)
            self.redraw()
        }
    }

    /// A write's task, kept until it ends (a reset lets it go), given the epoch it began in.
    private func write(_ body: @escaping @MainActor (Int) async -> Void) {
        let key = UUID()
        let epoch = self.epoch
        writes[key] = Task { [weak self] in
            await body(epoch)
            guard let self, epoch == self.epoch else { return }
            self.writes[key] = nil
        }
    }

    /// An overlay the server never confirms, dropped after `RequestOverlays.ttlSeconds`.
    private func expire(cancelling: [Int] = [], cleared: [Int] = [], pending: [String] = [],
                        answering: Answering? = nil) {
        write { [weak self] epoch in
            try? await Task.sleep(nanoseconds: UInt64(RequestOverlays.ttlSeconds * 1_000_000_000))
            guard !Task.isCancelled, let self, epoch == self.epoch else { return }
            self.overlays.cancelling.subtract(cancelling)
            self.overlays.cleared.subtract(cleared)
            self.overlays.pending.removeAll { pending.contains($0.key) }
            //? (F4c) that press alone, never a later one of the same answer
            if let answering { self.overlays = self.overlays.letGo(answering) }
            self.redraw()
        }
    }

    // MARK: the Done rows' albums

    /// The first Done rows' albums looked for, and their songs asked for, as DoneLooks says - and looked at again when
    /// the soonest falls due. Only while Requests' root shows and deadwax can be reached.
    private func runLooks() {
        dueClock?.cancel()
        dueClock = nil
        guard watching == .requests, reachability.online, let client = server.client else { return }
        //? (manual search, A2) DoneLooks keeps its rows by a string it never reads - here DoneAlbum.key, the release or
        //? "job-<id>" - and each due one is asked of the bridge by what it is
        var albums: [String: DoneAlbum] = [:]
        let ahead = board.rows(.done)
            .compactMap { (row: RequestRow) -> DoneLooks.Row? in
                guard row.plays, let opens = row.opens else { return nil }
                albums[opens.key] = opens
                return DoneLooks.Row(release: opens.key, since: doneSince[row.key] ?? 0)
            }
            .prefix(DoneLooks.prefetched)
        guard !ahead.isEmpty else { return }
        let held = DoneLooks.Held(ids: albumIds, asked: ready.mapValues { $0.at }, misses: misses,
                                  inFlight: inFlight.releases, activeSince: activeSince)
        let due = DoneLooks.looks(Array(ahead), held: held, now: Self.nowMs())
        let epoch = self.epoch
        let period = self.period
        for release in due.look {
            guard let album = albums[release] else { continue }
            let ticket = inFlight.begin(release)
            let task = Task { [weak self] in
                let result: Result<StoreAlbum, any Error>
                do {
                    result = .success(try await client.storeAlbum(album))
                } catch {
                    result = .failure(error)
                }
                guard let self else { return }
                // out of flight however it ended - answered, failed or let go
                self.ended(release, ticket)
                guard !Task.isCancelled, self.live(epoch, period) else { return }
                switch result {
                case .success(let answer):
                    guard let id = answer.navidromeId, !id.isEmpty else {
                        self.missed(release)
                        self.runLooks()
                        return
                    }
                    self.found(release, id)
                    self.askSongs(release, id, client, period: period)
                case .failure(let error):
                    if !APIFailure.isCancellation(error) { self.missed(release) }
                }
                self.runLooks()
            }
            lookTasks[ticket] = (release, task)
        }
        for release in due.songs {
            guard let id = albumIds[release] else { continue }
            askSongs(release, id, client, period: period)
        }
        if let wait = due.nextIn {
            dueClock = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(Swift.max(0, wait) * 1_000_000))
                guard !Task.isCancelled, let self, self.live(epoch, period) else { return }
                self.runLooks()
            }
        }
    }

    /// The person and the period a look began in are still the ones now (`period` nil: the person alone - a tapped
    /// row's songs land wherever the app is).
    private func live(_ epoch: Int, _ period: Int?) -> Bool {
        epoch == self.epoch && (period == nil || period == self.period)
    }

    /// An album's songs asked for - a failure forgets its id (the album gone, or re-filed under another), so the next
    /// look asks the bridge again. `period` nil: a tapped row's, its own task - leaving Requests' root (as the tap's
    /// push does) doesn't let it go, and it lands wherever the app is, for the same person.
    private func askSongs(_ release: String, _ album: String, _ client: DeadwaxClient, period: Int?) {
        let ticket = inFlight.begin(release)
        let at = Self.nowMs()
        let epoch = self.epoch
        let task = Task { [weak self] in
            let answer = try? await client.album(id: album)
            guard let self else { return }
            // out of flight however it ended - answered, failed or let go
            self.ended(release, ticket)
            guard !Task.isCancelled, self.live(epoch, period) else { return }
            if let answer {
                self.ready[release] = (answer, at)
            } else {
                self.albumIds[release] = nil
                self.ready[release] = nil
                self.missed(release)
            }
            self.runLooks()
        }
        if period == nil {
            tappedSongs[ticket] = task
        } else {
            lookTasks[ticket] = (release, task)
        }
    }

    /// An ask ended, however it ended: out of flight (unless a newer ask of its release began since), its task gone.
    private func ended(_ release: String, _ ticket: Int) {
        inFlight.end(release, ticket: ticket)
        lookTasks[ticket] = nil
        tappedSongs[ticket] = nil
    }

    private func found(_ release: String, _ album: String) {
        albumIds[release] = album
        misses[release] = nil
        notes[release] = nil
    }

    private func missed(_ release: String) {
        misses[release] = DoneLooks.Miss(count: (misses[release]?.count ?? 0) + 1, at: Self.nowMs())
    }

    /// The period's looks let go - each out of flight at once, so the next look asks again (a tapped row's songs ask
    /// carries on: it isn't the period's).
    private func letLooksGo() {
        for (ticket, look) in lookTasks {
            look.task.cancel()
            inFlight.end(look.release, ticket: ticket)
        }
        lookTasks.removeAll()
        dueClock?.cancel()
        dueClock = nil
        openTask?.cancel()
        openTask = nil
        opening = nil
    }

    /// A Done row's tap: its album, on this tab - looked up now when it isn't known yet (its songs asked too when the
    /// row plays, so the next ▶ does), and opened only while Requests' root is still what shows. A second tap
    /// supersedes the first.
    func open(_ row: RequestRow) {
        //? `release`: what its looks are kept under (DoneAlbum.key) - the release, or a manual search's job
        guard let album = row.opens else { return }
        let release = album.key
        let name = row.album.isEmpty ? row.title : row.album
        let artist: String? = row.artist.isEmpty ? nil : row.artist
        if let known = albumIds[release] {
            openTask?.cancel()
            openTask = nil
            opening = nil
            navigation.open(.album(AlbumRoute(id: known, name: name, artist: artist)))
            return
        }
        guard watching == .requests, reachability.online, let client = server.client else { return }
        openTask?.cancel()
        opening = row.key
        let epoch = self.epoch
        let period = self.period
        let key = row.key
        let plays = row.plays
        openTask = Task { [weak self] in
            do {
                let answer = try await client.storeAlbum(album)
                guard !Task.isCancelled, let self, self.live(epoch, period), self.opening == key else { return }
                self.opening = nil
                guard let id = answer.navidromeId, !id.isEmpty else {
                    self.notes[release] = RequestWords.note(present: !answer.present.isEmpty,
                                                            navidromeProblem: RequestWords.cantOpen(self.library.navidrome))
                    return
                }
                self.found(release, id)
                if plays && !self.inFlight.contains(release) { self.askSongs(release, id, client, period: nil) }
                // only on the list it was tapped from: Requests' root, still shown
                guard self.watching == .requests else { return }
                self.navigation.open(.album(AlbumRoute(id: id, name: name, artist: artist)))
            } catch {
                guard !Task.isCancelled, let self, self.live(epoch, period), self.opening == key,
                      !APIFailure.isCancellation(error) else { return }
                self.opening = nil
                self.notes[release] = RequestWords.cantOpen(self.library.navidrome) ?? RequestWords.notLookedUp(Platform.device)
            }
        }
    }

    /// This phone's clock in milliseconds since 1970 - the board's ages, the Done rows' times.
    private static func nowMs() -> Double {
        (Date().timeIntervalSince1970 * 1000).rounded(.down)
    }
}
