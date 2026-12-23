import Foundation
import Testing
@testable import DeadwaxCore

/// Fixtures/requests/replace-vectors.json: what the web's TypeScript (lib/replaceCopy.ts, and lib/requestsView.ts and
/// lib/downloadOverlay.ts over downloads that replace a copy) answers for Find another copy - written by
/// ios/scripts/export-replace-vectors.cjs, never by hand, and checked current by ui/test/iosreplace.sim.cjs. The jobs in
/// it are decoded by the real model, as /download/jobs sends them, deadwax's own sentences in them.
enum ReplaceVectors {
    struct Vectors: Decodable {
        let words: Words
        let labels: [Label]
        let heads: [Head]
        let leftOut: [Left]
        let offers: [Offer]
        let qualities: [Quality]
        let confirms: [ConfirmCase]
        let states: [StateCase]
        let buttons: [ButtonsCase]
        let counts: [Counts]
        let refusals: [Refusal]
        let answered: [AnsweredCase]
        let questions: [QuestionCase]
        let notices: [NoticeCase]
        let rows: [Board]
        let boards: [Board]
        let changes: [RequestsVectors.ChangesRun]
        let anothers: Anothers
        let folders: [Folder]
    }

    struct Words: Decodable {
        let findAnother, finding, applyFirst, notFound, listBroken, askFailed, sourcesTitle, flacOnly: String
        let confirmAction, confirmCancel, toReplace, askingNext, checking, replacing, checkingBrief: String
        let replacingBrief, replaceOff, notAsked, noFolderWhy, otherSearchWhy, replaceAnywayQuestion, notNow: String
        let questionLabel: String
        let issues: [String]
    }

    /// anotherGet over real pressings: the search for another copy of the album, or none.
    struct Anothers: Decodable {
        struct List: Decodable { let name: String; let answer: ReleaseGroupAnswer }
        struct Case: Decodable {
            let about, list: String
            let album: ScanAlbum
            let request: Request?
        }
        struct Request: Decodable {
            struct Replaces: Decodable {
                let path, album, artist: String
                let songs: Int
                let formats: [String]
                let totalSize: Double
                enum CodingKeys: String, CodingKey { case path, album, artist, songs, formats; case totalSize = "total_size" }
            }
            let release: JSONValue
            let subtitle: String
            let replaces: Replaces
        }
        let lists: [List]
        let cases: [Case]
    }
    /// The folder a question named, and the one its search was for.
    struct Folder: Decodable { let named, searched: String; let same: Bool }
    struct Label: Decodable { let name, said: String }
    struct Head: Decodable { let replaces: FindReplaces?; let lines: [String] }
    struct Left: Decodable { let leftOut: LeftOutPerson?; let said: String? }
    struct Offer: Decodable {
        let permissions, outstanding: [String]
        let release, group: String?
        let checks: Bool
        let offer: String?
    }
    struct Quality: Decodable {
        struct Album: Decodable {
            let formats: [String]?
            let totalSize: Double?
            enum CodingKeys: String, CodingKey { case formats; case totalSize = "total_size" }
        }
        let files: [AlbumFile]?
        let album: Album
        let said: String
    }
    struct ConfirmCase: Decodable {
        struct Input: Decodable { let album, artist: String; let songs: Int; let path, has, gets, from: String }
        struct Said: Decodable { let title: String; let lines: [String]; let action, cancel: String }
        let input: Input
        let said: Said
    }
    struct StateCase: Decodable {
        let state: ReplaceState
        let section: String?
        let tone: String
        let stays: Bool
        let fallback: String?
    }
    struct Button: Decodable, Equatable {
        let answer, label, busy, kind: String
        let asks: Bool

        init(_ button: ReplaceCopy.Button) {
            answer = button.answer.rawValue
            label = button.label
            busy = button.busy
            kind = button.kind.rawValue
            asks = button.asks
        }
    }
    /// The answers as the server would send them, one this app doesn't know among them: read by the real model.
    struct ButtonsCase: Decodable {
        let replaces: JobReplaces
        let state: String
        let buttons: [Button]

