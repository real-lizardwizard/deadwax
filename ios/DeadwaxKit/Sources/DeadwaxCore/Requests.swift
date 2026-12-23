import Foundation

// The Requests tab (Phase 6, slice 1 - notes/ios-specs/phase6-get-requests.md 2.1): every download you asked for, under
// the web's four headings with the web's words - ui/src/lib/requestsView.ts, ported to the character and held to it by
// Tests/DeadwaxCoreTests/Fixtures/requests/requests-vectors.json (ios/scripts/export-requests-vectors.cjs, checked
// current by ui/test/iosrequests.sim.cjs). The overlays, the speeds and who asked are RequestOverlays.swift's; what the
// app watches, the poll and the Done rows' looks are RequestsWatch.swift's.

// MARK: what /download/jobs answers

/// A row of `GET /deadwax/download/jobs` (src/routes/download.py `jobs`): a download, as deadwax keeps it, with slskd's
/// live progress merged in. Only the id and the status are always there; the rest is read when sent (an older row, a
/// field sent only with logins on). Never `speed` for a rate: it is slskd's cumulative average (SpeedSamples).
public struct DownloadJob: Decodable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let artist: String?
    public let album: String?
    public let year: String?
    public let username: String?
    public let directory: String?
    /// queued, downloading, organizing, organized, complete, failed, cancelled - kept as sent, so one deadwax adds later
    /// is drawn as the web draws it (under Done).
    public let status: String
    public let error: String?
    public let createdAt: String?
    /// When its status last changed (ISO 8601, UTC) - a Done row's "12 minutes ago".
    public let updatedAt: String?
    /// The pressing it is for: its cover, and the album a Done row opens.
    public let releaseMbid: String?
    public let releaseGroupMbid: String?
    /// The edition set by hand, else MusicBrainz's disambiguation; nil for none.
    public let edition: String?
    /// How it ended (src/poller.py job_outcome): filed, already_there, partly_filed, interrupted, failed, not_filed - nil
    /// while it is going.
    public let outcome: String?
    /// Its place in the peer's queue - only for a queued download slskd knows of.
    public let queuePosition: Int?
    /// 0-100, over the files asked for.
    public let progress: Double?
    public let state: String?
    public let speed: Double?
    public let bytesTransferred: Double?
    public let filesDone: Int?
    public let filesTotal: Int?
    /// Files stopped for good without arriving.
    public let filesFailed: Int?
    public let failureReason: String?
    public let matched: Bool?
    /// How many other sources Another source could still move it to - sent only where a retry can move it.
    public let alternativesLeft: Int?
    /// Which try this is: 1 for the source first picked.
    public let attempt: Int?
    /// (logins on) The asker is waiting for it.
    public let mine: Bool?
    /// (logins on) Somebody else is waiting for it too.
    public let shared: Bool?
    /// (logins on, an admin's rows) The others waiting for it, in the order they asked.
    public let requestedBy: [String]?
    /// (logins on) What its filing gave those who asked: added, incomplete, flagged, looked.
    public let library: String?
    /// (Manual search, slice A1) A download from Requests' Search Soulseek (server 2.1.38: sent only when true): filed by
    /// its files' own tags, its artist and album the words typed.
    public let manual: Bool?
    /// (Manual search, slice A2) What a manual search's download was filed as - the album and artist its files' tags name,
    /// which may not be the words typed (server 2.1.40: sent only for a manual row whose album the store still has).
    public let filedAs: FiledAs?
    /// (U2c - notes/ios.md "Requests say what happened (U2c)"; damaged downloads, server 2.1.59) The source's quality as
    /// kept from its card, in words: "FLAC 16/44.1", "MP3 320", "" when nothing was reported.
    public let quality: DownloadQuality?
    /// (U2c) The job's files' sizes summed, in bytes: the facts line's size, and what the time left is counted from.
    public let totalSize: Double?
    /// (U2c) Who it came from before the source it is on, oldest first - a copy refused as damaged with why.
    public let earlierSources: [EarlierSource]?
    /// (U2c) What deadwax did of itself - a damaged copy refused, and where it comes from now - in the server's own
    /// sentence. Sent only when there is one; a move by hand clears it.
    public let notice: DownloadNotice?
    /// (U2c) The source Another source would move it to, described against this one - sent only on a row it could move.
    public let nextSource: NextSource?
    /// (F4c - ReplaceCopy.swift) The download is for putting another copy in the place of one you have, and where that
    /// stands: its row is never drawn by its status alone. Nil from a server before 3.0.14, and on every other download.
    public let replaces: JobReplaces?

    enum CodingKeys: String, CodingKey {
        case id, artist, album, year, username, directory, status, error
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case releaseMbid = "release_mbid"
        case releaseGroupMbid = "release_group_mbid"
        case edition, outcome
        case queuePosition = "queue_position"
        case progress, state, speed
        case bytesTransferred = "bytes_transferred"
        case filesDone = "files_done"
        case filesTotal = "files_total"
        case filesFailed = "files_failed"
        case failureReason = "failure_reason"
        case matched
        case alternativesLeft = "alternatives_left"
        case attempt, mine, shared
        case requestedBy = "requested_by"
        case library, manual
        case filedAs = "filed_as"
        case quality
        case totalSize = "total_size"
        case earlierSources = "earlier_sources"
        case notice
        case nextSource = "next_source"
        case replaces
    }

    public init(id: Int, status: String, artist: String? = nil, album: String? = nil, year: String? = nil,
                username: String? = nil, directory: String? = nil, error: String? = nil, createdAt: String? = nil,
                updatedAt: String? = nil, releaseMbid: String? = nil, releaseGroupMbid: String? = nil,
                edition: String? = nil, outcome: String? = nil, queuePosition: Int? = nil, progress: Double? = nil,
                state: String? = nil, speed: Double? = nil, bytesTransferred: Double? = nil, filesDone: Int? = nil,
                filesTotal: Int? = nil, filesFailed: Int? = nil, failureReason: String? = nil, matched: Bool? = nil,
                alternativesLeft: Int? = nil, attempt: Int? = nil, mine: Bool? = nil, shared: Bool? = nil,
                requestedBy: [String]? = nil, library: String? = nil, manual: Bool? = nil,
                filedAs: FiledAs? = nil, quality: DownloadQuality? = nil, totalSize: Double? = nil,
                earlierSources: [EarlierSource]? = nil, notice: DownloadNotice? = nil, nextSource: NextSource? = nil,
                replaces: JobReplaces? = nil) {
        self.id = id
        self.status = status
        self.artist = artist
        self.album = album
        self.year = year
        self.username = username
        self.directory = directory
        self.error = error
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.releaseMbid = releaseMbid
        self.releaseGroupMbid = releaseGroupMbid
        self.edition = edition
        self.outcome = outcome
        self.queuePosition = queuePosition
        self.progress = progress
        self.state = state
        self.speed = speed
        self.bytesTransferred = bytesTransferred
        self.filesDone = filesDone
        self.filesTotal = filesTotal
        self.filesFailed = filesFailed
        self.failureReason = failureReason
        self.matched = matched
        self.alternativesLeft = alternativesLeft
        self.attempt = attempt
        self.mine = mine
        self.shared = shared
        self.requestedBy = requestedBy
        self.library = library
        self.manual = manual
        self.filedAs = filedAs
        self.quality = quality
        self.totalSize = totalSize
        self.earlierSources = earlierSources
        self.notice = notice
        self.nextSource = nextSource
        self.replaces = replaces
    }

    /// Read leniently but for the id and the status: a field of a shape this app doesn't know is none, so one odd value
    /// from slskd never takes the whole list away - the web, in JavaScript, would draw the rest.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        status = try c.decode(String.self, forKey: .status)
        artist = c.looseField(String.self, .artist)
        album = c.looseField(String.self, .album)
        year = c.looseField(String.self, .year)
        username = c.looseField(String.self, .username)
        directory = c.looseField(String.self, .directory)
        error = c.looseField(String.self, .error)
        createdAt = c.looseField(String.self, .createdAt)
        updatedAt = c.looseField(String.self, .updatedAt)
        releaseMbid = c.looseField(String.self, .releaseMbid)
        releaseGroupMbid = c.looseField(String.self, .releaseGroupMbid)
        edition = c.looseField(String.self, .edition)
        outcome = c.looseField(String.self, .outcome)
        queuePosition = c.looseField(Int.self, .queuePosition)
        progress = c.looseField(Double.self, .progress)
        state = c.looseField(String.self, .state)
        speed = c.looseField(Double.self, .speed)
        bytesTransferred = c.looseField(Double.self, .bytesTransferred)
        filesDone = c.looseField(Int.self, .filesDone)
        filesTotal = c.looseField(Int.self, .filesTotal)
        filesFailed = c.looseField(Int.self, .filesFailed)
        failureReason = c.looseField(String.self, .failureReason)
        matched = c.looseField(Bool.self, .matched)
        alternativesLeft = c.looseField(Int.self, .alternativesLeft)
        attempt = c.looseField(Int.self, .attempt)
        mine = c.looseField(Bool.self, .mine)
        shared = c.looseField(Bool.self, .shared)
        requestedBy = c.looseList(String.self, .requestedBy)
        library = c.looseField(String.self, .library)
        manual = c.looseField(Bool.self, .manual)
        filedAs = c.looseField(FiledAs.self, .filedAs)
        quality = c.looseField(DownloadQuality.self, .quality)
        totalSize = c.looseField(Double.self, .totalSize)
        earlierSources = c.looseList(EarlierSource.self, .earlierSources)
        notice = c.looseField(DownloadNotice.self, .notice)
        nextSource = c.looseField(NextSource.self, .nextSource)
        replaces = c.looseField(JobReplaces.self, .replaces)
    }

    /// Work is outstanding (lib/jobs.ts ACTIVE_STATUSES): queued, downloading or being filed.
    public var isActive: Bool { DownloadJob.activeStatuses.contains(status) }

    public static let activeStatuses: Set<String> = ["queued", "downloading", "organizing"]
}

