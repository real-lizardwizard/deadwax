"""
The Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): what the App's sources must hold for its target,
read as Swift reads them (tests/test_ios_no_web_app.py's reading: comments and string literals blanked).

  - The saved play queue is the phone's and the Mac's. Navidrome and deadwax keep one for each person, so a save from the
    TV would replace what the other two resume: a ResumeController, and the routes it asks through, are made in one place,
    past Core's Resume.follows(on:), which is false for the TV - and nothing else in the App names the queue's routes.
  - What tvOS answers another way is asked through Platform: where the app keeps its files (Application Support, and on
    the TV Caches, the one folder it may write), the battery, and the volume's free space.
  - The target itself, DeadwaxTV: ios/scripts/check_project.py holds the project, its settings and the files it is given,
    and here each of its checks is shown to say so when that is broken - its layered icon and Top Shelf pictures too.
  - Its screens (notes/ios.md "The Apple TV, T1"): nothing in ios/TV reaches past the phone's models, and every word it shows
    is Core's; its sizes are the drawings' (ios/design/tv.css); Play/Pause's two roads, on every page; where the remote's Back
    goes; what coming to the front asks for; and that no page, and no state of one, is without something for the remote to
    be on - on tvOS that is a page Back can't be counted on to leave.
"""

import importlib.util
import plistlib
import re
import shutil
import struct
import sys
import zlib
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"


