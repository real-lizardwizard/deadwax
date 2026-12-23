import Foundation

// The fake FLAC check in the apps' Library care (F3a - deadwax-plans/fake-flac-apps-start-note.md; notes/ios.md "Fake
// FLACs in the apps' Library care (F3a)"): the fourth run, "Check for fake FLACs · N", one album a call through `POST
// /deadwax/library/audio_check` (server 3.0.8, Look after the library's), over the album folders holding a FLAC not
// checked yet - the web's lib/audioCheck.ts, every rule and word held to it by Fixtures/care/library-care-vectors.json
// (ios/scripts/export-library-care-vectors.cjs runs the TypeScript as it is). The run itself is CareRuns' (LibraryCare.swift)
// - one run at a time among the four, the list fixed as Check is pressed and walked ONCE, never a loop until the count is
// zero (it may never reach it: a song that fails keeps nothing). It is a likelihood with its evidence shown, never proof:
// nothing here says a file is genuine, only that nothing was found. The server's sentences (`words`, `evidence`) are data,
// drawn as they are - (F3b) each album's own under its Needs a look row and in the editors' issue lines (`evidence`,
// `evidenceLines`: the web's `audioEvidence`, `evidenceLines`).

/// The scan's summary of one album folder's FLAC songs (`audio_check` on each album - src/audio_check.py album_verdict):
/// how many, how many checked and not, and what the judged ones came to. Nil on an album with no FLAC, and from a server
/// before 3.0.8.
public struct AudioCheckAlbum: Decodable, Sendable, Equatable, Hashable {
    public let flacs: Int
    public let checked: Int
    /// Songs with nothing kept yet - what the run takes the folder for.
    public let unchecked: Int
    public let judged: Int
    public let unreadable: Int
    /// (F4c) The judged ones by what was found, which a held copy's counts are said from (ReplaceCopy.countsLine).
    public let lossy: Int
    public let padded: Int
    public let upsampled: Int
    public let suspect: Int
    public let borderline: Int
    public let flagged: Bool
    public let issues: [String]
    /// The server's sentence for each issue it raises.
    public let evidence: [String: String]

    enum CodingKeys: String, CodingKey {
        case flacs, checked, unchecked, judged, unreadable, lossy, padded, upsampled, suspect, borderline, flagged, issues,
             evidence
    }

    public init(flacs: Int = 0, checked: Int = 0, unchecked: Int = 0, judged: Int = 0, unreadable: Int = 0,
                lossy: Int = 0, padded: Int = 0, upsampled: Int = 0, suspect: Int = 0, borderline: Int = 0,
                flagged: Bool = false, issues: [String] = [], evidence: [String: String] = [:]) {
        self.flacs = flacs
        self.checked = checked
        self.unchecked = unchecked
        self.judged = judged
        self.unreadable = unreadable
        self.lossy = lossy
        self.padded = padded
        self.upsampled = upsampled
        self.suspect = suspect
        self.borderline = borderline
        self.flagged = flagged
        self.issues = issues
        self.evidence = evidence
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        flacs = fields.looseField(Int.self, .flacs) ?? 0
        checked = fields.looseField(Int.self, .checked) ?? 0
        unchecked = fields.looseField(Int.self, .unchecked) ?? 0
        judged = fields.looseField(Int.self, .judged) ?? 0
        unreadable = fields.looseField(Int.self, .unreadable) ?? 0
        lossy = fields.looseField(Int.self, .lossy) ?? 0
        padded = fields.looseField(Int.self, .padded) ?? 0
        upsampled = fields.looseField(Int.self, .upsampled) ?? 0
        suspect = fields.looseField(Int.self, .suspect) ?? 0
        borderline = fields.looseField(Int.self, .borderline) ?? 0
        flagged = fields.looseField(Bool.self, .flagged) ?? false
        issues = fields.looseList(String.self, .issues) ?? []
        evidence = fields.looseMap(String.self, .evidence) ?? [:]
    }
}

