"""
TestFlight's upload script (notes/ios.md "TestFlight, step 2"), ios/scripts/testflight.sh, checked on Linux as on a
Mac - run under bash with stand-ins on PATH for xcodebuild, xcrun, curl, df, codesign and security, in a temporary
HOME, against a real git repo whose `origin` is a bare repo beside it (so `git ls-remote origin` answers without a
network). Nothing here reaches Apple or GitHub:

  - its flags: --help, --archive-only, --export-only (one of the two), --dry-run, and no flag that answers a
    question for you - GitHub's, or the last one before the export (the fix round's M1), each a typed y or no;
  - --archive-only: the archive alone, then what its Info.plist and bundle hold, its signature and its profile (the
    profile's date said through install_helper.py, with its year) - no export, so no options and nothing sent;
  - what it refuses before anything is built: a checkout with changes (the project file named, and files git ignores
    in ios/App and DeadwaxKit/Sources), a shallow clone, a commit that isn't origin's ios's newest (behind it, ahead
    of it, or origin out of reach), the team missing or not a team's, too little space (what to delete named), and -
    unless you say yes - GitHub's checks failed, running, never run or out of reach;
  - which commit's checks count (M2): this one, or the newest before it along ios's first parents with the same ios/
    and ios.yml, ten asked at most;
  - sent.txt read back (L1): a build not above one sent for the version stops a full run, and is only said otherwise;
    and written before anything after the upload that could fail;
  - the build number: Base.xcconfig's 13, then the commit's count - rising with each commit; and (12 Dec) the version:
    Base.xcconfig's 0.13, then the same count, passed to the archive and checked in it, two numbers in Base.xcconfig or
    nothing is built, and the guard reading every send under 0.13, the lines before 12 Dec (0.13) included;
  - what it would run (--dry-run) and what it runs: the archive (Release, a generic iPhone, automatic signing with
    -allowProvisioningUpdates, the build number on the command line) and the export (App Store Connect, upload or -
    --export-only - export, automatic signing, the team, Xcode's build number left alone, internal testers only);
  - what it checks of the archive before sending, what it says it sent, and Apple's words when the export fails;
  - that the team is written into no file the repo holds, that no stored credential is used, and that nothing in the
    repo runs it.
"""

import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

import pytest

SCRIPTS = Path(__file__).resolve().parent.parent / "ios" / "scripts"
TESTFLIGHT = SCRIPTS / "testflight.sh"
REPO_ROOT = SCRIPTS.parent.parent
PRIVACY = SCRIPTS.parent / "App" / "PrivacyInfo.xcprivacy"
BUNDLE_ID = "net.lizardlounge.deadwax"
TEAM = "AB12CD34EF"


