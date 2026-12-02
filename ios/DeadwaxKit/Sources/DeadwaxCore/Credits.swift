import Foundation

// A song's credits - who played what on it - in the app's Info (credits, slice C2, 27 Nov; deadwax-plans/credits.md,
// notes/ios.md "Credits on Info, slice C2 (27 Nov)"): the answer of `GET /deadwax/credits/song/{song_id}`
// (src/routes/credits.py, slice C1) read as the server sends it, the words each level is said in, what the phone shows
// at first and what its "N more credits" opens, what the Mac's box holds, and when an answer is kept and drawn.
// Everything here is pure: CreditsModel (ios/App/Info) asks and keeps, the views draw.

// MARK: - the answer

/// The route's answer (src/credits.py answer() and empty()): `{level, year, dated, others_credited, performers, written,
/// production, recorded, source_url}`, every key always sent. Read leniently: a list's unreadable entries are left out,
/// a name that is only white space is no credit, an id that isn't MusicBrainz's shape is none (the row then goes
/// nowhere), and the link is only an https address on musicbrainz.org itself (CreditsLink). A level this app doesn't
/// know is no answer at all - it is asked again on the next open, as a failure is - so a newer server's level is never
/// drawn as another's.
public struct SongCredits: Decodable, Sendable, Equatable {
    /// The levels (src/credits.py LEVELS), in the order the server tries them: the song's own credits, the album's,
    /// the band's line-up standing in, nothing, no release to look up, and MusicBrainz not answering in time.
    public enum Level: String, Sendable, CaseIterable {
        case song, album, band, none, unmatched, unavailable
    }

    public let level: Level
    /// The album's year (its original year), for "The band in 1980".
    public let year: Int?
    /// For "band" alone: whether the line-up was measured against dates (false: no member's time in the band is
    /// dated). Null for every other level.
    public let dated: Bool?
    /// Whether other songs on the release have performer credits (credits.md's ruling 3).
    public let othersCredited: Bool
    public let performers: [CreditPerformer]
    /// "Written by", or "Music by" and "Words by" - each a line of names.
    public let written: [CreditJob]
    /// Producer, engineers, mix, then mastering, in the server's order.
    public let production: [CreditJob]
    /// When it was recorded, from the performers' credits - "April to May 1980".
    public let recorded: CreditsRecorded?
    /// The release's page on MusicBrainz (the band's, for "band") - only an https address on musicbrainz.org.
    public let sourceURL: String?

    enum CodingKeys: String, CodingKey {
        case level, year, dated, performers, written, production, recorded
        case othersCredited = "others_credited"
        case sourceURL = "source_url"
    }

    /// A level the app doesn't know (or none): no answer.
    struct UnknownLevel: Error {}

    public init(level: Level, year: Int? = nil, dated: Bool? = nil, othersCredited: Bool = false,
                performers: [CreditPerformer] = [], written: [CreditJob] = [], production: [CreditJob] = [],
                recorded: CreditsRecorded? = nil, sourceURL: String? = nil) {
        self.level = level
        self.year = year
        self.dated = dated
        self.othersCredited = othersCredited
        self.performers = performers
        self.written = written
        self.production = production
        self.recorded = recorded
        self.sourceURL = CreditsLink.checked(sourceURL)
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        guard let said = fields.looseField(String.self, .level), let level = Level(rawValue: said) else {
            throw UnknownLevel()
        }
        self.init(level: level,
                  year: fields.looseField(Int.self, .year),
                  dated: fields.looseField(Bool.self, .dated),
                  othersCredited: fields.looseField(Bool.self, .othersCredited) ?? false,
                  performers: fields.looseList(CreditPerformer.self, .performers) ?? [],
                  written: fields.looseList(CreditJob.self, .written) ?? [],
                  production: fields.looseList(CreditJob.self, .production) ?? [],
                  recorded: fields.looseField(CreditsRecorded.self, .recorded),
                  sourceURL: fields.looseField(String.self, .sourceURL))
    }
}

