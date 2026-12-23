"""
The panel review's R19 - Get, and old type left in redrawn pages (notes/ios.md "The panel review, R19: Get, and old type
left in redrawn pages (2026-11-27)"; panel-review.md's checks 639-644). James chose to have Get's store line redrawn,
though R7 had kept it; the Mac's Sources still sat under a system bar; and pages already redrawn kept the old Palette and
the system's text styles in corners no drawing showed. This holds what R19 drew:

- The Mac's Sources has no system bar: its Search again is in R16's DockHeader - one button, one toggle, no row while
  it would hold nothing - and its Close is the dock's own (Escape, or a click on its open folder tab: Sources has no
  View key), the panel put away the Get over, as Close was. While the words to search with are edited the tab holds
  Escape, as Close's Escape did, and a click on its open tab does nothing; a field with the cursor gets Escape first.
- (R19's review, James's decision 1) A click on a folder tab is a tab's key: the open one puts the panel away, another
  is switched to (MacDock.clicked, toggled's rule); `shown` stays for the bar's ••• Info and EQ and Settings' EQ.
- Get's store line is Get.dc.html's box on the Mac (the look's 5 corners, the card and its line) and flat on the phone,
  its buttons the look's; Manual search's Search the look's primary.
- The old Palette, Corners and the system's text styles are gone from the parts R19 names, each moved to a Typeface and
  DWPalette token; the 20, 22 and 28 the phone has no size of its own for are kept where they were, counted.
- Server settings' choice setting and Downloads' two choices are the look's pop-up on the Mac, their menus the very
  Pickers they were - the same bindings and tags, so a choice sends exactly what it sent.
- The desktop frame's hairline is DWPalette's and its drawer shadow black at 0.2, as it always was, named in the
  frame; it hands View > Row Size into Add to a playlist's sheet, whose Mac rows read it.
- Every word each file draws is as it was: pinned here as the set of word expressions each draws.

(Mac Sources on the page, S3 - notes/ios.md "Sources on Requests, and the dock's Sources gone (S3)") The dock's Sources
went with its last Get: no dock header, no Escape held by edited words (the words stay with the Get on its page,
whichever tab shows), no folder tab's own rule. The pins below hold what replaced each.
"""
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_get_look_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")
phone_look = _load("test_ios_phone_look")
settings_look = _load("test_ios_settings_look")

SOURCES = "Get/SourcesSheet.swift"
GET_SOURCES = "Mac/Search/MacGetSources.swift"
REQUESTS = "Mac/Requests/MacRequestsPage.swift"
PANELS = "Player/MacPanels.swift"
STORE = "Get/StoreLineView.swift"
MB_ARTIST = "Search/MBArtistView.swift"
DOWNLOADS = "Downloads/DownloadsScreen.swift"
HERO = "Album/AlbumHero.swift"
PLAYLIST = "Playlists/PlaylistView.swift"
PRESSINGS = "Search/PressingPickerSheet.swift"
ERROR = "Shared/ErrorNote.swift"
SETTINGS = "Manage/ServerSettingsGroupScreen.swift"
FRAME = "Root/DesktopFrame.swift"
ROOT = "Root/RootView.swift"
PICKER = "Playlists/PlaylistPicker.swift"
PEOPLE = "Manage/PeopleScreen.swift"


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def code(name: str) -> str:
    """Swift as code: its comments blanked, its literals kept."""
    return reader.views(source(name))[0]


def bare(name: str) -> str:
    """Swift as code alone: its comments and its literals' contents blanked."""
    return reader.views(source(name))[1]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def member(text: str, declaration: str) -> str:
    """The text of the one member declared as `declaration`, through its closing brace."""
    edge = r"\b" if declaration[-1].isalnum() else ""
    found = list(re.finditer(r"(?<![\w.])" + re.escape(declaration) + edge + r"[^{]*\{", text))
    assert len(found) == 1, f"{declaration} is declared {len(found)} times"
    opened = found[0].end() - 1
    return text[found[0].start():reader.closing(text, opened) + 1]


# ----------------------------------------------------------------------------- the Mac's Sources, in the dock

