/**
 * The deadwax backend, in types.
 *
 * Derived from the server's own definitions, NOT from the main page's JS - the vanilla frontend
 * read some fields loosely and omits others entirely, so copying it would enshrine its
 * guesses. Canonical sources:
 *
 *   src/routes/download.py     pydantic request models + the /jobs response assembly
 *   src/matching.py            score_candidate() - the candidate shape and its signals
 *   src/store.py               job statuses, summarize_transfers()
 *   src/routes/monitor_slskd.py, src/routes/search_musicbrainz.py
 *
 * If you change one of those, change this. Nothing enforces the correspondence.
 */

/* ===== download ===== */

/**
 * Statuses a job can hold. `complete` means downloaded; `organized` means filed into the
 * library. The split matters because organizing is the only step that writes to the user's
 * filesystem, and is off (SLSKD_DOWNLOAD_PATH or LIBRARY_PATH unset) while downloads still succeed.
 */
export type JobStatus =
  | 'queued'
  | 'downloading'
  | 'complete'
  | 'organizing'
  | 'organized'
  | 'failed'
  | 'cancelled'


export interface Track {
  /** The RUNNING number across every disc — what the matcher keys on and files are named after. */
  position: number | null
  title: string
  length_ms: number | null
  /**
   * Which disc (MusicBrainz's medium position) and where on it. A multi-disc release is tagged
   * with these rather than the running number — see organizer.tag_values. Optional because
   * a release-group download has no tracklist at all.
   */
  disc?: number | null
  disc_position?: number | null
  /** The track's own credit, where it differs from the release's — a split, a compilation. */
  artist?: string | null
  artist_mbids?: string[]
  /** Its DISC's title — MusicBrainz's medium title, written as DISCSUBTITLE. Null when untitled. */
  disc_title?: string | null
  /** On a video medium, or a video recording: never an audio file (lib/release.ts isVideoTrack). */
  video?: boolean
}

/**
 * One row of GET /download/jobs: the stored job merged with live progress from slskd.
 *
 * Progress fields are derived per request rather than persisted (slskd owns them and they
 * change every second), so they are present but meaningless once a job reaches a terminal
 * status.
 */
export interface DownloadJob {
  id: number
  artist: string
  album: string
  year: string | null
  username: string
  directory: string
  status: JobStatus
  error: string | null
  created_at: string

  /** Position in the peer's upload queue. Only ever set for `queued` jobs slskd knows about. */
  queue_position: number | null

  /** 0-100, averaged over the files we asked for rather than the ones slskd reports. */
  progress: number
  /** slskd's raw transfer state string, e.g. "Completed, Succeeded". null when unmatched. */
  state: string | null
  /**
   * slskd's cumulative averageSpeed, summed. This is total bytes over total elapsed, so it
   * only ever creeps upward and never shows the current rate - do NOT render it as a speed.
   * Real speed comes from bytes_transferred deltas between polls (see ../lib/speed.ts).
   */
  speed: number
  bytes_transferred: number
  files_done: number
  files_total: number
  /**
   * Files that have stopped for good without arriving — refused, timed out, errored or
   * cancelled. Absent on terminal jobs, where the stored status is the answer instead.
   *
   * Every one of slskd's "Completed, <substate>" strings other than Succeeded counts here.
   * That matters: a substate nothing recognises is a file that will never move and a job that
   * will never leave `queued` — see TRANSFER_FAILURE_REASONS in src/store.py.
   */
  files_failed?: number
  /** Why they stopped, in words, or null. Files in a folder fail together, so it's one reason. */
  failure_reason?: string | null
  /** Whether slskd currently knows about any of this job's files. */
  matched: boolean
  /**
   * How many other peers "try next peer" could still move this job to (v0.9.12) - the
   * runners-up it was picked from that haven't been tried. 0 hides the button.
   */
  alternatives_left?: number
  /** Which attempt this is: 1 for the peer first picked, 2 after one retry, and so on. */
  attempt?: number

  /*
   * For the app's Requests tab (2.0.0-player.12). Optional only because the main page's own
   * fixtures predated them: deadwax sends every one on every row.
   */
  /** The pressing it is for - the cover comes from the Cover Art Archive by it. */
  release_mbid?: string | null
  release_group_mbid?: string | null
  /** The edition set by hand, else MusicBrainz's disambiguation ("2014 vinyl"); null for none. */
  edition?: string | null
  /** When its status last changed - "12 minutes ago" on a finished one. ISO 8601, UTC. */
  updated_at?: string
  /** How it ended, from the status and deadwax's named messages; null while it's still going. */
  outcome?: JobOutcome | null

  /*
   * Who asked for it (2.0.0-player.49, downloads per person) - sent only with logins on; with them
   * off there is one user and every row is theirs.
   */
  /** The asker is waiting for it - always, in a user's own list. */
  mine?: boolean
  /** Somebody else is waiting for it too: a user's cancel only withdraws their request; an admin's is for everyone. */
  shared?: boolean
  /** An admin's rows only: the OTHER people waiting for it, in the order they asked. */
  requested_by?: string[]
  /**
   * What its filing gave those who asked (2.0.0-player.51, personal libraries) - with logins on only:
   * 'added' (in their libraries), 'incomplete' (added, some files failed to file), 'flagged' (every file
   * was already in a folder holding another pressing or an untagged rip: nobody was given it, an admin
   * looks - Add for them then makes it 'added'), 'looked' (a flagged one the admin put away: still not
   * given), null for nothing (still going, failed, nothing filed).
   */
  library?: LibraryGrant | null

  /**
   * (damaged downloads) What deadwax did of itself to this download, said in the server's own sentence: a copy
   * refused as damaged and the next source asked - "The copy from glassbeads was damaged (extra data after the end
   * of 2 of 3 songs). Now coming from sofaking, as good a match: same quality, songs and edition." - or none left
   * (then it is the error too). Any move by hand clears it; null or absent for none.
   */
  notice?: JobNotice | null

  /**
   * (damaged downloads; F4) Who it came from before the source it is on, oldest first (src/routes/download.py
   * earlier_sources) - `damaged` on a copy refused as damaged (why, in words), `refused` on one refused as a
   * replacement (copy_refused's code: same, lossy, padded, upsampled, incomplete, not_flac, damaged, kept).
   */
  earlier_sources?: EarlierSource[]

  /**
   * (F4, read by the app since F4b) On a download fetched to REPLACE a copy already in the library, and on no
   * other: where it stands, in what words, and which answers it takes now (src/replace_copy.py row).
   */
  replaces?: JobReplaces
}

export interface EarlierSource {
  username: string | null
  directory: string
  damaged?: string
  refused?: string
}

/** Where a download that replaces a copy stands (src/replace_copy.py row_state). */
export type ReplaceState =
  | 'coming' | 'checking' | 'replacing' | 'replaced' | 'held' | 'paused' | 'stopped' | 'kept' | 'ended'
  | 'moving' | 'failed' | 'cancelled'

/** What POST /download/jobs/{id}/replacement takes (src/replace_copy.py answers). */
export type ReplaceAnswer = 'replace' | 'another' | 'keep' | 'finish'

/**
 * What the row an answer was pressed on SHOWED of the copy it is about: where the replace stood
 * (`replaces.state`) and whose copy it was (the job's `username`). Sent with every answer (`state`, `peer`): an
 * answer names no copy, so the server takes it only while the download still stands there, at that source -
 * and answers 409 "This download has changed since you looked. Look again, then answer." otherwise.
 */
export interface ReplaceSeen {
  state: ReplaceState
  peer: string
}

