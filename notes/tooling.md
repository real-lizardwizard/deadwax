# Tooling and environment: gotchas

Each of these cost real time. Don't rediscover them.

Moved verbatim from CLAUDE.md (2026-10-07), where it was loaded into every session; read it when your work touches this area. Sections refer to each other by title: `grep -rn "### <title>" notes/` finds one.

### Tooling and environment

- **A test on localhost can't see a SecureContext-only API fail (2.0.0-player.16).** Browsers treat
  `http://localhost` and `127.0.0.1` as secure, so AudioWorklet (and `crypto.subtle`, service workers,
  `navigator.clipboard`) is there in every local check - and missing on the plain `http://` address
  James actually opens deadwax at on his network. That is how .14's turntable shipped silent for him
  while every check passed. Test any feature that might lean on one from a non-local hostname too:
  headless Brave or Chrome with `--host-resolver-rules="MAP deadwax.test 127.0.0.1"`, loading
  `http://deadwax.test:<port>` (the orchestrator reproduced the turntable's bug that way). And know
  which APIs are SecureContext before relying on one: MDN marks them "Secure context".
- **The browser preview pane is not a reliable witness.** Two distinct failure modes, both
  of which read as product bugs:
  - **It doesn't paint when it isn't fronted.** `loading="lazy"` images never start loading,
    so `img.complete` is false and `currentSrc` empty even though the bytes serve fine —
    cover art looked broken twice this session and wasn't. `useEffect` also flushes late, so
    a mount effect can land *after* a synthetic input and clobber it. **Take a screenshot to
    force a paint before measuring either.** (That second one is why the metadata editor's
    re-seed effect skips its mount run — which made it genuinely robust, not just testable.)
  - **A hidden pane freezes every CSS transition mid-flight, and it reads exactly like a
    layout bug.** This cost real time while verifying the panel drag: a restored panel sat
    permanently at `scale(0.98)`, 12px off its saved position, with `getAnimations()`
    reporting `playState: "running"` forever on a 0.14s transition. It looked like `freeze()`
    fighting the `@starting-style` entrance. It was not — `document.hidden` was `true` and
    **rAF fired 0 frames in 3 seconds**, so the transition simply never advanced. One
    screenshot to force a paint and it settled to `transform: none` at exactly the saved
    610×520 / (434, 394). **The tell is a transition stuck at its FROM value with playState
    "running"** — check `document.hidden` and count rAF frames before believing any
    transform, position or size you measured mid-transition. Note the tab being *fronted* via
    `tabs_select` was not sufficient here; the screenshot was.
  - **It serves stale composites.** It has shown a panel as transparent, and shown pre-fix
    state after a reload, more than once.

  So: **verify against computed styles and DOM state rather than screenshots** — except when
  the thing you are checking needs a paint, where you need the screenshot first and the
  measurement second.
- **A transient upstream failure must never latch into a permanent dead end.** The `get art`
  button first disabled itself after a failed fetch, on the reasoning that the Archive simply
  has no cover for that release. That is usually true and sometimes badly wrong: the Archive
  goes away for minutes at a time exactly like MusicBrainz, and the two are indistinguishable
  from a single 404. It now says `retry art` and stays clickable. Same shape as the rejected
  download and the empty release list — **when an upstream answer could mean "never" or "not
  right now", leave the user a way to ask again.**
- **fanart.tv's API is on `webservice.fanart.tv`, not `api.fanart.tv`** - and their own API
  repository documents the latter. `api.fanart.tv` is the website: it sits behind Cloudflare and
  answers a bot check with 403 and an HTML challenge page whatever key you send, which reads
  exactly like a rejected key. The webservice host answers properly, and a bad key there gets
  `401 {"error":"invalid API key"}` - which is how this was told apart.
- **Wikimedia serves THUMBNAILS to robots and refuses ORIGINALS**, and the refusal is a 403
  whose body reads "Please honor our robot policy". So every Commons image here is fetched
  through `Special:FilePath?width=N`, never bare. The trap underneath that is worse: MediaWiki
  does not upscale, so asking for a width at or above the file's own resolves to the ORIGINAL
  and is refused - a 367px-wide photograph served at `width=300` and 403'd at `width=366`. That
  is why `safe_thumb_width()` asks Commons how wide the file actually is (one small API call per
  picture) and then stays under it. **Symptom to recognise:** the picker shows the image
  perfectly and saving it fails, because the preview asked for 600 of a large file and the save
  asked for the original. An SVG has no such limit - it is rasterised to a PNG at whatever width
  is asked - so logos are exempt and keep their full size.
- **MusicBrainz and the Cover Art Archive go unreachable for minutes at a time**, repeatedly,
  from dev machines. A failing search is far more often that than a bug — retry before
  concluding anything; the 503 path is deliberate and says which it is. It also produced a
  memorable false lead once: two consecutive runs gave opposite results and looked like
  case-sensitivity. It is *not* case-sensitive — all four casings of "The Slow
  Rush"/"Tame Impala" were verified to return identical results.
- **npm silently skips native binaries when Node is too old.** Vite 8 needs Node
  `^20.19.0 || >=22.12.0`; on 20.12.2 `npm install` merely *warns*, drops the unsupported
  optional `@rolldown/binding-*` package, and the failure only appears at build time as
  "Cannot find module './rolldown-binding.darwin-arm64.node'". The lockfile still records
  every platform, so Docker's node:22 stage is unaffected — this is a local-only trap.
- **On 20.12.2 the build now fails before it starts, and the error names none of this.** It
  dies as `TypeError [ERR_INVALID_ARG_VALUE]: The argument 'format' must be one of: ...
  Received [ 'underline', 'gray' ]` from `node:util`. `styleText()` only learned to take an
  ARRAY of formats in a later Node, rolldown calls it at module scope, so vite cannot even be
  imported — it is not a code error and no flag (`NO_COLOR`, `--logLevel`) avoids it, because
  it happens at import. **`npm run typecheck` still works and still checks everything**;
  `npm run build` needs the Node upgrade. The one thing to not do is go looking for the bug in
  `ui/`.
- **Past that, on this machine, `vite build` HANGS - and bare rolldown doesn't.** A preload shim
  that teaches `util.styleText` to take an array (and calls `syncBuiltinESMExports()`) gets vite
  imported, but the build then sat at 0% CPU for seven minutes with every `rolldown-worker`
  thread parked. Running rolldown's own CLI on the same input finished in **68ms**:
  `node --import <shim>.mjs node_modules/rolldown/bin/cli.mjs -c <config>.mjs`, with a config of
  `input: src/main.tsx`, `tsconfig: tsconfig.json` (it reads jsx/jsxImportSource from there),
  `platform: 'browser'` and `output.file: ../interface/dist/deadwax-ui.js`. **Since the phone
  player (spiked at 0.8.0, ported in 1.0.3) there are TWO entries**, so the config is `input: { 'deadwax-ui':
  'src/main.tsx', 'deadwax-player': 'src/player/main.tsx' }` with `output: { dir:
  '../interface/dist', entryFileNames: '[name].js', chunkFileNames: 'assets/[name]-[hash].js' }`
  - a single `output.file` cannot hold two entries and a shared chunk (since 2.0.0-player.36 the test
  bench's `deadwax-lab` is a third, in a config of its own, as vite builds it in a pass of its own - see
  notes/turntable-bench.md). Rolldown doesn't empty
  the folder as vite's `emptyOutDir` does, so old hashed chunks pile up in `interface/dist/assets/`;
  harmless, and `rm -rf interface/dist` first keeps it tidy. The Preact preset
  only adds dev-time plugins, so a production bundle loses nothing. It is a LOCAL workaround -
  Docker builds on node:22 through vite as normal, and the real fix is still the Node upgrade.
- **This checkout lived in iCloud-optimised storage until 2026-11-13, and much of it was evicted.**
  **It is now at `~/Code/deadwax`, which iCloud doesn't sync** (moved at James's request after a
  session found builds taking eight minutes and a git index write timing out there; the plans,
  the iOS plan and the test album stay in `~/Desktop/Code`). What it was like: `ls -lO`
  shows `compressed,dataless` on files across `node_modules/` and `.venv/`, so the first read
  of each one is a download: the pytest suite took **125s** cold and **1.4s** warm, and a
  faulthandler dump caught it 25s into importing mutagen. A tool that seems hung here is far
  more often fetching than stuck - check `ps` for CPU before killing it. (The vite hang above was
  NOT this: 0% CPU and parked threads, where a fetch shows I/O.) The move itself was one `mv`:
  a single `rename` that waited about six minutes on `fileproviderd` releasing ~25,000 files from
  iCloud, then `git worktree repair` for the worktrees inside it and outside it, and the
  `.venv/bin` scripts' shebangs rewritten to the new path.
