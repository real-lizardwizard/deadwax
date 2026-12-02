"""
The iPhone and Mac app's faces, measured from the fonts it bundles (ios/App/Fonts) - one place every fit test in
tests/test_ios_*.py takes a width from (notes/ios.md "The app's fonts: M PLUS 1 and M PLUS 1 Code (1 Dec)"). Not a test
itself: the look tests load it beside them, as they load each other.

Each width is the line CoreText draws (a SwiftUI Text's, its default features on): the characters' glyphs, joined by
the face's `liga` ligatures, their advances and their `kern` pairs, read from the TrueType file by hand (its cmap, hmtx,
GSUB and GPOS - the suite has no fontTools), at the face the words are drawn in. (1 Dec) The 25 Nov face's kerning only
ever narrowed a line, so its advances alone were summed, a width from above; M PLUS 1's goes both ways ("Artists" wider
than its letters, "Playlists" narrower) and its ff, ffi and ffl are one glyph each, narrower than their letters, so
both are read here. Every sentence the fit tests measure came out as CoreText laid it out on this Mac
(MOST_CORETEXT_DIFFERED, below). M PLUS 1 Code has no kerning, and no ligature a title would meet: every character it
has outside the Japanese is half an em (a combining mark none). Re-run every fit test after a font changes: none keeps
a width of its own.

- `words(text, points, weight)`: M PLUS 1 - "regular", "medium", "semibold" or "bold".
- `readout(text, points, bold=False)`: M PLUS 1 Code, Regular or Bold (the app bundles no Medium or SemiBold of it).
- `shaped(text, name)`: a sentence's width in a face by its PostScript name, in ems - what the two above scale.
- `face(name)`: a face's advances by code point, in ems, and `lacks(text, name)` what it can't draw - a character
  neither face has falls back to iOS's own font, whose width this can't know, so a fit test measuring one fails.
- `vertical(name)`: a face's line, in ems - its ascender, descender (negative, under the baseline) and line gap, as
  Apple's CoreText takes them (the hhea table's).
"""

from functools import lru_cache
from pathlib import Path

FONTS = Path(__file__).resolve().parent.parent / "ios" / "App" / "Fonts"
WORDS = {"regular": "MPLUS1-Regular", "medium": "MPLUS1-Medium", "semibold": "MPLUS1-SemiBold", "bold": "MPLUS1-Bold"}
READOUTS = {False: "MPLUS1Code-Regular", True: "MPLUS1Code-Bold"}
# CoreText's own line width (ligatures and kerning on) beside this module's, at the most they differed, in points, for
# every sentence the fit tests measure (recorded from a whole run of the ios tests, 1 Dec: 265 sentences at 659 sizes and
# faces, laid out on this Mac with the bundled faces): never, to a thousandth of a point. Their advances alone had come
# out up to 0.019 em narrower than CoreText's line ("Artists": its Ar and rt kerned apart) and up to 0.43 em wider over
# a sentence (Server settings' "Revert to the environment (http://navidrome:4533)"; "Shuffle" 0.106, its ff one glyph)
MOST_CORETEXT_DIFFERED = 0.0


def _u16(data: bytes, at: int) -> int:
    return int.from_bytes(data[at:at + 2], "big")


def _tables(data: bytes) -> dict:
    return {data[12 + 16 * i:16 + 16 * i].decode("latin-1"): int.from_bytes(data[20 + 16 * i:24 + 16 * i], "big")
            for i in range(_u16(data, 4))}


def _cmap(data: bytes, start: int) -> dict:
    """Code point -> glyph, from the (3, 1) format 4 subtable (the Basic Multilingual Plane: every character the app's
    words and readouts are measured in)."""
    for index in range(_u16(data, start + 2)):
        record = start + 4 + 8 * index
        if (_u16(data, record), _u16(data, record + 2)) != (3, 1):
            continue
        table = start + int.from_bytes(data[record + 4:record + 8], "big")
        assert _u16(data, table) == 4
        segments = _u16(data, table + 6) // 2
        ends, starts = table + 14, table + 16 + 2 * segments
        deltas, offsets = table + 16 + 4 * segments, table + 16 + 6 * segments
        found = {}
        for i in range(segments):
            first, last = _u16(data, starts + 2 * i), _u16(data, ends + 2 * i)
            delta, offset = _u16(data, deltas + 2 * i), _u16(data, offsets + 2 * i)
            for code in range(first, last + 1):
                if code == 0xFFFF:
                    continue
                if offset == 0:
                    glyph = (code + delta) & 0xFFFF
                else:
                    glyph = _u16(data, offsets + 2 * i + offset + 2 * (code - first))
                    glyph = (glyph + delta) & 0xFFFF if glyph else 0
                if glyph:
                    found[code] = glyph
        return found
    raise AssertionError("no (3, 1) cmap")


