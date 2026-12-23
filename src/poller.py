"""
Background reconciliation of slskd transfers against tracked download jobs.

slskd never tells us anything; it only answers when asked. So a loop polls its transfer
list and watches for jobs crossing a boundary - first bytes moving, everything finished,
the peer giving up - and records the transition. Progress itself is deliberately not
persisted (see store.summarize_transfers); this only cares about state changes worth
reacting to.

Phase 3 hooks the organizer onto the queued -> complete transition.
"""

import asyncio
import time
from pathlib import Path

from src.api.slskd_endpoint import is_slskd_down
from src.config import Config
from src.flac_check import damage_reason
from src import audio_check_kept, replace_copy
from src.library import note_library_changed
from src.audio_check_kept import check_filed
from src.levels import measure_filed
from src.library_ledger import grant_job
from src.logger import logger
from src.lyrics import fetch_album_lyrics
from src.matching import AUDIO_EXTENSIONS, file_extension
from src.organizer import (file_identity, organize_job, plan_organization, remove_empty_incomplete_dirs,
                           remove_incomplete_downloads)
from src.peer_speed import RateAccumulator, measured_rate, observe
from src.source_compare import moved_words, next_source, source_facts
from src.store import (RETRYABLE_STATUSES, SOURCE_KEYS, index_transfers_by_user, settled_transfer_ids,
                       summarize_transfers)
from src.store_index import (already_have, filing_finished, filing_started, index_folder, release_lock,
                             retry_pending_finished, retry_pending_started)


POLL_INTERVAL_SECONDS = 5.0

#? a job whose files slskd has never heard of is usually a peer that went offline between
#? queueing and transferring. Give it a while before calling it, since a long queue can
#? legitimately sit unreported for a bit.
UNMATCHED_GRACE_POLLS = 24


async def poll_downloads_once(
    slskd_client,
    store,
    missing_counts: dict[int, int],
    rate_samples: dict[int, RateAccumulator] | None = None,
) -> None:
    """
    One reconciliation pass.

    `rate_samples` carries the peer-speed measurement across polls, the same way
    `missing_counts` carries the grace period. Optional so the existing callers and tests that
    do not care about measurement keep working unchanged; when it is omitted, nothing is
    measured and nothing is recorded.
    """
    #? (damaged downloads, review) first, any refused copy whose move to its next source a stop cut off
    await resume_moves(store, slskd_client)
    #? (F4) and any replace whose listener has said to go on
    await resume_replacements(store, slskd_client)

    open_jobs = await store.open_jobs()

    if not open_jobs:
        missing_counts.clear()
        #? Nothing is in flight, so no half-finished measurement can still be valid. Clearing
        #? here is what stops the dict growing for the life of the process.
        if rate_samples is not None:
            rate_samples.clear()
        return

    downloads = await slskd_client.get_downloads(job["username"] for job in open_jobs)
    transfers_by_user = index_transfers_by_user(downloads)

    for job in open_jobs:
        job_id = job["id"]
        summary = summarize_transfers(job, transfers_by_user)
        label = f"{job['artist']} - {job['album']}"

        if not summary["matched"]:
            missing_counts[job_id] = missing_counts.get(job_id, 0) + 1

            if missing_counts[job_id] >= UNMATCHED_GRACE_POLLS:
                logger.error(
                    f"gave up on {label}: slskd never reported these transfers, "
                    f"the peer is probably gone",
                    extra={"frontend": True, "src": "slskd"},
                )
                missing_counts.pop(job_id, None)
                if rate_samples is not None:
                    rate_samples.pop(job_id, None)
                await _fail(slskd_client, store, job, "no transfers reported by slskd")

            continue

        missing_counts.pop(job_id, None)

        #? Sampled on every matched poll, whatever the job's state. Intervals where the
        #? counter did not move are excluded inside observe() rather than here, because
        #? "queued" and "moving but slskd hasn't refreshed" are indistinguishable from out
        #? here and must be treated identically.
        if rate_samples is not None:
            rate_samples[job_id] = observe(
                rate_samples.get(job_id), summary["bytes_transferred"], time.monotonic()
            )

        if summary["files_done"] >= summary["files_total"]:
            #? said once, not at every poll while slskd is still moving its songs in (_ARRIVING)
            if job_id not in _ARRIVING:
                logger.info(f"finished downloading {label}", extra={"frontend": True, "src": "slskd"})
            await _settle_peer_speed(job, store, rate_samples)
            #? (F4, C's review M1) this pass read its jobs once, and a filing or a check before this job's turn
            #? can take minutes: a download cancelled (or moved to another source) since is not finished, and
            #? nothing of it is checked, replaced or filed - decided in the statement that writes `complete`
            if await store.settle_open(job_id, "complete", username=job.get("username")):
                await _organize_if_enabled(job, store, slskd_client)
            continue

        #? Nothing is still moving and not everything arrived. Reaching a terminal status here
        #? is the whole point: a rejected transfer is reported by slskd forever without ever
        #? changing, so a job that doesn't act on it waits for a file that is never coming and
        #? shows "queued" indefinitely - which reads as "hasn't started yet" rather than as the
        #? refusal it is.
        if summary["files_failed"] and summary["files_done"] + summary["files_failed"] >= summary["files_total"]:
            reason = summary.get("failure_reason") or "the transfer failed"

            #? a partial arrival is a different situation from an outright refusal, and the
            #? files that DID land are still sitting in slskd's folder
            detail = (
                f"{reason} ({summary['files_done']} of {summary['files_total']} file(s) arrived)"
                if summary["files_done"]
                else reason
            )

            logger.error(
                f"download of {label} failed: {detail}",
                extra={"frontend": True, "src": "slskd"},
            )
            #? A partial arrival still measured a real rate, and a peer that half-sends is
            #? exactly one you want a number for next time. A refusal that moved no bytes
            #? measures nothing and records nothing - see measured_rate().
            await _settle_peer_speed(job, store, rate_samples)
            await _fail(slskd_client, store, job, detail)
            continue

        if job["status"] == "queued" and summary["progress"] > 0:
            logger.info(f"downloading {label}", extra={"frontend": True, "src": "slskd"})
            await store.settle_open(job_id, "downloading", username=job.get("username"))


async def _fail(slskd_client, store, job: dict, error: str) -> None:
    """
    Mark a download failed, and move it to its next peer when AUTO_RETRY_PEER says to. From just
    before the status is written until the retry has had its turn, the job counts as still coming
    (store_index.retry_pending - 2.0.0-player.49): "downloading now" counts a failed download with a
    retry pending, so a second person's Get in that moment joins it rather than starting another
    download for the retry to then refuse.
    """
    pending = _retries_by_itself(job)
    if pending:
        retry_pending_started(job["id"])
    try:
        #? (C's review M1) only a download still open, from the source this pass saw: one cancelled since stays
        #? cancelled, and is not started again by AUTO_RETRY_PEER
        if await store.settle_open(job["id"], "failed", error, job.get("username")):
            await _auto_retry(slskd_client, store, job)
    finally:
        if pending:
            retry_pending_finished(job["id"])


async def _settle_peer_speed(
    job: dict, store, rate_samples: dict[int, RateAccumulator] | None
) -> None:
    """
    Write out what this peer actually gave us, and forget the working state.

    Called on every terminal transition rather than only on success, because a transfer that
    half-arrived measured a perfectly real rate while it was moving.

    Never raises and never blocks the transition. The download has already happened; failing
    to note the speed down is not a reason to report anything about the job differently.
    """
    if rate_samples is None:
        return

    state = rate_samples.pop(job["id"], None)
    rate = measured_rate(state)

    #? None means it never moved long enough to say anything - a refusal, or a transfer that
    #? died in its first tick. Recording a 0 there would put "this peer gives you nothing" on
    #? a candidate row as though it had been measured.
    if rate is None:
        return

    try:
        await store.record_peer_speed(job["username"], rate)
        logger.debug(f"measured {rate / 1024:.0f} KB/s from {job['username']}")

    except Exception as e:
        logger.debug(f"could not record the speed measured from {job['username']}: {e}")


