"""
Needs a look in the redesign's look (slice R12 - notes/ios.md "The redesign, slice R12: Needs a look"; the drawings
NeedsALook.dc.html and iNeedsALook.dc.html): on the Mac one page, the queue at its left and R10's and R11's editor at
its right (MacNeedsALook - the very MacAlbumEditor, never a second editor); on the phone the page flat - the large
title, Marked fine · N, the facets as a strip with their counts, a card per album - and queue mode's bar above Edit
album's foot.

The app's Swift read as text, as the other look tests read it:

- Stepping (‹, Skip ›, Apply moving on, a row picked, a facet chosen, It's fine) never loses typed work without
  "Discard changes?" first - on the Mac's page and in the phone's sheet - each part pinned.
- The strip's count and the badge count the same albums: All's is NeedsLook.summaryTotal's on both devices (Core's
  NeedsLookPageTests holds the rule itself).
- It's fine marks this album's issues alone; Apply moves on only once a release was applied and an album follows.
- The phone is flat (R1c): nothing here draws a face; no field is drawn (the typing rule has nothing new to hold).
- Tokens only in what this slice drew; "Queue", never "Up Next".

Core's NeedsLook (the web's rules, from care-vectors.json) is NeedsLookTests'; what the redesign adds beside it,
NeedsLookPage, is NeedsLookPageTests'.
"""

import importlib.util
import math
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO))
from src import audio_check, metadata_health  # noqa: E402
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_needs_look_look_{name}",
                                                  Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")
phone_look = _load("test_ios_phone_look")
fonts = _load("ios_fonts")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return reader.views(text)[1]


