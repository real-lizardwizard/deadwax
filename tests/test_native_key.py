"""
The key deadwax keeps for each signed-in person (3.0.1, src/native_key.py): the JWT of the ONE native login a
sign-in makes, sealed in a table of its own, used for a playlist's picture and its own renewal and for nothing else.
For an admin that key can manage Navidrome's accounts, so what is held here is mostly when it is NOT there:

  - MADE at a sign-in through Navidrome, for everyone, from exactly one `/auth/login` - never for break-glass or
    with logins off; anything that stops the login leaves no key and the sign-in standing (the grants' own
    behaviour: tests/test_people.py).
  - SEALED under a purpose of its own: the Fernet that opens a kept login can't open it, nor the other way; inside,
    the address it was got from, and it is never sent to another.
  - NEVER AN UNLOCK: People stays locked for an admin who holds a key.
  - RENEWED with one `keepalive` once unused for 8 hours, not before, the refreshed JWT kept; one person at a time,
    one person's failure never the next's. (That the lifespan starts the worker only with logins on is held beside
    the starring worker's: tests/test_personal_libraries.py.)
  - DROPPED: Navidrome's 401; a seal that won't open; another address; the person's LAST session gone (a second
    device keeps it; one that ran out is found by the pass); their password changed (and a new one got with the new
    password, best effort) or reset; their removal.
  - GOT AGAIN with `POST /deadwax/me/navidrome_key`: the password checked against the session's own login first,
    under the sign-in throttle and counted in it, so a typo never reaches Navidrome; then one gated login.

Navidrome is tests/navidrome_native_fake.py's - shaped from its source (v0.65.0, v0.61.0), never watched against a
real one: server/auth.go (the login, JWTRefresher's refreshed token on every answer), server/nativeapi/native_api.go
(the keepalive route), conf/configuration.go (SessionTimeout, 48 h).
"""

import asyncio
import logging
import sqlite3
import time

import httpx
import pytest
from cryptography.fernet import InvalidToken
from fastapi.testclient import TestClient

from src import auth, native_key
from src.api import navidrome_admin
from src.config import Config
from src.routes import own_password
from src.store import PERSON_TABLES
from tests import test_own_password, test_people, test_playlist_pictures
from tests.test_logins import LOGIN, LOGOUT
from tests.test_own_password import NEW
from tests.test_people import act, remove, reset, unlocked
from tests.test_personal_libraries import password_of, run, signed_in
from tests.test_playlist_pictures import KEY, PNG, api, has, keyless, later, send

#? the fixtures this file builds on: the pictures' `pics` (the player's, with the native API beside it), and
#? People's `nd` and the password change's `own` (one fake for Subsonic and the native API both)
on = test_playlist_pictures.on
player = test_playlist_pictures.player
pics = test_playlist_pictures.pics
nd = test_people.nd
own = test_own_password.own

HOURS = 3600.0
NAVIDROME = "http://navidrome:4533"


def kept(env, name: str = "ethan") -> navidrome_admin.Unlock | None:
    """`name`'s kept key, opened - None when there is none."""
    row = env.store.native_key(name)
    return None if row is None else auth.unseal_native_key(row["sealed"])


def logins(fake) -> list[str]:
    """Who each native login was made as, in order."""
    return [r["body"]["username"] for r in fake.native("POST") if r["path"] == "/auth/login"]


# ----------------------------------------------------------------- made at the sign-in

def test_a_sign_in_keeps_one_key_from_one_login_sealed_under_a_purpose_of_its_own(pics):
    before = time.time()
    ethan = signed_in(pics, "ethan")
    #? ONE native login, as him - never a second for the key
    assert logins(pics.native) == ["ethan"] and api(pics) == []
    row = pics.store.native_key("ethan")
    assert row["user"] == "ethan" and before <= row["updated_at"] == row["renewed_at"] <= time.time()
    key = auth.unseal_native_key(row["sealed"])
    [issued] = pics.native.issued
    assert (key.user, key.jwt, key.navidrome_id, key.admin, key.base) == ("ethan", issued, pics.native.id_of("ethan"), False, NAVIDROME)
    #? held by nothing: no session's unlock
    assert key.key is None and navidrome_admin._unlocked == {}
    #? nothing of it in the clear on disk, and neither seal opens the other's
    assert issued not in row["sealed"] and "ethan" not in row["sealed"]
    session = pics.store.session(auth.id_hash(ethan.cookies[auth.COOKIE]))
    assert auth.unseal_credential(row["sealed"]) is None and auth.unseal_native_key(session["credential"]) is None
    #? ...because the keys differ, not merely the shapes inside: each Fernet refuses the other's token outright
    with pytest.raises(InvalidToken):
        auth._fernet("navidrome credential").decrypt(row["sealed"].encode("ascii"))
    with pytest.raises(InvalidToken):
        auth._fernet("navidrome native key").decrypt(session["credential"].encode("ascii"))
    assert issued.encode() in auth._fernet("navidrome native key").decrypt(row["sealed"].encode("ascii"))
    with sqlite3.connect(pics.path) as connection:
        assert issued not in str(connection.execute("SELECT * FROM native_keys").fetchall())
    #? an admin's says so, and a sign-in again replaces it
    signed_in(pics, "james")
    assert kept(pics, "james").admin is True
    later(pics)
    signed_in(pics, "ethan")
    assert logins(pics.native) == ["ethan", "james", "ethan"] and kept(pics).jwt != issued
    assert {row["user"] for row in pics.store.native_keys()} == {"ethan", "james"}


