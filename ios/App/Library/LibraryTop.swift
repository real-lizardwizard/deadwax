import DeadwaxCore
import SwiftUI

/// The Library's top - since the redesign's slice R2b (notes/ios.md "The redesign, slice R2b: the Library's top, one
/// row again") one row again, iLibrary's .ltop. James, 25 Nov: "The top of the library on iOS is actually kinda a
/// mess, can we streamline it a bit?" So it is his own row from 14 Nov (the squared look - notes/ios.md "The squared
/// look": "let's put a magnifying glass button on the left side of the slider", "but the search button and options
/// button at the top can be circles") in the redesign's look: Find's glyph, the switch of the pages - the page shown
/// lit, the pages in the order kept - and the •••'s glyph (PhoneCircleStyle: since R1c bare white glyphs in a finger's
/// target). Where the switch's equal segments need more than the room between the two glyphs leaves them
/// (LibraryTopFit - four pages at the larger text sizes on a narrow phone) it folds onto a row of its own under them
/// rather than cut a word short. Capped at xxxLarge, as the bars are. Find opens its field under the row, with Cancel,
/// as it always has; each page's quiet line (PhoneMeta, LibraryLineEnd) and the offline banner are under it.
///
/// In iOS's own bar on the iPhone (27 Nov - notes/ios.md "The Library's top in iOS's bar (27 Nov)"; James: "can we get
/// a more elegant solution for this Dynamic Island?"): LibraryBar, below. The Library's root was the one page that hid
/// iOS's navigation bar and drew its own top, and under that hidden bar SwiftUI gave its views a top safe area of 0
/// where the window's was 62, the row's container standing at 0, then -117, then -15 - why was never found. Four rounds
/// of measuring the row's place and padding it down after the fact (15, 18, 20 and 25 Nov, and Find's freeze of 26 Nov
/// that the measuring caused) each held until the next way it failed. Album, Artist, Playlist and the rest keep iOS's
/// bar with their own items in it, and none has ever stood under the island. So the Library's does the same: Find, the
/// switch and the ••• in iOS's bar, iOS placing the bar under the status bar and the island, and nothing measured.
///
/// LibraryTop itself is the Mac's alone now: its Library draws the phone's pages for Songs and Downloaded (`desk ==
/// nil`), under iOS's bar hidden, with this row over them as it was - the Mac's window has no island, and the row's
/// top always cleared its window's top inset there (the desktop frame puts the page under its title strip, at least
/// that inset tall), so the measuring had never moved it.
struct LibraryTop<Find: View, Switch: View, More: View>: View {
    /// Find is open: its field drawn under the row.
    let finding: Bool
    /// The magnifying glass's words: the page shown's own Find prompt ("Find in albums").
    let findLabel: String
    /// The magnifying glass: Find opened (or its field focused again).
    let openFind: () -> Void
    /// The switch's words - the pages shown, in the order kept: what its equal segments need across is measured from
    /// them (DWSegmentedNeed), so the row knows whether it holds the switch.
    let pages: [String]
    @ViewBuilder let find: Find
    /// The switch of the pages (DWSegmented, large).
    @ViewBuilder let switcher: Switch
    @ViewBuilder let more: More

