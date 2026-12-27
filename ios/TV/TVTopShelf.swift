import DeadwaxCore
import TVServices
import UIKit

/// What the Apple TV's Top Shelf is told (T8; notes/ios.md "The Apple TV, T8: the Top Shelf"): Home's Recently Played, left in the
/// folder deadwax shares with its extension (TVShelf/), and tvOS told there is another.
///
/// It is written of what Home was answered, and nothing is asked for it but the covers it hasn't yet - and, as deadwax leaves the
/// front with a play counted since Home last asked, that ask once more. Whole or not at all: anything failing leaves what is there.
///
/// There is one only while somebody is in the app: gone as they go, before anything of whoever comes next. `whenPersonChanges`
/// says most of it in the same call; a session that ended, and a launch that finds nobody, are read off the server.
@MainActor
final class TVTopShelf {
    private let server: ServerModel
    private let reachability: Reachability
    /// Nil unless deadwax is signed with the group: then nothing is ever written.
    private let folder: TopShelfFolder?
    private var home: TVHomeModel?
    /// Only the newest list is written, and none made for the person before.
    private var turn = 0
    private var writing: Task<Void, Never>?
    /// The covers deadwax says there are none of, not asked for again this run.
    private var blank: Set<String> = []

    /// Made straight after the server, so that nothing of the person's outlives this as they go.
    init(server: ServerModel, reachability: Reachability) {
        self.server = server
        self.reachability = reachability
        folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: TopShelf.group)
            .map { (group: URL) -> TopShelfFolder in TopShelfFolder(group: group) }
        server.whenPersonChanges { [weak self] in self?.remove() }
        watch()
        if !inTheApp { remove() }
    }

    func follow(_ home: TVHomeModel) {
        self.home = home
        home.answered = { [weak self] albums in self?.put(albums) }
    }

    /// deadwax has left the front. One ask, held awake for as long as tvOS gives.
    func left() {
        guard folder != nil, let home, home.playedSince, inTheApp, reachability.online else { return }
        let hold = BackgroundHold(named: "Top Shelf")
        Task {
            await home.ask()
            await writing?.value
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
                    if !self.inTheApp { self.remove() }
                    self.watch()
                }
            }
        }
    }

    private func remove() {
        turn += 1
        writing?.cancel()
        writing = nil
        guard let folder else { return }
        let drawn = folder.read() != nil
        folder.remove()
        if drawn { TVTopShelfContentProvider.topShelfContentDidChange() }
    }

    // MARK: the list

    private func put(_ played: [IndexAlbum]) {
        guard let folder, inTheApp, let client = server.client else { return }
        let wanted = TopShelf.wanted(played)
        guard !wanted.isEmpty else {
            remove()
            return
        }
        folder.clearUnread()
        turn += 1
        let mine = turn
        writing?.cancel()
        writing = Task {
            var new: [String: Data] = [:]
            for one in wanted {
                guard let picture = one.album.picture, let cover = one.cover, !blank.contains(picture), !folder.holds(picture) else { continue }
                let answer = await Self.cover(cover, client: client)
                guard mine == turn else { return }
                switch answer {
                case .square(let data): new[picture] = data
                case .blank: blank.insert(picture)
                case .failed: return
                }
            }
            let shelf = TopShelf(wanted.map { (one: TopShelf.Wanted) -> TopShelf.Album in
                guard let picture = one.album.picture, blank.contains(picture) else { return one.album }
                return TopShelf.Album(id: one.album.id, name: one.album.name)
            })
            // looked at again here, nothing awaited between this and the list in its place
            guard mine == turn, inTheApp, !new.isEmpty || shelf != folder.read() else { return }
            if (try? folder.write(shelf, new: new)) != nil { TVTopShelfContentProvider.topShelfContentDidChange() }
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
