"""
The application's SQLite state - the things worth remembering, and why each is kept.

**Download jobs.** slskd has no idea what it's downloading *for*. It knows "user bob is
sending me 12 files"; it does not know those files are MusicBrainz release f5093c06-... with a
specific tracklist. That link is exactly what's needed later to tag and file the result, and
nothing else in the stack remembers it - so we do.

The expected release is stored denormalized rather than as a bare MBID on purpose: by the
time a slow queue finishes, MusicBrainz may be unreachable (it went down twice while this
was being built), and re-fetching to organize a finished download would be a silly
dependency to introduce.

**Album review state.** Deliberately the *smallest* thing that makes the metadata queue work:
when each album was first seen, whether deadwax filed it or merely found it, and which of
its problems you have said you're happy with. What is wrong with an album is never stored -
metadata_health.py derives that from the scan every time - because a written-down "needs
attention" flag is a flag that goes stale the moment something fixes the album without
clearing it. Storing only the ignores means the queue empties itself.

**The store index** (step 2 of the multi-user plan): every album folder in the library under an
id that survives a rename, so a release already held - or already on its way - is not fetched a
second time. See store_album in the schema and src/store_index.py.

**Per user** (the one app, 2.0.0-player.15 on): what each user chose for themselves (user_prefs) and
pinned to the app's Home (pins, keyed on that same stable store_album id - never Navidrome's stars).
Both are `local`'s while logins are off; adopt_local hands them to the first admin to sign in once
logins are on (2.0.0-player.48), and `sessions` keeps who is signed in.

Every table lives in one file and one connection. A failure to open it degrades rather than
raises: downloads still work untracked, and the queue still works without remembering what
you ignored.
"""

import asyncio
import json
import sqlite3
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path

from src import library_ledger
from src import play_history as play_history_rules
from src.config import Config
from src.logger import logger
from src.peer_speed import merge_observation
from src.pins import MERGE_HOPS, PINS_MAX
from src.users import LOCAL_USER


SCHEMA = """
CREATE TABLE IF NOT EXISTS jobs (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    release_mbid  TEXT,
    artist        TEXT,
    album         TEXT,
    year          TEXT,
    username      TEXT NOT NULL,
    directory     TEXT,
    release_json  TEXT NOT NULL,
    files_json    TEXT NOT NULL,
    status        TEXT NOT NULL,
    error         TEXT,
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL,
    -- The runners-up from the candidates list the download was picked from (v0.9.12), in the
    -- order it was SHOWN - the user's filters and sort, not the server's ranking - so "try the
    -- next peer" means the next one they would have picked. JSON, [{username, directory, files,
    -- score}]. Existing databases gain these two through JOB_COLUMNS in init().
    alternatives_json  TEXT NOT NULL DEFAULT '[]',
    -- Every (username, directory) this job has been downloaded from, the current one included.
    tried_json         TEXT NOT NULL DEFAULT '[]'
);
CREATE INDEX IF NOT EXISTS idx_jobs_status ON jobs(status);

CREATE TABLE IF NOT EXISTS settings (
    -- Server settings edited from the settings tab.
    --
    -- Only keys the user has actually CHANGED live here. An unedited setting has no row at
    -- all, which is what lets the environment stay the source of truth for everything nobody
    -- has overridden - and lets "revert to the environment value" be a DELETE rather than a
    -- guess at what the value used to be.
    --
    -- A stored value WINS over the environment. The alternative - environment wins - would
    -- mean an edit made here silently vanished on the next restart for anyone configuring
    -- through compose, which is most people. Winning is the honest behaviour; the settings
    -- tab says plainly when a row here is overriding what the environment supplied.
    --
    -- DB_PATH is deliberately not storable: it is where this table lives.
    key         TEXT PRIMARY KEY,
    value       TEXT NOT NULL,
    updated_at  TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS album_review (
    -- Keyed on the album's path RELATIVE to LIBRARY_PATH, which is what every other library
    -- endpoint already takes. Not the scan's `key`: that is the release MBID when there is
    -- one, and two folders holding the same release deliberately share it - so ignoring one
    -- would silently ignore the other. A path is the thing you actually pointed at.
    --
    -- The consequence is that renaming a folder loses its row, which is the right outcome:
    -- the only thing that renames folders here is a retag, and a retagged album deserves to
    -- be looked at again rather than inheriting an older verdict. mark_album_reviewed()
    -- carries the row across for exactly that one case.
    album_path      TEXT PRIMARY KEY,
    artist          TEXT,
    album           TEXT,
    -- 'import' = deadwax filed it, so it is new and worth prompting about. 'scan' = it was
    -- already there when we looked.
    source          TEXT NOT NULL DEFAULT 'scan',
    first_seen      TEXT NOT NULL,
    -- set once you have actually looked at the album, which is what stops the new-import
    -- badge counting it forever
    reviewed_at     TEXT,
    -- JSON list of issue codes you have accepted. Per issue rather than per album: agreeing
    -- that a bootleg will never be in MusicBrainz should not also silence the day its cover
    -- art goes missing.
    ignored_issues  TEXT NOT NULL DEFAULT '[]',
    ignored_at      TEXT
);
CREATE INDEX IF NOT EXISTS idx_review_source ON album_review(source, reviewed_at);

CREATE TABLE IF NOT EXISTS peer_speed (
    -- What a peer actually gave us, measured, so the candidate row can show something
    -- better than the peer's own advertised average (see src/peer_speed.py for why that
    -- number is close to meaningless as a prediction).
    --
    -- Keyed on username alone, because that is the only durable identity Soulseek exposes -
    -- there is no stable peer id, and the same person reappears under the same name.
    --
    -- Deliberately NOT a row per transfer. The raw samples would be more flexible, but this
    -- table exists to answer one question on a list that renders per keystroke, and a
    -- running aggregate answers it with a single indexed read. `samples` is kept so the UI
    -- can say how much it is standing on rather than presenting one lucky transfer as
    -- settled fact.
    username        TEXT PRIMARY KEY,
    samples         INTEGER NOT NULL,
    avg_bytes_sec   REAL NOT NULL,
    last_bytes_sec  REAL NOT NULL,
    last_seen       TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS library_cache (
    -- The library scan cache, saved so a restart starts from it rather than re-reading every
    -- tag in the library. One row per album folder: exactly what library._album_cache holds in
    -- memory, keyed the same way (the folder's absolute path).
    --
    -- A CACHE, not a record. Every row is validated against the folder's mtime before it is
    -- trusted, as it is in memory, and losing the whole table costs one slow scan and nothing
    -- else. Nothing about what the user decided lives here - that is album_review.
    --
    -- `format` is library.SCAN_FORMAT when the row was written. Other formats are ignored on
    -- load and swept on save: an old row would otherwise be served forever for any folder
    -- nobody has touched since the upgrade, missing whatever field the new version added.
    path    TEXT PRIMARY KEY,
    root    TEXT NOT NULL,
    mtime   REAL NOT NULL,
    format  INTEGER NOT NULL,
    album   TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_library_cache_root ON library_cache(root, format);

CREATE TABLE IF NOT EXISTS library_scan (
    -- When each library root was last actually read from disk, so a snapshot drawn from the
    -- cache can say how old it is instead of passing itself off as the current state.
    root          TEXT PRIMARY KEY,
    scanned_at    REAL NOT NULL,
    scan_seconds  REAL NOT NULL,
    album_count   INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS store_album (
    -- The store index (step 2 of the multi-user plan, 2.0.0-player.7): every album folder in
    -- the library, with an id that stays put while the album moves about.
    --
    -- Not the scan, and not library_cache. Step 5's per-user ledger keys on this `id`, and
    -- both the path and the release id change when an album is re-filed or a release is
    -- applied - so every writer UPDATES the row it moved rather than dropping it and adding
    -- another, and no row is ever deleted. An album that goes away becomes a tombstone:
    -- `missing` when a scan stops finding it (far more often an unmounted share than a deleted
    -- album), `deleted` when deadwax deleted it, `merged` when a disc folder merged into
    -- `merged_into`. See src/store_index.py for who writes what.
    id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    -- Config.LIBRARY_PATH as configured, as library_cache keys it
    root               TEXT NOT NULL,
    -- relative to root, exactly as the scan's album["path"]
    path               TEXT NOT NULL,
    release_mbid       TEXT,
    release_group_mbid TEXT,
    artist             TEXT,
    album              TEXT,
    year               TEXT,
    -- the folder's own edition, never the scan's display "Standard"
    edition            TEXT,
    track_count        INTEGER,
    -- JSON list, e.g. ["flac"]
    formats            TEXT NOT NULL DEFAULT '[]',
    -- present | missing | deleted | merged
    state              TEXT NOT NULL DEFAULT 'present',
    merged_into        INTEGER,
    first_seen         TEXT NOT NULL,
    updated_at         TEXT NOT NULL,
    gone_at            TEXT
);
-- one LIVE row per folder; tombstones may share a path with each other and with the live row
CREATE UNIQUE INDEX IF NOT EXISTS idx_store_album_live ON store_album(root, path) WHERE state = 'present';
CREATE INDEX IF NOT EXISTS idx_store_album_release ON store_album(root, release_mbid);
CREATE INDEX IF NOT EXISTS idx_store_album_group ON store_album(root, release_group_mbid);
-- "is this release already downloading" is asked at every Find and every enqueue
CREATE INDEX IF NOT EXISTS idx_jobs_release ON jobs(release_mbid);

CREATE TABLE IF NOT EXISTS user_prefs (
    -- What each user chose for themselves in the app (2.0.0-player.15): You > Getting albums -
    -- "When I tap Get", the quality floor and (2.0.0-player.41) Format. PER USER and on the SERVER,
    -- unlike a device's own settings (Gapless, Maximum quality), because getting an album is
    -- something a person does from any device and expects the same of. Keyed on src/users.py's
    -- user: always `local` while logins are off, which is what step 3's take-over (adopt_local)
    -- looks for.
    --
    -- Only keys the user has SET live here, as in `settings`: an absent key is the default, so a
    -- default changed later reaches everyone who never chose. Which keys and values are allowed
    -- is routes/me.py's (PREFERENCES); a row it doesn't recognise reads as the default. Beside
    -- them, every save writes one more row, routes/me.py's SEEDED (`_seeded`): the preferences the
    -- app has carried over from the main page, comma-separated - every key there is, since a save
    -- comes after the carrying over. A "1" there, from before 2.0.0-player.41, means the two there
    -- were then, get_mode and quality_floor; routes/me.py's `_unseeded` reads it, and the app
    -- carries over once what is left (Format, for a user seeded before it) - never by storing the
    -- defaults as if they were chosen.
    user        TEXT NOT NULL,
    key         TEXT NOT NULL,
    value       TEXT NOT NULL,
    updated_at  TEXT NOT NULL,
    PRIMARY KEY (user, key)
);

CREATE TABLE IF NOT EXISTS pins (
    -- The albums and artists each user pinned to the app's Home (2.0.0-player.18), in their order.
    -- deadwax's OWN - never Navidrome's stars, which are per Navidrome user and will mean a person's
    -- own library in step 5. Keyed on src/users.py's user, `local` while logins are off, which is
    -- what step 3's take-over (adopt_local) moves to the first admin.
    --
    -- `ref` is what the pin follows (src/pins.py): an album's `store:<store_album.id>` - the id that
    -- stays put through a re-file or a merge - or `release:<mbid>` until the index holds the
    -- release; an artist's `mb:<mbid>`, or `name:<folded name>` for one with no MusicBrainz id.
    -- `label` and `sub` are what the pin said when it was made (the album and its artist, or the
    -- artist's name), shown when nothing better can be had; `navidrome_id` and `cover` are the last
    -- Navidrome album or artist id it opened and the picture it showed, refreshed as Home reads them.
    user          TEXT NOT NULL DEFAULT 'local',
    kind          TEXT NOT NULL CHECK (kind IN ('album', 'artist')),
    ref           TEXT NOT NULL,
    label         TEXT NOT NULL DEFAULT '',
    sub           TEXT NOT NULL DEFAULT '',
    navidrome_id  TEXT,
    cover         TEXT,
    position      INTEGER NOT NULL,
    created_at    TEXT NOT NULL,
    PRIMARY KEY (user, kind, ref)
);

CREATE TABLE IF NOT EXISTS sessions (
    -- Who is signed in (2.0.0-player.48, logins - src/auth.py), so a restart signs nobody out. Only
    -- with AUTH_MODE on; off, nothing ever writes here.
    --
    -- `id_hash` is the SHA-256 of the cookie's session id, never the id itself: a copy of this file
    -- doesn't hand anybody a live cookie. `credential` is the Navidrome token and salt the user signed
    -- in with, ENCRYPTED with DEADWAX_SECRET_KEY (Fernet): on Navidrome's API a token and its salt are
    -- as good as the password, so this file never holds one in the clear. `expires_at` slides forward
    -- as the session is used (SESSION_IDLE_SECONDS); `checked_at` is when Navidrome last said the
    -- login still stands (getUser, every few minutes - RECHECK_SECONDS).
    --
    -- (2.0.0-player.61) `admin` is Navidrome's admin flag for the session's user as last read (getUser's
    -- adminRole, at the sign-in and every re-check) - deadwax's role; every session of one person agrees
    -- (set_user_admin). `navidrome_id` is the Navidrome account's id, read at the sign-in only for someone
    -- an admin gave a permission to (NULL otherwise, or when it couldn't be read): a grant is honoured only
    -- for the account it was given to (src/permissions.py). Both added by hand to a table from before
    -- (JobStore.init: SESSION_COLUMNS).
    id_hash     TEXT PRIMARY KEY,
    user        TEXT NOT NULL,
    credential  TEXT NOT NULL,
    created_at  REAL NOT NULL,
    last_seen   REAL NOT NULL,
    expires_at  REAL NOT NULL,
    checked_at  REAL NOT NULL,
    admin       INTEGER NOT NULL DEFAULT 0,
    navidrome_id TEXT
);
CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions(user);

CREATE TABLE IF NOT EXISTS job_requests (
    -- Who asked for each download (2.0.0-player.49, step 4 of the multi-user plan). Its own table:
    -- `jobs.username` is the Soulseek PEER, and several people can want one download - a second
    -- person's Get of a release already downloading whole JOINS it, a row here, instead of fetching
    -- it twice. Keyed on src/users.py's user: `local` while logins are off, and every job made before
    -- this table existed is local's (JobStore.init), which the first admin's take-over moves to them
    -- (adopt_local).
    --
    -- `requested_at` is when they asked - NULL for a row that is no request at all: an admin who hid
    -- somebody else's finished download from their own list (an admin sees everyone's). `left_at` is
    -- set when they cancelled while someone else still wanted it (their request withdrawn; the
    -- download carries on for the others); the LAST requester's cancel cancels the download itself
    -- and leaves their row as it was, so they see it cancelled and can retry it. `hidden_at` is "Clear
    -- finished" for them; the job's row goes once every request on it is hidden or left.
    -- Deleted with the job, by hand (the connection doesn't enforce foreign keys).
    job_id        INTEGER NOT NULL,
    user          TEXT NOT NULL,
    requested_at  TEXT,
    left_at       TEXT,
    hidden_at     TEXT,
    PRIMARY KEY (job_id, user)
);
CREATE INDEX IF NOT EXISTS idx_job_requests_user ON job_requests(user, job_id);

CREATE TABLE IF NOT EXISTS library_membership (
    -- Each person's library (2.0.0-player.51, step 5 of the multi-user plan): the ledger of the albums
    -- each user holds, kept so a download that files at 3am is still starred for them in Navidrome -
    -- their library IS their starred albums, two-way with Amperfy - and a star Navidrome loses can be
    -- put back. src/library_ledger.py has the rules, src/stars.py the starring and the sync.
    --
    -- Keyed on store_album's `id`, never a path or a release id: both change when an album is re-filed
    -- or a release applied, and the id doesn't. Merging disc folders unions their holders (index_merge);
    -- deleting an album turns every entry into a tombstone (index_gone 'deleted') - "removed by the
    -- admin, request it again". Keyed on src/users.py's user: `local`'s, with logins off, are kept
    -- silently (never starred - local is nobody's Navidrome account) and the first admin's take-over
    -- moves them on (adopt_local).
    --
    -- `how` it came: grabbed (a download filed for them), added (Add to my library, from the store),
    -- seeded (everything in the store went into the first admin's library, once), starred (starred in
    -- Amperfy or any Subsonic app, read back by the sync). `state`: waiting (not starred in Navidrome
    -- yet - `problem` says why, `next_try` when deadwax asks again), starred (confirmed by getAlbum's
    -- `starred`, on the Navidrome album `navidrome_id`), removed (`removed_why`: unstarred - by them,
    -- read back by the sync; deleted - the admin deleted the album; dismissed - a deleted one they put
    -- away). `incomplete` - some files failed to file. `seen_at` NULL is the "new in your library"
    -- marker, cleared when they open it.
    user          TEXT NOT NULL,
    album_id      INTEGER NOT NULL,
    added_at      TEXT NOT NULL,
    how           TEXT NOT NULL,
    state         TEXT NOT NULL,
    incomplete    INTEGER NOT NULL DEFAULT 0,
    navidrome_id  TEXT,
    starred_at    TEXT,
    removed_at    TEXT,
    removed_why   TEXT,
    seen_at       TEXT,
    attempts      INTEGER NOT NULL DEFAULT 0,
    next_try      REAL,
    problem       TEXT,
    updated_at    TEXT NOT NULL,
    PRIMARY KEY (user, album_id)
);
CREATE INDEX IF NOT EXISTS idx_membership_album ON library_membership(album_id);
CREATE INDEX IF NOT EXISTS idx_membership_due ON library_membership(state, next_try);

CREATE TABLE IF NOT EXISTS native_keys (
    -- (3.0.1) Each signed-in person's key to Navidrome's NATIVE API - the JWT one login as them gave at their
    -- sign-in, which a playlist's picture is set with (src/native_key.py; Subsonic has no upload). `sealed` is it
    -- with their name, their account's id, whether Navidrome said admin and the address it was got from, ENCRYPTED
    -- with DEADWAX_SECRET_KEY under a purpose of its own (src/auth.py seal_native_key): for an admin it can manage
    -- Navidrome's accounts. `updated_at`: when the login that gave it answered (a keep never replaces a later
    -- login's); `renewed_at`: when it was last used or renewed (each answer's refreshed JWT replaces it). Kept only
    -- while the person is signed in somewhere - the keep and the last-session drop are each ONE statement against
    -- `sessions` - and gone when Navidrome refuses it, and with the person (PERSON_TABLES). Its writes overwrite
    -- what they free (_secure).
    user        TEXT PRIMARY KEY,
    sealed      TEXT NOT NULL,
    updated_at  REAL NOT NULL,
    renewed_at  REAL NOT NULL
);

CREATE TABLE IF NOT EXISTS user_credentials (
    -- (2.0.0-player.51) Each user's Navidrome login as they last signed in with it - the same sealed
    -- token and salt a session keeps (src/auth.py seal_credential, encrypted with DEADWAX_SECRET_KEY) -
    -- kept per USER, not per session, so an album filed overnight is starred as them while nobody is
    -- signed in, and their starred albums are read back every few minutes. Signing out leaves it;
    -- signing in again replaces it. `dead_at` is set when Navidrome refuses it (error 40: the password
    -- changed) or it won't open (another key): their albums then wait in the ledger until they sign in
    -- again, and their library view says so.
    -- `synced_at`: when their starred albums were first read back (src/stars.py) - the albums that read
    -- found were theirs before deadwax kept a ledger of them, so none of it is "new in your library".
    user        TEXT PRIMARY KEY,
    credential  TEXT NOT NULL,
    updated_at  REAL NOT NULL,
    dead_at     REAL,
    dead_why    TEXT,
    synced_at   REAL
);

CREATE TABLE IF NOT EXISTS library_flags (
    -- (2.0.0-player.51) Downloads whose every file was already in the album folder they would have
    -- filed into - but that folder holds another pressing or an untagged rip, so nobody was given it:
    -- the admin's to look at (Library care's "Held by nobody"). Kept apart from the job, which its
    -- requesters may clear before the admin has looked. `users` is who asked (JSON list).
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    album_id      INTEGER,
    job_id        INTEGER,
    users         TEXT NOT NULL DEFAULT '[]',
    artist        TEXT,
    album         TEXT,
    path          TEXT,
    release_mbid  TEXT,
    created_at    TEXT NOT NULL,
    closed_at     TEXT,
    closed_how    TEXT
);

CREATE TABLE IF NOT EXISTS library_seed (
    -- (2.0.0-player.51) That the store has been seeded into the first admin's library (`user`) - once,
    -- ever. `seeded_at` and `albums` are NULL while it is HELD OVER: the admin signed in before the store
    -- index had been filled from a scan of the library (a fresh install, or an upgrade whose saved scan
    -- was in an older format), so the first full scan seeds it (index_reconcile) - an album the index
    -- didn't know yet is still "in the store", not one that arrived without a request.
    id         INTEGER PRIMARY KEY CHECK (id = 1),
    user       TEXT NOT NULL,
    seeded_at  TEXT,
    albums     INTEGER
);

CREATE TABLE IF NOT EXISTS permissions (
    -- (2.0.0-player.61) What an admin changed for an ordinary person, by category - only the differences from
    -- the default (`request` on, the rest off), so a default changed later reaches everyone never changed.
    -- Bound to the Navidrome account by its id: a grant is honoured only for a session that account's id was
    -- read for (src/permissions.py). Written by People (src/routes/people.py), forgotten with the person
    -- (forget_person).
    user         TEXT NOT NULL,
    navidrome_id TEXT NOT NULL,
    permission   TEXT NOT NULL CHECK (permission IN ('request', 'edit', 'library', 'downloads', 'server')),
    granted      INTEGER NOT NULL CHECK (granted IN (0, 1)),
    changed_by   TEXT NOT NULL,
    changed_at   TEXT NOT NULL,
    PRIMARY KEY (user, permission)
);

CREATE TABLE IF NOT EXISTS store_index_scanned (
    -- (2.0.0-player.51) The library roots the store index has been filled from a full scan of, at
    -- least once (index_reconcile with albums, or the saved scan at start-up) - what tells seeding the
    -- index knows the store, rather than only the odd album a download or an apply indexed.
    root        TEXT PRIMARY KEY,
    scanned_at  TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS loudness (
    -- (2.0.0-player.62) How loud each song is, as deadwax measured it for the player's Normalization
    -- (src/loudness.py) - kept here, in /config, because measuring a library again is hours of a NAS's
    -- CPU. Keyed by the AUDIO, not the file: 's:' + sha256 of the FLAC's STREAMINFO (its decoded audio's
    -- MD5, rate, channels, bits and length), which a retag, a rename or a re-file leaves alone - or 'v:' +
    -- the player cache's Version.key for a file whose MD5 is all zeros. About 1.5 KB a song.
    audio_key   TEXT PRIMARY KEY,
    algorithm   INTEGER NOT NULL,   -- loudness.ALGORITHM_VERSION: a row of another is measured again
    peak        REAL NOT NULL,      -- the largest |sample|, 1.0 = full scale
    histogram   BLOB NOT NULL,      -- (bin uint16, count uint32) little-endian pairs, ascending
    blocks      INTEGER NOT NULL,
    seconds     REAL NOT NULL,
    measured_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS audio_check (
    -- (3.0.8) What deadwax measured of each FLAC song it checked for being a "fake" - a lossy copy saved as
    -- FLAC, a 24-bit file padded out, a hi-res file upsampled (src/audio_check.py, notes/audio-check.md). The
    -- MEASUREMENT is kept, never the verdict: the verdict is judged from the row each time it is loaded, so a
    -- threshold can change without a file being read again. Keyed by the AUDIO as `loudness` is ('s:' + sha256
    -- of the FLAC's STREAMINFO), so a retag, a rename or a re-file keeps it - or 'f:' + a hash of its
    -- STREAMINFO, size and modified time for a file whose MD5 is all zeros (audio_check.file_key), which a
    -- retag measures again. About 300 bytes a CD song.
    audio_key   TEXT PRIMARY KEY,
    shape       INTEGER NOT NULL,   -- audio_check.SHAPE: a row of another is measured again
    state       TEXT NOT NULL CHECK (state IN ('measured', 'unreadable')),
    rate        INTEGER NOT NULL,
    bits        INTEGER NOT NULL,   -- the depth the file says it is
    bits_used   INTEGER NOT NULL,   -- the bits its samples really use; 0 for digital silence
    channels    INTEGER NOT NULL,
    band_hz     INTEGER NOT NULL,   -- the width of each band of `bands`
    bands       BLOB NOT NULL,      -- each band's mean power, int16 little-endian, hundredths of a dBFS
    spectra     INTEGER NOT NULL,   -- how many spectra were averaged; 0 for a song too short for one
    peak        REAL NOT NULL,      -- the largest |sample| read, 1.0 = full scale
    seconds     REAL NOT NULL,
    why         TEXT,               -- 'unreadable': what libsndfile said
    checked_at  TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS play_queue (
    -- (2.0.0-player.64) What each person was playing, as deadwax last saved it - beside Navidrome's own play queue
    -- (savePlayQueueByIndex, as them), which is the interchange any Subsonic app sees and the authority on what was
    -- played last. Navidrome holds only the ids, the current index and the position; this holds what it can't: the
    -- page's account of Up Next (`snapshot`, opaque JSON only the page reads - Playing Next, the shuffle, the paged
    -- shuffle, levels), the device that saved it, and two counters - `rev`, bumped by every save, and `ids_rev`, the
    -- rev of the last save that sent the ids, which a position save must name (a 409 otherwise: another device
    -- replaced the ids since). Keyed on src/users.py's user - `local` with logins off, one queue for everyone - and
    -- forgotten with the person (PERSON_TABLES). Never taken over by adopt_local: local's describes the shared
    -- account's Navidrome queue, not the admin's. src/play_queue.py and notes/app.md say how the two are read.
    user        TEXT PRIMARY KEY,
    rev         INTEGER NOT NULL,
    ids_rev     INTEGER NOT NULL,
    ids         TEXT NOT NULL,      -- a JSON list of Navidrome song ids, in order, duplicates kept
    idx         INTEGER NOT NULL,   -- the song playing, an index into ids
    position    REAL NOT NULL,      -- seconds into it
    snapshot    TEXT,
    device      TEXT NOT NULL,
    label       TEXT NOT NULL,
    saved_at    TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS descriptions (
    -- (2.0.13) The short descriptions of artists and albums, as Wikipedia and Wikidata gave them
    -- (src/descriptions.py), kept so a page visited again asks Wikidata and Wikipedia nothing. Shared by
    -- everyone, like MusicBrainz's saved answers: a Wikipedia lead is nobody's own. Keyed 'artist:<mbid>' or
    -- 'album:<release group mbid>'. `text` and `url` are Wikipedia's words and page, `subtitle` Wikidata's
    -- one-line English description; all NULL is a kept "there is none": it stands NONE_FRESH_SECONDS, a found
    -- one FOUND_FRESH_SECONDS. A failure to ask is never kept.
    key         TEXT PRIMARY KEY,
    text        TEXT,
    url         TEXT,
    subtitle    TEXT,
    fetched_at  REAL NOT NULL
);

CREATE TABLE IF NOT EXISTS autoeq_list (
    -- (2.1.7) AutoEq's list of corrections (results/INDEX.md), as src/autoeq.py read it, at the commit autoeq_meta
    -- names - kept so a restart asks GitHub nothing. Shared by everyone, like the descriptions. Replaced whole, in
    -- one transaction with autoeq_meta and autoeq_profile, when master's commit moves (src/routes/eq.py).
    id          TEXT PRIMARY KEY,   -- src/autoeq.py result_id: 16 hex digits of SHA-1 of "autoeq:" + path
    name        TEXT NOT NULL,
    source      TEXT NOT NULL,
    rig         TEXT,
    form        TEXT,               -- in-ear, over-ear, earbud, or NULL
    path        TEXT NOT NULL,      -- decoded: <source>/<rig folder>/<name>
    folded      TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS autoeq_meta (
    -- (2.1.7) The commit of AutoEq's master the kept list was fetched at, and when it was last fetched or found
    -- unchanged (a week on, it is asked again). One row at most.
    one         INTEGER PRIMARY KEY CHECK (one = 1),
    sha         TEXT NOT NULL,
    fetched_at  REAL NOT NULL
);

CREATE TABLE IF NOT EXISTS autoeq_profile (
    -- (2.1.7) A result's ParametricEQ.txt as AutoEq wrote it, kept once fetched: at a commit it can't change. Every
    -- one is dropped when the list moves to a new commit, and fetched again at it when next asked.
    id          TEXT PRIMARY KEY,
    sha         TEXT NOT NULL,
    text        TEXT NOT NULL,
    fetched_at  REAL NOT NULL
);

CREATE TABLE IF NOT EXISTS play_history (
    -- (2.1.14) Every song each person started, in either app - what Up Next shows above the song playing, scrolled
    -- up past the queue's own History. deadwax's own: Navidrome keeps a play count and a last-played time per song,
    -- no log. Keyed on src/users.py's user (`local` with logins off: one history for everyone), the moment the
    -- listen began by the device's clock in ms (the counted scrobble's `time`, which sets `counted` by the same key)
    -- and the song: a retry or an offline batch sent again is the same row. The song as the queue plays it, so a
    -- row reads and plays after a rescan or a delete; `queue` and `entry` (the queue's id, its entry's key) only the
    -- app reads. Kept for ever (src/play_history.py HISTORY_KEPT_MAX is a guard), forgotten with the person
    -- (PERSON_TABLES), `local`'s moved to the first admin (adopt_local). notes/play-history.md.
    user          TEXT NOT NULL,
    started_at    INTEGER NOT NULL,
    song_id       TEXT NOT NULL,
    title         TEXT NOT NULL,
    artist        TEXT NOT NULL,
    album         TEXT NOT NULL,
    album_id      TEXT,
    cover_art     TEXT,
    duration      REAL NOT NULL DEFAULT 0,
    content_type  TEXT,
    suffix        TEXT,
    sample_rate   INTEGER NOT NULL DEFAULT 0,
    bit_depth     INTEGER NOT NULL DEFAULT 0,
    channels      INTEGER NOT NULL DEFAULT 0,
    counted       INTEGER NOT NULL DEFAULT 0,
    queue         TEXT,
    entry         INTEGER,
    recorded_at   INTEGER NOT NULL,   -- the server's ms when it arrived: a late offline send tells itself
    PRIMARY KEY (user, started_at, song_id)
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS lastfm_kept (
    -- (2.1.36) Last.fm's answers as deadwax parsed and trimmed them (src/lastfm_kept.py), kept so an artist page
    -- visited again asks Last.fm nothing - shared by everyone, like the descriptions: Last.fm's numbers are nobody's
    -- own. Keyed '<LASTFM_SHAPE>|<method>|mbid|<mbid>' or '...|name|<folded name>[|<folded album or title>]', so a
    -- shape bumped never reads an old row. `body` is deadwax's JSON, never Last.fm's raw answer; NULL is a kept "Last.fm
    -- doesn't know this". A failure is never kept. `used_at` moves as a row is read (at most hourly) and the oldest
    -- used go first past 50 MB (LASTFM_KEPT_BYTES), half the 100 MB Last.fm's terms allow; `size` is the key's and the
    -- body's bytes. Emptied when there is no LASTFM_API_KEY: at start-up, and by the save that removes it.
    key         TEXT PRIMARY KEY,
    body        TEXT,
    fetched_at  REAL NOT NULL,
    used_at     REAL NOT NULL,
    size        INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS refused_files (
    -- (damaged downloads, review) Every file a download refused as damaged left in slskd's folder, by what it is
    -- there - its path, size and modified time in ns (organizer.file_identity) - so no filing of ANY job ever takes
    -- it: not the job's next source, whose file slskd wrote beside it as `name_<ticks>.flac` or in its place, nor a
    -- fresh Get of the album, a job that never knew. Written in the refusal's own transaction (refuse_copy); a row
    -- whose file is gone or has changed is forgotten (forget_refused_files). Kept when the job is cleared.
    path      TEXT NOT NULL,
    size      INTEGER NOT NULL,
    mtime_ns  INTEGER NOT NULL,
    job_id    INTEGER,
    username  TEXT,
    at        TEXT NOT NULL,
    PRIMARY KEY (path, size, mtime_ns)
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS album_source (
    -- (F4, Find another copy) Who an album's songs were downloaded from: the store_album row a filing ended in,
    -- the peer and their folder, written as the filing's own step (poller._organize_if_enabled). Kept because a
    -- cleared job is deleted (delete_jobs), and with it went the only record of where an album came from. A
    -- row a peer: a download that filled another's gaps leaves both, and both are left out of the next ask.
    -- Follows the album's id through a move, and a merge unions them (index_merge). Read only by Find another
    -- copy (src/replace_copy.py).
    album_id   INTEGER NOT NULL,
    username   TEXT NOT NULL,
    directory  TEXT,
    at         TEXT NOT NULL,
    PRIMARY KEY (album_id, username)
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS copy_refused (
    -- (F4) Peers whose copy of a release deadwax refused, or its listener passed on, when it was fetched to
    -- replace one already held - so the next ask for that release leaves them out as well. `why` is one of
    -- replace_copy.WHY_WORDS's codes (same, lossy, padded, upsampled, incomplete, not_flac, damaged, kept); the
    -- newest refusal of a peer's copy replaces the one before.
    release_mbid  TEXT NOT NULL,
    username      TEXT NOT NULL,
    why           TEXT NOT NULL,
    at            TEXT NOT NULL,
    PRIMARY KEY (release_mbid, username)
) WITHOUT ROWID;
"""

