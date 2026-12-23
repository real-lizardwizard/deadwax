import type { Candidate, DownloadInFlight, FindCandidatesResponse, FormatPreference, HeldPressing } from '../api/types'
import { formatSpeed } from './format'

/**
 * The candidates' logic, with no DOM - ported from the main page's main.js in v0.9.10 so
 * ui/test/candidates.sim.cjs can hold it. The main page's candidates panel drew it until that page
 * retired in 2.0.0-player.66; the app's Sources (app/Sources.tsx, app/SourceCard.tsx) draws it now.
 */

/**
 * The score's six signals by name (2.0.6, UX batch 3: "titles", "count", "lengths", "peer" said what the code calls
 * them - "track names", "track count", "track lengths", "availability" say what each measures), and what each one
 * measures, in a line a source card draws beside its chip - true to src/matching.py score_candidate:
 *  - title_match: the share of the pressing's tracks paired with a file by its name (match_tracks_to_files);
 *  - track_count: how near the number of files is to the number of tracks (score_track_count);
 *  - duration_match: the share of paired tracks whose length agrees, to within DURATION_TOLERANCE_SEC (8 s);
 *  - edition: the edition words in its name (deluxe, remaster...) against the pressing's; its year in the name only
 *    ever adds (+0.25, capped), so a wrong year costs nothing and the line never says the year must match (score_edition);
 *  - format: lossless against the Format setting (score_format);
 *  - peer: a free upload slot, the queue ahead, their advertised speed (score_peer).
 */
export const SIGNAL_LABELS: Readonly<Record<string, string>> = {
  title_match: 'track names',
  track_count: 'track count',
  duration_match: 'track lengths',
  edition: 'edition',
  format: 'format',
  peer: 'availability',
}

export const SIGNAL_MEANINGS: Readonly<Record<string, string>> = {
  title_match: "the pressing's tracks it has, found by their names",
  track_count: "how near its number of files is to the pressing's tracks",
  duration_match: 'the tracks found whose length is right, to within 8 seconds',
  edition: 'whether its name says the same edition (deluxe, remaster…) - its year there helps',
  format: 'lossless or not, as your Format asks',
  peer: 'how soon it can start: a free slot, a short queue, their speed',
}

export interface CandidateFilters {
  freeSlotOnly: boolean
  completeOnly: boolean
  /** 0-100, against the score as a percentage */
  minScore: number
  /** Empty means every format. Reset with each new result - they are that result's formats. */
  formats: ReadonlySet<string>
  /** Per-signal minimums, 0-100. 0 is off. */
  minSignals: Readonly<Record<string, number>>
  /** What the files must be at least, and how big the folder may be. See QualityFilters. */
  quality: QualityFilters
  /**
   * Every file lossless (2.0.0-player.15) - the app's Lossless chip, and its "Lossless" quality
   * floor. Judged by the folder's formats, so UNKNOWN never passes: a folder whose formats nobody
   * could tell is not a lossless one. Optional (the main page's panel, which had no such
   * chip, built its filters without it).
   */
  lossless?: boolean
  /**
   * Every track of the pressing present (2.0.0-player.50) - the app's Complete albums only chip,
   * judged as a source card counts its Tracks (everyTrackPresent): no AUDIO track missing, so a CD+DVD
   * shared whole ("14 of 14") passes. `completeOnly` was the main page's own, counted against every
   * track, a DVD's film included, and is left as it was. Optional, as `lossless` is.
   */
  everyTrack?: boolean
}

/**
 * Whether a folder holds every track of the pressing (2.0.0-player.50), as its card's Tracks counts them
 * (tracksText) and its Missing line names them: nothing missing of the release's AUDIO tracks - a video
 * track is never missing from a folder of audio. An answer without `audio_expected` counts matched
 * against expected, as the main page did. With no tracklist to count against (the album as a whole,
 * when MusicBrainz couldn't list its pressings) there is nothing to be complete against, and the folder
 * passes, as the main page's Complete albums only let it.
 */
export function everyTrackPresent(candidate: Candidate): boolean {
  if (!candidate.expected_tracks) return true
  const audio = candidate.audio_expected
  if (typeof audio !== 'number' || audio <= 0) return candidate.matched_tracks >= candidate.expected_tracks
  return Math.max(candidate.missing_count ?? 0, candidate.missing_tracks?.length ?? 0) === 0
}

