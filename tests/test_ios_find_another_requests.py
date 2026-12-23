"""
Requests in the apps for a download that replaces a copy (F4c - notes/ios.md "Find Another Copy in the apps' Requests
(F4c, 23 Dec)"), read from the apps' own source and held to the server's:

- what the apps READ: a row's `replaces` as /download/jobs sends it (from the real store, poller and routes over real
  FLACs - tests/test_replace_download.py's world), the notice of a copy refused and who it came from before, and who a
  Find leaves out;
- what they SEND: an answer, one of the four the route takes, to a route that is Look after the library's;
- how it is DRAWN: every answer asked about where it must be, sent from one place, by someone who may; the question before
  Replace anyway its own and let go when the row moves on; nothing of it ever asked as a permission the page never gave.

The rules and the words themselves are the web's, held case for case by Fixtures/requests/replace-vectors.json
(ios/scripts/export-replace-vectors.cjs); the drawing's shared parts are tests/test_ios_requests_look.py's.
"""

import inspect
import re
import sys
from pathlib import Path
from typing import get_args

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import replace_copy  # noqa: E402
from src.routes import download as download_route  # noqa: E402
from tests import test_replace_download as served  # noqa: E402
from tests.test_ios_contract import (CORE, app_routes, assert_decodes, fields, literal_keys, returned_literals,  # noqa: E402
                                     struct_in, swift_function, swift_raw_values)
from tests.test_ios_requests_look import APP, REPO, bare, body, core, flat, kept, source  # noqa: E402
from tests.test_logins import ROUTES  # noqa: E402

# tests/test_replace_download.py's fixtures, used by name: bound by assignment, since pyflakes reads an imported fixture
# as an unused import
world = served.world
says = served.says
after = served.after

COPY = "ReplaceCopy.swift"
CARDS = "Requests/RequestCards.swift"
SCREEN = "Requests/RequestsScreen.swift"
MAC_PAGE = "Mac/Requests/MacRequestsPage.swift"
MODEL = "Models/RequestsModel.swift"


# ---------------------------------------------------------------------------- what the apps read

def test_every_state_and_every_answer_is_the_servers():
    # the states row_state names, over every status and everything a replace waits for
    waits = (replace_copy.HELD, replace_copy.PAUSED, replace_copy.STOPPED, replace_copy.KEPT, replace_copy.ENDED, None)
    statuses = ("queued", "downloading", "organizing", "organized", "complete", "failed", "cancelled")
    sent = {replace_copy.row_state({"status": status, "checking": checking, "replaces": {"state": state},
                                    "notice": {"moving": moving}})
            for status in statuses for checking in (0, 1) for state in waits for moving in (False, True)}
    states = dict(re.findall(r'public static let (\w+) = ReplaceState\(rawValue: "(\w+)"\)', core(COPY)))
    assert set(states.values()) == sent and all(name == value for name, value in states.items())
    listed = re.search(r"public static let all: \[ReplaceState\] = \[([^\]]*)\]", core(COPY)).group(1)
    assert set(re.findall(r"\.(\w+)", listed)) == set(states)
    # the answers the route takes, each one the server ever lists
    takes = set(get_args(download_route.ReplacementAnswer.model_fields["answer"].annotation))
    assert swift_raw_values(COPY, "ReplaceAnswer") == takes
    offered = {answer for status in statuses for state in waits
               for answer in replace_copy.answers({"status": status, "replaces": {"state": state}}, 1)}
    assert offered == takes


def test_a_replaces_row_is_read_as_the_jobs_route_sends_it(world, says):
    slskd = served.Slskd()
    job_id = served.ask(world)
    #? logins off: the one user is the admin, so `detail` is there - everyone else's lacks it, which the apps read as none
    coming = served.row_of(world, slskd, job_id)["replaces"]
    read = fields("JobReplaces")
    assert set(read) == set(coming) and read["detail"], "every field deadwax sends, and nothing it doesn't"
    assert_decodes("JobReplaces", coming, read)
    assert {name for name, optional in read.items() if not optional} == {"state", "answers"}
    # a copy held for its listener: its sentence, its evidence, its answers in order
    says.update({served.NEW[served.FIRST][1]: served.BORDERLINE})
    served.arrives(world, slskd, served.FIRST)
    served.poll(world, slskd)
    held = served.row_of(world, slskd, job_id)["replaces"]
    assert_decodes("JobReplaces", held, read)
    assert (held["state"], held["answers"]) == ("held", ["replace", "another", "keep"])
    assert_decodes("AudioCheckAlbum", held["evidence"])
    counted = re.search(r"public static func countsLine\(.*?\n    \}", core(COPY), re.S).group(0)
    assert {"lossy", "padded", "upsampled", "borderline"} <= set(re.findall(r"evidence\.(\w+)", counted))
    # read leniently, every one: a field of another shape is that field's absence, never the list of downloads' failure
    struct = struct_in(COPY, "public struct JobReplaces: Decodable")
    assert struct.count("fields.looseField(") + struct.count("fields.looseList(") == len(read)


