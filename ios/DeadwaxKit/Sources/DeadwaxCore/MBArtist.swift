import Foundation

// MusicBrainz's artists in Search (Phase 5, slice 3 - notes/ios-specs/phase5-search.md 2.3, 6.3): `/artists`' answer
// (Search's Artists, beside the library's own), and a MusicBrainz artist's page - who they are (`/artist`, the web's
// artistPage.ts factsLine) and their albums (`/discography`, artistRows over MusicBrainz's groups alone: each marked
// with what the library holds of it, newest first). Held to the web by Fixtures/search/search-songs-vectors.json.

/// MusicBrainz's artist search, as Search asks it.
public enum MBArtistSearch {
    /// How many artists one ask brings (searchList.ts `ARTIST_SEARCH_LIMIT`, the route's own default).
    public static let limit = 10
}

/// `GET /deadwax/search_musicbrainz/artists` (`ArtistSearchResponse`): the artists going by a name, each as
/// src/artists.py's artist_match shapes them - and how many match in all, when MusicBrainz said.
public struct ArtistSearchAnswer: Decodable, Sendable, Equatable {
    public let matches: [MBArtistMatch]
    public let count: Int?

    enum CodingKeys: String, CodingKey { case matches, count }

    public init(matches: [MBArtistMatch] = [], count: Int? = nil) {
        self.matches = matches
        self.count = count
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        matches = fields.looseList(MBArtistMatch.self, .matches) ?? []
        count = fields.looseField(Int.self, .count)
    }
}

/// `GET /deadwax/search_musicbrainz/artist` (`ArtistFacts`) - the part the page's line under the name reads: their type,
/// where they're from, when they began and ended. Every field may be empty.
public struct MBArtistFacts: Decodable, Sendable, Equatable {
    public let mbid: String?
    public let name: String
    public let type: String
    public let disambiguation: String
    public let country: String
    public let area: String
    public let beginArea: String
    public let began: String
    public let endedOn: String
    public let ended: Bool

    enum CodingKeys: String, CodingKey {
        case mbid, name, type, disambiguation, country, area, began, ended
        case beginArea = "begin_area"
        case endedOn = "ended_on"
    }

    public init(mbid: String? = nil, name: String = "", type: String = "", disambiguation: String = "", country: String = "",
                area: String = "", beginArea: String = "", began: String = "", endedOn: String = "", ended: Bool = false) {
        self.mbid = mbid
        self.name = name
        self.type = type
        self.disambiguation = disambiguation
        self.country = country
        self.area = area
        self.beginArea = beginArea
        self.began = began
        self.endedOn = endedOn
        self.ended = ended
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        mbid = fields.looseField(String.self, .mbid)
        name = fields.looseField(String.self, .name) ?? ""
        type = fields.looseField(String.self, .type) ?? ""
        disambiguation = fields.looseField(String.self, .disambiguation) ?? ""
        country = fields.looseField(String.self, .country) ?? ""
        area = fields.looseField(String.self, .area) ?? ""
        beginArea = fields.looseField(String.self, .beginArea) ?? ""
        began = fields.looseField(String.self, .began) ?? ""
        endedOn = fields.looseField(String.self, .endedOn) ?? ""
        ended = fields.looseField(Bool.self, .ended) ?? false
    }
}

/// `GET /deadwax/search_musicbrainz/discography` (`DiscographyResponse`): every release group credited to the artist -
/// cut at 500 (`truncated`), and `problem` when MusicBrainz failed part way: then the list is not their albums.
public struct DiscographyAnswer: Decodable, Sendable, Equatable {
    public let releaseGroups: [ReleaseGroup]
    public let truncated: Bool
    public let problem: String?

    enum CodingKeys: String, CodingKey {
        case truncated, problem
        case releaseGroups = "release-groups"
    }

    public init(releaseGroups: [ReleaseGroup] = [], truncated: Bool = false, problem: String? = nil) {
        self.releaseGroups = releaseGroups
        self.truncated = truncated
        self.problem = problem
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        releaseGroups = fields.looseList(ReleaseGroup.self, .releaseGroups) ?? []
        truncated = fields.looseField(Bool.self, .truncated) ?? false
        problem = fields.looseField(String.self, .problem)
    }

    /// Whether MusicBrainz broke the list off: "not in your library" on half of them would be a claim made of half an
    /// answer (ArtistPage.tsx's browse).
    public var brokenOff: Bool { !(problem ?? "").isEmpty }
}