- **Which `launch.json` the browser preview tool reads depends on the session's working
  directory.** Sessions started in `~/Desktop/Code` read THAT folder's `.claude/launch.json`;
  the v0.6.9 session, started in this repo, read this repo's own `.claude/launch.json` - and when asked
  for a name that wasn't in it, it started the plain `deadwax` config instead of failing:
  against the REAL `.devdata` database, with no library. **Check the name `preview_start`
  reports back before doing anything that writes.** The pattern is otherwise unchanged: a
  throwaway library of real FLACs with real tags and a throwaway database, both in the
  scratchpad, so `.devdata` is never touched. The server's port is fixed at 8080 in
  `src/main.py`, so only one runs at a time.
- **The `ui/test/*.sim.cjs` scripts fail inside the agent sandbox unless `TMPDIR` points
  somewhere writable.** They compile TypeScript into `os.tmpdir()`, which the sandbox refuses,
  and every sim - including ones nothing touched - dies identically, with only Node's version
  footer on its last line. `TMPDIR=<scratchpad> node ui/test/tags.sim.cjs` and they all pass.
  **Don't give pytest that TMPDIR, though** (nor run it with TMPDIR unset, which falls back to
  `/tmp`): `test_player_cache.py::test_a_setgid_bit_is_no_bar` then fails every time. The scratchpad
  and `/tmp` belong to group wheel, a new folder takes its parent's group on macOS, and chmod by a
  user outside that group silently drops the setgid bit, so the test's own `chmod(0o2700)` never
  holds. Under the shell's own TMPDIR (`/var/folders/...`, group staff) it passes. Found in the
  2.0.0-player.14 review, after it had read as "fails 3 runs in 22, cause unknown".
