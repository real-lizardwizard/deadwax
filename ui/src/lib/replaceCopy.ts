/**
 * Find another copy in the web app (F4b; notes/audio-check.md "F4b - the web's Find another copy"). Pure: no
 * DOM, no fetch. Pinned by ui/test/replace.sim.cjs.
 *
 * An album the audio check suspects (a lossy copy saved as FLAC, a 24-bit file padded out, hi-res stretched
 * from a CD) can be looked for again on Soulseek and, when a copy passes the same check, have its songs
 * REPLACED where they are. The finding, the checking and the replacing are the server's (src/replace_copy.py,
 * src/routes/download.py, src/poller.py - F4a); this is what the app does with its answers:
 *
 *  - WHO IS OFFERED IT, AND WHERE (`offerFor`): someone with BOTH Get albums and Look after the library, on an
 *    album with one of the check's three issues outstanding, in Needs a look's row, the Edit panel's issue line
 *    and Library care's Fake FLACs list - a button, "Find another copy". An album with no release id, or none
 *    for its release group, reads "Apply a release first." in the button's place: the search is for a pressing,
 *    and applying a release writes both ids. Never offered where the scan says this server can't check FLACs.
 *  - SOURCES IN THIS MODE (`sourcesHead`, `leftOutWords`): the head says it is looking for another copy, that
 *    only FLAC copies are shown, and the server's own sentence when it doesn't know who the copy came from; a
 *    card whose peer is left out says why in the server's words, and its Get is off.
 *  - THE CONFIRMATION (`confirmWords`, `oldQuality`): one dialog before a Get in this mode - which album and
 *    what it is now, what would take its place, that it must pass the check, what is kept, that there is no undo.
 *  - REQUESTS (`replaceRow`): where the download stands, in the server's words, and the answers it takes -
 *    by state, never guessed: only an answer the server lists (`answers`) is offered.
 *
 * Sentences the server wrote (`words`, `detail`, a left-out peer's `words`) are data, drawn as they are.
 */

import type { AudioCheckAlbum, DownloadJob, FindReplaces, JobReplaces, LeftOut, ReplaceAnswer, ReplaceSeen, ReplaceState, TrackDetails } from '../api/types'
import { AUDIO_ISSUES } from './audioCheck'
import { formatSize } from './format'
import { can, type Permissions } from './permissions'

/* ----- who is offered it, and where ----- */

/** The button, in its three places - and what it says while the album's pressings are being read. */
export const FIND_ANOTHER = 'Find another copy'
export const FINDING = 'Finding…'
/** In the button's place for an album no search can be made for (the server's own lead, src/replace_copy.py NO_RELEASE). */
export const APPLY_FIRST = 'Apply a release first.'

/** Find another copy ends in songs being deleted, and starts a download: both permissions, as the server asks. */
export function mayReplace(perms: Permissions): boolean {
  return can(perms, 'request') && can(perms, 'library')
}

/** What an album's row is offered: the button, the words in its place, or nothing. */
export type Offer = 'button' | 'apply' | null

/** What the offer reads of an album in the scan. */
export interface OfferAlbum {
  release_mbid?: string | null | undefined
  release_group_mbid?: string | null | undefined
}

/**
 * What an album is offered. `outstanding` are its issues not marked fine (lib/metadataQueue.ts outstandingIssues) -
 * an issue the listener called fine offers nothing, as it draws no chip. `checks` is false when the scan says this
 * server can't check FLACs (`audio_check.available === false`): a copy could never be passed, so none is looked for.
 */
export function offerFor(album: OfferAlbum, outstanding: readonly string[], perms: Permissions, checks = true): Offer {
  if (!mayReplace(perms) || !checks) return null
  if (!outstanding.some((code) => AUDIO_ISSUES.includes(code))) return null
  const release = (album.release_mbid ?? '').trim()
  const group = (album.release_group_mbid ?? '').trim()
  return release && group ? 'button' : 'apply'
}

