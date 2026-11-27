import Foundation
import Testing
@testable import DeadwaxCore

/// (The panel review's R17) The Mac's EQ page's Correction button: headphones are found, anything else's correction is
/// chosen - in the picker either way.
@Suite struct EQMacPageTests {
    @Test func headphonesAreFoundAnythingElseChosen() {
        for p in EQPort.allCases {
            let o = EQOutputs.output(EQRoutePort(port: p, portType: "", name: "x", uid: "1"), device: .iPhone)
            #expect(EQWords.Correction.find(o) == (o.isHeadphones ? "Find your headphones…" : "Choose a correction…"),
                    "\(p)")
        }
        #expect(EQWords.Correction.findHeadphones == EQWords.Picker.prompt + "…")
    }
}
