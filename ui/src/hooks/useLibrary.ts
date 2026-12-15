import { useCallback, useEffect, useRef, useState } from 'preact/hooks'

import * as api from '../api/library'
import { onAlbumsFiled } from '../lib/libraryEvents'
import type {
  AudioCheckScan, LibraryAlbum, LibraryArtist, LibraryResponse, MetadataIssueType, MetadataQueueSummary, NavidromeCheck,
} from '../api/types'

/** Nothing needing attention, for before the first load finishes. */
const EMPTY_QUEUE: MetadataQueueSummary = {
  total: 0, by_issue: {}, new_imports: 0, ignored_albums: 0,
}

export interface LibraryState {
  albums: LibraryAlbum[]
  artists: LibraryArtist[]
  /** Counts for the queue facets. Derived server-side from the same scan as `albums`. */
  queue: MetadataQueueSummary
  /** Issue code -> label and hint. The server owns this vocabulary; see api/types.ts. */
  issueTypes: Record<string, MetadataIssueType>
  /** False when ignores can't be saved because the SQLite store couldn't be opened. */
  reviewTracking: boolean
  /** How the albums' check against Navidrome stands ("Not in Navidrome", 2.0.0-player.46) - null
   *  until an answer has said, and from a server that doesn't. */
  navidromeCheck: NavidromeCheck | null
  /** (3.0.10) Whether this server can check FLAC files for fakes, and the library's counts (the scan's
   *  `audio_check`, 3.0.8) - null until an answer has said, and from a server that doesn't. */
  audioCheck: AudioCheckScan | null
  /** Set when the library can't be read at all — unset/missing LIBRARY_PATH. Not an error. */
  problem: string | null
  /** Set when the request itself failed: (2.0.8) the failure itself - the managing pages say it through lib/errorWords.ts (app/ErrorNote.tsx, sayError),
   *  a sentence for anyone and its own words for whoever runs deadwax; null while the last read worked */
  error: unknown
  loading: boolean
  /** False until the first load finishes, so the empty state doesn't flash before data. */
  loaded: boolean
  /**
   * True while what's on screen is the SAVED scan rather than the disk. It is drawn at once
   * and a real scan runs underneath it; this goes false when that scan lands.
   */
  stale: boolean
  /** Unix seconds when the disk was last read — the snapshot's age, or this scan's time. */
  scannedAt: number | null
  scanSeconds: number
  libraryPath: string
  /**
   * Refetch. Resolves with the fresh album list, so a caller holding on to one album (the
   * metadata editor does) can find its new state rather than keeping a stale copy.
   */
  reload: (force?: boolean) => Promise<LibraryAlbum[]>
}

type LoadMode = 'snapshot' | 'scan' | 'rescan'

/** How long to wait for other downloads finishing at the same moment before scanning once. */
const FILED_GATHER_MS = 1000

/**
 * Load the library, once, when it's first needed.
 *
 * `enabled` is the Library tab being open. A first scan reads tags off every file in the
 * library, so doing it on page load would tax people who never open this tab - and doing it
 * on a timer would tax everyone. It loads when you look at it, and otherwise only when you
 * ask.
 *
 * It loads TWICE on that first look, on purpose. The saved scan comes first and is drawn
 * straight away - it touches no disk, so it is instant however large or slow the library is.
 * Then a real scan runs underneath it and replaces it. The real scan is cheap when little has
 * changed, but "cheap" still means statting every folder, which on a network share or a
 * spun-down array is exactly the wait this exists to hide.
 *
 * When the real scan finds exactly what the saved one said - the usual case - its body is not
 * even read: the ETags match, so only the scan's time and staleness are updated, and nothing
 * re-renders but the summary (v0.9.25). See loadScan().
 */