def _load(path: Path):
    spec = importlib.util.spec_from_file_location(f"_tv_{path.stem}", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


mac = _load(Path(__file__).resolve().parent / "test_ios_mac.py")
bare, body = mac.bare, mac._body


def app_code() -> dict[str, str]:
    return {name: bare(text) for name, text in mac.app_sources().items()}


# ---------------------------------------------------------------------------------------------- the saved play queue

def test_resume_is_made_in_one_place_past_the_rule_that_leaves_the_tv_out():
    app = app_code()
    for made in ("ResumeController(", "ResumeRoutes(", "ResumePlayerLink("):
        where = {name: len(re.findall(rf"(?<![\w.]){re.escape(made)}", code)) for name, code in app.items()}
        assert {name: count for name, count in where.items() if count} == {"Models/PlayerModel.swift": 1}, made
    changed = body(app["Models/PlayerModel.swift"], "private func serverChanged()")
    guard = "guard Resume.follows(on: Platform.device) else { return }"
    assert changed.count(guard) == 1 and app["Models/PlayerModel.swift"].count("Resume.follows(") == 1
    after = changed[changed.index(guard):]
    for made in ("ResumePlayerLink(", "ResumeRoutes(", "ResumeController(", "resuming = made", "made.start()"):
        assert made in after and made not in changed[:changed.index(guard)], made
    #? straight in the function, not inside a branch or a closure whose return would leave the rest to run
    before = changed[changed.index("{") + 1:changed.index(guard)]
    assert before.count("{") == before.count("}")
    #? and what came before the guard asks nothing of the queue's: the engine's client, and the covers asked ahead
    assert "queueCoversAhead()" in before and "link?.clientBox.client = server.client" in before
    #? the rule itself, one answer for each device (AppleTVTests runs it)
    rule = body(bare((IOS / "DeadwaxKit/Sources/DeadwaxCore/Resume.swift").read_text(encoding="utf-8")),
                "public static func follows(on device: Device) -> Bool")
    assert " ".join(rule.split()).endswith("switch device { case .iPhone, .mac: return true case .tv: return false } }")


def test_nothing_else_names_the_queues_routes():
    #? the three routes by their names in Core's Routes, and by their path in anything written out by hand
    names = re.compile(r"\bRoutes\.(queue|saveQueue|saveQueueAt)\b")
    asked = {name: names.findall(code) for name, code in app_code().items() if names.search(code)}
    assert asked == {"Models/PlayerModel+Resume.swift": ["queue", "saveQueue", "saveQueueAt"]}
    routes = body(app_code()["Models/PlayerModel+Resume.swift"], "final class ResumeRoutes: ResumeServer")
    assert len(names.findall(routes)) == 3
    kit = IOS / "DeadwaxKit" / "Sources"
    for path in sorted([*kit.rglob("*.swift"), *(IOS / "App").rglob("*.swift"), *(IOS / "TV").rglob("*.swift")]):
        text = path.read_text(encoding="utf-8")
        if path.name != "Routes.swift":
            assert not re.search(r'"[^"\n]*navidrome/queue', text), path
            if "App" not in path.relative_to(IOS).parts[:1]:
                assert not names.search(bare(text)), path


# ------------------------------------------------------------------------- what tvOS answers another way, by Platform

def test_the_apps_files_are_kept_where_platform_says():
    app = app_code()
    asks = {name: code.count("FileManager.default.urls(for: Platform.keptFiles, in: .userDomainMask)")
            for name, code in app.items()}
    assert {name: count for name, count in asks.items() if count} == {
        "Downloads/DownloadStore.swift": 1, "EQ/EQStore.swift": 1, "Models/AlbumIndexStore.swift": 1,
        "Models/ServerModel.swift": 1}
    #? on the iPhone and the Mac the folder it has always been, for both halves; the Mac's sign-in file is its own
    both = app["Shared/Platform.swift"].split("#if targetEnvironment(macCatalyst)")[0]
    assert "static let keptFiles = FileManager.SearchPathDirectory.applicationSupportDirectory" in both
    named = {name for name, code in app.items() if "applicationSupportDirectory" in code}
    assert named == {"Shared/Platform.swift", "SessionStore.swift"}
    assert "Platform.mac ? macFile?.read(server) : SessionKeychain.read(server)" in app["SessionStore.swift"]


def test_the_free_space_is_the_reading_it_was():
    app = app_code()
    both = app["Shared/Platform.swift"].split("#if targetEnvironment(macCatalyst)")[0]
    space = " ".join(body(both, "static func freeSpace(at folder: URL) -> Int64?").split())
    assert space.endswith("{ let values = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]) "
                          "return values?.volumeAvailableCapacityForImportantUsage }")
    store = " ".join(body(app["Downloads/DownloadStore.swift"], "static func freeSpace() -> Int64?").split())
    assert store.endswith("{ Platform.freeSpace(at: base.deletingLastPathComponent()) }")
    named = {name for name, code in app.items() if "volumeAvailableCapacity" in code}
    assert named == {"Shared/Platform.swift"}


# ------------------------------------------------------------------------------------- the target, by check_project.py

project = _load(IOS / "scripts" / "check_project.py")
PBXPROJ, SCHEMES = "Deadwax.xcodeproj/project.pbxproj", "Deadwax.xcodeproj/xcshareddata/xcschemes"


@pytest.fixture
def tree(tmp_path, monkeypatch):
    """ios/ copied - its project, its settings, the files the TV may take and its own, the package's manifest and one folder
    of its code - with check_project.py pointed at the copy: a function that says what it finds there. The fonts and
    pictures by name alone (10 MB of them, once a case)."""
    def copied(source: str, to: str) -> None:
        if source.endswith((".ttf", ".png")):
            Path(to).touch()
        else:
            shutil.copy(source, to)

    for folder in ("App", "Config", "TV", "Deadwax.xcodeproj"):
        shutil.copytree(IOS / folder, tmp_path / folder, copy_function=copied, ignore=shutil.ignore_patterns(
            "Local.xcconfig", "device", "xcuserdata", ".DS_Store", "Mac", "Root", "Icon", "Turntable"))
    (tmp_path / "DeadwaxKit" / "Sources" / "DeadwaxCore").mkdir(parents=True)
    shutil.copy(IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "Resume.swift", tmp_path / "DeadwaxKit" / "Sources" / "DeadwaxCore")
    shutil.copy(IOS / "DeadwaxKit" / "Package.swift", tmp_path / "DeadwaxKit")
    monkeypatch.setattr(project, "IOS", tmp_path)
    monkeypatch.setattr(project, "PROJECT", tmp_path / "Deadwax.xcodeproj")

    def problems() -> list:
        found: list = []
        ids = project.check_pbxproj(found)
        project.check_schemes(found, {"Deadwax": ids["target_id"], "DeadwaxTV": ids["tv_id"]})
        project.check_tv_files(found, ids["tv_files"])
        project.check_xcconfigs(found)
        project.check_tv_plist(found)
        return found

    return tmp_path, problems


def test_the_apple_tvs_target_checks_out(tree):
    root, problems = tree
    assert problems() == []
    #? what the project gives the TV, as check_project reads it from the .pbxproj: ios/TV, the three folders, the list
    ids = project.check_pbxproj([])
    files = {path.relative_to(root).as_posix() for path in ids["tv_files"]}
    assert files == {path.relative_to(root).as_posix() for folder in project.TV_FOLDERS
                     for path in (root / folder).rglob("*") if path.is_file() and ".xcassets/" not in path.as_posix()} \
        | {f"App/{name}" for name in project.TV_FILES}
    assert {"TV/TVApp.swift", "TV/TVPlatform.swift", "App/Models/PlayerModel.swift", "App/Shared/Palette.swift",
            "App/Fonts/MPLUS1-Regular.ttf", "App/PrivacyInfo.xcprivacy"} <= files
    #? and none of what the two apps draw or ask apart: their Platform and routes, the entry point, the Mac's folder
    assert not {"App/Shared/Platform.swift", "App/Shared/Routes.swift", "App/DeadwaxApp.swift"} & files
    assert not [name for name in files if name.startswith(("App/Mac/", "App/Phone/", "App/Root/"))]


def _edit(name: str, old: str, new: str, count: int = 1):
    def change(root: Path) -> None:
        text = (root / name).read_text(encoding="utf-8")
        assert text.count(old) >= 1, (name, old)
        (root / name).write_text(text.replace(old, new, count), encoding="utf-8")
    return change


def _plist(**changes):
    def change(root: Path) -> None:
        path = root / "Config" / "Info-TV.plist"
        info = plistlib.loads(path.read_bytes())
        for key, value in changes.items():
            if value is None:
                info.pop(key)
            else:
                info[key] = value
        path.write_bytes(plistlib.dumps(info))
    return change


def _phone_plist(root: Path) -> None:
    path = root / "Config" / "Info.plist"
    info = plistlib.loads(path.read_bytes())
    path.write_bytes(plistlib.dumps({**info, "UIFileSharingEnabled": True}))


def _write(name: str, text: str):
    def change(root: Path) -> None:
        (root / name).write_text(text, encoding="utf-8")
    return change


_SET = "/* Exceptions for \"App\" folder in \"DeadwaxTV\" target */"
_LAST = "				URLSessionTransport.swift,\n"


@pytest.mark.parametrize("change, words", [
    #? the targets, by name
    (_edit(PBXPROJ, "			name = DeadwaxTV;", "			name = DeadwaxTop;"), "the targets are ['Deadwax', 'DeadwaxTop'], not"),
    (_edit(PBXPROJ, "				DA0000000000000000000020 /* DeadwaxTV */,\n			);\n		};\n/* End PBXProject",
           "			);\n		};\n/* End PBXProject"), "the targets are ['Deadwax'], not"),
    (_edit(PBXPROJ, 'productReference = DA000000000000000000001C /* Deadwax.app */;\n			productType = "com.apple.product-type.application";',
           'productReference = DA000000000000000000001C /* Deadwax.app */;\n			productType = "com.apple.product-type.tv-app-extension";'),
     "target DeadwaxTV is a com.apple.product-type.tv-app-extension"),
    #? the folders of each: one more, one fewer, the iPhone's given the TV's
    (_edit(PBXPROJ, "				DA0000000000000000000031 /* Look */,\n				DA0000000000000000000032 /* Fonts */,\n			);\n			name = DeadwaxTV;",
           "				DA0000000000000000000032 /* Fonts */,\n			);\n			name = DeadwaxTV;"),
     "the DeadwaxTV target's synchronized folders are ['TV', 'App/Models', 'App/Fonts'], not"),
    (_edit(PBXPROJ, "				DA0000000000000000000006 /* App */,\n			);\n			name = Deadwax;",
           "				DA0000000000000000000006 /* App */,\n				DA000000000000000000002F /* TV */,\n			);\n			name = Deadwax;"),
     "the Deadwax target's synchronized folders are ['App', 'TV'], not ['App']"),
    #? the single files: a folder's name (Xcode ignores it), a file that isn't there, one more, one fewer, another order,
    #? one a folder of the target's gives it already
    (_edit(PBXPROJ, "				Shared/Typeface.swift,\n", "				Shared,\n"),
     "the DeadwaxTV target lists the folder App/Shared: Xcode ignores a folder there without a word"),
    (_edit(PBXPROJ, _LAST, _LAST + "				Shared/Gone.swift,\n"), "the DeadwaxTV target lists App/Shared/Gone.swift, which isn't there"),
    (_edit(PBXPROJ, _LAST, _LAST + "				Shared/Platform.swift,\n"), "it has ['Shared/Platform.swift'] more and [] fewer"),
    (_edit(PBXPROJ, _LAST, ""), "it has [] more and ['URLSessionTransport.swift'] fewer"),
    (_edit(PBXPROJ, _LAST, _LAST + _LAST), "it has [] more and [] fewer, in another order (or one twice)"),
    (_edit(PBXPROJ, _LAST, _LAST + "				Models/PlayerModel.swift,\n"),
     "lists App/Models/PlayerModel.swift, which one of its folders already gives it"),
    #? no exceptions for the iPhone's target, and no other set anywhere
    (_edit(PBXPROJ, "			target = DA0000000000000000000020 /* DeadwaxTV */;", "			target = DA000000000000000000000B /* Deadwax */;"),
     "the project's exception sets are [('App', 'Deadwax')], not App's for DeadwaxTV alone"),
    (_edit(PBXPROJ, "			isa = PBXFileSystemSynchronizedRootGroup;\n			path = TV;",
           "			isa = PBXFileSystemSynchronizedRootGroup;\n			exceptions = (\n				DA000000000000000000002E "
           + _SET + ",\n			);\n			path = TV;"),
     "the project's exception sets are [('App', 'DeadwaxTV'), ('TV', 'DeadwaxTV')], not"),
    (_edit(PBXPROJ, "				URLSessionTransport.swift,\n			);\n",
           "				URLSessionTransport.swift,\n			);\n			additionalCompilerFlagsByRelativePath = {\n			};\n"),
     "the DeadwaxTV list of App/'s files has"),
    #? the configurations: the TV's off TV.xcconfig, and a setting written in the .pbxproj
    (_edit(PBXPROJ, "			baseConfigurationReference = DA000000000000000000001D /* TV.xcconfig */;\n", ""),
     "the DeadwaxTV target's Debug configuration is based on None, not TV.xcconfig"),
    (_edit(PBXPROJ, "TV.xcconfig */;\n			buildSettings = {\n", "TV.xcconfig */;\n			buildSettings = {\n				TVOS_DEPLOYMENT_TARGET = 18.0;\n"),
     "configuration has settings in the .pbxproj, ['TVOS_DEPLOYMENT_TARGET']"),
    #? the package's floor
    (_edit("DeadwaxKit/Package.swift", ", .tvOS(.v17)]", "]"), "Package.swift's platforms don't have .tvOS(.v17)"),
    #? TV.xcconfig, line for line: a value, a line gone, one more, an include
    (_edit("Config/TV.xcconfig", "TVOS_DEPLOYMENT_TARGET = 17.0", "TVOS_DEPLOYMENT_TARGET = 27.0"),
     "TV.xcconfig: TVOS_DEPLOYMENT_TARGET = 27.0 where TVOS_DEPLOYMENT_TARGET = 17.0 should be"),
    (_edit("Config/TV.xcconfig", "ASSETCATALOG_COMPILER_APPICON_NAME = TVIcon\n", ""),
     "TV.xcconfig: no ASSETCATALOG_COMPILER_APPICON_NAME = TVIcon"),
    (_edit("Config/TV.xcconfig", "ASSETCATALOG_COMPILER_APPICON_NAME = TVIcon\n",
           "ASSETCATALOG_COMPILER_APPICON_NAME = TVIcon\nPRODUCT_BUNDLE_IDENTIFIER = net.lizardlounge.deadwax.tv\n"),
     "TV.xcconfig: PRODUCT_BUNDLE_IDENTIFIER = net.lizardlounge.deadwax.tv is one TV_XCCONFIG doesn't name"),
    (_edit("Config/TV.xcconfig", "SDKROOT = appletvos\n", '#include "Base.xcconfig"\nSDKROOT = appletvos\n'),
     "TV.xcconfig includes a file"),
    #? Info-TV.plist against the phone's
    (_plist(UIBackgroundModes=["audio", "fetch"]), "UIBackgroundModes is ['audio', 'fetch'], not ['audio'] as TV_PLIST has it"),
    (_plist(NSLocalNetworkUsageDescription=None), "no NSLocalNetworkUsageDescription - Info.plist has it"),
    (_plist(NSAppTransportSecurity={}), "NSAppTransportSecurity is {}, not {'NSAllowsArbitraryLoads': True}"),
    (_plist(CFBundleIconName="AppIcon"), "CFBundleIconName is one the TV leaves out"),
    (_plist(UIRequiresFullScreen=True), "UIRequiresFullScreen isn't in Info.plist"),
    (_phone_plist, "no UIFileSharingEnabled - Info.plist has it"),
    #? the schemes
    (lambda root: (root / SCHEMES / "DeadwaxTV.xcscheme").unlink(), "there is no shared DeadwaxTV scheme"),
    (_edit(f"{SCHEMES}/DeadwaxTV.xcscheme", "DA0000000000000000000020", "DA000000000000000000000B"),
     "the DeadwaxTV scheme builds ['DA000000000000000000000B', 'DA0000000000000000000020'], not the target"),
    (_edit(f"{SCHEMES}/DeadwaxTV.xcscheme", 'BlueprintName = "DeadwaxTV"', 'BlueprintName = "Deadwax"'),
     "the DeadwaxTV scheme doesn't call its target DeadwaxTV"),
    (lambda root: shutil.copy(root / SCHEMES / "DeadwaxTV.xcscheme", root / SCHEMES / "Other.xcscheme"),
     "the shared schemes are ['Deadwax', 'DeadwaxTV', 'Other'], not ['Deadwax', 'DeadwaxTV']"),
    #? iOS asked for and not tvOS, in a file the TV takes: from a folder, from the list, its own; #unavailable and @available
    (_edit("App/Shared/Typeface.swift", "#available(iOS 26.0, tvOS 26.0, *)", "#available(iOS 26.0, *)"),
     "asks for (iOS 26.0, *) and names no tvOS"),
    (_write("App/Look/New.swift", "func f() {\n    if #unavailable(iOS 18.0) { }\n}\n"),
     "App/Look/New.swift:2 asks for (iOS 18.0) and names no tvOS"),
    (_write("App/Models/New.swift", "@available(iOS 18.0, macCatalyst 18.0, *)\nstruct S {}\n"), "App/Models/New.swift:1 asks for"),
    (_write("TV/New.swift", "let a = if #available(iOS 26, *) { 1 } else { 0 }\n"), "TV/New.swift:1 asks for (iOS 26, *)"),
    #? split over lines, a comment among them, and said once at the line it starts on; and in the package, which the TV links
    (_write("App/Look/New.swift", "func f() {\n    if #available(\n        iOS 26.0, // the glass (its own)\n        *\n    ) { }\n}\n"),
     "App/Look/New.swift:2 asks for (iOS 26.0, *) and names no tvOS"),
    (_write("TV/New.swift", "@available\n(iOS 18.0,\n *)\nstruct S {}\n"), "TV/New.swift:1 asks for (iOS 18.0, *)"),
    (_write("DeadwaxKit/Sources/DeadwaxCore/New.swift", "\nfunc f() { if #available(iOS 18.0, *) { } }\n"),
     "DeadwaxKit/Sources/DeadwaxCore/New.swift:2 asks for (iOS 18.0, *)"),
    (lambda root: shutil.rmtree(root / "DeadwaxKit" / "Sources"), "there are no Swift files in DeadwaxKit/Sources"),
    #? two resources of one name at the bundle's root
    (_write("TV/PrivacyInfo.xcprivacy", ""), "PrivacyInfo.xcprivacy twice in the TV's app (TV/PrivacyInfo.xcprivacy and App/PrivacyInfo.xcprivacy)"),
])
def test_a_target_that_drifted_is_said(tree, change, words):
    root, problems = tree
    change(root)
    found = problems()
    assert [p for p in found if words in p], (words, found)


def test_a_check_that_names_both_or_only_a_comment_is_let_be(tree):
    #? tvOS beside iOS, in either order, on another line; no iOS at all; a comment's; and a file the TV doesn't take
    root, problems = tree
    (root / "TV" / "New.swift").write_text(
        "// #available(iOS 26.0, *) is a trap here\nfunc f() {\n    if #available(tvOS 18.0, iOS 18.0, *) { }\n"
        "    if #available(tvOS 26.0, *) { }\n    if #available(\n        iOS 26.0,\n        tvOS 26.0, *) { }\n}\n", encoding="utf-8")
    (root / "App" / "Phone").mkdir(exist_ok=True)
    (root / "App" / "Phone" / "New.swift").write_text("func g() { if #available(iOS 26.0, *) { } }\n", encoding="utf-8")
    assert problems() == []


def test_the_apps_target_is_as_it_was():
    #? the iPhone's and the Mac's: all of App/, by the one folder, with nothing left out, and nothing of ios/TV
    objects = project.parse_openstep((IOS / PBXPROJ).read_text(encoding="utf-8"))["objects"]
    app = next(obj for obj in objects.values() if obj.get("name") == "Deadwax" and obj["isa"] == "PBXNativeTarget")
    assert [objects[g]["path"] for g in app["fileSystemSynchronizedGroups"]] == ["App"]
    ours = [obj for obj in objects.values() if "Exception" in obj["isa"]]
    assert [objects[held["target"]]["name"] for held in ours] == ["DeadwaxTV"]


# ------------------------------------------------------------------------------------------ the icon and the Top Shelf

@pytest.fixture
def icon(tmp_path, monkeypatch):
    """TV/TVIcon.xcassets copied, with check_project.py pointed at the copy: its folder, and what is found there."""
    shutil.copytree(IOS / "TV" / "TVIcon.xcassets", tmp_path / "TV" / "TVIcon.xcassets", copy_function=shutil.copy)
    monkeypatch.setattr(project, "IOS", tmp_path)

    def problems() -> list:
        found: list = []
        project.check_tv_icon(found)
        return found

    return tmp_path / "TV" / "TVIcon.xcassets" / "TVIcon.brandassets", problems


def _png(width: int, height: int, colour: int, extra: bytes = b"") -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    rows = (b"\x00" + bytes(width * (3 if colour == 2 else 4))) * height
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, colour, 0, 0, 0)) + extra
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def test_the_icon_is_layered_at_every_size_and_each_picture_is_its_canvas(icon):
    brand, problems = icon
    assert problems() == []
    #? said here apart from check_project's own table: what tvOS asks for, picture by picture (width, height, colour type
    #? - 2 is RGB, with no alpha channel to be anything but opaque)
    size = {path.relative_to(brand).as_posix(): project.png_size(path) for path in sorted(brand.rglob("*.png"))}
    layer = "{}.imagestack/{}.imagestacklayer/Content.imageset/{}-{}{}.png"
    assert size == {
        layer.format("IconStore", "Front", "IconStore", "Front", ""): (1280, 768, 6),
        layer.format("IconStore", "Back", "IconStore", "Back", ""): (1280, 768, 2),
        layer.format("Icon", "Front", "Icon", "Front", ""): (400, 240, 6),
        layer.format("Icon", "Front", "Icon", "Front", "@2x"): (800, 480, 6),
        layer.format("Icon", "Back", "Icon", "Back", ""): (400, 240, 2),
        layer.format("Icon", "Back", "Icon", "Back", "@2x"): (800, 480, 2),
        "Shelf.imageset/Shelf.png": (1920, 720, 2), "Shelf.imageset/Shelf@2x.png": (3840, 1440, 2),
        "ShelfWide.imageset/ShelfWide.png": (2320, 720, 2), "ShelfWide.imageset/ShelfWide@2x.png": (4640, 1440, 2)}
    #? the brand assets folder is the one TV.xcconfig names to actool
    settings = (IOS / "Config" / "TV.xcconfig").read_text(encoding="utf-8")
    assert re.search(r"^ASSETCATALOG_COMPILER_APPICON_NAME = (.+)$", settings, re.M).group(1) == brand.stem


