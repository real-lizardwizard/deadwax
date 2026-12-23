import Foundation

// What a Soulseek search is FOR, and the only ways a download is asked for from one (F4c - notes/ios.md "Find Another
// Copy, the ask (F4c)"; the web's lib/replaceCopy.ts, app/Sources.tsx and hooks/useCandidateSearch.ts `download`).
//
// Find Another Copy ends in a person's songs being deleted, with no undo, so what may be sent is a matter of types here,
// never of a check a button makes:
//
//  - A search's aim is fixed as it is made (SourcesFind): a Get, or another copy of ONE album folder (ReplaceTarget). It
//    belongs to the search, never read off an answer - Find's early answer, for a pressing already on its way, says
//    nothing of a replace - so Search Again, Try Again and deadwax coming back ask as it was asked.
//  - An answer is only ever read beside the search it answers (SourcesFound). An ordinary one makes a Get's body, which
//    has no `replaces` at all, whatever its answer carries; another copy's makes no body, only a question (CopyQuestion).
//    Beside the server's version as well: before 3.0.14 /enqueue dropped `replaces` without a word, and what it sent was
//    an ordinary download - so there no answer names a folder here, whatever it says (ReplaceCopy.offered).
//  - A question is made for one copy of that very answer: never of a person left out, never where the answer named no
//    folder. Said yes to, it gives one consent (CopyConsent, which nothing else can make), and the body is built from the
//    CONSENT'S own fields - the copy the question named, its files, the runners-up as they were shown then - so a list
//    sorted again or another answer landing under the question can't send another copy.
//  - And only for the search whose folder the question named, both spelled as the scan spelled it, compared to the code
//    unit: Swift's == takes a composed accent for a decomposed one, and those are two folders. What is SENT is the
//    server's own spelling, from its answer's `replaces.path`.

/// The album folder another copy would take the songs' places in, as the library's scan has it (Sources.tsx
/// `ReplaceTarget`).
public struct ReplaceTarget: Sendable, Equatable, Hashable {
    /// The folder, relative to the library, spelled as the scan spells it - what Find is asked about, as it is.
    public let path: String
    public let album: String
    public let artist: String
    public let songs: Int
    public let formats: [String]
    public let totalSize: Double

    /// `titled`: the album's name where the scan has none - MusicBrainz's.
    public init(_ album: ScanAlbum, titled: String = "") {
        path = album.path
        self.album = Credits.first(album.album, titled)
        artist = album.artist
        songs = album.trackCount
        formats = album.formats
        totalSize = album.totalSize
    }

    public static func == (one: ReplaceTarget, other: ReplaceTarget) -> Bool {
        WebText.same(one.path, other.path) && one.album == other.album && one.artist == other.artist
            && one.songs == other.songs && one.formats == other.formats && one.totalSize == other.totalSize
    }
}

/// What a search is for: the release searched for and filed as, and whether its download is a Get or takes the place of a
/// copy held. Made once, as the search is, and never changed.
public struct SourcesFind: Sendable, Equatable {
    public let release: GetRelease
    /// The album folder another copy is looked for of - nil for an ordinary Get.
    public let target: ReplaceTarget?

    /// An ordinary Get's.
    public init(_ release: GetRelease) {
        self.release = release
        target = nil
    }

    /// Another copy of the album in a folder.
    public init(_ release: GetRelease, replacing target: ReplaceTarget) {
        self.release = release
        self.target = target
    }

    public var replaces: Bool { target != nil }

    /// What Find is asked, every time this search runs: the folder with it for another copy, as the scan spells it.
    public func body(format: FormatPreference, queryOverride: String = "") -> FindCandidatesBody {
        FindCandidatesBody(release: release, format: format, queryOverride: queryOverride, replaces: target?.path)
    }

    /// The download a consent asks for - built from the consent's own fields, nothing of it from this search but the
    /// check that the folder the question named is the one searched for.
    public func replace(_ consent: CopyConsent) -> Result<EnqueueBody, NotAsked> {
        guard let target, WebText.same(target.path, consent.named) else { return .failure(.otherSearch) }
        guard !consent.path.isEmpty else { return .failure(.noFolder) }
        return .success(EnqueueBody(candidate: consent.candidate, release: consent.release, shown: consent.runnersUp,
                                    replaces: consent.path))
    }
}

/// Why nothing was asked for: `ReplaceCopy.notAsked` for anyone, and `why` for whoever runs deadwax.
public enum NotAsked: Error, Sendable, Equatable {
    /// The answer named no folder to replace, or the server is from before a download could replace one (3.0.14).
    case noFolder
    /// The search is another folder's than the one the question named.
    case otherSearch

