#!/bin/bash
# deadwax for iPhone, by TestFlight: the app built for Apple and sent to App Store Connect, where TestFlight hands it to
# the phones - James's one command for a new build, in place of a cable install on each phone. docs/ios.md "Getting
# the app by TestFlight" has what comes first (the paid Apple Developer Program, the app's record in App Store Connect,
# the testers) and what each phone does.
#
#     ios/scripts/testflight.sh [--archive-only | --export-only] [--dry-run]
#
#   (nothing)       archive, export for App Store Connect and upload it: the build goes to TestFlight
#   --archive-only  the archive alone, signed as install.sh signs (your team's development signing), then what its
#                   Info.plist and bundle hold - and stop: no export, no distribution certificate, nothing sent
#   --export-only   the archive and the export, to an .ipa on this Mac, and no upload - for Apple's Transporter app,
#                   if the upload from here fails. The export makes your team's distribution certificate, once
#   --dry-run       check the code and GitHub's answer as a real run does, then say what it would build and send - the
#                   archive, the export's options, the question it would ask before the export - and do none of it:
#                   nothing is built, signed or sent
#
# What it does: refuses a tree with changes in it (files git ignores in ios/App and DeadwaxKit/Sources included), a
# shallow clone, and a commit that isn't GitHub's ios branch's newest; asks GitHub whether ios.yml passed on this code -
# on this commit, or on the newest before it with the same ios/ and ios.yml - and asks you, default no, when it failed,
# is running, never ran or can't be asked; archives Release for iPhone, signed automatically with your team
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
for argument in "$@"; do
    case "$argument" in
        --archive-only|--export-only)
            [ "$mode" = full ] || { echo "Choose one of --archive-only and --export-only." >&2; exit 2; }
            mode="${argument#--}" ;;
        --dry-run) dry=1 ;;
        -h|--help) awk 'NR > 1 && /^#/ {sub(/^# ?/, ""); print; next} NR > 1 {exit}' "$0"; exit 0 ;;
        *) echo "Unknown option: $argument (try --help)" >&2; exit 2 ;;
    esac
done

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
the archive and the .ipa. Free some space - emptying the Trash, or deleting old archives in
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
say "Signing with team $team (for TestFlight, the team of your paid Apple Developer Program membership)."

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
# git status leaves out what git ignores, but Xcode's synchronized folder builds every file in ios/App, and SwiftPM
# every file in DeadwaxKit/Sources: `ls-files --others` lists both kinds, ignored and merely untracked (.DS_Store,
# which Finder leaves everywhere and neither builds, aside)
stray="$(git ls-files --others -- ios/App ios/DeadwaxKit/Sources | grep -v -e '^\.DS_Store$' -e '/\.DS_Store$' || true)"
if [ -n "$stray" ]; then
    stop "Files no commit holds are in ios/App or ios/DeadwaxKit/Sources - git ignores them, so git status doesn't show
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
# guard reads every send under Base.xcconfig's version: the lines before 12 Dec say 0.13, the ones since 0.13.<count>
already="$(helper sent "$derived/sent.txt" "$base_version" "$build")"
if [ -n "$already" ]; then
    if [ "$mode" = full ]; then
        stop "Build $build isn't above a build this Mac already sent for deadwax $base_version - the line in
$derived/sent.txt:
    $already
Apple takes a version's build numbers only rising, so it would refuse this one. Is this checkout's $BRANCH shorter
than the one that sent it? Nothing was built or sent."
    fi
    say "Build $build isn't above a build this Mac already sent for deadwax $base_version - the line in sent.txt:"
    say "    $already"
    say "Apple would refuse to take it; --$mode sends nothing, so going on."
fi

