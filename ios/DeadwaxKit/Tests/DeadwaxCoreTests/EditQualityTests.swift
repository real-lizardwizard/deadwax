import Foundation
import Testing
@testable import DeadwaxCore

/// Quality in the album editor (notes/ios.md "Quality in the album editor (15 Dec)"; deadwax-plans/
/// edit-quality-start-note.md, ruled 14 Dec): the files Edit album reads from the disk (/library/tracks) said in the
/// Albums column's words (AlbumFilesWords) - each Tags row's Quality, the header's kinds - over the route's own answers
/// (Fixtures/albuminfo/files.json) and files made by hand; the files summed up as src/album_files.py sums an album's
/// songs (test_album_files.py's cases); the header's line, the scan's formats in capitals; a row's VoiceOver words.
@Suite struct EditQualityTests {
    static func file(_ format: String, _ bits: Double? = nil, _ rate: Double? = nil, bps: Double? = nil,
                     codec: String = "", size: Double = 0) -> AlbumFile {
        AlbumFile(filename: "x.\(format)", format: format, size: size, bitrate: bps, sampleRate: rate,
                  bitsPerSample: bits, codec: codec)
    }

    /// A file's Format and Quality, as Albums would say its kind.
    static func words(_ file: AlbumFile) -> [String] {
        let kind = AlbumFilesWords.kind(file)
        return [AlbumFilesWords.format(kind), AlbumFilesWords.quality(kind)]
    }

    static func cell(_ words: String, _ spoken: String, _ help: String) -> AlbumFilesWords.Cell {
        AlbumFilesWords.Cell(words: words, spoken: spoken, help: help)
    }

    static func kind(_ suffix: String, _ bits: Int? = nil, _ rate: Int? = nil, kbps: Int? = nil,
                     songs: Int = 1) -> AlbumFileKind {
        AlbumFilesColumnsTests.kind(suffix, bits, rate, kbps: kbps, songs: songs)
    }

    /// The kinds as "suffix depth rate kbps songs", for comparing a whole list.
    static func kinds(_ files: [AlbumFile]) -> [String] {
        AlbumFilesWords.entry(files).kinds.map { (kind: AlbumFileKind) -> String in
            [kind.suffix, kind.bitDepth.map(String.init) ?? "-", kind.samplingRate.map(String.init) ?? "-",
             kind.bitRate.map(String.init) ?? "-", String(kind.songs)].joined(separator: " ")
        }
    }

    static let cd = file("flac", 16, 44_100, bps: 912_000)
    static let mp3 = file("mp3", nil, 44_100, bps: 320_000, codec: "MP3")

    // MARK: a file's kind

    @Test func theRoutesOwnAnswersReadAsAlbumsSaysThem() throws {
        // a FLAC of length 0 sends no bit rate; its depth and rate are its quality
        #expect(try AlbumInfoTests.files("flac").map(Self.words) == Array(repeating: ["FLAC", "16/44.1"], count: 3))
        #expect(try AlbumInfoTests.files("mp3").map(Self.words) == [["MP3", "128 kbps"]])
        // mp4a.40.2 that says 16 bits, 8 kHz and 359 bits a second: AAC by its codec - lossless by format, never by a
        // depth - and its bit rate under 1 kbps none: never "16/8", never "0 kbps"
        let m4a = try #require(AlbumInfoTests.files("m4a").first)
        #expect(Self.words(m4a) == ["AAC", ""])
        #expect(AlbumFilesWords.kind(m4a) == Self.kind("aac", 16, 8_000))
        #expect(try AlbumInfoTests.files("deadwax-m4a").map(Self.words) == [["AAC", ""]])
        #expect(try AlbumInfoTests.files("deadwax-flac").map(Self.words) == Array(repeating: ["FLAC", "16/44.1"], count: 3))
    }

