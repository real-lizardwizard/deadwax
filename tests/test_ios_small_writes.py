"""
Small faults around a change (notes/ios.md "Small faults around a change (28 Dec)"): what the App's sources must hold that
Core's tests can't run.

  - A notice said while a sign-in stands over the app is drawn over it, once, and never takes VoiceOver's focus.
  - Pins' Edit whose Done was refused is open again with its order, its line and a way out - and which answer shows it was
    kept after all is Core's to say (PinEdit, PinsTests).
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


def test_a_refused_order_of_pins_is_open_again_and_never_over_a_newer_edit():
    model = _flat(app_code()["Models/PinsModel.swift"])
    arrange = model[model.index("func arrange("):model.index("func unpin(")]
    # put away as it goes, back as it was sent - unless Edit was opened again; a new person's never (send's generation)
    assert ("guard self.edits[kind] == nil else { return } var back = edit back.refused(over: (self.book.word ?? [])"
            ".filter { (pin: Pin) -> Bool in pin.kind == kind }.map(\\.key)) self.edits[kind] = back }") in arrange
    assert arrange.index("self.problems[kind] = ErrorWords.notice(") < arrange.index("guard self.edits[kind] == nil")
    send = model[model.index("private func send("):]
    assert ("catch { guard under == self.generation else { return } self.book.settle(id) "
            "if !APIFailure.isCancellation(error) { refused(error) } }") in send
    # an order alone comes back: the sidebar's Unpin and a toggle say so in the notice, as before
    assert model.count(".refused(over:") == 1 and model.count(".held()") == 1


def test_not_saved_stands_with_the_edit_it_is_about():
    model = _flat(app_code()["Models/PinsModel.swift"])
    let = _flat(body(app_code()["Models/PinsModel.swift"], "private func letProblemsGo()"))
    assert "edits[one.key]?.unkept == true" in let
    # a read that lands and any other change go by that rule; Done again, Cancel and a new person end it
    assert model.count("letProblemsGo()") == 3
    assert model.count("problems = [:]") == 1 and "problems = [:]" in model[model.index("func reset()"):model.index("func diskKey(")]
    assert _flat(body(app_code()["Models/PinsModel.swift"], "func cancelEdit(_ kind: PinKind)")).count("= nil") == 2


def test_cancel_is_beside_done_only_while_a_done_was_not_kept():
    part = _flat(app_code()["Library/LibraryPinned.swift"])
    cancel = "if edit?.unkept == true { Button(PinWords.cancel.titled) { pins.cancelEdit(kind) }"
    assert part.count("pins.cancelEdit(") == 1 and part.count("PinWords.cancel") == 1
    # at its left, drawn as it is
    assert part.index(cancel) < part.index("Button((editing ? PinWords.done : PinWords.edit).titled)")
    look = ".font(Typeface.footnote.weight(.medium)) .foregroundStyle(DWPalette.acc) .buttonStyle(.plain)"
    assert part.count(look) == 2
    # each page's own line, by its kind
    assert "if let problem = pins.problems[kind] {" in part
