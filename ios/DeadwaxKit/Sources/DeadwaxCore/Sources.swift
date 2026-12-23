import Foundation

// The Sources sheet (Phase 6, slice 2 - notes/ios-specs/phase6-get-requests.md 2.10): what POST
// /deadwax/download/find_candidates answers, and the web's rules and words for it - ui/src/lib/candidates.ts (the
// filters, the sort, a card's facts and reasoning, every state's line, the announcement) and perPerson.ts's
// candidateQuality - ported to the character and held to them by Fixtures/get/get-vectors.json (GetVectorTests). What a
// card's Get sends is `EnqueueBody`: the folder, the release it was searched for, its quality, and up to ten runners-up
// as SHOWN (useCandidateSearch.ts, ported by hand - a hook the exporter can't compile).

/// A file of a folder found (`CandidateFile`): what slskd is asked for.
public struct CandidateFile: Codable, Sendable, Equatable, Hashable {
    public let filename: String
    public let size: Double

    public init(filename: String, size: Double) {
        self.filename = filename
        self.size = size
    }

    enum CodingKeys: String, CodingKey { case filename, size }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        filename = fields.looseField(String.self, .filename) ?? ""
        size = fields.looseField(Double.self, .size) ?? 0
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(filename, forKey: .filename)
        try GetRelease.encodeNumber(size, &fields, .size)
    }
}

/// A track of the pressing nothing in the folder was paired with (`MissingTrack`).
public struct MissingTrack: Decodable, Sendable, Equatable, Hashable {
    public let position: Int?
    public let disc: Int?
    public let title: String

    public init(position: Int? = nil, disc: Int? = nil, title: String = "") {
        self.position = position
        self.disc = disc
        self.title = title
    }

    enum CodingKeys: String, CodingKey { case position, disc, title }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        position = fields.looseField(Int.self, .position)
        disc = fields.looseField(Int.self, .disc)
        title = fields.looseField(String.self, .title) ?? ""
    }
}

/// One folder a peer shares that may be the pressing (`Candidate`, routes/download.py `_serialize_candidate`) - a source,
/// as the app says it.
public struct Candidate: Decodable, Sendable, Equatable, Identifiable {
    public let username: String
    public let directory: String
    public let directoryName: String
    /// 0-1.
    public let score: Double
    /// Each signal the score was judged on, 0-1 - one that couldn't be judged (null) is left out.
    public let signals: [String: Double]
    public let matchedTracks: Int
    public let expectedTracks: Int
    public let audioFileCount: Int
    public let detectedEditionTags: [String]
    /// The peer's folder for each disc, for a set shared one folder per disc.
    public let discFolders: [String]
    public let formats: [String]
    /// The peer's own average upload rate, bytes a second - never the download speed.
    public let uploadSpeed: Double
    /// What deadwax measured from this peer before, bytes a second.
    public let measuredSpeed: Double?
    public let measuredSamples: Double?
    public let queueLength: Double
    public let hasFreeSlot: Bool
    public let totalSize: Double
    public let bitrates: [Double]
    public let bitDepths: [Double]
    public let sampleRates: [Double]
    public let variableBitrate: Bool
    public let missingTracks: [MissingTrack]?
    public let missingCount: Int?
    public let audioExpected: Double?
    public let files: [CandidateFile]
    /// (F4c, server 3.0.12) Only on a Find for another copy: this peer is left out of the choice, and why - deadwax has
    /// sorted them last. Nil on every other Find, and from an older server.
    public let leftOut: LeftOutPerson?

    /// `candidateKey`: a peer's folder.
    public var id: String { Sources.key(self) }

    public init(username: String, directory: String = "", directoryName: String = "", score: Double,
                signals: [String: Double] = [:], matchedTracks: Int = 0, expectedTracks: Int = 0, audioFileCount: Int = 0,
                detectedEditionTags: [String] = [], discFolders: [String] = [], formats: [String] = [],
                uploadSpeed: Double = 0, measuredSpeed: Double? = nil, measuredSamples: Double? = nil,
                queueLength: Double = 0, hasFreeSlot: Bool = false, totalSize: Double = 0, bitrates: [Double] = [],
                bitDepths: [Double] = [], sampleRates: [Double] = [], variableBitrate: Bool = false,
                missingTracks: [MissingTrack]? = nil, missingCount: Int? = nil, audioExpected: Double? = nil,
                files: [CandidateFile] = [], leftOut: LeftOutPerson? = nil) {
        self.username = username
        self.directory = directory
        self.directoryName = directoryName
        self.score = score
        self.signals = signals
        self.matchedTracks = matchedTracks
        self.expectedTracks = expectedTracks
        self.audioFileCount = audioFileCount
        self.detectedEditionTags = detectedEditionTags
        self.discFolders = discFolders
        self.formats = formats
        self.uploadSpeed = uploadSpeed
        self.measuredSpeed = measuredSpeed
        self.measuredSamples = measuredSamples
        self.queueLength = queueLength
        self.hasFreeSlot = hasFreeSlot
        self.totalSize = totalSize
        self.bitrates = bitrates
        self.bitDepths = bitDepths
        self.sampleRates = sampleRates
        self.variableBitrate = variableBitrate
        self.missingTracks = missingTracks
        self.missingCount = missingCount
        self.audioExpected = audioExpected
        self.files = files
        self.leftOut = leftOut
    }

    /// This copy, its person left out of the search for `person`'s reason: everything else of it as it is.
    func leavingOut(_ person: LeftOutPerson) -> Candidate {
        Candidate(username: username, directory: directory, directoryName: directoryName, score: score, signals: signals,
                  matchedTracks: matchedTracks, expectedTracks: expectedTracks, audioFileCount: audioFileCount,
                  detectedEditionTags: detectedEditionTags, discFolders: discFolders, formats: formats,
                  uploadSpeed: uploadSpeed, measuredSpeed: measuredSpeed, measuredSamples: measuredSamples,
                  queueLength: queueLength, hasFreeSlot: hasFreeSlot, totalSize: totalSize, bitrates: bitrates,
                  bitDepths: bitDepths, sampleRates: sampleRates, variableBitrate: variableBitrate,
                  missingTracks: missingTracks, missingCount: missingCount, audioExpected: audioExpected, files: files,
                  leftOut: person)
    }

