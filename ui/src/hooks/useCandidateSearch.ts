import { useMemo, useRef, useState } from 'preact/hooks'

import * as api from '../api/download'
import type { Candidate, DownloadRelease, FindCandidatesResponse, FormatPreference } from '../api/types'
import { autoGrabPick, autoPickBlocked, candidateKey, queryOverride, type CandidateFilters, type CandidateSort } from '../lib/candidates'
import { requestDownload } from '../lib/downloadRequests'
import { notPickedLine } from '../lib/getSettings'
import { isAbort, latestOnly } from '../lib/latest'
import { candidateQuality, cardFacts } from '../lib/perPerson'
import { DOWN, errorWords, said } from '../lib/errorWords'
import { accessNow, seesDetail } from '../app/access'

/**
 * One Soulseek search for a release, and a download from it - the app's Sources sheet's
 * (2.0.0-player.15). The main page's candidates panel did the same orchestration, left exactly as it
 * was while both pages lived; it went when the main page retired (2.0.0-player.66). Every rule this
 * relies on is in the tested lib/candidates.ts and lib/latest.ts:
 *
 *  - ONE search value, which only the newest search becomes (latestOnly, v0.9.2): a slow answer for
 *    the album you left never draws under the album you went to, and the search it superseded is
 *    called off (which stops it in slskd too).
 *  - Each candidate downloads as the release IT was searched for - the search's own, never
 *    "whatever the sheet is showing now".
 *  - Only an EDITED query overrides a Re-search (queryOverride): the box shows the first of the
 *    names searched, and re-running it as typed would quietly drop the rest.
 *  - "Pick the best source for me" acts only on a FRESH Get - never a Re-search you are steering by
 *    hand - and never for a pressing held or on its way (autoPickBlocked, read off the answer
 *    itself), nor for a release with no tracklist or no release id - the album as a whole, when
 *    MusicBrainz couldn't list its pressings - where the score is edition, format and peer alone and
 *    75 means nothing (review); it takes the top of the list through the filters by best match, only
 *    at AUTO_GRAB_MIN_SCORE or better (autoGrabPick), and when nothing qualifies it says why
 *    (`notPicked`) and leaves the sources showing.
 *  - A download sends up to ten runners-up, as they are SHOWN (filters and sort), for "next peer".
 *  - The main panel clears its format chips per search; the sheet has none - its chips are a
 *    quality floor's, which hold across searches as a choice of yours.
 *  - THE FORMAT a search is scored by (`formatPreference`, 2.0.0-player.41) is read per search - You >
 *    Getting albums' Format, kept for you on deadwax (it was the main page's own setting in this
 *    browser's storage, which a home-screen app never had). A value in hand is sent at once; while a
 *    read is out (the sheet's own, asked before each search it starts) or until deadwax has said what
 *    it is, the search - already showing as asking - waits for its word (useGetSettings.ts
 *    formatPreferenceNow). The search keeps the Format it was sent with (`format`).
 *
 * FIND ANOTHER COPY (F4b, lib/replaceCopy.ts): while `replaces` names an album folder already in the library
 * (read as each search begins, like the Format), the search sends it with the Find, so the server searches
 * although the pressing is held, answers FLAC folders only and says who is left out. Such a search NEVER picks for you, whatever the settings say: its Get deletes
 * songs in the end, and is confirmed by hand (app/ReplaceConfirm.tsx). Its download carries the folder as the
 * server's own answer spelled it (`result.replaces.path`) - and with no such answer (a server from before F4a)
 * it asks for nothing: sent without it, the same Get would be an ordinary download of an album you have.
 *
 * `picking` is read when an answer lands, not when the search began: the settings and the chips as
 * they are THEN, as the main panel reads its filters. `onPicked` is told when a pick has been asked
 * for, so the sheet can hand over to Requests as a tapped Get does.
 */

