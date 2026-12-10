"""
A playlist's picture (3.0.1): `POST /deadwax/navidrome/playlists/{id}/picture`, its `/remove`, and the GET that
says whether there is one - set in Navidrome through its NATIVE API with the key deadwax keeps for each signed-in
person (tests/test_native_key.py has the key itself).

Navidrome here is two fakes over the same playlists: the player's (Subsonic - tests/test_player_as_you.py) and
tests/navidrome_native_fake.py's FakeNavidromePictures, whose every answer was shaped from Navidrome's source at
v0.65.0 and v0.61.0 - server/nativeapi/native_api.go, image_upload.go, core/playlists/playlists.go - and NEVER
watched against a real one.

What is held:

  - THE OWNER FIRST, as every playlist write: the playlist is read as the asker and found theirs before the native
    API hears anything, with the playlist writes' own refusals in their own words - even for a Navidrome admin, whom
    Navidrome itself would let change anyone's.
  - THE PICTURE is the request's body: a JPEG, a PNG, a WebP or a GIF by its FIRST BYTES whatever the Content-Type
    says, capped as it arrives, sent on byte for byte as the form's one field `image`, under deadwax's own file name.
    The cap leaves the form room inside Navidrome's own bound, which is on the whole form.
  - EACH REFUSAL its own status and sentence: no account of your own (logins off, break-glass); no key, or one
    Navidrome stopped taking - 409 `needs_password`, the dead key dropped; EnableArtworkUpload off; a Navidrome older
    than 0.61, told from a playlist that is gone; Navidrome's own size and type refusals; a write sent and not
    answered an UNKNOWN outcome, never "nothing changed".
  - THE ANSWER: the playlist as the asker now reads it, `has_picture`, and a `picture_rev` new with every change.
  - THE FIXED LISTS: the native requests are four shapes and the login; no id that isn't an id becomes an address;
    the same-origin guard stands in front; nothing of a JWT or a password in any answer or log line.
"""

import logging
import re

import httpx
import pytest
from fastapi.testclient import TestClient

from src import auth, playlists as rules
from src.api import navidrome_admin
from src.config import Config
from src.routes import navidrome as routes
from src.routes import own_password
from tests.navidrome_native_fake import FakeNavidromePictures
from tests.test_logins import wire_native
from tests.test_personal_libraries import SAM_PASSWORD, password_of, signed_in
from tests import test_player_as_you
from tests.test_player_as_you import PLAYER

#? the fixtures this file builds on: step 5's `on`, and the player's `player`
on = test_player_as_you.on
player = test_player_as_you.player

KEY = "/deadwax/me/navidrome_key"
PNG = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + bytes(range(64))
JPEG = bytes([0xFF, 0xD8, 0xFF, 0xE0]) + bytes(range(64))
GIF = b"GIF89a" + bytes(range(64))
OLD_GIF = b"GIF87a" + bytes(range(64))
WEBP = b"RIFF" + bytes([0x48, 0, 0, 0]) + b"WEBP" + bytes(range(64))


@pytest.fixture
def pics(player, monkeypatch):
    """The player's fixture, with Navidrome's native API beside its Subsonic one - over the same playlists - and
    the login gate's clock the test's own."""
    clock = [10_000.0]
    monkeypatch.setattr(navidrome_admin, "_clock", lambda: clock[0])
    native = FakeNavidromePictures(clock, player.fake)
    #? the accounts as the player's fake has them: james Navidrome's admin, demo's password, sam
    native.by_name("james")["isAdmin"] = True
    native.passwords[native.id_of("demo")] = "demo-pw"
    native.add("sam", SAM_PASSWORD)
    wire_native(native.handle)
    own_password.forget_tries()
    #? a picture set or taken away leaves the cover's id without its hash for a while, as 0.64 and later answer
    plain = player.fake.shown

    def shown(user, held, entries):
        body = plain(user, held, entries)
        if held.get("unresolved") and "coverArt" in body:
            body["coverArt"] = f"pl-{held['id']}"
        return body

    player.fake.shown = shown
    player.native, player.clock = native, clock
    yield player
    assert native.violations == []
    own_password.forget_tries()


def later(pics, seconds: float = 21) -> None:
    """Time passes - enough for the login budget to be whole again."""
    pics.clock[0] += seconds


