"""
The Mac visualizers' reading, V2a (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"). App Design's ruling:
golden vectors from the approved prototype, but the prototype's page is NOT committed - an exporter takes its path and
refuses any page but the approved one, and the fixture it writes names that page's sha256. Read here as the sources
hold it:

  - the exporter's approved sha256 is the one the fixture names, and no copy of the page is tracked;
  - Debug's reader reads inside `latest`'s closure only what Listen brings, and starts again on each song heard.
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


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def test_debugs_reader_reads_in_latest_only_what_listen_brings():
    """Review, 15 Dec: a Debug opened with Listen off read the tap's history - another listening's - and its rows said
    numbers, not "Nothing yet". It reads through `read(_:listening:)` (VisualReaderTests' debugReadsOnlyWhatListenBrings)."""
    section = _words(IOS / "App" / "You" / "VisualizerDebugSection.swift")
    assert "@State private var reader = VisualReader()" in section
    assert re.search(r"tap\.latest \{ \(window: SoundWindow\) -> Void in .*? "
                     r"if let read = reader\.read\(window, listening: listen\) \{ reading = read \} \}", section)
    assert "reader.read(window)" not in section


def test_debugs_reader_starts_again_on_each_song_heard():
    """Review, 15 Dec: a queue entry's key is not unique - `startUpNext` numbers each new queue from 0 and `playTracks`
    replaces the queue in place - so watching `player.current?.key`, album A's first song (key 0) then Play on album B
    (key 0) changed nothing, and A's curve and lock carried into B. It watches `engineState.key`: the engine's key for the
    entry HEARD (`current` follows the ear at a gapless join), which carries the queue's generation in its top bits, and
    a state of an older generation never reaches `engineState`."""
    section = _words(IOS / "App" / "You" / "VisualizerDebugSection.swift")
    assert ".onChange(of: player.engineState.key) { reader.reset() }" in section
    assert "current?.key" not in section
    engine = _words(IOS / "App" / "Models" / "PlayerModel+Engine.swift")
    assert "static func engineKey(_ key: Int, generation: Int) -> Int { generation << 32 | (key & 0xFFFF_FFFF) }" in engine
    assert "return EngineTrack(key: Self.engineKey(key, generation: generation)," in engine
    model = _words(IOS / "App" / "Models" / "PlayerModel.swift")
    assert "private(set) var engineState = EngineState()" in model
    assert re.search(r"private func engineChanged\(_ state: EngineState\) \{ guard let link else \{ return \} "
                     r"if let key = state\.key \{ guard link\.isCurrent\(key\) else \{ return \} \} .*? engineState = state", model)
    state = _words(IOS / "DeadwaxKit" / "Sources" / "DeadwaxAudio" / "PlaybackEngine.swift")
    assert "/// The entry heard (its key), and where it is in the CURRENT tracks. public var key: Int?" in state
    assert "/// `current` follows the song heard." in state
