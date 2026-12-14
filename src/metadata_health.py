"""
Which albums still need their metadata seen to, and why.

The library view could tell you what you have. It could not tell you what was *wrong* with
what you have - so finding the album that arrived with no MusicBrainz id, or the one still
filed under its pressing's year rather than the album's, meant opening the editor on every
album in turn and reading its current-state line. That is the same "open it and check"
busywork that made Lidarr's release picker useless, reproduced inside deadwax.

Everything here is a pure function over the album dicts library.py already produces. No
filesystem, no MusicBrainz, no Navidrome (which folders it lists is handed in - see
navidrome_listing.py), so the whole rule set is testable from fixtures - the same reason
matching.py and editions.py are pure.

Three rules keep this honest:

  **An issue names something a human can fix, and says how.** `no_release` is actionable:
  open the editor, pick the release. A vague "this looks wrong" is not, and a queue full of
  those is a queue you learn to ignore.

  **An issue is derived, never stored.** The only thing persisted about an album is that you
  chose to IGNORE it (store.py::album_review). A fixed album therefore leaves the queue on
  its own the next time it is scanned, rather than waiting for something to remember to
  unmark it - which is the failure mode of every "needs attention" flag that is written down.

  **Severity orders the queue, it does not hide anything.** An album with no release id has
  five other issues downstream of that one fact; they are all reported, because suppressing
  them would mean the count changes as you fix things in a way that looks like new problems
  appearing.
"""

from pathlib import Path

from src import audio_check
from src.library import edition_from_dirname
from src.organizer import album_folder_template, build_album_dirname, country_in_folder, sanitize_filename

#? Severities. Only used to sort - the queue shows everything it finds.
#?   3  the album is not identified. Nothing else about it can be checked against anything.
#?   2  identified but wrong or incomplete, in a way that changes where it is filed.
#?   1  cosmetic or recoverable. Worth fixing, never worth blocking on.
BLOCKING, WRONG, COSMETIC = 3, 2, 1

