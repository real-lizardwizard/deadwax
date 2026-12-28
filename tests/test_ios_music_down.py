"""
Navidrome down behind a deadwax that is there: the queue isn't gone through (28 Dec) - notes/ios.md "Navidrome down: the queue
isn't gone through (28 Dec)"; ~/Desktop/Code/deadwax-plans/q8-navidrome-down-rulings.md. The rule is Core's (MusicDownTests);
read here is that PlayerModel asks it, does what it says and no more, and that nothing it mustn't touch changed.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from tests.test_ios_mac_one_artist_page import APP, REPO, code, flat, member  # noqa: E402

PLAYER = code(APP / "Models" / "PlayerModel.swift")


def test_core_says_what_to_do_about_every_failure():
    failed = flat(member(PLAYER, "private func failed(_ state: EngineState, words: String) {"))
    assert failed.endswith(
        "after(MusicDown.after(failure, status: state.failure?.status, known: musicDown.stands(now: Monotonic.seconds()), "
        "intendsToPlay: controller.intendsToPlay, retried: retried, device: Platform.device), failure, of: key, controller)")
    assert "PlayerWords.afterEngineFailure" not in PLAYER, "Core's MusicDown asks it"
    told = flat(member(PLAYER, "private func after(_ told: MusicDown.After, _ failure: PlayerWords.Failure, of key: Int, "
                               "_ controller: QueueController) {"))
    assert re.findall(r"case ([^:]+(?:\(\.\w+\))?):", told) == [".usual(.retry)", ".usual(.skip)", ".usual(.stop)", ".ask", ".away(let sure)"]
    assert told.endswith("case .ask: askMusic(failure, of: key) case .away(let sure): musicDown.said(now: Monotonic.seconds(), sure: sure) "
                         "notOnPhone(controller, line: NavidromeGate.musicUnavailable, asksNext: !sure) }")


NOT_HERE = ("private func notOnPhone(_ controller: QueueController, line: String = DownloadWords.stoppedNotHere(Platform.device),\n"
            "                            asksNext: Bool = false) {")


def test_the_ask_is_one_and_any_action_calls_it_off():
    ask = flat(member(PLAYER, "private func askMusic(_ failure: PlayerWords.Failure, of key: Int) {"))
    assert ask.endswith(
        "let answer = await client?.musicStatus() ?? .other guard let self, !Task.isCancelled else { return } self.cancelRetry() "
        "guard self.heardEntry == key, let controller = self.controller, controller.intendsToPlay else { return } "
        "if MusicDown.tooLate(after: Monotonic.seconds() - since) { return controller.intendsToPlay = false } "
        "self.after(MusicDown.after(asking: answer), failure, of: key, controller) }")
    asks = [path.name for path in sorted((REPO / "ios" / "App").rglob("*.swift")) if "musicStatus()" in code(path)]
    assert asks == ["PlayerModel.swift"] and PLAYER.count("musicStatus()") == 1
    assert "askingMusic?.cancel() askingMusic = nil" in flat(member(PLAYER, "private func cancelRetry() {"))
    #? the word goes as a song plays and as the listener plays one (Play, a queue started, a row tapped, an older one), and nothing
    #? else ever starts the music (Q8-7)
    assert PLAYER.count("musicDown.over()") == 5
    for name in ("private func startQueue(cancelsRetry: Bool = true, _ body: (QueueController) -> Void) {",
                 "func jump(to key: Int) -> Bool {", "func rollBack(_ rows: [Brought], floor: Int?) -> Bool {"):
        assert member(PLAYER, name).count("musicDown.over()") == 1, name
    #? but not as songs are only added, a run of songs being passed over
    assert ("if cancelsRetry { cancelRetry() musicDown.over() } sleptSincePlay = false"
            in flat(member(PLAYER, "private func startQueue(cancelsRetry: Bool = true, _ body: (QueueController) -> Void) {")))
    assert "case .playing: retrying = false musicDown.over()" in flat(PLAYER)
    assert "sleptSincePlay = false musicDown.over() link.resume()" in flat(member(PLAYER, "private func playOn() {"))
    assert flat(PLAYER).count("playOn()") == 3


def test_while_navidrome_is_known_to_be_gone_no_song_is_waited_for():
    """Q12's review: one that hangs takes 10 to 20 s to fail a song, longer than the word lasts, so each on the way to one here would
    have had its own waits. While the word stands its open fails at once, as with deadwax out of reach."""
    assert ("private var musicDown = MusicDown.Word() { didSet { link?.reach.musicDownUntil = musicDown.until } }") in flat(PLAYER)
    #? and a link made anew has it as it stands (Q12-10)
    assert ("made.reach.online = reachability?.online ?? true made.reach.musicDownUntil = musicDown.until"
            in flat(member(PLAYER, "private func ensureLink() -> PlayerEngineLink? {")))
    engine = flat(code(APP / "Models" / "PlayerModel+Engine.swift"))
    assert "var streams: Bool { online && Monotonic.seconds() > musicDownUntil }" in engine
    assert ("if let url = files.downloads.url(for: song.id) { source = try FileSource(url: url, start: start) } "
            "else if !reach.streams, files.cache.reusable(song) == nil { throw AudioFailure(") in engine
    assert engine.count("reach.online") == 0 and engine.count("reach.streams") == 1
    #? the second look's: nor fetched ahead, a burst of requests deadwax would each hold for as long as Navidrome hangs - nor who is
    #? signed in asked, once a song. A song asked for that fails still asks (a stream's 401 brings the sign-in)
    assert "guard controller?.intendsToPlay == true, link.reach.streams, let client = server.client," in flat(
        member(PLAYER, "private func keepAndPrefetch() {"))
    assert "if !askedAfterFailure, link?.reach.streams != false { askedAfterFailure = true Task { await server.refreshMe() } }" in flat(
        member(PLAYER, "private func failed(_ state: EngineState, words: String) {"))
    assert PLAYER.count("reach.streams") == 2


def test_a_retry_hours_late_starts_nothing():
    """Q12-6: the app put to sleep with the retry's 1.5 s out. By a clock that counts the sleep, which asyncAfter's own doesn't."""
    retry = flat(member(PLAYER, "private func scheduleRetry(of key: Int) {"))
    assert retry.startswith("retryWork?.cancel() let since = Monotonic.seconds() let work = ")
    late = ("guard self.heardEntry == key, let controller = self.controller, controller.intendsToPlay, let link = self.link else { return } "
            "if MusicDown.tooLate(after: Monotonic.seconds() - since) { self.retried = false controller.intendsToPlay = false return } ")
    #? so its words stay up and nothing is asked for: both come after
    assert late in retry and retry.index("errorLine = nil") > retry.index(late) < retry.index("link.resume()")
    assert PLAYER.count("MusicDown.tooLate(") == 2 and "ContinuousClock.now" in (APP / "Models" / "PlayerModel+Engine.swift").read_text()


