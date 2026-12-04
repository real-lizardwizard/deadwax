import Foundation

// The sidebar and the side panel drag (U5b - App Design's answers 13-17, 19 and 20 of 4 Dec; notes/ios.md "The sidebar
// and the panel drag (U5b)"): the Mac's desktop frame (MacFrame, DesktopFrame) with its sidebar and its side panel at the
// widths this Mac keeps - each dragged by its edge within its limits - and the sidebar shown and the panel's tab kept as
// they were left. Every width is MacLook's: the sidebar 200 to 280 (dw.css's 220 unless dragged), the panel 400 to 520
// (the drawings' 400 unless dragged).
//
// - What's kept is per Mac (UserDefaults, under the keys below), never per person: a sign-out keeps the widths and the
//   sidebar as they are, and the panel it closes is kept closed (AppNavigation.reset). The iPhone reads and writes none
//   of it.
// - The panel's place is the Mac's own crossing (`panelStyle`): a third column while the page keeps at least the 659 it
//   keeps beside the drawings' 400 in a 1280 window - so at the default widths exactly the web's rule
//   (MacFrame.panelStyle, held by MacFrameVectorTests), and a wider sidebar or panel moves it as far as they widened.
// - As a drawer the panel never leaves less than 200 of the page beside it, nor goes below 400 (`panelDrawn`); a narrow
//   window never rewrites what's kept.
// - The tab shown as the app opens is the one last shown - never Sources, which needs its Get page (`tab(saved:)`).
//
// Pure: DesktopFrame draws these, MacFrameStore keeps the widths, AppNavigation the sidebar shown and the tab.

public enum MacFrameSizes {
    // MARK: the limits

    /// (Answer 13) The sidebar: 200 to 280 - 200 measured (every page's name in the sidebar reads whole there:
    /// tests/test_ios_mac_frame_sizes.py) - dw.css's 220 (MacLook.sidebarWidth) unless dragged.
    public static let sidebar: ClosedRange<Double> = MacLook.sidebarLeast...MacLook.sidebarMost

    /// (Answer 14) The side panel: 400 to 520 - never below the drawings' 400 (R16's tabs fitted to it, Lyrics' fold) -
    /// and 400 unless dragged.
    public static let panel: ClosedRange<Double> = MacLook.panelWidth...MacLook.panelMost

    /// A width held to `range`; a width that is no number at all (nan, infinite) is `standard`.
    public static func clamped(_ width: Double, to range: ClosedRange<Double>, standard: Double) -> Double {
        guard width.isFinite else { return standard }
        return min(max(width, range.lowerBound), range.upperBound)
    }

    // MARK: what this Mac keeps

    /// Where this Mac keeps the sidebar's width (MacFrameStore).
    public static let sidebarWidthKey = "deadwax-mac-sidebar-width"
    /// Where this Mac keeps the side panel's width (MacFrameStore).
    public static let panelWidthKey = "deadwax-mac-panel-width"
    /// Where this Mac keeps whether the sidebar shows (AppNavigation's `macSidebarShown`).
    public static let sidebarShownKey = "deadwax-mac-sidebar-shown"
    /// Where this Mac keeps the panel's tab (AppNavigation's `macPanel`): its name, or nothing while it's closed.
    public static let panelTabKey = "deadwax-mac-panel-tab"

    /// The sidebar's width kept: held to its limits - 220 with none kept, or none a number.
    public static func sidebarWidth(saved: Double?) -> Double {
        clamped(saved ?? MacLook.sidebarWidth, to: sidebar, standard: MacLook.sidebarWidth)
    }

    /// The side panel's width kept: held to its limits - 400 with none kept, or none a number.
    public static func panelWidth(saved: Double?) -> Double {
        clamped(saved ?? MacLook.panelWidth, to: panel, standard: MacLook.panelWidth)
    }

    /// Whether the sidebar shows as the app opens: as it was left - shown, with nothing kept (as it always opened).
    public static func sidebarShown(saved: Bool?) -> Bool {
        saved ?? true
    }

    /// (Answer 17) The panel's tab as the app opens: the tab last shown - the Queue, Lyrics, Info or the EQ - as a column
    /// or a drawer, whichever the window gives. Closed with nothing kept, a tab this build doesn't know, or Sources: it
    /// needs its Get page (MacDock.opens), and no Get is open as the app opens.
    public static func tab(saved: String?) -> MacDock.Tab? {
        guard let saved, let tab = MacDock.Tab(rawValue: saved), MacDock.opens(tab, getOpen: false) else { return nil }
        return tab
    }