    /// What the switch needs across and the row's width, as last laid out: whether the row folds, for VoiceOver's
    /// order (LibraryTopRow places by its own measure, never by these).
    @State private var needs: CGFloat = 0
    @State private var wide: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            // iLibrary's .ltop: Find's glyph, the switch, the •••'s glyph - and, hidden, what the switch needs
            LibraryTopRow {
                LibraryFindButton(label: findLabel, open: openFind)
                    .accessibilitySortPriority(LibraryTopFit.priority(.find, folds: folds))
                switcher
                    .accessibilitySortPriority(LibraryTopFit.priority(.switcher, folds: folds))
                more
                    .accessibilitySortPriority(LibraryTopFit.priority(.more, folds: folds))
                DWSegmentedNeed(words: pages)
                    .onGeometryChange(for: CGFloat.self) { (need: GeometryProxy) -> CGFloat in
                        need.size.width
                    } action: { (width: CGFloat) -> Void in
                        needs = width
                    }
            }
            // VoiceOver reads the row as it is drawn (LibraryTopFit.reading): folded, the glyphs before the switch
            .accessibilityElement(children: .contain)
            .onGeometryChange(for: CGFloat.self) { (row: GeometryProxy) -> CGFloat in
                row.size.width
            } action: { (width: CGFloat) -> Void in
                wide = width
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            if finding {
                find
                    .padding(.horizontal, LibraryLook.side)
                    .padding(.bottom, LibraryLook.findBelow)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .background {
            Palette.page
                .ignoresSafeArea(.container, edges: .top)
        }
    }

    /// Whether the row folds its switch under its glyphs, as last laid out (LibraryTopFit.folds) - nothing laid out yet,
    /// not.
    private var folds: Bool {
        wide > 0 && LibraryTopFit.folds(needs: Double(needs), width: Double(wide))
    }
}

/// (27 Nov) The iPhone's Library top in iOS's own navigation bar (notes/ios.md "The Library's top in iOS's bar (27
/// Nov)"), inline and with no title drawn - the page's `navigationTitle("Library")` is kept for the Back of a page pushed
/// over it - as an album's page has its own items in the bar (AlbumView's `bar`): Find's glyph at the bar's leading
/// end, the switch of the pages as its principal item, given the room iOS gives that item between the two glyphs (its
/// `slot`, measured - LibraryTopFit.barRoom), and the ••• at its trailing end, the same faces as the Mac's row
/// (PhoneCircleStyle, DWSegmented large), each capped at xxxLarge and, on iOS 26 and later, with no glass behind it
/// (`libraryBarItems`). VoiceOver reads the bar from its leading end: Find, the switch, the •••.
///
/// Where the switch's equal segments need more than that slot (LibraryTopFit.barFolds), it leaves the bar for a row
/// of its own at the top of the page, under the bar, as far in from each edge as the row's sides
/// (LibraryTopFit.foldedRoom); Find and the ••• stay in the bar, and VoiceOver reads them, then the switch under them -
/// LibraryTopFit.reading's folded order. The fold is decided from widths alone: the page's width, the principal item's
/// slot (a clear full-width view in it in both states, so the fold never changes what it reads) and what the switch
/// needs across (DWSegmentedNeed, hidden behind the page), each read with onGeometryChange. Only the top safe area was
/// ever wrong under the old hidden bar, never a width - and no height, top or safe area is read here.
///
/// Everything else is the page's, under the bar: the folded switch, Find's field while it is open, then `content` (the
/// offline banner and the pager) - content under a visible bar, given iOS's own safe area, as on every other page. The
/// page's black runs up behind the bar and the status bar (DWPalette.page, a background, as AlbumView's and
/// PlaylistView's are), and the bar itself is iOS's own, dressed by nothing more than the others' are.
struct LibraryBar<Find: View, Switch: View, More: View, Content: View>: View {
    /// Find is open: its field drawn under the bar (and under the folded switch).
    let finding: Bool
    /// The magnifying glass's words: the page shown's own Find prompt ("Find in albums").
    let findLabel: String
    /// The magnifying glass: Find opened (or its field focused again).
    let openFind: () -> Void
    /// The switch's words - the pages shown, in the order kept: what its equal segments need across (DWSegmentedNeed).
    let pages: [String]
    @ViewBuilder let find: Find
    /// The switch of the pages (DWSegmented, large).
    @ViewBuilder let switcher: Switch
    @ViewBuilder let more: More
    /// Under the bar, after Find's field: the offline banner and the pager.
    @ViewBuilder let content: Content

    /// What the switch needs across, the page's width, and the room iOS gives the bar's principal item (`slot`, 0
    /// until read): the fold, decided from these widths alone.
    @State private var needs: CGFloat = 0
    @State private var wide: CGFloat = 0
    @State private var slot: CGFloat = 0

    var body: some View {
        let folds = self.folds
        VStack(spacing: 0) {
            if folds {
                switcher
                    .padding(.horizontal, CGFloat(PhoneLook.rowSide))
                    // the room the row's fold left under it: the row's 52 less the switch's 40, halved
                    .padding(.bottom, CGFloat((PhoneLook.row - DWLook.here.largeSegmentHeight) / 2))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            if finding {
                find
                    .padding(.horizontal, LibraryLook.side)
                    .padding(.bottom, LibraryLook.findBelow)
                    .transition(.opacity)
            }
            content
        }
        .background {
            // what the switch needs across, in its face and at its cap: drawn hidden, never seen, touched or heard
            DWSegmentedNeed(words: pages)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .onGeometryChange(for: CGFloat.self) { (need: GeometryProxy) -> CGFloat in
                    need.size.width
                } action: { (width: CGFloat) -> Void in
                    needs = width
                }
        }
        .onGeometryChange(for: CGFloat.self) { (page: GeometryProxy) -> CGFloat in
            page.size.width
        } action: { (width: CGFloat) -> Void in
            wide = width
        }
        .background(DWPalette.page)
        .navigationBarTitleDisplayMode(.inline)
        .libraryBarItems(
            LibraryBarItem(placement: .topBarLeading) {
                LibraryFindButton(label: findLabel, open: openFind)
            },
            LibraryBarItem(placement: .principal) {
                ZStack {
                    // the room iOS gives the principal item between Find and the •••, read for the fold - there in
                    // both states, the same width either way, so the fold can't move what it reads; alone, folded, it
                    // holds the principal place so iOS draws no title there
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: 0)
                        .onGeometryChange(for: CGFloat.self) { (place: GeometryProxy) -> CGFloat in
                            place.size.width
                        } action: { (width: CGFloat) -> Void in
                            slot = width
                        }
                        .accessibilityHidden(true)
                    if !folds {
                        switcher
                            .frame(idealWidth: room, maxWidth: room)
                    }
                }
            },
            LibraryBarItem(placement: .topBarTrailing) {
                more
            })
    }

