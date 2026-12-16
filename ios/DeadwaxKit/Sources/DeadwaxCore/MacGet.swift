import Foundation

// (Mac Sources on the page, slice A - notes/ios.md "Sources on the album's page (S1, S2)"; App Design's brief of 15 Dec,
// MacSourcesPage.dc.html) The Mac's Get on the album you don't have's own page, where it was a tab of the side panel:
// Tracklist | Sources under the hero (`Tab`), only while a Get is open, Sources' tab saying how many folders Soulseek
// found (`found`) and Search Again at the row's right (`searchesAgain`).

public enum MacGet {
    /// The tabs under the hero while a Get is open: the page's own tracklist, and the Get's sources. The tab shown is the
    /// Get's (MacSourcesGet's `tab`), so another pressing chosen keeps it; a Get begins on Sources.
    public enum Tab: String, Sendable, CaseIterable {
        case list
        case sources
    }

    /// Sources' number: the folders Soulseek found, once it has answered - 0 when it found none. Nothing while it
    /// searches, for an error, or for the store's box (`boxed`: held or downloading whole, so nothing was searched).
    public static func found(pending: Bool, failed: Bool, folders: Int?, boxed: Bool) -> Int? {
        guard !pending, !failed, !boxed else { return nil }
        return folders
    }

    /// Search Again at the tab row's right, where SourcesPage offered it: while folders found are shown (its
    /// `foundFolders` - some found, none of the states above).
    public static func searchesAgain(_ found: Int?) -> Bool {
        (found ?? 0) > 0
    }

    /// The tab row's words: each tab's name the app's own.
    public enum Words {
        /// What VoiceOver calls the row of tabs.
        public static let spoken = "Tracklist and sources"
        /// (S3) Requests' row while your own search is open, Downloads | Sources; Sources the dock's word until S3.
        public static let spokenRequests = "Downloads and sources"
        public static let sources = "Sources"

        public static func tab(_ tab: Tab) -> String {
            switch tab {
            case .list: return Pressings.tracklist
            case .sources: return sources
            }
        }

        public static func requestsTab(_ tab: Tab) -> String { tab == .list ? "Downloads" : sources }
    }
}
