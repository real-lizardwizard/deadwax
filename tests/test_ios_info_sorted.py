"""
Info, sorted (2 Dec - notes/ios.md "Info, sorted (2 Dec)"; App Design's deadwax-plans/info-build.md, drawn as
iInfoSorted.dc.html and MacInfoHeads.dc.html, with dw.css's `.dw.loud` and its last rules for `.kv .mono`). James, 1
Dec: "the info in "about" could be organized a bit better overall, it's not easy to find what i'm looking for"; of the
Mac's, "can we make the titles more distinct from the text?"; and "why is the body text two different fonts?" - "Yes,
one typeface". Three pieces, each held here as the code draws it (Core's own rules are InfoSortedTests'):

  - Info's order, phone and Mac: the song's row; About or Debug; Go to album and Go to artist, moved up; Credits; The
    song (Written by only when the credits give no writers); The album, then Album info; Sound; an admin's On the
    server. The Mac's head has no facts line, and its Album info is The album's.
  - The Mac's Info headings loud (`.dw.loud`, Info's boxes alone), each size one named value tied to dw.css here; the
    phone's group headings white at 16 with more room above.
  - A fact row has one typeface: every value in the words' face but a path's - and the readouts that stand alone or
    line up (the player's times, a track list's columns, the queue's lengths, the status bar, the event log) as they
    were.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
DW = IOS / "design" / "dw.css"
INFO = APP / "Info" / "InfoView.swift"
CREDITS = APP / "Info" / "CreditsGroup.swift"
ALBUM_INFO = APP / "Album" / "AlbumInfoView.swift"
MAC_ALBUM = APP / "Mac" / "Album" / "MacAlbumPage.swift"
PANELS = APP / "Player" / "MacPanels.swift"
BOX = APP / "Mac" / "Components" / "MacGroupBox.swift"
PHONE_CARD = APP / "Phone" / "PhoneCard.swift"
TYPEFACE = APP / "Shared" / "Typeface.swift"
PALETTE = APP / "Look" / "DWPalette.swift"
DEBUG = APP / "You" / "DebugView.swift"
ABOUT = CORE / "About.swift"
INFO_CORE = CORE / "Info.swift"
ALBUM_INFO_CORE = CORE / "AlbumInfo.swift"
MAC_FACTS = CORE / "MacAlbumFacts.swift"
CREDITS_CORE = CORE / "Credits.swift"
DWLOOK = CORE / "DWLook.swift"
#? the files that draw Info: the only ones a box, a group or a fact may be loud in
LOUD_FILES = {INFO, CREDITS}


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_info_sorted_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def code(path: Path) -> str:
    """The source with its comments blanked, its literals kept."""
    return reader.views(path.read_text(encoding="utf-8"))[0]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def block(text: str, opening: int) -> str:
    """What the brace at `opening` holds, up to its partner."""
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[opening + 1:index]
    raise AssertionError("unbalanced braces")


def member(text: str, declaration: str) -> str:
    """A declaration and its body, from `declaration` to its closing brace."""
    start = text.index(declaration)
    opening = text.index("{", start)
    return text[start:opening] + "{" + block(text, opening) + "}"


def inside(text: str, opening: str) -> str:
    """What the braces after `opening` hold."""
    return block(text, text.index("{", text.index(opening)))


def in_order(text: str, pieces: list[str]) -> None:
    """Each piece once, each after the one before."""
    at = -1
    for piece in pieces:
        assert text.count(piece) == 1, (piece, text.count(piece))
        index = text.index(piece)
        assert index > at, f"{piece!r} is out of order"
        at = index


def calls(text: str, name: str) -> list[str]:
    """Each call of `name(` in `text`: its arguments, to its closing parenthesis."""
    found = []
    for match in re.finditer(rf"(?<![\w.]){re.escape(name)}\(", text):
        depth = 0
        for end in range(match.end() - 1, len(text)):
            depth += {"(": 1, ")": -1}.get(text[end], 0)
            if depth == 0:
                break
        found.append(text[match.end():end])
    return found


def dw_rules() -> list[tuple[list[str], dict[str, str]]]:
    text = re.sub(r"/\*.*?\*/", "", DW.read_text(encoding="utf-8"), flags=re.S)
    found = []
    for match in re.finditer(r"([^{}]+)\{([^{}]*)\}", text):
        selectors = [part.strip() for part in match.group(1).split(",")]
        declarations = {}
        for declaration in match.group(2).split(";"):
            if ":" in declaration:
                name, _, value = declaration.partition(":")
                declarations[name.strip()] = value.strip()
        found.append((selectors, declarations))
    return found


def dw(selector: str) -> dict[str, str]:
    """Every declaration of exactly `selector` in dw.css, later ones winning."""
    merged: dict[str, str] = {}
    for selectors, declarations in dw_rules():
        if selector in selectors:
            merged.update(declarations)
    assert merged, f"dw.css has no {selector}"
    return merged


def px(value: str) -> float:
    assert value.endswith("px"), value
    return float(value[:-2])


def mac_sizes() -> dict[str, float]:
    text = code(TYPEFACE)
    mac = text[text.index("    enum Mac {"):]
    return {name: float(points) for name, points in
            re.findall(r"case (\w+) = ([0-9.]+)\n", mac[mac.index("enum Size"):mac.index("static func text")])}


# ----------------------------------------------------------------------------- the order

PHONE_ORDER = [
    "goes(entry, card: card,",
    "InfoGroups {",
    "PhoneCreditsGroup(state: state,",
    "PhoneGroup(legend: AboutFactWords.theSong, loud: true) {",
    "ForEach(mine, id: \\.label)",
    "PhoneGroup(legend: AboutFactWords.theAlbum, loud: true) {",
    "ForEach(facts.album, id: \\.label)",
    "NavigationLink(value: AlbumInfoPush(album: album)) {",
    "PhoneGroup(legend: AboutFactWords.sound, loud: true) {",
    "ForEach(facts.sound(soundRows(entry), playsFrom: playsFrom(track.id)), id: \\.label)",
    "if about == nil { InfoEQRow() }",
    "if !facts.server.isEmpty {",
    "PhoneGroup(legend: AboutFactWords.onTheServer, loud: true) {",
    "ForEach(facts.server, id: \\.label)",
]

MAC_ORDER = [
    "Button(AboutFactWords.goToAlbum.titled)",
    "Button(AboutFactWords.goToArtist.titled)",
    "MacCreditsGroup(state: state,",
    "DockGroup(legend: AboutFactWords.theSong, loud: true) {",
    "ForEach(mine, id: \\.label)",
    "DockGroup(legend: AboutFactWords.theAlbum, loud: true) {",
    "ForEach(facts.album, id: \\.label)",
    "NavigationLink(value: AlbumInfoPush(album: album)) {",
    "DockGroup(legend: AboutFactWords.sound, loud: true) {",
    "ForEach(facts.sound(soundRows(entry), playsFrom: playsFrom(track.id)), id: \\.label)",
    "if about == nil { InfoEQFact() }",
    "if !facts.server.isEmpty {",
    "DockGroup(legend: AboutFactWords.onTheServer, loud: true) {",
    "ForEach(facts.server, id: \\.label)",
]


def test_the_phones_info_reads_in_the_new_order():
    info = code(INFO)
    about = member(info, "private func phoneAbout")
    in_order(about, PHONE_ORDER)
    #? Go to album and Go to artist under the song's row (and About or Debug), never at the foot: before every group
    groups = inside(about, "InfoGroups {")
    assert "goes(" not in groups and about.index("goes(") < about.index("InfoGroups {")
    assert "private static let goesAbove: CGFloat = 10" in info, "iInfoSorted's margin-top: 10px"
    page = member(info, "private func phonePage")
    in_order(page, ["songRow(entry, facts: facts)", "DWSegmented(", "case .about: phoneAbout(entry, facts: facts)"])
    #? Album info The album's last row; the album's group drawn while either is there
    album = inside(about, "PhoneGroup(legend: AboutFactWords.theAlbum, loud: true)")
    assert album.index("ForEach(facts.album") < album.index("NavigationLink(value: AlbumInfoPush")
    assert "if !facts.album.isEmpty || id != nil {" in about and "if !mine.isEmpty {" in about
    #? Debug's groups are Info's too
    debug = flat(member(info, "private func phoneDebug"))
    assert "InfoGroups { ForEach(Array(debugSections(entry).enumerated()), id: \\.offset) { _, section in " \
           "PhoneGroup(legend: section.title, loud: true) {" in debug


def test_the_macs_info_reads_in_the_phones_order():
    info = code(INFO)
    about = member(info, "private func macAbout")
    in_order(about, MAC_ORDER)
    #? the ways on a row of their own - Album info no longer among them
    ways = about[about.index("HStack(spacing: DockLook.headerGap) {"):about.index("MacCreditsGroup(")]
    assert "AlbumInfo" not in ways and "if route != nil || artistID != nil {" in about
    #? Album info a small button inside The album's box, 10 under its rows (the box's 5 taken off)
    album = inside(about, "DockGroup(legend: AboutFactWords.theAlbum, loud: true)")
    assert flat(album[album.index("NavigationLink"):]).startswith(
        "NavigationLink(value: AlbumInfoPush(album: album)) { Text(AlbumInfoWords.title.titled) } "
        ".buttonStyle(DWButtonStyle(size: .small)) .padding(.top, facts.album.isEmpty ? 0 : Self.macAlbumInfoAbove)")
    assert "private static let macAlbumInfoAbove: CGFloat = 10 - DockLook.factRows" in info
    #? the head loses its facts line: Format and Size are Sound's rows
    head = member(info, "private func macSong")
    assert "DockType.readout" not in head and "sizeLine" not in head and "soundRows" not in head
    assert "facts.line" in head
    for path in CORE.rglob("*.swift"):
        assert "func facts(_ parts" not in code(path), path
    assert "MacDock.Words.facts" not in code(INFO)
    #? Properties was the song's box's name until now; it is the album page's alone
    assert "MacAlbumFacts.Words.properties" not in info and "thisSong" not in info
    debug = flat(member(info, "private func macDebug"))
    assert "DockGroup(legend: section.title, loud: true) {" in debug


def test_written_by_is_said_once():
    info = code(INFO)
    for name, credits in (("private func phoneAbout", "PhoneCreditsGroup(state: state,"),
                          ("private func macAbout", "MacCreditsGroup(state: state,")):
        about = member(info, name)
        #? the credits drawn and the rule read one state
        assert "let state = credits.state(for: track.id, online: creditsReach)" in about
        assert about.count("credits.state(") == 1 and credits in about
        assert "let mine = facts.songRows(credited: CreditsBlock.writes(state))" in about
        assert not re.search(r"facts\.song\b", about), "The song draws songRows' rows alone"
    rows = flat(member(code(ABOUT), "public func songRows"))
    assert "credited ? song.filter { (row: InfoRow) -> Bool in row.label != AboutFactWords.writtenBy } : song" in rows
    writes = flat(member(code(CREDITS_CORE), "public static func writes"))
    assert writes == ("public static func writes(_ state: CreditsAsk.State) -> Bool { guard case .answered(let credits) "
                      "= state else { return false } return !credits.written.isEmpty }")


def test_sounds_rows_and_the_eq_after_them():
    sound = flat(member(code(ABOUT), "public func sound"))
    assert ("return [named(W.format), size, InfoRow(label: DownloadWords.playsFrom, value: playsFrom), "
            "named(W.normalization), named(W.gapless)].compactMap { $0 }") in sound
    info = code(INFO)
    #? a song of an album page: its Format alone of the level's three, as before (then Size and Plays from)
    rows = flat(member(info, "private func soundRows"))
    assert "return about == nil ? rows : Array(rows.prefix(1))" in rows
    for name, eq in (("private func phoneAbout", "InfoEQRow()"), ("private func macAbout", "InfoEQFact()")):
        group = inside(member(info, name), "legend: AboutFactWords.sound, loud: true)")
        assert group.index("ForEach(facts.sound(") < group.index(eq)
    #? Plays from is Sound's row now, drawn nowhere else
    assert "(label: DownloadWords.playsFrom" not in info and code(ABOUT).count("DownloadWords.playsFrom") == 1


def test_on_the_server_is_an_admins_alone():
    info = code(INFO)
    assert "let admin = server.access.isAdmin" in info
    for page in ("private func phonePage", "private func macPage"):
        assert "let facts = aboutFacts(entry, folders: admin)" in member(info, page)
    facts = flat(member(code(ABOUT), "public static func facts"))
    assert ("let server = folders ? folderLine(present).map { [InfoRow(label: W.folder, value: $0, path: true)] } ?? [] "
            ": []") in facts
    assert facts.count("W.folder") == 1, "the Folder is On the server's, never The album's"
    for name in ("private func phoneAbout", "private func macAbout"):
        about = member(info, name)
        assert about.index("if !facts.server.isEmpty {") < about.index("legend: AboutFactWords.onTheServer")


# ----------------------------------------------------------------------------- the headings

def test_the_macs_loud_headings_are_dw_css_size_by_size():
    legend, head = dw(".dw.loud .group > .legend"), dw(".dw.loud .crh")
    first, who, value = dw(".dw.loud .crh:first-of-type"), dw(".dw.loud .cr > .who"), dw(".dw.loud .kv > span:last-child")
    sizes = mac_sizes()
    loud = inside(TYPEFACE.read_text(encoding="utf-8"), "enum Loud")
    title = re.search(r"static let title: Size = \.(\w+)\s*// dw\.loud: \.group > \.legend font-size", loud).group(1)
    crh = re.search(r"static let head: Size = \.(\w+)\s*// dw\.loud: \.crh font-size", loud).group(1)
    #? each size one named value of the type layer, the rule's own
    assert sizes[title] == px(legend["font-size"]) == 13
    assert sizes[crh] == px(head["font-size"]) == 12.5
    assert legend["font-weight"] == head["font-weight"] == "700"
    assert legend["color"] == head["color"] == "#fff"
    palette = PALETTE.read_text(encoding="utf-8")
    assert re.search(r"static let text = hex\(0xffffff\)", palette)
    assert re.search(r"static let line = hex\(0x2c2a36\)\s*// --line", palette)
    assert re.search(r"static let head = hex\(0xe4e4ec\)\s*// --head", palette)
    assert dw(".dw")["--head"] == "#e4e4ec" and dw(".dw")["--line"] == "#2c2a36"
    #? a box's title: 13, bold, white - the box's, by `loud`
    box = flat(code(BOX))
    assert ".font(Typeface.Mac.text(loud ? Typeface.Mac.Loud.title : .label).weight(loud ? .bold : .semibold))" in box
    assert ".foregroundStyle(loud ? DWPalette.text : DWPalette.label)" in box
    #? a head inside a box: 12.5, bold, white, over a hairline in --line - 12 above the line, 10 between it and the words
    assert "static var loudHead: Font { Typeface.Mac.text(Typeface.Mac.Loud.head).weight(.bold) }" in code(PANELS)
    assert head["margin"].split()[0] == "12px" and head["padding-top"] == "10px"
    assert head["border-top"] == "1px solid var(--line)"
    credits = code(CREDITS)
    assert "static let macHeadAbove: CGFloat = 12 - DockLook.factRows" in credits
    assert "static let macHeadUnderRule: CGFloat = 10" in credits
    view = flat(member(credits, "private struct MacCreditHead: View"))
    assert ("VStack(alignment: .leading, spacing: 0) { if !first { DWRule(colour: DWPalette.line) "
            ".padding(.top, CreditsLook.macHeadAbove) .padding(.bottom, CreditsLook.macHeadUnderRule) } "
            "Text(words.titled) .font(DockType.loudHead) .foregroundStyle(DWPalette.text)") in view
    #? none of that over a box's first head
    assert first == {"margin-top": "0", "padding-top": "0", "border-top": "0"}
    group = flat(member(credits, "struct MacCreditsGroup: View"))
    assert "MacCreditHead(words: head, first: true)" in group
    #? the names and the values under them in --head
    assert who["color"] == value["color"] == "var(--head)"
    assert flat(member(credits, "private struct MacCreditRow: View")).count(".foregroundStyle(DWPalette.head)") == 1
    assert "Text(line.names) .font(DockType.words) .foregroundStyle(DWPalette.head)" in group
    fact = flat(member(code(PANELS), "struct DockFact: View"))
    assert ".foregroundStyle(loud ? DWPalette.head : DWPalette.text)" in fact
    assert "DockGroup(legend: block.legend, loud: true) {" in group


def test_the_macs_other_boxes_keep_their_title():
    #? `loud` is off unless asked, on every piece that has it
    assert "var loud = false" in member(code(BOX), "struct MacGroupBox<Content: View>: View")
    assert "var loud = false" in member(code(PANELS), "struct DockGroup<Content: View>: View")
    assert "var loud = false" in member(code(PANELS), "struct DockFact: View")
    assert "var loud = false" in member(code(PHONE_CARD), "struct PhoneGroup<Content: View>: View")
    #? the small grey title as it was: 11.5, semibold, the label colour
    box = flat(code(BOX))
    assert "Typeface.Mac.text(loud ? Typeface.Mac.Loud.title : .label)" in box and "loud ? .bold : .semibold" in box
    assert mac_sizes()["label"] == 11.5
    #? only Info's files ask for it - and there, every box and fact does; (Info sorted's review) Album info's hands on
    #? its own `loud`, which only the side panel's Info sets (test_album_info_is_loud_only_where_the_info_tab_opens_it)
    asked = {}
    for path in sorted(APP.rglob("*.swift")):
        text = code(path)
        if path == PANELS:
            #? the side panel's artist is the Info tab's: test_the_side_panels_artist_is_as_loud_as_the_rest_of_info
            text = text.replace(member(text, "private struct DockArtistInfo: View"), "")
        for name in ("MacGroupBox", "DockGroup", "DockFact", "PhoneGroup"):
            for arguments in calls(text, name):
                if path == PANELS and arguments == "legend: legend, loud: loud, asIs: asIs":
                    continue    # DockGroup handing its own on to its box
                if path == ALBUM_INFO and name in ("DockGroup", "DockFact") and arguments.endswith(", loud: loud"):
                    continue    # Album info handing on what its host asked
                if "loud" in arguments:
                    asked.setdefault(path.relative_to(APP).as_posix(), []).append(name)
                    assert "loud: true" in arguments, (path, arguments)
    assert set(asked) == {path.relative_to(APP).as_posix() for path in LOUD_FILES}, asked
    for path in LOUD_FILES:
        text = code(path)
        for name in ("DockGroup", "DockFact"):
            for arguments in calls(text, name):
                assert "loud: true" in arguments, (path, name, arguments)
        assert not calls(text, "MacGroupBox"), "Info's boxes are DockGroups"
    #? the phone's loud groups are Info's: About's and Debug's inside InfoGroups, and Credits' (drawn inside it)
    info = code(INFO)
    assert info.count("loud: true) {") == info.count("PhoneGroup(legend:") + info.count("DockGroup(legend:")
    assert "PhoneGroup(legend: block.legend, loud: true) {" in code(CREDITS)


def test_album_info_is_loud_only_where_the_info_tab_opens_it():
    """(Info sorted's review - App Design's rulings of 2 Dec) The Mac's Info tab is loud, whatever it shows: Album info
    too, when Info opens it from The album's button and when it is the side panel's Info for an album selected - its
    boxes' titles loud and its values in `--head`. Album info's view has three hosts; the third, an album page's Album
    info sheet, keeps the quiet title (test_the_album_pages_album_info_sheet_stays_quiet), and the phone keeps its
    groups'."""
    album = code(ALBUM_INFO)
    view = member(album, "struct AlbumInfoList: View")
    assert "var loud = false" in view
    #? the Mac's boxes and facts take it; a link stays in the accent; the phone's groups never do
    section = flat(member(album, "private func infoSection"))
    assert ("if Platform.mac { DockGroup(legend: section.title, loud: loud) { ForEach(section.rows) { row in macRow(row) "
            "} } } else { PhoneGroup(legend: section.title) { ForEach(section.rows) { row in phoneRow(row) } } }") in section
    row = flat(member(album, "private func macRow"))
    assert "case .plain: DockFact(label: row.label, value: row.value, note: note, loud: loud)" in row
    assert "DockFact(label: row.label, value: row.value, mono: row.path, note: note, loud: loud) copyButton(row)" in row
    assert calls(row, "DockFact") == ["label: row.label, value: row.value, note: note, loud: loud",
                                      "label: row.label, value: row.value, mono: row.path, note: note, loud: loud"]
    assert "loud" not in flat(member(album, "private func phoneRow"))
    #? its hosts: Info's push and the side panel's album selected, loud; the album page's sheet, quiet - and no other
    hosts = {path.relative_to(APP).as_posix(): calls(code(path), "AlbumInfoList")
             for path in sorted(APP.rglob("*.swift")) if calls(code(path), "AlbumInfoList")}
    assert hosts == {
        "Info/InfoView.swift": ["album: push.album, loud: true"],
        "Album/AlbumInfoView.swift": ["album: album"],
        "Player/MacPanels.swift": ["album: Album(id: album.id, name: album.name, artist: album.artist, artistId: "
                                   "album.artistId,\n                                   coverArt: album.coverArt, year: "
                                   "album.year, genre: album.genre,\n                                   musicBrainzId: "
                                   "album.musicBrainzId, partial: true), loud: true"],
    }, hosts
    destination = flat(inside(code(INFO), ".navigationDestination(for: AlbumInfoPush.self)"))
    assert destination.startswith("push in AlbumInfoList(album: push.album, loud: true) "), destination
    selected = flat(member(code(PANELS), "private struct DockAlbumInfo: View"))
    assert "musicBrainzId: album.musicBrainzId, partial: true), loud: true) } }" in selected, selected
    #? both are the side panel's Info: DockInfo shows the album selected, else InfoView (and its push) for the song
    tab = flat(member(code(PANELS), "private struct DockInfo: View"))
    assert "case .album(let album)?: DockAlbumInfo(album: album)" in tab and "InfoView()" in tab


