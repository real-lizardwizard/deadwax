import Foundation
import Testing
@testable import DeadwaxCore

/// The sidebar and the panel drag (U5b - App Design's answers 13-17 and 19 of 4 Dec; notes/ios.md "The sidebar and the
/// panel drag (U5b)"): MacFrameSizes' limits, what's kept and read back, the Mac's crossing - the web's at the default
/// widths, over MacFrameVectorTests' own widths - the drawer held to leave the page 200, a drag and VoiceOver's step held
/// at the ends, the tab restored as the app opens (never Sources), and the page never narrower than the narrowest the
/// lists' fit tests measure (589) at any width the window and the two edges allow.
@Suite struct MacFrameSizesTests {
    /// The frame vectors' widths (Fixtures/frame/frame-vectors.json, the web's lib/appFrame.ts).
    let widths: [Double] = {
        let fixture = try! JSONDecoder().decode(Web.self, from: Fixtures.data("frame/frame-vectors.json"))
        return fixture["frames"].list.map { (row: Web) -> Double in row["width"].num! }
    }()

    /// Every width the window can be, from its smallest, a point at a time (and wider than any screen).
    static let windows: [Double] = Array(stride(from: MacFrame.smallestWidth, through: 2600, by: 1))
    /// Every width the sidebar and the panel can be kept at, a point at a time.
    static let sidebars: [Double] = Array(stride(from: MacLook.sidebarLeast, through: MacLook.sidebarMost, by: 1))
    static let panels: [Double] = Array(stride(from: MacLook.panelWidth, through: MacLook.panelMost, by: 1))

    // MARK: the limits

    @Test func theLimitsAreAppDesignsAnswers() {
        // answer 13: the sidebar 200 to 280, dw.css's 220 its default; answer 14: the panel 400 to 520, the drawings'
        // 400 its default and its least
        #expect(MacFrameSizes.sidebar == 200...280 && MacLook.sidebarWidth == 220)
        #expect(MacFrameSizes.panel == 400...520 && MacLook.panelWidth == 400)
        #expect(MacFrameSizes.sidebar.contains(MacLook.sidebarWidth))
        #expect(MacFrameSizes.panel.lowerBound == MacLook.panelWidth)
        // a drawer leaves 200 of the page; the handle's strip 8 (answer 16's recommendation); VoiceOver's step 10
        #expect(MacLook.pageBesideDrawer == 200 && MacLook.edgeHandle == 8 && MacLook.edgeStep == 10)
    }

    @Test func aWidthKeptIsHeldToItsLimits() {
        #expect(MacFrameSizes.sidebarWidth(saved: nil) == 220 && MacFrameSizes.panelWidth(saved: nil) == 400)
        for width in [200.0, 236.5, 280] {
            #expect(MacFrameSizes.sidebarWidth(saved: width) == width, "\(width)")
        }
        for width in [400.0, 455.5, 520] {
            #expect(MacFrameSizes.panelWidth(saved: width) == width, "\(width)")
        }
        // past either end, the end; no number at all, the default
        #expect(MacFrameSizes.sidebarWidth(saved: 120) == 200 && MacFrameSizes.sidebarWidth(saved: 900) == 280)
        #expect(MacFrameSizes.panelWidth(saved: 0) == 400 && MacFrameSizes.panelWidth(saved: 2000) == 520)
        for odd in [Double.nan, .infinity, -.infinity] {
            #expect(MacFrameSizes.sidebarWidth(saved: odd) == 220 && MacFrameSizes.panelWidth(saved: odd) == 400, "\(odd)")
        }
        #expect(MacFrameSizes.sidebarWidthKey == "deadwax-mac-sidebar-width")
        #expect(MacFrameSizes.panelWidthKey == "deadwax-mac-panel-width")
    }

    // MARK: the sidebar shown and the tab, as the app opens

    @Test func theSidebarShownAsItWasLeft() {
        #expect(MacFrameSizes.sidebarShown(saved: nil) == true)
        #expect(MacFrameSizes.sidebarShown(saved: true) == true && MacFrameSizes.sidebarShown(saved: false) == false)
        #expect(MacFrameSizes.sidebarShownKey == "deadwax-mac-sidebar-shown")
    }