def test_the_break_glass_sign_in_and_logins_off_keep_no_key_and_ask_nothing(pics, monkeypatch):
    glass = signed_in(pics, auth.BREAK_GLASS_USER)
    assert glass.get("/deadwax/me").status_code == 200
    assert pics.native.requests == [] and pics.store.native_keys() == []
    monkeypatch.setattr(Config, "AUTH_MODE", "off")
    assert TestClient(pics.app).get("/deadwax/me").status_code == 200
    assert pics.native.requests == [] and pics.store.native_keys() == []


def stopped_by_the_gate(pics):
    navidrome_admin._logins.extend([pics.clock[0]] * navidrome_admin.LOGIN_GATE)


def stopped_by_navidromes_limit(pics):
    pics.native.logins.extend([pics.clock[0]] * 5)


def stopped_unreachable(pics):
    pics.native.down = True


def stopped_by_another_account(pics):
    pics.native.answer_login_as = "james"


def stopped_by_an_answer_it_doesnt_know(pics):
    pics.native.login = lambda request, body: httpx.Response(200, json={"hello": "there"})


@pytest.mark.parametrize("stop", [stopped_by_the_gate, stopped_by_navidromes_limit, stopped_unreachable,
                                  stopped_by_another_account, stopped_by_an_answer_it_doesnt_know])
def test_whatever_stops_the_login_leaves_no_key_and_the_sign_in_stands(pics, stop, caplog):
    caplog.set_level(logging.INFO)
    stop(pics)
    ethan = signed_in(pics, "ethan")
    assert ethan.get("/deadwax/me").json()["user"] == "ethan"
    assert pics.store.native_keys() == []
    assert "no key to Navidrome kept for ethan at this sign-in" in caplog.text
    #? never tried again behind the sign-in
    assert len(logins(pics.native)) <= 1


def test_a_key_that_cant_be_kept_refuses_nothing(pics, monkeypatch, caplog):
    def broken(*_):
        raise sqlite3.OperationalError("disk is full")

    monkeypatch.setattr(pics.store, "keep_native_key", broken)
    ethan = signed_in(pics, "ethan")
    assert ethan.get("/deadwax/me").status_code == 200 and "could not keep ethan's key to Navidrome" in caplog.text
    for token in pics.native.issued:
        assert token not in caplog.text


def test_the_table_goes_with_a_removed_person():
    assert "native_keys" in PERSON_TABLES


# ----------------------------------------------------------------- used for exactly this

def test_a_kept_key_is_never_an_unlock_people_still_asks_an_admin_for_their_password(nd):
    admin = test_people.signed_in(nd, "admin")
    assert kept(nd, "admin").admin is True
    assert navidrome_admin._unlocked == {} and navidrome_admin.unlocked(auth.id_hash(admin.cookies[auth.COOKIE])) is None
    act(nd, "admin")
    state = admin.get("/deadwax/people").json()
    assert state["locked"] is True and state["people"] == []
    #? and the list itself is refused: nothing was asked of Navidrome with the kept key
    assert [r for r in nd.fake.native() if r["path"].startswith("/api")] == []


def test_only_src_native_key_reads_a_kept_key():
    """The store's read of a key is called from one file: nothing else can use one."""
    from pathlib import Path
    root = Path(__file__).resolve().parent.parent / "src"
    readers = sorted(str(path.relative_to(root)) for path in root.rglob("*.py")
                     if "unseal_native_key(" in path.read_text() or ".native_key(" in path.read_text())
    #? auth.py seals and opens, and looks (without opening) for the row a last sign-out drops
    assert readers == ["auth.py", "native_key.py"]
    assert "unseal_native_key(" not in (root / "auth.py").read_text().replace("def unseal_native_key(", "")


# ----------------------------------------------------------------- only ever sent where it was got

def test_another_navidrome_url_drops_the_key_unsent(pics, monkeypatch, caplog):
    caplog.set_level(logging.INFO)
    signed_in(pics, "ethan")
    asked = len(pics.native.requests)
    monkeypatch.setattr(Config, "NAVIDROME_URL", "http://elsewhere:4533")
    with pytest.raises(native_key.NeedsPassword):
        run(native_key.set_picture(pics.store, "ethan", "pl-ethan", PNG, "image/png"))
    assert pics.store.native_key("ethan") is None and len(pics.native.requests) == asked
    assert "NAVIDROME_URL is no longer the address it was got from" in caplog.text


def test_the_native_module_itself_refuses_a_key_from_another_address(pics):
    signed_in(pics, "ethan")
    key = kept(pics)
    key.base = "http://elsewhere:4533"
    asked = len(pics.native.requests)
    for call in (navidrome_admin.keepalive(key), navidrome_admin.playlist_has_image(key, "pl-ethan"),
                 navidrome_admin.set_playlist_image(key, "pl-ethan", PNG, "image/png"),
                 navidrome_admin.remove_playlist_image(key, "pl-ethan")):
        with pytest.raises(navidrome_admin.NativeError) as refused:
            run(call)
        assert refused.value.kind == "locked" and key.jwt not in str(refused.value)
    assert len(pics.native.requests) == asked


