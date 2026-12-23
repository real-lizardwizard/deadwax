import Foundation

// Find Another Copy (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23 Dec)"; the web's
// lib/replaceCopy.ts, ported whole and held to it by Fixtures/requests/replace-vectors.json, which
// ios/scripts/export-replace-vectors.cjs makes by running the TypeScript as it is, checked current by
// ui/test/iosreplace.sim.cjs). An album the audio check suspects can be looked for again on Soulseek and, when a copy
// passes the same check, have its songs replaced where they are. The finding, the checking and the replacing are
// deadwax's (server 3.0.12 to 3.0.18); this is what the apps make of its answers:
//
// - what a download that replaces a copy says of itself on `/download/jobs` (`JobReplaces`), where its row goes
//   (`ReplaceCopy.section`), its words, its counts and the answers it takes (`ReplaceRow`) - only the answers the server
//   lists, in its order;
// - an answer pressed and not yet seen in the row (`Answering`), what each person may press (`RequestRow.ways`);
// - who is offered the button, Sources' lines in this mode and the question before a Get (`offer`, `sourcesHead`,
//   `leftOutWords`, `confirmWords`): said here and held here, drawn by the next slice.
//
// Sentences the server wrote (`words`, `detail`, a left-out peer's) are data, drawn as sent and never titled.

// MARK: what the server says

/// Where a replace stands (`replaces.state`), kept as sent: one deadwax adds later is drawn under Needs attention, as the
/// web draws it.
public struct ReplaceState: RawRepresentable, Decodable, Sendable, Hashable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    /// Still on its way, as any download is.
    public static let coming = ReplaceState(rawValue: "coming")
    /// Downloaded, being measured; and passed, its songs being put in place.
    public static let checking = ReplaceState(rawValue: "checking")
    public static let replacing = ReplaceState(rawValue: "replacing")
    /// Waiting for an answer: the check wasn't sure; it couldn't be put in place yet; it stopped part way.
    public static let held = ReplaceState(rawValue: "held")
    public static let paused = ReplaceState(rawValue: "paused")
    public static let stopped = ReplaceState(rawValue: "stopped")
    /// Refused, and the next source being asked.
    public static let moving = ReplaceState(rawValue: "moving")
    public static let failed = ReplaceState(rawValue: "failed")
    public static let cancelled = ReplaceState(rawValue: "cancelled")
    /// Settled: replaced, yours kept, or ended with nothing replaced.
    public static let replaced = ReplaceState(rawValue: "replaced")
    public static let kept = ReplaceState(rawValue: "kept")
    public static let ended = ReplaceState(rawValue: "ended")

    /// Every state the server sends (src/replace_copy.py row_state).
    public static let all: [ReplaceState] = [.coming, .checking, .replacing, .held, .paused, .stopped, .moving, .failed,
                                             .cancelled, .replaced, .kept, .ended]

    /// It waits for the listener: its sentence is the row's words, not a failure's reason.
    public var waits: Bool { self == .held || self == .paused || self == .stopped }
}

/// An answer to a replace (`answers`, and what `POST /download/jobs/{job_id}/replacement` takes).
public enum ReplaceAnswer: String, Codable, Sendable, Hashable, CaseIterable {
    case replace, another, keep, finish
}

/// `replaces` on a row of `/download/jobs` (src/replace_copy.py row): the download is for putting another copy in the
/// place of one you have. Nil from a server before 3.0.14, and on every other download.
public struct JobReplaces: Decodable, Sendable, Equatable {
    /// The album's folder, as the library lists it.
    public let path: String?
    public let state: ReplaceState
    /// `held` alone: why it waits - findings, borderline or unjudged.
    public let why: String?
    /// `held` alone: the album's verdict, whose counts are what there is to say of it (`ReplaceCopy.countsLine`).
    public let evidence: AudioCheckAlbum?
    /// The replace's own sentence for where it stands, a listener's, as sent - nil where the row's `error` and `notice`
    /// speak, as on any download.
    public let words: String?
    /// The plan's or an exception's own words: sent to an admin alone.
    public let detail: String?
    /// What may be answered now, in the server's order; one this app doesn't know is left out, never guessed.
    public let answers: [ReplaceAnswer]
    /// Runners-up never tried and not left out.
    public let sourcesLeft: Int?

    public init(state: ReplaceState, path: String? = nil, why: String? = nil, evidence: AudioCheckAlbum? = nil,
                words: String? = nil, detail: String? = nil, answers: [ReplaceAnswer] = [], sourcesLeft: Int? = nil) {
        self.path = path
        self.state = state
        self.why = why
        self.evidence = evidence
        self.words = words
        self.detail = detail
        self.answers = answers
        self.sourcesLeft = sourcesLeft
    }

