import DeadwaxCore
import Foundation
import Observation

/// A MusicBrainz artist's page's answers (Phase 5, slice 3 - question 9; the web's ArtistPage.tsx for an artist known
/// by MusicBrainz, its `browse` and its facts): who they are (`/search_musicbrainz/artist`, the line under the name) and
/// their albums (`/search_musicbrainz/discography`, `types=album`, the studio ones alone with Studio only - on unless
/// turned off, for each artist), asked as the page opens. (A2 - notes/ios.md "Singles & EPs on the artist page (A2)")
/// And, with the Singles & EPs switch on - off for every artist to begin with - their singles and EPs, a second browse
/// (`types=single,ep`) of its own: its own question (`<mbid>|<studio only>|single,ep`), its own latest-only ask, its own
/// cut at 500 and its own trouble (MBArtistPage.List), so an older deadwax refusing it never takes the albums. Turned
/// off, nothing is asked and nothing forgotten; on again, the session's answer is drawn at once.
///
/// The session keeps each answer for `MBArtistPage.kept` artists (MBArtistPage.Session), so Back to the page draws it at
/// once and asks nothing; a re-browse (Studio only toggled, Try again) keeps the last answer on screen until the new one
/// lands - and a failure keeps it only when it answered the same question. A list MusicBrainz broke off part way
/// (`problem`) is its trouble, never their albums. While deadwax can't be reached nothing is asked; the page asks once
/// it is back.
///
/// A row (`MBArtistPage.Row`) held with releases the library holds asks the id bridge for Navidrome's album (the row
/// busy), else - or Navidrome not having it - opens the album you don't have; its answer opens only on the page it was
/// tapped on (`standDown()` lets it go).
@MainActor
@Observable
final class MBArtistModel {
    /// Why a list isn't drawn: MusicBrainz away or a list broken off (`MBArtistPage.away`, `singlesAway`), or another
    /// failure (its words, through ErrorWords).
    typealias Trouble = MBArtistPage.List.Trouble

    /// One answer of a list, as the session keeps it.
    typealias Albums = MBArtistPage.Answer

    let route: MBArtistRoute

    /// Who they are - nil until it comes, and left nil when it fails (the line under the name left out).
    private(set) var facts: MBArtistFacts?
    /// Their albums, and (A2) their singles and EPs: each list its own answer, ask and trouble.
    private(set) var albumList = MBArtistPage.List()
    private(set) var singleList = MBArtistPage.List()
    /// Studio only - on unless turned off on this artist's page.
    private(set) var studioOnly: Bool
    /// (A2) Singles & EPs - off for every artist to begin with, then as this artist's page left it this session.
    private(set) var singlesOn: Bool
    /// The row asking the id bridge (its key) - nil when none is.
    private(set) var opening: String?
    /// (A4a) The artist's own search's two lists - every album, and every single and EP, Studio Only off whatever the
    /// page's switches say (the web's `wide`, `wideMore`) - each under its own question in the session, as the page's
    /// own are: one the page holds already is the same answer.
    private(set) var everyAlbum = MBArtistPage.List()
    private(set) var everySingle = MBArtistPage.List()

    /// The session's: who each artist is, each list's answer by its question, and the two switches as each page left
    /// them - `MBArtistPage.kept` artists.
    private static var session = MBArtistPage.Session()

    @ObservationIgnored private var factsAsks = 0
    @ObservationIgnored private var bridging: Task<Void, Never>?

    init(route: MBArtistRoute) {
        self.route = route
        let mbid = route.mbid
        studioOnly = Self.session.studioOnly(mbid)
        singlesOn = Self.session.singlesOn(mbid)
        facts = Self.session.facts[mbid]
        let key = MBArtistPage.key(mbid, studio: studioOnly)
        if let held = Self.session.answers[key] { albumList.kept(held, key: key) }
        // the switch left on: their singles and EPs drawn on the first frame too, when the session has them
        let more = MBArtistPage.key(mbid, studio: studioOnly, kinds: .singles)
        if singlesOn, let held = Self.session.answers[more] { singleList.kept(held, key: more) }
    }

    /// The question their albums answer now.
    var key: String { MBArtistPage.key(route.mbid, studio: studioOnly) }

    /// Their albums as drawn (busy while another question is asked), for the question asked now, being asked, and their
    /// trouble.
    var albums: Albums? { albumList.answer }
    var shown: Albums? { albumList.shown(key) }
    var asking: Bool { albumList.asking }
    var trouble: Trouble? { albumList.trouble }

    /// (A2) The question their singles and EPs answer now - Studio only in it, as the web keys it.
    var singlesKey: String { MBArtistPage.key(route.mbid, studio: studioOnly, kinds: .singles) }

    /// (A2) Their singles and EPs mixed into the list: the switch on, the last answer (kept on screen while Studio only
    /// is asked again, as the albums are) - nil with it off.
    var singles: [ReleaseGroup]? { singlesOn ? singleList.answer?.groups : nil }