#? What a filed download's row says when it didn't file cleanly - NAMED, so the Requests tab's
#? `outcome` (job_outcome, below) is read from them and never parsed out of free text
#? (2.0.0-player.12). Each is part of a message written here; changing one changes the outcome.
#? Every track was already in the album folder: "already in the store: all 10 track(s) ..."
ALREADY_THERE = "already in the store"
#? Some files didn't file: "2 file(s) failed to organize" - and the rest did
FAILED_TO_ORGANIZE = "file(s) failed to organize"
#? ...said after it when no TRACK landed, so a download whose music never reached the library
#? doesn't read as partly filed - a cover alone makes a folder, never an album (the poller
#? enrols nothing for one either). True whether a cover landed or nothing did.
NO_TRACK_FILED = "no track was filed"
#? the end of the all-duplicates and all-skipped messages
NOTHING_FILED = "nothing was filed"
#? (named in 2.0.0-player.51) nothing placed and nothing already there - usually SLSKD_DOWNLOAD_PATH...
NOTHING_ORGANIZED = "nothing could be organized, check SLSKD_DOWNLOAD_PATH"
#? ...and filing that raised: "organize failed: <why>"
ORGANIZE_FAILED = "organize failed:"
#? (2.1.13) refused before anything moved: a folder of the download is read-only to deadwax, and filing always
#? moves. Two causes (review): a `:ro` /downloads, or - likelier, with no `:ro` anywhere - a folder slskd made
#? as its own user that deadwax's PUID/PGID can't write; the event log names which (organizer.why_cannot_move_out_of).
#? Not `not_filed` (job_outcome): another source would land in the same place and be refused the same way. Filed
#? by itself once the folder can be written (refile_refused) - never "get it again", which downloads a second copy.
READ_ONLY_DOWNLOADS = "deadwax can't move files out of slskd's download folder, nothing was moved - drop :ro, or run slskd and deadwax as the same PUID/PGID; it is filed by itself once fixed"
#? (2.1.13, review) refused before anything moved: SLSKD_DOWNLOAD_PATH and LIBRARY_PATH overlap, so a move out of
#? slskd's folder could take music out of the library (organizer.folders_overlap). Filed by itself once fixed.
FOLDERS_OVERLAP = "slskd's download folder and the library overlap, nothing was moved - set SLSKD_DOWNLOAD_PATH and LIBRARY_PATH to separate folders; it is filed by itself once fixed"
#? the refusals filing makes before anything moves - the download still whole in slskd's folder, so filing it
#? later files it as it would have been (refile_refused)
REFUSED_FILING = (READ_ONLY_DOWNLOADS, FOLDERS_OVERLAP)
#? (2.0.0-player.51) the errors job_outcome's `not_filed` takes, as SQL LIKE patterns - what list_jobs reads
#? the runners-up of, with logins on, beside failed and cancelled. A pattern may match a little more than
#? the exact test (LIKE folds case; `_` is any character), never less: retryable() decides.
NOT_FILED_PATTERNS = (NOTHING_ORGANIZED, f"{ORGANIZE_FAILED}%", f"%, {NO_TRACK_FILED}")


def _is_manual(job: dict, plan: dict) -> bool:
    """(2.1.40) Whether a job is a manual search's download - its stored release says so (`manual`, kept
    only when true - routes/download.py enqueue), and so does the plan filed from it (organizer)."""
    return bool((job.get("release") or {}).get("manual") or plan.get("manual"))


#? (damaged downloads, review) jobs whose songs slskd was still moving into its folder at the last poll
_ARRIVING: set[int] = set()


async def _organize_if_enabled(job: dict, store, slskd_client=None) -> None:
    """
    Hand a finished download to the organizer.

    Kept off the critical path deliberately: a job that downloaded fine but failed to file
    itself is recorded as such and left on disk in slskd's folder, rather than being marked
    failed as though the download itself had gone wrong. Those are different problems and
    want different fixes.

    One exception (damaged downloads, 27 Nov): a download with a damaged song is not the filing's problem but
    the copy's, and another source can send a whole one - so it is refused and moved on (_refuse_damaged), which
    needs `slskd_client`; without one it is refused and left failed.
    """
    if not Config.organizing_enabled():
        if job.get("replaces"):
            #? (F4) nothing can be put in place: it waits, saying so, for "replace" once the server files again
            await _settle_replacement(store, job, job["replaces"],
                                      {"about": replace_copy.SERVER, "why": "filing", "words": replace_copy.NOT_FILING})
        return

    if job.get("replaces"):
        #? (F4) fetched to replace an album already held: checked where slskd left it, never filed
        await _check_replacement(job, store, slskd_client)
        return

    #? (damaged downloads, review) `organizing` with `checking` set while the songs are checked - nothing moved, so a
    #? stop here is checked again at start (check_again), never settled as INTERRUPTED_FILING
    await store.begin_filing_check(job["id"])

    #? the album folder being filed, from the moment the plan names it until the index has it: a
    #? scan landing mid-copy must not pair it with some other copy's tombstone (store_index)
    filing: list[str | None] = []

    async def plan_made(plan: dict) -> None:
        filing.append(filing_started(Config.LIBRARY_PATH or "", plan.get("album_dir")))
        #? the songs checked out and the filing itself starts: from here a stop is an interrupted filing
        await store.filing_began(job["id"])

    try:
        #? (damaged downloads, review) every refused copy's files, whichever job refused them, passed over
        refused = await store.refused_files()
        results = await organize_job(job, Config.SLSKD_DOWNLOAD_PATH, Config.LIBRARY_PATH, on_plan=plan_made,
                                     refused=refused)

        if results.get("arriving"):
            #? (review) slskd marks a transfer done before it moves the file into its folder, and between two mounts
            #? the move is a copy: nothing was checked or moved, and the next poll plans it again
            _ARRIVING.add(job["id"])
            await store.still_arriving(job["id"])
            return
        _ARRIVING.discard(job["id"])

        if results.get("damaged"):
            #? refused before anything was marked or moved (organize_job): nothing to index or give anyone
            await _refuse_damaged(slskd_client, store, job, results)
            return

        #? Whatever status the job ends on - organized, or complete with some files failed - the
        #? tracks that did land are in the library, and everything that has to know is told BEFORE
        #? the status is written.
        plan = results.get("plan") or {}
        album_id = None
        if results.get("organized"):
            #? The store index learns the folder (step 2): until the status moves on from
            #? `organizing` a Find of this release sees the job in flight, and after it the index has
            #? to say the album is here, or there is a moment where neither is true and a second
            #? download gets through.
            album_id = await index_folder(store, Config.LIBRARY_PATH, plan.get("album_dir"))
            #? Until 1.1.2 only a clean `organized` said so, so /owned went on answering from a
            #? snapshot without the album and the new-import badge never counted it. The page reacts
            #? to `organized` by asking /owned and the badge again, and must find both already
            #? knowing. The cache doesn't know about this folder yet, so the next "what do I own"
            #? asks the disk rather than the saved scan - see /library/owned.
            note_library_changed()
            #? a cover alone doesn't make the folder an album the scan would list, and a badge
            #? naming an album it can't show you is worse than no badge
            if results.get("tracks_organized"):
                await _enrol_for_review(job, results, store)
                #? (F4) who these songs came from, kept past the job's row - Find another copy leaves them out
                await store.record_album_source(album_id, job.get("username"), job.get("directory"))
                #? (2.0.0-player.62) its FLAC songs measured for the player's Normalization, in the
                #? background, so the album's first levelled play waits only for its make
                measuring = _measure_later(results, store)
                #? (3.0.8) and checked for being a lossy copy saved as FLAC, a padded 24-bit or an upsampled
                #? file, once that is done - so a suspect download is in Needs a look (notes/audio-check.md)
                _check_later(results, store, measuring)
        elif results.get("skipped") and plan.get("album_dir"):
            #? nothing filed, everything already there: the folder it was all in, for the grant below
            album_id = await index_folder(store, Config.LIBRARY_PATH, plan.get("album_dir"))
        if album_id is not None and _is_manual(job, plan):
            #? (2.1.40) a manual search's download is found by its job, never by a release it hasn't got: the
            #? album it ended in is recorded whatever the grant below gives - which writes nothing for a flag
            #? with logins off, or a break-glass request (the id bridge's `job_id`, /jobs' `filed_as`)
            await store.set_job_album(job["id"], album_id)
        #? (2.0.0-player.51) what it gives those who asked, before the status says how it ended - so the
        #? row never reads "filed" a poll before it says it's in their library
        await grant_job(store, job, results, album_id, bool(plan.get("same_release")), _filed_path(results))
        for key in filing:
            filing_finished(key)
        filing.clear()

        if results.get("overlap"):
            #? (2.1.13, review) refused before anything was searched or written (organize_job): slskd's
            #? folder and the library overlap
            await store.update_status(job["id"], "complete", FOLDERS_OVERLAP)

        elif results.get("read_only"):
            #? (2.1.13) refused before anything was written (organize_job): the files are all still in
            #? slskd's folder, and the row says what to change
            await store.update_status(job["id"], "complete", READ_ONLY_DOWNLOADS)

        elif results["failed"]:
            #? `organized` counts whatever landed, a cover included, so it is the TRACKS that say
            #? whether any of the album is in the library - the test the enrolment above makes.
            #? With none, the row says so rather than letting it read as partly filed. (A result
            #? without the count is taken as all audio: execute_plan always gives it.)
            message = f"{results['failed']} {FAILED_TO_ORGANIZE}"
            if not results.get("tracks_organized", results["organized"]):
                message = f"{message}, {NO_TRACK_FILED}"
            await store.update_status(job["id"], "complete", message)

        elif not results["organized"] and not results.get("skipped"):
            #? nothing was placed and nothing was already there - usually the download path
            #? doesn't actually point at slskd's files. Saying "organized" here would send
            #? the user looking for an album that was never filed.
            await store.update_status(job["id"], "complete", NOTHING_ORGANIZED)

        elif not results["organized"]:
            #? every file was skipped because something was already at its destination, so
            #? nothing from THIS download reached the library. That used to fall through to
            #? "organized" below and report a green, finished job for an album that never
            #? arrived - the failure mode that made a second edition of an album look like it
            #? had been filed when it had not.
            if results.get("duplicates"):
                #? every track was already in that album folder, perhaps in another format - the
                #? organizer wouldn't file a second copy beside the first (v1.0.1). Counted from
                #? the duplicates, not everything skipped: a cover.jpg already there is skipped too
                message = (f"{ALREADY_THERE}: all {results['duplicates']} track(s) were already "
                           f"there, {NOTHING_FILED}")
            else:
                message = f"all {results['skipped']} file(s) already existed, {NOTHING_FILED}"
            await store.update_status(job["id"], "complete", message)

        else:
            await store.update_status(job["id"], "organized")
            _fetch_lyrics_later(results)

    except Exception as e:
        logger.error(
            f"organizing {job['artist']} - {job['album']} failed: {e}",
            extra={"frontend": True, "src": "slskd"},
        )
        await store.update_status(job["id"], "complete", f"{ORGANIZE_FAILED} {e}")

    finally:
        for key in filing:
            filing_finished(key)


