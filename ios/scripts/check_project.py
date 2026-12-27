#!/usr/bin/env python3
"""
Checks the iPhone app's project files without Xcode - what can be checked on Linux before a push
(ios/scripts/check-linux.sh, and ios.yml's ubuntu job). Standard library only.

  - the .pbxproj parses (an old-style "OpenStep" plist, which plistlib can't read - parsed here),
    every object it names exists, its targets are the app's, (T0, below) the Apple TV's and (T8, below) the Apple TV's
    Top Shelf, the first two apps and the third the one extension there is (each is another App ID), the synchronized
    folders and the local package are where it says,
    and the package makes the products the targets link;
  - each shared scheme, Deadwax and DeadwaxTV, builds its own target;
  - the xcconfigs give the bundle id, the app's version and the deployment target, include the
    gitignored Local.xcconfig, and commit no team;
  - Info.plist has the keys the app needs: ATS open for plain http (NSAllowsArbitraryLoads ALONE -
    beside NSAllowsLocalNetworking it is ignored), the Local Network text, background audio, a launch
    screen without a storyboard, the icon named as the catalog has it (CFBundleIconName, and in CFBundleIconFiles the
    name actool writes), ITSAppUsesNonExemptEncryption NO (TestFlight, step 2); and plain text as a document type, Alternate, handed over as a copy (an EQ file shared to deadwax, eq.md 3.9);
    and (app 0.9, phase3-autodownload.md 2.9) your library in the background: UIBackgroundModes exactly audio,
    fetch, processing, in the order ios.yml reads them, and BGTaskSchedulerPermittedIdentifiers exactly the two
    identifiers Core's LibraryBackground registers - for an identifier missing there BGTaskScheduler.register
    returns false and its task never runs;
  - (TestFlight, step 2) exactly one asset catalog, App/Icon/Assets.xcassets, holding the app icon alone: one icon set,
    AppIcon, of one 1024-pixel opaque RGB PNG for iOS and (14 Dec) the Mac's ten, as make-icon.py writes them - the name
    Info.plist's CFBundleIconName and Base.xcconfig's ASSETCATALOG_COMPILER_APPICON_NAME give it - and no loose PNG in
    App/ of a name actool writes, nor any loose icns. An upload to Apple needs the icon in a catalog; actool compiled
    this one with no Simulator runtime on James's Mac (8 Dec), which the plan's risk R2 had feared it couldn't. Still no
    storyboard or xib anywhere under ios/ (ibtool is untried without a runtime), nor any entitlements file but the Apple
    TV's one (T8, below; the Mac's entitlements are build settings);
  - (TestFlight, step 2) App/PrivacyInfo.xcprivacy: no tracking, no tracking domains, no data collected, and a reason
    for each kind of required-reason API the app calls - the kinds a search of App/ and the package's linked targets
    finds (REQUIRED_REASON_APIS), each with PRIVACY_REASONS' reasons and no others, so a call added or dropped fails
    here;
  - (the Mac app, slice 1 - notes/ios.md) the Mac's build: SUPPORTS_MACCATALYST YES, its bundle id never derived, and
    every Mac setting [sdk=macosx*] - the Mac idiom, Info-Mac.plist, the App Sandbox and the outgoing network as build
    settings, and a file the person chooses read and (slice 6) one they save written (no entitlements file, no profile), each after the plain setting it qualifies (a plain one after it hides
    it) - and no MACOSX_DEPLOYMENT_TARGET; Info-Mac.plist is Info.plist with
    exactly the Mac's differences (MAC_PLIST), so the two can't drift - (slice 2) one of them a value inside a
    dictionary both have, the scene manifest's UIApplicationSupportsMultipleScenes, YES on the Mac (its window closed,
    the music plays on) and NO on the iPhone, held so; and the Mac's icon: (14 Dec) the catalog's mac images, each an
    8-bit RGBA PNG of its size, opaque at its centre and transparent at its corners (macOS's rounded square), which
    actool makes the Mac's AppIcon.icns from - the catalog in the Mac's build too, named by Info-Mac.plist's
    CFBundleIconName, as Apple wants a Mac Catalyst app's (until 14 Dec the Mac's build left it out and carried a
    loose icns, and Apple refused the upload);
  - (the Apple TV, T0 - notes/ios.md) the DeadwaxTV target: its folders exactly TV_FOLDERS - ios/TV, its own, and three
    of App/'s - and TV_FILES, the single files of App/ it takes, each a file that is there and never a folder (Xcode
    ignores a folder's name in that list without a word, so what is in it is just not built); the iPhone's target with
    no exceptions at all, so all of App/ and nothing else is its; no two resources of one name in the TV's bundle;
    TV.xcconfig line for line (TV_XCCONFIG); Info-TV.plist Info.plist with exactly the TV's differences (TV_PLIST); the
    package's own floor for tvOS; and in every Swift file the project gives the TV, and the package's own (its app links
    the same Core and engine), no `#available(iOS ...)` or `@available(iOS ...)` - on one line or split over several -
    that doesn't name tvOS in the same check: on tvOS the `*` answers for it, so the branch is taken on a tvOS that
    hasn't what is in it; and its asset catalog, TV/TVIcon.xcassets, as make-tv-icon.py writes it
    (check_tv_icon): the layered icon at both its sizes and the two Top Shelf pictures, each its canvas's size to the
    pixel, the back layers and the Top Shelf's with no alpha channel;
  - (the Apple TV, T8 - notes/ios.md) the DeadwaxTVShelf target, its Top Shelf's extension: an app-extension put inside
    DeadwaxTV once and inside nothing else, made of ios/TVShelf, Core's own Shelf folder and App/'s privacy manifest,
    linking nothing of the package's (all of Core came with it, 8 MB, for the one file it reads);
    TVShelf.xcconfig line for line (SHELF_XCCONFIG) and Info-TVShelf.plist key for key (SHELF_PLIST); and
    Config/TV.entitlements, the one entitlements file under ios/, exactly the one group (ENTITLED) the app and the
    extension share, named by TV.xcconfig and TVShelf.xcconfig and nowhere else - the iPhone's target has no extension,
    no dependency and no entitlements.

    python3 ios/scripts/check_project.py      # exit 0 and "ok", or every problem and exit 1
"""

