# The audio check: "fake" FLACs

The design is `~/Desktop/Code/deadwax-plans/fake-flac.md` (App Design session, 14 Dec 2026). James: "next I want to
add some utility. I want to add in detection and handling for "fake" FLACs. probably in with library care". His three
answers the same day: what counts is a lossy copy saved as FLAC and fake hi-res (a 24-bit file that is 16-bit padded
out, a 96/192 kHz file with nothing above CD range); it is checked by a run in Library care and at each filing, and
suspects show in Needs a look with the evidence, nothing held back or removed; a flagged album will offer Find
Another Copy, built later (F4). This file is what was built, slice by slice.

## F1 - the server (3.0.8)

### What it is, and what it can't know

A likelihood with its evidence shown, never proof - the matching's own promise ("ranked candidates with visible
reasoning, not magic"). **It never says a file is genuine: only "nothing found".** Only FLAC is judged: an MP3 is
what it says it is.

- **A lossy copy** is found by where its sound stops. A lossy encoder cuts everything above a set frequency and
  leaves the bare floor above it; a CD rip tails off gradually or runs to 22 kHz.
- **A padded 24-bit** file is exact, for the samples read: its lowest 8 bits are never used.
- **An upsampled** file has a wall at the old limit (22.05 or 24 kHz) and nothing above it, in a file of 88.2 kHz
  or more.

**What it misses, and what it gets wrong** (so nobody reads "nothing found" as a pass):

- **The best lossy files keep everything**: MP3 V0 and AAC 256 read as "nothing found" (measured, below). No cut,
  nothing to find.
- **MP3 256 and 320, and Opus, are only borderline** (a cut at 19.8 to 20.8 kHz): plenty of real masters stop
  there too, so borderline never flags an album.
- **A real master that stops early reads as lossy**: an FM broadcast (15 kHz), some early digital recordings and
  transfers from tape made with a steep filter under 19.6 kHz. That is why it is an issue to ignore, not a
  refusal.
- **A file slower than a CD's rate is never called lossy or borderline** (`LOSSY_FROM_RATE`, 44.1 kHz): a genuine
  32 kHz file's own anti-alias filter is a cliff at 14 to 15 kHz, exactly an MP3's (the review's maths.py read one
  as lossy). So a lossy copy saved at 32 kHz or 22.05 kHz is missed too. Padded still applies at any rate.
- **A song of a handful of samples** has no spectrum, and can read as padded: one 24-bit sample whose low bits
  happen to be zero "uses 3 of its 24 bits" (the review's maths.py).
- **Test signals**: a sine sweep that ends at 20 kHz read as lossy, and a square wave written at 24 bits as padded
  (it does use 16 bits or fewer). Pure tones and digital silence read as nothing found.
- **Upsampling that isn't from CD or 48 kHz** is not looked for: a 192 kHz file made from a 96 kHz one, a 48 kHz
  file made from a 44.1 kHz one (a cliff within 1.2 kHz of the file's own limit says nothing, and 22 kHz in a 48 kHz
  file is 2 kHz under its limit - above the borderline band, so nothing is said of it).
- **A padded file whose padding was dithered or level-changed afterwards** uses all 24 bits and reads as nothing.
- **A song of two sources** (a lossy intro spliced to a real body) is judged by the average of its stretches.

### Two modules, as loudness has

- **`src/audio_check.py`** - the measuring (`measure_file()`, the one function that reads a file; numpy and
  soundfile imported inside it) and the judging (pure, plain Python).
- **`src/audio_check_kept.py`** - what is kept and judged in memory, the check at filing, Library care's run. To
  `audio_check.py` what `levels.py` is to `loudness.py`.

### The measuring

`measure_file(path, stop=None) -> Measured`:

- **40 stretches of 65,536 samples** (`STRETCHES`, `STRETCH_FRAMES`: about 1.5 s each at 44.1 kHz, a minute of a
  song in all), evenly spread, none starting in the first or last 5% (`EDGE`); a song too short for two stretches is
  read whole. **Each is reached by a seek - the file is never read whole.**
- Each stretch: a **Kaiser window, beta 14** (`WINDOW_BETA`), FFT of 4096 (`FFT`), half overlapped; the channels'
  POWERS averaged (any number of channels libsndfile reads). A Hann window was tried first: its leak past a cliff
  falls slowly enough to read as more cliff over a 24-bit floor (a CD upsampled to 24/96 read as stopping at 23.0
  kHz; with Kaiser, 22.0).
- The mean power spectrum is kept as **bands of 250 Hz** (`BAND_HZ`), in hundredths of a dBFS, int16 (floor -200
  dB): 88 numbers for a CD song, 176 bytes; 384 numbers at 192 kHz. **Each band's bins are summed directly**, never
  taken as the difference of two running totals: a double carries 16 digits, so what is some 150 dB under a running
  total is rounded out of it, and a loud 24-bit file's floor was kept as -200 (nothing) where its bins give about
  -171 (review). Fixed before any row existed, so `SHAPE` is still 1.
- **The bits used**: every sample read OR'd together; the depth less the trailing zero bits.
- `stop` (a threading.Event) is looked at before each stretch and raises `Stopped`.
- **`CannotCheck`**: libsndfile can't open it (a 20- or 32-bit FLAC, a damaged file), it isn't FLAC inside, a seek
  fails, or a stretch comes back short (a file that holds less than it says). `OSError` for a file that can't be
  opened at all just now. **Its reason never holds the file's path**: soundfile's message begins "Error opening
  '/music/…/x.flac': ", and the reason is kept (`why`) and answered (`why`, `words`), so only libsndfile's own words
  are taken (`_libsndfile_says`: "libsndfile can't read it (Format not recognised)").

**libsndfile's seeking, measured** (the thing the brief said to stop on if it failed; it didn't): FLACs written by
soundfile have NO seek table, and seeking in them is still exact - ten seeks and reads in a made 4-minute file took 11
ms and each stretch equalled the same samples of a whole-file read. A FLAC that doesn't say how long it is (frames =
SF_COUNT_MAX) is read straight through for its first 40 stretches instead; libsndfile ends such a file with an
error, not an empty read, and the last part-stretch is lost.

**What it costs**, on this Mac (an M-series, SSD): 0.11 to 0.14 s a file, 15 real-encoder files in 1.9 s. On the
server (a NAS's disks, a slower CPU) it has not been timed.

### The judging

`judge(measured) -> Verdict`, `find_cliff(bands, band_hz) -> Cliff | None`. **Every threshold is a first guess**,
made on the design's one synthetic song and the tests' files - none calibrated on real music. The first run over a
real library is what calibrates them. They are named constants at the top of `audio_check.py`:

| constant | value | what |
| --- | --- | --- |
| `CLIFF_FROM_HZ`, `CLIFF_UP_TO_HZ` | 10 kHz, 25 kHz | where a cliff is looked for, from the top down |
| `CLIFF_FALL_DB` within `CLIFF_WITHIN_BANDS` | 18 dB within 3 bands (750 Hz) | the fall that makes a cliff |
| `CLIFF_OVER_DB`, `CLIFF_BELOW_BANDS` | 18 dB, 8 bands (2 kHz) | what is above stays down: its median that far under the median of the 2 kHz below |
| `CLIFF_LEAST_DB` | -110 dBFS | what is below it is sound, not rounding: a 16-bit sine's rounding error read as a cliff at 20.2 kHz without this |
| `LOSSY_UP_TO_HZ` | 19.6 kHz | a cliff at or under it is **lossy** |
| `LOSSY_FROM_RATE` | 44.1 kHz | ...in a file of at least this rate: a slower file is never lossy or borderline |
| `BORDERLINE_UP_TO_HZ` | 21 kHz | above lossy and up to it, **borderline** |
| `NEAR_NYQUIST_HZ` | 1.2 kHz | a cliff this near the file's own limit says nothing |
| `UPSAMPLED_RATE`, `UPSAMPLED_FROM_HZ`, `UPSAMPLED_TO_HZ` | 88.2 kHz; 21 to 24.5 kHz | **upsampled**: a file of that rate or more with its cliff there |
| `CD_LIMIT_HZ` | 22.6 kHz | under it the source was CD-rate, above it 48 kHz (the words) |
| `PADDED_DEPTH`, `PADDED_BITS` | 24, 16 | **padded**: a 24-bit file using 1 to 16 bits |
| `LOSSY_LIKE` | 15.25 / 17.25 / 18.25 / 19.6 kHz | "96 kbps or less", "about 128", "about 160", "about 192 kbps" in the album's words |

The cliff's frequency is the upper edge of the highest band the fall starts from, as the prototype counted it. A
song's verdict (`Verdict.kind`) is the first of lossy, padded, upsampled it has (`findings` holds all - a padded
file can be upsampled too), else borderline, else nothing; `unreadable` for a kept row that says so.

**Against real encoders** (the prototype's `make.sh` run in the scratchpad with flac, ffmpeg, lame and afconvert on
its one synthetic song - not in the repo, not in CI; the tests need no encoder). Run again after the review's fixes
(the band sums, the rate floor): no verdict moved, only the upsampled file's fall, 73.8 dB to 45.5, now that its
floor is a number:

| file | reads as | cliff |
| --- | --- | --- |
| MP3 128 kbps, MP3 V5 | lossy | 17.0 kHz |
| AAC 128 | lossy | 18.25 kHz |
| MP3 192 kbps, MP3 V2 | lossy | 19.0 kHz |
| MP3 256 kbps | borderline | 19.75 kHz |
| MP3 320 kbps | borderline | 20.25 kHz |
| Opus 128 | borderline | 20.75 kHz |
| MP3 V0, AAC 256 | **nothing found (missed)** | none |
| 16-bit padded to 24 | padded | 16 of 24 bits |
| CD upsampled to 24/96 | upsampled | 22.0 kHz |
| real 16/44.1, real 24/96, a dull real one | nothing found | none |

And 110 tone files (ten frequencies, five levels, 16- and 24-bit), two tones, a chord, beeps: all nothing found.

### The album rule

`album_verdict(verdicts) -> AlbumVerdict` (one entry a FLAC song, None for one not checked):

- **Flagged when at least half of its JUDGED songs are lossy, padded or upsampled** (`suspect * 2 >= judged`). One
  odd song among genuine ones flags nothing. **Borderline never counts.** A song not checked, one that couldn't be
  read and one that failed are not judged songs.
- **Which of the three issues a flagged album raises** (a reading: the spec has one rule and three issues): each
  finding that is itself on at least half of the judged songs; when the three together reach half and none does
  alone, the commonest (lossy, then padded, then upsampled on a tie).
- **The evidence**, a sentence an issue in the spec's words (`_evidence`): "9 of 12 songs have nothing above 16.0
  kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't." / "Every song uses only 16 of its 24 bits: a 16-bit
  file padded out." / "Every song is 96 kHz with nothing above 22.0 kHz: a CD-rate file stretched." The kHz is the
  median (lower) of the songs', the bits and rate the commonest. While the album has songs not judged it never
  speaks for them: "9 of the 10 songs checked…", "All 10 songs checked…", "The one song checked…".

### What is kept

`store.py`'s **`audio_check`** table, one row a song's audio: `audio_key` (primary key), `shape`, `state`
('measured' or 'unreadable'), `rate`, `bits`, `bits_used`, `channels`, `band_hz`, `bands` (the int16 blob), `spectra`,
`peak`, `seconds`, `why`, `checked_at`. `audio_check_all(shape)` (every row, read once into memory) and
`audio_check_put(row)`; nothing reads rows by key.

- **The key is the song's AUDIO**: `audio_check.file_key()` - `loudness.audio_key(streaminfo, None)`, `s:` and the
  SHA-256 of the 34 STREAMINFO bytes, the very key its loudness is kept under. A retag, a rename or a re-file never
  measures it again.
- **A FLAC whose MD5 is all zeros** (an encoder that skipped it; loudness keys those by Navidrome's version, which
  nothing here knows): `f:` and the SHA-256 of its STREAMINFO, its size and its modified time in nanoseconds. No
  path, so a rename or a re-file keeps it; **a retag measures it again**.
- **THE MEASUREMENT is kept, never the verdict.** The verdict is judged from the kept row each time it is loaded
  (`verdict_of`, 7 microseconds a row), so **a threshold can change without one file being read again**. `SHAPE`
  (1) is bumped only when the measuring changes - the FFT, the bands, the stretches, the fields; a row of another
  shape is not read (`audio_check_all` selects by shape) and its song counts as unchecked, so the next run measures
  it again. This departs from the spec's "bumped when the thresholds … change": it is the same end by a cheaper road.
