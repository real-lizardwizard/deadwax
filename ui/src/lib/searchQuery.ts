/**
 * The app's one search box as a MusicBrainz query (2.0.0-player.13). Pure, pinned by
 * ui/test/searchQuery.sim.cjs.
 *
 * James: "One search box: library first, then MusicBrainz". The main page had two boxes, artist
 * and title, and built a fielded query from them (main.js handleSearch); the app has one, so it
 * has to tell the two apart itself. It does that with what the library already knows - the names
 * of the artists you have - and nothing cleverer:
 *
 *  - The box STARTS or ENDS with an artist you have: the rest is the album's title, and the query
 *    is `releasegroup:"rest" AND (artist:"A" OR artistname:"A")` - the metadata editor's fielded
 *    query (fieldedAlbumQuery in lib/release.ts), which finds the album whether it was credited to
 *    the artist's name then or now. "portishead third" is Third by Portishead; so is "third
 *    portishead". The longest name that fits wins ("Pink Floyd" over a "Pink" you also have).
 *  - The box IS an artist you have: `artist:"A"`.
 *  - Anything else goes as free text, as the main page sent a title typed alone.
 *  - `va` (and "various artists") is Various Artists, as the main page's artist box read it.
 *
 * A dash, colon or slash between the artist and the title ("portishead - third") is dropped.
 *
 * THE QUERY IS PARENTHESISED BEFORE A TYPE FILTER IS ANDED ON - CLAUDE.md's search type filter
 * decision. Free text is bare words, and without the brackets `AND` binds to the last word alone,
 * quietly turning "dark side of the moon" into something nobody typed. The app draws no filter yet,
 * so it sends none; the rule is here, and pinned, for the screen that adds one.
 *
 * PACING (the plan's 2.4): the library half asks Navidrome LIBRARY_SETTLE_MS after typing stops;
 * MusicBrainz, which allows about one request a second and spends the whole budget on any search
 * sent, is asked on Enter, or MUSICBRAINZ_SETTLE_MS after typing stops with at least
 * MUSICBRAINZ_MIN_CHARS characters. A box cut back below that, to something not already asked,
 * drops what MusicBrainz found for the longer text (musicBrainzOnTyping): nothing would ever
 * replace it, and "U2" over Portishead's albums reads as MusicBrainz's answer to "U2" (review).
 *
 * The box holds at most SEARCH_MAX_CHARS - the bound deadwax's /navidrome/search declares, so a
 * paste can't become a 422 that reads as a URL with a Try again that can never work (review).
 *
 * SONGS (2.0.0-player.53): the song search reads the box the same way (songSearchQuery) - a title beside an
 * artist you have is `recording:"title" AND (artist:"A" OR artistname:"A")`, falling back (songSearchAgain) to
 * every way the words split into a title and an artist (songSplitQuery); anything else (2.1.78) those splits
 * first and the words typed after them, in one question; and an artist alone asks no songs at all.
 *
 * ONE ARTIST'S SONGS (2.1.80, the artist page's own box): artistSongQuery - the artist by their MusicBrainz id, so
 * nothing is guessed out of the words and nobody else's song of the same name can answer.
 */

import { fieldedAlbumQuery } from './release'
import { foldName } from './owned'

export const LIBRARY_SETTLE_MS = 200
export const MUSICBRAINZ_SETTLE_MS = 700
export const MUSICBRAINZ_MIN_CHARS = 3
/** The most the box holds: `q`'s bound on deadwax's /navidrome/search (src/routes/navidrome.py). */
export const SEARCH_MAX_CHARS = 200

export const VARIOUS_ARTISTS = 'Various Artists'

/** How the box was read, and what is sent for it. */
export interface SearchPlan {
  /** MusicBrainz's `query` */
  query: string
  kind: 'album-by-artist' | 'artist' | 'free'
  /** the artist it was read as, in the library's spelling; null for free text */
  artist: string | null
  /** the album title it was read as; null unless `album-by-artist` */
  title: string | null
}

/** A term in double quotes, its backslashes and quotes escaped - the editor's quoting. */
export function quoteTerm(text: string): string {
  return `"${text.replace(/\\/g, '\\\\').replace(/"/g, '\\"')}"`
}

/** Secondary types "studio only" leaves out, BY NAME - the main page's list (main.js, as it was). */
export const NOISY_SECONDARY_TYPES = ['Live', 'Compilation', 'Interview', 'Demo', 'Remix', 'DJ-mix'] as const

