import DeadwaxCore
import SwiftUI

/// The remote's Play/Pause, two ways to the one toggle: with this app in front the press comes to its views
/// (`onPlayPauseCommand`); from the Home Screen, Control Center, Siri or an iPhone's Remote it comes through the phone's
/// Now Playing controls (NowPlayingController's MPRemoteCommandCenter). Apple's own tvOS sample takes both, and its pages
/// don't say whether one press can reach an app twice - which would pause and play at once, as if nothing had happened.
///
/// On each page of the app (tvPage) and on the gates' screen (TVScreen), and never on one inside another: a pushed page is
/// a screen of its own to tvOS, and nothing says a press there reaches what is around the stack.
struct TVPlayPause: ViewModifier {
    @Environment(PlayerModel.self) private var player

    func body(content: Content) -> some View {
        content.onPlayPauseCommand { if player.hasQueue { player.toggle() } }
    }
}

/// The song playing's page, from the bar's right end - plain until T2 draws Now Playing: its cover, the song, its artist,
/// Play or Pause, and in full why a play failed. With no song (an engine that couldn't be made keeps no queue), why alone,
/// over a Play that does nothing: something for the remote to be on, so its Back is this page's.
struct TVPlayingPage: View {
    @Environment(PlayerModel.self) private var player

    var body: some View {
        let track = player.current?.track
        let said = player.errorLine ?? player.notice
        HStack(alignment: .top, spacing: TVLook.column - TVLook.side - TVLook.hero) {
            TVCover(id: track?.coverArt, side: TVLook.hero, pixels: CoverSize.hero)
            VStack(alignment: .leading, spacing: 0) {
                if let track {
                    Text(track.title)
                        .font(TVType.text(.title, .bold))
                        .foregroundStyle(DWPalette.text)
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                    Text(PlayerWords.byline(artist: track.artist, album: track.album))
                        .font(TVType.text(.brand))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(2)
                }
                if let said {
                    Text(said)
                        .font(TVType.text(.body))
                        .foregroundStyle(DWPalette.amberText)
                        .padding(.top, TVLook.rowSide)
                }
                TVButton(words: PlayerWords.playPause(playing: player.isPlaying), symbol: player.isPlaying ? "pause.fill" : "play.fill",
                         filled: true, ready: player.hasQueue) { player.toggle() }
                    .padding(.top, TVLook.playAbove)
            }
            .frame(width: TVLook.columnWidth, alignment: .leading)
        }
        .padding(.leading, TVLook.side)
        .padding(.top, TVLook.pageTop)
    }
}

/// The column beside a sign-in come over the app (T0): Play or Pause, the song playing, and its error or the player's notice
/// under it - or, with no song, the error alone. Nothing to say, no column.
struct TVPlaying: View {
    @Environment(PlayerModel.self) private var player

    var body: some View {
        let track = player.current?.track
        let said = player.errorLine ?? player.notice
        if track != nil || said != nil {
            VStack(alignment: .leading, spacing: 20) {
                if let track {
                    Button(PlayerWords.playPause(playing: player.isPlaying)) { player.toggle() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.title)
                        Text(PlayerWords.secondLine(error: said, artist: track.artist) ?? "")
                            .font(TVType.words(.caption1))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                } else if let said {
                    Text(said)
                }
            }
            .frame(width: TVMeasure.side, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .top)
            .focusSection()
        }
    }
}
