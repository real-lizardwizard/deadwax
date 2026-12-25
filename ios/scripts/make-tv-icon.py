#!/usr/bin/env python3
"""
Draws the Apple TV's placeholder icon and Top Shelf pictures - the phone's record (make-icon.py's) in tvOS's shapes - as
the one asset catalog of the DeadwaxTV target, TV/TVIcon.xcassets (notes/ios.md "The Apple TV, T0"). Enough for Apple to
take an upload; the real ones are design work for later.

One brand assets set, TVIcon.brandassets - the name TV.xcconfig gives actool (ASSETCATALOG_COMPILER_APPICON_NAME) -
holding what tvOS asks for:

  - the app's icon twice, each a stack of two layers which tvOS moves apart as the icon takes the focus: Icon, 400x240
    points at 1x and 2x, for the Home Screen, and IconStore, 1280x768 at 1x, for the App Store. The front layer is the record
    alone, transparent round it; the back one is the plain ground.
  - the Top Shelf's two pictures, 1920x720 and (wide) 2320x720 points, each at 1x and 2x: the record on the same ground.

Each picture is exactly its canvas's pixels, and the ones that must be opaque - the back layers and the Top Shelf's -
have no alpha channel at all (RGB), not merely an opaque one: check_project.py holds both.

Needs numpy, as make-icon.py does:

    .venv/bin/python ios/scripts/make-tv-icon.py
"""

import importlib.util
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parent / "TV" / "TVIcon.xcassets"
BRAND = "TVIcon.brandassets"

# (the stack or picture, its role in the set, its size in points, its scales): the App Store's icon is 1x alone
ICONS = [("IconStore", "primary-app-icon", (1280, 768), (1,)), ("Icon", "primary-app-icon", (400, 240), (1, 2))]
SHELVES = [("ShelfWide", "top-shelf-image-wide", (2320, 720), (1, 2)), ("Shelf", "top-shelf-image", (1920, 720), (1, 2))]
LAYERS = ("Front", "Back")                                               # the front first, as Xcode writes a stack
INFO = {"author": "xcode", "version": 1}
DISC = 0.86                                                             # the record's edge, in make-icon.py's record()
SCALE = 2                                                               # drawn at 2x and averaged down, as the phone's


def _load_icon():
    spec = importlib.util.spec_from_file_location("make_icon", HERE / "make-icon.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


icon = _load_icon()


def disc(side: int) -> np.ndarray:
    """The record alone on a square of `side` pixels (RGBA, straight alpha): transparent outside its edge."""
    n = side * SCALE
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    c = (n - 1) / 2
    inside = np.hypot(x - c, y - c) / (n / 2) <= DISC
    colour = icon.record(x, y, c, n / 2)
    count = inside.reshape(side, SCALE, side, SCALE).sum(axis=(1, 3))
    summed = (colour * inside[..., None]).reshape(side, SCALE, side, SCALE, 3).sum(axis=(1, 3))
    rgb = summed / np.maximum(count, 1)[..., None]
    alpha = count / (SCALE * SCALE) * 255
    return np.clip(np.concatenate([rgb, alpha[..., None]], axis=-1).round(), 0, 255).astype(np.uint8)


def centred(square: np.ndarray, width: int, height: int, ground: tuple) -> np.ndarray:
    """A square picture in the middle of a canvas of one colour."""
    canvas = np.empty((height, width, square.shape[2]), dtype=np.uint8)
    canvas[:] = ground
    left = (width - square.shape[1]) // 2
    canvas[:, left:left + square.shape[1]] = square
    return canvas


def picture(kind: str, width: int, height: int) -> np.ndarray:
    """A layer's or the Top Shelf's pixels: Front RGBA, the others RGB."""
    if kind == "Back":
        return centred(np.empty((height, 0, 3), dtype=np.uint8), width, height, icon.BACKGROUND)
    if kind == "Front":
        return centred(disc(height), width, height, (0, 0, 0, 0))
    return centred(icon.draw(height, SCALE), width, height, icon.BACKGROUND)


def file_name(stem: str, scale: int) -> str:
    return f"{stem}{'' if scale == 1 else f'@{scale}x'}.png"


def files() -> dict:
    """Every file of the catalog by its path in it: a Contents.json's value, or a picture as (kind, width, height)."""
    made: dict = {"Contents.json": {"info": INFO}}
    assets = []

    def image_set(folder: str, stem: str, kind: str, size: tuple, scales: tuple) -> None:
        images = []
        for scale in scales:
            name = file_name(stem, scale)
            images.append({"filename": name, "idiom": "tv", "scale": f"{scale}x"})
            made[f"{folder}/{name}"] = (kind, size[0] * scale, size[1] * scale)
        made[f"{folder}/Contents.json"] = {"images": images, "info": INFO}

    for name, role, size, scales in ICONS:
        stack = f"{BRAND}/{name}.imagestack"
        made[f"{stack}/Contents.json"] = {"info": INFO, "layers": [{"filename": f"{layer}.imagestacklayer"} for layer in LAYERS]}
        for layer in LAYERS:
            made[f"{stack}/{layer}.imagestacklayer/Contents.json"] = {"info": INFO}
            image_set(f"{stack}/{layer}.imagestacklayer/Content.imageset", f"{name}-{layer}", layer, size, scales)
        assets.append({"filename": f"{name}.imagestack", "idiom": "tv", "role": role, "size": f"{size[0]}x{size[1]}"})
    for name, role, size, scales in SHELVES:
        image_set(f"{BRAND}/{name}.imageset", name, "Shelf", size, scales)
        assets.append({"filename": f"{name}.imageset", "idiom": "tv", "role": role, "size": f"{size[0]}x{size[1]}"})
    made[f"{BRAND}/Contents.json"] = {"assets": assets, "info": INFO}
    return made


def main() -> int:
    for name, value in files().items():
        path = CATALOG / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(value, dict):
            path.write_text(icon.contents(value), encoding="utf-8")
        else:
            path.write_bytes(icon.png(picture(*value)))
    print(f"wrote {CATALOG}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
