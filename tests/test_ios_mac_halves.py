"""
The Mac's half of the shared look, pinned (the redesign, slice R1c - notes/ios.md "The redesign, slice R1c: the phone is
flat (2026-11-25)"). R1c restyled the phone through the pieces both devices draw - App/Look's buttons, chips and
switches - and "the Mac doesn't change": so what the Mac runs of each is pinned here, as R1c left it, which no other
test held (a Mac button's drop taken away passed every Mac look test).

What the Mac runs is read from the source: each `if Platform.mac { A } else { B }` as A, `Platform.mac ? a : b` as a, a
half the Mac never runs (`if !Platform.mac`, `x && !Platform.mac ? a : b`'s a) dropped, and the phone's own parts
(PHONE_ONLY - each named from a phone half alone, held below) taken out; then its code alone - comments, literals'
contents and spacing aside - digested. A deliberate change to a Mac half changes its digest here, in the same commit,
with the reason in that commit; the digest's line names the file and the part.
"""

import hashlib
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_mac_halves_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return reader.views(text)[1]


def block(code: str, at: int) -> tuple[int, int]:
    """The braces opened at or after `at`: (the `{`, its `}`)."""
    opened = code.index("{", at)
    return opened, reader.closing(code, opened)


def mac_path(code: str) -> str:
    """The code as the Mac runs it."""
    while True:
        found = re.search(r"\bif (!?)((?:\w+, )?)Platform\.mac( \|\| [^{]+)? \{", code)
        if not found:
            break
        negated, before, _ = found.groups()
        opened, closed = block(code, found.start())
        first, otherwise, end = code[opened + 1:closed], "", closed
        if re.match(r"\s*else \{", code[closed + 1:]):
            other_open, end = block(code, closed + 1)
            otherwise = code[other_open + 1:end]
        if negated:
            kept = otherwise                    # the Mac never runs `if !Platform.mac`'s half
        elif before:
            kept = f"if {before[:-2]} {{{first}}}"  # `if on, Platform.mac` is `if on` on the Mac
        else:
            kept = first                        # `Platform.mac` (or `Platform.mac || x`) is true on the Mac
        code = code[:found.start()] + kept + code[end + 1:]
    code = re.sub(r"(?:\w+ == )?[\w.]+ && !Platform\.mac \? [\w.]+ : ([\w.]+)", r"\1", code)
    code = re.sub(r"Platform\.mac \? ([\w.]+) : [\w.]+", r"\1", code)
    assert "Platform.mac" not in code, code[code.index("Platform.mac") - 80:code.index("Platform.mac") + 80]
    return code


#? the phone's own parts of the shared pieces: what the phone's halves name and the Mac's never do - R1c's flat button,
#? chip and switch, and (R2b) the switch's measure, the phone's Library row's alone (LibraryTop). (27 Nov's review) Not
#? DWChosenLine, the switch's lit line as a piece of its own: the Library's line draws it (LibraryLineEnd's LineChoice),
#? and the Mac's Library draws that line offline - LibraryView passes no desk for `.downloaded`, so AlbumsScreen's phone
#? page is the Mac's there - so the Mac reaches it, and it is pinned in DWSegmented's Mac half below
PHONE_ONLY = {
    "Look/DWButtonStyle.swift": [r"private struct DWFlatButtonBody: View \{"],
    "Look/DWChip.swift": [r"private var flat: some View \{"],
    "Look/DWSegmented.swift": [r"private var phoneSegments: some View \{",
                               r"private func phoneSegment\(_ option: Value\) -> some View \{",
                               r"struct DWSegmentedNeed: View \{"],
}
#? and the phone's lines of their own, one line each - (R1c's review) the chip's `keepsFace` among them: the Mac's chip
#? is faced whatever it says
PHONE_LINES = {
    "Look/DWChip.swift": ["@ScaledMetric(relativeTo: .footnote) private var dot = CGFloat(DWFlat.dot)",
                          "var keepsFace = false"],
}


