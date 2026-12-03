import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac editor's Release tab and foot (U4a - notes/ios.md "The Mac editor's foot (U4a)"; App Design's answers of 3
/// Dec): which pressings the list shows, a row's third line and whole words, What Apply does as a line per tag, the
/// tracks beside your files, and the foot's one line. tests/test_ios_edit_release_look.py holds where the Mac draws each.
@Suite struct EditReleaseTests {
    private func candidate(_ id: String) -> RetagCandidate {
        RetagCandidate(release: PageRelease(id: id, title: "Third"), groupMbid: "g", firstReleaseDate: "2008")
    }

    private func candidates(_ count: Int) -> [RetagCandidate] { (1...count).map { candidate("r\($0)") } }

    // MARK: the cap (answer 3)

    @Test func theListShowsFiveThenTheRestOnAsking() {
        // five or fewer: all; six: all six - never one hidden alone
        for count in 1...6 {
            let list = EditRelease.pressings(candidates(count), albumRelease: "", chosen: nil, open: false)
            #expect(list.shown.count == count && list.hidden == 0, "\(count)")
        }
        // seven: five, and two folded
        let seven = EditRelease.pressings(candidates(7), albumRelease: "", chosen: nil, open: false)
        #expect(seven.shown.map(\.id) == ["r1", "r2", "r3", "r4", "r5"] && seven.hidden == 2)
        // opened: every one
        let open = EditRelease.pressings(candidates(12), albumRelease: "", chosen: nil, open: true)
        #expect(open.shown.count == 12 && open.hidden == 0)
        #expect(EditRelease.pressingCap == 5)
    }

    @Test func theFoldersOwnPressingAndTheOneChosenAreAlwaysShownInTheirPlace() {
        // the folder's own (Current's: by its id) and the one chosen, past the fifth: shown where they are,
        // left out of the count
        let list = EditRelease.pressings(candidates(12), albumRelease: "r9", chosen: "r11", open: false)
        #expect(list.shown.map(\.id) == ["r1", "r2", "r3", "r4", "r5", "r9", "r11"])
        #expect(list.hidden == 5)
        // one of the first five: nothing more
        #expect(EditRelease.pressings(candidates(12), albumRelease: "r2", chosen: "r3", open: false).shown.count == 5)
        // with those kept, one alone left over: every one shown
        let eight = EditRelease.pressings(candidates(8), albumRelease: "r7", chosen: "r8", open: false)
        #expect(eight.shown.count == 8 && eight.hidden == 0)
        #expect(EditRelease.Words.showMore(7) == "Show 7 more releases")
        #expect(EditRelease.Words.showMore(1_234) == "Show 1,234 more releases")
    }

    // MARK: a pressing's row (answer 10)

    private let set = PageRelease(
        id: "1764104", title: "Third", status: "Official", date: "2008-04-28", country: "XE", barcode: "0602517641044",
        media: [MBMedium(position: 1, format: "12\" Vinyl", title: "Side one", trackCount: 3),
                MBMedium(position: 2, format: "12\" Vinyl", trackCount: 3),
                MBMedium(position: 3, format: "12\" Vinyl", trackCount: 3),
                MBMedium(position: 4, format: "12\" Vinyl", title: "The last side", trackCount: 2)],
        labelInfo: [PageRelease.LabelInfo(label: "Island", catalogNumber: "1764104"),
                    PageRelease.LabelInfo(label: "Island", catalogNumber: "1764104b"),
                    PageRelease.LabelInfo(label: "Go! Beat")],
        packaging: "Gatefold Cover")

