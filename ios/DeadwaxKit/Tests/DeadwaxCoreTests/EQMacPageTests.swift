import Foundation
import Testing
@testable import DeadwaxCore

/// (The panel review's R17) The Mac's EQ page: its Correction button's words, headphones found and anything else's
/// correction chosen - in the picker either way; (R17's review) a filter's row's numbers, the ear before the width; the
/// name sheet's size; and the page a dock's `‹` goes back to.
@Suite struct EQMacPageTests {
    /// Each port's words, written out - never worked out from `isHeadphones`, which a change there would carry along.
    static let finds: [EQPort: String] = [
        .builtInSpeaker: "Choose a correction…",
        .headphones: "Find your headphones…",
        .bluetoothA2DP: "Find your headphones…",
        .bluetoothLE: "Find your headphones…",
        .usbAudio: "Find your headphones…",
        .carAudio: "Choose a correction…",
        .airPlay: "Choose a correction…",
        .hdmi: "Choose a correction…",
        .lineOut: "Choose a correction…",
        .other: "Choose a correction…",
    ]

    @Test func headphonesAreFoundAnythingElseChosen() {
        #expect(Set(Self.finds.keys) == Set(EQPort.allCases), "every port has its words")
        for p in EQPort.allCases {
            let o = EQOutputs.output(EQRoutePort(port: p, portType: "", name: "x", uid: "1"), device: .iPhone)
            #expect(EQWords.Correction.find(o) == Self.finds[p], "\(p)")
        }
        #expect(EQWords.Correction.findHeadphones == EQWords.Picker.prompt + "…")
    }

    @Test func theMacsRowSaysTheEarBeforeTheWidth() {
        let a = EQWords.Advanced.self
        #expect(a.macDetail(EQFilter(kind: .peak, fc: 1000, gain: -3, width: .bandwidth(1), channel: .left))
                == "1000 Hz · -3.0 dB · Left · BW 1.0 oct")
        #expect(a.macDetail(EQFilter(kind: .lowShelf, written: "LS", fc: 80, gain: 4, width: .slope(12), corner: true,
                                     channel: .right)) == "80 Hz · +4.0 dB · Right · 12 dB/oct")
        //? both ears: no ear, as the phone's
        #expect(a.macDetail(EQFilter(kind: .highShelf, fc: 9000, gain: -2)) == "9000 Hz · -2.0 dB · S 0.9")
        #expect(a.macDetail(EQFilter(kind: .lowPass, fc: 18000, channel: .left)) == "18000 Hz · Left · Q 0.71")
        //? the phone's keeps the ear last
        #expect(a.detail(EQFilter(kind: .lowPass, fc: 18000, channel: .left)) == "18000 Hz · Q 0.71 · Left")
    }

    @Test func theNameSheetIsSmall() {
        #expect(EQMacPage.nameSheet == MacFrame.Size(width: 420, height: 180))
    }

    @Test func backGoesToThePageUnderIt() {
        #expect(EQMacPage.under("profile", in: ["correction", "profile"]) == "correction")
        #expect(EQMacPage.under("presets", in: ["output", "presets"]) == "output")
        //? the first page pushed: the EQ page at the root, which the caller names
        #expect(EQMacPage.under("correction", in: ["correction", "profile"]) == nil)
        #expect(EQMacPage.under("filter", in: ["presets"]) == nil)
        #expect(EQMacPage.under("presets", in: [String]()) == nil)
        //? the newest of two of the same
        #expect(EQMacPage.under("output", in: ["output", "presets", "output"]) == "presets")
    }
}