def test_a_seal_that_wont_open_or_is_somebody_elses_is_dropped(pics, caplog):
    caplog.set_level(logging.INFO)
    signed_in(pics, "ethan"), signed_in(pics, "james")
    asked = len(pics.native.requests)
    pics.store.keep_native_key("ethan", "not-a-seal-at-all", time.time(), time.time())
    with pytest.raises(native_key.NeedsPassword):
        run(native_key.has_picture(pics.store, "ethan", "pl-ethan"))
    assert pics.store.native_key("ethan") is None and "sealed with another DEADWAX_SECRET_KEY" in caplog.text
    #? james's key under ethan's name: never used as ethan
    pics.store.keep_native_key("ethan", pics.store.native_key("james")["sealed"], time.time(), time.time())
    with pytest.raises(native_key.NeedsPassword):
        run(native_key.has_picture(pics.store, "ethan", "pl-ethan"))
    assert pics.store.native_key("ethan") is None and len(pics.native.requests) == asked


# ----------------------------------------------------------------- kept alive

def test_a_key_is_renewed_after_eight_hours_unused_and_not_before(pics):
    signed_in(pics, "ethan")
    row = pics.store.native_key("ethan")
    first = kept(pics).jwt
    assert native_key.RENEW_AFTER_SECONDS == 8 * HOURS
    early = run(native_key.renew_pass(pics.store, row["renewed_at"] + 8 * HOURS - 1))
    assert early == {"renewed": 0, "dropped": 0, "left": 0} and api(pics) == []
    assert pics.store.native_key("ethan") == row
    due = row["renewed_at"] + 8 * HOURS
    assert run(native_key.renew_pass(pics.store, due)) == {"renewed": 1, "dropped": 0, "left": 0}
    #? one quiet call as him, and the refreshed JWT from its answer kept in place of the old
    assert api(pics) == [("GET", "/api/keepalive/keepalive")]
    assert pics.native.native("GET")[-1]["headers"]["x-nd-authorization"] == f"Bearer {first}"
    after = pics.store.native_key("ethan")
    assert kept(pics).jwt == pics.native.issued[first][-1] != first
    assert after["renewed_at"] == due and after["updated_at"] == row["updated_at"]
    #? not again until another eight hours
    assert run(native_key.renew_pass(pics.store, due + 8 * HOURS - 1))["renewed"] == 0
    assert run(native_key.renew_pass(pics.store, due + 8 * HOURS))["renewed"] == 1
    assert len(api(pics)) == 2


def test_using_the_key_counts_as_its_renewal(pics):
    ethan = signed_in(pics, "ethan")
    with sqlite3.connect(pics.path) as connection:
        connection.execute("UPDATE native_keys SET renewed_at = renewed_at - ?", (9 * HOURS,))
    assert has(ethan).status_code == 200
    assert time.time() - pics.store.native_key("ethan")["renewed_at"] < 60
    assert run(native_key.renew_pass(pics.store))["renewed"] == 0


def test_renewals_go_one_at_a_time_and_one_persons_failure_is_not_the_nexts(pics, monkeypatch, caplog):
    caplog.set_level(logging.INFO)
    pauses = []

    async def pause(seconds):
        pauses.append(seconds)

    monkeypatch.setattr(native_key.asyncio, "sleep", pause)
    for name in ("ethan", "james", "sam"):
        signed_in(pics, name)
        later(pics)
    with sqlite3.connect(pics.path) as connection:
        connection.execute("UPDATE native_keys SET renewed_at = renewed_at - ? WHERE user = 'ethan'", (10 * HOURS,))
        connection.execute("UPDATE native_keys SET renewed_at = renewed_at - ? WHERE user = 'james'", (9 * HOURS,))
        connection.execute("UPDATE native_keys SET renewed_at = renewed_at - ? WHERE user = 'sam'", (8.5 * HOURS,))
    #? ethan's is dead in Navidrome: dropped, and the pass carries on to james's and sam's
    pics.native.epochs[pics.native.id_of("ethan")] += 1
    assert run(native_key.renew_pass(pics.store)) == {"renewed": 2, "dropped": 1, "left": 0}
    assert [row["user"] for row in pics.store.native_keys()] == ["james", "sam"]
    assert len(api(pics)) == 3 and pauses == [native_key.RENEW_GAP_SECONDS] * 2
    assert "dropped ethan's key to Navidrome: Navidrome no longer takes it" in caplog.text


def test_navidrome_not_answering_leaves_a_key_for_the_next_pass(pics):
    signed_in(pics, "ethan")
    row = pics.store.native_key("ethan")
    pics.native.down = True
    assert run(native_key.renew_pass(pics.store, row["renewed_at"] + 9 * HOURS)) == {"renewed": 0, "dropped": 0, "left": 1}
    assert pics.store.native_key("ethan") == row
    pics.native.down = False
    assert run(native_key.renew_pass(pics.store, row["renewed_at"] + 9 * HOURS))["renewed"] == 1


def test_a_newer_key_is_never_overwritten_by_an_older_ones_answer(pics):
    """A renewal reads the row, asks, and writes back - only over the row it read: a sign-in's new key that landed
    meanwhile stands, and so does a drop."""
    signed_in(pics, "ethan")
    old = pics.store.native_key("ethan")
    later(pics)
    signed_in(pics, "ethan")
    new = pics.store.native_key("ethan")
    assert new["sealed"] != old["sealed"]
    run(native_key._use(pics.store, old, navidrome_admin.keepalive))
    assert pics.store.native_key("ethan") == new
    assert auth.drop_native_key(pics.store, "ethan", "a test", old["sealed"]) is False
    assert pics.store.native_key("ethan") == new


