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
    repo runs it;
  - (14 Dec) --mac, the Mac's app (notes/ios.md "The Mac by TestFlight"): its archive (Mac Catalyst, arm64 alone) and
    the iPhone's export options, its question word for word (the first send's sentence while sent.txt has no Mac row)
    and the iPhone's unchanged, names of its own that never remove the iPhone's (nor back), its own guard (sent.txt's
    fifth column, macos, under any version; four-column rows the iPhone's), its archive's checks each refusing, and
    --archive-only's report and --export-only's .pkg; and (14 Dec, notes/ios.md "The Mac's icon in the catalog") the
    Mac's icon compiled from the catalog - Assets.car (the Mac's images in it, by `assetutil --info`), CFBundleIconName,
    actool's AppIcon.icns - each refusing when it isn't there, the .pkg named deadwax.pkg as the first Mac export made it, and --export-only's words: the export
    registers the version and build with App Store Connect though nothing is uploaded;
  - (24 Dec) --tv, the Apple TV's app (notes/ios.md "The Apple TV by TestFlight"): never with --mac; its archive signed with no
    certificate, checked before any question - its pictures by the names in its Info.plist; its questions, with what the first export
    and the first upload make; its own guard and names; what --export-only's .ipa was signed with, read back with the
    team id shown as <team>, and a stop when its application-identifier isn't the team's own; nobody named in what it
    prints of a failure; and the iPhone's and the Mac's dry runs, and their failures, line for line what the script
    before it printed;
  - (27 Dec) the Apple TV's Top Shelf (notes/ios.md "The Apple TV, T8: the Top Shelf"): its archive, built unsigned, signed
    ad hoc with the one group and both signatures read back; and an export read - the app's and the extension's group,
    in entitlements and in profile, their version and build - before the one that uploads.
"""

import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

SCRIPTS = Path(__file__).resolve().parent.parent / "ios" / "scripts"
TESTFLIGHT = SCRIPTS / "testflight.sh"
REPO_ROOT = SCRIPTS.parent.parent
PRIVACY = SCRIPTS.parent / "App" / "PrivacyInfo.xcprivacy"
BUNDLE_ID = "net.lizardlounge.deadwax"
TEAM = "AB12CD34EF"
# (14 Dec) what --export-only's question adds: an export registers the version and build with App Store Connect, on
# either platform, though nothing is uploaded (a 14 Dec export left a record there)
REGISTERS = "The export registers this version and build with App Store Connect, though nothing is uploaded."
# (14 Dec) the entitlements the Mac's archive is signed with, as install-mac.sh wants them (development-signed)
MAC_ENTITLEMENTS = {"com.apple.security.app-sandbox": True, "com.apple.security.network.client": True,
                    "com.apple.security.files.user-selected.read-write": True, "com.apple.security.get-task-allow": True}
# (14 Dec) xcodebuild's Mac archive, as the Mac's Release build is laid out (ios.yml's macos job checks the same) - since
# the icon is the catalog's, Assets.car, CFBundleIconName and the AppIcon.icns actool writes: argv app, version, build,
# the privacy manifest; FAKE_* break one part each
MAKE_MAC = """import json, os, plistlib, shutil, sys
from pathlib import Path
app, version, build, privacy = Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]
fake = os.environ.get
contents = app / "Contents"
(contents / "MacOS").mkdir(parents=True)
(contents / "Resources").mkdir()
(contents / "MacOS" / "Deadwax").write_text("the Mac's binary")
info = {"CFBundleIdentifier": fake("FAKE_BUNDLE_ID", "%s"), "CFBundleShortVersionString": fake("FAKE_MADE_VERSION", version),
        "CFBundleVersion": fake("FAKE_MADE_BUILD", build), "CFBundleIconFile": "AppIcon", "CFBundleIconName": "AppIcon",
        "LSApplicationCategoryType": "public.app-category.music", "ITSAppUsesNonExemptEncryption": False,
        "LSMinimumSystemVersion": "14.0", "CFBundleSupportedPlatforms": ["MacOSX"], "UIDeviceFamily": [6]}
info.update(json.loads(fake("FAKE_SET", "{}")))
for key in fake("FAKE_DROP", "").split():
    info.pop(key)
(contents / "Info.plist").write_bytes(plistlib.dumps(info))
if not fake("FAKE_NO_ICNS"):
    (contents / "Resources" / "AppIcon.icns").write_bytes(b"" if fake("FAKE_EMPTY_ICNS") else b"icns, actool's")
if not fake("FAKE_MAC_NO_CATALOG"):
    (contents / "Resources" / "Assets.car").write_text("car")
if not fake("FAKE_NO_PRIVACY"):
    shutil.copy(privacy, contents / "Resources" / "PrivacyInfo.xcprivacy")
if fake("FAKE_PROFILE"):
    (contents / "embedded.provisionprofile").write_text("profile")
""" % BUNDLE_ID
# (24 Dec) xcodebuild's Apple TV archive, as the Release build is laid out (ios.yml's macos job checks the same): argv app,
# version, build, the privacy manifest
MAKE_TV = """import json, os, plistlib, shutil, sys
from pathlib import Path
app, version, build, privacy = Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]
fake = os.environ.get
app.mkdir(parents=True)
(app / "Deadwax").write_text("the Apple TV's binary")
info = {"CFBundleIdentifier": fake("FAKE_BUNDLE_ID", "%s"), "CFBundleShortVersionString": fake("FAKE_MADE_VERSION", version),
        "CFBundleVersion": fake("FAKE_MADE_BUILD", build), "DTPlatformName": "appletvos", "MinimumOSVersion": "17.0",
        "UIDeviceFamily": [3], "UIBackgroundModes": ["audio"], "ITSAppUsesNonExemptEncryption": False,
        "CFBundleIcons": {"CFBundlePrimaryIcon": "Icon"},
        "TVTopShelfImage": {"TVTopShelfPrimaryImage": "Shelf", "TVTopShelfPrimaryImageWide": "ShelfWide"}}
info.update(json.loads(fake("FAKE_SET", "{}")))
for key in fake("FAKE_DROP", "").split():
    info.pop(key)
(app / "Info.plist").write_bytes(plistlib.dumps(info))
if not fake("FAKE_NO_CATALOG"):
    (app / "Assets.car").write_text("car")
if not fake("FAKE_NO_PRIVACY"):
    shutil.copy(privacy, app / "PrivacyInfo.xcprivacy")
# (27 Dec) its Top Shelf's extension, in the app's PlugIns
if not fake("FAKE_NO_SHELF"):
    shelf = app / "PlugIns" / "DeadwaxTVShelf.appex"
    shelf.mkdir(parents=True)
    its = {"CFBundleIdentifier": info["CFBundleIdentifier"] + ".TopShelf", "DTPlatformName": "appletvos", "UIDeviceFamily": [3],
           "CFBundleShortVersionString": info["CFBundleShortVersionString"], "CFBundleVersion": info["CFBundleVersion"],
           "MinimumOSVersion": "17.0", "NSExtension": {"NSExtensionPointIdentifier": "com.apple.tv-top-shelf"}}
    its.update(json.loads(fake("FAKE_SHELF_SET", "{}")))
    (shelf / "Info.plist").write_bytes(plistlib.dumps(its))
    if not fake("FAKE_SHELF_NO_PRIVACY"):
        shutil.copy(privacy, shelf / "PrivacyInfo.xcprivacy")
if fake("FAKE_TWO_SHELVES"):
    (app / "PlugIns" / "Other.appex").mkdir()
