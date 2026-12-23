"""
A cover that isn't square is drawn square (23 Dec - notes/ios.md "A cover that isn't square"): James's Now Playing was cut
off at both sides by a cover scanned with its obi strip, wider than it is tall. A picture that fills a place is drawn by one
modifier, `filled(by:)` (ios/App/Shared/PictureFill.swift), over a place that lays itself out as if there were no picture.

Two halves: that every picture in the app which fills a place goes through it, read from the source (these run anywhere);
and what it does to a page, measured by SwiftUI itself with the app's own file - on a Mac with Xcode's swiftc alone.
"""

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "ios" / "App"
FILL = APP / "Shared" / "PictureFill.swift"
MEASURE = ROOT / "ios" / "scripts" / "cover-square" / "main.swift"

#? every place a picture fills, by file: how it says it. A new one is added here once it goes through `filled(by:)`
SITES = {
    # the covers: Navidrome's, the Archive's, a folder's own
    "Shared/CoverImage.swift": [
        "Rectangle().fill(Palette.coverEmpty) .aspectRatio(1, contentMode: .fit) .filled(by: image) "],
    "Shared/ArchiveCover.swift": [
        "Rectangle().fill(Palette.coverEmpty) .aspectRatio(1, contentMode: .fit) .filled(by: image) "],
    "Edit/LibraryScanModel.swift": [
        "Rectangle().fill(Palette.coverEmpty) .aspectRatio(1, contentMode: .fit) .filled(by: shown) "],
    # CD art, round
    "Edit/ArtworkLyricsPages.swift": ["DiscFace() .filled(by: image) .clipShape(Circle()) "],
    # a picture inside a song's file, on each device
    "Edit/TagsPages.swift": ["Rectangle().fill(DWPalette.card) .filled(by: image) .frame(width: 56, height: 56) .clipShape("],
    "Mac/Edit/MacTagsTab.swift": ["Rectangle().fill(DWPalette.card) .filled(by: image) .frame(width: 40, height: 40) .clipShape("],
    # a picture of your own, for an album and for a playlist
    "Edit/OwnPictureSheet.swift": [
        "Rectangle().fill(Palette.coverEmpty) .filled(by: mine) .frame(width: Self.side, height: Self.side).clipShape("],
    "Playlists/PlaylistPictureBox.swift": [
        "Rectangle().fill(Palette.coverEmpty) .filled(by: mine) .frame(width: side, height: side).clipShape("],
    # an artist's picture where it is round; the rest are fitted whole
    "Artist/ArtistToolsModel.swift": ["Rectangle().fill(Palette.coverEmpty) .filled(by: round ? shown : nil) "],
}


def code(path: Path) -> str:
    """The file with its comments out and its white space flat."""
    lines = [re.sub(r"(^|\s)//.*$", "", line) for line in path.read_text(encoding="utf-8").splitlines()]
    return re.sub(r"\s+", " ", " ".join(lines))


# ----------------------------------------------------------------------------- one way to fill a place

def test_nothing_fills_a_place_but_the_one_modifier():
    # `scaledToFill()` answers more than it is offered, so whatever lays it out takes the picture's shape
    found = {}
    for path in sorted(APP.rglob("*.swift")):
        fills = re.findall(r"scaledToFill\(\)|contentMode: \.fill\b|\.aspectRatio\(contentMode: \.fill", code(path))
        if fills:
            found[path.relative_to(APP).as_posix()] = len(fills)
    # the modifier's own, and Now Playing's backdrop: the cover, square by now, filling the screen - in a GeometryReader,
    # framed to it and clipped, so its size reaches nothing
    assert found == {"Shared/PictureFill.swift": 1, "Player/NowPlayingView.swift": 1}, found
    assert ("GeometryReader { space in CoverImage(id: cover, size: 360) .scaledToFill() "
            ".frame(width: space.size.width, height: space.size.height) .clipped() ") in code(
        APP / "Player" / "NowPlayingView.swift")


