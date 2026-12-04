import DeadwaxCore
import SwiftUI
import UIKit

// The way back on a page pushed on one of the phone's tabs, flat (notes/ios.md "No circles in the bars (27 Nov)"; James,
// 27 Nov: "Also circular buttons in album artist and playlist pages are a no-no").
//
// WHY THE APP DRAWS ITS OWN. On iOS 26 and later iOS's own back button sits on a circle of glass, and the SDK (iPhoneOS
// 27.2) has no way to take the glass from it and keep it: SwiftUI's `sharedBackgroundVisibility(_:)` is for the items a
// page puts in its toolbar, and the back button isn't one; UIKit's `hidesSharedBackground` is a UIBarButtonItem's ("this
// bar button item"), and nothing says the bar's back button - which UIKit makes for itself from the page under's
// navigation item - honours it on a `backBarButtonItem`; UINavigationBarAppearance's `backButtonAppearance` holds text
// attributes and a background image, not the glass. So on iOS 26 and later, on a page pushed on a tab's stack (appRoutes
// - the phone's alone: the Mac's stacks are macRoutes'), iOS's back is hidden and PhoneBack is drawn at the bar's leading
// edge in its place - `‹ Library` in the accent's words, its glass hidden as the other items' are (flatToolbar) - popping
// the page with SwiftUI's own dismiss ("Pop the current view from a NavigationStack", DismissAction's words). VoiceOver
// reads it as iOS's own back: the page, then "Back"; its two-finger scrub goes back, from the page and from the back.
//
// ONLY WHERE THE SWIPE IS KEPT. A hidden back button takes iOS's swipe from the edge with it, so iOS's back is put away
// only on a page whose stack's swipe from the edge has the app's gate on it (PhoneBackRule.drawsOwn). The tab's first page
// puts the gates on as the tab shows (appBackStack) and its finding is told, through the tab's NavigationStack
// (TabStack's appBackSeen, as the player's clearance is), to the pages pushed after it, so they draw the app's back from
// their first frame; each page looks again for itself as it appears, and its own look then decides. Where no stack is
// found, or it has no swipe to gate, iOS's own back stays - its glass, and its swipe, as they were.
//
// THE SWIPE BACK. The swipe is UIKit's own gesture still (UINavigationController's `interactivePopGestureRecognizer`, and
// iOS 26's `interactiveContentPopGestureRecognizer`, from anywhere on the page - its header says to "retrieve the gesture
// recognizer and tie it to the behavior of other gesture recognizers", and nothing of its delegate). The gate (BackGate) is
// each one's delegate, holding the one UIKit had. While the page on top draws the app's back, the gate answers
// whether the swipe begins - by PhoneBackRule.swipeBegins (a page under, nothing moving, the way back not put away),
// the swipe from the content not where something under the finger takes the same drag (BackGates.clear) - and
// whether it takes what reaches it: every event, touch and press, never asking UIKit's delegate, since iOS's own back
// is hidden there and that is exactly when UIKit's delegate might turn the swipe away, and then it could never
// begin. What it recognizes beside, what it waits for and what waits for it are UIKit's own delegate's on every page,
// so the two swipes and the page's scrolling keep the order UIKit gives them (its defaults where it has no
// delegate: alone, waiting for nothing). On any other page of the stack (the tab's first page, under the swipe's
// start) every question is UIKit's own delegate's, as before.
// The pop itself, its animation and its cancelling, are UIKit's.
//
// LOST with iOS's own: the long press on the back button that lists the pages under it; and a page under renamed while
// it is covered keeps its old name on the back until the page shows again (no observing of UIKit's navigation items).
//
// Before iOS 26 iOS's back has no glass: it is kept, exactly as it was, and none of this is drawn or hooked.

extension View {
    /// The way back on every page pushed on a tab's stack (appRoutes): on iOS 26 and later the app's own (above), on an
    /// older iOS and on the Mac the page as it was.
    func appBack() -> some View {
        modifier(AppBack())
    }

    /// The tab's stack, from its first page (TabStack, on the root of every tab's stack): its swipes' gates put on as the
    /// tab shows, and what was found kept in `seen` - before iOS 26 and on the Mac, the page as it was.
    func appBackStack(_ seen: BackStackSeen) -> some View {
        modifier(AppBackStack(seen: seen))
    }