    /// The switch folds out of the bar where its segments need more than the principal item's slot (LibraryTopFit
    /// .barFolds) - nothing laid out yet, not.
    private var folds: Bool {
        wide > 0 && LibraryTopFit.barFolds(needs: Double(needs), slot: Double(slot), width: Double(wide))
    }

    /// The switch's room in the bar: the slot iOS gives it (LibraryTopFit.barRoom), the page's width less 136 until
    /// that is read - nil before the page's width is read.
    private var room: CGFloat? {
        wide > 0 ? CGFloat(LibraryTopFit.barRoom(slot: Double(slot), width: Double(wide))) : nil
    }
}

/// Find's glyph, in both tops - the phone's bar and the Mac's row: the magnifying glass (PhoneCircleStyle), named by the
/// page shown's own Find prompt, large in the Large Content Viewer under a held finger.
struct LibraryFindButton: View {
    let label: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Image(systemName: "magnifyingglass")
        }
        .buttonStyle(PhoneCircleStyle())
        .accessibilityLabel(label)
        .accessibilityShowsLargeContentViewer {
            Label(label, systemImage: "magnifyingglass")
        }
    }
}

/// (27 Nov) One of the Library's three in iOS's bar, at its place, capped at xxxLarge as the bars are.
private struct LibraryBarItem<Item: View>: ToolbarContent {
    let placement: ToolbarItemPlacement
    @ViewBuilder let item: Item

    var body: some ToolbarContent {
        ToolbarItem(placement: placement) {
            item
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }
}

extension View {
    /// (27 Nov) The Library's three in iOS's bar - on iOS 26 and later each with no glass behind it, as the drawings'
    /// top has none (iOS 26's own glass circles behind bar items: "circular buttons ... are a no-no", James, 27 Nov).
    /// `sharedBackgroundVisibility(.hidden)` on each item, the SDK's ToolbarContent modifier (iOS 26.0), as Now Playing's
    /// sheetTopItems and Edit album's chip have it.
    @ViewBuilder
    fileprivate func libraryBarItems<Find: View, Middle: View, More: View>(
        _ find: LibraryBarItem<Find>, _ middle: LibraryBarItem<Middle>, _ more: LibraryBarItem<More>
    ) -> some View {
        if #available(iOS 26.0, *) {
            toolbar {
                find.sharedBackgroundVisibility(.hidden)
                middle.sharedBackgroundVisibility(.hidden)
                more.sharedBackgroundVisibility(.hidden)
            }
        } else {
            toolbar {
                find
                middle
                more
            }
        }
    }
}

/// (R2b) iLibrary's .ltop laid out where Core puts each view (LibraryTopFit.row and .place): Find's glyph 16 in from the
/// leading edge and the •••'s 16 in from the trailing one, each centred where its face is drawn (its 44 pt target
/// reaching past it, into the room round it), and the switch filling the room between, 12 from each face, at its
/// own width where that is less (the Mac's) - or, where its equal segments need more than that room
/// (LibraryTopFit.folds), on a row of its own under the glyphs, as far in from each edge as they are, with the room
/// under it the row would give it beside them. The row 52 tall at least, what is in it centred in it. Its views, in
/// order: Find, the switch, the ••• and the switch's need (DWSegmentedNeed, hidden - placed, never seen or heard).
/// (27 Nov) The Mac's LibraryTop's alone: the iPhone's row is in iOS's bar (LibraryBar).
private struct LibraryTopRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let row = placed(proposal.width, subviews) else { return .zero }
        return CGSize(width: row.width, height: row.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let row = placed(bounds.width, subviews) else { return }
        subviews[0].lookPlace(row.find, in: bounds)
        subviews[1].lookPlace(row.switcher, in: bounds)
        subviews[2].lookPlace(row.more, in: bounds)
        subviews[3].lookPlace(row.need, in: bounds)
    }

    /// The row in `width` (where none is given, as wide as the switch needs beside its glyphs): its views measured -
    /// the switch in the room the row offers it - and placed.
    private func placed(_ width: CGFloat?, _ subviews: Subviews) -> LibraryTopFit.Placed? {
        guard subviews.count == 4 else {
            assertionFailure("LibraryTopRow lays out Find, the switch, the more and the need, not \(subviews.count) views")
            return nil
        }
        let need = LookSize(subviews[3].sizeThatFits(.unspecified))
        let row = LibraryTopFit.row(needs: need.width, width: width.map { (given: CGFloat) -> Double in Double(given) })
        let switcher = LookSize(subviews[1].sizeThatFits(ProposedViewSize(width: CGFloat(row.room), height: nil)))
        return LibraryTopFit.place(row, find: LookSize(subviews[0].sizeThatFits(.unspecified)), switcher: switcher,
                                   more: LookSize(subviews[2].sizeThatFits(.unspecified)), need: need)
    }
}