class FakeMac:
    """A copy of ios/scripts and ios/Config in a git repo of its own on branch ios, pushed to a bare `origin` beside it;
    a HOME; and stand-ins that log what they're asked. FAKE_* in `run` set how they answer."""

    def __init__(self, tmp_path: Path, team: str | None = TEAM):
        self.tmp = tmp_path
        self.repo = tmp_path / "repo"
        self.origin = tmp_path / "origin.git"
        shutil.copytree(SCRIPTS, self.repo / "ios" / "scripts", ignore=shutil.ignore_patterns("__pycache__"))
        shutil.copytree(SCRIPTS.parent / "Config", self.repo / "ios" / "Config",
                        ignore=shutil.ignore_patterns("Local.xcconfig", "device"))
        # as the real repo's: Finder's .DS_Store ignored everywhere, the team's file ignored
        (self.repo / ".gitignore").write_text(".DS_Store\nios/Config/Local.xcconfig\n", encoding="utf-8")
        if team is not None:
            (self.repo / "ios" / "Config" / "Local.xcconfig").write_text(f"DEVELOPMENT_TEAM = {team}\n", encoding="utf-8")
        (self.repo / "ios" / "Deadwax.xcodeproj").mkdir(parents=True)
        (self.repo / "ios" / "Deadwax.xcodeproj" / "project.pbxproj").write_text("// !$*UTF8*$!\n{}\n", encoding="utf-8")
        (self.repo / "ios" / "App").mkdir()
        (self.repo / "ios" / "App" / "App.swift").write_text("@main struct App {}\n", encoding="utf-8")
        (self.repo / ".github" / "workflows").mkdir(parents=True)
        (self.repo / ".github" / "workflows" / "ios.yml").write_text("name: ios\n", encoding="utf-8")
        self.git("init", "-q", "-b", "ios")
        self.git("add", ".")
        self.git("commit", "-qm", "the app")
        subprocess.run(["git", "init", "-q", "--bare", str(self.origin)], check=True)
        self.git("remote", "add", "origin", str(self.origin))
        self.git("push", "-q", "origin", "ios")

        self.home = tmp_path / "home"
        self.home.mkdir()
        self.bin = tmp_path / "bin"
        self.bin.mkdir()
        self.calls = tmp_path / "calls"
        self.calls.write_text("", encoding="utf-8")
        self.options = tmp_path / "options-seen.plist"
        log = f'echo "$(basename "$0") $*" >> {self.calls}'
        stubs = {
            "xcodebuild": f"""{log}
if [ "$1" = -version ]; then echo "Xcode 27.2"; echo "Build version 27B52"; exit 0; fi
action=""; archive=""; exported=""; options=""; build=""; version=""
while [ $# -gt 0 ]; do
    case "$1" in
        -archivePath) archive="$2"; shift ;;
        -exportPath) exported="$2"; shift ;;
        -exportOptionsPlist) options="$2"; shift ;;
        -exportArchive) action=export ;;
        archive) action=archive ;;
        CURRENT_PROJECT_VERSION=*) build="${{1#CURRENT_PROJECT_VERSION=}}" ;;
        MARKETING_VERSION=*) version="${{1#MARKETING_VERSION=}}" ;;
    esac
    shift
done
if [ "$action" = archive ]; then
    if [ -n "${{FAKE_ARCHIVE_FAILS:-}}" ]; then echo "error: No signing certificate \\"iOS Distribution\\" found"; exit 65; fi
    app="$archive/Products/Applications/Deadwax.app"
    mkdir -p "$app"
    {sys.executable} -c 'import plistlib, sys
info = {{"CFBundleIdentifier": sys.argv[1], "CFBundleShortVersionString": sys.argv[4], "CFBundleVersion": sys.argv[2],
        "ITSAppUsesNonExemptEncryption": False, "MinimumOSVersion": "17.0", "UIDeviceFamily": [1],
        "CFBundleIcons": {{"CFBundlePrimaryIcon": {{"CFBundleIconFiles": ["AppIcon60x60"], "CFBundleIconName": "AppIcon"}}}}}}
if sys.argv[3] != "none": info["CFBundleIconName"] = sys.argv[3]
sys.stdout.buffer.write(plistlib.dumps(info))' "${{FAKE_BUNDLE_ID:-{BUNDLE_ID}}}" "${{FAKE_MADE_BUILD:-$build}}" \\
        "${{FAKE_ICON_NAME:-AppIcon}}" "${{FAKE_MADE_VERSION:-${{version:-0.13}}}}" > "$app/Info.plist"
    [ -n "${{FAKE_NO_CATALOG:-}}" ] || echo car > "$app/Assets.car"
    [ -n "${{FAKE_NO_PRIVACY:-}}" ] || cp {PRIVACY} "$app/PrivacyInfo.xcprivacy"
    echo profile > "$app/embedded.mobileprovision"
    echo "** ARCHIVE SUCCEEDED **"
    exit 0
fi
if [ "$action" = export ]; then
    cp "$options" {self.options}
    if [ -n "${{FAKE_EXPORT_FAILS:-}}" ]; then
        echo "error: exportArchive: Asset validation failed"
        echo "ITMS-90713: Missing Info.plist value - the test's own words"
        exit 70
    fi
    mkdir -p "$exported"
    if grep -q '<string>export</string>' "$options"; then echo ipa > "$exported/Deadwax.ipa"; else echo "Upload succeeded."; fi
    echo "** EXPORT SUCCEEDED **"
    exit 0
fi
exit 64
""",
            # Xcode's python3: the real one, behind a wrapper whose `install_helper.py now` can be made to fail
            "xcrun": f'{log}\nif [ "$1" = --find ] && [ "$2" = python3 ]; then echo {self.bin}/python3; exit 0; fi\nexit 1',
            "python3": f"""[ -n "${{FAKE_NOW_FAILS:-}}" ] && [ "$2" = now ] && exit 1
exec {sys.executable} "$@"
""",
            # GitHub's runs: FAKE_CI is "down" (out of reach), one answer for every commit, or a folder of <sha>.json
            # (a commit with none has no run)
            "curl": f"""{log}
[ "${{FAKE_CI:-}}" = down ] && exit 7
out=""; sha=""
while [ $# -gt 0 ]; do
    case "$1" in -o) out="$2" ;; *head_sha=*) sha="${{1#*head_sha=}}"; sha="${{sha%%&*}}" ;; esac
    shift
done
if [ -d "$FAKE_CI" ]; then
    if [ -f "$FAKE_CI/$sha.json" ]; then cp "$FAKE_CI/$sha.json" "$out"
    else echo '{{"total_count": 0, "workflow_runs": []}}' > "$out"; fi
else
    cp "$FAKE_CI" "$out"
fi
""",
            "df": f"""{log}
echo "Filesystem 1K-blocks Used Available Capacity Mounted"
if [ "$1" = -k ]; then echo "/dev/disk3s5 239000000 200000000 ${{FAKE_FREE_KB:-20000000}} 90% /"
else echo "/dev/disk3s5 228Gi 190Gi 19Gi 90% /"; fi
""",
            # codesign -dv writes to stderr: the certificate's chain, the leaf first, and the team
            "codesign": f"""{log}
echo "Executable=$3/Deadwax" >&2
echo "Authority=Apple Development: A Tester (ZZ99ZZ99ZZ)" >&2
echo "Authority=Apple Worldwide Developer Relations Certification Authority" >&2
echo "TeamIdentifier={TEAM}" >&2
""",
            # security cms -D -i <embedded.mobileprovision> -o <plist>: a development profile that runs a year
            "security": f"""{log}
[ -n "$FAKE_NO_PROFILE" ] && exit 1
out=""
while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done
{sys.executable} -c 'import plistlib, sys
from datetime import datetime, timedelta, timezone
end = (datetime.now(timezone.utc) + timedelta(days=365)).replace(tzinfo=None, microsecond=0)
sys.stdout.buffer.write(plistlib.dumps({{"Name": "iOS Team Provisioning Profile: {BUNDLE_ID}", "TeamIdentifier": ["{TEAM}"],
    "ExpirationDate": end, "Entitlements": {{"get-task-allow": True}}}}))' > "$out"
""",
        }
        for name, body in stubs.items():
            (self.bin / name).write_text("#!/bin/bash\n" + body + "\n", encoding="utf-8")
            (self.bin / name).chmod(0o755)
        self.passed = self.ci("completed", "success", "passed.json")
        self.sent = self.home / "Library" / "Caches" / "deadwax-build-testflight" / "sent.txt"

    def git(self, *args: str) -> str:
        return subprocess.run(["git", "-C", str(self.repo), "-c", "user.name=t", "-c", "user.email=t@t", *args],
                              check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, name: str = "x", folder: str = "ios") -> str:
        path = self.repo / folder / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f"{name} {self.count()}\n", encoding="utf-8")
        self.git("add", ".")
        self.git("commit", "-qm", name)
        return self.git("rev-parse", "HEAD")

    def ci(self, status: str, conclusion: str | None, name: str = "runs.json") -> Path:
        path = self.tmp / name
        path.write_text(json.dumps({"total_count": 1, "workflow_runs": [
            {"status": status, "conclusion": conclusion, "html_url": "https://github.com/x/runs/1"}]}), encoding="utf-8")
        return path

    def runs(self, answers: dict[str, tuple[str, str | None]]) -> Path:
        """GitHub's runs commit by commit: {sha: (status, conclusion)}; any other commit has none."""
        folder = self.tmp / "runs"
        folder.mkdir(exist_ok=True)
        for sha, (status, conclusion) in answers.items():
            self.ci(status, conclusion, f"runs/{sha}.json")
        return folder

    def asked(self) -> list[str]:
        """The commits GitHub was asked about, in order."""
        return [re.search(r"head_sha=([0-9a-f]+)", line).group(1) for line in self.called("curl")]

    def run(self, *args: str, answers: str = "", **fake):
        # GitHub's checks passed on the commit, unless a test says otherwise
        fake.setdefault("ci", self.passed)
        env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}", HOME=str(self.home), TMPDIR=str(self.tmp),
                   **{f"FAKE_{key.upper()}": str(value) for key, value in fake.items()})
        env.pop("DEVELOPER_DIR", None)
        for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"):
            env.pop(key, None)
        return subprocess.run(["bash", str(self.repo / "ios" / "scripts" / "testflight.sh"), *args], env=env,
                              input=answers, capture_output=True, text=True, timeout=60)

    def called(self, tool: str) -> list[str]:
        return [line for line in self.calls.read_text(encoding="utf-8").splitlines() if line.split(" ", 1)[0] == tool]

    def archives(self) -> list[str]:
        return [line for line in self.called("xcodebuild") if line.endswith(" archive")]

    def exports(self) -> list[str]:
        return [line for line in self.called("xcodebuild") if " -exportArchive " in line]

    def count(self) -> int:
        return int(self.git("rev-list", "--count", "HEAD"))


