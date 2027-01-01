import DeadwaxCore
import Foundation
import Observation

/// (A4a - notes/ios.md "The artist's own search, A4a (9 Dec)") An artist page's own search (the web's 2.1.80, ArtistPage.tsx's
/// `find`): their albums and their songs for the words in its box. One per page (ArtistView, an artist of the library's
/// or MusicBrainz's alone) - each with song doors of its own (SongDoors), so its songs open and play as
/// Search's do.
///
/// - Their albums: the page's own rows, from every album and single and EP of theirs (MBArtistModel's `every`, Studio
///   Only off whatever the switches say) - found by title (ArtistFind.found), what was drawn kept in its place as later
///   lists land (`foundLaid`). The page draws them; this keeps their laying.
/// - Their songs, two halves, each latest-only (ArtistFind.Halves): yours - the library's search (search3, Songs' counts)
///   kept to them (`songsBy`) - asked `SearchReading.librarySettleMs` after typing stops; MusicBrainz's -
///   `arid:<id> AND recording:(…)` - `musicBrainzSettleMs` after it stops with `musicBrainzMinChars` or more, at once on
///   Return, a question already answered this session taken from Search's kept answers with no ask. Yours first; a
///   library still out `SearchPacing.libraryLateMs` on goes under MusicBrainz's for those words (`lateFor`).
/// - Nothing asked while deadwax can't be reached, nor yours while Navidrome is known not to be there, nor theirs with no
///   MusicBrainz id. Who they are not settled yet (their answer still to come), nothing is asked: a search come back to
///   would otherwise let MusicBrainz's half go before its id is known.
/// - KEPT FOR THE SESSION (ArtistFind.Session, `MBArtistPage.kept` artists): the words, both halves, the songs and folds
///   open and both lists' laying - written as they change. A page made afresh for the artist reads it as it is made,
///   each half's answer in hand and nothing else (ArtistFind.Halves.resume), so its first frame draws the search and
///   nothing in hand is asked again: your songs not in hand are asked at once in reach, MusicBrainz's as freshly typed
///   words. A page shown again with this model alive (`appeared`) asks, in reach, just what Try Again would offer,
///   anything out left alone (ArtistFind.Halves.tryAgain). `.asking` exactly while a request is out. The box emptied,
///   the artist's is let go - the words, both halves and both layings.
/// - A new person (`reset`): every artist's let go, and a page still alive from before writes nothing more to the
///   session (`epoch`).
@MainActor
@Observable
final class ArtistFindModel {
    /// What the page says of who they are and what may be asked (`see`).
    struct Context: Equatable {
        var mbid: String?
        /// Their id in the library (Navidrome's), which your songs are kept to - nil: none of yours asked.
        var libraryId: String?
        var name: String?
        var online: Bool
        var navidromeOk: Bool
        /// Who they are is settled: their answer (or its failure) in hand, or deadwax out of reach.
        var settled: Bool
    }

    /// The box as typed.
    private(set) var text: String
    private(set) var halves: ArtistFind.Halves
    /// The words whose library songs were still out `libraryLateMs` on.
    private(set) var lateFor: String?
    let doors: SongDoors
    /// The session's key for the page's artist (ArtistFind.Session.page).
    let page: String

    @ObservationIgnored private(set) var context: Context?
    /// How the songs and the albums found were laid out for the words - read and kept as they are drawn.
    @ObservationIgnored private var laid: ArtistFind.Laid?
    @ObservationIgnored private var foundLaid: ArtistFind.Laying?
    /// The page come back to with its search kept (made afresh, or shown again): its first pacing in reach asks only
    /// what wasn't in hand (`Halves.cameBack`).
    @ObservationIgnored private var back: ArtistFind.Back?
    /// Words in the box as last paced: the box emptied lets everything go once.
    @ObservationIgnored private var live: Bool
    /// The box as last paced (the web's `pacedFind`): the same box stands what was asked for it.
    @ObservationIgnored private var paced: String?
    @ObservationIgnored private var server: ServerModel?
    @ObservationIgnored private var clocks: [Task<Void, Never>] = []
    @ObservationIgnored private var songClock: Task<Void, Never>?
    @ObservationIgnored private var askingYours: Task<Void, Never>?
    @ObservationIgnored private var askingTheirs: Task<Void, Never>?

