"""
When the song playing's lyrics are asked for again (28 Dec) - notes/ios.md "Lyrics asked for again after a drop (28 Dec)";
~/Desktop/Code/deadwax-plans/q5-q6-rulings.md, Q6.

"Couldn't load the lyrics." stood with a Try Again that then worked, twice over: an ask still out as deadwax came back into
reach was waited for until it failed, and one that died in a drop too short for deadwax to be called out of reach was never
made again. Whether to ask is Core's (LyricsTests: `asks`, `asksOnceMore`); what LyricsModel does with it is read here.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from tests.test_ios_mac_one_artist_page import APP, REPO, code, flat, member  # noqa: E402

MODEL = APP / "Models" / "LyricsModel.swift"


def test_an_ask_sent_before_deadwax_came_back_is_not_waited_for():
    model = code(MODEL)
    assert "inReach = reachability.online reachability.whenChanged { [weak self] in self?.reachChanged() }" in flat(model)
    assert flat(member(model, "private func reachChanged() {")) == (
        "if reachability.online, !inReach { returns += 1 } inReach = reachability.online refresh()")
    assert flat(member(model, "private func refresh() {")).endswith(
        "guard active, reachability.online else { return } if Lyrics.asks(changed: changed, inHand: lyrics != nil, asking: asking, "
        "sentBeforeReturn: sentAt != returns) { ask(id) }")
    asking = flat(member(model, "private func ask(_ id: String, again: Bool = false) {"))
    assert "asking = true sentAt = returns Task {" in asking
    # counted in one place, and written as an ask is sent alone
    assert model.count("returns += 1") == 1 and model.count("sentAt = ") == 2, "its own 0, and the ask's"


def test_an_ask_nothing_answered_is_made_once_more_after_the_probe():
    asking = flat(member(code(MODEL), "private func ask(_ id: String, again: Bool = false) {"))
    failed = asking[asking.index("} catch {"):]
    assert failed.startswith(
        "} catch { guard mine == generation else { return } "
        "if Lyrics.asksOnceMore(error, again: again, inHand: lyrics != nil) { await reachability.settled() "
        # another song, another person or a newer ask meanwhile: this one lets go
        "guard mine == generation else { return } "
        "if active, reachability.online, server.client != nil { return ask(id, again: true) } } "
        # else the failure is said, as it was
        "asking = false if !APIFailure.isCancellation(error) { failure = Lyrics.failure(error) } }"), failed
    # once: nothing else asks with `again`, and the song ahead is asked for as it was
    assert code(MODEL).count("again: true") == 1
    ahead = member(code(MODEL), "func ahead() {")
    assert "asksOnceMore" not in ahead and "settled" not in ahead


def test_an_older_asks_answer_draws_only_for_the_same_song_with_nothing_in_hand():
    asking = flat(member(code(MODEL), "private func ask(_ id: String, again: Bool = false) {"))
    assert ("guard mine == generation || (id == song && lyrics == nil) else { return } lyrics = fresh.lyrics "
            "self.etag = fresh.etag") in asking
    # its own ask over only when the answer is the newest one's: the newer is still on its way
    assert "guard mine == generation else { return } asking = false failure = nil } catch {" in asking


def test_the_apple_tv_shares_the_model():
    """The same file, compiled into both targets: nothing of this is under ios/TV."""
    tv = "".join(code(path) for path in sorted((REPO / "ios" / "TV").glob("*.swift")))
    assert "LyricsModel(server: server, player: player, downloads: nil, reachability: reachability)" in tv
    assert "asksOnceMore" not in tv and "Lyrics.asks(" not in tv
