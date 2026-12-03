"""
The Cover Art Archive client: what it asks for, and who it says is asking.

Two things changed together and both are pinned here. The size is a setting now - `full` fetches
the original upload rather than the 500px thumbnail that used to be the only choice - and the
user agent is built from the contact and the running version rather than typed by hand. And
(2.0.0-player.42) why no cover came back: a release with none is a 404 from /library/art/fetch, an
Archive that couldn't be reached or answered badly a 502 - which a run of Get covers counts apart.

Driven through httpx's MockTransport, so these exercise the real client with no network.

And, last (2.1.72), the cover relay's own client - ArchiveFronts, whose tests are tests/test_coverart_relay.py - asked
directly for the front as it was uploaded: the address, its cap and its deadline, each apart from the thumbnails'.
"""

import asyncio
from pathlib import Path

import httpx
import pytest
from fastapi import HTTPException

from src import __version__
from src.api import coverart_endpoint as E
from src.api.coverart_endpoint import BASE_URL, CoverArtClient, cover_art_path
from src.config import Config

JPEG = b"\xff\xd8\xff\xe0" + b"\x00" * 4096


def jpeg(request: httpx.Request) -> httpx.Response:
    return httpx.Response(200, headers={"content-type": "image/jpeg"}, content=JPEG)


def fetch(handler, size=None):
    """fetch_front against a fake Archive. Returns the art and every request it made."""
    seen: list[httpx.Request] = []

    def record(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        return handler(request)

    async def go():
        client = CoverArtClient()
        client.client = httpx.AsyncClient(base_url=BASE_URL, transport=httpx.MockTransport(record))
        try:
            return await client.fetch_front("mb-1", size)
        finally:
            await client.close_client()

    return asyncio.run(go()), seen


# ---------------------------------------------------------------- sizes

@pytest.mark.parametrize("size, path", [
    ("250", "/release/mb-1/front-250"),
    ("500", "/release/mb-1/front-500"),
    ("1200", "/release/mb-1/front-1200"),
    #? the bare front redirects to the original upload
    ("full", "/release/mb-1/front"),
])
def test_each_size_asks_for_the_matching_image(size, path):
    assert cover_art_path("mb-1", size) == path


def test_an_unrecognised_size_asks_for_the_default():
    """The value can come from a database row edited by hand, and front-huge could only 404."""
    assert cover_art_path("mb-1", "huge") == "/release/mb-1/front-500"


def test_500_is_still_what_you_get_unless_you_choose_otherwise(monkeypatch):
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "500")

    _, seen = fetch(jpeg)

    assert seen[0].url.path == "/release/mb-1/front-500"


def test_the_configured_size_is_what_gets_fetched(monkeypatch):
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "full")

    art, seen = fetch(jpeg)

    assert art == (JPEG, "image/jpeg")
    assert [request.url.path for request in seen] == ["/release/mb-1/front"]


def test_an_original_that_is_not_an_image_falls_back_to_1200(monkeypatch):
    """The Archive takes PDFs, and a release's front can be one. Its thumbnails are always JPEGs."""
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "full")

    def pdf_first(request: httpx.Request) -> httpx.Response:
        if request.url.path.endswith("/front"):
            return httpx.Response(200, headers={"content-type": "application/pdf"},
                                  content=b"%PDF" + b"\x00" * 4096)
        return jpeg(request)

    art, seen = fetch(pdf_first)

    assert art == (JPEG, "image/jpeg")
    assert [request.url.path for request in seen] == ["/release/mb-1/front", "/release/mb-1/front-1200"]


def test_a_release_with_no_cover_is_not_asked_again_at_another_size(monkeypatch):
    """A 404 is a fact about the release. Asking for a smaller copy of nothing is still nothing."""
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "full")

    art, seen = fetch(lambda request: httpx.Response(404))

    assert art is None
    assert len(seen) == 1


# ---------------------------------------------------------------- who is asking

def test_the_archive_is_told_who_is_asking_and_which_version(monkeypatch):
    monkeypatch.setattr(Config, "MUSICBRAINZ_EMAIL", "me@example.com")

    _, seen = fetch(jpeg)

    assert seen[0].headers["user-agent"] == f"deadwax/{__version__} ( me@example.com )"


