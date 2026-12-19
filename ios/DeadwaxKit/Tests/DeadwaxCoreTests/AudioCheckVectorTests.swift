import Foundation
import Testing
@testable import DeadwaxCore

/// Fixtures/care/library-care-vectors.json's fake FLAC check (F3a): the web's lib/audioCheck.ts run as it is, and
/// app/LibraryCare.tsx's and app/useLibraryCare.ts's own rules for it read out of their source - replayed here through
/// AudioCheck and CareRuns' `checking`, case for case.
@Suite struct AudioCheckVectorTests {
    let fixture = try! JSONDecoder().decode(Web.self, from: Fixtures.data("care/library-care-vectors.json"))

    static func same(_ a: String?, _ b: String?) -> Bool { Screens.same(a, b) }

    static func answer(_ web: Web) -> AudioCheckAnswer { EditVectorTests.decoded(AudioCheckAnswer.self, web) }

    static func album(_ web: Web) -> ScanAlbum { EditVectorTests.scanAlbum(web) }

    /// A run as the web holds it, every count, list and word.
    static func same(_ run: AudioCheck.Run, _ web: Web) -> Bool {
        guard run.total == web["total"].int, run.done == web["done"].int, run.running == web["running"].bool,
              run.answered == web["answered"].int, run.measured == web["measured"].int, sameTally(run.tally, web["tally"]),
              same(run.cannot, web["cannot"].string) else { return false }
        return AudioCheck.Group.allCases.allSatisfy { (group: AudioCheck.Group) -> Bool in
            let rows = run.rows(group), webRows = web["found"][group.rawValue].list
            return rows.count == webRows.count && zip(rows, webRows).allSatisfy { (row: AudioCheck.FoundRow, webRow: Web) -> Bool in
                same(row.path, webRow["path"].string) && same(row.name, webRow["name"].string)
                    && same(row.line, webRow["line"].string) && row.deleted == (webRow["deleted"].bool ?? false)
            }
        }
    }

    /// A step's counts as the web's progress holds them (its lists are the final's).
    static func sameCounts(_ run: AudioCheck.Run, _ web: Web) -> Bool {
        run.done == web["done"].int && run.answered == web["answered"].int && run.measured == web["measured"].int
            && sameTally(run.tally, web["tally"])
    }

    static func sameTally(_ tally: AudioCheck.Tally, _ web: Web) -> Bool {
        tally.lossy == web["lossy"].int && tally.padded == web["padded"].int && tally.upsampled == web["upsampled"].int
            && tally.borderline == web["borderline"].int && tally.odd == web["odd"].int
            && tally.unreadable == web["unreadable"].int && tally.failed == web["failed"].int
    }

    /// A run of the web's shape made into the Swift one, for the summaries and the moves.
    static func run(_ web: Web) -> AudioCheck.Run {
        var run = AudioCheck.start(web["total"].int!)
        run.done = web["done"].int!
        run.running = web["running"].bool!
        run.answered = web["answered"].int!
        run.measured = web["measured"].int!
        let tally = web["tally"]
        run.tally = AudioCheck.Tally(lossy: tally["lossy"].int!, padded: tally["padded"].int!, upsampled: tally["upsampled"].int!,
                                     borderline: tally["borderline"].int!, odd: tally["odd"].int!,
                                     unreadable: tally["unreadable"].int!, failed: tally["failed"].int!)
        for group in AudioCheck.Group.allCases {
            let rows = web["found"][group.rawValue].list.map { (row: Web) -> AudioCheck.FoundRow in
                AudioCheck.FoundRow(path: row["path"].string!, name: row["name"].string!, line: row["line"].string!,
                                    deleted: row["deleted"].bool ?? false)
            }
            if !rows.isEmpty { run.found[group] = rows }
        }
        run.cannot = web["cannot"].string
        return run
    }

    @Test func theFixtureHoldsTheCheck() {
        expectMadeFrom(fixture, ["ui/src/lib/audioCheck.ts", "ui/src/app/LibraryCare.tsx the check, by its part",
                                 "ui/src/app/LibraryCare.tsx the check's albums", "ui/src/app/LibraryCare.tsx the check's note",
                                 "ui/src/app/LibraryCare.tsx a server that can check nothing",
                                 "ui/src/app/LibraryCare.tsx an edit heard", "ui/src/app/useLibraryCare.ts a failed call, counted",
                                 "ui/src/app/useLibraryCare.ts a check that answered, behind",
                                 "ui/src/app/useLibraryCare.ts an edit heard, never while it runs"])
        #expect(fixture["checkRuns"].list.count == 34)
        #expect(fixture["checkAnswers"].list.count == 109)
        #expect(fixture["checkPages"].list.count == 48)
        #expect(fixture["checkSteps"].list.count == 24)
    }

