import Foundation

/// Play in one action (U3a, 3 Dec - notes/ios.md "Play in one action (U3a)"; the usability audit's "do first 7", as App
/// Design answered it): Play and Shuffle, the first two items of an album's menu wherever it is shown away from its page
/// - every album list's right-click on the Mac, the phone's long press on its album tiles and rows - and the Mac's play
/// button on a Grid tile's cover while the pointer is over it. They play what the album page's own Play and Shuffle play:
/// `songs` is the rule all of them call - the page's `playable` (AlbumView) included, since U3a's review - so the menus,
/// the button and the page can't drift.
public enum PlayInOneAction {
    /// Play's symbol in a menu: the SF Symbol of the player's own Play glyph (SharpGlyph.play's template).
    public static let playSymbol = SharpGlyph.play.template
    /// Shuffle's: the player's Shuffle key's.
    public static let shuffleSymbol = "shuffle"

    /// What Play and Shuffle take of an album's songs: every one while deadwax can be reached; while it can't, or with
    /// the album gone from the collection (`gone`), only those on this device (`here`, by song id), in the album's order
    /// - OfflineAlbum.playable, as the album page's. None: both are dimmed, and the button does nothing.
    public static func songs(_ songs: [Song], online: Bool, gone: Bool, here: (String) -> Bool) -> [Song] {
        guard !online || gone else { return songs }
        return OfflineAlbum.playable(songs, here: here)
    }
}
