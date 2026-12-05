import DeadwaxCore
import Testing

/// (U6b) A Mac Grid tile's words: what a double-click opens on and the pointer lights - under the cover alone.
struct MacGridTileTests {
    @Test func theWordsAreUnderTheCover() {
        // a 168 tile: its cover 168 square at its top, its words from 175 (7 under it)
        #expect(!MacGridTile.onWords(0, cover: 168))
        #expect(!MacGridTile.onWords(100, cover: 168), "the cover's: its click the viewer's, a double-click nothing")
        #expect(!MacGridTile.onWords(167.9, cover: 168))
        #expect(MacGridTile.onWords(168, cover: 168), "the gap under the cover is the words'")
        #expect(MacGridTile.onWords(180, cover: 168))
        #expect(MacGridTile.onWords(220, cover: 168))
    }

    @Test func nothingIsTheWordsBeforeTheCoverIsMeasured() {
        // an album's cover is the tile's width, measured as it is laid out: until then a double-click opens nothing
        #expect(!MacGridTile.onWords(0, cover: 0))
        #expect(!MacGridTile.onWords(200, cover: 0))
    }
}
