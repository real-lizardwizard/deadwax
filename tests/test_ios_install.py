"""
The iPhone app's Mac-side scripts, checked on Linux (notes/ios.md):

  - ios/scripts/install_helper.py, what install.sh reads Apple's and GitHub's answers with: whether
    ios.yml passed on a commit, the teams Xcode knows (a free Personal Team first), the paired iPhones
    (iPads and unpaired phones left out, the one used last first), a provisioning profile's expiry,
    and a setting in an xcconfig;
  - ios/scripts/check_project.py, the project files read without Xcode: it passes on the tree as it
    is, and its old-style plist parser reads the real .pbxproj and refuses what isn't one.
"""

import importlib.util
import json
import plistlib
import time
from datetime import datetime, timezone
from pathlib import Path

import pytest

SCRIPTS = Path(__file__).resolve().parent.parent / "ios" / "scripts"


def load(name: str):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


helper = load("install_helper")
project = load("check_project")


def write(tmp_path: Path, name: str, data) -> str:
    path = tmp_path / name
    if isinstance(data, bytes):
        path.write_bytes(data)
    else:
        path.write_text(json.dumps(data) if not isinstance(data, str) else data, encoding="utf-8")
    return str(path)


# ----------------------------------------------------------------- CI

@pytest.mark.parametrize("runs, said", [
    ([{"status": "completed", "conclusion": "success", "html_url": "u"}], "success"),
    ([{"status": "completed", "conclusion": "failure", "html_url": "https://x/1"}], "failure https://x/1"),
    ([{"status": "completed", "conclusion": "cancelled", "html_url": "https://x/2"}], "failure https://x/2"),
    ([{"status": "in_progress", "conclusion": None, "html_url": "https://x/3"}], "running https://x/3"),
    ([], "none"),
])
def test_what_ci_said_about_the_commit(tmp_path, runs, said):
    assert helper.ci(write(tmp_path, "runs.json", {"total_count": len(runs), "workflow_runs": runs})) == said


def test_an_unreadable_answer_is_unknown(tmp_path):
    assert helper.ci(write(tmp_path, "runs.json", "<html>rate limited</html>")) == "unknown"
    assert helper.ci(str(tmp_path / "missing.json")) == "unknown"


# ----------------------------------------------------------------- teams

def test_the_free_personal_team_comes_first(tmp_path):
    prefs = {"IDEProvisioningTeamByIdentifier": {
        "acct-1": [{"teamID": "ZZ99ZZ99ZZ", "teamName": "Acme Ltd", "isFreeProvisioningTeam": False},
                   {"teamID": "AB12CD34EF", "teamName": "James Barnett (Personal Team)", "teamType": "Personal Team"}],
        "acct-2": [{"teamID": "not-an-id", "teamName": "broken"}]},
        "SomethingElse": b"\x00\x01"}
    path = write(tmp_path, "xcode.xml", plistlib.dumps(prefs))
    # the free one first, though "Acme" sorts before it by name
    assert helper.teams(path) == ["AB12CD34EF\tJames Barnett (Personal Team)\tfree", "ZZ99ZZ99ZZ\tAcme Ltd\tpaid"]


def test_older_xcodes_key_and_no_teams(tmp_path):
    old = {"IDEProvisioningTeams": {"me@example.com": [{"teamID": "QQ11QQ11QQ", "teamName": "Me", "isFreeProvisioningTeam": True}]}}
    assert helper.teams(write(tmp_path, "old.xml", plistlib.dumps(old))) == ["QQ11QQ11QQ\tMe\tfree"]
    assert helper.teams(write(tmp_path, "none.xml", plistlib.dumps({}))) == []
    assert helper.teams(write(tmp_path, "junk.xml", "not a plist")) == []


# ----------------------------------------------------------------- devices

