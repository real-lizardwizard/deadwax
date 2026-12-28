"""
Changes made while deadwax, or Navidrome behind it, can't take them (notes/ios.md "Changes that may have gone through, 28
Dec"): what the App's sources must hold that Core's tests can't run.

  - A play counted: whether it is kept is Core's one rule (PendingPlays.keeps(_:after:), DownloadPlanTests), and one
    answered is put in the store of its own listener or nowhere.
"""

import re

from tests.test_ios_tv import _flat, app_code, body


def test_whether_a_play_is_kept_is_cores_to_say_and_whose_it_is():
    code = app_code()["Models/PlayReporter.swift"]
    send = _flat(body(code, "private func send(_ report: PlayReport)"))
    # who is signed in as it goes, before anything is waited for
    assert send.index("let listener = server.person") < send.index("Task {")
    assert ("catch { guard PendingPlays.keeps(report, after: error) else { return } "
            "if (error as? APIFailure)?.answer != nil, listener != server.person { return } kept(report) }") in send
    # no status is named here, nor one kind of failure told from another
    assert not re.search(r"\b[45]\d\d\b|\.status\b|isCancellation|\.offline|\.timeout", code)
    # "now playing" is never kept, by the first door or the last
    assert "guard PendingPlays.keeps(report), case .played(let songID, let atMs) = report else { return }" in _flat(code)
