"""
The Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): what the App's sources must hold for its target,
read as Swift reads them (tests/test_ios_no_web_app.py's reading: comments and string literals blanked).

  - The saved play queue is one for each person, which each device picks up and replaces: a ResumeController, and the routes it
    asks through, are made in one place, past Core's Resume.follows(on:), true for the TV too since T2 - and nothing else in
    the App names the queue's routes.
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

def test_resume_is_made_in_one_place_past_the_rule_of_which_devices_have_it():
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
    assert " ".join(rule.split()).endswith("switch device { case .iPhone, .mac, .tv: return true } }")


def test_the_saved_queue_is_never_taken_from_under_a_press_or_a_person():
    """The review of T2's slice D: each a way for the one queue a person has to be lost, or swapped as they press."""
    player = app_code()["Models/PlayerModel.swift"]
    #? opened out of reach: asked again as deadwax comes back, there alone (Resume.asksAgain; ResumeControllerTests runs it)
    assert _flat(player).count("resuming?.reached()") == 1
    assert ("if Resume.asksAgain(on: Platform.device), reachability?.online == true { self?.resuming?.reached() } }"
            in _flat(player))
    #? a Play still asking for deadwax is for the song shown (askFirst: the Apple TV's alone)
    assert "-> UpNextQueue? { guard asking == nil, !recordPlaysOn() else { return nil } guard let controller = ensureController()" in _flat(player)
    #? the meter's waiting presses were for the queue before
    assert ".onChange(of: player.queue.upNext?.id) { move = TVMove() }" in struct("TVNowPlaying")
    #? Change Address, from the app itself, then a sign-in as someone else: the person before is always known, and let go
    server = _flat(app_code()["Models/ServerModel.swift"])
    assert "before: nil" not in server and server.count("accept(answer, before: me?.user)") == 3
    assert "func use(_ new: ServerAddress)" in server and server.count("me = nil") == 2, "a sign-out, and another address"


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
SHELF = "DeadwaxKit/Sources/DeadwaxCore/Shelf"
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

    for folder in ("App", "Config", "TV", "TVShelf", "Deadwax.xcodeproj"):
        shutil.copytree(IOS / folder, tmp_path / folder, copy_function=copied, ignore=shutil.ignore_patterns(
            "Local.xcconfig", "device", "xcuserdata", ".DS_Store", "Mac", "Root", "Icon", "Turntable"))
    (tmp_path / "DeadwaxKit" / "Sources" / "DeadwaxCore").mkdir(parents=True)
    shutil.copy(IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "Resume.swift", tmp_path / "DeadwaxKit" / "Sources" / "DeadwaxCore")
    shutil.copytree(IOS / SHELF, tmp_path / SHELF)
    shutil.copy(IOS / "DeadwaxKit" / "Package.swift", tmp_path / "DeadwaxKit")
    monkeypatch.setattr(project, "IOS", tmp_path)
    monkeypatch.setattr(project, "PROJECT", tmp_path / "Deadwax.xcodeproj")

    def problems() -> list:
        found: list = []
        ids = project.check_pbxproj(found)
        project.check_schemes(found, {"Deadwax": ids["target_id"], "DeadwaxTV": ids["tv_id"]})
        project.check_tv_files(found, ids["tv_files"])
        project.check_tv_files(found, ids["shelf_files"], "DeadwaxTVShelf")
        project.check_xcconfigs(found)
        project.check_tv_plist(found)
        project.check_shelf_files(found)
        project.check_no_storyboards(found)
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
    assert not [name for name in files if name.startswith(("App/Mac/", "App/Phone/", "App/Root/", "TVShelf/"))]
    #? (T8) and its Top Shelf's extension: its own folder, Core's Shelf, the privacy manifest - no page, no model, no session
    assert {path.relative_to(root).as_posix() for path in ids["shelf_files"]} == {
        "TVShelf/ContentProvider.swift", f"{SHELF}/TopShelf.swift", "App/PrivacyInfo.xcprivacy"}


def _edit(name: str, old: str, new: str, count: int = 1):
    def change(root: Path) -> None:
        text = (root / name).read_text(encoding="utf-8")
        assert text.count(old) >= 1, (name, old)
        (root / name).write_text(text.replace(old, new, count), encoding="utf-8")
    return change


def _plist(_name="Config/Info-TV.plist", **changes):
    def change(root: Path) -> None:
        path = root / _name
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
_PUT = "				DA0000000000000000000040 /* DeadwaxTVShelf.appex in Embed Foundation Extensions */,\n"
_WAITS = "				DA0000000000000000000042 /* PBXTargetDependency */,\n"
_GROUPS = "com.apple.security.application-groups"


def _by_hand(phase: str, kind: str, line: str):
    start = (f"DA00000000000000000000{phase} /* {kind} */ = {{\n			isa = PBX{kind}BuildPhase;\n			buildActionMask = 2147483647;\n"
             "			files = (\n")
    return _edit(PBXPROJ, start, start + line)


_SHELF_PLIST, _ENTITLED = "Config/Info-TVShelf.plist", "Config/TV.entitlements"


