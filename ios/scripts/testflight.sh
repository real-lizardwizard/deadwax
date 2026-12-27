#!/bin/bash
# deadwax for iPhone, by TestFlight: the app built for Apple and sent to App Store Connect, where TestFlight hands it to
# the phones - James's one command for a new build, in place of a cable install on each phone. docs/ios.md "Getting
# the app by TestFlight" has what comes first (the paid Apple Developer Program, the app's record in App Store Connect,
# the testers) and what each phone does.
#
#     ios/scripts/testflight.sh [--mac | --tv] [--archive-only | --export-only] [--dry-run]
#
#   (nothing)       archive, export for App Store Connect and upload it: the build goes to TestFlight
#   --mac           the Mac's app in place of the iPhone's (Mac Catalyst, Apple silicon alone, as install-mac.sh builds
#                   it): its own archive and checks, a .pkg for the .ipa, its own question, its rows in sent.txt marked
#                   macos. Its first export makes the team's Mac Installer Distribution certificate and the Mac's App
#                   Store profile. One platform a run: the iPhone's is the run without it
#   --tv            the Apple TV's app in place of the iPhone's (the DeadwaxTV scheme): its own archive and checks, an .ipa,
#                   its own question, its rows in sent.txt marked tvos. Its archive is signed with no certificate (ad hoc)
#                   - the export signs it - and its first export makes the team's tvOS App Store profile; its first upload
#                   keeps the tvOS platform on the app's record for good. What the .ipa was signed with, its app and its Top
#                   Shelf's extension, is read back and said, the team id shown as <team>: with --export-only, and before
#                   an upload, which is a second export and goes only when the first was right
#   --archive-only  the archive alone, signed as install.sh signs (your team's development signing), then what its
#                   Info.plist and bundle hold - and stop: no export, no distribution certificate, nothing sent
#   --export-only   the archive and the export, to an .ipa on this Mac, and no upload - for Apple's Transporter app,
#                   if the upload from here fails. The export makes your team's distribution certificate, once, and
#                   registers the version and build with App Store Connect even so, on either platform: nothing is
#                   uploaded, but App Store Connect holds a record of the build (a 14 Dec export left one)
#   --dry-run       check the code and GitHub's answer as a real run does, then say what it would build and send - the
#                   archive, the export's options, the question it would ask before the export - and do none of it:
#                   nothing is built, signed or sent
#
# What it does: refuses a tree with changes in it (files git ignores in ios/App and DeadwaxKit/Sources included), a
# shallow clone, and a commit that isn't GitHub's ios branch's newest; asks GitHub whether ios.yml passed on this code -
# on this commit, or on the newest before it with the same ios/ and ios.yml - and asks you, default no, when it failed,
# is running, never ran or can't be asked; archives Release for iPhone (or the Mac), signed automatically with your team
# (ios/Config/Local.xcconfig), its build number 13.<the commit's count> and its version 0.13.<the same count>, so each
# commit's is higher than the last - and stops if this Mac already sent one as high (sent.txt); checks what it made; asks you one last time, default no,
# before the export (which makes your team's distribution certificate the first time) and the upload; exports it for
# App Store Connect and uploads it through the Apple ID Xcode is signed in to (Xcode > Settings > Accounts); and says
# what it sent - or what Apple said, when it refused. Each question takes a typed y: Enter, or no answer, is no, and no
# option answers one. No App Store Connect key and no password is made or kept: Xcode's own sign-in is the only one.
# Nothing installed, no sudo, no Simulator. Nothing runs this but you.
#
# /bin/bash on macOS is 3.2: nothing here needs a newer one.
set -euo pipefail

REPO_SLUG="real-lizardwizard/deadwax"
BRANCH="ios"
BUNDLE_ID="net.lizardlounge.deadwax"
# the space an archive needs: a Release build's own files (about 1 GB, kept in $derived), the archive and the .ipa,
# and Xcode's working room on the way there
NEEDS_GB=4
here="$(cd "$(dirname "$0")" && pwd)"
ios="$(dirname "$here")"
repo="$(dirname "$ios")"
config="$ios/Config"
derived="$HOME/Library/Caches/deadwax-build-testflight"

mode=full
dry=0
mac=0
tv=0
for argument in "$@"; do
    case "$argument" in
        --archive-only|--export-only)
            [ "$mode" = full ] || { echo "Choose one of --archive-only and --export-only." >&2; exit 2; }
            mode="${argument#--}" ;;
        --mac) mac=1 ;;
        --tv) tv=1 ;;
        --dry-run) dry=1 ;;
        -h|--help) awk 'NR > 1 && /^#/ {sub(/^# ?/, ""); print; next} NR > 1 {exit}' "$0"; exit 0 ;;
        *) echo "Unknown option: $argument (try --help)" >&2; exit 2 ;;
    esac
done
if [ "$mac" = 1 ] && [ "$tv" = 1 ]; then
    echo "Choose one of --mac and --tv: a run sends one platform's app." >&2; exit 2
