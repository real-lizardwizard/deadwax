import type { JSX } from 'preact'
import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'preact/hooks'

import { addToMyLibrary } from '../api/me'
import type { Candidate, DownloadRelease } from '../api/types'
import { useCandidateSearch } from '../hooks/useCandidateSearch'
import { useDismiss } from '../hooks/useDismiss'
import { panelIsModal, type PanelStyle } from '../lib/appFrame'
import {
  NOTHING_LOSSLESS_NOTE, SIGNAL_LABELS, SORT_LABELS, candidateKey, noSignalMinimums, noneMatchLine, nothingFoundLine, nothingLossless, nothingLosslessLine,
  passesFilters, searchedLine, searchingLine, sortCandidates, sourcesAnnouncement, storeNotes, type CandidateSort,
} from '../lib/candidates'
import { joinDownload } from '../lib/downloadRequests'
import { announceAddedToLibrary } from '../lib/libraryEvents'
import { addedStatus, storeStatusFor } from '../lib/perPerson'
import { NOT_ASKED, NO_FOLDER_WHY, OTHER_SEARCH_WHY, SOURCES_TITLE, leftOutWords, sourcesHead } from '../lib/replaceCopy'
import {
  GET_SETTINGS_DEFAULT, NO_SOURCE_FILTERS, PICK_SORT, SAMPLE_RATE_FLOORS, candidateFilters, floorFilters, pressedCount, sampleRateChip, signalsSet,
  sourceChips, type SourceFilters,
} from '../lib/getSettings'
import { ChevronDownIcon, CloseIcon, SearchIcon } from '../player/icons'
import { ReplaceConfirm } from './ReplaceConfirm'
import { SourceCard } from './SourceCard'
import { StoreState } from './StoreState'
import { askGetSettings, formatPreferenceNow, getSettingsNow, useGetSettings } from './useGetSettings'
import { takeOpener, useSheet } from './useSheet'
import { errorLine, errorNote } from './ErrorNote'

/** A Get: what it downloads, and what the sheet's heading says it is for. */
export interface GetRequest {
  /** the release a download files as - lib/releasePayload.ts */
  release: DownloadRelease
  /** "Third · CD · 2008 · GB · Island", or "Third · the album as a whole" */
  subtitle: string
  /** a new number for every Get, so the same album got twice searches twice */
  key: number
  /**
   * The album-you-don't-have page that asked - its group id (2.0.0-player.19). On a desktop the page
   * stays usable beside the Sources panel, and choosing another pressing there searches again for it.
   */
  from?: string
  /** That search again, for another pressing: the chips stay as they are, and nothing is picked for
   *  you - you are choosing, as with a Re-search. */
  again?: boolean
  /**
   * (F4b) Find another copy: the album already in the library this Get looks for ANOTHER copy of, to replace
   * it. The sheet then says so, shows who is left out and why, never picks for you, and asks once more before
   * a Get (ReplaceConfirm.tsx). Absent for every ordinary Get, and nothing about one changes.
   */
  replaces?: ReplaceTarget
}

/** The album a search for another copy would replace, as the scan had it when the button was pressed. */
export interface ReplaceTarget {
  /** its folder, relative to the library, as the scan lists it */
  path: string
  album: string
  artist: string
  /** how many songs the folder holds */
  songs: number
  formats: readonly string[]
  total_size: number
}

//? each Signals chip's list its own id
let signalLists = 0
/** (2.0.6, UX batch 3) The desktop's Signals chip's name: the least each part of the match may be. */
export const MATCH_DETAILS = 'Match details'
/** (2.0.6) What the sheet says under its asking line (it said "slskd listens for answers for a few seconds."). */
export const SEARCH_TAKES = 'This takes a few seconds.'
//? each sheet's query form its own id, for Search again's aria-controls
let queryForms = 0
/**
 * The desktop panel's Signals chip (2.0.0-player.19), as DesktopRequest.dc.html draws it beside the
 * phone's three: the least each of the score's six signals may be, as the main page's candidates
 * panel had them - a slider each, 0 for any, with a count on the chip of how many are set so a
 * minimum is never a filter on out of sight. A tap outside closes it, as does Escape - taken here,
 * so it doesn't close the panel too.
 */