""" % BUNDLE_ID
# and what its .ipa is signed with after the export - the app, and (27 Dec) its Top Shelf's extension - and the profiles that
# sign them, each with the one group the two share
GROUPS, GROUP = "com.apple.security.application-groups", f"group.{BUNDLE_ID}"
TV_ENTITLEMENTS = {"application-identifier": f"{TEAM}.{BUNDLE_ID}", "beta-reports-active": True, "get-task-allow": False,
                   "com.apple.developer.team-identifier": TEAM, "keychain-access-groups": [f"{TEAM}.{BUNDLE_ID}"], GROUPS: [GROUP]}
SHELF_ENTITLEMENTS = {**TV_ENTITLEMENTS, "application-identifier": f"{TEAM}.{BUNDLE_ID}.TopShelf"}


def tv_profile(bundle_id: str, **changes) -> bytes:
    return plistlib.dumps({
        "Name": f"tvOS Team Store Provisioning Profile: {bundle_id}", "Platform": ["tvOS"], "TeamIdentifier": [TEAM],
        "Entitlements": {"get-task-allow": False, GROUPS: [GROUP], **changes},
        "ExpirationDate": datetime.now(timezone.utc).replace(tzinfo=None, microsecond=0) + timedelta(days=365)})


class FakeMac:
    """A copy of ios/scripts and ios/Config in a git repo of its own on branch ios, pushed to a bare `origin` beside it;
    a HOME; and stand-ins that log what they're asked. FAKE_* in `run` set how they answer."""

    def __init__(self, tmp_path: Path, team: str | None = TEAM):
        self.tmp = tmp_path
        self.repo = tmp_path / "repo"
        self.origin = tmp_path / "origin.git"
        # copied with fresh times (shutil.copy, not copytree's copy2): macOS's 03:35 sweep takes temp files unread for 3 days
        shutil.copytree(SCRIPTS, self.repo / "ios" / "scripts", ignore=shutil.ignore_patterns("__pycache__"),
                        copy_function=shutil.copy)
        shutil.copytree(SCRIPTS.parent / "Config", self.repo / "ios" / "Config",
                        ignore=shutil.ignore_patterns("Local.xcconfig", "device"), copy_function=shutil.copy)
        # as the real repo's: Finder's .DS_Store ignored everywhere, the team's file ignored
        (self.repo / ".gitignore").write_text(".DS_Store\nios/Config/Local.xcconfig\n", encoding="utf-8")
        if team is not None:
            (self.repo / "ios" / "Config" / "Local.xcconfig").write_text(f"DEVELOPMENT_TEAM = {team}\n", encoding="utf-8")
        (self.repo / "ios" / "Deadwax.xcodeproj").mkdir(parents=True)
        (self.repo / "ios" / "Deadwax.xcodeproj" / "project.pbxproj").write_text("// !$*UTF8*$!\n{}\n", encoding="utf-8")
        (self.repo / "ios" / "App").mkdir(parents=True)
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
        (tmp_path / "make_mac.py").write_text(MAKE_MAC, encoding="utf-8")
        (tmp_path / "make_tv.py").write_text(MAKE_TV, encoding="utf-8")
        self.tv_signed = tmp_path / "tv-signed.plist"
        self.tv_signed.write_bytes(plistlib.dumps(TV_ENTITLEMENTS))
        self.tv_profile = tmp_path / "tv-profile.plist"
        self.tv_profile.write_bytes(tv_profile(BUNDLE_ID))
        self.shelf_signed, self.shelf_profile = tmp_path / "shelf-signed.plist", tmp_path / "shelf-profile.plist"
        self.shelf_signed.write_bytes(plistlib.dumps(SHELF_ENTITLEMENTS))
        self.shelf_profile.write_bytes(tv_profile(f"{BUNDLE_ID}.TopShelf"))
        self.signed = tmp_path / "signed.plist"
        self.signed.write_bytes(plistlib.dumps(MAC_ENTITLEMENTS))
        for kind, renditions in ASSETS.items():
            (tmp_path / f"assets-{kind}.json").write_text(json.dumps(renditions), encoding="utf-8")
        log = f'echo "$(basename "$0") $*" >> {self.calls}'
        stubs = {
            "xcodebuild": f"""{log}
if [ "$1" = -version ]; then echo "Xcode 27.2"; echo "Build version 27B52"; exit 0; fi
action=""; archive=""; exported=""; options=""; build=""; version=""; destination=""
while [ $# -gt 0 ]; do
    case "$1" in
        -destination) destination="$2"; shift ;;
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
    if [ -n "${{FAKE_ARCHIVE_FAILS:-}}" ]; then echo "error: No signing certificate \\"iOS Distribution\\" found"
        [ -z "${{FAKE_SAYS:-}}" ] || cat "$FAKE_SAYS"; exit 65; fi
    app="$archive/Products/Applications/Deadwax.app"
    case "$destination" in *"Mac Catalyst"*)
        {sys.executable} {tmp_path}/make_mac.py "$app" "${{version:-0.13}}" "$build" {PRIVACY}
        echo "** ARCHIVE SUCCEEDED **"
        exit 0 ;;
    generic/platform=tvOS)
        {sys.executable} {tmp_path}/make_tv.py "$app" "${{version:-0.13}}" "$build" {PRIVACY}
        echo "** ARCHIVE SUCCEEDED **"
        exit 0 ;;
    esac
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
    kind="$(grep -o -e '<string>export</string>' -e '<string>upload</string>' "$options")"
    #? 1: whichever export comes first; "upload": the one that uploads, after an Apple TV's was read back
    if [ "${{FAKE_EXPORT_FAILS:-}}" = 1 ] || [ "<string>${{FAKE_EXPORT_FAILS:-}}</string>" = "$kind" ]; then
        echo "error: exportArchive: Asset validation failed"
        echo "ITMS-90713: Missing Info.plist value - the test's own words"
        echo "error: No profiles for team {TEAM}"
        [ -z "${{FAKE_SAYS:-}}" ] || cat "$FAKE_SAYS"
        exit 70
    fi
    mkdir -p "$exported"
    made=Deadwax.ipa
    # (14 Dec) the Mac's: a .pkg, named as the first Mac export named it
    [ ! -d "$archive/Products/Applications/Deadwax.app/Contents" ] || made=deadwax.pkg
    if grep -q '<string>export</string>' "$options"; then echo "$made" > "$exported/$made"; else echo "Upload succeeded."; fi
    # (24 Dec) the Apple TV's .ipa is opened by the script: a zip with the app in its Payload
    case "$archive" in */deadwax-tv-*) [ ! -f "$exported/$made" ] || [ -n "${{FAKE_BAD_IPA:-}}" ] || {sys.executable} -c 'import os, plistlib, sys, zipfile
from pathlib import Path
app = Path(sys.argv[2])
with zipfile.ZipFile(sys.argv[1], "w") as ipa:
    for path in sorted(app.rglob("*")):
        if path.is_file():
            data = path.read_bytes()
            if path.name == "Info.plist" and path.parent.suffix == ".appex" and os.environ.get("FAKE_IPA_SHELF_BUILD"):
                data = plistlib.dumps(dict(plistlib.loads(data), CFBundleVersion=os.environ["FAKE_IPA_SHELF_BUILD"]))
            ipa.writestr("Payload/Deadwax.app/" + path.relative_to(app).as_posix(), data)
    for folder in ("", "PlugIns/DeadwaxTVShelf.appex/"):
        ipa.writestr("Payload/Deadwax.app/" + folder + "embedded.mobileprovision", "profile")' "$exported/$made" \\
        "$archive/Products/Applications/Deadwax.app" ;; esac
    echo "** EXPORT SUCCEEDED **"
    exit 0
fi
exit 64
""",
            # Xcode's python3: the real one, behind a wrapper whose `install_helper.py now` can be made to fail
            # (14 Dec) and `xcrun assetutil --info <Assets.car>`: the Mac archive's catalog as assetutil reads it -
            # FAKE_ASSETS "mac" (the catalog's mac images), "phone" (8 Dec's set, the phone's 1024 alone) or "unread"
            "xcrun": f'''{log}
if [ "$1" = --find ] && [ "$2" = python3 ]; then echo {self.bin}/python3; exit 0; fi
if [ "$1" = assetutil ] && [ "$2" = --info ]; then
    case "$3" in */deadwax-tv-*) FAKE_ASSETS="${{FAKE_ASSETS:-tv}}" ;; esac
    [ "${{FAKE_ASSETS:-mac}}" = unread ] && {{ echo "assetutil: the file couldn't be read" >&2; exit 1; }}
    cat {tmp_path}/assets-${{FAKE_ASSETS:-mac}}.json; exit 0
fi
exit 1''',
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
            # codesign -dv writes to stderr: the certificate's chain, the leaf first, and the team; (14 Dec) -d
            # --entitlements - --xml, the Mac's archive's entitlements to stdout
            "codesign": f"""{log}
case "$5" in */ipa/Payload/Deadwax.app) [ -z "${{FAKE_UNSIGNED:-}}" ] || exit 1; cat {self.tv_signed}; exit 0 ;;
    */ipa/Payload/*.appex) cat {self.shelf_signed}; exit 0 ;; esac
# (27 Dec) the Apple TV's archive: signed ad hoc with an entitlements file, which is then what each part says it has
for last in "$@"; do :; done
case "$last" in *.appex) part=appex ;; *) part=app ;; esac
if [ "$1" = --force ]; then
    [ -z "${{FAKE_SIGN_FAILS:-}}" ] || {{ echo "$last: bundle format unrecognized" >&2; exit 1; }}
    while [ $# -gt 0 ]; do [ "$1" = --entitlements ] && cp "$2" "{tmp_path}/ad-hoc-$part.plist"; shift; done
    exit 0
fi
case "$last" in */deadwax-tv-*) if [ "$2" = --entitlements ]; then
    [ "${{FAKE_LOST:-}}" = "$part" ] || cat "{tmp_path}/ad-hoc-$part.plist"; exit 0; fi ;; esac
if [ "$2" = --entitlements ]; then cat "${{FAKE_ENTITLEMENTS:-{self.signed}}}"; exit 0; fi
echo "Executable=$3/Deadwax" >&2
echo "Authority=Apple Development: A Tester (ZZ99ZZ99ZZ)" >&2
echo "Authority=Apple Worldwide Developer Relations Certification Authority" >&2
echo "TeamIdentifier={TEAM}" >&2
""",
            # (14 Dec) lipo -archs: the Mac binary's architectures
            "lipo": f'{log}\necho "${{FAKE_ARCHS:-arm64}}"',
            # security cms -D -i <embedded.mobileprovision> -o <plist>: a development profile that runs a year
            "security": f"""{log}
[ -n "$FAKE_NO_PROFILE" ] && exit 1
out=""; decoded="$4"
while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done
case "$decoded" in */ipa/Payload/*.appex/*) cp {self.shelf_profile} "$out"; exit 0 ;;
    */ipa/Payload/*) cp {self.tv_profile} "$out"; exit 0 ;; esac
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
    for word in ("--archive-only", "--export-only", "--dry-run", "Transporter", "no distribution certificate", "--mac",
                 "Mac Installer Distribution certificate", "--tv", "tvOS App Store profile"):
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
    # (24 Dec) one platform a run
    for pair in (("--mac", "--tv"), ("--tv", "--mac")):
        ran = mac.run(*pair, "--dry-run")
        assert ran.returncode == 2 and "Choose one of --mac and --tv: a run sends one platform's app." in ran.stderr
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
    # (14 Dec) nothing uploaded - but the export registers the version and build with App Store Connect, and says so
    assert ("Deadwax.ipa for Transporter, uploading nothing (the export still registers the\n   version and build with "
            "App Store Connect)") in ran.stdout
    assert ("would ask, answered only by a typed y: Make the team's distribution certificate (the first time) and "
            f"export deadwax 0.13.{mac.count()} (13.{mac.count()})? {REGISTERS}\n") in ran.stdout
    assert "[y/N]" not in said(ran)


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
                f"(13.{mac.count()})? {REGISTERS} [y/N]")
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
    assert "Exporting the .ipa (--export-only: nothing is uploaded)" in ran.stdout
    assert "- nothing was uploaded\n" in ran.stdout and "Deadwax.ipa" in ran.stdout and "Transporter" in ran.stdout
    assert "The export registered this version and build with App Store Connect all the same." in ran.stdout
    assert "nothing was sent" not in ran.stdout.lower() and not mac.sent.exists()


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
    # (14 Dec) --export-only uploads nothing, though its export registers the build with App Store Connect
    said_so = (f"Apple would refuse to take it; {mode} sends nothing, so going on." if mode == "--archive-only" else
               "Apple would refuse to take it; --export-only uploads nothing (the export still registers the build with\n"
               "App Store Connect), so going on.")
    assert f"\n    {line}\n" in ran.stdout and said_so in ran.stdout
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


# ----------------------------------------------------------------------------- --mac (14 Dec)

MAC_DESTINATION = " -destination generic/platform=macOS,variant=Mac Catalyst ARCHS=arm64 -derivedDataPath "
FIRST_MAC = (" The first Mac send makes the team's Mac Installer Distribution certificate and the Mac's App Store "
             "profile, unless an export made them already.")
OPTIONS = {"method": "app-store-connect", "destination": "upload", "signingStyle": "automatic", "teamID": TEAM,
           "manageAppVersionAndBuildNumber": False, "testFlightInternalTestingOnly": True, "uploadSymbols": True}


def mac_question(mac) -> str:
    """The Mac's send question, word for word (App Design's ruling), without the first send's sentence."""
    return (f"Send deadwax 0.13.{mac.count()} (13.{mac.count()}) for the Mac, ios at {mac.git('rev-parse', 'HEAD')[:7]}, "
            "to App Store Connect? It goes on to every internal tester's TestFlight.")