/// (Manual search, slice A2) `filed_as` on a manual search's row of `/download/jobs` (server 2.1.40): the store's names
/// for the album its download went into - what its files' tags call it.
public struct FiledAs: Decodable, Sendable, Equatable {
    public let artist: String
    public let album: String

    public init(artist: String, album: String) {
        self.artist = artist
        self.album = album
    }

    /// Leniently, as the row is read: a name of another shape is none.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        artist = c.looseField(String.self, .artist) ?? ""
        album = c.looseField(String.self, .album) ?? ""
    }

    enum CodingKeys: String, CodingKey { case artist, album }
}

/// (U2c - notes/ios.md "Requests say what happened (U2c)") `quality` on a row of `/download/jobs` (server 2.1.59): what
/// was kept from the source's card, and `words` (src/source_compare.py quality_words) - only the words are read here.
public struct DownloadQuality: Decodable, Sendable, Equatable {
    /// "FLAC 16/44.1", "MP3 VBR 245", "FLAC" - "" when nothing was reported.
    public let words: String?

    public init(words: String?) {
        self.words = words
    }

    /// Leniently, as the row is read.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        words = c.looseField(String.self, .words)
    }

    enum CodingKeys: String, CodingKey { case words }
}

/// (U2c) One of `earlier_sources` (src/routes/download.py earlier_sources): a source the download came from before the
/// one it is on - and, for a copy refused as damaged, why, in a listener's words.
public struct EarlierSource: Decodable, Sendable, Equatable {
    public let username: String
    public let directory: String?
    /// "extra data after the end of 3 of 11 songs" - nil for a source that wasn't refused as damaged.
    public let damaged: String?
    /// (F4c) A copy refused as a replacement, with why (server 3.0.14) - read, and never drawn: the line says the name
    /// alone, as the web's does.
    public let refused: String?

    public init(username: String, directory: String? = nil, damaged: String? = nil, refused: String? = nil) {
        self.username = username
        self.directory = directory
        self.damaged = damaged
        self.refused = refused
    }

    /// Leniently, as the row is read: a name of another shape is none.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        username = c.looseField(String.self, .username) ?? ""
        directory = c.looseField(String.self, .directory)
        damaged = c.looseField(String.self, .damaged)
        refused = c.looseField(String.self, .refused)
    }

    enum CodingKeys: String, CodingKey { case username, directory, damaged, refused }
}

/// (U2c) `notice` on a row (src/poller.py _refuse_damaged and _move_on): what deadwax did of itself, in the server's
/// own sentence - "The copy from glassbeads was damaged (…). Now coming from sofaking, as good a match: same quality,
/// songs and edition." - or, with no source left, the job's error too. Drawn as sent, never titled.
public struct DownloadNotice: Decodable, Sendable, Equatable {
    /// "damaged", or (F4c, server 3.0.14) "refused" - a copy refused as a replacement.
    public let kind: String?
    /// The whole sentence.
    public let text: String
    /// (F4c) The refused copy's own first sentence, without what happened next - read, and drawn nowhere.
    public let said: String?
    /// The source refused, and the one asked in its place (nil when there was none to ask).
    public let from: String?
    public let to: String?
    /// Why, in a listener's words: "extra data after the end of 3 of 11 songs".
    public let reason: String?
    /// The move to the next source is still to be made (the next poll makes it).
    public let moving: Bool?
    /// With a move: weaker, different, better or as_good (src/source_compare.py) - and the new source's lead.
    public let verdict: String?
    public let lead: String?

    public init(text: String, kind: String? = "damaged", said: String? = nil, from: String? = nil, to: String? = nil,
                reason: String? = nil, moving: Bool? = nil, verdict: String? = nil, lead: String? = nil) {
        self.kind = kind
        self.text = text
        self.said = said
        self.from = from
        self.to = to
        self.reason = reason
        self.moving = moving
        self.verdict = verdict
        self.lead = lead
    }

    /// Leniently, as the row is read: a sentence of another shape is none.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = c.looseField(String.self, .kind)
        text = c.looseField(String.self, .text) ?? ""
        said = c.looseField(String.self, .said)
        from = c.looseField(String.self, .from)
        to = c.looseField(String.self, .to)
        reason = c.looseField(String.self, .reason)
        moving = c.looseField(Bool.self, .moving)
        verdict = c.looseField(String.self, .verdict)
        lead = c.looseField(String.self, .lead)
    }

    enum CodingKeys: String, CodingKey { case kind, text, said, from, to, reason, moving, verdict, lead }
}

/// (U2c) `next_source` on a row Another source could move (src/source_compare.py next_source): the runner-up described
/// against the job's own source. Its `lead` and `summary` are drawn as sent, never titled; the rest is read for what a
/// later slice may want, and drawn nowhere.
public struct NextSource: Decodable, Sendable, Equatable {
    public let username: String?
    public let directory: String?
    /// The source it would replace.
    public let replaces: String?
    /// "Next: sofaking · FLAC 16/44.1 · 95%".
    public let lead: String
    /// weaker, different, better or as_good - never drawn as a colour or a ranking word (the design's).
    public let verdict: String?
    /// "as good a match", "a weaker match"...
    public let match: String?
    /// Stands alone: "Same quality, songs and edition as glassbeads." / "A weaker match: MP3 320, was FLAC 16/44.1 ·
    /// match 81%, was 96%."
    public let summary: String
    public let detail: String?

    public init(lead: String, summary: String, username: String? = nil, directory: String? = nil,
                replaces: String? = nil, verdict: String? = nil, match: String? = nil, detail: String? = nil) {
        self.username = username
        self.directory = directory
        self.replaces = replaces
        self.lead = lead
        self.verdict = verdict
        self.match = match
        self.summary = summary
        self.detail = detail
    }

    /// Leniently, as the row is read.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        username = c.looseField(String.self, .username)
        directory = c.looseField(String.self, .directory)
        replaces = c.looseField(String.self, .replaces)
        lead = c.looseField(String.self, .lead) ?? ""
        verdict = c.looseField(String.self, .verdict)
        match = c.looseField(String.self, .match)
        summary = c.looseField(String.self, .summary) ?? ""
        detail = c.looseField(String.self, .detail)
    }

    enum CodingKeys: String, CodingKey { case username, directory, replaces, lead, verdict, match, summary, detail }
}

/// `GET /deadwax/download/jobs`: the rows, and whether deadwax can keep track of downloads at all (false: its database
/// can't be written - downloads still arrive, untracked).
public struct JobsAnswer: Decodable, Sendable, Equatable {
    public let jobs: [DownloadJob]
    public let trackingEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case jobs
        case trackingEnabled = "tracking_enabled"
    }

    public init(jobs: [DownloadJob], trackingEnabled: Bool = true) {
        self.jobs = jobs
        self.trackingEnabled = trackingEnabled
    }
}

/// What a cancel answers: `left` - only your request withdrawn (a download somebody else waits for too), or the
/// download itself cancelled.
public struct CancelAnswer: Decodable, Sendable, Equatable {
    public let left: Bool?
    public let cancelled: Int?
    public let partialsRemoved: Int?
    public let partialsProblem: String?

