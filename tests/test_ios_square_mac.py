"""
The Mac is square (1 Dec, notes/ios.md "The Mac is square (1 Dec)"). James, of the Mac app: "album art on mac has rounded
corners", then "Yes, square covers"; and to App Design's trial board of square buttons, "Yes, square them" - which
overrules 24 Nov's "Rounded on Mac only". So the Mac has the phone's corners now:

  - Every corner DWCorners holds for the Mac is 0, as dw.css's own rules now say (test_ios_mac_look.py holds each to its
    rule): buttons, fields and wells, a segmented control, sidebar and selected rows, the joined buttons of the toolbar
    and the player bar (`button`); group boxes, boxes, cards, folder tabs and toggles (`box`); chips, counts and the
    checkbox (`chip`); the meter and its fill; and covers.
  - Covers have their own corner, `cover` (the phone's Corners.art on the phone, .cover's on the Mac) - never the chip's,
    though both are 0: a later change to chips must not move covers. Every album, playlist and song cover the app draws,
    its placeholder and its 1 point edge with it, is clipped by a cover's shape alone - DWCorners.coverShape, the phone's
    Corners.artShape, or a plain rectangle - and coverShape is never anything but a cover's.
  - Chips, counts, the checkbox, buttons, fields, boxes, toggles, tabs and the meter keep their own corners (0 now), each
    by its own name.
  - Round on purpose: the transport keys, the dot under a lit toggle, the switch and its knob, an artist's or a person's
    picture (the find glyph is the system's magnifying glass). Nothing else: the cover viewer's ✕, a round key until
    then and not on that list, is a button like any other, square on the Mac (the phone's a bare glyph, as it was).
  - The phone doesn't change: DWCorners' phone half is Corners', every one 0, as before.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORNERS = APP / "Look" / "DWCorners.swift"
SHARED_CORNERS = APP / "Shared" / "Corners.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_square_mac_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")
mac_look = _load("test_ios_mac_look")


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked (offsets kept)."""
    return reader.views(text)[1]


def flat(text: str) -> str:
    return " ".join(text.split())


def app_files() -> dict[str, str]:
    return {path.relative_to(APP).as_posix(): bare(path.read_text(encoding="utf-8"))
            for path in sorted(APP.rglob("*.swift"))}


# ----------------------------------------------------------------------------- reading a view's modifiers

#? the views that draw a cover - an album's, a playlist's, a song's, a folder's, the Archive's front - and the blank
#? note's square a song you don't have takes in its place
COVER_VIEWS = re.compile(r"\b(CoverImage|ArchiveCover|LibraryCover|PlaylistCover|RequestCover|FolderCover|NoteCover)\(")
#? the pictures of people: round, wherever they are drawn
PEOPLE_VIEWS = re.compile(r"\b(ArtistPicture|ArtistHeroPicture|Avatar)\(")
#? every shape a view may be clipped, stroked, filled or hit-tested by, in each way it is written
SHAPE = re.compile(r"\b(?:DW)?Corners\.\w+Shape\b|\bDWCorners\.(?:button|box|chip|cover|meter|meterFill)\b|\bCircle\(\)"
                   r"|\bCapsule\b|\bEllipse\(\)|\bUnevenRoundedRectangle\(|\bRoundedRectangle\(|\bContainerRelativeShape\b"
                   r"|(?<![\w.])Rectangle\(\)|\.clipped\(\)|\.rect\(|cornerRadius")
#? a cover's shapes: its own corner (DWCorners' on either device, the phone's Corners'), or a plain rectangle
COVER_SHAPES = {"DWCorners.coverShape", "Corners.artShape", "Rectangle()", ".clipped()"}


