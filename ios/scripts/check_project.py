#!/usr/bin/env python3
"""
Checks the iPhone app's project files without Xcode - what can be checked on Linux before a push
(ios/scripts/check-linux.sh, and ios.yml's ubuntu job). Standard library only.

  - the .pbxproj parses (an old-style "OpenStep" plist, which plistlib can't read - parsed here),
    every object it names exists, it has one target and it is an app (no extensions: each would be
    another App ID on a free account), its synchronized folder and local package are where it says,
    and the package makes the products the target links;
  - the shared scheme builds that target;
  - the xcconfigs give the bundle id, the app's version and the deployment target, include the
    gitignored Local.xcconfig, and commit no team;
  - Info.plist has the keys the app needs: ATS open for plain http (NSAllowsArbitraryLoads ALONE -
    beside NSAllowsLocalNetworking it is ignored), the Local Network text, background audio, a launch
    screen without a storyboard, and the loose-PNG icons it names, each an opaque PNG of its size; and
    plain text as a document type, Alternate, handed over as a copy (an EQ file shared to deadwax, eq.md 3.9);
    and (app 0.9, phase3-autodownload.md 2.9) your library in the background: UIBackgroundModes exactly audio,
    fetch, processing, in the order ios.yml reads them, and BGTaskSchedulerPermittedIdentifiers exactly the two
    identifiers Core's LibraryBackground registers - for an identifier missing there BGTaskScheduler.register
    returns false and its task never runs;
  - no asset catalog, storyboard, xib or entitlements file anywhere under ios/ (the plan's risk R2: actool
    and ibtool need a Simulator runtime James's Mac doesn't have; and a free account has no use for
    entitlements);
  - (the Mac app, slice 1 - notes/ios.md) the Mac's build: SUPPORTS_MACCATALYST YES, its bundle id never derived, and
    every Mac setting [sdk=macosx*] - the Mac idiom, Info-Mac.plist, the App Sandbox and the outgoing network as build
    settings, and a file the person chooses read and (slice 6) one they save written (no entitlements file, no profile), each after the plain setting it qualifies (a plain one after it hides
    it) - and no MACOSX_DEPLOYMENT_TARGET; Info-Mac.plist is Info.plist with
    exactly the Mac's differences (MAC_PLIST), so the two can't drift - (slice 2) one of them a value inside a
    dictionary both have, the scene manifest's UIApplicationSupportsMultipleScenes, YES on the Mac (its window closed,
    the music plays on) and NO on the iPhone, held so; and the Mac's icon, AppIcon.icns, holds its
    images (a 1024-pixel one opaque at its centre, transparent at its corners).

    python3 ios/scripts/check_project.py      # exit 0 and "ok", or every problem and exit 1
"""

import plistlib
import re
import struct
import sys
import zlib
from pathlib import Path

IOS = Path(__file__).resolve().parent.parent
PROJECT = IOS / "Deadwax.xcodeproj"
BUNDLE_ID = "net.lizardlounge.deadwax"
MARKETING_VERSION = "0.13"
BUILD = "13"
DEPLOYMENT_TARGET = "17.0"
BACKGROUND_MODES = ["audio", "fetch", "processing"]
IGNORED_BESIDE_LOCAL = ("NSAllowsLocalNetworking", "NSAllowsArbitraryLoadsForMedia", "NSAllowsArbitraryLoadsInWebContent")

