import Foundation

/// The Apple TV's Search (notes/ios.md "The Apple TV, T4: Search"): what the library is asked for some words, and what of
/// its answer is drawn. Which comes first and whose a row is are the phone's own rules (SearchList, SearchWhose); nothing
/// here is MusicBrainz's, nor of what's saved. Made once, as the answer lands, so what is drawn never changes under the
/// remote.
public struct TVFound: Sendable, Equatable {
    /// The most drawn of each (App Design, 26 Dec).
    public static let mostArtists = 4
    public static let mostAlbums = 12
    public static let mostSongs = 12

    public let words: String
    public let scope: AlbumScope
    public let artists: [Artist]
    public let albums: [Album]
    public let songs: [Song]

    public var isEmpty: Bool { artists.isEmpty && albums.isEmpty && songs.isEmpty }
    public var counts: [SearchKind: Int] { [.artists: artists.count, .albums: albums.count, .songs: songs.count] }

    /// The words typed, as they are asked for: the phone's trim, and no more of them than its box takes.
    public static func words(_ typed: String) -> String {
        JSText.trim(String(String.UnicodeScalarView(typed.unicodeScalars.prefix(SearchReading.maxCharacters))))
    }

    /// How many of each the library is asked for: what is drawn - or, for your own library, as many as the phone's lists of
    /// one kind ask, since Navidrome answers for the whole collection and what isn't yours is left out of them.
    public static func counts(_ scope: AlbumScope) -> SearchCounts {
        scope == .yours
            ? SearchCounts(artists: SearchPacing.chipArtistCount, albums: SearchPacing.chipAlbumCount, songs: SearchPacing.chipSongCount)
            : SearchCounts(artists: mostArtists, albums: mostAlbums, songs: mostSongs)
    }

    /// Of `yours`, only what is known to be: a row nobody can tell of is left out. Of the collection, those first.
    public init(_ results: LibraryResults, for words: String, scope: AlbumScope, marks: SearchMarks) {
        let pool = SearchList.pool(reading: SearchPlan(query: words, kind: .free, artist: nil, title: nil), library: results,
                                   artistList: nil, marks: marks)
        func rows(_ kind: SearchKind, _ most: Int) -> [SearchRow] {
            let rows = SearchList.drawable(SearchList.sectionRows(pool[kind]))
            let yours = rows.filter { SearchWhose.row($0, marks) == true }
            let rest = scope == .yours ? [] : rows.filter { SearchWhose.row($0, marks) != true }
            return Array((yours + rest).prefix(most))
        }
        self.words = words
        self.scope = scope
        artists = rows(.artists, Self.mostArtists).compactMap { (row: SearchRow) -> Artist? in
            if case .artist(let artist) = row { return artist } else { return nil }
        }
        albums = rows(.albums, Self.mostAlbums).compactMap { (row: SearchRow) -> Album? in
            if case .album(let album) = row { return album } else { return nil }
        }
        songs = rows(.songs, Self.mostSongs).compactMap { (row: SearchRow) -> Song? in
            if case .song(let song) = row { return song } else { return nil }
        }
    }

    /// The albums the songs drawn are on, each once: asked for as they land, so a press plays (App Design's ruling 11).
    public var albumsOfSongs: [String] { SearchPacing.albumsToPrefetch(songs, count: songs.count) }
}

extension TVWords {
    /// (T4) What the field searches: your library - or everyone's, where you have one of your own and Albums is on All.
    public static func searchField(collection: Bool) -> String {
        collection ? "Search the collection" : "Search your library"
    }

    /// (T4) Over the tiles: what is among them.
    public static func heading(_ found: TVFound) -> String {
        if found.albums.isEmpty { return SearchWords.section(.artists) }
        return found.artists.isEmpty ? SearchWords.section(.albums) : "Artists and albums"
    }

    /// (T4) Under a tile, which it is: "Artist", "Album · 2007" - as the phone's Top results say it first.
    public static let artist = "Artist"
    public static func albumFacts(_ album: Album) -> String {
        let year = album.year ?? 0
        return year > 0 ? "Album\(DiscHeadings.dot)\(year)" : "Album"
    }

    /// (T4) Under a song: "Wilco · Sky Blue Sky", the phone's row without whose it is.
    public static func songFacts(_ song: Song) -> String {
        SearchList.line(.song(song), SearchMarks(personal: false)).line
    }
}