def kept(text: str) -> str:
    """The source with its comments blanked, its literals kept."""
    return reader.views(text)[0]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def body(code: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    at = code.index(start)
    opened = code.index("{", at)
    return code[at:reader.closing(code, opened) + 1]


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def core(name: str) -> str:
    return (CORE / name).read_text(encoding="utf-8")


SCREEN = "Manage/NeedsLookScreen.swift"
MODEL = "Manage/NeedsLookModel.swift"
MAC = "Mac/Manage/MacNeedsALook.swift"
SHEET = "Edit/EditAlbumSheet.swift"
RELEASE = "Edit/ReleasePage.swift"
WINDOW = "Mac/Edit/MacEditWindow.swift"
EDITOR = "Mac/Edit/MacAlbumEditor.swift"
HEADER = "Mac/Edit/MacEditHeader.swift"
FOOTER = "Mac/Edit/MacEditFooter.swift"
TAB = "Mac/Edit/MacReleaseTab.swift"
ROUTES = "Shared/Routes.swift"
EDIT_MODEL = "Edit/EditAlbumModel.swift"
MANAGE = "Mac/Manage/MacManage.swift"
SLICE_FILES = [SCREEN, MODEL, MAC, SHEET, RELEASE, WINDOW, EDITOR, HEADER, FOOTER, TAB]


# ----------------------------------------------------------------------------- the phone: flat

def test_the_phones_page_is_flat_and_drawn_as_iNeedsALook():
    assert {SCREEN} == phone_look.R12_PAGES and phone_look.R12_PAGES <= phone_look.SLICES
    screen = bare(source(SCREEN))
    # no grouped list, no grey row, none of the old palette or type: the large title, as drawn
    for grey in ("List {", "Section {", "listRowBackground(", ".insetGrouped", "Typeface.footnote", "Typeface.body",
                 "Typeface.subheadline", ".navigationBarTitleDisplayMode(.inline)", "Menu {"):
        assert grey not in screen, grey
    assert not re.search(r"(?<!DW)Palette\.", screen)
    # nothing on the phone's path draws a face, an edge or a rule of its own: PhoneCard's hairline is the card's
    assert phone_look.drawn(phone_look.phone_path(screen)) == []
    planted = bare("NeedsLookCard(row: row, chips: chips).background(DWPalette.panel)")
    assert phone_look.drawn(phone_look.phone_path(planted)) == ["background: DWPalette.panel"]
    page = flat(screen)
    # the page's one scroll: the notes, the ladder, the strip, the status line, the cards, what takes one off
    assert "ScrollView { LazyVStack(alignment: .leading, spacing: 0) { notes(page)" in page
    lazy = flat(body(screen, "@ViewBuilder private func list("))
    for before, after in (("strip status", "card(row,"), ("card(row,", "Text(NeedsLookPage.leaves)")):
        assert lazy.index(before) < lazy.index(after), (before, after)
    # a ZStack, not a Group: the page's shows and hides on one view as the branches swap (R13's rule)
    assert "ZStack { if !page.allowed {" in page and "Group { if !page.allowed" not in page
    # Marked fine · N at the top's right: its count the facet's, on while it shows, All again when pressed then
    fine = flat(body(screen, "private func markedFine("))
    assert "model.choose(facet: NeedsLookPage.markedFineTapped(model.pressed))" in fine
    assert "Text(NeedsLookPage.markedFineWords(fine.count).titled) .fontWeight(on ? .semibold : .regular)" in fine
    assert ".accessibilityAddTraits(on ? .isSelected : [])" in fine
    assert ("if page.allowed, model.state == .list, let fine = NeedsLookPage.markedFine(model.chips) { "
            "ToolbarItem(placement: .topBarTrailing) { markedFine(fine) } }") in page


def test_the_phones_card_is_drawn_as_iNeedsALook():
    screen = bare(source(SCREEN))
    card = flat(body(screen, "struct NeedsLookCard: View {"))
    # a PhoneCard: the cover at 48, the album, its artist and edition, the folder in the readout face, the chevron
    #? (F4c) `ruled` false where Find Another Copy follows it, over the hairline (PhoneCardFoot)
    assert card.index("PhoneCard(ruled: ruled) {") < card.index("FolderCover(") < card.index("PhoneChevron()")
    assert ".frame(width: NeedsLookLook.cover, height: NeedsLookLook.cover) .clipShape(Corners.artShape)" in card
    assert "Text(album.path) .font(Typeface.Phone.mono(.extraSmall)) .foregroundStyle(DWPalette.t3) .lineLimit(1)" in card
    assert card.count(".lineLimit(lines)") == 2 and "let lines = typeSize.isAccessibilitySize ? nil : 1" in card
    # its chips under them, wrapping - each its tone's flat chip; at the accessibility sizes each a line of its words
    assert "NeedsLookChipRows(spacing: NeedsLookLook.chipGap) {" in card
    assert "DWChip(words: chip.words, tone: chip.kind.tone)" in card
    assert ("Text(chip.words) .font(Typeface.Look.text(.chip).weight(.medium)) .foregroundStyle(chip.kind.colour) "
            ".fixedSize(horizontal: false, vertical: true)") in card
    assert card.index("if typeSize.isAccessibilitySize {") < card.index("Text(chip.words)") < card.index(
        "NeedsLookChipRows(")
    # faded once a session has said what became of it
    assert ".opacity(row.mark == nil ? 1 : DWPalette.off)" in card
    # the sizes as drawn: 48, 12, 10, 5
    sizes = flat(body(screen, "enum NeedsLookLook {"))
    for size in ("cover: CGFloat = 48", "coverGap: CGFloat = 12", "cardGap: CGFloat = 10", "chipGap: CGFloat = 5"):
        assert size in sizes, size
    # a card is one element to VoiceOver: its album, byline, chips - and Open on the one open - then (F3b) the audio
    # check's sentences, last (App Design's ruling D)
    tap = flat(body(screen, "private func card("))
    assert "let evidence = NeedsLookPage.evidence(row)" in tap
    assert ("NeedsLookCard(row: row, chips: chips, evidence: evidence, ruled: !another) .accessibilityElement(children: .ignore) "
            ".accessibilityLabel(NeedsLookWords.row(row, chips: chips.map(\\.words), current: current, "
            "evidence: evidence)) .accessibilityAddTraits(.isButton)") in tap
    assert ".disabled(!reachability.online || model.ending != nil)" in tap


def test_a_chips_tone_is_dwchips_own_colour():
    # the accessibility sizes draw a chip as its words, in the colour DWChip gives that tone's words - read from both
    screen = bare(source(SCREEN))
    tones = dict(re.findall(r"case (\.[\w, .]+): return (\.\w+)", flat(body(screen, "var tone: DWChip.Tone {"))))
    colours = dict(re.findall(r"case (\.[\w, .]+): return (DWPalette\.\w+)", flat(body(screen, "var colour: Color {"))))
    chip = bare(source("Look/DWChip.swift"))
    text = dict(re.findall(r"case (\.\w+): return (DWPalette\.\w+)", flat(body(chip, "private var text"))))
    assert len(text) == 5, text
    assert tones == {".issue": ".caution", ".new": ".marked", ".fixed": ".good", ".markedFine, .deleted": ".plain"}
    for kind, tone in tones.items():
        assert colours[kind] == text[tone], (kind, tone)


def test_the_strip_and_the_badge_count_the_same_albums():
    # the strip: every facet drawn but Marked fine (its button's), each "All 3" - All's count summaryTotal's
    screen = flat(bare(source(SCREEN)))
    assert "let chips = NeedsLookPage.strip(model.chips) return PhoneStrip(options: chips.map(\\.id)" in screen
    assert "NeedsLook.chip(chips, pressed: id).map(NeedsLookWords.facet)" in screen
    assert "shown: Binding(get: { model.pressed }, set: { (id: String?) -> Void in model.choose(facet: id) })" in screen
    model = flat(bare(source(MODEL)))
    assert "var liveChips: [NeedsLook.Facet] { NeedsLook.facets(scan.albums, issueTypes) }" in model
    # All's count and summaryTotal: the albums the queue lists, one rule (MetadataQueue.queueAlbums with no facet)
    core = kept((CORE / "NeedsLook.swift").read_text(encoding="utf-8"))
    facets = flat(body(core, "public static func facets("))
    assert facets.count("let waiting = MetadataQueue.queueAlbums(albums, nil)") == 1
    assert 'return [Facet(id: nil, label: "All", count: waiting.count)]' in facets
    assert ("public static func summaryTotal(_ albums: [ScanAlbum]) -> Int { MetadataQueue.queueAlbums(albums, nil).count }"
            in flat(core))
    page = flat(bare((CORE / "NeedsLookPage.swift").read_text(encoding="utf-8")))
    # the Mac's status bar: the same count, from the scan as it is
    assert "[EditAlbumPage.Words.needALook(NeedsLook.summaryTotal(albums))]" in page
    mac = flat(bare(source(MAC)))
    assert "MacStatusItems.Items(leading: NeedsLookPage.status(model.scan.albums), trailing: trailing)" in mac
    # Settings' row and the Mac's sidebar: the one count model, asked from the server's summary of the same rule
    assert "public static func needingALook(_ albums: [ScanAlbum]) -> Int { NeedsLook.summaryTotal(albums) }" in flat(
        bare((CORE / "EditAlbumPage.swift").read_text(encoding="utf-8")))


# ----------------------------------------------------------------------------- the phone's sheet: the bar over the foot

def test_the_sheets_queue_bar_is_above_the_foot():
    sheet = bare(source(SHEET))
    whole = flat(sheet)
    # the system's bottom toolbar gone with the grey: the bar is drawn in the foot's own layer
    assert "bottomBar" not in sheet and "queueBar(" not in sheet
    assert ("let queue = request.queue?.nav.map { (nav: NeedsLook.Nav) -> EditQueueBar in EditQueueBar(nav: nav, "
            "model: model) { (delta: Int) -> Void in take(delta, model: model) } } "
            "EditAlbumRoot(model: model, path: $path, queue: queue, asking: askingDiscard)") in whole
    bar = flat(body(sheet, "struct EditQueueBar: View {"))
    # ‹, "2 of 9" in the readout face, Skip › - flat accent words, each step's gate read here
    assert bar.count(".buttonStyle(DWButtonStyle())") == 2 and "kind:" not in bar
    assert ".accessibilityLabel(NeedsLookWords.previous) .disabled(!nav.back || !model.canStep)" in bar
    assert ".disabled(!nav.on || !model.canStep)" in bar
    assert "Text(nav.place) .font(Typeface.Phone.mono(.small)) .foregroundStyle(DWPalette.t2)" in bar
    assert ".lookHeight(DWLook.here.target)" in bar
    assert ("if let bar { VStack(spacing: 0) { bar HStack(spacing: CGFloat(PhoneLook.footGap)) { actions() } "
            ".lookHeight(PhoneLook.foot) } } else { actions() }") in bar
    root = flat(body(sheet, "struct EditAlbumRoot: View {"))
    # over each tab's foot; the foot alone where a tab has none, and with no album drawn (deleted, being found)
    assert ("page.phoneFoot { EditQueueBar.above(queue) { ReleaseFoot(model: model, retag: retag, queue: queue) } }"
            in root)
    assert "page.phoneFoot { EditQueueBar.above(queue) { TagsFoot(model: model, tags: tags, path: $path) } }" in root
    assert "page.phoneFoot { EditQueueBar.above(queue) { DeleteButton(model: model, album: album)" in root
    assert "case .artwork, .lyrics: barred(page)" in root
    assert root.count("barred(") == 5
    assert "if let queue { page.phoneFoot { queue } } else { page }" in root
    # the sheet's drawn nothing with a face for it
    assert phone_look.drawn(phone_look.phone_path(body(sheet, "struct EditQueueBar: View {"))) == []


def test_stepping_in_the_sheet_never_loses_typed_work():
    sheet = bare(source(SHEET))
    take = flat(body(sheet, "private func take(_ delta: Int, model: EditAlbumModel) {"))
    assert ("guard let queue = request.queue, model.canStep else { return } if model.holdsWork { pendingStep = delta "
            "askingDiscard = true return } queue.go(by: delta, gate: model.stepGate)") in take
    # ‹ and Skip › and Release's Next album are each this `take` - the bar's closure
    bar = flat(body(sheet, "struct EditQueueBar: View {"))
    assert bar.count("take(-1)") == 1 and bar.count("take(1)") == 1
    foot = flat(body(bare(source(RELEASE)), "struct ReleaseFoot: View {"))
    assert ("if let queue, NeedsLookPage.movesOn(queue.nav, applied: retag.applied != nil) { Button { queue.take(1) }"
            in foot)
    assert ".accessibilityLabel(NeedsLookWords.nextAlbumSpoken) .disabled(!model.canStep) } else {" in foot
    # Discard's step: through the gate as it is then
    assert "if let model { request.queue?.go(by: delta, gate: model.stepGate) }" in flat(sheet)


# ----------------------------------------------------------------------------- the Mac: one page, one editor

def test_the_macs_page_hosts_the_one_editor_beside_the_queue():
    assert "case .needsALook: MacNeedsALook()" in flat(bare(source(MANAGE)))
    assert "NeedsLookScreen()" not in bare(source(MANAGE))
    mac = bare(source(MAC))
    page = flat(body(mac, "struct MacNeedsALook: View {"))
    # the shared editor, with queue mode's bar in its slot - never its parts drawn here
    # (U4b) told whether this page's "Discard changes?" is up, for the menus
    assert ("MacAlbumEditor(model: editor, layout: layout, queue: queue, asking: askingDiscard) { if let queue { "
            "MacEditQueueBar(queue: queue, model: editor) } }") in page
    for part in ("MacEditHeader(", "MacFolderTabs(", "MacReleaseTab(", "MacEditFooter(", "appSheet("):
        assert part not in mac, part
    assert "MacEditNote(words: NeedsLookPage.pickAnAlbum)" in page
    # its opening: the queue's own, edited on this page alone - the model made as the sheet makes it
    assert (".task(id: Opening(id: navigation.macEdit(on: .needsALook)?.id, step: model.steps, "
            "online: reachability.online)) { await open(navigation.macEdit(on: .needsALook)) }") in page
    opened = flat(body(mac, "private func open(_ request: AlbumEditRequest?) async {"))
    assert "guard let request, request.queue === model else { editor = nil opened = nil return }" in opened
    assert ("EditAlbumModel(request: request, target: model.folder.map { .folder($0) }, scan: model.scan, "
            "client: server.client, admin: server.access.seesDetail, online: reachability.online)") in opened
    assert "made.attach(navigation, library: library)" in opened and "await editor?.reopen()" in opened
    # the phone's page's life (reads, the count, reach, the scene, the sign-in) worn by both pages
    assert ".modifier(NeedsLookLife(model: model))" in page
    assert ".modifier(NeedsLookLife(model: model))" in flat(bare(source(SCREEN)))
    # the editor's work holds the page as Edit an album's does
    assert ".modifier(MacEditHolding(model: editor))" in page
    # ⌘R once; the status bar; the 200 ms rest before a pick opens
    assert mac.count(".pullToRefresh {") == 1 and "await model.pulled()" in page
    assert "private static let rest: UInt64 = 200_000_000" in mac
    assert (".task(id: selected) { guard let key = selected, key != current else { return } "
            #? (F4c) nor one begun from under another copy's sources, pressed for as it rested
            "try? await Task.sleep(nanoseconds: Self.rest) guard !Task.isCancelled, "
            "navigation.shownStack.last?.isAnotherCopy != true else { return } pick(key) }") in page


def test_the_macs_list_is_drawn_as_NeedsALook():
    mac = bare(source(MAC))
    listing = flat(body(mac, "private struct MacNeedsLookList: View {"))
    # Album, Artist (at a page of 1000), Issues - each row one element to VoiceOver, the whole of it on the pointer
    assert "artistColumn ? [.album, .artist, .issues] : [.album, .issues]" in listing
    assert "width: .fixed(MacNeedsLookLook.artistWidth)" in listing and "width: .fixed(MacNeedsLookLook.issuesWidth)" in listing
    assert ("MacRowVoice(label: NeedsLookWords.row(row, chips: chipWords(row), current: row.key == open, "
            #? (F4c) Find Another Copy its one action, where the row has the button (tests/test_ios_find_another_ask.py)
            "evidence: NeedsLookPage.evidence(row), another: anotherSpoken(row)), actions: anotherActions(row))") in listing
    #? ...and what stands under it said with the row: a release to apply first, why it is off, why its press opened nothing
    assert ("private func anotherSpoken(_ row: NeedsLook.DrawnRow) -> [String] { ReplaceCopy.offerSpoken(offer(row), "
            "problem: another.problem(at: row.album.path), version: server.me?.version, "
            "seesDetail: server.access.seesDetail) }") in listing
    assert ".help(NeedsLookPage.help(row, chips: chips.map(\\.words)))" in listing
    # the title and every chip; else the first and how many more; else the title alone
    assert ("ViewThatFits(in: .horizontal) { titled(title, chips, shown: chips.count) titled(title, chips, shown: 1) "
            "Text(title) }") in listing
    # the cover at View > Row Size's, never a height of the list's own
    assert ".frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))" in listing
    assert not re.search(r"\.frame\(height: \d", listing)
    # the bar: Show, the pop-up and Marked fine - folded as the column narrows, four ways
    tools = flat(body(mac, "private var tools: some View {"))
    assert tools.count("HStack(spacing: MacNeedsLookLook.toolGap) {") == 4
    assert tools.count("popUp(folded: false, words: shownWords)") == 2
    assert "popUp(folded: true, words: shownWords)" in tools and "popUp(folded: true, words: NeedsLook.show)" in tools
    assert tools.count("if let fine { markedFine(fine) }") == 2
    pop = flat(body(mac, "private func popUp(folded: Bool, words: String) -> some View {"))
    assert "let chips = folded ? model.chips : NeedsLookPage.strip(model.chips)" in pop
    assert "set: { (picked: String?) -> Void in choose(picked) }" in pop
    fine = flat(body(mac, "private func markedFine(_ fine: NeedsLook.Facet) -> some View {"))
    assert "choose(NeedsLookPage.markedFineTapped(model.pressed))" in fine
    assert ".buttonStyle(DWButtonStyle(kind: on ? .on : .normal))" in fine
    # rows off while a session's are held after it, out of reach, and while a write runs
    assert ".disabled(model.ending != nil || !reachability.online || writing)" in listing
    assert ".editOutOfReach(!reachability.online && model.scan.loaded)" in listing


def test_stepping_on_the_mac_never_loses_typed_work():
    mac = bare(source(MAC))
    page = flat(body(mac, "struct MacNeedsALook: View {"))
    # ‹, Skip ›, the foot's Next album: the bar's and the foot's step is this page's `take`
    assert ("MacEditQueue(nav: nav) { (delta: Int) -> Void in take(delta, editor: editor) }") in page
    take = flat(body(mac, "private func take(_ delta: Int, editor: EditAlbumModel) {"))
    assert ("guard model.session != nil, editor.canStep else { selected = current return } if editor.holdsWork { "
            "pending = .step(delta) askingDiscard = true return } model.go(by: delta, gate: editor.stepGate)") in take
    # a row picked in a session: a step to it, through `take`; refused, the album open stays selected
    pick = flat(body(mac, "private func pick(_ key: String) {"))
    assert "let delta = model.step(to: row) guard delta != 0, let editor else { selected = current return }" in pick
    assert pick.endswith("take(delta, editor: editor) }")
    assert pick.index("guard model.session != nil else { model.open(row)") < pick.index("model.step(to: row)")
    # a facet chosen in a session ends it: asked first over typed work, refused mid-apply and while a step couldn't go
    choose = flat(body(mac, "private func choose(facet id: String?) {"))
    assert ("guard editor.canStep, !editor.applying, editor.following == 0 else { return } if editor.holdsWork { "
            "pending = .facet(id) askingDiscard = true return } model.choose(facet: id)") in choose
    # an opening from elsewhere: asked here only when the editor is on this page
    ask = flat(body(mac, "private func askAboutOpening() {"))
    assert ask.index("guard navigation.macEditHost == .needsALook else { return }") < ask.index("holdsWork")
    assert ("guard navigation.macEditAsked != nil, editor?.applying != true, (editor?.following ?? 0) == 0, "
            "!askingDiscard else { return }") in ask
    # Discard: the gate as it is then; Keep editing: the album open selected again
    discarded = flat(body(mac, "private func discarded() {"))
    assert "case .step(let delta): if let editor { model.go(by: delta, gate: editor.stepGate) } selected = current" in discarded
    assert "case .facet(let id): model.choose(facet: id)" in discarded
    assert "case .opening: navigation.macEditAnswered(discard: true)" in discarded
    kept_editing = flat(body(mac, "private func keptEditing() {"))
    assert "case .step: selected = current" in kept_editing
    assert "case .opening: navigation.macEditAnswered(discard: false)" in kept_editing
    assert ("Button(EditWords.discard.titled, role: .destructive) { discarded() } "
            "Button(EditWords.keepEditing.titled, role: .cancel) { keptEditing() } .returnCancels()") in page
    # the page's body reads no typed work: holdsWork only in the actions and MacEditHolding
    body_only = flat(body(mac, "    var body: some View {"))
    for word in ("holdsWork", "unsaved", ".fields"):
        assert word not in body_only, word
    # the three actions that weigh it: a step, a facet chosen, an opening asked for (MacEditHolding's is MacEditWindow's)
    assert mac.count("holdsWork") == 3


def test_apply_moves_on_and_its_fine_marks_this_album_alone_on_the_mac():
    footer = flat(bare(source(FOOTER)))
    # queue mode: It's fine as it is at the foot's left on every tab (each of the foot's three ways); Apply moving on
    # under Release
    assert "var body: some View { Group { if queue != nil { queued } else {" in footer
    assert flat(body(bare(source(FOOTER)), "private var queued: some View {")).count("fine") == 3
    assert ("if let queue, NeedsLookPage.movesOn(queue.nav, applied: retag.applied != nil) { Button { queue.take(1) }"
            in footer)
    assert ".accessibilityLabel(NeedsLookWords.nextAlbumSpoken) .disabled(!model.canStep) } else {" in footer
    assert "if part == .release, queue?.nav.on == true { return NeedsLookPage.movesOnLine }" in footer
    fine = flat(body(bare(source(FOOTER)), "@ViewBuilder private var fine: some View {"))
    assert "if NeedsLookPage.offersFine(server.access.permissions), !MetadataQueue.outstanding(album).isEmpty {" in fine
    assert "Task { await model.markFine() }" in fine
    assert ".disabled(!model.online || model.marking || model.writing)" in fine
    # the Release tab's own It's fine hidden in queue mode - one button, not two
    assert "if !outstanding.isEmpty && model.queue == nil {" in flat(bare(source(TAB)))
    # It's fine marks exactly this album's outstanding issues, by its folder - never another's
    mark = flat(body(bare(source(EDIT_MODEL)), "func markFine() async {"))
    assert "client.markFine(path: album.path, issues: MetadataQueue.outstanding(album))" in mark
    # Core: Apply moves on only once applied, and never from the last album
    page = flat(bare((CORE / "NeedsLookPage.swift").read_text(encoding="utf-8")))
    assert "guard let nav else { return false } return applied && nav.on" in page
    # the editor takes queue mode from its host and hands it to the foot; the bar under the header's chip
    editor = flat(bare(source(EDITOR)))
    assert "MacEditFooter(model: model, album: album, part: showing, queue: queue)" in editor
    assert "MacEditHeader(model: model, album: album, beside: layout.headerBeside) { bar } waits" in editor


def test_the_mac_edit_is_drawn_on_one_page_its_host():
    routes = bare(source(ROUTES))
    whole = flat(routes)
    assert "queue && front == .needsALook ? .needsALook : .chooseFolder" in whole
    assert "func macEdit(on host: AppRoute) -> AlbumEditRequest? { macEditHost == host ? macEdit : nil }" in whole
    page = flat(body(routes, "private func macEditPage(_ request: AlbumEditRequest) {"))
    assert "let host = Self.macEditHost(queue: request.queue != nil, front: you.last)" in page
    assert ("if host == .needsALook { stack.removeAll { (route: AppRoute) -> Bool in route == .chooseFolder } } "
            "else if stack.last != .chooseFolder {") in page
    assert page.index("macEditHost = host") < page.index("macEdit = request")
    # what R10 does for its page is the host's: the work kept, the page brought back, the page gone
    assert "stack.lastIndex(of: macEditHost)" in flat(body(routes, "private func kept(_ stack: [AppRoute]) -> Int {"))
    assert "private func backToEditPage() { backTo(macEditHost) }" in whole
    assert "!(library + search + requests + you).contains(macEditHost)" in flat(body(routes, "private func editPageGone() {"))
    move = flat(body(routes, "func macMove(_ move: MacSidebar.Move) {"))
    assert ("case .manage(.queue, _) where macEditHost == .needsALook && macEdit != nil && you.contains(.needsALook): "
            "tab = .you backTo(.needsALook)") in move
    assert "macEditHost = .chooseFolder" in flat(body(routes, "func reset() {"))
    # each page draws only its own opening; Edit an album asks about an opening only when it is the host
    window = flat(bare(source(WINDOW)))
    assert "await open(navigation.macEdit(on: .chooseFolder))" in window
    ask = flat(body(bare(source(WINDOW)), "private func askAboutOpening() {"))
    assert ask.index("guard navigation.macEditHost == .chooseFolder else { return }") < ask.index("holdsWork")
    # a page drawing no editor says nothing of work, so it never says "no work" over the host's
    holding = flat(body(bare(source(WINDOW)), "struct MacEditHolding: ViewModifier {"))
    assert "guard model != nil else { return } navigation.macEditHolding(now)" in holding
    # (R10's note) the queue's end said where the Run decides it: the Mac's opening ended as the phone's sheet closes
    close = flat(body(bare(source(MODEL)), "private func closeEditor() {"))
    assert "if navigation.albumEdit?.queue === self { navigation.albumEdit = nil }" in close
    assert "if navigation.macEdit?.queue === self { navigation.macEditEnded() }" in close


def test_what_this_slice_drew_is_tokens_and_its_words():
    for name in (SCREEN, MAC):
        text = source(name)
        code = bare(text)
        assert "Up Next" not in text, name
        assert not re.search(r"(?<!\w)Palette\.", code), name
        assert not re.search(r"\bColor\.(?!clear\b)\w+|Color\(", code), name
        assert ".font(.system" not in code and ".font(.title" not in code and ".monospacedDigit()" not in code, name
    # no field drawn: the typing rule has nothing new of this slice's
    for name in (SCREEN, MAC):
        assert "TextField(" not in source(name) and "DWField(" not in source(name), name
    for name in (SHEET, RELEASE, FOOTER, WINDOW):
        assert "Up Next" not in kept(source(name)), name


# ----------------------------------------------------------------------------- after review (R12's, 26 Nov)

def _said(name: str, key: str) -> str:
    """A word of Core's, as the app says it: `static let key = "..."` in `name`, its \\u{...} escapes read."""
    found = re.search(rf'static let {key} = "((?:[^"\\]|\\.)*)"', core(name))
    assert found, (name, key)
    return re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda escape: chr(int(escape.group(1), 16)), found.group(1))


