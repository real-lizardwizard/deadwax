/**
 * Live queue pick-up (3.0.30), the pure half: when this page listens for a save of the queue made elsewhere, which
 * pokes it asks after, and how long it waits.
 *
 * deadwax says when the signed-in person's play queue was saved (GET /deadwax/me/queue/changes, an event stream:
 * `changed` with `{ rev, device }` and nothing else). A page that hears of a save that wasn't its own runs the
 * re-check it already runs on coming back to the front (app/useResume.ts front()), at once. Nothing new is taken, and
 * nothing by a new rule: this is only being told. notes/app.md "Live queue pick-up" has the rest.
 *
 * A file of its own, not lib/resume.ts: that one is hashed whole into the iPhone app's traces.
 */

/**
 * How long the page must have been wanting the stream before it is asked for. Between two songs the one-element
 * player says "paused" for a moment (the pause before `ended`): without the wait every song's end would open a
 * stream and close it again, just as the next song's audio is fetched.
 */
export const LIVE_SETTLE_MS = 2_000
/** After deadwax (or a proxy) answered with something that isn't the stream: asked again after this, doubling... */
export const LIVE_RETRY_MS = 30_000
/** ...up to this. */
export const LIVE_RETRY_MOST_MS = 600_000

export interface Listening {
  /** this browser has EventSource at all */
  canStream: boolean
  /** the player is drawn, with a queue (an empty one counts) */
  ready: boolean
  playing: boolean
  /** the page is what shows */
  visible: boolean
  /** deadwax's last word on whether the queue is everyone's (logins off) - null until it has said */
  shared: boolean | null
  /** deadwax keeps no queue for whoever this is (the break-glass admin) */
  off: boolean
  /** a 401 under the session still current */
  signedOut: boolean
}

/**
 * Whether the stream is held open: only while a poke could change anything. Never while playing (a playing device
 * keeps its own queue - and a held stream is one of the six connections a browser allows the host, which the audio
 * uses too), never out of sight (it re-checks on coming back anyway), never once deadwax has said the queue is
 * everyone's (logins off: a paused player never takes somebody else's). Before deadwax has said - its answer on
 * opening failed - it listens: with logins off the stream says nothing, so all that costs is the connection, where
 * waiting to be told could wait for ever.
 */
export function listensLive(state: Listening): boolean {
  return state.canStream && state.ready && !state.playing && state.visible && state.shared !== true && !state.off &&
    !state.signedOut
}

/**
 * Whether a `changed` event is asked after. Another device's save always. This device's - one browser is one device,
 * so another window of it too - unless it is this PAGE's own: a save of this page's still out (its poke may come
 * before its answer), or the rev this page last saved or took. One that doesn't read is asked after: all it costs is
 * asking.
 */
export function pokeAsks(data: unknown, device: string, lastRev: number | null, flying: number): boolean {
  let poke: unknown
  try {
    poke = JSON.parse(String(data))
  } catch {
    return true
  }
  if (typeof poke !== 'object' || poke === null) return true
  const { device: from, rev } = poke as { device?: unknown; rev?: unknown }
  if (from !== device) return true
  return flying === 0 && rev !== lastRev
}

/** How long after the `refusals`-th answer in a row that wasn't the stream it is asked for again. */
export function retryAfter(refusals: number): number {
  return Math.min(LIVE_RETRY_MOST_MS, LIVE_RETRY_MS * 2 ** Math.max(0, Math.min(refusals, 16) - 1))
}