    enum CodingKeys: String, CodingKey {
        case left, cancelled
        case partialsRemoved = "partials_removed"
        case partialsProblem = "partials_problem"
    }
}

/// Another source's answer (`/retry`): `moved`, or why not - 200 either way.
public struct RetryAnswer: Decodable, Sendable, Equatable {
    public let moved: Bool
    public let problem: String?
    public let left: Int?
}

/// Same source again's answer (`/retry_same`): `retried`, or why not - 200 either way.
public struct RetrySameAnswer: Decodable, Sendable, Equatable {
    public let retried: Bool
    public let problem: String?
}

/// Clear done's answer: how many left the asker's list.
public struct ClearAnswer: Decodable, Sendable, Equatable {
    public let removed: Int?
}

// MARK: the board

/// The four headings, in the board's order.
public enum RequestSection: String, Sendable, CaseIterable, Hashable {
    case downloading, waiting, attention, done
}

/// A line in the ordinary grey, the warning amber, or the failure red.
public enum RequestTone: String, Sendable, Equatable {
    case plain, warning, danger
}

/// Why a retry didn't start: deadwax's own words, or a sentence with the error's own beside it.
public enum RetryProblem: Sendable, Equatable {
    case words(String)
    case said(text: String, detail: String?)
}

/// A download as the board draws it - every field the web's RequestRow has, but `cover`: the release's id, for the
/// Cover Art Archive relay (the web makes the Archive's own address of it, `jobCoverUrl`).
public struct RequestRow: Sendable, Equatable, Identifiable {
    public enum Cancel: String, Sendable, Equatable { case ready, cancelling }
    public struct NextPeer: Sendable, Equatable {
        public var left: Int
        public var primary: Bool
        public var label: String
    }
    public struct AskAgain: Sendable, Equatable {
        public var label: String
    }

    /// Stable across polls: "job-<id>", or a request's own key.
    public var key: String

    /// A job's row's key: "job-<id>" (requestsView.ts jobRow's).
    public static func key(job id: Int) -> String { "job-\(id)" }
    /// The job, for cancel and retry; nil for a request not yet a job.
    public var jobId: Int?
    public var section: RequestSection
    /// The album and its edition: "Dummy · 2014 vinyl".
    public var title: String
    public var artist: String
    /// The release whose front is the row's cover - nil for the plain tile.
    public var cover: String?
    public var line: String
    public var lineTone: RequestTone
    public var reason: String?
    public var reasonTell: Bool
    public var reasonDetail: String?
    public var problem: String?
    public var problemDetail: String?
    /// The bar, 0-100.
    public var progress: Double
    public var data: String?
    public var brief: String
    public var cancel: Cancel?
    public var nextPeer: NextPeer?
    public var askAgain: AskAgain?
    public var busy: Bool
    public var dimmed: Bool
    public var arriving: Bool
    public var album: String
    /// The album a Done row opens - its tap, its ▶ and its note - or nil for a row that opens nothing.
    public var opens: DoneAlbum?
    /// The release it brought, where the row opens one (requestsView.ts's `release`): nil for one that opens nothing, and
    /// for a manual search's download, opened by its job.
    public var release: String? {
        if case .release(let id) = opens { return id }
        return nil
    }
    public var plays: Bool
    public var askedBy: String?
    public var cancelWords: CancelWords
    /// (Manual search, slice A1) A download from Search Soulseek: "manual search" where the edition goes.
    public var manual: Bool
    /// (Manual search, slice A1) A manual search's download this filed (in the library, all or part): filed by its own
    /// tags, which its Done row says under it (ManualSearch.doneLine).
    public var ownTags: Bool
    /// (The redesign, slice R8 - notes/ios.md "The redesign, slice R8: Requests") The peer it comes from, as `line` names
    /// it after "from": the Mac's From column. Nil where none is named.
    public var from: String?
    /// (R8) The job's rate as measured here (bytes a second, SpeedSamples' - never slskd's average), nil for none: what
    /// the data line says while it downloads, and the Mac's Speed column. Which rates count - a downloading row's alone
    /// - is RequestFilter's to say.
    public var speed: Double?
    /// (R8) What it's doing, in a few words, without who or how fast: "3 of 11 files", "4th in their queue",
    /// "cancelling\u{2026}" - and for one done, how it ended ("In your library"): the Mac's Progress column. Nil where a
    /// row says it otherwise (a refusal's reason).
    public var progressWords: String?
    /// (R8) How long ago one done ended ("13 minutes ago"), beside how it ended on the Mac; nil for none.
    public var when: String?
    /// (R8's review) Which try this is, past the first ("2nd try") - in `line` already; said apart for the Mac's help and
    /// what VoiceOver hears of its row. Nil for a first try.
    public var tries: String?
    /// (R8's review) How one done ended, in a chip's few words (RequestWords.chipWords) - the Mac's Progress column, where
    /// the whole of `progressWords` won't fit. Nil but for one done.
    public var chip: String?
    /// (U2c - notes/ios.md "Requests say what happened (U2c)") What a row still going or stopped says of its source (a
    /// done one is as it was): its quality's words, "FLAC 16/44.1", and its size, "318 MB" - each nil where it wasn't
    /// sent, or was empty or zero. `facts` joins them.
    public var quality: String?
    public var size: String?
    /// (U2c) Who it came from before, oldest first: "Earlier: glassbeads, blueberry_jam" (RequestWords.earlier) - nil
    /// with none to say.
    public var earlier: String?
    /// (U2c) How long it has left at the speed measured here, "6 min left" (RequestWords.timeLeft) - only while it
    /// downloads (not being filed or cancelled) with its size, the bytes come and the speed all known; nil otherwise.
    public var timeLeft: String?
    /// (U2c) The Mac's Progress words while there is a time left: the files short, so the time left fits beside the
    /// meter - "3 of 11 · 6 min left". Nil without a time left (RequestFilter.progressText) - (F4c) but while a copy is
    /// checked or put in place, when it is that alone ("checking this copy…"), its files whole in the help.
    public var progressLeft: String?
    /// (U2c) What deadwax did of itself - a damaged copy refused - in the server's sentence, as sent and never titled
    /// (RequestWords.notice). Nil for none, and on a done row.
    public var notice: String?
    /// (U2c) The notice is the row's error, or begins with it (after review: RequestWords.beginsWithError) - the row's
    /// red reason line is then the notice, as sent, and it is drawn there, once. Never for a notice kept off the row
    /// (second review): a damaged copy's that is the error leaves only the reason, the error as sent.
    public var noticeIsReason: Bool = false
    /// (U2c) The source Another source would move it to, as deadwax describes it - set only where Another source is
    /// (`nextPeer`); drawn only for someone who can Get (RequestWords.nextLine).
    public var next: NextLine?
    /// (F4c - ReplaceCopy.swift) A download that replaces a copy: its sentence, its counts and the answers it takes - nil
    /// for any other. Its main button is the screen's solid one only where `replacePrimary` says (the web's rule).
    public var replace: ReplaceRow?
    public var replacePrimary: Bool = false

    /// (U2c) `next_source`'s lead and summary, as sent.
    public struct NextLine: Sendable, Equatable {
        /// "Next: sofaking · FLAC 16/44.1 · 95%".
        public var lead: String?
        /// "Same quality, songs and edition as glassbeads." - it stands alone.
        public var summary: String?

        public init(lead: String?, summary: String?) {
            self.lead = lead
            self.summary = summary
        }
    }

    /// (U2c) The facts line, "FLAC 16/44.1 · 318 MB": either alone, nil with neither.
    public var facts: String? {
        let parts = [quality, size].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    /// (U2c) The phone's data line with the time left last: "3 of 11 files · 244 KB/s · 6 min left".
    public var dataLine: String? {
        guard let timeLeft else { return data }
        return [data, timeLeft].compactMap { $0 }.joined(separator: " \u{00B7} ")
    }

    public var id: String { key }

    init(key: String, jobId: Int?, section: RequestSection, title: String, artist: String, album: String = "") {
        self.key = key
        self.jobId = jobId
        self.section = section
        self.title = title
        self.artist = artist
        cover = nil
        line = ""
        lineTone = .plain
        reason = nil
        reasonTell = false
        reasonDetail = nil
        problem = nil
        problemDetail = nil
        progress = 0
        data = nil
        brief = ""
        cancel = nil
        nextPeer = nil
        askAgain = nil
        busy = false
        dimmed = false
        arriving = false
        self.album = album
        opens = nil
        plays = false
        askedBy = nil
        cancelWords = PerPerson.cancelDefault
        manual = false
        ownTags = false
        from = nil
        speed = nil
        progressWords = nil
        when = nil
    }
}

/// (Manual search, slice A2) What a Done row's album is looked up by: the release it brought - or, for a manual search's
/// download, filed by its own tags (most often with no release id), its job, which the id bridge follows to the album the
/// store filed it as (`GET /store/album?job_id=`, server 2.1.40).
public enum DoneAlbum: Sendable, Equatable, Hashable {
    case release(String)
    case job(Int)