def test_a_refresh_never_strands_the_editor():
    # (finding 1) ⌘R is held as Try again and a sign-in again are - never while a read is out, nor while a session
    # lasts - by Core's rule (NeedsLookPageTests and ScanReadsTests drive it), the model's pull asking it with the facts
    # (14 Dec) asked through the model's `pullReads`, the Mac's Refresh's rule too (test_the_macs_refresh_is_cmd_r)
    pulled = flat(body(bare(source(MODEL)), "func pulled() async {"))
    assert pulled == "func pulled() async { guard pullReads else { return } count?.pulled() await read() }"
    reads = flat(body(bare(source(MODEL)), "var pullReads: Bool {"))
    assert reads == ("var pullReads: Bool { NeedsLookPage.pullReads(online: online, samePerson: samePerson, "
                     "allowed: page.allowed, session: session != nil, reading: scan.reading) }")
    page = flat(bare(core("NeedsLookPage.swift")))
    assert ("public static func pullReads(online: Bool, samePerson: Bool, allowed: Bool, session: Bool, reading: Bool) "
            "-> Bool { online && samePerson && allowed && !session && !reading }") in page
    # Try again and a sign-in again, held as they were
    assert "func retry() { guard !scan.reading else { return }" in flat(bare(source(MODEL)))
    assert "func signedInAgain() async { guard shown, online, session == nil else { return }" in flat(bare(source(MODEL)))
    # the editor's look-up carries its read of the shared scan to an answer: one a newer read took over waits for it
    look = flat(body(bare(source(EDIT_MODEL)), "func lookUp() async {"))
    assert "group.addTask { await self.scan.readShared(client: self.client, admin: self.admin) }" in look
    assert "scan.read(" not in look
    scan = bare(source("Edit/LibraryScanModel.swift"))
    shared = flat(body(scan, "func readShared(client: DeadwaxClient?, admin: Bool) async -> Read {"))
    assert ("return await reads.answer(cancelled: { Task.isCancelled }) { (ticket: Int) -> Read in "
            "await self.fetch(client, admin: admin, ticket: ticket) }") in shared
    # every read and rescan takes its ticket from the one ScanReads, and tells it how the newest ended
    assert "reads += 1" not in scan and flat(scan).count("reads.begin()") == 2
    assert "private let reads = ScanReads()" in scan and "typealias Read = ScanRead" in scan
    fetch = flat(body(scan, "private func fetch(_ client: DeadwaxClient, admin: Bool, ticket: Int) async -> Read {"))
    for end in ("return reads.ended(ticket, .landed)", "return reads.ended(ticket, .dropped)",
                "return reads.ended(ticket, .failed)"):
        assert end in fetch, end
    assert fetch.count("guard reads.isNewest(ticket) else { return .dropped }") == 2
    rescan = flat(body(scan, "func rescan(client: DeadwaxClient?, admin: Bool) async -> CareRuns.Rescanned {"))
    assert rescan.count("reads.ended(ticket, ") == 3 and rescan.count("guard reads.isNewest(ticket)") == 2
    # Core's: a dropped read waits for the newest's end, and asks again once when that came to nothing
    reads = flat(bare(core("ScanReads.swift")))
    assert ("let own = await read(ticket) guard own == .dropped, !cancelled() else { return own } "
            "if let newer = await end(after: ticket), newer != .dropped || cancelled() { return newer } "
            "tries += 1 guard tries < Self.tries else { return .dropped }") in reads
    assert "guard newest > ticket else { return nil } guard out else { return last }" in reads
    assert "public static let tries = 2" in reads