/**
 * `replaces` on a /download/jobs row (src/replace_copy.py row). `words` is the replace's own sentence for the
 * state it is in, a listener's, drawn as sent - null where the row's `error` and `notice` speak, as on any
 * download. `detail` is the plan's or an exception's own words: the key is there in an admin's answer only.
 * `evidence` is the held copy's AlbumVerdict.summary() - its own `evidence` sentences are always empty (a copy
 * that raises an issue is refused, never held), so a held copy is said by its counts.
 */
export interface JobReplaces {
  /** the album, relative to the library, as it is listed */
  path: string | null
  state: ReplaceState
  /** `held` only: why it waits */
  why: 'findings' | 'borderline' | 'unjudged' | null
  evidence: AudioCheckAlbum | null
  words: string | null
  detail?: string | null
  answers: ReplaceAnswer[]
  /** runners-up never tried and not left out */
  sources_left: number
}

/** A download's notice (src/poller.py _move_on): the sentence, and the move it tells of. */
export interface JobNotice {
  /** what it tells of: 'damaged', or (F4) 'refused' - a copy refused as a replacement, `said` its first sentence */
  kind?: string
  text: string
  /** (F4) the refused copy's own first sentence, without what happened next */
  said?: string
  /** (F4) the next source is being asked */
  moving?: boolean
  /** the source refused, and the one asked in its place - null when there was none to ask */
  from: string
  to: string | null
  /** 'weaker' | 'different' | 'better' | 'as_good' (src/source_compare.py), with a move */
  verdict?: string
  /** "Next: sofaking · FLAC 16/44.1 · 95%", with a move */
  lead?: string
}

export type LibraryGrant = 'added' | 'incomplete' | 'flagged' | 'looked'

/**
 * How a download ended (src/poller.py job_outcome). null for one still going, and for one that
 * finished without filing for another reason - organizing off (LIBRARY_PATH or SLSKD_DOWNLOAD_PATH
 * not set), a dry run (before 2.1.13), nothing that could be filed, no track filed -
 * which its `error` states (and organizing off leaves it none). With logins on (2.0.0-player.51) a
 * download nothing of could be filed is `not_filed`, which "try the next peer" can start again.
 */
export type JobOutcome = 'filed' | 'already_there' | 'partly_filed' | 'interrupted' | 'failed' | 'not_filed'

export interface JobsResponse {
  jobs: DownloadJob[]
  /**
   * False when the SQLite store could not be opened. Downloads still work - they're just
   * untracked - so this is a banner, not an error state.
   */
  tracking_enabled: boolean
}

export type FormatPreference = 'prefer_lossless' | 'lossless_only' | 'any'

/** Weighted signals from src/matching.py WEIGHTS. null means "no opinion", not zero. */
export interface CandidateSignals {
  title_match: number | null
  track_count: number | null
  duration_match: number | null
  edition: number | null
  format: number | null
  peer: number | null
}


export interface CandidateFile {
  filename: string
  size: number
}

/** POST /download/find_candidates, after _serialize_candidate() trims it. */
export interface Candidate {
  username: string
  directory: string
  directory_name: string
  score: number
  signals: CandidateSignals
  matched_tracks: number
  expected_tracks: number
  audio_file_count: number
  detected_edition_tags: string[]
  /**
   * The peer's folder for each disc, when the candidate is a set they share one folder per disc
   * ("CD 1", "CD 2") joined into one (src/matching.py join_disc_folders). Absent or empty for
   * an ordinary folder.
   */
  disc_folders?: string[]
  formats: string[]
  /**
   * The peer's average upload speed over their whole history, in BYTES/sec.
   *
   * NOT the rate a transfer from them will run at, and it should never be labelled as though
   * it were. Soulseek reports it per user, so it is split between everyone they are serving
   * at once and averaged over conditions that no longer apply — it reads high far more often
   * than it matches. `has_free_slot` and `queue_length` predict the real thing far better.
   *
   * Bytes, not bits — slskd's own web UI renders this field as `formatBytes(uploadSpeed)/s`,
   * and src/matching.py's peer thresholds only make sense as bytes. Do not divide by eight.
   */
  upload_speed: number
  /**
   * What deadwax actually measured from this peer, in BYTES/sec, or absent.
   *
   * The number `upload_speed` only pretends to be: the rate while bytes were genuinely
   * moving on transfers we ran ourselves, with queue time excluded (src/peer_speed.py).
   * Absent for any peer never downloaded from, which is most of them — absence is the
   * ordinary case and must render as nothing rather than as a zero.
   */
  measured_speed?: number
  /** How many transfers that average stands on. One is an anecdote; the UI says which. */
  measured_samples?: number
  /** ISO timestamp of the most recent measurement. */
  measured_at?: string
  queue_length: number
  has_free_slot: boolean
  total_size: number
  bitrates: number[]
  /**
   * What the sharer's client reported, per distinct value across the folder (v0.9.11). Empty
   * means UNKNOWN - lossy files have no bit depth, and many clients report nothing - never low.
   */
  bit_depths: number[]
  /** Hz, e.g. 44100 / 96000. Empty means unknown. */
  sample_rates: number[]
  variable_bitrate: boolean
  /**
   * The release's tracks nothing in the folder was paired with (2.0.0-player.15), the first few in
   * tracklist order - a source card's amber "Missing “Threads”" - and how many in all. A video
   * track is never missing from a folder of audio. Absent from an older server.
   */
  missing_tracks?: MissingTrack[]
  missing_count?: number
  /**
   * (F4) Only on a Find for ANOTHER copy (`replaces`): this peer is left out of the choice - the copy you have
   * came from them, or their copy was refused before - and the server has sorted them last. `words` is why, a
   * listener's sentence ("The copy you have came from here", "Their copy looked lossy, 20 Dec"). The server
   * would still take a Get from them (and its check would refuse the copy); the web doesn't offer one.
   */
  left_out?: LeftOut
  /**
   * How many of the release's tracks are AUDIO (src/matching.py audio_tracks) - what a source
   * card's Tracks counts against, so a CD+DVD shared whole is "14 of 14", not "14 of 34" with
   * nothing missing. Absent from an older server.
   */
  audio_expected?: number
  files: CandidateFile[]
}

/** Why a peer is left out of a Find for another copy (src/replace_copy.py left_out). */
export interface LeftOut {
  reason: 'source' | 'refused'
  /** copy_refused's code for `refused`; null for `source` */
  why: string | null
  words: string
  /** when it was remembered, as the store keeps it (an ISO time, "2026-12-20T10:00:00+00:00") - or null */
  at: string | null
}

export interface MissingTrack {
  position: number | null
  disc: number | null
  title: string
}

/**
 * The release a download is FOR (2.0.0-player.15): what a Find or a Get searches Soulseek for, and
 * what the job files the download as - built in ONE place, lib/releasePayload.ts, for the app's Get
 * (and for the main page's two Find buttons, through the bridge, until it retired in 2.0.0-player.66). Every field is
 * one the server declares (FindCandidatesRequest and EnqueueRelease in src/routes/download.py) -
 * pydantic drops an undeclared field without a word, the trap that file describes six times over.
 */
export interface DownloadRelease {
  /** AS CREDITED on the release - what a sharer typed into their folder name, so what is searched */
  artist: string
  /** who the album is BY, in their CURRENT names - the folder it is filed under, the albumartist tag */
  album_artist: string
  artist_mbids: string[]
  album: string
  /** this pressing's year */
  year: string | null
  /** the album's own year (the group's first release) - what the folder is named after */
  original_year: string | null
  /** null for the album as a whole: no tracklist, and nothing checked as held or downloading */
  release_mbid: string | null
  edition_tags: string[]
  tracks: Track[]
  release_group_mbid: string | null
  /** what names an edition's folder (src/editions.py) - absent from the album-as-a-whole fallback */
  disambiguation?: string | null
  media_format?: string | null
  country?: string | null
  catalog_number?: string | null
}

