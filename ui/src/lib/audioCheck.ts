/**
 * The audio check in the web app (3.0.10) - "fake" FLACs: a lossy copy saved as FLAC, a 24-bit file that is
 * 16-bit padded out, a hi-res file upsampled from CD. Pure: no DOM, no fetch. Pinned by ui/test/care.sim.cjs
 * (the run) and ui/test/needslook.sim.cjs (the evidence). The measuring and the judging are the server's
 * (src/audio_check.py, 3.0.8 - notes/audio-check.md); this is what the app does with its answers:
 *
 *  - LIBRARY CARE'S FOURTH RUN, "Check for fake FLACs · N" (app/LibraryCare.tsx, app/useLibraryCare.ts).
 *    WHICH ALBUMS it takes (`audioTargets`): the folders whose scan entry counts a FLAC song with nothing kept
 *    yet. HOW IT GOES (`runCheck`): that list, fixed as the button is pressed, walked ONCE, one album a call -
 *    never a loop until the count is zero, which it may never reach: a song that fails keeps nothing, by
 *    design, and is unchecked again in the next scan. Stop lands after the album being checked; a server
 *    that says it can check nothing (a 503) ends the run there, since every album after would fail the same
 *    way - and so do AWAY_LIMIT albums in a row that deadwax never answered (it restarted, the network went):
 *    a run of three thousand never becomes three thousand failed calls and three thousand rows saying so. WHAT IT FOUND (`groupsOf`, `addChecked`): each album counted under what it came to - flagged by
 *    each issue it raises, borderline, an odd song, a song that couldn't be read, a song (or the whole call)
 *    that couldn't be checked - and listed there with one line of evidence. WHAT IT SAYS (`checkSummary`):
 *    "Checked 212 albums: 3 look lossy, 1 is 24-bit in name only, 5 borderline, 2 couldn't be read."
 *  - NEEDS A LOOK'S EVIDENCE (`audioEvidence`, `evidenceLines`): the album's own sentence for each of the
 *    check's three issues, the server's words - drawn in the album's row and, in the Edit panel, in place of
 *    the issue's generic hint.
 *
 * It is a likelihood with its evidence shown, never proof: nothing here says a file is genuine, only that
 * nothing was found. Sentences the server wrote (`words`, `evidence`) are data, drawn as they are.
 */

import type { AudioCheckAlbum, AudioCheckAnswer, AudioCheckSong } from '../api/types'
import { foldersWord, scopeWords } from './libraryCare'

/* ----- the three issues, and an album's evidence for one ----- */

/** The queue's issue codes the audio check raises (src/metadata_health.py), in the order it raises them. */
export const AUDIO_ISSUES: readonly string[] = ['looks_lossy', 'padded_24bit', 'looks_upsampled']

export function isAudioIssue(code: string): boolean {
  return AUDIO_ISSUES.includes(code)
}

/** What the evidence reads of an album in the scan. */
export interface EvidenceAlbum {
  audio_check?: Pick<AudioCheckAlbum, 'evidence'> | null | undefined
}

/** The album's own evidence for one of the check's issues, in the server's words - null for any other
 *  issue, and for an album the scan says nothing of (a server before 3.0.8, an album with no FLAC). */
export function audioEvidence(album: EvidenceAlbum, code: string): string | null {
  if (!isAudioIssue(code)) return null
  const words = album.audio_check?.evidence?.[code]
  return typeof words === 'string' && words.trim() ? words : null
}

/** The evidence a Needs a look row draws: a line for each OUTSTANDING issue of the check's that has one -
 *  an issue marked fine draws none, as it draws no chip. */
export function evidenceLines(album: EvidenceAlbum, outstanding: readonly string[]): string[] {
  return outstanding.map((code) => audioEvidence(album, code)).filter((words): words is string => words !== null)
}

/* ----- which albums the run takes, and what it says before it starts ----- */