def test_the_macs_sources_has_no_bar_and_one_search_again_in_the_dock_header():
    page = code(SOURCES)
    body = flat(member(member(page, "struct SourcesPage: View"), "var body: some View"))
    # (Mac Sources on the page, S3) no dock header: the dock's Sources is gone, and the Mac's pages - the album's and
    # Requests' - say what is searched themselves, Search Again in their tab row (test_ios_mac_get_sources.py)
    assert "if !onPage, !request.subtitle.isEmpty {" in body
    assert "dockHeader" not in page
    # (S1) the bar through SourcesBar: drawn off the album's page alone
    #? (V3c's removal) no `hidden`: it was the dock's (the stack's bar hidden under its folder tabs), and the dock's
    #? Sources went in S3 - the bar is drawn only off the page (`drawn`), the phone's sheet, where it was never hidden
    #? (F4c) its title what the search is for: "Choose a source", or "Find another copy"
    assert (".modifier(SourcesBar(drawn: !onPage, title: another ? ReplaceCopy.sourcesTitle : SourcesWords.title) {"
            in body)
    bar = flat(member(page, "private struct SourcesBar<Items: ToolbarContent>: ViewModifier"))
    assert ".toolbar(content: items) } else { content }" in bar and "hidden" not in bar
    # Close and the bar's Search again only where there is a bar
    #? (V3c's removal) no `!docked`: the items are built only where the bar is drawn, never with `kept`
    #? (F4c) no `pushed` either: nothing has pushed the page since U8c's sheet
    assert ("SourcesWords.title) { ToolbarItem(placement: .cancellationAction) { Button(SourcesLook.close.titled) {"
            in body) and "pushed" not in page
    assert "if foundFolders { ToolbarItem(placement: .topBarTrailing) { againInBar } }" in body
    assert "private var docked: Bool { kept != nil }" in flat(page)
    assert "closeDock" not in page
    # one toggle at the top: the bar's (the phone's, a sheet's) - ((S3) the dock header's went with it)
    assert flat(page).count("toggleAgain(.top)") == 1


def test_the_docks_close_is_the_docks_own_and_a_field_gets_escape_first():
    # (Mac Sources on the page, S3) the dock's Sources tab is gone, and with it its hold on Escape while its words were
    # edited: a Get is on its page now (the album's, Requests'), holding no Escape at all - Escape is the panel's, then
    # the page's, and nothing done to the panel ends the Get (test_ios_mac_get_sources.py)
    assert not (APP / "Mac" / "Search" / "MacSourcesTab.swift").exists()
    for path in (GET_SOURCES, REQUESTS):
        assert "dockHoldsEscape" not in code(path) and "endSources" not in code(path), path
    page = flat(member(code(PANELS), "func page(_ tab: MacDock.Tab) -> some View"))
    assert "case .sources" not in page and "MacSourcesTab" not in page
    # the panel's one key, through the one owner - which answers a field with the cursor first
    key = flat(member(code(PANELS), "struct DockEscapeKey: View"))
    #? (U6a) - and then a selection the page in front lets go, before the panel
    #? (V4a) - the visualizer's Done before it, after a field
    assert ("Button(action: { navigation.closePanel() }) { DWPalette.panel } .escapeCloses(!held && "
            "MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer, "
            "selected: MacDeselect.shared.holding, panel: navigation.macPanel) == .panel)") in key
    dock = flat((CORE / "MacDock.swift").read_text(encoding="utf-8"))
    assert ("public static func escape(typing: Bool, visualizer: Bool = false, selected: Bool, shown: Tab?) -> "
            "MacFrame.Escape { if typing { return .field } if visualizer { return .visualizer } "
            "if selected { return .selection } return shown == nil ? .page : .panel }") in dock
    assert ("public static func escape(typing: Bool, visualizer: Bool = false, selected: Bool, panel: MacDock.Tab?) -> "
            "Escape { MacDock.escape(typing: typing, visualizer: visualizer, selected: selected, shown: panel) }") in dock