def test_a_copy_refused_is_said_as_the_poller_says_it(world, says):
    slskd = served.Slskd()
    job_id = served.ask(world)
    # the same audio as the album's own: refused, and the next source asked
    served.arrives(world, slskd, served.FIRST, seed=0)
    served.poll(world, slskd)
    row = served.row_of(world, slskd, job_id)
    assert (row["status"], row["username"]) == ("queued", served.SECOND)
    assert row["notice"]["kind"] == "refused" and row["notice"]["said"].startswith(f"The copy from {served.FIRST} ")
    assert {"kind", "text", "said", "from", "to", "reason"} <= set(fields("DownloadNotice")) <= set(row["notice"]) | {"moving"}
    (before,) = row["earlier_sources"]
    assert before["username"] == served.FIRST and before["refused"] == "same"
    assert "refused" in fields("EarlierSource")
    # a notice of either kind the server writes for a listener is drawn as sent
    assert 'notice.kind == "damaged" || notice.kind == "refused"' in kept(core("Requests.swift"))


def test_who_a_find_leaves_out_is_read_as_the_server_says_it():
    answer = {"path": "Portishead/Dummy (1994)", **replace_copy.left_out(
        [{"username": "bob", "at": "2026-12-20T10:00:00+00:00"}],
        [{"username": "ann", "why": "lossy", "at": "2026-12-19T10:00:00+00:00"}])}
    assert_decodes("FindReplaces", answer)
    assert set(fields("FindReplaces")) == set(answer)
    people = fields("Person", struct_in(COPY, "public struct Person: Decodable"))
    for person in answer["people"]:
        assert_decodes("LeftOutPerson", person)
        assert set(fields("LeftOutPerson")) | set(people) == set(person)
    # and on a candidate's own row, the same four
    (marked,) = replace_copy.mark([{"username": "ann"}], answer["people"])
    assert set(marked["left_out"]) == set(fields("LeftOutPerson"))
    assert_decodes("LeftOutPerson", marked["left_out"])
    # nobody known: words, and no one
    nobody = {"path": "p", **replace_copy.left_out([], [])}
    assert_decodes("FindReplaces", nobody)
    assert nobody["people"] == [] and nobody["words"]


# ---------------------------------------------------------------------------- what they send

def test_an_answer_is_sent_as_the_route_takes_it(world, says):
    path = "/deadwax/download/jobs/{job_id}/replacement"
    assert f'public static let replacement = Endpoint(method: "POST", path: "{path}", query: [])' in core("Routes.swift")
    assert ("POST", path) in app_routes() and ROUTES[("POST", path)] == "library"
    assert set(fields("ReplacementBody")) == set(download_route.ReplacementAnswer.model_fields) \
        == {"answer", "state", "peer"}
    call = swift_function("DeadwaxClient.swift", "answerReplacement")
    assert "sending: ReplacementBody(answer: answer, seen: seen)" in flat(call)
    (answered,) = returned_literals(download_route.replacement)
    assert set(fields("ReplacementAnswer")) == literal_keys(answered)
    # its refusals: three 409s and a 503, each a sentence for whoever pressed it, and Get albums' own 403 for `another`
    raised = inspect.getsource(download_route.replacement)
    assert re.findall(r"status_code=(\d+)", raised) == ["403", "409", "409", "409"] and "raise Explained(503, CANT_REPLACE" in raised
    slskd = served.Slskd()
    job_id = served.ask(world)
    early = served.answer(world, slskd, job_id, "keep")
    assert (early.status_code, early.json()["detail"]) == (409, download_route.NOT_OPEN)