    enum CodingKeys: String, CodingKey {
        case path, state, why, evidence, words, detail, answers
        case sourcesLeft = "sources_left"
    }

    /// Leniently, as the row is read: a state of another shape is one this app doesn't know.
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        path = fields.looseField(String.self, .path)
        state = fields.looseField(ReplaceState.self, .state) ?? ReplaceState(rawValue: "")
        why = fields.looseField(String.self, .why)
        evidence = fields.looseField(AudioCheckAlbum.self, .evidence)
        words = fields.looseField(String.self, .words)
        detail = fields.looseField(String.self, .detail)
        answers = fields.looseList(ReplaceAnswer.self, .answers) ?? []
        sourcesLeft = fields.looseField(Int.self, .sourcesLeft)
    }
}

/// What `POST /download/jobs/{job_id}/replacement` is sent: the answer, and what the row it was pressed on showed - both,
/// always (deadwax 3.0.18), a state this app doesn't know as it came and "" for no peer. deadwax takes the answer only while
/// the download still stands there (`ReplaceCopy.changedSince`).
struct ReplacementBody: Encodable {
    let answer: ReplaceAnswer
    let state: String
    let peer: String

    init(answer: ReplaceAnswer, seen: ReplaceSeen) {
        self.answer = answer
        state = seen.state.rawValue
        peer = seen.peer
    }
}

/// `POST /download/jobs/{job_id}/replacement`'s answer: taken down at once, acted on at deadwax's next pass. A refusal is
/// a 409 or a 503 in words, a 403 for someone who may not.
public struct ReplacementAnswer: Decodable, Sendable, Equatable {
    public let status: String
    public let answer: ReplaceAnswer?

    enum CodingKeys: String, CodingKey { case status, answer }

    public init(status: String = "ok", answer: ReplaceAnswer?) {
        self.status = status
        self.answer = answer
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        status = fields.looseField(String.self, .status) ?? ""
        answer = fields.looseField(ReplaceAnswer.self, .answer)
    }
}

/// Why a peer is left out of a Find for another copy (src/replace_copy.py left_out): the copy you have came from them, or
/// theirs was refused before - `words` in the server's own sentence.
public struct LeftOutPerson: Decodable, Sendable, Equatable {
    /// source, or refused.
    public let reason: String
    /// What the check found, for `refused`.
    public let why: String?
    public let words: String?
    /// When it was remembered, an ISO time.
    public let at: String?

    public init(reason: String, why: String? = nil, words: String?, at: String? = nil) {
        self.reason = reason
        self.why = why
        self.words = words
        self.at = at
    }

    enum CodingKeys: String, CodingKey { case reason, why, words, at }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        reason = fields.looseField(String.self, .reason) ?? ""
        why = fields.looseField(String.self, .why)
        words = fields.looseField(String.self, .words)
        at = fields.looseField(String.self, .at)
    }
}

/// Find's `replaces` (src/routes/download.py): the album as the server spells it, whether it knows who your copy came
/// from, and who is left out.
public struct FindReplaces: Decodable, Sendable, Equatable {
    /// What a Get for this copy must send back, exactly.
    public let path: String
    public let known: Bool
    /// Nil when known, else the server's sentence.
    public let words: String?
    public let people: [Person]

    /// One person left out.
    public struct Person: Decodable, Sendable, Equatable {
        public let username: String
        public let leftOut: LeftOutPerson

        public init(username: String, leftOut: LeftOutPerson) {
            self.username = username
            self.leftOut = leftOut
        }

        enum CodingKeys: String, CodingKey { case username }

        public init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            username = fields.looseField(String.self, .username) ?? ""
            leftOut = try LeftOutPerson(from: decoder)
        }
    }

    public init(path: String, known: Bool = true, words: String? = nil, people: [Person] = []) {
        self.path = path
        self.known = known
        self.words = words
        self.people = people
    }

    enum CodingKeys: String, CodingKey { case path, known, words, people }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        path = fields.looseField(String.self, .path) ?? ""
        known = fields.looseField(Bool.self, .known) ?? false
        words = fields.looseField(String.self, .words)
        people = fields.looseList(Person.self, .people) ?? []
    }
}

// MARK: an answer on its way

