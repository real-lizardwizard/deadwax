import DeadwaxCore
import SwiftUI

/// The Apple TV's albums (T0): the list the phone's Library shows the person signed in - yours with a library of your
/// own, else the store's - in the phone's order and under its headers (LibraryModel, unchanged). One chosen is asked for
/// and played from its first song, gapless, as the album page's Play does. Nothing here opens an album's page, so no New
/// mark is cleared for it (LibraryModel.opened is never called).
struct TVAlbums: View {
    @Environment(ServerModel.self) private var server
    @Environment(LibraryModel.self) private var library
    @Environment(PlayerModel.self) private var player
    /// The album whose songs are being asked for, and what the last ask that failed said. One at a time counts: another
    /// chosen meanwhile takes its place, and the first's answer plays nothing.
    @State private var asked: IndexAlbum?
    @State private var asks = 0
    @State private var problem: ErrorWords.Line?

    private struct Look: Hashable {
        let scope: AlbumScope
        let generation: Int
    }

    var body: some View {
        let scope = library.scope
        let drawn = library.drawn(scope, typed: "")
        let failure = library.failures[scope]
        VStack(alignment: .leading, spacing: 20) {
            if let name = asked.map({ $0.name ?? "" }) {
                Text("\(name): \(LibraryWords.loading)\u{2026}")
            } else if let problem {
                TVProblem(line: problem)
            }
            switch AlbumListBody.of(scope, list: drawn?.albums, failed: failure != nil, found: drawn?.albums.count ?? 0, typed: "") {
            case .loading:
                TVWaiting()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed:
                if let failure { again(failure, scope: scope) }
            case .emptyLibrary:
                Text(LibraryWords.emptyLibrary)
                tryAgain(scope)
            case .noAlbums, .noMatch:
                Text(LibraryWords.noAlbums)
                tryAgain(scope)
            case .albums:
                if let failure {
                    Text(LibraryWords.couldntRefresh)
                    again(failure, scope: scope)
                }
                if drawn?.truncated == true { Text(LibraryWords.truncated) }
                list(drawn?.groups ?? [])
            }
        }
        .task(id: Look(scope: scope, generation: library.generations[scope] ?? 0)) { await library.load(scope) }
    }

    private func list(_ groups: [DrawnGroup]) -> some View {
        List {
            ForEach(groups) { (group: DrawnGroup) in
                Section {
                    ForEach(group.albums) { (album: IndexAlbum) in
                        Button { play(album) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(album.name ?? "")
                                    .lineLimit(1)
                                Text(album.artist ?? "")
                                    .font(TVType.words(.caption1))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                } header: {
                    if let label = group.label { Text(label) }
                }
            }
        }
    }

    /// A list that couldn't be asked for: why, Try Again, and Change Address - after the first sign-in the app opens from
    /// the /me it kept, so an address that moved shows here and never on the can't-reach screen. What Change Address does
    /// from here - the music, the session, the way back - is in notes/ios.md "The Apple TV, T0", The screen.
    @ViewBuilder private func again(_ failure: APIFailure, scope: AlbumScope) -> some View {
        TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music, retry: true))
        HStack(spacing: 30) {
            tryAgain(scope)
            Button(UnreachedLines.changeAddress.titled) { server.changeAddress() }
        }
    }

    private func tryAgain(_ scope: AlbumScope) -> some View {
        Button(LibraryWords.tryAgain.titled) { Task { await library.refresh(scope) } }
    }

    /// The album's songs asked for, then played from the first - by the newest choice alone.
    private func play(_ album: IndexAlbum) {
        guard let client = server.client else { return }
        asks += 1
        let mine = asks
        let person = server.person
        asked = album
        problem = nil
        Task {
            do {
                let answer = try await client.album(id: album.id)
                guard mine == asks, person == server.person else { return }
                asked = nil
                guard let answer, let songs = answer.song, !songs.isEmpty else {
                    problem = ErrorWords.Line(kind: .notFound, text: ErrorWords.albumGone, advice: "", detail: nil)
                    return
                }
                player.play(songs: songs, album: answer, at: 0)
            } catch {
                guard mine == asks else { return }
                asked = nil
                guard !APIFailure.isCancellation(error) else { return }
                problem = ErrorWords.of(error, admin: server.access.seesDetail, service: .music, gone: ErrorWords.albumGone)
            }
        }
    }
}

/// What went wrong and what to do about it, in a listener's words - and the error's own under it for whoever runs deadwax.
struct TVProblem: View {
    let line: ErrorWords.Line

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(line.said)
            if let detail = line.detail { TVWhoever(words: detail) }
        }
        .onAppear { Notice.announce(line.said) }
        .onChange(of: line) { _, new in Notice.announce(new.said) }
    }
}
