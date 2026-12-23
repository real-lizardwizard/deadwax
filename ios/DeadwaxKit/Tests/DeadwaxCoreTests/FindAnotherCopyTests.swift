import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import DeadwaxCore

/// Find Another Copy's ask (F4c - notes/ios.md "Find Another Copy, the ask (F4c)"): it ends in a person's songs being
/// deleted, with no undo, so what can be sent is held here - every way a search, an answer, a question and a yes can be
/// put together, and that only one of them makes a body that replaces anything. The rules the web's TypeScript has are
/// ReplaceVectorTests' and GetVectorTests'; these are the ones its hook and components keep, and the apps' own.
@Suite struct FindAnotherCopyTests {
    /// The scan's spelling, and the server's own of the same folder: different strings, as they may be.
    static let scanned = "Portishead/Third (2008)"
    static let spelled = "./Portishead/Third (2008)"

    static let album = ScanAlbum(path: scanned, artist: "Portishead", album: "Third", releaseMbid: "r-cd",
                                 releaseGroupMbid: "g-third", trackCount: 11, formats: ["flac"], totalSize: 432_013_312)
    static let release = GetRelease.build(group: GetTests.group, release: GetTests.pressing)
    static let get = SourcesFind(release)
    static let another = SourcesFind(release, replacing: ReplaceTarget(album))

    static let source = LeftOutPerson(reason: "source", words: "The copy you have came from here")

    static func copy(_ user: String, _ folder: String = "Third", score: Double = 0.9, size: Double = 0,
                     leftOut: LeftOutPerson? = nil) -> Candidate {
        Candidate(username: user, directory: "Music\\\(folder)", directoryName: folder, score: score, formats: ["flac"],
                  totalSize: size, bitDepths: [24], sampleRates: [96000],
                  files: [CandidateFile(filename: "Music\\\(folder)\\01 \(user).flac", size: 31_415_926)], leftOut: leftOut)
    }

    static func answer(_ candidates: [Candidate], store: StoreStateAnswer = StoreStateAnswer(), path: String? = spelled,
                       people: [FindReplaces.Person] = []) -> FindCandidatesAnswer {
        let replaces: FindReplaces? = path.map { (path: String) -> FindReplaces in FindReplaces(path: path, people: people) }
        return FindCandidatesAnswer(query: "Portishead Third", responseCount: 41, candidates: candidates, store: store,
                                    replaces: replaces)
    }

    static func found(_ find: SourcesFind, _ answer: FindCandidatesAnswer, server: String? = "3.0.14") -> SourcesFound {
        SourcesFound(find, answer: answer, format: .preferLossless, server: server)
    }

    /// The question's one consent, as a page gives it: asked, up, and pressed once it could have been read.
    static func yes(_ question: CopyQuestion) throws -> CopyConsent {
        var asking = CopyAsking()
        asking.ask(question)
        asking.isUp(question, at: 100)
        let consent = asking.yes(at: 101)
        return try #require(consent)
    }

    private struct SentFolder: Decodable { let replaces: String? }

    /// A body's `replaces` as it goes over the wire, its bytes - nil when it has none.
    static func sentFolder(_ body: some Encodable) throws -> [UInt8]? {
        let sent = try JSONDecoder().decode(SentFolder.self, from: JSONEncoder().encode(body))
        return sent.replaces.map { (folder: String) -> [UInt8] in Array(folder.utf8) }
    }

    static func keys(_ body: some Encodable) throws -> Set<String> {
        Set(try JSONDecoder().decode([String: SentValue].self, from: JSONEncoder().encode(body)).keys)
    }

    static let held = HeldPressing(path: scanned, paths: [scanned], trackCount: 11, expectedTracks: 11, formats: ["flac"],
                                   complete: true, yours: true)
    static let filters = CandidateFilters()

    // MARK: an ordinary Get

    /// An ordinary Get's two bodies have no `replaces` at all: not null, not empty - no such field.
    @Test func aGetsBodiesHaveNoFolderInThem() throws {
        let body = Self.get.body(format: .preferLossless, queryOverride: "third")
        #expect(try !Self.keys(body).contains("replaces"))
        let bob = Self.copy("bob")
        let download = try #require(Self.found(Self.get, Self.answer([bob], path: nil)).get(bob, shown: [bob]))
        #expect(try Self.keys(download) == ["username", "files", "directory", "release", "alternatives", "quality"])
    }

