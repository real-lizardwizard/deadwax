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
// attributes and a background image, not the glass. So on iOS 26 and later iOS's back is hidden on every page pushed on a
// tab's stack (appRoutes - the phone's alone: the Mac's stacks are macRoutes'), and PhoneBack is drawn at the bar's leading
// edge in its place - `‹ Library` in the accent's words, its glass hidden as the other items' are (flatToolbar) - popping
// the page with SwiftUI's own dismiss ("Pop the current view from a NavigationStack", DismissAction's words). VoiceOver
// reads it as iOS's own back: the page, then "Back".
//
// THE SWIPE BACK. A hidden back button takes iOS's swipe from the edge with it. The swipe is UIKit's own gesture still
// (UINavigationController's `interactivePopGestureRecognizer`, and iOS 26's `interactiveContentPopGestureRecognizer`, from
// anywhere on the page); only whether it may begin is decided here, as their delegate (BackGate): on a page drawing the
// app's back, with a page under it, nothing moving, and the page not hiding its way back (PhoneBackRule.swipeBegins). On
// any other page of the stack the answer is UIKit's own, as before. The pop itself, its animation and its cancelling, are
// UIKit's.
//
// LOST with iOS's own: the long press on the back button that lists the pages under it.
//
// Before iOS 26 iOS's back has no glass: it is kept, exactly as it was, and none of this is drawn or hooked.

extension View {
    /// The way back on a page pushed on a tab's stack (appRoutes): on iOS 26 and later the app's own (above), on an older
    /// iOS and on the Mac the page as it was. `drawn` false: the page keeps iOS's own back on every iOS (a playlist's, until
    /// it hides the app's while it edits).
    func appBack(_ drawn: Bool = true) -> some View {
        modifier(AppBack(drawn: drawn))
    }

    /// The page's way back put away while `hidden` - while it writes, and can't be left: on iOS 26 and later the app's back
    /// and its swipe, through the page's AppBack; on an older iOS and on the Mac, iOS's own back, as
    /// `navigationBarBackButtonHidden` did. Only for a page appRoutes draws (People, a person, Change password) - and
    /// ChangePasswordScreen on the Mac too, where it is iOS's own back, hidden as before.
    @ViewBuilder
    func appBackHidden(_ hidden: Bool) -> some View {
        if AppBack.draws {
            preference(key: AppBackHidden.self, value: hidden)
        } else {
            navigationBarBackButtonHidden(hidden)
        }
    }
}

extension AppRoute {
    /// The page draws the app's back (appRoutes): every page but a playlist's, which hides iOS's own while it edits
    /// (`navigationBarBackButtonHidden(editing)`) and keeps it until that is the app's (appBackHidden).
    var takesAppBack: Bool {
        if case .playlist = self { return false }
        return true
    }
}

/// Whether the page has put its way back away (appBackHidden), read by its AppBack.
private struct AppBackHidden: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

private struct AppBack: ViewModifier {
    let drawn: Bool

    /// The app's back is drawn: on the iPhone, on iOS 26 and later - where iOS's own has its glass.
    static var draws: Bool {
        guard !Platform.mac else { return false }
        if #available(iOS 26.0, *) { return true }
        return false
    }

    @Environment(\.dismiss) private var dismiss
    /// The page under's name, as UIKit's bar has it (BackHook) - nil until it has said, and for a page with none.
    @State private var under: String?
    /// The page has put its way back away (appBackHidden).
    @State private var hidden = false
    /// The name's width as the back draws it, and the page's - for whether the name fits (PhoneBackRule.words).
    @State private var nameWidth: CGFloat = 0
    @State private var pageWidth: CGFloat = 0

