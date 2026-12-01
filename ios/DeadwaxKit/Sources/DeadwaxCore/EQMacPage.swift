import Foundation

// (The panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)") What the Mac's EQ
// page draws that the phone's doesn't: its Correction row's button to the picker (Downloaded.dc.html's "Find your
// headphones…"), a filter's row's numbers in the order its 400 keeps (R17's review), the name sheet's size, and the
// page a dock's `‹` goes back to.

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

extension EQWords.Advanced {
    /// (R17's review) A filter's numbers on the Mac's row, one line beside its type: "105 Hz · +2.6 dB · Left · Q 0.70" -
    /// the ear before the width, so the line cut short at the dock's 400 loses the width (its editor and the row's help
    /// say it) and never which ear. The same parts as `detail`, the phone's, which keeps the ear last on a line that
    /// wraps.
    public static func macDetail(_ f: EQFilter) -> String {
        var parts = ["\(EQWords.number(f.fc)) Hz"]
        if f.kind.hasGain { parts.append(EQWords.signedDB(f.gain)) }
        if f.channel == .left { parts.append("Left") }
        if f.channel == .right { parts.append("Right") }
        if let w = width(f) { parts.append(w) }
        return parts.joined(separator: " · ")
    }
}

/// (R17's review) The Mac's EQ page's sizes and its dock's way back.
public enum EQMacPage {
    /// The name sheet (Rename, Save as Preset, Rename Preset) on the Mac: a field and its line, Cancel and Save - a
    /// small sheet, never the window's height (sizedSheet, from macOS 15).
    public static let nameSheet = MacFrame.Size(width: 420, height: 180)

    /// The page under `page` on a dock's stack - the one its `‹` says and goes back to: the page pushed before it, or
    /// nil where it is the first (the EQ page at the stack's root) or isn't on it.
    public static func under<Page: Equatable>(_ page: Page, in path: [Page]) -> Page? {
        guard let at = path.lastIndex(of: page), at > 0 else { return nil }
        return path[at - 1]
    }
}