/// One person on the song (`{id, name, did, joined, left}`): their MusicBrainz id (nil: no page to go to), the artist's
/// name, what they did - "lead vocals", "guitar (solo)" - and, for a band's member, the year they joined or left where
/// it falls in the album's own year and can't be ordered against it.
public struct CreditPerformer: Decodable, Sendable, Equatable, Hashable {
    public let id: String?
    public let name: String
    public let did: [String]
    public let joined: Int?
    public let left: Int?

    enum CodingKeys: String, CodingKey {
        case id, name, did, joined, left
    }

    public init(id: String? = nil, name: String, did: [String] = [], joined: Int? = nil, left: Int? = nil) {
        self.id = MBID.of(id)
        self.name = name
        self.did = did
        self.joined = joined
        self.left = left
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        guard let name = CreditsText.name(fields.looseField(String.self, .name)) else { throw CreditsText.Nameless() }
        self.init(id: fields.looseField(String.self, .id), name: name,
                  did: (fields.looseList(String.self, .did) ?? []).compactMap(CreditsText.name),
                  joined: fields.looseField(Int.self, .joined), left: fields.looseField(Int.self, .left))
    }
}

/// A job and its people (`{job, people}`): "Written by", "Producer", "Assistant engineer"… A job with nobody is none.
public struct CreditJob: Decodable, Sendable, Equatable, Hashable {
    public let job: String
    public let people: [CreditPerson]

    enum CodingKeys: String, CodingKey {
        case job, people
    }

    public init(job: String, people: [CreditPerson]) {
        self.job = job
        self.people = people
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let people = fields.looseList(CreditPerson.self, .people) ?? []
        guard let job = CreditsText.name(fields.looseField(String.self, .job)), !people.isEmpty else {
            throw CreditsText.Nameless()
        }
        self.init(job: job, people: people)
    }
}

/// A person in a job (`{id, name}`).
public struct CreditPerson: Decodable, Sendable, Equatable, Hashable {
    public let id: String?
    public let name: String

    enum CodingKeys: String, CodingKey {
        case id, name
    }

    public init(id: String? = nil, name: String) {
        self.id = MBID.of(id)
        self.name = name
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        guard let name = CreditsText.name(fields.looseField(String.self, .name)) else { throw CreditsText.Nameless() }
        self.init(id: fields.looseField(String.self, .id), name: name)
    }
}

/// When the performers' credits say it was recorded (`{begin, end, words}`) - the Mac's Recorded row is `words`.
public struct CreditsRecorded: Decodable, Sendable, Equatable, Hashable {
    public let begin: String?
    public let end: String?
    public let words: String?

    enum CodingKeys: String, CodingKey {
        case begin, end, words
    }

    public init(begin: String? = nil, end: String? = nil, words: String? = nil) {
        self.begin = begin
        self.end = end
        self.words = CreditsText.name(words)
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        self.init(begin: fields.looseField(String.self, .begin), end: fields.looseField(String.self, .end),
                  words: fields.looseField(String.self, .words))
    }
}

/// The answer's words, read: trimmed, and none when nothing is left.
enum CreditsText {
    struct Nameless: Error {}