def chain_end(code: str, end: int) -> int:
    """Where the modifiers after an expression ending at `end` stop: each `.name`, its arguments and any trailing
    closures."""
    k = end
    while True:
        j = k
        while j < len(code) and code[j] in " \t\n":
            j += 1
        found = re.match(r"\.[A-Za-z_]\w*", code[j:])
        if not found:
            return k
        j += found.end()
        while True:
            i = j
            while i < len(code) and code[i] in " \t":
                i += 1
            if i < len(code) and code[i] in "({":
                j = reader.closing(code, i) + 1
            else:
                break
        k = j


def calls(code: str, pattern: re.Pattern) -> list[tuple[int, int, int]]:
    """Each call of a view the pattern names: (where it starts, where its arguments end, where its modifiers end)."""
    found = []
    for match in pattern.finditer(code):
        opening = match.end() - 1
        end = reader.closing(code, opening) + 1
        found.append((match.start(), end, chain_end(code, end)))
    return found


def shapes(text: str) -> list[str]:
    return [match.group(0) for match in SHAPE.finditer(text)]


#? where a cover drawn elsewhere is given its corner: each expression (a regex ending where it ends, or at the bracket
#? that opens it), whose modifiers are the cover's - the Mac's album rows on an artist page, Release's two covers, a
#? top song's cover (its blank note's too), Artwork's empty face, a song file's embedded picture, the playlist picker's
#? New playlist… square, a playlist's own cover - and (P3a) a picture of your own beside the cover now, in its question,
#? and (P3b) one chosen for a playlist, in Edit's Picture box
COVER_FRAMES = [
    ("Mac/Artist/MacArtistPage.swift", r"HStack\(spacing: 8\) \{\s*cover\(row\)"),
    ("Mac/Edit/MacReleaseTab.swift", r"\bpicture\(\)"),
    ("Artist/TopSongsSection.swift", r"HStack\(spacing: 0\) \{\s*cover\b"),
    ("Mac/Edit/MacArtworkTab.swift", r"if album\.art\.isEmpty \{\s*Rectangle\(\)"),
    ("Mac/Edit/MacTagsTab.swift", r"Rectangle\(\)\.fill\(DWPalette\.card\)(?=\s*\.filled\(by: image\))"),
    ("Playlists/PlaylistPicker.swift", r"ZStack \{(?=\s*Palette\.coverEmpty\s*Image\(systemName: symbol\))"),
    ("Playlists/PlaylistsScreen.swift", r"struct PlaylistCover: View \{.*?Group \{"),
    ("Edit/OwnPictureSheet.swift", r"Rectangle\(\)\.fill\(Palette\.coverEmpty\)(?=\s*\.filled\(by: mine\))"),
    ("Playlists/PlaylistPictureBox.swift", r"Rectangle\(\)\.fill\(Palette\.coverEmpty\)(?=\s*\.filled\(by: mine\))"),
    # (U6b) the Mac's selected Grid tile: its cover's edge lit, laid over the cover from outside LibraryTile
    ("Mac/Components/MacPointer.swift",
     r"Color\.clear(?=\s*\.overlay\(DWCorners\.coverShape\.strokeBorder\(DWPalette\.selbd)"),
]


def frame_spans(name: str, code: str, anchor: str) -> tuple[int, int]:
    found = re.search(anchor, code, re.S)
    assert found, f"{name}: no {anchor}"
    end = found.end()
    if code[end - 1] in "({":
        end = reader.closing(code, end - 1) + 1
    return end, chain_end(code, end)


def cover_spans(files: dict[str, str]) -> dict[str, list[tuple[int, int]]]:
    """Every cover's modifiers in the app, by file: (start, end) of each."""
    spans: dict[str, list[tuple[int, int]]] = {}
    for name, code in files.items():
        for _, end, stop in calls(code, COVER_VIEWS):
            spans.setdefault(name, []).append((end, stop))
    for name, anchor in COVER_FRAMES:
        spans.setdefault(name, []).append(frame_spans(name, files[name], anchor))
    return spans


# ----------------------------------------------------------------------------- the corners