def without_phone(name: str, code: str) -> str:
    for start in PHONE_ONLY.get(name, []):
        found = re.search(start, code)
        assert found, (name, start)
        code = code[:found.start()] + code[block(code, found.start())[1] + 1:]
    for line in PHONE_LINES.get(name, []):
        assert code.count(line) == 1, (name, line)
        code = code.replace(line, "")
    return code


def digest(code: str) -> str:
    flat = re.sub(r"\s+", " ", code.replace("@ViewBuilder", "")).strip()
    return hashlib.sha256(flat.encode("utf-8")).hexdigest()[:16]


def part(code: str, start: str) -> str:
    """One declaration: from `start` to its brace's close."""
    found = re.search(start, code)
    assert found, start
    return code[found.start():block(code, found.start())[1] + 1]


def read_statics(code: str, text: str) -> str:
    """The declarations of the statics `text` reads (`Self.pictureSide`), one line each, in their file's order - a size
    moved is a change to what the Mac draws."""
    names = set(re.findall(r"\bSelf\.(\w+)", text))
    lines = [line.strip() for line in code.splitlines()
             if (found := re.search(r"\bstatic (?:let|var) (\w+)\b", line)) and found.group(1) in names]
    assert len(lines) == len(names), (sorted(names), lines)
    return "\n".join(lines)


#? R1c's one-off screens with a Mac half: RefreshProblemNote (the Mac's Downloaded and Songs pages borrow it) and the
#? artist page's top - (R1c's review) its dispatcher with it, `hero()`, so the Mac sent to the phone's top is a change,
#? and the statics it reads (its 200 pt picture); and the review's two, the Downloaded page's first ask (the Mac's
#? Downloaded borrows it) and the empty library's See All music. (R6) The artist's top on the Mac is MacArtistPage's
#? band now - macHero and its dispatcher gone, the whole page the Mac's desk - so the band is pinned in its place, with
#? the drawing's numbers it reads, for the slices after R6 (A2, A4) that touch the artist's page. (R6's review) And the
#? band's shared reads, each drawn by both devices: the artist's picture (ArtistHeroPicture), Last.fm's credit under Top
#? Songs (LastfmCredit) and the foot under their discography (ArtistTheirFoot) - a phone-side change to one is a change
#? to the Mac's page too. (A2) And the singles' foot under that one (ArtistSinglesFoot), drawn by both devices the same way
PARTS = {
    "RefreshProblemNote": ("Library/AlbumsScreen.swift", [r"struct RefreshProblemNote: View \{"]),
    "MacArtistPage.band": ("Mac/Artist/MacArtistPage.swift", [r"    enum Drawn \{", r"private func band\("]),
    "ArtistHeroPicture": ("Artist/ArtistView.swift", [r"struct ArtistHeroPicture: View \{"]),
    "LastfmCredit": ("Artist/TopSongsSection.swift", [r"struct LastfmCredit: View \{"]),
    "ArtistTheirFoot": ("Artist/ArtistView.swift", [r"struct ArtistTheirFoot: View \{"]),
    "ArtistSinglesFoot": ("Artist/ArtistView.swift", [r"struct ArtistSinglesFoot: View \{"]),
    "FirstAskCard": ("Library/AlbumsScreen.swift", [r"struct FirstAskCard: View \{"]),
    "EmptyLibraryNote": ("Library/AlbumsScreen.swift", [r"struct EmptyLibraryNote: View \{"]),
}


def mac_halves() -> dict[str, str]:
    found = {}
    for path in sorted((APP / "Look").glob("*.swift")):
        name = path.relative_to(APP).as_posix()
        if name == "Look/DWPalette.swift":
            continue  # its colours: each `dw:` line held to dw.css's Mac root by test_ios_mac_look.py
        found[name] = digest(mac_path(without_phone(name, bare(path.read_text(encoding="utf-8")))))
    for label, (name, starts) in PARTS.items():
        code = bare((APP / name).read_text(encoding="utf-8"))
        mac = mac_path("\n".join(part(code, start) for start in starts))
        found[label] = digest(mac + "\n" + read_statics(code, mac))
    return found


