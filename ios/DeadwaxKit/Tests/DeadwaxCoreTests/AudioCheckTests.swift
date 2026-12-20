import Foundation
import Testing
@testable import DeadwaxCore

/// The fake FLAC check in the apps' Library care (F3a): what the web's vectors can't hold - the call's wait (App Design's
/// ruling 8), the list walked once, the apps' own stops (the background, out of reach, the permission gone, a 403, the
/// session over), one run at a time among the four, the scan behind a check, the rows an edit moves, the words drawn as
/// `.titled` draws them, the status bar, and Edit album pushed over Library care on the Mac.
@Suite struct AudioCheckTests {
    static func album(_ path: String, unchecked: Int? = 3) -> ScanAlbum {
        ScanAlbum(path: path, artist: "Björk", album: path, audioCheck: unchecked.map { AudioCheckAlbum(flacs: 12, unchecked: $0) })
    }

    static func answer(flagged: Bool = false, measured: Int = 2, unreadable: Int = 0) -> AudioCheckAnswer {
        AudioCheckAnswer(measured: measured, songs: [AudioCheckSong(state: "checked", verdict: flagged ? "lossy" : "nothing")],
                         album: AudioCheckAlbum(flacs: 1, checked: 1, judged: 1, unreadable: unreadable, flagged: flagged,
                                                issues: flagged ? ["looks_lossy"] : [],
                                                evidence: flagged ? ["looks_lossy": "Its one song stops at 16.0 kHz."] : [:]))
    }

    /// Runs with a scan to trust.
    static func runs() -> CareRuns {
        var runs = CareRuns()
        runs.readLanded(runs.readBegan())
        return runs
    }

    // MARK: the wait

    @Test func theWaitIsPerAlbumWithAFloorAndACeiling() {
        // App Design's ruling 8: the album's unchecked songs x 15 s, + 90 s, up to the minute; never under 120, never over 900
        #expect(AudioCheck.perSong == 15)
        #expect(AudioCheck.margin == 90)
        #expect(AudioCheck.floor == 120)
        #expect(AudioCheck.ceiling == 900)
        let waits: [(Int?, Double)] = [(nil, 120), (0, 120), (1, 120), (2, 120), (3, 180), (5, 180), (6, 180), (7, 240),
                                       (12, 300), (14, 300), (30, 540), (54, 900), (55, 900), (200, 900), (-4, 120)]
        for (unchecked, wait) in waits {
            #expect(AudioCheck.wait(Self.album("a", unchecked: unchecked)) == wait, "\(String(describing: unchecked)) songs")
        }
        // the route's own time is the floor: a request built without the album's wait never waits less
        #expect(Routes.timeouts[Routes.audioCheck] == AudioCheck.floor)
        #expect(Routes.audioCheck.method == "POST")
        #expect(Routes.audioCheck.path == "/deadwax/library/audio_check")
        #expect(Routes.all.contains(Routes.audioCheck))
    }

