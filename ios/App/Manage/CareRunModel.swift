import DeadwaxCore
import Observation
import SwiftUI
import UIKit

/// Library care's state, held by the app (Phase 8, slice 7 - notes/ios-specs/phase8-managing.md 6; the web's
/// app/useLibraryCare.ts, whose module keeps its runs for the page's life): the library's scan (`GET
/// /library/albums?tracks=false` with its ETag - LibraryScanModel - and Rescan's `POST /library/rescan?tracks=false`), the
/// words typed to narrow the runs, and the runs themselves - Get covers, Get CD art and Get lyrics, one album at a time
/// through the route a single Get uses (`getCover`, `getDiscArt`, `getLyrics`, each with its own wait), never a loop on
/// the server. Held by the app, so leaving the page doesn't stop a run, and each run's result stays until the next of its
/// kind.
///
/// Every decision is Core's CareRuns (library-care-vectors.json, LibraryCareTests): when the page reads the library,
/// when Rescan and Start may go, which albums a run takes, the next album or the run's end, what each album came to, when
/// Needs a look's count is told, and when the screen stays on. This only carries them out (`drive`, `reading`): asks,
/// keeps and hands on. Each album's request is held through the app going to the background (BackgroundHold), and the
/// run stops after it (CareRuns.suspended - the phone's own: iOS suspends the app soon after); Edit albums going (/me
/// says so, or deadwax refuses an album with a 403 - /me is then asked again) or the session ending (the sign-in over
/// the app) stops it the same way, and deadwax going out of reach stops it at once (care-fixes, below). Start carries
/// on: it asks again which albums still lack one.
/// Nothing is read while the sign-in is over the app (its 401 would only be said as a failure); once it goes, the page
/// reads again.
///
/// Another person (`reset`): the run stops before its next album - the album out's answer dropped, its call not cancelled -
/// nothing of the last person's kept, the screen let sleep.
///
/// (F3a) And the fourth run, the fake FLAC check (`startCheck`, `driveCheck`): Look after the library's, one album a call
/// through `POST /library/audio_check`, each waited for by its own songs (AudioCheck.wait) and held through the
/// background the same way - one run at a time among the four (CareRuns), its list walked once. A 503 ends it, three
/// albums in a row never answered end it, a 403 stops it with /me asked again; Needs a look's count is told once at its
/// end when it measured anything. Edit album opened from its list tells it what became of the folder (`heard`).
///
/// (care-fixes) Every run's album out is held (`held`): deadwax going out of reach lets it go at once - its call
/// cancelled, the run ended there - rather than waiting for its answer; and while it is out deadwax is asked how it is
/// every CareRuns.heartbeat seconds, so a deadwax gone silent is heard (the transport tells Reachability, as of any
/// request). Stop, the background, the session and the permission still land after the album out.
@MainActor
@Observable
final class CareRunModel {
    /// The library's scan - Library care's own.
    private(set) var scan = LibraryScanModel()
    /// The runs, Rescan and the scan's freshness (Core's CareRuns): every move decided there.
    private(set) var runs = CareRuns()
    @ObservationIgnored private let server: ServerModel
    @ObservationIgnored private let reachability: Reachability
    @ObservationIgnored private weak var navigation: AppNavigation?
    /// One more each time the person changes: a run, a read or a rescan for the last one stops where it is.
    @ObservationIgnored private var generation = 0
    /// The page is on screen (between its onAppear and onDisappear), and has been at least once since the person
    /// changed.
    @ObservationIgnored private var onScreen = false
    @ObservationIgnored private var shownBefore = false
    /// The app is in front.
    @ObservationIgnored private var active = true
    /// deadwax could be reached, as last heard.
    @ObservationIgnored private var lastOnline = true
    /// (care-fixes) The album out's call, while one is - its ticket, and how it is let go.
    @ObservationIgnored private var albumOut: (ticket: Int, letGo: () -> Void)?
    @ObservationIgnored private var asked = 0

