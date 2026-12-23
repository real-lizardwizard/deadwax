"""
After a Get, the page stays (U8e - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)"; deadwax-plans/u8-build.md
"Q20 answered: James chose B1", the spec - James, 5 Dec: "Stay on the page" - "U8e's fix round, as ruled after the
review of fe9db434" and "U8e's second fix round, as ruled after the review of 319faa30"):

- A card's Get, a pick made for you or a Join closes Sources - the phone's sheet goes, the Mac's dock Get ends - and
  the album's page stays in front. Nothing moves: no tab, no stack (B1; never B2, the page is never popped or
  replaced). Until U8e both devices showed Requests' root (`showRequestsRoot`), which nothing calls now.
- (The fix round) A card's Get or a pick is said by the app's notice - PlayerModel.say, the capsule and its one
  announcement - in Core's RequestWords.gotten, the web's words since 2.1.75 (lib/requestsView.ts `gotWords`): the
  phone's once the sheet has gone, the Mac's as the dock's Get ends. The Mac's Join says nothing after its box's
  "Joined - it's in your Requests."; (the second fix round) the phone's notice says those words once the sheet has
  gone - (the third commit) its box silent then, reading the hold.
- (The fix round) A Get deadwax refuses, or that fails (a 409, a 502), says RequestWords.didntStart the same way, from
  the one path where its row turns "didn't start" - wherever the person is, but Requests' root, and never for a manual
  search's (RequestWords.refusalSaid). An unanswered Get says nothing more.
- (The second fix round) What the phone's sheet hands over is held by RequestsModel (Core's SheetHold) until the sheet
  has gone, and its one line said then: a Get refused during the slide "didn't start" (the notice holding back), else
  "on its way" - a refusal after that the notice's, as on the Mac. Cleared on reset.
- The page's line of what deadwax already has is asked again once deadwax has ANSWERED the Get or the Join
  (RequestsModel.downloadsAsked, beside `filed`) - and (the fix round) once a look finds the job of a Get whose answer
  never came - so it says the download is yours; its change is said at low priority, after the notice, never over it.
- A manual search is as it was: it is on Requests already, and none of its paths changed.

The app's Swift read as text, as the other look tests read it.
"""

import importlib.util
import re
from pathlib import Path

import pytest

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
#? (Mac Sources on the page, S3) the Mac's Get on its page - the album's and Requests' - where the dock's Sources tab
#? (MacSourcesTab) had it: its hand-overs, its notice and what it never holds moved here with it
MAC_TAB = "Mac/Search/MacGetSources.swift"
SHEET = "Get/SourcesSheet.swift"
PLAYER = "Models/PlayerModel.swift"
APP_ROOT = "DeadwaxApp.swift"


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


def using(name: str) -> list[str]:
    """The app's Swift files whose code says `name`."""
    return sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                  if name in code(path.relative_to(APP).as_posix()))


# ----------------------------------------------------------------------------- the words

def test_the_notice_says_the_webs_words_from_core():
    words = worded("Requests.swift", CORE)
    assert body(words, "public static func gotten(_ album: String) -> String {") == (
        'public static func gotten(_ album: String) -> String { '
        'let title = album.trimmingCharacters(in: .whitespacesAndNewlines) '
        'return title.isEmpty ? "It\'s on its way - it\'s in Requests" : "\\(title) is on its way - it\'s in Requests" }')
    # (the fix round) a refusal's words, and when they are said: anywhere but Requests' root, never a manual search's
    assert body(words, "public static func didntStart(_ album: String) -> String {") == (
        'public static func didntStart(_ album: String) -> String { '
        'let title = album.trimmingCharacters(in: .whitespacesAndNewlines) '
        'return title.isEmpty ? "It didn\'t start - see Requests" : "\\(title) didn\'t start - see Requests" }')
    assert body(words, "public static func refusalSaid(_ album: String, manual: Bool, watching: Watching) -> String? {") == (
        "public static func refusalSaid(_ album: String, manual: Bool, watching: Watching) -> String? { "
        "manual || watching == .requests ? nil : didntStart(album) }")
    # the Mac says "on its way" with Core's word, a refusal only RequestsModel says, and nothing else in the app says
    # either - (the second fix round) the phone's sheet's line is Core's SheetHold.gone, which says both
    # ((Mac Sources on the page, S1) the album page's Get's own page, and the dock's, a manual search's - (S3) one
    # page for both since)
    assert using("RequestWords.gotten(") == [MAC_TAB]
    assert using("RequestWords.refusalSaid(") == [MODEL]
    assert using("RequestWords.didntStart(") == []
    hold = worded("RequestOverlays.swift", CORE)
    assert ("case .get(let row, let album): return refused(row) ? RequestWords.didntStart(album) : "
            "RequestWords.gotten(album) case .joined: return StoreWords.joined") in hold