fi
# (14 Dec) what --mac changes, in one place (notes/ios.md "The Mac by TestFlight"); everything else is the iPhone's run
platform=""; for_mac=""; prefix=""; target=iPhone; package=ipa; a_package="an .ipa"; flag=""; offers="on the phones"
# the file the export leaves, as the dry run names it: Deadwax.ipa, and deadwax.pkg for the Mac (as the 14 Dec Mac export
# named it; the run itself takes any .ipa or .pkg there)
packaged=Deadwax.ipa
certificate="distribution certificate"; generic='generic/platform=iOS'; archs=""
checked="its icon catalog and privacy manifest"
scheme=Deadwax; archive_signing=-allowProvisioningUpdates; sources=(ios/App ios/DeadwaxKit/Sources)
in_sources="ios/App or ios/DeadwaxKit/Sources"
signing_help=" A signing error usually means Xcode isn't
signed in to the Apple ID of the paid team (Xcode > Settings > Accounts)."
if [ "$mac" = 1 ]; then
    platform=macos; for_mac=" for the Mac"; prefix=mac-; target="the Mac, Apple silicon alone"; package=pkg
    a_package="a .pkg"; flag=" --mac"; offers="for Mac"; generic='generic/platform=macOS,variant=Mac Catalyst'
    certificate="Mac Installer Distribution certificate and the Mac's App Store profile"; archs=ARCHS=arm64
    packaged=deadwax.pkg
    checked="its icon catalog and icns, privacy manifest, category, encryption answer, macOS 14, arm64 alone and sandbox"
fi
# (24 Dec) and what --tv changes (notes/ios.md "The Apple TV by TestFlight"). Its archive is signed with no certificate:
# signed automatically, as the others' are, an archive is signed for development, which for tvOS needs a development profile
# naming an Apple TV registered with the team - and none is (James's is reached by TestFlight alone), so it would fail.
# The export signs it for App Store Connect, with a profile that names no device. Never -allowProvisioningDeviceRegistration.
# (27 Dec) Ad hoc, where it was not signed at all until its Top Shelf came: the export takes what the app and its extension may
# do from their signatures, and the group they share (Config/TV.entitlements) is written nowhere else. Xcode won't sign a tvOS
# app that asks for a group without a profile (CODE_SIGN_IDENTITY=- and AD_HOC_CODE_SIGNING_ALLOWED=YES: "has entitlements that
# require signing with a development certificate"), so it still archives unsigned and codesign signs the two after it (sign_ad_hoc)
if [ "$tv" = 1 ]; then
    platform=tvos; for_mac=" for the Apple TV"; prefix=tv-; target="the Apple TV"; flag=" --tv"; offers="on the Apple TV"
    scheme=DeadwaxTV; generic='generic/platform=tvOS'; archive_signing=CODE_SIGNING_ALLOWED=NO; signing_help=""
    sources+=(ios/TV ios/TVShelf); in_sources="ios/App, ios/TV, ios/TVShelf or ios/DeadwaxKit/Sources"
    checked="tvOS 17, the Apple TV alone, audio in the background, encryption answer, privacy manifest, its layered icon and Top Shelf pictures, its Top Shelf's extension, the group in both signatures"
    shelf=PlugIns/DeadwaxTVShelf.appex; group="group.$BUNDLE_ID"
fi

say() { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
stop() { printf '\nStopped: %s\n' "$*" >&2; exit 1; }
would() { say "   (dry run) would $*"; }
asks() {
    # asks "question" -> yes only when answered y: Enter, or no answer at all (not a terminal), is no. The question is
    # printed whatever reads it (read -p says it only to a terminal), so a log shows what was asked
    local answer
    printf '%s [y/N] ' "$1" >&2
    read -r answer || { answer=n; printf '\n' >&2; }
    case "$answer" in [yY]*) return 0 ;; *) return 1 ;; esac
}
# what a tool said, as this run shows it. The iPhone's and the Mac's: as it is. (24 Dec) The Apple TV's, whose words can be
# shown to anyone: less the name a certificate is made out to, the email addresses (the Apple Account's is one) and the team
# id. A picture's @2x isn't an address. LC_ALL=C: a byte that is no letter of the locale's stops sed, and the rest with it
shown() {
    [ "$tv" = 1 ] || { cat; return; }
    LC_ALL=C sed -E -e 's/(Apple (Distribution|Development):) *[^"]*\([A-Z0-9]{10}\)/\1 <name>/g' \
        -e 's/(Apple (Distribution|Development):) *[^ <"][^"]*/\1 <name>/g' \
        -e 's/@([123]x\.)/@@\1/g' -e 's/[^][:space:]"<>(){}[,;:=@]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+/<email>/g' -e 's/@@([123]x\.)/@\1/g' \
        -e "s/$team/$shown_team/g"
}
# (27 Dec) the Apple TV's, its app and its Top Shelf's extension: what each was signed with in the archive, and in the .ipa the
# export made - every line said, and stopped at the first that isn't as it must be. Without the group in a signature and in its
# profile the Top Shelf stays empty on the Apple TV, without a word
sign_ad_hoc() {
    # the extension first: the app's signature is over it
    local part
    for part in "/$shelf" ""; do
        codesign --force --sign - --timestamp=none --entitlements "$config/TV.entitlements" "$app$part" 2> "$scratch/codesign.txt" \
            || { shown < "$scratch/codesign.txt" >&2; stop "The archive's ${part#/} couldn't be signed ad hoc. Nothing was sent."; }
    done
}
archived_with() {
    local part verdict
    for part in "" "$shelf"; do
        codesign -d --entitlements - --xml "$app${part:+/$part}" > "$scratch/entitlements.plist" 2>/dev/null || true
        helper archived "$scratch/entitlements.plist" "$group" > "$scratch/signed.txt"
        verdict="$(head -1 "$scratch/signed.txt")"
        say "${part:-Deadwax.app}:"
        tail -n +2 "$scratch/signed.txt"
        [ "$verdict" = ok ] || stop "The archive's ${part:-app} wasn't signed as it must be: $verdict. Nothing was sent."
    done
}
exported_with() {
    # exported_with <the .ipa>: signed only just now, from an archive that no certificate signed. Without an
    # application-identifier of the team's own the app can't keep its sign-in (the Keychain) and Apple refuses it
    local part id verdict signed_app="$scratch/ipa/Payload/Deadwax.app"
    unzip -q "$1" -d "$scratch/ipa" || stop "The .ipa couldn't be opened to read what it was signed with: $1"
    step "What the .ipa was signed with (the team id shown as <team>)"
    verdict="$(helper shelf "$signed_app")"
    [ "$verdict" = ok ] || stop "This .ipa's Top Shelf extension isn't as it must be: $verdict. Don't send it. Nothing was uploaded."
    for part in "" "$shelf"; do
        id="$BUNDLE_ID${part:+.TopShelf}"
        rm -f "$scratch/entitlements.plist" "$scratch/profile.plist"
        codesign -d --entitlements - --xml "$signed_app${part:+/$part}" > "$scratch/entitlements.plist" 2>/dev/null || true
        security cms -D -i "$signed_app${part:+/$part}/embedded.mobileprovision" -o "$scratch/profile.plist" 2>/dev/null || true
        helper signed "$scratch/entitlements.plist" "$scratch/profile.plist" "$team" "$id" "$group" > "$scratch/signed.txt"
        say "${part:-Deadwax.app}: $(helper plist "$signed_app${part:+/$part}/Info.plist" CFBundleIdentifier) $(helper plist \
            "$signed_app${part:+/$part}/Info.plist" CFBundleShortVersionString) ($(helper plist "$signed_app${part:+/$part}/Info.plist" CFBundleVersion))"
        tail -n +2 "$scratch/signed.txt"
        verdict="$(head -1 "$scratch/signed.txt")"
        [ "$verdict" = ok ] || stop "This .ipa isn't signed as the Apple TV app must be, its ${part:-app}: $verdict. Don't send it. Nothing was uploaded."
    done
}
free_space() { df -h "$HOME" | awk 'NR==2 {print $4 " free of " $2}'; }
free_kb() { df -k "$HOME" | awk 'NR==2 {print $4}'; }