# The Mac app (slice 1): its settings in Base.xcconfig, and how its Info-Mac.plist differs from Info.plist - nothing else
MAC_SETTINGS = {
    "SUPPORTS_MACCATALYST": "YES",
    "DERIVE_MACCATALYST_PRODUCT_BUNDLE_IDENTIFIER": "NO",
    "TARGETED_DEVICE_FAMILY[sdk=macosx*]": "6",
    "INFOPLIST_FILE[sdk=macosx*]": "Config/Info-Mac.plist",
    "ENABLE_APP_SANDBOX[sdk=macosx*]": "YES",
    "ENABLE_OUTGOING_NETWORK_CONNECTIONS[sdk=macosx*]": "YES",
    "ENABLE_USER_SELECTED_FILES[sdk=macosx*]": "readwrite",         # the EQ's Open panel, and (slice 6) its Save panel
}
MAC_PLIST = {
    # macOS refuses LSSupportsOpeningDocumentsInPlace NO (and opens a file in place: EQImport reads it under its scope)
    "remove": ("LSSupportsOpeningDocumentsInPlace",),
    "set": {
        "CFBundleName": "deadwax",                                  # the menu bar: About, Hide and Quit deadwax
        "CFBundleIconFile": "AppIcon",                              # App/Icon/AppIcon.icns
        "LSApplicationCategoryType": "public.app-category.music",
        "NSSupportsAutomaticTermination": False,                    # a music player is never quit by macOS while it
        "NSSupportsSuddenTermination": False,                       # plays with no window in front
    },
    # (slice 2) a value inside a dictionary both have: the rest of that dictionary still the phone's, key for key
    "within": {
        # macOS quits a one-scene Catalyst app as its window closes: with scenes, the window closes and the music plays on
        # (decision 4), the Dock's icon opening it again. The iPhone keeps its one scene (NO) - checked too
        "UIApplicationSceneManifest": {"UIApplicationSupportsMultipleScenes": True},
    },
}
# what the iPhone's Info.plist holds where the Mac's differs within (its one scene)
PHONE_WITHIN = {"UIApplicationSceneManifest": {"UIApplicationSupportsMultipleScenes": False}}
MAC_ICNS = "AppIcon.icns"
# the icns's image types and their sizes (make-icon.py's MAC_TYPES among them)
ICNS_SIZES = {"icp4": 16, "icp5": 32, "icp6": 64, "ic07": 128, "ic08": 256, "ic09": 512, "ic10": 1024,
              "ic11": 32, "ic12": 64, "ic13": 256, "ic14": 512}


# ----------------------------------------------------------------------------- the OpenStep plist

class OpenStepError(ValueError):
    pass


def parse_openstep(text: str):
    """An old-style plist: dictionaries { k = v; }, arrays ( a, b, ), strings quoted or bare."""
    at = 0

    def skip():
        nonlocal at
        while at < len(text):
            if text[at].isspace():
                at += 1
            elif text.startswith("//", at):
                end = text.find("\n", at)
                at = len(text) if end < 0 else end + 1
            elif text.startswith("/*", at):
                end = text.find("*/", at + 2)
                if end < 0:
                    raise OpenStepError("an unclosed comment")
                at = end + 2
            else:
                return

    def value():
        nonlocal at
        skip()
        if at >= len(text):
            raise OpenStepError("the file ends where a value should be")
        ch = text[at]
        if ch == "{":
            at += 1
            result = {}
            while True:
                skip()
                if text[at] == "}":
                    at += 1
                    return result
                key = value()
                skip()
                if text[at] != "=":
                    raise OpenStepError(f"expected = after {key!r} at {at}")
                at += 1
                result[key] = value()
                skip()
                if text[at] != ";":
                    raise OpenStepError(f"expected ; after the value of {key!r} at {at}")
                at += 1
        if ch == "(":
            at += 1
            result = []
            while True:
                skip()
                if text[at] == ")":
                    at += 1
                    return result
                result.append(value())
                skip()
                if text[at] == ",":
                    at += 1
                elif text[at] != ")":
                    raise OpenStepError(f"expected , or ) at {at}")
        if ch == '"':
            at += 1
            out = []
            while text[at] != '"':
                if text[at] == "\\":
                    at += 1
                    out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\"}.get(text[at], text[at]))
                else:
                    out.append(text[at])
                at += 1
            at += 1
            return "".join(out)
        match = re.compile(r"[A-Za-z0-9_$+/:.\-<>]+").match(text, at)
        if not match:
            raise OpenStepError(f"unexpected {text[at]!r} at {at}")
        at = match.end()
        return match.group(0)

    result = value()
    skip()
    if at != len(text):
        raise OpenStepError(f"text after the end at {at}")
    return result


# ----------------------------------------------------------------------------- the checks

