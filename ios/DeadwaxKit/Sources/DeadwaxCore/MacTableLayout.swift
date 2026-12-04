import Foundation

// (Speed B - notes/ios.md "Speed B: what's redrawn (4 Dec)"; the speed audit's item 6) A column list's lines as drawn
// (MacColumnList), built once for its rows and its headings rather than at every redraw. The list draws again at every
// move of its selection - each ↑ and ↓ - and it used to make its lines, the rows the keys move through, the stripes and
// a lookup of every row each time. Now they are made when the rows' ids, their order or the headings change, and only
// then (`Layouts`).
//
// Only ids are kept. A row is always read from the rows as the page hands them now (`row(_:in:)`), at the place its id
// had when the layout was made - a place the layout is made again for whenever an id moves - so a row whose words change
// under the same id (a rename, a pin, a download finished) is drawn as it is now, never as it was.

extension MacTable {
    /// A list's lines as drawn, for its rows' ids in order and its headings: the lines, the rows the keys move through,
    /// whether each line is striped, and each row's place among the rows.
    public struct Layout: Sendable {
        /// A line with its place among the lines drawn: what the list's ForEach draws, identified by the line itself.
        public struct Placed: Hashable, Sendable {
            public let at: Int
            public let line: Line<String>
        }

        /// The rows' ids, in the rows' order: what the layout was made for.
        public let rowIDs: [String]
        /// The page's lines (its headings and rows), as given - nil: the rows alone.
        public let given: [Line<String>]?
        /// The lines drawn: the page's, or a row's line for each row.
        public let drawn: [Line<String>]
        /// The rows the keys move through, in the order drawn (MacTable.rows).
        public let ids: [String]
        /// Whether each line drawn is striped (MacTable.stripes).
        public let stripes: [Bool]
        /// Each line drawn, with its place.
        public let placed: [Placed]
        /// Each id's place among the rows - the first, for an id listed twice.
        let places: [String: Int]

        public init(rowIDs: [String], lines: [Line<String>]?) {
            self.rowIDs = rowIDs
            given = lines
            let drawn = lines ?? rowIDs.map { (id: String) -> Line<String> in .row(id) }
            self.drawn = drawn
            ids = lines.map { (given: [Line<String>]) -> [String] in MacTable.rows(given) } ?? rowIDs
            stripes = MacTable.stripes(drawn)
            placed = drawn.enumerated().map { (at: Int, line: Line<String>) -> Placed in Placed(at: at, line: line) }
            var places: [String: Int] = [:]
            for (at, id) in rowIDs.enumerated() where places[id] == nil {
                places[id] = at
            }
            self.places = places
        }

        /// Whether this layout draws `rows` and `lines`: made for the very same ids in the very same order, and the
        /// same headings. Only the ids are compared - a row's words are read from the rows each time it is drawn.
        public func fits<Row: Identifiable>(_ rows: [Row], lines: [Line<String>]?) -> Bool where Row.ID == String {
            guard rows.count == rowIDs.count, given == lines else { return false }
            for (row, id) in zip(rows, rowIDs) where row.id != id {
                return false
            }
            return true
        }

        /// The row with this id, read from `rows` as they are now - never one kept from before, and never another row
        /// in its place: nil unless the row at the id's place has that id.
        public func row<Row: Identifiable>(_ id: String, in rows: [Row]) -> Row? where Row.ID == String {
            guard let at = places[id], rows.indices.contains(at), rows[at].id == id else { return nil }
            return rows[at]
        }

        /// Whether the line at `at` is striped.
        public func striped(_ at: Int) -> Bool {
            stripes.indices.contains(at) && stripes[at]
        }
    }

    /// A list's layout, kept between its redraws (MacColumnList's own `@State`): made again only when its rows' ids,
    /// their order or its headings change (`Layout.fits`), and handed back as it was otherwise - a selection moving
    /// redraws the list with the very same lines, stripes and places.
    public final class Layouts {
        /// How many times a layout was made - one for the list's first, one more for each change of its rows.
        public private(set) var builds = 0
        private var kept: Layout?

        public init() {}

        /// The layout for `rows` and `lines`: the one kept while it fits them, else one made for them now (and kept).
        public func layout<Row: Identifiable>(_ rows: [Row], lines: [Line<String>]?) -> Layout where Row.ID == String {
            if let kept, kept.fits(rows, lines: lines) { return kept }
            let made = Layout(rowIDs: rows.map { (row: Row) -> String in row.id }, lines: lines)
            kept = made
            builds += 1
            return made
        }
    }
}