import json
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
    # macOS refuses LSSupportsOpeningDocumentsInPlace NO (and opens a file in place: EQImport reads it under its scope);
    # (14 Dec) CFBundleIcons is the phone's (AppIcon60x60, a file actool writes for an iPhone alone) - the Mac's icon is
    # named by CFBundleIconName, as the phone's is, and CFBundleIconFile
    "remove": ("LSSupportsOpeningDocumentsInPlace", "CFBundleIcons"),
    "set": {
        "CFBundleName": "deadwax",                                  # the menu bar: About, Hide and Quit deadwax
        "CFBundleIconFile": "AppIcon",                              # the AppIcon.icns actool writes from the catalog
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
# (The Apple TV, T0) Its target: the folders it takes whole, and the single files it takes of App/, as the project lists
# them. Neither has a page of the phone's or the Mac's in it. Shared/Platform.swift and Shared/Routes.swift are not here:
# the TV has its own of each (ios/TV)
APP_TARGET, TV_TARGET = "Deadwax", "DeadwaxTV"
TV_FOLDERS = ["TV", "App/Models", "App/Look", "App/Fonts"]
TV_FILES = [
    "AudioSessionController.swift",
    "Downloads/DownloadModel.swift",
    "Downloads/DownloadSession.swift",
    "Downloads/DownloadStore.swift",
    "Downloads/LibraryFollower.swift",
    "Downloads/PlaylistKeeper.swift",
    "EQ/EQModel.swift",
    "EQ/EQRouteReader.swift",
    "EQ/EQShortWords.swift",
    "EQ/EQStore.swift",
    "Manage/ScreenAwake.swift",
    "NowPlayingController.swift",
    "Player/DeckEngineReading.swift",
    "PrivacyInfo.xcprivacy",
    "SessionKeychain.swift",
    "SessionStore.swift",
    "Shared/BackgroundHold.swift",
    "Shared/Corners.swift",
    "Shared/CoverImage.swift",
    "Shared/FindHooks.swift",
    "Shared/Notice.swift",
    "Shared/PageRoutes.swift",
    "Shared/Palette.swift",
    "Shared/PictureFill.swift",
    "Shared/ShownCover.swift",
    "Shared/Typeface.swift",
    "SongFiles.swift",
    "URLSessionTransport.swift",
]
# TV.xcconfig, every setting in its order: the rest is Base.xcconfig's, the bundle id and the version among it
TV_XCCONFIG = [
    ("SDKROOT", "appletvos"),
    ("SUPPORTED_PLATFORMS", "appletvos"),
    ("SUPPORTS_MACCATALYST", "NO"),
    ("TARGETED_DEVICE_FAMILY", "3"),
    ("TVOS_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
    ("INFOPLIST_FILE", "Config/Info-TV.plist"),
    ("CODE_SIGN_ENTITLEMENTS", "Config/TV.entitlements"),
    ("ASSETCATALOG_COMPILER_APPICON_NAME", "TVIcon"),
]
TV_PLIST = {
    # what tvOS has not: an iPhone's 120 Hz, a file shared to the app, the library's background refresh and charging run,
    # a way up. And the icon's two keys: actool writes the TV's CFBundleIcons and TVTopShelfImage from its own catalog
    "remove": ("CADisableMinimumFrameDurationOnPhone", "CFBundleDocumentTypes", "LSSupportsOpeningDocumentsInPlace",
               "BGTaskSchedulerPermittedIdentifiers", "UISupportedInterfaceOrientations", "CFBundleIconName",
               "CFBundleIcons"),
    "set": {
        "UIBackgroundModes": ["audio"],                             # the music plays on behind another app; nothing else
        # (T8) an album pressed in the Top Shelf opens as deadwax://album/<id> (Core's TopShelfAddress)
        "CFBundleURLTypes": [{"CFBundleTypeRole": "Viewer", "CFBundleURLName": f"{BUNDLE_ID}.album",
                              "CFBundleURLSchemes": ["deadwax"]}],
    },
}
# (T8) Its Top Shelf's extension: a target of its own inside the TV's app. The one entitlements file, and all it says:
# the folder the two share
SHELF_TARGET, SHELF_ID = "DeadwaxTVShelf", f"{BUNDLE_ID}.TopShelf"
# (its second folder is Core's, compiled into Core for the app and into the extension for itself: it links nothing of ours)
SHELF_FOLDERS, SHELF_FILES = ["TVShelf", "DeadwaxKit/Sources/DeadwaxCore/Shelf"], ["PrivacyInfo.xcprivacy"]
ENTITLEMENTS, ENTITLED = "Config/TV.entitlements", {"com.apple.security.application-groups": [f"group.{BUNDLE_ID}"]}
SHELF_XCCONFIG = [
    ("SDKROOT", "appletvos"),
    ("SUPPORTED_PLATFORMS", "appletvos"),
    ("SUPPORTS_MACCATALYST", "NO"),
    ("TARGETED_DEVICE_FAMILY", "3"),
    ("TVOS_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
    ("PRODUCT_NAME", SHELF_TARGET),
    ("PRODUCT_BUNDLE_IDENTIFIER", SHELF_ID),
    ("INFOPLIST_FILE", "Config/Info-TVShelf.plist"),
    ("CODE_SIGN_ENTITLEMENTS", ENTITLEMENTS),
    ("SKIP_INSTALL", "YES"),
    ("APPLICATION_EXTENSION_API_ONLY", "YES"),
    ("LD_RUNPATH_SEARCH_PATHS", "$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks"),
    ("ASSETCATALOG_COMPILER_APPICON_NAME", ""),
]
SHELF_PLIST = {
    "CFBundleDevelopmentRegion": "en",
    "CFBundleDisplayName": "deadwax",
    "CFBundleExecutable": "$(EXECUTABLE_NAME)",
    "CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)",
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleName": "$(PRODUCT_NAME)",
    "CFBundlePackageType": "XPC!",
    "CFBundleShortVersionString": "$(MARKETING_VERSION)",
    "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
    "NSExtension": {"NSExtensionPointIdentifier": "com.apple.tv-top-shelf",
                    "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).ContentProvider"},
    "UIRequiredDeviceCapabilities": ["arm64"],
}
# each target of the project, in its order: what it is, the folders it takes whole, what of the package it links, and the
# xcconfig its two configurations are on (None: the project's own alone)
KIT = {"DeadwaxCore", "DeadwaxAudio", "DeadwaxTurntable"}
APP_KIND, SHELF_KIND = "com.apple.product-type.application", "com.apple.product-type.app-extension"
TARGETS = {
    APP_TARGET: (APP_KIND, ["App"], KIT, None),
    TV_TARGET: (APP_KIND, TV_FOLDERS, KIT, "TV.xcconfig"),
    SHELF_TARGET: (SHELF_KIND, SHELF_FOLDERS, set(), "TVShelf.xcconfig"),
}
# the single files of App/ each target is given beside its folders
APP_FILES = {TV_TARGET: TV_FILES, SHELF_TARGET: SHELF_FILES}
# its icon and Top Shelf pictures: TV.xcconfig's TVIcon, a brand assets set in the target's own catalog, as make-tv-icon.py
# writes it - (the stack or picture, its role, its size in points, its scales); each stack's layers, the front first
TV_CATALOG, TV_BRAND = "TV/TVIcon.xcassets", "TVIcon.brandassets"
TV_ICONS = [("IconStore", "primary-app-icon", (1280, 768), (1,)), ("Icon", "primary-app-icon", (400, 240), (1, 2))]
TV_SHELVES = [("ShelfWide", "top-shelf-image-wide", (2320, 720), (1, 2)), ("Shelf", "top-shelf-image", (1920, 720), (1, 2))]
TV_LAYERS = {"Front": 6, "Back": 2}                                 # a PNG's colour types: RGBA, and RGB with no alpha
# a Swift availability check, and what it names - which may be over several lines
AVAILABLE = re.compile(r"[#@](?:un)?available\s*\(([^)]*)\)")

# (TestFlight, step 2) The phone's icon: the one asset catalog, its one icon set, and that set's one image - as
# make-icon.py writes them
CATALOG = "App/Icon/Assets.xcassets"
APP_ICON = "AppIcon"
ICON_IMAGE = "AppIcon-1024.png"
CATALOG_INFO = {"author": "xcode", "version": 1}
# (14 Dec) the Mac's images in the same set, idiom mac: 16 to 512 points at 1x and 2x, each an 8-bit RGBA PNG of its
# pixel size, as make-icon.py writes them (macOS's rounded square, transparent outside it). actool writes the Mac's
# AppIcon.icns from them - Apple refuses a Mac Catalyst app whose icon isn't in a catalog - and without them it made
# the icns from the phone's square (measured 8 Dec)
MAC_IMAGES = [(f"AppIcon-mac-{points}{'' if scale == 1 else '@2x'}.png", points, scale)
              for points in (16, 32, 128, 256, 512) for scale in (1, 2)]
ICON_SET_IMAGES = ([{"filename": ICON_IMAGE, "idiom": "universal", "platform": "ios", "size": "1024x1024"}]
                   + [{"filename": name, "idiom": "mac", "scale": f"{scale}x", "size": f"{points}x{points}"}
                      for name, points, scale in MAC_IMAGES])
# the icon files actool writes beside Assets.car for an iPhone (AppIcon60x60@2x.png) and names in the CFBundleIcons it
# merges into Info.plist. A loose PNG in App/ of such a name lands at the same place in the bundle, and one of the two
# is lost without a word (measured 8 Dec: actool's overwrote make-icon.py's)
ACTOOL_ICON_FILES = ["AppIcon60x60"]
LOOSE_ICON = re.compile(r"AppIcon\d+(\.\d+)?x\d+(\.\d+)?(@\dx)?(~\w+)?\.png")

# (TestFlight, step 2) The privacy manifest: each kind of required-reason API (Apple's "Describing use of required
# reason API") with the reasons deadwax gives for it. notes/ios.md "TestFlight, step 2" names the calls each answers.
PRIVACY = "App/PrivacyInfo.xcprivacy"
PRIVACY_REASONS = {
    # CA92.1: the app's own settings, read and written by the app alone (UserDefaults.standard, @AppStorage)
    "NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1"],
    # C617.1: files inside the app's own container - the stream cache's last-played times, the cut FLACs' dates
    "NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"],
    # 35F9.1: time between events in the app, and timers (the engine's host-time starts and its render timings, the EQ's
    # start clock, the Mac's type-select, the planner's kept free space and its reserve); 3D61.1: Debug's engine log,
    # its lines stamped with the host clock, shown in full and sent nowhere but by the person's own Copy
    "NSPrivacyAccessedAPICategorySystemBootTime": ["35F9.1", "3D61.1"],
    # 85F4.1: the free space shown (Settings > Downloads, the Mac's settings); E174.1: downloads wait, and the library
    # gives way, when the phone is short of space
    "NSPrivacyAccessedAPICategoryDiskSpace": ["85F4.1", "E174.1"],
}
# the calls of each kind as Apple's lists name them, searched for in App/ and in the package's targets the app is built
# from (comments left out). A kind found here with no reason above is a problem; so is a reason for a kind not found.
REQUIRED_REASON_APIS = {
    "NSPrivacyAccessedAPICategoryUserDefaults": r"\bUserDefaults\b|@AppStorage\b|\bNSUserDefaults\b",
    "NSPrivacyAccessedAPICategoryFileTimestamp":
        r"\.(creationDate|modificationDate|contentModificationDate|creationDateKey|contentModificationDateKey)\b"
        r"|\bfile(Modification|Creation)Date\(|\b[fl]?stat\(|\bfstatat\(|\bf?getattrlist(bulk|at)?\(",
    "NSPrivacyAccessedAPICategorySystemBootTime": r"\bsystemUptime\b|\bmach_absolute_time\b",
    "NSPrivacyAccessedAPICategoryDiskSpace":
        r"\bvolume(Available|Total)Capacity\w*|\.system(Free)?Size\b|\bNSFileSystem(Free)?Size\b|\bf?statv?fs\(",
    "NSPrivacyAccessedAPICategoryActiveKeyboards": r"\bactiveInputModes\b",
}
# what of DeadwaxKit the app is built from: its three products and the C target DeadwaxAudio needs (CSQLite is the
# system's SQLite, no source of its own)
LINKED_SOURCES = ("DeadwaxCore", "DeadwaxAudio", "DeadwaxTurntable", "CAudioRing")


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
    names = [t.get("name") for t in targets]
    if names != list(TARGETS):
        problems.append(f"the targets are {names}, not {APP_TARGET} (the iPhone's and the Mac's), {TV_TARGET} (the "
                        f"Apple TV's) and {SHELF_TARGET} (its Top Shelf's extension) - and no other extension")
    natives = [t for t in objects.values() if t.get("isa") in ("PBXNativeTarget", "PBXAggregateTarget", "PBXLegacyTarget")]
    for target in natives:
        kind = TARGETS.get(target.get("name"), (APP_KIND,))[0]
        if target.get("productType") != kind:
            problems.append(f"target {target.get('name')} is a {target.get('productType')}, not a {kind} (each extension "
                            "is another App ID)")
    found = {t.get("name"): (oid, t) for oid, t in zip(root.get("targets", []), targets)}
    for name, (_, folders, _, _) in TARGETS.items():
        groups = [objects.get(g, {}) for g in found.get(name, ("", {}))[1].get("fileSystemSynchronizedGroups", [])]
        paths = [g.get("path") for g in groups]
        if paths != folders:
            problems.append(f"the {name} target's synchronized folders are {paths}, not {folders}")
        for group in groups:
            if group.get("isa") != "PBXFileSystemSynchronizedRootGroup" or not (IOS / group.get("path", "")).is_dir():
                problems.append(f"the synchronized folder {group.get('path')} is missing")
    check_exceptions(problems, objects, found)
    check_embedded(problems, objects, found)

    packages = [objects.get(p, {}) for p in root.get("packageReferences", [])]
    local = [p for p in packages if p.get("isa") == "XCLocalSwiftPackageReference"]
    if len(local) != 1 or not (IOS / local[0].get("relativePath", "") / "Package.swift").is_file():
        problems.append("the project doesn't reference the local DeadwaxKit package")
    manifest = (IOS / "DeadwaxKit" / "Package.swift").read_text(encoding="utf-8")
    products = set(re.findall(r'\.library\(name:\s*"([^"]+)"', manifest))
    for target in targets:
        linked = {objects.get(d, {}).get("productName") for d in target.get("packageProductDependencies", [])}
        wanted = TARGETS.get(target.get("name"), (None, None, KIT))[2]
        if linked != wanted:
            problems.append(f"the {target.get('name')} target links {sorted(n for n in linked if n)}, not {sorted(wanted)}")
        for name in sorted(n for n in linked - products if n):
            problems.append(f"the {target.get('name')} target links {name}, which Package.swift doesn't make")
    if f".tvOS(.v{DEPLOYMENT_TARGET.split('.')[0]})" not in manifest:
        problems.append(f"Package.swift's platforms don't have .tvOS(.v{DEPLOYMENT_TARGET.split('.')[0]}), the TV's floor "
                        "(TV.xcconfig) - without it the package would be built for whatever tvOS Swift defaults to")

    configs = objects.get(root.get("buildConfigurationList", ""), {}).get("buildConfigurations", [])
    named = {objects[c].get("name"): objects[c] for c in configs if c in objects}
    for name, xcconfig in (("Debug", "Debug.xcconfig"), ("Release", "Release.xcconfig")):
        ref = objects.get(named.get(name, {}).get("baseConfigurationReference", ""), {})
        if ref.get("path") != xcconfig or not (IOS / "Config" / xcconfig).is_file():
            problems.append(f"the project's {name} configuration isn't based on Config/{xcconfig}")
    # (T0) each target's own two: the iPhone's with nothing of their own, the TV's on TV.xcconfig and (T8) its Top Shelf's
    # on TVShelf.xcconfig - over the project's, so Debug's and Release's settings are theirs too - and no setting written
    # in the .pbxproj for any
    for target_name, (_, _, _, xcconfig) in TARGETS.items():
        listed = objects.get(found.get(target_name, ("", {}))[1].get("buildConfigurationList", ""), {})
        own = [objects.get(c, {}) for c in listed.get("buildConfigurations", [])]
        if sorted(c.get("name", "") for c in own) != ["Debug", "Release"]:
            problems.append(f"the {target_name} target's configurations aren't Debug and Release")
        for config in own:
            base = objects.get(config.get("baseConfigurationReference", ""), {}).get("path")
            if base != xcconfig:
                problems.append(f"the {target_name} target's {config.get('name')} configuration is based on {base}, not "
                                f"{xcconfig}")
            if config.get("buildSettings"):
                problems.append(f"the {target_name} target's {config.get('name')} configuration has settings in the "
                                f".pbxproj, {sorted(config['buildSettings'])}: they belong in Config/")
    for obj in objects.values():
        if obj.get("isa") == "XCBuildConfiguration" and "DEVELOPMENT_TEAM" in obj.get("buildSettings", {}):
            problems.append("a team is committed in the .pbxproj: it belongs in the gitignored Config/Local.xcconfig")
        if obj.get("isa") == "XCBuildConfiguration" and any(key.startswith("CODE_SIGN_ENTITLEMENTS")
                                                            for key in obj.get("buildSettings", {})):
            problems.append("an entitlements file is named in the .pbxproj: TV.xcconfig and TVShelf.xcconfig alone name one")
    return {"target_id": found.get(APP_TARGET, ("", {}))[0], "tv_id": found.get(TV_TARGET, ("", {}))[0],
            "tv_files": target_files(objects, found.get(TV_TARGET, ("", {}))),
            "shelf_files": target_files(objects, found.get(SHELF_TARGET, ("", {})))}


def check_exceptions(problems: list, objects: dict, found: dict) -> None:
    """(T0) The exception sets in the project: App/'s, one for the TV's target and (T8) one for its Top Shelf's, each
    listing the single files it takes. None for the iPhone's target - there a name would leave a file OUT of the app - and
    none on the TV's folders, which it takes whole. A name in a set that is a folder's, or no file's, does nothing and
    says nothing."""
    kinds = {obj.get("isa") for obj in objects.values() if "Exception" in obj.get("isa", "")}
    if kinds - {"PBXFileSystemSynchronizedBuildFileExceptionSet"}:
        problems.append(f"the project has {sorted(kinds)}: only the TV's lists of App/'s files are known here")
    sets = [(group.get("path"), objects.get(e, {})) for group in objects.values()
            if group.get("isa") == "PBXFileSystemSynchronizedRootGroup" for e in group.get("exceptions", [])]
    names = {oid: name for name, (oid, _) in found.items()}
    owners = [(path, names.get(held.get("target"))) for path, held in sets]
    if owners != [("App", name) for name in APP_FILES]:
        problems.append(f"the project's exception sets are {owners}, not App's for {' and '.join(APP_FILES)} alone (one for "
                        f"{APP_TARGET} would leave files out of the iPhone's app)")
        return
    for (_, held), (target, wanted) in zip(sets, APP_FILES.items()):
        if set(held) - {"isa", "membershipExceptions", "target"}:
            problems.append(f"the {target} list of App/'s files has {sorted(held)}: more than the files")
        files = held.get("membershipExceptions", [])
        if files != wanted:
            more, fewer = sorted(set(files) - set(wanted)), sorted(set(wanted) - set(files))
            table = "TV_FILES" if target == TV_TARGET else "SHELF_FILES"
            problems.append(f"the {target} target's files of App/ aren't {table}: it has {more} more and {fewer} fewer"
                            + ("" if more or fewer else ", in another order (or one twice)"))
        for name in files:
            if (IOS / "App" / name).is_dir():
                problems.append(f"the {target} target lists the folder App/{name}: Xcode ignores a folder there without a "
                                "word, and builds nothing in it (list its files, or give the target the folder)")
            elif not (IOS / "App" / name).is_file():
                problems.append(f"the {target} target lists App/{name}, which isn't there")
            if any(f"App/{name}".startswith(f"{folder}/") for folder in TARGETS[target][1]):
                problems.append(f"the {target} target lists App/{name}, which one of its folders already gives it")


def check_embedded(problems: list, objects: dict, found: dict) -> None:
    """(T8) The Top Shelf's extension is built before the Apple TV's app and put in its PlugIns, once, signed as it is
    copied - and in no other target's app: the iPhone's and the Mac's have no extension and wait for no target."""
    shelf_id, shelf = found.get(SHELF_TARGET, ("", {}))
    for name, (_, target) in found.items():
        waits = [objects.get(d, {}) for d in target.get("dependencies", [])]
        proxies = [objects.get(d.get("targetProxy", ""), {}).get("remoteGlobalIDString") for d in waits]
        if [d.get("target") for d in waits] != ([shelf_id] if name == TV_TARGET else []) or \
                proxies != ([shelf_id] if name == TV_TARGET else []):
            problems.append(f"the {name} target waits for {[objects.get(d.get('target', ''), {}).get('name') for d in waits]}: "
                            f"{TV_TARGET} waits for {SHELF_TARGET} alone, and nothing else waits for any")
        phases = [objects.get(p, {}) for p in target.get("buildPhases", [])]
        kinds = [p.get("isa") for p in phases]
        #? what it is made of is its folders' and its list's: a file put in a phase by hand is in neither, and a product can be
        #? linked by the phase alone
        by_hand = [objects.get(f, {}) for p in phases if p.get("isa") != "PBXCopyFilesBuildPhase" for f in p.get("files", [])]
        if [f.get("productRef") for f in by_hand] != target.get("packageProductDependencies", []) or \
                any("fileRef" in f for f in by_hand):
            problems.append(f"the {name} target's phases hold more than the package's products it links, or fewer: its files come "
                            "of its folders and its list alone")
        wanted = ["PBXSourcesBuildPhase", "PBXFrameworksBuildPhase", "PBXResourcesBuildPhase"]
        if kinds != wanted + (["PBXCopyFilesBuildPhase"] if name == TV_TARGET else []):
            problems.append(f"the {name} target's build phases are {kinds}")
        elif name == TV_TARGET:
            put = [objects.get(f, {}) for f in phases[-1].get("files", [])]
            if phases[-1].get("dstSubfolderSpec") != "13" or phases[-1].get("dstPath") != "":
                problems.append(f"{TV_TARGET}'s copy phase isn't into PlugIns (dstSubfolderSpec 13), where tvOS looks for an "
                                "extension")
            if [f.get("fileRef") for f in put] != [shelf.get("productReference")]:
                problems.append(f"{TV_TARGET}'s copy phase doesn't hold {SHELF_TARGET}'s product once and nothing else")


def target_files(objects: dict, target: tuple) -> list:
    """Every file a target is given, as the project says it: the files of its synchronized folders - not those inside an
    asset catalog, which actool compiles - and the ones an exception set lists for it."""
    oid, native = target
    files = []
    for group in native.get("fileSystemSynchronizedGroups", []):
        folder = IOS / objects.get(group, {}).get("path", "")
        files += [path for path in sorted(folder.rglob("*")) if path.is_file() and path.name != ".DS_Store"
                  and not any(part.endswith(".xcassets") for part in path.relative_to(IOS).parts)]
    for group in objects.values():
        if group.get("isa") == "PBXFileSystemSynchronizedRootGroup":
            for held in (objects.get(e, {}) for e in group.get("exceptions", [])):
                if held.get("target") == oid:
                    files += [path for path in (IOS / group.get("path", "") / name
                                                for name in held.get("membershipExceptions", [])) if path.is_file()]
    return files


def check_tv_files(problems: list, files: list, target: str = TV_TARGET) -> None:
    """(T0) What the files the project gives the TV must hold, and the package's, which it links: no availability check that
    names iOS and not tvOS (the `*` answers for tvOS: `#available(iOS 26.0, *)` is true on tvOS 17, whose lines after it
    then aren't there); and no two resources of one name, which would both land at the bundle's root."""
    if not any(path.suffix == ".swift" for path in files):
        problems.append(f"the {target} target has no Swift files")
    #? (T8) the package's looked through once, with the app's own
    package = sorted((IOS / "DeadwaxKit" / "Sources").rglob("*.swift")) if target == TV_TARGET else []
    if not package and target == TV_TARGET:
        problems.append("there are no Swift files in DeadwaxKit/Sources to look through")
    seen: dict = {}
    for path in files + package:
        where = path.relative_to(IOS).as_posix()
        if path.suffix == ".swift":
            code = swift_code(path)
            for check in AVAILABLE.finditer(code):
                named = " ".join(check.group(1).split())
                if re.search(r"\biOS\b", named) and not re.search(r"\btvOS\b", named):
                    number = code.count("\n", 0, check.start()) + 1
                    problems.append(f"{where}:{number} asks for ({named}) and names no tvOS: the Apple TV "
                                    "takes this file, and there the * says yes whatever tvOS it is")
        elif path.name in seen:
            problems.append(f"{path.name} twice in {target} ({seen[path.name]} and {where}) - both land at the "
                            "bundle's root")
        else:
            seen[path.name] = where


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


def check_scheme(problems: list, target_id: str, name: str = APP_TARGET) -> None:
    path = PROJECT / "xcshareddata" / "xcschemes" / f"{name}.xcscheme"
    if not path.is_file():
        problems.append(f"there is no shared {name} scheme (xcodebuild -scheme {name} needs one)")
        return
    text = path.read_text(encoding="utf-8")
    blueprints = set(re.findall(r'BlueprintIdentifier = "([0-9A-F]{24})"', text))
    if blueprints != {target_id}:
        problems.append(f"the {name} scheme builds {sorted(blueprints)}, not the target {target_id}")
    if set(re.findall(r'BlueprintName = "([^"]*)"', text)) != {name}:
        problems.append(f"the {name} scheme doesn't call its target {name}")
    if 'BuildableName = "Deadwax.app"' not in text:
        problems.append(f"the {name} scheme's product isn't Deadwax.app")


def check_schemes(problems: list, ids: dict) -> None:
    """(T0) The two shared schemes and no other, each its own target's."""
    for name, target_id in ids.items():
        check_scheme(problems, target_id, name)
    shared = sorted(path.stem for path in (PROJECT / "xcshareddata" / "xcschemes").glob("*.xcscheme"))
    if shared != sorted(ids):
        problems.append(f"the shared schemes are {shared}, not {sorted(ids)}")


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
              "SDKROOT": "iphoneos", "CODE_SIGN_STYLE": "Automatic",
              # (TestFlight, step 2) the icon set actool compiles and merges into Info.plist's icons
              "ASSETCATALOG_COMPILER_APPICON_NAME": APP_ICON}
    for key, value in wanted.items():
        if base.get(key) != value:
            problems.append(f"Base.xcconfig: {key} is {base.get(key)!r}, not {value!r}")
    text = (IOS / "Config" / "Base.xcconfig").read_text(encoding="utf-8")
    if '#include? "Local.xcconfig"' not in text:
        problems.append('Base.xcconfig doesn\'t #include? "Local.xcconfig" (where the team id lives)')
    for name in ("Base.xcconfig", "Debug.xcconfig", "Release.xcconfig"):
        if "DEVELOPMENT_TEAM" in xcconfig(name):
            problems.append(f"{name} sets DEVELOPMENT_TEAM: a team belongs in the gitignored Local.xcconfig")
        if any(key.startswith("CODE_SIGN_ENTITLEMENTS") for key in xcconfig(name)):
            problems.append(f"{name} names an entitlements file: it would be the iPhone's and the Mac's too, whose profiles "
                            "have no such thing (TV.xcconfig and TVShelf.xcconfig alone name one)")
    for name in ("Debug.xcconfig", "Release.xcconfig"):
        if '#include "Base.xcconfig"' not in (IOS / "Config" / name).read_text(encoding="utf-8"):
            problems.append(f"{name} doesn't include Base.xcconfig")
    check_mac_settings(base, problems)
    check_tv_xcconfig(problems)
    check_tv_xcconfig(problems, "TVShelf.xcconfig", SHELF_XCCONFIG, "SHELF_XCCONFIG", SHELF_TARGET)
    return base