export interface FindCandidatesRequest extends DownloadRelease {
  format_preference?: FormatPreference
  /** Lets the UI re-run a tweaked query when the generated one finds nothing. */
  query_override?: string | null
  /**
   * (F4) Find ANOTHER copy of an album already held: its folder, relative to the library, as the library
   * lists it. FLAC only then (the server's rule), the held copy no bar, and the answer says who is left out.
   * Needs Look after the library as well as Get albums.
   */
  replaces?: string | null
}

/** Find's `replaces` (src/routes/download.py): the album as the server spells it, and who is left out. */
export interface FindReplaces {
  /** what an /enqueue for this copy must send back as its `replaces`, exactly */
  path: string
  /** whether deadwax knows who the copy you have came from */
  known: boolean
  /** null when known, else the server's sentence saying nobody (or only the refused) is left out */
  words: string | null
  people: (LeftOut & { username: string })[]
}

/**
 * POST /download/store_state (2.0.0-player.15): what the library and the downloads already have of
 * a pressing, with no Soulseek search - the album page's status line before Get. The same four
 * fields find_candidates answers with.
 */
export interface StoreStateResponse {
  held: HeldPressing | null
  downloading: DownloadInFlight | null
  downloading_part: DownloadInFlight | null
  other_pressings: OtherPressing[]
}

export interface FindCandidatesResponse {
  query: string
  /** Every query it searched under - more than one when the artist has renamed. */
  queries?: string[]
  response_count: number
  candidates: Candidate[]
  /**
   * This pressing as the library holds it, looked at on disk (step 2, src/store_index.py
   * held_copy). `complete` means Soulseek wasn't searched at all and `candidates` is empty;
   * otherwise it is a note above the results. Absent or null when none of it is held.
   */
  held?: HeldPressing | null
  /** A download of the WHOLE pressing already in flight - nothing was searched. */
  downloading?: DownloadInFlight | null
  /**
   * A download of only PART of it in flight (a lone disc folder, fewer files than the pressing
   * has audio tracks) - a note above the results; it will never bring the rest.
   */
  downloading_part?: DownloadInFlight | null
  /** The album's OTHER pressings the library holds, one per folder. */
  other_pressings?: OtherPressing[]
  /** (F4) only on a Find sent with `replaces`: see FindReplaces */
  replaces?: FindReplaces
}

export interface HeldPressing {
  /** Relative to the library - the first folder, when a set is stored one folder per disc. */
  path: string
  paths: string[]
  artist: string
  album: string
  edition: string
  /**
   * Distinct tracks of the release held across those folders, read from the files just now - a
   * track held twice (FLAC and MP3) counts once, audio that is no track of it not at all.
   */
  track_count: number
  /** The release's AUDIO tracks (a DVD's aren't counted), 0 when no tracklist was sent. */
  expected_tracks: number
  /** File extensions, lowercase - 'flac'. */
  formats: string[]
  complete: boolean
  /**
   * Held in part: whether a download would be filed INTO one of these folders (filing then files
   * only what that folder lacks), rather than as a separate copy beside them.
   */
  fills_gaps: boolean
  /** Where a download would be filed, relative to the library - null when it couldn't be told. */
  filed_to: string | null
  /** (2.0.0-player.51, logins on only) whether it is in YOUR library - false: the store holds it, and
   *  Add to my library is offered. Absent with logins off: the one library is everyone's. */
  yours?: boolean
}

export interface DownloadInFlight extends Partial<JobQuality> {
  job_id: number
  /** queued | downloading | organizing | complete (downloaded, being filed this moment) | failed (moving
   *  to its next peer by itself, 2.0.0-player.49) */
  status: string
  username: string
  files: number
  /** How many have arrived, when slskd said. */
  done_files?: number
  /**
   * With logins on (2.0.0-player.49): whether you're waiting for it. Somebody else's is yours to join
   * (POST /download/jobs/{id}/join) - and then its copy is said too (formats and the rest, from
   * JobQuality: as the candidate it was picked from showed them; formats alone, from its files' names,
   * for a download picked without them). Absent with logins off: every download is the one user's.
   */
  yours?: boolean
  /** With logins on: somebody else is waiting for it too - so a user's cancel only withdraws theirs. */
  shared?: boolean
  /** With logins on, an admin's answer only: the OTHER people waiting for it, as /jobs says it. */
  requested_by?: string[]
}

/**
 * What a folder's files are, as its candidate showed them - sent with a Get so the download keeps it
 * (2.0.0-player.49), and said to someone offered to join it. Each list the folder's distinct values.
 */
export interface JobQuality {
  formats: string[]
  bitrates: number[]
  bit_depths: number[]
  sample_rates: number[]
  variable_bitrate: boolean
}

export interface OtherPressing {
  path: string
  release_mbid: string | null
  edition: string
  year: string
  track_count: number
  formats: string[]
  /** (2.0.0-player.52, logins on) whether it is in YOUR library - "The store also has another pressing" when
   *  not; absent when "your library" means the store (logins off, the break-glass admin) or deadwax couldn't say */
  yours?: boolean
}

export interface EnqueueRequest {
  username: string
  files: CandidateFile[]
  directory?: string
  /**
   * Persisted denormalized with the job so organizing later needs no MusicBrainz call: the release
   * the candidate was searched for, exactly as lib/releasePayload.ts built it.
   */
  release?: DownloadRelease
  /** The rest of the list as shown, in order - where "try next peer" goes (v0.9.12). */
  alternatives?: EnqueueAlternative[]
  /** The picked folder's quality (2.0.0-player.49), for someone offered to join the download. */
  quality?: JobQuality
  /**
   * The rest of what the picked card showed (damaged downloads, 27 Nov) - its score and the signals it was made
   * of, a free slot or its queue - so the server can say how the next source differs (src/source_compare.py).
   */
  score?: number
  signals?: CandidateSignals
  has_free_slot?: boolean
  queue_length?: number
  /**
   * (F4) This copy is fetched to REPLACE the album in this folder: Find's own `replaces.path`, exactly as it
   * answered it (spelled any other way the server refuses, 400). Needs Look after the library too.
   */
  replaces?: string | null
}

/** POST /download/jobs/{id}/replacement: the answer is recorded, and the poller acts on it at its next pass. */
export interface ReplacementResponse {
  status: 'ok'
  answer: ReplaceAnswer
}

/** A runner-up from the candidates list, kept with the job for "try next peer" (v0.9.12). */
export interface EnqueueAlternative {
  username: string
  directory: string
  files: CandidateFile[]
  score?: number
  /** Its quality, which the download takes on if it moves there (2.0.0-player.49). */
  quality?: JobQuality
  /** The rest of its card, as EnqueueRequest's (damaged downloads). */
  signals?: CandidateSignals
  has_free_slot?: boolean
  queue_length?: number
}

export interface RetryResponse {
  moved: boolean
  username: string | null
  directory: string | null
  left: number
  problem: string | null
}

/** Asking the same peer again (v1.0.7). */
export interface RetrySameResponse {
  retried: boolean
  username: string | null
  /** How many files were asked for - those that hadn't arrived. */
  files: number
  problem: string | null
}

export interface EnqueueResponse {
  status: string
  queued: number
  job_id: number
  /**
   * The whole pressing was already on its way for somebody else, and this request joined that
   * download instead of starting another (2.0.0-player.49) - `queued` is 0 then.
   */
  joined?: boolean
}

/** POST /download/jobs/{id}/join (2.0.0-player.49). `joined` false: you were already waiting for it. */
export interface JoinJobResponse {
  status: string
  job_id: number
  joined: boolean
}

