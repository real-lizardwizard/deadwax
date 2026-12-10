import Foundation

// (A4b - notes/ios.md "The artist's own search on the Mac, A4b (10 Dec)") What the Mac's artist page draws of its own
// search beside the phone's: its headings, its quiet line, its status bar's words, and its songs table's lines, stripes
// and Album column. A file of its own, A4a's rules (ArtistFind.swift) standing as they were.

extension ArtistFindWords {
    /// The Mac's headings over what it found, the words as typed: drawn titled around them (TitleCase.named, as
    /// ArtistManageWords.moveItem) - "Albums, Singles and EPs for “back”", "Songs for “back”".
    public static func albumsFor(_ text: String) -> String {
        "Albums, singles and EPs for \u{201C}\(text)\u{201D}"
    }

    public static func songsFor(_ text: String) -> String {
        "Songs for \u{201C}\(text)\u{201D}"
    }

    /// The Mac's quiet line under them: the switches' sentence where they are drawn (who they are known on
    /// MusicBrainz), then the box's own - it stands in the toolbar, above the page its words stand in for.
    public static func macQuiet(known: Bool) -> String {
        known ? "\(whatever) \(clearBox)" : clearBox
    }

    public static let clearBox = "Clear the box and the page is as it was."

    /// The Mac's songs table's first column's heading.
    public static let songColumn = "Song"
}

extension ArtistFind {
    /// The status bar while the box holds words: "3 albums, singles and EPs", "3 songs", "2 in your library" (the albums
    /// and the songs found that are yours, together) - each left out at none.
    public static func macStatus(_ found: [ArtistJoin.Row], songs: Int, mine: Int, personal: Bool) -> [String] {
        let yours = ArtistPageFacts.counts(found, personal: personal).yours + mine
        let held = yours > 0 ? "\(AlbumInfo.grouped(yours)) \(Whose.inYourLibrary)" : ""
        return [ArtistFindWords.albumsSpoken(found.count), ArtistFindWords.songsSpoken(songs, yours: 0), held]
            .filter { (item: String) -> Bool in !item.isEmpty }
    }

    /// The songs table's lines in the order drawn, for ↑ ↓ and type to select: each song's (SearchTable.lineID). The
    /// albums opened under a song are clicked, never moved through, as in Search.
    public static func songLines(_ rows: [SearchRow]) -> [String] {
        rows.map { (row: SearchRow) -> String in SearchTable.lineID(row, top: false) }
    }

    /// Every other song striped (MacTable.stripes), the albums under a song taking its stripe.
    public static func songStripes(_ rows: [SearchRow]) -> Set<String> {
        let lines = songLines(rows)
        let stripes = MacTable.stripes(lines.map { (line: String) -> MacTable.Line<String> in .row(line) })
        return Set(zip(lines, stripes).compactMap { (pair: (String, Bool)) -> String? in pair.1 ? pair.0 : nil })
    }

    /// (App Design's Q4, in the Kind slot) The songs table's Album column, by each song's line: a song of yours its
    /// album's name, one you don't have the album its row names (SongSearch.namedAlbum). Drawn in Search's Kind cell
    /// under a header titled Album - the Artist cell untouched, which a cover's viewer names its artist from, and never
    /// in what VoiceOver reads (a row's own line, Search's). The albums under a song aren't here: their Kind is their
    /// kind ("Album", "Single", "EP"), as drawn.
    public static func songAlbums(_ rows: [SearchRow], _ marks: SearchMarks) -> [String: String] {
        var albums: [String: String] = [:]
        for row in rows {
            switch row {
            case .song(let song):
                albums[SearchTable.lineID(row, top: false)] = song.album ?? ""
            case .mbSong(let song) where !song.albums.isEmpty:
                albums[SearchTable.lineID(row, top: false)] = SongSearch.namedAlbum(song, marks.index, marks.evidence).album.title
            default:
                break
            }
        }
        return albums
    }
}
