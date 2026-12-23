import { useEffect, useRef, useState } from 'preact/hooks'

import type { ReplaceAnswer, ReplaceSeen } from '../api/types'
import { GET_OFF, can, gets } from '../lib/permissions'
import { NOT_NOW, REPLACE_ANYWAY_QUESTION, REPLACE_OFF, TO_REPLACE, questionStands, seenCopy, type AskedOver, type ReplaceButton } from '../lib/replaceCopy'
import type { RequestRow } from '../lib/requestsView'
import { CloseIcon, PlayIcon } from '../player/icons'
import { TELL } from '../lib/errorWords'
import { seesDetail, useAccess } from './access'
import { errorLine } from './ErrorNote'

/**
 * A download, drawn as the Requests board draws it (2.0.0-player.12): a card for one on its way or
 * needing attention, a plain row for one done, and Home's Arriving card. Every word comes from the
 * row (lib/requestsView.ts); these only lay it out, and hand a tap to the page.
 *
 * Leaves: they take props, and read no context (the fake-Preact sims have none).
 */

/**
 * The pressing's cover from the Cover Art Archive, or a plain tile - with no release id, while it
 * loads nothing, and when it fails: offline, or an album the Archive has no picture for. It
 * remembers WHICH address failed, as player/Cover.tsx does, so a row that moves on (next peer, a
 * poll) never keeps a blank from the one before.
 */
export function JobCover({ src, large = false }: { src: string | null; large?: boolean }) {
  const [failed, setFailed] = useState<string | null>(null)
  const shown = src && src !== failed ? src : null
  const cls = `app-job-cover${large ? ' is-large' : ''}`
  return shown ? (
    <img class={cls} src={shown} alt="" loading="lazy" decoding="async" onError={() => setFailed(shown)} />
  ) : (
    <span class={`${cls} is-empty`} aria-hidden="true" />
  )
}

/** The thin sunken bar with the purple fill. Its words are beside it, so it is only drawn. */
export function JobBar({ progress }: { progress: number }) {
  return (
    <span class="app-bar" aria-hidden="true">
      <span class="app-bar-fill" style={{ width: `${progress}%` }} />
    </span>
  )
}

/**
 * What a card with a ✕ takes. A tap on the ✕ is the page's to interpret (Requests.tsx): it cancels
 * at once, or - with "Confirm before cancelling" on - asks first, IN the card (`asking`): a line
 * saying what it costs, "Keep it" and "Cancel download" (with logins on, the row's own words - "Leave
 * it" on a download somebody else waits for too, an admin's "Cancel for everyone": lib/perPerson.ts
 * cancelWords, 2.0.0-player.49). Never window.confirm(): a blocking dialog
 * holds the page's JavaScript, and this page plays the music - the next song, a stream's refill and
 * the lock screen's controls would all wait for it.
 */
export interface CancelProps {
  /** the ✕ tapped */
  onCancel: (row: RequestRow) => void
  /** this card is asking "cancel it?" */
  asking?: boolean
  /** "Keep it": stop asking */
  onKeep?: () => void
  /** "Cancel download": cancel it */
  onConfirm?: (row: RequestRow) => void
}

const confirmId = (row: RequestRow) => `app-confirm-${row.key}`

/**
 * ✕ - a tap target tall, the board's 32px box drawn inside it. It opens the card's question (and a
 * second tap closes it), so it says it is expanded while that shows. While its cancel is on its
 * way it waits, aria-disabled rather than disabled: a disabled button drops the focus a keyboard
 * or VoiceOver had on it, and the tap is refused here instead. Named for what it does: "Leave …" on
 * a download somebody else waits for too, whose cancel only withdraws your request (2.0.0-player.49).
 */
