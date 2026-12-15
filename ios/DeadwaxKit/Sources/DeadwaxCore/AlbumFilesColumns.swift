import Foundation

// (Albums' Format, Quality and Size - notes/ios.md "Albums' Format, Quality and Size (12 Dec)"; deadwax-plans/
// mac-album-files-start-note.md with App Design's ruling of 12 Dec) Three more columns to tick on the Mac's Albums list,
// from deadwax 3.0.7's GET /deadwax/navidrome/album_files (src/album_files.py): the answer as read, the cells' words and
// what's kept of it - pure, tested on Linux. (Album info's own `AlbumFiles` is another thing: one album's files on disk.)

/// The answer: each album's files by Navidrome's album id - an album that doesn't read left out, never the answer.
public struct AlbumFilesAnswer: Decodable, Sendable, Equatable {
    public let albums: [String: AlbumFilesEntry]

    enum CodingKeys: String, CodingKey { case albums }
}

/// One album's: its kinds of file (most songs first), their bytes together and the songs counted.
public struct AlbumFilesEntry: Decodable, Sendable, Equatable {
    public let kinds: [AlbumFileKind]
    public let size: Int64?
    public let songs: Int

    enum CodingKeys: String, CodingKey { case kinds, size, songs }
}

/// One kind: a suffix, its depth and rate when Navidrome gave them, its songs' mean bit rate (3.0.7: every kind's) - a
/// kind that doesn't read left out.
public struct AlbumFileKind: Decodable, Sendable, Equatable {
    public let suffix: String
    public let bitDepth: Int?
    public let samplingRate: Int?
    public let bitRate: Int?
    public let songs: Int
}

extension AlbumFilesAnswer {
    public init(from decoder: any Decoder) throws {
        albums = try decoder.container(keyedBy: CodingKeys.self).looseMap(AlbumFilesEntry.self, .albums) ?? [:]
    }
}

extension AlbumFilesEntry {
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        kinds = fields.looseList(AlbumFileKind.self, .kinds) ?? []
        size = fields.looseField(Int64.self, .size)
        songs = fields.looseField(Int.self, .songs) ?? 0
    }
}

/// The three cells' words (the ruling's 5): each column marks its own words - its first among the album's kinds, then
/// "+N" for its other words there - so FLAC 16/44.1 with FLAC 24/96 reads "FLAC" and "16/44.1 +1".
public enum AlbumFilesWords {
    /// The three columns' keys, on Albums (MacAlbumsPage) and in its orders (MacListOrders.Albums).
    public static let keys: Set<String> = ["format", "quality", "size"]
    /// The first deadwax whose answer tells AAC from ALAC (3.0.6, with the route, was never tagged).
    static let since = [3, 0, 7]

    /// A cell: its words, VoiceOver's, and the pointer's ("" for none).
    public struct Cell: Equatable, Sendable {
        public let words: String
        public let spoken: String
        public let help: String
    }

    /// Whether a deadwax of `version` (/me's) has the three: its three leading whole numbers - anything from a hyphen on
    /// ignored - at `since` or later. Anything else isn't a version: not offered.
    public static func offered(version: String?) -> Bool {
        let parts = (version ?? "").prefix { $0 != "-" }.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { $0.allSatisfy { $0.isASCII && $0.isNumber } ? Int($0) : nil }
        return parts.count == 3 && numbers.count == 3 && !numbers.lexicographicallyPrecedes(since)
    }

    /// A kind's Format: its suffix in capitals - an MP4 ALAC over Album info's 400 kbps, else AAC, by its bit rate, or its
    /// suffix ("M4A") with none; "" for no suffix.
    static func format(_ kind: AlbumFileKind) -> String {
        let suffix = WebText.trim(kind.suffix).lowercased()
        guard AlbumInfo.mp4.contains(suffix), let kbps = kind.bitRate, kbps > 0 else { return suffix.uppercased() }
        return kbps > AlbumInfo.alacOverKbps ? "ALAC" : "AAC"
    }

    /// A kind's Quality, the songs' rule (MacColumnFacts.quality): its bit rate left out for a lossless format.
    static func quality(_ kind: AlbumFileKind, spoken: Bool = false) -> String {
        let format = format(kind)
        let kbps = AlbumInfo.lossless.contains(format.lowercased()) ? nil : kind.bitRate
        return MacColumnFacts.quality(format: format, bits: kind.bitDepth, hertz: kind.samplingRate, kbps: kbps,
                                      spoken: spoken)
    }

    /// The album's kinds that name a format, in the answer's order.
    static func kinds(_ entry: AlbumFilesEntry?) -> [AlbumFileKind] {
        (entry?.kinds ?? []).filter { !format($0).isEmpty }
    }

