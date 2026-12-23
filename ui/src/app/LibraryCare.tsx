import type { ComponentChildren } from 'preact'
import { useEffect, useLayoutEffect, useRef, useState } from 'preact/hooks'

import { useLibrary } from '../hooks/useLibrary'
import {
  CHECK_LABEL, CHECK_TITLE, FOUND_GROUPS, FOUND_TITLES, audioTargets, cannotCheckWords, checkPlanWords, checkSummary, type FoundRow,
} from '../lib/audioCheck'
import { BULK_KINDS, bulkSummary, bulkTargets, type BulkKind } from '../lib/bulkTargets'
import {
  BULK_LABELS, BULK_TITLES, READ_FAILED, REREAD_FAILED, RESCAN_WORDS, careLine, narrowAlbums, planWords, runsTitle, scanAge, scanTotals, scopeLine,
} from '../lib/libraryCare'
import { MANAGING_ADMINS_ONLY } from '../lib/appRoutes'
import { outstandingIssues } from '../lib/metadataQueue'
import { MARK_WORDS, type FolderChange } from '../lib/needsLook'
import type { CareParts } from '../lib/permissions'
import { announceAlbumsFiled } from '../lib/libraryEvents'
import { ChevronLeftIcon } from '../player/icons'
import {
  caughtUp, checkCaughtUp, checkedAlbumMoved, libraryCareNow, setCareNarrow, startAudioCheck, startBulk, stopAudioCheck, stopBulk, useLibraryCare,
} from './useLibraryCare'
import { accessNow, seesDetail } from './access'
import type { FolderRequest } from './EditPanel'
import { FindAnotherButton } from './FindAnother'
import type { FindAnother } from './useFindAnother'
import { HeldByNobody } from './HeldByNobody'
import { sessionMe } from './session'
import { errorNote } from './ErrorNote'
import { sayError } from './sayError'
import { takeOpener } from './useSheet'

/** A run of the page: one of the three Get runs, or (3.0.10) the fake FLAC check. */
type RunId = BulkKind | 'audio'

/** Focus fell to the page (or was never taken) - the only time this page moves it. */
const focusLost = (): boolean => {
  if (typeof document === 'undefined') return false
  const active = document.activeElement
  return !active || active === document.body
}

/**
 * Library care (2.0.0-player.42): looking after the library in the app (a phone's too since 2.0.0-player.47) - what the main
 * page's Library tab toolbar does beyond the review queue (which is Needs a look). There is no board
 * for it; it is built from STYLE.md and the Managing pages' parts. Pushed on You (`#/you/care/library`),
 * a sibling of Needs a look, Settings and Log (App's openManagingPage).
 *
 *  - RESCAN: the scan that ignores the cache (useLibrary's reload(true), POST /library/rescan), with
 *    what the scan holds and how old it is, said as the main page's status bar said them - and what it
 *    is for: deadwax notices a changed album by its folder's date, which a retag by another program
 *    doesn't move. The library's listeners are told once it has answered (the count, the owned marks,
 *    the Edit panel's and Needs a look's scans).
 *  - THE BULK RUNS: Get covers · N, Get CD art · N, Get lyrics · N - the main page's three, over the
 *    same rules (lib/bulkTargets.ts), driven from the client one album at a time through the routes a
 *    single click uses, each with Stop and the main page's words for what it did (no cover on the
 *    Archive told apart from a request that failed; lyrics in tracks). Over the whole library, or the
 *    albums a few typed words narrow it to (artist, album, edition or folder) - and each says what it
 *    will act on before it starts. Offered only once a REAL scan is in: the saved one can be behind.
 *    The runs are app/useLibraryCare.ts's, kept for the page's life, so a run goes on while another
 *    page shows and each one's result stays on screen until the next of its kind. A run that wrote
 *    something leaves its kind behind the disk: the library is read again at once, and that kind's
 *    button waits for that read - never drawn again over the albums the run just did.
 *
 * The library through the hook the main page's library used (hooks/useLibrary.ts: the saved scan drawn at once, a
 * real scan underneath), read only once the page first shows - and again, quietly, as it shows again
 * later with nothing under way. A control that goes as a run ends hands focus to what
 * the run says, never to the page.
 *
 * HELD BY NOBODY (2.0.0-player.51, personal libraries - with logins on): every album in the store nobody
 * has in their library, and the downloads flagged for a look - HeldByNobody.tsx, under the runs.
 *
 * ON A PHONE TOO (2.0.0-player.47): the same page and the same runs, laid out for a phone by app.css.
 * (2.0.0-player.61) Each part by its permission (lib/permissions.ts careParts): Rescan and Held by nobody are
 * Look after the library's, the runs Edit albums' - an admin has both. Someone with neither gets a short note
 * instead, asking nothing.
 *
 * THE FAKE FLAC CHECK (3.0.10, notes/audio-check.md "F2"): a fourth run in the runs' card, sharing "Narrow to" -
 * "Check for fake FLACs · N" over the album folders holding a FLAC not checked yet (lib/audioCheck.ts), one album a
 * call, the list walked once, with Stop as the others have it. It is Look after the library's (`parts.audio`) where
 * the Get runs are Edit albums', so the card draws for either and each run only for its own. It only reads files.
 * When it ends it says what it found in a sentence, and under it lists the albums - flagged, borderline, an odd
 * song, couldn't be read, couldn't be checked - each a row with one line of evidence that opens its album in the
 * Edit panel (App's openFolderEdit, as a Needs a look row does; pressed again, closed), the row the panel has open
 * marked. A row is followed through a rename the panel makes, and says Deleted after a delete. A run that measured
 * anything holds its button back until the library has been read again, as a Get run that wrote does. On a server
 * that can check nothing (the scan says so) there is no button, and a line says why.
 */