def test_a_tabs_key_closes_the_dock_and_its_head_takes_no_click():
    # (R19's review - James's decision 1, 26 Nov: "a click on the open tab") the folder tab's click was a tab's key -
    # (Mac Sources on the page, S3) exactly: `clicked`'s one difference, Sources' edited words, went with Sources' tab -
    #? (S4, MacPanelName.dc.html) and the click with the folder tabs: the head is the tab's name, nothing in it to click;
    #? the bar's buttons and View's keys stay the tab's keys (tests/test_ios_mac.py)
    panel = flat(member(code(PANELS), "struct MacPanel: View"))
    assert "DockName(words: MacDock.Words.tab(tab).titled)" in panel and "MacFolderTabs" not in panel
    assert "togglePanel" not in panel
    assert "func clicked" not in panel and "macSources" not in panel
    dock = flat((CORE / "MacDock.swift").read_text(encoding="utf-8"))
    assert "func clicked(" not in dock and "sourcesEdited" not in dock and "getOpen" not in dock
    assert "public static func toggled(_ shown: Tab?, _ asked: Tab) -> Tab? { asked == shown ? nil : asked }" in dock


def test_the_sources_states_and_query_field_are_in_the_looks_type():
    page = code(SOURCES)
    whole = flat(page)
    # searching, none, refused: the state's line the card row's words (the phone's 16, the Mac's 13) in white, what goes
    # with it the small size in the second colour - on both devices
    words, small = "Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row)", "Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small)"
    for line in ("Text(Sources.searchingLine(search.release))", "private func stateText(_ words: String) -> some View { "
                 "Text(words)"):
        assert f"{line} .font({words}) .foregroundStyle(DWPalette.text)" in whole, line
    for line in ("Text(Sources.searchTakes)", "Text(notPicked)", "Text(Sources.nothingLosslessNote)"):
        assert f"{line} .font({small}) .foregroundStyle(DWPalette.t2)" in whole, line
    #? (V3c's removal) the line under the cards in the phone's size alone: it is drawn only with the cards, which no Mac
    #? path has drawn since S2 (the Mac table's own line says it)
    assert "Text(Sources.searchedLine(answer, shown: shown.count)) .font(Typeface.Phone.text(.small)) " \
        ".foregroundStyle(DWPalette.t2)" in whole
    for state in ("nothingLosslessLine(answer)", "nothingFoundLine(answer)", "noneMatchLine(answer.candidates.count)"):
        assert f"stateText(Sources.{state})" in whole, state
    # the query field: the look's well - square on the phone, `.in`'s radius on the Mac (DWWell's own shape) - its
    # words in the field's type, the system's ring off
    # (Mac Sources on the page, S1 - Speed B) a view of its own, handed the cursor's binding
    form = flat(member(page, "private func queryForm"))
    assert "SourcesQueryField(model: model, focused: $againFocused, focus: focus) { if online { requery() } }" in form
    field = flat(member(page, "private struct SourcesQueryField: View"))
    assert (".textFieldStyle(.plain) .font(Typeface.Look.text(.field)) .foregroundStyle(DWPalette.fieldText) "
            ".focused(focused) .focusEffectDisabled()") in field
    assert (".lookHeight(DWLook.here.fieldHeight) .background { DWWell(focused: focused.wrappedValue) "
            ".contentShape(DWTarget(face: DWCorners.buttonShape)) .onTapGesture { focused.wrappedValue = true } }") in field
    assert "static let fieldInside: CGFloat = 8" in flat(page)
    # Search again under the folders: the look's button
    again = flat(member(page, "@ViewBuilder private var searchAgain: some View"))
    assert "Button(SourcesWords.searchAgain.titled) { toggleAgain(.bottom) } .buttonStyle(DWButtonStyle())" in again


# ----------------------------------------------------------------------------- the store line, Manual search

def test_the_store_line_is_gets_box_on_the_mac_and_flat_on_the_phone():
    store = code(STORE)
    # the Mac's: Get.dc.html's .box - the card, a box's corners (DWCorners.box: 5 until 1 Dec, square since - the Mac
    # is square, test_ios_square_mac.py) and its hairline, 12 inside
    mac = flat(settings_look.mac_path(store))
    assert (".padding(StoreLineLook.inside) .frame(maxWidth: .infinity, alignment: .leading) "
            ".background(DWPalette.card, in: DWCorners.boxShape) "
            ".overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))") in mac
    assert "static let inside: CGFloat = 12" in flat(store)
    look = flat((APP / "Look" / "DWCorners.swift").read_text(encoding="utf-8"))
    assert re.search(r"static let box: CGFloat = 0 // dw: \.group border-radius", look), "the box's corner, .group's 0"
    assert re.search(r"static var boxShape: \w+ \{[^}]*\bbox\b", look), "boxShape draws the box's corners"
    # the phone's: no box, no ground, no corner
    phone = flat(phone_look.phone_path(store))
    assert "DWCorners.boxShape" not in phone and "strokeBorder" not in phone and "DWPalette.card" not in phone
    # its buttons the look's; the old faces gone from every file R19 redrew
    assert ".buttonStyle(DWButtonStyle()) .opacity(phase == .busy ? DWPalette.off : 1)" in flat(store)
    #? (U8c) the manual search's sheet gone, its boxes on Requests (tests/test_ios_phone_look.py holds their look)
    for name in (STORE, SOURCES, MB_ARTIST, DOWNLOADS, PLAYLIST, ERROR):
        assert not re.search(r"\b(PrimaryFace|SecondaryPill)\b|\.bordered|\.borderless", code(name)), name