    /// What the Done rows' looks, their notes and the songs in hand are kept under: the release id, or "job-<id>" - which
    /// no release id can be (MusicBrainz's are UUIDs).
    public var key: String {
        switch self {
        case .release(let id): return id
        case .job(let id): return RequestRow.key(job: id)
        }
    }
}

/// What the board is made from: the polled jobs (the cleared ones left out - RequestOverlays.visibleJobs), the
/// requests not yet jobs (`visiblePending`), the measured speeds and the overlays' sets - exactly what useDownloadJobs
/// hands the web's board.
public struct RequestsInput: Sendable, Equatable {
    public var jobs: [DownloadJob]
    public var pending: [PendingDownload]
    public var speeds: [Int: Double]
    public var cancelling: Set<Int>
    public var retrying: Set<Int>
    public var retryingSame: Set<Int>
    public var retryProblems: [Int: RetryProblem]
    /// Logins on with libraries of their own: what the server calls "your library" is the collection.
    public var personal: Bool
    /// (F4c) Answers to a replace on their way, by job (RequestOverlays.answering).
    public var answering: [Int: Answering]

    public init(jobs: [DownloadJob] = [], pending: [PendingDownload] = [], speeds: [Int: Double] = [:],
                cancelling: Set<Int> = [], retrying: Set<Int> = [], retryingSame: Set<Int> = [],
                retryProblems: [Int: RetryProblem] = [:], personal: Bool = false, answering: [Int: Answering] = [:]) {
        self.jobs = jobs
        self.pending = pending
        self.speeds = speeds
        self.cancelling = cancelling
        self.retrying = retrying
        self.retryingSame = retryingSame
        self.retryProblems = retryProblems
        self.personal = personal
        self.answering = answering
    }
}

/// The board: every download under its heading, what the badge counts, and whether there is anything to clear.
public struct RequestsView: Sendable, Equatable {
    public var sections: [RequestSection: [RequestRow]]
    /// What the badge counts, in the board's order.
    public var arriving: [RequestRow]
    /// Clear done has something to clear: a finished, failed or cancelled job, or a refused request.
    public var clearable: Bool
    /// Nothing at all to show.
    public var empty: Bool

    public static let nothing = RequestsView(sections: [:], arriving: [], clearable: false, empty: true)

    /// A heading's rows (none when it has none).
    public func rows(_ section: RequestSection) -> [RequestRow] { sections[section] ?? [] }

    /// `requestsView`: every download, under its heading, with its words. `now` (milliseconds since 1970) is for
    /// "12 minutes ago".
    public static func make(_ input: RequestsInput, now: Int64) -> RequestsView {
        let jobs = input.jobs
        var byId: [Int: DownloadJob] = [:]
        for job in jobs { byId[job.id] = job }
        let rows = jobs.map { (job: DownloadJob) -> RequestRow in RequestWords.jobRow(job, input, now: now) }
        let pending = input.pending.map { (each: PendingDownload) -> RequestRow in
            RequestWords.pendingRow(each, personal: input.personal)
        }
        func of(_ section: RequestSection, _ list: [RequestRow]) -> [RequestRow] {
            list.filter { $0.section == section }
        }
        let done = of(.done, rows).sorted { (a: RequestRow, b: RequestRow) -> Bool in
            let jobA = a.jobId.flatMap { byId[$0] }
            let jobB = b.jobId.flatMap { byId[$0] }
            let atA = RequestWords.updatedAt(jobA), atB = RequestWords.updatedAt(jobB)
            if atA != atB { return atA > atB }
            return (jobA?.id ?? 0) > (jobB?.id ?? 0)
        }
        var attention = of(.attention, pending) + of(.attention, rows)
        //? one solid purple button on the screen: the first Another source - or (F4c) the first replace's main answer,
        //? whichever card comes first - and the rest tinted
        let first = attention.firstIndex { (row: RequestRow) -> Bool in row.nextPeer != nil || row.replaceHasMain }
        if let first {
            if attention[first].nextPeer != nil {
                attention[first].nextPeer?.primary = true
            } else {
                attention[first].replacePrimary = true
            }
        }
        let downloading = of(.downloading, rows)
        let waiting = of(.waiting, pending) + of(.waiting, rows)
        let arriving = (downloading + waiting + attention).filter { $0.arriving }
        return RequestsView(
            sections: [.downloading: downloading, .waiting: waiting, .attention: attention, .done: done],
            arriving: arriving,
            //? (F4c) a replace that waits for an answer is never cleared: its row is the only way to answer it
            clearable: !RequestOverlays.finishedIds(jobs).isEmpty || input.pending.contains { $0.error != nil },
            empty: jobs.isEmpty && input.pending.isEmpty)
    }
}

// MARK: the words

/// Every word the board says, and the small rules that say them - requestsView.ts's, Requests.tsx's and JobCard.tsx's,
/// the hook's refusals (useDownloadJobs.ts) and You's Confirm before cancelling.
public enum RequestWords {
    public static let tab = "Requests"
    public static let titles: [RequestSection: String] = [
        .downloading: "Downloading", .waiting: "Waiting", .attention: "Needs attention", .done: "Done",
    ]
    public static func title(_ section: RequestSection) -> String { titles[section] ?? "" }

    /// How many cards Home's Arriving shows - kept with the web's numbers; the phone has no Home.
    public static let arrivingMax = 3

    public static let clearDone = "Clear done"
    public static let nothingYet = "Nothing requested yet"
    /// Requests with nothing in it, for someone who can Get...
    /// (The Mac app, slice 5) "click Get" on a Mac.
    public static func empty(_ device: Device) -> String {
        "Albums you get show here while they download, and once they've arrived - find one in Search and \(device == .mac ? "click" : "tap") Get."
    }
    /// ...and for anyone else, who can only join (Requests.tsx REQUESTS_EMPTY_JOIN).
    public static let emptyJoin = getOff
    /// The empty board's line.
    public static func emptyLine(gets: Bool, device: Device) -> String { gets ? empty(device) : emptyJoin }

    /// Over a failed look - the rows below as the last answer had them.
    public static let unreached = "Can't update your requests right now"
    public static let keepsAsking = "It keeps asking while this tab is open."
    public static let keepsAskingBelow = "It keeps asking while this tab is open; what's below is from the last answer."
    /// The failed look's last line, by whether there are rows below it.
    public static func keepsAsking(empty: Bool) -> String { empty ? keepsAsking : keepsAskingBelow }

    /// deadwax can't keep track of downloads: the heading, and what anyone but whoever runs deadwax reads under it.
    public static let untracked = "Downloads aren't being kept track of"
    public static let untrackedText = "Requests can't be shown right now: deadwax can't keep track of downloads. \(ErrorWords.tell)"
    /// ...and what whoever runs deadwax reads (DB_PATH in the web's monospace).
    public static let untrackedRuns = "deadwax can't write its database. Downloads still arrive in slskd's folder, but they can't be listed here or added to your library. Check DB_PATH."

    /// (the phone's own, phase6-get-requests.md question 4) deadwax out of reach: nothing of the last answer drawn.
    public static let offline = "Requests show once deadwax is back."

    // a Done row that can't open (Requests.tsx)
    public static let notInNavidrome = "Not ready to play yet - it may still be scanning."
    public static let notInStore = "Can't find this album to open it - it may have moved, or isn't matched to a pressing."
    /// (Slice 5) "click to try again" on a Mac.
    public static func notLookedUp(_ device: Device) -> String { "Couldn't open it - \(device == .mac ? "click" : "tap") to try again." }
    public static let cantOpenUnset = "Can't open this album yet - the music server isn't set up."
    public static let cantOpenDown = "Can't open this album right now - the music server can't be reached. Try again in a minute."
    public static let cantOpenOffline = "Can't open this album right now - can't connect to deadwax. Check your connection, then try again."

