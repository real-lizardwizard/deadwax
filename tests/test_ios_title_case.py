"""Title Case (notes/ios.md "Title Case (2 Dec)"): both apps draw their headings, buttons and menu items in title case,
made by Core's TitleCase from the words they already hold - the web's, in sentence case, which stay the source.

Read from the source, these hold:
- every Core word the apps title is in the committed was -> now table's list (TitleCaseTableTests.swift), so a titled
  string can't change without the table changing with it;
- each component that draws every box title, group heading, column heading or button of its kind titles once, and the
  ones that take a name say so (`asIs`), the name passed through TitleCase.named;
- a mark, a row's label and a placeholder are never titled, and neither is a name;
- sentence case where App Design ruled it (a menu's section title that reports a state, Release's changeSummary link
  row worded as a statement) - but Album info's link rows, buttons, titled (its ruled table) - and the words VoiceOver
  says are left as they were;
- the apps' own titled words (written in the apps, not Core) are in the table too;
- server settings' choices, which arrive from the server and can't be in the table, are titled where they're drawn.
"""

import re
from pathlib import Path

from tests.ios_swift import closer, code_only, opener_before

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "ios" / "App"
CORE = ROOT / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
TABLE = ROOT / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "TitleCaseTableTests.swift"
FIXTURE = ROOT / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "words" / "titlecase.md"


def app_files() -> list[Path]:
    return sorted(APP.rglob("*.swift"))


def read(rel: str) -> str:
    return (APP / rel).read_text(encoding="utf-8")


def core_types() -> set[str]:
    """Every type Core declares at the top level, public or not."""
    names: set[str] = set()
    for path in CORE.rglob("*.swift"):
        for m in re.finditer(r"^(?:public\s+|internal\s+)?(?:final\s+)?(?:enum|struct|class|protocol)\s+(\w+)",
                             path.read_text(encoding="utf-8"), re.M):
            names.add(m.group(1))
    return names


# The components that draw every one of their kind titled, once - and what each titles: (file, struct or func, the
# drawing that titles). A change that drops one fails here.
TITLE_ONCE = [
    ("Phone/PhoneCard.swift", "struct PhoneGroup", "Text(asIs ? legend : legend.titled)"),
    ("Mac/Components/MacGroupBox.swift", "struct MacGroupBox", "Text(asIs ? legend : legend.titled)"),
    ("Player/MacPanels.swift", "struct DockGroup", "MacGroupBox(legend: legend, loud: loud, asIs: asIs)"),
    ("EQ/EQPagePieces.swift", "struct EQPageGroup", "DockGroup(legend: legend, asIs: asIs)"),
    ("EQ/EQPagePieces.swift", "struct EQPageGroup", "PhoneGroup(legend: legend, asIs: asIs)"),
    ("EQ/EQPagePieces.swift", "struct EQListHead", "Text(legend.titled)"),
    ("EQ/EQPagePieces.swift", "struct EQCheckedGroup", "Text(legend.titled)"),
    ("EQ/EQScreen.swift", "struct EQButtonWords", "Text(words.titled)"),
    #? (U6c-2) every list's column headings drawn by the shared header, where MacColumnList's header moved line for
    #? line (MacColumnHeader)
    ("Mac/Components/MacColumnHeader.swift", "struct MacColumnHeader", "Text(columns[index].title.titled)"),
    # the column headings drawn by hand, outside MacColumnList: the Event log's
    #? (U6c-1) Requests' no more: its table is on the shared list, its headings MacColumnList's (above), handed
    #? RequestColumns.title through MacListColumn - a titled site still (tests/fixtures/ios_titled_sites.txt)
    #? (U6c-2) and Search's no more: its strip is the shared header (above), handed SearchTable.title through
    #? MacListColumn - a titled site still, as Requests'
    ("Mac/Manage/MacEventLogPage.swift", "private struct MacLogHeader", "Text(EventLog.columns[index].titled)"),
    ("Mac/Components/MacFolderTabs.swift", "struct MacFolderTabs", "Text(words(tab).titled)"),
    ("Phone/PhoneStrip.swift", "struct PhoneStrip", "Text(words(option).titled)"),
    ("Look/DWSegmented.swift", "struct DWSegmented", "Text(words(option).titled)"),
    # (after review) what the Library's row measures for the switch is what DWSegmented draws
    ("Look/DWSegmented.swift", "struct DWSegmentedNeed", "Text(words[at].titled)"),
    ("Phone/PhoneTabItem.swift", "struct PhoneTabItem", "Text(words.titled)"),
    ("Phone/PhoneMeta.swift", "struct PhoneMetaLink", "Text(words.titled)"),
    ("Library/LibraryTiles.swift", "struct LibraryHeader", "Text(label.titled)"),
    ("Library/AlbumsScreen.swift", "struct PlaceGroup", "Text(title.titled)"),
    ("Library/AlbumsScreen.swift", "struct PlaceRow", "Text(label.titled)"),
    ("Shared/SheetLook.swift", "struct SheetButtonWords", "Text(text.titled)"),
    ("Requests/RequestCards.swift", "struct ButtonWords", "Text(words.titled)"),
    ("Downloads/DownloadsScreen.swift", "struct ButtonWords", "Text(words.titled)"),
    ("Downloads/DownloadsScreen.swift", "struct ListLegend", "Text(words.titled)"),
    ("Search/SearchScreen.swift", "struct SearchHeading", "Text(title.titled)"),
    ("Info/InfoView.swift", "struct InfoButtonWords", "Text(words.titled)"),
    ("Info/CreditsGroup.swift", "struct MacCreditHead", "Text(words.titled)"),
    ("Info/CreditsGroup.swift", "struct CreditsButtonWords", "Text(words.titled)"),
    ("Mac/Search/MacSearchPage.swift", "struct MacSearchGroupLine", "Text(title.titled)"),
    ("Manage/ServerSettingsScreen.swift", "struct GroupRow", "Text(label.titled)"),
    ("Manage/LibraryCareScreen.swift", "struct CollectionRow", "Text(title.titled)"),
    ("Manage/LibraryCareScreen.swift", "struct CareButtonWords", "Text(words.titled)"),
    ("Manage/ServerSettingsGroupScreen.swift", "struct ManageButtonWords", "Text(asIs ? words : words.titled)"),
    ("Manage/ServerSettingsGroupScreen.swift", "struct ManageWrapButton", ".help(asIs ? words : words.titled)"),
    ("Manage/ServerSettingsGroupScreen.swift", "struct ManageHeading", "Text(words.titled)"),
    ("You/DebugView.swift", "struct HoldoutGroup", "Text(asIs ? legend : legend.titled)"),
    ("You/DebugView.swift", "struct HoldoutGroup", "PhoneGroup(legend: legend, asIs: asIs)"),
    ("You/DebugView.swift", "struct HoldoutWords", "Text(words.titled)"),
    ("You/DebugView.swift", "struct HoldoutUnavailable", "Text(title.titled)"),
    ("Artist/TopSongsSection.swift", "struct ArtistSectionHead", "Text(words.titled)"),
    ("Mac/Artist/MacArtistPage.swift", "func sectionHead<", "Text(asIs ? words : words.titled)"),
    ("Search/GroupView.swift", "func heading(", "Text(words.titled)"),
    ("Root/MacSidebarView.swift", "func heading(", "Text(words.titled)"),
    ("Root/MacSidebarView.swift", "func foldHead(", "Text(words.titled)"),
    ("Root/MacSidebarView.swift", "func row(", "Text(words ?? MacSidebar.label(each).titled)"),
    ("Edit/ReleasePage.swift", "private func buttonWords(", "Text(words.titled)"),
    ("Get/StoreLineView.swift", "struct StoreActionButton","Button((phase == .busy ? words.busy : words.idle).titled"),
    ("EQ/EQNameAlert.swift", "struct EQNameSheet", ".navigationTitle(asked.title.titled)"),
    ("EQ/EQNameAlert.swift", "struct EQNameSheet", "Button(asked.cancel.titled"),
    ("EQ/EQNameAlert.swift", "struct EQNameSheet", "Text(asked.save.titled)"),
]