function CancelButton({ row, onCancel, asking = false }: { row: RequestRow; onCancel: (row: RequestRow) => void; asking?: boolean }) {
  if (!row.cancel) return null
  const waiting = row.cancel === 'cancelling'
  return (
    <button
      type="button"
      class="app-job-cancel"
      aria-label={`${row.cancelWords.leaves ? 'Leave' : 'Cancel'} ${row.title}`}
      aria-disabled={waiting}
      aria-expanded={asking}
      {...(asking ? { 'aria-controls': confirmId(row) } : {})}
      onClick={() => {
        if (!waiting) onCancel(row)
      }}
    >
      <span class="app-job-cancel-face">
        <CloseIcon class="app-job-cancel-icon" />
      </span>
    </button>
  )
}

/** The card's question, under its words: what a cancel costs, and the two answers. */
function CancelConfirm({
  row,
  onKeep,
  onConfirm,
}: {
  row: RequestRow
  onKeep: (() => void) | undefined
  onConfirm: ((row: RequestRow) => void) | undefined
}) {
  return (
    <div class="app-job-confirm" id={confirmId(row)} role="group" aria-label={`${row.cancelWords.leaves ? 'Leave' : 'Cancel'} ${row.title}?`}>
      <span class="app-job-confirm-text">{row.cancelWords.question}</span>
      <div class="app-job-actions">
        <button type="button" class="app-job-action is-secondary" onClick={() => onKeep?.()}>
          <span class="app-job-action-label">Keep it</span>
        </button>
        <button type="button" class="app-job-action is-secondary is-danger" onClick={() => onConfirm?.(row)}>
          <span class="app-job-action-label">{row.cancelWords.action}</span>
        </button>
      </div>
    </div>
  )
}

const toneClass = (row: RequestRow) => (row.lineTone === 'plain' ? '' : ` is-${row.lineTone}`)

const asked = (row: RequestRow, asking: boolean) => asking && row.cancel === 'ready'

/** Downloading: the bigger cover, who and from where, the bar, and "6 of 10 files · 1.8 MB/s". */
export function DownloadingCard({ row, onCancel, asking = false, onKeep, onConfirm }: { row: RequestRow } & CancelProps) {
  const question = asked(row, asking)
  return (
    <div class={`app-card app-job is-downloading${row.dimmed ? ' is-dimmed' : ''}${question ? ' is-asking' : ''}`}>
      <JobCover src={row.cover} large />
      <div class="app-job-body">
        <span class="app-job-title" dir="auto">{row.title}</span>
        <span class="app-job-line" dir="auto">{row.line}</span>
        {row.askedBy && <span class="app-job-line" dir="auto">{row.askedBy}</span>}
        {row.replace?.note && <span class="app-job-line" dir="auto">{row.replace.note}</span>}
        {row.notice && <span class="app-job-line is-warning" dir="auto">{row.notice}</span>}
        <JobBar progress={row.progress} />
        <span class="app-job-data">{row.data}</span>
      </div>
      <CancelButton row={row} onCancel={onCancel} asking={question} />
      {question && <CancelConfirm row={row} onKeep={onKeep} onConfirm={onConfirm} />}
    </div>
  )
}

/**
 * Waiting: who and from where, and its place - "#4 in their queue", "starting", "asking slskd…" -
 * in amber when the peer has already refused some of its files.
 */
export function WaitingCard({ row, onCancel, asking = false, onKeep, onConfirm }: { row: RequestRow } & CancelProps) {
  const question = asked(row, asking)
  return (
    <div class={`app-card app-job${row.dimmed ? ' is-dimmed' : ''}${question ? ' is-asking' : ''}`}>
      <JobCover src={row.cover} />
      <div class="app-job-body">
        <span class="app-job-title" dir="auto">{row.title}</span>
        <span class={`app-job-line${toneClass(row)}`} dir="auto">{row.line}</span>
        {row.askedBy && <span class="app-job-line" dir="auto">{row.askedBy}</span>}
        {row.replace?.note && <span class="app-job-line" dir="auto">{row.replace.note}</span>}
        {row.notice && <span class="app-job-line is-warning" dir="auto">{row.notice}</span>}
      </div>
      <CancelButton row={row} onCancel={onCancel} asking={question} />
      {question && <CancelConfirm row={row} onKeep={onKeep} onConfirm={onConfirm} />}
    </div>
  )
}