def check_tv_xcconfig(problems: list, name: str = "TV.xcconfig", table: list = TV_XCCONFIG,
                      called: str = "TV_XCCONFIG", target: str = TV_TARGET) -> None:
    """(T0) TV.xcconfig is TV_XCCONFIG, line for line, and includes nothing: whatever else it said would be the TV's
    alone, and drift from the iPhone's. (T8) And TVShelf.xcconfig is SHELF_XCCONFIG."""
    path = IOS / "Config" / name
    if not path.is_file():
        problems.append(f"there is no Config/{name} (the {target} target's settings)")
        return
    lines = xcconfig_lines(name)
    for line, wanted in zip(lines, table):
        if line != wanted:
            problems.append(f"{name}: {line[0]} = {line[1]} where {wanted[0]} = {wanted[1]} should be")
    for key, value in lines[len(table):]:
        problems.append(f"{name}: {key} = {value} is one {called} doesn't name")
    for key, value in table[len(lines):]:
        problems.append(f"{name}: no {key} = {value}")
    if re.search(r"^\s*#include", path.read_text(encoding="utf-8"), re.M):
        problems.append(f"{name} includes a file: the project's Debug or Release.xcconfig is under it already")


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
    # (14 Dec) nothing left out of either build: the icon catalog is both builds' - the Mac's build left it out until 14
    # Dec, and Apple refused the upload (a Mac Catalyst app's icon must be in a catalog, named by CFBundleIconName)
    for name in ("Base.xcconfig", "Debug.xcconfig", "Release.xcconfig"):
        for key in xcconfig(name):
            if key.split("[", 1)[0] == "EXCLUDED_SOURCE_FILE_NAMES":
                problems.append(f"{name} sets {key}: the icon catalog is both builds' - Apple refuses a Mac Catalyst app "
                                "whose icon isn't in an asset catalog, and the iPhone's needs it too")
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
    if "CFBundleURLTypes" in info:
        problems.append("Info.plist: CFBundleURLTypes - only the Apple TV's app opens an address, its Top Shelf's")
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
    for key in ("UILaunchStoryboardName", "UIMainStoryboardFile"):
        if key in info:
            problems.append(f"Info.plist: {key} names a storyboard")
    # (TestFlight, step 2) an upload is refused without CFBundleIconName naming the catalog's icon set; and an app that
    # says nothing of its encryption is asked about it at every upload (it uses only the system's https and Keychain)
    if info.get("CFBundleIconName") != APP_ICON:
        problems.append(f"Info.plist: CFBundleIconName is {info.get('CFBundleIconName')!r}, not {APP_ICON!r} - the "
                        "catalog's icon set, which App Store Connect refuses an upload without")
    if info.get("ITSAppUsesNonExemptEncryption") is not False:
        problems.append("Info.plist: ITSAppUsesNonExemptEncryption isn't NO - App Store Connect would ask about the "
                        "app's encryption at every upload (it uses only the system's https and Keychain)")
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
    # (TestFlight, step 2) the icon files Info.plist names are the ones actool writes from the catalog (it merges its
    # own CFBundleIcons in at the build, these among them); the Mac's Info-Mac.plist keeps the same, as before
    files = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {}).get("CFBundleIconFiles", [])
    if list(files) != ACTOOL_ICON_FILES:
        problems.append(f"Info.plist: CFBundleIconFiles is {list(files)}, not {ACTOOL_ICON_FILES} - the icon files "
                        "actool writes from the catalog")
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
        elif key in MAC_PLIST["remove"]:
            problems.append(f"Info-Mac.plist: {key} is one the Mac leaves out (MAC_PLIST's remove): the two have drifted")
        elif key not in wanted:
            problems.append(f"Info-Mac.plist: {key} isn't in Info.plist, nor one of the Mac's own keys: the two have drifted")
        elif mac[key] != wanted[key]:
            said = ("the Mac's own keys have it" if key in MAC_PLIST["set"]
                    else "Info.plist has it, with the Mac's values within it" if key in MAC_PLIST["within"]
                    else "Info.plist has it")
            problems.append(f"Info-Mac.plist: {key} is {mac[key]!r}, not {wanted[key]!r} as {said}: the two have drifted")