/**
 * The type clauses to AND onto a search, or '' for none - main.js's buildTypeFilter: primary types
 * OR'd together in their own brackets, then each noisy secondary type excluded by name.
 */
export function typeFilter({ primary = [], studioOnly = false }: { primary?: readonly string[]; studioOnly?: boolean }): string {
  const clauses: string[] = []
  if (primary.length) {
    const types = primary.map((type) => `primarytype:${quoteTerm(type)}`)
    clauses.push(types.length > 1 ? `(${types.join(' OR ')})` : types[0]!)
  }
  if (studioOnly) for (const type of NOISY_SECONDARY_TYPES) clauses.push(`-secondarytype:${quoteTerm(type)}`)
  return clauses.join(' AND ')
}

/** A query with a type filter ANDed on - the query always in brackets first. */
export function withTypeFilter(query: string, filter: string): string {
  return filter ? `(${query}) AND ${filter}` : query
}

//? a word that only separates an artist from a title
const SEPARATOR = /^[-–—:/|·•]+$/

/** The artists the box may name, by folded name: the library's own, and Various Artists. */
export function artistNames(artists: readonly (string | null | undefined)[]): Map<string, string> {
  const names = new Map<string, string>()
  for (const artist of artists) {
    const name = (artist ?? '').trim()
    const key = foldName(name)
    if (key && !names.has(key)) names.set(key, name)
  }
  for (const alias of ['va', 'various artists']) if (!names.has(alias)) names.set(alias, VARIOUS_ARTISTS)
  return names
}

const strip = (words: string[]): string[] => {
  let start = 0
  let end = words.length
  while (start < end && SEPARATOR.test(words[start]!)) start++
  while (end > start && SEPARATOR.test(words[end - 1]!)) end--
  return words.slice(start, end)
}

/**
 * The box as MusicBrainz should be asked - null when it holds nothing. `artists` are the library's
 * artist names (what /library/owned and Navidrome have); `filter` a typeFilter() clause, or ''.
 */
export function searchQuery(
  text: string,
  artists: readonly (string | null | undefined)[] | ReadonlyMap<string, string>,
  filter = '',
): SearchPlan | null {
  const words = text.trim().split(/\s+/).filter(Boolean)
  if (!words.length) return null
  const names = artists instanceof Map ? artists : artistNames(artists as readonly (string | null | undefined)[])
  const named = (part: readonly string[]) => names.get(foldName(part.join(' '))) ?? null

  const plan = (query: string, kind: SearchPlan['kind'], artist: string | null, title: string | null): SearchPlan =>
    ({ query: withTypeFilter(query, filter), kind, artist, title })

  const whole = named(words)
  if (whole) return plan(`artist:${quoteTerm(whole)}`, 'artist', whole, null)

  //? the longest name first, at either end; at one length, the start before the end
  for (let length = words.length - 1; length >= 1; length--) {
    const leading = named(words.slice(0, length))
    const leadingRest = strip(words.slice(length))
    if (leading && leadingRest.length) {
      const title = leadingRest.join(' ')
      return plan(fieldedAlbumQuery(title, leading), 'album-by-artist', leading, title)
    }
    const trailing = named(words.slice(words.length - length))
    const trailingRest = strip(words.slice(0, words.length - length))
    if (trailing && trailingRest.length) {
      const title = trailingRest.join(' ')
      return plan(fieldedAlbumQuery(title, trailing), 'album-by-artist', trailing, title)
    }
  }

  return plan(words.join(' '), 'free', null, null)
}

/**
 * A song by its title and artist (2.0.0-player.53): fieldedAlbumQuery's shape for a recording -
 * `recording:"title" AND (artist:"A" OR artistname:"A")`, the artist as credited then or as called now (a
 * recording's `artist` is its credit, `artistname` any of its artists' names), so a renamed artist's songs
 * are found as their albums are.
 */
export function fieldedSongQuery(title: string, artist: string): string {
  return `recording:${quoteTerm(title)} AND (artist:${quoteTerm(artist)} OR artistname:${quoteTerm(artist)})`
}

/** The longest song query sent - the route's own bound (SONG_SEARCH_QUERY_MAX in src/routes/search_musicbrainz.py,
 *  held equal by tests/test_musicbrainz_routes.py). A box whose splits would pass it is asked as before 2.1.78. The
 *  longest MusicBrainz was seen to answer is 2,922 characters (eleven words, 8 Dec); nothing longer than this is sent. */
export const SONG_QUERY_MAX = 3000

