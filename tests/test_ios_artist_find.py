"""
The artist's own search, on the iPhone (A4a) - notes/ios.md "The artist's own search, A4a (9 Dec)";
~/Desktop/Code/deadwax-plans/artist-search-singles.md "The apps' halves, as drawn (9 Dec)" (James: "Looks good", build as
drawn) and artist-apps-build.md's A4 with App Design's rulings at its start.

What is found, in what order and under which words is DeadwaxCore's (ArtistFind, ArtistFindWords), held to the web's
lib/artistPage.ts and lib/searchQuery.ts by artist-vectors.json's `find`; each half's latest-only asks, the reading, the
feet and the session are ArtistFindTests'. What only the app decides is read here from the Swift source: the song doors
moved out of SearchModel with Search as it was, a song of yours playing in the tap, the phone's top folding away, the
pacing, the session's key, the Mac's artist page untouched and MusicBrainz's artist page's box on both devices.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
DOORS = APP / "Models" / "SongDoors.swift"
SEARCH_MODEL = APP / "Models" / "SearchModel.swift"
SCREEN = APP / "Search" / "SearchScreen.swift"
FIND = APP / "Models" / "ArtistFindModel.swift"
PARTS = APP / "Artist" / "ArtistFindParts.swift"
VIEW = APP / "Artist" / "ArtistView.swift"
MB_VIEW = APP / "Search" / "MBArtistView.swift"
MB_MODEL = APP / "Models" / "MBArtistModel.swift"
MAC = APP / "Mac" / "Artist" / "MacArtistPage.swift"
EXPORTER = IOS / "scripts" / "export-artist-vectors.cjs"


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


# ------------------------------------------------------------------------------------------------ the song doors


def test_the_song_doors_moved_out_of_search_whole_and_search_holds_one():
    doors = flat(code(DOORS))
    search = flat(code(SEARCH_MODEL))
    # what moved: the busy row, the songs and folds open, the two openings, Search's prefetch's asking, standing down
    for part in ("private(set) var opening: String?", "private(set) var openSongs: Set<String> = []",
                 "private(set) var openFolds: Set<String> = []", "private func openGroup(_ page: GroupRoute, get: Bool) {",
                 "func openSongAlbum(_ song: FoundSong, _ album: SongAlbum, get: Bool = false) {",
                 "func toggleSong(_ key: String) {", "func toggleFold(_ key: String) {",
                 "static func songAlbumKey(_ song: FoundSong, _ album: SongAlbum) -> String"):
        assert part in doors, part
        assert part not in search, part
    # Search's own row's open and its standing down, handed on whole
    assert "func open(_ group: ReleaseGroup, get: Bool = false) { doors.open(group, get: get) }" in search
    assert "func standDown() { doors.standDown() }" in search
    for gone in ("askingHeld", "prefetching", "openSongs", "openFolds", "opening"):
        assert gone not in search, gone
    # Search holds one, on its own stack as before, and hands it its state's albums, index and evidence
    assert "let doors: SongDoors" in search
    init = flat(member(code(SEARCH_MODEL), "init(server: ServerModel, library: LibraryModel, artists: ArtistsModel,"))
    assert ("doors = SongDoors { (navigation: AppNavigation) -> [AppRoute] in navigation.search } "
            "doors.bind(server: server, reachability: reachability, navigation: navigation) "
            "doors.readyIn = { [weak self] in self?.state.ready ?? [:] } "
            "doors.indexIn = { [weak self] in self?.ownedIndex } "
            "doors.evidenceIn = { [weak self] in self?.evidence ?? .none }") in init
    # each of Search's moments as it was: new words stand the bridge down, songs landing close them, the box emptied
    # and a new person let everything go - a new person alone moving the doors' epoch
    assert "settlingMusicBrainz?.cancel() doors.standDown()" in flat(member(code(SEARCH_MODEL), "func type(_ typed: String) {"))
    assert search.count("doors.closeSongs()") == 2
    assert "doors.letGo()" in flat(member(code(SEARCH_MODEL), "func letGo() {"))
    assert flat(member(code(SEARCH_MODEL), "func reset() {")).startswith("epoch += 1 doors.letGo(person: true) letGo()")
    assert "if person { epoch += 1 }" in doors and doors.count("epoch += 1") == 1
    # Search's albums prefetched land in its state, beside the ask they came with, as before
    prefetch = flat(member(code(SEARCH_MODEL), "private func prefetch(_ ids: [String], library token: Int? = nil, kind kindToken: Int? = nil) {"))
    assert ("doors.prefetch(ids) { [weak self] (album: Album) -> Void in guard let self, epoch == self.epoch else { return } "
            "self.state.albumReady(album, library: token, kind: kindToken) }") in prefetch
    # an answer opens only on the list it was tapped on: the same tab, its pages as they were, Now Playing not over it
    assert doors.count("guard navigation.tab == tab, self.stack(navigation) == pages, !navigation.nowPlayingShown "
                       "else { return }") == 2


def test_searchs_rows_read_the_doors_from_the_environment_never_the_root():
    screen = flat(code(SCREEN))
    for name in ("struct SearchRowView: View {", "private struct SongDisclosure: View {", "private struct SongAlbumRow: View {"):
        assert "@Environment(SongDoors.self) private var doors" in flat(member(code(SCREEN), name)), name
    assert "search.opening" not in screen and "search.openSongs" not in screen and "search.toggle" not in screen
    assert "search.openSongAlbum" not in screen and "search.state.ready" not in screen
    # handed Search's own where its list is drawn - not the app's root, so no Mac sheet needs it (Presenting.swift)
    content = flat(member(code(SCREEN), "struct SearchContent: View {"))
    assert content.startswith("@Environment(SearchModel.self) private var search @Environment(Reachability.self) "
                              "private var reachability var body: some View { content .environment(search.doors) }")
    # (A4b, moved by intent) and the Mac's songs table hands Search's rows the find's doors where it draws them, as the
    # phone's ArtistFindSongs does
    for path in APP.rglob("*.swift"):
        if path.name not in ("SearchScreen.swift", "ArtistFindParts.swift", "MacArtistFind.swift"):
            assert ".environment(search.doors)" not in code(path) and ".environment(find.doors)" not in code(path), path


def test_a_song_of_yours_plays_in_the_tap_from_the_albums_its_doors_hold():
    screen = code(SCREEN)
    album = flat(member(screen, "private func album(of song: Song) -> Album? {"))
    assert "if let ready = doors.ready[id] { return ready }" in album
    tapped = flat(member(screen, "private func tapped(_ song: Song) {"))
    assert tapped == ("if let plays = playable(song) { player.play(songs: plays.songs, album: plays.album, at: plays.at, picked: true) } "
                      "else { openAlbum(of: song) }")
    assert "await" not in tapped and "Task" not in tapped
    # the search's own songs are Search's own rows, through the find's doors - whose albums its songs prefetch
    parts = flat(code(PARTS))
    assert "ForEach(reading.rows) { (row: SearchRow) in SearchRowView(row: row, marks: marks, top: false) }" in parts
    assert ".padding(.top, 16) .environment(find.doors)" in parts
    find = flat(code(FIND))
    assert "self.doors.prefetch(SearchPacing.albumsToPrefetch(songs).filter { self.doors.ready[$0] == nil })" in find
    assert "var ready: [String: Album] { readyIn?() ?? own }" in flat(code(DOORS))


# ------------------------------------------------------------------------------------------------ the find


def test_the_find_paces_as_search_and_takes_searchs_kept_answers():
    find = flat(code(FIND))
    assert "after(SearchReading.librarySettleMs) { (model: ArtistFindModel) -> Void in model.askYours(words) }" in find
    assert "after(SearchPacing.libraryLateMs) {" in find
    assert "songClock = after(SearchReading.musicBrainzSettleMs) {" in find
    assert "} else if SearchReading.asksMusicBrainzBySettling(words) {" in find
    assert ("if case .songs(let found)? = SearchModel.kept.kept(SearchAnswersKept.songsKey(query), at: Monotonic.seconds())"
            in find)
    assert "let (found, _) = try await SearchModel.keptSongs(query, client)" in find
    assert "try await client.searchLibrary(words, counts: SearchPacing.chip(.songs))" in find
    assert "let songs = ArtistFind.songsBy(found.songs, id: id, name: name)" in find
    # Return: both halves at once, MusicBrainz's words whole
    submit = flat(member(code(FIND), "func submit() {"))
    assert ("askYours(words, again: true) if let query = ArtistFind.songQuery(mbid: context?.mbid, text, entered: true) "
            "{ askTheirs(words, query: query) }") in submit
    # nothing asked offline, yours not without their library id and Navidrome
    assert ("private static func asksYours(_ context: Context) -> Bool { context.libraryId != nil && context.navidromeOk "
            "&& context.online }") in find
    assert "guard context?.online == true, let client = server?.client else { return }" in find
    # a page come back to asks only what wasn't in hand; nothing paced until who they are is settled
    pace = flat(member(code(FIND), "private func pace() {"))
    assert pace.startswith("guard let context, context.settled else { return }")
    assert "let again = halves.cameBack(came, words, mbid: context.mbid)" in pace
    # the box as typed is clamped as Search's is
    assert "let typed = SearchModel.clamped(typed)" in find


def test_the_search_is_kept_by_the_pages_artist_and_let_go_with_the_person():
    #? (One artist page on the phone, 31 Dec) both inits alike: by MusicBrainz's id for an artist you don't have
    kept = "_find = State(initialValue: ArtistFindModel(page: session ?? ArtistFind.Session.page(navidrome: route.id)))"
    assert code(VIEW).count(kept) == code(VIEW).count("_find = State(initialValue:") == 2
    assert code(VIEW).count("let session = route.musicBrainz.map { (mbid: String) -> String in "
                            "ArtistFind.Session.page(mbid: mbid) }") == 2
    assert "_find = State(initialValue: ArtistFindModel(page: ArtistFind.Session.page(mbid: route.mbid)))" in code(MB_VIEW)
    init = flat(member(code(FIND), "init(page: String) {"))
    assert "if let kept = Self.session.kept(page) {" in init and "doors.reopen(songs: kept.openSongs, folds: kept.openFolds)" in init
    keep = flat(member(code(FIND), "private func keep() {"))
    assert keep.startswith("guard current else { return } guard searching else { Self.session.keep(nil, for: page) return }")
    assert "search.reset() ArtistFindModel.reset()" in flat(code(APP / "DeadwaxApp.swift"))
    # (fix round) a page still alive from the person before writes nothing more, and none of its answers lands
    find = flat(code(FIND))
    assert flat(member(code(FIND), "static func reset() {")) == "epoch += 1 session = ArtistFind.Session()"
    assert "private var current: Bool { epoch == Self.epoch }" in find and "epoch = Self.epoch" in init
    assert find.count("guard let self, self.current") == 4


def test_the_phones_top_folds_away_and_cancel_puts_the_page_back():
    view = flat(code(VIEW))
    assert "let finding = !onDesk && (findFocused || !find.text.isEmpty)" in view
    assert "if !finding { phoneHero(managing, lastfm: lastfm, factsRoom: factsAsked || factsRoomFor == taskKey)" in view
    # (fix round) the box in one place - under Play and Shuffle, and under the bar whatever the page holds while folded
    assert ("let whole = !(model.answer == nil && !online && mine.isEmpty) && !model.gone "
            "&& !(model.failure != nil && model.answer == nil && online)") in view
    #? (One artist page on the phone, 31 Dec) no Play or Shuffle for an artist you don't have, the box in their place
    assert ("if whole && !finding && route.musicBrainz == nil { plays(rows: mine, online: online, personal: personal) } "
            "if whole || finding { findBox(online: online, personal: personal) } "
            "if model.answer == nil && !online && mine.isEmpty {") in view
    assert "} else if find.searching { findResults(albums: albums, online: online, personal: personal) } else {" in view
    assert view.count("findBox(") == 2
    # the bar: Cancel alone while the search is up, else the page's ••• and Pin as before
    assert ("if finding { ToolbarItem(placement: .topBarTrailing) { Button(action: cancelFind) { "
            "Text(LibrarySwitchWords.cancelFind.titled)") in view
    assert "} else if !onDesk { if offered.who || pinTarget != nil {" in view
    assert flat(member(code(VIEW), "private func cancelFind() {")) == "find.clear() findFocused = false"
    # the ✕ empties and keeps the keyboard; Return asks and puts it away
    box = flat(member(code(PARTS), "struct ArtistFindBox: View {"))
    assert "Button { find.clear() } label: {" in box and ".onSubmit { find.submit() focused.wrappedValue = false }" in box
    assert ".accessibilityLabel(ArtistFindWords.label(name))" in box
    # the albums found are the page's own rows, from all of theirs - (A4b, moved by intent) worked out in `found`, the
    # Mac's desk's too, and drawn by findResults as before
    worked = flat(member(code(VIEW), "private func found(albums: [Album], online: Bool, personal: Bool) -> ArtistFound {"))
    assert "theirs?.every(.albums)?.groups ?? theirGroups(online: online)" in worked
    assert "theirs?.every(.singles)?.groups ?? theirSingles(online: online)" in worked
    results = flat(member(code(VIEW), "private func findResults(albums: [Album], online: Bool, personal: Bool) -> some View {"))
    assert "ArtistAlbumRow(row: mine," in results and "ArtistTheirRow(row: other," in results


def test_the_macs_artist_page_draws_the_search_the_desk_hands_it():
    mac = code(MAC)
    # (A4b, replacing A4a's "untouched" pin by intent) the Mac's page draws the phone's search, handed it by the desk:
    # the same model, what it found, the doors - none of its own (tests/test_ios_artist_find_mac.py)
    assert "ArtistFindModel(" not in mac and "SongDoors" not in mac and "desk.find" in mac and "desk.found" in mac
    view = flat(code(VIEW))
    assert ".modifier(ArtistFindHooks(find: find, context: findContext," in view
    assert ("if let desk, Platform.mac { desk(artistDesk(rows: rows, shown: shown, choice: choice, similar: similar, "
            "albums: albums, mine: mine,") in view
    hooks = flat(member(code(PARTS), "struct ArtistFindHooks: ViewModifier {"))
    assert "guard let now else { return }" in hooks and "if context != nil && find.searching { every() }" in hooks


def test_musicbrainzs_artist_page_has_the_box_on_both_devices_and_escape_on_the_mac():
    page = flat(code(MB_VIEW))
    assert "let finding = !Platform.mac && (findFocused || !find.text.isEmpty)" in page
    assert "ArtistFindBox(find: find, name: route.name, focused: $findFocused)" in page
    assert "if find.searching { findResults } else { albumsHead albums }" in page
    box = flat(member(code(PARTS), "struct ArtistFindBox: View {"))
    assert (".background { if Platform.mac { Button(action: escape) { Color.clear } .escapeCloses(focused.wrappedValue) "
            ".focusable(false) .frame(width: 0, height: 0) .opacity(0) .accessibilityHidden(true) } }") in box
    # (A4b, App Design's Q2 (b)) and ⌘F through a page of its own - (A4b's fix round, moved by intent) registered by
    # the page outside its lazy stack, not by the box, a line of it gone once scrolled away
    # (tests/test_ios_artist_find_mac.py)
    assert "ArtistFindCommandF" not in box
    assert ".modifier(ArtistFindCommandF(focused: $findFocused) { proxy.scrollTo(ArtistFindAnchor.box) })" in page
    assert flat(member(code(PARTS), "private func escape() {")) == (
        "if find.text.isEmpty { focused.wrappedValue = false } else { find.clear() }")
    # their every album and single and EP, Studio Only off, under the session's own questions
    model = flat(code(MB_MODEL))
    assert "func everyKey(_ kinds: MBArtistPage.Kinds) -> String { MBArtistPage.key(route.mbid, studio: false, kinds: kinds) }" in model
    assert "try await client.discography(mbid: mbid, studioOnly: false, kinds: kinds)" in model
    assert "return (kinds == .albums ? everyAlbum : everySingle).shown(key) ?? Self.session.answers[key]" in model


def test_the_web_writes_the_vectors_the_core_replays():
    exporter = EXPORTER.read_text(encoding="utf-8")
    assert "'src/lib/searchQuery.ts'" in exporter and "find: findVectors()" in exporter
    for name in ("titleWords", "titleHolds", "rowsCalled", "rowPlace", "rowsInPlace", "songsBy", "artistSongQuery"):
        assert re.search(rf"\b(A|Q)\.{name}\(", exporter), name


# ------------------------------------------------------------------------------------------------ the fix round


def test_a_page_come_back_to_asks_again_what_failed_or_was_out():
    # made afresh from the session: answers in hand and nothing else (Core's Halves.resume - ArtistFindTests)
    init = flat(member(code(FIND), "init(page: String) {"))
    assert "var halves = kept.halves halves.resume() self.halves = halves" in init and "back = .made" in init
    # alive, shown again (Back to it, its tab again): a page come back to as well - made afresh stays so
    appeared = flat(member(code(FIND), "func appeared() {"))
    assert appeared == ("guard shown else { shown = true return } guard searching else { return } "
                        "if back == nil { back = .shown } pace()")
    assert ".onAppear { if context != nil { find.appeared() } }" in flat(code(PARTS))
    # (second fix round) its first pacing IN REACH asks what cameBack names - made afresh, your songs not in hand;
    # shown again, what Try Again would offer (Core's tryAgain) - out of reach it waits (Core's pacing)
    pace = flat(member(code(FIND), "private func pace() {"))
    assert ("let pending = ArtistFind.pacing(back, online: context.online) back = pending.left let sameBox = paced == text"
            in pace)
    assert ("if let came = pending.now { let again = halves.cameBack(came, words, mbid: context.mbid) "
            "if again.yours { askYours(words, again: true) } "
            "if let query = again.theirs { askTheirs(words, query: query, again: true) } } else { doors.standDown() }") in pace
    # and shown again, a refusal for the words (no Try Again, by design) isn't asked by the pacing either (Core's refused)
    assert ("if pending.now == .shown && halves.refused(words, mbid: context.mbid) { return } "
            "let query = ArtistFind.songQuery(mbid: context.mbid, text) switch halves.step(") in pace


def test_their_songs_are_asking_only_while_a_request_is_out():
    # (second fix round) Core makes a half `.asking` in askTheirs alone (ArtistFindTests.theirSongsAreAskingOnlyWhile
    # ARequestIsOut holds that for Core, every other way in and out of it); the app calls it only past its guards -
    # deadwax in reach, a client - and starts the request at once
    core = flat(code(CORE / "ArtistFind.swift"))
    assert core.count("Theirs(state: .asking") == 1
    assert "theirs = Theirs(state: .asking" in flat(member(code(CORE / "ArtistFind.swift"),
                                                            "public mutating func askTheirs("))
    assert "public private(set) var theirs = Theirs()" in core
    find = flat(code(FIND))
    assert find.count("halves.askTheirs(") == 1
    asks = flat(member(code(FIND), "func askTheirs(_ words: String, query: String, again: Bool = false) {"))
    assert asks.startswith("guard context?.online == true, let client = server?.client else { return } "
                           "guard let ask = halves.askTheirs(words, query: query, again: again) else { return } "
                           "askingTheirs?.cancel() askingTheirs = Task { [weak self] in")
    assert "private(set) var halves: ArtistFind.Halves" in find
    # who they are: nothing paced until it is settled, and Return's question needs their id
    assert flat(member(code(FIND), "private func pace() {")).startswith("guard let context, context.settled else { return }")
    assert "if let query = ArtistFind.songQuery(mbid: context?.mbid, text, entered: true) { askTheirs(" in find
    #? (One artist page on the Mac, 14 Dec, moved by intent) `answered`: their answer, or a MusicBrainz route from the
    #? start (tests/test_ios_mac_one_artist_page.py)
    assert "settled: model.answered || model.failure != nil || !reachability.online)" in flat(code(VIEW))
    # (after the second review) the request's other end: a request called off with no change to the half would leave it
    # asking with nothing out (Core's theirsFailed ignores a cancellation), so each of the three calls-off is paired -
    # with a kept answer taken, a new ask, or the half let go
    assert find.count("askingTheirs?.cancel()") == 3
    assert "askingTheirs?.cancel() if halves.take(words, query: query, found) { doors.closeSongs() }" in find
    assert "guard let ask = halves.askTheirs(words, query: query, again: again) else { return } askingTheirs?.cancel()" in find
    assert flat(member(code(FIND), "private func dropTheirs() {")) == ("askingTheirs?.cancel() songClock?.cancel() "
                                                                      "songClock = nil halves.dropTheirs()")
    assert "guard ask == theirAsks, !APIFailure.isCancellation(error) else { return false }" in core


def test_emptying_the_box_lets_both_layings_go():
    pace = flat(member(code(FIND), "private func pace() {"))
    empty = pace[pace.index("guard !words.isEmpty else {"):pace.index("live = true")]
    assert "halves.letGoYours() dropTheirs() doors.letGo() lateFor = nil laid = nil foundLaid = nil return" in empty
    # ...and the session's copy: the box emptied, the artist's let go
    assert "func clear() { type(\"\") }" in flat(code(FIND))
    assert "guard searching else { Self.session.keep(nil, for: page) return }" in flat(member(code(FIND), "private func keep() {"))


def test_the_name_is_the_bars_title_whenever_the_top_is_folded():
    for path in (VIEW, MB_VIEW):
        page = flat(code(path))
        assert ".opacity(nameInBar || finding ? 1 : 0) .accessibilityHidden(!(nameInBar || finding))" in page, path
        assert ".opacity(nameInBar ? 1 : 0)" not in page, path


def test_found_albums_wait_to_be_laid_and_the_heading_counts_them_alone():
    # (A4b, moved by intent) worked out in `found` for both devices
    results = flat(member(code(VIEW), "private func found(albums: [Album], online: Bool, personal: Bool) -> ArtistFound {"))
    #? (One artist page on the Mac, 14 Dec, moved by intent) `answered`, as above
    assert "let known = model.answered || model.failure != nil" in results
    assert "let drawn = ArtistFind.drawsFound(online: online, theirs: draws, known: known)" in results
    assert ("let rows = drawn ? find.found(ArtistJoin.rows(albums: albums, groups: groups, index: search.ownedIndex, "
            "more: more)) : []") in results
    assert "busy: ArtistFind.findBusy(online: online, draws: drawn, settled: settled)" in results
    assert "ArtistFind.called(" not in results
    for path in (VIEW, MB_VIEW):
        page = flat(code(path))
        assert ("count: rows.isEmpty ? nil : ArtistFindWords.albumsCount(rows.count), "
                "spoken: ArtistFindWords.albumsSpoken(rows.count))") in page, path
        # the songs read by the page as it is drawn, its first frame included
        assert "find.reading(index: search.ownedIndex, page: findContext)" in page, path
    reading = flat(member(code(FIND), "func reading(index: OwnedIndex?, page now: Context) -> ArtistFind.Reading {"))
    assert "mbid: now.mbid, yoursAsked: Self.asksYours(now)," in reading
