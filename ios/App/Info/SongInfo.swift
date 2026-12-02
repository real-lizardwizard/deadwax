import DeadwaxCore
import SwiftUI

/// (Credits, slice C2 - notes/ios.md "Credits on Info, slice C2 (27 Nov)") A song Info shows that need not be the one
/// playing: a song of an album page, with its album - from the row's ••• "Song info" (QueueMenuRequest.songInfo), on the
/// phone in a sheet (SongInfoSheet), on the Mac in the side panel while the row is selected (MacSelection's `.song`).
/// Info reads it as the queue's entry it would be (`entry`: the album filling in what the song leaves out, as a play of
/// it would), so About's facts are the ones a playing song's are - but Sound only its Format (how it would be sent is
/// the queue's to decide), no EQ, no Debug, and no Go to album: the album is the page it was opened from.
struct InfoSong: Hashable, Identifiable {
    let song: Song
    let album: Album

    var id: String { song.id }

    /// The song as the queue would hold it, under a key no entry has.
    var entry: QueueEntry {
        QueueEntry(key: -1, track: QueueTrack(song: song, albumId: album.id, albumName: album.name ?? "",
                                              albumArtist: album.artist, albumCoverArt: album.coverArt))
    }

    static func == (a: InfoSong, b: InfoSong) -> Bool { a.song == b.song && a.album == b.album }

    func hash(into hasher: inout Hasher) {
        hasher.combine(song.id)
        hasher.combine(album.id)
    }
}

/// Info for a song of an album page, on the phone: a sheet over the tabs with Info's own page - its bar titled Info, its
/// Done (`songInfoBar`, put on the page inside Info's own stack) - as Album info's sheet is (AlbumInfoSheet). (C2's
/// review) On the panel's ground, under the page and its bar alike, as Now Playing's sheet presents Info.
struct SongInfoSheet: View {
    let about: InfoSong

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        InfoView(about: about, done: { dismiss() })
            .presentationBackground(DWPalette.panel)
    }
}

extension View {
    /// The song's sheet's bar: titled Info, inline, its Done - the sheet's alone (the dock's Info has no bar, no title
    /// and no Done: Escape is the panel's).
    func songInfoBar(_ done: @escaping () -> Void) -> some View {
        modifier(SongInfoBar(done: done))
    }
}

private struct SongInfoBar: ViewModifier {
    let done: () -> Void

    func body(content: Content) -> some View {
        content
            .navigationTitle(InfoWords.title.titled)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(InfoWords.done.titled) { done() }
                        .escapeCloses()
                }
            }
    }
}