def said(ran) -> str:
    return ran.stdout + ran.stderr


@pytest.fixture
def mac(tmp_path):
    return FakeMac(tmp_path)


# ----------------------------------------------------------------------------- the flags

def test_its_help_and_an_unknown_flag(mac):
    ran = mac.run("--help")
    assert ran.returncode == 0
    for word in ("--archive-only", "--export-only", "--dry-run", "Transporter", "no distribution certificate"):
        assert word in ran.stdout, word
    assert "set -euo pipefail" not in ran.stdout          # the header alone
    assert mac.called("xcodebuild") == []
    # no flag answers GitHub's question for you: that is James's to answer
    for flag in ("--yes", "--no-pull", "--force"):
        ran = mac.run(flag)
        assert ran.returncode == 2 and f"Unknown option: {flag}" in ran.stderr
    # the archive alone, or the export without the upload: one or the other
    for pair in (("--archive-only", "--export-only"), ("--export-only", "--archive-only"),
                 ("--archive-only", "--archive-only")):
        ran = mac.run(*pair, "--dry-run")
        assert ran.returncode == 2 and "Choose one of --archive-only and --export-only" in ran.stderr
    assert mac.archives() == []


# ----------------------------------------------------------------------------- what it refuses before a build

def test_a_checkout_with_changes_is_refused(mac):
    (mac.repo / "ios" / "Config" / "Base.xcconfig").write_text("changed\n", encoding="utf-8")
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and "changes no commit holds" in ran.stderr and "Base.xcconfig" in ran.stderr
    mac.git("checkout", "ios/Config/Base.xcconfig")
    # a file no commit holds is built too (the synchronized folder compiles what's there)
    (mac.repo / "ios" / "stray.swift").write_text("let x = 1\n", encoding="utf-8")
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and "stray.swift" in ran.stderr
    (mac.repo / "ios" / "stray.swift").unlink()
    # the team's own file is gitignored, so it is no change: the clean checkout goes on
    assert mac.run("--dry-run").returncode == 0
    assert mac.archives() == [] and mac.exports() == []


def test_a_team_xcode_wrote_into_the_project_is_named(mac):
    pbxproj = mac.repo / "ios" / "Deadwax.xcodeproj" / "project.pbxproj"
    pbxproj.write_text(pbxproj.read_text() + "// DEVELOPMENT_TEAM = AB12CD34EF;\n", encoding="utf-8")
    ran = mac.run()
    assert ran.returncode == 1 and "git checkout ios/Deadwax.xcodeproj" in ran.stderr
    assert mac.archives() == []


def test_only_origins_newest_commit_on_ios_is_sent(mac):
    # a commit here that GitHub hasn't got
    mac.commit("ahead")
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and "GitHub's ios is at" in ran.stderr and "git pull --ff-only" in ran.stderr
    # GitHub has moved on past this checkout
    mac.git("push", "-q", "origin", "ios")
    mac.git("reset", "-q", "--hard", "HEAD~1")
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and "GitHub's ios is at" in ran.stderr
    mac.git("pull", "-q", "--ff-only", "origin", "ios")
    assert mac.run("--dry-run").returncode == 0
    # origin out of reach: nothing is sent without knowing its newest commit
    shutil.move(mac.origin, mac.tmp / "gone.git")
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and "Couldn't ask GitHub for the ios branch's newest commit" in ran.stderr
    # the tip is asked with ls-remote, never fetched: nothing here changes
    assert mac.archives() == []


