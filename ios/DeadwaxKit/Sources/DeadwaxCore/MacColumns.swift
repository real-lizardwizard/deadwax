import Foundation

// Columns that drag (U5a - notes/ios.md "Columns that drag (U5a)"; App Design's answers of 4 Dec to u5-build.md): the
// Mac's column lists (MacColumnList) keep each list's widths and hidden columns on this Mac, and these are their rules,
// pure and tested on Linux.
//
// - Which rules drag (answer 2): only a rule between two sizeable columns - a titled one, not "#", and not a column of
//   buttons (`controls`). No rule beside the checkbox, a number, the album page's •••, the discography's buttons, the
//   folder list's issues or the Release box's note.
// - How a drag shares the room (answer 3, the neighbour rule): the rule moves with the pointer, the column on its left
//   growing by what the one on its right gives - each held between its least and its most. A fixed column keeps points;
//   a flexible one a share of what the fixed ones leave, so the rule stays under the pointer even between two flexible
//   columns. A fixed column's least is 60% of its width, never under 40 (and never more than its own width); its most
//   2.5 times. A flexible column's least is 120; the list's name's (its first sizeable column) 160 and the cover's
//   growth at the rows' size. No double-click to fit.
// - The fit (answer 4): with nothing kept, a list draws as MacTable.widths draws it - exactly as before U5a. With widths
//   kept, the fixed ones as kept and the flexible ones by their shares; a list too narrow for that shrinks its sizeable
//   fixed columns towards their leasts, so the flexible ones keep theirs - and what's kept is never rewritten by it, so
//   a wider window brings back the widths as they were left. (Its review) Where even their leasts can't make that room,
//   nothing shrinks: the fixed ones as kept, the flexible ones what's left - and a drag keeps only its own two columns,
//   never one a narrow window squeezed beside no rule dragged; (the third round, App Design's ruling of 4 Dec) the two
//   it keeps, as they were drawn when it was let go.
// - Hiding (answer 6): on a list that offers it, every sizeable column but the name can hide; a hidden one keeps its
//   kept width for when it comes back. (Answer 5) One reset, Reset Columns: the list's widths back and every column it
//   hid shown - never the order.
// - What's kept (answer 5): per list kind, on this Mac, in UserDefaults under one key - a small JSON of each list's
//   points, shares and hidden columns (`Prefs`). An old, empty or broken value reads as nothing kept.
// - The order's arrow and words (answers 9 and 11): a list's order is its page's, never the list's; the list draws the
//   arrow and says the order - up for an ascending one (A to Z, Oldest First, Fewest First, Smallest First), down for a
//   descending one - in four pairs of words, the only ones.
// - (C1 - notes/ios.md "More columns to tick (C1)") A column may start hidden: shown only once ticked, kept in `ticked`
//   beside `hidden`; Reset Columns hides it again. Past the leasts, the ticked ones are given up from the right (`given`).

public enum MacColumns {
    // MARK: a column

    /// A column as these rules see it: its key (the page's own, stable - what's kept is kept under it), its width as
    /// the page draws it, whether it is sizeable, and (C1) whether it starts hidden - shown only once ticked.
    public struct Column: Equatable, Sendable {
        public let key: String
        public let width: MacTable.Width
        public let sizeable: Bool
        public let startsHidden: Bool

        public init(key: String, width: MacTable.Width, sizeable: Bool, startsHidden: Bool = false) {
            self.key = key
            self.width = width
            self.sizeable = sizeable
            self.startsHidden = startsHidden
        }

        /// A page's column by its header's words: sizeable when it has words, they aren't "#", and its cells aren't
        /// buttons (a `controls` column) - answer 2's rule.
        public init(key: String, title: String, width: MacTable.Width, control: Bool, startsHidden: Bool = false) {
            self.init(key: key, width: width, sizeable: MacColumns.sizeable(title: title, control: control),
                      startsHidden: startsHidden)
        }
    }

