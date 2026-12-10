import Foundation

// (A4a - notes/ios.md "The artist's own search, A4a (9 Dec)") The artist page's own search, as the web's 2.1.80 has it:
// lib/artistPage.ts's page search (titleWords, titleHolds, rowsCalled, rowPlace, rowsInPlace, songsBy and the words),
// lib/searchQuery.ts's artistSongQuery, and app/ArtistPage.tsx's two halves of songs - yours from the library's own
// search, kept to the artist; theirs from MusicBrainz's song search by their id - each latest-only, with how they were
// laid out, and the session's keeping of all of it for twenty artists. Held to the web by artist-vectors.json's `find`
// (ios/scripts/export-artist-vectors.cjs), and by ArtistFindTests.

/// The artist page's own search: their albums, singles and EPs, and their songs, for the words in its box.
public enum ArtistFind {
    // MARK: the rules

    /// A title - or the box - as the words the search goes by (`titleWords`): accents and case folded as names are, "&"
    /// read as "and", an apostrophe closed up, anything else that is no letter or digit a gap. Every word kept.
    public static func titleWords(_ text: String?) -> [String] {
        let scalars = JSText.lowercased(Array((text ?? "").decomposedStringWithCompatibilityMapping.unicodeScalars
            .filter { !Fold.isMark($0) }))
        var words: [String] = []
        var word = String.UnicodeScalarView()
        func end() {
            if !word.isEmpty { words.append(String(word)) }
            word = String.UnicodeScalarView()
        }
        for scalar in scalars {
            switch scalar.value {
            //? [’‘`´'] closed up
            case 0x2019, 0x2018, 0x60, 0xB4, 0x27: continue
            //? "&" as " and ": a word of its own
            case 0x26:
                end()
                words.append("and")
            default:
                if Fold.isLetterOrNumber(scalar) { word.append(scalar) } else { end() }
            }
        }
        end()
        return words
    }

    /// Whether a title holds the words typed (`titleHolds`, `typed` the box's titleWords): each a word of the title, but
    /// the last - still being typed - which need only begin one. None typed: nothing holds them.
    public static func titleHolds(_ title: String?, _ typed: [String]) -> Bool {
        guard let last = typed.last else { return false }
        let words = titleWords(title).map { Array($0.utf16) }
        let whole = typed.dropLast().allSatisfy { (word: String) -> Bool in words.contains(Array(word.utf16)) }
        return whole && words.contains { (word: [UInt16]) -> Bool in word.starts(with: last.utf16) }
    }

    /// The rows whose title holds the box's words, in the page's order (`rowsCalled`) - none for a box with no word.
    public static func rowsCalled<Row>(_ rows: [Row], _ text: String, title: (Row) -> String?) -> [Row] {
        let typed = titleWords(text)
        guard !typed.isEmpty else { return [] }
        return rows.filter { titleHolds(title($0), typed) }
    }

    /// What a found row keeps its place by (`rowPlace`): the album you have, else its key.
    public static func rowPlace(key: String, albumId: String?) -> String {
        guard let albumId, !albumId.isEmpty else { return key }
        return "album:\(albumId)"
    }

    /// The found rows laid out so nothing drawn moves (`rowsInPlace`): those drawn for the words before (`drawn`, their
    /// places in order) keep that order, and a row a list brought since goes under them, in the page's order among the
    /// new.
    public static func rowsInPlace<Row>(_ rows: [Row], drawn: [String], place: (Row) -> String) -> [Row] {
        //? `new Map(drawn.map(...))`: a place drawn twice goes by its last
        var at: [String: Int] = [:]
        for (index, id) in drawn.enumerated() { at[id] = index }
        //? a stable sort: rows of one place - the new ones - stay in the order they came
        return rows.enumerated().sorted { (a: (offset: Int, element: Row), b: (offset: Int, element: Row)) -> Bool in
            let one = at[place(a.element)] ?? drawn.count, other = at[place(b.element)] ?? drawn.count
            return one != other ? one < other : a.offset < b.offset
        }.map(\.element)
    }

    /// The library's songs kept to the artist (`songsBy`): one carrying Navidrome's artist id is theirs when it is the
    /// page's artist's (never by a name another shares); one carrying none, when its artist's name is theirs, folded.
    public static func songsBy(_ songs: [Song], id: String?, name: String?) -> [Song] {
        let folded = Array(Fold.key(name).utf16)
        return songs.filter { (song: Song) -> Bool in
            if let own = song.artistId, !own.isEmpty { return id.map { own.utf16.elementsEqual($0.utf16) } ?? false }
            return !folded.isEmpty && Array(Fold.key(song.artist).utf16) == folded
        }
    }

