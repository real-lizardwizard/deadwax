"""
The Mac's queue without Edit (U3b, 3 Dec - notes/ios.md "The Mac's queue without Edit (U3b)"; App Design's answers 8
and 9 and its pins in deadwax-plans/u3-build.md): the dock's Queue works as the Mac's other lists do.

  - No Edit or Done in the dock's header. A click selects one row (no multi-select) and gives the queue the keyboard,
    in the lists' own selection colours; a double-click or Return plays it - the calls the phone's taps make, in the
    click, nothing awaited - and a double-click plays once. ↑ ↓ Home End move the selection (MacTable's rules).
  - Delete, or a right-click's one item, Remove, takes a song to come out at once - no question - through
    `player.remove(key:)`, the selection going to the next song to come after it (by key, past any removal the queue
    still holds). What moves or comes out is exactly what Edit allowed: the song playing, History's and the older
    songs' rows stay fixed, with no Remove in any form. (After review, App Design's ruling of 3 Dec) Delete only with
    the pointer over the queue's list - its own onHover, nothing window-wide; the right-click's Remove and VoiceOver's
    aren't Delete and don't ask.
  - A song to come drags to move (`onMove`, outside Edit on the Mac alone), no handle drawn.
  - The queue's keys only while it has the keyboard, through Platform's helpers; Escape is the panel's own key.
  - VoiceOver keeps Move up, Move down and Remove as each song to come's actions; offline, a song not on this Mac
    reads as dimmed with them still offered.
  - The phone's queue exactly as it was: Edit, its (-), its tap (its phone-only parts by digest in
    test_ios_dock_look.py).

Read from the source, as every test of the app's look is: nothing here builds or runs the app. Which rows a key, a
Delete or a Remove reaches, and where the selection goes after, are Core's - DeadwaxKit's MacQueueTests. Whether
Catalyst's List answers a pointer's drag outside Edit is James's check (docs/ios.md), not something a test here can see.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
QUEUE = "UpNext/UpNextScreen.swift"
PANELS = "Player/MacPanels.swift"
PLATFORM = "Shared/Platform.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_mac_queue_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


dock = _load("test_ios_dock_look")
reach = _load("test_ios_mac_reach")
member = dock.member
block = dock.block


def code(name: str) -> str:
    """Swift as code: its comments blanked, its literals kept."""
    return dock.code((APP / name).read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def queue_body() -> str:
    queue = code(QUEUE)
    page = re.search(r"\bvar body: some View \{", queue)
    return flat(block(queue, page.end() - 1))


# ----------------------------------------------------------------------------- no Edit on the Mac

def test_the_macs_queue_has_no_edit_and_the_phones_keeps_it():
    queue = code(QUEUE)
    top = flat(member(queue, "private func macTop"))
    assert "UpNextWords.edit" not in top and "UpNextWords.done" not in top and "editing" not in top
    assert "private func macTop(_ view: UpNextView, earlier: Bool, proxy: ScrollViewProxy)" in queue
    #? Edit is turned on in one place, the phone's top - its button as R3b drew it (digest-pinned in
    #? test_ios_dock_look.py)
    assert queue.count("editing = true") == 1 and "editing = true" in member(queue, "private func phoneTop")
    phone_top = flat(member(queue, "private func phoneTop"))
    assert "UpNextWords.done" in phone_top and "UpNextWords.edit" in phone_top
    #? every row to come on the Mac is macRow's; the phone's in Edit editRow's, out of it playRow's - as before
    rows = flat(member(queue, "private func rows"))
    assert ("if !phone { macRow(row, index: index, rows: rows, artistAlone: artistAlone) } else if editing { "
            "editRow(row, index: index, rows: rows, artistAlone: artistAlone) } else { "
            "playRow(row, next: next(index), artistAlone: artistAlone) }") in rows
    #? History's and the older songs' rows: the phone's as they were, the Mac's its own
    body = queue_body()
    assert "Group { if phone { pastRow(row) } else { macPastRow(row) } }" in body
    assert "Group { if phone { historyRow(row) } else { macHistoryRow(row) } }" in body
    #? the Edit row the phone's alone: no Mac branch left in it
    edit = flat(member(queue, "private func editRow"))
    assert edit.count("if phone {") == 1 and "} else {" not in edit and "macWords" not in edit
    #? so the Mac's list is never in Edit: the environment's editMode follows `editing`, set only by the phone's top
    assert ".environment(\\.editMode, .constant(editing ? .active : .inactive))" in body


# ----------------------------------------------------------------------------- a click selects, a double-click plays

def test_a_click_selects_and_a_double_click_plays_once():
    queue = code(QUEUE)
    acts = flat(member(queue, "private func macActs"))
    #? MacColumnList's two gestures: the click selects; the double-click, its first click that same select, opens -
    #? MacTable.clicked's rule (count 1 select, 2 open), so a double-click is one play, never two
    assert ".onTapGesture { click(MacQueue.clicked(me, count: 1), play: play) }" in acts
    assert ".simultaneousGesture(TapGesture(count: 2).onEnded { click(MacQueue.clicked(me, count: 2), play: play) })" in acts
    assert acts.count("click(") == 2 and "onTapGesture(count:" not in queue
    #? (after review) the whole of it, as `click` is: a Button (or a NavigationLink, a tap of its own) around the label
    #? would make a single click play - the row is its label, one element, and its two gestures, nothing else
    assert acts == ("label .modifier(UpNextDownload(songID: songID, part: .look)) .accessibilityElement(children: .ignore) "
                    ".accessibilityLabel(said) .accessibilityAddTraits(picked == me ? [.isButton, .isSelected] : "
                    ".isButton) .modifier(UpNextDownload(songID: songID, part: .words)) .accessibilityAction { play() } "
                    ".disabled(!playable(songID)) .onTapGesture { click(MacQueue.clicked(me, count: 1), play: play) } "
                    ".simultaneousGesture(TapGesture(count: 2).onEnded { click(MacQueue.clicked(me, count: 2), play: "
                    "play) })"), acts
    click = flat(member(queue, "private func click"))
    assert click == ("keys = true switch click { case .select(let row): picked = row case .open(let row): picked = row "
                     "play() }"), click
    #? one row at a time: the selection is one optional row, never a set
    assert "@State private var picked: MacQueue.Row?" in queue
    assert "Set<MacQueue.Row>" not in queue and "List(selection:" not in queue
    #? every row of the Mac's queue - to come, History's, the older songs' - is a macActs row; the song playing's isn't -
    #? (U7a) its cover's click laid over it from outside (macCover, test_ios_cover_full_size.py)
    for row, said, play in (("private func macRow", "UpNextWords.playNow(title)", "playToCome(row)"),
                            ("private func macHistoryRow", "UpNextWords.playAgain(row.track.title)", "playAgain(row)"),
                            ("private func macPastRow", "UpNextWords.playAgain(row.track.title)", "playPast(row)")):
        drawn = flat(member(queue, row))
        assert drawn.startswith("macCover(macActs(") or "return macCover(macActs(" in drawn, row
        assert f"said: {said}" in drawn and f"{{ {play} }}" in drawn, row
    assert "macActs" not in member(queue, "private func macPlaying")


def test_every_play_is_the_phones_own_call_made_in_the_click():
    queue = code(QUEUE)
    #? a song to come: playRow's jump; History's: historyRow's; an older song's: pastRow's roll-back
    assert ("guard playable(row.track.id) else { return } let next = Self.next(after: row.key, in: player.upNext) "
            "if player.jump(to: row.key) { focusAtCard = next.map { .row($0.key) } ?? noRow }") == flat(
        member(queue, "private func playToCome"))
    assert flat(member(queue, "private func playAgain")) == (
        "guard playable(row.track.id) else { return } guard player.jump(to: row.key) else { return } rolledTo(row.track)")
    assert flat(member(queue, "private func playPast")) == (
        "guard playable(row.track.id) else { return } let handed = PlayHistory.brought(history.plays, queue: player.queue, "
        "key: row.key, setting: player.normalization) guard player.rollBack(handed.rows, floor: handed.floor) else { "
        "return } rolledTo(row.track)")
    #? nothing awaited before any of them: the click, the key and the action call straight through
    for name in ("private func macActs", "private func click", "private func playToCome", "private func playAgain",
                 "private func playPast", "private func pressed", "private func play(", "private func deleted",
                 "private func macRemove", "private func removeItem", "private func macRow"):
        text = member(queue, name.rstrip("("))
        for awaited in ("await", "Task", "async", "DispatchQueue"):
            assert awaited not in text, (name, awaited)
    #? offline, a song not on this Mac doesn't play - the dim's own rule
    assert flat(member(queue, "private func playable")) == "reachability.online || downloads.state(songID).isHere"
    dim = flat(member(queue, "private struct UpNextDownload: ViewModifier".replace("private ", "")))
    assert "let notHere = !reachability.online && !state.isHere" in dim
    #? VoiceOver's default action plays it too
    assert ".accessibilityAction { play() }" in flat(member(queue, "private func macActs"))


# ----------------------------------------------------------------------------- the keys

def test_return_plays_and_the_arrows_move_the_selection():
    pressed = flat(member(code(QUEUE), "private func pressed"))
    assert ("case .open: guard let row = MacQueue.returned(picked, in: order) else { return .ignored } "
            "play(row, past: past) return .handled") in pressed
    assert "guard let now = MacQueue.moved(picked, move, in: order, card: card) else { return .ignored } picked = now" in pressed
    #? the selection brought into view, by the row's own id in the List
    assert "case .entry(let key): proxy.scrollTo(key) case .past(let key): proxy.scrollTo(key)" in pressed
    play = flat(member(code(QUEUE), "private func play("))
    for call in ("playPast(older)", "playAgain(played)", "playToCome(toCome)"):
        assert call in play, call
    body = queue_body()
    assert "let order = MacQueue.rows(past: past.map(\\.key), view) let card = MacQueue.card(past: past.map(\\.key), view)" in body


def test_the_keys_are_heard_only_while_the_queue_has_the_keyboard():
    queue = code(QUEUE)
    keys = flat(member(queue, "private struct MacQueueKeys: ViewModifier".replace("private ", "")))
    assert ("if phone { content } else { content .focusable() .focused(focused) .focusEffectDisabled() "
            ".listKeys(press) .deleteKey(delete) .onHover { (inside: Bool) -> Void in over.wrappedValue = inside } }") in keys
    body = queue_body()
    assert (".modifier(MacQueueKeys(phone: phone, focused: $keys, over: $pointerOver, press: { (key: ListKey) -> "
            "KeyPress.Result in "
            "pressed(key, order: order, card: card, past: past, proxy: proxy) }, delete: deleted))") in body
    #? a click gives the queue the keyboard; nothing else does
    assert queue.count("keys = true") == 1 and "keys = true" in member(queue, "private func click")
    #? no key of its own: none but Platform's helpers, never Space, never a shortcut
    bare = reach.bare((APP / QUEUE).read_text(encoding="utf-8"))
    for own in (r"\bonKeyPress\b", r"\bkeyboardShortcut\b", r"\.space\b", r"\bKeyEquivalent\b"):
        assert not re.search(own, bare), own
    #? Platform's Delete: the Mac's alone, the two Delete keys with no modifier held (⌘⌫ isn't the queue's)
    mac, phone = reach.halves()
    #? (V4a's review) through EnabledKeys: ignored while the Queue is disabled - a kept tab under another (DockLayer), the
    #? page under the visualizer (tests/test_ios_visualizer_button.py)
    assert re.search(r"func deleteKey\(_ press: @escaping \(\) -> KeyPress\.Result\) -> some View \{\s*"
                     r"modifier\(EnabledKeys\(keys: \[\.delete, \.deleteForward\]\) \{ \(key: KeyPress\) -> KeyPress\.Result in\s*"
                     r"guard key\.modifiers\.intersection\(\[\.command, \.shift, \.option, \.control\]\)\.isEmpty else "
                     r"\{ return \.ignored \}\s*return press\(\)\s*\}\)\s*\}", mac)
    assert re.search(r"func deleteKey\(_ press: @escaping \(\) -> KeyPress\.Result\) -> some View \{\s*self\s*\}", phone)


# ----------------------------------------------------------------------------- Delete and Remove

def test_delete_and_remove_take_out_a_song_to_come_at_once():
    queue = code(QUEUE)
    deleted = flat(member(queue, "private func deleted"))
    #? with nothing selected, or a row Edit left fixed, nothing (Core's MacQueue.removing: the songs to come alone)
    assert deleted.startswith("let view = player.upNext guard let key = MacQueue.removing(picked, in: view, "
                              "pointerOver: pointerOver) else { return .ignored }"), deleted
    assert "macRemove(view.added[at], at: at, in: view.added)" in deleted and "macRemove(list[at], at: at, in: list)" in deleted
    #? both through Edit's own removal - player.remove(key:), said and focused as it was - and no question asked
    remove = flat(member(queue, "private func macRemove"))
    assert remove == ("let before = MacQueue.toCome(player.upNext) let selected = picked == .entry(row.key) "
                      "remove(row, at: index, in: rows) takenOut.insert(row.key) guard selected else { return } picked "
                      "= MacQueue.afterRemoving(row.key, before: before, now: MacQueue.toCome(player.upNext), takenOut: "
                      "takenOut) .map(MacQueue.Row.entry)"), remove
    assert "player.remove(key: row.key)" in flat(member(queue, "private func remove"))
    for asks in (".confirmationDialog(", ".alert(", "role: .destructive"):
        assert asks not in queue, asks
    #? the right-click: Remove, its one item, on a song to come alone - never a disabled one
    item = flat(member(queue, "private func removeItem"))
    assert item == ("Button(UpNextWords.removeItem.titled, systemImage: UpNextWords.removeSymbol) { "
                    "macRemove(row, at: index, in: rows) }"), item
    assert queue.count(".macContextMenu") == 1
    assert ".macContextMenu { removeItem(row, at: index, in: rows) }" in flat(member(queue, "private func macRow"))
    #? (after review) the rows Edit left fixed - History's, the older songs', the song playing's - offer no Remove in
    #? any form: no right-click, no VoiceOver action (Remove, or any action of their own), no removal called, no swipe;
    #? macActs, every row's, adds only VoiceOver's play. Read from their members and from where the body draws them
    body = queue_body()
    drawn = body[body.index("ForEach(Array(past.enumerated())"):body.index("if view.repeatOne")]
    assert "macPastRow(row)" in drawn and "macHistoryRow(row)" in drawn and "macPlaying(playing)" in drawn
    removals = ("macContextMenu", "contextMenu", "removeItem", "macRemove", "remove(row, at", "player.remove",
                "UpNextWords.remove", "accessibilityActions", "accessibilityAction(named", "swipeActions", "onDelete")
    for name, text in (("private func macHistoryRow", member(queue, "private func macHistoryRow")),
                       ("private func macPastRow", member(queue, "private func macPastRow")),
                       ("private func macPlaying", member(queue, "private func macPlaying")),
                       ("private func macActs", member(queue, "private func macActs")),
                       ("the body's rows above the songs to come", drawn)):
        for removal in removals:
            assert removal not in text, (name, removal)
    assert flat(member(queue, "private func macActs")).count("accessibilityAction") == 1
    assert ".disabled(" not in item
    words = (CORE / "UpNextView.swift").read_text(encoding="utf-8")
    assert 'public static let removeItem = "Remove"' in words
    assert 'public static let removeSymbol = "minus.circle"' in words


def test_the_selection_follows_the_rows():
    body = queue_body()
    #? kept while its row is drawn, else none - never another row in its place (MacTable.kept)
    assert (".onChange(of: order) { _, now in takenOut = [] let kept = MacQueue.kept(picked, in: now) if kept != picked "
            "{ picked = kept } }") in body
    #? (after review) the songs taken out since the rows last changed: added by every removal of the Mac's, forgotten
    #? when the rows change - so a removal the queue holds for the next song is passed by (Core's afterRemoving, by key)
    queue = code(QUEUE)
    assert "@State private var takenOut: Set<Int> = []" in queue
    assert queue.count("takenOut.insert(") == 1 and "takenOut.insert(row.key)" in member(queue, "private func macRemove")
    assert queue.count("takenOut = ") == 1
    #? the lists' rules reached through Core's MacQueue (the very same - DeadwaxKit's MacQueueTests): UpNextScreen is both
    #? devices' file, and names no MacTable (test_ios_mac_reach.py's zones)
    assert "MacTable" not in reach.bare((APP / QUEUE).read_text(encoding="utf-8"))
    core = flat((CORE / "MacQueue.swift").read_text(encoding="utf-8"))
    for rule in ("public typealias Key = MacTable.Key", "public typealias Click = MacTable.Click<Row>",
                 "{ MacTable.clicked(row, count: count) }", "{ MacTable.kept(selected, in: rows) }",
                 "{ MacTable.returned(selected, in: rows) }"):
        assert rule in core, rule
    #? the song playing's row is never among the rows a selection reaches (Core's MacQueue.rows leaves it out)
    rows = flat((CORE / "MacQueue.swift").read_text(encoding="utf-8"))
    assert "public static func rows(past: [String], _ view: UpNextView) -> [Row] {" in rows


# ----------------------------------------------------------------------------- the drag

def test_a_song_to_come_drags_on_the_mac_with_no_handle():
    queue = code(QUEUE)
    mover = flat(member(queue, "private func mover"))
    #? the phone's in Edit alone, as before; the Mac's always - it has no Edit
    assert mover.startswith("guard editing || !phone else { return nil }"), mover
    rows = flat(member(queue, "private func rows"))
    assert rows.endswith(".onMove(perform: mover(rows, from: drawn.lowerBound))"), rows[-80:]
    #? History and the older songs never move: the one onMove is the rows to come's (and Edit hid them)
    assert queue.count(".onMove(") == 1
    #? no handle of its own drawn on the Mac's rows
    for name in ("private func macRow", "private func macActs", "private func macWords"):
        text = member(queue, name)
        assert "line.3.horizontal" not in text and "line.horizontal.3" not in text and "moveDisabled" not in text, name


# ----------------------------------------------------------------------------- VoiceOver

def test_voiceover_keeps_move_up_move_down_and_remove():
    row = flat(member(code(QUEUE), "private func macRow"))
    assert ("if index > 0 { Button(UpNextWords.moveUp(title)) { move(row, in: rows, to: index - 1) } } "
            "if index < rows.count - 1 { Button(UpNextWords.moveDown(title)) { move(row, in: rows, to: index + 1) } } "
            "Button(UpNextWords.remove(title)) { macRemove(row, at: index, in: rows) }") in row
    acts = flat(member(code(QUEUE), "private func macActs"))
    #? one element: its words, its download state, selected when it is
    assert (".accessibilityElement(children: .ignore) .accessibilityLabel(said) "
            ".accessibilityAddTraits(picked == me ? [.isButton, .isSelected] : .isButton) "
            ".modifier(UpNextDownload(songID: songID, part: .words))") in acts
    #? no Done on the Mac to fall back to: Shuffle, where Clear sends it
    assert flat(member(code(QUEUE), "private var noRow")) == "phone ? .done : .shuffle"
    for name in ("private func remove", "private func rolledTo"):
        assert "?? noRow" in member(code(QUEUE), name) and "?? .done" not in member(code(QUEUE), name), name


# ----------------------------------------------------------------------------- the look

def test_the_selected_row_is_in_the_lists_own_colours():
    row = flat(member(code(PANELS), "struct DockQueueRow<Mark: View>: View"))
    assert ("background { if selected { Rectangle() .fill(DWPalette.selbg) .overlay(Rectangle().strokeBorder("
            "DWPalette.selbd, lineWidth: 1)) } }") in row
    assert "var selected = false" in row
    #? MacColumnList's `.row.on`, the same three tokens - (U4b) its edge the cursor's, `on`, and its fill and words the
    #? rows `filled`: the row selected, or with a page's own ticks (Tags) the rows ticked
    column = flat(code("Mac/Components/MacColumnList.swift"))
    assert ("Rectangle() .fill(DWPalette.selbg) .overlay { if on { Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1) } }"
            in column)
    assert "foregroundStyle(filled ? DWPalette.selt : DWPalette.head)" in column
    #? the Mac's new members drawn in the look's tokens only
    queue = code(QUEUE)
    drawn = "".join(member(queue, name) for name in (
        "private func macRow", "private func macHistoryRow", "private func macPastRow", "private func macActs",
        "private func removeItem", "struct MacQueueKeys: ViewModifier"))
    assert dock.old_look(drawn) == []


# ----------------------------------------------------------------------------- after review: Delete and the pointer

def test_delete_takes_a_song_out_only_with_the_pointer_over_the_queue():
    #? App Design's ruling of 3 Dec: Delete removes the selected row only while the pointer is over the queue - an
    #? onHover on the queue's own list in the panel's Queue tab, nothing window-wide; anywhere else Delete does nothing
    queue = code(QUEUE)
    assert "@State private var pointerOver = false" in queue
    keys = flat(member(queue, "private struct MacQueueKeys: ViewModifier".replace("private ", "")))
    assert ".onHover { (inside: Bool) -> Void in over.wrappedValue = inside }" in keys
    #? the one hover in the file, the Mac's alone (the phone's branch is `content`), on the List the keys are on
    assert queue.count(".onHover") == 1 and keys.count("if phone { content } else {") == 1
    assert "over: $pointerOver" in queue_body() and queue.count("$pointerOver") == 1
    #? nothing else sets it, and Delete alone asks it - through Core's rule, which refuses a removal with the pointer
    #? away (MacQueueTests' deleteTakesNothingOutWithThePointerAwayFromTheQueue)
    assert "pointerOver = " not in queue.replace("@State private var pointerOver = false", "")
    assert re.findall(r"\bpointerOver\b", queue).count("pointerOver") == 4, re.findall(r"\bpointerOver\b", queue)
    assert "MacQueue.removing(picked, in: view, pointerOver: pointerOver)" in flat(member(queue, "private func deleted"))
    core = flat((CORE / "MacQueue.swift").read_text(encoding="utf-8"))
    assert ("public static func removing(_ selected: Row?, in view: UpNextView, pointerOver: Bool) -> Int? { guard "
            "pointerOver else { return nil }") in core
    #? unguarded: the right-click's Remove and VoiceOver's (macRemove), and the keys that take nothing out
    for name in ("private func macRemove", "private func removeItem", "private func macRow", "private func pressed",
                 "private func play("):
        assert "pointerOver" not in member(queue, name.rstrip("(")), name


# ----------------------------------------------------------------------------- after review: VoiceOver offline

def test_a_song_not_on_this_mac_reads_as_dimmed_offline_with_move_and_remove_still_offered():
    queue = code(QUEUE)
    acts = flat(member(queue, "private func macActs"))
    #? the element disabled - read as dimmed, as the row's button (UpNextDownload's `.row`) was before U3b - by the dim's
    #? own rule; its default action inside it, so it no longer offers a play that does nothing
    element = acts.index(".accessibilityElement(children: .ignore)")
    default = acts.index(".accessibilityAction { play() }")
    disabled = acts.index(".disabled(!playable(songID))")
    assert element < default < disabled, acts
    #? the clicks outside it, so a dimmed row is still selected
    assert disabled < acts.index(".onTapGesture {") < acts.index(".simultaneousGesture(")
    #? a song to come's Move up, Move down and Remove are macRow's, added outside macActs - never under its `.disabled`
    row = flat(member(queue, "private func macRow"))
    assert row.index("return macCover(macActs(") < row.index(".accessibilityActions {"), row
    assert ".disabled(" not in row
    #? the one `.disabled` of the Mac's rows, and the dim's rule the same as the plays'
    mac = "".join(member(queue, name) for name in ("private func macRow", "private func macHistoryRow",
                                                    "private func macPastRow", "private func macActs"))
    assert mac.count(".disabled(") == 1
    assert flat(member(queue, "private func playable")) == "reachability.online || downloads.state(songID).isHere"
    dim = flat(member(queue, "struct UpNextDownload: ViewModifier"))
    assert "case .row: content .opacity(notHere ? Palette.off : 1) .disabled(notHere)" in dim