    enum CodingKeys: String, CodingKey {
        case username, directory, score, signals, formats, bitrates, files
        case directoryName = "directory_name"
        case matchedTracks = "matched_tracks"
        case expectedTracks = "expected_tracks"
        case audioFileCount = "audio_file_count"
        case detectedEditionTags = "detected_edition_tags"
        case discFolders = "disc_folders"
        case uploadSpeed = "upload_speed"
        case measuredSpeed = "measured_speed"
        case measuredSamples = "measured_samples"
        case queueLength = "queue_length"
        case hasFreeSlot = "has_free_slot"
        case totalSize = "total_size"
        case bitDepths = "bit_depths"
        case sampleRates = "sample_rates"
        case variableBitrate = "variable_bitrate"
        case missingTracks = "missing_tracks"
        case missingCount = "missing_count"
        case audioExpected = "audio_expected"
        case leftOut = "left_out"
    }

    /// The signals object, any keys: a number kept, anything else (null - not judged) left out.
    private struct Signals: Decodable {
        let values: [String: Double]

        struct Key: CodingKey {
            let stringValue: String
            init?(stringValue: String) { self.stringValue = stringValue }
            var intValue: Int? { nil }
            init?(intValue: Int) { nil }
        }

        init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: Key.self)
            var values: [String: Double] = [:]
            for key in fields.allKeys {
                if let value = try? fields.decode(Double.self, forKey: key), value.isFinite { values[key.stringValue] = value }
            }
            self.values = values
        }
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        username = fields.looseField(String.self, .username) ?? ""
        directory = fields.looseField(String.self, .directory) ?? ""
        directoryName = fields.looseField(String.self, .directoryName) ?? ""
        score = fields.looseField(Double.self, .score) ?? 0
        signals = fields.looseField(Signals.self, .signals)?.values ?? [:]
        matchedTracks = fields.looseField(Int.self, .matchedTracks) ?? 0
        expectedTracks = fields.looseField(Int.self, .expectedTracks) ?? 0
        audioFileCount = fields.looseField(Int.self, .audioFileCount) ?? 0
        detectedEditionTags = fields.looseList(String.self, .detectedEditionTags) ?? []
        discFolders = fields.looseList(String.self, .discFolders) ?? []
        formats = fields.looseList(String.self, .formats) ?? []
        uploadSpeed = fields.looseField(Double.self, .uploadSpeed) ?? 0
        measuredSpeed = fields.looseField(Double.self, .measuredSpeed)
        measuredSamples = fields.looseField(Double.self, .measuredSamples)
        queueLength = fields.looseField(Double.self, .queueLength) ?? 0
        hasFreeSlot = fields.looseField(Bool.self, .hasFreeSlot) ?? false
        totalSize = fields.looseField(Double.self, .totalSize) ?? 0
        bitrates = fields.looseList(Double.self, .bitrates) ?? []
        bitDepths = fields.looseList(Double.self, .bitDepths) ?? []
        sampleRates = fields.looseList(Double.self, .sampleRates) ?? []
        variableBitrate = fields.looseField(Bool.self, .variableBitrate) ?? false
        missingTracks = fields.looseList(MissingTrack.self, .missingTracks)
        missingCount = fields.looseField(Int.self, .missingCount)
        audioExpected = fields.looseField(Double.self, .audioExpected)
        files = fields.looseList(CandidateFile.self, .files) ?? []
        leftOut = fields.looseField(LeftOutPerson.self, .leftOut)
    }
}

/// `POST /deadwax/download/find_candidates`: the queries searched, how many peers answered, the folders found (best
/// match first) - and the store's four fields (`StoreStateAnswer`).
public struct FindCandidatesAnswer: Decodable, Sendable, Equatable {
    public let query: String
    public let queries: [String]?
    public let responseCount: Int
    public let candidates: [Candidate]
    public let store: StoreStateAnswer
    /// (Manual search, slice A1) The server echoed a manual question (`"manual": true`, deadwax 2.1.38 on): it files a
    /// manual download by its own tags, so Get is offered (ManualSearch.needsNewer). False for every other answer, and
    /// for a server that dropped the flag without a word.
    public let manual: Bool
    /// (F4c, server 3.0.12) Find's for another copy of an album you have: the album as deadwax spells it, and who is left
    /// out. Nil on every other Find, and from an older server.
    public let replaces: FindReplaces?

    public init(query: String, queries: [String]? = nil, responseCount: Int = 0, candidates: [Candidate] = [],
                store: StoreStateAnswer = StoreStateAnswer(), manual: Bool = false, replaces: FindReplaces? = nil) {
        self.query = query
        self.queries = queries
        self.responseCount = responseCount
        self.candidates = candidates
        self.store = store
        self.manual = manual
        self.replaces = replaces
    }

    /// (F4c) This answer with everyone it leaves out marked on their own cards: a person it names in `replaces.people`, or
    /// marks on one card of theirs, is left out on every one. The cards' words, their Gets, the order, the best match and
    /// the question all go by the card's mark alone, so none of them can say otherwise than another.
    func markingLeftOut() -> FindCandidatesAnswer {
        var people = replaces?.people ?? []
        for card in candidates {
            if let leftOut = card.leftOut { people.append(FindReplaces.Person(username: card.username, leftOut: leftOut)) }
        }
        guard !people.isEmpty else { return self }
        let marked = candidates.map { (card: Candidate) -> Candidate in
            guard card.leftOut == nil, let person = people.first(where: { (person: FindReplaces.Person) -> Bool in
                WebText.same(person.username, card.username)
            }) else { return card }
            return card.leavingOut(person.leftOut)
        }
        return FindCandidatesAnswer(query: query, queries: queries, responseCount: responseCount, candidates: marked,
                                    store: store, manual: manual, replaces: replaces)
    }

    enum CodingKeys: String, CodingKey {
        case query, queries, candidates, manual, replaces
        case responseCount = "response_count"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        query = fields.looseField(String.self, .query) ?? ""
        queries = fields.looseList(String.self, .queries)
        responseCount = fields.looseField(Int.self, .responseCount) ?? 0
        candidates = fields.looseList(Candidate.self, .candidates) ?? []
        store = try StoreStateAnswer(from: decoder)
        manual = fields.looseField(Bool.self, .manual) ?? false
        replaces = fields.looseField(FindReplaces.self, .replaces)
    }
}

