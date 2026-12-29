import DeadwaxCore
import Foundation
import Observation

/// The person's pins (notes/ios.md "Pins in the apps (27 Nov)"; the web's app/usePins.ts): the albums and artists they
/// pinned, as deadwax keeps them (GET/PUT /deadwax/me/pins, POST .../toggle) - one model for the app, made once in
/// DeadwaxApp and shared by every page that reads it: the phone's Library (the Pinned parts of Albums and Artists), the
/// Mac's sidebar (its Pinned section), and every Pin control (the album's, the artist's and Get's bars, the •••, a
/// right-click, the Mac's toolbars). A pin made on one shows on the others at once.
///
/// - ASKED: afresh each time the Library's Albums or Artists shows (`ask(fresh: true)`) - the server checks each album's
///   Navidrome id as it answers, so an album re-filed since, or pinned on the web, is right when you look; else (a page
///   that only needs to know whether its album or artist is pinned, the sidebar) only when nothing is in hand or it is
///   older than PinsModel.keptSeconds. Never while deadwax can't be reached.
/// - A CHANGE shows at once and is sent behind it: what shows is the server's last word with each change on its way laid
///   over it (Core's PinBook), so a pin's row is in the Library from the tap; a change deadwax won't keep goes back to the
///   server's word and says so where it was made, in the app's one notice ("Couldn't pin Dummy. …", ErrorWords.notice).
///   Each toggle is one POST; Edit's Done is one PUT, of the whole list as it leaves the server's word when it goes, with
///   that word's own list (`known`), so a pin made on another device since keeps its place.
/// - ONE AT A TIME, and ONLY THE NEWEST ANSWER: every read and change goes in turn, each sent once the one before has
///   answered (`inTurn`) - and every ask takes a number as it goes, an answer taken only when it is newer than the one
///   taken last (PinBook.take), so an older one landing late is never drawn over a newer one.
/// - OFFLINE: nothing is sent - the controls are dimmed (PinControlState), and a change asked for anyway is refused here.
/// - A new person drops everything (`reset`, ServerModel.whenPersonChanges): an answer asked for under the last person
///   is neither taken nor drawn.
/// - KEPT ACROSS LAUNCHES (the review's fix 1): each person's last answer on disk (PinsFiles, Core's KeptPins), "no pins"
///   included - read back as the app opens, as the person changes and before each ask, and drawn at once, so the
///   Library's Pinned part and the sidebar come with the page rather than landing over it; deadwax's answer then
///   updates it in place. It is only drawn, never what a control acts on: the toggles wait for `known`, and a whole-list
///   PUT - Edit, the sidebar's Unpin - for `answered`, deadwax's own answer (the re-review's A: one made from the kept
///   list would undo a reorder made elsewhere since). Left on disk at a sign-out,
///   as the album lists are: it is only ever drawn for the person it was written for. A person's very first open on a
///   phone has nothing kept: that once, the part lands when deadwax answers.
/// - EDIT's list is kept here, by kind (`edits`), not in the part: Find typed into puts the part away, and a page left
///   and come back to, and Edit is still open as it was when the part comes back; Done offline keeps it open and says so.
///   A pin made while it is open - here, or on another device - joins it at the top once an answer has it (`joinEdits`).
@MainActor
@Observable
final class PinsModel {
    /// How long an answer in hand stands for a page that only asks whether its album or artist is pinned - the web's
    /// PINS_KEPT_MS.
    static let keptSeconds: TimeInterval = 30

    private(set) var book = PinBook()
    /// Edit's Done that deadwax wouldn't keep, in words, by kind - under the Pinned part, until the next change or a read;
    /// (Q17) while that Edit is open again, or held, until Done again or Cancel.
    private(set) var problems: [PinKind: String] = [:]
    /// Edit's list on each Library page while it is open (Core's PinEdit), by kind: until Done, or the person changes.
    private(set) var edits: [PinKind: PinEdit] = [:]