def send(client: TestClient, data: bytes, playlist: str = "pl-ethan", **headers) -> httpx.Response:
    return client.post(f"{PLAYER}/playlists/{playlist}/picture", content=data,
                       headers={"Content-Type": "application/octet-stream", **headers})


def take_away(client: TestClient, playlist: str = "pl-ethan") -> httpx.Response:
    return client.post(f"{PLAYER}/playlists/{playlist}/picture/remove")


def has(client: TestClient, playlist: str = "pl-ethan") -> httpx.Response:
    return client.get(f"{PLAYER}/playlists/{playlist}/picture")


def api(pics) -> list[tuple[str, str]]:
    """Every native request but the sign-ins' own logins: (method, path)."""
    return [(r["method"], r["path"]) for r in pics.native.native() if r["path"] != "/auth/login"]


def keyless(pics, name: str = "ethan") -> TestClient:
    """`name` signed in while Navidrome's native API wasn't answering: a session, and no key."""
    pics.native.down = True
    client = signed_in(pics, name)
    pics.native.down = False
    assert pics.store.native_key(name) is None
    return client


# ----------------------------------------------------------------- set, as the owner, byte for byte

def test_a_picture_is_set_as_its_owner_byte_for_byte_under_deadwaxs_own_name(pics):
    ethan = signed_in(pics, "ethan")
    pics.fake.forget()
    answer = send(ethan, PNG, **{"Content-Type": "image/jpeg", "X-Filename": "../../etc/passwd"})
    assert answer.status_code == 200, answer.text
    #? the playlist read as ethan, then one native request - as ethan
    assert pics.fake.playlist_calls[0]["user"] == "ethan" and pics.fake.playlist_calls[0]["endpoint"] == "getPlaylist"
    assert api(pics) == [("POST", "/api/playlist/pl-ethan/image")]
    #? the form's one field, the picture as it arrived, the name and type what the BYTES say
    assert pics.native.uploads == [{"image": {"filename": "picture.png", "type": "image/png", "data": PNG}}]
    assert pics.native.images["pl-ethan"]["by"] == "ethan" and pics.native.images["pl-ethan"]["data"] == PNG


@pytest.mark.parametrize("data, name, kind", [
    (JPEG, "picture.jpg", "image/jpeg"), (PNG, "picture.png", "image/png"),
    (WEBP, "picture.webp", "image/webp"), (GIF, "picture.gif", "image/gif"), (OLD_GIF, "picture.gif", "image/gif"),
])
@pytest.mark.parametrize("said", ["text/plain", "image/svg+xml", "application/json"])
def test_each_of_the_four_kinds_is_told_by_its_first_bytes_whatever_the_content_type_says(pics, data, name, kind, said):
    answer = send(signed_in(pics, "ethan"), data, **{"Content-Type": said})
    assert answer.status_code == 200, answer.text
    [form] = pics.native.uploads
    assert form == {"image": {"filename": name, "type": kind, "data": data}}


@pytest.mark.parametrize("data", [b"<svg xmlns='http://www.w3.org/2000/svg'/>", b"BM" + bytes(64), b"%PDF-1.7",
                                  b"RIFF" + bytes(4) + b"WAVE" + bytes(32), b"GIF90a" + bytes(32), bytes(64),
                                  bytes([0xFF, 0xD8]), b"RIFF"])
def test_anything_else_is_refused_before_anything_is_asked_even_called_a_picture(pics, data):
    ethan = signed_in(pics, "ethan")
    pics.fake.forget()
    answer = send(ethan, data, **{"Content-Type": "image/png"})
    assert answer.status_code == 415 and answer.json() == {"detail": routes.PICTURE_NOT_ONE}
    assert pics.fake.calls == [] and api(pics) == []


def test_no_body_at_all_is_said_plainly(pics):
    answer = send(signed_in(pics, "ethan"), b"")
    assert answer.status_code == 400 and answer.json() == {"detail": routes.PICTURE_EMPTY}
    assert api(pics) == []


# ----------------------------------------------------------------- the cap

