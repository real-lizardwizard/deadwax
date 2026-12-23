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
