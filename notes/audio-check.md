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
generic hint.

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