        enum CodingKeys: String, CodingKey { case state, buttons }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            replaces = try JobReplaces(from: decoder)
            state = try container.decode(String.self, forKey: .state)
            buttons = try container.decode([Button].self, forKey: .buttons)
        }
    }
    struct Counts: Decodable { let evidence: AudioCheckAlbum?; let said: String? }
    struct Refusal: Decodable { let username: String; let notice: DownloadNotice?; let refused: Bool }
    struct AnsweredCase: Decodable {
        let pressed: RequestsVectors.Input.Pressed
        let replaces: JobReplaces?
        let taken: Bool
    }
    /// What a row shows of its copy (`seenCopy`), and whether a question asked over one still stands on it.
    struct QuestionCase: Decodable {
        struct Seen: Decodable {
            let state: ReplaceState
            let peer: String
            var seen: ReplaceSeen { ReplaceSeen(state: state, peer: peer) }
        }
        struct Asked: Decodable { let answer: ReplaceAnswer; let seen: Seen }
        let about: String
        let username: String?
        let replaces: JobReplaces?
        let asked: Asked?
        let seen: Seen?
        let stands: Bool
    }
    struct NoticeCase: Decodable {
        let status: String
        let error: String?
        let notice: DownloadNotice?
        let text, reason: String?
        let isError: Bool
    }

    /// A row as the web draws it: every field RequestsVectors.Row has, its notice, and the replace's own part.
    struct Row: Decodable, Equatable, CustomStringConvertible {
        struct Replace: Decodable, Equatable {
            let state, peer: String
            let words, detail, counts, note: String?
            let buttons: [Button]
            let same: Bool
            let answering: String?
        }
        let base: RequestsVectors.Row
        let notice: String?
        let replace: Replace?
        let replacePrimary: Bool

        var description: String { "\(base) \(replace?.state ?? "-") \(notice ?? "-") \(base.reason ?? "-")" }

        enum CodingKeys: String, CodingKey { case section, notice, replace, replacePrimary }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            base = try RequestsVectors.Row(from: decoder)
            //? a done row's notice is one the web never draws (DoneRow), and the apps have none
            notice = base.section == "done" ? nil : try container.decodeIfPresent(String.self, forKey: .notice)
            replace = try container.decodeIfPresent(Replace.self, forKey: .replace)
            replacePrimary = try container.decode(Bool.self, forKey: .replacePrimary)
        }

        /// The app's row as the web would have drawn it: a notice that is the reason is the web's reason alone.
        init(_ row: RequestRow) {
            base = RequestsVectors.Row(row)
            notice = row.noticeIsReason ? nil : row.notice
            replace = row.replace.map { (replace: ReplaceRow) -> Replace in
                Replace(state: replace.state.rawValue, peer: replace.peer, words: replace.words, detail: replace.detail,
                        counts: replace.counts, note: replace.note,
                        buttons: replace.buttons.map { (button: ReplaceCopy.Button) -> Button in Button(button) },
                        same: replace.same, answering: replace.answering?.rawValue)
            }
            replacePrimary = row.replacePrimary
        }
    }

    struct Board: Decodable {
        struct Drawn: Decodable {
            struct Sections: Decodable { let downloading, waiting, attention, done: [Row] }
            let sections: Sections
            let arriving: [String]
            let clearable, empty: Bool

            func rows(_ section: RequestSection) -> [Row] {
                switch section {
                case .downloading: return sections.downloading
                case .waiting: return sections.waiting
                case .attention: return sections.attention
                case .done: return sections.done
                }
            }
        }
        let about: String?
        let input: RequestsVectors.Input
        let now: Int64
        let board: Drawn
        let activeCount: Int
        let finishedIds: [Int]
    }

    static func load() throws -> Vectors {
        try JSONDecoder().decode(Vectors.self, from: Fixtures.data("requests/replace-vectors.json"))
    }
}