def check_pbxproj(problems: list) -> dict:
    path = PROJECT / "project.pbxproj"
    try:
        project = parse_openstep(path.read_text(encoding="utf-8"))
    except (OSError, OpenStepError, IndexError) as error:
        problems.append(f"{path}: doesn't parse: {error}")
        return {}
    objects = project.get("objects", {})
    if project.get("objectVersion") != "77":
        problems.append(f"objectVersion is {project.get('objectVersion')}, not 77 (synchronized folders need Xcode 16+)")

    ids = set(objects)
    for oid, obj in objects.items():
        for ref in _references(obj):
            if ref not in ids:
                problems.append(f"{oid} ({obj.get('isa')}) names {ref}, which isn't in the project")

    root = objects.get(project.get("rootObject", ""), {})
    if root.get("isa") != "PBXProject":
        problems.append("rootObject isn't the PBXProject")
        return {}
    targets = [objects.get(t, {}) for t in root.get("targets", [])]
    if len(targets) != 1:
        problems.append(f"{len(targets)} targets; the app is one target, with no extensions")
    natives = [t for t in objects.values() if t.get("isa") in ("PBXNativeTarget", "PBXAggregateTarget", "PBXLegacyTarget")]
    for target in natives:
        if target.get("productType") != "com.apple.product-type.application":
            problems.append(f"target {target.get('name')} is a {target.get('productType')}: only the app itself (each extension is another App ID)")
    target = targets[0] if targets else {}

    groups = [objects.get(g, {}) for g in target.get("fileSystemSynchronizedGroups", [])]
    if [g.get("path") for g in groups] != ["App"]:
        problems.append("the target's synchronized folder isn't App/")
    for group in groups:
        if group.get("isa") != "PBXFileSystemSynchronizedRootGroup" or not (IOS / group.get("path", "")).is_dir():
            problems.append(f"the synchronized folder {group.get('path')} is missing")

    packages = [objects.get(p, {}) for p in root.get("packageReferences", [])]
    local = [p for p in packages if p.get("isa") == "XCLocalSwiftPackageReference"]
    if len(local) != 1 or not (IOS / local[0].get("relativePath", "") / "Package.swift").is_file():
        problems.append("the project doesn't reference the local DeadwaxKit package")
    manifest = (IOS / "DeadwaxKit" / "Package.swift").read_text(encoding="utf-8")
    products = set(re.findall(r'\.library\(name:\s*"([^"]+)"', manifest))
    linked = {objects.get(d, {}).get("productName") for d in target.get("packageProductDependencies", [])}
    if linked != {"DeadwaxCore", "DeadwaxAudio", "DeadwaxTurntable"}:
        problems.append(f"the target links {sorted(n for n in linked if n)}, not DeadwaxCore, DeadwaxAudio and DeadwaxTurntable")
    for name in linked - products:
        problems.append(f"the target links {name}, which Package.swift doesn't make")

    configs = objects.get(root.get("buildConfigurationList", ""), {}).get("buildConfigurations", [])
    named = {objects[c].get("name"): objects[c] for c in configs if c in objects}
    for name, xcconfig in (("Debug", "Debug.xcconfig"), ("Release", "Release.xcconfig")):
        ref = objects.get(named.get(name, {}).get("baseConfigurationReference", ""), {})
        if ref.get("path") != xcconfig or not (IOS / "Config" / xcconfig).is_file():
            problems.append(f"the project's {name} configuration isn't based on Config/{xcconfig}")
    for obj in objects.values():
        if obj.get("isa") == "XCBuildConfiguration" and "DEVELOPMENT_TEAM" in obj.get("buildSettings", {}):
            problems.append("a team is committed in the .pbxproj: it belongs in the gitignored Config/Local.xcconfig")
    return {"target_id": root.get("targets", [""])[0], "target": target}


def _references(value):
    if isinstance(value, dict):
        for key, inner in value.items():
            if key in ("remoteGlobalIDString",):
                continue
            yield from _references(inner)
    elif isinstance(value, list):
        for inner in value:
            yield from _references(inner)
    elif isinstance(value, str) and re.fullmatch(r"[0-9A-F]{24}", value):
        yield value


