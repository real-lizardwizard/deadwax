"""
Find Another Copy's button, Sources in its other mode, and the one question before a Get, in the apps (F4c - notes/ios.md
"Find Another Copy, the ask (F4c)"), read from the apps' own source. It ends in a person's songs being deleted with no
undo, so what is held here is that there is ONE way to ask for it:

- ONE CHOKE POINT: every download the apps ask for goes through one function of Sources, to RequestsModel.enqueue, and a
  replace's body is made only by Core from a question's one consent (SourcesFind.swift; FindAnotherCopyTests holds what
  each of those types refuses);
- NO WAY ROUND IT: no menu, no double-click, no VoiceOver action, no retry sends one; a search for another copy stays one;
- WHERE IT IS OFFERED: six places, for who may, never inside a row's own press;
- THE QUESTION: Cancel is what the keys press, and the red button has none.

What the apps send is held to the routes' own models. The rules and words are the web's, held case for case by
Fixtures/requests/replace-vectors.json (ios/scripts/export-replace-vectors.cjs).
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src.routes import download as download_route  # noqa: E402
from tests.test_ios_contract import CORE, fields, struct_in  # noqa: E402
from tests.test_ios_requests_look import APP, bare, body, core, flat, kept, source  # noqa: E402

FIND = "SourcesFind.swift"
SHEET = "Get/SourcesSheet.swift"
ASK = "Get/ReplaceCopySheet.swift"
BUTTON = "Get/FindAnother.swift"
SEARCH = "Models/SourcesSearch.swift"
REQUESTS = "Models/RequestsModel.swift"
TABLE = "Mac/Search/MacSourcesTable.swift"
PAGE = "Mac/Manage/MacAnotherCopyPage.swift"
ROUTES = "Shared/Routes.swift"


def app_code() -> dict[str, str]:
    """Every file of the app as code alone, by its path under App."""
    return {str(file.relative_to(APP)): bare(file.read_text(encoding="utf-8")) for file in sorted(APP.rglob("*.swift"))}


def core_code() -> dict[str, str]:
    return {file.name: bare(file.read_text(encoding="utf-8")) for file in sorted(CORE.glob("*.swift"))}


def who_calls(code: dict[str, str], pattern: str) -> list[str]:
    """The files `pattern` is in, once for each time."""
    return [name for name, text in code.items() for _ in re.finditer(pattern, text)]


# ---------------------------------------------------------------------------- the one choke point

def test_every_download_the_apps_ask_for_leaves_from_one_place():
    app = app_code()
    # one function of Sources asks, one of RequestsModel sends
    assert who_calls(app, r"\brequests\.enqueue\(") == [SHEET]
    assert who_calls(app, r"\bclient\.enqueue\(") == [REQUESTS]
    assert who_calls(app, r"\.enqueue\b") == [SHEET, REQUESTS], "no other name for either"
    assert "guard requests.enqueue(body) else {" in body(app[SHEET], "private func send(_ body: EnqueueBody) -> Bool {")
    # and it is handed one of two bodies: an ordinary Get's, and what the question's consent gave
    assert len(re.findall(r"(?<![\w.])send\(", app[SHEET])) == 3, "its own declaration, a Get's, a replace's"
    assert "let body = found.get(candidate, shown: shown), send(body) else { return false }" in flat(app[SHEET])
    assert "guard online, let said = model.replace() else { return } switch said { " \
           "case .success(let body): guard send(body) else { return }" in flat(app[SHEET])


def test_no_body_and_no_consent_is_made_anywhere_but_core():
    app = app_code()
    # the app can name the types; it makes none of them
    for made in ("EnqueueBody", "CopyConsent", "CopyQuestion", "FindCandidatesBody"):
        assert who_calls(app, rf"(?<![\w.]){made}\(") == [], made
    # an answer is put beside the search it answers in one place, and asked for in one
    assert who_calls(app, r"(?<!\w)SourcesFound\(") == [SEARCH]
    assert who_calls(app, r"\bclient\.findCandidates\(") == [SEARCH]
    assert "client.findCandidates(find.body(format: format, queryOverride: kind.override))" in app[SEARCH]
    # in Core: a body with `replaces` from a consent alone, a consent from the question up alone
    inside = core_code()
    assert who_calls(inside, r"(?<!\w)EnqueueBody\(") == [FIND, FIND], "a Get's, a replace's"
    assert who_calls(inside, r"(?<!\w)CopyConsent\(") == [FIND]
    assert who_calls(inside, r"(?<!\w)CopyQuestion\(") == [FIND]
    assert "fileprivate init(_ question: CopyQuestion) {" in struct_in(FIND, "public struct CopyConsent")


def test_a_replaces_body_is_the_consents_own():
    # (a) not the search's, not the list's, not a selected card's: everything sent was the question's as it was asked
    replace = flat(body(bare(core(FIND)), "public func replace(_ consent: CopyConsent) -> Result<EnqueueBody, NotAsked> {"))
    assert ("EnqueueBody(candidate: consent.candidate, release: consent.release, shown: consent.runnersUp, "
            "replaces: consent.path)") in replace
    # (g) compared to the code unit, never by Swift's == (which takes a composed accent for a decomposed one)
    assert "guard let target, WebText.same(target.path, consent.named) else { return .failure(.otherSearch) }" in replace
    consent = flat(body(bare(core(FIND)), "fileprivate init(_ question: CopyQuestion) {"))
    for line in ("named = question.target.path", "path = question.path", "candidate = question.candidate",
                 "runnersUp = question.runnersUp", "release = question.release"):
        assert line in consent, line


def test_what_is_sent_is_declared_by_the_routes():
    # pydantic drops what a model doesn't declare without a word: `replaces` dropped would be a second copy filed beside
    # the first
    assert "replaces" in fields("FindCandidatesBody") and "replaces" in download_route.FindCandidatesRequest.model_fields
    assert "replaces" in fields("EnqueueBody") and "replaces" in download_route.EnqueueRequest.model_fields
    assert "replaces" not in fields("GetRelease"), "never inside the release, where nothing reads it"
    answer = fields("FindCandidatesAnswer")
    assert answer["replaces"], "optional: a server before 3.0.12 has none"


# ---------------------------------------------------------------------------- no way round it

def test_no_retry_builds_a_download():
    # (h) another source, and the same one again, are the server's: it knows what the job replaces and checks as it did
    model = bare(source(REQUESTS))
    retry = body(model, "func retry(_ row: RequestRow, same: Bool) {")
    assert "client.retryJobSame(id)" in retry and "client.retryJob(id)" in retry
    answer = body(model, "func answer(_ row: RequestRow, _ answer: ReplaceAnswer, over question: ReplaceQuestion? = nil) {")
    for sends in (retry, answer):
        assert "enqueue" not in sends and "EnqueueBody" not in sends
    client = core_code()
    calls = [name for name, text in client.items() if re.search(r"Routes\.enqueue\b|\benqueue\(_ body: EnqueueBody\)", text)]
    assert len(calls) == 1, calls


def test_the_searchs_aim_is_fixed_and_every_run_of_it_asks_by_it():
    # (c) Search Again, a filter, Try Again, deadwax back: one search, whose aim is a `let` nothing can hand it again
    search = bare(source(SEARCH))
    assert "nonisolated let find: SourcesFind" in search
    for declared in ("func start(client:", "func requery(client:", "func rerunOnReturn(client:"):
        assert declared in search, "no run takes a release, or an aim"
    run = flat(body(search, "private func run(_ kind: SourcesRun, client: DeadwaxClient?, server: String?, "
                            "settings: GetSettingsModel) {"))
    assert "let find = self.find" in run and "SourcesFound(find, answer: answer, format: format, server: server)" in run
    # a question is about the answer it was asked over: it goes as a search starts, as an answer lands, as the page does
    assert run.count("asking.away()") == 2
    assert "asking.away()" in body(search, "func close() {")
    # the pages that open one say which it is as they make it
    makes = {name: re.findall(r"SourcesSearch\(([^()]*(?:\([^()]*\))?)", text) for name, text in app_code().items()
             if "SourcesSearch(" in text}
    assert makes.pop(BUTTON) == ["find"], "Core's, found by the album's own pressing (AnotherCopy.found)"
    assert makes and all(aim.startswith("SourcesFind(") and "replacing" not in aim or aim == "find"
                         for aims in makes.values() for aim in aims)
    typed = [name for name, aims in makes.items() if "find" in aims]
    assert typed == ["Mac/Requests/MacRequestsPage.swift", "Requests/RequestsScreen.swift"]
    assert all("let find = SourcesFind(GetRelease.manual(" in bare(source(name)) for name in typed)


def test_no_answer_is_read_without_the_servers_version():
    # deadwax 3.0.12 and 3.0.13 name the folder and drop `replaces` from the download, which would be an ordinary Get
    # filed beside the copy: the version is in the answer's own type, which can't be made without it (FindAnotherCopyTests)
    made = bare(core(FIND))
    assert ("public init(_ find: SourcesFind, answer: FindCandidatesAnswer, format: FormatPreference? = nil, "
            "server: String?) {") in made, "no default: whoever makes one says which deadwax answered"
    assert "static let since = [3, 0, 14]" in bare(core("ReplaceCopy.swift"))
    # /me's as it is when the search is begun: a Get or Try Again, Search Again, and deadwax back
    sheet = flat(bare(source(SHEET)))
    for run in ("start", "requery", "rerunOnReturn"):
        assert f"model.{run}(client: server.client, server: server.me?.version, settings: settings" in sheet, run
    assert sheet.count("server.me?.version") == 3
    # the parse is one, shared with the album files' columns
    assert "ServerVersion.reaches(version, since)" in bare(core("ReplaceCopy.swift"))
    assert "ServerVersion.reaches(version, since)" in bare(core("AlbumFilesColumns.swift"))
    assert who_calls(core_code(), r"omittingEmptySubsequences: false\)\s+let numbers") == ["ServerVersion.swift"]
    # and the version said under the button is made from the one the gate is held to: written once
    written = [file.name for folder in (CORE, APP) for file in sorted(folder.rglob("*.swift"))
               for _ in re.finditer(r"3\.0\.14|3, 0, 14", kept(file.read_text(encoding="utf-8")))]
    assert written == ["ReplaceCopy.swift"]


def test_every_press_on_a_source_asks_the_question():
    # (e) the phone's card, the Mac's row, its VoiceOver action: one function, which asks where the search replaces
    sheet = flat(bare(source(SHEET)))
    asks = body(bare(source(SHEET)), "private func ask(_ candidate: Candidate, shown: [Candidate]) {")
    assert flat(asks).startswith("private func ask(_ candidate: Candidate, shown: [Candidate]) { guard another else { "
                                 "get(candidate, shown: shown) return }")
    assert "model.search?.found?.question(candidate, shown: shown) else { return }" in flat(asks)
    # a Get's own function is called from there and from a pick, never from a card
    assert len(re.findall(r"(?<![\w.])get\(candidate, shown: (?:shown|list)\)", sheet)) == 2
    # the Mac's rows: Get alone, no menu - not on a right-click, not a "..." - and nothing on Return or a double-click
    table = flat(bare(source(TABLE)))
    assert "menu: { (_: Candidate) -> EmptyModifier in EmptyModifier() }" in table
    assert "open: { (_: Candidate) -> Void in }," in table
    assert table.count("table.get(row)") == 2 and "contextMenu" not in table and "Menu {" not in table
    assert ".disabled(!table.gets || table.leftOut(row) != nil)" in table
    assert "if table.gets, leftOut == nil { actions.append(MacRowAction(" in table
    # what the table's Get does is that same function
    rows = flat(body(bare(source(SHEET)), "private var pageTable: SourcesTable? {"))
    assert rows.count("{ (candidate: Candidate) -> Void in ask(candidate, shown: shown) }") == 1
    assert "SourceCardView(candidate: candidate, " in sheet and sheet.count("ask(candidate, shown: shown)") == 2


def test_a_person_left_out_has_no_get_and_says_why():
    # (b) the phone's card and the Mac's row, seen and said - Core refuses a question about them whatever a row does
    card = flat(bare(source("Get/SourceCardView.swift")))
    assert ".disabled(!gets || leftOut != nil)" in card and '.accessibilityHint(leftOut ?? "")' in card
    assert "if let leftOut { Text(leftOut)" in card
    sheet = flat(bare(source(SHEET)))
    assert "gets: gets, leftOut: found.leftOutWords(candidate)) {" in sheet
    assert "leftOut: { (candidate: Candidate) -> String? in found.leftOutWords(candidate) })" in sheet
    table = flat(bare(source(TABLE)))
    assert "missing: listOpen ? list : nil, leftOut: leftOut)" in table and "if let leftOut { Text(leftOut)" in table


def test_the_page_says_what_the_search_is_for_and_picks_nothing():
    sheet = flat(bare(source(SHEET)))
    assert "private var another: Bool { model.find.replaces }" in sheet
    assert "SourcesBar(drawn: !onPage, title: another ? ReplaceCopy.sourcesTitle : SourcesWords.title)" in sheet
    assert "another ? ReplaceCopy.sourcesHead(model.search?.found?.replaces) : []" in sheet
    assert "let picking: SourcesSearch.Picking? = request.kind != .get || another ? nil : SourcesSearch.Picking(" in sheet
    # no source of an answer that names no folder is drawn at all: why, where they would be
    assert ("else if let notAsked = found.notAsked { ErrorNote(text: notAsked.said, detail: notAsked.why)" in sheet)


def test_the_red_button_sends_once():
    # (f) the question's one consent is taken with it (CopyAsking), then once a search (`download`), as every Get
    replace = flat(body(bare(source(SEARCH)), "func replace() -> Result<EnqueueBody, NotAsked>? {"))
    assert replace == "func replace() -> Result<EnqueueBody, NotAsked>? { guard let consent = asking.yes(at: " \
                      "Monotonic.seconds()) else { return nil } return find.replace(consent) }"
    assert "guard model.download() else { return false }" in flat(bare(source(SHEET)))
    # the sheet itself sends nothing
    asked = bare(source(ASK))
    for sends in ("enqueue", "client.find", "requests", "RequestsModel"):
        assert sends not in asked, sends


def test_a_double_taps_second_tap_is_no_yes():
    # a yes counts half a second after the question said it was up (CopyAsking, FindAnotherCopyTests), and it says so
    # once its slide is over - UIKit's viewDidAppear - never as it begins, nor from the tap that asked it
    asked = flat(bare(source(ASK)))
    assert ".background(SheetUp(up: isUp))" in asked and "onAppear" not in asked
    sheet = flat(bare(source(SHEET)))
    assert "ReplaceCopySheet(question: question, isUp: { model.isUp(question) }, cancel:" in sheet
    assert sheet.count("isUp(") == 1, "from the question's sheet alone"
    search = bare(source(SEARCH))
    assert flat(body(search, "func isUp(_ question: CopyQuestion) {")) == (
        "func isUp(_ question: CopyQuestion) { asking.isUp(question, at: Monotonic.seconds()) }")
    assert search.count("asking.isUp(") == 1
    up = flat(body(bare(source("Get/SheetGoing.swift")), "struct SheetUp: UIViewControllerRepresentable {"))
    assert "override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated) up() }" in up
    assert up.count("up()") == 1
    # a press too soon does nothing at all: nothing said, the question left up, its button not drawn dim for it
    press = flat(body(bare(source(SHEET)), "private func replaceCopy() {"))
    assert press.startswith("private func replaceCopy() { guard online, let said = model.replace() else { return } switch")
    assert asked.count(".disabled(") == 1, "out of reach, and nothing else"


def test_a_replaces_one_line_is_held_from_the_press_on_either_device():
    # a refusal can land with the question still sliding away: the row is held in the press that asked, before anything is
    # awaited, and one line said once what covers the page has gone - "didn't start" by then, or "on its way" (GetTests)
    sheet = bare(source(SHEET))
    press = flat(body(sheet, "private func replaceCopy() {"))
    assert ("case .success(let body): guard send(body) else { return } requests.holdGet(body.release.album) "
            "replaced = true") in press
    assert "await" not in press and "Task" not in press and flat(sheet).count("requests.holdGet(") == 1
    # handed over once, as the question's sheet has gone - or this page before it
    assert flat(body(sheet, "private func questionGone() {")) == (
        "private func questionGone() { guard replaced else { return } replaced = false onQueued() }")
    assert flat(sheet).count("onDismiss: { questionGone() }") == flat(sheet).count(".onDisappear { questionGone() }") == 1
    # the phone's sheet holds nothing itself, and says that line as it has gone; the Mac says the same line
    host = flat(bare(source(BUTTON)))
    assert "holdGet" not in host and "if let line = requests.sheetGone() { player.say(line) }" in host
    mac = flat(bare(source("Mac/Search/MacGetSources.swift")))
    assert ("if get.request.search.find.replaces { navigation.sourcesQueued(get.request.id) "
            "if let line = requests.sheetGone() { player.say(line) } return } "
            # an ordinary Get's as it was
            "guard navigation.sourcesQueued(get.request.id) else { return } "
            "player.say(RequestWords.gotten(get.request.release.album)) }") in mac


# ---------------------------------------------------------------------------- the question

def test_cancel_is_what_the_keys_press():
    sheet = flat(bare(source(ASK)))
    action = sheet[sheet.index("Button(words.action.titled, action: replace)"):sheet.index(".navigationTitle(")]
    assert ".buttonStyle(DWButtonStyle(kind: .danger, size: .large, fills: true))" in action
    for key in ("keyboardShortcut", "returnPresses", "returnCancels", "escapeCloses", "defaultAction"):
        assert key not in action, f"the red button has no key: {key}"
    assert "Button(words.cancel.titled, role: .cancel, action: cancel) .escapeCloses()" in sheet
    assert "Button(role: .cancel, action: cancel) { Color.clear } .returnCancels()" in sheet
    assert sheet.count("action: replace)") == 1 and sheet.count("action: cancel)") == 2
    assert ".onSubmit" not in sheet


def test_the_files_are_read_as_it_opens_and_never_waited_on():
    sheet = flat(bare(source(ASK)))
    assert "files = try? await client.albumFiles(folder: question.target.path)" in sheet
    assert "let words = question.words(files: files)" in sheet
    assert "ProgressView" not in sheet and "ErrorNote" not in sheet
    assert ".disabled(!reachability.online)" in sheet and "files == nil" not in sheet


# ---------------------------------------------------------------------------- where it is offered

def test_the_button_is_in_all_six_places_and_each_page_can_open_it():
    app = app_code()
    #? the page its button is drawn on, and what gives that page its way to open Sources
    places = {"Manage/NeedsLookScreen.swift": "Manage/NeedsLookScreen.swift",
              "Edit/EditAlbumSheet.swift": "Edit/EditAlbumSheet.swift",
              "Manage/FakeFlacsScreen.swift": "Manage/FakeFlacsScreen.swift",
              "Mac/Manage/MacNeedsALook.swift": "Mac/Manage/MacNeedsALook.swift",
              "Mac/Edit/MacReleaseTab.swift": "Mac/Edit/MacEditWindow.swift",
              "Mac/Manage/MacLibraryCarePage.swift": "Mac/Manage/MacLibraryCarePage.swift"}
    assert who_calls(app, r"(?<!\w)FindAnotherButton\(") == sorted(places)
    assert who_calls(app, r"\.modifier\(FindAnotherHost\(") == sorted(places.values())
    # the editors' under the first of the check's issues, off while the folder is written; the rows' outside the row's press
    for name in ("Edit/EditAlbumSheet.swift", "Mac/Edit/MacReleaseTab.swift"):
        assert ("if code == ReplaceCopy.raisedBy(outstanding) { FindAnotherButton(album: album, checks: "
                "model.scan.checksFLACs) .disabled(model.marking || model.writing) }") in flat(app[name]), name
    rule = flat(app["Manage/NeedsLookScreen.swift"])
    assert "row.mark == nil && model.ending == nil && FindAnotherButton.offer(" in rule
    assert "guard row.mark == nil, model.ending == nil else { return nil }" in flat(app["Mac/Manage/MacNeedsALook.swift"])
    # a double-click on the button is never the row's
    assert "buttonsBelow: true," in app["Mac/Manage/MacNeedsALook.swift"]
    assert ("if buttonsBelow, tap.location.y > CGFloat(rowHeight ?? rowSize.rowHeight) { return }"
            in app["Mac/Components/MacColumnList.swift"])
    # a found row by its album as the scan has it now: one deleted, or gone, offers nothing
    scanned = flat(body(app["Manage/CareRunModel.swift"], "func scanned(_ row: AudioCheck.FoundRow) -> ScanAlbum? {"))
    assert "guard !row.deleted else { return nil }" in scanned and "return scan.answer?.album(at: row.path)" in scanned


def test_the_button_downloads_nothing_and_opens_only_the_newest():
    text = flat(bare(source(BUTTON)))
    assert "enqueue(" not in text and "client.releaseGroup(mbid: group)" in text and text.count("try await") == 1
    assert "guard ended(number, problem: found.problem), case .search(let find, let subtitle) = found else { return }" \
        in text
    # why one opened nothing is said once, from the look-up, however many buttons for that album are drawn
    model = text[:text.index("final class AnotherOpener")]
    assert text.count("lookup.ended(") == 1 and "Notice.announce" not in text[len(model):]
    assert ("guard lookup.ended(number, problem: problem) else { return false } "
            "if let problem { Notice.announce(problem) } return true") in model
    # a page that stops showing lets it go, so Sources never opens over another
    host = text[text.index("struct FindAnotherHost: ViewModifier"):]
    assert ".onDisappear { another.stop() }" in host and host.count("another.stop()") == 2
    assert "if next == nil { opener.getting?.search.close() }" in host
    # nor over an editor's "Discard changes?": let go as that goes up, in each of the three
    assert ("editing: navigation.albumEdit?.id, about: about, asking: asking)) { (_: Front, _: Front) -> Void in "
            "another.stop() }") in host
    for name in ("Mac/Edit/MacEditWindow.swift", "Mac/Manage/MacNeedsALook.swift"):
        editor = flat(bare(source(name)))
        assert "album?.path, asking: askingDiscard))" in editor and "isPresented: $askingDiscard" in editor, name
    phone = flat(bare(source("Edit/EditAlbumSheet.swift")))
    assert "isPresented: $askingDiscard" in phone
    assert "EditAlbumRoot(model: model, path: $path, queue: queue, asking: askingDiscard)" in phone
    # out of reach it is off with the rest - and on a deadwax too old to replace a copy, with why under it
    assert ".disabled(finding || offer == .tooOld || !reachability.online)" in text
    assert "ForEach(ReplaceCopy.offWhy(offer, version: server.me?.version, seesDetail: server.access.seesDetail), " \
           "id: \\.self) { (line: String) in Text(line)" in text
    assert "access: server.access, checks: checks, version: server.me?.version)" in text


def test_both_editors_stay_as_they_were_under_the_sources():
    # the phone's a sheet over the editor, the Mac's a page over it: neither closes it, and the phone's editor draws the
    # app's notice, which is under its sheet
    phone = flat(bare(source("Edit/EditAlbumSheet.swift")))
    assert ".modifier(FindAnotherHost(about: model.album?.path, asking: asking))" in phone
    assert ".overlay(alignment: .bottom) { EditNotice() }" in phone
    assert "if let notice = player.notice { Notice(text: notice)" in phone
    opens = flat(body(bare(source(BUTTON)), "func open(_ request: GetRequest, on navigation: AppNavigation) {"))
    assert opens == "func open(_ request: GetRequest, on navigation: AppNavigation) { if Platform.mac { " \
                    "navigation.findAnother(request) } else { getting = request } }"


# ---------------------------------------------------------------------------- the Mac's page

def test_the_macs_page_is_there_only_while_its_get_is():
    routes = bare(source(ROUTES))
    opened = flat(body(routes, "func findAnother(_ request: GetRequest) {"))
    # the Get before its page: the push asks whether the Get in hand lasts
    assert opened.index("macSources = MacSourcesGet(from: .page(page), request: request)") < opened.index("open(page)")
    assert opened.index("endSources()") < opened.index("let page = AppRoute.anotherCopy(")
    ended = flat(body(routes, "private func endSources(got: Bool) {"))
    assert ended.endswith("if case .page(let page) = ended.from { leaveAnother(page) } }")
    assert ended.index("macSources = nil") < ended.index("leaveAnother(page)")
    assert "guard page.isAnotherCopy else { return }" in body(routes, "private func leaveAnother(_ page: AppRoute) {")
    # never one Forward pushes back, nor one a sidebar row moves from
    assert "from: pages(old), to: pages(now)," in flat(bare(source("Shared/MacKeyStores.swift")))
    moves = flat(body(routes, "func macMove(_ move: MacSidebar.Move) {"))
    assert "if shownStack.last?.isAnotherCopy == true { endSources() } switch move {" in moves


def test_the_macs_page_has_no_other_get():
    page = bare(source(PAGE))
    assert "MacGetSources(get: get)" in page
    for other in ("getAlbum", "GetTheAlbum", "PressingMenu", "MacPressing", "StoreLineView", "enqueue", "getSources("):
        assert other not in page, other
    words = kept(source(PAGE))
    assert "ReplaceCopy.sourcesTitle.titled" in words and not re.search(r'Text\("', words)