    @Test func theWordsAreTheWebs() {
        let words = fixture["checkWords"]
        #expect(Self.same(AudioCheck.label, words["label"].string))
        #expect(Self.same(AudioCheck.title, words["title"].string))
        #expect(Self.same(AudioCheck.away, words["away"].string))
        #expect(Self.same(AudioCheck.callFailed, words["callFailed"].string))
        #expect(AudioCheck.awayLimit == words["awayLimit"].int)
        #expect(Self.same(LibraryCare.checking, words["checking"].string))
        #expect(AudioCheck.Group.allCases.map(\.rawValue) == words["groups"].list.compactMap(\.string))
        for group in AudioCheck.Group.allCases {
            #expect(Self.same(group.title, words["titles"][group.rawValue].string), "\(group)")
        }
        for each in fixture["checkPlans"].list {
            let words = AudioCheck.planWords(count: each["count"].int!, typed: each["typed"].string!, withFlacs: each["withFlacs"].int!)
            #expect(Self.same(words, each["words"].string), "\(each)")
        }
        for each in fixture["cannotWords"].list {
            let words = AudioCheck.cannotWords(missing: each["missing"].string, detail: each["detail"].bool!)
            #expect(Self.same(words, each["words"].string), "\(each)")
            // the row's line and the note under it make the web's one sentence
            let rest = AudioCheck.cannotRest(missing: each["missing"].string, detail: each["detail"].bool!)
            #expect(Self.same(rest.isEmpty ? AudioCheck.cannotLead : AudioCheck.cannotLead + " " + rest, each["words"].string))
        }
    }

    @Test func eachAnswerComesToWhatTheWebsComesTo() {
        for each in fixture["checkAnswers"].list {
            let answer = Self.answer(each["answer"])
            #expect(AudioCheck.groups(answer).map(\.rawValue) == each["groups"].list.compactMap(\.string), "\(each)")
            for group in AudioCheck.Group.allCases {
                #expect(Self.same(AudioCheck.line(group, answer), each["lines"][group.rawValue].string), "\(group) of \(each)")
            }
        }
        for each in fixture["checkNames"].list {
            #expect(Self.same(AudioCheck.name(Self.album(each["album"])), each["name"].string), "\(each)")
        }
    }

    /// Each run through runCheck replayed through CareRuns: begun over its albums, Stop pressed before the album runCheck
    /// was stopped before, each album's outcome told - the list walked once, a 503 ending it with the album not done, three
    /// albums in a row never answered ending it too.
    @Test func checkRunsGoAsTheWebsGo() {
        for each in fixture["checkRuns"].list {
            let albums = each["albums"].list.map(Self.album)
            let outcomes = each["outcomes"].list.compactMap(\.string)
            let answers = each["answers"].list
            let progress = each["progress"].list
            let stopBefore = each["stopBefore"].int
            var runs = CareRuns()
            runs.readLanded(runs.readBegan())
            let said1 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
            #expect(said1, "\(each)")
            #expect(Self.sameCounts(runs.checking!.run, progress[0]))
            var asked = 0, told = 0
            var measured: Bool?
            loop: while true {
                if asked == stopBefore { runs.stopCheck() }
                asked += 1
                switch runs.nextCheck(allowed: true, online: true) {
                case .album(let album):
                    let at = albums.firstIndex(of: album)!
                    #expect(at == told, "walked in order, once: \(each)")
                    told += 1
                    let step: AudioCheck.Step
                    switch outcomes[at] {
                    case "answer": step = .answered(Self.answer(answers[at]))
                    case "throw": step = AudioCheck.step(nil)
                    case "cannot": step = .cannot("This server can't check FLAC files (deadwax is running without numpy).")
                    case "away": step = .failed("deadwax isn't answering.", away: true)
                    default: step = .failed("That album is not inside the library.", away: false)
                    }
                    runs.finishedCheck(step)
                    if outcomes[at] != "cannot" {
                        #expect(Self.sameCounts(runs.checking!.run, progress[told]), "\(each) after \(at)")
                    }
                case .ended(let didMeasure):
                    measured = didMeasure
                    break loop
                case .nothing:
                    Issue.record("a check under way always has an album or an end")
                    break loop
                }
            }
            let final = each["final"]
            #expect(runs.checking == nil)
            #expect(!runs.running)
            #expect(Self.same(runs.checked!.run, final), "\(each)")
            #expect(Self.sameCounts(runs.checked!.run, progress[progress.count - 1]))
            #expect(Self.same(runs.checkResult, each["summary"].string), "\(each)")
            #expect(Self.same(runs.checkResult, each["result"].string))
            #expect(measured == (final["measured"].int! > 0))
            #expect((runs.checkBehind != nil) == (final["answered"].int! > 0), "\(each)")
            #expect(runs.checkFound == runs.checked!.run)
            // asked again, nothing: the list is never walked twice
            let said2 = runs.nextCheck(allowed: true, online: true)
            #expect(said2 == .nothing)
        }
    }

    @Test func summariesAreTheWebs() {
        for each in fixture["checkSummaries"].list {
            #expect(Self.same(AudioCheck.summary(Self.run(each["run"])), each["words"].string), "\(each)")
        }
    }