    @Test func filesMadeByHand() {
        // an MP4's codec says which: ALAC, and AAC (mp4a.40.*) whatever its bit rate
        #expect(Self.words(Self.file("m4a", 24, 96_000, bps: 2_300_000, codec: "alac")) == ["ALAC", "24/96"])
        #expect(Self.words(Self.file("m4a", 16, 44_100, bps: 256_000, codec: "mp4a.40.2")) == ["AAC", "256 kbps"])
        #expect(Self.words(Self.file("m4a", 16, 44_100, bps: 900_000, codec: "mp4a.40.2")) == ["AAC", "900 kbps"])
        // a codec naming neither: Albums' 400 kbps - ALAC over it, AAC under it, the suffix with no bit rate
        #expect(Self.words(Self.file("m4a", 16, 44_100, bps: 900_000)) == ["ALAC", "16/44.1"])
        #expect(Self.words(Self.file("m4a", 16, 44_100, bps: 256_000, codec: "mp4a")) == ["AAC", "256 kbps"])
        #expect(Self.words(Self.file("m4a", 16, 44_100)) == ["M4A", ""])
        // bits a second over 1000, rounded: a VBR MP3's figure
        #expect(Self.words(Self.file("mp3", nil, 44_100, bps: 245_499)) == ["MP3", "245 kbps"])
        #expect(Self.words(Self.file("mp3", nil, 44_100, bps: 245_500)) == ["MP3", "246 kbps"])
        #expect(Self.words(Self.file("wav", 24, 48_000, bps: 2_304_000)) == ["WAV", "24/48"])
        #expect(Self.words(Self.file("aiff", 24, 192_000)) == ["AIFF", "24/192"])
        // a rate alone, a depth alone
        #expect(Self.words(Self.file("flac", nil, 96_000)) == ["FLAC", "96 kHz"])
        #expect(Self.words(Self.file("flac", 24)) == ["FLAC", "24-bit"])
        // a FLAC's bit rate (its size over its length) never said
        #expect(Self.words(Self.file("flac", nil, nil, bps: 1_411_000)) == ["FLAC", ""])
        // the suffix trimmed and in capitals
        #expect(Self.words(Self.file(" FLAC ", 16, 44_100)) == ["FLAC", "16/44.1"])
        // nothing known, or nothing that is a number above zero: blank, never "0"
        #expect(Self.words(AlbumFile()) == ["", ""])
        #expect(AlbumFilesWords.kind(Self.file("mp3", 0, -44_100, bps: .nan)) == Self.kind("mp3"))
        #expect(AlbumFilesWords.kind(Self.file("mp3", .infinity, 1e30, bps: 400)) == Self.kind("mp3"))
    }

    // MARK: a Tags row's cell

