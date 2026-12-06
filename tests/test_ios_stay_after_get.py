"""
After a Get, the page stays (U8e - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)"; deadwax-plans/u8-build.md
"Q20 answered: James chose B1", the spec - James, 5 Dec: "Stay on the page"):

- A card's Get, a pick made for you or a Join closes Sources - the phone's sheet goes, the Mac's dock Get ends - and
  the album's page stays in front. Nothing moves: no tab, no stack, not Now Playing (B1; never B2, the page is never
  popped or replaced). Until U8e both devices showed Requests' root (`showRequestsRoot`), which nothing calls now.
- VoiceOver is told it's on its way and in Requests - Core's RequestWords.gotten, the web's words since 2.1.75
  (lib/requestsView.ts `gotWords`) - the phone's once the sheet has gone, the Mac's as the dock's Get ends.
- The page's line of what deadwax already has is asked again once deadwax has ANSWERED the Get or the Join
  (RequestsModel.downloadsAsked, beside `filed`), so it says the download is yours: asked as the sheet closes it would
  ask before deadwax records the download (only once slskd has taken it), and on the Mac nothing else asks it at all.
- A manual search is as it was: it is on Requests already, and none of its paths changed.

The app's Swift read as text, as the other look tests read it.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_stay_after_get_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")

GROUP = "Search/GroupView.swift"
ROUTES = "Shared/Routes.swift"
MODEL = "Models/RequestsModel.swift"
MAC_TAB = "Mac/Search/MacSourcesTab.swift"
SHEET = "Get/SourcesSheet.swift"


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def code(name: str, root: Path = APP) -> str:
    """Swift as code alone, flat: its comments and its literals' contents blanked."""
    return flat(reader.views((root / name).read_text(encoding="utf-8"))[1])


def worded(name: str, root: Path = APP) -> str:
    """Swift with its comments blanked and its literals kept, flat."""
    return flat(reader.views((root / name).read_text(encoding="utf-8"))[0])


def body(text: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    assert text.count(start) == 1, (start, text.count(start))
    at = text.index(start)
    opened = text.index("{", at)
    return text[at:reader.closing(text, opened) + 1]


def after(text: str, start: str) -> str:
    """The braces' contents that follow `start` (a closure's), by its braces."""
    assert text.count(start) == 1, (start, text.count(start))
    opened = text.index("{", text.index(start) + len(start) - 1)
    return text[opened:reader.closing(text, opened) + 1]


# ----------------------------------------------------------------------------- the words

def test_voiceover_hears_the_webs_words_from_core():
    words = worded("Requests.swift", CORE)
    gotten = body(words, "public static func gotten(_ album: String) -> String {")
    assert gotten == (
        'public static func gotten(_ album: String) -> String { '
        'let title = album.trimmingCharacters(in: .whitespacesAndNewlines) '
        'return title.isEmpty ? "It\'s on its way - it\'s in Requests" : "\\(title) is on its way - it\'s in Requests" }')
    # the same sentence as the web's notice, once main's 2.1.75 is on this branch (lib/requestsView.ts gotWords) - until
    # then RequestsTests.aGetSaysTheAlbumIsOnItsWayAndInRequests holds the words as main has them at dc2b1638
    web = (REPO / "ui" / "src" / "lib" / "requestsView.ts").read_text(encoding="utf-8")
    if "export function gotWords(" in web:
        assert "is on its way - it's in Requests`" in web and "\"It's on its way - it's in Requests\"" in web
    # both devices say it with Core's word, and nothing else says it
    for name in (GROUP, ROUTES):
        assert "RequestWords.gotten(" in code(name), name
    said = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift") if "RequestWords.gotten(" in code(
        path.relative_to(APP).as_posix())]
    assert sorted(said) == sorted([GROUP, ROUTES])


# ----------------------------------------------------------------------------- the page stays

def test_the_phones_sheet_goes_and_the_page_stays_in_front():
    view = code(GROUP)
    # the Sources sheet's hand-over: only while it still shows this Get, the words kept for once it has gone
    assert ("SourcesSheet(request: request) { guard getting?.id == request.id else { return } "
            "queued = RequestWords.gotten(request.release.album) getting = nil }") in view
    assert "@State private var queued: String?" in view
    # once it has gone: VoiceOver told, and nothing moved - no tab, no stack, not Now Playing
    dismissed = after(view, "}), onDismiss: {")
    assert dismissed == "{ guard let gotten = queued else { return } queued = nil Notice.announce(gotten) }"
    assert "navigation" not in dismissed
    assert "showRequestsRoot" not in view


