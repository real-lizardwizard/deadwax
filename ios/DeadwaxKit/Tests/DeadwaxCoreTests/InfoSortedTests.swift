import Foundation
import Testing
@testable import DeadwaxCore

/// Info, sorted (2 Dec - notes/ios.md "Info, sorted (2 Dec)"; iInfoSorted.dc.html, MacInfoHeads.dc.html): Info's facts
/// in the groups both devices draw them in - The song, The album, Sound, On the server - the one Written by rule, and a
/// fact row's one typeface (InfoRow's `path`). The views' order and faces are tests/test_ios_info_sorted.py's.
@Suite struct InfoSortedTests {
    static let now: Int64 = AlbumTime.ms("2026-11-25T12:00:00Z")!
    static let utc = TimeZone(identifier: "UTC")!
    static let track = AboutTrack(id: "s1", title: "One Wing", artist: "Wilco", album: "Wilco (The Album)", albumId: "al",
                                  coverArt: nil, duration: 221)

    /// The answers the facts are drawn from: the song played 19 times, a composer's tag, a pressing, a folder.
    static func facts(folders: Bool, size: Int64? = 25_270_000, bitRate: Int? = 921) -> AboutFacts {
        let songs = [SongDetails(id: "s1", track: 1, discNumber: 1, duration: 221, suffix: "flac", displayComposer: "Jeff Tweedy"),
                     SongDetails(id: "s2", track: 2, discNumber: 1, duration: 206, suffix: "flac")]
        let album = AboutAlbum(id: "al", name: "Wilco (The Album)", year: 2009, song: songs,
                               recordLabels: [AboutAlbum.Label(name: "Nonesuch")])
        let present = [PressingRow(path: "Wilco/Wilco (The Album) (2009)", edition: "Deluxe", year: "2009", formats: ["flac"])]
        let fresh = SongDetails(id: "s1", track: 1, discNumber: 1, duration: 221, suffix: "flac", playCount: 19,
                                displayComposer: "Jeff Tweedy", played: "2026-11-25T09:14:03Z")
        return AboutCard.facts(track: track, album: album, details: AboutDetails(song: fresh, present: present),
                               folders: folders, size: size, bitRate: bitRate, now: now, zone: utc)
    }

    /// Sound's rows as LevelWords.soundRows gives them, for a song playing.
    static let level = [InfoRow(label: "Format", value: "FLAC 16-bit 44.1 kHz"), InfoRow(label: "Gapless", value: "On"),
                        InfoRow(label: "Normalization", value: "Album level")]

    @Test func theGroupsAreTheAppsOwnWords() {
        #expect([AboutFactWords.theSong, AboutFactWords.theAlbum, AboutFactWords.sound, AboutFactWords.onTheServer]
                == ["The song", "The album", "Sound", "On the server"])
        //? the words the app already had, so Title Case (a later slice) changes them in one place each
        #expect(AboutFactWords.theSong == InfoWords.songTitle && AboutFactWords.sound == LevelWords.soundTitle
                && AboutFactWords.onTheServer == InfoWords.serverTitle && AboutFactWords.theAlbum == InfoWords.albumTitle)
    }

    @Test func theSongsRowsAndTheWrittenByRule() {
        let facts = Self.facts(folders: true)
        #expect(facts.song.map(\.label) == ["Track", "Length", "Played", "Written by"])
        // the credits give no writers - asked for, failed, out of reach, or an answer with none: Navidrome's stays
        #expect(facts.songRows(credited: false).map(\.label) == ["Track", "Length", "Played", "Written by"])
        // they do: said once, in Credits
        #expect(facts.songRows(credited: true).map(\.label) == ["Track", "Length", "Played"])
        // nothing else ever goes
        #expect(facts.songRows(credited: true) == facts.song.filter { $0.label != AboutFactWords.writtenBy })
    }

    @Test func whetherTheCreditsGiveWriters() throws {
        #expect(!CreditsBlock.writes(.asking) && !CreditsBlock.writes(.failed) && !CreditsBlock.writes(.offline))
        var with = 0
        var without = 0
        for each in try CreditsAnswers.all() {
            let gives = CreditsBlock.writes(.answered(each.answer))
            //? exactly when both devices draw a writing line
            let phone = try #require(CreditsBlock.phone(.answered(each.answer), canEdit: false, opened: true))
            let mac = try #require(CreditsBlock.mac(.answered(each.answer), canEdit: false))
            let writing = Set(each.answer.written.map { (job: CreditJob) -> String in CreditsLine(job).label })
            #expect(gives == !mac.written.isEmpty, "\(each.name)")
            #expect(gives == phone.lines.contains { writing.contains($0.label) }, "\(each.name)")
            if gives { with += 1 } else { without += 1 }
        }
        #expect(with > 0 && without > 0, "the fixtures hold both")
    }

    @Test func soundsRowsInInfosOrder() {
        let facts = Self.facts(folders: true)
        let sound = facts.sound(Self.level, playsFrom: "Streamed")
        #expect(sound.map(\.label) == ["Format", "Size", "Plays from", "Normalization", "Gapless"])
        #expect(sound.map(\.value) == ["FLAC 16-bit 44.1 kHz", "24 MB · 921 kbps", "Streamed", "Album level", "On"])
        // a song of an album page: its Format alone of the three, then Size where known, then Plays from - as today
        #expect(facts.sound(Array(Self.level.prefix(1)), playsFrom: "Streamed").map(\.label) == ["Format", "Size", "Plays from"])
        // no size or bit rate known: no Size row
        let unsized = Self.facts(folders: true, size: nil, bitRate: nil)
        #expect(unsized.sound(Self.level, playsFrom: "Streamed").map(\.label) == ["Format", "Plays from", "Normalization", "Gapless"])
        #expect(AboutFactWords.format == "Format" && AboutFactWords.gapless == "Gapless"
                && AboutFactWords.normalization == "Normalization" && DownloadWords.playsFrom == "Plays from")
    }

    @Test func soundsRowsAreTheLevelWordsOwn() {
        //? the labels Sound picks out are LevelWords.soundRows' own, for a song playing and an album's
        let song = Song(id: "s1", albumId: "al", suffix: "flac", contentType: "audio/flac", samplingRate: 44_100, bitDepth: 16)
        let rows = LevelWords.soundRows(song: song, level: nil, decided: nil, live: nil)
            .map { InfoRow(label: $0.label, value: $0.value) }
        let sound = Self.facts(folders: false).sound(rows, playsFrom: "Streamed")
        #expect(sound.map(\.label) == ["Format", "Size", "Plays from", "Normalization", "Gapless"])
    }

    @Test func onTheServerIsAnAdminsAlone() {
        #expect(Self.facts(folders: true).server == [InfoRow(label: "Folder", value: "Wilco/Wilco (The Album) (2009)", path: true)])
        #expect(Self.facts(folders: false).server.isEmpty)
        // the Folder is On the server's now, never The album's
        #expect(!Self.facts(folders: true).album.map(\.label).contains("Folder"))
    }

    @Test func aFactRowHasOneTypeface() {
        //? James, 1 Dec: "why is the body text two different fonts?" - every value in the words' face but a path
        let facts = Self.facts(folders: true)
        let all = facts.song + facts.album + facts.sound(Self.level, playsFrom: "Streamed") + facts.server
        #expect(all.filter(\.path).map(\.label) == ["Folder"])
        #expect(!InfoRow(label: "Track", value: "1 of 2").path)
    }
}
