/**
 * Whether the turntable has the song paused only for now (3.0.31): a hand on a record that was playing, or its run
 * back to speed - the deck plays it again by itself when the hand lets go. To the listener that song is playing, so
 * whatever must never happen to a playing queue must not happen then either: app/useResume.ts asks this before it
 * listens for, asks after or puts back another device's queue (a queue put back under the finger would be what
 * the deck then played).
 *
 * The turntable says how to find out while it is drawn (Turntable.tsx); with none drawn, no.
 */

let asks: (() => boolean) | null = null

/** The turntable's own answer, while one is drawn - null as it goes. */
export function watchDeck(next: (() => boolean) | null): void {
  asks = next
}

export function deckMeansToPlay(): boolean {
  try {
    return asks?.() ?? false
  } catch {
    return false
  }
}