def mac_sent(mac, *rows: str):
    mac.sent.parent.mkdir(parents=True, exist_ok=True)
    mac.sent.write_text("".join(row + "\n" for row in rows), encoding="utf-8")


def options_said(ran) -> list[str]:
    return [line for line in ran.stdout.splitlines() if line.startswith("        ")]


def test_a_mac_dry_run_says_its_archive_and_the_iphones_options(mac):
    iphone = mac.run("--dry-run")
    ran = mac.run("--mac", "--dry-run")
    assert ran.returncode == 0, said(ran)
    version, build = f"0.13.{mac.count()}", f"13.{mac.count()}"
    archive = next(line for line in ran.stdout.splitlines() if "would archive: " in line)
    for part in ("-scheme Deadwax", "-configuration Release", MAC_DESTINATION, "-allowProvisioningUpdates",
                 f"MARKETING_VERSION={version} CURRENT_PROJECT_VERSION={build}",
                 f"deadwax-build-testflight/archives/deadwax-mac-{version}-{build}.xcarchive "):
        assert part in archive, part
    assert archive.endswith(" archive") and "-allowProvisioningDeviceRegistration" not in archive
    export = next(line for line in ran.stdout.splitlines() if "would export: " in line)
    assert f"deadwax-build-testflight/export/mac-{version}-{build} " in export
    assert options_said(ran) == options_said(iphone) != []          # the iPhone's options, line for line
    assert ("its icon catalog and icns, privacy manifest, category, encryption answer, macOS 14, arm64 alone and sandbox"
            in ran.stdout)
    assert f"would ask, answered only by a typed y: {mac_question(mac)}{FIRST_MAC}\n" in ran.stdout
    assert "[y/N]" not in said(ran) and mac.called("xcodebuild") == ["xcodebuild -version"] * 2
    # the iPhone's as it was: its own destination, no ARCHS, no Mac names
    assert " -destination generic/platform=iOS -derivedDataPath " in iphone.stdout
    assert "ARCHS" not in iphone.stdout and "for the Mac" not in iphone.stdout
    assert "archives/deadwax-mac-" not in iphone.stdout and "export/mac-" not in iphone.stdout
    # --export-only: the .pkg left for Transporter - (14 Dec) deadwax.pkg, as the first Mac export named it
    ran = mac.run("--mac", "--export-only", "--dry-run")
    assert ran.returncode == 0 and "<string>export</string>" in ran.stdout
    assert (f"would leave {mac.sent.parent}/export/mac-{version}-{build}/deadwax.pkg for Transporter, uploading nothing "
            "(the export still registers the\n   version and build with App Store Connect)") in ran.stdout
    assert "Deadwax.pkg" not in ran.stdout


@pytest.mark.parametrize("answers", ["", "\n", "n\n", "yes\n", "y\n"])
@pytest.mark.parametrize("first", [True, False])
def test_the_macs_question_word_for_word_and_only_a_typed_y_sends(mac, answers, first):
    if not first:
        mac_sent(mac, "0.13.0\t13.0\tabc\t2026-12-15 10:00 UTC\tmacos")          # a Mac send before: the first is past
    ran = mac.run("--mac", answers=answers)
    goes = answers.startswith("y")
    question = mac_question(mac) + (FIRST_MAC if first else "") + " [y/N] "
    assert [line for line in ran.stderr.splitlines() if "Send deadwax" in line] == [question], said(ran)
    assert len(mac.archives()) == 1 and (ran.returncode == 0) is goes and len(mac.exports()) == (1 if goes else 0)
    rows = mac.sent.read_text(encoding="utf-8").splitlines() if mac.sent.exists() else []
    assert len(rows) == (0 if first else 1) + (1 if goes else 0) and all(row.endswith("\tmacos") for row in rows)
    if not goes:
        assert "Nothing was sent. The archive is kept: " in ran.stderr


@pytest.mark.parametrize("rows", [(), ("0.13.0\t13.0\tabc\t2026-12-15 10:00 UTC\tmacos",)])
def test_the_iphones_question_is_word_for_word_as_before(mac, rows):
    """With the Mac's rows in sent.txt or without: the question an outside driver matches exactly."""
    mac_sent(mac, *rows)
    ran = mac.run(answers="\n")
    question = (f"Send deadwax 0.13.{mac.count()} (13.{mac.count()}), ios at {mac.git('rev-parse', 'HEAD')[:7]}, to App "
                "Store Connect? It goes on to every internal tester's TestFlight. [y/N] ")
    assert [line for line in ran.stderr.splitlines() if "Send deadwax" in line] == [question], said(ran)
    assert "Archiving (Release, for iPhone)" in ran.stdout
    assert "Mac Catalyst" not in mac.archives()[0] and "ARCHS" not in mac.archives()[0]


def test_a_mac_run_archives_checks_and_sends(mac):
    ran = mac.run("--mac", answers="y\n")
    assert ran.returncode == 0, said(ran)
    count, commit = mac.count(), mac.git("rev-parse", "HEAD")
    folder = mac.sent.parent
    app = f"{folder}/archives/deadwax-mac-0.13.{count}-13.{count}.xcarchive/Products/Applications/Deadwax.app"
    [archive] = mac.archives()
    assert MAC_DESTINATION in archive and f" -archivePath {app[:-len('/Products/Applications/Deadwax.app')]} " in archive
    assert "Archiving (Release, for the Mac, Apple silicon alone)" in ran.stdout
    # its own checks: the architectures and the entitlements it was signed with, read
    assert mac.called("lipo") == [f"lipo -archs {app}/Contents/MacOS/Deadwax"]
    assert mac.called("codesign") == [f"codesign -d --entitlements - --xml {app}"]
    assert (f"deadwax 0.13.{count} (13.{count}) for the Mac, {BUNDLE_ID}: arm64, its icon in Assets.car and its icns, "
            "privacy\nmanifest, category, encryption answer, macOS 14 and sandbox in place.") in ran.stdout
    [export] = mac.exports()
    assert f" -exportPath {folder}/export/mac-0.13.{count}-13.{count} " in export
    assert plistlib.loads(mac.options.read_bytes()) == OPTIONS                     # the iPhone's options
    assert f"== Sent deadwax 0.13.{count} (13.{count}) for the Mac, ios at {commit[:7]}, " in ran.stdout
    assert "then TestFlight for Mac offers it." in ran.stdout
    # sent.txt's row: the iPhone's four columns, then macos
    sent = mac.sent.read_text(encoding="utf-8")
    assert re.fullmatch(rf"0\.13\.{count}\t13\.{count}\t{commit}\t\d{{4}}-\d\d-\d\d \d\d:\d\d UTC\tmacos\n", sent), sent
    assert mac.called("security") == [] and mac.git("status", "--porcelain") == ""


def test_neither_platforms_run_removes_the_others_archive_or_export(mac):
    folder, version = mac.sent.parent, f"0.13.{mac.count()}-13.{mac.count()}"
    iphone, macs = folder / "archives" / f"deadwax-{version}.xcarchive", folder / "archives" / f"deadwax-mac-{version}.xcarchive"
    assert mac.run("--export-only", answers="y\n").returncode == 0
    (iphone / "kept").write_text("the iPhone's", encoding="utf-8")
    ran = mac.run("--mac", "--export-only", answers="y\n")
    assert ran.returncode == 0, said(ran)
    assert (iphone / "kept").is_file() and (folder / "export" / version / "Deadwax.ipa").is_file()
    assert (macs / "Products" / "Applications" / "Deadwax.app" / "Contents" / "Info.plist").is_file()
    assert (folder / "export" / f"mac-{version}" / "deadwax.pkg").is_file()
    # and back: the iPhone's run makes its own afresh and leaves the Mac's be
    (macs / "kept").write_text("the Mac's", encoding="utf-8")
    assert mac.run("--export-only", answers="y\n").returncode == 0
    assert (macs / "kept").is_file() and (folder / "export" / f"mac-{version}" / "deadwax.pkg").is_file()
    assert not (iphone / "kept").exists()