#? (2.0.0-player.51) the states a library entry is held in - waiting or starred - beside `removed`
LIVE_STATES = ("waiting", "starred")

#? A request still waiting for its download: asked for, not withdrawn, not cleared from its list.
#? `r` is the job_requests row. One definition - who sees a row, who a cancel leaves behind, and when a
#? job may go all read it.
ACTIVE_REQUEST = "r.requested_at IS NOT NULL AND r.left_at IS NULL AND r.hidden_at IS NULL"

#? The columns a pin row has, in the order they are written.
PIN_COLUMNS = ("kind", "ref", "label", "sub", "navidrome_id", "cover", "created_at")

#? Columns added to `jobs` after it first shipped, with the definition an existing database is
#? given - see JobStore.init. Keep in step with SCHEMA.
JOB_COLUMNS = {
    "alternatives_json": "TEXT NOT NULL DEFAULT '[]'",
    "tried_json": "TEXT NOT NULL DEFAULT '[]'",
    #? (2.0.0-player.49) what the copy being fetched is, as the candidate it was picked from showed it -
    #? {formats, bitrates, bit_depths, sample_rates, variable_bitrate} - so a second person offered to
    #? join it is told what they'd get. '{}' for a job from before, or a caller that sent none.
    "quality_json": "TEXT NOT NULL DEFAULT '{}'",
    #? (2.0.0-player.51) the store_album row a filing ended in, and what it meant for the libraries of
    #? those who asked (src/library_ledger.py grant_for): 'added', 'incomplete', 'flagged' - or NULL
    #? (nothing given: still going, failed, a dry run, nothing filed). A 'flagged' one becomes 'added'
    #? when an admin adds it for them, 'looked' when they put the flag away (routes/held.py). Since 2.1.40 a
    #? MANUAL search's filing writes album_id itself as well (set_job_album), whatever its grant: the Done
    #? row's way to its album, which has no release id to be found by.
    "album_id": "INTEGER",
    "library_grant": "TEXT",
    #? (damaged downloads, 27 Nov) the rest of what the source being fetched showed as a candidate - its match
    #? score, the signals it was made of, a free slot or its queue (SOURCE_KEYS) - so the next source can be
    #? told apart from it (src/source_compare.py). '{}' for a job from before, or a caller that sent none.
    "source_json": "TEXT NOT NULL DEFAULT '{}'",
    #? (damaged downloads) what a listener is told happened to the download beyond its status - the copy from a
    #? source refused as damaged, and where it is coming from now (poller._refuse_damaged): {kind, text, from,
    #? to, reason, verdict, match, differences, summary, lead, facts, was, at} - and `moving` while the move to the
    #? next source is still to be made (resume_moves makes it after a stop). NULL for none; any move clears it.
    "notice_json": "TEXT",
    #? (damaged downloads, review) 1 while `organizing` means only that the download's songs are being CHECKED - nothing
    #? moved yet (begin_filing_check) - and 0 from the moment the filing itself starts (filing_began). A stop
    #? caught in the check is checked again at start (poller.check_again), never settled as INTERRUPTED_FILING.
    "checking": "INTEGER NOT NULL DEFAULT 0",
    #? (F4, Find another copy) NULL for every ordinary download. For one fetched to REPLACE an album already held:
    #? {path (the album's, as the library lists it), old (its songs' names and audio as they were at the ask -
    #? replace_copy.snapshot), left_out ({peer: why they are left out of the picking}), tries (copies refused in
    #? this ask)} and, once the copy has been checked, {new (the copy's snapshot), files (its files in slskd's
    #? folder, as file_identity records them), evidence, why} - and `state`: what the job waits for or ended as
    #? (check, replace, held, paused, stopped, kept, ended, replaced - replace_copy.row_state reads it).
    "replaces_json": "TEXT",
}

#? (F4) a download that is replacing a copy and waits for its listener's answer - a copy held, a replace a stop or
#? the server cut short, one asked to go on: "Clear finished" never takes it, since its row is the only way to
#? answer it (and, part replaced, to finish it)
REPLACE_WAITS = ("(json_valid(replaces_json) AND json_extract(replaces_json, '$.state') IN "
                 "('held', 'paused', 'stopped', 'check', 'replace'))")

#? (2.0.0-player.61) Columns added to `sessions` since it shipped (2.0.0-player.48), as JOB_COLUMNS are to jobs.
#? Keep in step with SCHEMA.
SESSION_COLUMNS = {
    "admin": "INTEGER NOT NULL DEFAULT 0",
    "navidrome_id": "TEXT",
}

#? (2.0.0-player.61) What a person is known to deadwax by - every table that keeps something under a user's
#? name, which People's removal and Forget clear in one transaction (forget_person), sessions FIRST so
#? live_credentials can't copy a session's login back in. The value: what of it is a "live" row, counted.
PERSON_TABLES = ("sessions", "user_credentials", "library_membership", "pins", "user_prefs", "job_requests",
                 "permissions", "play_queue", "play_history", "native_keys")

#? (2.1.14) A play_history row's columns but `user`, in the order they are written - src/play_history.py's
PLAY_HISTORY_COLUMNS = play_history_rules.COLUMNS

#? (2.0.0-player.61) The break-glass admin's name until then, and its name since (src/auth.py BREAK_GLASS_USER) - for
#? the one-time step below. Literals: src/auth.py imports this module.
OLD_BREAK_GLASS = "admin"
NEW_BREAK_GLASS = "deadwax"
#? what break-glass could keep under its name: pins, Getting albums settings, the downloads it asked for
BREAK_GLASS_TABLES = ("pins", "user_prefs", "job_requests")


def _rename_break_glass(connection) -> None:
    """
    (2.0.0-player.61 review) Once, in the upgrade's step (JobStore.init, as `sessions` gains `admin`): break-glass
    was `admin` until now, and `deadwax` an ordinary Navidrome name.

    - A session or a kept login under `deadwax` or `local` - a Navidrome account called `deadwax` signed in before
      the name was reserved - is deleted: it must never stand for the break-glass admin (src/auth.py _session ends
      one too), nor be starred as.
    - What break-glass kept under `admin` (pins, Getting albums settings, the downloads it asked for) moves to
      `deadwax`, so Navidrome's own `admin` account - which can sign in as itself now - takes over nothing of it, and
      a download break-glass asked for still files for nobody. Where `deadwax` already has the same row (an old
      account of that name), that one stays and break-glass's goes.
    """
    connection.execute("DELETE FROM sessions WHERE user IN (?, ?)", (LOCAL_USER, NEW_BREAK_GLASS))
    connection.execute("DELETE FROM user_credentials WHERE user IN (?, ?)", (LOCAL_USER, NEW_BREAK_GLASS))
    for table in BREAK_GLASS_TABLES:
        connection.execute(f"UPDATE OR IGNORE {table} SET user = ? WHERE user = ?", (NEW_BREAK_GLASS, OLD_BREAK_GLASS))
        connection.execute(f"DELETE FROM {table} WHERE user = ?", (OLD_BREAK_GLASS,))


#? the parts of a candidate's quality a job keeps (quality_json), and nothing else it might be sent
QUALITY_KEYS = ("formats", "bitrates", "bit_depths", "sample_rates", "variable_bitrate")


#? (damaged downloads) the parts of a candidate a job keeps of its source beyond the quality (source_json)
SOURCE_KEYS = ("score", "signals", "has_free_slot", "queue_length")


def job_source(source: dict | None) -> dict:
    """What source_json keeps of a candidate: SOURCE_KEYS, those it has, and no more - the signals only as numbers."""
    kept = {}
    for key in SOURCE_KEYS:
        value = (source or {}).get(key)
        if value is None:
            continue
        if key == "signals":
            if isinstance(value, dict):
                kept[key] = {str(name): part for name, part in value.items()
                             if part is None or (isinstance(part, (int, float)) and not isinstance(part, bool))}
        elif key == "has_free_slot":
            kept[key] = bool(value)
        elif isinstance(value, (int, float)) and not isinstance(value, bool):
            kept[key] = value
    return kept


def job_quality(quality: dict | None) -> dict:
    """What quality_json keeps of what the page sent: QUALITY_KEYS, lists as lists, and no more."""
    kept = {}
    for key in QUALITY_KEYS:
        value = (quality or {}).get(key)
        if key == "variable_bitrate":
            if value is not None:
                kept[key] = bool(value)
        elif isinstance(value, list):
            kept[key] = list(value)
    return kept

#? how many runners-up a job keeps - enough to get past a run of offline peers, not the whole list
MAX_ALTERNATIVES = 10

#? queued/downloading/complete are phase 2. organizing/organized land with the organizer.
OPEN_STATUSES = ("queued", "downloading")
#? what "clear finished" is allowed to delete - anything still moving is excluded
CLEARABLE_STATUSES = ("complete", "organized", "failed", "cancelled")
#? what "try the next peer" can start again - anything still moving is left to finish
RETRYABLE_STATUSES = ("failed", "cancelled")
#? (2.1.45) what a cancel never touches: a download that finished - on its way into the library, or there. Marking one
#? `cancelled` would cancel a filing half-way or call a filed album cancelled (its Done row turned Needs attention);
#? anything filed stays, as cancel_job always said. routes/download.py cancel_job refuses them.
FINISHED_STATUSES = ("complete", "organizing", "organized")

#? How long a job in `organizing` still counts as on its way into the library (step 2). A job a
#? stop caught mid-filing is settled when the poller starts (poller.settle_interrupted_filing,
#? 1.1.3), so this bound is the SECOND guard: should that ever miss one, a job stranded there must
#? not block its release for ever. An hour is far longer than any filing takes.
FILING_IN_FLIGHT_SECONDS = 3600

#? ...and a job `complete` with no error, which is the moment between the last file arriving and
#? the poller moving it to `organizing` - the same pass, so seconds. Any older, and it finished
#? while organizing was off and nothing will ever file it: the poller organizes a job only at the
#? moment it completes. Counting that one "on its way" for an hour, once organizing was turned
#? on, blocked the pressing with nothing to cancel (step 2 review).
COMPLETE_IN_FLIGHT_SECONDS = 120

#? what a store_album row can be; everything but `present` is a tombstone
STORE_ALBUM_STATES = ("present", "missing", "deleted", "merged")

#? the columns an album's scan decides - compared by index_reconcile to skip unchanged rows
_INDEX_FIELDS = ("release_mbid", "release_group_mbid", "artist", "album", "year", "edition",
                 "track_count", "formats")


def _now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def _index_fields(album: dict) -> dict:
    """What store_album holds of a scan album (library.read_album_dir's shape)."""
    return {
        #? '' is how the scan says "untagged"; NULL in the index, so `IS` compares two alike
        "release_mbid": (album.get("release_mbid") or "").strip() or None,
        "release_group_mbid": (album.get("release_group_mbid") or "").strip() or None,
        "artist": album.get("artist") or "",
        "album": album.get("album") or "",
        "year": album.get("year") or "",
        "edition": album.get("edition") or "",
        "track_count": int(album.get("track_count") or 0),
        "formats": json.dumps(sorted(album.get("formats") or [])),
    }


def _index_row(row: sqlite3.Row) -> dict:
    entry = dict(row)
    try:
        entry["formats"] = json.loads(entry.get("formats") or "[]")
    except (TypeError, ValueError):
        entry["formats"] = []
    return entry


def pair_moved(found: list[str], missing: list[tuple[int, str]]) -> dict[str, int]:
    """
    Which newly found folders of ONE release are which `missing` rows of it - {path: row id} -
    for a move made outside deadwax. Only unambiguous pairs: one of each; or else, one of each
    under the same folder name, which is what a renamed ARTIST folder leaves every album with.
    Two discs of a set, or two copies, moved together otherwise swapped ids (step 2 review).
    """
    if len(found) == 1 and len(missing) == 1:
        return {found[0]: missing[0][0]}
    new_by_name: dict[str, list[str]] = {}
    for path in found:
        new_by_name.setdefault(Path(path).name, []).append(path)
    old_by_name: dict[str, list[int]] = {}
    for row_id, path in missing:
        old_by_name.setdefault(Path(path).name, []).append(row_id)
    return {
        paths[0]: old_by_name[name][0]
        for name, paths in new_by_name.items()
        if len(paths) == 1 and len(old_by_name.get(name, ())) == 1
    }


def _recent(stamp: str | None, seconds: int, at: datetime) -> bool:
    """Whether an ISO timestamp is within `seconds` before `at` - never for one nobody can read."""
    try:
        when = datetime.fromisoformat(stamp or "")
    except ValueError:
        #? a timestamp nobody can read can't prove the job is still moving
        return False
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    return when >= at - timedelta(seconds=seconds)


def still_coming(job: dict, filing: bool = True, now: datetime | None = None,
                 retry_pending: frozenset[int] = frozenset()) -> bool:
    """
    Whether this download is still on its way into the library - "downloading now", every state in
    between counted (2.0.0-player.49): queued or downloading; `complete` with no error within
    COMPLETE_IN_FLIGHT_SECONDS while organizing is on (`filing` - the moment before the poller files
    it); `organizing` with no error within FILING_IN_FLIGHT_SECONDS; and `failed` while the poller is
    moving it to its next peer (`retry_pending`, store_index's - AUTO_RETRY_PEER). What a Find stops
    at, /enqueue joins and the join route takes.
    """
    status = job.get("status")
    if status in OPEN_STATUSES:
        return True
    if status == "failed":
        return job.get("id") in retry_pending
    if status == "organizing" or (status == "complete" and filing):
        #? filing that stopped with an error has stopped - see _organize_if_enabled
        bound = FILING_IN_FLIGHT_SECONDS if status == "organizing" else COMPLETE_IN_FLIGHT_SECONDS
        return not job.get("error") and _recent(job.get("updated_at"), bound, now or datetime.now(timezone.utc))
    return False


