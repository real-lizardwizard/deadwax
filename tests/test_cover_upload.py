"""
An album's cover from a picture of your own (2.1.81) - POST /deadwax/library/art/upload.

/library/art/fetch's other source: that one asks the Cover Art Archive for the cover of the release the album
says it is, and this takes a picture the request carries as its body. James asked for "the ability to upload
custom ... album art"; it is offered in the iPhone and Mac apps only, so this is the server's route alone.

What these hold:

  - THE TYPE is told by the picture's first bytes - a JPEG's FF D8 FF, a PNG's eight-byte signature - and by
    nothing sent about it: a Content-Type that lies either way changes neither the answer nor the file's name.
    Anything else (a GIF, a WebP, a HEIC, text, a signature cut short) is a 415 in a plain sentence; no body a 400.
  - THE SIZE is counted as the body arrives: one byte past the cap is a 413 with nothing written, whether the
    Content-Length is honest, missing or lying, and the reading stops at the piece that crossed it.
  - THE PLAN is pure and made by the route from the folder (plan_cover_upload): inside the library, never the
    library itself, a folder; `replace` needed when a cover is there, in /art/fetch's words; plan_cover_removal's
    fields with the name known, so still_shown_first is a list and is what the write then finds; a cover.jpg that
    is a link refused before anything is written. Nothing a request says names a file.
  - THE WRITE is save_cover_art's: byte for byte as cover.jpg or cover.png, the old cover deleted only once the new
    one is on disk and synced, a failed write removing nothing - and nothing else in the folder touched (the audio's
    bytes and mtimes, other pictures, the folder's name).
  - AFTER it the scan cache forgets the album and is saved, as /art/fetch's does; the answer is /art/fetch's shape.
  - It takes the album's apply lock, and sits behind the same-origin guard like every write.

Who may: tests/test_logins.py decides the route (ROUTES, "edit" - the walk's 401 and 403), and holds that a person
without Edit albums writes nothing through it.
"""

import asyncio
import os
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest
from fastapi import FastAPI, HTTPException
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src.config import Config  # noqa: E402
from src.organizer import LINK_REFUSED  # noqa: E402
from src.retag import (LINK_NOT_REMOVED, NOT_A_PICTURE, NOT_IN_THE_LIBRARY, plan_cover_art,  # noqa: E402
                       plan_cover_upload, save_cover_art, uploaded_picture_type)
from tests.test_cover_replace import (ALBUM, FOLDER, OLD, album, case_sensitive, identity, images,  # noqa: E402
                                      put, shown, watch_syncs_and_unlinks)

URL = "/deadwax/library/art/upload"
PNG_SIGNATURE = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
JPEG = bytes([0xFF, 0xD8, 0xFF, 0xE0]) + b" a sleeve of your own, scanned"
PNG = PNG_SIGNATURE + b" a sleeve of your own, as a PNG"
#? what deadwax doesn't take, each by how it really begins
GIF = b"GIF89a" + bytes(20)
WEBP = b"RIFF" + bytes([0x24, 0, 0, 0]) + b"WEBPVP8 " + bytes(12)
HEIC = bytes([0, 0, 0, 0x18]) + b"ftypheic" + bytes(12)
TEXT = b"<html>not a picture at all</html>"
NOT_PICTURES = {"a GIF": GIF, "a WebP": WEBP, "a HEIC": HEIC, "text": TEXT,
                "a JPEG's first two bytes": JPEG[:2], "a PNG's signature cut short": PNG_SIGNATURE[:7],
                "a PNG's signature with one byte wrong": PNG_SIGNATURE[:7] + b"\r" + b"rest"}


# ---------------------------------------------------------------- the type, by its first bytes

def test_a_jpeg_and_a_png_are_told_by_their_first_bytes():
    assert uploaded_picture_type(JPEG) == "image/jpeg"
    assert uploaded_picture_type(PNG) == "image/png"
    #? the signature alone is enough to say which: nothing here reads past it
    assert uploaded_picture_type(JPEG[:3]) == "image/jpeg" and uploaded_picture_type(PNG_SIGNATURE) == "image/png"


@pytest.mark.parametrize("what", sorted(NOT_PICTURES))
def test_anything_else_is_no_picture(what):
    assert uploaded_picture_type(NOT_PICTURES[what]) is None
    assert uploaded_picture_type(b"") is None


# ---------------------------------------------------------------- the plan