def check_scheme(problems: list, target_id: str) -> None:
    path = PROJECT / "xcshareddata" / "xcschemes" / "Deadwax.xcscheme"
    if not path.is_file():
        problems.append("there is no shared Deadwax scheme (xcodebuild -scheme Deadwax needs one)")
        return
    text = path.read_text(encoding="utf-8")
    blueprints = set(re.findall(r'BlueprintIdentifier = "([0-9A-F]{24})"', text))
    if blueprints != {target_id}:
        problems.append(f"the scheme builds {sorted(blueprints)}, not the target {target_id}")
    if 'BuildableName = "Deadwax.app"' not in text:
        problems.append("the scheme's product isn't Deadwax.app")


XCCONFIG_LINE = re.compile(r"([A-Za-z0-9_]+(?:\[[^\]]*\])*)\s*=\s*(.*)")


def xcconfig_lines(name: str) -> list:
    """An xcconfig's settings in the order it sets them, as (key, value). A conditional one (`KEY[sdk=macosx*]`) is a
    key of its own, so the iPhone's `KEY` is read as it was."""
    settings = []
    for line in (IOS / "Config" / name).read_text(encoding="utf-8").splitlines():
        line = line.split("//", 1)[0].strip()
        match = XCCONFIG_LINE.fullmatch(line)
        if match and not line.startswith("#"):
            settings.append((match.group(1), match.group(2).strip()))
    return settings


def xcconfig(name: str) -> dict:
    """An xcconfig's settings, the last of each key winning."""
    return dict(xcconfig_lines(name))


def check_xcconfigs(problems: list) -> dict:
    base = xcconfig("Base.xcconfig")
    wanted = {"PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID, "MARKETING_VERSION": MARKETING_VERSION,
              "CURRENT_PROJECT_VERSION": BUILD, "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET,
              "PRODUCT_NAME": "Deadwax", "INFOPLIST_FILE": "Config/Info.plist", "GENERATE_INFOPLIST_FILE": "NO",
              "SDKROOT": "iphoneos", "CODE_SIGN_STYLE": "Automatic"}
    for key, value in wanted.items():
        if base.get(key) != value:
            problems.append(f"Base.xcconfig: {key} is {base.get(key)!r}, not {value!r}")
    text = (IOS / "Config" / "Base.xcconfig").read_text(encoding="utf-8")
    if '#include? "Local.xcconfig"' not in text:
        problems.append('Base.xcconfig doesn\'t #include? "Local.xcconfig" (where the team id lives)')
    for name in ("Base.xcconfig", "Debug.xcconfig", "Release.xcconfig"):
        if "DEVELOPMENT_TEAM" in xcconfig(name):
            problems.append(f"{name} sets DEVELOPMENT_TEAM: a team belongs in the gitignored Local.xcconfig")
    for name in ("Debug.xcconfig", "Release.xcconfig"):
        if '#include "Base.xcconfig"' not in (IOS / "Config" / name).read_text(encoding="utf-8"):
            problems.append(f"{name} doesn't include Base.xcconfig")
    check_mac_settings(base, problems)
    return base


def check_mac_settings(base: dict, problems: list) -> None:
    """(The Mac app, slice 1) Each Mac setting as MAC_SETTINGS has it; every other conditional setting is the Mac's
    too and named there, so nothing changes the iPhone's build by the back door; the phone's own TARGETED_DEVICE_FAMILY
    as it was; and no MACOSX_DEPLOYMENT_TARGET in any file (the Mac's macOS 14 follows the phone's iOS 17)."""
    for key, value in MAC_SETTINGS.items():
        if base.get(key) != value:
            problems.append(f"Base.xcconfig: {key} is {base.get(key)!r}, not {value!r} (the Mac app)")
    for key in base:
        if "[" in key and key not in MAC_SETTINGS:
            problems.append(f"Base.xcconfig: {key} is a conditional setting the Mac app's rules don't name "
                            "(each is [sdk=macosx*] and in check_project.py's MAC_SETTINGS)")
    if base.get("TARGETED_DEVICE_FAMILY") != "1":
        problems.append(f"Base.xcconfig: TARGETED_DEVICE_FAMILY is {base.get('TARGETED_DEVICE_FAMILY')!r}, not '1' "
                        "(the iPhone)")
    for name in ("Base.xcconfig", "Debug.xcconfig", "Release.xcconfig"):
        if any(key.split("[", 1)[0] == "MACOSX_DEPLOYMENT_TARGET" for key in xcconfig(name)):
            problems.append(f"{name} sets MACOSX_DEPLOYMENT_TARGET: the Mac's follows IPHONEOS_DEPLOYMENT_TARGET")
    # a KEY = after KEY[sdk=...] hides it: the Mac build read Info.plist while INFOPLIST_FILE[sdk=macosx*] stood above
    # INFOPLIST_FILE (Debug and Release.xcconfig include Base.xcconfig first, so a KEY = there is after it too)
    conditional = {key.split("[", 1)[0] for key in base if "[" in key}
    lines = [key for key, _ in xcconfig_lines("Base.xcconfig")]
    for key in sorted(conditional):
        if key in lines and max(i for i, k in enumerate(lines) if k == key) > \
                min(i for i, k in enumerate(lines) if k.split("[", 1)[0] == key and "[" in k):
            problems.append(f"Base.xcconfig sets {key} after {key}[...]: the later one hides the Mac's (move the Mac's "
                            "settings below it)")
        for name in ("Debug.xcconfig", "Release.xcconfig"):
            if key in xcconfig(name):
                problems.append(f"{name} sets {key}, which hides Base.xcconfig's {key}[...] (the Mac app)")