def test_its_fine_needs_edit_albums_on_the_mac_as_on_the_phone():
    # (finding 2) the Mac's foot offers It's fine exactly as the phone does: Edit albums (the Release tab's section)
    # and Look after the library (marksFine, its route's) - Core's rule, every permission set driven by
    # NeedsLookPageTests.itsFineNeedsEditAlbumsToo
    fine = flat(body(bare(source(FOOTER)), "@ViewBuilder private var fine: some View {"))
    assert fine.startswith("@ViewBuilder private var fine: some View { if NeedsLookPage.offersFine("
                           "server.access.permissions), !MetadataQueue.outstanding(album).isEmpty {")
    assert "AlbumEdit.marksFine(" not in bare(source(FOOTER))
    assert ("public static func offersFine(_ permissions: Set<Access.Permission>) -> Bool { "
            "Managing.albumEdit(permissions).editors && AlbumEdit.marksFine(permissions) }") in flat(
        bare(core("NeedsLookPage.swift")))
    # the phone's gate, as it was: the section on the Release tab (Edit albums'), the button in it with marksFine
    root = flat(body(bare(source(SHEET)), "struct EditAlbumRoot: View {"))
    assert "if edit.editors { needsALook(album) }" in root
    section = flat(body(bare(source(SHEET)), "@ViewBuilder private func needsALook(_ album: ScanAlbum) -> some View {"))
    assert "let marks = AlbumEdit.marksFine(server.access.permissions)" in section
    assert "if marks, !outstanding.isEmpty { Button { Task { await model.markFine() } }" in section
    # Managing's editors is Edit albums alone
    assert ("let edit = permissions.contains(.edit), library = permissions.contains(.library) return AlbumEdit(shown: "
            "edit || library, editors: edit, delete: library)") in flat(bare(core("Managing.swift")))


def test_a_refused_mark_is_said_on_every_tab_in_queue_mode():
    # (finding 3) in queue mode the foot says a refused mark, over its buttons - the foot is on every tab, and is the
    # only foot a person without Edit albums has (Delete's); the Release tab's own says it only outside queue mode
    queued = flat(body(bare(source(FOOTER)), "private var queued: some View {"))
    assert queued.startswith("private var queued: some View { VStack(alignment: .leading, spacing: MacEditFootLook.gap) "
                             "{ if let failure = model.markFailure { Text(failure) .font(Typeface.Mac.text(.small)) "
                             ".foregroundStyle(DWPalette.redChipText) .fixedSize(horizontal: false, vertical: true) "
                             ".frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading) } ViewThatFits(")
    editor = flat(bare(source(EDITOR)))
    # (U4a) its Show bringing Release's What Apply does into the scroll's view
    assert ("if showing != .release || edit.editors { MacEditFooter(model: model, album: album, part: showing, "
            "queue: queue) { proxy.scrollTo(MacReleaseTab.whatApplyDoes, anchor: .top) } }") in editor
    tab = flat(bare(source(TAB)))
    assert "if model.queue == nil, let failure = model.markFailure { ErrorNote(text: failure) }" in tab
    assert tab.count("model.markFailure") == 1


def test_every_count_the_window_shows_reads_the_live_scan():
    # (finding 4) the strip's, the pop-up's and Marked fine's counts are the scan's as it is now - the status bar's
    # and the sidebar's - which facets still the session's (Core's NeedsLookPage.counted, driven by NeedsLookPageTests)
    model = flat(bare(source(MODEL)))
    assert ("var chips: [NeedsLook.Facet] { NeedsLookPage.counted(NeedsLook.chips(session: session, held: run.held, "
            "ending: ending, live: liveChips), live: liveChips, pressed: pressed) }") in model
    assert "var pressedChip: NeedsLook.Facet? { NeedsLook.chip(chips, pressed: pressed) }" in model
    assert model.count("run.held") == 1
    counted = flat(body(bare(core("NeedsLookPage.swift")), "public static func counted("))
    assert "count: NeedsLook.chip(live, pressed: chip.id)?.count ?? 0," in counted
    # both pages draw their counts from `chips` alone - the status bar from the scan
    for name in (SCREEN, MAC):
        code = bare(source(name))
        assert "run.held" not in code and "NeedsLook.chips(" not in code and "liveChips" not in code, name
    assert "NeedsLookPage.markedFine(model.chips)" in bare(source(SCREEN))
    assert "NeedsLookPage.markedFine(model.chips)" in bare(source(MAC))


def _mac_button(words: str, weight: str = "medium") -> float:
    """A Mac button (DWButtonBody): its words at .btn's 12.5, 11 either side."""
    return fonts.words(words, 12.5, weight) + 2 * 11


def _mac_primary(words: str) -> float:
    """Apply, Next album and Apply to N tracks: semibold, the label 72 wide at least, 11 either side."""
    return max(72, fonts.words(words, 12.5, "semibold")) + 2 * 11


