# Candidates, downloads and peers

The main page these describe retired in 2.0.0-player.66 (see "The main page retired" in notes/app.md); the reasoning is kept as history.

The candidates panel, quality filters, retries, peers' speeds and the downloads panel.

Moved verbatim from CLAUDE.md (2026-10-07), where it was loaded into every session; read it when your work touches this area. Sections refer to each other by title: `grep -rn "### <title>" notes/` finds one.

**With logins on, downloads are per person** (2.0.0-player.49): who sees which, joining a download
somebody else asked for, cancel as leave, retry by any requester, Clear finished as hide, and one
Soulseek search starting at a time - notes/logins.md "Downloads per person (2.0.0-player.49)".

### The candidates panel in Preact (v0.9.10)

One of the 1.0 items, and first because the quality filters and "retry with the next peer" build
on it. `components/CandidatesPanel.tsx` mounted into `#candidates-root` (`display: contents`, so
`#candidates-window` stays a child of `#main-container`); its logic is `lib/candidates.ts`, pinned
by `ui/test/candidates.sim.cjs`. About 500 lines left main.js, with the dead download-defaults
reader (`getSettings`) that only it used.

- **Same ids and classes as the vanilla markup**, so main.css applies unchanged and resize.js
  still moves it by `#candidates-header` - delegated from the document, so it never cared who
  drew it. **Verified with a real pointer drag**: 128px each way moved it exactly there, once
  transitions were off. With them on, the frame-starved preview pane left the entrance
  transition part-played and the drag landed half a window off-screen - the harness trap in
  "Tooling and environment", not a bug; measure only after a screenshot has forced a paint.
- **Opened through the bridge (`openCandidates`)** by the vanilla releases grid's two Find
  buttons. They built the release payload themselves (`buildExpectedFromRelease` and
  `buildExpectedFromReleaseGroup`) until 2.0.0-player.15, when both were deleted for the ONE
  builder, `ui/src/lib/releasePayload.ts`, which the bundle hangs on the bridge
  (`buildDownloadRelease`) - see "Sources and Get". `openCandidatesPanel` in main.js is a
  one-line forwarder.
- **Download goes through `lib/downloadRequests.ts`** to the downloads panel's `enqueue`, so the
  "asking slskd..." row still appears on the click. A module rather than the bridge, because
  both panels are in this bundle; the downloads panel registers its handler while mounted.
- **Everything the vanilla panel learned is kept**: one `Search` value only the newest request
  becomes (`lib/latest.ts`, and the aborted request now stops the search in slskd), each row
  downloading as the release it was searched for, filters applied to an answer that lands after
  they changed, format chips cleared per search, the query box cleared per album, and
  `queryOverride` (only an EDITED query overrides - an unedited Re-search searches every name
  again). Filter defaults are read once from preferences, as the vanilla module scope did.
- **One small addition:** Enter in the query box re-searches.
- **Verified in the real page** against the slow fake slskd: results, free-slot and format
  filters, the Signals dropdown (badge, outside-click close, reset), an edited and an unedited
  Re-search (override sent, then not), Download (the pending row at 60ms, "Queued ✓", enqueued
  as All Mine), Escape, and both 0.9.2 races - a filter ticked mid-search kept "Searching" up,
  and Glory Box-then-All Mine showed All Mine with slskd told to stop the Glory Box search.

### Filtering candidates by quality (v0.9.11)

James: "infrastructure to filter and search by bitrate and depth, maybe by file size". slskd
passes Soulseek's file attributes through - `bitRate`, `bitDepth`, `sampleRate`,
`isVariableBitRate` - when the sharer's client reports them; the candidate carried only the
bitrates. It now carries `bit_depths`, `sample_rates` (distinct values across the folder) and
`variable_bitrate`, and the panel filters and sorts on them (`lib/candidates.ts`, pinned in
`candidates.sim.cjs`).

- **Judged by the folder's WORST file.** A 320 album with one 128 track is not a 320 album.
- **Unknown never satisfies a minimum**, the rule the signal sliders already had: an empty list
  means the client didn't say, never "low", and a folder that might be 16/44 must not pass
  "24-bit". **One exception, bitrate only**: an all-lossless folder with no reported bitrate
  passes a bitrate floor, because any lossless file beats any lossy bitrate - hiding every
  unreported FLAC behind "at least 320" would be absurd.
- **Size is the folder's total**, a min and a max in MB.
- **"Search by" became a SORT** - best match (the server's order), highest quality (lossless,
  then the worst file's depth, rate and bitrate; unreported sorts below reported), largest,
  smallest. Soulseek searches can't be narrowed by quality - slskd's search options are peer
  and count limits, nothing about the files - so filtering and ordering the answer is the whole
  of it. Ties keep the match order.
- **The row says what it knows**: `flac 24-bit 96kHz 3000kbps`, ranges for mixed folders,
  `VBR` where any file said so, and nothing invented for a file that reported nothing.
- **Phones: Signals and Quality hang off the whole filter row.** Right-anchored under a button
  near the left of a 375px row, the dropdown ran off the screen (-107px measured). That was true
  of Signals since it was built; nobody had opened it on a phone.
- **Verified in the real page** against a fake slskd offering a 24/96 FLAC, a 16/44.1 FLAC and a
  320 MP3: 24-bit kept only the first, a 320 floor kept all three (the FLACs by rule), a 500 MB
  ceiling dropped the 858 MB hi-res folder, and the quality sort put hi-res, CD, MP3 in that order.

### Trying the next peer (v0.9.12)

One of the 1.0 fixes, long on the "deliberately not built" list because the candidates weren't
kept after enqueueing. They are now.

- **A job keeps the rest of the list AS IT WAS SHOWN** - the user's filters and sort, not the
  server's ranking - up to `MAX_ALTERNATIVES` (10), in `alternatives_json`; `tried_json` records
  every (username, directory) it has been downloaded from. The filters say what they'd accept,
  so the next peer respects them. `EnqueueRequest.alternatives` is DECLARED (the pydantic trap,
  a fifth time avoided rather than hit) and optional.
- **The first schema change to `jobs` since it shipped.** `CREATE TABLE IF NOT EXISTS` never alters
  an existing table, so `JobStore.init` adds any column in `JOB_COLUMNS` that `PRAGMA table_info`
  doesn't list. Keep `JOB_COLUMNS` and SCHEMA in step; a test builds an old table and opens it.
- **The next peer is a different PEER** (`untried_alternatives`): a peer who refused or went
  offline once is the likeliest to again, so every username already tried is skipped, whatever
  the folder.
- **`retry_next_peer` (poller.py)** asks slskd to queue runners-up in turn until one accepts, at most
  `RETRY_ASKS` (3) per retry - each ask can take seconds while slskd connects - and records every
  peer asked, accepted or not. On success the SAME job moves (`store.move_to_peer`): new peer,
  folder and files, back to `queued`, error cleared - it reads as the download carrying on, not a
  second one beside a dead one. The old attempt's settled transfers leave slskd's list and its
  partials go where `SLSKD_INCOMPLETE_PATH` is set (another peer's, so nothing resumes from them).
- **Button always, automatic only when asked.** `POST /download/jobs/{id}/retry` (failed or
  cancelled only, 409 otherwise; a refusal from every peer is a 200 with `moved: false` and a
  `problem`, shown on the row). `AUTO_RETRY_PEER` (off by default, a new Downloads group in the
  settings tab) has the poller do the same on both of its failure paths. Off because the next
  peer down may be a different pressing or a worse rip, a choice somebody should see being made.
- **The row**: "↻ next peer" on a failed or cancelled job with `alternatives_left`, "trying next
  peer…" from the click (a `retrying` overlay, reconciled when a poll shows it active), "try N"
  once moved, and the retry's problem in red when nothing would take it.
- **Verified in the real page** against the slow fake slskd: a job picked from three peers stored
  the other two in the order shown; marked failed, "next peer" asked the offline one (refused),
  then the MP3 peer (accepted), and the row read "queued · mp3-peer · try 3"; failed again with
  nothing left, the button was gone.

### Asking the same peer again (v1.0.7)

James: "a button next to the next peer button to retry the same peer". **↻ retry** on any failed or
cancelled row - it needs no runners-up, so it shows where "next peer" doesn't - calls
`POST /download/jobs/{id}/retry_same`, which runs `retry_same_peer` (poller.py).

- **Only the files that didn't arrive are asked for.** It reads the peer's transfers first
  (`get_downloads([username])`) and leaves out any file slskd lists as succeeded; asking for it
  again would fetch it a second time. When that read fails it answers nothing, and every file is
  asked for, which at worst fetches one twice.
- **slskd supersedes the old record itself.** Read in its source: `DownloadService.EnqueueAsync`
  accepts a file whose previous transfer has ENDED and marks that record removed. So nothing is
  tidied first, unlike next-peer, and no partial file is deleted: slskd resumes from it when
  `retry.partial` is Resume. A test fails if `remove_incomplete_downloads` is reached.
- **A transfer slskd hasn't finished stopping is not asked for.** EnqueueAsync refuses a file
  whose transfer hasn't ended as "Skipped: Already in progress", inside a 201 whose body deadwax
  doesn't read per file. Straight after a cancel that is the usual case, so the route checks
  first and answers `retried: false` with "slskd is still stopping the last attempt - try again
  in a moment", leaving the job as it was.
- **The job carries on as itself**: `move_to_peer` with the same peer, folder and files - back to
  `queued`, error cleared, `tried` unchanged. With every file already there it just goes back to
  queued, and the poller files it.
- **The row**: "asking again…" while it asks (the `retrying` overlay, with `retryingSame` saying
  which kind), the refusal in red, and both buttons in one `.download-job-retries` group.
  **Two buttons didn't fit a 280px panel** (`min-width`, reachable by resizing): the title
  collapsed to nothing and the head overflowed. The head wraps now and the title keeps 5em, so
  on a narrow panel the pair drops to a line of its own at the right; at the 440px default and on
  a phone's full-width panel a row is unchanged.
- **Verified in the real page** against a fake slskd holding bob's failed Dummy (01 arrived, 02
  timed out, 03 refused): the button asked slskd for 02 and 03 only, the row read "asking
  again…" then "queued · 1/3 files · queue #2", and the log "asking bob again ... (2 of 3
  file(s))". Measured at 280px, 440px and 375px: no overflow, the pair adjacent at the right.