/// A MusicBrainz artist's page (ArtistPage.tsx for an artist known only by MusicBrainz, with lib/artistPage.ts's
/// rules): the line under their name, their albums as rows, each row's line and tick, and the page's words.
public enum MBArtistPage {
    /// One of their albums (artistPage.ts `ArtistRow`, made from MusicBrainz's group alone - no album of Navidrome's
    /// claims it here): what the library holds of it, by its folders.
    public struct Row: Sendable, Equatable, Identifiable {
        /// `group:<id>`.
        public let key: String
        public let title: String
        public let year: String?
        public let group: ReleaseGroup
        /// In the library - nil while `/library/owned` hasn't answered.
        public let held: Bool?
        /// Held, and a folder of it yours - nil when not held.
        public let yours: Bool?
        /// How many releases of it the library holds: "2 pressings" past one.
        public let editions: Int
        /// The releases the library holds of it, in the order a copy is opened - what the id bridge is asked about.
        public let releases: [String]
        /// What MusicBrainz calls it, when it isn't a plain album: "Live album", "Compilation".
        public let kind: String?
        /// (A2) One of their singles and EPs (the Singles & EPs switch's browse), not of their albums.
        public internal(set) var single = false

        public var id: String { key }
    }

    /// How many artists' pages the session keeps (ArtistPage.tsx `ARTISTS_KEPT`): who they are and their albums, so
    /// Back to one draws it at once and asks nothing.
    public static let kept = 20

    public static let studioOnly = "Studio only"
    public static let loading = "Loading their albums\u{2026}"
    public static let away = "Their other albums can't be shown right now - try again in a few minutes."
    public static let truncated = "Showing their first 500 albums."
    public static let offline = "Their albums show once deadwax is back."

    /// No row to draw (`nothingFound`): with Studio only on, how to see the rest - (A2) and with the Singles & EPs
    /// switch on and its answer in (`singles`), that none of those either.
    public static func none(studio: Bool, singles: Bool = false) -> String {
        if studio {
            return "No studio \(singles ? "albums, singles or EPs" : "albums") found - turn off Studio only to see them all."
        }
        return singles ? "No other albums, singles or EPs found." : "No other albums found."
    }

    // MARK: their singles and EPs (A2 - the web's 2.1.79, notes/ios.md "Singles & EPs on the artist page (A2)")

    /// The switch beside Studio only (`SINGLES_AND_EPS`): their singles and EPs, mixed into the albums.
    public static let singlesAndEPs = "Singles & EPs"
    /// Its own words under the albums': asking, MusicBrainz's trouble (with Try again, asking the singles alone), the
    /// cut at 500 - and, the list not empty, none to add (`noSinglesFound`).
    public static let loadingSingles = "Loading their singles and EPs\u{2026}"
    public static let singlesAway = "Their singles and EPs can't be shown right now - try again in a few minutes."
    public static let singlesTruncated = "Showing their first 500 singles and EPs."

    public static func noSingles(studio: Bool) -> String {
        studio ? "No singles or EPs found - turn off Studio only to see them all." : "No singles or EPs found."
    }

    /// Which list a browse asks for (getDiscography's `kinds`): their albums, or their singles and EPs - two browses,
    /// so each has its own cut at 500 and its own trouble, and the switch turned off costs nothing.
    public enum Kinds: String, Sendable, CaseIterable {
        case albums = "album"
        case singles = "single,ep"
    }

    /// The question an answer is kept under, as the web keys it: `<mbid>|<studio only>` for their albums,
    /// `<mbid>|<studio only>|single,ep` for their singles and EPs - Studio only in both, so neither is the other's.
    public static func key(_ mbid: String, studio: Bool, kinds: Kinds = .albums) -> String {
        kinds == .albums ? "\(mbid)|\(studio)" : "\(mbid)|\(studio)|\(kinds.rawValue)"
    }

    /// One answer of a list, as the session keeps it: the groups, and whether MusicBrainz's list was cut at 500.
    public struct Answer: Sendable, Equatable {
        public let groups: [ReleaseGroup]
        public let truncated: Bool

        public init(groups: [ReleaseGroup], truncated: Bool) {
            self.groups = groups
            self.truncated = truncated
        }
    }

    /// One of the page's two lists - their albums, or their singles and EPs - as the page holds it (the web's
    /// `Discography` state, one per list): the answer drawn and the question it answers, whether it is being asked, and
    /// its trouble. Each list is its own: one's trouble, asking and cut are never the other's - so an older deadwax
    /// (before 2.1.79), whose browse MusicBrainz refuses the singles' question for, is the singles' own trouble and the
    /// albums stay as they are. Only the newest ask lands (latest-only); a failure keeps what was drawn only when it
    /// answered the same question.
    public struct List: Sendable {
        /// MusicBrainz away or its list broken off (`away`, `singlesAway`), or another failure (its words, through
        /// ErrorWords).
        public enum Trouble: Sendable {
            case unavailable
            case failed(any Error)
        }