class JobStore:
    def __init__(self, path: str | None = None):
        self.path = path or Config.DB_PATH
        self.available = False

    def init(self) -> None:
        """
        Prepare the database. A failure here is logged loudly but does NOT raise: downloads
        are still perfectly usable without job tracking, and taking the whole app down
        because a volume wasn't mounted would be a worse outcome than degrading.
        """
        try:
            Path(self.path).parent.mkdir(parents=True, exist_ok=True)

            with self._connect() as connection:
                #? (2.0.0-player.49) whether this database already knew who asked for each download
                had_requests = connection.execute(
                    "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'job_requests'").fetchone() is not None
                #? (2.0.0-player.51) whether it already knew which roots the store index was filled from
                had_scanned = connection.execute(
                    "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'store_index_scanned'").fetchone() is not None
                connection.executescript(SCHEMA)
                #? CREATE TABLE IF NOT EXISTS never alters a table that is already there, so a
                #? column added since a database was made has to be added to it by hand
                existing = {row["name"] for row in connection.execute("PRAGMA table_info(jobs)")}
                for column, definition in JOB_COLUMNS.items():
                    if column not in existing:
                        connection.execute(f"ALTER TABLE jobs ADD COLUMN {column} {definition}")
                had_sessions = {row["name"] for row in connection.execute("PRAGMA table_info(sessions)")}
                for column, definition in SESSION_COLUMNS.items():
                    if column not in had_sessions:
                        connection.execute(f"ALTER TABLE sessions ADD COLUMN {column} {definition}")
                if "admin" not in had_sessions:
                    #? (2.0.0-player.61) Once, as the role column is made: every session is due for the re-check,
                    #? so its first pass (a minute after the start) reads everyone's Navidrome admin flag -
                    #? otherwise a session from before would read not-admin for up to its next check, ~6 minutes
                    connection.execute("UPDATE sessions SET checked_at = 0")
                    _rename_break_glass(connection)
                if not had_requests:
                    #? Once, as the table is made: every download from before belongs to `local`, the one
                    #? user there was - asked for when it was made - and the first admin to sign in takes
                    #? them over with the rest of what local saved (adopt_local).
                    connection.execute(
                        "INSERT OR IGNORE INTO job_requests (job_id, user, requested_at) "
                        "SELECT id, ?, created_at FROM jobs", (LOCAL_USER,))
                if not had_scanned:
                    #? Once, as the table is made: a store index from before (2.0.0-player.7 to .50) was filled
                    #? from scans - every root it holds counts as scanned, so an upgrade seeds the first admin
                    #? at their sign-in rather than waiting for a scan
                    connection.execute(
                        "INSERT OR IGNORE INTO store_index_scanned (root, scanned_at) "
                        "SELECT DISTINCT root, ? FROM store_album", (_now(),))

            self.available = True
            logger.info(f"job store ready at {self.path}")

        except Exception as e:
            self.available = False
            logger.error(
                f"could not open the job store at {self.path}, downloads will still work "
                f"but wont be tracked ({e})",
                extra={"frontend": True, "src": "slskd"},
            )

    def _connect(self) -> sqlite3.Connection:
        connection = sqlite3.connect(self.path, timeout=10)
        connection.row_factory = sqlite3.Row
        return connection

    @staticmethod
    def _row_to_job(row: sqlite3.Row) -> dict:
        job = dict(row)
        if "release_json" in job:  # list_jobs() leaves it out
            job["release"] = json.loads(job.pop("release_json"))
        job["files"] = json.loads(job.pop("files_json"))
        job["alternatives"] = json.loads(job.pop("alternatives_json", None) or "[]")
        job["tried"] = json.loads(job.pop("tried_json", None) or "[]")
        if "quality_json" in job:
            job["quality"] = json.loads(job.pop("quality_json") or "{}")
        if "source_json" in job:
            job["source"] = json.loads(job.pop("source_json") or "{}")
        if "notice_json" in job:
            job["notice"] = json.loads(job.pop("notice_json") or "null")
        if "replaces_json" in job:
            job["replaces"] = json.loads(job.pop("replaces_json") or "null")
        if "requesters_json" in job:  # list_jobs() only
            job["requesters"] = json.loads(job.pop("requesters_json") or "[]")
        return job

    # sqlite3 is blocking, so every call hops to a worker thread to keep the loop free.

    async def create_job(self, username: str, directory: str, files: list[dict], release: dict,
                         alternatives: list[dict] | None = None, user: str = LOCAL_USER,
                         quality: dict | None = None, source: dict | None = None,
                         replaces: dict | None = None) -> int | None:
        """
        Record a download slskd has accepted, and who asked for it (`user` - 2.0.0-player.49), in one
        transaction: a job nobody asked for would be in nobody's list. `username` is the PEER. `source` is the
        rest of what its candidate showed (job_source - damaged downloads). `replaces` (F4): the album this copy
        is fetched to replace, and its songs as they were at the ask (replaces_json).
        """
        if not self.available:
            return None

        def write():
            now = _now()
            with self._connect() as connection:
                cursor = connection.execute(
                    """
                    INSERT INTO jobs (release_mbid, artist, album, year, username, directory,
                                      release_json, files_json, status, created_at, updated_at,
                                      alternatives_json, tried_json, quality_json, source_json, replaces_json)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'queued', ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        release.get("release_mbid"),
                        release.get("artist"),
                        release.get("album"),
                        release.get("year"),
                        username,
                        directory,
                        json.dumps(release),
                        json.dumps(files),
                        now,
                        now,
                        json.dumps((alternatives or [])[:MAX_ALTERNATIVES]),
                        json.dumps([{"username": username, "directory": directory}]),
                        json.dumps(job_quality(quality)),
                        json.dumps(job_source(source)),
                        None if replaces is None else json.dumps(replaces),
                    ),
                )
                connection.execute("INSERT INTO job_requests (job_id, user, requested_at) VALUES (?, ?, ?)",
                                   (cursor.lastrowid, user, now))
                return cursor.lastrowid

        try:
            return await asyncio.to_thread(write)

        except Exception:
            logger.error("failed to record the download job", extra={"frontend": True, "src": "slskd"})
            return None

    async def list_jobs(self, limit: int = 50, user: str | None = None, everyone: bool = False,
                        not_filed: tuple[str, ...] = ()) -> list[dict]:
        """
        The newest jobs as the downloads panel polls them - twice a second while it's open.

        Without the stored release, and with the runners-up cut down to their usernames - and read
        at all only for a job "try the next peer" can restart, the one place the panel counts
        them (v0.9.24). Fifty jobs used to decode 1.4 MB of JSON a poll, nearly all of it the
        runners-up's file lists; even having SQLite pull out just the usernames cost 3ms, for
        rows that mostly finished long ago. get_job() has the whole row. (Damaged downloads, 27 Nov: every row
        also has its quality, source and notice, small objects; /jobs' next source reads the one runner-up it
        describes by itself - next_source_inputs.) (F4: a download replacing a copy also has `replaces`, less its
        two snapshots and its files, and its runners-up's names whatever its status - "Try another source" is
        offered on a copy that is held.)

        The app's Requests tab (2.0.0-player.12) also wants the release GROUP and the edition a
        row names ("Dummy · 2014 vinyl"). Both are read out of the stored release by SQLite, as
        the usernames are - never decoded here: the edition is the one set by hand, else
        MusicBrainz's disambiguation, a blank being none. A row whose release isn't valid JSON
        gives neither, rather than failing the whole poll.

        Per person (2.0.0-player.49): with a `user`, only the downloads they're waiting for - an
        active request of theirs (ACTIVE_REQUEST: asked, not left, not cleared) - or, `everyone` (an
        admin), every download but those they cleared from their own list; each row then also has
        `requesters`, everyone whose request on it is active, in the order they asked. Without a
        user, every download, as before.

        `not_filed` (2.0.0-player.51, passed with logins on only - poller.NOT_FILED_PATTERNS): LIKE
        patterns of a `complete` row's error that "try the next peer" can restart too - one nothing
        of could be filed - so its runners-up are read as well. Only those: a dry run, an "already
        in the store", a partly filed one keep '[]', as every finished row did (review: reading them
        all doubled the poll's cost). The patterns may match a little more than poller.retryable,
        never less; that decides.
        """
        if not self.available:
            return []

        if user is None:
            where, params = "", ()
        elif everyone:
            where = "WHERE NOT EXISTS (SELECT 1 FROM job_requests h WHERE h.job_id = jobs.id AND h.user = ? AND h.hidden_at IS NOT NULL)"
            params = (user,)
        else:
            where = f"WHERE EXISTS (SELECT 1 FROM job_requests r WHERE r.job_id = jobs.id AND r.user = ? AND {ACTIVE_REQUEST})"
            params = (user,)
        not_filed = tuple(not_filed)
        not_filed_sql = (
            " OR (status = 'complete' AND (" + " OR ".join("error LIKE ?" for _ in not_filed) + "))" if not_filed else ""
        )
        requesters = (
            f""", (SELECT json_group_array(user) FROM (SELECT r.user FROM job_requests r
                     WHERE r.job_id = jobs.id AND {ACTIVE_REQUEST} ORDER BY r.requested_at, r.rowid)) AS requesters_json"""
            if user is not None else ""
        )

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    """
                    SELECT id, release_mbid, artist, album, year, username, directory, files_json,
                           status, error, created_at, updated_at, tried_json, library_grant, album_id,
                           quality_json, source_json, notice_json, checking,
                           CASE WHEN json_valid(replaces_json) THEN
                               json_remove(replaces_json, '$.old', '$.new', '$.files')
                           END AS replaces_json,
                           CASE WHEN json_valid(release_json) THEN
                               json_extract(release_json, '$.release_group_mbid')
                           END AS release_group_mbid,
                           CASE WHEN json_valid(release_json) THEN
                               COALESCE(NULLIF(TRIM(json_extract(release_json, '$.edition_label')), ''),
                                        NULLIF(TRIM(json_extract(release_json, '$.disambiguation')), ''))
                           END AS edition,
                           CASE WHEN json_valid(release_json) THEN
                               json_extract(release_json, '$.manual')
                           END AS manual,
                           CASE WHEN status IN ({retryable}){not_filed} OR replaces_json IS NOT NULL THEN
                               (SELECT json_group_array(json_object('username', json_extract(value, '$.username')))
                                  FROM json_each(alternatives_json))
                           ELSE '[]' END AS alternatives_json{requesters}
                      FROM jobs {where} ORDER BY id DESC LIMIT ?
                    """.format(retryable=", ".join("?" * len(RETRYABLE_STATUSES)), requesters=requesters, where=where,
                               not_filed=not_filed_sql),
                    (*RETRYABLE_STATUSES, *not_filed, *params, limit),
                ).fetchall()
                return [self._row_to_job(r) for r in rows]

        try:
            return await asyncio.to_thread(read)

        except Exception:
            logger.error("failed to read download jobs")
            return []

    async def open_jobs(self) -> list[dict]:
        """Jobs the poller still cares about."""
        if not self.available:
            return []

        def read():
            placeholders = ",".join("?" for _ in OPEN_STATUSES)
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT * FROM jobs WHERE status IN ({placeholders}) ORDER BY id",
                    OPEN_STATUSES,
                ).fetchall()
                return [self._row_to_job(r) for r in rows]

        try:
            return await asyncio.to_thread(read)

        except Exception:
            logger.error("failed to read open download jobs")
            return []

    async def move_to_peer(self, job_id: int, username: str, directory: str, files: list[dict],
                           tried: list[dict], quality: dict | None = None, source: dict | None = None) -> bool:
        """
        Point a job at another peer's folder and start it again, recording where it has been.

        The same job rather than a new one: it is the same album, it keeps its place in the
        list, and "try the next peer" should read as the download carrying on, not as a second
        download appearing beside a dead one - for everyone who asked for it (2.0.0-player.49: its
        requests are the job's, and stay; a requester who had cleared it is left withdrawn, and an
        admin's clearing of it from their list is undone, since it is on its way again). `quality` is the new folder's (job_quality); None keeps what the job
        had - the same peer asked again - and `source` the same of the rest of its candidate (job_source). A notice
        is about an attempt, so any move clears it (damaged downloads: the refusal sets its own after the move).
        """
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    """
                    UPDATE jobs SET username = ?, directory = ?, files_json = ?, tried_json = ?,
                                    status = 'queued', error = NULL, updated_at = ?,
                                    quality_json = COALESCE(?, quality_json),
                                    source_json = COALESCE(?, source_json), notice_json = NULL
                    WHERE id = ?
                    """,
                    (username, directory, json.dumps(files), json.dumps(tried), _now(),
                     None if quality is None else json.dumps(job_quality(quality)),
                     None if source is None else json.dumps(job_source(source)), job_id),
                )
                #? (2.0.0-player.49) on its way again. A requester who had cleared it from their list had
                #? given up on it: their request becomes a withdrawn one (left), so it stays out of a
                #? user's list - and an admin, who sees everyone's but what they hid, sees it again, as
                #? an admin who never asked does (whose clearing is a row that is no request, deleted).
                connection.execute(
                    "UPDATE job_requests SET left_at = COALESCE(left_at, hidden_at), hidden_at = NULL "
                    "WHERE job_id = ? AND requested_at IS NOT NULL AND hidden_at IS NOT NULL", (job_id,))
                connection.execute("DELETE FROM job_requests WHERE job_id = ? AND requested_at IS NULL", (job_id,))

        try:
            await asyncio.to_thread(write)
            return True

        except Exception:
            logger.error(f"failed to move job {job_id} to {username}")
            return False

    async def record_tried(self, job_id: int, tried: list[dict]) -> None:
        """Remember peers a retry asked and was refused by, so the next retry skips them."""
        if not self.available:
            return

        def write():
            with self._connect() as connection:
                connection.execute("UPDATE jobs SET tried_json = ?, updated_at = ? WHERE id = ?",
                                   (json.dumps(tried), _now(), job_id))

        try:
            await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record the peers tried for job {job_id}")

    async def set_notice(self, job_id: int, notice: dict | None) -> None:
        """(damaged downloads) What a listener is told happened to the download (notice_json), or None for nothing.
        Leaves updated_at alone: it says when the status last moved."""
        if not self.available:
            return

        def write():
            with self._connect() as connection:
                connection.execute("UPDATE jobs SET notice_json = ? WHERE id = ?",
                                   (None if notice is None else json.dumps(notice), job_id))

        try:
            await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record what happened to job {job_id}")

    async def refuse_copy(self, job_id: int, error: str, tried: list[dict], notice: dict | None,
                          refused: list[tuple[str, int, int]], username: str | None,
                          copy_refused: tuple[str | None, str] | None = None, replaces: dict | None = None,
                          status: str = "failed") -> bool:
        """
        (damaged downloads, review) A download refused as damaged, in ONE transaction: the job failed with `error`,
        its `tried` list (the refused source's entry saying why), its `notice` (`moving`: the move to the next
        source still to be made), and every file the copy left in slskd's folder in refused_files, for every job's
        filings to pass over. A stop after it finds the job as it says, and moves it on (poller.resume_moves).
        Whether it was written.

        (F4) A copy fetched to replace one already held is refused the same way, and in the same transaction:
        `copy_refused` is (the release, why) - that peer's copy_refused row, so the next ask leaves them out -
        `replaces` the job's replaces_json as it is from here, and `status` "complete" for a copy its listener
        kept theirs over, which moves nowhere.
        """
        if not self.available:
            return False

        def write() -> bool:
            now = _now()
            with self._connect() as connection:
                cursor = connection.execute(
                    "UPDATE jobs SET status = ?, error = ?, tried_json = ?, notice_json = ?, checking = 0, "
                    "replaces_json = COALESCE(?, replaces_json), updated_at = ? WHERE id = ?",
                    (status, error, json.dumps(tried), None if notice is None else json.dumps(notice),
                     None if replaces is None else json.dumps(replaces), now, job_id))
                connection.executemany(
                    "INSERT OR IGNORE INTO refused_files (path, size, mtime_ns, job_id, username, at) "
                    "VALUES (?, ?, ?, ?, ?, ?)",
                    [(str(path), int(size), int(written), job_id, username, now) for path, size, written in refused])
                if cursor.rowcount > 0 and copy_refused and copy_refused[0] and username:
                    connection.execute(
                        "INSERT OR REPLACE INTO copy_refused (release_mbid, username, why, at) VALUES (?, ?, ?, ?)",
                        (copy_refused[0], username, copy_refused[1], now))
                return cursor.rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record job {job_id}'s refused copy")
            return False

    async def replacement(self, job_id: int, replaces: dict, status: str | None = None, error: str | None = None,
                          checking: bool = False) -> bool:
        """(F4) Where a download that replaces a copy stands: its replaces_json and, with a `status`, the status,
        the error and whether it is only being checked - in one statement. Whether it was written."""
        if not self.available:
            return False

        def write() -> bool:
            moved = "" if status is None else ", status = ?, error = ?, checking = ?, updated_at = ?"
            with self._connect() as connection:
                return connection.execute(
                    f"UPDATE jobs SET replaces_json = ?{moved} WHERE id = ?",
                    (json.dumps(replaces), *(() if status is None else (status, error, int(checking), _now())),
                     job_id)).rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record where job {job_id}'s replace stands")
            return False

    async def replaced(self, job_id: int, album_id: int | None, release_mbid: str | None, username: str | None,
                       directory: str | None, old_sources: list[str], replaces: dict) -> bool:
        """
        (F4) A copy has taken an album's place, in ONE transaction: the job `organized`; the album's album_source
        rows become the one new peer's (every song is theirs now); and each of `old_sources` - who the replaced
        copy came from - is in copy_refused as `replaced`, so the next ask leaves them out. Whether written.
        """
        if not self.available:
            return False

        def write() -> bool:
            now = _now()
            with self._connect() as connection:
                if album_id is not None and username:
                    connection.execute("DELETE FROM album_source WHERE album_id = ?", (int(album_id),))
                    connection.execute(
                        "INSERT INTO album_source (album_id, username, directory, at) VALUES (?, ?, ?, ?)",
                        (int(album_id), username, directory or "", now))
                if release_mbid:
                    connection.executemany(
                        "INSERT OR REPLACE INTO copy_refused (release_mbid, username, why, at) VALUES (?, ?, 'replaced', ?)",
                        [(release_mbid, old, now) for old in old_sources if old and old != username])
                return connection.execute(
                    "UPDATE jobs SET status = 'organized', error = NULL, checking = 0, replaces_json = ?, "
                    "updated_at = ? WHERE id = ?", (json.dumps(replaces), now, job_id)).rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record that job {job_id} replaced its album")
            return False

    async def replacements_due(self) -> list[dict]:
        """(F4) Downloads whose listener answered "replace" or "finish" - `organizing`, their state `check` or
        `replace` - for the poller's next pass to check or replace (poller.resume_replacements). Oldest first."""
        if not self.available:
            return []

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    "SELECT * FROM jobs WHERE status = 'organizing' AND json_valid(replaces_json) "
                    "AND json_extract(replaces_json, '$.state') IN ('check', 'replace') ORDER BY id").fetchall()
                return [self._row_to_job(r) for r in rows]

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.error("failed to read the replaces waiting to go on")
            return []

    async def refused_files(self) -> frozenset:
        """(damaged downloads) Every refused file's identity (path, size, mtime_ns) - what every filing passes over."""
        if not self.available:
            return frozenset()

        def read():
            with self._connect() as connection:
                return frozenset((row["path"], row["size"], row["mtime_ns"]) for row in
                                 connection.execute("SELECT path, size, mtime_ns FROM refused_files"))

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.error("failed to read the refused files")
            return frozenset()

    async def forget_refused_files(self, identities) -> int:
        """(damaged downloads) Forget these refused files - gone, or no longer what was refused. How many."""
        rows = [(str(path), int(size), int(written)) for path, size, written in identities]
        if not self.available or not rows:
            return 0

        def write():
            with self._connect() as connection:
                before = connection.total_changes
                connection.executemany(
                    "DELETE FROM refused_files WHERE path = ? AND size = ? AND mtime_ns = ?", rows)
                return connection.total_changes - before

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error("failed to forget refused files")
            return 0

    async def begin_filing_check(self, job_id: int) -> bool:
        """
        (damaged downloads, review) The job `organizing` with `checking` set, in one statement: its songs are being
        checked and nothing has moved. filing_began() clears it when the filing itself starts. Whether written.
        """
        if not self.available:
            return False

        def write() -> bool:
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE jobs SET status = 'organizing', error = NULL, checking = 1, updated_at = ? WHERE id = ?",
                    (_now(), job_id)).rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to update job {job_id} to organizing")
            return False

    async def still_arriving(self, job_id: int) -> bool:
        """
        (damaged downloads, review) A finished download whose songs slskd is still moving into its folder
        (organizer.still_arriving): back to `downloading`, `checking` cleared, so the next poll finds every transfer
        done and plans it again - nothing was checked or moved. Only from `organizing`. Whether written.
        """
        if not self.available:
            return False

        def write() -> bool:
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE jobs SET status = 'downloading', error = NULL, checking = 0, updated_at = ? "
                    "WHERE id = ? AND status = 'organizing'", (_now(), job_id)).rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to put job {job_id} back to downloading")
            return False

    async def filing_began(self, job_id: int) -> None:
        """(damaged downloads, review) The check is over and the filing itself starts: `checking` cleared. Leaves
        updated_at alone - the status hasn't moved."""
        if not self.available:
            return

        def write():
            with self._connect() as connection:
                connection.execute("UPDATE jobs SET checking = 0 WHERE id = ?", (job_id,))

        try:
            await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record that job {job_id}'s filing began")

    async def jobs_moving_on(self) -> list[dict]:
        """(damaged downloads, review) Failed jobs whose move to the next source is still to be made - a refusal's
        notice still `moving` - oldest first."""
        if not self.available:
            return []

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    "SELECT * FROM jobs WHERE status = 'failed' AND notice_json IS NOT NULL AND json_valid(notice_json) "
                    "AND json_extract(notice_json, '$.moving') = 1 ORDER BY id").fetchall()
                return [self._row_to_job(r) for r in rows]

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.error("failed to read the downloads still to move on")
            return []

    async def next_source_inputs(self, job_id: int, index: int) -> dict | None:
        """
        (damaged downloads) The runner-up at `index` of a job's list, whole - files, quality and all - and the
        job's release, for /jobs' next source (src/source_compare.py scores both against it). Read by SQLite out of
        the JSON columns, so the list is never decoded whole for a row that wants one of it. None when there is no
        such runner-up, or nothing can be read.
        """
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute(
                    """
                    SELECT json_extract(alternatives_json, '$[' || ? || ']') AS alternative, release_json
                      FROM jobs WHERE id = ?
                    """, (int(index), job_id)).fetchone()
                if row is None or row["alternative"] is None:
                    return None
                alternative = json.loads(row["alternative"])
                release = json.loads(row["release_json"]) if row["release_json"] else {}
                return {"alternative": alternative if isinstance(alternative, dict) else {},
                        "release": release if isinstance(release, dict) else {}}

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.debug(f"couldn't read job {job_id}'s next source")
            return None

    async def jobs_with_status(self, statuses: tuple[str, ...]) -> list[dict]:
        """Every job in one of `statuses`, oldest first."""
        if not self.available:
            return []

        def read():
            placeholders = ",".join("?" for _ in statuses)
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT * FROM jobs WHERE status IN ({placeholders}) ORDER BY id",
                    statuses,
                ).fetchall()
                return [self._row_to_job(r) for r in rows]

        try:
            return await asyncio.to_thread(read)

        except Exception:
            logger.error(f"failed to read jobs in {statuses}")
            return []

    async def jobs_with_error(self, status: str, errors: tuple[str, ...]) -> list[dict]:
        """Every job in `status` whose error is exactly one of `errors`, oldest first (2.1.13: refile_refused)."""
        if not self.available or not errors:
            return []

        def read():
            placeholders = ",".join("?" for _ in errors)
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT * FROM jobs WHERE status = ? AND error IN ({placeholders}) ORDER BY id",
                    (status, *errors),
                ).fetchall()
                return [self._row_to_job(r) for r in rows]

        try:
            return await asyncio.to_thread(read)

        except Exception:
            logger.error(f"failed to read {status} jobs by their error")
            return []

    async def update_status(self, job_id: int, status: str, error: str | None = None,
                            unless: tuple[str, ...] = ()) -> bool:
        """The job's status (and error) written - not while it is in one of `unless`, checked in the same
        statement (2.1.45: a cancel never overwrites a filing the poller started a moment ago). Whether it was
        written."""
        if not self.available:
            return False

        def write() -> bool:
            guard = f" AND status NOT IN ({', '.join('?' * len(unless))})" if unless else ""
            with self._connect() as connection:
                cursor = connection.execute(
                    f"UPDATE jobs SET status = ?, error = ?, updated_at = ? WHERE id = ?{guard}",
                    (status, error, _now(), job_id, *unless),
                )
                return cursor.rowcount > 0

        try:
            return await asyncio.to_thread(write)

        except Exception:
            logger.error(f"failed to update job {job_id} to {status}")
            return False


    async def settle_open(self, job_id: int, status: str, error: str | None = None,
                          username: str | None = None) -> bool:
        """
        (F4, C's review M1) The poller's own verdict on a download - `complete`, `failed`, `downloading` - written
        ONLY while the job is still open (queued or downloading) and, with `username`, still coming from that
        source: both in the statement itself. A poll pass reads its jobs once and can spend minutes on one of
        them (a filing, a check, a replace), so by a later job's turn it may have been cancelled, or moved to
        another source - and its row then says so, and stays so. Whether it was written: when not, nothing is
        checked, replaced, filed or retried for it.
        """
        if not self.available:
            return False

        def write() -> bool:
            peer = " AND username = ?" if username is not None else ""
            with self._connect() as connection:
                return connection.execute(
                    f"UPDATE jobs SET status = ?, error = ?, updated_at = ? WHERE id = ? "
                    f"AND status IN ({', '.join('?' * len(OPEN_STATUSES))}){peer}",
                    (status, error, _now(), job_id, *OPEN_STATUSES, *([username] if username is not None else []))
                ).rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to update job {job_id} to {status}")
            return False

    async def delete_jobs(self, statuses: tuple[str, ...]) -> int:
        """Forget finished jobs. Only ever removes rows in the given terminal states - and who asked
        for each with it (job_requests). (F4) Never a replace that waits for an answer (REPLACE_WAITS)."""
        if not self.available:
            return 0

        def write():
            placeholders = ",".join("?" for _ in statuses)
            with self._connect() as connection:
                connection.execute(
                    f"DELETE FROM job_requests WHERE job_id IN (SELECT id FROM jobs WHERE status IN ({placeholders}) "
                    f"AND NOT COALESCE({REPLACE_WAITS}, 0))",
                    statuses,
                )
                cursor = connection.execute(
                    f"DELETE FROM jobs WHERE status IN ({placeholders}) AND NOT COALESCE({REPLACE_WAITS}, 0)", statuses
                )
                return cursor.rowcount

        try:
            return await asyncio.to_thread(write)

        except Exception:
            logger.error("failed to clear finished jobs")
            return 0

    # ===== where an album came from, and whose copies were refused (F4) ========
    #
    # album_source and copy_refused in the schema say what each is. Read only by Find another copy
    # (src/replace_copy.py); each degrades to "nothing known", which leaves nobody out - never a refusal.

    async def record_album_source(self, album_id: int | None, username: str | None, directory: str | None) -> bool:
        """(F4) This album's songs came from `username`'s `directory` - written as a filing's own step, and the
        newest word on that peer for the album. Whether it was written."""
        if not self.available or album_id is None or not username:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO album_source (album_id, username, directory, at) VALUES (?, ?, ?, ?)",
                    (int(album_id), username, directory or "", _now()))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record where album {album_id} came from")
            return False

    async def album_sources(self, album_id: int | None) -> list[dict]:
        """(F4) Everyone this album's songs were downloaded from - [{username, directory, at}], newest first."""
        if not self.available or album_id is None:
            return []

        def read():
            with self._connect() as connection:
                return [dict(row) for row in connection.execute(
                    "SELECT username, directory, at FROM album_source WHERE album_id = ? ORDER BY at DESC, username",
                    (int(album_id),))]

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.error(f"failed to read where album {album_id} came from")
            return []

    async def record_copy_refused(self, release_mbid: str | None, username: str | None, why: str) -> bool:
        """(F4) `username`'s copy of this release was refused, and `why` (a replace_copy.WHY_WORDS code) - the
        newest word on that peer's copy. Whether it was written."""
        if not self.available or not release_mbid or not username:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO copy_refused (release_mbid, username, why, at) VALUES (?, ?, ?, ?)",
                    (release_mbid, username, why, _now()))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception:
            logger.error(f"failed to record the refused copy of {release_mbid}")
            return False

    async def copies_refused(self, release_mbid: str | None) -> list[dict]:
        """(F4) The peers whose copy of this release was refused - [{username, why, at}], newest first."""
        if not self.available or not release_mbid:
            return []

        def read():
            with self._connect() as connection:
                return [dict(row) for row in connection.execute(
                    "SELECT username, why, at FROM copy_refused WHERE release_mbid = ? ORDER BY at DESC, username",
                    (release_mbid,))]

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.error(f"failed to read the refused copies of {release_mbid}")
            return []

    async def last_filed_from(self, release_mbid: str | None) -> dict | None:
        """(F4) The peer of the newest job still in the list that filed this release (`organized`) -
        {username, directory, at} - for an album filed before album_source existed. None when there is none."""
        if not self.available or not release_mbid:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute(
                    "SELECT username, directory, updated_at AS at FROM jobs WHERE release_mbid = ? "
                    "AND status = 'organized' ORDER BY updated_at DESC, id DESC LIMIT 1", (release_mbid,)).fetchone()
                return dict(row) if row is not None else None

        try:
            return await asyncio.to_thread(read)
        except Exception:
            logger.error(f"failed to read who {release_mbid} was last filed from")
            return None

    # ===== who asked for each download (2.0.0-player.49, step 4) ================
    #
    # job_requests in the schema says what each column means. Every one of these degrades as the rest
    # of the job store does: no store, nobody's request - the routes then answer as before this existed.

    async def requesters(self, job_id: int) -> list[str]:
        """Everyone whose request on this download is active (ACTIVE_REQUEST), in the order they asked."""
        if not self.available:
            return []

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT r.user FROM job_requests r WHERE r.job_id = ? AND {ACTIVE_REQUEST} "
                    f"ORDER BY r.requested_at, r.rowid", (job_id,)).fetchall()
            return [row["user"] for row in rows]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read who asked for job {job_id} ({e})")
            return []

    async def request_job(self, job_id: int, user: str) -> str | None:
        """
        `user` joins this download - asked for now, as if new: a request withdrawn or cleared before is
        asked again. 'joined' when they weren't waiting for it already, 'waiting' when they were,
        'gone' when the job's row is no longer there (cleared - deleted - since the caller read it:
        nothing is written, so no request is left pointing at nothing), None when nothing could be
        written. One IMMEDIATE transaction, so a clear deleting the job either lands before it - 'gone'
        - or waits for it, and then sees this request keeping the job.
        """
        if not self.available:
            return None

        def write():
            now = _now()
            with self._connect() as connection:
                connection.execute("BEGIN IMMEDIATE")
                if connection.execute("SELECT 1 FROM jobs WHERE id = ?", (job_id,)).fetchone() is None:
                    return "gone"
                waiting = connection.execute(
                    f"SELECT 1 FROM job_requests r WHERE r.job_id = ? AND r.user = ? AND {ACTIVE_REQUEST}",
                    (job_id, user)).fetchone() is not None
                if waiting:
                    return "waiting"
                connection.execute(
                    "INSERT INTO job_requests (job_id, user, requested_at) VALUES (?, ?, ?) "
                    "ON CONFLICT(job_id, user) DO UPDATE SET requested_at = excluded.requested_at, "
                    "left_at = NULL, hidden_at = NULL",
                    (job_id, user, now))
            return "joined"

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not record {user} joining job {job_id} ({e})", extra={"frontend": True})
            return None

    async def leave_job(self, job_id: int, user: str) -> str:
        """
        Cancel means leave: `user`'s request on this download is withdrawn - 'left' - while someone
        else's is still active; when theirs is the LAST active request it is left as it is and this
        answers 'last', for the caller to cancel the download itself (they then see it cancelled, and
        can retry it). 'none' when they have no active request on it, or nothing could be read. One
        transaction, so two last requesters leaving at once can't both see the other still waiting.
        """
        if not self.available:
            return "none"

        def write():
            with self._connect() as connection:
                connection.execute("BEGIN IMMEDIATE")
                active = [row["user"] for row in connection.execute(
                    f"SELECT r.user FROM job_requests r WHERE r.job_id = ? AND {ACTIVE_REQUEST}", (job_id,))]
                if user not in active:
                    return "none"
                if len(active) == 1:
                    return "last"
                connection.execute("UPDATE job_requests SET left_at = ? WHERE job_id = ? AND user = ?",
                                   (_now(), job_id, user))
            return "left"

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not record {user} leaving job {job_id} ({e})", extra={"frontend": True})
            return "none"

    def _finished_in_view(self, connection, user: str, everyone: bool, statuses: tuple[str, ...]) -> list[int]:
        """The finished downloads in `user`'s list (list_jobs' rule), ids only."""
        placeholders = ",".join("?" for _ in statuses)
        #? (F4) never a replace that waits for its listener's answer
        finished = f"status IN ({placeholders}) AND NOT COALESCE({REPLACE_WAITS}, 0)"
        if everyone:
            sql = (f"SELECT id FROM jobs WHERE {finished} AND NOT EXISTS (SELECT 1 FROM job_requests h "
                   f"WHERE h.job_id = jobs.id AND h.user = ? AND h.hidden_at IS NOT NULL)")
        else:
            sql = (f"SELECT id FROM jobs WHERE {finished} AND EXISTS (SELECT 1 FROM job_requests r "
                   f"WHERE r.job_id = jobs.id AND r.user = ? AND {ACTIVE_REQUEST})")
        return [row["id"] for row in connection.execute(sql, (*statuses, user))]

    @staticmethod
    def _nobody_else(connection, job_id: int, user: str) -> bool:
        """Whether no request on this job but `user`'s is active - so it goes once they clear it."""
        return connection.execute(
            f"SELECT 1 FROM job_requests r WHERE r.job_id = ? AND r.user != ? AND {ACTIVE_REQUEST}",
            (job_id, user)).fetchone() is None

    async def jobs_to_forget(self, user: str, everyone: bool = False,
                             statuses: tuple[str, ...] = CLEARABLE_STATUSES) -> list[dict]:
        """The downloads `user`'s "Clear finished" would delete outright - those nobody else is still
        waiting for - whole, so their cancelled transfers can be taken out of slskd's list first."""
        if not self.available:
            return []

        def read():
            with self._connect() as connection:
                ids = [job_id for job_id in self._finished_in_view(connection, user, everyone, statuses)
                       if self._nobody_else(connection, job_id, user)]
                rows = [connection.execute("SELECT * FROM jobs WHERE id = ?", (job_id,)).fetchone() for job_id in ids]
            return [self._row_to_job(row) for row in rows if row is not None]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not work out which downloads clearing would forget ({e})")
            return []

    async def hide_finished(self, user: str, everyone: bool = False,
                            statuses: tuple[str, ...] = CLEARABLE_STATUSES) -> tuple[int, int] | None:
        """
        "Clear finished" for `user`: every finished download in their list (list_jobs' rule, so an
        admin's - `everyone` - takes other people's too) is hidden FOR THEM, and a download is deleted
        once every request on it is hidden or withdrawn. An admin hiding a download they never asked
        for gets a row that is no request (requested_at NULL), which never keeps a job. Anything still
        moving is left alone, as before. One transaction. Returns (hidden from their list, deleted) -
        None when it couldn't be done. With logins on only: with them off there is one user, and
        routes/download.py's clear forgets every finished job (delete_jobs), as it always did.
        """
        if not self.available:
            return None

        def write():
            now = _now()
            with self._connect() as connection:
                connection.execute("BEGIN IMMEDIATE")
                ids = self._finished_in_view(connection, user, everyone, statuses)
                deleted = 0
                for job_id in ids:
                    connection.execute(
                        "INSERT INTO job_requests (job_id, user, hidden_at) VALUES (?, ?, ?) "
                        "ON CONFLICT(job_id, user) DO UPDATE SET hidden_at = excluded.hidden_at",
                        (job_id, user, now))
                    if self._nobody_else(connection, job_id, user):
                        connection.execute("DELETE FROM job_requests WHERE job_id = ?", (job_id,))
                        deleted += connection.execute("DELETE FROM jobs WHERE id = ?", (job_id,)).rowcount
            return len(ids), deleted

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not clear {user}'s finished downloads ({e})", extra={"frontend": True})
            return None

    async def get_job(self, job_id: int) -> dict | None:
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute("SELECT * FROM jobs WHERE id = ?", (job_id,)).fetchone()
                return self._row_to_job(row) if row else None

        try:
            return await asyncio.to_thread(read)

        except Exception:
            logger.error(f"failed to read job {job_id}")
            return None

    async def in_flight_job(self, release_mbid: str | None, excluding_job_id: int | None = None,
                            filing: bool = True, now: datetime | None = None,
                            covering: int = 0, retry_pending: frozenset[int] = frozenset(),
                            replacing: bool = False) -> dict | None:
        """
        The newest job still bringing this release in, or None (step 2).

        In flight is `queued` or `downloading`, or on its way into the library: `organizing`
        updated within FILING_IN_FLIGHT_SECONDS, or `complete` with no error updated within
        COMPLETE_IN_FLIGHT_SECONDS. `filing` says whether a `complete` job is going to be filed
        at all - with organizing off, `complete` is where a download ends. The short bound covers
        the rest: a job that completed while organizing was off is never filed after it is
        turned on. `excluding_job_id` is the job being retried, which is not another download of
        the release but the same one. `covering` is how many files a job must be fetching to count:
        the release's audio tracks, to ask for a job bringing the WHOLE pressing in - one for part
        of it (a lone disc folder, a 9-of-10 folder) is no reason to refuse the rest. And
        (2.0.0-player.49) a `failed` job in `retry_pending` - one the poller is moving to its next
        peer this moment (AUTO_RETRY_PEER) - is still coming: still_coming says it all. (F4) A download fetched
        to REPLACE a copy already held counts only when `replacing` asks for those too: it is never one to join
        or to stop an ordinary Find at, and always one a second download of the release is refused for.
        """
        if not self.available or not release_mbid:
            return None

        statuses = OPEN_STATUSES + ("organizing",) + (("complete",) if filing else ()) + (("failed",) if retry_pending else ())
        at = now or datetime.now(timezone.utc)

        def read():
            placeholders = ",".join("?" for _ in statuses)
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT * FROM jobs WHERE release_mbid = ? AND status IN ({placeholders}) "
                    f"AND id != ? ORDER BY id DESC",
                    (release_mbid, *statuses, excluding_job_id if excluding_job_id is not None else -1),
                ).fetchall()

            for row in rows:
                job = self._row_to_job(row)
                if len(job["files"]) < covering or (job.get("replaces") and not replacing):
                    continue
                if still_coming(job, filing=filing, now=at, retry_pending=retry_pending):
                    return job
            return None

        try:
            return await asyncio.to_thread(read)

        except Exception as e:
            logger.error(f"failed to look for a download of {release_mbid} in flight ({e})")
            return None

    async def folder_job(self, username: str, directory: str, filing: bool = True, now: datetime | None = None,
                         retry_pending: frozenset[int] = frozenset()) -> dict | None:
        """
        The newest job still bringing this very folder in from this peer, or None (3.0.21): in flight as
        in_flight_job counts it (still_coming). For a download with no release id to be known by - a manual
        search's - where the peer and the folder are all that say two asks are one.
        """
        if not self.available or not username or not directory:
            return None

        statuses = OPEN_STATUSES + ("organizing",) + (("complete",) if filing else ()) + (("failed",) if retry_pending else ())
        at = now or datetime.now(timezone.utc)

        def read():
            placeholders = ",".join("?" for _ in statuses)
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT * FROM jobs WHERE username = ? AND directory = ? AND status IN ({placeholders}) "
                    f"ORDER BY id DESC",
                    (username, directory, *statuses),
                ).fetchall()

            for row in rows:
                job = self._row_to_job(row)
                if still_coming(job, filing=filing, now=at, retry_pending=retry_pending):
                    return job
            return None

        try:
            return await asyncio.to_thread(read)

        except Exception as e:
            logger.error(f"failed to look for a download of {directory} from {username} in flight ({e})")
            return None

    # ---------------------------------------------------------------- album review
    #
    # Everything below backs the metadata queue. None of it records what is *wrong* with an
    # album - metadata_health.py works that out from the scan on every request - so a store
    # that can't be opened costs you the memory of what you ignored and nothing else.

    # ===== settings overrides =================================================

    def stored_settings(self) -> dict[str, str]:
        """
        Every stored override, as a plain dict.

        SYNCHRONOUS on purpose, unlike everything else on this class. It runs once during
        startup, before the event loop exists, so that Config can be reconciled before
        anything reads it. Making it async would mean the first request could arrive with
        the environment's values still in place.

        Returns {} on any failure - an unreadable settings table must degrade to "use the
        environment", never to a crash on boot.
        """
        if not self.available:
            return {}

        try:
            with self._connect() as connection:
                rows = connection.execute("SELECT key, value FROM settings").fetchall()

            return {row["key"]: row["value"] for row in rows}

        except Exception as e:
            logger.error(f"could not read stored settings, using the environment only ({e})")
            return {}

    async def set_setting(self, key: str, value: str) -> bool:
        """Store an override. Overwrites any existing one for that key."""
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT INTO settings (key, value, updated_at) VALUES (?, ?, ?) "
                    "ON CONFLICT(key) DO UPDATE SET value = excluded.value, "
                    "updated_at = excluded.updated_at",
                    (key, value, _now()),
                )
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not store the setting {key} ({e})", extra={"frontend": True})
            return False

    async def clear_setting(self, key: str) -> bool:
        """
        Drop an override, so the environment's value applies again.

        Deleting the row rather than writing the environment's value back is what keeps
        "revert" honest: if the compose file changes later, a reverted setting follows it,
        where a copied-back value would silently pin the old one forever.
        """
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute("DELETE FROM settings WHERE key = ?", (key,))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not clear the setting {key} ({e})", extra={"frontend": True})
            return False

    # ===== a user's own preferences (2.0.0-player.15) ===========================

    async def user_preferences(self, user: str) -> dict[str, str] | None:
        """
        Every preference `user` has set, {key: value} - or None when they can't be read (no
        store), which is not the same answer as "none set": the app seeds a user's preferences on
        its first read only when deadwax can keep them.
        """
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                rows = connection.execute("SELECT key, value FROM user_prefs WHERE user = ?", (user,)).fetchall()
            return {row["key"]: row["value"] for row in rows}

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read the preferences of {user} ({e})")
            return None

    async def set_user_preferences(self, user: str, values: dict[str, str]) -> bool:
        """Store `values` for `user`, each key overwriting what was there, in one transaction."""
        if not self.available:
            return False

        def write():
            now = _now()
            with self._connect() as connection:
                connection.executemany(
                    "INSERT INTO user_prefs (user, key, value, updated_at) VALUES (?, ?, ?, ?) "
                    "ON CONFLICT(user, key) DO UPDATE SET value = excluded.value, "
                    "updated_at = excluded.updated_at",
                    [(user, key, value, now) for key, value in values.items()],
                )
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not store the preferences of {user} ({e})", extra={"frontend": True})
            return False

    # ===== a user's pins (2.0.0-player.18) ======================================

    async def pins(self, user: str) -> list[dict] | None:
        """
        `user`'s pins, in their order - or None when they can't be read (no store), which is not the
        same answer as "nothing pinned". Each is the row as stored: src/routes/pins.py brings the
        refs up to date and finds what each opens.
        """
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT {', '.join(PIN_COLUMNS)} FROM pins WHERE user = ? ORDER BY position, created_at",
                    (user,)).fetchall()
            return [dict(row) for row in rows]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read the pins of {user} ({e})")
            return None

    async def write_pins(self, user: str, pins: list[dict]) -> bool:
        """
        `user`'s pins become exactly these, in this order - in one transaction, so a failure leaves
        the ones before. Each (kind, ref) once: the caller has said which place a pin keeps.
        """
        if not self.available:
            return False

        def write():
            now = _now()
            with self._connect() as connection:
                connection.execute("DELETE FROM pins WHERE user = ?", (user,))
                connection.executemany(
                    "INSERT INTO pins (user, kind, ref, label, sub, navidrome_id, cover, position, created_at) "
                    "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    [(user, pin["kind"], pin["ref"], pin.get("label") or "", pin.get("sub") or "",
                      pin.get("navidrome_id") or None, pin.get("cover") or None, position,
                      pin.get("created_at") or now)
                     for position, pin in enumerate(pins)],
                )
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not store the pins of {user} ({e})", extra={"frontend": True})
            return False

    async def index_follow(self, row_ids: list[int]) -> dict[int, dict | None] | None:
        """
        Each store_album row id's row as it is NOW, for a pin that keys on it: a disc folder merged
        into its release's followed along `merged_into` to the row it ended in (at most
        pins.MERGE_HOPS of them - a longer chain, or one that loops, is a broken index and answers
        None, as an id with no row does). Any other tombstone is answered as it is: a `deleted` row
        is the album gone, a `missing` one an album whose folder isn't there just now. None when the
        index couldn't be read - which is not every album gone.
        """
        if not self.available:
            return None
        if not row_ids:
            return {}

        def read():
            found: dict[int, dict | None] = {}
            with self._connect() as connection:
                for start in dict.fromkeys(row_ids):
                    row_id, seen, row = start, set(), None
                    for _hop in range(MERGE_HOPS + 1):
                        if row_id in seen:
                            row = None
                            break
                        seen.add(row_id)
                        current = connection.execute("SELECT * FROM store_album WHERE id = ?", (row_id,)).fetchone()
                        row = _index_row(current) if current is not None else None
                        if row is None or row["state"] != "merged" or row.get("merged_into") is None:
                            break
                        row_id = row["merged_into"]
                    else:
                        row = None
                    found[start] = row
            return found

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not follow pinned albums in the store index ({e})")
            return None

    async def adopt_local(self, user: str) -> tuple[int, int, int] | None:
        """
        Step 3's take-over (src/auth.py sign_in calls it on an admin's sign-in, 2.0.0-player.48 - and,
        since 2.0.0-player.49, the first request of an admin already signed in after a start, as
        adopt_local_now): what `local` saved while logins were off - its pins and its preferences, and
        (2.0.0-player.49) its requests, every download made before logins - becomes `user`'s, the first
        admin to sign in, and `local` is left with nothing. What `user` has already set wins: a preference they chose is kept over local's,
        and a pin they already have keeps its place; local's other pins come after theirs, in local's
        order, while Home holds them (pins.PINS_MAX); a download they already have a row on keeps theirs.
        One transaction: all of it moves or none.
        Returns (pins taken, preferences taken, requests taken) - None when it couldn't be done - and
        adopting into `local` itself takes nothing.
        """
        if not self.available:
            return None
        if not user or user == LOCAL_USER:
            return 0, 0, 0
        try:
            return await asyncio.to_thread(self.adopt_local_now, user)
        except Exception as e:
            logger.error(f"could not hand what {LOCAL_USER} saved to {user} ({e})", extra={"frontend": True})
            return None

    def local_has_anything(self) -> bool:
        """Whether `local` has anything an admin's take-over would move - pins, preferences, requests, its library or
        (2.1.14) the songs played while logins were off.
        SYNCHRONOUS (src/auth.py's first-admin check runs in FastAPI's thread pool); raises on an error."""
        with self._connect() as connection:
            return any(connection.execute(f"SELECT 1 FROM {table} WHERE user = ? LIMIT 1", (LOCAL_USER,)).fetchone()
                       for table in ("job_requests", "pins", "user_prefs", "library_membership", "play_history"))

    def adopt_local_now(self, user: str) -> tuple[int, int, int]:
        """adopt_local's write, SYNCHRONOUS - for src/auth.py's first admin seen after a start, which runs
        in FastAPI's thread pool. Raises on a database error; `local` or no user takes nothing."""
        if not user or user == LOCAL_USER:
            return 0, 0, 0

        def write():
            with self._connect() as connection:
                connection.execute("BEGIN IMMEDIATE")
                preferences = connection.execute(
                    "INSERT OR IGNORE INTO user_prefs (user, key, value, updated_at) "
                    "SELECT ?, key, value, updated_at FROM user_prefs WHERE user = ?",
                    (user, LOCAL_USER)).rowcount
                connection.execute("DELETE FROM user_prefs WHERE user = ?", (LOCAL_USER,))

                theirs = connection.execute("SELECT COUNT(*) FROM pins WHERE user = ?", (user,)).fetchone()[0]
                local_pins = connection.execute(
                    f"SELECT {', '.join(PIN_COLUMNS)} FROM pins WHERE user = ? ORDER BY position, created_at",
                    (LOCAL_USER,)).fetchall()
                taken = 0
                for pin in local_pins:
                    if theirs + taken >= PINS_MAX:
                        break
                    taken += connection.execute(
                        "INSERT OR IGNORE INTO pins (user, kind, ref, label, sub, navidrome_id, cover, position, created_at) "
                        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                        (user, pin["kind"], pin["ref"], pin["label"], pin["sub"], pin["navidrome_id"], pin["cover"],
                         theirs + taken, pin["created_at"])).rowcount
                connection.execute("DELETE FROM pins WHERE user = ?", (LOCAL_USER,))

                requests = connection.execute(
                    "INSERT OR IGNORE INTO job_requests (job_id, user, requested_at, left_at, hidden_at) "
                    "SELECT job_id, ?, requested_at, left_at, hidden_at FROM job_requests WHERE user = ?",
                    (user, LOCAL_USER)).rowcount
                connection.execute("DELETE FROM job_requests WHERE user = ?", (LOCAL_USER,))

                #? (2.0.0-player.51) local's library - the albums filed while logins were off, kept
                #? silently - becomes theirs too, an entry they already have keeping theirs; not counted
                #? (the three above are what is said), and never "new": it is no news to them
                connection.execute(
                    "INSERT OR IGNORE INTO library_membership (user, album_id, added_at, how, state, incomplete, "
                    "navidrome_id, starred_at, removed_at, removed_why, seen_at, attempts, next_try, problem, updated_at) "
                    "SELECT ?, album_id, added_at, how, state, incomplete, navidrome_id, starred_at, removed_at, "
                    "removed_why, COALESCE(seen_at, ?), 0, NULL, NULL, ? FROM library_membership WHERE user = ?",
                    (user, _now(), _now(), LOCAL_USER))
                connection.execute("DELETE FROM library_membership WHERE user = ?", (LOCAL_USER,))

                #? (2.1.14) and the songs played while logins were off - deadwax's own, like the pins (unlike the
                #? play queue, which mirrors the shared Navidrome account's): a start they already have keeps theirs;
                #? not counted, as the library isn't
                connection.execute(
                    f"INSERT OR IGNORE INTO play_history (user, {', '.join(PLAY_HISTORY_COLUMNS)}) "
                    f"SELECT ?, {', '.join(PLAY_HISTORY_COLUMNS)} FROM play_history WHERE user = ?", (user, LOCAL_USER))
                connection.execute("DELETE FROM play_history WHERE user = ?", (LOCAL_USER,))
            return taken, preferences, requests

        return write()

    # ===== who is signed in (2.0.0-player.48) ===================================
    #
    # SYNCHRONOUS, all of them, like stored_settings: src/users.py's current_user is a sync FastAPI
    # dependency, which FastAPI runs in its thread pool, and it reads a session from there; the
    # async callers (the sign-in route, the re-check) hop to a thread to call them. Each RAISES on
    # a database error rather than degrading: a session that can't be read must answer 503, never
    # "signed out" and never "signed in" (fail closed - src/auth.py says which).

    def create_session(self, id_hash: str, user: str, credential: str, now: float, expires_at: float,
                       admin: bool = False, navidrome_id: str | None = None) -> None:
        with self._connect() as connection:
            connection.execute(
                "INSERT INTO sessions (id_hash, user, credential, created_at, last_seen, expires_at, checked_at, "
                "admin, navidrome_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (id_hash, user, credential, now, now, expires_at, now, 1 if admin else 0, navidrome_id))

    def set_user_admin(self, user: str, admin: bool) -> None:
        """(2.0.0-player.61) Navidrome's admin flag for every session of `user` - so they all agree."""
        with self._connect() as connection:
            connection.execute("UPDATE sessions SET admin = ? WHERE user = ?", (1 if admin else 0, user))

    def session_keys(self, user: str) -> list[str]:
        """(2.0.0-player.61) The id hashes of every session of `user`."""
        with self._connect() as connection:
            return [row["id_hash"] for row in connection.execute("SELECT id_hash FROM sessions WHERE user = ?", (user,))]

    def delete_user_sessions(self, user: str) -> None:
        with self._connect() as connection:
            connection.execute("DELETE FROM sessions WHERE user = ?", (user,))

    def heal_session_ids(self, user: str, navidrome_id: str, made_at: float) -> list[str]:
        """(2.0.0-player.61) Sessions of `user` whose sign-in couldn't read their account's id given it, from an
        admin's People list - only those begun at or after `made_at`, when that account was made (epoch seconds):
        a session from before is an earlier account's of the same name, removed and made again since, and is
        never given the new one's id (review). The id hashes healed."""
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            keys = [row["id_hash"] for row in connection.execute(
                "SELECT id_hash FROM sessions WHERE user = ? AND navidrome_id IS NULL AND created_at >= ?",
                (user, made_at))]
            connection.executemany("UPDATE sessions SET navidrome_id = ? WHERE id_hash = ?",
                                   [(navidrome_id, key) for key in keys])
        return keys

    def session(self, id_hash: str) -> dict | None:
        """The session with this id hash as stored, or None when there is none."""
        with self._connect() as connection:
            row = connection.execute("SELECT * FROM sessions WHERE id_hash = ?", (id_hash,)).fetchone()
        return dict(row) if row is not None else None

    def touch_session(self, id_hash: str, now: float, expires_at: float) -> None:
        with self._connect() as connection:
            connection.execute("UPDATE sessions SET last_seen = ?, expires_at = ? WHERE id_hash = ?",
                               (now, expires_at, id_hash))

    def session_checked(self, id_hash: str, now: float) -> None:
        with self._connect() as connection:
            connection.execute("UPDATE sessions SET checked_at = ? WHERE id_hash = ?", (now, id_hash))

    def delete_session(self, id_hash: str) -> None:
        with self._connect() as connection:
            connection.execute("DELETE FROM sessions WHERE id_hash = ?", (id_hash,))

    def sessions_due(self, checked_before: float, now: float) -> list[dict]:
        """Every live session Navidrome hasn't vouched for since `checked_before`, oldest check first."""
        with self._connect() as connection:
            rows = connection.execute(
                "SELECT * FROM sessions WHERE checked_at < ? AND expires_at > ? ORDER BY checked_at",
                (checked_before, now)).fetchall()
        return [dict(row) for row in rows]

    def delete_expired_sessions(self, now: float) -> list[str]:
        """Forget every session past its expiry; the id hashes forgotten."""
        with self._connect() as connection:
            gone = [row["id_hash"] for row in connection.execute(
                "SELECT id_hash FROM sessions WHERE expires_at <= ?", (now,)).fetchall()]
            connection.execute("DELETE FROM sessions WHERE expires_at <= ?", (now,))
        return gone

    async def record_albums_seen(self, albums: list[dict], source: str = "scan") -> int:
        """
        Note that these albums exist, without disturbing anything already recorded.

        `INSERT OR IGNORE` is doing real work here rather than being defensive: `first_seen`
        has to mean the first time, and `source` has to keep saying 'import' for an album
        deadwax filed even though every later scan sees it too. An album's row is written
        once and then only ever updated by an explicit action of the user's.

        `albums` are dicts carrying at least `path`; `artist` and `album` are stored purely so
        the badge can name what's waiting without a scan.
        """
        if not self.available or not albums:
            return 0

        rows = [
            (album["path"], album.get("artist") or "", album.get("album") or "", source, _now())
            for album in albums
            if album.get("path")
        ]

        def write():
            with self._connect() as connection:
                cursor = connection.executemany(
                    """
                    INSERT OR IGNORE INTO album_review
                        (album_path, artist, album, source, first_seen)
                    VALUES (?, ?, ?, ?, ?)
                    """,
                    rows,
                )
                return cursor.rowcount

        try:
            return await asyncio.to_thread(write)

        except Exception as e:
            logger.error(f"failed to record albums for review: {e}")
            return 0

    async def album_seen(self, album_paths: list[str]) -> dict[str, dict]:
        """
        When each of these albums was first seen, and whether deadwax filed it - `first_seen` and
        `source` of their review rows, keyed on the path. An album never recorded is left out.

        For a few folders at a time (the id bridge's rows of one album, 2.0.0-player.44 - an album
        page's Properties), where album_reviews() would read every album in the library.
        """
        paths = [path for path in dict.fromkeys(album_paths) if path]
        if not self.available or not paths:
            return {}

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    f"SELECT album_path, source, first_seen FROM album_review "
                    f"WHERE album_path IN ({', '.join('?' for _ in paths)})",
                    paths,
                ).fetchall()
            return {row["album_path"]: {"first_seen": row["first_seen"], "source": row["source"]} for row in rows}

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read when albums were first seen ({e})")
            return {}

    async def album_reviews(self) -> dict[str, dict]:
        """
        Everything remembered about every album, keyed on its relative path.

        Returned whole rather than queried per album because the caller is about to decorate
        an entire library scan with it - a few hundred rows is nothing, and one read beats one
        per album by a wide margin.
        """
        if not self.available:
            return {}

        def read():
            with self._connect() as connection:
                rows = connection.execute("SELECT * FROM album_review").fetchall()

            reviews = {}
            for row in rows:
                entry = dict(row)
                try:
                    entry["ignored_issues"] = json.loads(entry["ignored_issues"] or "[]")
                except (TypeError, ValueError):
                    #? a hand-edited or truncated value must not take the whole library view
                    #? down; an unreadable ignore list simply means nothing is ignored
                    entry["ignored_issues"] = []
                reviews[entry["album_path"]] = entry

            return reviews

        try:
            return await asyncio.to_thread(read)

        except Exception as e:
            logger.error(f"failed to read album review state: {e}")
            return {}

    async def ignore_album_issues(self, album_path: str, issues: list[str]) -> bool:
        """
        Accept these issues on this album, so it drops out of the queue.

        The list is stored rather than a bare "ignored" flag, so an album that later develops
        a *different* problem comes back on its own. Also marks the album reviewed - you have
        by definition looked at it.

        (2.1.70) ADDED to what was accepted before, never written over it. A client sends the
        issues it showed as outstanding, so marking a second problem fine sent only that one -
        and the write replaced the list, which put the first problem back in the queue. Only
        `unignore_album()` takes a mark away.
        """
        if not self.available or not album_path:
            return False

        def write():
            with self._connect() as connection:
                row = connection.execute(
                    "SELECT ignored_issues FROM album_review WHERE album_path = ?", (album_path,)
                ).fetchone()
                try:
                    kept = json.loads((row["ignored_issues"] if row else None) or "[]")
                except (TypeError, ValueError):
                    #? unreadable means nothing is ignored, as album_reviews() reads it
                    kept = []
                if not isinstance(kept, list):
                    kept = []
                accepted = {code for code in kept if isinstance(code, str)} | set(issues or [])
                payload = json.dumps(sorted(accepted))
                cursor = connection.execute(
                    """
                    INSERT INTO album_review
                        (album_path, source, first_seen, reviewed_at, ignored_issues, ignored_at)
                    VALUES (?, 'scan', ?, ?, ?, ?)
                    ON CONFLICT(album_path) DO UPDATE SET
                        ignored_issues = excluded.ignored_issues,
                        ignored_at     = excluded.ignored_at,
                        reviewed_at    = excluded.reviewed_at
                    """,
                    (album_path, _now(), _now(), payload, _now()),
                )
                return cursor.rowcount > 0

        try:
            return await asyncio.to_thread(write)

        except Exception as e:
            logger.error(f"failed to ignore issues on {album_path}: {e}")
            return False

    async def unignore_album(self, album_path: str) -> bool:
        """Take an album off the ignore list, putting it back in the queue if it has issues."""
        if not self.available or not album_path:
            return False

        def write():
            with self._connect() as connection:
                cursor = connection.execute(
                    "UPDATE album_review SET ignored_issues = '[]', ignored_at = NULL "
                    "WHERE album_path = ?",
                    (album_path,),
                )
                return cursor.rowcount > 0

        try:
            return await asyncio.to_thread(write)

        except Exception as e:
            logger.error(f"failed to un-ignore {album_path}: {e}")
            return False

    async def mark_album_reviewed(self, album_path: str, new_path: str | None = None,
                                  merged: bool = False) -> bool:
        """
        Record that this album has been looked at, following it if the folder just moved.

        Called after a retag applies and when you step past an album in the queue. `new_path`
        is the retag case: the row is keyed on the path, so leaving it behind would orphan the
        history of an album that is still very much there. The destination row is cleared
        first because the primary key would otherwise reject the move - and if something *is*
        already recorded there, it describes a folder that no longer exists.

        Except after a MERGE (`merged`): a disc folder moved into its release's folder, which is
        still there and is the album now (v0.9.13). Its row - first seen, filed by deadwax or
        found, the issues you'd accepted - is that album's history, so it stays and is marked
        reviewed, and the merged-away folder's row goes with the folder (v1.1.4). Until then
        the merge replaced it with the disc folder's. With no row there, the moved row is the
        best history there is, and it moves as for a rename.
        """
        if not self.available or not album_path:
            return False

        target = new_path or album_path

        def write():
            with self._connect() as connection:
                if target != album_path and merged:
                    kept = connection.execute(
                        "UPDATE album_review SET reviewed_at = ? WHERE album_path = ?",
                        (_now(), target),
                    )
                    if kept.rowcount:
                        connection.execute(
                            "DELETE FROM album_review WHERE album_path = ?", (album_path,)
                        )
                        return True

                elif target != album_path:
                    connection.execute("DELETE FROM album_review WHERE album_path = ?", (target,))

                #? Written as move-then-insert rather than as one upsert because the two cases
                #? want different keys: an existing row must keep its first_seen and follow the
                #? album to `target`, while an album with no row at all should be recorded at
                #? where it is NOW, not at the path it has just stopped living at.
                moved = connection.execute(
                    "UPDATE album_review SET reviewed_at = ?, album_path = ? WHERE album_path = ?",
                    (_now(), target, album_path),
                )

                if moved.rowcount:
                    return True

                connection.execute(
                    "INSERT INTO album_review (album_path, source, first_seen, reviewed_at) "
                    "VALUES (?, 'scan', ?, ?)",
                    (target, _now(), _now()),
                )
                return True

        try:
            return await asyncio.to_thread(write)

        except Exception as e:
            logger.error(f"failed to mark {album_path} reviewed: {e}")
            return False

    async def forget_missing_albums(self, known_paths: set[str]) -> int:
        """
        Drop review rows for albums that are no longer in the library.

        A row is keyed on the album's path, so anything that moves a folder without going
        through the retag endpoint - a rename by hand, a delete from another tool - orphans it.
        An orphaned import row is worse than clutter: the tab badge counts it, and since the
        album isn't in the scan there is no row to put a chip on and no queue entry to step
        through. The interface ends up reporting an album that wants attention while being
        unable to name it or clear it, which is exactly the state this method exists to prevent.

        Called only after a scan that actually found albums. A library that reads as empty is
        far more often an unmounted volume than a deleted collection, and wiping every ignore
        the moment a mount goes missing would be a rotten trade for tidiness.
        """
        if not self.available or not known_paths:
            return 0

        def write():
            with self._connect() as connection:
                rows = connection.execute("SELECT album_path FROM album_review").fetchall()
                missing = [(r["album_path"],) for r in rows if r["album_path"] not in known_paths]

                if not missing:
                    return 0

                connection.executemany("DELETE FROM album_review WHERE album_path = ?", missing)
                return len(missing)

        try:
            removed = await asyncio.to_thread(write)
            if removed:
                logger.info(f"forgot {removed} review record(s) for albums no longer in the library")
            return removed

        except Exception as e:
            logger.error(f"failed to forget missing albums: {e}")
            return 0

    async def forget_album_review(self, album_path: str) -> bool:
        """
        Drop one album's review row, for an album deadwax has just deleted (v1.1.5).

        forget_missing_albums() would get to it, but only on the next full scan - and until then
        an `import` row for it went on being counted by the new-imports badge while naming an
        album that no longer exists, the exact state that method is there to end. The delete is
        the moment it is known to be gone, so it goes then. Never raises: the album is deleted
        either way, and failing to tidy its row is not a reason to report the delete as failed.
        """
        if not self.available or not album_path:
            return False

        def write():
            with self._connect() as connection:
                cursor = connection.execute(
                    "DELETE FROM album_review WHERE album_path = ?", (album_path,)
                )
                return cursor.rowcount > 0

        try:
            return await asyncio.to_thread(write)

        except Exception as e:
            logger.error(f"failed to forget the review record for {album_path}: {e}")
            return False

    async def new_import_summary(self, limit: int = 8) -> dict:
        """
        Albums deadwax filed that you haven't looked at yet.

        The one thing in the queue that can be answered without scanning the library, which is
        the whole reason the import source is recorded at all: the library is deliberately not
        read until you open its tab (a first scan reads tags off every file), so a badge that
        needed a scan would either be absent when it matters or would tax every page load.
        This is a single indexed count.
        """
        if not self.available:
            return {"count": 0, "albums": [], "tracking_enabled": False}

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    """
                    SELECT album_path, artist, album, first_seen FROM album_review
                    WHERE source = 'import' AND reviewed_at IS NULL AND ignored_at IS NULL
                    ORDER BY first_seen DESC
                    """
                ).fetchall()

            return {
                "count": len(rows),
                #? capped: this names what is waiting, it isn't a second album list
                "albums": [dict(r) for r in rows[:limit]],
                "tracking_enabled": True,
            }

        try:
            return await asyncio.to_thread(read)

        except Exception as e:
            logger.error(f"failed to count new imports: {e}")
            return {"count": 0, "albums": [], "tracking_enabled": False}

    async def record_peer_speed(self, username: str, rate: float) -> bool:
        """
        Fold one measured transfer rate into a peer's running figure.

        Never raises. This is bookkeeping hung off a download that has already finished, so a
        failure here must not colour the outcome of the job itself - the album arrived either
        way, and the poller has nothing useful to do about a write that did not land.
        """
        if not self.available or not username or rate <= 0:
            return False

        def write():
            with self._connect() as connection:
                row = connection.execute(
                    "SELECT samples, avg_bytes_sec FROM peer_speed WHERE username = ?",
                    (username,),
                ).fetchone()

                average, samples = merge_observation(
                    row["avg_bytes_sec"] if row else None,
                    row["samples"] if row else 0,
                    rate,
                )

                connection.execute(
                    """
                    INSERT INTO peer_speed
                        (username, samples, avg_bytes_sec, last_bytes_sec, last_seen)
                    VALUES (?, ?, ?, ?, ?)
                    ON CONFLICT(username) DO UPDATE SET
                        samples = excluded.samples,
                        avg_bytes_sec = excluded.avg_bytes_sec,
                        last_bytes_sec = excluded.last_bytes_sec,
                        last_seen = excluded.last_seen
                    """,
                    (username, samples, average, rate, _now()),
                )

            return True

        try:
            return await asyncio.to_thread(write)

        except Exception as e:
            logger.error(f"failed to record the speed measured from {username}: {e}")
            return False

    async def peer_speeds(self, usernames: list[str]) -> dict[str, dict]:
        """
        Measured rates for the peers named, keyed by username. Absent peers are simply absent.

        Takes the list rather than returning the whole table: a candidate list is at most a
        few dozen peers while the table grows for the life of the install, and the caller
        wants a lookup either way.

        Returns {} on any failure. A candidate row without this chip is the ordinary case -
        most peers have never been downloaded from - so a degraded read looks exactly like a
        peer nobody has met, which is the correct thing for it to look like.
        """
        if not self.available or not usernames:
            return {}

        unique = sorted(set(u for u in usernames if u))
        if not unique:
            return {}

        def read():
            placeholders = ",".join("?" * len(unique))

            with self._connect() as connection:
                rows = connection.execute(
                    f"""
                    SELECT username, samples, avg_bytes_sec, last_bytes_sec, last_seen
                    FROM peer_speed WHERE username IN ({placeholders})
                    """,
                    unique,
                ).fetchall()

            return {r["username"]: dict(r) for r in rows}

        try:
            return await asyncio.to_thread(read)

        except Exception as e:
            logger.error(f"failed to read measured peer speeds: {e}")
            return {}

    # ===== the saved library scan =============================================
    #
    # A cache, persisted. Everything here degrades to "scan from nothing", which is exactly
    # what every restart did before this existed - so no failure below is worth more than a log.

    async def load_library_cache(self, root: str, fmt: int) -> list[tuple[str, float, dict]]:
        """
        Every saved scan entry for this library root, in the current format.

        Parsed in the worker thread along with the read: a large library's JSON is tens of
        milliseconds to decode, which is too long to hold the event loop for. A row that won't
        parse is skipped rather than failing the lot.
        """
        if not self.available or not root:
            return []

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    "SELECT path, mtime, album FROM library_cache WHERE root = ? AND format = ?",
                    (root, fmt),
                ).fetchall()

            entries = []
            for row in rows:
                try:
                    entries.append((row["path"], float(row["mtime"]), json.loads(row["album"])))
                except (ValueError, TypeError):
                    continue
            return entries

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read the saved library scan, it will be rebuilt ({e})")
            return []

    async def save_library_cache(
        self,
        root: str,
        upserts: list[tuple[str, float, dict]],
        removals: list[str],
        fmt: int,
    ) -> bool:
        """Write changed scan entries and delete removed ones, in one transaction."""
        if not self.available or not root:
            return False

        def write():
            with self._connect() as connection:
                if removals:
                    connection.executemany(
                        "DELETE FROM library_cache WHERE path = ?", [(p,) for p in removals]
                    )
                if upserts:
                    connection.executemany(
                        "INSERT INTO library_cache (path, root, mtime, format, album) "
                        "VALUES (?, ?, ?, ?, ?) "
                        "ON CONFLICT(path) DO UPDATE SET root = excluded.root, "
                        "mtime = excluded.mtime, format = excluded.format, album = excluded.album",
                        [(path, root, mtime, fmt, json.dumps(album))
                         for path, mtime, album in upserts],
                    )
                #? rows an older version wrote can never be loaded again - see the schema note
                connection.execute("DELETE FROM library_cache WHERE format != ?", (fmt,))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not save the library scan ({e})")
            return False

    async def record_library_scan(
        self, root: str, scanned_at: float, scan_seconds: float, album_count: int,
    ) -> bool:
        """Note that this root was just read from disk."""
        if not self.available or not root:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT INTO library_scan (root, scanned_at, scan_seconds, album_count) "
                    "VALUES (?, ?, ?, ?) "
                    "ON CONFLICT(root) DO UPDATE SET scanned_at = excluded.scanned_at, "
                    "scan_seconds = excluded.scan_seconds, album_count = excluded.album_count",
                    (root, scanned_at, scan_seconds, album_count),
                )
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not record the library scan time ({e})")
            return False

    async def library_scan_info(self, root: str) -> dict | None:
        """When this root was last read from disk, or None if it never has been."""
        if not self.available or not root:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute(
                    "SELECT scanned_at, scan_seconds, album_count FROM library_scan WHERE root = ?",
                    (root,),
                ).fetchone()
            return dict(row) if row else None

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read the library scan time ({e})")
            return None

    # ===== the store index ====================================================
    #
    # store_album - see the schema for why it has stable ids and tombstones, and
    # src/store_index.py for the writers that keep it in step and the checks that read it.
    # Everything degrades to "nothing indexed": the index says whether a download can be
    # skipped, and a broken one must never stop a download - it only stops the skipping.

    @staticmethod
    def _index_write(connection: sqlite3.Connection, root: str, path: str, fields: dict, now: str,
                     row_id: int | None) -> int:
        """Bring `row_id` back to life at `path` with these fields - or, with no row, insert one."""
        values = [fields[name] for name in _INDEX_FIELDS]
        if row_id is not None:
            assignments = ", ".join(f"{name} = ?" for name in _INDEX_FIELDS)
            connection.execute(
                f"UPDATE store_album SET path = ?, {assignments}, state = 'present', merged_into = NULL, "
                f"gone_at = NULL, updated_at = ? WHERE id = ?",
                (path, *values, now, row_id),
            )
            return row_id
        columns = ", ".join(_INDEX_FIELDS)
        marks = ", ".join("?" for _ in _INDEX_FIELDS)
        cursor = connection.execute(
            f"INSERT INTO store_album (root, path, {columns}, state, first_seen, updated_at) "
            f"VALUES (?, ?, {marks}, 'present', ?, ?)",
            (root, path, *values, now, now),
        )
        return cursor.lastrowid

    @staticmethod
    def _missing_here(connection: sqlite3.Connection, root: str, path: str, release_mbid: str | None):
        """
        The `missing` row at this very path of this release that went LAST - the same folder,
        back. By when it went, not by id: the highest id is only the row made last, and an older
        dead copy's tombstone at the same path would otherwise take the album's id.
        """
        return connection.execute(
            "SELECT id FROM store_album WHERE root = ? AND path = ? AND state = 'missing' "
            "AND release_mbid IS ? ORDER BY gone_at DESC, id DESC LIMIT 1",
            (root, path, release_mbid),
        ).fetchone()

    @classmethod
    def _index_upsert(cls, connection: sqlite3.Connection, root: str, path: str, fields: dict, now: str) -> int:
        """
        The live row for this folder, updated - else its own `missing` row brought back (same
        path, same release) - else a new row.

        Only ever by the SAME path. A folder written by deadwax itself - filed, re-tagged,
        re-read after a rename - is that folder, and taking some other folder's row because it
        holds the same release is how a fresh download used to walk off with an unmounted
        share's id. Moves outside deadwax are paired by index_reconcile, which sees both ends.
        And only `missing`: a row deadwax deleted, or merged into another, is never brought
        back - a deleted album filed again at the same path is a new album with a new row.
        """
        live = connection.execute(
            "SELECT id FROM store_album WHERE root = ? AND path = ? AND state = 'present'", (root, path),
        ).fetchone()
        if live is not None:
            assignments = ", ".join(f"{name} = ?" for name in _INDEX_FIELDS)
            connection.execute(f"UPDATE store_album SET {assignments}, updated_at = ? WHERE id = ?",
                               (*[fields[name] for name in _INDEX_FIELDS], now, live["id"]))
            return live["id"]

        back = cls._missing_here(connection, root, path, fields["release_mbid"])
        return cls._index_write(connection, root, path, fields, now, back["id"] if back else None)

    async def index_upsert(self, root: str, album: dict) -> int | None:
        """Record one album folder (library.read_album_dir's shape). Returns its row id."""
        if not self.available or not root or not album.get("path"):
            return None

        def write():
            with self._connect() as connection:
                return self._index_upsert(connection, root, album["path"], _index_fields(album), _now())

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not index {album.get('path')} ({e})")
            return None

    async def index_reconcile(self, root: str, albums: list[dict], still_there=None,
                              since: float | None = None, not_pairable=None) -> tuple[int, int]:
        """
        Bring the index in line with a full scan: every album recorded, and every live row the
        scan didn't find marked `missing`. Returns (rows written, rows marked missing).

        Nothing is marked missing after a scan that found NO albums - an empty library is far
        more often an unmounted volume than a deleted collection, the rule forget_missing_albums
        keeps too.

        **A scan is a picture of the past.** The walk can take seconds on a NAS, and deadwax's
        own writers - filing, apply, refile, delete - don't wait for it, so by the time this runs
        a folder it listed may have been deleted or renamed, and one it didn't may have been
        filed. So `still_there(path)` (whether audio sits in that folder NOW) is asked about every
        row the scan didn't find before it is marked missing, AND about every folder the scan
        found that has no live row before it is recorded - otherwise a stale scan brings back a
        row deadwax just deleted, or leaves a live row at the old name of one it just renamed.
        `since` (when the scan began, epoch seconds) keeps it from rewriting a live row a writer
        updated after that - an apply re-tagging in place while the walk went by. Every look at
        the disk happens before the first write, so no write lock is held while it looks.

        **Moves outside deadwax** (a file manager, Picard) show as a path gone and a path found.
        A found folder first takes its own `missing` row (same path, same release). The rest are
        paired with `missing` rows of the same release only where that is unambiguous - one of
        each, or else one of each under the same folder name, which a renamed artist folder
        keeps - so the discs of a set, or two copies of a release, moved together can't swap ids.
        The rows THIS scan just marked missing are tried first, since a move is a path gone and a
        path found in the same scan; older tombstones only for what is still unpaired - otherwise
        one stale tombstone of the release made every later rename ambiguous. A folder in
        `not_pairable(path)` - one the poller is filing right now - is never paired: it is a new
        folder, whatever tombstones its release has. Anything still unpaired is a new row.

        One read and only the writes that change something: this runs after every real scan of
        the library tab, and a thousand unchanged albums should cost a comparison, not a
        thousand UPDATEs.

        **Personal libraries** (2.0.0-player.51): a scan that found albums records that the index
        knows this root (store_index_scanned), and does a seed held over until it did - the first
        admin's (seed_library_now) - in the same transaction.
        """
        if not self.available or not root:
            return 0, 0

        scanned = {album["path"]: _index_fields(album) for album in albums or [] if album.get("path")}
        #? whole seconds, as updated_at is written: a row stamped in the scan's first second
        #? counts as newer, which at worst leaves one refresh to the next scan
        began = datetime.fromtimestamp(int(since), timezone.utc) if since else None

        def newer(stamp: str | None) -> bool:
            if began is None:
                return False
            try:
                when = datetime.fromisoformat(stamp or "")
            except (TypeError, ValueError):
                return False
            return (when if when.tzinfo else when.replace(tzinfo=timezone.utc)) >= began

        def there(path: str) -> bool:
            """Whether the folder holds audio now - taken on the scan's word when nobody can look."""
            return still_there is None or bool(still_there(path))

        def write():
            now = _now()
            with self._connect() as connection:
                live = {
                    row["path"]: row for row in connection.execute(
                        "SELECT * FROM store_album WHERE root = ? AND state = 'present'", (root,))
                }
                gone = [path for path in live if path not in scanned] if scanned else []
                if still_there is not None:
                    gone = [path for path in gone if not still_there(path)]
                found = [path for path in scanned if path not in live and there(path)]

                #? The looks at the disk are done; from here this holds the write lock, so no writer
                #? can slip a live row in under it. One that did so DURING the looks is caught here:
                #? a found folder a writer has indexed meanwhile is the writer's, left alone - taking
                #? it too broke the partial unique index and rolled the whole reconcile back.
                connection.execute("BEGIN IMMEDIATE")
                if found:
                    marks = ",".join("?" for _ in found)
                    taken = {row["path"] for row in connection.execute(
                        f"SELECT path FROM store_album WHERE root = ? AND state = 'present' AND path IN ({marks})",
                        (root, *found))}
                    found = [path for path in found if path not in taken]

                connection.executemany(
                    "UPDATE store_album SET state = 'missing', gone_at = ?, updated_at = ? "
                    "WHERE root = ? AND path = ? AND state = 'present'",
                    [(now, now, root, path) for path in gone],
                )

                written = 0
                for path, row in live.items():
                    fields = scanned.get(path)
                    if fields is None or all(row[name] == fields[name] for name in _INDEX_FIELDS):
                        continue
                    if newer(row["updated_at"]):
                        continue
                    assignments = ", ".join(f"{name} = ?" for name in _INDEX_FIELDS)
                    connection.execute(f"UPDATE store_album SET {assignments}, updated_at = ? WHERE id = ?",
                                       (*[fields[name] for name in _INDEX_FIELDS], now, row["id"]))
                    written += 1

                #? the same folder back where it was
                unpaired: list[str] = []
                for path in found:
                    back = self._missing_here(connection, root, path, scanned[path]["release_mbid"])
                    if back is not None:
                        self._index_write(connection, root, path, scanned[path], now, back["id"])
                        written += 1
                    else:
                        unpaired.append(path)

                #? moved outside deadwax: paired by release, only where that is unambiguous - against
                #? what this scan just marked missing first, then older tombstones
                just_gone = {live[path]["id"] for path in gone}
                by_release: dict[str, list[str]] = {}
                for path in unpaired:
                    if scanned[path]["release_mbid"] and not (not_pairable and not_pairable(path)):
                        by_release.setdefault(scanned[path]["release_mbid"], []).append(path)
                pairs: dict[str, int] = {}
                for release_mbid, paths in by_release.items():
                    missing = [(row["id"], row["path"]) for row in connection.execute(
                        "SELECT id, path FROM store_album WHERE root = ? AND release_mbid = ? "
                        "AND state = 'missing' ORDER BY id", (root, release_mbid))]
                    recent = [entry for entry in missing if entry[0] in just_gone]
                    older = [entry for entry in missing if entry[0] not in just_gone]
                    first = pair_moved(paths, recent)
                    pairs.update(first)
                    pairs.update(pair_moved([path for path in paths if path not in first], older))

                for path in unpaired:
                    self._index_write(connection, root, path, scanned[path], now, pairs.get(path))
                    written += 1

                #? (2.0.0-player.51) the index knows this library now - and a seed held over until it did
                #? (library_seed, seed_library_now) is done for the admin it waited for, in this same
                #? transaction: what this scan found was in the store before anyone had a library
                seeded = None
                if scanned:
                    connection.execute("INSERT OR IGNORE INTO store_index_scanned (root, scanned_at) VALUES (?, ?)",
                                       (root, now))
                    waiting = connection.execute(
                        "SELECT user FROM library_seed WHERE id = 1 AND seeded_at IS NULL").fetchone()
                    if waiting is not None:
                        count = self._seed_rows(connection, waiting["user"], root, now, time.time())
                        connection.execute("UPDATE library_seed SET seeded_at = ?, albums = ? WHERE id = 1", (now, count))
                        seeded = (waiting["user"], count)
                return written, len(gone), seeded

        try:
            written, gone, seeded = await asyncio.to_thread(write)
            if written or gone:
                logger.debug(f"store index: {written} album(s) recorded, {gone} marked missing")
            if seeded is not None:
                logger.info(f"put {seeded[1]} album(s) already in the store into {seeded[0]}'s library, now the "
                            f"library has been scanned - deadwax stars each for them in Navidrome",
                            extra={"frontend": True})
                library_ledger.kick()
            return written, gone
        except Exception as e:
            logger.error(f"could not bring the store index up to date ({e})")
            return 0, 0

    @staticmethod
    def _ledger_union(connection: sqlite3.Connection, source_id: int, target_id: int, now: str) -> None:
        """
        (2.0.0-player.51) Everyone who held `source_id` holds `target_id` now - a disc folder merged into
        its release's. An entry only on the source moves; where a user has both, the one they still
        hold wins (waiting or starred over removed; starred over waiting), and the other goes. The
        new marker is kept if either was new; incomplete only if the one kept is.
        """
        rank = {"starred": 2, "waiting": 1}
        sources = connection.execute("SELECT * FROM library_membership WHERE album_id = ?", (source_id,)).fetchall()
        for entry in sources:
            there = connection.execute("SELECT * FROM library_membership WHERE user = ? AND album_id = ?",
                                       (entry["user"], target_id)).fetchone()
            if there is None:
                connection.execute("UPDATE library_membership SET album_id = ?, updated_at = ? WHERE user = ? AND album_id = ?",
                                   (target_id, now, entry["user"], source_id))
                continue
            if rank.get(entry["state"], 0) > rank.get(there["state"], 0):
                connection.execute("DELETE FROM library_membership WHERE user = ? AND album_id = ?", (entry["user"], target_id))
                connection.execute("UPDATE library_membership SET album_id = ?, updated_at = ? WHERE user = ? AND album_id = ?",
                                   (target_id, now, entry["user"], source_id))
                kept, other = entry, there
            else:
                connection.execute("DELETE FROM library_membership WHERE user = ? AND album_id = ?", (entry["user"], source_id))
                kept, other = there, entry
            if kept["seen_at"] is not None and other["seen_at"] is None and other["state"] in LIVE_STATES:
                connection.execute("UPDATE library_membership SET seen_at = NULL WHERE user = ? AND album_id = ?",
                                   (entry["user"], target_id))

    @staticmethod
    def _moving_row(connection: sqlite3.Connection, root: str, path: str):
        """
        The row a move or merge from `path` is about: its live one - or, when a Find or a scan
        marked it missing in the moment between the folder leaving and this call (the folder
        really was gone for that moment), the `missing` row there that went LAST (by gone_at, as
        _missing_here chooses - not the highest id, which may be an older album's tombstone).
        """
        return connection.execute(
            "SELECT id, state FROM store_album WHERE root = ? AND path = ? AND state IN ('present', 'missing') "
            "ORDER BY state = 'present' DESC, gone_at DESC, id DESC LIMIT 1",
            (root, path)).fetchone()

    async def index_move(self, root: str, old_path: str, new_path: str,
                         release_mbid: str | None = None) -> int | None:
        """
        The row at `old_path` lives at `new_path` now - the same row, so the same id - live again
        if a Find or scan had just marked it missing. Nothing when there is no row there at all;
        the re-index that follows adds one.

        Should the destination already have a live row of its own (something indexed the new
        folder first), that one is the newcomer: it is marked merged into the row that moved,
        which is the one with a history. Except when only a TOMBSTONE is left at the old path and
        the destination's live row carries the moving album's release (`release_mbid`; any, when
        the caller doesn't know it): then a scan landed between the move on disk and this call and
        has already paired the album there, and the tombstone may well be some older album's -
        merging the live row into it would hand the album's id to that one. Nothing is done.
        """
        if not self.available or not root or old_path == new_path:
            return None

        def write():
            now = _now()
            with self._connect() as connection:
                moving = self._moving_row(connection, root, old_path)
                if moving is None:
                    return None
                if moving["state"] != "present":
                    there = connection.execute(
                        "SELECT id, release_mbid FROM store_album WHERE root = ? AND path = ? "
                        "AND state = 'present'", (root, new_path)).fetchone()
                    if there is not None and (release_mbid is None or there["release_mbid"] == release_mbid):
                        return there["id"]
                newcomers = [row["id"] for row in connection.execute(
                    "SELECT id FROM store_album WHERE root = ? AND path = ? AND state = 'present' AND id != ?",
                    (root, new_path, moving["id"]))]
                connection.execute(
                    "UPDATE store_album SET state = 'merged', merged_into = ?, gone_at = ?, updated_at = ? "
                    "WHERE root = ? AND path = ? AND state = 'present' AND id != ?",
                    (moving["id"], now, now, root, new_path, moving["id"]))
                #? (2.0.0-player.51) whoever held the newcomer holds the album it merged into
                for newcomer in newcomers:
                    self._ledger_union(connection, newcomer, moving["id"], now)
                connection.execute(
                    "UPDATE store_album SET path = ?, state = 'present', gone_at = NULL, updated_at = ? "
                    "WHERE id = ?", (new_path, now, moving["id"]))
                return moving["id"]

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not move {old_path} in the store index ({e})")
            return None

    async def index_merge(self, root: str, source_path: str, target_path: str) -> int | None:
        """
        The folder at `source_path` was merged into the one at `target_path` - a disc folder into
        its release's (retag._merge_into). Its row becomes a `merged` tombstone pointing at the
        target's (found as index_move finds it). With no row for the target, it is a move instead.
        """
        if not self.available or not root:
            return None

        def write():
            now = _now()
            with self._connect() as connection:
                source = self._moving_row(connection, root, source_path)
                if source is None:
                    return None
                target = connection.execute(
                    "SELECT id FROM store_album WHERE root = ? AND path = ? AND state = 'present'",
                    (root, target_path)).fetchone()
                if target is None:
                    connection.execute(
                        "UPDATE store_album SET path = ?, state = 'present', gone_at = NULL, updated_at = ? "
                        "WHERE id = ?", (target_path, now, source["id"]))
                    return source["id"]
                connection.execute(
                    "UPDATE store_album SET state = 'merged', merged_into = ?, gone_at = ?, updated_at = ? "
                    "WHERE id = ?", (target["id"], now, now, source["id"]))
                #? (2.0.0-player.51) merging disc folders unions their holders, in the same transaction
                self._ledger_union(connection, source["id"], target["id"], now)
                #? (F4) and who their songs came from
                connection.execute(
                    "INSERT OR IGNORE INTO album_source (album_id, username, directory, at) "
                    "SELECT ?, username, directory, at FROM album_source WHERE album_id = ?",
                    (target["id"], source["id"]))
                return target["id"]

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not merge {source_path} in the store index ({e})")
            return None

    async def index_gone(self, root: str, path: str, state: str, by: str | None = None) -> bool:
        """
        The live row at `path` becomes a tombstone: `missing`, `deleted` or `merged`. A `deleted` one
        (deadwax deleted the album - mark_deleted) also turns every holder's library entry into a
        tombstone in the same transaction (2.0.0-player.51): "removed by the admin, request it again" -
        but `by`'s, the admin who deleted it, which is removed and put away at once ('dismissed'):
        nobody is asked to request again what they chose to delete (review). A `missing` one leaves
        them: far more often an unmounted share than an album gone.
        """
        if not self.available or not root or state not in STORE_ALBUM_STATES or state == "present":
            return False

        def write():
            now = _now()
            with self._connect() as connection:
                if state == "deleted":
                    connection.execute(
                        "UPDATE library_membership SET state = 'removed', removed_at = ?, "
                        "removed_why = CASE WHEN user IS ? THEN 'dismissed' ELSE 'deleted' END, "
                        "next_try = NULL, problem = NULL, updated_at = ? WHERE state IN ('waiting', 'starred') "
                        "AND album_id IN (SELECT id FROM store_album WHERE root = ? AND path = ? AND state = 'present')",
                        (now, by, now, root, path))
                cursor = connection.execute(
                    "UPDATE store_album SET state = ?, gone_at = ?, updated_at = ? "
                    "WHERE root = ? AND path = ? AND state = 'present'",
                    (state, now, now, root, path))
                return cursor.rowcount > 0

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"could not mark {path} {state} in the store index ({e})")
            return False

    async def _index_read(self, sql: str, params: tuple, what: str) -> list[dict]:
        if not self.available:
            return []

        def read():
            with self._connect() as connection:
                return [_index_row(row) for row in connection.execute(sql, params).fetchall()]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read {what} from the store index ({e})")
            return []

    async def index_present(self, root: str, release_mbid: str | None) -> list[dict]:
        """Every live folder indexed as this release - two or more for a set stored one per disc."""
        if not root or not release_mbid:
            return []
        return await self._index_read(
            "SELECT * FROM store_album WHERE root = ? AND release_mbid = ? AND state = 'present' ORDER BY path",
            (root, release_mbid), "a release")

    async def index_pressings(self, root: str, release_group_mbid: str | None,
                              excluding_release: str | None) -> list[dict]:
        """Every live folder of this album (release group) that is some OTHER pressing."""
        if not root or not release_group_mbid:
            return []
        return await self._index_read(
            "SELECT * FROM store_album WHERE root = ? AND release_group_mbid = ? AND state = 'present' "
            "AND COALESCE(release_mbid, '') != ? ORDER BY path",
            (root, release_group_mbid, excluding_release or ""), "an album's pressings")

    async def index_count(self, root: str) -> int:
        """How many rows the index holds for this root, tombstones included."""
        if not self.available or not root:
            return 0

        def read():
            with self._connect() as connection:
                return connection.execute("SELECT COUNT(*) FROM store_album WHERE root = ?", (root,)).fetchone()[0]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not count the store index ({e})")
            return 0

    async def index_scanned(self, root: str) -> bool:
        """(2.0.0-player.51) Whether the index has been filled from a full scan of this root at least once
        (store_index_scanned) - so what it holds is the store, not only what downloads and applies indexed.
        False when it can't be read."""
        if not self.available or not root:
            return False

        def read():
            with self._connect() as connection:
                return connection.execute("SELECT 1 FROM store_index_scanned WHERE root = ?", (root,)).fetchone() is not None

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"could not read whether the store index knows the library ({e})")
            return False

    # ===== personal libraries (2.0.0-player.51, step 5 of the multi-user plan) ===
    #
    # library_membership, user_credentials, library_flags, library_seed and store_index_scanned in the
    # schema say what each holds; src/library_ledger.py has the rules, src/stars.py the starring and the
    # sync. The async ones degrade as the rest of the store does (nothing written, nothing held); the
    # SYNCHRONOUS ones - for src/auth.py's sign-in and take-over, which run in FastAPI's thread pool - raise.

    _ENTRY = (
        "SELECT m.*, a.path AS path, a.state AS album_state, a.release_mbid AS release_mbid, "
        "a.release_group_mbid AS release_group_mbid, a.artist AS artist, a.album AS album, a.edition AS edition, "
        "a.year AS year, a.merged_into AS merged_into FROM library_membership m "
        "LEFT JOIN store_album a ON a.id = m.album_id"
    )

    async def _ledger(self, work, what: str, failed=None):
        if not self.available:
            return failed
        try:
            return await asyncio.to_thread(work)
        except Exception as e:
            logger.error(f"could not {what} ({e})")
            return failed

    async def grant_albums(self, users: list[str], album_ids: list[int], how: str, incomplete: bool = False,
                           seen: bool = False) -> int:
        """
        These albums go into these users' libraries, `how` they came: a new entry waits to be starred;
        one they already hold keeps its state (its `incomplete` follows this grant); one they had
        removed - or that was a tombstone - is held again, waiting, new. `seen` leaves no new marker
        (Add to my library, made while looking at it). A tombstone of the same RELEASE ("removed by the
        admin, request it again") is put away as it is fulfilled. How many entries were written.
        """
        pairs = [(user, album_id) for user in dict.fromkeys(users) if user for album_id in dict.fromkeys(album_ids)
                 if album_id is not None]
        if not pairs:
            return 0

        def write():
            now, at = _now(), time.time()
            with self._connect() as connection:
                for user, album_id in pairs:
                    connection.execute(
                        """
                        INSERT INTO library_membership (user, album_id, added_at, how, state, incomplete, seen_at,
                                                        attempts, next_try, updated_at)
                        VALUES (?, ?, ?, ?, 'waiting', ?, ?, 0, ?, ?)
                        ON CONFLICT(user, album_id) DO UPDATE SET
                            how        = CASE WHEN state = 'removed' THEN excluded.how ELSE how END,
                            added_at   = CASE WHEN state = 'removed' THEN excluded.added_at ELSE added_at END,
                            seen_at    = CASE WHEN state = 'removed' THEN excluded.seen_at ELSE seen_at END,
                            attempts   = CASE WHEN state = 'removed' THEN 0 ELSE attempts END,
                            next_try   = CASE WHEN state = 'removed' THEN excluded.next_try ELSE next_try END,
                            problem    = CASE WHEN state = 'removed' THEN NULL ELSE problem END,
                            state      = CASE WHEN state = 'removed' THEN 'waiting' ELSE state END,
                            incomplete = excluded.incomplete,
                            removed_at = NULL, removed_why = NULL, updated_at = excluded.updated_at
                        """,
                        (user, album_id, now, how, int(bool(incomplete)), now if seen else None, at, now))
                    connection.execute(
                        "UPDATE library_membership SET removed_why = 'dismissed', updated_at = ? "
                        "WHERE user = ? AND state = 'removed' AND removed_why = 'deleted' AND album_id != ? "
                        "AND album_id IN (SELECT id FROM store_album WHERE release_mbid IS NOT NULL AND release_mbid = "
                        "(SELECT release_mbid FROM store_album WHERE id = ?))",
                        (now, user, album_id, album_id))
            return len(pairs)

        return await self._ledger(write, f"add {len(pairs)} album(s) to {', '.join(dict.fromkeys(users))}'s library", 0)

    async def ledger_entries(self, user: str) -> list[dict] | None:
        """Every entry `user` has, with what the store holds of its album - None when it can't be read."""
        def read():
            with self._connect() as connection:
                return [dict(row) for row in connection.execute(
                    f"{self._ENTRY} WHERE m.user = ? ORDER BY m.added_at DESC, m.album_id DESC", (user,))]

        return await self._ledger(read, f"read {user}'s library")

    async def ledger_due(self, user: str, now: float, limit: int) -> list[dict]:
        """`user`'s entries waiting to be starred whose turn has come (next_try passed, or none), oldest first."""
        def read():
            with self._connect() as connection:
                return [dict(row) for row in connection.execute(
                    f"{self._ENTRY} WHERE m.user = ? AND m.state = 'waiting' AND (m.next_try IS NULL OR m.next_try <= ?) "
                    f"ORDER BY m.next_try IS NOT NULL, m.next_try, m.added_at LIMIT ?", (user, now, limit))]

        return await self._ledger(read, f"read what is waiting in {user}'s library", [])

    async def ledger_starred(self, user: str, album_id: int, navidrome_id: str) -> bool:
        """The star holds - confirmed on Navidrome's album `navidrome_id` - for an entry still held."""
        def write():
            now = _now()
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE library_membership SET state = 'starred', navidrome_id = ?, starred_at = COALESCE("
                    "CASE WHEN state = 'starred' AND navidrome_id IS ? THEN starred_at END, ?), attempts = 0, "
                    "next_try = NULL, problem = NULL, updated_at = ? WHERE user = ? AND album_id = ? "
                    "AND state IN ('waiting', 'starred')",
                    (navidrome_id, navidrome_id, now, now, user, album_id)).rowcount > 0

        return bool(await self._ledger(write, f"record {user}'s star on album {album_id}", False))

    async def ledger_wait(self, user: str, album_id: int, problem: str, next_try: float | None,
                          counted: bool = True, from_state: tuple[str, ...] = ("waiting",)) -> bool:
        """
        Not starred (yet): the entry waits, saying why (`problem`), until `next_try`. `counted` adds one
        to its attempts (the backoff grows); `from_state` is what it may be moved from - a starred entry
        whose star Navidrome lost goes back to waiting this way, re-starred at its turn.
        """
        marks = ", ".join("?" for _ in from_state)

        def write():
            with self._connect() as connection:
                return connection.execute(
                    f"UPDATE library_membership SET state = 'waiting', problem = ?, next_try = ?, "
                    f"attempts = attempts + ?, updated_at = ? WHERE user = ? AND album_id = ? AND state IN ({marks})",
                    (problem, next_try, 1 if counted else 0, _now(), user, album_id, *from_state)).rowcount > 0

        return bool(await self._ledger(write, f"note why album {album_id} isn't starred for {user}", False))

    async def ledger_note_waiting(self, user: str, problem: str) -> int:
        """Why everything `user` has waiting still waits - Navidrome not answering - when or how often it is
        tried left as it was."""
        def write():
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE library_membership SET problem = ?, updated_at = ? WHERE user = ? AND state = 'waiting'",
                    (problem, _now(), user)).rowcount

        return await self._ledger(write, f"note why {user}'s albums wait", 0)

    async def ledger_sync_add(self, user: str, album_ids: list[int], navidrome_id: str, seen: bool = False) -> int:
        """
        Starred in Amperfy (or any Subsonic app): these albums are in `user`'s library, starred - a new
        entry `how` starred (new), a waiting one confirmed, a removed one held again (new). A tombstone of
        the same release ("removed by the admin") is put away, as grant_albums puts one away. `seen`: no
        new marker - the user's first read-back, whose stars are favourites from before (stars.sync_user).
        """
        ids = [album_id for album_id in dict.fromkeys(album_ids) if album_id is not None]
        if not ids:
            return 0

        def write():
            now = _now()
            with self._connect() as connection:
                for album_id in ids:
                    connection.execute(
                        """
                        INSERT INTO library_membership (user, album_id, added_at, how, state, navidrome_id, starred_at,
                                                        seen_at, attempts, updated_at)
                        VALUES (?, ?, ?, 'starred', 'starred', ?, ?, ?, 0, ?)
                        ON CONFLICT(user, album_id) DO UPDATE SET
                            how        = CASE WHEN state = 'removed' THEN 'starred' ELSE how END,
                            added_at   = CASE WHEN state = 'removed' THEN excluded.added_at ELSE added_at END,
                            seen_at    = CASE WHEN state = 'removed' THEN excluded.seen_at ELSE seen_at END,
                            starred_at = CASE WHEN state = 'starred' THEN starred_at ELSE excluded.starred_at END,
                            state = 'starred', navidrome_id = excluded.navidrome_id, attempts = 0, next_try = NULL,
                            problem = NULL, removed_at = NULL, removed_why = NULL, updated_at = excluded.updated_at
                        """,
                        (user, album_id, now, navidrome_id, now, now if seen else None, now))
                    #? a tombstone of the same release is fulfilled, as at a grant
                    connection.execute(
                        "UPDATE library_membership SET removed_why = 'dismissed', updated_at = ? "
                        "WHERE user = ? AND state = 'removed' AND removed_why = 'deleted' AND album_id != ? "
                        "AND album_id IN (SELECT id FROM store_album WHERE release_mbid IS NOT NULL AND release_mbid = "
                        "(SELECT release_mbid FROM store_album WHERE id = ?))",
                        (now, user, album_id, album_id))
            return len(ids)

        return await self._ledger(write, f"add what {user} starred to their library", 0)

    async def ledger_synced(self, user: str, at: float) -> bool:
        """`user`'s starred albums have been read back once (user_credentials.synced_at, kept from the first)."""
        def write():
            with self._connect() as connection:
                return connection.execute("UPDATE user_credentials SET synced_at = COALESCE(synced_at, ?) WHERE user = ?",
                                          (at, user)).rowcount > 0

        return bool(await self._ledger(write, f"note that {user}'s stars have been read back", False))

    async def ledger_remove(self, user: str, album_id: int, why: str, navidrome_id: str | None) -> bool:
        """Unstarred: `user`'s starred entry is removed - only while it is still the star read
        (`navidrome_id`), so a re-star or an apply that moved it on meanwhile isn't undone."""
        def write():
            now = _now()
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE library_membership SET state = 'removed', removed_at = ?, removed_why = ?, next_try = NULL, "
                    "problem = NULL, updated_at = ? WHERE user = ? AND album_id = ? AND state = 'starred' "
                    "AND navidrome_id IS ?",
                    (now, why, now, user, album_id, navidrome_id)).rowcount > 0

        return bool(await self._ledger(write, f"take album {album_id} out of {user}'s library", False))

    async def ledger_restar(self, album_id: int | None) -> int:
        """
        The backstop after a release is applied: everyone who holds this album has it starred again -
        a starred entry goes back to waiting, asked now; a waiting one is asked now too. How many.
        """
        if album_id is None:
            return 0

        def write():
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE library_membership SET state = 'waiting', next_try = ?, attempts = 0, problem = NULL, "
                    "updated_at = ? WHERE album_id = ? AND state IN ('waiting', 'starred')",
                    (time.time(), _now(), album_id)).rowcount

        return await self._ledger(write, f"have album {album_id} starred again for its holders", 0)

    async def ledger_seen(self, user: str, release_mbid: str | None = None, album_ids: list[int] | None = None) -> int:
        """`user` opened it: the new marker goes from their entries of this release (or these albums)."""
        ids = [album_id for album_id in (album_ids or []) if album_id is not None]
        release = (release_mbid or "").strip().lower()
        if not ids and not release:
            return 0

        def write():
            where, params = [], []
            if ids:
                where.append(f"album_id IN ({', '.join('?' for _ in ids)})")
                params += ids
            if release:
                where.append("album_id IN (SELECT id FROM store_album WHERE LOWER(release_mbid) = ?)")
                params.append(release)
            with self._connect() as connection:
                return connection.execute(
                    f"UPDATE library_membership SET seen_at = ?, updated_at = ? WHERE user = ? AND seen_at IS NULL "
                    f"AND ({' OR '.join(where)})", (_now(), _now(), user, *params)).rowcount

        return await self._ledger(write, f"note what {user} has opened", 0)

    async def ledger_dismiss(self, user: str, album_id: int) -> bool:
        """`user` puts away one of their tombstones - an album the admin deleted."""
        def write():
            with self._connect() as connection:
                return connection.execute(
                    "UPDATE library_membership SET removed_why = 'dismissed', updated_at = ? WHERE user = ? "
                    "AND album_id = ? AND state = 'removed' AND removed_why = 'deleted'",
                    (_now(), user, album_id)).rowcount > 0

        return bool(await self._ledger(write, f"put away a removed album of {user}'s", False))

    async def ledger_holders(self, root: str, path: str) -> list[str] | None:
        """Who holds the album at `path` (waiting or starred), in the order they got it - None when unread."""
        def read():
            with self._connect() as connection:
                return [row["user"] for row in connection.execute(
                    "SELECT m.user FROM library_membership m JOIN store_album a ON a.id = m.album_id "
                    "WHERE a.root = ? AND a.path = ? AND a.state = 'present' AND m.state IN ('waiting', 'starred') "
                    "ORDER BY m.added_at, m.rowid", (root, path))]

        return await self._ledger(read, f"read who holds {path}")

    async def ledger_holds(self, user: str, album_ids: list[int]) -> bool | None:
        """Whether `user` holds any of these albums (waiting or starred) - None when unread."""
        ids = [album_id for album_id in album_ids if album_id is not None]
        if not ids:
            return False

        def read():
            with self._connect() as connection:
                return connection.execute(
                    f"SELECT 1 FROM library_membership WHERE user = ? AND state IN ('waiting', 'starred') "
                    f"AND album_id IN ({', '.join('?' for _ in ids)}) LIMIT 1", (user, *ids)).fetchone() is not None

        return await self._ledger(read, f"read whether {user} holds an album")

    async def ledger_held_paths(self, root: str, user: str) -> set[str] | None:
        """(2.0.0-player.52) The folders, relative to `root`, of every present album `user` holds (waiting or
        starred) - what "in your library" means with logins on. None when unread."""
        def read():
            with self._connect() as connection:
                return {row["path"] for row in connection.execute(
                    "SELECT a.path FROM library_membership m JOIN store_album a ON a.id = m.album_id "
                    "WHERE m.user = ? AND a.root = ? AND a.state = 'present' AND m.state IN ('waiting', 'starred')",
                    (user, root))}

        return await self._ledger(read, f"read which albums {user} holds")

    async def ledger_drop(self, user: str, album_ids: list[int]) -> int | None:
        """
        (2.0.0-player.52) Remove from my library: `user`'s entries of these albums - waiting or starred - removed
        BY THEM (`unstarred`, as an unstar in Amperfy reads back), never a tombstone: it isn't "removed by the
        admin", and nothing in the store goes. How many - None when the write failed (review: a full /config
        read as "nothing to take out" left a waiting entry for the worker to star again after the Remove).
        """
        ids = [album_id for album_id in dict.fromkeys(album_ids) if album_id is not None]
        if not ids:
            return 0

        def write():
            now = _now()
            with self._connect() as connection:
                return connection.execute(
                    f"UPDATE library_membership SET state = 'removed', removed_at = ?, removed_why = 'unstarred', "
                    f"next_try = NULL, problem = NULL, updated_at = ? WHERE user = ? AND state IN ('waiting', 'starred') "
                    f"AND album_id IN ({', '.join('?' for _ in ids)})", (now, now, user, *ids)).rowcount

        return await self._ledger(write, f"take {len(ids)} album(s) out of {user}'s library")

    async def ledger_by_navidrome(self, user: str, navidrome_id: str) -> list[int] | None:
        """(2.0.0-player.52) The albums of `user`'s held entries starred as Navidrome's album `navidrome_id` - None
        when unread."""
        def read():
            with self._connect() as connection:
                return [row["album_id"] for row in connection.execute(
                    "SELECT album_id FROM library_membership WHERE user = ? AND navidrome_id = ? "
                    "AND state IN ('waiting', 'starred')", (user, navidrome_id))]

        return await self._ledger(read, f"read which of {user}'s albums Navidrome knows as {navidrome_id}")

    async def ledger_unheld(self, root: str) -> list[dict] | None:
        """Every album in the store nobody holds (no entry waiting or starred) - "held by nobody"."""
        def read():
            with self._connect() as connection:
                return [_index_row(row) for row in connection.execute(
                    "SELECT * FROM store_album a WHERE a.root = ? AND a.state = 'present' AND NOT EXISTS ("
                    "SELECT 1 FROM library_membership m WHERE m.album_id = a.id AND m.state IN ('waiting', 'starred')) "
                    "ORDER BY LOWER(a.artist), LOWER(a.album), a.path", (root,))]

        return await self._ledger(read, "read which albums nobody holds")

    async def set_job_grant(self, job_id: int, album_id: int | None, grant: str | None, was: str | None = None) -> None:
        """What a filing meant for the libraries of those who asked (jobs.album_id, jobs.library_grant) -
        with `was`, only while the job still says that (an admin's look at a flag moves only a 'flagged')."""
        def write():
            with self._connect() as connection:
                if was is None:
                    connection.execute("UPDATE jobs SET album_id = ?, library_grant = ? WHERE id = ?", (album_id, grant, job_id))
                else:
                    connection.execute("UPDATE jobs SET album_id = ?, library_grant = ? WHERE id = ? AND library_grant = ?",
                                       (album_id, grant, job_id, was))

        await self._ledger(write, f"record what job {job_id} gave its requesters")

    async def set_job_album(self, job_id: int, album_id: int) -> None:
        """(2.1.40) The store_album row a MANUAL search's filing ended in (jobs.album_id), whatever it gave
        anyone: the Done row's way to its album (the id bridge's `job_id`, /jobs' `filed_as`) - a manual
        download has no release id to be found by. Any other job's album_id is still written by its grant
        alone (set_job_grant). Never raises: the album is filed either way."""
        def write():
            with self._connect() as connection:
                connection.execute("UPDATE jobs SET album_id = ? WHERE id = ?", (album_id, job_id))

        await self._ledger(write, f"record which album job {job_id} was filed as")

    # ----- each user's credential (SYNCHRONOUS: src/auth.py runs them in the thread pool; they raise)

    def keep_credential(self, user: str, sealed: str, now: float) -> None:
        """The login `user` just signed in with, kept for them - alive again if it had died - and what of
        theirs waits to be starred asked about at once (a sign-in is the moment to try again)."""
        with self._connect() as connection:
            connection.execute(
                "INSERT INTO user_credentials (user, credential, updated_at) VALUES (?, ?, ?) "
                "ON CONFLICT(user) DO UPDATE SET credential = excluded.credential, updated_at = excluded.updated_at, "
                "dead_at = NULL, dead_why = NULL", (user, sealed, now))
            connection.execute("UPDATE library_membership SET next_try = ? WHERE user = ? AND state = 'waiting'",
                               (now, user))

    def credential_row(self, user: str) -> dict | None:
        with self._connect() as connection:
            row = connection.execute("SELECT * FROM user_credentials WHERE user = ?", (user,)).fetchone()
        return dict(row) if row is not None else None

    def credential_dead(self, user: str, why: str, sealed: str, now: float) -> bool:
        """`user`'s credential no longer works - only if it is still `sealed`: a newer sign-in has
        replaced it otherwise, and that one stands."""
        with self._connect() as connection:
            return connection.execute(
                "UPDATE user_credentials SET dead_at = ?, dead_why = ? WHERE user = ? AND credential = ? AND dead_at IS NULL",
                (now, why, user, sealed)).rowcount > 0

    def credential_dead_for(self, user: str, why: str, now: float) -> bool:
        """(2.0.0-player.61) `user`'s kept login no longer works, whichever it is - People reset their password,
        so every login of theirs from before is dead in Navidrome."""
        with self._connect() as connection:
            return connection.execute(
                "UPDATE user_credentials SET dead_at = ?, dead_why = ? WHERE user = ? AND dead_at IS NULL",
                (now, why, user)).rowcount > 0

    def own_password_changed(self, user: str, id_hash: str, sealed: str, now: float) -> tuple[list[str], int]:
        """
        (2.0.2) `user` changed their own Navidrome password from the session `id_hash`, and `sealed` is the login
        made with the new one - in ONE immediate transaction: that session re-sealed with it (and vouched for now:
        the new password was just proved), every OTHER session of theirs deleted (their logins are dead in
        Navidrome), and `sealed` kept as their login for starring, alive again, what waits for them asked about
        at once (as a sign-in's keep_credential). The id hashes deleted, and how many of them were live - the
        devices signed out.
        """
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            connection.execute("UPDATE sessions SET credential = ?, checked_at = ? WHERE id_hash = ? AND user = ?",
                               (sealed, now, id_hash, user))
            others = connection.execute("SELECT id_hash, expires_at FROM sessions WHERE user = ? AND id_hash != ?",
                                        (user, id_hash)).fetchall()
            connection.execute("DELETE FROM sessions WHERE user = ? AND id_hash != ?", (user, id_hash))
            connection.execute(
                "INSERT INTO user_credentials (user, credential, updated_at) VALUES (?, ?, ?) "
                "ON CONFLICT(user) DO UPDATE SET credential = excluded.credential, updated_at = excluded.updated_at, "
                "dead_at = NULL, dead_why = NULL", (user, sealed, now))
            connection.execute("UPDATE library_membership SET next_try = ? WHERE user = ? AND state = 'waiting'",
                               (now, user))
        return [row["id_hash"] for row in others], sum(1 for row in others if row["expires_at"] > now)

    def rotate_session(self, id_hash: str, new_id_hash: str, user: str) -> bool:
        """
        (2.0.2 review 3) The session `id_hash` of `user` - just re-sealed by their own password change - under a new id
        hash, in ONE statement, so it is never both and never neither: the row itself moves, with every column it
        carries (its login, its role, its account's id, when it began, its expiry, when it was vouched for), and the
        old id hash names nothing from then on (the cookie a copy was made of). False, with nothing changed, when the
        row isn't there any more (signed out meanwhile).
        """
        with self._connect() as connection:
            return connection.execute("UPDATE sessions SET id_hash = ? WHERE id_hash = ? AND user = ?",
                                      (new_id_hash, id_hash, user)).rowcount == 1

    def live_credentials(self) -> list[dict]:
        """
        Every user's live credential - the ones deadwax may star and read stars with. A user signed in
        before this table existed (a session kept from 2.0.0-player.50, never signed in again) gets their
        newest session's credential, kept here once - so their albums are starred without a sign-in.
        """
        with self._connect() as connection:
            connection.execute(
                "INSERT OR IGNORE INTO user_credentials (user, credential, updated_at) "
                "SELECT s.user, s.credential, s.created_at FROM sessions s WHERE s.created_at = "
                "(SELECT MAX(created_at) FROM sessions t WHERE t.user = s.user)")
            return [dict(row) for row in connection.execute(
                "SELECT * FROM user_credentials WHERE dead_at IS NULL ORDER BY user")]

    # ----- each person's kept key to Navidrome's native API (3.0.1, src/native_key.py; SYNCHRONOUS; they raise)

    def _secure(self) -> sqlite3.Connection:
        """A connection for native_keys' writes: whatever a delete or a rewrite frees is overwritten with zeros in
        the database file (SQLite's secure_delete, a setting of the connection), so a dropped key isn't left in a
        free page. The journal SQLite writes beside the file during the write, and deletes after it, is the
        filesystem's - docs/configuration.md says so."""
        connection = self._connect()
        connection.execute("PRAGMA secure_delete = ON")
        return connection

    def keep_native_key(self, user: str, sealed: str, got: float, now: float) -> bool:
        """The key a login as `user` gave at `got` - ONE statement: written only while a session of theirs is live
        at `now` (a keep that lands after their last sign-out writes nothing), and never over a key a LATER login
        gave. Whether a row was written."""
        with self._secure() as connection:
            return connection.execute(
                "INSERT INTO native_keys (user, sealed, updated_at, renewed_at) SELECT ?, ?, ?, ? "
                "WHERE EXISTS (SELECT 1 FROM sessions WHERE user = ? AND expires_at > ?) "
                "ON CONFLICT(user) DO UPDATE SET sealed = excluded.sealed, updated_at = excluded.updated_at, "
                "renewed_at = excluded.renewed_at WHERE excluded.updated_at >= native_keys.updated_at",
                (user, sealed, got, got, user, now)).rowcount > 0

    def native_key(self, user: str) -> dict | None:
        with self._connect() as connection:
            row = connection.execute("SELECT * FROM native_keys WHERE user = ?", (user,)).fetchone()
        return dict(row) if row is not None else None

    def native_keys(self) -> list[dict]:
        with self._connect() as connection:
            return [dict(row) for row in connection.execute("SELECT * FROM native_keys ORDER BY renewed_at")]

    def native_key_used(self, user: str, was: str, sealed: str, now: float) -> bool:
        """`user`'s key was used just now, and `sealed` holds the refreshed one - only while the row is still `was`:
        a key a newer login gave meanwhile stands."""
        with self._secure() as connection:
            return connection.execute("UPDATE native_keys SET sealed = ?, renewed_at = ? WHERE user = ? AND sealed = ?",
                                      (sealed, now, user, was)).rowcount > 0

    def drop_native_key(self, user: str, sealed: str | None = None) -> bool:
        """`user`'s key gone - with `sealed`, only if it is still that one. Whether a row went."""
        with self._secure() as connection:
            if sealed is None:
                return connection.execute("DELETE FROM native_keys WHERE user = ?", (user,)).rowcount > 0
            return connection.execute("DELETE FROM native_keys WHERE user = ? AND sealed = ?",
                                      (user, sealed)).rowcount > 0

    def drop_native_key_signed_out(self, user: str, now: float) -> bool:
        """`user`'s key gone if no session of theirs is live at `now` - ONE statement, so a sign-in between a look
        at the sessions and the delete can't lose the key it has just kept. Whether a row went."""
        with self._secure() as connection:
            return connection.execute(
                "DELETE FROM native_keys WHERE user = ? AND NOT EXISTS "
                "(SELECT 1 FROM sessions WHERE user = ? AND expires_at > ?)", (user, user, now)).rowcount > 0

    def empty_native_keys(self) -> int:
        """Every kept key gone (logins off: nobody is signed in as anybody). How many there were."""
        with self._secure() as connection:
            return connection.execute("DELETE FROM native_keys").rowcount

    # ----- people (2.0.0-player.61, People - src/routes/people.py; SYNCHRONOUS; they raise)

    def people_facts(self, now: float | None = None) -> dict[str, dict]:
        """
        What deadwax knows of each person, in one read: their live sessions (`signed_in`), when they last
        signed in (`last_sign_in`, the newest of their kept login's and their sessions' times - epoch
        seconds) and how many albums are in their library (`library`, live entries). Keyed by user.
        """
        now = time.time() if now is None else now
        facts: dict[str, dict] = {}

        def of(user):
            return facts.setdefault(user, {"signed_in": 0, "last_sign_in": None, "library": 0, "waiting_alone": 0})

        def later(user, at):
            if at is not None:
                held = of(user)
                held["last_sign_in"] = at if held["last_sign_in"] is None else max(held["last_sign_in"], at)

        with self._connect() as connection:
            for row in connection.execute(
                    "SELECT user, SUM(CASE WHEN expires_at > ? THEN 1 ELSE 0 END) AS live, MAX(created_at) AS newest "
                    "FROM sessions GROUP BY user", (now,)):
                of(row["user"])["signed_in"] = row["live"] or 0
                later(row["user"], row["newest"])
            for row in connection.execute("SELECT user, updated_at FROM user_credentials"):
                later(row["user"], row["updated_at"])
            for row in connection.execute(
                    f"SELECT user, COUNT(*) AS n FROM library_membership WHERE state IN ({', '.join('?' * len(LIVE_STATES))}) "
                    "GROUP BY user", LIVE_STATES):
                of(row["user"])["library"] = row["n"]
            #? downloads still on their way that only they are waiting for - what People's Remove says carries on,
            #? filed for nobody
            for row in connection.execute(
                    f"SELECT r.user, COUNT(*) AS n FROM job_requests r JOIN jobs j ON j.id = r.job_id "
                    f"WHERE {ACTIVE_REQUEST} AND j.status IN ({', '.join('?' * len(OPEN_STATUSES))}) AND NOT EXISTS "
                    f"(SELECT 1 FROM job_requests o WHERE o.job_id = r.job_id AND o.user != r.user AND "
                    f"o.requested_at IS NOT NULL AND o.left_at IS NULL AND o.hidden_at IS NULL) GROUP BY r.user",
                    OPEN_STATUSES):
                of(row["user"])["waiting_alone"] = row["n"]
        return facts

    def known_users(self) -> dict[str, dict]:
        """
        Every name deadwax keeps anything for - sessions, a kept login, library entries, pins, Getting albums
        settings, requests, permissions, (2.0.0-player.64) a play queue, (2.1.14) songs played - with how much of each: what People's "Known only to deadwax" lists
        for the names Navidrome has no account for. Never a reserved name (`local` is logins-off's user).
        """
        from src.auth import RESERVED_NAMES
        found: dict[str, dict] = {}

        def of(user):
            return found.setdefault(user, {"user": user, "sessions": 0, "credential": False, "library": 0, "pins": 0,
                                           "preferences": False, "requests": 0, "permissions": 0, "queue": False,
                                           "history": 0})

        with self._connect() as connection:
            for row in connection.execute("SELECT user, COUNT(*) AS n FROM sessions GROUP BY user"):
                of(row["user"])["sessions"] = row["n"]
            for row in connection.execute("SELECT user FROM user_credentials"):
                of(row["user"])["credential"] = True
            for row in connection.execute(
                    f"SELECT user, COUNT(*) AS n FROM library_membership WHERE state IN ({', '.join('?' * len(LIVE_STATES))}) "
                    "GROUP BY user", LIVE_STATES):
                of(row["user"])["library"] = row["n"]
            for row in connection.execute("SELECT user, COUNT(*) AS n FROM library_membership GROUP BY user"):
                of(row["user"])
            for row in connection.execute("SELECT user, COUNT(*) AS n FROM pins GROUP BY user"):
                of(row["user"])["pins"] = row["n"]
            for row in connection.execute("SELECT DISTINCT user FROM user_prefs"):
                of(row["user"])["preferences"] = True
            for row in connection.execute(f"SELECT r.user, COUNT(*) AS n FROM job_requests r WHERE {ACTIVE_REQUEST} "
                                          "GROUP BY r.user"):
                of(row["user"])["requests"] = row["n"]
            for row in connection.execute("SELECT user FROM job_requests GROUP BY user"):
                of(row["user"])
            for row in connection.execute("SELECT user, COUNT(*) AS n FROM permissions GROUP BY user"):
                of(row["user"])["permissions"] = row["n"]
            #? (2.0.0-player.64) the play queue deadwax keeps beside Navidrome's - a name with only that left is one
            #? keeps_anything refuses a new account for, so it is listed here, to be forgotten
            for row in connection.execute("SELECT user FROM play_queue"):
                of(row["user"])["queue"] = True
            #? (2.1.14) the songs they played - kept for ever, so a name may have nothing else left
            for row in connection.execute("SELECT user, COUNT(*) AS n FROM play_history GROUP BY user"):
                of(row["user"])["history"] = row["n"]
        return {user: facts for user, facts in found.items() if user not in RESERVED_NAMES}

    def keeps_anything(self, user: str) -> bool:
        """Whether deadwax keeps anything at all under `user` - People's Create refuses such a name, so a new
        person never inherits someone else's library, pins or permissions."""
        with self._connect() as connection:
            #? (3.0.1) but a kept key to Navidrome: it is no record of a person, and a stray one refuses nobody
            return any(connection.execute(f"SELECT 1 FROM {table} WHERE user = ? LIMIT 1", (user,)).fetchone()
                       for table in PERSON_TABLES if table != "native_keys")

    def forget_person(self, user: str) -> dict[str, int]:
        """
        Everything deadwax keeps under `user`, gone - sessions first (so live_credentials can't copy one's login
        back in), then their kept login, library, pins, Getting albums settings, requests, permissions,
        (2.0.0-player.64) play queue, (2.1.14) the songs they played and (3.0.1) their key to Navidrome - in
        ONE immediate transaction: all of it or none. How many rows of each. Never for a reserved name
        (ValueError): `local` is logins-off's user, and `deadwax` the break-glass admin's. The store's albums,
        the jobs (a download only they wanted carries on and files for nobody) and library_flags' history stay.
        """
        from src.auth import RESERVED_NAMES
        if not user or user in RESERVED_NAMES:
            raise ValueError(f"'{user}' is a name deadwax keeps for itself - nothing kept for it is forgotten")
        counts: dict[str, int] = {}
        with self._secure() as connection:
            connection.execute("BEGIN IMMEDIATE")
            for table in PERSON_TABLES:
                counts[table] = connection.execute(f"DELETE FROM {table} WHERE user = ?", (user,)).rowcount
        return counts

    # ----- permissions (2.0.0-player.61, src/permissions.py; SYNCHRONOUS; they raise)

    def permission_rows(self) -> list[dict]:
        with self._connect() as connection:
            return [dict(row) for row in connection.execute(
                "SELECT user, navidrome_id, permission, granted, changed_by, changed_at FROM permissions")]

    def set_permissions(self, user: str, rows: list[tuple[str, bool, str]], by: str) -> None:
        """`user`'s rows replaced by these (permission, granted, navidrome_id) - in one transaction."""
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            connection.execute("DELETE FROM permissions WHERE user = ?", (user,))
            now = _now()
            for permission, granted, navidrome_id in rows:
                connection.execute(
                    "INSERT INTO permissions (user, navidrome_id, permission, granted, changed_by, changed_at) "
                    "VALUES (?, ?, ?, ?, ?, ?)", (user, navidrome_id, permission, 1 if granted else 0, by, now))

    def drop_permissions(self, user: str, which: list[str]) -> int:
        with self._connect() as connection:
            return connection.execute(
                f"DELETE FROM permissions WHERE user = ? AND permission IN ({', '.join('?' * len(which))})",
                (user, *which)).rowcount

    # ----- the play queue kept beside Navidrome's (2.0.0-player.64, src/play_queue.py; SYNCHRONOUS; they raise)

    def play_queue(self, user: str) -> dict | None:
        """`user`'s record as the routes read it - its ids a list, its index `index` - or None for none."""
        with self._connect() as connection:
            row = connection.execute(
                "SELECT rev, ids_rev, ids, idx, position, snapshot, device, label FROM play_queue WHERE user = ?",
                (user,)).fetchone()
        if row is None:
            return None
        return {"rev": row["rev"], "ids_rev": row["ids_rev"], "ids": json.loads(row["ids"]), "index": row["idx"],
                "position": row["position"], "snapshot": row["snapshot"], "device": row["device"], "label": row["label"]}

    def put_play_queue(self, user: str, ids: list[str], index: int, position: float, snapshot: str | None,
                       device: str, label: str) -> tuple[int, int]:
        """A full save, written once Navidrome took it: everything replaced, `rev` one more and `ids_rev` = rev - the
        ids a position save must name from now on. (rev, ids_rev)."""
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            held = connection.execute("SELECT rev FROM play_queue WHERE user = ?", (user,)).fetchone()
            rev = (held["rev"] if held else 0) + 1
            connection.execute(
                "INSERT OR REPLACE INTO play_queue (user, rev, ids_rev, ids, idx, position, snapshot, device, label, saved_at) "
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (user, rev, rev, json.dumps(list(ids)), index, position, snapshot, device, label, _now()))
        return rev, rev

    def move_play_queue(self, user: str, ids_rev: int, index: int, position: float, device: str,
                        label: str) -> tuple[int, int] | None:
        """A position save against the ids of the full save `ids_rev`: the index, position, device and label moved,
        `rev` one more, the ids and the snapshot as they were. None when there is no record or its ids are another
        save's (nothing written)."""
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            held = connection.execute("SELECT rev, ids_rev FROM play_queue WHERE user = ?", (user,)).fetchone()
            if held is None or held["ids_rev"] != ids_rev:
                return None
            rev = held["rev"] + 1
            connection.execute(
                "UPDATE play_queue SET rev = ?, idx = ?, position = ?, device = ?, label = ?, saved_at = ? WHERE user = ?",
                (rev, index, position, device, label, _now(), user))
        return rev, ids_rev

    # ----- the songs each person played (2.1.14, src/play_history.py; SYNCHRONOUS; they raise)

    def record_starts(self, user: str, rows: list[dict]) -> int:
        """Starts as src/play_history.py clean_start() made them, in ONE transaction - each new one kept, one already
        kept (the same moment and song: a retry, an offline batch sent again) left as it was but for `counted`, which
        only ever goes from 0 to 1. How many rows changed: new ones, and ones newly counted."""
        if not rows:
            return 0
        columns = ", ".join(PLAY_HISTORY_COLUMNS)
        marks = ", ".join("?" * (len(PLAY_HISTORY_COLUMNS) + 1))
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            before = connection.total_changes
            for row in rows:
                connection.execute(
                    f"INSERT INTO play_history (user, {columns}) VALUES ({marks}) "
                    "ON CONFLICT (user, started_at, song_id) DO UPDATE SET counted = MAX(counted, excluded.counted) "
                    "WHERE excluded.counted > counted",
                    (user, *(row[column] for column in PLAY_HISTORY_COLUMNS)))
            return connection.total_changes - before

    def history_page(self, user: str, limit: int, before_at: int | None = None, before_id: str = "") -> list[dict]:
        """Up to `limit` of `user`'s starts, newest first - before (`before_at`, `before_id`) when given, which is the
        last row of the page before: the moment, then the song, so two songs begun the same millisecond still page."""
        with self._connect() as connection:
            if before_at is None:
                found = connection.execute(
                    "SELECT * FROM play_history WHERE user = ? ORDER BY started_at DESC, song_id DESC LIMIT ?",
                    (user, limit))
            else:
                found = connection.execute(
                    "SELECT * FROM play_history WHERE user = ? AND (started_at, song_id) < (?, ?) "
                    "ORDER BY started_at DESC, song_id DESC LIMIT ?", (user, before_at, before_id, limit))
            return [dict(row) for row in found]

    def mark_counted(self, user: str, song_id: str, started_at: int) -> int:
        """The start a counted play's scrobble names (its `time` is the start's moment) marked counted - 1, or 0 when
        it isn't kept (yet: the app's outbox ORs it in when its start is sent after)."""
        with self._connect() as connection:
            return connection.execute(
                "UPDATE play_history SET counted = 1 WHERE user = ? AND started_at = ? AND song_id = ? AND counted = 0",
                (user, started_at, song_id)).rowcount

    def trim_history(self, user: str, keep: int) -> int:
        """`user`'s oldest starts past the newest `keep`, gone - the guard (src/play_history.py HISTORY_KEPT_MAX).
        How many went."""
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            edge = connection.execute(
                "SELECT started_at, song_id FROM play_history WHERE user = ? "
                "ORDER BY started_at DESC, song_id DESC LIMIT 1 OFFSET ?", (user, keep)).fetchone()
            if edge is None:
                return 0
            return connection.execute(
                "DELETE FROM play_history WHERE user = ? AND (started_at, song_id) <= (?, ?)",
                (user, edge["started_at"], edge["song_id"])).rowcount

    # ----- the store seeded into the first admin's library, once ever (SYNCHRONOUS; raises)

    #? seed_library_now's answer when it is held over until the library's first scan
    SEED_HELD_OVER = -1

    def library_seeded(self) -> bool:
        """Whether the seed has been DONE - a held-over one hasn't."""
        with self._connect() as connection:
            return connection.execute(
                "SELECT 1 FROM library_seed WHERE id = 1 AND seeded_at IS NOT NULL").fetchone() is not None

    @staticmethod
    def _seed_rows(connection: sqlite3.Connection, user: str, root: str, now: str, at: float) -> int:
        """The seed's write: every present album into `user`'s library, waiting, seen - but what a download
        of somebody else's (not theirs, not `local`'s) brought: an entry of theirs `grabbed`, still held.

        Only a grant leaves an album out. An album somebody else holds because they starred it in Amperfy
        (the read-back's `starred` - favourites from before, read back by a worker pass that can run before
        the admin's first request) or added it from the store was in the store already, and libraries
        aren't exclusive: both hold it (review - the seed's outcome hung on whether a pass had run first)."""
        return connection.execute(
            "INSERT OR IGNORE INTO library_membership (user, album_id, added_at, how, state, seen_at, attempts, "
            "next_try, updated_at) SELECT ?, a.id, ?, 'seeded', 'waiting', ?, 0, ?, ? FROM store_album a "
            "WHERE a.root = ? AND a.state = 'present' AND NOT EXISTS (SELECT 1 FROM library_membership m "
            "WHERE m.album_id = a.id AND m.user NOT IN (?, ?) AND m.how = ? AND m.state IN ('waiting', 'starred'))",
            (user, now, now, at, now, root, user, LOCAL_USER, library_ledger.GRABBED)).rowcount

    def seed_library_now(self, user: str, root: str) -> int | None:
        """
        Once, ever: every album in the store goes into `user`'s library - the first admin's, on their
        first sign-in after this step or their take-over - waiting to be starred, marked seen (it is no
        news). Not an album a download of somebody ELSE's brought (_seed_rows): it came with their request,
        and seeding is for what was in the store before anyone had a library. None when it has been done
        already; else how many. ONCE because of the look below, under BEGIN IMMEDIATE (seeded_at set: done)
        - the one row only records whose seed it is, when it was done and how many it held, or that it is
        held over; its write would take a second seed without a word.

        HELD OVER (SEED_HELD_OVER) while the store index hasn't been filled from a scan of `root`
        (store_index_scanned): what the index holds then is only what downloads and applies indexed, not
        the store, and seeding it would leave every album the first scan finds belonging to nobody, for
        good (review). The first admin to ask is remembered, and index_reconcile seeds for them at the end
        of the first scan.
        """
        with self._connect() as connection:
            connection.execute("BEGIN IMMEDIATE")
            row = connection.execute("SELECT user, seeded_at FROM library_seed WHERE id = 1").fetchone()
            if row is not None and row["seeded_at"] is not None:
                return None
            now, at = _now(), time.time()
            if connection.execute("SELECT 1 FROM store_index_scanned WHERE root = ?", (root,)).fetchone() is None:
                connection.execute("INSERT OR IGNORE INTO library_seed (id, user) VALUES (1, ?)", (user,))
                return self.SEED_HELD_OVER
            #? held over for an admin before: it is theirs, whoever's sign-in finds the index filled
            owner = row["user"] if row is not None else user
            count = self._seed_rows(connection, owner, root, now, at)
            connection.execute(
                "INSERT INTO library_seed (id, user, seeded_at, albums) VALUES (1, ?, ?, ?) "
                "ON CONFLICT(id) DO UPDATE SET seeded_at = excluded.seeded_at, albums = excluded.albums",
                (owner, now, count))
            return count

    # ----- the admin's flags

    async def flag_add(self, album_id: int | None, job_id: int | None, users: list[str], artist: str, album: str,
                       path: str | None, release_mbid: str | None) -> int | None:
        def write():
            with self._connect() as connection:
                return connection.execute(
                    "INSERT INTO library_flags (album_id, job_id, users, artist, album, path, release_mbid, created_at) "
                    "VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                    (album_id, job_id, json.dumps(list(users)), artist, album, path, release_mbid, _now())).lastrowid

        return await self._ledger(write, f"flag {artist} - {album} for the admin")

    async def flags_open(self) -> list[dict] | None:
        def read():
            with self._connect() as connection:
                rows = [dict(row) for row in connection.execute(
                    "SELECT * FROM library_flags WHERE closed_at IS NULL ORDER BY created_at DESC, id DESC")]
            for row in rows:
                try:
                    row["users"] = json.loads(row.get("users") or "[]")
                except (TypeError, ValueError):
                    row["users"] = []
            return rows

        return await self._ledger(read, "read the flags for the admin")

    async def flag_close(self, flag_id: int, how: str) -> dict | None:
        """Close an open flag (`how`: dismissed or added) - the flag as it was, or None if none was open."""
        def write():
            with self._connect() as connection:
                connection.execute("BEGIN IMMEDIATE")
                row = connection.execute("SELECT * FROM library_flags WHERE id = ? AND closed_at IS NULL",
                                         (flag_id,)).fetchone()
                if row is None:
                    return None
                connection.execute("UPDATE library_flags SET closed_at = ?, closed_how = ? WHERE id = ?",
                                   (_now(), how, flag_id))
                flag = dict(row)
            try:
                flag["users"] = json.loads(flag.get("users") or "[]")
            except (TypeError, ValueError):
                flag["users"] = []
            return flag

        return await self._ledger(write, f"close flag {flag_id}")

    # ===== loudness (2.0.0-player.62) =========================================
    #
    # What deadwax measured of each song for the player's Normalization (src/levels.py). A failure
    # here costs a measurement kept for next time, never the song: the caller keeps it in memory and
    # carries on.

    async def loudness_get(self, keys: list[str]) -> dict[str, dict]:
        """The measurements kept under these audio keys, by key - those of the algorithm as it is now
        (loudness.ALGORITHM_VERSION) or any other; the caller judges. {} on any failure."""
        if not self.available or not keys:
            return {}
        wanted = sorted(set(keys))

        def read():
            found = {}
            with self._connect() as connection:
                for at in range(0, len(wanted), 500):
                    chunk = wanted[at:at + 500]
                    rows = connection.execute(
                        f"SELECT * FROM loudness WHERE audio_key IN ({','.join('?' * len(chunk))})", chunk).fetchall()
                    found.update({row["audio_key"]: dict(row) for row in rows})
            return found

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read the songs' loudness: {e}")
            return {}

    async def loudness_put(self, row: dict) -> bool:
        """One song's measurement kept (replacing what was kept under its key). False on any failure."""
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO loudness (audio_key, algorithm, peak, histogram, blocks, seconds, measured_at) "
                    "VALUES (?, ?, ?, ?, ?, ?, ?)",
                    (row["audio_key"], row["algorithm"], row["peak"], row["histogram"], row["blocks"], row["seconds"],
                     row.get("measured_at") or _now()))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep a song's loudness: {e}")
            return False


    # ===== the audio check (3.0.8) ============================================
    #
    # What deadwax measured of each FLAC it checked for being a "fake" (src/audio_check.py, kept in memory and
    # judged by src/audio_check_kept.py). A failure here costs a measurement kept for next time, never
    # anything of the library: the caller keeps the verdict in memory and carries on.

    async def audio_check_all(self, shape: int) -> list[dict] | None:
        """Every kept row of this shape (audio_check.SHAPE) - rows of another are measured again, so they
        are not read. None when they can't be read (asked again later), [] when there are none."""
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                return [dict(row) for row in connection.execute("SELECT * FROM audio_check WHERE shape = ?", (shape,))]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read the songs' audio checks: {e}")
            return None

    async def audio_check_put(self, row: dict) -> bool:
        """One song's check kept (replacing what was kept under its key). False on any failure."""
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO audio_check (audio_key, shape, state, rate, bits, bits_used, channels, "
                    "band_hz, bands, spectra, peak, seconds, why, checked_at) "
                    "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    (row["audio_key"], row["shape"], row["state"], row["rate"], row["bits"], row["bits_used"],
                     row["channels"], row["band_hz"], row["bands"], row["spectra"], row["peak"], row["seconds"],
                     row.get("why"), row.get("checked_at") or _now()))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep a song's audio check: {e}")
            return False


    # ===== descriptions (2.0.13) =============================================
    #
    # Wikipedia's words and Wikidata's subtitle for an artist or an album (src/routes/describe.py). A failure here
    # costs a description kept for next time, never the page: the route asks Wikipedia instead, and keeps nothing.

    async def description_get(self, key: str) -> dict | None:
        """The description kept under `key` - {text, url, subtitle, fetched_at}, all but fetched_at None for a
        kept "none" - or None when none is kept (or it can't be read)."""
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute("SELECT text, url, subtitle, fetched_at FROM descriptions WHERE key = ?",
                                         (key,)).fetchone()
            return dict(row) if row else None

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read a kept description: {e}")
            return None

    async def description_put(self, key: str, text: str | None, url: str | None, fetched_at: float,
                              subtitle: str | None = None) -> bool:
        """A description kept (replacing what was kept under `key`); `text` and `subtitle` None keeps "there is
        none"."""
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO descriptions (key, text, url, subtitle, fetched_at) VALUES (?, ?, ?, ?, ?)",
                    (key, text, url, subtitle, fetched_at))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep a description: {e}")
            return False


    # ===== AutoEq (2.1.7) ====================================================
    #
    # AutoEq's list, its commit, and the profiles fetched at it (src/routes/eq.py). A failure here costs only what
    # was to be kept: the list still answers from memory, and a profile is asked of GitHub again.

    async def autoeq_list_get(self) -> dict | None:
        """The kept list - {sha, fetched_at, results: [{id, name, source, rig, form, path, folded}]} - or None when
        none is kept (or it can't be read)."""
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                meta = connection.execute("SELECT sha, fetched_at FROM autoeq_meta WHERE one = 1").fetchone()
                if meta is None:
                    return None
                rows = connection.execute(
                    "SELECT id, name, source, rig, form, path, folded FROM autoeq_list ORDER BY rowid").fetchall()
            return {"sha": meta["sha"], "fetched_at": float(meta["fetched_at"]), "results": [dict(row) for row in rows]}

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read AutoEq's kept list: {e}")
            return None

    async def autoeq_list_put(self, sha: str, fetched_at: float, results: list[dict]) -> bool:
        """A new list, at a new commit, in place of the old - and every kept profile dropped with it - in one
        transaction."""
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute("DELETE FROM autoeq_list")
                connection.executemany(
                    "INSERT OR REPLACE INTO autoeq_list (id, name, source, rig, form, path, folded) "
                    "VALUES (:id, :name, :source, :rig, :form, :path, :folded)", results)
                connection.execute("INSERT OR REPLACE INTO autoeq_meta (one, sha, fetched_at) VALUES (1, ?, ?)",
                                   (sha, fetched_at))
                connection.execute("DELETE FROM autoeq_profile")
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep AutoEq's list: {e}")
            return False

    async def autoeq_list_seen(self, sha: str, fetched_at: float) -> bool:
        """master's commit found to be the kept one's: only the time moves."""
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute("UPDATE autoeq_meta SET fetched_at = ? WHERE one = 1 AND sha = ?", (fetched_at, sha))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep when AutoEq's list was checked: {e}")
            return False

    async def autoeq_profile_get(self, result_id: str) -> dict | None:
        """A kept profile - {sha, text, fetched_at} - or None."""
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute("SELECT sha, text, fetched_at FROM autoeq_profile WHERE id = ?",
                                         (result_id,)).fetchone()
            return dict(row) if row else None

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read a kept AutoEq profile: {e}")
            return None

    async def autoeq_profile_put(self, result_id: str, sha: str, text: str, fetched_at: float) -> bool:
        if not self.available:
            return False

        def write():
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO autoeq_profile (id, sha, text, fetched_at) VALUES (?, ?, ?, ?)",
                    (result_id, sha, text, fetched_at))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep an AutoEq profile: {e}")
            return False


    # ===== Last.fm's kept answers (2.1.36) ===================================
    #
    # src/lastfm_kept.py's. A failure here costs only what was to be kept: the answer is still given, and asked of
    # Last.fm again next time.

    async def lastfm_get(self, key: str, now: float, touch_after: float = 3600.0) -> dict | None:
        """The answer kept under `key` - {body, fetched_at}, body None for a kept "not known" - or None when none is
        kept (or it can't be read). Read, it is used: `used_at` moves to `now` once it is `touch_after` old."""
        if not self.available:
            return None

        def read():
            with self._connect() as connection:
                row = connection.execute("SELECT body, fetched_at, used_at FROM lastfm_kept WHERE key = ?",
                                         (key,)).fetchone()
                if row is not None and now - row["used_at"] >= touch_after:
                    connection.execute("UPDATE lastfm_kept SET used_at = ? WHERE key = ?", (now, key))
            return {"body": row["body"], "fetched_at": float(row["fetched_at"])} if row else None

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read a kept Last.fm answer: {e}")
            return None

    async def lastfm_put(self, key: str, body: str | None, fetched_at: float) -> bool:
        """An answer kept under `key`, in place of what was (`body` None keeps "not known") - used as it is kept."""
        if not self.available:
            return False

        def write():
            #? measured here, inside the try: a string UTF-8 can't hold fails the write, never the caller
            size = len(key.encode()) + (len(body.encode()) if body is not None else 0)
            with self._connect() as connection:
                connection.execute(
                    "INSERT OR REPLACE INTO lastfm_kept (key, body, fetched_at, used_at, size) VALUES (?, ?, ?, ?, ?)",
                    (key, body, fetched_at, fetched_at, size))
            return True

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to keep a Last.fm answer: {e}")
            return False

    async def lastfm_trim(self, most: int, down_to: int) -> int:
        """Past `most` bytes, the answers used longest ago dropped until `down_to` is left - how many were."""
        if not self.available:
            return 0

        def write():
            with self._connect() as connection:
                total = connection.execute("SELECT COALESCE(SUM(size), 0) FROM lastfm_kept").fetchone()[0]
                if total <= most:
                    return 0
                dropped = []
                for row in connection.execute("SELECT key, size FROM lastfm_kept ORDER BY used_at, fetched_at"):
                    if total <= down_to:
                        break
                    dropped.append((row["key"],))
                    total -= row["size"]
                connection.executemany("DELETE FROM lastfm_kept WHERE key = ?", dropped)
            return len(dropped)

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to trim Last.fm's kept answers: {e}")
            return 0

    async def lastfm_clear(self, keep_prefix: str | None = None) -> int:
        """Every kept answer gone - or, with `keep_prefix`, every one whose key doesn't begin with it (an older
        shape's). How many went."""
        if not self.available:
            return 0

        def write():
            with self._connect() as connection:
                if keep_prefix is None:
                    return connection.execute("DELETE FROM lastfm_kept").rowcount
                return connection.execute("DELETE FROM lastfm_kept WHERE substr(key, 1, ?) != ?",
                                          (len(keep_prefix), keep_prefix)).rowcount

        try:
            return await asyncio.to_thread(write)
        except Exception as e:
            logger.error(f"failed to empty Last.fm's kept answers: {e}")
            return 0

    async def lastfm_kept_rows(self) -> list[dict]:
        """Every kept row - key, body, fetched_at, used_at, size - used longest ago first (what the tests read)."""
        if not self.available:
            return []

        def read():
            with self._connect() as connection:
                rows = connection.execute(
                    "SELECT key, body, fetched_at, used_at, size FROM lastfm_kept ORDER BY used_at, key").fetchall()
            return [dict(row) for row in rows]

        try:
            return await asyncio.to_thread(read)
        except Exception as e:
            logger.error(f"failed to read Last.fm's kept answers: {e}")
            return []


