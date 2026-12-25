import Foundation

/// What the Apple TV says that neither the phone nor the Mac does (notes/ios.md "The Apple TV, T1"): the bar's name,
/// Home's own two words, an album's one line of facts and an artist's. Everything else its screens say is the words the other two say.
public enum TVWords {
    /// The name at the bar's left end.
    public static let brand = "deadwax"
    /// The first tab, and its last shelf (the web's Home and its own).
    public static let home = "Home"
    public static let recentlyPlayed = "Recently played"

    /// Under an album's artist (tvAlbum): "1980 · 10 songs · 42 min · FLAC 16/44.1" - each part there is. Until the album
    /// answers, the year its opener knew.
    public static func albumFacts(year: Int?, songs: [Song]) -> String {
        var parts: [String] = []
        if let year, year != 0 { parts.append(String(year)) }
        if !songs.isEmpty {
            parts.append(ArtistTotals.songs(songs.count))
            parts.append(Format.formatDuration(AlbumPageLines.total(songs)))
            parts.append(files(songs))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: DiscHeadings.dot)
    }

    /// The songs' one format, with their one quality when they share that too: "FLAC 16/44.1", "MP3 320 kbps" - "FLAC"
    /// alone for depths or rates that differ, nothing for formats that do.
    static func files(_ songs: [Song]) -> String {
        let alac = MacColumnFacts.alac(songs)
        let formats = Set(songs.map { MacColumnFacts.format($0, alac: alac) })
        guard formats.count == 1, let format = formats.first, !format.isEmpty else { return "" }
        let qualities = Set(songs.map { MacColumnFacts.quality($0, alac: alac) })
        guard qualities.count == 1, let quality = qualities.first, !quality.isEmpty else { return format }
        return "\(format) \(quality)"
    }

    /// The pressing under the cover ("2003 remaster"), as deadwax reads it off the album's folder: the first of the
    /// release's folders that says one.
    public static func edition(_ store: StoreAlbum?) -> String? {
        store?.present.lazy.compactMap { (row: StoreRow) -> String? in
            let words = WebText.trim(row.edition ?? "")
            return words.isEmpty ? nil : words
        }.first
    }

    /// Under an artist's name (tvArtist): "4 albums in your library" - "in the collection", with a library of your own,
    /// unless every one of them is yours. Nothing for none.
    public static func artistFacts(_ albums: [ArtistPage.Row], personal: Bool) -> String {
        ArtistWords.albumCountLine(albums.count, place: Whose.heldPhrase(personal: personal, yours: albums.allSatisfy(\.yours)))
    }
}
