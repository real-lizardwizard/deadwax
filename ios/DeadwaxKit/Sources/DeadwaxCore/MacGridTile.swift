/// (U6b - notes/ios.md "The Mac's pointer (U6b)"; App Design's answers 9 and 10 of 4 Dec) Where on a Mac Grid tile its
/// words are: under its cover (an album's, as wide as the tile) or its picture (an artist's), which stands at the
/// tile's top. The pointer there lights the words.
/// (7 Dec - James: "clicking on the album art in the library shouldn't pull it up big, that was a mistake", "Library
/// only"; notes/ios.md "The Library's covers don't open full size (7 Dec)") The Grids are the Library's, so a tile's
/// cover or picture is the tile's own click again, as its words are: a click selects, and a double-click anywhere on
/// the tile opens it (`opens`) - but on an album's ▶, whose clicks are the ▶'s, and nowhere before the cover's side is
/// known.
public enum MacGridTile {
    /// Whether a point `y` down a tile (its own top 0) is on its words: at or under its cover's side, `cover`.
    public static func onWords(_ y: Double, cover: Double) -> Bool {
        cover > 0 && y >= cover
    }

    /// Whether a double-click at `x` across and `y` down a tile (its own top left 0, 0) opens it: anywhere on the
    /// tile - cover, picture or words - once its cover's side, `cover`, is known, but the ▶'s square when the tile
    /// draws one (`play`: an album's, MacLook.coverPlaySize wide, MacLook.coverPlayInset in from the cover's left and
    /// bottom edges - MacCoverPlay's own place). An artist's tile has no ▶.
    public static func opens(x: Double, y: Double, cover: Double, play: Bool) -> Bool {
        guard cover > 0 else { return false }
        guard play else { return true }
        let inset = MacLook.coverPlayInset
        let side = MacLook.coverPlaySize
        let onPlay = x >= inset && x <= inset + side && y >= cover - inset - side && y <= cover - inset
        return !onPlay
    }
}