def test_a_picture_past_the_cap_is_refused_as_it_arrives_and_one_at_it_is_taken(pics, monkeypatch):
    monkeypatch.setattr(routes, "PICTURE_MAX_BYTES", len(PNG))
    ethan = signed_in(pics, "ethan")
    pics.fake.forget()
    too_long = send(ethan, PNG + b"x")
    assert too_long.status_code == 413 and too_long.json() == {"detail": routes.PICTURE_TOO_LARGE}
    assert pics.fake.calls == [] and api(pics) == []
    assert send(ethan, PNG).status_code == 200


def test_the_count_of_what_arrives_is_the_rule_not_what_the_request_says(pics, monkeypatch):
    """A body sent in pieces with no length said (chunked) is counted all the same."""
    monkeypatch.setattr(routes, "PICTURE_MAX_BYTES", len(PNG))
    ethan = signed_in(pics, "ethan")

    def pieces():
        yield PNG
        yield b"more"

    answer = ethan.post(f"{PLAYER}/playlists/pl-ethan/picture", content=pieces())
    assert answer.status_code == 413 and api(pics) == []


def test_the_cap_is_under_ten_megabytes_and_leaves_the_form_room_inside_navidromes_own_bound(pics):
    """Navidrome bounds the WHOLE form (http.MaxBytesReader over the body, MaxImageUploadSize: 10,000,000 bytes by
    default) - so the largest picture deadwax takes must still fit once httpx has wrapped it."""
    assert routes.PICTURE_MAX_BYTES < 10_000_000 == pics.native.max_image_size
    assert "10 MB" in routes.PICTURE_TOO_LARGE
    largest = PNG + bytes(routes.PICTURE_MAX_BYTES - len(PNG))
    answer = send(signed_in(pics, "ethan"), largest)
    assert answer.status_code == 200, answer.text
    [sent] = [r for r in pics.native.native("POST") if r["path"].endswith("/image")]
    assert len(largest) < sent["size"] <= pics.native.max_image_size
    assert pics.native.images["pl-ethan"]["data"] == largest


# ----------------------------------------------------------------- the owner first

def test_somebody_elses_playlist_is_refused_in_the_playlist_writes_words_with_nothing_sent(pics):
    ethan = signed_in(pics, "ethan")
    #? james's private one: never listed to ethan, so it isn't there at all
    for answer in (send(ethan, PNG, "pl-james"), take_away(ethan, "pl-james"), has(ethan, "pl-james")):
        assert answer.status_code == 404 and answer.json() == {"detail": rules.GONE}
    #? shared: it is james's, and says so
    pics.fake.playlists["pl-james"]["public"] = True
    for answer in (send(ethan, PNG, "pl-james"), take_away(ethan, "pl-james"), has(ethan, "pl-james")):
        assert answer.status_code == 403 and answer.json() == {"detail": rules.NOT_YOURS.format(owner="james")}
    assert api(pics) == [] and pics.native.images == {}


def test_a_navidrome_admin_changes_only_their_own_through_deadwax(pics):
    """Navidrome lets an admin set any playlist's picture (core/playlists checkWritable); deadwax's owner check
    comes first, as for every playlist write."""
    pics.fake.playlists["pl-ethan"]["public"] = True
    james = signed_in(pics, "james")
    refused = send(james, PNG, "pl-ethan")
    assert refused.status_code == 403 and refused.json() == {"detail": rules.NOT_YOURS.format(owner="ethan")}
    assert api(pics) == []
    assert send(james, PNG, "pl-james").status_code == 200


def test_a_playlist_navidrome_keeps_itself_is_refused_as_its_other_writes_are(pics):
    pics.fake.playlist("pl-smart", "Top rated", "ethan", ["so-1"], smart=True)
    ethan = signed_in(pics, "ethan")
    for answer in (send(ethan, PNG, "pl-smart"), take_away(ethan, "pl-smart"), has(ethan, "pl-smart")):
        assert answer.status_code == 403 and answer.json() == {"detail": rules.FROM_FILE}
    assert api(pics) == []


def test_a_playlist_that_is_not_there_is_gone(pics):
    ethan = signed_in(pics, "ethan")
    for answer in (send(ethan, PNG, "pl-nowhere"), take_away(ethan, "pl-nowhere"), has(ethan, "pl-nowhere")):
        assert answer.status_code == 404 and answer.json() == {"detail": rules.GONE}
    assert api(pics) == []


# ----------------------------------------------------------------- no account of your own