- **What is kept of a file that can't be read**: a depth libsndfile can't open (STREAMINFO says other than 8, 16 or
  24 bits) is the audio's own, kept as `unreadable` and not tried again. **Anything else keeps nothing**
  (`audio_check_kept.NotChecked`): the key is the audio's, and a file cut short has the key of the whole file it was
  cut from - a good copy fetched later must not inherit "couldn't be read". It is tried again on the next run.
- **In memory** (`audio_check_kept.verdicts(store)`): every row read once and judged into a mapping of key ->
  Verdict that is replaced, never changed (`keep()`), so the queue reads it on every request without SQLite or a
  file; `stamp()` moves with it and is part of what the Needs-a-look count is kept by.

### The scan carries each FLAC track's key

`read_track()` gives a FLAC track `audio_key` (`library._audio_key`), '' for anything else; **`SCAN_FORMAT` 10**, so
the first scan after the upgrade reads every folder again, once. The key is made from the STREAMINFO mutagen has
already parsed (`FLAC.info.write()` gives back the 34 bytes - `tagged_streaminfo`), so **the scan opens no file it
didn't already**. `audio_key` is in `TRACK_SERVER_ONLY_FIELDS`: it never goes on the wire.
`test_the_scans_key_is_exactly_the_key_a_songs_loudness_is_kept_under` pins it equal to `loudness.audio_key(levels.
streaminfo_of(path), None)`, and `audio_check_kept.identify()` (the check's own read: `levels.streaminfo_of`,
falling back to mutagen for a file that reader won't take) to both.

**The scan's cost, measured** (a made library of 300 folders, 3,600 one-second FLACs, cold cache each time, median
of 7): 467 ms without the key, 487 ms with it - **about 6 microseconds a file, 4%** (the key alone, from an opened
file, is 2.2 microseconds). Opening each file a second time with `streaminfo_of` instead cost 558 ms, which is why
it isn't done. `attach_issues` over those 300 albums: 2.8 ms without checks, 3.2 ms with every song checked, 4.7 ms
with every album flagged.

### The queue

`metadata_health.py`: three `ISSUE_TYPES`, severity **WRONG** - the middle of the three, with Not in Navidrome and a
misnamed folder: under BLOCKING (no release, no artist tag, mixed tags), over a missing cover:

| code | label |
| --- | --- |
| `looks_lossy` | Looks Like a Lossy Copy |
| `padded_24bit` | 24-Bit in Name Only |
| `looks_upsampled` | Looks Upsampled |

**Never stored.** `attach_issues(albums, reviews, unlisted, checks)` takes the verdict mapping as it takes
`unlisted`, works out each album's `audio_check.album_of_tracks(tracks, checks)`, hands its `issues` to
`inspect_album(album, unlisted, audio)`, and lays the album's summary on it as **`album["audio_check"]`** (one of
`DECORATIONS`, so it is part of what the kept `/albums` answer is kept by: a check kept is a new answer).
Ignoring is the queue's own, per issue. `ISSUE_TYPES`' hints are generic (what the issue means); **the album's own
evidence is `album.audio_check.evidence[code]`**, for F2 to draw - until then the web app shows the label and the
generic hint (it draws it since 3.0.10: "F2 - the web app", below).

### At filing