    static func name(_ text: String?) -> String? {
        let trimmed = JSText.trim(text ?? "")
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// "Add them on MusicBrainz"'s address: the answer's `source_url` only when it is an https address on musicbrainz.org
/// itself - no name or password before the host, the host written plainly - else none, and no link is drawn. It opens
/// beside the app (openURL), never inside it.
public enum CreditsLink {
    public static func checked(_ link: String?) -> String? {
        guard let text = link, text.hasPrefix("https://"),
              let parts = URLComponents(string: text), parts.user == nil, parts.password == nil,
              let written = parts.percentEncodedHost, !written.contains("%") else { return nil }
        return written.lowercased() == "musicbrainz.org" ? text : nil
    }

    public static func url(_ link: String?) -> URL? {
        checked(link).flatMap { URL(string: $0) }
    }
}

// MARK: - the words

/// Every word the credits are said in - credits.md's four cases and its rulings, word for word.
public enum CreditsWords {
    /// The group's legend with nothing to say whose the credits are - and the Mac's box, always.
    public static let credits = "Credits"
    /// The phone's legends: case 1, case 2, case 3 (dated, then undated).
    public static let onThisSong = "Credits · on this song"
    public static let onTheAlbum = "Credits · on the album"
    public static func bandIn(_ year: Int) -> String { "The band in \(year)" }
    public static let bandsMembers = "The band's members"
    /// The Mac's small heads inside its box: whose the performers are, then Written by (the job's own words) and
    /// Production.
    public static let songsOwn = "On this song"
    public static let albumsOwn = "On the album"
    public static let production = "Production"
    /// The phone's one line of production.
    public static let producedBy = "Produced by"
    /// The Mac's Recorded row, only when the performers' credits are dated.
    public static let recorded = "Recorded"
    /// The job the phone's Produced by line is.
    static let producer = "Producer"

    /// The notes under each case.
    public static let fromMusicBrainz = "From MusicBrainz"
    public static let albumWide = "MusicBrainz lists these for the whole album, not song by song."
    public static let bandForTheAlbum = "MusicBrainz has no credits for this album. These were the band's members that "
        + "year; others may have played."
    public static let bandForTheSong = "MusicBrainz has no credits for this song. These were the band's members that "
        + "year; others may have played."
    /// Case 3 undated - App Design's ruling (1 Dec), word for word: its one note, under "The band's members".
    public static let bandUndated = "MusicBrainz has no credits for this album, and doesn't say when each member was in "
        + "the band. Everyone listed has been a member at some time; not all of them will have played on this."
    public static let nothingOnTheAlbum = "MusicBrainz has no credits for this album yet."
    public static let nothingOnTheSong = "MusicBrainz has no credits for this song yet, though it has them for other "
        + "songs on this album."
    public static let unmatched = "This album isn't matched to a release, so its credits can't be looked up."
    public static let unavailable = "Credits couldn't be looked up just now."
    /// While the answer is on its way (as Lyrics says "Loading lyrics").
    public static let loading = "Loading credits"

    /// The ways on.
    public static let addThem = "Add them on MusicBrainz"
    public static let chooseRelease = "Choose a release in Edit album"

    /// The phone's "N more credits": the people in production's other jobs.
    public static func more(_ count: Int) -> String {
        count == 1 ? "1 more credit" : "\(count) more credits"
    }

    /// A band member's year, after what they play (ruling 2): "lead vocals · joined 1980", "drums · left 1980".
    public static func joined(_ year: Int) -> String { "joined \(year)" }
    public static func left(_ year: Int) -> String { "left \(year)" }

    /// What VoiceOver says of a performer's row: "Brian Johnson, lead vocals".
    public static func spoken(_ row: CreditsRow) -> String {
        row.did.isEmpty ? row.name : "\(row.name), \(row.did)"
    }
}

/// A song's Info opened from a song row's menu on an album page ("Song info", beside the album's own "Album info").
public enum SongInfoWords {
    public static let songInfo = "Song info"
    public static let symbol = "info.circle"
}

// MARK: - what is drawn

/// One performer as drawn: the person, what they did (their credits joined with commas, then the year they joined or
/// left), and the id their row goes to (nil: a row that goes nowhere).
public struct CreditsRow: Sendable, Equatable, Hashable {
    public let id: String?
    public let name: String
    public let did: String

    public init(id: String?, name: String, did: String) {
        self.id = id
        self.name = name
        self.did = did
    }

    public init(_ performer: CreditPerformer) {
        var parts = performer.did.isEmpty ? [] : [performer.did.joined(separator: ", ")]
        if let year = performer.joined { parts.append(CreditsWords.joined(year)) }
        if let year = performer.left { parts.append(CreditsWords.left(year)) }
        self.init(id: performer.id, name: performer.name, did: parts.joined(separator: " · "))
    }
}

/// A line of names under a job - "Written by: Brian Johnson, Angus Young, Malcolm Young".
public struct CreditsLine: Sendable, Equatable, Hashable {
    public let label: String
    public let names: String

    public init(label: String, names: String) {
        self.label = label
        self.names = names
    }

    init(_ job: CreditJob, label: String? = nil) {
        self.init(label: label ?? job.job, names: job.people.map(\.name).joined(separator: ", "))
    }
}

/// The way on under a case with nothing to show: MusicBrainz's page for the release, beside the app (case 4a and the
/// song with nothing of its own), or Edit album, for someone who may edit (case 4b).
public enum CreditsAction: Sendable, Equatable {
    case add(URL)
    case chooseRelease

    public var words: String {
        switch self {
        case .add: return CreditsWords.addThem
        case .chooseRelease: return CreditsWords.chooseRelease
        }
    }

    /// The page "Add them on MusicBrainz" opens beside the app - CreditsLink's, made only from the answer's
    /// `source_url` (CreditsBlock.action); nil for Edit album.
    public var page: URL? {
        if case .add(let page) = self { return page }
        return nil
    }
}

/// The credits as each device draws them (credits.md "What is shown" and "Where").
public enum CreditsBlock {
    /// The phone's group (iInfo): its legend; the performers, every one; then a line each - Written by (or Music by and
    /// Words by), Produced by - and, once "N more credits" is opened, the rest of production after them (the engineers,
    /// mix and mastering, as the server orders them); the note; "N more credits" while it is shut and something is
    /// held back; and the way on, for a case with nothing.
    public struct Phone: Sendable, Equatable {
        public let legend: String
        public let performers: [CreditsRow]
        public let lines: [CreditsLine]
        public let note: String
        public let more: String?
        public let action: CreditsAction?
    }

    /// The Mac's box (MacInfoSong): "Credits", and nothing folded away - the performers under whose they are ("On this
    /// song", "On the album", "The band in 1980"), each writing line under its job's own head ("Written by"),
    /// Production's jobs as facts with Recorded last when the performers' credits are dated; the note; the way on.
    public struct Mac: Sendable, Equatable {
        public let legend: String
        public let head: String?
        public let performers: [CreditsRow]
        public let written: [CreditsLine]
        public let production: [CreditsLine]
        public let recorded: String?
        public let note: String
        public let action: CreditsAction?
    }

    /// What the phone draws for `state` - nil for none (deadwax out of reach with nothing kept). `canEdit`: the person
    /// may edit the album (Managing.albumEdit) - the only one offered "Choose a release in Edit album". `opened`: "N
    /// more credits" was tapped, and the rest is shown in place.
    public static func phone(_ state: CreditsAsk.State, canEdit: Bool, opened: Bool) -> Phone? {
        switch state {
        case .offline:
            return nil
        case .asking:
            return Phone(legend: CreditsWords.credits, performers: [], lines: [], note: CreditsWords.loading, more: nil,
                         action: nil)
        case .failed:
            return Phone(legend: CreditsWords.credits, performers: [], lines: [], note: CreditsWords.unavailable,
                         more: nil, action: nil)
        case .answered(let credits):
            let (shown, held) = phoneProduction(credits.production)
            let lines = credits.written.map { CreditsLine($0) } + shown + (opened ? held.map { CreditsLine($0) } : [])
            let heldCount = held.reduce(0) { $0 + $1.people.count }
            return Phone(legend: legend(credits), performers: credits.performers.map(CreditsRow.init), lines: lines,
                         note: note(credits), more: opened || heldCount == 0 ? nil : CreditsWords.more(heldCount),
                         action: action(credits, canEdit: canEdit))
        }
    }

    /// What the Mac draws for `state` - nil for none.
    public static func mac(_ state: CreditsAsk.State, canEdit: Bool) -> Mac? {
        switch state {
        case .offline:
            return nil
        case .asking, .failed:
            return Mac(legend: CreditsWords.credits, head: nil, performers: [], written: [], production: [],
                       recorded: nil, note: state == .asking ? CreditsWords.loading : CreditsWords.unavailable,
                       action: nil)
        case .answered(let credits):
            let performers = credits.performers.map(CreditsRow.init)
            let recorded = credits.performers.isEmpty ? nil : credits.recorded?.words
            return Mac(legend: CreditsWords.credits, head: performers.isEmpty ? nil : macHead(credits),
                       performers: performers, written: credits.written.map { CreditsLine($0) },
                       production: credits.production.map { CreditsLine($0) }, recorded: recorded,
                       note: note(credits), action: action(credits, canEdit: canEdit))
        }
    }

    /// (Info sorted, 2 Dec) Whether the credits give the song's writers: an answer with a writing line - Written by, or
    /// Music by and Words by - which both devices draw, whatever its level. Info's The song then leaves Navidrome's own
    /// Written by out (AboutFacts.songRows), so the writers are said once. Asked for and not answered, failed, or out of
    /// reach, they give none.
    public static func writes(_ state: CreditsAsk.State) -> Bool {
        guard case .answered(let credits) = state else { return false }
        return !credits.written.isEmpty
    }

    /// The phone's legend: whose the credits are - and case 3 never "on this song".
    static func legend(_ credits: SongCredits) -> String {
        switch credits.level {
        case .song: return CreditsWords.onThisSong
        case .album: return CreditsWords.onTheAlbum
        case .band: return band(credits)
        case .none, .unmatched, .unavailable: return CreditsWords.credits
        }
    }

    /// The Mac's head over the performers - the phone's legend's own words, inside its box.
    static func macHead(_ credits: SongCredits) -> String? {
        switch credits.level {
        case .song: return CreditsWords.songsOwn
        case .album: return CreditsWords.albumsOwn
        case .band: return band(credits)
        case .none, .unmatched, .unavailable: return nil
        }
    }

    /// Case 3's heading: the band and the album's year - "The band's members" where no member is dated, or the year
    /// isn't known.
    static func band(_ credits: SongCredits) -> String {
        guard credits.dated == true, let year = credits.year else { return CreditsWords.bandsMembers }
        return CreditsWords.bandIn(year)
    }

    /// The note under each case.
    static func note(_ credits: SongCredits) -> String {
        switch credits.level {
        case .song:
            return CreditsWords.fromMusicBrainz
        case .album:
            return CreditsWords.albumWide
        case .band:
            // undated (App Design's ruling, 1 Dec): its one note, whatever the album's other songs have
            if credits.dated != true { return CreditsWords.bandUndated }
            return credits.othersCredited ? CreditsWords.bandForTheSong : CreditsWords.bandForTheAlbum
        case .none:
            return credits.othersCredited ? CreditsWords.nothingOnTheSong : CreditsWords.nothingOnTheAlbum
        case .unmatched:
            return CreditsWords.unmatched
        case .unavailable:
            return CreditsWords.unavailable
        }
    }

    /// The way on: MusicBrainz's page with nothing to show, Edit album for an album with no release - for someone who
    /// may edit, and no one else.
    static func action(_ credits: SongCredits, canEdit: Bool) -> CreditsAction? {
        switch credits.level {
        case .none:
            return CreditsLink.url(credits.sourceURL).map(CreditsAction.add)
        case .unmatched:
            return canEdit ? .chooseRelease : nil
        case .song, .album, .band, .unavailable:
            return nil
        }
    }

    /// Production on the phone: the producer's line ("Produced by"), and the jobs "N more credits" holds back.
    static func phoneProduction(_ production: [CreditJob]) -> (shown: [CreditsLine], held: [CreditJob]) {
        let producer = production.first { $0.job == CreditsWords.producer }
        let shown = producer.map { [CreditsLine($0, label: CreditsWords.producedBy)] } ?? []
        return (shown, production.filter { $0.job != CreditsWords.producer })
    }
}

// MARK: - when it is asked, kept and drawn

/// When the credits are asked for, kept and drawn (C2's brief, 5): asked when Info shows a song; an answer kept per
/// song id for the app's run - but `unavailable` and a failure, which are asked again on the next open; and only the
/// newest ask's answer drawn, for the song Info shows, so a song changed mid-ask never shows the last one's credits.
public enum CreditsAsk {
    /// What the block shows for the song.
    public enum State: Sendable, Equatable {
        /// Asked, and not answered yet: the rest of Info draws meanwhile.
        case asking
        case answered(SongCredits)
        /// MusicBrainz didn't answer in time (`unavailable`), or the call failed.
        case failed
        /// deadwax out of reach, nothing kept: no block.
        case offline
    }

    /// Whether an answer is kept for the app's run: every level but `unavailable`, which is asked again next open.
    public static func keeps(_ answer: SongCredits) -> Bool {
        answer.level != .unavailable
    }

    /// What an answer draws as: `unavailable` and a failure (nil) as the failure's words.
    public static func state(of answer: SongCredits?) -> State {
        guard let answer, answer.level != .unavailable else { return .failed }
        return .answered(answer)
    }

    /// (C2's review) What the block draws for a song from Info's first frame: what this Info showed it (`shown`), else
    /// what is kept, else "Loading credits" - but never asking while deadwax is out of reach (`online` false): no block
    /// then, from the first frame, rather than "Loading credits" until the task begins.
    public static func drawn(shown: State?, kept: SongCredits?, online: Bool) -> State {
        if let shown, shown != .asking || online { return shown }
        if let kept { return .answered(kept) }
        return online ? .asking : .offline
    }

    /// The answers kept, by song id, for the app's run - the newest `most`, the oldest let go first - each with its
    /// song's album and that album's writes when it was asked (AppNavigation.albumWrites): (C2's review) an album
    /// written lets go of every answer kept for its songs, so an "isn't matched" note, or credits of the release before,
    /// never outlive a release chosen in Edit album.
    public struct Kept: Sendable, Equatable {
        public static let most = 512
        private var answers: [String: SongCredits] = [:]
        private var order: [String] = []
        /// Each kept answer's album, by song id.
        private var albums: [String: String] = [:]
        /// Each album's writes as last seen (`written`), by its id.
        private var writes: [String: Int] = [:]

        public init() {}

        public func answer(_ songID: String) -> SongCredits? { answers[songID] }

        public var count: Int { answers.count }

        /// `answer` kept for `songID` - never a failure (nil), never `unavailable` - with its album and that album's
        /// `writes` when it was asked: an answer asked before a write seen since is from before it, and isn't kept.
        public mutating func keep(_ songID: String, _ answer: SongCredits?, album: String? = nil, writes: Int = 0) {
            guard let answer, CreditsAsk.keeps(answer) else { return }
            if let album {
                guard (self.writes[album] ?? writes) == writes else { return }
                self.writes[album] = writes
                albums[songID] = album
            } else {
                albums[songID] = nil
            }
            if answers.updateValue(answer, forKey: songID) == nil { order.append(songID) }
            while order.count > Self.most {
                let gone = order.removeFirst()
                answers[gone] = nil
                albums[gone] = nil
            }
        }

        /// The album `album` has been written `writes` times now: every answer kept for its songs at another count
        /// let go.
        public mutating func written(album: String, writes: Int) {
            guard let seen = self.writes[album], seen != writes else { return }
            self.writes[album] = writes
            let gone = Set(albums.filter { $0.value == album }.keys)
            guard !gone.isEmpty else { return }
            for songID in gone {
                answers[songID] = nil
                albums[songID] = nil
            }
            order.removeAll { gone.contains($0) }
        }
    }

    /// One Info's block: the song it shows and what it shows of it, each ask numbered so only the newest lands.
    public struct Showing: Sendable, Equatable {
        public private(set) var songID: String?
        public private(set) var state: State?
        private var asks = 0

        public init() {}

        /// Info shows `songID` now: what is kept for it drawn at once, nothing asked (nil); out of reach, no block,
        /// nothing asked; else asking - the ask's number returned, which its answer must bring back.
        public mutating func show(_ songID: String, kept: SongCredits?, online: Bool) -> Int? {
            asks += 1
            self.songID = songID
            if let kept {
                state = .answered(kept)
                return nil
            }
            guard online else {
                state = .offline
                return nil
            }
            state = .asking
            return asks
        }

        /// The answer to ask `ask` for `songID` (nil: the call failed) - drawn only while that is the newest ask and
        /// the song shown; true when it was.
        @discardableResult
        public mutating func land(_ ask: Int, songID: String, _ answer: SongCredits?) -> Bool {
            guard ask == asks, songID == self.songID else { return false }
            state = CreditsAsk.state(of: answer)
            return true
        }

        /// What the block shows for `songID` - nil while it shows another song (or none).
        public func state(for songID: String) -> State? {
            songID == self.songID ? state : nil
        }
    }
}