def test_a_contact_changed_in_the_settings_tab_is_sent_without_a_restart(monkeypatch):
    """The client lives as long as the process, so the header is set per request, not per client."""
    agents: list[str] = []

    def record(request: httpx.Request) -> httpx.Response:
        agents.append(request.headers["user-agent"])
        return jpeg(request)

    async def go():
        client = CoverArtClient()
        client.client = httpx.AsyncClient(base_url=BASE_URL, transport=httpx.MockTransport(record))
        monkeypatch.setattr(Config, "MUSICBRAINZ_EMAIL", "old@example.com")
        await client.fetch_front("mb-1")
        monkeypatch.setattr(Config, "MUSICBRAINZ_EMAIL", "new@example.com")
        await client.fetch_front("mb-1")
        await client.close_client()

    asyncio.run(go())

    assert "old@example.com" in agents[0]
    assert "new@example.com" in agents[1]


# ---------------------------------------------------------------- none, or no answer (2.0.0-player.42)
#? "the release has no cover" is a fact about the release; "the Archive didn't give one" is worth
#? trying again - and a run of Get covers counts the two apart only if the route says which it was

def why(handler):
    """fetch_front_why against a fake Archive."""
    async def go():
        client = CoverArtClient()
        client.client = httpx.AsyncClient(base_url=BASE_URL, transport=httpx.MockTransport(handler))
        try:
            return await client.fetch_front_why("mb-1")
        finally:
            await client.close_client()

    return asyncio.run(go())


def unreachable(request: httpx.Request) -> httpx.Response:
    raise httpx.ConnectError("the Archive went away", request=request)


def error_page(request: httpx.Request) -> httpx.Response:
    return httpx.Response(200, headers={"content-type": "image/jpeg"}, content=b"\xff\xd8 an error page")


@pytest.mark.parametrize("handler, reason", [
    (lambda request: httpx.Response(404), "missing"),
    (unreachable, "unreachable"),
    (lambda request: httpx.Response(503), "failed"),
    (lambda request: httpx.Response(500), "failed"),
    (error_page, "truncated"),
])
def test_why_no_cover_came_back_is_said(handler, reason):
    assert why(handler) == (None, reason)


def test_a_cover_is_ok_and_fetch_front_still_gives_only_the_art():
    assert why(jpeg) == ((JPEG, "image/jpeg"), "ok")
    art, _ = fetch(lambda request: httpx.Response(503))
    assert art is None


def test_no_release_to_ask_about_is_none_to_find():
    assert asyncio.run(CoverArtClient().fetch_front_why("")) == (None, "missing")


@pytest.fixture
def cover_route(tmp_path, monkeypatch):
    from src.routes import library as routes
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "500")
    monkeypatch.setattr(routes, "forget_cached_album", lambda path: None)
    return routes


def get_cover(routes, monkeypatch, handler):
    """POST /library/art/fetch for the seeded album - the plain path a bulk run takes - through the real
    client against a fake Archive."""
    from types import SimpleNamespace

    from tests.test_retag import seed

    async def go():
        client = CoverArtClient()
        client.client = httpx.AsyncClient(base_url=BASE_URL, transport=httpx.MockTransport(handler))
        monkeypatch.setattr(routes, "coverart_client", client)
        try:
            return await routes.fetch_cover_art(SimpleNamespace(app=SimpleNamespace(state=SimpleNamespace())),
                                                routes.CoverArtRequest(album_path="Tame Impala/The Slow Rush (2020)"))
        finally:
            await client.close_client()

    seed(Path(Config.LIBRARY_PATH), musicbrainz_albumid="rel-1")
    return asyncio.run(go())


def test_the_cover_route_saves_the_releases_cover(cover_route, monkeypatch, tmp_path):
    answer = get_cover(cover_route, monkeypatch, jpeg)
    assert answer["written"] == "cover.jpg"
    assert (tmp_path / "Tame Impala" / "The Slow Rush (2020)" / "cover.jpg").read_bytes() == JPEG


def test_the_cover_route_answers_404_only_when_the_release_has_no_cover(cover_route, monkeypatch):
    with pytest.raises(HTTPException) as refused:
        get_cover(cover_route, monkeypatch, lambda request: httpx.Response(404))
    assert (refused.value.status_code, refused.value.detail) == (404, "the Cover Art Archive has no front cover for that release")


