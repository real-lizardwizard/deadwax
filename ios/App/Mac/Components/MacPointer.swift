import DeadwaxCore
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

// (U6b - notes/ios.md "The Mac's pointer (U6b)"; App Design's answers 9-12 of 4 Dec, canvas Version 108's "Mac · The
// pointer", dw.css's "The Mac's pointer (U6b, 4 Dec)") What the pointer lights on the Mac: a list's row and the
// sidebar's (`.row:hover`, `.nav:hover` - a faint ground, never on the row selected nor a group's heading, in the
// stripe's place while it is there) and a Grid tile's words (`.mtile > .w:hover::before`), each from a per-list
// MacHover read only by the small ground views here - so the pointer moving makes no list's Layout and redraws no
// line's body (Speed B). A button's lift is DWButtonBody's own Mac path (App/Look). None of it is the phone's: these
// are drawn only by the Mac's lists, its sidebar and its Grids, and the scroll watch is put on a window only by
// ClickKeys, which Platform's Mac half starts.

/// (U6b) What the pointer is over in one list, sidebar or Grid: a row's, a sidebar row's or a tile's key - nil over
/// none. Held by the list's view and observed only by its grounds (MacRowGround, MacNavGround, MacTileGround), so the
/// pointer coming and going asks each ground on screen for its colour again - two of them change - and never a line's
/// body nor the list's Layout: the MacColumnHover pattern (U5a's rules).
@MainActor
@Observable
final class MacHover {
    private(set) var key: AnyHashable?

    /// The pointer came over the thing with this key (`inside`) or left it - only if it was the one lit, so a leave
    /// heard after the next one's enter leaves that one lit. Set only when it changes: `onContinuousHover` says every
    /// move.
    func over(_ key: AnyHashable, _ inside: Bool) {
        if inside {
            if self.key != key { self.key = key }
        } else if self.key == key {
            self.key = nil
        }
    }

    /// (U6b's review) The same from `onContinuousHover`, which says every move - so a row whose light a scroll let go
    /// lights again as the pointer moves inside it, where `onHover` said nothing until it left. Still set only when it
    /// changes: a move over the row already lit writes nothing.
    func over(_ key: AnyHashable, _ phase: HoverPhase) {
        switch phase {
        case .active:
            over(key, true)
        case .ended:
            over(key, false)
        }
    }

    /// Its ground gone - scrolled out of a lazy stack, its row removed or selected: its light with it, wherever the
    /// pointer is. Lit again only as the pointer moves over it.
    func out(_ key: AnyHashable) {
        if self.key == key { self.key = nil }
    }

    /// (U6b's review) The list moved its rows itself - scrolled to its selection (a click, a key, Row Size, a sort) -
    /// with no scroll event to say so: whatever was lit lets go, the row now under the pointer lighting as it moves.
    func clear() {
        if key != nil { key = nil }
    }
}

/// (U6b, App Design's answer of 4 Dec, condition 4) The scrolls seen in any of the app's windows, counted (MacScrollWatch):
/// a ground lit by the pointer lets its light go at the next one (MacScrollLetsGo), so a row scrolled from under a still
/// pointer never stays lit - the one under the pointer then lights as the pointer moves (or as UIKit hovers it again).
/// Only a lit ground observes the count: a scroll redraws one ground at most, and none once it is out.
@MainActor
@Observable
final class MacScrolls {
    static let shared = MacScrolls()
    private(set) var count = 0

    func scrolled() {
        count &+= 1
    }
}

/// (U6b, App Design's answer of 4 Dec, condition 4) A scroll in a window, noted and nothing else: a pan that takes the
/// wheel's and the trackpad's scrolls (`allowedScrollTypesMask`) so UIKit offers it each scroll event - which it counts
/// (MacScrolls) and refuses at once, as it refuses every touch, press and other event, on every path. So it never
/// receives an event, never begins, never recognizes and never claims a touch or a scroll; it requires no other
/// recognizer to fail, and nothing can wait on it - the scroll goes on to its scroll view as if it weren't there. Put on
/// each window once, beside ClickKeysReader, by ClickKeys - started from Platform's Mac half alone: no phone's window
/// ever has one. No swizzle, no private API, and no scroll position read.
final class MacScrollWatch: UIPanGestureRecognizer, UIGestureRecognizerDelegate {
    init() {
        super.init(target: nil, action: nil)
        allowedScrollTypesMask = .all
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    /// Every event UIKit offers it: a scroll counted, and every one refused.
    override func shouldReceive(_ event: UIEvent) -> Bool {
        if event.type == .scroll {
            MainActor.assumeIsolated { MacScrolls.shared.scrolled() }
        }
        return false
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        false
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive press: UIPress) -> Bool {
        false
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

/// (U6b) A lit ground's light let go at the next scroll (MacScrolls): the count read only while `lit`, so a ground not
/// lit observes nothing and a scroll redraws none of them. (U6b's review) A lifted button's too, through Platform's Mac
/// half (`scrollLetsGo`), so App/Look names no Mac type.
struct MacScrollLetsGo: ViewModifier {
    let lit: Bool
    let letGo: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: lit ? MacScrolls.shared.count : nil) { (was: Int?, now: Int?) -> Void in
                if was != nil, now != nil { letGo() }
            }
    }
}

/// (U6b) A list's row's ground (MacColumnList's `line()`, a row neither selected nor ticked): the pointer's faint ground
/// while it is over the row (`.row:hover`), in the stripe's place - else the stripe on a striped row (`.row.alt`), else
/// nothing. Its row's light let go as it goes (selected, scrolled out, removed) and at a scroll.
struct MacRowGround: View {
    let key: String
    let striped: Bool
    let hover: MacHover