        public private(set) var answer: Answer?
        /// The question `answer` answers.
        public private(set) var key: String?
        /// The question last asked (or taken from the session): `asking` and `trouble` are its - the web's `asked`.
        public private(set) var asked: String?
        public private(set) var asking = false
        public private(set) var trouble: Trouble?
        private var asks = 0

        public init() {}

        /// The answer for `key`, the question asked now - nil while it isn't in hand.
        public func shown(_ key: String) -> Answer? { self.key == key ? answer : nil }

        /// What the list says for `key`, the question asked now (the web's `moreState`): another's asking or trouble -
        /// the switch turned off, Studio only toggled, then on again - is never said for it.
        public func state(_ key: String) -> State {
            guard asked == key else { return .idle }
            if asking { return .asking }
            if trouble != nil { return .failed }
            return self.key == key ? .done : .idle
        }

        public enum State: Sendable, Equatable {
            case idle, asking, failed, done
        }

        /// The session's answer drawn at once - any ask out let go.
        public mutating func kept(_ answer: Answer, key: String) {
            asks += 1
            self.answer = answer
            self.key = key
            asked = key
            asking = false
            trouble = nil
        }

        /// No MusicBrainz id to ask by: nothing of theirs to list.
        public mutating func none(key: String) {
            answer = Answer(groups: [], truncated: false)
            self.key = key
            asked = key
        }

        /// An ask for `key` begun: its number, which only the newest answer carries.
        public mutating func begin(_ key: String) -> Int {
            asks += 1
            asked = key
            asking = true
            trouble = nil
            return asks
        }

        /// The ask out let go (the switch turned off): its answer, coming, lands nowhere.
        public mutating func letGo() {
            asks += 1
            asking = false
        }

        /// Ask `ask`'s answer for `key`: drawn, and handed back to be kept - nil for an older ask's, or a list
        /// MusicBrainz broke off part way (`problem`), which is its trouble: "not in your library" on half of them would
        /// be a claim made of half an answer.
        public mutating func answered(_ ask: Int, _ found: DiscographyAnswer, key: String) -> Answer? {
            guard ask == asks else { return nil }
            asking = false
            guard !found.brokenOff else {
                fail(.unavailable, key: key)
                return nil
            }
            let answer = Answer(groups: found.releaseGroups, truncated: found.truncated)
            self.answer = answer
            self.key = key
            return answer
        }

        /// Ask `ask` failed: MusicBrainz away (the route's 503) said as the page says it, anything else in a listener's
        /// words; a cancelled ask, or an older one's, says nothing.
        public mutating func failed(_ ask: Int, _ error: any Error, key: String) {
            guard ask == asks, !APIFailure.isCancellation(error) else { return }
            asking = false
            fail((error as? APIFailure)?.status == 503 ? .unavailable : .failed(error), key: key)
        }

        /// A failure keeps what was on screen only when it answered this same question.
        private mutating func fail(_ why: Trouble, key: String) {
            if self.key != key {
                answer = nil
                self.key = nil
            }
            trouble = why
        }
    }

    /// What the session keeps of MusicBrainz artists' pages (ArtistPage.tsx's kept entries, `ARTISTS_KEPT` of them):
    /// who each is, each list's answer by its question, and the two switches as each page left them - Studio only on
    /// and (A2) Singles & EPs off to begin with, for every artist. The oldest artist let go, all of it, past `kept`.
    public struct Session: Sendable {
        public private(set) var facts: [String: MBArtistFacts] = [:]
        public private(set) var answers: [String: Answer] = [:]
        private var studio: [String: Bool] = [:]
        private var singles: [String: Bool] = [:]
        private var order: [String] = []

        public init() {}

        public func studioOnly(_ mbid: String) -> Bool { studio[mbid] ?? true }
        public func singlesOn(_ mbid: String) -> Bool { singles[mbid] ?? false }

        public mutating func keep(facts found: MBArtistFacts, for mbid: String) {
            facts[mbid] = found
            touched(mbid)
        }

        public mutating func keep(_ answer: Answer, key: String, for mbid: String) {
            answers[key] = answer
            touched(mbid)
        }

        public mutating func keep(studio on: Bool, for mbid: String) {
            studio[mbid] = on
            touched(mbid)
        }

        public mutating func keep(singles on: Bool, for mbid: String) {
            singles[mbid] = on
            touched(mbid)
        }

