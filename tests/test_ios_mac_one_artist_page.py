"""
One artist page on the Mac (14 Dec) - notes/ios.md "One artist page on the Mac (14 Dec)";
~/Desktop/Code/deadwax-plans/mac-artist-page-start-note.md.

James: "what's going on with the artist pages on mac? sometimes it looks completely different and bad". The page for an
artist known only by MusicBrainz (`.mbArtist`) was the phone's MBArtistView in a readable column - and an artist he has
could land there too, from Info's Credits, Search, a Similar Artists tile or a pin with no Navidrome id. Step 1: on the
Mac `.mbArtist` looks the artist up in the library first (Core's ArtistOpen - its rules are ArtistOpenTests') and draws
their own page when it has them. What only the Swift views decide is read here: where `.mbArtist` goes on the Mac, the
wait, the decision kept for the visit, and the phone's page untouched.
"""

import hashlib
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
MAC = APP / "Mac"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
ARTIST = MAC / "Artist" / "MacArtist.swift"
ROUTES = APP / "Shared" / "Routes.swift"
#? The phone's page for an artist you don't have, and its model: no diff in this slice (the coordinator's ruling - the
#? phone's pages must not change). A later slice that changes either on purpose (the phone's own step 1) puts its new
#? hash here, saying why.
PHONES_OWN = {
    APP / "Search" / "MBArtistView.swift": "9ca4d25a826fcee4f9f71f4ca1d26d7a4f05ba2227d2180e658480607863fe90",
    APP / "Models" / "MBArtistModel.swift": "74e308a96af91afb4e36fea3614009a6912a0e1f46401aea78cda8d74e95bf17",
}


def code(path: Path) -> str:
    """A Swift file with its // and /// comments blanked (none of the lines read here holds a // in a string)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def block(text: str, opening: int) -> str:
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[opening + 1:index]
    raise AssertionError("unbalanced braces")


def member(text: str, opening: str) -> str:
    assert text.count(opening) == 1, f"{opening} is declared {text.count(opening)} times"
    start = text.index(opening)
    return block(text, text.index("{", start + len(opening) - 1))


def flat(text: str) -> str:
    return " ".join(text.split())


# ------------------------------------------------------------------------------------------------ step 1

def test_the_macs_mbartist_is_macartists_looked_up_first():
    page = flat(member(code(ARTIST), "@ViewBuilder static func page(for page: Page) -> some View {"))
    assert "case .mbArtist(let artist): MacArtistOpen(route: artist)" in page
    routes = flat(code(MAC / "Frame" / "MacRoutes.swift"))
    assert "case .mbArtist(let artist): MacArtist.page(for: .mbArtist(artist))" in routes
    assert "mbArtist" not in code(MAC / "Search" / "MacSearch.swift"), "Search's area no longer draws it"


def test_it_decides_by_cores_rule_over_the_librarys_artists_and_owned_index():
    opener = flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    assert ("ArtistOpen.page(artists.list, index: search.ownedIndex, mbid: route.mbid, name: route.name, "
            "online: reachability.online, waited: waited)") in opener
    rule = flat(member(code(CORE / "ArtistOpen.swift"), "public static func page("))
    assert "SearchAlbums.libraryArtist(artists ?? [], mbid: mbid, index: index, name: name)" in rule
    assert "guard (artists != nil && index != nil) || waited || !online else { return nil }" in rule


def test_their_own_page_when_the_library_has_them_and_nothing_while_it_waits():
    opener = flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    assert ("case .library(let artist)?: ArtistView(route: ArtistRoute(artist), desk: MacArtistPage.init(desk:)) "
            ".id(artist.id)") in opener
    assert "case nil: MacPage { EmptyView() } content: { Color.clear }" in opener


def test_the_wait_is_ownedwaitms_and_asks_what_it_waits_for():
    task = flat(member(code(ARTIST), ".task {"))
    assert "if reachability.online { Task { await artists.askIfOld(writes: writes) } }" in task
    assert "search.refreshOwned()" in task
    assert ("try? await Task.sleep(nanoseconds: UInt64(SearchPacing.ownedWaitMs) * 1_000_000) "
            "if !Task.isCancelled { waited = true }") in task


def test_decided_once_a_visit_and_again_each_time_it_is_shown():
    opener = flat(member(code(ARTIST), "struct MacArtistOpen: View {"))
    # read only while undecided: a list landing mid-visit never swaps the page under the pointer
    assert (".onChange(of: shown == nil ? now : nil, initial: true) { (_: ArtistOpen.Page?, now: ArtistOpen.Page?) "
            "-> Void in if shown == nil, let now { shown = now } }") in opener
    assert ".onAppear { if let now { shown = now } }" in opener
    assert opener.count("shown = ") == 2, "set by those two alone"


def test_the_phones_page_for_an_artist_you_dont_have_is_unchanged():
    for path, digest in PHONES_OWN.items():
        assert hashlib.sha256(path.read_bytes()).hexdigest() == digest, f"{path.name} changed"
    phone = flat(member(code(ROUTES), "func appRoutes() -> some View {"))
    assert "case .mbArtist(let artist): MBArtistView(route: artist).readableOnMac()" in phone
    # ArtistOpen is the Mac's alone for now (the phone's step 1 is a later slice)
    for path in APP.rglob("*.swift"):
        if "ArtistOpen." in code(path):
            assert path == ARTIST, path
