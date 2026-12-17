"""
(notes/ios.md "The Mac's playlist Edit, as drawn") A playlist's Edit on the Mac as its board draws it
(MacPlaylistEdit.dc.html): Picture beside Playlist at every width, the songs as a table, Delete Playlist… at the foot,
Cancel / Edit Playlist / Done in the page's toolbar, and the drop on the picture P3b owed. Held from the source:

  - the drop and its line are the Mac's alone, P3a's way, and nothing is pasted;
  - the two columns are the Mac's alone, side by side at every width (App Design, 11 Dec: the stack is gone) - Picture
    350 and only while a picture is offered at all, Playlist the rest and dimmed while busy - and only the songs scroll;
  - the phone's picture box keeps its own gap, heading and padding where the Mac's group's differ;
  - the phone's form is as it was, its Cancel and Delete moved word for word into the functions both devices draw;
  - one Cancel, one Delete and one Done action: the Mac's form draws PlaylistView's, never its own;
  - the table: the phone's (-) and reorder, VoiceOver's actions, no system delete, rows at View > Row Size;
  - (App Design's 7) an untouched description is never sent: Done sends a description only when it differs, trimmed,
    from Edit's start, and only the field's binding writes it; the name is clamped to its own bound, as the phone's.
"""

import hashlib
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def code(path: Path) -> str:
    """A Swift file with its // comments blanked, whitespace folded (no line read here holds a // in a string)."""
    return " ".join(re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8")).split())


EDIT = code(APP / "Mac" / "Album" / "MacPlaylistEdit.swift")
PAGE = code(APP / "Mac" / "Album" / "MacPlaylistPage.swift")
VIEW = code(APP / "Playlists" / "PlaylistView.swift")
BOX = code(APP / "Playlists" / "PlaylistPictureBox.swift")
PLATFORM = code(APP / "Shared" / "Platform.swift")


def body(text: str, opening: str) -> str:
    """What the one member opening with `opening` holds, from its first `{` to its partner."""
    assert text.count(opening) == 1, f"{opening}: {text.count(opening)}"
    start = text.index("{", text.index(opening) + len(opening) - 1)
    depth = 0
    for at in range(start, len(text)):
        depth += {"{": 1, "}": -1}.get(text[at], 0)
        if depth == 0:
            return text[start + 1:at].strip()
    raise AssertionError("unbalanced")


def test_the_drop_is_the_macs_alone_and_nothing_is_pasted():
    # P3a's drop on the box's cover, with an edge alone - the Mac's group's
    assert ("if edge != nil { cover .pictureDrop(over: $over) { (data: Data) -> Bool in "
            "model.choose(failed: OwnPicture.Words.unreadable) { data } } } else { cover }") in BOX
    assert "private var lit: Bool { over && model.canChoose }" in BOX
    # the edge on both of the cover's faces, lit while a picture would be taken
    assert BOX.count(".overlay { if let edge { DWCorners.coverShape.strokeBorder(lit ? DWPalette.acc : edge, "
                     "lineWidth: 1) } }") == 2
    assert "PlaylistPictureBox(model: model, photos: form.photos, files: form.files, edge: MacPalette.coverEdge)" in EDIT
    # the phone's box: no edge, so no drop
    assert "PlaylistPictureBox(model: model, photos: $photos, files: $files) .id(Place.picture)" in VIEW
    assert VIEW.count("PlaylistPictureBox(") == 1
    # and the phone's half of the drop is nothing
    assert "func pictureDrop(over: Binding<Bool>, _ dropped: @escaping (Data) -> Bool) -> some View { self }" in PLATFORM
    for text in (BOX, EDIT):
        assert not re.search(r"(?i)paste", text), "nothing is pasted"


def test_the_line_is_the_boards():
    core = (CORE / "PlaylistPicture.swift").read_text(encoding="utf-8")
    assert 'public static let dropNone = "Or drop a picture on it. With none, it shows its albums\' covers."' in core
    assert 'public static let none = "With none, it shows its albums\' covers."' in core
    assert "\u2019" not in core[core.index("static let none"):core.index("static let dropNone") + 120]
    assert "line(edge == nil ? PlaylistPicture.Words.none : PlaylistPicture.Words.dropNone)" in BOX


def test_the_two_columns_are_the_macs_and_side_by_side_always():
    # the form is App/Mac's, named only by the Mac's playlist page, with Edit open
    named = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
             if "MacPlaylistEdit(" in code(path) and path.name != "MacPlaylistEdit.swift"]
    assert named == ["Mac/Album/MacPlaylistPage.swift"], named
    assert ("var body: some View { if let form = desk.form { MacPlaylistEdit(model: desk.model, form: form) } "
            "else { page } }") in PAGE
    assert ("} else if let desk, Platform.mac { desk(PlaylistDesk(editing: model, form: editDesk(proxy))) } else { "
            "page(proxy, online: online, songs: songs, editing: editing, can: can, playable: playable) }") in VIEW
    numbers = dict(re.findall(r"static let (\w+): CGFloat = (\d+)", EDIT))
    assert {name: int(numbers[name]) for name in ("side", "gap", "picture")} == {"side": 16, "gap": 14, "picture": 350}
    top = body(EDIT, "private var top: some View {")
    # (App Design, 11 Dec) side by side at every width: never a stack, Picture's 350 never flexing
    for gone in ("VStack", "AnyLayout", "ViewThatFits", "stacked", "maxWidth", "minWidth", "?"):
        assert gone not in top, gone
    assert not re.search(r"static let (least|stacksBelow)\b", EDIT)
    for gone in ("AnyLayout", "ViewThatFits", "GeometryReader"):
        assert gone not in EDIT, gone
    # (App Design's 8, and its word of 11 Dec) the Picture group only while a picture is offered at all - none with
    # logins off or break-glass; an older deadwax or Navidrome gets the group, with the box's own words
    assert ("if model.picture != nil { MacGroupBox(legend: PlaylistPicture.Words.heading, ground: DWPalette.bg) { "
            "PlaylistPictureBox(model: model, photos: form.photos, files: form.files, edge: MacPalette.coverEdge) } "
            ".frame(width: Drawn.picture) }") in top
    assert EDIT.count("MacGroupBox(legend: PlaylistPicture.Words.heading") == 1
    # Playlist, after Picture, dimmed while a write is under way
    assert top.endswith("} MacGroupBox(legend: PlaylistWords.playlistGroup, ground: DWPalette.bg) { fields } "
                        ".disabled(model.busy) }")
    # one HStack, top-aligned, the board's 14 between
    assert top.startswith("HStack(alignment: .top, spacing: Drawn.gap) { if model.picture != nil {")
    # only the songs scroll: the List is the form's one scrolling view
    assert "ScrollView" not in EDIT
    # then the songs, taking the rest, then the foot
    page = body(EDIT, "var body: some View {")
    assert page.index("top .padding(.top, Drawn.top)") < page.index("MacGroupBox(legend: PlaylistWords.songsHeading") \
        < page.index(".frame(maxHeight: .infinity)") < page.index("form.delete")