started=$(date +%s)
scratch="$(mktemp -d "${TMPDIR:-/tmp}/deadwax-testflight.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT

# ---------------------------------------------------------------- where it runs

if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
command -v xcodebuild >/dev/null 2>&1 || stop "xcodebuild isn't here. Install Xcode from the App Store, open it once, then run this again."
xcode_version="$(xcodebuild -version 2>/dev/null | awk 'NR==1 {print $2}')"
[ -n "$xcode_version" ] || stop "xcodebuild didn't answer. Run: xcodebuild -runFirstLaunch (and accept the licence if asked)."
xcode_major="${xcode_version%%.*}"
if [ "$xcode_major" -lt 16 ] 2>/dev/null; then
    stop "Xcode $xcode_version is too old: the project needs Xcode 16 or later."
fi
python="$(xcrun --find python3 2>/dev/null || command -v python3 || true)"
[ -n "$python" ] || stop "No python3 came with Xcode here (xcrun --find python3). Run: xcodebuild -runFirstLaunch"
helper() { "$python" "$here/install_helper.py" "$@"; }

space_before="$(free_space)"
step "Xcode $xcode_version (${DEVELOPER_DIR:-as xcode-select has it}) - $space_before before the build"
free="$(free_kb)"
case "$free" in
    ''|*[!0-9]*) say "Couldn't tell how much space is free; going on." ;;
    *)
        if [ "$free" -lt $((NEEDS_GB * 1024 * 1024)) ]; then
            # named folder by folder: sent.txt beside them is the record of what was sent, which the next run reads
            stop "Only $(free_space). An archive for TestFlight needs about $NEEDS_GB GB free: its build (about 1 GB),
the archive and the .$package. Free some space - emptying the Trash, or deleting old archives in
$derived/archives, old exports in $derived/export, or Xcode's
build files in $derived/Build (made again next time) - then run this again."
        fi ;;
esac

# ---------------------------------------------------------------- the team

[ -f "$config/Local.xcconfig" ] || stop "There's no ios/Config/Local.xcconfig, which names the team this signs with. Run
ios/scripts/install.sh once (it offers to write it from the teams Xcode knows), or copy
ios/Config/Local.xcconfig.example to Local.xcconfig and put your team id in it."
team="$(helper setting "$config/Local.xcconfig" DEVELOPMENT_TEAM)"
case "$team" in
    ""|XXXXXXXXXX) stop "ios/Config/Local.xcconfig has no team id in it (DEVELOPMENT_TEAM = your ten-character id)." ;;
esac
case "$team" in
    [A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]) ;;
    *) stop "ios/Config/Local.xcconfig's DEVELOPMENT_TEAM isn't a team id (ten capital letters and digits)." ;;
esac
# (24 Dec) the Apple TV's run never prints the team id: its words can be shown to anyone (shown, above)
shown_team="$team"; [ "$tv" = 0 ] || shown_team="<team>"
say "Signing with team $shown_team (for TestFlight, the team of your paid Apple Developer Program membership)."

# ---------------------------------------------------------------- the code

cd "$repo"
if ! git diff --quiet -- ios/Deadwax.xcodeproj; then
    # Xcode writes a team picked in Signing & Capabilities into the committed project file
    stop "Xcode has changed ios/Deadwax.xcodeproj here - usually a team picked in Signing &
Capabilities. The team belongs only in ios/Config/Local.xcconfig. Undo Xcode's change with
    git checkout ios/Deadwax.xcodeproj
and run this again."
fi
# xcodebuild compiles the folder as it is, not the commit: a change here would be sent under a commit that doesn't hold it
changed="$(git status --porcelain)"
if [ -n "$changed" ]; then
    stop "This checkout has changes no commit holds, and the build would carry them under a commit that doesn't:
$(printf '%s\n' "$changed" | head -10)
Commit them, or put them aside, then run this again - only a commit on GitHub's $BRANCH is sent."
fi
# git status leaves out what git ignores, but Xcode's synchronized folder builds every file in ios/App (the Apple TV's
# ios/TV too), and SwiftPM every file in DeadwaxKit/Sources: `ls-files --others` lists both kinds, ignored and merely untracked (.DS_Store,
# which Finder leaves everywhere and neither builds, aside)
stray="$(git ls-files --others -- "${sources[@]}" | grep -v -e '^\.DS_Store$' -e '/\.DS_Store$' || true)"
if [ -n "$stray" ]; then
    stop "Files no commit holds are in $in_sources - git ignores them, so git status doesn't show
them, but the build would take them in, under a commit that doesn't hold them:
$(printf '%s\n' "$stray" | head -10)
Move them out of those folders (or commit them), then run this again."
fi
commit="$(git rev-parse HEAD)"
# GitHub's newest commit on the branch, asked without changing anything here (no fetch)
tip="$(git ls-remote origin "refs/heads/$BRANCH" 2>/dev/null | awk 'NR==1 {print $1}' || true)"
[ -n "$tip" ] || stop "Couldn't ask GitHub for the $BRANCH branch's newest commit (git ls-remote origin). Is this Mac
online? Only $BRANCH's newest commit is sent, so nothing is sent without knowing it."
if [ "$commit" != "$tip" ]; then
    stop "This checkout is at ${commit:0:7}, and GitHub's $BRANCH is at ${tip:0:7}: only $BRANCH's newest commit is
sent, the one ios.yml has checked. Bring this checkout to it with
    git switch $BRANCH && git pull --ff-only
and run this again."
fi
# the build number below is the count of $BRANCH's commits, which a shallow clone hasn't all of: it would come out low
if [ "$(git rev-parse --is-shallow-repository)" != false ]; then
    stop "This checkout is a shallow clone: it hasn't all of $BRANCH's history, and the build number is the count of
its commits (13.<count>), so it would come out lower than builds already sent. Fetch the whole history with
    git fetch --unshallow
and run this again."
fi
subject="$(git log -1 --format=%s)"
step "Building $BRANCH at ${commit:0:7}: $subject"

# GitHub's checks. A run of ios.yml counts for this build only if it checked this very code: a commit whose ios/ and
# ios.yml are this commit's. ios.yml runs on a push that changes either, on the push's newest commit, so the run that
# checked this code is often on a commit before this one. From this commit back along $BRANCH's own line (first
# parents), while ios/ and ios.yml stay as they are here, each is asked of GitHub; the newest with a run decides. Ten
# asks at most (GitHub answers sixty an hour without a sign-in): past them, the checks are unknown
code_of() {
    printf '%s %s' "$(git rev-parse -q --verify "$1:ios" || true)" \
        "$(git rev-parse -q --verify "$1:.github/workflows/ios.yml" || true)"
}
this_code="$(code_of "$commit")"
ci=none; ci_on=""; oldest="$commit"; asked=0
for candidate in $(git rev-list --first-parent --max-count=11 "$commit"); do
    [ "$(code_of "$candidate")" = "$this_code" ] || break
    if [ "$asked" -eq 10 ]; then ci=unknown-ten; break; fi
    oldest="$candidate"
    asked=$((asked + 1))
    if ! curl -fsS -m 15 -H "Accept: application/vnd.github+json" \
            "https://api.github.com/repos/$REPO_SLUG/actions/workflows/ios.yml/runs?head_sha=$candidate&per_page=5" \
            -o "$scratch/runs.json" 2>/dev/null; then
        ci=unknown; break
    fi
    ci="$(helper ci "$scratch/runs.json")"
    case "$ci" in
        none) ;;
        unknown) break ;;
        *) ci_on="$candidate"; break ;;
    esac
done
where="this commit"
[ -z "$ci_on" ] || [ "$ci_on" = "$commit" ] || where="${ci_on:0:7}, an earlier commit with the same ios/ and ios.yml"
case "$ci" in
    success) say "GitHub's checks (ios.yml) passed on $where." ;;
    running*) asks "GitHub's checks are still running on $where (${ci#running }). Go on anyway?" \
        || stop "Wait for the checks, then run this again. Nothing was built or sent." ;;
    failure*) asks "GitHub's checks FAILED on $where (${ci#failure }). Go on anyway?" \
        || stop "Nothing was built or sent." ;;
    none) asks "GitHub has no ios.yml run on this commit, nor on any before it with the same ios/ and ios.yml - they last
changed in ${oldest:0:7} ($(git log -1 --format=%s "$oldest")). Go on without its checks?" \
        || stop "Nothing was built or sent. A run can be started on GitHub: Actions > ios > Run workflow, on $BRANCH." ;;
    unknown-ten) asks "GitHub has no ios.yml run on the ten newest commits with this ios/ and ios.yml, and it is asked
no further: the checks are unknown. Go on without them?" || stop "Nothing was built or sent." ;;
    *) asks "Couldn't ask GitHub about the checks (ios.yml) on this code. Go on without them?" \
        || stop "Nothing was built or sent." ;;
esac

# ---------------------------------------------------------------- the version and the build number

base_version="$(helper setting "$config/Base.xcconfig" MARKETING_VERSION)"
base="$(helper setting "$config/Base.xcconfig" CURRENT_PROJECT_VERSION)"
count="$(git rev-list --count HEAD)"
case "$base.$count" in
    *[!0-9.]*|.*|*.) stop "Couldn't make a build number from Base.xcconfig's CURRENT_PROJECT_VERSION ($base) and the commit's count ($count)." ;;
