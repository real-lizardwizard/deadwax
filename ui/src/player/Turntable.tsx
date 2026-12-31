import { useEffect, useMemo, useRef, useState } from 'preact/hooks'

import { eventTime, pointerSamples } from '../lib/deckClock'
import { clock, keyTarget } from '../lib/scrub'
import { levels, type LevelledTrack } from '../lib/loudness'
import { isFlac, resamples } from '../lib/streamWrap'
import {
  ARM, ARM_PARTS, PLATTER, RECORD, STAGE, across, armAngle, armMove, armStart, dragEnd, dragFor, moved, needleAt,
  placeCircle, placePoint, preview, previewWords, recordMove, recordStart, samePreview, shownTime, silentNote, soundless, timeLine,
  type Box, type Drag, type Preview, type RecordDrag,
} from '../lib/turntable'
import { Cover } from './Cover'
import { Deck, deckReport, onDeckReport, wakeDeckAudio, type DeckHost } from './deck'
import { watchDeck } from './deckIntent'
import { SpeedFader, type SpeedPlayer } from './SpeedFader'
import { usePosition, type Player } from './usePlayer'

/** The lifted head's shadow's blur (2.1.19). One id for every turntable on a page: each draws the same filter. */
const HEAD_SHADOW = 'app-tt-head-shadow'

/** What the drag says in place of the song's position - the time line under the song shows it. */
export type TurntablePreview = Preview | null

/**
 * What the turntable reads of the player - all it reads (2.0.0-player.36): Now Playing hands it the app's
 * own player, and the test bench at /player/lab/ a small one of its own, playing a song it made. The
 * speed (2.0.0-player.39) only where the player has one - the app's, which the motor follows; the
 * bench's has none, and its turntable turns at 33 1/3.
 */
export type TurntablePlayer = Pick<Player, 'track' | 'playing' | 'duration' | 'maxRate' | 'position' | 'onPosition' | 'toggle' | 'seek'>
  & Partial<Pick<Player, 'speed' | 'onSpeed'>>

/** Where the turntable's windows come from instead of deadwax: the test bench's (DeckHost's `window`). */
export type WindowSource = NonNullable<DeckHost['window']>

const DEG = 180 / Math.PI

/** Whether the page is showing: false on a locked phone, or with the app in the background. */
function useVisible(): boolean {
  const [visible, setVisible] = useState(() => document.visibilityState !== 'hidden')
  useEffect(() => {
    const onChange = () => setVisible(document.visibilityState !== 'hidden')
    document.addEventListener('visibilitychange', onChange)
    return () => document.removeEventListener('visibilitychange', onChange)
  }, [])
  return visible
}

/** A song's kind in capitals, for Debug's "Turntable sound": FLAC, MP3. */
function kindOf(track: { suffix?: string | null | undefined; contentType?: string | null | undefined }): string {
  if (track.suffix) return track.suffix.toUpperCase()
  const type = (track.contentType ?? '').split(';')[0]!.trim().toLowerCase()
  return type.startsWith('audio/') ? type.slice('audio/'.length).replace(/^x-/, '').toUpperCase() : ''
}