def check_tv_plist(problems: list) -> None:
    """(T0) Info-TV.plist is Info.plist with TV_PLIST's differences and no others, as check_mac_plist holds the Mac's."""
    try:
        phone = plistlib.loads((IOS / "Config" / "Info.plist").read_bytes())
        tv = plistlib.loads((IOS / "Config" / "Info-TV.plist").read_bytes())
    except Exception as error:  # noqa: BLE001 - any failure is the finding
        problems.append(f"Info-TV.plist (or Info.plist) doesn't parse: {error}")
        return
    wanted = {key: value for key, value in phone.items() if key not in TV_PLIST["remove"]}
    wanted.update(TV_PLIST["set"])
    for key in sorted(set(wanted) | set(tv)):
        if key not in tv:
            problems.append(f"Info-TV.plist: no {key} - Info.plist has it: the two have drifted")
        elif key in TV_PLIST["remove"]:
            problems.append(f"Info-TV.plist: {key} is one the TV leaves out (TV_PLIST's remove): the two have drifted")
        elif key not in wanted:
            problems.append(f"Info-TV.plist: {key} isn't in Info.plist: the two have drifted")
        elif tv[key] != wanted[key]:
            said = "TV_PLIST has it" if key in TV_PLIST["set"] else "Info.plist has it"
            problems.append(f"Info-TV.plist: {key} is {tv[key]!r}, not {wanted[key]!r} as {said}: the two have drifted")