@pytest.mark.parametrize("mime, name", [("image/jpeg", "cover.jpg"), ("image/png", "cover.png")])
def test_an_album_with_no_cover_can_have_your_picture(tmp_path, mime, name):
    directory = album(tmp_path)

    plan = plan_cover_upload(ALBUM, str(tmp_path), mime=mime)

    assert (plan["problem"], plan["action"], plan["name"], plan["existing"]) == (None, "download", name, None)
    assert (plan["removes"], plan["removes_refused"], plan["removes_identity"]) == (None, None, None)
    assert (plan["also_covers"], plan["still_shown_first"]) == ([], [])
    assert images(directory) == [], "a plan writes nothing"


@pytest.mark.parametrize("path", ["../outside", "../../etc", "", "/"])
def test_a_folder_outside_the_library_is_refused(tmp_path, path):
    library = tmp_path / "library"
    album(library)
    (tmp_path / "outside").mkdir()

    plan = plan_cover_upload(path, str(library), replace=True, mime="image/jpeg")

    assert plan["problem"] == NOT_IN_THE_LIBRARY and plan["action"] == "" and plan["name"] is None


@pytest.mark.parametrize("path", [".", "./", "Tame Impala/..", "Tame Impala/../.", "loop"])
def test_the_library_itself_is_never_an_album(tmp_path, path):
    """A picture of your own is an album's. `loop` is a link inside the library that leads back to it."""
    album(tmp_path)
    (tmp_path / "loop").symlink_to(tmp_path)

    plan = plan_cover_upload(path, str(tmp_path), replace=True, mime="image/jpeg")

    assert plan["problem"] == NOT_IN_THE_LIBRARY and plan["action"] == ""


@pytest.mark.parametrize("path", [".", "./", "Tame Impala/..", "Tame Impala/../.", "loop"])
def test_the_fetchs_plan_and_the_write_refuse_the_library_itself_too(tmp_path, path):
    """(2.1.81) The guard is the shared one (_cover_folder), and the write's own: until then /art/fetch sent `.` and a
    release could write a cover.jpg into LIBRARY_PATH - loose music in the library made it look like an album."""
    album(tmp_path)
    (tmp_path / "loose.flac").write_bytes(b"fLaC not really")
    (tmp_path / "loop").symlink_to(tmp_path)

    plan = plan_cover_art(path, str(tmp_path), replace=True, release_mbid="11111111-2222-3333-4444-555555555555")
    saved = save_cover_art(path, str(tmp_path), (bytes([0xFF, 0xD8, 0xFF]) + b" a sleeve", "image/jpeg"))

    assert plan["problem"] == NOT_IN_THE_LIBRARY and plan["action"] == ""
    assert (saved["written"], saved["problem"]) == (None, NOT_IN_THE_LIBRARY)
    assert not (tmp_path / "cover.jpg").exists(), "nothing is written into the library itself"


def test_a_file_or_a_folder_that_isnt_there_is_no_album(tmp_path):
    directory = album(tmp_path)
    track = sorted(directory.glob("*.flac"))[0]

    for path in (f"{ALBUM}/{track.name}", f"{ALBUM}/Nowhere", "Nobody/Nothing (1999)"):
        assert plan_cover_upload(path, str(tmp_path), mime="image/jpeg")["problem"] == NOT_IN_THE_LIBRARY


def test_a_cover_already_there_is_not_replaced_unless_asked_in_the_fetchs_own_words(tmp_path):
    directory = album(tmp_path, "folder.jpg")

    plan = plan_cover_upload(ALBUM, str(tmp_path), mime="image/jpeg")
    fetched = plan_cover_art(ALBUM, str(tmp_path))

    assert plan["problem"] == fetched["problem"] == "this album already has folder.jpg"
    assert (plan["existing"], plan["action"], plan["removes"]) == ("folder.jpg", "", None)
    assert (directory / "folder.jpg").read_bytes() == OLD


def test_a_replace_names_the_cover_it_removes_as_the_fetchs_plan_does(tmp_path):
    directory = album(tmp_path, "folder.jpg", "back.jpg")

    plan = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/jpeg")
    fetched = plan_cover_art(ALBUM, str(tmp_path), replace=True, cover_size="500")

    assert (plan["problem"], plan["action"], plan["existing"]) == (None, "replace", "folder.jpg")
    assert (plan["removes"], plan["removes_refused"]) == ("folder.jpg", None)
    assert plan["removes_identity"] == identity(directory / "folder.jpg")
    for field in ("removes", "removes_refused", "removes_identity", "also_covers", "still_shown_first"):
        assert plan[field] == fetched[field], field
    assert images(directory) == ["back.jpg", "folder.jpg"]


def test_a_picture_that_is_neither_is_refused_by_the_plan_too(tmp_path):
    album(tmp_path)

    for mime in (None, "", "image/gif", "image/webp", "text/html"):
        assert plan_cover_upload(ALBUM, str(tmp_path), mime=mime)["problem"] == NOT_A_PICTURE


