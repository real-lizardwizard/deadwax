import Foundation
import Testing
@testable import DeadwaxCore

/// (U2c - notes/ios.md "Requests say what happened (U2c)") What a Requests row says of its source and of what happened,
/// on both apps: the facts line (quality and size), the earlier line, the time left, the notice - drawn once when it is
/// the error too - the next source's lead and summary where Another source is offered, the Mac's row note and its
/// selected download's line, and quality and size in what the Mac's help and VoiceOver say.
///
/// Fixtures/requests/said.json is the server's own `/download/jobs` over rows its poller wrote
/// (ios/scripts/requests_said_answers.py; tests/test_ios_requests_said.py holds it to what that makes now).
@Suite struct RequestsSaidTests {
    /// 244 KB/s, the drawings' speed.
    static let speed: Double = 249_856

    struct Case: Decodable {
        let name: String
        let row: DownloadJob
    }

    struct Said: Decodable {
        let cases: [Case]
    }

    static func said() throws -> [String: DownloadJob] {
        let cases = try JSONDecoder().decode(Said.self, from: Fixtures.data("requests/said.json")).cases
        return Dictionary(uniqueKeysWithValues: cases.map { ($0.name, $0.row) })
    }

    static func job(_ name: String) throws -> DownloadJob {
        try #require(try said()[name], "no case \(name)")
    }

    /// The row the board makes of `job`, measured at `speed` where it is given.
    static func row(_ job: DownloadJob, speed: Double? = RequestsSaidTests.speed, cancelling: Bool = false) throws -> RequestRow {
        let input = RequestsInput(jobs: [job], speeds: speed.map { [job.id: $0] } ?? [:],
                                  cancelling: cancelling ? [job.id] : [])
        let board = RequestsView.make(input, now: 0)
        return try #require(RequestSection.allCases.lazy.compactMap { board.rows($0).first }.first)
    }

    static func count(_ words: String, in said: String) -> Int {
        said.components(separatedBy: words).count - 1
    }

    // MARK: what the server sends