/// One song of a check's answer (src/audio_check_kept.py song_answer): `state` checked, unreadable, failed or
/// unchecked; its verdict; where its sound stops (`khz`); its verdict in the server's sentence.
public struct AudioCheckSong: Decodable, Sendable, Equatable {
    public let file: String
    public let state: String
    public let verdict: String?
    public let findings: [String]
    public let khz: Double?
    public let words: String

    enum CodingKeys: String, CodingKey { case file, state, verdict, findings, khz, words }

    public init(file: String = "", state: String, verdict: String? = nil, findings: [String] = [], khz: Double? = nil,
                words: String = "") {
        self.file = file
        self.state = state
        self.verdict = verdict
        self.findings = findings
        self.khz = khz
        self.words = words
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        file = fields.looseField(String.self, .file) ?? ""
        state = fields.looseField(String.self, .state) ?? ""
        verdict = fields.looseField(String.self, .verdict)
        findings = fields.looseList(String.self, .findings) ?? []
        khz = fields.looseField(Double.self, .khz)
        words = fields.looseField(String.self, .words) ?? ""
    }
}

/// `POST /library/audio_check`'s answer: the folder's FLAC songs, and the album's summary as the scan carries it. Only an
/// answer with an album and a list of songs is one (the web's `answer?.album && Array.isArray(answer.songs)`).
public struct AudioCheckAnswer: Decodable, Sendable, Equatable {
    /// How many songs this call read.
    public let measured: Int
    public let songs: [AudioCheckSong]
    public let album: AudioCheckAlbum

    enum CodingKeys: String, CodingKey { case measured, songs, album }

    public init(measured: Int = 0, songs: [AudioCheckSong] = [], album: AudioCheckAlbum) {
        self.measured = measured
        self.songs = songs
        self.album = album
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        guard let songs = fields.looseList(AudioCheckSong.self, .songs) else {
            throw DecodingError.dataCorruptedError(forKey: .songs, in: fields, debugDescription: "no songs")
        }
        album = try fields.decode(AudioCheckAlbum.self, forKey: .album)
        self.songs = songs
        measured = fields.looseField(Int.self, .measured) ?? 0
    }
}

/// The scan's own account of the check (`audio_check` on the answer, 3.0.8): whether this server can check at all, and
/// which libraries it lacks, in words. Nil from a server before 3.0.8 - the apps draw no check then.
public struct AudioCheckScan: Decodable, Sendable, Equatable {
    /// False: numpy or soundfile missing - every call would be a 503. True when the answer doesn't say (the web reads
    /// `available === false`).
    public let available: Bool
    public let missing: String?

    enum CodingKeys: String, CodingKey { case available, missing }

    public init(available: Bool = true, missing: String? = nil) {
        self.available = available
        self.missing = missing
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        available = fields.looseField(Bool.self, .available) ?? true
        missing = fields.looseField(String.self, .missing)
    }
}

/// What the check's call sends: the folder alone - `again` and `kept_only` left to the server's defaults, so only songs
/// with nothing kept are read.
public struct AudioCheckBody: Encodable, Sendable, Equatable {
    public let albumPath: String

    enum CodingKeys: String, CodingKey { case albumPath = "album_path" }
}

/// lib/audioCheck.ts: which albums the run takes, what it says before it starts, what each album came to and the run's
/// sentence - and the apps' own few: the row's short words, the Mac's lit button and status bar, and the call's wait.
public enum AudioCheck {
    /// `CHECK_LABEL`, `CHECK_TITLE`: the button, and the run's heading.
    public static let label = "Check for fake FLACs"
    public static let title = "Fake FLACs"
    /// `AWAY_LIMIT`, `CHECK_AWAY`: albums in a row deadwax never answered before the run ends by itself, and its words.
    public static let awayLimit = 3
    public static let away = "deadwax stopped answering, so the check ended here."
    /// `CHECK_CALL_FAILED`.
    public static let callFailed = "Couldn't check this album."
    /// cannotCheckWords' first sentence - the phone's and the Mac's row line in place of the button.
    public static let cannotLead = "This server can't check FLAC files."