#? (U8c) The manual search's purple Search and its footer went with its sheet: Requests' boxes have a flat Search
#? (tests/test_ios_phone_look.py) and no footer - Choose a Source's subtitle says "Your own search · filed by its own tags"


# ----------------------------------------------------------------------------- the old type and Palette

#? Typeface.body is not among them: M PLUS 1's 17 scaled with body, the phone's row title (LibraryListRow's, R2's
#? iArtists' row) - the rows R19 gave a font where they had none take it, the very size and style they inherited
OLD_LOOK = re.compile(r"(?<![\w.])Palette\.|(?<![\w.])Corners\.|Typeface\.(?:headline|footnote|subheadline|"
                      r"title\d?|caption2?|callout|mono(?=\())\b|\.foregroundStyle\(\.(?:primary|secondary|tertiary|"
                      r"red|white)\b|Color\(\.system\w+\)|\.tint\(\.red\)|\(\.white, \.red\)")

#? where each file is held to it, and what is kept: the 20, 22 and 28 the phone has no size of its own for, where the
#? drawings set them (an album's and a playlist's title 22 bold or 20, the artist 20; iArtist's name 28; the Storage
#? bar's amount 22), counted
WHOLE_FILES = {
    SOURCES: {}, STORE: {}, ERROR: {}, SETTINGS: {}, FRAME: {}, ROOT: {}, PRESSINGS: {},
    MB_ARTIST: {"Typeface.title": 1},
    DOWNLOADS: {"Typeface.title2": 2},
    HERO: {"Typeface.title3": 2, "Typeface.title2": 1},
}
#? PlaylistView's edit sections and its quiet line: the rest of the page is R5's
PARTS = {PLAYLIST: ("@ViewBuilder private func editSections()", "private func editRow(", "private struct QuietLine: View")}


def old_look(text: str) -> dict[str, int]:
    found: dict[str, int] = {}
    for hit in OLD_LOOK.finditer(text):
        found[hit.group(0)] = found.get(hit.group(0), 0) + 1
    return found


def test_no_old_palette_or_system_type_left_where_r19_drew():
    for name, kept in WHOLE_FILES.items():
        assert old_look(bare(name)) == kept, name
    for name, parts in PARTS.items():
        for part in parts:
            assert old_look(flat(member(bare(name), part))) == {}, (name, part)