/**
 * Now Playing as a turntable (2.0.0-player.11), on the phone: a record on a platter and a tonearm,
 * drawn from the Turntable board's geometry (lib/turntable.ts - the drawing and the finger's maths
 * are one set of numbers). James asked for it, "as long as it has the disc art on the 'record'" - and
 * then (2.0.0-player.14) "can we add momentum to the disc as well?" and "And the audio will speed up
 * and slow down with it?": the deck (player/deck.ts) is the platter's movement and the record's own
 * sound, and this tells it what the hand does.
 *
 * - THE RECORD's face is the album's CD art - deadwax's own disc.<ext>, or disc<N>.<ext> for the
 *   playing song's disc of a set, found by /deadwax/library/disc_art/navidrome - and, when there
 *   is none (a 404, or while it loads), plain black vinyl with the album's cover as the label. The
 *   deck turns it, frame by frame: 33 1/3 rpm while the song plays, spinning up on play and down on
 *   pause, coasting after a flick - and not at all while Now Playing is closed or the page is hidden
 *   (a locked phone), nor under reduced motion. It writes the face's angle straight onto it.
 * - A TAP on it plays or pauses: the click, in the tap, as the transport's button does. A pause from
 *   it winds the record's sound down with the platter (You > Playback's "Pause winds the record
 *   down"), and the song is sought to where that stops; a play while the record coasts or winds down
 *   with its sound is sought first to where the record is (`resuming`), so nothing heard is skipped.
 * - TURNING it moves the song 1.8 s a turn, backwards too. Until the record can sound where it is (an
 *   audio context made in a tap, a voice ready to play it, and a window of the song there in it:
 *   `live`, 2.0.0-player.16), exactly as 2.0.0-player.11 did: silent, the song playing on under
 *   the finger, moved where it lets go - and the record stopped under the finger (the deck's
 *   `holdStill`, where .11's CSS spin paused); a record still coasting from a flick is caught as ever, the
 *   flick having paused the song already. Once it can, the press is the deck's: the record is taken as
 *   the press moves past a tap or rests longer than one, the song pauses, the record's sound follows
 *   the hand, and letting go hands the platter the hand's speed - the deck says where the song lands,
 *   which this seeks to as the finger lets go, and plays it from there when there is no coast to wait
 *   for. The deck is handed every sample a move carries - each of its coalesced events, in order - with
 *   the time the event gives it, never when the handler ran (2.0.0-player.24: the record's sound follows
 *   the hand's own samples) - those inside a tap's few pixels too, which it keeps (2.0.0-player.40): a
 *   press taken by moving is taken from the press, heard from when the finger went down, its turn (the
 *   record's place, and so the time line's) counting from the press - the face carrying on from where it was
 *   drawn as the slop was crossed (the deck's angle less the turn this adds). The click after a turn - or
 *   after the record was taken - is not a tap.
 * - THE ARM moves in from the outer groove as the song plays, following the song's position
 *   (usePosition, like the scrubber - no timer of its own) or, while the deck has the record, the
 *   time the deck shows. Dragged, it goes anywhere in the song, seeking where it lets go - and while
 *   it is held, it and the time line follow the finger, whatever the deck is doing; to the
 *   keyboard and VoiceOver it is a slider, stepping as the scrubber does. Pointer capture on both
 *   drags; a cancel seeks nowhere; a second finger starts nothing.
 * - A drag is measured in the stage's box as the press found it, so nothing that moves the layout
 *   under a still finger moves the song.
 * - Neither starts the sheet's drag to close: they are not inside its grip (NowPlaying.tsx).
 * - Every release, and every tap, wakes the deck's audio context - "the first release resumes it".
 * - THE SPEED FADER (2.0.0-player.39, player/SpeedFader.tsx) stands at the right of the platter, as a
 *   deck's pitch control: the player's speed, 0.25x to 2x - which the deck's motor follows (told here as
 *   it changes), so the platter turns at it and a let-go record comes back to it.
 * - No hint and no coach mark (James: "the instructions for how to use it are a little annoying"). One line only
 *   when a turn finds the record silent for good on this song (2.0.7, lib/turntable.ts silentNote): not a FLAC, or
 *   no Web Audio here - told to Now Playing (`onSilent`), which lays it where a failure goes, from the first turn
 *   of the song until the song changes.
 *
 * A leaf: the player and the disc art's address come as props. `onPreview` tells Now Playing what
 * the drag says, for the time line under the song's name; `deck` hands Now Playing this turntable's
 * deck, for the transport's pause to wind down too.
 */