def test_an_old_cover_that_is_a_link_is_planned_as_the_fetch_plans_it(tmp_path):
    """folder.jpg is a link: the new cover.jpg is saved beside it, and the link is said and never removed."""
    directory = album(tmp_path)
    put(directory / "front-scan.gif")
    (directory / "folder.jpg").symlink_to(directory / "front-scan.gif")

    plan = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/jpeg")
    done = save_cover_art(ALBUM, str(tmp_path), (JPEG, "image/jpeg"), plan)

    assert (plan["problem"], plan["existing"], plan["removes"], plan["removes_refused"]) == \
        (None, "folder.jpg", None, "link")
    assert done["written"] == "cover.jpg" and done["removed"] is None
    assert done["problems"] == [f"saved cover.jpg, but the old folder.jpg {LINK_NOT_REMOVED}"]
    assert (directory / "folder.jpg").is_symlink() and (directory / "front-scan.gif").read_bytes() == OLD


@pytest.mark.parametrize("dangling", [False, True])
def test_a_cover_that_is_a_link_is_never_planned_to_be_written_through(tmp_path, dangling):
    """save_cover_art refuses to write through a linked cover.jpg (2.0.0-player.65); with the name known at the
    plan, the plan says it first, in the same words. A PNG is saved under another name, so it isn't refused."""
    directory = album(tmp_path)
    outside = tmp_path / "elsewhere.jpg"
    if not dangling:
        put(outside)
    (directory / "cover.jpg").symlink_to(outside)

    plan = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/jpeg")
    as_png = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/png")

    assert plan["problem"] == f"cover.jpg {LINK_REFUSED}" and plan["action"] == ""
    assert save_cover_art(ALBUM, str(tmp_path), (JPEG, "image/jpeg"))["problem"] == plan["problem"]
    assert (as_png["problem"], as_png["name"]) == (None, "cover.png")
    assert outside.exists() is (not dangling) and (dangling or outside.read_bytes() == OLD)


@pytest.mark.parametrize("picture", [(JPEG, "image/jpeg"), (PNG, "image/png")], ids=["jpeg", "png"])
@pytest.mark.parametrize("covers", [
    ("cover.gif", "cover.jpeg"), ("cover.jpg", "cover.png"), ("COVER.GIF", "COVER.jpg"), ("Cover.jpg", "cover.jpeg"),
    ("COVER.png", "Cover.gif"), ("folder.jpg",), ("cover.JPG",), ("cover.PNG",), ("cover.bmp", "cover.webp"),
    ("scan001.jpg",), ("cover.gif", "cover.png", "cover.webp"), ("COVER.GIF", "COVER.jpg", "COVER.png"),
    ("COVER.GIF", "COVER.PNG", "Cover.jpg"), ("cover.gif", "cover.jpg", "cover.png"),
])
def test_still_shown_first_is_what_the_write_then_finds_whichever_the_picture_is(tmp_path, covers, picture):
    """The name is known from the picture's bytes, so the plan always says which covers will still come before it -
    for a PNG too, which the fetch's plan can't. Each case, on whichever disk this runs: the prediction, the write."""
    directory = album(tmp_path, *covers)

    plan = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime=picture[1])
    done = save_cover_art(ALBUM, str(tmp_path), picture, plan)

    found = [p.split(", but ")[1].split(" is still")[0] for p in done["problems"] if "still shown first" in p]
    assert isinstance(plan["still_shown_first"], list)
    assert plan["still_shown_first"][:1] == found
    assert done["written"] == plan["name"]
    #? and what the plan says stays is what then stays - the new cover aside, under whichever name it landed on
    assert [p.name for p in sorted(directory.iterdir()) if p.name in plan["also_covers"]] == plan["also_covers"]
    if not found:
        assert shown(directory).read_bytes() == picture[0]


def test_a_png_overwrites_cover_png_and_leaves_a_cover_jpg_that_then_comes_first(tmp_path):
    """On any disk: cover.gif is the cover shown and is removed. A PNG lands on cover.png and leaves cover.jpg, which
    sorts before it; a JPEG lands on cover.jpg and leaves cover.png, which sorts after."""
    album(tmp_path, "cover.gif", "cover.jpg", "cover.png")

    as_png = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/png")
    as_jpeg = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/jpeg")

    assert as_png["removes"] == as_jpeg["removes"] == "cover.gif"
    assert (as_png["also_covers"], as_png["still_shown_first"]) == (["cover.jpg"], ["cover.jpg"])
    assert (as_jpeg["also_covers"], as_jpeg["still_shown_first"]) == (["cover.png"], [])