/** What the run reads of an album in the scan. */
export interface CheckAlbum {
  path: string
  artist: string
  album: string
  edition: string
  disc_label?: string | null | undefined
  audio_check?: Pick<AudioCheckAlbum, 'unchecked'> | null | undefined
}

/** The album folders holding a FLAC song with nothing kept yet, in the order given. */
export function audioTargets<T extends Pick<CheckAlbum, 'audio_check'>>(albums: readonly T[]): T[] {
  return albums.filter((album) => (album.audio_check?.unchecked ?? 0) > 0)
}

/** The button that starts the run, and the run's heading on the page. */
export const CHECK_LABEL = 'Check for fake FLACs'
export const CHECK_TITLE = 'Fake FLACs'

/** What the run will do, said before it starts: how many album folders, which, and that it only reads.
 *  It never promises the count will reach zero - a file that can't be read stays unchecked. */
export function checkPlanWords(count: number, typed: string, withFlacs = 1): string {
  const where = scopeWords(typed)
  //? `withFlacs`: how many album folders there hold a FLAC at all - with none, nothing has "been checked"
  if (!count) return withFlacs ? `Every album with FLACs has been checked${where}.` : `No album folder holds a FLAC${where}.`
  return `${foldersWord(count)} with a FLAC not checked yet${where}. About a minute of each song is read, looking for a `
    + 'lossy copy saved as FLAC, 24-bit in name only, or hi-res stretched from a CD. It only reads the files - nothing '
    + 'is changed, moved or removed - and what it suspects is listed in Needs a look. A file that can\'t be read '
    + 'stays unchecked, and is tried again by the next run.'
}

/** What the page says in the button's place when this server can check nothing: which libraries it lacks
 *  only for whoever runs deadwax (`detail`), since nobody else can act on that. */
export function cannotCheckWords(missing: string | null | undefined, detail: boolean): string {
  const lead = "This server can't check FLAC files."
  if (!detail) return `${lead} Tell whoever runs deadwax.`
  const which = (missing ?? '').split(',').map((name) => name.trim()).filter(Boolean)
  if (!which.length) return lead
  return `${lead} deadwax is running without ${which.join(' and ')} - the image has ${which.length === 1 ? 'it' : 'both'}.`
}

/* ----- what an album came to ----- */

/** What a checked album is listed under - one album can be under several. In the order the page draws them. */
export type FoundGroup = 'flagged' | 'borderline' | 'odd' | 'unreadable' | 'failed'

export const FOUND_GROUPS: readonly FoundGroup[] = ['flagged', 'borderline', 'odd', 'unreadable', 'failed']

/** Each group's small heading over its albums. */
export const FOUND_TITLES: Readonly<Record<FoundGroup, string>> = {
  flagged: 'Flagged',
  borderline: 'Borderline',
  odd: 'An odd song',
  unreadable: "Couldn't be read",
  failed: "Couldn't be checked",
}

/**
 * Which groups an album's answer puts it under:
 *  - flagged: the server's own flag (at least half of its judged songs lossy, padded or upsampled);
 *  - borderline: a song that cuts off where the best lossy files do, on an album not flagged - the server's
 *    own rule for the library's count (src/audio_check.py library_summary);
 *  - an odd song: a lossy, padded or upsampled song among too few to flag the album;
 *  - couldn't be read: a song kept as unreadable (a bit depth deadwax can't read) - not tried again;
 *  - couldn't be checked: a song that failed this time - nothing kept, tried again by the next run.
 */
export function groupsOf(answer: AudioCheckAnswer): FoundGroup[] {
  const album = answer.album
  const groups: FoundGroup[] = []
  if (album.flagged) groups.push('flagged')
  if (album.borderline > 0 && !album.flagged) groups.push('borderline')
  if (album.suspect > 0 && !album.flagged) groups.push('odd')
  if (album.unreadable > 0) groups.push('unreadable')
  if (answer.songs.some((song) => song.state === 'failed')) groups.push('failed')
  return groups
}