    /// (A2) What their singles and EPs' browse says for the question asked now (the web's `moreState`) - idle with the
    /// switch off.
    var singlesState: MBArtistPage.List.State { singlesOn ? singleList.state(singlesKey) : .idle }
    var singlesTrouble: Trouble? { singlesState == .failed ? singleList.trouble : nil }
    var singlesShown: Albums? { singlesOn ? singleList.shown(singlesKey) : nil }

    /// The page's task, deadwax back: who they are, their albums - and their singles and EPs, the switch on - the
    /// session's at once, else asked.
    func load(client: DeadwaxClient?, online: Bool) async {
        async let who: Void = loadFacts(client: client, online: online)
        async let theirs: Void = browse(client: client, online: online)
        async let more: Void = browseSingles(client: client, online: online)
        _ = await (who, theirs, more)
    }

    /// Who they are: kept, else asked - a failure leaves the line out, quietly (About, where the web says so, is
    /// Phase 7's). (Phase 8, slice 5) Also an artist page's, for its artist tools: their name now, which Move albums
    /// and Artist images' folder go by (ArtistPageModel.theirFacts).
    func loadFacts(client: DeadwaxClient?, online: Bool) async {
        let mbid = route.mbid
        if let held = Self.session.facts[mbid] {
            facts = held
            return
        }
        guard MBID.isOne(mbid), online, let client else { return }
        factsAsks += 1
        let asked = factsAsks
        guard let found = try? await client.artistFacts(mbid: mbid), asked == factsAsks else { return }
        Self.session.keep(facts: found, for: mbid)
        facts = found
    }

    /// Their albums (the web's `browse`): the session's when it has them (unless `again`, Try again), else asked.
    func browse(client: DeadwaxClient?, online: Bool, again: Bool = false) async {
        await ask(.albums, client: client, online: online, again: again)
    }

    /// (A2) Their singles and EPs (`browseMore`), only with the switch on: the session's when it has them (unless
    /// `again` - their own Try again, which asks them alone), else asked.
    func browseSingles(client: DeadwaxClient?, online: Bool, again: Bool = false) async {
        guard singlesOn else { return }
        await ask(.singles, client: client, online: online, again: again)
    }

    /// One of the two lists (the web's `ask`), its question as the page stands - Studio only in it.
    private func ask(_ kinds: MBArtistPage.Kinds, client: DeadwaxClient?, online: Bool, again: Bool) async {
        let mbid = route.mbid
        let studio = studioOnly
        let key = MBArtistPage.key(mbid, studio: studio, kinds: kinds)
        if !again, drawKept(kinds) { return }
        guard MBID.isOne(mbid) else {
            // no MusicBrainz id to ask by: nothing of theirs to list
            change(kinds) { (list: inout MBArtistPage.List) -> Void in list.none(key: key) }
            return
        }
        guard online, let client else { return }
        var asked = 0
        change(kinds) { (list: inout MBArtistPage.List) -> Void in asked = list.begin(key) }
        do {
            let found = try await client.discography(mbid: mbid, studioOnly: studio, kinds: kinds)
            var answer: Albums?
            change(kinds) { (list: inout MBArtistPage.List) -> Void in answer = list.answered(asked, found, key: key) }
            if let answer { Self.session.keep(answer, key: key, for: mbid) }
        } catch {
            change(kinds) { (list: inout MBArtistPage.List) -> Void in list.failed(asked, error, key: key) }
        }
    }

    /// The session's answer to a list's question as the page stands, drawn at once - false when it has none.
    private func drawKept(_ kinds: MBArtistPage.Kinds) -> Bool {
        let key = MBArtistPage.key(route.mbid, studio: studioOnly, kinds: kinds)
        guard let held = Self.session.answers[key] else { return false }
        change(kinds) { (list: inout MBArtistPage.List) -> Void in list.kept(held, key: key) }
        return true
    }

    private func change(_ kinds: MBArtistPage.Kinds, _ edit: (inout MBArtistPage.List) -> Void) {
        switch kinds {
        case .albums: edit(&albumList)
        case .singles: edit(&singleList)
        }
    }

    /// Studio only turned on or off: kept for this artist, and their albums - and their singles and EPs, the switch on
    /// - asked again under the new question, or the session's answer to it drawn at once (the last answer drawn
    /// meanwhile, never as the new question's).
    func toggleStudio(client: DeadwaxClient?, online: Bool) {
        studioOnly.toggle()
        Self.session.keep(studio: studioOnly, for: route.mbid)
        if !drawKept(.albums) { Task { await browse(client: client, online: online) } }
        if singlesOn, !drawKept(.singles) { Task { await browseSingles(client: client, online: online) } }
    }

