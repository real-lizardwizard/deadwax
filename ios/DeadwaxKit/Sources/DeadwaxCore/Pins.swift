import Foundation

// Pins in the apps (27 Nov - notes/ios.md "Pins in the apps (27 Nov)"): the albums and artists a person pinned, as
// the server keeps them (src/routes/pins.py, its rules src/pins.py) - deadwax's own, per person, never Navidrome's
// stars, and the same pins the web's Home shows, in the same order. The web's rules are ui/src/lib/pins.ts; these are
// them, scalar for scalar where they fold a name, with what the apps add: the Library's Pinned part (PinShelf), Edit's
// one PUT (PinRules.arranged), and which answer is the newest (PinBook).
//
// - GET answers every pin as it is now, an album's with its state and Navidrome's id to open it by (null unless it is
//   present), an artist's with their MusicBrainz id when the pin keys on one. Every answer - a PUT's and a toggle's
//   too - is the whole list.
// - A toggle says what it is and whether it should end up pinned (`pinned`), so asking twice is asking once: an album
//   by its release (or by Navidrome's id, from which deadwax reads the release), an artist by their MusicBrainz id (or
//   by Navidrome's id and their name). A new pin goes first.
// - A PUT is the whole ordered list by kind and ref, with `known`: every pin the list was made from, so a pin made on
//   another device since keeps its place rather than being unpinned unseen.

/// What a pin is of.
public enum PinKind: String, Codable, Sendable, Hashable, CaseIterable {
    case album, artist
}

/// An album pin's state: present; missing - its folder not there just now; gone - deadwax deleted it. An artist pin
/// is always present. A state the app doesn't know reads as missing: it opens nothing.
public enum PinState: String, Sendable, Hashable {
    case present, missing, gone
}

/// One pin, as GET (and every write) answers it - and as this phone keeps the last answer (KeptPins), in the same
/// fields.
public struct Pin: Codable, Sendable, Hashable, Identifiable {
    public let kind: PinKind
    /// `store:<id>` or `release:<mbid>` for an album, `mb:<mbid>` or `name:<folded>` for an artist.
    public let ref: String
    /// The album's title, or the artist's name.
    public let label: String
    /// An album's artist ("" for an artist).
    public let sub: String
    public let state: PinState
    /// Navidrome's album or artist id to open it by - nil for an album that can't be opened now.
    public let navidromeId: String?
    /// Navidrome's cover id for its picture.
    public let cover: String?
    /// An album pin's release, as the store holds it now.
    public let releaseMbid: String?
    /// An artist pin's MusicBrainz id, when it keys on one.
    public let mbid: String?
    /// Made here and not answered yet: drawn at once, not yet in a PUT.
    public var pending = false

    enum CodingKeys: String, CodingKey {
        case kind, ref, label, sub, state
        case navidromeId = "navidrome_id"
        case cover
        case releaseMbid = "release_mbid"
        case mbid
    }

    public init(kind: PinKind, ref: String, label: String, sub: String = "", state: PinState = .present,
                navidromeId: String? = nil, cover: String? = nil, releaseMbid: String? = nil, mbid: String? = nil,
                pending: Bool = false) {
        self.kind = kind
        self.ref = ref
        self.label = label
        self.sub = sub
        self.state = state
        self.navidromeId = navidromeId
        self.cover = cover
        self.releaseMbid = releaseMbid
        self.mbid = mbid
        self.pending = pending
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) -> String? {
            let value = (try? c.decodeIfPresent(String.self, forKey: key)) ?? nil
            return value?.isEmpty == false ? value : nil
        }
        kind = try c.decode(PinKind.self, forKey: .kind)
        ref = try c.decode(String.self, forKey: .ref)
        label = text(.label) ?? ""
        sub = text(.sub) ?? ""
        state = text(.state).flatMap(PinState.init(rawValue:)) ?? .missing
        navidromeId = text(.navidromeId)
        cover = text(.cover)
        releaseMbid = text(.releaseMbid)
        mbid = text(.mbid)
    }

    /// As GET sends it (what is kept on disk): every field it has, none that it hasn't - never `pending`, the app's own.
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .kind)
        try c.encode(ref, forKey: .ref)
        try c.encode(label, forKey: .label)
        try c.encode(sub, forKey: .sub)
        try c.encode(state.rawValue, forKey: .state)
        try c.encodeIfPresent(navidromeId, forKey: .navidromeId)
        try c.encodeIfPresent(cover, forKey: .cover)
        try c.encodeIfPresent(releaseMbid, forKey: .releaseMbid)
        try c.encodeIfPresent(mbid, forKey: .mbid)
    }

    /// The pin's key: its kind and ref - what a list draws it by and a PUT names it by.
    public var key: String { "\(kind.rawValue):\(ref)" }
    public var id: String { key }
}