    /// `audioTargets`: the album folders holding a FLAC song with nothing kept yet, in the order given.
    public static func targets(_ albums: [ScanAlbum]) -> [ScanAlbum] {
        albums.filter { (album: ScanAlbum) -> Bool in (album.audioCheck?.unchecked ?? 0) > 0 }
    }

    /// LibraryCare.tsx's `checkTargets`: the albums the check would take - from a scan to trust, not while a check that
    /// answered is newer than the scan in hand, never on a server that can check nothing; nil otherwise.
    public static func targets(real: Bool, behind: Bool, cannot: Bool, inScope: [ScanAlbum]) -> [ScanAlbum]? {
        real && !behind && !cannot ? targets(inScope) : nil
    }

    /// The page's note for the check (LibraryCare.tsx's `plan`): why it can't, what it will do, or Checking the library….
    public static func note(targets: [ScanAlbum]?, cannot: Bool, missing: String?, detail: Bool, typed: String,
                            withFlacs: Int) -> String {
        if cannot { return cannotWords(missing: missing, detail: detail) }
        guard let targets else { return LibraryCare.checking }
        return planWords(count: targets.count, typed: typed, withFlacs: withFlacs)
    }

    /// The album folders in `inScope` holding a FLAC at all.
    public static func withFlacs(_ inScope: [ScanAlbum]) -> Int {
        inScope.reduce(0) { (count: Int, album: ScanAlbum) -> Int in count + (album.audioCheck == nil ? 0 : 1) }
    }

    /// `checkPlanWords(count, typed, withFlacs)`: what the run will do, said before it starts - its hint in the apps.
    public static func planWords(count: Int, typed: String, withFlacs: Int = 1) -> String {
        let at = LibraryCare.scopeWords(typed)
        if count == 0 {
            return withFlacs != 0 ? "Every album with FLACs has been checked\(at)." : "No album folder holds a FLAC\(at)."
        }
        return "\(count) album folder\(count == 1 ? "" : "s") with a FLAC not checked yet\(at). About a minute of each "
            + "song is read, looking for a lossy copy saved as FLAC, 24-bit in name only, or hi-res stretched from a CD. "
            + "It only reads the files - nothing is changed, moved or removed - and what it suspects is listed in Needs a "
            + "look. A file that can't be read stays unchecked, and is tried again by the next run."
    }

    /// `cannotCheckWords(missing, detail)`: said in the button's place when the server can check nothing.
    public static func cannotWords(missing: String?, detail: Bool) -> String {
        let rest = cannotRest(missing: missing, detail: detail)
        return rest.isEmpty ? cannotLead : "\(cannotLead) \(rest)"
    }

    /// Its words after the lead - the note under the apps' row: which libraries, only for whoever runs deadwax.
    public static func cannotRest(missing: String?, detail: Bool) -> String {
        guard detail else { return "Tell whoever runs deadwax." }
        let which = (missing ?? "").split(separator: ",", omittingEmptySubsequences: false)
            .map { (name: Substring) -> String in WebText.trim(String(name)) }
            .filter { (name: String) -> Bool in !name.isEmpty }
        guard !which.isEmpty else { return "" }
        return "deadwax is running without \(which.joined(separator: " and ")) - the image has "
            + "\(which.count == 1 ? "it" : "both")."
    }

    // MARK: what an album came to

    /// `FoundGroup`: what a checked album is listed under, in the order the pages draw them.
    public enum Group: String, Sendable, CaseIterable, Hashable {
        case flagged, borderline, odd, unreadable, failed

        /// `FOUND_TITLES`: each group's heading.
        public var title: String {
            switch self {
            case .flagged: return "Flagged"
            case .borderline: return "Borderline"
            case .odd: return "An odd song"
            case .unreadable: return "Couldn't be read"
            case .failed: return "Couldn't be checked"
            }
        }
    }