esac
# Apple takes a version of three numbers at most, and each send adds the count to Base.xcconfig's as the third
[[ "$base_version" =~ ^[0-9]+\.[0-9]+$ ]] || stop "Base.xcconfig's MARKETING_VERSION ($base_version) isn't two whole numbers, like 0.13: each send
adds the commit's count to it as a third, and Apple takes three at most. Nothing was built or sent."
# Apple takes each build number of a version once, and each upload's must be higher than the last: the commits on
# ios only ever grow in number, so 13.<count> rises with every one - without a commit to change Base.xcconfig's 13
build="$base.$count"
# (12 Dec, James: "every push says 0.13") and each send its own version, 0.13.<the same count>, so TestFlight and the
# app's Settings tell one send from the next. Passed on the archive's command line as the build is, so Base.xcconfig
# keeps 0.13 and a cable install (install.sh) or the Mac's (install-mac.sh) still says 0.13 (13).
version="$base_version.$count"
say "deadwax $version, build $build: Base.xcconfig's $base_version and $base, then how many commits $BRANCH has here ($count)."
# what this Mac sent before (sent.txt, a line per upload): Apple would refuse a build not above one already sent for
# this version - but only after the archive, the export and the upload had run. With each send's version its own, the
# guard reads every send under Base.xcconfig's version: the lines before 12 Dec say 0.13, the ones since 0.13.<count>.
# (14 Dec) Each platform its own: the iPhone's rows (four columns, as every row before) under that version, the Mac's
# (a fifth, macos) under any - Apple wants a Mac app's build numbers rising across all its versions - and (24 Dec) the
# Apple TV's (tvos) held to the same
already="$(helper sent "$derived/sent.txt" "$base_version" "$build" $platform)"
sent_for="a build this Mac already sent for deadwax $base_version"; rising="a version's build numbers"
if [ "$mac" = 1 ]; then
    sent_for="a Mac build this Mac already sent, under any version"; rising="a Mac app's build numbers, across its versions,"
elif [ "$tv" = 1 ]; then
    sent_for="an Apple TV build this Mac already sent, under any version"
    rising="an Apple TV app's build numbers, across its versions,"
fi
if [ -n "$already" ]; then
    if [ "$mode" = full ]; then
        stop "Build $build isn't above $sent_for - the line in
$derived/sent.txt:
    $already
Apple takes $rising only rising, so it would refuse this one. Is this checkout's $BRANCH shorter
than the one that sent it? Nothing was built or sent."
    fi
    say "Build $build isn't above $sent_for - the line in sent.txt:"
    say "    $already"
    if [ "$mode" = export-only ]; then
        # (14 Dec) the export registers the build with App Store Connect, though nothing is uploaded
        say "Apple would refuse to take it; --export-only uploads nothing (the export still registers the build with"
        say "App Store Connect), so going on."
    else
        say "Apple would refuse to take it; --$mode sends nothing, so going on."
    fi
fi

# (14 Dec) the Mac's names its own (deadwax-mac-..., mac-...), so neither platform's run deletes the other's - and
# (24 Dec) the Apple TV's (deadwax-tv-..., tv-...)
archive="$derived/archives/deadwax-$prefix$version-$build.xcarchive"
exported="$derived/export/$prefix$version-$build"
destination=upload
[ "$mode" != export-only ] || destination=export
# the last question, asked after the archive is checked and before the export: nothing after it can be taken back -
# the export makes the team's distribution certificate the first time, and the upload goes on to the testers
if [ "$destination" = upload ]; then
    question="Send deadwax $version ($build)$for_mac, $BRANCH at ${commit:0:7}, to App Store Connect? It goes on to every internal tester's TestFlight."
    # no Mac row in sent.txt yet: asked with build 0, below any, so any Mac row sent answers
    if [ "$mac" = 1 ] && [ -z "$(helper sent "$derived/sent.txt" "$base_version" 0 macos)" ]; then
        question="$question The first Mac send makes the team's Mac Installer Distribution certificate and the Mac's"
        question="$question App Store profile, unless an export made them already."
    fi
else
    # (14 Dec) an export registers the version and build with App Store Connect, on either platform, even with no upload
    question="Make the team's $certificate (the first time) and export deadwax $version ($build)$for_mac?"
    question="$question The export registers this version and build with App Store Connect, though nothing is uploaded."
fi
# (24 Dec) what an Apple TV export makes in the team's account - (27 Dec) said every time: sent.txt can't tell whether one has made
# the extension's - and, with no Apple TV row in sent.txt yet (asked as the Mac's is, above), what the first upload does
if [ "$tv" = 1 ]; then
    question="$question It makes the group the app and its Top Shelf share, the Top Shelf's own App ID and their two tvOS App"
    question="$question Store profiles, and turns on App Groups for deadwax's own App ID, which the iPhone and the Mac use too, unless an"
    question="$question export did already."
    [ "$destination" = export ] || [ -n "$(helper sent "$derived/sent.txt" "$base_version" 0 tvos)" ] || question="$question The first upload keeps the tvOS platform on the app's record for good."
fi

# The export's options: for App Store Connect, signed automatically with the team (from Local.xcconfig), uploaded
# through Xcode's own sign-in; the build number left as given (Xcode would otherwise pick its own); and for
# TestFlight's internal testers only (you and Ethan, who are the team's) - never external testing or the App Store.
# This copy is written into the run's own folder and removed when the run ends; xcodebuild leaves its own
# ExportOptions.plist, and a DistributionSummary.plist, in the export folder ($exported) - both with the
# team id in them, outside the repo
options="$scratch/ExportOptions.plist"
cat > "$options" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>$destination</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>teamID</key>
	<string>$team</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
	<key>testFlightInternalTestingOnly</key>
	<true/>
	<key>uploadSymbols</key>
	<true/>
