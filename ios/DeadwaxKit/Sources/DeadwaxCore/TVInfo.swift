/// Now Playing's Info on the Apple TV (tvNowPlayingInfo.dc.html): the song's facts and who played on it, all of them the
/// phone's own rows in the phone's words, as one list the remote goes down to read. Nothing in it is pressed.
public struct TVInfo: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        /// Known by what it is, so an answer that adds a row ahead of it leaves it the row it was.
        public let id: String
        public let label: String
        public let value: String
    }

    public struct Group: Sendable, Equatable, Identifiable {
        public let title: String
        public let rows: [Row]
        public var id: String { title }
    }

    /// Of the phone's facts, those Now Playing doesn't say already, in the drawing's order - and Written by last.
    static let facts = [AboutFactWords.track, AboutFactWords.disc, AboutFactWords.released, AboutFactWords.writtenBy]
    public static let noteID = "note"

    public let song: Group
    /// Nil where the phone has none: deadwax out of reach with nothing kept.
    public let credits: Group?
    /// Whose the credits are, or why there are none: the list's last.
    public let note: String?

    public init(_ song: Song, facts: AboutFacts, credits state: CreditsAsk.State) {
        let format = LevelWords.formatWords(FileFacts(song: song))
        let rows = [InfoRow(label: AboutFactWords.format, value: format.isEmpty ? LevelWords.notKnown : format), facts.size]
        // the writers once, by the phone's rule: here only while the credits give none
        let said = facts.songRows(credited: CreditsBlock.writes(state)) + facts.album
        let named = Self.facts.compactMap { (label: String) -> InfoRow? in said.first { $0.label == label } }
        self.song = Group(title: AboutFactWords.theSong, rows: (rows.compactMap { $0 } + named).map {
            Row(id: $0.label, label: $0.label, value: $0.value)
        })
        // opened: what the phone folds away under "N more credits" is here with the rest, and its way on isn't
        guard let block = CreditsBlock.phone(state, canEdit: false, opened: true) else {
            credits = nil
            note = nil
            return
        }
        credits = Group(title: block.legend, rows: block.performers.enumerated().map { place, row in
            Row(id: "played.\(place)", label: row.name, value: row.did)
        } + block.lines.enumerated().map { place, line in
            Row(id: "made.\(place)", label: line.label, value: line.names)
        })
        note = block.note
    }

    /// Where the remote is now that an answer has come, from the stop `id`, `was` the stops before it: there still, but from the
    /// note with the credits come in over it, to the first of them - the note goes as far down as there are rows. Nil: its row has
    /// gone.
    public func stays(_ id: String, was: [String]) -> String? {
        if id == Self.noteID, let first = credits?.rows.first?.id, !was.contains(first) { return first }
        return ids.contains(id) ? id : nil
    }

    /// Every stop of the list, from its top.
    public var ids: [String] {
        (song.rows + (credits?.rows ?? [])).map(\.id) + (note == nil ? [] : [Self.noteID])
    }
}