    private let server: ServerModel
    @ObservationIgnored private var answeredAt: Date?
    /// The ask out, shared by a second ask while it is.
    @ObservationIgnored private var asking: Task<Void, Never>?
    /// The last of the line: each read and change runs once it has finished.
    @ObservationIgnored private var line: Task<Void, Never>?
    /// Moves on with every `reset`: an answer asked under an older one is dropped.
    @ObservationIgnored private var generation = 0
    /// Each person's last answer on disk.
    @ObservationIgnored private let files: PinsFiles
    /// Whose kept answer the book was last given (nil: nobody's yet, or let go with a person).
    @ObservationIgnored private var keptFor: PinsFiles.Key?
    /// The last write to disk: each runs once the one before it has.
    @ObservationIgnored private var writing: Task<Void, Never>?

    init(server: ServerModel, files: PinsFiles = PinsFiles()) {
        self.server = server
        self.files = files
        // the last answer this phone had for whoever opens the app: drawn with the first page, before any ask
        restoreKept()
    }

    /// What shows: the server's word with each change on its way laid over it - nil until there is either.
    var pins: [Pin]? { book.shown }
    /// Whether the controls know what is pinned (or the first read failed, with nothing in hand) - what a toggle waits for.
    var known: Bool { book.known }
    /// deadwax has answered with the pins as they are now - what Edit and the sidebar's Unpin wait for (PinBook.answered).
    var answered: Bool { book.answered }
    /// deadwax's database keeps pins.
    var canSave: Bool { book.canSave }
    /// (Q17) Whether Edit can open on `kind`: never while its last Done is still out (PinBook.arranging).
    func canEdit(_ kind: PinKind) -> Bool { book.answered && !book.arranging(kind) }

    /// The pin of this album or artist, if it is pinned.
    func pin(of target: PinTarget?) -> Pin? {
        PinRules.pin(of: target, in: pins)
    }

    /// A new person: everything let go - and their own kept answer drawn, once ServerModel has them (another server
    /// changes the person before it says who: a turn later, so the last person's is never read for them).
    func reset() {
        generation += 1
        book = PinBook()
        problems = [:]
        edits = [:]
        answeredAt = nil
        asking = nil
        line = nil
        keptFor = nil
        Task { @MainActor [weak self] () -> Void in self?.restoreKept() }
    }

    // MARK: kept on disk

    /// Whose answer is kept where on disk: this server and whoever /me says is signed in - nil before it has said.
    private func diskKey() -> PinsFiles.Key? {
        guard let address = server.address, let me = server.me else { return nil }
        return PinsFiles.Key(server: address.key, user: me.user)
    }

    /// The person's last answer kept on disk, given to the book - once per person, read as it is asked for (a small
    /// file); drawn only while deadwax hasn't answered (PinBook.restore).
    private func restoreKept() {
        let key = diskKey()
        guard key != keptFor else { return }
        keptFor = key
        book.restore(key.flatMap { (one: PinsFiles.Key) -> PinsAnswer? in files.read(one) })
    }

    /// An answer taken, kept as `key`'s last - written after the one before it, off the main actor.
    private func keep(_ answer: PinsAnswer, as key: PinsFiles.Key?) {
        guard let key else { return }
        let before = writing
        let files = self.files
        let at = Int64((Date().timeIntervalSince1970 * 1000).rounded())
        writing = Task.detached(priority: .utility) { () async -> Void in
            await before?.value
            files.write(key, answer, at: at)
        }
    }

    // MARK: asking

