"""
The iPhone app's artist tools (Phase 8, slice 5 - notes/ios-specs/phase8-managing.md 4; notes/ios.md "The artist tools on
the phone") against the eight routes they ask, read from the app's own source (ios/DeadwaxKit/Sources/DeadwaxCore:
ArtistManage.swift, ArtistManageFlow.swift, ArtistManageClient.swift, Routes.swift) and held to the server's:

- what it SENDS - ArtistImagesBody, ArtistSearchBody, ArtistRefileBody - every key one the model it is posted to
  declares (pydantic drops an undeclared one without a word), and posted as the phone posts them to the real routes;
- what it READS - ArtistSummary from the real `/library/artist`, ArtistImagesPreview and its candidates, kinds and
  sources from the real images preview, ArtistImagesApplied from a real save, ArtistMatchesAnswer from the real search,
  ArtistRefilePlan and RefileMove from a real refile preview and ArtistRefileApplied from a real move - over a real
  folder of real FLACs, MusicBrainz and fanart.tv faked (nothing here calls out);
- how long it waits - each wait the server's worst case read from its source, and the relay's cap and deadline;
- who may: the tools by the permission each route needs (tests/test_logins.py ROUTES);
- and that its writes, sent with no Origin or Referer, are what the same-origin guard lets through.
"""

import inspect
import re
import sys
from contextlib import asynccontextmanager
from pathlib import Path
from types import SimpleNamespace

import httpx
import pytest
from fastapi.testclient import TestClient
from mutagen.flac import FLAC

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import library  # noqa: E402
from src.api import artist_images_endpoint as images_endpoint  # noqa: E402
from src.api import same_origin  # noqa: E402
from src.api.app import start  # noqa: E402
from src.api.musicbrainz_endpoint import MusicBrainzClient, RateLimit  # noqa: E402
from src.config import Config  # noqa: E402
from src.routes import library as route  # noqa: E402
from src.store import JobStore  # noqa: E402
from tests.test_ios_contract import CORE, coding_keys, swift_function, swift_struct  # noqa: E402
from tests.test_logins import ROUTES  # noqa: E402
from tests.test_retag import write_flac  # noqa: E402

APP = CORE.parent.parent.parent / "App"
YE = "e30b8d67-3d5c-4ad3-9a8a-3a1d0c6b7c11"
OLD = "Kanye West"
NOW = "Ye"
THUMB = f"https://assets.fanart.tv/fanart/music/{YE}/artistthumb/ye-a.jpg"
BANNER = f"https://assets.fanart.tv/fanart/music/{YE}/musicbanner/ye-b.jpg"


def reads(struct: str) -> set[str]:
    """Every JSON name a Decodable struct reads: its CodingKeys (each of these models reads every key it names)."""
    keys = coding_keys(swift_struct(struct))
    assert keys is not None, f"{struct} has no CodingKeys"
    return set(keys.values())


def sends(struct: str) -> set[str]:
    """Every key an Encodable struct can send: the keys its CodingKeys name (its encode(to:) writes no other)."""
    return reads(struct)


def timeouts() -> dict[str, float]:
    text = (CORE / "Routes.swift").read_text(encoding="utf-8")
    literal = re.search(r"public static let timeouts: \[Endpoint: Double\] = \[([^\]]*)\]", text)
    return {name: float(seconds) for name, seconds in re.findall(r"(\w+): ([\d.]+)", literal.group(1))}


def waits(name: str) -> float:
    """One of ArtistWaits' own figures, read from its source."""
    text = (CORE / "ArtistManageFlow.swift").read_text(encoding="utf-8")
    found = re.search(rf"public static let {name}(?:: Double)? = ([\d_*. ]+)\n", text)
    assert found, f"ArtistWaits has no {name}"
    return float(eval(found.group(1).replace("_", "")))  # noqa: S307 - a literal of digits, points and *


def album(root: Path, folder: str, name: str, albumartist: str, titles=("One", "Two"), mbid=YE) -> Path:
    """An album as deadwax files one: the album artist and its MusicBrainz id in every track - or none, with no `mbid`."""
    directory = root / folder / name
    for n, title in enumerate(titles, start=1):
        path = write_flac(directory / f"{n:02d} {title}.flac", album=name, albumartist=albumartist,
                          artist=albumartist, title=title, tracknumber=str(n), date="2021")
        tags = FLAC(str(path))
        if mbid:
            tags["musicbrainz_albumartistid"] = [mbid]
        tags.save()
    return directory


def jpeg(name: str) -> bytes:
    return b"\xff\xd8\xff\xe0" + f"{name} ".encode() * 200