    @Test func theTabLastShownOpensAgainNeverSources() {
        // answer 17: the Queue, Lyrics, Info or the EQ as it was left
        for tab in MacDock.Tab.allCases {
            #expect(MacFrameSizes.tab(saved: MacFrameSizes.saved(tab)) == tab, "\(tab)")
        }
        // (Mac Sources on the page, S3 - App Design: an upgrade is the one time it matters) "sources", kept by an
        // older build that had the tab, names none now: the panel opens closed
        #expect(MacDock.Tab(rawValue: "sources") == nil && MacFrameSizes.tab(saved: "sources") == nil)
        #expect(MacFrameSizes.saved(nil) == "" && MacFrameSizes.tab(saved: "") == nil)
        #expect(MacFrameSizes.tab(saved: nil) == nil)
        // a name this build doesn't know - or the words on the tab, not its name - opens nothing
        for odd in ["Queue", "queue", "Lyrics", "nowPlaying", "sources", " lyrics"] {
            #expect(MacFrameSizes.tab(saved: odd) == nil, "\(odd)")
        }
        #expect(MacFrameSizes.saved(.upNext) == "upNext" && MacFrameSizes.saved(.eq) == "eq")
        #expect(MacFrameSizes.panelTabKey == "deadwax-mac-panel-tab")
    }

    // MARK: the crossing (answer 15)

    @Test func theCrossingIsTheWebsAtTheDefaultWidths() {
        #expect(widths.count == 15)
        // over MacFrameVectorTests' own widths, and every width a point at a time: MacFrame.panelStyle's answer
        var off: [String] = []
        for width in widths + Array(stride(from: 0.0, through: 3000, by: 1)) + [1279.5, 1279.99, 1280.01] {
            let mac = MacFrameSizes.panelStyle(width: width, sidebar: MacLook.sidebarWidth, panel: MacLook.panelWidth)
            if mac != MacFrame.panelStyle(width: width) { off.append("\(width): \(mac)") }
        }
        #expect(off.isEmpty, "\(off.prefix(5))")
        #expect(MacFrameSizes.panelStyle(width: 1279, sidebar: 220, panel: 400) == .drawer)
        #expect(MacFrameSizes.panelStyle(width: 1280, sidebar: 220, panel: 400) == .column)
        #expect(MacFrameSizes.panelStyle(width: 880, sidebar: 220, panel: 400) == .drawer)
    }

    @Test func theCrossingMovesAsFarAsTheSidebarAndThePanelWidened() {
        // a column from 1280 + (sidebar - 220) + (panel - 400): 1400 for the panel at its most, 1340 for the sidebar,
        // 1460 for both
        #expect(MacFrameSizes.panelStyle(width: 1399, sidebar: 220, panel: 520) == .drawer)
        #expect(MacFrameSizes.panelStyle(width: 1400, sidebar: 220, panel: 520) == .column)
        #expect(MacFrameSizes.panelStyle(width: 1339, sidebar: 280, panel: 400) == .drawer)
        #expect(MacFrameSizes.panelStyle(width: 1340, sidebar: 280, panel: 400) == .column)
        #expect(MacFrameSizes.panelStyle(width: 1459, sidebar: 280, panel: 520) == .drawer)
        #expect(MacFrameSizes.panelStyle(width: 1460, sidebar: 280, panel: 520) == .column)
        // a narrower sidebar brings it in: 1260 at 200
        #expect(MacFrameSizes.panelStyle(width: 1260, sidebar: 200, panel: 400) == .column)
        #expect(MacFrameSizes.panelStyle(width: 1259, sidebar: 200, panel: 400) == .drawer)
        // whatever the widths, a column exactly while the page beside it keeps the 659 it keeps at the defaults in a
        // 1280 window (1280 - 220 - 400 - 1)
        var off: [String] = []
        for sidebar in Self.sidebars where sidebar.truncatingRemainder(dividingBy: 5) == 0 {
            for panel in Self.panels where panel.truncatingRemainder(dividingBy: 5) == 0 {
                for window in stride(from: 1200.0, through: 1520, by: 1) {
                    let column = MacFrameSizes.panelStyle(width: window, sidebar: sidebar, panel: panel) == .column
                    if column != (window - sidebar - panel - 1 >= 659) { off.append("\(window) \(sidebar) \(panel)") }
                }
            }
        }
        #expect(off.isEmpty, "\(off.prefix(5))")
    }

