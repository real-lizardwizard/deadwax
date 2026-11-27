/**
 * The release editor's words for what Apply will do and what it did (2.1.30) - pure, so ui/test/editwords.sim.cjs
 * holds them and the iPhone app's exporter can run them as they are (its Phase 8, notes/ios-specs/phase8-managing.md
 * on `ios`, section 12). Moved unchanged out of components/MetadataEditor.tsx, which draws each where it always did:
 * the preview's lines over the files' changes, the summary and the Apply button at its foot, the sentence an apply
 * leaves.
 */

import type { RetagPlan, RetagResults } from '../api/types'
import { filesWord } from './format'

/** What the editor says while a preview is on its way: the tracklist arrives separately from the list of pressings,
 *  so "working out the changes" would be describing the wrong step while it loads. */
export function planningLabel(loadingRelease: boolean): string {
  return loadingRelease ? 'Fetching the tracklist…' : 'Working out the changes…'
}

/** A preview or an apply that failed, said through sayError (lib/errorWords.ts) as its fallback. */
export const PREVIEW_FAILED = "Couldn't work out the changes."
export const APPLY_FAILED = "Couldn't apply the changes."

/** The folder line's label: the files join another folder of the release, or this folder is renamed. */
export function moveLabel(plan: Pick<RetagPlan, 'merge'>): string {
  return plan.merge ? 'Merge' : 'Folder'
}

/**
 * The pause before the rename, said before the click so a paused Apply doesn't read as stuck (v1.0.1) - or null when
 * the apply doesn't both write the tags and rename. Asking Navidrome (v1.0.3) has no fixed length, so it gets no
 * number: the cap is a ceiling, and quoting it would make a few seconds' wait sound like ninety. A rename held back
 * earlier (no file to change) has its tags on disk already, and still waits for Navidrome to have scanned them (1.0.3
 * review).
 */
export function renameWaitWords(plan: Pick<RetagPlan, 'moves' | 'rename_wait' | 'rename_by' | 'changed_file_count'>): string | null {
  if (!plan.moves || !plan.rename_wait) return null
  if (plan.rename_by === 'navidrome') {
    return plan.changed_file_count === 0
      ? 'The tags were written by an earlier apply. Renames the folder once Navidrome '
        + "has scanned them, so Navidrome keeps this album's plays, ratings and favourites."
      : 'Writes the tags first and renames the folder once Navidrome has scanned them '
        + "(usually a few seconds), so Navidrome keeps this album's plays, ratings and favourites."
  }
  return `Writes the tags first and renames ${plan.rename_wait}s later, so Navidrome keeps `
    + `this album's plays, ratings and favourites.`
}

/** "disc 2", "discs 1, 2, 3" */
export function discWords(discs: readonly number[]): string {
  return `disc${discs.length > 1 ? 's' : ''} ${discs.join(', ')}`
}

/** The discs of one release stored one folder per disc (v0.9.13): what the merge moves where, and any file left
 *  behind because one of its name is there already - or null when the apply is no merge. */
export function mergeWords(plan: Pick<RetagPlan, 'merge' | 'merge_detail'>): string | null {
  const detail = plan.merge ? plan.merge_detail : null
  if (!detail) return null
  return `Moves ${discWords(detail.discs_here)} in beside `
    + `${discWords(detail.discs_there)}, which ${detail.discs_there.length > 1 ? 'are' : 'is'} `
    + 'already there as the same release, and removes this folder once it is empty.'
    + (detail.kept_back.length > 0 ? ` ${detail.kept_back.join(', ')} stays behind - there's one of that name already.` : '')
}

/** The preview of an album that already carries the release, as chosen. */
export const NOTHING_TO_CHANGE = 'Nothing to change.'

/** The line at the editor's foot over a preview with something to change: how many files, and the cover and folder.
 *  (cover words, 27 Nov) A cover replaced is said by coverLine, on a line of its own, not here. */
export function changeSummary(plan: Pick<RetagPlan, 'changed_file_count' | 'file_count' | 'art' | 'moves' | 'merge'>): string {
  return `${plan.changed_file_count} of ${filesWord(plan.file_count)} would change`
    + (plan.art.action === 'download' ? ', the cover would be downloaded' : '')
    + (plan.moves ? (plan.merge ? ', and the files would join the other disc' : ', and the folder would be renamed') : '')
}

/**
 * (cover words, 27 Nov) The cover's own line under the summary, whenever the album has a cover to lose: kept, or
 * replaced with the pressing's - said plainly, since a cover the folder came with may be one you chose. Null with no
 * cover there, where the summary says one would be downloaded.
 */
export function coverLine(plan: Pick<RetagPlan, 'art'>): string | null {
  if (!plan.art.existing) return null
  return plan.art.action === 'replace' ? "Your cover will be replaced with this pressing's." : 'Your cover is kept.'
}

/**
 * (cover words, review) Which cover the album has, as the cover's words see it: a cover file in the folder ('file'),
 * one only inside the music files ('embedded'), or none (''). A preview's own word for the file when there is one
 * for what the page shows (it read the folder just now); else - before the first, while one is redone, after one
 * failed - the scan's (`album.art`).
 */
export function coverThere(plan: Pick<RetagPlan, 'art'> | null, albumArt: string): 'file' | 'embedded' | '' {
  if (plan) return plan.art.existing ? 'file' : albumArt === 'embedded' ? 'embedded' : ''
  return albumArt === 'file' || albumArt === 'embedded' ? albumArt : ''
}