async def _refuse_damaged(slskd_client, store, job: dict, results: dict) -> None:
    """
    (Damaged downloads, asked for 27 Nov) A download with a damaged song, refused whole: nothing of it is filed, and
    the job moves to its next source by itself - whatever AUTO_RETRY_PEER says, and however the next source differs
    (James: "if the download file is bad, then it should go ahead and move to the next peer regardless") - with a
    message, on the row (the job's notice, or its error when it can't move) and in the event log, saying what was
    wrong and how the new source differs (src/source_compare.py).

    The refusal is ONE transaction (store.refuse_copy, review): the job failed with the reason, the source's
    `tried` entry saying why, the notice `moving`, and every file the copy left in slskd's folder in the store's
    refused_files - which every job's filings pass over, the next source's and a fresh Get's alike. The refused
    files stay in slskd's folder, as a cancelled download's do: its transfers leave slskd's list and its partials
    go where SLSKD_INCOMPLETE_PATH is set (the move's own tidy, or the same here). Then the move (_move_on); a stop
    between the two finds the notice still `moving`, and the next poll makes the move (resume_moves). Never raises.
    """
    plan = results.get("plan") or {}
    damaged = results.get("damaged") or []
    peer = job.get("username") or ""
    reason = damage_reason([d.get("kind") for d in damaged], plan.get("songs") or len(job.get("files") or []))
    said = _said(peer, reason)
    try:
        refused = await asyncio.to_thread(_identities, plan)
    except Exception:
        refused = []
    tried = [dict(entry) for entry in job.get("tried") or [{"username": peer, "directory": job.get("directory")}]]
    for entry in reversed(tried):
        if entry.get("username") == peer:
            entry["damaged"] = reason
            break
    else:
        tried.append({"username": peer, "directory": job.get("directory"), "damaged": reason})
    notice = {"kind": "damaged", "text": f"{said}.", "from": peer, "to": None, "reason": reason, "moving": True,
              "at": time.time()}
    try:
        written = await store.refuse_copy(job["id"], f"{said}.", tried, notice, [tuple(i) for i in refused], peer)
    except Exception as e:
        written = False
        logger.error(f"couldn't record the damaged copy of job {job.get('id')}: {e}")
    if not written:
        return
    await _move_on(slskd_client, store, {**job, "status": "failed", "error": f"{said}.", "tried": tried,
                                         "notice": notice})


def _said(peer: str, reason: str) -> str:
    """ "The copy from glassbeads was damaged (extra data after the end of 3 of 11 songs)" - every message's start."""
    return f"The copy from {peer} was damaged ({reason})"


async def _move_on(slskd_client, store, job: dict) -> None:
    """
    (Damaged downloads, review) A refused download moved to its next source: `job` failed with its notice still
    `moving` (store.refuse_copy). The notice is replaced by where it comes from now and how that source differs,
    or the job's error by why it can't move - and while sources are left that weren't asked (RETRY_ASKS at a time;
    slskd itself unreachable asks none), the notice says so and stays `moving`, so the next poll's resume_moves asks
    the next ones: it always moves on. Without `slskd_client` (nothing to ask) it is left for the next poll's
    resume_moves. Never raises.
    """
    notice = job.get("notice") or {}
    peer = notice.get("from") or job.get("username") or ""
    reason = notice.get("reason") or ""
    #? (F4) a copy refused for another reason than damage carries its own first sentence, and its kind
    said = notice.get("said") or _said(peer, reason)
    about = {"kind": notice.get("kind") or "damaged", "from": peer, "reason": reason,
             **({"said": notice["said"]} if notice.get("said") else {})}
    label = f"{job.get('artist')} - {job.get('album')}"
    if slskd_client is None:
        logger.warning(f"{label}: {said}. It moves to its next source at the next poll.",
                       extra={"frontend": True, "src": "slskd"})
        return
    retry_pending_started(job["id"])
    try:
        outcome = await retry_next_peer(slskd_client, store, job)
        if outcome["moved"]:
            compared = await _compare_move(store, job, outcome)
            text = f"{said}. {moved_words(compared)}" if compared else f"{said}. Now coming from {outcome['username']}."
            await _say_damaged(store, job, {
                **about, "text": text, "to": outcome["username"],
                **({key: compared[key] for key in NOTICE_KEYS} if compared else {}),
            })
            return
        if outcome["problem"] in (MOVED_ON, CLEARED):
            #? a click moved it (which cleared the notice), or the row went, while it was being moved: nothing to say
            return
        before = len(untried_alternatives(job))
        if before and (outcome.get("slskd_down") or 0 < outcome["left"] < before):
            #? (review) James's rule: it always moves on. Sources are left - the ones asked wouldn't send it (each
            #? recorded, so the next ones are asked), or slskd itself couldn't be reached (nobody recorded) - so the
            #? notice stays `moving`, and the next poll's resume_moves asks again (RETRY_ASKS at a time)
            waiting = (f"{said}. slskd couldn't be reached to ask the next source; it asks again shortly."
                       if outcome.get("slskd_down") else
                       f"{said}, and the sources asked next wouldn't send it; asking the next.")
            if notice.get("text") != waiting:
                await _say_damaged(store, job, {**about, "text": waiting, "to": None, "moving": True})
            return
        if not before:
            text = own = f"{said} and there is no other source."
        elif outcome["left"] == before:
            #? nobody was asked: the album is filed, or coming, some other way meanwhile (already_have)
            text = f"{said}, and it wasn't tried again: {outcome['problem']}."
            own = f"{said}, and it wasn't tried again."
        else:
            text = own = f"{said} and no other source would send it."
        if job.get("replaces"):
            #? (3.0.17) a replace's row says its own sentence in the error's place (replace_copy.row), so that
            #? sentence says how it ended too - or the row reads "The copy from X is the same copy you have." with
            #? no button and no word on why nothing follows. `own` leaves out a problem's words, which aren't the
            #? replace's to vouch for as a listener's; the job's error has them, as ever
            await store.replacement(job["id"], {**job["replaces"], "said": own}, "failed", text)
        else:
            await store.update_status(job["id"], "failed", text)
        await _say_damaged(store, job, {**about, "text": text, "to": None})
        #? the refused attempt tidied as a cancelled one is - the move does the same when it moves
        await _tidy_refused(slskd_client, job)
    except Exception as e:
        logger.error(f"couldn't move {label} on from the refused copy from {peer}: {e}",
                     extra={"frontend": True, "src": "slskd"})
    finally:
        retry_pending_finished(job["id"])


async def _tidy_refused(slskd_client, job: dict) -> None:
    """A refused attempt tidied as a cancelled one is: its settled transfers out of slskd's list, its partials gone
    where SLSKD_INCOMPLETE_PATH is set. What it downloaded stays where slskd put it. Never raises."""
    if slskd_client is None:
        return
    try:
        await tidy_cancelled_transfers(slskd_client, [job])
        await asyncio.to_thread(remove_incomplete_downloads, Config.SLSKD_INCOMPLETE_PATH or "",
                                job.get("files") or [], job.get("directory") or "")
    except Exception as e:
        logger.warning(f"couldn't tidy the refused download of {job.get('artist')} - {job.get('album')}: {e}")


#? (damaged downloads, review) what the moved notice carries of the comparison - as /jobs' next_source does
NOTICE_KEYS = ("verdict", "match", "differences", "summary", "lead", "facts", "was")


async def resume_moves(store, slskd_client) -> int:
    """
    (Damaged downloads, review) Downloads refused as damaged whose move to the next source a stop cut off - failed,
    the notice still `moving` (store.refuse_copy wrote both, and the refused files, in one transaction) - moved on
    now, at the start of every poll. How many were found. Never raises.
    """
    if slskd_client is None:
        return 0
    try:
        waiting = await store.jobs_moving_on()
    except Exception as e:
        logger.error(f"couldn't read the downloads still to move on: {e}")
        return 0
    for job in waiting:
        await _move_on(slskd_client, store, job)
    return len(waiting)


def _identities(plan: dict) -> list[list]:
    """Every file a refused plan would have moved, as file_identity() records it - JSON's lists, not tuples."""
    found = []
    for operation in plan.get("operations") or []:
        identity = file_identity(operation.get("source") or "")
        if identity is not None:
            found.append(list(identity))
    return found


async def _compare_move(store, job: dict, outcome: dict) -> dict | None:
    """The source a damaged download moved to, against the one it was refused from (source_compare.next_source) -
    both scored by deadwax against the job's release, never by a score a client sent."""
    try:
        alternative = next((a for a in job.get("alternatives") or []
                            if a.get("username") == outcome["username"]
                            and (a.get("directory") or "") == (outcome.get("directory") or "")), None)
        if alternative is None:
            return None
        speeds = await store.peer_speeds([job.get("username"), outcome["username"]])
        release = job.get("release") or {}
        old = source_facts(job_as_source(job), release, (speeds.get(job.get("username")) or {}).get("avg_bytes_sec"))
        new = source_facts(alternative, release, (speeds.get(outcome["username"]) or {}).get("avg_bytes_sec"))
        return next_source(new, old)
    except Exception as e:
        logger.debug(f"couldn't compare the next source of job {job.get('id')}: {e}")
        return None


def job_as_source(job: dict) -> dict:
    """A job's own source as source_compare reads one: the peer, folder, files, quality and the rest of its
    candidate (store.source_json)."""
    return {"username": job.get("username"), "directory": job.get("directory"), "files": job.get("files") or [],
            "quality": job.get("quality") or {}, **(job.get("source") or {})}


