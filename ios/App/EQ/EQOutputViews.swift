import DeadwaxCore
import SwiftUI

// The outputs as the EQ's pages draw them (eq.md 3.2, 3.12). Named EQOutputViews, not the spec's EQOutputs.swift:
// Core already has an EQOutputs, and one name for two things in two modules is a trap for whoever reads either.

/// A row of Other outputs (3.12), the phone's (R3b): a row of its group (PhoneGo) - the output's symbol in the third
/// colour, its name at the row's 16, its short setting ("Off", "Bass Boost") in the second colour and the chevron at
/// its end - one element. (The panel review's R17) The phone's alone now: the Mac's Other outputs are its EQ header's
/// pop-up, so the Mac's half (a Settings row) went, and `phone` stays as the phone's page passes it.
struct EQOtherOutputRow: View {
    let output: EQOutput
    let short: String
    var phone = false

    var body: some View {
        PhoneGo {
            Image(systemName: output.symbol)
                .foregroundStyle(DWPalette.t3)
                .accessibilityHidden(true)
            Text(output.name)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(short)
                .font(Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.t2)
            PhoneChevron()
        }
    }
}

/// (R3b) The output at the top of the phone's EQ page (iEQ's `.btn` across the page): "Output" in the second colour, the
/// page's output's name - and "Not connected" after it, for one that isn't - and a caret, (R1c) in the accent with no
/// face, 44 tall at least; under it AirPlay's own button (AVRoutePickerView, its glyph clear), so a tap there is
/// AirPlay's - the system's output picker - as Now Playing's output column is (OutputItem). It is drawn only:
/// VoiceOver reaches AirPlay's button, which (R3b's review) says the page's output as the old header did - "James's
/// AirPods Pro", "Connected now" or "Not connected" - and, as its hint, that a double tap opens AirPlay and where the
/// music plays now. The name crossfades when the page follows the route.
struct EQOutputButton: View {
    let output: EQOutput
    let connected: Bool
    /// Where the music plays now (the route's name), said in AirPlay's button's hint.
    let playsTo: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// What VoiceOver says of it: the page's output, whether it's connected, and AirPlay's double tap.
    private var said: AirPlaySaid {
        AirPlaySaid(label: output.name, value: connected ? EQWords.Screen.connected : EQWords.Screen.notConnected,
                    hint: EQWords.Screen.outputHint(playsTo: playsTo))
    }

    var body: some View {
        HStack(spacing: CGFloat(PhoneLook.goGap)) {
            Text(EQWords.Screen.output)
                .foregroundStyle(DWPalette.t2)
            // (R1c - notes/ios.md "The redesign, slice R1c: the phone is flat (2026-11-25)") a flat button's: the
            // output's name and the caret in the accent, no face (`.dw.ph .btn`)
            Text(connected ? output.name : output.name + " · " + EQWords.Screen.notConnected)
                .foregroundStyle(DWPalette.acc)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: output.key)
            DWCaret(colour: DWPalette.acc)
        }
        .font(Typeface.Look.text(.button).weight(.medium))
        .padding(.horizontal, CGFloat(DWLook.here.buttonPadding))
        .padding(.vertical, typeSize.isAccessibilitySize ? CGFloat(PhoneLook.groupEnds) * 3 : 0)
        .frame(maxWidth: .infinity)
        .lookHeight(DWLook.here.target)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .background {
            AirPlayButton(glyph: false, playsTo: playsTo, said: said)
        }
    }
}