# The components that draw their words once and title them where they are called instead, because some callers pass a
# name: what each must still draw as it is given.
AS_GIVEN = [
    ("EQ/EQPagePieces.swift", "struct EQPageTitle", "Text(words)"),
    ("EQ/EQPagePieces.swift", "struct EQChoiceRow", "Text(name)"),
    ("Phone/PhoneTop.swift", "struct PhoneBack", "\\(words)"),
    ("Player/MacPanels.swift", "struct DockBack", "\\(words)"),
    ("Mac/Components/MacTitleStrip.swift", "struct MacTitleStrip", "Text(title)"),
]


def body(text: str, head: str) -> str:
    """The body of the struct or func whose declaration starts with `head`: from it to its block's close."""
    at = text.index(head)
    code = code_only(text)
    brace = code.index("{", at)
    if head.startswith("func "):
        # a func's signature may hold a closure's braces (`@ViewBuilder trailing: () -> T`): the body's brace follows
        # the signature's closing parenthesis
        paren = code.index("(", at)
        brace = code.index("{", closer(code, paren))
    return text[at:closer(code, brace) + 1]


def test_each_title_once_component_titles_its_words():
    for rel, head, drawn in TITLE_ONCE:
        assert drawn in body(read(rel), head), f"{rel} {head}: {drawn}"


def test_the_components_a_name_reaches_draw_it_as_given():
    for rel, head, drawn in AS_GIVEN:
        part = body(read(rel), head)
        assert drawn in part, f"{rel} {head}: {drawn}"
        assert ".titled" not in part and "TitleCase" not in part, f"{rel} {head} titles a name"


def test_a_name_reaches_a_template_byte_for_byte():
    """Where a titled template carries a name, TitleCase.named titles the template around it - and the groups that
    take a name say asIs, so they don't title it again."""
    sites = {
        "EQ/EQProfileScreen.swift": ["TitleCase.named(output.name) { EQWords.Profile.used($0) }",
                                     "TitleCase.named(output.name) { EQWords.Profile.use($0) }"],
        "EQ/EQCorrectionScreen.swift": ["EQPageGroup(legend: TitleCase.named(output.name) { EQWords.Picker.suggested($0) }, "
                                        "asIs: true)"],
        "Mac/Artist/MacArtistPage.swift": ["TitleCase.named(current) { ArtistManageWords.moveItem($0) }",
                                           # (A4b) the headings over what the artist's own search found
                                           "sectionHead(TitleCase.named(words) { ArtistFindWords.albumsFor($0) }, "
                                           "asIs: true)",
                                           "sectionHead(TitleCase.named(words) { ArtistFindWords.songsFor($0) }, "
                                           "asIs: true)"],
        "Manage/PeopleSheets.swift": ["TitleCase.named(user) { People.resetTitle($0) }",
                                      "TitleCase.named(user) { People.removeButton($0) }"],
        "UpNext/UpNextScreen.swift": ["TitleCase.named(name) { QueuePageWords.heading(\"From \\($0)\"",
                                      "heading(Self.titledHeading(list.title))",
                                      "macHeading(Self.titledHeading(list.title))"],
        "Edit/TagsPages.swift": ["PhoneGroup(legend: tags.album.album.isEmpty ? tags.album.path : tags.album.album, "
                                 "asIs: true)"],
        # (after review) a slot's legend: its name titled, what was found for it (a file's name) as it is
        "Artist/ArtistImagesSheet.swift": ["HoldoutGroup(legend: line.isEmpty ? slot.label.titled : "
                                           "\"\\(slot.label.titled) \\u{00B7} \\(line)\", asIs: true)"],
        # a setting's revert: the environment's value is the setting's, kept (ServerSettings.revertTitled)
        "Manage/ServerSettingsGroupScreen.swift": ["let drawn = ServerSettings.revertTitled(revert)",
                                                   "ManageWrapButton(size: .small, words: drawn, asIs: true, action:",
                                                   "ManageButtonWords(words: drawn, across: across, asIs: true)"],
        "EQ/EQShortWords.swift": ["TitleCase.named(tone) { String(words.dropLast(tone.count)) + $0 }"],
        "EQ/EQPagePieces.swift": ["guard let c, c.kind != .built, !(c.kind == .file && c.name.isEmpty) else "
                                  "{ return words.titled }"],
    }
    for rel, wanted in sites.items():
        text = read(rel)
        for each in wanted:
            assert each in text, f"{rel}: {each}"