export function SignalsChip({
  minimums,
  onChange,
}: {
  minimums: Readonly<Record<string, number>>
  onChange: (next: Record<string, number>) => void
}) {
  const id = useMemo(() => `app-signals-${++signalLists}`, [])
  const [open, setOpen] = useState(false)
  const root = useRef<HTMLDivElement>(null)
  const button = useRef<HTMLButtonElement>(null)
  useDismiss(root, open, () => setOpen(false))
  const set = signalsSet(minimums)

  return (
    <div
      class="app-signals"
      ref={root}
      onKeyDown={(event: KeyboardEvent) => {
        if (!open || event.key !== 'Escape') return
        event.preventDefault()
        setOpen(false)
        button.current?.focus()
      }}
    >
      <button
        ref={button}
        type="button"
        class={`app-chip${set ? ' is-on' : ''}`}
        aria-expanded={open}
        aria-controls={id}
        onClick={() => setOpen((was) => !was)}
      >
        {set ? `${MATCH_DETAILS} · ${set}` : MATCH_DETAILS}
      </button>
      <div id={id} class="app-signals-popover" role="group" aria-label="The least each part of the match may score" hidden={!open}>
        {Object.entries(SIGNAL_LABELS).map(([signal, name]) => {
          const value = minimums[signal] ?? 0
          return (
            <label key={signal} class="app-signals-row">
              <span class="app-signals-name">{name.charAt(0).toUpperCase() + name.slice(1)}</span>
              <input
                class="app-signals-range"
                type="range"
                min={0}
                max={100}
                step={5}
                value={value}
                onInput={(event) => onChange({ ...minimums, [signal]: Number((event.currentTarget as HTMLInputElement).value) })}
              />
              <span class="app-signals-value app-mono">{value ? value : 'any'}</span>
            </label>
          )
        })}
        <button type="button" class="app-signals-reset" disabled={!set} onClick={() => onChange(noSignalMinimums())}>
          Reset
        </button>
      </div>
    </div>
  )
}

/**
 * The desktop panel's sample-rate floor (2.0.0-player.50), beside Signals: Any, 44.1, 48, 88.2 or 96 kHz
 * and up, judged by the folder's worst file, a folder that reported no sample rate never passing one
 * (lib/candidates.ts). A chip holding the platform's own picker, as the sort is - the select covers it
 * whole, unseen, and the chip says the floor, pressed while one is set so it is never a filter on out of
 * sight. A panel's alone, as Signals is.
 */
export function RateChip({ rate, onChange }: { rate: number; onChange: (rate: number) => void }) {
  return (
    <label class={`app-chip app-sources-rate${rate ? ' is-on' : ''}`}>
      <span class="app-visually-hidden">The least sample rate</span>
      <span aria-hidden="true">{sampleRateChip(rate)}</span>
      <select
        class="app-sources-sort-select"
        value={String(rate)}
        onChange={(event) => onChange(Number((event.currentTarget as HTMLSelectElement).value))}
      >
        {SAMPLE_RATE_FLOORS.map((floor) => (
          <option key={floor.value} value={String(floor.value)}>
            {floor.label}
          </option>
        ))}
      </select>
      <ChevronDownIcon class="app-sources-sort-icon" />
    </label>
  )
}