def test_with_logins_off_there_is_no_account_to_do_it_as(pics, monkeypatch):
    monkeypatch.setattr(Config, "AUTH_MODE", "off")
    nobody = TestClient(pics.app)
    pics.fake.forget()
    for answer in (send(nobody, PNG, "pl-demo"), take_away(nobody, "pl-demo"), has(nobody, "pl-demo")):
        assert answer.status_code == 409
        assert answer.json() == {"detail": routes.PICTURE_LOGINS_OFF, "kind": "off", "fix": None}
    assert pics.fake.calls == [] and pics.native.requests == []


def test_the_break_glass_sign_in_has_no_account_to_do_it_as(pics):
    glass = signed_in(pics, auth.BREAK_GLASS_USER)
    pics.fake.forget()
    for answer in (send(glass, PNG, "pl-demo"), take_away(glass, "pl-demo"), has(glass, "pl-demo")):
        assert answer.status_code == 409
        assert answer.json() == {"detail": routes.PICTURE_BREAK_GLASS, "kind": "break_glass", "fix": None}
    assert pics.fake.calls == [] and pics.native.requests == []


# ----------------------------------------------------------------- no key, and a dead one

def test_with_no_key_the_app_is_told_to_ask_for_the_password_once_then_it_goes_through(pics):
    ethan = keyless(pics)
    refused = send(ethan, PNG)
    assert refused.status_code == 409
    assert refused.json() == {"detail": routes.PICTURE_NEEDS_PASSWORD, "kind": "needs_password", "fix": None}
    assert take_away(ethan).json()["kind"] == "needs_password"
    assert api(pics) == []
    later(pics)
    assert ethan.post(KEY, json={"password": password_of("ethan")}).json() == {"kept": True}
    assert send(ethan, PNG).status_code == 200 and pics.native.images["pl-ethan"]["data"] == PNG


def test_a_key_navidrome_stopped_taking_is_dropped_and_the_password_asked_for(pics, caplog):
    caplog.set_level(logging.INFO)
    ethan = signed_in(pics, "ethan")
    jwt = auth.unseal_native_key(pics.store.native_key("ethan")["sealed"]).jwt
    #? every JWT of his dies in Navidrome - his password changed there, or its secret was made anew
    pics.native.epochs[pics.native.id_of("ethan")] += 1
    refused = send(ethan, PNG)
    assert refused.status_code == 409 and refused.json()["kind"] == "needs_password"
    assert pics.store.native_key("ethan") is None
    assert "dropped ethan's key to Navidrome: Navidrome no longer takes it" in caplog.text
    assert jwt not in caplog.text and jwt not in refused.text
    #? and nothing is tried with it again
    asked = len(pics.native.requests)
    assert take_away(ethan).json()["kind"] == "needs_password" and len(pics.native.requests) == asked


# ----------------------------------------------------------------- Navidrome's own refusals

def test_artwork_upload_turned_off_in_navidrome_is_said_with_the_setting_for_whoever_runs_it(pics):
    pics.native.enable_artwork_upload = False
    ethan = signed_in(pics, "ethan")
    for answer in (send(ethan, PNG), take_away(ethan)):
        assert answer.status_code == 403
        assert answer.json() == {"detail": routes.PICTURE_UPLOAD_OFF, "why": routes.PICTURE_UPLOAD_OFF_WHY}
    assert "EnableArtworkUpload" in routes.PICTURE_UPLOAD_OFF_WHY and "EnableArtworkUpload" not in routes.PICTURE_UPLOAD_OFF
    #? Navidrome's admins still may
    assert send(signed_in(pics, "james"), PNG, "pl-james").status_code == 200


def test_a_navidrome_older_than_0_61_is_told_apart_from_a_playlist_that_is_gone(pics):
    pics.native.image_routes = False
    ethan = signed_in(pics, "ethan")
    for answer in (send(ethan, PNG), take_away(ethan)):
        assert answer.status_code == 501
        assert answer.json() == {"detail": routes.PICTURE_TOO_OLD, "why": routes.PICTURE_TOO_OLD_WHY}
    assert "0.61" in routes.PICTURE_TOO_OLD_WHY
    #? and whether it has one can't be told: its record says nothing of a picture - said as too old (3.0.3)
    assert has(ethan).json() == {"has_picture": None, "unknown": "too_old"}
    #? gone between deadwax's read and Navidrome's own: its handler's "not found", not the router's
    pics.native.image_routes = True
    seen = pics.native.player
    pics.native.player = type("Elsewhere", (), {"playlists": {}, "tick": seen.tick})()
    for answer in (send(ethan, PNG), take_away(ethan), has(ethan)):
        assert answer.status_code == 404 and answer.json() == {"detail": rules.GONE}