#? slskd reports a stopped transfer as "Completed, <substate>". "Succeeded" is the only good
#? one; every other substate is TERMINAL - a transfer sitting in one will never move again.
#?
#? Treating an unrecognised substate as "still going" is not a harmless omission. A rejected
#? download sat in the queue reporting that it hadn't started yet, indefinitely: it was neither
#? done nor failed, so no transition fired, and because slskd WAS reporting the transfer the
#? unmatched-transfer grace period never applied either. It could only ever be cleared by hand.
#?
#? So: if slskd grows another substate, it belongs in here. An unknown one is a stuck job.
TRANSFER_FAILURE_REASONS = {
    "Rejected": "the peer refused to send it",
    "TimedOut": "the peer stopped responding",
    "Errored": "the transfer errored",
    "Cancelled": "the transfer was cancelled",
}


def transfer_failure(state: str | None) -> str:
    """
    Why this transfer stopped for good, or '' if it hasn't stopped badly.

    Substring matching, like the rest of the state handling here, because slskd composes the
    string ("Completed, Rejected") and has changed the composition between versions.
    """
    text = state or ""
    return next((reason for key, reason in TRANSFER_FAILURE_REASONS.items() if key in text), "")


def summarize_transfers(job: dict, transfers_by_user: dict[str, list[dict]]) -> dict:
    """
    Work out how a job is doing from slskd's live transfer list.

    Progress is derived on read rather than stored, because it changes constantly and
    writing every tick to sqlite would be pure churn for data that slskd already owns.
    Matching is on (username, filename) since that's the only identity slskd exposes.
    """
    wanted = {f["filename"] for f in job["files"]}
    transfers = [t for t in transfers_by_user.get(job["username"], []) if t.get("filename") in wanted]

    if not transfers:
        return {
            "progress": 0.0,
            "state": None,
            "speed": 0,
            "bytes_transferred": 0,
            "files_done": 0,
            "files_total": len(wanted),
            #? present even here so every caller can read them without a .get() default, and
            #? so "no transfers" can never be mistaken for "no failures worth reporting"
            "files_failed": 0,
            "failure_reason": None,
            "matched": False,
        }

    done = sum(1 for t in transfers if "Completed, Succeeded" in (t.get("state") or ""))
    reasons = [reason for reason in (transfer_failure(t.get("state")) for t in transfers) if reason]

    return {
        # average over everything we asked for, not just what slskd currently reports, so a
        # job whose files haven't been picked up yet doesn't read as further along than it is
        "progress": sum(t.get("percentComplete", 0) or 0 for t in transfers) / max(len(wanted), 1),
        "state": transfers[0].get("state"),
        # slskd's averageSpeed is cumulative (bytes moved / elapsed), so it only ever climbs
        # and never reflects what's happening right now. Report the raw byte count instead and
        # let the caller derive a real rate from the change between two samples.
        "speed": sum(t.get("averageSpeed", 0) or 0 for t in transfers),
        "bytes_transferred": sum(t.get("bytesTransferred", 0) or 0 for t in transfers),
        "files_done": done,
        "files_total": len(wanted),
        "files_failed": len(reasons),
        #? The first one. Files in a folder fail together and for the same cause - a peer that
        #? refuses one refuses all of them - so listing every reason would just repeat itself.
        "failure_reason": reasons[0] if reasons else None,
        "matched": True,
    }