    /// One artist's songs by words of their titles (`artistSongQuery`): `arid:<id> AND recording:(<terms>)`, each word
    /// quoted - the last, while it is still typed (no space after it, no Return), as a folded prefix with `*`. Nil for no
    /// MusicBrainz id or no words.
    public static func songQuery(mbid: String?, _ text: String, entered: Bool = false) -> String? {
        let words = SearchReading.words(text)
        guard let id = MBID.of(mbid), !words.isEmpty else { return nil }
        let typing = !entered && !(text.unicodeScalars.last.map(JSText.isTrimmed) ?? false)
        let terms = words.enumerated().map { (at: Int, word: String) -> String in
            (typing && at == words.count - 1 ? prefixTerm(word) : nil) ?? SearchReading.quoteTerm(word)
        }
        return "arid:\(id) AND recording:(\(terms.joined(separator: " ")))"
    }

    /// A half-typed word as a `*` term (`prefixTerm`): lower case; Latin with its accents off, any other script as typed;
    /// nil for a word that isn't letters and digits alone.
    static func prefixTerm(_ word: String) -> String? {
        let lower = JSText.lowercased(Array(word.unicodeScalars))
        let plain = String(String.UnicodeScalarView(lower)).decomposedStringWithCompatibilityMapping.unicodeScalars
            .filter { !Fold.isMark($0) }
        if !plain.isEmpty, plain.allSatisfy({ (scalar: Unicode.Scalar) -> Bool in
            (scalar.value >= 0x61 && scalar.value <= 0x7A) || (scalar.value >= 0x30 && scalar.value <= 0x39)
        }) {
            return String(String.UnicodeScalarView(plain)) + "*"
        }
        guard !lower.isEmpty, lower.allSatisfy(Fold.isLetterOrNumber) else { return nil }
        return String(String.UnicodeScalarView(lower)) + "*"
    }

    /// Whether a question is this artist's (`theirOwn`): another chosen ("Which artist is this?") asks anew.
    public static func isTheirs(_ query: String, mbid: String?) -> Bool {
        guard let mbid, !mbid.isEmpty else { return false }
        return query.utf16.starts(with: "arid:\(JSText.lowercase(mbid)) ".utf16)
    }

    // MARK: the albums found

    /// How the albums found were laid out for the words (`foundLaid`).
    public struct Laying: Sendable, Equatable {
        public let text: String
        public let ids: [String]
    }

    /// The page's rows found for the words, laid out after `before` (nothing drawn moves), and the laying to keep.
    public static func found(_ rows: [ArtistJoin.Row], words: String, before: Laying?) -> (rows: [ArtistJoin.Row], laid: Laying) {
        lay(rowsCalled(rows, words, title: \.title), words: words, before: before, place: place)
    }

    /// The page's rows found for the words, in the page's order - before the page's own rows can be drawn, when nothing
    /// is laid out yet.
    public static func called(_ rows: [ArtistJoin.Row], words: String) -> [ArtistJoin.Row] {
        rowsCalled(rows, words, title: \.title)
    }

    public static func found(_ rows: [MBArtistPage.Row], words: String, before: Laying?) -> (rows: [MBArtistPage.Row], laid: Laying) {
        lay(rowsCalled(rows, words, title: \.title), words: words, before: before) { (row: MBArtistPage.Row) -> String in
            rowPlace(key: row.key, albumId: nil)
        }
    }

    /// An artist page's row's place: an album of yours by its id, one of theirs by its key.
    public static func place(_ row: ArtistJoin.Row) -> String {
        switch row {
        case .yours(let mine): return rowPlace(key: mine.key, albumId: mine.albumId)
        case .theirs(let other): return rowPlace(key: other.key, albumId: nil)
        }
    }

    static func lay<Row>(_ called: [Row], words: String, before: Laying?, place: (Row) -> String) -> (rows: [Row], laid: Laying) {
        let rows = rowsInPlace(called, drawn: before?.text == words ? before?.ids ?? [] : [], place: place)
        return (rows, Laying(text: words, ids: rows.map(place)))
    }