def png_size(path):
    """A PNG's (width, height, colour type) - from its file, or its bytes - or None when it isn't one."""
    data = path.read_bytes() if isinstance(path, Path) else path
    if data[:8] != bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) or data[12:16] != b"IHDR":
        return None
    width, height, _bits, colour = struct.unpack(">IIBB", data[16:26])
    return width, height, colour


def check_info_plist(problems: list) -> None:
    path = IOS / "Config" / "Info.plist"
    try:
        info = plistlib.loads(path.read_bytes())
    except Exception as error:  # noqa: BLE001 - any failure is the finding
        problems.append(f"Info.plist doesn't parse: {error}")
        return
    ats = info.get("NSAppTransportSecurity", {})
    if ats.get("NSAllowsArbitraryLoads") is not True:
        problems.append("Info.plist: NSAllowsArbitraryLoads isn't YES, so plain http to a dotted name would be refused")
    for key in IGNORED_BESIDE_LOCAL:
        if key in ats:
            problems.append(f"Info.plist: {key} beside NSAllowsArbitraryLoads makes iOS ignore the latter")
    if not str(info.get("NSLocalNetworkUsageDescription", "")).strip():
        problems.append("Info.plist: no NSLocalNetworkUsageDescription - a LAN connection would just fail")
    modes = list(info.get("UIBackgroundModes", []))
    if "audio" not in modes:
        problems.append("Info.plist: UIBackgroundModes has no audio - nothing would play locked")
    # your library in the background (app 0.9): the refresh needs fetch, the charger's task processing
    for mode, task in (("fetch", "the library's refresh (BGAppRefreshTask)"),
                       ("processing", "the charger's task (BGProcessingTask)")):
        if mode not in modes:
            problems.append(f"Info.plist: UIBackgroundModes has no {mode} - {task} could never be asked for")
    if modes != BACKGROUND_MODES and all(mode in modes for mode in BACKGROUND_MODES):
        problems.append(f"Info.plist: UIBackgroundModes is {modes}, not exactly {BACKGROUND_MODES} in that order "
                        "(ios.yml reads UIBackgroundModes.0, .1 and .2)")
    permitted = info.get("BGTaskSchedulerPermittedIdentifiers", [])
    wanted = background_identifiers(problems)
    if wanted is not None and list(permitted) != wanted:
        problems.append(f"Info.plist: BGTaskSchedulerPermittedIdentifiers is {list(permitted)}, not {wanted} as "
                        "LibraryBackground.swift registers them - for a missing one BGTaskScheduler.register returns "
                        "false, and its task never runs")
    # the turntable's display link asks for up to 120 Hz (turntable.md 2.6): without this key an iPhone holds every
    # app's CADisplayLink to 60 whatever its preferredFrameRateRange says
    if info.get("CADisableMinimumFrameDurationOnPhone") is not True:
        problems.append("Info.plist: CADisableMinimumFrameDurationOnPhone isn't YES - the turntable would draw at 60 Hz")
    if "UILaunchScreen" not in info:
        problems.append("Info.plist: no UILaunchScreen (the launch screen without a storyboard)")
    for key in ("UILaunchStoryboardName", "UIMainStoryboardFile", "CFBundleIconName"):
        if key in info:
            problems.append(f"Info.plist: {key} names a storyboard or an asset catalog's icon")
    for key, value in (("CFBundleIdentifier", "$(PRODUCT_BUNDLE_IDENTIFIER)"),
                       ("CFBundleShortVersionString", "$(MARKETING_VERSION)"),
                       ("CFBundleVersion", "$(CURRENT_PROJECT_VERSION)")):
        if info.get(key) != value:
            problems.append(f"Info.plist: {key} isn't {value} (the xcconfig is where it is set)")
    # an Equalizer APO file shared to deadwax (eq.md 3.9): plain text offered, never deadwax the default for it, and
    # handed over as a copy (Documents/Inbox), which the import deletes once read
    types = info.get("CFBundleDocumentTypes", [])
    plain = [t for t in types if "public.plain-text" in t.get("LSItemContentTypes", [])]
    if not plain:
        problems.append("Info.plist: no CFBundleDocumentTypes entry for public.plain-text - an EQ file can't be shared to deadwax")
    for t in plain:
        if t.get("LSHandlerRank") != "Alternate":
            problems.append("Info.plist: the plain-text document type's LSHandlerRank isn't Alternate - deadwax would claim every text file")
        if t.get("CFBundleTypeRole") != "Viewer":
            problems.append("Info.plist: the plain-text document type's CFBundleTypeRole isn't Viewer")
    if info.get("LSSupportsOpeningDocumentsInPlace") is not False:
        problems.append("Info.plist: LSSupportsOpeningDocumentsInPlace isn't NO - iOS must hand deadwax a copy of a shared file")
    files = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {}).get("CFBundleIconFiles", [])
    if not files:
        problems.append("Info.plist: no CFBundleIconFiles - the loose-PNG icon isn't named")
    for name in files:
        match = re.fullmatch(r"AppIcon(\d+)x\1", name)
        points = int(match.group(1)) if match else 0
        for scale in (2, 3):
            icon = IOS / "App" / "Icon" / f"{name}@{scale}x.png"
            size = png_size(icon) if icon.is_file() else None
            if size is None:
                problems.append(f"the icon {icon.name} is missing or isn't a PNG")
            elif size[:2] != (points * scale, points * scale) or size[2] != 2:
                problems.append(f"the icon {icon.name} is {size[0]}x{size[1]} colour type {size[2]}, not an opaque RGB {points * scale}x{points * scale}")
    check_fonts(info, problems)