/// GET's answer (and every write's): every pin in the person's order, and whether deadwax's database can keep them.
/// A pin of a kind this app doesn't know is passed over, never the whole answer lost. Kept on disk as it was read
/// (KeptPins).
public struct PinsAnswer: Codable, Sendable, Equatable {
    public let pins: [Pin]
    public let canSave: Bool

    enum CodingKeys: String, CodingKey {
        case pins
        case canSave = "can_save"
    }

    public init(pins: [Pin], canSave: Bool = true) {
        self.pins = pins
        self.canSave = canSave
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pins = try c.decode([Lenient].self, forKey: .pins).compactMap(\.pin)
        canSave = try c.decode(Bool.self, forKey: .canSave)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(pins, forKey: .pins)
        try c.encode(canSave, forKey: .canSave)
    }

    /// One element of the list: the pin, or nil for one the app can't read - read either way, so the next is the next.
    private struct Lenient: Decodable {
        let pin: Pin?

        init(from decoder: any Decoder) throws {
            pin = try? Pin(from: decoder)
        }
    }
}

/// An album as the page showing it knows it: its release (the id bridge's, else Navidrome's tag), Navidrome's id, and
/// the store's rows of it (the album page's id bridge) - with the card a new pin shows.
public struct AlbumPinTarget: Sendable, Hashable {
    public let releaseMbid: String?
    public let navidromeId: String?
    public let label: String
    public let sub: String
    public let cover: String?
    /// The store index's rows of the album (`store:<id>` pins of it), when the page has them.
    public let storeIds: [Int]

    public init(releaseMbid: String?, navidromeId: String?, label: String, sub: String, cover: String?,
                storeIds: [Int] = []) {
        self.releaseMbid = MBID.of(releaseMbid)
        self.navidromeId = PinRules.cut(navidromeId)
        self.label = label
        self.sub = sub
        self.cover = PinRules.cut(cover)
        self.storeIds = storeIds
    }
}

/// An artist as their page knows them: their MusicBrainz id, Navidrome's id, their name and picture.
public struct ArtistPinTarget: Sendable, Hashable {
    public let mbid: String?
    public let navidromeId: String?
    public let name: String
    public let cover: String?

    public init(mbid: String?, navidromeId: String?, name: String, cover: String?) {
        self.mbid = MBID.of(mbid)
        self.navidromeId = PinRules.cut(navidromeId)
        self.name = name
        self.cover = PinRules.cut(cover)
    }
}

/// What a pin control pins: an album or an artist.
public enum PinTarget: Sendable, Hashable {
    case album(AlbumPinTarget)
    case artist(ArtistPinTarget)

    public var kind: PinKind {
        switch self {
        case .album: return .album
        case .artist: return .artist
        }
    }

    /// An album you have (its page, a tile's right-click, the ••• menus): Navidrome's album, by the release the id
    /// bridge says (`store`) else Navidrome's own tag - and Navidrome's id, from which deadwax reads the release itself
    /// when the page has none.
    public static func album(_ album: Album, store: StoreAlbum? = nil) -> PinTarget {
        .album(AlbumPinTarget(releaseMbid: MBID.of(store?.releaseMbid) ?? MBID.of(album.musicBrainzId),
                              navidromeId: album.id, label: album.name ?? "", sub: album.artist ?? "",
                              cover: album.coverArt, storeIds: store?.present.map(\.id) ?? []))
    }

    /// An album you don't have (Get's page), by the pressing it shows - no Navidrome id, no cover: the pin keys on the
    /// release until the album is in the library. Nil until a pressing is chosen.
    public static func release(_ release: String?, title: String, artist: String) -> PinTarget? {
        guard let release = MBID.of(release) else { return nil }
        return .album(AlbumPinTarget(releaseMbid: release, navidromeId: nil, label: title, sub: artist, cover: nil))
    }

    /// An artist (their page): their MusicBrainz id, when known, Navidrome's id for them, their name and picture.
    public static func artist(mbid: String?, navidromeId: String?, name: String, cover: String?) -> PinTarget {
        .artist(ArtistPinTarget(mbid: mbid, navidromeId: navidromeId, name: name, cover: cover))
    }

    /// What a notice calls it: the album's title or the artist's name - or "the album", "the artist".
    public var name: String {
        switch self {
        case .album(let album):
            let name = JSText.trim(album.label)
            return name.isEmpty ? PinWords.theAlbum : name
        case .artist(let artist):
            let name = JSText.trim(artist.name)
            return name.isEmpty ? PinWords.theArtist : name
        }
    }

    /// Whether the server can pin it: an album known by its release or Navidrome's id; an artist by their MusicBrainz
    /// id, or by Navidrome's id and their name (the toggle's 422s otherwise).
    public var pinnable: Bool {
        switch self {
        case .album(let album): return album.releaseMbid != nil || album.navidromeId != nil
        case .artist(let artist):
            return artist.mbid != nil || (artist.navidromeId != nil && !JSText.trim(artist.name).isEmpty)
        }
    }
}