def test_the_old_type_each_moved_to_its_very_size():
    # an album's download line: `.xs` semibold, caption's 12; the second colour, amber's words for didn't
    line = flat(member(code(HERO), "struct DownloadLine: View"))
    assert (".font(Typeface.Phone.text(.extraSmall).weight(.semibold)) "
            ".foregroundStyle(failed ? DWPalette.amberText : DWPalette.t2)") in line
    # an error's line the card row's 16 on the phone, its detail the small words (the system's monospace was: the
    # readout face is for numbers that tick)
    note = flat(code(ERROR))
    assert "Text(line.said) .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row))" in note
    assert ("Text(detail) .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small)) "
            ".foregroundStyle(DWPalette.t2)") in note and "mono" not in note
    # a pressing's facts and note the sheet's small words, its "In your library" `.xs` semibold green
    row = flat(code(PRESSINGS))
    assert row.count(".font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))") == 2
    assert ("Text(row.heldLabel) .font(Platform.mac ? Typeface.Look.text(.chip) : Typeface.Phone.text(.extraSmall)) "
            ".fontWeight(.semibold) .foregroundStyle(DWPalette.greenText)") in row
    # Downloads' headline the phone's 17 semibold (headline's very size and style), its rows' titles LibraryListRow's,
    # its error's detail the small words, its swipe's red the look's
    downloads = flat(code(DOWNLOADS))
    assert "Text(DownloadWords.nothingYetHeadline) .font(Typeface.Phone.text(.topName).weight(.semibold))" in downloads
    assert downloads.count(".font(Typeface.body)") == 3
    assert "Text(detail) .font(Typeface.Phone.text(.small))" in downloads and ".tint(DWPalette.redChipText)" in downloads
    # an MB artist's rows on the look's hairline, at the look's corners, no shadow under the picture
    artist = flat(code(MB_ARTIST))
    assert "DWRule(colour: Platform.mac ? DWPalette.rowline : DWPalette.rowRule) .padding(.leading, LibraryRow.textInset)" in artist
    assert "Divider()" not in artist and ".shadow(" not in artist and ".clipShape(DWCorners.coverShape)" in artist
    assert (".toggleStyle(.button) .buttonStyle(DWButtonStyle(kind: model.studioOnly ? .on : .normal, size: .small))"
            in artist)
    # the playlist's (-) the red button's face and words, not the system's red
    edit = flat(member(code(PLAYLIST), "private func editRow("))
    assert ".foregroundStyle(DWPalette.redText, DWPalette.redFace)" in edit and ".buttonStyle(.plain)" in edit
    # the sign-in's ground the page's, not the system's
    assert ".background((Platform.mac ? DWPalette.bg : DWPalette.page).ignoresSafeArea())" in flat(code(ROOT))
    assert not any("systemBackground" in path.read_text(encoding="utf-8") for path in APP.rglob("*.swift"))


# ----------------------------------------------------------------------------- the Mac's pop-ups

def picker_block(text: str) -> str:
    """The `Picker(selection: value) { ... } label: { ... }` a choice setting draws, flattened."""
    at = text.index("Picker(selection: value)")
    opened = text.index("{", at)
    end = reader.closing(text, opened)
    label = text.index("{", end + 1)
    return flat(text[at:reader.closing(text, label) + 1])


def test_a_choice_setting_sends_exactly_what_the_system_picker_sent():
    control = settings_look.struct(code(SETTINGS), "SettingControl")
    mac = settings_look.mac_path(control)
    phone = phone_look.phone_path(control)
    # the Mac's: the look's pop-up, the chosen choice its words, its menu the Picker - inline, as the phone's menu holds it
    assert re.search(r"DWPopUp\(words: Self\.chosen\(choices, value: row\.value\)\.titled\) \{ Picker\(selection: value\)",
                     flat(mac))
    assert ".pickerStyle(.inline) } .frame(maxWidth: .infinity, alignment: .leading) .accessibilityLabel(setting.key)" in flat(mac)
    assert ".pickerStyle(.menu)" not in mac and ".tint(" not in mac
    # the very Picker the phone's menu holds (and the Mac's system pop-up was): the same binding, choices and tags
    assert picker_block(mac) == picker_block(phone)
    assert picker_block(mac) == ("Picker(selection: value) { ForEach(choices) { (choice: ServerSettings.Choice) in "
                                 "Text(choice.label.titled).tag(choice.value) } } label: { Text(setting.key) }")
    # and `value` writes what is chosen through the model's edit, as it did
    assert ("let value = Binding( get: { settings.flow.row(setting).value }, set: { (typed: String) -> Void in "
            "settings.edit(setting.key, typed) } )") in flat(control)