</dict>
</plist>
EOF

# the archive is signed as install.sh's builds are - automatically, for development, with the team - and re-signed
# for distribution only by the export (the Apple TV's with no certificate until then: above)
archive_build=(xcodebuild -project "$ios/Deadwax.xcodeproj" -scheme "$scheme" -configuration Release
    -destination "$generic" ${archs:+"$archs"} -derivedDataPath "$derived" -archivePath "$archive"
    "$archive_signing" "MARKETING_VERSION=$version" "CURRENT_PROJECT_VERSION=$build" archive)
export_build=(xcodebuild -exportArchive -archivePath "$archive" -exportPath "$exported"
    -exportOptionsPlist "$options" -allowProvisioningUpdates)
# (27 Dec) the Apple TV's upload is two exports: one to disk, read back (exported_with), and only then the one that uploads - xcodebuild
# signs and uploads in one go, with nothing to read between
first_options="$scratch/ReadBack.plist"; first_exported="$exported-read"
first_export=(xcodebuild -exportArchive -archivePath "$archive" -exportPath "$first_exported"
    -exportOptionsPlist "$first_options" -allowProvisioningUpdates)

if [ "$dry" = 1 ]; then
    step "Dry run ($mode)"
    would "archive: ${archive_build[*]}"
    would "check $archive: deadwax $version ($build), $BUNDLE_ID, $checked"
    [ "$tv" = 0 ] || would "sign its app and its Top Shelf's extension ad hoc, with no certificate, for the group they share ($group)"
    if [ "$mode" = archive-only ]; then
        would "say what the archive's Info.plist and bundle hold, and stop there: no export, nothing sent"
    else
        would "ask, answered only by a typed y: $question"
        if [ "$tv" = 1 ] && [ "$destination" = upload ]; then
            would "export to disk: ${first_export[*]}"
            would "read what that .ipa was signed with, and stop there, with nothing uploaded, unless it is right"
        fi
        would "export: ${export_build[*]}"
        say "   (dry run) the export's options (the run's own copy is removed when it ends; xcodebuild leaves its"
        say "   ExportOptions.plist and DistributionSummary.plist, the team id in them, in $exported, outside the repo):"
        sed 's/^/        /' "$options" | shown
        if [ "$destination" = upload ]; then
            would "upload it to App Store Connect through the Apple ID Xcode is signed in to"
        else
            would "leave $exported/$packaged for Transporter, uploading nothing (the export still registers the"
            say "   version and build with App Store Connect)"
        fi
    fi
    step "Dry run: nothing was built, signed or sent."
    exit 0
fi

# ---------------------------------------------------------------- archive

mkdir -p "$derived/archives" "$derived/export"
rm -rf "$archive" "$exported"
log="$derived/last-${prefix}archive.log"
step "Archiving (Release, for $target) - a few minutes the first time, less after"
built_at=$(date +%s)
if ! "${archive_build[@]}" > "$log" 2>&1; then
    grep -E "error:|warning: .*(sign|provision)" "$log" | head -20 | shown >&2 || true
    tail -15 "$log" | shown >&2
    stop "The archive failed; the whole log is $log. Nothing was sent.$signing_help"
fi
built=$(( $(date +%s) - built_at ))
say "Archived in $((built / 60)) min $((built % 60)) s: $archive"

app="$archive/Products/Applications/Deadwax.app"
[ -d "$app" ] || stop "The archive said it worked, but there's no $app. Nothing was sent."
info="$app/Info.plist"
[ "$mac" = 0 ] || info="$app/Contents/Info.plist"
made_id="$(helper plist "$info" CFBundleIdentifier)"
made_version="$(helper plist "$info" CFBundleShortVersionString)"
made_build="$(helper plist "$info" CFBundleVersion)"
[ "$made_id" = "$BUNDLE_ID" ] || stop "The archive's bundle id is '$made_id', not $BUNDLE_ID - it would be another app. Nothing was sent."
[ "$made_version" = "$version" ] && [ "$made_build" = "$build" ] \
    || stop "The archive is $made_version ($made_build), not $version ($build). Nothing was sent."