/**
 * Choose a source (2.0.0-player.15, Sources.dc.html): the sheet a Get opens - "Get the album" on the
 * album you don't have, or a Get chip on a Search row - over everything, under Now Playing's menu and
 * Info (z 25). Soulseek is searched for the release the Get was for (hooks/useCandidateSearch.ts),
 * and each folder found is a card (SourceCard.tsx); a card's Get asks for the download in the tap -
 * the pending row is in Requests from that moment - and `onQueued` closes the sheet and shows
 * Requests.
 *
 *  - THE CHIPS: Lossless (every file lossless: unknown never passes), 24-bit, Free slot, Complete
 *    albums only (2.0.0-player.50: every track of the pressing present, as the cards count Tracks),
 *    and the sort. They start as the quality floor (You > Getting albums) - a floor drawn as a chip
 *    pressed, never a filter on out of sight; a 320 kbps floor has its own chip, shown only then.
 *  - THE BEST MATCH - the highest score through the chips - has the purple edge and the one solid
 *    Get wherever the sort puts it: "smallest first" moves it down the list, never onto another
 *    card (review).
 *  - "PICK THE BEST SOURCE FOR ME": on a fresh Get the best match at AUTO_GRAB_MIN_SCORE or more
 *    through the chips is asked for straight away and Requests shows; when nothing qualifies, or the
 *    pressing is held or on its way, the cards show with a line saying why.
 *  - THE STATES: asking (the sweep, and the names being asked for); slskd unable to search (its own
 *    words - "slskd isn't logged in to Soulseek...", the 409 explanation the server builds) with Try
 *    again; nothing found, with the query to edit and Re-search (scored Lossless only with answers in,
 *    "nothing lossless", and the Format named - 2.0.0-player.41); folders found and none passing the
 *    chips, with Clear filters; and the store's answer - held whole or downloading whole stands where
 *    the cards would be (the server searched nothing), a part held, a part downloading and other
 *    pressings are notes above them. A Get slskd or deadwax refuses (deadwax's 409 "already
 *    downloading from bob", a peer offline) shows on its row in Requests as "refused", in their words.
 *
 * A sheet like the others (useSheet.ts): its own scroll lock, focus in to Cancel and back to the Get
 * that opened it, Escape, a tap on the backdrop above it; inert while closed. Cancel, the backdrop
 * and Escape let the search go IN the gesture (review): left to an effect after the next frame, an
 * answer landing in between could still pick - and queue - a source after Cancel. Its list is the
 * one part that scrolls, and says so itself (`touch-action: pan-y`). It stays mounted, showing the
 * last Get, so it slides away still drawn. A leaf in all but the settings, which it reads from their
 * store (useGetSettings.ts): asked each time it opens and before every search it starts (below), the
 * defaults until the first answer is in - a Get then shows the sources, the safe way round.
 *
 * SEARCH AGAIN (2.0.0-player.41): when folders WERE found - the cards, or none passing the chips - a
 * "Search again" text button under them, after the line saying what was searched, opens the same
 * query to edit under it (a disclosure: aria-expanded, focus to the field, a second tap closes it),
 * as the main page's candidates panel always had it. The edited-query rule is the hook's, unchanged.
 * A search starting closes it again. Since 2.1.27 (James: "search again should be somewhere near the
 * top as well", then "maybe on the right of 'choose a source'", as the iPhone app has it) a second
 * one is in the head - at the right of "Choose a source" on a phone, the words or under 390px the
 * search icon; before the close button on a desktop's panel - whose query form opens above the
 * chips, outside the list, so no scroll takes it away. One form at a time: the other's tap moves it.
 *
 * WHY EACH SCORED AS IT DID (2.0.0-player.41): each card's signals and the edition words in its
 * folder's name (SourceCard.tsx) - always shown on a desktop's panel, behind a tap on the score in a
 * phone's sheet.
 *
 * THE FORMAT a search is scored by is You > Getting albums' Format (2.0.0-player.41), from the same
 * store as the floor - waited for, the search already showing as asking, while a read is out or
 * deadwax has not yet said what it is; at once otherwise. EVERY search the sheet starts - a Get, the
 * desktop panel following the page, Try again, a Re-search - asks deadwax for the settings first
 * (`begin`, review: a desktop panel stays open across Gets and pressings, and only its opening asked,
 * so a Format changed on another device meanwhile never reached a search), so a Format changed
 * elsewhere is the one searched by. Lossless only can leave nothing of an answer Soulseek did give
 * (matching.py drops every folder with no lossless file): then the sheet says nothing lossless was
 * found, and why, rather than that Soulseek found nothing (lib/candidates.ts nothingLossless).
 *
 * FIND ANOTHER COPY (F4b, `request.replaces` - lib/replaceCopy.ts): the head says "Find another copy", that
 * only FLAC copies are shown, and the server's own sentence when it doesn't know who the copy you have came
 * from. The album held is no bar to the search (the store's box is drawn only for a download already on its
 * way); a peer left out - the copy came from them, or theirs was refused before - keeps its card, last,
 * saying why, its Get off and never the best match; nothing is picked for you; and a Get asks once more
 * (ReplaceConfirm.tsx), the sheet under the question inert and Escape the question's alone.
 *
 * For VoiceOver (review): one live region, always in the sheet, says each outcome in a line
 * (lib/candidates.ts sourcesAnnouncement) - asking, slskd's refusal, the store's box, nothing found,
 * none passing, how many sources - so someone waiting on Cancel hears the search end. And Try again,
 * Re-search and Clear filters each end the state they sit in, so before they do, focus goes to the
 * list (a tab stop of -1): never to the page, outside the dialog.
 *
 * ON A DESKTOP (2.0.0-player.19) it is the side panel, as DesktopRequest.dc.html draws it - a third
 * column from 1280px, a drawer over the page's edge below that (lib/appFrame.ts's panel rule) - and
 * NOT modal: the page beside it stays usable, which is the point - the pressings and their sources
 * side by side. So no scroll lock and no backdrop, and Escape closes it only from inside it (its box
 * takes focus from a click on anything in it that can't, so a click on its heading still counts). Its
 * head is the board's: "Sources", what they are for under it, and a close button; its chips gain
 * Signals (SignalsChip, above), whose minimums filter only while it is a panel - and, since
 * 2.0.0-player.50, a sample-rate floor (RateChip, above), the same way - Signals right after Free
 * slot, Complete albums only and the floor after it, so Signals keeps its place on the row's first line
 * (review). The cards are the SAME
 * cards - James chose cards over a comparison table on a desktop too. The album page asks it to search
 * again as another pressing is chosen (`again`): the chips you set stay set, and nothing is picked for
 * you.
 */