/** How far a title-and-artist split outranks the words loose in songSearchQuery's one question (2.1.78): enough that
 *  every song a split found is listed before any the loose words alone found (seen against MusicBrainz, 8 Dec). */
export const SONG_SPLIT_BOOST = 8

/** The words of the box, as typed, spaces closed up. */
function wordsOf(text: string): string[] {
  return text.trim().split(/\s+/).filter(Boolean)
}

/**
 * Every way the words split into a song's title and its artist (2.1.78), as one query: the words as one title, OR,
 * for each cut between two words, the front as the title by the back and the back as the title by the front -
 * `recording:"lights and music cut copy" OR (recording:"lights" AND (artist:"and music cut copy" OR …)) OR … OR
 * (recording:"lights and music" AND (artist:"cut copy" OR artistname:"cut copy")) OR …`, each split fieldedSongQuery's.
 * For an artist the library doesn't hold, whom the reading can't tell from a title's words: MusicBrainz's recording
 * search matches loose words against TITLES alone, so "lights and music cut copy" loose listed strangers' songs called
 * "Cut Copy…" over Cut Copy's own, and "go time digitalism" none of Digitalism's at all (James, 7 Dec). Null for
 * fewer than two words (nothing to split), and for a query past SONG_QUERY_MAX.
 */
export function songSplitQuery(text: string): string | null {
  const words = wordsOf(text)
  if (words.length < 2) return null
  const clauses = [`recording:${quoteTerm(words.join(' '))}`]
  for (let cut = 1; cut < words.length; cut++) {
    const front = words.slice(0, cut).join(' ')
    const back = words.slice(cut).join(' ')
    clauses.push(`(${fieldedSongQuery(front, back)})`, `(${fieldedSongQuery(back, front)})`)
  }
  const query = clauses.join(' OR ')
  return query.length <= SONG_QUERY_MAX ? query : null
}

/**
 * What the song search (2.0.0-player.53) asks for the box, read as the album half reads it (`plan`): a title
 * beside an artist you have is that song by them (fieldedSongQuery); an artist's name ALONE asks nothing - every
 * recording they ever made, in MusicBrainz's relevance order (live tapes and all), is no answer to it, and
 * their albums are the half below. Anything else (2.1.78): the splits (songSplitQuery), lifted SONG_SPLIT_BOOST over
 * the words loose, each word a quoted term - `(splits)^8 OR ("lights" "and" "music" "cut" "copy")` - ONE question,
 * so a title beside an artist you don't have lists that song first, and words that are no such pair (a title
 * half-remembered) still find what they found before, after it. One word, or words whose splits pass
 * SONG_QUERY_MAX: the words typed, as before - no type filter, which is about albums. Null for nothing to ask.
 */
export function songSearchQuery(text: string, plan: SearchPlan | null): string | null {
  if (!plan || plan.kind === 'artist') return null
  if (plan.kind === 'album-by-artist' && plan.title && plan.artist) return fieldedSongQuery(plan.title, plan.artist)
  const words = wordsOf(text)
  if (!words.length) return null
  const splits = songSplitQuery(text)
  const both = splits ? `(${splits})^${SONG_SPLIT_BOOST} OR (${words.map(quoteTerm).join(' ')})` : null
  return both && both.length <= SONG_QUERY_MAX ? both : words.join(' ')
}

/**
 * What the song search asks again when its first question found no recording (2.1.78; songTitleQuery alone until
 * then): for a title beside an artist you have, every split of the words typed (songSplitQuery) - its first clause the
 * words as ONE title, songTitleQuery's own, so a title that starts with the name of an artist you have still finds
 * that title, and now a song by an artist you don't have whose words began or ended with one you do ("go time
 * digitalism" beside an artist called Go). Never the words loose (the review's rule, songTitleQuery's note). Past
 * SONG_QUERY_MAX, the one title. Free text is not asked twice: its one question holds the loose words already.
 */
export function songSearchAgain(text: string, plan: SearchPlan | null): string | null {
  if (!plan || plan.kind !== 'album-by-artist') return null
  return songSplitQuery(text) ?? songTitleQuery(text)
}

/**
 * The words typed as ONE title (2.0.0-player.53, review; since 2.1.78 the first clause of songSplitQuery, and
 * songSearchAgain's own answer only past SONG_QUERY_MAX) - `recording:"the words"` - so a title that starts with the name of an
 * artist you have (read as that artist) still finds that title. Not the words loose, as the album half
 * falls back: a recording search matches loose words against song titles alone, so an album's words beside its
 * artist ("the slow rush tame impala") brought strangers' songs titled "Tame Impala" above the album. Null
 * for nothing to ask.
 */