def test_every_corner_the_mac_holds_is_square():
    text = CORNERS.read_text(encoding="utf-8")
    mac = text[text.index("    enum Mac {"):text.index("    enum Phone {")]
    found = re.findall(r"static let (\w+): CGFloat = (\S+)\s*// dw: (.+?) border-radius", mac)
    assert [(name, value) for name, value, _ in found] == [("button", "0"), ("box", "0"), ("chip", "0"), ("cover", "0"),
                                                          ("meter", "0"), ("meterFill", "0")], found
    # each is its rule's, and dw.css's rules say 0: every one that gave the Mac a corner before 1 Dec
    for selector in (".well", ".nav", ".count", ".seg", ".btn", ".tab", ".group", ".in", ".item", ".chip", ".tog", ".box",
                     ".menu", ".menu > button", ".dialog", ".meter", ".meter > i", ".cover",
                     ".tools > :nth-child(1)", ".tools > :nth-child(2)", ".tools > :nth-child(3)"):
        assert mac_look.radius(mac_look.rule(selector)["border-radius"]) == 0, selector
    # by the device's one flag, each its own - a cover's corner its own shape, never the chip's
    for name in ("button", "box", "chip", "cover", "meter", "meterFill"):
        assert f"static var {name}: CGFloat {{ Platform.mac ? Mac.{name} : Phone.{name} }}" in text
    assert "static var coverShape: RoundedRectangle { RoundedRectangle(cornerRadius: cover, style: .circular) }" in text
    assert "static var chipShape: RoundedRectangle { RoundedRectangle(cornerRadius: chip, style: .circular) }" in text
    # a folder tab's top is a box's corner, square with it
    assert "UnevenRoundedRectangle(topLeadingRadius: box, topTrailingRadius: box, style: .circular)" in text


def test_the_phones_corners_are_as_they_were():
    # the phone doesn't change: DWCorners' phone half is Corners' (a cover the phone's own art corner), every one 0
    text = CORNERS.read_text(encoding="utf-8")
    phone = text[text.index("    enum Phone {"):text.index("    /// This device's.")]
    assert re.findall(r"static let (\w+): CGFloat = (\S+)", phone) == [
        ("button", "Corners.control"), ("box", "Corners.card"), ("chip", "Corners.control"), ("cover", "Corners.art"),
        ("meter", "Corners.track"), ("meterFill", "Corners.fill")]
    shared = SHARED_CORNERS.read_text(encoding="utf-8")
    assert re.findall(r"static let (\w+): CGFloat = (\S+)\n", shared) == [
        ("art", "0"), ("card", "0"), ("control", "0"), ("track", "0"), ("fill", "0")]


# ----------------------------------------------------------------------------- covers

def test_every_cover_is_clipped_by_a_covers_shape_alone():
    files = app_files()
    left, counted = [], 0
    for name, spans in cover_spans(files).items():
        for start, end in spans:
            counted += 1
            for shape in shapes(files[name][start:end]):
                if shape not in COVER_SHAPES:
                    line = files[name][:start].count("\n") + 1
                    left.append(f"{name}:{line} {shape}")
    assert not left, left
    # every cover the app draws was read: the views', and the frames' around covers drawn elsewhere
    assert counted > 70, counted