/// What a toggle sends (`PinToggle` in src/routes/pins.py): what the thing is, whether it should end up pinned, and -
/// to pin - its card. A field with nothing in it is left out.
public struct PinToggleBody: Encodable, Sendable, Equatable {
    public let kind: PinKind
    public let pinned: Bool
    public let releaseMbid: String?
    public let navidromeId: String?
    public let mbid: String?
    public let name: String?
    public let label: String?
    public let sub: String?
    public let cover: String?

    enum CodingKeys: String, CodingKey {
        case kind, pinned
        case releaseMbid = "release_mbid"
        case navidromeId = "navidrome_id"
        case mbid, name, label, sub, cover
    }
}

/// One pin in a PUT's list (`PinRef`): its kind and ref, as GET gave it.
public struct PinRefBody: Codable, Sendable, Equatable {
    public let kind: PinKind
    public let ref: String

    public init(kind: PinKind, ref: String) {
        self.kind = kind
        self.ref = ref
    }
}

/// A PUT (`PinOrder`): the whole list in its order - and `known`, every pin of the server's word it was made from.
public struct PinOrderBody: Encodable, Sendable, Equatable {
    public let pins: [PinRefBody]
    public let known: [PinRefBody]?

    enum CodingKeys: String, CodingKey {
        case pins, known
    }
}

/// What changes the pins, laid over the server's word until it answers.
public enum PinOp: Sendable, Hashable {
    /// Pinned - shown first at once, as the server puts it, under a ref of its own until it answers.
    case pin(PinTarget, ref: String)
    /// Unpinned, by what it is.
    case unpin(PinTarget)
    /// Edit's Done: the pins of one kind in the order `draft` gives (by key) - those of `from` it left out unpinned, the
    /// other kind's and any made since left where they are.
    case arrange(PinKind, draft: [String], from: [String])
}

/// The rules: which pin is the thing on screen, what a row says, what a toggle and a PUT send.
public enum PinRules {
    /// The longest name, sub-line or name a toggle may send - src/pins.py's LABEL_MAX.
    public static let labelMax = 256
    /// How many pins the server keeps - src/pins.py's PINS_MAX.
    public static let pinsMax = 50

    /// Trimmed as JavaScript trims, cut to `labelMax` UTF-16 units (never through a character), nil for nothing.
    public static func cut(_ text: String?) -> String? {
        let trimmed = JSText.trim(text ?? "")
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.utf16.count > labelMax else { return trimmed }
        var kept = String.UnicodeScalarView()
        var units = 0
        for scalar in trimmed.unicodeScalars {
            units += scalar.utf16.count
            if units > labelMax { break }
            kept.append(scalar)
        }
        let out = String(kept)
        return out.isEmpty ? nil : out
    }

    /// Whether a pin is of this album or artist - as the server's toggle matches them (`same` in src/routes/pins.py),
    /// so what the page shows pinned is what an unpin removes. An album by one of the store's rows the page has; else
    /// by its release where both sides have one; else by Navidrome's id. An artist by MusicBrainz id where both have
    /// one; with none on the page's side, by the pin's `name:` ref - the name folded as the server folds it - and
    /// otherwise by Navidrome's id.
    public static func isPin(_ pin: Pin, of target: PinTarget) -> Bool {
        guard pin.kind == target.kind else { return false }
        switch target {
        case .album(let album):
            if album.storeIds.contains(where: { (id: Int) -> Bool in pin.ref == "store:\(id)" }) { return true }
            if let release = pin.releaseMbid, let wanted = album.releaseMbid { return release == wanted }
            return album.navidromeId != nil && pin.navidromeId == album.navidromeId
        case .artist(let artist):
            if let mbid = pin.mbid, let wanted = artist.mbid { return mbid == wanted }
            if artist.mbid == nil {
                let folded = foldArtistName(cut(artist.name))
                if !folded.isEmpty && pin.ref == "name:\(folded)" { return true }
            }
            return artist.navidromeId != nil && pin.navidromeId == artist.navidromeId
        }
    }

    /// The pin of this album or artist, if it is pinned.
    public static func pin(of target: PinTarget?, in pins: [Pin]?) -> Pin? {
        guard let target, let pins else { return nil }
        return pins.first { (pin: Pin) -> Bool in isPin(pin, of: target) }
    }

    /// Whether a pinned row opens anything: an album present with Navidrome's id, an artist known either way.
    public static func opens(_ pin: Pin) -> Bool {
        if pin.kind == .artist { return pin.navidromeId != nil || pin.mbid != nil }
        return pin.state == .present && pin.navidromeId != nil
    }