    /// Asked of deadwax, in turn with the changes - `fresh`: whatever is in hand; else only when nothing younger than
    /// keptSeconds is. A second ask while one is out shares it. Never while deadwax can't be reached.
    func ask(fresh: Bool, online: Bool) {
        // what was kept for whoever is signed in now, drawn before anything is asked - offline too
        restoreKept()
        guard online, let client = server.client else { return }
        if asking != nil { return }
        if !fresh, book.confirmed != nil, let answeredAt, Date().timeIntervalSince(answeredAt) < Self.keptSeconds { return }
        let under = generation
        let disk = diskKey()
        asking = inTurn { [weak self] () async -> Void in
            guard let self, under == self.generation else { return }
            let asked = self.book.send()
            do {
                let answer = try await client.pins()
                guard under == self.generation else { return }
                if self.book.take(answer, asked: asked) {
                    self.keep(answer, as: disk)
                    self.joinEdits(answer)
                    self.answeredAt = Date()
                    // the server's word, read afresh, is what shows now: an old "Not saved" no longer says anything of it
                    self.letProblemsGo()
                }
            } catch {
                guard under == self.generation, !APIFailure.isCancellation(error) else { return }
                self.book.failed()
            }
        }
        let held = asking
        Task { @MainActor [weak self] () async -> Void in
            await held?.value
            if let self, self.asking == held { self.asking = nil }
        }
    }

    // MARK: changing

    /// Pin it (`on`) or unpin it - an album or an artist, by what it is: shown at once, sent as one POST in turn. A
    /// refusal says so in the app's notice, naming it; `outcome` (a menu, which closes as it is tapped) says what it did
    /// either way. Nothing while deadwax can't be reached, or for what can't be pinned.
    func set(_ target: PinTarget, pinned on: Bool, online: Bool, say: @escaping @MainActor (String) -> Void,
             outcome: Bool = false) {
        guard online, let client = server.client else { return }
        if on && !target.pinnable { return }
        guard book.canSave else {
            say(PinWords.unsaved(runs: server.access.seesDetail))
            return
        }
        let op: PinOp = on ? .pin(target, ref: book.pendingRef()) : .unpin(target)
        let body = PinRules.toggleBody(target, pinned: on)
        let admin = server.access.seesDetail
        send(op, client: client) { () async throws -> PinsAnswer in
            try await client.togglePin(body)
        } refused: { (error: any Error) -> Void in
            say(ErrorWords.notice(PinWords.couldnt(pin: on, target.name), error, admin: admin))
        } kept: {
            if outcome { say(PinWords.did(pin: on, target.name)) }
        }
    }

    // MARK: Edit

    /// Edit opened on a Library page, from `keys` (the part's pins of `kind`, in its order).
    func beginEdit(_ kind: PinKind, keys: [String]) {
        edits[kind] = PinEdit(keys)
    }

    /// A row of Edit's moved (`rows`: the keys its rows draw, in order) - PinEdit.move.
    func moveInEdit(_ kind: PinKind, from: Int, to: Int, rows: [String]) {
        edits[kind]?.move(from: from, to: to, rows: rows)
    }

    /// A row of Edit's unpinned - Done unpins it.
    func removeFromEdit(_ kind: PinKind, _ key: String) {
        edits[kind]?.remove(key)
    }

    /// deadwax's answer taken while Edit is open: each pin of that kind Edit didn't begin with - made here a moment ago,
    /// or on another device - joins its rows at the top, where deadwax puts a new pin (PinEdit.taking).
    private func joinEdits(_ answer: PinsAnswer) {
        for kind in Array(edits.keys) {
            guard var edit = edits[kind] else { continue }
            let keys = answer.pins.filter { (pin: Pin) -> Bool in pin.kind == kind }.map(\.key)
            if edit.taking(keys) { edits[kind] = edit }
            // (Q17) its Done was kept after all, the answer lost
            if edit.landed(in: keys) { cancelEdit(kind) }
        }
    }

    /// (Q17) Edit put away, nothing sent, and its line with it: Cancel, beside a Done that wasn't kept.
    func cancelEdit(_ kind: PinKind) {
        edits[kind] = nil
        problems[kind] = nil
    }