# A name, read anywhere in the app: never followed by `.titled`.
NAMES = re.compile(r"(?<![.\w])(?:\w+\.)*(?:name|names|album|artist|filename|path|user|playlistName|shownName|"
                   r"pin\.label|title\s*\?\?\s*filename)\.titled\b")


# An option's name, not a person's or a record's: Download over's choice (DownloadWords.over(...).name, "Wi-Fi only"),
# titled on the pop-up's face where it names the option (U2) - each one where it is.
OPTION_NAMES = {
    "Downloads/DownloadsScreen.swift": ["chosen.name.titled"],
    "Mac/Settings/MacSettingsRoot.swift": ["over.name.titled"],
}


def test_no_name_is_titled():
    for path in app_files():
        code = code_only(path.read_text(encoding="utf-8"))
        rel = path.relative_to(APP).as_posix()
        hits = [m.group(0) for m in NAMES.finditer(code)]
        assert hits == OPTION_NAMES.get(rel, []), f"{rel}: {hits}"
    # and those two are Download over's options, each from DownloadWords.over
    assert "let chosen = DownloadWords.over(downloads.downloadOver, device: Platform.device)" in read(
        "Downloads/DownloadsScreen.swift")
    assert "let over = DownloadWords.over(downloads.downloadOver, device: Platform.device)" in read(
        "Mac/Settings/MacSettingsRoot.swift")
    # and the names the pages are titled with stay as they are
    assert ".navigationTitle(model.name)" in read("Album/AlbumView.swift")
    assert ".navigationTitle(model.name)" in read("Artist/ArtistView.swift")
    assert ".navigationTitle(model.name)" in read("Playlists/PlaylistView.swift")
    assert "Text(pin.label)" in read("Root/MacSidebarView.swift")
    assert "if let top, let name = named(top, playlists: playlists) { return name }" in read("Mac/Frame/MacPage.swift")


def test_marks_row_labels_and_placeholders_are_never_titled():
    # a mark ("In your library", "Chosen") is a chip's words: DWChip draws them as given
    chip = body((APP / "Look" / "DWChip.swift").read_text(encoding="utf-8"), "struct DWChip")
    assert ".titled" not in chip and "TitleCase" not in chip
    # and a mark's words are never titled where they're drawn: a pressing's "In your library" / "In the collection",
    # Whose's, an artist's "Not in your library"
    marks = re.compile(r"(?:\.heldLabel|\bWhose\.(?:heldLabel|heldPhrase|inYourLibrary|inTheCollection)(?:\([^()]*\))?|"
                       r"ArtistPageFacts\.Words\.notInYourLibrary)\.titled")
    for path in app_files():
        hit = marks.search(code_only(path.read_text(encoding="utf-8")))
        assert hit is None, f"{path.relative_to(APP)}: {hit.group(0)}"
    assert "Text(row.heldLabel)" in read("Search/PressingPickerSheet.swift")
    assert "DWChip(words: Whose.heldLabel(" in read("Mac/Artist/MacArtistPage.swift")
    assert "Text(ArtistPageFacts.Words.notInYourLibrary)" in read("Mac/Artist/MacArtistPage.swift")
    # a row's label: Info's and the dock's facts, the settings rows' labels
    assert "Text(label)" in body(read("Player/MacPanels.swift"), "struct DockFact")
    # (after review) In their folder now: a slot's name is the row's label, beside its file's name
    images = read("Artist/ArtistImagesSheet.swift")
    folder = images[images.index("HoldoutGroup(legend: ArtistManageWords.inFolder)"):]
    assert "Text(slot.label)\n" in folder[:folder.index("Text(preview.art[slot.kind]")]
    assert ".titled" not in body(read("Player/MacPanels.swift"), "struct DockFact")
    playback = read("You/PlaybackSection.swift")
    assert "TurntableWords.opensAs.titled" not in playback and "Normalization.title.titled" not in playback
    # a placeholder: no TextField's prompt, no search field's, is ever titled
    for path in app_files():
        code = code_only(path.read_text(encoding="utf-8"))
        for m in re.finditer(r"\b(?:TextField|SecureField)\s*\(|prompt:\s*Text\(|\.searchable\(", code):
            stretch = code[m.start():m.start() + 200].split("\n")[0]
            assert ".titled" not in stretch, f"{path.relative_to(APP)}: {stretch}"


