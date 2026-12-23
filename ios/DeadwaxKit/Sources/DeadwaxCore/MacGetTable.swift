import Foundation

// (Mac Sources on the page, S2 - notes/ios.md "Sources on the album's page (S1, S2)"; MacSourcesPage.dc.html,
// MacSourcesNarrow.dc.html) The Get's sources as a table on the album's page, where they were cards: nine columns where
// the folder keeps 200 beside them, else five with the peer, the size and the start as second lines (`Table`); a click
// opening why a row scored what it did under it, one row at a time (`Clicks`); Show All N while the filters hide some;
// and the table's short words, the whole sentences Core already had kept for help and VoiceOver.

extension MacGet {
    /// The table's columns, in the drawing's order: the score, the folder (the one that grows), who it's from, its
    /// tracks, quality and size, the speed and when it starts, and Get.
    public enum Column: String, Sendable, CaseIterable {
        case match, folder, from, tracks, quality, size, speed, starts, get
    }

    /// Which columns the page draws, and how tall its rows are.
    public enum Table {
        /// Nine columns (MacSourcesPage.dc.html) - and five (MacSourcesNarrow.dc.html), the peer under the folder, the
        /// size under the quality and the start under the speed.
        public static func columns(wide: Bool) -> [Column] {
            wide ? Column.allCases : [.match, .folder, .tracks, .quality, .speed, .get]
        }

        /// A column's width: the folder takes what the rest leave.
        public static func width(_ column: Column, wide: Bool) -> MacTable.Width {
            switch column {
            case .match: return .fixed(62)                  // drawn: both .cols > div width 1
            case .folder: return .flexible                  // drawn: both .cols > div.grow
            case .from: return .fixed(120)                  // drawn: MacSourcesPage .cols > div width 3
            case .tracks: return .fixed(wide ? 88 : 84)     // drawn: MacSourcesPage 88, MacSourcesNarrow 84
            case .quality: return .fixed(wide ? 118 : 112)  // drawn: MacSourcesPage 118, MacSourcesNarrow 112
            case .size: return .fixed(82)                   // drawn: MacSourcesPage .cols > div width 6
            case .speed: return .fixed(wide ? 90 : 88)      // drawn: MacSourcesPage 90, MacSourcesNarrow 88
            case .starts: return .fixed(84)                 // drawn: MacSourcesPage .cols > div width 8
            case .get: return .fixed(wide ? 70 : 66)        // drawn: MacSourcesPage 70, MacSourcesNarrow 66
            }
        }

        /// The box's edge, a point each side.
        public static let edges: Double = 2
        /// (App Design's ruling 4) The folder's least for nine columns: the folder's name is what people choose by, so
        /// nine only once it keeps 200 - at a content of 916 - where five would leave it 502.
        public static let wideFolderLeast: Double = 200
        /// The folder's least for five: a flexible column's (MacLook.flexibleColumnLeast) - which every Mac page keeps
        /// (MacGetTests walks every window, sidebar and side panel width).
        public static let folderLeast: Double = MacLook.flexibleColumnLeast

        /// What the columns but the folder take, with the box's edges: 716 for nine, 414 for five.
        public static func fixed(wide: Bool) -> Double {
            columns(wide: wide).reduce(edges) { (sum: Double, column: Column) -> Double in
                if case .fixed(let points) = width(column, wide: wide) { return sum + points }
                return sum
            }
        }

        /// The folder's width in a table `content` wide.
        public static func folder(content: Double, wide: Bool) -> Double {
            content - fixed(wide: wide)
        }

        /// Nine columns where the folder keeps 200 beside them; else five.
        public static func wide(content: Double) -> Bool {
            folder(content: content, wide: true) >= wideFolderLeast
        }

        /// (App Design's ruling 5) A row's height at View > Row Size: nine columns Requests' own (34, 40, 52); five
        /// that and a second line, 12 more (46, 52, 64 - MacSourcesNarrow.dc.html's 46 at Small).
        public static func rowHeight(wide: Bool, size: MacRowSize) -> Double {
            size.requestRowHeight + (wide ? 0 : secondLine)
        }
        public static let secondLine: Double = 12
    }

    /// (App Design's ruling 1) A click on a row opens why it scored what it did under it, or closes it where it is the
    /// one open; a double-click leaves it open; one row open at a time. The list hands over a double-click's single
    /// clicks too, in either order around its count of 2 - so the second single click after a double one is let go.
    public struct Clicks: Sendable, Equatable {
        /// How long after a double-click its own second single click can come.
        public static let after: Double = 0.35

        /// The row a double-click last opened, and when.
        private var doubled: String?
        private var at: Double = 0

        public init() {}