export interface CancelJobResponse {
  status: string
  cancelled: number
  /** Your request was withdrawn and the download carries on for the others (2.0.0-player.49). */
  left?: boolean
}

export interface ClearJobsResponse {
  status: string
  removed: number
}

/* ===== monitor_slskd ===== */

export interface PingResponse {
  status: string
  code: number
}

/* ===== search_musicbrainz ===== */

/**
 * MusicBrainz shapes are passed through untouched, so these cover the fields the interface
 * actually reads rather than the full schema. The index signature is the escape hatch for
 * everything else - keep new reads typed by adding them here instead of casting.
 */
export interface ArtistCredit {
  name?: string
  /**
   * What MusicBrainz puts BETWEEN this name and the next — " & ", " feat. ", " / ".
   * It is part of how the credit reads; see creditName() in lib/release.ts.
   */
  joinphrase?: string
  artist?: { id?: string; name?: string }
}

export interface Medium {
  'track-count'?: number
  format?: string
  /** Which disc of the release; the order they're listed in when absent. */
  position?: number
  /** The disc's own title — '' when MusicBrainz has none, which is most discs. */
  title?: string
  /** Only in a release fetched with its tracklist. */
  tracks?: unknown[]
}

export interface ReleaseEvent {
  date?: string
  area?: { 'iso-3166-1-codes'?: string[] }
}

export interface LabelInfo {
  'catalog-number'?: string
  label?: { name?: string }
}

export interface Release {
  id: string
  title?: string
  date?: string
  country?: string
  status?: string
  packaging?: string
  disambiguation?: string
  'artist-credit'?: ArtistCredit[]
  media?: Medium[]
  'label-info'?: LabelInfo[]
  'release-events'?: ReleaseEvent[]
  'text-representation'?: { language?: string; script?: string }
  [key: string]: unknown
}

export interface ReleaseGroup {
  id: string
  title?: string
  'first-release-date'?: string
  'primary-type'?: string
  'secondary-types'?: string[]
  'artist-credit'?: ArtistCredit[]
  [key: string]: unknown
}

/**
 * GET /search_musicbrainz/fully_search.
 *
 * Both keys are absent when the query genuinely matched nothing - the endpoint returns `{}`.
 * That is NOT the same as MusicBrainz being unreachable, which is a 503 and arrives as a
 * MusicBrainzUnavailable error. Conflating the two is what made outages look like bad
 * searches; keep them apart.
 */
export interface FullySearchResponse {
  'release-groups'?: ReleaseGroup[]
  'best-match-releases'?: Release[]
  /** how many groups match in all, as MusicBrainz counts them (2.0.0-player.50) - what tells a page
   *  whether there are more to ask for; absent from an older server, or when MusicBrainz didn't say */
  count?: number
}

/** The song on one release, as MusicBrainz's recording search carries it (2.0.0-player.53). */
export interface RecordingTrack {
  id?: string
  /** where it sits on its medium, as printed: "6", "B5" */
  number?: string
  title?: string
  length?: number | null
}

/** One release a recording is on, as the recording search carries it (2.0.0-player.53): its group (title,
 *  types), status, date and country, and the medium the song is on with its track. */
export interface RecordingRelease {
  id: string
  title?: string
  status?: string | null
  date?: string
  country?: string | null
  'artist-credit'?: ArtistCredit[]
  'release-group'?: { id?: string; title?: string; 'primary-type'?: string | null; 'secondary-types'?: string[] } | null
  media?: { position?: number; format?: string; 'track-offset'?: number; 'track-count'?: number; track?: RecordingTrack[] }[]
}

/** A recording - one performance of a song - from MusicBrainz's recording search (2.0.0-player.53). */
export interface Recording {
  id: string
  title?: string
  length?: number | null
  /** "live, 2008-04-07: Heineken Music Hall, Amsterdam, Netherlands" for most live tapes */
  disambiguation?: string
  'artist-credit'?: ArtistCredit[]
  releases?: RecordingRelease[]
}

/**
 * GET /search_musicbrainz/songs (2.0.0-player.53): the recordings matching a query, each with every
 * release it is on. An empty list is a search that matched nothing; MusicBrainz away is a 503, arriving as
 * a MusicBrainzUnavailable error - kept apart, as FullySearchResponse's note says.
 */
export interface SongSearchResponse {
  recordings?: Recording[]
  /** how many recordings match in all, as MusicBrainz counts them - absent when it didn't say */
  count?: number
}

export interface ReleasesResponse {
  id: string
  releases: Release[]
  /** MusicBrainz failed part way (or before the first page): the list is short, not the album's
   *  whole set of pressings. Passed on since 2.0.0-player.13; absent from an older server. */
  problem?: string | null
}

/** GET /search_musicbrainz/release_group: every pressing, each WITH its tracklist. */
export interface ReleaseGroupResponse {
  id: string
  releases: Release[]
  problem: string | null
}

/** GET /search_musicbrainz/discography: every release group credited to an artist - a BROWSE,
 *  complete unless `truncated` says otherwise; `problem` set means MusicBrainz failed part way. */
export interface DiscographyResponse {
  'release-group-count'?: number
  'release-groups'?: ReleaseGroup[]
  truncated?: boolean
  'total-available'?: number
  problem?: string | null
}


/** One folder of the store index (2.0.0-player.17's id bridge), as GET /store/album answers it. */
export interface StoreRow {
  /** store_album.id: stays put through a re-file or a merge */
  id: number
  /** relative to LIBRARY_PATH */
  path: string
  release_mbid: string | null
  artist: string
  album: string
  edition: string
  year: string
  formats: string[]
  track_count: number
}

/**
 * What the main page's details pane said of a folder that its store row doesn't hold (2.0.0-player.44) -
 * an album page's Properties. On the bridge's `present` rows only, read without touching the disk, and
 * left out altogether when the store couldn't say.
 */
export interface StoreFacts {
  /** bytes, the folder's tracks as the saved scan read them; null while the scan holds no copy of it */
  size?: number | null
  /** the year of the folder's `originaldate` tag - '' for none, which is most libraries */
  original_year?: string
  /** when deadwax first saw the folder (ISO) - null for one it has no record of */
  first_seen?: string | null
  /** deadwax filed it (a download), rather than finding it there */
  imported?: boolean
}

/** GET /store/album?release_mbid=|navidrome_id= (2.0.0-player.17): one album across its ids. */
export interface StoreAlbumResponse {
  release_mbid: string | null
  release_group_mbid: string | null
  /** Navidrome's album for the release; null when Navidrome doesn't have it or can't be asked */
  navidrome_id: string | null
  /** the store's live folders of the release - each with what the scan and its review row say of it */
  present: (StoreRow & StoreFacts)[]
  other_pressings: (StoreRow & { navidrome_id: string | null; yours?: boolean })[]
  /** (2.0.0-player.52, logins on) whether the album is in YOUR library (your ledger holds one of its folders) -
   *  absent when "your library" means the store (logins off, the break-glass admin) or deadwax couldn't say */
  yours?: boolean
}

/** GET /library/owned: every album, reduced to what says which album and edition it is. */
export interface OwnedResponse {
  albums: import('../lib/owned').OwnedAlbum[]
  problem: string | null
}

/* ===== library ===== */

export interface LibraryTrack {
  filename: string
  /** Falls back to the filename stem when untagged — see `has_title_tag` before trusting it. */
  title: string
  /**
   * Whether `title` came from a tag or from the filename. Recorded by the scan because the
   * fallback is invisible afterwards: a stem like "01 - Shine On" is very close to what a real
   * title looks like.
   */
  has_title_tag: boolean
  /** null when the file carries no readable track number. Sorts last rather than as 0. */
  position: number | null
  /**
   * From the discnumber tag. null for the ordinary untagged file, which orders as disc 1.
   * Track numbers restart on every disc, so this is what keeps a two-disc set in order.
   */
  disc: number | null
  /** seconds */
  length: number
  size: number
  format: string
  artist: string
  album: string
  albumartist: string
  date: string
  originaldate: string
  release_mbid: string
}