def check_mac_plist(problems: list) -> None:
    """(The Mac app, slice 1) Info-Mac.plist is Info.plist with MAC_PLIST's differences and no others: every key the
    phone's has, with the same value, but the ones removed or set - so a key added to one and not the other fails here."""
    try:
        phone = plistlib.loads((IOS / "Config" / "Info.plist").read_bytes())
        mac = plistlib.loads((IOS / "Config" / "Info-Mac.plist").read_bytes())
    except Exception as error:  # noqa: BLE001 - any failure is the finding
        problems.append(f"Info-Mac.plist (or Info.plist) doesn't parse: {error}")
        return
    wanted = {key: value for key, value in phone.items() if key not in MAC_PLIST["remove"]}
    wanted.update(MAC_PLIST["set"])
    # (slice 2) the values set inside a dictionary: the phone's dictionary with them, and with nothing else changed
    for key, inside in MAC_PLIST["within"].items():
        held = phone.get(key)
        if not isinstance(held, dict):
            problems.append(f"Info.plist: {key} isn't a dictionary - the Mac's values within it have nowhere to go")
            continue
        for name, value in PHONE_WITHIN.get(key, {}).items():
            if held.get(name) != value:
                problems.append(f"Info.plist: {key}'s {name} is {held.get(name)!r}, not {value!r} - the iPhone's, as before")
        wanted[key] = {**held, **inside}
    for key in sorted(set(wanted) | set(mac)):
        if key not in mac:
            problems.append(f"Info-Mac.plist: no {key} - Info.plist has it (or the Mac's own keys do): the two have drifted")
        elif key not in wanted:
            problems.append(f"Info-Mac.plist: {key} isn't in Info.plist, nor one of the Mac's own keys: the two have drifted")
        elif mac[key] != wanted[key]:
            said = ("the Mac's own keys have it" if key in MAC_PLIST["set"]
                    else "Info.plist has it, with the Mac's values within it" if key in MAC_PLIST["within"]
                    else "Info.plist has it")
            problems.append(f"Info-Mac.plist: {key} is {mac[key]!r}, not {wanted[key]!r} as {said}: the two have drifted")


