"""
The artist page hears of an album filed (1 Jan) - notes/ios.md "The artist page hears of an album filed (1 Jan)";
~/Desktop/Code/deadwax-plans/artist-new-album-start-note.md, App Design's LN-1 to LN-14.

James: "Fix it next" (L10): after a Get, Back on the artist's page the new album wasn't listed and its top songs said
"Not in your library" until a pull. When the artist is asked for again is Core's (ListFreshness.again, in Swift tests);
what only the app's models and the page decide is read here.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
VIEW = APP / "Artist" / "ArtistView.swift"
MODEL = APP / "Models" / "ArtistPageModel.swift"
REQUESTS = APP / "Models" / "RequestsModel.swift"
NOW = "Int64(Monotonic.seconds() * 1000)"


def flat(path: Path) -> str:
    """A Swift file with its comments blanked, its spaces one each (no line read here holds a // in a string)."""
    return " ".join(re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8")).split())


def test_a_filing_is_timed_as_it_is_counted():
    requests = flat(REQUESTS)
    # the time first: the count is what the page's task goes by, so the time is there when it looks
    assert f"if !filed.isEmpty {{ search.refreshOwned() filedAt = {NOW} self.filed += 1 }}" in requests
    assert "@ObservationIgnored private(set) var filedAt: Int64?" in requests
    # a new person's page is set against none of the person's before
    reset = requests[requests.index("func reset() {"):requests.index("func join(")]
    assert "filedAt = nil" in reset and requests.count("filedAt = ") == 2


def test_the_model_says_when_it_last_asked_for_the_artist():
    model = flat(MODEL)
    assert "@ObservationIgnored private(set) var askedAt: Int64?" in model
    # every ask of theirs, as it goes out - whoever made it: the page opening, a pull, a move, this
    assert f"artistAsks += 1 askedAt = {NOW} let asked = artistAsks do {{ let found = try await client.artist(id: route.id)" in model
    assert model.count("client.artist(id:") == 1 and model.count("askedAt = ") == 2
    start = model.index("if key != self.key {")
    assert "askedAt = nil" in model[start:model.index("if answer == nil, let kept", start)]
    # an answer in hand is drawn until the new one lands, and through its failure (LN-5)
    assert "if again { fresh = false }" in model and "if answer == nil || gone {" in model


def test_the_page_asks_again_for_an_album_filed_and_for_nothing_else():
    view = flat(VIEW)
    assert "@Environment(RequestsModel.self) private var requests" in view
    task = ('.task(id: "\\(taskKey)|\\(reachability.online)|\\(requests.filed)") { '
            "for _ in 0..<2 where reachability.online { "
            "guard let wait = ListFreshness.again(filedAt: requests.filedAt, askedAt: model.askedAt, "
            f"now: {NOW}) else {{ return }} "
            "try? await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000) "
            "guard !Task.isCancelled else { return } "
            "await model.load(key: taskKey, client: server.client, online: reachability.online, artists: artists, "
            "again: true, kept: keptStamp) } } .task { await downloads.followProgress() }")
    assert task in view
    # the count, its time and the rule are read there alone
    assert view.count("requests.") == 2 and view.count("ListFreshness.again(") == 1


def test_every_page_the_app_draws_has_the_requests_model():
    # LN-9: a model missing from the environment is a crash no test would see. One root puts it there, and every sheet,
    # cover and popover is handed the app's models on the Mac (test_ios_mac.py holds the two lists equal)
    app = (APP / "DeadwaxApp.swift").read_text(encoding="utf-8")
    assert app.count("WindowGroup {") == 1 and ".environment(requests)" in app
    assert ".environment(m.requests)" in (APP / "Shared" / "Presenting.swift").read_text(encoding="utf-8")
