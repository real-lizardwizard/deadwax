import DeadwaxCore
import Testing

/// (U6b) A Mac Grid tile's words: what the pointer lights - under the cover alone. (7 Dec) And what a double-click
/// opens on: the whole tile, the cover included - the Library's covers open nothing full size - but an album's ▶.
struct MacGridTileTests {
    @Test func theWordsAreUnderTheCover() {
        // a 168 tile: its cover 168 square at its top, its words from 175 (7 under it)
        #expect(!MacGridTile.onWords(0, cover: 168))
        #expect(!MacGridTile.onWords(100, cover: 168), "the cover's: the pointer lights the words alone")
        #expect(!MacGridTile.onWords(167.9, cover: 168))
        #expect(MacGridTile.onWords(168, cover: 168), "the gap under the cover is the words'")
        #expect(MacGridTile.onWords(180, cover: 168))
        #expect(MacGridTile.onWords(220, cover: 168))
    }

    @Test func nothingIsTheWordsBeforeTheCoverIsMeasured() {
        // an album's cover is the tile's width, measured as it is laid out: until then a double-click opens nothing
        #expect(!MacGridTile.onWords(0, cover: 0))
        #expect(!MacGridTile.onWords(200, cover: 0))
        #expect(!MacGridTile.opens(x: 50, y: 0, cover: 0, play: true))
        #expect(!MacGridTile.opens(x: 50, y: 200, cover: 0, play: false))
    }

    @Test func aDoubleClickOnTheCoverOpensTheTile() {
        // (7 Dec - James: "Library only") the Library's Grids: the cover is the tile's own click, so a double-click on
        // it opens the album or the artist, as one on the words does
        #expect(MacGridTile.opens(x: 84, y: 0, cover: 168, play: true), "the cover's top")
        #expect(MacGridTile.opens(x: 84, y: 100, cover: 168, play: true), "the cover's middle")
        #expect(MacGridTile.opens(x: 160, y: 160, cover: 168, play: true), "the cover's bottom right")
        #expect(MacGridTile.opens(x: 84, y: 180, cover: 168, play: true), "the words")
        #expect(MacGridTile.opens(x: 84, y: 100, cover: 168, play: false), "an artist's picture")
        #expect(MacGridTile.opens(x: 10, y: 150, cover: 168, play: false), "an artist's tile has no ▶")
    }

    @Test func aDoubleClickOnTheAlbumsPlayButtonIsTheButtons() {
        // a 168 cover: the ▶ 28 square, 6 in from its left and bottom - x 6...34, y 134...162
        #expect(MacLook.coverPlaySize == 28 && MacLook.coverPlayInset == 6)
        #expect(!MacGridTile.opens(x: 6, y: 134, cover: 168, play: true))
        #expect(!MacGridTile.opens(x: 20, y: 148, cover: 168, play: true))
        #expect(!MacGridTile.opens(x: 34, y: 162, cover: 168, play: true))
        // just beside it: the cover's, the tile's own
        #expect(MacGridTile.opens(x: 5.9, y: 148, cover: 168, play: true))
        #expect(MacGridTile.opens(x: 34.1, y: 148, cover: 168, play: true))
        #expect(MacGridTile.opens(x: 20, y: 133.9, cover: 168, play: true))
        #expect(MacGridTile.opens(x: 20, y: 162.1, cover: 168, play: true))
    }
}
