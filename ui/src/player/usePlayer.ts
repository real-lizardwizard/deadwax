/**
 * Playing: one audio element, the queue, and the lock screen.
 *
 * Three things here are specific to iPhones and each is load-bearing:
 *
 *  - ONE audio element for the life of the page, never replaced. iOS lets a page play audio only
 *    from a tap, and it is the ELEMENT a tap unlocks - so moving to the next song while the phone
 *    is locked works by giving the same element a new source. A fresh element for each song would
 *    have been started by nobody, and could be refused.
 *  - play() is called in the same turn as the tap that asked for it, never after an await. A
 *    promise in between loses the tap.
 *  - The lock screen's controls come from the Media Session API, and iOS shows EITHER track
 *    buttons or 10-second skip buttons: setting a seekforward/seekbackward handler replaces
 *    previous and next. So those two are deliberately never set.
 *
 * And one that matters most there: a song that won't play must not stop the queue. A failure is
 * tried once more and then passed over for the next song (afterFailure() in lib/playQueue), on
 * the same element, so a dropped connection or a missing file doesn't end the music in a pocket.
 *
 * The gapless switch (off by default, lib/gapless) is the one exception to the first rule, and it
 * keeps to the reason for it: a SECOND element, put through load() in the same tap that first
 * plays so that iOS unlocks it too, holds the next song muted and ready, and a song ending starts
 * it from the 'ended' handler. The two then swap roles, so there are only ever two elements, both
 * unlocked by a tap. Every rule above goes by whichever element is playing - `live()` - and events
 * from the other one are dropped (routeEvent()). When the standby can't take the song, the song
 * goes on the element that was playing, exactly as with the switch off; and with it off there is
 * one element, as there always was.
 *
 * With the switch on, FLAC songs play differently again: one continuous MediaSource stream on the
 * element playing (player/streamSource.ts), songs appended back to back, so a song change is the
 * timeline running on rather than anything starting. Everything here then goes by where the current
 * song sits in the stream - songStart(), songPosition(), songLength() - and a song change is seen in
 * 'timeupdate' when the clock crosses into the next song (crossInto()). A stream starts only from a
 * tap or a lock-screen command; whatever it can't play (a song that isn't FLAC, a failure, AirPlay)
 * goes the ways above, and the stream is left for it at the position it had reached (leaveStream()).
 *
 * The "Maximum quality" setting (per device, 48 kHz unless set to "Original") decides which address
 * a hi-res FLAC is asked for at: resampled by deadwax to 48 or 44.1 kHz, still lossless and so able
 * to join a stream, or as it is. resamples() in lib/streamWrap is the one rule; everything here asks
 * it through addressOf() and streamable(). A stream keeps the setting it started with - its songs'
 * addresses can't change under it - and the next song started or got ready uses the new one.
 *
 * The speed (2.0.0-player.39, lib/playSpeed): 0.25x to 2x, a record deck's pitch - the song's own
 * playbackRate with pitch preservation off, so faster is higher and slower lower. It is the PLAYER's,
 * kept on the device, and every element the engine plays on carries it: set as the element's
 * playbackRate AND its defaultPlaybackRate - a load puts playbackRate back to the default (the media
 * element load algorithm's step 7: WebKit HTMLMediaElement.cpp:1733, Chromium
 * html_media_element.cc:1243), so a new song, a reload, a stream attached and the standby's preload all
 * keep it - and put on the element again just before every play() (applySpeed()), a handover's standby
 * included. At 1x nothing is touched: pitch preservation is let go only while the speed isn't 1, since
 * Chromium resamples whenever it is off, even at 1x (AudioRendererAlgorithm::ChooseBufferMode,
 * audio_renderer_algorithm.cc:341-361, read at main on 2026-10-08), where with it on 1x is a straight
 * copy. The lock screen is told the rate with the position, and the song's own pace is measured against
 * the page's clock for Info > Debug (speedReading()), so a browser that doesn't play the speed it was
 * given says so there.
 *
 * The position changes several times a second, so it is not React state - rendering the whole
 * player four times a second to move one bar would be waste. Whatever shows it subscribes with
 * usePosition() below, and only that re-renders. From a seek until the element says it has landed,
 * what it hears is the seek's target (reportedPosition() in lib/scrub), so the bar never goes back
 * to where the song was while the seek is on its way. ui/test/player.sim.cjs drives this file
 * through a fake DOM - the seek wiring, the readout across song changes, a gapless handover.
 */

import { useEffect, useMemo, useState } from 'preact/hooks'

import {
  PRELOAD_DELAY_MS, activeAfter, afterPlaybackFailure, clockStep, handoverDecision, memoryPlan, overMemoryMax,
  airplayShown, routeEvent, standbyPlan, startChange, streamReading, withReading, type Change, type ClockUpdate,
  type ElementSlot, type GapReading, type HandoverDecision, type Standby,
} from '../lib/gapless'
import {
  EMPTY_QUEUE, LOAD_RETRY_DELAY_MS, MEDIA_ERR_DECODE, NEW_LISTEN, afterFailure, current, listenHeard, listenStarted,
  listenedStep, nextIndex, type PlayQueue, type QueueTrack,
} from '../lib/playQueue'
import { NAVIDROME_ASK_MS, NAVIDROME_DOWN, asksFirst, navidromeDown } from '../lib/navidromeAsk'
import { clampSpeed, paceOf, paceStep, pitchHeldAt, pitchSwitch, type PaceSample, type PitchSwitch, type SpeedReading } from '../lib/playSpeed'
import { levels, unlevelled } from '../lib/loudness'
import { reportedPosition, seekStep, type PendingSeek, type SeekEvent, type SeekReading } from '../lib/scrub'
import { ENGINE_OFF_MS, joinStallMs, knownFormatOut, splitAcrossJoin, streamable as mayStream, type RunSong } from '../lib/streamPlan'
import {
  asksForMp4, isFlac, resampledFrom, resamples, wrappedAs, wrapsFlac, type MaxRate, type Wrapped,
} from '../lib/streamWrap'
import {
  TOP_UP_HEARD_S, backward, broughtBack, jumpedTo, movedKey, onward, pastCopies, startUpNext, toppedUp, wentBack, withLast, withMore,
  withNext, withRepeat, withShuffle, withoutAdded, withoutKey, type Brought, type Paged, type Repeat, type UpNextQueue,
} from '../lib/upNext'
import {
  readPlayerGapless, readPlayerMaxRate, readPlayerRepeat, readPlayerSpeed, writePlayerGapless, writePlayerMaxRate, writePlayerRepeat,
  writePlayerSpeed,
} from '../state/persisted'
import { coverUrl, fragmentedUrl, navidromeStatus, scrobble, started, streamFormat, streamUrl } from './api'
import { StreamSource, mediaSourceEngine, type StreamEvents, type StreamFailure } from './streamSource'

export interface Player {
  /** (2.0.0-player.57) the queue, with Up Next's account of it - lib/upNext.ts reads it, the engine carries it */
  queue: UpNextQueue
  track: QueueTrack | null
  playing: boolean
  buffering: boolean
  /** seconds; the element's own once it knows it, the tags' until then */
  duration: number
  error: string | null
  /** whether an AirPlay device is on the network - the button shows only then */
  airplay: boolean
  /** whether the gapless switch is on - see lib/gapless */
  gapless: boolean
  /** the "Maximum quality" setting: hi-res songs resampled to 48 kHz or 44.1 kHz, or sent as they are */
  maxRate: MaxRate
  /** the last few song changes, timed from one song's end to the next one's clock running, newest first */
  gaps: GapReading[]
  /** the last seek the listener made, and where its song's end says it landed - see SeekReading */
  lastSeek: SeekReading | null
  /** how the song playing came when it was asked for as FLAC in an MP4, for the readout; null when
   *  it wasn't (every song, outside Safari) - see lib/streamWrap */
  wrapped: Wrapped | null
  /** `start` null with shuffle: no song in particular - see startQueue(). `paged` (2.0.0-player.57, Part B): the
   *  songs are the first page of a whole library's shuffle (lib/upNext's Paged), fed the rest by extendQueue */
  playTracks(tracks: QueueTrack[], start: number | null, shuffle?: boolean, paged?: Paged): void
  toggle(): void
  next(): void
  previous(): void
  seek(seconds: number): void
  showAirPlay(): void
  /** the switch - a tap, which is also what unlocks the second element */
  setGapless(on: boolean): void
  /** the setting, kept on this device; from the next song started or got ready - a stream playing
   *  carries on as it began */
  setMaxRate(rate: MaxRate): void
  /** the element's position, and a way to hear about it changing - see usePosition() */
  position(): number
  onPosition(listener: (seconds: number) => void): () => void
  /** the speed, 0.25 to 2 (2.0.0-player.39) - the player's, kept on this device - and a way to hear
   *  about it changing: not React state, so a fader moving it re-renders only what shows it (useSpeed) */
  speed(): number
  onSpeed(listener: (speed: number) => void): () => void
  /** a new speed - from the fader (player/SpeedFader.tsx) or the chip (player/SpeedChip.tsx), which
   *  ui/test/app-rules.sim.cjs allows it; held to the range, in hundredths */
  setSpeed(speed: number): void
  /** what the element playing does with the speed, for Info > Debug */
  speedReading(): SpeedReading
  /** (2.0.0-player.57) whether the queue playing is shuffled - the queue's, never kept on the device; false
   *  with nothing queued */
  shuffle: boolean
  /** Repeat: 'off', 'all' (the list again from the top), 'one' (this song again) - kept on the device */
  repeat: Repeat
  /** shuffle the songs of the list not yet heard this time round (on), or go back to its own order from the
   *  song playing's place in it (off); the song playing goes on (no new source, no seek), songs added keep
   *  their order */
  setShuffle(on: boolean): void
  setRepeat(mode: Repeat): void
  /** Play Next: these songs straight after the song playing (after Repeat One's copies). Play Last: after
   *  the songs already added, still before the rest of the list. With nothing playing - nothing queued, or
   *  a queue that has played out - either plays them from the first, as playTracks(tracks, 0) - so both are
   *  called in the tap, songs in hand (the gesture rule). True when it started the music. */
  playNext(tracks: QueueTrack[]): boolean
  playLast(tracks: QueueTrack[]): boolean
  /** a row of Up Next or History, by key: it plays now (even from pause) - lib/upNext jumpedTo: the rows it passes stay
   *  behind it; (2.1.18) History's rolls back to it, everything after it to come again. Or the older rows of the play
   *  history from the one tapped down to History's (lib/upNext broughtBack), brought back ahead of them, the first
   *  playing - their songs through queued(), in the tap; `floor` the key of the first entry Up Next drew then (the
   *  rows were read against it: lib/upNext broughtBack) */
  jumpTo(to: number | readonly Brought[], floor?: number): void
  /** a row of Up Next to place `to` of its own group; one out of Up Next; every song added out (Clear) */
  moveInQueue(key: number, to: number): void
  removeFromQueue(key: number): void
  clearPlayingNext(): void
  /** (Part B) the library's shuffle's feed: its next page (`token` the shuffle it is for), or with `next` a
   *  fresh order - app/useShuffleFeed.ts */
  extendQueue(token: string, tracks: QueueTrack[], next?: Paged): void
  /** (2.0.0-player.64) Resume what was playing: puts a queue back PAUSED - its song shown at `position` (held to the
   *  song), nothing loaded, nothing fetched, nothing played - and the next play starts it from there, in its tap
   *  (resume()). Hands back the queue it put back, fitted to this device's Repeat, or null when it refuses: while the
   *  listener means music to play, the element plays, or a retry is pending. Over a paused queue it lets go of what
   *  the elements hold first. Not a playback action - it may be called after an await. The ONE caller:
   *  app/useResume.ts. */
  restoreQueue(queue: UpNextQueue, position: number): UpNextQueue | null
}

/** Safari's AirPlay additions to the media element, which the DOM types don't carry. */
interface AirPlayAudio extends HTMLAudioElement {
  webkitShowPlaybackTargetPicker?: () => void
  webkitCurrentPlaybackTargetIsWireless?: boolean
}

/** Pitch preservation by the names browsers have given it (lib/playSpeed's pitchSwitch) - the DOM
 *  types carry only the standard one. */
type PitchAudio = HTMLAudioElement & { [name in PitchSwitch]?: boolean }

interface AvailabilityEvent extends Event {
  availability?: string
}