    /// `groupsOf(answer)`.
    public static func groups(_ answer: AudioCheckAnswer) -> [Group] {
        let album = answer.album
        var groups: [Group] = []
        if album.flagged { groups.append(.flagged) }
        if album.borderline > 0 && !album.flagged { groups.append(.borderline) }
        if album.suspect > 0 && !album.flagged { groups.append(.odd) }
        if album.unreadable > 0 { groups.append(.unreadable) }
        if answer.songs.contains(where: { (song: AudioCheckSong) -> Bool in song.state == "failed" }) { groups.append(.failed) }
        return groups
    }

    /// `who(count, album)`: which songs, as a sentence's subject, and whether it is plural.
    static func who(_ count: Int, _ album: AudioCheckAlbum) -> (subject: String, plural: Bool) {
        let judged = album.judged
        if judged == album.flacs {
            if count == judged { return (judged == 1 ? "Its one song" : "Every song", false) }
            return ("\(count) of \(judged) songs", count != 1)
        }
        if count == judged { return judged == 1 ? ("The one song checked", false) : ("All \(judged) songs checked", true) }
        return ("\(count) of the \(judged) songs checked", count != 1)
    }

    /// `kHz(value)`: to one decimal, a half to the even digit as the server's Python rounds it.
    static func kHz(_ value: Double) -> String {
        let tenths = value * 10
        let below = tenths.rounded(.down)
        let rounded: Double = tenths - below == 0.5 ? below + below.truncatingRemainder(dividingBy: 2) : JSMath.round(tenths)
        return jsFixed(rounded / 10, 1)
    }

    /// `cutOff(songs)`: where the borderline songs stop - one figure, or the range.
    static func cutOff(_ songs: [AudioCheckSong]) -> String {
        let stops = songs.compactMap { (song: AudioCheckSong) -> Double? in
            guard let khz = song.khz, khz.isFinite else { return nil }
            return khz
        }
        guard let lowest = stops.min(), let highest = stops.max() else { return "" }
        let low = kHz(lowest), high = kHz(highest)
        return low == high ? "\(low) kHz" : "\(low)\u{2013}\(high) kHz"
    }

    /// `foundLine(group, answer)`: an album's one line of evidence under a group.
    public static func line(_ group: Group, _ answer: AudioCheckAnswer) -> String {
        let album = answer.album, songs = answer.songs
        switch group {
        case .flagged:
            return album.issues.map { (code: String) -> String in album.evidence[code] ?? "" }
                .filter { (words: String) -> Bool in !words.isEmpty }.joined(separator: " ")
        case .borderline:
            let these = songs.filter { (song: AudioCheckSong) -> Bool in song.state == "checked" && song.verdict == "borderline" }
            let said = who(these.isEmpty ? album.borderline : these.count, album)
            let at = cutOff(these)
            return "\(said.subject) \(said.plural ? "cut" : "cuts") off \(at.isEmpty ? "early" : "at \(at)"), as the best "
                + "lossy files do - and plenty of real masters."
        case .odd:
            let these = songs.filter { (song: AudioCheckSong) -> Bool in song.state == "checked" && !song.findings.isEmpty }
            let said = who(these.isEmpty ? album.suspect : these.count, album)
            guard let first = these.first, !first.words.isEmpty else { return "\(said.subject)." }
            return "\(said.subject): \(first.words)"
        case .unreadable, .failed:
            let state = group == .unreadable ? "unreadable" : "failed"
            return songs.first(where: { (song: AudioCheckSong) -> Bool in song.state == state })?.words ?? ""
        }
    }

    /// `foundName(album)`: "Artist - Album", its edition or discs after it - the folder for an album with no tags.
    public static func name(_ album: ScanAlbum) -> String {
        let named = [album.artist, album.album].filter { (part: String) -> Bool in !part.isEmpty }.joined(separator: " - ")
        let name = named.isEmpty ? album.path : named
        let edition = album.discLabel.isEmpty ? album.edition : album.discLabel
        return edition.isEmpty ? name : "\(name) · \(edition)"
    }