@Suite struct ReplaceVectorTests {
    @Test func theFixtureIsRead() throws {
        let vectors = try ReplaceVectors.load()
        #expect(vectors.rows.count == 40)
        #expect(vectors.boards.count == 80 && vectors.changes.count == 25)
        #expect(vectors.states.count == 13 && vectors.offers.count == 360)
        #expect(!vectors.notices.isEmpty && !vectors.answered.isEmpty && !vectors.qualities.isEmpty)
        // the endings deadwax 3.0.17 gives a refused copy's words are among them
        let said = vectors.rows.compactMap { (board: ReplaceVectors.Board) -> String? in board.input.jobs.first?.replaces?.words }
        for ending in ["and there is no other source.", "and no other source would send it.", "it wasn't tried again."] {
            #expect(said.contains { (words: String) -> Bool in words.hasSuffix(ending) }, "\(ending)")
        }
    }

    @Test func theWordsAreTheWebs() throws {
        let words = try ReplaceVectors.load().words
        #expect(ReplaceCopy.findAnother == words.findAnother)
        #expect(ReplaceCopy.finding == words.finding)
        #expect(ReplaceCopy.applyFirst == words.applyFirst)
        #expect(ReplaceCopy.notFound == words.notFound)
        #expect(ReplaceCopy.listBroken == words.listBroken)
        #expect(ReplaceCopy.askFailed == words.askFailed)
        #expect(ReplaceCopy.sourcesTitle == words.sourcesTitle)
        #expect(ReplaceCopy.flacOnly == words.flacOnly)
        #expect(ReplaceCopy.confirmAction == words.confirmAction)
        #expect(ReplaceCopy.confirmCancel == words.confirmCancel)
        #expect(ReplaceCopy.toReplace == words.toReplace)
        #expect(ReplaceCopy.askingNext == words.askingNext)
        #expect(ReplaceCopy.checking == words.checking)
        #expect(ReplaceCopy.replacing == words.replacing)
        #expect(ReplaceCopy.checkingBrief == words.checkingBrief)
        #expect(ReplaceCopy.replacingBrief == words.replacingBrief)
        #expect(ReplaceCopy.replaceOff == words.replaceOff)
        #expect(ReplaceCopy.notAsked == words.notAsked)
        #expect(ReplaceCopy.noFolderWhy == words.noFolderWhy)
        #expect(ReplaceCopy.otherSearchWhy == words.otherSearchWhy)
        #expect(ReplaceCopy.replaceAnywayQuestion == words.replaceAnywayQuestion)
        #expect(ReplaceCopy.notNow == words.notNow)
        #expect(ReplaceCopy.questionLabel("Dummy") == words.questionLabel)
        #expect(AudioCheck.issues == words.issues)
    }