def test_also_covers_leaves_out_the_file_a_png_overwrites_not_cover_jpgs(tmp_path):
    """COVER.GIF is the cover shown, COVER.png another: on a disk that folds case COVER.png IS cover.png, which a
    PNG overwrites - and a COVER.jpg beside them then stays, where a JPEG would have overwritten that one."""
    album(tmp_path, "COVER.GIF", "COVER.jpg", "COVER.png")

    as_png = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/png")
    as_jpeg = plan_cover_upload(ALBUM, str(tmp_path), replace=True, mime="image/jpeg")

    assert as_png["removes"] == as_jpeg["removes"] == "COVER.GIF"
    if case_sensitive(tmp_path):
        assert as_png["also_covers"] == as_jpeg["also_covers"] == ["COVER.jpg", "COVER.png"]
        assert as_png["still_shown_first"] == as_jpeg["still_shown_first"] == ["COVER.jpg", "COVER.png"]
    else:
        assert (as_png["also_covers"], as_png["still_shown_first"]) == (["COVER.jpg"], ["COVER.jpg"])
        #? the JPEG lands on COVER.jpg and keeps that name, which sorts before COVER.png: shown first itself
        assert (as_jpeg["also_covers"], as_jpeg["still_shown_first"]) == (["COVER.png"], [])


# ---------------------------------------------------------------- the route

@pytest.fixture
def routes(monkeypatch, tmp_path):
    from src.routes import library

    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))
    monkeypatch.setattr(Config, "NAVIDROME_URL", None)
    monkeypatch.setattr("src.store_index._ALBUM_LOCKS", {})
    app = FastAPI()
    app.include_router(library.router, prefix="/deadwax/library")
    return TestClient(app)


def send(client, data: bytes = JPEG, path: str = ALBUM, headers: dict | None = None, **params):
    return client.post(URL, params={"album_path": path, **params}, content=data, headers=headers or {})


def everything_in(directory: Path) -> dict:
    """Each file under the folder - its bytes and its mtime - and the folder's own name."""
    return {str(p.relative_to(directory.parent)): (p.read_bytes(), p.stat().st_mtime_ns)
            for p in sorted(directory.rglob("*")) if p.is_file()}


def test_a_jpeg_is_saved_as_cover_jpg_byte_for_byte(routes, tmp_path):
    directory = album(tmp_path)

    answer = send(routes, JPEG)

    assert answer.status_code == 200
    assert answer.json() == {"written": "cover.jpg", "replaced": None, "removed": None, "problems": []}
    assert (directory / "cover.jpg").read_bytes() == JPEG
    assert images(directory) == ["cover.jpg"]


def test_a_png_is_saved_as_cover_png_byte_for_byte(routes, tmp_path):
    directory = album(tmp_path)

    answer = send(routes, PNG)

    assert answer.json() == {"written": "cover.png", "replaced": None, "removed": None, "problems": []}
    assert (directory / "cover.png").read_bytes() == PNG
    assert images(directory) == ["cover.png"]


@pytest.mark.parametrize("data, said, name", [
    (JPEG, "image/png", "cover.jpg"), (PNG, "image/jpeg", "cover.png"),
    (JPEG, "image/gif", "cover.jpg"), (PNG, "text/html", "cover.png"),
    (JPEG, "application/json", "cover.jpg"), (PNG, "application/x-www-form-urlencoded", "cover.png"),
])
def test_the_type_is_the_bytes_whatever_the_content_type_says(routes, tmp_path, data, said, name):
    directory = album(tmp_path)

    answer = send(routes, data, headers={"Content-Type": said})

    assert answer.status_code == 200 and answer.json()["written"] == name
    assert (directory / name).read_bytes() == data and images(directory) == [name]


def test_no_name_sent_names_the_file(routes, tmp_path):
    """The file is named by deadwax: nothing in the address or the headers is read for a name."""
    directory = album(tmp_path)

    answer = send(routes, JPEG, headers={"Content-Disposition": 'attachment; filename="../../evil.gif"',
                                         "X-File-Name": "folder.png"},
                  name="front.gif", filename="../evil.png", written="thumb.jpg")

    assert answer.json()["written"] == "cover.jpg"
    assert images(directory) == ["cover.jpg"] and not (tmp_path / "evil.png").exists()


@pytest.mark.parametrize("what", sorted(NOT_PICTURES))
@pytest.mark.parametrize("said", ["image/jpeg", "image/png", None])
def test_anything_but_a_jpeg_or_a_png_is_a_415_and_nothing_is_written(routes, tmp_path, what, said):
    directory = album(tmp_path, "folder.jpg")
    before = everything_in(directory)

    answer = send(routes, NOT_PICTURES[what], headers={"Content-Type": said} if said else None, replace="true")

    assert answer.status_code == 415 and answer.json()["detail"] == NOT_A_PICTURE
    assert everything_in(directory) == before