@pytest.mark.parametrize("row, flags, stops", [
    # an iPhone row - four columns, as every row before - never stops the Mac's send of the same build
    ("0.13.{n}\t{build}\t{commit}\t2026-12-12 10:00 UTC", ("--mac",), False),
    ("0.13\t13.999\tabc\t2026-12-08 21:40 UTC", ("--mac",), False),
    # a Mac row never stops the iPhone's; it stops a second Mac send of the commit
    ("0.13.{n}\t{build}\t{commit}\t2026-12-15 10:00 UTC\tmacos", (), False),
    ("0.13.{n}\t{build}\t{commit}\t2026-12-15 10:00 UTC\tmacos", ("--mac",), True),
    # a Mac row of any version counts for the Mac (Apple: a Mac app's builds rise across its versions)
    ("0.12.999\t13.999\tabc\t2026-12-15 10:00 UTC\tmacos", ("--mac",), True),
    ("0.14.999\t13.999\tabc\t2026-12-15 10:00 UTC\tmacos", ("--mac",), True),
    ("0.13.{lower}\t13.{lower}\tabc\t2026-12-15 10:00 UTC\tmacos", ("--mac",), False),
])
def test_each_platform_its_own_guard(mac, row, flags, stops):
    build, commit = f"13.{mac.count()}", mac.git("rev-parse", "HEAD")
    row = row.format(build=build, commit=commit, lower=mac.count() - 1, n=mac.count())
    mac_sent(mac, row)
    ran = mac.run(*flags, answers="y\n")
    assert (ran.returncode == 1) is stops, said(ran)
    if stops:
        assert (f"Build {build} isn't above a Mac build this Mac already sent, under any version - the line in\n"
                f"{mac.sent}:\n    {row}\nApple takes a Mac app's build numbers, across its versions, only rising, so it "
                "would refuse this one.") in ran.stderr
        assert mac.archives() == []
    else:
        assert len(mac.exports()) == 1


@pytest.mark.parametrize("mode", ["--export-only", "--archive-only"])
def test_a_mac_build_sent_before_is_said_and_gone_on_with_when_nothing_is_sent(mac, mode):
    row = "0.12.999\t13.999\tabc\t2026-12-15 10:00 UTC\tmacos"
    mac_sent(mac, row)
    ran = mac.run("--mac", mode, answers="y\n")
    assert ran.returncode == 0, said(ran)
    # (14 Dec) --export-only uploads nothing, though its export registers the build with App Store Connect
    said_so = (f"{mode} sends nothing, so going on." if mode == "--archive-only" else
               "--export-only uploads nothing (the export still registers the build with\nApp Store Connect), so going on.")
    assert (f"Build 13.{mac.count()} isn't above a Mac build this Mac already sent, under any version - the line in "
            f"sent.txt:\n    {row}\nApple would refuse to take it; {said_so}") in ran.stdout
    assert len(mac.archives()) == 1


# (14 Dec) `assetutil --info`'s answer, cut to the keys the check reads, as assetutil printed them for the builder's
# Mac Release build (the catalog's mac images) and for actool run on 8 Dec's set (the phone's 1024 alone)
def _icon(name: str, size: int, idiom: str) -> dict:
    return {"AssetType": "Icon Image", "Idiom": idiom, "Name": "AppIcon", "PixelHeight": size, "PixelWidth": size,
            "RenditionName": name}


HEADER = {"AssetStorageVersion": "Xcode 27.2 (27B52) via AssetCatalogAgent-AssetRuntime", "Platform": "macosx-ios"}
ASSETS = {
    "mac": [HEADER] + [_icon(f"AppIcon-mac-{points}{'' if scale == 1 else '@2x'}.png", points * scale, "universal")
                       for scale in (1, 2) for points in (16, 32, 128, 256, 512)]
           + [{"AssetType": "MultiSized Image", "Name": "AppIcon"}],
    "phone": [HEADER, _icon("AppIcon-1024.png", 1024, "pad"), {"AssetType": "MultiSized Image", "Name": "AppIcon"}],
}


# (24 Dec) and what it printed for ios/TV/TVIcon.xcassets compiled for tvOS, cut the same way: each stack with its layers
# (0 the back), the Top Shelf's pictures, and one of the flattened pictures actool adds under the icon's name
def _stack(width: int, height: int, scales: tuple, idiom: str) -> dict:
    return {"AssetType": "ImageStack", "Name": "Icon", "Idiom": idiom, "CanvasWidth": width, "CanvasHeight": height,
            "LayerCount": 2, "Layers": [{"AssetType": "Image", "LayerIndex": index, "Opaque": index == 0, "Scale": scale,
                                         "PixelWidth": width * scale, "PixelHeight": height * scale}
                                        for index in (0, 1) for scale in scales]}


def _shelf(name: str, width: int, height: int, scale: int) -> dict:
    return {"AssetType": "Image", "Name": name, "Idiom": "tv", "Opaque": True, "Scale": scale, "PixelWidth": width * scale,
            "PixelHeight": height * scale, "RenditionName": f"{name}{'' if scale == 1 else '@2x'}.png"}


ASSETS["tv"] = [{**HEADER, "Platform": "atv"}, _shelf("Shelf", 1920, 720, 1), _shelf("Shelf", 1920, 720, 2),
                _shelf("ShelfWide", 2320, 720, 1), _shelf("ShelfWide", 2320, 720, 2),
                {"AssetType": "Image", "Name": "Icon", "Idiom": "tv", "Opaque": True, "Scale": 1, "PixelWidth": 400,
                 "PixelHeight": 240, "RenditionName": "ZZZZFlattenedImage-1.1.0-gamut0"},
                _stack(400, 240, (1, 2), "universal"), _stack(1280, 768, (1,), "marketing")]

MAC_REFUSALS = [
    ({"archive_fails": 1}, "The archive failed"),
    ({"bundle_id": "maccatalyst.net.lizardlounge.deadwax"}, "it would be another app"),
    ({"made_build": "13"}, "not 0.13"),
    ({"made_version": "0.13"}, "The archive is 0.13 (13."),
    # (14 Dec) the icon compiled from the catalog, as Apple wants a Mac Catalyst app's: Assets.car, CFBundleIconName
    # (the first Mac upload was refused without it), and the icns actool writes for the Dock and Finder
    ({"no_icns": 1}, "The archive has no icon for the Dock and Finder: Contents/Resources/AppIcon.icns"),
    ({"empty_icns": 1}, "The archive has no icon for the Dock and Finder: Contents/Resources/AppIcon.icns"),
    ({"drop": "CFBundleIconFile"}, "named by CFBundleIconFile AppIcon"),
    ({"mac_no_catalog": 1}, "The archive has no Contents/Resources/Assets.car: Apple refuses a Mac Catalyst app"),
    # (14 Dec) an Assets.car of the phone's square alone (8 Dec's set compiled to one, a CFBundleIconName and an icns)
    ({"assets": "phone"}, "The archive's Assets.car doesn't hold the Mac's icon: no AppIcon from AppIcon-mac-512@2x.png "
                          "at 1024x1024 in it (its AppIcon: AppIcon-1024.png 1024x1024). Built from an icon set without "
                          "the Mac's images, its icon is the phone's square. Nothing was sent."),
    ({"assets": "unread"}, "The archive's Assets.car doesn't hold the Mac's icon: assetutil --info said nothing JSON "
                           "could be read from."),
    ({"drop": "CFBundleIconName"}, "doesn't name its icon (CFBundleIconName AppIcon): Apple refuses a Mac Catalyst app"),
    ({"set": '{"CFBundleIconName": "Icon"}'}, "doesn't name its icon (CFBundleIconName AppIcon)"),
    ({"no_privacy": 1}, "no Contents/Resources/PrivacyInfo.xcprivacy"),
    ({"drop": "LSApplicationCategoryType"}, "no LSApplicationCategoryType public.app-category.music"),
    ({"drop": "ITSAppUsesNonExemptEncryption"}, "doesn't say ITSAppUsesNonExemptEncryption NO"),
    ({"set": '{"ITSAppUsesNonExemptEncryption": true}'}, "doesn't say ITSAppUsesNonExemptEncryption NO"),
    ({"set": '{"LSMinimumSystemVersion": "13.0"}'}, "LSMinimumSystemVersion isn't 14.0"),
    ({"archs": "x86_64 arm64"}, "The archive is built for 'x86_64 arm64', not arm64 alone"),
    ({"signed": {"com.apple.security.network.client": True,
                 "com.apple.security.files.user-selected.read-write": True}}, "no App Sandbox"),
    ({"signed": dict(MAC_ENTITLEMENTS, **{"keychain-access-groups": ["X.net.lizardlounge.deadwax"]})},
     "which need a provisioning profile"),
]


def mac_fake(mac, fake: dict) -> dict:
    fake = dict(fake)
    if "signed" in fake:
        mac.signed.write_bytes(plistlib.dumps(fake.pop("signed")))
    return fake