export function LibraryCare({
  parts,
  live,
  onBack,
  backLabel,
  editing = null,
  onEdit,
  onCloseEdit,
  another,
}: {
  /** which parts this person's permissions open - everyone's all of them, with logins off */
  parts: CareParts
  /** this page is what shows - its tab current, the app in front, nothing over it */
  live: boolean
  onBack: () => void
  backLabel: string
  /** (3.0.10) the folder the Edit panel has open for this page, null while it is closed */
  editing?: string | null
  /** open the Edit panel on a folder; `opener` the row it gives focus back to */
  onEdit?: ((request: Omit<FolderRequest, 'key'>, opener: HTMLElement | null) => void) | undefined
  onCloseEdit?: (() => void) | undefined
  /** (F4b) Find another copy, App's one lookup - a found album with one of the check's issues outstanding is offered it */
  another?: FindAnother | undefined
}) {
  const admin = parts.shown
  //? read only once it shows - for anyone without either permission, nothing is asked at all
  const library = useLibrary(admin && live)
  const care = useLibraryCare()
  const [rescanning, setRescanning] = useState(false)
  //? the run whose button has focus: should the button go (the run ended with nothing left to fetch),
  //? focus goes to what the run says - never to the page
  const focusedRun = useRef<RunId | null>(null)
  const runButtons = useRef<Partial<Record<RunId, HTMLButtonElement | null>>>({})
  const runWords = useRef<Partial<Record<RunId, HTMLParagraphElement | null>>>({})
  //? (3.0.10) the folder a found album's row asked the Edit panel for, and where that album is now: the panel
  //? goes on naming the folder it was asked for through a rename, and the row follows the album
  const opened = useRef<{ asked: string; now: string } | null>(null)

  //? shown again after the first time, with nothing under way: the library read again underneath
  const wasLive = useRef(live)
  useEffect(() => {
    if (admin && live && !wasLive.current && library.loaded && !library.loading) void library.reload(false)
    wasLive.current = live
  }, [live])

  //? a run that wrote something leaves its kind behind the disk (the store says so as it ends): the
  //? scan in hand still lists what it just did as missing, and pressing its button again would ask for
  //? all of it again. So the library is read again at once, as the main page read it after a run, and
  //? that kind's button is held back until a read begun after the run ended has landed - each write
  //? dropped its folder from the server's cache, so that read lists the albums as they are now. A page
  //? drawn fresh begins every read after a run that ended while it was away: nothing is behind for it.
  //? (3.0.10) the fake FLAC check the same way: what it measured is kept, and the scan in hand still counts
  //? those albums unchecked
  useEffect(() => {
    caughtUp(BULK_KINDS)
    checkCaughtUp()
  }, [])
  const catchUp = useRef<{ kinds: BulkKind[]; audio: boolean; answered: boolean } | null>(null)
  const [, caughtUpDrawn] = useState(0)
  useEffect(() => {
    if (!admin || !live || !library.loaded || library.problem) return
    const pending = catchUp.current
    if (pending) {
      //? answered, and no newer read still out (useLibrary draws only the newest): what is in hand was
      //? read after the run ended
      if (pending.answered && !library.loading) {
        catchUp.current = null
        caughtUp(pending.kinds)
        if (pending.audio) checkCaughtUp()
      }
      return
    }
    const kinds = BULK_KINDS.filter((kind) => libraryCareNow().behind[kind])
    const audio = libraryCareNow().checkBehind
    if (!kinds.length && !audio) return
    const mine = { kinds, audio, answered: false }
    catchUp.current = mine
    void library.reload(false).then(() => {
      mine.answered = true
      caughtUpDrawn((count) => count + 1)
    })
  })

  //? a run's button gone with focus on it (the run ended, nothing left to fetch): focus to its words
  useLayoutEffect(() => {
    const kind = focusedRun.current
    if (!kind || runButtons.current[kind]?.isConnected || !focusLost()) return
    focusedRun.current = null
    runWords.current[kind]?.focus({ preventScroll: true })
  })
  //? focus moved on from a run's button that is still there: nothing to hand on. Asked once this turn is
  //? over: Chromium blurs a focused button AS it is removed, while it is still in the page - that is the
  //? button going, which the layout effect above (run in the same commit) hands on, not focus moving on
  const leftRun = (kind: RunId) => (event: FocusEvent) => {
    const button = event.currentTarget as HTMLElement
    void Promise.resolve().then(() => {
      if (focusedRun.current === kind && button.isConnected) focusedRun.current = null
    })
  }

  const header = (
    <>
      <header class="pl-nav-bar">
        <button type="button" class="pl-back" onClick={onBack}>
          <ChevronLeftIcon class="pl-back-icon" />
          <span class="pl-back-label">{backLabel}</span>
        </button>
      </header>
      <header class="pl-large-header">
        <h1 class="pl-large-title">Library care</h1>
      </header>
    </>
  )

  if (!admin) {
    return (
      <section class="app-care is-refused app-needs">
        {header}
        <div class="app-card app-placeholder-body">
          <p class="app-placeholder-text">{MANAGING_ADMINS_ONLY}</p>
        </div>
      </section>
    )
  }

  const real = library.loaded && !library.stale
  //? Rescan refused while ours is out, or a plain read over a real scan is - and offered while the saved
  //? scan is on screen with the first real one under way, as the main page offered it (useLibrary draws
  //? only the newest answer, so the rescan simply wins)
  const scanBusy = rescanning || (library.loading && !library.stale)
  const rescan = () => {
    if (scanBusy || library.problem) return
    setRescanning(true)
    void library.reload(true).then((albums) => {
      setRescanning(false)
      //? what another program changed may move the count, the owned marks, an open editor's album
      if (albums.length) announceAlbumsFiled()
    })
  }
  const retry = () => {
    if (!library.loading) void library.reload(false)
  }

  const inScope = narrowAlbums(library.albums, care.narrow)

  /** A run's button and its words, for the focus that is handed on as the button goes. */
  const focusOf = (id: RunId) => ({
    button: (element: HTMLButtonElement | null) => { runButtons.current[id] = element },
    words: (element: HTMLParagraphElement | null) => { runWords.current[id] = element },
    onFocus: () => { focusedRun.current = id },
    onBlur: leftRun(id),
  })

  //? (3.0.10) the fake FLAC check: offered only from a real scan, not while a check that measured is newer than
  //? the scan in hand, and never on a server that says it can check nothing
  const check = care.check
  const cannotCheck = library.audioCheck?.available === false
  const checkTargets = real && !care.checkBehind && !cannotCheck ? audioTargets(inScope) : null

  /** What the Edit panel says became of an album opened from a found row: the row followed, or marked. */
  const heard = (change: FolderChange) => {
    const to = change.deleted ? null : change.album?.path ?? change.from
    if (to === change.from) return
    if (to !== null && opened.current?.now === change.from) opened.current = { ...opened.current, now: to }
    checkedAlbumMoved(change.from, to)
  }
  /** (F4b) A found album as the scan in hand has it - null for one gone since, or not read yet. */
  const scanned = (path: string) => library.albums.find((album) => album.path === path) ?? null
  /** The row of the album the Edit panel has open for this page. */
  const isOpen = (row: FoundRow) =>
    editing !== null && (row.path === editing || (opened.current?.asked === editing && opened.current.now === row.path))
  /** A found album's row pressed: the Edit panel on its folder - or, on the one it has open, closed (as Edit
   *  pressed again closes it). A deleted album's row opens nothing. */
  const openRow = (event: MouseEvent, row: FoundRow) => {
    if (isOpen(row)) {
      onCloseEdit?.()
      return
    }
    if (row.deleted || !onEdit) return
    opened.current = { asked: row.path, now: row.path }
    onEdit({ folder: row.path, reread: true, onChange: heard }, takeOpener(event))
  }

  return (
    <section class="app-care">
      {header}
      <div class="app-care-body">
        <p class="app-care-line">{careLine(parts)}</p>

        {library.problem ? (
          <p class="app-care-state">{library.problem}</p>
        ) : !library.loaded ? (
          <div class="pl-spinner" aria-label="Reading the library" />
        ) : library.error && !library.albums.length ? (
          <div class="app-care-state">
            {/* (2.0.8, UX batch 5) in words (lib/errorWords.ts), its own words under it for whoever runs deadwax */}
            {errorNote(library.error, { failed: READ_FAILED, retry: true })}
            <button type="button" class="app-button" aria-disabled={library.loading ? 'true' : undefined} onClick={retry}>
              Try again
            </button>
          </div>
        ) : (
          <>
            {parts.rescan && <section class="app-care-section" aria-labelledby="app-care-rescan">
              <div class="app-care-head">
                <h2 id="app-care-rescan" class="app-care-title">Rescan</h2>
                <button
                  type="button"
                  class="app-button app-care-button"
                  aria-disabled={scanBusy ? 'true' : undefined}
                  onClick={rescan}
                >
                  {rescanning ? 'Rescanning…' : 'Rescan'}
                </button>
              </div>
              <p class="app-care-facts" role="status">
                {[scanTotals(library.albums), scanAge(library, rescanning)].filter(Boolean).join(' · ')}
              </p>
              {library.error ? (
                <p class="app-care-problem">
                  {sayError(library.error, '', { failed: REREAD_FAILED, retry: true })}{' '}
                  <button type="button" class="app-text-button" aria-disabled={library.loading ? 'true' : undefined} onClick={retry}>
                    Try again
                  </button>
                </p>
              ) : null}
              <p class="app-care-note">{RESCAN_WORDS}</p>
            </section>}

            {(parts.bulk || parts.audio) && <section class="app-care-section" aria-labelledby="app-care-runs">
              <h2 id="app-care-runs" class="app-care-title">{runsTitle(parts)}</h2>
              <label class="app-care-narrow">
                <span class="app-care-label">Narrow to</span>
                <input
                  class="app-care-input"
                  type="search"
                  value={care.narrow}
                  placeholder="Artist, album or folder"
                  spellcheck={false}
                  autoComplete="off"
                  onInput={(event) => setCareNarrow((event.currentTarget as HTMLInputElement).value)}
                />
              </label>
              <p class="app-care-note">
                {real ? scopeLine(inScope.length, library.albums.length, care.narrow) : 'Checking the library…'}
              </p>

              {parts.bulk && BULK_KINDS.map((kind) => {
                const run = care.runs[kind]
                //? only from a real scan (the saved one can be behind what is on disk), and not while a run of
                //? this kind that wrote is newer than the scan in hand
                const targets = real && !care.behind[kind] ? bulkTargets(kind, inScope) : null
                return runSection({
                  id: kind,
                  title: BULK_TITLES[kind],
                  running: run?.running ? run : null,
                  stopping: care.stopping[kind],
                  count: targets ? targets.length : null,
                  label: BULK_LABELS[kind],
                  plan: targets ? planWords(kind, targets.length, care.narrow) : 'Checking the library…',
                  result: run && !run.running ? bulkSummary(kind, run) : '',
                  onStart: () => { if (targets) void startBulk(kind, targets) },
                  onStop: () => stopBulk(kind),
                  focus: focusOf(kind),
                })
              })}

              {/* (3.0.10) the fake FLAC check: Look after the library's, over the same narrowing */}
              {parts.audio && runSection({
                id: 'audio',
                title: CHECK_TITLE,
                running: check?.running ? check : null,
                stopping: care.checkStopping,
                count: checkTargets ? checkTargets.length : null,
                label: CHECK_LABEL,
                plan: cannotCheck
                  ? cannotCheckWords(library.audioCheck?.missing, seesDetail(accessNow()))
                  : checkTargets ? checkPlanWords(checkTargets.length, care.narrow, inScope.filter((album) => album.audio_check).length) : 'Checking the library…',
                result: check && !check.running ? checkSummary(check) : '',
                onStart: () => { if (checkTargets) void startAudioCheck(checkTargets) },
                onStop: stopAudioCheck,
                focus: focusOf('audio'),
                //? under what it says: the albums it found, a small heading each kind - each row opening its album
                children: check && !check.running ? FOUND_GROUPS.filter((group) => check.found[group].length > 0).map((group) => (
                  <div key={group} class="app-care-found">
                    <h4 id={`app-care-found-${group}`} class="app-care-found-title">{FOUND_TITLES[group]} · {check.found[group].length}</h4>
                    <ul class="app-care-held" aria-labelledby={`app-care-found-${group}`}>
                      {check.found[group].map((row, index) => {
                        const current = isOpen(row)
                        return (
                          //? by its place: a rename in the panel can give two rows of a group one path (a disc folder
                          //? merged into its sibling), and the lists never reorder
                          <li key={`${index}:${row.path}`}>
                            <button
                              type="button"
                              class={`app-care-found-row${current ? ' is-current' : ''}${row.deleted ? ' is-done' : ''}`}
                              {...(current ? { 'aria-current': 'true' as const } : {})}
                              {...(row.deleted && !current ? { 'aria-disabled': 'true' as const } : {})}
                              onClick={(event) => openRow(event, row)}
                            >
                              <span class="app-care-held-name" dir="auto">{row.name}</span>
                              {row.deleted && <span class="app-care-found-mark">{MARK_WORDS.deleted}</span>}
                              {row.line && <span class="app-care-held-path">{row.line}</span>}
                            </button>
                            {/* (F4b) Find another copy, beside the row (never inside its button): by the album as the
                                scan in hand has it - its issues outstanding, its release - so a row whose album is
                                gone, or not flagged, offers nothing */}
                            {!row.deleted && scanned(row.path) && (
                              <FindAnotherButton
                                album={scanned(row.path)!}
                                outstanding={outstandingIssues(scanned(row.path)!)}
                                permissions={accessNow().permissions}
                                checks={library.audioCheck?.available !== false}
                                another={another}
                                name={row.name}
                                wrap="app-find-another app-care-another"
                              />
                            )}
                          </li>
                        )
                      })}
                    </ul>
                  </div>
                )) : null,
              })}
            </section>}
          </>
        )}
        {/* (2.0.0-player.51) with logins on: what nobody has in their library, and the flagged downloads */}
        {sessionMe()?.auth === 'on' && parts.held && <HeldByNobody live={live} />}
      </div>
    </section>
  )
}