def web_function(text: str, name: str) -> str:
    """One exported function of a web module, from its `export function` line to its closing brace at the margin."""
    start = text.index(f"export function {name}(")
    return text[start:text.index("\n}\n", start) + 2]


def branch_version() -> tuple[int, int, int]:
    """This branch's version (src/__init__.py `__version__`): main's, as last merged here."""
    found = re.search(r'^__version__ = "(\d+)\.(\d+)\.(\d+)', (REPO / "src" / "__init__.py").read_text(encoding="utf-8"),
                      re.M)
    assert found, "src/__init__.py's __version__"
    return (int(found[1]), int(found[2]), int(found[3]))


def web_words(name: str, since: tuple[int, int, int]) -> str:
    """(The second fix round) The web's `name` (lib/requestsView.ts) once main's `since` is merged into this branch -
    keyed on the version, not on finding it, so a rename on main fails here and never skips. Before `since`: a skip,
    the words held by Core's own tests."""
    if branch_version() < since:
        pytest.skip(f"main's {'.'.join(map(str, since))} ({name}) isn't merged into this branch yet")
    web = (REPO / "ui" / "src" / "lib" / "requestsView.ts").read_text(encoding="utf-8")
    assert f"export function {name}(" in web, f"main's {name} is gone from lib/requestsView.ts - follow it, don't skip"
    return web_function(web, name)


def assert_got_words(said: str) -> None:
    # the title trimmed, then the same two sentences as Core's gotten
    assert "const title = album.trim()" in said
    assert "return title ? `${title} is on its way - it's in Requests` : \"It's on its way - it's in Requests\"" in said


def assert_not_started_words(said: str) -> None:
    # the title trimmed, then the same two sentences as Core's didntStart
    assert "const title = album.trim()" in said
    assert "return title ? `${title} didn't start - see Requests` : \"It didn't start - see Requests\"" in said


def test_the_on_its_way_words_are_the_webs_character_for_character():
    """main's 2.1.75 says "on its way" on the web (lib/requestsView.ts `gotWords`): held to it here once merged - until
    then RequestsTests.aGetSaysTheAlbumIsOnItsWayAndInRequests holds the words as main has them."""
    assert_got_words(web_words("gotWords", (2, 1, 75)))


def test_the_refusal_words_are_the_webs_character_for_character():
    """main's 2.1.77 (e1d6de44) says the same line on the web (lib/requestsView.ts `notStartedWords`): held to it here
    once merged - until then RequestsTests.aRefusedGetSaysItDidntStartAndWhereToLook holds the words as main has them."""
    assert_not_started_words(web_words("notStartedWords", (2, 1, 77)))


def test_the_notice_is_the_players_own_say_and_the_player_is_as_it_was():
    """The capsule and its one announcement (PlayerModel.say), called - never changed: its body is held here as the
    round relies on it (and the report shows PlayerModel.swift's hash unchanged)."""
    player = code(PLAYER)
    assert body(player, "func say(_ words: String) {") == (
        "func say(_ words: String) { noticeShown += 1 let shown = noticeShown notice = words Notice.announce(words) "
        "Task { try? await Task.sleep(for: .seconds(Notice.seconds)) if shown == noticeShown { notice = nil } } }")
    # the phone's once the sheet has gone, the Mac's as the dock's Get ends, a refusal's through RequestsModel's hook
    # - and (F4c) the Mac's other one, of a copy asked for to replace yours: what RequestsModel says of it
    assert code(GROUP).count("player.say(") == 1 and code(MAC_TAB).count("player.say(") == 2
    assert "if let line = requests.sheetGone() { player.say(line) }" in code(MAC_TAB)
    assert "requests.notice = { [weak player] (words: String) -> Void in player?.say(words) }" in code(APP_ROOT)
    model = code(MODEL)
    assert "@ObservationIgnored var notice: ((String) -> Void)?" in model
    assert "player" not in model and model.count("notice?(") == 1
    # never VoiceOver alone any more: Core's words go through the notice, on either device
    for name in (GROUP, ROUTES, MAC_TAB, MODEL):
        text = code(name)
        assert "Notice.announce(RequestWords" not in text and "Notice.announce(gotten" not in text, name


