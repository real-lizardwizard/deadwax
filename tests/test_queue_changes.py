"""
Live queue pick-up (3.0.30) - src/queue_changes.py and routes/queue_changes.py's GET /deadwax/me/queue/changes.

  - a save of a person's queue (POST /queue, POST /queue/at) pokes every stream THAT person holds, and nobody
    else's; a save that failed pokes nobody;
  - the poke is `{"rev", "device"}` and nothing more - the listener asks GET /queue as it always has;
  - the stream opens at once, says nothing with logins off or to the break-glass admin, and closes once its
    listener's session has ended;
  - a person may hold LISTENERS_EACH streams; a slow reader loses only repeats.

The stream's lines are read from the route's own generator inside the test's event loop, and the saves are made
from that loop too (tests/test_play_queue.py's async_client): listeners are per event loop, as in a running
deadwax there is one.
"""

import asyncio
import json

import httpx
import pytest
from fastapi.testclient import TestClient
from starlette.requests import Request

from src import auth, queue_changes as changes
from src.api.navidrome_endpoint import navidrome
from src.routes import navidrome as navidrome_routes
from src.routes import queue_changes as route
from src.users import current_user
from tests import test_personal_libraries, test_player_as_you
from tests.test_personal_libraries import NAVIDROME, signed_in
from tests.test_play_queue import AT, QUEUE, async_client, at_body, body, songs

on = test_personal_libraries.on
player = test_player_as_you.player
CHANGES = "/deadwax/me/queue/changes"


@pytest.fixture(autouse=True)
def fresh():
    changes.forget()
    navidrome_routes.forget_queue_locks()
    yield
    changes.forget()
    navidrome_routes.forget_queue_locks()


def in_this_loop(env) -> None:
    """The fake Navidrome answered from the test's own loop (the sign-ins used the TestClient's)."""
    navidrome.client = httpx.AsyncClient(transport=httpx.MockTransport(env.fake.handle), base_url=f"{NAVIDROME}/rest")


def request_of(env, signed) -> Request:
    cookie = f"{auth.COOKIE}={signed.cookies[auth.COOKIE]}".encode() if signed is not None else b""
    return Request({"type": "http", "method": "GET", "path": CHANGES, "headers": [(b"cookie", cookie)] if cookie else [],
                    "query_string": b"", "app": env.app})


async def opened(env, signed, user: str):
    """A stream of `user`'s, its opening line read - the router's guard run first, as it is on a real request (it
    leaves on the request whose Navidrome login the asker has, which is how the break-glass admin is told)."""
    request = request_of(env, signed)
    assert await asyncio.to_thread(current_user, request) == user
    answer = await route.queue_changes(request, user=user)
    lines = answer.body_iterator
    assert await asyncio.wait_for(lines.__anext__(), 5) == ":\n\n"
    return answer, lines


def poke_of(line: str) -> dict:
    assert line.startswith("event: changed\ndata: ") and line.endswith("\n\n"), line
    return json.loads(line[len("event: changed\ndata: "):])


async def nothing_within(lines, seconds: float = 0.2) -> bool:
    """Whether the stream says nothing in `seconds` (its next line left waiting, as a reader's would be)."""
    waiting = asyncio.ensure_future(lines.__anext__())
    done, _ = await asyncio.wait({waiting}, timeout=seconds)
    waiting.cancel()
    await asyncio.gather(waiting, return_exceptions=True)
    return not done


# ----------------------------------------------------------------- who is listening (src/queue_changes.py)

def test_a_poke_reaches_every_stream_of_that_person_and_nobody_elses():
    async def go():
        phone, desk, other = changes.listen("ethan"), changes.listen("ethan"), changes.listen("james")
        told = changes.publish("ethan", 7, "phone-device-01")
        return told, phone.get_nowait(), desk.get_nowait(), other.empty(), changes.publish("nobody", 1, "x-device-000")

    assert asyncio.run(go()) == (2, {"rev": 7, "device": "phone-device-01"}, {"rev": 7, "device": "phone-device-01"}, True, 0)


def test_a_stream_that_ended_is_poked_no_more():
    async def go():
        phone, desk = changes.listen("ethan"), changes.listen("ethan")
        changes.stop("ethan", phone)
        told = changes.publish("ethan", 1, "desk-device-02")
        changes.stop("ethan", desk)
        return told, phone.empty(), desk.qsize(), changes.listening("ethan"), changes.publish("ethan", 2, "desk-device-02")

    assert asyncio.run(go()) == (1, True, 1, 0, 0)


def test_a_slow_reader_keeps_the_newest_pokes_and_never_blocks_a_save():
    async def go():
        pokes = changes.listen("ethan")
        for rev in range(1, changes.WAITING_EACH + 4):
            changes.publish("ethan", rev, "desk-device-02")
        return [pokes.get_nowait()["rev"] for _ in range(pokes.qsize())]

    assert asyncio.run(go()) == [4, 5, 6, 7]