    /// What the search says under the albums found, as the web's foot has it.
    public enum AlbumsFoot: Sendable, Equatable {
        /// "Searching their albums…": the page's rows or MusicBrainz's lists still to come.
        case asking
        /// A list couldn't be had - MusicBrainz away (`albums`: their albums' list, else their singles and EPs') - with
        /// Try again.
        case away(albums: Bool)
        /// Another failure, said through ErrorWords, with Try again.
        case failed(any Error)
        /// None found, and where a list was cut - each line under the rows.
        case said([String])

        public static func == (a: AlbumsFoot, b: AlbumsFoot) -> Bool {
            switch (a, b) {
            case (.asking, .asking), (.failed, .failed): return true
            case (.away(let one), .away(let other)): return one == other
            case (.said(let one), .said(let other)): return one == other
            default: return false
            }
        }
    }

    /// The albums' foot: `busy` still looking; a list's trouble (their albums', then their singles and EPs'); else none
    /// found ("for “back”", by what was looked through: `known`) and the cut at 500.
    public static func albumsFoot(_ words: String, busy: Bool, albums: MBArtistPage.List.Trouble?,
                                  singles: MBArtistPage.List.Trouble?, found: Int, known: Bool, personal: Bool,
                                  cutAlbums: Bool, cutSingles: Bool) -> AlbumsFoot {
        if busy { return .asking }
        if let trouble = albums ?? singles {
            if case .failed(let error) = trouble { return .failed(error) }
            return .away(albums: albums != nil)
        }
        var lines: [String] = []
        if found == 0 { lines.append(ArtistFindWords.noAlbums(words, known: known, personal: personal)) }
        if cutAlbums || cutSingles { lines.append(ArtistFindWords.cut(albums: cutAlbums, singles: cutSingles)) }
        return .said(lines)
    }

    /// (A4a's fix round) Whether the library's artist's albums found are drawn (the web's `drawRows` for the search):
    /// offline, what is here at once - nothing more lands; online, once the page's rows may draw - MusicBrainz's
    /// (`ArtistJoin.drawsTheirs`) and who they are known (their answer, or its failure) - and none before. So every row
    /// drawn is laid (`found`), and one a list brings later goes under it.
    public static func drawsFound(online: Bool, theirs: Bool, known: Bool) -> Bool {
        !online || (theirs && known)
    }

    /// Whether the albums found are still being looked for (the web's `findBusy`): online, until they may be drawn and
    /// MusicBrainz's every list has answered or failed (`settled`) - never "none of their albums" before.
    public static func findBusy(online: Bool, draws: Bool, settled: Bool) -> Bool {
        online && (!draws || !settled)
    }

    // MARK: the songs found

    /// A half's state (YourSongs', TheirSongs').
    public enum State: String, Sendable, Equatable {
        case idle, asking, done, failed
    }

    /// Your songs by them for the words.
    public struct Yours: Sendable {
        public var state: State = .idle
        public var text = ""
        public var songs: [Song] = []
        public var error: (any Error)?
    }

    /// Their songs on MusicBrainz for the words: the question asked, its songs, how many recordings it brought and how
    /// many MusicBrainz has.
    public struct Theirs: Sendable {
        public var state: State = .idle
        public var text = ""
        public var query = ""
        public var songs: [FoundSong]?
        public var recordings = 0
        public var count: Int?
        public var error: (any Error)?
    }

    /// The library's songs as a page made afresh begins with them (ArtistPage.tsx's `yoursBack`): an answer in hand,
    /// else nothing - asked again.
    public static func yoursBack(_ was: Yours) -> Yours {
        was.state == .done ? was : Yours()
    }

    /// MusicBrainz's songs as a page made afresh begins with them: an answer in hand as it was, else nothing - a question
    /// that was out or had failed is asked as freshly typed words are (the pacing). (second fix round) Not the web's
    /// `theirsBack`, which makes such a question one being asked: the web asks it in the same pass, while here the ask
    /// waits for who they are and for deadwax in reach, so an owed question couldn't be told from one that is out -
    /// `.asking` means a request is out (`Halves.askTheirs`), and nothing else.
    public static func theirsBack(_ was: Theirs) -> Theirs {
        was.state == .done ? was : Theirs()
    }

    /// How a page is come back to (the model's `back`): made afresh from the session (`made` - its halves as
    /// `Halves.resume()` has them, nothing out) or shown again with its model alive (`shown`).
    public enum Back: String, Sendable, Equatable {
        case made, shown
    }