async def _say_damaged(store, job: dict, notice: dict) -> None:
    """The refusal's message on the row (the job's notice) and in the event log."""
    await store.set_notice(job["id"], {**notice, "at": time.time()})
    logger.warning(f"{job.get('artist')} - {job.get('album')}: {notice['text']}",
                   extra={"frontend": True, "src": "slskd"})


# ================================================================ a download that replaces a copy (F4)
#
# notes/audio-check.md "F4 - Find another copy". A finished download whose job carries `replaces` is never
# filed: it is CHECKED where slskd left it, and then - by what the check says - replaces the album's songs
# (replace_copy.replace), is refused and the next source asked, or waits for its listener. This is the only
# code that starts a replace: a listener's answer is recorded (answer_replacement) and acted on by the poller's
# next pass (resume_replacements), so one thing at a time writes to an album.

FRONT = {"frontend": True, "src": "slskd"}


def _files_of(job: dict, refused) -> list[list]:
    """Every file of the copy in slskd's folder, as a filing would find them (songs unchecked) and as
    file_identity() records them: what a refusal puts in refused_files."""
    return _identities(plan_organization(job, Config.SLSKD_DOWNLOAD_PATH, Config.LIBRARY_PATH, False, refused))


async def _verdict(store, path: str):
    """One song of the copy checked where it lies, and kept by its audio key as any check is - or None for one
    that couldn't be: a song nobody judged, for which the copy waits for its listener."""
    try:
        return (await audio_check_kept.check_file(store, path))[0]
    except Exception as e:
        logger.info(f"{path} couldn't be checked ({getattr(e, 'why', None) or e})")
        return None


async def _check_replacement(job: dict, store, slskd_client=None) -> None:
    """
    A finished download fetched to replace an album, checked instead of filed. The plan first (replace_copy.
    plan_replace, the copy only looked at): `wait` is polled again as a filing's is; a refusal that is the COPY's
    (damaged, not all FLAC, not every song) refuses it; the album's or the server's settles the job in the plan's
    own words. Then each song of the copy is checked where it lies - unless half of them are the very audio
    already held, which is known before anything is measured - and replace_copy.passes decides: replace (now),
    refused, or held for whoever asked, with the evidence on the job. Never raises.
    """
    replaces = {key: value for key, value in job["replaces"].items() if key not in replace_copy.OF_THE_CHECK}
    label = f"{job.get('artist')} - {job.get('album')}"
    await store.begin_filing_check(job["id"])
    try:
        refused = await store.refused_files()
        plan = await asyncio.to_thread(replace_copy.plan_replace, job, replaces.get("path") or "",
                                       replaces.get("old") or {}, None, Config.SLSKD_DOWNLOAD_PATH,
                                       Config.LIBRARY_PATH, refused)
        refusal = plan["refusal"]
        if refusal and refusal["about"] == replace_copy.WAIT:
            _ARRIVING.add(job["id"])
            await store.still_arriving(job["id"])
            return
        _ARRIVING.discard(job["id"])
        replaces["files"] = await asyncio.to_thread(_files_of, job, refused)
        if refusal and refusal["about"] == replace_copy.COPY:
            reason = refusal["words"]
            if refusal["why"] == "damaged":
                songs = sum(1 for f in job.get("files") or [] if file_extension(f.get("filename") or "") in AUDIO_EXTENSIONS)
                reason = damage_reason([d.get("kind") for d in plan["damaged"]], songs) or reason
            elif refusal["why"] == "incomplete":
                reason = replace_copy.lacking_words(plan)  # (review L2) in counts: the plan's own words name a file
            await _refuse_replacement(slskd_client, store, job, replaces, refusal["why"], reason)
            return
        if refusal:
            await _settle_replacement(store, job, replaces, refusal)
            return
        songs, gaps = plan["songs"], plan["gaps"]
        decision = replace_copy.passes(songs)
        if decision["why"] != "same":
            verdicts = {entry["source"]: await _verdict(store, entry["source"]) for entry in songs + gaps}
            decision = replace_copy.passes([{**song, "verdict": verdicts[song["source"]]} for song in songs],
                                           [verdicts[gap["source"]] for gap in gaps])
        if decision["decision"] == replace_copy.REFUSED:
            await _refuse_replacement(slskd_client, store, job, replaces, decision["why"],
                                      replace_copy.refusal_reason(decision))
            return
        replaces.update(new=plan["new"], evidence=decision["album"])
        if decision["decision"] == replace_copy.HELD:
            words = replace_copy.held_words(decision["why"], decision["album"])
            await store.replacement(job["id"], {**replaces, "state": replace_copy.HELD, "why": decision["why"],
                                                "said": words}, "complete", words)
            logger.warning(f"{label}: the copy from {job.get('username')} wasn't put in place. {words}", extra=FRONT)
            return
        await _replace_now({**job, "replaces": replaces}, store)
    except Exception as e:
        logger.error(f"checking the copy of {label} failed: {e}", extra=FRONT)
        detail = f"{type(e).__name__}: {e}"
        await store.replacement(job["id"], {**replaces, "state": replace_copy.PAUSED, "said": replace_copy.paused_said(),
                                            "detail": detail}, "complete",
                                replace_copy.with_words(replace_copy.NOT_YET, detail))


async def _replace_now(job: dict, store) -> None:
    """
    The replace itself, for a copy that passed or whose listener said to (`replaces` carries both snapshots).
    Written as begun BEFORE a song moves, so a stop from here is a stop mid-replace (settle_interrupted_filing),
    with `new` kept for "finish". Afterwards, as after a filing: the index reads the folder, the songs' levels
    are measured and their check summed up - but nothing is enrolled for review and nobody is granted anything:
    the album, its store id and its holders are what they were. Who its songs came from is the new peer alone,
    and each of the old copy's sources is remembered as `replaced`. Never raises.
    """
    replaces = {**job["replaces"], "state": replace_copy.GO}
    peer, label = job.get("username") or "", f"{job.get('artist')} - {job.get('album')}"

    async def stopped(detail: str) -> None:
        words = replace_copy.with_words(replace_copy.NOT_FINISHED, detail)
        said = replace_copy.stopped_said(*await _songs_new(replaces))
        await store.replacement(job["id"], {**replaces, "state": replace_copy.STOPPED, "begun": True, "said": said,
                                            "detail": detail}, "complete", words)
        logger.error(f"{label}: {words}", extra=FRONT)

    await store.replacement(job["id"], replaces, "organizing")
    try:
        results = await replace_copy.replace(job, replaces.get("path") or "", replaces.get("old") or {},
                                             replaces.get("new") or {}, Config.SLSKD_DOWNLOAD_PATH,
                                             Config.LIBRARY_PATH, await store.refused_files())
        if results["refusal"]:
            await _settle_replacement(store, job, replaces, results["refusal"])
            return
        if results["failed"]:
            await stopped(results["failed"])
            return
        plan = results["plan"]
        album_id = await index_folder(store, Config.LIBRARY_PATH, plan["album_dir"])
        paths = [path for path in [str(Path(plan["album_dir"]) / song["old"]) for song in plan["songs"]]
                 + [gap["target"] for gap in plan["gaps"]] if Path(path).is_file()]
        _check_later({}, store, _measure_later({}, store, paths), paths)
        said = replace_copy.replaced_words(results, peer)
        sources = [name for name, why in (replaces.get("left_out") or {}).items() if why == replace_copy.SOURCE]
        await store.replaced(job["id"], album_id, _job_release(job)["release_mbid"], peer, job.get("directory"),
                             sources, {"path": replaces.get("path"), "state": replace_copy.REPLACED, "said": said})
        logger.info(f"{label}: {said}", extra=FRONT)
    except Exception as e:
        await stopped(f"{type(e).__name__}: {e}")


async def _songs_new(replaces: dict) -> tuple[int, int]:
    """How many of the album's songs are the new copy's now, of how many (replace_copy.songs_new) - (0, n) if the
    folder can't be read."""
    old = replaces.get("old") or {}
    try:
        return await asyncio.to_thread(replace_copy.songs_new, Config.LIBRARY_PATH, replaces.get("path"), old,
                                       replaces.get("new") or {})
    except Exception:
        return 0, len(old)


async def _settle_replacement(store, job: dict, replaces: dict, refusal: dict) -> None:
    """
    A refusal that isn't the copy's (replace_copy.settled): the ALBUM's ends the job - it isn't the album that
    was asked about - and the server's pauses it, for its listener to try again; but (C's review, M2) a replace
    that had begun, or an album that already holds new songs, stays `stopped` with "finish" its only answer, and
    its words count the new songs (L1). The row's sentence is a listener's (`said`); the plan's own words are
    `detail`, and in the job's error as before (L2).
    """
    new, songs = await _songs_new(replaces)
    state, said, words = replace_copy.settled(refusal, new, songs, bool(replaces.get("begun")))
    await store.replacement(job["id"], {**replaces, "state": state, "said": said, "detail": refusal["words"],
                                        **({"begun": True} if state == replace_copy.STOPPED else {})}, "complete", words)
    logger.warning(f"{job.get('artist')} - {job.get('album')}: {words}", extra=FRONT)


