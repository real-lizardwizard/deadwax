import Foundation
import Testing
@testable import DeadwaxCore

/// People's page as Core decides it (Phase 8, slice 11): who is offered it, the idle unlock, the read tickets, each
/// write from its tap to its re-read, a refusal of kind "locked", what a failure means, what is sent, and that no
/// password is ever said when printed or dumped.
@Suite struct PeopleFlowTests {
    static let server = try! ServerAddress.parse("192.168.3.20:8090").get()

    static func answered(_ status: Int, _ detail: String? = nil, kind: String? = nil, fix: String? = nil,
                         path: String = "/people/create") -> APIFailure {
        .answered(.init(status: status, method: "POST", path: path, detail: detail, kind: kind, fix: fix))
    }

    static func ethan(admin: Bool = false, ticks: PeopleTicks? = PeopleTicks(request: true),
                      can: PeopleCan = PeopleCan()) -> PeoplePerson {
        PeoplePerson(id: "nd-ethan", user: "ethan", name: "Ethan", admin: admin, libraries: 1,
                     permissions: admin ? nil : ticks, can: can)
    }

    static let you = PeoplePerson(id: "nd-james", user: "james", name: "James", admin: true, you: true,
                                  can: PeopleCan(reset: "That's you - change your own password in Settings → Account → Change password.",
                                                 remove: "deadwax doesn't remove the account you're signed in with.",
                                                 admin: "You can't take away your own admin role.",
                                                 permissions: "That's you - an admin has every permission."))

    static func list(_ people: [PeoplePerson] = [you, ethan()], known: [PeopleKnownOnly] = []) -> PeopleState {
        PeopleState(on: true, available: true, locked: false, you: "james", account: "demo", people: people, knownOnly: known)
    }

    static let locked = PeopleState(on: true, available: true, locked: true, you: "james", account: "demo")

    /// A flow with the list read and landed.
    static func listed(_ state: PeopleState = list(), now: Double = 100) -> PeopleFlow {
        var flow = PeopleFlow()
        let ticket = flow.readBegan()
        _ = flow.readEnded(ticket, .answered(state), now: now)
        return flow
    }

    // MARK: who is offered it

    /// Manage's row: a Navidrome admin's with logins on (permissions.ts `managing().people`); the page itself opens on
    /// the permission alone, and says why it can't work with logins off.
    @Test func whoIsOfferedPeople() {
        let cases: [(Access, offered: Bool, allowed: Bool)] = [
            (Access(user: "james", permissions: Access.all, on: true, unverified: false, admin: true), true, true),
            (Access(user: "local", permissions: Access.all, on: false, unverified: false, admin: true), false, true),
            (Access(user: "ethan", permissions: [.request, .edit], on: true, unverified: false, admin: false), false, false),
            (Access(user: "ethan", permissions: [], on: true, unverified: false, admin: false), false, false),
            (Access(user: "deadwax", permissions: Access.all, on: true, unverified: false, admin: true), true, true),
            (Access(user: "maya", permissions: [.people], on: true, unverified: false, admin: false), true, true),
            (Access(user: "maya", permissions: [.people], on: false, unverified: false, admin: false), false, true),
        ]
        for (access, offered, allowed) in cases {
            #expect(People.offered(access) == offered, "\(access.user), on \(access.on): offered")
            #expect(People.allowed(access) == allowed, "\(access.user), on \(access.on): allowed")
            #expect(Managing.tools(access).contains(.people) == offered, "\(access.user): Manage's row")
        }
    }

    // MARK: the idle unlock

    @Test func theIdleCheckComesAfterTheServersUnlockRunsOut() {
        #expect(People.unlockIdleSeconds == Double(People.unlockIdleMinutes * 60))
        #expect(People.idleCheckSeconds > People.unlockIdleSeconds)
        #expect(!People.idleDue(answeredAt: nil, now: 10_000))
        #expect(!People.idleDue(answeredAt: 100, now: 100 + People.idleCheckSeconds - 0.001))
        #expect(People.idleDue(answeredAt: 100, now: 100 + People.idleCheckSeconds))
        var flow = Self.listed(now: 100)
        #expect(flow.answeredAt == 100 && flow.idleDue(now: 100 + People.idleCheckSeconds))
        // a write's answer is a use of the unlock: the clock starts again
        let (ticket, _) = flow.beginForget(PeopleKnownOnly(user: "gone"), online: true, signInOver: false)!
        _ = flow.ended(ticket, .done(.forgot), now: 500, signInOver: false, origin: "", device: .iPhone)
        #expect(flow.answeredAt == 500 && !flow.idleDue(now: 100 + People.idleCheckSeconds))
        // locked: nothing to check
        var locked = PeopleFlow()
        let read = locked.readBegan()
        _ = locked.readEnded(read, .answered(Self.locked), now: 100)
        #expect(locked.answeredAt == nil && !locked.idleDue(now: 100_000))
    }

    /// (review) One idle read per answer: a read sent while the check is due that fails - People's 403 (demoted while
    /// away), a proxy's 502 while deadwax restarts, a 5xx, no answer, a 401, called off - arms no other until an answer
    /// lands, so it never loops (and never keeps the unlock alive by asking).
    @Test func aFailedIdleReadNeverArmsAnother() {
        let due = 100 + People.idleCheckSeconds + 60
        let offline = APIFailure.offline(.init(server: Self.server, method: "GET", path: "/people",
                                               reason: "The request timed out.", device: .iPhone))
        let failures: [PeopleRead] = [
            People.readOutcome(of: Self.answered(403, "Not yours.", path: "/people"), admin: false),
            People.readOutcome(of: Self.answered(502, nil, path: "/people"), admin: true),
            People.readOutcome(of: Self.answered(500, "Navidrome didn't answer.", path: "/people"), admin: false),
            People.readOutcome(of: offline, admin: false),
            .signedOut,
            .cancelled,
        ]
        #expect(failures[0] == .failed(words: People.peopleOnly, askMe: true))
        for failure in failures {
            var flow = Self.listed(now: 100)
            #expect(flow.idleWait(now: 100) == People.idleCheckSeconds)
            #expect(flow.idleWait(now: due) == 0 && flow.idleDue(now: due))
            let ticket = flow.readBegan(now: due)
            #expect(flow.idleAskedFor == 100 && !flow.idleDue(now: due), "the read sent is the check")
            #expect(flow.readEnded(ticket, failure, now: due + 1) != nil)
            #expect(flow.idleWait(now: due + 1) == nil, "\(failure): nothing armed at 0 s")
            #expect(!flow.idleDue(now: due + 1) && !flow.idleDue(now: due + 100_000), "\(failure)")
            // asked again by hand (a pull, the app back) and failing again: still nothing armed
            let again = flow.readBegan(now: due + 2)
            _ = flow.readEnded(again, failure, now: due + 3)
            #expect(flow.idleWait(now: due + 3) == nil && flow.idleAskedFor == 100, "\(failure)")
            // an answer arms it afresh, a full wait away
            let fresh = flow.readBegan(now: due + 4)
            _ = flow.readEnded(fresh, .answered(Self.list()), now: due + 5)
            #expect(flow.idleWait(now: due + 5) == People.idleCheckSeconds && !flow.idleDue(now: due + 5))
            #expect(flow.idleDue(now: due + 5 + People.idleCheckSeconds), "\(failure)")
        }
        // a read sent before the check is due is no check: one that fails leaves it armed as it was
        var early = Self.listed(now: 100)
        let pull = early.readBegan(now: 200)
        _ = early.readEnded(pull, .failed(words: People.readFailed, askMe: false), now: 201)
        #expect(early.idleAskedFor == nil && early.idleWait(now: 201) == People.idleCheckSeconds - 101)
        // a write's answer is an answer too: the check armed again from it
        var wrote = Self.listed(now: 100)
        let sent = wrote.readBegan(now: due)
        _ = wrote.readEnded(sent, .failed(words: People.readFailed, askMe: false), now: due)
        #expect(wrote.idleWait(now: due) == nil)
        let (forget, _) = wrote.beginForget(PeopleKnownOnly(user: "gone"), online: true, signInOver: false)!
        _ = wrote.ended(forget, .done(.forgot), now: due + 10, signInOver: false, origin: "", device: .iPhone)
        #expect(wrote.idleWait(now: due + 10) == People.idleCheckSeconds)
        // People left: the next opening starts afresh
        wrote.left()
        #expect(wrote.idleAskedFor == nil && wrote.idleWait(now: due + 20) == nil)
    }

    // MARK: reads