def test_no_line_but_a_skips_stands_over_a_song_that_plays():
    """Q9: a seek since it stopped has the engine paused, so Play left why it stopped up over the song. One rule for them all."""
    changed = flat(member(PLAYER, "private func engineChanged(_ state: EngineState) {"))
    assert ("case .playing: retrying = false musicDown.over() if was.phase != .playing, state.key == heardEntry, errorLine != nil, "
            "errorLine != skipNotice { errorLine = nil } if let key = state.key") in changed
    assert "let was = engineState engineState = state " in changed and changed.index(" follow() ") < changed.index("case .playing:")
    #? the skip's is the next song's for its 5 s, and its own clock takes it down
    assert flat(member(PLAYER, "private func showSkipped(_ words: String) {")).endswith(
        "errorLine = words skipNotice = words Task { try? await Task.sleep(for: .seconds(PlayerWords.skipNoticeSeconds)) "
        "guard shown == skipShown else { return } skipNotice = nil if errorLine == words { errorLine = nil } }")
    assert len(re.findall(r"\bskipNotice = ", PLAYER)) == 2
    #? every line there is, each said of a song that isn't playing: a new one has to be so too, or be let through here as the skip's is
    assert sorted(re.findall(r"errorLine = (?!nil)([^}\n]+?)\s*(?:\}|\n)", PLAYER)) == sorted([
        "DownloadWords.stoppedNotHere(Platform.device)", "DownloadWords.stoppedNotHere(Platform.device)", "ErrorWords.other",
        "ErrorWords.other", "PlayerWords.words(failure)", "PlayerWords.words(failure)", "PlayerWords.words(failure)",
        "PlayerWords.words(failure)", "line", "words"])


def test_a_refusal_as_the_next_song_starts_is_not_said_over():
    """Q9-5: iOS refusing the session as a skip plays the next song is said by the act itself, and the skip's own words went over it at once."""
    told = flat(member(PLAYER, "private func after(_ told: MusicDown.After, _ failure: PlayerWords.Failure, of key: Int, "
                               "_ controller: QueueController) {"))
    away = flat(member(PLAYER, NOT_HERE))
    skips = "act { skippedTo = controller.skipFailed() } if skippedTo != nil { if refusalSaid { return } "
    assert skips + "showSkipped(" in told
    assert "if let passed { if refusalSaid { return } errorLine = nil say(" in away
    assert PLAYER.count("skipFailed()") == 2
    #? the flag is that act's own: the song change in it takes any other away, and the refusal is said as the act ends
    assert "refusalSaid = false" in flat(member(PLAYER, "private func songChanged(to entry: Int?) {"))
    assert flat(member(PLAYER, "private func act(_ body: () -> Void) {")).endswith("body() acting = false sayRefusal()")
    assert PLAYER.count("refusalSaid = true") == 1


def test_out_of_reach_says_its_own_words_still():
    away = flat(member(PLAYER, NOT_HERE))
    assert away.endswith("controller.intendsToPlay = false errorLine = line")
    assert re.findall(r"(?<!func )notOnPhone\([^)]*\)", PLAYER) == [
        "notOnPhone(controller)", "notOnPhone(controller, line: NavidromeGate.musicUnavailable, asksNext: !sure)"]


def test_out_of_reach_repeat_all_comes_round_to_a_song_here():
    """Q10, James's: asked first, which adds nothing, so the Apple TV and a song tapped in Up Next stop as they did. Only on a guess
    that Navidrome is gone is the next song asked for, here or not."""
    away = flat(member(PLAYER, NOT_HERE))
    assert ("let after = OfflinePlay.after(intendsToPlay: controller.intendsToPlay, hereAfter: controller.hasOneHere { playsHere($0) }, "
            "chosen: chosen, device: Platform.device) if after == .skip {") in away
    assert ("act { passed = asksNext && onward(queue) != nil ? controller.skipFailed().map { _ in 1 } : controller.skipFailed(toOneHere: { playsHere($0) }) } "
            "if let passed {") in away
    assert "say(skipRun.skipped(title: title, songs: passed, now: Monotonic.seconds(), device: Platform.device))" in away
    assert PLAYER.count("hasOneHere") == 1 and PLAYER.count("skipFailed(toOneHere") == 1


def test_no_check_asks_for_navidrome_to_be_stopped():
    """Q8-9: the guide says what it does, that nobody has seen it, and nothing to try."""
    guide = flat((REPO / "docs" / "ios.md").read_text(encoding="utf-8"))
    assert "Your music isn\'t available right now." in guide and "nobody has seen it yet." in guide
