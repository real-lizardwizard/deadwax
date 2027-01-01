"""
One artist page on the Mac (14 Dec) - notes/ios.md "One artist page on the Mac (14 Dec)";
~/Desktop/Code/deadwax-plans/mac-artist-page-start-note.md.

James: "what's going on with the artist pages on mac? sometimes it looks completely different and bad". The page for an
artist known only by MusicBrainz (`.mbArtist`) was the phone's MBArtistView in a readable column - and an artist he has
could land there too, from Info's Credits, Search, a Similar Artists tile or a pin with no Navidrome id. Step 1: on the
Mac `.mbArtist` looks the artist up in the library first (Core's ArtistOpen - its rules are ArtistOpenTests') and draws
their own page when it has them. What only the Swift views decide is read here: where `.mbArtist` goes on the Mac, the
wait, and the decision kept for the visit.

(27 Dec - notes/ios.md "The phone's page for an artist you have (27 Dec)") The phone does the same: the deciding is one
view both use (ArtistOpener), each drawing its own pages from what it says.

(31 Dec - notes/ios.md "The phone's one artist page (31 Dec)"; James: "Build it") And the phone draws an artist you don't
have as the Mac's step 2 does: ArtistView by their MusicBrainz id alone, with nothing of Play and Shuffle.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
MAC = APP / "Mac"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
ARTIST = MAC / "Artist" / "MacArtist.swift"
OPENER = APP / "Artist" / "ArtistOpener.swift"
ROUTES = APP / "Shared" / "Routes.swift"
PAGE_ROUTES = APP / "Shared" / "PageRoutes.swift"


def code(path: Path) -> str:
    """A Swift file with its // and /// comments blanked (none of the lines read here holds a // in a string)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def block(text: str, opening: int) -> str:
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[opening + 1:index]
    raise AssertionError("unbalanced braces")


def member(text: str, opening: str) -> str:
    assert text.count(opening) == 1, f"{opening} is declared {text.count(opening)} times"
    start = text.index(opening)
    return block(text, text.index("{", start + len(opening) - 1))


def flat(text: str) -> str:
    return " ".join(text.split())


# ------------------------------------------------------------------------------------------------ step 1

def test_the_macs_mbartist_is_macartists_looked_up_first():
    page = flat(member(code(ARTIST), "@ViewBuilder static func page(for page: Page) -> some View {"))
    assert "case .mbArtist(let artist): MacArtistOpen(route: artist)" in page
    routes = flat(code(MAC / "Frame" / "MacRoutes.swift"))
    assert "case .mbArtist(let artist): MacArtist.page(for: .mbArtist(artist))" in routes
    assert "mbArtist" not in code(MAC / "Search" / "MacSearch.swift"), "Search's area no longer draws it"


def test_it_decides_by_cores_rule_over_the_librarys_artists_and_owned_index():
    #? (27 Dec) MacArtistOpen's deciding, moved whole to ArtistOpener: the same lines, held there
    assert "ArtistOpener(route: route) { shown, waited in switch shown {" in flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    opener = flat(member(code(OPENER), "struct ArtistOpener<Page: View>: View {"))
    assert "ZStack { page(shown, waited) }" in opener
    assert ("ArtistOpen.page(artists.list, index: search.ownedIndex, mbid: route.mbid, name: route.name, "
            "online: reachability.online, waited: waited)") in opener
    rule = flat(member(code(CORE / "ArtistOpen.swift"), "public static func page("))
    assert "SearchAlbums.libraryArtist(artists ?? [], mbid: mbid, index: index, name: name)" in rule
    assert "guard (artists != nil && index != nil) || waited || !online else { return nil }" in rule


def test_their_own_page_when_the_library_has_them_and_nothing_while_it_waits():
    opener = flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    assert ("case .library(let artist)?: ArtistView(route: ArtistRoute(artist), desk: MacArtistPage.init(desk:), "
            "ownedWaited: waited) .id(artist.id)") in opener
    assert "case nil: MacPage { EmptyView() } content: { Color.clear }" in opener