@pytest.mark.parametrize("handler, detail", [
    (unreachable, "the Cover Art Archive couldn't be reached - try again"),
    (lambda request: httpx.Response(503), "the cover couldn't be downloaded from the Cover Art Archive - try again"),
    (error_page, "the cover couldn't be downloaded from the Cover Art Archive - try again"),
])
def test_an_archive_that_gave_no_answer_is_a_502_never_none_on_the_archive(cover_route, monkeypatch, tmp_path, handler, detail):
    """Before 2.0.0-player.42 every one of these was a 404 "has no front cover", which a bulk run counted as
    "had none on the Archive" - during one of the Archive's outages, every album of the run."""
    with pytest.raises(HTTPException) as refused:
        get_cover(cover_route, monkeypatch, handler)
    assert (refused.value.status_code, refused.value.detail) == (502, detail)
    assert not (tmp_path / "Tame Impala" / "The Slow Rush (2020)" / "cover.jpg").exists()


# ---------------------------------------------------------------- the 1200px fallback's own answer
#? at COVER_ART_SIZE=full an original that isn't a savable image is asked for again at 1200px, and it is
#? THAT request's answer that says why there's no cover - a release whose 1200px copy is a 404 has none
#? (counted "had none on the Archive"), never "not an image" (counted failed, try again)

def pdf_then(fallback):
    """The original a PDF, the 1200px copy whatever `fallback` answers."""
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.path.endswith("/front"):
            return httpx.Response(200, headers={"content-type": "application/pdf"}, content=b"%PDF" + b"\x00" * 4096)
        return fallback(request)

    return handler


@pytest.mark.parametrize("fallback, reason", [
    (lambda request: httpx.Response(404), "missing"),
    (unreachable, "unreachable"),
    (lambda request: httpx.Response(503), "failed"),
])
def test_after_the_1200_fallback_why_is_the_fallbacks_answer(monkeypatch, fallback, reason):
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "full")
    assert why(pdf_then(fallback)) == (None, reason)


def test_after_the_1200_fallback_a_cover_is_ok(monkeypatch):
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "full")
    assert why(pdf_then(jpeg)) == ((JPEG, "image/jpeg"), "ok")


@pytest.mark.parametrize("fallback, status, detail", [
    (lambda request: httpx.Response(404), 404, "the Cover Art Archive has no front cover for that release"),
    (unreachable, 502, "the Cover Art Archive couldn't be reached - try again"),
])
def test_the_cover_route_follows_the_1200_fallbacks_answer(cover_route, monkeypatch, fallback, status, detail):
    monkeypatch.setattr(Config, "COVER_ART_SIZE", "full")
    with pytest.raises(HTTPException) as refused:
        get_cover(cover_route, monkeypatch, pdf_then(fallback))
    assert (refused.value.status_code, refused.value.detail) == (status, detail)


# ---------------------------------------------------------------- the relay's client, asked for the original (2.1.72)
#? ArchiveFronts (the cover relay's fetch) asked directly, with no app around it: the front as it was uploaded is the
#? bare `front`, under a cap and a deadline of its own - the thumbnails' unmoved

RELAY_MBID = "30702389-5c67-4438-9ea0-2351c8de0f1d"


