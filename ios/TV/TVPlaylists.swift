import DeadwaxCore
import SwiftUI

/// Playlists (T4, tvPlaylists.dc.html): the phone's list, as the person signed in, in its order - each its picture, its
/// name and how many songs - in the phone's three groups, a heading over each only when there is more than one. Played,
/// added to by a long press on what is to be added (T7, TVPlaylistPick), and one made (TVNewPlaylistPage): none is edited or deleted
/// here. PlaylistsModel is the phone's, unchanged.
struct TVPlaylists: View {
    @Environment(ServerModel.self) private var server
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(\.scenePhase) private var scenePhase
    /// The remote is on a tile. Read alone, never set: every tile has the same.
    @FocusState private var among: Bool

    /// Whose list, and whether deadwax can be reached for it.
    private struct Look: Hashable {
        let person: Int
        let online: Bool
    }

    var body: some View {
        let total = drawn?.count ?? 0
        VStack(alignment: .leading, spacing: 0) {
            line(LibrarySwitchWords.playlistsCount(total: total, shown: total, finding: false))
            list
        }
        .task(id: Look(person: server.person, online: reachability.online)) { await ask() }
        .onChange(of: among) { _, now in if now { hold() } }
        // as the phone's page: the app in front again is the page shown again. As Home's rows, what came while it was away is
        // drawn, and then held again
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task {
                    await ask()
                    if among { hold() }
                }
            case .background:
                // but with a page over the list, Back is still to find the tile that opened it
                if navigation.pages.isEmpty { navigation.heldPlaylists = nil }
            default:
                break
            }
        }
    }

    /// How many, and New Playlist… after it, as Albums has its order: always there, dimmed out of reach, so with no playlists it is the
    /// first thing under the bar.
    private func line(_ count: String) -> some View {
        HStack(spacing: TVLook.lineGap) {
            if !count.isEmpty {
                Text(count)
                Text(verbatim: "\u{00B7}")
                    .accessibilityHidden(true)
            }
            TVWord(words: PlaylistWords.newPlaylistRow.titled) {
                if reachability.online { navigation.open(.newPlaylist(TVMaking(pick: nil))) }
            }
            .opacity(reachability.online ? 1 : DWPalette.off)
            // with no count before it, its own padding is what it stands in by
            .padding(.leading, count.isEmpty ? -TVLook.wordSide : 0)
            Spacer(minLength: TVLook.lineGap)
        }
        .font(TVType.text(.line))
        .foregroundStyle(DWPalette.t2)
        .padding(.horizontal, TVLook.side)
        .frame(height: TVLook.line)
        .focusSection()
    }

    /// Asked afresh each time. Out of reach only where there is no list yet: the one in hand stays as it is till deadwax is
    /// back, and an ask that failed would put why over it.
    private func ask() async {
        guard reachability.online || playlists.list == nil else { return }
        await playlists.ask(fresh: true)
    }

    /// The tiles stay as they were when the remote went in among them (AppNavigation.heldPlaylists): the list is asked for on
    /// each Back, and one with a playlist gone, or a group come, would take a tile from under it.
    private var drawn: [Playlist]? { navigation.heldPlaylists ?? playlists.list }

    @ViewBuilder private var list: some View {
        let list = drawn
        // out of reach, one that failed says nothing the bar's own word for it doesn't, and stood over the playlists here
        let failure = reachability.online ? playlists.failure : nil
        let away = playlists.list == nil && !reachability.online
        // one block for every reason to ask again, so Try Again is the same button as one gives way to another
        if failure != nil || away || list?.isEmpty == true {
            TVSaid {
                if away {
                    Text(PlaylistWords.offlineList)
                } else if let failure {
                    TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, retry: true), saying: PlaylistWords.listFailed)
                } else {
                    Text(PlaylistWords.playlistsEmpty)
                }
                HStack(spacing: TVLook.lineGap) {
                    tryAgain
                    if failure != nil || away { TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() } }
                }
                .padding(.leading, -TVLook.wordSide)
            }
        }
        if let list, !list.isEmpty {
            groups(PlaylistRules.groups(list))
        } else if list == nil, failure == nil, !away {
            TVWaiting()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: the playlists

    /// Each group leads the remote by itself: one with a single playlist is found from anywhere over it.
    private func groups(_ groups: PlaylistGroups) -> some View {
        let shown = PlaylistGroup.allCases.filter { !groups[$0].isEmpty }
        return TVTiles {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(shown, id: \.self) { (group: PlaylistGroup) in
                    if shown.count > 1 { TVHeading(words: TVWords.heading(group).titled) }
                    TVAcross {
                        ForEach(groups[group]) { (playlist: Playlist) in tile(playlist) }
                    }
                    .focusSection()
                }
            }
        }
    }

    /// Its picture as Navidrome has it: the playlist's own, else the mosaic of its covers.
    private func tile(_ playlist: Playlist) -> some View {
        TVHoldButton(thing: TVThing(kind: .playlist(playlist))) { navigation.open(.playlist(PlaylistRoute(playlist))) } face: {
            TVTile(title: playlist.name, line: PlaylistRules.songCount(playlist.songCount), cover: playlist.coverArt,
                   side: TVLook.tile, mark: TVPlaylistPage.mark)
        }
        .focused($among)
    }

    private func hold() { navigation.heldPlaylists = drawn }

    /// The list asked for again - or, while deadwax can't be reached, whether it is back. What comes is drawn, the remote being
    /// on this.
    private var tryAgain: some View {
        TVWord(words: PlaylistWords.tryAgain.titled) {
            navigation.heldPlaylists = nil
            guard reachability.online else {
                reachability.tryNow()
                return
            }
            Task { await ask() }
        }
    }
}
