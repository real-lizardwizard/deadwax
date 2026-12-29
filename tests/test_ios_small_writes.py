"""
Small faults around a change (notes/ios.md "Small faults around a change (28 Dec)"): what the App's sources must hold that
Core's tests can't run.

  - A notice said while a sign-in stands over the app is drawn over it, once, and never takes VoiceOver's focus.
"""

from tests.test_ios_tv import _flat, app_code, body


def view(name: str) -> str:
    """One of the app's own views, on one line."""
    [code] = [code for code in app_code().values() if f"struct {name}: View" in code]
    return _flat(body(code, f"struct {name}: View"))


def test_a_notice_is_drawn_over_the_sign_in_and_takes_nothing_from_it():
    code = app_code()
    root = _flat(code["Root/RootView.swift"])
    # only over a sign-in that stands over the app, and last, so it is over it; the launch's own sign-in has none
    over = root[root.index("if server.launch == .ready, let over = server.signInOver {"):]
    over = over[:over.index(".animation(.default, value: server.signInOver)")]
    assert over.index(".accessibilityAddTraits(.isModal)") < over.index("NoticeOverSignIn() } }")
    assert root.count("NoticeOverSignIn()") == 1
    drawn = view("NoticeOverSignIn")
    assert "Notice(text: notice)" in drawn
    # never an element of VoiceOver's, so it can't be gone to; the words are read out by the one place that says them
    assert ".allowsHitTesting(false) .accessibilityHidden(true)" in drawn
    assert "announce" not in drawn and "announce" not in root
    player = _flat(code["Models/PlayerModel.swift"])
    say = player[player.index("func say(_ words: String) {"):][:300]
    assert say.count("Notice.announce(words)") == 1


def test_the_drawing_is_the_pages_own():
    """The same Notice, its room and its way in, as the phone's tabs and the Mac's pages draw it."""
    look = ("if let notice = player.notice { Notice(text: notice) .transition(.move(edge: .bottom).combined(with: .opacity)) "
            ".padding(.horizontal, 8) .padding(.bottom, 8) }")
    for name in ("NoticeOverSignIn", "NoticeInset", "MacNotice"):
        assert look in view(name), name