    /// Answer 2: titled, not "#", and not a column of buttons.
    public static func sizeable(title: String, control: Bool) -> Bool {
        let words = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return !control && !words.isEmpty && words != "#"
    }

    /// The list's name: its first sizeable column - never hidden, and the one whose least grows with the cover.
    public static func name(_ columns: [Column]) -> Int? {
        columns.firstIndex { (column: Column) -> Bool in column.sizeable }
    }

    // MARK: leasts and mosts

    /// How narrow a column can be dragged or fitted: a fixed one 60% of its width, never under 40 nor over its own
    /// width (one that isn't sizeable, its own width); a flexible one 120 - the name's 160 and the cover's growth at
    /// the rows' size (`grow`, MacRowSize.coverGrowth).
    public static func least(_ columns: [Column], at index: Int, grow: Double) -> Double {
        let column = columns[index]
        switch column.width {
        case .fixed(let points):
            guard column.sizeable else { return points }
            return min(points, max(points * MacLook.columnLeastShare, MacLook.columnLeast))
        case .flexible:
            if index == name(columns) { return MacLook.nameColumnLeast + grow }
            return MacLook.flexibleColumnLeast
        }
    }

    /// How wide a column can be dragged: a sizeable fixed one 2.5 times its width (one that isn't, its own width); a
    /// flexible one has no most of its own - its neighbour's least is its bound.
    public static func most(_ column: Column) -> Double {
        switch column.width {
        case .fixed(let points): return column.sizeable ? points * MacLook.columnMostTimes : points
        case .flexible: return .infinity
        }
    }

    /// A fixed column as wide as it is kept - held between its least and its most - or as its page draws it with
    /// nothing kept for it (and always, one that isn't sizeable). nil for a flexible column. What the fit draws it at
    /// before a narrow window shrinks it, and what a list that drops columns when narrow (Playlists') counts.
    public static func fixed(_ column: Column, kept: Kept) -> Double? {
        guard case .fixed(let points) = column.width else { return nil }
        guard column.sizeable else { return points }
        let least = min(points, max(points * MacLook.columnLeastShare, MacLook.columnLeast))
        return min(max(kept.points[column.key] ?? points, least), most(column))
    }

    /// (U6c-1) The least a list that scrolls sideways is laid over (MacColumnList's `scrollsAtLeast` - Requests'): its
    /// columns' fixed widths as kept (`fixed`) and each flexible one's least - so a page narrower than that scrolls
    /// sideways rather than squeeze a column, and a column hidden (not among `columns`) gives its room up. With nothing
    /// kept and nothing hidden, Requests' own least as before (RequestColumns.width: its fixed columns and the album's
    /// least at the rows' size). (U6c-1's fix round, App Design's 2 of 5 Dec) A flexible name counts at the width it was
    /// let go (`keeping`'s `holdsName` - only such a list's drag keeps it, and (its second fix) only one that ends on a
    /// table already scrolling), never under its least: counted at its least, a drag beside it on a scrolled table was
    /// laid straight back - the table as wide as before, the name what was left. Every other list's Kept holds no
    /// flexible column's points, so its sum is the fixed ones and the leasts, as before.
    public static func leastTotal(_ columns: [Column], kept: Kept, grow: Double) -> Double {
        let name = self.name(columns)
        return columns.indices.reduce(0.0) { (sum: Double, index: Int) -> Double in
            if let fixed = fixed(columns[index], kept: kept) { return sum + fixed }
            let least = least(columns, at: index, grow: grow)
            guard index == name, let held = kept.points[columns[index].key] else { return sum + least }
            return sum + max(held, least)
        }
    }

    public static func leasts(_ columns: [Column], grow: Double) -> [Double] {
        columns.indices.map { (index: Int) -> Double in least(columns, at: index, grow: grow) }
    }

    public static func mosts(_ columns: [Column]) -> [Double] {
        columns.map(most)
    }

    // MARK: which rules drag

