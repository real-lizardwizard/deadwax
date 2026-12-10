"""
Singles & EPs on the artist page, in the iPhone and Mac app (A2) - notes/ios.md "Singles & EPs on the artist page
(A2)"; ~/Desktop/Code/deadwax-plans/artist-search-singles.md and App Design's four conditions of 9 Dec. James, 7 Dec: "a
toggle for singles as well instead of just 'studio only'"; 8 Dec: "Singles and EPs", "Mixed into Albums".

Which rows, in what order and under which words is DeadwaxCore's (ArtistJoin, MBArtistPage), held to the web's
lib/artistPage.ts by the `joined` vectors (with `more`) and the words vectors; each list's own state, the session, the
Type and its sort, and a Mac's columns kept from before A2 are SinglesAndEPsTests'. What only the apps decide is read
here from the Swift source: the switch and where it is drawn, the second ask and its own question, Try again asking the
singles alone, the Mac's Type column, its checkbox and its status bar.
"""

import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
TESTS = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests"
MODEL = APP / "Models" / "MBArtistModel.swift"
PAGE_MODEL = APP / "Models" / "ArtistPageModel.swift"
VIEW = APP / "Artist" / "ArtistView.swift"
MB_VIEW = APP / "Search" / "MBArtistView.swift"
STRIP = APP / "Phone" / "PhoneStrip.swift"
MAC = APP / "Mac" / "Artist" / "MacArtistPage.swift"