def test_the_wait_is_ownedwaitms_and_asks_what_it_waits_for():
    task = flat(member(code(OPENER), ".task {"))
    assert "if reachability.online { Task { await artists.askIfOld(writes: writes) } }" in task
    assert "search.refreshOwned()" in task
    assert ("try? await Task.sleep(nanoseconds: UInt64(SearchPacing.ownedWaitMs) * 1_000_000) "
            "if !Task.isCancelled { waited = true }") in task


def test_decided_once_a_visit_and_again_each_time_it_is_shown():
    opener = flat(member(code(OPENER), "struct ArtistOpener<Page: View>: View {"))
    # read only while undecided: a list landing mid-visit never swaps the page under the pointer
    assert (".onChange(of: shown == nil ? now : nil, initial: true) { (_: ArtistOpen.Page?, now: ArtistOpen.Page?) "
            "-> Void in if shown == nil, let now { shown = now navigation.artistDrawn(now, for: route.mbid) } }") in opener
    #? (28 Dec) and each time navigation is told what was drawn, which redraws nothing (test_ios_artist_twice.py)
    assert ".onAppear { if let now { shown = now navigation.artistDrawn(now, for: route.mbid) } }" in opener
    assert opener.count("shown = ") == 2, "set by those two alone"


def test_there_is_one_artist_page():
    #? (31 Dec, ruling AP-8) The phone's page for an artist you don't have, held to its hash here until James asked for the
    #? fuller one, is gone: ArtistView is the only page of an artist, either device, and the two openers and the two
    #? devices' routes the only places it is made
    assert not (APP / "Search" / "MBArtistView.swift").exists()
    made = {path: code(path).count("ArtistView(route:") for path in APP.rglob("*.swift")}
    assert {path: count for path, count in made.items() if count} == {ARTIST: 3, OPENER: 2, ROUTES: 1}


def test_the_phone_looks_in_the_library_first_too():
    # (27 Dec) no door changed: every one still opens .mbArtist, and what that draws is decided as the page opens
    phone = flat(member(code(ROUTES), "func appRoutes() -> some View {"))
    assert "case .mbArtist(let artist): PhoneArtistOpen(route: artist).readableOnMac()" in phone
    opens = flat(member(code(OPENER), "struct PhoneArtistOpen: View {"))
    assert "ArtistOpener(route: route) { shown, waited in switch shown {" in opens
    assert ("case .library(let artist)?: ArtistView(route: ArtistRoute(artist), ownedWaited: waited) .id(artist.id) "
            #? (31 Dec) the artist page by their MusicBrainz id, the opener's wait spent - MBArtistView until then
            "case .theirs?: ArtistView(route: ArtistRoute(musicBrainz: route), ownedWaited: waited) .id(route.mbid) "
            ) in opens
    # (Q4-4) while it waits: the page's own ground under the bar and Back - no spinner, no name
    assert 'case nil: Color.clear .navigationTitle("") .navigationBarTitleDisplayMode(.inline) }' in opens


def test_one_view_decides_for_both():
    # a second copy would be a second rule: ArtistOpen is asked in ArtistOpener alone, and each device draws from it once
    asks = [path for path in sorted(APP.rglob("*.swift")) if "ArtistOpen.page(" in code(path)]
    assert asks == [OPENER], asks
    # (28 Dec) navigation asks it whether two ids are one artist, and never what to draw (test_ios_artist_twice.py)
    others = [path for path in sorted(APP.rglob("*.swift")) if "ArtistOpen." in code(path) and path != OPENER]
    assert others == [APP / "DeadwaxApp.swift", ROUTES], others
    assert not re.search(r"ArtistOpen\.(?!Asked\b|Page\b|same\()", "".join(code(path) for path in others))
    drawn = {path.name: code(path).count("ArtistOpener(") for path in APP.rglob("*.swift") if "ArtistOpener(" in code(path)}
    assert drawn == {"MacArtist.swift": 1, "ArtistOpener.swift": 1}
    assert "ownedWaitMs" not in code(ARTIST), "one wait, the opener's"


# ------------------------------------------------------------------------------------------------ step 2

