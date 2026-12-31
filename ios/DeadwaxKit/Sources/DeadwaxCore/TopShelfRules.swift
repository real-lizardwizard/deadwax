import Foundation

/// What deadwax puts on its Top Shelf (Shelf/TopShelf.swift is what its extension knows too).
public extension TopShelf {
    /// What a cover is asked at: a square there is 608 points on focus, drawn at 1x by an Apple TV HD.
    static let pixels = CoverSize.hero

    /// An album to put on it, and the cover whose picture its file is to be.
    struct Wanted: Sendable, Equatable {
        public let album: Album
        public let cover: String?
    }

    /// Home's Recently Played as the Top Shelf has it: the first 12, less any whose id no address can carry. A cover's file is
    /// named by the album and the cover's own id, so another cover is another file.
    static func wanted(_ played: [IndexAlbum]) -> [Wanted] {
        played.filter { (album: IndexAlbum) -> Bool in TopShelfAddress.of(album: album.id) != nil }
            .prefix(most)
            .map { (album: IndexAlbum) -> Wanted in
                let cover = album.coverArt.flatMap { (id: String) -> String? in id.isEmpty ? nil : id }
                return Wanted(album: Album(id: album.id, name: album.name ?? "",
                                           picture: cover.map { "\(album.id)-\(SessionFile.fnv1a($0)).jpg" }),
                              cover: cover)
            }
    }

    /// The middle of a picture, square: what of it PictureFill shows.
    static func middle(width: Int, height: Int) -> (x: Int, y: Int, side: Int) {
        let side = min(width, height)
        return ((width - side) / 2, (height - side) / 2, side)
    }
}

/// An album pressed on the Top Shelf, until its page is opened or it is let go: opened in the app; kept while deadwax is asked who
/// this is, one at most, the newest; let go under a sign-in or anything else in the app's place.
public struct TopShelfPress: Sendable, Equatable {
    public enum Place: Sendable { case app, asking, elsewhere }

    /// An album to open - and, Play having been pressed on it, until when its page may start it (30 seconds on, ruling SP-3).
    public struct Pressed: Sendable, Equatable {
        public let album: String
        public fileprivate(set) var until: Double?
    }

    private var kept: Pressed?

    public init() {}

    /// The album to open now.
    public mutating func pressed(_ album: String, plays: Bool, in place: Place, at now: Double) -> Pressed? {
        kept = Pressed(album: album, until: plays ? now + 30 : nil)
        return moved(to: place)
    }

    /// Where the app is has changed: the album to open now.
    public mutating func moved(to place: Place) -> Pressed? {
        guard place != .asking else { return nil }
        defer { kept = nil }
        return place == .app ? kept : nil
    }

    /// deadwax has left the front: the one kept only opens its page now.
    public mutating func left() { kept?.until = nil }
}