    /// The line under a pinned row's name: "Artist", the album's artist - or why the album won't open. `personal`: a
    /// library of your own, so a deleted album is gone from the collection; with logins off, from your library.
    public static func line(_ pin: Pin, personal: Bool) -> String {
        if pin.kind == .artist { return PinWords.artist }
        switch pin.state {
        case .gone: return personal ? PinWords.gone : PinWords.goneYours
        case .missing: return PinWords.missing
        case .present: return pin.navidromeId == nil ? PinWords.unfound : pin.sub
        }
    }

    /// What a toggle sends - the web's toggleBody: Navidrome's id always (when there is one); an album's release, and to
    /// pin, its title, artist and cover; an artist's MusicBrainz id and name, and to pin, their picture.
    public static func toggleBody(_ target: PinTarget, pinned: Bool) -> PinToggleBody {
        switch target {
        case .album(let album):
            return PinToggleBody(kind: .album, pinned: pinned, releaseMbid: album.releaseMbid,
                                 navidromeId: cut(album.navidromeId), mbid: nil, name: nil,
                                 label: pinned ? cut(album.label) : nil, sub: pinned ? cut(album.sub) : nil,
                                 cover: pinned ? cut(album.cover) : nil)
        case .artist(let artist):
            return PinToggleBody(kind: .artist, pinned: pinned, releaseMbid: nil, navidromeId: cut(artist.navidromeId),
                                 mbid: artist.mbid, name: cut(artist.name), label: nil, sub: nil,
                                 cover: pinned ? cut(artist.cover) : nil)
        }
    }

    /// A PUT's body: the whole ordered list by kind and ref - never a pin the server hasn't made yet - and `made`, the
    /// server's word it was made from, as `known`.
    public static func orderBody(_ pins: [Pin], made: [Pin]?) -> PinOrderBody {
        func refs(_ list: [Pin]) -> [PinRefBody] {
            list.filter { (pin: Pin) -> Bool in !pin.pending }.map { (pin: Pin) -> PinRefBody in
                PinRefBody(kind: pin.kind, ref: pin.ref)
            }
        }
        return PinOrderBody(pins: refs(pins), known: made.map(refs))
    }

    /// A pin made here, drawn until the server answers for it.
    public static func pending(_ target: PinTarget, ref: String) -> Pin {
        switch target {
        case .album(let album):
            return Pin(kind: .album, ref: ref, label: album.label, sub: album.sub, state: .present,
                       navidromeId: album.navidromeId, cover: album.cover, releaseMbid: album.releaseMbid, pending: true)
        case .artist(let artist):
            return Pin(kind: .artist, ref: ref, label: artist.name, sub: "", state: .present,
                       navidromeId: artist.navidromeId, cover: artist.cover, mbid: artist.mbid, pending: true)
        }
    }

    /// The pins with one change laid over them. A new pin goes FIRST, as the server puts it.
    public static func apply(_ op: PinOp, to pins: [Pin]) -> [Pin] {
        switch op {
        case .pin(let target, let ref):
            return pin(of: target, in: pins) != nil ? pins : [pending(target, ref: ref)] + pins
        case .unpin(let target):
            return pins.filter { (pin: Pin) -> Bool in !isPin(pin, of: target) }
        case .arrange(let kind, let draft, let from):
            return arranged(pins, kind: kind, draft: draft, from: from)
        }
    }

    /// Edit's list, laid into the whole one: each place a pin of `kind` that Edit began with (`from`, by key) held is
    /// filled in turn with `draft`'s pins (those still here), a place left over dropped - so one kind's Edit never moves
    /// the other kind's pins, and a pin made since Edit began (on another device, or here) keeps its place.
    public static func arranged(_ pins: [Pin], kind: PinKind, draft: [String], from: [String]) -> [Pin] {
        let began = Set(from)
        let byKey = Dictionary(pins.map { (pin: Pin) -> (String, Pin) in (pin.key, pin) },
                               uniquingKeysWith: { (first: Pin, _: Pin) -> Pin in first })
        var next = draft.filter { (key: String) -> Bool in began.contains(key) }
            .compactMap { (key: String) -> Pin? in byKey[key] }[...]
        var out: [Pin] = []
        for pin in pins {
            if pin.kind == kind && began.contains(pin.key) {
                if let filled = next.popFirst() { out.append(filled) }
            } else {
                out.append(pin)
            }
        }
        return out
    }

    /// `list` with the item at `from` moved to `to` (each clamped into the list) - the web's moveTo.
    public static func moved<T>(_ list: [T], from: Int, to: Int) -> [T] {
        var out = list
        guard from >= 0, from < out.count else { return out }
        let item = out.remove(at: from)
        out.insert(item, at: max(0, min(to, out.count)))
        return out
    }

    /// Where a row dragged `dy` points from place `start` lands, rows `pitch` apart, in a list of `count` - the web's
    /// dropIndex.
    public static func dropIndex(start: Int, dy: Double, pitch: Double, count: Int) -> Int {
        guard pitch > 0, count >= 1 else { return start }
        return max(0, min(count - 1, start + Int((dy / pitch).rounded(.toNearestOrAwayFromZero))))
    }

