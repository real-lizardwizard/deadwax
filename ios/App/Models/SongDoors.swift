import DeadwaxCore
import Foundation
import Observation

/// (A4a - notes/ios.md "The artist's own search, A4a (9 Dec)") A song's doors, taken out of SearchModel whole - the
/// web's own move of 2.1.80 (app/songDoors.ts) - so the artist page's own search opens and plays its songs as Search does.
/// Search holds one (`SearchModel.doors`), each artist page's search its own; Search's rows (SearchRowView's song rows,
/// SongDisclosure, SongAlbumRow) read whichever the environment hands them.
///
/// - The albums a song of yours plays from (`ready`), asked so its tap plays (`prefetch`): Search's are its state's
///   (Core's SearchState.ready, whose tokens say which ask they came beside - `readyIn`, `landed`); an artist's search's
///   its own.
/// - A MusicBrainz album opened (`open`, Search's own rows'), and an album a MusicBrainz song is on (`openSongAlbum`):
///   held, yours through the id bridge, the row busy (`opening`) - else the album you don't have, with Sources starting
///   from a row's Get. An answer opens only on the list it was tapped on - the same tab, its pages as they were
///   (`stack`: Search's own for Search, the page's for an artist's), Now Playing not over it; `standDown()` lets it go.
/// - Which songs' albums are shown (`openSongs`), which folds are open (`openFolds`) - `changed` told of each change.
@MainActor
@Observable
final class SongDoors {
    /// The MusicBrainz album whose row is asking the id bridge (its busy look) - a group's id, or a song's key and its
    /// album's id (`songAlbumKey`) - nil when none is.
    private(set) var opening: String?
    /// The MusicBrainz songs whose albums are shown (by key), and those whose fold is open.
    private(set) var openSongs: Set<String> = []
    private(set) var openFolds: Set<String> = []
    /// The albums a song plays from, asked by an artist's search (Search's are its state's).
    private var own: [String: Album] = [:]

    /// Where Search's albums are read, the library's index and what vouches for a song (SearchMarks' `evidence`) - set
    /// once by whoever holds the doors.
    @ObservationIgnored var readyIn: (@MainActor () -> [String: Album])?
    @ObservationIgnored var indexIn: @MainActor () -> OwnedIndex? = { nil }
    @ObservationIgnored var evidenceIn: @MainActor () -> SongEvidence = { .none }
    /// Told as the songs or folds open or close - an artist's search keeps them for the session.
    @ObservationIgnored var changed: (@MainActor () -> Void)?

    /// The app's models the doors open with - Search's from its init, an artist page's search's as the page appears
    /// (`bind`), before any of its rows can be tapped.
    @ObservationIgnored private var server: ServerModel?
    @ObservationIgnored private var reachability: Reachability?
    @ObservationIgnored private var navigation: AppNavigation?
    /// The pages the list is on: an answer opens only while they are as they were.
    @ObservationIgnored private let stack: @MainActor (AppNavigation) -> [AppRoute]

    /// One more at every reset: nothing begun for the person before lands after.
    @ObservationIgnored private var epoch = 0
    @ObservationIgnored private var askingHeld: Task<Void, Never>?
    @ObservationIgnored private var prefetching: [Task<Void, Never>] = []

    init(stack: @escaping @MainActor (AppNavigation) -> [AppRoute]) {
        self.stack = stack
    }

    func bind(server: ServerModel, reachability: Reachability, navigation: AppNavigation) {
        self.server = server
        self.reachability = reachability
        self.navigation = navigation
    }

    /// The albums a song plays from, in hand.
    var ready: [String: Album] { readyIn?() ?? own }

    /// A song's album's busy key (`${song.key}\n${album.id}`).
    static func songAlbumKey(_ song: FoundSong, _ album: SongAlbum) -> String { "\(song.key)\n\(album.id)" }