# ----------------------------------------------------------------- dropped with the last session

def test_the_key_goes_with_the_last_session_and_a_second_device_keeps_it(pics, caplog):
    caplog.set_level(logging.INFO)
    phone = signed_in(pics, "ethan")
    later(pics)
    laptop = signed_in(pics, "ethan")
    assert phone.post(LOGOUT).status_code == 200
    assert pics.store.native_key("ethan") is not None and send(laptop, PNG).status_code == 200
    assert laptop.post(LOGOUT).status_code == 200
    assert pics.store.native_key("ethan") is None
    assert "dropped ethan's key to Navidrome: they signed out of their last device" in caplog.text
    #? somebody else's is their own
    signed_in(pics, "james")
    later(pics)
    ethan = signed_in(pics, "ethan")
    ethan.post(LOGOUT)
    assert [row["user"] for row in pics.store.native_keys()] == ["james"]


def test_a_session_that_ran_out_is_found_by_the_pass(pics):
    signed_in(pics, "ethan"), signed_in(pics, "james")
    with sqlite3.connect(pics.path) as connection:
        connection.execute("UPDATE sessions SET expires_at = ? WHERE user = 'ethan'", (time.time() - 1,))
    assert run(native_key.renew_pass(pics.store)) == {"renewed": 0, "dropped": 1, "left": 0}
    assert [row["user"] for row in pics.store.native_keys()] == ["james"] and api(pics) == []


# ----------------------------------------------------------------- their password changed, reset, or they are removed

def test_a_change_of_your_own_password_drops_the_key_and_keeps_a_new_one_got_with_the_new_password(own, caplog):
    caplog.set_level(logging.INFO)
    ethan = test_people.signed_in(own, "ethan")
    old = kept(own).jwt
    assert test_own_password.change(own, ethan, "ethan").status_code == 200
    assert "dropped ethan's key to Navidrome: they changed their password" in caplog.text
    new = kept(own)
    #? a key Navidrome takes: issued after the change, under the password's new epoch
    assert new.jwt != old and own.fake.tokens[new.jwt]["epoch"] == own.fake.epochs[own.fake.id_of("ethan")]
    assert own.fake.tokens[old]["epoch"] != own.fake.tokens[new.jwt]["epoch"]
    assert logins(own.fake)[-1] == "ethan" and own.fake.native("POST")[-1]["body"]["password"] == NEW


def test_a_new_key_that_cant_be_had_after_the_change_leaves_none_and_the_change_stands(own):
    ethan = test_people.signed_in(own, "ethan")
    test_people.later(own)
    act(own, "ethan")
    #? room in the gate for the change's own login and no more
    navidrome_admin._logins.extend([own.clock[0]] * (navidrome_admin.LOGIN_GATE - 1))
    answer = ethan.post("/deadwax/me/password", json={"current": test_people.password(own, "ethan"), "password": NEW,
                                                        "password_again": NEW})
    assert answer.status_code == 200 and answer.json()["changed"] is True
    assert own.store.native_key("ethan") is None


def test_a_reset_in_people_drops_their_key_and_a_removal_takes_it_with_the_rest(nd):
    test_people.signed_in(nd, "ethan"), test_people.signed_in(nd, "james")
    #? past the gate's window: a sign-in's login for the key alone only ever takes half of it
    test_people.later(nd)
    admin = unlocked(nd, "admin")
    act(nd, "admin")
    assert {row["user"] for row in nd.store.native_keys()} == {"admin", "ethan", "james"}
    assert reset(admin, nd).status_code == 200
    assert {row["user"] for row in nd.store.native_keys()} == {"admin", "james"}
    assert remove(admin, nd, "james").status_code == 200
    assert {row["user"] for row in nd.store.native_keys()} == {"admin"}


# ----------------------------------------------------------------- got again, with the password

def test_the_right_password_is_one_gated_login_and_answers_only_that_it_worked(pics):
    ethan = keyless(pics)
    later(pics)
    asked = len(pics.native.requests)
    answer = ethan.post(KEY, json={"password": password_of("ethan")})
    assert answer.status_code == 200 and answer.json() == {"kept": True}
    [sent] = pics.native.requests[asked:]
    assert (sent["method"], sent["path"], sent["body"]) == ("POST", "/auth/login", {"username": "ethan", "password": password_of("ethan")})
    assert kept(pics).jwt in pics.native.issued and navidrome_admin._unlocked == {}
    assert has(ethan).json() == {"has_picture": False}


def test_a_wrong_password_never_reaches_navidrome_and_counts_in_the_sign_in_throttle(pics):
    ethan = keyless(pics)
    asked = len(pics.native.requests)
    subsonic = len(pics.fake.calls)
    for _ in range(3):
        answer = ethan.post(KEY, json={"password": "not-my-password"})
        assert answer.status_code == 409
        assert answer.json() == {"detail": own_password.KEY_NOT_YOURS, "kind": "not_your_password", "fix": None}
    held = ethan.post(KEY, json={"password": password_of("ethan")})
    assert held.status_code == 429 and "Too many tries for ethan" in held.json()["detail"] and "Retry-After" in held.headers
    assert len(pics.native.requests) == asked and len(pics.fake.calls) == subsonic
    assert pics.store.native_key("ethan") is None
    #? the same count a sign-in is held by
    assert TestClient(pics.app).post(LOGIN, json={"username": "ethan", "password": password_of("ethan")}).status_code == 429