/// `ReplaceSeen`: what a row of a download that replaces a copy showed as something was pressed on it - where it stood, and
/// whose copy it was. An answer names no copy, and a row's key outlives both (the next source's copy is the same
/// download's), so an answer and the question before Replace anyway hold on to this, and every answer is sent with it.
public struct ReplaceSeen: Sendable, Equatable {
    public let state: ReplaceState
    /// The download's peer, as deadwax sends it; "" for none.
    public let peer: String

    public init(state: ReplaceState, peer: String) {
        self.state = state
        self.peer = peer
    }

    public static func == (a: ReplaceSeen, b: ReplaceSeen) -> Bool {
        a.state == b.state && WebText.same(a.peer, b.peer)
    }
}

extension DownloadJob {
    /// Where a download that replaces a copy stands now; nil for any other.
    var replaceSeen: ReplaceSeen? {
        replaces.map { (replaces: JobReplaces) -> ReplaceSeen in ReplaceSeen(state: replaces.state, peer: username ?? "") }
    }
}

/// An answer pressed, and what its row showed as it was, until a look at the downloads shows it was taken
/// (requestsView.ts Answering).
public struct Answering: Sendable, Equatable {
    public let answer: ReplaceAnswer
    public let seen: ReplaceSeen
    /// (The apps' own) Which press it was: the same answer pressed again in the same state is another one.
    public let press: Int
    /// (The apps' own) deadwax's reply never came: what the row says if the next look at the downloads shows the answer
    /// wasn't taken - until then it waits (`RequestOverlays.reconcile`).
    public var unheard: RetryProblem?

    public init(answer: ReplaceAnswer, seen: ReplaceSeen, press: Int = 0, unheard: RetryProblem? = nil) {
        self.answer = answer
        self.seen = seen
        self.press = press
        self.unheard = unheard
    }

    /// `answered`: whether it has been acted on - the row has left the state it was pressed in, no longer takes it, or
    /// replaces nothing any more.
    public func taken(by replaces: JobReplaces?) -> Bool {
        guard let replaces else { return true }
        return replaces.state != seen.state || !replaces.answers.contains(answer)
    }

    /// ...or (the apps' own) the row is another peer's copy by now, whatever its state.
    func taken(by job: DownloadJob) -> Bool {
        taken(by: job.replaces) || job.replaceSeen != seen
    }

    /// Whether deadwax may have an answer it never replied to: the phone stopped waiting (RequestOverlays.unanswered), or
    /// the connection dropped with the answer on its way (`NoAnswer.lost`) - never one that was never made. An answer's
    /// alone: a Get, and an ordinary download's Another source, take a dropped connection as they always have.
    public static func unheard(_ error: any Error) -> Bool {
        if case .offline(let none)? = error as? APIFailure { return none.lost }
        return RequestOverlays.unanswered(error) || (error as? URLError)?.code == .networkConnectionLost
    }

    /// Whether deadwax refused it since the download no longer stands where its row showed - told from its other 409s by its
    /// words, which are all it sends (`ReplaceCopy.changedSince`).
    public static func changedSince(_ error: any Error) -> Bool {
        guard case .answered(let answer)? = error as? APIFailure, answer.status == 409, let detail = answer.detail else {
            return false
        }
        return WebText.same(detail, ReplaceCopy.changedSince)
    }
}

/// `AskedOver`: a question asked on a row before an answer (Replace anyway), and what the row showed as it was opened - the
/// apps' has the row's key as well, one question a page. Another peer's copy under the same key is not what was asked
/// about, so the question goes (`RequestsView.questioned`), and its yes sends this.
public struct ReplaceQuestion: Sendable, Equatable {
    public let key: String
    public let answer: ReplaceAnswer
    public let seen: ReplaceSeen

    init(key: String, answer: ReplaceAnswer, seen: ReplaceSeen) {
        self.key = key
        self.answer = answer
        self.seen = seen
    }

    /// Nil for a row with no answer that asks first.
    public init?(_ row: RequestRow) {
        guard let replace = row.replace,
              let asks = replace.buttons.first(where: { (button: ReplaceCopy.Button) -> Bool in button.asks }) else {
            return nil
        }
        self.init(key: row.key, answer: asks.answer, seen: replace.seen)
    }

    /// `questionStands`: the row still shows the copy it was opened over - the same state AND the same peer, not only an
    /// answer still offered, which the next peer's copy has as well - and still takes that answer by asking first.
    func stands(on row: ReplaceRow?) -> Bool {
        guard let row, row.seen == seen else { return false }
        return row.buttons.contains { (button: ReplaceCopy.Button) -> Bool in button.answer == answer && button.asks }
    }
}

// MARK: a row