def test_the_queue_foot_fits_every_editor():
    # (finding 5) queue mode's foot, the first of three ways that fits: the line whole beside It's fine and the
    # actions; the line over the two; the line, It's fine and the actions each a line of their own
    footer = bare(source(FOOTER))
    queued = flat(body(footer, "private var queued: some View {"))
    assert ("ViewThatFits(in: .horizontal) { HStack(spacing: 8) { fine line .layoutPriority(1) Spacer(minLength: 8) "
            "actions .fixedSize() } "
            "VStack(alignment: .leading, spacing: MacEditFootLook.gap) { wrapped HStack(spacing: 8) { fine "
            "Spacer(minLength: 8) actions } } VStack(alignment: .leading, spacing: MacEditFootLook.gap) { wrapped fine "
            "HStack(spacing: 8) { Spacer(minLength: 0) actions } } }") in queued
    assert queued.endswith(".padding(.vertical, MacEditFootLook.side) .frame(minHeight: 48) }")
    # the tab's line never cut - whole on one line in the first way, wrapping in the others, measured as nothing wide
    # so the way chosen is the one whose buttons fit. (U4a's review) What the foot says is drawn in its room, one line -
    # test_what_the_foot_says_never_moves_the_queue_foot
    assert flat(body(footer, "private var line: some View {")) == (
        "private var line: some View { Text(note) .font(Typeface.Mac.text(.small)) .hidden() .accessibilityHidden(true) "
        ".frame(maxWidth: .infinity, alignment: .leading) .overlay(alignment: .leading) { status } }")
    assert flat(body(footer, "private var wrapped: some View {")) == (
        "private var wrapped: some View { line .fixedSize(horizontal: false, vertical: true) "
        ".frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading) }")
    # one line of buttons is the foot's 48: 11 over and under a 26-tall button
    look = flat(body(footer, "enum MacEditFootLook {"))
    assert "static let side: CGFloat = 11" in look and "static let gap: CGFloat = 6" in look
    assert "buttonHeight: Double = 26" in core("MacLook.swift")
    # the sizes measured at: the foot's sides (16), its gaps (8) and spacer (8), a button's type (12.5, medium; the
    # purple and the red semibold) and room (11), Apply's least (72), the line's 12
    whole = flat(footer)
    assert ".padding(.horizontal, 16)" in whole
    assert "Button { Task { await model.apply() } } label: { Text(RetagWords.apply.titled) .frame(minWidth: 72) }" in whole
    assert "Text(NeedsLookWords.nextAlbum.titled) .frame(minWidth: 72)" in whole
    assert "buttonPadding: 11," in core("DWLook.swift")
    typeface = source("Shared/Typeface.swift")
    for size in ("case control = 12.5", "case .button: return .control", "case small = 12"):
        assert size in typeface, size
    # the editor at the Mac's widths (EditAlbumPage.Layout): 661 at the window's opening, 379 at its smallest and 378
    # with the side panel open at 1280 - the narrowest
    sidebar, panel = 220, 400
    assert f"public static let sidebarWidth: Double = {sidebar}" in core("MacLook.swift")
    assert f"public static let panelWidth: Double = {panel}" in core("MacLook.swift")
    layout = flat(bare(core("EditAlbumPage.swift")))
    assert ("public static let narrowList: Double = 280 public static let wideList: Double = 1000" in layout
            and "public static let folderListWidth: Double = 398" in core("MacLook.swift"))

    def editor(page: float) -> float:
        return page - (398 if page >= 1000 else 280) - 1

    opening, smallest, narrowest = editor(1280 - sidebar), editor(880 - sidebar), editor(1280 - sidebar - panel - 1)
    assert (opening, smallest, narrowest) == (661, 379, 378)
    side, gap, least, spinner = 16, 8, 8, 16
    # every word the foot can say, read from Core - none falling back to another face
    fine = max(_mac_button(_said("RetagFlow.swift", "fine")), _mac_button(_said("RetagFlow.swift", "markingFine")))
    revert = _mac_button(_said("EditAlbumPage.swift", "revert"))
    apply = _mac_primary(_said("RetagFlow.swift", "apply"))
    following = _mac_primary(_said("NeedsLook.swift", "nextAlbum"))
    many = "Apply to all 1,234 tracks"
    assert re.search(r'"Apply to all \\\(AlbumInfo\.grouped\(total\)\) track', core("EditAlbumPage.swift"))
    saving = max(72, spinner + gap + fonts.words(_said("TagEdit.swift", "saving"), 12.5, "semibold")) + 2 * 11
    remove = max(_mac_button(_said("DeleteAlbum.swift", "confirm"), "semibold"),
                 spinner + gap + _mac_button(_said("DeleteAlbum.swift", "deleting"), "semibold"))
    for words in (_said("RetagFlow.swift", "fine"), _said("RetagFlow.swift", "markingFine"),
                  _said("NeedsLook.swift", "nextAlbum"), many, _said("DeleteAlbum.swift", "deleting")):
        assert not fonts.lacks(words, "MPLUS1-Medium"), words
    actions = {"release": [revert, max(apply, following)], "tags": [revert, max(_mac_primary(many), saving)],
               "delete": [remove], "artwork": [], "lyrics": []}
    for tab, buttons in actions.items():
        # the last way, every tab's widest words: It's fine a line of its own, the actions one of theirs
        assert 2 * side + fine <= narrowest, tab
        row = 2 * side + sum(buttons) + gap * len(buttons)
        assert row <= narrowest, (tab, row)
    # Release at the narrowest: its line over It's fine and Revert and Next album - beside them it would be cut (the
    # review's "about 45")
    line = fonts.words(_said("NeedsLookPage.swift", "movesOnLine"), 12)
    release = revert + following + gap
    one_line = 2 * side + fine + gap + line + gap + least + gap + release
    two_lines = 2 * side + fine + gap + least + gap + release
    assert two_lines <= narrowest < one_line, (two_lines, one_line)
    # ...and at the window's opening the whole on one line, as drawn
    assert one_line <= opening, one_line
    # Tags' "Apply to all 10 tracks" beside It's fine (the review's 385 with the line between them): the second way
    # held it at the narrowest, the line over them, in the 25 Nov face; (1 Dec) in M PLUS 1 it is 391 of 378 there, so
    # the third way does - It's fine a line of its own, over the actions - and the second still at the window's opening
    ten = 2 * side + _mac_button(_said("RetagFlow.swift", "fine")) + gap + least + gap + revert + gap + _mac_primary(
        "Apply to all 10 tracks")
    assert narrowest < ten <= opening, ten
    assert 2 * side + revert + gap + _mac_primary("Apply to all 10 tracks") <= narrowest
    # (U4a, App Design's answer 2) Show after the problems' line: a small button is 12, medium, 8 either side (DWLook's
    # smallButtonPadding), and fixed - (U4a's review) in queue mode dropped when it and the line don't fit their room
    # (test_what_the_foot_says_never_moves_the_queue_foot)
    assert "smallButtonPadding: 8," in core("DWLook.swift") and "case .smallButton: return .small" in typeface
    footer_show = flat(body(footer, "@ViewBuilder private func showing(_ said: EditFoot.Line) -> some View {"))
    assert ".buttonStyle(DWButtonStyle(size: .small)) .accessibilityLabel(EditRelease.Words.showSpoken) .fixedSize()" in (
        footer_show)
    show = fonts.words(_said("EditRelease.swift", "show"), 12, "medium") + 2 * 8
    assert re.search(r'"\\\(AlbumInfo\.grouped\(count\)\) problem\\\(count == 1 \? "" : "s"\) - see What Apply Does"',
                     core("EditRelease.swift"))
    assert not fonts.lacks("1,234 problems - see What Apply Does", "MPLUS1-Regular")
    assert not fonts.lacks("Show", "MPLUS1-Medium")
    # outside queue mode the foot stays one row of 48 (Release's Revert and Apply beside the line, two lines of it at
    # most): at the narrowest, up to 999 problems say themselves whole on two lines beside Show
    room = narrowest - 2 * side - gap - show - least - (revert + gap + apply)
    assert max(fonts.words("999 problems - see", 12), fonts.words("What Apply Does", 12)) <= room, room


def test_what_the_foot_says_never_moves_the_queue_foot():
    # (U4a's review, App Design) in queue mode what the foot says - an apply's error, the problems' line and Show - is
    # never what takes the foot to two rows: R12's three ways choose by the tab's own short line (`note`), as they did
    # before U4a, measured and drawn as nothing; what is said is drawn over it, one line, cut short - its whole words on
    # the pointer and to VoiceOver (a Text cut short says itself whole), What Apply does saying every one - and Show
    # dropped before the foot grows
    footer = bare(source(FOOTER))
    line = flat(body(footer, "private var line: some View {"))
    measured = re.match(r"private var line: some View \{ Text\(([\w.]+)\) \.font\(Typeface\.Mac\.text\(\.small\)\) "
                        r"\.hidden\(\)", line)
    assert measured, line
    assert line.endswith(".overlay(alignment: .leading) { status } }")
    assert flat(body(footer, "private var status: some View {")) == (
        "private var status: some View { let said = self.said return ViewThatFits(in: .horizontal) { "
        "HStack(spacing: 8) { saying(said) .fixedSize() showing(said) } saying(said) } }")
    assert flat(body(footer, "private func saying(_ said: EditFoot.Line) -> some View {")) == (
        "private func saying(_ said: EditFoot.Line) -> some View { Text(said.words) .font(Typeface.Mac.text(.small)) "
        ".foregroundStyle(Self.colour(said.tone)) .lineLimit(1) .help(said.words) }")
    # the ways hold the line and its wrapping alone - nothing said, no Show - and the first gives what is said the room
    # to the actions
    queued = flat(body(footer, "private var queued: some View {"))
    assert "said" not in queued and "showing" not in queued and "status" not in queued
    assert "HStack(spacing: 8) { fine line .layoutPriority(1) Spacer(minLength: 8) actions .fixedSize() }" in queued
    # (U4a's second look) ...and the actions whole beside it: a stack offers its first in priority all but the others'
    # least, and Release's "Applying, waiting for Navidrome" is one line and not fixed - beside the line it would be
    # squeezed to "…" where it fitted before. The way is chosen only when the actions fit whole
    release = flat(body(footer, "@ViewBuilder private func release(_ retag: RetagModel) -> some View {"))
    assert ("ProgressView().controlSize(.small) Text(applying) .font(Typeface.Mac.text(.small)) "
            ".foregroundStyle(DWPalette.t2) .lineLimit(1) .help(applying)") in release
    # outside queue mode as built: the line and Show beside the actions, two lines at most
    assert "if queue != nil { queued } else { HStack(spacing: 8) { let said = self.said Text(said.words)" in flat(footer)

    # the way Release's foot takes, at the window's opening and at the narrowest editor - with the tab's short line, a
    # long apply error, and the problems' line with Show, each measured as the source measures its line
    sidebar, panel = 220, 400

    def editor(page: float) -> float:
        return page - (398 if page >= 1000 else 280) - 1

    opening, narrowest = editor(1280 - sidebar), editor(1280 - sidebar - panel - 1)
    side, gap, least = 16, 8, 8
    fine = max(_mac_button(_said("RetagFlow.swift", "fine")), _mac_button(_said("RetagFlow.swift", "markingFine")))
    release = (_mac_button(_said("EditAlbumPage.swift", "revert")) + gap
               + max(_mac_primary(_said("RetagFlow.swift", "apply")), _mac_primary(_said("NeedsLook.swift", "nextAlbum"))))
    show = fonts.words(_said("EditRelease.swift", "show"), 12, "medium") + 2 * 8

    def way(width: float, line: float) -> int:
        if 2 * side + fine + gap + line + gap + least + gap + release <= width:
            return 1
        if 2 * side + fine + gap + least + gap + release <= width:
            return 2
        return 3

    error = ("Couldn't apply the release: the folder couldn't be moved, because a folder is already at "
             "Portishead/Third (2008) [Deluxe].")
    problems = "2 problems - see What Apply Does"
    for words in (error, problems):
        assert not fonts.lacks(words, "MPLUS1-Regular"), words
    for note in (_said("NeedsLookPage.swift", "movesOnLine"), _said("EditAlbumPage.swift", "releaseFoot")):
        short = fonts.words(note, 12)

        def room(said: float) -> float:
            """The line's width as the ways measure it: the tab's own, or - were it measured - what is said."""
            return short if measured.group(1) == "note" else said

        for width in (opening, narrowest):
            chosen = way(width, room(short))
            assert way(width, room(fonts.words(error, 12))) == chosen, (note, width)
            assert way(width, room(fonts.words(problems, 12) + gap + show)) == chosen, (note, width)
    # ...where the error, measured, would have moved it: the window's opening holds the short line whole on one row,
    # and not the error
    short = fonts.words(_said("NeedsLookPage.swift", "movesOnLine"), 12)
    assert way(opening, short) == 1 and way(opening, fonts.words(error, 12)) == 2