VIEW = APP / "Artist" / "ArtistView.swift"
MODEL = APP / "Models" / "ArtistPageModel.swift"
PINS = APP / "Shared" / "PinControls.swift"
PAGE = MAC / "Artist" / "MacArtistPage.swift"
SIMILAR = APP / "Artist" / "SimilarArtistsScreen.swift"
TOP = APP / "Artist" / "TopSongsScreen.swift"
#? Every use of an artist page's `route.id` (and the Mac page's `desk.route`, the model's `model.route`) in the page,
#? its model, its pin, the Mac's page and Similar Artists' See All (which the Mac opens with the same route) - each the
#? device's own (a key, a kept answer, a choice), or Navidrome's only for a route of Navidrome's: for an artist known
#? only by MusicBrainz it is "mb:<mbid>", which must never reach Navidrome. A new use is a decision about that id: add it
#? here, saying which. (The review's fix round added the last two files and the `desk.route`/`model.route` forms.)
ROUTE_USE = re.compile(r"\broute\.id\b|\bdesk\.route\b|\bmodel\.route\b")
ROUTE_ID_USES = {
    VIEW: [
        # the session's keys and the visit's choice: the device's own
        'private var taskKey: String { "\\(server.person)|\\(route.id)" }',
        "private var mbid: String? { said ?? artists.chosen[route.id]?.mbid }",
        "private var byChoice: Bool { said == nil && artists.chosen[route.id] != nil }",
        "let kept = artists.keptLastfm(route.id)",
        "page: route.id, mbid: mbid))",
        "artists.choose(route.id, match)",
        "artists.forget(route.id)",
        # (31 Dec) both inits, the Mac's and the phone's
        "_find = State(initialValue: ArtistFindModel(page: session ?? ArtistFind.Session.page(navidrome: route.id)))",
        "_find = State(initialValue: ArtistFindModel(page: session ?? ArtistFind.Session.page(navidrome: route.id)))",
        # an album of yours' artist line - Navidrome's id, so never theirs (they have no albums of yours anyway)
        "if album.artistId == nil, route.musicBrainz == nil { album.artistId = route.id }",
        # deadwax's description (it asks Navidrome by it) and the search's library id: Navidrome's routes alone
        'navidromeId: route.musicBrainz == nil ? route.id : "", mbid: mbid,',
        "return ArtistFindModel.Context(mbid: mbid, libraryId: route.musicBrainz == nil ? route.id : found?.id,",
    ],
    MODEL: [
        "if answer == nil, let kept = artists.keptArtist(route.id) { answer = kept }",
        # Navidrome's artist: after load's guard (asserted below)
        "let found = try await client.artist(id: route.id)",
        "artists.forget(route.id)",
        "if gone { artists.forget(route.id) }",
        #? (1 Jan, L5) kept as drawn, so the page knows it drew them
        "let here = ArtistOffline.albums(answer: nil, artistId: route.id, downloaded: downloaded)",
        "let kept = artists.keptLastfm(route.id)",
        "let id = route.id",
    ],
    PINS: ["return .artist(mbid: mbid, navidromeId: route.musicBrainz == nil ? route.id : nil, name: model.name,"],
    # the Pin, its route handed to PinTarget.artistPage (above)
    PAGE: ["private var pinTarget: PinTarget? { PinTarget.artistPage(desk.model, route: desk.route, mbid: desk.mbid) }"],
    # its own keys, the artist page showing under it, the visit's choice, the tiles' own artist dropped: the device's own
    SIMILAR: [
        'private var taskKey: String { "\\(server.person)|\\(route.id)|similar-artists" }',
        "private var model: ArtistPageModel { artists.page(route.id) ?? own }",
        "private var alone: Bool { artists.page(route.id) == nil }",
        "model.mbid(index: search.ownedIndex, version: search.ownedVersion) ?? artists.chosen[route.id]?.mbid",
        "page: route.id, mbid: mbid) : []",
    ],
    # (31 Dec) See All on the phone, opened with the same route: the same keys as Similar Artists' own
    TOP: [
        'private var taskKey: String { "\\(server.person)|\\(route.id)|top-songs" }',
        "private var model: ArtistPageModel { artists.page(route.id) ?? own }",
        "private var alone: Bool { artists.page(route.id) == nil }",
        "model.mbid(index: search.ownedIndex, version: search.ownedVersion) ?? artists.chosen[route.id]?.mbid",
    ],
}
#? (The review's fix round) The route's `preview` is `Artist(id: "mb:<mbid>", name:)` for them: only its name and cover
#? are read, never its id. Every use in the same files; a new one is a decision, as above.
PREVIEW_USES = {
    VIEW: ["let who = ArtistManage.Who(mbid: mbid, name: model.answer?.name ?? current ?? route.preview?.name,"],
    MODEL: ['var name: String { answer?.name ?? route.preview?.name ?? "" }',
            "var coverArt: String? { answer.map(\\.coverArt) ?? route.preview?.coverArt }"],
    PINS: [], PAGE: [], SIMILAR: [], TOP: [], ARTIST: [], OPENER: [],
}


