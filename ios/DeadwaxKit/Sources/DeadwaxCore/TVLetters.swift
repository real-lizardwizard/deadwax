/// The letters over a long list on the Apple TV (tvAlbumsIndex.dc.html), Albums' and Artists': the phone's index - its 27, its
/// rule for how long is long - each with where its first is in the list, which the TV draws as one run with no headers. In a year
/// order the phone's index is the decades there are albums of (T6), and they are the letters: every rule here is theirs too.
public struct TVLetters: Sendable, Equatable {
    public struct Letter: Sendable, Equatable, Identifiable {
        public let label: String
        /// What VoiceOver says.
        public let spoken: String
        /// Its first one's place in the list; nil with nothing under it, where the phone's goes on to the next that has.
        public let first: Int?
        public var id: String { label }
    }

    /// How long the remote rests on a letter before the list goes there, so that passing over it asks for no covers.
    public static let rest = 0.2
    /// How long the remote may be on no letter and still be among them: between two it may be on neither.
    public static let between = 0.1

    public let all: [Letter]
    /// They are decades ("1990"), wider than a letter.
    public let decades: Bool

    /// Nil where the phone draws no index.
    public init?(_ view: ShelfView, kind: ShelfIndex.Kind?) {
        guard let kind, let index = view.index, !index.isEmpty else { return nil }
        decades = kind == .decades
        var starts: [Int] = [], count = 0
        for group in view.groups {
            starts.append(count)
            count += group.items.count
        }
        all = index.map { (entry: ShelfIndex.Entry) -> Letter in
            // a decade is there only for the albums it has, under the first of its years; a letter always is, and may have none
            let its = kind == .decades || view.groups[entry.group].label == entry.label
            return Letter(label: entry.label, spoken: entry.accessibility, first: its ? starts[entry.group] : nil)
        }
    }

    /// Where a letter's first is in the list.
    public func first(_ label: String) -> Int? {
        all.first { $0.label == label }?.first
    }

    /// The letter whose first down goes to from `last`, the one the remote is on: once it has `moved` to another since it came, or
    /// where that first is in the top row already. Nil only passing through: back into the list where it was.
    public func down(from last: String?, moved: Bool, top place: Int, across: Int) -> String? {
        guard let last, moved || starts(last, inRowOf: place, across: across) else { return nil }
        return last
    }

    /// Whether a letter's first is in the row the one at `place` is in.
    func starts(_ label: String, inRowOf place: Int, across: Int) -> Bool {
        first(label).map { $0 / across == place / across } ?? false
    }

    /// The letter the list is at, whose top row holds the one at `place`: the one the remote was last on, where its own first is
    /// in that row, else that of the first in the row - which can be the letter before's, a letter beginning anywhere along it.
    public func at(_ place: Int, across: Int, last: String?) -> String? {
        let row = place / across * across
        if let last, starts(last, inRowOf: place, across: across) { return last }
        return all.last { (letter: Letter) -> Bool in letter.first.map { $0 <= row } ?? false }?.label
    }
}