    init(server: ServerModel, reachability: Reachability, navigation: AppNavigation) {
        self.server = server
        self.reachability = reachability
        self.navigation = navigation
        lastOnline = reachability.online
    }

    // MARK: what the page draws

    /// Who sees which part (permissions.ts careParts).
    var parts: Managing.CareParts { Managing.careParts(server.access.permissions) }

    /// In nobody's library is drawn: logins on, and Look after the library.
    var heldShown: Bool { Managing.heldShown(loginsOn: server.access.on, parts: parts) }

    /// deadwax's own words, for whoever runs it (access.ts seesDetail).
    private var admin: Bool { server.access.seesDetail }

    /// The page shows and the app is in front.
    private var visible: Bool { onScreen && active }

    /// The words typed to narrow the runs.
    var narrow: String {
        get { runs.narrow }
        set { runs.narrow = newValue }
    }

    /// The page's state before its sections (the web's ladder: LIBRARY_PATH's problem, reading, a failed read with no
    /// albums to show, else the sections) - a read ended, answered or not, being the web's `loaded`.
    var state: NeedsLook.State {
        NeedsLook.state(problem: scan.answer?.problem, loaded: scan.ended, failed: scan.failed != nil,
                        albums: scan.albums.count)
    }

    /// The last read's failure in the page's words, as the web's ladder says it: READ_FAILED with no albums to show
    /// (nothing read yet, or a library read empty), REREAD_FAILED over the albums on screen - or deadwax's own words.
    var failure: String? {
        scan.failure(saying: scan.albums.isEmpty ? LibraryCare.readFailed : LibraryCare.rereadFailed)
    }

    /// The facts under Rescan, at `now` (milliseconds).
    func facts(now: Double) -> String {
        LibraryCare.facts(scan.albums, loaded: scan.loaded, loading: scan.reading, scannedAt: scan.answer?.scannedAt,
                          scanSeconds: scan.answer?.scanSeconds ?? 0, rescanning: runs.rescanning, now: now)
    }

    /// Rescan may be pressed.
    func rescanOpen(online: Bool) -> Bool {
        runs.rescanOpen(allowed: parts.rescan, online: online, problem: scan.answer?.problem != nil, reading: scan.reading)
    }

    /// The albums a kind's run would take now (nil: Checking the library…).
    func targets(_ kind: BulkTargets.Kind) -> [ScanAlbum]? {
        runs.targets(kind, scan.albums)
    }

    /// The scope's note under Narrow to.
    var scopeNote: String {
        LibraryCare.scopeNote(real: runs.real, inScope: LibraryCare.narrow(scan.albums, runs.narrow).count,
                              all: scan.albums.count, typed: runs.narrow)
    }

    /// Start may be pressed for `kind`.
    func startOpen(_ kind: BulkTargets.Kind, online: Bool) -> Bool {
        runs.startOpen(kind, scan.albums, allowed: parts.bulk, online: online)
    }

    // MARK: the fake FLAC check (F3a)

    /// The check is drawn: Look after the library, and a scan from a server that has it (3.0.8).
    var checkShown: Bool { CareRuns.checkShown(audio: parts.audio, scan: scan.answer?.audioCheck) }

    /// The server says it can check nothing (`audio_check.available` false): no button, and why.
    var cannotCheck: Bool { scan.answer?.audioCheck?.available == false }

    /// (F4c) The album a found row is about, as the scan in hand has it - what Find Another Copy goes by, so a row whose
    /// album is gone, or that Edit album deleted, offers nothing (LibraryCare.tsx `scanned`).
    func scanned(_ row: AudioCheck.FoundRow) -> ScanAlbum? {
        guard !row.deleted else { return nil }
        return scan.answer?.album(at: row.path)
    }

    /// The albums the check would take now (nil: Checking the library…, or a server that can't).
    var checkTargets: [ScanAlbum]? { runs.checkTargets(scan.albums, cannot: cannotCheck) }