    @Test func theThirdLineIsLabelBarcodeAndTracksPerDiscForASet() {
        #expect(EditRelease.thirdLine(set) == "Island / Go! Beat · 0602517641044 · 3 + 3 + 3 + 2")
        // one disc: its count is the row's own at its right - no tracks per disc
        let cd = PageRelease(id: "a", barcode: "602517664050", media: [MBMedium(trackCount: 11)],
                             labelInfo: [PageRelease.LabelInfo(label: "Mercury")])
        #expect(EditRelease.thirdLine(cd) == "Mercury · 602517664050")
        // none of them: "" - the row keeps its height with the line empty
        let bare = PageRelease(id: "b", barcode: "", media: [MBMedium(trackCount: 11)])
        #expect(EditRelease.thirdLine(bare) == "")
        // a disc MusicBrainz didn't count: "?"; none counted: nothing; a tracklist counts too
        let some = PageRelease(id: "c", media: [MBMedium(trackCount: 9), MBMedium(),
                                                MBMedium(tracks: [MBTrack(title: "x"), MBTrack(title: "y")])])
        #expect(EditRelease.perDisc(some) == "9 + ? + 2")
        #expect(EditRelease.perDisc(PageRelease(id: "d", media: [MBMedium(), MBMedium()])) == "")
    }