def icns_images(data: bytes) -> dict:
    """An icns's images, by type - or a ValueError saying why it isn't one."""
    if data[:4] != b"icns" or len(data) < 8 or struct.unpack(">I", data[4:8])[0] != len(data):
        raise ValueError("it isn't an icns, or its length isn't the file's")
    images, at = {}, 8
    while at < len(data):
        if at + 8 > len(data):
            raise ValueError(f"an image's header runs past the end at {at}")
        kind = data[at:at + 4].decode("latin-1")
        length = struct.unpack(">I", data[at + 4:at + 8])[0]
        if length < 8 or at + length > len(data):
            raise ValueError(f"the image {kind} runs past the end")
        images[kind] = data[at + 8:at + length]
        at += length
    return images


def png_pixel(data: bytes, x: int, y: int):
    """The RGBA of (x, y) in an 8-bit RGBA PNG whose rows are all unfiltered - as make-icon.py writes them. None for
    any other PNG (the icns isn't the script's then)."""
    size = png_size(data)
    if size is None or size[2] != 6 or data[24] != 8:
        return None
    width = size[0]
    chunks, at = [], 8
    while at + 8 <= len(data):
        length = struct.unpack(">I", data[at:at + 4])[0]
        if data[at + 4:at + 8] == b"IDAT":
            chunks.append(data[at + 8:at + 8 + length])
        at += 12 + length
    try:
        raw = zlib.decompress(b"".join(chunks))
    except zlib.error:
        return None
    stride = 1 + width * 4
    row = raw[y * stride:(y + 1) * stride]
    if len(row) != stride or row[0] != 0:
        return None
    return tuple(row[1 + x * 4:1 + x * 4 + 4])


def check_mac_icon(problems: list) -> None:
    """(The Mac app, slice 1) App/Icon/AppIcon.icns, named by Info-Mac.plist: an icns of PNGs, each its type's size, one
    of 1024 pixels - the record on macOS's rounded square: opaque at its centre, transparent at its corners."""
    path = IOS / "App" / "Icon" / MAC_ICNS
    if not path.is_file():
        problems.append(f"App/Icon/{MAC_ICNS} is missing - the Mac's icon (make-icon.py writes it)")
        return
    try:
        images = icns_images(path.read_bytes())
    except ValueError as error:
        problems.append(f"App/Icon/{MAC_ICNS}: {error}")
        return
    for kind, data in images.items():
        size = png_size(data)
        wanted = ICNS_SIZES.get(kind)
        if wanted is None:
            problems.append(f"App/Icon/{MAC_ICNS}: an image of type {kind!r}, which make-icon.py doesn't write")
        elif size is None or size[:2] != (wanted, wanted):
            problems.append(f"App/Icon/{MAC_ICNS}: its {kind} isn't a {wanted}x{wanted} PNG")
    big = images.get("ic10")
    if big is None:
        problems.append(f"App/Icon/{MAC_ICNS} has no 1024-pixel image (ic10)")
        return
    centre, corner = png_pixel(big, 512, 512), png_pixel(big, 0, 0)
    if centre is None or corner is None:
        problems.append(f"App/Icon/{MAC_ICNS}: its 1024-pixel image isn't an unfiltered 8-bit RGBA PNG as make-icon.py "
                        "writes them")
    elif centre[3] != 255:
        problems.append(f"App/Icon/{MAC_ICNS}: its 1024-pixel image isn't opaque at its centre")
    elif corner[3] != 0:
        problems.append(f"App/Icon/{MAC_ICNS}: its 1024-pixel image isn't transparent at its corners (macOS's rounded "
                        "square)")