def test_the_album_pages_album_info_sheet_stays_quiet():
    """(Info sorted's review - App Design's ruling of 2 Dec) Outside the Info tab Album info keeps the Mac's small grey
    title: an album page's Album info sheet, from its ••• (AlbumView) or a right-click (MacRightClick) - (U3a) or the
    phone's long press (AlbumLongPress) - asks for no `loud`, and AlbumInfoList is quiet unless asked."""
    album = code(ALBUM_INFO)
    assert "var loud = false" in member(album, "struct AlbumInfoList: View")
    sheet = member(album, "struct AlbumInfoSheet: View")
    assert calls(sheet, "AlbumInfoList") == ["album: album"], calls(sheet, "AlbumInfoList")
    assert "loud" not in sheet
    presented = {path.relative_to(APP).as_posix(): calls(code(path), "AlbumInfoSheet")
                 for path in sorted(APP.rglob("*.swift")) if calls(code(path), "AlbumInfoSheet")}
    assert presented == {"Album/AlbumView.swift": ["album: album"], "Shared/MacRightClick.swift": ["album: album"],
                         "Shared/AlbumLongPress.swift": ["album: album"]}, presented
    for path in (APP / "Album" / "AlbumView.swift", APP / "Shared" / "MacRightClick.swift",
                 APP / "Shared" / "AlbumLongPress.swift"):
        assert "AlbumInfoSheet(album: album) .macSheet()" in flat(code(path)), path