def test_downloads_choices_are_the_looks_pop_up_on_the_mac_the_same_pickers():
    downloads = code(DOWNLOADS)
    mac = flat(settings_look.mac_path(downloads))
    phone = flat(phone_look.phone_path(downloads))
    assert "DWPopUp(words: downloads.storageLimit.label.titled) { storageLimitPicker .pickerStyle(.inline) }" in mac
    assert "DWPopUp(words: chosen.name.titled) { overPicker .pickerStyle(.inline) }" in mac
    assert "storageLimitPicker .pickerStyle(.menu)" in phone
    assert "overPicker .pickerStyle(.menu) .accessibilityHint(chosen.note)" in phone
    assert "DWPopUp" not in phone
    # each Picker once, both devices': Storage limit's binding the setting itself, Download over's set as it was
    whole = flat(downloads)
    assert ("private var storageLimitPicker: some View { @Bindable var downloads = downloads return "
            "Picker(DownloadWords.storageLimit, selection: $downloads.storageLimit) { ForEach(StorageLimit.allCases, "
            "id: \\.self) { choice in Text(choice.label.titled).tag(choice) } } }") in whole
    assert ("Picker(DownloadWords.downloadOver, selection: Binding<DownloadOver>(get: { downloads.downloadOver }, "
            "set: { (choice: DownloadOver) -> Void in downloads.downloadOver = choice })) { "
            "ForEach(DownloadOver.allCases, id: \\.self) { (choice: DownloadOver) in "
            "Text(DownloadWords.over(choice, device: Platform.device).name.titled).tag(choice) } }") in whole
    assert whole.count("Picker(DownloadWords.storageLimit") == 1 and whole.count("Picker(DownloadWords.downloadOver") == 1


# ----------------------------------------------------------------------------- the frame and Row Size

def test_the_frames_tokens_and_row_size_handed_into_add_to_a_playlist():
    frame = flat(code(FRAME))
    assert "Palette." not in re.sub(r"DWPalette\.", "", frame)
    # (R19's review) the drawer's shadow black at 0.2, as before R19, named in the frame - not buttonDrop's 0.45
    assert ".shadow(color: MacDock.liesOver(style, panel) ? Self.drawerDrop : Color.clear," in frame
    assert "private static let drawerDrop = Color.black.opacity(0.2)" in frame and "buttonDrop" not in frame
    assert "private var rule: some View { DWPalette.frame .frame(width: hairline)" in frame
    # Row Size read once, handed to the frame's lists and, as plain numbers, into the sheet it puts up over itself
    assert "private var rowSize: MacRowSize { MacRowSizeStore.shared.size }" in frame
    #? (V4a) the hidden ⌘= dimmed with Row Size under the visualizer
    assert ".environment(\\.macRowSize, rowSize) .modifier(RowSizeAlternateKey(visualizer: navigation.macVisualizer))" in frame
    assert ("PlaylistPicker(request: request) .environment(\\.sheetRowSize, SheetRowSize(height: "
            "CGFloat(rowSize.rowHeight), cover: CGFloat(rowSize.cover))) .macSheet()") in frame
    assert "struct SheetRowSize: Equatable { let height: CGFloat let cover: CGFloat }" in frame
    assert "extension EnvironmentValues { @Entry var sheetRowSize: SheetRowSize? = nil }" in frame
    handed = [path.relative_to(APP).as_posix() for path in sorted(APP.rglob("*.swift"))
              if ".environment(\\.sheetRowSize" in path.read_text(encoding="utf-8")]
    assert handed == [FRAME], handed
    # the picker's Mac row: its cover and height the size handed in, the sheet's own where none was; the phone's row
    # untouched by it
    row = member(code(PICKER), "private struct PickerRow: View")
    assert "@Environment(\\.sheetRowSize) private var rowSize" in row
    mac = flat(settings_look.mac_path(row))
    assert "mark(side: rowSize?.cover ?? SheetLook.macCover)" in mac
    assert ".font(SheetLook.words) .frame(minHeight: rowSize?.height ?? SheetLook.rowHeight) .sheetRow() .help(name)" in mac
    phone = flat(phone_look.phone_path(member(row, "var body: some View")))
    assert "rowSize" not in phone and "mark(side: LibraryLook.rowCover)" in phone


# ----------------------------------------------------------------------------- the words, as they were

CALL = re.compile(r"\b(?:Text|Button|Toggle|Picker|Label|DWPopUp|ErrorNote|accessibilityLabel|accessibilityValue|"
                  r"accessibilityHint|navigationTitle|help|DisclosureGroup)\((?:words: |text: )?"
                  r"([^(){}\n]*(?:\([^(){}\n]*\)[^(){}\n,]*)?)")


def drawn_words(name: str) -> set[str]:
    """The first argument of every call that puts words on the page or into VoiceOver."""
    found = set()
    for argument in CALL.findall(code(name)):
        argument = argument.split(",")[0].strip().rstrip(")")
        if argument and not argument.startswith(("action", "selection")):
            found.add(argument)
    return found