    public var said: String { ReplaceCopy.notAsked }

    public var why: String {
        switch self {
        case .noFolder: return ReplaceCopy.noFolderWhyHere
        case .otherSearch: return ReplaceCopy.otherSearchWhy
        }
    }
}

/// A search's answer, beside the search it answers: everything Sources draws of it and every download asked from it.
public struct SourcesFound: Sendable, Equatable {
    public let find: SourcesFind
    /// The answer - in a search for another copy, with everyone it leaves out marked on their own cards (markingLeftOut),
    /// which is all the cards, their order, the best match and the question go by.
    public let answer: FindCandidatesAnswer
    /// The Format it was scored by.
    public let format: FormatPreference?
    /// The server takes a copy to replace one (ReplaceCopy.offered).
    private let offered: Bool

    /// `server`: the version of the deadwax that answered, as /me says it.
    public init(_ find: SourcesFind, answer: FindCandidatesAnswer, format: FormatPreference? = nil, server: String?) {
        self.find = find
        self.answer = find.replaces ? answer.markingLeftOut() : answer
        self.format = format
        offered = ReplaceCopy.offered(version: server)
    }

    public var release: GetRelease { find.release }

    /// What the store has of the pressing. Looking for another copy, the copy held is the point and no bar (Sources.tsx
    /// `stored`): only a download on its way stands in the sources' place, and the note that a download would fill a held
    /// part's gaps isn't true of a replace.
    public var store: StoreStateAnswer {
        guard find.replaces else { return answer.store }
        return StoreStateAnswer(held: nil, downloading: answer.store.downloading,
                                downloadingPart: answer.store.downloadingPart, otherPressings: answer.store.otherPressings)
    }

    /// Find's `replaces` - nil for an ordinary search, whatever its answer carries.
    public var replaces: FindReplaces? { find.replaces ? answer.replaces : nil }

    /// The folder as the server spells it: what a download for this copy sends, exactly. Nil where the answer named none,
    /// and from a server that wouldn't replace it if it were sent.
    var folder: String? {
        guard offered, let path = replaces?.path, !path.isEmpty else { return nil }
        return path
    }

    /// Another copy looked for on a server that doesn't know how (before 3.0.14): no folder to ask about, and not the
    /// early answer for a download on its way, which never names one. Said where the sources would be - no copy of this
    /// answer could be asked for. The button is off there first (ReplaceCopy.Offer.tooOld).
    public var notAsked: NotAsked? {
        find.replaces && folder == nil && answer.store.downloading == nil ? .noFolder : nil
    }

    /// The store's box in the sources' place (StoreLine.drawn) - with no Join under another copy's search: joining
    /// somebody's Get replaces nothing.
    public func box(floor: QualityFloor?, joins: Bool) -> StoreStatus? {
        StoreLine.drawn(store, floor: floor, joins: joins && !find.replaces)
    }

    /// Something stands where the sources would be: that box, or why no source of this answer could be asked for.
    public func stands(floor: QualityFloor?, joins: Bool) -> Bool {
        notAsked != nil || box(floor: floor, joins: joins) != nil
    }

    /// A person this search leaves out: the copy you have came from them, or theirs was refused before. Every card of
    /// this answer says so itself; a card of an earlier one, from before they were, goes by the people this one names.
    func leavesOut(_ candidate: Candidate) -> Bool {
        if candidate.leftOut != nil { return true }
        let people = replaces?.people ?? []
        return people.contains { (person: FindReplaces.Person) -> Bool in WebText.same(person.username, candidate.username) }
    }

    /// Why a source is left out, in the server's words - nil for one that isn't, and in an ordinary search.
    public func leftOutWords(_ candidate: Candidate) -> String? {
        find.replaces ? ReplaceCopy.leftOutWords(candidate.leftOut) : nil
    }

    // MARK: what may be asked for

    /// An ordinary Get's download of `candidate`, `shown` for its runners-up - nil in a search for another copy, which
    /// asks its question first.
    public func get(_ candidate: Candidate, shown: [Candidate]) -> EnqueueBody? {
        guard !find.replaces else { return nil }
        return EnqueueBody(candidate: candidate, release: find.release, shown: shown)
    }

