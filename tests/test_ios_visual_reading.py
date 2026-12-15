"""
The Mac visualizers' reading, V2a (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"). App Design's ruling:
golden vectors from the approved prototype, but the prototype's page is NOT committed - an exporter takes its path and
refuses any page but the approved one, and the fixture it writes names that page's sha256. Read here as the sources
hold it:

  - the exporter's approved sha256 is the one the fixture names, and no copy of the page is tracked;
  - Debug's reader reads inside `latest`'s closure and starts again on a new song.
"""

import hashlib
import json
import re
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
EXPORTER = IOS / "scripts" / "export-visualizer-vectors.cjs"
FIXTURE = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "visualizer" / "visualizer-vectors.json"
APPROVED = "d482bd5cce96617d50c35dda0d6545064e91e2f6cbf01f6200188e7a3a1ce1e2"


def test_the_vectors_name_the_approved_page_and_the_page_is_not_committed():
    exporter = EXPORTER.read_text(encoding="utf-8")
    assert f"const APPROVED = '{APPROVED}'" in exporter
    assert "if (sha256(bytes) !== APPROVED) {" in exporter
    made = json.loads(FIXTURE.read_text(encoding="utf-8"))
    assert made["made_by"] == "ios/scripts/export-visualizer-vectors.cjs"
    assert made["made_from"]["deadwax-plans/visualizers/index.html"] == APPROVED
    tracked = subprocess.run(["git", "ls-files"], cwd=REPO, capture_output=True, text=True, check=True).stdout.splitlines()
    pages = [path for path in tracked if path.endswith(".html") and (REPO / path).is_file()
             and hashlib.sha256((REPO / path).read_bytes()).hexdigest() == APPROVED]
    assert pages == [], pages


def test_debugs_reader_reads_in_latest_and_starts_again_each_song():
    section = " ".join((IOS / "App" / "You" / "VisualizerDebugSection.swift").read_text(encoding="utf-8").split())
    assert "@State private var reader = VisualReader()" in section
    assert re.search(r"tap\.latest \{ \(window: SoundWindow\) -> Void in .*? reading = reader\.read\(window\) \}", section)
    assert ".onChange(of: player.current?.key) { reader.reset() }" in section
