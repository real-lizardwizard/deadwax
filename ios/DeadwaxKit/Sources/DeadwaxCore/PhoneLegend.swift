import Foundation

/// Where a phone group's heading stands (Info sorted's review, 2 Dec - notes/ios.md "Info, sorted (2 Dec)", "After
/// review: the headings on their own line"). The drawings set `.group > .legend` as a line box `PhoneLook.legendLine`
/// (16) tall, `lift` above the group's top - the top of its rows' box, where `.group`'s 2 of padding begins - and a
/// browser centres M PLUS 1's own line in that box, so the words' baseline stands `drawnBaselineUnderCentre` of an em
/// under the box's centre. The app draws the heading on a line of its own size: held at 1.35 of it from iOS 26, its
/// baseline one em under its top (Typeface.lineHeight), taller than 16 at either heading's size - 17.55 at the groups'
/// 13, 21.6 at Info's 16. Until the review the heading was taken as 16 tall, which set Info's rows 5.6 lower than drawn
/// (45.6 under the ways on, 57.6 between its groups) and every other group's 1.55. Placed by its baseline, the heading's
/// words stand where the drawing's do and the rows start where the drawing's do, whatever line the heading is drawn on.
public enum PhoneLegend {
    /// M PLUS 1's baseline under the centre of its own line, in ems: its ascender 1160 and descender 288 of 1000 (hhea,
    /// no line gap) - (1160 - 288) / 2 / 1000, the SemiBold's as the Regular's (test_ios_info_sorted.py reads them from
    /// the bundled files).
    public static let drawnBaselineUnderCentre = 0.436

    /// A heading's place over its group: `above`, how far its top stands over the group's top; `gap`, between its foot
    /// and the group's top - the room the stack holding the two leaves between them.
    public struct Place: Sendable, Equatable {
        public let above: Double
        public let gap: Double

        public init(above: Double, gap: Double) {
            self.above = above
            self.gap = gap
        }
    }

    /// A heading at `size` points, its drawing's `lift` over its group, drawn on a line `line` tall with its baseline
    /// `baseline` under the line's top: its baseline where the drawing's is - `lift - legendLine / 2 - 0.436 em` over the
    /// group's top - so its top `baseline` over that and its foot `line - baseline` under it.
    public static func place(size: Double, lift: Double, line: Double, baseline: Double) -> Place {
        let drawn = lift - PhoneLook.legendLine / 2 - drawnBaselineUnderCentre * size
        return Place(above: drawn + baseline, gap: drawn + baseline - line)
    }
}
