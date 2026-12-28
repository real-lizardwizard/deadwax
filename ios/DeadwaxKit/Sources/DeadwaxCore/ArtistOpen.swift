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

    /// (28 Dec - notes/ios.md "An artist's page never twice over itself (28 Dec)") An artist's page as it was asked for: by
    /// Navidrome's id, or by MusicBrainz's.
    public enum Asked: Equatable, Sendable {
        case library(id: String)
        case musicBrainz(mbid: String, name: String)
    }

    /// Whether `asked` is the artist whose page `top` is, so that it isn't pushed over itself: the same id, or - one by each
    /// kind of id - the MusicBrainz artist being, by the rule above, that library artist, by what is in hand as it is asked.
    /// With no list, or one from before they came, the MusicBrainz id of the library page's own answer says it (`kept`, by
    /// Navidrome's id). Over a page asked for by MusicBrainz's id it is what that page was drawn as, whatever is in hand
    /// since: the library artist whose own page it is (`drew`, by the MusicBrainz id), and nobody's for an artist you don't
    /// have. What can't be told isn't the same.
    public static func same(_ top: Asked, _ asked: Asked, artists: [Artist]?, index: OwnedIndex?,
                            kept: (String) -> String?, drew: (String) -> String?) -> Bool {
        switch (top, asked) {
        case (.library(let one), .library(let other)):
            return one == other
        case (.musicBrainz(let one, _), .musicBrainz(let other, _)):
            return one == other || (MBID.of(one) != nil && MBID.of(one) == MBID.of(other))
        case (.library(let id), .musicBrainz(let mbid, let name)):
            guard let artists, artists.contains(where: { (artist: Artist) -> Bool in artist.id == id }) else {
                return MBID.of(mbid) != nil && MBID.of(kept(id)) == MBID.of(mbid)
            }
            return SearchAlbums.libraryArtist(artists, mbid: mbid, index: index, name: name)?.id == id
        case (.musicBrainz(let mbid, _), .library(let id)):
            return drew(mbid) == id
        }
    }
}