if [ "$tv" = 1 ]; then
    # (24 Dec) the Apple TV's, as ios.yml's macos job checks its unsigned build: what an upload of a tvOS app is said to
    # be refused for. Apple keeps no one page of it - this list is from developers' forum threads (notes/ios.md)
    [ "$(helper plist "$info" DTPlatformName)" = appletvos ] \
        || stop "The archive isn't built for tvOS (DTPlatformName '$(helper plist "$info" DTPlatformName)'). Nothing was sent."
    [ "$(helper plist "$info" MinimumOSVersion)" = 17.0 ] \
        || stop "The archive's MinimumOSVersion isn't 17.0. Nothing was sent."
    [ "$(helper plist "$info" UIDeviceFamily)" = "[3]" ] \
        || stop "The archive's UIDeviceFamily isn't 3, the Apple TV, alone. Nothing was sent."
    [ "$(helper plist "$info" UIBackgroundModes)" = "['audio']" ] \
        || stop "The archive's UIBackgroundModes isn't audio alone: the music would stop at the Home Screen. Nothing was sent."
    [ "$(helper plist "$info" ITSAppUsesNonExemptEncryption)" = false ] \
        || stop "The archive's Info.plist doesn't say ITSAppUsesNonExemptEncryption NO. Nothing was sent."
    [ -f "$app/PrivacyInfo.xcprivacy" ] || stop "The archive has no PrivacyInfo.xcprivacy. Nothing was sent."
    [ -f "$app/Assets.car" ] || stop "The archive has no Assets.car: Apple refuses an app whose icon isn't in an asset catalog. Nothing was sent."
    # its icon and Top Shelf pictures, by the names its Info.plist gives them, in what assetutil reads of the catalog
    xcrun assetutil --info "$app/Assets.car" > "$scratch/assets.json" 2>/dev/null || true
    icon="$(helper tv_icon "$scratch/assets.json" "$info")"
    [ "$icon" = ok ] || stop "The archive's icon and Top Shelf pictures aren't what Apple takes: $icon. Nothing was sent."
    extension="$(helper shelf "$app")"
    [ "$extension" = ok ] || stop "The archive's Top Shelf extension isn't as it must be: $extension. Nothing was sent."
    say "deadwax $made_version ($made_build) for the Apple TV, $made_id: tvOS 17, audio in the background, encryption"
    say "answer, privacy manifest, its layered icon and both Top Shelf pictures, and its Top Shelf's extension in place."
    sign_ad_hoc
    say "Signed ad hoc, with no certificate (no Apple TV is registered with the team; the export signs it, for App Store Connect):"
    archived_with
elif [ "$mac" = 0 ]; then
    [ -f "$app/Assets.car" ] || stop "The archive has no Assets.car: Apple refuses an app whose icon isn't in an asset catalog. Nothing was sent."
    [ "$(helper plist "$info" CFBundleIconName)" = AppIcon ] \
        || stop "The archive's Info.plist doesn't name its icon (CFBundleIconName): Apple refuses it. Nothing was sent."
    [ -f "$app/PrivacyInfo.xcprivacy" ] || stop "The archive has no PrivacyInfo.xcprivacy. Nothing was sent."
    say "deadwax $made_version ($made_build), $made_id: its icon in Assets.car, its privacy manifest in place."
else
    # (14 Dec) the Mac's bundle, as ios.yml's macos job checks its unsigned build: the icon compiled from the catalog -
    # Assets.car with the Mac's images in it, CFBundleIconName (Apple refused the first Mac upload without it) and the
    # AppIcon.icns actool writes from them, by CFBundleIconFile - the privacy manifest in Contents/Resources (where Apple
    # wants a Mac app's), the category, the encryption answer, macOS 14, arm64 alone - and install-mac.sh's
    # entitlements, the archive having no profile either
    resources="$app/Contents/Resources"
    [ -f "$resources/Assets.car" ] || stop "The archive has no Contents/Resources/Assets.car: Apple refuses a Mac Catalyst app whose icon isn't in an asset catalog. Nothing was sent."
    # and the Mac's icon in it: a set without the mac images (8 Dec's) compiles too - to an Assets.car, a CFBundleIconName
    # and an icns, all of the phone's square - so assetutil says which image its AppIcon was made from
    xcrun assetutil --info "$resources/Assets.car" > "$scratch/assets.json" 2>/dev/null || true
    icon="$(helper mac_icon "$scratch/assets.json")"
    [ "$icon" = ok ] || stop "The archive's Assets.car doesn't hold the Mac's icon: $icon. Built from an icon set without the Mac's images, its icon is the phone's square. Nothing was sent."
    [ "$(helper plist "$info" CFBundleIconName)" = AppIcon ] \
        || stop "The archive's Info.plist doesn't name its icon (CFBundleIconName AppIcon): Apple refuses a Mac Catalyst app without it. Nothing was sent."
    [ "$(helper plist "$info" CFBundleIconFile)" = AppIcon ] && [ -s "$resources/AppIcon.icns" ] \
        || stop "The archive has no icon for the Dock and Finder: Contents/Resources/AppIcon.icns, named by CFBundleIconFile AppIcon. Nothing was sent."
    [ -f "$resources/PrivacyInfo.xcprivacy" ] || stop "The archive has no Contents/Resources/PrivacyInfo.xcprivacy. Nothing was sent."
    [ "$(helper plist "$info" LSApplicationCategoryType)" = public.app-category.music ] \
        || stop "The archive's Info.plist has no LSApplicationCategoryType public.app-category.music. Nothing was sent."
    [ "$(helper plist "$info" ITSAppUsesNonExemptEncryption)" = false ] \
        || stop "The archive's Info.plist doesn't say ITSAppUsesNonExemptEncryption NO. Nothing was sent."
    [ "$(helper plist "$info" LSMinimumSystemVersion)" = 14.0 ] \
        || stop "The archive's LSMinimumSystemVersion isn't 14.0. Nothing was sent."
    made_archs="$(lipo -archs "$app/Contents/MacOS/Deadwax" 2>/dev/null || true)"
    [ "$made_archs" = arm64 ] || stop "The archive is built for '$made_archs', not arm64 alone. Nothing was sent."
    codesign -d --entitlements - --xml "$app" > "$scratch/entitlements.plist" 2>/dev/null || true
    entitled="$(helper entitlements "$scratch/entitlements.plist")"
    [ "$entitled" = ok ] || stop "The archive wasn't signed as the Mac app must be: $entitled. Nothing was sent."
    say "deadwax $made_version ($made_build) for the Mac, $made_id: arm64, its icon in Assets.car and its icns, privacy"
    say "manifest, category, encryption answer, macOS 14 and sandbox in place."
fi