    /// Words each once, in order, "" left out.
    static func distinct(_ words: [String]) -> [String] {
        var seen = Set<String>()
        return words.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    public static func format(_ entry: AlbumFilesEntry?) -> Cell {
        cell(kinds(entry), words: { format($0) }, spoken: { format($0) })
    }

    public static func quality(_ entry: AlbumFilesEntry?) -> Cell {
        cell(kinds(entry), words: { quality($0) }, spoken: { quality($0, spoken: true) })
    }

    /// Size: "312 MB"; blank for none or 0.
    public static func size(_ entry: AlbumFilesEntry?) -> String {
        guard let bytes = entry?.size, bytes > 0 else { return "" }
        return Bytes.words(bytes)
    }

    /// A column's cell: the first kind's words that has some, " +N" for its other words (VoiceOver: ", and N more"); the
    /// pointer every kind, a line each ("FLAC 16/44.1 · 9 songs"), while this column or the other is marked.
    static func cell(_ kinds: [AlbumFileKind], words: (AlbumFileKind) -> String,
                     spoken: (AlbumFileKind) -> String) -> Cell {
        guard let first = kinds.first(where: { !words($0).isEmpty }) else { return Cell(words: "", spoken: "", help: "") }
        let more = distinct(kinds.map(words)).count - 1
        let marked = distinct(kinds.map { format($0) }).count > 1 || distinct(kinds.map { quality($0) }).count > 1
        let lines = kinds.map { (kind: AlbumFileKind) -> String in
            "\(named(kind))\(AlbumInfo.dot)\(DownloadWords.songs(kind.songs))"
        }
        return Cell(words: more > 0 ? "\(words(first)) +\(more)" : words(first),
                    spoken: more > 0 ? "\(spoken(first)), and \(more) more" : spoken(first),
                    help: marked ? lines.joined(separator: "\n") : "")
    }

    /// An album's fact in a Mac-only order: Format's word (no mark), Quality's rank, Size's bytes - missing for none.
    public static func fact(_ entry: AlbumFilesEntry?, key: String) -> MacListOrders.Fact {
        switch key {
        case "format": return .words(kinds(entry).first.map { format($0) })
        case "quality": return .number(rank(entry))
        default: return .number(entry?.size.flatMap { $0 > 0 ? Double($0) : nil })
        }
    }

    /// Quality's order, by the kind its cell names: lossless above lossy - lossless by depth, then rate; lossy by bit rate.
    static func rank(_ entry: AlbumFilesEntry?) -> Double? {
        guard let kind = kinds(entry).first(where: { !quality($0).isEmpty }) else { return nil }
        guard AlbumInfo.lossless.contains(format(kind).lowercased()) else { return Double(kind.bitRate ?? 0) }
        return 1e12 + Double(kind.bitDepth ?? 0) * 1e7 + Double(kind.samplingRate ?? 0)
    }

    // (Quality in the album editor - notes/ios.md "Quality in the album editor (15 Dec)") The Mac's Edit album: the
    // files read from the disk (/library/tracks) in these words - each Tags row's Quality, and the header's kinds.

    /// A kind's format and quality: "FLAC 16/44.1"; VoiceOver's "FLAC, 16-bit, 44.1 kHz".
    static func named(_ kind: AlbumFileKind, spoken: Bool = false) -> String {
        [format(kind), quality(kind, spoken: spoken)].filter { !$0.isEmpty }.joined(separator: spoken ? ", " : " ")
    }

    /// A file as a kind of one song: an MP4 ALAC or AAC by its codec (else `format`'s 400 kbps), its depth and rate,
    /// its bit rate in kbps (bits a second ÷ 1000, rounded) - nil for none; lossless by format, never by a depth.
    public static func kind(_ file: AlbumFile) -> AlbumFileKind {
        let suffix = WebText.trim(file.format).lowercased(), codec = file.codec.lowercased()
        let inside = !AlbumInfo.mp4.contains(suffix) ? suffix
            : codec == "alac" ? "alac" : codec.hasPrefix("mp4a.40.") ? "aac" : suffix
        return AlbumFileKind(suffix: inside, bitDepth: whole(file.bitsPerSample), samplingRate: whole(file.sampleRate),
                             bitRate: whole(file.bitrate.map { $0 / 1000 }), songs: 1)
    }

    static func whole(_ value: Double?) -> Int? {
        guard let value, let whole = Int(exactly: value.rounded()), whole > 0 else { return nil }
        return whole
    }

    /// The folder holds more than one format: each Tags row then names its own.
    public static func mixed(_ files: [AlbumFile]) -> Bool {
        distinct(files.map { format(kind($0)) }).count > 1
    }

    /// A Tags row's Quality: "16/44.1" - "MP3 320 kbps" `mixed`; the pointer always its format and quality.
    public static func song(_ file: AlbumFile, mixed: Bool) -> Cell {
        let one = kind(file)
        return mixed ? Cell(words: named(one), spoken: named(one, spoken: true), help: named(one))
            : Cell(words: quality(one), spoken: quality(one, spoken: true), help: named(one))
    }

    /// The files summed up as /album_files sums an album's songs (src/album_files.py album_files): a kind per suffix,
    /// depth and rate, its songs' mean bit rate (a half up); most songs first, then by suffix, the higher depth, the
    /// higher rate; KINDS_MAX (8) kept; the bytes added up.
    public static func entry(_ files: [AlbumFile]) -> AlbumFilesEntry {
        struct Key: Hashable { let suffix: String, depth: Int?, rate: Int? }
        var held: [Key: (songs: Int, sum: Int, said: Int)] = [:]
        for one in files.map({ (file: AlbumFile) -> AlbumFileKind in kind(file) }) {
            let key = Key(suffix: one.suffix, depth: one.bitDepth, rate: one.samplingRate)
            let now = held[key] ?? (0, 0, 0)
            held[key] = (now.songs + 1, now.sum + (one.bitRate ?? 0), now.said + (one.bitRate == nil ? 0 : 1))
        }
        let order = { (one: (key: Key, value: (songs: Int, sum: Int, said: Int))) in
            (-one.value.songs, one.key.suffix, -(one.key.depth ?? 0), -(one.key.rate ?? 0))
        }
        let kinds = held.sorted { order($0) < order($1) }.prefix(8).map { (key, count) in
            AlbumFileKind(suffix: key.suffix, bitDepth: key.depth, samplingRate: key.rate,
                          bitRate: count.said > 0 ? (2 * count.sum + count.said) / (2 * count.said) : nil,
                          songs: count.songs)
        }
        let size = files.isEmpty ? nil : files.reduce(Int64(0)) { $0 &+ Int64(whole($1.size) ?? 0) }
        return AlbumFilesEntry(kinds: kinds, size: size, songs: files.count)
    }
}

/// What the Mac keeps of the answers, per scope, in memory only (the ruling's 9) - and when it asks: once per scope and
/// index generation (LibraryModel's), the last answer's ETag sent, never while one is out. A failure is that generation's
/// answer too, so nothing loops: the last answer stays (blank only while nothing is kept); a 404 of FastAPI's own (an
/// older deadwax) takes the three away while /me's version is the one it came under; a 413 (a library past the Shuffle's
/// most) stops that scope's asks. All of it for one person on one server (ServerModel.person) - another starts afresh.
public struct AlbumFilesState: Sendable, Equatable {
    struct Scope: Sendable, Equatable {
        var albums: [String: AlbumFilesEntry]?
        var etag: String?
        var asked: Int?
        var serial = 0
        var out = false
        var tooBig = false
    }

