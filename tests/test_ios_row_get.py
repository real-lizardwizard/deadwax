"""
A Search row's Get starts Sources (U8a - notes/ios.md "A row's Get starts Sources (U8a) (5 Dec)"; deadwax-plans/
u8-build.md, App Design's answers Q1-Q6, the spec):

- (Q2) Get is its own control, and the rest of the row opens the page as before. On the phone the Get word at the end
  of a MusicBrainz album's row is a button of its own, a 44-point target laid over the row (the row's look and height
  as they were), carrying the wish; the row's tap carries none; VoiceOver reads one element whose action opens, Get a
  named action. On the Mac the row's Get button carries the wish; its double-click, Return and VoiceOver's default
  action open the page alone (SearchTable.opening); a row that says Open is as before.
- (Q4) The wish is a one-shot `getWanted: GroupRoute?` on AppNavigation, never a field of GroupRoute, set by SearchModel
  only where it opens the album you don't have - never where the id bridge opens your own.
- (Q3) Its rule is Core's (GetWish, GetWishTests): spent the first time Sources starts, lapsing as the page leaves the
  front (a tab, a stack, Now Playing) and at a sign-out, so coming back never starts it; started the first moment the
  page could Get by hand, the page shown and the app in front - Try Again's pressings start it then. No timer, ever.
- (Q5, Q6) It goes through Get the Album's own `get(page)`: Pick the Best Source for Me picks, and the store's line is
  never waited for.

The app's Swift read as text, as the other look tests read it.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_row_get_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")

SCREEN = "Search/SearchScreen.swift"
MODEL = "Models/SearchModel.swift"
#? (A4a) a song's doors - the album opened, a song's album opened, the Get's wish - moved whole out of SearchModel
DOORS = "Models/SongDoors.swift"
GROUP = "Search/GroupView.swift"
ROUTES = "Shared/Routes.swift"
PAGE_ROUTES = "Shared/PageRoutes.swift"
MAC_SEARCH = "Mac/Search/MacSearchPage.swift"


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def code(name: str, root: Path = APP) -> str:
    """Swift as code alone, flat: its comments and its literals' contents blanked."""
    return flat(reader.views((root / name).read_text(encoding="utf-8"))[1])


