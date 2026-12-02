import DeadwaxCore
import SwiftUI

/// One AutoEq profile's page (eq.md 3.7), pushed from the picker, the suggestion or another measurement's page, and
/// bound to the output it was opened for (3.2): "Use for James's AirPods Pro" does what it says, whatever connects
/// while you read - and a line at its top says when that output isn't connected.
///
/// - **The curve of the correction alone** (Core's `EQDrawing.profile`: at 48 kHz, its own automatic preamp, no tone),
///   then who measured it and on what, and "10 filters, preamp -6.0 dB" - the file's own preamp.
/// - **Use for …**: a full-width prominent button. Using copies the profile's text and filters into the output's
///   setting as its correction (crossfaded), turns the EQ on if it was Off ("EQ on"), and goes back to the EQ page.
///   Once used: "Used for …", disabled, with a checkmark.
/// - **Other measurements** of the same headphone, each its own page; the footer's credit and "AutoEq on GitHub".
/// - Loading, a failure in a listener's words with Try again - a 404's own sentence and no button (3.17) - and a file
///   the reader refuses: "deadwax couldn't read this correction.", the reader's words under it for an admin.
///
/// **Drawn** (the panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)"): flat
/// on the phone - the curve on the page, its notes and R1c's groups (PhoneGroup) under the system's bar; on the Mac
/// under `‹` and the page it was pushed from - `‹ Correction` from the picker (`.eqDockBack`) - and the profile's name
/// (EQPageTitle), the curve in its well and the dock's groups. Use for
/// … is the purple button (DWButtonStyle's `.pri`) across the page.
struct EQProfileScreen: View {
    let page: AutoEqPage

    @Environment(EQModel.self) private var eq
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The sheet's stack, over Now Playing - none on You's.
    @Environment(EQSheetStack.self) private var sheetStack: EQSheetStack?

    @State private var loaded: Loaded?
    @State private var failed: (any Error)?
    /// Try again's count: the profile asked for afresh.
    @State private var attempt = 0

    /// The profile as deadwax sent it, and as the reader read it.
    private struct Loaded {
        let profile: AutoEqProfile
        let reading: Result<EQCorrection, APORefusal>
    }

    var body: some View {
        let output = eq.output(page.output)
        let setting = eq.setting(output)
        let gone = EQScreenRules.goneLine(.pushed(page.output, route: eq.route.key), name: output.name)
        EQPageScroll {
            EQPageTitle(words: page.name)
            if let gone {
                EQPageNote(gone)
            }
            VStack(alignment: .leading, spacing: CGFloat(PhoneLook.groupEnds) * 3) {
                content(output)
                EQPageNote(EQWords.Profile.measured(source: page.shown.source, rig: page.shown.rig, form: page.shown.form))
                if let loaded, case .success(let correction) = loaded.reading {
                    EQPageNote(EQWords.Profile.summary(filters: correction.filters.count, preamp: correction.preamp.all))
                }
            }
            .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupEnds) * 6)
            if let loaded, case .success(let correction) = loaded.reading {
                useButton(correction, output: output, used: setting.uses(loaded.profile.id))
                    .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupAbove))
            }
            if !page.others.isEmpty {
                EQPageGroup(legend: EQWords.Profile.others) {
                    ForEach(page.others, id: \.id) { other in
                        EQLink(route: .profile(page.showing(other))) {
                            EQGoRow(name: EQWords.Profile.other(source: other.source, form: other.form))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            VStack(alignment: .leading, spacing: CGFloat(PhoneLook.goGap)) {
                EQPageNote(EQWords.Profile.footer)
                if let address = URL(string: EQWords.Profile.gitHubAddress) {
                    Link(EQWords.Profile.gitHub.titled, destination: address)
                        .font(EQPageLook.note)
                        .foregroundStyle(DWPalette.acc)
                        .padding(.horizontal, Platform.mac ? 0 : CGFloat(PhoneLook.legendSide))
                }
            }
            .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupAbove))
        }
        .navigationTitle(page.name)
        .navigationBarTitleDisplayMode(.inline)
        .eqDoneButton()
        .eqDockBack(.profile(page))
        .task(id: attempt) {
            await load()
        }
    }

    /// The page's top: the curve - in its well on the Mac, on the page on the phone - the reader's refusal, a failure,
    /// or loading.
    @ViewBuilder
    private func content(_ output: EQOutput) -> some View {
        if let loaded {
            switch loaded.reading {
            case .success(let correction):
                EQCurveView(drawing: EQDrawing.profile(correction, for: output, in: eq.settings), name: page.name,
                            animated: false, well: true)
                    .eqCurveWell()
            case .failure(let refusal):
                VStack(alignment: .leading, spacing: 6) {
                    Text(EQWords.Profile.notRead)
                        .font(EQPageLook.words)
                        .foregroundStyle(DWPalette.redChipText)
                        .fixedSize(horizontal: false, vertical: true)
                    if server.access.seesDetail {
                        Text(refusal.text)
                            .font(EQPageLook.readout)
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
            }
        } else if let failed {
            VStack(alignment: .leading, spacing: CGFloat(PhoneLook.goGap)) {
                ErrorNote(failed, gone: EQWords.Profile.gone, retry: true)
                // a measurement AutoEq no longer has won't come back by asking again
                if ErrorWords.kind(of: failed) != .notFound {
                    Button(EQWords.Picker.tryAgain.titled) { attempt += 1 }
                        .buttonStyle(DWButtonStyle(size: .small))
                }
            }
        } else {
            HStack {
                Spacer()
                ProgressView()
                Spacer()
            }
            .frame(height: EQCurveView.height)
        }
    }

    /// "Use for James's AirPods Pro" - or, once used, "Used for …", faded, with a checkmark: the purple button across
    /// the page, its words three lines at most at the accessibility sizes.
    private func useButton(_ correction: EQCorrection, output: EQOutput, used: Bool) -> some View {
        Button {
            use(correction, for: output)
        } label: {
            Group {
                if used {
                    Label(TitleCase.named(output.name) { EQWords.Profile.used($0) }, systemImage: "checkmark")
                } else {
                    Text(TitleCase.named(output.name) { EQWords.Profile.use($0) })
                }
            }
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.center)
        }
        .buttonStyle(DWButtonStyle(kind: .pri, fills: true))
        .disabled(used)
    }

    // MARK: acting

    /// The profile made this output's correction - the EQ on with it - and back to the EQ page, on whichever stack.
    private func use(_ correction: EQCorrection, for output: EQOutput) {
        eq.use(correction, for: output)
        if let sheetStack {
            sheetStack.backToPage()
        } else {
            navigation.backToEQPage()
        }
    }

    /// The profile asked for, and read as an import would read it (Core's `AutoEqProfile.correction()`).
    private func load() async {
        guard loaded == nil, let client = server.client else { return }
        failed = nil
        do {
            let profile = try await client.autoEqProfile(id: page.shown.id)
            guard !Task.isCancelled else { return }
            loaded = Loaded(profile: profile, reading: profile.correction(Platform.device))
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            // a 404 in deadwax's words is the measurement gone; FastAPI's own, a deadwax older than its AutoEq routes
            failed = AutoEqAsk.failure(error)
        }
    }
}