@pytest.mark.parametrize("name, data, words", [
    #? an alpha channel on a back layer or a Top Shelf picture, or transparency by a chunk
    ("Icon.imagestack/Back.imagestacklayer/Content.imageset/Icon-Back@2x.png", _png(800, 480, 6),
     "isn't a 800x480 PNG of 8 bits a channel, opaque RGB, with no alpha channel: it is 800x480, colour type 6"),
    ("Shelf.imageset/Shelf.png", _png(1920, 720, 6), "colour type 6"),
    ("IconStore.imagestack/Back.imagestacklayer/Content.imageset/IconStore-Back.png",
     _png(1280, 768, 2, struct.pack(">I", 6) + b"tRNS" + bytes(10)), "no alpha channel"),
    #? a picture off its canvas's size, by one pixel; a front layer with nothing to see through; not a picture
    ("Icon.imagestack/Front.imagestacklayer/Content.imageset/Icon-Front.png", _png(400, 239, 6), "it is 400x239"),
    ("IconStore.imagestack/Front.imagestacklayer/Content.imageset/IconStore-Front.png", _png(1280, 768, 2), "PNG of 8 bits a channel, RGBA"),
    ("ShelfWide.imageset/ShelfWide@2x.png", b"", "isn't a 4640x1440 PNG"),
    #? a file that isn't the script's, one gone, a role or a size changed
    ("Icon.imagestack/Middle.imagestacklayer/Contents.json", b"{}", "isn't one of make-tv-icon.py's files"),
    ("Icon.imagestack/Front.imagestacklayer/Contents.json", None, "is missing"),
    ("Contents.json", b'{"assets": [], "info": {"author": "xcode", "version": 1}}', "Contents.json is {'assets': []"),
    ("Shelf.imageset/Contents.json", b"{", "can't be read"),
])
def test_an_icon_that_drifted_is_said(icon, name, data, words):
    brand, problems = icon
    path = brand / name
    if data is None:
        path.unlink()
    else:
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(data)
    found = problems()
    assert len(found) == 1 and words in found[0] and name in found[0], (words, found)