def test_the_refusal_of_a_row_that_changed_is_told_by_deadwaxs_own_words(world, says):
    # three 409s, and only their words tell them apart: the app's constant is the server's sentence, whole
    constant = re.search(r'public static let changedSince = "([^"]*)"', core(COPY)).group(1)
    assert constant == download_route.CHANGED_SINCE
    assert constant not in (download_route.NOT_OPEN, download_route.NOT_REPLACING)
    told = flat(bare(core(COPY)))
    assert "answer.status == 409, let detail = answer.detail" in told
    assert "return WebText.same(detail, ReplaceCopy.changedSince)" in told
    # a real answer of the route: a row shown at a peer the download isn't at, refused before whether the answer is open
    slskd = served.Slskd()
    job_id = served.ask(world)
    changed = served.answer(world, slskd, job_id, "keep", state="held", peer="nobody")
    assert (changed.status_code, changed.json()) == (409, {"detail": constant})


# ---------------------------------------------------------------------------- how it is drawn

def calls(code: str, name: str) -> list[str]:
    """Every call of `name(` in `code`, its brackets matched."""
    found = []
    for match in re.finditer(r"(?<![\w.])" + re.escape(name) + r"\(" if name[0].isupper() else re.escape(name) + r"\(", code):
        depth, at = 0, match.end() - 1
        for index in range(at, len(code)):
            depth += {"(": 1, ")": -1}.get(code[index], 0)
            if depth == 0:
                found.append(code[match.start():index + 1])
                break
    return found


@pytest.mark.parametrize("name", [CARDS, SCREEN, MAC_PAGE])
def test_every_page_says_who_may_answer(name):
    # Core's `looksAfter` is off unless a page says otherwise, so a call that forgets it would hide the answers from
    # everyone - or draw the row without its reason. The two that leave it out are cards no answer is ever on: a download
    # on its way or waiting, and a done one
    code = flat(bare(source(name)))
    for call in ("RequestSpoken.card", "RequestSpoken.row", "RequestAction.offered", "RequestAction.buttons",
                 "RequestAction.more", "RequestNote.of", "RequestColumns.primary", ".ways", ".questioned", ".question"):
        for found in calls(code, call):
            if name == CARDS and "gets: true" in found:
                continue
            assert re.search(r"looksAfter: (looksAfter|server\.access\.can\(\.library\))[,)]", found), found
    if name != CARDS:
        assert "looksAfter: server.access.can(.library)" in code or "let looksAfter = server.access.can(.library)" in code


@pytest.mark.parametrize("name, asks, sends", [
    (SCREEN, "private func answered(_ row: RequestRow, _ button: ReplaceCopy.Button) {", "requests.answer(row, button.answer)"),
    (MAC_PAGE, "private func answered(_ action: RequestAction, _ row: RequestRow) {", "requests.answer(row, button.answer)"),
])
def test_replace_anyway_asks_in_the_row_first(name, asks, sends):
    code = flat(bare(source(name)))
    # an answer that asks opens the question and sends nothing; the question's own button sends it, of the row as the
    # board has it now - and nothing else on the page sends one
    answered = body(code, asks)
    assert ("if button.asks { guard let question = requests.asking(over: row) else { return } replacing = question "
            "Notice.announce(ReplaceCopy.replaceAnywayQuestion) } else { " + sends + " }") in answered
    assert "!row.busy" in answered
    now = body(code, "private func replaceNow() {")
    # ...and sent as an answer to the copy the question was OPENED over, not to the row as it stands at the yes
    # (its row by its key alone: Core sends nothing where that row has moved, and says so)
    assert ("let asked = replacing replacing = nil guard let asked, server.access.can(.library), "
            "let row = requests.board.pressed(asked) else { return } requests.answer(row, asked.answer, over: asked)") in now
    assert len(calls(code, "requests.answer")) == 2
    # its own state, never the cancel question's: the row AND the copy it was opened over (ReplaceQuestion - the key alone
    # outlives a move to another source), let go as either moves on, whatever the board says next
    assert "@State private var replacing: ReplaceQuestion?" in code
    letting = "if questioned(now) == nil { replacing = nil }"
    assert letting in code
    closing = code[:code.index(letting)]
    assert re.match(r"\.onChange\(of: (requests\.)?board\)", closing[closing.rindex(".onChange("):])
    asked = body(code, "private func questioned(_ board: RequestsView) -> RequestRow? {")
    assert "board.questioned(replacing, " in asked
    # drawn only on the row Core says it may stand on
    assert ("asking: questioned(requests.board)?.key == row.key," if name == SCREEN
            else "row.question(replacing, gets: ") in code
    for cancel in ("tappedCancel", "cancelNow" if name == SCREEN else "confirmed"):
        assert "replacing" not in body(code, f"private func {cancel}(")