    public let person: Int
    private var scopes: [String: Scope] = [:]
    /// The version a 404 came under.
    public private(set) var older: String?

    public init(person: Int = 0) { self.person = person }

    public func offered(version: String?) -> Bool { AlbumFilesWords.offered(version: version) && older != version }
    public func albums(_ scope: String, person: Int) -> [String: AlbumFilesEntry]? {
        person == self.person ? scopes[scope]?.albums : nil
    }
    /// One more each time a scope's answer changes - what a Mac-only order by one of the three sorts again on.
    public func serial(_ scope: String) -> Int { scopes[scope]?.serial ?? 0 }

    /// Whether to ask for `scope` at `generation` now.
    public func wants(_ scope: String, generation: Int, version: String?, person: Int) -> Bool {
        let now = scopes[scope] ?? Scope()
        return person == self.person && offered(version: version) && !now.out && !now.tooBig && now.asked != generation
    }

    /// The ask gone out: the ETag to send with it.
    public mutating func asking(_ scope: String) -> String? {
        scopes[scope, default: Scope()].out = true
        return scopes[scope]?.etag
    }

    /// What the ask at `generation` came to - for `person` alone. Cancelled: as if never asked.
    public mutating func ended(_ scope: String, generation: Int, _ result: Result<DeadwaxClient.Fetched<AlbumFilesAnswer>,
                               any Error>, version: String?, person: Int) {
        guard person == self.person else { return }
        var now = scopes[scope] ?? Scope()
        now.out = false
        switch result {
        case .success(.fresh(let answer, let etag)):
            (now.albums, now.etag, now.serial) = (answer.albums, etag, now.serial + 1)
        case .success(.unchanged):
            break
        case .failure(let error):
            if APIFailure.isCancellation(error) {
                scopes[scope] = now
                return
            }
            if PlaylistPicture.olderDeadwax(error) { older = version }
            if (error as? APIFailure)?.answer?.status == 413 { now.tooBig = true }
        }
        now.asked = generation
        scopes[scope] = now
    }
}
