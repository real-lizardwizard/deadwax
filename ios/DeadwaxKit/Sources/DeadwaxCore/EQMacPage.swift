import Foundation

// (The panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)") The words the
// Mac's EQ page draws that the phone's doesn't: its Correction row's button to the picker (Downloaded.dc.html's
// "Find your headphones…").

extension EQWords.Correction {
    /// The Mac's Correction row's button, to the correction picker (3.7): for headphones the drawing's "Find your
    /// headphones…" (the picker's own prompt), for any other output "Choose a correction…" - the picker opens on its
    /// list either way.
    public static func find(_ output: EQOutput) -> String {
        output.isHeadphones ? findHeadphones : chooseOne
    }

    public static let findHeadphones = EQWords.Picker.prompt + "…"
    public static let chooseOne = "Choose a correction…"
}