    @Test func onlyTheNewestReadLandsAndNothingWritesBeforeOne() {
        var flow = PeopleFlow()
        #expect(flow.view == .asking && !flow.canWrite(online: true, signInOver: false))
        let first = flow.readBegan(), second = flow.readBegan()
        #expect(flow.readEnded(first, .answered(Self.list()), now: 1) == nil, "an older read is dropped")
        #expect(flow.view == .asking)
        #expect(flow.readEnded(second, .answered(Self.list()), now: 1) == PeopleAfter(read: false))
        #expect(flow.view == .list && flow.real && flow.canWrite(online: true, signInOver: false))
        #expect(!flow.canWrite(online: false, signInOver: false) && !flow.canWrite(online: true, signInOver: true))
        _ = flow.readBegan()
        #expect(!flow.canWrite(online: true, signInOver: false), "nothing writes while a read is out")
        var gone = Self.listed()
        gone.outOfReach()
        #expect(!gone.real && !gone.canWrite(online: true, signInOver: false), "out of reach: a read must land again")
    }

    @Test func aFailedReadSaysSoAndA403AsksMeAgain() {
        var flow = PeopleFlow()
        let ticket = flow.readBegan()
        let read = People.readOutcome(of: Self.answered(500, nil, path: "/people"), admin: false)
        guard case .failed(let words, false) = read else {
            Issue.record("a 500 is a failed read: \(read)")
            return
        }
        #expect(words.hasPrefix(People.readFailed))
        #expect(flow.readEnded(ticket, read, now: 1) == PeopleAfter(read: false))
        #expect(flow.readProblem == words && flow.view == .asking)
        let refused = People.readOutcome(of: Self.answered(403, "That's People.", path: "/people"), admin: false)
        #expect(refused == .failed(words: People.peopleOnly, askMe: true))
        #expect(People.readOutcome(of: Self.answered(401, nil, path: "/people"), admin: false) == .signedOut)
        #expect(People.readOutcome(of: CancellationError(), admin: false) == .cancelled)
        // Navidrome saying they aren't one of its admins any more: /me asked again
        var notAdmin = PeopleFlow()
        let asked = notAdmin.readBegan()
        let answer = PeopleState(on: true, available: false, locked: false, problem: "Navidrome says you aren't its admin.",
                                 you: "james")
        #expect(notAdmin.readEnded(asked, .answered(answer), now: 1) == PeopleAfter(askMe: true, read: false))
        #expect(notAdmin.view == .unavailable)
    }

    // MARK: unlock