/** Which songs, as a sentence's subject, and whether it is plural - the server's own way of saying it
 *  (src/audio_check.py _who): "3 of 11 songs", and "of the 10 songs checked" while the album has songs not
 *  judged, so it never speaks for those. */
function who(count: number, album: Pick<AudioCheckAlbum, 'judged' | 'flacs'>): { subject: string; plural: boolean } {
  const { judged } = album
  if (judged === album.flacs) {
    if (count === judged) return { subject: judged === 1 ? 'Its one song' : 'Every song', plural: false }
    return { subject: `${count} of ${judged} songs`, plural: count !== 1 }
  }
  if (count === judged) return judged === 1 ? { subject: 'The one song checked', plural: false } : { subject: `All ${judged} songs checked`, plural: true }
  return { subject: `${count} of the ${judged} songs checked`, plural: count !== 1 }
}

/** A cut-off to one decimal, as the server's own sentences say it (src/audio_check.py khz). The cut-offs sit on
 *  250 Hz steps, so half of them end in 5 - and Python rounds a half to the even digit ("20.2" for 20.25) where
 *  toFixed rounds it up: this rounds as Python does, so a line never says 20.3 of a song the server calls 20.2. */
function kHz(value: number): string {
  const tenths = value * 10
  const below = Math.floor(tenths)
  const rounded = tenths - below === 0.5 ? below + (below % 2) : Math.round(tenths)
  return (rounded / 10).toFixed(1)
}

/** Where the borderline songs stop: one figure, or the range they span. */
function cutOff(songs: readonly AudioCheckSong[]): string {
  const stops = songs.map((song) => song.khz).filter((value): value is number => typeof value === 'number' && Number.isFinite(value))
  if (!stops.length) return ''
  const low = kHz(Math.min(...stops))
  const high = kHz(Math.max(...stops))
  return low === high ? `${low} kHz` : `${low}–${high} kHz`
}

/**
 * An album's one line of evidence under a group:
 *  - flagged: the server's sentence for each issue it raises, as written;
 *  - borderline: "3 of 11 songs cut off at 20.2–20.6 kHz, as the best lossy files do - and plenty of real
 *    masters." - built from the borderline songs, in the words the server uses for one song;
 *  - an odd song: "1 of 12 songs: " and the first such song's own sentence;
 *  - couldn't be read, couldn't be checked: the first such song's own sentence.
 */
export function foundLine(group: FoundGroup, answer: AudioCheckAnswer): string {
  const { album, songs } = answer
  if (group === 'flagged') {
    return album.issues.map((code) => album.evidence?.[code] ?? '').filter(Boolean).join(' ')
  }
  if (group === 'borderline') {
    //? a song's verdict is "borderline" only with none of the three findings - the album's own count of them
    const these = songs.filter((song) => song.state === 'checked' && song.verdict === 'borderline')
    const { subject, plural } = who(these.length || album.borderline, album)
    const at = cutOff(these)
    return `${subject} ${plural ? 'cut' : 'cuts'} off ${at ? `at ${at}` : 'early'}, as the best lossy files do - and plenty of real masters.`
  }
  if (group === 'odd') {
    const these = songs.filter((song) => song.state === 'checked' && song.findings.length > 0)
    const { subject } = who(these.length || album.suspect, album)
    return these[0]?.words ? `${subject}: ${these[0].words}` : `${subject}.`
  }
  return songs.find((song) => song.state === (group === 'unreadable' ? 'unreadable' : 'failed'))?.words ?? ''
}

/** A found album as its row names it: "Artist - Album", its edition (or which discs the folder holds) after
 *  it - the folder's path for an album with no tags to name it by. */
export function foundName(album: Pick<CheckAlbum, 'path' | 'artist' | 'album' | 'edition' | 'disc_label'>): string {
  const name = [album.artist, album.album].filter(Boolean).join(' - ') || album.path
  const edition = album.disc_label || album.edition
  return edition ? `${name} · ${edition}` : name
}

/* ----- the run ----- */