def test_the_phones_picture_box_keeps_its_own():
    # the box's column: the phone's gap 8, its heading, its line flush - the Mac's group's 6, no heading (its legend
    # says Picture), the line 4 down
    assert "VStack(alignment: .leading, spacing: edge == nil ? 8 : 6) {" in BOX
    assert ("if edge == nil { Text(PlaylistPicture.Words.heading.titled) .foregroundStyle(DWPalette.t2) "
            ".accessibilityAddTraits(.isHeader) }") in BOX
    assert BOX.count("Text(PlaylistPicture.Words.heading.titled)") == 1
    assert ".padding(.top, edge == nil ? 0 : 4)" in BOX
    # and the box's own 6 above and below on the phone, none in the Mac's group
    assert ".padding(.vertical, edge == nil ? 6 : 0)" in BOX


#? the phone's Edit as this slice leaves it - editSections() changed from 866a8ac0 only by Delete's move into
#? deleteButton(PlaylistWords.deletePlaylist)
PHONE_DIGESTS = {
    "@ViewBuilder private func editSections() -> some View {": "d793faab88fbeb45",
    "private func editRow(_ row: PlaylistEditRow, index: Int, count: Int) -> some View {": "bb8de44f1e499187",
    "private struct QuietLine: View {": "9a9333af67be2089",
}


