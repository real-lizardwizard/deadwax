import { useCallback, useEffect, useMemo, useRef, useState } from 'preact/hooks'

import * as api from '../api/download'
import type { DownloadJob, EnqueueRequest, EnqueueResponse, ReplaceAnswer, ReplaceSeen } from '../api/types'
import { isActive } from '../lib/jobs'
import {
  NO_OVERLAYS, activeCount as countActive, finishedIds, reconcile, settlePending,
  visibleJobs, visiblePending, withAdded, withPending, withRemoved, withoutRefused,
  type Overlays, type PendingDownload,
} from '../lib/downloadOverlay'
import { onDownloadsChanged } from '../lib/downloadRequests'
import { announceAlbumsFiled, newlyOrganized, statusesOf } from '../lib/libraryEvents'
import { sampleSpeeds, type SpeedSamples } from '../lib/speed'
import { errorWords, rawWords } from '../lib/errorWords'
import { answered } from '../lib/replaceCopy'
import type { Answering, RetryProblem } from '../lib/requestsView'

/*
 * Fast while you're watching, slow in the background just to keep the badge honest.
 *
 * The open cadence is faster than slskd refreshes its own byte counters, so a good share of
 * these polls return identical numbers. That's fine for progress - it just means the bar
 * doesn't move - but it's why ../lib/speed.ts holds the last measured rate across quiet
 * ticks instead of reporting "unknown" every other second.
 *
 * Note the speed is NOT recomputed per poll. ../lib/speed.ts measures it over a one-second
 * window and so publishes a new figure once a second whatever this cadence is; the extra polls
 * feed progress and status, and their bytes accumulate into the next window rather than being
 * thrown away. Changing the numbers here does not change how often the speed updates.
 *
 * Each open poll is one request to deadwax and, while anything is downloading, one onward
 * request to slskd. Going below ~500ms starts being rude to slskd for no visible gain.
 */
const POLL_OPEN_MS = 500
const POLL_BACKGROUND_MS = 5000

/*
 * While an album is being FILED, faster than the background - it is about to appear in the
 * library, and someone is usually waiting for it. At 5s the album showed up to five seconds
 * after it landed. Cheap in a way the background cadence is not: an organizing job is past
 * slskd (the server only asks slskd about queued and downloading jobs), so each of these is one
 * read of deadwax's own job table.
 */
const POLL_FILING_MS = 1000

export interface DownloadJobsState {
  jobs: DownloadJob[]
  /** False when the SQLite store isn't writable. Downloads still work, just untracked. */
  trackingEnabled: boolean
  /** Derived transfer rates by job id. Absent means "not measurable yet", not "zero". */
  speeds: Map<number, number>
  activeCount: number
  finishedCount: number
  /** Set when the last poll failed. Polling continues regardless. */
  error: string | null
  /** (2.0.4) ...and the error itself, for Requests to say in a listener's words (app/ErrorNote.tsx) */
  failure: unknown
  /**
   * Jobs whose cancel has been asked for but not yet confirmed by the server.
   *
   * Rendered as "cancelling…" so the click has a visible consequence immediately. Cancelling
   * costs two sequential round-trips - one to deadwax and on to slskd, then a poll to see
   * the result - and until this existed the row was identical for both of them.
   */
  cancelling: ReadonlySet<number>
  /** Downloads asked for that slskd hasn't answered yet, or refused. See PendingDownload. */
  pending: PendingDownload[]
  /** Failed or cancelled jobs being started again, until a poll shows them moving. */
  retrying: ReadonlySet<number>
  /** Which of `retrying` are asking the SAME peer again rather than moving to the next. */
  retryingSame: ReadonlySet<number>
  /** Why the last retry didn't start a job, by job id - every peer refused, say. */
  retryProblems: ReadonlyMap<number, RetryProblem>
  /**
   * Start a failed or cancelled job again: by default on the next peer from the list it was
   * picked from, or with `samePeer` from the same peer, for the files that didn't arrive (v1.0.7).
   */
  retry: (jobId: number, samePeer?: boolean) => Promise<void>
  /**
   * (F4b) Answers to a download that replaces a copy on their way, by job id, until a poll shows the row has
   * taken them (lib/replaceCopy.ts answered).
   */
  answering: ReadonlyMap<number, Answering>
  /**
   * (F4b) Answer a download that replaces a copy: replace it anyway (or try the replace again), try another
   * source, keep what you have, or finish a replace cut short. Never rejects: a refusal is the row's problem
   * line (`retryProblems`), in a listener's words. `seen` is what the row it was pressed on showed (its state
   * and peer - lib/replaceCopy.ts seenCopy), sent as it is: never read again from the newest poll, which can be
   * a copy ahead of the card the button was on.
   */
  answer: (jobId: number, answer: ReplaceAnswer, seen: ReplaceSeen) => Promise<void>
  refresh: () => void
  /**
   * Queue a download, with a row in the panel from the click rather than from slskd's answer.
   * Resolves with the new job, or rejects with slskd's reason, so the button that asked can
   * say so too.
   */
  enqueue: (body: EnqueueRequest) => Promise<EnqueueResponse>
  cancel: (jobId: number) => Promise<void>
  clearFinished: () => Promise<void>
}