# the answers: the checks' question first when there is one, then the send's (a typed y each)
@pytest.mark.parametrize("status, conclusion, answers, goes, words", [
    ("completed", "success", "y\n", True, "passed on this commit"),
    (None, None, "\n", False, "has no ios.yml run on this commit"),         # no run anywhere: asked, Enter is no
    (None, None, "", False, "has no ios.yml run on this commit"),           # no answer at all is no
    (None, None, "y\ny\n", True, "has no ios.yml run on this commit"),
    ("completed", "failure", "n\n", False, "Nothing was built or sent."),
    ("completed", "failure", "\n", False, "Nothing was built or sent."),    # Enter is no: an upload is asked for by name
    ("completed", "failure", "", False, "Nothing was built or sent."),      # no answer at all is no
    ("completed", "failure", "y\ny\n", True, "FAILED on this commit"),
    ("in_progress", None, "n\n", False, "Wait for the checks"),
    ("in_progress", None, "y\ny\n", True, "still running on this commit"),
])
def test_what_githubs_checks_said(mac, status, conclusion, answers, goes, words):
    path = mac.runs({} if status is None else {mac.git("rev-parse", "HEAD"): (status, conclusion)})
    ran = mac.run(answers=answers, ci=path)
    assert words in said(ran)
    assert (ran.returncode == 0) is goes, said(ran)
    assert (len(mac.archives()) == 1) is goes
    assert "https://api.github.com/repos/real-lizardwizard/deadwax/actions/workflows/ios.yml/runs?head_sha=" \
        + mac.git("rev-parse", "HEAD") + "&per_page=5" in mac.called("curl")[0]


def test_no_run_names_the_commit_that_last_changed_ios(mac):
    changed = mac.commit("Player.swift", folder="ios/App")
    mac.commit("README.md", folder="")
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="\n", ci=mac.runs({}))
    assert ran.returncode == 1 and mac.archives() == []
    assert f"they last\nchanged in {changed[:7]} (Player.swift). Go on without its checks? [y/N]" in ran.stderr
    assert "A run can be started on GitHub: Actions > ios > Run workflow, on ios." in ran.stderr
    assert "nothing under ios/ changed in it" not in said(ran)


@pytest.mark.parametrize("answers, goes", [("", False), ("\n", False), ("y\ny\n", True)])
def test_github_out_of_reach_is_asked_and_enter_is_no(mac, answers, goes):
    ran = mac.run(answers=answers, ci="down")
    assert "Couldn't ask GitHub about the checks (ios.yml) on this code. Go on without them? [y/N]" in ran.stderr
    assert (ran.returncode == 0) is goes, said(ran)
    assert len(mac.exports()) == (1 if goes else 0) and len(mac.archives()) == (1 if goes else 0)
    assert len(mac.called("curl")) == 1          # out of reach: asked once, not ten times


# ----------------------------------------------------------------------------- which commit's checks count

def test_a_run_on_an_earlier_commit_with_the_same_code_counts(mac):
    base = mac.git("rev-parse", "HEAD")
    readme = mac.commit("README.md", folder="")                  # outside ios/: ios.yml doesn't run for it
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="y\n", ci=mac.runs({base: ("completed", "success")}))
    assert ran.returncode == 0, said(ran)
    assert mac.asked() == [readme, base]
    assert f"passed on {base[:7]}, an earlier commit with the same ios/ and ios.yml." in ran.stdout
    assert len(mac.exports()) == 1


@pytest.mark.parametrize("newest, older, goes, words", [
    (("completed", "success"), ("completed", "failure"), True, "passed on this commit"),
    (("completed", "failure"), ("completed", "success"), False, "FAILED on this commit"),
    (("in_progress", None), ("completed", "success"), False, "still running on this commit"),
])
def test_the_newest_commit_with_a_run_decides(mac, newest, older, goes, words):
    base = mac.git("rev-parse", "HEAD")
    tip = mac.commit("README.md", folder="")
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="\n" if not goes else "y\n", ci=mac.runs({tip: newest, base: older}))
    assert words in said(ran) and (ran.returncode == 0) is goes, said(ran)
    assert mac.asked() == [tip]                                  # the newest with a run: no further


def test_an_earlier_failure_on_the_same_code_is_asked_about(mac):
    base = mac.git("rev-parse", "HEAD")
    mac.commit("README.md", folder="")
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="\n", ci=mac.runs({base: ("completed", "failure")}))
    assert ran.returncode == 1 and mac.archives() == []
    assert f"GitHub's checks FAILED on {base[:7]}, an earlier commit with the same ios/ and ios.yml" in ran.stderr


@pytest.mark.parametrize("name, folder", [("Player.swift", "ios/App"), ("ios.yml", ".github/workflows")])
def test_a_change_to_ios_or_to_iosyml_ends_the_walk(mac, name, folder):
    # the run on the commit before checked other code - ios/ or the workflow itself was different
    base = mac.git("rev-parse", "HEAD")
    tip = mac.commit(name, folder=folder)
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="\n", ci=mac.runs({base: ("completed", "success")}))
    assert mac.asked() == [tip]
    assert ran.returncode == 1 and "has no ios.yml run on this commit" in ran.stderr
    assert f"changed in {tip[:7]} ({name})" in ran.stderr and mac.archives() == []


def test_the_walk_follows_the_first_parent(mac):
    # a merge into ios: the run on the merged branch's commit isn't on ios's own line, so it doesn't count
    base = mac.git("rev-parse", "HEAD")
    mac.git("switch", "-q", "-c", "side")
    side = mac.commit("side.md", folder="")
    mac.git("switch", "-q", "ios")
    notes = mac.commit("notes.md", folder="")
    mac.git("merge", "-q", "--no-ff", "-m", "merge side", "side")
    merge = mac.git("rev-parse", "HEAD")
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="\n", ci=mac.runs({side: ("completed", "success")}))
    assert mac.asked() == [merge, notes, base]
    assert ran.returncode == 1 and "has no ios.yml run on this commit" in ran.stderr