def test_navidromes_own_size_type_and_owner_refusals_are_each_said_in_deadwaxs_words(pics):
    ethan = signed_in(pics, "ethan")
    pics.native.max_image_size = 100
    too_large = send(ethan, PNG + bytes(200))
    assert too_large.status_code == 413
    assert too_large.json() == {"detail": routes.PICTURE_TOO_LARGE_THERE, "why": routes.PICTURE_TOO_LARGE_WHY}
    assert "MaxImageUploadSize" in routes.PICTURE_TOO_LARGE_WHY
    pics.native.max_image_size = 10_000_000
    pics.native.cant_decode = True
    unreadable = send(ethan, PNG)
    assert unreadable.status_code == 415 and unreadable.json() == {"detail": routes.PICTURE_UNREADABLE}
    pics.native.cant_decode = False
    #? Navidrome's own owner check, should deadwax's ever read the playlist as someone's it isn't
    pics.native.player = type("Another", (), {"playlists": {"pl-ethan": {**pics.fake.playlists["pl-ethan"], "owner": "sam",
                                                                           "public": True}}, "tick": pics.fake.tick})()
    not_owner = send(ethan, PNG)
    assert not_owner.status_code == 403 and not_owner.json() == {"detail": rules.NOT_THE_OWNER}
    assert pics.native.images == {}


def test_an_answer_deadwax_doesnt_know_is_said_without_navidromes_words(pics):
    pics.native.save_fails = True
    answer = send(signed_in(pics, "ethan"), PNG)
    assert answer.status_code == 502
    assert answer.json() == {"detail": routes.PICTURE_UNKNOWN, "why": "Navidrome answered 500 to the picture."}
    assert "no space left" not in answer.text


# ----------------------------------------------------------------- not answering, and the unknown outcome

def test_navidrome_not_answering_at_all_changes_nothing_and_says_so(pics):
    ethan = signed_in(pics, "ethan")
    key = pics.store.native_key("ethan")["sealed"]

    def refuse(request):
        if request.url.path.startswith("/api/"):
            raise httpx.ConnectError("connection refused")
        return pics.native.handle(request)

    wire_native(refuse)
    answer = send(ethan, PNG)
    assert answer.status_code == 503 and answer.json() == {"detail": routes.PICTURE_UNREACHABLE}
    #? the key is no worse for it
    assert pics.store.native_key("ethan")["sealed"] == key


@pytest.mark.parametrize("lost", ["timeout", "dropped"])
def test_a_write_sent_and_not_answered_is_an_unknown_outcome_never_nothing_changed(pics, lost):
    ethan = signed_in(pics, "ethan")
    getattr(pics.native, lost).add("POST")
    answer = send(ethan, PNG)
    assert answer.status_code == 504 and answer.json() == {"detail": routes.PICTURE_TIMED_OUT}
    assert "nothing changed" not in answer.text and "can't tell" in answer.text
    #? a dropped answer's picture did land
    assert ("pl-ethan" in pics.native.images) == (lost == "dropped")
    assert pics.store.native_key("ethan") is not None
    getattr(pics.native, lost).add("DELETE")
    assert take_away(ethan).status_code == 504


# ----------------------------------------------------------------- the answer, and whether it has one