@pytest.mark.parametrize("change, words", [
    #? the targets, by name
    (_edit(PBXPROJ, "			name = DeadwaxTV;", "			name = DeadwaxTop;"), "the targets are ['Deadwax', 'DeadwaxTop', 'DeadwaxTVShelf'], not"),
    (_edit(PBXPROJ, "				DA0000000000000000000020 /* DeadwaxTV */,\n				DA0000000000000000000038", "				DA0000000000000000000038"),
     "the targets are ['Deadwax', 'DeadwaxTVShelf'], not"),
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
     "the project's exception sets are [('App', 'Deadwax'), ('App', 'DeadwaxTVShelf')], not App's for DeadwaxTV and "
     "DeadwaxTVShelf alone"),
    (_edit(PBXPROJ, "			isa = PBXFileSystemSynchronizedRootGroup;\n			path = TV;",
           "			isa = PBXFileSystemSynchronizedRootGroup;\n			exceptions = (\n				DA000000000000000000002E "
           + _SET + ",\n			);\n			path = TV;"),
     "the project's exception sets are [('App', 'DeadwaxTV'), ('App', 'DeadwaxTVShelf'), ('TV', 'DeadwaxTV')], not"),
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
    (_write("TV/PrivacyInfo.xcprivacy", ""), "PrivacyInfo.xcprivacy twice in DeadwaxTV (TV/PrivacyInfo.xcprivacy and App/PrivacyInfo.xcprivacy)"),
    #? (T8) the Top Shelf's extension: another kind of extension (tvOS 27.2 is said to end one at once), one more link or folder
    (_edit(PBXPROJ, '"com.apple.product-type.app-extension"', '"com.apple.product-type.tv-app-extension"'),
     "target DeadwaxTVShelf is a com.apple.product-type.tv-app-extension, not a com.apple.product-type.app-extension"),
    (_edit(PBXPROJ, "			packageProductDependencies = (\n			);\n			productName = DeadwaxTVShelf;",
           "			packageProductDependencies = (\n				DA0000000000000000000016 /* DeadwaxCore */,\n			);\n			productName = DeadwaxTVShelf;"),
     "the DeadwaxTVShelf target links ['DeadwaxCore'], not []"),
    (_edit(PBXPROJ, "				DA000000000000000000003C /* Shelf */,\n			);\n			name = DeadwaxTVShelf;",
           "				DA000000000000000000003C /* Shelf */,\n				DA0000000000000000000030 /* Models */,\n			);\n			name = DeadwaxTVShelf;"),
     "the DeadwaxTVShelf target's synchronized folders are"),
    (_edit(PBXPROJ, "				PrivacyInfo.xcprivacy,\n			);\n			target = DA0000000000000000000038",
           "				PrivacyInfo.xcprivacy,\n				SessionStore.swift,\n			);\n			target = DA0000000000000000000038"),
     "the DeadwaxTVShelf target's files of App/ aren't SHELF_FILES: it has ['SessionStore.swift'] more"),
    #? put in the TV's app once, in its PlugIns, and built before it - and in the iPhone's app never
    (_edit(PBXPROJ, _PUT, ""), "DeadwaxTV's copy phase doesn't hold DeadwaxTVShelf's product once and nothing else"),
    (_edit(PBXPROJ, _PUT, _PUT + _PUT), "DeadwaxTV's copy phase doesn't hold DeadwaxTVShelf's product once and nothing else"),
    (_edit(PBXPROJ, "dstSubfolderSpec = 13;", "dstSubfolderSpec = 10;"), "DeadwaxTV's copy phase isn't into PlugIns"),
    (_edit(PBXPROJ, _WAITS, ""), "the DeadwaxTV target waits for []"),
    (_edit(PBXPROJ, "remoteGlobalIDString = DA0000000000000000000038;", "remoteGlobalIDString = DA000000000000000000000B;"),
     "the DeadwaxTV target waits for ['DeadwaxTVShelf']"),
    (_edit(PBXPROJ, "			dependencies = (\n			);", "			dependencies = (\n" + _WAITS + "			);"), "the Deadwax target waits for ['DeadwaxTVShelf']"),
    (_edit(PBXPROJ, "				DA000000000000000000000E /* Resources */,\n",
           "				DA000000000000000000000E /* Resources */,\n				DA000000000000000000003F /* Embed Foundation Extensions */,\n"),
     "the Deadwax target's build phases are"),
    #? (the review) nor put in a phase by hand, a file or a product, in the extension or the iPhone's app
    (_by_hand("39", "Sources", _PUT), "the DeadwaxTVShelf target's phases hold more than the package's products it links"),
    (_by_hand("3A", "Frameworks", "				DA0000000000000000000018 /* DeadwaxCore in Frameworks */,\n"),
     "the DeadwaxTVShelf target's phases hold more than the package's products it links"),
    (_by_hand("0E", "Resources", _PUT), "the Deadwax target's phases hold more than the package's products it links"),
    #? its settings and its Info.plist, line for line and key for key
    (_edit(PBXPROJ, "			baseConfigurationReference = DA0000000000000000000034 /* TVShelf.xcconfig */;\n", ""),
     "the DeadwaxTVShelf target's Debug configuration is based on None, not TVShelf.xcconfig"),
    (_edit("Config/TVShelf.xcconfig", "deadwax.TopShelf", "deadwax.Other"), "TVShelf.xcconfig: PRODUCT_BUNDLE_IDENTIFIER = net.lizardlounge.deadwax.Other where"),
    (_edit("Config/TVShelf.xcconfig", "SKIP_INSTALL = YES\n", ""), "TVShelf.xcconfig: no ASSETCATALOG_COMPILER_APPICON_NAME = "),
    (_plist(_SHELF_PLIST, NSAppTransportSecurity={"NSAllowsArbitraryLoads": True}), "Info-TVShelf.plist: NSAppTransportSecurity isn't one it may have"),
    (_plist(_SHELF_PLIST, NSExtension={}), "Info-TVShelf.plist: NSExtension is {}, not"),
    (_plist(CFBundleURLTypes=[]), "Info-TV.plist: CFBundleURLTypes is [], not"),
    #? the one entitlements file: the one group and nothing else, named by the TV's two alone
    (_plist(_ENTITLED, **{_GROUPS: ["group.net.lizardlounge.deadwax", "group.other"]}), f"Config/TV.entitlements: {_GROUPS} is"),
    (_plist(_ENTITLED, **{"keychain-access-groups": ["x"]}), "Config/TV.entitlements: keychain-access-groups isn't one it may have"),
    (lambda root: (root / _ENTITLED).unlink(), "Config/TV.entitlements is missing or doesn't parse"),
    (lambda root: shutil.copy(root / _ENTITLED, root / "App" / "Deadwax.entitlements"), "App/Deadwax.entitlements: no .entitlements anywhere under ios/"),
    (_edit("Config/Base.xcconfig", "CODE_SIGN_STYLE = Automatic\n", "CODE_SIGN_STYLE = Automatic\nCODE_SIGN_ENTITLEMENTS = Config/TV.entitlements\n"),
     "Base.xcconfig names an entitlements file"),
    (_edit("Config/Release.xcconfig", '#include "Base.xcconfig"\n', '#include "Base.xcconfig"\nCODE_SIGN_ENTITLEMENTS[sdk=appletvos*] = Config/TV.entitlements\n'),
     "Release.xcconfig names an entitlements file"),
    (_edit(PBXPROJ, "TVShelf.xcconfig */;\n			buildSettings = {\n", "TVShelf.xcconfig */;\n			buildSettings = {\n				CODE_SIGN_ENTITLEMENTS = x;\n"),
     "an entitlements file is named in the .pbxproj"),
    #? iOS asked for and not tvOS, in the extension's own code; and a second privacy manifest in it
    (_write("TVShelf/New.swift", "func f() { if #available(iOS 18.0, *) { } }\n"), "TVShelf/New.swift:1 asks for (iOS 18.0, *)"),
    (_write("TVShelf/PrivacyInfo.xcprivacy", ""), "PrivacyInfo.xcprivacy twice in DeadwaxTVShelf ("),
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
    assert [objects[held["target"]]["name"] for held in ours] == ["DeadwaxTV", "DeadwaxTVShelf"]
    #? (T8) no extension in it, nothing it waits for, no entitlements asked by any file its build reads
    assert app["dependencies"] == [] and [objects[phase]["isa"] for phase in app["buildPhases"]] == [
        "PBXSourcesBuildPhase", "PBXFrameworksBuildPhase", "PBXResourcesBuildPhase"]
    for name in ("Base", "Debug", "Release"):
        assert not [key for key in project.xcconfig(f"{name}.xcconfig") if "ENTITLEMENTS" in key]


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
    assert sorted(tv) == ["TVAlbumPage.swift", "TVAlbums.swift", "TVApp.swift", "TVArtistPage.swift", "TVArtists.swift",
                          "TVChoices.swift", "TVFrame.swift", "TVHome.swift", "TVInfo.swift", "TVKeeper.swift", "TVLetters.swift", "TVLook.swift", "TVLyrics.swift", "TVNavigation.swift",
                          "TVNewPlaylistPage.swift", "TVNowPlaying.swift",
                          "TVPlatform.swift", "TVPlaying.swift", "TVPlaylistPage.swift", "TVPlaylistPick.swift", "TVPlaylists.swift", "TVQueue.swift", "TVScreen.swift",
                          "TVSearch.swift", "TVSearchModel.swift", "TVSettings.swift", "TVSignIn.swift", "TVTopShelf.swift"]
    everything = "".join(tv.values())
    #? no switch by platform: the target is the switch
    assert not re.search(r"^\s*#(?:if|elseif)\b", everything, re.M)
    #? the engine is the phone's as it is: nothing here makes one, changes it or plays by it but PlayerModel
    assert not re.search(r"\bPlaybackEngine\b|\bAVAudioEngine\b|\bAVPlayer\b", everything)
    #? nothing of the saved queue's own (PlayerModel has it whole), and none of the models the TV leaves out yet. No New mark is
    #? cleared (LibraryModel.opened, a write): the TV draws none, and whoever is in the room browses it
    for left_out in ("Resume", "DownloadModel(", "EQModel(", " SearchModel(", "RequestsModel(",
                     "DeckController("):
        assert left_out not in everything, left_out
    #? all else is asked by the phone's models: only Info reads a song's own answer itself, as the phone's page of it does
    assert re.findall(r"\bRoutes\b[\w.]*", everything) == ["Routes.song"]
    assert re.findall(r"[\w.]+\bopened\(", everything) == ["history.opened(", "lyrics.opened("]
    #? the port of DeadwaxApp's start: each of these once
    start = body(tv["TVApp.swift"], "init()")
    for line in ("FLACCut.sweep()", "transport.listen {", "CoverCache.shared.reach(online:", "reachability.start()",
                 "player.connect(downloads: nil, plays: keeper, reachability: reachability)", "history.downloads = keeper",
                 "player.history = history", "server.whenPersonChanges {", "player.reset()", "navigation.reset()",
                 "lyrics.reset()", "LyricsModel(server: server, player: player, downloads: nil, reachability: reachability)",
                 "lyrics.showing = true", "library.reset()", "artists.reset()", "playlists.reset()", "search.reset()",
                 "TVSearchModel(server: server, library: library, reachability: reachability)", "pins.reset()", "home.reset()", "history.reset()"):
        assert start.count(line) == 1, line
    #? the pins are read and drawn, never changed: a TV has no control for one
    assert set(re.findall(r"\bpins\.(\w+)", everything)) == {"pins", "ask", "reset"}
    #? of a playlist: the list is asked for and read, a page's answer kept for the page and let go (a long press's), songs added by the
    #? phone's picker's own model (T7), whose write out is read here, and one made with none (New Playlist's page) - and of a page's model nothing of its Edit, its Delete or its picture
    assert set(re.findall(r"(?<![.\w])playlists\.(\w+)", everything)) == {"list", "failure", "ask", "reset", "kept", "keep", "forget",
                                                                          "generation", "writes", "lastChange", "create"}
    assert set(re.findall(r"\bplaylists\.writes\.(\w+)", everything)) == {"adding", "busy"}
    assert set(re.findall(r"\bmodel\.(\w+)", tv["TVPlaylistPage.swift"])) == {
        "answer", "changedHere", "failure", "gone", "hidden", "load", "name", "online", "playlist", "songs"}


def test_what_is_played_is_kept_and_sent_by_the_phones_own_rules():
    """Play history on the TV (App Design's ruling 8, 25 Dec): TVKeeper is Core's KeptSender (KeptSenderTests) over the phone's
    database in the person's folder, asked for the least the two models use - and held, since they know it weakly."""
    keeper = _flat(tv_code()["TVKeeper.swift"])
    kept = _flat(body(app_code()["Models/PlaysKept.swift"], "protocol PlaysKept: AnyObject"))
    asks = ["keepStart", "countStart", "keptStarts", "keepPlay", "keptHistoryPage", "keepHistoryPage"]
    assert re.findall(r"func (\w+)\(", kept) == asks and re.findall(r"var (\w+)", kept) == ["isOpen"]
    used = set(re.findall(r"\bdownloads\??\.(\w+)", app_code()["Models/HistoryModel.swift"]))
    assert used | {"keepPlay"} == {*asks, "isOpen"}, "nothing asked for that neither uses"
    assert "sender = KeptSender(world: KeptSendWorld(" in keeper and "func keepStart(_ played: Played) { sender.keep(played, owner: signedIn) }" in keeper
    #? sent only as whoever's store is open, only while it can be, and again at each moment that could change that
    assert ("guard reachability.online, server.launch == .ready, server.signInOver == nil, let client = server.client, "
            "let owner = signedIn else { return nil }") in keeper
    for moment in ("reachability.whenChanged { [weak self] in self?.send() }", "UIApplication.didBecomeActiveNotification",
                   "_ = server.launch _ = server.me _ = server.signInOver _ = server.client"):
        assert moment in keeper, moment
    assert "self.store = nil sender.storeClosed()" in keeper
    assert "@State private var keeper: TVKeeper" in _flat(tv_code()["TVApp.swift"])
    #? in Caches, the only place an app may write on an Apple TV (DownloadStore's own folder, by Platform)
    assert "for: Platform.keptFiles" in app_code()["Downloads/DownloadStore.swift"]


def test_the_phones_and_the_macs_plays_are_kept_and_sent_as_they_were():
    """The seam the TV needed changes nothing there: DownloadModel is what both models are given, and does what it did."""
    app = app_code()
    assert "extension DownloadModel: PlaysKept {}" in app["Models/PlaysKept.swift"]
    assert "".join(app.values()).count(": PlaysKept") == 1
    start = _flat(app["DeadwaxApp.swift"])
    assert "player.connect(downloads: downloads, reachability: reachability)" in start and "PlaysKept" not in start
    assert "history.downloads = downloads player.history = history" in start
    player = _flat(app["Models/PlayerModel.swift"])
    assert ("let plays = plays ?? downloads reporter.keep = { [weak plays] songID, timeMs in "
            "plays?.keepPlay(songID: songID, timeMs: timeMs) }") in player
    downloads = _flat(app["Downloads/DownloadModel.swift"])
    for does in ("func keepStart(_ played: Played) { sender.keep(played, owner: signedIn) }",
                 "func countStart(songID: String, at: Int64) { sender.counted(songID: songID, at: at) }",
                 "(try? store.database.keepPlay(songID: songID, timeMs: timeMs)) != nil",
                 "line: { [weak self] in self?.sendLine() }", "openStore: { [weak self] in self?.keptStore() }"):
        assert does in downloads, does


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
    assert everything.count(".modifier(TVPlayPause())") == 1
    assert "if server.launch == .ready { TVPlaying() } } .tvPage()" in struct("TVScreen")
    page = _flat(body(tv_code()["TVLook.swift"], "func tvPage() -> some View"))
    assert page.endswith(".modifier(TVPlayPause()) }")
    frame = struct("TVFrame")
    assert everything.count(".tvPage()") == 3 and frame.count(".tvPage()") == 2
    assert "} .tvPage() .navigationDestination(for: AppRoute.self) { (route: AppRoute) in page(route).tvPage().id(route) }" in frame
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
    #? (T8) and, on the TV, the Top Shelf's last ask - (SP-3) with a press of Play there that hasn't started its album let go first
    assert left == ["player.movedToBackground()"]
    assert _phase(tv, "background", "default:") == ["navigation.fromShelf = nil"] + left + ["shelf.left()"]
    assert "libraryShown" not in "".join(tv_code().values())


def test_back_goes_to_the_bar_and_from_the_bar_leaves_the_app():
    """The remote's Back (App Design, 25 Dec): a page goes, by the system; in a tab it goes to the bar, on the tab that is on;
    from the bar nothing here takes it, so tvOS does. In the order's choices it closes them, and with Now Playing gone quiet it
    brings the screen back."""
    everything = "".join(tv_code().values())
    assert everything.count("onExitCommand") == 5 and struct("TVNowPlaying").count("onExitCommand") == 1
    assert ".onExitCommand { opened.back() }" in struct("TVChoicesPanel")
    assert ".onExitCommand(perform: no)" in struct("TVSignOutAsk")
    frame = struct("TVFrame")
    assert ("TVBar(stop: $bar) tab .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading) "
            ".onExitCommand { if navigation.ordering { navigation.ordering = false } else { bar = .tab(navigation.tab) } } } "
            ".onChange(of: bar) { _, now in guard now != nil else { return } navigation.ordering = false navigation.signingOut = false home.held = nil navigation.heldPlaylists = nil } "
            ".tvPage()") in frame, \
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


def test_each_part_of_a_tab_leads_the_remote_by_itself():
    """No section round a whole tab: what tvOS makes of one inside another isn't said, and Artists' line has a narrow one so
    that a press down from the bar goes past it."""
    assert "focusSection" not in struct("TVFrame")
    for name in ("TVGrid", "TVLetteredGrid", "TVSaid", "TVSettings", "TVArtists", "TVAlbums", "TVPlaylists", "TVSearch", "TVFoundColumn"):
        assert ".focusSection()" in struct(name), name


def test_a_tab_is_chosen_by_select():
    """Not by the remote passing over it: a press up from a grid lands on whichever is nearest."""
    bar = struct("TVBar")
    assert "Button { navigation.tab = tab } label:" in bar
    assert "".join(tv_code().values()).count("navigation.tab = ") == 1
    #? the bar has the tabs there are, and the frame a page for each
    navigation = tv_code()["TVNavigation.swift"]
    tabs = re.findall(r"^    case (\w+)$", body(navigation, "enum AppTab: Hashable, CaseIterable"), re.M)
    assert tabs == ["home", "albums", "artists", "playlists", "search", "settings"] and "ForEach(AppTab.allCases" in bar
    assert ("case .home: TVHome() case .albums: TVAlbums() case .artists: TVArtists() case .playlists: TVPlaylists() "
            "case .search: TVSearch() case .settings: TVSettings()") in struct("TVFrame")
    #? and the app opens on Home, as does whoever signs in next
    assert "var tab: AppTab = .home" in navigation and "tab = .home" in _flat(body(navigation, "func reset()"))


def test_every_page_has_something_for_the_remote_to_be_on():
    """A page opened over the tabs with nothing to focus is one whose Back the system may take for leaving the app. So what
    isn't ready is dimmed and does nothing, and is never disabled."""
    button = struct("TVButton")
    assert "Button { if ready { press() } } label:" in button and ".disabled(" not in button
    page, artist = struct("TVAlbumPage"), struct("TVArtistPage")
    for songs in (page, struct("TVPlaylistPage")):
        assert songs.count("ready: !songs.isEmpty") == 2 and ".disabled(" not in songs
    assert artist.count("ready: model.asks.playable") == 2 and ".disabled(" not in artist
    playing = struct("TVNowPlaying")
    assert "quiet.pressed() if ready { press() } } label:" in playing
    assert playing.count(".disabled(") == playing.count(".disabled(quiet.on)") == 1, "under quiet, which is a stop itself"
    #? the places anything is: the grid and Yours | All behind the order's choices, whose own word stays; and a whole page behind a
    #? long press's, which have a stop from then on, and none until then
    albums = struct("TVAlbums")
    assert "".join(tv_code().values()).count(".disabled(") - "".join(tv_code()["TVSignIn.swift"]).count(".disabled(") == 5
    assert ".disabled(opened?.takes == true && opened?.closing == false)" in struct("TVHolds")
    assert ".disabled(!opened.takes)" in struct("TVChoicesPanel")
    #? the app left with them open closes them, as Home and Playlists let their rows change while it is away
    assert ".onChange(of: scenePhase) { _, phase in if phase == .background { menu.opened?.close() } }" in struct("TVHolds")
    assert albums.count(".disabled(navigation.ordering)") == 2
    #? a route the TV has no page for is one of the shared models' own, and nothing here opens one
    assert "case .mbArtist, .group: EmptyView()" in struct("TVFrame")
    assert set(re.findall(r"navigation\.open\(\.(\w+)", "".join(tv_code().values()))) == {"album", "artist", "playlist", "newPlaylist", "playing"}


def test_the_song_playing_is_at_the_bars_end_and_opens_its_page():
    bar = struct("TVBar")
    assert "Button { navigation.open(.playing) } label:" in bar and ".focused(stop, equals: .playing)" in bar
    assert "case .playing: TVNowPlaying()" in struct("TVFrame")
    #? beside a sign-in come over the app it is T0's column: one move right is Play or Pause, its section the screen's height
    assert ("HStack(alignment: .top, spacing: 0) { gate .frame(maxWidth: .infinity, maxHeight: .infinity) .focusSection() "
            "if server.launch == .ready { TVPlaying() } } .tvPage()") in struct("TVScreen")
    assert struct("TVPlaying").endswith(
        ".frame(width: TVMeasure.side, alignment: .leading) .frame(maxHeight: .infinity, alignment: .top) .focusSection() } } }")


def test_a_play_that_failed_says_so_and_why():
    #? on the bar, on its page and on an album's, an artist's and a playlist's, which have no bar; with no song - an engine that can't be made keeps no
    #? queue - it is still said
    #? a notice first: it goes in five seconds, and a failure stands until something plays
    said = "player.notice ?? player.errorLine"
    everything = "".join(_flat(code) for code in tv_code().values())
    assert everything.count(said) == 2
    for name in ("TVBar", "TVPlaying"):
        view = struct(name)
        assert said in view and "if track != nil || said != nil {" in view, name
        assert "PlayerWords.secondLine(error: said, artist:" in view, name
    assert 'title: track?.title ?? said ?? ""' in struct("TVBar")
    for name in ("TVNowPlaying", "TVAlbumPage", "TVPlaylistPage", "TVArtistPage"):
        assert struct(name).count("TVPlayerSays()") == 1, name
    #? in amber only what failed (App Design, 26 Dec): that a song was added is no failure, and is in the page's quiet colour
    says = struct("TVPlayerSays")
    assert ("if let notice = player.notice { Text(notice) .foregroundStyle(DWPalette.t2) } else if let failed = player.errorLine "
            "{ Text(failed) .foregroundStyle(DWPalette.amberText) }") in says
    assert everything.count("DWPalette.amberText") == 1
    #? an artist's page scrolls under it: at the screen's foot, on the page's own ground, and there only with something to say
    artist = struct("TVArtistPage")
    assert ".overlay(alignment: .bottom) { says }" in artist
    assert ".contentMargins(.bottom, saying ? TVLook.foot + TVLook.line : TVLook.foot, for: .scrollContent)" in artist
    assert "private var saying: Bool { player.errorLine != nil || player.notice != nil }" in artist
    assert ("private var says: some View { if saying { TVPlayerSays() .font(TVType.text(.line)) "
            ".lineLimit(1) .padding(.horizontal, TVLook.side) .frame(maxWidth: .infinity, minHeight: TVLook.line, alignment: .leading) "
            ".padding(.bottom, TVLook.foot) .background(DWPalette.bg) } }") in artist
    #? and the engine's own words are beside Settings' Sound Out, where the phone's are on Debug
    assert "failure: player.lastFailure)" in struct("TVSettingsSays") and everything.count("player.lastFailure") == 1


def test_a_play_begun_by_select_opens_now_playing_and_the_remotes_play_pause_opens_nothing():
    """App Design's ruling 1 (25 Dec): in the press, the play first; then the page, once there is a queue - an engine that
    couldn't be made keeps none, and the page pressed on says why."""
    everything = "".join(tv_code().values())
    held = struct("TVThing")
    everything = everything.replace(tv_code()["TVChoices.swift"], "")
    assert len(re.findall(r"player\.play\((?:songs|artist|playlist):", everything)) == 6
    #? each play's own - and (SP-4) one that begins none: the album playing already, Play pressed on it on the Top Shelf
    assert everything.count("navigation.played(player)") == 7
    assert struct("TVAlbumPage").count("if on { navigation.played(player) } else { play(at: 0) }") == 1
    #? and so from a long press's Play, Shuffle and Start Radio, the page once the remote is back on what was held
    assert held.count("return { navigation.played(player) }") == 2 and held.count("navigation.played(player)") == 2
    assert len(re.findall(r"player\.play\(", held)) == 2 and held.count("player.startRadio(song) return { navigation.played(player) }") == 1
    assert "func played(_ player: PlayerModel) { if player.hasQueue { open(.playing) } }" in _flat(tv_code()["TVNavigation.swift"])
    assert "open" not in struct("TVPlayPause") and "navigation" not in struct("TVNowPlaying")


def test_now_playings_keys_are_the_phones_by_the_phones_rules():
    """Each in the press, by the same calls, words and dimming as the phone's row; a key that can do nothing keeps the remote."""
    page, phone = struct("TVNowPlaying"), _flat(app_code()["Player/NowPlayingView.swift"])
    keys = [("shuffle", "shuffleLabel(player.paged?.scope), on: player.shuffle, ready: shuffles", "player.toggleShuffle()"),
            ("previous", "NowPlayingWords.previous, ready: held", "player.previous()"),
            ("play", "PlayerWords.playPause(playing: player.isPlaying), ready: held", "player.toggle()"),
            ("next", "PlayerWords.next, ready: held && player.hasSongAfter", "player.next()"),
            ("repeats", "repeatLabel(mode), on: mode != .off, ready: held", "player.setRepeat(nextRepeat(mode))")]
    assert " ".join(f"key(.{key}, {says}) {{ {does} }}" for key, says, does in keys) in page
    for _, says, does in keys:
        assert does in phone and says.split(",", 1)[0] in phone, does
    assert "let paged = player.paged != nil || player.stationHoldsShuffle" in phone
    assert "let shuffles = held && player.paged == nil && !player.stationHoldsShuffle" in page
    #? it opens on Play or Pause, and comes back from quiet on whatever the remote was on
    assert "@State private var last = TVNowStop.play" in page and ".defaultFocus($stop, last)" in page


def test_with_deadwax_out_of_reach_the_tv_stops_and_play_asks_first():
    """Ruling 9. Which device waits is Core's one rule (AppleTVTests); here, that the player asks it in its three places, and
    that with the downloads a phone gives it, connect does what it did."""
    player = _flat(app_code()["Models/PlayerModel.swift"])
    assert "".join(app_code().values()).count("OfflinePlay.waits(on: Platform.device)") == 2
    #? (28 Dec) by way of MusicDown, which gives afterEngineFailure's own answer for all but Navidrome being down
    assert ("MusicDown.after(failure, status: state.failure?.status, known: musicDown.stands(now: Monotonic.seconds()), "
            "intendsToPlay: controller.intendsToPlay, retried: retried, device: Platform.device)") in player
    assert "chosen: chosen, device: Platform.device)" in player
    assert ("func resume() { guard OfflinePlay.waits(on: Platform.device), !isPlaying, let reachability, !reachability.online, "
            "let track = current?.track, !playsHere(track) else { return playOn() } askFirst(reachability) }") in player
    #? asked once, by the probe there is; the song plays only if it answered and nothing was pressed meanwhile
    ask = _flat(body(app_code()["Models/PlayerModel.swift"], "private func askFirst(_ reachability: Reachability)"))
    assert ask.endswith("reachability.tryNow() await reachability.settled() guard let self, !Task.isCancelled else { return } "
                        "self.cancelRetry() if reachability.online { return self.playOn() } "
                        "self.errorLine = DownloadWords.stoppedNotHere(Platform.device) } }")
    assert "asking?.cancel() asking = nil askingMusic?.cancel() askingMusic = nil retrying = false" in _flat(body(app_code()["Models/PlayerModel.swift"], "private func cancelRetry()"))
    assert player.count("playOn()") == 3, "from Play alone"
    #? why it stopped goes as the song is played, though a seek since has left the engine paused; and leaving the app calls the ask
    #? off, or the answer could start the music over another app, or hours later
    assert "default: if OfflinePlay.waits(on: Platform.device) { errorLine = nil } } if refusalSaid {" in player
    assert ("func movedToBackground() { if asking != nil { cancelRetry() errorLine = DownloadWords.stoppedNotHere(Platform.device) } "
            "tick() ") in player
    assert player.count("asking = Task") == 1, "so nothing of the phone's or the Mac's is ever called off there"
    #? Next and Previous meanwhile: the Play is the song's gone to, never lost without a word
    for way in ("next", "previous"):
        code = _flat(body(app_code()["Models/PlayerModel.swift"], f"func {way}()"))
        assert code.index("let asked = asking != nil cancelRetry()") < code.index(f"controller.{way}()") < code.index("if asked { resume() }")
    assert "player.movedToBackground()" in struct("TVScreen")
    phone = _flat(app_code()["DeadwaxApp.swift"])
    assert "player.connect(downloads: downloads, reachability: reachability)" in phone


def test_the_meter_makes_one_seek_when_the_presses_stop():
    """Ruling 3: the times follow each press (Core's TVMove), the sound once - and never by a way round PlayerModel's own seek."""
    page = struct("TVNowPlaying")
    everything = "".join(tv_code().values())
    assert everything.count(".seek(to:") == 2, "the meter's, and a line of the lyrics pressed"
    assert "private func land() { if let seconds = move.landed(entry: player.current?.key) { player.seek(to: seconds) } }" in page
    assert (".task(id: Landing(presses: move.presses, held: move.held)) { guard move.target != nil, move.held == nil else { return } "
            "try? await Task.sleep(for: .seconds(TVMove.settle)) if !Task.isCancelled { land() } } .onDisappear { land() }") in page
    assert "case .left, .right: moved { $0.pressed(forward: way == .right," in page and "case .down: stop = .play" in page
    #? held: heard by the window while the meter has the remote alone, and over when it hasn't
    assert "TVArrowHold(on: stop == .meter) { move.holding($0) }" in page and "if now != .meter { move.holding(nil) }" in page
    ear = struct("TVArrowHold")
    assert "arrow(.leftArrow), arrow(.rightArrow)" in ear and "cancelsTouchesInView = false" in ear
    assert "made.allowedTouchTypes = []" in ear, "a thumb resting on the remote's touch surface is no press"
    assert "TVMeter(target: move.shown(entry: player.current?.key)," in page


def test_left_alone_now_playing_goes_quiet_and_any_press_only_brings_it_back():
    """Ruling 5: Core's ten seconds, while a song plays and never with VoiceOver on; the whole screen is then one stop whose
    press, move and Back are each the way back and nothing more. Play/Pause is the page's own, on every page."""
    page, quiet = struct("TVNowPlaying"), struct("TVQuietNow")
    assert ("private var mayQuiet: Bool { player.isPlaying && !voiceOver && menu.opened == nil && !(onLine && lyrics.face == .plain) }"
            ) in page
    assert (".task(id: Wait(presses: quiet.presses, playing: mayQuiet)) { guard mayQuiet else { return quiet.stopped() } try? await Task.sleep(for: .seconds(TVQuiet.after)) "
            "if !Task.isCancelled { quiet.waited(playing: player.isPlaying) }") in page
    #? the screen stays under it, out of the remote's reach, and comes back as it was
    assert "screen(lines) .opacity(quiet.on ? 0 : 1) .disabled(quiet.on)" in page and "still: quiet.on)" in page
    #? the remote is put on the quiet screen and back, never left for tvOS to place; and where it was isn't forgotten meanwhile
    assert "if quiet.on { TVQuietNow(said: Lyrics.quiet(lines, lit)) { quiet.pressed() }.focused($stop, equals: .quiet) }" in page
    assert ".onChange(of: quiet.on) { _, on in stop = on ? .quiet : last }" in page
    assert "guard let now, now != .quiet else { return }" in page
    assert "last = now == .again ? (lyrics.showing ? .lyrics : .history) : now quiet.pressed()" in page
    #? a song's end takes a row away: the remote comes back on Play, never on one that isn't there
    assert ".onChange(of: player.current?.key) { if quiet.on, !last.stays { last = .play } }" in page
    assert "case .row, .clear, .past, .again: false default: true" in _flat(tv_code()["TVNowPlaying.swift"])
    #? Back is heard by the page, so it is the way back even with the remote on nothing; not quiet, it is the pages' own
    assert ".onExitCommand(perform: back)" in page and "onExitCommand" not in quiet
    assert "private var back: (() -> Void)? { if quiet.on { return { quiet.pressed() } }" in page
    assert "Button { quiet.pressed() land() } label: { TVMeter(" in page, "Select on the meter is a press too"
    assert quiet.count("Button(") == 1 and "Button(action: wake)" in quiet
    assert ".onMoveCommand { _ in wake() }" in quiet
    assert "player.toggle" not in quiet and "seek" not in quiet
    #? the idle timer is left as T0 had it (ruling 6)
    assert "isIdleTimerDisabled" not in tv_code()["TVNowPlaying.swift"]


def test_the_queue_plays_a_song_pressed_and_drops_nothing():
    """Ruling 4: the song playing first, lit, then what follows, as Core draws it; History is the songs behind, the last heard
    first. A press is the phone's own jump, which drops nothing. Clear is the phone's own (App Design, 25 Dec): the songs added
    to play next, and there only while there are any."""
    pane, panes = struct("TVQueuePane"), struct("TVPanes")
    assert "let next = player.upNext" in pane and "TVQueuePane(stop: $stop, behind: $behind, pressed: pressed)" in panes
    assert "private static func waiting(_ next: UpNextView) -> [UpNextRow] { next.added + (next.list?.rows ?? []) }" in pane
    assert pane.index("face(playing, .playing)") < pane.index("ForEach(waiting, id: \\.key)")
    assert "ForEach(next.history.reversed()" in pane and "playing: place == .playing)" in pane
    assert set(re.findall(r"\bplayer\.(\w+)", pane)) == {"upNext", "jump", "queue", "normalization", "rollBack", "song"}
    assert "if !behind, !player.upNext.added.isEmpty { TVWord(words: UpNextWords.clear.titled) { pressed() player.clearPlayingNext()" in panes
    assert set(re.findall(r"\bplayer\.(\w+)", panes)) == {"upNext", "clearPlayingNext"}
    assert "if player.jump(to: row.key) { played(list) }" in pane and "func played(_ list: ScrollViewProxy) { behind = false" in pane
    #? the remote goes to it once it is drawn, asked again until then, and a few times at most
    assert ("for ask in 0 ..< 5 { try? await Task.sleep(for: .milliseconds(50)) if ask > 0, stop == .playing { return } "
            "list.scrollTo(TVNowStop.playing, anchor: .top) stop = .playing }") in pane
    #? every press and every move of the remote in it begins the quiet's wait again: each stop is one of the screen's
    assert pane.count(".focused($stop, equals:") == 3 and panes.count(".focused($stop, equals:") == 5
    assert "Button { pressed() } label: { face(playing, .playing) }" in pane and "TVHoldButton(thing: thing) { pressed() press() } face:" in pane


def test_a_long_press_in_the_queue_plays_a_song_next_or_removes_it():
    """T6's slice B (App Design, 26 Dec): on a song waiting Play Next and Remove, on one of History's Add to Queue, on the song playing
    nothing. The remote is off a row before it goes, on the one after it; Now Playing isn't quiet meanwhile; and a row that began to
    play with its choices open leaves the remote on the song playing, or in History on its word."""
    pane, thing, held = struct("TVQueuePane"), struct("TVThing"), struct("TVHoldButton")
    assert pane.count("TVHoldButton(") == 1 and pane.count("held(heard(row.track), row.track,") == 2 and pane.count("held(thing, row.track,") == 1
    assert ("let thing = TVThing(kind: .waiting(row, next: row.key == waiting.first?.key)) { "
            "leave(row.key) }") in pane
    #? by the queue as it is then, not as the choices opened: a song may have begun to play meanwhile
    assert ("private func leave(_ key: Int) { let place = TVChoice.beside(key, of: Self.waiting(player.upNext).map(\\.key))"
            ".map { TVNowStop.row($0) } ?? .playing stop = place Task { for _ in 0 ..< 5 { try? await Task.sleep(for: .milliseconds(50)) "
            "if stop == place { return } stop = place } } }") in pane
    assert "leaves() if player.playNext(key: row.key) { player.say(queuedWords(.next, label: row.track.title)) }" in thing
    assert "leaves() player.remove(key: row.key) Notice.announce(UpNextWords.removedSaid(row.track.title))" in thing
    assert thing.count("leaves()") == 2
    assert "player.song(for: QueueEntry(key: 0, track: track)) ?? Song(queued: track)" in pane
    assert "&& menu.opened == nil &&" in struct("TVNowPlaying").split("private var mayQuiet: Bool {", 1)[1].split("}", 1)[0]
    assert ".onDisappear { if opened != nil { menu.lose() } close() hold.close() }" in held
    assert ".onChange(of: menu.lost) { if behind { stop = .history } else { played(list) } }" in pane


def test_play_next_by_its_row_is_the_tvs_alone():
    """The one addition to App/Models for it, and Core's under it: one edit, so that one held for a song's end isn't made twice. Nothing
    of the phone's or the Mac's asks for either."""
    model = _flat(app_code()["Models/PlayerModel.swift"])
    assert ("func playNext(key: Int) -> Bool { guard let controller else { return false } var moved = false "
            "act { moved = controller.moveToNext(key: key) } return moved }") in model
    asks = {name for name, code in app_code().items() if "playNext(key:" in code.replace("func playNext(key:", "")}
    assert asks == set() and sum("playNext(key:" in code for code in tv_code().values()) == 1
    assert "public func moveToNext(key: Int) -> Bool { catchUp() let now = heldEdit?(queue) ?? queue guard toNext(now, key) != now else " \
           "{ return false } apply { toNext($0, key) } return true }" in _flat(bare(
               (IOS / "DeadwaxKit/Sources/DeadwaxCore/QueueController.swift").read_text(encoding="utf-8")))
    core = {name: sum(code.count(word) for word in ("moveToNext(", "toNext(")) for name, code in app_code().items()}
    assert {name for name, asked in core.items() if asked} == {"Models/PlayerModel.swift"} and core["Models/PlayerModel.swift"] == 1


def test_history_goes_on_back_through_everything_played():
    """Under the queue's own, the older plays (HistoryModel, the phone's), the newest first: asked for as History is pressed and
    as the oldest drawn comes near, and one pressed is the phone's roll-back."""
    pane, phone = struct("TVQueuePane"), _flat(app_code()["UpNext/UpNextScreen.swift"])
    #? read again as the plays or the queue change, never at a move of the remote
    assert pane.count("PlayHistory.pastRows(") == 1 and "func read() { past = PlayHistory.pastRows(history.plays, queue: player.queue) }" in pane
    assert ".onChange(of: Read(plays: history.plays, queue: player.queue), initial: true) { read() }" in pane
    assert pane.index("ForEach(next.history.reversed()") < pane.index("ForEach(past.reversed()") < pane.index("earlier(under: past.first")
    rolls = "let handed = PlayHistory.brought(history.plays, queue: player.queue, key: row.key, setting: player.normalization)"
    assert rolls + " if player.rollBack(handed.rows, floor: handed.floor) { played(list) }" in pane and rolls in phone
    assert "pressed() if !behind { history.opened() } behind.toggle()" in struct("TVPanes")
    #? the oldest rows ask as they come into view, as the phone's do, and the line under them - beside a failure of the newest page
    assert "if near.contains(.row(row.key)) { history.older() }" in pane and "if near.contains(row.place) { history.older() }" in pane
    assert ".onChange(of: history.landed) { if let stop, near.contains(stop) { history.older() } }" in pane
    assert ("if history.mayAskOlder || history.loading { small(UpNextWords.loadingEarlier) "
            ".task(id: history.landed) { history.older() } }") in pane
    assert "pressed() history.retry() stop = above" in pane, "Try Again goes as it is pressed, from under the remote"
    assert "if behind, phase == .active { history.refresh() }" in pane and "if behind, online { history.refresh() }" in pane


def test_the_lyrics_are_the_phones_model_made_without_downloads():
    """T3: LyricsModel on the TV keeps its answers in memory alone. The phone and the Mac give it the DownloadModel they gave it, so
    each of the five things it asks of one is asked as it was."""
    app = app_code()
    model = app["Models/LyricsModel.swift"]
    assert "init(server: ServerModel, player: PlayerModel, downloads: DownloadModel?, reachability: Reachability) {" in model
    assert re.findall(r"\bdownloads\b(\??\.\w+)", model) == ["?.keptLyrics", "?.keptLyrics", "?.lyricsAnswered", "?.keptLyrics",
                                                              "?.lyricsAnswered"]
    phone = _flat(app["DeadwaxApp.swift"])
    assert "LyricsModel(server: server, player: player, downloads: downloads, reachability: reachability)" in phone
    assert phone.count("LyricsModel(") == 1 and "let downloads = DownloadModel(" in phone
    #? read alone: nothing of the web's getting, editing or saving is named
    assert set(re.findall(r"(?<![.\w])lyrics\.(\w+)", "".join(tv_code().values()))) == {
        "showing", "reset", "face", "shown", "failure", "retry", "ahead", "opened"}
    assert ".onAppear { lyrics.opened() }" in struct("TVNowPlaying")


def test_now_playing_has_lyrics_the_queue_and_info_and_changes_none_by_itself():
    """Rulings 1 and 2: the words in that order; the pane last on is the model's own `showing`, on the first time, and set by the
    two words alone; "synced" where the Queue has History and Clear. Info is the page's own, over that one (26 Dec): Now Playing
    never opens on it, and either word puts it away."""
    panes = struct("TVPanes")
    everything = "".join(_flat(code) for code in tv_code().values())
    assert panes.index("words: LyricsWords.lyrics.titled,") < panes.index("words: UpNextWords.title.titled,") < panes.index(
        "words: InfoWords.title.titled,") < panes.index("Spacer(minLength: 0)")
    assert re.findall(r"lyrics\.showing = (\w+)", everything) == ["true", "true", "false"]
    assert "pressed() info = false behind = false lyrics.showing = false }" in panes
    assert "pressed() info = false lyrics.showing = true }" in panes and "@State private var info = false" in struct("TVNowPlaying")
    assert re.findall(r"\binfo = (\w+)", everything.replace("var info = false", "")).count("true") == 1
    assert "} else if !info, lyrics.face == .synced { HStack(" in panes and "Text(MacDock.Words.synced)" in panes
    #? why there are none, in the phone's words; and out of reach with none in hand it is said, never a spinner nor a Try Again
    pane = struct("TVLyricsPane")
    assert ("if lyrics.shown != nil { Text(LyricsWords.noLyrics) } else if !reachability.online { Text(LyricsWords.failed) } "
            "else if case .failed(let again) = lyrics.face, let failure = lyrics.failure { failed(failure, again: again) }") in pane
    assert "gone: LyricsWords.songGone, failed: LyricsWords.failed, retry: true)" in pane
    assert "lyrics.retry() stop = .lyrics }" in pane, "Try Again goes as it is pressed, from under the remote"
    assert "if was == .again, now == nil { stop = last }" in struct("TVNowPlaying"), "and when nobody pressed it"


def test_synced_lyrics_follow_the_song_and_never_move_under_the_remote():
    """Rulings 3 to 5: what is lit is Core's by the phone's clock, never the meter's waiting presses; following is Core's rule with
    the remote for the finger; a line pressed plays from there, in the press, and those presses go."""
    lines, page = struct("TVLyricsLines"), struct("TVNowPlaying")
    assert "Lyrics.litAt(lines, at: player.clock())" in struct("TVLitNow") and "move" not in struct("TVLitNow")
    assert "guard synced, Lyrics.follows(now: 0, heldAt: nil, playing: player.isPlaying, focused: held) else { return }" in lines
    assert lines.count("scrollTo(") == 1 and "held: onLine," in page
    assert ".onChange(of: held) { follow(list, smooth: true) }" in lines
    assert ("private func play(from seconds: Double) { move = TVMove() player.seek(to: seconds) "
            "if !player.isPlaying { player.toggle() } }") in page
    assert "pressed() if let time = line.time { playFrom(time) }" in lines, "a press on an unsynced line does nothing"
    #? it enters on the line being sung (Core's), and at a song's end is put on the word over them
    assert ("if case .line(let line) = now, !onLine, let sung = Lyrics.entered(lines, lit), sung != line { stop = .line(sung) return }"
            in page)
    assert "private func leaveLines() { if onLine { leave(to: .lyrics) } }" in page
    assert "private func leave(to word: TVNowStop) { last = word if !quiet.on { stop = word } }" in page
    assert (".onChange(of: player.current?.track.id) { leaveLines() if case .fact = last { leave(to: .info) } } .onChange(of: lyrics.shown) { leaveLines() }") in page
    #? opened, it goes to the line lit now: in the async itself `lit` is what it was as the view was made
    assert (".onAppear { DispatchQueue.main.async { placed = true } } .onChange(of: placed) { follow(list, smooth: false) }") in lines
    #? a long line wraps, whatever the screen's own words do, and being lit never makes it wider
    face = struct("TVLineFace")
    assert ".lineLimit(nil)" in face and ".fixedSize(horizontal: false, vertical: true)" in face
    assert face.count(".font(") == 1 and "TVType.text(.body, .medium)" in face


def test_back_in_a_panes_list_goes_to_its_word_and_the_next_one_leaves():
    """App Design, 26 Dec: the walk back through forty lines is one press. Both panes alike; History's rows go to the Queue's word,
    from which Back leaves, as from every stop not named here."""
    page = struct("TVNowPlaying")
    assert ("switch stop { case .line?: word = .lyrics case .fact?: word = .info case .playing?, .row?, .past?: word = .queue "
            "case .again? where !lyrics.showing: word = .queue default: return nil } return { stop = word } }") in page
    #? every other stop there is leaves: a new one has to be decided here
    stops = set(re.findall(r"\b(\w+)(?:\([^)]*\))?(?=,|$)", ", ".join(
        re.findall(r"^    case (.+)$", body(tv_code()["TVNowPlaying.swift"], "enum TVNowStop: Hashable"), re.M))))
    assert stops == {"line", "fact", "playing", "row", "past", "again", "meter", "shuffle", "previous", "play", "next", "repeats",
                     "lyrics", "queue", "info", "history", "clear", "quiet"}


def test_info_is_read_and_asked_for_only_while_it_is_the_pane_on():
    """(26 Dec, App Design's rulings) Core's TVInfo says which facts, in the phone's words. The pane is drawn only while Info is on, and
    its two asks - the song as Navidrome has it now, and its credits, the phone's own model - are its own: none for another pane."""
    pane, page, panes = struct("TVInfoPane"), struct("TVNowPlaying"), struct("TVPanes")
    everything = "".join(_flat(code) for code in tv_code().values())
    assert "if info { TVInfoPane(" in panes and everything.count("TVInfoPane(") == 1
    for asks in ("CreditsModel()", "credits.show(", "Routes.song,"):
        assert everything.count(asks) == pane.count(asks) == 1, asks
    assert ".task(id: Ask(song: player.current?.track.id, person: server.person, online: online)) { await ask() }" in pane
    assert "async let details: Void = askDetails(track.id) await credits.show(songID: track.id," in pane
    #? the newest answer alone: another song's is Core's to refuse (AboutCard.facts), and a cancelled one never lands
    assert "if !Task.isCancelled, let song { said = song }" in pane
    #? a press on any of it only keeps the screen from going quiet, and nothing leads out of the app
    assert pane.count("Button") == 1 + pane.count("isButton") and "Button { pressed() } label: { face() }" in pane
    assert "Link" not in pane and "openURL" not in pane
    face = struct("TVFactFace")
    assert ".lineLimit(3)" in face and ".fixedSize(horizontal: false, vertical: true)" in face
    #? a row gone from under the remote, or moved away from it: where Core says - by the page, which knows when it is quiet
    assert ("guard case .fact(let id) = last, was.song == now.song else { return } let stays = info?.stays(id, was: was.ids) "
            "if stays != id { leave(stays.map(TVNowStop.fact) ?? .info) }") in pane
    assert "stop =" not in pane and "leave: leave(to:)," in page and "pressed: pressed, leave: leave)" in panes
    #? another song's start at their top
    assert "} .id(player.current?.track.id) .focusSection()" in pane
    #? the phone's model as it was, in the folder both apps' targets take
    assert not (IOS / "App" / "Info" / "CreditsModel.swift").exists()


def test_quiet_draws_the_line_being_sung_whichever_pane_was_on():
    """Ruling 7: with synced lyrics alone, Core's own account of them (TVNowTests), the line being sung always in one place."""
    page, quiet, lines = struct("TVNowPlaying"), struct("TVQuietNow"), struct("TVQuietLines")
    assert "Lyrics.clockRuns(shows: lyrics.showing && !info || quiet.on," in page, "lit by the clock with the Queue on too"
    assert "if let said { TVQuietLines(said: said) }" in quiet
    assert "alignment: .bottomLeading)" in lines and ".lineLimit(nil)" in lines
    assert lines.count(".fixedSize(horizontal: false, vertical: true)") == 2, "a long line before it is whole too"
    look = tv_code()["TVLook.swift"]
    number = {name: int(size) for name, size in re.findall(r"static let (\w+): CGFloat = (\d+)\b", look)}
    assert number["quietSung"] + number["quietFoot"] == 1080 - number["foot"]
    assert number["quietColumn"] + number["quietWidth"] <= 1920 - number["foot"]


def test_now_playings_cover_is_whole():
    """Ruling: fitted, never stretched and never cut - every other cover here fills its square."""
    cover = struct("TVWholeCover")
    assert "pixels: CoverSize.hero" in cover and ".scaledToFit()" in cover and "scaledToFill" not in cover
    assert "TVWholeCover(id:" in struct("TVNowPlaying") and "TVWholeCover(id:" in struct("TVQuietNow")
    assert " TVCover(" not in struct("TVNowPlaying") + struct("TVQuietNow")


def test_every_list_that_isnt_there_can_be_asked_for_again():
    """Nothing to focus is a screen the remote can do nothing on. And Change Address is beside Try Again: after the first
    sign-in the app opens from the /me it kept, so the can't-reach screen isn't where an address that moved shows."""
    tv = tv_code()["TVAlbums.swift"]
    #? one block, Albums' and Home's
    assert "TVAlbumList(scope: scope) {" in struct("TVAlbums") and "TVAlbumList(scope: scope) {" in struct("TVHome")
    cases = re.split(r"\bcase (?=\.)", _flat(body(tv, "private var list: some View")))[1:]
    drawn = {re.match(r"[.\w, ]+", case).group(0): case.split(":", 1)[1] for case in cases}
    assert set(drawn) == {".loading", ".failed", ".emptyLibrary", ".noAlbums, .noMatch", ".albums"}
    assert "again(failure)" in drawn[".failed"]
    #? over a list in hand where a grid fills the rest of the screen, and under everything where a page has more - always one
    assert drawn[".albums"].startswith(" if last == nil, let failure { stale(failure) } albums last "
                                       "if last != nil, let failure { stale(failure) }"), drawn[".albums"]
    assert _flat(body(tv, "private func stale(_ failure: any Error) -> some View")).endswith(
        "{ TVSaid { Text(LibraryWords.couldntRefresh) again(failure) } }")
    assert "last: () -> Last" in _flat(tv) and "last: {" not in struct("TVAlbums") and "} last: {" in struct("TVHome")
    #? and one that couldn't be had is asked for as deadwax is reached again, with nothing pressed
    assert ("Look(scope: scope, generation: library.generations[scope] ?? 0, online: reachability.online)") in _flat(tv)
    for shown in (".emptyLibrary", ".noAlbums, .noMatch"):
        assert drawn[shown].count("tryAgain") == 1, shown
    again = _flat(body(tv, "private func again(_ failure: any Error) -> some View"))
    assert "tryAgain TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() }" in again
    #? and stays while it asks, the words over it too: gone at the press, the remote would be on nothing. Whoever asks, and
    #? however many at once: every ask of either list goes through what keeps them, let go as the last one ends
    through = "func through(_ list: List, why now: (any Error)?, ask: @MainActor () async -> Void) async"
    assert _flat(body(tv_code()["TVScreen.swift"], through)) == (
        through + " { if let now { why[list] = now } asks[list, default: 0] += 1 await ask() asks[list, default: 1] -= 1 "
        "if asks[list] == 0 { why[list] = nil } }")
    assert ("TVWord(words: LibraryWords.tryAgain.titled) { Task { await held.through(scope, why: library.failures[scope]) "
            "{ await library.refresh(scope) } } }" in _flat(body(tv, "private var tryAgain: some View")))
    assert "await held.through(scope, why: library.failures[scope]) { await library.load(scope) }" in _flat(tv)
    assert "library.failures[scope] ?? held.why[scope]" in _flat(tv)
    for asks in ("library.load(", "library.refresh(", "artists.ask(", "artists.askIfOld("):
        everywhere = _flat(tv + tv_code()["TVArtists.swift"])
        assert everywhere.count(asks) == {"library.load(": 2, "library.refresh(": 2}.get(asks, 1), asks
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
    shown = struct("TVShown")
    assert ("LibraryPages.sides(personal: server.access.hasLibrary, scope: library.scope, online: reachability.online, "
            "chosen: navigation.side)") in shown
    assert "self.side = sides ? side : nil scope = side == .all ? side.scope : library.scope" in shown
    for name in ("TVAlbums", "TVArtists"):
        assert "TVShown(server: server, library: library, navigation: navigation, reachability: reachability)" in struct(name)
        assert "if let side { TVSides(side: side)" in struct(name) and "TVGrid(items: drawn" in struct(name), name
    assert "LibraryPages.sides(personal:" in phone and "LibraryPages.side(" in phone
    assert "ForEach(AlbumSort.allCases" in struct("TVOrder") and "words: sort.label.titled" in struct("TVOrder")
    #? by each album's own id: a group's is its place in the list, and one more ahead of it would make every tile after anew
    assert "TVGrid(items: drawn?.groups.flatMap(\\.albums) ?? []," in albums
    grid = struct("TVGrid")
    assert "where Item.ID == String" in grid and "TVTiles { TVAcross { ForEach(items) { (item: Item) in tile(item) } } } .focusSection()" in grid
    assert "LazyVGrid(" in struct("TVAcross")
    assert "DrawnGroup" not in albums
    assert ("let route = AlbumRoute(album) TVHoldButton(thing: TVThing(kind: .album(route))) { navigation.open(.album(route)) } face: {"
            ) in struct("TVAlbumTile")


def test_a_long_lists_letters_are_the_phones_index():
    """(26 Dec, App Design's rulings) Which orders have them, how long is long and where each goes are Core's (TVLetters, over the
    phone's ShelfIndex): in a year order the decades there are albums of (T6's slice C). One with nothing under it is dimmed and is
    no stop."""
    assert "letters: drawn.flatMap { TVLetters($0.view, kind: ShelfIndex.kind($0.sort)) }" in struct("TVAlbums")
    assert "letters: TVLetters(drawn.view, kind: ShelfIndex.kind(artists.order))" in struct("TVArtists")
    strip = struct("TVLetterStrip")
    assert "if letter.first != nil { Button { enter(letter.label) } label: { TVLetterFace(letter: letter.label, year: letters.decades) }" in strip
    assert "} else { TVLetterFace(letter: letter.label, empty: true) .accessibilityHidden(true) }" in strip
    #? 27 of them fit between the sides, and sixteen decades: more than those are narrower, never off the screen
    look = tv_code()["TVLook.swift"]
    wide, decade, side = (int(re.search(rf"static let {name}: CGFloat = (\d+)", look)[1]) for name in ("letter", "decade", "side"))
    assert 27 * wide <= 1920 - 2 * side and 1920 - 2 * side == 16 * decade
    assert (".lineLimit(1) .minimumScaleFactor(0.5) .frame(minWidth: year ? 0 : TVLook.letter, maxWidth: year ? TVLook.decade : TVLook.letter) "
            ".frame(height: TVLook.letters)") in struct("TVLetterFace")


def test_coming_to_the_letters_moves_nothing_and_a_letter_moved_to_moves_the_list():
    """(26 Dec, App Design's rulings) From the row over them or the grid's top row the remote is put on the letter the list is at.
    The list goes to a letter once the remote has rested on it, and down, or Select, to that letter's first - sent by the app,
    as tvOS takes the nearest."""
    source, strip = tv_code()["TVLetters.swift"], struct("TVLetterStrip")
    moved = _flat(body(source, "private func moved() async"))
    arrives, moves = moved.split("last = on guard on != at else { return }")
    assert "private var top: Int { place.top.flatMap(index) ?? 0 }" in strip
    assert "chose = false at = letters.at(top, across: TVLook.across, last: last)" in arrives
    #? a decade goes with its last album, and a letter stops being a stop: sent on from one by tvOS is an arrival, never a choice
    assert "guard inside, last.flatMap(letters.first) != nil else { inside = true" in arrives
    assert "if let at, at != on { self.on = at } return }" in arrives and "go(" not in arrives and "place.top =" not in arrives
    assert moves.strip(" }") == ("chose = true try? await Task.sleep(for: .seconds(TVLetters.rest)) if !Task.isCancelled { go(on)")
    assert ".task(id: on) { await moved() }" in strip and source.count("place.top = ") == 1
    #? down with no other letter moved to goes back into the list where it was, as it did before there were letters
    assert ("guard now, inside else { return } inside = false if sent == nil, "
            "let letter = letters.down(from: last, moved: chose, top: top, across: TVLook.across) { enter(letter) }") in strip
    enter = _flat(body(source, "private func enter(_ letter: String)"))
    assert enter.index("go(letter)") < enter.index("sent = letters.first(letter).flatMap(id)")
    #? the tile itself takes the remote, once it is there to: a lazy grid's isn't before the list has come to it. Only a letter's
    #? first has a focus of its own to be sent by, and no list without letters has any of this
    grid = struct("TVLetteredGrid")
    assert ("ZStack { if firsts.contains(item.id) { tile(item) .focused($on, equals: item.id) .task(id: sent == item.id) { "
            "await take(item.id) } } else { tile(item) } }") in grid
    take = _flat(body(source, "private func take(_ id: String) async"))
    assert take.startswith("private func take") and "for _ in 0 ..< 5 { on = id" in take and "if on == id { break } } sent = nil" in take
    assert not re.search(r"focused\(|scroll|sent", struct("TVGrid"))
    #? what follows the scroll is a modifier of its own: read in the grid's body, every row passed would look at every tile again
    assert ".modifier(TVListTop(place: place))" in grid and "$place.top" not in grid and ".scrollTargetLayout()" in grid
    assert "content.scrollPosition(id: $place.top, anchor: .topLeading)" in struct("TVListTop")


def test_an_albums_page_plays_in_the_press():
    """The answers are the phone's (AlbumModel), with no downloads to read; a press plays what the page holds, nothing asked
    first - the album from the song pressed, Play from its first, Shuffle all of it."""
    page = struct("TVAlbumPage")
    assert "AlbumModel(route: route)" in page and page.count("downloads: nil") == 2
    assert ("private func play(at index: Int?) { guard let album = model.album, !songs.isEmpty else { return } "
            "player.play(songs: songs, album: album, at: index, shuffle: index == nil) navigation.played(player) }") in page
    assert "{ play(at: 0) }" in page and "{ play(at: nil) }" in page and "play: play(at:)" in page
    assert "TVHoldButton(thing: TVThing(kind: .song(song, of: album), onAlbum: true)) { play(index) } face:" in struct("TVAlbumSongs")
    #? the album's levels asked for as it shows and let go as it leaves, as the phone's page has it
    assert "player.albumShown(album)" in page and ".onDisappear { player.albumLeft(id: route.id) }" in page
    model = _flat(app_code()["Models/AlbumModel.swift"])
    assert "private func keepsKept(_ downloads: DownloadModel?) -> Bool { guard let downloads, let album," in model
    assert model.count("downloads: DownloadModel?") == 4 and "downloads: DownloadModel," not in model and model.count("downloads?.") == 2


def test_an_albums_page_opens_on_play_and_its_artist_is_a_way_to_theirs():
    """The artist's name is over Play and a stop of its own, so the page says which it opens on."""
    page = struct("TVAlbumPage")
    assert "@FocusState private var onPlay: Bool" in page and page.count("onPlay") == 3
    assert "ready: !songs.isEmpty) { play(at: 0) } .focused($onPlay)" in page and ".defaultFocus($onPlay, true)" in page
    #? the phone's rule: a link, words while it may yet be one, plain once it won't
    link = page.split("switch model.artistLink {", 1)[1]
    assert ("case .link(let id): Button { navigation.open(.artist(ArtistRoute(id: id, preview: Artist(id: id, name: model.artist)))) } "
            "label: { TVArtistFace(name: model.artist, opens: true) } .buttonStyle(TVPlainStyle()) "
            "case .pending: TVArtistFace(name: model.artist, opens: true) "
            "case .plain: TVArtistFace(name: model.artist, opens: false) }") in link


def test_the_artists_are_the_phones_list_and_can_be_asked_for_again():
    """ArtistsModel's, unchanged: yours made of your albums, or everyone; asked for as it shows and as the app comes back to
    the front, where it is old; and with why, and Try Again beside Change Address, where there is none."""
    artists = struct("TVArtists")
    assert "let yours = server.access.hasLibrary && shown.scope == .yours" in artists
    assert ('yours ? artists.drawnYours(library.shelves[.yours], typed: "") : artists.drawnAll(typed: "")') in _flat(
        (IOS / "TV" / "TVArtists.swift").read_text(encoding="utf-8"))
    asks = _flat(body(tv_code()["TVArtists.swift"], "private func ask(yours: Bool, now: Bool = false) async"))
    assert asks.split(" async { ", 1)[1].startswith("await held.through(yours, why: failure(yours: yours)) { async let albums: Void = "
                           "!yours ? () : now ? library.refresh(.yours) : library.load(.yours) if now { await artists.ask() } "
                           "else { await artists.askIfOld(writes: KeptAlbumAnswers.stamp(")
    assert asks.endswith("await albums } }")
    assert ".onChange(of: scenePhase) { _, phase in if phase == .active { Task { await ask(yours: yours) } } }" in artists
    assert "TVGrid(items: drawn.groups.flatMap(\\.artists)," in artists and "tile: tile)" in artists
    assert "private func tile(_ artist: Artist) -> some View { Button { navigation.open(.artist(ArtistRoute(artist))) }" in artists
    #? why, kept while it asks, for the side it was of; and one block of one Try Again, whatever the reason
    assert "let failure = self.failure(yours: yours) ?? held.why[yours]" in artists
    assert "if failure != nil || none { TVSaid {" in artists and artists.count("TVSaid {") == artists.count(".tryAgain") == 1
    assert ("TVWord(words: LibraryWords.tryAgain.titled) { Task { await ask(yours: yours, now: true) } } if failure != nil { "
            "TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() } }") in artists
    assert "} else if drawn == nil, failure == nil { TVWaiting()" in artists
    #? Yours and All can be gone up to from a row too short to be under them
    assert "let short = (drawn?.artists.count ?? 0) < TVLook.across" in artists
    assert ".frame(maxWidth: short ? .infinity : nil, maxHeight: .infinity, alignment: .trailing) .focusSection()" in artists


def test_an_artists_page_plays_in_the_press_and_lists_only_songs_you_have():
    page = struct("TVArtistPage")
    assert "ArtistPageModel(route: route)" in page and page.count("downloads: nil") == 2
    for shuffle in ("false", "true"):
        assert (f"ready: model.asks.playable) {{ player.play(artist: model.asks.answers, shuffle: {shuffle}) "
                "navigation.played(player) }") in page
    #? Last.fm's order, each song here (App Design, 25 Dec); whether there is a part at all is Core's
    assert "LastfmPage.shown(state: state, online: reachability.online, answer: model.lastfm, seesDetail: false).topSongs" in page
    assert "return model.topRows(rows, online: reachability.online, downloads: nil).filter { $0.song != nil }" in page
    assert "guard let plan = TopSongs.play(top, from: rank, playable: { _ in true }) else { return } " \
           "player.play(playlist: plan.songs, at: plan.at) navigation.played(player) }" in page
    assert "Text(LastfmWords.credit)" in page and "openURL" not in page and "Link(" not in page
    #? while albums of theirs are asked for again none has its song: the rows last drawn stay, the remote on one of them
    assert "let top = found.isEmpty && !model.asks.settled ? topKept : found" in page
    assert ".onChange(of: found, initial: true) { _, found in if !found.isEmpty { topKept = found } }" in page
    #? it comes in under everything that was there, which waits for none of it
    assert not re.search(r"\barrival\b|\bholding\b|\btopIn\b", page)
    assert page.index("shelf(rows, albums: albums) }") < page.index("if !top.isEmpty { songs(top) }") < page.index("missing(rows) }")
    #? asked of MusicBrainz, Wikipedia or for similar artists: nothing
    assert not re.search(r"theirAlbums|theirFacts|\.about\b|theirSingles|opener", page)
    #? why there is nothing, each with a way on: gone, a failure, out of reach (where nothing is asked), on its way, none
    missing = _flat(body(tv_code()["TVArtistPage.swift"], "private func missing(_ rows: [ArtistPage.Row]) -> some View"))
    assert "if model.gone { Text(ErrorWords.artistGone) } else if let failure = model.failure {" in missing
    assert "} else if model.answer == nil, let away = DownloadWords.banner(reachability.reach, device: Platform.device) {" in missing
    assert missing.count(" tryAgain }") == 2 and "} else if model.answer == nil { ProgressView()" in missing
    #? the albums that didn't come, or a kept answer out of reach, whose songs nobody asked for: Try Again is there whatever
    #? the words say, and stays while they are asked for
    buttons = _flat(body(tv_code()["TVArtistPage.swift"], "private func buttons(_ rows: [ArtistPage.Row]) -> some View"))
    assert ("let away = model.answer == nil || model.asks.playable ? nil : DownloadWords.banner(reachability.reach, device: "
            "Platform.device) let short = !rows.isEmpty && (away != nil || model.asks.someMissing || asking)") in buttons
    assert "if short { Text(away?.line ?? model.asks.line(" in buttons
    assert (".lineLimit(2) TVWord(words: LibraryWords.tryAgain.titled) { asking = true if reachability.online { "
            "model.again(client: server.client, kept: kept) } else { reachability.tryNow() } } }") in buttons
    assert ".onChange(of: model.asks.settled) { _, settled in if settled { asking = false } }" in page
    model = _flat(app_code()["Models/ArtistPageModel.swift"])
    #? (1 Jan, L5) as ever with none handed it, the Apple TV's: the answer's albums alone, in reach or out of it
    assert ("guard let downloads, ArtistOffline.drawsHere(online: online, held: hereHeld, answered: answer != nil, "
            "settled: failure != nil || empty) else { return answer?.album ?? [] }") in model
    assert model.count("downloads: DownloadModel?") == 2 and "downloads: DownloadModel," not in model
    assert "downloads: DownloadModel)" not in model and model.count("downloads?.") == 1


def test_home_is_three_shelves_and_a_shelf_with_nothing_in_it_isnt_there():
    """App Design, 25 Dec: Pinned, Recently Added and Recently Played, in that order and by Core's rules (AppleTVTests runs
    them); one that is empty is left out."""
    home, model = struct("TVHome"), _flat(body(tv_code()["TVHome.swift"], "final class TVHomeModel"))
    first = home.index("if !rows.pinned.isEmpty { shelf(PinWords.pinned) {")
    second = home.index("if !rows.added.isEmpty { albums(LibraryWords.recentlyAdded, rows.added, row: .added) }")
    third = home.index("if !rows.played.isEmpty { albums(TVWords.recentlyPlayed, rows.played, row: .played)")
    assert first < second < third
    assert "let scope = library.scope" in home and "scope: scope, list: library.shelves[scope])" in home
    assert "HomeRows(pinned: HomeShelves.pinned(pins, artists: artists), added: list.map { added(scope, in: $0) } ?? []," in model
    assert "let albums = HomeShelves.added(list.shelf, by: scope.addedBy)" in model
    assert "TVHeading(words: words.titled)" in home and "TVShelf(tiles: tiles)" in home
    #? Recently Added is made once for each list, not at each draw
    assert "if let made, made.scope == scope, made.serial == list.serial { return made.albums }" in model
    #? a pin opens its own page, an artist's picture round
    assert "round: pin.kind == .artist)" in home and "guard pin.kind == .artist, let id = pin.navidromeId else { return }" in home
    assert "TVHoldButton(thing: TVThing(kind: .album(route))) { navigation.open(.album(route)) } face: { face }" in home
    #? a row keeps the page's margins out of itself, Home's as an artist's
    row = struct("TVShelf")
    assert ".contentMargins(.vertical, 0, for: .scrollContent)" in row and ".scrollClipDisabled() .focusSection()" in row
    assert "TVShelf {" in struct("TVArtistPage") and "LazyHStack(" in row


def test_home_asks_each_time_it_comes_to_the_front_and_writes_nothing():
    home, model = struct("TVHome"), _flat(body(tv_code()["TVHome.swift"], "final class TVHomeModel"))
    assert ".task(id: Look(person: server.person, online: reachability.online)) { await ask() }" in home
    assert "case .active: Task { await ask() if let on { home.held = on } }" in home
    assert "pins.ask(fresh: true, online: reachability.online) if reachability.online { await home.ask() }" in home
    assert model.count("await client.") == 1 and "try? await client.recentlyPlayed(), asked == asks else { return } played = albums" in model
    #? the artists' list only for a pin that needs it
    assert "guard looksForArtists else { return } await artists.askIfOld(writes:" in home
    assert "let looksForArtists = reachability.online && HomeShelves.looksForArtists(pins.pins)" in home


def test_no_tile_of_homes_goes_from_under_the_remote():
    """Core's HomeRows.next (AppleTVTests runs it) with the row the remote is in: each row says its own, and only the bar, the
    app being left with no page over Home, and somebody else let go of it - never a clock, nor the remote being nowhere for a
    moment, as it is between two tiles and while Back brings it to one."""
    home, model = struct("TVHome"), _flat(body(tv_code()["TVHome.swift"], "final class TVHomeModel"))
    assert "drawn = drawn.next(now, held: held) return drawn" in model
    assert "tile(pin).focused($on, equals: .pinned)" in home
    assert "TVAlbumTile(album: album, side: TVLook.shelfTile).focused($on, equals: row)" in home
    assert ".onChange(of: on) { _, now in if let now { home.held = now } }" in home
    assert "case .background: if navigation.pages.isEmpty { home.held = nil }" in home
    assert "guard now != nil else { return } navigation.ordering = false navigation.signingOut = false home.held = nil" in struct("TVFrame")
    everything = "".join(tv_code().values())
    assert len(re.findall(r"\bhome\.held = ", everything)) == 4 and "Task.sleep" not in home
    assert not re.search(r"\bon = ", home), "read, never set: every tile of a row has the same"
    #? someone else: what the last person played and had drawn is let go, and an answer on its way with it
    reset = model.split("func reset() {", 1)[1]
    assert reset.startswith(" asks += 1 countsAsked = counts played = [] drawn = HomeRows() made = nil held = nil }")


def test_the_playlists_are_the_phones_in_its_groups():
    """App Design's rulings 1 and 8 (26 Dec): the phone's list in its order, Yours, Shared with You, From Files, none folded, a
    heading over each only where there is more than one; each its own picture - Navidrome's, the playlist's own or the mosaic -
    and how many songs."""
    page = struct("TVPlaylists")
    assert "groups(PlaylistRules.groups(list))" in page
    assert ("let shown = PlaylistGroup.allCases.filter { !groups[$0].isEmpty } return TVTiles { VStack(alignment: .leading, spacing: 0) "
            "{ ForEach(shown, id: \\.self) { (group: PlaylistGroup) in if shown.count > 1 "
            "{ TVHeading(words: TVWords.heading(group).titled) } TVAcross { ForEach(groups[group]) { (playlist: Playlist) in "
            "tile(playlist) } } .focusSection() } } }") in page
    assert ("TVHoldButton(thing: TVThing(kind: .playlist(playlist))) { navigation.open(.playlist(PlaylistRoute(playlist))) } face: { "
            "TVTile(title: playlist.name, line: "
            "PlaylistRules.songCount(playlist.songCount), cover: playlist.coverArt,") in page
    assert "line(LibrarySwitchWords.playlistsCount(total: total, shown: total, finding: false))" in page
    #? New Playlist… straight after the count and never gone, so with none it is the first thing under the bar; dim out of reach
    line = page.split("private func line(_ count: String)", 1)[1].split("private func ask()", 1)[0]
    assert ("TVWord(words: PlaylistWords.newPlaylistRow.titled) { if reachability.online { navigation.open(.newPlaylist(TVMaking(pick: nil))) } } "
            ".opacity(reachability.online ? 1 : DWPalette.off)") in line and ".focusSection()" in line
    assert line.count("if ") == 2 and line.index("Text(count)") < line.index("TVWord(")
    #? asked afresh as it shows, as the app comes back and as deadwax does - and out of reach only with no list in hand
    assert page.count("await ask()") == 3 and page.count("playlists.ask(") == 1
    assert "guard reachability.online || playlists.list == nil else { return } await playlists.ask(fresh: true)" in page
    assert ".task(id: Look(person: server.person, online: reachability.online)) { await ask() }" in page
    #? none, or none to be had: why, and one Try Again under it whichever it is, so none of them giving way to another takes the
    #? button from under the remote - and it stays while it asks, the model keeping why until an answer
    assert page.count("TVSaid {") == page.count(" tryAgain if failure != nil || away {") == 1
    assert "let away = playlists.list == nil && !reachability.online if failure != nil || away || list?.isEmpty == true { TVSaid {" in page
    #? an ask that failed as deadwax went - a create's own, since 28 Dec - doesn't stand over the playlists in hand
    assert page.count("playlists.failure") == 1 and "let failure = reachability.online ? playlists.failure : nil" in page
    for words in ("Text(PlaylistWords.playlistsEmpty)", "Text(PlaylistWords.offlineList)", "saying: PlaylistWords.listFailed)"):
        assert page.count(words) == 1, words
    asks = _flat(body(app_code()["Models/PlaylistsModel.swift"], "func ask(fresh: Bool) async"))
    assert asks.count("failure = ") == 2 and "failure = nil answeredAt = Date()" in asks


def test_no_playlists_tile_goes_from_under_the_remote():
    """The list is asked for on every Back, so the tiles are held as Home's rows are: from the remote going in among them until
    it is on the bar, the app is left with no page over them, Try Again is pressed, or somebody else signs in."""
    page = struct("TVPlaylists")
    assert "private var drawn: [Playlist]? { navigation.heldPlaylists ?? playlists.list }" in page
    assert "let list = drawn" in page and "let total = drawn?.count ?? 0" in page
    assert "mark: TVPlaylistPage.mark) } .focused($among) }" in page and not re.search(r"\bamong = ", page)
    assert ".onChange(of: among) { _, now in if now { hold() } }" in page
    assert "case .active: Task { await ask() if among { hold() } }" in page
    assert "case .background: if navigation.pages.isEmpty { navigation.heldPlaylists = nil }" in page
    assert "home.held = nil navigation.heldPlaylists = nil }" in struct("TVFrame")
    everything = "".join(tv_code().values())
    assert len(re.findall(r"\bnavigation\.heldPlaylists = ", everything)) == 4
    assert "heldPlaylists = nil" in _flat(body(tv_code()["TVNavigation.swift"], "func reset()"))


def test_a_playlists_page_plays_in_the_press_and_changes_nothing_under_the_remote():
    """Rulings 3, 4 and 14: a press plays what the page draws, from the song pressed, nothing asked first; and an answer with
    other songs waits until the remote is out of them."""
    page = struct("TVPlaylistPage")
    assert ("private func play(at index: Int?) { guard !songs.isEmpty else { return } player.play(playlist: songs, at: index, "
            "shuffle: index == nil) navigation.played(player) }") in page
    assert "{ play(at: 0) } .focused($on, equals: .play)" in page and "{ play(at: nil) } .focused($on, equals: .shuffle)" in page
    assert "TVHoldButton(thing: TVThing(kind: .song(song, of: nil))) { play(at: index) } face:" in page and ".defaultFocus($on, .play)" in page
    assert "private var songs: [Song] { held ?? model.songs }" in page and page.count("model.songs") == 1
    assert ".onChange(of: on) { _, now in if let now { held = now == .songs ? songs : nil } }" in page
    assert "pixels: CoverSize.row) } } .focused($on, equals: .songs)" in page
    #? what comes and goes is beside the songs, under the picture, never over them
    beside, column = page.split("private var beside: some View {", 1)[1].split("private var heading", 1)[0], page.split("column: {", 1)[1]
    for words in ("PlaylistRules.hiddenWords(model.hidden)", "PlaylistWords.refreshFailed", "TVPlayerSays()",
                  "if model.gone, !songs.isEmpty { Text(PlaylistWords.playlistGone) }"):
        assert words in beside and page.count(words) == 1, words
    assert "rows if songs.isEmpty { missing }" in column
    #? each reason there are none, those that can be asked about again with Try Again
    missing = page.split("private var missing: some View {", 1)[1].split("private var tryAgain", 1)[0]
    for words in ("PlaylistWords.playlistGone", "TVWords.playlistEmpty", "PlaylistWords.offlinePage) tryAgain",
                  "saying: PlaylistWords.openFailed) tryAgain", "ProgressView()"):
        assert missing.count(words) == 1, words
    #? what failed before that deadwax is away, so the one found after the other leaves Try Again under the remote
    assert missing.index("if let failure = model.failure") < missing.index("if !reachability.online")
    assert "guard reachability.online else { reachability.tryNow() return } Task { await load() }" in page
    assert ".onChange(of: scenePhase) { _, phase in if phase == .active { Task { await load() } } }" in page
    #? laid out as an album's
    assert "TVSongsPage { beside } column: {" in page and "TVSongsPage { held } column: {" in struct("TVAlbumPage")


def test_search_asks_the_library_alone():
    """App Design's rulings of 26 Dec: a TV gets no albums, so its Search names nothing of MusicBrainz's, of the answers saved,
    nor of the list of what is owned - one ask, the library's own, which Core ranks and picks over."""
    model, page = tv_code()["TVSearchModel.swift"], tv_code()["TVSearch.swift"]
    core = bare((IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "TVFound.swift").read_text(encoding="utf-8"))
    for name, code in (("model", model), ("page", page), ("Core's", core)):
        assert not re.search(r"(?i)musicbrainz|saved|owned|fullySearch|mbArtist|mbSong|releaseGroup|SongDoors", code), name
    assert re.findall(r"\bclient\.(\w+)\(", model) == ["searchLibrary", "album"] and "client" not in page
    assert "client.searchLibrary(want.words, counts: TVFound.counts(want.scope))" in model
    #? whose it is searched: what Albums shows
    view = struct("TVSearch")
    assert "let scope = TVShown(server: server, library: library, navigation: navigation, reachability: reachability).scope" in view
    assert ".onChange(of: scope, initial: true) { _, scope in search.shows(scope) }" in view


def test_only_the_newest_words_answer_is_drawn_and_nothing_under_the_remote_moves():
    """Other words let go of the last ones' answer at once, with everything still being asked for it, so there is nothing on the
    screen for the remote to reach that the next answer moves; and each answer is one value, made as it lands."""
    model = _flat(tv_code()["TVSearchModel.swift"])
    assert ("private func letGo() { asking?.cancel() for album in fetching { album.cancel() } fetching = [] wanted = nil found = nil "
            "failure = nil away = false }") in model
    assert "guard want != wanted else { return } letGo() guard !want.words.isEmpty else { ready = [:] return } wanted = want ask(still: still)" in model
    #? the phone's wait after a letter, and none for a list come to or Try Again
    assert "if !still { try? await Task.sleep(nanoseconds: UInt64(SearchReading.librarySettleMs) * 1_000_000) }" in model
    assert model.count("still: true") == 2 and "func again() { if found == nil { ask(still: true) } }" in model
    #? every await is followed by whether it still counts, before anything is kept
    assert model.count("await ") == 4 and model.count("Task.isCancelled") == 4
    assert model.count("found = answer") == model.count("failure = error") == 1
    #? why it failed stays while it is asked for again, and Try Again is one button, whatever the reason
    page = struct("TVSearch")
    assert page.count(" again }") == 1 and "} else if search.failure != nil || search.away { TVSaid {" in page
    assert "guard self.reachability.online else { self.away = true return }" in model
    #? deadwax back is heard by the model, there whichever tab is on; what couldn't be had is asked for as Search shows too
    assert "reachability.whenChanged { [weak self] in if self?.reachability.online == true { self?.again() } }" in model
    assert "look(still: true) if failure != nil || away { again() } }" in model
    assert ".onChange(of: scenePhase) { _, phase in if phase == .active { search.shows(scope) } }" in page
    assert "if reachability.online { search.again() } else { reachability.tryNow() }" in page
    #? of your library nothing is said to be missing without the list that says what is yours
    assert "if personal, want.scope == .yours { await self.library.load(.yours) }" in model
    assert "if personal, want.scope == .yours, yours == nil { throw self.library.failures[.yours] ?? APIFailure.other(" in model
    #? somebody else's words, and what was found, aren't there for the next one
    assert "func reset() { letGo() text = " in model


def test_a_song_found_plays_its_album_in_the_press_or_opens_it():
    """Ruling 11: the albums of every song drawn are asked for as they land, each once; a press plays that album from the song,
    nothing awaited - and while it isn't here, opens the album's page."""
    model, page = _flat(tv_code()["TVSearchModel.swift"]), struct("TVSearch")
    assert "for id in answer.albumsOfSongs where ready[id] == nil {" in model
    pressed = page.split("private func pressed(_ song: Song) {", 1)[1].split("private var again", 1)[0]
    assert pressed.startswith(" if let plays = search.plays(song) { player.play(songs: plays.songs, album: plays.album, at: plays.at) "
                              "navigation.played(player) } else if let id = song.albumId, !id.isEmpty { navigation.open(.album(")
    assert "await" not in page and "Task" not in page


def test_a_long_press_opens_what_can_be_done_and_is_never_also_a_press():
    """T6: Select held half a second, read off the button's own press and never by a gesture. Core has the rule (TVLongPressTests);
    here, that the button asks it before it does anything, and that the choices take the remote only as it says."""
    everything = "".join(tv_code().values())
    assert not re.search(r"(?<!UI)LongPressGesture|onLongPress|\.gesture\(|simultaneousGesture|contextMenu", everything)
    held = struct("TVHoldButton")
    assert "Button { if hold.acts() { press() } } label: { face.environment(\\.tvHeld, hold.open) }" in held
    assert ".buttonStyle(TVHoldStyle(open: hold.open, pressed: pressed))" in held
    assert ".onChange(of: configuration.isPressed) { _, now in pressed(now) }" in struct("TVHoldStyle")
    assert "private func pressed(_ down: Bool) { hold.press(down) take() }" in held
    assert ("private func wait() async { try? await Task.sleep(for: .seconds(TVHold.time)) guard !Task.isCancelled, !choices.isEmpty, "
            "hold.held() else { return } show() }") in held
    assert "guard let opened, hold.takes else { return } reached = true opened.takes = true" in held
    assert everything.count("hold.takes") == 1 and len(re.findall(r"\btakes = true", everything)) == 1
    #? a focus of its own only from the first time it is held, and only this tile looks at its choices: a list has thousands
    assert "Group { if reached { button.focused($on) } else { button } }" in held and everything.count("reached = ") == 1 + 1
    assert held.count("menu.opened") == 3
    #? the choices go once the remote is back on what was held, and only then is a page opened over it
    assert ("private func back() async { for _ in 0 ..< 5 { on = true try? await Task.sleep(for: .milliseconds(50)) "
            "if Task.isCancelled || on { break } } close() }") in held
    assert "hold.close() self.opened = nil if menu.opened === opened { menu.opened = nil } opened.closed() }" in held
    #? every song's row, album's tile and playlist's, and nothing else: no artist's, no key of Now Playing's, nothing of Settings'
    #? or the sign-in's
    things = {name: re.findall(r"TVHoldButton\(thing: TVThing\(kind: \.(\w+)", _flat(code)) for name, code in tv_code().items()}
    assert {name: kinds for name, kinds in things.items() if kinds} == {
        "TVAlbumPage.swift": ["song"], "TVAlbums.swift": ["album"], "TVArtistPage.swift": ["album", "song"], "TVHome.swift": ["album"],
        "TVPlaylistPage.swift": ["song"], "TVPlaylists.swift": ["playlist"], "TVSearch.swift": ["album", "song"]}
    assert everything.count("onArtist: route.id") == 2 and tv_code()["TVArtistPage.swift"].count("onArtist: route.id") == 2


def test_a_long_presss_choices_are_done_in_the_press_and_none_is_remembered():
    """App Design's rulings of 26 Dec: they open at once, dimmed but stops until the songs come, and a press on one that isn't ready
    does nothing, then or later. Asked for as they open, never as the remote comes by."""
    panel, thing = struct("TVChoicesPanel"), struct("TVThing")
    assert ("private func press(_ choice: TVChoice) { guard !opened.closing, ready(choice) else { return } "
            "if choice == .addToPlaylist, let pick = opened.thing.playlistPick(held.songs) { return opened.list(pick) } "
            "opened.close(then: opened.thing.does(choice, songs: held.songs, player: player, navigation: navigation)) }") in panel
    assert ".opacity(ready(choice) ? 1 : DWPalette.off)" in panel
    does = thing.split("func does(", 1)[1].split("private func add(", 1)[0]
    assert "await" not in thing and "Task" not in thing
    assert "case .play, .shuffle, .addToQueue, .addToPlaylist: return TVChoice.adds(pick(songs), online: online) != nil" in thing
    #? Add to Queue stays on the page, and is said even where the music began from it, in the phone's own words
    assert "case .addToQueue: add(songs, to: player) return {}" in does
    assert ("guard player.addToQueue(pick, album: album), let words = pick.notice(AddToQueue.choice, started: false), "
            "player.notice != words else { return } player.say(words)") in thing
    #? never Play Next of a song or an album, only of a row that waits in the Queue already
    assert re.findall(r"player\.play(?:Next|Last)\([^)]*\)", thing) == ["player.playNext(key: row.key)"]
    #? one ask, the panel's; kept answers, and VoiceOver's look for one, ask nothing
    songs = _flat(body(tv_code()["TVChoices.swift"], "final class TVHeldSongs"))
    assert re.findall(r"\bclient\.(\w+)\(", tv_code()["TVChoices.swift"]) == ["album", "playlist"]
    assert songs.count("await ") == 2 and songs.count("guard !Task.isCancelled") == 3
    assert "".join(tv_code().values()).count("held.ask(") == 1 == panel.count("held.ask(")
    assert ".task(id: reachability.online) { await held.ask(opened.thing," in panel
    #? none goes from under the remote: those it opened with stay, and a pinned album's artist comes in under them
    assert "return opened.choices + now.filter { !opened.choices.contains($0) }" in panel
    #? announced by the thing's name, and each choice an action of the row's or the tile's as well
    assert ".onAppear { Notice.announce(opened.thing.name) }" in panel
    assert "ForEach(choices, id: \\.self) { (choice: TVChoice) in Button(choice.words) { asked(choice) } }" in struct("TVHoldButton")


def test_add_to_a_playlist_is_the_phones_picker_in_the_choices_place():
    """T7. App Design's ruling 11: the phone's model moved whole and unchanged to the folder both apps' targets take, and the TV has
    no second one. What an answer does is Core's (PlaylistFlowTests), and so is that no row moves (TVLongPressTests)."""
    moved = (APP / "Models" / "PlaylistPickerModel.swift").read_text(encoding="utf-8")
    assert re.findall(r"^import (\w+)$", moved, re.M) == ["DeadwaxCore", "Foundation", "Observation"]
    assert re.findall(r"^(?:final class|struct|enum|private|extension|func)\b.*$", moved, re.M) == ["final class PlaylistPickerModel {"]
    assert moved.endswith("\n}\n") and "Platform" not in moved
    picker = (APP / "Playlists" / "PlaylistPicker.swift").read_text(encoding="utf-8")
    assert "class " not in bare(picker) and "model: PlaylistPickerModel" in picker
    everything = _flat("".join(tv_code().values()))
    #? one for the list, and one for New Playlist's page, which outlives the panel it was opened from
    assert everything.count("PlaylistPickerModel(") == 2 == everything.count("PlaylistPickerFlow(")
    pick, opened = struct("TVPlaylistPick"), _flat(body(tv_code()["TVChoices.swift"], "final class TVOpened"))
    #? one add, the model's; one made is New Playlist's page's; nothing here edits one or deletes one
    assert everything.count("model.add(") == 1 == pick.count("model.add(to: playlist, mode: mode,") and "admin: server.access.seesDetail" in pick
    assert not re.search(r"\.making = |playlists\.(?:add|edit|delete|picture)\(", everything)
    assert len(re.findall(r"\bmodel\.make\(|playlists\.create\(", everything)) == 2 and "make(name:" not in pick
    #? drawn or said, never both: not drawn from the moment the panel starts to go, by whichever way it goes
    assert "private func unlisted() { adding?.shown = false }" in opened and everything.count("shown = false") == 1
    assert "closing = true unlisted() }" in opened and "func closed() { unlisted() then()" in opened
    assert ("func back() { guard let adding, !closing else { return close() } if adding.question != nil { return adding.back() } "
            "unlisted() self.adding = nil start = .addToPlaylist }") in opened
    assert ".onChange(of: model.finished) { _, finished in if finished { opened.close() } }" in pick
    #? a press: never one going, never two adds, never in the rows' first moment
    assert ("private func add(to playlist: Playlist) { guard !opened.closing, ready, rows.takes(at: Self.now) else { return } "
            "pressed = playlist.id send(to: playlist, .ask) }") in pick
    assert "private var ready: Bool { reachability.online && !playlists.writes.busy }" in pick
    assert ("guard !opened.closing else { return } guard let mode = choice.mode else { return opened.back() } "
            "guard ready, rows.takes(choice, at: Self.now) else { return } "
            "settled = model.question send(to: playlist, mode)") in pick
    #? stops all, dimmed or not: disabled, tvOS would move the remote off one
    assert ".disabled(" not in pick and ".opacity(waits ? DWPalette.off : 1)" in pick


def test_add_to_a_playlists_remote_always_has_a_row():
    """The page behind takes no press while the panel has the remote, so with no row of its own Back would be tvOS's."""
    pick = struct("TVPlaylistPick")
    offers = pick.split("private var offers: some View", 1)[1].split("private var failed", 1)[0]
    assert re.findall(r"\} else(?: if [^{]+)? \{ row\((\w+\.\w+)", offers) == ["PlaylistWords.tryAgain", "PlaylistWords.loading"]
    assert "at: .loading) {}" in offers
    #? New Playlist… over the playlists, there with none of them too, when the remote starts on it - and else on the first of them
    assert ("if let all = rows.all { ScrollView { LazyVStack(spacing: 0) { row(PlaylistWords.newPlaylistRow.titled, last: all.isEmpty, "
            "waits: !ready, at: .new) { make() } ForEach(all)") in offers
    assert "case .empty: return .new" in pick and pick.count("return .new") == 1
    assert "why: refused ?? away ?? unlisted ?? empty)" in offers and "rows.all?.isEmpty == true ? PlaylistWords.playlistsEmpty : nil" in pick
    #? it waits as they do, and opens its page only once the remote is back on what was held
    assert ("private func make() { guard !opened.closing, ready, rows.takes(at: Self.now) else { return } let making = TVMaking(pick: model.pick) "
            "opened.close { navigation.open(.newPlaylist(making)) } }") in pick
    #? put on it as something else is drawn or its row has gone, and at no other time: a press alone moves nothing
    assert pick.count(".task(id: Landing(drawn: drawn, moved: moved, takes: opened.takes)) { await take(list) }") == 1
    assert "case .question: return .no" in pick and "return .playlist(ids.first { $0 == pressed } ?? ids.first ?? \"\")" in pick
    assert ("guard let next = rows.answered(list, on: on, at: Self.now) else { return } pressed = next moved += 1 }") in pick
    #? never once the panel is closing: what it was opened for asks for the remote then, and the question stays drawn till it has it
    assert ("for _ in 0 ..< 5 { guard !opened.closing else { return } if case .playlist(let id) = start { list.scrollTo(id) } "
            "on = start try? await Task.sleep(for: .milliseconds(50))") in pick
    assert "{ model.question ?? (model.finished ? settled : nil) }" in pick
    #? VoiceOver: said once the remote is there, and out of reach by Reachability alone
    assert pick.count("Notice.announce(") == 1 and "if !opened.closing, let said = spoken { Notice.announce(said) }" in pick
    assert "away" not in pick.split("private var spoken: String?", 1)[1]
    assert ".onChange(of: why) { _, why in if opened.adding == nil, let why { Notice.announce(why) } }" in struct("TVChoicesPanel")
    assert "_, asking in rows.shown(at: Self.now) if !asking, !model.finished { settled = nil } }" in pick
    #? asked for as it opens, the rows it has drawn meanwhile, eight of them at most
    assert ".task(id: reachability.online) { if reachability.online { await playlists.ask(fresh: true) } }" in pick
    assert "list: playlists.list).id(ObjectIdentifier(adding))" in struct("TVChoicesPanel")
    assert ".frame(height: TVLook.row * CGFloat(min(all.count + 1, TVLook.menuRows)))" in offers
    assert "static let menuRows = 8" in tv_code()["TVLook.swift"]
    #? the question is drawn whole, in the drawing's weight
    drawn = _drawn()[".t-menu .hd .q"]
    assert (drawn["font-size"], drawn["font-weight"], drawn["line-height"]) == ("27px", "500", "35px")
    head = struct("TVMenuHead")
    assert "TVType.text(.tile, question == nil ? .semibold : .medium)" in head and ".lineLimit(question == nil ? 1 : nil)" in head
    #? VoiceOver's action for it goes to the list, where the songs are in hand
    asked = struct("TVHoldButton").split("private func asked(", 1)[1]
    assert "if ready, choice != .addToPlaylist { thing.does(" in asked
    assert "show(adding: ready ? thing.playlistPick(songs) : nil)" in asked
    #? and the playlist's own page is asked for again, as the phone's
    assert ("await model.changedHere(change, client: server.client, playlists: playlists)") in struct("TVPlaylistPage")


def test_new_playlist_is_one_page_for_both_ways_to_it():
    """App Design's rulings 14a to 14i (27 Dec): a page, since tvOS's keyboard is the whole screen and might close the panel. What it
    waits for, and the 0.4 s Create takes no press in, are Core's (TVNewPlaylistTests)."""
    page, making = struct("TVNewPlaylistPage"), struct("TVMaking")
    #? its songs are its own, from the moment the panel closes; and another opening is another page
    assert "let pick: PlaylistPick?" in making and "one.id == other.id" in making and "let id = UUID()" in making
    assert not re.search(r"\bTVOpened\b|\bTVMenu\b|\bopened\b", page)
    #? the phone's two writes, each once; made with songs it goes back, with none the playlist's page takes its place
    assert ("form: making.id) try await model.make(name: name, playlists: playlists, player: player, admin: server.access.seesDetail) "
            "if model.finished { navigation.leave(making) }") in page
    assert ("let made = try await playlists.create(name: name, songIDs: [], picker: true, form: making.id) "
            "if !navigation.leave(making, for: PlaylistRoute(made)) { player.say(PlaylistWords.made(made.name)) }") in page
    left = _flat(body(tv_code()["TVNavigation.swift"], "func leave(_ making: TVMaking, for playlist: PlaylistRoute? = nil) -> Bool"))
    assert ("guard let at = pages.lastIndex(of: .newPlaylist(making)) else { return false } if let playlist { heldPlaylists = nil "
            "pages[at] = .playlist(playlist) } else { pages.remove(at: at) } return true") in left
    #? the keyboard's Done goes to Create and makes nothing; Create's wait begins at every coming of the remote, whence it may
    assert ".onSubmit { on = .create }" in page and page.count("create()") == 2
    #? - as it is there, by the button's own face, not as it is sent, the keyboard still closing
    assert "reached: { form.reached(at: Self.now) }) { create() }" in page and page.count("reached") == 2
    assert ".onChange(of: focused) { _, now in if now { reached() } }" in struct("TVButtonFace")
    #? sent to the field once, or a page back from under the keyboard would take it off Create - and off the sign-in's next field
    assert ".task { guard !begun else { return } begun = true on = .name }" in page
    assert ".task { guard !begun else { return } begun = true focused = first }" in struct("TVSignIn")
    #? one that wasn't made is said even once the page is left
    #? - or while the sign-in is where the page was, which says it beside itself (TVPlaying)
    assert ("if server.signInOver != nil || !navigation.pages.contains(.newPlaylist(making)) { "
            "player.say(ErrorWords.notice(PlaylistWords.couldntMake(name), error, admin: server.access.seesDetail)) "
            "} else { making.typed.failure = error }") in page
    assert ("guard let name = form.send(online: reachability.online, busy: playlists.writes.busy, at: Self.now) else { return } "
            "making.typed.failure = nil Task {") in page
    #? stops all, dim or not; the name kept, and why it wasn't made under the field, in the apps' words
    assert ".disabled(" not in page and "form.name = " not in page and page.count("failure = ") == 3
    assert page.index("TVField(on:") < page.index(" said TVButton(") and "TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail))" in page
    assert page.count(".focused($on, equals: ") == 3 and ".defaultFocus($on, .name)" in page


def test_a_name_typed_outlasts_the_sign_in_and_nobody_elses():
    """App Design's ruling Q11-1 (28 Dec): a session that ends has the sign-in in the app's place (TVScreen), and the page is made again for the
    same person, its @State gone. The name is the route's, so it is there still, and it goes with the pages."""
    page, making = struct("TVNewPlaylistPage"), struct("TVMaking")
    assert "self.pick = pick typed = Typed()" in making and "@MainActor @Observable final class Typed { var form = TVNewPlaylist() var failure: (any Error)? }" in making
    assert ("private var form: TVNewPlaylist { get { making.typed.form } nonmutating set { making.typed.form = newValue } }") in page
    #? why it wasn't made too (28 Dec): one that failed with the page made again in between was said nowhere
    assert "@State private var form" not in page and "@State private var failure" not in page
    #? a letter typed is no other page to the stack: only the id says which this is
    assert "static func == (one: TVMaking, other: TVMaking) -> Bool { one.id == other.id }" in making
    assert "func hash(into hasher: inout Hasher) { hasher.combine(id) }" in making
    #? somebody else: every page goes in the call that changes the person, before anything of theirs is drawn
    code = tv_code()
    changes = _flat(body(code["TVApp.swift"], "server.whenPersonChanges"))
    assert "navigation.reset()" in changes
    assert _flat(body(code["TVNavigation.swift"], "func reset()")).startswith("func reset() { pages = []")
    #? and it is on no disk
    assert not re.search(r"Codable|Encodable|SceneStorage|AppStorage|UserDefaults", code["TVNewPlaylistPage.swift"] + code["TVNavigation.swift"])


def test_nothing_under_the_phones_app_is_new_playlists_on_the_tv():
    """Ruling 14g: over the shared models as they stand. That holds none of the TV's names is in them, and the picker's write as it was; that
    nothing there changed at all is the commit's to show."""
    for name, code in app_code().items():
        assert not re.search(r"\bTVMaking\b|\bTVNewPlaylist|\bnewPlaylist\(TV", code), name
    model = body(app_code()["Models/PlaylistPickerModel.swift"], "func make(name: String, playlists: PlaylistsModel, player: PlayerModel, admin: Bool) async throws")
    assert _flat(model).count("playlists.create(name: name, songIDs: flow.pick.ids, picker: true, form: form)") == 1


def test_a_long_presss_choices_are_over_the_whole_page():
    page = _flat(body(tv_code()["TVLook.swift"], "func tvPage() -> some View"))
    assert ".background(DWPalette.bg) .modifier(TVHolds()) .ignoresSafeArea()" in page
    over = struct("TVChoicesOver")
    assert ".fill(TVLook.scrim, style: FillStyle(eoFill: true))" in over and "path.addRect(box)" in over
    drawn = _drawn()
    assert drawn[".t-scrim"]["background"] == "rgba(11, 10, 16, 0.7)" and "static let scrim = DWPalette.bg.opacity(0.7)" in (
        IOS / "TV" / "TVLook.swift").read_text(encoding="utf-8")
    assert re.search(r"static let bg = hex\(0x0b0a10\)", (APP / "Look" / "DWPalette.swift").read_text(encoding="utf-8")), "11, 10, 16"
    #? what is held stays lit, washed as drawn, with no outline
    assert drawn[".t-row.t-held"]["background"] == "rgba(168, 85, 247, 0.14)"
    assert ".background { if held { Rectangle().fill(TVLook.wash(0.14)) } }" in struct("TVRow")
    assert "private var focused: Bool { (on ?? inside) && !held }" in struct("TVFocus")
    #? the drawings' own places are Core's numbers (TVLongPressTests)
    core = (IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "TVLongPress.swift").read_text(encoding="utf-8")
    assert all(line in core for line in ("static let inside = 20.0", "static let under = 8.0", "static let beside = 24.0"))


def test_searchs_field_is_a_plain_one_with_the_tvs_own_outline():
    page = struct("TVSearch")
    assert page.count("TextField(") == 1 and ".textFieldStyle(.plain)" in page and ".searchable" not in page
    assert ".focused($typing)" in page and ".modifier(TVField(on: typing))" in page
    assert ".modifier(TVFocus(kind: .field, on: on))" in struct("TVField")
    assert "private var focused: Bool { (on ?? inside) && !held }" in struct("TVFocus")
    #? four across, the artists ahead of the albums, the songs in a column of their own beside them
    assert "count: TVLook.searchAcross)" in page and page.index("ForEach(found.artists)") < page.index("ForEach(found.albums)")
    assert "CGFloat = 1080" in tv_code()["TVLook.swift"].split("searchTiles", 1)[1][:20] and 4 * 240 + 3 * 40 == 1080


def test_an_artists_picture_is_round_and_so_is_its_outline():
    look = _flat(tv_code()["TVLook.swift"])
    assert "return round ? Path(ellipseIn: held) : Path(held)" in look
    cover = struct("TVCover")
    assert ".tvFocus(round ? .round : .cover)" in struct("TVTile") and ".clipShape(TVShape(round: round))" in cover
    assert "TVShape(round: round).strokeBorder(TVLook.coverEdge, lineWidth: 1)" in cover and "Rectangle()" not in cover
    assert ".foregroundStyle(DWPalette.t3) .accessibilityHidden(true)" in cover, "the person mark, which VoiceOver would read"
    focus = struct("TVFocus")
    assert focus.count("TVShape(round: kind == .round)") == 3
    assert "round: true)" in struct("TVArtists") and "round: true)" in struct("TVArtistPage")


def test_settings_says_what_the_row_under_the_remote_is_and_asks_for_nothing():
    """(T5, tvSettings) Its rows and their words are Core's (TVSettingsLines, tested there): every one a stop, the facts too, and
    beside them the words of the one the remote is on."""
    settings, face = struct("TVSettings"), struct("TVSettingsFace")
    assert r"ForEach(TVSettingsLines.Group.allCases, id: \.self)" in settings and r"ForEach(lines.rows(group), id: \.self)" in settings
    assert "if row.presses { Button { press(row) } label: { face } .buttonStyle(TVPlainStyle()) } else { face.focusable() }" in settings
    assert "} else if let on { TVSettingsSays(row: on, line: lines.line(on)" in settings
    #? nothing is asked just to fill a row: signing out is the one thing here deadwax is asked
    assert settings.count("await ") == 1 and "Task { await server.signOut() }" in settings and "server.client" not in settings
    #? what is changed is the phone's own setting, by the phone's one way: nothing of the song playing
    assert "player.normalization = TVSettingsLines.after(player.normalization)" in settings
    assert set(re.findall(r"\bplayer\.(\w+)", settings + face)) == {"normalization"}
    #? T0's Debug line is a row and the words beside it, the rate and the buffer read again each second
    says, output = struct("TVSettingsSays"), struct("TVOutput")
    assert "TVWords.outputFacts(rate: rate, buffer: buffer, song: player.readout, failure: player.lastFailure)" in says
    assert "TimelineView(.periodic(from: .now, by: 1))" in output and "session.sampleRate, session.ioBufferDuration" in output
    assert "TVWords.output(rate)" in face and "TVDebugLine" not in "".join(tv_code().values())


def test_sign_out_asks_first_with_the_remote_on_cancel():
    """(App Design, 25 Dec) Typing an address and a password back with a remote is slow. The question is in the words' place; Back,
    the bar and a move back among the rows each let go of it unanswered."""
    settings, ask = struct("TVSettings"), struct("TVSignOutAsk")
    assert "case .signOut: if !server.signOutRow.busy { navigation.signingOut = true }" in settings
    assert "if navigation.signingOut { TVSignOutAsk(user: you.name, yes: signOut, no: backToRow) }" in settings
    assert "".join(tv_code().values()).count("server.signOut()") == 1
    assert "private func signOut() { backToRow() Task { await server.signOut() } }" in settings
    assert "private func backToRow() { navigation.signingOut = false on = .signOut }" in settings
    assert ".onChange(of: on) { _, now in if now != nil { navigation.signingOut = false } }" in settings
    #? Cancel first: the rows are at the left, and a move that way must not land on what signs you out
    assert ("TVButton(words: TVWords.cancel.titled, press: no) .focused($cancel) "
            "TVButton(words: SignOutRow().label.titled, press: yes)") in ask and ".task { cancel = true }" in ask
    assert "signingOut = false" in _flat(body(tv_code()["TVNavigation.swift"], "func reset()"))


def test_the_password_goes_only_where_this_presss_own_check_was_asked_for_one():
    """(T5, App Design's rule) Core's TVSignInPress holds the order, tested there: checked, asked for a sign-in, sent. Here: the
    one way the TV signs in is through it, the check is this press's own, and nothing of what is typed is said or logged."""
    page, everything, source = struct("TVSignIn"), "".join(tv_code().values()), tv_code()["TVSignIn.swift"]
    assert everything.count("server.signIn(") == everything.count("form.submit()") == everything.count("TVSignInPress.run(") == 1
    press = _flat(body(source, "private func press()"))
    assert ("await TVSignInPress.run(check: { over ? await askOver() : await askAddress() }, asks: { asksSignIn }, send: send)"
            in press) and "guard !busy else { return } pressing = true" in press
    #? an ask of the address still out is called off and over first: two at once each drop the other's answer (ServerModel's
    #? `asks`), and the press would say nothing
    assert press.index("before?.cancel()") < press.index("await before?.value") < press.index("TVSignInPress.run(")
    left = _flat(body(source, "private func left()"))
    assert "before?.cancel() asking = Task { await before?.value _ = await askAddress() }" in left
    send = _flat(body(source, "private func send() async"))
    assert send.index("form.submit()") < send.index("server.signIn(name: body.username, password: body.password)")
    assert send.count("await ") == 1 and len(re.findall(r"\bsend\b", page)) == 3, "its name, and the press's"
    #? the address's own ask is the phone's Check, whose answer is what `launch` says; over the app it is a 401 or nothing
    ask = _flat(body(source, "private func askAddress() async -> Bool"))
    assert "server.addressText = sent let answered = await server.checkAddress()" in ask and "return answered" in ask
    over = _flat(body(source, "private func askOver() async -> Bool"))
    assert over.count("return true") == 1 and "where failure.answer?.status == 401 { return true }" in over
    assert "if case .signedOut = server.launch { return true }" in page and "if over { return server.signInOver != nil }" in page
    #? "answered" is never green over red words: a check that failed leaves the launch as the one before it had it
    assert "} else if addressSaid == nil, SignInGate.answered(" in page
    #? the address waits for a press it went out with
    assert ".disabled(busy)" in page and "private var busy: Bool { pressing || form.busy }" in page
    assert not re.search(r"\b(?:print|NSLog|os_log|Logger|debugPrint|dump)\b", everything)
    assert page.count("form.password") == page.count("$form.password") == 1, "the field's alone"


def test_a_check_begins_by_forgetting_what_the_launch_was():
    """ServerModel.check() says `.checking` before it asks, and the password rule stands on it: a check whose answer is dropped
    for a newer ask's returns saying nothing, and the press reads `launch` next. Left as it was, `.signedOut` from the address
    before would pass for this address having asked for a sign-in, and the name and password would go to it."""
    check = _flat(body(app_code()["Models/ServerModel.swift"], "func check() async"))
    assert check.index("launch = .checking") < check.index("asks += 1") < check.index("try await client.me()")
    assert check.count("guard asked == asks") == 2


def test_the_version_a_check_found_is_the_apple_tvs_to_say():
    """(T5) The one thing added to the phone's ServerModel, kept from the answer its Check always had: neither the phone nor the
    Mac reads it."""
    app = {name: code for name, code in app_code().items() if "answeredVersion" in code}
    assert list(app) == ["Models/ServerModel.swift"]
    assert [line.strip() for line in app["Models/ServerModel.swift"].splitlines() if "answeredVersion" in line] == [
        "private(set) var answeredVersion: String?", "answeredVersion = health.version"]
    assert "TVDot(words: TVWords.answered(server.answeredVersion))" in struct("TVSignIn")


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
UNDRAWN = {"across", "choices", "pageTop", "foot", "hero", "heroWords", "column", "columnWidth", "playAbove", "playBelow",
           "face", "faceGap", "nameAbove", "playUnder", "byline", "playCover", "playColumn", "playWidth", "byLine", "meterTop",
           "timesAbove", "keysTop", "whole", "quietSide", "quietTop", "quietCover", "quietWords", "quietLine", "paneAbove",
           "paneBelow", "wordGap", "lyricWrap", "lyricBreak", "lyricAnchor", "quietColumn",
           "quietWidth", "quietSung", "quietGap", "quietDot", "quietFoot", "fieldAbove", "searchTiles", "searchAcross",
           "searchGap", "settings", "settingsGap", "settingsAbove", "saysAbove", "saysGap", "said", "sign", "signIn", "signAbove",
           "signTitle", "signLede", "signFirst", "signNext", "signButton", "signNote", "factGroup", "factWrap", "menuRows"}


def test_every_size_is_the_drawings():
    look = (IOS / "TV" / "TVLook.swift").read_text(encoding="utf-8")
    drawn, held, bare_sizes = _drawn(), 0, set()
    for line in look.splitlines():
        size = re.match(r"\s+(?:static let (\w+)(?:: CGFloat)?|case (\w+)) = (\d+(?:\.\d+)?)\b", line)
        if not size:
            continue
        named = re.search(r"// tv: (.+?) ([a-z-]+)(?: (\d))?$", line)
        if not named:
            bare_sizes.add(size[1] or size[2])
            continue
        selector, name, which = named.groups()
        lengths = [float(drawn[selector][name])] if name == "opacity" else _points(drawn[selector][name])
        assert which or len(lengths) == 1, f"{line.strip()}: which of {lengths}?"
        assert lengths[int(which or 1) - 1] == float(size[3]), f"{line.strip()}: {drawn[selector][name]}"
        held += 1
    assert bare_sizes == UNDRAWN and held >= 70, (bare_sizes ^ UNDRAWN, held)
    #? the one colour of its own
    edge = re.search(r"coverEdge = Color\(\.sRGB, red: (\d+) / 255, green: (\d+) / 255, blue: (\d+) / 255\)", look)
    assert "#%02x%02x%02x" % tuple(map(int, edge.groups())) == drawn[".cover"]["border-color"]


def test_no_words_are_under_23_points():
    """Read from a sofa (the drawings' own floor). tvOS's caption is 25 and its caption2, 23, the smallest it has."""
    sizes = re.findall(r"^\s+case \w+ = (\d+)", body(tv_code()["TVLook.swift"], "enum TVType"), re.M)
    assert len(sizes) == 10 and min(map(int, sizes)) == 23
    fonts = re.findall(r"\.font\(([^\n]*)\)", "".join(tv_code().values()))
    assert fonts and all(font.startswith(("TVType.", "Typeface.symbol(")) for font in fonts), fonts


def test_nothing_of_the_systems_focus_is_drawn():
    """No tilt, no lift and no card (App Design, 25 Dec): every button is in the TV's own style, the gates' too since T5."""
    for name, code in tv_code().items():
        #? VoiceOver's own actions are named by buttons that are never drawn
        drawn = _flat(code).replace("in Button(choice.words) { asked(choice) } }", "")
        for used in re.split(r"\bButton\b(?=[ (])", drawn)[1:]:
            assert ".buttonStyle(TVPlainStyle())" in used or ".buttonStyle(TVHoldStyle(" in used, (name, used[:80])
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
    assert said == [("TVAlbumPage.swift", "play.fill"), ("TVArtistPage.swift", "play.fill"), ("TVInfo.swift", "song_id"),
                    ("TVLook.swift", "person.fill"),
                    ("TVNowPlaying.swift", "shuffle"), ("TVNowPlaying.swift", "repeat.1"), ("TVNowPlaying.swift", "repeat"),
                    ("TVPlaylistPage.swift", "music.note.list"), ("TVPlaylistPage.swift", "play.fill"), ("TVSearch.swift", "magnifyingglass"),
                    ("TVSettings.swift", "CFBundleShortVersionString"), ("TVSettings.swift", "CFBundleVersion"),
                    # (T8) a background hold's name, which no screen shows
                    ("TVTopShelf.swift", "Top Shelf")]
    #? a button's words in Title Case, as the phone's are
    for name, code in tv_code().items():
        for words in re.findall(r"Button\(((?:[^(){}]|\([^()]*\))*)\) \{", code):
            assert ".titled" in words or "PlayerWords.playPause" in words or words in ("action: press", "action: wake", "choice.words", "thing: thing"), (name, words)
        for words in re.findall(r"\bTV(?:Word|Button|SettingsButton)\(words: ([^,()]*(?:\([^()]*\))?[^,()]*)[,)]", code):
            assert re.search(r"\.titled$|^PlayerWords\.playPause\(|^one\.title$|^words$", words), (name, words)


def test_the_top_shelfs_extension_knows_a_list_and_nothing_else():
    """(T8) The Home Screen is anybody's in the room: what draws on it has no session, no address, no name, and asks nothing."""
    extension = {path.name: bare(path.read_text(encoding="utf-8")) for path in sorted((IOS / "TVShelf").rglob("*")) if path.is_file()}
    shared = {path.name: bare(path.read_text(encoding="utf-8")) for path in sorted((IOS / SHELF).rglob("*")) if path.is_file()}
    assert list(extension) == ["ContentProvider.swift"] and list(shared) == ["TopShelf.swift"]
    #? compiled into the extension for itself: nothing but the system's, so no session store or client can come with it
    assert re.findall(r"^\s*(?:@\w+ )*import .+$", "".join(extension.values()), re.M) == ["import TVServices"]
    assert re.findall(r"^\s*(?:@\w+ )*import .+$", "".join(shared.values()), re.M) == ["import Foundation"]
    for word in ("URLSession", "URLRequest", "Keychain", "SecItem", "UserDefaults", "http", "session", "password", "Logger", "print("):
        assert word not in "".join(extension.values()) + "".join(shared.values()), word
    #? what an album on it is: an id, a name and a picture's file - and the list is only albums
    album = re.search(r"struct Album[^{]*\{(.*?)\n    \}", shared["TopShelf.swift"], re.S).group(1)
    assert re.findall(r"public let (\w+): ([\w?]+)", album) == [("id", "String"), ("name", "String"), ("picture", "String?")]
    assert re.findall(r"^    public let (\w+): (\S+)", shared["TopShelf.swift"], re.M) == [("format", "Int"), ("albums", "[Album]")]
    code = _flat(extension["ContentProvider.swift"])
    #? (SP-1, SP-7) Select's carries the album's page alone, Play's the one address that starts it
    assert code.count("Action = ") == 2 and "item.displayAction = TVTopShelfAction(url: address)" in code
    assert "guard let address = TopShelfAddress.of(album: album.id) else { return nil }" in code
    assert "item.playAction = TopShelfAddress.of(album: album.id, plays: true).map {" in code and code.count("plays:") == 1
    assert re.findall(r"screenScale\dx", code) == ["screenScale1x", "screenScale2x"] and code.count("setImageURL(picture, for:") == 2


def test_the_top_shelf_is_only_of_somebody_who_is_in_the_app():
    tv = tv_code()
    code = _flat(tv["TVTopShelf.swift"])
    #? the one rule, looked at as the app starts, at every change of the three it is made of, and as a list takes the last one's place
    assert "private var inTheApp: Bool { server.launch == .ready && server.signInOver == nil && server.me != nil }" in code
    assert "server.whenPersonChanges { [weak self] in self?.remove() } watch() if !shown || !inTheApp { remove() }" in code
    watch = code[code.index("func watch()"):code.index("func remove()")]
    assert all(f"_ = server.{name}" in watch for name in ("launch", "me", "signInOver")) and "if !self.inTheApp { self.remove() }" in watch
    assert "self.put(played) } self.watch()" in watch
    put = code[code.index("func put("):]
    #? (ruling 29) another format's list goes, its covers with it, before any cover here is taken for this build's
    assert put.index("folder.clearUnread()") < put.index("folder.holds(")
    #? nothing awaited between that look and the list's one move
    swap = put[put.index("guard mine == turn, inTheApp"):put.index("private enum Cover")]
    assert "await" not in swap and "folder.write(shelf, new: new)" in swap
    #? first of all that hears of another person
    start = _flat(tv["TVApp.swift"])
    assert start.index("TVTopShelf(server: server") < start.index("PlayerModel(server: server")
    assert "whenPersonChanges" not in start[:start.index("TVTopShelf(server: server")]
    #? it asks for covers, and Home's own ask as the app is left - nothing else, and says nothing to any log
    assert re.findall(r"client\.(\w+)\(", code) == ["cover"] and code.count("home.ask()") == 1
    left = code[code.index("func left()"):code.index("private var inTheApp")]
    #? with no list there (one turned on again, a cover that didn't come) what Home holds is tried once more
    assert "guard let folder, shown, let home, inTheApp else { return } if writing == nil, folder.read() == nil { put(home.played) } let asks = home.playedSince && reachability.online" in left
    #? (the review) a list being written is finished under the same hold, asked for or not, and the hold always ends
    assert left.endswith("guard asks || writing != nil else { return } let hold = BackgroundHold(named: \" \") Task { if asks "
                         "{ await home.ask() } while let now = writing { await now.value } hold.end() } } "), left
    assert "writing = Task { defer { if mine == turn { writing = nil } }" in put and "if writing != nil, wanted == making { return }" in put
    #? the covers that came are the person's: gone with their list
    gone = code[code.index("func remove()"):code.index("func put(")]
    assert "turn += 1 writing?.cancel() writing = nil making = [] come = [:]" in gone
    #? the same person again has it back of what Home holds, which another's coming has emptied (TVHomeModel.reset)
    assert "else if self.folder?.read() == nil, let played = self.home?.played, !played.isEmpty { self.put(played) }" in watch
    assert not re.search(r"\bprint\(|Logger|os_log|EngineLog", code)
    assert _flat(tv["TVScreen.swift"]).count("shelf.left()") == 1


def test_nothing_is_written_for_the_home_screen_while_its_row_is_off():
    """(App Design, 27 Dec: amends ruling 19) The one way to a list is `put`, which stops first at the switch; and off takes away the one
    there is, and whatever is being written of the next."""
    code = _flat(tv_code()["TVTopShelf.swift"])
    put = code[code.index("func put("):]
    assert put.startswith("func put(_ played: [IndexAlbum]) { guard let folder, shown, inTheApp, let client = server.client else { return }")
    assert code.count(".write(") == 1 == put.count("folder.write(")
    assert code.count("writing = Task") == 1 == put.count("writing = Task")
    assert ("func show(_ on: Bool) { shown = on UserDefaults.standard.set(TVHomeScreenRow.stored(on), forKey: TVHomeScreenRow.storageKey) "
            "if on { put(home?.played ?? []) } else { remove() } }") in code
    assert code.count("shown = ") == 2, "kept, and turned"
    gone = code[code.index("func remove()"):code.index("func put(")]
    assert "folder.remove() if drawn { TVTopShelfContentProvider.topShelfContentDidChange() }" in gone and "shown" not in gone
    #? as deadwax leaves the front nothing is asked for a row there isn't
    assert code[code.index("func left()"):].startswith("func left() { guard let folder, shown,")
    settings = struct("TVSettings")
    assert "case .homeScreen: shelf.show(!shelf.shown) Notice.announce(shelf.shown ? TVWords.on : TVWords.off)" in settings
    assert set(re.findall(r"\bshelf\.(\w+)", settings)) == {"show", "shown"}
    #? the one there is, handed down: without it Settings would end the app as it opened
    assert "TVScreen(shelf: shelf)" in _flat(tv_code()["TVApp.swift"]) and ".environment(shelf)" in tv_code()["TVApp.swift"]
    #? the TV's, not the person's: nothing that hears of another touches it
    assert "storageKey" not in "".join(text for name, text in tv_code().items() if name != "TVTopShelf.swift")


def test_an_album_pressed_on_the_top_shelf_is_opened():
    tv = tv_code()
    screen, navigation = _flat(tv["TVScreen.swift"]), _flat(tv["TVNavigation.swift"])
    #? (SP-2) any app may open an address: it starts an album only if deadwax left it on the row, and opens its page if not
    assert ("guard let album = TopShelfAddress.album(in: url) else { return } open(press.pressed(album.id, plays: album.plays && shelf.has(album.id), "
            "in: place, at: Monotonic.seconds()))") in screen
    assert ("func has(_ album: String) -> Bool { folder?.read()?.albums.contains { (one: TopShelf.Album) -> Bool in one.id == album } ?? false }"
            ) in _flat(tv["TVTopShelf.swift"])
    assert screen.count(".onOpenURL") == 1 and not [name for name, code in tv.items() if "onOpenURL" in code and name != "TVScreen.swift"]
    opened = navigation[navigation.index("func openFromShelf"):navigation.index("func leave(")]
    #? the pages alone: no player in reach of it
    assert "pages = [.album(album)]" in opened and "player" not in opened and "play" not in opened
    assert ("private func open(_ pressed: TopShelfPress.Pressed?) { guard let pressed else { return } UIApplication.shared.sendAction("
            "#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) let known = home.album(pressed.album)") in screen
    assert "navigation.openFromShelf(known ?? AlbumRoute(id: pressed.album), pressed)" in screen
    #? whichever field the keyboard is up for, Search's or New Playlist's: told to nobody by name, it is whoever has it that hears
    fields = {name for name, code in tv.items() if re.search(r"\bTextField\(", code)}
    assert fields == {"TVNewPlaylistPage.swift", "TVSearch.swift", "TVSignIn.swift"}
    assert "resignFirstResponder" not in "".join(code for name, code in tv.items() if name != "TVScreen.swift")
    #? the scheme and the group, each said in two places that must agree - and the phone's and the Mac's open no address
    core = (IOS / SHELF / "TopShelf.swift").read_text(encoding="utf-8")
    info = plistlib.loads((IOS / "Config" / "Info-TV.plist").read_bytes())
    assert [f'public static let scheme = "{name}"' in core for kind in info["CFBundleURLTypes"] for name in kind["CFBundleURLSchemes"]] == [True]
    [group] = plistlib.loads((IOS / "Config" / "TV.entitlements").read_bytes())["com.apple.security.application-groups"]
    assert f'public static let group = "{group}"' in core
    for name in ("Info.plist", "Info-Mac.plist", "Info-TVShelf.plist"):
        assert "CFBundleURLTypes" not in plistlib.loads((IOS / "Config" / name).read_bytes()), name


def test_play_pressed_on_the_top_shelf_starts_the_album_from_its_page_or_not_at_all():
    """(SP-3 to SP-5) By the page's own Play, once its songs are in and within the press's 30 seconds. Let go by the page leaving the front
    (Back, another page, another person), by deadwax leaving it, and by a sign-in or anything else come in the app's place."""
    tv = tv_code()
    page, screen, navigation = _flat(struct("TVAlbumPage")), _flat(tv["TVScreen.swift"]), _flat(tv["TVNavigation.swift"])
    assert ("private var due: TopShelfPress.Pressed? { navigation.fromShelf?.album == route.id && !songs.isEmpty ? navigation.fromShelf : nil }"
            ) in page
    assert ".onChange(of: due, initial: true) { if due != nil { startFromShelf() } }" in page
    #? (the review) one failure isn't the end of it, nor a page left at the front with an old one: tried again while the press is good.
    #? (SP-11) each try a Task of its own: the album's songs start it, which cancels this one, and the bridge's answer would go with it
    assert (".task(id: navigation.fromShelf) { while let until = navigation.fromShelf?.until, songs.isEmpty, !model.gone, Monotonic.seconds() < until { "
            "if !reachability.online { reachability.tryNow() } else if model.failure != nil { await Task { await load() }.value } "
            "do { try await Task.sleep(for: .seconds(3)) } catch { return } } }") in page
    assert ("private func startFromShelf() { defer { navigation.fromShelf = nil } guard let until = navigation.fromShelf?.until, "
            "Monotonic.seconds() < until else { return } let on = player.isPlaying && player.queue.tracks.allSatisfy { (track: QueueTrack) -> Bool in "
            "track.albumId == route.id } if on { navigation.played(player) } else { play(at: 0) } }") in page
    assert "var pages: [AppRoute] = [] { didSet { if !atFront(fromShelf?.album) { fromShelf = nil } } }" in navigation
    opened = navigation[navigation.index("func openFromShelf"):navigation.index("func leave(")]
    #? the pages first: the press before it goes with them
    assert "if !atFront(album.id) { pages = [.album(album)] } fromShelf = pressed }" in opened
    assert ("private func atFront(_ album: String?) -> Bool { if case .album(let front)? = pages.last { front.id == album } else { false } }"
            ) in opened
    assert "pages = []" in navigation[navigation.index("func reset()"):]
    assert ".onChange(of: place) { _, now in if now != .app { navigation.fromShelf = nil } }" in screen
    assert "case .background: navigation.fromShelf = nil player.movedToBackground()" in screen
    #? nowhere else: the page is the one thing that starts it
    others = "".join(code for name, code in tv.items() if name not in {"TVAlbumPage.swift", "TVScreen.swift", "TVNavigation.swift"})
    assert "fromShelf" not in others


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