async def _refuse_replacement(slskd_client, store, job: dict, replaces: dict, why: str, reason: str | None = None,
                              keep: bool = False, tries: int | None = None) -> None:
    """
    The copy a replace fetched, refused: by the check (`why` is copy_refused's code, `reason` its evidence), or
    by its listener (`kept`). ONE transaction, as a damaged download's refusal is (store.refuse_copy): the job
    failed with the words, the source's `tried` entry saying why, the peer in copy_refused, every file of the
    copy in refused_files - so no later job files it, and the next source's files are found beside it - and the
    notice, `moving` unless this was the ask's third (replace_copy.TRIES; `tries` given starts a new count) or
    the listener is keeping theirs (`keep`: the job complete, nothing moved). Then the move (_move_on), which a
    stop before it leaves to the next poll, as ever; without `slskd_client` it is left to it. Never raises.
    """
    peer = job.get("username") or ""
    said = replace_copy.copy_said(peer, why, reason)
    tries = int(replaces.get("tries") or 0) + 1 if tries is None else tries
    last = keep or tries >= replace_copy.TRIES
    text = replace_copy.KEPT_WORDS if keep else f"{said}. {replace_copy.THREE_TRIED}" if last else f"{said}."
    mark = {"refused": why, **({"damaged": reason} if why == "damaged" else {})}
    tried = [dict(entry) for entry in job.get("tried") or [{"username": peer, "directory": job.get("directory")}]]
    for entry in reversed(tried):
        if entry.get("username") == peer:
            entry.update(mark)
            break
    else:
        tried.append({"username": peer, "directory": job.get("directory"), **mark})
    notice = None if keep else {"kind": "damaged" if why == "damaged" else "refused", "text": text, "said": said,
                                "from": peer, "to": None, "reason": reason or "", "at": time.time(),
                                **({} if last else {"moving": True})}
    kept = {**{key: value for key, value in replaces.items() if key not in replace_copy.OF_THE_CHECK},
            "tries": tries, "said": text, **({"state": replace_copy.KEPT} if keep else {})}
    status = "complete" if keep else "failed"
    if not await store.refuse_copy(job["id"], text, tried, notice, [tuple(i) for i in replaces.get("files") or []],
                                   peer, copy_refused=(_job_release(job)["release_mbid"], why), replaces=kept,
                                   status=status):
        return
    logger.warning(f"{job.get('artist')} - {job.get('album')}: {text}", extra=FRONT)
    refused_job = {**job, "status": status, "error": text, "tried": tried, "notice": notice, "replaces": kept}
    if last:
        await _tidy_refused(slskd_client, refused_job)
    else:
        await _move_on(slskd_client, store, refused_job)


def _clear_staged(job: dict) -> int:
    """(C's review L4) The whole songs a replace caught by a stop left staged beside the album's, removed at the
    start rather than left until "finish" (hidden names with no audio file's extension, but an album's worth
    of disk): only this job's names (replace_copy.clear_staged), only in the album folder
    the job names, and only when that path is still the one the library lists it under. Never raises."""
    root, path = Config.LIBRARY_PATH or "", (job.get("replaces") or {}).get("path") or ""
    try:
        if root and path and replace_copy.listed_path(root, path) == path:
            return replace_copy.clear_staged(Path(root) / path, job.get("id"))
    except Exception as e:
        logger.warning(f"couldn't clear what the stopped replace of {job.get('album')} left staged: {e}")
    return 0


async def answer_replacement(store, slskd_client, job: dict, answer: str) -> None:
    """
    A listener's answer to a download that replaces a copy, recorded. The route has made sure it is open
    (replace_copy.answers) and holds the release's lock, so nothing here asks slskd for a download.

    `replace` and `finish` are only recorded: the poller's next pass checks the copy (one never checked - the
    server couldn't then) or replaces (resume_replacements). `another` gives up the copy in hand, if there is one
    - its peer remembered as `kept`, its files refused - and starts a new three; the move is the next pass's
    (resume_moves). `keep` ends it: the peer remembered, the download left where slskd put it, never filed.
    """
    replaces, peer = dict(job.get("replaces") or {}), job.get("username") or ""
    if answer in ("keep", "another") and job.get("status") == "complete" and not replaces.get("files"):
        #? (C's review L5) a copy paused before its files were noted (the check never got that far): noted now,
        #? so giving it up puts them in refused_files as any refused copy's are
        try:
            replaces["files"] = await asyncio.to_thread(_files_of, job, await store.refused_files())
        except Exception as e:
            logger.warning(f"couldn't note the files of the copy of {job.get('album')} from {peer}: {e}")
    if answer in ("replace", "finish"):
        check = not replaces.get("new")
        await store.replacement(job["id"], {**replaces, "state": replace_copy.CHECK if check else replace_copy.GO},
                                "organizing", checking=check)
    elif answer == "keep":
        await _refuse_replacement(slskd_client, store, job, replaces, "kept", keep=True)
    elif job.get("status") == "complete":
        await _refuse_replacement(None, store, job, replaces, "kept", tries=0)
    else:
        #? refused or failed already, nothing in hand to give up: a new count, and the move
        was = job.get("notice") or {}
        said = was.get("said") if was.get("from") == peer and was.get("said") else replace_copy.DIDNT_ARRIVE.format(peer=peer)
        notice = {"kind": was.get("kind") or "refused", "text": f"{said}.", "said": said, "from": peer, "to": None,
                  "reason": was.get("reason") or "", "moving": True, "at": time.time()}
        await store.refuse_copy(job["id"], job.get("error") or f"{said}.", job.get("tried") or [], notice, [], peer,
                                replaces={**replaces, "tries": 0, "said": f"{said}."})


async def resume_replacements(store, slskd_client=None) -> int:
    """Replaces whose listener has said to go on (answer_replacement), checked or replaced now - at the start of
    every poll, one after another. How many. Never raises."""
    due = await store.replacements_due() if Config.organizing_enabled() else []
    for job in due:
        try:
            if job["replaces"].get("state") == replace_copy.CHECK:
                await _check_replacement(job, store, slskd_client)
            else:
                await _replace_now(job, store)
        except Exception as e:
            logger.error(f"couldn't go on replacing {job.get('artist')} - {job.get('album')}: {e}")
    return len(due)


#? Lyrics lookups in flight. asyncio holds only a WEAK reference to a task, so one nobody keeps
#? can be collected half way through - the set is what keeps them alive until they finish.
_lyrics_tasks: set[asyncio.Task] = set()

#? (2.0.0-player.62) Measurements of filed songs in flight, kept the same way.
_measure_tasks: set[asyncio.Task] = set()


def _filed_flacs(results: dict) -> list[str]:
    """The FLAC songs a filing placed (or found already there), as the paths they are at now."""
    plan = results.get("plan") or {}
    paths = []
    for operation in plan.get("operations") or []:
        target = str(operation.get("target") or "")
        if operation.get("companion") or operation.get("duplicate_of") or not target.lower().endswith(".flac"):
            continue
        if Path(target).is_file():
            paths.append(target)
    return paths


def _measure_later(results: dict, store, paths: list[str] | None = None):
    """
    (2.0.0-player.62, Normalization's Part B) The FLAC songs just filed measured for the player's
    Normalization from their local files - a TASK, like the lyrics: on a low-priority thread of its own
    (src/levels.py measure_filed), never holding up the poller. Reads the files and writes only deadwax's
    database: not a writer to the library. Never raises. (F4) `paths`: the songs a replace put in place.
    """
    paths = _filed_flacs(results) if paths is None else paths
    if not paths:
        return None
    task = asyncio.create_task(measure_filed(store, paths))
    _measure_tasks.add(task)
    task.add_done_callback(_measure_tasks.discard)
    return task


def _check_later(results: dict, store, after=None, paths: list[str] | None = None):
    """
    (3.0.8, notes/audio-check.md) The FLAC songs just filed checked for being "fake" - a lossy copy saved as
    FLAC, a 24-bit file padded out, a hi-res file upsampled - and what was measured kept: a TASK, as the
    loudness is, on the same low-priority thread of its own (src/audio_check_kept.py check_filed), started
    once `after` (the loudness task) has ended, so the two never read the same files at once - and the
    check then reads them from memory the loudness has just filled. Reads the files and writes only
    deadwax's database: not a writer to the library. Never raises, never holds up the poller.
    """
    paths = _filed_flacs(results) if paths is None else paths
    if not paths:
        return None

    async def run():
        try:
            if after is not None:
                await asyncio.wait([after])
            return await check_filed(store, paths)
        except Exception as e:
            logger.warning(f"checking the filed songs failed ({type(e).__name__}: {e})")
            return 0

    task = asyncio.create_task(run())
    _measure_tasks.add(task)
    task.add_done_callback(_measure_tasks.discard)
    return task


def _filed_path(results: dict) -> str | None:
    """Where an organized album landed, relative to LIBRARY_PATH, or None if it isn't inside it."""
    album_dir = (results.get("plan") or {}).get("album_dir")

    if not album_dir or not Config.LIBRARY_PATH:
        return None

    try:
        return str(Path(album_dir).relative_to(Path(Config.LIBRARY_PATH)))
    except ValueError:
        return None


def _fetch_lyrics_later(results: dict, client=None):
    """
    Look up lyrics for a just-filed album, without holding up anything else.

    A TASK, not an await: LRCLIB can take seconds a track when it hasn't seen one before, and the
    job is already organized and the album already in the library. Making the poller wait on
    lyrics would delay every other download's progress for words nobody has asked to read yet.

    Only reached for a job that really was organized - one whose files were moved into the
    library. Never raises: failing to find lyrics says nothing about whether the download worked.
    """
    if (Config.FETCH_LYRICS or "on") == "off":
        return None

    path = _filed_path(results)
    if path is None:
        return None

    if client is None:
        from src.api.lrclib_endpoint import lrclib
        client = lrclib

    async def run():
        try:
            await fetch_album_lyrics(path, Config.LIBRARY_PATH, client, lead_ms=Config.lyrics_lead_ms())
        except Exception as e:
            logger.warning(f"fetching lyrics for {path} failed: {e}")

    task = asyncio.create_task(run())
    _lyrics_tasks.add(task)
    task.add_done_callback(_lyrics_tasks.discard)
    return task