def test_the_apps_one_catalog_is_still_its_only_one(monkeypatch, tmp_path):
    #? check_catalog leaves the TV's catalog alone and nothing else: a second anywhere is still said
    shutil.copytree(IOS / "App" / "Icon", tmp_path / "App" / "Icon", copy_function=shutil.copy)
    (tmp_path / "TV" / "TVIcon.xcassets").mkdir(parents=True)
    monkeypatch.setattr(project, "IOS", tmp_path)
    found: list = []
    project.check_catalog(found)
    assert found == []
    (tmp_path / "TV" / "Other.xcassets").mkdir()
    project.check_catalog(found)
    assert len(found) == 1 and "['App/Icon/Assets.xcassets', 'TV/Other.xcassets']" in found[0]


def test_the_icon_is_make_tv_icons(tmp_path, monkeypatch):
    """make-tv-icon.py's catalog is the one check_project.py holds, and run again it writes what is committed: byte for
    byte on a Mac, where it is run; elsewhere the same files of the same sizes (another libm, another zlib)."""
    pytest.importorskip("numpy")
    script = _load(IOS / "scripts" / "make-tv-icon.py")
    colour = {"Front": 6, "Back": 2, "Shelf": 2}
    assert {name: value if isinstance(value, dict) else (*value[1:], colour[value[0]])
            for name, value in script.files().items()} == project.tv_catalog()
    monkeypatch.setattr(script, "CATALOG", tmp_path)
    assert script.main() == 0
    held = IOS / "TV" / "TVIcon.xcassets"
    made = sorted(path.relative_to(tmp_path) for path in tmp_path.rglob("*") if path.is_file())
    assert made == sorted(path.relative_to(held) for path in held.rglob("*") if path.is_file() and path.name != ".DS_Store")
    for name in made:
        mine, committed = (tmp_path / name).read_bytes(), (held / name).read_bytes()
        if name.suffix == ".json" or sys.platform == "darwin":
            assert mine == committed, name
        else:
            assert project.png_size(mine) == project.png_size(committed), name