    /// How far the row at `index` is drawn from its place while the row from `start` is dragged `dy` and would land at
    /// `landing` - the web's dragOffset: the dragged row follows the finger, the rows it has passed make way.
    public static func dragOffset(index: Int, start: Int, landing: Int, dy: Double, pitch: Double) -> Double {
        if index == start { return dy }
        if start < landing && index > start && index <= landing { return -pitch }
        if landing < start && index >= landing && index < start { return pitch }
        return 0
    }

    // MARK: an artist's name, folded

    /// How src/artists.py's `_fold` spells the typography nobody means as a difference.
    static let typography: [UInt32: Unicode.Scalar] = [
        0x2010: "-", 0x2011: "-", 0x2012: "-", 0x2013: "-", 0x2014: "-", 0x2015: "-", 0x2212: "-",
        0x2018: "'", 0x2019: "'", 0x02BC: "'", 0x00B4: "'", 0x0060: "'", 0x201C: "\"", 0x201D: "\"", 0x00A0: " ",
    ]

    /// An artist's name as a `name:` pin keys on it - the web's foldArtistName, src/artists.py's `_fold`: NFKD, every
    /// mark out, the typography as one, JavaScript's lowercase, ß as ss and a final sigma as any other, runs of space
    /// as one. tests/fixtures/name_folds.json is what all three answer (Fixtures/pins/answers.json carries its cases).
    public static func foldArtistName(_ name: String?) -> String {
        var scalars = Array((name ?? "").decomposedStringWithCompatibilityMapping.unicodeScalars.filter {
            (scalar: Unicode.Scalar) -> Bool in !Fold.isMark(scalar)
        })
        scalars = scalars.map { (scalar: Unicode.Scalar) -> Unicode.Scalar in typography[scalar.value] ?? scalar }
        scalars = JSText.lowercased(scalars)
        var out: [Unicode.Scalar] = []
        for scalar in scalars {
            switch scalar.value {
            case 0x00DF: out.append(contentsOf: ["s", "s"])
            case 0x03C2: out.append(Unicode.Scalar(UInt32(0x03C3))!)
            default: out.append(scalar)
            }
        }
        var words: [String] = []
        var word = String.UnicodeScalarView()
        for scalar in out {
            if JSText.isTrimmed(scalar) {
                if !word.isEmpty { words.append(String(word)) }
                word = String.UnicodeScalarView()
            } else {
                word.append(scalar)
            }
        }
        if !word.isEmpty { words.append(String(word)) }
        return words.joined(separator: " ")
    }
}

/// The pins model's book (the app's PinsModel keeps one): the server's last word, the changes on their way laid over
/// it in the order made, and which answer is the newest. Every ask - a read or a change - takes a number as it goes
/// (`send`); an answer is taken only when its ask is newer than the one taken last (`take`), so an older answer that
/// lands late - an ask overtaken, or one from before the person changed - is never drawn over a newer one.
public struct PinBook: Sendable, Equatable {
    public private(set) var confirmed: PinsAnswer?
    /// The person's last answer kept on disk (KeptPins), drawn until deadwax answers - only drawn: never in the server's
    /// word's place for `known`, `answered` or `canSave`, so every control waits for deadwax.
    public private(set) var kept: PinsAnswer?
    /// The changes still on their way, oldest first, each with its number.
    public private(set) var pending: [Pending] = []
    /// The last ask's number, and the newest answer's taken.
    public private(set) var sent = 0
    public private(set) var taken = 0
    /// The first read failed, with nothing in hand: the controls are usable all the same.
    public private(set) var readFailed = false
    private var made = 0

    public struct Pending: Sendable, Equatable {
        public let id: Int
        public let op: PinOp
    }

    public init() {}

    /// An ask going out: its number.
    public mutating func send() -> Int {
        sent += 1
        return sent
    }

    /// The answer to ask `asked`: taken - the server's word from now - only when it is newer than the one taken last.
    @discardableResult
    public mutating func take(_ answer: PinsAnswer, asked: Int) -> Bool {
        guard asked > taken else { return false }
        taken = asked
        confirmed = answer
        readFailed = false
        return true
    }

    /// The person's kept answer (or none), drawn at once - only while deadwax hasn't answered: its word, once in hand,
    /// is newer than anything kept.
    public mutating func restore(_ answer: PinsAnswer?) {
        guard confirmed == nil else { return }
        kept = answer
    }

    /// A read that failed: with nothing in hand, said once (the controls work; a change answers for itself).
    public mutating func failed() {
        if confirmed == nil { readFailed = true }
    }

    /// A change laid over the server's word, shown at once: its number, to settle it by.
    public mutating func lay(_ op: PinOp) -> Int {
        made += 1
        pending.append(Pending(id: made, op: op))
        return made
    }

    /// A pin's own ref until the server names it.
    public mutating func pendingRef() -> String {
        "pending:\(made + 1)"
    }

