import DeadwaxCore
import SwiftUI

/// Now Playing's Info (tvNowPlayingInfo.dc.html): the song's facts, and who played on it and wrote it, for the remote to go
/// down and read - Core's TVInfo, the phone's own words. It is here only while it is the pane on, so the song as Navidrome has
/// it now and its credits are asked for as it opens and for each song after, and never otherwise.
struct TVInfoPane: View {
    @FocusState.Binding var stop: TVNowStop?
    /// The stop the remote is on, or was as the screen went quiet.
    let last: TVNowStop
    let pressed: () -> Void
    /// Sends it to another, or once the screen is back.
    let leave: (TVNowStop) -> Void

    @Environment(PlayerModel.self) private var player
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var credits = CreditsModel()
    @State private var said: SongDetails?

    private struct Ask: Hashable {
        let song: String?
        let person: Int
        let online: Bool
    }

    private struct Stops: Equatable {
        let song: String?
        let ids: [String]
    }

    private var online: Bool { reachability.online && server.client != nil }

    var body: some View {
        let info = player.current.map(info(_:))
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let info {
                    group(info.song)
                    if let credits = info.credits { group(credits) }
                    if let note = info.note { fact(TVInfo.noteID) { TVFactFace(value: note) } }
                }
            }
        }
        // made afresh for each song: a new song's start at their top
        .id(player.current?.track.id)
        .focusSection()
        .task(id: Ask(song: player.current?.track.id, person: server.person, online: online)) { await ask() }
        // Written by goes as the credits come and say it themselves, from under the remote. Another song's are the page's to answer
        .onChange(of: Stops(song: player.current?.track.id, ids: info?.ids ?? [])) { was, now in
            guard case .fact(let id) = last, was.song == now.song else { return }
            let stays = info?.stays(id, was: was.ids)
            if stays != id { leave(stays.map(TVNowStop.fact) ?? .info) }
        }
    }

    private func info(_ entry: QueueEntry) -> TVInfo {
        let track = entry.track, song = player.song(for: entry)
        let album = track.albumId.flatMap { player.playedAlbum(id: $0) }.map(AboutAlbum.init(album:))
        let facts = AboutCard.facts(track: AboutTrack(entry: track), album: album, details: AboutDetails(song: said),
                                    size: song?.size, bitRate: song?.bitRate, now: ArtistTotals.now())
        return TVInfo(song ?? Song(queued: track), facts: facts, credits: credits.state(for: track.id, online: online))
    }

    /// Both at once, neither waiting for the other: what comes of a song the pane has left lands nowhere.
    private func ask() async {
        guard let track = player.current?.track else { return }
        async let details: Void = askDetails(track.id)
        await credits.show(songID: track.id, album: track.albumId, writes: track.albumId.flatMap { navigation.albumWrites[$0] } ?? 0,
                           person: server.person, client: server.client, online: online, rests: false)
        await details
    }

    /// The song as Navidrome has it now: a playlist's or a search's was queued without its writers. A failure leaves them out.
    private func askDetails(_ id: String) async {
        guard online, let client = server.client else { return }
        let song = try? await client.call(Routes.song, as: SongDetails.self, path: ["song_id": id])
        if !Task.isCancelled, let song { said = song }
    }

    @ViewBuilder private func group(_ group: TVInfo.Group) -> some View {
        TVGroup(words: group.title, height: TVLook.factGroup)
        ForEach(group.rows) { (row: TVInfo.Row) in
            fact(row.id) { TVFactFace(label: row.label, value: row.value) }
        }
    }

    private func fact(_ id: String, @ViewBuilder _ face: () -> TVFactFace) -> some View {
        // a press does nothing but keep the screen from going quiet, as on a line of lyrics that isn't synced
        Button { pressed() } label: { face() }
            .buttonStyle(TVPlainStyle())
            .focused($stop, equals: .fact(id))
            .accessibilityRemoveTraits(.isButton)
    }
}

/// One fact (`.t-fact`): what it is, and the fact - or the note alone, the row's width. Three lines of either at the most.
private struct TVFactFace: View {
    var label: String?
    let value: String
    @Environment(\.isFocused) private var focused

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: TVLook.factGap) {
            if let label {
                Text(label)
                    .foregroundStyle(focused ? DWPalette.text : DWPalette.t2)
                    .frame(width: TVLook.factLabel, alignment: .leading)
            }
            Text(value)
                .foregroundStyle(focused ? DWPalette.text : label == nil ? DWPalette.t2 : DWPalette.head)
        }
        .font(TVType.text(.tile))
        .lineLimit(3)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, TVLook.factWrap)
        .padding(.horizontal, TVLook.factSide)
        .frame(maxWidth: .infinity, minHeight: TVLook.fact, alignment: .leading)
        .overlay(alignment: .bottom) {
            if !focused { Rectangle().fill(DWPalette.rowRule).frame(height: 1) }
        }
        .tvFocus(.row)
    }
}
