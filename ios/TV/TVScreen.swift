import AVFAudio
import DeadwaxCore
import SwiftUI

/// The Apple TV's one screen (T0): the launch's gates in the phone's order (RootView) - the sign-in, can't-reach, then
/// your albums - with the song playing in a column beside them and the Debug line under both. A session ended mid-use brings
/// the sign-in in place of the albums, and the music plays on. Plain: the system's own controls and focus, no look of its
/// own yet.
///
/// The remote's play/pause, two ways to the one toggle: with this app in front the press comes to its views
/// (`onPlayPauseCommand`); from the Home Screen, Control Center, Siri or an iPhone's Remote it comes through the phone's
/// Now Playing controls (NowPlayingController's MPRemoteCommandCenter). Apple's own tvOS sample takes both, and its pages
/// don't say whether one press can reach an app twice - which would pause and play at once, as if nothing had happened.
struct TVScreen: View {
    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(LibraryModel.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    /// The sign-in was up when the launch went to `.checking`: its own Check, so it stays up with what is typed, and why
    /// it was up stays said (RootView's own three).
    @State private var signInUp = false
    @State private var keptReason: String?
    @State private var keptWhy: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            // two columns, each a focus section the height of the screen: one move right from any album is Play or Pause
            HStack(alignment: .top, spacing: 60) {
                gate
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .focusSection()
                if server.launch == .ready { TVPlaying() }
            }
            TVDebugLine()
        }
        .onPlayPauseCommand { if player.hasQueue { player.toggle() } }
        .task { await server.start() }
        .onChange(of: server.launch, initial: true) { (_: ServerModel.Launch, launch: ServerModel.Launch) -> Void in
            switch launch {
            case .signedOut(let reason, let why):
                signInUp = true
                keptReason = reason
                keptWhy = why
            case .needsAddress:
                signInUp = true
                keptReason = nil
                keptWhy = nil
            case .checking: break
            case .unreachable, .ready:
                signInUp = false
                keptReason = nil
                keptWhy = nil
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                CoverCache.shared.forgetFailures()
                server.becameActive()
                player.becameActive()
                // left open for days: the list drawn here asked again if it is over a minute old, as the phone's Library
                // does as it comes into view - its other asks (Navidrome's status, New marks) are of things not shown here
                library.refreshIfOld(library.scope)
            case .background:
                player.movedToBackground()
            default:
                break
            }
        }
    }

    private var showsSignIn: Bool {
        switch server.launch {
        case .needsAddress, .signedOut: return true
        case .checking: return signInUp
        case .unreachable, .ready: return false
        }
    }

    private var signInReason: (reason: String?, why: String?) {
        switch server.launch {
        case .signedOut(let reason, let why): return (reason, why)
        case .checking: return (keptReason, keptWhy)
        case .needsAddress, .unreachable, .ready: return (nil, nil)
        }
    }

    /// The sign-in is one branch, through its own Check too: a branch for each of the launch's states would make it anew
    /// at each, with nothing typed.
    @ViewBuilder private var gate: some View {
        if showsSignIn {
            TVSignIn(reason: signInReason.reason, reasonWhy: signInReason.why)
        } else if case .unreachable(let failure) = server.launch {
            TVUnreachable(failure: failure)
        } else if server.launch == .ready {
            if let over = server.signInOver {
                TVSignIn(reason: over.reason, reasonWhy: over.why)
            } else {
                TVAlbums()
            }
        } else {
            TVWaiting()
        }
    }
}

struct TVWaiting: View {
    var body: some View {
        ProgressView()
            .accessibilityLabel(LibraryWords.loading)
    }
}

/// Can't reach deadwax at launch (the phone's UnreachableView): its sentence, Try Again, Change Address, and what failed
/// in the words of whoever set it up - in full, as a TV has nothing to fold it under.
struct TVUnreachable: View {
    let failure: APIFailure
    @Environment(ServerModel.self) private var server

    var body: some View {
        let lines = UnreachedLines(failure, access: server.me == nil ? nil : server.access)
        VStack(spacing: 30) {
            Text(lines.text)
                .font(TVType.words(.headline))
            HStack(spacing: 30) {
                Button(UnreachedLines.tryAgain.titled) { Task { await server.check() } }
                Button(UnreachedLines.changeAddress.titled) { server.changeAddress() }
            }
            if let detail = lines.detail {
                TVWhoever(words: detail)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: TVMeasure.column)
        .onAppear { Notice.announce(lines.text) }
    }
}

/// An error's own words, for whoever runs deadwax - drawn only where Core gave them (Access.seesDetail).
struct TVWhoever: View {
    let words: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(ErrorWords.forWhoever.titled)
            Text(words)
        }
        .font(TVType.words(.caption1))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.leading)
    }
}

/// The column beside the albums: Play or Pause, the song playing, and its error or the player's notice under it - or, with
/// no song (an engine that couldn't be made keeps no queue), the error alone. Nothing to say, no column.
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

/// T0's Debug line (DebugWords.tvLine): what the box says of its output - the rate and the buffer it gives the app - the
/// song's own rate beside it (the phone's Hi-res readout), and the app's version - then why a play last failed, in the
/// engine's own words (the phone's Debug, "Last failure"), kept until another person signs in. Read again each second: a
/// rate moves with the output, and no notification says a buffer did.
struct TVDebugLine: View {
    @Environment(PlayerModel.self) private var player

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let session = AVAudioSession.sharedInstance()
            let line = DebugWords.tvLine(outputRate: session.sampleRate, buffer: session.ioBufferDuration, song: player.readout,
                                         version: YouWords.app(version: Self.info("CFBundleShortVersionString"),
                                                               build: Self.info("CFBundleVersion")))
            Text([line, player.lastFailure].compactMap { $0 }.joined(separator: " \u{00B7} "))
                .font(TVType.words(.caption2))
                .foregroundStyle(.secondary)
        }
    }

    private static func info(_ key: String) -> String? { Bundle.main.object(forInfoDictionaryKey: key) as? String }
}

enum TVMeasure {
    /// The widest a column of words or fields is drawn, on a screen 1920 points across.
    static let column: CGFloat = 1100
    /// The song playing's column, beside the albums.
    static let side: CGFloat = 440
}
