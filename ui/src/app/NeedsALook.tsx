import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'preact/hooks'

import * as libraryApi from '../api/library'
import type { LibraryAlbum } from '../api/types'
import { useLibrary } from '../hooks/useLibrary'
import { evidenceLines } from '../lib/audioCheck'
import { albumArtUrl } from '../lib/format'
import { isNewImport, issueLabel, markedFineIssues, outstandingIssues } from '../lib/metadataQueue'
import {
  IGNORED_FACET, IGNORES_UNSAVED, MARK_WORDS, MARKED_FINE, NEEDS_LOOK_LINE, NEEDS_LOOK_LINE_NO_EDIT, facetAlbums, facetShown, facets, ignoresUnsaved, isIgnoredOnly, leavingAtEnd,
  navidromeNote, rowChanged, startSession, stepTarget, summaryTotal,
  type Facet, type FolderChange, type LookSession, type RowMark,
} from '../lib/needsLook'
import { MANAGING_ADMINS_ONLY } from '../lib/appRoutes'
import { NEEDS_EDIT } from '../lib/permissions'
import { CHECK_FAILED, READ_FAILED } from '../lib/libraryCare'
import { ChevronLeftIcon } from '../player/icons'
import { accessNow, seesDetail } from './access'
import { errorNote } from './ErrorNote'
import { sayError } from './sayError'
import type { FolderRequest } from './EditPanel'
import { FindAnotherButton } from './FindAnother'
import type { FindAnother } from './useFindAnother'
import { askQueueSummary, setPageQueueCount, useQueueTracking } from './useQueueSummary'
import { takeOpener } from './useSheet'

/** A row as drawn: the album, the key it keeps for the session, what became of it. */
interface DrawnRow {
  key: string
  album: LibraryAlbum
  mark: RowMark | null
}

const asRows = (albums: readonly LibraryAlbum[]): DrawnRow[] => albums.map((album) => ({ key: album.path, album, mark: null }))
const sessionRows = (session: LookSession): DrawnRow[] => session.rows.map((row) => ({ key: row.listed.path, album: row.album, mark: row.mark }))

/** A session just ended: its rows and chips held on screen until a fresh scan has landed (`read`: the
 *  ending's own read has answered - the list is worked out again once no read is still out). */
interface Ending {
  rows: DrawnRow[]
  chips: Facet[]
  /** the facet its rows were narrowed by: the chip drawn pressed while they are held */
  facet: string | null
  read: boolean
}

/** Focus fell to the page (or was never taken) - the only time this page moves it. */
const focusLost = (): boolean => {
  if (typeof document === 'undefined') return false
  const active = document.activeElement
  return !active || active === document.body
}