/// `POST /deadwax/download/enqueue`'s answer: the job asked for - or, joined (logins on: somebody else's download of
/// the same pressing), that one.
public struct EnqueueAnswer: Decodable, Sendable, Equatable {
    public let status: String
    public let queued: Int
    public let jobId: Int?
    public let joined: Bool

    public init(status: String = "", queued: Int = 0, jobId: Int?, joined: Bool = false) {
        self.status = status
        self.queued = queued
        self.jobId = jobId
        self.joined = joined
    }

    enum CodingKeys: String, CodingKey {
        case status, queued, joined
        case jobId = "job_id"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        status = fields.looseField(String.self, .status) ?? ""
        queued = fields.looseField(Int.self, .queued) ?? 0
        jobId = fields.looseField(Int.self, .jobId)
        joined = fields.looseField(Bool.self, .joined) ?? false
    }
}

/// What a Join answers (`POST /download/jobs/{job_id}/join`, slice 3): the download, and whether this was news -
/// `joined` false when you were already waiting for it. Read leniently.
public struct JoinAnswer: Decodable, Sendable, Equatable {
    public let status: String
    public let jobId: Int?
    public let joined: Bool

    public init(status: String = "ok", jobId: Int?, joined: Bool) {
        self.status = status
        self.jobId = jobId
        self.joined = joined
    }

    enum CodingKeys: String, CodingKey {
        case status, joined
        case jobId = "job_id"
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        status = fields.looseField(String.self, .status) ?? ""
        jobId = fields.looseField(Int.self, .jobId)
        joined = fields.looseField(Bool.self, .joined) ?? false
    }
}

/// What a folder's files are, as its card showed them (`JobQuality`, routes/download.py Quality): kept with the job, so
/// someone offered to join it is told what they'd get.
public struct JobQuality: Encodable, Sendable, Equatable {
    public let formats: [String]
    public let bitrates: [Double]
    public let bitDepths: [Double]
    public let sampleRates: [Double]
    public let variableBitrate: Bool

    enum CodingKeys: String, CodingKey {
        case formats, bitrates
        case bitDepths = "bit_depths"
        case sampleRates = "sample_rates"
        case variableBitrate = "variable_bitrate"
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(formats, forKey: .formats)
        try fields.encode(bitrates.map(JSONWhole.init), forKey: .bitrates)
        try fields.encode(bitDepths.map(JSONWhole.init), forKey: .bitDepths)
        try fields.encode(sampleRates.map(JSONWhole.init), forKey: .sampleRates)
        try fields.encode(variableBitrate, forKey: .variableBitrate)
    }
}

/// A number written as JavaScript's JSON writes it: a whole one without a fraction.
struct JSONWhole: Encodable {
    let value: Double

    init(_ value: Double) { self.value = value }

    func encode(to encoder: any Encoder) throws {
        var one = encoder.singleValueContainer()
        if value.isFinite, value == value.rounded(.towardZero), abs(value) < 9_007_199_254_740_992 {
            try one.encode(Int64(value))
        } else {
            try one.encode(value)
        }
    }
}

/// What a Get searches with (`find_candidates`' body): the release, and the Format and an edited query
/// (useCandidateSearch.ts `{ ...release, query_override, format_preference }`) - flat, as the server declares them.
public struct FindCandidatesBody: Encodable, Sendable, Equatable {
    public let release: GetRelease
    public let format: FormatPreference
    /// "" for the search as deadwax builds it; an edited query otherwise (`Sources.queryOverride`).
    public let queryOverride: String
    /// (F4c, server 3.0.12) The album folder another copy is looked for of, as the scan spells it - not sent for a Get.
    public let replaces: String?

    /// Made by a search alone (`SourcesFind.body`), so every run of one asks for what it was made for.
    init(release: GetRelease, format: FormatPreference, queryOverride: String = "", replaces: String? = nil) {
        self.release = release
        self.format = format
        self.queryOverride = queryOverride
        self.replaces = replaces
    }

    enum CodingKeys: String, CodingKey {
        case replaces
        case format = "format_preference"
        case queryOverride = "query_override"
    }

    public func encode(to encoder: any Encoder) throws {
        try release.encode(to: encoder)
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(queryOverride, forKey: .queryOverride)
        try fields.encode(format.rawValue, forKey: .format)
        try fields.encodeIfPresent(replaces, forKey: .replaces)
    }
}

/// A card's Get (`enqueue`'s body, useCandidateSearch.ts `ask`): the folder, the release it was SEARCHED for, the rest of
/// the list as shown for "next peer", and what the copy is.
public struct EnqueueBody: Encodable, Sendable, Equatable {
    /// A runner-up: somewhere else the same album could come from.
    public struct Alternative: Encodable, Sendable, Equatable {
        public let username: String
        public let directory: String
        public let files: [CandidateFile]
        public let score: Double
        public let quality: JobQuality
    }

    public let username: String
    public let files: [CandidateFile]
    public let directory: String
    public let release: GetRelease
    public let alternatives: [Alternative]
    public let quality: JobQuality
    /// (F4c, server 3.0.14) The album folder this copy is to REPLACE the songs of, as the server's Find spelled it. A Get
    /// has none, and its body no such field. An older server drops it without a word, so it is never asked (SourcesFound's
    /// `folder`).
    public let replaces: String?

    /// Made by a search's answer (`SourcesFound.get`) or by a question said yes to (`SourcesFind.replace`), and by nothing
    /// else: the apps can't build one.
    ///
    /// `candidate` from a search for `release`, with `shown` - the list as the chips and the sort show it - for its
    /// runners-up: every other card, in order, the first ten - for a copy to replace one, nobody left out of its search.
    init(candidate: Candidate, release: GetRelease, shown: [Candidate], replaces: String? = nil) {
        let key = Sources.key(candidate)
        username = candidate.username
        files = candidate.files
        directory = candidate.directory
        self.release = release
        let others = shown.filter { (each: Candidate) -> Bool in
            !WebText.same(Sources.key(each), key) && (replaces == nil || each.leftOut == nil)
        }
        alternatives = others.prefix(10).map { (each: Candidate) -> Alternative in
            Alternative(username: each.username, directory: each.directory, files: each.files, score: each.score,
                        quality: Sources.quality(each))
        }
        quality = Sources.quality(candidate)
        self.replaces = replaces
    }
}