    /// A change answered, kept or not: no longer laid over the word.
    public mutating func settle(_ id: Int) {
        pending.removeAll { (one: Pending) -> Bool in one.id == id }
    }

    /// What shows: the server's last word - else the kept one - with each change on its way laid over it; nil until
    /// there is any of them.
    public var shown: [Pin]? {
        guard word != nil || !pending.isEmpty else { return nil }
        return pending.reduce(word ?? []) { (now: [Pin], one: Pending) -> [Pin] in
            PinRules.apply(one.op, to: now)
        }
    }

    /// The last word in hand: the server's, else the one kept from before - what a PUT is made from and names as
    /// `known`, so a pin deadwax has that this word hadn't keeps its place, and one it no longer has is passed over.
    public var word: [Pin]? { (confirmed ?? kept)?.pins }

    /// Whether the controls know what is pinned: the server answered (or the first read failed, with nothing in hand).
    /// What a toggle waits for - it names one album or artist, so it is right whatever the list.
    public var known: Bool { confirmed != nil || readFailed }

    /// Whether deadwax has answered with the pins as they are now - what a whole-list PUT (Edit's Done, the Mac
    /// sidebar's Unpin) waits for. A PUT made from a kept list, or after a read that failed, names a list older than
    /// deadwax's as `known`, and the server takes it as meant: a reorder made elsewhere since (the web dragging C to
    /// the top) would be undone by a PUT made from the old order.
    public var answered: Bool { confirmed != nil }

    /// (Q17) An order of `kind` is on its way: Edit waits for its answer, which may bring that order back.
    public func arranging(_ kind: PinKind) -> Bool {
        pending.contains { (one: Pending) -> Bool in if case .arrange(kind, _, _) = one.op { true } else { false } }
    }

    /// Whether deadwax's database keeps pins (true until it says otherwise).
    public var canSave: Bool { confirmed?.canSave != false }
}

/// Edit's list on one of the Library's pages while Edit is open (the app's PinsModel keeps one per kind, so Find typed
/// into - which puts the Pinned part away - or a page left and come back to keeps it until Done): the keys it began
/// from, and the draft Done saves, in its order.
/// (Q17) A Done deadwax didn't keep leaves it `unkept`, open with its order: `held`, nothing sent, where deadwax couldn't
/// be reached, or back after a refusal (`refused`). Done again sends it, Cancel lets it go.
public struct PinEdit: Sendable, Equatable {
    public private(set) var from: [String]
    public private(set) var draft: [String]
    /// A Done of it wasn't kept: "Not saved" stands under it, and Cancel beside Done.
    public private(set) var unkept = false
    /// The draft its refused Done sent, with every pin that has joined since; nil with none sent.
    private var sent: [String]?

    public init(_ keys: [String]) {
        from = keys
        draft = keys
    }

    /// Whether Done has anything to send - (Q17) always after one that was sent and not known kept: it may have been.
    public var changed: Bool { draft != from || sent != nil }

    /// The row at `from` among the rows drawn (`rows`: the draft's keys still pinned, in its order) put where the row at
    /// `to` is - by key, so a key the rows no longer draw (unpinned elsewhere since) never shifts a move.
    public mutating func move(from: Int, to: Int, rows: [String]) {
        guard from >= 0, from < rows.count, to >= 0, to < rows.count, from != to,
              let at = draft.firstIndex(of: rows[from]), let place = draft.firstIndex(of: rows[to]) else { return }
        draft = PinRules.moved(draft, from: at, to: place)
    }

    /// deadwax's word of this kind (`keys`, in its order), taken while Edit is open: every pin Edit didn't begin with -
    /// made a moment ago here, or on another device - joins it at the top, in the word's order, where deadwax puts a new
    /// pin and the Pinned part drew it. It joins `from` as well as the draft, so Done can move it or unpin it, and
    /// leaves it where it is when nothing else changed. True when something joined.
    @discardableResult
    public mutating func taking(_ keys: [String]) -> Bool {
        let began = Set(from)
        var joining: [String] = []
        for key in keys where !began.contains(key) && !joining.contains(key) { joining.append(key) }
        guard !joining.isEmpty else { return false }
        from = joining + from
        draft = joining + draft
        sent = sent.map { (one: [String]) -> [String] in joining + one }
        return true
    }

    public mutating func held() { unkept = true }

    /// Back after a Done that was sent and not kept, over deadwax's word now (`keys`): a pin made meanwhile joins it.
    public mutating func refused(over keys: [String]) {
        unkept = true
        sent = draft
        taking(keys)
    }

    /// Whether deadwax's word of this kind (`keys`) shows that Done was kept after all, its answer lost: the very pins it
    /// sent, in its order, and nothing changed in Edit since. Never of an Edit whose Done wasn't sent.
    public func landed(in keys: [String]) -> Bool { sent == draft && keys == draft }