if [ "$mode" = archive-only ]; then
    step "What the archive holds"
    helper bundle "$app"
    # the Apple TV's was said above, with what it checked
    if [ "$tv" = 0 ]; then
        say "Signed:"
        # the first Authority is the certificate it was signed with: Apple Development, as install.sh's builds are
        signed="$(codesign -dv --verbose=2 "$app" 2>&1 || true)"
        printf '%s\n' "$signed" | awk -F= '$1 == "Authority" && !seen {print "  " $0; seen = 1} $1 == "TeamIdentifier" {print "  " $0}'
        provision=""
        embedded="$app/embedded.mobileprovision"
        [ "$mac" = 0 ] || embedded="$app/Contents/embedded.provisionprofile"
        if [ -e "$embedded" ] && security cms -D -i "$embedded" -o "$scratch/profile.plist" 2>/dev/null; then
            provision="$(helper profile "$scratch/profile.plist")"
        elif [ "$mac" = 1 ] && [ ! -e "$embedded" ]; then
            # (14 Dec) as install-mac.sh's builds: the Mac's archive is expected to have none (the export adds one)
            provision="none - the archive has no Contents/embedded.provisionprofile"
        fi
        say "  profile: ${provision:-none read (security couldn't decode the app's ${embedded##*/})}"
    fi
    elapsed=$(( $(date +%s) - started ))
    step "Archive only, $(helper now): nothing was exported or sent"
    say "The archive is kept: $archive"
    say "No export ran, so no distribution certificate was made. To send this build: testflight.sh$flag (or$flag --export-only"
    say "for $a_package), which archives again from the same commit."
    say "Took $((elapsed / 60)) min $((elapsed % 60)) s. Space: $space_before before, $(free_space) now."
    exit 0
fi

# ---------------------------------------------------------------- export, and the upload

# asked every time, and only a typed y goes on: Enter, n or no answer at all is no, and no option answers it
if ! asks "$question"; then
    [ "$destination" = upload ] || stop "Nothing was exported and no certificate was made. The archive is kept: $archive"
    stop "Nothing was sent. The archive is kept: $archive"
fi
log="$derived/last-${prefix}export.log"
if [ "$tv" = 1 ] && [ "$destination" = upload ]; then
    step "Exporting the .$package first, to read what it is signed with (nothing is uploaded yet)"
    sed 's|<string>upload</string>|<string>export</string>|' "$options" > "$first_options"
    rm -rf "$first_exported"
    if ! "${first_export[@]}" > "$derived/last-${prefix}read-export.log" 2>&1; then
        say "What Apple and Xcode said:" >&2
        grep -E "error|Error|ERROR|ITMS-|refused|denied|invalid|Invalid" "$derived/last-${prefix}read-export.log" | head -25 | shown >&2 || true
        tail -8 "$derived/last-${prefix}read-export.log" | shown >&2
        stop "Not sent: the export failed; the whole log is $derived/last-${prefix}read-export.log. The archive is kept: $archive"
    fi
    ipa="$(ls "$first_exported"/*."$package" 2>/dev/null | head -1 || true)"
    [ -n "$ipa" ] || stop "The export said it worked, but there's no .$package in $first_exported. Nothing was sent."
    exported_with "$ipa"
fi
if [ "$destination" = upload ]; then
    step "Sending it to App Store Connect, through the Apple ID Xcode is signed in to"
else
    step "Exporting the .$package (--export-only: nothing is uploaded)"
fi
if ! "${export_build[@]}" > "$log" 2>&1; then
    say "What Apple and Xcode said:" >&2
    grep -E "error|Error|ERROR|ITMS-|refused|denied|invalid|Invalid" "$log" | head -25 | shown >&2 || true
    tail -8 "$log" | shown >&2
    if [ "$destination" = upload ]; then
        stop "Not sent; the whole log is $log. The archive is kept ($archive): run again with$flag --export-only for $a_package
to send with Apple's Transporter app, if the upload from here is what failed."
    fi
    stop "The export failed; the whole log is $log."
fi

elapsed=$(( $(date +%s) - started ))
if [ "$destination" = upload ]; then
    # a record of what this Mac sent - the version, the build, the commit and when (UTC, with its year) - written first,
    # before anything that could fail, as the next run reads it back - (14 Dec) a Mac send's with a fifth column, macos,
    # and (24 Dec) an Apple TV send's, tvos
    row='%s\t%s\t%s\t%s\n'
    [ -z "$platform" ] || row="%s\t%s\t%s\t%s\t$platform\n"
    printf "$row" "$version" "$build" "$commit" "$(date -u '+%Y-%m-%d %H:%M UTC')" >> "$derived/sent.txt"
fi
when="$(helper now)"
if [ "$destination" = upload ]; then
    step "Sent deadwax $version ($build)$for_mac, $BRANCH at ${commit:0:7}, $when"
    say "Apple processes it for some minutes and emails when it's ready; then TestFlight $offers offers it."
    say "(A list of what was sent from this Mac: $derived/sent.txt)"
else
    ipa="$(ls "$exported"/*."$package" 2>/dev/null | head -1 || true)"
    [ -n "$ipa" ] || stop "The export said it worked, but there's no .$package in $exported."
    step "Exported deadwax $version ($build)$for_mac, $BRANCH at ${commit:0:7}, $when - nothing was uploaded"
    say "$ipa"
    say "The export registered this version and build with App Store Connect all the same."
    if [ "$tv" = 1 ]; then
        exported_with "$ipa"
    fi
    say "To send it: open Transporter (Mac App Store), sign in with your Apple ID, and drag the .$package onto it."
fi
say "Took $((elapsed / 60)) min $((elapsed % 60)) s. Space: $space_before before, $(free_space) now."