    /// Why Navidrome can't be asked for an album just now (App.tsx `navidromeProblem`): unknown (nil) until a check is
    /// in, nil when it answers.
    public static func cantOpen(_ checked: NavidromeGate.Checked?) -> String? {
        guard let checked else { return nil }
        if !checked.status.configured { return cantOpenUnset }
        if checked.offline { return cantOpenOffline }
        if !checked.status.ok { return cantOpenDown }
        return nil
    }

    /// Why a Done row's album couldn't be opened, from the bridge's answer (Requests.tsx `noteFor`): the music server's
    /// problem first, else a folder held but Navidrome not having it yet, else no folder tagged with the release.
    public static func note(present: Bool, navidromeProblem: String?) -> String {
        navidromeProblem ?? (present ? notInNavidrome : notInStore)
    }

    // the cards (JobCard.tsx)
    public static let keepIt = "Keep it"
    /// The ✕'s name: "Leave Dummy" for a cancel that only withdraws your request, else "Cancel Dummy".
    public static func cancelLabel(_ row: RequestRow) -> String { "\(row.cancelWords.leaves ? "Leave" : "Cancel") \(row.title)" }
    /// A Done row's ▶.
    public static func playLabel(_ row: RequestRow) -> String { "Play \(row.title)" }
    /// Without Get albums, in a card that would have had Another source or Same source again.
    public static let getOff = "Getting albums is off for you - ask an admin."

    // the hook's (useDownloadJobs.ts): a retry refused without words, a request that broke
    public static let sameRefused = "They refused - try another source."
    public static let nextRefused = "No other source would send it."
    public static let retryBroke = "That didn't work."
    public static let enqueueBroke = "The download couldn't be started."
    /// THE PHONE'S OWN (slice 2's review, finding 2): a Get whose answer never came, given up on after
    /// RequestOverlays.unansweredSeconds - its line's state, and why, in place of a refusal's. deadwax puts no bound on
    /// an enqueue, so it may well have started.
    public static let noAnswer = "no answer"
    public static let mayHaveStarted =
        "deadwax didn't answer in time, so this may have started anyway. If it doesn't appear here soon, get it again."

    // You > Getting albums (ConfirmCancelChoice.tsx, You.tsx)
    public static let gettingAlbums = "Getting albums"
    public static let confirmCancel = "Confirm before cancelling"
    public static let confirmCancelNote = "The \u{2715} on a download in Requests asks first. Kept on this device."

    /// What a retry that couldn't start is said with when its words aren't fit for a listener's line.
    public static let retryFailed = "The download couldn't be started."

    /// The retry routes' own words (src/poller.py) that name slskd or a peer, in a listener's.
    public static let retryWords: [String: String] = [
        "slskd is still stopping the last attempt - try again in a moment": "The last try is still stopping - try again in a moment.",
        "no other peers to try - search again for more": "No other source to try - Get it again to search for more.",
        "this download has already moved on - it's been retried or restarted meanwhile": "It's already been tried again meanwhile.",
        "this download has been cleared from the list - search again to download it": "It's been cleared from the list - Get it again to download it.",
    ]

    /// The retry routes' words that carry a name or a path, by how they start, in a listener's.
    static func retryWordsStarting(_ problem: String, personal: Bool) -> String? {
        if problem.utf16.starts(with: "already downloading from ".utf16) { return "It's already downloading." }
        if problem.utf16.starts(with: "already downloaded from ".utf16) { return "It's already downloaded, and being added now." }
        if problem.utf16.starts(with: "already in your library".utf16) {
            return personal ? "It's already in the collection." : "It's already in your library."
        }
        return nil
    }

    public static func anotherSource(_ left: Int) -> String { "Another source \u{00B7} \(left) left" }
    public static let tryingAnother = "Trying another source\u{2026}"
    public static let sameSource = "Same source again"
    public static let tryingSame = "Trying again\u{2026}"

    /// A retry's problem as the row says it, and its own words where they weren't fit to be.
    public static func retryProblemWords(_ problem: RetryProblem?, personal: Bool = false) -> (text: String?, detail: String?) {
        guard let problem else { return (nil, nil) }
        switch problem {
        case .said(let text, let detail):
            return (text, detail)
        case .words(let words):
            if let known = retryWords[words] ?? retryWordsStarting(words, personal: personal) { return (known, words) }
            let safe = ErrorWords.safeWords(words, fallback: retryFailed)
            //? fit as they are: the retry route's own words (and the hook's), kept as written
            return safe.detail == nil ? (words, nil) : (safe.text, safe.detail)
        }
    }

    /// "12 minutes ago", from an ISO timestamp; "" when it can't be read. Never in the future.
    public static func age(_ iso: String?, now: Int64) -> String {
        guard let iso, !iso.isEmpty, let then = AlbumTime.ms(iso) else { return "" }
        let seconds = Swift.max(0, JSMath.round(Double(now - then) / 1000))
        if seconds < 60 { return "just now" }
        let minutes = Int((seconds / 60).rounded(.down))
        if minutes < 60 { return "\(minutes) \(minutes == 1 ? "minute" : "minutes") ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) \(hours == 1 ? "hour" : "hours") ago" }
        let days = hours / 24
        return days == 1 ? "yesterday" : "\(days) days ago"
    }

    /// How a finished download ended, in words, from the server's `outcome` - `tell`: only whoever runs deadwax can put
    /// it right; `detail`: the job's own words, for them.
    public struct Outcome: Sendable, Equatable {
        public let text: String
        public let tone: RequestTone
        public let tell: Bool
        public let detail: String?
    }

    /// `outcomeWords`.
    public static func outcome(_ job: DownloadJob) -> Outcome {
        //? (logins on) what its filing gave those who asked, where the server says
        if let granted = PerPerson.grantWords(job) {
            return Outcome(text: granted.text, tone: granted.tone, tell: false, detail: granted.detail)
        }
        let error = job.error ?? ""
        switch job.outcome {
        case "filed":
            return Outcome(text: "In your library", tone: .plain, tell: false, detail: nil)
        case "already_there":
            return Outcome(text: "You already had it", tone: .plain, tell: false, detail: nil)
        case "partly_filed":
            return Outcome(text: "In your library - \(PerPerson.partlyWords(job.error))", tone: .warning, tell: false,
                           detail: error.isEmpty ? nil : error)
        case "interrupted":
            return Outcome(text: "Stopped while being added to your library", tone: .warning, tell: true,
                           detail: error.isEmpty ? nil : error)
        default:
            if error.isEmpty {
                return Outcome(text: "Downloaded, but not added to your library", tone: .warning, tell: true, detail: nil)
            }
            let why = ErrorWords.jobErrorWords(job.error)
            return Outcome(text: why.text, tone: .warning, tell: why.tell, detail: why.detail)
        }
    }

    /// (The redesign, R8's review - notes/ios.md "The redesign, slice R8: Requests") How a done download ended, in a
    /// chip's few words: the Mac's Progress column, 206 points across, where a warning's whole sentence ("Downloaded, but
    /// not added to your library") won't fit and its end, cut off, would be the part that mattered. What it means comes
    /// first - in the library, partly, not added, stopped - and `outcome`'s sentence is the row's help and what VoiceOver
    /// hears. Each mirrors `outcome` and PerPerson.grantWords: "their" exactly where they say "their".
    public static func chipWords(_ job: DownloadJob) -> String {
        //? (F4c) a replace settled: replaced, yours kept, or nothing replaced - never "In your library"
        if let replaces = job.replaces, let settled = ReplaceCopy.chip(replaces.state) { return settled }
        let theirs = job.mine == false
        switch job.outcome {
        case "filed":
            return theirs && job.library == "added" ? "In their library" : "In your library"
        case "already_there":
            if job.library == "added" { return theirs ? "Added to their library" : "Added to your library" }
            if job.library == "flagged" || job.library == "looked" { return "Not added" }
            return "You already had it"
        case "partly_filed":
            return theirs && job.library == "incomplete" ? "Partly in their library" : "Partly in your library"
        case "interrupted":
            return "Stopped"
        default:
            return "Not added"
        }
    }

    // MARK: (U2c) what a row says of its source and of what happened - notes/ios.md "Requests say what happened (U2c)"
    //
    // The app's own words here are statements, in sentence case and never titled (capitalization.md "What stays as it
    // is"); the server's sentences - a notice, a next source's lead and summary - are drawn as sent.

    /// The earlier line's start.
    public static let earlierLead = "Earlier:"

    /// A source refused as damaged, with why: "glassbeads (damaged: extra data after the end of 3 of 11 songs)".
    public static func damaged(_ name: String, because reason: String) -> String { "\(name) (damaged: \(reason))" }

