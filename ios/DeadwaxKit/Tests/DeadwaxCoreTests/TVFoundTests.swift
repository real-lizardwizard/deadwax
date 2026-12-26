import Foundation
import Testing
@testable import DeadwaxCore

/// The Apple TV's Search (notes/ios.md "The Apple TV, T4: Search"): what is asked for, and what of the answer is drawn.
@Suite struct TVFoundTests {
    private func artist(_ id: String) -> Artist { Artist(id: id, name: id) }
    private func album(_ id: String, year: Int? = nil, starred: String? = nil) -> Album {
        Album(id: id, name: id, artist: "Wilco", year: year, starred: starred)
    }
    private func song(_ id: String, on album: String?) -> Song {
        Song(id: id, title: id, album: "Sky Blue Sky", albumId: album, artist: "Wilco")
    }
    private func numbered<Row>(_ count: Int, _ row: (Int) -> Row) -> [Row] { (0..<count).map(row) }

    /// A library of your own holding the albums `a1` and `a3`, by the artist `w`.
    private var marks: SearchMarks {
        let yours = SearchMarks.yours(["a1", "a3"].map { IndexAlbum(id: $0, artistId: "w") })
        return SearchMarks(personal: true, yourAlbums: yours.ids, yourArtists: yours.artists)
    }

    @Test func theLibraryIsAskedForWhatIsDrawnAndForMoreWhereItIsPickedOver() {
        #expect(TVFound.counts(.store) == SearchCounts(artists: 4, albums: 12, songs: 12))
        #expect(TVFound.counts(.yours) == SearchCounts(artists: 50, albums: 50, songs: 100))
    }

    /// The phone's own trim and its box's most, so what is asked for is what it would ask.
    @Test func theWordsAreThePhones() {
        #expect(TVFound.words("  wilco \u{00A0}") == "wilco")
        #expect(TVFound.words(" \n").isEmpty)
        #expect(TVFound.words(String(repeating: "a", count: 300)).count == SearchReading.maxCharacters)
    }

    /// Navidrome answers for everyone's albums; of your library only yours are drawn - a row nobody can tell of among those left
    /// out - in the order it gave them.
    @Test func yoursIsYoursAlone() {
        let results = LibraryResults(artists: [artist("other"), artist("w")], albums: [album("a2"), album("a3"), album("a1")],
                                     songs: [song("s2", on: "a2"), song("s1", on: "a1"), song("lost", on: nil)])
        let found = TVFound(results, for: "w", scope: .yours, marks: marks)
        #expect(found.artists.map(\.id) == ["w"] && found.albums.map(\.id) == ["a3", "a1"] && found.songs.map(\.id) == ["s1"])
        #expect(found.words == "w" && found.scope == .yours)
        //? before your albums are known, nothing is said to be yours but what Navidrome has starred for you
        let unknown = TVFound(LibraryResults(artists: [artist("w")], albums: [album("a2"), album("a9", starred: "2026-01-01")]),
                              for: "w", scope: .yours, marks: SearchMarks(personal: true))
        #expect(unknown.artists.isEmpty && unknown.albums.map(\.id) == ["a9"])
    }

    /// On All everything is there, yours first, as the phone's sections have it.
    @Test func allIsEverythingYoursFirst() {
        let results = LibraryResults(artists: [artist("other"), artist("w")], albums: [album("a2"), album("a3"), album("a1")],
                                     songs: [song("s2", on: "a2"), song("s1", on: "a1")])
        let found = TVFound(results, for: "w", scope: .store, marks: marks)
        #expect(found.artists.map(\.id) == ["w", "other"])
        #expect(found.albums.map(\.id) == ["a3", "a1", "a2"] && found.songs.map(\.id) == ["s1", "s2"])
        //? with no library of your own whose is nobody's question, and the order is Navidrome's
        let plain = TVFound(results, for: "w", scope: .store, marks: SearchMarks(personal: false))
        #expect(plain.albums.map(\.id) == ["a2", "a3", "a1"] && plain.artists.count == 2)
    }

    @Test func noMoreThanTheMostAndNothingTwice() {
        let results = LibraryResults(artists: numbered(9) { artist("r\($0)") }, albums: numbered(30) { album("a\($0)") },
                                     songs: [song("s0", on: "a1")] + numbered(30) { song("s\($0)", on: "a1") })
        let found = TVFound(results, for: "w", scope: .store, marks: SearchMarks(personal: false))
        #expect(found.artists.count == 4 && found.albums.count == 12 && found.songs.count == 12)
        #expect(Set(found.songs.map(\.id)).count == 12)
        #expect(found.counts == [.artists: 4, .albums: 12, .songs: 12] && !found.isEmpty)
        #expect(TVFound(LibraryResults(), for: "w", scope: .store, marks: SearchMarks(personal: false)).isEmpty)
    }

    /// Every song drawn has its album asked for, not the phone's first few - each album once.
    @Test func everySongsAlbumIsAskedForOnce() {
        let songs = numbered(12) { song("s\($0)", on: "a\($0 / 2)") } + [song("lost", on: nil)]
        let found = TVFound(LibraryResults(songs: songs), for: "w", scope: .store, marks: SearchMarks(personal: false))
        #expect(found.albumsOfSongs == ["a0", "a1", "a2", "a3", "a4", "a5"])
        #expect(found.albumsOfSongs.count > SearchPacing.albumsPrefetched)
    }

    @Test func itsWords() {
        #expect(TVWords.searchField(collection: false).titled == "Search Your Library")
        #expect(TVWords.searchField(collection: true).titled == "Search the Collection")
        func heading(_ artists: Int, _ albums: Int) -> String {
            TVWords.heading(TVFound(LibraryResults(artists: numbered(artists) { artist("r\($0)") },
                                                   albums: numbered(albums) { album("a\($0)") }),
                                    for: "w", scope: .store, marks: SearchMarks(personal: false))).titled
        }
        #expect(heading(1, 1) == "Artists and Albums" && heading(0, 1) == "Albums" && heading(1, 0) == "Artists")
        #expect(TVWords.albumFacts(album("a", year: 2007)) == "Album \u{00B7} 2007" && TVWords.albumFacts(album("a")) == "Album")
        #expect(TVWords.songFacts(song("s", on: "a")) == "Wilco \u{00B7} Sky Blue Sky")
        //? the kind's word is the phone's Top results'
        let plain = SearchMarks(personal: false)
        #expect(SearchList.line(.artist(artist("w")), plain, top: true).line == TVWords.artist)
        #expect(SearchList.line(.album(album("a")), plain, top: true).line.hasPrefix(TVWords.albumFacts(album("a"))))
    }
}