    /// (A2) Singles & EPs turned on or off, kept for this artist this session. On: their singles and EPs asked once -
    /// or the answer in hand drawn at once. Off: they leave the list, an ask out let go, the answer kept for on again.
    func toggleSingles(client: DeadwaxClient?, online: Bool) {
        singlesOn.toggle()
        Self.session.keep(singles: singlesOn, for: route.mbid)
        guard singlesOn else {
            singleList.letGo()
            return
        }
        if !drawKept(.singles) { Task { await browseSingles(client: client, online: online) } }
    }

    // MARK: the artist's own search (A4a)

    /// The question each of the search's lists answers.
    func everyKey(_ kinds: MBArtistPage.Kinds) -> String { MBArtistPage.key(route.mbid, studio: false, kinds: kinds) }

    /// Their every album, or single and EP, for the search: the answer to its question - the session's from the first
    /// frame (the page's own, Studio Only off, is the same answer) - nil while it isn't in hand.
    func every(_ kinds: MBArtistPage.Kinds) -> Albums? {
        let key = everyKey(kinds)
        return (kinds == .albums ? everyAlbum : everySingle).shown(key) ?? Self.session.answers[key]
    }

    /// A list of theirs the search couldn't have - read only for this artist's question.
    func everyTrouble(_ kinds: MBArtistPage.Kinds) -> Trouble? {
        let list = kinds == .albums ? everyAlbum : everySingle
        guard every(kinds) == nil, list.state(everyKey(kinds)) == .failed else { return nil }
        return list.trouble
    }

    /// Both lists answered, or failed (the web's `wideSettled`).
    var everySettled: Bool {
        MBArtistPage.Kinds.allCases.allSatisfy { (kinds: MBArtistPage.Kinds) -> Bool in
            every(kinds) != nil || everyTrouble(kinds) != nil
        }
    }

    /// The search's first words (the web's `browseWide`, `browseWideMore`): both lists - the session's at once, else
    /// asked, once - never let go as the box empties. `again`: a failed one asked again (the albums' Try again).
    func searchEvery(client: DeadwaxClient?, online: Bool, again: Bool = false) {
        for kinds in MBArtistPage.Kinds.allCases where every(kinds) == nil {
            let key = everyKey(kinds)
            let state = (kinds == .albums ? everyAlbum : everySingle).state(key)
            guard state == .idle || (again && state == .failed) else { continue }
            Task { await askEvery(kinds, key: key, client: client, online: online) }
        }
    }

    private func askEvery(_ kinds: MBArtistPage.Kinds, key: String, client: DeadwaxClient?, online: Bool) async {
        let mbid = route.mbid
        guard MBID.isOne(mbid) else {
            changeEvery(kinds) { (list: inout MBArtistPage.List) -> Void in list.none(key: key) }
            return
        }
        guard online, let client else { return }
        var asked = 0
        changeEvery(kinds) { (list: inout MBArtistPage.List) -> Void in asked = list.begin(key) }
        do {
            let found = try await client.discography(mbid: mbid, studioOnly: false, kinds: kinds)
            var answer: Albums?
            changeEvery(kinds) { (list: inout MBArtistPage.List) -> Void in answer = list.answered(asked, found, key: key) }
            if let answer { Self.session.keep(answer, key: key, for: mbid) }
        } catch {
            changeEvery(kinds) { (list: inout MBArtistPage.List) -> Void in list.failed(asked, error, key: key) }
        }
    }

    private func changeEvery(_ kinds: MBArtistPage.Kinds, _ edit: (inout MBArtistPage.List) -> Void) {
        if kinds == .albums { edit(&everyAlbum) } else { edit(&everySingle) }
    }

    // MARK: a row's tap

    /// A row (`openRow`): held, with releases the library holds, Navidrome's album for one of them from the id bridge
    /// (the row busy) - else, or Navidrome not having it or not answering, the album you don't have. The answer opens
    /// only on the page it was tapped on: the same tab, its pages as they were, Now Playing not over it.
    func open(_ row: MBArtistPage.Row, client: DeadwaxClient?, online: Bool, navigation: AppNavigation) {
        bridging?.cancel()
        guard MBArtistPage.asksBridge(row), online, let client else {
            opening = nil
            navigation.open(.group(GroupRoute(row.group)))
            return
        }
        opening = row.key
        let tab = navigation.tab
        let pages = navigation.shownStack
        let name = route.name
        bridging = Task { [weak self] in
            let found = try? await client.navidromeAlbum(releases: row.releases)
            guard !Task.isCancelled, let self, self.opening == row.key else { return }
            self.opening = nil
            guard navigation.tab == tab, navigation.shownStack == pages, !navigation.nowPlayingShown else { return }
            if let id = found {
                navigation.open(.album(AlbumRoute(id: id, name: row.title, artist: name.isEmpty ? nil : name)))
            } else {
                navigation.open(.group(GroupRoute(row.group)))
            }
        }
    }

    /// The page stopped showing (another tab, a page pushed over it, Now Playing): a row's ask let go.
    func standDown() {
        bridging?.cancel()
        bridging = nil
        opening = nil
    }
}
