import Foundation
import Testing
@testable import DeadwaxCore

/// Albums' Format, Quality and Size (notes/ios.md "Albums' Format, Quality and Size (12 Dec)"; App Design's ruling of
/// 12 Dec on deadwax-plans/mac-album-files-start-note.md): the answer read leniently, the version gate, each cell's words
/// and marks, the pointer and VoiceOver, the Mac-only orders, and what's kept per scope and when it asks.
@Suite struct AlbumFilesColumnsTests {
    static func kind(_ suffix: String, _ bits: Int? = nil, _ rate: Int? = nil, kbps: Int? = nil,
                     songs: Int = 1) -> AlbumFileKind {
        AlbumFileKind(suffix: suffix, bitDepth: bits, samplingRate: rate, bitRate: kbps, songs: songs)
    }

    static func entry(_ kinds: AlbumFileKind..., size: Int64? = nil) -> AlbumFilesEntry {
        AlbumFilesEntry(kinds: kinds, size: size, songs: kinds.reduce(0) { $0 + $1.songs })
    }

    static let cd = kind("flac", 16, 44_100, kbps: 912, songs: 9)
    static let hiRes = kind("flac", 24, 96_000, kbps: 2_800, songs: 2)
    static let mp3 = kind("mp3", nil, 44_100, kbps: 245, songs: 3)

    static func cells(_ entry: AlbumFilesEntry?) -> [String] {
        [AlbumFilesWords.format(entry).words, AlbumFilesWords.quality(entry).words, AlbumFilesWords.size(entry)]
    }

    // MARK: the answer