/**
 * Quality filters (v0.9.11, asked for: "filter and search by bitrate and depth, maybe by file
 * size"). Every field 0 = off. Each is judged against the folder's WORST file - a 320 album
 * with one 128 track is not a 320 album.
 *
 * UNKNOWN cannot satisfy a minimum, as with the signal sliders: many clients report no bit depth
 * or sample rate, and a folder that might be 16/44 must not pass "24-bit". One exception, and
 * only for bitrate: a lossless folder with no reported bitrate passes a bitrate minimum, because
 * any lossless file is above any lossy bitrate you could ask for, and hiding every unreported
 * FLAC behind "at least 320" would be absurd.
 */
interface QualityFilters {
  /** kbps */
  minBitrate: number
  /** bits */
  minBitDepth: number
  /** Hz */
  minSampleRate: number
  /** MB, the folder's total */
  minSizeMb: number
  maxSizeMb: number
}

export const NO_QUALITY_FILTERS: QualityFilters = {
  minBitrate: 0, minBitDepth: 0, minSampleRate: 0, minSizeMb: 0, maxSizeMb: 0,
}

export const LOSSLESS_FORMATS: ReadonlySet<string> = new Set(['flac', 'alac', 'ape', 'wav', 'aiff', 'aif', 'wv'])

function allLossless(candidate: Candidate): boolean {
  return candidate.formats.length > 0 && candidate.formats.every((f) => LOSSLESS_FORMATS.has(f))
}

const MB = 1024 * 1024

export function passesQuality(candidate: Candidate, quality: QualityFilters): boolean {
  if (quality.minBitrate) {
    const bitrates = candidate.bitrates ?? []
    if (bitrates.length) {
      if (Math.min(...bitrates) < quality.minBitrate) return false
    } else if (!allLossless(candidate)) {
      return false
    }
  }
  if (quality.minBitDepth) {
    const depths = candidate.bit_depths ?? []
    if (!depths.length || Math.min(...depths) < quality.minBitDepth) return false
  }
  if (quality.minSampleRate) {
    const rates = candidate.sample_rates ?? []
    if (!rates.length || Math.min(...rates) < quality.minSampleRate) return false
  }
  if (quality.minSizeMb && candidate.total_size < quality.minSizeMb * MB) return false
  if (quality.maxSizeMb && candidate.total_size > quality.maxSizeMb * MB) return false
  return true
}

export function noSignalMinimums(): Record<string, number> {
  return Object.fromEntries(Object.keys(SIGNAL_LABELS).map((k) => [k, 0]))
}

export function passesFilters(candidate: Candidate, filters: CandidateFilters): boolean {
  if (filters.freeSlotOnly && !candidate.has_free_slot) return false
  if (Math.round(candidate.score * 100) < filters.minScore) return false

  if (filters.completeOnly && candidate.expected_tracks
      && candidate.matched_tracks < candidate.expected_tracks) return false

  if (filters.formats.size && !candidate.formats.some((f) => filters.formats.has(f))) return false

  if (filters.lossless && !allLossless(candidate)) return false

  if (filters.everyTrack && !everyTrackPresent(candidate)) return false

  for (const [signal, minimum] of Object.entries(filters.minSignals)) {
    if (!minimum) continue
    const value = candidate.signals[signal as keyof typeof candidate.signals]
    //? null means the signal couldn't be judged - slskd didn't report track lengths, say. If
    //? you've asked for a minimum there, "unknown" cannot satisfy it.
    if (value === null || value === undefined) return false
    if (Math.round(value * 100) < minimum) return false
  }

  return passesQuality(candidate, filters.quality)
}

export type CandidateSort = 'score' | 'quality' | 'size_desc' | 'size_asc'

export const SORT_LABELS: Readonly<Record<CandidateSort, string>> = {
  score: 'Best match',
  quality: 'Highest quality',
  size_desc: 'Largest first',
  size_asc: 'Smallest first',
}

/**
 * A folder's quality as a sortable tuple: lossless first, then the WORST file's bit depth,
 * sample rate and bitrate. Unknowns count as zero, so a folder that reported nothing sorts
 * below one that reported something modest - it earns no place it can't show.
 */