/// The candidates' filters (`CandidateFilters`) - the phone's chips set the few its sheet draws.
public struct CandidateFilters: Sendable, Equatable {
    public var freeSlotOnly: Bool
    /// The main page's own Complete albums only, against every track - the app's is `everyTrack`.
    public var completeOnly: Bool
    /// 0-100, against the score as a percentage.
    public var minScore: Double
    /// Empty means every format.
    public var formats: Set<String>
    /// Per-signal minimums, 0-100; 0 is off.
    public var minSignals: [String: Double]
    public var quality: QualityFilters
    public var lossless: Bool
    public var everyTrack: Bool

    public init(freeSlotOnly: Bool = false, completeOnly: Bool = false, minScore: Double = 0, formats: Set<String> = [],
                minSignals: [String: Double] = [:], quality: QualityFilters = QualityFilters(), lossless: Bool = false,
                everyTrack: Bool = false) {
        self.freeSlotOnly = freeSlotOnly
        self.completeOnly = completeOnly
        self.minScore = minScore
        self.formats = formats
        self.minSignals = minSignals
        self.quality = quality
        self.lossless = lossless
        self.everyTrack = everyTrack
    }
}

/// What the files must be at least, judged against the folder's WORST file (`QualityFilters`); 0 is off.
public struct QualityFilters: Sendable, Equatable {
    public var minBitrate: Double
    public var minBitDepth: Double
    public var minSampleRate: Double
    public var minSizeMb: Double
    public var maxSizeMb: Double

    public init(minBitrate: Double = 0, minBitDepth: Double = 0, minSampleRate: Double = 0, minSizeMb: Double = 0,
                maxSizeMb: Double = 0) {
        self.minBitrate = minBitrate
        self.minBitDepth = minBitDepth
        self.minSampleRate = minSampleRate
        self.minSizeMb = minSizeMb
        self.maxSizeMb = maxSizeMb
    }
}

/// The sort's four orders (`CandidateSort`), in the order the menu lists them.
public enum CandidateSort: String, Sendable, CaseIterable, Identifiable {
    case score
    case quality
    case sizeDesc = "size_desc"
    case sizeAsc = "size_asc"

    public var id: String { rawValue }

    /// `SORT_LABELS`.
    public var label: String {
        switch self {
        case .score: return "Best match"
        case .quality: return "Highest quality"
        case .sizeDesc: return "Largest first"
        case .sizeAsc: return "Smallest first"
        }
    }
}

/// The candidates' rules and words (candidates.ts).
public enum Sources {
    /// The six signals, in the order the reasoning lists them, with their words and what each measures
    /// (`SIGNAL_LABELS`, `SIGNAL_MEANINGS`).
    public static let signals: [(signal: String, label: String, meaning: String)] = [
        ("title_match", "track names", "the pressing's tracks it has, found by their names"),
        ("track_count", "track count", "how near its number of files is to the pressing's tracks"),
        ("duration_match", "track lengths", "the tracks found whose length is right, to within 8 seconds"),
        ("edition", "edition", "whether its name says the same edition (deluxe, remaster…) - its year there helps"),
        ("format", "format", "lossless or not, as your Format asks"),
        ("peer", "availability", "how soon it can start: a free slot, a short queue, their speed"),
    ]

    /// (Manual search, slice A1 - the app's own; the web never asks a manual question) The seventh signal, a manual
    /// search's: how closely the folder's name fits the words typed (matching.py `name_match`, server 2.1.37). Kept
    /// apart from `signals`, which are the web's six word for word (GetVectorTests).
    public static let nameMatch: (signal: String, label: String, meaning: String) =
        ("name_match", "folder name", "how closely the folder's name is the artist and album you typed")

    /// Every signal a card's reasons name, in their order: the folder name first - a manual search's score is mostly
    /// it - then the six. A web answer never has `name_match`, so its reasons are the six as before.
    public static let named: [(signal: String, label: String, meaning: String)] = [nameMatch] + signals

    public static let losslessFormats: Set<String> = ["flac", "alac", "ape", "wav", "aiff", "aif", "wv"]

    /// `candidateKey`: a candidate's identity within one result - a peer's folder.
    public static func key(_ candidate: Candidate) -> String { "\(candidate.username)\n\(candidate.directory)" }

    static func allLossless(_ candidate: Candidate) -> Bool {
        !candidate.formats.isEmpty && candidate.formats.allSatisfy { losslessFormats.contains($0) }
    }

    /// Every track of the pressing present, as a card counts its Tracks (`everyTrackPresent`).
    public static func everyTrackPresent(_ candidate: Candidate) -> Bool {
        if candidate.expectedTracks == 0 { return true }
        guard let audio = candidate.audioExpected, audio > 0 else { return candidate.matchedTracks >= candidate.expectedTracks }
        return max(candidate.missingCount ?? 0, candidate.missingTracks?.count ?? 0) == 0
    }

    static let mb = 1024.0 * 1024.0

    /// `passesQuality`: judged on the worst file; a lossless folder with no reported bitrate passes a bitrate minimum.
    public static func passesQuality(_ candidate: Candidate, _ quality: QualityFilters) -> Bool {
        if quality.minBitrate != 0 {
            if let worst = candidate.bitrates.min() {
                if worst < quality.minBitrate { return false }
            } else if !allLossless(candidate) {
                return false
            }
        }
        if quality.minBitDepth != 0 {
            guard let worst = candidate.bitDepths.min(), worst >= quality.minBitDepth else { return false }
        }
        if quality.minSampleRate != 0 {
            guard let worst = candidate.sampleRates.min(), worst >= quality.minSampleRate else { return false }
        }
        if quality.minSizeMb != 0 && candidate.totalSize < quality.minSizeMb * mb { return false }
        if quality.maxSizeMb != 0 && candidate.totalSize > quality.maxSizeMb * mb { return false }
        return true
    }

    /// `passesFilters`.
    public static func passes(_ candidate: Candidate, _ filters: CandidateFilters) -> Bool {
        if filters.freeSlotOnly && !candidate.hasFreeSlot { return false }
        if JSMath.round(candidate.score * 100) < filters.minScore { return false }
        if filters.completeOnly && candidate.expectedTracks != 0 && candidate.matchedTracks < candidate.expectedTracks {
            return false
        }
        if !filters.formats.isEmpty && !candidate.formats.contains(where: { filters.formats.contains($0) }) { return false }
        if filters.lossless && !allLossless(candidate) { return false }
        if filters.everyTrack && !everyTrackPresent(candidate) { return false }
        for (signal, minimum) in filters.minSignals where minimum != 0 {
            //? not judged can't satisfy a minimum asked for
            guard let value = candidate.signals[signal] else { return false }
            if JSMath.round(value * 100) < minimum { return false }
        }
        return passesQuality(candidate, filters.quality)
    }