def test_the_gate_full_is_said_and_nothing_sent(pics):
    ethan = keyless(pics)
    navidrome_admin._logins.extend([pics.clock[0]] * navidrome_admin.LOGIN_GATE)
    asked = len(pics.native.requests)
    answer = ethan.post(KEY, json={"password": password_of("ethan")})
    assert answer.status_code == 429 and answer.json()["kind"] == "held_off" and "Retry-After" in answer.headers
    assert len(pics.native.requests) == asked and pics.store.native_key("ethan") is None


def test_navidrome_not_answering_is_said_and_no_key_kept(pics):
    ethan = keyless(pics)
    later(pics)
    pics.native.down = True
    answer = ethan.post(KEY, json={"password": password_of("ethan")})
    assert answer.status_code == 503
    assert answer.json() == {"detail": own_password.KEY_UNREACHABLE, "kind": "unreachable", "fix": None}
    assert pics.store.native_key("ethan") is None


def test_a_password_navidrome_no_longer_takes_ends_the_session(pics):
    """The local check passed - it IS the password this session signed in with - and Navidrome refuses it: changed
    there since. As a password change answers the same thing."""
    ethan = keyless(pics)
    later(pics)
    pics.native.passwords[pics.native.id_of("ethan")] = "changed-in-navidrome"
    answer = ethan.post(KEY, json={"password": password_of("ethan")})
    assert answer.status_code == 401 and answer.json()["detail"] == auth.LOGIN_GONE
    assert ethan.get("/deadwax/me").status_code == 401 and pics.store.native_key("ethan") is None


def test_logins_off_and_break_glass_have_no_account_to_get_a_key_for(pics, monkeypatch):
    glass = signed_in(pics, auth.BREAK_GLASS_USER)
    answer = glass.post(KEY, json={"password": "break-the-glass-please"})
    assert answer.status_code == 409
    assert answer.json() == {"detail": own_password.KEY_BREAK_GLASS, "kind": "break_glass", "fix": None}
    monkeypatch.setattr(Config, "AUTH_MODE", "off")
    answer = TestClient(pics.app).post(KEY, json={"password": "whatever-it-is"})
    assert answer.status_code == 409 and answer.json() == {"detail": own_password.KEY_LOGINS_OFF, "kind": "off", "fix": None}
    assert pics.native.requests == [] and pics.store.native_keys() == []


@pytest.mark.parametrize("body", [{"password": "a-secret-password", "extra": 1}, {"password": ["a-secret-password"]},
                                  {"pass": "a-secret-password"}, {"password": "a-secret-password", "username": "james"}])
def test_a_form_it_cant_read_is_refused_and_echoes_nothing(pics, body):
    ethan = keyless(pics)
    asked = len(pics.native.requests)
    answer = ethan.post(KEY, json=body)
    assert answer.status_code == 422 and answer.json() == {"detail": own_password.FORM}
    assert "a-secret-password" not in answer.text and len(pics.native.requests) == asked


def test_no_password_is_asked_for_with_nothing_sent(pics):
    ethan = keyless(pics)
    asked = len(pics.native.requests)
    for body in ({}, {"password": ""}):
        answer = ethan.post(KEY, json=body)
        assert answer.status_code == 400
        assert answer.json() == {"detail": own_password.NO_PASSWORD, "kind": "form", "fix": None}
    assert len(pics.native.requests) == asked


def test_at_most_five_asks_a_minute(pics):
    ethan = keyless(pics)
    pics.native.down = True
    for _ in range(own_password.CHANGES_PER_MINUTE):
        later(pics)
        assert ethan.post(KEY, json={"password": password_of("ethan")}).status_code == 503
    asked = len(pics.native.requests)
    answer = ethan.post(KEY, json={"password": password_of("ethan")})
    assert answer.status_code == 429 and answer.json()["kind"] == "busy" and len(pics.native.requests) == asked


# ================================================================ after review (3.0.1)
#
# Each test below holds a rule a reviewer found broken or unpinned, and fails with it broken.

# ----------------------------------------------------------------- key-only logins never take more than half the gate

def granted(nd, name: str = "james") -> TestClient:
    """The admin signed in and unlocked, `name` given a permission (so their sign-in reads their account's id), and
    the gate whole again. The admin's client."""
    admin = unlocked(nd, "admin")
    act(nd, "admin")
    assert test_people.tick(admin, nd, name, edit=True).status_code == 200
    test_people.later(nd)
    nd.fake.requests.clear()
    return admin


def room_for_the_admin_and_a_grant_holder(nd, admin) -> None:
    act(nd, "admin")
    assert admin.post(f"{test_people.PEOPLE}/unlock", json={"password": test_people.password(nd, "admin")}).status_code == 200
    test_people.signed_in(nd, "james", counted=True)
    with sqlite3.connect(nd.path) as connection:
        ids = connection.execute("SELECT navidrome_id FROM sessions WHERE user = 'james'").fetchall()
    #? his account's id read at this sign-in, so the permission an admin gave him is honoured on it
    assert ids[-1] == (nd.fake.id_of("james"),) and logins(nd.fake)[-2:] == ["admin", "james"]


