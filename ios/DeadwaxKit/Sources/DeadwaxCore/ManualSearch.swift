import Foundation

// Manual search, slice A1 (notes/ios.md "Manual search, slice A1"; the design is ~/Desktop/Code/deadwax-plans/manual-search.md,
// the server's half notes/downloads.md "Manual search (2.1.37, 2.1.38)"). James, 24 Nov: "let's add a manual search in
// the requests tab" - Soulseek by artist and album, including albums MusicBrainz doesn't have. Search opens the Choose a
// source page an album's Get opens, its folders ranked first by how closely their names fit the words (the server's
// `name_match`), and Get there is any Get - its download filed by its own tags. The iPhone and Mac app only: the web never
// asks one. Its rules and words are here, the phone's and the Mac's alike - none names the device (DeviceWordsTests holds
// both). (U8c - notes/ios.md "Search Soulseek's boxes, on a phone (U8c)"; James: "The manual search in requests should
// be boxes though") On a phone the Artist and Album boxes and Search are Requests' first row, where A1's Search Soulseek…
// row opened a form, and Search opens Choose a Source as a sheet over Requests; on the Mac they are Requests' toolbar's.

public enum ManualSearch {
    // MARK: the boxes

    /// What Search is to VoiceOver ("Search Soulseek, button"), on the phone's boxes and the Mac's toolbar alike - and
    /// the words the Mac's toolbar draws before its fields. (U8c) The phone's Search Soulseek… row, and the form it opened
    /// with its footer under the fields, are gone: the boxes are on Requests itself, and Choose a Source's subtitle says
    /// "Your own search · filed by its own tags".
    public static let title = "Search Soulseek"
    public static let artistField = "Artist"
    public static let albumField = "Album"
    public static let search = "Search"
    /// Why Search is off while deadwax can't be reached - (U8c) VoiceOver's hint on the phone's Search: the Sources
    /// sheet's own words.
    public static let offline = StoreLine.offline

    /// Search is on when both fields have words after trimming - the server refuses a manual question with either blank
    /// (400 "Type an artist and an album."), so the app never asks one.
    public static func canSearch(artist: String, album: String) -> Bool {
        !JSText.trim(artist).isEmpty && !JSText.trim(album).isEmpty
    }

    /// (U8c - App Design's Q14) The words in the two boxes, as typed. Choose a Source closed without a Get - Cancel,
    /// Close, a swipe - leaves them, to fix a typo and search again; a Get empties them, that search being done.
    public struct Words: Equatable, Sendable {
        public var artist: String
        public var album: String

        public init(artist: String = "", album: String = "") {
            self.artist = artist
            self.album = album
        }

        /// Search is on: both boxes with words (`canSearch`).
        public var searchable: Bool { ManualSearch.canSearch(artist: artist, album: album) }

        /// Choose a Source gone, `got` a source or not: emptied after a Get, else as they were.
        public mutating func ended(got: Bool) {
            if got { self = Words() }
        }

        /// (U8d's fix round - notes/ios.md "Search Soulseek in the side panel, on the Mac (U8d)") The same, where the
        /// boxes stay in reach beside the search's results (the Mac's, Sources in the side panel): emptied after a Get
        /// only while they still read what that search was asked with (`asked`), exactly as typed - edited since, they
        /// are words of a search not yet asked, and kept. A phone's boxes can't change under its sheet: `ended(got:)`.
        public mutating func ended(got: Bool, askedWith asked: Words) {
            if self == asked { ended(got: got) }
        }
    }

    // MARK: the results

    /// Choose a source's subtitle for a manual search, where an album's Get has its title and pressing.
    public static let subtitle = "Your own search \u{00B7} filed by its own tags"

    /// The server dropped the manual flag without a word (before deadwax 2.1.38, which echoes it): it would file the
    /// download by the typed words, written over every file's own album and artists - so every Get is off.
    public static func needsNewer(_ release: GetRelease, _ answer: FindCandidatesAnswer?) -> Bool {
        guard release.manual, let answer else { return false }
        return !answer.manual
    }

    /// Above the cards when `needsNewer`: for anyone, and for whoever runs deadwax (Access.seesDetail), the version.
    public static func tooOld(runs: Bool) -> String {
        runs ? "This needs deadwax 2.1.38 or later on the server." : "This needs a newer deadwax - ask whoever runs it."
    }

    /// Why Gets are off over the cards - and with the outcome, to VoiceOver - or nil.
    public static func tooOldLine(_ release: GetRelease, _ answer: FindCandidatesAnswer?, runs: Bool) -> String? {
        needsNewer(release, answer) ? tooOld(runs: runs) : nil
    }

    // MARK: Requests

    /// Where a row's edition goes, for a manual search's download: "OK Computer · manual search".
    public static let mark = "manual search"

    /// Under a manual search's Done row once it is filed: Edit album > Release can match it to a pressing (with Edit),
    /// else that it isn't matched.
    public static func doneFiled(edits: Bool) -> String {
        edits
            ? "Filed by its own tags. Edit album > Release can match it to a pressing."
            : "Filed by its own tags, not matched to a pressing."
    }

    /// (Slice A2) What a manual search's download was filed as (`filed_as`, server 2.1.40), when it names an album: the
    /// row's title and artist, and the sign it can be opened by its job. Nil for no album - the typed words stand.
    public static func filedAs(_ job: DownloadJob) -> FiledAs? {
        guard let filed = job.filedAs, !JSText.trim(filed.album).isEmpty else { return nil }
        return FiledAs(artist: JSText.trim(filed.artist), album: JSText.trim(filed.album))
    }

    /// A Done row's quiet line: `doneFiled` under a manual search's download this filed (RequestRow.ownTags), else nil.
    public static func doneLine(_ row: RequestRow, edits: Bool) -> String? {
        row.ownTags ? doneFiled(edits: edits) : nil
    }
}
