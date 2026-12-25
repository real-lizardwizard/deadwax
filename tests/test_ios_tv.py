"""
The Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): what the App's sources must hold for its target,
read as Swift reads them (tests/test_ios_no_web_app.py's reading: comments and string literals blanked).

  - The saved play queue is the phone's and the Mac's. Navidrome and deadwax keep one for each person, so a save from the
    TV would replace what the other two resume: a ResumeController, and the routes it asks through, are made in one place,
    past Core's Resume.follows(on:), which is false for the TV - and nothing else in the App names the queue's routes.
  - What tvOS answers another way is asked through Platform: where the app keeps its files (Application Support, and on
    the TV Caches, the one folder it may write), the battery, and the volume's free space.
  - The target itself, DeadwaxTV: ios/scripts/check_project.py holds the project, its settings and the files it is given,
    and here each of its checks is shown to say so when that is broken.
"""

import importlib.util
import plistlib
import re
import shutil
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
    """ios/ copied - its project, its settings, the files the TV may take and its own, the package's manifest - with
    check_project.py pointed at the copy: a function that says what it finds there. The fonts and pictures by name alone
    (10 MB of them, once a case)."""
    def copied(source: str, to: str) -> None:
        if source.endswith((".ttf", ".png")):
            Path(to).touch()
        else:
            shutil.copy(source, to)

    for folder in ("App", "Config", "TV", "Deadwax.xcodeproj"):
        shutil.copytree(IOS / folder, tmp_path / folder, copy_function=copied, ignore=shutil.ignore_patterns(
            "Local.xcconfig", "device", "xcuserdata", ".DS_Store", "Mac", "Root", "Icon", "Turntable"))
    (tmp_path / "DeadwaxKit").mkdir()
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
    #? two resources of one name at the bundle's root
    (_write("TV/PrivacyInfo.xcprivacy", ""), "PrivacyInfo.xcprivacy twice in the TV's app (TV/PrivacyInfo.xcprivacy and App/PrivacyInfo.xcprivacy)"),
])
def test_a_target_that_drifted_is_said(tree, change, words):
    root, problems = tree
    change(root)
    found = problems()
    assert [p for p in found if words in p], (words, found)


def test_a_check_that_names_both_or_only_a_comment_is_let_be(tree):
    #? tvOS beside iOS, in either order; no iOS at all; a comment's; and a file the TV doesn't take
    root, problems = tree
    (root / "TV" / "New.swift").write_text(
        "// #available(iOS 26.0, *) is a trap here\nfunc f() {\n    if #available(tvOS 18.0, iOS 18.0, *) { }\n"
        "    if #available(tvOS 26.0, *) { }\n}\n", encoding="utf-8")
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