def test_someone_signing_in_four_times_leaves_the_admins_unlock_and_a_grant_holders_sign_in_room(nd, caplog):
    caplog.set_level(logging.INFO)
    admin = granted(nd)
    for _ in range(navidrome_admin.LOGIN_GATE):
        test_people.signed_in(nd, "ethan", counted=True)
    #? every sign-in stood; only two made a login for the key, and the key is kept
    assert logins(nd.fake) == ["ethan", "ethan"] and nd.store.native_key("ethan") is not None
    assert caplog.text.count("no key to Navidrome kept for ethan at this sign-in (held_off)") == 2
    room_for_the_admin_and_a_grant_holder(nd, admin)
    #? and now the gate is full, for a grant holder's too - as it always was
    assert len(navidrome_admin._logins) == navidrome_admin.LOGIN_GATE


def test_a_password_change_and_two_sign_ins_leave_them_room_too(own):
    admin = granted(own)
    ethan = test_people.signed_in(own, "ethan")
    test_people.later(own)
    own.fake.requests.clear()
    assert test_own_password.change(own, ethan, "ethan").status_code == 200
    #? the change's own login, and one more for the new key
    assert logins(own.fake) == ["ethan", "ethan"] and own.store.native_key("ethan") is not None
    test_people.signed_in(own, "ethan", pw=NEW, counted=True), test_people.signed_in(own, "ethan", pw=NEW, counted=True)
    assert logins(own.fake) == ["ethan", "ethan"]
    room_for_the_admin_and_a_grant_holder(own, admin)


def test_the_key_route_is_held_off_with_the_wait_while_half_the_gate_is_taken(pics):
    ethan = keyless(pics)
    later(pics)
    navidrome_admin._logins.extend([pics.clock[0] - 15, pics.clock[0] - 10, pics.clock[0] - 5])
    asked = len(pics.native.requests)
    answer = ethan.post(KEY, json={"password": password_of("ethan")})
    assert answer.status_code == 429 and answer.json()["kind"] == "held_off"
    #? until only one is left in the window - not when the oldest leaves it, and not when the gate is empty
    assert answer.headers["Retry-After"] == "10" and len(pics.native.requests) == asked
    pics.clock[0] += 5
    assert ethan.post(KEY, json={"password": password_of("ethan")}).headers["Retry-After"] == "5"
    pics.clock[0] += 5
    assert ethan.post(KEY, json={"password": password_of("ethan")}).json() == {"kept": True}


def test_who_asks_as_a_key_only_login_and_who_may_take_its_time(own, monkeypatch):
    """The login each caller makes: a key-only one (half the gate at most) for a sign-in by someone with no grant,
    the one after a password change and the key route; a quick one (3 s) for the two nobody chose to wait on. A grant
    holder's sign-in, People's unlock and the change itself ask exactly as before."""
    real, asked = navidrome_admin.login, []

    async def login(name, password, expect, key=None, **how):
        asked.append((expect, "unlock" if key else "", sorted(k for k, v in how.items() if v)))
        return await real(name, password, expect, key, **how)

    admin = granted(own)
    monkeypatch.setattr(navidrome_admin, "login", login)
    ethan = test_people.signed_in(own, "ethan")
    test_people.signed_in(own, "james")
    test_people.later(own)
    act(own, "admin")
    assert admin.post(f"{test_people.PEOPLE}/unlock", json={"password": test_people.password(own, "admin")}).status_code == 200
    test_people.later(own)
    assert test_own_password.change(own, ethan, "ethan").status_code == 200
    test_people.later(own)
    assert ethan.post(KEY, json={"password": NEW}).json() == {"kept": True}
    assert asked == [("ethan", "", ["key_only", "quick"]), ("james", "", []), ("admin", "unlock", []),
                     ("ethan", "", []), ("ethan", "", ["key_only", "quick"]), ("ethan", "", ["key_only"])]


def test_a_quick_login_gives_navidrome_three_seconds_and_no_more(pics, monkeypatch):
    assert navidrome_admin.KEY_ONLY_SECONDS == 3.0 and navidrome_admin.KEY_ONLY_SPARE * 2 == navidrome_admin.LOGIN_GATE
    monkeypatch.setattr(navidrome_admin, "KEY_ONLY_SECONDS", 0.05)
    answer = pics.native.handle

    async def slow(request):
        if request.url.path == "/auth/login":
            await asyncio.sleep(0.5)
        return answer(request)

    test_playlist_pictures.wire_native(slow)
    with pytest.raises(navidrome_admin.NativeError) as stopped:
        run(navidrome_admin.login("ethan", password_of("ethan"), "ethan", quick=True))
    assert stopped.value.kind == "unreachable" and password_of("ethan") not in str(stopped.value)
    later(pics)
    #? a sign-in by someone with no grant is not held up by it, and stands
    began = time.monotonic()
    ethan = signed_in(pics, "ethan")
    assert time.monotonic() - began < 0.4 and ethan.get("/deadwax/me").status_code == 200
    assert pics.store.native_key("ethan") is None
    later(pics)
    #? anyone else's login waits for its answer
    assert run(navidrome_admin.login("ethan", password_of("ethan"), "ethan")).user == "ethan"


def test_nothing_that_goes_wrong_getting_the_new_key_stops_the_password_changes_answer(own, monkeypatch, caplog):
    caplog.set_level(logging.INFO)
    ethan = test_people.signed_in(own, "ethan")
    test_people.later(own)
    before = ethan.cookies[auth.COOKIE]

    def broken(store, unlock, now=None):
        raise RuntimeError(f"a fault that carries {unlock.jwt}")

    monkeypatch.setattr(auth, "keep_native_key", broken)
    answer = test_own_password.change(own, ethan, "ethan")
    assert answer.status_code == 200 and answer.json()["changed"] is True
    #? the device's new cookie went out with it
    assert auth.COOKIE in answer.headers.get("set-cookie", "") and ethan.cookies[auth.COOKIE] != before
    assert "no key to Navidrome kept for ethan after their password change (RuntimeError)" in caplog.text
    for token in own.fake.tokens:
        assert token not in caplog.text
    assert own.store.native_key("ethan") is None


