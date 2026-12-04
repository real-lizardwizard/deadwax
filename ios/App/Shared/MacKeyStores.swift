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
/// last took off it, until another page is pushed there (Core's MacHistory, one per section). In memory only, and
/// cleared as the person changes (AppNavigation's `session`, moved by every sign-out): nothing kept for the next person.
/// The four stacks are watched from the desktop frame (`macHistory`).
@MainActor
@Observable
final class MacHistoryStore {
    static let shared = MacHistoryStore()

    private var sections: [AppTab: MacHistory<AppRoute>] = [:]
    /// The person's session the pages are kept for.
    @ObservationIgnored private var session: Int?

    /// The page Forward pushes now in `tab` - nil: Forward dimmed.
    func next(_ tab: AppTab, session: Int) -> AppRoute? {
        guard self.session == session else { return nil }
        return sections[tab]?.next
    }

    /// A section's stack moved from `old` to `now`. A move under another person's session - every stack emptied by a
    /// sign-out - keeps nothing.
    func moved(_ tab: AppTab, from old: [AppRoute], to now: [AppRoute], session: Int) {
        guard self.session == session else {
            began(session)
            return
        }
        sections[tab, default: MacHistory()].moved(from: old, to: now)
    }

    /// A person's session: nothing kept from another's.
    func began(_ session: Int) {
        guard self.session != session else { return }
        self.session = session
        if !sections.isEmpty { sections = [:] }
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
        guard let next = next(navigation.tab, session: navigation.session) else { return }
        navigation.open(next)
    }
}

extension View {
    /// (U6a) The desktop frame: the four sections' stacks watched for Forward (MacHistoryStore), and the person changing.
    func macHistory() -> some View {
        modifier(MacHistoryWatch())
    }
}

private struct MacHistoryWatch: ViewModifier {
    @Environment(AppNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.session, initial: true) { (_: Int, now: Int) -> Void in
                MacHistoryStore.shared.began(now)
            }
            .onChange(of: navigation.library) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.library, old, now) }
            .onChange(of: navigation.search) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.search, old, now) }
            .onChange(of: navigation.requests) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.requests, old, now) }
            .onChange(of: navigation.you) { (old: [AppRoute], now: [AppRoute]) -> Void in moved(.you, old, now) }
    }

    private func moved(_ tab: AppTab, _ old: [AppRoute], _ now: [AppRoute]) {
        MacHistoryStore.shared.moved(tab, from: old, to: now, session: navigation.session)
    }
}

// MARK: a page's Find

/// (U6a, App Design's answer 4) What a page's Find does with Return - and ↓, where SwiftUI hands the field's ↓ over -
/// beyond typing: `enter` gives the page's list the keyboard on the row it takes it on (MacTable.entering: the selection
/// while it is among the rows found, else the first) and says whether it did. False - nothing found, or no list to take
/// it (Albums in Grid) - leaves the cursor in the field. ↑ on the list's first row never comes back here.
struct FindHooks {
    let enter: @MainActor () -> Bool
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
                focused.wrappedValue = !find.enter()
            }
            .findDown { () -> Bool in
                guard find.enter() else { return false }
                focused.wrappedValue = false
                return true
            }
            .background {
                Button(action: { focused.wrappedValue = false }) {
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