class MusicBrainz:
    """Ye, as MusicBrainz answers for them: their name now, an alias the old folder goes by."""

    async def get_artist(self, mbid):
        return {"id": mbid, "name": NOW, "disambiguation": "rapper", "type": "Person", "country": "US",
                "aliases": [{"name": OLD}], "relations": [], "genres": [], "tags": []}

    async def search_artists(self, name, limit=5):
        return {"artists": [{"id": YE, "name": NOW, "score": 100, "disambiguation": "rapper", "type": "Person",
                             "country": "US", "aliases": [{"name": OLD}]},
                            {"name": "no id at all", "score": 40}]}


def fanarttv(request: httpx.Request) -> httpx.Response:
    if request.url.host == "webservice.fanart.tv":
        return httpx.Response(200, json={
            "artistthumb": [{"url": THUMB.replace("https://", "http://"), "likes": "3"}],
            "musicbanner": [{"url": BANNER.replace("https://", "http://")}],
        })
    if str(request.url).startswith("https://assets.fanart.tv/"):
        return httpx.Response(200, headers={"content-type": "image/jpeg"}, content=jpeg(request.url.path))
    return httpx.Response(404)


@asynccontextmanager
async def no_lifespan(app):
    yield


@pytest.fixture
def env(tmp_path, monkeypatch):
    root = tmp_path / "music"
    album(root, OLD, "Donda (2021)", OLD)
    album(root, OLD, "Jesus Is King (2019)", OLD)
    album(root, NOW, "Vultures 1 (2024)", NOW)
    (root / OLD / "artist.jpg").write_bytes(jpeg("portrait"))
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(root))
    monkeypatch.setattr(Config, "NAVIDROME_URL", None)
    monkeypatch.setattr(Config, "AUTH_MODE", "off")
    monkeypatch.setattr(Config, "FANARTTV_KEY", "a-project-key")
    monkeypatch.setattr(Config, "FANARTTV_PERSONAL_KEY", None)
    monkeypatch.setattr(Config, "THEAUDIODB_KEY", None)
    monkeypatch.setattr(route, "_cache_loaded_for", None)
    monkeypatch.setattr(route.artist_images_client, "_client",
                        httpx.AsyncClient(transport=httpx.MockTransport(fanarttv), follow_redirects=True))
    library.clear_scan_cache()
    store = JobStore(str(tmp_path / "state" / "deadwax.db"))
    store.init()
    app = start()
    app.router.lifespan_context = no_lifespan
    app.state.poller_task = SimpleNamespace(done=lambda: False)
    app.state.store = store
    app.state.musicbrainz_client = MusicBrainz()
    with TestClient(app) as client:
        yield SimpleNamespace(client=client, root=root)
    library.clear_scan_cache()


# ---------------------------------------------------------------------------- what the phone sends

def test_every_body_the_phone_posts_is_the_servers_model():
    assert sends("ArtistImagesBody") == {"artist", "artist_mbid", "choices", "replace"}
    assert sends("ArtistImagesBody") <= set(route.ArtistImagesRequest.model_fields)
    assert sends("ArtistSearchBody") == {"query"} <= set(route.ArtistSearchRequest.model_fields)
    assert sends("ArtistRefileBody") == {"artist", "artist_mbid"} <= set(route.ArtistRefileRequest.model_fields)
    # no id is no key at all (Swift's encodeIfPresent): the model's own default, as the web's null is
    assert route.ArtistImagesRequest(artist="Ye").artist_mbid is None
    assert route.ArtistRefileRequest(artist="Ye").artist_mbid is None


def test_the_writes_pass_the_same_origin_guard():
    assert same_origin.refusal("POST", {"content-type": "application/json"}) is None
    for file in ("DeadwaxClient.swift", "ArtistManageClient.swift"):
        text = (CORE / file).read_text(encoding="utf-8")
        assert '"Origin"' not in text and '"Referer"' not in text, file


def test_the_routes_are_the_servers_by_method_path_and_query():
    text = (CORE / "Routes.swift").read_text(encoding="utf-8")
    for name, method, path, query in (
            ("libraryArtist", "GET", "/deadwax/library/artist", '["name"]'),
            ("artistArt", "GET", "/deadwax/library/artist/art", '["artist", "kind"]'),
            ("artistImagesPreview", "POST", "/deadwax/library/artist/images/preview", "[]"),
            ("artistImagesApply", "POST", "/deadwax/library/artist/images/apply", "[]"),
            ("artistPicture", "GET", "/deadwax/library/artist/picture", '["url"]'),
            ("artistSearch", "POST", "/deadwax/library/artist/search", "[]"),
            ("refilePreview", "POST", "/deadwax/library/artist/refile/preview", "[]"),
            ("refileApply", "POST", "/deadwax/library/artist/refile/apply", "[]")):
        line = f'public static let {name} = Endpoint(method: "{method}", path: "{path}", query: {query})'
        assert line in text, line
        assert (method, path) in ROUTES, (method, path)