    /// What Check will do, said before it starts (its hint) - or why it can't.
    var checkNote: String { checkNote(targets: checkTargets, withFlacs: withFlacs) }

    /// ...of `targets` and `withFlacs` (the Mac's, from its page's one snapshot).
    func checkNote(targets: [ScanAlbum]?, withFlacs: Int) -> String {
        AudioCheck.note(targets: targets, cannot: cannotCheck, missing: scan.answer?.audioCheck?.missing, detail: admin,
                        typed: runs.narrow, withFlacs: withFlacs)
    }

    /// The row's line when the check isn't running: how many albums it would take - or, on a server that can't, the
    /// first sentence of why (App Design's ruling 4).
    var checkLine: String { checkLine(targets: checkTargets, withFlacs: withFlacs) }

    func checkLine(targets: [ScanAlbum]?, withFlacs: Int) -> String {
        cannotCheck ? AudioCheck.cannotLead : AudioCheck.rowLine(count: targets?.count, withFlacs: withFlacs)
    }

    /// The rest of why, in a note under the row: the libraries only for whoever runs deadwax - nil when there is none.
    var cannotNote: String? {
        guard cannotCheck else { return nil }
        let rest = AudioCheck.cannotRest(missing: scan.answer?.audioCheck?.missing, detail: admin)
        return rest.isEmpty ? nil : rest
    }

    /// The album folders in scope holding a FLAC.
    private var withFlacs: Int { AudioCheck.withFlacs(LibraryCare.narrow(scan.albums, runs.narrow)) }

    /// Check may be pressed.
    func checkOpen(online: Bool) -> Bool {
        runs.checkOpen(scan.albums, allowed: parts.audio, online: online, cannot: cannotCheck)
    }

    // MARK: showing

    /// The page came on screen: read the first time, after a gap, for a kind behind - and once underneath as it shows
    /// again.
    func shows() {
        let again = shownBefore
        shownBefore = true
        onScreen = true
        screen()
        readIfNeeded(again: again)
    }

    /// The page went (another tab, popped, a page pushed over it).
    func hides() {
        onScreen = false
        screen()
    }

    /// The scene's phase: to the background, a run stops after the album out and the screen may sleep; back in front
    /// with the page up, it is shown again.
    func scene(_ phase: ScenePhase) {
        switch phase {
        case .background:
            active = false
            runs.suspended()
            screen()
        case .active:
            guard !active else { return }
            active = true
            screen()
            if onScreen { readIfNeeded(again: true) }
        default:
            break
        }
    }

    /// deadwax came into reach or went out of it (Reachability): out, the run stops - (care-fixes) the album out let go,
    /// its call cancelled - and the scan on screen is how it was; back, it is read again before anything starts.
    func reachChanged() {
        let now = reachability.online
        guard now != lastOnline else { return }
        lastOnline = now
        runs.reach(now)
        if !now { albumOut?.letGo() }
        if now { readIfNeeded(again: false) }
    }

    /// The sign-in over the app went (signed in again as the same person, or logins turned off): what failed while it
    /// was there is read again, as the page shown again would.
    func sessionBack() {
        readIfNeeded(again: true)
    }

    /// The screen stays on while a run goes and its page is in front - and only then (ScreenAwake: with Re-time's, slice
    /// 8's, the one place the idle timer is set). (The Mac app, slice 5) And on the Mac App Nap is kept off while a run
    /// goes, its page in front or not (WorkAwake).
    private func screen() {
        ScreenAwake.keep(runs.keepsScreenOn(visible: visible), for: .libraryCare)
        WorkAwake.keep(runs.running, for: .libraryCare)
    }

    // MARK: reading

    /// The library read, when CareRuns says the page reads now - never under the sign-in over the app, where the page
    /// still counts as shown (nothing over it disappears it) and its 401 would only be said as a failure; `sessionBack`
    /// reads once it goes.
    private func readIfNeeded(again: Bool) {
        guard parts.shown, server.signInOver == nil,
              runs.readsNow(shown: visible, online: reachability.online, again: again, loaded: scan.loaded,
                            reading: scan.reading) else { return }
        Task { await read() }
    }

