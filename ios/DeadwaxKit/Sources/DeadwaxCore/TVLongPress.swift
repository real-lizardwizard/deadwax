/// The remote's Select held down on a row or a tile of the Apple TV's (T6 - notes/ios.md "The Apple TV, a long press"): half a
/// second of it opens what can be done with the thing, and a press let go before that is the press it always was.
///
/// tvOS tells a button's own press as it begins and ends, and the button's action besides - by its pages as Select is let go, though
/// they don't say it of a press this long. So neither order is counted on: an action that comes while the choices are open does
/// nothing, and one that came first leaves nothing for the hold to open.
public struct TVHold: Sendable, Equatable {
    /// How long Select is held, in seconds.
    public static let time = 0.5

    /// Select is down on it.
    public private(set) var down = false
    /// Its choices are open.
    public private(set) var open = false
    /// The press under way has had its action.
    private var acted = false

    public init() {}

    /// The choices have the remote: never while Select is still down, or letting it go would press the first of them.
    public var takes: Bool { open && !down }

    /// Select went down on it, or was let go.
    public mutating func press(_ down: Bool) {
        self.down = down
        if down { acted = false }
    }

    /// It has been down for `time`: whether the choices open.
    public mutating func held() -> Bool {
        guard down, !acted, !open else { return false }
        open = true
        return true
    }

    /// The button's action has come: whether it does what the button does.
    public mutating func acts() -> Bool {
        guard !open else { return false }
        acted = true
        return true
    }

    /// Opened with no press of Select, by VoiceOver.
    public mutating func show() {
        open = true
        down = false
    }

    /// One was chosen, or Back.
    public mutating func close() {
        open = false
        down = false
    }
}

/// What a long press offers of a song, an album or a playlist, in the order drawn (tvSongMenu, tvAlbumMenu) and the phone's words.
/// One Add to Queue, as the phone has (AddToQueue).
public enum TVChoice: Sendable, Hashable, CaseIterable {
    case play, shuffle, playNext, addToQueue, startRadio, goToAlbum, goToArtist, remove

    public var words: String {
        switch self {
        case .play: return PlaylistWords.play
        case .shuffle: return ShuffleWords.shuffle.titled
        case .playNext: return QueueChoice.next.label
        case .addToQueue: return AddToQueue.words
        case .startRadio: return LastfmWords.startRadio.titled
        case .goToAlbum: return AboutFactWords.goToAlbum.titled
        case .goToArtist: return AboutFactWords.goToArtist.titled
        case .remove: return UpNextWords.removeItem
        }
    }

    /// A song's. Add to Queue and Start Radio by the phone's rules, with no song kept here: neither while deadwax can't be reached,
    /// nor Start Radio with Last.fm not on. No way to the album from its own page (`onAlbum`), nor to an artist from theirs
    /// (`onArtist`, whose page it is).
    public static func song(_ song: Song, lastfm: LastfmState, online: Bool, onAlbum: Bool, onArtist: String?) -> [TVChoice] {
        var all: [TVChoice] = []
        if adds(PlaylistPlay.pick(song: song), online: online) != nil { all.append(.addToQueue) }
        if radio(lastfm, online: online) { all.append(.startRadio) }
        if !onAlbum, let album = song.albumId, !album.isEmpty { all.append(.goToAlbum) }
        if leads(to: song.artistId, from: onArtist) { all.append(.goToArtist) }
        return all
    }

    /// An album's: the three that need its songs are there before those are (`adds` says when each can be pressed).
    public static func album(artist: String?, onArtist: String?) -> [TVChoice] {
        playlist + (leads(to: artist, from: onArtist) ? [.goToArtist] : [])
    }

    public static let playlist: [TVChoice] = [.play, .shuffle, .addToQueue]

    /// A song waiting in the Queue: no Play Next for the one that plays next already (`next`).
    public static func waiting(next: Bool) -> [TVChoice] { next ? [.remove] : [.playNext, .remove] }

    /// One of the Queue's History, heard already.
    public static func heard(online: Bool) -> [TVChoice] { online ? [.addToQueue] : [] }

    /// Where the remote goes as a row leaves the Queue from under it, by its choice: the row after it, or the one before with none
    /// after. Nil with neither.
    public static func beside(_ key: Int, of rows: [Int]) -> Int? {
        guard let at = rows.firstIndex(of: key) else { return nil }
        if at + 1 < rows.count { return rows[at + 1] }
        return at > 0 ? rows[at - 1] : nil
    }

    /// What Add to Queue adds of these songs, and so whether they play: nil with none in hand, and out of deadwax's reach, where an
    /// Apple TV has none (AddToQueue.pick).
    public static func adds(_ pick: QueuePick<Song>?, online: Bool) -> QueuePick<Song>? {
        pick.flatMap { AddToQueue.pick($0, online: online, gone: false) { _ in false } }
    }

    public static func radio(_ lastfm: LastfmState, online: Bool) -> Bool { online && lastfm == .on }

    private static func leads(to artist: String?, from page: String?) -> Bool {
        guard let artist, !artist.isEmpty else { return false }
        return artist != page
    }
}

/// Where the choices are drawn, in points of the screen: under a row, inside its right end, and beside a tile, level with its top.
/// Where there is no room - neither drawn - over the row, and on the tile's other side; and no nearer the screen's foot than `foot`.
public struct TVMenuPlace: Sendable, Equatable {
    public struct Box: Sendable, Equatable {
        public var x, y, width, height: Double

        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
        }
    }

    /// From a row's right end, and from its foot.
    static let inside = 20.0
    static let under = 8.0
    /// Between a tile and the choices.
    static let beside = 24.0

    public let x: Double
    public let y: Double

    /// `side` and `foot`: what is kept clear at the screen's sides and at its top and foot.
    public init(row: Box, width: Double, height: Double, screen: Box, foot: Double) {
        x = row.x + row.width - Self.inside - width
        let below = row.y + row.height + Self.under
        y = below + height <= screen.height - foot ? below : max(row.y - Self.under - height, foot)
    }

    public init(tile: Box, width: Double, height: Double, screen: Box, side: Double, foot: Double) {
        let after = tile.x + tile.width + Self.beside
        x = after + width <= screen.width - side ? after : max(tile.x - Self.beside - width, side)
        y = max(min(tile.y, screen.height - foot - height), foot)
    }
}