export interface LibraryAlbum {
  /**
   * Stable identity. The MusicBrainz release id when the files carry one, otherwise
   * `path:<relative dir>`. Two folders sharing an MBID are the same edition however they're
   * named; a folder without one can only ever be itself.
   */
  key: string
  artist: string
  album: string
  year: string
  /** From the `originaldate` tag. '' for anything not carrying one, which is most libraries. */
  original_year: string
  /** Human label ("Deluxe edition"). '' for a single-edition album, 'Standard' when it has siblings. */
  edition: string
  release_mbid: string
  /**
   * The album's release GROUP, from its files' tags ('' for none) - sent by every scan, read by the app since
   * F4b: Find another copy asks MusicBrainz for the group to build the release a search is for, so an album
   * with a release id and no group id is asked to have a release applied first (applying one writes both).
   */
  release_group_mbid?: string
  /**
   * Where cover art lives on disk, if anywhere: 'file' (an image beside the tracks),
   * 'embedded' (inside the audio), or '' (neither — fall back to the Cover Art Archive when
   * there's a release_mbid). Detected during the scan so the UI doesn't fire requests that
   * are certain to 404.
   */
  art: 'file' | 'embedded' | ''
  /** Relative to LIBRARY_PATH. Also the key the art endpoint takes. */
  path: string
  /**
   * When the cover last changed, as a unix timestamp — the ART file's mtime, not the album's.
   *
   * Used to version the art URL. The endpoint caches for five minutes, so without this a
   * replaced cover keeps serving the old bytes from the browser cache exactly when you're
   * looking at it. See albumArtUrl in ../lib/format.ts.
   */
  art_mtime: number
  track_count: number
  /** Distinct disc numbers the files are TAGGED with — 0 when untagged, not a guessed 1. */
  disc_count: number
  /** Which discs, by number (v0.9.13). Empty when untagged. */
  discs?: number[]
  /**
   * Each disc's own title where its files carry one (DISCSUBTITLE, v1.1.0), keyed by the disc
   * number AS A STRING - JSON keys always are. Untitled discs are left out; see discTitle().
   */
  disc_titles?: Record<string, string>
  /**
   * This folder holds only some discs of a release whose other discs are in another folder
   * (v0.9.13) - its `edition` then reads "Disc 2", and applying the release merges them.
   */
  split_discs?: boolean
  /** "Disc 2" / "Discs 1, 2, 3" for such a folder, null otherwise. Display only - `edition` is left alone. */
  disc_label?: string | null
  /**
   * Tracks with a `.lrc` beside them. Lyrics embedded in the files by another tool aren't
   * counted — the scan reads the folder listing for this, not the tags.
   */
  lyrics_count: number
  /**
   * Images beside the tracks that players take for the DISC's picture - `disc*` and `cd*`.
   * Navidrome shows one for any song with a disc number, in place of the album's cover.
   */
  disc_art: string[]
  total_size: number
  /** seconds */
  duration: number
  formats: string[]
  tracks: LibraryTrack[]
  modified_at: number
  /** The folder's files disagree about the album name — usually a real tagging problem. */
  mixed_tags: boolean
  /** How many files carry no title tag. Non-zero raises the `untitled_tracks` issue. */
  untitled_tracks: number
  /**
   * How many versions of this (artist, album) are on disk. 1 is the ordinary case. A release
   * split over several folders counts once (v0.9.13).
   */
  edition_count: number

  /* ----- the metadata queue. Attached by src/metadata_health.py::attach_issues ----- */

  /**
   * Every issue code found, worst first. Describe them with `LibraryResponse.issue_types`
   * rather than mapping codes to words here — the server ships the labels precisely so there
   * isn't a second copy of this vocabulary to drift out of step.
   *
   * Note this is everything DETECTED, including issues that have been ignored. Use
   * `needs_attention` to decide whether the album is in the queue.
   */
  issues: string[]
  /** Issues you've said you're happy with. Still reported above, just no longer counted. */
  ignored_issues: string[]
  /** True when `issues` holds something not in `ignored_issues`. This is queue membership. */
  needs_attention: boolean
  /** Severity of the worst OUTSTANDING issue: 3 unidentified, 2 wrong, 1 cosmetic, 0 none. */
  severity: number
  /** ISO timestamp of when the album was first recorded, or null when nothing remembers it. */
  first_seen: string | null
  /** deadwax filed this album rather than finding it. What the new-import prompt counts. */
  imported: boolean
  /** You've looked at it since. Doesn't clear its issues — see /queue/reviewed. */
  reviewed: boolean
  /**
   * (3.0.8, read by the app since 3.0.10) What the audio check ("fake" FLACs, src/audio_check.py) knows of
   * this folder's FLAC songs - null for an album with none, absent from a server before it.
   */
  audio_check?: AudioCheckAlbum | null
}

/**
 * An album's FLAC songs as the audio check counts them (src/audio_check.py AlbumVerdict.summary()): on each
 * album of the scan, and the `album` of the run's answer. `unchecked` is what Library care's run looks for -
 * songs with nothing kept yet, a song that failed last time among them. `flagged`: at least half of the
 * `judged` songs are lossy, padded or upsampled (`suspect`); `issues` are the queue's codes that raises, and
 * `evidence` each one's sentence about THIS album, in the server's words. `borderline` never flags.
 */
export interface AudioCheckAlbum {
  flacs: number
  checked: number
  unchecked: number
  judged: number
  /** kept as unreadable: a bit depth deadwax can't read - not tried again */
  unreadable: number
  lossy: number
  padded: number
  upsampled: number
  /** judged songs with any of the three */
  suspect: number
  /** judged songs that cut off where the best lossy files do, with none of the three */
  borderline: number
  flagged: boolean
  issues: string[]
  evidence: Record<string, string>
}

/**
 * One song of the audio check's answer for an album (src/audio_check_kept.py song_answer). `state`: `checked`
 * (judged - `verdict` says what), `unreadable` (kept: a depth deadwax can't read), `failed` (nothing kept,
 * tried again by the next run - `why` says why) or, asked only for what is kept, `unchecked`. `words` is its
 * verdict in a sentence, the server's.
 */
export interface AudioCheckSong {
  file: string
  state: 'checked' | 'unreadable' | 'failed' | 'unchecked'
  /** this call measured it */
  fresh: boolean
  verdict: 'lossy' | 'borderline' | 'padded' | 'upsampled' | 'nothing' | 'unreadable' | null
  findings: string[]
  borderline: boolean
  /** where its sound stops, when it stops at a cliff */
  khz: number | null
  fall_db: number | null
  over_db: number | null
  rate: number | null
  bits: number | null
  bits_used: number | null
  words: string
  why: string | null
}

/** POST /library/audio_check's answer: one album folder's FLAC songs checked, and the album's summary. */
export interface AudioCheckAnswer {
  album_path: string
  shape: number
  /** how many songs this call read */
  measured: number
  songs: AudioCheckSong[]
  album: AudioCheckAlbum
}

/**
 * The scan's own account of the audio check (3.0.8): whether this server can check at all (`missing` names
 * the libraries it lacks, in words), and the library's counts. `unchecked_albums` MAY NEVER REACH 0 - a
 * damaged file keeps nothing - so nothing loops on it (notes/audio-check.md).
 */