def test_the_side_panels_artist_is_as_loud_as_the_rest_of_info():
    """(Info sorted's review - App Design's ruling of 2 Dec) The side panel's Info for an artist selected (DockArtistInfo)
    is the Info tab too, so loud: every box and fact it draws passes `loud: true`. Today it draws none - its round
    picture, name and albums' count, Go to artist, and About's words under no heading of their own (the drawing's In
    Your Library and Most Played aren't built) - so nothing on screen changes; a box added to it must come loud."""
    artist = member(code(PANELS), "private struct DockArtistInfo: View")
    for name in ("MacGroupBox", "DockGroup", "DockFact"):
        for arguments in calls(artist, name):
            assert "loud: true" in arguments, (name, arguments)
    for name in ("PhoneGroup", "PhoneKV"):
        assert not calls(artist, name), f"a phone's {name} in the Mac's panel"
    #? what it draws today: About's words as they are, under no box title
    assert "AboutBlockView(drawn: drawn, faces: Self.faces) { (words: AboutWordsElement) in words }" in flat(artist)


def test_the_phones_headings_are_white_at_16_with_more_room():
    group = flat(member(code(PHONE_CARD), "struct PhoneGroup<Content: View>: View"))
    assert ".font(Typeface.Phone.text(loud ? .infoLegend : .legend).weight(.semibold))" in group
    assert ".foregroundStyle(loud ? DWPalette.text : DWPalette.t2)" in group
    typeface = TYPEFACE.read_text(encoding="utf-8")
    assert re.search(r"case \.infoLegend: return \(16, \.callout\)\s*// drawn: iInfoSorted \.group > \.legend font-size",
                     typeface)
    look = DWLOOK.read_text(encoding="utf-8")
    for name, points, what in (("infoFirstAbove", 40, "margin-top"), ("infoGroupAbove", 52, "margin-top"),
                               ("infoLegendLift", 29, "top")):
        assert re.search(rf"public static let {name}: Double = {points}\s*// drawn: iInfoSorted \.group.* {what}\n", look)