def test_the_macs_dock_get_ends_and_the_page_stays_in_front():
    routes = code(ROUTES)
    queued = body(routes, "func sourcesQueued(_ id: Int) {")
    assert queued == ("func sourcesQueued(_ id: Int) { guard let get = macSources, get.request.id == id else { return } "
                      "endSources() Notice.announce(RequestWords.gotten(get.request.release.album)) }")
    # the dock's Sources tab hands over to it alone, as before
    assert ("SourcesPage(request: get.request, pushed: false, kept: get.choices) { "
            "navigation.sourcesQueued(get.request.id) }") in code(MAC_TAB)
    # the Get's end is the dock's own as before: its search let go, Sources gone with it (MacDock.kept) - no tab jumped to
    assert body(routes, "func endSources() {") == (
        "func endSources() { guard let ended = macSources else { return } macSources = nil ended.request.search.close() }")


def test_nothing_shows_requests_after_a_get_anywhere():
    """B1, never B2: the page is never popped or replaced, and Requests never shown, by a Get. `showRequestsRoot` stays
    for U10 (dead code out last) - but nothing calls it."""
    calls = []
    for path in APP.rglob("*.swift"):
        text = code(path.relative_to(APP).as_posix())
        calls += [path.name] * (text.count("showRequestsRoot(") - text.count("func showRequestsRoot("))
    assert calls == []
    # Sources' own hand-over is the opener's alone: the page never moves anything after a Get
    sheet = code(SHEET)
    for move in ("navigation.", "showRequestsRoot", "backToRoot", "removeLast", ".tab ="):
        assert move not in sheet, move
    tab = code(MAC_TAB)
    assert "showRequestsRoot" not in tab and "removeLast" not in tab


# ----------------------------------------------------------------------------- the line says it's yours

def test_the_line_is_asked_again_once_deadwax_has_answered_the_get_or_the_join():
    view = code(GROUP)
    assert ("StoreAsk(pressing: page.chosenId, filed: requests.filed, asked: requests.downloadsAsked, "
            "changed: changed, shown: storeShown, online: reachability.online, person: server.person)") in view
    ask = body(view, "private struct StoreAsk: Equatable {")
    assert "let filed: Int let asked: Int let changed: Int" in ask

    model = code(MODEL)
    assert "private(set) var downloadsAsked = 0" in model
    # written in three places only: a Get answered, a Get refused or not answered in time, a Join however it ended
    assert model.count("downloadsAsked += 1") == 3
    enqueue = body(model, "func enqueue(_ body: EnqueueBody) -> Bool {")
    tap, asked = enqueue.split("write { [weak self] epoch in", 1)
    # never at the tap: deadwax records the download only once slskd has taken it
    assert "downloadsAsked" not in tap
    answered, failed = asked.split("} catch {", 1)
    assert answered.index("let answer = try await client.enqueue(body)") < answered.index("self.downloadsAsked += 1")
    assert "guard let self, epoch == self.epoch else { return }" in answered.split("self.downloadsAsked += 1")[0]
    assert failed.startswith(" guard let self, epoch == self.epoch, !APIFailure.isCancellation(error) else { return } "
                             "self.downloadsAsked += 1 if RequestOverlays.unanswered(error) {")
    join = body(model, "func join(_ jobId: Int) async throws -> JoinAnswer {")
    assert "defer { if epoch == self.epoch { downloadsAsked += 1 kick() } }" in join
    # read by the album you don't have alone
    readers = [path.name for path in APP.rglob("*.swift")
               if "downloadsAsked" in code(path.relative_to(APP).as_posix())]
    assert sorted(readers) == ["GroupView.swift", "RequestsModel.swift"]


# ----------------------------------------------------------------------------- a manual search, as it was

def test_a_manual_search_is_as_it_was():
    """It is on Requests already: its sheet closes onto Requests on both devices, as before, and says nothing new."""
    screen = code("Requests/RequestsScreen.swift")
    assert "ManualSearchSheet { searching = false }" in screen
    form = code("Get/ManualSearchSheet.swift")
    assert body(form, "private func queued(_ request: GetRequest) {") == (
        "private func queued(_ request: GetRequest) { guard showing, results?.id == request.id else { return } onQueued() }")
    mac = code("Mac/Requests/MacRequestsPage.swift")
    assert "SourcesSheet(request: request) { guard getting?.id == request.id else { return } getting = nil }" in mac
    for text in (screen, form, mac):
        assert "RequestWords.gotten" not in text and "downloadsAsked" not in text and "Notice.announce" not in text