    /// (second fix round) A page come back to, as it is paced: acted on only with deadwax in reach (`now`), else left for
    /// the first pacing that is (`left`) - out of reach nothing can be asked.
    public static func pacing(_ back: Back?, online: Bool) -> (now: Back?, left: Back?) {
        online ? (back, nil) : (nil, back)
    }

    /// Whether a failure is offered Try Again: every one but MusicBrainz refusing the words (a 422).
    public static func offersAgain(_ error: (any Error)?) -> Bool {
        (error as? APIFailure)?.status != 422
    }

    /// How the songs were laid out for the words (`laid`): whether yours went under MusicBrainz's - the library late.
    public struct Laid: Sendable, Equatable {
        public let text: String
        public let yoursLast: Bool
    }

    /// The two halves, each latest-only: an answer counts only when it is its half's newest ask's.
    public struct Halves: Sendable {
        public private(set) var yours = Yours()
        public private(set) var theirs = Theirs()
        private var yourAsks = 0
        private var theirAsks = 0

        public init() {}

        /// Your songs asked for the words (`askYours`): its number - nil when they are asked or in hand already, or
        /// failed and not asked `again`.
        public mutating func askYours(_ text: String, again: Bool = false) -> Int? {
            if yours.text == text && (yours.state == .asking || yours.state == .done || (yours.state == .failed && !again)) {
                return nil
            }
            yourAsks += 1
            yours = Yours(state: .asking, text: text)
            return yourAsks
        }

        public mutating func yoursAnswered(_ ask: Int, _ songs: [Song]) -> Bool {
            guard ask == yourAsks else { return false }
            yours = Yours(state: .done, text: yours.text, songs: songs)
            return true
        }

        public mutating func yoursFailed(_ ask: Int, _ error: any Error) -> Bool {
            guard ask == yourAsks, !APIFailure.isCancellation(error) else { return false }
            yours = Yours(state: .failed, text: yours.text, error: error)
            return true
        }

        /// Your songs called off and let go - the box emptied.
        public mutating func letGoYours() {
            yourAsks += 1
            yours = Yours()
        }

        /// Their songs asked for a question (`askSongs`): its number - nil when it is out or answered already, unless
        /// `again`. Words the same keep what was drawn for them meanwhile. The one way to `.asking`: a number given is a
        /// request its caller starts at once.
        public mutating func askTheirs(_ text: String, query: String, again: Bool = false) -> Int? {
            if !again && theirs.query == query && (theirs.state == .asking || theirs.state == .done) { return nil }
            theirAsks += 1
            let same = theirs.text == text
            theirs = Theirs(state: .asking, text: text, query: query, songs: same ? theirs.songs : nil,
                            recordings: same ? theirs.recordings : 0, count: same ? theirs.count : nil)
            return theirAsks
        }

        /// MusicBrainz's answer taken (`takeSongs`) - an ask's (its number), or (nil) one kept this session, any ask out
        /// let go. False for an older ask's.
        public mutating func take(_ text: String, query: String, _ found: SongSearchAnswer, ask: Int? = nil) -> Bool {
            if let ask {
                guard ask == theirAsks else { return false }
            } else {
                theirAsks += 1
            }
            theirs = Theirs(state: .done, text: text, query: query, songs: SongSearch.group(found.recordings),
                            recordings: found.recordings.count, count: found.count)
            return true
        }

        public mutating func theirsFailed(_ ask: Int, _ error: any Error) -> Bool {
            guard ask == theirAsks, !APIFailure.isCancellation(error) else { return false }
            theirs = Theirs(state: .failed, text: theirs.text, query: theirs.query, error: error)
            return true
        }

        /// Their songs called off and let go (`dropSongs`).
        public mutating func dropTheirs() {
            theirAsks += 1
            if theirs.state != .idle { theirs = Theirs() }
        }

        /// The halves as a page made afresh from the session begins with them (`yoursBack`, `theirsBack`): an answer in
        /// hand stands, anything else is nothing - nothing is out for the page, so nothing is said to be.
        public mutating func resume() {
            yours = ArtistFind.yoursBack(yours)
            theirs = ArtistFind.theirsBack(theirs)
        }