export function useLibrary(enabled: boolean): LibraryState {
  const [albums, setAlbums] = useState<LibraryAlbum[]>([])
  const [artists, setArtists] = useState<LibraryArtist[]>([])
  const [queue, setQueue] = useState<MetadataQueueSummary>(EMPTY_QUEUE)
  const [issueTypes, setIssueTypes] = useState<Record<string, MetadataIssueType>>({})
  const [reviewTracking, setReviewTracking] = useState(true)
  const [navidromeCheck, setNavidromeCheck] = useState<NavidromeCheck | null>(null)
  const [audioCheck, setAudioCheck] = useState<AudioCheckScan | null>(null)
  const [problem, setProblem] = useState<string | null>(null)
  const [error, setError] = useState<unknown>(null)
  const [loading, setLoading] = useState(false)
  const [loaded, setLoaded] = useState(false)
  const [stale, setStale] = useState(false)
  const [scannedAt, setScannedAt] = useState<number | null>(null)
  const [scanSeconds, setScanSeconds] = useState(0)
  const [libraryPath, setLibraryPath] = useState('')

  /*
   * Only the NEWEST request may write state. A rescan clicked while the background scan is still
   * running would otherwise race it, and whichever answered last would win - which can be the
   * older question. Every load still resolves with its own albums for its own caller.
   */
  const latest = useRef(0)
  const inFlight = useRef(0)
  const started = useRef(false)
  //? the answer on screen, whose ETag lets an identical one go unread
  const shown = useRef<LibraryResponse | null>(null)

  const load = useCallback(async (mode: LoadMode): Promise<LibraryResponse | null> => {
    const id = ++latest.current
    inFlight.current += 1
    setLoading(true)

    try {
      const answer = await api.loadScan(mode, shown.current?.etag ?? null)
      //? an unchanged answer is what's on screen with new scan times - and a caller of reload()
      //? still gets the albums, which are the ones it would have got
      const result = 'unchanged' in answer ? { ...shown.current!, ...answer } : answer

      if (id === latest.current && 'unchanged' in answer) {
        shown.current = result
        setScanSeconds(result.scan_seconds)
        setScannedAt(result.scanned_at ?? null)
        setStale(Boolean(result.stale))
        setError(null)
      } else if (id === latest.current) {
        shown.current = result
        setAlbums(result.albums)
        setArtists(result.artists)
        //? both derived from this same scan, so they can't disagree with the album list they
        //? describe - which is the reason they arrive with it rather than from a second endpoint
        setQueue(result.queue ?? EMPTY_QUEUE)
        setIssueTypes(result.issue_types ?? {})
        setReviewTracking(result.review_tracking_enabled !== false)
        setNavidromeCheck(result.navidrome_check ?? null)
        setAudioCheck(result.audio_check ?? null)
        setProblem(result.problem)
        setLibraryPath(result.library_path)
        setScanSeconds(result.scan_seconds)
        setScannedAt(result.scanned_at ?? null)
        setStale(Boolean(result.stale))
        setError(null)
      }
      return result
    } catch (caught) {
      if (id === latest.current) {
        //? the snapshot, if any, stays on screen - a failed refresh is not a reason to empty
        //? a list that was right a moment ago
        setError(caught ?? new Error('failed to read the library'))
      }
      return null
    } finally {
      inFlight.current -= 1
      setLoading(inFlight.current > 0)
      setLoaded(true)
    }
  }, [])

  useEffect(() => {
    // deliberately not re-running when the tab is closed and reopened - the scan is cached
    // server-side anyway, and reloading on every visit makes the view flicker for no gain
    if (!enabled || started.current) return
    started.current = true

    void (async () => {
      const first = await load('snapshot')
      //? a snapshot is followed by the real thing; a real scan (nothing was saved yet) is final
      if (first?.stale) await load('scan')
    })()
  }, [enabled, load])

  /*
   * An album filed by a download appears without a Rescan. Only once the library has been
   * opened: until then nothing is on screen to update, and a scan nobody asked for is exactly
   * the cost this hook exists to avoid - the tab's own first load will find it anyway.
   *
   * An ordinary scan, not a forced one - a new folder is new to the cache regardless - and
   * gathered for a moment, so a handful of downloads finishing together is one scan, not one
   * each.
   */
  useEffect(() => {
    let timer: ReturnType<typeof setTimeout> | undefined

    const stopHearing = onAlbumsFiled(() => {
      if (!started.current) return
      if (timer !== undefined) clearTimeout(timer)
      timer = setTimeout(() => {
        timer = undefined
        void load('scan')
      }, FILED_GATHER_MS)
    })

    return () => {
      stopHearing()
      if (timer !== undefined) clearTimeout(timer)
    }
  }, [load])

  const reload = useCallback(
    async (force = false) => (await load(force ? 'rescan' : 'scan'))?.albums ?? [],
    [load],
  )

  return {
    albums, artists, queue, issueTypes, reviewTracking, navidromeCheck, audioCheck,
    problem, error, loading, loaded, stale, scannedAt, scanSeconds, libraryPath, reload,
  }
}
