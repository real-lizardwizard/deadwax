import * as api from '../api/download'
import type { EnqueueRequest, EnqueueResponse } from '../api/types'

/**
 * "Queue this download", from anywhere in the bundle, handled by the downloads panel.
 *
 * The panel owns the optimistic row a download shows as from the click (v0.9.9), but the
 * candidates panel that asks for it is a separate render tree, and a hook's state can't be
 * reached from another tree. So the panel registers its enqueue here while it is mounted, the
 * same arrangement as lib/libraryEvents.ts - a module, not a bridge entry, because both sides
 * are in this bundle. With no panel mounted it falls back to a plain request.
 */

type Enqueue = (body: EnqueueRequest) => Promise<EnqueueResponse>

let handler: Enqueue | null = null

/** Handle every download request from now on. Returns the unregister, for an effect. */
export function handleDownloadRequests(enqueue: Enqueue): () => void {
  handler = enqueue
  return () => {
    if (handler === enqueue) handler = null
  }
}

export function requestDownload(body: EnqueueRequest): Promise<EnqueueResponse> {
  const answer = handler ? handler(body) : api.enqueue(body)
  //? (2.1.75) told once deadwax has answered, queued or refused: the album page behind the Sources sheet stays in
  //? front after a Get now, and asks the store again then - asked as the sheet closes it would ask before the
  //? download exists. (2.1.77) Told which it was, and for which album, so a Get that didn't start can be said
  const album = String(body.release?.album ?? '')
  const tell = (started: boolean) => {
    for (const listener of [...asked]) listener({ started, album })
  }
  answer.then(() => tell(true), () => tell(false))
  return answer
}

/*
 * "A download was asked for, and deadwax has answered" (2.1.75) - heard by the album-you-don't-have page, which
 * stays in front after a Get (James, 5 Dec 2026: "Stay on the page") and asks the store again, so its line says
 * the download is yours. Apart from onDownloadsChanged below: nothing here asks any downloads list again - the
 * pending row is the downloads hook's own, laid in the tap.
 */

/** How a download asked for ended, once deadwax has answered: started (queued), or not (refused, or it failed). */
export interface DownloadAsked {
  started: boolean
  /** the album asked for, as the request named it ('' when it named none) */
  album: string
}

const asked = new Set<(outcome: DownloadAsked) => void>()

/** Hear when an enqueue has been answered, and how. Returns the unsubscribe, for an effect. */
export function onDownloadAsked(listener: (outcome: DownloadAsked) => void): () => void {
  asked.add(listener)
  return () => {
    asked.delete(listener)
  }
}

/*
 * Joining a download somebody else asked for (2.0.0-player.49) - from the Sources sheet or the album
 * page's line (and the main page's candidates panel, until it retired) - is no enqueue, so it lays no pending row down;
 * instead every downloads list in the page is told to ask again, so the joined download is in
 * Requests (and the panel) by the time it shows. useDownloadJobs listens (onDownloadsChanged).
 */

const listeners = new Set<() => void>()

/** Ask again whenever a download was joined. Returns the unsubscribe, for an effect. */
export function onDownloadsChanged(listener: () => void): () => void {
  listeners.add(listener)
  return () => {
    listeners.delete(listener)
  }
}

/** Join the download; every downloads list asks again once deadwax has it. Rejects with deadwax's words. */
export async function joinDownload(jobId: number): Promise<boolean> {
  const answer = await api.joinJob(jobId)
  for (const listener of [...listeners]) listener()
  return answer.joined
}