/**
 * Needs a look (2.0.0-player.25): the review queue in the app - the main page's queue (its
 * LibraryView.tsx's review, retired with it in 2.0.0-player.66) with the app's Edit panel for its
 * editor. There is no board for this screen; it is built from STYLE.md and the desktop frame's parts.
 *
 * THE LIST is the main page's: lib/metadataQueue.ts's queueAlbums over the hook its library used
 * (hooks/useLibrary.ts - the saved scan drawn at once, a real scan underneath), read only once this
 * page first shows (and again, quietly, as it shows again later), never at start-up. Facet chips
 * narrow it - All, Newly added, one per kind of issue (lib/needsLook.ts) - the facet in the address,
 * replaced as it is chosen, never a page of its own.
 *
 * A ROW opens the Edit panel on its FOLDER (App's openFolderEdit, the same side panel the album
 * page's Edit opens, by the frame's one-panel rule), with where the album sits in the queue - which
 * the release editor already knows how to show ("3 of 17", Previous, Next, Apply becoming Next). The
 * SESSION is the list as shown when the row was clicked, fixed (lib/needsLook.ts): nothing moves
 * while it lasts - an album fixed, ignored or deleted stays in its row saying which, followed by its
 * path through a rename - and stepping away from an album (Next, Previous, another row, the panel
 * closing, the page left) marks it reviewed, which is what clears a new import, and asks the count
 * again. An album gone when stepped to ends the session, as the main page's did. When the session
 * ends - the panel closes (App closes it as this page stops being on top), the facet changes, the
 * page goes - its rows stay until a fresh scan has landed, and the list is worked out again from it.
 *
 * Its count: while it shows with a REAL scan in hand, and no session, its All count stands in for the
 * server's (useQueueSummary.ts's setPageQueueCount) - one function over the same albums.
 *
 * IGNORES THAT CAN'T BE SAVED are warned of (2.0.0-player.42), as the main page's queue warned: when the
 * library's answer or the count's says deadwax has no job store, an "It's fine as it is" comes back.
 *
 * NOT IN NAVIDROME (2.0.0-player.46) is an issue like any other - its chip, its facet and the Edit panel
 * come with the rest, from the server's words. What is this page's own is saying why there may be none
 * (lib/needsLook.ts's navidromeNote): Navidrome not set up, not answering, scanning, or not answered
 * yet - in the status line, when it has nothing else to say, one line (the whole of it in its title),
 * so its coming and going moves no row.
 *
 * ON A PHONE TOO (2.0.0-player.47): the same page, laid out for a phone by app.css, its rows opening the
 * Edit panel as a sheet over the whole screen - the queue's stepping and every rule above as they are.
 * Someone without Look after the library (2.0.0-player.61 - an admin has it) gets a short note instead, asking
 * nothing (nobody, with logins off).
 *
 * IGNORED (2.0.0-player.66): the last chip lists the albums whose every issue was accepted as it is - out
 * of the queue, so with no other way back to the Edit panel (and its Un-ignore) for a folder Navidrome
 * doesn't list. Each row opens Edit like any other, with a quiet "Ignored" word; its count is never All's.
 * (2.0.8, UX batch 5) The chip and the word are "Marked fine", the editor's undo "Ask about it again".
 *
 * THE AUDIO CHECK'S EVIDENCE (3.0.10): a row with an outstanding Looks Like a Lossy Copy, 24-Bit in Name Only or
 * Looks Upsampled says what was measured on that album - the server's sentence (lib/audioCheck.ts evidenceLines),
 * a line of the row's own under its names and chips, the row's whole width, that wraps - never a title a phone
 * can't show, and never squeezed into the name's column beside four chips. No other row gains anything: such a
 * row's cover, names and chips are wrapped as one line (`app-queue-main` - never `app-queue-line`, the page's intro paragraphs'), every other row is as it was.
 */