    /// (the review, 27 Nov) What the tab's first page found of its stack, told to every page pushed on it - put on the
    /// tab's NavigationStack itself (TabStack), as the player's clearance is: what the root's own view sets doesn't reach
    /// the pages its navigationDestination pushes. Before iOS 26 and on the Mac, the stack as it was.
    @ViewBuilder
    func appBackSeen(_ seen: BackStackSeen) -> some View {
        if AppBack.draws {
            environment(seen)
        } else {
            self
        }
    }

    /// The page's way back put away while `hidden` - while it writes, and can't be left: on iOS 26 and later the app's back
    /// and its swipe, through the page's AppBack (and iOS's own back too, while the page still shows it); on an older iOS and
    /// on the Mac, iOS's own back, as `navigationBarBackButtonHidden` did. Only for a page appRoutes draws (People, a
    /// person, Change password, a playlist while Edit is open - tests/test_ios_flat_bars.py holds it) - and on the Mac
    /// too, where it is iOS's own back, hidden as before.
    @ViewBuilder
    func appBackHidden(_ hidden: Bool) -> some View {
        if AppBack.draws {
            preference(key: AppBackHidden.self, value: hidden)
        } else {
            // (U6a) and on the Mac, View > Back (⌘[) dimmed and refused meanwhile (MacBackHold) - `self` on the iPhone
            navigationBarBackButtonHidden(hidden)
                .holdsMacBack(hidden)
        }
    }

    /// (the review, 27 Nov) A row whose swipe right is its own - a List's song row, its Add to Queue (`kept`: offered now):
    /// iOS 26's swipe back from the page's content never begins on it (BackGates.clear), so the row's swipe adds the song.
    /// Every other row of a List - an album's cover, its notes, its foot - takes the swipe back as the page does. On an older
    /// iOS and on the Mac, the row as it was.
    @ViewBuilder
    func keepsSwipeRight(_ kept: Bool) -> some View {
        if AppBack.draws {
            background {
                if kept { SwipeRightKept() }
            }
        } else {
            self
        }
    }
}

/// Whether the page has put its way back away (appBackHidden), read by its AppBack.
private struct AppBackHidden: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// What the tab's first page found of its stack: the swipe from the edge the gate's. Kept by the tab (TabStack), told to
/// the pages pushed on it (appBackSeen).
@MainActor
@Observable
final class BackStackSeen {
    fileprivate(set) var gated = false
}

private struct AppBackStack: ViewModifier {
    let seen: BackStackSeen

    func body(content: Content) -> some View {
        if AppBack.draws {
            content
                .background {
                    BackSwipe(root: true, hidden: false) { (gated: Bool) -> Void in
                        if seen.gated != gated { seen.gated = gated }
                    } named: { (_: String?) -> Void in
                    }
                }
        } else {
            content
        }
    }
}

private struct AppBack: ViewModifier {
    /// The app's back is drawn: on the iPhone, on iOS 26 and later - where iOS's own has its glass.
    static var draws: Bool {
        guard !Platform.mac else { return false }
        if #available(iOS 26.0, *) { return true }
        return false
    }

    @Environment(\.dismiss) private var dismiss
    /// What the tab's first page found of this page's stack (nil: nothing told).
    @Environment(BackStackSeen.self) private var seen: BackStackSeen?
    /// What this page's own look found of its stack: unasked until it has looked.
    @State private var gate: PhoneBackRule.Gate = .unasked
    /// The page under's name, as UIKit's bar has it: unread until the hook has read it.
    @State private var under: PhoneBackRule.Under = .unread
    /// The page has put its way back away (appBackHidden).
    @State private var hidden = false
    /// The name's width as the back draws it, and the page's - for whether the name fits (PhoneBackRule.words).
    @State private var nameWidth: CGFloat = 0
    @State private var pageWidth: CGFloat = 0