# ---------------------------------------------------------------------------- what the phone reads, from real routes

def test_a_name_the_library_files_them_under_is_what_the_phone_reads(env):
    answer = env.client.get("/deadwax/library/artist", params={"name": OLD})
    assert answer.status_code == 200, answer.text
    summary = answer.json()
    assert reads("ArtistSummary") <= set(summary), reads("ArtistSummary") - set(summary)
    assert summary["path"] == OLD and summary["album_count"] == 2 and summary["art"] == {"thumb": "artist.jpg"}
    # a name with no album: a 404, which the phone reads as none (libraryArtist accepts it)
    gone = env.client.get("/deadwax/library/artist", params={"name": "Nobody"})
    assert gone.status_code == 404 and gone.json()["detail"] == "no such artist"
    assert "accept: [200, 404]" in swift_function("ArtistManageClient.swift", "libraryArtist")
    # a picture in their folder, by the summary's path; none of a kind is a 404 (none, not a failure)
    art = env.client.get("/deadwax/library/artist/art", params={"artist": OLD, "kind": "thumb"})
    assert art.status_code == 200 and art.content == jpeg("portrait")
    assert env.client.get("/deadwax/library/artist/art", params={"artist": OLD, "kind": "logo"}).status_code == 404
    assert "accept: [200, 404]" in swift_function("ArtistManageClient.swift", "artistArt")


def test_artist_images_preview_and_save_are_what_the_phone_reads(env):
    preview = env.client.post("/deadwax/library/artist/images/preview", json={"artist": NOW, "choices": {}, "replace": False})
    assert preview.status_code == 200, preview.text
    look = preview.json()
    assert reads("ArtistImagesPreview") <= set(look), reads("ArtistImagesPreview") - set(look)
    # the id from the tags, the facts from MusicBrainz, the candidates from fanart.tv - offered over https
    assert (look["mbid"], look["mbid_source"], look["facts"]["name"]) == (YE, "tags", NOW)
    assert [c["url"] for c in look["candidates"]] == [THUMB, BANNER]
    for candidate in look["candidates"]:
        assert reads("ArtistImageCandidate") <= set(candidate)
    assert set(look["best"]) == {"thumb", "banner"} and reads("ArtistImageCandidate") <= set(look["best"]["thumb"])
    for kind in look["kinds"]:
        assert reads("ArtistImageKind") <= set(kind)
    # the sources read from their own object (ArtistImagesPreview's SourceKeys)
    sources = re.search(r"enum SourceKeys: String, CodingKey \{ case ([^}]*)\}", (CORE / "ArtistManage.swift")
                        .read_text(encoding="utf-8"))
    assert {one.strip() for one in sources.group(1).split(",")} <= set(look["sources"])

    choices = {kind: candidate["url"] for kind, candidate in look["best"].items()}
    applied = env.client.post("/deadwax/library/artist/images/apply",
                              json={"artist": NOW, "artist_mbid": look["mbid"], "choices": choices, "replace": False})
    assert applied.status_code == 200, applied.text
    saved = applied.json()
    assert reads("ArtistImagesApplied") <= set(saved) and reads("ArtistImagesResults") <= set(saved["results"])
    assert sorted(saved["results"]["written"]) == ["artist.jpg", "banner.jpg"]
    assert saved["art"] == {"thumb": "artist.jpg", "banner": "banner.jpg"}
    # a choice its sources didn't offer: a 400 with deadwax's words - nothing written, said as it came
    refused = env.client.post("/deadwax/library/artist/images/apply",
                              json={"artist": NOW, "artist_mbid": YE, "choices": {"thumb": "https://example.com/a.jpg"}})
    assert refused.status_code == 400 and "not one of this artist's own pictures" in refused.json()["detail"]


def test_the_search_is_what_the_phone_reads(env):
    answer = env.client.post("/deadwax/library/artist/search", json={"query": OLD})
    assert answer.status_code == 200, answer.text
    found = answer.json()
    assert reads("ArtistMatchesAnswer") <= set(found)
    assert [match["mbid"] for match in found["matches"]] == [YE], "a match with no id is the server's to leave out"
    assert reads("MBArtistMatch") <= set(found["matches"][0])
    assert found["matches"][0]["matched_as"] == OLD


