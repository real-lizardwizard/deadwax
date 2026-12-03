import Foundation

/// The Mac's Edit album, its Release tab and foot (U4a - notes/ios.md "The Mac editor's foot (U4a)"; App Design's
/// answers of 3 Dec and their board, MacEditorRelease.dc.html): what the tab and the foot draw that isn't already a
/// word of RetagWords' or EditWords' - which pressings the list shows before Show N more releases, a pressing row's
/// third line and its whole words, What Apply does open as a line per tag, the chosen pressing's tracks beside your
/// files, and the foot's one status line. Nothing here asks anything: every fact is the search's, the preview's or the
/// files' read, as they were.
public enum EditRelease {
    // MARK: the pressing list, capped (answer 3)

    /// How many pressings the list shows before Show N more releases.
    public static let pressingCap = 5

    /// The pressings the list shows, in its order, and how many Show N more releases opens.
    public struct Pressings: Sendable, Equatable {
        public let shown: [RetagCandidate]
        public let hidden: Int
    }

    /// The first `pressingCap`, and the folder's own pressing and the one chosen wherever they are - each in its place,
    /// left out of the count - or every one: opened, or with one alone left over (never hide exactly one: with 6, 6).
    public static func pressings(_ candidates: [RetagCandidate], albumRelease: String, chosen: String?,
                                 open: Bool) -> Pressings {
        let all = Pressings(shown: candidates, hidden: 0)
        guard !open, candidates.count > pressingCap + 1 else { return all }
        let shown = candidates.enumerated().filter { (at: Int, candidate: RetagCandidate) -> Bool in
            at < pressingCap || Retag.isCurrent(candidate.release, albumRelease) || candidate.id == chosen
        }.map(\.element)
        let hidden = candidates.count - shown.count
        return hidden > 1 ? Pressings(shown: shown, hidden: hidden) : all
    }

    // MARK: a pressing's row (answer 10)

