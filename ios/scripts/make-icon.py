#!/usr/bin/env python3
"""
Draws the app's icon - a record seen from above: the grooves, the smooth "dead wax" ring between the
last groove and the label, and the label in deadwax's purple.

The phone's (TestFlight, step 2 - notes/ios.md): the one asset catalog, App/Icon/Assets.xcassets, holding the app icon
alone - AppIcon.appiconset, one 1024-pixel image for iOS, which actool makes every size from (Assets.car, and the
AppIcon60x60@2x.png it writes beside it). Info.plist names the set (CFBundleIconName), as an upload to Apple needs.
Opaque RGB (Apple refuses an icon with transparency; iOS rounds its corners), drawn at 2x and averaged down for smooth
edges. The catalog's two Contents.json are written here too, so the whole catalog is this script's. Until 8 Dec the
icon was two loose PNGs (AppIcon60x60 at @2x and @3x) - actool was expected to need a Simulator runtime (the plan's
risk R2), which it turned out not to.

And the Mac's (the Mac app, slice 1 - notes/ios.md): the same record on macOS's rounded square. macOS's grid: on a
1024-pixel canvas the square is 824 across, 100 in from each edge, its corners' radius 185, and outside it the icon is
transparent - so these are RGBA, drawn at 4x (2x for 1024) with the square's edge averaged too. Until 14 Dec they went
into a loose AppIcon.icns written here, and the Mac's build left the catalog out; Apple refused the first Mac upload for
it (a Mac Catalyst app's icon must be in an asset catalog, named by CFBundleIconName - notes/ios.md "The Mac's icon in
the catalog"). Since then they are the same icon set's mac images, 16 to 512 points at 1x and 2x, each drawn at its
own size (a 1024 scaled down is not the same icon), and actool writes the Mac's AppIcon.icns from them: the one
producer of it, so no icns is written here. Each PNG is the very bytes the loose icns held for its size.

Needs numpy (the repo's .venv has it):

    .venv/bin/python ios/scripts/make-icon.py
"""

import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "App" / "Icon"
CATALOG = OUT / "Assets.xcassets"

# interface/styles/theme.css: --dw-bg-now-playing, --dw-bg-sheet and --accent-hover (the app's accent)
BACKGROUND = (0x12, 0x10, 0x16)
VINYL = (0x0B, 0x0A, 0x10)
GROOVE = (0x2A, 0x28, 0x33)
DEAD_WAX = (0x1C, 0x1B, 0x22)
LABEL = (0xC0, 0x84, 0xFC)
SHEEN = (0x4A, 0x45, 0x58)

SUPER = 4

# The phone's: the catalog's one icon set, its one image, and how Xcode writes a catalog's Contents.json (two spaces
# and " : ", a newline at the end) so that a catalog opened in Xcode is left as it is
APP_ICON = "AppIcon"
PHONE_IMAGE = "AppIcon-1024.png"
PHONE_SIZE = 1024
PHONE_SCALE = 2           # drawn at 2x, as the Mac's 1024 is: at 4x the arrays would take some 2 GB
CATALOG_INFO = {"info": {"author": "xcode", "version": 1}}

# The Mac's: macOS's icon grid, in 1024ths of the canvas
MAC_SQUARE = 824
MAC_RADIUS = 185
# (14 Dec) its images in the same icon set, idiom mac: each point size at 1x and 2x, as Xcode's All Sizes for macOS has
# them - 16 to 1024 pixels, the 32, 256 and 512 twice (16@2x and 32@1x, 128@2x and 256@1x, 256@2x and 512@1x)
MAC_POINTS = (16, 32, 128, 256, 512)
MAC_IMAGES = [(f"AppIcon-mac-{points}{'' if scale == 1 else '@2x'}.png", points, scale)
              for points in MAC_POINTS for scale in (1, 2)]
# the set as Xcode writes one: the phone's image as it was, then the Mac's, each entry's keys in Xcode's order
ICON_SET = {"images": [{"filename": PHONE_IMAGE, "idiom": "universal", "platform": "ios", "size": "1024x1024"}]
            + [{"filename": name, "idiom": "mac", "scale": f"{scale}x", "size": f"{points}x{points}"}
               for name, points, scale in MAC_IMAGES],
            "info": {"author": "xcode", "version": 1}}