def test_move_albums_preview_and_apply_are_what_the_phone_reads(env):
    preview = env.client.post("/deadwax/library/artist/refile/preview", json={"artist": OLD, "artist_mbid": YE})
    assert preview.status_code == 200, preview.text
    plan = preview.json()
    assert reads("ArtistRefilePlan") <= set(plan), reads("ArtistRefilePlan") - set(plan)
    assert (plan["current_name"], plan["to_folder"]) == (NOW, NOW)
    assert sorted(move["target_path"] for move in plan["moves"]) == ["Ye/Donda (2021)", "Ye/Jesus Is King (2019)"]
    for move in plan["moves"]:
        assert reads("RefileMove") <= set(move)
        for retag in move["retag"]:
            assert reads("RefileRetag") <= set(retag)
    # the phone's own name is nothing to move
    own = env.client.post("/deadwax/library/artist/refile/preview", json={"artist": NOW, "artist_mbid": YE}).json()
    assert own["empty"] is True and own["moves"] == []

    applied = env.client.post("/deadwax/library/artist/refile/apply", json={"artist": OLD, "artist_mbid": YE})
    assert applied.status_code == 200, applied.text
    moved = applied.json()
    assert reads("ArtistRefileApplied") <= set(moved) and reads("ArtistRefilePlan") <= set(moved["plan"])
    assert reads("ArtistRefileResults") <= set(moved["results"])
    assert {"from", "to"} <= set(moved["results"]["moved"][0])
    assert moved["results"]["pictures_moved"] == ["artist.jpg"]
    assert moved["results"]["removed_folders"] == [OLD]
    assert (env.root / NOW / "Donda (2021)").is_dir() and not (env.root / OLD).exists()


def test_a_move_refused_is_a_4xx_with_deadwaxs_words(env, monkeypatch):
    # who they are unsettled: the apply refuses, writing nothing - the phone says it as it came
    class Nobody(MusicBrainz):
        async def get_artist(self, mbid):
            return {"error": True}

    env.client.app.state.musicbrainz_client = Nobody()
    refused = env.client.post("/deadwax/library/artist/refile/apply", json={"artist": OLD, "artist_mbid": YE})
    assert refused.status_code == 400 and "MusicBrainz could not be reached just now" in refused.json()["detail"]
    # a 4xx is a refusal: said as it came, never "may have finished" (RetagFlow.outcome)
    outcome = swift_function("RetagFlow.swift", "outcome")
    assert "(400..<500).contains(answer.status) { return .refused }" in outcome
    models = (APP / "Artist" / "ArtistToolModels.swift").read_text(encoding="utf-8")
    assert models.count("RetagFlow.outcome(of: error)") == 1, "Move's failures through the rule"
    # (Q21) and Save's through it, but for deadwax's own 503: every one comes before anything is planned or written
    assert models.count("ArtistImagesFlow.outcome(of: error)") == 1
    apply = inspect.getsource(route.artist_images_apply)
    assert 0 < apply.rindex("status_code=503") < apply.index("plan_artist_art(")
    # what became of a save nobody answered is drawn under a failed look too, with no pictures to say it under
    sheet = " ".join((APP / "Artist" / "ArtistImagesSheet.swift").read_text(encoding="utf-8").split())
    failed = sheet[sheet.index("} else if let problem = flow.problem {"):sheet.index("} else if let preview = flow.preview {")]
    assert "if let saved = flow.saved { HoldoutLine(saved) }" in failed
    # ...and told once
    assert "if let said = flow.saved, said != before { AccessibilityNotification.Announcement(said).post() }" in models
    # and one seen to have written has the pictures drawn again, as an answered one does
    assert ("if flow.wrote > wrote { ArtistFolderVersions.shared.wrote(client, path: found.path ?? \"\") "
            "if samePerson { onSaved?() } }") in " ".join(models.split())
    assert (env.root / OLD / "Donda (2021)").is_dir()