    /// A folder's quality as a sortable tuple (`qualityRank`): lossless first, then the worst file's depth, rate and
    /// bitrate - unknown as zero.
    public static func qualityRank(_ candidate: Candidate) -> [Double] {
        [allLossless(candidate) ? 1 : 0, candidate.bitDepths.min() ?? 0, candidate.sampleRates.min() ?? 0,
         candidate.bitrates.min() ?? 0]
    }

    /// The list in the chosen order (`sortCandidates`): ties keep the server's order, the match score - JavaScript's sort
    /// is stable, so this one is too. (F4c) The people LEFT OUT of a search for another copy stay last whatever the order:
    /// a card that can't be got is never above one that can.
    public static func sorted(_ candidates: [Candidate], _ sort: CandidateSort) -> [Candidate] {
        let list = ordered(candidates, sort)
        guard list.contains(where: { $0.leftOut != nil }) else { return list }
        return list.filter { $0.leftOut == nil } + list.filter { $0.leftOut != nil }
    }

    private static func ordered(_ candidates: [Candidate], _ sort: CandidateSort) -> [Candidate] {
        func stable(_ before: (Candidate, Candidate) -> Bool) -> [Candidate] {
            candidates.enumerated().sorted { a, b in
                if before(a.element, b.element) { return true }
                if before(b.element, a.element) { return false }
                return a.offset < b.offset
            }.map(\.element)
        }
        switch sort {
        case .score: return candidates
        case .sizeDesc: return stable { $0.totalSize > $1.totalSize }
        case .sizeAsc: return stable { $0.totalSize < $1.totalSize }
        case .quality:
            return stable { a, b in
                let x = qualityRank(a), y = qualityRank(b)
                for index in x.indices where x[index] != y[index] { return x[index] > y[index] }
                return false
            }
        }
    }

    /// The best match through the chips - the top of the list by score - wherever the sort puts it (Sources.tsx `best`):
    /// (F4c) never a person left out of a search for another copy.
    public static func best(_ passing: [Candidate]) -> String? {
        passing.first { (each: Candidate) -> Bool in each.leftOut == nil }.map(key)
    }

    public enum Band: String, Sendable { case good, mid, bad }

    /// `scoreClass`: good from 75, mid from 40, bad under.
    public static func band(_ percent: Double) -> Band { percent >= 75 ? .good : percent >= 40 ? .mid : .bad }

    /// A card's score as a percentage: `Math.round(score * 100)`.
    public static func percent(_ candidate: Candidate) -> Double { JSMath.round(candidate.score * 100) }

    /// Only an EDITED query overrides (`queryOverride`): the box shows the first of possibly several searches.
    public static func queryOverride(_ typed: String, _ lastShown: String) -> String {
        let trimmed = JSText.trim(typed)
        return !trimmed.isEmpty && !WebText.same(trimmed, lastShown) ? trimmed : ""
    }

    // MARK: a card

    /// A source card's speed bar is full at 3 MB/s, and capped there (`SPEED_BAR_FULL`).
    public static let speedBarFull = 3.0 * 1024 * 1024

    public struct SpeedFact: Sendable, Equatable {
        public enum Kind: String, Sendable { case measured, advertised, unknown }
        public let kind: Kind
        public let text: String
        public let note: String
        /// 0-100.
        public let percent: Double
    }

    /// The card's Speed: what deadwax measured from this peer where it has, else their own average (`speedFact`).
    public static func speedFact(_ candidate: Candidate) -> SpeedFact {
        func bar(_ rate: Double) -> Double { min(100, JSMath.round(rate / speedBarFull * 100)) }
        if let measured = candidate.measuredSpeed, measured != 0, !measured.isNaN {
            //? one transfer is an anecdote, said as measured; more than one is an average, said with a ~
            let samples = candidate.measuredSamples.flatMap { $0 == 0 || $0.isNaN ? nil : $0 } ?? 1
            return SpeedFact(kind: .measured, text: "\(samples > 1 ? "~" : "")\(RequestWords.speed(measured))",
                             note: "what you got from them", percent: bar(measured))
        }
        if candidate.uploadSpeed != 0, !candidate.uploadSpeed.isNaN {
            return SpeedFact(kind: .advertised, text: RequestWords.speed(candidate.uploadSpeed), note: "their usual speed",
                             percent: bar(candidate.uploadSpeed))
        }
        return SpeedFact(kind: .unknown, text: "Unknown", note: "no speed reported yet", percent: 0)
    }

    /// The card's Starts (`startsFact`): "now" with a free slot, "after 3 others" queued behind, else "soon".
    public static func startsFact(_ candidate: Candidate) -> (text: String, waits: Bool) {
        if candidate.hasFreeSlot { return ("now", false) }
        let ahead = candidate.queueLength
        return ahead > 0 ? ("after \(WebText.number(ahead)) \(ahead == 1 ? "other" : "others")", true) : ("soon", true)
    }

    /// `trimRate`: a rate in kHz, whole without a fraction, else to one place.
    static func trimRate(_ khz: Double) -> String {
        khz.isFinite && khz == khz.rounded(.towardZero) ? WebText.number(khz) : jsFixed(khz, 1)
    }

    /// The card's Quality, short (`qualityText`): "FLAC 16/44.1", "MP3 VBR 245k", "FLAC", "Unknown".
    public static func qualityText(_ candidate: Candidate) -> String {
        let formats = candidate.formats.filter { !$0.isEmpty }.map { $0.uppercased() }.joined(separator: ", ")
        if formats.isEmpty { return "Unknown" }
        func span(_ values: [Double], _ show: (Double) -> String) -> String {
            guard let low = values.min(), let high = values.max() else { return "" }
            return low == high ? show(low) : "\(show(low))-\(show(high))"
        }
        if allLossless(candidate) {
            let depth = span(candidate.bitDepths, WebText.number)
            let rate = span(candidate.sampleRates) { trimRate($0 / 1000) }
            if !depth.isEmpty && !rate.isEmpty { return "\(formats) \(depth)/\(rate)" }
            if !depth.isEmpty { return "\(formats) \(depth)-bit" }
            if !rate.isEmpty { return "\(formats) \(rate) kHz" }
            return formats
        }
        let bitrate = span(candidate.bitrates, WebText.number)
        return bitrate.isEmpty ? formats : "\(formats) \(candidate.variableBitrate ? "VBR " : "")\(bitrate)k"
    }