    /// (d) An ordinary search can never produce a body that replaces, whatever its answer carries: a server that answered
    /// it as another copy's, naming a folder and who is left out, still gets a Get.
    @Test func anOrdinarySearchNeverReplacesWhateverItsAnswerSays() throws {
        let bob = Self.copy("bob")
        let jane = Self.copy("jane", leftOut: Self.source)
        let answer = Self.answer([bob, jane], store: StoreStateAnswer(held: Self.held),
                                 people: [.init(username: "jane", leftOut: Self.source)])
        let found = Self.found(Self.get, answer)
        for card in [bob, jane] {
            #expect(found.question(card, shown: [bob, jane]) == nil, "\(card.username)")
            let body = try #require(found.get(card, shown: [bob, jane]))
            #expect(body.replaces == nil)
            #expect(try !Self.keys(body).contains("replaces"))
            #expect(body.alternatives.count == 1, "and its runners-up are the web's: everybody shown")
        }
        #expect(found.replaces == nil && found.notAsked == nil && found.leftOutWords(jane) == nil)
        #expect(found.store == answer.store, "what you have is said as it always was")
        #expect(found.box(floor: nil, joins: true)?.kind == .held)
        // nor does a consent handed to it: it searched for no folder
        let question = try #require(Self.found(Self.another, answer).question(bob, shown: [bob]))
        #expect(Self.get.replace(try Self.yes(question)) == .failure(.otherSearch))
    }

    // MARK: a search for another copy stays one

    /// (c) Every run a search makes - a Get, Try Again, Search Again with its words changed or not, and each of those run
    /// again as deadwax comes back - asks for the folder it was made for, as the scan spells it.
    @Test func everyRunOfTheSearchAsksForTheSameFolder() throws {
        let lost: [any Error] = [URLError(.notConnectedToInternet), URLError(.timedOut)]
        var runs: [SourcesRun] = [.fresh, .requery(override: ""), .requery(override: "third portishead")]
        for run in [SourcesRun.fresh, .requery(override: ""), .requery(override: "third portishead")] {
            for error in lost {
                let again = try #require(SourcesRun.onReturn(run, error: error))
                #expect(again == run, "the very run it was")
                runs.append(again)
            }
        }
        #expect(runs.count == 9)
        for run in runs {
            for format in FormatPreference.allCases {
                let body = Self.another.body(format: format, queryOverride: run.override)
                #expect(try Self.sentFolder(body) == Array(Self.scanned.utf8), "\(run)")
                #expect(body.queryOverride == run.override && body.release == Self.release)
            }
        }
    }