export function qualityRank(candidate: Candidate): number[] {
  const worst = (values: readonly number[] | undefined) => (values?.length ? Math.min(...values) : 0)
  return [
    allLossless(candidate) ? 1 : 0,
    worst(candidate.bit_depths),
    worst(candidate.sample_rates),
    worst(candidate.bitrates),
  ]
}

/**
 * The list in the chosen order. Always a copy; ties keep the server's order, which is the match
 * score - so "Highest quality" among equals still puts the better match first.
 *
 * (F4b) The peers LEFT OUT of a search for another copy (`left_out` - the copy you have came from them, or
 * theirs was refused before) stay last whatever the order, as the server sent them: a card that can't be
 * got is never above one that can, and never the top of the list a best match or a pick is read from.
 */
export function sortCandidates(candidates: readonly Candidate[], sort: CandidateSort): Candidate[] {
  const list = ordered(candidates, sort)
  return list.some((candidate) => candidate.left_out)
    ? [...list.filter((candidate) => !candidate.left_out), ...list.filter((candidate) => candidate.left_out)]
    : list
}

function ordered(candidates: readonly Candidate[], sort: CandidateSort): Candidate[] {
  const list = [...candidates]
  if (sort === 'score') return list
  if (sort === 'size_desc') return list.sort((a, b) => b.total_size - a.total_size)
  if (sort === 'size_asc') return list.sort((a, b) => a.total_size - b.total_size)
  return list.sort((a, b) => {
    const x = qualityRank(a)
    const y = qualityRank(b)
    for (let i = 0; i < x.length; i++) if (x[i] !== y[i]) return y[i]! - x[i]!
    return 0
  })
}

function trimRate(khz: number): string {
  return Number.isInteger(khz) ? String(khz) : khz.toFixed(1)
}

/**
 * Only an EDITED query overrides. The box shows the first of possibly several searches - an
 * artist who has renamed is searched under each name - so re-running what it already says as
 * an override would quietly drop every name but that one.
 */
export function queryOverride(typed: string, lastShown: string): string {
  const trimmed = typed.trim()
  return trimmed && trimmed !== lastShown ? trimmed : ''
}

export function scoreClass(percent: number): 'good' | 'mid' | 'bad' {
  return percent >= 75 ? 'good' : percent >= 40 ? 'mid' : 'bad'
}

/** A candidate's identity within one result - a peer's folder (a source, as the app says it). */
export function candidateKey(candidate: Candidate): string {
  return `${candidate.username}\n${candidate.directory}`
}

/**
 * Colour class for an edition tag - EDITION_TAG_COLORS as main.js had it for the main page's
 * releases grid, which retired with that page in 2.0.0-player.66. Display only.
 */
const EDITION_TAG_COLORS: Readonly<Record<string, string>> = {
  REMASTER: 'yellow',
  'SUPER DELUXE': 'red',
  DELUXE: 'main',
  'BOX SET': 'green',
  ANNIVERSARY: 'white',
  EXPANDED: 'white-secondary',
  LIMITED: 'main-secondary',
  'SPECIAL EDITION': 'white-tertiary',
}

/*
 * The app's source cards (2.0.0-player.15), as Sources.dc.html words them - one card a folder:
 * its score, the folder, "from <peer>" and Get, then labelled facts. James asked for the speed to
 * stop being buried, so it leads, large, with a bar, and says where its number comes from.
 */

/** A source card's speed bar is full at this - 3 MB/s, as the board has it - and capped there. */
export const SPEED_BAR_FULL = 3 * 1024 * 1024

export interface SpeedFact {
  /**
   * `measured`: what deadwax got from this peer before (peer_speed) - green, "what you got from
   * them". `advertised`: the peer's own average upload rate to everyone - never the download speed,
   * so labelled "their own average" (CLAUDE.md, "The peer's advertised speed is not your download
   * speed"). `unknown`: neither.
   */
  kind: 'measured' | 'advertised' | 'unknown'
  /** "2.1 MB/s", "~900 KB/s" (an average of several transfers), "Unknown" */
  text: string
  note: string
  /** how full the bar is, 0-100: the speed against SPEED_BAR_FULL */
  percent: number
}