    /// One pin taken out of the draft: Done unpins it.
    public mutating func remove(_ key: String) {
        draft.removeAll { (one: String) -> Bool in one == key }
    }
}

/// The Library's Pinned part (Albums and Artists, the phone's): the pins of the page's kind in the person's order -
/// never the sort's - each with the row of the page's list it is, or one made from the pin. Nothing once words are typed
/// into Find (`finding`: Find.finding - Find opened with nothing typed leaves it; pins.md said "while Find is open", a
/// departure App Design is to rule on, notes/ios.md), and nothing with nothing pinned of that kind: the page is exactly
/// what it was.
public enum PinShelf {
    /// A pinned album: its pin, and the album to draw - the list's own (by Navidrome's id, else by its release), else
    /// one made from the pin's kept name, artist and cover.
    public struct PinnedAlbum: Sendable, Hashable, Identifiable {
        public let pin: Pin
        public let album: IndexAlbum
        /// The list has it.
        public let listed: Bool
        public var id: String { pin.key }
        public var opens: Bool { listed || PinRules.opens(pin) }

        /// The album as its tile or row draws it: the list's own; else the pin's kept name and cover, over the album's
        /// artist - or, for one that won't open, why (PinRules.line: "Removed from the collection"), as the web's
        /// closed card says it in the artist's place.
        public func drawn(personal: Bool) -> IndexAlbum {
            if listed { return album }
            return IndexAlbum(id: album.id, name: album.name, artist: opens ? pin.sub : PinRules.line(pin, personal: personal),
                              coverArt: album.coverArt, musicBrainzId: album.musicBrainzId)
        }
    }

    /// A pinned artist: their pin, and the list's artist (by Navidrome's id, else by MusicBrainz id), else one made from
    /// the pin.
    public struct PinnedArtist: Sendable, Hashable, Identifiable {
        public let pin: Pin
        public let artist: Artist
        public let listed: Bool
        public var id: String { pin.key }
        public var opens: Bool { listed || PinRules.opens(pin) }
    }

    /// Whether the Albums page draws its Pinned part above its body: above the list, and above an empty one - Yours
    /// and All alike, a pin being a place of your own whichever side you look at - never above a spinner, a failure,
    /// or Find's "No albums match" (Find typed into puts the part away anyway).
    public static func drawnAbove(_ body: AlbumListBody) -> Bool {
        switch body {
        case .albums, .emptyLibrary, .noAlbums: return true
        case .loading, .failed, .noMatch: return false
        }
    }

    /// Whether the page draws its Pinned part at all.
    public static func shows(_ pins: [Pin]?, kind: PinKind, finding: Bool) -> Bool {
        guard !finding, let pins else { return false }
        return pins.contains { (pin: Pin) -> Bool in pin.kind == kind }
    }

    /// The pinned albums, in the pins' order.
    public static func albums(_ pins: [Pin]?, in list: [IndexAlbum], finding: Bool) -> [PinnedAlbum] {
        guard shows(pins, kind: .album, finding: finding), let pins else { return [] }
        let byId = Dictionary(list.map { (album: IndexAlbum) -> (String, IndexAlbum) in (album.id, album) },
                              uniquingKeysWith: { (first: IndexAlbum, _: IndexAlbum) -> IndexAlbum in first })
        var byRelease: [String: IndexAlbum] = [:]
        for album in list {
            if let release = MBID.of(album.musicBrainzId), byRelease[release] == nil { byRelease[release] = album }
        }
        return pins.filter { (pin: Pin) -> Bool in pin.kind == .album }.map { (pin: Pin) -> PinnedAlbum in
            var found = pin.navidromeId.flatMap { (id: String) -> IndexAlbum? in byId[id] }
            //? by its release only while it is present: a gone pin's release may be another copy's
            if found == nil, pin.state == .present, let release = pin.releaseMbid { found = byRelease[release] }
            if let found { return PinnedAlbum(pin: pin, album: found, listed: true) }
            return PinnedAlbum(pin: pin, album: IndexAlbum(id: pin.navidromeId ?? pin.key, name: pin.label,
                                                           artist: pin.sub, coverArt: pin.cover,
                                                           musicBrainzId: pin.releaseMbid),
                               listed: false)
        }
    }

    /// The pinned artists, in the pins' order.
    public static func artists(_ pins: [Pin]?, in list: [Artist], finding: Bool) -> [PinnedArtist] {
        guard shows(pins, kind: .artist, finding: finding), let pins else { return [] }
        let byId = Dictionary(list.map { (artist: Artist) -> (String, Artist) in (artist.id, artist) },
                              uniquingKeysWith: { (first: Artist, _: Artist) -> Artist in first })
        var byMbid: [String: Artist] = [:]
        for artist in list {
            if let mbid = MBID.of(artist.musicBrainzId), byMbid[mbid] == nil { byMbid[mbid] = artist }
        }
        return pins.filter { (pin: Pin) -> Bool in pin.kind == .artist }.map { (pin: Pin) -> PinnedArtist in
            let found = pin.navidromeId.flatMap { (id: String) -> Artist? in byId[id] }
                ?? pin.mbid.flatMap { (mbid: String) -> Artist? in byMbid[mbid] }
            if let found { return PinnedArtist(pin: pin, artist: found, listed: true) }
            return PinnedArtist(pin: pin, artist: Artist(id: pin.navidromeId ?? pin.key, name: pin.label,
                                                         coverArt: pin.cover, musicBrainzId: pin.mbid),
                                listed: false)
        }
    }
}

