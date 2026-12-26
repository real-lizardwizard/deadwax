import DeadwaxCore
import Observation

/// What Search asks and has (T4): the library's own search alone, once the words have been still for the phone's while. The
/// newest words' answer is the only one kept, and other words let go of the last at once, so nothing is on the screen for the
/// remote to reach that an answer on its way would move. Made with the app, as the phone's is, so its words and what they
/// found are there on coming back to the tab.
@MainActor
@Observable
final class TVSearchModel {
    /// What is in the field.
    private(set) var text = ""
    /// The library's answer for it - nil until it comes.
    private(set) var found: TVFound?
    /// Why there is none, kept while it is asked for again: Try Again is under the remote.
    private(set) var failure: (any Error)?
    /// It wasn't asked for, deadwax being out of reach. Kept, as why it failed is, until the answer comes.
    private(set) var away = false
    /// The albums songs found are on, by id, so a press on one plays.
    private(set) var ready: [String: Album] = [:]

    private struct Ask: Equatable {
        let words: String
        let scope: AlbumScope
    }

    @ObservationIgnored private let server: ServerModel
    @ObservationIgnored private let library: LibraryModel
    @ObservationIgnored private let reachability: Reachability
    @ObservationIgnored private var scope = AlbumScope.store
    @ObservationIgnored private var wanted: Ask?
    @ObservationIgnored private var asking: Task<Void, Never>?
    @ObservationIgnored private var fetching: [Task<Void, Never>] = []

    init(server: ServerModel, library: LibraryModel, reachability: Reachability) {
        self.server = server
        self.library = library
        self.reachability = reachability
        // here, not in the tab, which isn't there to hear it while another is on
        reachability.whenChanged { [weak self] in if self?.reachability.online == true { self?.again() } }
    }

    /// The words are the field's, or the list Albums shows is another.
    func type(_ typed: String) {
        text = typed
        look(still: false)
    }

    /// Search is on the screen, or the app is in front again on it: what couldn't be had is asked for again.
    func shows(_ scope: AlbumScope) {
        self.scope = scope
        look(still: true)
        if failure != nil || away { again() }
    }

    /// Asked for once more: Try Again, or deadwax is back.
    func again() {
        if found == nil { ask(still: true) }
    }

    func reset() {
        letGo()
        text = ""
        ready = [:]
    }

    private func letGo() {
        asking?.cancel()
        for album in fetching { album.cancel() }
        fetching = []
        wanted = nil
        found = nil
        failure = nil
        away = false
    }

    private func look(still: Bool) {
        let want = Ask(words: TVFound.words(text), scope: scope)
        guard want != wanted else { return }
        letGo()
        guard !want.words.isEmpty else {
            ready = [:]
            return
        }
        wanted = want
        ask(still: still)
    }

    private func ask(still: Bool) {
        guard let want = wanted else { return }
        asking?.cancel()
        asking = Task { [weak self] in
            if !still { try? await Task.sleep(nanoseconds: UInt64(SearchReading.librarySettleMs) * 1_000_000) }
            guard !Task.isCancelled, let self, let client = self.server.client else { return }
            guard self.reachability.online else {
                self.away = true
                return
            }
            do {
                let results = try await client.searchLibrary(want.words, counts: TVFound.counts(want.scope))
                // whose each is, by your albums: the list in hand - and where only those are drawn, asked for as Albums asks
                let personal = self.server.access.hasLibrary
                if personal, want.scope == .yours { await self.library.load(.yours) }
                guard !Task.isCancelled else { return }
                let yours = personal ? self.library.albums(.yours).map { SearchMarks.yours($0.albums) } : nil
                // without it nothing could be said to be yours, which isn't that nothing was found
                if personal, want.scope == .yours, yours == nil { throw self.library.failures[.yours] ?? APIFailure.other("") }
                let known = Dictionary(results.albums.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                self.land(TVFound(results, for: want.words, scope: want.scope,
                                  marks: SearchMarks(personal: personal, yourAlbums: yours?.ids, yourArtists: yours?.artists,
                                                     known: known)), client: client)
            } catch {
                guard !Task.isCancelled else { return }
                self.failure = error
            }
        }
    }

    private func land(_ answer: TVFound, client: DeadwaxClient) {
        failure = nil
        away = false
        found = answer
        Notice.announce(answer.isEmpty ? SearchWords.nothing(.all, answer.words)
            : SearchWords.library(answer.counts, personal: server.access.hasLibrary && answer.scope == .store))
        // every one of them, not the phone's first few: a press that can't play opens the album instead
        for id in answer.albumsOfSongs where ready[id] == nil {
            fetching.append(Task { [weak self] in
                guard let album = try? await client.album(id: id), !Task.isCancelled else { return }
                self?.ready[id] = album
            })
        }
    }

    /// What a press on a song plays: its album, from it - nil until that is in hand.
    func plays(_ song: Song) -> (album: Album, songs: [Song], at: Int)? {
        guard let album = song.albumId.flatMap({ ready[$0] }), let songs = album.song,
              let at = SearchPacing.songIndex(songs, song.id) else { return nil }
        return (album, songs, at)
    }
}