def check_fonts(info: dict, problems: list) -> None:
    """(Noto Sans, 15 Nov) UIAppFonts names exactly the fonts in App/Fonts - the synchronized folder copies each to
    the bundle's root, which is where UIAppFonts looks - each a TrueType font, with the licence beside them. A font
    not named is never registered (its text falls back to iOS's face without a word); one named but missing, the same.
    (25 Nov; M PLUS 1 and M PLUS 1 Code since 1 Dec) Each family has its own licence beside its fonts as
    <Family>-OFL.txt - a font MPLUS1-Bold.ttf, its family's MPLUS1-OFL.txt; MPLUS1Code-Bold.ttf, MPLUS1Code-OFL.txt - and
    no licence is left for a family no font is of."""
    fonts = IOS / "App" / "Fonts"
    named = list(info.get("UIAppFonts", []))
    present = sorted(path.name for path in fonts.glob("*.ttf")) if fonts.is_dir() else []
    if sorted(named) != present:
        problems.append(f"Info.plist: UIAppFonts is {named}, not the fonts in App/Fonts: {present}")
    for name in present:
        with open(fonts / name, "rb") as file:
            if file.read(4) != b"\x00\x01\x00\x00":
                problems.append(f"App/Fonts/{name} isn't a TrueType font")
    families = sorted({name.split("-")[0] for name in present})
    for family in families:
        if not (fonts / f"{family}-OFL.txt").is_file():
            problems.append(f"App/Fonts: no {family}-OFL.txt beside {family}'s fonts (the SIL Open Font License goes with "
                            "them, each family's own)")
    licences = sorted(path.name for path in fonts.glob("*OFL*.txt")) if fonts.is_dir() else []
    for licence in licences:
        if licence.removesuffix("-OFL.txt") not in families:
            problems.append(f"App/Fonts: {licence} is no family's licence here - one for each family of the fonts")
    # the synchronized folder copies every resource to the bundle's root: two of one name would collide there
    seen: dict = {}
    for path in (IOS / "App").rglob("*"):
        if path.is_file() and path.suffix != ".swift" and path.name != ".DS_Store":
            if path.name in seen:
                problems.append(f"App/: {path.name} twice ({seen[path.name]} and {path.relative_to(IOS)}) - both land at the bundle's root")
            seen[path.name] = path.relative_to(IOS)


def background_identifiers(problems: list):
    """The two background task identifiers, as Core's LibraryBackground.swift spells them (refreshID, chargingID) - in
    that order, each under the bundle id. None (and a problem) when they can't be read."""
    path = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "LibraryBackground.swift"
    try:
        source = path.read_text(encoding="utf-8")
    except OSError as error:
        problems.append(f"LibraryBackground.swift can't be read for the background task identifiers: {error}")
        return None
    found = []
    for name in ("refreshID", "chargingID"):
        match = re.search(rf'public static let {name} = "([^"]+)"', source)
        if not match:
            problems.append(f"LibraryBackground.swift: no {name} to check BGTaskSchedulerPermittedIdentifiers against")
            return None
        if not match.group(1).startswith(BUNDLE_ID + "."):
            problems.append(f"LibraryBackground.swift: {name} {match.group(1)} isn't under the bundle id {BUNDLE_ID}")
        found.append(match.group(1))
    return found


def check_no_catalogs(problems: list) -> None:
    for pattern in ("*.xcassets", "*.storyboard", "*.xib", "*.entitlements"):
        for found in IOS.rglob(pattern):
            if ".build" in found.parts:
                continue
            problems.append(f"{found.relative_to(IOS.parent)}: no {pattern[1:]} anywhere under ios/ (risk R2, and a free account)")


def main() -> int:
    problems: list = []
    found = check_pbxproj(problems)
    if found:
        check_scheme(problems, found["target_id"])
    check_xcconfigs(problems)
    check_info_plist(problems)
    check_mac_plist(problems)
    check_mac_icon(problems)
    check_no_catalogs(problems)
    for problem in problems:
        print("PROBLEM:", problem)
    if problems:
        return 1
    print("ok: the project, the scheme, the xcconfigs, Info.plist and Info-Mac.plist, the icons and the fonts check out")
    return 0


if __name__ == "__main__":
    sys.exit(main())
