import DeadwaxCore
import SwiftUI

/// The play button on a Grid tile's cover (Play in one action, U3a - App Design's answer 3 of 3 Dec; notes/ios.md "Play
/// in one action (U3a)"): drawn while the pointer is over the tile (AlbumRightClick, given it by Platform's Mac half for a
/// tile - the Albums grid, and Downloaded's while deadwax can't be reached; LibraryTile, wherever the Mac draws one).
///
/// - Square, as everything since 1 Dec, never round: MacLook.coverPlaySize wide, MacLook.coverPlayInset in from the
///   cover's left and bottom edges; its ground the page's (DWPalette.bg) at MacLook.coverPlayGround, so it reads over
///   any cover; the glyph the player bar's Play (SharpSymbol(.play)) in the accent, MacLook.coverPlayGlyph.
/// - The fetch is the right-click's own, on its rest (AlbumMenuAsk). (11 Dec, James: "the play button doesn't appear
///   fully for a moment") At full strength from the first: a click plays the album from its first song - in the click
///   with the songs in hand, else once they come, dimmed meanwhile with no spinner (AlbumRightClick's `clicked`) - never
///   passed to the tile under it. The rest of the tile is as it was - a click on the cover outside it is the tile's own
///   (7 Dec, never the cover viewer): it selects the album in the Albums Grid (U6b), and opens it in Downloaded's.
/// - Drawn in the cover's own overlay (TileCoverPlay, at its bottom-left): nothing measured.
/// - Not an accessibility element of its own: the tile's actions are Play and Shuffle (AlbumRightClick).
struct MacCoverPlay: View {
    let play: CoverPlay

    /// AlbumRightClick's `cover`, for a tile (Platform's Mac half).
    static func drawn(_ play: CoverPlay) -> AnyView {
        AnyView(MacCoverPlay(play: play))
    }

    var body: some View {
        let size = CGFloat(MacLook.coverPlaySize)
        Button {
            play.play()
        } label: {
            SharpSymbol(.play)
                .font(Typeface.symbol(size: CGFloat(MacLook.coverPlayGlyph)))
                .foregroundStyle(DWPalette.acc)
                .frame(width: size, height: size)
                .background(DWPalette.bg.opacity(MacLook.coverPlayGround), in: DWCorners.buttonShape)
                .contentShape(DWCorners.buttonShape)
                // (11 Dec) this tile's click taken, waiting for the songs: dimmed until it plays, fails or is replaced
                .opacity(play.waiting ? DWPalette.off : 1)
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
        .padding(.leading, CGFloat(MacLook.coverPlayInset))
        .padding(.bottom, CGFloat(MacLook.coverPlayInset))
    }
}
