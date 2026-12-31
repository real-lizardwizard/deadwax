import { useEffect, useMemo } from 'preact/hooks'

import { ApiError, currentSession } from '../api/http'
import { latestOnly } from '../lib/latest'
import { LIVE_RETRY_MS, LIVE_SETTLE_MS, listensLive, type Listening, pokeAsks, retryAfter } from '../lib/liveQueue'
import { current } from '../lib/playQueue'
import {
  BEACON_MAX, DEADWAX_CLIENT, RESUME_AT_WAIT_MS, RESUME_FOCUS_GRACE_MS, RESUME_FULL_WAIT_MS, RESUME_RECHECK_MS, changedSince,
  deviceLabel, pickedUpWords, resumed, saveDue, toSave, utf8Length, type QueueAnswer, type SaveBaseline, type SaveClock,
  type SaveTrigger,
} from '../lib/resume'
import type { UpNextQueue } from '../lib/upNext'
import {
  album, playedAlbum, queueChangesUrl, rememberAdded, resumeQueue, saveQueue, saveQueueAt, type SavedQueue, type Song,
} from '../player/api'
import { deckMeansToPlay } from '../player/deckIntent'
import { continuing } from '../player/historyOutbox'
import type { Player } from '../player/usePlayer'
import { readPlayerDevice, readPlayerNormalization } from '../state/persisted'
import { sayPins } from './usePins'
import { shuffledTrack } from './useShuffleFeed'

/** What of the player this reads - and its one action, restoreQueue. */
export type ResumePlayer = Pick<Player, 'queue' | 'playing' | 'position' | 'onPosition' | 'restoreQueue'>

/** A wait's few ms over its rule, so the wall clock it is judged by has always passed it. */
const MARGIN_MS = 50
/** The triggers held while a request was out, asked again in this order once it is answered: a pause's (or a 409's)
 *  at once, then a wait's, then the 30 s count's - each by its own rule, so a save already made isn't made twice. */
const OWED_ORDER: readonly SaveTrigger[] = ['pause', 'wait', 'position']

/**
 * Resume what was playing (2.0.0-player.64), the page's half: called ONCE, in App, after useShuffleFeed - see
 * lib/resume.ts for the rules it acts on, and notes/app.md "Resume what was playing".
 *
 * PUTTING BACK. Once the app is drawn (with logins on, after the sign-in), with the player's queue empty, it asks
 * deadwax for the person's play queue (GET /deadwax/navidrome/queue) and puts back what resumed() makes of it with
 * player.restoreQueue - paused, at the second it stopped, nothing loaded or fetched: the next play starts it, in its
 * tap. The answer is used only while the queue is still the one it was asked for (a tap meanwhile wins) and nothing
 * plays. Coming back to the front (visible, pageshow, and a window's focus RESUME_FOCUS_GRACE_MS after it, so the click
 * that focused it lands first - at most every RESUME_RECHECK_MS, never while playing) it
 * asks again: an empty queue, or one put back and untouched since, takes what is newer; a queue paused after playing
 * here takes only what another device of deadwax's or another app saved since this page last did, and only with
 * logins on (with them off everyone shares one queue, and a paused player never takes somebody else's); with changes
 * not yet saved it saves them instead, and asks nothing. The notice says where it came from, once ("Picked up from
 * your Mac") - a queue put back and untouched, taken again from the same place with the same songs (the phone playing
 * on), says nothing again; the song's album is asked once and remembered for Info, if that song still shows, and not
 * asked again while it is in hand.
 *
 * SAVING follows this page's own playing - a queue merely put back is the baseline, so opening the app writes nothing:
 * a FULL save (POST /queue - the window's ids, the index, the second, the snapshot) when the songs or Up Next changed,
 * RESUME_FULL_WAIT_MS after the last change; a POSITION save (POST /queue/at, against the full save's ids_rev) at a
 * song change RESUME_AT_WAIT_MS after, at a pause at once, every RESUME_EVERY_S of playing counted by the player's own
 * position updates (not a timer: a locked phone's timers may sleep while 'timeupdate' still comes), and after a scrub
 * while paused; and whatever is due as the page goes away (hidden, pagehide) - a position save by sendBeacon, a full
 * one `keepalive` while its body's bytes, with the other keepalive saves still out, fit BEACON_MAX. One request at a time (a save due meanwhile waits for it); a failure
 * is tried again at the next trigger, at most every 30 s; a 409 (another device replaced the ids) a full save now; a
 * 401 stops saving until someone signs in again; an answer of no rev (the break-glass admin, who keeps no queue) for
 * good. Neither ask needs a secure page.
 *
 * It calls nothing of the player but restoreQueue (ui/test/app-rules.sim.cjs): nothing here plays.
 */
