import AVFAudio
import DeadwaxCore
import SwiftUI

/// Settings (T1): T0's rows on their own tab, plain until T5 draws it - who is signed in and where, Change Address, Sign
/// Out, and the Debug line at the foot. The words are the phone's Settings'.
struct TVSettings: View {
    @Environment(ServerModel.self) private var server

    var body: some View {
        let lines = YouLines(me: server.me, failure: server.meFailure, asking: server.askingMe, access: server.access)
        let row = server.signOutRow
        VStack(alignment: .leading, spacing: 0) {
            if lines.account {
                fact(SettingsWords.signedInAs.titled, lines.name)
            } else {
                fact(YouWords.logins, lines.identity ?? YouWords.asking)
            }
            fact(YouWords.server, server.address?.description ?? "")
            TVSettingsButton(words: YouWords.changeAddress.titled) { server.changeAddress() }
            if lines.account {
                TVSettingsButton(words: row.label.titled, red: true) { Task { await server.signOut() } }
                Text(row.problem ?? SignOutRow.footnote(user: lines.name))
                    .font(TVType.text(.small))
                    .foregroundStyle(row.problem == nil ? DWPalette.t2 : DWPalette.redChipText)
                    .padding(.horizontal, TVLook.rowSide)
                    .padding(.top, TVLook.rowSide)
            }
            Spacer(minLength: TVLook.rowSide)
            TVDebugLine()
                .padding(.horizontal, TVLook.rowSide)
        }
        .frame(maxWidth: TVMeasure.column, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, TVLook.side)
        .padding(.top, TVLook.gridRow)
        .padding(.bottom, TVLook.foot)
        // the screen's width of it: a press down from the bar's far end finds what is at the left
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusSection()
        .onChange(of: row.problem) { _, problem in
            if let problem { Notice.announce(problem) }
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        TVRow {
            Text(label)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

private struct TVSettingsButton: View {
    let words: String
    var red = false
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            TVRow {
                Text(words)
                    .foregroundStyle(red ? DWPalette.redChipText : DWPalette.acc)
            }
        }
        .buttonStyle(TVPlainStyle())
    }
}

/// The Debug line (T0, DebugWords.tvLine): what the box says of its output - the rate and the buffer it gives the app - the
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
                .font(TVType.text(.small))
                .foregroundStyle(DWPalette.t3)
        }
    }

    private static func info(_ key: String) -> String? { Bundle.main.object(forInfoDictionaryKey: key) as? String }
}