def test_an_artist_you_dont_have_is_the_macs_artist_page_too():
    opener = flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    theirs = ("case .theirs?: ArtistView(route: ArtistRoute(musicBrainz: route), desk: MacArtistPage.init(desk:), "
              "ownedWaited: waited)")
    assert theirs in opener


def test_the_musicbrainz_route_is_the_two_openers_alone():
    route = flat(member(code(PAGE_ROUTES), "struct ArtistRoute: Hashable {"))
    assert "init(id: String, preview: Artist? = nil) { self.id = id self.preview = preview musicBrainz = nil }" in route
    assert ('init(musicBrainz route: MBArtistRoute) { id = "mb:\\(route.mbid)" preview = Artist(id: id, name: '
            "route.name) musicBrainz = route.mbid }") in route
    #? (31 Dec) the phone's opener makes one too - and nobody else, a door least of all: whether the library has them is
    #? decided before one is made
    made = {path: code(path).count("ArtistRoute(musicBrainz:") for path in APP.rglob("*.swift")}
    assert {path: count for path, count in made.items() if count} == {ARTIST: 1, OPENER: 1}


def test_its_mb_id_never_reaches_navidrome():
    load = flat(member(code(MODEL), "func load(key: String,"))
    assert load.startswith("guard route.musicBrainz == nil else { return }"), "before anything is asked"
    assert code(MODEL).count("client.artist(") == 1
    for path, expected in ROUTE_ID_USES.items():
        uses = [line.strip() for line in code(path).splitlines() if ROUTE_USE.search(line)]
        assert sorted(uses) == sorted(expected), f"{path.name}: {sorted(set(uses) ^ set(expected))}"
    for path, expected in PREVIEW_USES.items():
        uses = [line.strip() for line in code(path).splitlines() if re.search(r"\bpreview\b", line)]
        assert sorted(uses) == sorted(expected), f"{path.name}: {sorted(set(uses) ^ set(expected))}"


def test_similar_artists_asks_lastfm_for_them_at_once():
    # (The review's fix round) See All's own page, with no artist page under it (a kept stack): Last.fm asked by
    # `answered` - at once for them, as before for the library's (their answer in hand) - never left spinning
    similar = code(SIMILAR)
    assert flat(member(similar, "private var ownAsk: LastfmPage.Ask? {")) == (
        "guard own.answered else { return nil } return LastfmPage.Ask(mbid: mbid, name: own.name)")
    assert "|\\(own.answered)|" in similar and "inHand: own.answered," in similar
    assert not re.search(r"\bown\.answer\b(?!ed)", similar), "every gate on their answer is `answered`"


def test_top_songs_asks_lastfm_for_them_at_once_too():
    # (31 Dec) the phone's See All for them, with no artist page under it: asked by `answered`, as Similar Artists' is -
    # it went by Navidrome's answer, which they never have, and would have spun for good
    top = code(TOP)
    assert flat(member(top, "private var ownAsk: LastfmPage.Ask? {")) == (
        "guard own.answered else { return nil } return LastfmPage.Ask(mbid: mbid, name: own.name)")
    assert "|\\(own.answered)|" in top and "inHand: own.answered," in top
    assert not re.search(r"\bown\.answer\b(?!ed)", top), "every gate on their answer is `answered`"