# ----------------------------------------------------------------------------- the page stays

def test_the_phones_sheet_goes_and_the_page_stays_in_front():
    view = code(GROUP)
    # the Sources sheet's hand-overs: only while it still shows this Get - (the second fix round) a Join, or a card's
    # Get's or a pick's row with its album, held by RequestsModel until the sheet has gone
    assert ("SourcesSheet(request: request, onJoined: { guard getting?.id == request.id else { return } "
            "requests.holdJoin() getting = nil }) "
            "{ guard getting?.id == request.id else { return } requests.holdGet(request.release.album) "
            "getting = nil }") in view
    # nothing of it kept on the page, where a reset couldn't clear it
    for kept in ("queued", "Gotten", "lastAsked", "requests.refused("):
        assert kept not in view, kept
    # once it has gone: its one line, by the notice - and nothing moved: no tab, no stack
    dismissed = after(view, "}), onDismiss: {")
    assert dismissed == "{ if let line = requests.sheetGone() { player.say(line) } }"
    assert "navigation" not in dismissed
    assert "showRequestsRoot" not in view


def test_the_macs_dock_get_ends_and_the_page_stays_in_front():
    routes = code(ROUTES)
    queued = body(routes, "func sourcesQueued(_ id: Int) -> Bool {")
    #? (U8d) a download asked for (`got`, a manual search's words emptied), and true - the notice - for a page's Get
    #? alone: a manual search's is on Requests' root, its row saying it (tests/test_ios_manual_search.py)
    assert queued == ("func sourcesQueued(_ id: Int) -> Bool { guard let get = macSources, get.request.id == id else "
                      "{ return false } endSources(got: true) return get.from != .requests }")
    # the dock's Sources tab hands over to it alone, as before - a Join saying nothing more, a Get or a pick the notice,
    # only when it ended the dock's Get - ((S3) the page's Sources, the album's and Requests', since)
    assert ("SourcesPage(request: get.request, kept: get.choices, onPage: true, onJoined: { "
            "navigation.sourcesQueued(get.request.id) }, list:") in code(MAC_TAB)
    #? (F4c) after a copy to replace one, whose line is the one held since its press (test_ios_find_another_ask.py)
    assert ("return } guard navigation.sourcesQueued(get.request.id) else { return } "
            "player.say(RequestWords.gotten(get.request.release.album)) }") in code(MAC_TAB)
    # the Get's end is the dock's own as before: its search let go - ((S3) its tabs with it) - no tab jumped to
    #? (U8d) and a manual search's end said to Requests' toolbar (`manualOver`) - a page's says nothing
    assert body(routes, "func endSources() {") == "func endSources() { endSources(got: false) }"
    assert body(routes, "private func endSources(got: Bool) {") == (
        "private func endSources(got: Bool) { guard let ended = macSources else { return } macSources = nil "
        #? (F4c) and Find Another Copy's own page goes with its Get, the page under it in front again
        "ended.request.search.close() manualOver(ended, got: got) "
        "if case .page(let page) = ended.from { leaveAnother(page) } }")
    assert body(routes, "private func manualOver(_ get: MacSourcesGet, got: Bool) {") == (
        "private func manualOver(_ get: MacSourcesGet, got: Bool) { guard get.from == .requests else { return } "
        "manualEnded = ManualGetEnded(count: manualEnded.count + 1, got: got) }")


