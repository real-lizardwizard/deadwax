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