    /// The earlier line (both apps): who it came from before, oldest first - "Earlier: glassbeads, blueberry_jam". A
    /// source refused as damaged carries why, but for the one the notice drawn on the same row is from (`noticeFrom`),
    /// which says so already: its name alone. Nil with no name, and when the line's only name is the notice's.
    public static func earlier(_ sources: [EarlierSource], noticeFrom: String?) -> String? {
        let named = sources.compactMap { (source: EarlierSource) -> (name: String, damaged: String?)? in
            let name = JSText.trim(source.username)
            return name.isEmpty ? nil : (name, said(source.damaged.map { JSText.trim($0) }))
        }
        guard !named.isEmpty else { return nil }
        let from = said(noticeFrom.map { JSText.trim($0) })
        //? the notice names its own source: a line that would say only that is left out
        if let from, named.allSatisfy({ $0.name == from }) { return nil }
        let each = named.map { (source: (name: String, damaged: String?)) -> String in
            guard let reason = source.damaged, source.name != from else { return source.name }
            return damaged(source.name, because: reason)
        }
        return "\(earlierLead) \(each.joined(separator: ", "))"
    }

    /// The time left (both apps), at the speed measured here - (size - bytes come) / speed, whole minutes rounded up,
    /// with no "about": "under a minute left", "6 min left", "1 hr 20 min left", "2 hr left". Nil unless the size is
    /// above 0, the bytes are known and the speed is above 0 - nothing is guessed.
    public static func timeLeft(size: Double?, bytes: Double?, speed: Double?) -> String? {
        guard let size, size.isFinite, size > 0, let bytes, bytes.isFinite, bytes >= 0,
              let speed, speed.isFinite, speed > 0 else { return nil }
        let seconds = Swift.max(0, size - bytes) / speed
        guard seconds.isFinite, seconds < 1e12 else { return nil }
        if seconds < 60 { return "under a minute left" }
        let minutes = Int((seconds / 60).rounded(.up))
        if minutes < 60 { return "\(minutes) min left" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) hr left" : "\(hours) hr \(rest) min left"
    }

    /// The notice as a row draws it: `text`, the server's sentence as sent - never titled - on a row still going or
    /// stopped; a done row is as it was, and one `noticeHidden` keeps off the row has none. `reason`: on a row needing
    /// attention whose notice is its error (`noticeIsError`), what its red reason line says, once - the web's
    /// noticeReason (main's 2.1.68): the notice where it is drawn (it says the error and more), else the error as sent,
    /// trimmed, its full stop kept - never through ErrorWords.jobErrorWords, which would hide a FLAC_HUNTER's damage.
    /// Nil for no notice at all.
    public static func notice(_ job: DownloadJob, section: RequestSection) -> (text: String?, reason: String?)? {
        guard let sent = job.notice, section != .done else { return nil }
        let text = JSText.trim(sent.text)
        guard !text.isEmpty else { return nil }
        let shown: String? = noticeHidden(sent, text: text) ? nil : text
        guard section == .attention, noticeIsError(sent, text: text, shown: shown != nil, error: job.error) else {
            return shown.map { (text: $0, reason: nil) }
        }
        return (shown, shown ?? JSText.trim(job.error ?? ""))
    }

    /// (U2c, second review - App Design's ruling, 2 Dec; James's to overrule) Whether a notice is the row's error -
    /// the web's requestsView.ts noticeIsError (main's 2.1.68, c5ad6a93), its rule exactly: it begins with the error's
    /// words (`beginsWithError`), and it is a damaged copy's - whose one wording kept off the row is the slskd one:
    /// "The copy from FLAC_HUNTER was damaged (…). slskd couldn't be reached to ask the next source; …" still says the
    /// damage, in its error's words - or it is drawn (`shown`). A notice of any other kind kept off the row leaves the
    /// error to jobErrorWords.
    static func noticeIsError(_ notice: DownloadNotice, text: String, shown: Bool, error: String?) -> Bool {
        guard beginsWithError(text, error: error) else { return false }
        return madeForListeners(notice) || shown
    }

    /// (U2c, after review - App Design's ruling 1, 2 Dec; James's to overrule) Whether a notice is kept off the row -
    /// the web's requestsView.ts noticeText (2.1.67), its rule exactly. A damaged copy's - the one kind deadwax sends -
    /// is drawn as sent unless, its `from` and then its `to` name taken out of it, it names slskd (the word, in any
    /// case): "… slskd couldn't be reached to ask the next source; it asks again shortly." is the event log's, and the
    /// row's red reason says the damage, the error as sent (`noticeIsError`). Nothing else of ErrorWords.plumbing is
    /// asked of it: a peer named FLAC_HUNTER or SoundError, or a song called "Trial and Error" in the comparison, is
    /// the server's own sentence, a listener's words. A notice of any other kind is held to ErrorWords.safeWords, as
    /// every server sentence is.
    static func noticeHidden(_ notice: DownloadNotice, text: String) -> Bool {
        guard madeForListeners(notice) else { return ErrorWords.safeWords(text, fallback: "").text.isEmpty }
        //? the names out first (the web's split(name).join('')): a peer whose own name has slskd in it is still drawn
        let names = [notice.from, notice.to].compactMap { $0 }.filter { !$0.isEmpty }
        let rest = names.reduce(text) { (words: String, name: String) -> String in
            words.replacingOccurrences(of: name, with: "")
        }
        return slskdWord.test(rest)
    }

    /// requestsView.ts MADE_FOR_LISTENERS: a damaged copy's notice and (F4c) one refused as a replacement are the
    /// server's own sentences, made for a listener.
    static func madeForListeners(_ notice: DownloadNotice) -> Bool {
        notice.kind == "damaged" || notice.kind == "refused"
    }

