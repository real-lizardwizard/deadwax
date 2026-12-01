"""A damaged song stops looping (27 Nov, notes/ios.md "A damaged song stops looping").

23 FLACs came to James's server from Soulseek with stale bytes after the end of the audio. On the phone the sound
check (FLACVerifier) failed on each, deleted it and asked again - about 40 times each in a week - because a launch
turned every song given up on back to wanted. Core's DownloadRules now holds a damaged one (`isDamaged`: three of the
check's failures) across a launch and asks it again only when deadwax gives its file another size (`sizeAnswered`) or a
person asks; this build's first launch carries over what an older build gave up on after its check (`atLaunch`); a
launch reads again only damaged songs' albums, one at a time and online (`albumsReadAgain`). Those rules are tested in
Swift (DamagedDownloadTests), the verifier on real files (DamagedCopyTests). These read the App's wiring of them in
DownloadModel.
"""

from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MODEL = (REPO / "ios" / "App" / "Downloads" / "DownloadModel.swift").read_text(encoding="utf-8")
SCREEN = (REPO / "ios" / "App" / "Downloads" / "DownloadsScreen.swift").read_text(encoding="utf-8")
CONTROL = (REPO / "ios" / "App" / "Downloads" / "DownloadControl.swift").read_text(encoding="utf-8")
APP = (REPO / "ios" / "App" / "DeadwaxApp.swift").read_text(encoding="utf-8")
STREAMINFO = (REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "FLACStreamInfo.swift").read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    """The text of the function (or block) whose first line starts with `signature`, to its closing brace."""
    start = source.index(signature)
    depth = 0
    for i in range(source.index("{", start), len(source)):
        depth += {"{": 1, "}": -1}.get(source[i], 0)
        if depth == 0:
            return source[start:i + 1]
    raise AssertionError(f"{signature}: no end")


def test_a_launch_carries_over_once_and_reads_again_only_damaged_songs_albums_online():
    settle = body(MODEL, "private func settle(_ opened: DownloadStore) async")
    # the carry-over: at this build's first launch on the store, only while its meta row is unset (and readable)
    assert ("let recheck = first && ((try? opened.database.meta(DownloadRules.recheckKey) == nil) ?? false)"
            in settle)
    assert "let carried = recheck ? Set(records.values.filter(DownloadRules.carriedOver).map(\\.id)) : []" in settle
    # the launch's own try, and the carry-over's retry, are Core's rule
    assert "if first { r = DownloadRules.atLaunch(r, recheck: recheck) }" in settle
    assert ".launched" not in settle and ".retry" not in settle
    assert "try? opened.database.setMeta(DownloadRules.recheckKey, String(ListenTracker.wallMs()))" in settle
    assert settle.index("DownloadRules.atLaunch(r, recheck: recheck)") < settle.index("setMeta(DownloadRules.recheckKey")
    # (the third commit) the carry-over marked made only once its writes are in
    assert "let committed = update(Array(records.keys)) { record in" in settle
    assert "        if recheck, committed {\n            try? opened.database.setMeta(DownloadRules.recheckKey" in settle
    launch = body(settle, "        if first {\n            let held")
    assert ("readAgain(DownloadRules.albumsReadAgain(Array(records.values), carried: carried, online: reachability.online),\n"
            "                      client: server.client)") in launch
    assert launch.count("readAgain(") == 1 and "for albumID" not in launch
    # after the albums with no kept answer are kept, so the two never ask one album twice
    assert settle.index("keepAlbum(albumID, client: server.client)") < settle.index("readAgain(DownloadRules")


def test_reading_again_asks_one_album_at_a_time_alone_and_compares_its_sizes():
    again = body(MODEL, "private func readAgain(_ albumIDs: [String], client: DeadwaxClient?)")
    # one task, the albums in turn - never a task each
    assert again.count("Task {") == 1 and "for albumID in albumIDs {" in again
    assert "guard self.store === store, reachability.online else { return }" in again
    assert "albumsAsked.insert(albumID).inserted" in again
    assert "defer { albumsAsked.remove(albumID) }" in again
    assert 'try await client.answer(client.request(Routes.album, path: ["album_id": albumID]))' in again
    assert "albumAnswered(album, body: response.body)" in again
    # nothing else of the album fetched at every launch
    assert "client.cover(" not in again and "keepLoudness(" not in again and "warmLevels(" not in again
    assert MODEL.count("readAgain(") == 2


def test_every_size_deadwax_gives_goes_through_the_rule_and_an_answer_that_changed_nothing_writes_nothing():
    answered = body(MODEL, "func albumAnswered(_ album: Album, body: Data)")
    assert answered.count("DownloadRules.apply(.sizeAnswered(size), to: record)") == 2
    # the record's change is Core's alone: no size or state set here
    assert "sizeExpected =" not in answered and ".fileMissing" not in answered and ".retry" not in answered
    # a done copy whose record the rule takes off the phone is the file deleted
    assert "if record.state == .done, after.state != .done { refetch.insert(song.id) }" in answered
    # the album as kept and no size changed: no write, no read back
    assert "let same = albums[album.id] == album" in answered
    assert ("        if !same {\n"
            "            try? store.database.putAlbum(id: album.id, json: body, fetchedAt: ListenTracker.wallMs())\n"
            "            albums[album.id] = album\n"
            "        }") in answered
    assert ("        guard !sizes.isEmpty else {\n"
            "            if !same { reload() }\n"
            "            return\n"
            "        }") in answered