export interface AudioCheckScan {
  available: boolean
  missing: string | null
  shape: number
  flac_albums: number
  unchecked_albums: number
  unchecked_songs: number
  flagged_albums: number
  borderline_albums: number
  unreadable_songs: number
}

/** One kind of metadata problem, as src/metadata_health.py::ISSUE_TYPES describes it. */
export interface MetadataIssueType {
  /** Short chip text, e.g. "no release id". */
  label: string
  /** A sentence saying what it means and what fixes it. */
  hint: string
  /** 3 = the album isn't identified at all, 2 = wrong or incomplete, 1 = cosmetic. */
  severity: number
}

/** What the queue holds right now, counted server-side over the whole library. */
export interface MetadataQueueSummary {
  /** Albums with at least one outstanding issue. */
  total: number
  /** Outstanding count per issue code. Ignored issues are excluded. */
  by_issue: Record<string, number>
  /** Albums deadwax filed that haven't been looked at yet. */
  new_imports: number
  ignored_albums: number
}

export interface LibraryArtist {
  artist: string
  album_count: number
  track_count: number
  total_size: number
}

export interface LibraryResponse {
  albums: LibraryAlbum[]
  artists: LibraryArtist[]
  library_path: string
  /** Set when the library can't be read at all (unset or missing LIBRARY_PATH). Not an error. */
  problem: string | null
  /**
   * Unix seconds when the disk was last actually read. On a snapshot that is the scan it was
   * saved from, which is what lets the interface say how old it is; null if nobody knows.
   */
  scanned_at: number | null
  /**
   * True when this came from the saved scan without touching the disk (`?snapshot=true`).
   * A claim about the last time anyone looked, and presented as one — see useLibrary.
   */
  stale: boolean
  album_count: number
  artist_count: number
  scan_seconds: number
  /** How many folders came from cache rather than being re-read. */
  cached: number
  /** The answer's ETag, which is a hash of its body - see loadScan() in api/library.ts. */
  etag: string | null
  /** The metadata queue, derived from this scan rather than stored. */
  queue: MetadataQueueSummary
  /** Every issue code the server can raise, keyed by code. The labels the UI renders. */
  issue_types: Record<string, MetadataIssueType>
  /**
   * False when the SQLite store couldn't be opened. The queue still works — it just stops
   * remembering what you ignored, the same way downloads still work untracked.
   */
  review_tracking_enabled: boolean
  /**
   * Whether the albums could be checked against what Navidrome lists - "Not in Navidrome"
   * (2.0.0-player.46, src/navidrome_listing.py). Absent from a server before it.
   */
  navidrome_check?: NavidromeCheck
  /** (3.0.8) Whether this server can check FLAC files, and the library's counts. Absent from a server before it. */
  audio_check?: AudioCheckScan
}

/**
 * How the albums' check against Navidrome stands (2.0.0-player.46). `listed`: checked, so an album
 * Navidrome doesn't list carries `not_in_navidrome`; `scanning`: Navidrome was scanning as it was
 * asked, so only albums already found missing are marked; `checking`: Navidrome hasn't answered yet;
 * `unset`: Navidrome isn't set up; `failed`: it couldn't be asked (`problem` says why). Nothing is
 * raised but under `listed` and `scanning`.
 */
export interface NavidromeCheck {
  state: 'listed' | 'scanning' | 'checking' | 'unset' | 'failed'
  problem: string | null
}

/**
 * One file as it is on disk right now. GET /library/tracks, src/library.py::read_track_details.
 *
 * Read live rather than taken from the scan, so this is what the track viewer trusts: the scan
 * is cached on the folder's mtime, which a retag by any other tool leaves exactly where it was.
 */
export interface TrackDetails {
  filename: string
  format: string
  size: number
  /** seconds */
  length: number
  /** bits per second. For lossless this is size over length, which is what every player shows. */
  bitrate: number | null
  sample_rate: number | null
  /** null for lossy formats, which have no fixed bit depth — never a made-up 16. */
  bits_per_sample: number | null
  channels: number | null
  codec: string
  position: number | null
  disc: number | null
  /** Named tags through mutagen's easy interface, so a key means the same thing in any container. */
  tags: Record<string, string>
  /** Every tag in the file under its container's own name. Pictures and blobs are left out. */
  raw: [string, string][]
  /**
   * Pictures embedded in the file, without their bytes - /library/tracks/picture serves those.
   * A player shows a song's OWN picture over its album's cover, which is how a song comes to
   * show a sleeve that doesn't match its album.
   */
  pictures: EmbeddedPicture[]
}

export interface EmbeddedPicture {
  index: number
  /** ID3's picture type (3 is the front cover, 6 the disc); null for MP4, which has none */
  type: number | null
  label: string
  mime: string
  /** bytes */
  size: number
  description: string
}

export interface TrackDetailsResponse {
  album: string
  files: TrackDetails[]
}

/**
 * What happened to each track when lyrics were fetched for an album.
 *
 * `missing` and `instrumental` are facts about the track that asking again won't change;
 * `failed` means LRCLIB didn't answer and is worth trying again; `untagged` needs the file's
 * title and artist fixing first; `kept` already had a `.lrc`.
 */
export type LyricsOutcome =
  | 'written' | 'replaced' | 'kept' | 'instrumental' | 'missing' | 'failed' | 'untagged'
  // a re-time's own: rewritten to the lead, already at it, left alone as not LRCLIB's
  // timings any more, no timings to move, and no .lrc to re-time at all
  | 'retimed' | 'unchanged' | 'custom' | 'plain' | 'absent'

/** POST /library/lyrics/fetch */
export interface LyricsSummary {
  album_path: string
  tracks: { filename: string; outcome: LyricsOutcome; synced?: boolean; detail?: string }[]
  written: number
  replaced: number
  kept: number
  instrumental: number
  missing: number
  failed: number
  untagged: number
  retimed: number
  unchanged: number
  custom: number
  plain: number
  absent: number
  /** how many of the written or replaced ones carry timings */
  synced: number
}

/** One line of lyrics. `time` is seconds from the start, or null for an unsynced line. */
export interface LyricLine {
  time: number | null
  text: string
}

/** GET /library/lyrics — one track's lyrics, from the `.lrc` beside it or its own tags. */
export interface TrackLyrics {
  filename: string
  /** 'file' is a .lrc beside the track, 'embedded' is in its tags, null is neither */
  source: 'file' | 'embedded' | null
  lyrics_file: string | null
  synced: boolean
  lines: LyricLine[]
}

/**
 * (2.1.6) GET /navidrome/lyrics/{song_id} (2.1.5, src/lyrics.py song_lyrics()) - a song's lyrics by its Navidrome
 * id, read through Navidrome as the asker: Now Playing's. `synced` lines carry their time, sorted, a timed empty
 * line a break between verses; plain lines carry none. No lyrics is `{ synced: false, lines: [] }`.
 */
export interface SongLyrics {
  synced: boolean
  lines: LyricLine[]
}

/**
 * GET /deadwax/library/queue/summary (2.0.0-player.25): how many albums need a look - the app's count
 * beside "Needs a look". Read off the SAVED scan, never the disk: `total` is the albums
 * lib/metadataQueue.ts queueAlbums(albums, null) lists over that scan (an outstanding issue, or a new
 * import), plus any import filed since the scan (`unscanned_imports`). With no saved scan `known` is
 * false and `total` is the new imports alone.
 */
export interface QueueSummaryResponse {
  known: boolean
  needs_attention: number
  new_imports: number
  total: number
  unscanned_imports: number
  tracking_enabled: boolean
}

/* ===== library: retagging ===== */

/**
 * The release to apply to an album already on disk.
 *
 * Same shape the download path stores with a job, deliberately: an album corrected by hand
 * should end up carrying exactly the tags one downloaded fresh would have.
 */