def test_sentence_case_where_it_was_ruled():
    # a menu's section title that reports a state ("Downloaded with your library", the failure line)
    control = read("Downloads/DownloadControl.swift")
    assert "PlaylistDownloadWords.downloadedWith(name).titled" not in control
    assert "Section(AlbumDownloadMenu.title(state, songs: songs, album: album, downloads: downloads, server: server))" \
        in read("Mac/Album/MacAlbumPage.swift")
    # Release's link row worded as a statement
    release = read("Edit/ReleasePage.swift")
    assert "RetagWords.changeSummary(" in release and "changeSummary(plan).titled" not in release
    # a question, even as a page title or a button
    assert ".navigationTitle(ArtistManageWords.whoTitle)" in read("Artist/ArtistMoveSheet.swift")
    assert ".navigationTitle(People.removeTitle(user))" in read("Manage/PeopleSheets.swift")


def test_the_words_voiceover_says_are_unchanged():
    """U1: the menu says "Repeat Off"; the announcement of the same words isn't touched - nor any spoken label."""
    for path in app_files():
        code = code_only(path.read_text(encoding="utf-8"))
        for m in re.finditer(r"\.accessibility(?:Label|Value|Hint)\(|Notice\.announce\(|\.announce\(", code):
            stretch = code[m.start():closer(code, code.index("(", m.start())) + 1]
            assert ".titled" not in stretch and "TitleCase" not in stretch, f"{path.relative_to(APP)}: {stretch}"


def test_server_settings_choices_are_titled_where_drawn():
    """They arrive from the server, so the table can't hold them: the function is applied at their role."""
    group = read("Manage/ServerSettingsGroupScreen.swift")
    assert "DWPopUp(words: Self.chosen(choices, value: row.value).titled)" in group
    assert group.count("Text(choice.label.titled)") == 2
    assert "Text(Self.chosen(choices, value: row.value).titled)" in group
    assert "server settings' choices" in FIXTURE.read_text(encoding="utf-8")


def test_reporting_rows_values_are_titled():
    """U2: the row that reports a choice titles its value - the settings rows', the EQ filter row's. (Not Info's facts:
    see test_infos_fact_values_are_drawn_as_core_holds_them.)"""
    assert "Text(DownloadWords.over(choice, device: Platform.device).name.titled)" in read("Downloads/DownloadsScreen.swift")
    assert "Text(DownloadWords.over(choice, device: Platform.device).name.titled)" in \
        read("Mac/Settings/MacSettingsRoot.swift")
    assert "Text(Self.name(look).titled)" in read("You/PlaybackSection.swift")
    assert "Text(eq.nowShort)" in read("You/PlaybackSection.swift")
    eq = read("EQ/EQScreen.swift")
    assert "Text(type.titled)" in eq and "Text(EQWords.Advanced.type(f.kind).titled)" in eq


def test_infos_fact_values_are_drawn_as_core_holds_them():
    """App Design's correction (2 Dec): a value in Info's fact rows is never titled - Normalization's says what happened
    to this song ("Not this time - the album hasn't been measured yet"), a statement, not the option's name. The sound
    rows go to the page as LevelWords made them, every fact row draws its value as given, and nothing in Info titles a
    value; Settings' own Normalization row, the option's name alone, stays titled."""
    info = read("Info/InfoView.swift")
    assert "            .map { InfoRow(label: $0.label, value: $0.value) }\n" in info
    assert not re.search(r"value[\w.]*\.titled|\.titled\s*:\s*\$0\.value", info)
    for rel in ("Info/InfoView.swift", "Info/InfoDetails.swift", "Info/SongInfo.swift"):
        assert not re.search(r"\bvalue\b[^\n]*\.titled", code_only(read(rel))), rel
    assert "LevelWords.about" not in TABLE.read_text(encoding="utf-8")
    assert "| LevelWords.about |" not in FIXTURE.read_text(encoding="utf-8")
    # Settings' Normalization: the option's name alone, titled where it names the option
    assert re.search(r"ForEach\(Normalization\.allCases[^}]*?Text\(choice\.label\.titled\)\.tag\(choice\)",
                     read("You/PlaybackSection.swift"))
    assert "| Normalization.label | By album | By Album |" in FIXTURE.read_text(encoding="utf-8")


def test_album_infos_link_rows_are_titled_and_its_facts_labels_are_not():
    """App Design's ruled table: "This Pressing on MusicBrainz / Every Pressing on MusicBrainz (link rows)" - a row that
    only goes somewhere is a button, titled on both devices; a fact's label beside them stays as it is."""
    view = read("Album/AlbumInfoView.swift")
    for head in ("private func macRow(", "private func phoneRow("):
        part = body(view, head)
        link = part[part.index("case .link:"):]
        assert "Text(row.label.titled)" in link, head
        assert part[:part.index("case .link:")].count(".titled") == 0, head
    assert view.count("row.label.titled") == 2
    assert "DockFact(label: row.label, value: row.value, note: note, loud: loud)" in view
    assert "PhoneKV(label: row.label, value: row.value)" in view
    table = FIXTURE.read_text(encoding="utf-8")
    assert "| AlbumInfoRow.label (.link) | This pressing on MusicBrainz | This Pressing on MusicBrainz |" in table
    assert "| AlbumInfoRow.label (.link) | Every pressing on MusicBrainz | Every Pressing on MusicBrainz |" in table
    assert "AlbumInfo.musicBrainz(" in TABLE.read_text(encoding="utf-8")


def swift_string(raw: str) -> str:
    """A Swift literal's text as drawn: its \\u{...} escapes made characters."""
    return re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m.group(1), 16)), raw)