def test_the_phone_draws_no_play_and_their_own_words_out_of_reach():
    # (31 Dec, AP-2, AP-3) Play, Shuffle, their line and Try Again are `plays`, drawn once and never for them - no other
    # call of it, so no room held for it either; the state that stands in for the page says their page's words, the Mac's
    view = flat(code(VIEW))
    assert view.count("plays(rows: mine") == 1
    assert ("if whole && !finding && route.musicBrainz == nil { plays(rows: mine, online: online, personal: personal) }"
            in view)
    assert ("if model.answer == nil && !online && mine.isEmpty { "
            "ShelfNote(route.musicBrainz == nil ? DownloadWords.onlyDownloadedPlay : MBArtistPage.offline) }") in view
    # with no Play under the top, the box 16 below it: 8 of the top's, 8 of its own
    hero = flat(member(code(VIEW), "private func phoneHero(_ managing: ArtistManaged, lastfm: LastfmPage.Shown, "
                                   "factsRoom: Bool) -> some View {"))
    assert ".padding(.bottom, route.musicBrainz == nil ? 0 : ArtistDrawn.phoneHeroBelow)" in hero
    assert "static let phoneHeroBelow: CGFloat = 8" in view
    box = flat(member(code(VIEW), "private func findBox(online: Bool, personal: Bool) -> some View {"))
    assert box.startswith("ArtistFindBox(find: find, name: model.name, focused: $findFocused) .padding(.vertical, 8)")


def test_a_page_opened_out_of_reach_asks_whose_their_albums_are_and_its_search_finds_your_songs():
    # (the review, 31 Dec) opened out of reach, /library/owned was never asked, and without it no row has Get: asked as
    # deadwax comes back. And an artist the library turns out to have, the page already decided: their songs of yours are
    # looked through by their id there. Both devices': the phone's alone for a build (AP-9), the Mac's too since (MA-1)
    view = flat(code(VIEW))
    assert ("private func reload() { if reachability.online, search.ownedIndex == nil { askOwned() ownedWaited = false "
            "ownedWaits += 1 } ") in view
    #? (1 Jan, L5) the albums drawn out of reach kept through it
    assert (".onChange(of: reachability.online) { _, online in guard online else { return } model.back() reload() }") in view
    # looked for once for a list, the folders and a name: it reads every folder the library has, and the page is drawn
    # again with each key typed (Core's Kept, as the Mac's orders are kept)
    assert ("let asked = ArtistLookedFor(mbid: route.musicBrainz, list: artists.serial, owned: search.ownedVersion, "
            "name: model.name) "
            "let found = route.musicBrainz == nil ? nil : looked.value(asked) { "
            "SearchAlbums.libraryArtist(artists.list ?? [], mbid: route.musicBrainz, index: search.ownedIndex, "
            "name: model.name) } return ArtistFindModel.Context("
            "mbid: mbid, libraryId: route.musicBrainz == nil ? route.id : found?.id,") in view
    assert "@State private var looked = MacListOrders.Kept<ArtistLookedFor, Artist?>()" in view
    assert "ArtistLookedFor: Equatable { let mbid: String?, list: Int, owned: Int, name: String }" in view
    assert view.count("SearchAlbums.libraryArtist(") == 1


def test_pin_is_in_the_phones_bar_for_them_and_nothing_else_of_the_menu():
    # (31 Dec, AP-4) the glyph, and the ••• only with something in it: Pin, and Which artist is this? never (managing()
    # allows them nothing) - pinned by their MusicBrainz id alone (PinTarget.artistPage, below)
    view = flat(code(VIEW))
    assert ("if offered.who || pinTarget != nil { ToolbarItem(placement: .topBarTrailing) { toolsMenu(offered) } } "
            "ToolbarItem(placement: .topBarTrailing) { PinBarGlyph(target: pinTarget) }") in view
    menu = flat(member(code(VIEW), "private func toolsMenu(_ offered: ArtistManage.Offered) -> some View {"))
    assert menu.startswith("Menu { if let pinTarget { PinMenuItem(target: pinTarget) } if offered.who { ")