#? code -> what it means and how bad it is. The interface renders `label` and `hint` straight
#? out of the /albums response rather than keeping its own copy - three places already share
#? the edition vocabulary and that has been a recurring source of silent drift, so this one
#? stays server-side and travels with the data.
ISSUE_TYPES: dict[str, dict] = {
    #? (2.0.8, UX batch 5) each hint a sentence or two in plain words - what is wrong, then what fixes it, named as
    #? the app names it - never a tag's name; the labels say the problem as a person would ("Not matched to
    #? MusicBrainz", not "No release id"). The one place they are read as text is Edit album's Release tab, so none
    #? sends you there (it reads "Find their release and apply it", not "in Edit album's Release tab"); the Artwork
    #? tab says for itself that an unmatched album has to be matched first. tests/test_metadata_health.py holds them.
    "no_release": {
        "label": "Not matched to MusicBrainz",
        "hint": "These files were never matched to a release on MusicBrainz, so nothing else about them can be "
                "checked. Find their release and apply it.",
        "severity": BLOCKING,
    },
    "no_artist_tag": {
        "label": "No artist tag",
        "hint": "Not one file names an artist, so the name shown here comes from the folder. Renaming the folder "
                "would rename the album.",
        "severity": BLOCKING,
    },
    "mixed_tags": {
        "label": "Mixed tags",
        "hint": "The files in this folder disagree about which album they belong to - usually two albums are "
                "sharing one folder.",
        "severity": BLOCKING,
    },
    #? 2.0.0-player.46: the app's library is Navidrome's, so a folder Navidrome doesn't list is out of
    #? the app's reach - raised from what navidrome_listing.py says (the route passes it in as
    #? `unlisted`), never stored. WRONG rather than BLOCKING: the album may be perfectly identified.
    "not_in_navidrome": {
        "label": "Not in Navidrome",
        "hint": "Navidrome doesn't list this album, so the app can't show or play it. Navidrome may not "
                "have scanned it yet (start a scan in Navidrome), may not be able to read its files "
                "(check they can be read by the user Navidrome runs as), or the folder is outside "
                "Navidrome's music folder (point Navidrome at the same folder as LIBRARY_PATH).",
        "severity": WRONG,
    },
    #? (3.0.8) "fake" FLACs, raised from the songs' kept audio checks (src/audio_check.py album_verdict - the
    #? route passes the verdicts in as `checks`), never stored. Each hint is the general case; WHAT WAS
    #? MEASURED on an album travels with the album, as `audio_check.evidence[code]` - a sentence the pages draw
    #? in the hint's place. WRONG, not BLOCKING: the album may be perfectly identified, and it is a likelihood,
    #? never proof. Not COSMETIC: it is the one issue about the sound itself. Title Case, as the spec has them.
    "looks_lossy": {
        "label": "Looks Like a Lossy Copy",
        "hint": "At least half of this album's songs stop dead at a frequency where MP3 and AAC encoders cut "
                "the sound off, and a CD rip tails away instead. It was probably made from a lossy file and "
                "saved as FLAC. It is a likelihood, not proof: ignore it if you trust this copy, or get another.",
        "severity": WRONG,
    },
    "padded_24bit": {
        "label": "24-Bit in Name Only",
        "hint": "At least half of this album's songs say they are 24-bit and use no more than 16 of the bits: "
                "16-bit files padded out. They sound exactly as the 16-bit copy does and take more room.",
        "severity": WRONG,
    },
    "looks_upsampled": {
        "label": "Looks Upsampled",
        "hint": "At least half of this album's songs have a hi-res sample rate and hold nothing above what a "
                "CD holds: CD-rate files stretched. They sound as the CD-rate copy does and take more room.",
        "severity": WRONG,
    },
    "split_discs": {
        "label": "Split across folders",
        "hint": "This folder holds only some discs of a release whose other discs are in another folder. "
                "Applying the release merges them into one.",
        "severity": WRONG,
    },
    "artist_split": {
        "label": "Artist under two names",
        "hint": "This artist's albums are in folders under more than one name - usually a rename, like "
                "Kanye West and Ye. Move albums to … on the artist's page moves them all under the name "
                "MusicBrainz uses now.",
        "severity": WRONG,
    },
    "misfiled": {
        "label": "Folder name doesn't match the tags",
        "hint": "The folder isn't named the way its tags say it should be, so its name and its files tell "
                "different stories. Applying a release renames it to match.",
        "severity": WRONG,
    },
    "no_original_year": {
        "label": "No original year",
        "hint": "The tags don't record the album's first year - the year its folder is named after. Applying a "
                "release writes it.",
        "severity": WRONG,
    },
    "no_year": {
        "label": "No year",
        "hint": "No file says when it was released, so this album has no year at all.",
        "severity": WRONG,
    },
    "untitled_tracks": {
        "label": "Untitled tracks",
        "hint": "Some files have no title, so the titles shown are their file names. Applying a release "
                "writes the real ones.",
        "severity": WRONG,
    },
    "unnumbered_tracks": {
        "label": "Unnumbered tracks",
        "hint": "Some files have no track number, so the running order here is alphabetical rather than "
                "the album's.",
        "severity": COSMETIC,
    },
    "no_art": {
        "label": "No cover art",
        "hint": "There's no cover beside the tracks and none inside them. Get cover, on the Artwork tab, fetches "
                "one from the Cover Art Archive.",
        "severity": COSMETIC,
    },
}


def expected_dirname(album: dict) -> str:
    """
    What the organizer would call this folder, given the tags the files actually carry.

    Built through the organizer's own `build_album_dirname` rather than by string-formatting
    the same convention a second time. Two copies of the folder rule would drift, and the
    whole point of the check below is to notice when a folder and its contents disagree - a
    check that quietly used a different convention would be worse than none.

    The edition comes from the folder's own `[...]` suffix rather than from `album["edition"]`,
    because the scanner rewrites that field to "Standard" for an unlabelled folder that has
    labelled siblings. Reading the suffix keeps this comparing the folder against the tags
    instead of against a display decision made downstream of it.
    """
    return build_album_dirname({
        "album": album.get("album") or "",
        "year": album.get("year") or "",
        "original_year": album.get("original_year") or "",
        "edition_label": edition_from_dirname(Path(album.get("path") or "").name),
    })