    func body(content: Content) -> some View {
        if Self.draws {
            let own = PhoneBackRule.drawsOwn(page: gate, stack: seen?.gated == true)
            let words = PhoneBackRule.words(under, nameWidth: Double(nameWidth), pageWidth: Double(pageWidth))
            content
                // iOS's back put away only while the swipe back is the gate's (or while the page writes, as before)
                .navigationBarBackButtonHidden(own || hidden)
                .flatToolbar {
                    if own && !hidden {
                        ToolbarItem(placement: .topBarLeading) {
                            PhoneBack(words: words, page: under.name ?? "") {
                                dismiss()
                            }
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            // the scrub with VoiceOver's focus on the back itself
                            .accessibilityAction(.escape) {
                                dismiss()
                            }
                            // capped at xxxLarge: held, it shows large, as the tab bar's items do
                            .accessibilityShowsLargeContentViewer {
                                Label {
                                    Text(words.isEmpty ? PhonePieceWords.backAlone : words)
                                } icon: {
                                    Image(systemName: "chevron.left")
                                }
                            }
                        }
                    }
                }
                .background {
                    // the name measured as the back would draw it, unseen
                    Text(under.name ?? "")
                        .font(Typeface.Phone.text(.back))
                        .lineLimit(1)
                        .fixedSize()
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .hidden()
                        .accessibilityHidden(true)
                        .onGeometryChange(for: CGFloat.self) { (name: GeometryProxy) -> CGFloat in
                            name.size.width
                        } action: { (width: CGFloat) -> Void in
                            nameWidth = width
                        }
                }
                .onGeometryChange(for: CGFloat.self) { (page: GeometryProxy) -> CGFloat in
                    page.size.width
                } action: { (width: CGFloat) -> Void in
                    pageWidth = width
                }
                .background {
                    BackSwipe(root: false, hidden: hidden) { (gated: Bool) -> Void in
                        let now: PhoneBackRule.Gate = gated ? .gated : .ungated
                        if gate != now { gate = now }
                    } named: { (name: String?) -> Void in
                        let now = PhoneBackRule.Under.read(name)
                        if under != now { under = now }
                    }
                }
                .onPreferenceChange(AppBackHidden.self) { (now: Bool) -> Void in
                    hidden = now
                }
                // VoiceOver's two-finger scrub goes back, as it does past iOS's own back
                .accessibilityAction(.escape) {
                    if !hidden { dismiss() }
                }
        } else {
            content
        }
    }
}

/// A controller of the page's own, nothing drawn or touchable. Each time the page shows, it finds the stack the page is
/// on, puts the swipes' gates on it (once - again if something put another delegate there since) and says whether the
/// swipe from the edge is the gate's now; a pushed page's says too that it draws the app's back, and reads the page under's
/// name for the back's words. The tab's first page's (`root`) only gates and says.
private struct BackSwipe: UIViewControllerRepresentable {
    let root: Bool
    let hidden: Bool
    let gated: (Bool) -> Void
    let named: (String?) -> Void

    func makeUIViewController(context: Context) -> BackHook {
        BackHook(root: root)
    }

    func updateUIViewController(_ hook: BackHook, context: Context) {
        hook.hidden = hidden
        hook.gated = gated
        hook.named = named
    }
}

@MainActor
private final class BackHook: UIViewController {
    let root: Bool
    /// The page has put its way back away: the swipe may not begin.
    var hidden = false
    var gated: (Bool) -> Void = { (_: Bool) -> Void in }
    var named: (String?) -> Void = { (_: String?) -> Void in }

    init(root: Bool) {
        self.root = root
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func loadView() {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        self.view = view
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        hook()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hook()
    }

    /// The page's own controller - the one the stack holds - and the stack: among this one's parents, else along the
    /// responder chain from its view (the last controller before the first navigation controller).
    private var placed: (page: UIViewController, stack: UINavigationController)? {
        var at: UIViewController = self
        while let parent = at.parent {
            if let stack = parent as? UINavigationController { return (at, stack) }
            at = parent
        }
        var page: UIViewController?
        var next: UIResponder? = viewIfLoaded?.next
        while let one = next {
            if let stack = one as? UINavigationController {
                guard let page, stack.viewControllers.contains(page) else { return nil }
                return (page, stack)
            }
            if let controller = one as? UIViewController { page = controller }
            next = one.next
        }
        return nil
    }

    private func hook() {
        let gated = self.gated
        let named = self.named
        guard let placed else {
            // no stack: iOS's own back stays, and its swipe (PhoneBackRule.drawsOwn)
            DispatchQueue.main.async { gated(false) }
            return
        }
        let page = placed.page
        let stack = placed.stack
        let gates = BackGates.of(stack)
        let installed = gates.edgeInstalled
        var name: String?? = nil
        if !root {
            gates.hold(page, by: self)
            let pages = stack.viewControllers
            if let at = pages.firstIndex(of: page), at > 0 {
                let item = pages[at - 1].navigationItem
                name = .some(PhoneBackRule.name(backItem: item.backBarButtonItem?.title, backTitle: item.backButtonTitle,
                                                title: item.title))
            }
        }
        // told after UIKit's appearance call returns: it can come inside SwiftUI's own update of the stack
        DispatchQueue.main.async {
            gated(installed)
            if let name { named(name) }
        }
    }
}

/// A stack's two gates and the pages on it drawing the app's back - one for each UINavigationController, kept while it is.
@MainActor
private final class BackGates {
    private static let all = NSMapTable<UINavigationController, BackGates>.weakToStrongObjects()