/**
 * How long an unconfirmed optimistic state is allowed to stand.
 *
 * The reconcile in the poll below clears these as soon as the server agrees, which is the
 * normal path. This is the safety valve for when it never does: an optimistic state that
 * outlives the request stops being a prediction and becomes a lie, and a row that says
 * "cancelling…" forever while the file is still downloading is worse than one that never
 * said it.
 */
const OPTIMISTIC_TTL_MS = 15000

/**
 * Poll /download/jobs and derive everything the panel renders.
 *
 * Polling deliberately continues in the background while work is outstanding so the badge
 * stays truthful, and always runs while the panel is open even when idle so a download
 * started in another tab appears without a reload. When nothing is moving and nobody is
 * looking, it stops completely.
 */
export function useDownloadJobs(open: boolean): DownloadJobsState {
  const [jobs, setJobs] = useState<DownloadJob[]>([])
  const [trackingEnabled, setTrackingEnabled] = useState(true)
  const [speeds, setSpeeds] = useState<Map<number, number>>(() => new Map())
  const [error, setError] = useState<string | null>(null)
  const [failure, setFailure] = useState<unknown>(null)

  // a rolling measurement rather than UI state, so it lives in a ref and never triggers a
  // render on its own
  const samplesRef = useRef<SpeedSamples>(new Map())

  // bumping this re-runs the effect, which is how an external event (a download was just
  // enqueued, a job was cancelled) forces an immediate poll instead of waiting out the timer
  const [nonce, setNonce] = useState(0)
  const refresh = useCallback(() => setNonce((n) => n + 1), [])

  /*
   * Optimistic overlays, applied on top of whatever the last poll returned.
   *
   * Both actions in this panel used to await a round-trip to deadwax - which itself calls
   * slskd - and THEN a further poll before anything on screen moved. That is the latency:
   * not that the app was slow, but that it showed nothing at all until the server had
   * finished agreeing. These make the click land immediately and let the poll confirm it.
   *
   * They are overlays rather than edits to `jobs` so the polled data stays authoritative -
   * nothing here can corrupt it, and the reconcile below simply stops overlaying once the
   * server's own answer says the same thing.
   */
  /*
   * Each job's status at the last poll, so the next one can tell which just became `organized`.
   * A ref at the hook's level rather than inside the effect: the effect restarts whenever the
   * panel opens or a download is enqueued, and a tracker that restarted with it would treat
   * every restart as the first poll and miss whatever finished across it.
   */
  const statusesRef = useRef<ReturnType<typeof statusesOf> | null>(null)

  const [overlays, setOverlays] = useState<Overlays>(() => NO_OVERLAYS)

  useEffect(() => {
    let cancelled = false
    let timer: ReturnType<typeof setTimeout> | undefined

    const tick = async (): Promise<void> => {
      let hasActive = false
      let filing = false

      try {
        const response = await api.listJobs()
        if (cancelled) return

        hasActive = response.jobs.some(isActive)
        filing = response.jobs.some((job) => job.status === 'organizing')
        setSpeeds(sampleSpeeds(samplesRef.current, response.jobs))
        setJobs(response.jobs)

        //? Tell the library and the badge the moment an album lands. This is often the LAST
        //? tick: with the panel closed, polling stops once nothing is active - so it has to be
        //? noticed here, on the poll that sees it, or not at all.
        const filed = newlyOrganized(statusesRef.current, response.jobs)
        statusesRef.current = statusesOf(response.jobs)
        if (filed.length) announceAlbumsFiled()

        //? Drop any overlay the freshly polled data now agrees with. Returns the same
        //? object when nothing changed, so this cannot cause a pointless re-render.
        setOverlays((current) => reconcile(response.jobs, current))
        //? (F4b) ...and an answer to a replace, once its row shows it was taken (or the row is gone)
        setAnswering((current) => {
          if (!current.size) return current
          const next = new Map(current)
          for (const [id, pressed] of current) {
            const job = response.jobs.find((each) => each.id === id)
            if (!job || answered(pressed, job.replaces)) next.delete(id)
          }
          return next.size === current.size ? current : next
        })

        setTrackingEnabled(response.tracking_enabled)
        setError(null)
        setFailure(null)
      } catch (caught) {
        if (cancelled) return
        // keep trying rather than dying silently on one bad response
        //? (2.0.4) the error's own words - whether the last look failed (stallsOn); Requests says it from `failure`
        setError(rawWords(caught) || 'failed to fetch download jobs')
        setFailure(caught)
      }

      if (cancelled) return
      if (!hasActive && !open) return

      timer = setTimeout(
        () => void tick(),
        open ? POLL_OPEN_MS : filing ? POLL_FILING_MS : POLL_BACKGROUND_MS,
      )
    }

    void tick()

    return () => {
      cancelled = true
      if (timer !== undefined) clearTimeout(timer)
    }
  }, [open, nonce])

  //? a download joined anywhere in the page (2.0.0-player.49): asked again, so it is listed at once
  useEffect(() => onDownloadsChanged(refresh), [refresh])

  /** Stop overlaying ids the server never confirmed. See OPTIMISTIC_TTL_MS. */
  const expire = useCallback((key: 'cancelling' | 'cleared', ids: number[]) => {
    setTimeout(() => {
      setOverlays((current) => ({ ...current, [key]: withRemoved(current[key], ids) }))
    }, OPTIMISTIC_TTL_MS)
  }, [])

  const cancel = useCallback(
    async (jobId: number) => {
      //? Set BEFORE the request goes out. That ordering is the entire fix.
      setOverlays((current) => ({ ...current, cancelling: withAdded(current.cancelling, [jobId]) }))
      expire('cancelling', [jobId])

      try {
        await api.cancelJob(jobId)
        refresh()
      } catch (caught) {
        //? Roll back, so the row stops claiming something that did not happen.
        setOverlays((current) => ({
          ...current,
          cancelling: withRemoved(current.cancelling, [jobId]),
        }))
        throw caught
      }
    },
    [refresh, expire],
  )

  const pendingKey = useRef(0)
  const [retryProblems, setRetryProblems] = useState<ReadonlyMap<number, RetryProblem>>(() => new Map())

  const [retryingSame, setRetryingSame] = useState<ReadonlySet<number>>(() => new Set())

  const retry = useCallback(async (jobId: number, samePeer = false) => {
    setOverlays((current) => ({ ...current, retrying: withAdded(current.retrying, [jobId]) }))
    setRetryingSame((current) => samePeer ? withAdded(current, [jobId]) : withRemoved(current, [jobId]))
    setRetryProblems((current) => {
      if (!current.has(jobId)) return current
      const next = new Map(current)
      next.delete(jobId)
      return next
    })

    const giveUp = (problem: RetryProblem) => {
      setOverlays((current) => ({ ...current, retrying: withRemoved(current.retrying, [jobId]) }))
      setRetryProblems((current) => new Map(current).set(jobId, problem))
    }

    try {
      if (samePeer) {
        const outcome = await api.retryJobSamePeer(jobId)
        if (outcome.retried) refresh()
        else giveUp(outcome.problem ?? 'They refused - try another source.')
      } else {
        const outcome = await api.retryJob(jobId)
        if (outcome.moved) refresh()
        else giveUp(outcome.problem ?? 'No other source would send it.')
      }
    } catch (caught) {
      //? (2.0.4) said in a listener's words, the error's own beside them for whoever runs deadwax (JobCard)
      const words = errorWords(caught, { service: 'downloads', failed: "That didn't work.", admin: true })
      giveUp({ text: words.text, detail: words.detail })
    }
  }, [refresh])

  const [answering, setAnswering] = useState<ReadonlyMap<number, Answering>>(() => new Map())
  //? the jobs as last polled, for the state an answer is pressed in - read in the tap, never a render behind
  const jobsRef = useRef<DownloadJob[]>([])
  jobsRef.current = jobs

  const answer = useCallback(async (jobId: number, said: ReplaceAnswer, seen: ReplaceSeen) => {
    //? only a download that replaces a copy is answered - but WHAT it is an answer to is the row's, as pressed
    if (!jobsRef.current.find((job) => job.id === jobId)?.replaces) return
    const state = seen.state
    const forget = () => setAnswering((current) => {
      if (!current.has(jobId)) return current
      const next = new Map(current)
      next.delete(jobId)
      return next
    })
    //? set BEFORE the request goes out, as a cancel's and a retry's are: the button says what it is doing at once
    setAnswering((current) => new Map(current).set(jobId, { answer: said, state }))
    setRetryProblems((current) => {
      if (!current.has(jobId)) return current
      const next = new Map(current)
      next.delete(jobId)
      return next
    })
    try {
      await api.answerReplacement(jobId, said, seen)
      refresh()
      //? the server records the answer at once, so the next poll shows it; this is for a row that never does
      setTimeout(forget, OPTIMISTIC_TTL_MS)
    } catch (caught) {
      forget()
      //? in a listener's words - the server's own where it refused in words ("That answer isn't open for this
      //? download as it stands now. Look at it again.", or "This download has changed since you looked. Look
      //? again, then answer." for a row that showed another copy) - with the error's own for whoever runs
      //? deadwax; and the jobs asked for again at once, so the row is what it is now
      const words = errorWords(caught, { service: 'downloads', failed: "That didn't work.", admin: true })
      setRetryProblems((current) => new Map(current).set(jobId, { text: words.text, detail: words.detail }))
      refresh()
    }
  }, [refresh])

  const enqueue = useCallback(async (body: EnqueueRequest): Promise<EnqueueResponse> => {
    const key = `pending-${++pendingKey.current}`
    //? Set BEFORE the request goes out, as with cancel - the row is the click's answer
    setOverlays((current) => withPending(current, {
      key,
      artist: String(body.release?.artist ?? ''),
      album: String(body.release?.album ?? ''),
      username: body.username,
    }))

    try {
      const result = await api.enqueue(body)
      if (typeof result.job_id === 'number') {
        //? handed to the real row when a poll brings the job - see reconcile
        setOverlays((current) => settlePending(current, key, { jobId: result.job_id }))
        //? a job that never shows in a poll (a race with "clear finished", say) must not
        //? stand as "asking slskd" for ever
        setTimeout(() => {
          setOverlays((current) => ({ ...current, pending: current.pending.filter((p) => p.key !== key) }))
        }, OPTIMISTIC_TTL_MS)
      } else {
        //? accepted but untracked - an unwritable database. Nothing will ever replace the row.
        setOverlays((current) => ({ ...current, pending: current.pending.filter((p) => p.key !== key) }))
      }
      refresh()
      return result
    } catch (caught) {
      //? (2.0.4) in a listener's words - deadwax's own where they're fit ("already in your library"), else what
      //? didn't happen - with the error's own beside them for whoever runs deadwax (JobCard)
      const words = errorWords(caught, { service: 'downloads', failed: "The download couldn't be started.", admin: true })
      setOverlays((current) => settlePending(current, key, { error: words.text, ...(words.detail ? { detail: words.detail } : {}) }))
      throw caught
    }
  }, [refresh])

  const clearFinished = useCallback(async () => {
    const ids = finishedIds(jobs)
    //? the refused placeholders are finished too, and go with them
    setOverlays((current) => withoutRefused(current))
    if (!ids.length) return

    setOverlays((current) => ({ ...current, cleared: withAdded(current.cleared, ids) }))
    expire('cleared', ids)

    try {
      await api.clearJobs()
      samplesRef.current.clear()
      refresh()
    } catch (caught) {
      setOverlays((current) => ({ ...current, cleared: withRemoved(current.cleared, ids) }))
      throw caught
    }
  }, [jobs, refresh, expire])

  //? What the panel renders: the polled jobs with the overlays applied.
  const shown = useMemo(() => visibleJobs(jobs, overlays), [jobs, overlays])
  const pending = useMemo(() => visiblePending(jobs, overlays), [jobs, overlays])
  const active = useMemo(() => countActive(shown, { ...overlays, pending }), [shown, overlays, pending])

  return {
    jobs: shown,
    trackingEnabled,
    speeds,
    activeCount: active,
    finishedCount: shown.length + pending.length - active,
    error,
    failure,
    cancelling: overlays.cancelling,
    pending,
    retrying: overlays.retrying,
    retryingSame,
    retryProblems,
    retry,
    answering,
    answer,
    refresh,
    enqueue,
    cancel,
    clearFinished,
  }
}
