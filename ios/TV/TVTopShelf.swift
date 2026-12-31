import DeadwaxCore
import Observation
import TVServices
import UIKit

/// What the Apple TV's Top Shelf is told (T8; notes/ios.md "The Apple TV, T8: the Top Shelf"): Home's Recently Played, left in the
/// folder deadwax shares with its extension (TVShelf/), and tvOS told there is another.
///
/// It is written of what Home was answered, and nothing is asked for it but the covers it hasn't yet - and, as deadwax leaves the
/// front with a play counted since Home last asked, that ask once more. Whole or not at all: anything failing leaves what is there.
///
/// None is written while it is turned off in Settings (`shown`), and turning it off takes away the one there is.
///
/// There is one only while somebody is in the app: gone as they go, before anything of whoever comes next. `whenPersonChanges`
/// says most of it in the same call; a session that ended, and a launch that finds nobody, are read off the server.
@MainActor
@Observable
final class TVTopShelf {
    /// Settings' switch: the Apple TV's own, whoever is signed in (TVHomeScreenRow).
    private(set) var shown = TVHomeScreenRow.read(UserDefaults.standard.string(forKey: TVHomeScreenRow.storageKey))

    private let server: ServerModel
    private let reachability: Reachability
    /// Nil unless deadwax is signed with the group: then nothing is ever written.
    private let folder: TopShelfFolder?
    @ObservationIgnored private var home: TVHomeModel?
    /// Only the newest list is written, and none made for the person before.
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private var writing: Task<Void, Never>?
    /// What is being written, and the covers that have come: there for the next list when a newer answer puts this one aside.
    @ObservationIgnored private var making: [TopShelf.Wanted] = []
    @ObservationIgnored private var come: [String: Data] = [:]
    /// The covers deadwax says there are none of, not asked for again this run.
    @ObservationIgnored private var blank: Set<String> = []

    /// Made straight after the server, so that nothing of the person's outlives this as they go.
    init(server: ServerModel, reachability: Reachability) {
        self.server = server
        self.reachability = reachability
        folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: TopShelf.group)
            .map { (group: URL) -> TopShelfFolder in TopShelfFolder(group: group) }
        server.whenPersonChanges { [weak self] in self?.remove() }
        watch()
        if !shown || !inTheApp { remove() }
    }

    func follow(_ home: TVHomeModel) {
        self.home = home
        home.answered = { [weak self] albums in self?.put(albums) }
    }

    /// Whether an album is on the row as it was left. Any app may open an address: only one of these is started by it (ruling SP-2).
    func has(_ album: String) -> Bool { folder?.read()?.albums.contains { (one: TopShelf.Album) -> Bool in one.id == album } ?? false }

    /// Turned on or off in Settings. On, it is made at once of what Home holds, where somebody is in the app.
    func show(_ on: Bool) {
        shown = on
        UserDefaults.standard.set(TVHomeScreenRow.stored(on), forKey: TVHomeScreenRow.storageKey)
        if on { put(home?.played ?? []) } else { remove() }
    }

    /// deadwax has left the front: one ask, where a play has been counted since the last, and a list being written is finished -
    /// held awake for as long as tvOS gives. With none there, one is begun of what Home holds: turned on again, a cover that
    /// didn't come would otherwise leave the row missing until Home next asked.
    func left() {
        guard let folder, shown, let home, inTheApp else { return }
        if writing == nil, folder.read() == nil { put(home.played) }
        let asks = home.playedSince && reachability.online
        guard asks || writing != nil else { return }
        let hold = BackgroundHold(named: "Top Shelf")
        Task {
            if asks { await home.ask() }
            while let now = writing { await now.value }
            hold.end()
        }
    }

    // MARK: whose

    private var inTheApp: Bool { server.launch == .ready && server.signInOver == nil && server.me != nil }

    private func watch() {
        withObservationTracking {
            _ = server.launch
            _ = server.me
            _ = server.signInOver
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if !self.inTheApp {
                        self.remove()
                    } else if self.folder?.read() == nil, let played = self.home?.played, !played.isEmpty {
                        // the same person again, their session ended meanwhile: what Home has is still theirs
                        self.put(played)
                    }
                    self.watch()
                }
            }
        }
    }

    private func remove() {
        turn += 1
        writing?.cancel()
        writing = nil
        making = []
        come = [:]
        guard let folder else { return }
        let drawn = folder.read() != nil
        folder.remove()
        if drawn { TVTopShelfContentProvider.topShelfContentDidChange() }
    }

    // MARK: the list

    private func put(_ played: [IndexAlbum]) {
        guard let folder, shown, inTheApp, let client = server.client else { return }
        let wanted = TopShelf.wanted(played)
        guard !wanted.isEmpty else {
            remove()
            return
        }
        if writing != nil, wanted == making { return }
        folder.clearUnread()
        turn += 1
        let mine = turn
        writing?.cancel()
        making = wanted
        writing = Task {
            defer { if mine == turn { writing = nil } }
            for one in wanted {
                guard let picture = one.album.picture, let cover = one.cover, come[picture] == nil, !blank.contains(picture),
                      !folder.holds(picture) else { continue }
                let answer = await Self.cover(cover, client: client)
                guard mine == turn else { return }
                switch answer {
                case .square(let data): come[picture] = data
                case .blank: blank.insert(picture)
                case .failed: return
                }
            }
            let shelf = TopShelf(wanted.map { (one: TopShelf.Wanted) -> TopShelf.Album in
                guard let picture = one.album.picture, blank.contains(picture) else { return one.album }
                return TopShelf.Album(id: one.album.id, name: one.album.name)
            })
            let new = come.filter { (picture: String, _: Data) -> Bool in shelf.albums.contains { $0.picture == picture } }
            // looked at again here, nothing awaited between this and the list in its place
            guard mine == turn, inTheApp, !new.isEmpty || shelf != folder.read() else { return }
            guard (try? folder.write(shelf, new: new)) != nil else { return }
            come = [:]
            TVTopShelfContentProvider.topShelfContentDidChange()
        }
    }

    private enum Cover { case square(Data), blank, failed }

    private static func cover(_ id: String, client: DeadwaxClient) async -> Cover {
        do {
            let data = try await client.cover(coverID: id, size: TopShelf.pixels)
            let square = await Task.detached(priority: .utility) { TopShelf.square(data) }.value
            return square.map { (made: Data) -> Cover in .square(made) } ?? .blank
        } catch let failure as APIFailure where failure.answer?.status == 404 {
            return .blank
        } catch {
            return .failed
        }
    }
}
