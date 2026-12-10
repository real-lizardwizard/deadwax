import Foundation
import Testing
@testable import DeadwaxCore

/// (A4b) What the Mac's artist page draws of its own search beside the phone's (notes/ios.md "The artist's own search
/// on the Mac, A4b (10 Dec)"): its headings titled with the words as typed, its quiet line, its status bar's words, and
/// its songs table's lines, stripes and Album column - in Search's Kind slot, the Artist cell never written.
@Suite struct ArtistFindMacTests {
    /// As the page draws them: TitleCase.named around the words (MacArtistPage's foundTables).
    private static func titled(_ words: String, _ heading: (String) -> String) -> String {
        TitleCase.named(words, heading)
    }

    @Test func theHeadingsAreTitledAndTheWordsAreAsTyped() {
        #expect(ArtistFindWords.albumsFor("back") == "Albums, singles and EPs for \u{201C}back\u{201D}")
        #expect(Self.titled("back", ArtistFindWords.albumsFor) == "Albums, Singles and EPs for \u{201C}back\u{201D}")
        #expect(Self.titled("back", ArtistFindWords.songsFor) == "Songs for \u{201C}back\u{201D}")
        // capitals, small words and quotes as typed - never titled with the heading
        #expect(Self.titled("the jack OF all", ArtistFindWords.albumsFor)
                == "Albums, Singles and EPs for \u{201C}the jack OF all\u{201D}")
        #expect(Self.titled("\u{201C}in\u{201D} a", ArtistFindWords.songsFor) == "Songs for \u{201C}\u{201C}in\u{201D} a\u{201D}")
        #expect(ArtistFindWords.songColumn == "Song")
    }

    @Test func theQuietLineSaysTheSwitchesOnlyWhereTheyAreDrawn() {
        #expect(ArtistFindWords.macQuiet(known: true) == "Their albums, singles and EPs are searched whatever Studio Only "
                + "and Singles & EPs say. Clear the box and the page is as it was.")
        #expect(ArtistFindWords.macQuiet(known: false) == "Clear the box and the page is as it was.")
    }

    @Test func theStatusBarCountsWhatWasFoundAndLeavesOutNone() {
        let found = [AlbumPlaysTests.mine("a", "Back in Black"), AlbumPlaysTests.theirs("b", "Backtracks"),
                     AlbumPlaysTests.theirs("c", "Back to Back")]
        #expect(ArtistFind.macStatus(found, songs: 3, mine: 1, personal: false)
                == ["3 albums, singles and EPs", "3 songs", "2 in your library"])
        #expect(ArtistFind.macStatus(Array(found.prefix(1)), songs: 1, mine: 0, personal: false)
                == ["1 album, single or EP", "1 song", "1 in your library"])
        // none of a kind left out, never "0 songs"
        #expect(ArtistFind.macStatus(Array(found.suffix(2)), songs: 0, mine: 0, personal: false)
                == ["2 albums, singles and EPs"])
        #expect(ArtistFind.macStatus([], songs: 2, mine: 0, personal: false) == ["2 songs"])
        #expect(ArtistFind.macStatus([], songs: 0, mine: 0, personal: false).isEmpty)
    }

    private static func mine(_ id: String, _ title: String, album: String) -> SearchRow {
        .song(Song(id: id, title: title, album: album, albumId: "al-\(id)", artist: "AC/DC", artistId: "ar-a"))
    }

    private static func theirs(_ title: String, albums: [String]) -> SearchRow {
        .mbSong(TopSongsTests.found(title, credit: "AC/DC", artists: ["66c662b6-6e2f-4930-8610-912e24c63ed1"],
                                    albums: albums))
    }

    @Test func theSongsLinesAreTheSongsAndEveryOtherIsStriped() {
        let rows = [Self.mine("s1", "Back in Black", album: "Back in Black"), Self.theirs("Backseat", albums: ["Powerage"]),
                    Self.mine("s3", "Shoot to Thrill", album: "Back in Black")]
        let lines = ArtistFind.songLines(rows)
        #expect(lines == rows.map { SearchTable.lineID($0, top: false) })
        let striped = ArtistFind.songStripes(rows)
        #expect(striped.count == 1 && striped.isSubset(of: Set(lines)))
        #expect(striped == Set(zip(lines, MacTable.stripes(lines.map { MacTable.Line<String>.row($0) }))
            .filter { $0.1 }.map { $0.0 }))
    }

    @Test func theAlbumColumnIsEachSongsAlbumAndNeverItsArtist() {
        let marks = SearchMarks(personal: false)
        let rows = [Self.mine("s1", "Back in Black", album: "Back in Black"),
                    Self.theirs("Backseat", albums: ["Powerage", "Live"]), Self.theirs("No album", albums: [])]
        let albums = ArtistFind.songAlbums(rows, marks)
        #expect(albums[SearchTable.lineID(rows[0], top: false)] == "Back in Black")
        // a song you don't have: the album its row names
        guard case .mbSong(let song) = rows[1] else { Issue.record("a song you don't have"); return }
        #expect(albums[SearchTable.lineID(rows[1], top: false)] == SongSearch.namedAlbum(song, nil).album.title)
        #expect(albums[SearchTable.lineID(rows[1], top: false)] != SearchTable.cells(rows[1], marks).artist)
        // on no album: nothing here, its own Kind cell left as Search makes it
        #expect(albums[SearchTable.lineID(rows[2], top: false)] == nil && albums.count == 2)
        // the albums under a song keep their kind: none of theirs is here
        let under = SearchRow.songAlbum(song, song.albums[0])
        #expect(albums[SearchTable.lineID(under, top: false)] == nil)
        #expect(SearchTable.cells(under, marks).kind == "Album")
    }
}
