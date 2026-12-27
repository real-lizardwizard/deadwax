"""
The iPhone app's Mac-side scripts, checked on Linux (notes/ios.md):

  - ios/scripts/install_helper.py, what install.sh reads Apple's and GitHub's answers with: whether
    ios.yml passed on a commit, the teams Xcode knows (a free Personal Team first), the paired iPhones
    (iPads and unpaired phones left out, the one used last first), a provisioning profile's expiry
    (with its year when it isn't within the next seven days), and a setting in an xcconfig; and
    (TestFlight, step 2) a profile and an app bundle in words, for testflight.sh --archive-only; and
    (14 Dec, testflight.sh --mac) sent.txt read per platform and a Mac's bundle in words;
  - ios/scripts/check_project.py, the project files read without Xcode: it passes on the tree as it
    is, and its old-style plist parser reads the real .pbxproj and refuses what isn't one; and
    (TestFlight, step 2) its icon catalog, Info.plist's icon name and encryption key, and privacy
    manifest rules, each broken in a copy and named.
"""

import importlib.util
import json
import plistlib
import re
import shutil
import struct
import time
import zlib
from datetime import datetime, timedelta, timezone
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
    """install.sh's "runs until": a seven-day profile's end as before, without its year; (TestFlight, step 2) with its
    year whenever the date isn't within the next seven days - a paid team's profile runs a year, and "Wed 8 Dec, 21:40"
    read as next week's (App Design's ruling, 8 Dec)."""
    monkeypatch.setenv("TZ", "Europe/London")
    time.tzset()
    try:
        profile = {"ExpirationDate": datetime(2026, 10, 30, 13, 2, tzinfo=timezone.utc), "Name": "x"}
        now = datetime(2026, 10, 23, 13, 2, tzinfo=timezone.utc)
        assert helper.expiry(write(tmp_path, "p.plist", plistlib.dumps(profile)), now) == "Fri 30 Oct, 13:02"
        summer = {"ExpirationDate": datetime(2026, 7, 3, 9, 0, tzinfo=timezone.utc)}
        june = datetime(2026, 6, 28, 9, 0, tzinfo=timezone.utc)
        assert helper.expiry(write(tmp_path, "s.plist", plistlib.dumps(summer)), june) == "Fri 3 Jul, 10:00"
        # a year off: the year
        paid = {"ExpirationDate": datetime(2027, 12, 8, 21, 40, tzinfo=timezone.utc)}
        made = datetime(2026, 12, 8, 21, 40, tzinfo=timezone.utc)
        assert helper.expiry(write(tmp_path, "y.plist", plistlib.dumps(paid)), made) == "Wed 8 Dec 2027, 21:40"
        # the seventh day's last minute is within; a minute past it, or a minute ago, isn't
        week = made + timedelta(days=7)
        assert helper.moment(week, made) == "Tue 15 Dec, 21:40"
        assert helper.moment(week + timedelta(minutes=1), made) == "Tue 15 Dec 2026, 21:41"
        assert helper.moment(made - timedelta(minutes=1), made) == "Tue 8 Dec 2026, 21:39"
        # plistlib's naive dates are UTC, for the date and for now
        assert helper.moment(datetime(2026, 12, 9, 12, 0), datetime(2026, 12, 8, 12, 0)) == "Wed 9 Dec, 12:00"
        # with no `now`, this moment's: a day off says no year, a year off says one
        soon = helper.expiry(write(tmp_path, "d.plist", plistlib.dumps(
            {"ExpirationDate": (datetime.now(timezone.utc) + timedelta(days=1)).replace(tzinfo=None)})))
        assert re.fullmatch(r"[A-Z][a-z]{2} \d{1,2} [A-Z][a-z]{2}, \d\d:\d\d", soon), soon
        later = helper.expiry(write(tmp_path, "l.plist", plistlib.dumps(
            {"ExpirationDate": (datetime.now(timezone.utc) + timedelta(days=365)).replace(tzinfo=None)})))
        assert re.fullmatch(r"[A-Z][a-z]{2} \d{1,2} [A-Z][a-z]{2} \d{4}, \d\d:\d\d", later), later
        assert helper.expiry(write(tmp_path, "n.plist", plistlib.dumps({}))) == ""
        assert helper.expiry(write(tmp_path, "t.plist", plistlib.dumps({"ExpirationDate": "soon"}))) == ""
        assert helper.expiry(str(tmp_path / "missing.plist")) == ""
    finally:
        monkeypatch.delenv("TZ")
        time.tzset()


