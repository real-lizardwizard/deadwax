"""
What is said, and asked with, around a change that may have gone through (notes/ios.md "Said while it may still be going
(28 Dec)"): what the App's sources must hold that Core's tests can't run.

  - The Mac's Edit album, kept across a sign-in over it, asks with the new session once the same person is signed in again.
  - A Rescan, an Add for them or a Dismiss with no answer is drawn as maybe finished where its failure would be, not only
    read out; until when is Core's to say (CareRuns.rescanMaybe, Held.Flow.mayHaveFinished).
"""

import inspect
import re

from src.routes import library as library_route
from tests.test_ios_tv import _flat, app_code, body


def test_the_mac_editors_are_handed_the_new_session_and_never_another_persons():
    code = app_code()
    model = code["Edit/EditAlbumModel.swift"]
    # everything the editor asks with: its own client, and the two it hands one to as it makes them
    assert _flat(body(model, "func signedInAgain(_ client: DeadwaxClient?)")).endswith(
        "{ guard samePerson else { return } self.client = client retag?.client = client tags?.client = client "
        # what the sign-in most often comes for: a preview refused, and Save off until one answers
        "if retag?.previewError != nil { retag?.edited() } if tags?.previewError != nil { tags?.changed() } }")
    made = re.findall(r"(\w+)\(album: \w+, online: online, admin: admin, client: client\)", model)
    assert set(made) == {"RetagModel", "TagsModel"}
    # the two pages that keep an editor while the sign-in stands over them, told as the session moves
    for page, editor in (("Mac/Edit/MacEditWindow.swift", "model"), ("Mac/Manage/MacNeedsALook.swift", "editor")):
        assert (".onChange(of: server.client?.session) { (_: String?, _: String?) -> Void in "
                f"{editor}?.signedInAgain(server.client) }}") in _flat(code[page]), page
    # a session is compared, never drawn or logged
    keepers = [name for name, text in code.items() if "EditAlbumModel(request:" in text]
    assert sorted(keepers) == ["Edit/EditAlbumSheet.swift", "Mac/Edit/MacEditWindow.swift", "Mac/Manage/MacNeedsALook.swift"]


def test_a_rescan_with_no_answer_is_drawn_as_maybe_and_never_as_a_failed_read():
    code = app_code()
    rescan = _flat(body(code["Edit/LibraryScanModel.swift"], "func rescan("))
    assert "failed = how == .refused ? (error, admin) : nil reads.ended(ticket, .failed) return how" in rescan
    # drawn where the failure is, on both devices: its own look not over yet, so no Try again of its own
    line = "if care.runs.rescanMaybe { MayHaveFinished(reading: care.scan.reading).font(Typeface.%s.text(.small)) } "
    phone, mac = _flat(code["Manage/LibraryCareScreen.swift"]), _flat(code["Mac/Manage/MacLibraryCarePage.swift"])
    assert line % "Phone" + "if care.failure != nil, care.scan.loaded {" in phone
    assert line % "Mac" + "if let failure = care.failure, care.scan.loaded {" in mac


def test_a_held_albums_write_with_no_answer_is_drawn_as_maybe():
    code = app_code()
    phone, mac = _flat(code["Manage/HeldByNobodyScreen.swift"]), _flat(code["Mac/Manage/MacLibraryCarePage.swift"])
    assert ("if model.flow.mayHaveFinished { MayHaveFinished(reading: model.reading).font(Typeface.Phone.text(.small)) "
            ".padding(.top, CareLook.noteAbove) } if let words = model.refused ?? model.problem {") in phone
    assert ("if model.flow.mayHaveFinished { MayHaveFinished(reading: model.reading).font(Typeface.Mac.text(.small)) } "
            "if model.answer != nil, let words = model.refused ?? model.problem {") in mac
    # read out once, as before, and drawn by the very same end
    act = _flat(body(code["Manage/HeldByNobodyScreen.swift"], "func act("))
    assert ("flow.ended(maybe: said == EditWords.mayHaveFinished) if let said { "
            "AccessibilityNotification.Announcement(said).post() } await read()") in act


def test_deadwaxs_502_for_a_cover_or_cd_art_is_said_before_anything_is_written():
    """BulkTargets.step takes one with deadwax's words as an answer: nothing was saved."""
    for route, writes, answers in ((library_route._save_cover_alone, "save_cover_art,", 1),
                                   (library_route.fetch_disc_art, "save_disc_art,", 2)):
        source = inspect.getsource(route)
        assert source.count("status_code=502") == answers and source.rindex("status_code=502") < source.index(writes)