export interface RetagRelease {
  artist: string
  /** Every artist id in the release's credit, in the order credited. */
  artist_mbids?: string[]
  album: string
  /** This pressing's year. Written to the `date` tag. */
  year?: string | null
  /**
   * The ALBUM's year — MusicBrainz's release-group `first-release-date`. This is what names
   * the folder, so a 2011 remaster of a 1975 record still files under 1975. Written to
   * `originaldate`.
   */
  original_year?: string | null
  release_mbid?: string | null
  release_group_mbid?: string | null
  disambiguation?: string | null
  media_format?: string | null
  country?: string | null
  catalog_number?: string | null
  /** Overrides every derived edition name. This is what "pick which edition this is" writes. */
  edition_label?: string | null
  edition_tags?: string[]
  tracks?: Track[]
}

export interface RetagFileChange {
  filename: string
  /** False when the tracklist didn't reach this file; it keeps its own title and number. */
  matched: boolean
  track_title: string
  track_position: number | null
  /** The disc and per-disc number this file would be tagged with. null on a single-disc release. */
  track_disc: number | null
  track_disc_position: number | null
  /** Only the tags that would actually change, keyed by tag name. */
  changes: Record<string, { from: string; to: string }>
}

/**
 * What applying a release would do. Produced by /retag/preview, which writes nothing.
 *
 * The apply endpoint recomputes this rather than accepting it back, so this is a faithful
 * report rather than an instruction — you cannot edit it into doing something else.
 */
/** What a retag would do about cover art. Decided without a network call — see plan_art. */
export interface RetagArtPlan {
  /** '' = nothing, 'download' = fetch and save, 'replace' = overwrite the existing file. */
  action: '' | 'download' | 'replace'
  /** Why nothing will happen, when that needs saying. */
  reason: string
  /** The cover file already in the folder, if any. */
  existing: string | null
  /**
   * (cover removal, 27 Nov) The cover file Apply deletes once the new one is saved: the existing one's name on a
   * replace (a same-named one is written over instead, decided as it's written). Null when nothing is deleted - a
   * download, no cover asked for, a merge into a folder with a cover, a cover only inside the files, and a replace that
   * keeps the image there (one that isn't cover-named, or a link). Absent from a server from before it removed anything.
   */
  removes?: string | null
  /** Why a replace keeps the cover file there, when it's refused rather than just not cover-named: 'link'. */
  removes_refused?: string | null
  /** The other cover-named files in the folder, which Apply leaves where they are. */
  also_covers?: string[]
  /**
   * Those of them that will still be shown before this pressing's cover - null when that can't be known before it's
   * fetched (a cover at full size: its file's name follows its type).
   */
  still_shown_first?: string[] | null
  /**
   * The size a fetch would ask the Archive for: '250' | '500' | '1200' | 'full'. Laid on by the
   * preview route from COVER_ART_SIZE, so the editor can say which it will be.
   */
  size?: string
}

export interface RetagPlan {
  album_path: string
  /** null when the album couldn't be read at all; `problems` says why. */
  source: string | null
  target: string | null
  target_path: string | null
  moves: boolean
  /**
   * The move goes INTO an existing folder of the same release rather than renaming this one -
   * a set stored one folder per disc (v0.9.13). Only when it's provably the same release and
   * different discs; see _plan_merge in src/retag.py.
   */
  merge?: boolean
  merge_detail?: { into: string; discs_here: number[]; discs_there: number[]; kept_back: string[] } | null
  edition_label: string
  files: RetagFileChange[]
  changed_file_count: number
  file_count: number
  matched_tracks: number
  expected_tracks: number
  art: RetagArtPlan
  /** Non-fatal warnings worth showing before applying — mismatched track counts and so on. */
  problems: string[]
  /** Nothing to change. The album already carries this release. */
  empty: boolean
  /**
   * Seconds the apply may pause between writing the tags and renaming the folder, so Navidrome
   * keeps the album's plays and favourites (v1.0.1). 0 when the apply doesn't change both, or
   * RETAG_RENAME_WAIT is 0. With `rename_by` 'navidrome' it is the most the wait can take (the
   * cap, 90), not a countdown. Laid on by the preview route.
   */
  rename_wait?: number
  /**
   * How the pause ends (v1.0.3): 'navidrome' - deadwax asks Navidrome until it has scanned the new
   * tags, usually a few seconds; 'timer' - a fixed RETAG_RENAME_WAIT, when Navidrome isn't set up;
   * null when there is no pause.
   */
  rename_by?: RenameBy | null
}

export type RenameBy = 'navidrome' | 'timer'

export interface RetagResults {
  mode: string
  dry_run: boolean
  tagged: number
  failed: number
  moved_to: string | null
  /** The folder's files joined an existing folder of the same release (v0.9.13). */
  merged?: boolean
  /** The cover filename written, or null. */
  art_written: string | null
  problems: string[]
  /** Seconds it paused before renaming (v1.0.1) - or, waiting on Navidrome, the cap. */
  rename_wait?: number
  /**
   * How it paused in the end (v1.0.3): 'timer' also when Navidrome was set up but couldn't be
   * asked, and it fell back to the fixed wait. null when it didn't pause.
   */
  rename_by?: RenameBy | null
  /**
   * Navidrome finished no scan within the cap, or couldn't be reached, so the folder was left
   * where it is and `problems` says so (v1.0.3). deadwax remembers the hold: the next apply of
   * this album asks Navidrome first and renames only once it has scanned (a restart forgets it).
   */
  rename_held?: boolean
}

export interface RetagResponse {
  plan: RetagPlan
  results: RetagResults
}

/**
 * The cover alone's answer (POST /library/art/fetch): the file written, and the cover file there before it
 * (`replaced`, null with none). (cover removal, 27 Nov) Since a replace deletes the cover it replaces: the file it
 * removed (`removed` - null when it wrote over that very file, or removed nothing), and what it has to say about the
 * old cover (`problems`: one left where it was, one still shown first). Both absent from a server from before.
 */
export interface CoverSavedAnswer {
  written: string | null
  replaced?: string | null
  removed?: string | null
  problems?: string[]
}

/* ===== library: editing tags by hand ===== */

/**
 * One file's edits, for /library/tags/preview and /apply. src/track_tags.py.
 *
 * A tag left out is not touched; a value of '' (or null) removes it. `filename` is a bare name
 * in the album's own folder - the server refuses anything it can't find in a listing of it.
 */
export interface TrackTagEdit {
  filename: string
  tags: Record<string, string | null>
}

export interface TagEditFile {
  filename: string
  /** Only the tags that would really change. `to` of '' means the tag is removed. */
  changes: Record<string, { from: string; to: string }>
}

/** What an edit would do. Written by the same planner the apply recomputes, never sent back. */
export interface TagEditPlan {
  album_path: string
  /** null when the album couldn't be read at all; `problems` says why. */
  source: string | null
  files: TagEditFile[]
  file_count: number
  changed_file_count: number
  /** Anything wrong with the request. Non-empty means apply refuses the whole batch. */
  problems: string[]
  /** Nothing would change. */
  empty: boolean
}

export interface TagEditResults {
  mode: string
  dry_run: boolean
  written: number
  failed: number
  /** Includes any tag a file's format couldn't hold - named, rather than dropped in silence. */
  problems: string[]
}

export interface TagEditResponse {
  plan: TagEditPlan
  results: TagEditResults
}

