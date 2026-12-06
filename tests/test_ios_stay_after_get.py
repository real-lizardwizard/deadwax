"""
After a Get, the page stays (U8e - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)"; deadwax-plans/u8-build.md
"Q20 answered: James chose B1", the spec - James, 5 Dec: "Stay on the page" - and "U8e's fix round, as ruled after the
review of fe9db434"):

- A card's Get, a pick made for you or a Join closes Sources - the phone's sheet goes, the Mac's dock Get ends - and
  the album's page stays in front. Nothing moves: no tab, no stack (B1; never B2, the page is never popped or
  replaced). Until U8e both devices showed Requests' root (`showRequestsRoot`), which nothing calls now.
- (The fix round) A card's Get or a pick is said by the app's notice - PlayerModel.say, the capsule and its one
  announcement - in Core's RequestWords.gotten, the web's words since 2.1.75 (lib/requestsView.ts `gotWords`): the
  phone's once the sheet has gone, the Mac's as the dock's Get ends. A Join says none: its box has said "Joined - it's
  in your Requests.".
- (The fix round) A Get deadwax refuses, or that fails (a 409, a 502), says RequestWords.didntStart the same way, from
  the one path where its row turns "didn't start" - wherever the person is, but Requests' root, and never for a manual
  search's (RequestWords.refusalSaid). On the phone, a refusal landing before the sheet has gone means no "on its way"
  after it. An unanswered Get says nothing more.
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
MAC_TAB = "Mac/Search/MacSourcesTab.swift"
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
    # the same sentence as the web's notice, once main's 2.1.75 is on this branch (lib/requestsView.ts gotWords) - until
    # then RequestsTests.aGetSaysTheAlbumIsOnItsWayAndInRequests holds the words as main has them at dc2b1638
    web = (REPO / "ui" / "src" / "lib" / "requestsView.ts").read_text(encoding="utf-8")
    if "export function gotWords(" in web:
        assert "is on its way - it's in Requests`" in web and "\"It's on its way - it's in Requests\"" in web
    # both devices say "on its way" with Core's word, a refusal only RequestsModel says, and nothing else says either
    assert using("RequestWords.gotten(") == sorted([GROUP, MAC_TAB])
    assert using("RequestWords.refusalSaid(") == [MODEL]
    assert using("RequestWords.didntStart(") == []


def web_function(text: str, name: str) -> str:
    """One exported function of a web module, from its `export function` line to its closing brace at the margin."""
    start = text.index(f"export function {name}(")
    return text[start:text.index("\n}\n", start) + 2]


def test_the_refusal_words_are_the_webs_character_for_character():
    """main's 2.1.77 (e1d6de44) says the same line on the web (lib/requestsView.ts `notStartedWords`): held to it here
    once it is on this branch - until then this skips, and RequestsTests.aRefusedGetSaysItDidntStartAndWhereToLook holds
    the words as main has them."""
    web = (REPO / "ui" / "src" / "lib" / "requestsView.ts").read_text(encoding="utf-8")
    if "export function notStartedWords(" not in web:
        pytest.skip("main's 2.1.77 (notStartedWords) isn't merged into this branch yet")
    said = web_function(web, "notStartedWords")
    # the title trimmed, then the same two sentences as Core's didntStart
    assert "const title = album.trim()" in said
    assert "return title ? `${title} didn't start - see Requests` : \"It didn't start - see Requests\"" in said


def test_the_notice_is_the_players_own_say_and_the_player_is_as_it_was():
    """The capsule and its one announcement (PlayerModel.say), called - never changed: its body is held here as the
    round relies on it (and the report shows PlayerModel.swift's hash unchanged)."""
    player = code(PLAYER)
    assert body(player, "func say(_ words: String) {") == (
        "func say(_ words: String) { noticeShown += 1 let shown = noticeShown notice = words Notice.announce(words) "
        "Task { try? await Task.sleep(for: .seconds(Notice.seconds)) if shown == noticeShown { notice = nil } } }")
    # the phone's after the sheet, the Mac's as the dock's Get ends, a refusal's through RequestsModel's hook
    assert code(GROUP).count("player.say(") == 1 and code(MAC_TAB).count("player.say(") == 1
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
    # the Sources sheet's hand-overs: only while it still shows this Get - a Join's closes it and says nothing; a card's
    # Get's or a pick's keeps the words, and the Get's row, for once it has gone
    assert ("SourcesSheet(request: request, onJoined: { guard getting?.id == request.id else { return } getting = nil }) "
            "{ guard getting?.id == request.id else { return } "
            "queued = Gotten(words: RequestWords.gotten(request.release.album), row: requests.lastAsked) "
            "getting = nil }") in view
    assert "@State private var queued: Gotten?" in view
    assert "private struct Gotten { let words: String let row: String? }" in view
    # once it has gone: the notice, unless the Get was refused meanwhile - and nothing moved: no tab, no stack
    dismissed = after(view, "}), onDismiss: {")
    assert dismissed == ("{ guard let gotten = queued else { return } queued = nil "
                         "if let row = gotten.row, requests.refused(row) { return } player.say(gotten.words) }")
    assert "navigation" not in dismissed
    assert "showRequestsRoot" not in view


def test_the_macs_dock_get_ends_and_the_page_stays_in_front():
    routes = code(ROUTES)
    queued = body(routes, "func sourcesQueued(_ id: Int) -> Bool {")
    assert queued == ("func sourcesQueued(_ id: Int) -> Bool { guard macSources?.request.id == id else { return false } "
                      "endSources() return true }")
    # the dock's Sources tab hands over to it alone, as before - a Join saying nothing more, a Get or a pick the notice,
    # only when it ended the dock's Get
    assert ("SourcesPage(request: get.request, pushed: false, kept: get.choices, onJoined: { "
            "navigation.sourcesQueued(get.request.id) }) { guard navigation.sourcesQueued(get.request.id) else { return } "
            "player.say(RequestWords.gotten(get.request.release.album)) }") in code(MAC_TAB)
    # the Get's end is the dock's own as before: its search let go, Sources gone with it (MacDock.kept) - no tab jumped to
    assert body(routes, "func endSources() {") == (
        "func endSources() { guard let ended = macSources else { return } macSources = nil ended.request.search.close() }")


def test_a_join_from_choose_a_source_says_no_on_its_way():
    """(The fix round, finding 3) Its box's "Joined - it's in your Requests." is the confirmation."""
    page = code(SHEET)
    join = body(page, "private func join(_ jobId: Int, release: GetRelease) async throws {")
    assert join.endswith("(onJoined ?? onQueued)() }")
    # a Get or a pick hands over through onQueued, a Join through onJoined where the opener gives one - nothing else
    assert page.count("onQueued()") == 1 and page.count("(onJoined ?? onQueued)()") == 1
    get = body(page, "private func get(_ candidate: Candidate, release: GetRelease, shown: [Candidate]) -> Bool {")
    assert "onQueued()" in get and "onJoined" not in get
    assert "var onJoined: (() -> Void)? = nil" in page and page.count("var onJoined: (() -> Void)? = nil") == 2
    assert "SourcesPage(request: request, pushed: false, onJoined: onJoined, onQueued: onQueued)" in page
    # the openers' Joins: no words kept, no notice
    view = code(GROUP)
    joined = after(view, "SourcesSheet(request: request, onJoined: {")
    assert "queued" not in joined and "RequestWords" not in joined and "say" not in joined
    tab = code(MAC_TAB)
    joined = after(tab, "kept: get.choices, onJoined: {")
    assert joined == "{ navigation.sourcesQueued(get.request.id) }"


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
        "watching: self.watching) if let said { self.notice?(said) } }")
    # said once: the one call in the model, and "on its way" never from it
    assert model.count("notice?(") == 1 and "RequestWords.gotten" not in model