/// A download that replaces a copy, as its row says it (replaceCopy.ts ReplaceRow).
public struct ReplaceRow: Sendable, Equatable {
    public var state: ReplaceState
    /// The peer whose copy this is, as deadwax sends it; "" for none.
    public var peer: String
    /// The replace's own sentence for where it stands, as sent - nil where the row's usual words speak.
    public var words: String?
    /// The plan's or an exception's own words - the server sends them to an admin only.
    public var detail: String?
    /// A held copy's counts: "Of its 11 songs: 2 look lossy, 3 borderline."
    public var counts: String?
    /// A plain line: what the download is for, or that the next source is being asked.
    public var note: String?
    /// The answers it takes now, as buttons.
    public var buttons: [ReplaceCopy.Button]
    /// Same source again may be offered: it stopped as any download stops - not a copy the check refused.
    public var same: Bool
    /// An answer is on its way: every button waits, the one pressed saying what it does.
    public var answering: ReplaceAnswer?

    /// `seenCopy`: what a press on this row is about.
    public var seen: ReplaceSeen { ReplaceSeen(state: state, peer: peer) }
    /// What the download is for, where the row says it (`ReplaceCopy.toReplace`) - drawn before what became of it.
    public var purpose: String? { note == ReplaceCopy.toReplace ? note : nil }
    /// The next source is being asked (`ReplaceCopy.askingNext`) - drawn after what became of it.
    public var asking: String? { note == ReplaceCopy.toReplace ? nil : note }
    /// The sentence of a copy that waits for an answer - of one that failed it is the row's reason, of one settled its
    /// line.
    public var waiting: String? { state.waits ? words : nil }
    /// ...and the plan's own words under it.
    public var waitingDetail: String? { state.waits ? detail : nil }
    /// What the button pressed says while its answer is on its way: "Keeping yours\u{2026}".
    public var pressed: ReplaceCopy.Button? {
        guard let answering else { return nil }
        return buttons.first { (button: ReplaceCopy.Button) -> Bool in button.answer == answering }
    }
}

/// What a person may press on a row that needs attention, and what is said in the place of what they may not
/// (JobCard.tsx AttentionCard): every answer is Look after the library's; Try another source starts a download, so it is
/// Get albums' too; and Same source again on a replace starts the replace again, so it is both.
public struct RequestWays: Sendable, Equatable {
    /// A replace's answers, in the server's order.
    public var answers: [ReplaceCopy.Button]
    /// Another source - never on a replace's row.
    public var nextPeer: Bool
    public var askAgain: Bool
    /// "Getting albums is off for you - ask an admin."
    public var getOff: Bool
    /// "Answering this needs Look after the library - ask an admin."
    public var replaceOff: Bool

    public var none: Bool { answers.isEmpty && !nextPeer && !askAgain }
    /// The answer that asks first (Replace anyway), where it may be pressed.
    public var asks: ReplaceCopy.Button? {
        answers.first { (button: ReplaceCopy.Button) -> Bool in button.asks }
    }
}

extension RequestRow {
    /// A replace with a main answer: what the screen's one solid button may be (RequestsView.make).
    var replaceHasMain: Bool {
        (replace?.buttons ?? []).contains { (button: ReplaceCopy.Button) -> Bool in button.kind == .main }
    }

    /// What `gets` (Get albums) and `looksAfter` (Look after the library) may press on this row.
    public func ways(gets: Bool, looksAfter: Bool) -> RequestWays {
        let all = replace?.buttons ?? []
        let answers = looksAfter
            ? all.filter { (button: ReplaceCopy.Button) -> Bool in button.answer != .another || gets } : []
        let another = all.contains { (button: ReplaceCopy.Button) -> Bool in button.answer == .another }
        let withheld = replace != nil && looksAfter && !gets && another
        return RequestWays(
            answers: answers,
            nextPeer: gets && nextPeer != nil,
            askAgain: gets && askAgain != nil && (replace == nil || looksAfter),
            getOff: !gets && (nextPeer != nil || askAgain != nil || withheld),
            replaceOff: replace != nil && !looksAfter && (!all.isEmpty || askAgain != nil))
    }

    /// The question's answer, while this row can still be asked it: Replace anyway offered to this person, and no answer
    /// on its way. Nil lets a question go - its row held no more, answered, or gone - so one answered late sends nothing.
    public func question(gets: Bool, looksAfter: Bool) -> ReplaceCopy.Button? {
        section == .attention && !busy ? ways(gets: gets, looksAfter: looksAfter).asks : nil
    }