/** The card's Speed: what deadwax measured from this peer where it has, else their own average. */
export function speedFact(candidate: Candidate): SpeedFact {
  const bar = (rate: number) => Math.min(100, Math.round((rate / SPEED_BAR_FULL) * 100))
  if (candidate.measured_speed) {
    //? one transfer is an anecdote, said as measured; more than one is an average, said with a ~
    const hedge = (candidate.measured_samples || 1) > 1 ? '~' : ''
    return { kind: 'measured', text: `${hedge}${formatSpeed(candidate.measured_speed)}`, note: 'what you got from them', percent: bar(candidate.measured_speed) }
  }
  if (candidate.upload_speed) {
    //? (2.0.6) "their usual speed" - it said "their own average"
    return { kind: 'advertised', text: formatSpeed(candidate.upload_speed), note: 'their usual speed', percent: bar(candidate.upload_speed) }
  }
  return { kind: 'unknown', text: 'Unknown', note: 'no speed reported yet', percent: 0 }
}

/**
 * The card's Starts: "now" with a free upload slot; "after 3 others" waiting in the peer's queue ahead of you; "soon"
 * with no free slot and nobody ahead (it starts when a slot frees). `waits` draws it amber. (2.0.6, UX batch 3: it
 * said "3 ahead" and "next".)
 */
export function startsFact(candidate: Candidate): { text: string; waits: boolean } {
  if (candidate.has_free_slot) return { text: 'now', waits: false }
  const ahead = candidate.queue_length
  return ahead > 0 ? { text: `after ${ahead} ${ahead === 1 ? 'other' : 'others'}`, waits: true } : { text: 'soon', waits: true }
}

/**
 * The card's Quality, short: "FLAC 16/44.1", "FLAC 24/96", "FLAC 16-24/44.1-96", "FLAC 24-bit",
 * "MP3 320k", "MP3 VBR 245k", "FLAC" when the client reported nothing more, "Unknown" with no
 * format at all. Only what was reported - nothing guessed.
 */
export function qualityText(candidate: Candidate): string {
  const formats = candidate.formats.filter(Boolean).map((format) => format.toUpperCase()).join(', ')
  if (!formats) return 'Unknown'
  const span = (values: readonly number[] | undefined, show: (n: number) => string) => {
    if (!values?.length) return ''
    const low = Math.min(...values)
    const high = Math.max(...values)
    return low === high ? show(low) : `${show(low)}-${show(high)}`
  }
  if (allLossless(candidate)) {
    const depth = span(candidate.bit_depths, String)
    const rate = span(candidate.sample_rates, (hz) => trimRate(hz / 1000))
    if (depth && rate) return `${formats} ${depth}/${rate}`
    if (depth) return `${formats} ${depth}-bit`
    if (rate) return `${formats} ${rate} kHz`
    return formats
  }
  const bitrate = span(candidate.bitrates, String)
  return bitrate ? `${formats} ${candidate.variable_bitrate ? 'VBR ' : ''}${bitrate}k` : formats
}

/**
 * The card's Tracks: "11 of 11" against a tracklist, "12 files" without one. Counted against the
 * release's AUDIO tracks (`audio_expected`) - the same tracks the missing line names from - so a
 * CD+DVD shared whole is "14 of 14", never "14 of 34" with nothing said missing; what it holds is
 * those less the missing ones. An answer without `audio_expected` counts as the old panel does.
 */
export function tracksText(candidate: Candidate): string {
  if (!candidate.expected_tracks) return `${candidate.audio_file_count} ${candidate.audio_file_count === 1 ? 'file' : 'files'}`
  const audio = candidate.audio_expected
  if (typeof audio !== 'number' || audio <= 0) return `${candidate.matched_tracks} of ${candidate.expected_tracks}`
  return `${Math.max(0, audio - (candidate.missing_count ?? candidate.missing_tracks?.length ?? 0))} of ${audio}`
}

/**
 * A source card's reasoning (2.0.0-player.41): the score's signals, each as a chip the way the main
 * page's candidates panel drew them - its word (SIGNAL_LABELS, capitalised as the desktop's Match details
 * chip names them: "Track names", "Track count", "Track lengths", "Edition", "Format", "Availability"), its
 * value as a percentage, its band (scoreClass: good from 75, mid from 40, bad under) and (2.0.6) what it
 * measures (SIGNAL_MEANINGS), drawn beside it. A signal that couldn't be judged (null - no tracklist to
 * match, no lengths reported) is left out, as the panel left it out; one the panel doesn't name keeps its
 * own name, after the six, with no meaning to draw.
 */