    // MARK: the run

    /// `FoundRow`: an album the run found something about - its folder, its name, its line, and whether Edit album has
    /// deleted it since (the row stays, saying so, and opens nothing).
    public struct FoundRow: Sendable, Equatable {
        public internal(set) var path: String
        public let name: String
        public let line: String
        public internal(set) var deleted = false
    }

    /// `CheckTally`: how many albums came to each thing.
    public struct Tally: Sendable, Equatable {
        public var lossy = 0, padded = 0, upsampled = 0, borderline = 0, odd = 0, unreadable = 0, failed = 0
    }

    /// `CheckRun`: the run under way, or the last one's.
    public struct Run: Sendable, Equatable {
        public let total: Int
        public internal(set) var done = 0
        public internal(set) var running = true
        /// Albums whose call answered.
        public internal(set) var answered = 0
        /// Songs the run measured.
        public internal(set) var measured = 0
        public internal(set) var tally = Tally()
        public internal(set) var found: [Group: [FoundRow]] = [:]
        /// It ended by itself, and why: the server's words for a 503, or CHECK_AWAY.
        public internal(set) var cannot: String?

        /// A group's albums, in the order found.
        public func rows(_ group: Group) -> [FoundRow] { found[group] ?? [] }
    }

    /// `startCheck(total)`.
    public static func start(_ total: Int) -> Run { Run(total: total) }

    /// `addChecked(run, album, answer)`: one more album done, counted, and listed under each group it came to.
    public static func adding(_ run: Run, _ album: ScanAlbum, _ answer: AudioCheckAnswer) -> Run {
        let groups = groups(answer)
        let raises = { (code: String) -> Int in answer.album.flagged && answer.album.issues.contains(code) ? 1 : 0 }
        let has = { (group: Group) -> Int in groups.contains(group) ? 1 : 0 }
        var next = run
        next.done += 1
        next.answered += 1
        next.measured += answer.measured
        next.tally.lossy += raises("looks_lossy")
        next.tally.padded += raises("padded_24bit")
        next.tally.upsampled += raises("looks_upsampled")
        next.tally.borderline += has(.borderline)
        next.tally.odd += has(.odd)
        next.tally.unreadable += has(.unreadable)
        next.tally.failed += has(.failed)
        for group in groups {
            next.found[group, default: []].append(FoundRow(path: album.path, name: name(album), line: line(group, answer)))
        }
        return next
    }

    /// `addFailedCall(run, album, words)`: one more album done whose call failed outright.
    public static func addingFailed(_ run: Run, _ album: ScanAlbum, _ words: String) -> Run {
        var next = run
        next.done += 1
        next.tally.failed += 1
        next.found[.failed, default: []].append(FoundRow(path: album.path, name: name(album), line: words))
        return next
    }

    /// `foundMoved(run, from, to)`: a rename followed (the row opens the folder as it is now), a delete (`to` nil) marked.
    public static func moved(_ run: Run, from: String, to: String?) -> Run {
        var next = run
        for group in Group.allCases {
            guard let rows = run.found[group] else { continue }
            next.found[group] = rows.map { (row: FoundRow) -> FoundRow in
                guard WebText.same(row.path, from) else { return row }
                var moved = row
                if let to { moved.path = to } else { moved.deleted = true }
                return moved
            }
        }
        return next
    }

    /// What one album's call came to: its answer; a failure in words, and whether deadwax never answered (`away`); the
    /// server saying it can check nothing (a 503 - the run ends, the album not done); (the apps' own) deadwax
    /// refusing Look after the library (a 403 - counted as a failure, and the run stops after it, as a Get's does); or
    /// (the apps' own, care-fixes) the call let go as deadwax went out of reach - nothing counted, and the run ends.
    public enum Step: Sendable, Equatable {
        case answered(AudioCheckAnswer)
        case failed(String, away: Bool)
        case cannot(String)
        case forbidden(String)
        case letGo
    }