### A set shared one folder per disc (v1.0.1)

James, on the Experience edition of Wish You Were Here: a peer had every track, in `CD 1` and
`CD 2` folders "like it should be", and the panel showed two results from that peer that "both
look wrong" - 5 tracks called "CD 1" and the rest called "CD 2". A candidate was one (user,
folder), so each disc was scored alone against the whole two-disc release.

- **`join_disc_folders` (matching.py, pure) makes the set one candidate**: the same peer's
  folders, named as discs (`disc_folder()`: "CD 1", "cd2", "Disc 02", "Disc One", "[CD2]"; or
  "Album CD1" / "Album CD2" side by side), in the same folder, and each a different disc. It
  takes the album folder's name (or, for siblings, the name they share) and carries
  `disc_folders`, which the row shows as "2 disc folders". Left alone when unsure: two folders
  that are the same disc, or an album folder with tracks of its own beside its disc folders.
- **Joined unless the picked release is known to be ONE disc** (`is_single_disc`). A peer's
  "CD 1" of a two-disc deluxe can be exactly the standard album that was picked, and joined to
  its "CD 2" it would rank below itself. Only a Find with no tracklist at all is offered the set
  regardless: since v1.0.3 a card's Find stands for a real pressing, so that is the fallback for
  when MusicBrainz can't say which pressings the album has.
  A disc folder left alone is named with the album folder above it: "Wish You Were Here / CD 2".
- **A track pairs only with files from its own disc's folder** (`file_disc` in
  `match_tracks_to_files`), when some folder names that disc. Discs repeat titles, and a
  containment match took whichever came first: disc 1's "Have a Cigar" took disc 2's
  "Have a Cigar (alternative version)" with disc 2 listed first. That was a bug for the
  organizer even before joining, since it pairs the same way. A test fails without it.
