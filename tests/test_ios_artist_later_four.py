"""
The artist page's four (1 Jan) - notes/ios.md "The artist page's four (1 Jan)";
~/Desktop/Code/deadwax-plans/artist-later-four-start-note.md, App Design's LF-1 to LF-9.

James: "fix the four from the later list" - what the review of the Mac's two artist-page gaps had found and left, on both
devices: (L1) the library's word on whose their albums are, never asked for again once an ask was dropped or failed; (L2) the
library's artists not asked for as deadwax comes back; (L3) a song's row clicked just as their library id arrives opening
nothing; (L4) MusicBrainz's rows drawn against no word of the library's for a moment on a return. When to ask again is
Core's OwnedAgain (OwnedAgainTests); what only the Swift views decide is read here.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
VIEW = APP / "Artist" / "ArtistView.swift"
FIND = APP / "Models" / "ArtistFindModel.swift"
PARTS = APP / "Artist" / "ArtistFindParts.swift"
SEARCH = APP / "Models" / "SearchModel.swift"


def flat(path: Path) -> str:
    """A Swift file with its comments blanked, its spaces one each (no line read here holds a // in a string)."""
    return " ".join(re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8")).split())


def test_the_librarys_word_is_asked_for_again_by_the_pages_own_task():
    view = flat(VIEW)
    # looked at again as each ask ends while none is in hand; the task goes with the page, its person and the reach
    assert ('.task(id: "\\(taskKey)|\\(reachability.online)|\\(search.ownedIndex == nil ? search.ownedAnswers : -1)") { '
            "guard let wait = ownedAgain.wait(online: reachability.online, known: search.ownedIndex != nil, "
            "out: search.askingOwned) else { return } "
            "try? await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000) "
            "guard !Task.isCancelled, !search.askingOwned else { return } "
            "ownedAgain.asked() search.refreshOwned() }") in view
    assert view.count("ownedAgain.asked()") == 1


def test_each_asking_of_the_pages_own_begins_the_count_afresh():
    view = flat(VIEW)
    # dropped under one already out (SearchModel.askOwned lets one out at a time), read before it is asked
    assert ("private func askOwned() { ownedAgain = OwnedAgain(dropped: search.askingOwned) search.refreshOwned() }") in view
    # as the page opens, a pull (the Mac's Refresh), and deadwax back or Try Again
    assert view.count(" askOwned() ") - view.count("func askOwned() ") == 3
    assert view.count("ownedAgain = OwnedAgain(") == 2    # the page's own state, and there
    search = flat(SEARCH)
    assert "@ObservationIgnored private(set) var askingOwned = false" in search
    # every other caller's refreshOwned as it was
    assert ("func refreshOwned() { guard reachability.online, server.client != nil else { return } askOwned() }") in search


def test_their_rows_wait_for_it_again_from_the_return():
    view = flat(VIEW)
    assert (".task(id: ownedWaits) { guard !ownedWaited else { return } "
            "try? await Task.sleep(nanoseconds: UInt64(SearchPacing.ownedWaitMs) * 1_000_000) "
            "if !Task.isCancelled { ownedWaited = true } }") in view
    # the wait begun again only there, with the count that runs its task - so it is always waited out
    assert view.count("ownedWaited = false") == 2 and view.count("ownedWaits += 1") == 1
    assert "ownedWaited = false ownedWaits += 1" in view


def test_the_librarys_artists_are_asked_for_on_a_return_by_their_own_rule():
    view = flat(VIEW)
    # only for one opened by their MusicBrainz id - your own artist's page looks nobody up - and never a plain ask
    assert ("if reachability.online, route.musicBrainz != nil { let (artists, writes) = (self.artists, keptStamp.writes) "
            "Task { await artists.askIfOld(writes: writes) } }") in view
    # Similar Artists asks by the same rule, so the two never go out at once - the second would throw the first's answer away
    assert view.count("artists.askIfOld(writes: writes)") == 2 and "artists.ask()" not in view


def test_a_song_row_asking_goes_on_while_the_search_is_the_same():
    find = flat(FIND)
    assert ("func see(_ context: Context) { guard context != self.context else { return } let before = self.context "
            "self.context = context pace(doorsStand: before.map { $0.mbid == context.mbid && $0.online && context.online } "
            "?? false) }") in find
    # a key typed, and the page shown again, pace as they did: only `see` lets the doors stand
    assert find.count("pace(doorsStand:") == 2 and find.count(" pace() ") == 2
    # and what stands them down otherwise is as it was: another tab, Now Playing over it, the page gone
    assert "func standDown() { doors.standDown() }" in find
    parts = flat(PARTS)
    assert ".onChange(of: navigation.tab) { (_: AppTab, _: AppTab) -> Void in find.standDown() }" in parts
    assert ("(_: Bool, shown: Bool) -> Void in if shown { find.standDown() } }") in parts
    assert ".onDisappear { find.standDown() }" in parts