def test_a_heading_stands_by_its_baseline_on_the_line_it_is_drawn_on():
    """(Info sorted's review, 2 Dec) Each group's heading - Info's at 16, every other group's at 13 - is placed by its
    baseline on the line the app draws it on, so the rows start where the drawings put them: 40 under the ways on and 52
    between Info's groups (iInfoSorted.dc.html), 28 for any other group (.dw.ph .group). Until the review the heading was
    taken as the legend's 16 tall while its held line is 21.6 (17.55 at 13): Info's rows stood 5.6 lower than drawn.
    PhoneLegendTests computes the rows' distance from the held line; this holds the views to that place, and the lines
    PhoneLegendTests takes to Typeface's line and the bundled face."""
    card = code(PHONE_CARD)
    group = flat(member(card, "struct PhoneGroup<Content: View>: View"))
    #? the heading, the gap the place leaves under it, and (a quiet group) the room above less the heading's `above`
    assert ("let place = PhoneLegend.legendPlace(loud: loud) VStack(alignment: .leading, spacing: "
            "CGFloat(place.gap)) {") in group
    assert (".padding(.top, loud ? 0 : CGFloat(legend == nil ? PhoneLook.groupAbove : PhoneLook.groupAbove - "
            "place.above))") in group
    assert "legendLift" not in group and "- PhoneLook.legendLine" not in group
    #? Info's stack: 40 and 52 to the rows, less the loud heading's `above`
    stack = flat(member(code(INFO), "private struct InfoGroups<Content: View>: View"))
    assert ("let place = PhoneLegend.legendPlace(loud: true) VStack(alignment: .leading, spacing: "
            "CGFloat(PhoneLook.infoGroupAbove - place.above)) { content } .padding(.top, "
            "CGFloat(PhoneLook.infoFirstAbove - place.above))") in stack
    #? the place from the line the heading is drawn on, at the heading's own size - the Mac's pages (lookHeight's exact
    #? 16) as before
    here = flat(member(card, "static func legendPlace(loud: Bool) -> Place"))
    assert ("let lift = loud ? PhoneLook.infoLegendLift : PhoneLook.legendLift guard DWLook.here.grows else { return "
            "Place(above: lift, gap: lift - PhoneLook.legendLine) } let size = (loud ? Typeface.Phone.Size.infoLegend : "
            ".legend).scaled.points let line = Typeface.wordsLine(size) return place(size: Double(size), lift: lift, "
            "line: Double(line.height), baseline: Double(line.baseline))") in here
    assert ".lookHeight(PhoneLook.legendLine)" in group
    #? Core's place: the drawing's baseline over the group's top, then the line drawn on round it
    legend = flat(code(CORE / "PhoneLegend.swift"))
    assert ("let drawn = lift - PhoneLook.legendLine / 2 - drawnBaselineUnderCentre * size return Place(above: drawn + "
            "baseline, gap: drawn + baseline - line)") in legend
    #? the drawn line box: the legend's line-height in dw.css, 16 - the phone's and Info's (iInfoSorted sets none)
    assert px(dw(".dw .group > .legend")["line-height"]) == 16
    assert re.search(r"public static let legendLine: Double = 16\s*// dw\.ph: \.group > \.legend line-height",
                     DWLOOK.read_text(encoding="utf-8"))
    #? M PLUS 1's own line, from the bundled SemiBold (the headings' weight) and Regular: the baseline under a browser's
    #? centred line, and the line itself - Core's 0.436, Typeface's 1.448
    fonts = _load("ios_fonts")
    for face in ("MPLUS1-SemiBold", "MPLUS1-Regular"):
        ascender, descender, gap = fonts.vertical(face)
        assert (ascender, descender, gap) == (1.16, -0.288, 0), face
        assert round((ascender + descender) / 2, 6) == 0.436 and round(ascender - descender, 6) == 1.448
    assert "public static let drawnBaselineUnderCentre = 0.436" in legend
    typeface = code(TYPEFACE)
    assert "static let wordsOwnLine: CGFloat = 1.448" in typeface
    #? the app's line: held at Typeface.lineHeight from iOS 26, its baseline one em down (half the line, then the words'
    #? baseline under its centre); before, the face's own
    words = flat(member(typeface, "static func wordsLine(_ size: CGFloat) -> (height: CGFloat, baseline: CGFloat)"))
    assert ("if #available(iOS 26.0, tvOS 26.0, *) { height = size * lineHeight } else { height = size * wordsOwnLine } return "
            "(height, height / 2 + size * wordsBaselineUnderCentre)") in words
    held = float(re.search(r"static let lineHeight: CGFloat = ([0-9.]+)", typeface).group(1))
    #? (the held line's baseline one em down is test_ios_readout_rows' test_a_piece_without_words_is_centred_on_the_words_line)
    #? before iOS 26 the baseline is the face's ascender under the top: half its own line, then Typeface's pre-26 baseline
    #? under the centre
    own = float(re.search(r"static let wordsOwnLine: CGFloat = ([0-9.]+)", typeface).group(1))
    under = float(re.search(r"return 1 - lineHeight / 2\s*\}\s*return ([0-9.]+)", typeface).group(1))
    assert round(own / 2 + under, 6) == fonts.vertical("MPLUS1-SemiBold")[0] == 1.16, (own, under)
    #? and PhoneLegendTests' lines are these: the held line at Typeface.lineHeight, the face's own from the files
    tests = (IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "PhoneLegendTests.swift").read_text(encoding="utf-8")
    assert f"static func held(_ size: Double) -> (line: Double, baseline: Double) {{ (size * {held:g}, size) }}" in tests
    assert "static func own(_ size: Double) -> (line: Double, baseline: Double) { (size * 1.448, size * 1.16) }" in tests