def test_the_phones_form_is_as_it_was():
    assert "Section { deleteButton(PlaylistWords.deletePlaylist) if let failure = model.deleteFailure {" in VIEW
    for opening, digest in PHONE_DIGESTS.items():
        assert hashlib.sha256(body(VIEW, opening).encode()).hexdigest()[:16] == digest, opening
    # the phone's bar: Cancel and Done, on the phone alone
    assert ("if model.editing { if desk == nil || !Platform.mac { ToolbarItem(placement: .cancellationAction) { "
            "cancelButton() } ToolbarItem(placement: .confirmationAction) { Button((model.saving ? PlaylistWords.saving "
            ": PlaylistWords.done).titled) { done(proxy) } .disabled(model.busy || model.needsName) "
            ".accessibilityFocused($focus, equals: .toggle) } } } else if desk == nil || !Platform.mac {") in VIEW


#? Cancel and Delete as they were at 866a8ac0 - the phone's ToolbarItem's Button and Edit's last Section's - word for word,
#? but (V4a) Escape's rule reading the visualizer, whose Done comes before the page's
OLD_CANCEL = ("Button(PlaylistWords.cancel.titled) { guard !model.busy else { return } if model.changed { asksDiscard = true "
              "} else { leaveEdit() } } .disabled(model.busy) .escapeCloses(MacFrame.escape(typing: "
              "TextEditing.shared.typing, visualizer: navigation.macVisualizer, selected: Platform.selectionLetsGo, "
              "panel: navigation.macPanel) == .page) "
              ".confirmationDialog(PlaylistWords.discardQuestion, isPresented: $asksDiscard, titleVisibility: .visible) "
              "{ Button(PlaylistWords.discard.titled, role: .destructive) { leaveEdit() } "
              "Button(PlaylistWords.keepEditing.titled, role: .cancel) { refocus(.toggle) } .returnCancels() }")
OLD_DELETE = ("Button(role: .destructive) { guard !model.busy else { return } asksDelete = true } label: { "
              "Text((model.deleting ? PlaylistWords.deleting : PlaylistWords.deletePlaylist).titled) } "
              ".disabled(model.busy) .accessibilityFocused($focus, equals: .delete) "
              ".confirmationDialog(PlaylistRules.deleteQuestion(deleteName), isPresented: $asksDelete, "
              "titleVisibility: .visible) { Button(PlaylistWords.deletePlaylist.titled, role: .destructive) { "
              "deletePlaylist() } Button(PlaylistWords.keepIt.titled, role: .cancel) { refocus(.delete) } "
              ".returnCancels() }")


def test_one_cancel_one_delete_one_done():
    assert body(VIEW, "private func cancelButton() -> some View {") == OLD_CANCEL
    # the resting words alone a parameter: the question's own button is Delete Playlist on both
    assert body(VIEW, "private func deleteButton(_ words: String) -> some View {") == OLD_DELETE.replace(
        "PlaylistWords.deleting : PlaylistWords.deletePlaylist).titled", "PlaylistWords.deleting : words).titled")
    assert ("PlaylistEditDesk(cancel: AnyView(cancelButton()), delete: AnyView(deleteButton("
            "PlaylistWords.deletePlaylistAsks)), done: { done(proxy) }, name: nameBinding, comment: commentBinding, "
            "shared: publicBinding, photos: $photos, files: $files, move: { (from: Int, to: Int) -> Void in "
            "move(from: from, to: to) }, remove: { (index: Int) -> Void in remove(at: index) }, focus: $focus)") in VIEW
    # the Mac's form draws them, and asks, Escapes, keeps the window or acts on nothing of its own
    assert "form.cancel .buttonStyle(DWButtonStyle())" in EDIT
    assert "form.delete .buttonStyle(DWButtonStyle(kind: .danger))" in EDIT
    for own in (".confirmationDialog(", ".escapeCloses(", ".returnCancels(", ".keepsWindowOpen(", ".alert("):
        assert own not in EDIT, own
    for call in ("done", "deletePlaylist", "leaveEdit", "beginEdit", "move", "remove"):
        assert not re.search(rf"(?<![\w.]){call}\(", EDIT), call
    # Done: the page's own, its rule the phone's
    assert ("Button { form.done() } label: { Text((model.saving ? PlaylistWords.saving : PlaylistWords.done).titled) "
            ".frame(minWidth: 72) } .buttonStyle(DWButtonStyle(kind: .pri)) .disabled(model.busy || model.needsName) "
            ".accessibilityFocused(form.focus, equals: .toggle)") in EDIT