- **A TMPDIR reached through a symlink (2.1.65) once failed playlists.sim.cjs.** macOS's `/var/folders/...` is
  `/private/var/folders/...` behind a link, and Node keys `require.cache` by a file's real path, so the sim's
  `delete require.cache[path.join(OUT, file)]` missed and its "fresh" page kept the first page's store: "nothing held
  and the ask failed" drew "No playlists yet…", then a TypeError. Linux CI's `/tmp` is real, so only a Mac run with
  `TMPDIR=$(getconf DARWIN_USER_TEMP_DIR)` saw it. The five sims that drop compiled files from `require.cache`
  (playlists, deck, mylibrary, needslook, sidebar) now `fs.realpathSync` their temp folder; only playlists needed it
  (the rest look files up by `require.resolve` or by a suffix), and a TMPDIR resolved with `pwd -P` is still the habit.
- **A deadline test needs room for a slow runner (2.1.66).** The Last.fm routes' five "a part past the deadline" tests
  set the route's deadline to 0.3 s and held one part back 1.0 s. On GitHub's runner the parts that were NOT held back
  twice took longer than 0.3 s themselves (ios 8482a61a's run, 2 Dec: `listeners` None on Python 3.12, `top_songs`
  None on 3.14), so the tests failed with nothing wrong. They now set 1.5 s, hold the late part 3.0 s and expect the
  answer inside 2.5 s: the same three facts, with over a second either side. Tests only; nothing a user could notice.
  **(2.1.69) The two "asked at once" tests were missed then** and one failed the same way on ios 30983778's run
  (3 Dec, Python 3.12: 0.713 s against a 0.7 s bound, with two 0.4 s parts). Both now hold each part back 1.0 s and
  expect the answer inside 1.8 s - at once is about 1.0, the next worse way 2.0. `grep -n "monotonic() - " tests/`
  before calling a sweep like this done.
  **(2.1.71) A third kind, not a deadline on an answer: a WAIT the test shortens.** Main's 2.1.66 publish run
  (47027514409, python 3.14) failed `test_a_neighbour_whose_reads_run_out_of_time_costs_one_wait_in_a_while` with
  `(1, 1, 2)` for (asked, lines, etags), and so published no image (2.1.67 did, an hour later). The test sets
  `album_context.CONTEXT_SECONDS` to 0.5 s so the stalled neighbour (song-1) costs half a second, but that wait is
  every neighbour's: when the file was made again the OTHER side's reads (song-3) took longer than 0.5 s on the
  runner, the file was made without that side too, and it was a different file. GitHub's log says so itself ("resampled
  without the song after it"). Reproduced here by holding song-3's reads 0.6 s on the remake: the same assertion, the
  same two warnings. Nothing wrong in player_cache: the app waits 10 s, and a make that loses a side is kept under the
  plan without it by design. Both tests that shorten the wait now use 1.5 s (the stalled reads stay at 3 s), and the
  0.6 s stall passes. Before shortening a wait in a test, ask what else waits on it.
  **(2.1.73) And a fixed sleep that expects work to have been done in it.**
  `test_the_sweep_runs_on_a_timer_and_a_failure_never_stops_it` slept 0.1 s and expected three sweeps at 0.01 s apart;
  under other sessions' load on James's Mac it once ran fewer (3 Dec, in the Mac editor builder's full run; never on
  GitHub). It now waits until three have run, ten seconds at most, so a sweep that stops at its failure still fails
  the test. Not widened, and never failed: the relay's two older thumbnail tests (`test_the_whole_fetch_has_a_deadline…`
  with a 0.2 s deadline over 0.08 s hops, `test_an_ask_waits_less…` under 1 s) - the next ones to look at if one does.
  **(2.1.74) And a wait for the wrong moment.**
  `test_an_answer_that_comes_after_the_key_changed_is_answered_not_kept[replaced]` waited until the key was in
  `keeper.asking`, then changed LASTFM_API_KEY. The key lands there as `_asked()` makes the task, one turn of the loop
  before `_ask()` reads the key it asks with (src/lastfm_kept.py); when the test's 2 ms poll woke in that turn, the
  save went in first, `_ask` read the NEW key as the one asked with, and the answer was kept (5 Dec, once, in the iOS
  gate's full run on James's Mac; never on GitHub). Only [replaced] can: with the key removed nothing is kept
  whatever was read. The code is right - the key is read where the client reads it, nothing awaited between. The test
  now waits until Last.fm has been asked (`asks.calls == 1`), which is after that read. A wait in a test names the
  step the next line depends on, not the first sign that something began.
  **(2.1.76) The relays' deadline tests, which 2.1.73 named as the next to look at, and one did fail.**
  `test_the_whole_fetch_has_a_deadline_and_a_slow_archive_is_a_504` set a 0.2 s deadline over three 0.08 s hops,
  leaving 40 ms before the third hop had to have been asked. On GitHub's python 3.12 job (ios 25bb32b2's Tests run,
  6 Dec; a job that took 27 minutes against 3.14's 16) the first hop alone took over 0.2 s and only one host was
  asked. Reproduced here by holding the fake's first answer 0.13 s longer: the same assertion. The relay is right -
  `asyncio.timeout(deadline)` wraps the whole fetch. Six tests of that kind now have a second or so to spare: the
  cover relay's whole-fetch deadline and the artist pictures' twin (3.4 s over 1.2 s hops), the ask that answers
  before its fetch (0.5 s over a 3 s fetch, expected inside 2.5 s - the old "under 1 s" over a 0.3 s fetch would have
  passed an ask that waited for the fetch too), the queue that isn't the deadline (0.6 s fetches under 1.7 s), a
  turn waited for inside the deadline (1.2 s under 2.3 s), and the pending count (1.5 s, the held one 4 s). With the
  first hop held 0.6 s longer the widened ones pass; with every deadline tripled in the two endpoints (then put
  back) four of them fail. About 14 s more in the suite. Still short, and not failed: the original-size relay's 1 s
  deadlines against 4 s hops, and test_navidrome_listing.py's 0.2 s waits read `approx(0.2, abs=0.15)`.
  **(3.0.11) And an order nobody promised.** `test_originals_and_thumbnails_wait_only_on_their_own_kind` started two
  thumbnails together and waited until the first was the one asked. Each looks on the disk first, on a thread
  (`asyncio.to_thread` in `CoverRelay.answer`), so either can come back first; on GitHub's python 3.14 job (ios
  cbf0d393's Tests run, 16 Dec) the second most likely did, took the one turn, and the wait never ended. Reproduced by
  holding the first one's disk read 50 ms: the same "never happened". The relay is right - nothing says who of two
  asks made together goes first. The test now starts the second once the first has been asked. Two others in the file
  slept 10 ms and expected a disk read on a thread to have finished (the pending cap's three asks, and the cover
  with no room for its refresh); they wait for the ask itself now. The original sizes read no disk, so theirs are in order.
