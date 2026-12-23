import { get, post } from './http'
import type {
  CancelJobResponse,
  ClearJobsResponse,
  EnqueueRequest,
  EnqueueResponse,
  FindCandidatesRequest,
  JoinJobResponse,
  FindCandidatesResponse,
  JobsResponse,
  ReplaceAnswer,
  ReplaceSeen,
  ReplacementResponse,
  RetryResponse,
  RetrySameResponse,
  StoreStateResponse,
} from './types'

/**
 * Search Soulseek for a release. Aborting it (the signal) also stops the search in slskd - the
 * server notices the dropped connection (unless_abandoned in routes/download.py).
 */
export function findCandidates(
  body: FindCandidatesRequest, signal?: AbortSignal,
): Promise<FindCandidatesResponse> {
  return post<FindCandidatesResponse>('/download/find_candidates', body, signal)
}

/**
 * What the library and the downloads already have of a pressing, WITHOUT searching Soulseek
 * (2.0.0-player.15) - the app's status line under the pressing before Get. The body is the Find's.
 */
export function storeState(body: FindCandidatesRequest, signal?: AbortSignal): Promise<StoreStateResponse> {
  return post<StoreStateResponse>('/download/store_state', body, signal)
}

export function enqueue(body: EnqueueRequest): Promise<EnqueueResponse> {
  return post<EnqueueResponse>('/download/enqueue', body)
}

/** Stored jobs merged with live progress from slskd. Safe to poll; see useDownloadJobs. */
export function listJobs(): Promise<JobsResponse> {
  return get<JobsResponse>('/download/jobs')
}

/** Move a failed or cancelled job to the next peer from the list it was picked from. */
export function retryJob(jobId: number): Promise<RetryResponse> {
  return post<RetryResponse>(`/download/jobs/${jobId}/retry`)
}

/** Ask the same peer for a failed or cancelled job again, for the files that didn't arrive. */
export function retryJobSamePeer(jobId: number): Promise<RetrySameResponse> {
  return post<RetrySameResponse>(`/download/jobs/${jobId}/retry_same`)
}

/**
 * Join a download somebody else asked for (2.0.0-player.49): the whole pressing already on its way
 * becomes yours too - one download, two people waiting for it. Refused (409, in words) once it has
 * landed, stopped or been cleared since the page asked.
 */
export function joinJob(jobId: number): Promise<JoinJobResponse> {
  return post<JoinJobResponse>(`/download/jobs/${jobId}/join`)
}

/**
 * (F4) Answer a download that replaces a copy: 'replace' (replace anyway, or try the replace again), 'another'
 * (give up the copy in hand and ask the next source), 'keep' (keep what you have - the download is never
 * filed) or 'finish' (go on with a replace cut short). Only recorded: the poller acts at its next pass, so the
 * row changes a poll or two later. 409 in words when that answer isn't open for the download as it stands now.
 *
 * `seen` is what the row it was pressed on showed (its state and its peer), always sent: the server refuses,
 * 409 in words of its own, an answer for a download that has changed since - another copy in hand, or the same
 * one somewhere else - so a yes is never taken for a copy nobody was shown.
 */
export function answerReplacement(jobId: number, answer: ReplaceAnswer, seen: ReplaceSeen): Promise<ReplacementResponse> {
  return post<ReplacementResponse>(`/download/jobs/${jobId}/replacement`, { answer, state: seen.state, peer: seen.peer })
}

/** Cancel a download - with logins on, a user's cancel withdraws only their request while somebody
 *  else still waits for it (`left`); the last one's, or an admin's, cancels the download itself. */
export function cancelJob(jobId: number): Promise<CancelJobResponse> {
  return post<CancelJobResponse>(`/download/jobs/${jobId}/cancel`)
}

/** Forgets finished jobs only - anything still moving is left alone by the server. */
export function clearJobs(): Promise<ClearJobsResponse> {
  return post<ClearJobsResponse>('/download/jobs/clear')
}
