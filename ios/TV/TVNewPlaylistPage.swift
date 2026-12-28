import DeadwaxCore
import SwiftUI

/// What New Playlist's page is open for: the songs that go in it, kept here from the moment the choices close, or none from
/// Playlists. Each opening is one of its own.
struct TVMaking: Hashable {
    private let id = UUID()
    let pick: PlaylistPick?

    static func == (one: TVMaking, other: TVMaking) -> Bool { one.id == other.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// New Playlist: a name, Create and Cancel. One page for both ways to it, over the phone's own writes (PlaylistPickerModel's with
/// songs, PlaylistsModel's with none); when it may be made is Core's (TVNewPlaylist).
///
/// A page, and not a form among the choices of what is held: tvOS types on a keyboard over the whole screen, and those close as the
/// row under them goes.
struct TVNewPlaylistPage: View {
    let making: TVMaking

    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @State private var form = TVNewPlaylist()
    /// Why the last Create wasn't taken.
    @State private var failure: (any Error)?
    @FocusState private var on: Stop?

    private enum Stop { case name, create, cancel }

    private static var now: Double { ProcessInfo.processInfo.systemUptime }

    var body: some View {
        VStack(spacing: 0) {
            Text(PlaylistWords.newPlaylistTitle.titled)
                .font(TVType.text(.sign, .bold))
                .foregroundStyle(DWPalette.text)
                .frame(height: TVLook.signTitle)
                .accessibilityAddTraits(.isHeader)
            if let pick = making.pick {
                Text(PlaylistRules.pickLine(pick))
                    .font(TVType.text(.body))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(1)
                    .frame(height: TVLook.signLede)
            }
            Text(PlaylistWords.nameField)
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: TVLook.label)
                .accessibilityHidden(true)
                .padding(.top, TVLook.signFirst)
                .padding(.bottom, TVLook.labelBelow)
            TextField(PlaylistWords.nameField, text: Binding(get: { form.name }, set: { form.type($0) }), prompt: Text(verbatim: ""))
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($on, equals: .name)
                // to Create, which makes nothing until it is pressed: one made can't be taken out again here
                .onSubmit { on = .create }
                .textFieldStyle(.plain)
                .modifier(TVField(on: on == .name))
            said
            TVButton(words: (form.creating ? PlaylistWords.creating : PlaylistWords.create).titled, filled: true, wide: true,
                     ready: form.creating || form.ready(online: reachability.online, busy: playlists.writes.busy)) { create() }
                .focused($on, equals: .create)
            TVButton(words: PlaylistWords.cancel.titled, wide: true) { navigation.leave(making) }
                .focused($on, equals: .cancel)
                .padding(.top, TVLook.signNext)
        }
        .frame(width: TVLook.signIn)
        .padding(.top, TVLook.signAbove)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .defaultFocus($on, .name)
        .task { on = .name }
        .onChange(of: on) { _, now in if now == .create { form.reached(at: Self.now) } }
    }

    /// Under the field: why it wasn't made, else that deadwax is out of reach, which Reachability has said to VoiceOver. A line's room
    /// is kept for it, so Create stays where the remote is.
    private var said: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let failure {
                TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail))
                    .foregroundStyle(DWPalette.redChipText)
            } else if let away = DownloadWords.banner(reachability.reach, device: Platform.device)?.line {
                Text(away)
                    .foregroundStyle(DWPalette.t2)
            }
        }
        .font(TVType.text(.line))
        .frame(maxWidth: .infinity, minHeight: TVLook.label, alignment: .leading)
        .padding(.vertical, TVLook.signNote)
    }

    /// Made by the phone's writes, which leaving the page doesn't call off. With songs it goes back to where they were and the player
    /// says so; with none the playlist's own page takes this one's place, or the player says so if it had been left.
    private func create() {
        guard let name = form.send(online: reachability.online, busy: playlists.writes.busy, at: Self.now) else { return }
        failure = nil
        Task { @MainActor in
            do {
                if let pick = making.pick {
                    let model = PlaylistPickerModel(flow: PlaylistPickerFlow(pick: pick))
                    try await model.make(name: name, playlists: playlists, player: player)
                    if model.finished { navigation.leave(making) }
                } else {
                    let made = try await playlists.create(name: name, songIDs: [], picker: false).playlist
                    if !navigation.leave(making, for: PlaylistRoute(made)) { player.say(PlaylistWords.made(made.name)) }
                }
            } catch is PlaylistsModel.Superseded {
                // somebody else is signed in, and this page went with whoever was
            } catch {
                failure = error
            }
            form.answered()
        }
    }
}
