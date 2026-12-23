import Foundation
import Testing
@testable import DeadwaxCore

/// The library scan's album, decoded from the real route's own answer (Fixtures/library/scan.json, made by
/// ios/scripts/scan_answers.py and held to the route by tests/test_ios_edit_contract.py) - F4c: the release group its
/// files name, which Find Another Copy looks the album's pressing up by.
@Suite struct ScanAlbumTests {
    struct Fixture: Decodable {
        let scan: ScanAnswer
        /// The first of them as a server before the scan sent release groups sends it.
        let older: ScanAnswer
    }

    static func fixture() throws -> Fixture {
        try JSONDecoder().decode(Fixture.self, from: Fixtures.data("library/scan.json"))
    }

    @Test func theReleaseGroupIsReadOffARealScan() throws {
        let scan = try Self.fixture().scan
        #expect(scan.albums.count == 4)
        let dummy = try #require(scan.album(at: "Portishead/Dummy (1994)"))
        #expect(dummy.releaseGroupMbid == "5a1b2c3d-2222-4aaa-8bbb-000000000001")
        #expect(dummy.releaseMbid == "5a1b2c3d-1111-4aaa-8bbb-000000000001", "and the release beside it is its own")
        #expect(dummy.trackCount == 2 && dummy.formats == ["flac"] && dummy.totalSize > 0)
        let third = try #require(scan.album(at: "Portishead/Third (2008)"))
        #expect(!third.releaseMbid.isEmpty && third.releaseGroupMbid.isEmpty, "a release named and no album")
        let bits = try #require(scan.album(at: "Portishead/Bits"))
        #expect(bits.releaseMbid.isEmpty && bits.releaseGroupMbid.isEmpty)
    }

    @Test func aServerWithoutItIsReadAsNone() throws {
        let older = try Self.fixture().older
        let dummy = try #require(older.albums.first)
        #expect(dummy.path == "Portishead/Dummy (1994)" && dummy.trackCount == 2, "the rest is read as ever")
        #expect(dummy.releaseGroupMbid.isEmpty)
        // and one of the wrong shape is none too, never an album dropped
        let odd = try JSONDecoder().decode(ScanAlbum.self, from: Data(#"{"path": "A/B", "release_group_mbid": 7}"#.utf8))
        #expect(odd.releaseGroupMbid.isEmpty)
    }

    /// The folder's own spelling is kept to the code unit: an accent the folder writes as two characters is not turned
    /// into the one Swift calls equal to it - deadwax compares the bytes, and a replace names a folder by them.
    @Test func thePathIsTheFoldersOwnSpelling() throws {
        let scan = try Self.fixture().scan
        let debut = try #require(scan.albums.first { $0.album == "Debut" })
        let composed = debut.path.precomposedStringWithCanonicalMapping
        #expect(debut.path == composed, "the same to Swift")
        #expect(!WebText.same(debut.path, composed), "and not the same folder")
        #expect(scan.album(at: composed) == nil)
        #expect(scan.album(at: debut.path)?.releaseGroupMbid == "5a1b2c3d-2222-4aaa-8bbb-000000000003")
    }
}