    /// The row's third line: its labels, its barcode and - for more than one disc - its tracks per disc ("3 + 3 + 3 +
    /// 2"; one disc's count is the row's own at its right), those MusicBrainz has, ` · `-joined. "" for none.
    public static func thirdLine(_ release: PageRelease) -> String {
        [labels(release), barcode(release), perDisc(release)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
    }

    /// Its labels, each once (Pressings.facts' way), `/`-joined.
    static func labels(_ release: PageRelease) -> String {
        WebText.unique(release.labelInfo.map { JSText.trim($0.label ?? "") }.filter { !$0.isEmpty })
            .joined(separator: " / ")
    }

    /// Its barcode: "" when MusicBrainz has none, or nobody entered one.
    static func barcode(_ release: PageRelease) -> String { JSText.trim(release.barcode ?? "") }

    /// Each disc's track count, `+`-joined - "?" for a disc MusicBrainz didn't count; "" for one disc, or none counted.
    public static func perDisc(_ release: PageRelease) -> String {
        guard release.media.count > 1 else { return "" }
        let counts = release.media.map { (medium: MBMedium) -> Int? in
            medium.trackCount ?? (medium.tracks.isEmpty ? nil : medium.tracks.count)
        }
        guard counts.contains(where: { $0 != nil }) else { return "" }
        return counts.map { (count: Int?) -> String in count.map { String($0) } ?? "?" }.joined(separator: " + ")
    }

    /// A row's whole words - on the pointer and to VoiceOver: the phone's (EditWords.releaseRow), then what the third
    /// line draws, and what is never drawn: its status, its full date, its packaging and its discs' titles.
    public static func pressingRow(_ release: PageRelease, current: Bool) -> String {
        var parts = [EditWords.releaseRow(release, current: current), labels(release)]
        let code = barcode(release)
        if !code.isEmpty { parts.append(Words.barcode(code)) }
        let discs = perDisc(release)
        if !discs.isEmpty { parts.append(Words.perDisc(discs)) }
        parts.append(JSText.trim(release.status ?? ""))
        let date = JSText.trim(release.knownDate)
        if date.utf16.count > 4 { parts.append(date) }
        let packaging = JSText.trim(release.packaging ?? "")
        if !packaging.isEmpty { parts.append(Words.packaging(packaging)) }
        for (at, medium) in release.media.enumerated() {
            let title = JSText.trim(medium.title ?? "")
            if !title.isEmpty { parts.append(Words.discTitle(medium.position ?? at + 1, title)) }
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    // MARK: What Apply does, open (answer 4)

    /// A tag the preview changes, as the open summary says it: what it was and will be when that is the same on every
    /// file it changes ("date 1980 → 2003") - (U4a's review) and on how many when that isn't every file of the album
    /// ("date 1980 → 2003 on 3 files"; no count means every file) - how many files when it differs from file to file
    /// ("title on 10 files"), or - a MusicBrainz id - its name alone.
    public struct TagLine: Sendable, Equatable, Identifiable {
        public enum Said: Sendable, Equatable {
            /// `on`: how many files it changes - nil when that is every file the preview lists.
            case change(from: String, to: String, on: Int?)
            case files(Int)
            case name
        }

        public let tag: String
        public let said: Said

        public var id: String { tag }

        public init(tag: String, said: Said) {
            self.tag = tag
            self.said = said
        }
    }

    /// Every tag the preview changes, once, in the order the files first change it.
    public static func tagLines(_ plan: RetagPlan) -> [TagLine] {
        var order: [String] = []
        var changes: [String: [TagChange]] = [:]
        for file in plan.changedFiles {
            for change in file.changes {
                if changes[change.tag] == nil { order.append(change.tag) }
                changes[change.tag, default: []].append(change)
            }
        }
        return order.map { (tag: String) -> TagLine in
            let all = changes[tag] ?? []
            if tag.hasPrefix("musicbrainz_") { return TagLine(tag: tag, said: .name) }
            guard let first = all.first, all.allSatisfy({ $0.from == first.from && $0.to == first.to }) else {
                return TagLine(tag: tag, said: .files(all.count))
            }
            return TagLine(tag: tag, said: .change(from: first.from, to: first.to,
                                                   on: all.count < plan.files.count ? all.count : nil))
        }
    }

    // MARK: the problems What Apply does lists (U4a's review)

    /// The problem lines What Apply does shows now, in its order: the last apply's own, then the preview's while it is
    /// the one in hand and none is being worked out. One list: the box draws it and the foot counts it - never "2
    /// problems" over a box listing three. (U4a's second look, App Design) A sentence said twice - the apply's problem
    /// the new preview finds again - is one line, where it first came, and counted once.
    public static func problemLines(appliedProblems: [String], plan: RetagPlan?, planning: Bool) -> [String] {
        var listed = Set<String>()
        return (appliedProblems + (planning ? [] : plan?.problems ?? [])).filter { (problem: String) -> Bool in
            listed.insert(problem).inserted
        }
    }

    // MARK: the tracks beside your files (answer 11)

    /// A line of the Tracks box: a track and the file the server paired with it, a track no file reached (No file), or
    /// a file the tracklist didn't reach (No track) - and how their lengths compare, by Tracklist's own thresholds.
    public struct TrackRow: Sendable, Equatable, Identifiable {
        public enum Kind: Sendable, Equatable {
            case paired, noFile, noTrack
        }

        public let id: String
        public let kind: Kind
        /// The track's number as Tags writes one ("7", on a set "2-03"); "" for a file with no track.
        public let number: String
        public let title: String
        /// The track's length and the file's, "4:43" - (U4a's review) "—" while one isn't known, "" for no track or no
        /// file.
        public let length: String
        public let file: String
        public let fileLength: String
        /// The file's length less the track's, in whole seconds, when both are known.
        public let delta: Int?
        /// Past `Tracklist.lengthToleranceSeconds`.
        public let differs: Bool
        /// Off by `otherVersionSeconds` and `otherVersionShare` of the track or more (Tracklist.isOtherVersion):
        /// another recording of the song?
        public let otherVersion: Bool

        /// Shown while the box is short: a length past the tolerance, No file, No track.
        public var needsALook: Bool { kind != .paired || differs }
    }

    /// The chosen pressing's tracks beside your files: every line, and the counts the verdict says.
    public struct Tracks: Sendable, Equatable {
        public let rows: [TrackRow]
        public let tracks: Int
        public let files: Int

        /// The lines the short box shows.
        public var lookAt: [TrackRow] { rows.filter(\.needsALook) }

        /// (U4a's review) The tracks paired with a file, and those of them whose lengths couldn't be compared - one
        /// side's not known. Never in the short box (a pressing with no lengths would list every line): the verdict
        /// counts them, and the whole table shows each with a dash.
        public var paired: Int { rows.filter { $0.kind == .paired }.count }
        public var unknown: Int { rows.filter { $0.kind == .paired && $0.delta == nil }.count }
    }

    /// Each track of `release` in running order, with the file the preview paired it with - the server's own pairing,
    /// its `track_position` the track's running position (Retag.tracks, what the payload sent) - and then each file it
    /// paired with none. `lengths` is your files' read (AlbumFile.length, seconds, 0 for unknown) by name. A length
    /// unknown on either side is never a difference.
    public static func tracks(_ release: PageRelease, plan: RetagPlan, lengths: [String: Double]) -> Tracks {
        let tracks = Retag.tracks(release)
        let discs = release.media.count
        var used: Set<String> = []
        var rows: [TrackRow] = []
        for track in tracks {
            let number = TagEdit.trackLabel(position: track.discPosition, disc: track.disc, discs: discs)
            let seconds = Tracklist.seconds(track.lengthMs)
            let length = said(seconds)
            guard let file = plan.files.first(where: { $0.matched && $0.trackPosition == track.position
                && !used.contains($0.filename) }) else {
                rows.append(TrackRow(id: "track \(track.position)", kind: .noFile, number: number, title: track.title,
                                     length: length, file: "", fileLength: "", delta: nil, differs: false,
                                     otherVersion: false))
                continue
            }
            used.insert(file.filename)
            let own = fileSeconds(lengths[file.filename])
            let delta = seconds.flatMap { (track: Int) -> Int? in own.map { $0 - track } }
            let differs = delta.map { abs($0) > Tracklist.lengthToleranceSeconds } ?? false
            rows.append(TrackRow(id: "track \(track.position)", kind: .paired, number: number, title: track.title,
                                 length: length, file: file.filename, fileLength: said(own),
                                 delta: delta, differs: differs,
                                 otherVersion: differs && Tracklist.isOtherVersion(delta ?? 0, base: seconds)))
        }
        for file in plan.files where !used.contains(file.filename) {
            let own = fileSeconds(lengths[file.filename])
            rows.append(TrackRow(id: "file \(file.filename)", kind: .noTrack, number: "", title: "", length: "",
                                 file: file.filename, fileLength: said(own),
                                 delta: nil, differs: false, otherVersion: false))
        }
        return Tracks(rows: rows, tracks: tracks.count, files: plan.files.count)
    }

    /// A file's length in whole seconds, as the track's is rounded - nil when the read has none (0).
    static func fileSeconds(_ length: Double?) -> Int? {
        guard let length, length.isFinite, length > 0 else { return nil }
        return Int(WebText.round(length))
    }

    /// A length as the track's is said ("4:05") - (U4a's review) a dash while it isn't known.
    private static func said(_ seconds: Int?) -> String {
        seconds.map { (whole: Int) -> String in Format.trackTime(Double(whole)) } ?? Words.unknownLength
    }

    // MARK: the words

    public enum Words {
        /// (answer 12) Each outstanding issue's own mark, at the end of its line - and its name to VoiceOver.
        public static let itsFine = "It's fine"
        public static func markFine(_ issue: String) -> String { "Mark \(issue) fine" }
        /// (answer 3) The list's last row, while pressings are folded away.
        public static func showMore(_ count: Int) -> String {
            "Show \(AlbumInfo.grouped(count)) more release\(count == 1 ? "" : "s")"
        }
        /// (answer 10) A row's words, past the phone's.
        public static func barcode(_ code: String) -> String { "Barcode \(code)" }
        public static func perDisc(_ counts: String) -> String { "Tracks per disc \(counts)" }
        public static func packaging(_ packaging: String) -> String { "Packaging \(packaging)" }
        public static func discTitle(_ disc: Int, _ title: String) -> String { "Disc \(disc): \(title)" }
        /// (answer 4) A tag whose change differs from file to file.
        public static func onFiles(_ count: Int) -> String {
            "on \(AlbumInfo.grouped(count)) file\(count == 1 ? "" : "s")"
        }
        /// A tag line, to VoiceOver - the per-file list's way ("date: 1980, 2003"; "date: 1980, 2003, on 3 files").
        public static func tagLine(_ line: TagLine) -> String {
            switch line.said {
            case .change(let from, let to, let on):
                let change = "\(line.tag): \(from.isEmpty ? "—" : from), \(to)"
                return on.map { (count: Int) -> String in "\(change), \(onFiles(count))" } ?? change
            case .files(let count): return "\(line.tag) \(onFiles(count))"
            case .name: return line.tag
            }
        }
        /// (answer 11) The Tracks box.
        public static let showAllTracks = "Show all tracks"
        public static let readingYourFiles = "Reading your files…"
        public static let yourFile = "Your file"
        public static let itsLength = "Its length"
        public static let noFile = "No file"
        public static let noTrack = "No track"
        public static let anotherVersion = "another version?"
        /// (U4a's review) A length not known, in the whole table.
        public static let unknownLength = "—"
        /// The file's length against the track's, signed: "+4 s", "-3 s".
        public static func difference(_ seconds: Int) -> String { "\(seconds < 0 ? "-" : "+")\(abs(seconds)) s" }
        /// What a line says in the box's last column: its difference (and "another version?"), No file, No track.
        public static func note(_ row: TrackRow) -> String {
            switch row.kind {
            case .noFile: return noFile
            case .noTrack: return noTrack
            case .paired:
                guard row.differs, let delta = row.delta else { return "" }
                return row.otherVersion ? "\(difference(delta)) \u{00B7} \(anotherVersion)" : difference(delta)
            }
        }
        /// The box's first line: "10 tracks · 10 files · all within 2 s" - (U4a's review, App Design) only when every
        /// pair's lengths were compared - else what differs and how many lengths aren't known: "2 differ", "3 lengths
        /// unknown", "2 differ · 3 lengths unknown", and "lengths unknown" when no pair's is known.
        public static func verdict(_ tracks: Tracks) -> String {
            let differing = tracks.lookAt.count
            let files = "\(AlbumInfo.grouped(tracks.files)) file\(tracks.files == 1 ? "" : "s")"
            var said: [String] = []
            if differing > 0 { said.append("\(differing) \(differing == 1 ? "differs" : "differ")") }
            if tracks.unknown > 0 { said.append(lengthsUnknown(tracks.unknown, of: tracks.paired)) }
            if said.isEmpty { said.append("all within \(Tracklist.lengthToleranceSeconds) s") }
            return ([EditWords.tracks(tracks.tracks), files] + said).joined(separator: " \u{00B7} ")
        }
        /// "3 lengths unknown" - "lengths unknown" when that is every pair.
        public static func lengthsUnknown(_ count: Int, of pairs: Int) -> String {
            count >= pairs ? "lengths unknown"
                : "\(AlbumInfo.grouped(count)) length\(count == 1 ? "" : "s") unknown"
        }
        /// (answer 2) The foot's line: the plan's problems - and the last apply's - said in What Apply does.
        public static func problems(_ count: Int) -> String {
            "\(AlbumInfo.grouped(count)) problem\(count == 1 ? "" : "s") - see What Apply Does"
        }
        /// The foot's line while the preview is worked out.
        public static let working = "Working out what Apply would do…"
        /// Beside the problems' line: the tab brought to What Apply does - and its name to VoiceOver.
        public static let show = "Show"
        public static let showSpoken = "Show the problems in What Apply does"
    }
}

/// The Mac's Edit album, its foot's line on Release and Tags (U4a, App Design's answer 2): the most pressing thing to
/// say, one at a time, in its colour - else the tab's own line.
public enum EditFoot {
    public enum Tone: Sendable, Equatable {
        case plain, error, warning, done
    }

    public struct Line: Sendable, Equatable {
        public let words: String
        public let tone: Tone
        /// Show beside it: the problems said in What Apply does.
        public let shows: Bool

        public init(words: String, tone: Tone, shows: Bool = false) {
            self.words = words
            self.tone = tone
            self.shows = shows
        }
    }

    /// Release's: the apply's error; the preview's failure (none being worked out, none in hand); the last apply's own
    /// problems (amber - an apply that ended with problems never reads as a clean result); the result; the plan's
    /// problems; "Working out what Apply would do…"; else `line`. `plan` is the preview while it is current. (U4a's
    /// review) A count of problems is every problem line What Apply does shows then (EditRelease.problemLines).
    public static func releaseLine(applyError: String?, previewError: String?, appliedProblems: [String],
                                   applied: String?, plan: RetagPlan?, planning: Bool, line: String) -> Line {
        let problems = EditRelease.problemLines(appliedProblems: appliedProblems, plan: plan, planning: planning).count
        if let applyError { return Line(words: applyError, tone: .error) }
        if !planning, plan == nil, let previewError { return Line(words: previewError, tone: .error) }
        if !appliedProblems.isEmpty {
            return Line(words: EditRelease.Words.problems(problems), tone: .warning, shows: true)
        }
        if let applied { return Line(words: applied, tone: .done) }
        if problems > 0 {
            return Line(words: EditRelease.Words.problems(problems), tone: .warning, shows: true)
        }
        if planning { return Line(words: EditRelease.Words.working, tone: .plain) }
        return Line(words: line, tone: .plain)
    }

    /// Tags': the apply's error, the preview's failure, the result, "Working out what Apply would do…", else `line`.
    /// Its plan's problems stay in its editor, which has no What Apply does to point at - and they keep Apply off.
    public static func tagsLine(applyError: String?, previewError: String?, applied: String?, plan: TagEditPlan?,
                                planning: Bool, line: String) -> Line {
        if let applyError { return Line(words: applyError, tone: .error) }
        if !planning, plan == nil, let previewError { return Line(words: previewError, tone: .error) }
        if let applied { return Line(words: applied, tone: .done) }
        if planning { return Line(words: EditRelease.Words.working, tone: .plain) }
        return Line(words: line, tone: .plain)
    }
}