    @Test func aRowNamesItsFormatOnlyInAFolderOfMixedFormats() throws {
        #expect(AlbumFilesWords.song(Self.cd, mixed: false) == Self.cell("16/44.1", "16-bit, 44.1 kHz", "FLAC 16/44.1"))
        #expect(AlbumFilesWords.song(Self.mp3, mixed: false) == Self.cell("320 kbps", "320 kbps", "MP3 320 kbps"))
        #expect(AlbumFilesWords.song(Self.cd, mixed: true)
                == Self.cell("FLAC 16/44.1", "FLAC, 16-bit, 44.1 kHz", "FLAC 16/44.1"))
        #expect(AlbumFilesWords.song(Self.mp3, mixed: true) == Self.cell("MP3 320 kbps", "MP3, 320 kbps", "MP3 320 kbps"))
        // an AAC with no bit rate: blank in a folder of its own, its format in a mixed one; the pointer its format
        let aac = try #require(AlbumInfoTests.files("m4a").first)
        #expect(AlbumFilesWords.song(aac, mixed: false) == Self.cell("", "", "AAC"))
        #expect(AlbumFilesWords.song(aac, mixed: true) == Self.cell("AAC", "AAC", "AAC"))
        #expect(AlbumFilesWords.song(AlbumFile(), mixed: true) == Self.cell("", "", ""))
        // mixed: more than one format's word - two qualities of FLAC aren't, ALAC and AAC in .m4a files are
        #expect(AlbumFilesWords.mixed([Self.cd, Self.mp3]))
        #expect(!AlbumFilesWords.mixed([Self.cd, Self.file("flac", 24, 96_000)]))
        #expect(!AlbumFilesWords.mixed([]) && !AlbumFilesWords.mixed([Self.cd]) && !AlbumFilesWords.mixed([Self.cd, AlbumFile()]))
        #expect(AlbumFilesWords.mixed([Self.file("m4a", 16, 44_100, codec: "alac"),
                                       Self.file("m4a", 16, 44_100, bps: 256_000, codec: "mp4a.40.2")]))
    }

    @Test func aRowsVoiceSaysItsQualityBeforeItsLength() {
        let row = "Track 3, Shoot to Thrill"
        let quality = AlbumFilesWords.song(Self.cd, mixed: false).spoken
        #expect(EditAlbumPage.Words.tagRow(row, quality: quality, length: "5:17", ticked: true)
                == "Track 3, Shoot to Thrill, 16-bit, 44.1 kHz, 5:17, checked")
        #expect(EditAlbumPage.Words.tagRow(row, quality: AlbumFilesWords.song(Self.mp3, mixed: true).spoken, length: "5:17",
                                           ticked: false) == "Track 3, Shoot to Thrill, MP3, 320 kbps, 5:17")
        // none known: the row as it was
        #expect(EditAlbumPage.Words.tagRow(row, quality: "", length: "5:17", ticked: false) == "Track 3, Shoot to Thrill, 5:17")
    }

    // MARK: the files summed up (src/album_files.py, test_album_files.py's cases)

    @Test func oneKindItsMeanAndItsSize() {
        let three = [30_000_000.0, 31_000_000, 29_500_000].map { Self.file("flac", 16, 44_100, bps: 950_000, size: $0) }
        #expect(AlbumFilesWords.entry(three)
                == AlbumFilesColumnsTests.entry(Self.kind("flac", 16, 44_100, kbps: 950, songs: 3), size: 90_500_000))
        // a kind with a depth carries its mean too: 1000.5 a half up
        #expect(Self.kinds([Self.file("flac", 16, 44_100, bps: 901_000), Self.file("flac", 16, 44_100, bps: 1_100_000)])
                == ["flac 16 44100 1001 2"])
        // none saying a bit rate: none
        #expect(Self.kinds([Self.file("flac", 16, 44_100), Self.file("flac", 16, 44_100, bps: 0)]) == ["flac 16 44100 - 2"])
        #expect(AlbumFilesWords.entry([]) == AlbumFilesEntry(kinds: [], size: nil, songs: 0))
    }

    @Test func theMeanIsOfThoseThatSayOneAHalfGoingUp() {
        func mean(_ kbps: [Double?]) -> [String] {
            Self.kinds(kbps.map { Self.file("mp3", nil, 44_100, bps: $0.map { $0 * 1000 }) })
        }
        #expect(mean([245, 260]) == ["mp3 - 44100 253 2"])
        #expect(mean([250, 251]) == ["mp3 - 44100 251 2"])
        #expect(mean([250, 250, 251]) == ["mp3 - 44100 250 3"])
        // a VBR album: one kind
        #expect(mean([245, 251, 238, 260, 243]) == ["mp3 - 44100 247 5"])
        #expect(mean([320, nil, 0, 192]) == ["mp3 - 44100 256 4"])
        #expect(mean([nil, 0]) == ["mp3 - 44100 - 2"])
    }

    @Test func kindsComeMostSongsFirstThenBySuffixDepthAndRate() {
        #expect(Self.kinds([Self.file("flac", 24, 96_000), Self.cd, Self.cd, Self.cd])
                == ["flac 16 44100 912 3", "flac 24 96000 - 1"])
        let tie = [Self.file("flac", 16, 44_100), Self.file("flac", 16, 48_000), Self.file("flac", 24, 44_100),
                   Self.file("flac", 24, 96_000), Self.file("m4a", nil, 44_100, bps: 256_000),
                   Self.file("wav", 16, 44_100), Self.file("mp3", nil, 48_000, bps: 192_000),
                   Self.file("mp3", nil, 44_100, bps: 192_000)]
        let order = ["flac 24 96000 - 1", "flac 24 44100 - 1", "flac 16 48000 - 1", "flac 16 44100 - 1",
                     "m4a - 44100 256 1", "mp3 - 48000 192 1", "mp3 - 44100 192 1", "wav 16 44100 - 1"]
        #expect(Self.kinds(tie) == order)
        // whatever order the files came in
        #expect(Self.kinds(tie.reversed()) == order && Self.kinds(Array(tie[3...] + tie[..<3])) == order)
        // lossy kinds apart by suffix and rate only
        #expect(Self.kinds([Self.mp3, Self.file("mp3", nil, 44_100, bps: 128_000),
                            Self.file("opus", nil, 48_000, bps: 160_000), Self.file("mp3", nil, 22_050, bps: 96_000)])
                == ["mp3 - 44100 224 2", "mp3 - 22050 96 1", "opus - 48000 160 1"])
        // ALAC and AAC in .m4a files are two kinds, by their codecs
        #expect(Self.kinds([Self.file("m4a", 16, 44_100, codec: "alac"),
                            Self.file("m4a", 16, 44_100, bps: 256_000, codec: "mp4a.40.2")])
                == ["aac 16 44100 256 1", "alac 16 44100 - 1"])
    }

    @Test func atMostEightKindsTheSongsAllCounted() {
        let files = (1...10).map { Self.file("flac", 16, Double(44_100 + $0)) }
        let entry = AlbumFilesWords.entry(files + [Self.file("flac", 16, 44_101)])
        #expect(entry.kinds.count == 8 && entry.songs == 11)
        #expect(entry.kinds.first == Self.kind("flac", 16, 44_101, songs: 2))
        #expect(entry.kinds.last == Self.kind("flac", 16, 44_104))
    }

    // MARK: the header's line

    @Test func theHeaderSaysTheFilesKindsOnceTheyAreRead() throws {
        let album = ScanAlbum(path: "A/B", trackCount: 12, discCount: 2, formats: ["flac"], totalSize: 1_288_490_189)
        let hiRes = Self.file("flac", 24, 96_000)
        #expect(EditWords.facts(album, files: Array(repeating: hiRes, count: 12), size: true)
                == Self.cell("FLAC 24/96 · 12 tracks · 2 discs · 1.2 GB", "FLAC, 24-bit, 96 kHz, 12 tracks, 2 discs, 1.2 GB", ""))
        // two kinds: the first, "+1", and every kind under the pointer
        let mix = Array(repeating: Self.cd, count: 9) + [Self.mp3, Self.mp3, Self.mp3]
        #expect(EditWords.facts(album, files: mix, size: true)
                == Self.cell("FLAC 16/44.1 +1 · 12 tracks · 2 discs · 1.2 GB",
                             "FLAC, 16-bit, 44.1 kHz, and 1 more, 12 tracks, 2 discs, 1.2 GB",
                             "FLAC 16/44.1 · 9 songs\nMP3 320 kbps · 3 songs"))
        // two qualities of one format are marked too - as many songs each: the higher depth first
        #expect(EditWords.facts(album, files: [Self.cd, hiRes], size: false)
                == Self.cell("FLAC 24/96 +1 · 12 tracks · 2 discs", "FLAC, 24-bit, 96 kHz, and 1 more, 12 tracks, 2 discs",
                             "FLAC 24/96 · 1 song\nFLAC 16/44.1 · 1 song"))
        // not read yet, or none read: the scan's formats, in capitals (the server sends "flac")
        for files in [nil, [], [AlbumFile()]] as [[AlbumFile]?] {
            #expect(EditWords.facts(album, files: files, size: true)
                    == Self.cell("FLAC · 12 tracks · 2 discs · 1.2 GB", "FLAC, 12 tracks, 2 discs, 1.2 GB", ""))
        }
        // the phone's: no size, no files
        #expect(EditWords.facts(album) == "FLAC · 12 tracks · 2 discs")
        let two = ScanAlbum(path: "C", trackCount: 1, formats: ["flac", "mp3"])
        #expect(EditWords.facts(two) == "FLAC, MP3 · 1 track")
        #expect(EditWords.facts(two, files: nil, size: true).spoken == "FLAC, MP3, 1 track")
        #expect(EditWords.facts(ScanAlbum(path: "D"), files: nil, size: true) == Self.cell("0 tracks", "0 tracks", ""))
    }
}