        /// What a page come back to asks at once, deadwax in reach (`yours`; `theirs`, the question to ask), changing
        /// nothing. Made afresh (its halves resumed as it was made - the model's init): your songs not in hand - their
        /// question, if one was out or had failed, is asked as freshly typed words, by the pacing. Shown again with its
        /// model alive: what Try Again would offer (`tryAgain`). Either way anything this page has out is left alone.
        public mutating func cameBack(_ back: Back, _ text: String, mbid: String?) -> (yours: Bool, theirs: String?) {
            guard back == .made else { return tryAgain(text, mbid: mbid) }
            return (!(yours.text == text && yours.state == .done), nil)
        }

        /// (second fix round) Just what the songs' Try Again offers for the words: your songs, failed for them;
        /// MusicBrainz's question, failed for them and this artist's, unless it refused the words (`offersAgain`, as
        /// the foot has it). Nothing out is named, and nothing changes.
        public func tryAgain(_ text: String, mbid: String?) -> (yours: Bool, theirs: String?) {
            let theirsAgain = theirs.text == text && theirs.state == .failed && ArtistFind.isTheirs(theirs.query, mbid: mbid)
                && ArtistFind.offersAgain(theirs.error)
            return (yours.text == text && yours.state == .failed, theirsAgain ? theirs.query : nil)
        }

        /// (second fix round) MusicBrainz refused the words (a 422 - no Try Again, by design): a page shown again asks
        /// them neither by `tryAgain` nor by its pacing.
        public func refused(_ text: String, mbid: String?) -> Bool {
            theirs.text == text && theirs.state == .failed && ArtistFind.isTheirs(theirs.query, mbid: mbid)
                && !ArtistFind.offersAgain(theirs.error)
        }

        /// What MusicBrainz's half does as the box changes (`query`: the box's question): nothing to ask by - let go;
        /// what is out or answered for it stands - or, the box as it was (`sameBox`), what is for its words; else ask
        /// (a kept answer taken, or after the pause, or let go for other words).
        public enum Step: String, Sendable, Equatable {
            case drop, stand, ask
        }

        public func step(_ text: String, query: String?, mbid: String?, sameBox: Bool) -> Step {
            guard let query else { return .drop }
            let live = theirs.state == .asking || theirs.state == .done
            if sameBox && theirs.text == text && ArtistFind.isTheirs(theirs.query, mbid: mbid) && live { return .stand }
            return theirs.query == query && live ? .stand : .ask
        }

        /// What says a pressing you hold has a song: your songs for the words.
        public func heard(_ words: String) -> [Song]? {
            yours.text == words && yours.state == .done ? yours.songs : nil
        }

        /// The songs as drawn for the box as it stands (`words`, trimmed): see Reading.
        public func read(_ words: String, mbid: String?, yoursAsked: Bool, yoursLate: Bool, laid: Laid?,
                         index: OwnedIndex?, pressings: [String: [PageRelease]]) -> Reading {
            Reading(self, words: words, mbid: mbid, yoursAsked: yoursAsked, yoursLate: yoursLate, laid: laid,
                    index: index, pressings: pressings)
        }
    }

    /// What each half says of the box as it stands - an answer for other words, or (MusicBrainz's) another artist's,
    /// never drawn under these - the rows (yours first, then MusicBrainz's less those, as Search's Songs), how they were
    /// laid, and what the section says under them.
    public struct Reading: Sendable {
        public let rows: [SearchRow]
        /// How many of `rows` are the library's.
        public let mine: Int
        public let laid: Laid?
        public let asking: Bool
        public let yoursFailed: (any Error)?
        public let foot: SongsFoot