@pytest.mark.parametrize("more, asks, words", [
    (9, 10, "has no ios.yml run on this commit"),                          # all ten asked, back to the first commit
    (10, 10, "has no ios.yml run on the ten newest commits with this ios/ and ios.yml"),   # the eleventh isn't asked
])
def test_ten_asks_at_most(mac, more, asks, words):
    for n in range(more):
        mac.commit(f"note{n}.md", folder="")
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="\n", ci=mac.runs({}))
    assert len(mac.asked()) == asks and len(set(mac.asked())) == asks
    assert ran.returncode == 1 and words in ran.stderr and mac.archives() == []


@pytest.mark.parametrize("team, words", [
    (None, "There's no ios/Config/Local.xcconfig"),
    ("XXXXXXXXXX", "has no team id in it"),
    ("", "has no team id in it"),
    ("ab12cd34ef", "isn't a team id"),
    ("AB12CD34E", "isn't a team id"),
])
def test_the_team_comes_from_local_xcconfig(tmp_path, team, words):
    mac = FakeMac(tmp_path, team=team)
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and words in ran.stderr
    assert mac.archives() == []


def test_too_little_space_stops_before_anything(mac):
    ran = mac.run(free_kb=3 * 1024 * 1024)
    assert ran.returncode == 1 and "needs about 4 GB free" in ran.stderr
    assert mac.archives() == [] and mac.called("curl") == []
    # what to delete is named folder by folder - never the whole folder, which holds sent.txt, the record of what was sent
    derived = str(mac.sent.parent)
    for folder in ("archives", "export", "Build"):
        assert f"{derived}/{folder}" in ran.stderr, folder
    assert re.findall(r"deadwax-build-testflight(/\w+)?", ran.stderr) == ["/archives", "/export", "/Build"]
    assert "sent.txt" not in ran.stderr


def test_a_shallow_clone_is_refused(mac):
    mac.commit("more")
    mac.git("push", "-q", "origin", "ios")
    shallow = mac.tmp / "shallow"
    subprocess.run(["git", "clone", "-q", "--depth", "1", "-b", "ios", f"file://{mac.origin}", str(shallow)], check=True)
    shutil.copy(mac.repo / "ios" / "Config" / "Local.xcconfig", shallow / "ios" / "Config" / "Local.xcconfig")
    mac.repo = shallow
    assert mac.count() == 1                                      # the build number would be 13.1
    ran = mac.run("--dry-run")
    assert ran.returncode == 1 and "This checkout is a shallow clone" in ran.stderr
    assert "the build number is the count of\nits commits" in ran.stderr and "git fetch --unshallow" in ran.stderr
    assert mac.called("curl") == [] and mac.archives() == []


def test_files_git_ignores_in_the_app_are_refused(mac):
    exclude = mac.repo / ".git" / "info" / "exclude"
    # Finder's .DS_Store is set aside
    (mac.repo / "ios" / "App" / ".DS_Store").write_bytes(b"\0")
    assert mac.run("--dry-run").returncode == 0
    asked = len(mac.called("curl"))
    # a file git ignores is no change to git status, but the synchronized folder would build it in
    for stray in ("ios/App/Generated.swift", "ios/DeadwaxKit/Sources/DeadwaxCore/Extra.swift"):
        (mac.repo / stray).parent.mkdir(parents=True, exist_ok=True)
        (mac.repo / stray).write_text("let x = 1\n", encoding="utf-8")
        exclude.write_text(stray + "\n", encoding="utf-8")
        assert mac.git("status", "--porcelain") == ""
        ran = mac.run("--dry-run")
        assert ran.returncode == 1 and "Files no commit holds are in ios/App or ios/DeadwaxKit/Sources" in ran.stderr
        assert f"\n{stray}\n" in ran.stderr and ".DS_Store" not in ran.stderr
        assert len(mac.called("curl")) == asked                  # refused before GitHub is asked
        (mac.repo / stray).unlink()
    assert mac.archives() == []


# ----------------------------------------------------------------------------- what it would run, and runs

def test_a_dry_run_says_what_it_would_run_and_runs_none_of_it(mac):
    ran = mac.run("--dry-run")
    assert ran.returncode == 0, said(ran)
    build, version = f"13.{mac.count()}", f"0.13.{mac.count()}"
    assert (f"deadwax {version}, build {build}: Base.xcconfig's 0.13 and 13, then how many commits ios has here "
            f"({mac.count()}).") in ran.stdout
    archive = next(line for line in ran.stdout.splitlines() if "would archive: " in line)
    for part in ("xcodebuild -project", "-scheme Deadwax", "-configuration Release", "-destination generic/platform=iOS",
                 "-allowProvisioningUpdates", f"MARKETING_VERSION={version} CURRENT_PROJECT_VERSION={build}",
                 f"deadwax-{version}-{build}.xcarchive", "deadwax-build-testflight"):
        assert part in archive, part
    assert archive.endswith(" archive")
    export = next(line for line in ran.stdout.splitlines() if "would export: " in line)
    assert "-exportArchive" in export and "-allowProvisioningUpdates" in export and "ExportOptions.plist" in export
    for part in ("<string>app-store-connect</string>", "<string>upload</string>", "<string>automatic</string>",
                 f"<string>{TEAM}</string>"):
        assert part in ran.stdout, part
    assert "upload it to App Store Connect" in ran.stdout
    assert "nothing was built, signed or sent" in ran.stdout
    # the question it would ask before the export - said, not asked
    commit = mac.git("rev-parse", "HEAD")
    assert (f"would ask, answered only by a typed y: Send deadwax {version} ({build}), ios at {commit[:7]}, to App "
            "Store Connect? It goes on to every internal tester's TestFlight.") in ran.stdout
    assert "[y/N]" not in said(ran)
    # where the team id is left: the run's own copy goes, xcodebuild's stay in the export folder, outside the repo
    assert ("the run's own copy is removed when it ends; xcodebuild leaves its\n   ExportOptions.plist and "
            f"DistributionSummary.plist, the team id in them, in {mac.sent.parent}/export/{version}-{build}, outside the "
            "repo):") in ran.stdout
    # nothing of Apple's was asked but its version
    assert mac.called("xcodebuild") == ["xcodebuild -version"]