    /// The albums of songs found, so a song's tap plays: each landed through `landed` (Search's state, with its ask's
    /// tokens), else kept here.
    func prefetch(_ ids: [String], landed: (@MainActor (Album) -> Void)? = nil) {
        guard let client = server?.client else { return }
        let epoch = self.epoch
        for id in ids {
            prefetching.append(Task { [weak self] in
                guard let album = try? await client.album(id: id) else { return }
                guard let self, epoch == self.epoch else { return }
                if let landed { landed(album) } else { self.own[album.id] = album }
            })
        }
    }

    /// A MusicBrainz album's row (Search.tsx `openAnyGroup`): one the library holds opens yours - Navidrome's album for
    /// a release of it you hold, asked of the id bridge in turn (the row busy meanwhile) - else, or Navidrome not having
    /// it, or not answering, the album you don't have, which says it is held. The answer opens only on the list it was
    /// tapped on: the tab still shown, its pages as they were, Now Playing not over it - anything else (another
    /// row opened, another tab, Now Playing) drops it (the web's standDown, which lets its heldRequests go). (U8a) From
    /// the row's Get (`get`), the album you don't have's page starts Sources once it can - yours never does.
    func open(_ group: ReleaseGroup, get: Bool = false) {
        guard let navigation, let reachability else { return }
        askingHeld?.cancel()
        let releases = SearchAlbums.heldReleases(indexIn(), group.id)
        guard !releases.isEmpty, reachability.online, let client = server?.client else {
            opening = nil
            openGroup(GroupRoute(group), get: get)
            return
        }
        opening = group.id
        let epoch = self.epoch
        let tab = navigation.tab
        let pages = stack(navigation)
        askingHeld = Task { [weak self] in
            let found = try? await client.navidromeAlbum(releases: releases)
            guard !Task.isCancelled, let self, epoch == self.epoch, self.opening == group.id else { return }
            self.opening = nil
            guard navigation.tab == tab, self.stack(navigation) == pages, !navigation.nowPlayingShown else { return }
            if let id = found {
                // drawn with its credited artist, so the album page's artist line holds its place as it loads
                let artist = Credits.name(group.artistCredit)
                navigation.open(.album(AlbumRoute(id: id, name: group.title, artist: artist.isEmpty ? nil : artist)))
            } else {
                self.openGroup(GroupRoute(group), get: get)
            }
        }
    }

    /// (U8a - notes/ios.md "A row's Get starts Sources (U8a) (5 Dec)") The album you don't have's page opened - and, from
    /// a row's Get (`get`), Sources asked to start on it once it can (AppNavigation.wantGet): only here, where that page
    /// opens, never where the id bridge opens your own album. The push, then the wish: the push's front moved lets any
    /// older wish go, and this one is made with its page already in front. (U8a's fix round) The album's page already in
    /// front isn't pushed again - a quick double tap - as `openAlbum` declines; a Get on it is still wished, for the page
    /// in front to start, unless Sources has already started there (AppNavigation.wantGetAgain).
    private func openGroup(_ page: GroupRoute, get: Bool) {
        guard let navigation else { return }
        if case .group(let shown)? = navigation.shownStack.last, shown.id == page.id {
            if get { navigation.wantGetAgain(shown) }
            return
        }
        navigation.open(.group(page))
        if get { navigation.wantGet(page) }
    }

