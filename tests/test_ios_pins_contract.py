"""
The iPhone and Mac apps' pins (notes/ios.md "Pins in the apps (27 Nov)") against the three routes they ask
(src/routes/pins.py), read from the apps' own source (ios/DeadwaxKit/Sources/DeadwaxCore: Pins.swift, Routes.swift) and
held to the server's:

- the fixture DeadwaxCoreTests' PinsTests decode and build bodies from (Fixtures/pins/answers.json) is what the real
  routes answer NOW: GET, Edit's PUT, and the toggles for an album you have, one you don't (by its release alone), an
  artist by MusicBrainz id and one by name, an album with no release id (refused), an unpin, and an album gone and one
  missing - run here over tests/test_pins.py's fixtures by ios/scripts/pins_answers.py, as written;
- what the apps READ - Pin and PinsAnswer - is every field the server sends a pin of each kind, and no other;
- what they SEND - PinToggleBody, PinOrderBody, PinRefBody - every key one the model it is sent to declares (each is
  `extra="forbid"`: an undeclared one is a 422), and every body the fixture holds (the app's own, PinsTests builds the
  same from what it has in hand) taken by that model; the album you don't have with the release the server needs;
- the routes are the server's, and the writes - sent with no Origin or Referer - pass the same-origin guard.
"""

import importlib.util
import json
import re
import sys
from pathlib import Path

import pytest
from pydantic import ValidationError

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src.api import same_origin  # noqa: E402
from src.routes import pins as pins_route  # noqa: E402
from tests.test_ios_contract import CORE, coding_keys, fields, swift_struct  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
SCRIPT = REPO / "ios" / "scripts" / "pins_answers.py"
FIXTURE = CORE.parent.parent / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "pins" / "answers.json"