archive="$derived/archives/deadwax-$version-$build.xcarchive"
exported="$derived/export/$version-$build"
destination=upload
[ "$mode" != export-only ] || destination=export
# the last question, asked after the archive is checked and before the export: nothing after it can be taken back -
# the export makes the team's distribution certificate the first time, and the upload goes on to the testers
if [ "$destination" = upload ]; then
    question="Send deadwax $version ($build), $BRANCH at ${commit:0:7}, to App Store Connect? It goes on to every internal tester's TestFlight."
else
    question="Make the team's distribution certificate (the first time) and export deadwax $version ($build)?"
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
# for distribution only by the export
archive_build=(xcodebuild -project "$ios/Deadwax.xcodeproj" -scheme Deadwax -configuration Release
    -destination 'generic/platform=iOS' -derivedDataPath "$derived" -archivePath "$archive"
    -allowProvisioningUpdates "MARKETING_VERSION=$version" "CURRENT_PROJECT_VERSION=$build" archive)
export_build=(xcodebuild -exportArchive -archivePath "$archive" -exportPath "$exported"
    -exportOptionsPlist "$options" -allowProvisioningUpdates)

if [ "$dry" = 1 ]; then
    step "Dry run ($mode)"
    would "archive: ${archive_build[*]}"
    would "check $archive: deadwax $version ($build), $BUNDLE_ID, its icon catalog and privacy manifest"
    if [ "$mode" = archive-only ]; then
        would "say what the archive's Info.plist and bundle hold, and stop there: no export, nothing sent"
    else
        would "ask, answered only by a typed y: $question"
        would "export: ${export_build[*]}"
        say "   (dry run) the export's options (the run's own copy is removed when it ends; xcodebuild leaves its"
        say "   ExportOptions.plist and DistributionSummary.plist, the team id in them, in $exported, outside the repo):"
        sed 's/^/        /' "$options"
        if [ "$destination" = upload ]; then
            would "upload it to App Store Connect through the Apple ID Xcode is signed in to"
        else
            would "leave $exported/Deadwax.ipa for Transporter, sending nothing"
        fi
    fi
    step "Dry run: nothing was built, signed or sent."
    exit 0
fi

# ---------------------------------------------------------------- archive

mkdir -p "$derived/archives" "$derived/export"
rm -rf "$archive" "$exported"
log="$derived/last-archive.log"
step "Archiving (Release, for iPhone) - a few minutes the first time, less after"
built_at=$(date +%s)
if ! "${archive_build[@]}" > "$log" 2>&1; then
    grep -E "error:|warning: .*(sign|provision)" "$log" | head -20 >&2 || true
    tail -15 "$log" >&2
    stop "The archive failed; the whole log is $log. Nothing was sent. A signing error usually means Xcode isn't
signed in to the Apple ID of the paid team (Xcode > Settings > Accounts)."
fi
built=$(( $(date +%s) - built_at ))
say "Archived in $((built / 60)) min $((built % 60)) s: $archive"

app="$archive/Products/Applications/Deadwax.app"
[ -d "$app" ] || stop "The archive said it worked, but there's no $app. Nothing was sent."
made_id="$(helper plist "$app/Info.plist" CFBundleIdentifier)"
made_version="$(helper plist "$app/Info.plist" CFBundleShortVersionString)"
made_build="$(helper plist "$app/Info.plist" CFBundleVersion)"
[ "$made_id" = "$BUNDLE_ID" ] || stop "The archive's bundle id is '$made_id', not $BUNDLE_ID - it would be another app. Nothing was sent."
[ "$made_version" = "$version" ] && [ "$made_build" = "$build" ] \
    || stop "The archive is $made_version ($made_build), not $version ($build). Nothing was sent."
[ -f "$app/Assets.car" ] || stop "The archive has no Assets.car: Apple refuses an app whose icon isn't in an asset catalog. Nothing was sent."
[ "$(helper plist "$app/Info.plist" CFBundleIconName)" = AppIcon ] \
    || stop "The archive's Info.plist doesn't name its icon (CFBundleIconName): Apple refuses it. Nothing was sent."