def test_a_look_musicbrainz_didnt_answer_says_so(env, monkeypatch):
    # what the phone tells a look that failed by (ArtistImagesFlow.looked): the field, and before 3.0.24 an id with no facts
    album(env.root, "Nobody Said", "Demos (2020)", "Nobody Said", mbid=None)
    asked = {"artist": OLD, "artist_mbid": YE}
    env.client.app.state.musicbrainz_client = MusicBrainz()
    found = env.client.post("/deadwax/library/artist/images/preview", json=asked).json()
    assert found["facts"] and found["musicbrainz_away"] is False

    class Away(MusicBrainz):
        async def get_artist(self, mbid):
            return {"error": True}

        async def search_artists(self, name, limit=5):
            return {"error": True}

    env.client.app.state.musicbrainz_client = Away()
    found = env.client.post("/deadwax/library/artist/images/preview", json=asked).json()
    assert found["mbid"] == YE and found["facts"] is None and found["candidates"] == []
    assert found["problems"] == ["MusicBrainz could not be reached just now"] and "art" in found
    assert found["musicbrainz_away"] is True
    # (Q24) the same by name, of files that don't say who they are
    found = env.client.post("/deadwax/library/artist/images/preview", json={"artist": "Nobody Said"}).json()
    assert found["mbid"] is None and found["matches"] == [] == found["candidates"]
    assert found["problems"] == ["MusicBrainz could not be reached just now"] and found["musicbrainz_away"] is True
    looked = " ".join(swift_function("ArtistManageFlow.swift", "looked").split())
    assert "let away = found.musicbrainzAway ?? (found.mbid != nil && found.facts == nil)" in looked
    # (Q27) which sources didn't answer is said of every look: with that there, nothing offered is an answer
    assert found["sources_away"] == [] and "let emptied = found.sourcesAway == nil && preview.map" in looked

    # and the only source of pictures there is not answering: named, with no picture and MusicBrainz well
    env.client.app.state.musicbrainz_client = MusicBrainz()
    monkeypatch.setattr(route.artist_images_client, "_client",
                        httpx.AsyncClient(transport=httpx.MockTransport(lambda request: httpx.Response(503))))
    found = env.client.post("/deadwax/library/artist/images/preview", json=asked).json()
    assert found["sources_away"] == ["fanart.tv"] and found["candidates"] == [] and found["musicbrainz_away"] is False
    assert found["facts"] and found["problems"] == [
        "fanart.tv could not be reached just now, so its pictures aren't offered"]
    # ...which lands, with the failed look's own button straight under that line, and only while a source is away
    sheet = " ".join((APP / "Artist" / "ArtistImagesSheet.swift").read_text(encoding="utf-8").split())
    assert ("HoldoutLine(said) } } // (Q27) a picture source didn't answer: worth another look "
            "if preview.sourcesAway?.isEmpty == false { if flow.earlier { HoldoutLine(EditWords.earlierLook) } HoldoutButtons { Button { Task { await model.lookAgain() } } "
            "label: { HoldoutWords(EditWords.lookAgain) } .disabled(!flow.online || flow.saving) } }") in sheet


def test_a_save_with_one_source_away_writes_what_it_can_and_says_the_rest(env, monkeypatch):
    # what the phone reads what wasn't saved by (ArtistImagesFlow.saveAnswered): the files written, the folder's
    # pictures by kind, "kind: " before what was left as it was, and deadwax's sentences
    monkeypatch.setattr(Config, "THEAUDIODB_KEY", "123")

    def audiodb_away(request):
        return httpx.Response(503) if "theaudiodb" in request.url.host else fanarttv(request)

    monkeypatch.setattr(route.artist_images_client, "_client",
                        httpx.AsyncClient(transport=httpx.MockTransport(audiodb_away), follow_redirects=True))
    body = {"artist": OLD, "artist_mbid": YE, "replace": True,
            "choices": {"thumb": THUMB, "logo": "https://r2.theaudiodb.com/logo.png"}}
    answer = env.client.post("/deadwax/library/artist/images/apply", json=body)
    assert answer.status_code == 200
    results, art = answer.json()["results"], answer.json()["art"]
    assert results["written"] == [art["thumb"]] and "logo" not in art
    assert results["problems"] == ["the logo chosen couldn't be checked",
                                   "TheAudioDB could not be reached just now, so its pictures aren't offered"]
    answer = env.client.post("/deadwax/library/artist/images/apply", json={**body, "replace": False,
                                                                          "choices": {"thumb": THUMB, "banner": BANNER}})
    assert answer.json()["results"]["skipped"] == [f"thumb: {art['thumb']} is already there"]

    # (Q29) one offered but not fetched is in `skipped` too, as nothing to write: only the sentence above is a picture there
    def banner_gone(request):
        return httpx.Response(404) if str(request.url) == BANNER else fanarttv(request)

    monkeypatch.setattr(route.artist_images_client, "_client",
                        httpx.AsyncClient(transport=httpx.MockTransport(banner_gone), follow_redirects=True))
    answer = env.client.post("/deadwax/library/artist/images/apply",
                             json={**body, "choices": {"thumb": THUMB, "banner": BANNER}})
    results = answer.json()["results"]
    assert results["written"] == [art["thumb"]] and results["skipped"] == ["banner: nothing to write"]
    assert results["problems"] == ["the banner could not be fetched"]
    # (Q30) ...and with nothing else to write: a 200 all the same, nothing in `written`
    (env.root / OLD / "banner.jpg").unlink()
    answer = env.client.post("/deadwax/library/artist/images/apply",
                             json={**body, "replace": False, "choices": {"thumb": THUMB, "banner": BANNER}})
    assert answer.status_code == 200 and answer.json()["art"] == {"thumb": art["thumb"]}
    assert answer.json()["results"] == {
        "mode": "apply", "dry_run": False, "written": [], "problems": ["the banner could not be fetched"],
        "skipped": [f"thumb: {art['thumb']} is already there", "banner: nothing to write"]}
    # with its source away too, a choice over a picture that is there is only refused: nothing says it was left there
    monkeypatch.setattr(route.artist_images_client, "_client",
                        httpx.AsyncClient(transport=httpx.MockTransport(audiodb_away), follow_redirects=True))
    choices = {"thumb": "https://r2.theaudiodb.com/thumb.jpg", "banner": BANNER}
    answer = env.client.post("/deadwax/library/artist/images/apply", json={**body, "replace": False, "choices": choices})
    assert answer.status_code == 200 and answer.json()["art"]["thumb"] == art["thumb"]
    assert answer.json()["results"]["skipped"] == []
    assert answer.json()["results"]["problems"][0] == "the thumb chosen couldn't be checked"
    saved = " ".join(swift_function("ArtistManageFlow.swift", "saveAnswered").split())
    assert r'skipped.contains { $0.hasPrefix("\(kind): ") && $0.hasSuffix(" is already there") }' in saved