async def _enrol_for_review(job: dict, results: dict, store) -> None:
    """
    Register a just-filed album with the metadata queue.

    This is the moment the interface can honestly say "something new arrived", and recording it
    here rather than inferring it later is what makes the prompt free: the library is
    deliberately not scanned until you open its tab, so a badge that had to diff two scans
    would need a scan to exist. One row, written once, keyed on where the album landed.

    Everything it needs is already in the plan the organizer just executed. Called whenever a
    track reached the library, including when others failed to (v1.1.2): the album is there
    either way, and part of an album is exactly what wants looking at. It never raises - the
    files are filed, so failing to note it down is not a reason to report the job as broken.
    """
    album_dir = (results.get("plan") or {}).get("album_dir")

    if not album_dir or not Config.LIBRARY_PATH:
        return

    try:
        #? relative to LIBRARY_PATH, because that is the form every library endpoint takes and
        #? what album_review is keyed on
        path = str(Path(album_dir).relative_to(Path(Config.LIBRARY_PATH)))
    except ValueError:
        #? organized somewhere outside the library, which means LIBRARY_PATH moved under us.
        #? Nothing useful to record, and the scan won't find it either.
        logger.debug(f"not enrolling {album_dir} for review, it is outside LIBRARY_PATH")
        return

    #? (2.1.38) a manual search's download is labelled as its tags name it - what it was filed as, and what
    #? the scan will show - not as the words typed to find it
    plan = results.get("plan") or {}
    named = (plan.get("naming") or {}) if plan.get("manual") else {}
    await store.record_albums_seen(
        [{"path": path, "artist": named.get("album_artist") or job.get("artist"),
          "album": named.get("album") or job.get("album")}],
        source="import",
    )


#? how long a cancelled job's transfers are waited on before the tidy gives up. slskd settles a
#? cancel in well under a second when the peer is reachable; this is the generous end.
TIDY_WAIT_SECONDS = 30.0
TIDY_INTERVAL_SECONDS = 1.0


async def tidy_cancelled_transfers(slskd_client, jobs: list[dict]) -> tuple[int, int]:
    """
    Take cancelled jobs' transfers out of slskd's own list. One pass: returns (removed, still
    waiting to settle).

    Asked for: "make sure a canceled job also gets removed from slskd's UI. Currently there's a
    bunch of canceled jobs just sitting there." deadwax always cancelled with `remove=true`,
    and slskd always answered 204 - and removed nothing. Read in slskd's source
    (TransfersController.CancelDownloadAsync, DownloadService): it calls TryCancel and then
    Remove on the same line, but TryCancel on a live transfer only SIGNALS its cancellation
    token, and the transfer reaches "Completed, Cancelled" when its task notices, a moment
    later. Remove only touches transfers already in a completed state, so it updates nothing and
    says nothing. A transfer slskd had lost track of (no token) is cancelled synchronously and
    WAS removed, which is why it only happened most of the time.

    So this asks again once slskd reports the transfer settled - the same call, which on a
    completed transfer is a no-op cancel and a real remove. Removal is slskd's soft delete: the
    record stays in its database, it just leaves the list.
    """
    downloads = await slskd_client.get_downloads(job["username"] for job in jobs)
    transfers_by_user = index_transfers_by_user(downloads)

    removed = waiting = 0
    for job in jobs:
        settled, unsettled = settled_transfer_ids(job, transfers_by_user)
        waiting += unsettled
        for transfer_id in settled:
            if await slskd_client.cancel_download(job["username"], transfer_id, remove=True):
                removed += 1

    return removed, waiting


def untried_alternatives(job: dict) -> list[dict]:
    """
    The runners-up a retry may still move a job to, in the order they were shown.

    Skips every PEER already tried, not just every folder: a peer who refused one folder or went
    offline is the likeliest to do it again, and the point of the next peer is a different one.
    """
    tried_users = {t.get("username") for t in job.get("tried") or []} | {job.get("username")}
    #? (F4) and, for a copy fetched to replace one, everyone left out of that ask's picking - who the copy held
    #? came from, whose copy was refused before - whatever list the client sent (it keeps only FLAC folders:
    #? routes/download.py enqueue)
    tried_users |= set((job.get("replaces") or {}).get("left_out") or ())
    return [a for a in job.get("alternatives") or [] if a.get("username") not in tried_users]


#? how many runners-up one retry will ask before giving up - each ask can take seconds while
#? slskd connects to the peer, and a string of offline peers shouldn't hold a click for a minute
RETRY_ASKS = 3


def _job_release(job: dict) -> dict:
    """The release a job is for, with its id wherever the row keeps it."""
    release = dict(job.get("release") or {})
    release["release_mbid"] = release.get("release_mbid") or job.get("release_mbid")
    return release


#? what a retry says when there is nobody left on the list to ask
NO_OTHER_PEERS = "no other peers to try - search again for more"


def job_source_of(alternative: dict) -> dict:
    """(Damaged downloads) What a job keeps of the runner-up it moves to beyond its quality (store.job_source) -
    nothing it wasn't sent, so a runner-up from before keeps none of the old source's."""
    return {key: alternative[key] for key in SOURCE_KEYS if alternative.get(key) is not None}


#? what a retry says when the job it was asked about has moved on while it waited
MOVED_ON = "this download has already moved on - it's been retried or restarted meanwhile"
#? ...and when it was cleared from the list while it waited
CLEARED = "this download has been cleared from the list - search again to download it"


def job_lock_key(job: dict) -> str | None:
    """
    What a retry of this job locks on: its release - or, for a job with no release id, the job
    itself. Without that a job with no release id took no lock, so two retries of it (auto-retry
    and a click) both got past the re-read below and asked two peers (step 2 review). A cancel and a
    join take it too (2.0.0-player.49), so who is waiting is settled one change at a time.
    """
    release_mbid = _job_release(job)["release_mbid"]
    if release_mbid:
        return release_mbid
    return f"job:{job['id']}" if job.get("id") is not None else None


async def _fresh_job(store, job: dict, same_peer: bool = True) -> tuple[dict, str | None]:
    """
    The job as it is NOW, read under the retry's lock - and why a retry mustn't go on, if so.

    The caller's copy was read before the lock: the route reads it, checks it's failed, and
    waits; auto-retry holds its copy from the poll. By the time the lock is had, another retry
    may have moved the job to a peer - and going on with the stale copy asked slskd a second
    time and pointed the job back at the old peer, two downloads of one album (step 2 review).
    A row that has gone ("clear finished" while the retry waited) is not retried either: slskd
    would fetch an album no job is watching, and nothing would ever file it. Only with the store
    down, when nothing can be read at all, is the caller's copy all there is.
    """
    fresh = await store.get_job(job["id"]) if job.get("id") is not None else None
    if fresh is None:
        return job, (CLEARED if job.get("id") is not None and getattr(store, "available", False) else None)
    if not (retryable(fresh) if same_peer is False else fresh.get("status") in RETRYABLE_STATUSES):
        return fresh, MOVED_ON
    return fresh, None


async def retry_next_peer(slskd_client, store, job: dict) -> dict:
    """
    Move a failed or cancelled job to the next peer from the list it was picked from.

    Returns {"moved", "username", "directory", "left", "problem"}. slskd is asked to queue each
    runner-up in turn until one accepts (at most RETRY_ASKS); every peer asked is recorded as
    tried, accepted or not, so the next retry never asks them again. On success the job points at
    the new folder and is queued again - the same job, carrying on - and the old attempt's settled
    transfers leave slskd's list, and its partials go too where SLSKD_INCOMPLETE_PATH is set
    (they are another peer's, so nothing will resume from them).

    Not for a release that has since been filed complete, or is downloading under another job
    (step 2), nor for a job that has itself moved on since the caller read it - it answers `moved`
    false with that as the problem, which the row shows after a click (AUTO_RETRY_PEER, which
    comes through here too, puts it in the log). Checked on the job as it is now, and the peers
    asked, under the release's lock (the job's own, with no release id), as /enqueue does.
    """
    async with release_lock(job_lock_key(job)):
        job, problem = await _fresh_job(store, job, same_peer=False)
        #? (F4) a job replacing the copy held is never refused for the library holding it
        problem = problem or await already_have(store, _job_release(job), excluding_job_id=job.get("id"),
                                                replacing=bool(job.get("replaces")))
        if not problem and int((job.get("replaces") or {}).get("tries") or 0) >= replace_copy.TRIES:
            #? (C's review L3) three copies of this ask were refused: a click on Retry is not a fourth -
            #? "another" (the replacement route) starts a new three
            problem = replace_copy.AT_THREE
        if problem:
            return {"moved": False, "username": None, "directory": None,
                    "left": len(untried_alternatives(job)), "problem": problem}
        return await _move_to_next_peer(slskd_client, store, job)