/** What VoiceOver hears for the button: which album it is for. */
export function findAnotherLabel(name: string): string {
  return name.trim() ? `${FIND_ANOTHER} of ${name.trim()}` : FIND_ANOTHER
}

/** Why a press opened nothing, said after the button: the album's pressing isn't among its album's on MusicBrainz
 *  (merged or removed there since the album was tagged)... */
export const NOT_FOUND = "deadwax couldn't find this pressing on MusicBrainz. Apply a release again, then try."
/** ...MusicBrainz broke its list of pressings off part way (a short list would pass for all of them)... */
export const LIST_BROKEN = "MusicBrainz didn't give all of this album's pressings. Try again in a minute."
/** ...or couldn't be asked at all (lib/errorWords.ts says which way, this when it can't tell). */
export const ASK_FAILED = "MusicBrainz couldn't be asked about this album."

/* ----- Sources in this mode ----- */

export const SOURCES_TITLE = 'Find another copy'
export const FLAC_ONLY = 'Only FLAC copies are shown.'

/** The head's lines under the album: FLAC only, then the server's sentence when it doesn't know the source. */
export function sourcesHead(replaces: Pick<FindReplaces, 'words'> | null | undefined): string[] {
  const words = (replaces?.words ?? '').trim()
  return words ? [FLAC_ONLY, words] : [FLAC_ONLY]
}

/** Why a card's peer is left out, in the server's words - null for a card that isn't. */
export function leftOutWords(candidate: { left_out?: LeftOut | null | undefined }): string | null {
  if (!candidate.left_out) return null
  const words = (candidate.left_out.words ?? '').trim()
  return words || 'Left out of this search'
}

/* ----- the confirmation ----- */

export const CONFIRM_ACTION = 'Get and replace'
export const CONFIRM_CANCEL = 'Cancel'

const plural = (count: number, one: string, many: string) => (count === 1 ? one : many)

/** "44.1", "96", "88.2" - a rate in kHz as a source card writes one (lib/candidates.ts trimRate). */
function kHz(hz: number): string {
  return String(Math.round(hz / 100) / 10)
}

const span = (values: readonly number[], show: (n: number) => string) => {
  if (!values.length) return ''
  const low = Math.min(...values)
  const high = Math.max(...values)
  return low === high ? show(low) : `${show(low)}-${show(high)}`
}

/** What the scan says of the album, for the fallback. */
export interface OldAlbum {
  formats?: readonly string[] | null | undefined
  total_size?: number | null | undefined
}

/**
 * The quality of the copy you have, written as a source card writes one ("FLAC 24/96", "FLAC 16-24/44.1-96"),
 * from its files as they are on disk (GET /library/tracks) - or, until those are read (the dialog never waits
 * for them) and when they can't be, what the scan knows: "FLAC · 412 MB".
 */
export function oldQuality(files: readonly Pick<TrackDetails, 'format' | 'sample_rate' | 'bits_per_sample'>[] | null | undefined, album: OldAlbum): string {
  const read = files ?? []
  if (read.length) {
    const formats = [...new Set(read.map((file) => (file.format || '').toUpperCase()).filter(Boolean))].join(', ')
    const depths = read.map((file) => file.bits_per_sample).filter((n): n is number => typeof n === 'number' && n > 0)
    const rates = read.map((file) => file.sample_rate).filter((n): n is number => typeof n === 'number' && n > 0)
    const depth = span(depths, String)
    const rate = span(rates, kHz)
    if (formats && depth && rate) return `${formats} ${depth}/${rate}`
    if (formats && depth) return `${formats} ${depth}-bit`
    if (formats && rate) return `${formats} ${rate} kHz`
    if (formats) return formats
  }
  const formats = (album.formats ?? []).filter(Boolean).map((format) => format.toUpperCase()).join(', ') || 'FLAC'
  const size = typeof album.total_size === 'number' && album.total_size > 0 ? formatSize(album.total_size) : ''
  return size ? `${formats} · ${size}` : formats
}