`poller._check_later(results, store, after)`: a task, as `_measure_later` is, started once the loudness task has
ended (so the two never read the same files at once), running `audio_check_kept.check_filed(store, paths)` - each
filed FLAC not already kept is measured on `levels._quietly`'s low-priority thread, one song at a time in the whole
process (`_one_at_a_time`). **Never raises, never holds up the poller.** When the folder just filed comes out
flagged it says so once in the event log ("Portishead - Dummy (1994): 2 of 3 songs have nothing above 16.0 kHz. An
MP3 of about 128 kbps stops there; a CD rip doesn't. Needs a look will list it."). Nothing pushes the flag to a
page: Needs a look and its count show it at their next read.

### The route: `POST /deadwax/library/audio_check`

The `library` permission (in `tests/test_logins.py` ROUTES). One album folder a call: the run is driven from the
client, an album at a time, like the other bulk runs.

Body: `{album_path, again = false, kept_only = false}`. `again` measures every FLAC of the folder whatever is kept;
`kept_only` measures nothing and answers what is kept (an album's detail).

Refusals: 400 "LIBRARY_PATH is not set", 400 "no album given", 400 "that album is not inside the library" (resolved
inside LIBRARY_PATH and a folder, as `/deletion_summary` checks), 503 "deadwax is running without …" when numpy or
soundfile is missing (not for `kept_only`).

**The songs are the scan's.** The route lists the folder with `library.read_album_dir()`, the scan's own reading of
a folder, and takes the tracks that carry an audio key, in the album's track order (`_flacs_in`). So a macOS `._01 -
song.flac`, or any `.flac` mutagen can't open, is no song here as it is none in the scan, and **the route's `album`
is the scan's `audio_check` for that folder** (`test_the_runs_songs_are_the_scans_…`). A track that is a link
leading out of the library is listed, as the scan lists it, and its sound is never read: it answers what is kept
under the scan's key for it (the same audio checked elsewhere), else `failed` ("it is a link that leads out of the
library, so it isn't read").

**A client that goes away stops it.** uvicorn cancels no handler when its client disconnects, so the route runs the
work under `unless_abandoned()` (src/routes/download.py's, the one Find and the stream routes use), which looks
every half second and cancels it; `check_album`'s `finally` then sets the stop event, and the measuring thread ends
at its next stretch. What was already measured stays kept, the song being read is not kept, the songs after it are
never opened, and the answer is a 204 nobody reads (`test_a_client_that_goes_away_stops_the_measuring`). The first
commit claimed this of the `finally` alone, which only a cancellation reaches - false until the route cancelled.

The answer (its shape; the numbers are an example):

```
{"album_path": "Portishead/Dummy (1994)", "shape": 1, "measured": 2,
 "songs": [{"file": "01 - Mysterons.flac", "state": "checked", "fresh": true,
            "verdict": "lossy", "findings": ["lossy"], "borderline": false,
            "khz": 16.0, "fall_db": 61.3, "over_db": 80.2,
            "rate": 44100, "bits": 16, "bits_used": 16,
            "words": "Nothing above 16.0 kHz.", "why": null}, ...],
 "album": {"flacs": 11, "checked": 11, "unchecked": 0, "judged": 11, "unreadable": 0,
           "lossy": 9, "padded": 0, "upsampled": 0, "suspect": 9, "borderline": 1,
           "flagged": true, "issues": ["looks_lossy"],
           "evidence": {"looks_lossy": "9 of 11 songs have nothing above 16.0 kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't."}}}
```

A song's `state`: `checked` (judged; `verdict` lossy, borderline, padded, upsampled or nothing), `unreadable` (kept:
a depth deadwax can't read), `failed` (nothing kept, `verdict` null, `why` the reason, tried again next run), or,
with `kept_only`, `unchecked`. `fresh` is whether this call measured it; `measured` counts those. `words` is the
song's verdict in a sentence ("Nothing above 16.0 kHz.", "Uses only 16 of its 24 bits.", "96 kHz with nothing above
22.0 kHz.", "Cuts off at 20.2 kHz, as the best lossy files do - and plenty of real masters.", "Nothing found.",
"Couldn't be read: …", "Couldn't be checked: …", "Not checked yet.").

### The scan's answer (`GET /deadwax/library/albums`, `POST …/rescan`)

- Each album: **`audio_check`** - the same summary as the route's `album` - or `null` for an album with no FLAC.
- The answer: **`audio_check`**: `{available, missing, shape, flac_albums, unchecked_albums, unchecked_songs,
  flagged_albums, borderline_albums, unreadable_songs}`. `unchecked_albums` is F2's N ("album folders holding a FLAC
  not yet checked"); `available` false (and `missing` naming the libraries) on a server that can check nothing.
- `issue_types` gains the three codes; `queue` counts them like any other.

**`unchecked_albums` may never reach 0**, and `unchecked_songs` with it. A song stays "unchecked" in the scan's
count for as long as nothing is kept under the key the scan has for it:

- a file that **failed** (cut short, damaged) keeps nothing, by design, and fails again on every run;
- a **zero-MD5 FLAC retagged outside deadwax** keeps its old `f:` key in the scan's cache until a Rescan (a retag in
  place doesn't move the folder's date), while a run reads the file as it is now and keeps it under the new key -
  until then the route's `album` and the scan's differ for that folder;
- a `.flac` that is **a link out of the library** is keyed by the scan and never read by the route.

**For the web slice: a run walks a fixed list of albums once, and never loops until the count is zero.**

### NOT verified

- **No real music.** Every threshold was set on one synthetic song and on files made in the tests. How many genuine
  albums in James's library read as lossy or borderline is unknown, and is the first thing the first run answers.
- **No real fake.** No FLAC actually made from a stranger's MP3 and shared on Soulseek has been read.
- **The server's speed**: timed only on this Mac's SSD. Seeking 40 times in a file on a NAS's spinning disks, while
  it plays music, is untimed.
- **A real filing**: the poller's hook was run against fakes of a filing's results, never a download slskd fetched.
- **Real 20- and 32-bit FLACs**: a 32-bit one made by ffmpeg was refused by libsndfile and kept as unreadable (the
  scratchpad); a true 20-bit STREAMINFO was only ever a 16-bit file with its STREAMINFO patched. (ffmpeg's "20-bit"
  FLAC says 24 in its STREAMINFO and is read as 24-bit using 20.)
- **libsndfile in the image** (Linux, the wheel's bundled copy) seeking as this Mac's does.
- **The web app** shows the three issues only by their label and generic hint until F2; nothing was looked at in a
  browser in this slice.
- **8-bit FLACs**: read by the same code, never tried. (Six channels and mono were, by the review's maths.py:
  nothing found, and a mono lossy file read as lossy.)
- **A real disconnect**: the stop was run through the route with a fake request that says its client has gone, not
  with a browser closing a connection to uvicorn.

## F2 - the web app (3.0.10)

The web half, and nothing of the server's: `src/` has no diff but the version. Two parts - Library care's fourth run, and the
evidence in Needs a look - on both frames. The rules are pure in **`ui/src/lib/audioCheck.ts`**, pinned by
`care.sim` (the run) and `needslook.sim` (the evidence); how it is built by `app-rules.sim`.

### The run: "Check for fake FLACs · N"

- **Where, and whose.** In Library care's runs section, after the three Get runs, under the same **Narrow to**.
  `careParts` (lib/permissions.ts) gains **`audio: library`** - the route is Look after the library's, while the
  Get runs are Edit albums' - so the section draws with `parts.bulk || parts.audio`, each run by its own part, and
  the section's heading (`runsTitle`) and the page's line (`careLine`) follow the parts drawn: "Covers, CD art,
  lyrics and fake FLACs" / "Covers, CD art and lyrics" / "Fake FLACs". `LINES.library` (People's line for the
  permission) names "Check for fake FLACs".
- **The targets** (`audioTargets`): the album folders in scope whose scan entry has `audio_check.unchecked > 0`.
  Only from a REAL scan (the saved one can be behind), as the Get runs.
- **The list is walked ONCE** (`runCheck`): fixed as the button is pressed, one album a call to
  `POST /deadwax/library/audio_check`, in order, never again over what is left. **Never a loop until the count is
  zero**: a song that fails keeps nothing by design, so `unchecked` may never reach zero, and the plan's words say
  so ("A file that can't be read stays unchecked, and is tried again by the next run"). `app-rules.sim` holds that
  there is no `while` in the rule or the store.
- **Stop** lands after the album being read, in the Get runs' words ("Stop after this album · 3 of 212",
  "Stopping after 3 of 212").
- **A server that can't check.** The scan's `audio_check.available === false`: no button, and a line in the plan's
  place - "This server can't check FLAC files.", then the libraries it lacks ("deadwax is running without numpy
  and soundfile - the image has both.") only for whoever runs deadwax (`access.ts seesDetail`), "Tell whoever runs
  deadwax." for anyone else. **A 503 mid-run ends the run at once** (every album after would fail the same way):
  the album it was on is not counted, and the result ends with the server's own sentence and "Stopped at N of M."
  **deadwax not answering ends it too** (review): `AWAY_LIMIT` (3) albums in a row whose call never reached deadwax,
  timed out, or met a proxy with nothing behind it (`errorKind` offline, timeout, unreachable - `away` on the step's
  outcome) and the run ends with "deadwax stopped answering, so the check ended here." - those albums counted as
  not checked. A refusal (the folder gone since the scan) or an answer between starts the count again; the last
  albums of a run simply end it. Without it a restart at album 40 of 3000 was 2960 calls back to back and 2960 rows
  saying "Can't connect to deadwax.". When the server holds its libraries only by name (one missing), the line says
  "the image has it".
- **What an album came to** (`groupsOf`), from the route's answer: *flagged* by the server's own flag, counted
  under EACH issue it raises (so "1 is 24-bit in name only, 1 looks upsampled" can be one album); *borderline* -
  `borderline > 0 && !flagged`, the server's own rule for the library's count; *an odd song* -
  `suspect > 0 && !flagged`; *couldn't be read* - `unreadable > 0` (kept as unreadable, not tried again);
  *couldn't be checked* - the call failed, or a song's state is `failed` (nothing kept, tried again). "Checked N
  albums" counts the albums whose call answered - one with a failed song is in both counts.
- **The sentence** (`checkSummary`), kept in the module until the next run: "Checked 212 albums: 3 look lossy, 1
  is 24-bit in name only, 1 looks upsampled, 5 borderline, 2 have an odd song, 2 couldn't be read." - a part with
  none left out, **"nothing found."** when there is no part (never that the files are genuine; "nothing found in
  what could be read." when some album couldn't be checked), then "3 couldn't be checked - run it again to try them
  again.", then why it ended by itself if it did, then "Stopped at 40 of 212.". Before a run, with nothing to
  check: "Every album with FLACs has been checked…", or "No album folder holds a FLAC…" where the scan gives no
  album an `audio_check` there.
- **The lists**, under the sentence: a small heading each group with its count (Flagged, Borderline, An odd song,
  Couldn't be read, Couldn't be checked - in that order), each album a row: "Artist - Album" (` · ` its edition or
  disc label) and ONE line of evidence (`foundLine`). Flagged: the server's `album.evidence[code]` verbatim, each
  issue's. Borderline: built here from the borderline songs, in the words the server uses for one song - "3 of 11
  songs cut off at 20.2–20.6 kHz, as the best lossy files do - and plenty of real masters." (one figure when they
  agree; "of the 10 songs checked" while the album has songs not judged, as the server's `_who`). An odd song: "1
  of 12 songs: " and the first suspect song's own `words`. The other two: the first such song's `words`, or for a
  failed call lib/errorWords.ts's sentence (its own words in brackets only for whoever runs deadwax).
  **A cut-off is rounded as Python rounds it** (half to even): the cut-offs sit on 250 Hz bands, so half of them
  end in 5, and `toFixed` would say 20.3 beside a song the server's sentence calls 20.2.
- **A row opens its album in the Edit panel** (`openFolderEdit`, as a Needs a look row: the folder, `reread`, an
  `onChange`), is the open one by `aria-current` and Explorer's selection, and pressed again closes the panel. The
  panel names the folder it was ASKED for, so the page keeps both (`opened`) to go on marking a row the panel
  renamed. A rename is followed (`foundMoved`); a delete leaves the row, saying **Deleted**, `aria-disabled` once
  the panel has closed, opening nothing - Needs a look's own way, and the opener element stays for focus to go
  back to.
- **After a run that measured anything** (`measured > 0`): `announceAlbumsFiled()` once (Needs a look and its count
  read the new flags). **After a run in which any album answered** (`answered > 0`): the button is held back
  (`checkBehind`) until a read of the library begun after the run has landed - the page's one catch-up effect, one
  `library.reload(false)` for the Get runs and the check together. Any answer, not only one that measured (review):
  an album the scan in hand counts unchecked may have been kept since - a filing's own check a second after the
  page read, another tab's run - and then answers `measured: 0` with nothing left; held to `measured`, the button
  came back over that album with the same count at every press. A run that measured nothing tells nobody else.
  Known and left: a catch-up read that FAILS still clears `checkBehind` (the Get runs' own way,
  `library.reload` resolving on failure), so the button returns over the old scan - pressing it then walks those
  albums once more, measures nothing, and reads again.
- **The store** (app/useLibraryCare.ts): `check`, `checkStopping`, `checkBehind` beside the Get runs' state, its
  own `latestOnly()` ticket, `startAudioCheck` / `stopAudioCheck` / `checkCaughtUp` / `checkedAlbumMoved`;
  `forgetLibraryCare()` forgets it. It survives the page being replaced, as the Get runs do; a reload of the app
  forgets the lists (the flags themselves are the server's, and Needs a look's).
- **One function draws every run** (`runSection`, in LibraryCare.tsx, below the component): the Get runs' markup as
  it was, shared with the check - a plain function, no hook. `tests/test_app_desktop_css.py` counts the page's
  buttons and wants the result paragraph after `planWords(kind`; both still hold.

### The Edit panel from Library care - one type-only field

App's rule closed a folder's Edit request whenever the top page was not Needs a look (`editShown`), so a panel
opened from Library care closed at once. `FolderRequest` gains **`page?: 'queue' | 'care'`** (Needs a look's when
left out), which **only App reads**: `editShown` compares the top page to it, each page is told `editing` only for
its own requests, and `openCareEdit` is `openFolderEdit` with the mark. The panel does nothing with it
(`app-rules.sim` holds that EditPanel.tsx never reads `.page`). With no `queue` in the request the panel has no
"3 of 17" and no Next: after a delete it stays open saying so, as it does for the last album of a session.

### Needs a look's evidence

A row with `looks_lossy`, `padded_24bit` or `looks_upsampled` OUTSTANDING draws that album's
`audio_check.evidence[code]` as a line of the row's own (`.app-queue-evidence`, a child of the row after its
names and chips): one each, none for an issue marked fine (it draws no chip either), none on a row a session has marked (Fixed,
Marked fine, Deleted), none made up when the server sent none. It wraps - the name and the artist are cut, a
sentence is read whole - and is never a title, which a phone can't show. Every other row has the children it had:
only a row with evidence gets `has-evidence` and its cover, names and chips wrapped as one line (`.app-queue-main`).
In the Edit panel, `MetadataEditor`'s `metadata-issue` line shows `audioEvidence(album, code) ?? hint`, the hint
still its `title`. Both read `lib/audioCheck.ts` (`evidenceLines`, `audioEvidence`).

**The sentence has the row's width, under the names and chips (App Design, after the first look in a browser).**
The implementer first drew it inside the names' column; on a desktop a row with four chips left that column
151-172 px, so the sentence wrapped to three or four lines and the row stood 97-114 px tall beside neighbours of
47. Now a desktop's `has-evidence` row stacks (`flex-direction: column`): `.app-queue-main` is the row's own flex
line again (cover, text, chips - laid out by the same three declarations the row has), and each sentence is a
line under it, indented to where the name starts (the cover's width and the row's gap). On a phone
`.app-queue-main` is `display: contents`, so cover, names and chips sit in the row's grid as every other row's
do, and the sentence is in the second column under the chips. Seen at 1440 px on the made-up library: rows with
a sentence 65 px, the sentence one line, its left edge the name's (315 px both); other rows 47 px as before; the
same with the Edit panel open beside the list; at 375 px the sentence under the chips, wrapping.

### The readings, and whose they are

The coordinator's (with App Design's spec, `deadwax-plans/fake-flac.md`): the fourth run in the runs section and
its permission; the targets and the one walk; the words of the button, plan, summary and groups; the group rules;
the evidence line's place; rows opening the Edit panel. **This slice's own**, where the brief was silent:

- the `page` mark on `FolderRequest` (above) - judged wiring; the alternative was a panel that closed as it opened;
- "for whoever runs deadwax" read as `seesDetail`: the missing libraries only for them, "Tell whoever runs
  deadwax." for anyone else with the permission;
- a 503's album is not counted as done or failed (it wasn't tried in any useful sense), and the summary then says
  "Stopped at N of M";
- an album with a failed song is in "Checked N" AND in "couldn't be checked";
- a deleted album's row stays, marked, rather than vanishing; a row pressed again closes the panel. A row keeps the
  name and the group it had when checked - what the run found - through a release applied or an issue marked fine
  in the panel; rows are keyed by their place, since a rename can give two rows of a group one path;
- rounding half to even, to agree with the server's sentences;
- the borderline line's "of the N songs checked" while some songs weren't judged;
- `LINES.library` naming the check (ui/src/lib is read by the ios branch's exporters - see "NOT verified").

### Seen, once

Against a deadwax started from this tree on localhost (logins off, no Navidrome, no slskd) over a made library:
nine album folders of 30-second synthetic FLACs (noise low-passed at 16 kHz for two of three songs, at 20.5 kHz,
one song of four at 17 kHz, 16-bit samples written as 24-bit, and clean ones). In the app's browser pane, at 1280
px (the desktop frame) and at 375 px (the phone's): the run offered ("Check for fake FLACs · 5"), pressed, "Stop
after this album · 1 of 5", its sentence ("Checked 5 albums: 1 looks lossy, 1 is 24-bit in name only, 1
borderline, 1 has an odd song."), the lists with the server's evidence, the button held and then gone with "Every
album with FLACs has been checked"; a row opening the Edit panel (desktop) and the Edit sheet (phone) on its
folder, `aria-current` on it, pressed again closing it with focus back on the row; the editor's issue line showing
the evidence with the hint as its title; Needs a look's evidence line on both frames. The borderline line said
20.8 kHz for songs the server's own sentence calls 20.8 (khz 20.75).

**The desktop row's squeeze, as first built** (the sentence in the names' column, 151-172 px beside four chips):
settled by App Design - see "Needs a look's evidence" above.

### NOT verified

- **Only that one pass in a browser**, on localhost (a secure context - not a plain-http name), with the pane's
  emulated sizes: no real phone, no touch, no VoiceOver. Not seen at all: Stop pressed mid-run ("Stopping after"),
  a run narrowed by typed words, the Couldn't be read and Couldn't be checked groups, a failed call's line, the
  can't-check line (the server had its libraries), a 503 mid-run, a row followed through a rename and a row marked
  Deleted, a run left for another page and come back to, the page for someone with one permission only, logins on.
- **No real music, and no real server of James's.** The made files are noise; the run was never pressed against a
  library on a NAS.
- **A real run's length**, and what the page is like to leave for the hour a large library may take.
- **VoiceOver's reading** of the lists and of the result as it lands.
- **The ios branch**: its exporters read `ui/src/lib` by pattern. `lib/permissions.ts` (`CareParts.audio`,
  `LINES.library`) and `lib/libraryCare.ts` (`careLine`'s signature, `runsTitle`, `foldersWord` exported) changed,
  and a new `lib/audioCheck.ts` exists; `check-main.sh`'s ios preview was not run here.

## F3a - the apps (19 Dec)

The run, and what it found, in the iPhone's and the Mac's Library care: notes/ios.md "Fake FLACs in the apps' Library
care, F3a". The rules are this file's F2 ones, ported to Core (`AudioCheck.swift`, `CareRuns`) and replayed against
`lib/audioCheck.ts` by the care exporter; the apps add a wait per album (its unchecked songs × 15 s + 90 s, 2 to 15
minutes) where the web's call waits as long as the browser does. The evidence in Needs a look is F3b's (below).

## F3b - the evidence in the apps (19 Dec)

Each album's own sentence under its row in the iPhone's and the Mac's Needs a look, and in place of the issue's
general hint in both editors - this file's "Needs a look's evidence", the web's rule exactly (`mark ? [] :
evidenceLines(album, outstandingIssues(album))`, `audioEvidence(album, code) ?? hint`), replayed against
`lib/audioCheck.ts` by the care exporter. The Mac's editor keeps the general hint on the pointer where a sentence
replaced it; the phone has no such place. notes/ios.md "Fake FLACs in the apps' Needs a look, F3b".

## F4 - Find another copy

The design is `~/Desktop/Code/deadwax-plans/find-another-copy.md` (App Design session; James, 20 Dec 2026: "Build as
recommended"). An album Needs a look flags as a fake FLAC is asked of Soulseek again, the people whose copy is known
bad left out of the picking; the copy that comes is checked where slskd put it, never filed; one that passes takes the
old songs' places one for one, at the same paths, the old tags and pictures carried over. Three slices: F4a the
server, F4b the web's button, F4c the apps. F4a lands as three commits - A, the ask; B, the writer; C, the job's life
- and this section is written commit by commit.

### F4a, commit A - the ask: who a copy came from, and Find with `replaces`

Nothing replaces anything yet. What exists after A: deadwax remembers who each album's songs came from, has
somewhere to remember whose copies were refused, and a Find sent with `replaces` answers the candidates another copy
would be picked from. `/enqueue` doesn't declare `replaces`, so pydantic drops it and the held pressing refuses the
ask exactly as before ("already in your library: …") - pinned, so the commit that declares it has to change a test.

**`album_source`** (`src/store.py`): `album_id` (a `store_album` id, so it follows the album through a rename),
`username`, `directory`, `at`; the key is **the album and the peer**. Written by the filing's own step
(`poller._organize_if_enabled`, right after `index_folder` gives the id) and only when the filing placed a song
(`tracks_organized`) - a download whose every song was already there is nobody's source. A manual search's download
is recorded like any other. Why a table: "clear finished" deletes the job (`delete_jobs`), and the job was the only
record of the peer. Why a row a peer and not one an album: a download that fills another's gaps leaves an album made
of two people's files, and both are left out of the next ask. `index_merge` unions the rows in its own transaction,
beside the holders'. Nothing prunes a row whose album is gone: it is read only by an album's id, so it is dead
weight of a few bytes, and never wrong.

**`copy_refused`**: `release_mbid`, `username`, `why`, `at`; the key is the release and the peer, the newest refusal
replacing the one before. **Nothing writes it in A** (commit C does, as it refuses a copy); the methods and the
reading are here so the ask is whole. `why` is a code, and the words are made on the way out
(`replace_copy.WHY_WORDS`): `same`, `lossy`, `padded`, `upsampled`, `incomplete`, `not_flac`, `damaged`, `kept`. A
code this version doesn't know reads "Their copy was refused".

**The fallback**, for an album filed before `album_source` existed: `store.last_filed_from(release)` - the peer of
the newest job of that release whose status is `organized` and which is still in the list. Used only when the album
has no `album_source` row at all. When neither knows, the answer says so (`known: false`) in the spec's words:
"deadwax doesn't know who this copy came from, so nobody is left out." - or, when someone's copy of the release was
refused before, that only those people are.

**`src/replace_copy.py`** is new, and in A it only reads. `folder_problem(root, path, release)` is why an album
can't be asked about: not an album folder inside the library (delete's own guards and words), not all FLAC (a new
FLAC takes an old song's exact name, which an MP3's can't be), carrying no release id ("Apply a release first: …")
or another release than the one asked for. `folders_problem(paths)` refuses a release kept in more than one folder.
`left_out(sources, refused, fallback)` and `mark(candidates, people)` are pure: who is left out and why, and the
candidates with each such person's marked and sorted last. `who_is_left_out` reads the store for them. Commit B
adds the writer to this module.

**Find** (`POST /deadwax/download/find_candidates`) declares **`replaces`**: the album folder, relative to the
library. With it (`routes/download.py _replacing`):

- the asker needs **Look after the library as well as Get albums**. The route's own guard is still `request`
  (tests/test_logins.py ROUTES, unchanged); the second is checked inside with `can`, off the event loop, and
  refuses with the same 403 sentence a guard gives. An ordinary Find is unchanged.
- a server that can't check FLACs (numpy or soundfile missing) answers 503 as `auth.Explained`: "This server can't
  check FLAC files, so it can't look for another copy." for anyone, the missing libraries in `why`. The check is what
  decides whether a copy replaces the one held, so without it nothing is looked for.
- the folder's refusals (400 for no such album, 409 for the rest), then the folder is indexed (`index_folder`: its
  store id is what its sources are kept under, and a folder no scan has seen gets its row now).
- the pressing **held complete is searched for** - the one early return this skips. A download of the release
  already under way still stops the search, as for any Find.
- **FLAC only**: `rank_candidates(..., flac_only=True)` keeps folders whose every audio file is a FLAC, before the
  limit of fifty is taken, so a FLAC folder is never lost behind fifty MP3 ones. The format preference still applies
  on top; the page's quality filters are its own.
- each candidate from someone left out carries **`left_out: {reason, why, words, at}`** - `reason` is `source` or
  `refused` - and those candidates are **sorted last**, in their own order, never hidden. It is by peer, whatever
  folder of theirs: a second rip in another folder of the same person is marked too. Someone who is both is the
  source.
- the answer gains **`replaces: {path, known, words, people}`**: `words` is the unknown sentence or null; `people`
  is everyone left out, whether or not they answered this search. Store ids are never sent.

The words are the server's: "The copy you have came from here", and a refusal's with its day - "Their copy looked
lossy, 20 Dec" (the day in the server's own zone; `at` is sent too, for a page that would rather say it itself).

**Tests**: `tests/test_find_another_copy.py` (the tables, an old database gaining them, the filing through the real
poller and organizer, the pure rules, the route through the whole app) and one in `tests/test_logins.py` (the second
permission, logins on). Each rule was broken once and seen to fail.

### NOT verified (F4a, commit A)

- **Nothing ran against a real slskd or a real library**; the peers and their folders are fixtures.
- **Nothing reads the new fields yet**: no page sends `replaces` or draws `left_out` (F4b, F4c).
- **Whether marking by peer is too wide**: someone with a good second rip is sorted last with the reason shown. The
  server would take a left-out person's copy if one were sent it, and the check would refuse it if it were the same
  or as bad; the web doesn't offer it (F4b: such a card's Get is off).
- **The day's zone**: the server's, which in a container without `TZ` is UTC - a refusal late in the evening can
  read as the next day's.

### F4a, commit B - the replace itself (reached by no route yet)

`src/replace_copy.py` gains **the ninth writer to the library**: `plan_replace()` touches nothing, and
`execute_replace()` makes the plan again itself - never taking one from a caller - then replaces. `replace()` is the
async door: the execute on a thread, under the release's lock and the album's. Nothing calls any of it yet; commit C
wires it to the job. It ends in songs being deleted and there is no undo, so this is what it holds itself to.

**What a song is: `audio_id(path)`.** The audio key its loudness and its check are kept under (`s:` and the SHA-256
of its STREAMINFO, which holds the decoded audio's MD5) - so a retag or a rename never changes it. For a FLAC whose
encoder left the MD5 empty: `z:` and the same hash. The check's own key for such a file (`f:`) includes the file's
size and time, which a tag write moves, so it couldn't tell "this is the new song, tagged"; STREAMINFO alone (rate,
depth, length, frame sizes) can. A `z:` id is never counted as "the same audio".

**The album is named by its path and two snapshots** - `{old song's file name: audio_id}`:

- `old`, taken at the ask (`snapshot(folder)`), is the album as it was. That much was ruled.
- `new` is the COPY as it was when it was looked at: `plan_replace(..., new=None)` gives it (`plan["new"]`), and
  the execute requires it. **This second snapshot is this commit's own decision.** It does two things. It binds
  what replaces to what was checked: a file changed in slskd's folder between the check and the replace refuses
  ("isn't the file that was checked"). And it makes "finish" a plain rule, with no guessing once the download's
  files are gone: each song is `done` (its audio is the new id), `pending` (still the old id), or anything else -
  and anything else replaces nothing ("has changed since you asked").

**The pairing is the organizer's.** The download is found, matched to the release and checked exactly as a filing's
is (`plan_organization`: the damaged check, the refused files, slskd's folder against the library's), and the old
song each file would *duplicate* (`duplicate_of` - disc and track for a file of this release, title otherwise) is
the song it replaces. One for one: a second file claiming a song is `spare` and stays in slskd's folder. A file
that duplicates nothing is a **gap** - a song the old copy lacked - and is filed under the organizer's own name for
it, tagged from the release as a filing tags it. The plan is made against the album's own folder
(`plan_organization(..., into=)`, since the fix after commit C - see "F4a, after commit C - the album's own
folder"); until then the release had to resolve to the very folder asked about (`resolve_album_dir`), or nothing
was replaced.

**The guards, in the order they refuse**, each with whose it is (`refusal.about`), which is what commit C acts on:

| about | what | then |
| --- | --- | --- |
| `album` | not an album folder inside the library, named any other way than the library lists it, not all FLAC, a song deadwax can't read, no release id or another one (`folder_problem`, the ask's own); no snapshot of it; a song of `old` that is a link, gone, unreadable then or now, or other audio than at the ask and not the new; a song added while any is still old; a plan of another folder's (a guard only, since the fix after commit C) | the job ends with the words, nothing replaced |
| `server` | slskd's folder and the library overlap; a file isn't the one that was checked; a checked file is gone from slskd's folder; deadwax can't take files out of the download's folder; no room for the new songs beside the old | it can be tried again once put right |
| `wait` | slskd is still moving the download in | plan again later |
| `copy` | `damaged` (its songs listed in `plan["damaged"]` - the organizer's check, and a song deadwax can't read as a FLAC, `kind: unreadable`), `not_flac`, `incomplete` - with `why`, copy_refused's code | that source is refused |

A link is refused because it reads as the very same song (its snapshot is unchanged) and a rename over it would
leave the real file behind somewhere else. Room is asked of the library's own filesystem: every new song sits
beside its old one until the swap, so about twice the album for a moment.

**`passes(songs, also)`** is pure, over the plan's songs each with the check's verdict of the new song: refused
for `not_flac`, `incomplete`, `same` (half or more of the songs share an `s:` id with the old - before anything is
measured), or the finding the copy as an album is flagged for; **replace only when every song was judged and none
has a finding or is borderline**; otherwise held, saying which (`findings`, `borderline`, `unjudged`). `also` is
the gaps' verdicts: they are judged with the rest. The album's summary rides along as the evidence.

**Never neither, never both.** The execute, in order:

1. Anything an earlier, stopped run of this job staged is removed (`clear_staged`) - staged songs are always
   made afresh, so the old songs' tags are read now, not then.
2. **Stage, by copy.** Each pending song is copied into the album's folder as
   `.<16 hex of the old name's SHA-256>.deadwax-new-<job>.part`, given the old song's tags, pictures and
   permissions, checked to be the audio that was CHECKED (the plan's `new_id`), synced, and only then renamed to
   drop `.part`. The name is hidden, short whatever the song is called, and has no audio extension: the
   organizer, the scan and Navidrome read none of it as music. Gaps are staged the same way and tagged there
   from the release, as a filing tags a song. Then the folder is synced. **A failure here removes what was
   staged and leaves the album exactly as it was.**
3. **Swap, only once every song is staged whole.** Each old song is looked at once more first (`_moved_on`, see
   the review below), then one `os.replace` over its exact name. That rename is the only step that removes
   anything of the old copy. Then each gap is renamed into place (never over a name that has been taken
   meanwhile, by a file or a link), and the folder synced again. Nothing is tagged once it is in place.
4. **The download goes last.** Each of its files is removed only once the library holds that very audio under
   the name it was meant for, and then its folder as a filing's is (`cleanup_source_dirs`: never past music
   nobody filed - a spare file keeps it).

**What a stop leaves**, each rehearsed with a stop that runs no handler:

| stopped | the album | beside it | the download |
| --- | --- | --- | --- |
| while staging (none, or some) | every song old, to the byte | whole staged songs and one `.part` | whole |
| every song staged | every song old | every song staged | whole |
| between swaps | some new, the rest old - each there once | the staged songs not yet swapped | whole |
| every song new, the gap not yet placed | every song new | the gap, whole and tagged | whole |
| clearing the download | every song new | nothing | part gone |

A second run finishes from every one: it swaps what is still old, places the gap, clears what is left.

**The tags**, as ruled: every Vorbis comment of the old song as it is and in its order - hand edits, a key
twice, its own spelling - less `replaygain_*` and `r128_*`, and less its channel mask
(`WAVEFORMATEXTENSIBLE_CHANNEL_MASK` is a comment), for which the new file's own is kept; every picture block. The
new file keeps its encoder's vendor string, its seek table and cue sheet, and its STREAMINFO. Tested on the bytes:
the audio frames and STREAMINFO are the download's, the picture blocks the old song's, each comment the old
song's bytes. Not carried either, since the review: the old song's `ENCODER` comment, which says what made the
OLD file - the new file's own is kept, as its mask is. (`ENCODERSETTINGS` and the like are carried: only
`ENCODER` was ruled.)

**The lock.** `routes/library.py`'s `_APPLY_LOCKS`/`_apply_lock` moved to `src/store_index.py` as
`album_lock(path)` (`_ALBUM_LOCKS`), beside `release_lock`: the same lock an apply and a cover take, now reachable
by a writer no route owns. The older notes that say `_apply_lock` mean this. `replace()` takes the release's
lock, then the album's, then (since the second review, below) `songs_lock`; its caller must hold none (asyncio's
locks don't re-enter).

**Tests**: `tests/test_replace_copy.py`, on real small FLACs (the suite's own encoder), the real organizer and
mutagen. Every rule above was broken once (64 breaks) and a test failed for each.

### F4a, commit B's review - what an independent read found, and what changed

Eleven findings, reproduced on real FLACs, and one ruling; all taken, each with a test that fails without it.

**H1 - nothing is overwritten unseen.** The plan read each old song, and then came the damaged check and all
the staging before anything was renamed over it. In that time a tag edit saved was lost under the swap, a song
given other audio was overwritten, a deleted song came back as the new one (`os.replace` needs no target).
Now each old song is looked at in the moment before its own swap (`_moved_on`): no link, still a file, its
audio still the `old` snapshot's, and **the very file whose tags were read** - its inode, size and mtime_ns,
noted by `_stage` just BEFORE `carry_tags` read it, so an edit that lands during or straight after the read is
seen too. Anything else stops the run there with words ("stopped after 1 of 3 songs: 02 - Glass.flac was
changed while the new songs were being put beside it..."): what was swapped stays, what was staged is cleared,
and a finish plans again - reading the tags as they are now, or refusing an album that is no longer the one
asked about. And **the hand tag edit's apply and the delete are locked against a replace** (`routes/library.py`),
so deadwax's own writers can't land in that window at all: an editor that loaded a song before a swap and saved
after would have written the old file's header over the new one's audio. (By `album_lock` for one commit, which
made them wait behind an Apply; by `songs_lock` since - the second review, below.)

**M1 - the song staged is the song checked.** `_stage` compared the staged file with the download's file as it
was at that moment; it now compares with the plan's `new_id`, so a file slskd (or anyone) rewrites between the
execute's plan and the copy is never staged.

**M2 - one album, one spelling of its path.** The album's lock is kept under the path string, and
`A/../A/B`, `A//B/`, `./A/B`, a path through a linked artist folder and - on a disk that folds case - `a/b` all
opened the album under a lock of their own. `listed_path(root, replaces)` is the one spelling: relative to the
library, resolved, each part as its folder's listing has it. `folder_problem` refuses any other (so the ASK
refuses it too, in words, before a download is spent on it), and `replace()` refuses it before it takes a lock.
An album the library reaches only through a linked folder can't be replaced until it is asked about by its
real path.

**M3 - the locks outlast a cancelled caller.** A thread can't be stopped: cancelling `replace()` only stopped
the waiting, and let go of both locks while the thread wrote on. The thread's task is shielded and awaited to
its end however often the caller is cancelled (`_to_its_end`); then the locks are released, the scan is told,
and the cancellation is raised.

**M4 - a refusal leaves nothing staged.** After a stop, a run that REFUSED (the album changed, the download
gone) left whole staged songs hidden in the folder for good. Any refusal once the plan has found the folder to
be the album's (`album_dir`) clears this job's staged names; a refusal before that touches nothing in a folder
that isn't known to be the album's. So does a stop at the look before a swap, and a swap that fails.

**M5 - a gap is tagged before it is placed.** It was renamed into place, tagged there unsynced, and its source
removed. Now its `.part` is tagged from the release inside `_stage` (as a song's is given the old tags), synced,
then renamed whole; nothing is tagged where it lies. `write_tags` forgives a file it can't tag - a filing would
rather file it untagged - so `_stage` asks afterwards (`tagged_as`) and a gap that couldn't be tagged is not
placed (it failed the whole staging for one commit; it is left as `spare` since - N2, below). A gap found
already in place on a finish is left as it is when its tags are the release's
(`tagged_as`: the release id in its tags, where an album's identity lives - **decided here**: a title someone
has since edited by hand is still the release's song, and is not written over), else staged again from its
source and renamed over itself, after the same look as a song's.

**L1 - a link under a gap's name is never the gap.** Read through, it was the very audio, so it was "placed",
tagged through the link and its source removed. It is now nobody's place (`spare`: the source stays); a link
put there while the run was busy is not clobbered either, even one to nowhere, and never counts as the library
holding the song.

**L2 - no id is never the same audio.** A song deadwax finds no STREAMINFO in (a large ID3 block in front of
the stream: `levels.HEAD_READ`) had the id `None`, and `None == None` passed for "still the old song". An album
with such a song is refused at the ask and at the plan (`folder_problem`), a snapshot holding a `None` plans
nothing, and neither `_stage` nor `_moved_on` takes one. A NEW song that can't be read is the copy's `damaged`
(listed with `kind: unreadable`), not a song it lacks; once checked, it is "not the file that was checked".

**L3 - a staged name is short.** `.<old name>.deadwax-new-<job>.part` was no name at all for a 245-byte song
name. It is 16 hex of the name's SHA-256 now; `clear_staged` matches exactly that shape for its job, so a
hidden file of anyone else's that merely ends the same way is left.

**L4 - a cover is nobody's song.** A download that pairs with no song of the album makes the organizer plan its
cover and logs too (it does so only then); the cover was taken for a gap and the copy refused as `not_flac`. A
companion is skipped: such a copy is `incomplete`.

**L5 - no snapshot, no replace.** An empty `old` made every song of the copy a "gap" to file beside the old ones.

**Not handled, by ruling:** a cover or a log left in slskd's folder when a stop comes while the download is
being cleared and every song of it is already gone - the finish has nothing that names that folder any more.
It is left for whoever tidies slskd's folder.

**Tests**: 37 more in `tests/test_replace_copy.py` (106), one each in `tests/test_track_tags.py` and
`tests/test_delete.py` for the two routes' lock. Each fix was broken once (47 breaks) and a test failed for
each; commit B's own 64 breaks were run again against the changed code.

### F4a, commit B's second review - a short lock for the songs, and three smaller things

The reviewer ran its probes again on the fix commit: all eleven fixed, nothing above Low left. Five things came
of it, the first of them a fault the fix itself had made.

**1. `songs_lock`: a tag edit and a delete must not wait behind an Apply.** H1 had put the hand tag edit's
apply and the delete behind `album_lock`. **An Apply holds `album_lock` for all of itself, its wait for
Navidrome's scan included** - `retag_apply` takes it around `_retag_apply`, and `_pause_before_rename` is inside:
up to `SCAN_WAIT_CAP_SECONDS` (90 s) with Navidrome, or the fixed `RETAG_RENAME_WAIT` (20 s by default, 300 at
most) without. So a tag edit or a delete made straight after an Apply hung for that long without a word - a
change to two existing flows that nobody had asked for. Now:

- `songs_lock(path)` (`src/store_index.py`, beside `album_lock`, same key: the album's path) is a SHORT lock,
  held only while an album's song files are being written or removed. Counted, as `release_lock` is: it goes
  the moment nobody holds or waits for it.
- `tags_apply` and `delete` take **`songs_lock` only**. Against an Apply they are exactly as they were before
  the first fix commit.
- `replace()` takes the release's lock, `album_lock`, then `songs_lock`, in that order - and **marks the album
  as being replaced** (`store_index.replacing`, the set `_REPLACING`) from just BEFORE it waits for `songs_lock`
  until its thread has ended (a `finally`, so a cancelled caller clears it only once `_to_its_end` has returned).
- `tags_apply` and `delete` ask first (`being_replaced`) and answer **409 at once**: "This album's songs are
  being replaced just now. Try again in a minute." The ask and the taking of the lock have nothing awaited
  between them, and the mark is set before the replace starts to wait, so whatever is in the queue ahead of a
  replace was there before it and whatever comes after is told: nothing ever queues behind a replace, which
  copies a whole album before it swaps a song. The mark is not set while a replace merely waits behind an Apply.

**2. The artist re-file** (`artist_refile_apply`) holds `songs_lock` for every album it plans to move, taken in
sorted order, around its execute - and is refused whole with the same 409 if any of them is being replaced,
asked as each lock is taken (an earlier one may have been waited for), letting go of what it had taken. A
replace part way through an album would otherwise have seen its folder go, and what it staged go with it.

**3. N1 - the inode's own time.** `_identity` is the inode, size, `st_mtime_ns` and now `st_ctime_ns`: an edit
of the same length whose mtime was put back (`os.utime`) got past the first three with the same audio, and was
lost under the swap. Nothing sets ctime back. (It also moves on a chmod or a chown of the old song, either of
which now stops the run at the look; a finish plans again.)

**4. N2 - a gap that can't be tagged is left, not fatal.** A gap's staged copy has no `.flac` in its name, and
**mutagen types a file by its name and first bytes**: a FLAC with an ID3v2 block in front of its stream is
taken for an MP3 it then can't sync to (`HeaderNotFoundError`), so `write_tags` could not tag it and the whole
staging failed. Such a gap is now nobody's place (`Untaggable`): its `.part` removed, the gap moved from the
plan's `gaps` to `spare`, its file left in slskd's folder (which then stays), and the songs replaced all the
same. `_stage` tags only what mutagen types as FLAC and still asks afterwards (`tagged_as`), which now opens the
file as the FLAC it is whatever it is called. **A SONG's staged copy has no such trouble**, checked and tested:
`carry_tags` opens both files with `mutagen.flac.FLAC` explicitly, which reads past an ID3v2 block, keeps it on
save and leaves the audio's id as it was. (Tagging a gap the same way, explicitly as FLAC, would place it rather
than leave it - but `organizer.write_tags` goes by mutagen's typing, and a second copy of its rules here would
drift. Left as ruled.)

**5. N4 - the staged copy is looked at too.** Before each swap `_not_the_song(staged, new_id)`: the staged
file is no link and still the audio that was checked. It was when it was staged, and has waited since under a
name anyone could write to. A song's, a gap's and a gap made again's alike; a wrong one stops the run as the
look at the old song does.

**Tests**: `tests/test_replace_copy.py` (114), three each in `tests/test_track_tags.py` and
`tests/test_delete.py` (the lock held, never behind an Apply, the 409 at once), four in
`tests/test_artist_refile.py`. Each change was broken once (33 breaks) and a test failed for each; the lock-order
test fails rather than hangs when the order is wrong.

### NOT verified (F4a, commit B)

- **No real music, no real slskd, no NAS.** The files are a few kilobytes on one local disk: a copy across two
  mounts, a slow disk, or a library on SMB or NFS (where a rename's atomicity and a folder's sync are the
  filesystem's word) were not tried. A power cut was not: a stop here is the process ending between steps.
- **Navidrome keeping a song's id** when the file under the same path and tags changes - the reason the names are
  kept - is expected, not seen.
- **mutagen's rewrite of a real, large FLAC** (padding, an ID3 header in front, a 20 MB picture) beyond the test
  files; the staged song is checked to be the same audio by STREAMINFO, not decoded again.
- **Ownership**: a staged song is created by deadwax's user with the old song's permission bits; its owner and
  group are whatever a new file there gets.
- **Not handled**: after a stop while the download was being cleared, if every one of its songs was already
  removed, the folder's leftovers (a cover, a log) are not cleared by the finish - nothing names that folder any
  more. A release kept in two folders never gets this far (refused at the ask).
- **(review) The look before a swap is a look, not a lock**: between `_moved_on` and the rename is a moment in
  which a writer that is not deadwax's (a tagger run on the NAS) could still save the old
  song. deadwax's own writers of songs are behind `album_lock` or `songs_lock`. Whether a filesystem with coarse
  times (FAT, some network mounts) moves a file's mtime on a same-size save within one tick was not tried: the
  look also compares the size, the inode, the inode's own time (which such a filesystem may not keep) and the
  audio.
- **(review) Behind neither `album_lock` nor `songs_lock`**: lyrics and CD art (they write beside the songs, not
  the songs), and a filing of another download into the same folder (the release's lock is its). An Apply holds
  `album_lock` and not `songs_lock`, so a hand tag edit can still land in the middle of an Apply, as it always
  could. The artist re-file holds `songs_lock` since the second review.
- **(second review) The routes key both locks and the mark on the path as the request spells it**, as the Apply
  and the covers always have; a replace keys them on the one listed spelling (`listed_path`). The app sends the
  scan's own path, which is that spelling - a request that spelled an album's path another way would be locked
  and asked under another key. Not changed here.
- **(second review) The 409's words are shown raw** by the pages that manage the library (the editors, Library
  care), as their other refusals are; nothing in the web app or the apps was changed or looked at for it.
- **(review) A path the disk folds case for** is refused by the listing on this Mac (APFS); on the server's
  filesystem such a path simply isn't a folder. The test passes either way and proves the rule only where case
  folds.

### F4a, commit C - the replace joined to a download

A and B were reached by nothing: Find could look for another copy, and `replace_copy.replace` could put one in
place, but no download ever met either. C is the job between them. Nothing in `ui/` or the apps changed: F4b and F4c
build on what `/jobs` says here.

**The job.** A download fetched to replace a copy is an ordinary job with one more column, `replaces_json`
(`JOB_COLUMNS`, so a database from before gains it): `path` (the album, as the library lists it), `old`
(`replace_copy.snapshot` of the folder at the ask), `left_out` (`{peer: reason}` - who was left out of that ask's
picking), `tries` (copies refused in this ask); once checked, `new` (the copy's snapshot), `files` (its files in
slskd's folder as `file_identity` records them), `evidence` and `why`; and `state`, what it waits for or ended as.
There is **no new status**: a replace job goes `queued` / `downloading` like any, `organizing` while it is checked
(`checking` 1) or replaced (`checking` 0), and then `organized` (replaced), `failed` (a copy refused, as a damaged
download is) or `complete` with words in `error` and a `state` (it waits, or ended without replacing).

**`/enqueue` with `replaces`** (declared on `EnqueueRequest`) needs Look after the library beside Get albums, is
refused exactly as a Find for another copy is (`_replacing`, now with `exact`), and also: the path must be the
listed spelling (400, `replace_copy.OTHER_PATH`), and the server must be one that files (503 `auth.Explained`,
`CANT_REPLACE`, the two settings named for whoever runs deadwax). Under the release's lock it never joins a
download (logins on), `already_have(..., replacing=True)` waives **only** the held copy - a download of the release
already under way still refuses - the folders are looked at once more (`folders_problem`), and the snapshot is taken
before slskd is asked. Runners-up that aren't all FLAC (`replace_copy.all_flac`) are dropped; the pick itself is
not refused there - the check refuses it.

**Nobody joins a replace, and nothing offers one.** `store.in_flight_job` skips a job with `replaces` unless asked
with `replacing`: `in_flight` (so the join at `/enqueue`, `/store_state`, an ordinary Find) never sees it, the join
route answers 409 `NOT_JOINED`, and `already_have` always asks with `replacing=True` - so while a replace is under
way every other download of that release, ordinary or not, is refused as "already downloading from X". Both retries
pass `replacing=bool(job["replaces"])`, and need Look after the library for such a job (`_may_replace`).

**The poller: checked, never filed** (`poller._check_replacement`, from `_organize_if_enabled`). The plan first,
with `new=None` (`plan_replace` only looks):

| the plan says | what happens |
| --- | --- |
| `wait` | `still_arriving`, polled again, as a filing is |
| the copy's (`damaged`, `not_flac`, `incomplete`) | refused |
| the album's (it changed since the ask, it is being replaced, it is gone) | the job ends: `complete`, state `ended`, "Nothing was replaced: " and the plan's words |
| the server's (no room, a folder it can't write) or any exception | the job pauses: `complete`, state `paused`, "This copy is downloaded, but it couldn't be put in place yet: " and the words |

Then `passes(songs)` without verdicts - half the songs being the very audio held refuses it as `same` **before
anything is measured** - else each song and each gap is checked where it lies (`audio_check_kept.check_file`: kept
by its audio key, as any check is; one that can't be checked is a song nobody judged) and `passes` decides:

- **replace** -> `_replace_now`: state `replace` and `organizing` (checking 0) are written BEFORE a song moves, then
  `replace_copy.replace` with no lock held; afterwards `index_folder`, the levels and the check of the songs where
  they are now (`_measure_later` / `_check_later` take `paths`), and `store.replaced` in one transaction: the
  album's `album_source` rows become the new peer's alone, each old source (the ask's `left_out` people whose
  reason is `source`) goes to `copy_refused` as `replaced` ("You replaced their copy"), the job `organized` with
  the sentence in `replaces.said`. No review enrolment, no `grant_job`: the album, its store id and its holders are
  what they were.
- **refused** -> `_refuse_replacement`: ONE transaction (`store.refuse_copy`, which gained `copy_refused`,
  `replaces` and `status`): the job `failed` with the words, the source's `tried` entry marked `refused: <code>`
  (and `damaged: <reason>` for a damaged one, so every app draws it as it draws a damaged download), the peer's
  `copy_refused` row, every file of the copy in `refused_files`, and the notice (`kind` `refused`, or `damaged`),
  `moving` unless it was the third. Then `_move_on`, which now builds on the notice's own `said` and `kind`.
- **held** -> `complete`, state `held`, `why` (`findings`, `borderline`, `unjudged`), the evidence
  (`AlbumVerdict.summary()`), both snapshots and the files kept, and "This copy is waiting for you: ...".

**Three an ask** (`replace_copy.TRIES`). `tries` counts copies refused - by the check, as damaged, or passed on -
never a peer who declined or a transfer that failed (those never reach the check). The third refusal isn't
`moving`: the job stays `failed` with "... Three copies were tried and none could replace yours. Your album is
unchanged." and its transfers are tidied (`_tidy_refused`). `untried_alternatives` skips the `left_out` people
whatever the client sent.

**"Left where slskd put them"** means exactly this: a refused or passed-on copy's files are not deleted, moved or
renamed by deadwax. They stay in slskd's download folder under the folder slskd made; their identities (path, size,
mtime) are in `refused_files`, so no later filing takes them for its own and the next source's files are found
beside them; the transfers leave slskd's list when the job stops (`tidy_cancelled_transfers`), and partials go only
with `SLSKD_INCOMPLETE_PATH` set, as for a cancelled download. Clearing them is the listener's, in slskd - as it is
for a damaged download today. `forget_gone_refusals` forgets the rows, at a start, once the files are
gone.

**The answers: `POST /deadwax/download/jobs/{job_id}/replacement`** (`require("library")`; body `{answer}`, one of
`replace`, `another`, `keep`, `finish`; ROUTES has it). Whoever asked for the download, or Everyone's downloads
(`_job_for`, 404 otherwise). 409 `NOT_REPLACING` for an ordinary download, 409 `NOT_OPEN` for an answer not in
`replace_copy.answers(job, sources_left)` now, 503 `Explained` for `replace`/`finish` on a server that files
nothing. Under the release's lock it only RECORDS (`poller.answer_replacement`); the poller's next pass acts
(`resume_replacements`, after `resume_moves` in every poll), so a request never waits on an album being copied and
one thing at a time writes to an album:

| answer | open when | what it records |
| --- | --- | --- |
| `replace` | `held`, `paused` | `organizing`, state `replace` (or `check`, checking 1, for a copy never checked - a pause before the check) |
| `another` | `held`, `paused`, `failed`, `cancelled` - and only while a never-tried source is left; also needs Get albums | a copy in hand is given up as `keep` would (`copy_refused` `kept`, its files in `refused_files`), `tries` 0, a `moving` notice: `resume_moves` asks the next source |
| `keep` | `held`, `paused` | `complete`, state `kept`, "You kept the copy you have.", the peer in `copy_refused` as `kept`, the files in `refused_files`, the transfers tidied |
| `finish` | `stopped` | as `replace`: the plan is made again, song by song |

**A stop.** `organizing` with `checking` 1 is a check: `check_again` checks it again at start (nothing had moved).
`organizing` with `checking` 0 is a replace begun: `settle_interrupted_filing` makes it `complete`, state
`stopped`, with `STOPPED_REPLACING` - never run again unattended; "finish" is its only answer. A replace that
fails part way (`results["failed"]`, or an exception) is `stopped` the same way with "The replace didn't finish:
..." and B's own count. An answer recorded and then a stop before the poller's pass is settled by the same two
rules (state `replace` -> stopped; state `check` -> checked again). A server that stopped filing while the copy came
(a path unset in the settings) pauses the job with "this server isn't adding downloads to the library just now".

**"Clear finished" never takes a replace that waits** (`store.REPLACE_WAITS`: state `held`, `paused`, `stopped`,
`check`, `replace`) - in `delete_jobs` and `_finished_in_view` - because the row is the only way to answer it. Kept,
ended, replaced and failed ones clear like any.

**What `GET /download/jobs` gains** (as first built; `words` and `detail` are as the review below left them - its
"`replaces`, exactly" is the one to build on). Every row is as it was (`status`, `outcome`, `error`, `notice`, ... -
`outcome` is still `filed` for `organized`, `failed` for `failed`, null otherwise). Two additions:

- a row whose job replaces a copy has **`replaces`**: `{path, state, why, evidence, words, answers, sources_left}`
  (`replace_copy.row`) -
  `state`: `coming`, `checking`, `replacing`, `replaced`, `held`, `paused`, `stopped`, `kept`, `ended`, `moving`
  (a copy refused, the next source being asked), `failed`, `cancelled` (`row_state`, read from the status first, so
  a stored state never outlives the status it was written with);
  `why`: for `held`, `findings` / `borderline` / `unjudged`, else null;
  `evidence`: for `held`, the checked copy's `AlbumVerdict.summary()` (`flacs`, `judged`, `suspect`, `borderline`,
  `flagged`, `issues`, `evidence`, ...), else null;
  `words`: the row's sentence (since the review: always the replace's own, a listener's - never the job's `error`);
  `answers`: which of `replace`, `another`, `keep`, `finish` the route takes now;
  `sources_left`: runners-up never tried and not left out.
  The two snapshots and the files never leave the server (`list_jobs` reads `replaces_json` through
  `json_remove`).
- each `earlier_sources` entry of any row may carry **`refused`**: `copy_refused`'s code for a copy refused as a
  replacement (`same`, `lossy`, `padded`, `upsampled`, `incomplete`, `not_flac`, `damaged`, `kept`); a damaged one
  also keeps `damaged`, as before.

A refused copy's `notice` is the damaged downloads' shape with `kind: "refused"` (or `damaged`) and `said`, its
first sentence.

**The words** are named constants in `replace_copy.py` (`COPY_WORDS`, `HELD_WHY`, `THREE_TRIED`, `WAITING`,
`KEPT_WORDS`, `PASSED_ON`, `DIDNT_ARRIVE`, `NOTHING_REPLACED`, `NOT_YET`, `NOT_FINISHED`, `NOT_FILING`,
`STOPPED_REPLACING`, `REPLACED_WORDS`, `ADDED_WORDS`) and `routes/download.py` (`CANT_REPLACE`, `NOT_JOINED`,
`NOT_REPLACING`, `NOT_OPEN`); none is a literal in an `update_status` call, so `ui/test/errors.sim.cjs` reads the
same sentences it did. In the job's `error`, `NOT_YET` and `NOT_FINISHED` are followed by a colon and the plan's or
the exception's own words, which can name a path or an exception: the web shows a job's error through `safeWords`,
which hides such words from a listener. `replaces.words` never carries them (the review, L2).

### NOT verified (F4a, commit C)

- **Nothing here has met a real slskd or real Soulseek.** Every test's slskd is the damaged downloads' fake; the
  check's verdicts are given by audio (one test uses the real `check_file` over kept rows, none measures real
  music). Where slskd really leaves a second source's folder beside a refused one, and how long a 24-bit album's
  check takes inside a poll (the poller waits on it, as it waits on a filing), were not seen.
- **No client draws any of it.** `replaces` on `/jobs`, the notice's `kind: "refused"` and `said`, and
  `earlier_sources`' `refused` are read by nothing yet; the web shows a notice of a kind it doesn't know through
  `safeWords`, the apps were not looked at. The sims that read these files were run and are green with no `ui/`
  change; that proves the old sentences are where they were, not that the new ones read well on a row.
- **A second ask while one waits**: a new `/enqueue` with `replaces` is not refused while an earlier replace of the
  same album is `held` or `stopped` (those are `complete`, not in flight). Whichever replaces first wins; the other
  ends with "has changed since you asked". A `stopped` one left unfinished while another copy replaces the album
  was not tried.
- **`/retry` of a replace job doesn't start a new three** (only `another` does) - and since the review (L3) asks
  nobody once three were refused. `/retry_same` is not refused there: it fetches the refused copy again, which is
  checked and refused again.
- **`docs/` says nothing of any of this** (not this commit's): the 409s, the 503 and the new job states are not in
  troubleshooting.md.
- **A listener who never answers**: a held copy waits for ever, its files in slskd's folder and its row out of
  Clear finished's reach. Nothing times it out.

### F4a, commit C's review - what an independent read found, and what changed

The same reviewer, driving the real poller, store and routes against the fake slskd. Nothing above Medium; all
taken, each with a test that fails without it.

**M1 - a cancel that landed during a poll pass was overwritten, and the album replaced anyway.** A pass reads its
open jobs once (`store.open_jobs`), then goes through them; `complete` was written unguarded and the job checked.
The shape is older than F4 - an ordinary download cancelled in that instant was filed the same way - but a check
and a replace now run inside the loop, so "that instant" became minutes, and the outcome songs deleted after a
cancel. `store.settle_open(job_id, status, error, username)` writes the poller's own verdicts - `complete`,
`failed`, `downloading` - only while the row is still `queued` or `downloading` **and still coming from the source
this pass saw**, in the statement itself; when it wasn't written, nothing is checked, replaced or filed
(`complete`), nothing is retried by `AUTO_RETRY_PEER` (`failed`). **This holds for every job, not only a replace:
an ordinary download cancelled between the pass's read and its own turn is no longer filed, and one that failed in
that moment is no longer marked failed over the cancel and started again by itself.** The same-source half covers a
download cancelled and sent to its next source inside the window: what slskd said of the first source's transfers
finishes nothing. (The ruling named `complete`; `failed` and `downloading` were the same unguarded write in the same
loop, and were given the same guard.)

**M2 - "finish" that met a server refusal turned a part-replaced album into `paused`**, offering replace, another
and keep under "nothing was replaced"; "keep" then said "You kept the copy you have" of an album one song new and
two old. `replace_copy.settled(refusal, new, songs, begun)` (pure) now decides what a refusal that isn't the copy's
makes of the job: the album's ends it; the server's pauses it - **unless the album already holds new songs
(`replace_copy.songs_new`, read from the folder's own audio, not from a plan) or the replace had begun** (`begun`,
kept on the job from the first time it is `stopped`), when it stays `stopped`, "finish" its only answer, and its
words count the new songs. A job stopped with nothing yet new also stays `stopped` (the ruling's "it came from
`stopped`"): "0 of this album's 3 songs are the new copy's ...".

**L1** - an album refusal on a finish said "Nothing was replaced" with songs already new. With any new, both the
sentence and the job's error count them ("1 of this album's 3 songs is the new copy's and the rest are as they
were") and the plan's ", so nothing was replaced" is taken out of its words.

**L2 - paths and exception text reached a listener's row.** `replaces.words` was the job's `error`, and a paused
job's error ends in the plan's or an exception's own words (shown: an absolute download path and a folder's mode).
Now: every state the replace writes keeps **`said`** on the job - a sentence made only of this module's constants,
counts, the audio check's evidence and a peer's name - and **`detail`**, the plan's or exception's own words.
`/jobs` sends `said` as `replaces.words`, and `detail` **only to an admin** (`users.is_admin` - with logins off the
one user is the admin; holding every permission is not being one). The job's `error` column keeps the full text as
before. The server's refusals carry a `why` for the sentence (`plan_replace`: `overlap`, `moved`, `locked`,
`room`; the poller's `filing`; None for a failure nobody expected) - `replace_copy.CANT`:

| why | the listener's sentence, after "This copy is downloaded, but it couldn't be put in place yet." |
| --- | --- |
| `locked` | deadwax can't move files out of the download folder. |
| `overlap` | The download folder and the library overlap. |
| `room` | There isn't enough room beside the album for the new songs. |
| `moved` | The copy's files aren't where they were when it was checked. |
| `filing` | This server isn't adding downloads to the library just now. |
| none | Something went wrong that deadwax didn't expect. |

A copy refused as not whole says so in counts ("it lacks 1 of the album's 3 songs") - the plan's own words name a
file. `words` is also no longer the job's error for a job that failed as any download does (slskd's words): it is
null there, and the row's `error` and `notice` say it as on every row.

**L3** - `/retry` after the three asked a fourth source a click. `retry_next_peer` refuses a replace job whose
`tries` has reached `TRIES` with `replace_copy.AT_THREE`; "another" is the door (it sets `tries` to 0 first).

**L4** - a stop mid-replace left whole staged songs in the album folder until somebody answered "finish".
`settle_interrupted_filing` now clears them (`poller._clear_staged` -> `replace_copy.clear_staged`): only this
job's staged names, only in the folder the job names, and only when `listed_path` still gives that very path.
"finish" stages them again.

**L5** - "another" or "keep" on a copy paused before its files were noted (an exception before the plan, a server
that wasn't filing) wrote nothing to `refused_files`. `answer_replacement` notes them then (`_files_of`).

**Ruled, and left as they are:** a second ask while one waits stays allowed (whichever replaces first wins; the
other ends "has changed since you asked" and clears its staged songs); a held copy waits for ever.

**A known limit: the check runs inside the poll loop**, as a filing does. For as long as one copy is being checked
(each song read and measured) or replaced, the pass is on that job: no other download is marked finished or
failed, nothing auto-retries, and no answer is acted on. M1 is what makes that safe, not what makes it short. The
later fix is the check as a task of its own, as the levels and the after-filing check already are.

**`replaces`, exactly** (`GET /deadwax/download/jobs`, on a row whose job replaces a copy; `replace_copy.row`):

| key | what |
| --- | --- |
| `path` | the album, relative to the library, as it is listed |
| `state` | `coming`, `checking`, `replacing`, `replaced`, `held`, `paused`, `stopped`, `kept`, `ended`, `moving`, `failed`, `cancelled` |
| `why` | `held` only: `findings`, `borderline` or `unjudged`; else null |
| `evidence` | `held` only: the checked copy's `AlbumVerdict.summary()`; else null |
| `words` | the replace's own sentence, a listener's: for `held`, `paused`, `stopped`, `kept`, `ended`, `replaced`; for `failed` and `moving` while the job is still at the source whose copy was refused (`notice.from` is the job's peer); else null - the row's `error` and `notice` speak, as on any download |
| `detail` | **only in an admin's answer** (the key is absent for anyone else): the plan's or an exception's own words for `paused`, `stopped`, `ended`; else null |
| `answers` | which of `replace`, `another`, `keep`, `finish` the route takes now |
| `sources_left` | runners-up never tried and not left out |

### NOT verified (F4a, commit C's review)

- **M1's window is closed in the statement, not in time**: a cancel that lands after `complete` is written is
  refused by the cancel route (a finished download), as before. `check_again`, `file_refused_filings` and
  `resume_replacements` read their jobs when they run and were not changed.
- **The listener's sentences were read by nobody but their author**; no client draws `words` or `detail` yet.
- **`songs_new` reads each song's STREAMINFO** every time a refusal is settled - a handful of small reads; on a
  slow network library it was not timed.
- **Whether an admin wants `detail` on a phone** is F4b's and F4c's to decide; the server only sends it.

### F4a, after commit C - the album's own folder

**The fault (found while planning F4b, traced in the code, never seen live).** `plan_replace` made the download's
plan with `plan_organization` as a filing does, and a filing asks `resolve_album_dir` where the release WOULD be
filed today: the artist folder from the payload's credit, the album folder from the template, the album's year
and the edition. An album whose folder is anything else - renamed by hand, carrying an edition the payload
wouldn't give it, filed under an older template, or under an artist folder spelled another way - was planned
against a folder it isn't in: nothing there duplicated the download, every target was in the other folder, and
`plan_replace` refused `album`, "this release would be filed into X, not Y". By then the copy had been asked for
and downloaded; the job ended "Nothing was replaced" with the album unchanged. Those albums are common, and
refusing them at the ask would have shut the feature out of all of them.

**The fix.** A replace files nowhere, so where the template would put the release is beside the point.
`plan_organization` takes an optional `into` (default None): given, the plan is made against THAT folder in
place of `resolve_album_dir`'s answer, which is not asked - what is already there is that folder's songs
(`existing_tracks`, so each new song finds its twin by the same rule as ever, `find_duplicate`), and every target
is in it under the name a filing gives the file (`build_target_path`'s name, so a gap is still named as the
organizer names it). `plan_replace` passes the album's folder, and nobody else passes anything. The "would be
filed into" refusal is kept as a guard: a plan that answers another folder is still never replaced from.

**What else in the plan leaned on the resolved name, checked:** the `discriminator` only names the folder (unused
with `into`); companions are planned into `album_dir`, which is the folder given, and `plan_replace` skips them
whatever they are; `same_release` reads the folder given and is read by nobody on a replace (the poller's grant
is a filing's); the overlap, the search of slskd's folder, the damage check and `source_dirs` never knew the
folder. A manual search's job can't replace (no release id), so `into` with `manual` is not a case.

**Tests** (tests/test_replace_copy.py, tests/test_replace_download.py): an album in each of four folders the
template wouldn't name (renamed by hand, an edition in its name, another spelling of the artist, a name without
the year), alone and beside an untagged copy in the folder a filing WOULD pick, pairs every song and is replaced
there, with nothing written anywhere else; a song such an album lacked is filed into its own folder; three of
them end to end through `/enqueue` and the poller; the guard still refuses a plan of another folder's; and an
ordinary filing's plan - with the release held in a folder of another name - asks `resolve_album_dir` exactly as
before and is the same plan to the byte with and without the argument named. Broken three ways and seen red:
`plan_replace` not passing the folder (13 fail), the targets left in the template's folder (10), `into` taken
when none was given (1). The test that held the old refusal
(`test_an_album_whose_release_would_be_filed_elsewhere_is_not_replaced`) is now the first of these, turned round.

**NOT verified:** a real library's renamed album (fixtures only, three songs); a multi-disc album whose discs are
one folder (the pairing is `find_duplicate`'s as before, and no test here has two discs in a folder of another
name); a case-insensitive disk where the folder's name differs from the template's only by case (the guard
compares resolved paths, which there are the same folder).

## F4b - the web's Find another copy

The web's half of F4: the button, Sources in this mode, the one question before a Get, and Requests' rows and
answers. No server change but the one above ("F4a, after commit C"); no engine file has a diff. The pure rules are
`ui/src/lib/replaceCopy.ts`, pinned by `ui/test/replace.sim.cjs` (173 checks since the review and "An answer names
the copy it was pressed over" below, each rule broken once and seen red).

### Who is offered it, and where (`offerFor`, `app/FindAnother.tsx`)

`FindAnotherButton` is one hook-free component in three places, so the sims that expand a page's components as
plain functions can draw it:

- **Needs a look**: under the row's own button, inside its `<li>` - a real `<button>` of its own, a sibling of the
  row's, so it is in the tab order and a press never opens the editor. Not on a row marked or ending.
- **The Edit panel**: at the end of the issue line - `MetadataEditor` takes a `findAnother(code, outstanding)` render
  prop (the one change in `components/`), and `EditPanel` gives the button to the FIRST audio issue outstanding, so
  an album flagged two ways has one button.
- **Library care**: under each row of the run's **Flagged** list, for an album the scan still has.

Offered only with BOTH `request` and `library` (`mayReplace`), an audio issue outstanding (not marked fine), and a
server that checks FLACs (`audio_check.available !== false`). With no release id or no release-group id:
`APPLY_FIRST` in the button's place (ruling 2: the same words for either). The permissions are a prop: Needs a look
and Library care read them with `accessNow()` at draw, the Edit panel from its own `useAccess()`.

### The lookup (`app/useFindAnother.ts`, one per app, in App)

A press reads the album's pressings (`getReleaseGroup`, through `latestOnly`, kept as pressing lists are -
`pressingLists.ts` `anotherGet`) and opens Sources on the album's OWN pressing with `replaces` set. Never the first
pressing of the list: a broken list (`problem`) says `LIST_BROKEN` and isn't kept; a list without the pressing says
`NOT_FOUND`; a failure says `ASK_FAILED` through `sayError`. The words are drawn after the button
(`role="status"`). A second press while one is under way does nothing (`aria-disabled`, "Finding…"). The lookup is
called off as what is in front changes (the tab, a page pushed or popped, Now Playing) so an answer never opens
Sources over another page. `another` is in the `pages` memo's deps - without it the button never said "Finding…"
(seen in the browser, not by a sim).

### Sources in this mode (`app/Sources.tsx`, `hooks/useCandidateSearch.ts`, `app/SourceCard.tsx`)

`GetRequest.replaces` (the album: path, names, songs, formats, size) puts the sheet in this mode:

- the search hook takes a `replaces` getter (read at the top of each `run`), so `start`, `run` and `requery` keep
  their signatures and `app-rules.sim.cjs`'s pins hold; the Find carries `replaces`, nothing is ever picked
  ("Pick the best source for me" is skipped), and the held box is never drawn in the cards' place (the album IS held).
- the title is "Find another copy"; under the pressing, `FLAC_ONLY` and the server's sentence when it doesn't know
  the source (`sourcesHead`).
- **left-out people** (`left_out` on a candidate): `sortCandidates` keeps them last under EVERY sort (pure, in
  `lib/candidates.ts`), they are never the best match nor among the runners-up sent to `/enqueue`, their card says
  why in the server's words (`app-source-left-out`, under the facts) and their Get is `aria-disabled` with
  `aria-describedby` on that line (ruling 7).
- `download()` in this mode sends `replaces` as the SERVER's `replaces.path` from the Find's answer, never the
  page's own, and refuses to send without one - and (review, L1) without `named`, the folder the question named,
  which only the question's "Get and replace" passes.

### The question (`app/ReplaceConfirm.tsx`, `confirmWords`)

One dialog before any Get in this mode, People's own (`app-people-dialog`), a sibling of the sheet (which is
`inert` under it): the album and what it is now, what would take its place and from whom, the condition, what is
kept, what happens when a copy fails, "There is no undo." Focus starts on Cancel; Escape cancels in the capture
phase and never reaches the sheet; Tab is kept inside; Cancel gives focus back to the Get pressed (taken from
the tap's event with `takeOpener`, review L6). It reads the
album's tracks as it opens (`trackDetails`, `latestOnly`) and never waits on them: until they answer - or if they
don't - the quality is the scan's ("FLAC · 412 MB"), then `oldQuality` as a source card writes one ("FLAC 16/44.1")
(ruling 6).

### Requests (`lib/requestsView.ts`, `app/JobCard.tsx`, `replaceRow`, `replaceButtons`)

A job with `replaces` goes where its replace's state puts it (`replaceSection`), in the server's words
(`replaces.words`, as sent):

| state | where | what it draws |
| --- | --- | --- |
| `coming` | by its status (Downloading, Waiting) | the usual row, "To replace the copy in your library" under it |
| `checking`, `replacing` | Downloading | "checking this copy…" / "replacing your songs…", no ✕; counted as arriving only while the status is `organizing` |
| `held` | Needs attention, amber | the words, `countsLine` (ruling 3), the answers |
| `paused` | Needs attention, amber | the words; `replace` reads "Try again" and asks nothing (ruling 4) |
| `stopped` | Needs attention, amber | "Finish replacing" |
| `moving` | Needs attention, red | the refusal, "Asking the next source…", no button |
| `failed`, `cancelled` | Needs attention, red | "To replace the copy in your library" over the reason (review, M1); "Try another source" while the server lists `another`; "Same source again" only where the check didn't refuse the copy (`checkRefused`, ruling 5) |
| `replaced`, `kept`, `ended` | Done | the server's sentence (its last full stop dropped before the age); `ended` amber (ruling 9); only `replaced` opens and plays the album |

Only an answer the server lists is a button, in its order; "Replace anyway" (`held:replace`) asks in the card
first, as a cancel does. An answer is `POST …/jobs/{id}/replacement` (`answerReplacement`); it is "on its way"
(`answering`) until the row's state or answers change, every button waiting meanwhile, and a refusal is said on the
row's problem line. An ordinary "Another source" (`/retry`) is never offered on a replace row: `another` is the
answer. Without `library` the answers - and "Same source again", which the server refuses then too - are replaced
by `REPLACE_OFF`; `another` also needs `request`, and says `GET_OFF` when withheld for want of it. "Clear done"
(`clearable`, `downloadOverlay.finishedIds`) leaves `held`, `paused`, `stopped`, `checking` and `replacing` rows,
as the server does.

People's line for Look after the library (`lib/permissions.ts LINES.library`) names it, with Get albums.

### After review (one Medium, seven Low - all taken)

- **M1. A replace that failed or was cancelled didn't say it was one**, and either of its buttons starts a
  download that deletes the songs by itself if its copy passes. `replaceRow` gives `failed` and `cancelled` the
  `TO_REPLACE` note as `coming` has, and the attention card draws it OVER the reason (what it is for, then what
  became of it; "Asking the next source…" stays under). The other states that aren't over say it in their own
  words (a copy checked, waiting, refused and moving on), and get no second line.
- **L1. The question was enforced by which handler a card was handed.** Closed at both ends: the cards' Get,
  their left-out words and the held box follow the SEARCH's mode (`search.replaces`), not the request's - for one
  render a new request is over the last search's cards; and `download(candidate, shown, named)` in a replace
  search asks for nothing unless `named` - the folder the question named, passed by `confirmed()` alone - is the
  folder the search was for. The two are compared as strings, exactly: both are the scan's spelling (the search's
  `replaces` IS the request's `replaces.path`, the string the Find sent). The server's own spelling
  (`result.replaces.path`, `library_relative()` of that string, which can differ) is never compared with the
  scan's; it is what goes to `/enqueue`, which takes no other.
- **L2. "Finding…" stuck**: a lookup superseded by another album's press returns without a word, so `find` clears
  `finding` right after `lookups.begin()`.
- **L3. "Same source again" on a replace's row needs Look after the library** (the server's `/retry_same` answers
  403 without it): no button, and `REPLACE_OFF`.
- **L4. Look after the library without Get albums**: "Try another source" withheld says `GET_OFF`, as the usual
  next source does - whenever it is withheld, not only when it was the row's one way on (decided here: a held
  row shows its two other answers and the line).
- **L5.** `LeftOut.at` is the store's ISO time, not seconds.
- **L6. Focus after Cancel** came from `document.activeElement`, which in WebKit is never a tapped button. The
  card hands its tap's event on (`onGet(candidate, event)`) and the Get is taken with `takeOpener`, as every
  sheet's opener is.
- **L7. "Get and replace" that asked for nothing said nothing.** Sources draws a line under its head -
  `NOT_ASKED`, through `errorNote` (a listener's sentence and "If it keeps happening, tell whoever runs deadwax.";
  the why for whoever runs deadwax) - and says it in its status line; focus goes back to the Get. Two ways there:
  the answer named no folder, or the search isn't the one the question named. Gone with the next question or the
  next answer.
- **The sim's fixtures were invented** (`why: 'busy'`, a left-out `why: 'looks_lossy'`, sentences no server
  sends). They are the server's now - `src/replace_copy.py`'s codes and sentences, `src/poller.py`'s notices, the
  album verdict's whole summary as a held copy's `evidence` - and M1 and L1-L4, L6, L7 are checked by drawing or
  calling, not by reading the source (L5, a type, has nothing to draw: its one line is read).

### Seeing it without slskd

No fixture reaches these states (they need a poller, slskd and FLACs), so they were looked at with the real page
over a faked `fetch`: the worktree's own server with an empty library, logins off, and a script run in the page
that answers `/library/albums`, `/library/queue/summary`, `/library/tracks`, `/library/audio_check`,
`/search_musicbrainz/release_group`, `/download/find_candidates`, `/download/enqueue`, `/download/jobs` and
`/download/jobs/<id>/replacement` (one job per state; its sentences copied from `src/replace_copy.py`). Hash
routes change the page without a reload, so the fake stays; a reload needs it run again. Seen on a 375 px frame
and a 1440 px one: the button in the three places (and "Apply a release first."), "Finding…", Sources with two
left-out cards, the question, every Requests state, "Replace anyway"'s question in the card, and an answer on
its way. What that looking changed: the `pages` memo's missing dep (above), the phone's
spacing under a row, and the Done line's doubled full stop.

### NOT verified (F4b)

- **Nothing here met a real server's replace, slskd or Soulseek.** Every state was drawn from a faked `/jobs`; the
  sentences were copied from the server's constants, not produced by it.
- **The `REPLACE_OFF` line, the lookup's three problem lines, the unknown-source line in Sources' head, the dialog's
  fallback quality and Home's brief words ("checking…", "replacing…") were not seen drawn** - pinned by the sim only.
- **Nothing the review changed was seen in a browser**: the line on a failed or cancelled row, `GET_OFF` on a
  replace's row, Sources' "Nothing was asked for…" line, and focus after Cancel in Safari (the fix is the app's
  usual `takeOpener`; the sim sees the Get focused, not a WebKit tap).
- **The dialog's focus, Escape and Tab** were tried by script in Chromium (focus on Cancel, Escape closing only the
  dialog, focus back on the Get), not with a keyboard by a person, not in Safari, and not with VoiceOver.
- **A real phone.** The phone frame was a 375 px viewport in a desktop browser.
- **Polling while Requests is closed**: a `complete` job being checked and a `failed` one moving to its next source
  are not "on their way" to the background poll (as for a damaged download), so Home can be a poll behind.
- **The row just after "Get and replace"**: until `/jobs` lists the new job, the page's own "starting…" row stands
  for it without "To replace the copy in your library".
- **A permission taken away while a page is open** redraws Needs a look's and Library care's buttons only at their
  next draw (`accessNow()`); the server refuses the Find either way.
- **The ios branch**: its exporters read `ui/src/lib` and `components/` by pattern; `lib/replaceCopy.ts` is new and
  `requestsView.ts`, `downloadOverlay.ts`, `candidates.ts`, `permissions.ts` and `components/MetadataEditor.tsx`
  changed. Not checked against ios.
- **The docs' sentences were read from the code**, not from a run: `docs/library.md` "Find another copy",
  `docs/downloading.md` "A download that replaces a copy", `docs/troubleshooting.md` "Find another copy stopped, or
  won't start".

### A refused copy with nobody left to ask says so on its row (3.0.17)

Found by the apps' build session reading the code for F4c, traced by App Design. When the check refused a copy and
no source was left (or none would send it), `_move_on` wrote the job's error - "The copy from X is the same copy
you have and there is no other source." - but left `replaces.said` as the refusal alone, and `replace_copy.row`
gives `said` as the row's `words`, which the web (lib/requestsView.ts) draws in the error's place while hiding the
notice the error already said. With no source left there is no "Try another source" either, so the row read "The
copy from X is the same copy you have." with no button and no word on why nothing followed.

`_move_on` now writes a replace's `said` with the error, in one statement (store.replacement): the same sentence
for "and there is no other source." and "and no other source would send it."; for "it wasn't tried again: <problem>"
the row's words stop at "it wasn't tried again." (a problem's words aren't the replace's to vouch for as a
listener's - the job's error keeps them). An ordinary download's path is the same statement as before.

Pinned by tests/test_replace_download.py (the row's `words` equal the error, and the ask's path, snapshot and count
are kept). NOT verified: the other two endings by a test of their own for a replace; a browser.

### An answer names the copy it was pressed over (after 3.0.17, `answer-seen`)

Found by the apps' review, traced by App Design in `src/routes/download.py`. `POST /download/jobs/{id}/replacement`
took only `{answer}`, so an answer pressed on an old row could be taken for a copy its asker never saw - and the old
songs are then deleted with no undo. Two ways, both read in the code:

- "Replace anyway"'s question is up over one peer's held copy; elsewhere "Try another source" is answered, the next
  peer's copy arrives and is held too. The row reads the same (held, the same answers), the question still stood,
  and its yes replaced with the second copy.
- A paused row ("Try again") is drawn; someone else presses Try again, the check runs and HOLDS the copy. "Try
  again" on the old row sends `replace`, which is open for a held copy too - so it replaced with a doubtful copy
  and asked nothing.

**The server.** `ReplacementAnswer` has two optional, declared fields, `state` and `peer`: the row's
`replaces.state` and the job's `username` as the row showed them. Under the release's lock, the job read again,
after NOT_REPLACING and BEFORE the answers-open check: `state` given and not `replace_copy.row_state(job)`, or
`peer` given and not the job's `username`, is a 409 `CHANGED_SINCE` - "This download has changed since you looked.
Look again, then answer." - its own sentence, since the same buttons may still be open and NOT_OPEN would send
someone to press the same one again. `None` is absent (a page or an app from before sends neither and is answered
as it was); an empty string is a value, and differs.

**The web.** `ReplaceRow` carries `peer` (the job's `username`) beside `state`; `seenCopy(row)` is `{state, peer}`,
and `answerReplacement(jobId, answer, seen)` always sends both. In the card (`AttentionCard`), every button sends
the row's as the card shows it; "Replace anyway"'s question keeps the copy it was opened over (`AskedOver`) and
stands only while `questionStands` says so - the same state AND the same peer, the answer still one that asks -
closing otherwise and being forgotten (an effect clears it), and its yes sends what it was opened over. The hook
(`useDownloadJobs.answer`) no longer reads the state from the newest poll in the tap: it sends what the card gave
it, since the poll can be a copy ahead of the card. The 409 is the row's problem line as any refused answer is, and
the catch already asks for the jobs again at once.

Within the card, "what the question was opened over" and "the row's at the yes" cannot differ once the question
closes on any change - the place they could differ was the hook's read of the newest poll, which is where the sim
tells them apart.

Pinned by tests/test_replace_download.py (both ways end to end - the held copy not replaced and still held - each
field alone, both absent, null, a matching pair, the order against NOT_OPEN and NOT_REPLACING) and
ui/test/replace.sim.cjs (the request's body from the real api/download.ts, the question closing on a peer change
and never coming back, the yes, the hook against a newer poll, the 409 on the row). NOT verified: a browser; two
devices against a real server; the apps (F4c), which send neither field until they are built to.