def app_enum_words() -> dict[str, str]:
    """The apps' own word enums' stored words (MacPeopleWords.person, PeopleRevert.label...): `Type.member` -> words."""
    found: dict[str, str] = {}
    for path in app_files():
        text = path.read_text(encoding="utf-8")
        code = code_only(text)
        for m in re.finditer(r"^\s*(?:private\s+|fileprivate\s+)?enum\s+(\w+)[^{\n]*\{", code, re.M):
            inside = text[m.end():closer(code, m.end() - 1)]
            for w in re.finditer(r'static let (\w+) = "((?:[^"\\]|\\.)*)"', inside):
                found[f"{m.group(1)}.{w.group(1)}"] = swift_string(w.group(2))
    return found


# Words the apps title that aren't a word of their own: a template's pieces, made whole elsewhere in the table
# (QueuePageWords.heading), and a mark that isn't a word.
NOT_OWN_WORDS = {", again", "\u2026"}


def test_the_apps_own_titled_words_are_in_the_table():
    """(After review) The table shows every titled string it can: the apps' own literals they title (or hand a
    title-once component) and their own word enums', each in its was column - DebugView's, ServerAddressView's, the
    Mac's People's - so a change to one of them changes the table with it."""
    table = FIXTURE.read_text(encoding="utf-8")
    was = {row.split(" | ")[1].replace("\\|", "|") for row in table.splitlines() if row.startswith("| ") and
           " | " in row[2:]}
    own = app_enum_words()
    missing = []
    for path in app_files():
        raw = path.read_text(encoding="utf-8")
        code = code_only(raw)
        rel = path.relative_to(APP).as_posix()
        spans = []
        for m in re.finditer(r"\.titled\b", code):
            spans.append((m.start() - len(receiver(code, m.start())), m.start()))
        for m in CALLS.finditer(code):
            spans.append((m.end(), m.end() + len(argument(code, m.end()))))
        for a, b in spans:
            for lit in re.finditer(r'"((?:[^"\\]|\\.)*)"', raw[a:b]):
                words = swift_string(lit.group(1))
                if "\\(" in lit.group(1) or not any(c.isalpha() for c in words) or words in NOT_OWN_WORDS:
                    continue
                if words not in was:
                    missing.append(f"{rel}: {words}")
            for ref in re.finditer(r"(?<![\w.])([A-Z]\w*\.\w+)", code[a:b]):
                if ref.group(1) in own and own[ref.group(1)] not in was:
                    missing.append(f"{rel}: {ref.group(1)} ({own[ref.group(1)]})")
    assert not missing, "\n".join(missing)
    # the interpolated ones, listed by hand with a sample
    assert "| App: DebugView | Download all 3 | Download All 3 |" in table
    assert '"Download all \\(model.testSongs.count)"' in read("You/DebugView.swift")
    assert 'Button("\\(People.addTitle)\\u{2026}".titled)' in read("Mac/Manage/MacPeoplePage.swift")
    assert 'Button("\\(YouWords.debug)\\u{2026}".titled)' in read("Mac/Settings/MacSettingsRoot.swift")


def table_words(name: str) -> list[str]:
    """One entry's was column, in the table's order."""
    return [row.split(" | ")[1] for row in FIXTURE.read_text(encoding="utf-8").splitlines()
            if row.startswith(f"| {name} | ")]


def test_the_lists_the_table_holds_as_written_are_what_makes_them():
    """(After review) The table's few lists written out rather than made by Core: the server's artist image slots and
    written credits, Info's Debug legends, Requests' bare Cancel and Leave - each held to what makes it."""
    import inspect

    from src.artists import KIND_LABELS
    from src.credits import writing

    assert table_words("ArtistImageKind.label (the server's)") == list(KIND_LABELS.values())
    written = table_words("CreditsLine.label (the server's written lines)")
    assert len(written) == 3 and set(written) == set(re.findall(r'"(\w+ by)"', inspect.getsource(writing)))
    info = (CORE / "Info.swift").read_text(encoding="utf-8")
    sections = info[info.index("public static func sections(song:"):]
    assert table_words("InfoDebug.sections (titles)")[:2] == re.findall(r'InfoSection\(title: "([^"]+)"',
                                                                        sections[:sections.index("\n    }\n")])
    assert 'private static let sentTitle = "Sent to this device"' in read("Info/InfoView.swift")
    assert table_words("RequestColumns.cancel") == ["Cancel", "Leave"]
    assert 'public static func cancel(_ row: RequestRow) -> String { row.cancelWords.leaves ? "Leave" : "Cancel" }' \
        in (CORE / "RequestFilter.swift").read_text(encoding="utf-8")


def test_the_queues_album_rule_reads_cores_title_not_the_drawn_heading():
    """App Design's ask: the Queue's rule - under an album's own heading ("From …") a row's line is its artist alone
    (QueuePageWords.artistAlone, the queue's covers') - decides by `title.hasPrefix("From ")`, Core's words. The
    heading is drawn titled ("Next from …", made by titledHeading); the rule must be handed the list's own title,
    untouched, once for both devices - fed the drawn heading, it would silently stop.
    QueueTimeLeftTests.theRuleStillFiresUnderATitledHeading holds the rule itself."""
    screen = code_only(read("UpNext/UpNextScreen.swift"))
    rule = re.findall(r"QueuePageWords\.(?:showsLines|artistAlone)\(([^()]*)\)", screen)
    assert rule == ["$0.rows, title: $0.title"], rule
    assert "let alone = split.list.map { QueuePageWords.artistAlone($0.rows, title: $0.title) } ?? false" in screen
    # both devices' album rows take that answer, under the heading drawn from the same list's title
    assert screen.count("rows(whole.rows, part: 0..<own, artistAlone: alone)") == 2
    assert re.findall(r"\b(heading|macHeading)\(Self\.titledHeading\(list\.title\)\)", screen) == ["heading", "macHeading"]
    # nothing else hands the rule a title, and the rule itself reads Core's prefix
    for path in app_files():
        text = code_only(path.read_text(encoding="utf-8"))
        assert "showsLines(" not in text, path.relative_to(APP)
        if path.name != "UpNextScreen.swift":
            assert "QueuePageWords.artistAlone(" not in text, path.relative_to(APP)
    core = (CORE / "QueueTimeLeft.swift").read_text(encoding="utf-8")
    assert re.search(r'guard title\.hasPrefix\("From "\)', core)