export interface ConfirmInput {
  album: string
  artist: string
  /** how many songs the album folder holds */
  songs: number
  /** the album's folder, relative to the library */
  path: string
  /** the copy you have (oldQuality) */
  has: string
  /** the copy picked, as its card writes it (lib/candidates.ts qualityText) */
  gets: string
  /** who it comes from */
  from: string
}

export interface ConfirmWords {
  title: string
  lines: string[]
  action: string
  cancel: string
}

/** The dialog's words: which album and what it is now, what takes its place and on what condition, what is
 *  kept, what happens when a copy fails, and that there is no undo. */
export function confirmWords(input: ConfirmInput): ConfirmWords {
  const album = input.album.trim() || 'this album'
  const by = input.artist.trim() ? `${album} by ${input.artist.trim()}` : album
  const songs = `${input.songs} ${plural(input.songs, 'song', 'songs')}`
  return {
    title: input.album.trim() ? `Replace this copy of ${input.album.trim()}?` : 'Replace this copy?',
    lines: [
      `${by}: ${songs}, ${input.has}, in ${input.path}.`,
      `With ${input.gets} from ${input.from}, if it passes deadwax's check for fake FLACs.`,
      'When a copy passes, your old songs are deleted and the new ones take their places, keeping their file names, tags and pictures.',
      'If it fails, the next source is tried, up to three. Anything doubtful waits for your answer in Requests.',
      'There is no undo.',
    ],
    action: CONFIRM_ACTION,
    cancel: CONFIRM_CANCEL,
  }
}

/* ----- Requests ----- */

/** Which heading a download that replaces a copy goes under - null for one still coming, which is where any
 *  download of its status is. */
export function replaceSection(state: ReplaceState): 'downloading' | 'attention' | 'done' | null {
  switch (state) {
    case 'coming': return null
    case 'checking': case 'replacing': return 'downloading'
    case 'replaced': case 'kept': case 'ended': return 'done'
    default: return 'attention'
  }
}

/**
 * What the download is for, on a row that says nothing else of it: one still on its way, and (review, M1) one
 * that failed or was cancelled - whose buttons start it again, and a download that deletes songs by itself
 * when its copy passes must never read as an ordinary one. The other states' own words say it (a copy checked,
 * waiting, refused, put in place).
 */
export const TO_REPLACE = 'To replace the copy in your library'
/** A copy refused and the next source being asked - nothing to press meanwhile. */
export const ASKING_NEXT = 'Asking the next source…'
/** What the bar's line ends with while the copy is checked, and while its songs are put in place. */
export const CHECKING = 'checking this copy…'
export const REPLACING = 'replacing your songs…'
/** ...and an Arriving card's short word for each. */
export const CHECKING_BRIEF = 'checking…'
export const REPLACING_BRIEF = 'replacing…'

/** One answer's button. `asks`: pressed, the card asks first (a replace that the check wasn't sure of). */
export interface ReplaceButton {
  answer: ReplaceAnswer
  label: string
  /** what it says while its answer is on its way to the poller */
  busy: string
  kind: 'main' | 'secondary'
  asks: boolean
}

/** In the buttons' place for someone who can't answer: every answer is Look after the library's. */
export const REPLACE_OFF = 'Answering this needs Look after the library - ask an admin.'

/**
 * (review, L7) "Get and replace" that asked for nothing, as Sources says it: deadwax's answer named no folder to
 * replace, or the search on screen isn't the one the question was about. The sentence is a listener's, drawn
 * through lib/errorWords.ts; the two WHYs are for whoever runs deadwax, under it.
 */
export const NOT_ASKED = "Nothing was asked for: deadwax couldn't tell which album this copy would replace."
export const NO_FOLDER_WHY = "the search's answer named no folder to replace - is the server older than this page?"
export const OTHER_SEARCH_WHY = 'the search on screen is for another folder than the one the question named'

/** The card's question before "Replace anyway". */
export const REPLACE_ANYWAY_QUESTION = "The check wasn't sure of this copy. Replace your songs with it anyway? There is no undo."
export const NOT_NOW = 'Not now'

