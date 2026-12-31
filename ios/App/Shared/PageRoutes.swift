import DeadwaxCore

/// The album you don't have's address: its release group's id as MusicBrainz gave it (lowercase - deadwax's routes take
/// no other), and the album Search showed, drawn at once while its pressings load (ReleaseGroupPage.tsx's `preview`) -
/// or, opened from a song (slice 3), its title alone and the song's recordings (`song`, SongSearch.ids: at most eight,
/// lowercase), the song then marked on a pressing that has it. `id` and `song` decide the page.
struct GroupRoute: Hashable {
    let id: String
    var preview: ReleaseGroup?
    /// The title drawn while the pressings load, when there is no preview (the web's `{ id, title }`).
    var title: String?
    /// The recordings of the song it was opened from - none: no song.
    var song: [String]

    init(id: String, preview: ReleaseGroup? = nil, title: String? = nil, song: [String] = []) {
        self.id = id
        self.preview = preview
        self.title = title
        self.song = song
    }

    /// An album a MusicBrainz song is on, opened from the song (Search.tsx `openSongAlbum`'s `open`).
    init(_ album: SongAlbum) {
        self.init(id: album.id, title: album.title, song: SongSearch.ids(album.recordings))
    }

    /// A Search row's album.
    init(_ group: ReleaseGroup) {
        self.init(id: group.id, preview: group)
    }
}

/// A MusicBrainz artist's page's address: their MusicBrainz id, and the name they were found by - drawn at once, while
/// who they are loads. Only `mbid` decides which artist. One the library has gets their own page (ArtistOpener).
struct MBArtistRoute: Hashable {
    let mbid: String
    var name: String

    init(mbid: String, name: String) {
        self.mbid = mbid
        self.name = name
    }

    /// A Search row's MusicBrainz artist.
    init(_ match: MBArtistMatch) {
        self.init(mbid: match.mbid, name: match.name)
    }
}

/// An artist page's address: Navidrome's artist id, and what opened it - the name and picture drawn at once while the
/// artist loads. Only `id` decides which artist.
struct ArtistRoute: Hashable {
    let id: String
    var preview: Artist?
    /// (One artist page on the Mac, 14 Dec - notes/ios.md "One artist page on the Mac (14 Dec)") An artist known only
    /// by MusicBrainz, their id - made by MacArtistOpen and, since 31 Dec, the phone's PhoneArtistOpen alone. `id` is
    /// then "mb:<mbid>": it keeps the session's answers for them apart, and is never Navidrome's - nothing is asked of
    /// Navidrome by it.
    let musicBrainz: String?

    init(id: String, preview: Artist? = nil) {
        self.id = id
        self.preview = preview
        musicBrainz = nil
    }

    init(musicBrainz route: MBArtistRoute) {
        id = "mb:\(route.mbid)"
        preview = Artist(id: id, name: route.name)
        musicBrainz = route.mbid
    }

    /// An artists list's row.
    init(_ artist: Artist) {
        self.init(id: artist.id, preview: artist)
    }
}

/// A playlist page's address: its id, and the row that opened it - the hero drawn at once while the playlist loads.
/// Only `id` decides which playlist.
struct PlaylistRoute: Hashable {
    let id: String
    var preview: Playlist?

    init(id: String, preview: Playlist? = nil) {
        self.id = id
        self.preview = preview
    }

    /// A row of the Playlists screen.
    init(_ playlist: Playlist) {
        self.init(id: playlist.id, preview: playlist)
    }
}

/// The album page's address: the album's id, and what the row that opened it already knew - drawn at once, while
/// the album loads (screens.md's album page). Only `id` decides which album; the rest is a head start.
struct AlbumRoute: Hashable {
    let id: String
    var name: String?
    var artist: String?
    var coverArt: String?
    var year: Int?
    /// The album's genre, as the opener knew it: the meta line's first part before the album answers (AlbumPage.tsx's
    /// `[shown?.genre, shown?.year, format]`, shown = album ?? preview), so the line only gains the format when it does.
    var genre: String?
    /// The album's MusicBrainz release id, as the opener knew it: what the page tells your library it opened with
    /// (MyLibraryState.opened - the web's preview's musicBrainzId).
    var musicBrainzId: String?
    /// (Phase 4, slice 4) The album artist's Navidrome id, as the opener knew it: the hero's artist line is their link
    /// before the album answers (ArtistLink - the web's `shown?.artistId`).
    var artistId: String?

    init(id: String, name: String? = nil, artist: String? = nil, coverArt: String? = nil, year: Int? = nil,
         genre: String? = nil, musicBrainzId: String? = nil, artistId: String? = nil) {
        self.id = id
        self.name = name
        self.artist = artist
        self.coverArt = coverArt
        self.year = year
        self.genre = genre
        self.musicBrainzId = musicBrainzId
        self.artistId = artistId
    }

    /// A Library row's album.
    init(_ album: IndexAlbum) {
        self.init(id: album.id, name: album.name, artist: album.artist, coverArt: album.coverArt, year: album.year,
                  genre: album.genre, musicBrainzId: album.musicBrainzId, artistId: album.artistId)
    }

    /// An album already loaded.
    init(_ album: Album) {
        self.init(id: album.id, name: album.name, artist: album.artist, coverArt: album.coverArt, year: album.year,
                  genre: album.genre, musicBrainzId: album.musicBrainzId, artistId: album.artistId)
    }

    /// A queue entry's album (Now Playing's Go to the album, Info's album line); nil when the track names none.
    init?(track: QueueTrack) {
        guard let id = track.albumId, !id.isEmpty else { return nil }
        self.init(id: id, name: track.album, artist: track.artist, coverArt: track.coverArt)
    }
}