export function NeedsALook({
  allowed,
  canEdit = true,
  shown,
  facet,
  onFacet,
  onBack,
  backLabel,
  editing,
  onEdit,
  onCloseEdit,
  another,
}: {
  /** (2.0.0-player.61) the one looking has this page's permission - an admin, or given it; everyone, with logins
   *  off - on either frame since 2.0.0-player.47 */
  allowed: boolean
  /** (2.0.0-player.61) Edit albums too: fixing an album opens the editors, and the page says so without it */
  canEdit?: boolean
  /** its tab is the one showing, and the app is in front */
  shown: boolean
  /** the facet the address names (null: All) */
  facet: string | null
  onFacet: (facet: string | null) => void
  onBack: () => void
  backLabel: string
  /** the folder the Edit panel has open for this page, null while it is closed */
  editing: string | null
  /** open the Edit panel on a folder; `opener` the row it gives focus back to (undefined: as it was) */
  onEdit: (request: Omit<FolderRequest, 'key'>, opener: HTMLElement | null | undefined) => void
  onCloseEdit: () => void
  /** (F4b) Find another copy, App's one lookup: a row with one of the audio check's issues outstanding is offered it */
  another?: FindAnother | undefined
}) {
  //? read only once it shows - for anyone without its permission, nothing is asked at all
  const library = useLibrary(allowed && shown)
  const real = library.loaded && !library.stale && !library.error
  //? whether deadwax can keep ignores, as the count's route last said (null: not yet)
  const tracking = useQueueTracking()

  const [session, setSession] = useState<LookSession | null>(null)
  //? read by the callbacks the panel's request carries, which outlive the render that made them
  const sessionNow = useRef(session)
  sessionNow.current = session
  const libraryNow = useRef(library)
  libraryNow.current = library
  //? the chips as the session began: nothing above the list moves while it lasts, either
  const [heldChips, setHeldChips] = useState<Facet[] | null>(null)
  //? read by end(), which the panel's callbacks reach from the render that began the session
  const heldNow = useRef(heldChips)
  heldNow.current = heldChips
  //? the session's rows, kept on screen while the fresh scan that ends it lands
  const [ending, setEnding] = useState<Ending | null>(null)
  //? the row a session ended on: focus goes back near it should the recompute take it away
  const endedAt = useRef<number | null>(null)
  //? a Try again pressed: focus kept in the page should the state it sat in go
  const retrying = useRef(false)
  const body = useRef<HTMLDivElement>(null)
  //? the panel has opened for this session: its closing after that ends it
  const opened = useRef(false)
  const [failedArt, setFailedArt] = useState<ReadonlySet<string>>(() => new Set())
  const list = useRef<HTMLUListElement>(null)

  const liveChips = useMemo(() => facets(library.albums, library.issueTypes), [library.albums, library.issueTypes])
  const libraryChips = useRef(liveChips)
  libraryChips.current = liveChips
  //? while a session lasts, and while its rows are held, the chips as it began
  const chips = session ? heldChips ?? liveChips : ending ? ending.chips : liveChips
  //? a facet that has emptied shows All
  const showing = session ? session.facet : facetShown(liveChips, facet)
  const albums = useMemo(() => facetAlbums(library.albums, showing), [library.albums, showing])

  /** Note that the album has been looked at - what clears a new import - and ask the count again.
   *  Settles (never rejects) once the note has been written, or has failed. */
  const review = (path: string | null): Promise<void> =>
    path ? libraryApi.markReviewed(path).then(() => askQueueSummary(), () => undefined) : Promise.resolve()

  /** The session over: the album left marked reviewed (unless already - `marked` is that note, from
   *  go()), its rows held until a fresh scan lands, and the list worked out again from it. The scan
   *  is asked for only once the note is written, or it could still count the album just left
   *  (2.0.0-player.25 review). */
  const end = (reviewLeaving: boolean, marked: Promise<void> = Promise.resolve()) => {
    const was = sessionNow.current
    if (!was) return
    const noted = reviewLeaving ? review(leavingAtEnd(was)) : marked
    sessionNow.current = null
    opened.current = false
    endedAt.current = was.index
    setSession(null)
    setEnding({ rows: sessionRows(was), chips: heldNow.current ?? libraryChips.current, facet: was.facet, read: false })
    void noted
      .then(() => libraryNow.current.reload(false))
      .then(() => setEnding((held) => (held ? { ...held, read: true } : held)))
  }

  /** The row element at `index`, for the panel to give focus back to. */
  const rowElement = (index: number): HTMLElement | null =>
    (list.current?.children[index]?.querySelector('button') as HTMLElement | null | undefined) ?? null

  /** What the panel says became of an album of this session: its row brought up to date, in place. */
  const heard = (change: FolderChange) => {
    const was = sessionNow.current
    if (!was) return
    const next = rowChanged(was, change)
    sessionNow.current = next
    setSession(next)
  }

  /** The panel's request for the session's current album. */
  const requestFor = (at: LookSession, reread: boolean): Omit<FolderRequest, 'key'> => ({
    folder: at.rows[at.index]!.path,
    reread,
    queue: {
      position: at.index + 1,
      total: at.rows.length,
      onNext: () => go((sessionNow.current?.index ?? 0) + 1),
      onPrevious: () => go((sessionNow.current?.index ?? 0) - 1),
    },
    onChange: heard,
  })

  /** From the current album to row `index` - Next, Previous, or another row clicked. */
  const go = (index: number, opener?: HTMLElement | null) => {
    const was = sessionNow.current
    if (!was) return
    const paths = new Set(libraryNow.current.albums.map((album) => album.path))
    const target = stepTarget(was, index, (path) => paths.has(path))
    if (target.kind === 'stay') return
    const marked = review(target.leaving)
    if (target.kind === 'end') {
      end(false, marked)
      onCloseEdit()
      return
    }
    sessionNow.current = target.session
    setSession(target.session)
    onEdit(requestFor(target.session, false), opener ?? rowElement(target.session.index))
  }

  /** A row clicked: the session begun on it - or, in one, that album stepped to (its own row again
   *  closes the panel, as Edit pressed again does). */
  const choose = (event: MouseEvent, index: number, path: string) => {
    const was = sessionNow.current
    if (was) {
      if (index === was.index) onCloseEdit()
      else go(index, takeOpener(event))
      return
    }
    if (ending) return
    const begun = startSession(albums, path, showing)
    if (!begun) return
    opened.current = false
    sessionNow.current = begun
    heldNow.current = liveChips
    setHeldChips(liveChips)
    setSession(begun)
    onEdit(requestFor(begun, true), takeOpener(event))
  }

  /** A facet chosen: a session ends with it (and the panel closes), and the address says the facet. */
  const chooseFacet = (id: string | null) => {
    if (sessionNow.current) {
      end(true)
      onCloseEdit()
    }
    onFacet(id)
  }

  //? the panel closed - Close, Escape, another panel, the page left: the session ends
  useEffect(() => {
    if (!session) return
    if (editing !== null) {
      opened.current = true
      return
    }
    if (opened.current) end(true)
  }, [editing, session])

  //? the ending's read answered, and no read still out (a scan gathered after a write may have
  //? superseded it - its albums never written): the list worked out again from what is in now
  useEffect(() => {
    if (ending?.read && !library.loading) {
      setEnding(null)
      setHeldChips(null)
    }
  }, [ending, library.loading])

  //? focus kept in the page: a Try again that worked takes its state away, and a row the session
  //? ended on can leave the list (fixed, ignored, renamed) - only when focus fell to the page
  useLayoutEffect(() => {
    if (retrying.current && !library.loading) {
      retrying.current = false
      if (focusLost()) body.current?.focus({ preventScroll: true })
    }
    if (endedAt.current !== null && !session && !ending) {
      const at = endedAt.current
      endedAt.current = null
      if (focusLost()) {
        const buttons = list.current?.querySelectorAll<HTMLElement>('.app-queue-row')
        const target = buttons && buttons.length ? buttons[Math.min(at, buttons.length - 1)] : body.current
        target?.focus({ preventScroll: true })
      }
    }
  })

  //? gone with a session still on (back): the album left marked reviewed, and the count the server's
  useEffect(() => () => {
    const was = sessionNow.current
    if (was) {
      const path = leavingAtEnd(was)
      if (path) review(path)
    }
    setPageQueueCount(null)
  }, [])

  //? shown again after the first time, with nothing under way: the library read again underneath
  const wasShown = useRef(shown)
  useEffect(() => {
    if (allowed && shown && !wasShown.current && library.loaded && !sessionNow.current && !ending) void library.reload(false)
    wasShown.current = shown
  }, [shown])

  //? while it shows with a real scan and no session, its count is the badge's
  useEffect(() => {
    setPageQueueCount(allowed && shown && real && !session && !ending ? summaryTotal(library.albums) : null)
  }, [allowed, shown, real, session, ending, library.albums])

  //? a facet the address names that has emptied: the address says All again - only while this page
  //? is the one showing, since the router rewrites the top of the tab that shows (a read landing
  //? while another tab shows would rewrite nothing, and the address would keep the old facet)
  useEffect(() => {
    if (allowed && shown && real && !session && !ending && facet !== null && showing === null) onFacet(null)
  }, [allowed, shown, real, session, ending, facet, showing])

  //? (3.0.9, asked for) Refresh: the library read again underneath, as coming back to the page reads it - the
  //? rows stay as they are until the answer lands, and the count is the page's own. Refused while a read is
  //? out, and while a session or its ending holds the rows (their read is the session's): aria-disabled,
  //? never disabled, so focus stays on it
  const refreshHeld = library.loading || !!session || !!ending
  const refresh = () => {
    if (refreshHeld) return
    void library.reload(false)
  }

  const header = (
    <>
      <header class="pl-nav-bar app-album-bar">
        <button type="button" class="pl-back" onClick={onBack}>
          <ChevronLeftIcon class="pl-back-icon" />
          <span class="pl-back-label">{backLabel}</span>
        </button>
        {allowed && (
          <button type="button" class="app-text-button app-queue-refresh" aria-disabled={refreshHeld ? 'true' : undefined} onClick={refresh}>
            Refresh
          </button>
        )}
      </header>
      <header class="pl-large-header">
        <h1 class="pl-large-title">Needs a look</h1>
      </header>
    </>
  )

  if (!allowed) {
    return (
      <section class="app-queue is-refused app-needs">
        {header}
        {/* the app's own card for a page with nothing to show */}
        <div class="app-card app-placeholder-body">
          <p class="app-placeholder-text">{MANAGING_ADMINS_ONLY}</p>
        </div>
      </section>
    )
  }

  const rows: DrawnRow[] = session ? sessionRows(session) : ending?.rows ?? asRows(albums)
  //? a Try again: refused while a read is out (aria-disabled, so focus stays on it)
  const retry = () => {
    if (library.loading) return
    retrying.current = true
    void library.reload(false)
  }
  const checking = library.loaded && (library.stale || library.loading)
  //? said once, in the status line, by the answer on screen (there only over albums there are to check)
  //? (2.0.8) Navidrome's own words only for whoever runs deadwax (access.ts seesDetail)
  const navidrome = navidromeNote(library.navidromeCheck ?? null, seesDetail(accessNow()))
  const pressed = session ? session.facet : ending ? ending.facet : showing

  return (
    <section class="app-queue">
      {header}
      <div ref={body} class="app-queue-body" tabIndex={-1}>
        <p class="app-queue-line">{canEdit ? NEEDS_LOOK_LINE : NEEDS_LOOK_LINE_NO_EDIT}</p>
        {!canEdit && <p class="app-queue-line app-queue-no-edit">{NEEDS_EDIT}</p>}
        {ignoresUnsaved(library, tracking) && <p class="app-queue-warning">{IGNORES_UNSAVED}</p>}

        {library.problem ? (
          <p class="app-queue-state">{library.problem}</p>
        ) : !library.loaded ? (
          <div class="pl-spinner" aria-label="Reading the library" />
        ) : library.error && !library.albums.length ? (
          <div class="app-queue-state">
            {/* (2.0.8, UX batch 5) in words (lib/errorWords.ts), its own words under it for whoever runs deadwax */}
            {errorNote(library.error, { failed: READ_FAILED, retry: true })}
            <button type="button" class="app-button" aria-disabled={library.loading ? 'true' : undefined} onClick={retry}>
              Try again
            </button>
          </div>
        ) : (
          <>
            <div class="app-library-views app-queue-facets" role="group" aria-label="Show">
              {chips.filter((chip) => chip.id === null || chip.count > 0).map((chip) => (
                <button
                  key={chip.id ?? 'all'}
                  type="button"
                  class={`app-chip app-library-view app-queue-facet${chip.id === pressed ? ' is-on' : ''}`}
                  aria-pressed={chip.id === pressed}
                  {...(chip.hint ? { title: chip.hint } : {})}
                  onClick={() => chooseFacet(chip.id)}
                >
                  {chip.label} <span class="app-queue-count">{chip.count}</span>
                </button>
              ))}
            </div>

            {/* always there, one line tall: its coming and going moves no row - Navidrome's note too, kept
                to one line (its whole in its title) */}
            <p class="app-queue-checking" role="status">
              {library.error ? (
                <>
                  {sayError(library.error, '', { failed: CHECK_FAILED, retry: true })}{' '}
                  <button type="button" class="app-text-button" aria-disabled={library.loading ? 'true' : undefined} onClick={retry}>
                    Try again
                  </button>
                </>
              ) : checking ? (
                'Checking the library…'
              ) : navidrome ? (
                <span class="app-queue-navidrome" title={navidrome}>{navidrome}</span>
              ) : null}
            </p>

            {!rows.length ? (
              <p class="app-queue-state">Nothing needs a look.</p>
            ) : (
              <ul ref={list} class="app-queue-list" aria-label="Albums">
                {rows.map((row, index) => {
                  const { album, mark } = row
                  const current = !!session && session.index === index
                  const art = album.art ? albumArtUrl(album) : null
                  const edition = album.disc_label || album.edition
                  //? (3.0.10) what the audio check measured on this album, for each of its issues still outstanding -
                  //? not once the row says what became of it. A line each, the row's own, under its names and chips
                  const evidence = mark ? [] : evidenceLines(album, outstandingIssues(album))
                  const line = (
                    <>
                        {art && !failedArt.has(art) ? (
                          <img
                            class="app-queue-cover"
                            src={art}
                            alt=""
                            loading="lazy"
                            onError={() => setFailedArt((was) => new Set(was).add(art))}
                          />
                        ) : (
                          <span class="app-queue-cover is-empty" aria-hidden="true" />
                        )}
                        <span class="app-queue-text">
                          <span class="app-queue-album">{album.album || album.path}</span>
                          <span class="app-queue-artist">{[album.artist, edition].filter(Boolean).join(' · ')}</span>
                        </span>
                        <span class="app-queue-chips">
                          {mark ? (
                            <span class="app-queue-mark">{MARK_WORDS[mark]}</span>
                          ) : (
                            <>
                              {isNewImport(album) && <span class="app-queue-chip is-new">New</span>}
                              {outstandingIssues(album).map((code) => (
                                <span
                                  key={code}
                                  class="app-queue-chip"
                                  {...(library.issueTypes[code]?.hint ? { title: library.issueTypes[code]!.hint } : {})}
                                >
                                  {issueLabel(code, library.issueTypes)}
                                </span>
                              ))}
                              {/* (2.0.0-player.66) every issue accepted: a quiet word, the issues it accepted in its title -
                                  under the Ignored chip only, so All's rows (a new import whose issues were all accepted) are as they were */}
                              {pressed === IGNORED_FACET && isIgnoredOnly(album) && (
                                <span
                                  class="app-queue-chip is-ignored"
                                  title={`${MARKED_FINE}: ${markedFineIssues(album).map((code) => issueLabel(code, library.issueTypes)).join(', ')}`}
                                >
                                  {MARKED_FINE}
                                </span>
                              )}
                            </>
                          )}
                        </span>
                    </>
                  )
                  return (
                    <li key={row.key}>
                      <button
                        type="button"
                        class={`app-queue-row${current ? ' is-current' : ''}${mark ? ' is-done' : ''}${evidence.length ? ' has-evidence' : ''}`}
                        {...(current ? { 'aria-current': 'true' as const } : {})}
                        {...(ending ? { 'aria-disabled': 'true' as const } : {})}
                        onClick={(event) => choose(event, index, album.path)}
                      >
                        {evidence.length ? <span class="app-queue-main">{line}</span> : line}
                        {evidence.map((words) => (
                          <span key={words} class="app-queue-evidence">{words}</span>
                        ))}
                      </button>
                      {/* (F4b) Find another copy: a button of its own AFTER the row's (which stays the row's first
                          button - the keys step by it), so pressing it never opens the editor. Not once the row
                          says what became of the album, nor while a session's rows are held */}
                      {!mark && !ending && (
                        <FindAnotherButton
                          album={album}
                          outstanding={outstandingIssues(album)}
                          permissions={accessNow().permissions}
                          checks={library.audioCheck?.available !== false}
                          another={another}
                          name={[album.artist, album.album].filter(Boolean).join(' - ') || album.path}
                          wrap="app-find-another app-queue-another"
                        />
                      )}
                    </li>
                  )
                })}
              </ul>
            )}
          </>
        )}
      </div>
    </section>
  )
}