def test_every_phone_group_heading_stands_the_same_way():
    """(Info sorted's review, 2 Dec) PhoneGroup's heading has a copy made by hand, as a row of a list of its own:
    EQListHead (Presets' groups, beside the EQ page's PhoneGroups), in a List whose least row height is 0, so its
    padding is what places it. It stands its heading where PhoneGroup does - PhoneLegend.legendPlace(loud: false): the
    group's room above it less the heading's `above`, the place's `gap` under it - so no heading shifts going from the
    EQ page to Presets. Until the review it kept the 16-tall heading's place: rows about 1.55 lower than PhoneGroup's.

    ListLegend (Settings > Downloads' six headings) is left as it was, on purpose: it is an ordinary row of a plain List
    that keeps the list's least row height (about 44), so its padded words, under that height, are centred in the row -
    the padding never placed it, and it never stood where PhoneGroup's heading does. Placing it would mean changing
    that List's least row height, which nobody asked for; giving it legendPlace only dropped its words about 1.44."""
    group = flat(member(code(PHONE_CARD), "struct PhoneGroup<Content: View>: View"))
    assert "spacing: CGFloat(place.gap)" in group and "PhoneLook.groupAbove - place.above" in group
    pieces = code(APP / "EQ" / "EQPagePieces.swift")
    eq = flat(member(pieces, "struct EQListHead: View"))
    assert ("let place = PhoneLegend.legendPlace(loud: false) if let legend { Text(legend.titled) "
            ".font(Typeface.Phone.text(.legend).weight(.semibold))") in eq
    #? the rows under it are the list's own, with no group's padding: its foot carries the group's top end too
    assert (".padding(.top, CGFloat(PhoneLook.groupAbove - place.above)) .padding(.bottom, CGFloat(place.gap + "
            "PhoneLook.groupEnds))") in eq
    #? and its List lets a row be as short as its words, so the padding is the place
    assert ".environment(\\.defaultMinListRowHeight, 0)" in flat(member(pieces, "struct EQPageList<Content: View>: View"))
    #? ListLegend, left as it was at 7240340c: the old padding, in a List with no least row height of its own
    downloads = code(APP / "Downloads" / "DownloadsScreen.swift")
    legend = flat(member(downloads, "private struct ListLegend: View"))
    assert ("Text(words.titled) .font(Typeface.Phone.text(.legend).weight(.semibold)) .foregroundStyle(DWPalette.t2) "
            ".lookHeight(PhoneLook.legendLine) .padding(.leading, CGFloat(PhoneLook.legendSide)) .frame(maxWidth: "
            ".infinity, alignment: .leading) .padding(.top, CGFloat(PhoneLook.groupAbove - PhoneLook.legendLift)) "
            ".padding(.bottom, CGFloat(PhoneLook.legendLift - PhoneLook.legendLine))") in legend
    assert "PhoneLegend" not in legend
    assert "defaultMinListRowHeight" not in downloads and ".listStyle(.plain)" in downloads
    #? and nothing else stands a heading by the old lift: legendPlace's Mac branch, and ListLegend, alone keep it
    for path in sorted(APP.rglob("*.swift")):
        if path != PHONE_CARD:
            text = code(path)
            if path.name == "DownloadsScreen.swift":
                text = text.replace(member(text, "private struct ListLegend: View"), "")
            assert "legendLift" not in text and "infoLegendLift" not in text, path


