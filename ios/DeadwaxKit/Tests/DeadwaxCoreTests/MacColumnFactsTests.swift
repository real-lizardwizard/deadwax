import Foundation
import Testing
@testable import DeadwaxCore

/// (C1 - notes/ios.md "More columns to tick (C1)") The words of the Mac's new columns: an album's or a playlist's songs'
/// Year, Format (Album info's word - ALAC or AAC by type, else by bitrate), Quality ("24/96"; a lossy file "320 kbps"),
/// Size - and Albums' Length and Added - each blank for what Navidrome didn't give.
@Suite struct MacColumnFactsTests {
    static func song(suffix: String? = "flac", type: String? = nil, bits: Int? = nil, rate: Int? = nil,
                     kbps: Int? = nil, size: Int64? = nil, year: Int? = nil) -> Song {
        Song(id: "s", suffix: suffix, contentType: type, size: size, bitRate: kbps, samplingRate: rate, bitDepth: bits,
             year: year)
    }

    @Test func formatIsAlbumInfosWord() {
        #expect(MacColumnFacts.format(Self.song(), alac: false) == "FLAC")
        #expect(MacColumnFacts.format(Self.song(suffix: "mp3"), alac: true) == "MP3")
        #expect(MacColumnFacts.format(Self.song(suffix: "opus"), alac: false) == "OPUS")
        // an MP4 by its type first, whatever the album's bitrate says
        #expect(MacColumnFacts.format(Self.song(suffix: "m4a", type: "audio/x-alac"), alac: false) == "ALAC")
        #expect(MacColumnFacts.format(Self.song(suffix: "m4a", type: "audio/aac"), alac: true) == "AAC")
        // else by the album's bitrate (decided once) - or a playlist's song by its own
        #expect(MacColumnFacts.format(Self.song(suffix: "m4a", type: "audio/mp4"), alac: true) == "ALAC")
        #expect(MacColumnFacts.format(Self.song(suffix: "m4a", type: "audio/mp4"), alac: false) == "AAC")
        let loud = Self.song(suffix: "m4a", type: "audio/mp4", kbps: 900)
        let quiet = Self.song(suffix: "m4a", type: "audio/mp4", kbps: 256)
        #expect(MacColumnFacts.alac([loud]) && !MacColumnFacts.alac([quiet]))
        #expect(MacColumnFacts.alac([loud, loud, quiet]), "one quiet song of an ALAC album is ALAC")
        // nothing names a format: blank
        #expect(MacColumnFacts.format(Self.song(suffix: nil), alac: false) == "")
    }

    @Test func qualityIsDepthAndRateOrABitrate() {
        #expect(MacColumnFacts.quality(Self.song(bits: 24, rate: 96_000, kbps: 2_800), alac: false) == "24/96")
        #expect(MacColumnFacts.quality(Self.song(bits: 16, rate: 44_100, kbps: 900), alac: false) == "16/44.1")
        #expect(MacColumnFacts.quality(Self.song(bits: 24, kbps: 2_800), alac: false) == "24-bit")
        #expect(MacColumnFacts.quality(Self.song(rate: 96_000, kbps: 2_800), alac: false) == "96 kHz")
        // a lossless file with neither: its bitrate; with nothing at all: blank
        #expect(MacColumnFacts.quality(Self.song(kbps: 1_411), alac: false) == "1,411 kbps")
        #expect(MacColumnFacts.quality(Self.song(), alac: false) == "")
        // a lossy file: its bitrate, whatever depth a tag reader gives it
        #expect(MacColumnFacts.quality(Self.song(suffix: "mp3", bits: 16, rate: 44_100, kbps: 320), alac: false)
                == "320 kbps")
        #expect(MacColumnFacts.quality(Self.song(suffix: "m4a", type: "audio/mp4", bits: 16, rate: 44_100, kbps: 256),
                                       alac: false) == "256 kbps")
        #expect(MacColumnFacts.quality(Self.song(suffix: "m4a", type: "audio/mp4", bits: 24, rate: 48_000, kbps: 1_500),
                                       alac: true) == "24/48")
        #expect(MacColumnFacts.quality(Self.song(suffix: "mp3"), alac: false) == "")
        #expect(MacColumnFacts.quality(Self.song(suffix: "mp3", kbps: 0), alac: false) == "")
    }

    @Test func sizeYearLengthAndAddedAreBlankForNone() {
        #expect(MacColumnFacts.size(Self.song(size: 41_200_000)) == "41 MB")
        #expect(MacColumnFacts.size(Self.song(size: 0)) == "" && MacColumnFacts.size(Self.song()) == "")
        #expect(MacColumnFacts.year(Self.song(year: 1997)) == "1997")
        #expect(MacColumnFacts.year(Self.song(year: 0)) == "" && MacColumnFacts.year(Self.song()) == "")
        #expect(MacColumnFacts.length(IndexAlbum(id: "a", duration: 2_880)) == "48 min")
        #expect(MacColumnFacts.length(IndexAlbum(id: "a", duration: 3_840)) == "1h 4m")
        #expect(MacColumnFacts.length(IndexAlbum(id: "a", duration: 0)) == "")
        #expect(MacColumnFacts.length(IndexAlbum(id: "a")) == "")
        let utc = TimeZone(identifier: "UTC")!
        let added = MacColumnFacts.addedAt(IndexAlbum(id: "a", created: "2025-11-12T10:00:00Z"), zone: utc)
        #expect(added == 1_762_941_600_000)
        #expect(MacColumnFacts.addedAt(IndexAlbum(id: "a", created: "0001-01-01T00:00:00Z"), zone: utc) == nil)
        #expect(MacColumnFacts.addedAt(IndexAlbum(id: "a"), zone: utc) == nil)
        // said as Artists' Last played: "12 Nov 2025" a year on, nothing for none
        let now: Int64 = 1_797_000_000_000
        #expect(ArtistTotals.lastPlayedWords(added, now: now, zone: utc) == "12 Nov 2025")
        #expect(ArtistTotals.lastPlayedWords(nil, now: now, zone: utc) == "")
    }

    @Test func theNewHeaderWords() {
        #expect(LibraryColumnWords.genre == "Genre" && MacAlbumFacts.Words.quality == "Quality")
        for words in [LibraryColumnWords.genre, MacAlbumFacts.Words.quality, MacAlbumFacts.Words.added,
                      MacAlbumFacts.Words.format, MacAlbumFacts.Words.size, MacAlbumFacts.Words.length] {
            #expect(words.titled == words)
        }
        #expect(LibraryColumnWords.lastPlayed.titled == "Last Played")
    }
}