/// The words, as the web says them where it says them (lib/pins.ts PIN_WORDS, app/PinToggle.tsx, app/usePins.ts) -
/// with the apps' own: there is no Home here, so a pin is "Pinned", never "to Home".
public enum PinWords {
    public static let pinned = "Pinned"
    public static let allAlbums = "All albums"
    public static let allArtists = "All artists"
    public static let pin = "Pin"
    public static let unpin = "Unpin"
    public static let edit = "Edit"
    public static let done = "Done"
    /// The bar's glyph, and the menus' items.
    public static let symbol = "pin"
    public static let pinnedSymbol = "pin.fill"
    public static let unpinSymbol = "pin.slash"

    /// A pinned row's line (PIN_WORDS).
    public static let artist = "Artist"
    public static let gone = "Removed from the collection"
    public static let goneYours = "Removed from your library"
    public static let missing = "Can't be found right now"
    public static let unfound = "Not ready to play yet"

    /// PINS_UNSAVED: deadwax's database can't keep pins.
    public static let unsaved = "deadwax can't keep pins just now: its database isn't writable"

    static let theAlbum = "the album"
    static let theArtist = "the artist"

    /// pinsUnsaved: as whoever runs deadwax reads it - and to anyone else, who to tell.
    public static func unsaved(runs: Bool) -> String {
        runs ? unsaved : "\(unsaved). \(ErrorWords.tell)"
    }

    /// A toggle deadwax wouldn't keep: "Couldn't pin Dummy." - the lead ErrorWords.notice says why after.
    public static func couldnt(pin: Bool, _ name: String) -> String {
        "Couldn't \(pin ? "pin" : "unpin") \(name)."
    }

    /// What a menu's Pin or Unpin did, the menu having closed: "Pinned Dummy", "Unpinned Dummy".
    public static func did(pin: Bool, _ name: String) -> String {
        "\(pin ? "Pinned" : "Unpinned") \(name)"
    }

    public static let cancel = "Cancel"
    /// Edit's Done that deadwax wouldn't keep - the lead ErrorWords.notice says why after.
    public static let notSaved = "Not saved."
    /// Edit's Done while deadwax can't be reached: Edit stays open, its changes kept, and says so under the part - the
    /// web's "Not saved." with ErrorWords' own for a request that can't reach deadwax (nothing is sent).
    public static let notSavedOffline = "\(notSaved) \(ErrorWords.said(text: ErrorWords.offline, advice: ErrorWords.offlineAdvice))"

    /// A pin that opens nothing, tapped: its name and why, in a listener's words - "Dummy: Removed from the collection."
    public static func wontOpen(_ pin: Pin, personal: Bool) -> String {
        let name = JSText.trim(pin.label).isEmpty ? theAlbum : JSText.trim(pin.label)
        return "\(name): \(PinRules.line(pin, personal: personal))."
    }

    /// Edit's controls, read out.
    public static func moveUp(_ name: String) -> String { "Move \(name) up" }
    public static func moveDown(_ name: String) -> String { "Move \(name) down" }
    public static func unpinRow(_ name: String) -> String { "Unpin \(name)" }
    public static let reorder = "Reorder"
    /// What Edit's change did, read out (the web's Pinned `said`): "Dummy: 2 of 3", "Dummy unpinned".
    public static func place(_ name: String, at place: Int, of count: Int) -> String { "\(name): \(place) of \(count)" }
    public static func unpinned(_ name: String) -> String { "\(name) unpinned" }
    /// What VoiceOver reads of the control's state.
    public static func state(_ isPinned: Bool) -> String { isPinned ? pinned : notPinned }
    static let notPinned = "Not pinned"
}

/// The routes' calls.
extension DeadwaxClient {
    /// Every pin as it is now (`GET /deadwax/me/pins`).
    public func pins() async throws -> PinsAnswer {
        try await call(Routes.pins)
    }

    /// Pin or unpin one album or artist - answered with every pin.
    public func togglePin(_ body: PinToggleBody) async throws -> PinsAnswer {
        try await call(Routes.togglePin, sending: body)
    }

    /// The whole ordered list (Edit's Done) - answered with every pin.
    public func savePins(_ body: PinOrderBody) async throws -> PinsAnswer {
        try await call(Routes.savePins, sending: body)
    }
}