def test_each_struct_keeps_its_own_doc():
    # (finding 6) the phone's queue bar's doc on EditQueueBar, ReadAgainFailed's on ReadAgainFailed - none over 120
    sheet = source(SHEET).splitlines()

    def doc(decl: str) -> list[str]:
        at = sheet.index(decl)
        lines = []
        while sheet[at - 1 - len(lines)].startswith("///"):
            lines.insert(0, sheet[at - 1 - len(lines)])
        return lines

    bar = doc("struct EditQueueBar: View {")
    again = doc("struct ReadAgainFailed: View {")
    assert bar[0].startswith("/// (R12 - notes/ios.md") and "Queue mode's bar on the phone" in bar[0]
    assert not any("couldn't be read again" in line or "artist tools" in line for line in bar)
    assert again[0].startswith("/// The library couldn't be read again while an album is held")
    assert any("(Phase 8, slice 5) The artist tools' too" in line for line in again)
    assert not any("Queue mode" in line for line in again)
    assert all(len(line) <= 120 for line in bar + again), max(bar + again, key=len)


def test_the_queues_end_is_said_where_the_run_decides_it():
    # (finding 7) R10's handler of the session going, on Edit an album's page, is gone: the end is NeedsLookModel's
    # closeEditor's on either page (a step to an album gone, a facet chosen - the Run's `close`), and every other way
    # a session ends lets the Mac's opening go before it tells the page (macEditEnded, a new opening, a sign-out)
    window = flat(bare(source(WINDOW)))
    assert "nav == nil" not in window and ".onChange(of: navigation.macEdit?.queue" not in window
    close = flat(body(bare(source(MODEL)), "private func closeEditor() {"))
    assert "if navigation.macEdit?.queue === self { navigation.macEditEnded() }" in close
    carry = flat(body(bare(source(MODEL)), "private func carry(_ after: NeedsLook.After) {"))
    assert "if after.close { closeEditor() }" in carry
    ended = flat(body(bare(source(ROUTES)), "func macEditEnded() {"))
    assert ended.index("macEdit = nil") < ended.index("shown.queue?.editorClosed()")


def test_the_macs_page_keeps_its_selection_on_the_session():
    mac = bare(source(MAC))
    page = flat(body(mac, "struct MacNeedsALook: View {"))
    # (M2) the session over - Close, a facet chosen, a step to an album gone: nothing selected
    assert (".onChange(of: model.session == nil) { (_: Bool, over: Bool) -> Void in if over { selected = nil } }"
            in page)
    # (M3) an open refused - rows held after a session, out of reach: nothing left selected
    pick = flat(body(mac, "private func pick(_ key: String) {"))
    assert "guard model.session != nil else { model.open(row) if model.session == nil { selected = nil } return }" in pick
    assert ("guard let row = model.rows.first(where: { (row: NeedsLook.DrawnRow) -> Bool in row.key == key }) else { "
            "selected = current return }") in pick
    # (M4) the selection follows a step: the album open selected as it moves, and again after the step itself
    assert (".onChange(of: current, initial: true) { (_: String?, now: String?) -> Void in if let now { "
            "selected = now } }") in page
    assert "private var current: String? { model.session?.current?.listed.path }" in page
    take = flat(body(mac, "private func take(_ delta: Int, editor: EditAlbumModel) {"))
    assert take.endswith("model.go(by: delta, gate: editor.stepGate) selected = current }")
    # (M10) the rows off while a write runs: the page hands the list the editor's write, the list's rows take it
    # (U4b) and a row's right-click's page (MacFolderRowHost)
    assert ("MacNeedsLookList(model: model, selected: $selected, artistColumn: layout.artistColumn, "
            "writing: editor?.writing == true, choose: choose(facet:), rowMenu: rowMenu)") in page
    listing = flat(body(mac, "private struct MacNeedsLookList: View {"))
    assert "let writing: Bool" in listing
    assert ".frame(maxHeight: .infinity) .disabled(model.ending != nil || !reachability.online || writing)" in listing


def test_the_macs_queue_bar_waits_for_the_step_gate():
    # (M1) the Mac's ‹ and Skip › dimmed by the editor's gate, as the phone's are
    bar = flat(body(bare(source(WINDOW)), "struct MacEditQueueBar: View {"))
    assert ("Button(NeedsLookPage.back.titled) { queue.take(-1) } .buttonStyle(DWButtonStyle(size: .small)) "
            ".accessibilityLabel(NeedsLookWords.previous) .help(NeedsLookWords.previous) "
            ".disabled(!steps.back)") in bar
    assert ("Button(nav.forward.titled) { queue.take(1) } .buttonStyle(DWButtonStyle(size: .small)) "
            ".accessibilityLabel(nav.forwardSpoken) .accessibilityHint(nav.nextAlbum ? \"\" : NeedsLookWords.skipHint) "
            ".help(nav.nextAlbum ? nav.forwardSpoken : NeedsLookWords.skipHint) "
            ".disabled(!steps.forward) }") in bar
    # (U4b) the two read one rule, View's ⌘[ and ⌘] too (MacEditorKeys.menu)
    assert ("let steps = Self.steps(nav, model: model)") in bar
    assert ("MacMenu.Steps(back: nav.back && model.canStep, forward: nav.on && model.canStep)") in bar
    # the gate itself: Core's StepGate over the editor's writes, reads and waits
    gate = flat(body(bare(source(EDIT_MODEL)), "var stepGate: NeedsLook.StepGate {"))
    assert ("NeedsLook.StepGate(online: online, busy: writing || marking || following > 0, reading: scan.reading, "
            "needsRead: retag?.flow.needsRead == true || tags?.flow.needsRead == true, "
            "deletePending: unansweredDelete != nil)") in gate
    assert "var canStep: Bool { stepGate.open }" in flat(bare(source(EDIT_MODEL)))


# ----------------------------------------------------------------------------- Refresh (14 Dec)

def test_the_macs_refresh_is_cmd_r_as_a_button():
    # (14 Dec - notes/ios.md "Needs a look's Refresh on the Mac"; James: "I need a refresh button on ... needs a look")
    # ⌘R's pull as a button, the bar's last, in every state the bar is drawn - the list, nothing listed, a read failed
    # (its Try again kept), the first read, the library's problem - and the tools still the list's alone
    mac = bare(source(MAC))
    listing = flat(body(mac, "private struct MacNeedsLookList: View {"))
    assert "MacToolbar { if model.state == .list { tools } else { Spacer(minLength: 0) } refresh }" in listing
    assert listing.count("{ tools }") == 1 and listing.count(" refresh ") == 1
    assert "case .failed: VStack(alignment: .leading, spacing: MacNeedsLookLook.gap) { ErrorNote(" in listing
    assert "ErrorNote(text: model.failure ?? NeedsLook.readFailed) tryAgain }" in listing
    # exactly what ⌘R does - the model's pull, nothing new - dimmed whenever that pull would read nothing: the rule
    # pulled() itself asks (Core's NeedsLookPage.pullReads - test_a_refresh_never_strands_the_editor). (App Design's
    # ruling, 14 Dec) The Library's own glyph for the word, drawn as an album page's folded ••• is (DWButtonStyle, fixed,
    # its word to VoiceOver): one form in every state, so no word and no switch by width - and the glyph drawn once
    refresh = flat(body(kept(source(MAC)), "private var refresh: some View {"))
    assert refresh == ('private var refresh: some View { Button { Task { await model.pulled() } } label: { '
                       'Image(systemName: "arrow.clockwise") } .buttonStyle(DWButtonStyle()) .fixedSize() '
                       '.accessibilityLabel(LibrarySwitchWords.refresh) .help(NeedsLookPage.refreshHelp) '
                       '.disabled(!model.pullReads) }')
    assert kept(source(MAC)).count('"arrow.clockwise"') == 1 and "LibrarySwitchWords.refresh.titled" not in mac
    assert mac.count("model.pulled()") == 2 and mac.count(".pullToRefresh {") == 1
    model = flat(bare(source(MODEL)))
    assert "func pulled() async { guard pullReads else { return } count?.pulled() await read() }" in model
    assert model.count("NeedsLookPage.pullReads(") == 1
    # its word: View > Refresh's own (MacMenu.words), and the glyph the Library's ••• and a page's ••• draw beside it;
    # spoken as Core holds it (a spoken label is never titled - test_ios_title_case's), the same word either way
    assert _said("LibrarySwitch.swift", "refresh") == "Refresh"
    assert "case .refresh: return LibrarySwitchWords.refresh" in core("MacMenu.swift")
    assert 'case .refresh: Button(action: refresh) { Label(words, systemImage: "arrow.clockwise") }' in flat(
        kept(source("Library/LibraryView.swift")))
    assert 'Button(LibrarySwitchWords.refresh.titled, systemImage: "arrow.clockwise")' in kept(source("Player/QueueMenu.swift"))
    # on the pointer it names itself first, then what it does on a line of its own - the shape of the app's helps that
    # put a name before more (Pressings.pullDownHelp, CarePages.albumHelp) - built from that word, so they can't drift
    page = kept(core("NeedsLookPage.swift"))
    assert 'public static let refreshHelp = "\\(LibrarySwitchWords.refresh)\\nRead the library again"' in page
    # the phone keeps its pull, its one call of it, and gets no button; nothing else reads the rule or the words
    screen = bare(source(SCREEN))
    assert ".pullToRefresh {\n            await model.pulled()\n        }" in screen
    assert screen.count("model.pulled()") == 1 and screen.count("pulled()") == 1
    assert "LibrarySwitchWords.refresh" not in screen and "arrow.clockwise" not in kept(source(SCREEN))
    for path in sorted(APP.rglob("*.swift")):
        rel = path.relative_to(APP).as_posix()
        if rel not in (MODEL, MAC):
            code = bare(path.read_text(encoding="utf-8"))
            assert "pullReads" not in code and "refreshHelp" not in code, rel
    # its room (App Design's ruling: measured, never bought by shrinking the button or touching the ladder). MacToolbar:
    # 12 in either side, 6 apart; DWPopUp: its words, 6, the caret's 8, 11 either side; DWButtonStyle on the Mac: 11
    # either side, no least width. The glyph is 13 wide at a button's 12.5, medium - arrow.clockwise as AppKit's symbol
    # image and SwiftUI's laid-out Image give it on this Mac (14 Dec), its button 35 - not the 1.3 of the size other
    # rooms take for a symbol (16.25), which would leave fit 2 at 398 short.
    toolbar = flat(bare(source("Mac/Components/MacToolbar.swift")))
    assert "HStack(spacing: 6) { content } .padding(.horizontal, 12)" in toolbar
    popup = flat(bare(source("Look/DWPopUp.swift")))
    assert "HStack(spacing: 6) {" in popup and ".frame(width: 8, height: 4)" in popup
    assert "buttonPadding: 11," in core("DWLook.swift") and "case control = 12.5" in source("Shared/Typeface.swift")
    side, gap, glyph = 12, 6, 13.0
    narrow = float(re.search(r"public static let narrowList: Double = (\d+)", core("EditAlbumPage.swift")).group(1))
    wide = float(re.search(r"public static let folderListWidth: Double = (\d+)", core("MacLook.swift")).group(1))
    button = 2 * 11 + glyph

    def words(said: str, whole: bool = False) -> float:
        # whole: rounded up to the point, as a screen at scale 1 lays a word out
        width = fonts.words(said, 12.5, "medium")
        return math.ceil(width) if whole else width

    def pop(said: str, whole: bool = False) -> float:
        return words(said, whole) + 6 + 8 + 2 * 11

    def facet(albums: str) -> str:
        return f"{_said('NeedsLookPage.swift', 'everyIssue')} · {albums} albums".title()

    def marked(n: int) -> str:
        return f"{_said('NeedsLook.swift', 'markedFine')} · {n}".title()

    # (App Design's second ruling, 14 Dec: the room accepted as built, pinned at a case with margin that holds at scale
    # 1) at 398 with marks, fit 2 - the pop-up's whole words, Marked fine, then Refresh - at 999 albums and 99 marked
    # fine, every word rounded up to the point: 363 of 374 (362 at scale 2). The measured edge, 1,234 and 30 (374.0 of
    # 374 at scale 2 to the pixel, 375 at scale 1, so Marked fine folds there), is the notes', not a pin.
    every, fine = facet("999"), marked(99)
    assert (every, fine) == ("Every Issue · 999 Albums", "Marked Fine · 99")
    assert not fonts.lacks(every + fine, "MPLUS1-Medium")
    assert 2 * side + pop(every, whole=True) + gap + gap + words(fine, whole=True) + 2 * 11 + gap + button <= wide
    # at 280, fit 3 - the pop-up's whole words, then Refresh - at 1,234 (245.0 of 256)
    edge = facet("1,234")
    assert edge == "Every Issue · 1,234 Albums" and not fonts.lacks(edge, "MPLUS1-Medium")
    assert 2 * side + pop(edge) + gap + gap + button <= narrow