    /// The answer `asked` is about, while it is this row's and the row shows what it showed as the question was opened:
    /// the same state, the same peer's copy. Nil lets the question go.
    public func question(_ asked: ReplaceQuestion?, gets: Bool, looksAfter: Bool) -> ReplaceCopy.Button? {
        guard let asked, asked.key == key, asked.stands(on: replace) else { return nil }
        return question(gets: gets, looksAfter: looksAfter)
    }
}

extension RequestsView {
    /// The row the question was opened over, by its key, whatever it shows now: what a yes is pressed on, so one pressed
    /// just as the question stopped standing is stale, and says so (`RequestOverlays.press`).
    public func pressed(_ asked: ReplaceQuestion) -> RequestRow? {
        rows(.attention).first { (row: RequestRow) -> Bool in row.key == asked.key }
    }

    /// The row the question was opened over, as the board has it now, while the question may still stand on it
    /// (`RequestRow.question`); nil lets the question go - another peer's copy on the same row is another question.
    public func questioned(_ asked: ReplaceQuestion?, gets: Bool, looksAfter: Bool) -> RequestRow? {
        rows(.attention).first { (row: RequestRow) -> Bool in
            row.question(asked, gets: gets, looksAfter: looksAfter) != nil
        }
    }
}

// MARK: the rules and the words

/// Every rule and sentence of Find another copy that isn't the server's (lib/replaceCopy.ts).
public enum ReplaceCopy {
    // MARK: who is offered it, and where

    /// The button, in its three places - and what it says while the album's pressings are being read.
    public static let findAnother = "Find another copy"
    public static let finding = "Finding\u{2026}"
    /// In the button's place for an album no search can be made for.
    public static let applyFirst = "Apply a release first."

    /// `mayReplace`: it ends in songs being deleted, and starts a download - both permissions, as the server asks.
    public static func mayReplace(_ access: Access) -> Bool {
        access.can(.request) && access.can(.library)
    }

    /// The first deadwax a copy may be asked of to replace one: its /enqueue takes `replaces`. 3.0.12 and 3.0.13 name the
    /// folder in Find's answer, and drop `replaces` from a download without a word - it would be an ordinary Get, filed
    /// beside the copy it was to take the place of. The web's page is never newer than its server; an app may be.
    static let since = [3, 0, 14]

    /// Whether a deadwax of `version` (/me's) can be asked for a copy to replace one.
    public static func offered(version: String?) -> Bool { ServerVersion.reaches(version, since) }

    /// What an album's row is offered: the button, the words in its place - or the button off, on a deadwax too old for
    /// what it leads to (`since`), with why under it.
    public enum Offer: String, Sendable, Equatable {
        case button, apply, tooOld
    }

    /// `offerFor`: what an album is offered - nil for nothing. `outstanding`: its issues not marked fine; `checks`: false
    /// where the scan says this server can't check FLACs, so no copy could ever be passed; `version`: /me's.
    public static func offer(releaseMbid: String?, releaseGroupMbid: String?, outstanding: [String], access: Access,
                             checks: Bool = true, version: String?) -> Offer? {
        guard mayReplace(access), checks else { return nil }
        guard raisedBy(outstanding) != nil else { return nil }
        let release = JSText.trim(releaseMbid ?? "")
        let group = JSText.trim(releaseGroupMbid ?? "")
        if release.isEmpty || group.isEmpty { return .apply }
        return offered(version: version) ? .button : .tooOld
    }

    /// Why the button is off on a deadwax too old for it (`version`, /me's), under it: the sentence, and for whoever runs
    /// deadwax (`seesDetail`) what it needs and what this one is. Nothing for the other offers.
    public static func offWhy(_ offer: Offer, version: String?, seesDetail: Bool) -> [String] {
        guard offer == .tooOld else { return [] }
        return seesDetail ? [notAsked, AnotherWords.needs(version)] : [notAsked]
    }

    /// What VoiceOver hears of an offer in a row it reads as one element (the Mac's Needs a look), where the words under
    /// the button are no element of their own: a release to apply first, why the button is off, and why the last press
    /// opened nothing (`problem`). The button's own press is among the row's actions.
    public static func offerSpoken(_ offer: Offer?, problem: String?, version: String?, seesDetail: Bool) -> [String] {
        guard let offer else { return [] }
        var said = offer == .apply ? [applyFirst] : offWhy(offer, version: version, seesDetail: seesDetail)
        if let problem { said.append(problem) }
        return said
    }

    /// The issue the button goes under in an editor, which lists them all: the first of the check's still outstanding, so
    /// an album with two of them has one button (EditPanel.tsx).
    public static func raisedBy(_ outstanding: [String]) -> String? {
        outstanding.first { (code: String) -> Bool in
            AudioCheck.issues.contains { (issue: String) -> Bool in WebText.same(issue, code) }
        }
    }

