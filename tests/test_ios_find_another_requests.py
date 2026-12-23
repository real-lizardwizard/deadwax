"""
Requests in the apps for a download that replaces a copy (F4c - notes/ios.md "Find Another Copy in the apps' Requests
(F4c, 23 Dec)"), read from the apps' own source and held to the server's:

- what the apps READ: a row's `replaces` as /download/jobs sends it (from the real store, poller and routes over real
  FLACs - tests/test_replace_download.py's world), the notice of a copy refused and who it came from before, and who a
  Find leaves out;
- what they SEND: an answer, one of the four the route takes, to a route that is Look after the library's.

The rules and the words themselves are the web's, held case for case by Fixtures/requests/replace-vectors.json
(ios/scripts/export-replace-vectors.cjs); the drawing's shared parts are tests/test_ios_requests_look.py's.
"""

import inspect
import re
import sys
from pathlib import Path
from typing import get_args

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import replace_copy  # noqa: E402
from src.routes import download as download_route  # noqa: E402
from tests import test_replace_download as served  # noqa: E402
from tests.test_ios_contract import (app_routes, assert_decodes, fields, literal_keys, returned_literals, struct_in,  # noqa: E402
                                     swift_function, swift_raw_values)
from tests.test_ios_requests_look import core, flat, kept  # noqa: E402
from tests.test_logins import ROUTES  # noqa: E402

# tests/test_replace_download.py's fixtures, used by name: bound by assignment, since pyflakes reads an imported fixture
# as an unused import
world = served.world
says = served.says
after = served.after

COPY = "ReplaceCopy.swift"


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
    assert set(fields("ReplacementBody")) == set(download_route.ReplacementAnswer.model_fields) == {"answer"}
    call = swift_function("DeadwaxClient.swift", "answerReplacement")
    assert "sending: ReplacementBody(answer: answer)" in flat(call)
    (answered,) = returned_literals(download_route.replacement)
    assert set(fields("ReplacementAnswer")) == literal_keys(answered)
    # its refusals: two 409s and a 503, each a sentence for whoever pressed it, and Get albums' own 403 for `another`
    raised = inspect.getsource(download_route.replacement)
    assert re.findall(r"status_code=(\d+)", raised) == ["403", "409", "409"] and "raise Explained(503, CANT_REPLACE" in raised
    slskd = served.Slskd()
    job_id = served.ask(world)
    early = served.answer(world, slskd, job_id, "keep")
    assert (early.status_code, early.json()["detail"]) == (409, download_route.NOT_OPEN)