def test_set_and_remove_answer_the_playlist_as_it_now_reads_and_a_rev_new_each_time(pics):
    ethan = signed_in(pics, "ethan")
    before = ethan.get(f"{PLAYER}/playlists/pl-ethan").json()
    assert set(before) == {"playlist", "songs", "hidden"} and before["playlist"]["coverArt"] == "pl-pl-ethan_5f3a"
    first = send(ethan, PNG)
    assert first.status_code == 200
    answer = first.json()
    #? the playlist whole, as its own route answers it now, and two more beside it
    assert {key: value for key, value in answer.items() if key not in ("has_picture", "picture_rev")} == \
        ethan.get(f"{PLAYER}/playlists/pl-ethan").json()
    assert set(answer) == {"playlist", "songs", "hidden", "has_picture", "picture_rev"}
    assert answer["has_picture"] is True and re.fullmatch(r"[0-9a-f]{16}", answer["picture_rev"])
    assert answer["songs"] == before["songs"] and answer["playlist"]["mine"] is True
    #? Navidrome's cover id for it, as it is this moment: without its hash (0.64 and later make it behind the answer)
    assert answer["playlist"]["coverArt"] == "pl-pl-ethan" and answer["playlist"]["changed"] != before["playlist"]["changed"]
    again = send(ethan, JPEG).json()
    assert again["playlist"]["coverArt"] == answer["playlist"]["coverArt"] and again["picture_rev"] != answer["picture_rev"]
    gone = take_away(ethan)
    assert gone.status_code == 200 and gone.json()["has_picture"] is False
    assert gone.json()["picture_rev"] not in (answer["picture_rev"], again["picture_rev"])
    assert pics.native.images == {}
    #? one with none is no error
    assert take_away(ethan).status_code == 200


def test_a_picture_set_but_the_playlist_unread_afterwards_says_saved(pics):
    ethan = signed_in(pics, "ethan")
    plain = pics.native.pictures

    def then_subsonic_goes(request, account):
        answer = plain(request, account)
        pics.fake.down = True
        return answer

    pics.native.pictures = then_subsonic_goes
    answer = send(ethan, PNG)
    pics.fake.down = False
    assert answer.status_code == 502 and answer.json()["detail"] == rules.SAVED_UNREAD
    assert pics.native.images["pl-ethan"]["data"] == PNG


def test_whether_a_playlist_has_a_picture_is_asked_of_navidrome_for_its_owner(pics):
    ethan = signed_in(pics, "ethan")
    answer = has(ethan)
    assert answer.status_code == 200 and answer.json() == {"has_picture": False}
    assert answer.headers["cache-control"] == "no-store"
    assert api(pics) == [("GET", "/api/playlist/pl-ethan")]
    send(ethan, GIF)
    assert has(ethan).json() == {"has_picture": True}
    take_away(ethan)
    assert has(ethan).json() == {"has_picture": False}


def test_with_no_key_or_no_answer_it_cant_tell_and_says_null_and_which(pics):
    """(3.0.3) A null says why beside it, so the app asks for a password only when that is what's missing: no key
    kept, Navidrome not answering, and (the test above) a Navidrome too old to say. An answer that IS known carries
    no `unknown` at all."""
    ethan = keyless(pics)
    assert has(ethan).json() == {"has_picture": None, "unknown": "needs_password"} and api(pics) == []
    later(pics)
    assert ethan.post(KEY, json={"password": password_of("ethan")}).status_code == 200
    assert has(ethan).json() == {"has_picture": False}
    pics.native.timeout.add("GET")
    assert has(ethan).json() == {"has_picture": None, "unknown": "no_answer"}
    #? a key Navidrome no longer takes is dropped by the ask itself, and the answer says a password is needed
    pics.native.timeout.discard("GET")
    pics.native.issued.clear()
    assert has(ethan).json() == {"has_picture": None, "unknown": "needs_password"}
    assert pics.store.native_key("ethan") is None


# ----------------------------------------------------------------- the key is kept in step

def test_every_answers_refreshed_jwt_is_kept_so_the_key_goes_on_working(pics):
    """Navidrome answers each call with a refreshed JWT (server/auth.go JWTRefresher), and the fake takes only the
    newest two of a line: a key that kept its first would be refused on the third call."""
    ethan = signed_in(pics, "ethan")
    first = auth.unseal_native_key(pics.store.native_key("ethan")["sealed"])
    for data in (PNG, JPEG, GIF, WEBP):
        assert send(ethan, data).status_code == 200
        assert has(ethan).json() == {"has_picture": True}
    now = auth.unseal_native_key(pics.store.native_key("ethan")["sealed"])
    assert now.jwt != first.jwt and now.jwt == pics.native.issued[first.jwt][-1]
    assert (now.user, now.navidrome_id, now.admin, now.base) == ("ethan", pics.native.id_of("ethan"), False, "http://navidrome:4533")
    assert pics.store.native_key("ethan")["renewed_at"] >= pics.store.native_key("ethan")["updated_at"]


