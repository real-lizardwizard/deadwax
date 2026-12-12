import DeadwaxCore
import Observation

/// (Albums' Format, Quality and Size - notes/ios.md "Albums' Format, Quality and Size (12 Dec)") The Mac's Albums list's
/// answers from GET /deadwax/navidrome/album_files, kept in memory for one person on one server (Core's AlbumFilesState,
/// started afresh as ServerModel.person moves) and asked as MacAlbumsPage says. Each ask is a task of its own, so a page's
/// task let go never strands one; a page that finds one out waits for it, then asks if its generation still hasn't been.
/// The iPhone never asks it.
@MainActor
@Observable
final class MacAlbumFiles {
    static let shared = MacAlbumFiles()

    private(set) var state = AlbumFilesState()
    @ObservationIgnored private var out: [AlbumScope: Task<Void, Never>] = [:]

    /// The scope's albums' files for `person`: nil while nothing is kept.
    func albums(_ scope: AlbumScope, person: Int) -> [String: AlbumFilesEntry]? {
        state.albums(scope.rawValue, person: person)
    }

    /// `scope`'s files at the index's `generation`, once, with the last answer's ETag - 30 s to answer (Routes.timeouts).
    func load(_ scope: AlbumScope, generation: Int, server: ServerModel) async {
        let person = server.person
        if state.person != person {
            state = AlbumFilesState(person: person)
            out = [:]
        }
        if let ask = out[scope] { await ask.value }
        let version = server.me?.version
        guard let client = server.client,
              state.wants(scope.rawValue, generation: generation, version: version, person: person) else { return }
        let etag = state.asking(scope.rawValue)
        let ask = Task {
            let result: Result<DeadwaxClient.Fetched<AlbumFilesAnswer>, any Error>
            do {
                result = .success(try await client.fetch(Routes.albumFiles, as: AlbumFilesAnswer.self,
                                                         query: [("scope", scope.rawValue)], ifNoneMatch: etag))
            } catch {
                result = .failure(error)
            }
            state.ended(scope.rawValue, generation: generation, result, version: version, person: person)
        }
        out[scope] = ask
        await ask.value
        if out[scope] == ask { out[scope] = nil }
    }
}