/**
 * Needs attention: why it stopped, in red, and the two ways on - "Another source · N left" (primary
 * only on the first such card) and "Same source again" (2.0.6: "Next peer", "Ask again"). While one runs both wait, the one tapped saying
 * what it's doing - aria-disabled, the tap refused here, so the focus on the one tapped stays put;
 * a refusal is the red line under the reason. Each label is a span inside its button, which is
 * where the ellipsis goes: clipping the button would clip its reach to 44px away too.
 */
export function AttentionCard({
  row,
  onRetry,
  onAnswer,
}: {
  row: RequestRow
  onRetry: (row: RequestRow, samePeer: boolean) => void
  /** (F4b) an answer to a download that replaces a copy (lib/replaceCopy.ts), and the copy it was pressed over:
   *  the row's state and peer as this card showed them - or, for a question's yes, as the question was opened over */
  onAnswer?: (row: RequestRow, answer: ReplaceAnswer, seen: ReplaceSeen) => void
}) {
  //? (2.0.0-player.61) Another source and Same source again start a download: Get albums' - without it, its words in their place
  const access = useAccess()
  const getsAlbums = gets(access.permissions)
  //? (2.0.4) the job's own words under its reason for whoever runs deadwax; "Tell whoever runs deadwax." for anyone else
  const runs = seesDetail(access)
  const nextPeer = getsAlbums ? row.nextPeer : null
  /*
   * (F4b) A download that replaces a copy: its own sentence and counts, and the answers the server lists as
   * buttons. Every answer is Look after the library's (it ends in songs being deleted, or settles one that
   * would), and "Try another source" starts a download too, so it needs Get albums as well - the server asks
   * the same. "Replace anyway" asks once more, IN the card, as a cancel does: never window.confirm().
   */
  const replace = row.replace
  const looksAfter = can(access.permissions, 'library')
  const answers: ReplaceButton[] = replace && looksAfter ? replace.buttons.filter((button) => button.answer !== 'another' || getsAlbums) : []
  //? (review, L3) "Same source again" on such a row starts the replace again, which is Look after the library's too
  //? (the server refuses it otherwise): without it, no button - and why, as for the answers
  const askAgain = getsAlbums && (!replace || looksAfter) ? row.askAgain : null
  //? (review, L4) "Try another source" withheld for want of Get albums says so, as the usual next source does - a
  //? refused copy's row has no other way on, and drew neither a button nor a word
  const anotherOff = replace !== null && looksAfter && !getsAlbums && replace.buttons.some((button) => button.answer === 'another')
  const replaceOff = replace !== null && !looksAfter && (replace.buttons.length > 0 || row.askAgain !== null)
  //? what the download is for comes before what became of it; that the next source is being asked, after
  const purpose = replace?.note === TO_REPLACE ? replace.note : null
  const waits = replace !== null && (replace.state === 'held' || replace.state === 'paused' || replace.state === 'stopped')
  /*
   * The question is the copy's it was asked over (lib/replaceCopy.ts questionStands): it closes when the row's
   * peer or state changes - the next peer's held copy offers the very same answers, so "still offered" isn't
   * enough - and is forgotten then, never to come back over another copy. Its yes sends the state and peer it
   * was OPENED over; every other button, the row's as this card shows it. The server compares, and refuses an
   * answer for a download that has changed since.
   */
  const [asking, setAsking] = useState<AskedOver | null>(null)
  const stands = questionStands(asking, replace && looksAfter ? { ...replace, buttons: answers } : null)
  const question = stands && !row.busy
  useEffect(() => {
    if (asking && !stands) setAsking(null)
  }, [asking, stands])
  const press = (button: ReplaceButton) => {
    if (row.busy || !replace) return
    if (button.asks) setAsking({ answer: button.answer, seen: seenCopy(replace) })
    else onAnswer?.(row, button.answer, seenCopy(replace))
  }
  const drawn = answers.length + (askAgain ? 1 : 0) + (nextPeer ? 1 : 0)
  //? the question takes the buttons' place, and focus with it: to "Not now" as it opens, back to the button as it shuts
  const notNow = useRef<HTMLButtonElement>(null)
  const asker = useRef<HTMLButtonElement>(null)
  const wasAsking = useRef(false)
  useEffect(() => {
    if (question) notNow.current?.focus()
    else if (wasAsking.current) asker.current?.focus()
    wasAsking.current = question
  }, [question])
  return (
    <div class="app-card app-job is-attention">
      <div class="app-job-top">
        <JobCover src={row.cover} />
        <div class="app-job-body">
          <span class="app-job-title" dir="auto">{row.title}</span>
          {row.line && <span class="app-job-line" dir="auto">{row.line}</span>}
          {row.askedBy && <span class="app-job-line" dir="auto">{row.askedBy}</span>}
          {/* (damaged downloads) what deadwax did of itself before it stopped - a damaged copy refused - in amber */}
          {row.notice && <span class="app-job-line is-warning" dir="auto">{row.notice}</span>}
          {/* (F4b) a copy that waits for an answer: the server's sentence, its counts, and for whoever runs deadwax the plan's own words */}
          {waits && replace?.words && <span class="app-job-line is-warning" dir="auto">{replace.words}</span>}
          {replace?.counts && <span class="app-job-line" dir="auto">{replace.counts}</span>}
          {waits && runs && replace?.detail && <span class="app-error-detail">{replace.detail}</span>}
          {purpose && <span class="app-job-line" dir="auto">{purpose}</span>}
          {row.reason &&
            errorLine(row.reasonTell && !runs ? `${row.reason} ${TELL}` : row.reason, runs ? row.reasonDetail : null, { as: 'span', class: 'app-job-reason' })}
          {row.problem && errorLine(row.problem, runs ? row.problemDetail : null, { as: 'span', class: 'app-job-reason' })}
          {replace?.note && !purpose && <span class="app-job-line" dir="auto">{replace.note}</span>}
          {!getsAlbums && (row.nextPeer || row.askAgain || anotherOff) && <span class="app-job-line app-get-off" dir="auto">{GET_OFF}</span>}
          {replaceOff && <span class="app-job-line app-get-off" dir="auto">{REPLACE_OFF}</span>}
        </div>
      </div>
      {question && (
        <div class="app-job-confirm" id={confirmId(row)} role="group" aria-label={`Replace ${row.title}?`}>
          <span class="app-job-confirm-text">{REPLACE_ANYWAY_QUESTION}</span>
          <div class="app-job-actions">
            <button type="button" ref={notNow} class="app-job-action is-secondary" onClick={() => setAsking(null)}>
              <span class="app-job-action-label">{NOT_NOW}</span>
            </button>
            <button
              type="button"
              class="app-job-action is-secondary is-danger"
              onClick={() => {
                const over = asking
                setAsking(null)
                //? what the question was opened over - never the row's as it is by now
                if (over) onAnswer?.(row, over.answer, over.seen)
              }}
            >
              <span class="app-job-action-label">{answers.find((button) => button.answer === asking?.answer)?.label}</span>
            </button>
          </div>
        </div>
      )}
      {!question && drawn > 0 && (
        <div class={`app-job-actions${drawn === 1 ? ' is-single' : ''}`}>
          {answers.map((button) => {
            const going = replace?.answering === button.answer
            const look = button.kind === 'main' ? (row.replacePrimary ? 'is-primary' : 'is-tinted') : 'is-secondary'
            return (
              <button
                key={button.answer}
                type="button"
                class={`app-job-action ${look}${row.busy ? ' is-busy' : ''}`}
                aria-disabled={row.busy}
                {...(button.asks ? { ref: asker, 'aria-expanded': false } : {})}
                onClick={() => press(button)}
              >
                <span class="app-job-action-label">{going ? button.busy : button.label}</span>
              </button>
            )
          })}
          {nextPeer && (
            <button
              type="button"
              class={`app-job-action ${nextPeer.primary ? 'is-primary' : 'is-tinted'}${row.busy ? ' is-busy' : ''}`}
              aria-disabled={row.busy}
              onClick={() => {
                if (!row.busy) onRetry(row, false)
              }}
            >
              <span class="app-job-action-label">{nextPeer.label}</span>
            </button>
          )}
          {askAgain && (
            <button
              type="button"
              class={`app-job-action is-secondary${row.busy ? ' is-busy' : ''}`}
              aria-disabled={row.busy}
              onClick={() => {
                if (!row.busy) onRetry(row, true)
              }}
            >
              <span class="app-job-action-label">{askAgain.label}</span>
            </button>
          )}
        </div>
      )}
    </div>
  )
}