def settings_read() -> tuple:
    """
    (2.1.48) The settings inspect_album() reads, as a value: the folder template and whether a country may
    name a folder - both through expected_dirname(), the only place a setting reaches a verdict here. What
    a count kept of attach_issues' answer is kept by, beside the albums, the reviews and Navidrome's listing
    (routes/library.py queue_summary). A setting this file comes to read is added here.
    """
    return (album_folder_template(), country_in_folder())


def _is_misfiled(album: dict) -> bool:
    """True when the folder's name disagrees with what its tags say it should be."""
    path = Path(album.get("path") or "")

    #? An album sitting directly in the library root has no artist folder at all, which is
    #? off-convention by definition - and `.parent.name` is "" there, so this also stops the
    #? comparison below from reading as a match by accident.
    if path.parent.name != sanitize_filename(album.get("artist"), "Unknown Artist"):
        return True

    return path.name != expected_dirname(album)


def _has_no_artist_tag(album: dict) -> bool:
    """
    True when no file names an artist, so the displayed name came from the folder.

    read_album_dir falls back to the parent directory's name in that case, which is a
    reasonable guess and completely indistinguishable from a real tag once it has been made -
    hence checking the tracks rather than the album's resolved artist.
    """
    tracks = album.get("tracks") or []

    if not tracks:
        return False

    return not any(
        (track.get("artist") or "").strip() or (track.get("albumartist") or "").strip()
        for track in tracks
    )


def inspect_album(album: dict, unlisted: bool = False, audio: tuple[str, ...] | list[str] = ()) -> list[str]:
    """
    Every issue this album has, worst first.

    Takes one album dict as `library.scan_library` reports it, including its tracks. Order is
    by severity so the interface can show the most useful two or three without deciding for
    itself which those are.

    `unlisted` is Navidrome not listing the folder - a fact about Navidrome, not the files, so
    it is handed in (navidrome_listing.py works it out) rather than read off the album.

    `audio` (3.0.8) is the issue codes its songs' kept audio checks raise - looks_lossy, padded_24bit,
    looks_upsampled (audio_check.album_verdict's `issues`) - handed in the same way: what was measured is
    kept by the song's audio, not on the album, and attach_issues() works it out.
    """
    tracks = album.get("tracks") or []
    found: list[str] = []

    if not (album.get("release_mbid") or "").strip():
        found.append("no_release")

    if _has_no_artist_tag(album):
        found.append("no_artist_tag")

    if album.get("mixed_tags"):
        found.append("mixed_tags")

    if unlisted:
        found.append("not_in_navidrome")

    found.extend(code for code in audio if code in ISSUE_TYPES)

    #? set by library._mark_multi_edition, which is the one place that sees the other folders
    if album.get("split_discs"):
        found.append("split_discs")

    #? set by library._mark_artist_under_two_names, which sees every album at once
    if album.get("artist_folders"):
        found.append("artist_split")

    if _is_misfiled(album):
        found.append("misfiled")

    if not (album.get("original_year") or "").strip():
        found.append("no_original_year")

    if not (album.get("year") or "").strip():
        found.append("no_year")

    #? counted during the scan, because a missing title tag is invisible afterwards - it falls
    #? back to the filename stem, which is frequently the same string a real title would be
    if album.get("untitled_tracks"):
        found.append("untitled_tracks")

    if any(track.get("position") is None for track in tracks):
        found.append("unnumbered_tracks")

    if not album.get("art"):
        found.append("no_art")

    found.sort(key=lambda code: -ISSUE_TYPES[code]["severity"])
    return found


def worst_severity(issues: list[str]) -> int:
    """The severity of the most serious issue in the list. 0 for none, which sorts last."""
    return max((ISSUE_TYPES[code]["severity"] for code in issues if code in ISSUE_TYPES),
               default=0)


def outstanding(issues: list[str], ignored: list[str]) -> list[str]:
    """
    The issues that still want attention, given what has been ignored on this album.

    Ignoring is per issue rather than per album on purpose: saying "yes, this bootleg will
    never be in MusicBrainz" should not also silence the day its cover art goes missing. An
    album with a new kind of problem comes back into the queue on its own.
    """
    muted = set(ignored or [])
    return [code for code in issues if code not in muted]


