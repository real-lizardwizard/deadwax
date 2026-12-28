import DeadwaxCore
import Foundation
import Observation

/// The picker's state, one per opening - Core's PlaylistPickerFlow: what it adds, New playlist…'s name, the question, why
/// the last add was refused. The write out is PlaylistsModel's (`writes`), shared by every opening. Its writes run in
/// tasks of their own, which the sheet closing never calls off - `shown` says whether what they answer is drawn here or
/// said in the app's notice.
@MainActor
@Observable
final class PlaylistPickerModel {
    private(set) var flow: PlaylistPickerFlow
    /// What New playlist… is sent as (PlaylistsModel.create): this opening, or the page it is asked from.
    private let form: UUID

    /// (U3a) An opening where its request's flow stands - on its list, with New playlist's name open, or on a question.
    init(flow: PlaylistPickerFlow, form: UUID = UUID()) {
        self.flow = flow
        self.form = form
    }

    var pick: PlaylistPick { flow.pick }
    /// New playlist…'s name, open in place of its row.
    var making: Bool {
        get { flow.making }
        set { flow.making = newValue }
    }
    /// Some of the songs are in the playlist already: the question, in place of the list.
    var question: PlaylistPickerFlow.Asked? { flow.question }
    /// The last add was refused: why, under the head.
    var failure: (any Error)? { flow.failure }
    /// Done: the sheet closes.
    var finished: Bool { flow.finished }
    /// The sheet is up: an answer is drawn here, else said in the notice.
    var shown: Bool {
        get { flow.shown }
        set { flow.shown = newValue }
    }

    /// The question's Cancel: back to the list.
    func back() { flow.back() }

    /// The songs added to `playlist` - `mode` `.ask` from the list, the question's choice from it. Nothing while the
    /// picker's write is out, from this opening or another.
    func add(to playlist: Playlist, mode: PlaylistDuplicates, playlists: PlaylistsModel, player: PlayerModel, admin: Bool) {
        guard !playlists.writes.busy, !flow.pick.songs.isEmpty else { return }
        flow.sending()
        let ids = flow.pick.ids
        Task { @MainActor in
            do {
                let answer = try await playlists.add(ids, to: playlist.id, duplicates: mode)
                said(flow.answered(answer, mode: mode, to: playlist), playlists: playlists, player: player)
            } catch is PlaylistsModel.Superseded {
                return
            } catch {
                said(flow.failed(error, to: playlist, admin: admin), playlists: playlists, player: player)
            }
        }
    }

    /// New playlist… with the songs: made, said, and the sheet closed - or thrown, for the name's form to say why; said
    /// here when that form has closed.
    func make(name: String, playlists: PlaylistsModel, player: PlayerModel, admin: Bool) async throws {
        guard !playlists.writes.busy else { return }
        flow.creating()
        do {
            let made = try await playlists.create(name: name, songIDs: flow.pick.ids, picker: true, form: form)
            said(flow.made(made), playlists: playlists, player: player)
        } catch is PlaylistsModel.Superseded {
            return
        } catch {
            guard let words = flow.notMade(name, error, admin: admin) else { throw error }
            said(words, playlists: playlists, player: player)
        }
    }

    /// What the flow says beyond the sheet: a playlist gone, the notice, VoiceOver.
    private func said(_ said: PlaylistPickerFlow.Said, playlists: PlaylistsModel, player: PlayerModel) {
        if let gone = said.gone { playlists.gone(gone) }
        if let notice = said.notice { player.say(notice) }
        if let announce = said.announce { Notice.announce(announce) }
    }
}