export function Turntable({
  player,
  open,
  discArt,
  onPreview,
  windDown = true,
  deck: deckRef,
  windowSource,
  fader,
  onSilent,
}: {
  player: TurntablePlayer
  /** Now Playing is open - closed, the record stops */
  open: boolean
  /** the CD art to draw on the record, or null for the plain one */
  discArt: string | null
  onPreview: (next: TurntablePreview) => void
  /** You > Playback's "Pause winds the record down" */
  windDown?: boolean
  /** where Now Playing finds this turntable's deck */
  deck?: { current: Deck | null }
  /** the test bench's windows of the song it made (2.0.0-player.36) - read as the turntable mounts; the
   *  app gives none, and the windows are deadwax's */
  windowSource?: WindowSource
  /** the speed fader's player (2.0.0-player.39): Now Playing's, the app's own - the bench gives none, and
   *  draws no fader */
  fader?: SpeedPlayer | null
  /** (2.0.7) the line for a record a turn found silent for good on this song (SILENT_WORDS), or null */
  onSilent?: (note: string | null) => void
}) {
  //? usePosition reads only position() and onPosition() of what it is handed
  const position = usePosition(player as Player)
  //? the song's position as last drawn: a release seeks from it, so it lands where the time line said
  const drawnAt = useRef(position)
  drawnAt.current = position
  //? the player as last rendered, for the deck, whose callbacks outlive a render
  const latest = useRef(player)
  latest.current = player
  //? the test bench's window source as last rendered
  const windows = useRef(windowSource)
  windows.current = windowSource
  const visible = useVisible()
  //? the stage's own box, where every point of the drawing is placed from
  const frame = useRef<SVGSVGElement>(null)
  //? the face the deck turns, frame by frame
  const face = useRef<HTMLSpanElement>(null)
  //? the drag in a ref as well as in state: a move and the release can both come before the render
  //? between them, and the release must seek where the last move put it (the scrubber's rule)
  const held = useRef<Drag | null>(null)
  const [drag, setDragShown] = useState<Drag | null>(null)
  //? the stage's box as the press found it - the whole drag is measured in it
  const pressBox = useRef<Box | null>(null)
  //? how far the hand has turned the record, degrees - it stays where the hand left it
  const [turn, setTurn] = useState(0)
  //? the click after a turn is not a tap; reset by the next press, since not every turn has a click
  const turned = useRef(false)
  //? whether the press under way is the deck's - the record could sound when it began - or .11's
  const live = useRef(false)
  //? what the deck shows while it has the record, and what Now Playing was last told
  const [deckShown, setDeckShown] = useState<{ at: number; scrubbing: boolean } | null>(null)
  const deckShownRef = useRef(deckShown)
  const said = useRef<TurntablePreview>(null)
  //? (2.0.7) the song a turn found the record silent on (not the deck's press), and whether this browser can sound
  //? the record at all - told as the deck's report changes, a boolean, so nothing else redraws this
  const [turnedSilent, setTurnedSilent] = useState<string | null>(null)
  const [noAudio, setNoAudio] = useState(() => soundless(deckReport()))
  useEffect(() => onDeckReport((report) => setNoAudio(soundless(report))), [])
  const [failedArt, setFailedArt] = useState<string | null>(null)
  const [loadedArt, setLoadedArt] = useState<string | null>(null)

  const length = player.duration || 0
  const track = player.track?.id ?? ''

  const say = (next: TurntablePreview) => {
    if (samePreview(said.current, next)) return
    said.current = next
    onPreview(next)
  }

  //? what the time line is told: an arm held shows where the finger has it, whatever the deck is doing
  //? (the deck stops showing as the arm is taken - armTaken); otherwise what the deck shows, if anything
  const setDrag = (next: Drag | null) => {
    held.current = next
    setDragShown(next)
    if (!deckShownRef.current || next?.kind === 'arm') say(preview(next))
  }

  //? The deck's two moves of the song, by the player's own toggle - the only ones made outside a tap
  //? or a release (deck.ts says why each is allowed): pause the song as a hand takes the record, and
  //? play it as the motor has the platter back at speed after a coast - or as a press the deck can't
  //? take catches that run back to speed (its holdStill, from the press).
  const holdSong = () => {
    if (latest.current.playing) latest.current.toggle()
  }
  const resumeSong = () => {
    if (!latest.current.playing) latest.current.toggle()
  }

  const deck = useMemo(() => {
    const host: DeckHost = {
      song: () => {
        const now = latest.current
        const playing = now.track
        if (!playing) return null
        //? the cap the player asks for this song at, so its window is cut from the very copy it plays
        const maxRate = resamples(playing, now.maxRate ?? 'original', 'raw') ? 48000 : null
        //? (2.0.0-player.62) and at the level it plays at, so the record sounds as the song does
        const level = levels(playing, 'raw') ? (playing as LevelledTrack).level ?? null : null
        //? a song the test bench made has windows whatever it is: the bench makes them
        return { id: playing.id, length: now.duration || 0, flac: !!windows.current || isFlac(playing), kind: kindOf(playing), maxRate, level }
      },
      playing: () => latest.current.playing,
      position: () => latest.current.position(),
      onPosition: (listener) => latest.current.onPosition(listener),
      hold: () => holdSong(),
      resume: () => resumeSong(),
      turnFace: (degrees) => {
        if (face.current) face.current.style.transform = `rotate(${+degrees.toFixed(2)}deg)`
      },
      show: (at, scrubbing) => {
        //? to a fiftieth of a second: the time line says whole seconds, and the arm moves less than a
        //? pixel in that - no render a frame for nobody
        const next = at === null ? null : { at: Math.round(at * 50) / 50, scrubbing }
        const before = deckShownRef.current
        if (before === next || (before && next && before.at === next.at && before.scrubbing === next.scrubbing)) return
        deckShownRef.current = next
        setDeckShown(next)
        say(next && held.current?.kind !== 'arm' ? { how: 'deck', at: next.at, scrubbing: next.scrubbing } : preview(held.current))
      },
      grabbed: () => {
        //? the record taken - by a press resting, or caught coasting: the click after it is no tap,
        //? and the hand's turn counts from here
        turned.current = true
        const now = held.current
        if (now?.kind === 'record') setDrag(Object.assign({}, now, { offset: 0 }))
      },
    }
    //? the test bench's windows (2.0.0-player.36): only where it gives them, so the app's deck asks deadwax
    if (windows.current) host.window = (song, from, seconds, signal) => windows.current!(song, from, seconds, signal)
    return new Deck(host)
  }, [])

  //? every opening looks for the CD art again: a failure is remembered only while Now Playing stays
  //? open, so art saved since (Get CD art), or a Navidrome that was down, is found by the next one -
  //? a turntable left mounted across a close (the setting says Turntable) included
  useEffect(() => {
    if (open) setFailedArt(null)
  }, [open])

  //? the deck shows while Now Playing is open and the page in sight; hidden, its sound is suspended
  useEffect(() => deck.setShowing(open && visible), [open, visible])
  useEffect(() => deck.playingChanged(player.playing), [player.playing])
  useEffect(() => deck.setWindDown(windDown), [windDown])
  //? the player's speed is the motor's (2.0.0-player.39): told as the turntable mounts, and as it changes
  useEffect(() => {
    const now = latest.current
    if (!now.speed || !now.onSpeed) return undefined
    deck.speedChanged(now.speed())
    return now.onSpeed((speed) => deck.speedChanged(speed))
  }, [])

  //? the song changed under the finger: the drag was for the song before, and seeks nowhere - nor
  //? does anything the deck had of it. (2.1.12) Nor does lifting it do anything to the new song: the click
  //? after a press on the record that the song changed under is no tap - a still one included, whose click
  //? paused the new song - so the new song is left as the change left it, playing or not
  useEffect(() => {
    const now = held.current
    if (now && !dragFor(now, track)) {
      if (now.kind === 'record') turned.current = true
      setDrag(null)
    }
    deck.songChanged(track)
  }, [track])

  //? the deck for Now Playing while this shows; gone (the look switched, the song ended with nothing
  //? after it): nothing is previewed any more, and the deck's audio context is closed
  useEffect(() => {
    if (deckRef) deckRef.current = deck
    //? (3.0.31) a record held from playing is a song playing, to whatever would replace a paused queue
    const meant = () => deck.meantToPlay()
    watchDeck(meant)
    return () => {
      if (deckRef && deckRef.current === deck) deckRef.current = null
      watchDeck(null)
      deck.destroy()
      onPreview(null)
    }
  }, [])

  //? (2.0.7) the silent record's line, from the first turn of the song until the song changes - only for a silence
  //? that lasts (not a FLAC, no Web Audio), told to Now Playing as it changes and taken back as this goes
  const silent = turnedSilent === track && track ? silentNote(!!windows.current || (player.track ? isFlac(player.track) : false), noAudio) : null
  useEffect(() => onSilent?.(silent), [silent])
  useEffect(() => () => onSilent?.(null), [])

  //? the arm held wins: it shows where the finger has it, and is where letting go will go
  const previewing = deckShown && drag?.kind !== 'arm' ? ({ how: 'deck', at: deckShown.at, scrubbing: deckShown.scrubbing } as const) : preview(drag)
  const shown = shownTime(previewing, position, length)

  const box = (): Box => {
    const rect = frame.current!.getBoundingClientRect()
    return { left: rect.left, top: rect.top, width: rect.width, height: rect.height }
  }
  const pressable = (event: PointerEvent) => event.isPrimary && !(event.pointerType === 'mouse' && event.button !== 0)

  const onRecordDown = (event: PointerEvent) => {
    if (!pressable(event)) return
    //? a new press: a turn before it that no click followed is forgotten (a second finger is no
    //? press - it would forget the turn the first is still making)
    turned.current = false
    ;(event.currentTarget as HTMLElement).setPointerCapture(event.pointerId)
    pressBox.current = box()
    live.current = deck.live()
    setDrag(recordStart(event.pointerId, track, event.clientX, event.clientY, pressBox.current))
    //? the deck's press - or .11's, under which the record stops under the finger, as .11's spin did
    if (live.current) deck.pressed(eventTime(event.timeStamp, performance.now()))
    else deck.holdStill(true)
  }
  const onArmDown = (event: PointerEvent) => {
    if (!length || !pressable(event)) return
    ;(event.currentTarget as HTMLElement).setPointerCapture(event.pointerId)
    pressBox.current = box()
    deck.armTaken()
    setDrag(armStart(event.pointerId, track, event.clientX, event.clientY))
  }
  const onMove = (event: PointerEvent) => {
    const now = held.current
    if (!now) return
    const within = pressBox.current ?? box()
    if (now.kind === 'record' && live.current) {
      //? the deck's press: the turn counts from where the record was taken, the song paused there. Every
      //? sample the move carries (the coalesced ones a browser keeps, in order) goes to the deck with its
      //? own time - when the finger was there, not when this ran (2.0.0-player.24)
      let turning: Drag = now
      for (const sample of pointerSamples(event, performance.now())) {
        const step = recordMove(turning, event.pointerId, sample.x, sample.y, within, length, deck.taken() ? deck.anchor() : drawnAt.current)
        if (step === turning || step?.kind !== 'record') continue
        const next: RecordDrag = step
        if (!deck.taken()) {
          //? inside a tap's few pixels the deck only keeps the sample - it may yet be a tap; past them the
          //? record is taken FROM THE PRESS (2.0.0-player.40): heard from when the finger went down, every
          //? sample since handed on, and its turn counting from the press - the offset is kept
          deck.touched(sample.time, next.turned, next.offset)
          if (moved(next)) deck.takeOver(sample.time, true)
        }
        if (deck.taken()) deck.hand(sample.time, next.turned, deck.anchor() + next.offset)
        if (moved(next)) turned.current = true
        turning = next
      }
      if (turning !== now) setDrag(turning)
      return
    }
    const next = now.kind === 'record'
      ? recordMove(now, event.pointerId, event.clientX, event.clientY, within, length, drawnAt.current)
      : armMove(now, event.pointerId, event.clientX, event.clientY, within, length, drawnAt.current)
    if (next === now) return
    //? a turn past a tap: the click after it is not a tap, however the drag ends - even dropped by
    //? the song changing under it, when no release says so and a mouse's click still comes
    if (next?.kind === 'record' && moved(next)) {
      turned.current = true
      //? (2.0.7) .11's silent turn: the first of the song is when its silence is noticed
      if (turnedSilent !== track) setTurnedSilent(track)
    }
    setDrag(next)
  }
  const onRelease = (how: 'up' | 'cancel') => (event: PointerEvent) => {
    const now = held.current
    //? a release is a gesture WebKit counts: the deck's sound may start from it
    if (how === 'up' && now && now.pointer === event.pointerId) wakeDeckAudio()
    if (now?.kind === 'record' && live.current && now.pointer === event.pointerId) {
      const taken = deck.taken()
      //? the event's own time, as the hand's samples have theirs - the page's clock where some WebKit
      //? gives the stamp on another (eventTime)
      const { seek, play } = deck.release(eventTime(event.timeStamp, performance.now()), how)
      //? the record stays where the hand left it - a record held still and then nudged a few pixels
      //? included - and the click that may follow isn't a tap
      if (how === 'up' && (moved(now) || taken)) {
        setTurn((before) => before + now.turned * DEG)
        turned.current = true
      }
      setDrag(null)
      //? where the platter will stop, or be back at speed - sought now, while it coasts there; and a
      //? song with no coast to wait for plays from there in this very release
      if (seek !== null && length) player.seek(seek)
      if (play && !player.playing) player.toggle()
      return
    }
    //? .11's press let go: the record turns on from where the finger held it
    if (now?.kind === 'record' && now.pointer === event.pointerId) deck.holdStill(false)
    const { drag: next, seek, wasDrag } = dragEnd(now, event.pointerId, how, drawnAt.current, length)
    if (next === now) return
    //? a turn let go: the record stays turned, and the click that may follow isn't a tap
    if (now?.kind === 'record' && wasDrag && how === 'up') {
      setTurn((before) => before + now.turned * DEG)
      turned.current = true
    }
    setDrag(next)
    if (seek !== null && length) player.seek(seek)
  }
  //? THE TAP: play or pause, straight from the click - nothing awaited before it. A pause winds the
  //? record down when the deck can (it returns where that stops, and the song is sought there); a play
  //? while the record coasts or winds down with its sound starts from where the record is (the deck
  //? says where, and the song is sought there first)
  const onRecordClick = () => {
    wakeDeckAudio()
    if (turned.current) {
      turned.current = false
      return
    }
    if (player.playing) {
      const landing = deck.pausing()
      player.toggle()
      if (landing !== null && length) player.seek(landing)
    } else {
      const from = deck.resuming()
      if (from !== null && length) player.seek(from)
      player.toggle()
    }
  }
  const onArmKey = (event: KeyboardEvent) => {
    const target = keyTarget(event.key, shown, length)
    if (target === null) return
    event.preventDefault()
    player.seek(target)
  }

  //? the hand's turn, once the press is a drag - or the deck has taken the record, by a press that
  //? rested, when every pixel of the hand turns it
  const handTurn = turn + (drag?.kind === 'record' && (moved(drag) || (live.current && deck.taken())) ? drag.turned * DEG : 0)
  const needle = needleAt(shown, length)
  const lifted = drag?.kind === 'arm'
  const art = discArt && discArt !== failedArt ? discArt : null
  const { bar, head, weight } = ARM_PARTS
  const headBox = { x: ARM.x + head.from, y: ARM.y - head.thick / 2, width: head.length, height: head.thick, rx: head.radius }

  return (
    <div class="app-tt">
      <div class="app-tt-stage" style={{ '--app-tt-aspect': String(STAGE.width / STAGE.height) }}>
        <svg ref={frame} class="app-tt-layer" viewBox={`0 0 ${STAGE.width} ${STAGE.height}`} aria-hidden="true">
          <circle class="app-tt-platter" cx={PLATTER.x} cy={PLATTER.y} r={PLATTER.r} />
        </svg>

        <button
          type="button"
          class="app-tt-record"
          style={placeCircle(RECORD)}
          aria-label={player.playing ? 'The record: a tap pauses the song' : 'The record: a tap plays the song'}
          onPointerDown={onRecordDown}
          onPointerMove={onMove}
          onPointerUp={onRelease('up')}
          onPointerCancel={onRelease('cancel')}
          //? capture lost without an up is a cancel too; after an up the drag is gone already
          onLostPointerCapture={onRelease('cancel')}
          onClick={onRecordClick}
          //? a mouse on the disc art would otherwise drag the IMAGE away, and cancel the pointer
          onDragStart={(event) => event.preventDefault()}
        >
          <span class="app-tt-turn" style={{ transform: `rotate(${+handTurn.toFixed(2)}deg)` }}>
            {/* turned by the deck, straight onto the element - never a style here, which a render would undo */}
            <span ref={face} class={`app-tt-face${art && art === loadedArt ? ' has-art' : ''}`}>
              <Cover id={player.track?.coverArt} size={300} class="app-tt-label" />
              {art && (
                <img
                  class="app-tt-disc"
                  src={art}
                  alt=""
                  decoding="async"
                  draggable={false}
                  onLoad={() => setLoadedArt(art)}
                  onError={() => setFailedArt(art)}
                />
              )}
              <span class="app-tt-grooves" />
              <span class="app-tt-spindle" />
            </span>
          </span>
        </button>
        <span class="app-tt-sheen" style={placeCircle(RECORD)} aria-hidden="true" />

        {/* the speed fader, beside the platter - under the arm, whose handle wins where they meet */}
        {fader && <SpeedFader player={fader} />}

        <svg class="app-tt-layer" viewBox={`0 0 ${STAGE.width} ${STAGE.height}`} aria-hidden="true">
          <defs>
            <filter id={HEAD_SHADOW} x="-50%" y="-50%" width="200%" height="200%">
              <feGaussianBlur stdDeviation={ARM_PARTS.lift.shadow} />
            </filter>
          </defs>
          <g class={`app-tt-arm${lifted ? ' is-lifted' : ''}`} transform={`rotate(${+armAngle(shown, length).toFixed(3)} ${ARM.x} ${ARM.y})`}>
            <rect class="app-tt-weight" x={ARM.x + weight.from} y={ARM.y - weight.thick / 2} width={weight.length} height={weight.thick} rx={weight.radius} />
            <rect class="app-tt-bar" x={ARM.x} y={ARM.y - bar.thick / 2} width={ARM.reach} height={bar.thick} rx={bar.radius} />
            {/* the head and its shadow, grown together about the head's middle while the arm is held
                (2.1.19) - never moved off the bar */}
            <g class="app-tt-headset" style={lifted ? { transform: `scale(${ARM_PARTS.lift.scale})` } : undefined}>
              <rect class="app-tt-head-shadow" filter={`url(#${HEAD_SHADOW})`} {...headBox} />
              <rect class="app-tt-head" {...headBox} />
            </g>
          </g>
          <circle class="app-tt-pivot" cx={ARM.x} cy={ARM.y} r={ARM_PARTS.base - ARM_PARTS.baseEdge / 2} stroke-width={ARM_PARTS.baseEdge} />
        </svg>

        {/* the arm, to a finger: taken by its head, round the needle. To the keyboard and to
            VoiceOver (whose swipe up and down WebKit sends as arrow keys), the song's position,
            stepping as the scrubber does */}
        <div
          class={`app-tt-handle${lifted ? ' is-held' : ''}`}
          role="slider"
          tabIndex={length ? 0 : -1}
          aria-label="Tonearm: position in the song"
          aria-valuemin={0}
          aria-valuemax={Math.round(length)}
          aria-valuenow={Math.round(shown)}
          aria-valuetext={`${clock(shown)} of ${clock(length)}`}
          aria-disabled={!length}
          style={{ ...placePoint(needle), width: across(ARM_PARTS.handle) }}
          onPointerDown={onArmDown}
          onPointerMove={onMove}
          onPointerUp={onRelease('up')}
          onPointerCancel={onRelease('cancel')}
          onLostPointerCapture={onRelease('cancel')}
          onKeyDown={onArmKey}
        />
      </div>
    </div>
  )
}

/**
 * The line under the song's name in the turntable's Now Playing, in place of the scrubber: "2:31 of
 * 7:05", and while the record is turned or the arm held, where letting go will go - and while the
 * deck has the record, where it is ("Scrubbing" while a hand or a flick moves it). One line, a fixed
 * height, so nothing under it moves (see NowPlaying).
 */
export function TurntableTime({
  player,
  previewing,
}: {
  player: TurntablePlayer
  previewing: TurntablePreview
}) {
  const position = usePosition(player as Player)
  const length = player.duration || 0
  return <p class="app-tt-time">{timeLine(shownTime(previewing, position, length), length, previewWords(previewing))}</p>
}
