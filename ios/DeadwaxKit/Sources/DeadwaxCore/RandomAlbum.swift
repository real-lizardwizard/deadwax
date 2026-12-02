import Foundation

// The Library's pull plays a random album (2 Dec - notes/ios.md "The Library's pull plays a random album (2 Dec)"). James,
// 27 Nov: "Also I think pulling down in library should pick a random album to play, not shuffle everything." App Design's
// rule (iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album", drawn on iLibraryPull): on every
// page of the Library's switch a pull plays an album picked at random from the side shown - your library on Yours, all
// music on All, the albums downloaded on this phone while deadwax can't be reached - shown in a band above the first row
// before the release, which plays it from its first song, in order. A new pick each time: never the album playing now,
// and not the one picked last, but for a library too small to keep both rules. The pick is made, and its songs asked for,
// before the pull can arm - as the Library shows and again after each use, as the Shuffle's first page is asked ahead
// (ShuffleAhead) - and the pull arms only with them in hand.

/// Which album is picked: a pure rule, the chance handed in.
public enum RandomAlbumPick {
    /// Where the pick comes from: while deadwax answers, the side shown's albums (`scope`: yours on Yours - the
    /// collection's with no library of your own - the collection's on All); while it can't be reached, the albums
    /// downloaded on this phone.
    public static func from(online: Bool, scope: AlbumScope) -> AlbumList {
        online ? .scope(scope) : .downloaded
    }

    /// The albums a pick is made from, `from`: the side's as the Library holds them (`side` - nil while they aren't in
    /// hand), or the downloaded ones with a song of them on this phone to play (`playable`, by album id).
    public static func albums(_ from: AlbumList, side: [IndexAlbum]?, downloaded: [IndexAlbum],
                              playable: (String) -> Bool) -> [IndexAlbum]? {
        switch from {
        case .scope: return side
        case .downloaded: return downloaded.filter { playable($0.id) }
        }
    }

    /// The albums a pick may be, each once: any but the one playing (`playing`) and the last one picked (`last`) - and,
    /// for a library too small to keep both, any but the one playing (two albums: the other, each time), and with only the
    /// one playing, it.
    public static func choices(_ ids: [String], playing: String?, last: String?) -> [String] {
        var seen = Set<String>()
        let all = ids.filter { seen.insert($0).inserted }
        let fresh = all.filter { $0 != playing && $0 != last }
        if !fresh.isEmpty { return fresh }
        let notPlaying = all.filter { $0 != playing }
        if !notPlaying.isEmpty { return notPlaying }
        return all
    }

    /// One of the choices by plain chance - no weighting by plays: `random(n)` an index under n (the system's generator in
    /// the app, a fixed one in a test). Nil with no albums at all.
    public static func pick(_ ids: [String], playing: String?, last: String?, random: (Int) -> Int) -> String? {
        let choices = self.choices(ids, playing: playing, last: last)
        guard !choices.isEmpty else { return nil }
        return choices[min(max(random(choices.count), 0), choices.count - 1)]
    }

    /// A pick already made may still be played: it is still among the albums, and not the one playing - unless it is
    /// the only one there is.
    public static func keeps(_ id: String, _ ids: [String], playing: String?) -> Bool {
        choices(ids, playing: playing, last: nil).contains(id)
    }
}

/// The pull's album asked ahead, as ShuffleAhead asks the Shuffle's first page: picked as the Library shows (`look`), its
/// songs asked of deadwax at once - or, offline, taken from what is on this phone - and held, so the release plays songs
/// in hand (`take`), which makes the next pick and asks its songs in the same call. Only the newest ask's answer lands.
public struct RandomAlbumAhead: Sendable, Equatable {
    /// The album picked, and its songs once in hand.
    public struct Pick: Sendable, Equatable {
        public let album: IndexAlbum
        public let from: AlbumList
        /// the ask's number: an answer for an older one is dropped
        public let serial: Int
        /// when it was picked (seconds): one older than ShuffleAhead.freshSeconds is picked again as the Library shows
        public let at: Double
        /// the album's answer, and the songs a release plays, in its order - nil until in hand
        public fileprivate(set) var answer: Album?
        public fileprivate(set) var songs: [Song]?
        /// its ask failed, or nothing came of it: picked again as the Library next shows
        public fileprivate(set) var failed: Bool
    }

    /// The album's songs to ask deadwax for (the album route, as the album page asks).
    public struct Ask: Sendable, Equatable {
        public let serial: Int
        public let album: String
    }

    /// A release: the album and its songs to play, from the first, in order - and the next pick's ask, if one is to be
    /// sent.
    public struct Taken: Sendable, Equatable {
        public let album: Album
        public let songs: [Song]
        public let next: Ask?
    }

    /// How many albums in a row may come back with no songs before a look gives up until the next one.
    public static let tries = 3

    public private(set) var pick: Pick?
    /// The album picked before this one - never picked straight after it but for a small library.
    public private(set) var last: String?
    /// The album the last release played, drawn while the page settles from it.
    public private(set) var taken: RandomPullAlbum?
    /// What the pick is made from and the albums there, as last looked at - nil while not in hand.
    private var from: AlbumList?
    private var albums: [IndexAlbum]?
    private var playing: String?
    private var serial = 0
    private var emptyAnswers = 0

    public init() {}

