import DeadwaxCore
import Foundation
import Observation

/// One Soulseek search for a pressing, and a download from it - the Sources sheet's (Phase 6, slices 2 and 3 -
/// phase6-get-requests.md 2.10, 2.11; the web's hooks/useCandidateSearch.ts). Every rule is Core's (Sources, AutoPick,
/// StoreLine, GetSettings); this makes the requests and keeps the newest:
///
/// - ONE search, which only the newest becomes: each run lets the one before go (its request cancelled), and an answer
///   for a search let go lands nothing - `stop()` lets it go as the sheet goes.
/// - You > Getting albums asked of deadwax before every search (the web's `begin`), the Format it is scored by waited for
///   while that read is out (GetSettingsModel.format) - the search already showing as asking - and kept with it, so
///   Lossless only leaving nothing of Soulseek's answer is said as such (`Sources.nothingLossless`).
/// - Only an EDITED query overrides a search again (`Sources.queryOverride`): the field shows the first of the names
///   searched, and running it as typed would quietly drop the rest.
/// - One download per search, however fast the taps (`download`).
/// - (Slice 3) "PICK THE BEST SOURCE FOR ME" acts only on a FRESH Get (`start` - a Get, or Try again; never a search
///   again by hand): as the answer lands, When I tap Get and the chips are read as they are THEN (`Picking`), and
///   Sources.autoPick decides - never for a pressing held or on its way, nor one that can't be judged; the best match
///   through the chips at 75 or more, with the list it tops for its runners-up. A pick is downloaded as a card's Get
///   is (`Picking.picked`); when nothing qualifies, why is said (`notPicked`) and the sources show. Every search starts
///   with nothing said.
/// - (Slice 3's review) DEADWAX BACK after a search failed for want of it, the VERY RUN goes again (`rerunOnReturn`,
///   SourcesRun.onReturn): a Get or Try again afresh, picking as it would have; a search again by hand as the same
///   search again - the query it sent, the field as you typed it, never a pick.
/// - (Slice 3's review) A pick that lands as deadwax goes out of reach isn't asked for, and is never made later by
///   itself: why is said (`Sources.notPickedOffline`), the choice yours once it's back.
/// - (Slice 3's review) CLOSED as the sheet starts going (`close` - Cancel, a swipe let go, a hand-over): the search let
///   go, and nothing more from it - no answer lands, no pick is made, no download asked.
/// - (F4c) WHAT IT IS FOR is fixed as it is made (Core's SourcesFind: a Get, or another copy of one album folder), and no
///   run of it takes anything else: a Get, Try again, Search again and deadwax coming back all ask through it, and each
///   answer is kept beside it (SourcesFound), which alone says what may be asked for from it.
/// - (F4c) THE QUESTION before a copy takes an album's place (`ask`), one at a time, about one copy of the answer shown:
///   it goes as a search starts, as another answer lands and as the page does. Said yes to (`replace`), it is spent, and
///   gives the one download it named or why there is none.
@MainActor
@Observable
final class SourcesSearch {
    /// How the search stands: asking, answered or failed.
    struct Search {
        /// What it is for - and what a download from it files as.
        let find: SourcesFind
        var pending = true
        /// Its answer, with the Format it was scored by - nil until deadwax's word is in.
        var found: SourcesFound?
        var error: (any Error)?

        var release: GetRelease { find.release }
        var answer: FindCandidatesAnswer? { found?.answer }
    }

    /// (Slice 3) What a fresh Get's pick reads as its answer lands, and how it downloads.
    struct Picking {
        /// The chips as they are now, as filters.
        let filters: @MainActor () -> CandidateFilters
        /// The pick downloaded, with the list it tops: what became of it.
        let picked: @MainActor (Candidate, [Candidate]) -> Sent
    }

    /// What became of a pick (slice 3's review, finding 2).
    enum Sent {
        /// Asked for: the sheet goes as after a card's Get ((U8e) the album's page staying in front).
        case asked
        /// deadwax out of reach as it landed: not asked, and said so here.
        case offline
        /// Not asked for another reason - the sheet says why, over the sources.
        case notAsked
    }

    /// (F4c) What this search is for, whatever it goes on to do.
    nonisolated let find: SourcesFind
    private(set) var search: Search?
    /// (Slice 3) Why a fresh Get set to pick didn't ("… - choose a source yourself.") - nil otherwise, and at every search.
    private(set) var notPicked: String?
    /// One more for every answer that lands: what Add to my library added from is the answer of this number (the web's
    /// `addedFrom`, an answer's identity), so the next search's box is drawn as deadwax says it again.
    private(set) var landed = 0
    /// The query field: what it says now.
    var query = ""
    /// (Slice 3's review) The last search run, and the pick a fresh one makes - what deadwax coming back runs again.
    @ObservationIgnored private(set) var lastRun: SourcesRun?
    @ObservationIgnored private var lastPicking: Picking?
    /// (Slice 3's review) The sheet is going: nothing more from this search.
    @ObservationIgnored private(set) var closed = false

    /// What the last answer said it searched for: a query typed is an edit only when it differs.
    @ObservationIgnored private var shownQuery = ""
    /// The field holds words of the person's own - what Search again would search (Sources.queryOverride): (the Mac
    /// app, slice 2) Escape doesn't cancel the sheet meanwhile. Read with `query`, which changes whenever this can.
    var edited: Bool { !Sources.queryOverride(query, shownQuery).isEmpty }
    @ObservationIgnored private var task: Task<Void, Never>?
    /// One more for each run and each stop: an answer of an older number lands nothing.
    @ObservationIgnored private var runs = 0
    /// (F4c) The question up, if one is.
    private var asking = CopyAsking()
    /// This search has asked for a download.
    @ObservationIgnored private var asked = false