    static func of(_ stack: UINavigationController) -> BackGates {
        let gates = all.object(forKey: stack) ?? {
            let made = BackGates(stack)
            all.setObject(made, forKey: stack)
            return made
        }()
        gates.install()
        return gates
    }

    private weak var stack: UINavigationController?
    /// Each page drawing the app's back, with its hook (whether it hides its way back now).
    private let pages = NSMapTable<UIViewController, BackHook>.weakToWeakObjects()
    /// The swipes' delegates - the recognizer holds its delegate weakly, so they are held here.
    private var edge: BackGate?
    private var content: BackGate?

    private init(_ stack: UINavigationController) {
        self.stack = stack
    }

    func hold(_ page: UIViewController, by hook: BackHook) {
        pages.setObject(hook, forKey: page)
    }

    /// The swipe from the screen's edge is the gate's: a page on this stack may put iOS's back away (drawsOwn).
    var edgeInstalled: Bool {
        guard let swipe = stack?.interactivePopGestureRecognizer, let edge else { return false }
        return swipe.delegate === edge
    }

    /// The page on top draws the app's back (it is held here): the gates answer by the app's rule. Any other page: UIKit's
    /// own delegate answers.
    var atAppBack: Bool {
        guard let top = stack?.topViewController else { return false }
        return pages.object(forKey: top) != nil
    }

    /// The gates put on the stack's swipes, unless they are there already: UIKit's own delegate kept, to answer for any
    /// other page.
    private func install() {
        guard let stack else { return }
        if let swipe = stack.interactivePopGestureRecognizer, !(swipe.delegate is BackGate) {
            let gate = BackGate(gates: self, kind: .edge, own: swipe.delegate)
            edge = gate
            swipe.delegate = gate
        }
        if #available(iOS 26.0, *), let swipe = stack.interactiveContentPopGestureRecognizer, !(swipe.delegate is BackGate) {
            let gate = BackGate(gates: self, kind: .content, own: swipe.delegate)
            content = gate
            swipe.delegate = gate
        }
    }

    /// Whether `swipe` may begin now. On a page drawing the app's back, the app's rule - and, from the page's content, not
    /// on what takes a sideways drag of its own; on any other page, UIKit's own answer.
    func begins(_ swipe: UIGestureRecognizer, kind: BackGate.Kind, own: (any UIGestureRecognizerDelegate)?) -> Bool {
        guard let stack else { return own?.gestureRecognizerShouldBegin?(swipe) ?? true }
        guard let top = stack.topViewController, let hook = pages.object(forKey: top) else {
            return stack.viewControllers.count > 1 && (own?.gestureRecognizerShouldBegin?(swipe) ?? true)
        }
        guard PhoneBackRule.swipeBegins(pages: stack.viewControllers.count, moving: stack.transitionCoordinator != nil,
                                        hidden: hook.hidden) else { return false }
        return kind == .edge || Self.clear(swipe)
    }

    /// A swipe from the page's content begins only moving towards the trailing edge, more sideways than up or down, and
    /// not from a row whose swipe right is its own (a List's song row, its Add to Queue - marked by keepsSwipeRight), a
    /// control (a slider, a field) or a scroll view that scrolls sideways and isn't at its start (Similar Artists' row) -
    /// each of those keeps the drag. Any other row of a List takes it: an album's cover, its notes, its foot. A swipe that
    /// isn't a pan is looked under where it is, its direction left to UIKit.
    private static func clear(_ swipe: UIGestureRecognizer) -> Bool {
        guard let view = swipe.view else { return true }
        let leftToRight = view.effectiveUserInterfaceLayoutDirection == .leftToRight
        let start: CGPoint
        if let pan = swipe as? UIPanGestureRecognizer {
            let moved = pan.translation(in: view)
            let ahead = leftToRight ? moved.x : -moved.x
            guard ahead > abs(moved.y) else { return false }
            let now = pan.location(in: view)
            start = CGPoint(x: now.x - moved.x, y: now.y - moved.y)
        } else {
            start = swipe.location(in: view)
        }
        var under = view.hitTest(start, with: nil)
        while let at = under, at !== view {
            if at is UIControl { return false }
            if at is UICollectionViewCell || at is UITableViewCell, SwipeRightKept.marks(at) { return false }
            if let scroll = at as? UIScrollView, scroll.contentSize.width > scroll.bounds.width + 1 {
                let first = leftToRight ? -scroll.adjustedContentInset.left
                    : scroll.contentSize.width - scroll.bounds.width + scroll.adjustedContentInset.right
                if abs(scroll.contentOffset.x - first) > 1 { return false }
            }
            under = at.superview
        }
        return true
    }
}