    /// For each rule between two of `columns` (the shown ones, in order - one fewer than the columns), whether it
    /// drags: only between two sizeable columns.
    public static func drags(_ columns: [Column]) -> [Bool] {
        guard columns.count > 1 else { return [] }
        return (0..<(columns.count - 1)).map { (rule: Int) -> Bool in
            columns[rule].sizeable && columns[rule + 1].sizeable
        }
    }

    // MARK: hiding

    /// The columns a list that offers hiding can hide: every sizeable one but the name.
    public static func hideable(_ columns: [Column]) -> [Int] {
        let name = self.name(columns)
        return columns.indices.filter { (index: Int) -> Bool in columns[index].sizeable && index != name }
    }

    /// The columns drawn, by their index in `columns`: all of them but those `hidden` that can hide - a key hidden that
    /// can't (the name's, a "#") is drawn whatever was kept - and (C1) one that starts hidden only while `ticked`.
    public static func shown(_ columns: [Column], hidden: Set<String>, ticked: Set<String> = []) -> [Int] {
        let hideable = Set(self.hideable(columns))
        return columns.indices.filter { (index: Int) -> Bool in
            !hideable.contains(index) || shows(columns[index], hidden: hidden, ticked: ticked)
        }
    }

    /// (C1) A column that can hide shows: one shipped shown unless `hidden`, one that starts hidden while `ticked` -
    /// each set read for its own kind alone.
    static func shows(_ column: Column, hidden: Set<String>, ticked: Set<String>) -> Bool {
        column.startsHidden ? ticked.contains(column.key) : !hidden.contains(column.key)
    }

    /// (C1) Past the leasts - the shown columns' leasts more than `total` - the ticked ones that start hidden given up,
    /// the last first, until they fit: never a column shipped shown, the name or the •••. Still ticked, back with room.
    public static func given(_ columns: [Column], shown: [Int], total: Double, grow: Double) -> [Int] {
        var shown = shown
        while let last = shown.last(where: { (index: Int) -> Bool in columns[index].startsHidden }),
              leasts(shown.map { (index: Int) -> Column in columns[index] }, grow: grow).reduce(0, +) > total {
            shown.removeAll { (index: Int) -> Bool in index == last }
        }
        return shown
    }

    /// A column shown or hidden: hidden if it shows, shown if it's hidden. Its kept width stays either way. (C1) One of
    /// `columns` that starts hidden ticked or unticked instead.
    public static func toggled(_ kept: Kept, key: String, of columns: [Column] = []) -> Kept {
        var now = kept
        if columns.contains(where: { (column: Column) -> Bool in column.key == key && column.startsHidden }) {
            now.ticked.formSymmetricDifference([key])
        } else if now.hidden.contains(key) {
            now.hidden.remove(key)
        } else {
            now.hidden.insert(key)
        }
        return now
    }

    /// View > Columns and the header's right-click (answers 5 and 7): the list's columns that can hide, each with its
    /// words (as the header draws them) and ticked while it shows, and whether there is anything for Reset Columns to
    /// put back.
    public static func menu(_ columns: [Column], words: [String], kept: Kept) -> MacMenu.Columns {
        let choices = hideable(columns).map { (index: Int) -> MacMenu.Columns.Choice in
            MacMenu.Columns.Choice(key: columns[index].key, words: index < words.count ? words[index] : "",
                                   shown: shows(columns[index], hidden: kept.hidden, ticked: kept.ticked))
        }
        return MacMenu.Columns(choices: choices, kept: !kept.isEmpty)
    }

    // MARK: what's kept

    /// One list's widths and hidden columns, as this Mac keeps them: a fixed column's points and a flexible one's
    /// share, by key, and the keys hidden - (C1) and those ticked that start hidden. Nothing kept: the list as its page
    /// draws it.
    public struct Kept: Codable, Equatable, Sendable {
        public var points: [String: Double]
        public var shares: [String: Double]
        public var hidden: Set<String>
        public var ticked: Set<String>

        public init(points: [String: Double] = [:], shares: [String: Double] = [:], hidden: Set<String> = [],
                    ticked: Set<String> = []) {
            self.points = points
            self.shares = shares
            self.hidden = hidden
            self.ticked = ticked
        }