    /// The lines let go, but one whose Edit is still open unkept.
    private func letProblemsGo() {
        problems = problems.filter { (one: (key: PinKind, value: String)) -> Bool in edits[one.key]?.unkept == true }
    }

    /// Edit's Done on a Library page: the pins of `kind` in its draft's order (by key), those it began with and left
    /// out unpinned - one PUT of the whole list as it leaves the word in hand when it goes, with that word's own
    /// (`known`). Nothing sent when nothing changed. While deadwax can't be reached Edit stays open, its changes kept,
    /// and says so under the part ("Not saved. Can't connect to deadwax. …") - Done again once it can. A refusal is said
    /// there too ("Not saved. …"), (Q17) with Edit open again as it was sent - but never over one opened since.
    func arrange(_ kind: PinKind, online: Bool) {
        guard let edit = edits[kind] else { return }
        guard online, let client = server.client else {
            edits[kind]?.held()
            problems[kind] = PinWords.notSavedOffline
            return
        }
        cancelEdit(kind)
        guard edit.changed else { return }
        let op = PinOp.arrange(kind, draft: edit.draft, from: edit.from)
        let admin = server.access.seesDetail
        send(op, client: client) { [weak self] () async throws -> PinsAnswer in
            let word = self?.book.word ?? []
            return try await client.savePins(PinRules.orderBody(PinRules.apply(op, to: word), made: word))
        } refused: { [weak self] (error: any Error) -> Void in
            guard let self else { return }
            self.problems[kind] = ErrorWords.notice(PinWords.notSaved, error, admin: admin)
            guard self.edits[kind] == nil else { return }
            var back = edit
            back.refused(over: (self.book.word ?? []).filter { (pin: Pin) -> Bool in pin.kind == kind }.map(\.key))
            self.edits[kind] = back
        } kept: {}
    }

    /// One pin let go from a list of them (the Mac sidebar's right-click Unpin) - as the web's Pinned removes one: the
    /// whole list without it, one PUT, whatever the pin still knows (a gone album's has neither Navidrome's id nor,
    /// always, a release for a toggle to name). A refusal says so in the app's notice, naming it. Only once deadwax has
    /// answered (`answered`): made from the kept list, it would undo a reorder made elsewhere since.
    func unpin(_ pin: Pin, online: Bool, say: @escaping @MainActor (String) -> Void) {
        guard online, let client = server.client, !pin.pending, book.answered else { return }
        guard book.canSave else {
            say(PinWords.unsaved(runs: server.access.seesDetail))
            return
        }
        let kind = (pins ?? []).filter { (one: Pin) -> Bool in one.kind == pin.kind && !one.pending }.map(\.key)
        let op = PinOp.arrange(pin.kind, draft: kind.filter { (key: String) -> Bool in key != pin.key }, from: kind)
        let admin = server.access.seesDetail
        send(op, client: client) { [weak self] () async throws -> PinsAnswer in
            let word = self?.book.word ?? []
            return try await client.savePins(PinRules.orderBody(PinRules.apply(op, to: word), made: word))
        } refused: { (error: any Error) -> Void in
            say(ErrorWords.notice(PinWords.couldnt(pin: false, pin.label), error, admin: admin))
        } kept: {}
    }

    /// One change: laid over the word at once, sent in turn, its answer - every pin - taken as the server's word when it
    /// is the newest; the change settled either way.
    private func send(_ op: PinOp, client: DeadwaxClient, request: @escaping @MainActor () async throws -> PinsAnswer,
                      refused: @escaping @MainActor (any Error) -> Void, kept: @escaping @MainActor () -> Void) {
        let id = book.lay(op)
        letProblemsGo()
        let under = generation
        let disk = diskKey()
        _ = inTurn { [weak self] () async -> Void in
            guard let self, under == self.generation else { return }
            let asked = self.book.send()
            do {
                let answer = try await request()
                guard under == self.generation else { return }
                if self.book.take(answer, asked: asked) {
                    self.keep(answer, as: disk)
                    self.joinEdits(answer)
                    self.answeredAt = Date()
                }
                self.book.settle(id)
                kept()
            } catch {
                guard under == self.generation else { return }
                self.book.settle(id)
                if !APIFailure.isCancellation(error) { refused(error) }
            }
        }
    }