def test_the_macs_covers_take_the_covers_corner():
    # the Mac's own pages: each cover clipped and edged by DWCorners.coverShape (App/Mac may not name the phone's
    # Corners - test_ios_mac_look.py) - the 1 Dec list's every place
    files = app_files()
    spans = cover_spans(files)
    for name in ("Mac/Album/MacAlbumPage.swift", "Mac/Album/MacPlaylistPage.swift", "Mac/Artist/MacArtistPage.swift",
                 "Mac/Edit/MacArtworkTab.swift", "Mac/Edit/MacDeleteTab.swift", "Mac/Edit/MacEditHeader.swift",
                 "Mac/Edit/MacFolderList.swift", "Mac/Edit/MacReleaseTab.swift", "Mac/Edit/MacTagsTab.swift",
                 "Mac/Library/MacAlbumsPage.swift", "Mac/Library/MacPlaylistsPage.swift",
                 "Mac/Manage/MacNeedsALook.swift", "Mac/Requests/MacRequestsPage.swift", "Mac/Search/MacGetPage.swift",
                 "Mac/Search/MacSearchPage.swift", "Mac/Settings/MacDownloadedPage.swift"):
        drawn = [shapes(files[name][start:end]) for start, end in spans[name]]
        assert [kinds for kinds in drawn if kinds], name
        assert all(set(kinds) <= {"DWCorners.coverShape"} for kinds in drawn), (name, drawn)
    # and the shared views the Mac draws them in: the grid's tiles and the lists' rows, All songs, the queue's and Info's
    # covers, an artist's albums and top songs, Downloads, the playlist picker
    for name, times in (("Library/LibraryTiles.swift", 2), ("Library/SongsScreen.swift", 1),
                        ("UpNext/UpNextScreen.swift", 1), ("Info/InfoView.swift", 1), ("Album/AlbumInfoView.swift", 1),
                        ("Search/MBArtistView.swift", 1), ("Edit/ChooseFolderView.swift", 1),
                        ("Downloads/DownloadsScreen.swift", 1), ("Artist/TopSongsSection.swift", 1),
                        ("Artist/ArtistView.swift", 2), ("Playlists/PlaylistPicker.swift", 1)):
        assert files[name].count("DWCorners.coverShape") == times, name


def test_the_covers_shape_is_only_ever_a_covers():
    # DWCorners.coverShape stands nowhere but on a cover - a chip, a count or a box never takes it
    files = app_files()
    spans = cover_spans(files)
    left = []
    for name, code in files.items():
        if name == "Look/DWCorners.swift":
            continue
        for match in re.finditer(r"DWCorners\.cover(?:Shape)?\b", code):
            if not any(start <= match.start() < end for start, end in spans.get(name, [])):
                left.append(f"{name}:{code[:match.start()].count(chr(10)) + 1}")
    assert not left, left


# ----------------------------------------------------------------------------- what keeps its own corner

#? the chip's corner: chips (a faced chip, Get's dashed "maybe in your library", the New mark's face, the EQ's value chips),
#? counts (the tab bar's), the checkbox (both devices'), the scrubber's time tag - and no cover
CHIP_USES = {"EQ/EQSliders.swift": 1, "EQ/EQCurveView.swift": 1, "Library/LibraryTiles.swift": 1,
             "Look/DWCheckbox.swift": 5, "Look/DWChip.swift": 4, "Mac/Components/MacCheckbox.swift": 3,
             "Mac/Search/MacGetPage.swift": 1, "Player/MiniPlayerView.swift": 2, "Root/MainTabs.swift": 1}

#? the look's pieces, each by its own corner: buttons, fields and wells, the segmented control and the sidebar's rows a
#? button's; chips, counts and the checkbox a chip's; group boxes and toggles a box's; tabs a tab's; the meter its own;
#? the strip's joined buttons a button's radius - and the transport keys round
PIECES = {
    "Look/DWButtonStyle.swift": {"DWCorners.buttonShape"},
    "Look/DWField.swift": {"DWCorners.buttonShape"},
    "Look/DWWellField.swift": {"DWCorners.buttonShape"},
    "Look/DWSegmented.swift": {"DWCorners.buttonShape"},
    "Root/MacSidebarView.swift": {"DWCorners.buttonShape"},
    "Look/DWChip.swift": {"DWCorners.chipShape", "Circle()"},
    "Look/DWCheckbox.swift": {"DWCorners.chipShape"},
    "Mac/Components/MacCheckbox.swift": {"DWCorners.chipShape"},
    "Look/DWToggleStyle.swift": {"DWCorners.boxShape", "Circle()"},
    "Mac/Components/MacGroupBox.swift": {"DWCorners.boxShape"},
    "Mac/Components/MacFolderTabs.swift": {"DWCorners.tabShape"},
    "Look/DWMeter.swift": {"DWCorners.meterShape", "DWCorners.meterFillShape"},
    "Mac/Components/MacStrip.swift": {"DWCorners.button"},
    "Mac/Components/MacKeys.swift": {"Circle()"},
}


