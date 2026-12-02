#!/usr/bin/env python3
"""
Makes the iPhone and Mac app's fonts (ios/App/Fonts) from the files in ios/scripts/fonts/ - nothing is fetched. James
chose them on 1 Dec 2026 ("lets try m plus 1 regular", then "I like that a lot, let's switch it all to m plus 1"):
M PLUS 1 for the words (Typeface's text styles, Typeface.Mac.text, Typeface.Phone.text, Typeface.Look.text) and its
fixed-width face, M PLUS 1 Code, for the readouts (Typeface.Mac.mono, Phone.mono, Look.mono and Typeface.readout). They
replace 25 Nov's pair (notes/ios.md keeps their story), which replaced Noto Sans (15 Nov) and Noto Sans Mono (24 Nov);
the web app keeps Noto Sans. ios/scripts/fonts/README.md says where the sources came from (google/fonts at 1fff81ab,
downloaded once with James's yes) and holds their hashes.

- Each family is one variable font: M PLUS 1 wght 100-900, M PLUS 1 Code wght 100-700. Each weight the app draws is
  pinned with fontTools' instancer into a static TrueType font named as the app asks for it - MPLUS1-Regular, -Medium,
  -SemiBold and -Bold under the one family "M PLUS 1", MPLUS1Code-Regular and -Bold under "M PLUS 1 Code" - so
  SwiftUI's .weight() and .bold() pick the face, as they did the faces before. Static rather than variable: M PLUS 1's
  variable font's default is Thin (100), so a weight the app missed would draw hairline text; and the app names a face
  by its PostScript name (Typeface.Face, for UIKit), a static file per weight being what UIAppFonts has registered
  since 15 Nov and is known to work on the phones.
- The readouts are Regular and Bold alone, as they were drawn before: nothing in the app asks a readout for Medium
  (Typeface.Mac.MonoFace; test_ios_palette.py holds it), and SemiBold and Bold draw Bold.
- Whole: every character, the Japanese included (James, 1 Dec: "ship it whole if the size isn't crazy") - about
  1.8 MB a face, 10.9 MB in all. Not a subset.
- Each family's licence, its own OFL.txt, is copied beside its fonts under the family's name (MPLUS1-OFL.txt,
  MPLUS1Code-OFL.txt): every file in App/ lands at the bundle's root, so two of one name would collide
  (check_project.py). The two files say the same, byte for byte, as downloaded.
- Anything else in App/Fonts is removed, so the folder is exactly what this makes.

The files come out the same byte for byte from the same inputs: the variable fonts' own dates, never the time it ran.

Needs fontTools - not in the repo's .venv nor the image - in a venv of its own, outside the repo, at the version that
made the files in App/Fonts (another's instancer may write other bytes):

    python3 -m venv ~/Library/Caches/deadwax-build/fonttools-venv
    ~/Library/Caches/deadwax-build/fonttools-venv/bin/pip install fonttools==4.68.0
    ~/Library/Caches/deadwax-build/fonttools-venv/bin/python -I ios/scripts/make-fonts.py
"""

import io
import shutil
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

HERE = Path(__file__).resolve().parent
SOURCES = HERE / "fonts"
OUT = HERE.parent / "App" / "Fonts"

# Typeface.swift's words: Regular, Medium, SemiBold and Bold - M PLUS 1's variable font pinned at each weight
WORDS = ("mplus1", "MPLUS1[wght].ttf", "MPLUS1",
         {400: "Regular", 500: "Medium", 600: "SemiBold", 700: "Bold"})
# Typeface's readouts: Regular and Bold - M PLUS 1 Code's variable font pinned at each
READOUTS = ("mplus1code", "MPLUS1Code[wght].ttf", "MPLUS1Code",
            {400: "Regular", 700: "Bold"})


def pin(source: Path, weight: int) -> bytes:
    """The variable font pinned at `weight`, as a static TrueType font's bytes - its names the weight's own (its STAT
    table's: MPLUS1-Medium under the family M PLUS 1), its dates the variable font's."""
    font = TTFont(source, recalcTimestamp=False)
    static = instancer.instantiateVariableFont(font, {"wght": weight}, updateFontNames=True)
    static.recalcTimestamp = False
    data = io.BytesIO()
    static.save(data)
    return data.getvalue()


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    for folder, variable, name, weights in (WORDS, READOUTS):
        for weight, style in weights.items():
            target = OUT / f"{name}-{style}.ttf"
            target.write_bytes(pin(SOURCES / folder / variable, weight))
            made.append(target)
        shutil.copyfile(SOURCES / folder / "OFL.txt", OUT / f"{name}-OFL.txt")
        made.append(OUT / f"{name}-OFL.txt")
    for stale in sorted(set(OUT.iterdir()) - set(made)):
        if stale.is_file():
            stale.unlink()
            print(f"removed {stale.relative_to(HERE.parent.parent)}")
    for target in made:
        line = f"{target.relative_to(HERE.parent.parent)}: {target.stat().st_size} bytes"
        if target.suffix == ".ttf":
            font = TTFont(target)
            line += (f", {len(font.getGlyphOrder())} glyphs, {len(font.getBestCmap())} characters, "
                     f"weight {font['OS/2'].usWeightClass}, {font['name'].getDebugName(6)}")
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
