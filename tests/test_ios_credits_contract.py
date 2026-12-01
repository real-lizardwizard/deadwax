"""
The iPhone and Mac apps' song credits (credits, slice C2 - notes/ios.md "Credits on Info, slice C2 (27 Nov)";
deadwax-plans/credits.md) against the route they ask, `GET /deadwax/credits/song/{song_id}` (src/routes/credits.py, slice
C1), read from the app's own source (ios/DeadwaxKit/Sources/DeadwaxCore: Credits.swift, Routes.swift) and held to the
server's:

- the answers the apps' own tests decode (Fixtures/credits/answers.json) are what the route sends now: the exporter
  (ios/scripts/credits_answers.py) runs the real route over tests/test_song_credits.py's fakes - a level for each case
  credits.md words, every level the server has - and the file is held equal to what it makes;
- what the app READS - SongCredits, CreditPerformer, CreditJob, CreditPerson, CreditsRecorded - every field a key the
  route sends, in every case, every one it can't do without there and not null; the levels it knows the server's own;
- how long it waits - past the route's own deadline for MusicBrainz, and the Navidrome calls before it.
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from src import credits  # noqa: E402
from src.routes import credits as route  # noqa: E402
from tests.test_ios_contract import CORE, assert_decodes, endpoints, fields  # noqa: E402

sys.path.insert(0, str(ROOT / "ios" / "scripts"))
import credits_answers as helper  # noqa: E402

FIXTURE = helper.FIXTURE
#? every key the route's answer has, always (src/credits.py empty() and answer())
KEYS = set(credits.empty("none"))


def cases() -> list[dict]:
    return json.loads(FIXTURE.read_text(encoding="utf-8"))["cases"]


def timeouts() -> dict[str, float]:
    text = (CORE / "Routes.swift").read_text(encoding="utf-8")
    literal = re.search(r"public static let timeouts: \[Endpoint: Double\] = \[([^\]]*)\]", text)
    return {name: float(seconds) for name, seconds in re.findall(r"(\w+): ([\d.]+)", literal.group(1))}


def test_the_answers_the_apps_tests_decode_are_what_the_route_sends_now():
    # written again by `.venv/bin/python ios/scripts/credits_answers.py` when the route's answer changes
    assert FIXTURE.read_text(encoding="utf-8") == helper.text()
    assert FIXTURE.read_bytes().isascii()


def test_every_level_the_server_has_is_in_the_answers():
    levels = {case["answer"]["level"] for case in cases()}
    assert levels == set(credits.LEVELS)
    # each case credits.md words: 1, a song with no performer, 2, the album's production alone, 3 dated, 3 the year
    # alone, 3 undated, 4a, 4a with other songs credited, 4b, the failure
    names = [case["name"] for case in cases()]
    assert len(names) == len(set(names)) == 11
    by = {case["name"].split(":")[0]: [] for case in cases()}
    for case in cases():
        by[case["name"].split(":")[0]].append(case["answer"])
    assert [answer["dated"] for answer in by["band"]] == [True, True, False]
    assert {answer["others_credited"] for answer in by["none"]} == {False, True}
    assert any(not answer["performers"] and answer["written"] for answer in by["song"])
    assert any(not answer["performers"] and answer["production"] for answer in by["album"])
    assert any(answer["recorded"] for answer in by["song"])


def test_the_levels_the_app_knows_are_the_servers():
    text = (CORE / "Credits.swift").read_text(encoding="utf-8")
    known = re.search(r"public enum Level: String, Sendable, CaseIterable \{\s*case ([^\n]+)\n", text).group(1)
    assert tuple(word.strip() for word in known.split(",")) == credits.LEVELS


def test_every_key_the_answer_has_is_sent_in_every_case():
    for case in cases():
        assert set(case["answer"]) == KEYS, case["name"]


def test_every_field_the_app_reads_is_one_the_route_sends():
    answer_fields = fields("SongCredits")
    assert set(answer_fields) == KEYS
    performer, job, person, recorded = (fields(name) for name in
                                        ("CreditPerformer", "CreditJob", "CreditPerson", "CreditsRecorded"))
    seen = {"performer": 0, "job": 0, "person": 0, "recorded": 0}
    for case in cases():
        answer = case["answer"]
        assert_decodes("SongCredits", answer, answer_fields)
        for each in answer["performers"]:
            assert_decodes("CreditPerformer", each, performer)
            assert set(each) == set(performer), case["name"]
            seen["performer"] += 1
        for each in answer["written"] + answer["production"]:
            assert_decodes("CreditJob", each, job)
            seen["job"] += 1
            for someone in each["people"]:
                assert_decodes("CreditPerson", someone, person)
                seen["person"] += 1
        if answer["recorded"] is not None:
            assert_decodes("CreditsRecorded", answer["recorded"], recorded)
            assert set(answer["recorded"]) == set(recorded)
            seen["recorded"] += 1
    # every nested shape was in some answer
    assert all(seen.values()), seen


def test_the_link_the_app_opens_is_only_the_routes_musicbrainz_page():
    links = {case["answer"]["source_url"] for case in cases()} - {None}
    assert links and all(link.startswith(credits.MUSICBRAINZ + "/") for link in links)
    text = (CORE / "Credits.swift").read_text(encoding="utf-8")
    assert 'text.hasPrefix("https://")' in text
    assert 'written.lowercased() == "musicbrainz.org"' in text
    assert credits.MUSICBRAINZ == "https://musicbrainz.org"


def test_the_route_is_asked_where_the_server_answers_it():
    assert ("GET", "/deadwax/credits/song/{song_id}", []) in endpoints()
    text = (CORE / "Routes.swift").read_text(encoding="utf-8")
    assert 'public static let songCredits = Endpoint(method: "GET", path: "/deadwax/credits/song/{song_id}"' in text
    paths = {getattr(each, "path", None) for each in route.router.routes}
    assert any(str(path).endswith("/song/{song_id}") for path in paths), paths


def test_the_credits_are_waited_for_past_the_routes_deadline():
    # the route waits CREDITS_DEADLINE_S for MusicBrainz after asking Navidrome for the song and its album, then
    # answers "unavailable": the app waits past that, so it hears the answer rather than failing on its own clock
    waits = timeouts()
    assert waits["songCredits"] >= route.CREDITS_DEADLINE_S * 2
    assert waits["songCredits"] <= 30