const BUTTONS: Readonly<Record<string, Omit<ReplaceButton, 'answer'>>> = {
  //? held: the check wasn't sure, and the listener decides - asked once more, in the card
  'held:replace': { label: 'Replace anyway', busy: 'Replacing…', kind: 'main', asks: true },
  //? paused: the copy passed (or was never judged) and couldn't be put in place - the same answer tries it again
  'paused:replace': { label: 'Try again', busy: 'Trying again…', kind: 'main', asks: false },
  another: { label: 'Try another source', busy: 'Trying another source…', kind: 'secondary', asks: false },
  keep: { label: 'Keep what I have', busy: 'Keeping yours…', kind: 'secondary', asks: false },
  finish: { label: 'Finish replacing', busy: 'Finishing…', kind: 'main', asks: false },
}

/** The buttons a row draws: the answers the SERVER says are open, in the order it gives them, each in words. */
export function replaceButtons(replaces: Pick<JobReplaces, 'state' | 'answers'>): ReplaceButton[] {
  const buttons: ReplaceButton[] = []
  for (const answer of replaces.answers ?? []) {
    const words = BUTTONS[`${replaces.state}:${answer}`] ?? BUTTONS[answer]
    if (!words) continue
    //? with nothing else to press, the one way on is the card's main button
    buttons.push({ answer, ...words })
  }
  if (buttons.length && !buttons.some((button) => button.kind === 'main')) buttons[0] = { ...buttons[0]!, kind: 'main' }
  return buttons
}

const count = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`

/**
 * A held copy's counts, from what the check kept of it (AlbumVerdict.summary()): "Of its 11 songs: 2 look
 * lossy, 3 borderline, 1 couldn't be checked." A held copy carries no evidence sentences of its own - one that
 * raises an issue is refused, never held - so the counts are what there is. Null with nothing to count.
 */
export function countsLine(evidence: Partial<AudioCheckAlbum> | null | undefined): string | null {
  if (!evidence) return null
  const songs = evidence.flacs ?? 0
  if (!(songs > 0)) return null
  const unjudged = Math.max(0, songs - (evidence.judged ?? 0) - (evidence.unreadable ?? 0))
  const parts = [
    evidence.lossy ? count(evidence.lossy, 'looks lossy', 'look lossy') : null,
    evidence.padded ? count(evidence.padded, 'is 24-bit in name only', 'are 24-bit in name only') : null,
    evidence.upsampled ? count(evidence.upsampled, 'looks upsampled', 'look upsampled') : null,
    evidence.borderline ? `${evidence.borderline} borderline` : null,
    evidence.unreadable ? `${evidence.unreadable} couldn't be read` : null,
    unjudged ? `${unjudged} couldn't be checked` : null,
  ].filter((part): part is string => part !== null)
  if (!parts.length) return null
  return `Of its ${count(songs, 'song', 'songs')}: ${parts.join(', ')}.`
}

/** A download that replaces a copy, as its Requests row says it. */
export interface ReplaceRow {
  state: ReplaceState
  /** the replace's own sentence for where it stands, the server's, as sent - null where the row's usual words speak */
  words: string | null
  /** the plan's or an exception's own words - the server sends them to an admin only */
  detail: string | null
  /** a held copy's counts */
  counts: string | null
  /** a plain line under the row: what the download is for, or that the next source is being asked */
  note: string | null
  /** the answers it takes now */
  buttons: ReplaceButton[]
  /** whose copy the row is at (the job's `username`): with `state`, the copy an answer pressed here is about (seenCopy) */
  peer: string
  /** "Same source again" may be offered: stopped as any download stops - not a copy the check refused */
  same: boolean
  /** an answer is on its way: every button waits, and the one pressed says what it is doing */
  answering: ReplaceAnswer | null
}

/** Whether the check refused the copy this row is at: its notice is a refusal (not damage), from its own source. */
export function checkRefused(job: Pick<DownloadJob, 'notice' | 'username'>): boolean {
  return job.notice?.kind === 'refused' && !!job.notice.from && job.notice.from === job.username
}

/**
 * The row of a download that replaces a copy - null for any other download. `answering`: the answer pressed and
 * not yet seen in the row (the poller acts at its next pass).
 */