/** One album the run found something about: its folder, its name, its line - and what the Edit panel has
 *  done to it since (`deleted`: the row stays, saying so, and opens nothing). */
export interface FoundRow {
  path: string
  name: string
  line: string
  deleted?: boolean
}

/** How many ALBUMS came to each thing. An album raising two issues counts under each. */
export interface CheckTally {
  lossy: number
  padded: number
  upsampled: number
  borderline: number
  odd: number
  unreadable: number
  failed: number
}

/** The run under way, or the last one's result. */
export interface CheckRun {
  total: number
  done: number
  running: boolean
  /** albums whose call answered - "Checked N albums" */
  answered: number
  /** songs the run measured: any at all, and the scan the page holds is behind what is kept */
  measured: number
  tally: CheckTally
  found: Readonly<Record<FoundGroup, readonly FoundRow[]>>
  /** the run ended by itself, and why, in words: the server said it can check nothing (its own words), or
   *  deadwax stopped answering (CHECK_AWAY) */
  cannot: string | null
}

export function startCheck(total: number): CheckRun {
  return {
    total, done: 0, running: true, answered: 0, measured: 0,
    tally: { lossy: 0, padded: 0, upsampled: 0, borderline: 0, odd: 0, unreadable: 0, failed: 0 },
    found: { flagged: [], borderline: [], odd: [], unreadable: [], failed: [] },
    cannot: null,
  }
}

const listed = (run: CheckRun, groups: readonly FoundGroup[], row: (group: FoundGroup) => FoundRow): CheckRun['found'] => {
  const found = { ...run.found }
  for (const group of groups) found[group] = [...found[group], row(group)]
  return found
}

/** The run with one more album done: what its answer came to counted, and the album listed under each. */
export function addChecked(run: CheckRun, album: CheckAlbum, answer: AudioCheckAnswer): CheckRun {
  const groups = groupsOf(answer)
  const has = (group: FoundGroup) => (groups.includes(group) ? 1 : 0)
  const raises = (code: string) => (answer.album.flagged && answer.album.issues.includes(code) ? 1 : 0)
  return {
    ...run,
    done: run.done + 1,
    answered: run.answered + 1,
    measured: run.measured + (answer.measured || 0),
    tally: {
      lossy: run.tally.lossy + raises('looks_lossy'),
      padded: run.tally.padded + raises('padded_24bit'),
      upsampled: run.tally.upsampled + raises('looks_upsampled'),
      borderline: run.tally.borderline + has('borderline'),
      odd: run.tally.odd + has('odd'),
      unreadable: run.tally.unreadable + has('unreadable'),
      failed: run.tally.failed + has('failed'),
    },
    found: listed(run, groups, (group) => ({ path: album.path, name: foundName(album), line: foundLine(group, answer) })),
  }
}

/** ...and with one more album done whose call failed outright: `words` say why, in a listener's words. */
export function addFailedCall(run: CheckRun, album: CheckAlbum, words: string): CheckRun {
  return {
    ...run,
    done: run.done + 1,
    tally: { ...run.tally, failed: run.tally.failed + 1 },
    found: listed(run, ['failed'], () => ({ path: album.path, name: foundName(album), line: words })),
  }
}

/** What the Edit panel did to an album the run lists: a rename followed (its row opens the folder as it is
 *  now), a delete marked. The run itself when no row is that folder's. */
export function foundMoved(run: CheckRun, from: string, to: string | null): CheckRun {
  if (!FOUND_GROUPS.some((group) => run.found[group].some((row) => row.path === from))) return run
  const found = { ...run.found }
  for (const group of FOUND_GROUPS) {
    found[group] = found[group].map((row) => (row.path !== from ? row : to === null ? { ...row, deleted: true } : { ...row, path: to }))
  }
  return { ...run, found }
}

/** What one album's call came to: its answer; a failure, in words; or the server saying it can check
 *  nothing at all (`cannot`), which ends the run. */