/**
 * One run of the page - a Get run, or the fake FLAC check - drawn the one way (3.0.10: it was the Get runs' own
 * markup): its heading; its button, which is Stop while it runs ("Stop after this album · 3 of 12" - the album
 * being done, as Stopping and Stopped say it) and is not drawn while there is nothing to take or the library is
 * being read again; what it will act on; and what the last one did, kept until the next. A function, not a
 * component: what it draws is the page's own, and it calls no hook.
 */
function runSection({
  id, title, running, stopping, count, label, plan, result, onStart, onStop, focus, children,
}: {
  id: RunId
  title: string
  /** under way: how far it has got - null while it isn't */
  running: { done: number; total: number } | null
  stopping: boolean
  /** how many albums it would take - null while it can't be offered (no real scan yet, or behind the disk) */
  count: number | null
  label: string
  plan: string
  result: string
  onStart: () => void
  onStop: () => void
  focus: {
    button: (element: HTMLButtonElement | null) => void
    words: (element: HTMLParagraphElement | null) => void
    onFocus: () => void
    onBlur: (event: FocusEvent) => void
  }
  children?: ComponentChildren
}) {
  return (
    <section key={id} class="app-care-run" aria-labelledby={`app-care-${id}`}>
      <div class="app-care-head">
        <h3 id={`app-care-${id}`} class="app-care-heading">{title}</h3>
        {running ? (
          <button
            type="button"
            class="app-button app-care-button is-running"
            aria-disabled={stopping ? 'true' : undefined}
            ref={focus.button}
            onFocus={focus.onFocus}
            onBlur={focus.onBlur}
            onClick={onStop}
          >
            <span class="app-care-spin" aria-hidden="true" />
            {/* (2.0.8, UX batch 5) what Stop does, on the button - it was only in its title, which a phone never shows;
                the count is the album being fetched (done + 1), as Stopping and Stopped say it */}
            {stopping ? `Stopping after ${running.done + 1} of ${running.total}` : `Stop after this album · ${Math.min(running.done + 1, running.total)} of ${running.total}`}
          </button>
        ) : count !== null && count > 0 ? (
          <button
            type="button"
            class="app-button app-care-button"
            ref={focus.button}
            onFocus={focus.onFocus}
            onBlur={focus.onBlur}
            onClick={onStart}
          >
            {label} · {count}
          </button>
        ) : null}
      </div>
      <p class="app-care-note">{plan}</p>
      {/* always there: what the last run did, said as it ends and kept until the next */}
      <p
        ref={focus.words}
        class="app-care-result"
        role="status"
        tabIndex={-1}
      >
        {result}
      </p>
      {children}
    </section>
  )
}