        /// No width kept: the fit is MacTable.widths', as before U5a.
        public var sized: Bool { !points.isEmpty || !shares.isEmpty }

        public var isEmpty: Bool { !sized && hidden.isEmpty && ticked.isEmpty }

        private enum CodingKeys: String, CodingKey {
            case points, shares, hidden, ticked
        }

        /// What was kept, each width that isn't a positive number dropped - never a column drawn at nothing, or at
        /// what a hand-edited value says.
        public init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            let good = { (width: Double) -> Bool in width.isFinite && width > 0 }
            points = (try values.decodeIfPresent([String: Double].self, forKey: .points) ?? [:]).filter { good($0.value) }
            shares = (try values.decodeIfPresent([String: Double].self, forKey: .shares) ?? [:]).filter { good($0.value) }
            hidden = Set(try values.decodeIfPresent([String].self, forKey: .hidden) ?? [])
            ticked = Set(try values.decodeIfPresent([String].self, forKey: .ticked) ?? [])
        }

        public func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(points, forKey: .points)
            try values.encode(shares, forKey: .shares)
            try values.encode(hidden.sorted(), forKey: .hidden)
            // (C1) only when something is ticked: a Mac that ticks nothing writes the very value it wrote before
            if !ticked.isEmpty { try values.encode(ticked.sorted(), forKey: .ticked) }
        }
    }

    /// Every list's, as this Mac keeps them in UserDefaults (answer 5): one string under `storageKey`, a small JSON
    /// of a version and each list's Kept by the list's key.
    public enum Prefs {
        public static let storageKey = "deadwax-mac-columns"
        /// What this build writes and reads; a value of any other version reads as nothing kept.
        public static let version = 1

        private struct Saved: Codable {
            let version: Int
            let lists: [String: Kept]
        }

        /// What's kept, from the value saved: nothing kept for no value, an empty one, one that isn't this version's
        /// JSON (an old one), or one that doesn't read at all.
        public static func lists(saved: String?) -> [String: Kept] {
            guard let saved, let data = saved.data(using: .utf8),
                  let read = try? JSONDecoder().decode(Saved.self, from: data), read.version == version else { return [:] }
            return read.lists.filter { !$0.value.isEmpty }
        }

        /// The value to save: each list with anything kept, in an order of their keys so the same lists save the same.
        public static func saved(_ lists: [String: Kept]) -> String {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let kept = lists.filter { !$0.value.isEmpty }
            guard let data = try? encoder.encode(Saved(version: version, lists: kept)) else { return "" }
            return String(decoding: data, as: UTF8.self)
        }
    }

    // MARK: the fit

    /// Each of `columns` (the shown ones, in order) as wide as it is drawn in a list `total` wide.
    ///
    /// - Nothing kept: MacTable.widths - every list as it drew before U5a. (C1) A column ticked that starts hidden
    ///   counts as a width kept, so the squeeze below keeps the name its least.
    /// - Widths kept: each sizeable fixed column as kept (held between its least and most), the flexible ones sharing
    ///   what's left by their shares, none under its least.
    /// - Too narrow for that: the sizeable fixed columns shrink towards their leasts, each by its share of the room they
    ///   have above them, until the flexible ones have theirs.
    /// - (Its review) Too narrow for even that - the squeeze can't bring the flexible ones up to their leasts: no
    ///   squeeze. MacTable's fit, answer 4's "as today": the fixed columns as kept, the flexible ones sharing what's left
    ///   by their shares - never under 0 - and the fixed ones running past the edge, as every list did before. So a
    ///   list that's always this narrow (Release's tracks beside the one-column editor) draws again exactly where a
    ///   drag let go, and its rules go on dragging - squeezed to their leasts, they'd have locked.
    public static func widths(_ columns: [Column], kept: Kept, total: Double, grow: Double) -> [Double] {
        guard kept.sized || columns.contains(where: \.startsHidden) else {
            return MacTable.widths(columns.map(\.width), total: total)
        }
        let leasts = self.leasts(columns, grow: grow)
        var widths = [Double](repeating: 0, count: columns.count)
        var shares = [Double](repeating: 1, count: columns.count)
        var flexible: [Int] = []
        for (index, column) in columns.enumerated() {
            switch column.width {
            case .fixed:
                widths[index] = fixed(column, kept: kept) ?? 0
            case .flexible:
                flexible.append(index)
                shares[index] = kept.shares[column.key] ?? 1
            }
        }
        guard !flexible.isEmpty else { return widths }
        let room = total - widths.reduce(0, +)
        let needed = flexible.reduce(0.0) { (sum: Double, index: Int) -> Double in sum + leasts[index] }
        if room < needed {
            // the sizeable fixed columns give, each by its share of the room above its least
            let give = columns.indices.map { (index: Int) -> Double in
                guard columns[index].sizeable, case .fixed = columns[index].width else { return 0 }
                return max(0, widths[index] - leasts[index])
            }
            let above = give.reduce(0, +)
            if room + above >= needed {
                for index in columns.indices where give[index] > 0 {
                    widths[index] -= (needed - room) * give[index] / above
                }
                for index in flexible {
                    widths[index] = leasts[index]
                }
                return widths
            }
            // past the leasts: no squeeze - the fixed ones as kept, the flexible ones what's left by their shares
            let share = flexible.reduce(0.0) { (sum: Double, index: Int) -> Double in sum + shares[index] }
            for index in flexible {
                widths[index] = share > 0 ? max(0, room) * shares[index] / share : 0
            }
            return widths
        }
        // the flexible ones by their shares, each at least its least: one under it held there, the rest shared again
        var open = flexible
        var left = room
        while !open.isEmpty {
            let share = open.reduce(0.0) { (sum: Double, index: Int) -> Double in sum + shares[index] }
            for index in open {
                widths[index] = left * shares[index] / share
            }
            let under = open.filter { (index: Int) -> Bool in widths[index] < leasts[index] }
            guard !under.isEmpty else { break }
            for index in under {
                widths[index] = leasts[index]
                left -= leasts[index]
            }
            open.removeAll { under.contains($0) }
        }
        return widths
    }

    // MARK: a drag

    /// The widths after the rule after `widths[rule]` moves `by` points (answer 3, the neighbour rule): the column on its
    /// left grows by what the one on its right gives, neither past its least or its most - so the rule follows the
    /// pointer until a side can go no further, and stops there. The others keep theirs. A rule that can't move either
    /// way stays put.
    public static func dragged(_ widths: [Double], rule: Int, by delta: Double, leasts: [Double],
                               mosts: [Double]) -> [Double] {
        guard rule >= 0, rule + 1 < widths.count, rule + 1 < leasts.count, rule + 1 < mosts.count,
              delta.isFinite else { return widths }
        let left = rule
        let right = rule + 1
        let most = min(mosts[left] - widths[left], widths[right] - leasts[right])
        let least = max(leasts[left] - widths[left], widths[right] - mosts[right])
        let moved = min(max(delta, min(0, least)), max(0, most))
        var now = widths
        now[left] += moved
        now[right] -= moved
        return now
    }

    /// (Answer 19) VoiceOver's adjust on a column's header: the column `step` points wider (or narrower, negative) -
    /// by its right rule where that drags, else its left - nil where neither does.
    public static func adjusted(_ widths: [Double], column: Int, by step: Double, drags: [Bool], leasts: [Double],
                                mosts: [Double]) -> [Double]? {
        guard let rule = rule(adjusting: column, drags: drags) else { return nil }
        return dragged(widths, rule: rule, by: rule == column ? step : -step, leasts: leasts, mosts: mosts)
    }

    /// The rule VoiceOver's adjust on `column` moves: its right where that drags, else its left - nil where neither does.
    public static func rule(adjusting column: Int, drags: [Bool]) -> Int? {
        if column >= 0, column < drags.count, drags[column] { return column }
        if column > 0, column - 1 < drags.count, drags[column - 1] { return column - 1 }
        return nil
    }

    /// What a drag's end keeps, from the widths it left (`widths`, of `columns`, the shown ones in order): the rule's own
    /// two columns, each sizeable fixed one at the width it was drawn as the drag ended - held between its least and
    /// most - and every shown flexible column's share as drawn, the shares averaging 1. (App Design's ruling of 4 Dec,
    /// the third round) What you let go at is what's kept, for the columns you dragged: a column squeezed by a narrow
    /// window and dragged is kept as it was let go, so the next fit, needing less squeeze, settles the rule within a few
    /// points of where it was let go - never back where the squeeze held it. (Its review) Nothing else: a column a narrow
    /// window draws narrower than it's kept, beside no rule dragged, keeps what was kept, so the window widened draws it
    /// as kept again. A hidden column's kept width, and the columns hidden, stay as they were.
    ///
    /// (U6c-1's fix round, App Design's 2 of 5 Dec) `holdsName`, a list that scrolls sideways rather than squeeze
    /// (MacColumnList's `scrollsAtLeast` - Requests'): its flexible name, when it is one of the rule's two, kept at the
    /// width it was let go too (never under its least) - what `leastTotal` lays the table over, so the next fit draws the
    /// rule where it was let go. False - every other list - keeps no flexible column's points, as before. (Its second
    /// fix, App Design's of 5 Dec) Held only while `scrolling`, the table laid wider than its page as the drag ends - the
    /// case the hold is for. Not scrolling, any hold on the name is let go: it takes the room left over, so the rule
    /// already draws where it was let go, and a narrower page lays the table as it would have - never scrolling for a
    /// drag on a wider one. A hold stays until such a drag of a rule beside it, or Reset Columns.
    public static func keeping(_ widths: [Double], rule: Int, of columns: [Column], into kept: Kept,
                               holdsName: Bool = false, scrolling: Bool = false) -> Kept {
        var now = kept
        guard rule >= 0, rule + 1 < columns.count, rule + 1 < widths.count else { return now }
        let name = self.name(columns)
        for index in [rule, rule + 1] {
            let column = columns[index]
            if holdsName, index == name, column.width == .flexible {
                now.points[column.key] = scrolling ? max(widths[index], least(columns, at: index, grow: 0)) : nil
                continue
            }
            guard column.sizeable, case .fixed = column.width else { continue }
            now.points[column.key] = min(max(widths[index], least(columns, at: index, grow: 0)), most(column))
        }
        let flexible = columns.indices.filter { (index: Int) -> Bool in columns[index].width == .flexible }
        let room = flexible.reduce(0.0) { (sum: Double, index: Int) -> Double in
            sum + (index < widths.count ? widths[index] : 0)
        }
        for index in flexible where index < widths.count && room > 0 {
            now.shares[columns[index].key] = widths[index] * Double(flexible.count) / room
        }
        return now
    }

    /// (Answer 16, and its review) A rule drawn lit, in the selection's border colour: one that drags, while the pointer
    /// is over its strip or it drags - never a rule with no strip, whatever the pointer was last over.
    public static func lit(drags: Bool, hovered: Bool, dragging: Bool) -> Bool {
        drags && (hovered || dragging)
    }

    // MARK: the order (answers 9, 11 and 19)

    /// Which way an order runs.
    public enum Direction: String, Sendable, CaseIterable {
        case ascending, descending
    }

    /// What a column orders, which says its order's words.
    public enum Kind: Sendable, Equatable {
        /// A to Z / Z to A.
        case text
        /// Most First / Fewest First: counts and plays.
        case count
        /// Largest First / Smallest First.
        case size
        /// Newest First / Oldest First: dates and years.
        case date
        /// (U5c, App Design's U1) Longest First / Shortest First: a length of time - Playlists' Length.
        case length
        /// (U5c, U3) A column of groups, worded by its first group: `first` for the order that puts that group first -
        /// the column's first order, its arrow down (answer 11) - and `last` for its reverse ("Coming First", "Here
        /// First").
        case grouped(first: String, last: String)
    }

    /// A list's order as its header shows it: the column's key and its direction.
    public struct Sorted: Equatable, Sendable {
        public let key: String
        public let direction: Direction

        public init(key: String, direction: Direction) {
            self.key = key
            self.direction = direction
        }
    }

    /// Answer 9's words, the only ones.
    public enum Words {
        public static let aToZ = "A to Z"
        public static let zToA = "Z to A"
        public static let mostFirst = "Most First"
        public static let fewestFirst = "Fewest First"
        public static let largestFirst = "Largest First"
        public static let smallestFirst = "Smallest First"
        public static let newestFirst = "Newest First"
        public static let oldestFirst = "Oldest First"
        /// VoiceOver's value on the sorted column's header, before its order's words ("sorted, most first").
        public static let sorted = "sorted"
        /// (U5c, U1) A length of time's pair.
        public static let longestFirst = "Longest First"
        public static let shortestFirst = "Shortest First"
        /// (U5c, U3) The grouped columns' pairs, each worded by its first group: Downloaded's On This Mac...
        public static let comingFirst = "Coming First"
        public static let hereFirst = "Here First"
        /// ... Whose (Playlists) and In Your Library (an artist's Albums)...
        public static let yoursFirst = "Yours First"
        public static let yoursLast = "Yours Last"
        /// (Albums' Format, Quality and Size) Quality's: lossless above lossy, the most first.
        public static let highestFirst = "Highest First"
        public static let lowestFirst = "Lowest First"

        /// ... and Playlists' On This Mac, following the device as the column's title does (MacAlbumFacts.playlistTitle).
        public static func onDeviceFirst(_ device: Device) -> String { "On This \(named(device)) First" }
        public static func onDeviceLast(_ device: Device) -> String { "On This \(named(device)) Last" }

        /// The device's noun with its first letter raised, as these Title Case words have it: "Mac", "Phone".
        static func named(_ device: Device) -> String { device.noun.prefix(1).uppercased() + device.noun.dropFirst() }
    }

    /// An order's words: A to Z or Z to A for text; Most First or Fewest First for a count; Largest First or Smallest
    /// First for a size; Newest First or Oldest First for a date; (U5c) Longest First or Shortest First for a length,
    /// and a grouped column's own pair - its first group's words descending (its first order, the arrow down), the
    /// other ascending.
    public static func words(_ kind: Kind, _ direction: Direction) -> String {
        switch (kind, direction) {
        case (.text, .ascending): return Words.aToZ
        case (.text, .descending): return Words.zToA
        case (.count, .descending): return Words.mostFirst
        case (.count, .ascending): return Words.fewestFirst
        case (.size, .descending): return Words.largestFirst
        case (.size, .ascending): return Words.smallestFirst
        case (.date, .descending): return Words.newestFirst
        case (.date, .ascending): return Words.oldestFirst
        case (.length, .descending): return Words.longestFirst
        case (.length, .ascending): return Words.shortestFirst
        case (.grouped(let first, _), .descending): return first
        case (.grouped(_, let last), .ascending): return last
        }
    }

    /// (Answer 11, macOS's convention) The arrow points up for an ascending order - A to Z, Oldest First, Fewest
    /// First, Smallest First - and down for a descending one.
    public static func pointsUp(_ direction: Direction) -> Bool {
        direction == .ascending
    }

    /// (Answer 19) VoiceOver's value on the sorted column's header: "sorted, most first".
    public static func said(_ kind: Kind, _ direction: Direction) -> String {
        "\(Words.sorted), \(words(kind, direction).lowercased())"
    }

    /// (Answer 12, the scroll after a header click) Whether the rows' ids moved as a sort moves them: the same rows
    /// in another order. A new answer adds or drops rows, and a list being scrolled is never moved for it.
    public static func reordered(_ before: [String]?, _ now: [String]) -> Bool {
        guard let before, before != now, before.count == now.count else { return false }
        return Set(before) == Set(now)
    }
}