@pytest.mark.parametrize("fake, words", MAC_REFUSALS)
def test_a_mac_archive_that_isnt_right_is_never_sent(mac, fake, words):
    ran = mac.run("--mac", answers="y\n", **mac_fake(mac, fake))
    assert ran.returncode == 1 and words in ran.stderr, said(ran)
    assert "Nothing was sent" in ran.stderr and mac.exports() == [] and not mac.sent.exists()
    assert "[y/N]" not in ran.stderr                     # never even asked about


def test_the_helper_finds_the_macs_icon_in_assetutils_answer(tmp_path):
    """(14 Dec) install_helper.py mac_icon: the AppIcon made from AppIcon-mac-512@2x.png at 1024x1024, or what's there."""
    def reads(content) -> str:
        path = tmp_path / "assets.json"
        path.write_text(content if isinstance(content, str) else json.dumps(content), encoding="utf-8")
        return subprocess.run([sys.executable, str(SCRIPTS / "install_helper.py"), "mac_icon", str(path)],
                              capture_output=True, text=True, check=True).stdout.strip()
    assert reads(ASSETS["mac"]) == "ok"
    assert reads(ASSETS["phone"]) == ("no AppIcon from AppIcon-mac-512@2x.png at 1024x1024 in it (its AppIcon: "
                                      "AppIcon-1024.png 1024x1024)")
    # the size alone isn't enough, nor the name at another size, nor another set's rendition of that name
    assert reads([HEADER, _icon("AppIcon-mac-512@2x.png", 512, "universal")]).startswith("no AppIcon from")
    assert reads([HEADER, dict(_icon("AppIcon-mac-512@2x.png", 1024, "universal"), Name="Other")]) == (
        "no AppIcon from AppIcon-mac-512@2x.png at 1024x1024 in it (its AppIcon: none)")
    assert reads([HEADER]) == "no AppIcon from AppIcon-mac-512@2x.png at 1024x1024 in it (its AppIcon: none)"
    assert reads("") == "assetutil --info said nothing JSON could be read from"
    assert reads({"Name": "AppIcon"}) == "assetutil --info's answer isn't a list"


@pytest.mark.parametrize("fake, words", [MAC_REFUSALS[4], MAC_REFUSALS[7], MAC_REFUSALS[8], MAC_REFUSALS[10],
                                         MAC_REFUSALS[17], MAC_REFUSALS[18]])
@pytest.mark.parametrize("mode", ["--archive-only", "--export-only"])
def test_the_macs_checks_hold_in_each_mode(mac, mode, fake, words):
    ran = mac.run("--mac", mode, answers="y\n", **mac_fake(mac, fake))
    assert ran.returncode == 1 and words in ran.stderr, said(ran)
    assert mac.exports() == [] and "What the archive holds" not in ran.stdout and "[y/N]" not in ran.stderr


def test_mac_archive_only_says_what_it_holds_and_stops(mac):
    ran = mac.run("--mac", "--archive-only")
    assert ran.returncode == 0, said(ran)
    out, count = ran.stdout, mac.count()
    [archive] = mac.archives()
    assert MAC_DESTINATION in archive
    assert mac.exports() == [] and not mac.options.exists() and not mac.sent.exists()
    for key, value in (("CFBundleIdentifier", BUNDLE_ID), ("CFBundleShortVersionString", f"0.13.{count}"),
                       ("CFBundleVersion", f"13.{count}"), ("CFBundleIconName", "AppIcon"),
                       ("ITSAppUsesNonExemptEncryption", "NO"), ("LSMinimumSystemVersion", "14.0"),
                       ("LSApplicationCategoryType", "public.app-category.music"), ("CFBundleIconFile", "AppIcon"),
                       ("CFBundleSupportedPlatforms", "MacOSX")):
        assert re.search(rf"^  {key} +{re.escape(value)}$", out, re.M), key
    assert "\nIn Contents and Contents/Resources:\n" in out and "MISSING" not in out
    for name in ("Assets.car", "AppIcon.icns", "PrivacyInfo.xcprivacy"):
        assert re.search(rf"^  {re.escape(name)} +\d+ bytes$", out, re.M), name
    assert "  Authority=Apple Development: A Tester (ZZ99ZZ99ZZ)" in out
    # no profile in it, as install-mac.sh's builds have none - nothing to decode
    assert "  profile: none - the archive has no Contents/embedded.provisionprofile\n" in out
    assert mac.called("security") == []
    assert ("No export ran, so no distribution certificate was made. To send this build: testflight.sh --mac (or --mac "
            "--export-only\nfor a .pkg), which archives again from the same commit.") in out
    assert "[y/N]" not in ran.stderr


def test_mac_archive_only_reads_a_profile_xcode_embedded_after_all(mac):
    ran = mac.run("--mac", "--archive-only", profile=1)
    assert ran.returncode == 0, said(ran)
    app = (f"{mac.sent.parent}/archives/deadwax-mac-0.13.{mac.count()}-13.{mac.count()}.xcarchive/Products/Applications/"
           "Deadwax.app")
    [read] = mac.called("security")
    assert read.startswith(f"security cms -D -i {app}/Contents/embedded.provisionprofile -o ")
    assert re.search(r"^  profile: .* - development, team AB12CD34EF, runs until ", ran.stdout, re.M)
    assert re.search(r"^  embedded\.provisionprofile +\d+ bytes$", ran.stdout, re.M)


@pytest.mark.parametrize("answers, goes", [("", False), ("\n", False), ("y\n", True)])
def test_mac_export_only_asks_leaves_the_pkg_and_sends_nothing(mac, answers, goes):
    ran = mac.run("--mac", "--export-only", answers=answers)
    count = mac.count()
    question = ("Make the team's Mac Installer Distribution certificate and the Mac's App Store profile (the first time) "
                f"and export deadwax 0.13.{count} (13.{count}) for the Mac? {REGISTERS} [y/N]")
    assert ran.stderr.count(question) == 1 and (ran.returncode == 0) is goes, said(ran)
    assert "The first Mac send" not in said(ran) and not mac.sent.exists()
    assert len(mac.exports()) == (1 if goes else 0)
    if goes:
        pkg = mac.sent.parent / "export" / f"mac-0.13.{count}-13.{count}" / "deadwax.pkg"
        assert plistlib.loads(mac.options.read_bytes()) == dict(OPTIONS, destination="export")
        assert "Exporting the .pkg (--export-only: nothing is uploaded)" in ran.stdout and f"\n{pkg}\n" in ran.stdout
        assert "The export registered this version and build with App Store Connect all the same." in ran.stdout
        assert f"Exported deadwax 0.13.{count} (13.{count}) for the Mac, ios at " in ran.stdout
        assert "drag the .pkg onto it." in ran.stdout
    else:
        assert "Nothing was exported and no certificate was made. The archive is kept: " in ran.stderr


def test_apples_refusal_of_the_mac_offers_the_pkg(mac):
    ran = mac.run("--mac", answers="y\n", export_fails=1)
    assert ran.returncode == 1 and "ITMS-90713: Missing Info.plist value - the test's own words" in ran.stderr
    assert "run again with --mac --export-only for a .pkg\nto send with Apple's Transporter app" in ran.stderr
    assert not mac.sent.exists()


# ----------------------------------------------------------------------------- --tv (24 Dec)

MAKES = (" It makes the group the app and its Top Shelf share, the Top Shelf's own App ID and their two tvOS App Store profiles, "
         "and turns on App Groups for deadwax's own App ID, which the iPhone and the Mac use too, unless an export did already.")
FIRST_UPLOAD = " The first upload keeps the tvOS platform on the app's record for good."


def tv_question(mac) -> str:
    return mac_question(mac).replace("for the Mac", "for the Apple TV")


def test_a_tv_dry_run_says_an_archive_no_certificate_signs_and_never_the_team(mac):
    iphone = mac.run("--dry-run")
    ran = mac.run("--tv", "--dry-run")
    assert ran.returncode == 0, said(ran)
    version, build = f"0.13.{mac.count()}", f"13.{mac.count()}"
    [archive] = [line for line in ran.stdout.splitlines() if "would archive: " in line]
    for part in ("-scheme DeadwaxTV ", "-configuration Release", " -destination generic/platform=tvOS -derivedDataPath ",
                 f"deadwax-build-testflight/archives/deadwax-tv-{version}-{build}.xcarchive CODE_SIGNING_ALLOWED=NO "
                 f"MARKETING_VERSION={version} CURRENT_PROJECT_VERSION={build} archive"):
        assert part in archive, part
    # nothing on the archive that asks Apple for a development profile, or for a device to be registered
    assert "-allowProvisioning" not in archive
    assert "would sign its app and its Top Shelf's extension ad hoc, with no certificate, for the group they share " \
        f"({GROUP})\n" in ran.stdout
    [export] = [line for line in ran.stdout.splitlines() if "would export: " in line]
    assert f"/export/tv-{version}-{build} " in export and export.endswith(" -allowProvisioningUpdates")
    #? before it, one to disk that is read
    [first] = [line for line in ran.stdout.splitlines() if "would export to disk: " in line]
    assert f"/export/tv-{version}-{build}-read " in first and ran.stdout.index(first) < ran.stdout.index(export)
    assert "nothing uploaded, unless it is right" in ran.stdout and "to disk" not in iphone.stdout + mac.run("--mac", "--dry-run").stdout
    # the iPhone's options, the team id shown as <team> - and nowhere in the run
    assert options_said(ran) == [line.replace(TEAM, "<team>") for line in options_said(iphone)] != []
    assert "Signing with team <team> (" in ran.stdout and TEAM not in said(ran) and TEAM in iphone.stdout
    assert f"would ask, answered only by a typed y: {tv_question(mac)}{MAKES}{FIRST_UPLOAD}\n" in ran.stdout
    assert mac.called("xcodebuild") == ["xcodebuild -version"] * 3
    ran = mac.run("--tv", "--export-only", "--dry-run")
    assert f"would leave {mac.sent.parent}/export/tv-{version}-{build}/Deadwax.ipa for Transporter" in ran.stdout
    assert "would export to disk" not in ran.stdout


