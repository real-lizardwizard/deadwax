import DeadwaxCore
import SwiftUI
import UIKit

/// The Library's top - since the redesign's slice R2b (notes/ios.md "The redesign, slice R2b: the Library's top, one
/// row again") one row again, iLibrary's .ltop. James, 25 Nov: "The top of the library on iOS is actually kinda a
/// mess, can we streamline it a bit?" So it is his own row from 14 Nov (the squared look - notes/ios.md "The squared
/// look": "let's put a magnifying glass button on the left side of the slider", "but the search button and options
/// button at the top can be circles") in the redesign's look: Find's glyph, the switch of the pages - the page shown
/// lit, the pages in the order kept - and the •••'s glyph (PhoneCircleStyle: since R1c bare white glyphs in a finger's
/// target, no circle and no glass). Where the switch's equal segments need more than the room between the two glyphs
/// leaves them (LibraryTopFit - four pages at the larger text sizes on a narrow phone) it folds onto a row of its own
/// under them rather than cut a word short. Capped at xxxLarge, as the bars are. Find opens its field under the row,
/// with Cancel, as it always has; each page's quiet line (PhoneMeta, LibraryLineEnd) and the offline banner are under
/// it.
///
/// On both devices again since 1 Dec (notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1 Dec)").
/// From 27 Nov the iPhone's three were in iOS's own navigation bar (LibraryBar) - and under that visible bar the pager's
/// scrollPosition re-resolved its page in one layout pass without end: the app froze on open (Time Profiler, 1 Dec,
/// ios 0c98105c). Under a hidden bar it never had. So the phone's root hides iOS's bar again and draws this row, its
/// faces as they were in the bar. What placed it badly from 15 to 26 Nov is answered by where it is placed from: the
/// root ignores SwiftUI's top safe area (the short one) and the row comes down `above` - LibraryTopRoom's padding, of
/// the window's top inset and where the Library's container stands in its window, both read by UIKit in the root's
/// ground (LibraryWindowTop), never from the row. The padding is inside the row, after it is drawn: nothing in the row
/// reaches what is read. The Mac's `above` is 0, its row as it was (its page under the desktop frame's title strip).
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
    /// (1 Dec) How far the row comes down inside itself, under the status bar and the Dynamic Island - the phone's
    /// LibraryTopRoom padding, read from the window (LibraryView's `rowRoom`); 0 on the Mac.
    var above: CGFloat = 0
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
        // (1 Dec) the window's room, inside the row: it moves the row's contents, never what the room is read from
        .padding(.top, above)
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

/// Find's glyph in the Library's row (on both devices): the magnifying glass (PhoneCircleStyle), named by the page
/// shown's own Find prompt, large in the Large Content Viewer under a held finger.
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

/// (R2b) iLibrary's .ltop laid out where Core puts each view (LibraryTopFit.row and .place): Find's glyph 16 in from the
/// leading edge and the •••'s 16 in from the trailing one, each centred where its face is drawn (its 44 pt target
/// reaching past it, into the room round it), and the switch filling the room between, 12 from each face, at its
/// own width where that is less (the Mac's) - or, where its equal segments need more than that room
/// (LibraryTopFit.folds), on a row of its own under the glyphs, as far in from each edge as they are, with the room
/// under it the row would give it beside them. The row 52 tall at least, what is in it centred in it. Its views, in
/// order: Find, the switch, the ••• and the switch's need (DWSegmentedNeed, hidden - placed, never seen or heard).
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

extension View {
    /// (1 Dec) The iPhone's Library root's ground (LibraryView's, under every one of its moments): the page's black,
    /// full bleed - every safe area ignored, the keyboard's too - and in that same layer the window's reading
    /// (LibraryWindowTop), told to `read` on the main loop's next turn, only when it changed and never while something
    /// is presented. A background of the root, so the container sizes and places it, never the row: the row's padding
    /// can't move what is read. Nothing on the Mac, whose row isn't moved.
    @ViewBuilder
    func libraryGround(read: @escaping (LibraryTopRoom.Reading) -> Void) -> some View {
        if Platform.mac {
            self
        } else {
            background {
                ZStack {
                    DWPalette.page
                    LibraryWindowTop(read: read)
                }
                .ignoresSafeArea()
            }
        }
    }
}