- **The organizer finds each file by ITS folder, not the job's.** A joined job's directory is
  the album folder, but slskd names a download's folder after the file's own remote folder (its
  default `{source_directory}` pattern, read in slskd's `DownloadService.DeriveDestination`) or
  after the whole remote path. `find_local_file` now prefers the match agreeing on the most
  folders counted up from the file; `remove_incomplete_downloads` checks each file's own folder.
  Both discs can hold a file of the same name (`Pink Floyd - Wish You Were Here.flac`).
- **Verified end to end in the real page**, against live MusicBrainz and a fake slskd sharing
  the Experience edition three ways: `CD 1`/`CD 2` with no track numbers in the names and disc 2
  listed first; "... CD1"/"... CD2" siblings; and a lone `CD 2`. The first two scored 100 and 99
  as "11/11 tracks · 2 disc folders", the lone disc 61 as "Wish You Were Here / CD 2". Downloaded
  and filed in copy mode, all eleven tracks landed on the right disc and number, both "Wish You
  Were Here"s (335s on disc 1, 374s on disc 2) and both "Have a Cigar"s included.

### The peer's advertised speed is not your download speed

- **`upload_speed` is the peer's average upload rate over their whole history, to everyone —
  not a prediction of this transfer.** Soulseek reports it per user, so it is divided among
  however many people they are serving at once and averaged over conditions that no longer
  apply. It reads high far more often than it matches, which is what prompted this.
- **It used to render as `▼ 1.2 MB/s`, and a download arrow is a promise.** It now reads
  `peer avg 1.2 MB/s` with a tooltip saying what it is and is not. This is a correctness fix,
  not a cosmetic one: a number that visibly never matches teaches you to distrust every other
  number on the row, including the match score, which is the one worth trusting.
  **Do not "simplify" the label back to a bare rate.**
- **`has_free_slot` and `queue_length` are the better predictors and are already on the row**,
  which is why the fix was to relabel rather than to hide anything.
- **The units comment stays.** BYTES/sec, not bits — see the note in `matching.py`. Two
  separate things were once wrong here: the units (fixed earlier) and the meaning (fixed now).
  An older comment calling it "our download speed" is what the interface then went and claimed.
- **deadwax already weights it correctly**, and that did not need changing: `score_peer()`
  grants at most 0.2 for speed, and `peer` carries **0.08 of 1.0** in `WEIGHTS` — the lowest
  of the six signals. It is an availability tiebreaker, never a ranking criterion.
- **`.candidate-peer` had to gain `flex-wrap: wrap`.** The three chips fitted while the speed
  was `▼ 1.2 MB/s`; the longer label overflows a 159px row at 375px, and the panel is inside a
  fixed-width window with nowhere to overflow to. Measured after: `scrollWidth === clientWidth`
  on every row, document scroll width 375, two lines per row.

### Measuring what a peer actually gave you

Added in v0.6.4. `src/peer_speed.py` is pure and holds all of it; the poller feeds it and the
store keeps one row per peer.

- **There is NO way to know a transfer's speed before it starts.** Nothing in the Soulseek
  protocol probes throughput without moving bytes, so the only honest number is one you
  measured. That is what this is, and it is why the answer to "can you predict it" is no and
  will stay no.
- **Measured in the POLLER, not in the browser.** `ui/src/lib/speed.ts` already derives a live
  rate and reusing it was the obvious first idea. It is wrong: downloads run server-side and
  most finish with nobody watching, so a browser-side measurement records nothing for exactly
  the transfers you did not sit through.
- **It cannot be backfilled, and that is not laziness.** Deriving a rate from existing job rows
  means `created_at` -> `updated_at`, which spans the queue wait — a job queued 20 minutes and
  transferring in 2 computes a tenth of its real rate. Believable, consistently wrong,
  invisible by inspection. The existing data genuinely cannot produce this.
- **THE MEASUREMENT RULE, and two wrong versions of it that the tests caught.** What is
  measured is the span between consecutive MOVEMENTS of the byte counter, counted only when
  those movements are close enough together to have been one continuous transfer.
  1. *Bytes over wall-clock* is wrong for the queue reason above.
  2. *"Count an interval only if the previous interval also moved"* is wrong and **worse**,
     because it fails on the ordinary case rather than the rare one. We poll faster than slskd
     refreshes its counter, so movement and stillness ALTERNATE during a perfectly healthy
     transfer — the same fact `speed.ts` exists to handle — and that rule discarded every
     interval, measuring nothing at all. It passed the queue test and failed reality.
  So a still counter is judged by HOW LONG it stays still. Short (`MAX_COUNTER_LAG_SECONDS`,
  12s) is refresh lag and the span counts; longer is a queue or a stall and the measurement
  re-anchors past it.
- **`measured_rate()` returns None, never 0.0, and callers must not coerce it.** "We never got
  a good look at this peer" and "this peer gives you nothing" are opposite claims, and the
  second would render on a candidate row as measured fact.
- **Recorded on FAILURE as well as success.** A peer that half-sends gave you a real rate while
  it was sending and is exactly one you want a number for. A refusal that moved no bytes
  measures nothing and writes nothing — that is `measured_rate()` returning None, not a
  special case.
- **The average is capped at `SAMPLE_WEIGHT_CAP` (10) effective samples**, becoming an EMA past
  that. A plain running mean would hold a peer's first hundred transfers against them forever,
  through a house move and a new ISP.
- **On the row, the measured figure LEADS and the advertised one follows**, in green, because
  it is a different kind of thing rather than a second opinion of equal standing. **On mobile
  the advertised one is hidden when a measurement exists** — same principle as the connection
  pills, only render what earns its space, and it is strictly superseded there. It still shows
  when there is no measurement, which is most peers.
- **Absence is the ordinary case and renders as nothing.** Most peers have never been
  downloaded from. `_attach_measured_speeds()` therefore fails silently: a degraded read looks
  exactly like a peer nobody has met, which is the correct thing for it to look like.

### The downloads panel's optimistic overlays

- **Cancel and "clear finished" update the screen BEFORE the server answers, not after.**
  Both actions cost two sequential round-trips — one to deadwax, which itself calls on to
  slskd, and then a poll to see the result — and until v0.5.2 the row was pixel-identical for
  the whole of both. That is what "the buttons feel laggy" actually was: not slowness, but a
  UI that showed nothing at all while it waited to be told it was allowed to.
  Measured after: **3ms** to a visible change on cancel, **1ms** on clear, against ~1.6s and
  ~2.4s for the server to come back.
- **The overlay is laid over the polled data, never merged into it.** `jobs` from the poll
  stays authoritative and is never edited, so the worst case is a prediction that turns out
  wrong rather than corrupted state. `ui/src/lib/downloadOverlay.ts` is pure and holds all of
  it; the hook only decides when to call it.
- **Reconcile against the DATA, not against the request completing.** A cancel request
  returns before the job's status has necessarily changed, so dropping the overlay on
  completion flips the row back to "downloading" for one poll before it finally reads
  "cancelled". Waiting for the server's own answer to agree removes that flicker. The sim
  pins this case specifically.
- **A cancelling row stays in the list.** It is dimmed and reads "cancelling…", but it is not
  removed, because the transfer really is still running until slskd stops it. It does stop
  counting as active, which is what drops the badge and the toolbar summary on the click.
- **There is a 15s expiry on every overlay** (`OPTIMISTIC_TTL_MS`). If the server never
  confirms, the prediction is abandoned and the truth reasserts itself. An optimistic state
  that outlives its request stops being a prediction and becomes a lie — a row stuck on
  "cancelling…" while the file is still arriving is worse than never having said it.
- **A download is in the panel from the CLICK (v0.9.9, asked for: "I would like it if the
  downloads showed up in the downloads pane a bit quicker").** A job is recorded only once slskd
  accepts the enqueue - kept, so a refusal never leaves a phantom job - and slskd doesn't answer
  until it has looked the peer up and CONNECTED to them (`DownloadService.EnqueueAsync`:
  `GetUserEndPointAsync`, then `ConnectToUserAsync`), seconds for a firewalled peer. The panel
  had nothing to show for all of it. Now the Download button goes through the panel's own
  `enqueue` (through `lib/downloadRequests.ts` since the candidates panel was ported in v0.9.10 -
  a bridge entry, `enqueueDownload`, until then),
  which lays a `PendingDownload` overlay - "asking slskd…", the loading sweep along its empty
  track, counted as active so the badge moves too - and hands over to the real row when a poll
  brings the job (`visiblePending` hides it on that same poll, so both are never drawn). A
  refusal turns it into "refused" with slskd's own words and it stays, like any finished row,
  until "clear finished". Measured with a fake slskd taking 4s to enqueue: row in the panel at
  52ms, real row ~250ms after slskd answered.
  **slskd's reason needed its own fix**: slskd_api's `transfers.enqueue` returns `response.ok`
  and drops the body, and its session RAISES on a non-2xx (a response hook calling
  `raise_for_status`), so `SlskdClient.enqueue` posts on that session itself and reads the
  body off the `HTTPError` - "User bob appears to be offline" rather than "refused".
- **`/jobs` asks for queue positions side by side** (v0.9.9) - one after another, every queued
  job added a slskd round trip to every poll of the panel.

### Manual search (2.1.37, 2.1.38)

James (2026-11-24): "let's add a manual search in the requests tab" - chosen as **Soulseek by artist + album**:
type an artist and an album, including ones MusicBrainz doesn't have, see the folders people share ranked by
how well they fit, then by format and speed, and Get one. The iPhone and Mac app only, never the web. The
whole design, with the app's half and the checks for James's devices, is
`~/Desktop/Code/deadwax-plans/manual-search.md`; this is the server's half as built. One flag, `manual`,
declared on `FindCandidatesRequest` (2.1.37) and `EnqueueRelease` (2.1.38) - no new route, no schema change.

**Why the ranking had to change (2.1.37).** A question with no release id and no tracklist - the web's "album
as a whole" Get, and a manual search - has every track signal None, so the score renormalised over edition,
format and availability: **nothing scored the folder's name against the words**, and a wrong album the same
words found scored the same as the right one. So `matching.name_match(directory, files, artist, album)`, a
seventh signal, pure, 0..1:

- every word set is `normalize(text).split()`. **Noise**: all-digit words, `\d+(bit|khz|k|kbps)`,
  `FORMAT_WORDS`, disc markers (`_DISC_MARKER`, matched on the normalized TEXT, so "disc one" is both its
  words) and the, a, an, and. **Edition words**: every word an `EDITION_PATTERNS` match touches (so "super
  deluxe" and "box set" are both their words), plus "edition" - the edition signal's alone, never counted twice;
- A (the typed album) and B (the typed artist) lose their noise and edition words unless that empties them
  ("1989", "The The", Harmonia's "Deluxe");
- D is `folder_label(directory)`'s words ("Album / CD 1" for a disc folder) - or, when every word is noise
  (a "FLAC" inside "OK Computer"), the folder above the label's, once. Cleaned: B's words out - all of them
  when A hasn't the word; when A has it (a self-titled album), ONE occurrence, counted, and only the artist's
  own: before a dash (`_artist_prefix`: the name opens with B's words and a spaced dash or an en/em dash -
  "Weezer - Pinkerton", not "Jay-Z") or where the name has the word more often than the typed album does
  ("Weezer Weezer"); a name left with nothing is the self-titled album's and keeps it ("Weezer - 1994
  [FLAC]"). Noise out unless in A, edition words out **unless in A** (a departure:
  the plan takes them out unconditionally, which would score Harmonia's "Deluxe" folder 0 against its own
  typed name; A keeps an edition word only when it has nothing else, so "edition words don't lower the fit"
  is unaffected);
- `album_fit = |A ∩ D| / |A ∪ D|` ("OK Computer" against "OK Computer OKNOTOK" is 0.67); `artist_fit` is the
  share of B's words found in the path's words, or - per word - in at least half the audio files' names;
  `name_match = 0.65 album_fit + 0.35 artist_fit` (`ALBUM_FIT_SHARE`). A field with no words left (punctuation
  only) has no opinion, as a None signal has none: the other alone, and 0 with neither.

`score_candidate`, when `expected["manual"]`: `signals["name_match"]` first (the app draws the reasons in
order), and the score is `MANUAL_NAME_WEIGHT (0.80) x name_match + 0.20 x` the usual weighted blend of the
active signals - so fit comes first and format and availability sort folders that fit equally. The plan's worked
examples hold (prefer_lossless): a perfect fit in MP3 from a slow peer 0.92, a 0.67-fit FLAC from a fast one
0.83, a perfect FLAC 1.00, a perfect INSTRUMENTAL 0.95 (ranked under the plain one, its edition tag shown).
lossless_only still filters, the limit is still 50. **Without `manual` nothing changes**: no `name_match` key,
the same score - held by `test_a_question_without_manual_scores_exactly_as_before`, whose numbers were computed
from matching.py as it was at 2.1.35. **The 0.80 and 0.65 are reasoned, not measured**: check M3 settles them
on James's own searches.

The route: `find_candidates` answers **400 "Type an artist and an album."** for a manual question with either
field blank after stripping (the app never sends one), before anything is searched, and `expected` carries
`"manual": body.manual`. The search itself is any Find's - the typed words under `search_names`, no MusicBrainz
lookup (no artist id), `_store_state` silent (no release id); `query_override` is searched as typed and still
scored against the two fields.

**Review (2026-11-24), the artist's word in a self-titled search.** As first built, a word both the artist's
and the album's was kept in every folder name, so typed Weezer / Weezer gave `Weezer - Pinkerton` 0.675 and
`Weezer/Weezer (Blue Album) [FLAC]` 0.567, and `Peter Gabriel - So (1986)` tied `Peter Gabriel 3 (Melt)` at
0.783. The review proposed counting one occurrence of each artist word out of every name; that alone ties
"Weezer (Blue Album)" in `Weezer/` with "Weezer - Pinkerton" (both lose their one Weezer) and Melt with So,
so the occurrence counted out is the artist's own - before a dash, or one too many - as above. Pinkerton is
now 0.35, the Blue Album 0.567, Melt 0.783 and So 0.35;
`test_a_self_titled_search_ranks_the_album_above_the_artists_others` holds five such pairs at equal format
and peer (seen failing before the fix, and with the plain one-out-of-every-name rule).

Tests: tests/test_matching.py's "a manual search" section (fit, order, bounds, unchanged), and
tests/test_manual_search.py through the whole app with real JSON (the flag reaches the ranking - it fails with
the field undeclared - the 400, and no `name_match` without it). Every fault the plan lists was put in and seen
failing, then restored.

**A manual Get sent twice (3.0.21).** A manual search's Get has no release id, and /enqueue neither checked nor
locked a release without one: the same Get sent twice - the app's first answer lost on the way, Get tapped again
(the apps' Q16 trace, finding 3) - reached slskd twice and made two jobs for the same files. Now, **for a manual
release with no id only**, the peer and the folder stand in: `store_index.folder_key(username, directory)` is
`release_lock`'s key (the name's length first, so no pair spells another's), and under it
`store_index.folder_coming()` asks `store.folder_job()` - the newest job with that very `username` and
`directory` that is `still_coming` (queued, downloading, being filed, or failed with a retry pending) - and
answers `in_flight_words`: a 409, "already downloading from bob", nothing asked of slskd. Never a join: a
second person's Get of the same folder is refused, not added to the job (a manual download had no join before
either). Another folder of that peer, that folder's name on another peer, and the same Get once the first has
ended all start. A Get with no id that isn't manual is as before - neither checked nor locked
(`test_a_get_with_no_id_that_is_not_manual_is_still_never_checked`) - and a manual one WITH an id goes by the
id. The retries are untouched (a job with no id locks on `job:<id>`, as since 1.0). Tests:
tests/test_store_index.py's "a manual search's Get, known by its folder"; the two that hold the guard were seen
failing with the route's lines taken out. Not verified: what slskd itself does with the same files enqueued
twice - the guard means deadwax no longer asks.

**A manual Get joined by someone else (3.0.23).** 3.0.21's refusal was right for the same person asking twice and
wrong for a second person: "already downloading from bob", and nothing they could do about it. Find's Join and
the album page's Add both go by a release id, which a manual download hasn't got, so once it was filed the only
way to have it was a star made in another Navidrome client. `/enqueue` now joins them (`_join_folder`, logins on):
a request on the job already bringing that folder in from that peer, nothing asked of slskd, the answer
`{queued: 0, job_id, joined: true}` a pressing's join gives - and filing grants every requester the album it ends
in (`grant_job`, by the job's album since 2.1.40). Only for the very same files: a manual Get of other files of
the folder is still refused, since the download under way won't bring them. Decided again under the job's own
lock (`job:<id>`), taken inside the folder's lock - nothing takes the two the other way round - so a join never
lands between the last request leaving and the cancel. Someone already waiting for it is refused as before.
**Verified**: tests/test_downloads_per_person.py, through the whole app with two people signed in. **Not
verified**: against a real slskd, or from the apps, whose manual Get was written before any answer said `joined`.

**Filing by its own tags (2.1.38).** What happened to a release-less, trackless job was the opposite of what
a manual search wants: the folder named from the TYPED words (a lowercase "radiohead" made a second artist
folder), shared with any folder of that name (a known pressing's folder got an unknown pressing's tracks),
album/albumartist/artist overwritten with the typed words on every file (a compilation's artists lost), a
CD1/CD2 set with "01.flac" in each colliding ("two files map to the same destination"), and - the surviving
date tag making the expected name "OK Computer (1997)" - every tagged share flagged `misfiled`. All of it is
now changed only when `release.get("manual")`; every other job plans and writes exactly as before
(`test_a_release_less_job_without_manual_is_planned_and_tagged_exactly_as_before`, the group fallback's plan
and tags spelled out).

- `EnqueueRelease.manual` declared, reaching release_json through `model_dump()` - **only when true**
  (`exclude={"manual"}` otherwise), so every other job's stored release is byte for byte what it was.
- `plan_organization` finds every source FIRST (`located`, once per file - the loop used to find each as it
  went; same calls, same results), then for a manual job `_manual_names` reads each with
  `library.read_track` (imported inside: library imports organizer at its top) - an unreadable file is
  `{}`, untagged, and reading never raises - and `own_tags_release(release, tags)` (pure) names it:
  `_commonest(albumartist) or _commonest(artist) or` the typed artist, `_commonest(album) or` the typed
  album, `_commonest(date)[:4]`, `_commonest(originaldate)[:4]` - **library._commonest over the tags in the
  scan's own running order** (`track_order`, with each file's filed name), so the folder is named from
  exactly what `read_album_dir` reads back and `expected_dirname` agrees, ties included. No edition fields,
  no ids, `manual: True`. The plan carries `manual` and `naming` (only on a manual plan).
- `resolve_album_dir(..., manual=True, job_id=...)` -> `_resolve_unmatched_dir`: the plain name, then
  `[unmatched]`, then `[unmatched-<job id>]` (then `-2`, `-3`…, never back to a pressing's
  folder), sharing a folder only when no audio file in it holds a release id (`holds_album_id`, which reads
  every file, and counts a folder it can't list as holding one) - an untagged folder (the settled rule), its
  duplicate titles skipped by `find_duplicate` as for any id-less job. `UNMATCHED` goes through the
  template's discriminator, so `edition_from_dirname` reads it back and the folder isn't misfiled; Apply
  release renames by the release and drops it (retag's merge when that pressing is already held - read, not
  run).
- Files keep their sharer's names; when the job's audio spans more than one disc, a `<disc>-` prefix, the
  disc from the file's own disc tag else its folder's marker (`matching.file_disc`) - from the file's facts,
  no number made up, and none on one disc. A disc is a number from 1 (a `-1` or `0` tag is none); when the
  tags name one disc or none but the folders' markers several, the folders' are used. Names that still meet
  (compared case folded, as a case-insensitive disk would) take their own folder's name before them
  (`Side A-01.flac`), and anything left is numbered (`01 (2).flac`): no two sources are ever planned to
  one name.
- Each audio operation carries `fill` (`own_tags_fill`, pure): `album` when the file has none; `artist` and
  `albumartist` only when it has NEITHER (a compilation's per-track artists without an albumartist get no
  albumartist). `execute_plan` calls `write_own_tags(path, fill, drop=MANUAL_DROPPED)` for a manual plan
  instead of `write_tags`: only the fill set, `musicbrainz_albumid` and `musicbrainz_releasegroupid` deleted
  (the v1.0.1 rule, extended to the group), the artist ids kept (they say who; Apply release rewrites them),
  failures logged and tolerated. Easy MP4 has no name for the group, so for an m4a the raw atom the scan reads
  (`library.MP4_RELEASE_GROUP_ATOM`) is deleted too. The plan writes nothing (`test_a_manual_plan_touches_nothing`).
- The poller's `_enrol_for_review` labels a manual plan's review row with `naming`'s artist and album, not
  the typed words. `grant_job` is untouched: same_release is always False without an id, so a filing is
  ADDED and everything already there FLAGGED (logins on), as for any id-less job. Library care's flag keeps
  the typed words as its label.
- Find's answer gains `"manual": true` for a manual question (left out otherwise) - the app's gate: an older
  server would drop the flag and file by the typed words. `/jobs` reads `json_extract(release_json,
  '$.manual')` beside the group and edition, and a row gains `"manual": true` only when true.

What stays as it is, on purpose (the plan's 2.4): no "already have it" check by name, no lock for a manual
Get (two at once are two jobs; the second files its new tracks or is FLAGGED), `_store_state`, `already_have`,
`in_flight`, `held_copy` and `other_pressings` untouched.

Tests (real mutagen FLACs, and the tiny m4a): tests/test_organizer.py's "a manual search, filed by its own
tags" - Picard-tagged FLACs, typed lowercase, untagged, mixed, a two-album folder, every collision, CD1/CD2,
the binding check (`inspect_album` of the SCANNED album holds `no_release` and neither `misfiled` nor
`artist_split`, four shares), the golden job, grants, errors degrading, the m4a; tests/test_poller.py (the
review row's label, unreadable files through the whole poller); tests/test_jobs_route.py (`manual` on a manual
row only); tests/test_manual_search.py (stored as declared, nothing stored otherwise, Find's echo). Every
fault the plan lists for S2 was put in and seen failing, then restored.

Not verified: a real slskd and Navidrome (the poller's path for a release-less job ran only against the
suite's fakes); Soulseek's real tag habits; whether Navidrome shows an `[unmatched]` album beside a matched one
of the same name as one album or two (M9 - it decides S3's "exactly one" rule).

**Review (2026-11-24), what it found and what was fixed.** Three things, each with a test seen failing first:
- *Filing safety.* `read_album_mbid` answers from the first readable file, so a matched pressing's folder
  whose first file was untagged (a hidden track sorted first) read as untagged, and a manual download was
  filed into it. A manual job now asks `holds_album_id`, every file read; read_album_mbid's other callers
  were left as they are (the non-manual `resolve_album_dir` shares the same blind spot for a matched job -
  reported, not changed then; fixed in 2.1.39, below). `test_a_folder_naming_a_pressing_in_any_file_is_never_shared_though_its_first_is_untagged`.
- *Ranking.* The artist's word in a self-titled search - in 2.1.37's write-up above.
- *Filing.* The disc prefix trusted the disc tag over the folder: CD1/01.flac and CD2/01.flac, both tagged
  disc 1, met on one name and 2 of 4 files were filed with `failed: 0`; a `-1` disc tag named `-1-b.flac`.
  Now the folders' markers when the tags can't tell discs apart, a disc from 1, and no two sources to one
  name (the bullet above).

Known limits, kept on purpose:
- Under an `ALBUM_FOLDER_TEMPLATE` without `{edition}`, the discriminator is appended as ` [unmatched]`, which
  `edition_from_dirname` doesn't read back, so Needs a look flags that folder "Folder name doesn't match the
  tags" until a release is applied.
- An INSTRUMENTAL (or any other edition) of the album scores 0.95 to the plain one's 1.00: only 0.20 of a
  manual score is left to edition, format and the peer, so a plain MP3 from a busy peer falls under an
  instrumental FLAC from a free one. Edition is weighted, never a filter; its tag shows on the row.
- A manual download of a pressing deadwax already holds is filed as a second copy, under `[unmatched]`: the
  sharer's ids are dropped before filing and a manual job never compares them, so nothing says it's the
  same. Applying that release to it later goes through retag's merge (read, not run).
- A CD1/CD2 set whose files are all tagged disc 1 keeps that tag (a file gets only what it lacks): the
  files are filed apart, but the scan reads every track as disc 1 and orders them by number, then name -
  1-01, 2-01, 1-02, 2-02, the discs interleaved - until a release is applied.

### Every file's release id (2.1.39)

James, 24 Nov, on the blind spot manual search's review found: "Yes, fix it first". `read_album_mbid` read the
first readable audio file and stopped - "every track in a folder belongs to the same release". Not so: a hidden
track or a bonus rip with no tags, sorted first by name, made a folder of one pressing read as untagged, and the
untagged rule ("never treat unknown as different") then shared it with a download of ANOTHER pressing. Its
tracks went in, and the scan, which keys a folder on its commonest id, counted them as the first pressing.

- **`organizer.folder_release_ids(directory)`** reads every audio file with the scan's own reader
  (`library.read_track`), in the scan's running order (`track_order`), "" for a file with none. A folder that
  can't be listed raises, as before - the caller decides, nothing is guessed.
- **`read_album_mbid` is the commonest of them** (`library._commonest`, the scan's rule, ties to the first in
  running order), None when no file has one. So a folder is the release the scan will call it - for every caller
  at once: `resolve_album_dir` (sharing a folder), the plan's `same_release` (duplicates by number or by title),
  the store index's `_look` ("tagged") and `_moved_to`, and Artwork's lookup by the album's own release.
- **`holds_album_id`** (a manual search's: any id at all) reads the same list; an unlistable folder still counts
  as holding one.
- **What changes for a folder mixing untagged files with one release's**: it now counts as that release for
  sharing a folder and for Find's "already have it". Untagged files don't vote, so ONE tagged file among ten
  untagged ones makes the folder that release - an old rip that one deadwax download filled in. Before, it
  depended on which file sorted first.
- **Duplicates are judged file by file** (the review, below): `existing_tracks` carries each file's own id
  (`_read_track_and_release`, the same open), and `find_duplicate(existing, key, title, release_mbid)` matches a
  file tagged with this release by (disc, track), any other file - untagged, another pressing's, or all of them
  for a job naming no release - by title. It returns the entry, not its name.
- **The plan's `same_release`** (what grant_for gives on a filing that placed nothing) is the folder's commonest
  id being this release AND every track found already there being found in a file of this release. A twin in an
  untagged rip's file makes it False: FLAGGED, nobody's on a guess.
- **Cost**, N audio files in the folder (each open parses the tags, embedded pictures included):

  | path | before | now |
  | --- | --- | --- |
  | Find, `/enqueue`, retries, Add to my library (`_look`), per held folder | N+1 | 2N |
  | Find on a part-held album (`filing_folder` -> `resolve_album_dir`), per candidate folder | +1 | +N |
  | the filing plan on an existing folder (resolve, `existing_tracks`, `same_release`) | about N+3 | up to 4N |
  | an artist's re-file (`reindex_moved`), per album | 1 | N |
  | Library care's bulk Get covers, per album without art | 1 | N |

  Nothing runs per track or inside a scan; the bulk run waits on the network anyway. Not measured on a NAS.
  Left for later: `_look` and the plan could take the commonest from `existing_tracks`' own pass, but it is in
  name order with the filename's number as a fallback, so a tie could differ from the scan's.

Tests (`tests/test_editions.py`), each seen failing on 2.1.38's code:
`test_a_folder_is_known_by_its_files_though_its_first_is_untagged` (a hidden untagged "00" first, the rest
another pressing: kept apart by its catalogue number; the same pressing still shares it) and
`test_a_folders_release_is_its_commonest_as_the_scan_reads_it` (a stray id outvoted; a 1:1 tie goes to the
first in running order, not by name, exactly as `read_album_dir` - seen failing with the sort taken out; no ids
is None). One test pinned the old accident and was restated: tests/test_store_index.py's
`test_a_folder_whose_first_file_is_not_this_release_is_not_held` (this release's two tracks and an untagged
"00 - Intro" read as not held, where a "99 - Outro" would have been held) is now
`test_a_folder_is_this_release_by_most_of_its_files_not_by_its_first`: held, complete; not held once three files
name another release, nor with every file untagged. It fails on 2.1.38's code.

**The review (one agent, 24 Nov).** No folder where `read_album_mbid` and the scan disagree (same files, order,
tie-break, stripping; an unlistable folder raises as before; `read_track` is more forgiving per file than the old
unguarded `audio.get`). No import cycle (store_index imports library at its top). Found and fixed:
- *A gap-filled rip judged as the pressing.* With the folder's commonest id deciding `same_release`, a rip of ten
  untagged tracks plus deadwax's bonus track 6 of the eleven-track pressing read as that pressing, and a second
  download's "Closing" (its 11) found no file numbered 11 and was filed beside the rip's "Closing" (its 10) - one
  song twice; and a filing that placed nothing there was granted, not flagged. Fixed by judging duplicates file
  by file (above). tests/test_no_second_copy.py's `test_an_untagged_rips_numbers_never_say_which_song_it_is`
  (seen failing with the folder judged as a whole, and its `same_release` line with the grant change taken out)
  and `test_everything_already_in_this_pressings_files_is_the_same_release`.
- *The docs said "most of its files"*; untagged files don't vote. README, organizing.md and downloading.md say
  "its tagged files name most often" now, and organizing.md's second-copy rule is file by file.
- *Cost understated* ("once more"): the table above.
- Noticed, not changed: disc_art.py (around 220) takes the first file that has an id, not the commonest; a
  folder whose first file is untagged now gets Library care's bulk Get covers (bulkTargets picks by the scan's
  id, which the art lookup now agrees with).

### The Done row's album (2.1.40)

Manual search's slice S3 (`~/Desktop/Code/deadwax-plans/manual-search.md` 2.5, numbered 2.1.38 there): the
native app's Requests shows a manual search's finished download, and to open it the app has to get from the job
to the album. The id bridge found a download's album by its release, and a manual download is filed by its own
tags with the sharer's ids dropped - usually NO release id - so this is the bridge by job. Nothing on the web
asks it, and the app's A1 ignores both new fields: README and docs/ are unchanged (the web's Done row still
looks a download up by its pressing's id, as docs/downloading.md says).

- **`jobs.album_id` for every manual filing.** `store.set_job_album(job_id, album_id)` (an UPDATE, through
  `_ledger`'s never-raises), called by `poller._organize_if_enabled` with `index_folder`'s id at both sites -
  filed, and everything already there - BEFORE `grant_job`, only when the id isn't None and the job is manual
  (`_is_manual`: its stored release's `manual`, which enqueue keeps only when true, or the plan's). Needed
  because the grant doesn't always write it: **the spec's "with logins off grant_job writes nothing" is wrong
  in general** - with logins off `local` has a library, so an ordinary filing is ADDED and `set_job_grant` does
  write album_id (seen: a logins-off filing ends `album_id 1, library_grant 'added'`). What it doesn't write: a
  flag with logins off (a manual download whose every track was already in the id-less folder it is filed as -
  the second site), a request whose requesters can't have a library (the break-glass admin's), and requesters
  who have all cleared it. A grant that does write writes the same id. `grant_job`, `library_grant` and every
  other job's album_id are untouched.
- **`/jobs`' `filed_as: {artist, album}`** on a manual row whose job has an album id: the names of the store
  row it leads to, through ONE `index_follow` for all such rows (none when there are none), so a disc folder
  merged since names the folder it joined. Only a live row counts - `pins.album_state(row, root) == "present"`,
  the pins' own rule, so a row of another library root is not live either. A failed read (raised, or the
  index's None) leaves `filed_as` out, never a 500. `list_jobs` now selects `album_id`.
- **The id bridge's third key, `job_id`** (`Query(None, ge=1)`): exactly one of the three, else 422 ("ask by
  exactly one of release_mbid, navidrome_id and job_id"). The release path is the old body moved into
  `_by_release`, unchanged; `_by_job`:
  - the job through `download._job_for` (imported - no cycle: store_album already imported two modules that
    import download, and download imports nothing of store_album): the asker's, or anyone's with Everyone's
    downloads; 404 "No such download job" otherwise, and for no such job;
  - its album_id -> `index_follow` -> the row; none, or not live by album_state -> `EMPTY` (`present: []`,
    every id null, `other_pressings: []`, no `yours`);
  - a row with a release id by now (Edit album > Release since) -> `_by_release(that id)`, so the answer IS
    `release_mbid=`'s (the test compares the two JSON bodies);
  - otherwise the row through `_live` (its folder gone: marked `missing`, and the empty answer) and `_facts`,
    `yours` as the release path computes it, and `navidrome_id` from **`navidrome_album_by_name(client, artist,
    album, year, track_count)`** (the row's four): a search3 on the row's album title (albumCount
    SEARCH_ALBUMS, no artists, no songs) as `client_for(request)`; an album believed only with NO
    `musicBrainzId` (missing, not a string, or blank), `fold_name(name)` equal to the row's folded album, the
    row's folded artist in `_album_artists(album)` - navidrome_listing's own helpers, so this and "Not in
    Navidrome" can't disagree - its `year` the row's (both as four digits: Navidrome's number, the row's date
    tag's first four) whenever both say one, and its `songCount` the row's `track_count` whenever both are
    positive. With none believed, a second search3 on "<artist> <title>", the same rules. Exactly one distinct
    id among what was believed, or None. SignedOut is raised (a 401, as everywhere); any other NavidromeError
    is None. No by-name answer is kept in `_navidrome_ids` (that cache is keyed on a release). **Cost: up to two
    search3 per look** (one when the title alone finds it, or Navidrome refuses).
- **Review (24 Nov), three findings, each fixed with a test seen failing first:**
  - *Another folder's album.* With title and artist alone, an older id-less "Radiohead/OK Computer (2009)"
    that Navidrome lists was taken for a manual download just filed as "Radiohead/OK Computer (1997)" and not
    yet scanned - `present` the new folder, `navidrome_id` the old one's, which the app would then keep. Now
    the year and the song count must agree wherever both sides say them: the year tells the two copies
    apart, and the count also refuses an album Navidrome hasn't finished scanning (it's asked again later)
    and one Navidrome made of two id-less copies at once (▶ would play both). A year or count only one side
    says doesn't count against an album, so two copies with the same date and track count, or a Navidrome
    answer without them, still read as one (the review's scratch test, whose Navidrome album had neither,
    still answers the old copy - by that rule).
  - *A common title past the first 20.* "Greatest Hits", "Live", "II": the title's answers can be all
    other artists' albums. Hence the second search on "<artist> <title>". That Navidrome's album full text
    holds its artists' names as well as its own, so the second search can find what the first cut off, is
    from Navidrome's source as I recall it (the album's name, sort name and album artist and artist names,
    every query word matched against them) - NOT read here: the notes cite a shallow clone at 46c4327
    (notes/player.md) but no copy of it is referenced, and nothing was checked on a real server. Were the
    artist not in it, the second search would find nothing more, and the answer would stay null.
  - *No LIBRARY_PATH.* `_filed_as` gave `filed_as` for any present row with no root (album_state counts
    every row then) while the bridge answers empty without one; it now answers nothing, asking nothing.
  The review's fourth finding (a Navidrome id the app keeps going stale after Edit album > Release) is the
  app's, on `ios`.
- **Decided here:** a job with no album id is never looked up by its typed words (a test puts an album of
  exactly those words in the store and Navidrome and expects nothing); a row whose folder has gone answers
  `navidrome_id` null too, not a Navidrome album of its name - there is nothing of the store's to open.
- No new route: tests/test_logins.py's ROUTES unchanged. tests/test_ios_contract.py passes as it is; the spec's
  `Routes.storeAlbum` gaining `job_id` is the `ios` branch's (A2), when its copy of the routes changes.

Tests: tests/test_manual_search_album.py (49), through the whole app with step 5's fake Navidrome
(tests/test_personal_libraries.py's `on`) wired as the player's client too, its search3 as Navidrome's is read
to search (every query word in the album's name and artist, at most albumCount albums). 40 mutations of the new
code were put in one at a time and each made at least one of them fail, then restored: no set_job_album, set for every
job, set after the grant, list_jobs without album_id, filed_as without the live check / without following
merges / one read per row / errors not caught / on non-manual rows, the bridge without `_job_for` / with the
requester check alone (an admin 404s) / without the matched-since branch / the live check / `_live` / merges
followed / `yours` / guessing by the typed words, the by-name lookup as the shared account / on the typed words
/ believing an album with a release id / treating a left-out musicBrainzId as an id / taking the first of
several / without the artist check / with the album's `artist` field alone / without the name check / without
folding / swallowing SignedOut / raising NavidromeError, and the old two-key 422 and an unbounded job_id; and
for the review's fixes: the year not checked / the count not checked / a year or a count only one side says
blocking / a year as a string not read / the row's year and count not passed / no second search / the second
search made always / the second search alone, and `_filed_as` without its root guard.

Not verified: Navidrome's real search3 answer for an album with no MusicBrainz id (shaped from its source:
musicBrainzId empty or left out - both are handled and tested); what its album `year` is (taken here to be its
files' date year, as the row's is - a Navidrome answering another year, say the original's, for a reissue's
files would leave the album null, never the wrong one); what its album full text holds (above); whether Navidrome lists an id-less copy and an
`[unmatched]` one of the same name and album artist as one album or two (M9, M17 - the "exactly one" rule says
null when it's two); anything against a real slskd or Navidrome.

### A finished download is never cancelled (2.1.45)

Found reviewing the Mac app's Requests table (redesign slice R8, 25 Nov). Its Cancel confirmation held the row as it was
when Cancel was clicked, and `POST /deadwax/jobs/{id}/cancel` checked nothing. So a download whose last file arrived
while the question was open was marked `cancelled`. That either cancelled a filing half-way, or called a filed album
cancelled, and its Done row turned into Needs attention. The web app and the phone never offer a cancel once a download
is being filed (`row.cancel` is null while `organizing`), but nothing held the server to it.

- **The route refuses** a job in `store.FINISHED_STATUSES` (`complete`, `organizing`, `organized`) with a 409 whose
  detail is `ALREADY_FINISHED`. It decides on the job as it is now, read again under the job's lock, before a user's
  leave or the cancel itself.
- **The status's own write is guarded too**: `update_status(..., unless=FINISHED_STATUSES)` adds
  `AND status NOT IN (...)` to its one UPDATE and says whether it wrote. The guard is needed because the poller starts a
  filing (`complete`, then `organizing`) without the job's lock. A cancel that loses that race has already asked slskd
  to cancel transfers that had all arrived, which touches nothing a filing needs. It then answers the same 409 and
  removes no partials.
- **Left as it was:** the other direction. The poller writes `complete` over a `cancelled` it didn't see, if a cancel
  lands between the poller's read and its write. That was there before, and the cancelled transfers make it rare.
- **Also left:** a user's last leave that loses the race has left, though the 409 says nothing was cancelled. The
  filing then grants the album to whoever else still waits, and to nobody if no one does.
- **Tests:** `tests/test_cancel_finished.py`.

### A damaged download is refused, and the next source says how it differs (27 Nov)

The cause: 23 FLACs from two Soulseek sharers had 807 to 6,140 stale bytes after the end of their audio (the sharer's
copy loop wrote its whole 6,144-byte buffer on its last, short read). deadwax filed them as they were, and the iPhone
app's sound check threw each copy away and asked again, about 40 times a song. The app's half is built on its own.
James: "Let's avoid trimming for now and just move on to the next peer with some sort of message about it so I know
what happened." / "I want to know if the next peer is as good of a match as the first." / "Actually I want it to tell
me the differences in the next peer." / "Actually if the download file is bad, then it should go ahead and move to the
next peer regardless". He chose "Stricter" for "as good a match".

- **The check** (`src/flac_check.py`, pure but `check_file`). It reuses flac_mp4's parsers (`_skip_id3v2`,
  `_read_metadata`, `_frame_header`, `_audio_ends`, `_Checksums`, `_crc16`). flac_mp4 gained one thing,
  `Truncated(Unsupported)`, raised where the metadata runs past the end, so a file cut inside its metadata reads as cut
  short. Nothing in flac_mp4 behaves differently. The walk goes frame by frame from the first frame. Each frame's
  CRC-16 must sum to zero against the next header with the next number. It stops at the frame holding STREAMINFO's
  last sample, and that frame's zeros are read as flac_mp4 reads them. A whole frame is summed by `_sums_to_zero`:
  the same CRC worked as division by the CRC-16 polynomial on Python integers, folded at powers of two. That is about
  ten times flac_mp4's byte loop, because this sums every frame of every song. A test holds it to `_crc16`. Measured (corrected in
  review - round 1 said 146 MB/s, from a 2.7 MB file): the review saw 29-48 MB/s on two 41 MB CD-length FLACs, and
  here they checked at 53-84 MB/s with the sims running beside them, ~100 MB/s on 2.8 MB hi-res ones. So a 41 MB
  song takes half a second to about 1.4 s, an album tens of seconds. It runs on a worker thread (organize_job's
  `asyncio.to_thread`, held by a test), never on the loop. The summing has a budget (`SUM_BUDGET`, 4 MB plus twice
  the file's size): a file planted with thousands of chance zeros inside one frame was quadratic (the review's
  8,000 in a 131 KB frame took over a second); past the budget it is UNCHECKED, filed as before, never refused.
- **The verdicts.** OK: the end of the file, or the start of the tags behind the music, is a zero. The tags are
  stripped from the end repeatedly (`_tag_ends`, at most `TAGS_BEHIND` = 8): ID3v1 (128 bytes, 355 with TAG+), ID3v1
  written twice, APEv2 (by its footer's size), and ID3v2 appended with its "3DI" footer (review). A first frame
  numbered other than 0 is UNCHECKED (App Design's ruling, the third review - round 2 had it DAMAGED_INSIDE: the
  reviewer's `ffcopy.flac`, frame 14 first, is ffmpeg's stream copy of a cut and plays everywhere). Otherwise, with
  no zero before it
  that a frame header follows. STALE_TAIL: the last frame checks out before the end, and what follows is no tag. A
  stale whole frame or the copy loop's fingerprint (the bytes after E repeat the 6,144 before them) gives E exactly.
  Three or more zero bytes at the end count too - but only past `_silent(info)` of them (third review): a frame of
  digital silence is each channel's CONSTANT subframe of 0, and with a CRC-16 of 0x0000 the file ends in that many
  zeros itself (eight for 16-bit stereo), which no sum tells from zeros appended, so up to that it is UNCHECKED.
  CUT_SHORT: the file ends before the stream's last sample, or inside
  its metadata. DAMAGED_INSIDE: a frame fails its CRC-16 against the next header, or no header follows a frame where
  one must. UNCHECKED (filed as before): not a FLAC, STREAMINFO invalid, more samples than it counts, far too many
  sync codes, over 1 GiB, unreadable. A refusal moves a download to another source, so damage is said only when sure.
- **Cut short or stale, when the last frame is big.** A chance CRC zero turns up once in 65,536 bytes, often inside a
  big frame. So a file cut inside its last frame often has a zero before the end that isn't one. A tail is called
  stale only with evidence: a frame header after a zero, or the copy loop's fingerprint. Without either, the file is
  cut short when it ends before the last frame could, by the bytes per sample of every frame before it. Both kinds
  refuse the copy, so a wrong kind would only change the words. Measured on 70 real files (flac and libsndfile
  encodes, 16 and 24 bit, 44.1 to 192 kHz): whole, ID3v1, APEv2, ID3v2+v1 all OK; the copy loop at 807, 3,000 and
  6,140 bytes all STALE_TAIL with the exact count; cut by 1,000 and 30,000 bytes all CUT_SHORT; a flipped byte all
  DAMAGED_INSIDE; one zero byte OK and three STALE_TAIL (three are UNCHECKED since the third review, 64 STALE_TAIL).
  248 synthetic streams, plain and with APEv2, all OK. Those
  scratch files are not in the repo. The tests use the test encoder's streams.
- **Where it runs.** `organizer.plan_organization(..., check_audio=True)` checks every FLAC of the plan's songs. That
  includes a duplicate's and one already at its target, because the album comes from one source or none. Each damaged
  song is listed in `plan["damaged"]` ({file, source, kind, why, extra}), and `plan["songs"]` is how many songs there
  were. A damaged plan is refused by `organize_job` (before `on_plan`, before anything moves) and by `execute_plan`
  itself. It is plan/execute as ever, and no byte of any file changes. The check is skipped while the filing is
  refused for its folders (read-only, overlap). `refile_refused`'s pre-plan passes `check_audio=False`, and the filing
  it hands on checks.
- **The refusal** (`poller._refuse_damaged`, review). One transaction, `store.refuse_copy`: the job `failed` with
  the reason, its `tried` entry gaining `damaged`, the notice with `moving: True`, and every file of the plan
  (`organizer.file_identity`: path, size, mtime_ns) into the store's own `refused_files` table - not the job's
  `tried` (round 1), so every job consults it. Then `_move_on` asks `retry_next_peer` to move, whatever
  AUTO_RETRY_PEER says - once: the job is no longer `failed` when the setting's own move would look (a test, the
  setting on). If it moves, the notice becomes the sentence and `moving` goes; if not, the error becomes the final
  sentence and the attempt is tidied as a cancel's is (transfers out of slskd's list, partials with
  SLSKD_INCOMPLETE_PATH). A stop between the two (the transaction written, the move not made) leaves `moving`, and
  `resume_moves` at the start of every poll makes the move (a test stops it with a CancelledError there). The
  completed files stay in slskd's folder. Grants are skipped: nothing was filed.
- **Never filed later, by any job (review).** The round-1 claim ("never filed later - not by the next source's
  download, even one whose files have the same names") was false: **slskd renames.** Read in slskd's source
  (FileService.MoveFile, and `Transfers.Download.Destination.Exists`, "rename" by default, overwrite only when set): a
  finished file whose name is taken is moved to `{stem}_{DateTime.UtcNow.Ticks}{ext}` - eighteen digits now. Round
  1's `find_local_file` matched the exact basename only, so with the refused copy's files skipped, the next source's
  renamed songs were never found and the album never filed (its test asserted one song of three filed). Now
  `organizer.SLSKD_RENAMED` (`_` and six or more digits before the extension) lets `find_local_file` take slskd's
  siblings of a name; of every candidate not refused, the one whose size is the size the peer reported wins, then the
  newest (st_mtime_ns). A name's own short digits ("Live_1999") stay other files. Companions renamed so
  (`cover_<ticks>.jpg`) are filed under their plain name, and a refused copy's companions are never filed with
  another source's album. `refused_files` is read once per filing (`plan_organization(refused=)`), so a fresh Get
  of the album, which never knew of the refusal, passes over them too. Each row is forgotten on start when its file
  is gone or changed (`forget_gone_refusals`): a changed file is a new one, and is checked. Every filing checks
  again, so **Same source again** (slskd writes the copy beside the first) is refused again when the damage is the
  sharer's. Tests: the same folder names after a restart (every song of the new source filed, the refused copy left
  byte for byte, its cover not filed, the new cover filed as cover.jpg), a fresh Get, the newest-not-refused rule.
- **The words.** `flac_check.damage_reason`: "extra data after the end of N of M songs", "N of M songs is|are cut
  short", "... damaged inside", joined by "; ". The messages are "The copy from X was damaged (R). Now coming from Y,
  as good a match: same quality, songs and edition.", "..., a weaker match: MP3 320, was FLAC 16/44.1 · match 91%,
  was 100% (format 45, was 100).", "The copy from X was damaged (R) and there is no other source.", "... and no other source would send
  it.", "..., and the sources asked next wouldn't send it." and "..., and it wasn't tried again: <already_have's
  reason>.". They are f-strings, so `ui/test/errors.sim.cjs` (which reads literals) doesn't ask JOB_ERRORS for them.
  The web app's `jobErrorWords` shows them as they are (safeWords: no plumbing in them).
- **The comparison** (`src/source_compare.py`, pure; rewritten in review). `source_facts(source, release, speed)`
  covers quality words (the app's qualityText without the "k"), songs held and missing (matching's pairing), extra
  files, edition words (`detect_edition_tags` on the whole remote path, as the candidate's are), size, deadwax's own
  score and its parts, start (the app's Starts words) and the measured speed. `compare` lists the differences in that
  order, each {what, now, was, kind, words}, and **the verdict is computed from that list alone** - one source of
  truth, so never "weaker" with nothing named (a test across cases, and a mutation). App Design's four verdicts,
  first that applies, the deciding differences first: **a weaker match** (anything `worse`: lossy for lossless, a
  lower depth or rate, songs missing, a lower score), **a different match** (nothing worse; other edition words,
  extra files, a quality or score known on one side only - "a different match: folder says Deluxe, the first said
  nothing · match 100%, was 85% (edition 100, was 25)"), **a better match** (a higher quality or score - "a better
  match: FLAC 24/96, was FLAC 16/44.1"), **as good a match** (James's "Stricter": same quality, every song, same
  edition words, a score at least as high). Size, start and speed are listed but decide nothing. Scores compare at
  the whole percent shown (`_half_up`, so 95.5 against 96 is equal); the same song missing from both is no
  difference; no quality words on either side is none (noted). The thresholds are judgement, named constants
  commented so: **`SIZE_SHARE` 10%** of the smaller, **`SPEED_FACTOR` 1.5x**, **`SIGNAL_MOVED` 5 points** of 100.
- **The score is deadwax's own (review).** The iPhone and Mac apps send no score with a Get, so round 1 compared
  nothing for their jobs. `match_score(source, release)` runs `matching.score_candidate` on the job's stored release
  (`store.next_source_inputs` gives it whole) and the source's files, with an empty response, and blends without
  the `peer` signal (`matching.blend`, factored out of score_candidate, renormalizing as it always did): availability
  isn't the folder's match, and the start is said apart. Stored files carry only name and size, so `duration_match`
  is None and drops out - the score here is titles, count, edition and format. A client's score is kept
  (`source_json`) but never compared. No release (or no files): None, "match not known for either", a `different`
  difference - an unknown score never allows "as good" or "better" (a test, and a mutation that trusts the
  client's).
- **What a job keeps now.** `source_json` holds the picked card's score, signals, free slot and queue
  (`store.job_source`); alternatives may carry `signals`, `has_free_slot`, `queue_length` (declared on the pydantic
  models, stored only when sent; the web app's Get sends them, `perPerson.cardFacts`). Only the free slot and queue
  are compared now. `move_to_peer` takes the next source's (`poller.job_source_of`). Peers asked who refused are
  marked `declined` in `tried`. A `checking` column (review): `begin_filing_check` sets the row `organizing` with
  `checking = 1` while only the check runs, `filing_began` clears it as the plan is handed on. A stop during the check
  leaves nothing moved, so `settle_interrupted_filing` passes such a row over and `check_again` files it at start -
  never INTERRUPTED_FILING, which can't be retried (a test).
- **/jobs** gives every row `quality` (the kept dict plus `words`), `total_size`, `earlier_sources` ([{username,
  directory, damaged?}], the current source and declined asks left out - a test) and `notice` when there is one:
  {text, from, to, reason, verdict?, match?, differences?, summary?, lead?, facts?, was?} - the move's comparison
  with `lead` and `facts` as next_source has them (review), `moving` only while a move is owed. A later damaged
  move replaces it, any move by hand clears it (a test). A row "try the next peer" could move (`retryable`) with a
  runner-up left also gets `next_source`: {username, directory, replaces, lead, verdict, match, differences, detail,
  summary, notes, facts, was}, read by `store.next_source_inputs` (json_extract of the one runner-up and the
  release, so neither column is decoded whole) and cached on `next_source_key` (store, job, updated_at, peer,
  index, both speeds - a test that it moves with a move). One row that can't be described is a row without it,
  never every row's (a per-row try, a test). Open rows don't get it: list_jobs still reads runners-up only for
  retryable rows (the v0.9.24 cost, and `test_store`'s "nothing reads them").
- **Web UI (review): the notice is drawn.** Requests' row (`lib/requestsView.ts noticeWords`, `RequestRow.notice`)
  carries the server's own sentence, through `safeWords`, on a row downloading, waiting or needing attention, and
  `app/JobCard.tsx` draws it as one `app-job-line is-warning` line under who it's from - on the attention card above
  the reason. None where it is the error already (no source left), none on a filed row. `next_source` is not drawn
  on the web: it is for the iPhone and Mac app.
- **The web's notice is shown as sent, and said once (2.1.67; App Design, from U2c's review of the apps).** Two
  faults the app's review found in the rule the web had first. (1) `noticeWords` put the sentence through `safeWords`,
  and `plumbing` reads a peer called FLAC_HUNTER as a setting's name, one ending in "Error" as an exception, and a
  missing song titled "Trial and Error" the same way - so the one sentence saying what happened was hidden for
  ordinary Soulseek names. `noticeText` now shows a notice of kind "damaged" as sent, hidden only where, `from` and
  `to` taken out, it names slskd (the "slskd couldn't be reached to ask the next source…" wording; the error still
  says the damage); a notice of any other kind (none today) keeps `safeWords`. `JobNotice.kind` is declared for it.
  (2) While the sources asked next wouldn't send it, the error is "The copy from X was damaged (…)." and the notice
  that sentence plus ", and the sources asked next wouldn't send it; asking the next." - not equal, so the card drew
  both. `noticeIsError`: the notice begins with the error's words (a final full stop dropped); then `row.notice` is
  null and the notice's sentence is `row.reason` (no tell, no detail), in the reason's red - equal included, which
  also stops an equal error with such a peer's name falling to "It stopped, and deadwax couldn't say why."
  Left as it is: an error with no notice beside it (cleared by a move by hand) still goes through `jobErrorWords`.
  Tests in requests.sim.cjs (the four names, the slskd wording, another kind, a finished row, equal and begins-with,
  the card drawing it once); three mutations failed it - begins-with narrowed to equal, the damaged notice held to
  safeWords, the names not taken out. The apps follow the same two rules in U2c (ios).
- **The damage is said even when the notice is hidden (2.1.68; App Design, from the second review of U2c).** 2.1.67
  hid the slskd-down notice "the error says the damage" - but the error went through `jobErrorWords`, so a peer
  called FLAC_HUNTER, refused while slskd was down, read "It stopped, and deadwax couldn't say why." until slskd
  answered. `noticeIsError` now also holds for a hidden notice of kind "damaged" that begins with the error, and
  `noticeReason` gives the row's reason: the notice's sentence where it may be shown, else the error as sent - the
  server's own damaged sentence, never through `plumbing`. A hidden notice of another kind is still no reason.
  `jobErrorWords` is untouched. Tests in requests.sim.cjs; two mutations failed it (the "damaged" clause dropped, the
  kind test dropped).
- **Fixture changed:** `tests/test_organizer.py`'s `write_minimal_flac` said 44,100 samples and held none, which now
  reads (rightly) as cut short. It says 0, "unknown", and mutagen still round-trips it. The test that holds a whole
  plan to the dict it was at 2.1.37 gains the plan's new keys, `damaged: []`, `songs` and (third review)
  `arriving: []`.
- **Tests:** `tests/test_flac_check.py` (the verdicts, the folded CRC against `_crc16`, the words; review: ID3v2
  with its 3DI footer and ID3v1 twice OK, the summing budget; third review: a first frame not 0 UNCHECKED, the
  silent last frame, a few zeros UNCHECKED and many extra, read a window at a time, a file shrinking as it's read)
  and
  `tests/test_damaged_downloads.py` (the plan; the move with AUTO_RETRY_PEER off and on, once; the next source filed
  and never the refused files; the same folder names after a restart; a fresh Get; slskd's renamed siblings; weaker;
  none left; cut short and broken named; a later move replacing the notice; a stop before the move, and one during
  the check; the check off the loop; a refusal forgotten when its file changes; /jobs' fields, the declined peer,
  server scores, a client's ignored, the cache key, one bad row; the four verdicts and the comparison's rules; third
  review: a song still being moved in, never judged and filed at the next poll; one short and settled, judged; ten
  runners-up past three that won't send it; every one declining; slskd unreachable using up nobody; the real
  client's marks).

#### The third review: two ways a good copy was refused, and it always moves on

App Design's reviewer read U2b placed on main's `speed` branch and found two ways it refused a good copy - both
fixed before anything is pushed - and two of James's rules not yet kept.

- **A song slskd is still moving in is never judged.** slskd marks a transfer "Completed, Succeeded" before it moves
  the file out of its incomplete folder (DownloadService.cs on slskd's master, as the reviewer read it:
  SynchronizedUpdate, then Files.MoveFile), and between two mounts .NET's move is a copy - the file grows in place.
  A poll during the last song's copy read it cut short (their probe: the first 60% of a clean file reads
  `cut_short`) and refused the album from a good peer. James's slskd sits behind a VPN container, so two mounts are
  likely. `organizer.check_audio_files` now takes the sizes the peer reported (`file_entry["size"]`, by source
  path): a FLAC read as damaged that is on disk at another size and was written within `ARRIVING_SECONDS` (120,
  judgement: a copy writes all the while) is ARRIVING. While any is, nothing is judged (`damaged` empty - so no
  half-copied file's identity is ever recorded as refused), `plan["arriving"]` names them, organize_job and
  execute_plan file nothing, and the poller puts the job back to `downloading` (`store.still_arriving`, from
  `organizing` only, `checking` cleared), so the next poll finds every transfer done and plans it again; "finished
  downloading" is said once (`_ARRIVING`). A sharer's damaged file has the size it reported, so a real refusal never
  waits; a size that never matches waits 120 s at most, then is judged as it is. **Judged first, not sized first**:
  waiting on every FLAC whose size differs (the review's wording) held up 73 tests across 10 files, whose
  fixtures' reported sizes were never the files' - only a song that would be refused is held, which is the only
  harm a part-copied song could do here. Not watched on a real slskd; a clock skewed across an NFS mount would
  move the 120 s.
- **A valid silent last frame is not a stale tail.** A frame of digital silence is each channel's CONSTANT subframe
  of 0 (its header byte is 0x00 too), and when its CRC-16 comes to 0x0000 - when the frame's header's does - the
  file ends in eight zero bytes (16-bit stereo), which round 2 refused as `stale_tail`. `flac_check._silent(info)` is
  the most a silent frame can end in - (channels x (8 + bits + 1) + 7) // 8 + 2, a little over channels x (1 +
  bytes per sample) + 2 for a side channel's extra bit - and a run no longer is UNCHECKED. The test's file: frame
  26, 937 samples (`SILENT_AT`), one of five headers with a CRC-16 of 0 among frame numbers to 39 and block sizes to
  4,096. Zeros appended past a silent frame's own are still extra. Cost: an appended run that short is no longer
  refused - three zero bytes after a whole file are UNCHECKED now.
- **A first frame not numbered 0 is UNCHECKED** (App Design's ruling): a song cut with ffmpeg's stream copy keeps
  its frame numbers and plays everywhere, and doubt never refuses. The docstring says so; the test is changed.
- **It always moves on** (James's rule). Round 2's `_move_on` asked RETRY_ASKS (3) runners-up and, with all three
  offline, cleared `moving` and left the job failed with the rest unasked. Now, while sources are left, the notice
  says "…, and the sources asked next wouldn't send it; asking the next." and stays `moving`, and the next poll's
  `resume_moves` asks the next three. First: **an unreachable slskd no longer marks runners-up declined** - before,
  one outage used up three per ask, for a click or AUTO_RETRY_PEER too. `slskd_endpoint.enqueue` marks its own
  failures - unreachable, or slskd answering for itself (`SLSKD_ITSELF`: 401, 403, 409, 502, 503, 504) - as an
  `EnqueueRefusal`, a str (every caller reads and shows it as before) with `slskd_down`; `_move_to_next_peer`
  records nobody for one, asks nobody else, and says `slskd_down` in its outcome (only when so - every other
  outcome dict is as it was). The notice then says "…slskd couldn't be reached to ask the next source; it asks
  again shortly." and stays `moving`. A 500 naming the peer offline is still the peer's. Assumed: which statuses
  slskd's enqueue answers for itself (409 as its search does) - not read in slskd's source this round.
- **Read a window at a time** (cost). `check_file` reads through `flac_check._Reader` - len, indexing, slicing,
  find and startswith over a 4 MB window slid along the walk (`READ_WINDOW`, `READ_BEHIND` 256 KB behind for its
  looks back), read with `os.pread`; `_zero_run` reads the end back a window at a time instead of `rstrip` on the
  whole file. A file shorter than it was when opened raises OSError: UNCHECKED. Measured on the reviewer's 41 MB
  `long.flac`: peak memory growth 4.2 MB, against 41 MB read whole; the same throughput as reading it whole (23
  and 21 MB/s, 43 and 48 MB/s on `longlib.flac`, with other work on this Mac), and every one of the reviewer's 13
  files reads the same both ways. **Not done: polling other jobs while one is checked.** The poll loop awaits each
  filing, so a 3 GB 24/192 album still holds every other job for the 40-100 s of its check. Letting it run beside
  the poll means filings as background tasks across polls - two filings into the library at once, shutdown
  cancelling them mid-check, and the dozens of tests that expect `poll_downloads_once` to have filed by the time it
  returns - a change of its own, left to follow separately.