def test_now_is_said_as_the_install_is(capsys):
    """testflight.sh's dates go through the same helper (App Design's ruling): this moment, so no year."""
    assert helper.main(["install_helper.py", "now"]) == 0
    said = capsys.readouterr().out.strip()
    assert re.fullmatch(r"[A-Z][a-z]{2} \d{1,2} [A-Z][a-z]{2}, \d\d:\d\d", said), said


def test_what_testflight_sent_is_read_back(tmp_path, capsys):
    """(TestFlight, the fix round's L1) sent.txt read back: the highest build sent for the version, as read, when the
    build isn't above it. Build numbers compare as Apple compares them - number by number, 13.10 above 13.9."""
    sent = tmp_path / "sent.txt"
    assert helper.sent_before(str(sent), "0.13", "13.5") == ""                  # nothing sent yet
    lines = ["0.13\t13.9\taaa\t2026-12-01 10:00 UTC", "not a line of the script's", "0.13\tbeta\tbbb\t-",
             "0.12\t13.400\tccc\t2026-11-01 10:00 UTC", "0.13\t13.7\tddd\t2026-12-02 10:00 UTC", ""]
    sent.write_text("\n".join(lines), encoding="utf-8")
    assert helper.sent_before(str(sent), "0.13", "13.10") == ""                 # above 13.9, as a number
    assert helper.sent_before(str(sent), "0.13", "13.9") == lines[0]            # the same build
    assert helper.sent_before(str(sent), "0.13", "13.8") == lines[0]            # below the highest, not just the last
    assert helper.sent_before(str(sent), "0.13", "12.50") == lines[0]
    assert helper.sent_before(str(sent), "0.12", "13.400") == lines[3]          # each version its own train
    assert helper.sent_before(str(sent), "0.14", "13.1") == ""
    assert helper.main(["install_helper.py", "sent", str(sent), "0.13", "13.9"]) == 0
    assert capsys.readouterr().out == lines[0] + "\n"


def test_each_send_its_own_version_still_only_rises(tmp_path):
    """(12 Dec, James: "every push says 0.13") each send's version is its own since, 0.13.<count>: the guard reads every
    send under Base.xcconfig's 0.13 - the lines before (0.13) and the ones since (0.13.<count>) - and no other version's."""
    assert helper.sent_under("0.13", "0.13") and helper.sent_under("0.13.1095", "0.13")
    for other in ("0.130", "0.13.", "0.13.x", "0.13.10.1", "0.14.1095", "0.1", "1.0.13"):
        assert not helper.sent_under(other, "0.13"), other
    sent = tmp_path / "sent.txt"
    lines = ["0.13\t13.1088\taaa\t2026-12-12 03:39 UTC", "0.13.1095\t13.1095\tbbb\t2026-12-12 10:00 UTC",
             "0.130\t13.5000\tccc\t2026-12-12 11:00 UTC", "0.12.9000\t13.9000\tddd\t2026-12-12 12:00 UTC"]
    sent.write_text("\n".join(lines[:1]) + "\n", encoding="utf-8")
    assert helper.sent_before(str(sent), "0.13", "13.1088") == lines[0]        # a line before 12 Dec counts as 0.13
    assert helper.sent_before(str(sent), "0.13", "13.1095") == ""
    sent.write_text("\n".join(lines) + "\n", encoding="utf-8")
    assert helper.sent_before(str(sent), "0.13", "13.1095") == lines[1]        # sent as 0.13.1095: the same build
    assert helper.sent_before(str(sent), "0.13", "13.1090") == lines[1]        # below it
    assert helper.sent_before(str(sent), "0.13", "13.1096") == ""              # 0.130's and 0.12.9000's don't count
    assert helper.sent_before(str(sent), "0.12", "13.8999") == lines[3]        # 0.12's sends are 0.12's


