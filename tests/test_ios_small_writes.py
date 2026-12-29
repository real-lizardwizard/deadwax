"""
Small faults around a change (notes/ios.md "Small faults around a change (28 Dec)"): what the App's sources must hold that
Core's tests can't run.

  - A notice said while a sign-in stands over the app is drawn over it, once, and never takes VoiceOver's focus.
  - Pins' Edit whose Done was refused is open again with its order, its line and a way out - and which answer shows it was
    kept after all is Core's to say (PinEdit, PinsTests).
  - An album's Add or Remove that got no answer is looked for once before it is said to have failed; whether it was done is
    Core's to say (Whose.landed, ScreenWhoseTests).
"""

import inspect
import re

from src.routes import my_library
from tests.test_ios_needs_look import timeouts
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


def test_an_add_or_remove_with_no_answer_is_looked_for_once():
    model = app_code()["Models/AlbumModel.swift"]
    signature = "func change(_ action: AlbumMine.Action, client: DeadwaxClient?, library: LibraryModel, downloads: DownloadModel)"
    change = _flat(model)
    change = change[change.index(signature):]
    change = change[:change.index("private func taken(")]
    look = change[change.index("if RequestOverlays.unanswered(error) {"):]
    # the album and the bridge, each asked itself: through the page's own asks the button would turn as each came in
    assert look.startswith(
        "if RequestOverlays.unanswered(error) { KeptAlbumAnswers.shared.forget(route.id) "
        "async let found = client.albumAnswered(id: route.id) async let bridge = client.storeAlbum(navidromeID: route.id) "
        "let landed = Whose.landed(action, album: try? await found.album, store: try? await bridge) "
        "if landed == true { return taken(action, library: library, downloads: downloads) } "
        "if landed == nil { unheard = StoreWords.unanswered(action) } library.libraryChanged() } "
        "busy = false if APIFailure.isCancellation(error) { return } refused = error answered += 1")
    # one look, the button busy through it, and the downloads told of what is known alone: `taken`'s
    assert not re.search(r"\bwhile\b|\bfor\b|\brepeat\b|askAlbum|askStore|downloads\.", change)
    taken = _flat(body(model, "private func taken(_ action: AlbumMine.Action, library: LibraryModel, downloads: DownloadModel)"))
    assert "busy = false" in taken and "downloads.libraryChanged(album: route.id, removed: action == .remove)" in taken


def test_what_may_have_been_done_is_not_said_as_refused():
    """In the refusal's place, on both pages and read out, in the quiet words the store line has for it."""
    code = app_code()
    phone, mac = _flat(code["Album/MineBlock.swift"]), _flat(code["Mac/Album/MacAlbumPage.swift"])
    assert ("if let unheard { Text(unheard) .font(SheetLook.small) .foregroundStyle(DWPalette.t2) "
            ".multilineTextAlignment(.center) .fixedSize(horizontal: false, vertical: true) } "
            "else if let refused { ErrorNote(refused)") in phone
    assert ("if let unheard = model.unheard { Text(unheard) .font(Typeface.Look.text(.smallButton)) .foregroundStyle(DWPalette.t2) "
            ".fixedSize(horizontal: false, vertical: true) } else if let refused = model.refused { ErrorNote(refused)") in mac
    page = _flat(code["Album/AlbumView.swift"])
    assert "refused: model.refused, unheard: model.unheard," in page
    assert "Notice.announce(model.unheard ?? ErrorWords.of(refused, admin: server.access.seesDetail).said)" in page
    # gone wherever the refusal goes: another album or person, a refresh, the next press
    model = _flat(code["Models/AlbumModel.swift"])
    assert model.count("refused = nil unheard = nil") == 3 == model.count("refused = nil")


def test_a_remove_is_waited_for_as_long_as_an_add():
    """deadwax asks Navidrome three times for a Remove, where the transport's own 8 s was one slow answer long."""
    route = inspect.getsource(my_library.remove_from_my_library)
    assert route.count("await client.call(") == 3
    assert timeouts()["libraryRemove"] == timeouts()["libraryAdd"] == 60
    # the album's page is the one place that asks it
    asks = [name for name, code in app_code().items() if "removeFromLibrary(" in code]
    assert asks == ["Models/AlbumModel.swift"]