    // MARK: the drawer (answer 14)

    @Test func aDrawerLeavesThePage200AndIsNeverBelow400() {
        // the page under it at its narrowest: the smallest window with the sidebar at its widest, 600 - where the 400
        // and the 200 meet
        #expect(MacFrameSizes.page(window: MacFrame.smallestWidth, sidebar: MacLook.sidebarMost, shown: true) == 600)
        #expect(MacFrameSizes.panelDrawn(520, page: 600) == 400)
        #expect(MacFrameSizes.panelDrawn(520, page: 690) == 490 && MacFrameSizes.panelDrawn(450, page: 690) == 450)
        #expect(MacFrameSizes.panelDrawn(520, page: 1060) == 520)
        // never below 400, whatever the page
        #expect(MacFrameSizes.panelDrawn(400, page: 300) == 400 && MacFrameSizes.panelDrawn(.nan, page: 1000) == 400)
        // the sidebar hidden: the page is the window
        #expect(MacFrameSizes.page(window: 880, sidebar: 280, shown: false) == 880)
        var off: [String] = []
        for window in Self.windows where window <= 1600 {
            for sidebar in Self.sidebars where sidebar.truncatingRemainder(dividingBy: 10) == 0 {
                for shown in [true, false] {
                    let page = MacFrameSizes.page(window: window, sidebar: sidebar, shown: shown)
                    for asked in Self.panels where asked.truncatingRemainder(dividingBy: 10) == 0 {
                        let drawn = MacFrameSizes.panelDrawn(asked, page: page)
                        // within its limits, never wider than asked, and 200 of the page beside it at every width
                        // the window allows - so never past the window's edge
                        if !MacFrameSizes.panel.contains(drawn) || drawn > asked || page - drawn < 200 {
                            off.append("\(window) \(sidebar) \(shown) \(asked): \(drawn)")
                        }
                    }
                }
            }
        }
        #expect(off.isEmpty, "\(off.prefix(5))")
    }

    @Test func thePageIsNeverNarrowerThanTheListsAreMeasuredAt() {
        // the narrowest page the lists' fit tests measure: a 1280 window, the sidebar 220, the web's panel 470 beside it
        let narrowest = MacFrame.columnMin - MacLook.sidebarWidth - MacFrame.panelWidth - 1
        #expect(narrowest == 589)
        // the smallest window with the sidebar at its widest leaves 600 (test_ios_mac_rows.py's "widest sidebar")
        #expect(MacFrame.smallestWidth - MacLook.sidebarMost == 600)
        // at every width the window, the sidebar and the panel allow: beside a column the page keeps 659 at least;
        // under a drawer (or with no panel) it is the window less the sidebar, 600 at least
        var off: [String] = []
        for window in Self.windows where window.truncatingRemainder(dividingBy: 2) == 0 {
            for sidebar in Self.sidebars where sidebar.truncatingRemainder(dividingBy: 10) == 0 {
                for asked in Self.panels where asked.truncatingRemainder(dividingBy: 10) == 0 {
                    for shown in [true, false] {
                        let page = MacFrameSizes.page(window: window, sidebar: sidebar, shown: shown)
                        let drawn = MacFrameSizes.panelDrawn(asked, page: page)
                        let style = MacFrameSizes.panelStyle(width: window, sidebar: sidebar, panel: drawn)
                        let beside = style == .column ? page - drawn - 1 : page
                        if beside < (style == .column ? 659 : 600) || beside < narrowest {
                            off.append("\(window) \(sidebar) \(asked) \(shown): \(style) \(beside)")
                        }
                    }
                }
            }
        }
        #expect(off.isEmpty, "\(off.prefix(5))")
    }

    // MARK: a drag, and VoiceOver's step