def test_the_table():
    assert ("MacColumnHeader(columns: Self.columns, controls: [0, 5], key: nil, hideable: false, sort: nil, "
            "coverGrowth: nil, rowSize: rowSize, scrollsAtLeast: false,") in EDIT
    assert "let fit = head.fit(table)" in EDIT and "head.header(fit)" in EDIT
    # the header's columns laid over the table's own width: the one reading in the form, and the one write of it
    songs = body(EDIT, "private var songs: some View {")
    assert (".onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in Double(frame.size.width) } "
            "action: { (now: Double) -> Void in table = now } .padding(1)") in songs
    assert EDIT.count(".onGeometryChange(") == 1 and EDIT.count("table = ") == 1
    assert (".onMove { (source: IndexSet, destination: Int) -> Void in guard let from = source.first else { return } "
            "form.move(from, UpNextWords.movedTo(from: from, destination: destination)) }") in EDIT
    assert ".onDelete" not in EDIT
    line = body(EDIT, "private func line(_ row: PlaylistEditRow, index: Int, count: Int, song: Song?, fit: MacColumnFit) "
                      "-> some View {")
    assert ('Button { form.remove(index) } label: { Image(systemName: "minus.circle.fill") .symbolRenderingMode(.palette) '
            ".foregroundStyle(DWPalette.redText, DWPalette.redFace)") in line
    assert ".buttonStyle(.plain) .disabled(model.busy) .accessibilityHidden(true)" in line
    assert ".frame(height: CGFloat(rowSize.rowHeight))" in line
    assert ".moveDisabled(model.busy)" in line
    assert (".accessibilityElement(children: .ignore) .accessibilityLabel([row.title, row.artist].filter { !$0.isEmpty }"
            '.joined(separator: ", "))') in line
    for action in ("if index > 0 { Button(UpNextWords.moveUp(row.title)) { form.move(index, index - 1) } }",
                   "if index < count - 1 { Button(UpNextWords.moveDown(row.title)) { form.move(index, index + 1) } }",
                   "Button(UpNextWords.remove(row.title)) { form.remove(index) }"):
        assert action in line, action
    assert ".accessibilityFocused(form.focus, equals: .row(row.key))" in line


def test_an_untouched_description_is_never_sent():
    # (App Design's 7) Done sends a description only when it differs, trimmed, from the one Edit began with...
    changes = code(CORE / "PlaylistChanges.swift")
    assert "let comment = WebText.trim(now.comment)" in changes
    assert "let newComment: String? = comment != WebText.trim(start.comment) ? comment : nil" in changes
    # ...and the Mac's field writes it through the page's binding alone: its clamp only on a change, never on drawing
    assert "DWField(prompt: PlaylistWords.descriptionNone, text: form.comment)" in EDIT
    assert EDIT.count("model.edit?.comment =") == 1
    assert ("onChange(of: model.edit?.comment) { (was: String?, typed: String?) -> Void in guard let was, let typed else "
            "{ return } let kept = PlaylistEdit.typed(typed, was: was, max: PlaylistRules.commentMax) if kept != typed "
            "{ model.edit?.comment = kept } }") in EDIT
    # the name the same way, to its own bound - typed past it, the name keeps what it had
    assert 'DWField(prompt: "", text: form.name)' in EDIT
    assert EDIT.count("model.edit?.name =") == 1
    assert ("onChange(of: model.edit?.name) { (was: String?, typed: String?) -> Void in guard let was, let typed else "
            "{ return } let kept = PlaylistEdit.typed(typed, was: was, max: PlaylistRules.nameMax) if kept != typed "
            "{ model.edit?.name = kept } }") in EDIT
    assert ("private var commentBinding: Binding<String> { Binding(get: { model.edit?.comment ?? \"\" }, "
            "set: { (typed: String) -> Void in model.edit?.comment = typed }) }") in VIEW