def test_one_person_holds_sixteen_streams_and_the_next_is_refused_until_one_ends():
    async def go():
        held = [changes.listen("ethan") for _ in range(changes.LISTENERS_EACH)]
        refused = changes.listen("ethan")
        others = changes.listen("james")
        changes.stop("ethan", held[0])
        return all(q is not None for q in held), refused, others is not None, changes.listen("ethan") is not None

    assert asyncio.run(go()) == (True, None, True, True)


def test_a_stream_answered_but_never_read_holds_no_place(player):
    """A reader gone before the response began: the generator is never entered, so nothing was registered."""
    ethan = signed_in(player, "ethan")

    async def go():
        request = request_of(player, ethan)
        await asyncio.to_thread(current_user, request)
        answer = await route.queue_changes(request, user="ethan")
        return answer.status_code, changes.listening("ethan")

    assert asyncio.run(go()) == (200, 0)


def test_another_event_loops_streams_are_never_poked_and_dont_count():
    async def first():
        return [changes.listen("ethan") for _ in range(changes.LISTENERS_EACH)]

    old = asyncio.run(first())

    async def second():
        told = changes.publish("ethan", 1, "desk-device-02")
        mine = changes.listen("ethan")
        return told, changes.full("ethan"), mine is not None, changes.listening("ethan")

    assert asyncio.run(second()) == (0, False, True, 1)
    assert all(q.empty() for q in old)


# ----------------------------------------------------------------- the stream

def test_a_full_save_and_a_position_save_each_poke_the_savers_other_devices(player):
    ethan, james = signed_in(player, "ethan"), signed_in(player, "james")
    ids = songs(player, 3)

    async def go():
        in_this_loop(player)
        _, mine = await opened(player, ethan, "ethan")
        _, theirs = await opened(player, james, "james")
        async with async_client(player, ethan) as client:
            saved = (await client.post(QUEUE, json=body(ids, device="desk-device-02", label="Mac"))).json()
            full = poke_of(await asyncio.wait_for(mine.__anext__(), 5))
            moved = (await client.post(AT, json=at_body(saved["ids_rev"], 2, device="desk-device-02", label="Mac"))).json()
            at = poke_of(await asyncio.wait_for(mine.__anext__(), 5))
        return saved, full, moved, at, await nothing_within(theirs)

    saved, full, moved, at, james_heard_nothing = asyncio.run(go())
    assert saved == {"rev": 1, "ids_rev": 1} and moved == {"rev": 2, "ids_rev": 1}
    #? the rev and who saved - no ids, no songs, no second: the listener asks GET /queue as it always has
    assert full == {"rev": 1, "device": "desk-device-02"} and at == {"rev": 2, "device": "desk-device-02"}
    assert james_heard_nothing


def test_a_save_that_failed_pokes_nobody(player):
    ethan = signed_in(player, "ethan")
    ids = songs(player, 2)

    async def go():
        in_this_loop(player)
        _, mine = await opened(player, ethan, "ethan")
        async with async_client(player, ethan) as client:
            assert (await client.post(QUEUE, json=body(ids))).status_code == 200
            poke_of(await asyncio.wait_for(mine.__anext__(), 5))
            #? a position save against ids nobody saved: a 409, nothing written
            stale = await client.post(AT, json=at_body(99, 0))
            #? and a full save Navidrome doesn't take
            navidrome.client = httpx.AsyncClient(transport=httpx.MockTransport(lambda request: httpx.Response(500)),
                                                 base_url=f"{NAVIDROME}/rest")
            refused = await client.post(QUEUE, json=body(ids[::-1]))
        return stale.status_code, refused.status_code, await nothing_within(mine)

    stale, refused, quiet = asyncio.run(go())
    assert stale == 409 and refused >= 500 and quiet


def test_the_stream_answers_as_an_event_stream_nothing_may_buffer_or_keep(player):
    ethan = signed_in(player, "ethan")

    async def go():
        answer, lines = await opened(player, ethan, "ethan")
        listening = changes.listening("ethan")
        await lines.aclose()
        return answer, listening, changes.listening("ethan")

    answer, while_open, after = asyncio.run(go())
    assert answer.media_type == "text/event-stream"
    assert answer.headers["cache-control"] == "no-store" and answer.headers["x-accel-buffering"] == "no"
    assert (while_open, after) == (1, 0), "a stream closed stops listening"


def test_the_stream_closes_once_its_listeners_session_has_ended(player):
    ethan = signed_in(player, "ethan")

    async def go():
        _, lines = await opened(player, ethan, "ethan")
        changes.publish("ethan", 1, "desk-device-02")
        first = poke_of(await asyncio.wait_for(lines.__anext__(), 5))
        await asyncio.to_thread(auth.end_user_sessions, player.store, "ethan", auth.PASSWORD_RESET)
        changes.publish("ethan", 2, "desk-device-02")
        with pytest.raises(StopAsyncIteration):
            await asyncio.wait_for(lines.__anext__(), 5)
        return first, changes.listening("ethan")

    assert asyncio.run(go()) == ({"rev": 1, "device": "desk-device-02"}, 0)