DEVICES = {"info": {"outcome": "success"}, "result": {"devices": [
    {"identifier": "IPAD", "deviceProperties": {"name": "iPad"}, "hardwareProperties": {"platform": "iOS", "deviceType": "iPad"},
     "connectionProperties": {"pairingState": "paired"}},
    {"identifier": "MAC", "deviceProperties": {"name": "Mac"}, "hardwareProperties": {"platform": "macOS"}},
    {"identifier": "A", "deviceProperties": {"name": "James's iPhone", "osVersionNumber": "27.0"},
     "hardwareProperties": {"platform": "iOS", "deviceType": "iPhone"}, "connectionProperties": {"pairingState": "paired"}},
    {"identifier": "B", "deviceProperties": {"name": "Spare iPhone", "osVersionNumber": "26.4"},
     "hardwareProperties": {"platform": "iOS", "deviceType": "iPhone"}, "connectionProperties": {"pairingState": "paired"}},
    {"identifier": "C", "deviceProperties": {"name": "Unpaired"}, "hardwareProperties": {"platform": "iOS", "deviceType": "iPhone"},
     "connectionProperties": {"pairingState": "unpaired"}},
    {"identifier": "D", "deviceProperties": {"name": "Away iPhone", "osVersionNumber": "27.0"},
     "hardwareProperties": {"platform": "iOS", "deviceType": "iPhone"},
     "connectionProperties": {"pairingState": "paired", "tunnelState": "unavailable"}},
]}}


def test_paired_iphones_only_and_the_saved_one_first(tmp_path):
    path = write(tmp_path, "devices.json", DEVICES)
    assert helper.devices(path) == ["A\tJames's iPhone\t27.0", "B\tSpare iPhone\t26.4"]
    assert helper.devices(path, "Spare iPhone")[0] == "B\tSpare iPhone\t26.4"


def test_a_paired_iphone_out_of_reach_is_not_found(tmp_path):
    # paired once, but no cable and not on the network: not found, so install.sh says to connect it
    assert helper.devices(write(tmp_path, "devices.json", DEVICES), "Away iPhone")[0] == "A\tJames's iPhone\t27.0"
    reachable = {"pairingState": "paired", "tunnelState": "disconnected"}     # devicectl connects on demand
    one = {"result": {"devices": [
        {"identifier": "D", "deviceProperties": {"name": "Away iPhone"}, "hardwareProperties": {"platform": "iOS", "deviceType": "iPhone"},
         "connectionProperties": {"pairingState": "paired", "tunnelState": "unavailable"}}]}}
    assert helper.devices(write(tmp_path, "away.json", one)) == []
    one["result"]["devices"][0]["connectionProperties"] = reachable
    assert helper.devices(write(tmp_path, "near.json", one)) == ["D\tAway iPhone\t?"]


def choose_phone(tmp_path: Path, phones: list[str], saved: str, ask: int, answer: str = ""):
    """install.sh's own "Finding your iPhone" step, run alone: the phones in reach (devicectl's answer, as the helper
    gives it) and the one used last, with --yes (ask 0) or asked (ask 1, `answer` typed)."""
    import subprocess

    script = (SCRIPTS / "install.sh").read_text(encoding="utf-8")
    step = script[script.index('step "Finding your iPhone"'):script.index('step "Installing over the app')]
    step = step.replace('xcrun devicectl list devices --json-output "$scratch/devices.json" >/dev/null 2>&1 || true\n', "")
    step = step.replace('helper devices "$scratch/devices.json" "$saved" > "$scratch/phones" || true\n', "")
    config = tmp_path / "config"
    config.mkdir(exist_ok=True)
    (config / "device").write_text(saved + "\n" if saved else "", encoding="utf-8")
    (tmp_path / "phones").write_text("".join(p + "\n" for p in phones), encoding="utf-8")
    prelude = (f'say() {{ printf "%s\\n" "$*"; }}\nstep() {{ printf "== %s\\n" "$*"; }}\n'
               f'stop() {{ printf "Stopped: %s\\n" "$*" >&2; exit 1; }}\n'
               f'config={config}\nscratch={tmp_path}\nask={ask}\n')
    ran = subprocess.run(["bash", "-c", prelude + step + '\necho "chose $device $phone"'], input=answer,
                         capture_output=True, text=True, timeout=20)
    return ran, (config / "device").read_text(encoding="utf-8").strip()


ANOLE = "00008150-001670913605401C\tGreen Anole\t27.2"
SECOND = "00008150-001A35D83439401C\t*^_\\|~\t27.2"