    func body(content: Content) -> some View {
        if drawn && Self.draws {
            content
                .navigationBarBackButtonHidden(true)
                .flatToolbar {
                    if !hidden {
                        ToolbarItem(placement: .topBarLeading) {
                            PhoneBack(words: PhoneBackRule.words(name: under, nameWidth: Double(nameWidth),
                                                                 pageWidth: Double(pageWidth)),
                                      page: under ?? "") {
                                dismiss()
                            }
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        }
                    }
                }
                .background {
                    // the name measured as the back would draw it, unseen
                    Text(under ?? "")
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
                    BackSwipe(hidden: hidden) { (name: String?) -> Void in
                        if under != name { under = name }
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

/// The page's hook into UIKit: a controller of its own among the page's, nothing drawn or touchable. Each time the page
/// shows, it finds the stack the page is on, puts the swipe's gates on it (once - again if something put another delegate
/// there since), says the page draws the app's back, and reads the page under's name for the back's words.
private struct BackSwipe: UIViewControllerRepresentable {
    let hidden: Bool
    let named: (String?) -> Void

    func makeUIViewController(context: Context) -> BackHook {
        BackHook()
    }

    func updateUIViewController(_ hook: BackHook, context: Context) {
        hook.hidden = hidden
        hook.named = named
    }
}

@MainActor
private final class BackHook: UIViewController {
    /// The page has put its way back away: the swipe may not begin.
    var hidden = false
    var named: (String?) -> Void = { (_: String?) -> Void in }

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

    /// The page's own controller - the one of this one's parents the stack holds - and the stack.
    private var placed: (page: UIViewController, stack: UINavigationController)? {
        var at: UIViewController = self
        while let parent = at.parent {
            if let stack = parent as? UINavigationController { return (at, stack) }
            at = parent
        }
        return nil
    }

    private func hook() {
        guard let placed else { return }
        let page = placed.page
        let stack = placed.stack
        BackGates.of(stack).hold(page, by: self)
        let pages = stack.viewControllers
        guard let at = pages.firstIndex(of: page), at > 0 else { return }
        let item = pages[at - 1].navigationItem
        let name = PhoneBackRule.name(backItem: item.backBarButtonItem?.title, backTitle: item.backButtonTitle,
                                      title: item.title)
        // told after UIKit's appearance call returns: it can come inside SwiftUI's own update of the stack
        let named = self.named
        DispatchQueue.main.async { named(name) }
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
        guard let stack else { return false }
        guard let top = stack.topViewController, let hook = pages.object(forKey: top) else {
            return stack.viewControllers.count > 1 && (own?.gestureRecognizerShouldBegin?(swipe) ?? true)
        }
        guard PhoneBackRule.swipeBegins(pages: stack.viewControllers.count, moving: stack.transitionCoordinator != nil,
                                        hidden: hook.hidden) else { return false }
        return kind == .edge || Self.clear(swipe)
    }

    /// A swipe from the page's content begins only moving towards the trailing edge, more sideways than up or down, and
    /// not from a list's row (its swipe to Add to Queue), a control (a slider, a field) or a scroll view that scrolls
    /// sideways and isn't at its start (Similar Artists' row) - each of those keeps the drag.
    private static func clear(_ swipe: UIGestureRecognizer) -> Bool {
        guard let pan = swipe as? UIPanGestureRecognizer, let view = pan.view else { return false }
        let moved = pan.translation(in: view)
        let leftToRight = view.effectiveUserInterfaceLayoutDirection == .leftToRight
        let ahead = leftToRight ? moved.x : -moved.x
        guard ahead > abs(moved.y) else { return false }
        let start = CGPoint(x: pan.location(in: view).x - moved.x, y: pan.location(in: view).y - moved.y)
        var under = view.hitTest(start, with: nil)
        while let at = under, at !== view {
            if at is UICollectionViewCell || at is UITableViewCell || at is UIControl { return false }
            if let scroll = at as? UIScrollView, scroll.contentSize.width > scroll.bounds.width + 1 {
                let start = leftToRight ? -scroll.adjustedContentInset.left
                    : scroll.contentSize.width - scroll.bounds.width + scroll.adjustedContentInset.right
                if abs(scroll.contentOffset.x - start) > 1 { return false }
            }
            under = at.superview
        }
        return true
    }
}

/// The delegate of one of a stack's swipes back. It answers only whether the swipe may begin (BackGates.begins). The
/// swipe from the content (iOS 26's) hands every other question - which touches it takes, what it waits for and beside
/// what it recognizes - to UIKit's own delegate, so it lives with the page's other gestures as before; the swipe from the
/// edge has only this answer, as is usual when an app's own back hides iOS's.
@MainActor
private final class BackGate: NSObject, UIGestureRecognizerDelegate {
    enum Kind: Sendable {
        case edge
        case content
    }

    private weak var gates: BackGates?
    nonisolated let kind: Kind
    /// UIKit's own delegate of the swipe, as it was before this one - read by the Objective-C runtime's own questions
    /// (`responds(to:)`, `forwardingTarget(for:)`), which UIKit asks on the main thread.
    nonisolated(unsafe) private weak var own: (any UIGestureRecognizerDelegate)?

    init(gates: BackGates, kind: Kind, own: (any UIGestureRecognizerDelegate)?) {
        self.gates = gates
        self.kind = kind
        self.own = own
        super.init()
    }

    func gestureRecognizerShouldBegin(_ swipe: UIGestureRecognizer) -> Bool {
        gates?.begins(swipe, kind: kind, own: own) ?? false
    }

    nonisolated override func responds(to selector: Selector!) -> Bool {
        if super.responds(to: selector) { return true }
        return kind == .content && own?.responds(to: selector) == true
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        kind == .content && own?.responds(to: selector) == true ? own : nil
    }
}