    @Test func aRowsWholeWordsAddWhatIsNeverDrawn() {
        let words = EditRelease.pressingRow(set, current: true)
        // the phone's words first, as they were
        #expect(words.hasPrefix(EditWords.releaseRow(set, current: true) + ", "))
        #expect(words.hasSuffix("Island / Go! Beat, Barcode 0602517641044, Tracks per disc 3 + 3 + 3 + 2, Official, "
                                + "2008-04-28, Packaging Gatefold Cover, Disc 1: Side one, Disc 4: The last side"))
        // a year alone is the detail line's already; nothing said twice, nothing empty
        let plain = PageRelease(id: "e", title: "Third", date: "2008")
        #expect(EditRelease.pressingRow(plain, current: false) == EditWords.releaseRow(plain, current: false))
    }

    // MARK: What Apply does (answer 4)

    private func file(_ name: String, matched: Bool = true, position: Int? = nil, _ changes: [TagChange]) -> RetagFileChange {
        RetagFileChange(filename: name, matched: matched, trackPosition: position, changes: changes)
    }

    @Test func whatApplyDoesSaysEachTagOnce() {
        let plan = RetagPlan(files: [
            file("01.flac", [TagChange(tag: "date", from: "1980", to: "2003"), TagChange(tag: "title", from: "a", to: "A"),
                             TagChange(tag: "musicbrainz_albumid", from: "", to: "x1")]),
            file("02.flac", [TagChange(tag: "date", from: "1980", to: "2003"), TagChange(tag: "title", from: "b", to: "B"),
                             TagChange(tag: "musicbrainz_albumid", from: "", to: "x1"),
                             TagChange(tag: "originaldate", from: "", to: "1980")]),
            file("03.flac", []),
        ])
        // (U4a's review) the same on every file it changes, but not on every file of the album: on how many - 03.flac
        // changes nothing
        #expect(EditRelease.tagLines(plan) == [
            EditRelease.TagLine(tag: "date", said: .change(from: "1980", to: "2003", on: 2)),
            EditRelease.TagLine(tag: "title", said: .files(2)),
            EditRelease.TagLine(tag: "musicbrainz_albumid", said: .name),
            EditRelease.TagLine(tag: "originaldate", said: .change(from: "", to: "1980", on: 1)),
        ])
        #expect(EditRelease.Words.onFiles(1) == "on 1 file" && EditRelease.Words.onFiles(10) == "on 10 files")
        #expect(EditRelease.tagLines(plan).map(EditRelease.Words.tagLine)
                == ["date: 1980, 2003, on 2 files", "title on 2 files", "musicbrainz_albumid",
                    "originaldate: —, 1980, on 1 file"])
        #expect(EditRelease.tagLines(RetagPlan()).isEmpty)
        // on every file of the album: no count
        let every = RetagPlan(files: [file("01.flac", [TagChange(tag: "date", from: "1980", to: "2003")]),
                                      file("02.flac", [TagChange(tag: "date", from: "1980", to: "2003")])])
        #expect(EditRelease.tagLines(every) == [EditRelease.TagLine(tag: "date", said: .change(from: "1980", to: "2003",
                                                                                                on: nil))])
        #expect(EditRelease.tagLines(every).map(EditRelease.Words.tagLine) == ["date: 1980, 2003"])
    }

    // MARK: the tracks beside your files (answer 11)

    private func track(_ title: String, _ ms: Double?) -> MBTrack { MBTrack(title: title, length: ms) }

    @Test func eachTrackBesideTheFileTheServerPairedItWith() {
        let release = PageRelease(id: "r", media: [MBMedium(position: 1, tracks: [
            track("Silence", 299_000), track("Hunter", 237_400), track("Nylon Smile", 199_000), track("Magic Doors", nil),
            track("Machine Gun", 283_000), track("Threads", 345_000), track("Gone", 200_000),
        ])])
        let plan = RetagPlan(files: [
            file("01.mp3", position: 1, []), file("02.mp3", position: 2, []), file("03.mp3", position: 3, []),
            file("04.mp3", position: 4, []), file("05.mp3", position: 5, []), file("06.mp3", position: 6, []),
            // the tracklist didn't reach it; and one the server named a track this release doesn't have
            file("bonus.mp3", matched: false, []), file("12.mp3", position: 12, []),
        ])
        let lengths: [String: Double] = ["01.mp3": 300.4, "02.mp3": 240.0, "03.mp3": 0, "04.mp3": 180.0,
                                         "05.mp3": 287.0, "06.mp3": 376.0, "bonus.mp3": 61.2]
        let tracks = EditRelease.tracks(release, plan: plan, lengths: lengths)
        #expect(tracks.tracks == 7 && tracks.files == 8)
        // a file the server says matched nothing is never paired, whatever position it carries
        let stray = EditRelease.tracks(release, plan: RetagPlan(files: [file("x.mp3", matched: false, position: 1, [])]),
                                       lengths: [:])
        #expect(stray.rows[0].kind == .noFile && stray.rows.filter { $0.kind == .noTrack }.map(\.file) == ["x.mp3"])
        #expect(tracks.rows.map(\.kind) == [.paired, .paired, .paired, .paired, .paired, .paired, .noFile,
                                            .noTrack, .noTrack])
        // within 2 s: not a difference (299 against 300); past it: by the second (237 against 240, +3)
        #expect(tracks.rows[0].delta == 1 && !tracks.rows[0].differs)
        #expect(tracks.rows[1].delta == 3 && tracks.rows[1].differs && !tracks.rows[1].otherVersion)
        // a length unknown on either side is never a difference - (U4a's review) a dash in the whole table
        #expect(tracks.rows[2].delta == nil && !tracks.rows[2].differs && tracks.rows[2].fileLength == "—")
        #expect(tracks.rows[3].delta == nil && !tracks.rows[3].differs && tracks.rows[3].length == "—")
        // no file, no track: nothing in its place; a file with no track and no length known: a dash
        #expect(tracks.rows[6].length == "3:20" && tracks.rows[6].fileLength == "")
        #expect(tracks.rows[8].length == "" && tracks.rows[8].fileLength == "—")
        // +4 s; +31 s past 15 s - another version
        #expect(tracks.rows[4].delta == 4 && !tracks.rows[4].otherVersion)
        #expect(tracks.rows[5].delta == 31 && tracks.rows[5].otherVersion)
        #expect(tracks.rows.map(EditRelease.Words.note)
                == ["", "+3 s", "", "", "+4 s", "+31 s · another version?", "No file", "No track", "No track"])
        #expect(tracks.rows[4].number == "5" && tracks.rows[4].length == "4:43" && tracks.rows[4].fileLength == "4:47")
        #expect(tracks.rows[7].file == "bonus.mp3" && tracks.rows[7].number == "" && tracks.rows[7].fileLength == "1:01")
        // the short box: only what needs a look
        #expect(tracks.lookAt.map(\.id) == ["track 2", "track 5", "track 6", "track 7", "file bonus.mp3", "file 12.mp3"])
        // (U4a's review) the two pairs whose lengths weren't compared: counted, never listed in the short box
        #expect(tracks.paired == 6 && tracks.unknown == 2)
        #expect(EditRelease.Words.verdict(tracks) == "7 tracks · 8 files · 6 differ · 2 lengths unknown")
    }

    @Test func theVerdictNeverSaysAllWithinUnlessEveryPairWasCompared() {
        // (U4a's review, App Design) four tracks, each paired: a length not known on one side is no difference - and
        // never "all within"
        let release = PageRelease(id: "r", media: [MBMedium(position: 1, tracks: [
            track("A", 100_000), track("B", 200_000), track("C", 300_000), track("D", 400_000),
        ])])
        let plan = RetagPlan(files: [file("a", position: 1, []), file("b", position: 2, []), file("c", position: 3, []),
                                     file("d", position: 4, [])])
        func verdict(_ lengths: [String: Double]) -> String {
            EditRelease.Words.verdict(EditRelease.tracks(release, plan: plan, lengths: lengths))
        }
        // every pair compared, none differ
        #expect(verdict(["a": 100, "b": 201, "c": 299, "d": 400]) == "4 tracks · 4 files · all within 2 s")
        // one unknown, none differ
        let one = EditRelease.tracks(release, plan: plan, lengths: ["a": 100, "b": 201, "c": 299])
        #expect(EditRelease.Words.verdict(one) == "4 tracks · 4 files · 1 length unknown")
        #expect(one.lookAt.isEmpty && one.unknown == 1 && one.rows[3].fileLength == "—")
        // some unknown, none differ
        #expect(verdict(["a": 100, "b": 0]) == "4 tracks · 4 files · 3 lengths unknown")
        // some differ
        #expect(verdict(["a": 110, "b": 190, "c": 300, "d": 400]) == "4 tracks · 4 files · 2 differ")
        // some differ and some unknown
        #expect(verdict(["a": 110, "b": 190]) == "4 tracks · 4 files · 2 differ · 2 lengths unknown")
        // none known: your files' read had none - or the pressing has none
        #expect(verdict([:]) == "4 tracks · 4 files · lengths unknown")
        let silent = PageRelease(id: "s", media: [MBMedium(position: 1, tracks: [track("A", nil), track("B", nil)])])
        let none = EditRelease.tracks(silent, plan: RetagPlan(files: [file("a", position: 1, []),
                                                                       file("b", position: 2, [])]),
                                      lengths: ["a": 100, "b": 200])
        #expect(EditRelease.Words.verdict(none) == "2 tracks · 2 files · lengths unknown")
        #expect(none.lookAt.isEmpty && none.rows.map(\.length) == ["—", "—"])
        // one differs and every other unknown
        #expect(verdict(["a": 110]) == "4 tracks · 4 files · 1 differs · 3 lengths unknown")
        #expect(EditRelease.Words.lengthsUnknown(1_234, of: 2_000) == "1,234 lengths unknown")
    }

    @Test func theVerdictSaysAllWithinTwoSecondsWhenNothingNeedsALook() {
        // a set: numbered as Tags numbers one, paired by the running position across the discs
        let release = PageRelease(id: "r", media: [
            MBMedium(position: 1, tracks: [MBTrack(position: 1, title: "A", length: 100_000)]),
            MBMedium(position: 2, tracks: [MBTrack(position: 1, title: "B", length: 200_000)]),
        ])
        let plan = RetagPlan(files: [file("1-01.flac", position: 1, []), file("2-01.flac", position: 2, [])])
        let tracks = EditRelease.tracks(release, plan: plan, lengths: ["1-01.flac": 101.9, "2-01.flac": 198.6])
        #expect(tracks.rows.map(\.number) == ["1-01", "2-01"] && tracks.rows.map(\.file) == ["1-01.flac", "2-01.flac"])
        #expect(tracks.lookAt.isEmpty)
        #expect(EditRelease.Words.verdict(tracks) == "2 tracks · 2 files · all within 2 s")
        // 8% of a long track before 15 s: a 300 s track 25 s off is another version, a 400 s one 31 s off isn't yet
        #expect(Tracklist.isOtherVersion(25, base: 300) && !Tracklist.isOtherVersion(31, base: 400))
        let one = EditRelease.tracks(release, plan: RetagPlan(files: [file("x", position: 2, [])]),
                                     lengths: ["x": 195])
        #expect(EditRelease.Words.verdict(one) == "2 tracks · 1 file · 2 differ")
        #expect(EditRelease.Words.difference(-5) == "-5 s" && EditRelease.Words.difference(4) == "+4 s")
    }

    @Test func thePreviewSaysWhichTrackEachFileMatched() throws {
        let plan = try RetagPlan.read(Data(#"""
            {"files": [{"filename": "a.flac", "matched": true, "track_title": "A", "track_position": 3, "changes": {}},
                       {"filename": "b.flac", "matched": false, "track_title": "", "track_position": null, "changes": {}},
                       {"filename": "c.flac", "matched": true, "changes": {}}]}
            """#.utf8))
        #expect(plan.files.map(\.trackPosition) == [3, nil, nil])
    }

    // MARK: the foot (answer 2)

    @Test func theFootSaysTheMostPressingThingFirst() {
        let troubled = RetagPlan(problems: ["A folder is already at X.", "11 - Threads.mp3 is 31 s longer."])
        func said(applyError: String? = nil, previewError: String? = nil, appliedProblems: [String] = [],
                  applied: String? = nil, plan: RetagPlan? = nil, planning: Bool = false) -> EditFoot.Line {
            EditFoot.releaseLine(applyError: applyError, previewError: previewError, appliedProblems: appliedProblems,
                                 applied: applied, plan: plan, planning: planning, line: "the tab's")
        }
        // each over everything after it
        #expect(said(applyError: "Couldn't apply.", previewError: "x", appliedProblems: ["p"], applied: "Done.",
                     plan: troubled, planning: false) == EditFoot.Line(words: "Couldn't apply.", tone: .error))
        #expect(said(previewError: "Couldn't work out the changes.", appliedProblems: ["p"], applied: "Done.")
                == EditFoot.Line(words: "Couldn't work out the changes.", tone: .error))
        // (U4a's review) the count is every problem line What Apply does shows then: the apply's own and the new
        // preview's
        #expect(said(appliedProblems: ["p"], applied: "Tagged 10 files.", plan: troubled)
                == EditFoot.Line(words: "3 problems - see What Apply Does", tone: .warning, shows: true))
        #expect(said(appliedProblems: ["p"], applied: "Tagged 10 files.", plan: troubled, planning: true)
                == EditFoot.Line(words: "1 problem - see What Apply Does", tone: .warning, shows: true))
        #expect(said(applied: "Tagged 10 files.", plan: troubled)
                == EditFoot.Line(words: "Tagged 10 files.", tone: .done))
        #expect(said(plan: troubled)
                == EditFoot.Line(words: "2 problems - see What Apply Does", tone: .warning, shows: true))
        #expect(said(planning: true) == EditFoot.Line(words: "Working out what Apply would do…", tone: .plain))
        #expect(said(plan: RetagPlan()) == EditFoot.Line(words: "the tab's", tone: .plain))
        // the preview's failure only while none is being worked out and none is in hand, as What Apply does says it
        #expect(said(previewError: "x", planning: true).words == "Working out what Apply would do…")
        #expect(said(previewError: "x", plan: RetagPlan()).words == "the tab's")
        // a plan's problems only while it is the one in hand
        #expect(said(plan: troubled, planning: true).tone == .plain)
    }

    @Test func theFootCountsTheLinesWhatApplyDoesShows() {
        // (U4a's review) one list: the box draws it, the foot counts it - the apply's own first, then the preview's
        // while it is in hand and none is being worked out
        let plan = RetagPlan(problems: ["A folder is already at X.", "p"])
        #expect(EditRelease.problemLines(appliedProblems: ["p"], plan: plan, planning: false)
                == ["p", "A folder is already at X."])
        #expect(EditRelease.problemLines(appliedProblems: ["p"], plan: plan, planning: true) == ["p"])
        #expect(EditRelease.problemLines(appliedProblems: [], plan: nil, planning: false).isEmpty)
        #expect(EditRelease.problemLines(appliedProblems: [], plan: plan, planning: false) == plan.problems)
    }

    @Test func aProblemSaidTwiceIsOneLineCountedOnce() {
        // (U4a's second look, App Design) the apply's problem the new preview finds again: one line, where it first
        // came - the apply's place - and the foot counts it once
        let again = "this release has 12 tracks but the folder has 11 - check it's the right edition"
        let plan = RetagPlan(problems: ["A folder is already at X.", again])
        #expect(EditRelease.problemLines(appliedProblems: [again], plan: plan, planning: false)
                == [again, "A folder is already at X."])
        #expect(EditRelease.problemLines(appliedProblems: [again, again], plan: nil, planning: false) == [again])
        #expect(EditRelease.problemLines(appliedProblems: [], plan: RetagPlan(problems: [again, again]),
                                         planning: false) == [again])
        let foot = EditFoot.releaseLine(applyError: nil, previewError: nil, appliedProblems: [again], applied: nil,
                                        plan: plan, planning: false, line: "the tab's")
        #expect(foot == EditFoot.Line(words: "2 problems - see What Apply Does", tone: .warning, shows: true))
    }

    @Test func tagsFootSaysNoProblemsLine() {
        func said(applyError: String? = nil, previewError: String? = nil, applied: String? = nil,
                  plan: TagEditPlan? = nil, planning: Bool = false) -> EditFoot.Line {
            EditFoot.tagsLine(applyError: applyError, previewError: previewError, applied: applied, plan: plan,
                              planning: planning, line: "A field left as it is isn’t written.")
        }
        let plan = TagEditPlan(albumPath: "A", source: nil, files: [], fileCount: 1, changedFileCount: 1,
                               problems: ["Bad"], empty: false)
        #expect(said(applyError: "Couldn't save.", previewError: "x", applied: "Saved.").tone == .error)
        #expect(said(previewError: "Couldn't work out the changes.", applied: "Saved.")
                == EditFoot.Line(words: "Couldn't work out the changes.", tone: .error))
        #expect(said(applied: "Saved 3 files.", planning: true) == EditFoot.Line(words: "Saved 3 files.", tone: .done))
        #expect(said(planning: true).words == "Working out what Apply would do…")
        // Tags' problems stay in its editor (no What Apply does to point at), and keep Apply off
        #expect(said(plan: plan) == EditFoot.Line(words: "A field left as it is isn’t written.", tone: .plain))
        #expect(EditRelease.Words.problems(1) == "1 problem - see What Apply Does")
        #expect(EditRelease.Words.problems(1_234) == "1,234 problems - see What Apply Does")
    }

    // MARK: the files' first read (U4a's review)

    @Test func theFilesFirstReadNeverHoldsAStep() {
        // Release opening reads the files (TagsModel.start) - a fresh flow, no write or gap before it: landing or
        // failing, it never makes the flow wait for a read, so queue mode's ‹, Skip and Next album stay open
        var landed = RetagFlow(online: true)
        landed.read()
        var failed = RetagFlow(online: true)
        failed.couldNotRead()
        for flow in [RetagFlow(online: true), landed, failed] {
            #expect(!flow.needsRead && !flow.readFailed)
            #expect(NeedsLook.StepGate(online: true, busy: false, reading: false, needsRead: flow.needsRead,
                                       deletePending: false).open)
        }
        // a write before it does hold a step until the folder is read again
        var written = RetagFlow(online: true)
        written.folderChanged()
        #expect(written.needsRead && !NeedsLook.StepGate(online: true, busy: false, reading: false,
                                                         needsRead: written.needsRead, deletePending: false).open)
        written.read()
        #expect(!written.needsRead)
    }

    // MARK: Fine per issue (answer 12)

    @Test func eachIssuesFineSaysItsIssue() {
        #expect(EditRelease.Words.itsFine == "It's fine")
        #expect(EditRelease.Words.markFine("Not matched") == "Mark Not matched fine")
    }
}