export function useResume(player: ResumePlayer): void {
  const resume = useMemo(createResume, [])
  //? the render's queue and play state, kept as they are drawn - a render comes reliably after every change, where an
  //? effect waits for the next frame, which a locked phone may not draw. Bookkeeping only: what it asks for is sent
  //? after this render, never during it
  resume.render(player)
  useEffect(() => resume.mount(), [])
}

export interface Resume {
  render(player: ResumePlayer): void
  mount(): () => void
}

const sameIds = (queue: UpNextQueue, ids: readonly string[]) => queue.tracks.length === ids.length && queue.tracks.every((track, i) => track.id === ids[i])

/** What an answer was, to tell a newer one from the one taken last. */
function signature(answer: QueueAnswer<Song>): string {
  if (answer.kept) return `kept:${answer.kept.rev}`
  return `${answer.changed_by}|${answer.index}|${answer.position}|${answer.tracks.map((song) => song.id).join(',')}`
}

export function createResume(): Resume {
  const device = readPlayerDevice()
  const label = deviceLabel(typeof navigator !== 'undefined' ? navigator.userAgent ?? '' : '',
    typeof navigator !== 'undefined' ? navigator.maxTouchPoints ?? 0 : 0)
  let player: ResumePlayer | null = null
  //? the queue and play state as last drawn (render() compares the next drawing with them)
  let queue: UpNextQueue | null = null
  let playing = false
  const clock: SaveClock = { saved: null, idsRev: null, countFrom: null, changedAt: null, failedAt: null }
  //? the rev this page last saved, or took; whether the queue is everyone's (logins off), as deadwax last said
  let lastRev: number | null = null
  let shared: boolean | null = null
  //? a queue put back, while nothing has been done to it
  let parked: { queue: UpNextQueue; position: number } | null = null
  //? what was put back last; when deadwax was last asked
  let taken: string | null = null
  let askedAt = -Infinity
  let flying = 0
  //? the bytes of keepalive saves still out - the browser's 64 KiB is for all of them together
  let keepaliveOut = 0
  //? where the notice last said a queue came from, and that queue's songs
  let said: { from: string; ids: string } | null = null
  //? what came while a request was out, asked again once it is answered - the most pressing first
  const owed = new Set<SaveTrigger>()
  //? deadwax keeps no queue for whoever this is (the break-glass admin); a 401 under this session
  let off = false
  let signedOutUnder: number | null = null
  let fullWait: ReturnType<typeof setTimeout> | undefined
  let atWait: ReturnType<typeof setTimeout> | undefined
  let focusWait: ReturnType<typeof setTimeout> | undefined
  const asks = latestOnly()
  const albums = latestOnly()
  //? (3.0.30) live pick-up: the stream that says another device saved the queue, held only while a poke could
  //? change anything (lib/liveQueue.ts listensLive) - and whether deadwax refused it, until there is reason to ask again
  let stream: EventSource | null = null
  //? the wait before it is asked for (LIVE_SETTLE_MS); answers in a row that weren't the stream, and the wait before
  //? it is asked for again
  let openWait: ReturnType<typeof setTimeout> | undefined
  let refusals = 0
  let retryWait: ReturnType<typeof setTimeout> | undefined

  const later = (work: () => void) => {
    void Promise.resolve().then(work)
  }

  function wait(kind: 'full' | 'at') {
    if (kind === 'full') {
      clearTimeout(fullWait)
      fullWait = setTimeout(() => consider('wait'), RESUME_FULL_WAIT_MS + MARGIN_MS)
    } else {
      clearTimeout(atWait)
      atWait = setTimeout(() => consider('wait'), RESUME_AT_WAIT_MS + MARGIN_MS)
    }
  }

  function consider(trigger: SaveTrigger) {
    if (off || !player || !queue) return
    if (signedOutUnder !== null) {
      if (currentSession() === signedOutUnder) return
      signedOutUnder = null
    }
    const position = player.position()
    const now = Date.now()
    const due = saveDue(clock, queue, position, playing, now, trigger)
    if (!due) return
    //? one at a time - but the page going away sends what it must at once
    if (flying > 0 && trigger !== 'hidden') {
      owed.add(trigger)
      return
    }
    send(due, queue, position, trigger === 'hidden', now)
  }

  function answered(baseline: SaveBaseline, answer: SavedQueue | null, sentAt: number, full: boolean) {
    if (answer && answer.rev === null) {
      off = true
      listen()
      return
    }
    clock.saved = baseline
    clock.failedAt = null
    clock.countFrom = sentAt
    if (answer) {
      lastRev = answer.rev
      if (full) clock.idsRev = answer.ids_rev
    }
  }

  function refused(error: unknown, position: boolean) {
    if (error instanceof ApiError && error.status === 401) {
      signedOutUnder = currentSession()
      listen()
      return
    }
    //? (a position save) the ids changed elsewhere, or aren't the ones kept: saved in full, now
    if (position && error instanceof ApiError && (error.status === 409 || error.status === 422)) {
      clock.idsRev = null
      owed.add('pause')
      return
    }
    clock.failedAt = Date.now()
  }

  function settled() {
    flying -= 1
    if (flying > 0 || owed.size === 0) return
    const triggers = OWED_ORDER.filter((trigger) => owed.has(trigger))
    owed.clear()
    for (const trigger of triggers) {
      consider(trigger)
      if (flying > 0) return
    }
  }

  function send(kind: 'full' | 'at', sending: UpNextQueue, position: number, leaving: boolean, now: number) {
    const shown = { tracks: sending.tracks, upNext: sending.upNext, index: sending.index, position }
    if (kind === 'at' && clock.saved && clock.idsRev !== null) {
      const { start, count } = clock.saved
      const body = { ids_rev: clock.idsRev, index: sending.index - start, position, device, label }
      if (leaving) {
        //? nobody waits for a beacon's answer: taken as saved, so pagehide after hidden sends nothing again
        void saveQueueAt(body, true)
        answered({ ...shown, start, count }, null, now, false)
        return
      }
      flying += 1
      saveQueueAt(body).then((answer) => answered({ ...shown, start, count }, answer, now, false), (error) => refused(error, true))
        .finally(settled)
      return
    }
    const made = toSave(sending, position)
    const body = { ids: made.ids, index: made.index, position, device, label, snapshot: made.snapshot }
    //? bytes, not characters: a title in Japanese is three of them a character, and a keepalive over the browser's
    //? budget is refused outright - sent as an ordinary request instead, which may still get out
    const bytes = leaving ? utf8Length(JSON.stringify(body)) : 0
    const keepalive = leaving && keepaliveOut + bytes <= BEACON_MAX
    if (keepalive) keepaliveOut += bytes
    flying += 1
    saveQueue(body, keepalive).then((answer) => answered({ ...shown, start: made.start, count: made.ids.length }, answer, now, true),
      (error) => refused(error, false)).finally(() => {
      if (keepalive) keepaliveOut -= bytes
      settled()
    })
  }

  /** Whether deadwax holds a queue saved since this page's last save, by another of the person's devices or apps. */
  function newer(answer: QueueAnswer<Song>): boolean {
    if (answer.kept) return answer.kept.device !== device && answer.kept.rev > (lastRev ?? 0)
    return answer.changed_by !== '' && answer.changed_by !== DEADWAX_CLIENT
  }

  function take(answer: QueueAnswer<Song>, why: 'open' | 'front') {
    if (!player || !queue) return
    //? (2.1.15 review) the queue this page holds: a snapshot of it saved without an id (the iPhone app before its port)
    //? keeps the page's, so the songs played here in it aren't drawn again among the older plays
    const back = resumed(answer, answer.tracks.map(shuffledTrack), readPlayerNormalization(), device, queue)
    if (!back) return
    const sign = signature(answer)
    const untouched = parked !== null && parked.queue === queue
    if (why === 'front') {
      if (sign === taken) return
      if (current(queue) && !untouched && (answer.shared || !newer(answer))) return
    }
    const put = player.restoreQueue(back.queue, back.position)
    if (!put) return
    taken = sign
    const position = player.position()
    parked = { queue: put, position }
    //? (2.1.15) deadwax's own queue put back mid-song: that song began before - its start kept then, here or on the
    //? phone - so playing it on from here is no new start (player/historyOutbox.ts). Another app's, or at 0 s, is one.
    //? Meant: while the iPhone app keeps no history (before its port), a song it began and this page plays on is in
    //? nobody's - recording it here would draw it twice once the phone records its own
    continuing(answer.kept && position > 0 ? put : null)
    clock.saved = { tracks: put.tracks, upNext: put.upNext, index: put.index, position, start: 0, count: put.tracks.length }
    //? a position save is made against deadwax's ids only while the queue put back is exactly them
    clock.idsRev = answer.kept && back.exact && sameIds(put, answer.kept.ids) ? answer.kept.ids_rev : null
    clock.changedAt = null
    clock.failedAt = null
    clock.countFrom = null
    if (answer.kept) lastRev = answer.kept.rev
    clearTimeout(fullWait)
    clearTimeout(atWait)
    //? said once: a queue put back and untouched, taken again from where the notice said with the same songs - the
    //? other device playing on in them - is the same pick-up, its second moved
    const from = back.from ? JSON.stringify(back.from) : null
    //? (3.0.31) the songs as they were saved, not as restoreQueue fitted them to this device's Repeat: fitted to
    //? Repeat One they are the one song, so every song the other device moved to read as other songs, said again
    const songs = back.queue.tracks.map((track) => track.id).join(',')
    const again = why === 'front' && untouched && said !== null && said.from === from && said.ids === songs
    const words = again ? null : pickedUpWords(back.from, answer.shared)
    if (words) sayPins(words)
    said = from === null ? null : { from, ids: songs }
    //? the song's album, as a tap would have had it in hand - for Info, the turntable's disc art and Go to album -
    //? unless it is in hand already
    const song = current(put)
    if (song?.albumId && !playedAlbum(song.albumId)) {
      const request = albums.begin()
      album(song.albumId, request.signal).then((found) => {
        if (request.current() && queue && current(queue)?.id === song.id) rememberAdded([found], queue.tracks)
      }, () => {})
    }
  }

  function ask(why: 'open' | 'front') {
    const asked = queue
    askedAt = Date.now()
    const request = asks.begin()
    resumeQueue(request.signal).then((answer) => {
      if (!request.current()) return
      shared = answer.shared
      listen()
      //? a tap since wins: the queue has changed, or music plays
      if (queue !== asked || playing || deckMeansToPlay()) return
      take(answer, why)
    }, () => {
      //? Navidrome or deadwax not answering: nothing put back - asked again when the app comes back to the front
    })
  }

  function front() {
    //? (3.0.31) a record the turntable took from playing is playing still: it plays again as the hand lets go
    if (!player || !queue || playing || deckMeansToPlay()) return
    if (Date.now() - askedAt < RESUME_RECHECK_MS) return
    if (current(queue) && changedSince(clock.saved, queue, player.position()) !== null) {
      consider('pause')
      return
    }
    const untouched = parked !== null && parked.queue === queue
    //? logins off: a paused player never takes somebody else's queue - nothing to ask for
    if (current(queue) && !untouched && shared === true) return
    ask('front')
  }

  /**
   * (3.0.30) The stream asked for, or closed, as listensLive() says - called at every change of what it reads.
   * Closed at once; asked for only once the page has wanted it for LIVE_SETTLE_MS.
   *
   * A save heard of that wasn't this page's own is front() at once, its 15 s spacing aside: every rule about what is
   * taken is front()'s and take()'s, as on coming back to the front. And each time the stream OPENS, one front() - a
   * save may have gone by while nothing listened: its first opening with the spacing aside (the settle), an opening
   * again after a drop under it.
   */
  function listen() {
    const state = listening()
    if (!listensLive(state)) {
      clearTimeout(openWait)
      openWait = undefined
      clearTimeout(retryWait)
      retryWait = undefined
      refusals = 0
      stream?.close()
      stream = null
      //? signed out, and nothing else in the way: looked at again now and then - signing in again is nothing this
      //? hook hears of. A timer alone; nothing is asked of deadwax until there is another session
      if (state.signedOut && listensLive({ ...state, signedOut: false })) retryWait = setTimeout(again, LIVE_RETRY_MS)
      return
    }
    if (stream || openWait !== undefined || retryWait !== undefined) return
    openWait = setTimeout(openStream, LIVE_SETTLE_MS)
  }

  function listening(): Listening {
    return {
      canStream: typeof EventSource !== 'undefined' && typeof document !== 'undefined',
      ready: player !== null && queue !== null,
      playing: playing || deckMeansToPlay(),
      visible: typeof document !== 'undefined' && document.visibilityState !== 'hidden',
      shared,
      off,
      signedOut: signedOutUnder !== null && currentSession() === signedOutUnder,
    }
  }

  function again() {
    retryWait = undefined
    listen()
  }

  function openStream() {
    openWait = undefined
    if (stream || !listensLive(listening())) return
    const made = new EventSource(queueChangesUrl())
    made.addEventListener('changed', (event) => {
      if (stream !== made || !pokeAsks((event as MessageEvent).data, device, lastRev, flying)) return
      askedAt = -Infinity
      front()
    })
    let opened = false
    made.onopen = () => {
      if (stream !== made) return
      refusals = 0
      //? (3.0.31) the first opening sets the 15 s aside, as a poke does: a save made between the page's last ask
      //? and now - a pause on the other device, which then saves nothing more - would else never be seen. An
      //? opening again after a drop stays under it, so a proxy that opens and ends the stream costs an ask every
      //? 15 s at most
      if (!opened) askedAt = -Infinity
      opened = true
      front()
    }
    made.onerror = () => {
      //? after a network error EventSource tries again by itself. An answer that isn't the stream (a 401, a 429, a
      //? proxy's 502 while deadwax restarts) closes it for good: asked for again later, each wait twice the last
      if (stream !== made || made.readyState !== EventSource.CLOSED) return
      stream = null
      refusals += 1
      clearTimeout(retryWait)
      retryWait = setTimeout(again, retryAfter(refusals))
    }
    stream = made
  }

  function onPosition(seconds: number) {
    if (parked && Math.abs(seconds - parked.position) > 0.5) parked = null
    later(() => {
      if (!player) return
      if (playing) consider('position')
      else if (clock.saved && Math.abs(player.position() - clock.saved.position) > 1) wait('at')
    })
  }

  return {
    render(next: ResumePlayer) {
      player = next
      const was = queue
      const wasPlaying = playing
      queue = next.queue
      playing = next.playing
      if (was === null) return
      if (parked && (queue !== parked.queue || playing)) parked = null
      if (queue !== was) {
        clock.changedAt = Date.now()
        //? the wait is chosen against what was last SAVED, not the last drawing: an edit not yet saved, then a song
        //? change inside its 2 s, is still a change of the songs - its full wait armed again from now, or (paused, no
        //? position updates to ask) nothing would save it until the page went away or came back
        wait(changedSince(clock.saved, queue, next.position()) === 'songs' ? 'full' : 'at')
      }
      if (playing && !wasPlaying) clock.countFrom = Date.now()
      if (!playing && wasPlaying) later(() => consider('pause'))
      if (playing !== wasPlaying) later(listen)
    },
    mount() {
      const visibility = () => {
        if (document.visibilityState === 'hidden') consider('hidden')
        else front()
        listen()
      }
      const leaving = () => consider('hidden')
      //? the click that focused the window lands before anything is asked - see RESUME_FOCUS_GRACE_MS
      const focused = () => {
        clearTimeout(focusWait)
        focusWait = setTimeout(front, RESUME_FOCUS_GRACE_MS)
      }
      document.addEventListener('visibilitychange', visibility)
      globalThis.addEventListener('pageshow', front)
      globalThis.addEventListener('focus', focused)
      globalThis.addEventListener('pagehide', leaving)
      const unsubscribe = player ? player.onPosition(onPosition) : () => {}
      if (queue && !current(queue)) ask('open')
      listen()
      return () => {
        document.removeEventListener('visibilitychange', visibility)
        globalThis.removeEventListener('pageshow', front)
        globalThis.removeEventListener('focus', focused)
        globalThis.removeEventListener('pagehide', leaving)
        unsubscribe()
        clearTimeout(fullWait)
        clearTimeout(atWait)
        clearTimeout(focusWait)
        asks.supersede()
        albums.supersede()
        clearTimeout(openWait)
        clearTimeout(retryWait)
        openWait = undefined
        retryWait = undefined
        stream?.close()
        stream = null
      }
    },
  }
}
