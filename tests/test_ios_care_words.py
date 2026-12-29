"""
What is said, and asked with, around a change that may have gone through (notes/ios.md "Said while it may still be going
(28 Dec)"): what the App's sources must hold that Core's tests can't run.

  - The Mac's Edit album, kept across a sign-in over it, asks with the new session once the same person is signed in again.
  - A Rescan, an Add for them or a Dismiss with no answer is drawn as maybe finished where its failure would be, not only
    read out; until when is Core's to say (CareRuns.rescanMaybe, Held.Flow.mayHaveFinished).
  - What Move albums says of a second Move sent while the first may still be running is what deadwax does.
"""

import inspect
import re

from src.artist_refile import execute_artist_refile
from src.routes import library as library_route
from tests import test_artist_refile as refile
from tests.test_ios_contract import swift_function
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


def test_the_amber_line_says_looking_again_only_while_a_read_is_out():
    # (Q23) one view draws it everywhere, handed whether a read is out - and nothing else draws the sentence itself
    code = app_code()
    view = _flat(body(code["Edit/EditAlbumSheet.swift"], "struct MayHaveFinished: View"))
    assert "if reading { ProgressView() } Text(reading ? EditWords.mayHaveFinished : EditWords.mayHave)" in view
    drawn = {name: re.findall(r"MayHaveFinished\((.*?)\)", text) for name, text in code.items()}
    assert sum(len(each) for each in drawn.values()) == 14
    assert all(re.match(r"reading: \S*(reading|loading)", how) for each in drawn.values() for how in each)
    assert not [name for name, text in code.items() if "Text(EditWords.mayHaveFinished)" in text]
    # nor keeps it as a write's own words, to be drawn after the look is over: a cover's alone was (29 Dec). The one left
    # is a row's It's Fine as It Is, said in a notice as its look begins (MacFolderList)
    assert [name for name, text in code.items() if "?? EditWords.mayHaveFinished" in text] == ["Edit/LibraryScanModel.swift"]
    assert "if let said = end.said { player.say(said) }" in _flat(code["Mac/Edit/MacFolderList.swift"])
    assert ("if retag.flow.mayHaveFinished { MayHaveFinished(reading: model.scan.reading)" in
            _flat(code["Edit/ReleasePage.swift"]))


def test_deadwaxs_502_for_a_cover_or_cd_art_is_said_before_anything_is_written():
    """BulkTargets.step takes one with deadwax's words as an answer: nothing was saved."""
    for route, writes, answers in ((library_route._save_cover_alone, "save_cover_art,", 1),
                                   (library_route.fetch_disc_art, "save_disc_art,", 2)):
        source = inspect.getsource(route)
        assert source.count("status_code=502") == answers and source.rindex("status_code=502") < source.index(writes)


def test_an_album_the_first_move_got_to_is_left_alone_by_a_second(tmp_path):
    """"any it has moved by then are left alone" (hadNotFinished): the second Move's plan is worked out while the first is
    still moving, and carried out after it - deadwax holds each album's lock for the whole of a Move."""
    words = swift_function("ArtistManageFlow.swift", "hadNotFinished")
    assert words.count("any it has moved by then are left alone.") == 2
    apply = inspect.getsource(library_route.artist_refile_apply)
    assert apply.index("await _refile_plan(") < apply.index("songs_lock(path)") < apply.index("execute_artist_refile, plan")
    for name in ("Donda (2021)", "Graduation (2007)"):
        refile.album(tmp_path, "Kanye West", name, "Kanye West")
    first, second = refile.plan_for(tmp_path), refile.plan_for(tmp_path)
    assert len(execute_artist_refile(first, str(tmp_path))["moved"]) == 2

    def files():
        return {path: (path.stat().st_mtime_ns, path.read_bytes()) for path in tmp_path.rglob("*") if path.is_file()}
    before = files()
    again = execute_artist_refile(second, str(tmp_path))
    assert not again["moved"] and not again["pictures_moved"] and not again["removed_folders"] and files() == before
    assert {one["reason"] for one in again["failed"]} == {"the folder changed since the preview"} and len(again["failed"]) == 2
    # ...and a plan worked out once an album has gone doesn't name it
    refile.album(tmp_path, "Kanye West", "Yeezus (2013)", "Kanye West")
    assert [move["album"] for move in refile.plan_for(tmp_path)["moves"]] == ["Yeezus (2013)"]