#? as R1c left them - read the same way, each is R2b's code (75ea812e; the fonts, c3c461cd, changed none of them) as the
#? Mac ran it, but for R1c's moves: the chip's face into `faced`, RefreshProblemNote's words into `words`, the artist's
#? top renamed macHero. And for R1c's review's: RefreshProblemNote's face renamed `macCardFace` (the same #1c1b22, the
#? Mac's own now - its digest with the old name is the old pin, 2586cd6415e417ec); the artist's top pinned with its
#? dispatcher and its 200 (macHero alone is still a3c6345e7963ca6a); DWChip's unchanged by `keepsFace` and `.facedChip`
#? (the ternaries read as the Mac's halves); and three new, each R2b's code where the Mac draws it: DWWellField (its Mac
#? half the field as its page drew it), the Downloaded page's first ask (its words moved into `ask`) and the empty
#? library's See All music (inside its `if Platform.mac`). A change to one is a change to what the Mac draws. (R6)
#? ArtistView.macHero's pin (3acb28f11dad5501) retired with it: MacArtistPage's band is R6's own, pinned as R6 left it.
#? (R6's review) The band re-pinned (it was d2227dd82a6d4bf1): its chips take who may get albums, so "10 more to get" is
#? drawn only for them. And its three shared reads pinned as R6 left them.
#? (R9's review) The first ask takes `macRoom`, the room round it on the Mac's own Downloaded page - EdgeInsets() for
#? every other caller, so what the Mac drew there is unchanged (its digest before, f7d6bf161c90975f).
#? (R11) DWCheckbox new, pinned as R11 left it: its Mac half MacCheckbox's (13, the tick's 8 heavy on checkFill, unticked
#? sunk in the well with the line's edge, the words at the field's size beside it) - MacCheckbox kept for Settings.
#? (R18, the panel review's) Two re-pinned on purpose: the first ask's Mac half a `.box` now (DWPalette.card with the
#? line's edge, a box's corners) where the old toggled fill was, its title and line SheetLook's, Turn On and Not Now the
#? look's buttons (its pin before, 63ad9fb3f0571d83); and See All music the look's button on both devices, its `.bordered`
#? Mac half gone (72f1e022695aeff8).
#? (27 Nov's review) DWSegmented re-pinned on purpose: its Mac half now holds DWChosenLine, the switch's lit line made a
#? piece of its own (an accent line DWFlat.chosenLine high at the foot of what is chosen, hidden from VoiceOver), which
#? the Mac draws under Grid or List on its Library's offline Downloaded albums - the switch's own Mac half is unchanged
#? (its pin before, 8d680fda0b85a713).
#? (1 Dec, the Mac square - notes/ios.md "The Mac is square (1 Dec)") DWCorners re-pinned on purpose: the Mac's five
#? corners 0 (they were 4, 5, 3, 2 and 1), and a cover's own corner beside them, `cover` and `coverShape` (its pin
#? before, d27587b71394da17).
#? (2 Dec - notes/ios.md "About at the top (2 Dec)") MacArtistPage.band re-pinned on purpose: About in the band, under
#? the name's lines (Artist.dc.html's description) - the name, facts, listeners and chosen lines in a VStack of their
#? own, `if case .theirs = standing { about }` under them; nothing else in it moved (its pin before, 7c6c1f9fac106e83).
#? (About at the top's review) Re-pinned again on purpose: the picture set on the name's lines (`.nameLines`), not
#? centred on the column About grows - the chips with it - the band laid out from its top (22 above the picture,
#? `.topLeading`), and VoiceOver's order sorted in it, the name's lines, the chips, then About (its pin before,
#? 8bab096b2e92f9d9).
#? (2 Dec - notes/ios.md "Title Case (2 Dec)") Five re-pinned on purpose, each moved by one `.titled` alone and nothing
#? else: DWSegmented's option `Text(words(option).titled)` (before, a804e4bbec16c8f3), RefreshProblemNote's Try Again
#? (b1701810fad9be68), LastfmCredit's From Last.fm link (af492e61b5a3bda3), ArtistTheirFoot's Try Again
#? (f19dafdb6bb6738c) and the empty library's See All Music (856096846aa8fcf2).
#? (4 Dec - notes/ios.md "The Mac's keys and selection (U6a)") DWField re-pinned on purpose: `var find: FindHooks? = nil`
#? and `.findKeys(find, focused: $focused)` - a Mac page's Find, its Return and ↓ to its list, Escape out and ⌘F to it;
#? with nil (every phone caller, and every Mac field but the seven Finds), and on the iPhone, where Platform's `findKeys`
#? is `self`, the field as before (its pin before, b35a4a6a9fa784b8).
#? (4 Dec - notes/ios.md "The Mac's pointer (U6b)") DWButtonStyle re-pinned on purpose: the Mac's button lifts under the
#? pointer (`.btn:hover`, `.btn.pri:hover`, `.btn.red:hover` - DWPointerOver's `.onHover`, `lifted` never while dimmed,
#? `.on` unchanged), its red's face split into a Mac half that lifts and the phone's as it was; the phone's path is held
#? unchanged by tests/test_ios_mac_pointer.py (its pin before, 05ac2b1f28675581).
#? (4 Dec, U6b's review) DWButtonStyle re-pinned on purpose: DWPointerOver's Mac branch hears the pointer at every move
#? (`.onContinuousHover`, writing `over` only as it changes) and lets a lift go at the next scroll (Platform's
#? `scrollLetsGo`, `self` on the iPhone); its phone branch, `content`, and the phone's path are as they were
#? (test_the_phones_button_is_as_it_was, unchanged) - its pin before, 2403c5e50ceddc1f.
#? (6 Dec, U8b's fix round - notes/ios.md "The Mac's pressing pull-down") DWPopUp re-pinned on purpose: `most`, a width
#? the words are held to and cut short at their end - `var most: CGFloat? = nil`, and `if let most { Text(words)
#? .truncationMode(.tail) .frame(width: most, alignment: .leading) } else { Text(words) }`. Only the album you don't
#? have's Pressing ▾ passes one, in its toolbar's last fit; every other pop-up, and the phone's path, draw `Text(words)`
#? as before (tests/test_ios_pressing_menu.py's no-other-pop-up pin) - its pin before, cbc9e3a3694aa415.
#? (6 Dec, U8b's second fix commit) DWPopUp re-pinned on purpose: `.lineLimit(1)` on the words in `most`'s branch alone,
#? so a cut name stays on one line whether or not DWButtonStyle's body reaches a menu's label; the else, `Text(words)`,
#? unchanged - its pin before, 9be4e5e3c9536772.
#? (9 Dec, A2 - notes/ios.md "Singles & EPs on the artist page (A2)") Two re-pinned on purpose and one new.
#? MacArtistPage.band: its `Drawn` gained `type` (120, the discography's Type column) and nothing in the band moved - with
#? that one line taken out it digests as before, 00285c5454f54f70. ArtistTheirFoot: it takes `singlesAgain`, reads
#? ArtistJoin.foot once (`let foot`), says the singles' empty words when they were asked (`none(studio:singles:)`) and
#? draws ArtistSinglesFoot under its own (its pin before, a7f3114dd25adb24). ArtistSinglesFoot new, the singles' foot
#? both devices draw - Loading their singles and EPs…, MusicBrainz away with Try Again, cut short, none found - pinned as
#? A2 left it.
PINNED = {
    "Look/DWButtonStyle.swift": "caef27f60198bb4d",
    "Look/DWCheckbox.swift": "fde34df0a439b8bb",
    "Look/DWChip.swift": "cf86e3708a29bfc1",
    "Look/DWCorners.swift": "83374adce74fcc79",
    "Look/DWField.swift": "432eaad28dbd79ab",
    "Look/DWMeter.swift": "12f478f7c6fea571",
    "Look/DWPopUp.swift": "cb95f3119c6bf5be",
    "Look/DWRaised.swift": "77fc96aaa37dfee4",
    "Look/DWSegmented.swift": "5c127c4ae002beb5",
    "Look/DWToggleStyle.swift": "1d0c62c233c1c4c6",
    "Look/DWWellField.swift": "24c48997e0b50edb",
    "RefreshProblemNote": "1dd0d70e9e5d1d10",
    "MacArtistPage.band": "d69820258dc0407b",
    "ArtistHeroPicture": "b5675aaf499b0d15",
    "LastfmCredit": "676280bc862936aa",
    "ArtistTheirFoot": "c35f3bf45ee0e2d7",
    "ArtistSinglesFoot": "76b26761c8794cdb",
    "FirstAskCard": "c7e1aaca1d094c1b",
    "EmptyLibraryNote": "400b858426223513",
}