    init(_ find: SourcesFind) {
        self.find = find
    }

    /// A Get, or Try again: the pressing searched for afresh, the last album's query let go (a search again would take
    /// it for an edit) - and a pick made as it lands, when When I tap Get says so (`picking`).
    /// (F4c) `server`, in every run: deadwax's version as /me says it now, which the answer is read beside (SourcesFound).
    func start(client: DeadwaxClient?, server: String?, settings: GetSettingsModel, picking: Picking? = nil) {
        guard !closed else { return }
        query = ""
        shownQuery = ""
        lastPicking = picking
        run(.fresh, client: client, server: server, settings: settings)
    }

    /// The same pressing searched again - with the field's query only when it was edited. Never picks.
    func requery(client: DeadwaxClient?, server: String?, settings: GetSettingsModel) {
        guard search != nil else { return }
        run(.requery(override: Sources.queryOverride(query, shownQuery)), client: client, server: server,
            settings: settings)
    }

    /// (Slice 3's review, finding 1) deadwax is back: a search that failed for want of it runs again as the very run it
    /// was (SourcesRun.onReturn) - a Get or Try again afresh, with its pick; a search again by hand with the query it
    /// sent and the field left as typed (a fresh start would empty it), never picking. Nothing otherwise.
    func rerunOnReturn(client: DeadwaxClient?, server: String?, settings: GetSettingsModel) {
        guard let search, let kind = SourcesRun.onReturn(lastRun, error: search.error) else { return }
        switch kind {
        case .fresh: start(client: client, server: server, settings: settings, picking: lastPicking)
        case .requery: run(kind, client: client, server: server, settings: settings)
        }
    }

    /// The search let go (which stops it in slskd too, as its request goes).
    func stop() {
        runs += 1
        task?.cancel()
        task = nil
    }

    /// (Slice 3's review, finding 4) The sheet is going - Cancel, a swipe let go, a download asked for: the search let go,
    /// and nothing more from this one. A new Get is a new search.
    func close() {
        closed = true
        asking.away()
        stop()
    }

    // MARK: another copy (F4c)

    /// The question before a copy takes the album's place - nil for none up.
    var question: CopyQuestion? { asking.question }

    /// A copy's Get: the question about it asked.
    func ask(_ question: CopyQuestion) {
        guard !closed else { return }
        asking.ask(question)
    }

    /// The question's sheet is up, its slide over: from here a yes to it can count (CopyAsking.leastUp).
    func isUp(_ question: CopyQuestion) {
        asking.isUp(question, at: Monotonic.seconds())
    }

    /// Cancel, and the sheet pulled down: nothing is asked for.
    func away() {
        asking.away()
    }

    /// "Get and Replace": the question's one download, or why there is none - nil where no question is up (a second press
    /// of the button, its sheet still going down), and where it has only just come up (the second tap of a double tap on
    /// the copy's Get): that one stays.
    func replace() -> Result<EnqueueBody, NotAsked>? {
        guard let consent = asking.yes(at: Monotonic.seconds()) else { return nil }
        return find.replace(consent)
    }

    /// A card's Get: true the first time for this search's answer, false for a second tap before the sheet closed - and
    /// for any tap once it is going.
    func download() -> Bool {
        guard !closed, search?.found != nil, !asked else { return false }
        asked = true
        return true
    }

    /// The Get couldn't be asked at all (nothing was sent): another tap may ask it.
    func downloadAgain() {
        asked = false
    }

    private func run(_ kind: SourcesRun, client: DeadwaxClient?, server: String?, settings: GetSettingsModel) {
        guard !closed else { return }
        stop()
        let number = runs
        lastRun = kind
        // only a fresh Get picks (SourcesRun.picks)
        let picking = kind.picks ? lastPicking : nil
        asked = false
        asking.away()
        let find = self.find
        search = Search(find: find)
        notPicked = nil
        // asked before every search, so a Format changed elsewhere is the one searched by
        settings.ask()
        task = Task { [weak self] in
            let format = await settings.format()
            guard let self, number == self.runs, !Task.isCancelled else { return }
            guard let client else {
                self.search = Search(find: find, pending: false, error: URLError(.notConnectedToInternet))
                return
            }
            do {
                let answer = try await client.findCandidates(find.body(format: format, queryOverride: kind.override))
                guard number == self.runs, !Task.isCancelled, !self.closed else { return }
                self.landed += 1
                self.asking.away()
                let found = SourcesFound(find, answer: answer, format: format, server: server)
                self.search = Search(find: find, pending: false, found: found)
                self.query = answer.query
                self.shownQuery = answer.query
                if let picking { self.pick(found, settings: settings, picking: picking) }
            } catch {
                guard number == self.runs, !Task.isCancelled, !APIFailure.isCancellation(error) else { return }
                self.search = Search(find: find, pending: false, error: error)
            }
        }
    }

    /// A fresh Get's answer landed: When I tap Get and the chips read now (the web's `picking`, read as the answer
    /// lands), and the pick downloaded - or why not said. A pick deadwax went out of reach for says why here, and isn't
    /// made later; one that couldn't be asked otherwise (no deadwax to ask) says nothing here: the sheet says why, over
    /// the sources.
    private func pick(_ found: SourcesFound, settings: GetSettingsModel, picking: Picking) {
        guard !closed else { return }
        let mode = (settings.settings ?? .defaults).mode
        switch found.autoPick(fresh: true, mode: mode, filters: picking.filters()) {
        case .off:
            return
        case .picked(let candidate, let list):
            if picking.picked(candidate, list) == .offline { notPicked = Sources.notPickedOffline }
        case .notPicked(let line):
            notPicked = line
        }
    }
}
