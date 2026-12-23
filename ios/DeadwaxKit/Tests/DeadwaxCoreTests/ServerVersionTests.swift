import Testing
@testable import DeadwaxCore

/// Which deadwax can be asked what, by the version /me says: one parse, read against each feature's own first version.
@Suite struct ServerVersionTests {
    /// What isn't a version, whatever is asked of it.
    static let junk: [String] = ["", "x", "3.0", "3", "3.0.14.1", "3.0.x", " 3.0.14", "3.0.14 ", "+3.0.14", "3..14",
                                 "v3.0.14", "3.0.\u{0661}4", "-3.0.14", "3.0.99999999999999999999"]

    /// Another copy is asked for from 3.0.14: the two before it name the folder and drop `replaces` from the download.
    @Test func anotherCopyIsAskedForFrom3014() {
        let answers: [(version: String, offered: Bool)] = [
            ("3.0.11", false), ("3.0.12", false), ("3.0.13", false), ("3.0.14", true), ("3.0.19", true),
            ("3.1.0", true), ("4.0.0", true), ("10.0.0", true), ("2.99.99", false), ("3.0.2", false),
            // a pre-release as the album files' columns read one: by the version it is a pre-release of
            ("3.0.14-player.2", true), ("3.0.13-player.9", false), ("3.1.0-player.1", true)
        ]
        for each in answers {
            #expect(ReplaceCopy.offered(version: each.version) == each.offered, "\(each.version)")
        }
        #expect(!ReplaceCopy.offered(version: nil))
        for version in Self.junk { #expect(!ReplaceCopy.offered(version: version), "\(version)") }
    }

    /// The album files' columns go by the same parse, from their own version.
    @Test func eachFeatureHasItsOwnFirstVersion() {
        for version in ["3.0.7", "3.0.13", "3.0.7-player.2"] {
            #expect(AlbumFilesWords.offered(version: version) && !ReplaceCopy.offered(version: version), "\(version)")
        }
        #expect(!AlbumFilesWords.offered(version: "3.0.6"))
        for version in Self.junk { #expect(!AlbumFilesWords.offered(version: version), "\(version)") }
    }
}
