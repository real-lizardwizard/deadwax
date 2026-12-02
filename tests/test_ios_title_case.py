"""Title Case (notes/ios.md "Title Case (2 Dec)"): both apps draw their headings, buttons and menu items in title case,
made by Core's TitleCase from the words they already hold - the web's, in sentence case, which stay the source.

Read from the source, these hold:
- every Core word the apps title is in the committed was -> now table's list (TitleCaseTableTests.swift), so a titled
  string can't change without the table changing with it;
- each component that draws every box title, group heading, column heading or button of its kind titles once, and the
  ones that take a name say so (`asIs`), the name passed through TitleCase.named;
- a mark, a row's label and a placeholder are never titled, and neither is a name;
- sentence case where App Design ruled it (a menu's section title that reports a state, a link row worded as a
  statement), and the words VoiceOver says are left as they were;
- server settings' choices, which arrive from the server and can't be in the table, are titled where they're drawn.
"""

import re
from pathlib import Path

from tests.ios_swift import closer, code_only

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
    ("Mac/Components/MacColumnList.swift", "struct MacColumnList", "Text(columns[index].title.titled)"),
    # the column headings drawn by hand, outside MacColumnList: Requests', Search's and the Event log's
    ("Mac/Requests/MacRequestsPage.swift", "private func header(", "Text(RequestColumns.title(column).titled)"),
    ("Mac/Search/MacSearchPage.swift", "private func header(", "Text(SearchTable.title(column).titled)"),
    ("Mac/Manage/MacEventLogPage.swift", "private struct MacLogHeader", "Text(EventLog.columns[index].titled)"),
    ("Mac/Components/MacFolderTabs.swift", "struct MacFolderTabs", "Text(words(tab).titled)"),
    ("Phone/PhoneStrip.swift", "struct PhoneStrip", "Text(words(option).titled)"),
    ("Look/DWSegmented.swift", "struct DWSegmented", "Text(words(option).titled)"),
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
    ("Manage/ServerSettingsGroupScreen.swift", "struct ManageButtonWords", "Text(words.titled)"),
    ("Manage/ServerSettingsGroupScreen.swift", "struct ManageHeading", "Text(words.titled)"),
    ("You/DebugView.swift", "struct HoldoutGroup", "Text(legend.titled)"),
    ("You/DebugView.swift", "struct HoldoutWords", "Text(words.titled)"),
    ("You/DebugView.swift", "struct HoldoutUnavailable", "Text(title.titled)"),
    ("Artist/TopSongsSection.swift", "struct ArtistSectionHead", "Text(words.titled)"),
    ("Mac/Artist/MacArtistPage.swift", "func sectionHead<", "Text(words.titled)"),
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
        "Mac/Artist/MacArtistPage.swift": ["TitleCase.named(current) { ArtistManageWords.moveItem($0) }"],
        "Manage/PeopleSheets.swift": ["TitleCase.named(user) { People.resetTitle($0) }",
                                      "TitleCase.named(user) { People.removeButton($0) }"],
        "UpNext/UpNextScreen.swift": ["TitleCase.named(name) { QueuePageWords.heading(\"From \\($0)\"",
                                      "heading(Self.titledHeading(list.title))",
                                      "macHeading(Self.titledHeading(list.title))"],
        "Edit/TagsPages.swift": ["PhoneGroup(legend: tags.album.album.isEmpty ? tags.album.path : tags.album.album, "
                                 "asIs: true)"],
        "EQ/EQPagePieces.swift": ["TitleCase.named(tone) { String(words.dropLast(tone.count)) + $0 }",
                                  "guard let c, c.kind != .built, !(c.kind == .file && c.name.isEmpty) else "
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
    # a link row worded as a statement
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
    """U2: the row that reports a choice titles its value - the settings rows', the EQ filter row's, Info's
    Normalization and Gapless."""
    assert "Text(DownloadWords.over(choice, device: Platform.device).name.titled)" in read("Downloads/DownloadsScreen.swift")
    assert "Text(DownloadWords.over(choice, device: Platform.device).name.titled)" in \
        read("Mac/Settings/MacSettingsRoot.swift")
    assert "Text(Self.name(look).titled)" in read("You/PlaybackSection.swift")
    assert "Text(eq.nowShort)" in read("You/PlaybackSection.swift")
    eq = read("EQ/EQScreen.swift")
    assert "Text(type.titled)" in eq and "Text(EQWords.Advanced.type(f.kind).titled)" in eq
    assert "[AboutFactWords.normalization, AboutFactWords.gapless].contains($0.label) ? $0.value.titled : $0.value" \
        in read("Info/InfoView.swift")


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