def test_an_empty_body_is_a_400(routes, tmp_path):
    directory = album(tmp_path)

    answer = send(routes, b"")

    assert answer.status_code == 400 and answer.json()["detail"] == "no picture was sent"
    assert images(directory) == []


def test_the_cap_is_25_megabytes_and_said_in_megabytes():
    from src.routes import library

    assert library.COVER_UPLOAD_MAX_BYTES == 25 * 1024 * 1024
    with pytest.raises(HTTPException) as refused:
        run(library._read_picture(pieces_of([b"x"], {"content-length": str(25 * 1024 * 1024 + 1)}), 25 * 1024 * 1024))
    assert refused.value.status_code == 413
    assert refused.value.detail == "that picture is larger than 25 MB, the most deadwax takes"


def run(coroutine):
    return asyncio.run(coroutine)


def pieces_of(pieces: list[bytes], headers: dict | None = None, read: list | None = None):
    """A request as _read_picture sees one: its headers, and its body a piece at a time - `read` hears each taken."""
    async def stream():
        for piece in pieces:
            if read is not None:
                read.append(len(piece))
            yield piece
    return SimpleNamespace(headers=headers or {}, stream=stream)


@pytest.fixture
def small_cap(monkeypatch):
    """The cap at 64 bytes, so nothing here sends 25 MB."""
    from src.routes import library

    monkeypatch.setattr(library, "COVER_UPLOAD_MAX_BYTES", 64)
    return 64


def padded(length: int) -> bytes:
    return JPEG + b"x" * (length - len(JPEG))


def test_a_picture_exactly_at_the_cap_is_saved(routes, tmp_path, small_cap):
    directory = album(tmp_path)

    answer = send(routes, padded(small_cap))

    assert answer.status_code == 200 and (directory / "cover.jpg").read_bytes() == padded(small_cap)


def test_one_byte_over_the_cap_is_a_413_and_nothing_is_written(routes, tmp_path, small_cap):
    directory = album(tmp_path, "folder.jpg")
    before = everything_in(directory)

    answer = send(routes, padded(small_cap + 1), replace="true")

    assert answer.status_code == 413 and "is larger than" in answer.json()["detail"]
    assert answer.request.headers["content-length"] == str(small_cap + 1), "an honest length, refused at once"
    assert everything_in(directory) == before


def test_the_cap_holds_with_no_content_length(routes, tmp_path, small_cap):
    """A chunked body says no length at all: what arrives is counted."""
    directory = album(tmp_path)
    body = padded(small_cap + 1)

    answer = routes.post(URL, params={"album_path": ALBUM}, content=iter([body[:40], body[40:]]))

    assert "content-length" not in answer.request.headers
    assert answer.status_code == 413 and images(directory) == []


@pytest.mark.parametrize("said", ["1", "64", "0"])
def test_the_cap_holds_when_the_content_length_lies(routes, tmp_path, small_cap, said):
    """The length says it fits; the body doesn't. The count is the rule, never the header."""
    directory = album(tmp_path)

    answer = send(routes, padded(small_cap + 1), headers={"Content-Length": said})

    assert answer.request.headers["content-length"] == said
    assert answer.status_code == 413 and images(directory) == []


@pytest.mark.parametrize("said", ["65", "26214401", "99999999999999999999"])
def test_a_content_length_already_over_the_cap_is_refused_before_anything_is_read(small_cap, said):
    from src.routes import library

    read = []
    with pytest.raises(HTTPException) as refused:
        run(library._read_picture(pieces_of([JPEG], {"content-length": said}, read), small_cap))

    assert refused.value.status_code == 413 and read == []


@pytest.mark.parametrize("said", ["", "-1", "lots", "6 4", "+64", "0x10"])
def test_a_content_length_that_is_no_number_is_only_ignored(small_cap, said):
    from src.routes import library

    assert run(library._read_picture(pieces_of([JPEG], {"content-length": said}), small_cap)) == JPEG


def test_the_reading_stops_at_the_piece_that_crosses_the_cap(small_cap):
    """Nothing past the cap is taken from the wire, however much more was coming."""
    from src.routes import library

    read = []
    with pytest.raises(HTTPException) as refused:
        run(library._read_picture(pieces_of([b"a" * 30, b"b" * 30, b"c" * 5, b"d" * 30, b"e" * 30], None, read),
                                  small_cap))

    assert refused.value.status_code == 413 and read == [30, 30, 5]
    #? and right at the cap is the whole body, pieces joined in order
    assert run(library._read_picture(pieces_of([b"a" * 30, b"", b"b" * 34]), small_cap)) == b"a" * 30 + b"b" * 34