    /// The session's searches (ArtistFind.Session) - every person's let go with them (`reset`).
    private static var session = ArtistFind.Session()
    /// One more at every reset: a model made before it keeps nothing after, and no answer it asked lands.
    private static var epoch = 0
    @ObservationIgnored private let epoch: Int
    /// The page has been shown once: a later appearance is a page come back to (`appeared`).
    @ObservationIgnored private var shown = false

    /// A new person: no page's search kept.
    static func reset() {
        epoch += 1
        session = ArtistFind.Session()
    }

    /// Made for the person the app has now.
    private var current: Bool { epoch == Self.epoch }

    init(page: String) {
        self.page = page
        epoch = Self.epoch
        doors = SongDoors { (navigation: AppNavigation) -> [AppRoute] in navigation.shownStack }
        if let kept = Self.session.kept(page) {
            text = kept.text
            // answers in hand stand, nothing else (second fix round: nothing out is said to be)
            var halves = kept.halves
            halves.resume()
            self.halves = halves
            laid = kept.laid
            foundLaid = kept.found
            doors.reopen(songs: kept.openSongs, folds: kept.openFolds)
            back = .made
            live = true
            paced = kept.text
        } else {
            text = ""
            halves = ArtistFind.Halves()
            back = nil
            live = false
        }
        doors.changed = { [weak self] in self?.keep() }
    }

    /// The box's words as the search goes by them (JavaScript's `trim()`).
    var words: String { JSText.trim(text) }
    var searching: Bool { !words.isEmpty }

    /// The app's models the search asks and opens with - as the page appears, before anything can be tapped.
    func bind(server: ServerModel, reachability: Reachability, navigation: AppNavigation, search: SearchModel) {
        guard self.server == nil else { return }
        self.server = server
        doors.bind(server: server, reachability: reachability, navigation: navigation)
        doors.indexIn = { [weak search] in search?.ownedIndex }
        doors.evidenceIn = { [weak self] in self?.evidence ?? .none }
    }

    /// What says a pressing you hold has a song, as Search has it: your songs for the words, and every album's
    /// pressings the session has.
    var evidence: SongEvidence {
        SongEvidence(heard: halves.heard(words), pressings: GroupPageModel.keptReleases)
    }

    /// The page as it now stands: asked anew (the web's effect on its id, library id and Navidrome) when it changed.
    /// (1 Jan, L3) The same artist, in reach before and after - their id in the library come, Navidrome there or not - is the
    /// same search under the same words: a song's row already asking for its album goes on.
    func see(_ context: Context) {
        guard context != self.context else { return }
        let before = self.context
        self.context = context
        pace(doorsStand: before.map { $0.mbid == context.mbid && $0.online && context.online } ?? false)
    }

    /// (fix round) The page showing (`onAppear`): its first time, nothing; again, with this model alive - a page shown
    /// again, which asks in reach just what Try Again would offer (`cameBack(.shown, …)`), anything out left alone.
    func appeared() {
        guard shown else {
            shown = true
            return
        }
        guard searching else { return }
        if back == nil { back = .shown }
        pace()
    }

    // MARK: the box

    /// A keystroke: the halves paced for the box as it now stands.
    func type(_ typed: String) {
        let typed = SearchModel.clamped(typed)
        guard typed != text else { return }
        text = typed
        pace()
        keep()
    }