export interface SignalChip {
  signal: string
  label: string
  /** 0-100 */
  value: number
  band: 'good' | 'mid' | 'bad'
  /** what it measures, or '' for a signal deadwax doesn't name */
  meaning: string
}

export function signalChips(candidate: Pick<Candidate, 'signals'>): SignalChip[] {
  const signals = (candidate.signals ?? {}) as unknown as Readonly<Record<string, number | null | undefined>>
  const order = [...Object.keys(SIGNAL_LABELS), ...Object.keys(signals).filter((name) => !(name in SIGNAL_LABELS))]
  const chips: SignalChip[] = []
  for (const signal of order) {
    const raw = signals[signal]
    if (typeof raw !== 'number' || !Number.isFinite(raw)) continue
    const value = Math.round(raw * 100)
    const word = SIGNAL_LABELS[signal] ?? signal
    chips.push({ signal, label: word.charAt(0).toUpperCase() + word.slice(1), value, band: scoreClass(value), meaning: SIGNAL_MEANINGS[signal] ?? '' })
  }
  return chips
}

/**
 * The edition words found in a folder's name (the server's detected_edition_tags: "REMASTER",
 * "DELUXE" ...), each with its colour as the main page's panel gave it (EDITION_TAG_COLORS), in the
 * app's own few: the yellows amber, the reds red, the purples purple, green green, the whites plain.
 */
export type EditionTone = 'amber' | 'red' | 'purple' | 'green' | 'plain'

export function editionTags(candidate: Pick<Candidate, 'detected_edition_tags'>): { tag: string; tone: EditionTone }[] {
  const tone = (colour: string | undefined): EditionTone => {
    const family = (colour ?? '').split('-')[0]
    return family === 'yellow' ? 'amber' : family === 'red' ? 'red' : family === 'main' ? 'purple' : family === 'green' ? 'green' : 'plain'
  }
  return (candidate.detected_edition_tags ?? []).filter(Boolean).map((tag) => ({ tag, tone: tone(EDITION_TAG_COLORS[tag]) }))
}

/**
 * The card's amber line, or null: 'Missing “Threads”', 'Missing “Threads” and “Small”', 'Missing
 * “Silence”, “Hunter”, “Small” and 2 more' - up to three named, the rest counted. From what the
 * server worked out before it dropped the pairing (missing_tracks, missing_count); a video track
 * is never among them.
 */
export function missingLine(candidate: Candidate): string | null {
  const named = (candidate.missing_tracks ?? []).map((track) => `“${track.title || `track ${track.position ?? '?'}`}”`)
  const count = Math.max(candidate.missing_count ?? 0, named.length)
  if (!count) return null
  const shown = named.slice(0, 3)
  const more = count - shown.length
  if (!more) return `Missing ${listed(shown)}`
  return shown.length ? `Missing ${shown.join(', ')} and ${more} more` : `Missing ${count} ${count === 1 ? 'track' : 'tracks'}`
}

/**
 * What the sheet says while Soulseek is asked: 'Looking for “Third” by Portishead…' - and
 * 'by Kanye West or Ye…' where the album is shared under two names (the credit and the current
 * name, both searched - routes/download.py search_names). (2.0.6, UX batch 3: "Asking Soulseek for".)
 */
export function searchingLine(release: { artist: string; album_artist?: string | null; album: string }): string {
  const names: string[] = []
  for (const name of [release.artist, release.album_artist ?? '']) {
    const trimmed = name.trim()
    if (trimmed && trimmed !== 'N/A' && !names.some((known) => known.toLowerCase() === trimmed.toLowerCase())) names.push(trimmed)
  }
  return `Looking for “${release.album}”${names.length ? ` by ${names.join(' or ')}` : ''}…`
}

/** "“Portishead Third”", or "“Kanye West Donda” and “Ye Donda”" - every query a search ran. */
export function queriesText(result: Pick<FindCandidatesResponse, 'query' | 'queries'>): string {
  const queries = result.queries?.length ? result.queries : result.query ? [result.query] : []
  return listed(queries.map((query) => `“${query}”`))
}