    @Test func anEditMovesTheRowsAsTheWebsMoves() {
        for each in fixture["checkMoved"].list {
            let run = Self.run(each["run"])
            let moved = AudioCheck.moved(run, from: each["from"].string!, to: each["to"].string)
            #expect(Self.same(moved, each["moved"]), "\(each)")
            if each["same"].bool! { #expect(moved == run) }
        }
        // (the fix round) each heard through CareRuns.checkedMoved itself, over a finished run listing the folder
        for each in fixture["checkHeard"].list {
            let change = each["change"]
            let from = change["from"].string!
            let path = change["album"]["path"].string
            let album: ScanAlbum? = path.map { ScanAlbum(path: $0) }
            let heard = NeedsLook.FolderChange(from: from, album: album, deleted: change["deleted"].bool!)
            var runs = AudioCheckTests.runs()
            let began = runs.startCheck([AudioCheckTests.album(from)], allowed: true, online: true, cannot: false)
            #expect(began)
            _ = runs.nextCheck(allowed: true, online: true)
            runs.finishedCheck(.answered(AudioCheckTests.answer(flagged: true)))
            _ = runs.nextCheck(allowed: true, online: true)
            let before = runs.checked!.run
            #expect(before.rows(.flagged).map(\.path) == [from])
            runs.checkedMoved(heard)
            let after = runs.checked!.run
            let to = each["heard"]["to"]
            if to.string == "unheard" {
                #expect(after == before, "\(each)")
            } else {
                #expect(after == AudioCheck.moved(before, from: from, to: to.string), "\(each)")
                let row = after.rows(.flagged)[0]
                if let path = to.string {
                    #expect(row.path == path && !row.deleted, "\(each)")
                } else {
                    #expect(row.deleted, "\(each)")
                }
            }
        }
    }

    /// A failed call counted as the web counts it - a 503 ends the run, never answered counts toward its end - and the
    /// apps' own 403, which stops it as it stops a Get (App Design's ruling 12).
    @Test func aFailedCallCountsAsTheWebsCounts() {
        let server = try! ServerAddress.parse("192.168.3.20:8090").get()
        let none = APIFailure.NoAnswer(server: server, method: "POST", path: "/library/audio_check", reason: "offline", device: .iPhone)
        for each in fixture["checkSteps"].list {
            let kind = each["kind"].string!
            let error: APIFailure
            if let status = each["status"].int {
                let detail: String? = kind == "refused" ? "that album is not inside the library" : nil
                error = .answered(.init(status: status, method: "POST", path: "/library/audio_check", detail: detail))
            } else {
                error = kind == "offline" ? .offline(none) : kind == "timeout" ? .timeout(none) : .other("boom")
            }
            #expect(ErrorWords.kind(of: error).rawValue == kind, "\(each)")
            for admin in [false, true] {
                let said = ErrorWords.notice("", error, admin: admin, failed: AudioCheck.callFailed, retry: true)
                let words = said.hasSuffix(")") ? said : ErrorWords.asSentence(said)
                let step = AudioCheck.step(failure: error, admin: admin)
                let outcome = each["outcome"]
                if !outcome["cannot"].isNull {
                    #expect(step == .cannot(words), "\(each)")
                } else if each["status"].int == 403 {
                    #expect(outcome["away"].bool == false)
                    #expect(step == .forbidden(words), "\(each)")
                } else {
                    #expect(step == .failed(words, away: outcome["away"].bool!), "\(each)")
                }
            }
        }
    }

    @Test func thePageOffersTheCheckAsTheWebsDoes() {
        let libraries = fixture["checkLibraries"].list.map { $0.list.map(Self.album) }
        for each in fixture["checkPages"].list {
            let albums = libraries[each["library"].int!]
            let typed = each["care"]["narrow"].string!
            let scan: AudioCheckScan? = each["audioCheck"].isNull ? nil
                : EditVectorTests.decoded(AudioCheckScan.self, each["audioCheck"])
            let cannot = scan?.available == false
            #expect(cannot == each["cannot"].bool, "\(each)")
            let inScope = LibraryCare.narrow(albums, typed)
            let targets = AudioCheck.targets(real: each["real"].bool!, behind: each["care"]["checkBehind"].bool!, cannot: cannot,
                                             inScope: inScope)
            if each["targets"].isNull {
                #expect(targets == nil, "\(each)")
            } else {
                #expect(targets?.count == each["targets"].list.count, "\(each)")
                #expect(zip(targets ?? [], each["targets"].list).allSatisfy { Self.same($0.path, $1.string) })
            }
            let note = AudioCheck.note(targets: targets, cannot: cannot, missing: scan?.missing, detail: each["detail"].bool!,
                                       typed: typed, withFlacs: AudioCheck.withFlacs(inScope))
            #expect(Self.same(note, each["plan"].string), "\(each)")
        }
    }
}