    var body: some View {
        let lit = hover.key == AnyHashable(key)
        (lit ? MacPalette.pointerGround : striped ? MacPalette.rowStripe : Color.clear)
            .allowsHitTesting(false)
            .modifier(MacScrollLetsGo(lit: lit) { hover.out(key) })
            .onDisappear { hover.out(key) }
    }
}

/// (U6b) A sidebar row's ground (MacSidebarView's rows and pins, never the row where you are, never a heading): the
/// pointer's faint ground in a button's corners (`.nav:hover`) while it is over the row.
struct MacNavGround: View {
    let key: AnyHashable
    let hover: MacHover

    var body: some View {
        let lit = hover.key == key
        DWCorners.buttonShape
            .fill(lit ? MacPalette.pointerGround : Color.clear)
            .allowsHitTesting(false)
            .modifier(MacScrollLetsGo(lit: lit) { hover.out(key) })
            .onDisappear { hover.out(key) }
    }
}

/// (U6b, App Design's answers 9 and 10) A Mac Grid tile's words, as the Grid draws them (`.mtile`): the tile it is on
/// selects on a click on its words (the tile's own button's action, the page's) and opens on a double-click there
/// (`open`) - (7 Dec - James: "Library only") and on its cover or picture the same, the tile's own click there too, the
/// Grids being the Library's: a double-click anywhere on the tile opens it but on an album's ▶ (`play`, Core's
/// MacGridTile.opens) - and while it is selected the selection's ground behind the words (`.mtile.on > .w::before`,
/// MacTileGround) and the cover's or the picture's edge lit (`.mtile.on > .cover`); the pointer over the words of a
/// tile not selected, the rows' faint ground there (`.mtile > .w:hover::before`). The ground reaches
/// MacLook.tileWordsReach past the words each side and MacLook.tileWordsRise above and below them, so the words don't
/// move; nothing it draws takes a click or the pointer.
/// `cover`: the cover's side at the tile's top (an artist's picture's, `round`) - nil for a cover as wide as the tile,
/// measured. Its words begin MacLook.tileWordsGap under it.
struct MacTileWords: ViewModifier {
    let key: String
    let selected: Bool
    let hover: MacHover
    var cover: CGFloat? = nil
    var round = false
    /// (7 Dec) The tile's cover draws the ▶ at its bottom-left (an album's, MacCoverPlay): a double-click there is the
    /// ▶'s, never the tile's.
    var play = false
    let open: () -> Void

    /// The tile's width, as laid out: an album's cover's side.
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        let side = cover ?? width
        let rise = CGFloat(MacLook.tileWordsRise)
        let reach = CGFloat(MacLook.tileWordsReach)
        content
            .onGeometryChange(for: CGFloat.self) { (proxy: GeometryProxy) -> CGFloat in
                proxy.size.width
            } action: { (now: CGFloat) -> Void in
                width = now
            }
            .background(alignment: .top) {
                MacTileGround(key: key, selected: selected, hover: hover)
                    .padding(EdgeInsets(top: side + CGFloat(MacLook.tileWordsGap) - rise, leading: -reach,
                                        bottom: -rise, trailing: -reach))
            }
            .overlay(alignment: .top) {
                if selected {
                    edge(side)
                }
            }
            .onContinuousHover { (phase: HoverPhase) -> Void in
                switch phase {
                case .active(let at):
                    hover.over(key, MacGridTile.onWords(Double(at.y), cover: Double(side)))
                case .ended:
                    hover.over(key, false)
                }
            }
            // beside the tile's button, whose click selected (twice, harmlessly): (7 Dec) anywhere on the tile, its
            // cover too, but the ▶
            .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in
                if MacGridTile.opens(x: Double(tap.location.x), y: Double(tap.location.y), cover: Double(side),
                                     play: play) {
                    open()
                }
            })
    }

    /// The cover's edge lit, `--selbd` (an edge only: nothing over the art) - round for an artist's picture, the cover's
    /// own corner for an album's (a cover's frame drawn outside its view: test_ios_square_mac.py's COVER_FRAMES).
    @ViewBuilder private func edge(_ side: CGFloat) -> some View {
        Group {
            if round {
                Circle().strokeBorder(DWPalette.selbd, lineWidth: 1)
            } else {
                Color.clear
                    .overlay(DWCorners.coverShape.strokeBorder(DWPalette.selbd, lineWidth: 1))
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// (U6b) The ground behind a Grid tile's words: the selection's (`--selbg` in a 1 pt `--selbd` edge) while it is
/// selected, the pointer's faint ground while the pointer is over its words, else nothing.
private struct MacTileGround: View {
    let key: String
    let selected: Bool
    let hover: MacHover

    var body: some View {
        let lit = !selected && hover.key == AnyHashable(key)
        ZStack {
            Color.clear
            if selected {
                Rectangle().fill(DWPalette.selbg)
                Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1)
            } else if lit {
                MacPalette.pointerGround
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .modifier(MacScrollLetsGo(lit: lit) { hover.out(key) })
        .onDisappear { hover.out(key) }
    }
}
