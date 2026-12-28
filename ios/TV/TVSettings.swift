import AVFAudio
import DeadwaxCore
import SwiftUI

/// Settings (T5, tvSettings.dc.html): who is signed in and where, how songs sound, and what this is - rows at the left, and at
/// the right what the row under the remote is. Every row is a stop, so a fact's words can be read; Select does something on
/// four of them. Nothing of deadwax's is managed from here, and nothing is asked just to fill a row.
struct TVSettings: View {
    @Environment(ServerModel.self) private var server
    @Environment(PlayerModel.self) private var player
    @Environment(TVTopShelf.self) private var shelf
    @Environment(AppNavigation.self) private var navigation
    @FocusState private var on: TVSettingsLines.Row?

    var body: some View {
        let you = YouLines(me: server.me, failure: server.meFailure, asking: server.askingMe, access: server.access)
        let lines = TVSettingsLines(me: server.me, you: you, homeScreen: shelf.shown, signOut: server.signOutRow,
                                    normalization: player.normalization, app: Self.app)
        HStack(alignment: .top, spacing: TVLook.settingsGap) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(TVSettingsLines.Group.allCases, id: \.self) { (group: TVSettingsLines.Group) in
                    TVGroup(words: group.title)
                    ForEach(lines.rows(group), id: \.self) { (row: TVSettingsLines.Row) in
                        stop(row, lines.line(row), letter: you.avatar)
                    }
                }
            }
            .frame(width: TVLook.settings)
            Group {
                if navigation.signingOut {
                    TVSignOutAsk(user: you.name, yes: signOut, no: backToRow)
                } else if let on {
                    TVSettingsSays(row: on, line: lines.line(on), problem: problem(on, failed: you.failed))
                }
            }
            .padding(.top, TVLook.saysAbove)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, TVLook.side)
        .padding(.top, TVLook.settingsAbove)
        // the screen's width of it: a press down from the bar's far end finds what is at the left
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .focusSection()
        // back among the rows, the question is let go of unanswered
        .onChange(of: on) { _, now in if now != nil { navigation.signingOut = false } }
        .onChange(of: server.signOutRow.problem) { _, problem in
            if let problem { Notice.announce(problem) }
        }
    }

    // MARK: a row

    @ViewBuilder private func stop(_ row: TVSettingsLines.Row, _ line: TVSettingsLines.Line, letter: String) -> some View {
        let face = TVSettingsFace(row: row, line: line, letter: letter, address: server.address?.description ?? "")
        Group {
            if row.presses {
                Button { press(row) } label: { face }
                    .buttonStyle(TVPlainStyle())
            } else {
                face.focusable()
            }
        }
        .focused($on, equals: row)
        .accessibilityHint(line.says.joined(separator: " "))
    }

    private func press(_ row: TVSettingsLines.Row) {
        switch row {
        case .address: server.changeAddress()
        case .homeScreen:
            shelf.show(!shelf.shown)
            Notice.announce(shelf.shown ? TVWords.on : TVWords.off)
        case .signOut: if !server.signOutRow.busy { navigation.signingOut = true }
        case .normalization:
            player.normalization = TVSettingsLines.after(player.normalization)
            Notice.announce(player.normalization.label)
        case .person, .gapless, .eq, .app, .server, .output: break
        }
    }

    /// Why a row's own business failed: signing out, or asking deadwax who this is, which is where its version comes from.
    private func problem(_ row: TVSettingsLines.Row, failed: Bool) -> TVSettingsProblem? {
        if row == .signOut, let said = server.signOutRow.problem { return TVSettingsProblem(said: said, detail: nil) }
        if row == .server, failed, let failure = server.meFailure {
            let line = ErrorWords.of(failure, admin: server.access.seesDetail)
            return TVSettingsProblem(said: line.said, detail: line.detail)
        }
        return nil
    }

    // MARK: Sign Out

    private func signOut() {
        backToRow()
        Task { await server.signOut() }
    }

    private func backToRow() {
        navigation.signingOut = false
        on = .signOut
    }

    private static let app = YouWords.app(version: info("CFBundleShortVersionString"), build: info("CFBundleVersion"))
    private static func info(_ key: String) -> String? { Bundle.main.object(forInfoDictionaryKey: key) as? String }
}

private struct TVSettingsProblem {
    let said: String
    let detail: String?
}