def test_the_wait_is_not_spent_twice():
    # (The review's fix round) the page MacArtistOpen draws after waiting for /library/owned starts with that wait spent
    view = code(VIEW)
    mac = flat(member(view, "init(route: ArtistRoute, desk: @escaping (ArtistDesk) -> Desk, ownedWaited: Bool = false) {"))
    assert mac.startswith("self.route = route self.desk = desk _ownedWaited = State(initialValue: ownedWaited)")
    #? (27 Dec) the phone's init takes it too, false for every route but one its opener waited for
    phone = flat(member(view, "init(route: ArtistRoute, ownedWaited: Bool = false) {"))
    assert phone.startswith("self.route = route desk = nil _ownedWaited = State(initialValue: ownedWaited)")
    assert view.count("_ownedWaited = State(") == 2
    opener = flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    assert opener.count("desk: MacArtistPage.init(desk:), ownedWaited: waited)") == 2


def test_about_lastfm_and_the_search_go_by_their_musicbrainz_id():
    model = code(MODEL)
    assert "var answered: Bool { answer != nil || route.musicBrainz != nil }" in model
    assert flat(member(model, "func mbid(index: OwnedIndex?, version: Int) -> String? {")).startswith(
        "if let known = route.musicBrainz { return known }")
    assert "let library = online && !answered ? nil" in model, "Top Songs meets no albums: every row theirs"
    view = flat(code(VIEW))
    assert ("private var lastfmAsk: LastfmPage.Ask? { if route.musicBrainz != nil { return LastfmPage.Ask(mbid: mbid, "
            "name: model.name) }") in view
    assert "inHand: model.answered, state: server.access.lastfm," in view
    assert ('AboutBlock.artist(answered: model.answered, gone: model.gone, '
            'navidromeId: route.musicBrainz == nil ? route.id : "",') in view
    assert "settled: model.answered || model.failure != nil || !reachability.online)" in view
    assert "let known = model.answered || model.failure != nil" in view
    # the box's session is by their MusicBrainz id
    assert ("let session = route.musicBrainz.map { (mbid: String) -> String in ArtistFind.Session.page(mbid: mbid) }"
            in view)


def test_the_library_only_parts_are_not_drawn_for_them_and_pin_is():
    view = code(VIEW)
    assert flat(member(view, "private func managing() -> ArtistManaged {")).startswith(
        "guard route.musicBrainz == nil else { return ArtistManaged(may: Managing.artistManaging([])) }")
    assert flat(member(view, "private func playsLine(online: Bool, personal: Bool) -> String {")).startswith(
        'if route.musicBrainz != nil { return "" }')
    # Your most played: none while their answer isn't in hand - never, for them
    assert "guard !(online && model.answer == nil)," in flat(member(view, "private func mostPlayed("))
    assert "model: model, route: route, library: route.musicBrainz == nil," in flat(view)
    tools = flat(member(code(PAGE), "@ViewBuilder private func tools(_ fit: Fit) -> some View {"))
    assert tools.startswith("HStack(spacing: 6) { if desk.library { Button(action: desk.play) {")
    shuffle = ("Button(ShuffleWords.shuffle.titled, action: desk.shuffle) .buttonStyle(DWButtonStyle()) "
               ".disabled(!desk.playable) }")
    assert shuffle in tools, "Shuffle the last inside desk.library's"
    assert len(re.findall(r"desk\.play\b", tools)) == 1 and tools.count("desk.shuffle") == 1
    assert "if let theirs = desk.theirs, fit != .tight { if desk.library { MacGroove() }" in tools
    assert tools.count("MacGroove()") == 1
    # Pin: drawn whatever desk.library says, pinning them by their MusicBrainz id alone
    full = tools[tools.index("case .full:"):tools.index("case .folded, .tight:")]
    assert "MacPinButton(target: pinTarget)" in full and "desk.library" not in full
    pin = flat(member(code(PINS), "static func artistPage(_ model: ArtistPageModel, route: ArtistRoute, mbid: String?)"))
    assert "navidromeId: route.musicBrainz == nil ? route.id : nil" in pin
    page = flat(member(code(PAGE), "@ViewBuilder private var page: some View {"))
    assert "case .outOfReach: quiet(desk.library ? DownloadWords.onlyDownloadedPlay : MBArtistPage.offline)" in page
