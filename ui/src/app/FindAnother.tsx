import type { Permissions } from '../lib/permissions'
import { APPLY_FIRST, FINDING, FIND_ANOTHER, findAnotherLabel, offerFor } from '../lib/replaceCopy'
import type { AnotherAlbum } from './pressingLists'
import type { FindAnother } from './useFindAnother'
import { takeOpener } from './useSheet'

/**
 * "Find another copy" (F4b; lib/replaceCopy.ts), as each of its three places draws it - Needs a look's row, the
 * Edit panel's line for one of the audio check's issues, Library care's Fake FLACs list: a real button of its
 * own beside what it is about (never inside a row's own button), for someone with BOTH Get albums and Look after
 * the library; "Apply a release first." in its place for an album with no release id or none for its release
 * group; nothing at all for anyone else, for an album with none of the check's issues outstanding, and where
 * the scan says this server can't check FLACs. After it, why the last press opened nothing. No hook of its own:
 * the page that draws it hands it what the one looking may do.
 *
 * `opener`: what Sources gives focus back to as it closes, when that isn't this button - the Edit panel's line
 * passes the panel's own opener, since Sources puts the panel away and this button with it.
 */
export function FindAnotherButton({ album, outstanding, permissions, checks, another, name, opener, wrap = 'app-find-another' }: {
  album: AnotherAlbum
  /** the album's issues not marked fine */
  outstanding: readonly string[]
  /** what the one looking may do, as the page that draws it reads it */
  permissions: Permissions
  /** false when the scan says this server can't check FLACs */
  checks: boolean
  another: FindAnother | undefined
  /** the album as VoiceOver hears it named */
  name: string
  opener?: (() => HTMLElement | null) | undefined
  wrap?: string
}) {
  const offer = another ? offerFor(album, outstanding, permissions, checks) : null
  if (!offer || !another) return null
  const finding = another.finding === album.path
  const problem = another.problem?.path === album.path ? another.problem.text : null
  return (
    <span class={wrap}>
      {offer === 'button' ? (
        <button
          type="button"
          class="app-text-button app-find-another-button"
          aria-label={findAnotherLabel(name)}
          aria-disabled={finding}
          onClick={(event) => {
            const own = takeOpener(event)
            if (!finding) another.find(album, opener ? opener() : own)
          }}
        >
          {finding ? FINDING : FIND_ANOTHER}
        </button>
      ) : (
        <span class="app-find-another-apply">{APPLY_FIRST}</span>
      )}
      {problem && <span class="app-find-another-problem" role="status">{problem}</span>}
    </span>
  )
}