def relay_front(handler, size: str, kind: str = "release"):
    """ArchiveFronts.front against a fake Archive: what it returned - or the exception it raised - and each request."""
    seen: list[httpx.Request] = []

    async def record(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        answer = handler(request)
        return await answer if asyncio.iscoroutine(answer) else answer

    async def go():
        fronts = E.ArchiveFronts()
        fronts._client = httpx.AsyncClient(transport=httpx.MockTransport(record), follow_redirects=False)
        try:
            return await fronts.front(kind, RELAY_MBID, size)
        except Exception as e:
            return e
        finally:
            await fronts.close_client()

    return asyncio.run(go()), seen


class Undeclared(httpx.AsyncByteStream):
    """A body a thousand bytes at a time, its length not declared - so it is the counting that refuses it."""

    def __init__(self, count: int):
        self.count = count

    async def __aiter__(self):
        for _ in range(self.count // 1000):
            yield b"x" * 1000


def sized(count: int):
    return lambda request: httpx.Response(200, headers={"content-type": "image/png"}, stream=Undeclared(count))


@pytest.mark.parametrize("kind, size, path", [
    ("release", "full", f"/release/{RELAY_MBID}/front"),
    ("release-group", "full", f"/release-group/{RELAY_MBID}/front"),
    ("release", "1200", f"/release/{RELAY_MBID}/front-1200"),
    ("release-group", "250", f"/release-group/{RELAY_MBID}/front-250"),
])
def test_the_relays_client_asks_the_bare_front_for_the_original(kind, size, path):
    got, seen = relay_front(jpeg, size, kind)

    assert got == (JPEG, "image/jpeg")
    assert [(request.url.host, request.url.path) for request in seen] == [("coverartarchive.org", path)]
    assert seen[0].headers["accept-encoding"] == "identity"


def test_the_relays_client_gives_the_original_30_mb_and_a_minute():
    assert (E.FRONT_ORIGINAL_MAX_BYTES, E.FRONT_MAX_BYTES) == (30 << 20, 4 << 20)
    assert (E.FRONT_ORIGINAL_DEADLINE_SECONDS, E.FRONT_DEADLINE_SECONDS) == (60.0, 20.0)


def test_the_relays_client_counts_an_original_against_its_own_cap(monkeypatch):
    monkeypatch.setattr(E, "FRONT_ORIGINAL_MAX_BYTES", 10_000)

    #? past the original's cap: refused as it is counted - and the same bytes as a thumbnail, under its 4 MB, pass
    refused, _ = relay_front(sized(20_000), "full")
    assert isinstance(refused, E.ArchiveRefused) and "more than" in str(refused)
    assert relay_front(sized(20_000), "1200")[0] == (b"x" * 20_000, "image/png")
    assert relay_front(sized(10_000), "full")[0] == (b"x" * 10_000, "image/png")


def test_the_relays_client_counts_a_thumbnail_against_its_own_cap(monkeypatch):
    monkeypatch.setattr(E, "FRONT_MAX_BYTES", 10_000)

    assert isinstance(relay_front(sized(20_000), "1200")[0], E.ArchiveRefused)
    assert relay_front(sized(20_000), "full")[0] == (b"x" * 20_000, "image/png")


def test_the_relays_client_refuses_an_original_declared_past_its_cap(monkeypatch):
    monkeypatch.setattr(E, "FRONT_ORIGINAL_MAX_BYTES", 10_000)

    def declared(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, headers={"content-type": "image/jpeg", "content-length": "10001"},
                              content=b"x" * 10_001)

    refused, _ = relay_front(declared, "full")
    assert isinstance(refused, E.ArchiveRefused) and "past" in str(refused)


@pytest.mark.parametrize("location", ["https://example.com/original.jpg", "http://127.0.0.1/original.jpg",
                                      "https://archive.org.example.com/original.jpg"])
def test_the_relays_client_follows_an_original_only_to_the_archives_hosts(location):
    refused, seen = relay_front(lambda request: httpx.Response(307, headers={"location": location}), "full")

    assert isinstance(refused, E.ArchiveRefused)
    assert [request.url.host for request in seen] == ["coverartarchive.org"]


def test_the_relays_client_keeps_its_three_outcomes_for_an_original():
    def pdf(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, headers={"content-type": "application/pdf"}, content=b"%PDF" + b"\x00" * 4096)

    assert relay_front(lambda request: httpx.Response(404), "full")[0] is None
    assert isinstance(relay_front(lambda request: httpx.Response(503), "full")[0], E.ArchiveDown)
    assert isinstance(relay_front(unreachable, "full")[0], E.ArchiveDown)
    assert isinstance(relay_front(pdf, "full")[0], E.ArchiveRefused)


def test_the_relays_client_gives_an_original_its_own_deadline(monkeypatch):
    """An Archive a second late with everything, against three seconds for an original and a hundredth for a
    thumbnail: the original comes - the thumbnails' deadline isn't its own - and a thumbnail is slow, the original's
    not being its own either. A second of room each side of both."""
    monkeypatch.setattr(E, "FRONT_ORIGINAL_DEADLINE_SECONDS", 3.0)
    monkeypatch.setattr(E, "FRONT_DEADLINE_SECONDS", 0.01)

    async def late(request: httpx.Request) -> httpx.Response:
        await asyncio.sleep(1.0)
        return jpeg(request)

    assert relay_front(late, "full")[0] == (JPEG, "image/jpeg")
    assert isinstance(relay_front(late, "250")[0], E.ArchiveSlow)