    /// An answer, or one with no album in it (a proxy's empty 204): CHECK_CALL_FAILED.
    public static func step(_ answer: AudioCheckAnswer?) -> Step {
        guard let answer else { return .failed(callFailed, away: false) }
        return .answered(answer)
    }

    /// useLibraryCare.ts `checkStep`'s catch: the failure in a listener's words (sayError - deadwax's own too for
    /// whoever runs it), made a sentence unless it ends in their brackets; a 503 ends the run; never answered, timed out
    /// or unreachable is `away`.
    public static func step(failure error: any Error, admin: Bool) -> Step {
        // (care-fixes) only deadwax going out of reach cancels a run's call (CareRunModel): let go, not a failure
        if APIFailure.isCancellation(error) { return .letGo }
        let said = ErrorWords.notice("", error, admin: admin, failed: callFailed, retry: true)
        let words = said.hasSuffix(")") ? said : ErrorWords.asSentence(said)
        let status = (error as? APIFailure)?.answer?.status
        if status == 503 { return .cannot(words) }
        if status == 403 { return .forbidden(words) }
        let kind = ErrorWords.kind(of: error)
        return .failed(words, away: kind == .offline || kind == .timeout || kind == .unreachable)
    }

    /// `checkSummary(run)`: what a finished run found, in sentences - never "genuine", only "nothing found".
    public static func summary(_ run: Run) -> String {
        let tally = run.tally
        func verb(_ count: Int, _ one: String, _ many: String) -> String { "\(count) \(count == 1 ? one : many)" }
        let parts: [String] = [
            tally.lossy != 0 ? verb(tally.lossy, "looks lossy", "look lossy") : "",
            tally.padded != 0 ? verb(tally.padded, "is 24-bit in name only", "are 24-bit in name only") : "",
            tally.upsampled != 0 ? verb(tally.upsampled, "looks upsampled", "look upsampled") : "",
            tally.borderline != 0 ? "\(tally.borderline) borderline" : "",
            tally.odd != 0 ? verb(tally.odd, "has an odd song", "have an odd song") : "",
            tally.unreadable != 0 ? "\(tally.unreadable) couldn't be read" : "",
        ].filter { (part: String) -> Bool in !part.isEmpty }
        let found = parts.isEmpty ? (tally.failed != 0 ? "nothing found in what could be read" : "nothing found")
            : parts.joined(separator: ", ")
        let sentences: [String] = [
            run.answered != 0 ? "Checked \(verb(run.answered, "album", "albums")): \(found)." : "",
            tally.failed != 0 ? "\(tally.failed) couldn't be checked - run it again to try \(tally.failed == 1 ? "it" : "them") again." : "",
            run.cannot ?? "",
            run.done < run.total ? "Stopped at \(run.done) of \(run.total)." : "",
        ]
        return sentences.filter { (sentence: String) -> Bool in !sentence.isEmpty }.joined(separator: " ")
    }

    // MARK: Needs a look's evidence (F3b)

    /// `AUDIO_ISSUES`: the queue's issue codes the check raises (src/metadata_health.py), in the order it raises them.
    public static let issues: [String] = ["looks_lossy", "padded_24bit", "looks_upsampled"]

    /// `audioEvidence(album, code)`: the album's own sentence for one of the check's issues, as the server sent it -
    /// nil for any other issue, for an album the scan says nothing of, and for a sentence blank after JS's trim.
    public static func evidence(_ album: ScanAlbum, code: String) -> String? {
        guard issues.contains(where: { (issue: String) -> Bool in WebText.same(issue, code) }),
              let words = album.audioCheck?.evidence[code], !WebText.trim(words).isEmpty else { return nil }
        return words
    }

    /// `evidenceLines(album, outstanding)`: a line for each issue in `outstanding` that has one, in its order.
    public static func evidenceLines(_ album: ScanAlbum, outstanding: [String]) -> [String] {
        outstanding.compactMap { (code: String) -> String? in evidence(album, code: code) }
    }

