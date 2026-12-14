import Foundation

/// (One artist page on the Mac, 14 Dec - notes/ios.md "One artist page on the Mac (14 Dec)") Which page an artist known
/// by MusicBrainz opens on: their own, when the library has them (SearchAlbums.libraryArtist, the web's
/// libraryArtistFor), else the page for an artist you don't have. Decided at once with the library's artists and
/// `/library/owned` both in hand; else nil - nothing drawn - until `waited` (SearchPacing.ownedWaitMs) or with deadwax
/// out of reach, when nothing more is coming: then by what is in hand, no list meaning theirs.
public enum ArtistOpen {
    public enum Page: Equatable, Sendable {
        case library(Artist)
        case theirs
    }

    public static func page(_ artists: [Artist]?, index: OwnedIndex?, mbid: String, name: String, online: Bool,
                            waited: Bool) -> Page? {
        guard (artists != nil && index != nil) || waited || !online else { return nil }
        let found = SearchAlbums.libraryArtist(artists ?? [], mbid: mbid, index: index, name: name)
        return found.map { (artist: Artist) -> Page in .library(artist) } ?? .theirs
    }
}