def test_a_sender_that_leaves_midway_is_answered_quietly_and_nothing_is_kept():
    from starlette.requests import ClientDisconnect

    from src.routes import library

    async def stream():
        yield JPEG
        raise ClientDisconnect()

    with pytest.raises(HTTPException) as refused:
        run(library._read_picture(SimpleNamespace(headers={}, stream=stream), 1024))

    assert refused.value.status_code == 400


# ---------------------------------------------------------------- replacing

def test_a_cover_already_there_needs_replace(routes, tmp_path):
    directory = album(tmp_path, "folder.jpg")
    before = everything_in(directory)

    for params in ({}, {"replace": "false"}, {"replace": "0"}):
        refused = send(routes, JPEG, **params)
        assert refused.status_code == 400 and refused.json()["detail"] == "this album already has folder.jpg"

    assert everything_in(directory) == before


def test_replace_saves_yours_and_deletes_the_cover_it_replaces(routes, tmp_path):
    directory = album(tmp_path, "folder.jpg", "back.jpg")

    answer = send(routes, PNG, replace="true")

    assert answer.json() == {"written": "cover.png", "replaced": "folder.jpg", "removed": "folder.jpg", "problems": []}
    assert images(directory) == ["back.jpg", "cover.png"]
    assert shown(directory).read_bytes() == PNG and (directory / "back.jpg").read_bytes() == OLD


def test_a_cover_of_the_same_name_is_overwritten_in_place(routes, tmp_path):
    directory = album(tmp_path, "cover.jpg")

    answer = send(routes, JPEG, replace="true")

    assert answer.json() == {"written": "cover.jpg", "replaced": "cover.jpg", "removed": None, "problems": []}
    assert images(directory) == ["cover.jpg"] and (directory / "cover.jpg").read_bytes() == JPEG


def test_the_old_cover_is_deleted_only_once_the_new_one_is_on_disk(routes, tmp_path, monkeypatch):
    """The existing rule (cover removal, 27 Nov), through this route: at the moment the old file is unlinked the
    new one is there with every byte, and has been synced - the file, then its folder."""
    directory = album(tmp_path, "folder.jpg")
    events = watch_syncs_and_unlinks(monkeypatch)
    seen, real_unlink = [], Path.unlink

    def unlink(self, missing_ok=False):
        seen.append((self.name, (directory / "cover.jpg").read_bytes() if (directory / "cover.jpg").exists() else None))
        return real_unlink(self, missing_ok)

    monkeypatch.setattr(Path, "unlink", unlink)

    answer = send(routes, JPEG, replace="true")

    assert answer.json()["removed"] == "folder.jpg"
    assert seen == [("folder.jpg", JPEG)]
    new, folder = (directory / "cover.jpg").stat(), directory.stat()
    removal = events.index(("unlink", "folder.jpg"))
    assert ("fsync", (new.st_dev, new.st_ino)) in events[:removal]
    assert ("fsync", (folder.st_dev, folder.st_ino)) in events[:removal]


def test_a_write_that_fails_is_a_500_and_the_old_cover_stays(routes, tmp_path, monkeypatch):
    directory = album(tmp_path, "folder.jpg")
    before = everything_in(directory)
    real = Path.write_bytes

    def write_bytes(self, data):
        #? (3.0.28) a cover is written under a temporary name first (src/whole_file.py), so that is the write
        if self.suffix == ".part":
            raise OSError(28, "No space left on device")
        return real(self, data)

    monkeypatch.setattr(Path, "write_bytes", write_bytes)

    answer = send(routes, JPEG, replace="true")

    assert answer.status_code == 500 and "could not save the cover" in answer.json()["detail"]
    assert everything_in(directory) == before


def test_a_cover_that_is_a_link_is_a_400_and_nothing_is_written_through_it(routes, tmp_path):
    directory = album(tmp_path)
    outside = put(tmp_path / "elsewhere.jpg")
    (directory / "cover.jpg").symlink_to(outside)

    answer = send(routes, JPEG, replace="true")

    assert answer.status_code == 400 and answer.json()["detail"] == f"cover.jpg {LINK_REFUSED}"
    assert outside.read_bytes() == OLD and (directory / "cover.jpg").is_symlink()