    /// The Library shown, or something the pick hangs on changed - the side, deadwax reached or not, the albums there,
    /// the album playing: the pick kept while it may still be played (still among the albums, not the one playing, not
    /// failed, not old), else a new one made. Its songs come from `inHand` at once (offline: those on this phone), or are
    /// asked (the Ask returned) - deadwax is never asked for a downloaded pick.
    public mutating func look(from: AlbumList, albums: [IndexAlbum]?, playing: String?, now: Double,
                              random: (Int) -> Int, inHand: (IndexAlbum) -> (Album, [Song])?) -> Ask? {
        self.from = from
        self.albums = albums
        self.playing = playing
        emptyAnswers = 0
        guard let albums else {
            // the albums not in hand: a pick from elsewhere goes; one from here waits for them
            if pick?.from != from { drop() }
            return nil
        }
        if let kept = pick, kept.from == from, !kept.failed, now - kept.at < Double(ShuffleAhead.freshSeconds),
           RandomAlbumPick.keeps(kept.album.id, albums.map(\.id), playing: playing) {
            return nil
        }
        return pickAgain(playing: playing, now: now, random: random, inHand: inHand)
    }

    /// The ask's answer: the album's songs in hand - the pull can arm. An answer for an ask no longer the newest is
    /// dropped; an album gone, or with no songs, is passed over for another pick at once (a few at most).
    public mutating func answered(_ ask: Ask, album: Album?, now: Double, random: (Int) -> Int,
                                  inHand: (IndexAlbum) -> (Album, [Song])?) -> Ask? {
        guard var made = pick, made.serial == ask.serial else { return nil }
        guard let album, let songs = album.song, !songs.isEmpty else {
            emptyAnswers += 1
            guard emptyAnswers < Self.tries else {
                made.failed = true
                pick = made
                return nil
            }
            return pickAgain(playing: playing, now: now, random: random, inHand: inHand)
        }
        made.answer = album
        made.songs = songs
        pick = made
        return nil
    }

    /// The ask failed: nothing to arm with until the Library next shows, when another album is picked.
    public mutating func failed(_ ask: Ask) {
        guard var made = pick, made.serial == ask.serial else { return }
        made.failed = true
        pick = made
    }

    /// The release: the album in hand and its songs, to play from the first, in order - and the next pick made now, the
    /// one taken counted as playing and as the last picked, its songs asked. Nil with no songs in hand (the pull never
    /// armed).
    public mutating func take(now: Double, random: (Int) -> Int,
                              inHand: (IndexAlbum) -> (Album, [Song])?) -> Taken? {
        guard let made = pick, let album = made.answer, let songs = made.songs, !songs.isEmpty,
              case .album(let shown) = band else { return nil }
        taken = shown
        playing = made.album.id
        emptyAnswers = 0
        let next = pickAgain(playing: made.album.id, now: now, random: random, inHand: inHand)
        return Taken(album: album, songs: songs, next: next)
    }

    /// A new person: nothing picked, nothing asked lands.
    public mutating func reset() {
        self = RandomAlbumAhead(serial: serial)
    }

    private init(serial: Int) {
        self.serial = serial
    }

    /// What the band shows: the album picked with its songs in hand; else, with no albums where the pick is made from,
    /// that there are none (offline, nothing on this phone); else that one is being found.
    public var band: RandomPullBand {
        guard let from, let albums else { return .finding }
        if let made = pick, made.from == from, let album = made.answer, let songs = made.songs, !songs.isEmpty {
            let name = (album.name ?? made.album.name).flatMap { $0.isEmpty ? nil : $0 } ?? ""
            return .album(RandomPullAlbum(
                id: made.album.id, name: name, coverArt: album.coverArt ?? made.album.coverArt,
                facts: RandomPullWords.facts(artist: album.artist ?? made.album.artist, year: album.year ?? made.album.year,
                                             songs: songs.count)))
        }
        if albums.isEmpty { return from == .downloaded ? .nothingHere : .noAlbums }
        return .finding
    }

    /// The band as a page draws it at `phase`: while a release plays and the page settles, the album it played - the next
    /// pick shows from the next pull.
    public func face(_ phase: PullShuffle.Phase) -> RandomPullBand {
        if phase == .released, let taken { return .album(taken) }
        return band
    }

    /// The pick let go: the album it was counted as the last picked.
    private mutating func drop() {
        if let was = pick?.album.id { last = was }
        pick = nil
    }

    private mutating func pickAgain(playing: String?, now: Double, random: (Int) -> Int,
                                    inHand: (IndexAlbum) -> (Album, [Song])?) -> Ask? {
        drop()
        guard let from, let albums,
              let id = RandomAlbumPick.pick(albums.map(\.id), playing: playing, last: last, random: random),
              let album = albums.first(where: { $0.id == id }) else { return nil }
        serial += 1
        var made = Pick(album: album, from: from, serial: serial, at: now, answer: nil, songs: nil, failed: false)
        if let (answer, songs) = inHand(album), !songs.isEmpty {
            made.answer = answer
            made.songs = songs
            pick = made
            return nil
        }
        guard case .scope = from else {
            // downloaded, and nothing of it here to play after all: not asked of deadwax
            made.failed = true
            pick = made
            return nil
        }
        pick = made
        return Ask(serial: serial, album: id)
    }
}