def record(x: np.ndarray, y: np.ndarray, c: float, half: float) -> np.ndarray:
    """The record's colours at the points (x, y): centred on (c, c), its design's 1.0 `half` from the centre."""
    r = np.hypot(x - c, y - c) / half          # 0 at the centre, 1 at the edge's midpoint
    angle = np.arctan2(y - c, x - c)

    image = np.empty(x.shape + (3,))
    image[:] = BACKGROUND

    disc = r <= 0.86
    image[disc] = VINYL
    grooves = disc & (r > 0.50) & (np.sin(r * 260) > 0.55)
    image[grooves] = GROOVE
    # a soft sheen across the grooves, as light catches a record
    weight = (np.maximum(np.cos(2 * (angle - 0.8)), 0) ** 6 * 0.45)[..., None]
    sheen = (disc & (r > 0.50))[..., None]
    image = np.where(sheen, image * (1 - weight) + np.array(SHEEN) * weight, image)
    image[disc & (r > 0.40) & (r <= 0.50)] = DEAD_WAX
    image[r <= 0.40] = LABEL
    image[r <= 0.045] = BACKGROUND
    return image


def draw(size: int, scale: int = SUPER) -> np.ndarray:
    """The phone's: the record filling the square, opaque."""
    n = size * scale
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    c = (n - 1) / 2
    image = record(x, y, c, n / 2)
    small = image.reshape(size, scale, size, scale, 3).mean(axis=(1, 3))
    return np.clip(small.round(), 0, 255).astype(np.uint8)


def draw_mac(size: int) -> np.ndarray:
    """The Mac's: the record on macOS's rounded square, transparent outside it (RGBA, straight alpha)."""
    scale = SUPER if size <= 512 else 2
    n = size * scale
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    c = (n - 1) / 2
    half = n * MAC_SQUARE / 1024 / 2
    radius = n * MAC_RADIUS / 1024
    dx = np.maximum(np.abs(x - c) - (half - radius), 0)
    dy = np.maximum(np.abs(y - c) - (half - radius), 0)
    inside = (np.hypot(dx, dy) <= radius) & (np.abs(x - c) <= half) & (np.abs(y - c) <= half)
    colour = record(x, y, c, half)
    blocks = inside.reshape(size, scale, size, scale)
    count = blocks.sum(axis=(1, 3))
    summed = (colour * inside[..., None]).reshape(size, scale, size, scale, 3).sum(axis=(1, 3))
    rgb = summed / np.maximum(count, 1)[..., None]
    alpha = count / (scale * scale) * 255
    rgba = np.concatenate([rgb, alpha[..., None]], axis=-1)
    return np.clip(rgba.round(), 0, 255).astype(np.uint8)


def png(pixels: np.ndarray) -> bytes:
    height, width, channels = pixels.shape
    raw = b"".join(b"\x00" + pixels[row].tobytes() for row in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    colour = {3: 2, 4: 6}[channels]                                  # 8-bit RGB (no alpha), or RGBA
    header = struct.pack(">IIBBBBB", width, height, 8, colour, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def contents(value: dict) -> str:
    """A catalog's Contents.json as Xcode writes one."""
    return json.dumps(value, indent=2, separators=(",", " : ")) + "\n"


def main() -> int:
    icon_set = CATALOG / f"{APP_ICON}.appiconset"
    icon_set.mkdir(parents=True, exist_ok=True)
    (CATALOG / "Contents.json").write_text(contents(CATALOG_INFO), encoding="utf-8")
    (icon_set / "Contents.json").write_text(contents(ICON_SET), encoding="utf-8")
    (icon_set / PHONE_IMAGE).write_bytes(png(draw(PHONE_SIZE, PHONE_SCALE)))
    print(f"wrote {icon_set / PHONE_IMAGE} ({PHONE_SIZE}x{PHONE_SIZE}, opaque RGB) and the catalog's Contents.json")
    drawn = {}
    for name, points, scale in MAC_IMAGES:
        size = points * scale
        if size not in drawn:
            drawn[size] = png(draw_mac(size))
        (icon_set / name).write_bytes(drawn[size])
    print(f"wrote the Mac's {len(MAC_IMAGES)} images in {icon_set} ({', '.join(str(size) for size in drawn)} pixels, RGBA)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