    @Test func theAnswerIsReadFromTheServersOwnShapesLeniently() throws {
        let json = #"""
        {"albums": {
          "a": {"kinds": [{"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 912, "songs": 2}],
                "size": 312000000, "songs": 2},
          "b": {"kinds": [{"suffix": "m4a", "bitDepth": 16, "samplingRate": 44100, "bitRate": 259, "songs": 2},
                          {"suffix": 3, "songs": 1}, {"suffix": "mp3", "bitRate": "x", "songs": 1},
                          {"suffix": "ogg"}], "songs": 3, "new": true},
          "c": "not an album", "d": {"kinds": "none"}
        }, "later": 1}
        """#
        let answer = try JSONDecoder().decode(AlbumFilesAnswer.self, from: Data(json.utf8))
        #expect(Set(answer.albums.keys) == ["a", "b", "d"], "an album that isn't an object left out")
        #expect(answer.albums["a"] == Self.entry(Self.kind("flac", 16, 44_100, kbps: 912, songs: 2), size: 312_000_000))
        // a kind that doesn't read (a suffix not a string, a bit rate not a number, no songs) left out, the rest kept;
        // no size; an unknown key ignored
        #expect(answer.albums["b"]?.kinds == [Self.kind("m4a", 16, 44_100, kbps: 259, songs: 2)])
        #expect(answer.albums["b"]?.size == nil && answer.albums["b"]?.songs == 3)
        #expect(answer.albums["d"]?.kinds == [] && answer.albums["d"]?.songs == 0 && Self.cells(answer.albums["d"]) == ["", "", ""])
        #expect(try JSONDecoder().decode(AlbumFilesAnswer.self, from: Data("{}".utf8)).albums.isEmpty)
    }

    // MARK: the gate

    @Test func offeredFromDeadwax307AsMeSaysItsVersion() {
        for (version, offered) in [("3.0.6", false), ("3.0.7", true), ("3.0.10", true), ("3.1.0", true), ("4.0.0", true),
                                   ("3.0.7-player.2", true), ("3.0.6-player.9", false), ("3.0", false), ("x", false),
                                   ("", false), ("3.0.7.1", false), ("3.0.x", false), (" 3.0.7", false),
                                   ("+3.0.7", false), ("3..7", false), ("2.99.99", false), ("10.0.0", true)] as [(String, Bool)] {
            #expect(AlbumFilesWords.offered(version: version) == offered, "\(version)")
        }
        #expect(!AlbumFilesWords.offered(version: nil))
    }

    // MARK: the words

    @Test func oneKindReadsPlainly() {
        let album = Self.entry(Self.cd, size: 312_000_000)
        #expect(Self.cells(album) == ["FLAC", "16/44.1", "312 MB"])
        #expect(AlbumFilesWords.format(album) == AlbumFilesWords.Cell(words: "FLAC", spoken: "FLAC", help: ""))
        #expect(AlbumFilesWords.quality(album) == AlbumFilesWords.Cell(words: "16/44.1", spoken: "16-bit, 44.1 kHz", help: ""))
    }

    @Test func eachColumnMarksItsOwnWords() {
        // two qualities of one format: Format plain, Quality marked; the pointer lists both kinds on either cell
        let twoQualities = Self.entry(Self.cd, Self.hiRes, size: 1_400_000_000)
        #expect(Self.cells(twoQualities) == ["FLAC", "16/44.1 +1", "1.4 GB"])
        let both = "FLAC 16/44.1 · 9 songs\nFLAC 24/96 · 2 songs"
        #expect(AlbumFilesWords.format(twoQualities) == AlbumFilesWords.Cell(words: "FLAC", spoken: "FLAC", help: both))
        #expect(AlbumFilesWords.quality(twoQualities)
                == AlbumFilesWords.Cell(words: "16/44.1 +1", spoken: "16-bit, 44.1 kHz, and 1 more", help: both))
        // two formats: both marked
        let twoFormats = Self.entry(Self.cd, Self.mp3)
        #expect(Self.cells(twoFormats) == ["FLAC +1", "16/44.1 +1", ""])
        #expect(AlbumFilesWords.format(twoFormats).spoken == "FLAC, and 1 more")
        #expect(AlbumFilesWords.format(twoFormats).help == "FLAC 16/44.1 · 9 songs\nMP3 245 kbps · 3 songs")
        // three formats, four qualities: "+2" and "+3"; a word shared by two kinds counted once
        let many = Self.entry(Self.cd, Self.hiRes, Self.mp3, Self.kind("ogg", nil, 44_100, kbps: 245),
                              Self.kind("flac", 16, 48_000, kbps: 900))
        #expect(Self.cells(many) == ["FLAC +2", "16/44.1 +3", ""])
        #expect(AlbumFilesWords.quality(many).spoken == "16-bit, 44.1 kHz, and 3 more")
        #expect(AlbumFilesWords.format(many).help.split(separator: "\n").count == 5)
        // the first kind is the answer's (most songs first), and a kind with no suffix is skipped
        #expect(Self.cells(Self.entry(Self.kind("", 24, 96_000), Self.mp3)) == ["MP3", "245 kbps", ""])
        // two kinds that read alike: nothing marked, nothing under the pointer
        let alike = Self.entry(Self.kind("mp3", nil, 44_100, kbps: 320), Self.kind("mp3", nil, 48_000, kbps: 320))
        #expect(Self.cells(alike) == ["MP3", "320 kbps", ""] && AlbumFilesWords.quality(alike).help.isEmpty)
        // a kind of one song
        let one = Self.entry(Self.kind("flac", 16, 44_100), Self.kind("mp3", nil, nil, kbps: 128))
        #expect(AlbumFilesWords.format(one).help == "FLAC 16/44.1 · 1 song\nMP3 128 kbps · 1 song")
    }

    @Test func anMP4IsALACOrAACByItsBitRateElseItsSuffix() {
        // the same depth and rate: told apart by the bit rate alone (Album info's 400)
        let alac = Self.entry(Self.kind("m4a", 16, 44_100, kbps: 850))
        let aac = Self.entry(Self.kind("m4a", 16, 44_100, kbps: 259))
        #expect(Self.cells(alac) == ["ALAC", "16/44.1", ""])
        #expect(Self.cells(aac) == ["AAC", "259 kbps", ""], "a tag reader's 16 bits never said for an AAC")
        #expect(Self.cells(Self.entry(Self.kind("m4a", 16, 44_100, kbps: 400))) == ["AAC", "400 kbps", ""])
        #expect(Self.cells(Self.entry(Self.kind("m4a", 16, 44_100, kbps: 401))) == ["ALAC", "16/44.1", ""])
        // no bit rate: its suffix, and Quality blank - never a depth claimed for what may be lossy
        #expect(Self.cells(Self.entry(Self.kind("m4a", 16, 44_100))) == ["M4A", "", ""])
        #expect(Self.cells(Self.entry(Self.kind("MP4", 24, 48_000))) == ["MP4", "", ""])
        // a lossless format's bit rate ignored: its depth and rate, or nothing
        #expect(Self.cells(Self.entry(Self.kind("flac", nil, nil, kbps: 912))) == ["FLAC", "", ""])
        #expect(Self.cells(Self.entry(Self.kind("flac", 24, nil, kbps: 912))) == ["FLAC", "24-bit", ""])
        #expect(Self.cells(Self.entry(Self.kind("wav", nil, 96_000, kbps: 4_608))) == ["WAV", "96 kHz", ""])
        // a lossy one's depth ignored (WMA says 16 bits too); "1,411 kbps" grouped
        #expect(Self.cells(Self.entry(Self.kind("wma", 16, 44_100, kbps: 1_411))) == ["WMA", "1,411 kbps", ""])
        #expect(AlbumFilesWords.quality(Self.entry(Self.kind("wma", 16, 44_100, kbps: 128))).spoken == "128 kbps")
    }

    @Test func qualityIsTheSongsRuleAndItsVoice() {
        // the songs' cells and the albums' are one rule: the same facts, the same words
        for (bits, rate, kbps) in [(24, 96_000, 2_800), (16, 44_100, 900), (24, 0, 0), (0, 88_200, 0), (0, 0, 0)] {
            let song = Song(id: "s", suffix: "flac", bitRate: kbps, samplingRate: rate, bitDepth: bits)
            let kind = Self.kind("flac", bits, rate, kbps: kbps)
            #expect(MacColumnFacts.quality(song, alac: false) == AlbumFilesWords.quality(Self.entry(kind)).words)
            #expect(MacColumnFacts.quality(song, alac: false, spoken: true)
                    == AlbumFilesWords.quality(Self.entry(kind)).spoken)
        }
        let hiRes = Song(id: "s", suffix: "flac", bitRate: 4_600, samplingRate: 176_400, bitDepth: 24)
        #expect(MacColumnFacts.quality(hiRes, alac: false) == "24/176.4")
        #expect(MacColumnFacts.quality(hiRes, alac: false, spoken: true) == "24-bit, 176.4 kHz")
        let mp3 = Song(id: "s", suffix: "mp3", bitRate: 320, samplingRate: 44_100, bitDepth: 16)
        #expect(MacColumnFacts.quality(mp3, alac: false, spoken: true) == "320 kbps")
    }

    @Test func blankForNothingKeptNoneNamedAndNoSize() {
        #expect(Self.cells(nil) == ["", "", ""])
        #expect(AlbumFilesWords.format(nil) == AlbumFilesWords.Cell(words: "", spoken: "", help: ""))
        #expect(Self.cells(Self.entry(size: 0)) == ["", "", ""])
        #expect(AlbumFilesWords.size(Self.entry(Self.cd, size: -4)).isEmpty)
        #expect(AlbumFilesWords.size(Self.entry(Self.cd, size: 1)) == "1 MB")
    }

    // MARK: the orders

    @Test func theFilesColumnsSortAsMacOnlyOrdersMissingLastBothWays() {
        let albums = ["cd", "hi", "mp3", "none", "aac", "m4a", "v0", "hi192", "wav"].map { IndexAlbum(id: $0, name: $0) }
        let files: [String: AlbumFilesEntry] = [
            "cd": Self.entry(Self.cd, size: 300), "hi": Self.entry(Self.hiRes, Self.cd, size: 900),
            "mp3": Self.entry(Self.kind("mp3", nil, 44_100, kbps: 320), size: 100),
            "aac": Self.entry(Self.kind("m4a", 16, 44_100, kbps: 256), size: 120),
            "m4a": Self.entry(Self.kind("m4a", 16, 44_100)), "v0": Self.entry(Self.mp3, size: 80),
            "hi192": Self.entry(Self.kind("flac", 24, 192_000), size: 2_000), "wav": Self.entry(Self.kind("wav", 16, 48_000)),
        ]
        func ids(_ key: String, _ direction: MacColumns.Direction, _ files: [String: AlbumFilesEntry]? = files) -> [String] {
            MacListOrders.Albums.sorted(albums, found: Array(albums.indices), by: MacColumns.Sorted(key: key, direction: direction),
                                        files: files).map { albums[$0].id }
        }
        // Format A to Z by its word (no mark), "none" last both ways, ties in the list's order
        #expect(ids("format", .ascending) == ["aac", "cd", "hi", "hi192", "m4a", "mp3", "v0", "wav", "none"])
        #expect(ids("format", .descending) == ["wav", "mp3", "v0", "m4a", "cd", "hi", "hi192", "aac", "none"])
        // Quality: lossless above lossy, lossless by depth then rate, lossy by bit rate - M4A's blank and none last
        #expect(ids("quality", .descending) == ["hi192", "hi", "wav", "cd", "mp3", "aac", "v0", "none", "m4a"])
        #expect(ids("quality", .ascending) == ["v0", "aac", "mp3", "cd", "wav", "hi", "hi192", "none", "m4a"])
        // Size: bytes, none last both ways
        #expect(ids("size", .descending) == ["hi192", "hi", "cd", "aac", "mp3", "v0", "none", "m4a", "wav"])
        #expect(ids("size", .ascending) == ["v0", "mp3", "aac", "cd", "hi", "hi192", "none", "m4a", "wav"])
        // nothing kept yet: every fact missing - the shared order kept
        #expect(ids("size", .descending, nil) == albums.map(\.id))
        // their words and first orders: A to Z, Highest First (lowest up), Largest First
        let kinds = MacListOrders.Albums.kinds
        #expect(MacColumns.words(kinds["quality"]!, .descending) == "Highest First")
        #expect(MacColumns.words(kinds["quality"]!, .ascending) == "Lowest First")
        #expect(MacListOrders.first(kinds["quality"]!) == .descending && MacListOrders.first(kinds["format"]!) == .ascending)
        #expect(MacListOrders.first(kinds["size"]!) == .descending && MacColumns.words(kinds["size"]!, .descending) == "Largest First")
        #expect(MacListOrders.foot("Quality", kinds["quality"]!, .descending) == "Quality, Highest First")
        #expect("Highest First".titled == "Highest First" && "Lowest First".titled == "Lowest First")
        // none joins the pop-up; kept, and read back only while the server offers them
        for key in ["format", "quality", "size"] {
            #expect(MacListOrders.Albums.named(MacColumns.Sorted(key: key, direction: .ascending)) == nil)
            #expect(MacListOrders.Albums.mac("\(key):descending") == MacColumns.Sorted(key: key, direction: .descending))
            #expect(MacListOrders.Albums.mac("\(key):descending", files: false) == nil)
        }
        #expect(MacListOrders.Albums.mac("plays:descending", files: false) == MacColumns.Sorted(key: "plays", direction: .descending))
    }

    // MARK: what's kept, and when it asks

    static let notFound = APIFailure.answered(APIFailure.Answer(status: 404, method: "GET", path: "/deadwax/navidrome/album_files",
                                                                detail: "Not Found"))
    static func failure(_ status: Int, _ detail: String? = nil) -> APIFailure {
        APIFailure.answered(APIFailure.Answer(status: status, method: "GET", path: "/deadwax/navidrome/album_files",
                                              detail: detail))
    }

    static func answer(_ albums: [String: AlbumFilesEntry]) -> Result<DeadwaxClient.Fetched<AlbumFilesAnswer>, any Error> {
        .success(.fresh(AlbumFilesAnswer(albums: albums), etag: "W/\"\(albums.count)\""))
    }

    @Test func askedOncePerScopeAndGenerationWithTheETag() {
        var state = AlbumFilesState(person: 3)
        let v = "3.0.7"
        #expect(state.wants("store", generation: 1, version: v, person: 3))
        #expect(!state.wants("store", generation: 1, version: "3.0.6", person: 3), "not offered")
        #expect(!state.wants("store", generation: 1, version: v, person: 4), "another person's")
        #expect(state.asking("store") == nil, "the first ask sends no ETag")
        #expect(!state.wants("store", generation: 1, version: v, person: 3), "never while one is out")
        #expect(!state.wants("store", generation: 2, version: v, person: 3))
        #expect(state.wants("yours", generation: 1, version: v, person: 3), "each scope its own")
        #expect(state.albums("store", person: 3) == nil, "blank while nothing is kept")
        state.ended("store", generation: 1, Self.answer(["a": Self.entry(Self.cd)]), version: v, person: 3)
        #expect(state.albums("store", person: 3) == ["a": Self.entry(Self.cd)] && state.serial("store") == 1)
        #expect(state.albums("store", person: 4) == nil && state.albums("yours", person: 3) == nil)
        #expect(!state.wants("store", generation: 1, version: v, person: 3), "asked at that generation")
        // the next generation: asked again with its ETag; the answer kept stays drawn meanwhile; a 304 changes nothing
        #expect(state.wants("store", generation: 2, version: v, person: 3))
        #expect(state.asking("store") == "W/\"1\"")
        #expect(state.albums("store", person: 3) == ["a": Self.entry(Self.cd)])
        state.ended("store", generation: 2, .success(.unchanged), version: v, person: 3)
        #expect(state.serial("store") == 1 && state.albums("store", person: 3) == ["a": Self.entry(Self.cd)])
        #expect(!state.wants("store", generation: 2, version: v, person: 3))
        // another person (MacAlbumFiles starts afresh for them): nothing kept, and the last one's answer, landing late,
        // dropped
        var next = AlbumFilesState(person: 4)
        next.ended("store", generation: 2, Self.answer(["b": Self.entry(Self.mp3)]), version: v, person: 3)
        #expect(next == AlbumFilesState(person: 4) && next.albums("store", person: 4) == nil)
        #expect(next.wants("store", generation: 2, version: v, person: 4))
    }

    @Test func aFailureNeverLoopsAndKeepsTheLastAnswer() {
        var state = AlbumFilesState(person: 1)
        _ = state.asking("store")
        state.ended("store", generation: 1, Self.answer(["a": Self.entry(Self.cd)]), version: "3.0.7", person: 1)
        for failure in [Self.failure(502, "Navidrome isn't answering"), Self.failure(401), Self.failure(503),
                        APIFailure.other("no answer")] {
            #expect(state.wants("store", generation: 2, version: "3.0.7", person: 1))
            _ = state.asking("store")
            state.ended("store", generation: 2, .failure(failure), version: "3.0.7", person: 1)
            #expect(!state.wants("store", generation: 2, version: "3.0.7", person: 1), "not again at that generation")
            #expect(state.wants("store", generation: 3, version: "3.0.7", person: 1), "the next trigger asks")
            #expect(state.albums("store", person: 1) == ["a": Self.entry(Self.cd)] && state.serial("store") == 1)
            state = AlbumFilesState(person: 1)
            _ = state.asking("store")
            state.ended("store", generation: 1, Self.answer(["a": Self.entry(Self.cd)]), version: "3.0.7", person: 1)
        }
        // cancelled: as if never asked
        _ = state.asking("store")
        state.ended("store", generation: 2, .failure(CancellationError()), version: "3.0.7", person: 1)
        #expect(state.wants("store", generation: 2, version: "3.0.7", person: 1))
    }

    @Test func anOlderDeadwaxsFourOhFourAndATooBigLibraryStopTheAsks() {
        var state = AlbumFilesState(person: 1)
        _ = state.asking("store")
        state.ended("store", generation: 1, .failure(Self.notFound), version: "3.0.7", person: 1)
        #expect(!state.offered(version: "3.0.7") && state.older == "3.0.7", "rolled back under a kept /me")
        #expect(!state.wants("yours", generation: 1, version: "3.0.7", person: 1), "every scope")
        #expect(state.offered(version: "3.0.8"), "offered again once /me says another version")
        // Navidrome's own 404 has words of its own (code 70's, src/api/navidrome_endpoint.py SUBSONIC_ERRORS -
        // test_ios_mac_album_files.py holds them to the server's): not an older deadwax
        var navidrome = AlbumFilesState(person: 1)
        _ = navidrome.asking("store")
        navidrome.ended("store", generation: 1, .failure(Self.failure(404, "Navidrome has nothing by that id")),
                        version: "3.0.7", person: 1)
        #expect(navidrome.offered(version: "3.0.7") && navidrome.wants("store", generation: 2, version: "3.0.7", person: 1))
        // a library past the Shuffle's most: that scope asked no more, the other still
        var big = AlbumFilesState(person: 1)
        _ = big.asking("store")
        big.ended("store", generation: 1, .failure(Self.failure(413, "too many songs")), version: "3.0.7", person: 1)
        #expect(!big.wants("store", generation: 2, version: "3.0.7", person: 1))
        #expect(big.wants("yours", generation: 2, version: "3.0.7", person: 1) && big.offered(version: "3.0.7"))
    }
}