# ---------------------------------------------------------------------------- how long it waits

def musicbrainz_worst() -> float:
    """One MusicBrainz request at its worst, from MusicBrainzClient._ask's own source: RETRIES attempts, each waiting out
    the rate limiter's window for its turn, then turned away and paused at its longest - a 429's sleep, a 503's, or a
    failed connection's (more each attempt, and after the last one too). Each pause read from the source, and each held
    to the app's figure of it."""
    source = inspect.getsource(MusicBrainzClient._ask)
    numeric = r"await asyncio\.sleep\((\d+(?:\.\d+)?)\)"
    limited = float(re.search(numeric, source[source.index("if status == 429:"):source.index("if status == 404:")])
                    .group(1))
    overloaded = float(re.search(numeric, source[source.index("if status == 503:"):source.index("if status == 403:")])
                       .group(1))
    network = re.search(r"else (\d+(?:\.\d+)?) \+ \(attempt \* (\d+(?:\.\d+)?)\)", source)
    first, step = float(network.group(1)), float(network.group(2))
    #? the failed connection's pause comes after the last attempt as well (no `if attempt < attempts` around it)
    assert re.search(r"\n {16}await asyncio\.sleep\(delay\)\n", source)
    assert (waits("musicBrainzAttempts"), waits("rateWindow")) == (MusicBrainzClient.RETRIES, RateLimit.time_window)
    assert (waits("rateLimitedPause"), waits("overloadedPause")) == (limited, overloaded) == (6, 3)
    assert (waits("networkPause"), waits("networkPauseStep")) == (first, step)
    pauses = sum(max(limited, overloaded, first + step * attempt)
                 for attempt in range(1, MusicBrainzClient.RETRIES + 1))
    return MusicBrainzClient.RETRIES * RateLimit.time_window + pauses