        /// The row open after a click on `row` (`count` 1, or 2 for a double-click's), `open` the one open before it, at
        /// `now` (seconds, the system's uptime).
        public mutating func clicked(_ row: String, count: Int, open: String?, now: Double) -> String? {
            if count >= 2 {
                doubled = row
                at = now
                return row
            }
            if doubled == row, now >= at, now - at <= Self.after {
                // a double-click's second single click, after its count of 2: it stays open
                doubled = nil
                return open
            }
            doubled = nil
            return open == row ? nil : row
        }
    }

    /// Show All N under the box: the folders found while the filters hide some of them - nil while all are shown, and
    /// with none passing (that state's own words and Clear Filters).
    public static func showAll(found: Int, shown: Int) -> Int? {
        shown > 0 && found > shown ? found : nil
    }
}

extension MacGet.Words {
    /// The columns' headings: the card's own labels where it had them.
    public static func heading(_ column: MacGet.Column) -> String {
        switch column {
        case .match: return "Match"
        case .folder: return "Folder"
        case .from: return "From"
        case .tracks: return SourcesWords.tracks
        case .quality: return SourcesWords.quality
        case .size: return SourcesWords.size
        case .speed: return SourcesWords.speed
        case .starts: return SourcesWords.starts
        case .get: return ""
        }
    }

    /// "Show all 14" - clearing the filters.
    public static func showAll(_ count: Int) -> String { "Show all \(WebText.number(Double(count)))" }

    /// (Q2) Starts, short enough for its column: "now", "23 ahead", "soon" - Sources.startsFact's sentence ("after 23
    /// others") in its help and VoiceOver.
    public static func starts(_ candidate: Candidate) -> String {
        if candidate.hasFreeSlot { return "now" }
        let ahead = candidate.queueLength
        return ahead > 0 ? "\(WebText.number(ahead)) ahead" : "soon"
    }

    /// (Q9) From, in nine columns: "bob", and "bob · 2 parts" for a set shared one folder per disc - SourcesWords.from's
    /// whole words ("from bob · in 2 parts, one per disc") in its help and VoiceOver, and on five's second line.
    public static func from(_ candidate: Candidate) -> String {
        let discs = candidate.discFolders.count
        return discs > 1 ? "\(candidate.username) \u{00B7} \(discs) parts" : candidate.username
    }

    /// The missing list's action for VoiceOver, opening or closing it.
    public static let showMissing = "Show every missing track"
    public static let hideMissing = "Hide every missing track"

    /// A row as VoiceOver reads it: the folder, who it's from, its score, then each fact by its label in the card's
    /// whole words - the speed's source, the start's sentence - and the missing line. Open, why it scored what it did
    /// (the part's heading, the edition words, each signal with what it measures); its missing list open, every track.
    /// `missing`: its missing list, while that is open. (F4c) `leftOut`: why its person is left out of a search for
    /// another copy, after what it is missing.
    public static func row(_ candidate: Candidate, open: Bool, missing: Sources.MissingList? = nil,
                           leftOut: String? = nil) -> String {
        let percent = Sources.percent(candidate)
        let speed = Sources.speedFact(candidate)
        let size = Sources.size(candidate.totalSize)
        var said: [String] = [candidate.directoryName, SourcesWords.from(candidate), SourcesWords.match(percent),
                    "\(SourcesWords.tracks) \(Sources.tracksText(candidate))",
                    "\(SourcesWords.quality) \(Sources.qualityText(candidate))",
                    "\(SourcesWords.size) \(size.isEmpty ? SourcesWords.noSize : size)",
                    "\(SourcesWords.speed) \(speed.text), \(speed.note)",
                    "\(SourcesWords.starts) \(Sources.startsFact(candidate).text)"]
        if let line = Sources.missingLine(candidate) {
            said.append(missing?.line ?? line)
        }
        if let missing {
            said += missing.discs.flatMap { (disc: Sources.MissingDisc) -> [String] in
                (missing.headings ? [SourcesWords.disc(disc.number)] : []) + disc.rows.map(SourcesWords.missingRow)
            }
            if missing.unnamed > 0 { said.append(SourcesWords.andMore(missing.unnamed)) }
        }
        if let leftOut { said.append(leftOut) }
        if open {
            said.append(SourcesWords.reasons(percent))
            let tags = Sources.editionTags(candidate).map(\.tag)
            if !tags.isEmpty { said.append(SourcesWords.inItsName + tags.joined(separator: ", ")) }
            said += Sources.signalChips(candidate).map { (chip: Sources.SignalChip) -> String in
                let value = "\(chip.label) \(SourcesWords.percent(chip.value))"
                return chip.meaning.isEmpty ? value : "\(value), \(chip.meaning)"
            }
        }
        return said.joined(separator: ", ")
    }
}