@lru_cache(maxsize=None)
def face(name: str) -> dict:
    """A face's advance widths by code point, in ems."""
    data = (FONTS / f"{name}.ttf").read_bytes()
    tables = _tables(data)
    units = _u16(data, tables["head"] + 18)
    metrics = _u16(data, tables["hhea"] + 34)
    hmtx = tables["hmtx"]
    advances = [_u16(data, hmtx + 4 * i) for i in range(metrics)]
    return {code: (advances[glyph] if glyph < metrics else advances[-1]) / units
            for code, glyph in _cmap(data, tables["cmap"]).items()}


@lru_cache(maxsize=None)
def _font(name: str) -> tuple:
    """A face's bytes, its tables, its units to the em, its code points' glyphs and its glyphs' advances (in units)."""
    data = (FONTS / f"{name}.ttf").read_bytes()
    tables = _tables(data)
    metrics = _u16(data, tables["hhea"] + 34)
    advances = [_u16(data, tables["hmtx"] + 4 * i) for i in range(metrics)]
    return data, tables, _u16(data, tables["head"] + 18), _cmap(data, tables["cmap"]), advances


def _coverage(data: bytes, at: int) -> list:
    """A coverage table's glyphs, in coverage order."""
    if _u16(data, at) == 1:
        return [_u16(data, at + 4 + 2 * i) for i in range(_u16(data, at + 2))]
    assert _u16(data, at) == 2
    found = []
    for i in range(_u16(data, at + 2)):
        found.extend(range(_u16(data, at + 4 + 6 * i), _u16(data, at + 6 + 6 * i) + 1))
    return found


def _classes(data: bytes, at: int) -> dict:
    if _u16(data, at) == 1:
        first = _u16(data, at + 2)
        return {first + i: _u16(data, at + 6 + 2 * i) for i in range(_u16(data, at + 4))}
    assert _u16(data, at) == 2
    found = {}
    for i in range(_u16(data, at + 2)):
        record = at + 4 + 6 * i
        for glyph in range(_u16(data, record), _u16(data, record + 2) + 1):
            found[glyph] = _u16(data, record + 4)
    return found


def _signed(value: int) -> int:
    return value - 0x10000 if value & 0x8000 else value


def _feature_lookups(name: str, table: str, tag: bytes) -> list:
    """The offsets of the lookups a GSUB or GPOS feature names, in the lookup list's order (the order they apply in)."""
    data, tables, *_ = _font(name)
    if table not in tables:
        return []
    start = tables[table]
    features, lookups = start + _u16(data, start + 6), start + _u16(data, start + 8)
    wanted = set()
    for i in range(_u16(data, features)):
        record = features + 2 + 6 * i
        if data[record:record + 4] == tag:
            feature = features + _u16(data, record + 4)
            wanted.update(_u16(data, feature + 4 + 2 * j) for j in range(_u16(data, feature + 2)))
    return [lookups + _u16(data, lookups + 2 + 2 * index) for index in sorted(wanted)]


@lru_cache(maxsize=None)
def _ligatures(name: str) -> tuple:
    """The `liga` feature's ligatures (on by default, as in a SwiftUI Text): each lookup's subtables, as {first glyph:
    [(the glyphs after it, the ligature)]} in the font's order - M PLUS 1's ff, ffi and ffl draw narrower than their
    letters (fi and fl don't), and both faces have one of their makers' name."""
    data, *_ = _font(name)
    found = []
    for lookup in _feature_lookups(name, "GSUB", b"liga"):
        assert _u16(data, lookup) == 4, f"{name}: a liga lookup of type {_u16(data, lookup)}"
        subtables = []
        for j in range(_u16(data, lookup + 4)):
            sub = lookup + _u16(data, lookup + 6 + 2 * j)
            assert _u16(data, sub) == 1
            firsts = _coverage(data, sub + _u16(data, sub + 2))
            sets = {}
            for k in range(_u16(data, sub + 4)):
                ligature_set = sub + _u16(data, sub + 6 + 2 * k)
                entries = []
                for m in range(_u16(data, ligature_set)):
                    ligature = ligature_set + _u16(data, ligature_set + 2 + 2 * m)
                    rest = tuple(_u16(data, ligature + 4 + 2 * n) for n in range(_u16(data, ligature + 2) - 1))
                    entries.append((rest, _u16(data, ligature)))
                sets[firsts[k]] = entries
            subtables.append(sets)
        found.append(subtables)
    return tuple(found)