#? As at the tip R19 began from (b51a90a5), read with drawn_words: no word went, none came - Downloads' two pop-ups
#? say the chosen choice in its own words (chosen.name, the storage limit's label), as the system's pop-up showed it.
#? (Title Case, 2 Dec) the same words, a heading's, a button's and an option's drawn titled: each is now read as
#? `X.titled`, and where VoiceOver still says X as it is beside it, both are counted - Sources 30 -> 32, a server
#? settings group 28 -> 30, Downloads 57 -> 62. No word went, none came. (After review) a setting's revert is titled
#? around its value where it is made (ServerSettings.revertTitled) and drawn as given, so the group's button words are
#? read as `asIs ? words : words.titled` beside `words.titled` - 30 -> 31, the same words.
#? (Play in one action, U3a, 3 Dec) the picker's file holds the Mac right-click's Add to a Playlist submenu
#? (PlaylistSubmenu) too, and it draws three words the sheet doesn't: a playlist's own name as its row, New Playlist…
#? titled, and Loading while the list is nil - 16 -> 19. None of the sheet's went.
#? (U8c) The manual search's sheet (6) is gone, and its words with it but for the boxes' own on Requests
#? (tests/test_ios_manual_search.py) - the footer the one dropped, as App Design's Q15 ruled.
#? (A2) The MusicBrainz artist's page gains one: Singles & EPs, titled, beside Studio Only - 12 -> 13 (its singles' own
#? words are ArtistSinglesFoot's, in ArtistView.swift, tests/test_ios_artist_singles.py).
#? (A4a) And Cancel, titled, at the bar's end while its search is up on a phone - 13 -> 14 (the search's own words are
#? ArtistFindParts.swift's, tests/test_ios_artist_find.py).
WORDS = {
    #? (V3c's removal) SOURCES 32 to 31: the cards' foot's Text(SourcesLook.speeds(shown)) went with the foot
    #? (F4c) SOURCES 31 to 33: another copy's head's lines and why nothing could be asked for; its title is the page's own
    #? or another copy's, titled where the bar draws it
    STORE: 7, ERROR: 3, PRESSINGS: 11, HERO: 7, MB_ARTIST: 14, SOURCES: 33, PLAYLIST: 41, SETTINGS: 31,
    DOWNLOADS: 62, ROOT: 1, PICKER: 19,
}
SAID = {
    STORE: {"status.title", "status.lines[at]", "notes[at]", "words.done", "words.unanswered", "refused",
            "(phase == .busy ? words.busy : words.idle).titled"},
    ERROR: {"line.said", "detail", "ErrorWords.forWhoever.titled"},
    MB_ARTIST: {"MBArtistPage.studioOnly.titled", "MBArtistPage.loading", "SearchWords.tryAgain.titled",
                "ArtistWords.albumsHeading.titled", "MBArtistPage.singlesAndEPs.titled",
                "LibrarySwitchWords.cancelFind.titled"},
    SOURCES: {"SourcesWords.searchAgain", "SourcesLook.close.titled", "request.subtitle", "title.titled", "notAsked.said",
              "Sources.searchingLine(search.release", "Sources.searchTakes", "notPicked", "Sources.nothingLosslessNote",
              "Sources.searchedLine(answer", "words"},
    PLAYLIST: {"PlaylistWords.needsAName", "PlaylistWords.sharedNote", "PlaylistWords.songsHeading.titled", "row.title",
               "row.artist"},
    PRESSINGS: {"row.label", "row.facts", "row.note", "row.heldLabel"},
    DOWNLOADS: {"DownloadWords.storageLimit", "DownloadWords.downloadOver", "chosen.name.titled", "chosen.note",
                "downloads.storageLimit.label.titled", "DownloadWords.nothingYetHeadline"},
    SETTINGS: {"setting.key", "Self.chosen(choices", "ServerSettings.locked"},
    PICKER: {"playlist.name", "PlaylistWords.newPlaylistRow.titled", "AlbumPageLines.loading"},
}


def test_every_word_is_as_it_was():
    for name, count in WORDS.items():
        words = drawn_words(name)
        assert len(words) == count, (name, len(words), sorted(words))
        for said in SAID.get(name, ()):
            assert said in words, (name, said)