    /// Return (the web's `submitFind`): both halves asked at once - MusicBrainz for the words as they stand, the last
    /// one whole (no `*`).
    func submit() {
        guard searching else { return }
        songClock?.cancel()
        songClock = nil
        askYours(words, again: true)
        if let query = ArtistFind.songQuery(mbid: context?.mbid, text, entered: true) { askTheirs(words, query: query) }
        keep()
    }

    /// The box emptied (Cancel, the ✕, Escape): the page as it was, everything let go.
    func clear() {
        type("")
    }

    /// The page stopped showing: a song's album asking the id bridge lets go (it opens only where it was tapped).
    func standDown() {
        doors.standDown()
    }

    // MARK: the pacing (the web's effect)

    private func pace(doorsStand: Bool = false) {
        guard let context, context.settled else { return }
        songClock?.cancel()
        songClock = nil
        for clock in clocks { clock.cancel() }
        clocks = []
        // (second fix round) a page come back to waits for deadwax in reach: out of reach nothing can be asked
        let pending = ArtistFind.pacing(back, online: context.online)
        back = pending.left
        let sameBox = paced == text
        paced = text
        let words = self.words
        guard !words.isEmpty else {
            // the box emptied: both halves called off and let go, the page as it was - nothing done as the page comes
            guard live else { return }
            live = false
            askingYours?.cancel()
            halves.letGoYours()
            dropTheirs()
            doors.letGo()
            lateFor = nil
            // (fix round) the layings too, as the web's: words typed again are laid afresh
            laid = nil
            foundLaid = nil
            return
        }
        live = true
        if let came = pending.now {
            // the page come back to with its search kept: what was in hand stands; your songs not in hand (made
            // afresh), or what Try Again would offer (shown again), asked at once
            let again = halves.cameBack(came, words, mbid: context.mbid)
            if again.yours { askYours(words, again: true) }
            if let query = again.theirs { askTheirs(words, query: query, again: true) }
        } else if !doorsStand {
            doors.standDown()
        }
        if lateFor != words { lateFor = nil }
        clocks.append(after(SearchReading.librarySettleMs) { (model: ArtistFindModel) -> Void in model.askYours(words) })
        // the library's songs still out `libraryLateMs` on: MusicBrainz's rows stop waiting for them
        clocks.append(after(SearchPacing.libraryLateMs) { (model: ArtistFindModel) -> Void in
            let now = model.halves.yours
            if !(now.text == words && (now.state == .done || now.state == .failed)) { model.lateFor = words }
        })
        // (second fix round) shown again, a refusal for the words stands: its Try Again offers nothing
        if pending.now == .shown && halves.refused(words, mbid: context.mbid) { return }
        let query = ArtistFind.songQuery(mbid: context.mbid, text)
        switch halves.step(words, query: query, mbid: context.mbid, sameBox: sameBox) {
        case .drop:
            dropTheirs()
        case .stand:
            break
        case .ask:
            guard let query else { return }
            if case .songs(let found)? = SearchModel.kept.kept(SearchAnswersKept.songsKey(query), at: Monotonic.seconds()) {
                // a question already answered this session: taken at once, with no ask
                askingTheirs?.cancel()
                if halves.take(words, query: query, found) { doors.closeSongs() }
            } else if SearchReading.asksMusicBrainzBySettling(words) {
                songClock = after(SearchReading.musicBrainzSettleMs) { (model: ArtistFindModel) -> Void in
                    model.songClock = nil
                    model.askTheirs(words, query: query)
                }
            } else if halves.theirs.text != words {
                dropTheirs()
            }
        }
    }