def test_the_macs_half_of_each_shared_piece_is_pinned():
    found = mac_halves()
    assert found == PINNED, {name: value for name, value in found.items() if PINNED.get(name) != value}


def test_the_phones_own_parts_are_named_from_the_phone_alone():
    # what PHONE_ONLY takes out, the Mac never reaches: each part named only in a phone half
    for name, starts in PHONE_ONLY.items():
        code = bare((APP / name).read_text(encoding="utf-8"))
        mac = mac_path(without_phone(name, code))
        for start in starts:
            word = re.match(r"(?:private )?(?:struct|var|func) (\w+)", start.replace("\\", "")).group(1)
            assert not re.search(rf"\b{word}\b", mac), f"{name}: the Mac reaches {word}"
    # the switch's measure is the phone's Library row's: no Mac page names it
    mac_pages = [path.name for path in sorted((APP / "Mac").rglob("*.swift"))
                 if "DWSegmentedNeed" in path.read_text(encoding="utf-8")]
    library_top = (APP / "Library" / "LibraryTop.swift").read_text(encoding="utf-8")
    assert not mac_pages and "DWSegmentedNeed(words: pages)" in library_top
    chip = mac_path(without_phone("Look/DWChip.swift", bare((APP / "Look" / "DWChip.swift").read_text(encoding="utf-8"))))
    assert "dot" not in re.findall(r"\b\w+\b", chip)
    # (R1c's review) and the New mark's kept face is the phone's alone: the Mac's chip names none of it
    assert not re.search(r"\bkeepsFace\b|\.facedChip\b|\bDWFlat\.", chip), chip
    # (R6) the artist's page on the Mac is its desk, MacArtistPage, top to foot: the phone's top and the phone's rows
    # unreached - the band pinned above, with its picture 88
    artist = bare((APP / "Artist" / "ArtistView.swift").read_text(encoding="utf-8"))
    body = part(artist, r"    var body: some View \{")
    branch = re.search(r"if let desk, Platform\.mac \{", body)
    assert branch, "the desk's branch"
    opened, closed = block(body, branch.start())
    assert re.sub(r"\s+", " ", body[opened + 1:closed]).strip().startswith("desk(artistDesk(rows: rows,")
    assert re.match(r"\s*else \{", body[closed + 1:]), "the phone's page its else"
    assert "macHero" not in artist and "private func hero(" not in artist
    for phone in ("phoneHero(", "albumsList(", "strip(", "topSongs("):
        assert phone not in body[opened:closed], phone
    mac_page = bare((APP / "Mac" / "Artist" / "MacArtistPage.swift").read_text(encoding="utf-8"))
    assert "static let picture: CGFloat = 88" in part(mac_page, r"    enum Drawn \{")


def test_the_mac_path_is_read_as_the_mac_runs_it():
    code = bare("if Platform.mac { a } else { b } if !Platform.mac { c } if on, Platform.mac { d } "
                "if Platform.mac || kind == .pri { e } else { f } x(Platform.mac ? g : h) y(size == .large && "
                "!Platform.mac ? i : j)")
    assert re.sub(r"\s+", " ", mac_path(code)).strip() == "a if on { d } e x(g) y(j)"