def test_a_persons_ask_and_a_playlists_ask_a_damaged_song_afresh_your_librarys_doesnt():
    want = body(MODEL, "private func want(_ songs: [Song], origin: DownloadOrigin, album: Album? = nil, byHand: Bool = true)")
    assert "record = DownloadRules.asked(record, byHand: byHand)" in want
    assert ".retry" not in want
    library = body(MODEL, "private func wantLibrary(_ asks: [LibraryDownloads.Ask])")
    assert "record = DownloadRules.asked(record, byHand: false)" in library
    assert ".retry" not in library
    # (after the review) a playlist's Download is a person's tap, and it asks each song once
    assert "playlists.ask = { [weak self] songs, id in self?.want(songs, origin: .playlist(id)) }" in MODEL
    assert "byHand: false" not in MODEL.replace("DownloadRules.asked(record, byHand: false)", "")
    assert MODEL.count("self?.want(") == 1
    # every Try again is still the rule's retry
    assert "update([songID]) { DownloadRules.apply(.retry, to: $0) }" in body(MODEL, "func tryAgain(_ songID: String)")
    assert "DownloadRules.apply(.retry, to: $0)" in body(MODEL, "func tryAllAgain()")
    assert "DownloadRules.apply(.retry, to: $0)" in body(MODEL, "func tryAgain(playlist id: String)")


def test_the_check_reads_the_whole_head_and_counts_a_decode_that_stopped_short_as_damage():
    # STREAMINFO from as much of the head as the ID3v2 tag before it needs - the one way, at arrival and at the check
    assert "64 * 1024" not in MODEL
    assert MODEL.count("FLACStreamInfo.read(") == 2
    assert "let info = isFLAC ? FLACStreamInfo.read(file) : nil" in body(MODEL, "private func arrive(")
    assert ("FLACVerifier.timed(url, info: FLACStreamInfo.read(url), stop: { stop.isSet })"
            in body(MODEL, "private func checkNext()"))
    checked = body(MODEL, "private func checked(_ id: String, in checkedStore: DownloadStore, url: URL")
    assert ("        case .mismatch:\n"
            "            try? FileManager.default.removeItem(at: url)\n"
            "            record = DownloadRules.apply(.soundMismatch, to: record)\n") in checked
    damaged = checked[checked.index("        case .damaged(let words):"):checked.index("        case .unreadable(let words):")]
    assert "try? FileManager.default.removeItem(at: url)" in damaged
    assert "record = DownloadRules.apply(.soundMismatch, to: record)" in damaged
    assert 'note("\\(id): \\(words)")' in damaged
    # a file iOS couldn't read keeps today's rule
    unreadable = checked[checked.index("        case .unreadable(let words):"):checked.index("        case .later(let words):")]
    assert "record = DownloadRules.apply(.unreadable, to: record)" in unreadable
    assert 'note("\\(id): checked \\(String(format: "%.1f", seconds)) s - \\(outcome)")' in checked
    # (the third commit) a clone that couldn't be cut keeps the copy, unchecked, as a stopped check does: no delete, no try
    later = checked[checked.index("        case .later(let words):"):checked.index("        case .stopped:")]
    assert "removeItem" not in later and "DownloadRules.apply" not in later
    assert 'note("\\(id): \\(words) - checked again later")\n            return\n' in later


def test_the_update_says_whether_it_committed():
    update = body(MODEL, "private func update(_ ids: [String], _ change: (DownloadRecord) -> DownloadRecord) -> Bool")
    assert "guard let store else { return false }" in update
    assert "let committed = (try? store.database.transaction {" in update
    assert "}) != nil" in update and update.rstrip().endswith("return committed\n    }")


def test_the_words_key_on_being_held_at_every_place_they_are_said():
    # every listener's failure words in the App say whether the song is held as damaged
    calls = SCREEN.count("DownloadWords.failure(") + CONTROL.count("DownloadWords.failure(")
    assert calls == 4 and MODEL.count("DownloadWords.failure(") == 0
    assert "held: first.map(DownloadRules.isDamaged) ?? false" in SCREEN
    assert CONTROL.count("held: downloads.isDamaged(") == 3
    assert ("    func isDamaged(_ songID: String) -> Bool {\n"
            "        records[songID].map(DownloadRules.isDamaged) ?? false\n"
            "    }") in MODEL


def test_a_start_sweeps_the_clones_before_anything_opens_a_file():
    init = body(APP, "    init() {")
    first = init.split("\n")[1:4]
    assert [line.strip() for line in first if not line.strip().startswith("//")][0] == "FLACCut.sweep()"
    assert APP.count("FLACCut.sweep(") == 1


def test_streaminfo_is_read_past_an_id3v2_tag_by_a_seek():
    read = body(STREAMINFO, "    public static func read(_ url: URL) -> FLACStreamInfo? {")
    assert "handle.seek(toOffset: UInt64(at))" in read
    assert "handle.read(upToCount: 8 + 34 - head.count)" in read
    assert "headLength" not in STREAMINFO and "64 * 1024" not in STREAMINFO


def test_the_downloads_screen_counts_a_flac_kept_by_size_as_by_size():
    assert "let verdict = DownloadRules.verdict(records)" in SCREEN
    assert "$0.flac != nil" not in SCREEN