        /// `mbid` the newest - the oldest artist let go past `kept`.
        private mutating func touched(_ mbid: String) {
            order.removeAll { $0 == mbid }
            order.append(mbid)
            while order.count > MBArtistPage.kept {
                let gone = order.removeFirst()
                facts[gone] = nil
                studio[gone] = nil
                singles[gone] = nil
                for on in [true, false] {
                    for kinds in Kinds.allCases { answers[MBArtistPage.key(gone, studio: on, kinds: kinds)] = nil }
                }
            }
        }
    }

    /// The rows (`artistRows([], groups, index, more)`): each group once - their albums', then (A2) their singles and
    /// EPs' (`more`, the Singles & EPs switch on and answered) - newest year first (the undated last), then by its
    /// folded title, then by key.
    public static func rows(_ groups: [ReleaseGroup], more: [ReleaseGroup]? = nil, index: OwnedIndex?) -> [Row] {
        var seen = Set<[UInt16]>()
        var rows: [Row] = []
        let listed = groups.map { (group: ReleaseGroup) -> (ReleaseGroup, Bool) in (group, false) }
            + (more ?? []).map { (group: ReleaseGroup) -> (ReleaseGroup, Bool) in (group, true) }
        for (group, single) in listed {
            if group.id.isEmpty || !seen.insert(Array(group.id.utf16)).inserted { continue }
            let holding = SearchAlbums.heldInOrder(OwnedIndex.forGroup(index, groupId: group.id).held)
            let releases = WebText.unique(holding.compactMap { MBID.of($0.releaseMbid) })
            let mine = !holding.isEmpty
            let editions = WebText.unique(holding.map { (folder: OwnedAlbum) -> String in
                MBID.of(folder.releaseMbid).map { "r:\($0)" } ?? "f:\(folder.path)"
            }).count
            let kind = SearchAlbums.kind(group)
            rows.append(Row(key: "group:\(group.id)", title: group.title ?? "", year: SearchAlbums.year(group), group: group,
                            held: mine ? true : index != nil ? false : nil,
                            yours: mine ? holding.contains { $0.yours != false } : nil,
                            editions: editions, releases: releases, kind: kind == "Album" ? nil : kind, single: single))
        }
        //? localeCompare: ICU's collation, as WebCollation approximates it
        let folded = rows.map { Fold.key($0.title) }
        return rows.indices.sorted { (a: Int, b: Int) -> Bool in
            let (x, y) = (rows[a], rows[b])
            switch (x.year, y.year) {
            case (nil, .some): return false
            case (.some, nil): return true
            case let (.some(first), .some(second)) where first != second:
                return FoldKey(second) < FoldKey(first)
            default: break
            }
            let title = SongSearch.collate(folded[a], folded[b])
            if title != 0 { return title < 0 }
            let key = WebCollation.compare(x.key, y.key)
            if key != 0 { return key < 0 }
            return a < b
        }.map { rows[$0] }
    }

    /// A row's line (artistPage.ts `rowLine`): "1994 · in your library · 2 pressings", "2008 · Live album · not in your
    /// library" - nothing of the library while it hasn't said.
    public static func line(_ row: Row, personal: Bool) -> String {
        var parts: [String] = []
        if let year = row.year { parts.append(year) }
        if let kind = row.kind, !kind.isEmpty { parts.append(kind) }
        if let held = row.held {
            parts.append(held ? Whose.heldPhrase(personal: personal, yours: row.yours) : "not in your library")
            if held && row.editions > 1 { parts.append("\(row.editions) pressings") }
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
    }

    /// The row's tick (ArtistPage.tsx's): held, and yours - or every held row without a library of your own.
    public static func marked(_ row: Row, personal: Bool) -> Bool {
        row.held == true && (!personal || row.yours != false)
    }

    /// Whether a row's tap asks the id bridge first (`openRow`): a held album with releases the library holds - else it
    /// opens the album you don't have at once.
    public static func asksBridge(_ row: Row) -> Bool {
        row.held == true && !row.releases.isEmpty
    }

    /// Who they are, in a line (`factsLine`): "Group · Bristol · since 1991", "Group · London · 1965 to 2014".
    public static func factsLine(_ facts: MBArtistFacts?) -> String {
        guard let facts else { return "" }
        let began = WebText.prefix(facts.began, 4)
        let ended = WebText.prefix(facts.endedOn, 4)
        let span: String
        if !began.isEmpty && !ended.isEmpty {
            span = "\(began) to \(ended)"
        } else if !began.isEmpty {
            span = facts.ended ? "\(began), ended" : "since \(began)"
        } else {
            span = ended.isEmpty ? "" : "until \(ended)"
        }
        let place = Credits.first(facts.beginArea, Credits.first(facts.area, facts.country))
        return [facts.type, place, span].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
    }
}