def test_a_dry_run_of_export_only_sends_nothing(mac):
    ran = mac.run("--dry-run", "--export-only")
    assert ran.returncode == 0
    assert "<string>export</string>" in ran.stdout and "<string>upload</string>" not in ran.stdout
    assert "Deadwax.ipa for Transporter" in ran.stdout
    assert ("would ask, answered only by a typed y: Make the team's distribution certificate (the first time) and "
            f"export deadwax 0.13.{mac.count()} (13.{mac.count()})?") in ran.stdout and "[y/N]" not in said(ran)


# ----------------------------------------------------------------------------- the last question

@pytest.mark.parametrize("answers", ["", "\n", "n\n", "N\n", "no\n", "yes\n", "y\n", "Y\n"])
def test_the_upload_is_asked_for_last_and_only_a_typed_y_sends_it(mac, answers):
    ran = mac.run(answers=answers)
    build, commit = f"13.{mac.count()}", mac.git("rev-parse", "HEAD")
    goes = answers.startswith(("y", "Y"))
    # asked once, after the archive was made and checked, and before any export
    question = (f"Send deadwax 0.13.{mac.count()} ({build}), ios at {commit[:7]}, to App Store Connect? It goes on to "
                "every internal tester's TestFlight. [y/N]")
    assert ran.stderr.count(question) == 1, said(ran)
    assert "its privacy manifest in place" in ran.stdout and len(mac.archives()) == 1
    assert (ran.returncode == 0) is goes, said(ran)
    assert len(mac.exports()) == (1 if goes else 0) and mac.sent.exists() is goes
    if not goes:
        assert "Nothing was sent. The archive is kept: " in ran.stderr and "Sending it" not in ran.stdout


@pytest.mark.parametrize("answers, goes", [("", False), ("\n", False), ("y\n", True)])
def test_export_only_asks_before_the_certificate_is_made(mac, answers, goes):
    ran = mac.run("--export-only", answers=answers)
    question = (f"Make the team's distribution certificate (the first time) and export deadwax 0.13.{mac.count()} "
                f"(13.{mac.count()})? [y/N]")
    assert ran.stderr.count(question) == 1 and (ran.returncode == 0) is goes, said(ran)
    assert len(mac.archives()) == 1 and len(mac.exports()) == (1 if goes else 0) and not mac.sent.exists()
    if not goes:
        assert "Nothing was exported and no certificate was made. The archive is kept: " in ran.stderr


def test_a_run_archives_checks_and_sends(mac):
    ran = mac.run(answers="y\n")
    assert ran.returncode == 0, said(ran)
    build = f"13.{mac.count()}"
    commit = mac.git("rev-parse", "HEAD")
    [archive] = mac.archives()
    assert "-configuration Release" in archive and "-destination generic/platform=iOS" in archive
    assert "-allowProvisioningUpdates" in archive and f"CURRENT_PROJECT_VERSION={build}" in archive
    assert f"MARKETING_VERSION=0.13.{mac.count()}" in archive
    assert "-allowProvisioningDeviceRegistration" not in archive   # no phone is registered for an upload
    [export] = mac.exports()
    assert "-allowProvisioningUpdates" in export
    options = plistlib.loads(mac.options.read_bytes())
    assert options == {"method": "app-store-connect", "destination": "upload", "signingStyle": "automatic",
                       "teamID": TEAM, "manageAppVersionAndBuildNumber": False, "testFlightInternalTestingOnly": True,
                       "uploadSymbols": True}
    assert f"Sent deadwax 0.13.{mac.count()} ({build}), ios at {commit[:7]}" in ran.stdout
    # when, said through install_helper.py: this moment, so without its year
    [line] = [line for line in ran.stdout.splitlines() if line.startswith("== Sent deadwax")]
    assert re.search(r", (Mon|Tue|Wed|Thu|Fri|Sat|Sun) \d{1,2} [A-Z][a-z]{2}, \d\d:\d\d$", line), line
    sent = mac.sent.read_text(encoding="utf-8")
    assert re.fullmatch(rf"0\.13\.{mac.count()}\t{re.escape(build)}\t{commit}\t\d{{4}}-\d\d-\d\d \d\d:\d\d UTC\n", sent), sent
    # the options (and the team in them) only in the run's own scratch folder, gone once it ends
    assert not list(mac.tmp.glob("deadwax-testflight.*"))
    # and in no file the repo holds: Local.xcconfig is the team's one place
    assert mac.git("status", "--porcelain") == ""
    held = mac.git("grep", "-l", TEAM).splitlines() if subprocess.run(
        ["git", "-C", str(mac.repo), "grep", "-q", TEAM]).returncode == 0 else []
    assert held == []


def test_export_only_leaves_the_ipa_and_sends_nothing(mac):
    ran = mac.run("--export-only", answers="y\n")
    assert ran.returncode == 0, said(ran)
    assert plistlib.loads(mac.options.read_bytes())["destination"] == "export"
    assert "nothing was sent" in ran.stdout and "Deadwax.ipa" in ran.stdout and "Transporter" in ran.stdout
    assert not mac.sent.exists()


def test_the_record_is_written_before_anything_that_could_fail(mac):
    # install_helper's `now` failing after the upload: what was sent is on record all the same
    ran = mac.run(answers="y\n", now_fails=1)
    assert len(mac.exports()) == 1
    assert mac.sent.read_text(encoding="utf-8").startswith(f"0.13.{mac.count()}\t13.{mac.count()}\t"), said(ran)


