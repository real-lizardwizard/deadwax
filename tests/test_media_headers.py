"""
Pictures and audio go out with headers that keep them from ever acting as a page (1.0.3).

Their bytes come from strangers: an embedded picture in a file a Soulseek peer shared, served by
the library routes or relayed from Navidrome. Each route decides which types it will name, and
GuardMedia in app.py adds the rest to every one of them - nosniff, a sandbox with nothing
allowed, and same-origin, so no other website can embed them either.

Driven through the whole app, since the headers are a middleware's.
"""

from fastapi.testclient import TestClient

from src.api.app import serves_media, start
from src.config import Config

MEDIA_HEADERS = {
    "x-content-type-options": "nosniff",
    "content-security-policy": "default-src 'none'; sandbox",
    "cross-origin-resource-policy": "same-origin",
}


def test_library_art_carries_the_media_headers(tmp_path, monkeypatch):
    album = tmp_path / "Portishead" / "Dummy (1994)"
    album.mkdir(parents=True)
    (album / "cover.jpg").write_bytes(b"\xff\xd8\xff\xe0" + bytes(5000))
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))

    response = TestClient(start()).get("/deadwax/library/art", params={"album": "Portishead/Dummy (1994)"},
                                       headers={"Accept-Encoding": "gzip"})

    assert response.status_code == 200
    assert response.headers["content-type"] == "image/jpeg"
    assert "content-encoding" not in response.headers
    for name, value in MEDIA_HEADERS.items():
        assert response.headers[name] == value


def test_a_media_routes_refusal_carries_them_too(tmp_path, monkeypatch):
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))

    response = TestClient(start()).get("/deadwax/library/tracks/picture", params={"album": "../..", "file": "x"})

    assert response.status_code == 404
    for name, value in MEDIA_HEADERS.items():
        assert response.headers[name] == value


def test_the_rest_of_the_app_is_left_alone():
    """The sandbox is for bytes nobody here made - not deadwax's own pages and JSON."""
    client = TestClient(start())

    for path in ("/deadwax/health", "/player/"):
        response = client.get(path)
        #? (2.0.0-player.61) a page carries one policy of its own - it refuses to be framed - never the sandbox
        assert response.headers.get("content-security-policy") in (None, "frame-ancestors 'none'")
        assert "sandbox" not in response.headers.get("content-security-policy", "")
        assert "cross-origin-resource-policy" not in response.headers
    assert "content-security-policy" not in client.get("/deadwax/health").headers


def test_a_media_route_answering_as_a_page_keeps_its_sandbox():
    """(2.0.0-player.61 review) The sandbox is for the day a type slips through: a media route answering text/html
    keeps it, with RefuseFrames' frame-ancestors beside it - never in its place."""
    from fastapi.responses import HTMLResponse

    app = start()

    @app.get("/deadwax/navidrome/cover/slipped")
    def slipped():
        return HTMLResponse("<script>alert(1)</script>")

    #? first, ahead of the cover route that would answer the path itself
    app.router.routes.insert(0, app.router.routes.pop())

    response = TestClient(app).get("/deadwax/navidrome/cover/slipped")

    policies = response.headers.get_list("content-security-policy")
    assert "default-src 'none'; sandbox" in policies
    assert "frame-ancestors 'none'" in policies
    assert response.headers["x-frame-options"] == "DENY"


def test_exactly_the_media_routes_are_named():
    for path in ("/deadwax/library/art", "/deadwax/library/artist/art", "/deadwax/library/disc_art",
                 "/deadwax/library/disc_art/navidrome", "/deadwax/library/tracks/picture",
                 "/deadwax/navidrome/stream/song-1", "/deadwax/navidrome/cover/al-1",
                 #? the turntable's window of a song (2.0.0-player.14): FLAC, under the same guard
                 "/deadwax/navidrome/scrub/song-1",
                 #? (2.1.24) the Cover Art Archive's fronts for the iPhone app - tests/test_coverart_relay.py
                 "/deadwax/coverart/release/30702389-5c67-4438-9ea0-2351c8de0f1d",
                 "/deadwax/coverart/release-group/b1392450-e666-3926-a536-22c65f834433",
                 #? (2.1.32) an artist picture's preview for the iPhone app - tests/test_artist_picture_relay.py
                 "/deadwax/library/artist/picture"):
        assert serves_media(path), path

    #? "/deadwax/library/art" as a prefix caught all of these, and kept their JSON from being gzipped
    for path in ("/deadwax/library/artist", "/deadwax/library/artist/search", "/deadwax/library/art/fetch",
                 "/deadwax/library/art/upload",
                 "/deadwax/library/disc_art/fetch", "/deadwax/library/tracks", "/deadwax/navidrome/status",
                 "/player/icon-512.png", "/styles/font/noto-sans/latin.woff2"):
        assert not serves_media(path), path