async def _move_to_next_peer(slskd_client, store, job: dict) -> dict:
    """retry_next_peer, past the check."""
    candidates = untried_alternatives(job)
    tried = list(job.get("tried") or [{"username": job["username"], "directory": job.get("directory")}])
    problem = None if candidates else NO_OTHER_PEERS

    down = False
    for alternative in candidates[:RETRY_ASKS]:
        files = alternative.get("files") or []
        ok, reason = await slskd_client.enqueue(alternative["username"], files)
        tried.append({"username": alternative["username"], "directory": alternative.get("directory")})

        if not ok:
            problem = reason or f"{alternative['username']} refused"
            if is_slskd_down(reason):
                #? (damaged downloads, review) slskd failed for itself (unreachable, not connected): the peer was never
                #? asked, so it isn't tried - and nor is anyone else, since slskd would fail the same way for them
                tried.pop()
                down = True
                break
            #? (damaged downloads) asked and never a source: /jobs' earlier_sources leaves it out
            tried[-1]["declined"] = True
            continue

        #? the attempt being left behind: out of slskd's list once settled, partials removed
        try:
            await tidy_cancelled_transfers(slskd_client, [job])
            await asyncio.to_thread(remove_incomplete_downloads, Config.SLSKD_INCOMPLETE_PATH or "",
                                    job.get("files") or [], job.get("directory") or "")
        except Exception as e:
            logger.warning(f"couldn't tidy the previous attempt of job {job['id']}: {e}")

        #? the new folder's quality, as its candidate showed it - none sent, none known (2.0.0-player.49)
        await store.move_to_peer(job["id"], alternative["username"], alternative.get("directory") or "",
                                 files, tried, quality=alternative.get("quality") or {},
                                 source=job_source_of(alternative))
        logger.info(
            f"trying the next peer for {job.get('artist')} - {job.get('album')}: {alternative['username']}",
            extra={"frontend": True, "src": "slskd"},
        )
        moved = {**job, "username": alternative["username"], "tried": tried}
        return {"moved": True, "username": alternative["username"],
                "directory": alternative.get("directory"),
                "left": len(untried_alternatives(moved)), "problem": None}

    await store.record_tried(job["id"], tried)
    return {"moved": False, "username": None, "directory": None,
            "left": len(untried_alternatives({**job, "tried": tried})), "problem": problem,
            #? (review) slskd failed for itself, and nobody was asked: said only when so
            **({"slskd_down": True} if down else {})}


async def retry_same_peer(slskd_client, store, job: dict) -> dict:
    """
    Ask the same peer for a failed or cancelled job again (v1.0.7, asked for: "a button next to
    the next peer button to retry the same peer").

    Returns {"retried", "username", "files", "problem"}. Only the files that didn't arrive are
    asked for: a file slskd lists as succeeded is left alone, since asking again would fetch it a
    second time. slskd supersedes each old record itself (DownloadService.EnqueueAsync marks the
    previous one removed), and nothing here deletes a partial file - slskd resumes from it when
    `retry.partial` is Resume, which is the point of asking the same peer.

    A transfer slskd hasn't finished stopping - a cancel still settling - would be refused as
    "Already in progress" inside a 201 that says nothing about it, so the job is left as it was
    and the problem says to try again in a moment. When slskd's list can't be read at all,
    every file is asked for, which at worst fetches one again.

    Refused, as retry_next_peer is, for a release filed complete or downloading under another
    job since, or a job that has moved on since the caller read it (step 2), under the same lock.
    """
    async with release_lock(job_lock_key(job)):
        job, problem = await _fresh_job(store, job)
        #? (F4) a job replacing the copy held is never refused for the library holding it
        problem = problem or await already_have(store, _job_release(job), excluding_job_id=job.get("id"),
                                                replacing=bool(job.get("replaces")))
        if problem:
            return {"retried": False, "username": job.get("username"), "files": 0, "problem": problem}
        return await _ask_same_peer(slskd_client, store, job)


async def _ask_same_peer(slskd_client, store, job: dict) -> dict:
    """retry_same_peer, past the check."""
    username = job["username"]
    files = job.get("files") or []

    downloads = await slskd_client.get_downloads([username])
    by_file = {t.get("filename"): t.get("state") or "" for t in index_transfers_by_user(downloads).get(username, [])}

    unsettled = [f for f in files if f["filename"] in by_file and "Completed" not in by_file[f["filename"]]]
    if unsettled:
        return {"retried": False, "username": username, "files": 0,
                "problem": "slskd is still stopping the last attempt - try again in a moment"}

    wanted = [f for f in files if "Succeeded" not in by_file.get(f["filename"], "")]
    if wanted:
        ok, reason = await slskd_client.enqueue(username, wanted)
        if not ok:
            return {"retried": False, "username": username, "files": 0,
                    "problem": reason or f"{username} refused"}

    #? the same peer, folder and files, back to queued with the error cleared - move_to_peer
    #? with nothing moved. `tried` is unchanged: this is no new peer.
    await store.move_to_peer(job["id"], username, job.get("directory") or "", files,
                             list(job.get("tried") or [{"username": username, "directory": job.get("directory")}]))
    logger.info(
        f"asking {username} again for {job.get('artist')} - {job.get('album')} "
        f"({len(wanted)} of {len(files)} file(s))",
        extra={"frontend": True, "src": "slskd"},
    )
    return {"retried": True, "username": username, "files": len(wanted), "problem": None}


def _retries_by_itself(job: dict) -> bool:
    """Whether a failure of this job moves it on by itself: AUTO_RETRY_PEER on, and a runner-up left."""
    return (Config.AUTO_RETRY_PEER or "off").strip().lower() == "on" and bool(untried_alternatives(job))


async def _auto_retry(slskd_client, store, job: dict) -> None:
    """After a failure, when AUTO_RETRY_PEER is on and there is a runner-up to try."""
    if not _retries_by_itself(job):
        return
    outcome = await retry_next_peer(slskd_client, store, job)
    if not outcome["moved"] and outcome["problem"] not in (MOVED_ON, CLEARED):
        #? a click got there first, or the row went: nothing failed, so nothing is said
        logger.warning(
            f"couldn't move {job.get('artist')} - {job.get('album')} to another peer: {outcome['problem']}",
            extra={"frontend": True, "src": "slskd"},
        )


#? held so asyncio's weak reference can't drop a tidy mid-wait, as with lyrics
_tidy_tasks: set[asyncio.Task] = set()


def tidy_cancelled_later(slskd_client, job: dict, sleep=asyncio.sleep) -> asyncio.Task:
    """
    Keep tidying one just-cancelled job until slskd has let go of all of it, or
    TIDY_WAIT_SECONDS pass. A task rather than an await: the cancel answers at once, and the
    downloads panel already shows it as cancelling without waiting on this.
    """
    async def run():
        waited = 0.0
        total = 0
        while True:
            removed, waiting = await tidy_cancelled_transfers(slskd_client, [job])
            total += removed
            if not waiting or waited >= TIDY_WAIT_SECONDS:
                break
            await sleep(TIDY_INTERVAL_SECONDS)
            waited += TIDY_INTERVAL_SECONDS

        if waiting:
            #? left for the next start-up sweep or "clear finished", which try again
            logger.warning(
                f"slskd was still cancelling {waiting} transfer(s) of {job['artist']} - {job['album']} "
                f"after {int(TIDY_WAIT_SECONDS)}s, so they're still in its list",
                extra={"frontend": True, "src": "slskd"},
            )
        elif total:
            logger.debug(f"removed {total} cancelled transfer(s) from slskd's list")

    task = asyncio.create_task(run())
    _tidy_tasks.add(task)
    task.add_done_callback(_tidy_tasks.discard)
    return task


async def tidy_cancelled_on_start(slskd_client, store) -> int:
    """
    Once, on start: anything cancelled before a restart, or before this tidy existed, whose job
    is still in the downloads list. A job already cleared from the list can't be matched to its
    transfers any more, so those are left to slskd's own "clear completed". Never raises - a
    start-up nicety must not stop the poller starting.
    """
    try:
        cancelled = await store.jobs_with_status(("cancelled",))
        if not cancelled:
            return 0
        removed, _ = await tidy_cancelled_transfers(slskd_client, cancelled)
        if removed:
            logger.info(
                f"removed {removed} cancelled transfer(s) from slskd's list",
                extra={"frontend": True, "src": "slskd"},
            )
        return removed
    except Exception as e:
        logger.error(f"couldn't tidy cancelled transfers on start: {e}")
        return 0


#? what the row of a download a stop caught mid-filing says, instead of "organizing" for ever
INTERRUPTED_FILING = "deadwax stopped while filing this - check the library and slskd's folder"


def job_outcome(status: str | None, error: str | None, not_filed: bool = False) -> str | None:
    """
    How a download ended, for the app's Requests tab (2.0.0-player.12), from its status and the
    named messages this module writes - never parsed out of free text:

    - `filed`: organized - filed into the library, nothing failing.
    - `already_there`: every track was already in the album folder, so nothing new was filed
      (ALREADY_THERE). The download itself did happen: its files are still in slskd's folder.
    - `partly_filed`: some files failed to file and some tracks landed (FAILED_TO_ORGANIZE, with
      nothing after it - NO_TRACK_FILED after it is a filing none of whose music landed). A row
      written before NO_TRACK_FILED existed, where nothing at all landed, can't be told apart and
      reads as partly filed.
    - `interrupted`: deadwax stopped while filing it (INTERRUPTED_FILING).
    - `failed`: failed or cancelled - the two "try the next peer" and "ask again" can restart.
    - `not_filed` (2.0.0-player.51, asked with `not_filed` - logins on): downloaded, and nothing of it
      could be filed - nothing found to file (NOTHING_ORGANIZED), filing that raised (ORGANIZE_FAILED),
      no track filed (NO_TRACK_FILED). The plan's table: nothing given, "the row says why and offers the
      next peer" (retryable). With logins off it stays None, as it always was.
    - None while it is still going (queued, downloading, organizing), and for a download that
      finished without filing for another reason its row states: organizing off (no library or
      slskd folder set), a dry run (a row from before 2.1.13, when filing had one), a download refused
      because slskd's folder is read-only to deadwax (READ_ONLY_DOWNLOADS) or overlaps the library
      (FOLDERS_OVERLAP) - another source would be refused the same way, and it is filed by itself once fixed
      (refile_refused) - and - logins off - nothing that could be filed, filing that raised, or no track filing.
    """
    if status == "organized":
        return "filed"
    if status in RETRYABLE_STATUSES:
        return "failed"
    if status != "complete" or not error:
        return None
    if error == INTERRUPTED_FILING:
        return "interrupted"
    if error.startswith(f"{ALREADY_THERE}:"):
        return "already_there"
    if error.endswith(f" {FAILED_TO_ORGANIZE}"):
        return "partly_filed"
    if not_filed and (error == NOTHING_ORGANIZED or error.startswith(ORGANIZE_FAILED)
                      or error.endswith(f", {NO_TRACK_FILED}")):
        return "not_filed"
    return None