@pytest.mark.parametrize("line, stops", [
    ("0.13\t{build}\t{commit}\t2026-12-08 21:40 UTC", True),         # this very build, sent before
    ("0.13\t13.999\tabc\t2026-12-08 21:40 UTC", True),               # a higher one
    ("0.13\t13.{lower}\tabc\t2026-12-08 21:40 UTC", False),          # a lower one: this build is above it
    ("0.12\t13.999\tabc\t2026-12-08 21:40 UTC", False),              # another version's train
    # (12 Dec) each send its own version: every one under Base.xcconfig's 0.13 counts, the lines before it as 0.13
    ("0.13.{n}\t{build}\t{commit}\t2026-12-12 10:00 UTC", True),     # this very build, sent as 0.13.<count>
    ("0.13.999\t13.999\tabc\t2026-12-12 10:00 UTC", True),           # a higher one
    ("0.13.{lower}\t13.{lower}\tabc\t2026-12-12 10:00 UTC", False),  # a lower one
    ("0.130\t13.999\tabc\t2026-12-12 10:00 UTC", False),             # 0.130 isn't 0.13's
    ("0.12.999\t13.999\tabc\t2026-12-12 10:00 UTC", False),          # nor 0.12's sends
])
def test_a_build_not_above_one_sent_stops_the_full_run(mac, line, stops):
    build, commit = f"13.{mac.count()}", mac.git("rev-parse", "HEAD")
    line = line.format(build=build, commit=commit, lower=mac.count() - 1, n=mac.count())
    mac.sent.parent.mkdir(parents=True)
    mac.sent.write_text(f"0.13\t13.0\tfirst\t2026-12-01 10:00 UTC\n{line}\n", encoding="utf-8")
    ran = mac.run(answers="y\n")
    assert (ran.returncode == 1) is stops, said(ran)
    if stops:
        assert f"Build {build} isn't above a build this Mac already sent for deadwax 0.13" in ran.stderr
        assert f"\n    {line}\n" in ran.stderr and mac.archives() == []         # the line, as read
    else:
        assert len(mac.exports()) == 1


@pytest.mark.parametrize("mode", ["--export-only", "--archive-only"])
def test_a_build_sent_before_is_said_and_gone_on_with_when_nothing_is_sent(mac, mode):
    line = "0.13\t13.999\tabc\t2026-12-08 21:40 UTC"
    mac.sent.parent.mkdir(parents=True)
    mac.sent.write_text(line + "\n", encoding="utf-8")
    ran = mac.run(mode, answers="y\n")
    assert ran.returncode == 0, said(ran)
    assert f"\n    {line}\n" in ran.stdout and f"Apple would refuse to take it; {mode} sends nothing, so going on." in ran.stdout
    assert len(mac.archives()) == 1


def test_the_build_number_rises_with_each_commit(mac):
    first = mac.run("--dry-run")
    mac.commit("next")
    mac.git("push", "-q", "origin", "ios")
    second = mac.run("--dry-run")
    numbers = [re.search(r"deadwax 0\.13\.(\d+), build 13\.(\d+):", ran.stdout).groups() for ran in (first, second)]
    # (12 Dec) the version's third number is the build's count, rising with it
    assert numbers[0][0] == numbers[0][1] and numbers[1][0] == numbers[1][1], numbers
    assert int(numbers[1][1]) == int(numbers[0][1]) + 1
    # Base.xcconfig's 0.13 and 13 are never changed by it
    base = (mac.repo / "ios" / "Config" / "Base.xcconfig").read_text()
    assert "CURRENT_PROJECT_VERSION = 13\n" in base and "MARKETING_VERSION = 0.13\n" in base


@pytest.mark.parametrize("value", ["0.13.1", "1", "v0.13", "0.13a", "0..13", ".13", ""])
def test_a_version_in_base_that_isnt_two_numbers_stops_before_anything(mac, value):
    # Apple takes three numbers at most, and each send adds the count as the third
    config = mac.repo / "ios" / "Config" / "Base.xcconfig"
    config.write_text(config.read_text().replace("MARKETING_VERSION = 0.13\n", f"MARKETING_VERSION = {value}\n"))
    mac.git("commit", "-qam", "a version")
    mac.git("push", "-q", "origin", "ios")
    ran = mac.run(answers="y\n")
    assert ran.returncode == 1, said(ran)
    assert (f"Base.xcconfig's MARKETING_VERSION ({value}) isn't two whole numbers, like 0.13: each send\nadds the "
            "commit's count to it as a third, and Apple takes three at most. Nothing was built or sent.") in ran.stderr
    assert mac.archives() == [] and mac.exports() == [] and not mac.sent.exists()


@pytest.mark.parametrize("mode", [(), ("--archive-only",), ("--export-only",)])
@pytest.mark.parametrize("fake, words", [
    ({"archive_fails": 1}, "The archive failed"),
    ({"bundle_id": "io.other.app"}, "it would be another app"),
    ({"made_build": "13"}, "not 0.13"),
    ({"made_version": "0.13"}, "The archive is 0.13 (13."),        # (12 Dec) the version passed, not Base.xcconfig's
    ({"no_catalog": 1}, "no Assets.car"),
    ({"icon_name": "none"}, "doesn't name its icon"),
    ({"no_privacy": 1}, "no PrivacyInfo.xcprivacy"),
])
def test_an_archive_that_isnt_right_is_never_sent(mac, mode, fake, words):
    ran = mac.run(*mode, answers="y\n", **fake)
    assert ran.returncode == 1 and words in ran.stderr, said(ran)
    assert "Nothing was sent" in ran.stderr
    assert mac.exports() == [] and "What the archive holds" not in ran.stdout
    assert "[y/N]" not in ran.stderr                     # never even asked about


# ----------------------------------------------------------------------------- --archive-only