@pytest.mark.parametrize("answers", ["", "\n", "n\n", "yes\n", "y\n"])
@pytest.mark.parametrize("first", [True, False])
def test_the_tvs_question_word_for_word_and_only_a_typed_y_sends(mac, answers, first):
    #? the Mac's send isn't the Apple TV's first; an Apple TV's is
    mac_sent(mac, f"0.13.0\t13.0\tabc\t2026-12-24 10:00 UTC\t{'macos' if first else 'tvos'}")
    ran = mac.run("--tv", answers=answers)
    goes = answers.startswith("y")
    question = tv_question(mac) + MAKES + (FIRST_UPLOAD if first else "") + " [y/N] "
    assert [line for line in ran.stderr.splitlines() if "Send deadwax" in line] == [question], said(ran)
    assert len(mac.archives()) == 1 and (ran.returncode == 0) is goes and len(mac.exports()) == (2 if goes else 0)
    rows = mac.sent.read_text(encoding="utf-8").splitlines()[1:]
    assert len(rows) == (1 if goes else 0) and all(row.endswith(" UTC\ttvos") and row.count("\t") == 4 for row in rows)


def test_a_tv_run_archives_checks_and_sends(mac):
    ran = mac.run("--tv", answers="y\n")
    assert ran.returncode == 0, said(ran)
    count, commit, folder = mac.count(), mac.git("rev-parse", "HEAD"), mac.sent.parent
    app = f"{folder}/archives/deadwax-tv-0.13.{count}-13.{count}.xcarchive/Products/Applications/Deadwax.app"
    assert [call for call in mac.called("xcrun") if "assetutil" in call] == [f"xcrun assetutil --info {app}/Assets.car"]
    assert (f"deadwax 0.13.{count} (13.{count}) for the Apple TV, {BUNDLE_ID}: tvOS 17, audio in the background, encryption\n"
            "answer, privacy manifest, its layered icon and both Top Shelf pictures, and its Top Shelf's extension in place.\n") in ran.stdout
    assert "Archiving (Release, for the Apple TV)" in ran.stdout
    assert plistlib.loads(mac.options.read_bytes()) == OPTIONS                     # the iPhone's options
    assert f"== Sent deadwax 0.13.{count} (13.{count}) for the Apple TV, ios at {commit[:7]}, " in ran.stdout
    assert "then TestFlight on the Apple TV offers it." in ran.stdout
    assert re.fullmatch(rf"0\.13\.{count}\t13\.{count}\t{commit}\t\d{{4}}-\d\d-\d\d \d\d:\d\d UTC\ttvos\n",
                        mac.sent.read_text(encoding="utf-8"))
    assert (folder / "last-tv-archive.log").is_file() and (folder / "last-tv-export.log").is_file()
    assert not (folder / "last-archive.log").exists() and not (folder / "last-mac-archive.log").exists()
    # (27 Dec) no certificate signs the archive: codesign does, ad hoc, the extension first and the app over it, each with
    # the one entitlements file, and what each then holds is read back
    entitlements, extension = f"{mac.repo}/ios/Config/TV.entitlements", f"{app}/PlugIns/DeadwaxTVShelf.appex"
    assert [call for call in mac.called("codesign") if "/ipa/" not in call] == [
        f"codesign --force --sign - --timestamp=none --entitlements {entitlements} {extension}",
        f"codesign --force --sign - --timestamp=none --entitlements {entitlements} {app}",
        f"codesign -d --entitlements - --xml {app}", f"codesign -d --entitlements - --xml {extension}"]
    #? an export to disk, read, and only then the one that uploads
    calls = mac.calls.read_text(encoding="utf-8").splitlines()
    exports = [n for n, call in enumerate(calls) if " -exportArchive " in call]
    reads = [n for n, call in enumerate(calls) if "/ipa/Payload/" in call]
    assert len(exports) == 2 and len(reads) == 4 and exports[0] < reads[0] and reads[-1] < exports[1]
    assert "-read -exportOptionsPlist" in calls[exports[0]] and "-read " not in calls[exports[1]]
    assert mac.called("lipo") == [] and TEAM not in said(ran)


@pytest.mark.parametrize("changed, words", [
    ({"app": {GROUPS: None}}, f"as the Apple TV app must be, its app: its {GROUPS} is (none), not {GROUP}"),
    ({"shelf": {GROUPS: None}}, f"its PlugIns/DeadwaxTVShelf.appex: its {GROUPS} is (none), not {GROUP}"),
    ({"shelf": {GROUPS: [GROUP, "group.other"]}}, f"its {GROUPS} is {GROUP}, group.other, not {GROUP}"),
    ({"app_profile": {GROUPS: []}}, f"its app: its profile's {GROUPS} is (an empty list), without {GROUP}"),
    ({"shelf_profile": {GROUPS: ["group.other"]}}, f"its profile's {GROUPS} is group.other, without {GROUP}"),
    ({"shelf": {"application-identifier": f"{TEAM}.{BUNDLE_ID}"}},
     f"its application-identifier is <team>.{BUNDLE_ID}, not <team>.{BUNDLE_ID}.TopShelf"),
    ({"ipa_shelf_build": "13.0"}, "This .ipa's Top Shelf extension isn't as it must be: its CFBundleVersion is 13.0, not 13."),
])
@pytest.mark.parametrize("mode", [(), ("--export-only",)])
def test_an_ipa_without_the_group_in_all_four_is_never_uploaded(mac, mode, changed, words):
    #? the app's and the extension's entitlements, and the profile of each: any one without it stops before the upload
    for name, held, path in (("app", TV_ENTITLEMENTS, mac.tv_signed), ("shelf", SHELF_ENTITLEMENTS, mac.shelf_signed)):
        if name in changed:
            path.write_bytes(plistlib.dumps({key: value for key, value in {**held, **changed[name]}.items() if value is not None}))
        if f"{name}_profile" in changed:
            (mac.tv_profile if name == "app" else mac.shelf_profile).write_bytes(tv_profile(BUNDLE_ID, **changed[f"{name}_profile"]))
    ran = mac.run("--tv", *mode, answers="y\n", **({"ipa_shelf_build": "13.0"} if "ipa_shelf_build" in changed else {}))
    assert ran.returncode == 1 and words in ran.stderr, said(ran)
    assert "Don't send it. Nothing was uploaded." in ran.stderr and TEAM not in said(ran)
    assert len(mac.exports()) == 1 and not mac.sent.exists() and "Upload succeeded" not in said(ran)
    assert plistlib.loads(mac.options.read_bytes())["destination"] == "export"


def test_a_stray_file_in_the_tvs_folder_stops_the_tvs_run_alone(mac):
    (mac.repo / ".gitignore").write_text(".DS_Store\nios/Config/Local.xcconfig\n*.orig\n", encoding="utf-8")
    mac.commit("App2.swift", folder="ios/TV")
    mac.git("push", "-q", "origin", "ios")
    (mac.repo / "ios" / "TV" / "Old.swift.orig").write_text("x", encoding="utf-8")
    ran = mac.run("--tv", "--dry-run")
    assert ran.returncode == 1 and "Files no commit holds are in ios/App, ios/TV, ios/TVShelf or ios/DeadwaxKit/Sources" in ran.stderr
    assert "ios/TV/Old.swift.orig" in ran.stderr
    assert mac.run("--dry-run").returncode == 0


#? each platform's own row stops it, and no other platform's does: all nine
@pytest.mark.parametrize("run", ["", "macos", "tvos"])
@pytest.mark.parametrize("row", ["", "macos", "tvos"])
def test_a_platforms_row_is_no_other_platforms(mac, run, row):
    commit, count = mac.git("rev-parse", "HEAD"), mac.count()
    mac_sent(mac, f"0.13.{count}\t13.{count}\t{commit}\t2026-12-24 10:00 UTC" + (f"\t{row}" if row else ""))
    ran = mac.run(*{"": (), "macos": ("--mac",), "tvos": ("--tv",)}[run], answers="y\n")
    assert (ran.returncode == 1) is (run == row), said(ran)
    assert len(mac.archives()) == (0 if run == row else 1)
    if run == row == "tvos":
        assert (f"Build 13.{count} isn't above an Apple TV build this Mac already sent, under any version - the line in"
                in ran.stderr)
        assert ("Apple takes an Apple TV app's build numbers, across its versions, only rising, so it would refuse this one."
                in ran.stderr)


@pytest.mark.parametrize("version", ["0.12.999", "0.14.999"])
def test_the_tvs_builds_rise_across_its_versions(mac, version):
    mac_sent(mac, f"{version}\t13.999\tabc\t2026-12-24 10:00 UTC\ttvos")
    ran = mac.run("--tv", answers="y\n")
    assert ran.returncode == 1 and "isn't above an Apple TV build" in ran.stderr and mac.archives() == []


def _pictures(change) -> list:
    """The Apple TV's catalog as assetutil says it, changed."""
    held = json.loads(json.dumps(ASSETS["tv"]))
    change(held)
    return held


def _stacks(held: list) -> list:
    return [item for item in held if item.get("AssetType") == "ImageStack"]