# ----------------------------------------------------------------------------- (F3b) the audio check's evidence

def _server_evidence() -> dict[str, list[str]]:
    """Each sentence src/audio_check.py's _evidence writes for the check's three issues, over the forms its words take:
    one song and many, every song checked or not, three-digit counts, each cliff LOSSY_LIKE names at a CD and a hi-res
    rate, each depth it names, CD-rate and 48 kHz sources stretched."""
    said: dict[str, list[str]] = {"looks_lossy": [], "padded_24bit": [], "looks_upsampled": []}
    for count, judged, every in ((1, 1, True), (12, 12, True), (11, 12, True), (1, 1, False), (12, 12, False),
                                 (1, 999, False), (998, 999, False), (998, 999, True)):
        for limit, _ in audio_check.LOSSY_LIKE:
            for rate in (44100, 96000):
                songs = [audio_check.Verdict(audio_check.LOSSY, cliff_hz=limit, rate=rate)] * count
                said["looks_lossy"].append(audio_check._evidence(audio_check.LOSSY, songs, judged, every))
        for used in (8, 11, 16):
            songs = [audio_check.Verdict(audio_check.PADDED, bits_used=used)] * count
            said["padded_24bit"].append(audio_check._evidence(audio_check.PADDED, songs, judged, every))
        for cliff, rate in ((22000, 96000), (24000, 192000), (22000, 88200)):
            songs = [audio_check.Verdict(audio_check.UPSAMPLED, cliff_hz=cliff, rate=rate)] * count
            said["looks_upsampled"].append(audio_check._evidence(audio_check.UPSAMPLED, songs, judged, every))
    return said


def _three_issues() -> dict[str, list[str]]:
    """The sentences of an album raising all three issues, from the server's own album_verdict: half its judged songs
    lossy and the other half upsampled (a song is one or the other), padded on at least half (it joins either) - half,
    all but one or all - over the forms their words take: one song a half, six and 499, every song checked or one not,
    each cliff LOSSY_LIKE names at a CD and a hi-res rate, each stretched source, each depth."""
    said: dict[str, list[str]] = {"looks_lossy": [], "looks_upsampled": [], "padded_24bit": []}
    lossy, padded, upsampled = audio_check.LOSSY, audio_check.PADDED, audio_check.UPSAMPLED

    def song(findings: tuple[str, ...], cliff_hz: int, rate: int, used: int) -> audio_check.Verdict:
        return audio_check.Verdict(findings[0], findings=findings, cliff_hz=cliff_hz, rate=rate, bits=24,
                                   bits_used=used)

    for half in (1, 6, 499):
        for unchecked in ([], [None]):
            for limit, _ in audio_check.LOSSY_LIKE:
                for rate in (44100, 96000):
                    for cliff, stretched in ((22000, 96000), (24000, 192000), (22000, 88200)):
                        for used in (8, 11, 16):
                            heard = (song((lossy, padded), limit, rate, used), song((lossy,), limit, rate, used))
                            made = (song((padded, upsampled), cliff, stretched, used),
                                    song((upsampled,), cliff, stretched, used))
                            for on in (half, 2 * half - 1, 2 * half):
                                songs = ([heard[0]] * min(on, half) + [heard[1]] * (half - min(on, half))
                                         + [made[0]] * (on - min(on, half)) + [made[1]] * (2 * half - max(on, half)))
                                verdict = audio_check.album_verdict(songs + unchecked)
                                assert verdict.issues == ("looks_lossy", "padded_24bit", "looks_upsampled"), on
                                for code in said:
                                    said[code].append(verdict.evidence[code])
    return said


def _lines(words: str, room: float, points: float) -> int:
    """The lines `words` takes `room` wide, broken at spaces alone: CoreText breaks after a hyphen too, which never
    takes more (with more places to break, each line ends where it did or later)."""
    lines, line = 1, ""
    for word in words.split(" "):
        tried = f"{line} {word}" if line else word
        if line and fonts.words(tried, points) > room:
            lines, line = lines + 1, word
        else:
            line = tried
    return lines


def test_the_phones_card_draws_each_sentence_whole_under_its_chips():
    card = flat(body(bare(source(SCREEN)), "struct NeedsLookCard: View {"))
    assert "var evidence: [String] = []" in card
    # (App Design's ruling C) each sentence a Text of its own under the chips, the card's width, at 13 in t2, whole
    said = ("ForEach(Array(evidence.enumerated()), id: \\.offset) { (_: Int, words: String) in Text(words) "
            ".font(Typeface.Phone.text(.small)) .foregroundStyle(DWPalette.t2) "
            ".fixedSize(horizontal: false, vertical: true) }")
    assert said in card and card.index("NeedsLookChipRows(") < card.index(said)
    part = card[card.index(said):card.index(".opacity(row.mark == nil ? 1 : DWPalette.off)")]
    for cut in (".lineLimit(", ".truncationMode(", ".frame(", ".padding("):
        assert cut not in part, cut
    assert "case .small: return (13, .footnote)" in flat(bare(source("Shared/Typeface.swift")))