def test_the_question_stands_in_the_buttons_place():
    cards = flat(bare(source(CARDS)))
    attention = body(cards, "struct AttentionCardView: View {")
    assert "if !ways.none && !asking { ButtonPair" in attention
    assert ("if asking, let button = ways.asks { CardQuestion(question: ReplaceCopy.replaceAnywayQuestion, "
            "keep: ReplaceCopy.notNow, action: button.label, spoken: ReplaceCopy.questionLabel(row.title), "
            "onKeep: onNotNow, onConfirm: onReplace)") in attention
    page = flat(bare(source(MAC_PAGE)))
    actions = body(page, "@ViewBuilder private func actionsCell(_ row: RequestRow, primary: String?) -> some View {")
    assert ("Button(ReplaceCopy.notNow.titled) { replacing = nil } .buttonStyle(DWButtonStyle(size: .small)) "
            "Button(asked.label.titled) { replaceNow() } .buttonStyle(DWButtonStyle(kind: .danger, size: .small))") in actions
    voice = body(page, "private func voice(_ row: RequestRow) -> MacRowVoice {")
    assert ("actions = [MacRowAction(words: ReplaceCopy.notNow) { replacing = nil }, "
            "MacRowAction(words: asked.label) { replaceNow() }]") in voice


def test_what_a_replace_says_is_drawn_as_sent_on_both_devices():
    # the sentence of a copy that waits in the warning amber, never the red of a failure; the plan's own words only for
    # whoever runs deadwax; nothing of the server's ever titled
    replace = body(flat(bare(source(CARDS))), "private struct CardReplace: View {")
    assert "if let waiting = replace.waiting { CardLine(words: waiting, colour: DWPalette.amberText) }" in replace
    assert "if runs, let detail = replace.waitingDetail { DetailLine(detail: detail) }" in replace
    assert "if let counts = replace.counts { CardLine(words: counts) }" in replace
    assert "if let purpose = replace.purpose { CardLine(words: purpose) }" in replace and ".titled" not in replace
    note = body(flat(bare(source(MAC_PAGE))), "private func rowNote(_ note: RequestNote, on: Bool) -> some View {")
    order = ["note.purpose", "note.notice", "note.waiting", "note.counts", "note.detail", "nextWords(note, on: on)",
             "note.asking", "note.off", "note.question"]
    at = [note.index(part) for part in order]
    assert at == sorted(at) and ".titled" not in note
    assert "if let waiting = note.waiting { Text(waiting).foregroundStyle(DWPalette.amberText) }" in note
    made = body(flat(bare(core("RequestFilter.swift"))), "public static func of(")
    assert "note.detail = runs ? replace.waitingDetail : nil" in made
    # and what a download on its way is for, on its card
    assert "if let purpose = row.replace?.purpose { CardLine(words: purpose) }" in \
        body(flat(bare(source(CARDS))), "struct JobCardView: View {")