TV_REFUSALS = [
    ({"archive_fails": 1}, "The archive failed"),
    ({"bundle_id": "net.lizardlounge.deadwax.tv"}, "it would be another app"),
    ({"made_build": "13"}, "not 0.13"),
    ({"set": '{"DTPlatformName": "iphoneos"}'}, "isn't built for tvOS (DTPlatformName 'iphoneos')"),
    ({"set": '{"MinimumOSVersion": "27.0"}'}, "MinimumOSVersion isn't 17.0"),
    ({"set": '{"UIDeviceFamily": [1, 3]}'}, "UIDeviceFamily isn't 3, the Apple TV, alone"),
    ({"drop": "UIBackgroundModes"}, "UIBackgroundModes isn't audio alone"),
    ({"drop": "ITSAppUsesNonExemptEncryption"}, "doesn't say ITSAppUsesNonExemptEncryption NO"),
    ({"set": '{"ITSAppUsesNonExemptEncryption": true}'}, "doesn't say ITSAppUsesNonExemptEncryption NO"),
    ({"no_privacy": 1}, "The archive has no PrivacyInfo.xcprivacy"),
    ({"no_catalog": 1}, "The archive has no Assets.car"),
    ({"assets": "unread"}, "assetutil --info said nothing JSON could be read from"),
    ({"assets": "mac"}, "no layered Icon of 400x240 for the Home Screen; no layered Icon of 1280x768 for the App Store; no Shelf"),
    ({"drop": "CFBundleIcons"}, "its Info.plist names no CFBundleIcons (its primary icon)"),
    ({"set": '{"TVTopShelfImage": {"TVTopShelfPrimaryImage": "Shelf"}}'}, "its Info.plist names no TVTopShelfPrimaryImageWide"),
    #? (27 Dec) its Top Shelf's extension: none, two, one that isn't the app's, and a signature that hasn't the group
    ({"no_shelf": 1}, "The archive's Top Shelf extension isn't as it must be: its PlugIns hold nothing, not DeadwaxTVShelf.appex alone"),
    ({"two_shelves": 1}, "its PlugIns hold ['DeadwaxTVShelf.appex', 'Other.appex'], not"),
    ({"shelf_set": '{"CFBundleIdentifier": "net.lizardlounge.deadwax.other"}'},
     "its CFBundleIdentifier is net.lizardlounge.deadwax.other, not net.lizardlounge.deadwax.TopShelf"),
    ({"shelf_set": '{"CFBundleShortVersionString": "0.13"}'}, "its CFBundleShortVersionString is 0.13, not 0.13."),
    ({"shelf_set": '{"UIDeviceFamily": [1, 3]}'}, "its UIDeviceFamily is 1, 3, not 3"),
    ({"shelf_set": '{"NSExtension": {}}'}, "its NSExtensionPointIdentifier is (none), not com.apple.tv-top-shelf"),
    ({"shelf_no_privacy": 1}, "it has no PrivacyInfo.xcprivacy"),
    ({"sign_fails": 1}, "The archive's PlugIns/DeadwaxTVShelf.appex couldn't be signed ad hoc"),
    ({"lost": "app"}, "The archive's app wasn't signed as it must be: its entitlements couldn't be read"),
    ({"lost": "appex"}, "The archive's PlugIns/DeadwaxTVShelf.appex wasn't signed as it must be: its entitlements couldn't be read"),
]


@pytest.mark.parametrize("fake, words", TV_REFUSALS)
def test_a_tv_archive_that_isnt_right_is_never_sent(mac, fake, words):
    ran = mac.run("--tv", answers="y\n", **fake)
    assert ran.returncode == 1 and words in ran.stderr, said(ran)
    assert "Nothing was sent" in ran.stderr and mac.exports() == [] and not mac.sent.exists()
    assert "[y/N]" not in ran.stderr                     # never even asked about


@pytest.mark.parametrize("change, words", [
    (lambda held: None, "ok"),
    (lambda held: held.remove(_stacks(held)[1]), "no layered Icon of 1280x768 for the App Store"),
    (lambda held: held.remove(_stacks(held)[0]), "no layered Icon of 400x240 for the Home Screen"),
    (lambda held: _stacks(held)[0]["Layers"].pop(3), "the Home Screen's Icon has 1 of the two layers it needs at 2x"),
    (lambda held: _stacks(held)[1]["Layers"].pop(0), "the App Store's Icon has 1 of the two layers it needs at 1x"),
    (lambda held: _stacks(held)[0]["Layers"][2].update(PixelWidth=300), "a layer of the Home Screen's Icon isn't 400x240 at 1x"),
    (lambda held: _stacks(held)[0]["Layers"][1].update(Opaque=False), "the back layer of the Home Screen's Icon isn't opaque at 2x"),
    (lambda held: _stacks(held)[1]["Layers"][0].pop("Opaque"), "the back layer of the App Store's Icon isn't opaque at 1x"),
    (lambda held: held.pop(2), "no Shelf of 3840x1440 at 2x"),
    (lambda held: held.pop(3), "no ShelfWide of 2320x720 at 1x"),
    (lambda held: held[4].update(Opaque=False), "ShelfWide isn't opaque at 2x"),
    (lambda held: held[1].update(Name="Other"), "no Shelf of 1920x720 at 1x"),
])
def test_the_helper_holds_the_tvs_pictures_to_what_apple_takes(tmp_path, change, words):
    (tmp_path / "assets.json").write_text(json.dumps(_pictures(change)), encoding="utf-8")
    (tmp_path / "Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIcons": {"CFBundlePrimaryIcon": "Icon"},
        "TVTopShelfImage": {"TVTopShelfPrimaryImage": "Shelf", "TVTopShelfPrimaryImageWide": "ShelfWide"}}))
    ran = subprocess.run([sys.executable, str(SCRIPTS / "install_helper.py"), "tv_icon", str(tmp_path / "assets.json"),
                          str(tmp_path / "Info.plist")], capture_output=True, text=True, check=True)
    assert ran.stdout == words + "\n"


def test_tv_archive_only_says_what_it_holds_and_stops(mac):
    ran = mac.run("--tv", "--archive-only")
    assert ran.returncode == 0, said(ran)
    assert mac.exports() == [] and not mac.sent.exists() and "[y/N]" not in ran.stderr
    for key, value in (("CFBundleIdentifier", BUNDLE_ID), ("MinimumOSVersion", "17.0"), ("UIDeviceFamily", "3"),
                       ("DTPlatformName", "appletvos"), ("UIBackgroundModes", "audio"), ("CFBundleIcons (its primary icon)", "Icon"),
                       ("TVTopShelfPrimaryImage", "Shelf"), ("TVTopShelfPrimaryImageWide", "ShelfWide")):
        assert re.search(rf"^  {re.escape(key)} +{re.escape(value)}$", ran.stdout, re.M), key
    assert "MISSING" not in ran.stdout and TEAM not in said(ran)
    #? the archive half of the Top Shelf's proof: both signatures said, and the group all they hold
    held = f"  {GROUPS:<40}{GROUP}\n"
    assert ("\nSigned ad hoc, with no certificate (no Apple TV is registered with the team; the export signs it, for App Store "
            f"Connect):\nDeadwax.app:\n{held}PlugIns/DeadwaxTVShelf.appex:\n{held}") in ran.stdout
    assert mac.called("security") == [] and len(mac.called("codesign")) == 4 and "\nSigned:" not in ran.stdout
    assert "To send this build: testflight.sh --tv (or --tv --export-only\nfor an .ipa)" in ran.stdout


@pytest.mark.parametrize("answers, goes", [("", False), ("\n", False), ("y\n", True)])
def test_tv_export_only_reads_back_what_the_ipa_was_signed_with(mac, answers, goes):
    ran = mac.run("--tv", "--export-only", answers=answers)
    count = mac.count()
    question = ("Make the team's distribution certificate (the first time) and export deadwax "
                f"0.13.{count} (13.{count}) for the Apple TV? {REGISTERS}{MAKES} [y/N] ")
    assert [line for line in ran.stderr.splitlines() if "Make the team's" in line] == [question], said(ran)
    assert (ran.returncode == 0) is goes and len(mac.exports()) == (1 if goes else 0) and not mac.sent.exists()
    assert "keeps the tvOS platform" not in said(ran)                  # nothing is uploaded, so nothing is kept
    if not goes:
        return
    assert plistlib.loads(mac.options.read_bytes()) == dict(OPTIONS, destination="export")
    out = ran.stdout
    #? the app and its extension, each with its id, version and build, entitlements and profile
    assert (f"== What the .ipa was signed with (the team id shown as <team>)\nDeadwax.app: {BUNDLE_ID} 0.13.{count} (13.{count})\n"
            "Its entitlements:\n") in out
    assert f"\nPlugIns/DeadwaxTVShelf.appex: {BUNDLE_ID}.TopShelf 0.13.{count} (13.{count})\nIts entitlements:\n" in out
    assert len(re.findall(rf"^  {re.escape(GROUPS)} +{re.escape(GROUP)}$", out, re.M)) == 2 + 2          # and in the archive's two
    assert len(re.findall(rf"^  its groups +{re.escape(GROUP)}$", out, re.M)) == 2
    for key, value in (("application-identifier", f"<team>.{BUNDLE_ID}"), ("application-identifier", f"<team>.{BUNDLE_ID}.TopShelf"), ("keychain-access-groups", f"<team>.{BUNDLE_ID}"),
                       ("get-task-allow", "NO"), ("beta-reports-active", "YES"), ("com.apple.developer.team-identifier", "<team>"),
                       ("name", f"tvOS Team Store Provisioning Profile: {BUNDLE_ID}"), ("platform", "tvOS"),
                       ("kind", "for App Store Connect")):
        assert re.search(rf"^  {re.escape(key)} +{re.escape(value)}$", out, re.M), key
    assert re.search(rf"^  runs until +\w{{3}} \d+ \w{{3}} {datetime.now().year + 1}, \d\d:\d\d$", out, re.M)
    assert TEAM not in said(ran)


