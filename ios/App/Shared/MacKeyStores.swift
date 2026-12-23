import DeadwaxCore
import SwiftUI

// The Mac's keys (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answers of 4 Dec): what the menus
// read and do beside MacCommands - whether the page in front holds its way back (MacBackHold), Forward's pages for each
// section (MacHistoryStore) - and a page's Find's keys (FindHooks, FindKeys). Named here, the menus' side, so the menus
// and the pages both devices draw (AppBack, DWField) never name the Mac's own views. Nothing on the iPhone says anything
// to them: Platform's helpers that reach them are `self` there, and the menus that read them are the Mac's.

// MARK: Back held

/// (U6a, App Design's answer 7) The page in front holds its way back: its back hidden while it holds work it would lose -
/// a playlist's Edit, Edit album with changes, People, a person or Change password while they write. View > Back (⌘[) is
/// dimmed meanwhile, and refused as it runs (MacCommands' `perform` reads the same state again), so a menu drawn a moment
/// before the page changed never pops it - and Forward is dimmed with it, so nothing is pushed over the work either.
///
/// Told by the six places that hide the back, through one path each: the four AppBack draws (`appBackHidden`, whose Mac
/// branch says so through Platform's `holdsMacBack`) and the Mac's two that hide iOS's own back (MacEditHolding, MacPeoplePage)
/// - each while it shows (onAppear, onDisappear), so a page on a tab not showing holds nothing; each let go with its view.
@MainActor
@Observable
final class MacBackHold {
    static let shared = MacBackHold()

    /// One page's hold - its view's own, let go with it.
    @MainActor
    final class Holder {
        nonisolated let id = UUID()

        nonisolated init() {}

        deinit {
            let id = self.id
            Task { @MainActor in MacBackHold.shared.hold(id, false) }
        }
    }

    private var holding: Set<UUID> = []

    /// A page showing holds its way back.
    var held: Bool { !holding.isEmpty }

    func hold(_ id: UUID, _ on: Bool) {
        if on {
            if !holding.contains(id) { holding.insert(id) }
        } else if holding.contains(id) {
            holding.remove(id)
        }
    }
}

/// A page holding its way back while `held` and it shows (MacBackHold).
struct MacHoldsBack: ViewModifier {
    let held: Bool
    @State private var holder = MacBackHold.Holder()

    func body(content: Content) -> some View {
        content
            .onAppear { MacBackHold.shared.hold(holder.id, held) }
            .onChange(of: held) { (_: Bool, now: Bool) -> Void in MacBackHold.shared.hold(holder.id, now) }
            .onDisappear { MacBackHold.shared.hold(holder.id, false) }
    }
}

// MARK: Back and Forward

/// (U6a, App Design's answer 7) View > Back (⌘[) and Forward (⌘]) within the section showing - never another section.
/// Back pops the section's stack by one page, as the bar's back does; Forward pushes back the page Back, or the bar's back,
/// last took off it, until another page is pushed there (Core's MacHistory, one per section). In memory only.
///
/// (U6a's review, H2 and App Design's ruling) Each section's pages are kept under a stamp (Core's MacHistoryStamp): the
/// person's session - AppNavigation's, moved by every change of person - and, the Library's alone, its root page. A
/// stack's move under another stamp clears that section and records nothing, then takes the stamp; Forward reads a
/// section's next page only under the stamp it was kept under. A sign-in over the app empties every stack and moves the
/// session in one change, and whichever handler runs first - the session's or a stack's - the last person's pages are
/// never Forward's. The person changing and a new Library page also clear at once (`personChanged`, `rootChanged`),
/// leaving the stamps, so a stack's move seen after them still records nothing. Forward is only ever lit by going back.
/// The four stacks, the session and the Library's page are watched from the desktop frame (`macHistory`).
@MainActor
@Observable
final class MacHistoryStore {
    static let shared = MacHistoryStore()

    private var sections: [AppTab: MacHistory<AppRoute>] = [:]

    /// What `tab`'s pages are kept under now: the person's session, and the Library's root page (the Library's alone).
    static func stamp(_ tab: AppTab, session: Int, root: LibraryPage?) -> MacHistoryStamp {
        MacHistoryStamp(session: session, root: tab == .library ? root : nil)
    }

    /// The page Forward pushes now in `tab` - nil: Forward dimmed, as under any other stamp than its pages were kept under.
    func next(_ tab: AppTab, session: Int, root: LibraryPage?) -> AppRoute? {
        sections[tab]?.next(under: Self.stamp(tab, session: session, root: root))
    }

    /// A section's stack moved from `old` to `now`, under the session and Library page in hand. (F4c) Another copy's
    /// sources are no page of it: their Get ended as they went, so Forward never pushes back a page with no search.
    func moved(_ tab: AppTab, from old: [AppRoute], to now: [AppRoute], session: Int, root: LibraryPage?) {
        func pages(_ stack: [AppRoute]) -> [AppRoute] { stack.filter { (route: AppRoute) -> Bool in !route.isAnotherCopy } }
        sections[tab, default: MacHistory()].moved(from: pages(old), to: pages(now),
                                                   under: Self.stamp(tab, session: session, root: root))
    }