def test_with_yes_the_iphone_asked_for_out_of_reach_stops_rather_than_another(tmp_path):
    # 23 Nov: the second phone named, only Green Anole in reach - the install went to Green Anole and said it had
    ran, device = choose_phone(tmp_path, [ANOLE], "*^_\\|~", ask=0)
    assert ran.returncode == 1
    assert "*^_\\|~ isn't in reach now, so nothing was installed" in ran.stderr
    assert "In reach: Green Anole." in ran.stderr
    assert "chose" not in ran.stdout
    assert device == "*^_\\|~"                     # the phone asked for stays the one asked for
    # in reach, it's the one chosen
    ran, device = choose_phone(tmp_path, [SECOND, ANOLE], "*^_\\|~", ask=0)
    assert ran.returncode == 0 and "chose 00008150-001A35D83439401C *^_\\|~" in ran.stdout
    # none named yet (a first run): the one in reach, as before
    ran, device = choose_phone(tmp_path, [ANOLE], "", ask=0)
    assert ran.returncode == 0 and "chose 00008150-001670913605401C Green Anole" in ran.stdout and device == "Green Anole"


def test_asked_another_iphone_is_used_only_on_a_yes(tmp_path):
    ran, device = choose_phone(tmp_path, [ANOLE], "*^_\\|~", ask=1, answer="\n")
    assert ran.returncode == 1 and "Nothing installed: *^_\\|~ isn't in reach." in ran.stderr
    assert device == "*^_\\|~"
    ran, device = choose_phone(tmp_path, [ANOLE], "*^_\\|~", ask=1, answer="y\n")
    assert ran.returncode == 0 and "chose 00008150-001670913605401C Green Anole" in ran.stdout
    assert device == "Green Anole"


def test_no_devices_answer_is_no_phones(tmp_path):
    assert helper.devices(write(tmp_path, "empty.json", {"result": {"devices": []}})) == []
    assert helper.devices(write(tmp_path, "error.json", {"error": {"code": 1}})) == []
    assert helper.devices(str(tmp_path / "missing.json")) == []


# ----------------------------------------------------------------- the profile and settings

def test_the_install_runs_until(tmp_path, monkeypatch):
    monkeypatch.setenv("TZ", "Europe/London")
    time.tzset()
    try:
        profile = {"ExpirationDate": datetime(2026, 10, 30, 13, 2, tzinfo=timezone.utc), "Name": "x"}
        assert helper.expiry(write(tmp_path, "p.plist", plistlib.dumps(profile))) == "Fri 30 Oct, 13:02"
        summer = {"ExpirationDate": datetime(2026, 7, 3, 9, 0, tzinfo=timezone.utc)}
        assert helper.expiry(write(tmp_path, "s.plist", plistlib.dumps(summer))) == "Fri 3 Jul, 10:00"
        assert helper.expiry(write(tmp_path, "n.plist", plistlib.dumps({}))) == ""
    finally:
        monkeypatch.delenv("TZ")
        time.tzset()


def test_a_setting_in_an_xcconfig(tmp_path):
    path = write(tmp_path, "Base.xcconfig", "// a comment\nPRODUCT_BUNDLE_IDENTIFIER = io.x.y // the id\nMARKETING_VERSION=0.1\n")
    assert helper.setting(path, "PRODUCT_BUNDLE_IDENTIFIER") == "io.x.y"
    assert helper.setting(path, "MARKETING_VERSION") == "0.1"
    assert helper.setting(path, "DEVELOPMENT_TEAM") == ""
    real = str(SCRIPTS.parent / "Config" / "Base.xcconfig")
    assert helper.setting(real, "PRODUCT_BUNDLE_IDENTIFIER") == "net.lizardlounge.deadwax"
    assert helper.setting(real, "MARKETING_VERSION") == "0.13"
    assert helper.setting(real, "CURRENT_PROJECT_VERSION") == "13"


# ----------------------------------------------------------------- the project files

def test_the_project_files_check_out(capsys):
    assert project.main() == 0, capsys.readouterr().out