def test_each_wait_is_past_the_servers_own_worst_case():
    given = timeouts()
    lookup = musicbrainz_worst()
    assert lookup == 111.5
    flow = (CORE / "ArtistManageFlow.swift").read_text(encoding="utf-8")
    assert "public static var musicBrainz: Double { musicBrainzAttempts * rateWindow + musicBrainzPauses }" in flow
    assert "max(rateLimitedPause, overloadedPause, networkPause + networkPauseStep * Double(attempt))" in flow
    margin = float(re.search(r"public static let margin: Double = (\d+)\n",
                             (CORE / "EditWaits.swift").read_text(encoding="utf-8")).group(1))
    assert "public static var margin: Double { EditWaits.margin }" in flow
    # one MusicBrainz request: an artist's facts (get_artist), the search (search_artists)
    assert given["artistFacts"] >= lookup and given["artistSearch"] >= lookup
    # the sources and the pictures: httpx's connection and read, each request
    assert waits("sourceRequest") == images_endpoint.JSON_TIMEOUT.connect + images_endpoint.JSON_TIMEOUT.read
    assert waits("pictureRequest") == images_endpoint.IMAGE_TIMEOUT.connect + images_endpoint.IMAGE_TIMEOUT.read
    # Commons' Special:FilePath redirects twice before its picture (notes/ios.md, the relay: seen by hand)
    assert waits("pictureHops") >= 3
    # the sources asked in turn: TheAudioDB, fanart.tv, Wikidata
    candidates = (Path(images_endpoint.__file__)).read_text(encoding="utf-8")
    assert waits("sources") >= 3 and "theaudiodb" in candidates and "fanarttv" in candidates
    # the scan's floor as the library's own
    assert given["libraryArtist"] >= given["libraryAlbums"]
    # Artist images' look, every term: the scan, a search and a lookup, the sources in turn and a width asked of
    # Commons for each Commons picture (five at least), and the margin - its route's floor past it
    look = (given["libraryArtist"] + 2 * lookup
            + (waits("sources") + waits("assumedCommons")) * waits("sourceRequest") + margin)
    assert given["artistImagesPreview"] >= look, (given["artistImagesPreview"], look)
    assert "EditWaits.wait(scan + 2 * musicBrainz + sourceRequest * (sources + widths) + margin, floor: floor)" in flow
    assert "let widths = Double(max(assumedCommons, commons ?? 0))" in flow
    assert "public static var scan: Double { Routes.timeouts[Routes.libraryArtist] ?? 120 }" in flow
    # ...asked by the route as counted: the scan, who they are (a search only when nothing says), their lookup
    resolve = inspect.getsource(route._resolve_artist_mbid)
    assert resolve.count("await client.search_artists(") == 1
    handler = inspect.getsource(route.artist_images_preview)
    assert handler.count(".get_artist(") == 1 and handler.count("await artist_images_client.offered(found)") == 1
    # (server 3.0.25) which asks the sources once, and says who didn't answer: no request more
    offered = inspect.getsource(images_endpoint.ArtistImagesClient.offered)
    assert offered.count("await ") == 1 and "found = await self.candidates(artist)" in offered
    # Save: the scan, the lookup (the id sent), the sources and widths, each picture through its redirects
    apply = swift_function("ArtistManageFlow.swift", "imagesApply")
    assert "EditWaits.wait(scan + musicBrainz + candidates + fetches + margin, floor: floor)" in apply
    assert given["artistImagesApply"] >= (given["libraryArtist"] + lookup + waits("sources") * waits("sourceRequest")
                                          + waits("pictureRequest") * waits("pictureHops") + margin)
    # Move albums: its preview the scan, a search and a lookup at their worst and the margin, with time left to read
    # the name's files; its apply at least as long, and longer for the name's albums' size
    assert given["refilePreview"] >= given["libraryArtist"] + 2 * lookup + margin
    assert given["refileApply"] >= given["refilePreview"]
    refile = swift_function("ArtistManageFlow.swift", "refileApply")
    assert "EditWaits.wait(floor + rewrite, floor: floor)" in refile
    # the relay: no wait of the route's own - the transport's 8 s, past its 7 s deadline - and its cap, read as is
    assert "artistPicture" not in given
    assert images_endpoint.PICTURE_DEADLINE_SECONDS < 8
    assert waits("pictureMostBytes") == images_endpoint.PICTURE_MAX_BYTES
    client = (CORE / "ArtistManageClient.swift").read_text(encoding="utf-8")
    assert "built.timeout = ArtistWaits.imagesPreview(commons: commons)" in client
    assert "built.timeout = ArtistWaits.imagesApply(pictures: body.choices.count, commons: commons)" in client
    assert "built.timeout = ArtistWaits.refileApply(bytes: bytes)" in client
    assert "built.mostBytes = ArtistWaits.pictureMostBytes" in client
    # the look given as long as the last look's Commons pictures need; Move each name's size, read as it starts
    models = (APP / "Artist" / "ArtistToolModels.swift").read_text(encoding="utf-8")
    assert "let commons = flow.preview.map { ArtistWaits.commons($0.candidates) }" in models
    assert "for name in ArtistRefileFlow.unsized(names, in: sizes) {" in models
    assert "bytes: sizes[named.name] ?? 0)" in models


# ---------------------------------------------------------------------------- who may, and the app