    /// The person changed: every section's pages kept under another session dropped at once - their stamps left, so
    /// their stacks' emptying, seen after this, still records nothing.
    func personChanged(_ session: Int) {
        for tab in Array(sections.keys) {
            sections[tab]?.personChanged(to: session)
        }
    }

    /// The Library's root page changed (a sidebar row, the Library switch): its Forward pages dropped (App Design's
    /// ruling). ⌘[, the bar's back and the tab's own button back to its root keep them.
    func rootChanged() {
        sections[.library]?.clear()
    }

    /// Back: the section showing's top page popped - nothing at its root.
    func back(_ navigation: AppNavigation) {
        switch navigation.tab {
        case .library: if !navigation.library.isEmpty { navigation.library.removeLast() }
        case .search: if !navigation.search.isEmpty { navigation.search.removeLast() }
        case .requests: if !navigation.requests.isEmpty { navigation.requests.removeLast() }
        case .you: if !navigation.you.isEmpty { navigation.you.removeLast() }
        }
    }

    /// Forward: the page Back last took off the section showing pushed again, as any page is opened.
    func forward(_ navigation: AppNavigation) {
        guard let next = next(navigation.tab, session: navigation.session, root: navigation.macLibraryPage) else { return }
        navigation.open(next)
    }
}

extension View {
    /// (U6a) The desktop frame: the four sections' stacks watched for Forward (MacHistoryStore), the person changing, and
    /// (U6a's review) the Library's root page.
    func macHistory() -> some View {
        modifier(MacHistoryWatch())
    }
}

private struct MacHistoryWatch: ViewModifier {
    @Environment(AppNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.session) { (_: Int, now: Int) -> Void in MacHistoryStore.shared.personChanged(now) }
            .onChange(of: navigation.macLibraryPage) { (_: LibraryPage?, _: LibraryPage?) -> Void in
                MacHistoryStore.shared.rootChanged()
            }
            .onChange(of: navigation.library) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.library, old, now) }
            .onChange(of: navigation.search) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.search, old, now) }
            .onChange(of: navigation.requests) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.requests, old, now) }
            .onChange(of: navigation.you) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.you, old, now) }
    }

    private func moved(_ tab: AppTab, _ old: [AppRoute], _ now: [AppRoute]) {
        MacHistoryStore.shared.moved(tab, from: old, to: now, session: navigation.session, root: navigation.macLibraryPage)
    }
}

// MARK: a page's Find

/// (U6a, App Design's answer 4) What a page's Find does with Return - and ↓, where SwiftUI hands the field's ↓ over -
/// beyond typing: `enter` gives the page's list the keyboard on the row it takes it on (MacTable.entering: the selection
/// while it is among the rows found, else the first) and says whether it did. False - nothing found, or no list to take
/// it (Albums in Grid) - leaves the cursor in the field. ↑ on the list's first row never comes back here.
struct FindHooks {
    let enter: @MainActor () -> Bool
    /// (A4b - notes/ios.md "The artist's own search on the Mac, A4b (10 Dec)") A search's own: what Return asks first,
    /// before `enter` (the artist's box, both halves at once) - and Escape's first step, true while it emptied the
    /// words, so the cursor stays (App Design's Q1, B: a search, as the sidebar's). nil for every page's Find.
    var submit: (@MainActor () -> Void)? = nil
    var escape: (@MainActor () -> Bool)? = nil
}

/// A page's Find on the Mac (Platform's `findKeys`, DWField's `find`): Return and ↓ through its hooks; Escape lets the
/// cursor go (MacFrame.escape's `.field`: every other owner of Escape stands aside while a field has the cursor); and,
/// while it is the page in front's, Edit > Find (⌘F) puts the cursor here, its words selected (MacRefresh.findInFront,
/// as deep as it is drawn) - the sidebar's search everywhere else.
struct FindKeys: ViewModifier {
    let find: FindHooks
    let focused: FocusState<Bool>.Binding
    @Environment(\.macSheetLevel) private var level
    @State private var page = MacRefresh.Page()

    func body(content: Content) -> some View {
        let focused = self.focused
        page.find = { () -> Void in
            focused.wrappedValue = true
            Platform.selectAllSoon()
        }
        page.level = level
        return content
            // the list takes the keyboard (its hook) and the field lets the cursor go; nothing found, and it keeps it
            .onSubmit {
                find.submit?()
                focused.wrappedValue = !find.enter()
            }
            .findDown { () -> Bool in
                guard find.enter() else { return false }
                focused.wrappedValue = false
                return true
            }
            .background {
                Button(action: { if find.escape?() != true { focused.wrappedValue = false } }) {
                    Color.clear
                }
                .escapeCloses(focused.wrappedValue)
                .focusable(false)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
            }
            .onAppear { MacRefresh.shared.appeared(page) }
            .onDisappear { MacRefresh.shared.went(page) }
    }
}
