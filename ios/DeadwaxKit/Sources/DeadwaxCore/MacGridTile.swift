/// (U6b - notes/ios.md "The Mac's pointer (U6b)"; App Design's answers 9 and 10 of 4 Dec) Where on a Mac Grid tile its
/// words are: under its cover (an album's, as wide as the tile) or its picture (an artist's), which stands at the
/// tile's top. A double-click there opens the album or the artist, and the pointer there lights the words; on the cover
/// the click is the viewer's (U7a) and a double-click opens nothing - nor anywhere before the cover's side is known.
public enum MacGridTile {
    /// Whether a point `y` down a tile (its own top 0) is on its words: at or under its cover's side, `cover`.
    public static func onWords(_ y: Double, cover: Double) -> Bool {
        cover > 0 && y >= cover
    }
}