function describeMediaError(error: MediaError | null): string {
  switch (error?.code) {
    case 2: // MEDIA_ERR_NETWORK
      return 'The connection dropped while this song was loading'
    case 3: // MEDIA_ERR_DECODE
      return "This device couldn't play this song's audio"
    case 4: // MEDIA_ERR_SRC_NOT_SUPPORTED - also what a failed request looks like from here
      return "Couldn't play this song - it didn't come as audio this device can play"
    default:
      return "Couldn't play this song"
  }
}

/** How long "Skipped ..." stands where the artist's name goes before the next song's own returns. */
const SKIP_NOTICE_MS = 5000

/** The next song's resampled copy, asked for ahead of its turn - see warmSoon(). */
interface Warm {
  address: string
  /** the wait before it is asked for */
  timer: ReturnType<typeof setTimeout> | undefined
  /** its two bytes on their way - deadwax makes the copy while someone waits for it */
  controller: AbortController | null
  /** deadwax has answered: the copy is made (or it said why not) */
  done: boolean
}

/** HTMLMediaElement.HAVE_METADATA: the element knows the song's length, and a seek moves it. */
const HAVE_METADATA = 1

/** Why the song before this one was passed over, named - the line is shown under the NEXT song. */
function skipNotice(title: string, error: MediaError | null): string {
  return error?.code === MEDIA_ERR_DECODE
    ? `Skipped "${title}" - this device couldn't play its audio`
    : `Skipped "${title}" - it wouldn't play`
}

function createAudio(): AirPlayAudio {
  const audio: AirPlayAudio = document.createElement('audio')
  audio.preload = 'auto'
  //? what offers this element to AirPlay speakers at all
  audio.setAttribute('x-webkit-airplay', 'allow')
  document.body.appendChild(audio)
  return audio
}

const session = (): MediaSession | null => ('mediaSession' in navigator ? navigator.mediaSession : null)