def test_the_model_sends_an_answer_and_leaves_every_rule_of_it_to_core():
    # what may be sent, what a failure does and which press a timer drops are RequestOverlays' (FindAnotherRequestsTests):
    # the model keeps the sending, the clock and the looks
    model = flat(bare(source(MODEL)))
    answer = body(model, "func answer(_ row: RequestRow, _ answer: ReplaceAnswer, over question: ReplaceQuestion? = nil) {")
    assert "reachability.online" in answer[:answer.index("else { return }")]
    assert ("switch overlays.press(answer, on: row, over: question, jobs: polled) { case .ignored: return case .stale(let said): lookAgain(said) return "
            "case .send(let laid, let press): overlays = laid pressed = press } redraw() write {") in answer
    # sent with what the press was about, never what the newest look shows
    assert "try await client.answerReplacement(id, pressed.answer, seen: pressed.seen)" in answer
    # a refusal, or no reply: Core says which, then the board drawn and deadwax asked, whichever it was
    assert ("self.overlays = self.overlays.answerFailed(id, pressed, error, saying: problem, jobs: self.polled) "
            "self.redraw() self.kick() }") in answer
    assert "self.kick() self.expire(answering: pressed) } catch {" in answer
    # nothing of it decided here: the overlay is read by a retry's guard and the board alone, and never written
    assert "unanswered" not in answer and "row.busy" not in answer
    assert model.count("overlays.answering") == 2 and "overlays.answering[id] =" not in model.replace("answering[id] == ", "")
    assert "if let answering { self.overlays = self.overlays.letGo(answering) }" in model
    # a row that isn't how its download stands: no question over it either, the board drawn with what Core says of it, and
    # a look asked - and nothing at all for a row already busy
    assert ("switch overlays.question(row, jobs: polled) { case .ask(let question): return question "
            "case .stale(let said): lookAgain(said) return nil case .ignored: return nil }"
            in body(model, "func asking(over row: RequestRow) -> ReplaceQuestion? {"))
    assert body(model, "private func lookAgain(_ said: RequestOverlays) {") == \
        "private func lookAgain(_ said: RequestOverlays) { overlays = said redraw() kick() }"
    assert "changedSince" not in model
    # Requests left: a line about a change the person has now seen goes
    assert ("else if before == .requests { period += 1 letLooksGo() let left = overlays.left() "
            "if left != overlays { overlays = left redraw() } }") in body(model, "func watch(_ now: Watching) {")
    # sent from one place in the app
    assert len(calls(model, "client.answerReplacement")) == 1
    everywhere = [file for file in APP.rglob("*.swift") if "answerReplacement(" in bare(file.read_text(encoding="utf-8"))]
    assert [file.name for file in everywhere] == ["RequestsModel.swift"]
    # Same source again on such a row is said by the same rule: what its row showed as it was pressed
    retry = body(model, "func retry(_ row: RequestRow, same: Bool) {")
    assert "overlays.answering[id] == nil" in retry and "let seen = row.replace?.seen" in retry
    assert "self.overlays.retryFailed(id, saying: problem, seen: seen, jobs: self.polled)" in retry
    # a new person: nothing of the last one's
    assert "overlays = .none" in body(model, "func reset() {")
    # a dropped connection is an answer's alone to wait on: a Get's rule is as it was
    overlays = flat(bare(core("RequestOverlays.swift")))
    assert "public static func unanswered(_ error: any Error) -> Bool { ErrorWords.kind(of: error) == .timeout }" in overlays


def test_the_words_this_slice_leaves_undrawn_are_the_next_ones():
    # who is offered another copy, Sources' lines and the question before a Get are Core's already (the vectors hold
    # them); no page draws one yet, and no Find or Get sends `replaces` - slice 3's
    drawn = "\n".join(bare(file.read_text(encoding="utf-8")) for file in sorted(APP.rglob("*.swift")))
    for name in ("findAnother", "confirmWords", "sourcesHead", "leftOutWords"):
        assert f"ReplaceCopy.{name}" not in drawn, name
    for struct in ("FindCandidatesBody", "EnqueueBody", "GetRelease"):
        assert "replaces" not in fields(struct), struct
    assert (CORE / COPY).exists()


# ---------------------------------------------------------------------------- the guide

def test_the_guide_says_it_with_the_apps_own_words_and_asks_checks_1342_to_1357():
    docs = re.sub(r"\s+", " ", (REPO / "docs" / "ios.md").read_text(encoding="utf-8"))
    said = docs[docs.index("**A download that replaces a copy.**"):docs.index("**The badge** on the tab")]
    words = core(COPY)
    for name in ("toReplace", "notNow", "replaceAnywayQuestion", "askingNext"):
        sentence = re.search(rf'public static let {name} = "([^"]*)"', words).group(1).replace("\\u{2026}", "\u2026")
        assert sentence.lower() in said.lower(), f"{name}: {sentence}"
    assert "never one that replaces a copy and is waiting for your answer" in said
    # its own section, to the next heading: the next slice's checks come after it
    at = docs.index("#### A download that replaces a copy, in Requests (1342-1357)")
    checks = docs[at:re.compile(r" #{2,4} ").search(docs, at + 5).start()]
    numbers = [int(n) for n in re.findall(r"- \*\*(\d{4}) ", checks)]
    assert numbers == list(range(1342, 1358))
    # the last is VoiceOver's: what is refused, heard rather than seen
    assert checks.count("**Not done yet - nobody has seen this.**") == len(numbers) - 1
    heard = checks[checks.index("- **1357 "):]
    assert "**Not done yet - nobody has heard this.**" in heard and "VoiceOver" in heard