# ---- the table: every Core word the apps title is in it

# The title-once components' words parameters, and the drawings whose argument is titled in the component.
CALLS = re.compile(
    r"\b(?:PhoneGroup|MacGroupBox|DockGroup|EQPageGroup|EQListHead|EQCheckedGroup|HoldoutGroup)\s*\(\s*legend:"
    r"|\b(?:ArtistSectionHead|ListLegend|MacCreditHead|ManageHeading|ButtonWords|CareButtonWords|ManageButtonWords|"
    r"InfoButtonWords|CreditsButtonWords|EQButtonWords|PhoneMetaLink|PhoneTabItem|foldHead|ManageWrapButton)\s*\("
    r"(?:[^()]*?\bwords:)?"
    r"|\b(?:SearchHeading|MacSearchGroupLine|PlaceGroup|CollectionRow|HoldoutUnavailable|MacListColumn)\s*\(\s*title:"
    r"|\b(?:LibraryHeader|PlaceRow|GroupRow)\s*\((?:[^()]*?\blabel:)"
    r"|\b(?:SheetButtonWords|HoldoutWords)\s*\("
    r"|\bEQNameAsk\s*\(|\bsectionHead\s*\(|\bheading\s*\(|\bmacHeading\s*\(|\bbuttonWords\s*\("
)


def receiver(code: str, dot: int) -> str:
    """The expression `.titled` at `dot` is called on: a chain of names, calls and subscripts, or a bracketed whole."""
    i = dot
    while True:
        j = i - 1
        if j >= 0 and code[j] == '"':
            # a string literal (its words blanked in code_only, its interpolations kept): back to its opening quote
            depth = 0
            for k in range(j - 1, -1, -1):
                if code[k] == ")":
                    depth += 1
                elif code[k] == "(":
                    depth -= 1
                elif code[k] == '"' and depth == 0:
                    return code[k:dot]
            return code[j:dot]
        if j >= 0 and code[j] in ")]":
            depth = 0
            for k in range(j, -1, -1):
                if code[k] in ")]":
                    depth += 1
                elif code[k] in "([":
                    depth -= 1
                    if depth == 0:
                        break
            i = k
            if i > 0 and (code[i - 1].isalnum() or code[i - 1] in "_?!"):
                continue
            return code[i:dot]
        m = re.search(r"[A-Za-z_][\w]*[?!]?$", code[:i])
        if not m:
            return code[i:dot]
        i = m.start()
        if i > 0 and code[i - 1] == ".":
            i -= 1
            continue
        return code[i:dot]


def argument(code: str, start: int) -> str:
    """From `start` (just after a call's `(` or a label's `:`) to the argument's end: the next top-level `,` or `)`."""
    depth = 0
    for k in range(start, len(code)):
        c = code[k]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                return code[start:k]
            depth -= 1
        elif c == "," and depth == 0:
            return code[start:k]
    return code[start:]


def titled_paths() -> dict[str, list[str]]:
    """Every path into Core the apps title - `Type.member`, or `Type.Inner.member` - and where."""
    types = core_types()
    found: dict[str, list[str]] = {}

    def note(expr: str, where: str) -> None:
        for m in re.finditer(r"(?<![\w.])([A-Z]\w*(?:\.[A-Za-z_]\w*)+)", expr):
            parts = m.group(1).split(".")
            if parts[0] not in types:
                continue
            # the member: up to the first lower-case segment (a type's nested types are part of it)
            for n, seg in enumerate(parts):
                if seg[0].islower():
                    path = ".".join(parts[:n + 1])
                    break
            else:
                continue
            found.setdefault(path, []).append(where)

    for path in app_files():
        text = path.read_text(encoding="utf-8")
        code = code_only(text)
        rel = str(path.relative_to(APP))
        for m in re.finditer(r"\.titled\b", code):
            note(receiver(code, m.start()), f"{rel}:{code.count(chr(10), 0, m.start()) + 1}")
        for m in re.finditer(r"TitleCase\.named\(", code):
            close = closer(code, m.end() - 1)
            brace = code.find("{", close)
            if brace != -1 and code[close + 1:brace].strip() == "":
                note(code[brace:closer(code, brace) + 1], f"{rel}:{code.count(chr(10), 0, m.start()) + 1}")
        for m in CALLS.finditer(code):
            note(argument(code, m.end()), f"{rel}:{code.count(chr(10), 0, m.start()) + 1}")
    return found


def table_names() -> set[str]:
    """The paths the table's list names: each entry's first string, up to a call's bracket."""
    code = TABLE.read_text(encoding="utf-8")
    names = set()
    for m in re.finditer(r'^\s*\("([A-Z][^"(]*)', code, re.M):
        names.add(m.group(1))
    return names


# Paths the apps title that are not words: a type's static used only to choose (a case, a device), or a word the
# table can't hold because it is a name or the server's.
NOT_WORDS = {"Platform.device", "Platform.mac", "ServerSettings.connectionsGroup", "TitleCase.named", "EditAlbumPage.ticked"}