    /// What VoiceOver hears for the button: which album it is for.
    public static func findAnotherLabel(_ name: String) -> String {
        let album = JSText.trim(name)
        return album.isEmpty ? findAnother : "\(findAnother) of \(album)"
    }

    /// Why a press opened nothing: the pressing isn't among its album's on MusicBrainz; MusicBrainz broke its list off;
    /// or it couldn't be asked at all.
    public static let notFound = "deadwax couldn't find this pressing on MusicBrainz. Apply a release again, then try."
    public static let listBroken = "MusicBrainz didn't give all of this album's pressings. Try again in a minute."
    public static let askFailed = "MusicBrainz couldn't be asked about this album."

    // MARK: Sources in this mode

    public static let sourcesTitle = "Find another copy"
    public static let flacOnly = "Only FLAC copies are shown."

    /// The head's lines under the album: FLAC only, then the server's sentence when it doesn't know the source.
    public static func sourcesHead(_ replaces: FindReplaces?) -> [String] {
        let words = JSText.trim(replaces?.words ?? "")
        return words.isEmpty ? [flacOnly] : [flacOnly, words]
    }

    /// Why a card's peer is left out, in the server's words - nil for a card that isn't.
    public static func leftOutWords(_ leftOut: LeftOutPerson?) -> String? {
        guard let leftOut else { return nil }
        let words = JSText.trim(leftOut.words ?? "")
        return words.isEmpty ? leftOutFallback : words
    }
    static let leftOutFallback = "Left out of this search"

    // MARK: the question before a Get

    public static let confirmAction = "Get and replace"
    public static let confirmCancel = "Cancel"

    /// A rate in kHz as a source card writes one: "44.1", "96".
    static func kHz(_ hertz: Double) -> String {
        WebText.number(JSMath.round(hertz / 100) / 10)
    }

    static func span(_ values: [Double], _ show: (Double) -> String) -> String {
        guard let low = values.min(), let high = values.max() else { return "" }
        return low == high ? show(low) : "\(show(low))-\(show(high))"
    }

    /// `oldQuality`: the copy you have, as a source card writes one ("FLAC 24/96", "FLAC 16-24/44.1-96"), from its files
    /// as they are on disk - or, until those are read and when they can't be, what the scan knows: "FLAC \u{00B7} 412 MB".
    public static func oldQuality(files: [AlbumFile]?, formats: [String]?, totalSize: Double?) -> String {
        if let files, !files.isEmpty {
            var named: [String] = []
            for file in files {
                let format = file.format.uppercased()
                if !format.isEmpty, !named.contains(format) { named.append(format) }
            }
            let kinds = named.joined(separator: ", ")
            let depths = files.compactMap { (file: AlbumFile) -> Double? in file.bitsPerSample }.filter { $0 > 0 }
            let rates = files.compactMap { (file: AlbumFile) -> Double? in file.sampleRate }.filter { $0 > 0 }
            let depth = span(depths, WebText.number)
            let rate = span(rates, kHz)
            if !kinds.isEmpty {
                if !depth.isEmpty, !rate.isEmpty { return "\(kinds) \(depth)/\(rate)" }
                if !depth.isEmpty { return "\(kinds) \(depth)-bit" }
                if !rate.isEmpty { return "\(kinds) \(rate) kHz" }
                return kinds
            }
        }
        let known = (formats ?? []).filter { !$0.isEmpty }.map { $0.uppercased() }.joined(separator: ", ")
        let kinds = known.isEmpty ? "FLAC" : known
        guard let totalSize, totalSize > 0 else { return kinds }
        let size = Sources.size(totalSize)
        return size.isEmpty ? kinds : "\(kinds) \u{00B7} \(size)"
    }

    /// The question's words: which album and what it is now, what takes its place and on what condition, what is kept,
    /// what happens when a copy fails, and that there is no undo.
    public struct Confirm: Sendable, Equatable {
        public let title: String
        public let lines: [String]
        public let action: String
        public let cancel: String
    }