def test_the_stream_closes_at_its_next_keepalive_once_the_session_has_ended(player, monkeypatch):
    """With nothing saved either: the keepalive is what asks."""
    ethan = signed_in(player, "ethan")
    monkeypatch.setattr(route, "KEEPALIVE_SECONDS", 0.05)

    async def go():
        _, lines = await opened(player, ethan, "ethan")
        assert await asyncio.wait_for(lines.__anext__(), 5) == ":\n\n"
        await asyncio.to_thread(auth.end_user_sessions, player.store, "ethan", auth.PASSWORD_RESET)
        with pytest.raises(StopAsyncIteration):
            await asyncio.wait_for(lines.__anext__(), 5)
        return changes.listening("ethan")

    assert asyncio.run(go()) == 0


def test_a_reader_gone_mid_stream_gives_its_place_back(player):
    """What Starlette does when the reader goes: the task reading the stream is cancelled, wherever it waits - here
    inside the wait for a poke."""
    ethan = signed_in(player, "ethan")

    async def go():
        _, lines = await opened(player, ethan, "ethan")
        reading = asyncio.ensure_future(lines.__anext__())
        await asyncio.sleep(0.05)
        held = changes.listening("ethan")
        reading.cancel()
        await asyncio.gather(reading, return_exceptions=True)
        return held, changes.listening("ethan"), changes.publish("ethan", 1, "desk-device-02")

    assert asyncio.run(go()) == (1, 0, 0)


def test_a_keepalive_goes_out_when_nothing_is_saved(player, monkeypatch):
    ethan = signed_in(player, "ethan")
    monkeypatch.setattr(route, "KEEPALIVE_SECONDS", 0.05)

    async def go():
        _, lines = await opened(player, ethan, "ethan")
        return await asyncio.wait_for(lines.__anext__(), 5)

    assert asyncio.run(go()) == ":\n\n"


def test_a_seventeenth_stream_is_a_429_in_words(player):
    ethan = signed_in(player, "ethan")

    async def go():
        held = [await opened(player, ethan, "ethan") for _ in range(changes.LISTENERS_EACH)]
        try:
            request = request_of(player, ethan)
            await asyncio.to_thread(current_user, request)
            await route.queue_changes(request, user="ethan")
        except Exception as refused:
            return len(held), getattr(refused, "status_code", None), getattr(refused, "detail", None)
        return len(held), None, None

    assert asyncio.run(go()) == (16, 429, route.TOO_MANY)


def test_with_logins_off_the_stream_opens_and_is_never_poked(player, monkeypatch):
    """One queue for everyone: a paused player never takes somebody else's, so nobody is told of a save."""
    from src.config import Config
    from src.users import LOCAL_USER
    monkeypatch.setattr(Config, "AUTH_MODE", "off")
    ids = songs(player, 2)

    async def go():
        in_this_loop(player)
        _, lines = await opened(player, None, LOCAL_USER)
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=player.app), base_url="http://testserver") as client:
            saved = await client.post(QUEUE, json=body(ids))
        return saved.status_code, changes.listening(LOCAL_USER), await nothing_within(lines)

    assert asyncio.run(go()) == (200, 0, True)


def test_the_break_glass_admin_is_never_poked(on):
    glass = signed_in(on, auth.BREAK_GLASS_USER)

    async def go():
        _, lines = await opened(on, glass, auth.BREAK_GLASS_USER)
        changes.publish(auth.BREAK_GLASS_USER, 1, "desk-device-02")
        return changes.listening(auth.BREAK_GLASS_USER), await nothing_within(lines)

    assert asyncio.run(go()) == (0, True)


def test_signed_out_there_is_no_stream(player):
    assert TestClient(player.app).get(CHANGES).status_code == 401
    assert changes.listening("ethan") == 0


def test_the_stream_opens_at_once_through_every_middleware_ungzipped():
    """Driven through the whole app, as the event log's is (test_log_stream.py): the middleware is what would hold
    a stream shut until its first line, or gzip it."""
    from src.api.app import start

    app = start()  # no lifespan; logins off, so the implicit admin and a stream that says nothing
    sent = []

    async def receive():
        await asyncio.sleep(3600)
        return {"type": "http.disconnect"}

    async def send(message):
        sent.append(message)

    scope = {
        "type": "http", "asgi": {"version": "3.0"}, "http_version": "1.1", "method": "GET", "scheme": "http",
        "path": CHANGES, "root_path": "", "raw_path": CHANGES.encode(), "query_string": b"",
        "headers": [(b"host", b"test"), (b"accept-encoding", b"gzip")], "server": ("test", 80), "client": ("page", 1),
    }

    async def go():
        stream = asyncio.create_task(app(scope, receive, send))
        try:
            for _ in range(100):
                if any(m["type"] == "http.response.body" for m in sent):
                    break
                await asyncio.sleep(0.01)
        finally:
            stream.cancel()
            await asyncio.gather(stream, return_exceptions=True)

    asyncio.run(go())

    assert sent and sent[0]["type"] == "http.response.start" and sent[0]["status"] == 200
    headers = dict(sent[0]["headers"])
    assert headers[b"content-type"].startswith(b"text/event-stream")
    assert b"content-encoding" not in headers and headers[b"x-accel-buffering"] == b"no"
    assert sent[1]["body"] == b":\n\n"
