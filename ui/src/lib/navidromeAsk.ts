/**
 * (3.0.29) Navidrome down while music plays: the player stops where it is instead of running the queue out.
 * The pure half - what usePlayer's onFailure() asks before it passes a song over. A file of its own, not
 * lib/playQueue.ts: that one is hashed whole into the iPhone app's traces, and this is the web's alone (the
 * apps have their own, PlayerWords in Core).
 */
import { MEDIA_ERR_NETWORK, MEDIA_ERR_SRC_NOT_SUPPORTED, type FailureAction } from './playQueue'

/**
 * (3.0.29) How long deadwax is given to say whether Navidrome is there (asksFirst()). No answer inside it is no
 * answer: the song is passed over, as it always was.
 */
export const NAVIDROME_ASK_MS = 3000

/** What the player says when it stops because Navidrome is down - the Library's own words for it (NeedsNavidrome). */
export const NAVIDROME_DOWN = "Your music isn't available right now"

/**
 * (3.0.29) Whether deadwax is asked if Navidrome is there before this song is passed over.
 *
 * With Navidrome down and deadwax up, EVERY song fails to load the same way - deadwax answers the stream a 502,
 * which from inside the page is audio it can't play - and afterFailure() passed each one over for the next: the
 * whole queue gone through in about two seconds a song, and the music stopped at its end with the queue used up.
 * So a song that has failed to LOAD twice and has another to go on to asks /navidrome/status first, once. One that
 * wouldn't decode came from Navidrome, so there is nothing to ask; one with nothing after it stops anyway.
 */
export function asksFirst(action: FailureAction, code: number, retried: boolean): boolean {
  return action.kind === 'skip' && retried && (code === MEDIA_ERR_NETWORK || code === MEDIA_ERR_SRC_NOT_SUPPORTED)
}

/**
 * What that answer has to say for the player to stop where it is: plainly that Navidrome isn't answering (or isn't
 * set up). Anything else - Navidrome there, no answer, an error, something unread - and the song is passed over.
 */
export function navidromeDown(status: unknown): boolean {
  return typeof status === 'object' && status !== null && (status as { ok?: unknown }).ok === false
}
