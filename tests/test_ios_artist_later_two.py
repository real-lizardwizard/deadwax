"""
The two smaller artist-page faults (1 Jan) - notes/ios.md "The two smaller artist-page faults (1 Jan)";
~/Desktop/Code/deadwax-plans/artist-later-two-start-note.md, App Design's LT-1 to LT-11.

James: "fix the two smaller artist-page faults too": (L5) an artist's page opened out of reach went empty as deadwax came
back, until their answer landed; (L6) the page of an album you don't have asked for the library's word once, and never
again when that ask was dropped or failed, or the page was opened out of reach. When each happens is Core's
(ArtistOffline.drawsHere, OwnedAgain - both in Swift tests); what only the Swift views decide is read here.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
VIEW = APP / "Artist" / "ArtistView.swift"
MODEL = APP / "Models" / "ArtistPageModel.swift"
GROUP = APP / "Search" / "GroupView.swift"


def flat(path: Path) -> str:
    """A Swift file with its comments blanked, its spaces one each (no line read here holds a // in a string)."""
    return " ".join(re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8")).split())


def test_the_phones_albums_stay_drawn_as_deadwax_comes_back():
    model = flat(MODEL)
    assert ("func albums(online: Bool, downloads: DownloadModel?) -> [Album] { guard let downloads, "
            "ArtistOffline.drawsHere(online: online, held: hereHeld, answered: answer != nil, "
            "settled: failure != nil || empty) else { return answer?.album ?? [] }") in model
    # held only once some were drawn, and let go for another artist or person - never anywhere else
    assert "if !here.isEmpty { hereHeld = true } return here }" in model
    assert model.count("hereHeld = ") == 3 and "@ObservationIgnored private var hereHeld = false" in model
    start = model.index("if key != self.key {")
    assert "hereHeld = false" in model[start:model.index("if answer == nil, let kept", start)]


def test_a_failure_from_before_deadwax_went_is_not_the_returns():
    assert "func back() { if hereHeld, answer == nil, !gone { failure = nil } }" in flat(MODEL)
    view = flat(VIEW)
    # only as deadwax comes back: Try Again keeps the failure drawn while it asks, as ever
    assert view.count("model.back()") == 1
    assert ".onChange(of: reachability.online) { _, online in guard online else { return } model.back() reload() }" in view


def test_play_and_top_songs_still_wait_for_deadwaxs_answer():
    # the rows alone stay (LT-2, a guard: as it was before): Play, Shuffle and their line go by the ask, and a top song
    # says nothing until their albums are in
    assert "let playable = online ? model.asks.playable : !offlineAlbums.isEmpty" in flat(VIEW)
    assert "var library: ArtistPage.Library { if answer != nil { return .done }" in flat(MODEL)
    assert "let library = online && !answered ? nil : TopSongs.library(" in flat(MODEL)


def test_the_album_page_asks_for_the_librarys_word_again():
    group, view = flat(GROUP), flat(VIEW)
    assert ".task(id: server.person) { askOwned() await model.load(client: server.client, online: reachability.online) }" in group
    assert ("private func askOwned() { ownedAgain = OwnedAgain(dropped: search.askingOwned) search.refreshOwned() }") in group
    # back in reach: the library's word when there is none, whether or not MusicBrainz's answer is in hand
    assert ("guard online else { return } if search.ownedIndex == nil { askOwned() } "
            "if model.answer == nil { reload() } }") in group
    assert group.count(" askOwned() ") - group.count("func askOwned() ") == 2
    # the very task of an artist's page, but for who the page is
    task = view[view.index('.task(id: "\\(taskKey)|\\(reachability.online)|\\(search.ownedIndex == nil'):]
    task = task[:task.index("search.refreshOwned() }") + len("search.refreshOwned() }")]
    assert task.count("guard ") == 2 and task.replace("taskKey", "server.person", 1) in group