def test_a_link_made_after_the_plan_is_still_refused_at_the_write(routes, tmp_path, monkeypatch):
    """The write checks again (save_cover_art): a 500, since the plan had already said yes."""
    from src.routes import library

    directory = album(tmp_path)
    outside = put(tmp_path / "elsewhere.jpg")
    real = library.plan_cover_upload

    def plan_then_link(*args):
        plan = real(*args)
        (directory / "cover.jpg").symlink_to(outside)
        return plan

    monkeypatch.setattr(library, "plan_cover_upload", plan_then_link)

    answer = send(routes, JPEG)

    assert answer.status_code == 500 and answer.json()["detail"] == f"cover.jpg {LINK_REFUSED}"
    assert outside.read_bytes() == OLD


def test_the_plan_is_the_routes_own_never_what_was_sent(routes, tmp_path):
    """Nothing of a plan comes over the wire: the route reads two parameters, and plans from the folder."""
    directory = album(tmp_path, "folder.jpg", "back.jpg")

    answer = send(routes, JPEG, replace="true", removes="back.jpg", existing="back.jpg", mime="image/png",
                  removes_identity="0", action="download", name="back.jpg")

    assert answer.json() == {"written": "cover.jpg", "replaced": "folder.jpg", "removed": "folder.jpg", "problems": []}
    assert images(directory) == ["back.jpg", "cover.jpg"]


def test_a_cover_still_shown_first_is_answered(routes, tmp_path):
    album(tmp_path, "cover.gif", "cover.jpeg")

    answer = send(routes, JPEG, replace="true").json()

    assert (answer["written"], answer["removed"], answer["replaced"]) == ("cover.jpg", "cover.gif", "cover.gif")
    assert answer["problems"] == ["saved cover.jpg, but cover.jpeg is still shown first - another cover in the "
                                  "album's folder, left as it was"]


# ---------------------------------------------------------------- where it may write

@pytest.mark.parametrize("path", ["../outside", "", ".", "Tame Impala/..", "Nobody/Nothing (1999)"])
def test_a_folder_that_is_no_album_inside_the_library_is_a_400(monkeypatch, tmp_path, path):
    from src.routes import library

    root = tmp_path / "library"
    album(root)
    (tmp_path / "outside").mkdir()
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(root))
    monkeypatch.setattr("src.store_index._ALBUM_LOCKS", {})
    app = FastAPI()
    app.include_router(library.router, prefix="/deadwax/library")

    answer = send(TestClient(app), JPEG, path=path, replace="true")

    assert answer.status_code == 400 and answer.json()["detail"] == NOT_IN_THE_LIBRARY
    assert not list((tmp_path / "outside").iterdir()) and images(root) == []


def test_without_a_library_path_it_is_a_400(routes, tmp_path, monkeypatch):
    album(tmp_path)
    monkeypatch.setattr(Config, "LIBRARY_PATH", None)

    answer = send(routes, JPEG)

    assert answer.status_code == 400 and answer.json()["detail"] == "LIBRARY_PATH is not set"


def test_the_album_has_to_be_named(routes, tmp_path):
    """album_path is declared and required: without it the route never runs."""
    directory = album(tmp_path)

    assert routes.post(URL, content=JPEG).status_code == 422
    assert routes.post(URL, params={"album_path": ALBUM, "replace": "perhaps"}, content=JPEG).status_code == 422
    assert images(directory) == []


def test_nothing_else_in_the_folder_changes(routes, tmp_path):
    """One file is written. The audio's bytes and mtimes, the other pictures, a subfolder's scans, the folder's
    name: as they were - no tags, no rename, nothing embedded."""
    directory = album(tmp_path, "back.jpg", "disc.png")
    (directory / "Scans").mkdir()
    put(directory / "Scans" / "front.jpg")
    (directory / "notes.txt").write_text("bought in 2020")
    for n, path in enumerate(sorted(directory.rglob("*"))):
        if path.is_file():
            os.utime(path, ns=(1_600_000_000_000_000_000 + n, 1_600_000_000_000_000_000 + n))
    before = everything_in(directory)
    assert len([name for name in before if name.endswith(".flac")]) == 2

    answer = send(routes, JPEG)

    assert answer.json() == {"written": "cover.jpg", "replaced": None, "removed": None, "problems": []}
    after = everything_in(directory)
    assert after.pop(f"{FOLDER}/cover.jpg")[0] == JPEG
    assert after == before
    assert sorted(p.name for p in (tmp_path / "Tame Impala").iterdir()) == [FOLDER]


# ---------------------------------------------------------------- after, and around

def test_the_scan_cache_forgets_the_album_and_is_saved_once_the_cover_is_written(routes, tmp_path, monkeypatch):
    from src.routes import library

    directory = album(tmp_path, "cover.jpg")
    order = []

    async def persist(request, scan=None, walked=None):
        order.append(("persist", (directory / "cover.jpg").read_bytes() == JPEG))

    monkeypatch.setattr(library, "forget_cached_album", lambda path: order.append(("forget", path)))
    monkeypatch.setattr(library, "_persist_cache", persist)

    assert send(routes, JPEG, replace="true").status_code == 200

    assert order == [("forget", str(directory)), ("persist", True)]