def test_the_picture_is_drawn_over_its_place_and_never_beside_it():
    text = code(FILL)
    assert ("func filled(by picture: Image?) -> some View { overlay { if let picture { picture.resizable().scaledToFill() "
            "} } .clipped() .contentShape(Rectangle()) }") in text
    assert text.count("scaledToFill()") == 1 and "ZStack" not in text
    # SwiftUI and nothing of the app's, so the Mac can measure this very file; the app's own pictures come to it by
    # CoverImage.swift's form
    assert re.findall(r"\bimport (\w+)", text) == ["SwiftUI"]
    assert ("func filled(by picture: UIImage?) -> some View { filled(by: picture.map { (shown: UIImage) -> Image in "
            "Image(uiImage: shown) }) }") in code(APP / "Shared" / "CoverImage.swift")


def test_every_picture_that_fills_a_place_goes_through_it():
    found = {}
    for path in sorted(APP.rglob("*.swift")):
        calls = len(re.findall(r"\.filled\(by:", code(path)))
        if calls:
            found[path.relative_to(APP).as_posix()] = calls
    assert found == {name: len(forms) for name, forms in SITES.items()}, found
    for name, forms in SITES.items():
        text = code(APP / name)
        for form in forms:
            assert text.count(form) == 1, f"{name}: {form}"


# ----------------------------------------------------------------------------- measured, on a Mac

SQUARE, WIDE, TALL, STRIP = "square", "wide", "tall", "strip"


@pytest.fixture(scope="module")
def measured(tmp_path_factory) -> dict:
    if sys.platform != "darwin" or shutil.which("swiftc") is None:
        pytest.skip("SwiftUI is measured on a Mac with Xcode")
    program = tmp_path_factory.mktemp("cover-square") / "measure"
    built = subprocess.run(["swiftc", "-swift-version", "5", str(FILL), str(MEASURE), "-o", str(program)],
                           capture_output=True, text=True, timeout=600)
    assert built.returncode == 0, built.stderr
    ran = subprocess.run([str(program)], capture_output=True, text=True, timeout=600)
    assert ran.returncode == 0, ran.stderr
    return json.loads(ran.stdout)


def size(sizes: dict, name: str) -> tuple[int, int]:
    width, height = sizes[name]
    return round(width), round(height)


def test_the_measurement_sees_the_fault(measured):
    # what CoverImage was: Now Playing's column, 345 across on James's phone, made wider by a wide cover
    old = measured[WIDE]["old"]
    assert size(old["column"], "cover") == (497, 414) and size(old["column"], "column")[0] == 414
    assert size(old["scrolled"], "cover") == (204, 204), "a Library tile past its own column"
    assert measured[STRIP]["old"]["pressed"]["beside"] == "", "and it took what was pressed beside it"
    # a square cover was never wrong
    assert measured[SQUARE]["old"] == measured[SQUARE]["new"]


@pytest.mark.parametrize("shape", [SQUARE, WIDE, TALL, STRIP])
def test_a_cover_of_any_shape_is_the_square_it_is_given(measured, shape):
    new = measured[shape]["new"]
    # Now Playing's column keeps its width, and the cover is the column's width each way
    assert size(new["column"], "cover") == (345, 345)
    assert size(new["column"], "column") == (345, 600)
    # a tile's width with no height given, a row's frame, and the backdrop past the screen's edges either way
    assert size(new["scrolled"], "cover") == (170, 170)
    assert size(new["framed"], "cover") == (56, 56)
    assert size(new["backdrop"], "backdrop") == (852, 852)
    # what is beside it is still pressed, and so is it
    assert new["pressed"] == {"beside": "beside", "cover": "cover"}


def test_a_cover_shows_its_middle_and_no_bare_edge(measured):
    # each picture is a third red, a third green, a third blue along its longer side
    for shape in (SQUARE, WIDE, TALL, STRIP):
        drawn = measured[shape]["new"]["drawn"]
        assert set(drawn) == {"top left", "top right", "middle", "bottom left", "bottom right"}, shape
        assert drawn["middle"] == "g", shape
        assert "-" not in drawn.values(), f"{shape}: the empty square shows"
    # six times as wide as it is tall: its middle sixth alone
    assert set(measured[STRIP]["new"]["drawn"].values()) == {"g"}
    # and cut equally at either side
    wide = measured[WIDE]["new"]["drawn"]
    assert (wide["top left"], wide["top right"]) == ("r", "b") == (wide["bottom left"], wide["bottom right"])
