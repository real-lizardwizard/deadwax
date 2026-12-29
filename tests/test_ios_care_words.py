"""
What is said, and asked with, around a change that may have gone through (notes/ios.md "Said while it may still be going
(28 Dec)"): what the App's sources must hold that Core's tests can't run.

  - The Mac's Edit album, kept across a sign-in over it, asks with the new session once the same person is signed in again.
"""

import re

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