def test_a_refused_upload_forgets_nothing(routes, tmp_path, monkeypatch, small_cap):
    from src.routes import library

    album(tmp_path, "folder.jpg")
    forgotten = []
    monkeypatch.setattr(library, "forget_cached_album", forgotten.append)

    assert send(routes, JPEG).status_code == 400
    assert send(routes, GIF, replace="true").status_code == 415
    assert send(routes, b"", replace="true").status_code == 400
    assert send(routes, padded(small_cap + 1), replace="true").status_code == 413

    assert forgotten == []


def test_the_scan_then_shows_your_cover(routes, tmp_path):
    """Not stubbed: a cover replaced under the same name doesn't move the folder's mtime, and the scan still
    sees it, because the route forgot the album."""
    from src.library import scan_library

    directory = album(tmp_path, "cover.jpg")
    first = {a["path"]: a for a in scan_library(str(tmp_path))["albums"]}[ALBUM]
    #? the same size as the old cover, written at the same second - only the forgetting can tell
    yours = bytes([0xFF, 0xD8, 0xFF]) + b"y" * (len(OLD) - 3)
    kept = (directory / "cover.jpg").stat()

    assert send(routes, yours, replace="true").status_code == 200
    os.utime(directory / "cover.jpg", ns=(kept.st_atime_ns, kept.st_mtime_ns + 1_000_000_000))
    again = {a["path"]: a for a in scan_library(str(tmp_path))["albums"]}[ALBUM]

    assert again["art_mtime"] != first["art_mtime"]


def test_it_takes_the_albums_lock_as_the_fetch_and_apply_do(routes, tmp_path, monkeypatch):
    from src.routes import library

    taken, real = [], library.album_lock
    monkeypatch.setattr(library, "album_lock", lambda path: (taken.append(path), real(path))[1])
    album(tmp_path, "folder.jpg")

    send(routes, JPEG, replace="true")

    assert taken == [ALBUM]
    from src import store_index

    assert store_index._ALBUM_LOCKS[ALBUM] is real(ALBUM), "one lock for the album, shared"


def test_a_refused_picture_never_takes_the_lock(routes, tmp_path, monkeypatch):
    """The body is read and judged first, so an album is never held for as long as a picture takes to arrive."""
    from src.routes import library

    taken, real = [], library.album_lock
    monkeypatch.setattr(library, "album_lock", lambda path: (taken.append(path), real(path))[1])
    album(tmp_path)

    assert send(routes, GIF).status_code == 415 and send(routes, b"").status_code == 400

    assert taken == []


# ---------------------------------------------------------------- the same-origin guard

@pytest.fixture
def whole_app(monkeypatch, tmp_path):
    """The app start() builds (no lifespan), logins off: the real middleware in front of the route."""
    from src.api.app import start

    monkeypatch.setattr(Config, "AUTH_MODE", None)
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))
    monkeypatch.setattr(Config, "NAVIDROME_URL", None)
    monkeypatch.setattr("src.store_index._ALBUM_LOCKS", {})
    return TestClient(start())


@pytest.mark.parametrize("headers", [{"Origin": "https://evil.example"}, {"Origin": "null"},
                                     {"Referer": "https://evil.example/page"}])
def test_an_upload_another_website_asks_for_is_refused_and_nothing_is_written(whole_app, tmp_path, headers):
    directory = album(tmp_path, "folder.jpg")
    before = everything_in(directory)

    answer = send(whole_app, JPEG, headers=headers, replace="true")

    assert answer.status_code == 403 and answer.json()["detail"].startswith("Refused: ")
    assert everything_in(directory) == before


def test_an_app_which_sends_no_origin_and_deadwaxs_own_address_are_let_through(whole_app, tmp_path):
    directory = album(tmp_path)
    own = f"{whole_app.base_url.scheme}://{whole_app.base_url.netloc.decode()}"

    from_an_app = send(whole_app, JPEG)
    from_its_own_page = send(whole_app, PNG, headers={"Origin": own}, replace="true")

    assert from_an_app.status_code == 200 and from_an_app.json()["written"] == "cover.jpg"
    assert from_its_own_page.status_code == 200 and from_its_own_page.json()["removed"] == "cover.jpg"
    assert images(directory) == ["cover.png"] and (directory / "cover.png").read_bytes() == PNG


def test_its_answer_is_json_not_one_of_the_media_routes():
    from src.api.app import serves_media

    assert not serves_media(URL)