    @Test func theAsksRulesAreTheWebs() throws {
        let vectors = try ReplaceVectors.load()
        for each in vectors.labels { #expect(ReplaceCopy.findAnotherLabel(each.name) == each.said, "\(each.name)") }
        for each in vectors.heads { #expect(ReplaceCopy.sourcesHead(each.replaces) == each.lines, "\(each.lines)") }
        for each in vectors.leftOut { #expect(ReplaceCopy.leftOutWords(each.leftOut) == each.said, "\(each.said ?? "null")") }
        for each in vectors.offers {
            let permissions = Set(Access.Permission.allCases.filter { (permission: Access.Permission) -> Bool in
                each.permissions.contains(permission.rawValue)
            })
            let access = Access(user: "ethan", permissions: permissions, on: true, unverified: false, admin: false)
            let offer: ReplaceCopy.Offer? = ReplaceCopy.offer(releaseMbid: each.release, releaseGroupMbid: each.group,
                                                              outstanding: each.outstanding, access: access,
                                                              checks: each.checks, version: "3.0.14")
            #expect(offer?.rawValue == each.offer, "\(each)")
        }
        for each in vectors.qualities {
            let said: String = ReplaceCopy.oldQuality(files: each.files, formats: each.album.formats,
                                                      totalSize: each.album.totalSize)
            #expect(said == each.said, "\(each.files?.count ?? -1)")
        }
        for each in vectors.confirms {
            let input = each.input
            let said: ReplaceCopy.Confirm = ReplaceCopy.confirmWords(album: input.album, artist: input.artist,
                                                                     songs: input.songs, path: input.path, has: input.has,
                                                                     gets: input.gets, from: input.from)
            #expect(said.title == each.said.title)
            #expect(said.lines == each.said.lines)
            #expect(said.action == each.said.action && said.cancel == each.said.cancel)
        }
    }

    /// `anotherGet`: the album's OWN pressing, wherever it is in the list, built as a Get's is - and nothing for a list
    /// MusicBrainz broke off, an album not among its pressings, or one with no release group.
    @Test func theAlbumsOwnPressingIsTheWebs() throws {
        let vectors = try ReplaceVectors.load().anothers
        var opened = 0
        for each in vectors.cases {
            let list = try #require(vectors.lists.first { (one: ReplaceVectors.Anothers.List) -> Bool in one.name == each.list })
            let found: AnotherCopy.Found = AnotherCopy.found(each.album, list.answer)
            guard let request = each.request else {
                let broken: Bool = !(list.answer.problem ?? "").isEmpty
                #expect(found == (broken ? AnotherCopy.Found.broken : AnotherCopy.Found.missing), "\(each.about)")
                #expect(found.problem == (broken ? ReplaceCopy.listBroken : ReplaceCopy.notFound), "\(each.about)")
                continue
            }
            guard case .search(let find, let subtitle) = found else {
                Issue.record("\(each.about): nothing opened")
                continue
            }
            opened += 1
            #expect(found.problem == nil)
            #expect(try GetVectors.json(find.release) == request.release, "\(each.about)")
            #expect(find.release.releaseMbid == each.album.releaseMbid, "\(each.about): its own, never the first")
            #expect(subtitle == request.subtitle, "\(each.about)")
            let target = try #require(find.target)
            #expect(WebText.same(target.path, request.replaces.path) && target.album == request.replaces.album, "\(each.about)")
            #expect(target.artist == request.replaces.artist && target.songs == request.replaces.songs, "\(each.about)")
            #expect(target.formats == request.replaces.formats && target.totalSize == request.replaces.totalSize)
        }
        #expect(opened == 6 && vectors.cases.count == 12)
        // never the first of the list by luck: the album's pressing is the third there
        let third = try #require(vectors.lists.first).answer.releases
        #expect(vectors.cases[0].album.releaseMbid == third[2].id && third.count == 5)
    }

    @Test func theFoldersComparedAreTheWebs() throws {
        for each in try ReplaceVectors.load().folders {
            #expect(WebText.same(each.named, each.searched) == each.same, "\(each.named) / \(each.searched)")
        }
    }

    @Test func aReplacesOwnRulesAreTheWebs() throws {
        let vectors = try ReplaceVectors.load()
        #expect(vectors.states.prefix(12).map { $0.state } == ReplaceState.all)
        for each in vectors.states {
            let job = DownloadJob(id: 1, status: "complete", replaces: JobReplaces(state: each.state))
            #expect(ReplaceCopy.section(each.state)?.rawValue == each.section, "\(each.state)")
            #expect(ReplaceCopy.tone(each.state).rawValue == each.tone, "\(each.state)")
            #expect(ReplaceCopy.staysListed(job) == each.stays, "\(each.state)")
            #expect(ReplaceCopy.doneFallback(each.state) == each.fallback, "\(each.state)")
        }
        for each in vectors.buttons {
            let mine = ReplaceCopy.buttons(each.replaces).map { (button: ReplaceCopy.Button) -> ReplaceVectors.Button in
                ReplaceVectors.Button(button)
            }
            #expect(mine == each.buttons, "\(each.state) \(each.replaces.answers)")
        }
        for each in vectors.counts { #expect(ReplaceCopy.countsLine(each.evidence) == each.said, "\(each.said ?? "null")") }
        for each in vectors.refusals {
            let job = DownloadJob(id: 1, status: "failed", username: each.username, notice: each.notice)
            #expect(ReplaceCopy.checkRefused(job) == each.refused, "\(each.username)")
        }
        for each in vectors.answered {
            #expect(each.pressed.pressed.taken(by: each.replaces) == each.taken, "\(each.pressed) \(each.replaces?.state.rawValue ?? "null")")
        }
    }

    /// `seenCopy` and `questionStands`, over the same download as it may be by the time the question is answered.
    @Test func whatAPressIsAboutAndWhichQuestionStandsAreTheWebs() throws {
        let questions = try ReplaceVectors.load().questions
        #expect(questions.contains { (each: ReplaceVectors.QuestionCase) -> Bool in each.stands })
        for each in questions {
            let row: ReplaceRow? = ReplaceCopy.row(DownloadJob(id: 1, status: "complete", username: each.username,
                                                              replaces: each.replaces))
            #expect(row?.seen == each.seen?.seen, "\(each.about)")
            let stands: Bool = each.asked.map { (asked: ReplaceVectors.QuestionCase.Asked) -> Bool in
                ReplaceQuestion(key: "job-1", answer: asked.answer, seen: asked.seen.seen).stands(on: row)
            } ?? false
            #expect(stands == each.stands, "\(each.about): \(each.asked?.seen.peer ?? "nothing asked")")
        }
    }

    @Test func aRefusedCopysNoticeIsTheWebs() throws {
        for (number, each) in try ReplaceVectors.load().notices.enumerated() {
            guard let notice = each.notice else { continue }
            let text = JSText.trim(notice.text)
            let hidden: Bool = RequestWords.noticeHidden(notice, text: text)
            #expect((hidden ? nil : text) == each.text, "notice \(number)")
            #expect(RequestWords.noticeIsError(notice, text: text, shown: !hidden, error: each.error) == each.isError,
                    "notice \(number)")
            let job = DownloadJob(id: 1, status: each.status, error: each.error, notice: notice)
            guard each.status == "failed" else { continue }
            #expect(RequestWords.notice(job, section: .attention)?.reason == each.reason, "notice \(number)")
        }
    }

    /// Each download that replaces a copy, in deadwax's own words, and seeded boards of them among ordinary ones: every
    /// field of every row.
    @Test func everyRowOfAReplaceIsDrawnAsTheWebDrawsIt() throws {
        let vectors = try ReplaceVectors.load()
        var replaces = 0
        for (number, board) in (vectors.rows + vectors.boards).enumerated() {
            let about = board.about ?? "board \(number)"
            let view: RequestsView = RequestsView.make(board.input.input, now: board.now)
            for section in RequestSection.allCases {
                let mine: [ReplaceVectors.Row] = view.rows(section).map { (row: RequestRow) -> ReplaceVectors.Row in
                    ReplaceVectors.Row(row)
                }
                let theirs: [ReplaceVectors.Row] = board.board.rows(section)
                #expect(mine.map { $0.base.key } == theirs.map { $0.base.key }, "\(about): \(section)")
                for (one, other) in zip(mine, theirs) {
                    #expect(one == other, "\(about): \(one) / \(other)")
                    if one.replace != nil { replaces += 1 }
                }
            }
            #expect(view.arriving.map { $0.key } == board.board.arriving, "\(about)")
            #expect(view.clearable == board.board.clearable && view.empty == board.board.empty, "\(about)")
            let overlays = RequestOverlays(cancelling: Set(board.input.cancelling), pending: board.input.pending,
                                           retrying: Set(board.input.retrying))
            #expect(overlays.activeCount(board.input.jobs) == board.activeCount, "\(about)")
            #expect(RequestOverlays.finishedIds(board.input.jobs) == board.finishedIds, "\(about)")
        }
        #expect(replaces > 200)
    }

    @Test func whatAScreenReaderHearsOfAReplaceIsTheWebs() throws {
        let vectors = try ReplaceVectors.load()
        var said = 0
        for (number, run) in vectors.changes.enumerated() {
            var before: RequestsView?
            for (step, input) in run.inputs.enumerated() {
                let now: RequestsView = RequestsView.make(input.input, now: run.now)
                let heard: RequestChanges.Said = RequestChanges.changes(before: before, now: now)
                let want = run.steps[step]
                #expect(heard.said == want.said, "run \(number) step \(step)")
                #expect(heard.moved == want.moved, "run \(number) step \(step)")
                #expect(heard.gone.map { $0.key } == want.gone.map { $0.key }, "run \(number) step \(step)")
                #expect(heard.gone.map { $0.focus } == want.gone.map { $0.focus }, "run \(number) step \(step)")
                if !want.said.isEmpty { said += 1 }
                before = now
            }
        }
        #expect(said > 30)
    }
}