def test_archive_only_archives_says_what_it_holds_and_stops(mac):
    ran = mac.run("--archive-only")
    assert ran.returncode == 0, said(ran)
    out = ran.stdout
    build = f"13.{mac.count()}"
    # the archive as a full run makes it: signed automatically with the team, as install.sh's builds are
    [archive] = mac.archives()
    assert "-configuration Release" in archive and "-destination generic/platform=iOS" in archive
    assert "-allowProvisioningUpdates" in archive and f"CURRENT_PROJECT_VERSION={build}" in archive
    assert f"MARKETING_VERSION=0.13.{mac.count()}" in archive
    # and nothing after it: no export (so no distribution certificate made), no options handed to one, nothing sent
    assert mac.exports() == [] and not mac.options.exists()
    assert not (mac.home / "Library" / "Caches" / "deadwax-build-testflight" / "sent.txt").exists()
    assert (mac.home / "Library" / "Caches" / "deadwax-build-testflight" / "archives" / f"deadwax-0.13.{mac.count()}-{build}.xcarchive"
            / "Products" / "Applications" / "Deadwax.app" / "Info.plist").is_file()      # the archive is kept
    # what its Info.plist holds
    for key, value in (("CFBundleIdentifier", BUNDLE_ID), ("CFBundleShortVersionString", f"0.13.{mac.count()}"),
                       ("CFBundleVersion", build), ("CFBundleIconName", "AppIcon"),
                       ("ITSAppUsesNonExemptEncryption", "NO"), ("MinimumOSVersion", "17.0"), ("UIDeviceFamily", "1"),
                       ("DTPlatformName", "(none)")):
        assert re.search(rf"^  {key} +{re.escape(value)}$", out, re.M), key
    assert re.search(r"^  CFBundleIcons \(its primary icon\) +CFBundleIconName AppIcon; CFBundleIconFiles AppIcon60x60$",
                     out, re.M)
    # and its bundle: the files at its root an upload looks for, and the privacy manifest's reasons
    for name in ("Assets.car", "PrivacyInfo.xcprivacy", "embedded.mobileprovision"):
        assert re.search(rf"^  {re.escape(name)} +\d+ bytes$", out, re.M), name
    for kind, reasons in (("NSPrivacyTracking", "NO"), ("UserDefaults", "CA92.1"), ("FileTimestamp", "C617.1"),
                          ("SystemBootTime", "35F9.1, 3D61.1"), ("DiskSpace", "85F4.1, E174.1")):
        assert re.search(rf"^  {kind} +{re.escape(reasons)}$", out, re.M), kind
    # its signature (the leaf certificate alone) and its profile, whose date is said with its year (a year off)
    assert "  Authority=Apple Development: A Tester (ZZ99ZZ99ZZ)" in out and "Worldwide" not in out
    assert f"  TeamIdentifier={TEAM}" in out
    profile = re.search(r"^  profile: iOS Team Provisioning Profile: net\.lizardlounge\.deadwax - development, team "
                        rf"{TEAM}, runs until (Mon|Tue|Wed|Thu|Fri|Sat|Sun) \d{{1,2}} [A-Z][a-z]{{2}} (\d{{4}}), \d\d:\d\d$",
                        out, re.M)
    assert profile and int(profile.group(2)) >= datetime.now(timezone.utc).year, out
    assert "nothing was exported or sent" in out and "no distribution certificate was made" in out
    assert mac.called("codesign") and mac.called("security")
    assert "[y/N]" not in ran.stderr                     # it asks nothing: nothing it does needs a go


def test_a_profile_that_cant_be_read_is_said_not_left_out(mac):
    ran = mac.run("--archive-only", no_profile=1)
    assert ran.returncode == 0, said(ran)
    assert "  profile: none read (security couldn't decode the app's embedded.mobileprovision)" in ran.stdout
    assert "nothing was exported or sent" in ran.stdout and mac.exports() == []


def test_a_dry_run_of_archive_only_says_it_stops_after_the_archive(mac):
    ran = mac.run("--archive-only", "--dry-run")
    assert ran.returncode == 0, said(ran)
    assert "would archive: " in ran.stdout and "stop there: no export, nothing sent" in ran.stdout
    assert "would export" not in ran.stdout and "app-store-connect" not in ran.stdout and "would ask" not in ran.stdout
    assert mac.called("xcodebuild") == ["xcodebuild -version"]


def test_archive_only_asks_about_githubs_checks_too(mac):
    ran = mac.run("--archive-only", answers="", ci=mac.ci("completed", "failure"))
    assert ran.returncode == 1 and "FAILED on this commit" in said(ran) and "Nothing was built or sent." in ran.stderr
    assert mac.archives() == []


def test_apples_refusal_is_said_in_its_words(mac):
    ran = mac.run(answers="y\n", export_fails=1)
    assert ran.returncode == 1
    assert "ITMS-90713: Missing Info.plist value - the test's own words" in ran.stderr
    assert "Not sent" in ran.stderr and "--export-only" in ran.stderr
    assert not mac.sent.exists()


# ----------------------------------------------------------------------------- what it never does

def test_no_stored_credential_and_nothing_runs_it():
    lines = TESTFLIGHT.read_text(encoding="utf-8").splitlines()
    assert lines[0] == "#!/bin/bash"
    code = "\n".join(line for line in lines[1:] if not line.lstrip().startswith("#"))
    for word in ("altool", "notarytool", "apiKey", "authenticationKey", "-authenticationKeyID", "APPLE_ID", "password",
                 "keychain", "sudo", "simctl"):
        assert word.lower() not in code.lower(), word
    # a commit without a run of its own isn't taken to need none (the fix round's M2): those words went
    assert "nothing under ios/ changed in it" not in code
    assert os.access(TESTFLIGHT, os.X_OK), "executable, as install.sh is"
    assert subprocess.run(["bash", "-n", str(TESTFLIGHT)]).returncode == 0
    # nothing in the repo calls it: ios.yml parses every script (bash -n) and runs none of them by name
    for path in [*(REPO_ROOT / ".github" / "workflows").glob("*.yml"), *SCRIPTS.glob("*.sh")]:
        if path != TESTFLIGHT:
            assert "testflight.sh" not in path.read_text(encoding="utf-8"), path.name