export function replaceRow(job: Pick<DownloadJob, 'replaces' | 'notice' | 'username'>, answering: ReplaceAnswer | null = null): ReplaceRow | null {
  const replaces = job.replaces
  if (!replaces) return null
  const state = replaces.state
  const words = (replaces.words ?? '').trim() || null
  const stopped = state === 'failed' || state === 'cancelled'
  return {
    state,
    words,
    detail: (replaces.detail ?? '').trim() || null,
    counts: state === 'held' ? countsLine(replaces.evidence) : null,
    note: state === 'coming' || stopped ? TO_REPLACE : state === 'moving' ? ASKING_NEXT : null,
    buttons: replaceButtons(replaces),
    peer: job.username ?? '',
    same: stopped && !checkRefused(job),
    answering,
  }
}

/**
 * A download "Clear done" never takes: a replace that waits for an answer, or one whose answer the poller has
 * yet to act on - the server keeps those rows (src/store.py REPLACE_WAITS: held, paused, stopped, and one told
 * to check or replace), since the row is the only way to answer it. So the page never hides one either.
 */
export function staysListed(job: Pick<DownloadJob, 'replaces'>): boolean {
  const state = job.replaces?.state
  return state === 'held' || state === 'paused' || state === 'stopped' || state === 'checking' || state === 'replacing'
}

/** A Done row's tone: an album that changed since the ask ended it with nothing replaced - amber. */
export function replaceTone(state: ReplaceState): 'plain' | 'warning' {
  return state === 'ended' ? 'warning' : 'plain'
}

/** What a finished row says when the server sent no sentence (an older job): by its state. */
export const DONE_FALLBACK: Readonly<Partial<Record<ReplaceState, string>>> = {
  replaced: 'Replaced with another copy',
  kept: 'You kept the copy you have',
  ended: 'Nothing was replaced',
}

/**
 * THE COPY AN ANSWER IS ABOUT. An answer names no copy - only "replace", "keep"... - and each ends in an
 * album's songs being replaced or not, with no undo. A row can change under a button: "Replace anyway" asked
 * over one peer's held copy while, elsewhere, another source was tried and ITS copy came and was held (the row
 * reads the same: held, the same answers); or a paused copy's "Try again" - the same `replace` - pressed after
 * the copy was checked and held, which would replace with a doubtful copy and ask nothing. So every answer
 * carries what the row it was pressed on showed (its state, its peer), the server refuses one for a download
 * that has changed since, and a question asked over a copy is that copy's alone.
 */

/** What a replace's row shows of the copy an answer pressed on it is about. */
export function seenCopy(row: Pick<ReplaceRow, 'state' | 'peer'>): ReplaceSeen {
  return { state: row.state, peer: row.peer }
}

/** A question asked in a card ("Replace anyway" asks first): the answer its yes gives, and the copy it was opened over. */
export interface AskedOver {
  answer: ReplaceAnswer
  seen: ReplaceSeen
}

/**
 * Whether a question still stands: the row is still at the copy it was opened over - the same state AND the same
 * peer, not only an answer still on offer (the next peer's held copy offers the very same ones) - and still
 * takes that answer by asking first.
 */
export function questionStands(asked: AskedOver | null, row: Pick<ReplaceRow, 'state' | 'peer' | 'buttons'> | null): asked is AskedOver {
  if (!asked || !row) return false
  if (row.state !== asked.seen.state || row.peer !== asked.seen.peer) return false
  return row.buttons.some((button) => button.answer === asked.answer && button.asks)
}

/**
 * Whether an answer pressed has been acted on, so the row may stop saying it is on its way: the row has left
 * the state it was pressed in, or no longer takes that answer.
 */
export function answered(pressed: { answer: ReplaceAnswer; state: ReplaceState }, replaces: Pick<JobReplaces, 'state' | 'answers'> | null | undefined): boolean {
  if (!replaces) return true
  return replaces.state !== pressed.state || !(replaces.answers ?? []).includes(pressed.answer)
}
