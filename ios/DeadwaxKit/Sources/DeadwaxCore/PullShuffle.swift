/// Pull to shuffle (Phase 4, slice 3b - notes/ios-specs/phase4-library.md 2.8 and 3.5): James's "if you drag down far
/// enough there can be a cool little shuffle graphic that changes as you pull down, and then once you go far enough, it
/// changes, and starts shuffling when you release". A state machine, as TurntablePress, Scrub and LyricsHold are: the
/// app feeds it how far the page shown is pulled past its top and whether a finger is on it, draws what it says, plays
/// the haptic tick on `.armed` and starts the shuffle on `.shuffle` - in that same call, nothing awaited first.
///
/// idle -> pulling(progress) -> armed at `line` -> back under `line - slack`: pulling -> lifted while armed: released,
/// then idle once the page is back at rest. A pull no finger began (a fling's bounce at the top) stays idle, and it arms
/// only when a release would shuffle (`ready`).
public struct PullShuffle: Sendable, Equatable {
    public enum Phase: Sendable, Equatable {
        case idle
        /// pulled, under the line: how far towards it, 0 to under 1 (1 exactly when pulled past it unready)
        case pulling(Double)
        /// past the line: a release shuffles
        case armed
        /// let go while armed: the shuffle has started; until the page is back at rest
        case released
    }

    /// What a move or a lift asks of the app.
    public enum Event: Sendable, Equatable {
        /// the line crossed: the haptic tick
        case armed
        /// let go armed: start the shuffle, now
        case shuffle
    }

    /// The pull, in points past the page's top, at which it arms.
    public static let line = 110.0
    /// How far back under the line a pull goes before it disarms - so a finger resting on the line ticks once.
    public static let slack = 10.0

    public private(set) var phase: Phase = .idle

    public init() {}

    /// How far the graphic is drawn towards the line: 0 at idle, 1 armed and released.
    public var progress: Double {
        switch phase {
        case .idle: return 0
        case .pulling(let progress): return progress
        case .armed, .released: return 1
        }
    }

    /// The graphic is drawn (anything but idle).
    public var shown: Bool { phase != .idle }

    /// The page moved: `pull` points past its top (0 or less at rest), `touching` a finger on it, `ready` a release
    /// would shuffle. `.armed` once each time the line is crossed by the finger.
    public mutating func moved(_ pull: Double, touching: Bool, ready: Bool) -> Event? {
        let past = pull.isFinite ? pull : 0
        switch phase {
        case .released:
            if past <= 0 { phase = .idle }
            return nil
        case .armed:
            if past <= 0 {
                phase = .idle
            } else if touching && past < Self.line - Self.slack {
                phase = .pulling(Self.towards(past))
            } else if !ready {
                phase = .pulling(1)
            }
            return nil
        case .idle, .pulling:
            if past <= 0 {
                phase = .idle
                return nil
            }
            // a fling's bounce: no finger began it
            if phase == .idle && !touching { return nil }
            if touching && ready && past >= Self.line {
                phase = .armed
                return .armed
            }
            phase = .pulling(past >= Self.line ? 1 : Self.towards(past))
            return nil
        }
    }

    /// The finger lifted. `.shuffle` when it was armed and a release would shuffle; otherwise the graphic follows the
    /// page back to rest.
    public mutating func lifted(ready: Bool) -> Event? {
        guard phase == .armed else { return nil }
        guard ready else {
            phase = .pulling(1)
            return nil
        }
        phase = .released
        return .shuffle
    }

    /// The page is no longer the one shown (or the shuffle went away): nothing drawn.
    public mutating func reset() {
        phase = .idle
    }

    /// The system took the touch (slice 3b's review) - a call, Siri, the app leaving the front: the finger's going is
    /// no release, so nothing shuffles; the graphic goes, and the next move from rest starts afresh. A release already
    /// made stays released.
    public mutating func interrupted() {
        if phase != .released { phase = .idle }
    }

    /// `pull` towards the line - only ever asked of a pull past the top and under the line, so above 0 and under 1.
    static func towards(_ pull: Double) -> Double {
        pull / line
    }
}

/// What a pull shuffles (notes/ios.md "Pull to shuffle on an album's and a playlist's page"): the Library's - a page of
/// its switch: the whole library, or while deadwax can't be reached every song on this phone - or one album's or
/// playlist's - its own page: its songs, or only those of it on this phone.
///
/// (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)") The iPhone's Library pages no longer shuffle:
/// their pull plays a random album, shown in a band (RandomAlbumAhead, RandomPullWords). (After review, App Design's
/// ruling) The Mac's borrowed phone pages keep `.library`'s pull, words and all, exactly as before. `.page` is as it was.
public enum PullShuffleOf: Sendable, Equatable {
    case library
    case page
}

extension ShuffleCan {
    /// An album's or a playlist's page, for its pull: what the page's own Shuffle can do. `songs`: the page's songs in
    /// hand - 0 while it has none (still loading, failed, gone, an empty playlist), when it plays nothing and the pull
    /// shows nothing. `phoneOnly`: its Shuffle takes only the songs of it on this phone (deadwax out of reach, or an
    /// album gone from the collection), `onPhone` how many those are - `.downloads` while there are some (those
    /// shuffled), `.nothingHere` with none. Never getting ready or failed: the songs are in hand, or there is nothing.
    public static func page(songs: Int, phoneOnly: Bool, onPhone: Int) -> ShuffleCan {
        guard songs > 0 else { return .none }
        guard phoneOnly else { return .ready }
        return onPhone > 0 ? .downloads : .nothingHere
    }
}