        init(_ halves: Halves, words: String, mbid: String?, yoursAsked: Bool, yoursLate: Bool, laid before: Laid?,
             index: OwnedIndex?, pressings: [String: [PageRelease]]) {
            let searching = !words.isEmpty
            let yours = halves.yours, theirs = halves.theirs
            let yoursFor: Yours? = searching && yours.text == words ? yours : nil
            let yoursSettled = !yoursAsked || yoursFor?.state == .done || yoursFor?.state == .failed
            let yourSongs = yoursFor?.state == .done ? yours.songs : []
            let known = mbid.map { !$0.isEmpty } ?? false
            let theirsFor: Theirs? = searching && known && theirs.text == words
                && ArtistFind.isTheirs(theirs.query, mbid: mbid) ? theirs : nil
            let theirsWanted = searching && known && (SearchReading.asksMusicBrainzBySettling(words) || theirsFor != nil)
            let theirSongs = theirsFor?.songs
            var laid = before?.text == words ? before : nil
            let theirsDrawn = theirSongs != nil && (laid != nil || yoursSettled || yoursLate)
            if theirsDrawn && laid == nil { laid = Laid(text: words, yoursLast: yoursFor?.state != .done) }
            let yoursLast = laid?.yoursLast ?? false
            var rows: [SearchRow] = []
            if searching {
                let mine = yourSongs.map(SearchRow.song)
                var others: [SearchRow] = []
                if theirsDrawn, let theirSongs {
                    let evidence = SongEvidence(heard: yoursFor?.state == .done ? yours.songs : nil, pressings: pressings)
                    let split = SearchList.newSongs(theirSongs, library: yoursLast ? [] : yourSongs, index: index,
                                                    evidence: evidence)
                    let left = Set(split.musicbrainz.map(\.song.key) + split.brought.map(\.song.key))
                    others = theirSongs.filter { left.contains($0.key) }.map(SearchRow.mbSong)
                }
                rows = yoursLast ? others + mine : mine + others
            }
            self.rows = rows
            mine = yourSongs.count
            self.laid = searching ? laid : nil
            let theirsFailed = theirsFor?.state == .failed ? theirsFor : nil
            asking = (yoursAsked && !yoursSettled)
                || (theirsWanted && (theirsFor == nil || theirsFor?.state == .asking || (theirsFor?.state == .done && !theirsDrawn)))
            yoursFailed = yoursFor?.state == .failed ? yours.error : nil
            foot = SongsFoot.of(asking: asking, failed: theirsFailed, known: known, theirsFor: theirsFor,
                                rows: rows.count, yoursFailed: yoursFailed != nil)
        }
    }

    /// What the songs' section says under its rows.
    public enum SongsFoot: Sendable, Equatable {
        /// "Searching their songs…".
        case asking
        /// MusicBrainz away - never "no songs" (`busy`: shedding searches, said as Search says it).
        case away(busy: Bool)
        /// Another failure, said through ErrorWords - with Try again unless MusicBrainz refused the words (a 422).
        case failed(retry: Bool)
        /// Their songs you don't have aren't asked yet: too little typed.
        case typeMore
        /// MusicBrainz has more recordings for the words than the page asked.
        case moreSongs
        /// MusicBrainz knows recordings of theirs for the words, on no release.
        case onNoAlbum
        /// None for the words (`known`: MusicBrainz was looked through too).
        case none(known: Bool)
        /// Nothing to say.
        case quiet

        static func of(asking: Bool, failed: Theirs?, known: Bool, theirsFor: Theirs?, rows: Int, yoursFailed: Bool) -> SongsFoot {
            if asking { return .asking }
            if let failed {
                if (failed.error as? APIFailure)?.status == 503 {
                    return .away(busy: (failed.error as? APIFailure)?.busy == true)
                }
                return .failed(retry: ArtistFind.offersAgain(failed.error))
            }
            if known && theirsFor == nil { return .typeMore }
            if rows > 0 {
                if let count = theirsFor?.count, let theirsFor, count > theirsFor.recordings { return .moreSongs }
                return .quiet
            }
            if yoursFailed { return .quiet }
            if let theirsFor, theirsFor.recordings > 0 { return .onNoAlbum }
            return .none(known: known)
        }
    }

    // MARK: kept for the session

    /// One artist's search as the page left it (KeptArtist.find): the box, both halves, which songs and folds are open,
    /// and how both lists were laid.
    public struct Kept: Sendable {
        public var text: String
        public var halves: Halves
        public var openSongs: Set<String>
        public var openFolds: Set<String>
        public var laid: Laid?
        public var found: Laying?

        public init(text: String, halves: Halves, openSongs: Set<String>, openFolds: Set<String>, laid: Laid?,
                    found: Laying?) {
            self.text = text
            self.halves = halves
            self.openSongs = openSongs
            self.openFolds = openFolds
            self.laid = laid
            self.found = found
        }
    }

    /// The session's searches, by the page's artist (`page`): `MBArtistPage.kept` artists, the oldest let go past it, as
    /// MBArtistPage.Session keeps their albums. A box emptied lets its artist's go.
    public struct Session: Sendable {
        public private(set) var finds: [String: Kept] = [:]
        private var order: [String] = []

        public init() {}

        /// An artist of the library's page, by Navidrome's id - so one MusicBrainz can't name is kept too.
        public static func page(navidrome id: String) -> String { "navidrome:\(id)" }
        /// A MusicBrainz artist's page, by their id.
        public static func page(mbid: String) -> String { "mb:\(mbid)" }