    private func after(_ ms: Int, _ then: @escaping @MainActor (ArtistFindModel) -> Void) -> Task<Void, Never> {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
            guard !Task.isCancelled, let self else { return }
            then(self)
        }
    }

    // MARK: the halves

    /// Whether your songs are asked at all: their id in the library, Navidrome there, deadwax in reach.
    var yoursAsked: Bool {
        context.map(Self.asksYours) ?? false
    }

    private static func asksYours(_ context: Context) -> Bool {
        context.libraryId != nil && context.navidromeOk && context.online
    }

    /// Your songs by them for the words (the web's `askYours`): asked once for the words - again only after it
    /// failed (`again`: its Try Again, Return, the page come back to).
    func askYours(_ words: String, again: Bool = false) {
        guard yoursAsked, let id = context?.libraryId, let client = server?.client else { return }
        let name = context?.name
        guard let ask = halves.askYours(words, again: again) else { return }
        askingYours?.cancel()
        askingYours = Task { [weak self] in
            do {
                let found = try await client.searchLibrary(words, counts: SearchPacing.chip(.songs))
                guard let self, self.current else { return }
                let songs = ArtistFind.songsBy(found.songs, id: id, name: name)
                guard self.halves.yoursAnswered(ask, songs) else { return }
                // their albums asked, so a song's tap plays
                self.doors.prefetch(SearchPacing.albumsToPrefetch(songs).filter { self.doors.ready[$0] == nil })
                self.keep()
            } catch {
                guard let self, self.current, self.halves.yoursFailed(ask, error) else { return }
                self.keep()
            }
        }
    }

    /// Their songs on MusicBrainz for a question (the web's `askSongs`): one page, the answer kept for the session as
    /// Search keeps its own. Asked once for a question - again after it failed, or (`again`) whatever it is. Its
    /// half is `.asking` only from here, past these guards, the request started at once.
    func askTheirs(_ words: String, query: String, again: Bool = false) {
        guard context?.online == true, let client = server?.client else { return }
        guard let ask = halves.askTheirs(words, query: query, again: again) else { return }
        askingTheirs?.cancel()
        askingTheirs = Task { [weak self] in
            do {
                let (found, _) = try await SearchModel.keptSongs(query, client)
                guard let self, self.current, self.halves.take(words, query: query, found, ask: ask) else { return }
                self.doors.closeSongs()
                self.keep()
            } catch {
                guard let self, self.current, self.halves.theirsFailed(ask, error) else { return }
                self.keep()
            }
        }
    }

    /// MusicBrainz's half called off and let go: the box holds too little to ask by, or nothing.
    private func dropTheirs() {
        askingTheirs?.cancel()
        songClock?.cancel()
        songClock = nil
        halves.dropTheirs()
    }

    // MARK: what is drawn

    /// The songs as drawn for the box as it stands (ArtistFind.Reading) - their laying kept for the words. (fix round)
    /// By the page as it is drawn (`page`), not as last paced: a page made afresh draws its first frame before its
    /// context is seen.
    func reading(index: OwnedIndex?, page now: Context) -> ArtistFind.Reading {
        let words = self.words
        let read = halves.read(words, mbid: now.mbid, yoursAsked: Self.asksYours(now), yoursLate: lateFor == words,
                               laid: laid, index: index, pressings: GroupPageModel.keptReleases)
        if read.laid != laid {
            laid = read.laid
            keep()
        }
        return read
    }

    /// The page's rows found for the words, laid out after what was drawn for them.
    func found(_ rows: [ArtistJoin.Row]) -> [ArtistJoin.Row] {
        let found = ArtistFind.found(rows, words: words, before: foundLaid)
        lay(found.laid)
        return found.rows
    }

    private func lay(_ laying: ArtistFind.Laying) {
        guard laying != foundLaid else { return }
        foundLaid = laying
        keep()
    }

    // MARK: kept

    /// The search written for the session as it changes - the box emptied, the artist's let go.
    private func keep() {
        guard current else { return }
        guard searching else {
            Self.session.keep(nil, for: page)
            return
        }
        Self.session.keep(ArtistFind.Kept(text: text, halves: halves, openSongs: doors.openSongs,
                                          openFolds: doors.openFolds, laid: laid, found: foundLaid), for: page)
    }
}