/**
 * A search scored Lossless only that Soulseek answered and nothing came of (2.0.0-player.41, review):
 * matching.py leaves out every folder with no lossless file when the Format is Lossless only, so an
 * album shared only as MP3 comes back with no folders at all - and "Soulseek found nothing", with the
 * query to edit, would be false and point at the wrong thing (a re-search is scored the same way).
 * True when the search was sent Lossless only, nothing is left, and slskd had answers. Its
 * `response_count` counts peers' answers, not folders - one holding only scans counts too - so what is
 * said never claims how many lossy folders there were.
 */
export function nothingLossless(
  result: Pick<FindCandidatesResponse, 'candidates' | 'response_count'>,
  format: FormatPreference | null | undefined,
): boolean {
  return format === 'lossless_only' && !result.candidates.length && result.response_count > 0
}

/** What the sheet says then: 'Nothing lossless found for “Portishead Third”.' (2.0.6: "…on Soulseek for…") */
export function nothingLosslessLine(result: Pick<FindCandidatesResponse, 'query' | 'queries'>): string {
  return `Nothing lossless found for ${queriesText(result)}.`
}

/** ...and under it, why - and where the setting is. Never how many lossy copies there were: `response_count` counts
 *  answers, one holding no music among them. */
export const NOTHING_LOSSLESS_NOTE =
  'Some were found, but none with lossless files - your Format is Lossless only, which leaves the rest out. You can change it in Settings, under Getting albums.'

/** "41 sources", "1 source" - (2.0.6, UX batch 3) a source is what the sheet lists: one sharer's copy of the album
 *  (it said "folders on Soulseek"). */
export const sourcesCount = (count: number) => `${count} ${count === 1 ? 'source' : 'sources'}`

/** What the sheet says when sources were found and none passes the chips: "41 sources found - none match your filters." */
export const noneMatchLine = (count: number) => `${sourcesCount(count)} found - none ${count === 1 ? 'matches' : 'match'} your filters.`

/** ...and when nothing at all was: 'Nothing found for “Portishead Third”.' */
export const nothingFoundLine = (result: Pick<FindCandidatesResponse, 'query' | 'queries'>) => `Nothing found for ${queriesText(result)}.`

/** The line under the cards: 'Searched for “Portishead Third” · 41 sources, 4 match your filters'. */
export function searchedLine(result: Pick<FindCandidatesResponse, 'query' | 'queries' | 'candidates'>, shown: number): string {
  const total = result.candidates.length
  const matching = shown === total ? (total === 1 ? 'it matches your filters' : 'all match your filters') : `${shown} ${shown === 1 ? 'matches' : 'match'} your filters`
  return `Searched for ${queriesText(result)} · ${sourcesCount(total)}, ${matching}`
}

/**
 * Whether "Pick the best source for me" must leave the choice to you whatever scores well: the
 * pressing is already in your library (whole or in part) or already downloading (whole or in part).
 * A part held or a part downloading still searches, and a pick there would fetch a second copy you
 * should decide on. Another pressing held is only a note, and doesn't stop it. Read off the answer
 * itself - the server's word at the moment it searched - and never left to an empty list.
 *
 * And, given the release the search was for: one with NO TRACKLIST (the album as a whole, when
 * MusicBrainz couldn't list its pressings) is judged by edition, format and peer alone - nearly any
 * lossless folder from a fast peer scores in the 90s however few tracks it holds - so 75 means
 * nothing there; and one with no release id can't be checked as held or downloading at all (review).
 */
export function autoPickBlocked(
  result: FindCandidatesResponse | null | undefined,
  release?: { release_mbid?: string | null; tracks?: readonly unknown[] } | null,
): string | null {
  if (!result) return null
  //? (2.0.6, UX batch 3) each a sentence's start, getSettings.ts notPickedLine ending it "- choose a source yourself."
  if (result.downloading) return "It's already downloading"
  if (result.held?.complete) return "It's already in your library"
  if (result.downloading_part) return 'Part of it is already downloading'
  if (result.held) return 'You already have part of it'
  //? no tracklist: nothing to match the sources against, so no score can be trusted
  if (release && !release.tracks?.length) return 'This pressing has no tracklist to check the sources against'
  //? no release id: whether you have it already can't be told
  if (release && !release.release_mbid) return "It can't be told whether you already have this pressing"
  return null
}

/**
 * What the Sources sheet says to VoiceOver, in its one live region that is always there (iOS reads
 * only a region already in the page): what is on screen in the sheet, in one line - asking, slskd's
 * refusal, the store's box, nothing found, none passing, or how many sources, and why none was
 * picked. Every outcome is said, so someone waiting on Cancel hears the search finish or fail.
 */
