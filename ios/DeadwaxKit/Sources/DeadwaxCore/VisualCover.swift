import Foundation

/// (V4c, notes/ios.md "Mac visualizers, V4c: when it can't draw, and full screen") The button's visualizer: the drawing
/// it opens on, and when its bars go in full screen.
public enum VisualCover {
    /// The pointer at rest over the picture this long, s: the bars go.
    public static let rest = 3.0

    /// The drawing it opens on (the strip's 0-4): the one last shown - with Reduce Motion never the Mandala or the Burst by
    /// itself, but the Spectrum, the one kept left as it was (4 and 5 still show them: a press is asking for it).
    public static func opening(_ kept: Int, reduceMotion: Bool) -> Int {
        let k = Swift.min(Swift.max(kept, 0), 4)
        return reduceMotion && k >= 3 ? 0 : k
    }

    /// Whether the strip, the title strip and the player bar go: in macOS full screen, deadwax in front, playing, the pointer
    /// at rest over the picture `rested` s (nil: not over it) - never while the Options row is open (its pop-ups and sliders
    /// in it), a slider held, a sheet up, or VoiceOver on.
    public static func bare(fullScreen: Bool, inFront: Bool, playing: Bool, rested: Double?, options: Bool, holding: Bool,
                            sheet: Bool, voiceOver: Bool) -> Bool {
        fullScreen && inFront && playing && (rested ?? 0) >= rest && !(options || holding || sheet || voiceOver)
    }
}