    @Test func theCallSendsTheFolderAloneAndIsWaitedForByItsSongs() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/audio_check", 200, #"""
            {"album_path": "A/B", "shape": 3, "measured": 2, "songs": [{"file": "01.flac", "state": "checked", "fresh": true,
             "verdict": "lossy", "findings": ["lossy"], "borderline": false, "khz": 16.05, "fall_db": 40, "over_db": null,
             "rate": 44100, "bits": 16, "bits_used": 16, "words": "It stops at 16.0 kHz.", "why": null}],
             "album": {"flacs": 1, "checked": 1, "unchecked": 0, "judged": 1, "unreadable": 0, "lossy": 1, "padded": 0,
             "upsampled": 0, "suspect": 1, "borderline": 0, "flagged": true, "issues": ["looks_lossy"],
             "evidence": {"looks_lossy": "Its one song stops at 16.0 kHz."}}}
            """#)
        let answer = try #require(try await deadwax.checkAudio(Self.album("A/B", unchecked: 12)))
        #expect(answer.measured == 2)
        #expect(answer.songs.first?.khz == 16.05)
        #expect(answer.album.flagged)
        #expect(try sentJSON(transport.last) == ["album_path": .string("A/B")], "the web's body: nothing measured again")
        #expect(transport.last?.timeout == 300)
        // nothing in it - a 204 from something between, a body with no album - is no answer
        transport.answer("/deadwax/library/audio_check", 204, "")
        #expect(try await deadwax.checkAudio(Self.album("A/B")) == nil)
        transport.answer("/deadwax/library/audio_check", 200, #"{"album_path": "A/B", "songs": []}"#)
        #expect(try await deadwax.checkAudio(Self.album("A/B")) == nil)
        #expect(AudioCheck.step(nil) == .failed(AudioCheck.callFailed, away: false))
        // the connection cut as the app went to the background: never answered - away (ruling 9)
        transport.fail(.networkConnectionLost)
        do {
            _ = try await deadwax.checkAudio(Self.album("A/B"))
            Issue.record("a lost connection throws")
        } catch {
            guard case .failed(_, let away) = AudioCheck.step(failure: error, admin: false) else {
                Issue.record("a lost connection is a failure")
                return
            }
            #expect(away)
        }
    }

    @Test func theScanCarriesTheCheck() throws {
        let scan = try JSONDecoder().decode(ScanAnswer.self, from: Data(#"""
            {"albums": [{"path": "A/B", "audio_check": {"flacs": 12, "unchecked": 4, "judged": 8, "flagged": false}},
                        {"path": "A/C", "audio_check": null}, {"path": "A/D"}],
             "audio_check": {"available": false, "missing": "numpy, soundfile", "shape": 3, "flac_albums": 1}}
            """#.utf8))
        #expect(scan.albums[0].audioCheck?.unchecked == 4)
        #expect(scan.albums[0].audioCheck?.judged == 8)
        #expect(scan.albums[1].audioCheck == nil)
        #expect(scan.albums[2].audioCheck == nil)
        #expect(scan.audioCheck == AudioCheckScan(available: false, missing: "numpy, soundfile"))
        // before 3.0.8: no check drawn
        let old = try JSONDecoder().decode(ScanAnswer.self, from: Data(#"{"albums": [{"path": "A/B"}]}"#.utf8))
        #expect(old.audioCheck == nil)
        #expect(!CareRuns.checkShown(audio: true, scan: old.audioCheck))
        #expect(CareRuns.checkShown(audio: true, scan: scan.audioCheck))
        #expect(!CareRuns.checkShown(audio: false, scan: scan.audioCheck))
        // a scan that doesn't say is a server that can
        #expect(try JSONDecoder().decode(AudioCheckScan.self, from: Data("{}".utf8)).available)
    }

    /// (F3b) Each album's own sentences, read off the scan as the server writes them (src/audio_check.py album_verdict):
    /// Needs a look's row draws one for each issue of the check's still outstanding, the editors draw it in the hint's place.
    @Test func theScanCarriesEachAlbumsEvidence() throws {
        let scan = try JSONDecoder().decode(ScanAnswer.self, from: Data(#"""
            {"albums": [{"path": "A/B", "issues": ["no_art", "padded_24bit", "looks_upsampled"], "ignored_issues": ["looks_upsampled"],
                         "audio_check": {"flacs": 12, "checked": 12, "judged": 12, "suspect": 12, "flagged": true,
                                         "issues": ["padded_24bit", "looks_upsampled"],
                                         "evidence": {"padded_24bit": "Every song uses only 16 of its 24 bits: a 16-bit file padded out.",
                                                      "looks_upsampled": "Every song is 96 kHz with nothing above 22.0 kHz: a CD-rate file stretched.",
                                                      "no_art": "Not the check's.", "looks_lossy": 5}}},
                        {"path": "A/C", "issues": ["looks_lossy"], "audio_check": {"evidence": {"looks_lossy": " \u00A0\u3000"}}}]}
            """#.utf8))
        let album = scan.albums[0]
        #expect(album.audioCheck?.evidence.count == 3, "a value that isn't words is dropped as it is read")
        let padded = "Every song uses only 16 of its 24 bits: a 16-bit file padded out."
        #expect(AudioCheck.evidence(album, code: "padded_24bit") == padded)
        #expect(AudioCheck.evidence(album, code: "no_art") == nil, "not one of the check's issues")
        #expect(AudioCheck.evidence(album, code: "looks_lossy") == nil)
        // the marked fine issue draws no line; the editor's line is the sentence, the hint it replaced its pointer's
        let row = NeedsLook.DrawnRow(key: album.path, album: album, mark: nil)
        #expect(NeedsLookPage.evidence(row) == [padded])
        #expect(NeedsLookPage.evidence(NeedsLook.DrawnRow(key: album.path, album: album, mark: .fixed)).isEmpty)
        let types = ["padded_24bit": MetadataIssueType(label: "24-Bit in Name Only", hint: "The general case.", severity: 2)]
        let line = MetadataQueue.line(album, "padded_24bit", types)
        #expect(line.words == padded && line.help == "The general case.")
        let none = MetadataQueue.line(album, "no_art", types)
        #expect(none.words.isEmpty && none.help.isEmpty)
        // a sentence blank after JavaScript's trim is none
        #expect(AudioCheck.evidence(scan.albums[1], code: "looks_lossy") == nil)
        let blank = MetadataQueue.line(scan.albums[1], "looks_lossy", types)
        #expect(blank.words.isEmpty && blank.help.isEmpty)
    }

    // MARK: the run

    @Test func theListIsWalkedOnceEvenWhenNothingIsKept() {
        var runs = Self.runs()
        let albums = (0..<4).map { Self.album("Folder \($0)") }
        #expect(runs.checkOpen(albums, allowed: true, online: true, cannot: false))
        let said1 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said1)
        #expect(runs.running)
        // pressed again while it runs: nothing
        let said2 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(!said2)
        var asked: [String] = []
        while case .album(let album) = runs.nextCheck(allowed: true, online: true) {
            // asked again before the album is told: nothing - one album out at a time
            let said3 = runs.nextCheck(allowed: true, online: true)
            #expect(said3 == .nothing)
            asked.append(album.path)
            // every song failed: nothing kept, the album still unchecked - and it is not asked for again
            runs.finishedCheck(.failed("Couldn't be checked.", away: false))
        }
        #expect(asked == albums.map(\.path))
        #expect(runs.checking == nil)
        #expect(runs.checked?.run.done == 4)
        #expect(runs.checked?.run.tally.failed == 4)
        #expect(runs.checkResult == "4 couldn't be checked - run it again to try them again.")
        // nothing answered: the scan in hand isn't behind, and Check is offered again over the same albums
        #expect(runs.checkBehind == nil)
        #expect(runs.checkOpen(albums, allowed: true, online: true, cannot: false))
    }

    @Test func aCheckThatAnsweredHoldsTheButtonBackUntilARead() {
        var runs = Self.runs()
        let albums = [Self.album("a")]
        let said4 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said4)
        let before = runs.readBegan()
        _ = runs.nextCheck(allowed: true, online: true)
        runs.finishedCheck(.answered(Self.answer(measured: 0)))
        let said5 = runs.nextCheck(allowed: true, online: true)
        #expect(said5 == .ended(measured: false))
        // an answer that measured nothing (a filing's own check got there first) still leaves the scan behind
        #expect(runs.checkBehind != nil)
        #expect(runs.checkTargets(albums, cannot: false) == nil)
        #expect(!runs.checkOpen(albums, allowed: true, online: true, cannot: false))
        #expect(runs.readsNow(shown: true, online: true, again: false, loaded: true, reading: false))
        // a read begun before the run ended doesn't catch it up; one begun after does
        runs.readLanded(before)
        #expect(runs.checkBehind != nil)
        runs.readLanded(runs.readBegan())
        #expect(runs.checkBehind == nil)
        #expect(runs.checkTargets(albums, cannot: false)?.map(\.path) == ["a"])
        // the Get runs aren't held back by it
        #expect(runs.behind.isEmpty)
    }

    @Test func aServerThatCanCheckNothingEndsTheRun() {
        var runs = Self.runs()
        let albums = (0..<3).map { Self.album("Folder \($0)") }
        #expect(!runs.checkOpen(albums, allowed: true, online: true, cannot: true))
        #expect(runs.checkTargets(albums, cannot: true) == nil)
        let said6 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said6)
        _ = runs.nextCheck(allowed: true, online: true)
        runs.finishedCheck(.answered(Self.answer()))
        _ = runs.nextCheck(allowed: true, online: true)
        runs.finishedCheck(.cannot("This server can't check FLAC files."))
        let said7 = runs.nextCheck(allowed: true, online: true)
        #expect(said7 == .ended(measured: true))
        #expect(runs.checked?.run.done == 1, "the album the 503 answered is not done")
        #expect(runs.checkResult == "Checked 1 album: nothing found. This server can't check FLAC files. Stopped at 1 of 3.")
    }

    @Test func threeAlbumsNeverAnsweredInARowEndTheRun() {
        var runs = Self.runs()
        let albums = (0..<5).map { Self.album("Folder \($0)") }
        let said8 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said8)
        for _ in 0..<3 {
            guard case .album = runs.nextCheck(allowed: true, online: true) else { Issue.record("an album"); return }
            runs.finishedCheck(.failed("deadwax isn't answering.", away: true))
        }
        let said9 = runs.nextCheck(allowed: true, online: true)
        #expect(said9 == .ended(measured: false))
        #expect(runs.checkResult == "3 couldn't be checked - run it again to try them again. \(AudioCheck.away) Stopped at 3 of 5.")
    }

    @Test func eachStopOfTheAppsOwnIsSaid() {
        let albums = (0..<3).map { Self.album("Folder \($0)") }
        let label = AudioCheck.label
        let cases: [(String, (inout CareRuns) -> Void, String)] = [
            ("pressed", { $0.stopCheck() }, ""),
            ("background", { $0.suspended() }, " It stopped as the app went to the background - \(label) carries on."),
            ("out of reach", { $0.reach(false) }, " It stopped as deadwax went out of reach - \(label) carries on once it's back."),
            ("session", { $0.sessionEnded() },
             " It stopped as your session ended - sign in again, and \(label) carries on."),
        ]
        for (name, stop, said) in cases {
            var runs = Self.runs()
            let said10 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
            #expect(said10)
            _ = runs.nextCheck(allowed: true, online: true)
            stop(&runs)
            #expect(runs.checkStopping, "\(name)")
            #expect(runs.checkStopLabel == "Stopping after 1 of 3")
            // the album out is told, counted - the background's cut call as one never answered (ruling 9)
            runs.finishedCheck(.failed("deadwax isn't answering.", away: true))
            let said11 = runs.nextCheck(allowed: true, online: true)
            #expect(said11 == .ended(measured: false), "\(name)")
            #expect(runs.checkResult == "1 couldn't be checked - run it again to try it again. Stopped at 1 of 3." + said, "\(name)")
        }
        // the permission gone, and deadwax out of reach, as the next album is asked for
        var runs = Self.runs()
        let said12 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said12)
        let said13 = runs.nextCheck(allowed: false, online: true)
        #expect(said13 == .ended(measured: false))
        #expect(runs.checkResult == "Stopped at 0 of 3. It stopped: running it needs Look after the library, which an admin hasn't given you.")
        runs = Self.runs()
        let said14 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said14)
        let said15 = runs.nextCheck(allowed: true, online: false)
        #expect(said15 == .ended(measured: false))
        #expect(runs.checkResult.hasSuffix("It stopped as deadwax went out of reach - \(label) carries on once it's back."))
    }

    /// (The fix round) A run that ended by itself - the server can't check (503), or deadwax stopped answering - says
    /// only that: a stop of the apps' own waiting too (the background, out of reach, Stop) adds nothing, never "carries
    /// on" after a server that can't.
    @Test func aRunThatEndedByItselfSaysOnlyThat() {
        let albums = (0..<5).map { Self.album("Folder \($0)") }
        let stops: [(String, (inout CareRuns) -> Void)] = [
            ("background", { $0.suspended() }), ("out of reach", { $0.reach(false) }), ("Stop", { $0.stopCheck() }),
            ("none", { _ in }),
        ]
        let cannot = "This server can't check FLAC files."
        for (name, stop) in stops {
            for away in [false, true] {
                var runs = Self.runs()
                let began = runs.startCheck(albums, allowed: true, online: true, cannot: false)
                #expect(began)
                // never answered: two albums, then the third ends it (AWAY_LIMIT); a 503: the first album ends it
                for _ in 0..<(away ? 2 : 0) {
                    _ = runs.nextCheck(allowed: true, online: true)
                    runs.finishedCheck(.failed("deadwax isn't answering.", away: true))
                }
                let out = runs.nextCheck(allowed: true, online: true)
                guard case .album = out else { Issue.record("\(name), away \(away): \(out)"); continue }
                stop(&runs)
                runs.finishedCheck(away ? .failed("deadwax isn't answering.", away: true) : .cannot(cannot))
                let ended = runs.nextCheck(allowed: true, online: true)
                #expect(ended == .ended(measured: false), "\(name), away \(away)")
                #expect(runs.checked?.stop == nil, "\(name), away \(away)")
                let summary = AudioCheck.summary(runs.checked!.run)
                #expect(runs.checkResult == summary, "\(name), away \(away)")
                #expect(summary.contains(away ? AudioCheck.away : cannot), "\(name), away \(away)")
                #expect(!runs.checkResult.contains("carries on") && !runs.checkResult.contains("It stopped"),
                        "\(name), away \(away)")
            }
        }
    }

    /// (care-fixes) deadwax going out of reach lets the album out go: its call cancelled is `.letGo`, never a failure -
    /// not counted (deadwax keeps what it measured, and the next run takes the album), the away count untouched - and the
    /// run ends there: out of reach, or a stop already waiting (Stop pressed stays the stop). Never the same album again.
    @Test func aCallLetGoIsNotCountedAndEndsTheRun() {
        #expect(AudioCheck.step(failure: CancellationError(), admin: false) == .letGo)
        #expect(AudioCheck.step(failure: URLError(.cancelled), admin: true) == .letGo)
        let albums = (0..<5).map { Self.album("Folder \($0)") }
        let label = AudioCheck.label
        let waiting: [(String, (inout CareRuns) -> Void, String)] = [
            ("out of reach", { $0.reach(false) }, " It stopped as deadwax went out of reach - \(label) carries on once it's back."),
            ("Stop", { $0.stopCheck() }, ""),
            ("none", { _ in }, " It stopped as deadwax went out of reach - \(label) carries on once it's back."),
        ]
        for (name, stop, said) in waiting {
            var runs = Self.runs()
            let began = runs.startCheck(albums, allowed: true, online: true, cannot: false)
            #expect(began)
            _ = runs.nextCheck(allowed: true, online: true)
            runs.finishedCheck(.answered(Self.answer(flagged: true)))
            // one never answered: the away count is one, and a let-go leaves it so
            _ = runs.nextCheck(allowed: true, online: true)
            runs.finishedCheck(.failed("deadwax isn't answering.", away: true))
            guard case .album = runs.nextCheck(allowed: true, online: true) else { Issue.record("\(name): an album"); continue }
            stop(&runs)
            runs.finishedCheck(.letGo)
            let ended = runs.nextCheck(allowed: true, online: true)
            #expect(ended == .ended(measured: true), "\(name)")
            #expect(runs.checked?.run.done == 2, "\(name): the album let go is not done")
            #expect(runs.checked?.run.tally.failed == 1, "\(name): nor failed")
            #expect(runs.checked?.run.cannot == nil, "\(name): not deadwax stopping answering")
            #expect(runs.checkResult == "Checked 1 album: 1 looks lossy. 1 couldn't be checked - run it again to try it "
                    + "again. Stopped at 2 of 5." + said, "\(name)")
            #expect(runs.checkBehind != nil, "\(name): the answered album leaves the scan behind")
        }
    }

    @Test func aRefusalStopsTheCheckAsItStopsAGet() {
        // App Design's ruling 12: a 403 counts as the album failed, and the run stops after it
        var runs = Self.runs()
        let albums = (0..<3).map { Self.album("Folder \($0)") }
        let said16 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said16)
        _ = runs.nextCheck(allowed: true, online: true)
        let refused = APIFailure.answered(.init(status: 403, method: "POST", path: "/library/audio_check", detail: "Not allowed"))
        let step = AudioCheck.step(failure: refused, admin: false)
        guard case .forbidden = step else { Issue.record("a 403 is a refusal: \(step)"); return }
        runs.finishedCheck(step)
        #expect(runs.checkStopping)
        let said17 = runs.nextCheck(allowed: true, online: true)
        #expect(said17 == .ended(measured: false))
        #expect(runs.checked?.run.tally.failed == 1)
        #expect(runs.checkResult.hasSuffix(
            "Stopped at 1 of 3. It stopped: running it needs Look after the library, which an admin hasn't given you."))
        #expect(LibraryCare.checkStopped(.notAllowed)
                == "It stopped: running it needs Look after the library, which an admin hasn't given you.")
        // the Get's own sentence is unchanged
        #expect(LibraryCare.stopped(.notAllowed, kind: .covers)
                == "It stopped: running it needs Edit albums, which an admin hasn't given you.")
    }

    @Test func oneRunAtATimeAmongTheFour() {
        let albums = [ScanAlbum(path: "a", releaseMbid: "mbid", audioCheck: AudioCheckAlbum(flacs: 1, unchecked: 1))]
        var runs = Self.runs()
        let said18 = runs.start(.covers, albums, allowed: true, online: true)
        #expect(said18)
        #expect(runs.running)
        #expect(!runs.checkOpen(albums, allowed: true, online: true, cannot: false))
        let said19 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(!said19)
        let snapshot = LibraryCare.Snapshot(runs, albums, allowed: true, online: true, checkAllowed: true)
        #expect(!snapshot.checkOpen)
        #expect(runs.keepsScreenOn(visible: true))

        runs = Self.runs()
        let said20 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said20)
        #expect(runs.running)
        #expect(runs.under == nil)
        for kind in BulkTargets.kinds {
            #expect(!runs.startOpen(kind, albums, allowed: true, online: true))
            let said21 = runs.start(kind, albums, allowed: true, online: true)
            #expect(!said21)
        }
        let checking = LibraryCare.Snapshot(runs, albums, allowed: true, online: true, checkAllowed: true)
        #expect(BulkTargets.kinds.allSatisfy { !checking.startOpen($0) })
        #expect(!checking.checkOpen)
        #expect(runs.keepsScreenOn(visible: true))
        #expect(!runs.keepsScreenOn(visible: false))
        #expect(LibraryCare.waiting(behind: AudioCheck.title)
                == "One run at a time - this one can start once Fake FLACs has finished.")
        // idle: each may start, by its own part
        let idle = LibraryCare.Snapshot(Self.runs(), albums, allowed: false, online: true, checkAllowed: true)
        #expect(idle.checkOpen)
        #expect(!idle.startOpen(.covers))
        #expect(idle.checkTargets?.map(\.path) == ["a"])
        #expect(idle.withFlacs == 1)
        #expect(!LibraryCare.Snapshot(Self.runs(), albums, allowed: true, online: true, checkAllowed: false).checkOpen)
        #expect(!LibraryCare.Snapshot(Self.runs(), albums, allowed: true, online: false, checkAllowed: true).checkOpen)
        #expect(LibraryCare.Snapshot(Self.runs(), albums, allowed: true, online: true, checkAllowed: true, cannot: true).checkTargets == nil)
    }

    @Test func anEditFollowsTheRowsOnceTheRunIsOver() {
        var runs = Self.runs()
        let albums = [Self.album("A/B"), Self.album("A/C")]
        let said22 = runs.startCheck(albums, allowed: true, online: true, cannot: false)
        #expect(said22)
        _ = runs.nextCheck(allowed: true, online: true)
        runs.finishedCheck(.answered(Self.answer(flagged: true)))
        // while it runs, nothing moves
        runs.checkedMoved(NeedsLook.FolderChange(from: "A/B", album: ScanAlbum(path: "A/B [Deluxe]"), deleted: false))
        #expect(runs.checking?.run.rows(.flagged).first?.path == "A/B")
        _ = runs.nextCheck(allowed: true, online: true)
        runs.finishedCheck(.answered(Self.answer(flagged: true, unreadable: 1)))
        _ = runs.nextCheck(allowed: true, online: true)
        #expect(runs.checkFound?.rows(.flagged).map(\.path) == ["A/B", "A/C"])
        #expect(AudioCheck.listed(runs.checkFound!) == 2)
        // a rename followed, on every row of the folder; the same folder heard again moves nothing
        runs.checkedMoved(NeedsLook.FolderChange(from: "A/C", album: ScanAlbum(path: "A/C [Japan]"), deleted: false))
        #expect(runs.checkFound?.rows(.flagged).map(\.path) == ["A/B", "A/C [Japan]"])
        #expect(runs.checkFound?.rows(.unreadable).map(\.path) == ["A/C [Japan]"])
        let before = runs
        runs.checkedMoved(NeedsLook.FolderChange(from: "A/B", album: ScanAlbum(path: "A/B"), deleted: false))
        runs.checkedMoved(NeedsLook.FolderChange(from: "A/B", album: nil, deleted: false))
        #expect(runs == before)
        // a delete marked: the row stays, saying so
        runs.checkedMoved(NeedsLook.FolderChange(from: "A/B", album: nil, deleted: true))
        #expect(runs.checkFound?.rows(.flagged).map(\.deleted) == [true, false])
        #expect(NeedsLook.RowMark.deleted.words == "Deleted")
    }

    // MARK: the words

    @Test func theWordsAreDrawnAsWritten() {
        // `.titled` keeps FLACs' own capitals and lowers the small words inside (pinned, not assumed)
        #expect(AudioCheck.label.titled == "Check for Fake FLACs")
        #expect(AudioCheck.title.titled == "Fake FLACs")
        var run = AudioCheck.start(212)
        run.done = 2
        #expect(AudioCheck.checking(run) == "Checking for fake FLACs \u{b7} 3 of 212")
        #expect(AudioCheck.checking(run).titled == "Checking for Fake FLACs \u{b7} 3 of 212")
        #expect(AudioCheck.checkingShort(run).titled == "Checking \u{b7} 3 of 212")
        #expect(AudioCheck.startLabel(count: 212).titled == "Check for Fake FLACs \u{b7} 212")
        #expect(AudioCheck.short(count: 212).titled == "Check \u{b7} 212")
        #expect(AudioCheck.Group.allCases.map(\.title.titled)
                == ["Flagged", "Borderline", "An Odd Song", "Couldn't Be Read", "Couldn't Be Checked"])
        #expect("\(AudioCheck.Group.odd.title) \u{b7} 2".titled == "An Odd Song \u{b7} 2")
        #expect(LibraryCare.runsTitle(bulk: true, audio: true).titled == "Covers, CD Art, Lyrics and Fake FLACs")
        #expect(LibraryCare.runsTitle(bulk: false, audio: true).titled == "Fake FLACs")
        // the row's words (App Design's rulings 2 and 3, and the page's row)
        #expect(AudioCheck.rowLine(count: 212, withFlacs: 300) == "212 albums to check")
        #expect(AudioCheck.rowLine(count: 1, withFlacs: 300) == "1 album to check")
        #expect(AudioCheck.rowLine(count: 0, withFlacs: 300) == "Every album checked")
        #expect(AudioCheck.rowLine(count: 0, withFlacs: 0) == "No FLACs to check")
        #expect(AudioCheck.rowLine(count: nil, withFlacs: 0) == "Checking the library\u{2026}")
        #expect(AudioCheck.short(count: 212) == "Check \u{b7} 212")
        #expect(AudioCheck.startLabel(count: 212) == "Check for fake FLACs \u{b7} 212")
        #expect(AudioCheck.listedLine(12) == "12 albums listed")
        #expect(AudioCheck.listedLine(1) == "1 album listed")
        #expect(AudioCheck.cannotLead == "This server can't check FLAC files.")
        #expect(AudioCheck.cannotRest(missing: "numpy", detail: false) == "Tell whoever runs deadwax.")
        #expect(AudioCheck.cannotRest(missing: "numpy", detail: true) == "deadwax is running without numpy - the image has it.")
        #expect(LibraryCare.stopLabel(done: 2, total: 212, stopping: false) == "Stop after this album \u{b7} 3 of 212")
    }

    @Test func nothingSaysAFileIsGenuine() {
        var said: [String] = [AudioCheck.label, AudioCheck.title, AudioCheck.away, AudioCheck.callFailed, AudioCheck.cannotLead,
                              LibraryCare.runsTitle(bulk: true, audio: true), LibraryCare.checkStopped(.background) ?? ""]
        said += AudioCheck.Group.allCases.map(\.title)
        for count in [0, 1, 212] {
            said.append(AudioCheck.planWords(count: count, typed: "", withFlacs: count))
            said.append(AudioCheck.rowLine(count: count, withFlacs: count))
            said.append(AudioCheck.statusFact(count: count))
            said.append(AudioCheck.listedLine(count))
        }
        for detail in [false, true] { said.append(AudioCheck.cannotWords(missing: "numpy, soundfile", detail: detail)) }
        for answered in 0...2 {
            for failed in 0...1 {
                var run = AudioCheck.start(3)
                run.done = answered + failed
                run.answered = answered
                run.tally.failed = failed
                said.append(AudioCheck.summary(run))
                said.append(LibraryCare.statusRun(done: run.done, total: run.total))
                said.append(AudioCheck.checking(run))
            }
        }
        for words in said {
            #expect(!words.lowercased().contains("genuine"), "\(words)")
            #expect(!words.lowercased().contains("authentic"), "\(words)")
        }
        #expect(said.contains("Checked 2 albums: nothing found. Stopped at 2 of 3."))
    }

    @Test func theStatusBarSaysTheCheckOnlyWhileNoGetRuns() {
        let counts: [BulkTargets.Kind: Int?] = [.covers: 3, .disc: 4, .lyrics: 5]
        let idle = LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true, counts: counts, under: nil,
                                      check: (shown: true, count: 212))
        #expect(idle.leading == ["300 album folders", "3 without a cover", "4 without CD art", "5 without lyrics", "212 to check"])
        #expect(AudioCheck.statusFact(count: 1) == "1 to check")
        // (the fix round) with Narrow to typed, the check's fact is left out: the bar fits the smallest window
        let narrowed = LibraryCare.status(folders: 300, inScope: 30, typed: "björk", loaded: true, counts: counts, under: nil,
                                          check: (shown: true, count: 21))
        #expect(narrowed.leading == ["30 of 300 album folders", "3 without a cover", "4 without CD art", "5 without lyrics"])
        #expect(idle.trailing.isEmpty)
        let hidden = LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true, counts: counts, under: nil,
                                        check: (shown: false, count: 212))
        #expect(!hidden.leading.contains("212 to check"))
        var runs = Self.runs()
        let albums = [ScanAlbum(path: "a", releaseMbid: "mbid")]
        let said23 = runs.start(.covers, albums, allowed: true, online: true)
        #expect(said23)
        let getting = LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true, counts: counts, under: runs.under,
                                         check: (shown: true, count: 212))
        #expect(!getting.leading.contains("212 to check"))
        #expect(getting.trailing == ["Run: 1 of 1"])
        var run = AudioCheck.start(212)
        run.done = 13
        let checking = LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true, counts: counts, under: nil,
                                          check: (shown: true, count: 212), checkRun: run)
        #expect(!checking.leading.contains("212 to check"))
        // (the fix round) a Get's own form, "Check:" withdrawn
        #expect(checking.trailing == ["Run: 14 of 212"])
        // while the scan isn't one to trust, Checking the library… once
        let unsure = LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true,
                                        counts: [.covers: nil, .disc: nil, .lyrics: nil], under: nil, check: (shown: true, count: nil))
        #expect(unsure.leading == ["300 album folders", LibraryCare.checking])
        // (the fix round) and nothing of the check's while only its count isn't known: the row says Checking the library…
        let counting = LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true, counts: counts, under: nil,
                                          check: (shown: true, count: nil))
        #expect(counting.leading == ["300 album folders", "3 without a cover", "4 without CD art", "5 without lyrics"])
        // the Gets' bar as it was, with no check
        #expect(LibraryCare.status(folders: 300, inScope: 300, typed: "", loaded: true, counts: counts, under: nil).leading
                == ["300 album folders", "3 without a cover", "4 without CD art", "5 without lyrics"])
    }

    // MARK: the Mac

    @Test func editAlbumIsPushedOverLibraryCareSoBackReturnsToIt() {
        // App Design's ruling 10: an edit opened from Library care's fake FLAC list is pushed, so Back is the box again
        let care: [MacSidebar.Page] = [.manage(.care)]
        #expect(MacSidebar.editMove(care, returns: true) == .open)
        #expect(MacSidebar.editMove([.manage(.care), .under(.care)], returns: true) == .open)
        #expect(MacSidebar.editMove([], returns: true) == .open)
        // opened from anywhere else, as Manage's row puts it: in the place of another Manage page
        #expect(MacSidebar.editMove(care, returns: false) == .become)
        #expect(MacSidebar.editMove(care, returns: false) == MacSidebar.managingMove(care, .edit))
        #expect(MacSidebar.editMove([.manage(.edit)], returns: false) == .stay)
        #expect(MacSidebar.editMove([], returns: false) == .open)
    }
}
