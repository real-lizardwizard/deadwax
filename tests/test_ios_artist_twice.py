"""
An artist's page never twice over itself (28 Dec) - notes/ios.md "An artist's page never twice over itself (28 Dec)";
~/Desktop/Code/deadwax-plans/artist-page-twice-trace.md and q5-q6-rulings.md, Q5.

Reached by Navidrome's id and asked for again by MusicBrainz's - a name in Info's Credits - or the other way about, an
artist's page was pushed over itself. Whether the two are one artist is Core's (ArtistOpenTests: `same`); read here is that
navigation asks it once, for every door, and that no door and no opener changed for it.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from tests.test_ios_mac_one_artist_page import APP, OPENER, REPO, ROUTES, code, flat, member  # noqa: E402

INFO = APP / "Info" / "InfoView.swift"


def test_navigation_asks_before_it_pushes():
    routes = code(ROUTES)
    opens = flat(member(routes, "func open(_ route: AppRoute, putBack: Bool = false) {"))
    assert opens.startswith("let route = followed(route) if !putBack, overItself(route, top: shownStack.last) { return } switch tab {")
    pin = flat(member(routes, "func macOpenPin(_ route: AppRoute) {"))
    # the tab a pin opens on is the Library, whichever is shown
    assert pin.endswith("tab = .library let there = library.last == route || overItself(route, top: library.last) "
                        "MacSidebar.put(route, there ? .stay : .open, on: &library, kept: kept(library))")
    assert routes.count("overItself(") == 3, "its own, and the two"


def test_only_an_artist_over_an_artist_is_asked_about():
    routes = code(ROUTES)
    assert flat(member(routes, "private func overItself(_ route: AppRoute, top: AppRoute?) -> Bool {")) == (
        "guard let top = top?.askedArtist, let asked = route.askedArtist else { return false } "
        "return sameArtist?(top, asked) ?? false")
    asked = flat(member(routes, "var askedArtist: ArtistOpen.Asked? {"))
    assert re.findall(r"case (\.\w+)|(default): return nil", asked) == [(".artist", ""), (".mbArtist", ""), ("", "default")]
    assert "@ObservationIgnored var sameArtist: (@MainActor (_ top: ArtistOpen.Asked, _ asked: ArtistOpen.Asked) -> Bool)?" in flat(routes)


def test_it_is_told_by_what_the_opener_decides_by():
    app = flat(code(APP / "DeadwaxApp.swift"))
    assert ("navigation.sameArtist = { [weak artists, weak search, weak navigation] (top: ArtistOpen.Asked, asked: ArtistOpen.Asked) -> Bool in "
            "ArtistOpen.same(top, asked, artists: artists?.list, index: search?.ownedIndex, "
            "kept: { (id: String) -> String? in artists?.keptArtist(id)?.musicBrainzId }, "
            "drew: { (mbid: String) -> String? in navigation?.artistsDrawn[mbid] }) }") in app
    assert app.count("sameArtist") == 1
    assert "ArtistOpen.page(artists.list, index: search.ownedIndex, mbid: route.mbid, name: route.name," in flat(code(OPENER))


def test_the_opener_says_what_it_drew_where_it_decides():
    """Q5-6: beside `shown` both times and nowhere in the body, into a store nothing watches, gone with the person."""
    opener, routes = code(OPENER), code(ROUTES)
    assert flat(opener).count("shown = now navigation.artistDrawn(now, for: route.mbid)") == opener.count("artistDrawn(") == 2
    assert "@ObservationIgnored private(set) var artistsDrawn: [String: String] = [:]" in routes
    assert flat(member(routes, "func artistDrawn(_ page: ArtistOpen.Page, for mbid: String) {")) == (
        "if case .library(let artist) = page { artistsDrawn[mbid] = artist.id } else { artistsDrawn[mbid] = nil }")
    assert "artistsDrawn = [:]" in member(routes, "func reset() {")
    readers = [path for path in sorted((REPO / "ios" / "App").rglob("*.swift")) if "artistsDrawn" in code(path)]
    assert readers == [APP / "DeadwaxApp.swift", ROUTES], readers


def test_forward_alone_puts_a_page_back_without_asking():
    """Q5-7: every other caller of `open` answers a press."""
    everything = {path.name: code(path) for path in sorted((REPO / "ios" / "App").rglob("*.swift"))}
    assert {name: text.count("putBack: true") for name, text in everything.items() if "putBack: true" in text} == {"MacKeyStores.swift": 1}


def test_no_door_tells_navigation_anything():
    """Ruling Q5-1: Info's two guards as they were, and no door asks or is told."""
    info = flat(code(INFO))
    assert "if case .artist(let shown)? = navigation.shownStack.last, shown.id == id { return }" in info
    assert "if case .mbArtist(let shown)? = navigation.shownStack.last, shown.mbid == mbid { return }" in info
    for path in sorted((REPO / "ios" / "App").rglob("*.swift")):
        if path not in (ROUTES, APP / "DeadwaxApp.swift"):
            assert "sameArtist" not in code(path), path.name