    /// `confirmWords`: `songs` in the album's folder `path`; `has` the copy you have (`oldQuality`), `gets` the one picked
    /// (Sources.qualityText), `from` who it comes from.
    public static func confirmWords(album: String, artist: String, songs: Int, path: String, has: String, gets: String,
                                    from: String) -> Confirm {
        let named = JSText.trim(album)
        let by = JSText.trim(artist)
        let whose = named.isEmpty ? "this album" : named
        let lead = by.isEmpty ? whose : "\(whose) by \(by)"
        return Confirm(
            title: named.isEmpty ? "Replace this copy?" : "Replace this copy of \(named)?",
            lines: [
                "\(lead): \(songs) \(songs == 1 ? "song" : "songs"), \(has), in \(path).",
                "With \(gets) from \(from), if it passes deadwax's check for fake FLACs.",
                "When a copy passes, your old songs are deleted and the new ones take their places, keeping their file names, tags and pictures.",
                "If it fails, the next source is tried, up to three. Anything doubtful waits for your answer in Requests.",
                "There is no undo.",
            ],
            action: confirmAction, cancel: confirmCancel)
    }

    // MARK: Requests

    /// `replaceSection`: which heading a download that replaces a copy goes under - nil for one still coming, which goes
    /// where any download of its status does.
    public static func section(_ state: ReplaceState) -> RequestSection? {
        switch state {
        case .coming: return nil
        case .checking, .replacing: return .downloading
        case .replaced, .kept, .ended: return .done
        default: return .attention
        }
    }

    /// What the download is for: on one still on its way, and one that failed or was cancelled, whose buttons start it
    /// again - a download that deletes songs by itself when its copy passes never reads as an ordinary one.
    public static let toReplace = "To replace the copy in your library"
    /// A copy refused and the next source being asked - nothing to press meanwhile.
    public static let askingNext = "Asking the next source\u{2026}"
    /// What the meter's line ends with while the copy is checked, and while its songs are put in place...
    public static let checking = "checking this copy\u{2026}"
    public static let replacing = "replacing your songs\u{2026}"
    /// ...and a short word for each.
    public static let checkingBrief = "checking\u{2026}"
    public static let replacingBrief = "replacing\u{2026}"

    /// In the buttons' place for someone who can't answer.
    public static let replaceOff = "Answering this needs Look after the library - ask an admin."

    /// "Get and replace" that asked for nothing, as Sources says it - and why, for whoever runs deadwax.
    public static let notAsked = "Nothing was asked for: deadwax couldn't tell which album this copy would replace."
    public static let noFolderWhy = "the search's answer named no folder to replace - is the server older than this page?"
    /// ...in the app, which is no page.
    public static let noFolderWhyHere = "the search's answer named no folder to replace - is the server older than this app?"
    public static let otherSearchWhy = "the search on screen is for another folder than the one the question named"

    /// The row's question before Replace anyway, and its other answer.
    public static let replaceAnywayQuestion = "The check wasn't sure of this copy. Replace your songs with it anyway? There is no undo."
    public static let notNow = "Not now"
    /// deadwax's own 409 for an answer to a row that no longer shows what the download is (CHANGED_SINCE,
    /// src/routes/download.py), word for word: drawn as sent, and what tells it from its other refusals
    /// (tests/test_ios_find_another_requests.py holds the two to each other).
    public static let changedSince = "This download has changed since you looked. Look again, then answer."
    /// What VoiceOver calls the question: "Replace Dummy?" (JobCard.tsx).
    public static func questionLabel(_ title: String) -> String { "Replace \(title)?" }

    /// One answer's button. `asks`: pressed, the row asks first.
    public struct Button: Sendable, Equatable, Identifiable {
        public enum Kind: String, Sendable, Equatable { case main, secondary }
        public var answer: ReplaceAnswer
        public var label: String
        /// What it says while its answer is on its way.
        public var busy: String
        public var kind: Kind
        public var asks: Bool

        public var id: ReplaceAnswer { answer }
    }

    /// An answer's words in a state: "Replace anyway" of a copy held, "Try again" of one paused.
    static func button(_ answer: ReplaceAnswer, in state: ReplaceState) -> Button {
        switch answer {
        case .replace where state == .held:
            return Button(answer: answer, label: "Replace anyway", busy: "Replacing\u{2026}", kind: .main, asks: true)
        case .replace:
            return Button(answer: answer, label: "Try again", busy: "Trying again\u{2026}", kind: .main, asks: false)
        case .another:
            return Button(answer: answer, label: "Try another source", busy: "Trying another source\u{2026}", kind: .secondary,
                          asks: false)
        case .keep:
            return Button(answer: answer, label: "Keep what I have", busy: "Keeping yours\u{2026}", kind: .secondary, asks: false)
        case .finish:
            return Button(answer: answer, label: "Finish replacing", busy: "Finishing\u{2026}", kind: .main, asks: false)
        }
    }