/// The delegate of one of a stack's swipes back, holding UIKit's own (`own`). While the page on top draws the app's back
/// (BackGates.atAppBack) it answers itself whether the swipe begins (the app's rule) and whether it takes an event, a
/// touch or a press (every one). What it recognizes beside, what it waits for and what waits for it go to UIKit's own
/// delegate on every page, UIKit's defaults where there is none; and on any other page so does everything, as if the
/// gate weren't there.
@MainActor
private final class BackGate: NSObject, UIGestureRecognizerDelegate {
    enum Kind {
        case edge
        case content
    }

    private weak var gates: BackGates?
    let kind: Kind
    /// UIKit's own delegate of the swipe, as it was before this one - held weakly, as the swipe held it: the stack holds it
    /// (it may be the stack itself), and a strong hold here would keep the stack - BackGates.all's key - alive with its
    /// gates, every tab's stack kept past signing out.
    private weak var own: (any UIGestureRecognizerDelegate)?

    init(gates: BackGates, kind: Kind, own: (any UIGestureRecognizerDelegate)?) {
        self.gates = gates
        self.kind = kind
        self.own = own
        super.init()
    }

    /// The page on top draws the app's back: the gate answers; else UIKit's own delegate does.
    private var answers: Bool {
        gates?.atAppBack ?? false
    }

    func gestureRecognizerShouldBegin(_ swipe: UIGestureRecognizer) -> Bool {
        guard let gates else { return own?.gestureRecognizerShouldBegin?(swipe) ?? true }
        return gates.begins(swipe, kind: kind, own: own)
    }

    func gestureRecognizer(_ swipe: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard !answers else { return true }
        return own?.gestureRecognizer?(swipe, shouldReceive: touch) ?? true
    }

    // (the review, 27 Nov) UIKit's own on every page: the order it gives the two swipes and the page's scrolling

    func gestureRecognizer(_ swipe: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        own?.gestureRecognizer?(swipe, shouldRecognizeSimultaneouslyWith: other) ?? false
    }

    func gestureRecognizer(_ swipe: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        own?.gestureRecognizer?(swipe, shouldRequireFailureOf: other) ?? false
    }

    func gestureRecognizer(_ swipe: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        own?.gestureRecognizer?(swipe, shouldBeRequiredToFailBy: other) ?? false
    }

    // (the review, 27 Nov) what reaches the swipe: the app's own on a page drawing the app's back, as the touch is -
    // UIGestureRecognizer.h asks the event first, "once before either -gestureRecognizer:shouldReceiveTouch: or
    // -gestureRecognizer:shouldReceivePress:", and a refusal there would stop the swipe before the touch is asked

    func gestureRecognizer(_ swipe: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
        guard !answers else { return true }
        return own?.gestureRecognizer?(swipe, shouldReceive: event) ?? true
    }

    func gestureRecognizer(_ swipe: UIGestureRecognizer, shouldReceive press: UIPress) -> Bool {
        guard !answers else { return true }
        return own?.gestureRecognizer?(swipe, shouldReceive: press) ?? true
    }
}

/// The mark on a row whose swipe right is its own (keepsSwipeRight): a view of its own in the row's cell, nothing drawn,
/// touched or read - found by BackGates.clear in the cell under the finger.
private struct SwipeRightKept: UIViewRepresentable {
    func makeUIView(context: Context) -> SwipeRightKeptView {
        let view = SwipeRightKeptView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ view: SwipeRightKeptView, context: Context) {}

    /// The cell holds a mark, anywhere inside it.
    @MainActor
    static func marks(_ cell: UIView) -> Bool {
        var looking: [UIView] = [cell]
        while let at = looking.popLast() {
            if at is SwipeRightKeptView { return true }
            looking.append(contentsOf: at.subviews)
        }
        return false
    }
}

private final class SwipeRightKeptView: UIView {}