def test_an_eq_file_can_be_shared_to_deadwax_and_only_as_a_copy(tmp_path, monkeypatch):
    """eq.md 3.9: Info.plist offers deadwax for plain text, never as its default, and is handed a copy - each key the
    check requires, and each missing or wrong one named."""
    real = plistlib.loads((project.IOS / "Config" / "Info.plist").read_bytes())
    (tmp_path / "Config").mkdir()
    monkeypatch.setattr(project, "IOS", tmp_path)

    def problems(info):
        (tmp_path / "Config" / "Info.plist").write_bytes(plistlib.dumps(info))
        found = []
        project.check_info_plist(found)
        return [p for p in found if "document type" in p or "Documents" in p or "DocumentTypes" in p
                or "OpeningDocumentsInPlace" in p]

    assert problems(real) == []
    assert len(problems({k: v for k, v in real.items() if k != "CFBundleDocumentTypes"})) == 1
    assert len(problems({k: v for k, v in real.items() if k != "LSSupportsOpeningDocumentsInPlace"})) == 1
    owner = dict(real, CFBundleDocumentTypes=[dict(real["CFBundleDocumentTypes"][0], LSHandlerRank="Owner")])
    assert any("Alternate" in p for p in problems(owner))
    editor = dict(real, CFBundleDocumentTypes=[dict(real["CFBundleDocumentTypes"][0], CFBundleTypeRole="Editor")])
    assert any("Viewer" in p for p in problems(editor))
    in_place = dict(real, LSSupportsOpeningDocumentsInPlace=True)
    assert any("copy" in p for p in problems(in_place))


def test_your_library_may_run_in_the_background(tmp_path, monkeypatch):
    """app 0.9 (phase3-autodownload.md 2.9): UIBackgroundModes exactly audio, fetch, processing in that order (as
    ios.yml reads them), and BGTaskSchedulerPermittedIdentifiers exactly Core's two identifiers, in their order - each
    missing or wrong one named, and the identifiers read from LibraryBackground.swift itself."""
    real = plistlib.loads((project.IOS / "Config" / "Info.plist").read_bytes())
    swift = (project.IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "LibraryBackground.swift").read_text(encoding="utf-8")
    assert real["UIBackgroundModes"] == ["audio", "fetch", "processing"]
    assert real["BGTaskSchedulerPermittedIdentifiers"] == ["net.lizardlounge.deadwax.library",
                                                           "net.lizardlounge.deadwax.charging"]
    core = tmp_path / "DeadwaxKit" / "Sources" / "DeadwaxCore"
    core.mkdir(parents=True)
    (tmp_path / "Config").mkdir()
    monkeypatch.setattr(project, "IOS", tmp_path)

    def problems(info, source=swift):
        (tmp_path / "Config" / "Info.plist").write_bytes(plistlib.dumps(info))
        (core / "LibraryBackground.swift").write_text(source, encoding="utf-8")
        found = []
        project.check_info_plist(found)
        return [p for p in found if "Background" in p or "BGTask" in p]

    assert problems(real) == []
    for mode in ("fetch", "processing"):
        less = dict(real, UIBackgroundModes=[m for m in real["UIBackgroundModes"] if m != mode])
        assert any(f"no {mode}" in p for p in problems(less))
    for order in (["fetch", "audio", "processing"], ["audio", "processing", "fetch"],
                  ["audio", "fetch", "processing", "location"]):
        assert any("in that order" in p for p in problems(dict(real, UIBackgroundModes=order))), order
    assert any("no audio" in p for p in problems(dict(real, UIBackgroundModes=["fetch", "processing"])))
    one = dict(real, BGTaskSchedulerPermittedIdentifiers=["net.lizardlounge.deadwax.library"])
    assert any("never runs" in p for p in problems(one))
    assert any("never runs" in p for p in problems({k: v for k, v in real.items() if k != "BGTaskSchedulerPermittedIdentifiers"}))
    swapped = dict(real, BGTaskSchedulerPermittedIdentifiers=list(reversed(real["BGTaskSchedulerPermittedIdentifiers"])))
    assert any("never runs" in p for p in problems(swapped))
    # Core renamed without the plist: named
    renamed = swift.replace('"net.lizardlounge.deadwax.charging"', '"net.lizardlounge.deadwax.power"')
    assert any("never runs" in p for p in problems(real, renamed))
    assert any("bundle id" in p for p in problems(real, swift.replace('"net.lizardlounge.deadwax.library"', '"io.x.library"')))
    assert any("no chargingID" in p for p in problems(real, swift.replace("chargingID =", "chargerID =")))