def test_a_join_from_choose_a_source_says_no_on_its_way():
    """(The fix round, finding 3) Its box's "Joined - it's in your Requests." is the confirmation - (the second fix
    round) on the phone said by the notice once the sheet has gone ((the third commit) the box silent then); on the
    Mac, its box's alone."""
    page = code(SHEET)
    join = body(page, "private func join(_ jobId: Int, release: GetRelease) async throws {")
    assert join.endswith("(onJoined ?? onQueued)() }")
    # a Get or a pick hands over through onQueued, a Join through onJoined where the opener gives one - nothing else
    #? (F4c) and once more, a copy to replace one asked for: its question's sheet gone first
    assert page.count("onQueued()") == 2 and page.count("(onJoined ?? onQueued)()") == 1
    assert "private func questionGone() { guard replaced else { return } replaced = false onQueued() }" in page
    get = body(page, "private func get(_ candidate: Candidate, shown: [Candidate]) -> Bool {")
    assert "onQueued()" in get and "onJoined" not in get
    assert "var onJoined: (() -> Void)? = nil" in page and page.count("var onJoined: (() -> Void)? = nil") == 2
    assert "SourcesPage(request: request, onJoined: onJoined, onQueued: onQueued)" in page
    # the phone's Join held, its line its box's words (Core's SheetHold.gone) - never "on its way" - once the sheet has
    # gone; the Mac's says nothing after its box
    view = code(GROUP)
    joined = after(view, "SourcesSheet(request: request, onJoined: {")
    assert joined == "{ guard getting?.id == request.id else { return } requests.holdJoin() getting = nil }"
    assert "func holdJoin() { held.hold(.joined) }" in code(MODEL)
    assert 'public static let joined = "Joined - it\'s in your Requests."' in worded("StoreLine.swift", CORE)
    tab = code(MAC_TAB)
    joined = after(tab, "onPage: true, onJoined: {")
    assert joined == "{ navigation.sourcesQueued(get.request.id) }"


def test_the_box_says_its_done_words_unless_the_phones_sheet_is_handing_a_join_over():
    """(The third commit) StoreActionButton reads the hold in the turn its `act` returns: a Join the phone's sheet has
    just held (holdJoin, inside `act`) is the notice's once the sheet has gone, so the box says nothing; a Join answering
    after a swipe (nothing held), the Mac's (its dock never holds), the album line's own and every Add are the box's.
    Core's GetTests.theBoxSaysItsDoneWordsUnlessTheSheetIsHandingAJoinOver holds the rule over each case."""
    box = code("Get/StoreLineView.swift")
    button = body(box, "private struct StoreActionButton: View {")
    assert "@Environment(RequestsModel.self) private var requests" in button
    # the one change to the button: the done words' post, everything else in its tap as it was
    assert body(button, "private func tap() {") == (
        "private func tap() { guard phase == .idle, live else { return } phase = .busy refused = nil unanswered = false "
        "Task { do { try await act() phase = .done if requests.held.handed != .joined { Notice.announce(words.done) } } "
        "catch { phase = .idle guard !APIFailure.isCancellation(error) else { return } "
        "if RequestOverlays.unanswered(error) { unanswered = true Notice.announce(words.unanswered) } "
        "else { refused = error Notice.announce(ErrorWords.of(error, admin: server.access.seesDetail).said) } } } }")
    assert button.count("requests") == 2
    # held in `act`, in the same turn: SourcesPage's join hands over with nothing awaited after deadwax's answer, and
    # GroupView's onJoined holds only while its sheet still shows the Get - a Join answering after a swipe holds nothing
    join = body(code(SHEET), "private func join(_ jobId: Int, release: GetRelease) async throws {")
    assert join.endswith("} (onJoined ?? onQueued)() }") and join.count("await") == 2
    assert after(code(GROUP), "SourcesSheet(request: request, onJoined: {") == (
        "{ guard getting?.id == request.id else { return } requests.holdJoin() getting = nil }")
    # nothing else holds a Join: not the Mac's dock, not the album line's Join, not an Add
    assert using("holdJoin()") == sorted([GROUP, MODEL]) and code(GROUP).count("holdJoin()") == 1
    assert "hold" not in code(MAC_TAB)
    # RequestsModel is in the environment wherever the box is drawn: its two hosts read it themselves, and the album
    # line is drawn inside GroupView's own tree on both devices (the phone's page, MacGetPage through `desk`)
    assert using("StoreLineView(") == sorted([SHEET, GROUP])
    for host in (SHEET, GROUP):
        assert "@Environment(RequestsModel.self) private var requests" in code(host), host
    assert "case line(StoreLineView)" in code(GROUP)
    assert "case .line(let line): line" in code("Mac/Search/MacGetPage.swift")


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


# ----------------------------------------------------------------------------- a refusal, said once