# ------------------------------------------------------------------------------------------------------- its screens

def tv_code() -> dict[str, str]:
    return {path.name: bare(path.read_text(encoding="utf-8")) for path in sorted((IOS / "TV").glob("*.swift"))}


def test_the_tvs_own_code_is_the_tvs_alone():
    tv = tv_code()
    assert sorted(tv) == ["TVAlbumPage.swift", "TVAlbums.swift", "TVApp.swift", "TVFrame.swift", "TVLook.swift", "TVNavigation.swift",
                          "TVPlatform.swift", "TVPlaying.swift", "TVScreen.swift", "TVSettings.swift", "TVSignIn.swift"]
    everything = "".join(tv.values())
    #? no switch by platform: the target is the switch
    assert not re.search(r"^\s*#(?:if|elseif)\b", everything, re.M)
    #? the engine is the phone's as it is: nothing here makes one, changes it or plays by it but PlayerModel
    assert not re.search(r"\bPlaybackEngine\b|\bAVAudioEngine\b|\bAVPlayer\b", everything)
    #? nothing of the saved queue, and none of the models the TV leaves out yet. No New mark is cleared (LibraryModel.opened,
    #? a write): the TV draws none, and whoever is in the room browses it
    for left_out in ("Resume", "Routes", "opened(", "HistoryModel(", "DownloadModel(", "PinsModel(", "EQModel(", "LyricsModel(",
                     "SearchModel(", "RequestsModel(", "DeckController("):
        assert left_out not in everything, left_out
    #? the port of DeadwaxApp's start: each of these once
    start = body(tv["TVApp.swift"], "init()")
    for line in ("FLACCut.sweep()", "transport.listen {", "CoverCache.shared.reach(online:", "reachability.start()",
                 "server.whenPersonChanges {", "player.reset()", "navigation.reset()", "library.reset()"):
        assert start.count(line) == 1, line


def _flat(code: str) -> str:
    return " ".join(code.split())


def struct(name: str) -> str:
    """One of the TV's own types, on one line."""
    found = [code for code in tv_code().values() if re.search(rf"\bstruct {name}\b", code)]
    assert len(found) == 1, name
    return _flat(body(found[0], re.search(rf"struct {name}\b[^{{]*", found[0]).group(0).strip()))


def test_play_pause_comes_by_both_roads_to_the_one_toggle():
    """In the app the press comes to its views, from everywhere else through the phone's Now Playing controls: each is one
    line, and with either gone nothing else here would say so."""
    everything = "".join(tv_code().values())
    assert everything.count("onPlayPauseCommand") == 1
    assert "content.onPlayPauseCommand { if player.hasQueue { player.toggle() } }" in struct("TVPlayPause")
    #? on every page - the frame's own and each pushed over it, a screen of its own to tvOS - and on the gates' whole screen
    assert everything.count(".modifier(TVPlayPause())") == 2
    assert "TVDebugLine() } .modifier(TVPlayPause())" in struct("TVScreen")
    page = _flat(body(tv_code()["TVLook.swift"], "func tvPage() -> some View"))
    assert page.endswith(".modifier(TVPlayPause()) }")
    frame = struct("TVFrame")
    assert everything.count(".tvPage()") == frame.count(".tvPage()") == 2
    assert "} .tvPage() .navigationDestination(for: AppRoute.self) { (route: AppRoute) in page(route).tvPage() }" in frame
    assert "NowPlayingController.swift" in project.TV_FILES
    controls = _flat(app_code()["NowPlayingController.swift"])
    for command, does in (("playCommand", "play"), ("pauseCommand", "pause"), ("togglePlayPauseCommand", "toggle")):
        assert f"center.{command}.addTarget {{ _ in onMain {{ actions.{does}() }}; return .success }}" in controls, command