#? Every field attach_issues() puts on an album - what it decorates a scan's albums with, and so
#? (2.1.47) what tells two decorated scans of the same albums apart: decorations() below, which the
#? scan's route keeps its encoded answer by. A field added to attach_issues is added here
#? (tests/test_metadata_health.py holds the two together).
DECORATIONS = ("issues", "ignored_issues", "needs_attention", "severity", "first_seen", "imported", "reviewed",
               "audio_check")


def decorations(albums: list[dict]) -> tuple:
    """
    What attach_issues() said of each album, in the albums' order, as a value to compare: its path and
    every DECORATIONS field. Two scans of the same albums (library.generation) are the same answer
    exactly when this is equal - whatever the reviews, Navidrome's listing or a setting did to get there.
    """
    return tuple(
        (album.get("path"), tuple(album.get("issues") or ()), tuple(album.get("ignored_issues") or ()),
         album.get("needs_attention"), album.get("severity"), album.get("first_seen"),
         album.get("imported"), album.get("reviewed"), album.get("audio_check"))
        for album in albums
    )


def attach_issues(albums: list[dict], reviews: dict[str, dict] | None = None,
                  unlisted: set[str] | frozenset[str] | None = None, checks: dict | None = None) -> dict:
    """
    Give every album its issue list and review state, and summarise what the queue holds.

    Mutates the album dicts in place, which is safe for the same reason
    `library._mark_multi_edition` does it: the caller runs this over the *whole* list on every
    response, so a cached album can never carry a stale verdict. It is also the only way the
    interface can put a chip on a row without a second lookup table keyed on a path.

    `reviews` is what store.album_reviews() returned, keyed on the album's relative path. It
    is optional and an absent entry means "never seen, nothing ignored", so this works
    unchanged when the SQLite store could not be opened - the queue simply stops remembering
    what you ignored, exactly like downloads stop being tracked.

    `unlisted` is the paths of the albums Navidrome doesn't list (2.0.0-player.46 - navidrome_listing
    .NavidromeListing.unlisted), empty or None when Navidrome hasn't said: nothing is raised then.

    `checks` (3.0.8) is every checked song's verdict by audio key (audio_check_kept.verdicts() - a mapping
    of audio_check.Verdict), None or empty when nothing has been checked. Each album with a FLAC song is
    given `audio_check` - what its songs' checks came to (audio_check.AlbumVerdict.summary(): the counts,
    whether it is flagged, the issues it raises and each one's evidence in a sentence) - and an album
    with no FLAC song None. A song not checked yet raises nothing; it is counted as `unchecked`.
    """
    reviews = reviews or {}
    unlisted = unlisted or set()
    checks = checks or {}

    by_issue: dict[str, int] = {}
    needing = 0
    new_imports = 0

    for album in albums:
        review = reviews.get(album["path"]) or {}
        ignored = review.get("ignored_issues") or []

        audio = audio_check.album_of_tracks(album.get("tracks") or [], checks)
        issues = inspect_album(album, album["path"] in unlisted, audio.issues if audio is not None else ())
        remaining = outstanding(issues, ignored)

        album["issues"] = issues
        album["audio_check"] = audio.summary() if audio is not None else None
        album["ignored_issues"] = ignored
        album["needs_attention"] = bool(remaining)
        album["severity"] = worst_severity(remaining)
        album["first_seen"] = review.get("first_seen")
        #? filed by deadwax rather than found sitting there, and not yet looked at. This is
        #? what the tab badge counts, and the only reason the import source is recorded.
        album["imported"] = review.get("source") == "import"
        album["reviewed"] = bool(review.get("reviewed_at"))

        if remaining:
            needing += 1
            for code in remaining:
                by_issue[code] = by_issue.get(code, 0) + 1

        if album["imported"] and not album["reviewed"]:
            new_imports += 1

    return {
        "total": needing,
        "by_issue": by_issue,
        "new_imports": new_imports,
        "ignored_albums": sum(1 for a in albums if a["ignored_issues"]),
    }