def test_every_titled_core_word_is_in_the_table():
    names = table_names()
    missing = {p: w for p, w in titled_paths().items() if p not in names and p not in NOT_WORDS}
    assert not missing, "\n".join(f"{p}  ({', '.join(w[:2])})" for p, w in sorted(missing.items()))


def test_the_table_is_committed():
    text = FIXTURE.read_text(encoding="utf-8")
    assert text.startswith("# Title Case: was -> now")
    assert "| Lossless only | Lossless Only |" in text
    assert "| Repeat off | Repeat Off |" in text


# ---- (After review) every titled site, listed: a titling that goes missing fails, wherever its words come from

SITES = ROOT / "tests" / "fixtures" / "ios_titled_sites.txt"

# The apps' own helpers that title their words, or hand them to a component that does: file -> (name, the words'
# label, None for the first argument). A call of one is a titled site like a component's.
HELPERS = {
    "Search/GroupView.swift": [("heading", None)],
    "Edit/ReleasePage.swift": [("buttonWords", None), ("side", "label")],
    "Mac/Artist/MacArtistPage.swift": [("sectionHead", None)],
    "Root/MacSidebarView.swift": [("heading", None), ("foldHead", "words")],
    "EQ/EQPresetsScreen.swift": [("group", None)],
    "Mac/Manage/MacNeedsALook.swift": [("popUp", "words")],
    #? (U6c-1) Requests' groupLine gone with its own table: its headings titled once as its lines are made
    #? (MacRequestsPage.headed, a `.titled` site), MacColumnList drawing them as given
    "Artist/ArtistImagesSheet.swift": [("AnotherPictureLink", "words")],
}

# The components that title what they're handed (TITLE_ONCE's), called anywhere: the words' argument follows.
COMPONENT_CALLS = re.compile(
    r"(?<![\w.])(?:PhoneGroup|MacGroupBox|DockGroup|EQPageGroup|EQListHead|EQCheckedGroup|HoldoutGroup)\s*\(\s*legend:"
    r"|(?<![\w.])(?:ArtistSectionHead|ListLegend|MacCreditHead|ManageHeading|ButtonWords|CareButtonWords|"
    r"ManageButtonWords|InfoButtonWords|CreditsButtonWords|EQButtonWords|PhoneMetaLink|PhoneTabItem|ManageWrapButton)"
    r"\s*\((?:[^()]*?\bwords:)?"
    r"|(?<![\w.])(?:SearchHeading|MacSearchGroupLine|PlaceGroup|CollectionRow|HoldoutUnavailable|MacListColumn)\s*\("
    r"\s*title:"
    r"|(?<![\w.])(?:LibraryHeader|PlaceRow|GroupRow)\s*\((?:[^()]*?\blabel:)"
    r"|(?<![\w.])(?:SheetButtonWords|HoldoutWords|EQNameAsk)\s*\("
)


def declared(code: str, at: int) -> bool:
    """Whether the name at `at` is being declared (`func heading(`), not called."""
    return re.search(r"\bfunc\s+$", code[:at]) is not None


def titled_sites() -> list[tuple[str, str, int]]:
    """Every place the apps title words, with the words as written: (file, words, where in the file). A `.titled`'s
    receiver; TitleCase's own calls, and Core's that title (`revertTitled`, a page's `titledHeading`); and the words
    handed to a component or a helper that titles them."""
    found = []
    for path in app_files():
        raw = path.read_text(encoding="utf-8")
        code = code_only(raw)
        rel = path.relative_to(APP).as_posix()

        def add(a: int, b: int) -> None:
            found.append((rel, re.sub(r"\s+", " ", raw[a:b]).strip(), a))

        for m in re.finditer(r"\.titled\b", code):
            r = receiver(code, m.start())
            if r == "self":  # a view's own `titled` flag, not the function
                continue
            add(m.start() - len(r), m.start())
        for m in re.finditer(r"\bTitleCase\.\w+\(", code):
            close = closer(code, m.end() - 1)
            brace = code.find("{", close)
            end = closer(code, brace) + 1 if brace != -1 and code[close + 1:brace].strip() == "" else close + 1
            add(m.end(), end)
        for m in re.finditer(r"(?<![\w.])(?:\w+\.)*(?:\w*[a-z]Titled\w*|titled\w+)\(", code):
            if not declared(code, m.start()):
                add(m.end(), closer(code, m.end() - 1))
        for m in COMPONENT_CALLS.finditer(code):
            if m.group(0).startswith("EQNameAsk"):  # its title, its Cancel and its Save: the whole ask
                add(m.end(), closer(code, m.end() - 1))
            else:
                add(m.end(), m.end() + len(argument(code, m.end())))
        for name, label in HELPERS.get(rel, []):
            for m in re.finditer(rf"(?<![\w.]){name}\s*\(", code):
                if declared(code, m.start()):
                    continue
                start = m.end()
                if label:
                    at = re.compile(rf"\b{label}:").search(code, start, closer(code, m.end() - 1))
                    start = at.end()
                add(start, start + len(argument(code, start)))
    return found


def spans(rel: str, heads: list[str]) -> list[tuple[int, int]]:
    """Where each struct's or func's body is in the file - every declaration of a func of that name."""
    text = read(rel)
    out = []
    for head in heads:
        for m in re.finditer(re.escape(head) + (r"\b" if head[-1].isalnum() else ""), text):
            part = body(text[m.start():], head)
            out.append((m.start(), m.start() + len(part)))
    return out


def table_rows() -> tuple[set[str], set[str]]:
    """The table's entry names (its first column) and its was column."""
    names, was = set(), set()
    for row in FIXTURE.read_text(encoding="utf-8").splitlines():
        if row.startswith("| ") and not row.startswith("| word |") and not row.startswith("| ---"):
            cells = re.split(r"(?<!\\) \| ", row[2:-2])
            names.add(cells[0])
            was.add(cells[1].replace("\\|", "|"))
    return names, was