def test_the_macs_row_draws_each_sentence_whole_under_its_cells():
    mac = bare(source(MAC))
    listing = flat(body(mac, "private struct MacNeedsLookList: View {"))
    # under the row's cells, inside the row (MacColumnList's `below`, on its ground and in its one element): none, the
    # row as it was
    #? (F4c) then Find Another Copy, a button of its own under them
    assert ("below: { (row: NeedsLook.DrawnRow, on: Bool) -> AnyView? in let lines = NeedsLookPage.evidence(row) "
            "let offered = offer(row) != nil "
            "return lines.isEmpty && !offered ? nil : AnyView(under(row, lines, offered: offered, on: on)) }") in listing
    under = flat(body(mac, "private func under(_ row: NeedsLook.DrawnRow, _ lines: [String], offered: Bool, on: Bool)"))
    assert "if !lines.isEmpty { evidence(lines, on: on) } if offered { FindAnotherButton(album: row.album, " in under
    # (rulings A, B, G) at the title's indent - a cell's 10, the cover, the 8 after it - in 11.5, t2 and selt on the
    # selection, no chip before it; every line of it, never cut
    drawn = flat(body(mac, "private func evidence(_ lines: [String], on: Bool) -> some View {"))
    assert ("VStack(alignment: .leading, spacing: MacNeedsLookLook.evidenceGap) { ForEach(Array(lines.enumerated()), "
            "id: \\.offset) { (_: Int, words: String) in Text(words) } } .font(Typeface.Mac.text(.label)) "
            ".foregroundStyle(on ? DWPalette.selt : DWPalette.t2) .fixedSize(horizontal: false, vertical: true) "
            ".frame(maxWidth: .infinity, alignment: .leading) "
            ".padding(.leading, MacNeedsLookLook.cellSide + CGFloat(rowSize.cover) + MacNeedsLookLook.gap) "
            ".padding(.trailing, MacNeedsLookLook.cellSide) .padding(.bottom, MacNeedsLookLook.evidenceBelow)") in drawn
    for cut in (".lineLimit(", ".truncationMode(", "minimumScaleFactor", "DWChip("):
        assert cut not in drawn, cut
    sizes = flat(body(mac, "enum MacNeedsLookLook {"))
    for size in ("cellSide: CGFloat = 10", "gap: CGFloat = 8", "evidenceGap: CGFloat = 2", "evidenceBelow: CGFloat = 9"):
        assert f"static let {size}" in sizes, size
    assert "case label = 11.5" in flat(bare(source("Shared/Typeface.swift")))
    # the row grows: its cells alone are View > Row Size's height (a cell's side 10), what is below stacked under them -
    # and rows never overlap nor lose their place: a lazy stack's, each as tall as it is, each scrolled to by its id
    columns = flat(bare(source("Mac/Components/MacColumnList.swift")))
    row = columns[columns.index("cell(row, index) .lineLimit(1) .truncationMode(.tail)"):]
    assert (row.index(".padding(.horizontal, 10)") < row.index(".frame(height: CGFloat(rowHeight ?? rowSize.rowHeight))")
            < row.index(".modifier(MacRowBelow(asked: below != nil, view: below?(row, filled), width: fit.span))"))
    assert ("VStack(alignment: .leading, spacing: 0) { content if let view { view .frame(width: CGFloat(width), "
            "alignment: .leading) } }") in flat(body(columns, "private struct MacRowBelow: ViewModifier {"))
    assert "LazyVStack(spacing: 0) {" in columns and ".modifier(menu(row)) .id(row.id)" in columns
    assert "proxy.scrollTo(now)" in columns and columns.count("proxy.scrollTo(selected)") == 2
    # nothing cut at Small, Medium or Large in the 280 list (the narrow page's, no Artist column - Issues' 62 is in the
    # 280 the sentence spans): the longest lossy and the longest padded sentence the server writes, each word inside
    # the room, 4 lines and 3 at every size - the row the cells' height and the lines', 2 between, 9 under
    assert "public static let narrowList: Double = 280" in core("EditAlbumPage.swift")
    rows = flat(bare(core("MacRowSize.swift")))
    for size in ("case .small: return 20", "case .medium: return 28", "case .large: return 40",
                 "case .medium: return 40", "case .large: return 52"):
        assert size in rows, size
    said = _server_evidence()
    lossy = max(said["looks_lossy"], key=lambda words: fonts.words(words, 11.5))
    padded = max(said["padded_24bit"], key=lambda words: fonts.words(words, 11.5))
    assert lossy.startswith("998 of the 999 songs checked have nothing above") and "hi-res recording" in lossy
    assert padded.startswith("998 of the 999 songs checked use only")
    ascender, descender, gap = fonts.vertical("MPLUS1-Regular")
    line = (ascender - descender + gap) * 11.5
    widest = max((word for words in (lossy, padded) for word in words.split(" ")),
                 key=lambda word: fonts.words(word, 11.5))
    for height, cover, tall in ((30, 20, 157.6), (40, 28, 167.6), (52, 40, 179.6)):
        room = 280 - (10 + cover + 8) - 10
        assert fonts.words(widest, 11.5) <= room, (widest, room)
        lines = (_lines(lossy, room, 11.5), _lines(padded, room, 11.5))
        assert lines == (4, 3), (room, lines)
        assert round(height + sum(lines) * line + 2 + 9, 1) == tall, (height, line)
    # (F3b's fix round) and three: an album raising all three issues - half lossy, half upsampled, padded on at least
    # half - at each one's longest form, 4, 3 and 3 lines at every size, the row 2 and 2 between them
    three = _three_issues()
    longest = [max(three[code], key=lambda words: fonts.words(words, 11.5))
               for code in ("looks_lossy", "looks_upsampled", "padded_24bit")]
    assert all(words.startswith("499 of the 998 songs checked") for words in longest), longest
    widest = max((word for words in longest for word in words.split(" ")), key=lambda word: fonts.words(word, 11.5))
    for height, cover, tall in ((30, 20, 209.5), (40, 28, 219.5), (52, 40, 231.5)):
        room = 280 - (10 + cover + 8) - 10
        assert fonts.words(widest, 11.5) <= room, (widest, room)
        lines = tuple(_lines(words, room, 11.5) for words in longest)
        assert lines == (4, 3, 3), (room, lines)
        assert round(height + sum(lines) * line + 2 * 2 + 9, 1) == tall, (height, line)


def test_the_editors_say_the_albums_own_sentence_in_the_hints_place():
    # the phone's: the sentence where the hint was - with no pointer, nothing for the hint it replaced (ruling E)
    sheet = flat(body(bare(source(SHEET)), "@ViewBuilder private func needsALook(_ album: ScanAlbum) -> some View {"))
    assert ("let line = MetadataQueue.line(album, code, types) if !line.words.isEmpty { Text(line.words) "
            ".font(Typeface.Phone.text(.small)) .foregroundStyle(DWPalette.t2) }") in sheet
    for none in ("MetadataQueue.hint(", ".help(", "line.help"):
        assert none not in sheet, none
    # the Mac's: the same line, and on its pointer the hint the sentence replaced - "It is a likelihood, not proof"
    # still in reach - and no help at all on every other issue's line
    tab = flat(body(bare(source(TAB)), "@ViewBuilder private var needsALook: some View {"))
    assert "let label = MetadataQueue.label(code, types) let line = MetadataQueue.line(album, code, types)" in tab
    assert ("if !line.words.isEmpty { Text(line.words) .font(Typeface.Mac.text(.small)) .foregroundStyle(DWPalette.t2) "
            "} } .fixedSize(horizontal: false, vertical: true) .frame(maxWidth: .infinity, alignment: .leading) "
            ".accessibilityElement(children: .combine) .modifier(HelpIfAny(words: line.help))") in tab
    assert "MetadataQueue.hint(" not in tab and ".help(" not in tab and tab.count("HelpIfAny(") == 1
    # (F3b's fix round) never .help(""): help(_:) sets the help tag and the accessibility hint both on macOS, and Apple
    # says nothing of an empty string - so the help only where there are words, the line as it was where there are none
    helps = flat(body(bare(source(TAB)), "private struct HelpIfAny: ViewModifier {"))
    assert helps == ("private struct HelpIfAny: ViewModifier { let words: String "
                     "@ViewBuilder func body(content: Content) -> some View { "
                     "if words.isEmpty { content } else { content.help(words) } } }")
    # the words: the hint the sentence replaced on the three issues' lines (each hint the server's, never empty), ""
    # on every other line
    rule = flat(body(bare(core("ScanAlbums.swift")), "public static func line("))
    assert ('guard let evidence = AudioCheck.evidence(album, code: code) else { return (hint(code, types), "") } '
            "return (evidence, hint(code, types))") in rule
    assert all(metadata_health.ISSUE_TYPES[code]["hint"].strip()
               for code in ("looks_lossy", "padded_24bit", "looks_upsampled"))
    # which issues have a sentence: the web's AUDIO_ISSUES, the server's three
    issues = re.search(r"public static let issues: \[String\] = (\[[^\]]*\])", kept(core("AudioCheck.swift")))
    web = re.search(r"export const AUDIO_ISSUES: readonly string\[\] = (\[[^\]]*\])",
                    (REPO / "ui" / "src" / "lib" / "audioCheck.ts").read_text(encoding="utf-8"))
    assert issues and web and issues.group(1).replace('"', "'") == web.group(1)
    assert all(code in metadata_health.ISSUE_TYPES for code in re.findall(r'"(\w+)"', issues.group(1)))


def test_the_guide_says_it_and_asks_checks_1325_to_1334():
    docs = re.sub(r"\s+", " ", (REPO / "docs" / "ios.md").read_text(encoding="utf-8"))
    # (care-fixes) 1335-1341's section follows it
    own = docs[docs.index("#### Fake FLACs in Needs a look (1325-1334)"):docs.index("#### Letting go out of reach")]
    assert docs.index("#### Fake FLACs in Library care (1299-1324)") < docs.index("#### Fake FLACs in Needs a look")
    for check in range(1325, 1335):
        assert f"- **{check} " in own, check
    assert own.count("**Not done yet - nobody has seen this.**") == 10
    # (App Design's ruling E) the Mac's pointer help, in Edit album and to VoiceOver
    assert "hold the pointer over the flagged issue's line: its general words show" in own
    assert "say whether VoiceOver also reads the flagged issue's general words (its pointer help) as a hint" in own
    # (F3b's fix round) Library care's list ignores marks (the web's rule); the editor leaves out a marked issue's
    assert ("Edit album shows the sentences the list showed for it, each under its issue - none for an issue marked "
            "fine, which is under Marked fine.") in own
    # what became false: the can't-do bullet and its list's "all but one part of it"
    cant = docs[docs.index("## What it can't do yet"):docs.index("## When something goes wrong")]
    assert "all but one part" not in cant and "Needs a look and Edit album don't say it yet" not in cant
    assert "Looking after deadwax isn't among them any more: every managing tool is the app's own" in cant
    for said in ("and Needs a look says what it measured under each album it flags, and Edit album in the issue's place",
                 "for the fake FLAC check's three (Looks Like a Lossy Copy, 24-Bit in Name Only, Looks Upsampled)",
                 "Under them, for an album the fake FLAC check flags (deadwax 3.0.8 or later), what it measured there",
                 "Under a flagged album's cells, the fake FLAC check's sentences, as on the phone",
                 "and its rows then say what was measured under each album the check flags"):
        assert said in docs, said
    notes = (REPO / "notes" / "audio-check.md").read_text(encoding="utf-8")
    assert "The evidence in Needs a look is F3b's (below)." in notes and "## F3b - the evidence in the apps" in notes
    assert "Needs a look's evidence (`audioEvidence`, `evidenceLines`) is F3b's" not in core("AudioCheck.swift")