# ----------------------------------------------------------------- only for someone signed in, by one statement each

def test_a_sign_out_never_reads_the_key_and_a_write_back_beside_it_changes_nothing(pics, monkeypatch):
    """The race the reviewer found: the last sign-out read the key, looked at the sessions, then deleted `where sealed
    is what I read` - and a picture call's refreshed key written between the two left a key for nobody. The drop is
    one statement now: nothing is read, and whatever the row holds when it runs goes."""
    ethan = signed_in(pics, "ethan")
    row = pics.store.native_key("ethan")
    drop = pics.store.drop_native_key_signed_out

    def refreshed_just_before(user, now):
        assert pics.store.native_key_used(user, row["sealed"], auth.seal_native_key(kept(pics)), now) is True
        monkeypatch.setattr(pics.store, "native_key", lambda user: pytest.fail("the sign-out read the key"))
        return drop(user, now)

    read = pics.store.native_key
    monkeypatch.setattr(pics.store, "drop_native_key_signed_out", refreshed_just_before)
    assert ethan.post(LOGOUT).status_code == 200
    monkeypatch.setattr(pics.store, "native_key", read)
    assert pics.store.native_keys() == [] and pics.store.native_key("ethan") is None


def test_a_sign_in_that_lands_during_the_last_sign_out_keeps_its_key(pics, monkeypatch):
    phone = signed_in(pics, "ethan")
    later(pics)
    delete = pics.store.delete_session
    laptop = []

    def and_a_sign_in_lands(key):
        delete(key)
        laptop.append(signed_in(pics, "ethan"))

    monkeypatch.setattr(pics.store, "delete_session", and_a_sign_in_lands)
    assert phone.post(LOGOUT).status_code == 200
    monkeypatch.setattr(pics.store, "delete_session", delete)
    #? the laptop's key, and it works
    assert kept(pics).jwt == list(pics.native.tokens)[-1] and len(laptop) == 1 and send(laptop[0], PNG).status_code == 200


def test_a_keep_that_lands_after_their_last_session_ended_writes_nothing(pics):
    ethan = signed_in(pics, "ethan")
    late = kept(pics)
    assert ethan.post(LOGOUT).status_code == 200 and pics.store.native_keys() == []
    assert auth.keep_native_key(pics.store, late) is False and pics.store.native_keys() == []
    #? nor for a session that ran out, though its row is still there
    signed_in(pics, "sam")
    late = kept(pics, "sam")
    with sqlite3.connect(pics.path) as connection:
        connection.execute("UPDATE sessions SET expires_at = ? WHERE user = 'sam'", (time.time() - 1,))
    assert pics.store.drop_native_key("sam") is True
    assert auth.keep_native_key(pics.store, late) is False and pics.store.native_keys() == []


@pytest.mark.parametrize("end", ["reset", "remove"])
def test_people_ending_their_sessions_while_the_key_route_asks_leaves_no_key_and_says_so(nd, monkeypatch, end):
    """People's reset and removal end the sessions FIRST and drop the key after, so a login already on its way to
    Navidrome comes back to no session: its keep writes nothing, and the route never answers that it kept one."""
    admin = unlocked(nd, "admin")
    ethan = test_people.signed_in(nd, "ethan")
    assert nd.store.drop_native_key("ethan") is True
    test_people.later(nd)
    real = navidrome_admin.login

    async def and_people_ends_them(name, password, expect, key=None, **how):
        found = await real(name, password, expect, key, **how)
        if expect == "ethan":
            monkeypatch.setattr(navidrome_admin, "login", real)
            act(nd, "admin")
            assert (reset if end == "reset" else remove)(admin, nd).status_code == 200
            act(nd, "ethan")
        return found

    monkeypatch.setattr(navidrome_admin, "login", and_people_ends_them)
    act(nd, "ethan")
    answer = ethan.post(KEY, json={"password": test_people.password(nd, "ethan")})
    assert answer.status_code == 500 and answer.json()["kind"] == "not_kept" and "kept" not in answer.json()
    assert nd.store.native_key("ethan") is None


def test_the_key_route_says_kept_when_a_later_logins_key_is_already_there(nd, monkeypatch):
    """The route's own login can come back after a later one's key was kept (a sign-in on another device meanwhile):
    its keep writes nothing, the later key stands - and a key IS kept, so the answer is yes, not "try again"."""
    ethan = test_people.signed_in(nd, "ethan")
    standing = nd.store.native_key("ethan")
    assert standing is not None
    test_people.later(nd)
    real = navidrome_admin.login

    async def an_earlier_login(name, password, expect, key=None, **how):
        found = await real(name, password, expect, key, **how)
        found.got = standing["updated_at"] - 60
        return found

    monkeypatch.setattr(navidrome_admin, "login", an_earlier_login)
    act(nd, "ethan")
    answer = ethan.post(KEY, json={"password": test_people.password(nd, "ethan")})
    assert answer.status_code == 200 and answer.json() == {"kept": True}
    assert nd.store.native_key("ethan")["sealed"] == standing["sealed"]


