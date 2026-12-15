#!/usr/bin/env python3
"""
install.sh's (and install-mac.sh's, and testflight.sh's) reading of what Apple's and GitHub's tools answer - JSON and
plists, which a shell script can't read well and macOS has no jq for. Run with Xcode's own python3 (`xcrun python3`), so
James installs nothing. Standard library only; tested on Linux by tests/test_ios_install.py and
tests/test_ios_install_mac.py.

    install_helper.py ci <runs.json>                  GitHub's ios.yml runs for one commit -> one line:
                                                       "success", "failure <url>", "running <url>" or "none"
    install_helper.py teams <xcode-defaults.xml>       the teams Xcode knows -> "TEAMID<TAB>name<TAB>free|paid" lines
    install_helper.py devices <devicectl.json> [name]  the paired iPhones it can reach now -> "identifier<TAB>name<TAB>iOS"
                                                       lines, the one named first when there is one
    install_helper.py expiry <profile.plist>           a provisioning profile -> "Thu 30 Oct, 14:02" within the next
                                                       seven days, "Wed 8 Dec 2027, 21:40" (the year) otherwise
    install_helper.py now                              this moment, said the same way (testflight.sh's)
    install_helper.py bundle <Deadwax.app>             an app bundle's Info.plist keys an upload reads, the files at
                                                       its root it looks for, its privacy manifest (testflight.sh's) -
                                                       a Mac's in Contents and Contents/Resources
    install_helper.py profile <profile.plist>          a provisioning profile -> its name, development or distribution,
                                                       its team and how long it runs
    install_helper.py sent <sent.txt> <version> <build> [macos]
                                                       testflight.sh's record read back -> the line of the highest
                                                       build sent under that version (0.13: as 0.13, or 0.13.<count>
                                                       since 12 Dec), when <build> isn't above it; the iPhone's rows
                                                       alone - or, with macos, the Mac's under any version
    install_helper.py setting <file.xcconfig> <KEY>    a setting's value in an xcconfig
    install_helper.py plist <file.plist> <key>         a plist's top-level value, as text ("" when it has none)
    install_helper.py entitlements <entitlements.plist>
                                                       the Mac app's signed entitlements (`codesign -d --entitlements -
                                                       --xml`) -> "ok", or what's wrong with them
    install_helper.py mac_icon <assetutil.json>        (14 Dec) the Mac's Assets.car as `assetutil --info` reads it ->
                                                       "ok" when its AppIcon was made from the catalog's mac images
                                                       (testflight.sh's), or what it holds instead
"""

from __future__ import annotations

import json
import plistlib
import re
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path


def ci(path: str) -> str:
    try:
        runs = json.loads(Path(path).read_text(encoding="utf-8")).get("workflow_runs") or []
    except (OSError, ValueError, AttributeError):
        return "unknown"
    if not runs:
        return "none"
    run = runs[0]     # newest first
    url = run.get("html_url") or ""
    if run.get("status") != "completed":
        return f"running {url}".strip()
    if run.get("conclusion") == "success":
        return "success"
    return f"failure {url}".strip()


def teams(path: str) -> list[str]:
    """Xcode's defaults (com.apple.dt.Xcode, as XML): IDEProvisioningTeamByIdentifier (Xcode 15 and
    later) or IDEProvisioningTeams (before) - each account's teams, with teamID, teamName and
    isFreeProvisioningTeam."""
    try:
        prefs = plistlib.loads(Path(path).read_bytes())
    except Exception:  # noqa: BLE001 - nothing readable is no teams
        return []
    found: dict[str, tuple[str, bool]] = {}
    for key in ("IDEProvisioningTeamByIdentifier", "IDEProvisioningTeams"):
        accounts = prefs.get(key)
        if not isinstance(accounts, dict):
            continue
        for entries in accounts.values():
            for team in entries if isinstance(entries, list) else []:
                if not isinstance(team, dict):
                    continue
                team_id = str(team.get("teamID", ""))
                if re.fullmatch(r"[A-Z0-9]{10}", team_id):
                    free = bool(team.get("isFreeProvisioningTeam")) or team.get("teamType") == "Personal Team"
                    found[team_id] = (str(team.get("teamName", "")), free)
    # a free Personal Team first: it is the one James has
    ordered = sorted(found.items(), key=lambda item: (not item[1][1], item[1][0]))
    return [f"{team_id}\t{name}\t{'free' if free else 'paid'}" for team_id, (name, free) in ordered]