def test_the_old_style_plist_parser():
    parsed = project.parse_openstep('// !$*UTF8*$!\n{ a = 1; /* c */ b = ( x, "y z", ); c = { d = "q\\"r"; }; }')
    assert parsed == {"a": "1", "b": ["x", "y z"], "c": {"d": 'q"r'}}
    for broken in ("{ a = 1 }", "{ a = ( x y ); }", "{ a = 1; } extra", "{ /* open"):
        with pytest.raises((project.OpenStepError, IndexError)):
            project.parse_openstep(broken)


# ----------------------------------------------------------------- install.sh, against stand-ins for Apple's tools

def fake_mac(tmp_path: Path):
    """A copy of ios/scripts and ios/Config in a git repo of its own, and stand-ins for xcodebuild,
    xcrun, defaults, plutil and curl that log what they are asked."""
    import shutil
    import subprocess
    import sys

    repo = tmp_path / "repo"
    shutil.copytree(SCRIPTS, repo / "ios" / "scripts", ignore=shutil.ignore_patterns("__pycache__"))
    shutil.copytree(SCRIPTS.parent / "Config", repo / "ios" / "Config",
                    ignore=shutil.ignore_patterns("Local.xcconfig", "device"))
    (repo / "ios" / "Deadwax.xcodeproj").mkdir(parents=True)
    (repo / "ios" / "Deadwax.xcodeproj" / "project.pbxproj").write_text("// !$*UTF8*$!\n{}\n", encoding="utf-8")
    git = ["git", "-C", str(repo), "-c", "user.name=t", "-c", "user.email=t@t"]
    subprocess.run(git[:3] + ["init", "-q"], check=True)
    subprocess.run(git + ["add", "ios/scripts", "ios/Deadwax.xcodeproj"], check=True)
    subprocess.run(git + ["commit", "-qm", "x"], check=True)

    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    calls = tmp_path / "calls"
    prefs = tmp_path / "xcode.plist"
    prefs.write_bytes(plistlib.dumps({"IDEProvisioningTeamByIdentifier": {"a": [
        {"teamID": "AB12CD34EF", "teamName": "James Barnett (Personal Team)", "isFreeProvisioningTeam": True}]}}))
    stubs = {
        "xcodebuild": f'echo "xcodebuild $*" >> {calls}\n'
                      'if [ "$1" = -version ]; then echo "Xcode 27.1"; echo "Build version 27B1"; fi',
        "xcrun": f'echo "xcrun $*" >> {calls}\n'
                 f'if [ "$1" = --find ] && [ "$2" = python3 ]; then echo {sys.executable}; exit 0; fi\nexit 1',
        "defaults": f'echo "defaults $*" >> {calls}\ncp {prefs} "$3"',
        "plutil": f'echo "plutil $*" >> {calls}\ncp "$5" "$4"',
        "curl": f'echo "curl $*" >> {calls}\nexit 7',
    }
    for name, body in stubs.items():
        (bin_dir / name).write_text("#!/bin/bash\n" + body + "\n", encoding="utf-8")
        (bin_dir / name).chmod(0o755)
    return repo, bin_dir, calls


def run_install(repo: Path, bin_dir: Path, tmp_path: Path, *args: str):
    import os
    import subprocess

    env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}", HOME=str(tmp_path), TMPDIR=str(tmp_path))
    env.pop("DEVELOPER_DIR", None)
    return subprocess.run(["bash", str(repo / "ios" / "scripts" / "install.sh"), *args], env=env,
                          capture_output=True, text=True, timeout=60)


def test_the_first_run_saves_the_team_and_stops_before_a_build(tmp_path):
    repo, bin_dir, calls = fake_mac(tmp_path)
    ran = run_install(repo, bin_dir, tmp_path, "--yes", "--no-pull")
    assert ran.returncode == 0, ran.stdout + ran.stderr
    assert "DEVELOPMENT_TEAM = AB12CD34EF" in (repo / "ios" / "Config" / "Local.xcconfig").read_text()
    assert "first install from Xcode" in ran.stdout
    # no build: a free team has no iPhone registered before Xcode's first install, so it could only fail
    assert not [line for line in calls.read_text().splitlines() if line.startswith("xcodebuild") and "build" in line.split()]