    /// The library read (its failure in the page's words - `failure`). Once it lands, CareRuns is asked again: a read
    /// already out as a run ended, or as deadwax came back into reach, began too early to trust - it isn't asked for
    /// then (one is out), so it is asked for now.
    func read() async {
        guard parts.shown, let client = server.client else { return }
        let ticket = runs.readBegan()
        let mine = generation
        let read = await scan.read(client: client, admin: admin)
        guard mine == generation, read == .landed else { return }
        runs.readLanded(ticket)
        readIfNeeded(again: false)
    }

    /// Try again (the first read's, or the line over the sections): never while a read or a rescan is out.
    func retry() {
        guard !scan.reading, !runs.rescanning, reachability.online else { return }
        Task { await read() }
    }

    /// Rescan pressed: every file read again; after it, Needs a look's count told (it reads the saved scan the rescan
    /// wrote) - or, never answered, said that it may have finished and the library read again first.
    func rescan() {
        guard let client = server.client,
              let ticket = runs.rescan(allowed: parts.rescan, online: reachability.online,
                                       problem: scan.answer?.problem != nil, reading: scan.reading) else { return }
        let mine = generation
        Task {
            let how = await scan.rescan(client: client, admin: admin)
            guard mine == generation else { return }
            let after = runs.rescanEnded(ticket, how)
            if after.mayHaveFinished { AccessibilityNotification.Announcement(EditWords.mayHaveFinished).post() }
            if after.readAgain { await read() }
            guard mine == generation else { return }
            if after.tell { navigation?.managed() }
            readIfNeeded(again: false)
        }
    }

    // MARK: the runs

    /// Start pressed on `kind`: the run begun over the albums it takes now, and driven one album at a time.
    func start(_ kind: BulkTargets.Kind) {
        guard runs.start(kind, scan.albums, allowed: parts.bulk, online: reachability.online) else { return }
        screen()
        let mine = generation
        Task { await drive(mine) }
    }

    /// Stop pressed: the run ends after the album out.
    func stop(_ kind: BulkTargets.Kind) {
        runs.stop(kind)
    }

    /// The run, one album at a time, as CareRuns says: each album fetched (held through the background), counted, and
    /// Needs a look's count told after each that wrote or may have; a 403 stops it, and /me is asked again so the page
    /// draws what this person may do now; once over, its result announced, the screen let sleep, and the library read
    /// for the kind it left behind.
    private func drive(_ mine: Int) async {
        while mine == generation {
            // the session ended (the sign-in over the app), or there is none to ask with: every album after would be
            // refused
            let client = server.client
            if server.signInOver != nil || client == nil { runs.sessionEnded() }
            switch runs.next(allowed: parts.bulk, online: reachability.online) {
            case .album(let album):
                guard let kind = runs.under?.kind, let client else { return }
                let step = await held(Task { await fetch(kind, album, with: client) }, client: client, mine: mine)
                guard mine == generation else { return }
                if case .forbidden = step { Task { await server.refreshMe() } }
                if runs.finished(step) { navigation?.managed() }
            case .ended(let kind):
                AccessibilityNotification.Announcement(runs.result(kind)).post()
                screen()
                readIfNeeded(again: false)
                return
            case .nothing:
                return
            }
        }
    }

    /// One album's step: the route a single Get uses, its answer or its failure as CareRuns counts it.
    private func fetch(_ kind: BulkTargets.Kind, _ album: ScanAlbum,
                       with client: DeadwaxClient) async -> BulkTargets.Step {
        let hold = BackgroundHold(named: "Library care: \(LibraryCare.label(kind))")
        defer { hold.end() }
        do {
            switch kind {
            case .covers:
                _ = try await client.getCover(path: album.path)
                return .answered(BulkTargets.Outcome(written: 1))
            case .disc:
                _ = try await client.getDiscArt(album)
                return .answered(BulkTargets.Outcome(written: 1))
            case .lyrics:
                return .answered(BulkTargets.outcome(try await client.getLyrics(album)))
            }
        } catch {
            return BulkTargets.step(kind, album, failure: error)
        }
    }