[ -f "$app/PrivacyInfo.xcprivacy" ] || stop "The archive has no PrivacyInfo.xcprivacy. Nothing was sent."
say "deadwax $made_version ($made_build), $made_id: its icon in Assets.car, its privacy manifest in place."

if [ "$mode" = archive-only ]; then
    step "What the archive holds"
    helper bundle "$app"
    say "Signed:"
    # the first Authority is the certificate it was signed with: Apple Development, as install.sh's builds are
    signed="$(codesign -dv --verbose=2 "$app" 2>&1 || true)"
    printf '%s\n' "$signed" | awk -F= '$1 == "Authority" && !seen {print "  " $0; seen = 1} $1 == "TeamIdentifier" {print "  " $0}'
    provision=""
    if security cms -D -i "$app/embedded.mobileprovision" -o "$scratch/profile.plist" 2>/dev/null; then
        provision="$(helper profile "$scratch/profile.plist")"
    fi
    say "  profile: ${provision:-none read (security couldn't decode the app's embedded.mobileprovision)}"
    elapsed=$(( $(date +%s) - started ))
    step "Archive only, $(helper now): nothing was exported or sent"
    say "The archive is kept: $archive"
    say "No export ran, so no distribution certificate was made. To send this build: testflight.sh (or --export-only"
    say "for an .ipa), which archives again from the same commit."
    say "Took $((elapsed / 60)) min $((elapsed % 60)) s. Space: $space_before before, $(free_space) now."
    exit 0
fi

# ---------------------------------------------------------------- export, and the upload

# asked every time, and only a typed y goes on: Enter, n or no answer at all is no, and no option answers it
if ! asks "$question"; then
    [ "$destination" = upload ] || stop "Nothing was exported and no certificate was made. The archive is kept: $archive"
    stop "Nothing was sent. The archive is kept: $archive"
fi
log="$derived/last-export.log"
if [ "$destination" = upload ]; then
    step "Sending it to App Store Connect, through the Apple ID Xcode is signed in to"
else
    step "Exporting the .ipa (--export-only: nothing is sent)"
fi
if ! "${export_build[@]}" > "$log" 2>&1; then
    say "What Apple and Xcode said:" >&2
    grep -E "error|Error|ERROR|ITMS-|refused|denied|invalid|Invalid" "$log" | head -25 >&2 || true
    tail -8 "$log" >&2
    if [ "$destination" = upload ]; then
        stop "Not sent; the whole log is $log. The archive is kept ($archive): run again with --export-only for an .ipa
to send with Apple's Transporter app, if the upload from here is what failed."
    fi
    stop "The export failed; the whole log is $log."
fi

elapsed=$(( $(date +%s) - started ))
if [ "$destination" = upload ]; then
    # a record of what this Mac sent - the version, the build, the commit and when (UTC, with its year) - written first,
    # before anything that could fail, as the next run reads it back
    printf '%s\t%s\t%s\t%s\n' "$version" "$build" "$commit" "$(date -u '+%Y-%m-%d %H:%M UTC')" >> "$derived/sent.txt"
fi
when="$(helper now)"
if [ "$destination" = upload ]; then
    step "Sent deadwax $version ($build), $BRANCH at ${commit:0:7}, $when"
    say "Apple processes it for some minutes and emails when it's ready; then TestFlight on the phones offers it."
    say "(A list of what was sent from this Mac: $derived/sent.txt)"
else
    ipa="$(ls "$exported"/*.ipa 2>/dev/null | head -1 || true)"
    [ -n "$ipa" ] || stop "The export said it worked, but there's no .ipa in $exported."
    step "Exported deadwax $version ($build), $BRANCH at ${commit:0:7}, $when - nothing was sent"
    say "$ipa"
    say "To send it: open Transporter (Mac App Store), sign in with your Apple ID, and drag the .ipa onto it."
fi
say "Took $((elapsed / 60)) min $((elapsed % 60)) s. Space: $space_before before, $(free_space) now."