def test_a_team_xcode_wrote_into_the_project_is_named_before_the_pull(tmp_path):
    repo, bin_dir, calls = fake_mac(tmp_path)
    (repo / "ios" / "Config" / "Local.xcconfig").write_text("DEVELOPMENT_TEAM = AB12CD34EF\n", encoding="utf-8")
    pbxproj = repo / "ios" / "Deadwax.xcodeproj" / "project.pbxproj"
    pbxproj.write_text(pbxproj.read_text() + "// DEVELOPMENT_TEAM = AB12CD34EF;\n", encoding="utf-8")
    ran = run_install(repo, bin_dir, tmp_path, "--yes")
    assert ran.returncode == 1
    assert "git checkout ios/Deadwax.xcodeproj" in ran.stderr
    assert "Signing" in ran.stderr and "git pull couldn't" not in ran.stderr


# ----------------------------------------------------------------- the test album

def test_the_test_album_is_ten_flacs_of_beeps_at_known_times_and_a_tone_across_a_join(tmp_path):
    soundfile = pytest.importorskip("soundfile")
    import hashlib

    import numpy as np
    from mutagen.flac import FLAC

    album = load("make-test-album")
    assert album.crc8(b"123456789") == 0xF4 and album.crc16(b"123456789") == 0xFEE8     # FLAC's two CRCs
    assert album.main(["make-test-album.py", str(tmp_path)]) == 0
    files = sorted((tmp_path / "deadwax test" / "Start test (2026)").glob("*.flac"))
    assert [f.name[:2] for f in files] == ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10"]
    tone = []
    for n, path in enumerate(files, 1):
        samples, rate = soundfile.read(str(path), dtype="int16")
        tags = FLAC(str(path))
        assert rate == 44100 and samples.shape[1] == 2 and tags.info.bits_per_sample == 16
        assert tags["artist"] == ["deadwax test"] and tags["album"] == ["Start test"] and tags["date"] == ["2026"]
        assert tags["tracknumber"] == [str(n)] and tags["tracktotal"] == ["10"]
        assert tags.info.md5_signature == int(hashlib.md5(samples.astype("<i2").tobytes()).hexdigest(), 16)
        sound = np.flatnonzero(np.abs(samples[:, 0]) > 100) / rate
        if n <= 6:
            first = (0.0, 0.1, 0.2, 0.3, 0.5, 1.0)[n - 1]
            assert abs(sound[0] - first) < 0.005 and sound[-1] < first + 2.1     # three beeps, a second apart
            assert not samples[: int(first * rate)].any()                          # exact zeros before
        elif n >= 9:
            tone.append(samples[:, 0].astype(np.int64))
        else:
            assert abs(sound[0] - 1.0) < 0.005 and abs(sound[sound > 2][0] - 21.0) < 0.005
            quiet = samples[int(1.1 * rate):int(21 * rate)]
            assert not quiet.any() if n == 7 else 0 < np.abs(quiet).max() < 10
        assert np.abs(samples).max() <= round(32767 * 10 ** (-12 / 20)) + 1        # peak -12 dBFS
    # 9 and 10: one tone cut in two, so a gap or a dropped sample at the join is a click (check 5)
    first, second = tone
    join = len(first)
    assert abs(first[-1]) > 7000 and abs(second[0]) > 7000           # the join near a peak, not in silence
    assert first[0] == 0 and abs(second[-1]) < 100                   # faded in, faded out
    whole = np.concatenate([first, second])
    steady = np.abs(np.diff(whole[2 * 44100:8 * 44100], 2)).max()  # the tone's own curvature, mid-tone
    assert np.abs(np.diff(whole[join - 2:join + 2], 2)).max() <= steady   # the join is no different
    i = np.arange(join - 200, join + 200)
    expected = np.round(np.sin(2 * np.pi * 440 * i / 44100) * 10 ** (-12 / 20) * 32767)
    assert np.abs(whole[join - 200:join + 200] - expected).max() <= 1   # the very next sample of one tone