private struct TVSettingsFace: View {
    let row: TVSettingsLines.Row
    let line: TVSettingsLines.Line
    let letter: String
    let address: String
    @Environment(\.isFocused) private var focused

    var body: some View {
        TVRow(tall: row == .person) {
            if row == .person {
                Text(letter)
                    .font(TVType.text(.line, .semibold))
                    .foregroundStyle(DWPalette.text)
                    .frame(width: TVLook.rowCover, height: TVLook.rowCover)
                    .background(Palette.avatar, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(line.label)
                        .foregroundStyle(focused ? DWPalette.text : DWPalette.head)
                    Text(address)
                        .font(TVType.mono(.small))
                        .foregroundStyle(quiet)
                        .truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(line.label.titled)
                    .foregroundStyle(focused ? DWPalette.text : opens ? DWPalette.acc : DWPalette.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            value
                .foregroundStyle(quiet)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// A way to somewhere else, where Normalization is a choice changed where it is.
    private var opens: Bool { row == .address || row == .signOut }
    private var quiet: Color { focused ? DWPalette.selt : DWPalette.t2 }

    @ViewBuilder private var value: some View {
        switch row {
        case .app, .server: Text(line.value).font(TVType.mono(.line))
        case .output: TVOutput { (rate: Double, _) in Text(TVWords.output(rate)).font(TVType.mono(.line)) }
        default: if !line.value.isEmpty { Text(line.value.titled).font(TVType.text(.line)) }
        }
    }
}

/// What the row under the remote is. Sound Out's has the facts of T0's Debug line: what a song that won't play is told by.
private struct TVSettingsSays: View {
    let row: TVSettingsLines.Row
    let line: TVSettingsLines.Line
    let problem: TVSettingsProblem?
    @Environment(PlayerModel.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: TVLook.saysGap) {
            Text(row == .person ? line.label : line.label.titled)
                .font(TVType.text(.said, .semibold))
                .foregroundStyle(DWPalette.text)
            if let problem {
                Text(problem.said)
                    .font(TVType.text(.tile))
                    .foregroundStyle(DWPalette.redChipText)
                if let detail = problem.detail { TVWhoever(words: detail) }
            }
            ForEach(Array(line.says.enumerated()), id: \.offset) { (index: Int, words: String) in
                Text(words)
                    .font(TVType.text(index == 0 ? .tile : .line))
                    .foregroundStyle(index == 0 ? DWPalette.t2 : DWPalette.t3)
            }
            if row == .output {
                TVOutput { (rate: Double, buffer: Double) in
                    let facts = TVWords.outputFacts(rate: rate, buffer: buffer, song: player.readout, failure: player.lastFailure)
                    VStack(alignment: .leading, spacing: TVLook.saysGap) {
                        ForEach(Array(facts.enumerated()), id: \.offset) { (_, words: String) in Text(words) }
                    }
                    .font(TVType.text(.line))
                    .foregroundStyle(DWPalette.t3)
                }
            }
        }
        // a stop's words are its hint already
        .accessibilityHidden(row != .output && problem == nil)
    }
}

/// The rate and the buffer tvOS gives the app, read again each second: a rate moves with the output, and no notification says
/// a buffer did.
private struct TVOutput<Content: View>: View {
    @ViewBuilder let content: (_ rate: Double, _ buffer: Double) -> Content

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let session = AVAudioSession.sharedInstance()
            content(session.sampleRate, session.ioBufferDuration)
        }
    }
}

/// Sign Out's question, in the words' place: what it does, and the remote on Cancel.
private struct TVSignOutAsk: View {
    let user: String
    let yes: () -> Void
    let no: () -> Void
    @FocusState private var cancel: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: TVLook.saysGap) {
            Text(TVWords.signOutAsks.titled)
                .font(TVType.text(.said, .semibold))
                .foregroundStyle(DWPalette.text)
            Text(SignOutRow.footnote(user: user))
                .font(TVType.text(.tile))
                .foregroundStyle(DWPalette.t2)
            HStack(spacing: TVLook.buttonGap) {
                // Cancel nearest the rows: a move left from it is out of the question, never onto Sign Out
                TVButton(words: TVWords.cancel.titled, press: no)
                    .focused($cancel)
                TVButton(words: SignOutRow().label.titled, press: yes)
            }
        }
        .onExitCommand(perform: no)
        .task { cancel = true }
        .onAppear { Notice.announce("\(TVWords.signOutAsks) \(SignOutRow.footnote(user: user))") }
    }
}