    /// `work` run once everything asked before it has finished, answered or not.
    private func inTurn(_ work: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let before = line
        let task = Task { @MainActor () async -> Void in
            await before?.value
            await work()
        }
        line = task
        return task
    }
}

/// How a Pin control is drawn and what its tap does, from the model and the page (every control's - the phone's bar
/// glyph, the Mac's toolbar button, a menu's item): pinned or not; usable - deadwax in reach, what it pins known, the
/// pins answered (or the first read failed); and, with deadwax's database unable to keep pins, drawn dimmed with a tap
/// that says why (`tappable`, `unsaved`). Offline nothing is tappable: nothing is sent.
struct PinControlState: Equatable {
    let pinned: Bool
    let usable: Bool
    let unsaved: Bool
    /// Its tap does something: pins or unpins - or, deadwax's database unable to keep pins, says why.
    let tappable: Bool

    @MainActor
    init(_ target: PinTarget?, pins: PinsModel, online: Bool) {
        let isPinned = pins.pin(of: target) != nil
        let cannotSave = !pins.canSave
        let canUse = online && pins.known && target.map { (one: PinTarget) -> Bool in isPinned || one.pinnable } == true
        pinned = isPinned
        unsaved = cannotSave
        usable = canUse
        tappable = canUse || (online && pins.known && target != nil && cannotSave)
    }
}

/// Each person's last pins answer on disk (the review's fix 1): Core's KeptPins - which says where it goes and which
/// bytes may be drawn for whom - written and read here. In Application Support/deadwax/<server>/pins/, beside the album
/// lists (AlbumIndexFiles), excluded from backup: it is all deadwax's to send again. Read on the main actor as it is
/// asked for - one small file, as ServerModel reads its kept /me - and written off it, in turn (PinsModel.keep). A file
/// read back that isn't this person's answer - another version, unreadable, another name come to the same file - is
/// deleted and is none. A failure to write only means the next open waits for deadwax, as before.
struct PinsFiles: Sendable {
    /// Whose answer, on which server (ServerAddress.key, /me's `user`).
    struct Key: Sendable, Hashable {
        let server: String
        let user: String
    }

    let base: URL?

    init(base: URL? = AlbumIndexFiles.defaultBase()) {
        self.base = base
    }

    /// The answer kept for `key`, or nil.
    func read(_ key: Key) -> PinsAnswer? {
        guard let url = file(key), let data = try? Data(contentsOf: url) else { return nil }
        guard let kept = KeptPins.read(data, server: key.server, user: key.user) else {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        return kept.answer
    }

    /// `answer` kept as `key`'s, in place of the one before (written whole, then moved into place).
    func write(_ key: Key, _ answer: PinsAnswer, at: Int64) {
        guard let folder = folder(key), let url = file(key) else { return }
        let kept = KeptPins(server: key.server, user: key.user, at: at, answer: answer)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            Self.excludeFromBackup(folder)
            try kept.encoded().write(to: url, options: .atomic)
            Self.excludeFromBackup(url)
        } catch {
            // not kept: the next open waits for deadwax
        }
    }

    private func folder(_ key: Key) -> URL? {
        guard let base else { return nil }
        return KeptPins.folder(server: key.server).reduce(base) { $0.appendingPathComponent($1, isDirectory: true) }
    }

    private func file(_ key: Key) -> URL? {
        folder(key)?.appendingPathComponent(KeptPins.fileName(user: key.user), isDirectory: false)
    }

    private static func excludeFromBackup(_ url: URL) {
        var url = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }
}