@pytest.mark.parametrize("signed, words", [
    ({"application-identifier": None}, "it has no application-identifier"),
    ({"application-identifier": f"ZZ99ZZ99ZZ.{BUNDLE_ID}"},
     f"its application-identifier is <another prefix>.{BUNDLE_ID}, not <team>.{BUNDLE_ID}"),
    ({"application-identifier": f"{TEAM}.*"}, f"its application-identifier is <team>.*, not <team>.{BUNDLE_ID}"),
    (None, "its entitlements couldn't be read"),
])
def test_an_ipa_without_its_own_identifier_is_stopped(mac, signed, words):
    if signed is not None:
        held = {key: value for key, value in {**TV_ENTITLEMENTS, **signed}.items() if value is not None}
        mac.tv_signed.write_bytes(plistlib.dumps(held))
    ran = mac.run("--tv", "--export-only", answers="y\n", **({"unsigned": 1} if signed is None else {}))
    assert ran.returncode == 1, said(ran)
    assert f"This .ipa isn't signed as the Apple TV app must be, its app: {words}" in ran.stderr
    assert "Don't send it. Nothing was uploaded." in ran.stderr and "ZZ99ZZ99ZZ" not in said(ran) and TEAM not in said(ran)


def test_an_ipa_that_wont_open_is_said(mac):
    ran = mac.run("--tv", "--export-only", answers="y\n", bad_ipa=1)
    assert ran.returncode == 1 and "The .ipa couldn't be opened to read what it was signed with: " in ran.stderr


def test_apples_refusal_of_the_tv_never_prints_the_team(mac):
    ran = mac.run("--tv", answers="y\n", export_fails="upload")
    assert ran.returncode == 1 and "error: No profiles for team <team>" in ran.stderr and TEAM not in said(ran)
    assert "run again with --tv --export-only for an .ipa" in ran.stderr and not mac.sent.exists() and len(mac.exports()) == 2
    #? (27 Dec) the first of the two refused: nothing goes on to the one that uploads
    ran = mac.run("--tv", answers="y\n", export_fails="export")
    assert ran.returncode == 1 and "error: No profiles for team <team>" in ran.stderr and TEAM not in said(ran)
    assert "Not sent: the export failed; the whole log is " in ran.stderr and not mac.sent.exists() and len(mac.exports()) == 3
    #? the iPhone's says what Apple said, as it did
    assert f"error: No profiles for team {TEAM}" in mac.run(answers="y\n", export_fails=1).stderr


# (24 Dec) What Xcode's log says when it refuses, in the shapes it says it: (as it said it, as a --tv run shows it). The people,
# the addresses and the teams are made up
XCODE_SAYS = [
    ('    Signing Identity:     "Apple Development: A Tester (ZZ99ZZ99ZZ)"', '    Signing Identity:     "Apple Development: <name>"'),
    (f'error: "Apple Distribution: Test & Sons (Records) Ltd ({TEAM})" isn\'t in team {TEAM}',
     'error: "Apple Distribution: <name>" isn\'t in team <team>'),
    (f'error: Apple Distribution: A Tester ({TEAM}) has expired', "error: Apple Distribution: <name> has expired"),
    ("error: Apple Development: A Tester has expired", "error: Apple Development: <name>"),
    ("error: Apple Development: a.tester@example.com (ZZ99ZZ99ZZ)", "error: Apple Development: <name>"),
    ('error: Your session for "a_tester+dev@mail.example.co.uk" has expired (a@b.example).',
     'error: Your session for "<email>" has expired (<email>).'),
    #? nothing a person is named in is as Xcode said it
    ('error: No "Apple Distribution" signing certificate: invalid', 'error: No "Apple Distribution" signing certificate: invalid'),
    ("error: Icon-Back@2x.png invalid, @rpath/libswiftCore.dylib", "error: Icon-Back@2x.png invalid, @rpath/libswiftCore.dylib"),
]


@pytest.mark.parametrize("fails", ["archive_fails", "export_fails"])
def test_a_tv_run_that_fails_names_nobody(mac, fails):
    """Xcode's own lines, quoted when the archive or the export fails, hold the certificate's owner and the Apple Account's
    address. The log on this Mac keeps them; what is printed can be shown to anyone."""
    says = mac.tmp / "says"
    says.write_text("".join(line + "\n" for line, _ in XCODE_SAYS), encoding="utf-8")
    ran = mac.run("--tv", answers="y\n", says=says, **{fails: 1})
    assert ran.returncode == 1
    for line, shown in XCODE_SAYS:
        assert shown + "\n" in ran.stderr, (line, shown)
    for word in ("A Tester", "a.tester", "a_tester", "Records", "ZZ99ZZ99ZZ", "example.co", "b.example", TEAM):
        assert word not in said(ran), word
    log = mac.sent.parent / ("last-tv-archive.log" if fails == "archive_fails" else "last-tv-read-export.log")
    assert all(line in log.read_text(encoding="utf-8") for line, _ in XCODE_SAYS)
    #? the iPhone's and the Mac's: every line as Xcode said it
    for platform in ((), ("--mac",)):
        ran = mac.run(*platform, answers="y\n", says=says, **{fails: 1})
        assert ran.returncode == 1 and all(line + "\n" in ran.stderr for line, _ in XCODE_SAYS), said(ran)


def test_a_byte_that_isnt_text_stops_nothing():
    #? this Mac's sed, in a UTF-8 locale, stops at one with "illegal byte sequence" and the words after it are lost
    function = re.search(r"^shown\(\) \{\n.*?^\}\n", (SCRIPTS / "testflight.sh").read_text(encoding="utf-8"), re.S | re.M).group(0)
    said_by_it = b"error: b\xffd\nerror: Apple Distribution: \xc3\x89 T\xffster (ZZ99ZZ99ZZ)\nteam " + TEAM.encode() + b"\n"
    for tv, shown in ((1, b"error: b\xffd\nerror: Apple Distribution: <name>\nteam <team>\n"), (0, said_by_it)):
        ran = subprocess.run(["bash", "-c", f"tv={tv}; team={TEAM}; shown_team='<team>'\n{function}shown"], input=said_by_it,
                             capture_output=True, env=dict(os.environ, LC_ALL="en_US.UTF-8"), check=True)
        assert ran.stdout == shown


def _before_and_now(tmp_path) -> dict[str, FakeMac]:
    """The script and its helper before --tv (4ec5f6e1), and today's, each in a tree of its own made the same way."""
    before = {}
    for name in ("testflight.sh", "install_helper.py"):
        shown = subprocess.run(["git", "-C", str(REPO_ROOT), "show", f"4ec5f6e189d694c65c0c9624ee8be47e6c8ac528:ios/scripts/{name}"],
                               capture_output=True, text=True)
        if shown.returncode != 0:
            pytest.skip("this checkout hasn't the commit before --tv (a shallow clone, or an export)")
        before[name] = shown.stdout
    trees = {}
    for folder, scripts in (("before", before), ("now", {})):
        (tmp_path / folder).mkdir()
        tree = FakeMac(tmp_path / folder)
        for name, text in scripts.items():
            (tree.repo / "ios" / "scripts" / name).write_text(text, encoding="utf-8")
        (tree.repo / "second").write_text("a second commit in both", encoding="utf-8")
        tree.git("add", ".")
        tree.git("commit", "-qm", "second")
        tree.git("push", "-q", "origin", "ios")
        trees[folder] = tree
    return trees


def _as_words(tree: FakeMac, text: str) -> str:
    """The commit and the temporary folders, which differ from tree to tree, put as words."""
    text = text.replace(str(tree.tmp), "<tmp>").replace(tree.git("rev-parse", "HEAD")[:7], "<commit>")
    return re.sub(r"deadwax-testflight\.\w{6}", "<scratch>", text)


def test_the_iphones_and_the_macs_dry_runs_are_what_they_were(tmp_path):
    """Every line of them, from the script before --tv and from today's."""
    printed = []
    for tree in _before_and_now(tmp_path).values():
        said_by_it = []
        for rows in ((), ("0.13.1\t13.1\tabc\t2026-12-24 10:00 UTC\tmacos",), ("0.13.1\t13.999\tabc\t2026-12-24 10:00 UTC",)):
            mac_sent(tree, *rows)
            for platform in ((), ("--mac",)):
                for mode in ((), ("--archive-only",), ("--export-only",)):
                    ran = tree.run(*platform, *mode, "--dry-run")
                    said_by_it.append(_as_words(tree, f"{platform} {mode} {ran.returncode}\n{ran.stdout}\n-- stderr\n{ran.stderr}"))
        printed.append(said_by_it)
    assert len(printed[0]) == 18 and all("would archive: " in text or "isn't above" in text for text in printed[0])
    assert printed[0] == printed[1]


def test_the_iphones_and_the_macs_failures_are_what_they_were(tmp_path):
    """What they say when the archive or the export fails, word for word as the script before --tv said it."""
    says = tmp_path / "says"
    says.write_text("".join(line + "\n" for line, _ in XCODE_SAYS), encoding="utf-8")
    printed = []
    for tree in _before_and_now(tmp_path).values():
        printed.append([_as_words(tree, tree.run(*platform, answers="y\n", says=says, **{fails: 1}).stderr)
                        for platform in ((), ("--mac",)) for fails in ("archive_fails", "export_fails")])
    assert len(printed[0]) == 4 and all("Stopped: " in text and XCODE_SAYS[0][0] in text for text in printed[0])
    assert printed[0] == printed[1]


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
