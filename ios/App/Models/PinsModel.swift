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
@MainActor
@Observable
final class PinsModel {
    /// How long an answer in hand stands for a page that only asks whether its album or artist is pinned - the web's
    /// PINS_KEPT_MS.
    static let keptSeconds: TimeInterval = 30

    private(set) var book = PinBook()
    /// Edit's Done that deadwax wouldn't keep, in words - under the Pinned part, until the next change or a read.
    private(set) var problem: String?

    private let server: ServerModel
    @ObservationIgnored private var answeredAt: Date?
    /// The ask out, shared by a second ask while it is.
    @ObservationIgnored private var asking: Task<Void, Never>?
    /// The last of the line: each read and change runs once it has finished.
    @ObservationIgnored private var line: Task<Void, Never>?
    /// Moves on with every `reset`: an answer asked under an older one is dropped.
    @ObservationIgnored private var generation = 0

    init(server: ServerModel) {
        self.server = server
    }

    /// What shows: the server's word with each change on its way laid over it - nil until there is either.
    var pins: [Pin]? { book.shown }
    /// Whether the controls know what is pinned (or the first read failed, with nothing in hand).
    var known: Bool { book.known }
    /// deadwax's database keeps pins.
    var canSave: Bool { book.canSave }

    /// The pin of this album or artist, if it is pinned.
    func pin(of target: PinTarget?) -> Pin? {
        PinRules.pin(of: target, in: pins)
    }

    /// A new person: everything let go.
    func reset() {
        generation += 1
        book = PinBook()
        problem = nil
        answeredAt = nil
        asking = nil
        line = nil
    }

    // MARK: asking

    /// Asked of deadwax, in turn with the changes - `fresh`: whatever is in hand; else only when nothing younger than
    /// keptSeconds is. A second ask while one is out shares it. Never while deadwax can't be reached.
    func ask(fresh: Bool, online: Bool) {
        guard online, let client = server.client else { return }
        if asking != nil { return }
        if !fresh, book.confirmed != nil, let answeredAt, Date().timeIntervalSince(answeredAt) < Self.keptSeconds { return }
        let under = generation
        asking = inTurn { [weak self] () async -> Void in
            guard let self, under == self.generation else { return }
            let asked = self.book.send()
            do {
                let answer = try await client.pins()
                guard under == self.generation else { return }
                if self.book.take(answer, asked: asked) {
                    self.answeredAt = Date()
                    // the server's word, read afresh, is what shows now: an old "Not saved" no longer says anything of it
                    self.problem = nil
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

    /// Edit's Done on a Library page: the pins of `kind` in `draft`'s order (by key), those of `from` it left out
    /// unpinned - one PUT of the whole list as it leaves the server's word when it goes, with that word's own (`known`).
    /// Nothing when nothing changed. A refusal is said under the Pinned part ("Not saved. …").
    func arrange(_ kind: PinKind, draft: [String], from: [String], online: Bool) {
        guard online, let client = server.client, draft != from else { return }
        let op = PinOp.arrange(kind, draft: draft, from: from)
        let admin = server.access.seesDetail
        send(op, client: client) { [weak self] () async throws -> PinsAnswer in
            let word = self?.book.confirmed?.pins ?? []
            return try await client.savePins(PinRules.orderBody(PinRules.apply(op, to: word), made: word))
        } refused: { [weak self] (error: any Error) -> Void in
            self?.problem = ErrorWords.notice(PinWords.notSaved, error, admin: admin)
        } kept: {}
    }

    /// One pin let go from a list of them (the Mac sidebar's right-click Unpin) - as the web's Pinned removes one: the
    /// whole list without it, one PUT, whatever the pin still knows (a gone album's has neither Navidrome's id nor,
    /// always, a release for a toggle to name). A refusal says so in the app's notice, naming it.
    func unpin(_ pin: Pin, online: Bool, say: @escaping @MainActor (String) -> Void) {
        guard online, let client = server.client, !pin.pending else { return }
        guard book.canSave else {
            say(PinWords.unsaved(runs: server.access.seesDetail))
            return
        }
        let kind = (pins ?? []).filter { (one: Pin) -> Bool in one.kind == pin.kind && !one.pending }.map(\.key)
        let op = PinOp.arrange(pin.kind, draft: kind.filter { (key: String) -> Bool in key != pin.key }, from: kind)
        let admin = server.access.seesDetail
        send(op, client: client) { [weak self] () async throws -> PinsAnswer in
            let word = self?.book.confirmed?.pins ?? []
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
        problem = nil
        let under = generation
        _ = inTurn { [weak self] () async -> Void in
            guard let self, under == self.generation else { return }
            let asked = self.book.send()
            do {
                let answer = try await request()
                guard under == self.generation else { return }
                if self.book.take(answer, asked: asked) { self.answeredAt = Date() }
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