def body(text: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    assert text.count(start) == 1, (start, text.count(start))
    at = text.index(start)
    opened = text.index("{", at)
    return text[at:reader.closing(text, opened) + 1]


# ----------------------------------------------------------------------------- Core's rule

def test_the_wish_and_a_rows_own_action_are_cores():
    wish = code("GetWish.swift", CORE)
    assert body(wish, "public static func lasts<Page: Equatable>(") == (
        "public static func lasts<Page: Equatable>(_ wanted: Page, front: Page?, covered: Bool) -> Bool { "
        "!covered && front == wanted }")
    assert body(wish, "public static func starts<Page: Equatable>(").endswith(
        "-> Bool { wanted == page && chosen && allowed && online && shown && active }")
    assert body(wish, "public static func spent<Page: Equatable>(") == (
        "public static func spent<Page: Equatable>(_ wanted: Page?, startedOn page: Page) -> Page? { "
        "wanted == page ? nil : wanted }")
    # (U8a's fix round) a Get on the page already in front wishes only while nothing has started there
    assert body(wish, "public static func again<Page: Equatable>(") == (
        "public static func again<Page: Equatable>(_ page: Page, startedOn started: Page?) -> Bool { started != page }")
    table = code("SearchTable.swift", CORE)
    assert body(table, "public static func opening(_ actions: [Action]) -> Action? {") == (
        "public static func opening(_ actions: [Action]) -> Action? { guard let first = actions.first else { return nil } "
        "return first == .get ? .open : first }")


# ----------------------------------------------------------------------------- the one-shot on AppNavigation

def test_the_wish_is_a_one_shot_on_navigation_never_a_field_of_the_route():
    routes = code(ROUTES)
    assert "private(set) var getWanted: GroupRoute?" in routes
    # the route is the page's identity: nothing of a Get in it
    route = body(code(PAGE_ROUTES), "struct GroupRoute: Hashable {")
    assert "get" not in route.lower() and "wish" not in route.lower(), route
    # set where SearchModel opens the page, spent as Sources starts on it (GetWish.spent), written only on a change
    assert body(routes, "func wantGet(_ page: GroupRoute) {") == "func wantGet(_ page: GroupRoute) { getWanted = page }"
    assert body(routes, "func getStarted(on page: GroupRoute) {") == (
        "func getStarted(on page: GroupRoute) { getStartedOn = page let left = GetWish.spent(getWanted, startedOn: page) "
        "if left != getWanted { getWanted = left } }")
    # it lapses as the front moves - each stack, the tab, Now Playing - and at a sign-out; (U8a's fix round) the page
    # Sources last started on goes by the same rule
    assert body(routes, "private func wishMoved() {") == (
        "private func wishMoved() { let front = shownStack.last if let started = getStartedOn, "
        "!GetWish.lasts(AppRoute.group(started), front: front, covered: nowPlayingShown) { getStartedOn = nil } "
        "guard let wanted = getWanted, !GetWish.lasts(AppRoute.group(wanted), "
        "front: front, covered: nowPlayingShown) else { return } getWanted = nil }")
    assert flat(body(routes, "private func frontMoved() {")).startswith(
        "private func frontMoved() { editPageGone() wishMoved()")
    #? (U8d) and the Mac's dock Get after it (getMoved: a manual search's ends under Now Playing - never on the phone,
    #? which has no dock Get, nor on the Mac, which never opens Now Playing)
    assert "var nowPlayingShown = false { didSet { wishMoved(); getMoved() } }" in routes
    assert "getWanted = nil getStartedOn = nil manualSearchWanted = false" in body(routes, "func reset() {")
    # only those four write it: wantGet, getStarted, wishMoved and reset
    assert len(re.findall(r"\bgetWanted = ", routes)) == 4
    # (U8a's fix round) a Get on the page in front again - its push declined - wishes through GetWish.again alone
    assert "@ObservationIgnored private var getStartedOn: GroupRoute?" in routes
    assert body(routes, "func wantGetAgain(_ page: GroupRoute) {") == (
        "func wantGetAgain(_ page: GroupRoute) { if GetWish.again(page, startedOn: getStartedOn) { wantGet(page) } }")
    assert len(re.findall(r"\bgetStartedOn = ", routes)) == 3


def test_search_model_wishes_only_where_it_opens_the_album_you_dont_have():
    #? (A4a) the doors are SongDoors' now, Search's own model handing its row's open to them
    model = code(DOORS)
    assert "func open(_ group: ReleaseGroup, get: Bool = false) { doors.open(group, get: get) }" in code(MODEL)
    assert "navigation.open(" not in code(MODEL).replace("navigation.open(.mbArtist(", "")
    # (A4a's fix round) and neither model that holds doors wishes for itself, wherever it might: only the doors do
    for holder in (MODEL, "Models/ArtistFindModel.swift"):
        assert "wantGet(" not in code(holder) and "wantGetAgain(" not in code(holder), holder
    assert "func open(_ group: ReleaseGroup, get: Bool = false) {" in model
    assert "func openSongAlbum(_ song: FoundSong, _ album: SongAlbum, get: Bool = false) {" in model
    # the push, then the wish (its page already in front); (U8a's fix round) the album's page already in front isn't
    # pushed again, as openAlbum declines - a Get on it wished for the page in front, through wantGetAgain
    assert body(model, "private func openGroup(_ page: GroupRoute, get: Bool) {") == (
        "private func openGroup(_ page: GroupRoute, get: Bool) { guard let navigation else { return } "
        "if case .group(let shown)? = navigation.shownStack.last, shown.id == page.id { "
        "if get { navigation.wantGetAgain(shown) } return } "
        "navigation.open(.group(page)) if get { navigation.wantGet(page) } }")
    # every opening of the album you don't have goes through it - the two of a row, the three of a song's album - and
    # nothing else wishes: your own album (the id bridge's, the library's search's) opens with no wish
    assert model.count("navigation.open(.group(") == 1 and model.count("wantGet(") == 1
    assert model.count("wantGetAgain(") == 1
    opened = body(model, "func open(_ group: ReleaseGroup, get: Bool = false) {")
    assert opened.count("openGroup(GroupRoute(group), get: get)") == 2
    song = body(model, "func openSongAlbum(_ song: FoundSong, _ album: SongAlbum, get: Bool = false) {")
    assert song.count("openGroup(GroupRoute(album), get: get)") == 3
    assert "navigation.open(yours(first))" in song and "navigation.open(yours(id))" in song


# ----------------------------------------------------------------------------- the page spends it

def test_the_page_starts_sources_the_first_moment_it_could_get_by_hand_once_and_never_on_a_timer():
    view = code(GROUP)
    # (U8a's fix round) only while the wish is still this route's as it acts: of two views of one route, the first
    # spends it (GetWishTests.twoViewsOfOneRouteStartSourcesOnce)
    assert (".onChange(of: wishStarts(page), initial: true) { _, starts in "
            "if starts, navigation.getWanted == route { get(self.page) } }") in view
    starts = body(view, "private func wishStarts(_ page: GroupPage) -> Bool {")
    assert starts == (
        "private func wishStarts(_ page: GroupPage) -> Bool { GetWish.starts(navigation.getWanted, page: route, "
        "chosen: download(page) != nil, allowed: server.access.can(.request), online: reachability.online, "
        "shown: isShown, active: scenePhase == .active) }")
    # Get the Album's own three: the phone's button's, and the Mac's desk's
    assert "if download(page) != nil, server.access.can(.request), reachability.online { Button { get(page) }" in view
    assert ("canGet: download(page) != nil, allowed: server.access.can(.request), online: reachability.online,"
            in view)
    assert "if desk.canGet && desk.allowed && desk.online {" in code("Mac/Search/MacGetPage.swift")
    # any Sources started spends it - the wish's, or Get the Album's by hand - once there is a Get to start
    get = body(view, "private func get(_ page: GroupPage) {")
    assert get.index("guard let release = download(page), let pressing = chosen(page) else { return }") \
        < get.index("navigation.getStarted(on: route)") < get.index("if Platform.mac {")
    assert get.endswith("if Platform.mac { navigation.getSources(request, from: route) } else { getting = request } }")
    # no timer, no sleep, no delay on the way to the sheet or the dock
    for part in (starts, get):
        assert not re.search(r"sleep|asyncAfter|Timer|DispatchQueue|Task\s*\{", part), part
    on = view[view.index(".onChange(of: wishStarts(page)"):]
    on = on[:on.index("}", on.index("if starts")) + 1]
    assert not re.search(r"sleep|asyncAfter|Timer|DispatchQueue|Task", on), on


# ----------------------------------------------------------------------------- the rows: Get apart from the rest

def test_the_macs_get_button_carries_the_wish_and_the_rows_own_action_opens():
    screen = code(SCREEN)
    assert screen.count("search.open(group, get: action == .get) })") == 1
    #? (A4a) a song's album opened through the song's doors (SongDoors) the environment hands the rows
    assert screen.count("doors.openSongAlbum(song, album, get: action == .get) })") == 2
    assert ("indented: true) { (action: SearchTable.Action) -> Void in "
            "doors.openSongAlbum(song, album, get: action == .get) })") in screen
    # (U8a's fix round) the song's own row on the Mac: its button its named album's Get, with Sources starting
    head = body(screen, "@ViewBuilder private func head(open: Bool) -> some View {")
    assert ("disclosure: (open, { doors.toggleSong(song.key) })) { (action: SearchTable.Action) in "
            "if let named { doors.openSongAlbum(song, named, get: action == .get) } })") in head
    # every Mac row's closure reads its action: none of the four that open an album you don't have ignores it
    assert len(re.findall(r"openSongAlbum\([^)]*\bget: action == \.get\)", screen)) == 3
    row = body(code(MAC_SEARCH), "struct MacSearchRow<Name: View>: View {")
    # the button and VoiceOver's named actions are each action's own; the double-click, Return and VoiceOver's default
    # are the row's own action - a Get's opening the page alone
    assert "private func main() { guard !disabled, let own = SearchTable.opening(actions) else { return } act(own) }" in row
    assert "Button { act(action) } label: {" in row
    assert "ForEach(actions, id: \\.self) { (action: SearchTable.Action) in Button(action.spoken(title)) { act(action) } }" in row
    assert ".accessibilityAction { main() }" in row and row.count("main()") == 4


def test_the_phones_get_is_its_own_button_over_the_row_its_look_and_height_as_before():
    screen = code(SCREEN)
    get = body(screen, "private func withGet<Row: View>(")
    assert get == (
        "private func withGet<Row: View>(_ face: Row, first: SearchTable.Action?, busy: Bool, disabled: Bool, "
        "get: @escaping () -> Void) -> some View { "
        "let gets: Bool = !busy && first == .get "
        "return face .accessibilityActions { if gets && !disabled { "
        "Button(SearchTable.Action.get.spoken(row.title), action: get) } } "
        ".overlay(alignment: .trailing) { if gets { Button(action: get) { trailing(.get) "
        ".frame(minWidth: DWLook.here.target, minHeight: DWLook.here.target, alignment: .trailing) "
        ".contentShape(Rectangle()) } .buttonStyle(.plain) .disabled(disabled) .accessibilityHidden(true) } } }")
    # the word's place held in the row as it was drawn, so nothing moves; the word is the button's
    face = body(screen, "private func archiveFace(_ group: String, _ line: SearchList.Line, busy: Bool, "
                        "first: SearchTable.Action?) -> some View {")
    assert ("if busy { ProgressView() .accessibilityHidden(true) } else if first == .get { "
            "trailing(.get) .hidden() } else { trailing(first) }") in face
    assert ".padding(.vertical, 8) .lookHeight(DWLook.here.tallRowHeight) .contentShape(Rectangle())" in face
    # (U8a's fix round) the row's buttons worked out once for each draw, by the row, and handed to its face and its Get
    assert "actions()" not in get and "actions()" not in face
    for row in (body(screen, "@ViewBuilder private func groupRow("), body(screen, "@ViewBuilder private func songAlbumRow(")):
        phone = row[row.index("} else {"):]
        assert phone.count("actions()") == 1 and "let first: SearchTable.Action? = actions().first" in phone, phone
    # the row's tap opens the page alone; only Get carries the wish - the album row's and Top results' song album's
    for opens, gets in (("search.open(group)", "search.open(group, get: true)"),
                        ("doors.openSongAlbum(song, album)", "doors.openSongAlbum(song, album, get: true)")):
        assert f"let opens = Button {{ {opens} }} label: {{" in screen, opens
        assert (f"withGet(opens, first: first, busy: busy, disabled: busy || !reachability.online) {{ {gets} }}"
                in screen), gets
    assert screen.count("withGet(opens,") == 2 and screen.count("get: true") == 2
    # a song's albums under its triangle draw no Get word on the phone: their tap opens the page alone
    song = body(screen, "private struct SongAlbumRow: View {")
    assert "Button { doors.openSongAlbum(song, album) } label: { phoneFace(line, busy: busy) }" in song
    assert "withGet" not in song and "get: true" not in song
    # the 44 is the look's target, never a number of its own
    assert re.search(r"\b44\b", get) is None