    /// `replaceButtons`: the answers the server says are open, in the order it gives them - and with nothing else to
    /// press, the first the row's main button.
    public static func buttons(_ replaces: JobReplaces) -> [Button] {
        var buttons: [Button] = []
        for answer in replaces.answers {
            // Replace is a copy held's, or one paused's: in any other state the web has no words for it, so no button
            if answer == .replace, replaces.state != .held, replaces.state != .paused { continue }
            buttons.append(button(answer, in: replaces.state))
        }
        let main = buttons.contains { (button: Button) -> Bool in button.kind == .main }
        if !main, !buttons.isEmpty { buttons[0].kind = .main }
        return buttons
    }

    /// `countsLine`: a held copy's counts, from what the check kept of it: "Of its 11 songs: 2 look lossy, 3 borderline,
    /// 1 couldn't be checked." Nil with nothing to count.
    public static func countsLine(_ evidence: AudioCheckAlbum?) -> String? {
        guard let evidence, evidence.flacs > 0 else { return nil }
        let songs = evidence.flacs
        let unjudged = max(0, songs - evidence.judged - evidence.unreadable)
        var parts: [String] = []
        if evidence.lossy != 0 { parts.append("\(evidence.lossy) \(evidence.lossy == 1 ? "looks" : "look") lossy") }
        if evidence.padded != 0 { parts.append("\(evidence.padded) \(evidence.padded == 1 ? "is" : "are") 24-bit in name only") }
        if evidence.upsampled != 0 {
            parts.append("\(evidence.upsampled) \(evidence.upsampled == 1 ? "looks" : "look") upsampled")
        }
        if evidence.borderline != 0 { parts.append("\(evidence.borderline) borderline") }
        if evidence.unreadable != 0 { parts.append("\(evidence.unreadable) couldn't be read") }
        if unjudged != 0 { parts.append("\(unjudged) couldn't be checked") }
        guard !parts.isEmpty else { return nil }
        return "Of its \(songs) \(songs == 1 ? "song" : "songs"): \(parts.joined(separator: ", "))."
    }

    /// `checkRefused`: the check refused the copy this row is at - its notice is a refusal, not damage, from its own
    /// source.
    public static func checkRefused(_ job: DownloadJob) -> Bool {
        guard let notice = job.notice, notice.kind == "refused", let from = notice.from, !from.isEmpty,
              let username = job.username else { return false }
        return WebText.same(from, username)
    }

    /// `replaceRow`: the row of a download that replaces a copy - nil for any other. `answering`: the answer pressed and
    /// not yet seen in the row.
    public static func row(_ job: DownloadJob, answering: ReplaceAnswer? = nil) -> ReplaceRow? {
        guard let replaces = job.replaces else { return nil }
        let state = replaces.state
        let stopped = state == .failed || state == .cancelled
        var note: String?
        if state == .coming || stopped { note = toReplace }
        if state == .moving { note = askingNext }
        return ReplaceRow(state: state, peer: job.username ?? "", words: RequestWords.said(JSText.trim(replaces.words ?? "")),
                          detail: RequestWords.said(JSText.trim(replaces.detail ?? "")),
                          counts: state == .held ? countsLine(replaces.evidence) : nil, note: note,
                          buttons: buttons(replaces), same: stopped && !checkRefused(job), answering: answering)
    }

    /// `staysListed`: a download Clear done never takes - one that waits for an answer, or whose answer deadwax has yet to
    /// act on: its row is the only way to answer it, and the server keeps it.
    public static func staysListed(_ job: DownloadJob) -> Bool {
        guard let state = job.replaces?.state else { return false }
        return state.waits || state == .checking || state == .replacing
    }

    /// `replaceTone`: a done row's - amber for one that ended with nothing replaced.
    public static func tone(_ state: ReplaceState) -> RequestTone {
        state == .ended ? .warning : .plain
    }

    /// `DONE_FALLBACK`: what a settled row says when the server sent no sentence.
    public static func doneFallback(_ state: ReplaceState) -> String? {
        switch state {
        case .replaced: return "Replaced with another copy"
        case .kept: return "You kept the copy you have"
        case .ended: return "Nothing was replaced"
        default: return nil
        }
    }

    /// (The apps' own) A settled row in a chip's few words, drawn as they are - the Mac's Progress column
    /// (RequestWords.chipWords), the server's whole sentence its help. In the case of the chips beside them ("In your
    /// library"): Title Case is for buttons, menus and titles (App Design, 23 Dec).
    public static func chip(_ state: ReplaceState) -> String? {
        switch state {
        case .replaced: return "Replaced"
        case .kept: return "Kept yours"
        case .ended: return "Nothing replaced"
        default: return nil
        }
    }
}