def own_source(rel: str, words: str, at: int, names: set[str], was: set[str], own: dict[str, str]) -> str | None:
    """Where the table holds a site's words, when the source shows it: its Core name, its words, or the component
    or helper whose own words they are (titled for every caller, each caller a site of its own)."""
    for path in re.findall(r"(?<![\w.])([A-Z]\w*(?:\.[A-Za-z_]\w*)+)", words):
        parts = path.split(".")
        for n, seg in enumerate(parts):
            if seg[0].islower():
                if ".".join(parts[:n + 1]) in names:
                    return f"table: {'.'.join(parts[:n + 1])}"
                break
    for lit in re.finditer(r'"((?:[^"\\]|\\.)*)"', words):
        if swift_string(lit.group(1)) in was:
            return f"words: {swift_string(lit.group(1))}"
    for ref in re.findall(r"(?<![\w.])([A-Z]\w*\.\w+)", words):
        if own.get(ref) in was:
            return f"words: {own[ref]}"
    if any(a <= at < b for a, b in spans(rel, [head for file, head, _ in TITLE_ONCE if file == rel])):
        return "component"
    if any(a <= at < b for a, b in spans(rel, [f"{kind} {name}" for name, _ in HELPERS.get(rel, [])
                                               for kind in ("func", "struct")])):
        return "helper"
    # no words at all: a group with no legend, a column with no heading
    if words in ("nil", '""') or re.fullmatch(r"[A-Z]\w*(?:\.\w+)+", words) and re.search(
            rf'static let {words.rsplit(".", 1)[1]} = ""', "".join(p.read_text(encoding="utf-8")
                                                                   for p in CORE.rglob("*.swift"))):
        return "empty"
    return None


def listed_sites() -> list[tuple[str, str, str]]:
    out = []
    for line in SITES.read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            rel, rest = line.split(" | ", 1)
            words, source = rest.rsplit(" | ", 1)
            out.append((rel, words, source))
    return out


def test_every_titled_site_is_listed_with_where_the_table_holds_it():
    """(After review) The committed list (tests/fixtures/ios_titled_sites.txt) names every place the apps title words
    - by `.titled`, by TitleCase, or by handing them to a title-once component or helper - and where the was -> now
    table holds them. A titling that goes missing leaves a listed site the source no longer has, whether its words
    were a Core constant, a local or an instance's; a new one is a site not listed yet. `DEADWAX_TITLED_SITES_WRITE=1`
    writes the list again, keeping each hand-given source and marking a new site's `?`."""
    import os
    from collections import Counter

    names, was = table_rows()
    own = app_enum_words()
    found = titled_sites()
    if os.environ.get("DEADWAX_TITLED_SITES_WRITE") == "1":
        kept: dict[tuple[str, str], list[str]] = {}
        for rel, words, source in listed_sites() if SITES.exists() else []:
            kept.setdefault((rel, words), []).append(source)
        lines = []
        for rel, words, at in found:
            source = own_source(rel, words, at, names, was, own)
            hand = kept.get((rel, words), [])
            if source is None:
                source = next((s for s in hand if not s.startswith(("component", "helper"))), "?")
            lines.append(f"{rel} | {words} | {source}")
        head = SITES.read_text(encoding="utf-8").split("\n\n", 1)[0] if SITES.exists() else "#"
        SITES.write_text(head + "\n\n" + "\n".join(sorted(lines)) + "\n", encoding="utf-8")
    listed = listed_sites()
    gone = Counter((r, w) for r, w, _ in listed) - Counter((r, w) for r, w, _ in found)
    new = Counter((r, w) for r, w, _ in found) - Counter((r, w) for r, w, _ in listed)
    assert not gone, "listed as titled, no longer titled in the source:\n" + "\n".join(f"{r}: {w}" for r, w in gone)
    assert not new, "titled in the source, not listed:\n" + "\n".join(f"{r}: {w}" for r, w in new)
    # each site's source: the one its source shows, else one given by hand that the table holds - matched site by site
    # among the sources listed for the same words in the same file
    header = FIXTURE.read_text(encoding="utf-8").split("| word |")[0]

    def holds(rel: str, at: int, source: str) -> bool:
        if source.startswith("table: "):
            # one entry, or each the words can come from
            return all(name in names for name in source[len("table: "):].split(", "))
        if source.startswith("words: "):
            return source[len("words: "):] in was
        if source.startswith("left out: "):
            return source[len("left out: "):] in header
        if source == "as is":
            # the component is told the words are drawn as given
            code = code_only(read(rel))
            call = opener_before(code, at, "(")
            return re.search(r"\basIs:\s*true\b", code[call:closer(code, call) + 1]) is not None
        return False

    pool: dict[tuple[str, str], list[str]] = {}
    for rel, words, source in listed:
        pool.setdefault((rel, words), []).append(source)
    wrong = []
    shown = [(rel, words, at, own_source(rel, words, at, names, was, own)) for rel, words, at in found]
    for rel, words, at, source in shown:
        if source is not None:
            if source in pool[(rel, words)]:
                pool[(rel, words)].remove(source)
            else:
                wrong.append(f"{rel}: {words} -> listed {pool[(rel, words)]}, the source shows {source}")
    for rel, words, at, source in shown:
        if source is None:
            given = next((s for s in pool[(rel, words)] if holds(rel, at, s)), None)
            if given is None:
                wrong.append(f"{rel}: {words} -> {pool[(rel, words)]}: none the table holds")
            else:
                pool[(rel, words)].remove(given)
    assert not wrong, "\n".join(wrong)