    // MARK: the apps' own

    /// The row's line beside its name (the Gets' rowLine's sibling, App Design's words): how many albums Check would
    /// take - or Checking the library… while the scan in hand isn't one to trust.
    public static func rowLine(count: Int?, withFlacs: Int) -> String {
        guard let count else { return LibraryCare.checking }
        if count != 0 { return "\(count) album\(count == 1 ? "" : "s") to check" }
        return withFlacs != 0 ? "Every album checked" : "No FLACs to check"
    }

    /// Check on the phone's row, short (getShort's sibling); VoiceOver hears `startLabel`.
    public static func short(count: Int) -> String { "Check · \(count)" }

    /// Check with how many albums it takes: "Check for fake FLACs · 212".
    public static func startLabel(count: Int) -> String { "\(label) · \(count)" }

    /// The Mac's toolbar, the check's lit button: "Checking for fake FLACs · 4 of 14" - and, folded tight, "Checking · 4
    /// of 14" (VoiceOver hears the whole).
    public static func checking(_ run: Run) -> String { "Checking for fake FLACs · \(LibraryCare.runCount(done: run.done, total: run.total))" }
    public static func checkingShort(_ run: Run) -> String { "Checking · \(LibraryCare.runCount(done: run.done, total: run.total))" }

    /// How many albums a run lists, each once however many groups it is under.
    public static func listed(_ run: Run) -> Int {
        var paths = Set<[UInt16]>()
        for group in Group.allCases {
            for row in run.rows(group) { paths.insert(Array(row.path.utf16)) }
        }
        return paths.count
    }

    /// The phone's row to the Fake FLACs page: "12 albums listed".
    public static func listedLine(_ count: Int) -> String { "\(count) album\(count == 1 ? "" : "s") listed" }

    /// The Mac's status bar: how many the check would take - shown only while no Get runs - naming no album, as the
    /// Gets' facts don't (the fix round); the check under way is LibraryCare.statusRun's "Run: N of M".
    public static func statusFact(count: Int) -> String { "\(count) to check" }

    // MARK: the wait (App Design's ruling 8)

    /// Each song not checked yet, at a slow disk's worst (a NAS, a filing's own check ahead of it: the server reads one
    /// song at a time in the whole process).
    public static let perSong: Double = 15
    /// The disk spinning up, the album's read, the answer's way back.
    public static let margin: Double = 90
    /// Never less, never more: a call past the ceiling counts as away - deadwax keeps what it measured and the next run
    /// carries on, so a huge folder finishes over two runs rather than holding a dead call for half an hour.
    public static let floor: Double = 120
    public static let ceiling: Double = 900

    /// How long the call for `album` is waited for: its songs not checked yet, rounded up to the minute, inside the floor
    /// and the ceiling - so the transport keeps a session for each of at most fourteen waits.
    public static func wait(_ album: ScanAlbum) -> Double {
        let songs = Double(max(0, album.audioCheck?.unchecked ?? 0))
        let minutes = ((songs * perSong + margin) / 60).rounded(.up) * 60
        return min(ceiling, max(floor, minutes))
    }
}

extension DeadwaxClient {
    /// The fake FLAC check for one album folder (`POST /library/audio_check`, Look after the library's): its FLAC songs
    /// with nothing kept read and judged, the rest answered from what is kept - waited for by how many it has to read
    /// (AudioCheck.wait). Nil for an answer with no album in it (a 204 from something between, an empty body).
    public func checkAudio(_ album: ScanAlbum) async throws -> AudioCheckAnswer? {
        var built = request(Routes.audioCheck, json: try Self.json(AudioCheckBody(albumPath: album.path)))
        built.timeout = AudioCheck.wait(album)
        let response = try await answer(built, accept: [200, 204])
        guard response.status == 200 else { return nil }
        return try? JSONDecoder().decode(AudioCheckAnswer.self, from: response.body)
    }
}