    /// The card's Tracks (`tracksText`): "11 of 11" against the release's audio tracks, "12 files" without a tracklist.
    public static func tracksText(_ candidate: Candidate) -> String {
        if candidate.expectedTracks == 0 {
            return "\(candidate.audioFileCount) \(candidate.audioFileCount == 1 ? "file" : "files")"
        }
        guard let audio = candidate.audioExpected, audio > 0 else {
            return "\(candidate.matchedTracks) of \(candidate.expectedTracks)"
        }
        let missing = Double(candidate.missingCount ?? candidate.missingTracks?.count ?? 0)
        return "\(WebText.number(max(0, audio - missing))) of \(WebText.number(audio))"
    }

    /// The size as the web writes it (lib/format.ts `formatSize`): "412 MB", "1.2 GB" - "" for none.
    public static func size(_ bytes: Double) -> String {
        guard bytes != 0, !bytes.isNaN else { return "" }
        let mb = bytes / (1024 * 1024)
        if mb < 1024 { return "\(WebText.number(JSMath.round(mb))) MB" }
        return "\(jsFixed(mb / 1024, 1)) GB"
    }

    /// One of a card's reasons: a signal, its words, its value as a percentage, its band and what it measures.
    public struct SignalChip: Sendable, Equatable, Identifiable {
        public let signal: String
        public let label: String
        public let value: Double
        public let band: Band
        /// "" for a signal deadwax doesn't name.
        public let meaning: String
        public var id: String { signal }
    }

    /// The score's signals as chips (`signalChips`): the six in their order - (manual search, slice A1) after the folder
    /// name - then any other the server sent by name - a signal not judged left out.
    public static func signalChips(_ candidate: Candidate) -> [SignalChip] {
        let known = Set(Self.named.map(\.signal))
        let others = candidate.signals.keys.filter { !known.contains($0) }
            .sorted { Array($0.utf16).lexicographicallyPrecedes(Array($1.utf16)) }
        let named = Dictionary(Self.named.map { ($0.signal, $0) }, uniquingKeysWith: { first, _ in first })
        return (Self.named.map(\.signal) + others).compactMap { signal in
            guard let raw = candidate.signals[signal] else { return nil }
            let value = JSMath.round(raw * 100)
            let word = named[signal]?.label ?? signal
            return SignalChip(signal: signal, label: capitalised(word), value: value, band: band(value),
                              meaning: named[signal]?.meaning ?? "")
        }
    }

    /// `word.charAt(0).toUpperCase() + word.slice(1)`.
    static func capitalised(_ word: String) -> String {
        let units = Array(word.utf16)
        guard let first = units.first else { return "" }
        let head = String(decoding: [first], as: UTF16.self).uppercased()
        return head + String(decoding: units.dropFirst(), as: UTF16.self)
    }

    public enum EditionTone: String, Sendable { case amber, red, purple, green, plain }

    /// The edition words found in a folder's name, each with its tone (`editionTags`, EDITION_TAG_COLORS' families).
    public static func editionTags(_ candidate: Candidate) -> [(tag: String, tone: EditionTone)] {
        let colours: [String: EditionTone] = [
            "REMASTER": .amber, "SUPER DELUXE": .red, "DELUXE": .purple, "BOX SET": .green, "ANNIVERSARY": .plain,
            "EXPANDED": .plain, "LIMITED": .purple, "SPECIAL EDITION": .plain,
        ]
        return candidate.detectedEditionTags.filter { !$0.isEmpty }.map { ($0, colours[$0] ?? .plain) }
    }

    /// The card's amber line, or nil (`missingLine`): up to three named, the rest counted.
    public static func missingLine(_ candidate: Candidate) -> String? {
        let named = (candidate.missingTracks ?? []).map { (track: MissingTrack) -> String in "“\(missingTitle(track))”" }
        let count = missingTotal(candidate)
        if count == 0 { return nil }
        let shown = Array(named.prefix(3))
        let more = count - shown.count
        if more == 0 { return "Missing \(PerPerson.listed(shown))" }
        return shown.isEmpty
            ? missingCount(count)
            : "Missing \(shown.joined(separator: ", ")) and \(more) more"
    }

    /// A missing track as the line names it: its title, or "track 7" for one with none (`missingLine`'s, inline there).
    public static func missingTitle(_ track: MissingTrack) -> String {
        track.title.isEmpty ? "track \(track.position.map(String.init) ?? "?")" : track.title
    }

    /// "Missing 10 tracks", "Missing 1 track": the line naming none (`missingLine`'s, inline there) - and the open list's.
    public static func missingCount(_ count: Int) -> String { "Missing \(count) \(count == 1 ? "track" : "tracks")" }

    /// How many tracks a folder is missing: the count the server sent, or the names if there are more of them
    /// (`missingLine`'s `Math.max(candidate.missing_count ?? 0, named.length)`).
    static func missingTotal(_ candidate: Candidate) -> Int {
        max(candidate.missingCount ?? 0, candidate.missingTracks?.count ?? 0)
    }

    // MARK: every missing track (2 Dec - the app's own: the web's card keeps its line)

    /// One missing track in the open list: its number on its own disc (DiscNumbers - a second disc's from 1, as the album
    /// page and its files' tags have them), else the running number the server sent - and its title, "track 7" for one
    /// with none, by the same number.
    public struct MissingRow: Sendable, Equatable, Identifiable {
        /// Its place in the list.
        public let id: Int
        /// As drawn: its place on its disc where the release says it, else the server's running number.
        public let number: Int?
        public let title: String
        /// The server gave it a title of its own: "track 7" is what the app calls it, not a name.
        public let titled: Bool

        /// The number as drawn: "7" - nothing for a track the server gave none.
        public var shownNumber: String { number.map(String.init) ?? "" }
    }

    /// One disc's missing tracks, under its heading ("Disc 2") - or every row, under none, when the list has no headings.
    public struct MissingDisc: Sendable, Equatable, Identifiable {
        /// Its place among the discs.
        public let id: Int
        /// Its disc: 1 for a track the server gave none.
        public let number: Int
        public let rows: [MissingRow]
    }