export function Sources({
  open,
  request,
  opener,
  onClose: closeSheet,
  onQueued,
  panel = 'sheet',
  covered: under = false,
}: {
  open: boolean
  request: GetRequest | null
  opener?: { current: HTMLElement | null } | undefined
  onClose: () => void
  /** a download was asked for: the sheet goes, and Requests shows */
  onQueued: () => void
  /** how it is drawn: a sheet (a phone), or a desktop's side panel - a drawer or a third column */
  panel?: PanelStyle
  /** something over the whole screen - the desktop's visualizer (2.0.0-player.20): a panel left open
   *  under it is inert, and out of what a screen reader can reach, until it goes */
  covered?: boolean
}) {
  const modal = panelIsModal(panel)
  const cancel = useRef<HTMLButtonElement>(null)
  const scroller = useRef<HTMLDivElement>(null)
  const box = useRef<HTMLDivElement>(null)
  const { settings } = useGetSettings(open)

  const floor = (settings ?? GET_SETTINGS_DEFAULT).quality_floor
  const [filters, setFilters] = useState<SourceFilters>(() => floorFilters(floor))
  //? the desktop's Signals chip: the least each signal may be (none on a phone, where none is drawn)
  const [signals, setSignals] = useState<Record<string, number>>(noSignalMinimums)
  //? the desktop's sample-rate floor (2.0.0-player.50), Hz, 0 for any - a panel's alone, as Signals is
  const [rate, setRate] = useState(0)
  const [sort, setSort] = useState<CandidateSort>('score')
  //? the chips were tapped since this Get began: the settings landing late don't re-seed them then
  const touched = useRef(false)

  //? The Signals chip's minimums apply only where the chip is drawn - the desktop's panel. Carried into
  //? a phone's sheet (a window narrowed under 1024px, an iPad turned upright, the panel open) they are
  //? kept for the panel again but filter nothing: a minimum is never a filter on out of sight.
  const minimums = modal ? undefined : signals
  const minRate = modal ? 0 : rate
  const filtersNow = useRef(filters)
  filtersNow.current = filters
  const minimumsNow = useRef(minimums)
  minimumsNow.current = minimums
  //? what the sheet shows now, read as a join answers (2.0.0-player.49)
  const showingNow = useRef({ open, key: request?.key })
  showingNow.current = { open, key: request?.key }
  const minRateNow = useRef(minRate)
  minRateNow.current = minRate

  //? (F4b) a search for another copy: of the album folder the request names
  const replacing = request?.replaces ?? null
  const replacingNow = useRef(replacing)
  replacingNow.current = replacing
  const state = useCandidateSearch({
    //? read as the answer lands: the settings as they are then, and the chips
    picking: () => ({
      pick: getSettingsNow().get_mode === 'pick',
      filters: candidateFilters(filtersNow.current, minimumsNow.current, minRateNow.current),
      sort: PICK_SORT,
    }),
    onPicked: onQueued,
    //? (F4b) the folder a search for another copy would replace, read as each search begins
    replaces: () => replacingNow.current?.path ?? null,
    //? You's Format, per search - waited for while a read is out, or until deadwax has first answered
    formatPreference: formatPreferenceNow,
  })

  //? Search again, when folders were found: the query to edit, opened under them ('bottom') or, from
  //? the head's (2.1.27), above the chips ('top') - one at a time, null closed
  const [again, setAgain] = useState<'top' | 'bottom' | null>(null)
  const againId = useMemo(() => `app-sources-again-${++queryForms}`, [])
  const againTopId = useMemo(() => `app-sources-again-top-${++queryForms}`, [])
  const toggleAgain = (place: 'top' | 'bottom') => setAgain((was) => (was === place ? null : place))
  const againField = useRef<HTMLInputElement>(null)

  //? Every search the sheet starts asks deadwax for the settings first (review): set going before the
  //? search reads the Format, so formatPreferenceNow() waits for its answer - on a sheet just opened it
  //? joins the read useGetSettings has just begun, and on a desktop panel already open (a Get, or the
  //? panel following the page) it is the only one. The floor and the pick rule follow it as before.
  const begin = (release: DownloadRelease, fresh?: boolean) => {
    void askGetSettings()
    state.start(release, fresh)
  }
  //? ...whose Get asks first: the copy picked, until the question is answered - and the Get it gives focus back to
  const [confirming, setConfirming] = useState<Candidate | null>(null)
  const confirmOpener = useRef<HTMLElement | null>(null)
  //? (review, L7) "Get and replace" that asked for nothing: why, for whoever runs deadwax - the line says the rest
  const [notAsked, setNotAsked] = useState<string | null>(null)
  //? the question is over the sheet as the visualizer can be: Escape is the question's, and the sheet under it inert
  const covered = under || confirming !== null

  //? Cancel, the backdrop and Escape: the search let go in the gesture, then the sheet closes
  const onClose = () => {
    state.stop()
    closeSheet()
  }
  useSheet({ open, covered, onClose, lockClass: 'app-sources-open', first: cancel, opener, modal, area: box })

  //? every Get searches afresh, its chips the quality floor again - but the desktop panel following
  //? the page to another pressing (`again`) searches for that one with the chips as you left them,
  //? and picks nothing
  useEffect(() => {
    if (!open || !request) return
    if (scroller.current) scroller.current.scrollTop = 0
    //? a new search - a Get, or the panel following the page - starts with Search again closed
    setAgain(null)
    setConfirming(null)
    setNotAsked(null)
    if (request.again) {
      begin(request.release, false)
      return
    }
    touched.current = false
    setFilters(floorFilters(getSettingsNow().quality_floor))
    setSignals(noSignalMinimums())
    setRate(0)
    setSort('score')
    begin(request.release)
  }, [open, request?.key])

  //? the backstop: however the sheet closed (a Get handing over, App), the search goes with it
  useEffect(() => {
    if (!open) state.stop()
  }, [open])
  //? ...and a question still up goes with it
  useEffect(() => {
    if (!open) setConfirming(null)
  }, [open])
  //? ...and what the last answer's "Get and replace" said goes with that answer (a Search again)
  useEffect(() => {
    setNotAsked(null)
  }, [state.search?.result])

  //? the question answered "Cancel": focus back on the Get that asked it (the sheet is no longer inert by now)
  useLayoutEffect(() => {
    if (confirming) return
    const back = confirmOpener.current
    confirmOpener.current = null
    if (back && open && back.isConnected) back.focus({ preventScroll: true })
  }, [confirming])

  //? the settings arriving after the sheet opened: the chips become the floor, unless already tapped
  useEffect(() => {
    if (open && settings && !touched.current) setFilters(floorFilters(settings.quality_floor))
  }, [settings?.quality_floor])

  const search = state.search
  const result = search?.result ?? null
  //? (review, L1) the cards are the SEARCH's, so their Get follows its mode, not the request's: for one render a
  //? new request can be over the last search's cards, and a replace's cards must never be handed the plain Get
  const replaceMode = !!search?.replaces
  //? (2.0.0-player.51) the answer Add to my library added from: its box says it's yours now
  const [addedFrom, setAddedFrom] = useState<object | null>(null)

  //? Search again opened: focus in the field, the query ready to edit
  useLayoutEffect(() => {
    if (again) againField.current?.focus({ preventScroll: false })
  }, [again])

  //? a Re-search - from Search again or from nothing found - closes Search again as it starts
  const requery = () => {
    keepFocus()
    setAgain(null)
    void askGetSettings()
    state.requery()
  }
  const chosen = useMemo(() => candidateFilters(filters, minimums, minRate), [filters, minimums, minRate])
  const passing = useMemo(() => (result?.candidates ?? []).filter((candidate) => passesFilters(candidate, chosen)), [result, chosen])
  const shown = useMemo(() => sortCandidates(passing, sort), [passing, sort])
  //? the best match through the chips - the top of the list by score, as a pick goes - wherever the
  //? sort puts it; (F4b) never a peer left out of a search for another copy (sortCandidates keeps those last)
  const best = useMemo(() => {
    const top = sortCandidates(passing, 'score')[0]
    return top && !top.left_out ? candidateKey(top) : null
  }, [passing])

  //? a button that ends the state it sits in hands focus to the list first, never to the page
  function keepFocus() {
    scroller.current?.focus({ preventScroll: true })
  }

  /**
   * The query to edit and search Soulseek with again (2.0.0-player.15's, when nothing was found; since
   * 2.0.0-player.41 also behind "Search again" when folders were): the field holds what was searched,
   * and only an EDITED query is searched as typed (the hook's queryOverride - the box shows the first
   * of the names searched, and re-running it as typed would drop the rest). A `<form>`, so Enter works.
   * Drawn in place (not a component of its own), so it is part of the sheet's own tree.
   */
  const queryForm = (said: JSX.Element | null, id?: string) => (
    <form
      {...(id ? { id } : {})}
      class={`app-sources-state${id ? ' is-again' : ''}${id === againTopId ? ' is-top' : ''}`}
      onSubmit={(event) => {
        event.preventDefault()
        requery()
      }}
    >
      {said}
      <label class="app-sources-query">
        <span class="app-sources-query-label">Search for</span>
        <input
          {...(id ? { ref: againField } : {})}
          class="app-sources-query-input"
          type="search"
          value={state.query}
          onInput={(event) => state.setQuery((event.currentTarget as HTMLInputElement).value)}
          enterKeyHint="search"
          autoComplete="off"
          autoCapitalize="none"
          spellcheck={false}
        />
      </label>
      <button type="submit" class="app-button">
        Search
      </button>
    </form>
  )

  //? "Search again" under folders found: a disclosure - the query to edit opens under it, a second tap
  //? closes it again, and the head's moves it up there
  const searchAgain = (
    <>
      <div class="app-sources-again">
        <button type="button" class="app-text-button" aria-expanded={again === 'bottom'} aria-controls={againId} onClick={() => toggleAgain('bottom')}>
          Search again
        </button>
      </div>
      {again === 'bottom' && queryForm(null, againId)}
    </>
  )

  const toggle = (key: keyof SourceFilters) => {
    touched.current = true
    setFilters((now) => ({ ...now, [key]: !now[key] }))
  }
  //? the chips, and on a desktop Complete albums only drawn after Signals (review, 2.0.0-player.50):
  //? before it, it put Signals at the panel row's very edge, so the label growing as a minimum was set
  //? wrapped Signals - and its popover, anchored to it - out from under the slider being dragged
  const chipList = sourceChips(floor, filters)
  const chipButton = (chip: (typeof chipList)[number]) => (
    <button key={chip.key} type="button" class={`app-chip${chip.on ? ' is-on' : ''}`} aria-pressed={chip.on} onClick={() => toggle(chip.key)}>
      {chip.label}
    </button>
  )

  const get = (candidate: Candidate) => {
    if (state.download(candidate, shown)) onQueued()
  }
  //? (F4b) in a search for another copy a card's Get ends in songs being deleted, so it asks first - nothing is
  //? asked of deadwax until the question is answered - and the Get of a peer left out does nothing at all.
  //? (review, L6) The Get is taken from its own tap, as every sheet's opener is (useSheet.ts takeOpener): WebKit
  //? never focuses a tapped button, so document.activeElement there was something else, and Cancel lost focus
  const askFirst = (candidate: Candidate, event?: { currentTarget: EventTarget | null }) => {
    if (candidate.left_out) return
    confirmOpener.current = event ? takeOpener(event) : null
    setNotAsked(null)
    setConfirming(candidate)
  }
  /*
   * "Get and replace" (review, L1, L7). Nothing is sent unless the search on screen is for the folder the
   * question named: `search.replaces` is the string this search's Find sent - the target's path as the scan
   * spelled it - so the two are compared as they are, exactly. The server's own spelling of that folder
   * (`result.replaces.path`: its reading of the same string, which can differ - a root-joined or relative
   * path made library-relative) is not compared with the scan's; it is what download() sends on, since
   * /enqueue takes no other. Without it, or with the search another's, nothing is asked for and the sheet
   * says so; the hook refuses again on its own (useCandidateSearch download's `named`).
   */
  const confirmed = () => {
    const candidate = confirming
    const target = replacing
    setConfirming(null)
    if (!candidate || !target || !search?.result) return
    if (search.replaces !== target.path) {
      setNotAsked(OTHER_SEARCH_WHY)
      return
    }
    if (!search.result.replaces?.path) {
      setNotAsked(NO_FOLDER_WHY)
      return
    }
    if (!state.download(candidate, shown, target.path)) return
    //? handed over, so focus goes with the sheet - not back to the Get (which has it back in every other case)
    confirmOpener.current = null
    onQueued()
  }

  //? (2.0.0-player.49) a download somebody else asked for is yours to join - judged against your floor -
  //? and joining hands over to Requests, as a Get does
  //? (F4b) looking for another copy, the album held is the point, not a bar: only a download on its way stands in
  //? the cards' place, and the note that a download would fill a held part's gaps isn't true of a replace
  //? (review, L1) ...read by the search's own mode, as its cards are
  const stored = replaceMode && result ? { ...result, held: null } : result
  const found = stored ? storeStatusFor(stored, 'Requests', floor) : null
  const status = found && result !== null && addedFrom === result ? addedStatus(found) : found
  const join = (jobId: number) => {
    const asked = request?.key
    //? handed over only while the sheet still shows the Get that joined (closed meanwhile, it stays closed)
    return joinDownload(jobId).then(() => {
      if (showingNow.current.open && showingNow.current.key === asked) onQueued()
    })
  }
  //? (2.0.0-player.51) a pressing the store holds that isn't yours is added from the box, not downloaded -
  //? which then says it's yours, and tells the album page beside it (a desktop's panel leaves the page in
  //? view, and nothing else would make it ask the store again) and your library's store (review)
  const add = () => {
    if (!search || !result) return Promise.reject(new Error('Nothing to add.'))
    const from = result
    return addToMyLibrary(search.release).then(() => {
      setAddedFrom(from)
      announceAddedToLibrary()
    })
  }
  const notes = stored ? storeNotes(stored) : []
  //? (F4b) the head's lines in a search for another copy: FLAC only, and the server's word on who is left out
  const replaceLines = replacing ? sourcesHead(result?.replaces) : []
  //? (2.1.27) folders were found and are shown - the cards, or none passing the chips - so the head offers
  //? Search again too: not while asking, for an error, for the store's box, nor when nothing was found
  //? (whose query form is already there)
  const foundFolders = !!search && !search.pending && !search.error && !status && !!result && result.candidates.length > 0
  //? the head's Search again: the words, or under 390px the search icon (CSS), named the same either way
  const againInHead = foundFolders ? (
    <button
      type="button"
      class="app-sources-again-head"
      aria-label="Search again"
      aria-expanded={again === 'top'}
      aria-controls={againTopId}
      onClick={() => toggleAgain('top')}
    >
      <span class="app-sources-again-words" aria-hidden="true">Search again</span>
      <SearchIcon class="app-sources-again-icon" />
    </button>
  ) : null
  const announcement = search
    ? sourcesAnnouncement({
      pending: search.pending, release: search.release, error: search.error, status, result, shown: shown.length, notPicked: state.notPicked,
      format: search.format,
    })
    : ''

  return (
    <>
    <div class={`app-layer app-sources-layer${open ? ' is-open' : ''}${modal ? '' : ` is-panel is-${panel}`}`} aria-hidden={!open || covered} inert={!open || covered}>
      <div class="app-backdrop" onClick={onClose} />
      {/* a panel's box takes focus from a click anywhere in it that lands on nothing focusable (its
          heading, the chips' row - and in Safari a chip, which it never focuses), so Escape there is
          still from inside it */}
      <div ref={box} class="app-sources" role="dialog" aria-modal={modal ? 'true' : 'false'} aria-labelledby="app-sources-title" tabIndex={modal ? undefined : -1}>
        {modal ? (
          //? the subtitle has the sheet's whole width, and wraps: the part that tells pressings apart
          //? comes last, and is the part an ellipsis would take
          <header class="app-sources-head">
            <button ref={cancel} type="button" class="app-sources-cancel" onClick={onClose}>
              Cancel
            </button>
            <h2 id="app-sources-title" class="app-sources-title">{replacing ? SOURCES_TITLE : 'Choose a source'}</h2>
            {againInHead}
            {request && <p class="app-sources-subtitle" dir="auto">{request.subtitle}</p>}
          </header>
        ) : (
          //? the desktop panel's head, as its board has it: what they are for under the heading, and
          //? the close button at the right
          <header class="app-sources-head is-panel">
            <div class="app-sources-heading">
              <h2 id="app-sources-title" class="app-sources-title">{replacing ? SOURCES_TITLE : 'Sources'}</h2>
              {request && <p class="app-sources-subtitle" dir="auto">for <bdi>{request.subtitle}</bdi></p>}
            </div>
            <div class="app-sources-head-end">
              {againInHead}
              <button ref={cancel} type="button" class="app-sources-close" onClick={onClose} aria-label="Close the sources">
                <CloseIcon class="app-sources-close-icon" />
              </button>
            </div>
          </header>
        )}
        <p class="app-visually-hidden" role="status" aria-live="polite" aria-atomic="true">{notAsked ? NOT_ASKED : announcement}</p>
        {/* (F4b) a search for another copy says so under its head: FLAC only, and who is left out when deadwax can't tell */}
        {replaceLines.length > 0 && (
          <p class="app-sources-replace">{replaceLines.join(' ')}</p>
        )}
        {/* (review, L7) "Get and replace" that asked for nothing says so - it closed the question without a word */}
        {notAsked && errorNote(new Error(notAsked), { failed: NOT_ASKED, retry: true, class: 'app-sources-replace is-warning' })}
        {/* the head's Search again: the query to edit above the chips, outside the list (2.1.27) */}
        {foundFolders && again === 'top' && queryForm(null, againTopId)}

        <div class="app-sources-chips" role="group" aria-label="Filter the sources">
          {chipList.filter((chip) => modal || chip.key !== 'complete').map(chipButton)}
          {/* a desktop's Signals chip, before the sort as its board has it */}
          {!modal && (
            <SignalsChip
              minimums={signals}
              onChange={(next) => {
                touched.current = true
                setSignals(next)
              }}
            />
          )}
          {/* ...then Complete albums only, and its sample-rate floor (2.0.0-player.50) */}
          {!modal && chipList.filter((chip) => chip.key === 'complete').map(chipButton)}
          {!modal && (
            <RateChip
              rate={rate}
              onChange={(next) => {
                touched.current = true
                setRate(next)
              }}
            />
          )}
          <label class="app-chip app-sources-sort">
            <span class="app-visually-hidden">Sort the sources</span>
            <span aria-hidden="true">{SORT_LABELS[sort]}</span>
            <select
              class="app-sources-sort-select"
              value={sort}
              onChange={(event) => setSort((event.currentTarget as HTMLSelectElement).value as CandidateSort)}
            >
              {Object.entries(SORT_LABELS).map(([value, label]) => (
                <option key={value} value={value}>
                  {label}
                </option>
              ))}
            </select>
            <ChevronDownIcon class="app-sources-sort-icon" />
          </label>
        </div>

        <div ref={scroller} class="app-sources-scroll" tabIndex={-1} aria-busy={!!search?.pending}>
          {!search ? null : search.pending ? (
            <div class="app-sources-state">
              <span class="app-sweep app-sources-sweep" aria-hidden="true" />
              <p class="app-sources-state-text">{searchingLine(search.release)}</p>
              <p class="app-sources-state-note">{SEARCH_TAKES}</p>
            </div>
          ) : search.error ? (
            <div class="app-sources-state">
              {errorLine(search.error, search.detail, { class: 'app-sources-state-text is-warning' })}
              <button
                type="button"
                class="app-button"
                onClick={() => {
                  keepFocus()
                  begin(search.release)
                }}
              >
                Try again
              </button>
            </div>
          ) : status ? (
            <StoreState status={status} notes={notes} onJoin={join} onAdd={add} />
          ) : (
            <>
              <StoreState status={null} notes={notes} />
              {state.notPicked && <p class="app-sources-not-picked">{state.notPicked}</p>}
              {!result!.candidates.length ? (
                nothingLossless(result!, search.format) ? (
                  //? Lossless only, and Soulseek answered: nothing lossless, and the setting that left
                  //? the rest out named - the query is still there to edit, a lossless copy may be filed
                  //? under other words
                  queryForm(
                    <>
                      <p class="app-sources-state-text">{nothingLosslessLine(result!)}</p>
                      <p class="app-sources-state-note">{NOTHING_LOSSLESS_NOTE}</p>
                    </>,
                  )
                ) : (
                  queryForm(<p class="app-sources-state-text">{nothingFoundLine(result!)}</p>)
                )
              ) : !shown.length ? (
                <>
                  <div class="app-sources-state">
                    <p class="app-sources-state-text">{noneMatchLine(result!.candidates.length)}</p>
                    {pressedCount(filters, minimums, minRate) > 0 && (
                      <button
                        type="button"
                        class="app-button"
                        onClick={() => {
                          keepFocus()
                          touched.current = true
                          setFilters(NO_SOURCE_FILTERS)
                          setSignals(noSignalMinimums())
                          setRate(0)
                        }}
                      >
                        Clear filters
                      </button>
                    )}
                  </div>
                  {searchAgain}
                </>
              ) : (
                <>
                  <ul class="app-sources-list">
                    {shown.map((candidate) => (
                      <SourceCard
                        key={candidateKey(candidate)}
                        candidate={candidate}
                        best={candidateKey(candidate) === best}
                        onGet={replaceMode ? askFirst : get}
                        reasons={modal ? 'tap' : 'shown'}
                        leftOut={replaceMode ? leftOutWords(candidate) : null}
                      />
                    ))}
                  </ul>
                  <p class="app-sources-footer">{searchedLine(result!, shown.length)}</p>
                  {searchAgain}
                </>
              )}
            </>
          )}
        </div>
      </div>
    </div>
    {open && replacing && confirming && (
      <ReplaceConfirm target={replacing} candidate={confirming} onConfirm={confirmed} onCancel={() => setConfirming(null)} />
    )}
    </>
  )
}