def test_the_tools_are_by_the_permission_each_route_needs():
    managing = swift_function("Managing.swift", "artistManaging")
    assert "ArtistManaging(images: edit, whichArtist: edit, move: library, any: edit || library)" in managing
    for path in ("/deadwax/library/artist/images/preview", "/deadwax/library/artist/images/apply",
                 "/deadwax/library/artist/search"):
        assert ROUTES[("POST", path)] == "edit", path
    assert ROUTES[("GET", "/deadwax/library/artist/picture")] == "edit"
    for path in ("/deadwax/library/artist/refile/preview", "/deadwax/library/artist/refile/apply"):
        assert ROUTES[("POST", path)] == "library", path


def test_the_app_draws_every_picture_through_deadwax():
    folder = APP / "Artist"
    for file in sorted(folder.glob("*.swift")):
        text = file.read_text(encoding="utf-8")
        # the phone talks only to deadwax: no picture asked of another host, by any means
        assert "AsyncImage" not in text and "URLSession" not in text and "URL(string:" not in text, file.name
    cache = (folder / "ArtistToolsModel.swift").read_text(encoding="utf-8")
    assert "try await client.artistPicture(url: url)" in cache
    assert "try await client.artistArt(folder: path, kind: kind)" in cache
    # never more than a few at once, the busy relay asked again
    assert re.search(r"static let atOnce = [1-6]\n", cache)
    assert "(error as? APIFailure)?.status == 503, tries < 2" in cache


def test_the_writes_are_held_and_said_as_maybe_finished():
    models = (APP / "Artist" / "ArtistToolModels.swift").read_text(encoding="utf-8")
    assert 'BackgroundHold(named: "Artist images: Save")' in models
    assert 'BackgroundHold(named: "Move albums")' in models
    assert models.count("AccessibilityNotification.Announcement(EditWords.mayHaveFinished).post()") == 1
    # what moved, and why the rest didn't: a refusal is heard, not only drawn (Outcome.said)
    assert 'Announcement(again ? EditWords.mayHaveFinished : flow.outcome?.said ?? flow.notStarted ?? "").post()' in models
    # (Q28) nothing moved and no connection made: not over - why is said under Move, offered again
    assert 'if applied.isEmpty, RequestOverlays.neverMade(error) { flow.moveNotStarted(words: stopped?.words ?? "") }' in models
    # nothing after a write touches the pages past a sign-out
    assert models.count("guard samePerson else { return }") >= 3
    view = (APP / "Artist" / "ArtistView.swift").read_text(encoding="utf-8")
    assert "Managing.artistManaging(server.access.permissions)" in view
    assert "guard navigation.session == session else { return }" in view


def test_the_sheets_draw_the_webs_own_rules():
    """After review (16 Nov): what the sheets draw is Core's, each held by the web's vectors - the button's count, who
    "Showing" names, the subtitle's name, the menu - and each write is kept from a sign-out and drawn again everywhere."""
    artist = APP / "Artist"
    images = (artist / "ArtistImagesSheet.swift").read_text(encoding="utf-8")
    assert "ArtistManage.anotherPicture(preview.candidates, kind: slot.kind)" in images
    assert "ArtistManage.showingWho(factsName: preview.facts?.name, pageName: model.pageName)" in images
    assert "lastAsked.name" not in images, "Showing names the page's name, never a pick's"
    assert "id: \\.self" not in images.replace("ForEach(flow.matches, id: \\.mbid)", "")
    move = (artist / "ArtistMoveSheet.swift").read_text(encoding="utf-8")
    assert "ArtistManage.refileSubtitle(moveNames: shown.names, current: shown.current, name: name)" in move
    assert "id: \\.self" not in move
    view = (artist / "ArtistView.swift").read_text(encoding="utf-8")
    assert "ArtistManage.offered(may: managing.may," in view
    models = (artist / "ArtistToolModels.swift").read_text(encoding="utf-8")
    # no name of a Move is sent once the person has changed
    assert re.search(r"for named in names \{\n\s*// [^\n]*\n\s*guard samePerson else \{\n\s*stopped = \(\.refused, "
                     r"ArtistManageWords\.moveStopped\)", models)
    # a 404 for a name is nothing left under it - the check after a Move that never answered counts it as moved
    assert "catch let failure as APIFailure where failure.status == 404" in models
    assert "flow.previewed(ticket, plans, gone: gone)" in models
    # every write draws the folder's pictures again, wherever they are drawn - and (Q21) a look that has seen one
    assert models.count("ArtistFolderVersions.shared.wrote(client, path:") == 4
    cache = (artist / "ArtistToolsModel.swift").read_text(encoding="utf-8")
    assert "ArtistFolderVersions.shared.version($0, path: path)" in cache
    assert "withTaskCancellationHandler" in cache and "task.cancel()" in cache