def test_chips_counts_the_checkbox_buttons_and_fields_keep_their_corners():
    files = app_files()
    uses = {name: code.count("DWCorners.chipShape") for name, code in files.items()
            if "DWCorners.chipShape" in code and name != "Look/DWCorners.swift"}
    assert uses == CHIP_USES, uses
    for name, wanted in PIECES.items():
        # (a plain rectangle - a hit area, a segment's fill inside its control's clip - has no corner to keep)
        named = set(shapes(files[name])) - {"Rectangle()", ".clipped()"}
        assert named == wanted, (name, named)
    # the chip, the count and the checkbox in the chip's corner as before; a button's face and a field's well in a
    # button's; a box in a box's
    chip = flat(files["Look/DWChip.swift"])
    assert ".background(fill, in: DWCorners.chipShape) .overlay(DWCorners.chipShape.strokeBorder(edge, lineWidth: 1))" in chip
    assert (".background(DWPalette.countFill, in: DWCorners.chipShape) "
            ".overlay(DWCorners.chipShape.strokeBorder(DWPalette.countEdge, lineWidth: 1))") in chip
    assert ".contentShape(DWTarget(face: DWCorners.chipShape))" in files["Look/DWCheckbox.swift"]
    assert ".contentShape(DWTarget(face: DWCorners.buttonShape))" in files["Look/DWButtonStyle.swift"]
    assert ".contentShape(DWTarget(face: DWCorners.buttonShape))" in files["Look/DWField.swift"]
    assert "let corner = max(min(DWCorners.button - inset, box.height / 2), 0)" in files["Mac/Components/MacStrip.swift"]


def test_the_cover_viewers_close_is_a_square_key_on_the_mac_and_the_phones_bare_glyph():
    """The ✕ over a full-size cover was a round key on the Mac (R18). The round list names the transport keys, not it,
    so it is a button like any other: a button's corner, square. The phone's - the glyph alone, no face - is as it was."""
    code = app_files()["Player/CoverViewer.swift"]
    at = code.index("private struct CoverCloseKey: ButtonStyle {")
    key = code[at:reader.closing(code, code.index("{", at)) + 1]
    split = key.index("} else {")
    mac, phone = flat(key[key.index("if Platform.mac {"):split]), flat(key[split:])
    assert shapes(mac) == ["DWCorners.buttonShape", "DWCorners.buttonShape"], shapes(mac)
    assert ("DWRaised(shape: DWCorners.buttonShape, face: DWPalette.buttonFace, sheen: DWPalette.buttonSheen, "
            "edge: DWPalette.buttonEdge, drop: DWPalette.buttonDrop, pressed: configuration.isPressed)") in mac
    assert ".contentShape(DWCorners.buttonShape) .frame(minWidth: 44, minHeight: 44)" in mac
    assert phone == ("} else { configuration.label .opacity(configuration.isPressed ? DWPalette.off : 1) "
                     ".frame(minWidth: 44, minHeight: 44) .contentShape(Rectangle()) } } }"), phone
    # the one ✕ the viewer draws, in this key
    assert flat(code).count(".buttonStyle(CoverCloseKey())") == 1


# ----------------------------------------------------------------------------- round on purpose

