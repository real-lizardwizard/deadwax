"""A damaged song stops looping (27 Nov, notes/ios.md "A damaged song stops looping").

23 FLACs came to James's server from Soulseek with stale bytes after the end of the audio. On the phone the sound
check (FLACVerifier) failed on each, deleted it and asked again - about 40 times each in a week - because a launch
turned every song given up on back to wanted. Core's DownloadRules now holds a damaged one (`isDamaged`) across a launch
and asks it again only when deadwax gives its file another size (`sizeAnswered`) or a person taps Try again; those
rules are tested in Swift (DamagedDownloadTests). These read the App's wiring of them in DownloadModel: a launch reads
the albums of songs in trouble again, every size deadwax gives goes through the rule, and only a person's ask asks a
damaged song afresh.
"""

from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MODEL = (REPO / "ios" / "App" / "Downloads" / "DownloadModel.swift").read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    """The text of the function (or block) whose first line starts with `signature`, to its closing brace."""
    start = source.index(signature)
    depth = 0
    for i in range(source.index("{", start), len(source)):
        depth += {"{": 1, "}": -1}.get(source[i], 0)
        if depth == 0:
            return source[start:i + 1]
    raise AssertionError(f"{signature}: no end")


def test_a_launch_reads_again_the_albums_of_songs_in_trouble():
    settle = body(MODEL, "private func settle(_ opened: DownloadStore) async")
    # the launch's own try is still Core's rule, which holds a damaged song
    assert "if first { r = DownloadRules.apply(.launched, to: r) }" in settle
    launch = body(settle, "        if first {\n            let held")
    assert ("for albumID in Set(records.values.filter(DownloadRules.readsAgainAtLaunch).map(\\.albumID)) {\n"
            "                readAgain(albumID, client: server.client)\n"
            "            }") in launch
    # after the albums with no kept answer are kept, so the two never ask one album twice
    assert settle.index("keepAlbum(albumID, client: server.client)") < settle.index("readAgain(albumID")


def test_reading_again_asks_the_album_alone_and_compares_its_sizes():
    again = body(MODEL, "private func readAgain(_ albumID: String, client: DeadwaxClient?)")
    assert "albumsAsked.insert(albumID).inserted" in again
    assert "albumsAsked.remove(albumID)" in again
    assert 'client.request(Routes.album, path: ["album_id": albumID])' in again
    assert "albumAnswered(album, body: response.body)" in again
    # nothing else of the album fetched at every launch
    assert "client.cover(" not in again and "keepLoudness(" not in again and "warmLevels(" not in again


def test_every_size_deadwax_gives_goes_through_the_rule():
    answered = body(MODEL, "func albumAnswered(_ album: Album, body: Data)")
    assert answered.count("DownloadRules.apply(.sizeAnswered(size), to: record)") == 2
    # the record's change is Core's alone: no size or state set here
    assert "sizeExpected =" not in answered and ".fileMissing" not in answered and ".retry" not in answered
    # a done copy whose record the rule takes off the phone is the file deleted
    assert "if record.state == .done, after.state != .done { refetch.insert(song.id) }" in answered


def test_only_a_persons_ask_asks_a_damaged_song_afresh():
    want = body(MODEL, "private func want(_ songs: [Song], origin: DownloadOrigin, album: Album? = nil, byHand: Bool = true)")
    assert "record = DownloadRules.asked(record, byHand: byHand)" in want
    assert ".retry" not in want
    library = body(MODEL, "private func wantLibrary(_ asks: [LibraryDownloads.Ask])")
    assert "record = DownloadRules.asked(record, byHand: false)" in library
    assert ".retry" not in library
    # a downloaded playlist's asks are its own, not a person's
    assert ("playlists.ask = { [weak self] songs, id in self?.want(songs, origin: .playlist(id), byHand: false) }"
            in MODEL)
    assert MODEL.count("self?.want(") == 1
    # every Try again is still the rule's retry
    assert "update([songID]) { DownloadRules.apply(.retry, to: $0) }" in body(MODEL, "func tryAgain(_ songID: String)")
    assert "DownloadRules.apply(.retry, to: $0)" in body(MODEL, "func tryAllAgain()")
    assert "DownloadRules.apply(.retry, to: $0)" in body(MODEL, "func tryAgain(playlist id: String)")


def test_the_check_still_deletes_a_mismatch_and_says_its_own_words_in_debug():
    checked = body(MODEL, "private func checked(_ id: String, in checkedStore: DownloadStore, url: URL")
    assert ("        case .mismatch:\n"
            "            try? FileManager.default.removeItem(at: url)\n"
            "            record = DownloadRules.apply(.soundMismatch, to: record)\n") in checked
    assert 'note("\\(id): checked \\(String(format: "%.1f", seconds)) s - \\(outcome)")' in checked