    /// (2 Dec, after review) Each track's number on its own disc, by its running number: from the release the search was
    /// for (GetRelease.tracks - the list the server matched against, so `position` is the one key on both sides). A
    /// second disc's missing tracks are numbered from 1, as the drawing has them and the organizer tags a multi-disc
    /// release's files (`disc_position`), so as the album page shows them once it's in. Built once per answer, from any
    /// server's answer, old or new; empty for a release with no tracklist (a manual search, the album as a whole).
    public struct DiscNumbers: Sendable, Equatable {
        struct Place: Sendable, Equatable {
            let disc: Int
            let number: Int
        }

        /// By running number: its disc and its place on it - the first track at each, should two share one.
        let places: [Int: Place]

        /// None to hand: every row keeps the running number the server sent.
        public static let none = DiscNumbers([])

        public init(_ tracks: [GetTrack]) {
            var places: [Int: Place] = [:]
            for track in tracks where places[track.position] == nil {
                places[track.position] = Place(disc: track.disc, number: track.discPosition)
            }
            self.places = places
        }

        /// A missing track's number as drawn: its place on its disc where the release has a track at its running number
        /// on that same disc (no disc given counts as 1, as its heading does) - else the running number the server
        /// sent, never a guess; nil for a track it gave no number.
        public func number(_ track: MissingTrack) -> Int? {
            guard let position = track.position else { return nil }
            guard let place = places[position], place.disc == (track.disc ?? 1) else { return position }
            return place.number
        }
    }

    /// What a card's missing line opens to (Sources.missingList).
    public struct MissingList: Sendable, Equatable {
        /// The line while it is open: "Missing 10 tracks".
        public let line: String
        /// The rows, a disc at a time, in tracklist order.
        public let discs: [MissingDisc]
        /// A heading before each disc's rows: only when some missing track is on a disc other than the first.
        public let headings: Bool
        /// How many the server counted but didn't name - a server before deadwax 2.1.64 names five at most: said as
        /// "and 3 more", never named.
        public let unnamed: Int
    }

    /// (James, 1 Dec: "I would like to be able to click or tap on that to see exactly what's missing") What a card's
    /// amber line opens to, or nil when it opens to nothing: only a line that ends in "and N more" opens - one that names
    /// every track (one to three missing) has nothing more to show, and one that names none (a server that sent only the
    /// count) has nothing to list. Every track the server named, in its order, its number and its title; a heading per
    /// disc only when any is on a disc other than 1 (no disc given counts as 1); and how many it counted beyond the names
    /// it sent, which are never invented. Each row numbered by `numbers` - its place on its disc, from the release the
    /// search was for - else as the server sent it.
    public static func missingList(_ candidate: Candidate, numbers: DiscNumbers = .none) -> MissingList? {
        let tracks = candidate.missingTracks ?? []
        let count = missingTotal(candidate)
        guard !tracks.isEmpty, count > min(tracks.count, 3) else { return nil }
        let rows = tracks.enumerated().map { (at: Int, track: MissingTrack) -> MissingRow in
            let number = numbers.number(track)
            // an untitled one by the number it's drawn with ("track 6" under Disc 2), not the line's running one
            let title = track.title.isEmpty ? "track \(number.map(String.init) ?? "?")" : track.title
            return MissingRow(id: at, number: number, title: title, titled: !track.title.isEmpty)
        }
        let discOf = tracks.map { (track: MissingTrack) -> Int in track.disc ?? 1 }
        let headings = discOf.contains { $0 != 1 }
        var discs: [MissingDisc] = []
        if headings {
            // a disc's rows as they come, in the server's order
            for (at, disc) in discOf.enumerated() {
                if let last = discs.last, last.number == disc {
                    discs[discs.count - 1] = MissingDisc(id: last.id, number: disc, rows: last.rows + [rows[at]])
                } else {
                    discs.append(MissingDisc(id: discs.count, number: disc, rows: [rows[at]]))
                }
            }
        } else {
            discs = [MissingDisc(id: 0, number: 1, rows: rows)]
        }
        return MissingList(line: missingCount(count), discs: discs, headings: headings, unnamed: count - tracks.count)
    }

    /// What a Get sends of the folder it picked (perPerson.ts `candidateQuality`).
    public static func quality(_ candidate: Candidate) -> JobQuality {
        JobQuality(formats: candidate.formats, bitrates: candidate.bitrates, bitDepths: candidate.bitDepths,
                   sampleRates: candidate.sampleRates, variableBitrate: candidate.variableBitrate)
    }

    // MARK: the sheet's lines

    /// What the sheet says under its asking line (Sources.tsx `SEARCH_TAKES`).
    public static let searchTakes = "This takes a few seconds."

    /// 'Looking for “Third” by Portishead…' - and 'by Kanye West or Ye…' for an album shared under two names
    /// (`searchingLine`).
    public static func searchingLine(_ release: GetRelease) -> String {
        searchingLine(artist: release.artist, albumArtist: release.albumArtist, album: release.album)
    }

    public static func searchingLine(artist: String, albumArtist: String, album: String) -> String {
        var names: [String] = []
        for name in [artist, albumArtist] {
            let trimmed = JSText.trim(name)
            if !trimmed.isEmpty, !WebText.same(trimmed, "N/A"),
               !names.contains(where: { WebText.same(JSText.lowercase($0), JSText.lowercase(trimmed)) }) {
                names.append(trimmed)
            }
        }
        return "Looking for “\(album)”\(names.isEmpty ? "" : " by \(names.joined(separator: " or "))")…"
    }

    /// "“Portishead Third”", or "“Kanye West Donda” and “Ye Donda”" - every query a search ran (`queriesText`).
    public static func queriesText(_ answer: FindCandidatesAnswer) -> String {
        let queries = !(answer.queries ?? []).isEmpty ? answer.queries ?? [] : answer.query.isEmpty ? [] : [answer.query]
        return PerPerson.listed(queries.map { "“\($0)”" })
    }

    /// Lossless only, Soulseek answered, and nothing is left (`nothingLossless`).
    public static func nothingLossless(_ answer: FindCandidatesAnswer, _ format: FormatPreference?) -> Bool {
        format == .losslessOnly && answer.candidates.isEmpty && answer.responseCount > 0
    }