@lru_cache(maxsize=None)
def _kerning(name: str) -> tuple:
    """The face's kerning as CoreText draws it by default (a SwiftUI Text's): the GPOS `kern` feature's pair lookups,
    in the lookup list's order, each deciding a pair by the first of its subtables that covers the pair's first glyph
    (format 1 only when it lists the second), the lookups' adjustments added. M PLUS 1's are all pair lookups of
    formats 1 and 2 adjusting the first glyph's advance alone; M PLUS 1 Code has no `kern`. Each lookup a list of its
    subtables: (coverage, pairs by first glyph, None) for format 1, (coverage, first classes, (second classes, rows))
    for format 2, every adjustment in font units."""
    data, *_ = _font(name)
    found = []
    for lookup in _feature_lookups(name, "GPOS", b"kern"):
        assert _u16(data, lookup) == 2, f"{name}: a kern lookup of type {_u16(data, lookup)}"
        subtables = []
        for j in range(_u16(data, lookup + 4)):
            sub = lookup + _u16(data, lookup + 6 + 2 * j)
            form, first_format, second_format = _u16(data, sub), _u16(data, sub + 4), _u16(data, sub + 6)
            assert second_format == 0, f"{name}: a pair adjusting its second glyph"
            size = 2 * bin(first_format).count("1")
            # the XAdvance's place in a value record: after an XPlacement and a YPlacement, where there are
            advance = 2 * bin(first_format & 0x3).count("1") if first_format & 0x4 else None
            covered = _coverage(data, sub + _u16(data, sub + 2))
            if form == 1:
                pairs = {}
                for k in range(_u16(data, sub + 8)):
                    pair_set = sub + _u16(data, sub + 10 + 2 * k)
                    seconds = {}
                    for m in range(_u16(data, pair_set)):
                        record = pair_set + 2 + (2 + size) * m
                        seconds[_u16(data, record)] = (_signed(_u16(data, record + 2 + advance))
                                                       if advance is not None else 0)
                    pairs[covered[k]] = seconds
                subtables.append((set(covered), pairs, None))
            else:
                assert form == 2
                firsts, seconds = _classes(data, sub + _u16(data, sub + 8)), _classes(data, sub + _u16(data, sub + 10))
                count1, count2 = _u16(data, sub + 12), _u16(data, sub + 14)
                rows = [[(_signed(_u16(data, sub + 16 + (count2 * c1 + c2) * size + advance))
                          if advance is not None else 0) for c2 in range(count2)] for c1 in range(count1)]
                subtables.append((set(covered), firsts, (seconds, rows)))
        found.append(subtables)
    return tuple(found)


def _shaped(text: str, name: str) -> list:
    """`text`'s glyphs as the face draws them by default: its characters' glyphs, then its ligatures."""
    glyphs = [_font(name)[3][ord(c)] for c in text]
    for subtables in _ligatures(name):
        made, at = [], 0
        while at < len(glyphs):
            for sets in subtables:
                matched = next(((rest, ligature) for rest, ligature in sets.get(glyphs[at], [])
                                if tuple(glyphs[at + 1:at + 1 + len(rest)]) == rest), None)
                if matched:
                    made.append(matched[1])
                    at += 1 + len(matched[0])
                    break
            else:
                made.append(glyphs[at])
                at += 1
        glyphs = made
    return glyphs


def _pairs(glyphs: list, name: str) -> int:
    """What the glyphs' pairs add to their width, in font units (negative: narrower)."""
    total = 0
    for first, second in zip(glyphs, glyphs[1:]):
        for subtables in _kerning(name):
            for covered, firsts, classes in subtables:
                if first not in covered:
                    continue
                if classes is None:
                    if second not in firsts.get(first, {}):
                        continue
                    total += firsts[first][second]
                else:
                    seconds, rows = classes
                    total += rows[firsts.get(first, 0)][seconds.get(second, 0)]
                break
    return total


def shaped(text: str, name: str) -> float:
    """`text`'s width in a face, in ems: its glyphs' advances once ligated, and its pairs' kerning."""
    _, _, units, _, advances = _font(name)
    glyphs = _shaped(text, name)
    return (sum(advances[min(glyph, len(advances) - 1)] for glyph in glyphs) + _pairs(glyphs, name)) / units


def lacks(text: str, name: str) -> str:
    """The characters of `text` the face has no glyph for."""
    advances = face(name)
    return "".join(sorted({c for c in text if ord(c) not in advances}))


def _sum(text: str, points: float, name: str) -> float:
    missing = lacks(text, name)
    assert not missing, f"{name} has no {missing!r}: it would draw in iOS's font, whose width isn't known here"
    return shaped(text, name) * points


def words(text: str, points: float, weight: str = "regular") -> float:
    """`text`'s width at `points` in M PLUS 1 at a weight."""
    return _sum(text, points, WORDS[weight])


def readout(text: str, points: float, bold: bool = False) -> float:
    """`text`'s width at `points` in M PLUS 1 Code."""
    return _sum(text, points, READOUTS[bold])


@lru_cache(maxsize=None)
def vertical(name: str) -> tuple:
    """A face's ascender, descender and line gap, in ems (hhea's: CoreText's line)."""
    data = (FONTS / f"{name}.ttf").read_bytes()
    tables = _tables(data)
    units = _u16(data, tables["head"] + 18)

    def signed(at: int) -> int:
        value = _u16(data, tables["hhea"] + at)
        return value - 0x10000 if value & 0x8000 else value

    return signed(4) / units, signed(6) / units, signed(8) / units