/// (1 Dec - notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1 Dec)") The Library root's eyes in
/// UIKit: a view of the root's full-bleed ground (libraryGround - never the row, nor anything in it) that reads, in ITS
/// OWN window - never KeyWindow, which on 18 Nov could read another - where its top is (`convert(bounds, to: nil)`, the
/// window's coordinates: where the Library's container really is) and that window's top inset. Core's LibraryTopRoom
/// turns the two into the row's padding.
///
/// When: UIKit putting it in a window, laying it out and changing its safe area. Each asks for ONE reading on the main
/// loop's next turn, however many ask before it - never now: those three are called inside UIKit's layout pass, and a
/// value written into SwiftUI's state there is how 26 Nov's freeze ran. It is told on only when it changed
/// (LibraryTopRoom.take). Out of a window it reads nothing and the last value stands.
///
/// Held while something is presented over the window or the Library - a sheet, a cover, Now Playing, a popover - as the
/// old probe told it (the window root's `presentedViewController`, or the controller this view is in): the last value
/// stands, for iOS scales and moves the presenting view under a page sheet and a reading then would be the card's. It
/// looks again a quarter second later, and again, until nothing is presented, then reads. A menu that iOS doesn't
/// present as a controller is read through - it moves nothing under it.
///
/// Nothing in it is drawn or touchable, and VoiceOver passes it by.
struct LibraryWindowTop: UIViewRepresentable {
    let read: (LibraryTopRoom.Reading) -> Void

    func makeUIView(context: Context) -> Reader {
        let reader = Reader()
        reader.read = read
        return reader
    }

    func updateUIView(_ reader: Reader, context: Context) {
        reader.read = read
    }

    final class Reader: UIView {
        /// While something is presented, look again this often.
        private static let lookAgain: TimeInterval = 0.25

        var read: ((LibraryTopRoom.Reading) -> Void)?
        /// A reading waits for the main loop's next turn.
        private var waiting = false
        /// Held under a presentation: a look again waits.
        private var holding = false
        /// The value last told on - nil before the first.
        private var last: LibraryTopRoom.Reading?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
            accessibilityElementsHidden = true
            backgroundColor = .clear
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            soon()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            soon()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            soon()
        }

        /// A reading on the main loop's next turn, after the layout under way - one, however many ask before it.
        private func soon() {
            guard !waiting else { return }
            waiting = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                waiting = false
                take()
            }
        }

        /// Where this view's top is in its window and that window's top inset, taken by Core's rule: held under a
        /// presentation, nothing where it is the same, told on where it changed. Nothing out of a window.
        private func take() {
            guard let window else { return }
            let taken = LibraryTopRoom.take(windowTop: Double(window.safeAreaInsets.top),
                                            containerTop: Double(convert(bounds, to: nil).minY),
                                            presented: presentedOver(window), last: last)
            switch taken {
            case .held:
                holdOn()
            case .same:
                break
            case .new(let reading):
                last = reading
                read?(reading)
            }
        }

        /// Something is presented: look again a moment later, and read once it has gone.
        private func holdOn() {
            guard !holding else { return }
            holding = true
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.lookAgain) { [weak self] in
                guard let self else { return }
                holding = false
                take()
            }
        }

        /// Something presented over `window`: by its root view controller - and, should a container nearer the Library
        /// have presented it, by the controller this view is in.
        private func presentedOver(_ window: UIWindow) -> Bool {
            if window.rootViewController?.presentedViewController != nil { return true }
            var responder: UIResponder? = next
            while let current = responder {
                if let controller = current as? UIViewController { return controller.presentedViewController != nil }
                responder = current.next
            }
            return false
        }
    }
}