def devices(path: str, wanted: str = "") -> list[str]:
    """`xcrun devicectl list devices --json-output`: result.devices, each with identifier,
    deviceProperties.name and osVersionNumber, hardwareProperties.platform, and
    connectionProperties.pairingState and tunnelState. devicectl lists every phone ever paired; one
    whose tunnelState is "unavailable" can't be reached now (no cable, and not on the network), so
    it isn't found - install.sh then says to connect it, rather than failing to install."""
    try:
        listed = json.loads(Path(path).read_text(encoding="utf-8"))["result"]["devices"]
    except (OSError, ValueError, KeyError, TypeError):
        return []
    phones = []
    for device in listed if isinstance(listed, list) else []:
        props = device.get("deviceProperties") or {}
        hardware = device.get("hardwareProperties") or {}
        connection = device.get("connectionProperties") or {}
        if hardware.get("platform") not in (None, "iOS") or hardware.get("deviceType") not in (None, "iPhone"):
            continue
        if connection.get("pairingState") not in (None, "paired"):
            continue
        if connection.get("tunnelState") == "unavailable":
            continue
        identifier = device.get("identifier") or hardware.get("udid")
        if not identifier:
            continue
        phones.append((identifier, props.get("name") or identifier, props.get("osVersionNumber") or "?"))
    phones.sort(key=lambda phone: phone[1] != wanted)
    return [f"{identifier}\t{name}\t{version}" for identifier, name, version in phones]


def moment(when: datetime, now: datetime | None = None) -> str:
    """A moment in the Mac's own time, as install.sh and testflight.sh say it: "Wed 18 Nov, 14:02" when it is within
    the next seven days, and with its year whenever it isn't - "Wed 8 Dec 2027, 21:40" (8 Dec: a paid team's profile
    runs a year, and its date read without one as next week's). A date already past says its year too."""
    if when.tzinfo is None:         # plistlib reads dates as naive UTC
        when = when.replace(tzinfo=timezone.utc)
    now = now or datetime.now(timezone.utc)
    if now.tzinfo is None:
        now = now.replace(tzinfo=timezone.utc)
    local = when.astimezone()
    if timedelta(0) <= when - now <= timedelta(days=7):
        return local.strftime("%a %-d %b, %H:%M")
    return local.strftime("%a %-d %b %Y, %H:%M")


def expiry(path: str, now: datetime | None = None) -> str:
    try:
        profile = plistlib.loads(Path(path).read_bytes())
    except Exception:  # noqa: BLE001
        return ""
    end = profile.get("ExpirationDate")
    if not isinstance(end, datetime):
        return ""
    return moment(end, now)


def _said(value) -> str:
    """A plist value in words: YES or NO, a list joined, nothing as "(none)"."""
    if value is None:
        return "(none)"
    if isinstance(value, bool):
        return "YES" if value else "NO"
    if isinstance(value, list):
        return ", ".join(_said(item) for item in value) or "(an empty list)"
    return str(value)


# what testflight.sh --archive-only says of the archive's Info.plist: what App Store Connect reads at an upload
BUNDLE_KEYS = ("CFBundleIdentifier", "CFBundleShortVersionString", "CFBundleVersion", "CFBundleIconName",
               "ITSAppUsesNonExemptEncryption", "MinimumOSVersion", "UIDeviceFamily", "DTPlatformName", "DTSDKName",
               "DTXcode")
# (14 Dec) and a Mac's (testflight.sh --mac): its icon by file, the category, the macOS it needs, its platform
MAC_KEYS = ("LSMinimumSystemVersion", "LSApplicationCategoryType", "CFBundleIconFile", "CFBundleSupportedPlatforms")
# and the files at the bundle's root an upload looks for (the icon's, the privacy manifest, the profile)
BUNDLE_FILES = re.compile(r"Assets\.car|AppIcon.*|PrivacyInfo\.xcprivacy|embedded\.(mobileprovision|provisionprofile)")


