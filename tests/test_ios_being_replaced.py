"""
The 409 a writer gets while another copy's songs are taking an album's places (server 3.0.13, F4c's item 6), where the
apps show it: the tag editor's Apply, Delete, and an artist's Move albums. The server's half is each route's own test
(test_track_tags, test_delete, test_artist_refile); what the apps make of the answer is DeadwaxCore's
AlbumBeingReplacedTests, whose sentence is held to the server's here - and that each page draws it.
"""

import inspect
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import store_index  # noqa: E402
from src.routes import library as library_route  # noqa: E402
from tests.test_ios_contract import CORE  # noqa: E402
from tests.test_ios_requests_look import bare, flat, source  # noqa: E402

SWIFT = (CORE.parent.parent / "Tests" / "DeadwaxCoreTests" / "AlbumBeingReplacedTests.swift").read_text(encoding="utf-8")


def test_the_swift_tests_say_the_servers_own_sentence():
    assert f'static let sentence = "{store_index.BEING_REPLACED}"' in SWIFT
    assert f'"detail": "{store_index.BEING_REPLACED}"' in SWIFT


def test_the_three_the_apps_write_through_refuse_with_it():
    # and no other route the apps call: a fourth would need its page looked at too
    text = inspect.getsource(library_route)
    asked = [match.start() for match in re.finditer(r"(?<!def )_unless_being_replaced\(", text)]
    routes = [re.findall(r'@router\.\w+\("([^"]+)"', text[:at])[-1] for at in asked]
    assert sorted(routes) == ["/artist/refile/apply", "/delete", "/tags/apply"]


def test_every_page_draws_a_refusal():
    for name in ("Edit/TagsPages.swift", "Mac/Edit/MacTagsTab.swift"):
        assert "if let error = tags.applyError { ErrorNote(text: error) }" in flat(bare(source(name))), name
    assert "applyError: tags.applyError" in flat(bare(source("Mac/Edit/MacEditFooter.swift")))
    for name in ("Edit/DeletePage.swift", "Mac/Edit/MacDeleteTab.swift"):
        assert "if let failure = delete.failure { ErrorNote(text: failure) }" in flat(bare(source(name))), name
    move = flat(bare(source("Artist/ArtistMoveSheet.swift")))
    assert re.search(r"ForEach\(Array\(outcome\.failures\.enumerated\(\)\), id: \\\.offset\) \{ "
                     r"\(_: Int, failure: String\) in HoldoutLine\(failure, tone: DWPalette\.amberText\) \}", move)


def test_an_editor_left_open_under_sources_is_the_case_it_is_for():
    """(App Design's ruling 3, 23 Dec) Find Another Copy pressed in an editor leaves it open, its typed work kept: so its
    own Apply and Delete can meet the replace that was asked for from it. Nothing in the button's file closes an editor,
    and the pages in it that write to the songs are the two above, on both devices - on the album the button was for."""
    button = bare(source("Get/FindAnother.swift"))
    for closes in ("dismiss", "albumEdit =", "macEdit =", "closeEdit", "discard"):
        assert closes not in button, closes
    for name, host, pages in (("Edit/EditAlbumSheet.swift", "Edit/EditAlbumSheet.swift", ("TagsListView(", "DeletePage(")),
                              ("Mac/Edit/MacReleaseTab.swift", "Mac/Edit/MacEditWindow.swift", ())):
        assert "FindAnotherButton(album: album" in bare(source(name)), name
        assert ".modifier(FindAnotherHost(about: model" in bare(source(host)).replace("editor?", "model?"), host
        for page in pages:
            assert page in bare(source(name)), page
    mac = bare(source("Mac/Edit/MacAlbumEditor.swift"))
    for page in ("MacTagsTab(", "MacDeleteTab(", "MacReleaseTab("):
        assert page in mac, page