def test_a_keep_that_lands_as_people_ends_their_sessions_is_dropped_after_them(nd, monkeypatch):
    admin = unlocked(nd, "admin")
    test_people.signed_in(nd, "ethan")
    late = kept(nd)
    delete = nd.store.delete_user_sessions

    def and_a_keep_lands(user):
        #? their sessions are still there, so it is written - and the drop that follows them takes it
        assert auth.keep_native_key(nd.store, late) is True
        return delete(user)

    monkeypatch.setattr(nd.store, "delete_user_sessions", and_a_keep_lands)
    act(nd, "admin")
    assert reset(admin, nd).status_code == 200
    assert nd.store.native_key("ethan") is None


def test_a_keep_never_replaces_a_later_logins_key_with_an_earlier_ones(pics):
    signed_in(pics, "ethan")
    earlier = kept(pics)
    earlier.got = pics.store.native_key("ethan")["updated_at"]
    later(pics)
    signed_in(pics, "ethan")
    newer = pics.store.native_key("ethan")
    assert newer["updated_at"] > earlier.got
    #? the first login's keep, arriving late
    assert auth.keep_native_key(pics.store, earlier) is False and pics.store.native_key("ethan") == newer
    #? and a later one's replaces it
    earlier.got = newer["updated_at"] + 1
    assert auth.keep_native_key(pics.store, earlier) is True and kept(pics).jwt == earlier.jwt


def test_a_stray_key_is_no_record_of_a_person_so_people_can_still_create_them(nd):
    admin = unlocked(nd, "admin")
    with sqlite3.connect(nd.path) as connection:
        connection.execute("INSERT INTO native_keys VALUES ('newcomer', 'a-stray-row', 1, 1)")
    assert nd.store.keeps_anything("newcomer") is False
    act(nd, "admin")
    answer = test_people.make(admin, user="newcomer")
    assert answer.status_code == 200, answer.text
    #? and a removal still takes a key with the rest
    assert nd.store.forget_person("newcomer")["native_keys"] == 1


# ----------------------------------------------------------------- a dropped key's bytes

def test_a_dropped_keys_bytes_are_not_left_in_the_database_file(pics):
    """secure_delete: what a delete, a rewrite or a replace of native_keys frees is overwritten in the file. Held
    against the file's own bytes - and, where this SQLite doesn't do it unasked, against a plain delete that does
    leave them, so the test can't pass by looking in the wrong place."""
    def on_disk(text: str) -> bool:
        return any(text.encode("ascii") in f.read_bytes() for f in pics.path.parent.iterdir() if f.is_file())

    with sqlite3.connect(pics.path) as connection:
        unasked = connection.execute("PRAGMA secure_delete").fetchone()[0]
        assert connection.execute("PRAGMA journal_mode").fetchone()[0] == "delete"
        if not unasked:
            marker = "plain" + "x" * 400
            connection.execute("INSERT INTO native_keys VALUES ('nobody', ?, 1, 1)", (marker,))
            connection.commit()
            connection.execute("DELETE FROM native_keys WHERE user = 'nobody'")
            connection.commit()
    if not unasked:
        assert on_disk(marker)

    ethan = signed_in(pics, "ethan")
    first = pics.store.native_key("ethan")["sealed"]
    assert on_disk(first)
    #? rewritten by a use (the refreshed key), replaced by a newer sign-in's, then dropped with the last session
    assert send(ethan, PNG).status_code == 200
    second = pics.store.native_key("ethan")["sealed"]
    later(pics)
    laptop = signed_in(pics, "ethan")
    third = pics.store.native_key("ethan")["sealed"]
    assert len({first, second, third}) == 3 and on_disk(third)
    ethan.post(LOGOUT), laptop.post(LOGOUT)
    assert pics.store.native_keys() == []
    for sealed in (first, second, third):
        assert not on_disk(sealed)
    #? and a removed person's, and a start with logins off
    later(pics)
    signed_in(pics, "sam"), signed_in(pics, "james")
    sam, james = pics.store.native_key("sam")["sealed"], pics.store.native_key("james")["sealed"]
    pics.store.forget_person("sam")
    assert native_key.forget_all(pics.store) == 1
    assert not on_disk(sam) and not on_disk(james)


# ----------------------------------------------------------------- small

def test_with_logins_off_a_start_empties_the_kept_keys_and_says_how_many(pics, caplog):
    caplog.set_level(logging.INFO)
    signed_in(pics, "ethan"), signed_in(pics, "james")
    sealed = [row["sealed"] for row in pics.store.native_keys()]
    assert native_key.forget_all(pics.store) == 2 and pics.store.native_keys() == []
    assert "logins are off, so deadwax dropped the 2 keys to Navidrome" in caplog.text
    for secret in sealed + list(pics.native.tokens):
        assert secret not in caplog.text
    caplog.clear()
    #? nothing kept, nothing said
    assert native_key.forget_all(pics.store) == 0 and caplog.text == ""


@pytest.mark.parametrize("bad", ["pl-ethan\n", "pl-ethan/../user", "", "a" * 65, "pl ethan"])
def test_an_id_is_held_to_its_pattern_whole(bad):
    with pytest.raises(navidrome_admin.NativeError) as refused:
        navidrome_admin._checked_id(bad)
    assert refused.value.kind == "not_found"


def test_an_unlock_never_shows_its_jwt(pics):
    signed_in(pics, "ethan")
    key = kept(pics)
    assert key.jwt not in repr(key) and key.jwt not in str(key) and "ethan" in repr(key)