/** What deleting an album would remove. Read live, not from the scan. */
export interface DeletionSummary {
  audio_files: number
  total_bytes: number
  /** Named individually — these are the files that might not exist anywhere else. Capped. */
  other_files: string[]
  other_file_count: number
  /** (2.0.0-player.51, logins on only) who ELSE holds it in their library, in the order they got it -
   *  absent when deadwax couldn't read it (`holders_unknown`) */
  holders?: string[]
  /** (logins on) whether the admin asking holds it - their own entry is put away as they delete it */
  yours?: boolean
  /** (logins on) deadwax couldn't read who holds it: the dialog says so, never "nobody" */
  holders_unknown?: boolean
}

/** One album in a person's library, as GET /deadwax/me/library lists it (2.0.0-player.51). */
export interface LibraryEntry {
  /** the store index's id for it (store_album.id) */
  album_id: number
  artist: string
  album: string
  release_mbid: string | null
  release_group_mbid: string | null
  /** Navidrome's album it was starred on - null until it has been */
  navidrome_id: string | null
  added_at: string | null
  /** grabbed | added | seeded | starred (in Amperfy or another Subsonic app) */
  how: string | null
}

/**
 * GET /deadwax/me/library (2.0.0-player.51, personal libraries): your library - your starred albums in
 * Navidrome - and how far deadwax has got starring it. `on` false with logins off (and nothing else);
 * `library` false for the break-glass admin, who has no Navidrome account; `kept` false when deadwax
 * can't read its database.
 */
export interface MyLibrary {
  on: boolean
  library?: boolean
  kept?: boolean
  count?: number
  starred?: number
  waiting?: number
  incomplete?: number
  /** whether deadwax can star for you: 'dead' - Navidrome no longer takes the login you signed in with */
  login?: 'ok' | 'dead' | 'none'
  login_problem?: string | null
  waiting_albums?: (LibraryEntry & { problem: string | null; words: string | null })[]
  /** the "new in your library" marker: added since, not yet opened */
  new?: LibraryEntry[]
  /** deleted by the admin - "removed by the admin, request it again" - until you put them away */
  removed?: (LibraryEntry & { removed_at: string | null })[]
}

/** POST /deadwax/me/library/add */
export interface AddedToLibrary {
  added: boolean
  /** it was in your library already */
  already: boolean
  /** false: the store holds only part of it, added marked incomplete */
  complete: boolean
  /** (2.0.0-player.52) starred for you in Navidrome at once - false: it waits for deadwax to star it */
  starred?: boolean
}

/** POST /deadwax/me/library/remove (2.0.0-player.52): unstarred for you, out of your library - nothing deleted. */
export interface RemovedFromLibrary {
  removed: boolean
  /** how many of your library's entries went (0 for an album starred elsewhere that deadwax never kept) */
  entries: number
  /** what the page says: it's still in the store, nothing deleted */
  words: string
}

/** GET /deadwax/library/held (2.0.0-player.51, admin): what nobody holds, and the flagged downloads. */
export interface HeldByNobody {
  count: number
  albums: { id: number; path: string; artist: string; album: string; edition: string; year: string;
    release_mbid: string | null; formats: string[]; track_count: number }[]
  flags: { id: number; album_id: number | null; artist: string | null; album: string | null; path: string | null;
    release_mbid: string | null; users: string[]; created_at: string }[]
}

export interface DeleteResult extends DeletionSummary {
  deleted: boolean
  problem: string | null
}

/* ------------------------------------------------------------------ artists */

/**
 * An artist has no row of its own in the scan — the library is read album by album — so all of
 * this is derived: which albums are theirs, the folder those share, and what is already in it.
 */
export interface ArtistAlbumRow {
  key?: string
  album: string
  year?: string
  path: string
  edition?: string
  track_count?: number
  total_size?: number
  release_mbid?: string | null
}

export interface ArtistSummary {
  artist: string
  /** The folder their albums share, or null when they don't share one. */
  path: string | null
  folder_problem: string | null
  album_count: number
  track_count: number
  total_size: number
  first_year: string
  last_year: string
  albums: ArtistAlbumRow[]
  /** kind -> the filename already on disk, e.g. { thumb: 'artist.jpg' }. */
  art: Record<string, string>
}

export interface ArtistMember {
  name: string
  mbid?: string | null
  began?: string | null
  ended?: string | null
  current: boolean
  roles: string[]
}

/** Who an artist is, as artists.artist_facts shapes MusicBrainz's answer - the main page's artist page
 *  (in its images preview, until it retired) and, since 2.0.0-player.45 in full, GET /search_musicbrainz/artist: the
 *  app's artist page and Info's artist card (2.0.0-player.17 sent it less its links and members). */
export interface ArtistFacts {
  mbid?: string | null
  name: string
  sort_name: string
  type: string
  disambiguation: string
  country: string
  area: string
  begin_area: string
  began: string
  ended_on: string
  ended: boolean
  genres: string[]
  aliases: string[]
  links: { label: string; url: string }[]
  members: ArtistMember[]
}

export interface ArtistImageCandidate {
  kind: string
  url: string
  /** What to show in the picker — a thumbnail for Commons, the image itself otherwise. */
  preview: string
  source: string
  label: string
}

export interface ArtistMatch {
  mbid: string
  name: string
  disambiguation: string
  country: string
  type: string
  score?: number
  /**
   * The name this artist goes by that the search matched, when it isn't the name they go by
   * NOW. Searching for Kanye West answers with an artist called Ye, and without this the row
   * gives you nothing to connect the two.
   */
  matched_as: string
}

export interface ArtistImagesPlan {
  artist_path: string
  source: string
  files: { kind: string; stem: string; existing: string | null; action: 'write' | 'keep' | 'replace' }[]
  problems: string[]
  empty: boolean
}

export interface ArtistImagesPreview extends ArtistSummary {
  mbid: string | null
  /** How we know which artist this is: their tags, a name search, or the caller said so. */
  mbid_source: 'tags' | 'search' | 'given' | null
  matches: ArtistMatch[]
  facts: ArtistFacts | null
  candidates: ArtistImageCandidate[]
  best: Record<string, ArtistImageCandidate>
  kinds: { kind: string; label: string }[]
  plan: ArtistImagesPlan | null
  /** Which artwork sources have a key, so the dialog can name the one that is missing. */
  sources: { fanarttv: boolean; theaudiodb: boolean }
  has_key: boolean
  problems: string[]
  /** (3.0.24) MusicBrainz didn't answer this look: nothing here says who the artist is, or isn't. */
  musicbrainz_away: boolean
  /** (3.0.25) The picture sources that didn't answer this look, by name; their pictures are missing from it. */
  sources_away: string[]
}

export interface ArtistImagesResult {
  artist: string
  path: string
  results: { mode: string; dry_run: boolean; written: string[]; skipped: string[]; problems: string[] }
  art: Record<string, string>
}

export interface ArtistSearchResult {
  query: string
  matches: ArtistMatch[]
}

/** GET /search_musicbrainz/artists (2.0.0-player.55): the artists going by a name, in the admin search's shape, and
 *  how many match in all - null when MusicBrainz didn't say. */
export interface ArtistSearchResponse {
  matches: ArtistMatch[]
  count: number | null
}

/**
 * GET /search_musicbrainz/saved (2.0.0-player.56, search what's saved): what MusicBrainz's saved answers hold
 * matching some words - each kind in the shape of the route the app already draws it from (/artists, /fully_search,
 * /songs). `available` false: nothing could be searched (saving off, no file yet, an index slow or broken) - every
 * list empty, and never an error: Search shows MusicBrainz's answer alone.
 */
export interface SavedSearchResponse {
  artists: ArtistSearchResponse
  albums: FullySearchResponse
  songs: SongSearchResponse
  /** the albums credited to exactly the words, in studio order (after review): what the artist reading draws */
  credited?: FullySearchResponse
  available: boolean
}
