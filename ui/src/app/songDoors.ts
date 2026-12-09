import { getReleaseGroup } from '../api/musicbrainz'
import { navidromeAlbumFor } from '../api/store'
import type { ReleaseGroupResponse } from '../api/types'
import { isAbort, type Latest } from '../lib/latest'
import type { OwnedIndex } from '../lib/owned'
import { songAlbumHeldReleases, songAlbumHolding, type Song as FoundSong, type SongAlbum, type SongEvidence } from '../lib/songs'
import type { Album } from '../player/api'
import { keep, kept, songGet } from './pressingLists'
import type { GetRequest } from './Sources'
import { ownedNow } from './useOwned'
import { takeOpener } from './useSheet'

/**
 * What a MusicBrainz song's row does (2.1.80): the album it is on opened, and Get on the album it names - Search's own
 * two (app/Search.tsx, 2.0.0-player.53 and .55), moved here whole so the artist page's search (app/ArtistPage.tsx)
 * opens and gets a song exactly as Search does, by the same code. Plain functions: the page hands over its own
 * latestOnly, its own busy marks and where a tap goes, and nothing here keeps state or plays anything.
 */

/** What a song's album opens with: what the page knows of the library, and its own doors. */
export interface SongDoors {
  /** /library/owned's answer as the page has it */
  index: OwnedIndex | null
  /** what else says a pressing you hold has the song (lib/songs.ts SongEvidence) */
  evidence: SongEvidence
  /** the page's latestOnly for a row looking for the album you have: only the newest tap opens, and the page calls it
   *  off when the box changes or it stops being what shows */
  heldRequests: Latest
  /** the row busy while it looks: the song's key and the album's id, or null */
  setOpening: (key: string | null) => void
  /** the album you have */
  onOpenAlbum: (album: Album) => void
  /** the album you don't have, on a pressing with the song's recordings, the song marked */
  onOpenSongAlbum: (album: { id: string; title: string }, song: readonly string[]) => void
}

/**
 * An album a song is on (2.0.0-player.53): the album you don't have, opened on a pressing with the song's
 * recordings, the song marked (App) - or the album you have when you hold the song on it:
 *  - a pressing the song was found on, or whose kept tracklist has it: Navidrome's album for it from the id
 *    bridge, through the held rows' latestOnly, as a held row opens it;
 *  - a pressing the library's search shows the song on: that album of Navidrome's, at once;
 *  - only a pressing nothing vouches for - the album's pressings asked first, the row busy (they are the album
 *    page's own, kept, so it then asks nothing): a held pressing with the song opens the album you have, through
 *    the bridge; none, the album you don't have, on a pressing with it.
 * Navidrome not having found it, the bridge failing or MusicBrainz failing: the album you don't have. The box
 * changing, or the page no longer showing, calls any of it off (the page's, through `heldRequests`).
 */
export function openSongAlbum(doors: SongDoors, song: FoundSong, album: SongAlbum): void {
  const { index, evidence, heldRequests, setOpening, onOpenAlbum, onOpenSongAlbum } = doors
  const key = `${song.key}\n${album.id}`
  const open = () => onOpenSongAlbum({ id: album.id, title: album.title }, album.recordings)
  const yours = (releases: readonly string[], request = heldRequests.begin()) => {
    setOpening(key)
    navidromeAlbumFor(releases, request.signal).then(
      (found) => {
        if (!request.current()) return
        setOpening(null)
        if (found) onOpenAlbum({ id: found, name: album.title, ...(album.credit ? { artist: album.credit } : {}) })
        else open()
      },
      (reason: unknown) => {
        if (!request.current() || isAbort(reason)) return
        setOpening(null)
        open()
      },
    )
  }
  const releases = songAlbumHeldReleases(index, album, song, evidence)
  if (releases.length) {
    yours(releases)
    return
  }
  const holding = songAlbumHolding(index, album, song, evidence)
  if (holding.albums.length) {
    //? superseding any look still out, so a late one opens nothing over this
    heldRequests.supersede()
    setOpening(null)
    onOpenAlbum({ id: holding.albums[0]!, name: album.title, ...(album.credit ? { artist: album.credit } : {}) })
    return
  }
  //? nothing held - or the pressings already kept, and none you hold has the song: the album you don't have
  if (!holding.other.length || kept(album.id)) {
    open()
    return
  }
  const request = heldRequests.begin()
  setOpening(key)
  getReleaseGroup(album.id, request.signal).then(
    (found) => {
      if (!request.current()) return
      //? only a complete list is kept (pressingLists' rule) - a broken-off one still says what it says
      if (!found.problem) keep(album.id, found)
      const held = songAlbumHeldReleases(ownedNow()?.index ?? index, album, song, { ...evidence, pressings: () => found.releases })
      if (held.length) {
        yours(held, request)
        return
      }
      setOpening(null)
      open()
    },
    (reason: unknown) => {
      if (!request.current() || isAbort(reason)) return
      setOpening(null)
      open()
    },
  )
}

/** What a song's Get goes through: the page's latestOnly for a Get chip's lookup, its busy mark, and its doors. */
export interface SongGets {
  /** only the newest tap opens the sheet */
  getRequests: Latest
  /** the chip "Getting…" while its pressings are asked for: the song's key and the album's id, or null */
  setResolving: (key: string | null) => void
  /** the Sources sheet, focus given back to `opener` */
  onGet: (request: Omit<GetRequest, 'key'>, opener: HTMLElement | null) => void
  onOpenSongAlbum: (album: { id: string; title: string }, song: readonly string[]) => void
}

/**
 * Get on a MusicBrainz song (2.0.0-player.55): the album it names, on a pressing that has the song (songGet) -
 * its pressings from the session's lists, else asked, through getRequests (only the newest tap opens), the chip
 * "Getting…" meanwhile. MusicBrainz unable to list them: the album page opens instead, the song marked, and its Get
 * takes over - a download is never filed without a year. The chip takes focus in the tap (the WebKit rule), so the
 * sheet has it to give back as it closes.
 */
export async function getSongAlbum(gets: SongGets, song: FoundSong, album: SongAlbum, event: MouseEvent): Promise<void> {
  const { getRequests, setResolving, onGet, onOpenSongAlbum } = gets
  const opener = takeOpener(event)
  const request = getRequests.begin()
  const key = `${song.key}\n${album.id}`
  let pressings: ReleaseGroupResponse | null = kept(album.id)
  if (!pressings) {
    setResolving(key)
    try {
      const found = await getReleaseGroup(album.id, request.signal)
      if (!found.problem) {
        keep(album.id, found)
        pressings = found
      }
    } catch (reason) {
      if (!request.current() || isAbort(reason)) return
    }
  }
  if (!request.current()) return
  setResolving(null)
  const get = songGet(album, album.recordings, pressings)
  if (get) onGet(get, opener)
  else onOpenSongAlbum({ id: album.id, title: album.title }, album.recordings)
}