def bundle(path: str) -> list[str]:
    """(TestFlight, step 2) An app bundle in words, for testflight.sh --archive-only: its Info.plist's keys that an upload
    reads, the icon Info.plist names, the files at its root an upload looks for (with their sizes), and the privacy
    manifest's reasons. (14 Dec) A Mac's bundle (Contents/Info.plist) is read where it keeps them: its Info.plist and
    profile in Contents, the rest in Contents/Resources - its icon compiled from the catalog, as the phone's, so it wants
    Assets.car, and the AppIcon.icns actool writes beside it (the Dock's and Finder's)."""
    app = Path(path)
    mac = (app / "Contents" / "Info.plist").is_file()
    top = app / "Contents" if mac else app
    files = top / "Resources" if mac else app
    try:
        info = plistlib.loads((top / "Info.plist").read_bytes())
    except Exception as error:  # noqa: BLE001 - nothing readable is the finding
        return [f"its Info.plist couldn't be read: {error}"]
    lines = ["Info.plist:"]
    lines += [f"  {key:<34}{_said(info.get(key))}" for key in BUNDLE_KEYS + (MAC_KEYS if mac else ())]
    icons = info.get("CFBundleIcons")
    primary = icons.get("CFBundlePrimaryIcon", {}) if isinstance(icons, dict) else {}
    if isinstance(primary, dict):
        lines.append(f"  {'CFBundleIcons (its primary icon)':<34}CFBundleIconName {_said(primary.get('CFBundleIconName'))}; "
                     f"CFBundleIconFiles {_said(primary.get('CFBundleIconFiles'))}")
    lines.append("In Contents and Contents/Resources:" if mac else "At the bundle's root:")
    found = sorted(item for folder in {top, files} if folder.is_dir() for item in folder.iterdir()
                   if BUNDLE_FILES.fullmatch(item.name))
    lines += [f"  {item.name:<34}{item.stat().st_size} bytes" for item in found if item.is_file()]
    for wanted in ("Assets.car",) + (("AppIcon.icns",) if mac else ()) + ("PrivacyInfo.xcprivacy",):
        if not (files / wanted).is_file():
            lines.append(f"  {wanted:<34}MISSING")
    try:
        privacy = plistlib.loads((files / "PrivacyInfo.xcprivacy").read_bytes())
    except Exception:  # noqa: BLE001 - said above as missing, or unreadable here
        privacy = None
    if isinstance(privacy, dict):
        lines.append("PrivacyInfo.xcprivacy:")
        lines.append(f"  {'NSPrivacyTracking':<34}{_said(privacy.get('NSPrivacyTracking'))}")
        lines.append(f"  {'NSPrivacyCollectedDataTypes':<34}{_said(privacy.get('NSPrivacyCollectedDataTypes'))}")
        for entry in privacy.get("NSPrivacyAccessedAPITypes") or []:
            if isinstance(entry, dict):
                kind = str(entry.get("NSPrivacyAccessedAPIType", "")).removeprefix("NSPrivacyAccessedAPICategory")
                lines.append(f"  {kind:<34}{_said(entry.get('NSPrivacyAccessedAPITypeReasons'))}")
    return lines


def profile(path: str, now: datetime | None = None) -> str:
    """(TestFlight, step 2) A provisioning profile (`security cms -D` of embedded.mobileprovision) in one line: its name,
    whether it is a development one (get-task-allow, as install.sh's are) or for distribution, its team and how long
    it runs."""
    try:
        read = plistlib.loads(Path(path).read_bytes())
    except Exception:  # noqa: BLE001 - nothing readable says nothing
        return ""
    entitlements = read.get("Entitlements") if isinstance(read.get("Entitlements"), dict) else {}
    kind = "development" if entitlements.get("get-task-allow") is True or read.get("ProvisionedDevices") \
        else "distribution"
    teams = read.get("TeamIdentifier") or []
    end = read.get("ExpirationDate")
    until = f", runs until {moment(end, now)}" if isinstance(end, datetime) else ""
    return f"{read.get('Name', '(no name)')} - {kind}, team {_said(teams)}{until}"


def build_number(text: str) -> tuple[int, ...] | None:
    """A build number as Apple compares them: whole numbers between the dots, each compared as a number."""
    parts = text.split(".")
    return tuple(int(part) for part in parts) if all(part.isdigit() for part in parts) else None


def sent_under(sent: str, version: str) -> bool:
    """(12 Dec) Whether a version sent.txt holds was sent under Base.xcconfig's `version`: that version itself (every send
    before 12 Dec, "0.13") or that version and a count (each send since, "0.13.1095") - never another one ("0.130")."""
    return sent == version or (sent.startswith(version + ".") and sent[len(version) + 1:].isdigit())


def sent_before(path: str, version: str, build: str, platform: str = "") -> str:
    """(TestFlight, the fix round) testflight.sh's sent.txt read back - one line per upload: version, build, commit, UTC,
    tab-separated. Apple takes a version's build numbers only rising, so a build not above the highest one already
    sent for the version would be refused: that line, as read, or "" when the build is above them all (or none was
    sent). A line that isn't one of the script's is passed over. (12 Dec) Each send's version is its own now, so
    `version` is Base.xcconfig's and every send under it counts (sent_under): the guard still promises builds that
    only rise. (14 Dec) Each platform its own: a row with no fifth column is the iPhone's (every row before), one ending
    `macos` the Mac's - and Apple wants a Mac app's builds rising across all its versions, so with `platform` macos every
    Mac row counts, whatever its version. A fifth column of anything else is no row of the script's."""
    mine = build_number(build)
    try:
        lines = Path(path).read_text(encoding="utf-8").splitlines()
    except OSError:
        return ""
    highest: tuple[int, ...] | None = None
    line_of_it = ""
    for line in lines:
        fields = line.split("\t")
        ours = (fields[4] if len(fields) > 4 else "") == platform
        counts = ours and len(fields) >= 2 and (platform == "macos" or sent_under(fields[0], version))
        number = build_number(fields[1]) if counts else None
        if number is not None and (highest is None or number >= highest):
            highest, line_of_it = number, line
    return line_of_it if mine is not None and highest is not None and mine <= highest else ""