def settled_transfer_ids(job: dict, transfers_by_user: dict[str, list[dict]]) -> tuple[list[str], int]:
    """
    A job's transfers slskd still lists, split by whether it can let go of them yet.

    Returns (ids that have SETTLED - any "Completed, ..." state - and so can be removed from
    slskd's list, how many are still listed but not settled). slskd will only remove a transfer
    once it has completed, and a cancelled one gets there a moment AFTER the cancel returns -
    see tidy_cancelled_transfers in poller.py for why that moment is the whole problem.
    """
    wanted = {f["filename"] for f in job.get("files") or []}
    settled: list[str] = []
    unsettled = 0

    for transfer in transfers_by_user.get(job.get("username", ""), []):
        if transfer.get("filename") not in wanted or not transfer.get("id"):
            continue
        if "Completed" in str(transfer.get("state") or ""):
            settled.append(transfer["id"])
        else:
            unsettled += 1

    return settled, unsettled


def index_transfers_by_user(downloads: list[dict]) -> dict[str, list[dict]]:
    """Flatten slskd's user -> directories -> files shape into user -> files."""
    by_user: dict[str, list[dict]] = {}

    for entry in downloads or []:
        username = entry.get("username", "")
        files = []

        for directory in entry.get("directories", []) or []:
            files.extend(directory.get("files", []) or [])

        by_user.setdefault(username, []).extend(files)

    return by_user