export function sourcesAnnouncement(state: {
  pending: boolean
  release: { artist: string; album_artist?: string | null; album: string } | null
  error: string | null
  status: { title: string } | null
  result: Pick<FindCandidatesResponse, 'query' | 'queries' | 'candidates' | 'response_count'> | null
  shown: number
  notPicked: string | null
  /** the Format the search was scored by (2.0.0-player.41): Lossless only can leave nothing of an answer */
  format?: FormatPreference | null
}): string {
  if (state.pending && state.release) return searchingLine(state.release)
  if (state.error) return state.error
  if (state.status) return state.status.title
  if (!state.result) return ''
  const total = state.result.candidates.length
  const line = !total
    ? nothingLossless(state.result, state.format)
      ? `${nothingLosslessLine(state.result)} ${NOTHING_LOSSLESS_NOTE}`
      : nothingFoundLine(state.result)
    : !state.shown
      ? noneMatchLine(total)
      : `${sourcesCount(state.shown)}.`
  return state.notPicked ? `${line} ${state.notPicked}` : line
}

/** The "good" band of the score colours - below it, auto-grab leaves the choice to you. */
export const AUTO_GRAB_MIN_SCORE = 75

/**
 * What auto-grab would queue from a result (v0.9.16): the top of the list as the filters and
 * sort show it, and only when that scores AUTO_GRAB_MIN_SCORE or better - a weak best match is
 * exactly when you want to choose. Returns the pick and the shown list (its runners-up), or null.
 */
export function autoGrabPick(
  candidates: readonly Candidate[], filters: CandidateFilters, sort: CandidateSort,
): { pick: Candidate; list: Candidate[] } | null {
  const list = sortCandidates(candidates.filter((c) => passesFilters(c, filters)), sort)
  const pick = list[0]
  return pick && Math.round(pick.score * 100) >= AUTO_GRAB_MIN_SCORE ? { pick, list } : null
}

/*
 * What Find says about the library and the downloads before - or instead of - searching (step 2
 * of the multi-user plan; src/store_index.py). A pressing already held complete, or already
 * downloading whole, isn't searched for: its status replaces the results. Part of it held, a
 * download of part of it running, or another pressing of the album held, is a note above them.
 * Every line is built here, so ui/test/candidates.sim.cjs holds what the panel says.
 */

/** "FLAC", "FLAC, MP3" - formats as the panel names them. */
export function formatNames(formats: readonly string[] | undefined): string {
  return (formats ?? []).filter(Boolean).map((f) => f.toUpperCase()).join(', ')
}

/** "a", "a and b", "a, b and c". */
function listed(items: readonly string[]): string {
  if (items.length < 2) return items[0] ?? ''
  return `${items.slice(0, -1).join(', ')} and ${items[items.length - 1]}`
}

/** "10 of 10 tracks", or "9 tracks" when no tracklist was sent to count against. */
export function heldTrackText(held: HeldPressing): string {
  const plural = (n: number) => (n === 1 ? 'track' : 'tracks')
  return held.expected_tracks
    ? `${held.track_count} of ${held.expected_tracks} ${plural(held.expected_tracks)}`
    : `${held.track_count} ${plural(held.track_count)}`
}

/**
 * Past downloading, on its way into the library. There is nothing left to cancel for another
 * peer then, and the server counts `complete` only in the seconds before the poller starts
 * filing it (store.COMPLETE_IN_FLIGHT_SECONDS).
 */
export function beingFiled(download: DownloadInFlight): boolean {
  return download.status === 'organizing' || download.status === 'complete'
}

/** How far a download in flight has got, in a few words. */
export function downloadProgressText(download: DownloadInFlight): string {
  if (beingFiled(download)) return 'being added to your library now'
  switch (download.status) {
    case 'queued':
      return 'queued'
    case 'downloading':
      return download.done_files === undefined ? 'downloading' : `${download.done_files} of ${download.files} files`
    case 'failed':
      //? only ever in flight while it moves to its next peer by itself (2.0.0-player.49)
      return "didn't work - trying another source"
    default:
      return download.status
  }
}

