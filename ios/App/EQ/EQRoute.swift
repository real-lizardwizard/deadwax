import DeadwaxCore
import SwiftUI

/// The EQ's pages (eq.md 3.2, 3.6, 3.7, 3.12): pushed on You's stack as `AppRoute.eq`, and in the sheet over Now
/// Playing on the sheet's own stack - so the pages link through `EQLink`, which pushes the value the stack they are on
/// takes.
enum EQRoute: Hashable {
    /// The EQ page of the output now (You's row, Now Playing's EQ): it follows the route.
    case now
    /// One output's EQ page (Other outputs): it stays on that output.
    case output(String)
    /// The presets, for one output: bound to it (8, question 30).
    case presets(String)
    /// The correction picker (3.7), for one output: bound to it.
    case correction(String)
    /// One AutoEq profile's page (3.7), for one output: bound to it - "Use for James's AirPods Pro" does what it says.
    case profile(AutoEqPage)
    /// One correction filter's editor (3.8), for one output: bound to it, as every page pushed from an EQ page is.
    case filter(EQFilterPage)

    /// An EQ page itself, not one pushed from it: where "Use for …" goes back to.
    var isPage: Bool {
        switch self {
        case .now, .output: return true
        case .presets, .correction, .profile, .filter: return false
        }
    }

    /// (R17's review) The page's name, as the dock's `‹` over a page pushed from it says it: the EQ page's "EQ", the
    /// Preset page's, the correction picker's, a profile's own name. A filter's editor pushes nothing, so is never one:
    /// "EQ", the page it was opened from, stands for it.
    var backWords: String {
        switch self {
        case .now, .output, .filter: return EQWords.Screen.title.titled
        case .presets: return EQWords.Presets.title.titled
        case .correction: return EQWords.Picker.title.titled
        case .profile(let page): return page.name
        }
    }
}

/// One filter's editor's address (3.8): the output it is for, and the filter's id - kept as the filter is edited, so
/// the page stays on it whatever its frequency does to its place in the list.
struct EQFilterPage: Hashable {
    let output: String
    let id: Int
}

extension EnvironmentValues {
    /// Set in the sheet over Now Playing, whose pages are on its own stack (not You's): it closes the sheet, from its
    /// "Done" on every page.
    @Entry var eqDone: DismissAction? = nil
}

/// The sheet's own stack (3.1): the pages pushed over its EQ page - put in the sheet's environment, so a page on it
/// can go back to the EQ page ("Use for …", 3.7). On You's stack, AppNavigation's `backToEQPage()` does it.
@MainActor
@Observable
final class EQSheetStack {
    var path: [EQRoute] = []

    /// Every page over the topmost EQ page popped at once.
    func backToPage() {
        if let page = path.lastIndex(where: { $0.isPage }) {
            path.removeSubrange((page + 1)...)
        } else {
            path.removeAll()
        }
    }
}

/// A link to an EQ page, on whichever stack the page is on - (the Mac redesign, R3) the side panel's EQ's own stack
/// too. On the Mac, Settings > Playback's EQ row shows the panel's EQ tab (check 535): the EQ is the panel's there, never a
/// page pushed over Settings.
struct EQLink<Label: View>: View {
    let route: EQRoute
    @ViewBuilder let label: () -> Label

    @Environment(\.eqDone) private var done
    @Environment(\.inSidePanel) private var inSidePanel
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        if done != nil || inSidePanel {
            NavigationLink(value: route, label: label)
        } else if MacFrame.drawsDesktop(Platform.device) {
            Button { navigation.showPanel(.eq) } label: { label() }
        } else {
            NavigationLink(value: AppRoute.eq(route), label: label)
        }
    }
}

/// An EQ route's page.
struct EQDestination: View {
    let route: EQRoute