    /// The word slskd, in any case (errorWords.ts PLUMBING's /\bslskd\b/i, its half).
    static let slskdWord = JSRegex(#"(?<![A-Za-z0-9_])[Ss][Ll][Ss][Kk][Dd](?![A-Za-z0-9_])"#)

    /// (U2c, after review - App Design's ruling 2, 2 Dec; James's to overrule) Whether a notice begins with the row's
    /// error - the web's requestsView.ts noticeIsError (2.1.67), its rule exactly: "The copy from glassbeads was
    /// damaged (…), and the sources asked next wouldn't send it; asking the next." begins with "The copy from
    /// glassbeads was damaged (…)." - the error trimmed, one final full stop dropped, and the notice (trimmed already)
    /// compared as sent, no case folded. An empty or missing error never makes a notice the error. A notice that is
    /// the error is one that begins with it.
    static func beginsWithError(_ text: String, error: String?) -> Bool {
        var words = JSText.trim(error ?? "")
        if words.hasSuffix(".") { words.removeLast() }
        guard !text.isEmpty, !words.isEmpty else { return false }
        return text.utf16.starts(with: words.utf16)
    }

    /// The next source as drawn: only where Another source is offered - the row's (`next` is set only beside
    /// `nextPeer`) and to someone who can Get (`gets`, Access `.request`), as the button is.
    public static func nextLine(_ row: RequestRow, gets: Bool) -> RequestRow.NextLine? {
        guard gets, row.nextPeer != nil else { return nil }
        return row.next
    }

    /// The badge's number: none at zero, and "99+" past 99.
    public static func badgeText(_ count: Int) -> String {
        guard count > 0 else { return "" }
        return count > 99 ? "99+" : String(count)
    }

    /// What VoiceOver hears for the Requests tab with its badge: "Requests, 2 arriving".
    public static func badgeLabel(_ tab: String, _ count: Int) -> String {
        count > 0 ? "\(tab), \(count) arriving" : tab
    }

    /// (U8e - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)") What the app's notice says once a download has
    /// been asked for from Choose a source - a card's Get or a pick made for you (U8e's fix round: never a Join, whose box
    /// has said "Joined - it's in your Requests.") - now that the album's page stays in front rather than Requests showing
    /// (James, 5 Dec: "Stay on the page"): "Dummy is on its way - it's in Requests". The web's words since 2.1.75,
    /// character for character (lib/requestsView.ts `gotWords`), an album with no title said without one.
    public static func gotten(_ album: String) -> String {
        let title = album.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "It's on its way - it's in Requests" : "\(title) is on its way - it's in Requests"
    }

    /// (U8e's fix round - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)") What the app's notice says once
    /// deadwax has refused a Get, or it failed (a 409, slskd's 502) - its row turned "didn't start": "Dummy didn't start -
    /// see Requests", the words App Design gives the web too. The album's title trimmed and never re-capitalized, as
    /// `gotten`'s; an album with no title said without one.
    public static func didntStart(_ album: String) -> String {
        let title = album.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "It didn't start - see Requests" : "\(title) didn't start - see Requests"
    }

    /// (U8e's fix round) Whether a Get's refusal is said by the notice, and in what words: `didntStart`, wherever the
    /// person is by then - but nil while Requests' root is in front (`watching` .requests), whose row says it already, and
    /// for a manual search's Get, which says no more than its row, as it always has.
    public static func refusalSaid(_ album: String, manual: Bool, watching: Watching) -> String? {
        manual || watching == .requests ? nil : didntStart(album)
    }

    /// "2nd", "3rd", "11th", "21st".
    public static func ordinal(_ count: Int) -> String {
        let tens = count % 100
        let suffix: String
        if tens >= 11 && tens <= 13 { suffix = "th" }
        else if count % 10 == 1 { suffix = "st" }
        else if count % 10 == 2 { suffix = "nd" }
        else if count % 10 == 3 { suffix = "rd" }
        else { suffix = "th" }
        return "\(count)\(suffix)"
    }

    /// A rate as the web writes it (lib/format.ts formatSpeed): "512 KB/s", "1.8 MB/s"; "unknown" for none.
    public static func speed(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond, bytesPerSecond != 0, !bytesPerSecond.isNaN else { return "unknown" }
        let kb = bytesPerSecond / 1024
        if kb < 1024 { return "\(webNumber(JSMath.round(kb))) KB/s" }
        return "\(jsFixed(kb / 1024, 1)) MB/s"
    }

    /// A whole number as JavaScript writes it in a template.
    static func webNumber(_ value: Double) -> String {
        if value == 0 { return "0" }
        if value.rounded() == value, abs(value) < 1e15 { return String(Int64(value)) }
        return WebText.number(value)
    }

    /// Which heading a job goes under.
    public static func section(_ job: DownloadJob) -> RequestSection {
        //? (F4c) a download that replaces a copy: by where the replace stands, once it is past coming
        if let replaces = job.replaces, let replacing = ReplaceCopy.section(replaces.state) { return replacing }
        if job.status == "downloading" || job.status == "organizing" { return .downloading }
        //? bytes moving before the poller has moved it on from queued
        if job.status == "queued" { return (job.progress ?? 0) > 0 ? .downloading : .waiting }
        if retryable.contains(job.status) { return .attention }
        //? (logins on) downloaded, and nothing of it could be filed: it needs a look
        if job.outcome == "not_filed" { return .attention }
        return .done
    }

    static let retryable: Set<String> = ["failed", "cancelled"]
    /// The endings whose album is in the library: a Done row of one opens it...
    static let inTheLibrary: Set<String> = ["filed", "partly_filed", "already_there"]
    /// ...and the ones this download filed, which its ▶ plays.
    static let filed: Set<String> = ["filed", "partly_filed"]

    /// JS's `||` on a string: an empty one is none.
    static func said(_ text: String?) -> String? {
        guard let text, !text.isEmpty else { return nil }
        return text
    }

    static func who(_ artist: String, _ username: String?, _ more: String?...) -> String {
        ([artist, said(username).map { "from \($0)" } ?? ""] + more.map { $0 ?? "" })
            .filter { !$0.isEmpty }
            .joined(separator: " \u{00B7} ")
    }

    static func tryText(_ job: DownloadJob) -> String? {
        guard let attempt = job.attempt, attempt > 1 else { return nil }
        return "\(ordinal(attempt)) try"
    }

    static func titleOf(_ album: String?, _ edition: String?) -> String {
        "\(said(album) ?? "Unknown album")\(said(edition).map { " \u{00B7} \($0)" } ?? "")"
    }

    static func files(_ done: Int, _ total: Int) -> String {
        "\(done) of \(total) \(total == 1 ? "file" : "files")"
    }

    static func updatedAt(_ job: DownloadJob?) -> Int64 {
        AlbumTime.ms(job?.updatedAt) ?? 0
    }

    static func jobRow(_ job: DownloadJob, _ input: RequestsInput, now: Int64) -> RequestRow {
        let section = self.section(job)
        let manual = job.manual == true
        //? (manual search, A2) once filed, what its tags called it - which may not be the words typed
        let filedAs = manual ? ManualSearch.filedAs(job) : nil
        let album = filedAs?.album ?? job.album
        //? (manual search) "OK Computer · manual search": no pressing, so no edition - the words say where it came from
        var row = RequestRow(key: RequestRow.key(job: job.id), jobId: job.id, section: section,
                             title: titleOf(album, manual ? ManualSearch.mark : job.edition),
                             artist: filedAs.flatMap { $0.artist.isEmpty ? nil : $0.artist } ?? job.artist ?? "",
                             album: album ?? "")
        row.manual = manual
        row.cover = said(job.releaseMbid)
        //? (R8) who it comes from, and its rate as measured - the very one the data line says
        row.from = said(job.username)
        let measured = input.speeds[job.id]
        row.speed = (measured ?? 0) != 0 ? measured : nil
        row.askedBy = PerPerson.askedByText(mine: job.mine, shared: job.shared, requestedBy: job.requestedBy)
        row.cancelWords = PerPerson.cancelWords(mine: job.mine, shared: job.shared, requestedBy: job.requestedBy)
        row.tries = tryText(job)
        //? (F4c) a download that replaces a copy - nil for any other, and every line below is as it was
        let replace = ReplaceCopy.row(job, answering: input.answering[job.id]?.answer)
        row.replace = replace
        let cancelling = input.cancelling.contains(job.id)
        //? a cancel that only withdraws your request says so while it is out
        let going = row.cancelWords.leaves ? "leaving\u{2026}" : "cancelling\u{2026}"
        let done = job.filesDone ?? 0
        let total = job.filesTotal ?? 0

        switch section {
        case .downloading where replace?.state == ReplaceState.checking || replace?.state == ReplaceState.replacing:
            //? (F4c) downloaded, and being checked or put in place: nothing in slskd is left to cancel, and the server
            //? refuses one (409) - so no ✕. Arriving only while the badge's own count has it (organizing)
            let checking = replace?.state == ReplaceState.checking
            let doing = checking ? ReplaceCopy.checking : ReplaceCopy.replacing
            row.line = who(row.artist, job.username, tryText(job))
            row.progress = 100
            row.data = "\(files(done, total)) \u{00B7} \(doing)"
            row.progressWords = row.data
            row.progressLeft = doing
            row.brief = checking ? ReplaceCopy.checkingBrief : ReplaceCopy.replacingBrief
            row.arriving = job.isActive
        case .downloading:
            let organizing = job.status == "organizing"
            let speed = input.speeds[job.id]
            row.line = who(row.artist, job.username, tryText(job))
            row.progress = organizing ? 100 : JSMath.min(100, JSMath.max(0, job.progress ?? 0))
            if cancelling {
                row.data = going
                row.progressWords = going
            } else if organizing {
                row.data = "\(files(done, total)) \u{00B7} adding to your library\u{2026}"
                row.progressWords = row.data
            } else {
                let failed = (job.filesFailed ?? 0) != 0 ? "\(job.filesFailed ?? 0) failed" : nil
                let rate = (speed ?? 0) != 0 ? self.speed(speed) : nil
                row.data = [files(done, total), failed, rate].compactMap { $0 }.joined(separator: " \u{00B7} ")
                row.progressWords = [files(done, total), failed].compactMap { $0 }.joined(separator: " \u{00B7} ")
                //? (U2c) the time left, at the very speed the data line says - only while bytes move, never while it is
                //? filed or cancelled; the web's data line is as it was (the vectors), the phone adds it (dataLine).
                //? (after review - App Design's ruling 3) none once files failed: they never come, so the count would
                //? never reach its end - a guess, and nothing is guessed
                row.timeLeft = (job.filesFailed ?? 0) > 0
                    ? nil : timeLeft(size: job.totalSize, bytes: job.bytesTransferred, speed: speed)
                row.progressLeft = row.timeLeft.map {
                    ["\(done) of \(total)", failed, $0].compactMap { $0 }.joined(separator: " \u{00B7} ")
                }
            }
            row.brief = cancelling ? going : organizing ? "adding\u{2026}" : "\(done) of \(total)"
            //? nothing in slskd is left to cancel once it is being filed, and the filing can't be stopped
            row.cancel = organizing ? nil : cancelling ? .cancelling : .ready
            row.dimmed = cancelling
            row.arriving = !cancelling
        case .waiting:
            let place = job.queuePosition
            let state = cancelling ? going : place.map { "\(ordinal($0)) in their queue" } ?? "starting"
            //? files the peer already refused while the rest wait in its queue, said now, in amber
            let failed = !cancelling && (job.filesFailed ?? 0) != 0 ? "\(job.filesFailed ?? 0) failed" : nil
            row.line = who(row.artist, job.username, state, failed, tryText(job))
            row.progressWords = [state, failed].compactMap { $0 }.joined(separator: " \u{00B7} ")
            if failed != nil { row.lineTone = .warning }
            row.brief = cancelling ? going : place.map { "\(ordinal($0)) in line" } ?? "starting"
            row.cancel = cancelling ? .cancelling : .ready
            row.dimmed = cancelling
            row.arriving = !cancelling
        case .attention:
            let retrying = input.retrying.contains(job.id)
            let same = retrying && input.retryingSame.contains(job.id)
            let left = job.alternativesLeft ?? 0
            row.line = who(row.artist, job.username, tryText(job))
            let why = ErrorWords.jobErrorWords(job.error)
            row.reason = said(why.text) ?? (job.status == "cancelled" ? "Cancelled" : "It stopped without saying why")
            row.reasonTell = why.tell
            row.reasonDetail = why.detail
            let retried = retryProblemWords(input.retryProblems[job.id], personal: input.personal)
            row.problem = retried.text
            row.problemDetail = retried.detail
            if let replace {
                //? (F4c) a download that replaces a copy: its ways on are the answers the server lists, never an ordinary
                //? next source - and Same source again only where it stopped as any download does, never for a copy the
                //? check refused. What it says instead of a failure's reason is `replaceSays`, once the notice is known
                row.askAgain = replace.same ? RequestRow.AskAgain(label: same ? tryingSame : sameSource) : nil
                row.busy = retrying || replace.answering != nil
                row.brief = row.busy ? "retrying\u{2026}" : ""
                row.arriving = retrying
                break
            }
            row.nextPeer = left > 0
                ? RequestRow.NextPeer(left: left, primary: false, label: retrying && !same ? tryingAnother : anotherSource(left))
                : nil
            //? (U2c) the source Another source would take, as deadwax describes it - only beside the button
            if row.nextPeer != nil, let upcoming = job.nextSource {
                let lead = said(JSText.trim(upcoming.lead))
                let summary = said(JSText.trim(upcoming.summary))
                if lead != nil || summary != nil { row.next = RequestRow.NextLine(lead: lead, summary: summary) }
            }
            //? the same peer again is for a download that stopped - not one filing couldn't use (not_filed)
            row.askAgain = job.outcome == "not_filed" ? nil : RequestRow.AskAgain(label: same ? tryingSame : sameSource)
            row.busy = retrying
            row.brief = retrying ? "retrying\u{2026}" : ""
            row.arriving = retrying
        case .done:
            //? (F4c) replaced, kept, or ended with nothing replaced: the server's sentence, never "In your library"
            let outcome: Outcome
            if let replace { outcome = settled(replace) } else { outcome = self.outcome(job) }
            let age = self.age(job.updatedAt, now: now)
            row.line = age.isEmpty ? outcome.text : "\(outcome.text) \u{00B7} \(age)"
            row.lineTone = outcome.tone
            //? (R8) the line's two halves, apart: the Mac draws how it ended as a chip, and how long ago beside it
            row.progressWords = outcome.text
            row.chip = chipWords(job)
            row.when = age.isEmpty ? nil : age
            row.reasonTell = outcome.tell
            row.reasonDetail = outcome.detail
            row.progress = 100
            //? the album it brought, where the library has it: the row opens it, and plays what was filed
            let release = JSText.trim(job.releaseMbid ?? "")
            //? (F4c) a replace that ended with nothing replaced, or kept, brought nothing: the row opens no album
            let brought = replace == nil || replace?.state == ReplaceState.replaced
            if let ending = job.outcome, inTheLibrary.contains(ending), brought {
                //? (manual search, A2) one with no release id opens by its job - once deadwax says what it was filed as
                //? (2.1.40), so an older server, which can't be asked by job, is never asked
                if !release.isEmpty {
                    row.opens = .release(release)
                } else if filedAs != nil {
                    row.opens = .job(job.id)
                }
                row.plays = row.opens != nil && filed.contains(ending)
            }
            //? (manual search) what this download filed went by its files' own tags: said under the row
            row.ownTags = manual && job.outcome.map { filed.contains($0) } == true
        }
        //? (U2c) what a row still going or stopped says of its source and of what happened; a done row is as it was
        if section != .done {
            row.quality = said(JSText.trim(job.quality?.words ?? ""))
            if let size = job.totalSize, size.isFinite, size > 0 { row.size = said(Sources.size(size)) }
            if let notice = self.notice(job, section: section) {
                row.notice = notice.text
                if let reason = notice.reason {
                    //? (after review) it says the error and more: only it is drawn, as sent, where the reason goes -
                    //? (second review) or, kept off the row, the error is, as sent: nothing to tell, nothing folded
                    row.noticeIsReason = notice.text != nil
                    row.reason = reason
                    row.reasonTell = false
                    row.reasonDetail = nil
                }
            }
            if section == .attention, let replace { replaceSays(replace, on: &row) }
            row.earlier = earlier(job.earlierSources ?? [], noticeFrom: row.notice != nil ? job.notice?.from : nil)
        }
        return row
    }

    /// (F4c - requestsView.ts jobRow's replace branch) What a replace's row under Needs attention says of why it is there.
    /// A copy that waits (held, paused, stopped) has its own sentence as the row's words (`ReplaceRow.waiting`), not a
    /// failure's reason; a copy refused at this source has it as the reason, as sent - and a notice that says the same is
    /// said once. The reason is then in the notice's place (`noticeIsReason`), which both apps draw whole, in red.
    static func replaceSays(_ replace: ReplaceRow, on row: inout RequestRow) {
        //? the web's row has no notice where it is the error: the reason said it, and is about to be the replace's
        let notice = row.noticeIsReason ? nil : row.notice
        if replace.state.waits {
            row.notice = notice
            row.noticeIsReason = false
            row.reason = nil
        } else if let words = replace.words {
            let repeats = notice.map { (said: String) -> Bool in
                said == words || words.utf16.starts(with: (said.hasSuffix(".") ? String(said.dropLast()) : said).utf16)
            }
            row.reason = words
            row.noticeIsReason = repeats != false
            row.notice = row.noticeIsReason ? words : notice
        } else {
            return
        }
        row.reasonTell = false
        row.reasonDetail = nil
    }

    /// (F4c) How a replace ended, as a done row says it: the server's sentence, its last full stop dropped, as the age
    /// follows it - or, with none, by its state. The plan's own words for whoever runs deadwax.
    static func settled(_ replace: ReplaceRow) -> Outcome {
        var text = replace.words ?? ReplaceCopy.doneFallback(replace.state) ?? ""
        if text.hasSuffix(".") { text.removeLast() }
        return Outcome(text: text, tone: ReplaceCopy.tone(replace.state), tell: false, detail: replace.detail)
    }

    static func pendingRow(_ pending: PendingDownload, personal: Bool) -> RequestRow {
        let refused = pending.error != nil
        let manual = pending.manual == true
        var row = RequestRow(key: pending.key, jobId: nil, section: refused ? .attention : .waiting,
                             title: titleOf(pending.album, manual ? ManualSearch.mark : nil), artist: pending.artist,
                             album: pending.album)
        row.manual = manual
        row.from = said(pending.username)
        if pending.replaces == true {
            //? (F4c) what it is for, said from the tap and kept where it didn't start
            row.replace = ReplaceRow(state: refused ? .failed : .coming, peer: pending.username,
                                     note: ReplaceCopy.toReplace, buttons: [], same: false)
        }
        if pending.mayHaveStarted {
            //? the phone's own: no answer, not a refusal - so not said as one (RequestOverlays.gaveUp)
            row.line = who(row.artist, pending.username, RequestWords.noAnswer)
            row.reason = RequestWords.mayHaveStarted
            return row
        }
        if let error = pending.error {
            row.line = who(row.artist, pending.username, "didn't start")
            //? /enqueue's 409 is already_have's words, said as a retry's refusal is, the route's own kept
            let known = error.isEmpty ? nil : retryWordsStarting(error, personal: personal)
            row.reason = known ?? (said(error) ?? retryFailed)
            row.reasonDetail = known != nil ? error : pending.detail
            return row
        }
        row.line = who(row.artist, pending.username, "starting\u{2026}")
        row.progressWords = "starting\u{2026}"
        row.brief = "starting\u{2026}"
        row.arriving = true
        return row
    }
}