def test_the_verifiers_fixtures_are_the_scripts_and_libsndfile_hears_what_their_md5_says():
    """DeadwaxAudio's download verifier (notes/ios-specs/phase2-downloads.md 8.4) is tested on five small FLACs written by
    make-test-album.py's own encoder. Here they are made again (the committed bytes are the script's), and decoded by
    libsndfile - an independent decoder - so the Swift test's "matched" has a reference: the 16/44.1 and 24/96 files'
    sound hashes to their STREAMINFO MD5, the changed one's doesn't (though every frame decodes), and the last has none."""
    soundfile = pytest.importorskip("soundfile")
    import hashlib

    import numpy as np
    from mutagen.flac import FLAC

    album = load("make-test-album")
    made = album.verifier_fixtures()
    folder = SCRIPTS.parent / "DeadwaxKit" / "Tests" / "DeadwaxAudioTests" / "Fixtures" / "verifier"
    assert sorted(made) == sorted(p.name for p in folder.glob("*.flac"))
    for name, data in made.items():
        assert (folder / name).read_bytes() == data, f"{name} isn't what the script writes: run it again"
        info = FLAC(str(folder / name)).info
        samples, rate = soundfile.read(str(folder / name), dtype="int32")
        bits = info.bits_per_sample
        ints = samples >> (32 - bits)                        # libsndfile gives them left-justified in 32 bits
        width = (bits + 7) // 8
        packed = b"".join(int(v).to_bytes(width, "little", signed=True) for v in ints.reshape(-1))
        heard = int(hashlib.md5(packed).hexdigest(), 16)
        frames = album.LONG_FRAMES if name == "verify-16-44k-long.flac" else 3072
        assert rate == info.sample_rate and samples.shape == (frames, 2)
        if name.endswith("no-md5.flac"):
            assert info.md5_signature == 0
        elif "changed" in name:
            assert heard != info.md5_signature
            original = soundfile.read(str(folder / "verify-24-96k.flac"), dtype="int32")[0] >> 8
            assert int(np.count_nonzero(original != ints)) == 1     # one sample, and only one
        else:
            assert heard == info.md5_signature
        assert ints.min() == -(1 << (bits - 1)) and ints.max() == (1 << (bits - 1)) - 1   # both extremes, for the sign


def test_the_decks_fixtures_are_the_scripts_and_the_scrub_answer_the_servers():
    """The deck engine's window tests (notes/ios-specs/turntable.md 4.4, 4.5, 7.2) read FLACs make-test-album.py writes
    (--deck-fixtures) and a /scrub answer cut from one of them by the server's own src/flac_ranges.py
    (export-scrub-window.py). Here both are made again: the committed bytes are what the scripts write now - so a change
    to how deadwax cuts a window fails here until the answer is cut again and the phone's reader is held to it. And
    libsndfile, an independent decoder, hears the tones' file as the Swift seam test computes it."""
    album = load("make-test-album")
    made = album.deck_fixtures()
    folder = SCRIPTS.parent / "DeadwaxKit" / "Tests" / "DeadwaxAudioTests" / "Fixtures" / "deck"
    assert sorted([*made, "deck-44k-scrub.flac"]) == sorted(p.name for p in folder.glob("*.flac"))
    for name, data in made.items():
        assert (folder / name).read_bytes() == data, f"{name} isn't what the script writes: run it again"
    flac, about = load("export-scrub-window").answer()
    assert (folder / "deck-44k-scrub.flac").read_bytes() == flac, "the /scrub answer isn't deadwax's: run export-scrub-window.py"
    assert (folder / "deck-44k-scrub.json").read_text(encoding="utf-8") == about
    first, samples, rate = (int(part) for part in json.loads(about)["header"].split("/"))
    assert rate == 44100 and first <= int(1.8 * 44100) and first + samples == int(round(2.3 * 44100))

    soundfile = pytest.importorskip("soundfile")
    import numpy as np

    tones, rate = soundfile.read(str(folder / "deck-tones.flac"), dtype="float64")
    assert rate == 44100
    n = np.arange(int(1.7 * 44100), tones.shape[0])
    level = 10 ** (-12 / 20) * 32767 / 32768
    exact = level * sum(np.sin(2 * np.pi * f * n / 44100) for f in (1000, 5000, 12000))
    assert np.abs(tones[n, 0] - exact).max() <= 1 / 32768        # each sample its true value, rounded
    assert not tones[: int(1.7 * 44100)].any()