def _phase(code: str, name: str, until: str) -> list[str]:
    """What a view's `.onChange(of: scenePhase)` does in one phase, line by line."""
    does = code.split(".onChange(of: scenePhase)", 1)[1].split(f"case .{name}:", 1)[1].split(until, 1)[0]
    return [line.strip() for line in does.splitlines() if line.strip()]


def test_the_launch_starts_once_whichever_screen_is_up():
    """The start and the scene's phases are on a stack round both, not a Group: a Group hands its modifiers to the branch in
    it, so the app coming up in the sign-in's place would start the launch again."""
    assert re.match(r".*?var body: some View \{ ZStack \{ if server\.launch == \.ready, server\.signInOver == nil \{ TVFrame\(\) "
                    r"\} else \{", struct("TVScreen"))
    assert "Group {" not in struct("TVScreen") and struct("TVScreen").count(".task { await server.start() }") == 1


def test_the_scene_does_what_the_phones_does_and_asks_the_list_again():
    #? RootView's own lines, but the EQ's (the TV has none yet); and on coming to the front the lists, where they are old.
    #? refreshIfOld alone: libraryShown would ask for two things this screen doesn't show, and a refresh whatever its age
    phone, tv = app_code()["Root/RootView.swift"], tv_code()["TVScreen.swift"]
    shared = [line for line in _phase(phone, "active", "case .background:") if not line.startswith("eq.")]
    assert len(shared) == 3 and _phase(tv, "active", "case .background:") == shared + [
        "AlbumScope.allCases.forEach(library.refreshIfOld)"]
    left = [line for line in _phase(phone, "background", "default:") if not line.startswith("eq.")]
    assert left == _phase(tv, "background", "default:") == ["player.movedToBackground()"]
    assert "libraryShown" not in "".join(tv_code().values())


def test_back_goes_to_the_bar_and_from_the_bar_leaves_the_app():
    """The remote's Back (App Design, 25 Dec): a page goes, by the system; in a tab it goes to the bar, on the tab that is on;
    from the bar nothing here takes it, so tvOS does. And in the order's choices it closes them."""
    everything = "".join(tv_code().values())
    assert everything.count("onExitCommand") == 2
    frame = struct("TVFrame")
    assert ("TVBar(stop: $bar) tab .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading) .focusSection() "
            ".onExitCommand { if navigation.ordering { navigation.ordering = false } else { bar = .tab(navigation.tab) } } } "
            ".onChange(of: bar) { _, now in if now != nil { navigation.ordering = false } } .tvPage()") in frame, \
        "on the tab's content, never round the bar"
    assert ".focused(stop, equals: .tab(tab))" in struct("TVBar")
    order = struct("TVOrder")
    assert ".onExitCommand(perform: back)" in order
    #? closed by Back or a choice, the remote is on its word again; and closed by its coming back there by itself. Never by its
    #? being on none of the choices, which it may be for a moment as they open or between two of them
    assert "onChange(of: on)" not in order
    albums = struct("TVAlbums")
    assert "private func backToWord() { navigation.ordering = false onOrder = true }" in albums
    assert "choose: choose, back: backToWord)" in albums
    assert ".onChange(of: onOrder) { _, now in if now { navigation.ordering = false } }" in albums
    assert "library.sort = sort backToWord()" in albums


def test_a_tab_is_chosen_by_select():
    """Not by the remote passing over it: a press up from a grid lands on whichever is nearest."""
    bar = struct("TVBar")
    assert "Button { navigation.tab = tab } label:" in bar
    assert "".join(tv_code().values()).count("navigation.tab = ") == 1
    #? the bar has the tabs there are, and the frame a page for each
    navigation = tv_code()["TVNavigation.swift"]
    tabs = re.findall(r"^    case (\w+)$", body(navigation, "enum AppTab: Hashable, CaseIterable"), re.M)
    assert tabs == ["albums", "settings"] and "ForEach(AppTab.allCases" in bar
    assert "case .albums: TVAlbums() case .settings: TVSettings()" in struct("TVFrame")
    assert "var tab: AppTab = .albums" in navigation


def test_every_page_has_something_for_the_remote_to_be_on():
    """A page opened over the tabs with nothing to focus is one whose Back the system may take for leaving the app. So what
    isn't ready is dimmed and does nothing, and is never disabled."""
    button = struct("TVButton")
    assert "Button { if ready { press() } } label:" in button and ".disabled(" not in button
    page = struct("TVAlbumPage")
    assert page.count("ready: !songs.isEmpty") == 2 and ".disabled(" not in page
    playing = struct("TVPlayingPage")
    assert "ready: player.hasQueue) { player.toggle() }" in playing and ".disabled(" not in playing
    #? the one place anything is: the grid and Yours | All behind the order's choices, whose own word stays
    albums = struct("TVAlbums")
    assert "".join(tv_code().values()).count(".disabled(") - "".join(tv_code()["TVSignIn.swift"]).count(".disabled(") == 2
    assert albums.count(".disabled(navigation.ordering)") == 2


def test_the_song_playing_is_at_the_bars_end_and_opens_its_page():
    bar = struct("TVBar")
    assert "Button { navigation.open(.playing) } label:" in bar and ".focused(stop, equals: .playing)" in bar
    assert "case .playing: TVPlayingPage()" in struct("TVFrame")
    #? beside a sign-in come over the app it is T0's column: one move right is Play or Pause, its section the screen's height
    assert ("HStack(alignment: .top, spacing: 60) { gate .frame(maxWidth: .infinity, maxHeight: .infinity) .focusSection() "
            "if server.launch == .ready { TVPlaying() } } TVDebugLine()") in struct("TVScreen")
    assert struct("TVPlaying").endswith(
        ".frame(width: TVMeasure.side, alignment: .leading) .frame(maxHeight: .infinity, alignment: .top) .focusSection() } } }")