def test_round_stays_round():
    files = app_files()

    def member(name: str, start: str) -> str:
        code = files[name]
        at = code.index(start)
        return flat(code[at:reader.closing(code, code.index("{", at)) + 1])

    # an artist's picture and an artist's hero picture, a person's initial: circles
    picture = member("Library/ArtistsScreen.swift", "struct ArtistPicture: View {")
    assert picture.endswith(".frame(width: side, height: side) .clipShape(Circle()) .accessibilityHidden(true) } }")
    hero = member("Artist/ArtistView.swift", "struct ArtistHeroPicture: View {")
    assert ".frame(width: side, height: side) .clipShape(Circle())" in hero and "ArtistPicture(id: coverArt" in hero
    avatar = member("You/YouView.swift", "struct Avatar: View {")
    assert ".background(Palette.avatar, in: Circle())" in avatar
    # and nowhere drawn otherwise: no picture of a person is given a shape where it is used
    left = []
    for name, code in files.items():
        for start, end, stop in calls(code, PEOPLE_VIEWS):
            if shapes(code[end:stop]):
                left.append(f"{name}:{code[:start].count(chr(10)) + 1} {shapes(code[end:stop])}")
    assert not left, left
    # the Mac's pictures of people are those: the artists' list and tiles, a search's artist, the artist's band, People
    for name, view, times in (("Mac/Library/MacArtistsPage.swift", "ArtistPicture(", 2),
                              ("Mac/Search/MacSearchPage.swift", "ArtistPicture(", 1),
                              ("Mac/Artist/MacArtistPage.swift", "ArtistHeroPicture(", 1),
                              ("Mac/Manage/MacPeoplePage.swift", "Avatar(", 2)):
        assert files[name].count(view) == times, (name, view)
    # the transport keys: round keys, raised, their rings round them, a click taking the circle
    keys = flat(files["Mac/Components/MacKeys.swift"])
    assert keys.count("DWRaised(shape: Circle(),") == 2 and ".contentShape(Circle())" in keys
    assert keys.count("Circle().fill(") == 3
    # the dot under a lit toggle; the switch and its knob (the phone's .sw)
    toggle = flat(files["Look/DWToggleStyle.swift"])
    assert re.search(r"Circle\(\) \.fill\(DWPalette\.acc\)", toggle), toggle
    assert "static var roundShape: Capsule { Capsule(style: .circular) }" in CORNERS.read_text(encoding="utf-8")
    switch = files["Phone/PhoneSwitch.swift"]
    assert "DWCorners.roundShape" in switch and "Circle()" in switch
    # the find glyph is the system's magnifying glass
    assert 'Image(systemName: "' in files["Root/MacSidebarView.swift"]
    assert "magnifyingglass" in source("Root/MacSidebarView.swift")


# ----------------------------------------------------------------------------- the reader

def test_the_reader_sees_what_it_is_for():
    code = bare("let a = CoverImage(id: x, size: 4)\n    .frame(width: 4, height: 4)\n"
                "    .clipShape(DWCorners.chipShape)\n    .overlay(alignment: .top) { Text(y) }\nlet b = 1\n")
    [(start, end, stop)] = calls(code, COVER_VIEWS)
    assert code[end:stop].strip().startswith(".frame(") and code[end:stop].rstrip().endswith("{ Text(y) }")
    assert shapes(code[end:stop]) == ["DWCorners.chipShape"]
    # each shape in each way it is written - and not a name that only contains one
    for written in (".clipShape(Circle())", ".clipShape(RoundedRectangle(cornerRadius: 3))", ".clipShape(Capsule())",
                    ".clipShape(.rect(cornerRadius: 3))", ".cornerRadius(3)", ".background(x, in: DWCorners.boxShape)",
                    ".clipShape(Corners.controlShape)", ".clipShape(UnevenRoundedRectangle(topLeadingRadius: 2))",
                    ".clipShape(Ellipse())"):
        assert shapes(written) and not set(shapes(written)) <= COVER_SHAPES, written
    for clean in (".clipShape(DWCorners.coverShape)", ".clipShape(Corners.artShape)", ".clipShape(Rectangle())",
                  ".clipped()"):
        assert set(shapes(clean)) <= COVER_SHAPES, clean
    assert not shapes("DWRule(colour: DWPalette.line) .contentShape(RectangleKind.x)")