# ----------------------------------------------------------------- the fixed lists, the guard, and what is never said

def native_shapes(pics) -> set:
    return {(r["method"], re.sub(r"^/api/playlist/[A-Za-z0-9-]+", "/api/playlist/{id}", r["path"])) for r in pics.native.native()}


def test_the_native_requests_are_the_login_and_three_fixed_shapes(pics):
    ethan = signed_in(pics, "ethan")
    send(ethan, PNG), has(ethan), take_away(ethan)
    assert native_shapes(pics) == {("POST", "/auth/login"), ("POST", "/api/playlist/{id}/image"),
                                   ("GET", "/api/playlist/{id}"), ("DELETE", "/api/playlist/{id}/image")}
    #? each carried ethan's key and nothing of the browser's
    for sent in pics.native.native():
        if sent["path"] != "/auth/login":
            assert sent["headers"]["x-nd-authorization"].startswith("Bearer jwt.ethan.")
            assert "cookie" not in sent["headers"]


def test_an_id_that_is_no_navidrome_id_never_becomes_an_address(pics):
    """The playlist's id is part of the native address, so it is held to navidrome_admin's ID_PATTERN first - one
    Subsonic somehow answered for all the same reaches nothing."""
    for odd in ("pl ethan", "pl.ethan", "image;x", "p" * 65):
        pics.fake.playlist(odd, "Odd", "ethan", ["so-1"])
    ethan = signed_in(pics, "ethan")
    for odd in ("pl ethan", "pl.ethan", "image;x", "p" * 65):
        for answer in (send(ethan, PNG, odd), take_away(ethan, odd), has(ethan, odd)):
            assert answer.status_code == 404 and answer.json() == {"detail": rules.GONE}, (odd, answer.text)
    for path in ("..%2F..%2Fapi%2Fuser", "pl-ethan%2Fimage"):
        assert send(ethan, PNG, path).status_code in (404, 405)
    assert api(pics) == []


@pytest.mark.parametrize("headers", [{"Origin": "https://evil.example"}, {"Origin": "null"}])
def test_a_write_another_website_asks_for_is_refused_before_anything(pics, headers):
    ethan = signed_in(pics, "ethan")
    pics.fake.forget()
    asked = len(pics.native.requests)
    assert send(ethan, PNG, **headers).status_code == 403
    assert ethan.post(f"{PLAYER}/playlists/pl-ethan/picture/remove", headers=headers).status_code == 403
    assert ethan.post(KEY, json={"password": password_of("ethan")}, headers=headers).status_code == 403
    assert pics.fake.calls == [] and len(pics.native.requests) == asked
    #? an app, which sends no Origin, is let through
    assert send(ethan, PNG).status_code == 200


def test_nothing_of_a_jwt_or_a_password_is_in_any_answer_or_log_line(pics, caplog):
    caplog.set_level(logging.DEBUG)
    answers = []
    ethan = signed_in(pics, "ethan")
    answers += [send(ethan, PNG), has(ethan), take_away(ethan), send(ethan, b"nothing"), send(ethan, PNG, "pl-james")]
    pics.native.save_fails = True
    answers.append(send(ethan, PNG))
    pics.native.save_fails = False
    pics.native.epochs[pics.native.id_of("ethan")] += 1
    answers += [send(ethan, PNG), has(ethan)]
    later(pics)
    answers += [ethan.post(KEY, json={"password": "not-his-password"}), ethan.post(KEY, json={"password": password_of("ethan")}),
                ethan.post(KEY, json={"password": password_of("ethan"), "extra": password_of("ethan")}), send(ethan, PNG)]
    assert [a.status_code for a in answers] == [200, 200, 200, 415, 404, 502, 409, 200, 409, 200, 422, 200]
    said = caplog.text + "".join(answer.text + str(answer.headers) for answer in answers)
    issued = [token for tokens in pics.native.issued.values() for token in tokens]
    assert issued and "dropped ethan's key" in caplog.text
    for secret in (*issued, "jwt.", password_of("ethan"), "not-his-password"):
        assert secret not in said, secret