    @Test func aDragFollowsThePointerAndStopsAtTheEnds() {
        // the sidebar's right edge: to the right wider, held at 200 and 280
        #expect(MacFrameSizes.sidebarDragged(from: 220, by: 30) == 250)
        #expect(MacFrameSizes.sidebarDragged(from: 220, by: -15.5) == 204.5)
        #expect(MacFrameSizes.sidebarDragged(from: 220, by: 300) == 280 && MacFrameSizes.sidebarDragged(from: 220, by: -300) == 200)
        #expect(MacFrameSizes.sidebarDragged(from: 250, by: 0) == 250)
        // the panel's left edge: to the left (negative) wider, held at 400 and 520 - and, as a drawer, where it's held
        #expect(MacFrameSizes.panelDragged(from: 400, by: -50, page: 1060) == 450)
        #expect(MacFrameSizes.panelDragged(from: 450, by: 20, page: 1060) == 430)
        #expect(MacFrameSizes.panelDragged(from: 400, by: -500, page: 1060) == 520)
        #expect(MacFrameSizes.panelDragged(from: 450, by: 500, page: 1060) == 400)
        #expect(MacFrameSizes.panelDragged(from: 400, by: -200, page: 660) == 460)
        #expect(MacFrameSizes.panelDragged(from: 400, by: -200, page: 600) == 400)
    }

    @Test func voiceOversStepIsTenPointsHeldAsADragIs() {
        #expect(MacFrameSizes.sidebarStepped(from: 220, wider: true) == 230)
        #expect(MacFrameSizes.sidebarStepped(from: 220, wider: false) == 210)
        #expect(MacFrameSizes.sidebarStepped(from: 275, wider: true) == 280 && MacFrameSizes.sidebarStepped(from: 200, wider: false) == 200)
        #expect(MacFrameSizes.panelStepped(from: 400, wider: true, page: 1060) == 410)
        #expect(MacFrameSizes.panelStepped(from: 450, wider: false, page: 1060) == 440)
        #expect(MacFrameSizes.panelStepped(from: 400, wider: false, page: 1060) == 400)
        #expect(MacFrameSizes.panelStepped(from: 520, wider: true, page: 1060) == 520)
        #expect(MacFrameSizes.panelStepped(from: 400, wider: true, page: 600) == 400)
    }

    /// (U5b's review, fix 2) A drag or a step on a drawer held narrower than kept keeps only a width it moved to: App
    /// Design's cases - 520 kept, drawn 460 in an 880 window with the sidebar at 220.
    @Test func aCappedDrawerKeepsOnlyAWidthItMovedTo() {
        let kept = 520.0
        let page = MacFrameSizes.page(window: MacFrame.smallestWidth, sidebar: MacLook.sidebarWidth, shown: true)
        let drawn = MacFrameSizes.panelDrawn(kept, page: page)
        #expect(page == 660 && drawn == 460)
        // a drag narrower, to 440: 440 kept
        #expect(MacFrameSizes.panelKept(MacFrameSizes.panelDragged(from: drawn, by: 20, page: page), drawn: drawn) == 440)
        // a drag that ends at 460 - wider, held at the cap, or back where it began: nothing kept, 520 stands
        #expect(MacFrameSizes.panelKept(MacFrameSizes.panelDragged(from: drawn, by: -100, page: page), drawn: drawn) == nil)
        #expect(MacFrameSizes.panelKept(MacFrameSizes.panelDragged(from: drawn, by: 0, page: page), drawn: drawn) == nil)
        // VoiceOver's step wider, held at 460: nothing kept; narrower: 450 kept
        #expect(MacFrameSizes.panelKept(MacFrameSizes.panelStepped(from: drawn, wider: true, page: page), drawn: drawn) == nil)
        #expect(MacFrameSizes.panelKept(MacFrameSizes.panelStepped(from: drawn, wider: false, page: page), drawn: drawn) == 450)
        // uncapped, as before: a drag from 400 to 450 keeps 450, one back to 400 keeps nothing
        #expect(MacFrameSizes.panelKept(MacFrameSizes.panelDragged(from: 400, by: -50, page: 1060), drawn: 400) == 450)
        #expect(MacFrameSizes.panelKept(400, drawn: 400) == nil)
    }

    @Test func voiceOversWords() {
        #expect(MacFrameSizes.Words.sidebar == "Sidebar width")
        #expect(MacFrameSizes.Words.panel == "Side panel width")
        #expect(MacFrameSizes.Words.points(220) == "220 points" && MacFrameSizes.Words.points(455.6) == "456 points")
    }
}