/// What the pull's graphic says under its mark (3.5) - the phone's own words, but the Shuffle's (ShuffleWords).
public enum PullShuffleWords {
    public static let pull = "Pull to shuffle"
    public static let release = "Release to shuffle"
    public static let shuffling = "Shuffling"
    public static let pullDownloads = "Pull to shuffle your downloads"
    public static let releaseDownloads = "Release to shuffle your downloads"
    /// An album's or a playlist's page playing only its songs on this phone - "the songs on this phone" as the album
    /// page's own line for an album gone from the collection says it (DownloadWords.albumGoneHere).
    public static func pullHere(_ device: Device) -> String { "Pull to shuffle the songs on this \(device.noun)" }
    public static func releaseHere(_ device: Device) -> String { "Release to shuffle the songs on this \(device.noun)" }
    public static func nothingHere(_ device: Device) -> String { "Nothing on this \(device.noun) to shuffle" }

    /// The line for `phase`, as the Shuffle `can`, on a pull that shuffles `of` - "" when there is nothing to shuffle
    /// at all (nothing is drawn).
    public static func line(_ phase: PullShuffle.Phase, can: ShuffleCan, of: PullShuffleOf = .library,
                            device: Device) -> String {
        if phase == .released { return shuffling }
        switch can {
        case .none: return ""
        case .gettingReady: return ShuffleWords.gettingReady
        case .failed(let why): return why
        case .nothingHere: return nothingHere(device)
        case .ready: return phase == .armed ? release : pull
        case .downloads:
            switch of {
            case .library: return phase == .armed ? releaseDownloads : pullDownloads
            case .page: return phase == .armed ? releaseHere(device) : pullHere(device)
            }
        }
    }
}

/// The Library's pull plays a random album (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)";
/// App Design's rule, iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album"; James: "pulling
/// down in library should pick a random album to play, not shuffle everything"): the album its band shows - the one a
/// release plays, its songs in hand - in the band's words.
public struct RandomPullAlbum: Sendable, Equatable {
    public let id: String
    public let name: String
    public let coverArt: String?
    /// "artist · year · N songs", those there are (RandomPullWords.facts)
    public let facts: String

    public init(id: String, name: String, coverArt: String?, facts: String) {
        self.id = id
        self.name = name
        self.coverArt = coverArt
        self.facts = facts
    }
}

/// What the Library's band shows above a page's first row as it comes down (iLibraryPull): the album a release plays -
/// the only state that arms - or, as words with no cover, why nothing can be played yet.
public enum RandomPullBand: Sendable, Equatable {
    /// the album picked, its songs in hand: a release plays it
    case album(RandomPullAlbum)
    /// a pick whose songs aren't in hand yet (or the side's albums aren't): "Finding an album…"
    case finding
    /// no albums on the side shown: "No albums here to play"
    case noAlbums
    /// deadwax out of reach with nothing downloaded to play: "Nothing on this iPhone to play"
    case nothingHere

    /// A release would play: only with the album's songs in hand.
    public var armable: Bool {
        if case .album = self { return true }
        return false
    }
}

/// The band's words (iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album") - App Design's,
/// which James hasn't seen: prompts and statements, in sentence case and never titled, as the pull's words have been.
public enum RandomPullWords {
    public static let pull = "Pull to play a random album"
    public static let release = "Release to play"
    public static let finding = "Finding an album…"
    public static let noAlbums = "No albums here to play"
    /// (After review - App Design's ruling, iphone-redesign.md "The random-album pull, ruled 2 Dec from its build")
    /// VoiceOver's action on a page with the pull: a menu item's words, which the app titles ("Play a Random Album").
    public static let playRandomAlbum = "Play a random album"
    /// Offline with nothing downloaded - the rule's "this iPhone" (the device named, where `pullHere` says "phone"); the
    /// Mac's pull shuffles, and would say "this Mac".
    public static func nothingHere(_ device: Device) -> String {
        "Nothing on this \(device == .mac ? "Mac" : "iPhone") to play"
    }

    /// The album's line under its name: "Pink Floyd · 1975 · 5 songs" - its artist and year where it has them, and the
    /// songs a release plays.
    public static func facts(artist: String?, year: Int?, songs: Int) -> String {
        let artist = artist.flatMap { $0.isEmpty ? nil : $0 }
        let year = year.flatMap { $0 > 0 ? String($0) : nil }
        return [artist, year, DownloadWords.songs(songs)].compactMap { $0 }.joined(separator: " · ")
    }

    /// The band's first line, for `phase` and `band`: over an album, the pull's prompt until it arms, then "Release to
    /// play" (held while the release plays and the page settles); otherwise why nothing can be played.
    public static func line(_ phase: PullShuffle.Phase, band: RandomPullBand, device: Device) -> String {
        switch band {
        case .album: return phase == .armed || phase == .released ? release : pull
        case .finding: return finding
        case .noAlbums: return noAlbums
        case .nothingHere: return nothingHere(device)
        }
    }

    /// The line is drawn in the accent: "Release to play" alone - over an album, armed or released.
    public static func accent(_ phase: PullShuffle.Phase, band: RandomPullBand) -> Bool {
        band.armable && (phase == .armed || phase == .released)
    }
}
