import Foundation

/// What the Apple TV's Home shows (notes/ios.md "The Apple TV, T1: its own screens, slice C"): Pinned, Recently Added and
/// Recently Played - three of the web Home's (ui/src/app/Home.tsx, lib/home.ts), by its rules. The phone and the Mac have
/// no Home.
public enum HomeShelves {
    /// How many albums a shelf shows - the web's RECENT_COUNT.
    public static let count = 20

    /// Pinned: the person's pins in their own order, albums and artists together. One that can't be opened is left out
    /// (App Design, 25 Dec): an album gone or not to be found, and an artist deadwax has nothing of, whose page a TV hasn't.
    /// An artist pinned before any album of theirs came has no id of Navidrome's in the pin, then or later: theirs is found
    /// in `artists`, by MusicBrainz's, as the phone finds it (PinShelf.artists).
    public static func pinned(_ pins: [Pin]?, artists: [Artist]) -> [Pin] {
        let found = Dictionary(PinShelf.artists(pins, in: artists, finding: false).map { ($0.id, $0) },
                               uniquingKeysWith: { (first: PinShelf.PinnedArtist, _: PinShelf.PinnedArtist) in first })
        return (pins ?? []).compactMap { (pin: Pin) -> Pin? in
            if pin.kind == .album { return pin.navidromeId != nil && pin.state == .present ? pin : nil }
            if pin.navidromeId != nil { return pin }
            guard let one = found[pin.key], one.listed else { return nil }
            return Pin(kind: .artist, ref: pin.ref, label: pin.label, navidromeId: one.artist.id,
                       cover: pin.cover ?? one.artist.coverArt, mbid: pin.mbid)
        }
    }

    /// Whether `pinned` has anyone to look for in the artists' list - with nobody, it isn't asked for.
    public static func looksForArtists(_ pins: [Pin]?) -> Bool {
        (pins ?? []).contains { (pin: Pin) -> Bool in pin.kind == .artist && pin.navidromeId == nil }
    }

    /// Recently Added: the newest of the list in hand, as the Library's own order by that name has them.
    public static func added(_ shelf: Shelf, by: AddedBy) -> [IndexAlbum] {
        shelf.sorted(.newest, by: by).prefix(count).map { (place: Int) -> IndexAlbum in shelf.albums[place] }
    }

    /// Recently Played: Navidrome's own order, the latest first, each album once (lib/home.ts recentlyPlayed).
    public static func played(_ albums: [IndexAlbum]) -> [IndexAlbum] {
        var seen: Set<String> = []
        return Array(albums.filter { (album: IndexAlbum) -> Bool in seen.insert(album.id).inserted }.prefix(count))
    }
}

/// Home's rows, from the top.
public enum HomeRow: Int, Sendable, Comparable {
    case pinned, added, played

    public static func < (one: HomeRow, other: HomeRow) -> Bool { one.rawValue < other.rawValue }
}

/// What Home's rows hold.
public struct HomeRows: Sendable, Equatable {
    public let pinned: [Pin]
    public let added: [IndexAlbum]
    public let played: [IndexAlbum]

    public init(pinned: [Pin] = [], added: [IndexAlbum] = [], played: [IndexAlbum] = []) {
        self.pinned = pinned
        self.added = added
        self.played = played
    }

    /// What is drawn after these: `now` - but with the remote in a row (`held`), what is drawn stays, so no tile goes from
    /// under it and no row comes in over it. A row that wasn't there yet may still come in under it.
    public func next(_ now: HomeRows, held: HomeRow?) -> HomeRows {
        guard let held else { return now }
        func row<Tile>(_ row: HomeRow, _ tiles: KeyPath<HomeRows, [Tile]>) -> [Tile] {
            let drawn = self[keyPath: tiles]
            return drawn.isEmpty && row > held ? now[keyPath: tiles] : drawn
        }
        return HomeRows(pinned: row(.pinned, \.pinned), added: row(.added, \.added), played: row(.played, \.played))
    }
}

/// `GET /deadwax/navidrome/albums`: one page of albums, in the order asked for.
public struct AlbumsPage: Decodable, Sendable, Equatable {
    public let albums: [IndexAlbum]
}

extension DeadwaxClient {
    /// The albums the person signed in played last, the latest first - none is an empty list.
    public func recentlyPlayed() async throws -> [IndexAlbum] {
        let page = try await call(Routes.albums, as: AlbumsPage.self,
                                  query: [("order", "recent"), ("size", String(HomeShelves.count))])
        return HomeShelves.played(page.albums)
    }
}