export function usePlayer(): Player {
  const [queue, setQueue] = useState<UpNextQueue>(EMPTY_QUEUE)
  const [playing, setPlaying] = useState(false)
  const [buffering, setBuffering] = useState(false)
  const [duration, setDuration] = useState(0)
  const [error, setError] = useState<string | null>(null)
  const [airplay, setAirplay] = useState(false)
  const [gapless, setGaplessShown] = useState(readPlayerGapless)
  const [maxRate, setMaxRateShown] = useState(readPlayerMaxRate)
  const [gaps, setGaps] = useState<GapReading[]>([])
  const [lastSeek, setLastSeek] = useState<SeekReading | null>(null)
  const [wrapped, setWrapped] = useState<Wrapped | null>(null)
  //? Repeat (2.0.0-player.57), kept on the device like Gapless
  const [repeat, setRepeatShown] = useState(readPlayerRepeat)

  //? Everything the element's events and the lock screen's handlers read. They are set up once,
  //? so they read these rather than closing over a render's state.
  const engine = useMemo(() => {
    //? the page's element, and - once the gapless switch has been on - the second one
    const elements: AirPlayAudio[] = [createAudio()]
    const listeners = new Set<(seconds: number) => void>()
    const speedListeners = new Set<(speed: number) => void>()
    const state = {
      //? (2.0.0-player.57) with Up Next's account of it, which every { ...queue, index } carries
      queue: EMPTY_QUEUE as UpNextQueue,
      //? (2.0.0-player.64) a queue put back paused (restoreQueue): where in its song it stands, with nothing loaded -
      //? let go of by the next song loaded (load()), the put-back one included (resume())
      parked: null as { position: number } | null,
      //? Repeat, kept on the device; an Up Next change held for the next 'timeupdate' (edit()); and a count
      //? of every move of the queue's song, by which a refused handover knows the queue hasn't moved since
      repeat: readPlayerRepeat(),
      heldEdit: null as ((queue: UpNextQueue) => UpNextQueue) | null,
      moves: 0,
      //? Whether the listener means the music to be playing: set by anything that plays, cleared
      //? by a pause - asked for, or one nobody asked for, like a call coming in - and by the end
      //? of the queue. NOT audio.paused: a song that fails leaves the element paused while the
      //? listener still means it to play, and what follows - trying it again, moving on, and
      //? whether "next" plays - goes by what they meant, not by what the element is doing.
      intendsToPlay: false,
      //? this hearing of the song, for counting it as played - see Listen in lib/playQueue
      listen: NEW_LISTEN,
      //? for measuring what was heard: the last position seen and when (performance clock, ms),
      //? and whether the element sought since - see listenedStep()
      lastPosition: 0,
      lastAt: 0,
      seeked: false,
      //? a song that failed: whether it has been asked for again since it was loaded, the ask
      //? waiting to go, and where to pick up once it has loaded (0 for the top)
      retried: false,
      retryTimer: undefined as ReturnType<typeof setTimeout> | undefined,
      resumeAt: 0,
      //? which of `elements` is playing - always 0 with the switch never on
      active: 0 as ElementSlot,
      gapless: readPlayerGapless(),
      //? the "Maximum quality" setting, for every address asked from here on
      maxRate: readPlayerMaxRate(),
      //? the speed (2.0.0-player.39), on every element - see applySpeed(); the browser's words if it
      //? refused it; and the song's own pace while it plays, measured for Debug: steps of song against
      //? the page's clock, from an update that followed another while playing (`paceFrom`)
      speed: readPlayerSpeed(),
      speedRefused: null as string | null,
      pace: [] as PaceSample[],
      paceFrom: false,
      //? whether the second element has been through load() in a tap - iOS unlocks for good
      spareUnlocked: false,
      //? what the standby element holds or is getting, the wait before it starts getting it, and
      //? the download into memory under way
      standby: null as Standby | null,
      //? the address the standby's song was got from: a change of setting can leave a standby holding
      //? the right song at an address the song would no longer be asked for at
      standbyAddress: null as string | null,
      preloadTimer: undefined as ReturnType<typeof setTimeout> | undefined,
      download: null as AbortController | null,
      //? checkWrapped()'s two bytes, let go of at the next song: deadwax stops making an MP4 once
      //? nobody is waiting for it, and this would otherwise wait for every song skipped past
      wrapCheck: null as AbortController | null,
      //? warmSoon()'s two bytes of the next song's resampled copy, with no standby to get it ready -
      //? and one that song's turn came before deadwax answered, kept until that song changes
      warm: null as Warm | null,
      warmCarried: null as Warm | null,
      //? the blob: address each element holds a song in memory by, handed back when it lets go
      memory: new Map<HTMLAudioElement, string>(),
      //? The song change being timed, from 'ended' until the next song's clock runs (clockStep()).
      //? Only a change that goes straight from one to the other is timed, so everything that
      //? means the music stopped - a pause, asked for or not, a refused play(), a failure that
      //? stops the queue - and anything the listener does, drops it.
      change: null as Change | null,
      //? a seek on its way: what the bar is told until the element says it has landed
      pendingSeek: null as PendingSeek | null,
      //? the last seek the listener made, for the readout - see seekStep() in lib/scrub
      seekReading: null as SeekReading | null,
      //? the one-stream engine's streams, by element - at most one each, only ever on the element playing
      streams: new Map<HTMLAudioElement, StreamSource>(),
      //? songs deadwax won't repackage (or whose stream failed to decode): never streamed again this
      //? page, and not asked for in an MP4. By variant (variantOf()): a song's resampled copy refused
      //? has the song asked for as it is, as under "Original" (askedAt()), and only the song as it is
      //? refused has it asked for as the file itself
      refused: new Set<string>(),
      //? songs only their format keeps out of a stream (surround, 20 bits, a rate the stream won't
      //? take): never streamed, but still asked for in an MP4 by Safari - its seeks land there. By
      //? variant and by the setting of the stream that found it out (formatKeyOf()): a stream under
      //? "Original" takes a hi-res song that one under 48 kHz doesn't
      noStream: new Set<string>(),
      //? streaming is off until then (performance clock): deadwax's cache can't be used, or three
      //? streams in a row failed
      engineOffUntil: 0,
      failedStreams: 0,
      //? a pause between two 'timeupdate's: the wall clock across them is no measure of a join
      pausedSinceUpdate: false,
      //? when a 'waiting' on the stream began (performance clock), and the reading of a join still
      //? being decided - see crossInto()
      waitingAt: null as number | null,
      join: null as { stall: number; waitingAt: number | null } | null,
    }

    /** The element playing - or paused, or about to play. Everything the player does goes to it. */
    const live = (): AirPlayAudio => elements[state.active]!
    /** The other element, when there is one: the gapless switch's standby. */
    const other = (): AirPlayAudio | null => elements[state.active === 0 ? 1 : 0] ?? null

    /** The stream on the element playing, if it holds one. */
    const liveStream = (): StreamSource | null => state.streams.get(live()) ?? null
    /** Whether an element has anything to play: a src attribute, or a MediaSource as srcObject. */
    const hasSource = (element: HTMLAudioElement) => element.getAttribute('src') !== null || element.srcObject != null

    const canPlay = (type: string) => live().canPlayType(type) !== ''
    const isWireless = () => live().webkitCurrentPlaybackTargetIsWireless === true
    //? Safari, and every browser on an iPhone: FLAC songs are asked for inside an MP4, which is how
    //? its engine lands a seek where it was asked to - see lib/streamWrap. Decided once, for the page.
    const pageWraps = wrapsFlac({
      userAgent: typeof navigator !== 'undefined' ? navigator.userAgent ?? '' : '',
      maxTouchPoints: typeof navigator !== 'undefined' ? navigator.maxTouchPoints ?? 0 : 0,
      canPlayType: (type) => elements[0]!.canPlayType(type),
    })
    /** Whether deadwax is asked to resample this song under `cap` - resamples() in lib/streamWrap. */
    const resampledAt = (track: QueueTrack, cap: MaxRate) => resamples(track, cap, streamFormat(track, canPlay))
    /**
     * Which of a song's two copies `cap` asks for, as `refused` knows them (and `noStream`, with the
     * stream's setting): the id for the song as it is, `<id>@48000` for its resampled copy. A song never resampled is the same one
     * under either setting, as it should be - it has the same address.
     */
    const variantOf = (track: QueueTrack, cap: MaxRate) => (resampledAt(track, cap) ? `${track.id}@${cap}` : track.id)
    /**
     * The setting a song is asked for at under `cap`: `cap` - unless deadwax refused its resampled
     * copy (a 415, or a copy the browser couldn't decode), and then as under "Original", the song as
     * it is. Asking for that copy again would only have deadwax try again and give up.
     */
    const askedAt = (track: QueueTrack, cap: MaxRate): MaxRate => (state.refused.has(variantOf(track, cap)) ? 'original' : cap)
    /** What `noStream` knows a song by: the copy asked for, and the setting of the stream it was
     *  kept out of - a stream's format rule depends on it (formatStreamable() in lib/streamPlan). */
    const formatKeyOf = (track: QueueTrack, cap: MaxRate) => `${variantOf(track, askedAt(track, cap))} under ${cap}`
    //? (2.0.0-player.62) a levelled song deadwax will make: asked with its level, and not refused - a refused copy is
    //? asked for as the file itself (addressAt), which deadwax levels no more than it resamples it
    const levelledAt = (track: QueueTrack, cap: MaxRate) => levels(track, streamFormat(track, canPlay)) && !state.refused.has(variantOf(track, askedAt(track, cap)))
    /** Where a song's audio is for this page under `cap` - see streamUrl(). A song whose resampled
     *  copy deadwax refused is asked for as under "Original": in an MP4 of itself for Safari, as it is
     *  for Chromium. A song deadwax won't repackage as it is, as the file itself: asking for an MP4 of
     *  it would only have deadwax try again and give up. */
    const addressAt = (track: QueueTrack, cap: MaxRate) => {
      const asked = askedAt(track, cap)
      const plain = state.refused.has(variantOf(track, asked))
      return streamUrl(plain ? unlevelled(track) : track, canPlay, pageWraps && !plain, asked)
    }
    /** Where a song's audio is, at the setting as it is now. */
    const addressOf = (track: QueueTrack) => addressAt(track, state.maxRate)
    //? MediaSource with FLAC in an MP4, if the browser has it - decided once, for the page
    const engine = mediaSourceEngine()

    /**
     * Whether a song can go in a stream started under `cap` - see streamable() in lib/streamPlan. What
     * the queue knows of its format is asked first (knownFormatOut()): a song above 48 kHz that a
     * stream under 48 kHz would get as it is (a rate deadwax doesn't resample, or a resampled copy it
     * refused), or one with more than two channels, would otherwise have deadwax make a copy of it
     * only for the head's check to refuse it. Under "Original" a hi-res song streams as it is.
     */
    function streamable(track: QueueTrack, cap: MaxRate = state.maxRate): boolean {
      const asked = askedAt(track, cap)
      return mayStream({
        gapless: state.gapless,
        engine: engine !== null,
        isFlac: isFlac(track),
        raw: streamFormat(track, canPlay) === 'raw',
        wireless: isWireless(),
        refused: state.refused.has(variantOf(track, asked)) || state.noStream.has(formatKeyOf(track, cap)),
        engineOff: performance.now() < state.engineOffUntil,
        formatOut: knownFormatOut(track, resampledAt(track, asked), cap),
      })
    }

    /** What the readout says of the song at `index` playing in `stream`: what deadwax did to it. */
    const inStream = (stream: StreamSource, index: number, id: string): Wrapped =>
      ({ id, got: 'stream', resampled: stream.resampled(index), hiRes: stream.hiRes(index) })

    /** Where the current song starts in the live stream - 0 without one. Always the QUEUE's song, never
     *  the one under the playhead: between a join and the 'timeupdate' that sees it, positions run on
     *  past the song's end rather than jumping to 0 under the old title. */
    function songStart(): number {
      return liveStream()?.song(state.queue.index)?.start ?? 0
    }

    /** Seconds into the current song, stream or not - or where a queue put back stands (restoreQueue). */
    function songPosition(): number {
      if (state.parked) return state.parked.position
      return Math.max(0, (live().currentTime || 0) - songStart())
    }

    /**
     * The song's length in seconds: the element's once it knows a real one, the tags' until then,
     * 0 when neither does. The element says NaN before it has read the file, and Infinity for a
     * stream sent with no Content-Length - a transcode - which would otherwise ask four minutes
     * of listening of every song before counting it, and leave the lock screen with no scrubber.
     */
    function songLength(): number {
      //? a stream's duration is everything appended so far, never the song: its own samples say
      const stream = liveStream()
      if (stream) return stream.song(state.queue.index)?.length ?? current(state.queue)?.duration ?? 0
      const own = live().duration
      if (Number.isFinite(own) && own > 0) return own
      return current(state.queue)?.duration ?? 0
    }

    function updatePositionState() {
      const audio = live()
      const media = session()
      const length = songLength()
      if (!media?.setPositionState || !(length > 0)) return
      try {
        media.setPositionState({
          duration: length,
          playbackRate: audio.playbackRate || 1,
          position: Math.min(songPosition(), length),
        })
      } catch {
        //? a position a moment past the end during a change of song - the next update fixes it
      }
    }

    function showOnLockScreen(track: QueueTrack) {
      const media = session()
      if (!media || typeof MediaMetadata === 'undefined') return
      const art = coverUrl(track.coverArt, 512)
      media.metadata = new MediaMetadata({
        title: track.title,
        artist: track.artist,
        album: track.album,
        artwork: art ? [{ src: new URL(art, location.href).href, sizes: '512x512' }] : [],
      })
    }

    /**
     * Whether the song now playing came inside an MP4, for the readout: an audio element never says
     * what type it was sent, and deadwax sends the FLAC as it is when it won't repackage a file. So
     * it is asked with two bytes, as Safari itself asks first - deadwax makes the MP4 once for both.
     * The answer also says whether deadwax resampled it (X-Deadwax-Resampled), which is why a song
     * asked for resampled is asked about in every browser, not only Safari.
     *
     * The ask before is let go of first. deadwax keeps making an MP4 only while a request waits for
     * it, so skipping through songs stops the ones skipped past - but only if their asks go too.
     *
     * `cap`: the setting the element was given the song at - the setting as it is now, but for a song
     * a stream began, which carries on at the stream's (leaveStream()). Asked at the element's own
     * address, so deadwax makes one copy for both.
     */
    function checkWrapped(track: QueueTrack, cap: MaxRate = state.maxRate) {
      state.wrapCheck?.abort()
      state.wrapCheck = null
      const format = streamFormat(track, canPlay)
      const resampled = resampledAt(track, askedAt(track, cap))
      if (!asksForMp4(track, format, pageWraps, resampled || levelledAt(track, cap))) {
        setWrapped(null)
        return
      }
      const id = track.id
      const controller = new AbortController()
      state.wrapCheck = controller
      setWrapped({ id, got: null, resampled: null, hiRes: null })
      fetch(addressAt(track, cap), { headers: { Range: 'bytes=0-1' }, signal: controller.signal })
        .then((response) => {
          response.body?.cancel().catch(() => {})
          if (!response.ok) return
          const got = wrappedAs(response.headers.get('Content-Type'))
          const said = resampledFrom(response.headers.get('X-Deadwax-Resampled'))
          setWrapped((shown) => (shown?.id === id ? { id, got, resampled: said, hiRes: null } : shown))
        })
        .catch(() => {
          //? let go of (the song changed), or failed - the readout goes on saying it was asked
          //? for; the song itself is the element's business
        })
        .finally(() => {
          if (state.wrapCheck === controller) state.wrapCheck = null
        })
    }

    /** Tell whatever shows the position where the song is - or where a seek on its way is going. */
    function report(position: number) {
      const shown = reportedPosition(state.pendingSeek, position, performance.now())
      listeners.forEach((listener) => listener(shown))
    }

    /** The last seek's reading after `event`, and the readout told when it changed. */
    function readSeek(event: SeekEvent) {
      const next = seekStep(state.seekReading, event)
      if (next === state.seekReading) return
      state.seekReading = next
      setLastSeek(next)
    }

    /** A new hearing of the song: from a load, or a restart of the song already loaded. */
    function newListen() {
      state.listen = NEW_LISTEN
      state.lastPosition = 0
      state.lastAt = performance.now()
      state.seeked = false
      state.paceFrom = false
    }

    /**
     * The speed on an element (2.0.0-player.39): its playbackRate and its defaultPlaybackRate - which a
     * load puts the rate back to, so every song the element is given keeps it - and its pitch switch let
     * go, so the pitch moves with the speed as a record deck's does. Only what differs is written, and at
     * 1x on an element that never had another speed nothing is: the switch is let go only while the
     * speed isn't 1 (before the rate, going off 1x, and held again after it, coming back), so 1x is
     * exactly the playback there always was. A rate the browser refuses is remembered for Debug.
     */
    function applySpeed(element: AirPlayAudio) {
      const speed = state.speed
      const audio = element as PitchAudio
      const name = pitchSwitch((each) => each in audio)
      const pitch = (held: boolean) => {
        if (name !== null && audio[name] !== held) audio[name] = held
      }
      if (!pitchHeldAt(speed)) pitch(false)
      try {
        if (element.defaultPlaybackRate !== speed) element.defaultPlaybackRate = speed
        if (element.playbackRate !== speed) element.playbackRate = speed
        state.speedRefused = null
      } catch (error) {
        state.speedRefused = error instanceof Error ? error.message : String(error)
      }
      if (pitchHeldAt(speed)) pitch(true)
    }

    /**
     * The song has begun playing - the first time in a listen is when it started, which is what
     * the play is reported as having happened at, and when Navidrome hears what's playing.
     */
    function beginListen() {
      const { listen, nowPlaying } = listenStarted(state.listen, Date.now())
      state.listen = listen
      const track = current(state.queue)
      if (track && nowPlaying) started(track, listen.startedAt, state.queue)
    }

    /** The ONE place a stream is taken off an element: whatever it is given next, or nothing. */
    function detach(element: HTMLAudioElement) {
      const stream = state.streams.get(element)
      if (!stream) return
      state.streams.delete(element)
      stream.close()
    }

    /** Give an element a source, handing back a blob: address it held a song in memory by. */
    function setSource(element: AirPlayAudio, src: string) {
      //? a MediaSource as srcObject beats the src attribute: it goes first, or this would be ignored
      detach(element)
      const held = state.memory.get(element)
      element.src = src
      if (held !== undefined && held !== src) {
        URL.revokeObjectURL(held)
        state.memory.delete(element)
      }
    }

    /** An element lets go of its song entirely - what it held in memory too. */
    function empty(element: AirPlayAudio) {
      detach(element)
      element.removeAttribute('src')
      element.load()
      const held = state.memory.get(element)
      if (held !== undefined) {
        URL.revokeObjectURL(held)
        state.memory.delete(element)
      }
    }

    /**
     * A new song on the element playing - the one-element way, and the only way with the switch off.
     * `gesture`: this comes from a tap or a lock-screen command, which is the only time a new stream
     * may start. Outside one - a song ending, a skip after a failure - a new MediaSource on the element
     * would have to open, fetch and append before iOS suspends a page that isn't playing, so those go
     * the URL way and the stream waits for the next tap.
     */
    function load(next: UpNextQueue, autoplay: boolean, gesture = false) {
      const track = current(next)
      if (!track) return

      cancelRetry()
      state.moves += 1
      state.queue = next
      state.parked = null
      state.retried = false
      state.resumeAt = 0
      newListen()

      setQueue(next)
      setDuration(track.duration)
      setError(null)
      state.pendingSeek = null
      readSeek({ kind: 'song change' })
      report(0)
      showOnLockScreen(track)

      state.join = null
      if (gesture && startStream(next)) {
        if (autoplay) play()
        state.wrapCheck?.abort()
        state.wrapCheck = null
        //? what deadwax did to it is known once its head is in - see streamEvents.placed
        setWrapped({ id: track.id, got: 'stream', resampled: null, hiRes: null })
        fitStandby()
        return
      }
      setSource(live(), addressOf(track))
      if (autoplay) play()
      //? after the element's own request is on its way - the song comes first, the readout second
      checkWrapped(track)
      fitStandby()
    }

    /* ===== the one stream - see player/streamSource.ts ===== */

    /** Events from a stream, dropped unless it is still the stream on the element playing. */
    const streamEvents: StreamEvents = {
      runEnded(source) {
        if (state.streams.get(live()) !== source) return
        fitStandby()
        //? the song after the run needs every second it can get, if the queue is already at the end
        //? (after PRELOAD_DELAY_MS, like any other: the stream's own pieces have the connection first)
        const end = source.runEnd()
        if (end !== null && state.queue.index >= end) preloadSoon()
      },
      refused(source, index, _why, formatOnly) {
        const track = source.tracks[index]
        if (track && formatOnly) state.noStream.add(formatKeyOf(track, source.maxRate))
        else if (track) state.refused.add(variantOf(track, askedAt(track, source.maxRate)))
        if (state.streams.get(live()) === source) fitStandby()
      },
      placed(source, index) {
        //? the song playing, placed: the readout can say what deadwax did to it
        const track = source.tracks[index]
        if (state.streams.get(live()) !== source || index !== state.queue.index || source.tracks !== state.queue.tracks || !track) return
        setWrapped(inStream(source, index, track.id))
      },
      failed(source, index, kind, why) {
        if (state.streams.get(live()) !== source) return
        streamFailed(source, index, kind, why)
      },
      engineOff() {
        state.engineOffUntil = performance.now() + ENGINE_OFF_MS
        state.failedStreams = 0
      },
    }

    /**
     * A new stream on the element playing, starting at the queue's song. False when this song can't
     * stream; the caller plays it the URL way. (A seek made before its first song's head is in is the
     * stream's to apply - see StreamSource.seekTo().)
     */
    function startStream(next: PlayQueue): boolean {
      const track = current(next)
      if (!engine || !track || !streamable(track)) return false
      const element = live()
      //? whatever the element held goes first - a stream, a song by address, a song in memory
      detach(element)
      const held = state.memory.get(element)
      if (held !== undefined) {
        URL.revokeObjectURL(held)
        state.memory.delete(element)
      }
      element.removeAttribute('src')
      element.muted = false
      //? the setting as it is now, for this stream's whole life: a change mid-run leaves its later
      //? songs at the addresses they would have had, and the next tap starts one at the new setting
      const cap = state.maxRate
      const stream = new StreamSource(element, next.tracks, next.index, engine, {
        //? a song whose resampled copy deadwax refused, as under "Original" - see askedAt()
        urlOf: (song) => fragmentedUrl(song, askedAt(song, cap)),
        streamable: (song) => streamable(song, cap),
        resamples: (song) => resamples(song, askedAt(song, cap), 'raw') || levelledAt(song, cap),
        intendsToPlay: () => state.intendsToPlay,
        maxRate: cap,
      }, streamEvents)
      state.streams.set(element, stream)
      stream.attach()
      return true
    }

    /**
     * Next or previous to a song already placed in the live stream: a seek in it, no new source. The
     * same state as a song change, but a seek on its way until the element says it has landed.
     */
    function moveInStream(next: UpNextQueue, autoplay: boolean): boolean {
      const stream = liveStream()
      const song = stream?.song(next.index)
      const track = current(next)
      if (!stream || !song || !track || !state.gapless || stream.tracks !== next.tracks) return false
      if (!stream.seekTo(next.index, 0)) return false
      cancelRetry()
      state.moves += 1
      state.queue = next
      state.retried = false
      state.resumeAt = 0
      newListen()
      state.join = null
      setQueue(next)
      setDuration(song.length)
      setError(null)
      state.pendingSeek = { target: 0, since: performance.now() }
      readSeek({ kind: 'song change' })
      report(0)
      showOnLockScreen(track)
      setWrapped(inStream(stream, next.index, track.id))
      updatePositionState()
      const audio = live()
      //? no 'playing' comes for a seek into data already there while playing: the listen begins here
      if (!audio.paused && stream.isBuffered(next.index, 0)) beginListen()
      if (autoplay && audio.paused) play()
      fitStandby()
      //? into the run's last song: the song after the run is got ready, as a crossing into it would
      const end = stream.runEnd()
      if (end !== null && next.index >= end) preloadSoon()
      return true
    }

    /**
     * The stream can't go on for the song playing (a failure, AirPlay, the switch going off): that song
     * the URL way from where it had got to, on the same element. As the file as it is, never an MP4 of
     * it - deadwax relays that at once, where an MP4 might mean downloading and repackaging the whole
     * song first; the cost is only Safari's seek precision, for this one song. The listen carries on.
     *
     * But a song the stream had begun RESAMPLED goes on as its resampled copy, in an MP4 (the stream's
     * setting, which it kept): deadwax makes that from the stream's own copy of the song, in a moment,
     * without downloading or resampling it again. The original would be the song 3 dB louder from
     * where it left the stream, with the next song back down - resampled songs are lowered so nothing
     * clips. One whose copy wouldn't decode (refused, so askedAt() says "Original"), or whose head
     * never came - a resample too slow for the stream - is the song as it is, relayed at once.
     * `usual`: the song's usual address instead (an MP4 for Safari) - for a song only its format kept
     * out of the stream, or whose resampled copy deadwax refused (its usual address is then the song as
     * it is, as under "Original"), which has played nothing yet and whose seeks should land.
     */
    function leaveStream(position: number, usual = false) {
      const track = current(state.queue)
      if (!track) return
      const element = live()
      //? the setting to carry the song on at: the stream's, if it had begun the song - what it asked
      //? for, less a copy refused since - else the song as it is
      const stream = state.streams.get(element)
      const cap: MaxRate = stream && stream.song(state.queue.index) ? askedAt(track, stream.maxRate) : 'original'
      detach(element)
      state.join = null
      state.resumeAt = position
      state.wrapCheck?.abort()
      state.wrapCheck = null
      if (usual) {
        setSource(element, addressOf(track))
        checkWrapped(track)
      } else if (resampledAt(track, cap)) {
        setSource(element, addressAt(track, cap))
        checkWrapped(track, cap)
      } else {
        setSource(element, streamUrl(track, canPlay, false))
        setWrapped(pageWraps && streamFormat(track, canPlay) === 'raw' && isFlac(track) ? { id: track.id, got: 'flac', resampled: null, hiRes: null } : null)
      }
      if (state.intendsToPlay) play()
      fitStandby()
    }

    /**
     * A stream that can't go on for the song at `index`. A song of its own that failed to decode or was
     * refused never streams again - though a hi-res song "Original" streamed as it is, the first of its
     * run, is kept out of streams under that setting only, and keeps its MP4 (rateOut, below). A song
     * AFTER the one playing moves the queue on to it, the URL way,
     * as a song change - but only with the playhead at the join, waiting on it; otherwise (the stream
     * says so for a later song only when it has to: a decode error, or nothing to go on with) the song
     * playing leaves the stream from where it had got to and plays on. Three failures without a join
     * played between them, and streaming stops for a while.
     */
    function streamFailed(source: StreamSource, index: number, kind: StreamFailure, why: string) {
      const failedTrack = source.tracks[index]
      //? A song above 48 kHz the stream took as it is ("Original") that wouldn't decode, the first of
      //? its run: its RATE is the likelier cause, not its bytes - no phone has been seen to play one in
      //? a stream, and AVFoundation decodes deadwax's MP4 of the same frames. So it is kept out of
      //? streams under that setting, as a format is, and isn't counted as the stream failing: Safari
      //? still gets its MP4, whose seeks land, and three such songs don't turn streaming off for CD
      //? albums too. A later song of a run whose first decoded is at the same rate: its bytes, as ever.
      const rateOut = !!failedTrack && kind === 'decode' && source.hiRes(index) !== null && source.song(index - 1) === null
      //? A refusal is in `refused` already - the stream says `refused` before it fails a song for one -
      //? and a copy that wouldn't decode goes in now: the copy the stream asked for, resampled or not.
      if (failedTrack && kind === 'decode' && !rateOut) state.refused.add(variantOf(failedTrack, askedAt(failedTrack, source.maxRate)))
      if (failedTrack && (kind === 'format' || rateOut)) state.noStream.add(formatKeyOf(failedTrack, source.maxRate))
      //? its resampled copy refused before any of it played - not the song as it is: the song as under
      //? "Original", at its usual address. There is no place to carry on from, and its seeks should land.
      const copyRefused = !!failedTrack && kind === 'refused' && source.song(index) === null &&
        resampledAt(failedTrack, source.maxRate) && state.refused.has(variantOf(failedTrack, source.maxRate)) &&
        !state.refused.has(failedTrack.id)
      if (kind !== 'format' && !rateOut) state.failedStreams += 1
      if (state.failedStreams >= 3) {
        state.engineOffUntil = performance.now() + ENGINE_OFF_MS
        state.failedStreams = 0
      }
      console.warn(`deadwax player: left the gapless stream at song ${index + 1} (${kind}): ${why}`)
      const atJoin = songPosition() >= songLength() - 0.5
      if (index > state.queue.index && source.tracks === state.queue.tracks && atJoin && kind !== 'decode') {
        load({ ...state.queue, index }, state.intendsToPlay)
        return
      }
      leaveStream(songPosition(), (kind === 'format' || copyRefused) && index === state.queue.index)
    }

    /**
     * The same song asked for again, on the same element - see onFailure(). A song held in memory
     * is asked for from Navidrome instead: if asking again is needed, the copy is what to doubt.
     */
    function reload() {
      //? load() on an element holding a MediaSource detaches it for good: leave the stream instead
      if (liveStream()) {
        leaveStream(songPosition())
        return
      }
      cancelRetry()
      setError(null)
      const audio = live()
      const track = current(state.queue)
      if (state.memory.has(audio) && track) setSource(audio, addressOf(track))
      else audio.load()
    }

    function cancelRetry() {
      if (state.retryTimer === undefined) return
      clearTimeout(state.retryTimer)
      state.retryTimer = undefined
      setBuffering(false)
    }

    /**
     * `refused`, for a handover: what to do if iOS won't start the standby - see handOver(). Any
     * other refusal of a play() is the element's, as it always was.
     */
    function play(refused?: () => void) {
      const audio = live()
      state.intendsToPlay = true
      //? play pressed on a song that has ended plays it again from the top: a new listen - and in a
      //? stream, "the top" is the song's start, not the stream's (which would be the run's first song)
      if (audio.ended) {
        newListen()
        liveStream()?.seekTo(state.queue.index, 0)
      }
      //? an element whose song failed stays failed until it is loaded again - play() alone is
      //? refused - so pressing play on one is asking for it again
      if (audio.error) reload()
      //? a stream paused for a while restarts its stuck clock now, while the element is still paused -
      //? a locked phone's timers may not have run since
      liveStream()?.tick()
      //? the speed, on whatever is about to play - a handover's standby included - before it plays
      applySpeed(audio)
      audio.play().catch((reason: unknown) => {
        const name = reason instanceof DOMException ? reason.name : ''
        //? AbortError is the previous load being replaced by a newer one, which is fine; and
        //? NotSupportedError is the song failing, which the element's 'error' deals with
        if (name === 'AbortError' || name === 'NotSupportedError') return
        //? the standby wouldn't start - and it is still the one playing, so nothing has moved on
        if (refused && audio === live()) {
          refused()
          return
        }
        setPlaying(false)
        setBuffering(false)
        if (name === 'NotAllowedError') {
          //? refused for want of a tap, so nothing is playing until there is one - and a song
          //? change it stopped is no gap to time
          state.intendsToPlay = false
          state.change = null
          setError('Tap play to start - this browser only plays audio from a tap')
        }
      })
    }

    function pause() {
      state.intendsToPlay = false
      //? a song change paused before it began playing isn't a gap worth timing
      state.change = null
      cancelRetry()
      live().pause()
      //? already paused, as a failed song leaves it, the element sends no 'pause' to say so
      const media = session()
      if (media) media.playbackState = 'paused'
    }

    /**
     * The element playing to `seconds`, clamped to the song; null with nothing loaded. Says what it
     * went to, and whether a 'seeked' will answer.
     *
     * Until it says it has landed, the bar is told the target (see reportedPosition()) - but only
     * for a seek that MOVES the element, which one still loading can't: before it has the song's
     * start (HAVE_NOTHING) the time is only kept as where to begin, and once it has, both engines
     * seek there only if it is past 0 (WebKit's setReadyState, and Chromium's). "Previous", or a
     * tap at the far left, on a song still loading would otherwise hold the bar at 0:00 for
     * PENDING_MAX_MS while the song played. A seek to where it already is moves nothing either.
     */
    function seek(seconds: number): { target: number; answered: boolean } | null {
      //? (2.0.0-player.64) a queue put back: the second it stands at moves, and nothing loads
      if (state.parked) {
        const length = current(state.queue)?.duration ?? 0
        state.parked.position = Math.max(0, length > 0 ? Math.min(seconds, length) : seconds)
        report(state.parked.position)
        updatePositionState()
        return null
      }
      const audio = live()
      if (!hasSource(audio)) return null
      const stream = liveStream()
      if (stream) {
        //? in the stream: song-relative, clamped to the song's own length; the stream does the rest
        //? (fetching again what it no longer holds) and the element answers with 'seeked' once there
        const song = stream.song(state.queue.index)
        const target = Math.max(0, Math.min(seconds, song ? song.length : seconds))
        const loaded = audio.readyState >= HAVE_METADATA && song !== null
        const moves = loaded && target !== songPosition()
        if (!stream.seekTo(state.queue.index, target)) return null
        state.lastPosition = target
        state.pendingSeek = moves || (!loaded && target > 0) ? { target, since: performance.now() } : null
        report(target)
        return { target, answered: loaded || target > 0 }
      }
      const length = Number.isFinite(audio.duration) ? audio.duration : Infinity
      const target = Math.max(0, Math.min(seconds, length))
      const loaded = audio.readyState >= HAVE_METADATA
      const moves = loaded && target !== audio.currentTime
      audio.currentTime = target
      state.lastPosition = audio.currentTime
      state.pendingSeek = moves ? { target, since: performance.now() } : null
      report(target)
      //? a loaded element answers every seek with 'seeked', even to where it is; one still loading
      //? answers only a start past 0, when it gets there
      return { target, answered: loaded || target > 0 }
    }

    /** "Previous" early in a song: the song again from the top, heard - and counted - afresh. */
    function restart() {
      newListen()
      state.resumeAt = 0
      readSeek({ kind: 'other seek' })
      seek(0)
      //? no 'playing' follows a seek to a start that is already buffered, so a restart while
      //? playing begins its listen here
      if (!live().paused) beginListen()
    }

    /**
     * (2.0.0-player.64) Play on a queue put back (restoreQueue): playTracks' own path for a queue already in hand - the
     * second element unlocked, the song loaded as a tap loads it (a stream may start, play() inside) - then the seek to
     * where it stood, in the same turn, nothing awaited. After load(), so the seek is the ordinary one: in a stream its
     * seekTo() before the song's head is in, by address the start kept on an element still loading.
     */
    function resume() {
      const at = state.parked?.position ?? 0
      state.change = null
      unlockSpare()
      load(state.queue, true, true)
      if (at > 0) {
        readSeek({ kind: 'other seek' })
        seek(at)
      }
    }

    /** (2.0.0-player.64) A queue put back over a paused one: what the elements hold let go of, as mount()'s clean-up
     *  and a standby's letting go do - the retry, the standby, the element's song (a stream detached and closed), the
     *  readout's ask and the warm-ups. */
    function letGo() {
      cancelRetry()
      dropStandby()
      if (hasSource(live())) empty(live())
      state.wrapCheck?.abort()
      state.wrapCheck = null
      for (const warm of [state.warm, state.warmCarried]) {
        if (warm?.timer !== undefined) clearTimeout(warm.timer)
        warm?.controller?.abort()
      }
      state.warm = null
      state.warmCarried = null
    }

    /** "Skipped ..." in place of the artist's name for a while, unless something replaces it. */
    function showBriefly(message: string) {
      setError(message)
      setTimeout(() => setError((shown) => (shown === message ? null : shown)), SKIP_NOTICE_MS)
    }

    /* ===== the gapless switch's second element - see lib/gapless ===== */

    /** The second element, made the first time the switch is on and kept for the page's life. */
    function ensureSpare() {
      if (elements[1]) return
      const spare = createAudio()
      //? A muted element is never the lock screen's Now Playing (canShowControlsManager in
      //? WebKit), so the standby can't take the lock screen from the song playing.
      spare.muted = true
      //? the speed, from the start: whatever it is given to get ready keeps it (applySpeed())
      applySpeed(spare)
      elements.push(spare)
      attach(spare)
    }

    /**
     * iOS unlocks audio per element, from a tap, and for good: load() in a tap does it. So the
     * second element goes through load() in the first tap that plays - before the playing element
     * is started, so that one stays the element last touched - and in the tap that turns the
     * switch on. One that already holds a song needs none, and load() would only start it over.
     */
    function unlockSpare() {
      const spare = elements[1]
      if (!state.gapless || !spare || state.spareUnlocked) return
      state.spareUnlocked = true
      //? never load() an element holding something - on a MediaSource that detaches it for good
      if (!hasSource(spare)) spare.load()
    }

    function cancelPreload() {
      if (state.preloadTimer !== undefined) clearTimeout(state.preloadTimer)
      state.preloadTimer = undefined
      state.download?.abort()
      state.download = null
    }

    /** The standby lets go of whatever it holds or is getting. */
    function dropStandby() {
      cancelPreload()
      const standby = other()
      if (standby && hasSource(standby)) empty(standby)
      state.standby = null
      state.standbyAddress = null
    }

    /** What standbyPlan() needs to know of a live stream: where its run ends (null while unknown). */
    function liveRun(): { runEnd: number | null } | null {
      const stream = liveStream()
      return stream ? { runEnd: stream.runEnd() } : null
    }

    /**
     * The queue moved on: a standby holding any song but the one after the new one lets go of it,
     * and a wait to get one ready starts again from the new song's 'playing'. So does one holding the
     * right song at an address it wouldn't be asked for at now - got before the "Maximum quality"
     * setting changed - which standbyPlan(), knowing songs and not addresses, would keep.
     */
    function fitStandby() {
      fitWarm()
      if (state.preloadTimer !== undefined) clearTimeout(state.preloadTimer)
      state.preloadTimer = undefined
      const plan = standbyPlan(state.queue, state.gapless, state.standby, isWireless(), liveRun())
      const held = state.standby ? state.queue.tracks[state.standby.index] : undefined
      const moved = plan.kind === 'keep' && held !== undefined && state.standbyAddress !== null && state.standbyAddress !== addressOf(held)
      if (plan.kind === 'clear' || (plan.kind === 'load' && state.standby) || moved) dropStandby()
    }

    /**
     * A song has started playing: the one after it is got ready a moment from now. Never while
     * AirPlaying - standbyPlan() answers nothing to get ready then, as a handover can't happen - nor
     * with the switch off; then only a resampled copy is made ready ahead (warmSoon()).
     */
    function preloadSoon() {
      if (!state.gapless || isWireless()) {
        warmSoon()
        return
      }
      if (state.preloadTimer !== undefined) return
      if (standbyPlan(state.queue, state.gapless, state.standby, false, liveRun()).kind !== 'load') return
      state.preloadTimer = setTimeout(() => {
        state.preloadTimer = undefined
        preloadNow()
      }, PRELOAD_DELAY_MS)
    }

    /**
     * The address of the next song's resampled copy - null for any other song, and for one the live
     * stream will play, which asks for another copy of it (its fragmented MP4). deadwax makes a
     * resampled copy only when it is asked for, and all of it before the first byte: download,
     * resample and repackage the whole song.
     *
     * Whether anything else will get the song ready - a standby, with the switch on and no AirPlay -
     * is preloadSoon()'s question, asked before a warm-up starts, and not this one's. A warm-up under
     * way is kept while its song is next and still resampled, whoever else will ask for it: a standby
     * taking over asks for this same address, and its download joins the same make. Let go first,
     * deadwax would see nobody waiting and stop the make, and the standby would start it again.
     */
    function warmAddress(): string | null {
      //? inside the stream's run (as standbyPlan() reads it), the next song is the stream's to get
      const run = liveRun()
      if (run && (run.runEnd === null || state.queue.index < run.runEnd)) return null
      const index = nextIndex(state.queue)
      const track = index === null ? undefined : state.queue.tracks[index]
      return track && (resampledAt(track, askedAt(track, state.maxRate)) || levelledAt(track, state.maxRate)) ? addressOf(track) : null
    }

    /**
     * The queue moved on, the setting changed or a stream began: a warm-up for a song that is no longer
     * next, or that a stream will play, lets go, and deadwax stops a make nobody waits for. Not one for
     * the song now PLAYING by that address, whose own request waits on the same make: letting go first
     * could leave deadwax a moment with nobody waiting, and it would stop the make and start it again.
     * That one is kept until its song changes.
     */
    function fitWarm() {
      //? the song playing by its address - one a stream plays asks for another copy, its fragmented MP4
      const playing = current(state.queue)
      const playingAt = playing && !liveStream() ? addressOf(playing) : null
      const carried = state.warmCarried
      if (carried && carried.address !== playingAt) {
        state.warmCarried = null
        carried.controller?.abort()
      }
      const warm = state.warm
      if (!warm || warm.address === warmAddress()) return
      state.warm = null
      if (warm.timer !== undefined) clearTimeout(warm.timer)
      if (!warm.controller || warm.done) return
      if (warm.address === playingAt) state.warmCarried = warm
      else warm.controller.abort()
    }

    /**
     * A song has started playing with no standby to get the next one ready: if that one is resampled,
     * its copy is asked for a moment from now all the same - two bytes, as checkWrapped() asks, held
     * until deadwax answers, which is once the copy is made - so it is made while this one plays, and
     * the song change finds it ready instead of waiting the whole make in silence. Any other song is
     * relayed or repackaged as it always was, and isn't asked for ahead. `delay` 0: at once, to take
     * over the make of a standby being let go (AirPlay starting) before deadwax sees nobody waiting.
     */
    function warmSoon(delay = PRELOAD_DELAY_MS) {
      fitWarm()
      const address = warmAddress()
      if (address === null || state.warm !== null) return
      const warm: Warm = { address, timer: undefined, controller: null, done: false }
      state.warm = warm
      const ask = () => {
        warm.timer = undefined
        if (state.warm !== warm) return
        const controller = new AbortController()
        warm.controller = controller
        fetch(address, { headers: { Range: 'bytes=0-1' }, signal: controller.signal })
          .then((response) => response.body?.cancel().catch(() => {}))
          .catch(() => {
            //? let go of (the queue moved on), or failed - the element asks for it at its turn
          })
          .finally(() => {
            warm.done = true
            if (state.warmCarried === warm) state.warmCarried = null
          })
      }
      //? At once when there's no wait - taking over a standby's download as AirPlay starts: the ask
      //? has to be on its way before that download is let go of on the next line of the caller, or
      //? deadwax can see nobody waiting on the make in between and stop it
      if (delay <= 0) ask()
      else warm.timer = setTimeout(ask, delay)
    }

    function preloadNow() {
      //? AirPlay may have begun during the wait
      const plan = standbyPlan(state.queue, state.gapless, state.standby, isWireless(), liveRun())
      if (plan.kind !== 'load') return
      dropStandby()
      ensureSpare()
      const element = other()
      if (!element) return
      element.muted = true
      const standby: Standby = { index: plan.index, id: plan.track.id, stage: 'fetching', failed: false }
      state.standby = standby
      void download(standby, element, plan.track)
    }

    /**
     * The next song, downloaded whole into memory and handed to the standby as a blob: address -
     * where it fits (memoryPlan()). An element left holding only an ADDRESS may have its buffer
     * thrown away on a locked phone, since a paused element in a hidden page is marked purgeable
     * in WebKit; a copy in memory is there whatever iOS does, and costs no trip to the server when
     * its turn comes. Anything that doesn't go into memory - too big, a download that failed -
     * hands the standby the address instead, to buffer as iOS allows; a transcode goes straight to
     * the address, never fetched. AirPlay beginning while it downloads lets the standby go
     * altogether (standbyPlan()).
     */
    async function download(standby: Standby, element: AirPlayAudio, track: QueueTrack) {
      const address = addressOf(track)
      state.standbyAddress = address
      const raw = streamFormat(track, canPlay) === 'raw'
      const controller = new AbortController()
      state.download = controller
      //? after every wait: still the standby's song, and nothing got ready for AirPlay
      const wanted = (): boolean => {
        if (state.standby !== standby) return false
        if (!isWireless()) return true
        dropStandby()
        return false
      }
      const byAddress = () => {
        if (!wanted()) return
        if (state.download === controller) state.download = null
        standby.stage = 'stream'
        setSource(element, address)
        element.load()
      }
      if (!wanted()) return
      //? A transcode never goes into memory (memoryPlan()), and that is known before asking: fetched
      //? only to be abandoned, it would start a transcode on Navidrome and throw it away, and the
      //? standby's own request would start a second.
      if (!raw) {
        byAddress()
        return
      }
      try {
        const response = await fetch(address, { signal: controller.signal })
        if (!wanted()) return
        const declared = response.headers.get('Content-Length')
        const contentLength = declared !== null && Number.isFinite(Number(declared)) ? Number(declared) : null
        const plan = memoryPlan({
          ok: response.ok,
          contentType: response.headers.get('Content-Type'),
          contentLength,
          raw,
        })
        if (plan === 'stream') {
          controller.abort()
          byAddress()
          return
        }
        const blob = contentLength !== null ? await response.blob() : await readCounted(response, controller)
        if (!wanted()) return
        if (!blob) {
          byAddress()
          return
        }
        state.download = null
        const kept = URL.createObjectURL(blob)
        setSource(element, kept)
        state.memory.set(element, kept)
        element.load()
        standby.stage = 'memory'
      } catch {
        //? let go of (the standby moved on, and this was aborted), or the download failed - then
        //? the element can have a go itself, and says so with an error if it can't
        byAddress()
      }
    }

    /** A download that didn't say its size, read to the end - or null, abandoned, past the limit. */
    async function readCounted(response: Response, controller: AbortController): Promise<Blob | null> {
      const type = response.headers.get('Content-Type') ?? ''
      if (!response.body) return response.blob()
      const reader = response.body.getReader()
      const parts: BlobPart[] = []
      let received = 0
      for (;;) {
        const { done, value } = await reader.read()
        if (done) break
        received += value.byteLength
        if (overMemoryMax(received)) {
          controller.abort()
          return null
        }
        parts.push(value as BlobPart)
      }
      return new Blob(parts, { type })
    }

    /**
     * Move to `next` by starting the standby, if it holds exactly that song - handoverDecision()
     * says. The swap happens in this turn, and play() on the standby is called in it: from 'ended'
     * that is inside the second WebKit allows after a song ends, and the standby was unlocked by a
     * tap anyway. Anything else is left to the caller, which loads the song the one-element way.
     *
     * Also says, for timing the change, the incoming element's readyState (for a handover of what
     * it held) and where its clock starts from.
     */
    function handOver(next: UpNextQueue, autoplay: boolean): { decision: HandoverDecision; readyState: number | null; from: number } {
      const incoming = other()
      const decision = handoverDecision({
        enabled: state.gapless, standby: state.standby, queue: next, index: next.index, autoplay, wireless: isWireless(),
      })
      const track = current(next)
      if (decision.kind !== 'handover' || !incoming || !track) return { decision, readyState: null, from: 0 }

      const outgoing = live()
      cancelRetry()
      //? aborts a download still under way - 'unfinished' plays the song from its address instead
      cancelPreload()
      if (decision.source === 'unfinished') setSource(incoming, addressOf(track))
      //? what it held, when it held something: whether iOS kept it - see describeHow()
      const readyState = decision.source === 'unfinished' ? null : incoming.readyState
      const from = incoming.currentTime || 0
      state.standby = null
      state.standbyAddress = null
      state.active = activeAfter(state.active, 'handover')
      //? muted before anything else touches it, so the lock screen never takes the element that
      //? has finished for the song playing
      outgoing.muted = true
      incoming.muted = false

      state.moves += 1
      const moved = state.moves
      state.queue = next
      state.retried = false
      state.resumeAt = 0
      newListen()
      setQueue(next)
      setDuration(songLength())
      setError(null)
      state.pendingSeek = null
      readSeek({ kind: 'song change' })
      report(0)
      showOnLockScreen(track)

      play(() => refusedHandover(moved))
      checkWrapped(track)
      //? the element that finished lets go of its song, and becomes the next song's standby
      empty(outgoing)
      return { decision, readyState, from }
    }

    /**
     * iOS wouldn't start the standby. The song goes on the element that was playing, which a tap
     * unlocked long ago - the one-element way, straight away, so the music doesn't stop over it.
     * (2.0.0-player.57) Only while the queue's song hasn't moved since the handover (`moved`, the count of
     * moves then): an Up Next edit that landed meanwhile moves nothing, and the queue as it is now - the edit
     * included - is what is loaded; the queue's object, which an edit replaces, would have left the music
     * stopped, and its index and song would misfire on Next then Previous in that time.
     */
    function refusedHandover(moved: number) {
      if (state.moves !== moved) return
      const refused = live()
      state.active = activeAfter(state.active, 'refused')
      refused.muted = true
      live().muted = false
      empty(refused)
      if (state.change) {
        state.change = { ...state.change, how: { kind: 'same element', reason: 'refused' }, readyState: null, from: 0 }
      }
      load(state.queue, true)
    }

    /**
     * A 'timeupdate' from the element playing, while a song change is timed: the change ends when
     * the incoming song's clock is seen running - see clockStep() - and the readout gets it.
     */
    function timeChange(update: ClockUpdate) {
      if (!state.change) return
      const step = clockStep(state.change, update)
      if (step.kind === 'wait') {
        state.change = step.change
        return
      }
      state.change = null
      if (step.kind === 'reading') {
        const { reading } = step
        setGaps((shown) => withReading(shown, reading))
      }
    }

    /* ===== Up Next, shuffle and repeat (2.0.0-player.57) - see lib/upNext.ts ===== */

    /** The stream's clock has already run into a later song that no 'timeupdate' has seen yet (up to 250 ms, more on a
     *  locked iPhone): the queue is moved there first - crossInto() - so nothing acts on a song that has finished. */
    function catchUp(at = performance.now()): boolean {
      const stream = liveStream()
      const audio = live()
      if (!stream || audio.seeking || state.pendingSeek || state.seeked) return false
      const song = stream.songAt(audio.currentTime)
      if (!song || song.index <= state.queue.index) return false
      crossInto(stream, song, at)
      return true
    }

    /**
     * Up Next changed what comes after the song playing - lib/upNext's edits and Repeat's top-ups, which keep
     * every song up to it where it was. A stream on the element playing reads the new list from here on
     * (StreamSource.replan); a standby or a warm-up got ready for a song no longer next lets go of it, as when the
     * queue moves on. False when the stream can't take it just now (its playhead is already past the song the
     * queue says is playing, a seek on its way): nothing changed, and the caller holds the change for the next
     * update.
     */
    function replaceUpcoming(next: UpNextQueue): boolean {
      if (next === state.queue) return true
      //? lib/upNext keeps the song playing and everything before it; a queue that doesn't is a bug - played afresh
      if (next.index !== state.queue.index || current(next)?.id !== current(state.queue)?.id) {
        load(next, state.intendsToPlay)
        return true
      }
      const stream = liveStream()
      if (stream && !stream.replan(next.tracks, next.index)) return false
      state.queue = next
      setQueue(next)
      fitStandby()
      if (!live().paused) preloadSoon()
      return true
    }

    /** A change, made now - or, if the stream can't take it this moment, held (state.heldEdit) and made at the next
     *  'timeupdate', against the queue as it is then. A change held already goes first: none is lost. */
    function apply(change: (queue: UpNextQueue) => UpNextQueue) {
      const held = state.heldEdit
      state.heldEdit = null
      const all = held ? (queue: UpNextQueue) => change(held(queue)) : change
      if (!replaceUpcoming(all(state.queue))) state.heldEdit = all
    }

    /** An Up Next action: the queue caught up with the clock, then the change made (apply()). Keys name the rows,
     *  so a change made a moment later still names the same songs. */
    function edit(change: (queue: UpNextQueue) => UpNextQueue) {
      catchUp()
      apply(change)
    }

    /** A change held for this 'timeupdate' (or join), made now if the stream can take it. */
    function runHeld() {
      const held = state.heldEdit
      if (!held) return
      state.heldEdit = null
      if (!replaceUpcoming(held(state.queue))) state.heldEdit = held
    }

    /** A song heard for TOP_UP_HEARD_S (2 s), or half of a shorter one: with Repeat on, the list or the song again,
     *  queued ahead of where any stream looks (toppedUp in lib/upNext). Only listening does it, so a queue whose
     *  songs all fail still comes to an end. */
    function topUp() {
      if (state.repeat === 'off') return
      const length = songLength()
      const need = length > 0 ? Math.min(TOP_UP_HEARD_S, length / 2) : TOP_UP_HEARD_S
      if (!(state.listen.heard >= need)) return
      edit((queue) => toppedUp(queue, state.repeat))
    }

    /** Play Next or Play Last: with nothing playing - nothing queued, or a queue that has played out (Repeat
     *  off, its last song ended) - the songs played from the first, as playTracks; else added. True when it
     *  started the music. */
    function addSongs(tracks: QueueTrack[], how: typeof withNext): boolean {
      if (!tracks.length) return false
      catchUp()
      if (!current(state.queue) || (live().ended && onward(state.queue) === null)) {
        actions.playTracks(tracks, 0)
        return true
      }
      apply((queue) => how(queue, tracks))
      return false
    }

    const actions = {
      playTracks(tracks: QueueTrack[], start: number | null, shuffle = false, paged?: Paged) {
        state.change = null
        //? a new queue: a change held for the one before is moot
        state.heldEdit = null
        //? before load() starts the song: the tap unlocks the second element as well
        unlockSpare()
        //? topped up before the stream starts (a tap, so it can't loop): a one-song list on Repeat All would have
        //? its run's end decided before the song had been heard
        load(toppedUp(startUpNext(tracks, start, shuffle, Math.random, paged), state.repeat), true, true)
      },
      toggle() {
        //? (2.0.0-player.64) a queue put back: played from where it stood, in this tap
        if (state.parked) {
          resume()
          return
        }
        const audio = live()
        if (!hasSource(audio)) return
        //? a failed song shows play whether or not the browser counts the element as paused,
        //? and pressing it asks for the song again
        if (audio.paused || audio.error) {
          //? the music had stopped, so whatever started it again is this tap, not a song change
          state.change = null
          unlockSpare()
          play()
        } else pause()
      },
      //? next and previous play if the listener meant the music to be playing - which a song
      //? that just failed leaves audio.paused saying it isn't
      next() {
        //? Next pressed just after a join: the song after the one now playing (2.0.0-player.57)
        catchUp()
        //? Repeat All on the list's last song, begun too lately for topUp() (2 s heard): its next time round queued
        //? first - a tap, so it can't loop on songs that fail
        if (state.repeat === 'all' && onward(state.queue) === null) apply((queue) => toppedUp(queue, 'all'))
        //? past Repeat One's copies: the next song that isn't this one
        const index = onward(state.queue)
        if (index === null) return
        state.change = null
        unlockSpare()
        const next = { ...state.queue, index }
        //? a song already in the stream is a seek in it; otherwise as ever - and, being a tap or a
        //? lock-screen command, free to start a stream
        if (moveInStream(next, state.intendsToPlay)) return
        if (handOver(next, state.intendsToPlay).decision.kind === 'handover') return
        load(next, state.intendsToPlay, true)
      },
      previous() {
        catchUp()
        //? previousAction()'s rule, back past the run of Repeat One's copies (2.0.0-player.57)
        const action = backward(state.queue, songPosition())
        state.change = null
        unlockSpare()
        if (action.kind === 'restart') {
          restart()
          return
        }
        //? (2.1.3) back before where listening began, History follows it down (lib/upNext wentBack) - the same tracks
        const previous = wentBack(state.queue, action.index)
        if (moveInStream(previous, state.intendsToPlay)) return
        load(previous, state.intendsToPlay, true)
      },
      //? the scrubber and the lock screen's: a seek the listener made, during a song change, ends
      //? its timing - the position it jumps to isn't the clock running - and is the one the readout
      //? follows to its song's end, to say where it really landed. One no 'seeked' will answer - to
      //? the top of a song still loading, where it starts anyway - is nothing to follow, but it does
      //? take the place of any seek before it.
      seek(seconds: number) {
        state.change = null
        state.join = null
        const sought = seek(seconds)
        const track = current(state.queue)
        if (!sought || !track) return
        if (sought.answered) readSeek({ kind: 'asked', asked: sought.target, length: songLength(), track: track.id })
        else readSeek({ kind: 'other seek' })
      },
      showAirPlay() {
        //? A stream can't go to AirPlay (a ManagedMediaSource only opens with remote playback turned
        //? off), so the song playing leaves it first, in this same tap - the picker needs one. On a Mac
        //? the picker also wants the song loaded, so there it takes a second tap.
        if (liveStream()) leaveStream(songPosition())
        live().webkitShowPlaybackTargetPicker?.()
      },
      setGapless(on: boolean) {
        if (on === state.gapless) return
        state.gapless = on
        writePlayerGapless(on)
        setGaplessShown(on)
        if (on) {
          ensureSpare()
          //? this tap unlocks it, if no tap has yet
          unlockSpare()
          if (!live().paused) preloadSoon()
          return
        }
        //? the stream is the switch's: the song playing leaves it where it is, on the listener's own tap
        if (liveStream()) leaveStream(songPosition())
        //? one element from here on - whichever is playing now - and the other lets go
        state.active = activeAfter(state.active, 'switch off')
        dropStandby()
        //? with no standby, the next song's resampled copy is made ready ahead instead
        if (!live().paused) preloadSoon()
      },
      setMaxRate(rate: MaxRate) {
        if (rate === state.maxRate) return
        state.maxRate = rate
        writePlayerMaxRate(rate)
        setMaxRateShown(rate)
        //? the song playing carries on as it was asked for, and a stream as it began; a standby got
        //? ready at the old setting lets go, and the next song is got ready at the new one
        fitStandby()
        if (!live().paused) preloadSoon()
      },
      position: () => songPosition(),
      onPosition(listener: (seconds: number) => void) {
        listeners.add(listener)
        return () => listeners.delete(listener)
      },
      speed: () => state.speed,
      onSpeed(listener: (speed: number) => void) {
        speedListeners.add(listener)
        return () => speedListeners.delete(listener)
      },
      //? on every element at once - the standby too - and the lock screen told the new pace; the
      //? measured pace starts again, from the update after this one: the step from the update before
      //? to the next would be part old speed, part new (review: 2x to 0.25x read 0.39x for seconds)
      setSpeed(speed: number) {
        const next = clampSpeed(speed)
        if (next === state.speed) return
        state.speed = next
        writePlayerSpeed(next)
        elements.forEach(applySpeed)
        state.pace = []
        state.paceFrom = false
        updatePositionState()
        speedListeners.forEach((listener) => listener(next))
      },
      speedReading(): SpeedReading {
        const audio = live() as PitchAudio
        const name = pitchSwitch((each) => each in audio)
        return {
          speed: state.speed,
          rate: audio.playbackRate,
          pitch: name === null ? 'no switch' : audio[name] === false ? 'moves' : 'held',
          refused: state.speedRefused,
          measured: paceOf(state.pace),
        }
      },
      /* ===== Up Next (2.0.0-player.57): every change through edit(), which the stream can follow ===== */
      setShuffle(on: boolean) {
        if (current(state.queue)) edit((queue) => toppedUp(withShuffle(queue, on), state.repeat))
      },
      setRepeat(mode: Repeat) {
        if (mode === state.repeat) return
        state.repeat = mode
        writePlayerRepeat(mode)
        setRepeatShown(mode)
        if (current(state.queue)) edit((queue) => toppedUp(withRepeat(queue, mode), mode))
      },
      //? true when it started the music (nothing playing, or a queue that has played out) - QueueMenu's notice is
      //? for the other case only
      playNext(tracks: QueueTrack[]): boolean {
        return addSongs(tracks, withNext)
      },
      playLast(tracks: QueueTrack[]): boolean {
        return addSongs(tracks, withLast)
      },
      jumpTo(to: number | readonly Brought[], floor?: number) {
        catchUp()
        const jump = typeof to === 'number' ? jumpedTo(state.queue, to, state.repeat) : broughtBack(state.queue, to, state.repeat, floor)
        if (!jump) return
        //? (2.1.18) a roll-back - the queue already at the row: moved to as Previous moves, a seek in the stream when it
        //? holds the song of the same songs, else a new stream from it, this being a tap. Never a replan: the songs before
        //? the one playing are what changed (or not at all), so it can't be refused
        if (jump.back) {
          state.intendsToPlay = true
          state.change = null
          unlockSpare()
          if (moveInStream(jump.queue, true)) return
          load(jump.queue, true, true)
          return
        }
        //? a key gone from Up Next, or a seek on its way: nothing - a jump is a tap, done now or not at all
        if (!replaceUpcoming(jump.queue)) return
        //? a row's tap plays it, paused or not
        state.intendsToPlay = true
        state.change = null
        unlockSpare()
        //? (2.1.3) straight to the row, the songs it passes left behind it (lib/upNext jumpedTo) - moved as Next moves:
        //? a seek in the stream when it holds the song, a handover, or a new stream from it, this being a tap
        const next = { ...state.queue, index: jump.index }
        if (moveInStream(next, true)) return
        if (handOver(next, true).decision.kind === 'handover') return
        load(next, true, true)
      },
      moveInQueue(key: number, to: number) {
        edit((queue) => movedKey(queue, key, to))
      },
      removeFromQueue(key: number) {
        edit((queue) => withoutKey(queue, key))
      },
      clearPlayingNext() {
        edit((queue) => withoutAdded(queue))
      },
      //? (Part B) the library's shuffle's next page, or a fresh order - an edit like Play Last
      extendQueue(token: string, tracks: QueueTrack[], next?: Paged) {
        edit((queue) => withMore(queue, token, tracks, next))
      },
      //? (2.0.0-player.64) a queue put back paused, the song shown at `position` - see the interface. Nothing here
      //? loads, fetches or plays: the next play is resume()'s, in its tap
      restoreQueue(queue: UpNextQueue, position: number): UpNextQueue | null {
        if (state.intendsToPlay || !live().paused || state.retryTimer !== undefined) return null
        //? fitted to this device's Repeat, as a Repeat change fits the queue playing
        const next = toppedUp(withRepeat(queue, state.repeat), state.repeat)
        const track = current(next)
        if (!track) return null
        const spare = other()
        if (current(state.queue) || hasSource(live()) || (spare && hasSource(spare))) letGo()
        state.change = null
        state.join = null
        state.heldEdit = null
        state.pendingSeek = null
        //? a refused handover from before can't fire on it
        state.moves += 1
        state.queue = next
        state.retried = false
        state.resumeAt = 0
        newListen()
        const at = Number.isFinite(position) ? Math.max(0, track.duration > 0 ? Math.min(position, track.duration) : position) : 0
        state.parked = { position: at }
        setQueue(next)
        setDuration(track.duration)
        setError(null)
        setPlaying(false)
        setBuffering(false)
        setWrapped(null)
        readSeek({ kind: 'song change' })
        report(at)
        showOnLockScreen(track)
        const media = session()
        if (media) media.playbackState = 'paused'
        updatePositionState()
        return next
      },
    }

    function onTimeUpdate() {
      //? (2.0.0-player.64) an element emptied as a queue was put back says 'timeupdate' as its time goes to 0
      if (state.parked) return
      const audio = live()
      const at = performance.now()
      const stream = liveStream()
      stream?.tick()
      //? the clock ran into the next song of the stream: a song change, seen here - never while a seek
      //? is on its way, when the clock may still say where the element was
      if (catchUp(at)) return
      if (state.join && state.join.waitingAt === null) {
        //? an update after the join with no stall between: the join played through
        const reading = streamReading(state.join.stall)
        setGaps((shown) => withReading(shown, reading))
        state.join = null
      }
      const position = stream ? songPosition() : audio.currentTime
      //? a step of playing from an update that followed another while playing, with no seek or pause
      //? between: the song's own pace against the page's clock, for Debug (2.0.0-player.39)
      if (state.paceFrom && !state.seeked && !state.pausedSinceUpdate && position >= state.lastPosition) {
        state.pace = paceStep(state.pace, { media: position - state.lastPosition, wall: (at - state.lastAt) / 1000 })
      }
      state.paceFrom = !audio.paused
      state.pausedSinceUpdate = false
      timeChange({ position: audio.currentTime, at, playbackRate: audio.playbackRate, seeked: state.seeked })
      const step = listenedStep({
        previous: state.lastPosition,
        now: position,
        elapsed: (at - state.lastAt) / 1000,
        rate: audio.playbackRate,
        seeked: state.seeked,
      })
      state.lastPosition = position
      state.lastAt = at
      state.seeked = false
      report(position)
      readSeek({ kind: 'clock', position, at })

      const { listen, submit } = listenHeard(state.listen, step, songLength())
      state.listen = listen
      const track = current(state.queue)
      if (track && submit) scrobble(track.id, true, listen.startedAt)
      //? (2.0.0-player.57) an Up Next change held for this update, then Repeat's top-up once the song has been heard
      runHeld()
      topUp()
    }

    /**
     * The stream's clock has run into `song`: a song change with nothing starting. The song before
     * is finished first - the last of its listening counted and, if that makes it a play, told to
     * Navidrome under ITS id - then the new one begins, with what was already heard of it counted
     * once. A song passed wholly between two updates is never current and gets no "now playing".
     * The join is read for the readout: 0 ms when it played through (the lab's wall-against-media
     * estimate as a floor), or the stall, when the playhead waited at it for data.
     */
    function crossInto(stream: StreamSource, song: RunSong, at: number) {
      const audio = live()
      const old = stream.song(state.queue.index)
      const oldTrack = current(state.queue)
      const now = Math.max(0, audio.currentTime - song.start)
      const rate = audio.playbackRate
      const split = splitAcrossJoin({
        previous: state.lastPosition,
        oldLength: old?.length ?? 0,
        now,
        elapsed: (at - state.lastAt) / 1000,
        rate,
        seeked: state.seeked,
      })
      if (old && oldTrack) {
        const { listen, submit } = listenHeard(state.listen, split.before, old.length)
        state.listen = listen
        if (submit) scrobble(oldTrack.id, true, listen.startedAt)
      }
      const media = (old ? Math.max(0, old.length - state.lastPosition) : 0) + now
      const stall = state.pausedSinceUpdate || state.seeked ? 0 : joinStallMs({ elapsedMs: at - state.lastAt, media, rate })
      state.join = { stall, waitingAt: state.waitingAt }

      const next = { ...state.queue, index: song.index }
      const track = current(next)!
      cancelRetry()
      state.moves += 1
      state.queue = next
      state.retried = false
      state.resumeAt = 0
      state.listen = listenHeard(NEW_LISTEN, split.after, song.length).listen
      state.lastPosition = now
      state.lastAt = at
      state.seeked = false
      state.pausedSinceUpdate = false
      //? a join played: the stream works, whatever went wrong before
      state.failedStreams = 0
      setQueue(next)
      setDuration(song.length)
      setError(null)
      state.pendingSeek = null
      readSeek({ kind: 'song change' })
      report(now)
      showOnLockScreen(track)
      updatePositionState()
      setWrapped(inStream(stream, song.index, track.id))
      beginListen()
      fitStandby()
      const end = stream.runEnd()
      if (end !== null && song.index >= end) preloadNow()
      //? (2.0.0-player.57) an Up Next change held for the join, and Repeat's top-up - the new listen starts with what
      //? was heard of it already
      runHeld()
      topUp()
    }

    function onEnded() {
      //? a stream ends only at its run's end: a last song too short for any update to have seen it
      //? become current is made current first, or the song after it would be the one played again
      const stream = liveStream()
      const end = stream?.runEnd() ?? null
      if (stream && end !== null && state.queue.index < end) {
        const last = stream.song(end)
        if (last) crossInto(stream, last, performance.now())
      }
      //? before anything moves on: where the clock was when the audio ran out judges the last seek
      const ended = live()
      readSeek({ kind: 'ended', position: songPosition(), at: performance.now(), rate: ended.playbackRate })
      //? (2.0.0-player.57) Repeat on and nothing queued after a song that played to its end - sought there before
      //? topUp()'s 2 s: the list or the song again, queued now. The queue moves on below either way (a new source, or
      //? the standby), so it is set here, not through the stream
      if (state.repeat !== 'off' && nextIndex(state.queue) === null) state.queue = toppedUp(state.queue, state.repeat)
      const index = nextIndex(state.queue)
      if (index === null) {
        state.change = null
        state.intendsToPlay = false
        setPlaying(false)
        const media = session()
        if (media) media.playbackState = 'paused'
        return
      }
      //? timed from here to the next song's clock running, with the switch on or off - the readout
      const endedAt = performance.now()
      const next = { ...state.queue, index }
      //? The moment that matters on a locked phone, straight away either way: the standby
      //? started, or the same element given the next song's source. (A handover iOS refuses
      //? says so later, from play()'s promise - see refusedHandover().)
      const moved = handOver(next, true)
      //? a new source starts its clock at 0, so `from` is 0 the one-element way
      state.change = startChange(endedAt, moved.decision, moved.readyState, moved.from)
      if (moved.decision.kind === 'handover') return
      load(next, true)
    }

    /**
     * The song won't play. What to do about it is afterFailure()'s to say: ask again once for a
     * song that failed to load, then move on to the next as a song ending does - on the same
     * element and straight away, since on a locked phone nothing else will - and stop at the end
     * of the queue, or when nobody meant it to be playing. A song playing from memory is asked
     * for from Navidrome at once instead (afterPlaybackFailure()).
     */
    function onFailure() {
      const audio = live()
      //? an element with no source reports an error too, which is not one worth showing - nor does an
      //? error event whose error a newer load has already cleared
      if (!hasSource(audio) || !audio.error) return
      //? a stream's failure: the stream usually said first, naming the song it was appending; if not,
      //? the song playing is the one to take out of it
      const stream = liveStream()
      if (stream) {
        streamFailed(stream, state.queue.index, 'decode', describeMediaError(audio.error))
        return
      }
      const failed = current(state.queue)
      //? a seek on its way never lands in a song that failed under it
      state.pendingSeek = null
      readSeek({ kind: 'failed' })
      const action = afterPlaybackFailure({
        queue: state.queue,
        code: audio.error?.code ?? 0,
        intendsToPlay: state.intendsToPlay,
        retried: state.retried,
        fromMemory: state.memory.has(audio),
      })
      const media = session()
      setPlaying(false)
      setBuffering(false)
      //? the song the change went to failed before its clock moved: whatever the time comes to,
      //? it includes getting over that, and the readout says so
      if (state.change) state.change = { ...state.change, failed: true }

      if (action.kind === 'stream') {
        //? the copy in memory is what failed: the same song from Navidrome, where it stopped
        state.resumeAt = audio.currentTime || 0
        reload()
        play()
        return
      }

      if (action.kind === 'retry') {
        state.retried = true
        //? a song that stopped part-way picks up where it stopped - see 'loadedmetadata'
        state.resumeAt = audio.currentTime || 0
        setError(describeMediaError(audio.error))
        //? still meant to be playing, and about to be again: the lock screen keeps saying so
        setBuffering(true)
        if (media) media.playbackState = 'playing'
        state.retryTimer = setTimeout(() => {
          state.retryTimer = undefined
          if (state.intendsToPlay) play()
        }, LOAD_RETRY_DELAY_MS)
        return
      }

      //? both named now: load() replaces the source, and with it the element's error
      const words = describeMediaError(audio.error)
      const notice = skipNotice(failed?.title ?? 'a song', audio.error)
      /** On to song `skipTo`, saying which was passed over - or, with none to go on to, stopped, saying `said`. */
      const passOrStop = (skipTo: number | null, said: string) => {
        if (skipTo !== null) {
          load({ ...state.queue, index: skipTo }, true)
          showBriefly(notice)
          return
        }
        state.intendsToPlay = false
        //? the music has stopped: a tap starting it again later is no song change
        state.change = null
        setError(said)
        if (media) media.playbackState = 'paused'
      }

      //? (3.0.29) It wouldn't load twice. The song, or Navidrome? With Navidrome down every song fails this way, and
      //? passing each over ran the whole queue out (asksFirst() in lib/navidromeAsk). deadwax is asked once: only its
      //? plain word that Navidrome is down stops the music here, the queue where it was - anything else, or no
      //? answer in NAVIDROME_ASK_MS, and this song is passed over as it always was. The wait is the retry's own
      //? (state.retryTimer), so whatever calls a retry off - a pause, another song - calls this off too.
      const code = audio.error?.code ?? 0
      if (asksFirst(action, code, state.retried)) {
        const asking = new AbortController()
        const answered = (down: boolean) => {
          if (state.retryTimer !== wait) return
          clearTimeout(wait)
          state.retryTimer = undefined
          asking.abort()
          setBuffering(false)
          if (!state.intendsToPlay) return
          //? the queue as it is now: Up Next may have been changed while deadwax was asked
          const now = afterFailure({ queue: state.queue, code, intendsToPlay: true, retried: true })
          passOrStop(!down && now.kind === 'skip' ? pastCopies(state.queue, now.index) : null, down ? NAVIDROME_DOWN : words)
        }
        const wait = setTimeout(() => answered(false), NAVIDROME_ASK_MS)
        state.retryTimer = wait
        setError(words)
        //? still meant to be playing until deadwax says otherwise: the lock screen keeps saying so
        setBuffering(true)
        if (media) media.playbackState = 'playing'
        navidromeStatus(asking.signal).then((status) => answered(navidromeDown(status)), () => answered(false))
        return
      }

      //? (2.0.0-player.57) past Repeat One's copies of it - asked for again once per copy otherwise; none after
      //? them, and it stops as at the end of the queue (passOrStop)
      const skipTo = action.kind === 'skip' ? pastCopies(state.queue, action.index) : null
      passOrStop(skipTo, words)
    }

    /** The standby's song won't load: when its turn comes, it goes the one-element way. */
    function onStandbyError(element: AirPlayAudio) {
      //? an element with no source reports an error too - the standby being emptied
      if (!hasSource(element) || !state.standby) return
      state.standby.failed = true
    }

    const events: [string, EventListener][] = [
      ['play', () => {
        //? the element playing again by itself - iOS carrying on after a call - is wanted too
        if (!live().paused) state.intendsToPlay = true
        setPlaying(true)
        const media = session()
        if (media) media.playbackState = 'playing'
        updatePositionState()
      }],
      ['pause', () => {
        //? A pause nobody here asked for - a call coming in, headphones coming out - means the
        //? listener has stopped listening, so a song failing now must not start the music
        //? again. One that comes with the song ending or failing (Chromium sends a 'pause' after
        //? the 'error', with the error already set) is the player's to deal with, and doesn't.
        const audio = live()
        if (audio.paused && !audio.ended && !audio.error) {
          state.intendsToPlay = false
          //? and a song change it interrupted - a call arriving at the change - isn't a gap
          state.change = null
        }
        //? any pause but the song's end (which sends one before 'ended') stops the wall clock
        //? being a measure of how long the song played on past its clock
        if (!audio.ended) readSeek({ kind: 'paused' })
        state.pausedSinceUpdate = true
        state.join = null
        setPlaying(false)
        const media = session()
        if (media && !state.intendsToPlay) media.playbackState = 'paused'
        updatePositionState()
      }],
      ['playing', () => {
        setBuffering(false)
        //? a join the stream stalled at: its reading is the stall, now it is over
        if (state.join?.waitingAt != null) {
          const reading = streamReading(Math.max(0, Math.round(performance.now() - state.join.waitingAt)))
          setGaps((shown) => withReading(shown, reading))
          state.join = null
        }
        state.waitingAt = null
        const stream = liveStream()
        //? a stream playing works: failures before it weren't "in a row"
        if (stream) state.failedStreams = 0
        stream?.tick()
        //? with no seek in flight, none is on its way - the second guard, as at 'loadedmetadata'
        if (!live().seeking) state.pendingSeek = null
        beginListen()
        //? NOT the end of a timed song change: WebKit sends 'playing' from inside play() for an
        //? element with data, before any sound - the change ends on the clock (timeChange())
        preloadSoon()
      }],
      ['loadedmetadata', () => {
        //? A second guard: with no seek in flight, none is on its way. seek() only waits on a seek
        //? the element can answer and a failure lets go of it, so nothing should be left by now -
        //? but one left over a new load would never land, and would hold the bar for PENDING_MAX_MS.
        if (!live().seeking) state.pendingSeek = null
        //? a song asked for again after it failed part-way picks up where it stopped
        if (state.resumeAt > 0) {
          const at = state.resumeAt
          state.resumeAt = 0
          readSeek({ kind: 'other seek' })
          seek(at)
        }
      }],
      ['waiting', () => {
        setBuffering(true)
        if (!liveStream()) return
        const at = performance.now()
        state.waitingAt = at
        //? a stall right at a join - WebKit's 'timeupdate' comes just before the 'waiting', so the join
        //? is usually seen first - belongs to the join's reading
        if (state.join && state.join.waitingAt === null && songPosition() < 0.3) state.join.waitingAt = at
      }],
      ['canplay', () => setBuffering(false)],
      ['timeupdate', onTimeUpdate],
      ['durationchange', () => {
        const audio = live()
        //? a stream's duration grows with every append and is never the song's
        if (liveStream()) setDuration(songLength())
        else if (Number.isFinite(audio.duration) && audio.duration > 0) setDuration(audio.duration)
        updatePositionState()
      }],
      //? every seek, whoever asked for it - the scrubber, the lock screen, "previous" restarting -
      //? so the jump it makes is never counted as listening
      ['seeking', () => {
        state.seeked = true
        state.join = null
      }],
      //? Landed. The bar goes back to the element's own clock - unless another seek has gone out
      //? since, which is still on its way. That clock is what the readout calls "the player said":
      //? Safari's says the time asked for even when it lands elsewhere (see lib/scrub).
      ['seeked', () => {
        const audio = live()
        if (audio.seeking) return
        state.pendingSeek = null
        readSeek({ kind: 'seeked', position: songPosition() })
        report(songPosition())
        updatePositionState()
      }],
      ['ended', onEnded],
      ['error', onFailure],
      //? from either element, each keeping its own answer - see routeEvent() and airplayShown()
      ['webkitplaybacktargetavailabilitychanged', () => {}],
      //? AirPlay starting or stopping: a standby is let go of while it plays there, and the next
      //? song got ready again once it stops - see standbyPlan()
      ['webkitcurrentplaybacktargetiswirelesschanged', () => {
        //? a standby still getting the next song, let go as AirPlay starts: its make is taken over at
        //? once, before deadwax sees nobody waiting and stops it
        if (isWireless() && state.standby?.stage === 'fetching' && !live().paused) warmSoon(0)
        fitStandby()
        if (!live().paused) preloadSoon()
      }],
    ]

    //? each element's listeners, each asking routeEvent() whether its event counts
    const attached = new Map<AirPlayAudio, [string, EventListener][]>()
    //? each element's last word on whether an AirPlay device is there
    const airplayAnswers = new Map<AirPlayAudio, boolean>()
    let mounted = false

    function attach(element: AirPlayAudio) {
      if (!mounted || attached.has(element)) return
      const routed: [string, EventListener][] = events.map(([name, handler]) => [name, (event: Event) => {
        const route = routeEvent(name, element === live())
        if (route === 'player') handler(event)
        else if (route === 'standby') onStandbyError(element)
        else if (route === 'availability') {
          //? With remote playback off (a stream) WebKit stops watching for devices on the element and
          //? sends one last 'not-available' - about itself, not the network. Its answer from before stands.
          if (element.disableRemotePlayback) return
          airplayAnswers.set(element, (event as AvailabilityEvent).availability === 'available')
          setAirplay(airplayShown(airplayAnswers.values()))
        }
      }])
      routed.forEach(([name, listener]) => element.addEventListener(name, listener))
      attached.set(element, routed)
    }

    function mount(): () => void {
      mounted = true
      elements.forEach(attach)
      return () => {
        attached.forEach((routed, element) => routed.forEach(([name, listener]) => element.removeEventListener(name, listener)))
        attached.clear()
        state.streams.forEach((stream) => stream.close())
        state.streams.clear()
        state.wrapCheck?.abort()
        state.wrapCheck = null
        for (const warm of [state.warm, state.warmCarried]) {
          if (warm?.timer !== undefined) clearTimeout(warm.timer)
          warm?.controller?.abort()
        }
        state.warm = null
        state.warmCarried = null
        mounted = false
      }
    }

    //? a speed left set from before: the page's element carries it from the start (at 1x, nothing is written)
    applySpeed(elements[0]!)
    //? a switch left on from before: the second element exists from the start, unlocked by the first tap
    if (state.gapless) ensureSpare()

    const handlers: [MediaSessionAction, MediaSessionActionHandler][] = [
      ['play', () => {
        //? (2.0.0-player.64) a queue put back: played from where it stood, as toggle()
        if (state.parked) {
          resume()
          return
        }
        if (!hasSource(live())) return
        //? the lock screen's play, as toggle(): the listener starting the music, not a song change
        state.change = null
        play()
      }],
      ['pause', () => pause()],
      ['previoustrack', () => actions.previous()],
      ['nexttrack', () => actions.next()],
      ['seekto', (details) => {
        if (details.seekTime != null) actions.seek(details.seekTime)
      }],
      //? NOT seekbackward/seekforward - on iOS they take the place of previous and next
    ]

    return { mount, handlers, actions }
  }, [])

  useEffect(() => {
    const { mount, handlers } = engine
    const unmount = mount()

    const media = session()
    for (const [action, handler] of handlers) {
      try {
        media?.setActionHandler(action, handler)
      } catch {
        //? an action this browser doesn't know - it simply won't be offered
      }
    }

    return () => {
      unmount()
      for (const [action] of handlers) {
        try {
          media?.setActionHandler(action, null)
        } catch {
          // as above
        }
      }
    }
  }, [engine])

  return {
    queue,
    track: current(queue),
    //? (2.0.0-player.57) the queue's - Shuffle belongs to what is playing, Repeat to the device
    shuffle: queue.upNext?.shuffle ?? false,
    repeat,
    playing,
    buffering,
    duration,
    error,
    airplay,
    gapless,
    maxRate,
    gaps,
    lastSeek,
    wrapped,
    ...engine.actions,
  }
}

/** The playing position, re-rendering only whatever calls this - several times a second. */
export function usePosition(player: Player): number {
  const [position, setPosition] = useState(() => player.position())
  useEffect(() => player.onPosition(setPosition), [player.onPosition])
  return position
}

/** The speed (2.0.0-player.39), re-rendering only whatever calls this - as the fader moves it. */
export function useSpeed(player: Pick<Player, 'speed' | 'onSpeed'>): number {
  const [speed, setSpeed] = useState(() => player.speed())
  useEffect(() => {
    setSpeed(player.speed())
    return player.onSpeed(setSpeed)
  }, [player.onSpeed])
  return speed
}