def test_a_refusal_is_said_once_where_its_row_turns_didnt_start_and_a_success_never():
    """A 409 and a 502 both come to the one branch where the row turns "didn't start" (Core's RequestOverlays.unanswered
    is false for both - GetTests.onlyAnAnswerThatNeverCameIsUnansweredRatherThanRefused); an unanswered Get returns
    before it, and an answered one never reaches the catch."""
    model = code(MODEL)
    enqueue = body(model, "func enqueue(_ body: EnqueueBody) -> Bool {")
    answered, failed = enqueue.split("} catch {", 1)
    for said in ("notice", "refusalSaid", "didntStart", "gotten"):
        assert said not in answered, said
    unanswered, refused = failed.split("self.giveUp(key, asked: asked) return }", 1)
    assert "notice" not in unanswered and "refusalSaid" not in unanswered
    assert refused.startswith(
        " let words = ErrorWords.of(error, admin: true, service: .downloads, failed: RequestWords.enqueueBroke) "
        "self.overlays = self.overlays.settlePending(key, .refused(error: words.text, detail: words.detail)) "
        "self.redraw() let said = RequestWords.refusalSaid(body.release.album, manual: body.release.manual, "
        "watching: self.watching) if let said, self.held.saysRefusalNow(key) { self.notice?(said) } }")
    # said once: the one call in the model, and "on its way" never from it
    assert model.count("notice?(") == 1 and "RequestWords.gotten" not in model


def test_the_phones_sheet_holds_its_get_until_it_has_gone():
    """(The second fix round) A 409 usually lands inside the phone's sheet's slide, where VoiceOver's focus moving
    would cut a line off: the Get the sheet handed over is held (RequestsModel.held, Core's SheetHold), the refusal's
    notice holds back for its row, and once the sheet has gone its one line is said - "didn't start" if refused by
    then, else "on its way". The orders themselves are GetTests' (linesOfOneGet)."""
    model = code(MODEL)
    enqueue = body(model, "func enqueue(_ body: EnqueueBody) -> Bool {")
    assert ('pendingKeys += 1 let key = "' in enqueue
            and enqueue.index("let key =") < enqueue.index("lastAsked = key") < enqueue.index("withPending("))
    assert "@ObservationIgnored private(set) var lastAsked: String?" in model
    assert "@ObservationIgnored private(set) var held = SheetHold()" in model
    assert body(model, "func holdGet(_ album: String) {") == (
        "func holdGet(_ album: String) { guard let lastAsked else { return } "
        "held.hold(.get(row: lastAsked, album: album)) }")
    assert body(model, "func sheetGone() -> String? {") == (
        "func sheetGone() -> String? { held.gone(refused: { (key: String) -> Bool in self.overlays.refused(key) }) }")
    # cleared on reset: a held Get's row can't match a new row's key once pendingKeys restarts
    assert "pendingKeys = 0 lastAsked = nil held = SheetHold()" in body(model, "func reset() {")
    # held, let go and read nowhere else
    assert model.count("held.hold(") == 2 and model.count("held.gone(") == 1 and model.count("held = SheetHold()") == 2
    assert model.count("held.saysRefusalNow(") == 1
    assert "func refused(" not in model
    #? (F4c) and a copy to replace one, held from its question's red button in Sources itself, its line said as the phone's
    #? sheet over any page has gone, and on the Mac as the question has - never a Join, which it hasn't
    another = "Get/FindAnother.swift"
    for name, more in (("holdGet(", [SHEET]), ("holdJoin()", []), ("sheetGone()", [another, MAC_TAB])):
        assert using(name) == sorted([GROUP, MODEL] + more), name
    core = code("RequestOverlays.swift", CORE)
    assert body(core, "public func refused(_ key: String) -> Bool {") == (
        "public func refused(_ key: String) -> Bool { "
        "pending.contains { $0.key == key && $0.error != nil && !$0.mayHaveStarted } }")
    assert body(core, "public func saysRefusalNow(_ key: String) -> Bool {") == (
        "public func saysRefusalNow(_ key: String) -> Bool { if case .get(let row, _) = handed { return row != key } "
        "return true }")
    assert body(core, "public mutating func gone(refused: (String) -> Bool) -> String? {").startswith(
        "public mutating func gone(refused: (String) -> Bool) -> String? { guard let handed else { return nil } "
        "self.handed = nil switch handed {")
    # the Get's row is the one its own tap laid down: onQueued comes in the same tap, nothing awaited between
    #? (F4c) through `send`, the one place a download is asked for, which a copy to replace one goes through too
    get = body(code(SHEET), "private func get(_ candidate: Candidate, shown: [Candidate]) -> Bool {")
    assert "await" not in get and get.index("send(body)") < get.index("onQueued()")
    send = body(code(SHEET), "private func send(_ body: EnqueueBody) -> Bool {")
    assert "await" not in send and "guard requests.enqueue(body) else {" in send
    # the Mac's dock has no slide, and holds nothing
    assert "hold" not in code(MAC_TAB) and "hold" not in body(code(ROUTES), "func sourcesQueued(_ id: Int) -> Bool {")