        public func kept(_ page: String) -> Kept? { finds[page] }

        public mutating func keep(_ kept: Kept?, for page: String) {
            order.removeAll { $0 == page }
            guard let kept else {
                finds[page] = nil
                return
            }
            finds[page] = kept
            order.append(page)
            while order.count > MBArtistPage.kept { finds[order.removeFirst()] = nil }
        }
    }
}

/// The page search's words (lib/artistPage.ts's, 2.1.80) - and App Design's quiet line.
public enum ArtistFindWords {
    /// The box, while empty (`FIND_PLACEHOLDER`).
    public static let placeholder = "Search their albums and songs"

    /// What VoiceOver calls it (`findLabel`).
    public static func label(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return placeholder }
        return "Search \(name)'s albums and songs"
    }

    /// An artist deadwax can't tie to MusicBrainz (`findOnlyHeld`).
    public static func onlyHeld(personal: Bool = false) -> String {
        "Only what \(personal ? "is in the collection" : "you have") of theirs is searched - their other albums and songs can't be found."
    }

    /// No album for the words (`noAlbumsFor`) - `known`: MusicBrainz's lists were looked through.
    public static func noAlbums(_ text: String, known: Bool, personal: Bool = false) -> String {
        known ? "No albums, singles or EPs of theirs for \u{201C}\(text)\u{201D}."
            : "None of their albums \(personal ? "in the collection" : "you have") for \u{201C}\(text)\u{201D}."
    }

    /// No song for the words (`noSongsFor`).
    public static func noSongs(_ text: String, known: Bool, personal: Bool = false) -> String {
        known ? "No songs of theirs for \u{201C}\(text)\u{201D}."
            : "None of their songs \(personal ? "in the collection" : "you have") for \u{201C}\(text)\u{201D}."
    }

    /// `songsOnNoAlbum`.
    public static func songsOnNoAlbum(_ text: String) -> String {
        "Found songs of theirs for \u{201C}\(text)\u{201D}, but none is on an album yet - there's nothing to get."
    }

    public static let typeMore = "Type a little more, or press Search, to find their songs you don't have yet."
    public static let albumsAway = "Their other albums can't be searched right now - try again in a few minutes."
    public static let singlesAway = "Their singles and EPs can't be searched right now - try again in a few minutes."
    public static let songsAway = "Their other songs can't be searched right now - try again in a few minutes."
    public static let moreSongs = "More songs match than are shown - add a word to narrow it."

    /// A list cut at 500 (`findCut`).
    public static func cut(albums: Bool, singles: Bool) -> String {
        if albums && singles { return "Only their first 500 albums, and their first 500 singles and EPs, are searched." }
        if albums { return "Only their first 500 albums are searched." }
        return singles ? "Only their first 500 singles and EPs are searched." : ""
    }

    /// The asking lines (ArtistPage.tsx's own).
    public static let searchingAlbums = "Searching their albums\u{2026}"
    public static let searchingSongs = "Searching their songs\u{2026}"

    /// (App Design, A4) Under the results: the search looks through all of theirs.
    public static let whatever = "Their albums, singles and EPs are searched whatever Studio Only and Singles & EPs say."

    /// (A4a's fix round) The found Albums heading's count, as drawn: the rows alone ("3"), and VoiceOver's ("3 albums,
    /// singles and EPs").
    public static func albumsCount(_ found: Int) -> String {
        found > 0 ? AlbumInfo.grouped(found) : ""
    }

    public static func albumsSpoken(_ found: Int) -> String {
        found > 0 ? ArtistTotals.count(found, one: "album, single or EP", many: "albums, singles and EPs") : ""
    }

    /// The Songs heading's count ("3 · 1 yours") and VoiceOver's ("3 songs, 1 yours").
    public static func songsCount(_ songs: Int, yours: Int) -> String {
        guard songs > 0 else { return "" }
        let all = AlbumInfo.grouped(songs)
        guard yours > 0, yours < songs else { return all }
        return "\(all) \u{00B7} \(AlbumInfo.grouped(yours)) yours"
    }

    public static func songsSpoken(_ songs: Int, yours: Int) -> String {
        guard songs > 0 else { return "" }
        let all = ArtistTotals.count(songs, one: "song", many: "songs")
        guard yours > 0, yours < songs else { return all }
        return "\(all), \(AlbumInfo.grouped(yours)) yours"
    }
}
