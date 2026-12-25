"""
The Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): what the App's sources must hold for its target,
read as Swift reads them (tests/test_ios_no_web_app.py's reading: comments and string literals blanked).

  - The saved play queue is the phone's and the Mac's. Navidrome and deadwax keep one for each person, so a save from the
    TV would replace what the other two resume: a ResumeController, and the routes it asks through, are made in one place,
    past Core's Resume.follows(on:), which is false for the TV - and nothing else in the App names the queue's routes.
  - What tvOS answers another way is asked through Platform: where the app keeps its files (Application Support, and on
    the TV Caches, the one folder it may write), the battery, and the volume's free space.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_tv_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


mac = _load("test_ios_mac")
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