def test_the_phone_never_says_on_its_way_after_a_refusal_already_said():
    """A 409 can land before the phone's sheet has gone: its notice said, the sheet's going then says nothing."""
    model = code(MODEL)
    enqueue = body(model, "func enqueue(_ body: EnqueueBody) -> Bool {")
    assert ('pendingKeys += 1 let key = "' in enqueue
            and enqueue.index("let key =") < enqueue.index("lastAsked = key") < enqueue.index("withPending("))
    assert "@ObservationIgnored private(set) var lastAsked: String?" in model
    assert "func refused(_ key: String) -> Bool { overlays.refused(key) }" in model
    assert "pendingKeys = 0 lastAsked = nil" in body(model, "func reset() {")
    core = code("RequestOverlays.swift", CORE)
    assert body(core, "public func refused(_ key: String) -> Bool {") == (
        "public func refused(_ key: String) -> Bool { "
        "pending.contains { $0.key == key && $0.error != nil && !$0.mayHaveStarted } }")
    # the Get's row is the one its own tap laid down: onQueued comes in the same tap, nothing awaited between
    get = body(code(SHEET), "private func get(_ candidate: Candidate, release: GetRelease, shown: [Candidate]) -> Bool {")
    assert "await" not in get and get.index("requests.enqueue(") < get.index("onQueued()")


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
    a refusal of its Get is said by its row alone (RequestWords.refusalSaid's `manual`)."""
    screen = code("Requests/RequestsScreen.swift")
    assert "ManualSearchSheet { searching = false }" in screen
    form = code("Get/ManualSearchSheet.swift")
    assert body(form, "private func queued(_ request: GetRequest) {") == (
        "private func queued(_ request: GetRequest) { guard showing, results?.id == request.id else { return } onQueued() }")
    assert "SourcesPage(request: results, pushed: true) {" in form
    mac = code("Mac/Requests/MacRequestsPage.swift")
    assert "SourcesSheet(request: request) { guard getting?.id == request.id else { return } getting = nil }" in mac
    for text in (screen, form, mac):
        for new in ("RequestWords.gotten", "didntStart", "refusalSaid", "downloadsAsked", "Notice.announce", "onJoined",
                    "player.say", "lastAsked"):
            assert new not in text, new