export type CheckOutcome = { answer: AudioCheckAnswer } | { failed: string; away?: boolean } | { cannot: string }

/** How many albums in a row deadwax may fail to answer before the run ends by itself, and what it says then. An
 *  album deadwax REFUSED (its folder gone since the scan, say) is an answer: only a call that never reached it, or
 *  timed out, counts (`away`). */
export const AWAY_LIMIT = 3
export const CHECK_AWAY = 'deadwax stopped answering, so the check ended here.'

/** Said of an album whose call failed with nothing better to say. */
export const CHECK_CALL_FAILED = "Couldn't check this album."

/**
 * Run `step` over `targets` ONCE, one album at a time, in order - never again over what is left: the count
 * of unchecked albums may never reach zero. `stopped` is asked before each album, so a Stop pressed lands
 * after the album being checked. `progress` hears the run as it starts, after each album, and as it ends
 * (`running` false). A step that throws anyway counts its album as one that couldn't be checked; one that
 * says the server can check nothing ends the run with the album not done; and AWAY_LIMIT albums in a row that
 * deadwax never answered end it too, those albums counted as not checked.
 */
export async function runCheck<T extends CheckAlbum>(
  targets: readonly T[],
  step: (album: T) => Promise<CheckOutcome>,
  progress: (run: CheckRun) => void,
  stopped: () => boolean,
): Promise<CheckRun> {
  let run = startCheck(targets.length)
  let away = 0
  progress(run)
  for (const album of targets) {
    if (stopped()) break
    let outcome: CheckOutcome
    try {
      outcome = await step(album)
    } catch {
      outcome = { failed: CHECK_CALL_FAILED }
    }
    if ('cannot' in outcome) {
      run = { ...run, cannot: outcome.cannot }
      break
    }
    run = 'answer' in outcome ? addChecked(run, album, outcome.answer) : addFailedCall(run, album, outcome.failed)
    progress(run)
    away = 'failed' in outcome && outcome.away ? away + 1 : 0
    if (away >= AWAY_LIMIT && run.done < run.total) {
      run = { ...run, cannot: CHECK_AWAY }
      break
    }
  }
  run = { ...run, running: false }
  progress(run)
  return run
}

/**
 * What a finished run found, in sentences: "Checked 212 albums: 3 look lossy, 1 is 24-bit in name only, 1
 * looks upsampled, 5 borderline, 2 have an odd song, 2 couldn't be read." - a part with none left out, and
 * "nothing found" (never "all genuine": the best lossy files leave nothing to find) when there is no part.
 * Then what couldn't be checked, which the next run tries again; then why it ended early, if it did.
 */
export function checkSummary(run: CheckRun): string {
  const tally = run.tally
  const verb = (count: number, one: string, many: string) => `${count} ${count === 1 ? one : many}`
  const parts = [
    tally.lossy ? verb(tally.lossy, 'looks lossy', 'look lossy') : '',
    tally.padded ? verb(tally.padded, 'is 24-bit in name only', 'are 24-bit in name only') : '',
    tally.upsampled ? verb(tally.upsampled, 'looks upsampled', 'look upsampled') : '',
    tally.borderline ? `${tally.borderline} borderline` : '',
    tally.odd ? verb(tally.odd, 'has an odd song', 'have an odd song') : '',
    tally.unreadable ? `${tally.unreadable} couldn't be read` : '',
  ].filter(Boolean)
  return [
    //? "nothing found" beside songs that couldn't be checked speaks only for what was read
    run.answered ? `Checked ${verb(run.answered, 'album', 'albums')}: ${parts.join(', ') || (tally.failed ? 'nothing found in what could be read' : 'nothing found')}.` : '',
    tally.failed ? `${tally.failed} couldn't be checked - run it again to try ${tally.failed === 1 ? 'it' : 'them'} again.` : '',
    run.cannot ?? '',
    run.done < run.total ? `Stopped at ${run.done} of ${run.total}.` : '',
  ].filter(Boolean).join(' ')
}