    @Test func unlockSendsThePasswordAndKeepsNone() {
        var flow = PeopleFlow()
        let read = flow.readBegan()
        _ = flow.readEnded(read, .answered(Self.locked), now: 1)
        #expect(flow.view == .locked && !flow.canUnlock(online: true, signInOver: false), "nothing typed, no Unlock")
        flow.unlockPassword = "james-navidrome-pw"
        #expect(flow.canUnlock(online: true, signInOver: false) && !flow.canUnlock(online: true, signInOver: true))
        let (ticket, body) = flow.beginUnlock(online: true, signInOver: false)!
        #expect(body.password == "james-navidrome-pw" && flow.unlockPassword.isEmpty, "emptied as it is sent")
        #expect(flow.beginUnlock(online: true, signInOver: false) == nil, "one at a time")
        let after = flow.ended(ticket, .refused(words: "That isn't the password you signed in with.", kind: "not_your_password",
                                                fix: nil, askMe: false), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(after == PeopleAfter(announce: "That isn't the password you signed in with.", askMe: false, read: true))
        #expect(flow.focusUnlock == 1 && flow.said(at: .unlock)?.problem == true && flow.view == .locked)
        flow.typed(at: .unlock)
        #expect(flow.said == nil, "typing again clears what was said of the last try")
        flow.unlockPassword = "right-one-now"
        let (again, _) = flow.beginUnlock(online: true, signInOver: false)!
        let done = flow.ended(again, .done(.unlocked), now: 3, signInOver: false, origin: "", device: .iPhone)
        #expect(done?.read == true && done?.announce == nil && flow.said == nil, "the list read again says it")
        #expect(flow.ended(again, .done(.unlocked), now: 3, signInOver: false, origin: "", device: .iPhone) == nil, "once")
    }

    @Test func lockShowsUnlockPeopleAtOnce() {
        var flow = Self.listed()
        flow.add = PeopleAddForm(user: "maya", name: "Maya", password: "maya-pass-1", again: "maya-pass-1")
        let ticket = flow.beginLock(online: true, signInOver: false)!
        _ = flow.ended(ticket, .done(.locked), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(flow.view == .locked && flow.state?.people.isEmpty == true)
        #expect(flow.add.user == "maya" && flow.add.password.isEmpty && flow.add.again.isEmpty)
    }

    // MARK: a refusal of kind "locked"

    /// The unlock ran out (or Navidrome asked for the password again): Unlock People back at once, nobody listed, every
    /// password emptied - and what's safe to keep kept: a new person's names, the name typed to remove someone, each
    /// person's unsaved ticks.
    @Test func lockedAgainKeepsWhatsSafeAndNoPassword() {
        var flow = Self.listed()
        let ethan = Self.ethan()
        flow.tick(ethan, .edit, true)
        flow.open(.add)
        flow.add = PeopleAddForm(user: "maya", name: "Maya", password: "maya-pass-1", again: "maya-pass-1")
        let (ticket, body) = flow.beginCreate(online: true, signInOver: false)!
        #expect(body.user == "maya" && body.password == "maya-pass-1")
        let words = "Unlock People with your Navidrome password."
        let after = flow.ended(ticket, People.outcome(of: Self.answered(409, words, kind: "locked"), failed: People.createFailed,
                                                      admin: true),
                               now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(after?.read == true && after?.announce == words)
        #expect(flow.view == .locked && flow.state?.people.isEmpty == true && flow.state?.knownOnly.isEmpty == true)
        #expect(flow.add.user == "maya" && flow.add.name == "Maya")
        #expect(flow.add.password.isEmpty && flow.add.again.isEmpty && flow.unlockPassword.isEmpty)
        #expect(flow.sheet == .add && flow.said(at: .add)?.words == words)
        #expect(flow.drafts["nd-ethan"]?.ticks.edit == true, "the ticks wait for the list")
        #expect(!flow.canCreate(online: true, signInOver: false), "nothing writes until it is unlocked again")
        // unlocked again, the same list: the ticks are still there to save
        let read = flow.readBegan()
        _ = flow.readEnded(read, .answered(Self.list()), now: 3)
        #expect(flow.dirty(ethan) && flow.ticks(for: ethan)?.edit == true)
    }

    // MARK: each write, and its re-read

    @Test func makeAccountSaysWhatToTellThemAndEmptiesTheForm() {
        var flow = Self.listed()
        flow.open(.add)
        flow.add = PeopleAddForm(user: " Maya ", name: " Maya Long ", password: "maya-pass-1", again: "maya-pass-1")
        #expect(flow.canCreate(online: true, signInOver: false))
        let (ticket, body) = flow.beginCreate(online: true, signInOver: false)!
        #expect(body.user == "maya" && body.name == "Maya Long" && body.passwordAgain == "maya-pass-1")
        #expect(flow.writing(.create) && !flow.canWrite(online: true, signInOver: false))
        let origin = People.origin(Self.server)
        let after = flow.ended(ticket, .done(.made(user: "maya", warning: "Navidrome gives them no library.")), now: 2,
                               signInOver: false, origin: origin, device: .iPhone)!
        let said = flow.said(at: .add)!
        #expect(said.words == People.madeWords("maya", origin: "http://192.168.3.20:8090") && !said.problem)
        #expect(said.warning == "Navidrome gives them no library.")
        #expect(after.announce == said.words + " Navidrome gives them no library." && after.read && !after.askMe)
        #expect(flow.add.isEmpty && flow.sheet == .add && !flow.real, "the form emptied; the list is read again first")
        // an answer naming nobody says the name sent
        var unnamed = Self.listed()
        unnamed.add = PeopleAddForm(user: "zoe", password: "zoe-pass-12", again: "zoe-pass-12")
        let (again, _) = unnamed.beginCreate(online: true, signInOver: false)!
        _ = unnamed.ended(again, .done(.made(user: "", warning: nil)), now: 2, signInOver: false, origin: "http://x", device: .iPhone)
        #expect(unnamed.said?.words == People.madeWords("zoe", origin: "http://x"))
    }

    @Test func resetSaysWhoWasSignedOutAndKeepsNoPassword() {
        var flow = Self.listed()
        let ethan = Self.ethan()
        flow.open(.reset(ethan.id))
        flow.resetPasswords = PeoplePasswords(password: "ethan-new-pw", again: "ethan-new-pw")
        #expect(flow.canReset(ethan, online: true, signInOver: false))
        #expect(!flow.canReset(Self.you, online: true, signInOver: false), "refused for you, and not your sheet")
        let (ticket, body) = flow.beginReset(ethan, online: true, signInOver: false)!
        #expect(body.user == "ethan" && body.password == "ethan-new-pw" && body.passwordAgain == "ethan-new-pw")
        _ = flow.ended(ticket, .done(.reset(user: "ethan", signedOut: 2)), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(flow.resetPasswords.isEmpty && flow.sheet == nil)
        #expect(flow.said(at: .person(ethan.id))?.words == People.resetWords("ethan", signedOut: 2))
    }

    @Test func theFlipAsksMeAgainWhateverCameOfIt() {
        var flow = Self.listed()
        let ethan = Self.ethan()
        let (ticket, body) = flow.beginFlip(ethan, online: true, signInOver: false)!
        #expect(body == PeopleAdminBody(user: "ethan", admin: true))
        let after = flow.ended(ticket, .done(.admin(user: "ethan", admin: true)), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(after?.askMe == true && flow.said(at: .person(ethan.id))?.words == "ethan is an admin now.")
        var failed = Self.listed()
        let (again, _) = failed.beginFlip(ethan, online: true, signInOver: false)!
        let unknown = failed.ended(again, .unknown(words: EditWords.mayHaveFinished), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(unknown?.askMe == true && unknown?.read == true)
        var yours = Self.listed()
        #expect(yours.beginFlip(Self.you, online: true, signInOver: false) == nil, "you can't flip yourself")
    }

    @Test func removeLeavesTheirPage() {
        var flow = Self.listed()
        let ethan = Self.ethan()
        flow.tick(ethan, .server, true)
        flow.open(.remove(ethan.id))
        flow.removeTyped = "Ethan"
        #expect(!flow.canRemove(ethan, online: true, signInOver: false), "another case isn't their name")
        flow.removeTyped = "ethan"
        var yours = Self.listed()
        yours.open(.remove(Self.you.id))
        yours.removeTyped = "james"
        #expect(yours.beginRemove(Self.you, online: true, signInOver: false) == nil, "nor can you remove yourself")
        let (ticket, body) = flow.beginRemove(ethan, online: true, signInOver: false)!
        #expect(body == PeopleRemoveBody(user: "ethan", confirm: "ethan"))
        let after = flow.ended(ticket, .done(.removed), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(after?.leave == ethan.id && flow.sheet == nil && flow.removeTyped.isEmpty && flow.drafts.isEmpty)
        #expect(flow.said(at: .list)?.words == People.removed("ethan"))
    }

    @Test func forgetAndSaveSayWhatTheWebSays() {
        var flow = Self.listed(Self.list(known: [PeopleKnownOnly(user: "gone", library: 3)]))
        let (ticket, body) = flow.beginForget(flow.state!.knownOnly[0], online: true, signInOver: false)!
        #expect(body == PeopleForgetBody(user: "gone"))
        let refused = People.outcome(of: Self.answered(404, "deadwax keeps nothing for gone.", kind: "not_found"),
                                     failed: People.forgetFailed, admin: false)
        _ = flow.ended(ticket, refused, now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(flow.said(at: .known("gone"))?.words == "deadwax keeps nothing for gone." && flow.view == .list)
        // Save: only a change, all five sent
        var save = Self.listed()
        let ethan = Self.ethan()
        #expect(!save.canSave(ethan, online: true, signInOver: false), "nothing changed")
        save.tick(ethan, .library, true)
        #expect(save.canSave(ethan, online: true, signInOver: false))
        let (saved, sent) = save.beginSave(ethan, online: true, signInOver: false)!
        #expect(sent == PeoplePermissionsBody(user: "ethan", PeopleTicks(request: true, library: true)))
        _ = save.ended(saved, .done(.saved), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(save.said(at: .person(ethan.id))?.words == People.savedWords("ethan", device: .iPhone))
        // the list read again with the saved ticks: the draft goes
        let read = save.readBegan()
        _ = save.readEnded(read, .answered(Self.list([Self.you, Self.ethan(ticks: PeopleTicks(request: true, library: true))])),
                           now: 3)
        #expect(save.drafts.isEmpty)
        // an admin's boxes and a refused row's can't be ticked
        var admin = Self.listed()
        admin.tick(Self.you, .edit, true)
        #expect(admin.drafts.isEmpty && !People.savesPermissions(Self.you))
    }

    @Test func aWriteEndingUnderTheSignInSaysNothingAndA401ReadsNothing() {
        var flow = Self.listed()
        let (ticket, _) = flow.beginForget(PeopleKnownOnly(user: "gone"), online: true, signInOver: false)!
        let after = flow.ended(ticket, .done(.forgot), now: 2, signInOver: true, origin: "", device: .iPhone)
        #expect(after?.announce == nil && after?.read == true, "the sign-in says what happened")
        var signedOut = Self.listed()
        signedOut.open(.add)
        signedOut.add = PeopleAddForm(user: "maya", password: "maya-pass-1", again: "maya-pass-1")
        let (create, _) = signedOut.beginCreate(online: true, signInOver: false)!
        let ended = signedOut.ended(create, People.outcome(of: Self.answered(401, "Signed out."), failed: "", admin: false),
                                    now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(ended?.read == false && ended?.announce == nil && signedOut.add.password.isEmpty)
        #expect(signedOut.sheet == nil, "a sheet would stand over the sign-in")
        #expect(signedOut.add.user == "maya", "the names are safe to keep")
        var cancelled = Self.listed()
        let lock = cancelled.beginLock(online: true, signInOver: false)!
        #expect(cancelled.ended(lock, .cancelled, now: 2, signInOver: false, origin: "", device: .iPhone)?.read == true)
    }

    @Test func theSignInComingPutsTheSheetAwayButNotUnderAWrite() {
        var flow = Self.listed()
        flow.tick(Self.ethan(), .edit, true)
        flow.open(.remove(Self.ethan().id))
        flow.removeTyped = "eth"
        flow.unlockPassword = "typed"
        flow.signInCame()
        #expect(flow.sheet == nil && flow.removeTyped.isEmpty && flow.unlockPassword.isEmpty)
        #expect(flow.drafts[Self.ethan().id] != nil, "each person's ticks are safe to keep")
        var writing = Self.listed()
        writing.open(.add)
        writing.add = PeopleAddForm(user: "maya", password: "maya-pass-1", again: "maya-pass-1")
        _ = writing.beginCreate(online: true, signInOver: false)!
        writing.signInCame()
        #expect(writing.sheet == .add, "the write out says what came of it there")
        #expect(writing.add.password.isEmpty && writing.add.again.isEmpty)
    }

    /// (review) A write the sign-in came over while it was out keeps its sheet - then, answered under the sign-in, the
    /// sheet goes as `signInCame` puts one away, with anything still typed in it; nothing said.
    @Test func aWriteAnsweredUnderTheSignInPutsItsSheetAway() {
        var made = Self.listed()
        made.open(.add)
        made.add = PeopleAddForm(user: "maya", name: "Maya", password: "maya-pass-1", again: "maya-pass-1")
        let (create, _) = made.beginCreate(online: true, signInOver: false)!
        made.signInCame()
        #expect(made.sheet == .add)
        let after = made.ended(create, .done(.made(user: "maya", warning: nil)), now: 2, signInOver: true,
                               origin: "http://x", device: .iPhone)
        #expect(after?.announce == nil && after?.read == true && made.sheet == nil && made.said(at: .add) == nil)
        #expect(made.add.isEmpty)
        // a Reset refused as the sign-in came (its onChange not yet run): the sheet and its passwords go
        let ethan = Self.ethan()
        var reset = Self.listed()
        reset.open(.reset(ethan.id))
        reset.resetPasswords = PeoplePasswords(password: "ethan-new-pw", again: "ethan-new-pw")
        let (ticket, _) = reset.beginReset(ethan, online: true, signInOver: false)!
        let refused = reset.ended(ticket, .refused(words: "That's a lot of changes in a minute.", kind: "too_many",
                                                   fix: nil, askMe: false),
                                  now: 2, signInOver: true, origin: "", device: .iPhone)
        #expect(refused?.announce == nil && reset.sheet == nil && reset.resetPasswords.isEmpty)
        // Remove's sheet, failed under it: gone with the name typed; the person's page stays
        var remove = Self.listed()
        remove.open(.remove(ethan.id))
        remove.removeTyped = "ethan"
        let (gone, _) = remove.beginRemove(ethan, online: true, signInOver: false)!
        let failed = remove.ended(gone, .failed(words: "Navidrome didn't answer.", fix: nil), now: 2, signInOver: true,
                                  origin: "", device: .iPhone)
        #expect(failed?.leave == nil && remove.sheet == nil && remove.removeTyped.isEmpty)
        // the same refusal with no sign-in keeps the sheet up, and the passwords to try again
        var open = Self.listed()
        open.open(.reset(ethan.id))
        open.resetPasswords = PeoplePasswords(password: "ethan-new-pw", again: "ethan-new-pw")
        let (kept, _) = open.beginReset(ethan, online: true, signInOver: false)!
        _ = open.ended(kept, .refused(words: "No.", kind: "too_many", fix: nil, askMe: false), now: 2,
                       signInOver: false, origin: "", device: .iPhone)
        #expect(open.sheet == .reset(ethan.id) && !open.resetPasswords.isEmpty)
    }

    // MARK: a write nobody answered (Q20)

    static let ticksSent = PeopleTicks(request: true, edit: true)
    static let nobody = PeopleOutcome.unknown(words: EditWords.mayHaveFinished + " (The network connection was lost.)")
    static let brackets = " (The network connection was lost.)"
    /// The list as each was asked over it: nothing asked for done yet.
    static let gone = PeopleKnownOnly(user: "gone")
    static let before = list(known: [gone])

    /// Each write a list can prove, asked of a flow with its sheet up, and never answered: `outcome` came instead.
    static func asked(_ kind: PeopleWrite.Kind, _ outcome: PeopleOutcome = nobody, state: PeopleState = before,
                      signInOver: Bool = false) -> (flow: PeopleFlow, after: PeopleAfter) {
        var flow = listed(state)
        let ethan = ethan(), ticket: Int
        switch kind {
        case .create:
            flow.open(.add)
            flow.add = PeopleAddForm(user: "Maya", name: "Maya", password: "maya-pass-1", again: "maya-pass-1")
            ticket = flow.beginCreate(online: true, signInOver: false)!.ticket
        case .remove:
            flow.open(.remove(ethan.id))
            flow.removeTyped = "ethan"
            ticket = flow.beginRemove(ethan, online: true, signInOver: false)!.ticket
        case .admin:
            ticket = flow.beginFlip(ethan, online: true, signInOver: false)!.ticket
        case .reset:
            flow.open(.reset(ethan.id))
            flow.resetPasswords = PeoplePasswords(password: "ethan-new-pw", again: "ethan-new-pw")
            ticket = flow.beginReset(ethan, online: true, signInOver: false)!.ticket
        case .forget:
            ticket = flow.beginForget(gone, online: true, signInOver: false)!.ticket
        case .unlock:
            flow.unlockPassword = "james-pass"
            ticket = flow.beginUnlock(online: true, signInOver: false)!.ticket
        case .lock:
            ticket = flow.beginLock(online: true, signInOver: false)!
        case .permissions:
            flow.tick(ethan, .edit, true)
            ticket = flow.beginSave(ethan, online: true, signInOver: false)!.ticket
        }
        let after = flow.ended(ticket, outcome, now: 2, signInOver: signInOver, origin: "http://x", device: .iPhone)!
        return (flow, after)
    }

    /// A read of the list as it is now, landed.
    @discardableResult
    static func read(_ flow: inout PeopleFlow, _ state: PeopleState, device: Device = .iPhone) -> PeopleAfter? {
        let ticket = flow.readBegan()
        return flow.readEnded(ticket, .answered(state), now: 3, origin: "http://x", device: device)
    }

    /// GET people's 200 when Navidrome gives deadwax no accounts: not locked, nobody listed, and why.
    static let nobodyRead = PeopleState(locked: false, problem: "Navidrome isn't answering, so People can't read or change "
                                        + "accounts right now.")
    static let maya = PeoplePerson(id: "nd-maya", user: "maya", name: "Maya", permissions: PeopleTicks())

    /// The kind, a list that shows it done, where its line was, and what is said once seen (and where) or not.
    static var proofs: [(kind: PeopleWrite.Kind, done: PeopleState, place: PeoplePlace, seen: PeopleSaid, notSeen: String)] {
        let page = PeoplePlace.person(ethan().id)
        return [
            (.create, list([you, ethan(), maya]), .add,
             PeopleSaid(place: .add, words: People.madeWords("maya", origin: "http://x"),
                        warning: "No answer came back, so whether the password took isn't known. If they can't sign in, reset it."),
             "deadwax hadn't made maya when asked, and may still be making the account. Making it again is safe."),
            (.remove, list([you]), .remove(ethan().id), PeopleSaid(place: .list, words: "Removed ethan from Navidrome and deadwax."),
             "deadwax hadn't removed ethan when asked, and may still be removing them. Removing them again is safe."),
            (.admin, list([you, ethan(admin: true)]), page, PeopleSaid(place: page, words: "ethan is an admin now."),
             "deadwax hadn't changed ethan's admin role when asked, and may still be changing it."),
            (.permissions, list([you, ethan(ticks: ticksSent)]), page,
             PeopleSaid(place: page, words: People.savedWords("ethan", device: .iPhone)),
             "deadwax hadn't saved ethan's permissions when asked, and may still be saving them. Saving them again is safe."),
            (.forget, list(), .known("gone"), PeopleSaid(place: .list, words: "deadwax forgot what it kept for gone."),
             "deadwax hadn't forgotten gone when asked, and may still be doing it. Forgetting them again is safe."),
        ]
    }

    @Test func aWriteNobodyAnsweredEndsAsItsAnswerWouldOnceAListShowsIt() {
        for (kind, done, place, seen, _) in Self.proofs {
            var (flow, asked) = Self.asked(kind)
            #expect(flow.said?.words == EditWords.mayHaveFinished + Self.brackets && flow.said?.place == place)
            #expect(asked.read && asked.leave == nil, "\(kind)")
            #expect(!flow.canWrite(online: true, signInOver: false), "\(kind): nothing writes before the read")
            let after = Self.read(&flow, done)
            #expect(flow.said == seen, "\(kind)")
            // told once, /me asked again for a role, the page of someone removed left - and nothing read again for it
            #expect(after == PeopleAfter(announce: seen.announcement, askMe: kind == .admin,
                                         leave: kind == .remove ? Self.ethan().id : nil, read: false), "\(kind)")
            #expect(flow.add.isEmpty && flow.removeTyped.isEmpty && flow.drafts.isEmpty, "\(kind)")
            #expect(flow.sheet == (kind == .create ? .add : nil), "\(kind): Made is said in its sheet, Remove's goes")
            #expect(flow.canWrite(online: true, signInOver: false) && flow.answeredAt == 3, "\(kind): that list is to be trusted")
            // and it is over: a list without it changes nothing
            #expect(Self.read(&flow, Self.before) == PeopleAfter(read: false) && flow.said == seen, "\(kind)")
        }
        // the words the device takes
        var mac = Self.asked(.permissions).flow
        Self.read(&mac, Self.list([Self.you, Self.ethan(ticks: Self.ticksSent)]), device: .mac)
        #expect(mac.said?.words == People.savedWords("ethan", device: .mac))
    }

    @Test func notInTheListItSaysSoAndIsLookedForAgain() {
        for (kind, done, place, seen, notSeen) in Self.proofs {
            var flow = Self.asked(kind).flow
            let typed = (flow.add, flow.removeTyped, flow.sheet)
            let after = Self.read(&flow, Self.before)
            #expect(flow.said(at: place)?.words == notSeen + Self.brackets && flow.said?.problem == true, "\(kind)")
            #expect(after == PeopleAfter(announce: notSeen + Self.brackets, read: false), "\(kind)")
            #expect((flow.add, flow.removeTyped, flow.sheet) == typed, "\(kind): what's typed stays")
            #expect(flow.canWrite(online: true, signInOver: false), "\(kind): it may be asked again")
            // again without it: the same line, not told twice
            #expect(Self.read(&flow, Self.before) == PeopleAfter(read: false), "\(kind)")
            #expect(flow.said(at: place)?.words == notSeen + Self.brackets, "\(kind)")
            // deadwax got to it: seen by a later read
            #expect(Self.read(&flow, done)?.announce == seen.announcement && flow.said == seen, "\(kind)")
        }
        // for anyone else, no brackets
        var plain = Self.asked(.admin, .unknown(words: EditWords.mayHaveFinished)).flow
        Self.read(&plain, Self.list())
        #expect(plain.said?.words == "deadwax hadn't changed ethan's admin role when asked, and may still be changing it.")
    }

    @Test func aReadThatCantTellLeavesItLookingAgain() {
        for (kind, done, place, seen, _) in Self.proofs {
            var flow = Self.asked(kind).flow
            func looking(_ why: String) {
                #expect(flow.said?.words == EditWords.mayHaveFinished + Self.brackets, "\(kind): \(why)")
                // (Q23) drawn as looking only while a read is out
                #expect(flow.said(at: place)?.words == "deadwax may have finished this" + Self.brackets, "\(kind): \(why)")
                #expect(flow.said(at: place)?.problem == true, "\(kind): \(why)")
                var out = flow
                _ = out.readBegan()
                #expect(out.said(at: place) == flow.said, "\(kind): \(why), a read out")
            }
            // locked again: nobody listed, which is no proof that someone went
            #expect(Self.read(&flow, Self.locked) == PeopleAfter(read: false))
            looking("locked")
            let failed = flow.readBegan()
            #expect(flow.readEnded(failed, .failed(words: People.readFailed, askMe: false), now: 3) == PeopleAfter(read: false))
            looking("a failed read")
            let cancelled = flow.readBegan()
            #expect(flow.readEnded(cancelled, .cancelled, now: 3) == PeopleAfter(read: false))
            looking("a cancelled read")
            // (review) Navidrome didn't answer deadwax: nobody listed, and no lock either - no proof that someone went
            #expect(Self.read(&flow, Self.nobodyRead) == PeopleAfter(read: false) && flow.view == .list)
            looking("Navidrome away")
            Self.read(&flow, done)
            #expect(flow.said == seen, "\(kind): the next list tells")
        }
        // a read begun while the write was out: the list as it was before it ended, whatever it shows
        var early = Self.listed()
        let (ticket, _) = early.beginFlip(Self.ethan(), online: true, signInOver: false)!
        let read = early.readBegan()
        _ = early.ended(ticket, Self.nobody, now: 2, signInOver: false, origin: "", device: .iPhone)
        for state in [Self.list([Self.you, Self.ethan(admin: true)]), Self.list()] {
            var one = early
            #expect(one.readEnded(read, .answered(state), now: 3) == PeopleAfter(read: false))
            #expect(one.said?.words == EditWords.mayHaveFinished + Self.brackets && !one.real)
        }
        // someone the list no longer has: whether their role or their ticks changed isn't told
        for kind in [PeopleWrite.Kind.admin, .permissions] {
            var gone = Self.asked(kind).flow
            #expect(Self.read(&gone, Self.list([Self.you])) == PeopleAfter(read: false))
            #expect(gone.said?.words == EditWords.mayHaveFinished + Self.brackets)
        }
    }

    /// Navidrome refuses a name it has: one listed when Make was pressed proves nothing by still being there.
    @Test func aNameAlreadyListedIsNeverSeenAsMade() throws {
        let state = Self.list([Self.you, Self.ethan(), Self.maya])
        var flow = Self.asked(.create, state: state).flow
        Self.read(&flow, state)
        #expect(flow.said?.words.hasPrefix("deadwax hadn't made maya when asked") == true && !flow.add.isEmpty)
        // asked again with it listed since: the same
        flow.typed(at: .add)
        let again = flow.beginCreate(online: true, signInOver: false)
        let ticket = try #require(again).ticket
        _ = flow.ended(ticket, Self.nobody, now: 4, signInOver: false, origin: "", device: .iPhone)
        Self.read(&flow, state)
        #expect(flow.said?.problem == true && !flow.add.isEmpty)
        // (review) nor one asked for over a list that couldn't say who was there
        var blind = Self.asked(.create, state: Self.nobodyRead).flow
        Self.read(&blind, state)
        #expect(blind.said?.words.hasPrefix("deadwax hadn't made maya when asked") == true && !blind.add.isEmpty)
    }

    /// Gone from Navidrome, and deadwax's own part not seen done: it says where that is put right.
    @Test func someoneRemovedMayStillBeKnownToDeadwax() {
        var flow = Self.asked(.remove).flow
        let after = Self.read(&flow, Self.list([Self.you], known: [PeopleKnownOnly(user: "ethan", library: 3)]))
        #expect(flow.said(at: .list)?.words == "Removed ethan from Navidrome. deadwax may still keep what it had for them - if "
                + "they're listed under Known only to deadwax, Forget them there.")
        #expect(after?.leave == Self.ethan().id && flow.sheet == nil)
        // somebody else's row there says nothing of them
        var other = Self.asked(.remove).flow
        Self.read(&other, Self.list([Self.you], known: [PeopleKnownOnly(user: "gone")]))
        #expect(other.said?.words == People.removed("ethan"))
        // (review) deadwax's own answer is believed, whatever a read while it was out caught it halfway through
        var halfway = Self.listed()
        halfway.open(.remove(Self.ethan().id))
        halfway.removeTyped = "ethan"
        let (ticket, _) = halfway.beginRemove(Self.ethan(), online: true, signInOver: false)!
        Self.read(&halfway, Self.list([Self.you], known: [PeopleKnownOnly(user: "ethan", library: 3)]))
        _ = halfway.ended(ticket, .done(.removed), now: 4, signInOver: false, origin: "", device: .iPhone)
        #expect(halfway.said?.words == People.removed("ethan"))
    }

    /// Navidrome never answered deadwax (People's 504s): the list settles it, and until it does deadwax's words stand.
    @Test func a504IsSettledAndNoOtherFailure() {
        for (kind, done, place, seen, _) in Self.proofs {
            let words = "Navidrome didn't answer in time."
            let failure = Self.answered(504, words, kind: "timed_out")
            var flow = Self.asked(kind, People.outcome(of: failure, failed: "", admin: true)).flow
            #expect(Self.read(&flow, Self.before) == PeopleAfter(read: false) && flow.said(at: place)?.words == words, "\(kind)")
            #expect(Self.read(&flow, done)?.announce == seen.announcement && flow.said == seen, "\(kind)")
            // what did happen is known: said, and left
            for other in ["didnt_take", "unknown_shape", "forget_failed", "unreachable", nil] {
                let known = Self.answered(502, "Navidrome did something else.", kind: other)
                var one = Self.asked(kind, People.outcome(of: known, failed: "", admin: true)).flow
                let said = one.said
                #expect(said?.kept == nil && Self.read(&one, done) == PeopleAfter(read: false), "\(kind), \(other ?? "none")")
                #expect(one.said == said, "\(kind), \(other ?? "none")")
            }
        }
    }

    /// No list tells a password: said at once, and what is typed kept - a 504 keeps deadwax's own sentence.
    @Test func aResetNobodyAnsweredIsSaidAtOnce() {
        let place = PeoplePlace.reset(Self.ethan().id)
        let signedOut = Self.list([Self.you, Self.ethan()])
        var (flow, after) = Self.asked(.reset)
        let words = "No answer came back, so whether ethan's password changed isn't known - try signing in as them, or reset it "
            + "again." + Self.brackets
        #expect(flow.said(at: place)?.words == words && after.announce == words && after.read)
        #expect(Self.read(&flow, signedOut) == PeopleAfter(read: false) && flow.said(at: place)?.words == words)
        #expect(flow.sheet == .reset(Self.ethan().id) && !flow.resetPasswords.isEmpty)
        let server = "Navidrome didn't answer in time, so deadwax can't tell whether ethan's password changed."
        var late = Self.asked(.reset, .failed(words: server, kind: "timed_out", fix: nil)).flow
        #expect(Self.read(&late, signedOut) == PeopleAfter(read: false) && late.said(at: place)?.words == server)
    }

    /// The line going lets the write go: typed over, a tick, its sheet closed, another write, the sign-in - and a write
    /// that ended under the sign-in keeps nothing.
    @Test func theLineGoingLetsTheWriteGo() {
        for (kind, done, place, _, _) in Self.proofs {
            var flows: [(String, PeopleFlow)] = []
            func after(_ why: String, _ act: (inout PeopleFlow) -> Void) {
                var flow = Self.asked(kind).flow
                act(&flow)
                flows.append((why, flow))
            }
            after("typed over") { $0.typed(at: place) }
            after("the sign-in") { $0.signInCame() }
            after("People left") { $0.left() }
            if kind == .create || kind == .remove { after("its sheet closed") { $0.closed() } }
            if kind == .admin || kind == .permissions { after("a tick") { $0.tick(Self.ethan(), .library, true) } }
            flows.append(("under the sign-in", Self.asked(kind, signInOver: true).flow))
            for (why, flow) in flows {
                var flow = flow
                #expect(flow.said == nil, "\(kind): \(why)")
                #expect(Self.read(&flow, done)?.announce == nil && flow.said == nil, "\(kind): \(why)")
            }
            // another write's line is that write's
            var next = Self.asked(kind).flow
            Self.read(&next, Self.before)
            let (ticket, _) = next.beginForget(PeopleKnownOnly(user: "gone"), online: true, signInOver: false)!
            _ = next.ended(ticket, .done(.forgot), now: 4, signInOver: false, origin: "", device: .iPhone)
            Self.read(&next, done)
            #expect(next.said?.words == People.forgot("gone"), "\(kind)")
        }
        // the Add form typed on after the line went is left as it is, the name in the list or not
        var typing = Self.asked(.create).flow
        typing.add.user = "zoe"
        typing.typed(at: .add)
        Self.read(&typing, Self.list([Self.you, Self.ethan(), Self.maya]))
        #expect(typing.add.user == "zoe" && !typing.add.password.isEmpty)
    }

    /// (Q23) A name that turned up in Navidrome has left Known only to deadwax without being forgotten.
    @Test func aNameNavidromeHasNowIsNeitherForgottenNorToBe() {
        var flow = Self.asked(.forget).flow
        let back = PeoplePerson(id: "nd-gone", user: "gone", name: "Gone", permissions: PeopleTicks())
        let turnedUp = Self.list([Self.you, Self.ethan(), back])
        #expect(Self.read(&flow, turnedUp) == PeopleAfter(read: false) && flow.said == nil, "nothing told, and nothing left")
        // nor once it was said not to be: a Forget isn't offered for them, so never "Forgetting them again is safe"
        var said = Self.asked(.forget).flow
        Self.read(&said, Self.before)
        #expect(said.said != nil && Self.read(&said, turnedUp) == PeopleAfter(read: false) && said.said == nil)
        // nor is another name's going its own
        var other = Self.asked(.forget, state: Self.list(known: [Self.gone, PeopleKnownOnly(user: "zoe")])).flow
        Self.read(&other, Self.before)
        #expect(other.said?.words.hasPrefix("deadwax hadn't forgotten gone when asked") == true)
    }

    /// (Q23) An Unlock or a Lock nobody answered: where it landed the page as read shows it and the line goes; where it
    /// didn't, that is said, once.
    @Test func anUnlockOrALockIsSettledByThePageAsRead() {
        let asks: [(kind: PeopleWrite.Kind, before: PeopleState, done: PeopleState, place: PeoplePlace, notSeen: String)] = [
            (.unlock, Self.locked, Self.list(), .unlock,
             "deadwax hadn't unlocked People when asked, and may still be doing it. Unlocking again is safe."),
            (.lock, Self.list(), Self.locked, .list, "deadwax hadn't locked People when asked. Lock it again."),
        ]
        for (kind, before, done, place, notSeen) in asks {
            let (asked, after) = Self.asked(kind, state: before)
            #expect(asked.said?.kept?.kind == kind && asked.said?.place == place && after.read, "\(kind)")
            var landed = asked
            #expect(Self.read(&landed, done) == PeopleAfter(read: false) && landed.said == nil, "\(kind): the page says it")
            #expect(landed.view == People.view(done) && landed.answeredAt == (kind == .unlock ? 3 : nil), "\(kind)")
            // over: the page as it was brings nothing back
            #expect(Self.read(&landed, before) == PeopleAfter(read: false) && landed.said == nil, "\(kind)")
            var flow = asked
            let failed = flow.readBegan()
            _ = flow.readEnded(failed, .failed(words: People.readFailed, askMe: false), now: 3)
            #expect(flow.said == asked.said, "\(kind): a failed read tells nothing")
            #expect(Self.read(&flow, before) == PeopleAfter(announce: notSeen + Self.brackets, read: false), "\(kind)")
            #expect(flow.said(at: place)?.words == notSeen + Self.brackets && flow.said?.problem == true, "\(kind)")
            #expect(Self.read(&flow, before) == PeopleAfter(read: false), "\(kind): told once")
            #expect(Self.read(&flow, done) == PeopleAfter(read: false) && flow.said == nil, "\(kind): deadwax got to it")
            // Navidrome never answered deadwax: its own words stand until the page shows otherwise
            let words = "Navidrome didn't answer in time."
            var late = Self.asked(kind, .failed(words: words, kind: "timed_out", fix: nil), state: before).flow
            #expect(Self.read(&late, before) == PeopleAfter(read: false) && late.said(at: place)?.words == words, "\(kind)")
            #expect(Self.read(&late, done) == PeopleAfter(read: false) && late.said == nil, "\(kind)")
        }
        // Navidrome gave deadwax nobody: not locked, all the same
        var unlocked = Self.asked(.unlock, state: Self.locked).flow
        #expect(Self.read(&unlocked, Self.nobodyRead) == PeopleAfter(read: false) && unlocked.said == nil)
        #expect(Self.read(&unlocked, Self.locked) == PeopleAfter(read: false) && unlocked.said == nil, "run out since")
        var lock = Self.asked(.lock).flow
        #expect(Self.read(&lock, Self.nobodyRead)?.announce == asks[1].notSeen + Self.brackets)
        // one begun while it was out: the page as it was
        var early = Self.listed(Self.list())
        let ticket = early.beginLock(online: true, signInOver: false)!
        let read = early.readBegan()
        _ = early.ended(ticket, Self.nobody, now: 2, signInOver: false, origin: "", device: .iPhone)
        let looking = early.said
        #expect(early.readEnded(read, .answered(Self.list()), now: 3) == PeopleAfter(read: false) && early.said == looking)
    }

    /// (review, 29 Dec) An Unlock lasts 15 minutes from when it was last used: a page read locked after that, or by
    /// Navidrome asking for the password again, is no sign that deadwax hadn't unlocked it.
    @Test func anUnlockThatMayHaveRunOutIsNotSaidNeverToHaveBeen() {
        let asked = Self.asked(.unlock, state: Self.locked).flow
        let lasts = People.unlockIdleSeconds - PeopleWaits.unlock
        #expect(lasts > 600)
        for (now, said) in [(2 + lasts, true), (2 + lasts + 1, false), (2 + 20 * 60, false)] {
            var flow = asked
            let ticket = flow.readBegan()
            let after = flow.readEnded(ticket, .answered(Self.locked), now: now)
            #expect((after?.announce != nil) == said && (flow.said != nil) == said, "read at \(now)")
        }
        var refused = asked
        let again = PeopleState(on: true, available: true, locked: true,
                                problem: "Navidrome asked for your password again - unlock People with it.", you: "james")
        #expect(Self.read(&refused, again) == PeopleAfter(read: false) && refused.said == nil)
    }

    // MARK: what the sign-in hid (Q23)

    /// Each change, and the page it was asked from once its sheet has gone.
    static let changes: [(kind: PeopleWrite.Kind, page: PeoplePlace)] = [
        (.create, .list), (.reset, .person("nd-ethan")), (.admin, .person("nd-ethan")), (.remove, .person("nd-ethan")),
        (.permissions, .person("nd-ethan")), (.forget, .known("gone")),
    ]

    @Test func aChangeThatMetThe401IsSaidOnceTheyAreBack() {
        let words = "You were signed out before deadwax changed anything."
        for (kind, page) in Self.changes {
            let (asked, after) = Self.asked(kind, .signedOut)
            #expect(after == PeopleAfter(read: false) && asked.said == nil && asked.sheet == nil, "\(kind): the sign-in first")
            // a new session: locked. Said there, told once
            var flow = asked
            let failed = flow.readBegan()
            _ = flow.readEnded(failed, .failed(words: People.readFailed, askMe: false), now: 3)
            #expect(flow.said == nil, "\(kind): a read that failed says nothing of it")
            let said = PeopleSaid(place: .unlock, words: words, problem: true)
            #expect(Self.read(&flow, Self.locked) == PeopleAfter(announce: words, read: false) && flow.said == said, "\(kind)")
            #expect(Self.read(&flow, Self.locked) == PeopleAfter(read: false) && flow.said == said, "\(kind): once")
            flow.typed(at: .unlock)
            #expect(flow.said == nil && Self.read(&flow, Self.locked) == PeopleAfter(read: false) && flow.said == nil, "\(kind)")
            // the same session, good after all: on the page it was asked from
            var same = asked
            #expect(Self.read(&same, Self.before) == PeopleAfter(announce: words, read: false), "\(kind)")
            #expect(same.said == PeopleSaid(place: page, words: words, problem: true), "\(kind)")
            // left: nothing of it kept
            var left = asked
            left.left()
            #expect(Self.read(&left, Self.locked) == PeopleAfter(read: false) && left.said == nil, "\(kind)")
        }
        // an Unlock or a Lock changes nothing: the page says where it stands
        for (kind, state) in [(PeopleWrite.Kind.unlock, Self.locked), (.lock, Self.list())] {
            var flow = Self.asked(kind, .signedOut, state: state).flow
            #expect(Self.read(&flow, Self.locked) == PeopleAfter(read: false) && flow.said == nil, "\(kind)")
        }
        // a read already out as it ended says nothing of it
        var early = Self.listed()
        let (ticket, _) = early.beginFlip(Self.ethan(), online: true, signInOver: false)!
        let read = early.readBegan()
        _ = early.ended(ticket, .signedOut, now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(early.readEnded(read, .answered(Self.list()), now: 3) == PeopleAfter(read: false) && early.said == nil)
        #expect(Self.read(&early, Self.locked)?.announce == words)
    }

    /// A refusal the sign-in stood over: its sheet goes, which is what success looks like too.
    @Test func aChangeRefusedUnderTheSignInIsSaidOnceTheyAreBack() {
        let refusal = PeopleOutcome.refused(words: "Navidrome said no.", kind: "refused", fix: "Try later.", askMe: false)
        for (kind, page) in Self.changes {
            let (asked, after) = Self.asked(kind, refusal, signInOver: true)
            #expect(after.announce == nil && after.read && asked.sheet == nil, "\(kind)")
            var flow = asked
            #expect(Self.read(&flow, Self.locked) == PeopleAfter(announce: "Navidrome said no. Try later.", read: false), "\(kind)")
            #expect(flow.said == PeopleSaid(place: .unlock, words: "Navidrome said no.", fix: "Try later.", problem: true), "\(kind)")
            var same = asked
            Self.read(&same, Self.before)
            #expect(same.said == PeopleSaid(place: page, words: "Navidrome said no.", fix: "Try later.", problem: true), "\(kind)")
            // anything else says nothing, as it did: done, the list shows it
            for outcome in [PeopleOutcome.done(.saved), .failed(words: "It broke.", fix: nil), Self.nobody, .cancelled] {
                var other = Self.asked(kind, outcome, signInOver: true).flow
                #expect(Self.read(&other, Self.locked) == PeopleAfter(read: false) && other.said(at: .unlock) == nil, "\(kind)")
            }
            // refused with nothing over it: said where it was asked, as ever
            var open = Self.asked(kind, refusal).flow
            let here = open.said
            #expect(here?.words == "Navidrome said no." && Self.read(&open, Self.before) == PeopleAfter(read: false), "\(kind)")
            #expect(open.said == here, "\(kind)")
        }
        for (kind, state) in [(PeopleWrite.Kind.unlock, Self.locked), (.lock, Self.list())] {
            var flow = Self.asked(kind, refusal, state: state, signInOver: true).flow
            #expect(Self.read(&flow, Self.locked)?.announce == nil, "\(kind)")
        }
        // the next write lets it go: Unlock pressed before any read has landed
        let locked = PeopleOutcome.refused(words: "Unlock People first.", kind: "locked", fix: nil, askMe: false)
        var next = Self.asked(.admin, locked, signInOver: true).flow
        next.unlockPassword = "james-pass"
        let ticket = next.beginUnlock(online: true, signInOver: false)!.ticket
        _ = next.ended(ticket, .done(.unlocked), now: 4, signInOver: false, origin: "", device: .iPhone)
        #expect(Self.read(&next, Self.list()) == PeopleAfter(read: false) && next.said == nil)
    }

    /// What is kept names the person and what was asked: no password in it, however it is printed.
    @Test func whatIsKeptHoldsNoPassword() {
        for kind in [PeopleWrite.Kind.create, .remove, .admin, .permissions, .forget, .reset] {
            let said = Self.asked(kind).flow.said!
            #expect(said.kept?.kind == (kind == .reset ? nil : kind), "\(kind)")
            var dumped = ""
            dump(said, to: &dumped)
            #expect(!dumped.contains("maya-pass") && !dumped.contains("ethan-new"), "\(kind)")
        }
    }

    // MARK: Navidrome away (Q22)

    /// Nobody listed, and why: only the server's 200 for a Navidrome it couldn't read - never a lock, an unlisted
    /// permission, a real list, or a list that is only empty.
    @Test func aListNavidromeWouldntGiveSaysNothingOfWhoIsThere() {
        let why = Self.nobodyRead.problem!
        #expect(Self.nobodyRead.unread == why && People.view(Self.nobodyRead) == .list, "the page stays the list's, as the web's")
        #expect(PeopleState(available: true, locked: true, problem: why).unread == nil)
        #expect(PeopleState(available: false, locked: false, problem: why).unread == nil)
        #expect(PeopleState(locked: false, problem: why, people: [Self.you]).unread == nil)
        #expect(PeopleState(locked: false, problem: "").unread == nil && PeopleState(locked: false).unread == nil)
        // what a page or a sheet says of someone it hasn't
        #expect(People.missing(Self.nobodyRead) == why)
        #expect(People.missing(Self.list([Self.you])) == People.gone && People.missing(nil) == People.gone)
    }

    /// Switches ticked and not saved outlive it, a write on them is off meanwhile, and the next read is waited for by
    /// the list it will bring.
    @Test func whatWasTickedOutlivesAListNavidromeWouldntGive() {
        let ethan = Self.ethan()
        var flow = Self.listed()
        flow.tick(ethan, .edit, true)
        let kept = flow.drafts
        Self.read(&flow, Self.nobodyRead)
        #expect(flow.drafts == kept && !kept.isEmpty && flow.person(ethan.id) == nil && flow.accountsListed == 2)
        Self.read(&flow, Self.list())
        #expect(flow.drafts == kept && flow.canSave(ethan, online: true, signInOver: false))
        // really gone: let go, as before
        Self.read(&flow, Self.list([Self.you]))
        #expect(flow.drafts.isEmpty && flow.accountsListed == 1)
    }

    // MARK: what a failure means

    @Test func eachFailureIsWhatItMeans() throws {
        var lost = APIFailure.NoAnswer(server: Self.server, method: "POST", path: "/people/create", reason: "The network connection was lost.", device: .iPhone)
        let never = APIFailure.offline(lost)
        lost.lost = true
        let offline = APIFailure.offline(lost)
        let timeout = APIFailure.timeout(.init(server: Self.server, method: "POST", path: "/people/create", reason: "timed out", device: .iPhone))
        let cases: [(any Error, PeopleOutcome)] = [
            (Self.answered(409, "Unlock People with your Navidrome password.", kind: "locked"),
             .refused(words: "Unlock People with your Navidrome password.", kind: "locked", fix: nil, askMe: false)),
            (Self.answered(403, "That's People, which only Navidrome's admins can use."),
             .refused(words: People.peopleOnly, kind: nil, fix: nil, askMe: true)),
            (Self.answered(403, "Navidrome says you aren't its admin.", kind: "not_admin", fix: "Ask an admin."),
             .refused(words: "Navidrome says you aren't its admin.", kind: "not_admin", fix: "Ask an admin.", askMe: true)),
            // the server's words since the web's 2.1.35 name Settings, the phone's place too: said as they are
            (Self.answered(400, "That's you - change your own password in Settings → Account → Change password.", kind: "yourself"),
             .refused(words: "That's you - change your own password in Settings → Account → Change password.",
                      kind: "yourself", fix: nil, askMe: false)),
            // an older server's name the web's You: said as the phone has it
            (Self.answered(400, "That's you - change your own password in You → Account → Change password.", kind: "yourself"),
             .refused(words: "That's you - change your own password in Settings → Account → Change password.",
                      kind: "yourself", fix: nil, askMe: false)),
            (Self.answered(429, "That's a lot of changes at once - wait a minute.", kind: "busy"),
             .refused(words: "That's a lot of changes at once - wait a minute.", kind: "busy", fix: nil, askMe: false)),
            (Self.answered(504, "Navidrome didn't answer in time - it may have made the account.", kind: "timed_out"),
             .failed(words: "Navidrome didn't answer in time - it may have made the account.", kind: "timed_out", fix: nil)),
            (Self.answered(500, "deadwax couldn't forget them.", kind: nil),
             .failed(words: "deadwax couldn't forget them.", fix: nil)),
            (Self.answered(502), .unknown(words: EditWords.mayHaveFinished)),
            (offline, .unknown(words: EditWords.mayHaveFinished)),
            // (Q28) no connection made: nothing sent, so nothing done
            (never, .refused(words: "Can't connect to deadwax. Check your connection, then try again.", kind: nil, fix: nil,
                             askMe: false)),
            (timeout, .unknown(words: EditWords.mayHaveFinished)),
            (Self.answered(401, "Signed out."), .signedOut),
            (CancellationError(), .cancelled),
        ]
        for (error, expected) in cases {
            #expect(People.outcome(of: error, failed: People.createFailed, admin: false) == expected, "\(error)")
        }
        // whoever runs deadwax reads the transport's own words in brackets
        guard case .unknown(let words) = People.outcome(of: offline, failed: People.createFailed, admin: true) else {
            Issue.record("offline is unknown")
            return
        }
        #expect(words.hasPrefix(EditWords.mayHaveFinished + " (") && words.hasSuffix(")"))
        // a refusal with no kind of People's: deadwax's words in a sentence, the web's sayError
        let plain = People.outcome(of: Self.answered(400, "Type a user name"), failed: People.createFailed, admin: false)
        #expect(plain == .refused(words: "Type a user name.", kind: nil, fix: nil, askMe: false))
    }

    @Test func thePhonesPlaceForChangePassword() {
        // a server before the web's 2.1.35 named the web's tab You: said as the phone has it
        #expect(People.onPhone("change it in You → Account → Change password.") == "change it in Settings → Account → Change password.")
        // since 2.1.35 the server names Settings, the phone's place too: through unchanged
        #expect(People.onPhone("change it in Settings → Account → Change password.") == "change it in Settings → Account → Change password.")
        #expect(People.onPhone("nothing to change") == "nothing to change")
        #expect(People.onPhone(nil as String?) == nil)
        let you = Self.you
        #expect(People.refusals(you).map(People.onPhone).first == "That's you - change your own password in Settings → Account → Change password.")
        #expect(People.refusals(you).first == People.refusals(you).map(People.onPhone).first)
        let older = PeoplePerson(id: "nd-james", user: "james", name: "James", admin: true, you: true,
                                 can: PeopleCan(reset: "That's you - change your own password in You → Account → Change password."))
        #expect(People.refusals(older).map(People.onPhone).first == "That's you - change your own password in Settings → Account → Change password.")
    }

    // MARK: what is sent

    @Test func eachBodyIsWhatTheServerTakes() throws {
        func keys(_ value: some Encodable) throws -> [String] {
            let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any]
            return (object ?? [:]).keys.sorted()
        }
        #expect(try keys(PeopleUnlockBody(password: "p")) == ["password"])
        #expect(String(decoding: try JSONEncoder().encode(PeopleLockBody()), as: UTF8.self) == "{}")
        #expect(try keys(PeopleCreateBody(PeopleAddForm(user: "a", name: "b", password: "c", again: "d")))
                == ["name", "password", "password_again", "user"])
        #expect(try keys(PeopleResetBody(user: "a", PeoplePasswords(password: "b", again: "c")))
                == ["password", "password_again", "user"])
        #expect(try keys(PeopleAdminBody(user: "a", admin: true)) == ["admin", "user"])
        #expect(try keys(PeopleRemoveBody(user: "a", confirm: "a")) == ["confirm", "user"])
        #expect(try keys(PeopleForgetBody(user: "a")) == ["user"])
        #expect(try keys(PeoplePermissionsBody(user: "a", PeopleTicks())) == ["downloads", "edit", "library", "request",
                                                                           "server", "user"])
    }

    /// No password in what the flow, a form or a body says when printed, dumped or reflected.
    @Test func noPasswordIsEverSaid() {
        var flow = Self.listed()
        flow.unlockPassword = "secret-unlock-pw"
        flow.add = PeopleAddForm(user: "maya", name: "Maya", password: "secret-new-pw", again: "secret-new-pw")
        flow.resetPasswords = PeoplePasswords(password: "secret-reset-pw", again: "secret-reset-pw")
        let things: [Any] = [flow, flow.add, flow.resetPasswords, PeopleUnlockBody(password: "secret-unlock-pw"),
                             PeopleCreateBody(flow.add), PeopleResetBody(user: "ethan", flow.resetPasswords)]
        for thing in things {
            var dumped = ""
            dump(thing, to: &dumped)
            for said in [String(describing: thing), String(reflecting: thing), dumped] {
                #expect(!said.contains("secret"), "\(type(of: thing)) says a password")
            }
            #expect(Mirror(reflecting: thing).children.isEmpty, "\(type(of: thing)) reflects its fields")
        }
    }

    @Test func passwordsGoWhenThePageGoes() {
        var flow = Self.listed()
        flow.unlockPassword = "a"
        flow.add = PeopleAddForm(user: "maya", name: "Maya", password: "b", again: "c")
        flow.resetPasswords = PeoplePasswords(password: "d", again: "e")
        flow.hidden()
        #expect(flow.unlockPassword.isEmpty && flow.add.password.isEmpty && flow.add.again.isEmpty && flow.resetPasswords.isEmpty)
        #expect(flow.add.user == "maya", "Now Playing over it keeps the names")
        flow.open(.remove("nd-ethan"))
        flow.removeTyped = "eth"
        flow.closed()
        #expect(flow.sheet == nil && flow.removeTyped.isEmpty)
        let old = flow.readBegan()
        flow.left()
        #expect(flow.state == nil && flow.add.isEmpty && flow.drafts.isEmpty && flow.view == .asking)
        #expect(flow.readEnded(old, .answered(Self.list()), now: 1) == nil, "a read from before is dropped")
    }

    // MARK: the list

    @Test func theListIsKeyedByIdAndFailsClosed() throws {
        let json = #"""
        {"on": true, "available": true, "you": "james", "people": [
          {"id": "nd-1", "user": "ethan", "name": ""},
          {"id": "nd-1", "user": "ethan-again"},
          {"id": "", "user": "nobody"},
          {"user": "no-id"},
          {"id": "nd-2", "user": "maya", "admin": true, "can": {"reset": null, "remove": 7}}
        ], "known_only": [{"user": "gone"}, {"user": "gone"}, {"user": ""}]}
        """#
        let state = try JSONDecoder().decode(PeopleState.self, from: Data(json.utf8))
        #expect(state.locked, "an answer that doesn't say it is unlocked is locked")
        #expect(state.people.map(\.id) == ["nd-1", "nd-2"] && state.people[0].name == "ethan")
        #expect(state.people[1].can == PeopleCan() && state.knownOnly.map(\.user) == ["gone"])
        #expect(People.view(state) == .locked && state.lockedAgain.people.isEmpty)
    }

    // MARK: the waits

    @Test func eachWaitIsTheServersWorstCaseRoundedUp() {
        let writes: [(PeopleWrite.Kind, Endpoint)] = [(.create, Routes.createPerson), (.reset, Routes.resetPassword),
                                                       (.admin, Routes.setAdmin), (.remove, Routes.removePerson),
                                                       (.forget, Routes.forgetPerson), (.permissions, Routes.savePermissions)]
        for (kind, endpoint) in writes {
            #expect(Routes.timeouts[endpoint] == PeopleWaits.write(kind), "\(kind)")
        }
        #expect(PeopleWaits.longestWrite == PeopleWaits.work(.reset) && PeopleWaits.longestWrite == 130)
        #expect(Routes.timeouts[Routes.unlockPeople] == EditWaits.wait(PeopleWaits.unlock, floor: nil))
        #expect(Routes.timeouts[Routes.lockPeople] == nil)
        #expect(PeopleWaits.read(accounts: 0) == 120 && PeopleWaits.read(accounts: 2) == 120)
        #expect(PeopleWaits.read(accounts: 4) == 180 && PeopleWaits.read(accounts: 20) == 660)
    }

    /// (review) The read after Unlock is waited for by the list it brings back: the last list's count is kept through a
    /// lock - Lock, or a `locked` refusal - and People left, never the floor's 0.
    @Test func theReadAfterUnlockWaitsForTheListItBrings() {
        let many = (1...6).map { PeoplePerson(id: "nd-\($0)", user: "p\($0)", libraries: 1,
                                             permissions: PeopleTicks(request: true)) }
        var flow = Self.listed(Self.list([Self.you] + many))
        #expect(flow.accountsListed == 7 && PeopleWaits.read(accounts: flow.accountsListed) == 300)
        let lock = flow.beginLock(online: true, signInOver: false)!
        _ = flow.ended(lock, .done(.locked), now: 2, signInOver: false, origin: "", device: .iPhone)
        #expect(flow.view == .locked && flow.state?.people.isEmpty == true && flow.accountsListed == 7)
        let read = flow.readBegan(now: 3)
        _ = flow.readEnded(read, .answered(Self.locked), now: 4)
        #expect(flow.accountsListed == 7, "a locked answer lists nobody, and says nothing of how many there are")
        // a write refused `locked`
        var refused = Self.listed(Self.list([Self.you] + many))
        let (forget, _) = refused.beginForget(PeopleKnownOnly(user: "gone"), online: true, signInOver: false)!
        _ = refused.ended(forget, .refused(words: "Unlock People.", kind: "locked", fix: nil, askMe: false), now: 2,
                          signInOver: false, origin: "", device: .iPhone)
        #expect(refused.view == .locked && refused.accountsListed == 7)
        // People left and opened again
        refused.left()
        #expect(refused.state == nil && refused.accountsListed == 7)
        // a shorter list read after: its count
        let shorter = refused.readBegan(now: 5)
        _ = refused.readEnded(shorter, .answered(Self.list()), now: 6)
        #expect(refused.accountsListed == 2 && PeopleWaits.read(accounts: refused.accountsListed) == 120)
        #expect(PeopleFlow().accountsListed == 0)
    }

    @Test func theTabKeepsPeoplesPagesOnlyWhileAWriteIsOut() {
        #expect(People.pagesKept([true, true], writing: false) == 0)
        #expect(People.pagesKept([true, true], writing: true) == 2)
        #expect(People.pagesKept([false, true, false], writing: true) == 2)
        #expect(People.pagesKept([false], writing: true) == 0)
    }

    @Test func aFieldKeepsWholeCharactersThatFit() {
        #expect(People.clipped("ethan", to: 40) == "ethan")
        #expect(People.clipped(String(repeating: "a", count: 41), to: 40).utf16.count == 40)
        #expect(People.clipped("ab\u{1F642}", to: 3) == "ab", "never half a character")
        #expect(People.userField == 40 && People.displayField == 72 && People.passwordField == 136)
    }
}
