import DeadwaxCore
import Foundation
import Observation

/// (The sidebar and the panel drag, U5b - App Design's answers 13, 14 and 16 of 4 Dec; notes/ios.md "The sidebar and the
/// panel drag (U5b)") The sidebar's and the side panel's widths as this Mac keeps them - the one place they are read and
/// kept, as MacRowSizeStore is Row Size's. Read as the app opens (nothing kept, or a width past its limits, reads as the
/// limits say - MacFrameSizes' `sidebarWidth(saved:)` and `panelWidth(saved:)`), and kept once, as a drag on an edge
/// ends or VoiceOver adjusts it (DesktopFrame) - never while the edge moves, which DesktopFrame draws from its own state.
/// Kept in UserDefaults on this Mac, never per person: a sign-out keeps them. Only the desktop frame asks it, so the
/// iPhone never does.
@MainActor
@Observable
final class MacFrameStore {
    static let shared = MacFrameStore()

    /// The sidebar's width, 200 to 280: 220 until dragged.
    private(set) var sidebarWidth: Double
    /// The side panel's width, 400 to 520: 400 until dragged. A drawer may be drawn narrower (MacFrameSizes.panelDrawn);
    /// this stays as it was.
    private(set) var panelWidth: Double

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sidebarWidth = MacFrameSizes.sidebarWidth(saved: defaults.object(forKey: MacFrameSizes.sidebarWidthKey) as? Double)
        panelWidth = MacFrameSizes.panelWidth(saved: defaults.object(forKey: MacFrameSizes.panelWidthKey) as? Double)
    }

    /// The sidebar's width as a drag left it, held to its limits and kept - nothing written when it is as it was.
    func keep(sidebar width: Double) {
        let held = MacFrameSizes.sidebarWidth(saved: width)
        guard held != sidebarWidth else { return }
        defaults.set(held, forKey: MacFrameSizes.sidebarWidthKey)
        sidebarWidth = held
    }

    /// The side panel's width as a drag left it, held to its limits and kept - nothing written when it is as it was.
    func keep(panel width: Double) {
        let held = MacFrameSizes.panelWidth(saved: width)
        guard held != panelWidth else { return }
        defaults.set(held, forKey: MacFrameSizes.panelWidthKey)
        panelWidth = held
    }
}