export function songTitleQuery(text: string): string | null {
  const words = text.trim().split(/\s+/).filter(Boolean).join(' ')
  return words ? `recording:${quoteTerm(words)}` : null
}

//? a MusicBrainz id as MusicBrainz writes one
const MBID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
//? a word that is letters and digits alone: the only kind a half-typed word's `*` is put on
const PLAIN_WORD = /^[\p{L}\p{N}]+$/u

/**
 * One artist's songs going by words of their titles (2.1.80, the artist page's search; James: "a search on the artist
 * page so it will only return results from that artist"): `arid:<their id> AND recording:(<the words>)` - the artist
 * by id, so there is nothing to read out of the words and a stranger's song of the same name can't come back.
 *
 * THE WORDS are each a quoted term, as songSearchQuery sends its loose words (quoteTerm: a quote or a backslash typed
 * is escaped, and a capital AND, OR or NOT is a word of the title, never an operator): `recording:("lights" "and"
 * "music")`. MusicBrainz reads terms in a group as any-of and ranks a title holding them all first (asked 9 Dec 2026:
 * Portishead's `("glory" "box")` answered 78 recordings against 72 for `("glory")`, every one of the first page "Glory
 * Box").
 *
 * THE LAST WORD takes a `*` while it is still being typed - `recording:("sour" tim*)` - so the song is found before
 * its title is finished: not when the box ENDS IN A SPACE (the word is done), and not on Enter (`entered`). A term
 * with a `*` can't be quoted, and MusicBrainz matches it as it stands against an index whose words are folded
 * (`hoppip*` answered Sigur Rós's "Hoppípolla", 9 Dec 2026), so it is sent folded too (prefixTerm) - and only a word
 * of letters and digits alone; any other last word (one with an apostrophe, a dash, a bracket) is quoted like the
 * rest, and found once it is whole.
 *
 * Null for no id MusicBrainz would know, or no words. The box holds SEARCH_MAX_CHARS at most, so the longest question
 * this makes is far inside SONG_QUERY_MAX.
 */
export function artistSongQuery(mbid: string | null | undefined, text: string, entered = false): string | null {
  const id = (mbid ?? '').trim().toLowerCase()
  const words = wordsOf(text)
  if (!MBID.test(id) || !words.length) return null
  const typing = !entered && !/\s$/.test(text)
  const terms = words.map((word, at) => (typing && at === words.length - 1 ? prefixTerm(word) : null) ?? quoteTerm(word))
  return `arid:${id} AND recording:(${terms.join(' ')})`
}

/**
 * A half-typed word as a term with a `*` - null for one that can't carry it (anything but letters and digits). Lower
 * case always (a wildcard term is matched as it stands); a word in the Latin alphabet with its accents off ("Bjö" is
 * `bjo*`), any other script as typed - taking the marks off Japanese or Korean would change the letters themselves.
 */
function prefixTerm(word: string): string | null {
  const lower = word.toLowerCase()
  const plain = lower.normalize('NFKD').replace(/\p{M}/gu, '')
  if (/^[a-z0-9]+$/.test(plain)) return `${plain}*`
  return PLAIN_WORD.test(lower) ? `${lower}*` : null
}

/** Whether the box has waited long enough, and holds enough, to ask MusicBrainz without an Enter. */
export function asksMusicBrainzBySettling(text: string): boolean {
  return text.trim().length >= MUSICBRAINZ_MIN_CHARS
}

/**
 * What the MusicBrainz half does as the box changes, given what it last asked (`asked`, null for
 * nothing):
 *  - 'clear': the box is empty - both halves called off and cleared (Search does the library's);
 *  - 'settle': long enough to ask by itself - asked MUSICBRAINZ_SETTLE_MS after typing stops;
 *  - 'drop': too short to ask by itself, and not what was asked - the longer text's answer, or its
 *    search still out, is dropped and the half goes back to saying how to ask;
 *  - 'keep': the box says exactly what was asked (Search pressed on it) - its answer stands.
 */
export function musicBrainzOnTyping(text: string, asked: string | null): 'clear' | 'settle' | 'drop' | 'keep' {
  const query = text.trim()
  if (!query) return 'clear'
  if (query === asked) return 'keep'
  return asksMusicBrainzBySettling(query) ? 'settle' : 'drop'
}