/**
 * Done: how it ended and how long ago. Since 2.0.0-player.17, a download whose album is in the library
 * (`row.release`: filed, partly filed, or already there) OPENS it - the row is a button - and one this
 * download filed (`row.plays`) has the board's round ▶, which plays it: the page decides, in the tap,
 * whether the album's songs are in hand to play, and opens the album otherwise. `note` is the page's
 * own word for a row it couldn't open ("Not ready to play yet - it may still be scanning."); `opening` while it looks,
 * faded so the tap shows it was taken.
 */
export function DoneRow({
  row,
  onOpen,
  onPlay,
  opening = false,
  note = null,
}: {
  row: RequestRow
  onOpen?: (row: RequestRow) => void
  onPlay?: (row: RequestRow) => void
  opening?: boolean
  note?: string | null
}) {
  //? (2.0.4) a download that wasn't added: the job's own words under its line for whoever runs deadwax (the setting,
  //? the exception - what they fix it from); "Tell whoever runs deadwax." for anyone else, where only they can
  const runs = seesDetail(useAccess())
  const body = (
    <>
      <JobCover src={row.cover} />
      <span class="app-job-body">
        <span class="app-job-title" dir="auto">{row.title}</span>
        <span class={`app-job-line${toneClass(row)}`} dir="auto">{row.line}</span>
        {runs && row.reasonDetail && <span class="app-error-detail">{row.reasonDetail}</span>}
        {!runs && row.reasonTell && <span class="app-job-line" dir="auto">{TELL}</span>}
        {row.askedBy && <span class="app-job-line" dir="auto">{row.askedBy}</span>}
        {note && <span class="app-job-line is-warning" dir="auto">{note}</span>}
      </span>
    </>
  )
  return (
    <div class="app-done-row">
      {row.release && onOpen ? (
        <button type="button" class={`app-done-open${opening ? ' is-busy' : ''}`} aria-busy={opening} onClick={() => onOpen(row)}>
          {body}
        </button>
      ) : (
        <div class="app-done-open">{body}</div>
      )}
      {row.release && row.plays && onPlay && (
        <button type="button" class="app-done-play" aria-label={`Play ${row.title}`} onClick={() => onPlay(row)}>
          <span class="app-done-play-face">
            <PlayIcon class="app-done-play-icon" />
          </span>
        </button>
      )}
    </div>
  )
}

/** Home's Arriving card: cover, title, artist and the bar, and its state at the end. Goes to Requests. */
export function ArrivingCard({ row, onOpen }: { row: RequestRow; onOpen: () => void }) {
  return (
    <button type="button" class="app-card app-job app-arriving-card" onClick={onOpen}>
      <JobCover src={row.cover} />
      <span class="app-job-body">
        <span class="app-job-title" dir="auto">{row.title}</span>
        {row.artist && <span class="app-job-line" dir="auto">{row.artist}</span>}
        <JobBar progress={row.progress} />
      </span>
      <span class="app-job-brief">{row.brief}</span>
    </button>
  )
}