def test_a_play_that_failed_says_so_and_why():
    #? on the bar, on its page and on an album's, which has no bar; with no song - an engine that can't be made keeps no
    #? queue - it is still said
    said = "player.errorLine ?? player.notice"
    everything = "".join(_flat(code) for code in tv_code().values())
    assert everything.count(said) == 4
    for name in ("TVBar", "TVPlaying"):
        view = struct(name)
        assert said in view and "if track != nil || said != nil {" in view, name
        assert "PlayerWords.secondLine(error: said, artist:" in view, name
    assert 'title: track?.title ?? said ?? ""' in struct("TVBar")
    for name in ("TVPlayingPage", "TVAlbumPage"):
        assert said in struct(name) and "Text(said)" in struct(name), name
    #? and the engine's own words are on the Debug line, where the phone's are on Debug
    assert "Text([line, player.lastFailure].compactMap { $0 }.joined(" in struct("TVDebugLine")


def test_every_list_that_isnt_there_can_be_asked_for_again():
    """Nothing to focus is a screen the remote can do nothing on. And Change Address is beside Try Again: after the first
    sign-in the app opens from the /me it kept, so the can't-reach screen isn't where an address that moved shows."""
    tv = tv_code()["TVAlbums.swift"]
    cases = re.split(r"\bcase (?=\.)", _flat(body(tv, "private func list(_ drawn: DrawnShelf?, scope: AlbumScope) -> some View")))[1:]
    drawn = {re.match(r"[.\w, ]+", case).group(0): case.split(":", 1)[1] for case in cases}
    assert set(drawn) == {".loading", ".failed", ".emptyLibrary", ".noAlbums, .noMatch", ".albums"}
    for shown in (".failed", ".albums"):
        assert "again(failure, scope: scope)" in drawn[shown], shown
    for shown in (".emptyLibrary", ".noAlbums, .noMatch"):
        assert drawn[shown].count("tryAgain(scope)") == 1, shown
    again = _flat(body(tv, "private func again(_ failure: APIFailure, scope: AlbumScope) -> some View"))
    assert "tryAgain(scope) TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() }" in again
    #? and stays while it asks, the words over it too: gone at the press, the remote would be on nothing
    assert ("TVWord(words: LibraryWords.tryAgain.titled) { retried[scope] = library.failures[scope] "
            "Task { await library.refresh(scope) retried[scope] = nil } }"
            in _flat(body(tv, "private func tryAgain(_ scope: AlbumScope) -> some View")))
    assert "let failure = library.failures[scope] ?? retried[scope]" in _flat(tv)
    #? an album's page too: gone, not to be had just now, deadwax out of reach - where nothing is asked, so nothing fails -
    #? or on its way
    missing = _flat(body(tv_code()["TVAlbumPage.swift"], "private var missing: some View"))
    assert "if model.gone { Text(ErrorWords.albumGone)" in missing and "} else if model.album == nil { ProgressView()" in missing
    assert "} else if model.album == nil, let away = DownloadWords.banner(reachability.reach, device: Platform.device) {" in missing
    assert missing.count(" tryAgain }") == 2
    assert ("guard reachability.online else { reachability.tryNow() return } Task { await model.refresh("
            in _flat(body(tv_code()["TVAlbumPage.swift"], "private var tryAgain: some View")))


def test_whose_albums_and_their_order_are_the_phones():
    """Yours | All by the phone's one rule, and its five orders in its words; the grid is every group's albums, no headers."""
    albums, phone = struct("TVAlbums"), "".join(_flat(code) for code in app_code().values())
    assert ("LibraryPages.sides(personal: server.access.hasLibrary, scope: library.scope, online: reachability.online, "
            "chosen: navigation.side)") in albums
    assert "let scope = side == .all ? side.scope : library.scope" in albums
    assert "LibraryPages.sides(personal:" in phone and "LibraryPages.side(" in phone
    assert "ForEach(AlbumSort.allCases" in struct("TVOrder") and "words: sort.label.titled" in struct("TVOrder")
    #? by each album's own id: a group's is its place in the list, and one more ahead of it would make every tile after anew
    assert "grid(drawn?.groups.flatMap(\\.albums) ?? [])" in albums and "ForEach(albums) { (album: IndexAlbum) in" in albums
    assert "LazyVGrid(" in albums and "DrawnGroup" not in albums
    assert "navigation.open(.album(AlbumRoute(album)))" in albums


def test_an_albums_page_plays_in_the_press():
    """The answers are the phone's (AlbumModel), with no downloads to read; a press plays what the page holds, nothing asked
    first - the album from the song pressed, Play from its first, Shuffle all of it."""
    page = struct("TVAlbumPage")
    assert "AlbumModel(route: route)" in page and page.count("downloads: nil") == 2
    assert ("private func play(at index: Int?) { guard let album = model.album, !songs.isEmpty else { return } "
            "player.play(songs: songs, album: album, at: index, shuffle: index == nil) }") in page
    assert "{ play(at: 0) }" in page and "{ play(at: nil) }" in page and "play: play(at:)" in page
    assert "Button { play(index) } label:" in struct("TVAlbumSongs")
    #? the album's levels asked for as it shows and let go as it leaves, as the phone's page has it
    assert "player.albumShown(album)" in page and ".onDisappear { player.albumLeft(id: route.id) }" in page
    model = _flat(app_code()["Models/AlbumModel.swift"])
    assert "private func keepsKept(_ downloads: DownloadModel?) -> Bool { guard let downloads, let album," in model
    assert model.count("downloads: DownloadModel?") == 4 and "downloads: DownloadModel," not in model and model.count("downloads?.") == 2


def test_settings_loses_nothing_t0_had():
    settings = struct("TVSettings")
    for held in ("lines.name", "server.address?.description", "server.changeAddress()", "server.signOut()", "row.problem", "TVDebugLine()"):
        assert held in settings, held
    #? Sign Out only where somebody is signed in, as the phone's Settings has it
    assert settings.index("if lines.account { TVSettingsButton(words: row.label.titled, red: true)") > 0


# --------------------------------------------------------------------------------------------------------- the drawings

def _drawn() -> dict[str, dict[str, str]]:
    """tv.css's rules: each selector's properties, `.dw.tv` left off."""
    text = re.sub(r"/\*.*?\*/", "", (IOS / "design" / "tv.css").read_text(encoding="utf-8"), flags=re.S)
    rules: dict[str, dict[str, str]] = {}
    for selectors, inside in re.findall(r"([^{}]+)\{([^{}]*)\}", text):
        properties = dict(part.split(":", 1) for part in inside.split(";") if ":" in part)
        for selector in selectors.split(","):
            assert selector.strip().startswith(".dw.tv"), selector
            rules.setdefault(selector.strip().removeprefix(".dw.tv").strip(), {}).update(
                {name.strip(): value.strip() for name, value in properties.items()})
    return rules


