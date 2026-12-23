import Foundation
import Testing
@testable import DeadwaxCore

/// (Mac Sources on the page, S2 - notes/ios.md "Sources on the album's page (S1, S2)") The Get's sources as a table on
/// the album's page: nine columns or five by width, a click opening a row's reasons, Show All N, the short words.
@Suite struct MacGetTableTests {
    // MARK: nine columns or five (App Design's ruling 4)

    @Test func theDrawingsColumns() {
        #expect(MacGet.Table.columns(wide: true) == MacGet.Column.allCases)
        #expect(MacGet.Table.columns(wide: false) == [.match, .folder, .tracks, .quality, .speed, .get])
        #expect(MacGet.Table.columns(wide: true).map { MacGet.Table.width($0, wide: true) }
                == [.fixed(62), .flexible, .fixed(120), .fixed(88), .fixed(118), .fixed(82), .fixed(90), .fixed(84),
                    .fixed(70)])
        #expect(MacGet.Table.columns(wide: false).map { MacGet.Table.width($0, wide: false) }
                == [.fixed(62), .flexible, .fixed(84), .fixed(112), .fixed(88), .fixed(66)])
        #expect(MacGet.Table.columns(wide: true).map(MacGet.Words.heading)
                == ["Match", "Folder", "From", "Tracks", "Quality", "Size", "Speed", "Starts", ""])
        // the box's edges with them: the start note's 716 and 414
        #expect(MacGet.Table.fixed(wide: true) == 716 && MacGet.Table.fixed(wide: false) == 414)
    }

    /// Nine only once the folder keeps 200 (a content of 916); five below, whose folder is 120 at least wherever the page
    /// is - at 836 nine would leave the folder 120 where five leave it 422.
    @Test func nineOnlyWithTheFolderAt200() {
        #expect(MacGet.Table.wide(content: 916) && !MacGet.Table.wide(content: 915))
        #expect(MacGet.Table.folder(content: 916, wide: true) == 200)
        #expect(MacGet.Table.folder(content: 916, wide: false) == 502)
        #expect(!MacGet.Table.wide(content: 836) && MacGet.Table.folder(content: 836, wide: false) == 422)
        #expect(MacGet.Table.folderLeast == MacLook.flexibleColumnLeast && MacGet.Table.folderLeast == 120)
        // the drawings: MacSourcesPage's 1280 window with no panel, content 1016 - nine, the folder 300; MacSourcesNarrow's
        // page beside the panel, content 615 - five, the folder 201
        #expect(MacGet.Table.wide(content: 1016) && MacGet.Table.folder(content: 1016, wide: true) == 300)
        #expect(!MacGet.Table.wide(content: 615) && MacGet.Table.folder(content: 615, wide: false) == 201)
    }

    /// Every width the window, the sidebar (shown or not) and the side panel (a column or a drawer) allow, as
    /// MacFrameSizesTests walks them: the album page's content (the page beside a column, or under a drawer, less
    /// MacGetPage's 22 each side) gets nine columns exactly where the folder keeps 200, and five everywhere else - where
    /// the folder keeps its 120 at the very least. So no Mac page needs the cards (App Design's answer 7).
    @Test func everyPageGetsNineOrFiveThatFit() {
        var off: [String] = []
        var narrowest = Double.infinity
        var seen: Set<Bool> = []
        for window in MacFrameSizesTests.windows where window.truncatingRemainder(dividingBy: 2) == 0 {
            for sidebar in MacFrameSizesTests.sidebars where sidebar.truncatingRemainder(dividingBy: 10) == 0 {
                for asked in MacFrameSizesTests.panels where asked.truncatingRemainder(dividingBy: 10) == 0 {
                    for shown in [true, false] {
                        for open in [true, false] {
                            let page = MacFrameSizes.page(window: window, sidebar: sidebar, shown: shown)
                            let drawn = MacFrameSizes.panelDrawn(asked, page: page)
                            let style = MacFrameSizes.panelStyle(width: window, sidebar: sidebar, panel: drawn)
                            let beside = open && style == .column ? page - drawn - 1 : page
                            let content = beside - 44
                            let wide = MacGet.Table.wide(content: content)
                            seen.insert(wide)
                            let folder = MacGet.Table.folder(content: content, wide: wide)
                            narrowest = min(narrowest, folder)
                            if wide ? folder < MacGet.Table.wideFolderLeast : folder < MacGet.Table.folderLeast {
                                off.append("\(window) \(sidebar) \(asked) \(shown) \(open): \(content) \(wide) \(folder)")
                            }
                            if wide != (content >= 916) { off.append("\(window) \(sidebar) \(asked): \(content)") }
                        }
                    }
                }
            }
        }
        #expect(off.isEmpty, "\(off.prefix(5))")
        #expect(seen == [true, false])
        // the start note's smallest page: an 880 window, the sidebar at 280 - content 556, the folder 142
        #expect(narrowest == 142)
    }

    /// (App Design's ruling 5) Nine columns at Requests' own heights; five a second line taller.
    @Test func rowHeightsFollowRowSize() {
        #expect(MacRowSize.allCases.map { MacGet.Table.rowHeight(wide: true, size: $0) } == [34, 40, 52])
        #expect(MacRowSize.allCases.map { MacGet.Table.rowHeight(wide: false, size: $0) } == [46, 52, 64])
    }

    // MARK: the clicks (App Design's ruling 1)

    @Test func aClickOpensARowOrClosesTheOpenOne() {
        var clicks = MacGet.Clicks()
        #expect(clicks.clicked("a", count: 1, open: nil, now: 10) == "a")
        #expect(clicks.clicked("b", count: 1, open: "a", now: 11) == "b", "one row open at a time")
        #expect(clicks.clicked("b", count: 1, open: "b", now: 12) == nil, "the open one closes")
        #expect(clicks.clicked("b", count: 1, open: nil, now: 12.1) == "b", "and opens again")
    }

    /// (App Design) A double-click leaves the row open, with its single clicks in either order around the count of 2 -
    /// from the row closed (nil, or another open: "b") and from the row already open ("a").
    @Test func aDoubleClickLeavesItOpen() {
        for before in [nil, "a", "b"] as [String?] {
            // single, single, then the count of 2
            var first = MacGet.Clicks()
            var open = first.clicked("a", count: 1, open: before, now: 20)
            open = first.clicked("a", count: 1, open: open, now: 20.15)
            open = first.clicked("a", count: 2, open: open, now: 20.15)
            #expect(open == "a", "\(String(describing: before))")
            // single, the count of 2, then its second single
            var second = MacGet.Clicks()
            open = second.clicked("a", count: 1, open: before, now: 30)
            open = second.clicked("a", count: 2, open: open, now: 30.15)
            open = second.clicked("a", count: 1, open: open, now: 30.16)
            #expect(open == "a", "\(String(describing: before))")
            // and a click after it toggles again
            #expect(second.clicked("a", count: 1, open: open, now: 31) == nil)
        }
        // the single click let go is only the double-click's own: another row's, or one later, is a click
        var clicks = MacGet.Clicks()
        _ = clicks.clicked("a", count: 2, open: nil, now: 40)
        #expect(clicks.clicked("b", count: 1, open: "a", now: 40.1) == "b")
        var later = MacGet.Clicks()
        _ = later.clicked("a", count: 2, open: nil, now: 50)
        #expect(later.clicked("a", count: 1, open: "a", now: 50 + MacGet.Clicks.after + 0.01) == nil)
    }

    // MARK: Show All N

    @Test func showAllOnlyWhileTheFiltersHideSome() {
        #expect(MacGet.showAll(found: 14, shown: 3) == 14)
        #expect(MacGet.showAll(found: 14, shown: 14) == nil)
        #expect(MacGet.showAll(found: 14, shown: 0) == nil, "none passing: Clear Filters says it")
        #expect(MacGet.Words.showAll(14) == "Show all 14" && MacGet.Words.showAll(1200) == "Show all 1200")
    }

    // MARK: the short words (Q2, Q9) and VoiceOver's

    static func candidate(slot: Bool = false, queue: Double = 0, discs: Int = 0) -> Candidate {
        Candidate(username: "bob", directory: "Music\\Dummy", directoryName: "Dummy [FLAC]", score: 0.92,
                  signals: ["title_match": 1, "track_count": 0.5], expectedTracks: 11, detectedEditionTags: ["REMASTER"],
                  discFolders: (0..<discs).map { "CD\($0 + 1)" }, formats: ["flac"], uploadSpeed: 820_000,
                  queueLength: queue, hasFreeSlot: slot, totalSize: 316_669_952, bitDepths: [16], sampleRates: [44100],
                  missingTracks: [MissingTrack(position: 4, disc: 1, title: "Roads")], missingCount: 1, audioExpected: 11)
    }

    @Test func startsAndFromShortForTheirColumns() {
        #expect(MacGet.Words.starts(Self.candidate(slot: true)) == "now")
        #expect(MacGet.Words.starts(Self.candidate(queue: 23)) == "23 ahead")
        #expect(MacGet.Words.starts(Self.candidate()) == "soon")
        // the sentence kept for help and VoiceOver
        #expect(Sources.startsFact(Self.candidate(queue: 23)).text == "after 23 others")
        #expect(MacGet.Words.from(Self.candidate()) == "bob")
        #expect(MacGet.Words.from(Self.candidate(discs: 2)) == "bob \u{00B7} 2 parts")
        #expect(SourcesWords.from(Self.candidate(discs: 2)) == "from bob \u{00B7} in 2 parts, one per disc")
    }

    @Test func aRowAsVoiceOverReadsIt() {
        let row = Self.candidate(queue: 3)
        let closed = MacGet.Words.row(row, open: false)
        #expect(closed.hasPrefix("Dummy [FLAC], from bob, 92% match, Tracks 10 of 11, Quality FLAC 16/44.1, Size 302 MB, "))
        #expect(closed.contains("Speed 801 KB/s, their usual speed, Starts after 3 others, Missing “Roads”"))
        #expect(!closed.contains("Why it's"))
        let open = MacGet.Words.row(row, open: true)
        #expect(open.hasPrefix(closed + ", Why it's a 92% match, In its name: REMASTER, Track names 100%"))
        // each signal with what it measures
        for chip in Sources.signalChips(row) where !chip.meaning.isEmpty {
            #expect(open.contains(chip.meaning))
        }
        // (F4c) left out of a search for another copy: why, after what it is missing and before the score's reasons
        let left = "The copy you have came from here"
        #expect(MacGet.Words.row(row, open: false, leftOut: left) == "\(closed), \(left)")
        #expect(MacGet.Words.row(row, open: true, leftOut: left).hasPrefix("\(closed), \(left), Why it's a 92% match"))
    }
}