export interface CandidateSearch {
  /** what this search is for - and what a download from it files as */
  release: DownloadRelease
  pending: boolean
  result: FindCandidatesResponse | null
  /** what went wrong - (2.0.4) in a listener's words (lib/errorWords.ts): "Downloads aren't working right now." for
   *  slskd down or refusing, never its traceback; deadwax's own words where they're fit ("Could not build a search
   *  query") */
  error: string | null
  /** (2.0.4) ...and the server's own words (slskd logged out: its 409's), for whoever runs deadwax - null for anyone else */
  detail?: string | null
  /**
   * the Format it was scored by (2.0.0-player.41) - null until deadwax's word on it is in. Lossless only
   * can leave nothing of an answer Soulseek did give, and the sheet says so (lib/candidates.ts
   * nothingLossless) rather than that nothing was found.
   */
  format: FormatPreference | null
  /** (F4b) the album folder this search looks for ANOTHER copy of, relative to the library - null for an ordinary Get */
  replaces: string | null
}

export interface PickRule {
  /** "When I tap Get" is "Pick the best source for me" */
  pick: boolean
  filters: CandidateFilters
  sort: CandidateSort
}

export interface CandidateSearchState {
  search: CandidateSearch | null
  /** the query box (the no-sources state's): what it says now, and what the search said */
  query: string
  setQuery: (text: string) => void
  /** why a pick wasn't made, when one was wanted */
  notPicked: string | null
  /**
   * A fresh Get: search for `release`, and pick if the settings say so. `fresh` false (2.0.0-player.19)
   * is the desktop's Sources panel following the page to another pressing: a search for that one,
   * never a pick - you are choosing, as with a Re-search.
   */
  start: (release: DownloadRelease, fresh?: boolean) => void
  /** search the same release again - with the box's query only when it was edited */
  requery: () => void
  /** let the search go: the sheet closed (which stops it in slskd too) */
  stop: () => void
  /**
   * Download `candidate` as the search's release, with the list as SHOWN for runners-up. Called
   * in the tap; the pending row in Requests is up from this call. False when this search has
   * already asked for one (a second tap before the sheet closed).
   *
   * `named` (F4b; review, L1): in a search for another copy, the folder the confirmation named - passed by its
   * "Get and replace" alone. Without it, or for any folder but the one the search was for, nothing is asked:
   * the question can't be skipped by handing a card the wrong handler. An ordinary search never reads it.
   */
  download: (candidate: Candidate, shown: readonly Candidate[], named?: string) => boolean
}

