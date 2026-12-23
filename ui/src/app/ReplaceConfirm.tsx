import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'preact/hooks'

import { trackDetails } from '../api/library'
import type { Candidate, TrackDetails } from '../api/types'
import { qualityText } from '../lib/candidates'
import { latestOnly } from '../lib/latest'
import { confirmWords, oldQuality } from '../lib/replaceCopy'
import type { ReplaceTarget } from './Sources'

/** What can take focus inside the dialog, in order. */
const FOCUSABLE = 'button:not([disabled]), [href], [tabindex]:not([tabindex="-1"])'

/**
 * Find another copy's one confirmation (F4b; lib/replaceCopy.ts confirmWords): which album and what it is now,
 * what would take its place and on what condition, what is kept of the old songs, what happens when a copy
 * fails, and that there is no undo - then "Get and replace" and "Cancel". Asked before a Get in a search for
 * another copy, over the Sources sheet (a centred card on a desktop, a sheet from the foot of a phone - the
 * dialog Remove a person draws, and its classes).
 *
 * Never window.confirm(): it would hold the page, and the page plays the music. Focus opens on Cancel and stays
 * inside; Escape cancels - taken in the capture phase, so the Sources sheet under it doesn't close too.
 *
 * WHAT THE COPY YOU HAVE IS: the album's files are read as the dialog opens (GET /library/tracks, the newest
 * answer only), and the dialog NEVER waits on them: it opens saying what the scan knows ("FLAC · 412 MB") and the
 * line becomes "FLAC 24/96" - written as a source card writes a quality - when the answer lands. A read that
 * fails leaves the line as it was; nothing here is an error to show.
 *
 * A leaf: props, and its one request.
 */
export function ReplaceConfirm({ target, candidate, onConfirm, onCancel }: {
  /** the album another copy would replace, as the scan had it */
  target: ReplaceTarget
  /** the copy picked */
  candidate: Candidate
  onConfirm: () => void
  onCancel: () => void
}) {
  const box = useRef<HTMLDivElement>(null)
  const cancel = useRef<HTMLButtonElement>(null)
  const [files, setFiles] = useState<TrackDetails[] | null>(null)
  const reads = useMemo(latestOnly, [])

  useLayoutEffect(() => {
    cancel.current?.focus({ preventScroll: true })
  }, [])

  //? the album's files, as it opens - only the newest answer draws, and one still out as it closes draws nothing
  useEffect(() => {
    const read = reads.begin()
    trackDetails(target.path).then(
      (answer) => {
        if (read.current()) setFiles(answer.files)
      },
      () => {},
    )
    return () => reads.supersede()
  }, [target.path])

  const cancelNow = useRef(onCancel)
  cancelNow.current = onCancel
  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        //? this dialog's alone: the sheet under it stays
        event.preventDefault()
        event.stopPropagation()
        cancelNow.current()
        return
      }
      if (event.key !== 'Tab' || !box.current) return
      //? focus stays inside: Tab from the last goes to the first, Shift-Tab from the first to the last
      const inside = [...box.current.querySelectorAll<HTMLElement>(FOCUSABLE)]
      if (!inside.length) return
      const first = inside[0]!
      const last = inside[inside.length - 1]!
      const at = document.activeElement
      if (event.shiftKey && (at === first || !box.current.contains(at))) {
        event.preventDefault()
        last.focus()
      } else if (!event.shiftKey && (at === last || !box.current.contains(at))) {
        event.preventDefault()
        first.focus()
      }
    }
    document.addEventListener('keydown', onKeyDown, true)
    return () => document.removeEventListener('keydown', onKeyDown, true)
  }, [])

  const words = confirmWords({
    album: target.album,
    artist: target.artist,
    songs: files?.length || target.songs,
    path: target.path,
    has: oldQuality(files, target),
    gets: qualityText(candidate),
    from: candidate.username,
  })
  const last = words.lines.length - 1

  return (
    <div class="app-people-dialog-layer" onClick={(event) => {
      if (event.target === event.currentTarget) onCancel()
    }}>
      <div ref={box} class="app-people-dialog" role="dialog" aria-modal="true" aria-labelledby="app-replace-title" aria-describedby="app-replace-undo">
        <h2 id="app-replace-title" class="app-people-title" dir="auto">{words.title}</h2>
        {words.lines.map((line, index) => (
          <p key={index} {...(index === last ? { id: 'app-replace-undo' } : {})} class={`app-people-line${index === last ? ' is-danger' : ''}`} dir="auto">{line}</p>
        ))}
        <div class="app-people-buttons">
          <button ref={cancel} type="button" class="app-button" onClick={onCancel}>{words.cancel}</button>
          <button type="button" class="app-button is-danger" onClick={onConfirm}>{words.action}</button>
        </div>
      </div>
    </div>
  )
}