def check_shelf_files(problems: list) -> None:
    """(T8) Info-TVShelf.plist is SHELF_PLIST, key for key - no address may be reached by it, so no ATS - and the one
    entitlements file, Config/TV.entitlements, is ENTITLED: the one group, and nothing else asked of Apple."""
    for name, wanted in (("Config/Info-TVShelf.plist", SHELF_PLIST), (ENTITLEMENTS, ENTITLED)):
        try:
            held = plistlib.loads((IOS / name).read_bytes())
        except Exception as error:  # noqa: BLE001 - any failure is the finding
            problems.append(f"{name} is missing or doesn't parse: {error}")
            continue
        for key in sorted(set(held) | set(wanted)):
            if key not in held:
                problems.append(f"{name}: no {key}")
            elif key not in wanted:
                problems.append(f"{name}: {key} isn't one it may have")
            elif held[key] != wanted[key]:
                problems.append(f"{name}: {key} is {held[key]!r}, not {wanted[key]!r}")


def png_pixel(data: bytes, x: int, y: int):
    """The RGBA of (x, y) in an 8-bit RGBA PNG whose rows are all unfiltered - as make-icon.py writes them. None for
    any other PNG (the image isn't the script's then)."""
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
    """(14 Dec) The Mac's icon, the catalog's mac images: each an unfiltered 8-bit RGBA PNG of its pixel size, as
    make-icon.py writes them - the record on macOS's rounded square: opaque at its centre, transparent at its corners.
    actool makes the Mac's AppIcon.icns from them; the phone's square in their place would be the Mac's icon edge to
    edge."""
    icon_set = IOS / CATALOG / f"{APP_ICON}.appiconset"
    for name, points, scale in MAC_IMAGES:
        path = icon_set / name
        if not path.is_file():
            problems.append(f"{CATALOG}/{APP_ICON}.appiconset/{name} is missing - the Mac's {points}-point icon at "
                            f"{scale}x (make-icon.py writes it)")
            continue
        data, size = path.read_bytes(), points * scale
        middle = size // 2
        centre, corner = png_pixel(data, middle, middle), png_pixel(data, 0, 0)
        if png_size(data) != (size, size, 6) or centre is None or corner is None:
            problems.append(f"{CATALOG}/{APP_ICON}.appiconset/{name} isn't a {size}x{size} unfiltered 8-bit RGBA PNG as "
                            "make-icon.py writes them")
        elif centre[3] != 255:
            problems.append(f"{CATALOG}/{APP_ICON}.appiconset/{name} isn't opaque at its centre")
        elif corner[3] != 0:
            problems.append(f"{CATALOG}/{APP_ICON}.appiconset/{name} isn't transparent at its corners (macOS's rounded "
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
    # the synchronized folder copies every resource to the bundle's root: two of one name would collide there. (TestFlight,
    # step 2) Not what is inside an asset catalog: actool compiles the catalog into Assets.car, and its own files - two
    # Contents.json, for one - never reach the bundle as they are
    seen: dict = {}
    for path in (IOS / "App").rglob("*"):
        if any(part.endswith(".xcassets") for part in path.relative_to(IOS).parts):
            continue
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


def check_no_storyboards(problems: list) -> None:
    """No storyboard or xib anywhere under ios/, and no entitlements file but (T8) the Apple TV's: ibtool is untried
    without a Simulator runtime (the plan's risk R2, which actool alone has been cleared of), the Mac's entitlements are
    build settings, and the iPhone's app has none."""
    for pattern in ("*.storyboard", "*.xib", "*.entitlements"):
        for found in IOS.rglob(pattern):
            if ".build" in found.parts or found == IOS / ENTITLEMENTS:
                continue
            problems.append(f"{found.relative_to(IOS.parent)}: no {pattern[1:]} anywhere under ios/ (risk R2, and the "
                            f"Mac's entitlements are build settings; {ENTITLEMENTS} is the one entitlements file)")


def check_catalog(problems: list) -> None:
    """(TestFlight, step 2) The one asset catalog, App/Icon/Assets.xcassets, as make-icon.py writes it: its Contents.json,
    one icon set (AppIcon) whose Contents.json names the phone's image and (14 Dec) the Mac's ten, and the phone's a
    1024-pixel opaque RGB PNG, 8 bits a channel, with no transparency chunk - App Store Connect refuses an iPhone icon
    with an alpha channel (the Mac's are check_mac_icon's). Nothing else in it, no other catalog under ios/, no loose
    PNG in App/ of a name actool writes beside Assets.car, and (14 Dec) no loose icns in App/: actool writes the Mac's
    AppIcon.icns from the catalog, and a loose one would land on it (8 Dec: actool's won, unwarned). (T0) The Apple TV's
    own catalog, in its own folder, is check_tv_icon's."""
    catalogs = sorted(found.relative_to(IOS).as_posix() for found in IOS.rglob("*.xcassets") if ".build" not in found.parts)
    catalogs = [found for found in catalogs if found != TV_CATALOG]
    if catalogs != [CATALOG]:
        problems.append(f"the asset catalogs under ios/ are {catalogs}, not [{CATALOG!r}] alone - the app icon's, "
                        "which make-icon.py writes")
    catalog = IOS / CATALOG
    if not catalog.is_dir():
        return
    icon_set = catalog / f"{APP_ICON}.appiconset"
    held = sorted(path.relative_to(catalog).as_posix() for path in catalog.rglob("*")
                  if path.is_file() and path.name != ".DS_Store")
    wanted = sorted(["Contents.json", f"{APP_ICON}.appiconset/Contents.json", f"{APP_ICON}.appiconset/{ICON_IMAGE}"]
                    + [f"{APP_ICON}.appiconset/{name}" for name, _, _ in MAC_IMAGES])
    if held != wanted:
        problems.append(f"{CATALOG} holds {held}, not {wanted} - the app icon alone, as make-icon.py writes it")
    for path, value in ((catalog / "Contents.json", {"info": CATALOG_INFO}),
                        (icon_set / "Contents.json", {"images": ICON_SET_IMAGES, "info": CATALOG_INFO})):
        try:
            read = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as error:
            problems.append(f"{path.relative_to(IOS)} can't be read: {error}")
            continue
        if read != value:
            problems.append(f"{path.relative_to(IOS)} is {read}, not {value}")
    image = icon_set / ICON_IMAGE
    data = image.read_bytes() if image.is_file() else b""
    size = png_size(data) if data else None
    if size is None:
        problems.append(f"{CATALOG}/{APP_ICON}.appiconset/{ICON_IMAGE} is missing or isn't a PNG")
    elif size != (1024, 1024, 2) or data[24] != 8 or png_chunk(data, b"tRNS"):
        problems.append(f"{CATALOG}/{APP_ICON}.appiconset/{ICON_IMAGE} is {size[0]}x{size[1]}, colour type {size[2]}, "
                        f"{data[24]} bits{', with a tRNS chunk' if png_chunk(data, b'tRNS') else ''} - not a 1024x1024 "
                        "opaque RGB PNG of 8 bits a channel (App Store Connect refuses an icon with transparency)")
    for path in (IOS / "App").rglob("*.png"):
        if LOOSE_ICON.fullmatch(path.name) and not any(part.endswith(".xcassets") for part in path.parts):
            problems.append(f"{path.relative_to(IOS)}: a loose icon PNG - actool writes its own of that name beside "
                            "Assets.car, and one of the two would be lost without a word")
    for path in (IOS / "App").rglob("*.icns"):
        problems.append(f"{path.relative_to(IOS)}: a loose icns - actool writes the Mac's AppIcon.icns from the catalog "
                        "(its one producer), and a loose one would land on it, one of the two lost without a word")


def tv_catalog() -> dict:
    """(T0) What the Apple TV's catalog holds, by each file's path in it: a Contents.json's value, or a picture as
    (width, height, colour type)."""
    held: dict = {"Contents.json": {"info": CATALOG_INFO}}
    assets = []

    def image_set(folder: str, stem: str, size: tuple, scales: tuple, colour: int) -> None:
        images = []
        for scale in scales:
            name = f"{stem}{'' if scale == 1 else f'@{scale}x'}.png"
            images.append({"filename": name, "idiom": "tv", "scale": f"{scale}x"})
            held[f"{folder}/{name}"] = (size[0] * scale, size[1] * scale, colour)
        held[f"{folder}/Contents.json"] = {"images": images, "info": CATALOG_INFO}

    for name, role, size, scales in TV_ICONS:
        stack = f"{TV_BRAND}/{name}.imagestack"
        held[f"{stack}/Contents.json"] = {"info": CATALOG_INFO,
                                          "layers": [{"filename": f"{layer}.imagestacklayer"} for layer in TV_LAYERS]}
        for layer, colour in TV_LAYERS.items():
            held[f"{stack}/{layer}.imagestacklayer/Contents.json"] = {"info": CATALOG_INFO}
            image_set(f"{stack}/{layer}.imagestacklayer/Content.imageset", f"{name}-{layer}", size, scales, colour)
        assets.append({"filename": f"{name}.imagestack", "idiom": "tv", "role": role, "size": f"{size[0]}x{size[1]}"})
    for name, role, size, scales in TV_SHELVES:
        image_set(f"{TV_BRAND}/{name}.imageset", name, size, scales, 2)
        assets.append({"filename": f"{name}.imageset", "idiom": "tv", "role": role, "size": f"{size[0]}x{size[1]}"})
    held[f"{TV_BRAND}/Contents.json"] = {"assets": assets, "info": CATALOG_INFO}
    return held


def check_tv_icon(problems: list) -> None:
    """(T0) The Apple TV's catalog is tv_catalog()'s files and no others. A layered icon's every picture must be its
    canvas's size, and its back layer and the Top Shelf's pictures opaque: held here as no alpha channel at all."""
    catalog = IOS / TV_CATALOG
    if not catalog.is_dir():
        problems.append(f"there is no {TV_CATALOG}: the Apple TV's icon and Top Shelf pictures (make-tv-icon.py writes it)")
        return
    wanted = tv_catalog()
    held = {path.relative_to(catalog).as_posix() for path in catalog.rglob("*") if path.is_file() and path.name != ".DS_Store"}
    for name in sorted(held - set(wanted)):
        problems.append(f"{TV_CATALOG}/{name} isn't one of make-tv-icon.py's files")
    for name, value in wanted.items():
        path = catalog / name
        if name not in held:
            problems.append(f"{TV_CATALOG}/{name} is missing (make-tv-icon.py writes it)")
        elif isinstance(value, dict):
            try:
                read = json.loads(path.read_text(encoding="utf-8"))
            except ValueError as error:
                problems.append(f"{TV_CATALOG}/{name} can't be read: {error}")
                continue
            if read != value:
                problems.append(f"{TV_CATALOG}/{name} is {read}, not {value}")
        else:
            data = path.read_bytes()
            size = png_size(data)
            if size != value or data[24] != 8 or png_chunk(data, b"tRNS"):
                kind = "opaque RGB, with no alpha channel" if value[2] == 2 else "RGBA"
                problems.append(f"{TV_CATALOG}/{name} isn't a {value[0]}x{value[1]} PNG of 8 bits a channel, {kind}"
                                + (f": it is {size[0]}x{size[1]}, colour type {size[2]}" if size else ""))
    if TV_XCCONFIG[-1] != ("ASSETCATALOG_COMPILER_APPICON_NAME", TV_BRAND.removesuffix(".brandassets")):
        problems.append(f"TV_XCCONFIG's icon isn't {TV_BRAND}'s name")


def png_chunk(data: bytes, kind: bytes) -> bool:
    """Whether a PNG has a chunk of this type."""
    at = 8
    while at + 8 <= len(data):
        length = struct.unpack(">I", data[at:at + 4])[0]
        if data[at + 4:at + 8] == kind:
            return True
        at += 12 + length
    return False


def swift_code(path: Path) -> str:
    """A Swift or C file's text with its comments left out (// to the end of a line, and /* */), so a doc comment that
    names an API isn't taken for a call. A line with a quote before its // is kept whole (the // may be a string's, as
    in a URL): at worst a comment after a string is searched too, never a call missed."""
    text = path.read_text(encoding="utf-8", errors="replace")
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return "\n".join(line.split("//", 1)[0] if "//" in line and '"' not in line.split("//", 1)[0] else line
                     for line in text.splitlines())


def required_reason_calls() -> dict:
    """Each kind of required-reason API the app is built calling, with where it is first called (file:line) - from App/,
    (T0) TV/ and (T8) TVShelf/, whose app and extension take the same privacy manifest, and the package's linked targets,
    comments left out."""
    roots = [IOS / "App", IOS / "TV", IOS / "TVShelf"] + [IOS / "DeadwaxKit" / "Sources" / name for name in LINKED_SOURCES]
    found: dict = {}
    for root in roots:
        for path in sorted(root.rglob("*")):
            if path.suffix not in (".swift", ".c", ".h", ".m") or not path.is_file():
                continue
            for number, line in enumerate(swift_code(path).splitlines(), 1):
                for kind, pattern in REQUIRED_REASON_APIS.items():
                    if kind not in found and re.search(pattern, line):
                        found[kind] = f"{path.relative_to(IOS).as_posix()}:{number}"
    return found


def check_privacy(problems: list) -> None:
    """(TestFlight, step 2) App/PrivacyInfo.xcprivacy - the synchronized folder copies it to the bundle's root, where
    App Store Connect looks: no tracking, no tracking domains, no data collected, and exactly PRIVACY_REASONS' kinds and
    reasons, which are exactly the kinds the code calls."""
    path = IOS / PRIVACY
    try:
        manifest = plistlib.loads(path.read_bytes())
    except Exception as error:  # noqa: BLE001 - any failure is the finding
        problems.append(f"{PRIVACY} is missing or doesn't parse: {error} - App Store Connect refuses an upload without "
                        "a privacy manifest that gives its required-reason APIs' reasons")
        return
    if manifest.get("NSPrivacyTracking") is not False:
        problems.append(f"{PRIVACY}: NSPrivacyTracking isn't NO - deadwax tracks no one")
    if manifest.get("NSPrivacyTrackingDomains") != []:
        problems.append(f"{PRIVACY}: NSPrivacyTrackingDomains isn't an empty list")
    if manifest.get("NSPrivacyCollectedDataTypes") != []:
        problems.append(f"{PRIVACY}: NSPrivacyCollectedDataTypes isn't an empty list - deadwax collects nothing for "
                        "itself (what it sends goes to the person's own deadwax)")
    declared = {}
    for entry in manifest.get("NSPrivacyAccessedAPITypes") or []:
        kind = entry.get("NSPrivacyAccessedAPIType") if isinstance(entry, dict) else None
        if kind in declared:
            problems.append(f"{PRIVACY}: {kind} twice")
        declared[kind] = list(entry.get("NSPrivacyAccessedAPITypeReasons", [])) if isinstance(entry, dict) else None
    if declared != PRIVACY_REASONS:
        problems.append(f"{PRIVACY}: its required-reason APIs are {declared}, not {PRIVACY_REASONS} as check_project.py "
                        "gives them")
    calls = required_reason_calls()
    for kind in REQUIRED_REASON_APIS:
        if kind in calls and kind not in PRIVACY_REASONS:
            problems.append(f"{calls[kind]} calls a required-reason API of {kind}, which the privacy manifest gives no "
                            "reason for: add one (Apple's list) to PRIVACY_REASONS and the manifest")
        elif kind in PRIVACY_REASONS and kind not in calls:
            problems.append(f"{PRIVACY} gives reasons for {kind}, and nothing in the app calls one: take it out of "
                            "PRIVACY_REASONS and the manifest")


def main() -> int:
    problems: list = []
    found = check_pbxproj(problems)
    if found:
        check_schemes(problems, {APP_TARGET: found["target_id"], TV_TARGET: found["tv_id"]})
        check_tv_files(problems, found["tv_files"])
        check_tv_files(problems, found["shelf_files"], SHELF_TARGET)
    check_xcconfigs(problems)
    check_info_plist(problems)
    check_mac_plist(problems)
    check_tv_plist(problems)
    check_shelf_files(problems)
    check_mac_icon(problems)
    check_catalog(problems)
    check_tv_icon(problems)
    check_privacy(problems)
    check_no_storyboards(problems)
    for problem in problems:
        print("PROBLEM:", problem)
    if problems:
        return 1
    print("ok: the project, the schemes, the xcconfigs, Info.plist, Info-Mac.plist, Info-TV.plist and Info-TVShelf.plist, "
          "the Apple TV's entitlements, the icon catalogs, the Mac's icon, the privacy manifest and the fonts check out")
    return 0


if __name__ == "__main__":
    sys.exit(main())
