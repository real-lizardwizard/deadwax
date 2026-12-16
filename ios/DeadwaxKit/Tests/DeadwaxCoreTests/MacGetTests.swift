import Foundation
import Testing
@testable import DeadwaxCore

/// (Mac Sources on the page, slice A - notes/ios.md "Sources on the album's page (S1, S2)") The Mac's Get on the album
/// you don't have's own page: Tracklist | Sources under the hero, Sources' number and Search Again at the row's right.
@Suite struct MacGetTests {
    @Test func theTabsAndTheirWords() {
        #expect(MacGet.Tab.allCases == [.list, .sources])
        #expect(MacGet.Tab.allCases.map(MacGet.Words.tab) == ["Tracklist", "Sources"])
        // each the app's own word for it, never retyped
        #expect(MacGet.Words.tab(.list) == Pressings.tracklist && MacGet.Words.tab(.sources) == MacGet.Words.sources)
        #expect(MacGet.Words.spoken == "Tracklist and sources")
        // (S3) Requests' row while your own search is open (MacSourcesRequests.dc.html)
        #expect(MacGet.Tab.allCases.map(MacGet.Words.requestsTab) == ["Downloads", "Sources"])
        #expect(MacGet.Words.spokenRequests == "Downloads and sources")
    }

    /// Sources' number: the folders found once Soulseek has answered - "0" for none (the readings App Design kept) - and
    /// none while it searches, for an error, or for the store's box, where nothing was searched.
    @Test func sourcesNumberIsTheFoldersFoundOnceAnswered() {
        #expect(MacGet.found(pending: false, failed: false, folders: 14, boxed: false) == 14)
        #expect(MacGet.found(pending: false, failed: false, folders: 0, boxed: false) == 0)
        #expect(MacGet.found(pending: true, failed: false, folders: nil, boxed: false) == nil)
        #expect(MacGet.found(pending: true, failed: false, folders: 14, boxed: false) == nil, "a re-run's old answer")
        #expect(MacGet.found(pending: false, failed: true, folders: nil, boxed: false) == nil)
        #expect(MacGet.found(pending: false, failed: false, folders: 3, boxed: true) == nil)
        #expect(MacGet.found(pending: false, failed: false, folders: nil, boxed: false) == nil, "no answer yet")
    }

    /// Search Again at the row's right where SourcesPage offered its own: while folders found are shown.
    @Test func searchAgainOnlyWithFoldersFound() {
        #expect(MacGet.searchesAgain(14) && MacGet.searchesAgain(1))
        #expect(!MacGet.searchesAgain(0) && !MacGet.searchesAgain(nil))
    }
}