/** The cover box's words beside its tick: a cover file there is said to be yours, and what takes its place. */
export function coverToggle(plan: Pick<RetagPlan, 'art'> | null, albumArt: string): string {
  return coverThere(plan, albumArt) === 'file' ? "Replace your cover with this pressing's" : 'Download cover art'
}

/** The size the cover would be saved at - chosen in the settings, so said: " — at 1200 × 1200", or none. */
function coverSize(size: string | undefined): string {
  return size ? ` — ${size === 'full' ? 'at full size' : `at ${size} × ${size}`}` : ''
}

/** A cover file there: what the tick does to it, and that it is for good (James, 27 Nov: the replace deletes the old
 *  file - its server change is its own commit). */
const COVER_REPLACES = "This album already has a cover. With this on, Apply deletes it and saves this pressing's cover in its place"
const COVER_FOR_GOOD = "It can't be undone."
/** A cover only inside the music files: a file beside them is shown first everywhere, and the files keep theirs
 *  (App Design's words, 27 Nov - before it, and the short form after). */
const COVER_INSIDE = "This album's cover is stored inside its music files."
const COVER_INSIDE_KEPT = 'The files keep theirs, so nothing is lost.'

/**
 * The line under the cover box's tick. (Review) Once a preview is in for what the page shows, it follows the preview's
 * cover: asked for and not planned - the release has no id to look a cover up by, or the files join a folder with a
 * cover of its own - it says so, rather than what the tick would do. Otherwise what the tick does, by the cover there:
 * a file replaced (and that it can't be undone), a cover inside the files outshone, or one downloaded - with its size.
 */
export function coverHint(plan: Pick<RetagPlan, 'art' | 'merge'> | null, fetchArt: boolean, albumArt: string): string {
  const there = coverThere(plan, albumArt)
  if (plan && fetchArt && !plan.art.action) {
    if (plan.merge) return 'Apply saves no cover: the folder these files join keeps its own.'
    return there === 'file' ? 'Your cover is kept: Apply has no cover to save in its place.' : 'Apply has no cover to save.'
  }
  const size = coverSize(plan?.art.size)
  if (there === 'file') return `${COVER_REPLACES}${size}. ${COVER_FOR_GOOD}`
  if (there === 'embedded') {
    return `${COVER_INSIDE} This one will be saved beside them${size ? `${size} —` : ''} and shown instead. ${COVER_INSIDE_KEPT}`
  }
  return `From the Cover Art Archive, saved into the album folder${size}`
}

/** Compare covers' button: a cover file there is replaced; a cover inside the files stays, and one is saved beside
 *  them - as with none. */
export function coverOnlyLabel(albumArt: string): string {
  return albumArt === 'file' ? 'Replace your cover with this one' : 'Save cover only'
}

/** ...and what it does. */
export function coverOnlyHint(albumArt: string): string {
  if (albumArt === 'file') return `Deletes your current cover and saves this one. Nothing else changes. ${COVER_FOR_GOOD}`
  if (albumArt === 'embedded') return `${COVER_INSIDE} This one will be saved beside them and shown instead. ${COVER_INSIDE_KEPT}`
  return 'Save this cover into the album folder, and change nothing else.'
}

/** What the cover alone did: a cover replaced says it was yours, and which file it was; one saved beside a cover
 *  inside the files (the album's `art` before it was saved), that it is shown instead and the files keep theirs. */
export function coverSaved(result: { written: string | null; replaced?: string | null }, albumArt: string): string {
  if (result.replaced) return `Replaced your cover (${result.replaced}) with this pressing's.`
  return `Saved ${result.written}.` + (albumArt === 'embedded' ? ` ${COVER_INSIDE} This one is shown instead; the files keep theirs.` : '')
}

/**
 * What the Apply button says while it works. A pause before the rename is named, so a button
 * busy for a while doesn't read as stuck: the seconds when it is a fixed wait, and no number when
 * it is waiting for Navidrome, which ends when Navidrome has scanned rather than on a clock.
 */
export function applyingLabel(plan: Pick<RetagPlan, 'rename_wait' | 'rename_by'> | null): string {
  if (!plan?.rename_wait) return 'Applying'
  return plan.rename_by === 'navidrome'
    ? 'Applying, waiting for Navidrome'
    : `Applying, renaming in ${plan.rename_wait}s`
}

/** An apply that couldn't write some of the files. */
export function writeFailedWords(failed: number): string {
  return `Couldn't write ${filesWord(failed)}.`
}

/**
 * What an apply did, as a sentence. "Updated the tags in 0 files" is a silly thing to say when only the folder
 * changed, which is exactly what happens if you edit nothing but the edition name. (2.0.8, UX batch 5) In words: it
 * said "Retagged 12 file(s)" and "re-filed the folder".
 */
export function appliedWords(results: Pick<RetagResults, 'tagged' | 'art_written' | 'merged' | 'moved_to'>): string {
  return [
    results.tagged ? `updated the tags in ${filesWord(results.tagged)}` : '',
    results.art_written ? `saved ${results.art_written}` : '',
    results.merged ? 'moved it in beside the other discs'
      : results.moved_to ? 'moved the folder to match its tags' : '',
  ].filter(Boolean).join(', ').replace(/^./, (c) => c.toUpperCase()) + '.'
}