    /// What's kept for the panel's tab: its name - nothing while the panel is closed.
    public static func saved(_ tab: MacDock.Tab?) -> String {
        tab?.rawValue ?? ""
    }

    // MARK: where they're drawn

    /// The page beside the sidebar: the window's width less the sidebar's while it shows - what a drawer lies over.
    public static func page(window: Double, sidebar: Double, shown: Bool) -> Double {
        max(0, window - (shown ? sidebar : 0))
    }

    /// (Answer 14) The side panel's width drawn, `asked` (the width kept, or a drag's) over a page `page` wide: held to
    /// its limits and, as a drawer, never so wide that less than 200 of the page shows beside it - but never below 400,
    /// which wins where the two meet (the smallest window, 880, with the sidebar at its widest: a page of 600). A
    /// column always has the room for it (`panelStyle`), so this holds back only a drawer, and only while drawn: what's
    /// kept stays as it was.
    public static func panelDrawn(_ asked: Double, page: Double) -> Double {
        let held = clamped(asked, to: panel, standard: MacLook.panelWidth)
        return max(panel.lowerBound, min(held, page - MacLook.pageBesideDrawer))
    }

    /// (Answer 15) The side panel's place, the Mac's own crossing: a third column while the page keeps at least what it
    /// keeps at the default widths in a window COLUMN_MIN (1280) wide - so a column from 1280 + (sidebar - 220) + (panel -
    /// 400), a drawer below. The sidebar's kept width counts whether it shows or not, so hiding it moves nothing, as
    /// before. At the default widths it is MacFrame.panelStyle's answer at every width - the web's rule, its vectors
    /// untouched (MacFrameSizesTests holds the two equal over their widths).
    public static func panelStyle(width: Double, sidebar: Double, panel: Double) -> MacFrame.PanelStyle {
        MacFrame.panelStyle(width: width - (sidebar - MacLook.sidebarWidth) - (panel - MacLook.panelWidth))
    }

    // MARK: a drag, and VoiceOver's adjust

    /// The sidebar's width with its right edge dragged `by` points (to the right wider) from `from`, its width as the
    /// drag began: held to its limits, so the edge stops at either end.
    public static func sidebarDragged(from: Double, by: Double) -> Double {
        clamped(from + by, to: sidebar, standard: from)
    }

    /// The side panel's width with its left edge dragged `by` points (to the left, negative, wider) from `from`, its width
    /// drawn as the drag began: held as it is drawn (`panelDrawn`), so the edge stops where the panel would stop.
    public static func panelDragged(from: Double, by: Double, page: Double) -> Double {
        panelDrawn(from - by, page: page)
    }

    /// (U5b's review, fix 2 - notes/ios.md "U5b's review: the fix round") What a drag or VoiceOver's step on the side
    /// panel's edge keeps: `to`, the width it ends at - or nothing when that is the width drawn as it began (`drawn`). A
    /// drawer in a small window is drawn narrower than the width kept (`panelDrawn`), and a drag or a step starts there:
    /// one that ends where it began, or held at that cap, would otherwise keep the cap and lose the width kept. (The
    /// sidebar has no cap - it is drawn at the width kept in every window - so the store's own "nothing written when it
    /// is as it was" is the same rule for it.)
    public static func panelKept(_ to: Double, drawn: Double) -> Double? {
        to == drawn ? nil : to
    }

    /// (Answer 19) VoiceOver's adjust on the sidebar's edge: a step wider or narrower, held as a drag is.
    public static func sidebarStepped(from: Double, wider: Bool) -> Double {
        sidebarDragged(from: from, by: wider ? MacLook.edgeStep : -MacLook.edgeStep)
    }

    /// (Answer 19) VoiceOver's adjust on the side panel's edge: a step wider or narrower, held as a drag is.
    public static func panelStepped(from: Double, wider: Bool, page: Double) -> Double {
        panelDragged(from: from, by: wider ? -MacLook.edgeStep : MacLook.edgeStep, page: page)
    }

    /// What VoiceOver reads for the two edges: the width each sizes, and how wide it is.
    public enum Words {
        public static let sidebar = "Sidebar width"
        public static let panel = "\(MacDock.Words.spoken) width"

        /// "220 points".
        public static func points(_ width: Double) -> String {
            "\(Int(width.rounded())) points"
        }
    }
}
