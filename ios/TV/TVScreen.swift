import DeadwaxCore
import Observation
import SwiftUI

/// The Apple TV's root: the launch's gates in the phone's order (RootView) - the sign-in, can't-reach, then the app
/// (TVFrame). The gates are T0's plain screens until T5, with the Debug line under them; in the app it is Settings'. A
/// session ended mid-use brings the sign-in in place of the app, the song playing beside it, and the music plays on.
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
        // a stack, not a Group: a Group hands its modifiers to whichever branch is in it, and each change of branch would
        // start the launch again
        ZStack {
            if server.launch == .ready, server.signInOver == nil {
                TVFrame()
            } else {
                VStack(alignment: .leading, spacing: 30) {
                    // two columns, each a focus section the height of the screen: one move right is Play or Pause
                    HStack(alignment: .top, spacing: 60) {
                        gate
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .focusSection()
                        if server.launch == .ready { TVPlaying() }
                    }
                    TVDebugLine()
                }
                .modifier(TVPlayPause())
            }
        }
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
                // left open for days: a list over a minute old asked for again, the one drawn now and the other as it is
                // next shown - as the phone's Library does as it comes into view, whose other asks (Navidrome's status,
                // New marks) are of things not shown here
                AlbumScope.allCases.forEach(library.refreshIfOld)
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
        } else if server.launch == .ready, let over = server.signInOver {
            TVSignIn(reason: over.reason, reasonWhy: over.why)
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

enum TVMeasure {
    /// The widest a column of words or fields is drawn, on a screen 1920 points across.
    static let column: CGFloat = 1100
    /// The song playing's column, beside the sign-in.
    static let side: CGFloat = 440
}

/// What went wrong and what to do about it, in a listener's words - and the error's own under it for whoever runs deadwax.
struct TVProblem: View {
    let line: ErrorWords.Line
    /// What the page says of it, where it has a sentence of its own ("Couldn't list your playlists. ...").
    var saying: (String) -> String = { $0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(saying(line.said))
            if let detail = line.detail { TVWhoever(words: detail) }
        }
        .onAppear { Notice.announce(saying(line.said)) }
        .onChange(of: line) { _, new in Notice.announce(saying(new.said)) }
    }
}

/// Why a list couldn't be had, kept while it is asked for again: the models forget it as an ask begins, whoever begins it,
/// and with the words would go Try Again, from under the remote. Let go as the last of the asks on their way ends.
@MainActor
@Observable
final class TVHeld<List: Hashable> {
    private(set) var why: [List: any Error] = [:]
    @ObservationIgnored private var asks: [List: Int] = [:]

    func through(_ list: List, why now: (any Error)?, ask: @MainActor () async -> Void) async {
        if let now { why[list] = now }
        asks[list, default: 0] += 1
        await ask()
        asks[list, default: 1] -= 1
        if asks[list] == 0 { why[list] = nil }
    }
}

/// Words, and what to press about them, in a list's place or over it.
struct TVSaid<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .font(TVType.text(.line))
            .foregroundStyle(DWPalette.t2)
            .frame(maxWidth: TVMeasure.column, alignment: .leading)
            .padding(.horizontal, TVLook.side)
            .padding(.vertical, 12)
            // the screen's width of it, so a move from anywhere over or under it finds what is in it
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
    }
}