/** A status that stands in for the results: a heading, and lines under it. */
export interface StoreStatus {
  kind: 'held' | 'downloading'
  title: string
  lines: string[]
  /** a download somebody else asked for, which Join joins (lib/perPerson.ts storeStatusFor, 2.0.0-player.49) */
  joinJobId?: number
  /** a pressing the store holds that isn't in your library: Add to my library is offered (2.0.0-player.51) */
  add?: boolean
}

/**
 * The status in place of the results, when there is one - downloading first, since a job in
 * flight is what the server checks first too - or null for an ordinary result. `cancelIn` is where
 * a download is cancelled: the app's Requests tab (the main page's Downloads panel, until it retired).
 */
/** The store line's title for a pressing held whole (and, logins on, in your library). */
export const HELD_TITLE = 'Already in your library'

export function storeStatus(
  result: Pick<FindCandidatesResponse, 'held' | 'downloading'> | null | undefined,
  cancelIn: 'Downloads' | 'Requests' = 'Downloads',
): StoreStatus | null {
  const downloading = result?.downloading
  if (downloading) {
    const line = `From ${downloading.username} · ${downloadProgressText(downloading)}`
    //? being filed: the files are all in, so there's no other peer to cancel it for
    return beingFiled(downloading)
      ? { kind: 'downloading', title: 'Already downloaded', lines: [line] }
      : {
          kind: 'downloading',
          title: 'Already downloading',
          lines: [line, `To get it from another source, cancel it in ${cancelIn} first.`],
        }
  }
  const held = result?.held
  if (held?.complete) {
    return {
      kind: 'held',
      title: HELD_TITLE,
      lines: [
        //? every folder, for a set stored one folder per disc
        ...(held.paths?.length ? held.paths : [held.path]),
        [heldTrackText(held), formatNames(held.formats)].filter(Boolean).join(' · '),
      ],
    }
  }
  return null
}

/**
 * What a download would do with a part held - said only as far as it is true. Filing fills in
 * just the one folder it files into (`filed_to`), skipping the tracks already there; a part held
 * anywhere else - Picard's `Artist/Album`, an older template - gets a separate copy beside it.
 * Never "fills in the missing ones": a download brings only what the folder picked holds, which
 * may be missing the very tracks you are.
 */
function whatADownloadDoes(held: HeldPressing): string {
  const folders = held.paths?.length ? held.paths : [held.path]
  const those = folders.length > 1 ? 'those folders' : 'that folder'
  if (held.fills_gaps && held.filed_to) {
    return folders.length > 1
      ? `Getting it adds only the tracks ${held.filed_to} doesn't have yet.`
      : "Getting it adds only the tracks that folder doesn't have yet."
  }
  return held.filed_to
    ? `Getting it would add a separate copy, in ${held.filed_to}, rather than fill in ${those}.`
    : `Getting it may add a separate copy rather than fill in ${those}.`
}

/**
 * The notes above the results: a download of part of this pressing already running, part of it
 * held, and each other pressing held.
 */
export function storeNotes(
  result: Pick<FindCandidatesResponse, 'held' | 'downloading_part' | 'other_pressings'> | null | undefined,
): string[] {
  const notes: string[] = []
  const part = result?.downloading_part
  if (part) {
    //? a lone disc folder, say - it stops nothing, since it will never bring the rest
    const files = `${part.files} ${part.files === 1 ? 'file' : 'files'}`
    notes.push(
      `A download of part of this pressing is already running: ${files} from ${part.username} · `
      + `${downloadProgressText(part)}.`,
    )
  }
  const held = result?.held
  if (held && !held.complete) {
    //? (2.0.0-player.51, logins on) a part the store holds that isn't in your library is the store's
    const who = held.yours === false ? 'The collection has' : 'You have'
    notes.push(
      `${who} ${held.track_count} of ${held.expected_tracks} tracks of this pressing, in `
      + `${listed(held.paths?.length ? held.paths : [held.path])}. ${whatADownloadDoes(held)}`,
    )
  }
  for (const pressing of result?.other_pressings ?? []) {
    const parts = [pressing.edition || pressing.year, formatNames(pressing.formats), pressing.path].filter(Boolean)
    //? (2.0.0-player.52, logins on) one the store holds that isn't in your library is the store's
    const who = pressing.yours === false ? 'The collection also has' : 'You also have'
    notes.push(`${who} another pressing: ${parts.join(' · ')}`)
  }
  return notes
}