    /// 'Nothing lossless found for “Portishead Third”.' (`nothingLosslessLine`).
    public static func nothingLosslessLine(_ answer: FindCandidatesAnswer) -> String {
        "Nothing lossless found for \(queriesText(answer))."
    }

    /// ...and under it, why - and where the setting is (`NOTHING_LOSSLESS_NOTE`): the web's word for word. (The phone said
    /// Settings here from 16 Nov while the web said You; the web's 2.1.35 renamed its tab Settings, so no word departs.)
    public static let nothingLosslessNote =
        "Some were found, but none with lossless files - your Format is Lossless only, which leaves the rest out. You can change it in Settings, under Getting albums."

    /// "41 sources", "1 source" (`sourcesCount`).
    public static func sourcesCount(_ count: Int) -> String { "\(count) \(count == 1 ? "source" : "sources")" }

    /// "41 sources found - none match your filters." (`noneMatchLine`).
    public static func noneMatchLine(_ count: Int) -> String {
        "\(sourcesCount(count)) found - none \(count == 1 ? "matches" : "match") your filters."
    }

    /// 'Nothing found for “Portishead Third”.' (`nothingFoundLine`).
    public static func nothingFoundLine(_ answer: FindCandidatesAnswer) -> String { "Nothing found for \(queriesText(answer))." }

    /// The line under the cards (`searchedLine`): 'Searched for “Portishead Third” · 41 sources, 4 match your filters'.
    public static func searchedLine(_ answer: FindCandidatesAnswer, shown: Int) -> String {
        let total = answer.candidates.count
        let matching = shown == total
            ? (total == 1 ? "it matches your filters" : "all match your filters")
            : "\(shown) \(shown == 1 ? "matches" : "match") your filters"
        return "Searched for \(queriesText(answer)) · \(sourcesCount(total)), \(matching)"
    }

    /// What the sheet says to VoiceOver as each outcome lands, in one line (`sourcesAnnouncement`).
    public static func announcement(pending: Bool, release: GetRelease?, error: String?, status: StoreStatus?,
                                    answer: FindCandidatesAnswer?, shown: Int, notPicked: String? = nil,
                                    format: FormatPreference?) -> String {
        if pending, let release { return searchingLine(release) }
        if let error, !error.isEmpty { return error }
        if let status { return status.title }
        guard let answer else { return "" }
        let total = answer.candidates.count
        let line = total == 0
            ? (nothingLossless(answer, format) ? "\(nothingLosslessLine(answer)) \(nothingLosslessNote)" : nothingFoundLine(answer))
            : shown == 0 ? noneMatchLine(total) : "\(sourcesCount(shown))."
        guard let notPicked, !notPicked.isEmpty else { return line }
        return "\(line) \(notPicked)"
    }
}

/// The Sources sheet's and a card's own words, and Get the album's - the ones the web builds inline in its components
/// (Sources.tsx, SourceCard.tsx, ReleaseGroupPage.tsx), read out of their source by the exporter and held here.
public enum SourcesWords {
    public static let title = "Choose a source"
    public static let cancel = "Cancel"
    public static let searchFor = "Search for"
    public static let search = "Search"
    public static let tryAgain = "Try again"
    public static let clearFilters = "Clear filters"
    public static let searchAgain = "Search again"
    /// VoiceOver's names for the sort and the chips.
    public static let sortLabel = "Sort the sources"
    public static let chipsLabel = "Filter the sources"

    /// A card's Get, and its name for VoiceOver: one peer often shares a FLAC folder and an MP3 one of the same album.
    public static let get = "Get"
    public static func getLabel(_ candidate: Candidate) -> String { "Get \(candidate.directoryName) from \(candidate.username)" }
    /// The score's name for VoiceOver: "92% match".
    public static func match(_ percent: Double) -> String { "\(Self.percent(percent)) match" }
    /// A score, and a signal's value, as drawn: "92%".
    public static func percent(_ value: Double) -> String { "\(WebText.number(value))%" }
    /// "from bob", " · in 2 parts, one per disc".
    public static func from(_ candidate: Candidate) -> String {
        let discs = candidate.discFolders.count
        return "from \(candidate.username)\(discs > 1 ? " · in \(discs) parts, one per disc" : "")"
    }
    public static let speed = "Speed"
    public static let tracks = "Tracks"
    public static let quality = "Quality"
    public static let size = "Size"
    public static let starts = "Starts"
    /// A size nobody reported.
    public static let noSize = "\u{2013}"
    /// "Why it's a 92% match".
    public static func reasons(_ percent: Double) -> String { "Why it's a \(WebText.number(percent))% match" }
    /// Before the edition words, for VoiceOver.
    public static let inItsName = "In its name: "

    // (2 Dec) Every missing track - the app's own, as the spec words them (deadwax-plans/missing-tracks.md): the line's
    // hint for VoiceOver, a disc's heading, what an older server counted and didn't name, and a row as VoiceOver reads it.
    /// What a tap on the amber line does, for VoiceOver - while the list is closed; open, the line has no hint.
    public static let missingHint = "Shows every missing track"
    /// A disc's heading over its missing tracks: "Disc 2" - a list heading.
    public static func disc(_ number: Int) -> String { "Disc \(number)" }
    /// The last row under the names a server before deadwax 2.1.64 sent: "and 3 more" - never names of its own.
    public static func andMore(_ count: Int) -> String { "and \(count) more" }
    /// A missing track for VoiceOver: "Track 3, Another Brick in the Wall, Part 1"; one with no title "Track 7", its
    /// number once; one with no number its title alone.
    public static func missingRow(_ row: Sources.MissingRow) -> String {
        guard let number = row.number else { return row.title }
        return row.titled ? "Track \(number), \(row.title)" : "Track \(number)"
    }

    /// The album you don't have's Get.
    public static let getTheAlbum = "Get the album"

    /// The sheet's subtitle, what the sources are for (ReleaseGroupPage.tsx's `subtitle`): the album's title and the
    /// pressing's label, "Third · CD · 2008 · GB · Island" - either left out when empty.
    public static func subtitle(title: String, pressing: String) -> String {
        [title, pressing].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
    }

    // The phone's own: what VoiceOver says of a disclosure - a card's score, Search again - as it says it of iOS's own
    // (the web's aria-expanded, which a screen reader reads the same way).
    public static let expanded = "expanded"
    public static let collapsed = "collapsed"
}