# ----------------------------------------------------------------------------- one typeface

def test_a_fact_rows_value_is_in_the_words_face_but_a_paths():
    info = code(INFO)
    for path in (INFO, CREDITS, ALBUM_INFO):
        text = code(path)
        assert "mono: true" not in text, path
        for arguments in calls(text, "DockFact"):
            assert "mono:" not in arguments or "mono: row.path" in arguments, (path, arguments)
    assert "noteMono" not in info and "noteMono" not in code(PANELS) and "noteMono" not in code(INFO_CORE)
    #? the phone's facts and Debug's rows: the readout face for a path alone, notes in the words' face
    assert ".font(row.path ? Typeface.Phone.mono(.small) : Typeface.Phone.text(.small))" in member(
        info, "private struct InfoKV: View")
    debug = member(info, "private struct InfoDebugRow: View")
    assert ".font(row.path ? Typeface.Phone.mono(.small) : Typeface.Phone.text(.small))" in debug
    assert ".font(Typeface.Phone.text(.extraSmall))" in debug and "mono(.extraSmall)" not in debug
    #? the Mac's fact: the readout face only where asked, its note in the words' face
    fact = flat(member(code(PANELS), "struct DockFact: View"))
    #? (One typeface, the rest - 2 Dec) or where `ticks` asks, the EQ's preamp alone (test_ios_onetype_rest)
    assert ".font(mono || ticks ? DockType.readout : DockType.small)" in fact and "Text(note) .font(DockType.label)" in fact
    #? Album info: its copyable rows (ids, barcodes) in the words' face, a path in the readout face
    album = code(ALBUM_INFO)
    assert "DockFact(label: row.label, value: row.value, mono: row.path, note: note, loud: loud)" in album
    assert ".font(row.path ? Typeface.Phone.mono(.small) : Typeface.Phone.text(.small))" in member(
        album, "private func words")
    #? the Mac album page's Properties: the Folder alone
    column = flat(member(code(MAC_ALBUM), "private func factColumn"))
    assert ("(fact.path ? Text(fact.value).font(Typeface.Mac.mono(.label)) : Text(fact.value).font(Typeface.Mac.text("
            ".label))) .foregroundStyle(DWPalette.head)") in column
    #? the turntable's readings (Debug's) as they were: in the words' face, none of them a path
    assert "HoldoutFact(row.label, row.value, words: !row.path, note: row.note)" in code(DEBUG)