    /// The question asked before `candidate` takes the album's place - nil in an ordinary search, for a person left out,
    /// for a card that isn't one of this answer's (a list from an earlier one), and where the answer named no folder.
    public func question(_ candidate: Candidate, shown: [Candidate]) -> CopyQuestion? {
        guard let target = find.target, let folder, !leavesOut(candidate) else { return nil }
        let key = Sources.key(candidate)
        guard let mine = answer.candidates.first(where: { WebText.same(Sources.key($0), key) }), !leavesOut(mine) else {
            return nil
        }
        let runnersUp = shown.filter { (each: Candidate) -> Bool in !leavesOut(each) }
        return CopyQuestion(target: target, path: folder, release: find.release, candidate: mine, runnersUp: runnersUp)
    }

    /// What this answer landing leads to (`Sources.autoPick`): nothing is ever picked in a search for another copy.
    public func autoPick(fresh: Bool, mode: GetMode, filters: CandidateFilters) -> AutoPick {
        guard !find.replaces else { return .off }
        return Sources.autoPick(fresh: fresh, mode: mode, answer: answer, release: find.release, filters: filters)
    }
}

/// The one question before a copy takes an album's place: which album, which copy of it, and what is sent if the answer is
/// yes - all as they stood when it was asked (Sources.tsx `confirming`, app/ReplaceConfirm.tsx).
public struct CopyQuestion: Sendable, Equatable, Identifiable {
    /// The album, as the scan has it.
    public let target: ReplaceTarget
    /// The folder as the server's answer spelled it.
    let path: String
    let release: GetRelease
    /// The copy picked, as its card showed it.
    public let candidate: Candidate
    /// The rest of the list as it was shown, nobody left out among them.
    let runnersUp: [Candidate]

    public var id: String { "\(path)\n\(Sources.key(candidate))" }

    /// What it says (`ReplaceCopy.confirmWords`): `files` the album's, once they have been read - until then, and when
    /// they can't be, what the scan knows. It never waits on them.
    public func words(files: [AlbumFile]?) -> ReplaceCopy.Confirm {
        let read = files ?? []
        return ReplaceCopy.confirmWords(
            album: target.album, artist: target.artist, songs: read.isEmpty ? target.songs : read.count, path: target.path,
            has: ReplaceCopy.oldQuality(files: files, formats: target.formats, totalSize: target.totalSize),
            gets: Sources.qualityText(candidate), from: candidate.username)
    }
}

/// "Get and Replace", pressed on one question: made by CopyAsking.yes alone.
public struct CopyConsent: Sendable, Equatable {
    /// The folder the question named, as the scan spells it.
    let named: String
    /// The same folder as the server's answer spelled it: what is sent.
    let path: String
    let release: GetRelease
    let candidate: Candidate
    let runnersUp: [Candidate]

    fileprivate init(_ question: CopyQuestion) {
        named = question.target.path
        path = question.path
        release = question.release
        candidate = question.candidate
        runnersUp = question.runnersUp
    }
}

/// The question as it stands on a Sources page: one at a time, answered once - and not before it could have been read. The
/// second tap of a double tap on a copy's Get can land on the red button as its sheet comes up, and songs would be deleted
/// for it with no undo: so a yes counts only `leastUp` after the question said it was up, by a time that only goes forward
/// (seconds). A press before that does nothing: the question stays, to be pressed again.
public struct CopyAsking: Sendable, Equatable {
    /// How long a question has been up before a yes to it counts, in seconds.
    public static let leastUp = 0.5

    /// The question up - nil for none.
    public private(set) var question: CopyQuestion?
    /// When it said it was up - nil until it has: its sheet still sliding in, however slowly.
    private var upAt: Double?

    public init() {}

    /// A copy's Get in a search for another copy. The question already up stays the question: its sheet has said it is up,
    /// and says it once.
    public mutating func ask(_ question: CopyQuestion) {
        guard self.question == nil else { return }
        self.question = question
        upAt = nil
    }

    /// `question`'s sheet has come up, its slide over. Only the question up now is up, and only its first word of it counts.
    public mutating func isUp(_ question: CopyQuestion, at now: Double) {
        guard self.question == question, upAt == nil else { return }
        upAt = now
    }

    /// "Get and Replace": the question's one consent, once it has been up for `leastUp`. The question is over with it, so a
    /// second press - its sheet still going down - has nothing to consent to.
    public mutating func yes(at now: Double) -> CopyConsent? {
        guard let question, let upAt, now - upAt >= Self.leastUp else { return nil }
        away()
        return CopyConsent(question)
    }

    /// Cancel, Escape, the sheet pulled down - and another answer landing under it, whose sources it isn't about.
    public mutating func away() {
        question = nil
        upAt = nil
    }
}