- **Installing Xcode breaks `git` until its licence is accepted.** `/usr/bin/git` is a shim that
  defers to the selected developer directory, and once `xcode-select -p` points into
  `/Applications/Xcode.app` it refuses with "You have not agreed to the Xcode license
  agreements" (exit 69) - which fails `test_source_bytes.py`'s `git ls-files` for reasons that
  look nothing like its subject. `sudo xcodebuild -license` fixes it and needs James's password;
  until then `PATH=/Library/Developer/CommandLineTools/usr/bin:$PATH` gets a working git.
  (Since then the iOS Simulator was tried and removed - the 8 GB Mac can't run it - and
  `xcode-select -p` points at `/Library/Developer/CommandLineTools` again, so git works as is.)
- **The agent's file tools write a `\u0000`-style escape to disk as the RAW character**, and a
  NUL in a file's first 8000 bytes makes git store the whole file as binary - GitHub then shows
  no diff for it at all. `\n` and `\\` survive as typed; only the four-hex-digit `\u` form becomes
  the character it names. It bit twice in v0.6.9 - the control-character regex in `tagEdit.ts`,
  then the sim check written to pin that fix - and was caught only because `git diff --stat`
  said `Bin`. It is exactly how `libraryTree.ts`, `tree.sim.cjs`,
  `LibraryTree.tsx` and `groupAlbums.ts` came to be binary - all five separators were respelled
  as escapes in 0.6.10. Nothing else notices, because a raw control character is legal in a JS
  string or regex and the code runs the same. Write such escapes with a byte-level replace.
  `tests/test_source_bytes.py` now fails on any raw control byte in a tracked source file, so
  catching this no longer depends on noticing `Bin` in `git diff --stat`.