def code(path: Path) -> str:
    """A Swift file with its // and /// comments blanked (none of the lines read here holds a // in a string)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def block(text: str, opening: int) -> str:
    """What the brace at `opening` holds, up to its partner."""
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
    """The body of the one member that opens with `opening`."""
    assert text.count(opening) == 1, f"{opening} is declared {text.count(opening)} times"
    start = text.index(opening)
    return block(text, text.index("{", start + len(opening) - 1))


def flat(text: str) -> str:
    return " ".join(text.split())


# ------------------------------------------------------------------------------------------------ asking


def test_the_singles_are_a_second_browse_of_their_own():
    client = flat(member(code(CORE / "DeadwaxClient.swift"), "public func discography("))
    assert client.startswith('var query = [("artist_mbid", mbid), ("types", kinds.rawValue)]')
    assert "kinds: MBArtistPage.Kinds = .albums) async throws -> DiscographyAnswer" in flat(code(CORE / "DeadwaxClient.swift"))
    kinds = flat(member(code(CORE / "MBArtist.swift"), "public enum Kinds: String, Sendable, CaseIterable {"))
    assert kinds == 'case albums = "album" case singles = "single,ep"'
    model = flat(code(MODEL))
    # one ask for both lists, by their kinds - each its own List (its asking, trouble, answer), never the other's
    asking = flat(member(code(MODEL), "private func ask(_ kinds: MBArtistPage.Kinds, client: DeadwaxClient?, online: Bool, "
                                      "again: Bool) async {"))
    assert "let key = MBArtistPage.key(mbid, studio: studio, kinds: kinds)" in asking
    assert "try await client.discography(mbid: mbid, studioOnly: studio, kinds: kinds)" in asking
    assert "list.answered(asked, found, key: key)" in asking and "list.failed(asked, error, key: key)" in asking
    assert "if let answer { Self.session.keep(answer, key: key, for: mbid) }" in asking
    change = flat(member(code(MODEL), "private func change(_ kinds: MBArtistPage.Kinds, _ edit: (inout MBArtistPage.List) -> Void) {"))
    assert change == "switch kinds { case .albums: edit(&albumList) case .singles: edit(&singleList) }"
    assert "private(set) var albumList = MBArtistPage.List() private(set) var singleList = MBArtistPage.List()" in model
    # asked only with the switch on
    singles = flat(member(code(MODEL), "func browseSingles(client: DeadwaxClient?, online: Bool, again: Bool = false) async {"))
    assert singles == "guard singlesOn else { return } await ask(.singles, client: client, online: online, again: again)"


def test_condition_2_the_switch_starts_off_and_off_forgets_nothing():
    session = flat(member(code(CORE / "MBArtist.swift"), "public struct Session: Sendable {"))
    assert "public func singlesOn(_ mbid: String) -> Bool { singles[mbid] ?? false }" in session
    model = flat(code(MODEL))
    assert "private static var session = MBArtistPage.Session()" in model
    init = flat(member(code(MODEL), "init(route: MBArtistRoute) {"))
    assert "singlesOn = Self.session.singlesOn(mbid)" in init
    # the switch left on this session: their answer drawn on the first frame
    assert "if singlesOn, let held = Self.session.answers[more] { singleList.kept(held, key: more) }" in init
    toggle = flat(member(code(MODEL), "func toggleSingles(client: DeadwaxClient?, online: Bool) {"))
    assert toggle == (
        "singlesOn.toggle() Self.session.keep(singles: singlesOn, for: route.mbid) guard singlesOn else { "
        "singleList.letGo() return } if !drawKept(.singles) { Task { await browseSingles(client: client, online: online) } }")
    # off forgets nothing: no answer of the session's let go but by the session's own twenty
    assert "answers[" not in flat(code(MODEL)).replace("Self.session.answers[", "")
    drawn = flat(member(code(MODEL), "private func drawKept(_ kinds: MBArtistPage.Kinds) -> Bool {"))
    assert drawn.startswith("let key = MBArtistPage.key(route.mbid, studio: studioOnly, kinds: kinds) "
                            "guard let held = Self.session.answers[key] else { return false }")
    # the list drops them with the switch off: `singles` is nil
    assert "var singles: [ReleaseGroup]? { singlesOn ? singleList.answer?.groups : nil }" in model


def test_condition_3_the_singles_question_holds_studio_only():
    key = flat(member(code(CORE / "MBArtist.swift"),
                      "public static func key(_ mbid: String, studio: Bool, kinds: Kinds = .albums) -> String {"))
    assert key == 'kinds == .albums ? "\\(mbid)|\\(studio)" : "\\(mbid)|\\(studio)|\\(kinds.rawValue)"'
    model = flat(code(MODEL))
    assert "var singlesKey: String { MBArtistPage.key(route.mbid, studio: studioOnly, kinds: .singles) }" in model
    studio = flat(member(code(MODEL), "func toggleStudio(client: DeadwaxClient?, online: Bool) {"))
    assert studio == (
        "studioOnly.toggle() Self.session.keep(studio: studioOnly, for: route.mbid) if !drawKept(.albums) { Task { await "
        "browse(client: client, online: online) } } if singlesOn, !drawKept(.singles) { Task { await "
        "browseSingles(client: client, online: online) } }")
    # what they say is read only for the question asked now (the web's moreState)
    assert "var singlesState: MBArtistPage.List.State { singlesOn ? singleList.state(singlesKey) : .idle }" in model
    assert "var singlesShown: Albums? { singlesOn ? singleList.shown(singlesKey) : nil }" in model
    state = flat(member(code(CORE / "MBArtist.swift"), "public func state(_ key: String) -> State {"))
    assert state.startswith("guard asked == key else { return .idle }")
    # a failure keeps what was drawn only when it answered the same question
    fail = flat(member(code(CORE / "MBArtist.swift"), "private mutating func fail(_ why: Trouble, key: String) {"))
    assert fail == "if self.key != key { answer = nil self.key = nil } trouble = why"


def test_an_older_deadwax_is_the_singles_trouble_alone():
    # a list broken off (an older deadwax's answer to the singles' two types) is that list's trouble, never an answer
    answered = flat(member(code(CORE / "MBArtist.swift"),
                           "public mutating func answered(_ ask: Int, _ found: DiscographyAnswer, key: String) -> Answer? {"))
    assert "guard !found.brokenOff else { fail(.unavailable, key: key) return nil }" in answered
    tests = (TESTS / "SinglesAndEPsTests.swift").read_text(encoding="utf-8")
    assert "@Test func anOlderDeadwaxRefusingTheSinglesNeverTakesTheAlbums() async throws {" in tests
    assert "is not a recognized release-group type." in tests


def test_the_artist_page_asks_them_by_the_same_rule_and_try_again_asks_them_alone():
    asking = flat(member(code(PAGE_MODEL), "func theirAlbums(mbid: String?, client: DeadwaxClient?, online: Bool, "
                                           "retry: Bool = false, singles: Bool = true) {"))
    assert ("if singles, online, let client, let discography { theirSingles(discography, client: client, retry: retry) }"
            in asking)
    # (A2's fix round) the albums' Try again asks them alone, as the web's browse(true): never the singles - which a pull
    # and deadwax back (theirAlbums' default) still ask again after their failure
    albums = flat(member(code(PAGE_MODEL), "func albumsAgain(mbid: String?, client: DeadwaxClient?, online: Bool) {"))
    assert albums == "theirAlbums(mbid: mbid, client: client, online: online, retry: true, singles: false)"
    view_code = flat(code(VIEW))
    foot = view_code[view_code.index("private func theirFoot("):]
    foot = foot[:foot.index("private func ", 10)]
    assert "{ model.albumsAgain(mbid: mbid, client: server.client, online: reachability.online) }" in foot
    assert ("theirsAgain: { model.albumsAgain(mbid: mbid, client: server.client, online: reachability.online) },"
            in view_code)
    assert "retry: true, singles" not in view_code and view_code.count("model.theirAlbums(") == 3
    for line in ("model.theirAlbums(mbid: mbid, client: server.client, online: true, retry: true)",
                 "model.theirAlbums(mbid: mbid, client: server.client, online: reachability.online, retry: true)"):
        assert line in view_code, line
    singles = flat(member(code(PAGE_MODEL), "func theirSingles(_ discography: MBArtistModel, client: DeadwaxClient, "
                                            "retry: Bool) {"))
    assert singles == (
        "guard discography.singlesOn, discography.singlesState != .asking else { return } let failed = "
        "discography.singlesTrouble != nil guard failed ? retry : discography.singlesShown == nil else { return } "
        "Task { await discography.browseSingles(client: client, online: true, again: failed) }")
    again = flat(member(code(PAGE_MODEL), "func singlesAgain(client: DeadwaxClient?, online: Bool) {"))
    assert again == ("guard online, let client, let discography else { return } "
                     "theirSingles(discography, client: client, retry: true)")
    view = flat(code(VIEW))
    assert "singlesAgain: { model.singlesAgain(client: server.client, online: reachability.online) }" in view
    # the rows: theirs mixed in by the same order, the rows made once per answer
    assert ("model.rows(albums: albums, groups: theirGroups(online: online), index: search.ownedIndex, "
            "version: search.ownedVersion, more: theirSingles(online: online))") in view
    rows = flat(member(code(PAGE_MODEL), "func rows(albums: [Album], groups: [ReleaseGroup]?, index: OwnedIndex?, "
                                         "version: Int,"))
    assert "made.more == more" in rows
    assert "ArtistJoin.rows(albums: albums, groups: groups, index: index, more: more)" in rows


# ------------------------------------------------------------------------------------------------ the phone


def test_the_phones_strip_draws_the_switch_after_a_hairline_outside_the_tab_bar():
    strip = code(STRIP)
    row = flat(member(strip, "private var row: some View {"))
    tabs = row.index(".accessibilityAddTraits(.isTabBar)")
    rule = row.index("DWRule(colour: DWPalette.rowRule, vertical: true) .frame(height: Self.toggleRule)")
    toggles = row.index("ForEach(toggles, id: \\.self)")
    pushes = row.index("ForEach(pushes, id: \\.self)")
    assert tabs < rule < toggles < pushes
    assert "private static var toggleRule: CGFloat { 18 }" in flat(strip)
    button = flat(member(strip, "private func button(_ option: Part) -> some View {"))
    assert "let on = toggle ? isOn(option) : option == shown && !pushes.contains(option)" in button
    assert ".accessibilityAddTraits(toggle ? (on ? [.isToggle, .isSelected] : .isToggle) : on ? .isSelected : [])" in button
    # lit by the accent's line, as a shown tab is
    assert ".fill(DWPalette.acc)" in button
    view = flat(member(code(VIEW), "private func strip(_ managing: ArtistManaged, _ offered: ArtistManage.Offered, "
                                   "online: Bool) -> some View {"))
    assert "let toggles: [ArtistStripPart] = theirs == nil ? [] : [.singles]" in view
    assert "toggles: toggles, isOn: { (part: ArtistStripPart) -> Bool in part == .singles && theirs?.singlesOn == true }" in view
    chose = flat(member(code(VIEW), "private func chose(_ part: ArtistStripPart, theirs: MBArtistModel?) {"))
    assert "case .singles: theirs?.toggleSingles(client: server.client, online: reachability.online)" in chose


def test_condition_1_capitals():
    # the toggle, the checkbox, the column head and Try Again titled; sentences and a row's kind as the web says them
    assert "Text(words(option).titled)" in flat(code(STRIP))
    assert "case .singles: return ArtistPageFacts.Words.singlesAndEPs" in flat(code(VIEW))
    assert "Toggle(MBArtistPage.singlesAndEPs.titled," in flat(code(MB_VIEW))
    assert "DWCheckbox(words: ArtistPageFacts.Words.singlesAndEPs.titled," in flat(code(MAC))
    assert 'MacListColumn(title: ArtistPageFacts.Words.type, width: .fixed(Drawn.type), key: "type")' in flat(code(MAC))
    assert 'public static let type = "Type"' in code(CORE / "ArtistPageFacts.swift")
    foot = flat(member(code(VIEW), "struct ArtistSinglesFoot: View {"))
    assert "Button(SearchWords.tryAgain.titled, action: again)" in foot
    assert "Text(MBArtistPage.loadingSingles)" in foot and "ErrorNote(text: MBArtistPage.singlesAway)" in foot
    assert "ShelfNote(MBArtistPage.singlesTruncated)" in foot
    assert "ShelfNote(MBArtistPage.noSingles(studio: theirs.studioOnly))" in foot
    assert not re.search(r'Text\("', foot) and ".titled" not in foot.replace("SearchWords.tryAgain.titled", "")
    # a row's kind: groupKind's words as they are - never titled
    line = flat(member(code(CORE / "Artists.swift"), "public static func line(_ row: Row, personal: Bool) -> String {"))
    assert line.startswith('let kind = row.type == "Album" ? nil : row.type')
    assert ".titled" not in line
    # the words themselves are the web's (SearchSongsVectorTests), and Live ep as the web says it
    vectors = json.loads((TESTS / "Fixtures" / "artists" / "artist-vectors.json").read_text(encoding="utf-8"))
    kinds = {row["type"] for case in vectors["joined"] for row in case["theirs"]}
    assert "Live ep" in kinds and "Live EP" not in kinds


def test_the_phones_heading_counts_every_row_and_says_so():
    view = flat(code(VIEW))
    assert ("albumsHead(ArtistPageFacts.counts(rows, personal: personal), choice: choice, "
            "singles: theirs?.singlesOn == true)") in view
    assert "spoken: ArtistPageFacts.headingSpoken(counts, singles: singles)" in view
    # the albums' empty words say singles and all once theirs are in, as the web's nothingFound
    assert "ShelfNote(MBArtistPage.none(studio: theirs.studioOnly, singles: theirs.singlesState == .done))" in view
    assert "ShelfNote(MBArtistPage.none(studio: model.studioOnly, singles: model.singlesState == .done))" in flat(code(MB_VIEW))


def test_search_s_artist_page_has_the_switch_and_mixes_them_in():
    mb = flat(code(MB_VIEW))
    assert ("Toggle(MBArtistPage.singlesAndEPs.titled, isOn: Binding(get: { model.singlesOn }, set: { (_: Bool) -> Void "
            "in model.toggleSingles(client: server.client, online: reachability.online) })) .toggleStyle(.button) "
            ".buttonStyle(DWButtonStyle(kind: model.singlesOn ? .on : .normal, size: .small))") in mb
    assert ("MBArtistPage.rows((model.shown ?? model.albums)?.groups ?? [], more: model.singles, "
            "index: search.ownedIndex)") in mb
    assert "Task { await model.browseSingles(client: server.client, online: true, again: true) }" in mb
    # (A2's fix round) its two Try Agains one size, small - the size the artist page draws its pair at - so MusicBrainz's
    # trouble looks the same on both pages
    albums = mb[mb.index("Button(SearchWords.tryAgain.titled) { if reachability.online { Task { await model.browse("):]
    assert albums[:albums.index(".disabled(")].endswith(".buttonStyle(DWButtonStyle(size: .small)) ")
    view = flat(code(VIEW))
    for foot in ("struct ArtistTheirFoot: View {", "struct ArtistSinglesFoot: View {"):
        part = view[view.index(foot):]
        part = part[:part.find("struct ", 10) if "struct " in part[10:] else len(part)]
        assert "Button(SearchWords.tryAgain.titled, action: again) .buttonStyle(DWButtonStyle(size: .small))" in part, foot
    assert "DWButtonStyle()" not in mb[mb.index("private func foot("):]
    # the page's task asks them too, the switch on
    load = flat(member(code(MODEL), "func load(client: DeadwaxClient?, online: Bool) async {"))
    assert "async let more: Void = browseSingles(client: client, online: online)" in load


# ------------------------------------------------------------------------------------------------ the Mac


def test_the_macs_checkbox_follows_the_switch_in_both_fits():
    tools = flat(member(code(MAC), "@ViewBuilder private func tools(_ fit: Fit) -> some View {"))
    segmented = tools.index("DWSegmented(options: [true, false],")
    box = tools.index("DWCheckbox(words: ArtistPageFacts.Words.singlesAndEPs.titled, on: Binding(get: { "
                      "theirs.singlesOn }, set: { (_: Bool) -> Void in desk.singles() }))")
    fit = tools.index("switch fit {")
    assert segmented < box < fit
    assert "singles: { chose(.singles, theirs: theirs) }," in flat(code(VIEW))


def test_condition_4_the_type_column_after_year_kept_by_key():
    mac = flat(code(MAC))
    keys = re.findall(r'MacListColumn\(title: [^()]*(?:\([^()]*\))?[^()]*?, key: "(\w+)"\)', mac)
    assert keys[:6] == ["album", "year", "type", "songs", "inYourLibrary", "actions"]
    assert "static let type: Double = 120" in mac
    assert "static let buttonsColumn = 5" in mac
    # kept by its key in one list for every artist - the store reads no position
    assert 'key: "artist.discography", hideable: true' in mac
    store = flat(code(CORE / "MacColumns.swift"))
    assert "public var points: [String: Double]" in store or "points: [String: Double]" in store
    # Core's test of a form saved before A2, its columns these
    tests = flat((TESTS / "SinglesAndEPsTests.swift").read_text(encoding="utf-8"))
    assert "@Test func columnsSavedBeforeA2ComeBackWithTypeAfterYear() throws {" in tests
    for column in ('key: "album", title: "Album", width: .flexible, control: false',
                   'key: "year", title: "Year", width: .fixed(56), control: false',
                   'key: "type", title: "Type", width: .fixed(120), control: false',
                   'key: "songs", title: "Songs", width: .fixed(60), control: false',
                   'key: "actions", title: "", width: .fixed(140), control: true'):
        assert column in tests, column
    assert re.search(r"static let year: Double = 56 .*static let songs: Double = 60 .*static let actions: Double = 140", mac)
    # the cells as the columns run: Type third, groupKind's words
    cell = flat(member(code(MAC), "private func cell(_ row: ArtistJoin.Row, _ column: Int) -> some View {"))
    assert re.search(r"case 1: Text\(ArtistPageFacts\.year\(row\)\).*case 2: Text\(ArtistPageFacts\.type\(row\)\).*"
                     r"case 3: Text\(songs\(row\)\).*case 4:.*default: buttons\(row\)", cell)


def test_the_type_is_group_kinds_and_sorts_as_text():
    facts = flat(code(CORE / "ArtistPageFacts.swift"))
    assert "public static func type(_ row: ArtistJoin.Row) -> String { row.type }" in facts
    join = flat(member(code(CORE / "ArtistJoin.swift"), "public var type: String {"))
    assert join == 'switch self { case .yours(let row): return row.type ?? "" case .theirs(let row): return SearchAlbums.kind(row.group) }'
    orders = flat(code(CORE / "MacListOrders.swift"))
    assert '"album": .text, "year": .date, "type": .text, "songs": .count,' in orders
    assert 'case "type": return .words(row.type.isEmpty ? nil : row.type)' in orders


def test_the_macs_status_bar_and_chips_count_every_row_listed():
    mac = flat(code(MAC))
    assert "let counts = ArtistPageFacts.counts(desk.rows, personal: desk.personal)" in mac
    # (A4b, moved by intent) while the box is empty - what it found in their place while it holds words
    assert "} ?? ArtistPageFacts.status(counts, songs: desk.songs) + unseenOrder))" in mac
    assert "ForEach(ArtistPageFacts.chips(counts, mayGet: desk.mayGet))" in mac
    status = flat(member(code(CORE / "ArtistPageFacts.swift"), "public static func status(_ counts: Counts, songs: Int) -> [String] {"))
    assert "let albums = counts.albums - counts.singles" in status
    assert 'ArtistTotals.count(counts.singles, one: "single or EP", many: "singles and EPs")' in status
    assert "ArtistTheirFoot(theirs: theirs, holding: desk.holding, rows: rows.count, font: Typeface.Mac.text(.base), " \
           "singlesAgain: desk.singlesAgain, again: desk.theirsAgain)" in mac


def test_the_engine_is_untouched_by_the_switch():
    # a switch asks and draws; it never plays: nothing of the player in the model or the strip
    for path in (MODEL, STRIP):
        text = code(path)
        assert "player" not in text.lower(), path