def retryable(job: dict, logins: bool | None = None) -> bool:
    """
    Whether "try the next peer" may start this download again: failed or cancelled - and (2.0.0-player.51,
    with logins on - `logins`, Config.logins_on() when not given) one downloaded that nothing of could be
    filed (job_outcome's `not_filed`). "Ask again" (the same peer) stays failed and cancelled alone.
    """
    if job.get("status") in RETRYABLE_STATUSES:
        return True
    logins = Config.logins_on() if logins is None else logins
    return bool(logins) and job_outcome(job.get("status"), job.get("error"), not_filed=True) == "not_filed"


async def settle_interrupted_filing(store) -> int:
    """
    Once, on start: downloads a stop caught mid-filing, moved on to `complete` with a reason
    (v1.1.3). Returns how many.

    `organizing` is written as filing starts and only filing itself moves it on. Stopping the
    container cancels the poller task wherever it is, and a CancelledError is not an Exception,
    so _organize_if_enabled's own handler never sees it. A job left there is in neither
    OPEN_STATUSES (never polled again) nor CLEARABLE_STATUSES ("clear finished" leaves it), and
    the downloads panel polls every second while any job reads `organizing`. Nothing else writes
    the status and one process runs one poller, so at start-up every such job was interrupted.

    Not filed again: how far it got is unknown - a move may already have taken half the tracks
    out of slskd's folder - and re-running the organizer over that unattended is a guess. The
    row says where to look instead. Never raises: a start-up nicety must not stop the poller.
    """
    try:
        #? (damaged downloads, review) not one caught while its songs were checked: nothing had moved, and
        #? check_again checks and files it
        stuck = [job for job in await store.jobs_with_status(("organizing",)) if not job.get("checking")]
        for job in stuck:
            if job.get("replaces"):
                #? (F4) a replace caught part done is never run again unattended: its row says so, and its
                #? listener's "finish" makes the plan again, song by song
                await asyncio.to_thread(_clear_staged, job)
                await store.replacement(job["id"], {**job["replaces"], "state": replace_copy.STOPPED, "begun": True,
                                                    "said": replace_copy.STOPPED_REPLACING}, "complete",
                                        replace_copy.STOPPED_REPLACING)
                continue
            await store.update_status(job["id"], "complete", INTERRUPTED_FILING)
        if stuck:
            logger.warning(
                f"{len(stuck)} download(s) were being filed when deadwax stopped, check them in "
                f"the library",
                extra={"frontend": True, "src": "slskd"},
            )
        return len(stuck)
    except Exception as e:
        logger.error(f"couldn't settle downloads interrupted while filing: {e}")
        return 0


async def check_again(store, slskd_client=None) -> int:
    """
    (Damaged downloads, review) Once, on start, after settle_interrupted_filing: downloads a stop caught while their
    songs were being checked - `organizing` with `checking` still set (store.begin_filing_check), nothing moved -
    checked and filed again, just as when they finished downloading (a damaged one refused and moved on, with
    `slskd_client`). The check reads, and writes nothing; it isn't filing. With organizing turned off since, each is
    left `complete`, where a download ends with it off. How many. Never raises.
    """
    try:
        caught = [job for job in await store.jobs_with_status(("organizing",)) if job.get("checking")]
    except Exception as e:
        logger.error(f"couldn't read the downloads caught being checked: {e}")
        return 0
    for job in caught:
        try:
            if Config.organizing_enabled() or job.get("replaces"):
                logger.info(f"checking {job.get('artist')} - {job.get('album')} again: deadwax stopped while it was "
                            f"being checked", extra={"frontend": True, "src": "slskd"})
                await _organize_if_enabled(job, store, slskd_client)
            else:
                await store.update_status(job["id"], "complete")
        except Exception as e:
            logger.error(f"couldn't check {job.get('artist')} - {job.get('album')} again: {e}")
    return len(caught)


#? (2.1.13, review) every fifteen minutes at the poll interval: a refused download is tried again by itself
#? (refile_refused) - a permission put right while deadwax runs is found that soon, a mount by the restart
REFILE_POLLS = 180


async def refile_refused(store, slskd_client=None) -> int:
    """
    Downloads whose filing was refused before anything moved (REFUSED_FILING: slskd's folder read-only to
    deadwax, or overlapping the library), filed now if they can be - at start, since a mount put right means
    a container restarted, and every REFILE_POLLS (2.1.13, review). Each is planned again first and left as it
    is while that plan would still be refused, or finds none of its files (taken out of slskd's folder by
    hand); otherwise it is filed just as when it finished downloading, its row moving on and those who asked
    given it. The refusal guarantees nothing had moved, so this is the filing it would have been - and never a
    second download: getting the album again put a second copy beside the first.

    Returns how many were handed to filing. Never raises: the poller must not stop over it. (Damaged downloads)
    The plan made to see whether the refusal holds leaves the songs unchecked - the filing checks them, and moves a
    damaged download on with `slskd_client`, as after a download.
    """
    if not Config.organizing_enabled():
        return 0
    try:
        refused = await store.jobs_with_error("complete", REFUSED_FILING)
    except Exception as e:
        logger.error(f"couldn't read the downloads refused filing: {e}")
        return 0

    handed = 0
    for job in refused:
        try:
            plan = await asyncio.to_thread(
                plan_organization, job, Config.SLSKD_DOWNLOAD_PATH, Config.LIBRARY_PATH, False)
            if plan.get("overlap") or plan.get("read_only_dirs") or not plan.get("operations"):
                continue
            logger.info(
                f"filing {job.get('artist')} - {job.get('album')} now: what stopped it before is put right",
                extra={"frontend": True, "src": "slskd"},
            )
            await _organize_if_enabled(job, store, slskd_client)
            handed += 1
        except Exception as e:
            logger.error(f"couldn't try filing {job.get('artist')} - {job.get('album')} again: {e}")
    return handed


async def forget_gone_refusals(store) -> int:
    """
    (Damaged downloads, review) Once, on start: refused files (store.refused_files) that are no longer in slskd's
    folder as they were refused - removed, or another file written under the name - forgotten, so the table holds
    only what is still there to pass over. How many. Never raises.
    """
    try:
        refused = await store.refused_files()
        gone = await asyncio.to_thread(lambda: [i for i in refused if file_identity(i[0]) != tuple(i)])
        return await store.forget_refused_files(gone) if gone else 0
    except Exception as e:
        logger.error(f"couldn't tidy the refused files: {e}")
        return 0


#? every ten minutes at the poll interval - the empty-folder sweep is a walk of slskd's
#? incomplete folder, cheap but not free, and nothing about it is urgent
EMPTY_DIR_SWEEP_POLLS = 120


async def sweep_empty_incomplete_dirs() -> int:
    """
    Remove empty folders slskd left in its incomplete folder, when deadwax has been told where
    that is (SLSKD_INCOMPLETE_PATH - the same opt-in as removing a cancelled download's partial
    file). See organizer.remove_empty_incomplete_dirs for why they pile up. Never raises.
    """
    root = Config.SLSKD_INCOMPLETE_PATH or ""
    if not root:
        return 0
    try:
        removed = await asyncio.to_thread(remove_empty_incomplete_dirs, root)
    except Exception as e:
        logger.error(f"couldn't sweep empty folders from {root}: {e}")
        return 0
    if removed:
        logger.info(f"removed {len(removed)} empty folder(s) from slskd's incomplete folder")
    return len(removed)


async def run_download_poller(slskd_client, store) -> None:
    logger.info("download poller started")
    missing_counts: dict[int, int] = {}
    rate_samples: dict[int, RateAccumulator] = {}

    await settle_interrupted_filing(store)
    await check_again(store, slskd_client)
    await forget_gone_refusals(store)
    await refile_refused(store, slskd_client)
    await tidy_cancelled_on_start(slskd_client, store)
    await sweep_empty_incomplete_dirs()
    polls = 0

    while True:
        try:
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
            await poll_downloads_once(slskd_client, store, missing_counts, rate_samples)

            polls += 1
            if polls % EMPTY_DIR_SWEEP_POLLS == 0:
                await sweep_empty_incomplete_dirs()
            if polls % REFILE_POLLS == 0:
                await refile_refused(store, slskd_client)

        except asyncio.CancelledError:
            logger.info("download poller stopped")
            raise

        except Exception as e:
            # a transient slskd outage must not kill the loop for the rest of the process
            logger.error(f"download poller iteration failed, continuing: {e}")