def test_only_a_folder_or_a_files_name_is_a_path():
    #? InfoRow says a path, not a face; the Folder is the one row of Info's and Album info's Core makes one - and (One
    #? typeface, the rest) a track's File name the one field of its tags
    row = flat(member(code(INFO_CORE), "public struct InfoRow: Sendable, Equatable"))
    assert "public let path: Bool" in row and "mono" not in row
    for path in sorted(CORE.rglob("*.swift")):
        text = code(path)
        count = len(re.findall(r"\bpath: true\b", text))
        if path == ABOUT:
            assert count == 1 and "InfoRow(label: W.folder, value: $0, path: true)" in text
        elif path == ALBUM_INFO_CORE:
            assert count == 1
            server = flat(member(text, "public static func server"))
            assert ('AlbumInfoRow(label: present.count > 1 ? "Folders" : InfoWords.folder, value: folder, style: '
                    '.copyable, copy: folder, path: true)') in server
        elif path == CORE / "TrackInspector.swift":
            #? (One typeface, the rest - 2 Dec) the Tags inspector's own `path` (its `mono` was the web's): the file's
            #? name alone, a path's last part - no number, code or id (App Design's "Ruled 2 Dec, from the build of
            #? the rest"; test_ios_onetype_rest, OneTypeRestTests)
            assert count == 1
            assert re.findall(r'Entry\("(\w+)", "[^"]*", \.\w+, path: true', text) == ["filename"]
        else:
            assert count == 0, path
    assert "facts.append(Fact(label: folder.label, value: folder.value, path: folder.path))" in code(MAC_FACTS)