def _script():
    spec = importlib.util.spec_from_file_location("_pins_answers", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _steps() -> list[dict]:
    return json.loads(FIXTURE.read_text(encoding="utf-8"))["steps"]


def _step(prefix: str) -> dict:
    found = [step for step in _steps() if step["name"].startswith(prefix)]
    assert len(found) == 1, prefix
    return found[0]


def sends(struct: str) -> set[str]:
    """Every key an Encodable struct can send: the keys its CodingKeys name (its encode(to:) writes no other)."""
    keys = coding_keys(swift_struct(struct))
    assert keys is not None, f"{struct} has no CodingKeys"
    return set(keys.values())


# ---------------------------------------------------------------------------- the routes, run

def test_the_fixture_is_what_the_routes_answer_now():
    # the routes run over test_pins' fixtures as the app asks them - byte for byte what PinsTests read; a change to an
    # answer fails here until the file is written again and the apps' tests run on it
    made = _script().text()
    assert made == FIXTURE.read_text(encoding="utf-8")
    assert made.isascii()
    steps = json.loads(made)["steps"]
    # every step answered as the app expects: each a whole list, the one album with no release id refused
    for step in steps:
        expected = 422 if step["name"].startswith("an album Navidrome has with no release id") else 200
        assert step["status"] == expected, (step["name"], step["answer"])
    assert [step["method"] for step in steps].count("PUT") == 1
    assert [step["method"] for step in steps].count("POST") == 9
    # what the toggles were sent for: an album you have, one you don't, an artist each way - pinned and unpinned
    kinds = {(step["body"]["kind"], "navidrome_id" in step["body"], step["body"]["pinned"])
             for step in steps if step["method"] == "POST"}
    assert {("album", True, True), ("album", False, True), ("artist", True, True), ("album", True, False),
            ("artist", True, False)} <= kinds
    # the gone album and the missing one, as the Library draws them
    last = steps[-1]["answer"]["pins"]
    assert {pin["state"] for pin in last if pin["kind"] == "album"} >= {"gone", "missing"}


# ---------------------------------------------------------------------------- what the apps read

def test_what_the_apps_read_is_every_field_a_pin_is_sent_with():
    reads = fields("Pin")
    # `pending` is the app's own (a change on its way), never read: a var, not one of the decoded lets
    assert set(reads) == {"kind", "ref", "label", "sub", "state", "navidrome_id", "cover", "release_mbid", "mbid"}
    required = {name for name, optional in reads.items() if not optional}
    assert required == {"kind", "ref", "label", "sub", "state"}
    seen = {"album": set(), "artist": set()}
    for step in _steps():
        if step["status"] != 200:
            continue
        assert set(step["answer"]) == set(fields("PinsAnswer")) == {"pins", "can_save"}, step["name"]
        for pin in step["answer"]["pins"]:
            assert required <= set(pin), (step["name"], pin)
            seen[pin["kind"]] |= set(pin)
    # an album's pin is sent everything the app reads but an artist's MusicBrainz id; an artist's, all but a release
    assert seen["album"] == set(reads) - {"mbid"}
    assert seen["artist"] == set(reads) - {"release_mbid"}
    # the states the app knows are every state the server names
    states = re.findall(r'case (\w+(?:, \w+)*)', swift_struct_enum("PinState"))
    assert {state for line in states for state in line.split(", ")} == {"present", "missing", "gone"}


def swift_struct_enum(name: str) -> str:
    text = (CORE / "Pins.swift").read_text(encoding="utf-8")
    start = text.index(f"public enum {name}")
    return text[start:text.index("}", start)]


# ---------------------------------------------------------------------------- what the apps send

def test_every_body_the_apps_send_is_the_servers_model():
    toggle = sends("PinToggleBody")
    assert toggle == set(pins_route.PinToggle.model_fields), toggle ^ set(pins_route.PinToggle.model_fields)
    assert sends("PinOrderBody") == set(pins_route.PinOrder.model_fields) == {"pins", "known"}
    # PinRefBody has no CodingKeys of its own: its two lets, named as they are
    assert set(fields("PinRefBody")) == set(pins_route.PinRef.model_fields) == {"kind", "ref"}
    for step in _steps():
        body = step.get("body")
        if body is None:
            continue
        if step["method"] == "POST":
            assert set(body) <= toggle, step["name"]
            pins_route.PinToggle(**body)
        else:
            order = pins_route.PinOrder(**body)
            assert order.known is not None and len(order.pins) == len(order.known)


def test_the_album_you_dont_have_is_sent_with_the_release_the_server_needs():
    # Get's page: by its release alone - no Navidrome id to send - so without it the toggle is no pin at all
    body = _step("an album you don't have")["body"]
    assert "navidrome_id" not in body and body["release_mbid"]
    without = {key: value for key, value in body.items() if key != "release_mbid"}
    with pytest.raises(ValidationError):
        pins_route.PinToggle(**without)
    # and an album you have carries Navidrome's id too, from which deadwax reads the release itself when it must
    have = _step("an album you have")["body"]
    assert have["navidrome_id"] and have["release_mbid"]
    # an artist by name alone is sent their name, folded by the server (and the app, PinRules.foldArtistName) into the
    # pin's ref
    named = _step("an artist known by name alone")
    assert named["body"]["name"] and "mbid" not in named["body"]
    assert [pin["ref"] for pin in named["answer"]["pins"] if pin["kind"] == "artist"][0].startswith("name:")


# ---------------------------------------------------------------------------- the routes and the guard

def test_the_three_routes_are_the_servers():
    text = (CORE / "Routes.swift").read_text(encoding="utf-8")
    assert 'public static let pins = Endpoint(method: "GET", path: "/deadwax/me/pins", query: [])' in text
    assert 'public static let savePins = Endpoint(method: "PUT", path: "/deadwax/me/pins", query: [])' in text
    assert 'public static let togglePin = Endpoint(method: "POST", path: "/deadwax/me/pins/toggle", query: [])' in text
    for step in _steps():
        assert step["path"] in ("/deadwax/me/pins", "/deadwax/me/pins/toggle"), step["path"]
    # each call the app makes is the route's own, its body sent as JSON
    pins = (CORE / "Pins.swift").read_text(encoding="utf-8")
    assert "try await call(Routes.pins)" in pins
    assert "try await call(Routes.togglePin, sending: body)" in pins
    assert "try await call(Routes.savePins, sending: body)" in pins


def test_the_writes_pass_the_same_origin_guard():
    # the apps' writes carry no Origin and no Referer - not a browser acting for a page, so let through (the fixture's
    # toggles and PUT were sent so, and answered)
    assert same_origin.refusal("POST", {"content-type": "application/json"}) is None
    assert same_origin.refusal("PUT", {"content-type": "application/json"}) is None
    text = (CORE / "Pins.swift").read_text(encoding="utf-8")
    assert '"Origin"' not in text and '"Referer"' not in text