    // MARK: the check (F3a)

    /// Check pressed: the run begun over the albums it takes now, walked once, one album a call.
    func startCheck() {
        guard runs.startCheck(scan.albums, allowed: parts.audio, online: reachability.online, cannot: cannotCheck) else {
            return
        }
        screen()
        let mine = generation
        Task { await driveCheck(mine) }
    }

    /// Stop pressed on the check: it ends after the album out.
    func stopCheck() {
        runs.stopCheck()
    }

    /// What Edit album did to an album the last check lists, opened from its row: the row followed through a rename, or
    /// marked deleted (LibraryCare.tsx's `heard`).
    func heard(_ change: NeedsLook.FolderChange) {
        runs.checkedMoved(change)
    }

    /// The check, one album at a time, as CareRuns says: each album checked (held through the background), counted; a
    /// 403 stops it, and /me is asked again; once over, Needs a look's count told if it measured anything, its result
    /// announced, the screen let sleep, and the library read (the scan in hand is behind what was kept).
    private func driveCheck(_ mine: Int) async {
        while mine == generation {
            let client = server.client
            if server.signInOver != nil || client == nil { runs.sessionEnded() }
            switch runs.nextCheck(allowed: parts.audio, online: reachability.online) {
            case .album(let album):
                guard let client else { return }
                let step = await held(Task { await check(album, with: client) }, client: client, mine: mine)
                guard mine == generation else { return }
                if case .forbidden = step { Task { await server.refreshMe() } }
                runs.finishedCheck(step)
                // (the fix round) never answered: the next album waits for Reachability's probe - out of reach, it ends
                if case .failed(_, away: true) = step { await reachability.settled() }
            case .ended(let measured):
                if measured { navigation?.managed() }
                AccessibilityNotification.Announcement(runs.checkResult).post()
                screen()
                readIfNeeded(again: false)
                return
            case .nothing:
                return
            }
        }
    }

    /// One album's check: its answer, or its failure as the web counts it (deadwax's own words for whoever runs it).
    private func check(_ album: ScanAlbum, with client: DeadwaxClient) async -> AudioCheck.Step {
        let hold = BackgroundHold(named: "Library care: \(AudioCheck.label)")
        defer { hold.end() }
        do {
            return AudioCheck.step(try await client.checkAudio(album))
        } catch {
            return AudioCheck.step(failure: error, admin: admin)
        }
    }

    // MARK: the album out (care-fixes)

    /// The album out's `call`, held: let go as deadwax goes out of reach (`reachChanged`) - a Get's counted as one that
    /// may have written, the check's not counted (Core's steps for a cancellation) - and while it's out deadwax asked how
    /// it is every CareRuns.heartbeat seconds through the ordinary client (the transport's own wait), the answer unread:
    /// one unanswered sets off Reachability's probe. Never past another person (`reset`), nor holding the model.
    private func held<Step: Sendable>(_ call: Task<Step, Never>, client: DeadwaxClient, mine: Int) async -> Step {
        asked += 1
        let ticket = asked
        albumOut = (ticket, { call.cancel() })
        if !reachability.online { call.cancel() }
        let beat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(CareRuns.heartbeat))
                guard !Task.isCancelled, self?.generation == mine else { return }
                _ = try? await client.health()
            }
        }
        let step = await call.value
        beat.cancel()
        if albumOut?.ticket == ticket { albumOut = nil }
        return step
    }

    // MARK: another person

    /// The person changed: the run stops (its answer dropped, no call cancelled), nothing of theirs kept, the screen let
    /// sleep.
    func reset() {
        generation += 1
        runs = CareRuns()
        scan = LibraryScanModel()
        shownBefore = false
        onScreen = false
        screen()
    }
}