#? where the readout face stays (info-build.md: "the player's times and readout, a track list's length and plays
#? columns, the queue's lengths, the status bar, the event log"), as many as at d936d0d6
KEPT = {
    APP / "Player" / "ScrubberView.swift": {".font(Typeface.readout(.caption))": 3},
    PANELS: {".font(DockType.smallReadout)": 3, "static var readout: Font { Typeface.Mac.mono(.label) }": 1,
             "static var smallReadout: Font { Typeface.Mac.mono(.small) }": 1},
    APP / "Album" / "TrackRow.swift": {".font(Typeface.Phone.mono(.small))": 2},
    #? (C1 - notes/ios.md "More columns to tick (C1)") and MacReadout, the face of the songs' and Albums' new columns
    MAC_ALBUM: {".font(Typeface.Mac.mono(.small))": 4},
    APP / "UpNext" / "UpNextScreen.swift": {".font(DockType.smallReadout)": 1, ".font(Typeface.Phone.mono(.small))": 2},
    APP / "Mac" / "Components" / "MacStatusBar.swift": {".font(Typeface.Mac.mono(.label))": 1},
    APP / "Manage" / "EventLogScreen.swift": {".font(Typeface.Phone.mono(.extraSmall))": 3},
    APP / "Mac" / "Manage" / "MacEventLogPage.swift": {".font(Typeface.Mac.mono(.small))": 1},
    #? (One typeface, the rest - 2 Dec) the EQ's numbers, standing alone: the hand preamp's stepper value on each device
    #? and the dock's other readouts (deadwax's own preamp is a fact that `ticks`: test_ios_onetype_rest)
    APP / "EQ" / "EQScreen.swift": {".font(DockType.readout)": 4, ".font(Typeface.Phone.mono(.small))": 1,
                                    "ticks: true)": 2},
}


def test_the_readouts_that_stand_alone_or_line_up_keep_their_face():
    for path, wanted in KEPT.items():
        text = code(path)
        for piece, count in wanted.items():
            assert text.count(piece) == count, (path.name, piece, text.count(piece))


def test_dw_css_carries_the_rules_the_app_is_drawn_from():
    #? the canvas's two blocks of 1 Dec, copied beside the app
    rules = dw_rules()
    assert ([".dw .kv .mono:not(.ell)", ".dw .group .q + .mono:not(.ell)"],
            {"font-family": "inherit", "font-size": "inherit"}) in rules
    assert dw(".dw.ph .kv .mono:not(.ell)") == {"font-size": "13px"}
    for selector in (".dw.loud .group > .legend", ".dw.loud .crh", ".dw.loud .crh:first-of-type", ".dw.loud .cr > .who",
                     ".dw.loud .kv > span:last-child"):
        assert dw(selector)
    #? (Info sorted's review, 2 Dec) no line over a box's first head: first-of-type never matches inside a box, whose
    #? first div is its .legend, so the canvas's rule straight under it is the one that draws it so - and it stays
    assert dw(".dw.loud .legend + .crh") == dw(".dw.loud .crh:first-of-type") == {
        "margin-top": "0", "padding-top": "0", "border-top": "0"}
    selectors = [rule[0] for rule in rules]
    assert selectors.index([".dw.loud .legend + .crh"]) == selectors.index([".dw.loud .crh:first-of-type"]) + 1