    /// An album a MusicBrainz song is on (Search.tsx `openSongAlbum`): the album you have when you hold the song on it,
    /// else the album you don't have, opened on a pressing with the song, the song marked -
    ///  - a pressing the song was found on, or whose kept tracklist has it: yours, from the id bridge (the row busy);
    ///  - a pressing the library's own search shows the song on: that album of Navidrome's, at once;
    ///  - only a pressing nothing vouches for, its pressings not kept: they are asked first (the row busy) and kept for
    ///    the page - a held pressing with the song opens yours through the bridge; none, the album you don't have.
    /// Navidrome not having it, the bridge or MusicBrainz failing: the album you don't have. As `open(_:)`, an answer
    /// opens only on the list it was tapped on - `standDown()` lets it go. (U8a) From the row's Get (`get`), as `open(_:)`.
    func openSongAlbum(_ song: FoundSong, _ album: SongAlbum, get: Bool = false) {
        guard let navigation, let reachability else { return }
        askingHeld?.cancel()
        let key = Self.songAlbumKey(song, album)
        let index = indexIn()
        let evidence = evidenceIn()
        // drawn with the album's credit, so the album page's artist line holds its place as it loads
        let artist: String? = album.credit.isEmpty ? nil : album.credit
        func yours(_ id: String) -> AppRoute { .album(AlbumRoute(id: id, name: album.title, artist: artist)) }
        let releases = SongSearch.heldReleases(index, album, song, evidence)
        let holding = SongSearch.holding(index, album, song, evidence)
        guard reachability.online, let client = server?.client else {
            opening = nil
            openGroup(GroupRoute(album), get: get)
            return
        }
        if releases.isEmpty, let first = holding.albums.first {
            // the library's own search shows the song on a pressing you hold: that album, at once
            opening = nil
            navigation.open(yours(first))
            return
        }
        if releases.isEmpty && (holding.other.isEmpty || GroupPageModel.isKept(album.id)) {
            // nothing held - or the pressings kept already, and none you hold has the song
            opening = nil
            openGroup(GroupRoute(album), get: get)
            return
        }
        opening = key
        let epoch = self.epoch
        let tab = navigation.tab
        let pages = stack(navigation)
        askingHeld = Task { [weak self] in
            var held = releases
            if held.isEmpty {
                // only a pressing nothing vouches for: the album's pressings asked, and kept for its page
                if let found = try? await client.releaseGroup(mbid: album.id) {
                    GroupPageModel.keep(album.id, found)
                    let now = self?.indexIn() ?? index
                    held = SongSearch.heldReleases(now, album, song,
                                                   SongEvidence(heard: evidence.heard, pressings: [album.id: found.releases]))
                }
            }
            let id: String? = held.isEmpty ? nil : try? await client.navidromeAlbum(releases: held)
            guard !Task.isCancelled, let self, epoch == self.epoch, self.opening == key else { return }
            self.opening = nil
            guard navigation.tab == tab, self.stack(navigation) == pages, !navigation.nowPlayingShown else { return }
            if let id {
                navigation.open(yours(id))
            } else {
                self.openGroup(GroupRoute(album), get: get)
            }
        }
    }

    /// A MusicBrainz song's row in a section: its albums shown or hidden.
    func toggleSong(_ key: String) {
        if openSongs.contains(key) { openSongs.remove(key) } else { openSongs.insert(key) }
        changed?()
    }

    /// Its fold ("2 live albums and 1 compilation"): opened or closed.
    func toggleFold(_ key: String) {
        if openFolds.contains(key) { openFolds.remove(key) } else { openFolds.insert(key) }
        changed?()
    }

    /// Every song's albums hidden again, every fold closed - a new answer of songs landed.
    func closeSongs() {
        openSongs = []
        openFolds = []
        changed?()
    }

    /// (A4a) An artist's search come back to: its songs and folds open as it was left.
    func reopen(songs: Set<String>, folds: Set<String>) {
        openSongs = songs
        openFolds = folds
    }

    /// The list a held album's row was tapped on stopped showing (another tab, a page pushed or popped, Now Playing):
    /// the id bridge's ask let go - a song's album's pressings with it - so its answer opens nothing on whatever shows
    /// now.
    func standDown() {
        askingHeld?.cancel()
        askingHeld = nil
        opening = nil
    }

    /// Every ask let go - the box emptied, or (`person`) a new person, after which nothing begun lands.
    func letGo(person: Bool = false) {
        if person { epoch += 1 }
        askingHeld?.cancel()
        for task in prefetching { task.cancel() }
        prefetching = []
        opening = nil
        openSongs = []
        openFolds = []
        own = [:]
    }
}