    var body: some View {
        switch route {
        case .now: EQScreen(opened: .now)
        case .output(let key): EQScreen(opened: .output(key))
        case .presets(let key): EQPresetsScreen(key: key)
        case .correction(let key): EQCorrectionScreen(key: key)
        case .profile(let page): EQProfileScreen(page: page)
        case .filter(let page): EQFilterEditor(page: page)
        }
    }
}

/// The EQ over Now Playing (3.1): a sheet with its own stack - the EQ page of the output now, its pages pushed on it,
/// "Done" at the top right of each, closing the sheet. Over the tabs too, for a file shared to deadwax (3.9) - and
/// either way a shared file's preview comes up over it as it stands, once it is itself up.
struct EQSheet: View {
    /// (The redesign, R3b) In Now Playing's sheet, its EQ tab: the sheet's top, handed to the EQ page at the stack's
    /// root - nil for the EQ sheet over the tabs (a shared file's, 3.9).
    var sheet: SheetTop? = nil
    /// The sheet's own (read outside its stack, so it closes the sheet rather than popping a page).
    @Environment(\.dismiss) private var dismiss
    @Environment(AppNavigation.self) private var navigation
    /// The pages pushed over the EQ page.
    @State private var stack = EQSheetStack()
    /// Up long enough for a sheet over it: one presented while this one still slides in isn't shown.
    @State private var ready = false

    var body: some View {
        NavigationStack(path: $stack.path) {
            EQScreen(opened: .now, sheet: sheet)
                .navigationDestination(for: EQRoute.self) { route in
                    EQDestination(route: route)
                }
        }
        .environment(\.eqDone, dismiss)
        .environment(stack)
        // (the Mac app, slice 6) a file dropped on the EQ sheet - on the Mac a window of its own - shows over it, as one
        // shared while it's up does (AppNavigation's `share`). Nothing on the iPhone
        .eqFileDrop { (item: EQImportItem) -> Void in navigation.share(item) }
        .appSheet(isPresented: Binding<Bool>(get: {
            ready && navigation.eqImport != nil && navigation.eqImportPage == nil
        }, set: { (up: Bool) -> Void in
            // swiped away: Cancel's answer
            if !up { navigation.importAnswered() }
        })) {
            EQImportSheetContent()
                .macSheet()
        }
        .task { () async -> Void in
            try? await Task.sleep(for: .milliseconds(400))
            ready = true
        }
    }
}

extension View {
    /// "Done" at the top right of an EQ page in the sheet (3.2) - nothing on You's stack, nor (R17) in the Mac's side
    /// panel.
    func eqDoneButton() -> some View {
        modifier(EQDoneButton())
    }

    /// (R17) A page pushed on the dock's EQ stack: its bar hidden, `‹ <where you came from>` at its top (`.dockBack`) -
    /// (R17's review) the page under it on the stack (EQMacPage.under), "EQ" where that is the EQ page at its root: a
    /// profile pushed from Correction says `‹ Correction`. Nothing on the phone, nor for the dock's root itself.
    func eqDockBack(_ route: EQRoute) -> some View {
        modifier(EQDockBack(route: route))
    }
}

private struct EQDockBack: ViewModifier {
    let route: EQRoute

    @Environment(\.inSidePanel) private var inSidePanel
    @Environment(EQSheetStack.self) private var stack: EQSheetStack?

    func body(content: Content) -> some View {
        let under = EQMacPage.under(route, in: stack?.path ?? []) ?? .now
        return content.dockBack(inSidePanel && route != .now ? under.backWords : nil)
    }
}

private struct EQDoneButton: ViewModifier {
    @Environment(\.eqDone) private var done

    func body(content: Content) -> some View {
        content.toolbar {
            //? (R17) none in the Mac's side panel: its pages have no bar there - the root the dock's header, the pages
            //? pushed on it `‹` and the page under them (`.eqDockBack`) - and Escape is the panel's own key (DockEscapeKey)
            if let done {
                ToolbarItem(placement: .confirmationAction) {
                    Button(EQWords.Screen.done.titled) { done() }
                        .escapeCloses()
                }
            }
        }
    }
}