- **A test clock moved by float steps can land a hair short of a boundary (2.1.34).** `later()` in
  `tests/test_album_context.py` once froze the player cache's clock at the real `time.monotonic()` plus
  the step, so `(x + 6) + 30 - (x + 6)` came out just under 30 whenever the sum crossed a power of two -
  and `test_safaris_rest_straight_after_its_probe_is_still_the_probes_file`, which steps exactly
  `VERSION_SECONDS`, saw its new play read as carrying on, now and then in CI (12 Nov, Python 3.12; the
  runner's uptime decides it, not the Python). Reproduced by starting the clock at 1048531.3 (just under
  2^20). `later()` now holds the clock at a whole second the first time, so every step after is exact.
  A test clock that steps onto a boundary starts from a whole number, as `test_people.py`'s 10 000 does.
- **A burst counted with real delays depends on the runner's speed (2.1.34).** `test_player_as_you.py`'s
  `Slow` answered each call 0.05 s after it was asked, and `most == 9` once came out 7 on a busy 3.14
  runner: the first of the nine were answered before the last were asked. `Slow(together=, alone=)` now
  holds each call after the first `alone` until `together` are out at once (2 s patience at most), so
  the count is exact; forced one at a time (every call unconfirmed), the three burst tests still fail
  with `most == 1`.
