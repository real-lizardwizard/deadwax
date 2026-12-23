import { useCallback, useMemo, useRef, useState } from 'preact/hooks'

import { getReleaseGroup } from '../api/musicbrainz'
import type { ReleaseGroupResponse } from '../api/types'
import { isAbort, latestOnly } from '../lib/latest'
import { ASK_FAILED, LIST_BROKEN, NOT_FOUND } from '../lib/replaceCopy'
import { anotherGet, keep, kept, type AnotherAlbum } from './pressingLists'
import { sayError } from './sayError'
import type { GetRequest } from './Sources'

/**
 * Find another copy's button, behind its three places (F4b - Needs a look's row, the Edit panel's issue line,
 * Library care's Fake FLACs list; lib/replaceCopy.ts): the album's own pressing, read from its release group's
 * pressings - the session's kept lists first, else asked of MusicBrainz - and the Sources sheet opened on it in
 * its replace mode. Called ONCE, in App, so one lookup is out at a time whichever page asked: only the newest
 * press opens the sheet (latestOnly), and a press while one is out for the same album is that one still.
 *
 * `finding` is the album folder being looked up (its button says "Finding…"); `problem` why the last press
 * opened nothing, for the folder it was about - MusicBrainz not answering (in words, lib/errorWords.ts), or the
 * pressing not among its album's - until the next press.
 */
export interface FindAnother {
  finding: string | null
  problem: { path: string; text: string } | null
  /** `opener`: what the sheet gives focus back to as it closes */
  find: (album: AnotherAlbum, opener: HTMLElement | null) => void
  /** let a lookup go: the page that asked stopped showing */
  stop: () => void
}

export function useFindAnother(onGet: (request: Omit<GetRequest, 'key'>, opener: HTMLElement | null) => void): FindAnother {
  const [finding, setFinding] = useState<string | null>(null)
  const [problem, setProblem] = useState<{ path: string; text: string } | null>(null)
  const lookups = useMemo(latestOnly, [])
  const open = useRef(onGet)
  open.current = onGet
  const findingNow = useRef<string | null>(null)

  const find = useCallback(async (album: AnotherAlbum, opener: HTMLElement | null) => {
    if (findingNow.current === album.path) return
    const groupId = (album.release_group_mbid ?? '').trim()
    if (!groupId) return
    const lookup = lookups.begin()
    //? (review, L2) the lookup this one supersedes returns without a word (its answer is nobody's now), so what it
    //? left saying "Finding…" is cleared here - or the button of its album would say so, and take no press, for good
    findingNow.current = null
    setFinding(null)
    setProblem(null)
    let pressings: ReleaseGroupResponse | null = kept(groupId)
    if (!pressings) {
      findingNow.current = album.path
      setFinding(album.path)
      try {
        const found = await getReleaseGroup(groupId, lookup.signal)
        if (!lookup.current()) return
        if (found.problem) {
          //? a list broken off part way is never searched from, nor kept
          findingNow.current = null
          setFinding(null)
          setProblem({ path: album.path, text: LIST_BROKEN })
          return
        }
        keep(groupId, found)
        pressings = found
      } catch (reason) {
        if (!lookup.current() || isAbort(reason)) return
        findingNow.current = null
        setFinding(null)
        setProblem({ path: album.path, text: sayError(reason, '', { failed: ASK_FAILED }) })
        return
      }
      findingNow.current = null
      setFinding(null)
    }
    const request = anotherGet(album, pressings)
    if (!request) {
      setProblem({ path: album.path, text: NOT_FOUND })
      return
    }
    open.current(request, opener)
  }, [])

  const stop = useCallback(() => {
    lookups.supersede()
    findingNow.current = null
    setFinding(null)
  }, [])

  return useMemo(() => ({ finding, problem, find, stop }), [finding, problem, find, stop])
}