def setting(path: str, key: str) -> str:
    try:
        lines = Path(path).read_text(encoding="utf-8").splitlines()
    except OSError:
        return ""
    for line in lines:
        line = line.split("//", 1)[0].strip()
        name, sep, value = line.partition("=")
        if sep and name.strip() == key:
            return value.strip()
    return ""


def plist(path: str, key: str) -> str:
    try:
        value = plistlib.loads(Path(path).read_bytes()).get(key)
    except Exception:  # noqa: BLE001 - nothing readable has no value
        return ""
    if value is None:
        return ""
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


# What the Mac app must be signed with (the Mac app, slice 1 - notes/ios.md): the App Sandbox, the outgoing network and
# a file the person chooses read - and (slice 6) one they save written: the EQ's Open panel and its Save panel. All
# made from build settings (ENABLE_APP_SANDBOX, ENABLE_OUTGOING_NETWORK_CONNECTIONS, ENABLE_USER_SELECTED_FILES in
# Base.xcconfig), which need no provisioning profile - and no keychain access groups, which would. Read-only alone
# isn't enough since slice 6: the Save panel couldn't write.
MAC_ENTITLEMENTS = {"com.apple.security.app-sandbox": "App Sandbox",
                    "com.apple.security.network.client": "outgoing network connections",
                    "com.apple.security.files.user-selected.read-write":
                        "reading a file chosen in the Open panel and writing one saved in the Save panel"}


def entitlements(path: str) -> str:
    try:
        signed = plistlib.loads(Path(path).read_bytes())
    except Exception:  # noqa: BLE001 - nothing readable is the finding
        return "its entitlements couldn't be read (codesign -d --entitlements - --xml said nothing a plist could be read from)"
    if not isinstance(signed, dict):
        return "its entitlements aren't a dictionary"
    problems = [f"no {what} ({key})" for key, what in MAC_ENTITLEMENTS.items() if signed.get(key) is not True]
    if "keychain-access-groups" in signed or "com.apple.security.application-groups" in signed:
        problems.append("it asks for keychain access or app groups, which need a provisioning profile")
    return "; ".join(problems) or "ok"


# (14 Dec) the Mac's icon in its Assets.car. A set without the mac images (8 Dec's) compiles for the Mac too - to an
# Assets.car, a CFBundleIconName and an icns, all of the phone's square, its AppIcon a 1024x1024 rendition of
# AppIcon-1024.png - so the size alone can't tell the two apart: the file assetutil names (RenditionName) can.
MAC_ICON_RENDITION = "AppIcon-mac-512@2x.png"


def mac_icon(path: str) -> str:
    try:
        held = json.loads(Path(path).read_text(encoding="utf-8"))
    except Exception:  # noqa: BLE001 - nothing readable is the finding
        return "assetutil --info said nothing JSON could be read from"
    if not isinstance(held, list):
        return "assetutil --info's answer isn't a list"
    icons = [item for item in held if isinstance(item, dict) and item.get("Name") == "AppIcon"
             and item.get("AssetType") == "Icon Image"]
    if any(item.get("RenditionName") == MAC_ICON_RENDITION and item.get("PixelWidth") == 1024
           and item.get("PixelHeight") == 1024 for item in icons):
        return "ok"
    found = ", ".join(f"{item.get('RenditionName')} {item.get('PixelWidth')}x{item.get('PixelHeight')}" for item in icons)
    return f"no AppIcon from {MAC_ICON_RENDITION} at 1024x1024 in it (its AppIcon: {found or 'none'})"


def main(argv: list[str]) -> int:
    if argv[1:] == ["now"]:
        at = datetime.now(timezone.utc)
        print(moment(at, at))
        return 0
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    command, path, rest = argv[1], argv[2], argv[3:]
    if command == "ci":
        print(ci(path))
    elif command == "teams":
        print("\n".join(teams(path)))
    elif command == "devices":
        print("\n".join(devices(path, rest[0] if rest else "")))
    elif command == "expiry":
        print(expiry(path))
    elif command == "bundle":
        print("\n".join(bundle(path)))
    elif command == "profile":
        print(profile(path))
    elif command == "sent" and (len(rest) == 2 or rest[2:] == ["macos"]):
        print(sent_before(path, *rest))
    elif command == "setting" and rest:
        print(setting(path, rest[0]))
    elif command == "plist" and rest:
        print(plist(path, rest[0]))
    elif command == "entitlements":
        print(entitlements(path))
    elif command == "mac_icon":
        print(mac_icon(path))
    else:
        print(__doc__, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