    /// (c) No answer turns it into an ordinary one: not one naming a folder, not one from a server that knows nothing of
    /// it, not the early one for a pressing on its way, which says nothing of a replace. Its Get makes no body, for anyone.
    @Test func noAnswerMakesAnOrdinaryGetOfIt() {
        let bob = Self.copy("bob")
        let jane = Self.copy("jane", leftOut: Self.source)
        let coming = StoreStateAnswer(downloading: DownloadInFlight(jobId: 41, status: "downloading", username: "mellotron",
                                                                    files: 11, doneFiles: 4, yours: true))
        let answers = [Self.answer([bob, jane]), Self.answer([bob, jane], path: nil), Self.answer([bob, jane], path: ""),
                       Self.answer([bob, jane], store: StoreStateAnswer(held: Self.held)),
                       Self.answer([], store: coming, path: nil), Self.answer([bob], store: coming, path: nil)]
        for answer in answers {
            let found = Self.found(Self.another, answer)
            for card in [bob, jane] { #expect(found.get(card, shown: [bob, jane]) == nil) }
        }
    }

    /// Nothing is picked for you: a fresh search, Try Again and a return from out of reach are all `fresh`, and none picks
    /// - where an ordinary search with the very same answer does.
    @Test func nothingIsEverPickedInIt() {
        let best = Self.copy("bob", score: 0.99)
        for mode in [GetMode.pick, .sources] {
            for fresh in [true, false] {
                for answer in [Self.answer([best]), Self.answer([best], path: nil), Self.answer([])] {
                    let found = Self.found(Self.another, answer)
                    #expect(found.autoPick(fresh: fresh, mode: mode, filters: Self.filters) == .off, "\(mode) \(fresh)")
                }
            }
        }
        let ordinary = Self.found(Self.get, Self.answer([best], path: nil))
        #expect(ordinary.autoPick(fresh: true, mode: .pick, filters: Self.filters) == .picked(best, list: [best]))
    }

    // MARK: the question, and what a yes sends

    /// What is sent is the copy the question named, for the folder the server spelled - its own string, byte for byte.
    @Test func aYesSendsTheCopyNamedAndTheServersFolder() throws {
        let bob = Self.copy("bob")
        let shown = [bob, Self.copy("amy")]
        let found = Self.found(Self.another, Self.answer(shown))
        let question = try #require(found.question(bob, shown: shown))
        #expect(question.target.path == Self.scanned, "the folder it names is the scan's")
        let body = try Self.another.replace(try Self.yes(question)).get()
        #expect(body.username == "bob" && body.directory == bob.directory && body.files == bob.files)
        #expect(body.release == Self.release && body.alternatives.map(\.username) == ["amy"])
        #expect(try Self.sentFolder(body) == Array(Self.spelled.utf8), "what is sent is the server's")
        #expect(try Self.keys(body) == ["username", "files", "directory", "release", "alternatives", "quality", "replaces"])
    }

    /// (a) The body is the consent's own: a list sorted again, and another answer landing under the question - the same
    /// person's folder holding other files by then, or gone - change nothing of what a yes to it sends.
    @Test func aListThatMovedUnderTheQuestionSendsNoOtherCopy() throws {
        let bob = Self.copy("bob", score: 0.7, size: 1)
        let amy = Self.copy("amy", score: 0.9, size: 2)
        let first = Self.found(Self.another, Self.answer([amy, bob]))
        let question = try #require(first.question(bob, shown: Sources.sorted([amy, bob], .sizeAsc)))
        let consent = try Self.yes(question)
        let asked = try Self.another.replace(consent).get()
        #expect(asked.username == "bob" && asked.files.map(\.filename) == ["Music\\Third\\01 bob.flac"])
        // the second answer: amy at the top, bob's folder now another set of files, under another folder of the server's
        let moved = Candidate(username: "bob", directory: bob.directory, score: 0.9, formats: ["mp3"],
                              files: [CandidateFile(filename: "Music\\Third\\other.mp3", size: 1)])
        let second = Self.found(Self.another, Self.answer([amy, moved], path: "Portishead/Elsewhere"))
        #expect(second.question(moved, shown: [amy, moved])?.candidate == moved, "a question of its own")
        #expect(try second.find.replace(consent).get() == asked, "and the first one's yes is the first one's still")
        #expect(try Self.sentFolder(asked) == Array(Self.spelled.utf8))
    }

    /// (b) Nobody left out is ever asked about, so there is no consent to their copy: not from their card as this answer
    /// marks it, nor from a card an earlier answer gave before they were left out, nor for anyone not in this answer.
    @Test func aPersonLeftOutGetsNoQuestion() {
        let bob = Self.copy("bob")
        let left = Self.copy("jane", leftOut: Self.source)
        let before = Self.copy("jane")
        let people = [FindReplaces.Person(username: "jane", leftOut: Self.source)]
        let found = Self.found(Self.another, Self.answer([bob, left], people: people))
        #expect(found.question(left, shown: [bob, left]) == nil)
        #expect(found.question(before, shown: [bob, before]) == nil, "a stale card of theirs")
        #expect(found.question(Self.copy("jane", "Another Folder"), shown: [bob]) == nil, "whatever folder of theirs")
        #expect(found.question(Self.copy("zed"), shown: [bob]) == nil, "a card of no answer here")
        // named among the people and not marked on the card: left out all the same
        let unmarked = Self.found(Self.another, Self.answer([bob, before], people: people))
        #expect(unmarked.question(before, shown: [bob, before]) == nil)
        // and marked on the card with nobody named beside it: the same - as asked about, and as a runner-up
        let unnamed = Self.found(Self.another, Self.answer([bob, left], people: []))
        #expect(unnamed.question(left, shown: [bob, left]) == nil)
        #expect(unnamed.question(bob, shown: [bob, left])?.runnersUp == [bob])
        #expect(found.question(bob, shown: [bob, left])?.runnersUp == [bob], "and never among the runners-up")
    }

    /// The runners-up sent: the list as it was shown, the first ten, the copy itself and everyone left out not among them.
    @Test func theRunnersUpAreTenAndNoneLeftOut() throws {
        var shown = (0..<14).map { (at: Int) -> Candidate in Self.copy("peer\(at)", leftOut: at % 4 == 1 ? Self.source : nil) }
        shown.append(Self.copy("late"))
        let picked = shown[2]
        let found = Self.found(Self.another, Self.answer(shown))
        let question = try #require(found.question(picked, shown: shown))
        let body = try Self.another.replace(try Self.yes(question)).get()
        #expect(body.alternatives.map(\.username) == ["peer0", "peer3", "peer4", "peer6", "peer7", "peer8", "peer10",
                                                      "peer11", "peer12", "late"])
        // and were one to reach the body, it is dropped there too
        let direct = EnqueueBody(candidate: picked, release: Self.release, shown: shown, replaces: Self.spelled)
        #expect(!direct.alternatives.contains { (each: EnqueueBody.Alternative) -> Bool in each.username == "peer1" })
    }

    /// (f) One question gives one consent: a second press of the red button, its sheet still going down, has nothing to
    /// say yes to - nor has one after Cancel, or after another answer put the question away.
    @Test func aQuestionIsAnsweredOnce() throws {
        let bob = Self.copy("bob")
        let question = try #require(Self.found(Self.another, Self.answer([bob])).question(bob, shown: [bob]))
        var asking = CopyAsking()
        let unasked = asking.yes(at: 9)
        #expect(unasked == nil, "nothing asked")
        asking.ask(question)
        #expect(asking.question == question)
        asking.isUp(question, at: 10)
        let first = asking.yes(at: 11)
        let second = asking.yes(at: 11)
        #expect(first != nil)
        #expect(second == nil && asking.question == nil, "a second press")
        asking.ask(question)
        asking.isUp(question, at: 20)
        asking.away()
        let cancelled = asking.yes(at: 30)
        #expect(cancelled == nil, "after Cancel")
        // and its being up is over with it: asked again, it is up only once it says so again
        asking.ask(question)
        let early = asking.yes(at: 40)
        #expect(early == nil && asking.question == question)
    }

    /// The second tap of a double tap on a copy's Get can land on the red button: a yes counts only half a second after
    /// the question said it was up, never from the tap that asked it - and before that a press does nothing at all.
    @Test func aYesCountsOnlyOnceTheQuestionCouldHaveBeenRead() throws {
        let bob = Self.copy("bob")
        let question = try #require(Self.found(Self.another, Self.answer([bob])).question(bob, shown: [bob]))
        #expect(CopyAsking.leastUp == 0.5)
        // asked at 100, its sheet a slow slide: however long that takes, no yes counts before it says it is up
        var asking = CopyAsking()
        asking.ask(question)
        for now in [100, 100.4, 100.6, 160] {
            let sliding = asking.yes(at: now)
            #expect(sliding == nil && asking.question == question, "still sliding at \(now)")
        }
        // up at 200: either side of the half second, the question staying for the press that counts
        asking.isUp(question, at: 200)
        for now in [200, 200.1, 200.499] {
            let soon = asking.yes(at: now)
            #expect(soon == nil && asking.question == question, "too soon at \(now)")
        }
        // its sheet saying so again (something over it gone) doesn't begin the half second again
        asking.isUp(question, at: 200.4)
        let read = asking.yes(at: 200.5)
        #expect(read != nil && asking.question == nil)
    }

    /// One question at a time: a press on another copy's Get as the first one's sheet comes up changes nothing of it, and
    /// only its own sheet says it is up.
    @Test func theQuestionUpIsTheOneAsked() throws {
        let cards = [Self.copy("bob"), Self.copy("amy")]
        let found = Self.found(Self.another, Self.answer(cards))
        let bobs = try #require(found.question(cards[0], shown: cards))
        let amys = try #require(found.question(cards[1], shown: cards))
        var asking = CopyAsking()
        asking.ask(bobs)
        asking.isUp(bobs, at: 10)
        asking.ask(amys)
        asking.ask(bobs)
        #expect(asking.question == bobs)
        let consent = asking.yes(at: 10.5)
        #expect(consent?.candidate.username == "bob", "and it is still up: asked for twice, answered as it was")
        // the first one's sheet, going, says nothing for the second
        asking.ask(amys)
        asking.isUp(bobs, at: 11)
        let early = asking.yes(at: 12)
        #expect(early == nil && asking.question == amys)
    }

    // MARK: which folder

    /// (g) The folder a question named is compared to the code unit: an accent spelled as one character or as two is the
    /// same text to Swift and two folders on a disk - and a yes for the one is refused by a search for the other.
    @Test func twoSpellingsOfOneNameAreTwoFolders() throws {
        let folders = try ReplaceVectors.load().folders
        #expect(folders.contains { (each: ReplaceVectors.Folder) -> Bool in !each.same && each.named == each.searched },
                "a pair Swift calls equal is among them")
        let bob = Self.copy("bob")
        for each in folders {
            func find(_ path: String) -> SourcesFind {
                SourcesFind(Self.release, replacing: ReplaceTarget(ScanAlbum(path: path, artist: "A", album: "B")))
            }
            let question = try #require(Self.found(find(each.named), Self.answer([bob])).question(bob, shown: [bob]))
            let sent = find(each.searched).replace(try Self.yes(question))
            if each.same {
                #expect(try Self.sentFolder(sent.get()) == Array(Self.spelled.utf8), "\(each.named)")
            } else {
                #expect(sent == .failure(.otherSearch), "\(each.named.utf16.count) / \(each.searched.utf16.count)")
            }
            #expect((find(each.named) == find(each.searched)) == each.same)
        }
    }

    /// (g) ...and the path sent is the server's own string in whichever spelling it used, never made from the album's name
    /// or the scan's.
    @Test func theServersSpellingIsSentAsItIs() throws {
        let scan = try ScanAlbumTests.fixture().scan
        let debut = try #require(scan.albums.first { (album: ScanAlbum) -> Bool in album.album == "Debut" })
        let composed = debut.path.precomposedStringWithCanonicalMapping
        let bob = Self.copy("bob")
        for path in [debut.path, composed, "/music/\(debut.path)"] {
            let find = SourcesFind(Self.release, replacing: ReplaceTarget(debut))
            #expect(try Self.sentFolder(find.body(format: .any)) == Array(debut.path.utf8), "Find is asked the scan's")
            let question = try #require(Self.found(find, Self.answer([bob], path: path)).question(bob, shown: [bob]))
            #expect(try Self.sentFolder(find.replace(try Self.yes(question)).get()) == Array(path.utf8))
        }
        #expect(Array(debut.path.utf8) != Array(composed.utf8))
    }

    /// 3.0.12 and 3.0.13 name the folder and mark who is left out, and drop `replaces` from the download sent back: a yes
    /// there would be an ordinary Get. So their answers are read as the older ones that name none - no question, so no
    /// consent and no body - and said the same. As is a server whose version isn't known.
    @Test func aServerThatWouldDropTheFolderIsNeverAsked() {
        let bob = Self.copy("bob")
        let coming = StoreStateAnswer(downloading: DownloadInFlight(jobId: 1, status: "queued", username: "x", files: 1,
                                                                    doneFiles: 0))
        for server in ["3.0.11", "3.0.12", "3.0.13", "3.0.13-player.9", "x", nil] as [String?] {
            let found = Self.found(Self.another, Self.answer([bob]), server: server)
            let said = server ?? "nil"
            #expect(found.question(bob, shown: [bob]) == nil, "\(said)")
            #expect(found.get(bob, shown: [bob]) == nil, "nor an ordinary Get of it: \(said)")
            #expect(found.notAsked == .noFolder && found.stands(floor: nil, joins: true), "\(said)")
            #expect(Self.found(Self.another, Self.answer([], store: coming), server: server).notAsked == nil, "\(said)")
            // an ordinary search is every server's, as it was
            let ordinary = Self.found(Self.get, Self.answer([bob], path: nil), server: server)
            #expect(ordinary.get(bob, shown: [bob]) != nil && ordinary.notAsked == nil, "\(said)")
        }
        for server in ["3.0.14", "3.0.19", "3.1.0", "4.0.0"] {
            let found = Self.found(Self.another, Self.answer([bob]), server: server)
            #expect(found.question(bob, shown: [bob]) != nil && found.notAsked == nil, "\(server)")
        }
    }

    /// A server from before Find Another Copy (3.0.8 to 3.0.11) names no folder: nothing can be asked about, let alone
    /// sent, and it is said - never for the early answer of a pressing already on its way.
    @Test func anAnswerThatNamesNoFolderAsksForNothing() {
        let bob = Self.copy("bob")
        for path in [nil, ""] as [String?] {
            let found = Self.found(Self.another, Self.answer([bob], store: StoreStateAnswer(held: Self.held), path: path))
            #expect(found.question(bob, shown: [bob]) == nil)
            #expect(found.notAsked == .noFolder)
        }
        #expect(Self.found(Self.another, Self.answer([bob])).notAsked == nil)
        let coming = StoreStateAnswer(downloading: DownloadInFlight(jobId: 1, status: "queued", username: "x", files: 1,
                                                                    doneFiles: 0))
        #expect(Self.found(Self.another, Self.answer([], store: coming, path: nil)).notAsked == nil)
        // the words: the web's for anyone, and why for whoever runs deadwax - the app being no page
        #expect(NotAsked.noFolder.said == ReplaceCopy.notAsked && NotAsked.otherSearch.said == ReplaceCopy.notAsked)
        #expect(NotAsked.noFolder.why == ReplaceCopy.noFolderWhy.replacingOccurrences(of: "this page", with: "this app"))
        #expect(NotAsked.noFolder.why != ReplaceCopy.noFolderWhy)
        #expect(NotAsked.otherSearch.why == ReplaceCopy.otherSearchWhy)
    }

    // MARK: what stands in the sources' place

    /// The copy you have is the point of the search, never a bar to it: held whole or in part, nothing is said of it. A
    /// download of the pressing on its way still stands there, with no Join: joining somebody's Get replaces nothing.
    @Test func theCopyHeldIsNeverABarAndNothingIsJoined() {
        let part = HeldPressing(path: Self.scanned, paths: [Self.scanned], trackCount: 4, expectedTracks: 11,
                                formats: ["flac"], complete: false, yours: true)
        for held in [Self.held, part] {
            let answer = Self.answer([Self.copy("bob")], store: StoreStateAnswer(held: held))
            let found = Self.found(Self.another, answer)
            #expect(found.box(floor: nil, joins: true) == nil && StoreLine.notes(found.store).isEmpty)
            let ordinary = Self.found(Self.get, answer)
            #expect(ordinary.box(floor: nil, joins: true) != nil || !StoreLine.notes(ordinary.store).isEmpty)
        }
        let theirs = DownloadInFlight(jobId: 41, status: "downloading", username: "mellotron", files: 11, doneFiles: 4,
                                      yours: false, formats: ["flac"])
        let answer = Self.answer([], store: StoreStateAnswer(held: Self.held, downloading: theirs), path: nil)
        let box = Self.found(Self.another, answer).box(floor: nil, joins: true)
        #expect(box?.kind == .downloading && box?.joinJobId == nil && box?.add == false)
        #expect(box?.lines.contains(StoreLine.joinNote(.requests)) == false, "nor said to be joined")
        #expect(Self.found(Self.get, answer).box(floor: nil, joins: true)?.joinJobId == 41)
    }

    /// Whoever is left out is last under every order and never the best match, with the server's words for why.
    @Test func whoeverIsLeftOutIsLastAndNeverTheBest() {
        let jane = Self.copy("jane", score: 1, size: 9, leftOut: Self.source)
        let cards = [jane, Self.copy("bob", score: 0.5, size: 1), Self.copy("amy", score: 0.8, size: 5)]
        for sort in CandidateSort.allCases {
            #expect(Sources.sorted(cards, sort).last?.username == "jane", "\(sort)")
        }
        #expect(Sources.best(cards) == Sources.key(cards[1]) && Sources.best([jane]) == nil)
        let found = Self.found(Self.another, Self.answer(cards))
        #expect(found.leftOutWords(jane) == "The copy you have came from here" && found.leftOutWords(cards[1]) == nil)
    }

    /// Whichever half of the answer says it - a card's own mark, or the people beside the cards - a person is left out on
    /// every card of theirs, and all that reads a card goes by the one mark: its words, its place, the best match, the
    /// question and the runners-up. So no card has a live Get that does nothing.
    @Test func everythingGoesByOneMark() throws {
        let refused = LeftOutPerson(reason: "refused", why: "lossy", words: "Their copy was refused")
        let cards = [Self.copy("jane", score: 1, size: 9), Self.copy("bob", score: 0.5, size: 1),
                     Self.copy("kim", "Third", score: 0.95, size: 8, leftOut: refused),
                     Self.copy("kim", "Third (Deluxe)", score: 0.9, size: 7), Self.copy("Jane", score: 0.4, size: 2)]
        let people = [FindReplaces.Person(username: "jane", leftOut: Self.source)]
        let found = Self.found(Self.another, Self.answer(cards, people: people))
        let read = found.answer.candidates
        #expect(read.map(\.username) == cards.map(\.username) && read.map(\.files) == cards.map(\.files))
        #expect(read.map { (each: Candidate) -> String? in found.leftOutWords(each) }
                == ["The copy you have came from here", nil, "Their copy was refused", "Their copy was refused", nil])
        #expect(Sources.best(read) == Sources.key(cards[1]))
        for sort in CandidateSort.allCases {
            let shown = Sources.sorted(read, sort)
            #expect(shown.prefix(2).allSatisfy { $0.leftOut == nil } && shown.dropFirst(2).allSatisfy { $0.leftOut != nil })
            for card in shown {
                let question = found.question(card, shown: shown)
                #expect((question == nil) == (found.leftOutWords(card) != nil), "\(card.username) \(card.directory)")
                if let question { #expect(question.runnersUp.allSatisfy { $0.leftOut == nil }) }
            }
        }
        // an ordinary search's cards are as they came
        #expect(Self.found(Self.get, Self.answer(cards, people: people)).answer.candidates == cards)
    }

    /// Marking a card changes nothing else of it: every other thing a card has is there after as before.
    @Test func aCardMarkedIsOtherwiseTheSame() throws {
        let json = #"""
        {"username": "jane", "directory": "Music\\Third", "directory_name": "Third", "score": 0.9,
         "signals": {"tracks": 1, "edition": 0.5}, "matched_tracks": 10, "expected_tracks": 11, "audio_file_count": 12,
         "detected_edition_tags": ["deluxe"], "disc_folders": ["CD1"], "formats": ["flac"], "upload_speed": 5,
         "measured_speed": 6, "measured_samples": 7, "queue_length": 8, "has_free_slot": true, "total_size": 9,
         "bitrates": [900], "bit_depths": [24], "sample_rates": [96000], "variable_bitrate": true,
         "missing_tracks": [{"position": 3, "title": "Nylon Smile"}], "missing_count": 1, "audio_expected": 13,
         "files": [{"filename": "Music\\Third\\01.flac", "size": 14}]}
        """#
        let card = try JSONDecoder().decode(Candidate.self, from: Data(json.utf8))
        let marked = card.leavingOut(Self.source)
        #expect(marked.leftOut == Self.source)
        let blank = Candidate(username: "", score: 0)
        let fields = Array(Mirror(reflecting: card).children)
        let after = Array(Mirror(reflecting: marked).children)
        let none = Array(Mirror(reflecting: blank).children)
        #expect(fields.count == 26, "a field more: put it in the JSON here, and in leavingOut")
        for (at, field) in fields.enumerated() where field.label != "leftOut" {
            let label = field.label ?? ""
            #expect(String(describing: field.value) == String(describing: after[at].value), "\(label)")
            #expect(String(describing: field.value) != String(describing: none[at].value), "the JSON has \(label)")
        }
    }

    // MARK: what it says

    /// The question says what the scan knows until the album's files are read, and what they are once they are - its songs
    /// counted then. Files that couldn't be read, and none, leave it as it was.
    @Test func theQuestionSaysTheFilesOnceTheyAreRead() throws {
        let bob = Self.copy("bob")
        let question = try #require(Self.found(Self.another, Self.answer([bob])).question(bob, shown: [bob]))
        let before = question.words(files: nil)
        #expect(before.title == "Replace this copy of Third?")
        #expect(before.lines.first == "Third by Portishead: 11 songs, FLAC \u{00B7} 412 MB, in Portishead/Third (2008).")
        #expect(before.lines[1] == "With FLAC 24/96 from bob, if it passes deadwax's check for fake FLACs.")
        #expect(before.lines.last == "There is no undo." && before.action == "Get and replace")
        #expect(question.words(files: []) == before)
        #expect(before.title == "Replace this copy of Third?" && before.title.titled == before.title, "a question, so a sentence")
        let json = #"[{"filename": "01.flac", "format": "flac", "bits_per_sample": 16, "sample_rate": 44100}, {"filename": "02.flac", "format": "flac", "bits_per_sample": 16, "sample_rate": 44100}]"#
        let files = try JSONDecoder().decode([AlbumFile].self, from: Data(json.utf8))
        let after = question.words(files: files)
        #expect(after.lines.first == "Third by Portishead: 2 songs, FLAC 16/44.1, in Portishead/Third (2008).")
        #expect(after.lines.dropFirst() == before.lines.dropFirst())
    }

    /// Its row says what it is for from the tap - while it starts, refused, and where no answer came - and every other
    /// download's says nothing of the kind.
    @Test func itsRowSaysWhatItIsForFromTheTap() throws {
        func row(_ pending: PendingDownload) throws -> RequestRow {
            let board = RequestsView.make(RequestsInput(pending: [pending]), now: 0)
            return try #require((board.rows(.waiting) + board.rows(.attention)).first)
        }
        let asked = PendingDownload(key: "p", artist: "Portishead", album: "Third", username: "bob", replaces: true)
        let starting = try row(asked)
        #expect(starting.replace?.purpose == ReplaceCopy.toReplace && starting.section == .waiting)
        #expect(starting.replace?.buttons.isEmpty == true && starting.arriving)
        var refused = asked
        refused.error = "bob is offline"
        #expect(try row(refused).replace?.purpose == ReplaceCopy.toReplace)
        #expect(try row(refused).section == .attention)
        var silent = refused
        silent.unanswered = true
        #expect(try row(silent).replace?.purpose == ReplaceCopy.toReplace)
        #expect(try row(PendingDownload(key: "q", artist: "Portishead", album: "Third", username: "bob")).replace == nil)
    }

    // MARK: the button

    /// In an editor, which lists every issue, one button: under the first of the check's own still outstanding - none for
    /// an album the check found nothing about, whatever else is wrong with it.
    @Test func anEditorHasOneButtonUnderTheChecksFirstIssue() {
        #expect(AudioCheck.issues.count == 3)
        for issue in AudioCheck.issues { #expect(ReplaceCopy.raisedBy(["no_cover", issue]) == issue) }
        #expect(ReplaceCopy.raisedBy(["no_cover"] + AudioCheck.issues.reversed()) == AudioCheck.issues.last)
        #expect(ReplaceCopy.raisedBy(["no_cover", "no_release"]) == nil && ReplaceCopy.raisedBy([]) == nil)
    }

    /// On a deadwax too old to replace a copy the button is there and off, with why under it - for the people and the
    /// albums it would have been offered to, and nobody else.
    @Test func onAnOldDeadwaxTheButtonIsOffAndSaysWhy() throws {
        let issue = try #require(AudioCheck.issues.first)
        let both = Access(user: "ethan", permissions: [.request, .library], on: true, unverified: false, admin: false)
        let listener = Access(user: "ada", permissions: [.request], on: true, unverified: false, admin: false)
        func offer(_ version: String?, _ access: Access, release: String = "r", issues: [String]? = nil,
                   checks: Bool = true) -> ReplaceCopy.Offer? {
            ReplaceCopy.offer(releaseMbid: release, releaseGroupMbid: "g", outstanding: issues ?? [issue], access: access,
                              checks: checks, version: version)
        }
        for version in ["3.0.11", "3.0.12", "3.0.13", nil] as [String?] { #expect(offer(version, both) == .tooOld) }
        for version in ["3.0.14", "3.0.19", "4.0.0"] { #expect(offer(version, both) == .button) }
        for version in ["3.0.13", "3.0.14"] {
            #expect(offer(version, listener) == nil && offer(version, both, issues: []) == nil)
            #expect(offer(version, both, checks: false) == nil)
            #expect(offer(version, both, release: "") == .apply, "a release first, whatever the server")
        }
        // the sentence for anyone; under it, for whoever runs deadwax, what it needs and what this one is
        #expect(ReplaceCopy.offWhy(.tooOld, version: "3.0.13", seesDetail: false) == [ReplaceCopy.notAsked])
        #expect(ReplaceCopy.offWhy(.tooOld, version: "3.0.13", seesDetail: true)
                == [ReplaceCopy.notAsked, "Replacing a copy needs deadwax 3.0.14 or later. This server is 3.0.13."])
        for other in [ReplaceCopy.Offer.button, .apply] {
            #expect(ReplaceCopy.offWhy(other, version: "3.0.13", seesDetail: true).isEmpty)
        }
    }

    /// The version the detail names is the one the button is held to, never one typed beside it; the server's is said as it
    /// says it, and not at all where it can't be read.
    @Test func theDetailNamesTheVersionTheButtonIsHeldTo() throws {
        #expect(AnotherWords.needs("3.0.13") == "Replacing a copy needs deadwax 3.0.14 or later. This server is 3.0.13.")
        #expect(AnotherWords.needs("3.0.13-player.9")
                == "Replacing a copy needs deadwax 3.0.14 or later. This server is 3.0.13-player.9.")
        for unread in [nil, "", "x", "3.0", "3.0.13.1"] as [String?] {
            #expect(AnotherWords.needs(unread) == "Replacing a copy needs deadwax 3.0.14 or later.", "\(unread ?? "nil")")
        }
        let named = ReplaceCopy.since.map { (number: Int) -> String in String(number) }.joined(separator: ".")
        #expect(AnotherWords.needs(nil).contains(" \(named) or later."))
        #expect(ReplaceCopy.offered(version: named), "and that one is enough")
    }

    /// In a row VoiceOver reads as one element, all that stands under it is in what is read: a release to apply first, why
    /// the button is off, why its last press opened nothing.
    @Test func aRowReadAsOneSaysWhatStandsUnderIt() {
        func said(_ offer: ReplaceCopy.Offer?, _ problem: String? = nil, detail: Bool = false) -> [String] {
            ReplaceCopy.offerSpoken(offer, problem: problem, version: "3.0.12", seesDetail: detail)
        }
        #expect(said(.button).isEmpty && said(nil, ReplaceCopy.notFound).isEmpty)
        #expect(said(.button, ReplaceCopy.notFound) == [ReplaceCopy.notFound])
        #expect(said(.apply) == ["Apply a release first."])
        #expect(said(.tooOld) == [ReplaceCopy.notAsked])
        #expect(said(.tooOld, detail: true) == [ReplaceCopy.notAsked, AnotherWords.needs("3.0.12")])
    }

    // MARK: the look-up

    /// One look-up at a time: a second press for the same album is the first one still; a press for another lets the first
    /// go, its button and its answer with it.
    @Test func onlyTheNewestPressOpensAnything() throws {
        var lookup = AnotherLookup()
        let one = lookup.press("A/One")
        let first = try #require(one)
        let again = lookup.press("A/One")
        #expect(lookup.finds("A/One") && again == nil)
        let two = lookup.press("A/Two")
        let second = try #require(two)
        #expect(!lookup.finds("A/One") && lookup.finds("A/Two"))
        let firsts = lookup.ended(first, problem: "x")
        #expect(!firsts && lookup.finds("A/Two") && lookup.problem == nil, "the first's is nobody's")
        let seconds = lookup.ended(second, problem: ReplaceCopy.notFound)
        #expect(seconds)
        #expect(lookup.finding == nil && lookup.problem(at: "A/Two") == ReplaceCopy.notFound)
        #expect(lookup.problem(at: "A/One") == nil, "said beside its own button alone")
        let twice = lookup.ended(second)
        #expect(!twice, "and ended once")
        // another press clears it; one that opens says nothing
        let anew = lookup.press("A/Two")
        let third = try #require(anew)
        #expect(lookup.problem == nil)
        let thirds = lookup.ended(third)
        #expect(thirds && lookup.problem == nil && lookup.finding == nil)
        // the page gone: the look-up out is let go, and one that lands after opens nothing
        let last = lookup.press("A/One")
        let fourth = try #require(last)
        lookup.stop()
        let fourths = lookup.ended(fourth)
        #expect(lookup.finding == nil && !lookup.isNewest(fourth) && !fourths)
        // two spellings of one accent are two albums' buttons
        let bjork = "Bj\u{00F6}rk"
        _ = lookup.press(bjork)
        #expect(!lookup.finds(bjork.decomposedStringWithCanonicalMapping))
    }
}