def test_a_profile_and_a_bundle_in_words(tmp_path):
    """(TestFlight, step 2) testflight.sh --archive-only's report: a profile in one line (development or distribution,
    its team, its end with the helper's year rule) and a bundle's Info.plist keys, files and privacy reasons."""
    made = datetime(2026, 12, 8, 12, 0, tzinfo=timezone.utc)
    development = {"Name": "iOS Team Provisioning Profile: net.lizardlounge.deadwax", "TeamIdentifier": ["AB12CD34EF"],
                   "ExpirationDate": datetime(2027, 12, 8, 12, 0), "Entitlements": {"get-task-allow": True}}
    line = helper.profile(write(tmp_path, "d.plist", plistlib.dumps(development)), made)
    assert line.startswith("iOS Team Provisioning Profile: net.lizardlounge.deadwax - development, team AB12CD34EF, "
                           "runs until ") and "2027" in line
    distribution = dict(development, Name="iOS App Store", Entitlements={"get-task-allow": False})
    assert " - distribution, team AB12CD34EF" in helper.profile(write(tmp_path, "s.plist", plistlib.dumps(distribution)), made)
    assert helper.profile(str(tmp_path / "missing.plist")) == ""

    app = tmp_path / "Deadwax.app"
    app.mkdir()
    (app / "Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIdentifier": "net.lizardlounge.deadwax", "CFBundleVersion": "13.2345", "CFBundleIconName": "AppIcon",
        "ITSAppUsesNonExemptEncryption": False, "UIDeviceFamily": [1],
        "CFBundleIcons": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon60x60"], "CFBundleIconName": "AppIcon"}}}))
    (app / "Assets.car").write_bytes(b"x" * 10)
    (app / "AppIcon60x60@2x.png").write_bytes(b"x" * 3)
    (app / "Deadwax").write_bytes(b"x")
    lines = helper.bundle(str(app))
    assert "  CFBundleVersion                   13.2345" in lines
    assert "  ITSAppUsesNonExemptEncryption     NO" in lines
    assert "  CFBundleShortVersionString        (none)" in lines
    assert "  CFBundleIcons (its primary icon)  CFBundleIconName AppIcon; CFBundleIconFiles AppIcon60x60" in lines
    assert "  Assets.car                        10 bytes" in lines and "  AppIcon60x60@2x.png               3 bytes" in lines
    assert "  PrivacyInfo.xcprivacy             MISSING" in lines
    assert not any("Deadwax " in line for line in lines)            # the executable isn't one an upload looks for
    shutil.copy(project.IOS / "App" / "PrivacyInfo.xcprivacy", app)
    lines = helper.bundle(str(app))
    assert "  SystemBootTime                    35F9.1, 3D61.1" in lines and not any("MISSING" in line for line in lines)
    assert helper.bundle(str(tmp_path / "nothing.app"))[0].startswith("its Info.plist couldn't be read")


def test_each_platform_its_own_record(tmp_path, capsys):
    """(14 Dec, testflight.sh --mac) sent.txt's fifth column: a row with none is the iPhone's (every row before), one
    ending macos the Mac's. The iPhone's guard reads its own rows under the version, as before; the Mac's every Mac row
    whatever its version (Apple: a Mac app's builds rise across all its versions), and (24 Dec, --tv) the Apple TV's, tvos,
    the same; any other fifth column is nobody's."""
    sent = tmp_path / "sent.txt"
    lines = ["0.13\t13.1088\taaa\t2026-12-12 03:39 UTC",                        # four columns: the iPhone's
             "0.13.1095\t13.1095\tbbb\t2026-12-12 10:00 UTC",                   # the iPhone's
             "0.13.1100\t13.1100\tccc\t2026-12-15 10:00 UTC\tmacos",            # the Mac's
             "0.12.2000\t13.2000\tddd\t2026-12-15 11:00 UTC\tmacos",            # the Mac's, under another version
             "0.13.3000\t13.3000\teee\t2026-12-15 12:00 UTC\ttvos",             # (24 Dec) the Apple TV's
             "0.13.4000\t13.4000\tfff\t2026-12-15 13:00 UTC\tvisionos"]         # not one of the script's
    sent.write_text("\n".join(lines) + "\n", encoding="utf-8")
    # the iPhone's: its own rows alone - the Mac's above them never stop it
    assert helper.sent_before(str(sent), "0.13", "13.1096") == ""
    assert helper.sent_before(str(sent), "0.13", "13.1095") == lines[1]
    assert helper.sent_before(str(sent), "0.13", "13.1000") == lines[1]
    # the Mac's: its own rows under any version - the iPhone's never stop it
    assert helper.sent_before(str(sent), "0.13", "13.2001", "macos") == ""
    assert helper.sent_before(str(sent), "0.13", "13.2000", "macos") == lines[3]
    assert helper.sent_before(str(sent), "0.13", "13.1100", "macos") == lines[3]
    assert helper.sent_before(str(sent), "0.14", "13.1500", "macos") == lines[3]
    sent.write_text("\n".join(lines[:3]) + "\n", encoding="utf-8")
    assert helper.sent_before(str(sent), "0.13", "13.1100", "macos") == lines[2]      # the same build
    assert helper.sent_before(str(sent), "0.13", "13.1101", "macos") == ""
    # build 0 is below any: testflight.sh's "has a Mac build been sent at all" (the first send's sentence)
    assert helper.sent_before(str(sent), "0.13", "0", "macos") == lines[2]
    sent.write_text("\n".join(lines[:2] + lines[4:]) + "\n", encoding="utf-8")
    assert helper.sent_before(str(sent), "0.13", "0", "macos") == ""
    assert helper.sent_before(str(sent), "0.13", "13.1096") == ""                     # tvos's 13.3000 isn't the iPhone's
    # the Apple TV's: its own rows under any version, and none of the others'
    sent.write_text("\n".join(lines) + "\n", encoding="utf-8")
    assert helper.sent_before(str(sent), "0.14", "13.3000", "tvos") == lines[4]
    assert helper.sent_before(str(sent), "0.12", "0", "tvos") == lines[4]
    assert helper.sent_before(str(sent), "0.13", "13.3001", "tvos") == ""              # visionos's 13.4000 is nobody's
    assert helper.sent_before(str(sent), "0.13", "13.2001", "macos") == ""             # tvos's isn't the Mac's
    sent.write_text("\n".join(lines[:4]) + "\n", encoding="utf-8")
    assert helper.sent_before(str(sent), "0.13", "0", "tvos") == ""
    # from the command line: a fifth argument, macos or tvos alone
    sent.write_text("\n".join(lines) + "\n", encoding="utf-8")
    assert helper.main(["install_helper.py", "sent", str(sent), "0.13", "13.2000", "macos"]) == 0
    assert capsys.readouterr().out == lines[3] + "\n"
    assert helper.main(["install_helper.py", "sent", str(sent), "0.13", "13.2000", "tvos"]) == 0
    assert capsys.readouterr().out == lines[4] + "\n"
    assert helper.main(["install_helper.py", "sent", str(sent), "0.13", "13.1", "ios"]) == 2
    assert helper.main(["install_helper.py", "sent", str(sent), "0.13", "13.1", "macos", "x"]) == 2


def test_a_mac_bundle_in_words(tmp_path):
    """(14 Dec, testflight.sh --mac --archive-only) a Mac's bundle where it keeps things: Contents/Info.plist, with the
    Mac's keys too; Assets.car, the icns and the privacy manifest in Contents/Resources, a profile in Contents - the
    Mac's icon compiled from the catalog, as the phone's (Assets.car), with the icns actool writes beside it."""
    app = tmp_path / "Deadwax.app"
    resources = app / "Contents" / "Resources"
    resources.mkdir(parents=True)
    (app / "Contents" / "Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIdentifier": "net.lizardlounge.deadwax", "CFBundleVersion": "13.2345", "CFBundleIconFile": "AppIcon",
        "CFBundleIconName": "AppIcon", "LSMinimumSystemVersion": "14.0",
        "LSApplicationCategoryType": "public.app-category.music", "CFBundleSupportedPlatforms": ["MacOSX"],
        "ITSAppUsesNonExemptEncryption": False}))
    (resources / "AppIcon.icns").write_bytes(b"x" * 7)
    lines = helper.bundle(str(app))
    for key, value in (("LSMinimumSystemVersion", "14.0"), ("LSApplicationCategoryType", "public.app-category.music"),
                       ("CFBundleIconFile", "AppIcon"), ("CFBundleSupportedPlatforms", "MacOSX"),
                       ("CFBundleIconName", "AppIcon"), ("CFBundleVersion", "13.2345"),
                       ("AppIcon.icns", "7 bytes"), ("Assets.car", "MISSING"), ("PrivacyInfo.xcprivacy", "MISSING")):
        assert f"  {key:<34}{value}" in lines, key
    assert "In Contents and Contents/Resources:" in lines
    shutil.copy(project.IOS / "App" / "PrivacyInfo.xcprivacy", resources)
    (resources / "Assets.car").write_bytes(b"c")
    (app / "Contents" / "embedded.provisionprofile").write_bytes(b"p" * 4)
    lines = helper.bundle(str(app))
    assert f"  {'embedded.provisionprofile':<34}4 bytes" in lines and f"  {'SystemBootTime':<34}35F9.1, 3D61.1" in lines
    assert f"  {'Assets.car':<34}1 bytes" in lines and not any("MISSING" in line for line in lines)
    # (14 Dec) the icns actool writes for the Dock and Finder: said missing when it isn't there
    (resources / "AppIcon.icns").unlink()
    assert f"  {'AppIcon.icns':<34}MISSING" in helper.bundle(str(app))
    # the iPhone's bundle keeps its own keys and heading
    phone = tmp_path / "Phone.app"
    phone.mkdir()
    (phone / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": "net.lizardlounge.deadwax"}))
    lines = helper.bundle(str(phone))
    assert "At the bundle's root:" in lines and not any("LSMinimumSystemVersion" in line for line in lines)
    assert f"  {'Assets.car':<34}MISSING" in lines and not any("AppIcon.icns" in line for line in lines)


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


# (TestFlight, step 2) the icon catalog, Info.plist's keys for an upload, and the privacy manifest

def png(width: int, height: int, colour: int = 2, bits: int = 8, extra: bytes = b"") -> bytes:
    """A small PNG of one colour: RGB (2) or RGBA (6), and any extra chunks before its data."""
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    pixel = bytes((18, 16, 22, 255)[:3 if colour == 2 else 4])
    rows = b"".join(b"\x00" + pixel * width for _ in range(height))
    header = struct.pack(">IIBBBBB", width, height, bits, colour, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + extra + chunk(b"IDAT", zlib.compress(rows))
            + chunk(b"IEND", b""))


@pytest.fixture
def catalog(tmp_path, monkeypatch):
    """ios/App/Icon copied, with check_project.py pointed at the copy: the catalog's folder."""
    shutil.copytree(project.IOS / "App" / "Icon", tmp_path / "App" / "Icon", copy_function=shutil.copy)  # fresh times
    monkeypatch.setattr(project, "IOS", tmp_path)
    return tmp_path / "App" / "Icon" / "Assets.xcassets"


def catalog_problems() -> list:
    found: list = []
    project.check_catalog(found)
    return found


def test_the_icon_is_one_catalog_of_one_opaque_1024(catalog):
    assert catalog_problems() == []
    image = catalog / "AppIcon.appiconset" / "AppIcon-1024.png"
    assert project.png_size(image.read_bytes()) == (1024, 1024, 2) and not project.png_chunk(image.read_bytes(), b"tRNS")
    # make-icon.py's catalog, as Xcode writes one: its Contents.json and the icon set's - the phone's entry as it was
    # (TestFlight, step 2), then (14 Dec) the Mac's ten, 16 to 512 points at 1x and 2x
    assert json.loads((catalog / "Contents.json").read_text()) == {"info": {"author": "xcode", "version": 1}}
    images = json.loads((catalog / "AppIcon.appiconset" / "Contents.json").read_text())["images"]
    assert images[0] == {"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}
    assert [(i["idiom"], i["size"], i["scale"]) for i in images[1:]] == [
        ("mac", f"{points}x{points}", scale) for points in (16, 32, 128, 256, 512) for scale in ("1x", "2x")]
    assert [i["filename"] for i in images[1:]] == [name for name, _, _ in project.MAC_IMAGES]
    original = image.read_bytes()
    for data, words in ((png(1024, 1024, colour=6), "colour type 6"),             # an alpha channel: Apple refuses it
                        (png(1024, 1024, extra=b"\x00\x00\x00\x06tRNS" + b"\x00" * 10), "with a tRNS chunk"),
                        (png(512, 512), "is 512x512"),
                        (png(1024, 1024, bits=16), "16 bits"),
                        (b"not a png", "isn't a PNG")):
        image.write_bytes(data)
        found = catalog_problems()
        assert len(found) == 1 and words in found[0], (words, found)
    image.write_bytes(original)
    assert catalog_problems() == []


def test_the_catalog_holds_the_icon_alone(catalog):
    icon_set = catalog / "AppIcon.appiconset"
    # another image in the set, another set, another catalog
    (icon_set / "AppIcon-512.png").write_bytes(png(512, 512))
    assert any("holds" in p and "AppIcon-512.png" in p for p in catalog_problems())
    (icon_set / "AppIcon-512.png").unlink()
    (catalog / "Accent.colorset").mkdir()
    (catalog / "Accent.colorset" / "Contents.json").write_text("{}", encoding="utf-8")
    assert any("Accent.colorset/Contents.json" in p for p in catalog_problems())
    shutil.rmtree(catalog / "Accent.colorset")
    (catalog.parent.parent / "Other.xcassets").mkdir()
    assert any("the asset catalogs under ios/ are ['App/Icon/Assets.xcassets', 'App/Other.xcassets']" in p
               for p in catalog_problems())
    (catalog.parent.parent / "Other.xcassets").rmdir()
    assert catalog_problems() == []
    # the set's Contents.json naming another size, or the catalog's another author
    contents = icon_set / "Contents.json"
    original = contents.read_text()
    contents.write_text(original.replace('"1024x1024"', '"512x512"'), encoding="utf-8")
    assert any("AppIcon.appiconset/Contents.json is" in p for p in catalog_problems())
    contents.write_text("{", encoding="utf-8")
    assert any("can't be read" in p for p in catalog_problems())
    contents.write_text(original, encoding="utf-8")
    (catalog / "Contents.json").write_text('{"info": {"author": "someone", "version": 1}}', encoding="utf-8")
    assert any("Assets.xcassets/Contents.json is" in p for p in catalog_problems())
    shutil.rmtree(catalog)
    assert any("are [], not" in p for p in catalog_problems())


def test_the_catalog_is_make_icons(tmp_path, monkeypatch):
    """make-icon.py run into a folder of its own writes what is committed: the catalog's two Contents.json exactly, and
    on a Mac (where it is run) the phone's 1024 and (14 Dec) the Mac's ten byte for byte - and no icns, which actool
    writes from the catalog (its one producer). Elsewhere another libm's sin and cos, or another zlib, may move a
    pixel's last bit or the compressed bytes, so each PNG's pixels are held within 1."""
    pytest.importorskip("numpy")
    import sys

    icon = load("make-icon")
    monkeypatch.setattr(icon, "OUT", tmp_path)
    monkeypatch.setattr(icon, "CATALOG", tmp_path / "Assets.xcassets")
    assert icon.main() == 0
    made = sorted(path.relative_to(tmp_path).as_posix() for path in tmp_path.rglob("*") if path.is_file())
    assert made == sorted(["Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png",
                           "Assets.xcassets/AppIcon.appiconset/Contents.json", "Assets.xcassets/Contents.json"]
                          + [f"Assets.xcassets/AppIcon.appiconset/{name}" for name, _, _ in project.MAC_IMAGES])
    assert [(name, points, scale) for name, points, scale in icon.MAC_IMAGES] == project.MAC_IMAGES

    def pixels(data: bytes) -> bytes:
        at, chunks = 8, []
        while at + 8 <= len(data):
            length = struct.unpack(">I", data[at:at + 4])[0]
            if data[at + 4:at + 8] == b"IDAT":
                chunks.append(data[at + 8:at + 8 + length])
            at += 12 + length
        return zlib.decompress(b"".join(chunks))

    def close(mine: bytes, held: bytes) -> bool:
        a, b = pixels(mine), pixels(held)
        return project.png_size(mine) == project.png_size(held) and len(a) == len(b) and \
            max((abs(x - y) for x, y in zip(a, b)), default=0) <= 1

    for name in made:
        mine, held = (tmp_path / name).read_bytes(), (project.IOS / "App" / "Icon" / name).read_bytes()
        if name.endswith(".json") or sys.platform == "darwin":
            assert mine == held, name
        else:
            assert close(mine, held), name


def test_no_loose_icon_beside_actools(catalog):
    """A loose PNG of a name actool writes lands where actool's does - measured 8 Dec: actool's overwrote it, unwarned.
    (14 Dec) So does a loose icns, anywhere in App/: actool writes the Mac's AppIcon.icns from the catalog."""
    for name in ("AppIcon60x60@2x.png", "AppIcon60x60@3x.png", "AppIcon76x76@2x~ipad.png", "AppIcon83.5x83.5@2x~ipad.png"):
        loose = catalog.parent / name
        loose.write_bytes(png(120, 120))
        found = catalog_problems()
        assert len(found) == 1 and f"App/Icon/{name}: a loose icon PNG" in found[0], (name, found)
        loose.unlink()
    (catalog.parent / "AppIconography.png").write_bytes(png(8, 8))            # not a name actool writes
    assert catalog_problems() == []
    for place in (catalog.parent / "AppIcon.icns", catalog.parent.parent / "Other.icns"):
        place.write_bytes(b"icns")
        found = catalog_problems()
        assert len(found) == 1 and f"{place.relative_to(project.IOS)}: a loose icns" in found[0], (place, found)
        place.unlink()
    assert not list((SCRIPTS.parent / "App").rglob("*.icns")), "the loose icns is gone: actool's is the Mac's"


@pytest.mark.parametrize("change, words", [
    (lambda i: i.pop("CFBundleIconName"), "CFBundleIconName is None, not 'AppIcon'"),
    (lambda i: i.update(CFBundleIconName="Icon"), "CFBundleIconName is 'Icon', not 'AppIcon'"),
    (lambda i: i.pop("ITSAppUsesNonExemptEncryption"), "ITSAppUsesNonExemptEncryption isn't NO"),
    (lambda i: i.update(ITSAppUsesNonExemptEncryption=True), "ITSAppUsesNonExemptEncryption isn't NO"),
    (lambda i: i["CFBundleIcons"]["CFBundlePrimaryIcon"].update(CFBundleIconFiles=["AppIcon60x60", "AppIcon76x76"]),
     "CFBundleIconFiles is ['AppIcon60x60', 'AppIcon76x76'], not ['AppIcon60x60']"),
    (lambda i: i.pop("CFBundleIcons"), "CFBundleIconFiles is [], not ['AppIcon60x60']"),
    (lambda i: i.update(UILaunchStoryboardName="Launch"), "UILaunchStoryboardName names a storyboard"),
])
def test_info_plist_names_the_catalogs_icon_and_says_no_to_encryption(tmp_path, monkeypatch, change, words):
    real = plistlib.loads((project.IOS / "Config" / "Info.plist").read_bytes())
    assert real["CFBundleIconName"] == "AppIcon" and real["ITSAppUsesNonExemptEncryption"] is False
    (tmp_path / "Config").mkdir()
    monkeypatch.setattr(project, "IOS", tmp_path)

    def problems(info):
        (tmp_path / "Config" / "Info.plist").write_bytes(plistlib.dumps(info))
        found = []
        project.check_info_plist(found)
        return [p for p in found if any(key in p for key in ("CFBundleIcon", "ITSApp", "Storyboard"))]

    assert problems(real) == []
    changed = json.loads(json.dumps(real))
    change(changed)
    found = problems(changed)
    assert len(found) == 1 and words in found[0], found


def test_the_xcconfig_names_the_icon_set(tmp_path, monkeypatch):
    shutil.copytree(project.IOS / "Config", tmp_path / "Config", ignore=shutil.ignore_patterns("Local.xcconfig", "device"),
                    copy_function=shutil.copy)
    monkeypatch.setattr(project, "IOS", tmp_path)
    base = tmp_path / "Config" / "Base.xcconfig"
    text = base.read_text(encoding="utf-8")
    found: list = []
    project.check_xcconfigs(found)
    assert found == []
    base.write_text(text.replace("ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon", "ASSETCATALOG_COMPILER_APPICON_NAME = Icon"),
                    encoding="utf-8")
    project.check_xcconfigs(found)
    assert found == ["Base.xcconfig: ASSETCATALOG_COMPILER_APPICON_NAME is 'Icon', not 'AppIcon'"]


def test_storyboards_xibs_and_entitlements_are_still_refused(tmp_path, monkeypatch):
    monkeypatch.setattr(project, "IOS", tmp_path / "ios")
    (tmp_path / "ios" / "App").mkdir(parents=True)
    (tmp_path / "ios" / "App" / "Assets.xcassets").mkdir()          # a catalog is check_catalog's to judge
    found: list = []
    project.check_no_storyboards(found)
    assert found == []
    for name in ("Launch.storyboard", "Cell.xib", "Deadwax.entitlements"):
        (tmp_path / "ios" / "App" / name).write_text("x", encoding="utf-8")
    #? (27 Dec) the Apple TV's one entitlements file is let be here, by its own name in its own place, and held elsewhere
    (tmp_path / "ios" / "Config").mkdir()
    (tmp_path / "ios" / "Config" / "TV.entitlements").write_text("x", encoding="utf-8")
    project.check_no_storyboards(found)
    assert [p.split(":")[0] for p in found] == ["ios/App/Launch.storyboard", "ios/App/Cell.xib",
                                                "ios/App/Deadwax.entitlements"]


# the calls of each kind the privacy manifest answers, as a small app would make them
CALLS = {
    "UserDefaults": 'let saved = UserDefaults.standard.string(forKey: "x")',
    "FileTimestamp": "let date = attributes[.modificationDate] as? Date",
    "SystemBootTime": "let now = ProcessInfo.processInfo.systemUptime",
    "DiskSpace": "let free = try url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])",
}


@pytest.fixture
def app_code(tmp_path, monkeypatch):
    """A small app: the real privacy manifest, and a Swift file of its own for each kind it gives reasons for."""
    (tmp_path / "App").mkdir()
    shutil.copy(project.IOS / "App" / "PrivacyInfo.xcprivacy", tmp_path / "App")
    for name in project.LINKED_SOURCES + ("ReplayDeckRecording",):
        (tmp_path / "DeadwaxKit" / "Sources" / name).mkdir(parents=True, exist_ok=True)
    for kind, call in CALLS.items():
        (tmp_path / "App" / f"{kind}.swift").write_text(f"// {kind}\nfunc f() {{\n    {call}\n}}\n", encoding="utf-8")
    monkeypatch.setattr(project, "IOS", tmp_path)
    return tmp_path


def privacy_problems() -> list:
    found: list = []
    project.check_privacy(found)
    return found


def test_the_privacy_manifest_answers_the_calls_the_code_makes(app_code):
    assert privacy_problems() == []
    assert project.required_reason_calls() == {f"NSPrivacyAccessedAPICategory{kind}": f"App/{kind}.swift:3"
                                               for kind in CALLS}
    # a kind no longer called: its reasons go too
    (app_code / "App" / "DiskSpace.swift").unlink()
    assert privacy_problems() == ["App/PrivacyInfo.xcprivacy gives reasons for NSPrivacyAccessedAPICategoryDiskSpace, "
                                  "and nothing in the app calls one: take it out of PRIVACY_REASONS and the manifest"]
    # named only in a comment (a doc comment, a block comment, after the code): not a call
    (app_code / "App" / "DiskSpace.swift").write_text(
        "/// The phone's free space (`volumeAvailableCapacityForImportantUsage`).\n/* statfs( */\n"
        "let x = 1 // volumeTotalCapacityKey\n", encoding="utf-8")
    assert len(privacy_problems()) == 1
    # called in the package's linked targets: a call; in the replay command, never part of the app: not
    (app_code / "DeadwaxKit" / "Sources" / "ReplayDeckRecording" / "Disk.swift").write_text(CALLS["DiskSpace"], encoding="utf-8")
    assert len(privacy_problems()) == 1
    (app_code / "DeadwaxKit" / "Sources" / "DeadwaxAudio" / "Disk.swift").write_text(CALLS["DiskSpace"], encoding="utf-8")
    assert privacy_problems() == []
    # a kind called with no reason given: named, where it is called
    (app_code / "App" / "Keys.swift").write_text("let modes = UITextInputMode.activeInputModes\n", encoding="utf-8")
    assert privacy_problems() == ["App/Keys.swift:1 calls a required-reason API of NSPrivacyAccessedAPICategoryActiveKeyboards, "
                                  "which the privacy manifest gives no reason for: add one (Apple's list) to "
                                  "PRIVACY_REASONS and the manifest"]


@pytest.mark.parametrize("change, words", [
    (lambda m: m.update(NSPrivacyTracking=True), "NSPrivacyTracking isn't NO"),
    (lambda m: m.pop("NSPrivacyTracking"), "NSPrivacyTracking isn't NO"),
    (lambda m: m.update(NSPrivacyTrackingDomains=["example.com"]), "NSPrivacyTrackingDomains isn't an empty list"),
    (lambda m: m.update(NSPrivacyCollectedDataTypes=[{"NSPrivacyCollectedDataType": "x"}]),
     "NSPrivacyCollectedDataTypes isn't an empty list"),
    (lambda m: m["NSPrivacyAccessedAPITypes"][0].update(NSPrivacyAccessedAPITypeReasons=["1C8F.1"]),
     "its required-reason APIs are"),
    (lambda m: m["NSPrivacyAccessedAPITypes"].pop(), "its required-reason APIs are"),
    (lambda m: m["NSPrivacyAccessedAPITypes"].append(dict(m["NSPrivacyAccessedAPITypes"][0])), "twice"),
])
def test_the_privacy_manifest_says_what_check_project_gives(app_code, change, words):
    path = app_code / "App" / "PrivacyInfo.xcprivacy"
    manifest = plistlib.loads(path.read_bytes())
    change(manifest)
    path.write_bytes(plistlib.dumps(manifest))
    assert any(words in p for p in privacy_problems()), privacy_problems()


def test_without_a_privacy_manifest(app_code):
    (app_code / "App" / "PrivacyInfo.xcprivacy").unlink()
    assert privacy_problems()[0].startswith("App/PrivacyInfo.xcprivacy is missing or doesn't parse")


def test_the_real_apps_calls_are_the_four_kinds():
    """What the app calls today (notes/ios.md "TestFlight, step 2" names the calls): a change here is a change to the
    manifest."""
    assert sorted(project.required_reason_calls()) == sorted(project.PRIVACY_REASONS) == [
        "NSPrivacyAccessedAPICategoryDiskSpace", "NSPrivacyAccessedAPICategoryFileTimestamp",
        "NSPrivacyAccessedAPICategorySystemBootTime", "NSPrivacyAccessedAPICategoryUserDefaults"]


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


def test_the_iphones_app_opens_no_address(tmp_path, monkeypatch):
    """(T8) `deadwax://` is the Apple TV's Top Shelf's alone; the Mac's plist is held to the iPhone's."""
    real = plistlib.loads((project.IOS / "Config" / "Info.plist").read_bytes())
    (tmp_path / "Config").mkdir()
    monkeypatch.setattr(project, "IOS", tmp_path)
    for held in (None, [], [{"CFBundleURLSchemes": ["deadwax"]}]):
        (tmp_path / "Config" / "Info.plist").write_bytes(plistlib.dumps(real if held is None else dict(real, CFBundleURLTypes=held)))
        found: list = []
        project.check_info_plist(found)
        assert ["CFBundleURLTypes - only the Apple TV's app opens an address" in p for p in found].count(True) == (held is not None)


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
    # copied with fresh times (shutil.copy, not copytree's copy2): macOS's 03:35 sweep takes temp files unread for 3 days
    shutil.copytree(SCRIPTS, repo / "ios" / "scripts", ignore=shutil.ignore_patterns("__pycache__"), copy_function=shutil.copy)
    shutil.copytree(SCRIPTS.parent / "Config", repo / "ios" / "Config",
                    ignore=shutil.ignore_patterns("Local.xcconfig", "device"), copy_function=shutil.copy)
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
