import Foundation

/// What the Apple TV says that neither the phone nor the Mac does (notes/ios.md "The Apple TV, T1"): the bar's name,
/// Home's own two words, an album's one line of facts and an artist's. Everything else its screens say is the words the other two say.
public enum TVWords {
    /// The name at the bar's left end.
    public static let brand = "deadwax"
    /// The first tab, and its last shelf (the web's Home and its own).
    public static let home = "Home"
    public static let recentlyPlayed = "Recently played"

    /// New Playlist's page left before deadwax refused it, or was lost: over why, in the player's notice.
    public static func notMade(_ name: String) -> String { "Couldn't make \(name)." }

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

    /// (T4) The heading over a group of playlists: the phone's, its folded row's without the count.
    public static func heading(_ group: PlaylistGroup) -> String {
        switch group {
        case .yours: return PlaylistWords.yours
        case .shared: return PlaylistWords.shared
        case .files: return "From files"
        }
    }

    /// (T4) A playlist with no songs: PlaylistWords.playlistEmpty's first sentence - the rest is how to add some by the phone's
    /// •••, which isn't here.
    public static let playlistEmpty = "Nothing in this playlist yet."

    /// (T4) Under a playlist's name (tvPlaylist): "24 songs · 1h 38m", whose it is ahead of them when that is somebody
    /// else. Until its songs come, what its tile knew.
    public static func playlistFacts(_ playlist: Playlist?, songs: [Song]?) -> String {
        guard let playlist else { return "" }
        return [playlist.mine ? "" : PlaylistRules.ownerLine(playlist),
                PlaylistRules.songCount(songs?.count ?? playlist.songCount),
                PlaylistRules.lengthText(songs.map(PlaylistRules.total) ?? playlist.duration)]
            .filter { !$0.isEmpty }.joined(separator: DiscHeadings.dot)
    }

    /// (T6) Under a song's name over what can be done with it (tvSongMenu): "AC/DC · 3:35".
    public static func heldLine(_ song: Song) -> String {
        [song.artist ?? "", Format.trackTime(song.duration)].filter { !$0.isEmpty }.joined(separator: DiscHeadings.dot)
    }

    // MARK: Settings (T5, tvSettings) - TVSettingsLines' own, where the phone has no words for it

    public static let you = "You"
    public static let signedIn = "Signed in"
    /// Beside Change Address: a sign-in still good opens the app as whose it is, whatever name is typed there.
    public static let addressKeeps = "You stay signed in. To sign in as somebody else, sign out first."
    /// What Sign Out asks first: typing an address and a password back with a remote is slow.
    public static let signOutAsks = "Sign out?"
    public static let cancel = "Cancel"
    public static let eqOff = "Off on the Apple TV"
    public static let eqNone = "There is no EQ on the Apple TV. What you set on your other devices doesn't change what it plays."
    /// The Top Shelf's switch (TVHomeScreenRow).
    public static let homeScreen = "Recently played on the Home Screen"
    public static let homeScreenSays = "Shows the albums you played last above deadwax in the Home Screen's top row. "
        + "Anyone using this Apple TV can see them."
    public static let homeScreenKept = "This is kept on this Apple TV, whoever is signed in."
    public static let on = "On"
    public static let off = "Off"
    public static let app = "deadwax for Apple TV"
    public static let appSays = "This app's own version, and its build after it."
    public static let serverSays = "The deadwax this Apple TV plays from."
    public static let outputLabel = "Sound out"
    public static let outputSays = "The rate this Apple TV plays at. A song at another rate is changed to it as it plays."

    /// The rate tvOS gives the app. 0 is tvOS not having said one yet.
    public static func output(_ rate: Double) -> String { rate > 0 ? RateWords.kHz(rate) : YouWords.notKnown }

    /// Under Sound Out: the buffer tvOS gives the app, and in frames of that rate; the song's own rate, as the phone's Hi-res
    /// readout says it (`song`, PlayerModel.readout); and why a play last failed, in the engine's words.
    public static func outputFacts(rate: Double, buffer: Double, song: String?, failure: String?) -> [String] {
        var facts: [String] = []
        if rate > 0, buffer > 0 {
            facts.append("Buffer \(String(format: "%.1f", buffer * 1000)) ms (\(Int((buffer * rate).rounded())) frames)")
        }
        facts.append(song ?? "Nothing playing")
        if let failure { facts.append("Last failure: \(failure)") }
        return facts
    }

    // MARK: the sign-in (T5, tvSignIn)

    public static let address = "Address"
    public static let name = "Name"

    /// Beside the address once deadwax has answered there, with the version it said, where it has been asked for one.
    public static func answered(_ version: String?) -> String {
        guard let version, !version.isEmpty else { return SettingsWords.answered }
        return "\(brand) \(version) answered"
    }
}