    @Test func everyFieldIsDecodedAsTheServerSendsIt() throws {
        let said = try Self.said()
        #expect(Set(said.keys) == ["moved on, downloading", "no other source", "a stop, and a weaker next source",
                                   "the next ones asked wouldn't send it", "moved by hand after a damaged copy, waiting",
                                   "an older server's row"])
        let moved = try Self.job("moved on, downloading")
        #expect(moved.quality == DownloadQuality(words: "FLAC 16/44.1"))
        #expect(moved.totalSize == 333_447_169 && moved.bytesTransferred == 102_940_137)
        #expect(moved.earlierSources == [
            EarlierSource(username: "blueberry_jam", directory: "share\\Dummy"),
            EarlierSource(username: "glassbeads", directory: "share\\Dummy (1994) [FLAC]",
                          damaged: "extra data after the end of 3 of 11 songs"),
        ])
        let notice = try #require(moved.notice)
        #expect(notice.kind == "damaged" && notice.from == "glassbeads" && notice.to == "sofaking")
        #expect(notice.reason == "extra data after the end of 3 of 11 songs" && notice.verdict == "as_good")
        #expect(notice.lead == "Next: sofaking \u{00B7} FLAC 16/44.1 \u{00B7} 100%")
        #expect(notice.text == "The copy from glassbeads was damaged (extra data after the end of 3 of 11 songs). Now "
            + "coming from sofaking, as good a match: same quality, songs and edition.")
        #expect(moved.nextSource == nil)
        let weaker = try Self.job("a stop, and a weaker next source")
        let next = try #require(weaker.nextSource)
        #expect(next.username == "sofaking" && next.replaces == "glassbeads" && next.verdict == "weaker")
        #expect(next.lead == "Next: sofaking \u{00B7} MP3 320 \u{00B7} 91%")
        #expect(next.summary == "A weaker match: MP3 320, was FLAC 16/44.1 \u{00B7} match 91%, was 100% (format 45, was 100)"
            + " \u{00B7} 5th in their queue, the first had a free slot.")
        #expect(weaker.notice == nil && weaker.earlierSources == [])
        let asking = try Self.job("the next ones asked wouldn't send it")
        #expect(asking.notice?.moving == true && asking.notice?.text != asking.error && asking.nextSource != nil)
    }

    @Test func anOlderServersRowIsReadAndDrawnAsBefore() throws {
        let old = try Self.job("an older server's row")
        #expect(old.quality == nil && old.totalSize == nil && old.earlierSources == nil && old.notice == nil
            && old.nextSource == nil)
        let row = try Self.row(old)
        #expect(row.quality == nil && row.size == nil && row.facts == nil && row.earlier == nil && row.notice == nil
            && row.next == nil && row.timeLeft == nil && row.progressLeft == nil)
        #expect(row.dataLine == row.data && row.data == "3 of 11 files \u{00B7} 244 KB/s")
        #expect(RequestNote.of(row, gets: true) == nil)
        // the same job sent by today's server draws the same row but for what U2c adds
        var today = try Self.row(try Self.job("moved on, downloading"))
        today.quality = nil
        today.size = nil
        today.earlier = nil
        today.timeLeft = nil
        today.progressLeft = nil
        today.notice = nil
        #expect(today == row)
    }

    @Test func aFieldOfAnOddShapeIsNoneAndTheRowIsStillRead() throws {
        let json = #"""
        {"jobs":[{"id":3,"status":"failed","quality":"FLAC","total_size":"big","earlier_sources":[{"username":7},
        {"username":"glassbeads","damaged":3}],"notice":{"text":["x"]},"next_source":{"lead":5,"summary":"Same."}}],
        "tracking_enabled":true}
        """#
        let job = try #require(try JSONDecoder().decode(JobsAnswer.self, from: Data(json.utf8)).jobs.first)
        #expect(job.quality == nil && job.totalSize == nil)
        #expect(job.earlierSources == [EarlierSource(username: ""), EarlierSource(username: "glassbeads")])
        #expect(job.notice == DownloadNotice(text: "", kind: nil))
        #expect(job.nextSource == NextSource(lead: "", summary: "Same."))
    }

    // MARK: the facts line

    @Test func theFactsLineIsQualityThenSizeEitherAloneNoneWithNeither() throws {
        let row = try Self.row(try Self.job("moved on, downloading"))
        #expect(row.quality == "FLAC 16/44.1" && row.size == "318 MB")
        #expect(row.facts == "FLAC 16/44.1 \u{00B7} 318 MB")
        func facts(_ quality: String?, _ size: Double?) throws -> String? {
            try Self.row(DownloadJob(id: 1, status: "queued", artist: "A", album: "B", username: "c",
                                     quality: quality.map { DownloadQuality(words: $0) }, totalSize: size)).facts
        }
        #expect(try facts("MP3 320", nil) == "MP3 320")
        #expect(try facts(nil, 1_288_490_189) == "1.2 GB")
        #expect(try facts("", 0) == nil)
        #expect(try facts("  ", -5) == nil)
        #expect(try facts(nil, .nan) == nil)
        // a done row is as it was
        let done = try Self.row(DownloadJob(id: 2, status: "organized", artist: "A", album: "B", username: "c",
                                            outcome: "filed", quality: DownloadQuality(words: "FLAC 16/44.1"),
                                            totalSize: 333_447_169))
        #expect(done.section == .done && done.facts == nil && done.earlier == nil && done.notice == nil)
    }

    // MARK: the earlier line

    @Test func theEarlierLineNamesEachSourceOldestFirst() {
        let line = RequestWords.earlier([EarlierSource(username: "glassbeads"), EarlierSource(username: "blueberry_jam")],
                                        noticeFrom: nil)
        #expect(line == "Earlier: glassbeads, blueberry_jam")
        #expect(RequestWords.earlier([], noticeFrom: nil) == nil)
        #expect(RequestWords.earlier([EarlierSource(username: " "), EarlierSource(username: "")], noticeFrom: nil) == nil)
    }

    @Test func aDamagedSourceCarriesWhyButForTheOneTheNoticeIsFrom() {
        let sources = [EarlierSource(username: "glassbeads", damaged: "extra data after the end of 3 of 11 songs"),
                       EarlierSource(username: "blueberry_jam", damaged: "1 of 11 songs is cut short")]
        #expect(RequestWords.earlier(sources, noticeFrom: nil)
            == "Earlier: glassbeads (damaged: extra data after the end of 3 of 11 songs), blueberry_jam (damaged: 1 of 11 "
            + "songs is cut short)")
        // the notice on the same row is from blueberry_jam, and says why already
        #expect(RequestWords.earlier(sources, noticeFrom: "blueberry_jam")
            == "Earlier: glassbeads (damaged: extra data after the end of 3 of 11 songs), blueberry_jam")
    }

    @Test func theLineIsLeftOutWhenItsOnlyNameIsTheNoticesFrom() {
        let only = [EarlierSource(username: "glassbeads", damaged: "extra data after the end of 3 of 11 songs")]
        #expect(RequestWords.earlier(only, noticeFrom: "glassbeads") == nil)
        #expect(RequestWords.earlier(only + only, noticeFrom: "glassbeads") == nil)
        #expect(RequestWords.earlier(only, noticeFrom: "sofaking")
            == "Earlier: glassbeads (damaged: extra data after the end of 3 of 11 songs)")
    }

    @Test func theRowsEarlierLineFollowsTheNoticeDrawnOnIt() throws {
        // the notice is from glassbeads: its name alone; blueberry_jam, moved from by hand, plainly
        let moved = try Self.row(try Self.job("moved on, downloading"))
        #expect(moved.earlier == "Earlier: blueberry_jam, glassbeads")
        // the notice cleared by a move by hand: the damaged source says why
        let waiting = try Self.row(try Self.job("moved by hand after a damaged copy, waiting"))
        #expect(waiting.section == .waiting && waiting.notice == nil)
        #expect(waiting.earlier == "Earlier: glassbeads (damaged: extra data after the end of 3 of 11 songs), sofaking")
        // "2nd try" stays where it is: in the who line
        #expect(moved.line == "Portishead \u{00B7} from sofaking \u{00B7} 3rd try")
        // a notice not drawn (none a listener may read) names nobody: the line says why
        let quiet = try Self.row(DownloadJob(id: 4, status: "queued", artist: "A", album: "B", username: "sofaking",
                                             earlierSources: [EarlierSource(username: "glassbeads", damaged: "1 of 3 songs is cut short")],
                                             notice: DownloadNotice(text: "slskd couldn't be reached", from: "glassbeads")))
        #expect(quiet.notice == nil && quiet.earlier == "Earlier: glassbeads (damaged: 1 of 3 songs is cut short)")
    }

    // MARK: the time left

    @Test func theTimeLeftSaysItsThreeWordings() {
        #expect(RequestWords.timeLeft(size: 1_000, bytes: 0, speed: 100) == "under a minute left")
        #expect(RequestWords.timeLeft(size: 59_999, bytes: 0, speed: 1_000) == "under a minute left")
        // minutes rounded up, with no "about"
        #expect(RequestWords.timeLeft(size: 60_000, bytes: 0, speed: 1_000) == "1 min left")
        #expect(RequestWords.timeLeft(size: 301_000, bytes: 0, speed: 1_000) == "6 min left")
        #expect(RequestWords.timeLeft(size: 360_000, bytes: 0, speed: 1_000) == "6 min left")
        #expect(RequestWords.timeLeft(size: 3_540_001, bytes: 0, speed: 1_000) == "1 hr left")
        #expect(RequestWords.timeLeft(size: 4_790_000, bytes: 0, speed: 1_000) == "1 hr 20 min left")
        #expect(RequestWords.timeLeft(size: 4_810_000, bytes: 10_000, speed: 1_000) == "1 hr 20 min left")
        #expect(RequestWords.timeLeft(size: 7_200_000, bytes: 0, speed: 1_000) == "2 hr left")
        // more come than its size: nothing left to wait for
        #expect(RequestWords.timeLeft(size: 1_000, bytes: 5_000, speed: 100) == "under a minute left")
    }

    @Test func theTimeLeftSaysNothingWithoutASizeBytesOrASpeed() {
        #expect(RequestWords.timeLeft(size: nil, bytes: 0, speed: 1_000) == nil)
        #expect(RequestWords.timeLeft(size: 0, bytes: 0, speed: 1_000) == nil)
        #expect(RequestWords.timeLeft(size: 1_000, bytes: nil, speed: 1_000) == nil)
        #expect(RequestWords.timeLeft(size: 1_000, bytes: 0, speed: nil) == nil)
        #expect(RequestWords.timeLeft(size: 1_000, bytes: 0, speed: 0) == nil)
        #expect(RequestWords.timeLeft(size: .infinity, bytes: 0, speed: 1_000) == nil)
        #expect(RequestWords.timeLeft(size: 1_000, bytes: 0, speed: .nan) == nil)
        #expect(RequestWords.timeLeft(size: 1e300, bytes: 0, speed: 1e-300) == nil)
    }

    @Test func aDownloadsRowSaysItsTimeLeftLastAtTheSpeedMeasuredHere() throws {
        let row = try Self.row(try Self.job("moved on, downloading"))
        // (333,447,169 - 102,940,137) bytes at 249,856 a second: 922.6 seconds, 16 minutes rounded up
        #expect(row.timeLeft == "16 min left")
        #expect(row.dataLine == "3 of 11 files \u{00B7} 244 KB/s \u{00B7} 16 min left")
        // the web's data line as it was: the vectors' own
        #expect(row.data == "3 of 11 files \u{00B7} 244 KB/s")
        // the Mac's Progress words, the files short; their whole the cell's help
        #expect(row.progressLeft == "3 of 11 \u{00B7} 16 min left")
        #expect(RequestColumns.progressText(row) == "3 of 11 \u{00B7} 16 min left")
        #expect(RequestColumns.progressHelp(row) == "3 of 11 files \u{00B7} 16 min left")
    }

    @Test func noTimeLeftWithNoSpeedNoSizeWhileFiledCancelledOrWaiting() throws {
        let moved = try Self.job("moved on, downloading")
        let still = try Self.row(moved, speed: nil)
        #expect(still.timeLeft == nil && still.progressLeft == nil && still.dataLine == "3 of 11 files")
        #expect(RequestColumns.progressText(still) == "3 of 11 files")
        #expect(try Self.row(moved, speed: 0).timeLeft == nil)
        #expect(try Self.row(try Self.job("an older server's row")).timeLeft == nil)
        let cancelling = try Self.row(moved, cancelling: true)
        #expect(cancelling.timeLeft == nil && cancelling.dataLine == "cancelling\u{2026}")
        let organizing = try Self.row(DownloadJob(id: 5, status: "organizing", artist: "A", album: "B", username: "c",
                                                  bytesTransferred: 100, filesDone: 11, filesTotal: 11,
                                                  totalSize: 1_000_000))
        #expect(organizing.section == .downloading && organizing.timeLeft == nil)
        let waiting = try Self.row(try Self.job("moved by hand after a damaged copy, waiting"))
        #expect(waiting.timeLeft == nil && waiting.dataLine == nil)
    }

    // MARK: the notice

    @Test func theNoticeIsTheServersSentenceAsSent() throws {
        let job = try Self.job("moved on, downloading")
        let row = try Self.row(job)
        #expect(row.notice == job.notice?.text && !row.noticeIsReason)
        // never titled: a statement, as sent
        #expect(row.notice != row.notice?.titled)
        let spoken = RequestSpoken.card(row, runs: false, gets: true)
        #expect(spoken.hasSuffix(job.notice?.text ?? "-"))
        let waiting = try Self.row(DownloadJob(id: 6, status: "queued", artist: "A", album: "B", username: "sofaking",
                                               notice: DownloadNotice(text: " Now coming from sofaking. ")))
        #expect(waiting.section == .waiting && waiting.notice == "Now coming from sofaking.")
    }

    @Test func aNoticeThatIsAlsoTheErrorIsDrawnOnce() throws {
        let job = try Self.job("no other source")
        let row = try Self.row(job)
        let text = try #require(job.notice?.text)
        #expect(job.error == text)
        #expect(row.notice == text && row.noticeIsReason && row.reason == text)
        #expect(Self.count(text, in: RequestSpoken.card(row, runs: false, gets: true)) == 1)
        #expect(Self.count(text, in: RequestSpoken.row(row, runs: false, gets: true)) == 1)
        // the Mac: the note holds it, in red - its Progress cell empty
        #expect(RequestNote.of(row, gets: true) == RequestNote(notice: text, red: true))
        // one that isn't: the red reason and the notice, both
        let asking = try Self.row(try Self.job("the next ones asked wouldn't send it"))
        #expect(asking.notice != nil && !asking.noticeIsReason && asking.reason != asking.notice)
        let card = RequestSpoken.card(asking, runs: false, gets: true)
        let notice = try #require(asking.notice)
        let reason = try #require(asking.reason)
        #expect(Self.count(notice, in: card) == 1 && Self.count(reason, in: card) == 1)
        #expect(RequestNote.of(asking, gets: true)?.red == false)
    }

    @Test func noNoticeOnADoneRowNorOneWithDeadwaxsPlumbingInIt() throws {
        let done = try Self.row(DownloadJob(id: 7, status: "organized", artist: "A", album: "B", username: "c",
                                            outcome: "filed", notice: DownloadNotice(text: "The copy from x was damaged.")))
        #expect(done.notice == nil)
        let plumbing = try Self.row(DownloadJob(id: 8, status: "failed", artist: "A", album: "B", username: "c",
                                                notice: DownloadNotice(text: "Check SLSKD_DOWNLOAD_PATH")))
        #expect(plumbing.notice == nil)
        let blank = try Self.row(DownloadJob(id: 9, status: "failed", artist: "A", album: "B", username: "c",
                                             notice: DownloadNotice(text: "   ")))
        #expect(blank.notice == nil)
    }

    // MARK: the next source

    @Test func theNextSourceIsSaidOnlyWhereAnotherSourceIsOffered() throws {
        let row = try Self.row(try Self.job("a stop, and a weaker next source"))
        #expect(row.nextPeer != nil)
        let next = try #require(RequestWords.nextLine(row, gets: true))
        #expect(next.lead == "Next: sofaking \u{00B7} MP3 320 \u{00B7} 91%")
        #expect(next.summary?.hasPrefix("A weaker match: MP3 320, was FLAC 16/44.1") == true)
        // without Get albums, no Another source and no next source
        #expect(RequestWords.nextLine(row, gets: false) == nil)
        #expect(RequestNote.of(row, gets: false) == nil)
        #expect(RequestNote.of(row, gets: true) == RequestNote(notice: nil, lead: next.lead, summary: next.summary))
        #expect(RequestNote.of(row, gets: true)?.next == "\(next.lead ?? "") - \(next.summary ?? "")")
        // a next source sent beside no Another source (no runner-up left), or on a row still coming: nothing
        let sent = NextSource(lead: "Next: x \u{00B7} FLAC \u{00B7} 90%", summary: "A different match.")
        let noneLeft = try Self.row(DownloadJob(id: 10, status: "failed", artist: "A", album: "B", username: "c",
                                                alternativesLeft: 0, nextSource: sent))
        #expect(noneLeft.nextPeer == nil && noneLeft.next == nil && RequestWords.nextLine(noneLeft, gets: true) == nil)
        let coming = try Self.row(DownloadJob(id: 11, status: "downloading", artist: "A", album: "B", username: "c",
                                              alternativesLeft: 2, nextSource: sent))
        #expect(coming.next == nil)
        // the card says it after the reason, with Get albums only
        let card = RequestSpoken.card(row, runs: false, gets: true)
        #expect(card.hasSuffix("\(next.lead ?? ""), \(next.summary ?? "")"))
        #expect(!RequestSpoken.card(row, runs: false, gets: false).contains(next.lead ?? "-"))
        #expect(RequestSpoken.row(row, runs: false, gets: true).contains(next.summary ?? "-"))
        #expect(!RequestSpoken.row(row, runs: false).contains(next.lead ?? "-"))
    }

    @Test func aNextSourceWithNeitherLeadNorSummaryIsNone() throws {
        let row = try Self.row(DownloadJob(id: 12, status: "failed", artist: "A", album: "B", username: "c",
                                           alternativesLeft: 1, nextSource: NextSource(lead: " ", summary: "")))
        #expect(row.nextPeer != nil && row.next == nil && RequestNote.of(row, gets: true) == nil)
    }

    // MARK: the Mac's row note

    @Test func aRowWithNoNoticeAndNoNextSourceTakesNoNote() throws {
        // no note: the row as tall as it was (the page draws a note only for one - test_ios_requests_said.py)
        let waiting = try Self.row(try Self.job("moved by hand after a damaged copy, waiting"))
        #expect(RequestNote.of(waiting, gets: true) == nil)
        let board = RequestFilterTests.board()
        for section in RequestSection.allCases {
            for row in board.rows(section) {
                #expect(RequestNote.of(row, gets: true) == nil, "\(row.key)")
            }
        }
        let moved = try Self.row(try Self.job("moved on, downloading"))
        #expect(RequestNote.of(moved, gets: true) == RequestNote(notice: moved.notice))
        // both: the notice, then the next source
        let asking = try Self.row(try Self.job("the next ones asked wouldn't send it"))
        let note = try #require(RequestNote.of(asking, gets: true))
        #expect(note.notice == asking.notice && !note.red && note.lead == "Next: slowpeer \u{00B7} FLAC 16/44.1 \u{00B7} 100%")
        #expect(note.next == "Next: slowpeer \u{00B7} FLAC 16/44.1 \u{00B7} 100% - Same quality, songs and edition as glassbeads.")
    }

    @Test func theNoteRunsFromTheAlbumsWordsToTheEndOfTheSpeedColumn() {
        let widths = RequestColumns.widths(1060)
        #expect(RequestColumns.noteLeading(.small) == 40)
        #expect(RequestColumns.noteLeading(.medium) == 46 && RequestColumns.noteLeading(.large) == 58)
        // every column but the buttons', less the note's start and a cell's 10
        #expect(RequestColumns.noteWidth(widths, size: .small) == widths.dropLast().reduce(0, +) - 40 - 10)
        #expect(RequestColumns.noteWidth(widths, size: .small) + 40 + 10 + 240 == widths.reduce(0, +))
        #expect(RequestColumns.noteWidth([], size: .small) == 0)
    }

    // MARK: the Mac's selected download's line

    @Test func theSelectedLineIsOnlyForADownloadWaitingOrRefusedRow() throws {
        let moved = try Self.row(try Self.job("moved on, downloading"))
        let line = try #require(RequestSelected.of(moved))
        #expect(line.lead == "Dummy \u{00B7} Portishead \u{00B7} from sofaking")
        #expect(line.facts == "FLAC 16/44.1 \u{00B7} 318 MB")
        #expect(line.rest == "3rd try \u{00B7} Earlier: blueberry_jam, glassbeads")
        #expect(line.words == "Dummy \u{00B7} Portishead \u{00B7} from sofaking \u{00B7} FLAC 16/44.1 \u{00B7} 318 MB \u{00B7} "
            + "3rd try \u{00B7} Earlier: blueberry_jam, glassbeads")
        let waiting = try Self.row(try Self.job("moved by hand after a damaged copy, waiting"))
        #expect(RequestSelected.of(waiting) != nil)
        let refused = try Self.row(try Self.job("no other source"))
        #expect(RequestSelected.of(refused) == RequestSelected(lead: "Dummy \u{00B7} Portishead \u{00B7} from glassbeads",
                                                               facts: "FLAC 16/44.1 \u{00B7} 318 MB", rest: nil))
        // nothing with no selection, or a done row's
        #expect(RequestSelected.of(nil) == nil)
        let board = RequestFilterTests.board()
        for row in board.rows(.done) {
            #expect(RequestSelected.of(row) == nil)
        }
        for section in [RequestSection.downloading, .waiting, .attention] {
            for row in board.rows(section) {
                #expect(RequestSelected.of(row) != nil, "\(row.key)")
            }
        }
        // a row with nothing more to say: who and from where alone
        let plain = try #require(board.rows(.waiting).first)
        #expect(RequestSelected.of(plain)?.facts == nil && RequestSelected.of(plain)?.rest == nil)
    }

    // MARK: what the Mac's help and VoiceOver say

    @Test func qualityAndSizeJoinTheHelpAndWhatVoiceOverSays() throws {
        let moved = try Self.row(try Self.job("moved on, downloading"))
        #expect(RequestSpoken.help(moved) == "Dummy\nFLAC 16/44.1 \u{00B7} 318 MB\n3rd try")
        #expect(RequestSpoken.row(moved, runs: false, gets: true)
            == "Dummy, Portishead, from sofaking, FLAC 16/44.1 \u{00B7} 318 MB, 3 of 11 files \u{00B7} 16 min left, "
            + "244 KB/s, \(moved.notice ?? ""), 3rd try")
        #expect(RequestSpoken.card(moved, runs: false, gets: true)
            == "Dummy, Portishead \u{00B7} from sofaking \u{00B7} 3rd try, FLAC 16/44.1 \u{00B7} 318 MB, Earlier: "
            + "blueberry_jam, glassbeads, 3 of 11 files \u{00B7} 244 KB/s \u{00B7} 16 min left, \(moved.notice ?? "")")
        // a row with none of it says what it always said
        let board = RequestFilterTests.board()
        let plain = try #require(board.rows(.downloading).first)
        #expect(RequestSpoken.row(plain, runs: false) == "Dummy, Portishead, from glassbeads, 3 of 11 files, 244 KB/s")
        #expect(RequestSpoken.help(plain) == "Dummy")
    }

    // MARK: the words

    @Test func theAppsOwnNewWordsAreStatementsInSentenceCase() {
        #expect(RequestWords.earlierLead == "Earlier:")
        #expect(RequestWords.damaged("glassbeads", because: "1 of 3 songs is cut short")
            == "glassbeads (damaged: 1 of 3 songs is cut short)")
        for words in ["under a minute left", "6 min left", "1 hr 20 min left"] {
            // lowercase as the data line they end ("3 of 11 files · 244 KB/s · 6 min left"), never titled
            #expect(words != words.titled)
        }
    }
}