# ----------------------------------------------------------------------------- the line says it's yours

def test_the_line_is_asked_again_once_deadwax_has_answered_the_get_or_the_join():
    view = code(GROUP)
    assert ("StoreAsk(pressing: page.chosenId, filed: requests.filed, asked: requests.downloadsAsked, "
            "changed: changed, shown: storeShown, online: reachability.online, person: server.person)") in view
    ask = body(view, "private struct StoreAsk: Equatable {")
    assert "let filed: Int let asked: Int let changed: Int" in ask

    model = code(MODEL)
    assert "private(set) var downloadsAsked = 0" in model
    # written in four places only: a Get answered, a Get refused or not answered in time, a Join however it ended, and
    # (the fix round, finding 4) the job of a Get whose answer never came found by a look
    assert model.count("downloadsAsked += 1") == 4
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
    land = body(model, "private func land(_ answer: JobsAnswer) {")
    assert ("let claimed = overlays.claimed(jobs) if claimed != overlays { downloadsAsked += 1 } "
            "overlays = claimed.reconcile(jobs)") in land
    # read by the album you don't have alone
    assert using("downloadsAsked") == sorted([GROUP, MODEL])


def test_the_lines_change_is_said_at_low_priority_and_nothing_elses_priority_moved():
    """(The fix round, finding 3) Posted after whatever is being said - the notice - never cutting it off."""
    view = code(GROUP)
    changed = after(view, ".onChange(of: storeStatus(page)?.title) {")
    assert changed == ("{ _, title in guard let title, isShown else { return } var said = AttributedString(title) "
                       "said.accessibilitySpeechAnnouncementPriority = .low "
                       "AccessibilityNotification.Announcement(said).post() }")
    assert (APP / GROUP).read_text(encoding="utf-8").startswith("import Accessibility\nimport DeadwaxCore\n")
    # the one post whose priority is set anywhere in the app; the notice's own is as it was
    assert using("accessibilitySpeechAnnouncementPriority") == [GROUP]
    assert view.count("accessibilitySpeechAnnouncementPriority") == 1
    notice = code("Shared/Notice.swift")
    assert body(notice, "static func announce(_ words: String) {") == (
        "static func announce(_ words: String) { AccessibilityNotification.Announcement(words).post() }")


# ----------------------------------------------------------------------------- a manual search, as it was

def test_a_manual_search_is_as_it_was():
    """It is on Requests already: its sheet closes onto Requests on both devices, as before, and says nothing new - and
    a refusal of its Get is said by its row alone (RequestWords.refusalSaid's `manual`). (U8c) On a phone the sheet is
    Choose a Source itself, from Requests' boxes, where A1's form pushed the page: a Get closes it as the form's did, and
    empties the boxes - still no hold, no notice, no Join of its own. (U8d) On the Mac its results are the side panel's
    Sources, Requests' root staying in front: a Get ends that Get as a page's does, but `sourcesQueued` is false for it,
    so the dock's tab says no "on its way" - nothing beyond the row, as before."""
    screen = code("Requests/RequestsScreen.swift")
    assert ("SourcesSheet(request: request) { guard results?.id == request.id else { return } words.ended(got: true) "
            "results = nil }") in screen
    assert not (APP / "Get" / "ManualSearchSheet.swift").exists()
    mac = code("Mac/Requests/MacRequestsPage.swift")
    assert "navigation.getManual(GetRequest(id: GetRequest.numbered()," in mac and "SourcesSheet(" not in mac
    assert body(code(ROUTES), "func sourcesQueued(_ id: Int) -> Bool {").endswith("return get.from != .requests }")
    assert "guard navigation.sourcesQueued(get.request.id) else { return } player.say(" in code(MAC_TAB)
    for text in (screen, mac):
        for new in ("RequestWords.gotten", "didntStart", "refusalSaid", "downloadsAsked", "onJoined",
                    "player.say", "lastAsked", "holdGet", "holdJoin", "sheetGone", "SheetHold"):
            assert new not in text, new
        #? (F4c) the one line either page announces is Replace anyway's question, as it takes its buttons' place
        assert text.count("Notice.announce(") == text.count("Notice.announce(ReplaceCopy.replaceAnywayQuestion)") == 1