export function useCandidateSearch({ picking, onPicked, formatPreference, replaces: replacesOf }: {
  picking: () => PickRule
  onPicked: () => void
  /** the Format to score by, read as each search begins: a value, or a promise of one (never rejected) */
  formatPreference: () => FormatPreference | Promise<FormatPreference>
  /** (F4b) the album folder the search looks for ANOTHER copy of, read as each search begins - null, or absent, for an ordinary Get */
  replaces?: (() => string | null) | undefined
}): CandidateSearchState {
  const [search, setSearch] = useState<CandidateSearch | null>(null)
  const [query, setQuery] = useState('')
  const [shownQuery, setShownQuery] = useState('')
  const [notPicked, setNotPicked] = useState<string | null>(null)
  const requests = useMemo(latestOnly, [])
  //? the search that has asked for a download: one download per search, however fast the taps
  const askedFor = useRef<DownloadRelease | null>(null)
  //? read when an answer lands - this render's, never the one that began the search
  const pickingNow = useRef(picking)
  pickingNow.current = picking
  const pickedNow = useRef(onPicked)
  pickedNow.current = onPicked
  const formatNow = useRef(formatPreference)
  formatNow.current = formatPreference
  const replacesNow = useRef(replacesOf)
  replacesNow.current = replacesOf

  function ask(release: DownloadRelease, candidate: Candidate, shown: readonly Candidate[], replaces: string | null = null): boolean {
    if (askedFor.current === release) return false
    askedFor.current = release
    const key = candidateKey(candidate)
    //? in the tap, nothing awaited before it: the downloads hook lays the pending row down here
    requestDownload({
      username: candidate.username,
      files: candidate.files,
      directory: candidate.directory,
      //? the release this candidate was SEARCHED for
      release: { ...release },
      //? the rest of the list as you saw it, in order, for "next peer" (v0.9.12)
      alternatives: shown
        //? (F4b) never a peer left out of a search for another copy (the server leaves them out of the next source too)
        .filter((each) => candidateKey(each) !== key && !(replaces && each.left_out))
        .slice(0, 10)
        .map((each) => ({ username: each.username, directory: each.directory, files: each.files, score: each.score, quality: candidateQuality(each), ...cardFacts(each) })),
      //? what the copy is, for someone offered to join it (2.0.0-player.49)
      quality: candidateQuality(candidate),
      //? and the rest of its card, so the next source can be told apart from it (damaged downloads, 27 Nov)
      score: candidate.score,
      ...cardFacts(candidate),
      //? (F4b) this copy is to REPLACE the album in this folder - the server's own spelling of it
      ...(replaces ? { replaces } : {}),
    }).catch((caught: unknown) => {
      //? slskd's refusal, or deadwax's 409, is on the pending row in Requests ("refused: ...")
      console.error(`Enqueue error: ${caught instanceof Error ? caught.message : caught}`)
    })
    return true
  }

  async function run(release: DownloadRelease, override: string, fresh: boolean) {
    const request = requests.begin()
    askedFor.current = null
    //? (F4b) a search for another copy of an album held - which folder, as this search begins
    const replaces = replacesNow.current?.() ?? null
    setSearch({ release, pending: true, result: null, error: null, format: null, replaces })
    setNotPicked(null)
    try {
      //? read per search, so a Format changed in You applies to the next one - and waited for only
      //? while deadwax is being asked what it is
      const asked = formatNow.current()
      const format = typeof asked === 'string' ? asked : await asked
      if (!request.current()) return
      const result = await api.findCandidates(
        { ...release, query_override: override, format_preference: format, ...(replaces ? { replaces } : {}) },
        request.signal,
      )
      if (!request.current()) return
      setSearch({ release, pending: false, result, error: null, format, replaces })
      setQuery(result.query)
      setShownQuery(result.query)

      const rule = pickingNow.current()
      //? (F4b) a search for another copy is never picked for you
      if (replaces) return
      if (!fresh || !rule.pick) return
      const blocked = autoPickBlocked(result, release)
      const grab = blocked ? null : autoGrabPick(result.candidates, rule.filters, rule.sort)
      if (grab && ask(release, grab.pick, grab.list)) {
        pickedNow.current()
        return
      }
      setNotPicked(notPickedLine(blocked, result.candidates.length))
    } catch (caught) {
      if (!request.current() || isAbort(caught)) return
      //? (2.0.4) in a listener's words, slskd's own for whoever runs deadwax (app/access.ts seesDetail)
      const words = errorWords(caught, { service: 'downloads', failed: DOWN.downloads, admin: seesDetail(accessNow()), retry: true })
      setSearch({ release, pending: false, result: null, error: said(words), detail: words.detail, format: null, replaces })
    }
  }

  return {
    search,
    query,
    setQuery,
    notPicked,
    start(release, fresh = true) {
      //? the last album's query, left in the box, would be taken for an edit by Re-search
      setQuery('')
      setShownQuery('')
      void run(release, '', fresh)
    },
    requery() {
      if (search) void run(search.release, queryOverride(query, shownQuery), false)
    },
    stop() {
      requests.supersede()
    },
    download(candidate, shown, named) {
      if (!search?.result) return false
      if (!search.replaces) return ask(search.release, candidate, shown)
      //? (F4b; review, L1) a search for another copy asks for nothing unless the question was answered: `named` is
      //? the folder the confirmation named, which only its "Get and replace" passes - and it must be the folder
      //? THIS search was for (both are the scan's spelling of it: the very string the Find sent)
      if (named === undefined || named !== search.replaces) return false
      //? ...then the folder as the server's answer spelled it (it is the server's own reading of the string just
      //? compared, and the only spelling /enqueue takes) - nothing asked for without one, nor of a peer left out
      const path = search.result.replaces?.path
      if (!path || candidate.left_out) return false
      return ask(search.release, candidate, shown, path)
    },
  }
}