def _points(value: str) -> list[float]:
    """A property's lengths, in order: "0 80px 16px" is 0, 80, 16 - a colour's numbers left out."""
    value = re.sub(r"rgba?\([^)]*\)", "", value)
    return [float(length or 0) for length in re.findall(r"(?<![\w.#-])(?:(-?\d+(?:\.\d+)?)px|0)(?![\w.])", value)]


#? sizes no rule of the drawings has, each said where it is written
UNDRAWN = {"across", "choices", "pageTop", "foot", "hero", "heroWords", "column", "columnWidth", "playAbove", "playBelow"}


def test_every_size_is_the_drawings():
    look = (IOS / "TV" / "TVLook.swift").read_text(encoding="utf-8")
    drawn, held, bare_sizes = _drawn(), 0, set()
    for line in look.splitlines():
        size = re.match(r"\s+(?:static let (\w+)(?:: CGFloat)?|case (\w+)) = (\d+)\b", line)
        if not size:
            continue
        named = re.search(r"// tv: (.+?) ([a-z-]+)(?: (\d))?$", line)
        if not named:
            bare_sizes.add(size[1] or size[2])
            continue
        selector, name, which = named.groups()
        lengths = _points(drawn[selector][name])
        assert which or len(lengths) == 1, f"{line.strip()}: which of {lengths}?"
        assert lengths[int(which or 1) - 1] == float(size[3]), f"{line.strip()}: {drawn[selector][name]}"
        held += 1
    assert bare_sizes == UNDRAWN and held >= 45, (bare_sizes ^ UNDRAWN, held)
    #? the one colour of its own
    edge = re.search(r"coverEdge = Color\(\.sRGB, red: (\d+) / 255, green: (\d+) / 255, blue: (\d+) / 255\)", look)
    assert "#%02x%02x%02x" % tuple(map(int, edge.groups())) == drawn[".cover"]["border-color"]


def test_no_words_are_under_23_points():
    """Read from a sofa (the drawings' own floor). tvOS's caption is 25 and its caption2, 23, the smallest it has."""
    sizes = re.findall(r"^\s+case \w+ = (\d+)", body(tv_code()["TVLook.swift"], "enum TVType"), re.M)
    assert len(sizes) == 6 and min(map(int, sizes)) == 23
    fonts = re.findall(r"\.font\(([^\n]*)\)", "".join(tv_code().values()))
    assert fonts and all(font.startswith(("TVType.", "Typeface.symbol(")) for font in fonts), fonts


def test_nothing_of_the_systems_focus_is_drawn():
    """No tilt, no lift and no card (App Design, 25 Dec): in the frame's pages every button is in the TV's own style."""
    for name, code in tv_code().items():
        if name in ("TVSignIn.swift", "TVScreen.swift"):
            continue
        for used in re.split(r"\bButton\b(?=[ (])", _flat(code))[1:]:
            words = used.startswith("(PlayerWords.playPause(playing: player.isPlaying))")  # T0's column, beside a sign-in
            assert words or ".buttonStyle(TVPlainStyle())" in used, (name, used[:80])
        assert not re.search(r"\.card\b|\.borderedProminent\b|hoverEffect|\bMenu\b", code), name
    assert ".focusEffectDisabled()" in body(tv_code()["TVLook.swift"], "func tvPage() -> some View")


def test_the_tv_says_its_words_from_core():
    """Every word its screens show is Core's - whose tests hold it to the TV (AppleTVTests) - but the punctuation between
    two of them and the names of keys and glyphs: no sentence of its own is written in ios/TV."""
    said = []
    for path in sorted((IOS / "TV").glob("*.swift")):
        for literal in re.findall(r'"((?:[^"\\]|\\.)*)"', "\n".join(line.split("//", 1)[0] for line in
                                                                   path.read_text(encoding="utf-8").splitlines())):
            if re.search(r"[A-Za-z]{2}", re.sub(r"\\\([^)]*\)|\\u\{[0-9A-Fa-f]+\}", "", literal)):
                said.append((path.name, literal))
    assert said == [("TVAlbumPage.swift", "play.fill"), ("TVPlaying.swift", "pause.fill"), ("TVPlaying.swift", "play.fill"), ("TVSettings.swift", "CFBundleShortVersionString"),
                    ("TVSettings.swift", "CFBundleVersion")]
    #? a button's words in Title Case, as the phone's are
    for name, code in tv_code().items():
        for words in re.findall(r"Button\(((?:[^(){}]|\([^()]*\))*)\) \{", code):
            assert ".titled" in words or "PlayerWords.playPause" in words or words == "action: press", (name, words)
        for words in re.findall(r"\bTV(?:Word|Button|SettingsButton)\(words: ([^,()]*(?:\([^()]*\))?[^,()]*)[,)]", code):
            assert re.search(r"\.titled$|^PlayerWords\.playPause\(|^one\.title$|^words$", words), (name, words)


def test_githubs_runner_builds_the_tv_unsigned():
    """ios.yml's macos job builds DeadwaxTV for the device beside the others, with signing off and no Simulator, and then looks
    at the app it made - by the names check_project's catalog gives its pictures."""
    text = (REPO / ".github" / "workflows" / "ios.yml").read_text(encoding="utf-8")
    macos = text.split("runs-on: macos-latest", 1)[1]
    build = macos.split("- name: The Apple TV app, an unsigned device build", 1)[1].split("- name:", 1)[0]
    for wanted in ("-project ios/Deadwax.xcodeproj -scheme DeadwaxTV -configuration Release", "'generic/platform=tvOS'",
                   "CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build"):
        assert wanted in build, wanted
    assert "imulator" not in build and "xcodebuild -download" not in text
    made = macos.split("- name: What the Apple TV build made", 1)[1]
    assert "steps.build-tv.outcome == 'success'" in made and "id: build-tv" in build
    for wanted in ('UIDeviceFamily.0 raw "$plist")" = 3', 'MinimumOSVersion raw "$plist")" = 17.0', "= Icon\n", "= Shelf\n", "= ShelfWide\n"):
        assert wanted in made, wanted
