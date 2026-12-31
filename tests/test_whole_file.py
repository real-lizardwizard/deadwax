"""
A cover, an artist picture, CD art or a .lrc is written whole or not at all (3.0.28) - src/whole_file.py.

Until then the five writes wrote straight onto the real name: a disk that filled part-way left a file cut
short there, which destroyed a cover being replaced under the same name and was "already there" to every
later Save with Replace off.
"""

import os
import re
import stat
from pathlib import Path

import pytest

from src import artist_art
from src.config import Config
from src.whole_file import PART_PREFIX, PART_SUFFIX, write_whole

OLD, NEW = b"the old picture, every byte of it", b"the new one"


@pytest.fixture
def cut_short(monkeypatch):
    """A disk that fills part-way through a write: half the bytes land, then the write fails."""
    real = Path.write_bytes

    def write_bytes(self, data):
        real(self, data[:len(data) // 2])
        raise OSError(28, "No space left on device", str(self))

    monkeypatch.setattr(Path, "write_bytes", write_bytes)


def names(directory: Path) -> list[str]:
    return sorted(p.name for p in directory.iterdir())


def test_a_new_file_is_written_with_nothing_left_beside_it(tmp_path):
    write_whole(tmp_path / "cover.jpg", NEW)

    assert (tmp_path / "cover.jpg").read_bytes() == NEW
    assert names(tmp_path) == ["cover.jpg"]


def test_a_file_there_already_is_replaced_whole(tmp_path):
    (tmp_path / "cover.jpg").write_bytes(OLD)

    write_whole(tmp_path / "cover.jpg", NEW)

    assert (tmp_path / "cover.jpg").read_bytes() == NEW
    assert names(tmp_path) == ["cover.jpg"]


def test_a_write_cut_short_leaves_the_old_file_as_it_was(tmp_path, cut_short):
    with open(tmp_path / "cover.jpg", "wb") as file:
        file.write(OLD)

    with pytest.raises(OSError):
        write_whole(tmp_path / "cover.jpg", NEW)

    assert (tmp_path / "cover.jpg").read_bytes() == OLD, "the cover being replaced is not the one cut short"
    assert names(tmp_path) == ["cover.jpg"], "and the half-written file is gone"


def test_a_write_cut_short_leaves_no_file_to_be_taken_as_already_there(tmp_path, cut_short):
    with pytest.raises(OSError):
        write_whole(tmp_path / "artist.jpg", NEW)

    assert names(tmp_path) == []


def test_the_error_names_the_file_asked_for_never_the_temporary_one(tmp_path, cut_short):
    with pytest.raises(OSError) as raised:
        write_whole(tmp_path / "cover.jpg", NEW)

    assert raised.value.errno == 28 and raised.value.filename == str(tmp_path / "cover.jpg")
    assert "No space left on device" in str(raised.value) and PART_SUFFIX not in str(raised.value)


def test_a_folder_that_cant_be_written_to_is_an_oserror_naming_the_file(tmp_path):
    with pytest.raises(OSError) as raised:
        write_whole(tmp_path / "no such folder" / "cover.jpg", NEW)

    assert isinstance(raised.value, FileNotFoundError)
    assert raised.value.filename == str(tmp_path / "no such folder" / "cover.jpg")


def test_the_temporary_name_is_hidden_short_and_no_pictures_name(tmp_path, monkeypatch):
    """Nothing looking for cover.*, artist.*, disc*.* or a song's .lrc may take it for one - and it is not made
    from the real name, which for a .lrc can already be as long as a name may be."""
    seen = []
    real = Path.write_bytes

    def write_bytes(self, data):
        seen.append(self)
        return real(self, data)

    monkeypatch.setattr(Path, "write_bytes", write_bytes)
    long_name = "01 " + "a" * 248 + ".lrc"
    assert len(long_name) == 255

    write_whole(tmp_path / long_name, NEW)

    assert (tmp_path / long_name).read_bytes() == NEW
    assert len(seen) == 1 and seen[0].parent == tmp_path, "beside the file: a rename, never a copy across disks"
    assert re.fullmatch(re.escape(PART_PREFIX) + r"[0-9a-f]{16}" + re.escape(PART_SUFFIX), seen[0].name)


def test_a_file_replaced_keeps_its_permissions(tmp_path):
    target = tmp_path / "cover.jpg"
    target.write_bytes(OLD)
    os.chmod(target, 0o664)

    write_whole(target, NEW)

    assert stat.S_IMODE(target.stat().st_mode) == 0o664 and target.read_bytes() == NEW


def test_a_link_is_replaced_never_written_through(tmp_path):
    """Every caller refuses a link first (LINK_REFUSED); if one ever got here, what it points at is left alone."""
    outside = tmp_path / "elsewhere.jpg"
    outside.write_bytes(OLD)
    folder = tmp_path / "album"
    folder.mkdir()
    (folder / "cover.jpg").symlink_to(outside)

    write_whole(folder / "cover.jpg", NEW)

    assert outside.read_bytes() == OLD
    assert not (folder / "cover.jpg").is_symlink() and (folder / "cover.jpg").read_bytes() == NEW


@pytest.mark.parametrize("module", ["retag", "artist_art", "disc_art", "lyrics"])
def test_no_writer_of_pictures_or_lyrics_writes_in_place(module):
    """The five writes go through write_whole; a write_bytes or write_text in these files is one that doesn't."""
    source = (Path(__file__).parent.parent / "src" / f"{module}.py").read_text(encoding="utf-8")

    assert "write_whole(" in source
    assert not re.search(r"\.write_(bytes|text)\(", source)


def test_an_artist_picture_cut_short_is_a_problem_and_the_old_one_stays(tmp_path, monkeypatch, cut_short):
    """Through the writer itself: Replace on, the same name, a disk that fills part-way."""
    album = tmp_path / "Dance Gavin Dance" / "Jackpot Juicer (2022)"
    album.mkdir(parents=True)
    for name, data in (("01 - Untitled 2.flac", b"fLaC"), ("../artist.jpg", OLD)):
        with open(album / name, "wb") as file:
            file.write(data)
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))

    plan = artist_art.plan_artist_art("Dance Gavin Dance", ["thumb"], str(tmp_path), replace=True)
    results = artist_art.execute_artist_art(plan, {"thumb": (b"\xff\xd8\xff new", "image/jpeg")}, mode="apply")

    assert results["written"] == []
    assert len(results["problems"]) == 1 and results["problems"][0].startswith("could not save artist.jpg: ")
    assert "No space left on device" in results["problems"][0] and PART_SUFFIX not in results["problems"][0]
    assert (album.parent / "artist.jpg").read_bytes() == OLD
    assert names(album.parent) == ["Jackpot Juicer (2022)", "artist.jpg"]
