import DeadwaxCore
import SwiftUI
import UIKit

/// The Mac's menus and keys (the Mac app's plan 1.3; notes/ios.md "The Mac app, slice 2: menus, keys, right-click and
/// the window"): deadwax > Settings… (⌘,), Edit > Find (⌘F), View > Refresh (⌘R) and the Controls menu - Play/Pause
/// (Space), Next (⌘→), Previous (⌘←), Forward and Back 10 Seconds (⌥⌘→, ⌥⌘←), Shuffle, Repeat's three and Go to Current
/// Song (⌘L) - and (slice 3, the desktop frame) View's Show/Hide Sidebar (⌃⌘S), Up Next (⌥⌘U), Lyrics (⌥⌘L) and Info
/// (⌘I), the three side panels ticked while theirs shows - (R3) the side panel's tabs, Queue, Lyrics, Info and EQ (⌥⌘E),
/// each ticked while its tab shows - and (slice 6, EQ files) File's Import EQ File… (⌘O), the Open
/// panel, at the top of File where New Window was - and (slice 7, managing on a big screen) File's Save changes (⌘S),
/// Server settings' own, while one of its pages is the one in front - and (the Mac's Row Size) View's Row Size: Small,
/// Medium and Large ticked, Make Bigger (⌘+, and ⌘= - RowSizeAlternateKey) and Make Smaller (⌘−), kept on this Mac
/// (MacRowSizeStore) and read by every list (DesktopFrame hands it down) - and (Last.fm, slice A3) Controls' Autoplay, a
/// tick after Repeat's submenu while Last.fm is on, in step with the Queue's chip (the same setting, PlayerModel's) - and
/// (U4b, notes/ios.md "The Mac editor's keys (U4b)") the album editor's, while it is the page in front
/// (MacRefresh.editorInFront): File's ⌘S its foot's own Apply, View's ⌘1-⌘5 its tabs and ⌘[ ⌘] queue mode's Previous
/// Album and Next Album, each carried out through the editor's own path (MacEditorKeys) - and (U5a, notes/ios.md "Columns
/// that drag (U5a)") View's Columns under Row Size: the list in front's columns that can hide, each a tick, then Reset
/// Columns, carried out through the list's own store (MacRefresh.columnsInFront).
/// Drawn from Core's MacMenu and nothing else: each item's words, key, dimming and tick are MacMenu's, read
/// from the player and the window each time the menus are drawn; this only carries the click out, through the very
/// calls the player's own buttons make. The system's menus stay - About, Hide, Quit (⌘Q), Undo to Select All, Close
/// Window (⌘W), Enter Full Screen, the Window menu; File > New Window and Help go (Platform's `macWindow`), and Format
/// with them (there is nothing of deadwax's to format).
///
/// Handed to the scene on the iPhone too (DeadwaxApp), where Platform's `macWindow` takes no menus: nothing of it runs
/// there - the iPhone's menus are its •••s.
struct MacCommands: Commands {
    let player: PlayerModel
    let navigation: AppNavigation
    let server: ServerModel
    /// (Slice 3) Whether the song has lyrics: View > Lyrics is dimmed for one known to have none, as the bar's button.
    let lyrics: LyricsModel
    /// (Slice 7) Server settings, for File > Save changes: its button's rule, and its button's call.
    let serverSettings: ServerSettingsModel
    let reachability: Reachability

    /// The menus' state now: the player's, the window's (a text field with the cursor, the sign-in, Now Playing, a
    /// sheet, the page shown's Refresh).
    private var state: MacMenu.State {
        let track = player.current?.track
        return MacMenu.State(queued: player.hasQueue, playing: player.isPlaying, shuffle: player.shuffle,
                             paged: player.paged?.scope, repeatMode: player.repeatMode, length: player.duration,
                             hasAlbum: track.flatMap { PlayedAlbum.route($0, player: player) } != nil,
                             typing: TextEditing.shared.typing,
                             tabs: server.launch == .ready && server.signInOver == nil,
                             refresh: MacRefresh.shared.state, nowPlaying: navigation.nowPlayingShown,
                             sheet: MacRefresh.shared.sheetUp, sidebarShown: navigation.macSidebarShown,
                             panel: navigation.macPanel, selected: navigation.macSelected, lyrics: lyrics.have,
                             serverSettings: MacRefresh.shared.settingsInFront,
                             saveOpen: serverSettings.saveOpen(online: reachability.online),
                             // (Last.fm, A3) Autoplay's tick, while Last.fm is on; Shuffle dimmed for a station's queue
                             lastfm: server.access.lastfm == .on, autoplay: player.autoplay,
                             station: player.hasStation,
                             // (the Mac's Row Size) the size kept now, from the store the lists' frame reads too
                             rowSize: MacRowSizeStore.shared.size,
                             // (U4b) the album editor in front - on Settings, the one tab it is drawn on - (V4a) never
                             // under the visualizer, so ⌘1-⌘4 are the sections there
                             editor: navigation.tab == .you && !navigation.macVisualizer
                                 ? MacRefresh.shared.editorInFront?.menu(server.access.permissions) : nil,
                             // (U6a's review, H1) and its page, whether or not its album has come: the keys its own
                             editorShown: navigation.tab == .you && !navigation.macVisualizer
                                 && MacRefresh.shared.editorInFront != nil,
                             // (U5a) the list in front that offers hiding: its columns, as View > Columns draws them
                             columns: MacRefresh.shared.columnsInFront?.menu,
                             // (U6a) the section showing, whether Back can pop it, its page holding its way back, and
                             // Forward's next page - the section's own, the person's
                             section: Self.section(navigation.tab), pushed: !navigation.shownStack.isEmpty,
                             holdsBack: MacBackHold.shared.held,
                             forward: MacHistoryStore.shared.next(navigation.tab, session: navigation.session,
                                                                  root: navigation.macLibraryPage) != nil,
                             visualizer: navigation.macVisualizer)
    }

    /// (U6a) The app's tab as the sidebar and ⌘1-⌘4 name it: Settings is the tab AppTab calls `you`.
    static func section(_ tab: AppTab) -> MacSidebar.Tab {
        switch tab {
        case .library: return .library
        case .search: return .search
        case .requests: return .requests
        case .you: return .settings
        }
    }

    /// (U6a) ⌘1-⌘4's section as the app's tab.
    static func tab(_ section: MacSidebar.Tab) -> AppTab {
        switch section {
        case .library: return .library
        case .search: return .search
        case .requests: return .requests
        case .settings: return .you
        }
    }

    var body: some Commands {
        let state = self.state
        CommandGroup(replacing: .appSettings) {
            item(.settings, state)
        }
        // (slice 6) File's first item, where New Window was (emptied by Platform's macWindow): the Open panel, for an EQ file -
        // and (slice 7) Server settings' Save changes under it, above the system's Close Window
        CommandGroup(after: .newItem) {
            item(.importEQFile, state)
            Divider()
            item(.saveChanges, state)
        }
        // Edit's Find, in place of the system's Find, Spelling and Substitutions - there is no document to find in
        CommandGroup(replacing: .textEditing) {
            item(.find, state)
        }
        CommandGroup(replacing: .textFormatting) {}
        CommandGroup(after: .toolbar) {
            item(.refresh, state)
            // (the Mac's Row Size) under Refresh: the lists' rows Small, Medium or Large, a size at a time by ⌘+ and ⌘−
            Divider()
            Menu(MacMenu.Words.rowSize.titled) {
                rowSizes(state)
            }
            .disabled(state.visualizer)
            // (U5a) under Row Size: the list in front's columns that can hide, then Reset Columns - the submenu dimmed
            // with no such list in front
            Menu(MacMenu.Words.columns.titled) {
                columnItems(state)
            }
            .disabled(!MacMenu.columnsOpen(state))
            // (U4b) the album editor's: its five tabs by number, then queue mode's two steps - dimmed with no editor in
            // front
            let editor = MacMenu.editor(state)
            ForEach(Array(editor.enumerated()), id: \.offset) { (_: Int, section: [MacMenu.Item]) in
                Divider()
                editorItems(section)
            }
        }
        // (slice 3) the frame's: the sidebar, then the side panel's tabs (R3's four) - in View's sidebar place. Replacing it,
        // never beside it (slice 3's review, smoke-run): kept, the system's own Show Sidebar has ⌃⌘S too, and UIKit
        // throws at launch over the two. Enter Full Screen is a place of its own and stays (fn-F, and ⌃⌘F).
        CommandGroup(replacing: .sidebar) {
            let sections = MacMenu.view(state)
            ForEach(Array(sections.enumerated()), id: \.offset) { (index: Int, section: [MacMenu.Item]) in
                if index > 0 { Divider() }
                frameItems(section)
            }
        }
        CommandMenu(MacMenu.Words.controls.titled) {
            let sections = MacMenu.controls(state)
            ForEach(Array(sections.enumerated()), id: \.offset) { (index: Int, section: [MacMenu.Item]) in
                if index > 0 { Divider() }
                controls(section)
            }
        }
    }

    /// One section of Controls: buttons, Shuffle a tick, Repeat's three ticks in Repeat's submenu - and (A3) Autoplay a
    /// tick after it.
    @ViewBuilder private func controls(_ section: [MacMenu.Item]) -> some View {
        ForEach(section.filter { $0.command.repeatMode == nil && $0.command != .autoplay },
                id: \.command) { (each: MacMenu.Item) in
            if each.command == .shuffle {
                tick(each)
            } else {
                button(each)
            }
        }
        let repeats = section.filter { $0.command.repeatMode != nil }
        if !repeats.isEmpty {
            Menu(MacMenu.Words.repeatMenu.titled) {
                ForEach(repeats, id: \.command) { (each: MacMenu.Item) in tick(each) }
            }
            .disabled(repeats.allSatisfy { !$0.enabled })
        }
        ForEach(section.filter { $0.command == .autoplay }, id: \.command) { (each: MacMenu.Item) in tick(each) }
    }

    /// (Slice 3) One section of View's frame: Show/Hide Sidebar a button, each panel a tick.
    @ViewBuilder private func frameItems(_ section: [MacMenu.Item]) -> some View {
        ForEach(section, id: \.command) { (each: MacMenu.Item) in
            if each.command.panel != nil || each.command == .visualizer {
                tick(each)
            } else {
                button(each)
            }
        }
    }

    /// (U4b) One section of View's album editor: each tab a tick, the one shown ticked; Previous Album and Next Album
    /// buttons - (U6a) and with no editor in front, on the same keys, each section a tick, the one showing ticked; Back
    /// and Forward buttons.
    @ViewBuilder private func editorItems(_ section: [MacMenu.Item]) -> some View {
        ForEach(section, id: \.command) { (each: MacMenu.Item) in
            if each.command.tab != nil || each.command.section != nil {
                tick(each)
            } else {
                button(each)
            }
        }
    }

    /// (The Mac's Row Size) View > Row Size: Small, Medium and Large each a tick, the one chosen ticked; then Make
    /// Bigger and Make Smaller, buttons dimmed at their ends.
    @ViewBuilder private func rowSizes(_ state: MacMenu.State) -> some View {
        let sections = MacMenu.rowSize(state)
        ForEach(Array(sections.enumerated()), id: \.offset) { (index: Int, section: [MacMenu.Item]) in
            if index > 0 { Divider() }
            ForEach(section, id: \.command) { (each: MacMenu.Item) in
                if each.command.rowSize != nil {
                    tick(each)
                } else {
                    button(each)
                }
            }
        }
    }

    /// (U5a) View > Columns: each column of the list in front that can hide a tick, ticked while it shows - its words
    /// as the list's header draws them, titled there - then Reset Columns, a button, under a divider. (U6c-1, App
    /// Design's answer 5) And under Reset Columns, on a list whose default order has no column (Requests'), Default
    /// Order - as its header's right-click has it.
    @ViewBuilder private func columnItems(_ state: MacMenu.State) -> some View {
        let sections = MacMenu.columns(state)
        ForEach(sections.columns, id: \.key) { (column: MacMenu.ColumnItem) in
            Toggle(column.words, isOn: Binding(get: { column.ticked }, set: { (_: Bool) -> Void in toggle(column.key) }))
                .disabled(!column.enabled)
        }
        if !sections.columns.isEmpty { Divider() }
        button(sections.reset)
        if let order = MacMenu.defaultOrder(state) { button(order) }
    }

    /// (U5a) A column of the list in front shown or hidden, through its own store - while View > Columns can be used
    /// now, read again as the click lands.
    private func toggle(_ column: String) {
        guard MacMenu.columnsOpen(state) else { return }
        MacRefresh.shared.columnsInFront?.toggle(column)
    }

    private func item(_ command: MacMenu.Command, _ state: MacMenu.State) -> some View {
        button(MacMenu.item(command, state))
    }

    private func button(_ item: MacMenu.Item) -> some View {
        Button(item.words.titled) { perform(item.command) }
            .keyboardShortcut(Self.shortcut(item.shortcut))
            .disabled(!item.enabled)
    }

    private func tick(_ item: MacMenu.Item) -> some View {
        Toggle(item.words.titled, isOn: Binding(get: { item.ticked }, set: { (_: Bool) -> Void in perform(item.command) }))
            .keyboardShortcut(Self.shortcut(item.shortcut))
            .disabled(!item.enabled)
    }

    /// The click, as the player's own button does it - read again now, not as the menu was drawn.
    private func perform(_ command: MacMenu.Command) {
        let now = MacMenu.item(command, state)
        // (U6a's review, M1) and still this item's command: an item drawn a moment before its keys changed hands (the
        // editor came or went) does nothing - never what its key does now
        guard now.enabled, now.command == command else { return }
        switch command {
        case .settings:
            navigation.showSettings()
        // (U6a, App Design's answer 5) the page in front's own Find, its words selected - else the sidebar's search, as
        // before (Requests' too: its Artist and Album are a search by hand, not a Find)
        case .find:
            let up = navigation.macVisualizer
            navigation.macVisualizer = false
            if let find = MacRefresh.shared.findInFront {
                // (V4a's review) from the visualizer its field is still disabled: asked after FindFocus's wait
                if up {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(150))
                        MacRefresh.shared.findInFront?()
                    }
                } else {
                    find()
                }
            } else {
                navigation.find()
            }
        case .refresh:
            MacRefresh.shared.run()
        case .playPause:
            player.toggle()
        case .next:
            player.next()
        case .previous:
            player.previous()
        case .forward, .back:
            if let to = MacMenu.skip(command, from: player.shownPosition, length: player.duration) { player.seek(to: to) }
        case .shuffle:
            player.toggleShuffle()
        case .repeatOff, .repeatAll, .repeatOne:
            if let mode = command.repeatMode { player.setRepeat(mode) }
        // (Last.fm, A3) the Queue's chip's own call: off takes Autoplay's songs still to come out
        case .autoplay:
            player.setAutoplay(!player.autoplay)
        case .goToCurrentSong:
            if let track = player.current?.track, let route = PlayedAlbum.route(track, player: player) {
                navigation.openAlbum(route)
            }
        case .sidebar:
            navigation.macSidebarShown.toggle()
        // (R3) the side panel's tabs, the EQ's too: that tab shown closes the panel, another switches to it
        case .upNext, .lyrics, .info, .eq:
            if let panel = command.panel { navigation.togglePanel(panel) }
        case .visualizer:
            navigation.macVisualizer.toggle()
        case .importEQFile:
            navigation.openEQFile()
        // (the Mac's Row Size) the size chosen, or a step from the size kept now - kept on this Mac, every list redrawn
        case .smallRows, .mediumRows, .largeRows, .biggerRows, .smallerRows:
            MacRowSizeStore.shared.perform(command)
        // (slice 7) the save bar's own call: every draft at once, as they are now - (U4b) or, with the album editor in
        // front, its foot's own Apply
        case .saveChanges:
            if MacRefresh.shared.settingsInFront {
                serverSettings.save()
            } else {
                MacRefresh.shared.editorInFront?.apply(server.access.permissions)
            }
        // (U4b) the editor's tab, set as its tab button sets it
        case .releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab:
            if let part = command.tab { MacRefresh.shared.editorInFront?.choose(part) }
        // (U4b) queue mode's ‹ and Skip ›, through the host's own step and its "Discard changes?"
        case .previousAlbum:
            MacRefresh.shared.editorInFront?.step(-1)
        case .nextAlbum:
            MacRefresh.shared.editorInFront?.step(1)
        // (U5a) the list in front's widths back and every column it hid shown, through its own store
        case .resetColumns:
            MacRefresh.shared.columnsInFront?.reset()
        // (U6c-1) the list in front's default order put back, as its header's right-click puts it back
        case .defaultOrder:
            MacRefresh.shared.columnsInFront?.defaultOrder()
        // (U6a, App Design's answer 6) a section as it was left - its pages kept, never popped (the tab chosen again
        // would pop them: not here) - and Search with the cursor in the sidebar's search, its words selected
        case .librarySection, .searchSection, .requestsSection, .settingsSection:
            guard let section = command.section else { return }
            let tab = Self.tab(section)
            navigation.macVisualizer = false
            if navigation.tab != tab { navigation.select(tab) }
            if command == .searchSection { navigation.find() }
        // (U6a, answer 7) within the section showing: its top page popped, or Back's last page pushed again - read again
        // above as it lands, so a page holding its way back is never popped by a menu drawn before it held it
        case .goBack:
            MacHistoryStore.shared.back(navigation)
        case .goForward:
            MacHistoryStore.shared.forward(navigation)
        }
    }

    /// MacMenu's key as SwiftUI's.
    static func shortcut(_ shortcut: MacMenu.Shortcut?) -> KeyboardShortcut? {
        guard let shortcut else { return nil }
        let key: KeyEquivalent
        switch shortcut.key {
        case .character(let character): key = KeyEquivalent(character)
        case .space: key = .space
        case .rightArrow: key = .rightArrow
        case .leftArrow: key = .leftArrow
        }
        var modifiers: EventModifiers = []
        if shortcut.modifiers.contains(.control) { modifiers.insert(.control) }
        if shortcut.modifiers.contains(.option) { modifiers.insert(.option) }
        if shortcut.modifiers.contains(.shift) { modifiers.insert(.shift) }
        if shortcut.modifiers.contains(.command) { modifiers.insert(.command) }
        return KeyboardShortcut(key, modifiers: modifiers)
    }
}

/// Whether a text field has the cursor (the Mac's, slice 2): Space, ⌘→ and ⌘← are the field's meanwhile, off their
/// Controls items (MacMenu.yieldsToTyping) - so typing a space in Search never pauses the music. Read from UIKit's own
/// notices, every field and text view the app draws (SwiftUI's TextField, a search bar's field, the editors' text
/// views), and counted again each time the window comes to the front - a field that lost the cursor with no notice
/// (its window closed, the app in the background) never leaves the keys off; started at launch on the Mac only
/// (Platform.launching).
@MainActor
@Observable
final class TextEditing {
    static let shared = TextEditing()

    /// A field has the cursor now.
    private(set) var typing = false
    /// (U6a's review, L2) How many times a field has begun editing - read by Platform.selectAllSoon, to wait for the
    /// field it asks for rather than the one the cursor is leaving. Nothing draws from it.
    @ObservationIgnored private(set) var begun = 0

    @ObservationIgnored private let editing = NSHashTable<AnyObject>.weakObjects()
    @ObservationIgnored private var started = false

    func start() {
        guard !started else { return }
        started = true
        let notices: [(Notification.Name, Bool)] = [
            (UITextField.textDidBeginEditingNotification, true), (UITextField.textDidEndEditingNotification, false),
            (UITextView.textDidBeginEditingNotification, true), (UITextView.textDidEndEditingNotification, false),
        ]
        for (name, began) in notices {
            _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { (note: Notification) in
                let field = note.object as? NSObject
                MainActor.assumeIsolated { TextEditing.shared.changed(field, began: began) }
            }
        }
        _ = NotificationCenter.default.addObserver(forName: UIScene.didActivateNotification, object: nil,
                                                   queue: .main) { (_: Notification) in
            MainActor.assumeIsolated { TextEditing.shared.changed(nil, began: false) }
        }
    }

    private func changed(_ field: NSObject?, began: Bool) {
        if let field {
            if began { editing.add(field) } else { editing.remove(field) }
        }
        if began { begun &+= 1 }
        // a field gone without ending (its page closed) is let go by the table itself
        let now = editing.allObjects.contains { (each: AnyObject) -> Bool in (each as? UIResponder)?.isFirstResponder == true }
        if typing != now { typing = now }
    }
}

/// View > Refresh (⌘R, the Mac's, slice 2): the page shown asked again - each page's own phone pull (`pullToRefresh`) or,
/// where the phone's pull shuffles, its •••'s Refresh (`refreshCommand`). The page shown is the one that last appeared
/// and hasn't gone (a page pushed over another, a tab); one refresh at a time, Refresh dimmed while it is on its way.
///
/// A sheet leaves the page under it on screen - it never disappears - so each sheet's root says it is up (`macSheet`,
/// MacSheet): every page and sheet carries how many sheets deep it is drawn (the environment's `macSheetLevel`), and only
/// the deepest counts. A sheet with no Refresh of its own dims Refresh, and Settings…, Find and Go to Current Song with it
/// (`sheetUp`); a page inside the sheet that has one (Edit album's release page) is the page shown. Each page is its view's
/// own, held here weakly and let go with its view: one that never said it went (its window closed under it) can't
/// linger. Not let go as a scene comes or goes - on the Mac every sheet is a scene of its own (notes/ios.md "Every sheet
/// carries the app's models"), so a scene coming or going says nothing of the pages under it.
@MainActor
@Observable
final class MacRefresh {
    static let shared = MacRefresh()

    /// One page's Refresh, or a sheet's root: its action, as its view last drew it, and how many sheets deep it is.
    @MainActor
    final class Page {
        var action: (@MainActor () async -> Void)?
        /// Sheets deep: 0 on the tabs (and on Now Playing), 1 in a sheet over them, 2 in one over that.
        var level = 0
        /// A sheet's root (MacSheet), not a page with a Refresh.
        var sheet = false
        /// (Slice 7) A page of Server settings (MacSettingsPage), not a page with a Refresh: ⌘S's, never ⌘R's.
        var settings = false
        /// (U4b) The album editor's page (MacEditorPage), not a page with a Refresh: ⌘S's, ⌘1-⌘5's and ⌘[ ⌘]'s, never
        /// ⌘R's.
        var editor: (any MacEditorMenu)?
        /// (U5a) A list that offers hiding (MacColumnsFront), not a page with a Refresh: View > Columns', never ⌘R's or
        /// ⌘S's - its columns held weakly, the list holding this page.
        var list = false
        weak var columns: (any MacColumnsMenu)?
        /// (U6a) A page's Find (FindKeys), not a page with a Refresh: ⌘F's, never ⌘R's or ⌘S's - the cursor put in it,
        /// its words selected.
        var find: (@MainActor () -> Void)?
        /// Among the pages showing: let go here if its view goes without saying so.
        var listed = false

        nonisolated init() {}

        deinit {
            if listed { Task { @MainActor in MacRefresh.shared.letGo() } }
        }
    }

    /// One of the pages showing, held weakly: its view holds it.
    private struct Shown {
        weak var page: Page?
    }

    /// The pages showing with a Refresh, and the sheets up - the latest last.
    private var shown: [Shown] = []
    private var running = false

    /// Those still there.
    private var pages: [Page] { shown.compactMap { (each: Shown) -> Page? in each.page } }

    var state: MacMenu.Refresh {
        if running { return .running }
        return front?.action == nil ? .none : .ready
    }

    /// A sheet is up: the page under it out of reach.
    var sheetUp: Bool { deepest > 0 }

    /// How many sheets deep the deepest thing showing is.
    private var deepest: Int { pages.map { (page: Page) -> Int in page.level }.max() ?? 0 }

    /// The page shown: the latest page as deep as the deepest - none while a sheet with no Refresh is over the pages.
    /// (Slice 7) Server settings' pages aren't among them: ⌘R is as it was on them - (U4b) nor the album editor's, so
    /// Needs a look's ⌘R is its own beside the editor - (U6a) nor a page's Find.
    private var front: Page? {
        let deepest = self.deepest
        return pages.last { (page: Page) -> Bool in
            !page.sheet && !page.settings && page.editor == nil && !page.list && page.find == nil && page.level == deepest
        }
    }

    /// (U4b) The album editor showing, as deep as the deepest thing showing: none under a sheet (Compare covers, a file's
    /// every tag, any other), and none once its page is gone - a page pushed over it, another tab, the opening ended.
    /// Its page and the page holding it (Needs a look's, with its ⌘R) are one page: which of the two appeared last
    /// doesn't count.
    var editorInFront: (any MacEditorMenu)? {
        let deepest = self.deepest
        return pages.last { (page: Page) -> Bool in !page.sheet && page.editor != nil && page.level == deepest }?.editor
    }

    /// (Slice 7) A page of Server settings is the one in front: the latest page as deep as the deepest thing showing - a
    /// sheet's root aside - is one of its own. On the pages, or in the sheet that holds one (Set up Navidrome's); with any
    /// other sheet over it, or another page shown since, it isn't.
    var settingsInFront: Bool {
        let deepest = self.deepest
        return pages.last { (page: Page) -> Bool in
            !page.sheet && !page.list && page.find == nil && page.level == deepest
        }?.settings == true
    }

    /// (U6a, App Design's answer 5) The page in front's Find - the eight: Albums', Artists', Playlists', Downloaded's, the
    /// event log's, Library care's, Edit an album's folders' and (A4b) an artist page's search; and MBArtistView's box,
    /// whose ⌘F its page registers (ArtistFindCommandF) - as deep as the deepest thing showing: none under a sheet, and
    /// none once its page is gone (a page pushed over it, another tab). Only a Find registers, so a page in front with
    /// none leaves none - Edit > Find then goes to the sidebar's search, as before.
    var findInFront: (@MainActor () -> Void)? {
        let deepest = self.deepest
        return pages.last { (page: Page) -> Bool in !page.sheet && page.find != nil && page.level == deepest }?.find
    }

    /// (U5a) The list that offers hiding showing, as deep as the deepest thing showing - the latest of them: none under
    /// a sheet, and none once its lines are all gone (a page pushed over it, another tab). Only a list registers, so
    /// another page in front with no such list leaves none - the list it covered went as it was covered.
    var columnsInFront: (any MacColumnsMenu)? {
        let deepest = self.deepest
        return pages.last { (page: Page) -> Bool in !page.sheet && page.list && page.level == deepest }?.columns
    }

    func appeared(_ page: Page) {
        shown.removeAll { (each: Shown) -> Bool in each.page == nil || each.page === page }
        page.listed = true
        shown.append(Shown(page: page))
    }

    func went(_ page: Page) {
        page.listed = false
        shown.removeAll { (each: Shown) -> Bool in each.page == nil || each.page === page }
    }

    /// A page gone with its view, unsaid (its window closed under it): off the list, the menus drawn again.
    func letGo() {
        guard shown.contains(where: { (each: Shown) -> Bool in each.page == nil }) else { return }
        shown.removeAll { (each: Shown) -> Bool in each.page == nil }
    }

    func run() {
        guard !running, let page = front, page.action != nil else { return }
        running = true
        Task { @MainActor in
            await page.action?()
            running = false
        }
    }
}

/// How many sheets deep a view is drawn (MacRefresh): 0 on the tabs, one more inside each sheet's root (MacSheet).
private struct MacSheetLevel: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    var macSheetLevel: Int {
        get { self[MacSheetLevel.self] }
        set { self[MacSheetLevel.self] = newValue }
    }
}

/// A page's ⌘R while it shows (MacRefresh), as deep as it is drawn.
struct MacRefreshing: ViewModifier {
    let action: @MainActor () async -> Void
    @Environment(\.macSheetLevel) private var level
    @State private var page = MacRefresh.Page()

    func body(content: Content) -> some View {
        page.action = action
        page.level = level
        return content
            .onAppear { MacRefresh.shared.appeared(page) }
            .onDisappear { MacRefresh.shared.went(page) }
    }
}

/// A sheet's root (Platform's `macSheet`): up while it shows, one sheet deeper than what it was opened over - and so is
/// everything inside it.
struct MacSheet: ViewModifier {
    @Environment(\.macSheetLevel) private var level
    @State private var page = MacRefresh.Page()

    func body(content: Content) -> some View {
        page.sheet = true
        page.level = level + 1
        return content
            .environment(\.macSheetLevel, level + 1)
            .onAppear { MacRefresh.shared.appeared(page) }
            .onDisappear { MacRefresh.shared.went(page) }
    }
}

/// (Slice 7) A page of Server settings (Platform's `macSettingsPage`, on every page's frame): known to the menus while it
/// shows, as deep as it is drawn, so File > Save changes (⌘S) is its Save changes while it is the page in front
/// (MacRefresh.settingsInFront).
struct MacSettingsPage: ViewModifier {
    @Environment(\.macSheetLevel) private var level
    @State private var page = MacRefresh.Page()

    func body(content: Content) -> some View {
        page.settings = true
        page.level = level
        return content
            .onAppear { MacRefresh.shared.appeared(page) }
            .onDisappear { MacRefresh.shared.went(page) }
    }
}

/// (U4b - notes/ios.md "The Mac editor's keys (U4b)") The album editor as the menus reach it - MacAlbumEditor's own
/// (MacEditorKeys, the Mac's): what File's ⌘S, View's ⌘1-⌘5 and ⌘[ ⌘] read and do, each through the editor's own path.
/// Named here, the menus' side, so they never name the Mac's editor itself.
@MainActor
protocol MacEditorMenu: AnyObject {
    /// The editor as the menus draw it, for `permissions`: nil with no album in it, or no tab to show.
    func menu(_ permissions: Set<Access.Permission>) -> MacMenu.Editor?
    /// File's ⌘S: the foot's own Apply, only while its button's rule has it on.
    func apply(_ permissions: Set<Access.Permission>)
    /// View's ⌘1-⌘5: a tab chosen, as its button chooses it.
    func choose(_ part: AlbumEdit.Part)
    /// View's ⌘[ (-1) and ⌘] (1): queue mode's ‹ and Skip ›.
    func step(_ delta: Int)
}

/// (U5a - notes/ios.md "Columns that drag (U5a)") A list that offers hiding as the menus reach it - MacColumnList's own
/// (MacColumnsFront, the Mac's): what View > Columns draws and does, each through the list's own store. Named here, the
/// menus' side, so they never name the Mac's list itself.
@MainActor
protocol MacColumnsMenu: AnyObject {
    /// Its columns that can hide, each ticked while it shows, and whether anything of it is kept (MacColumns.menu).
    var menu: MacMenu.Columns { get }
    /// A column hidden if it shows, shown if it's hidden.
    func toggle(_ key: String)
    /// Reset Columns: its widths back and every column it hid shown.
    func reset()
    /// (U6c-1) Default Order: its default order put back - on a list whose default has no column (`menu.defaultOrder`
    /// says whether it has one); nothing on any other.
    func defaultOrder()
}

/// (U4b) The album editor's page (Platform's `macEditorPage`, on MacAlbumEditor): known to the menus while it shows, as
/// deep as it is drawn, so File's ⌘S, View's ⌘1-⌘5 and ⌘[ ⌘] are its while it is in front (MacRefresh.editorInFront).
struct MacEditorPage: ViewModifier {
    let keys: any MacEditorMenu
    @Environment(\.macSheetLevel) private var level
    @State private var page = MacRefresh.Page()

    func body(content: Content) -> some View {
        page.editor = keys
        page.level = level
        return content
            .onAppear { MacRefresh.shared.appeared(page) }
            .onDisappear { MacRefresh.shared.went(page) }
    }
}

/// The window can't be closed while it holds work a close would lose (the Mac's, slice 2): Edit album's changes, a
/// playlist's Edit with something changed (Platform's `keepsWindowOpen`). Close Window (⌘W) and the window's close
/// button are off meanwhile - the scene's own `isClosable` - and on again once nothing holds it: its Done, Discard or
/// Cancel, or the view holding it gone (a hold is let go with its view, so nothing gone can keep the window).
@MainActor
final class WindowWork {
    static let shared = WindowWork()

    /// One view's hold - the view's own, let go with it.
    @MainActor
    final class Holder {
        var on = false

        nonisolated init() {}

        deinit {
            Task { @MainActor in WindowWork.shared.apply() }
        }
    }

    private let holders = NSHashTable<Holder>.weakObjects()
    /// The windows shut here - the only ones opened again: a scene macOS made unclosable itself (a sheet's own, on the
    /// Mac) is never made closable.
    private let shut = NSHashTable<UIWindowScene>.weakObjects()
    private var started = false

    /// At launch on the Mac (Platform.launching): a window told as it comes.
    func start() {
        guard !started else { return }
        started = true
        for name in [UIScene.willConnectNotification, UIScene.didActivateNotification] {
            _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { (_: Notification) in
                MainActor.assumeIsolated { WindowWork.shared.apply() }
            }
        }
    }

    func hold(_ holder: Holder, _ on: Bool) {
        holder.on = on
        holders.add(holder)
        apply()
    }

    /// Every window shut while something holds work; those shut opened again once nothing does.
    func apply() {
        let holding = holders.allObjects.contains { (holder: Holder) -> Bool in holder.on }
        if holding {
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                guard let behaviors = scene.windowingBehaviors, behaviors.isClosable else { continue }
                behaviors.isClosable = false
                shut.add(scene)
            }
        } else {
            for scene in shut.allObjects {
                scene.windowingBehaviors?.isClosable = true
            }
            shut.removeAllObjects()
        }
    }
}

/// A view holding work (Platform's `keepsWindowOpen`): its hold kept in step with `on`.
struct WindowKeptOpen: ViewModifier {
    let on: Bool
    @State private var holder = WindowWork.Holder()

    func body(content: Content) -> some View {
        content
            .onAppear { WindowWork.shared.hold(holder, on) }
            .onChange(of: on) { (_: Bool, now: Bool) -> Void in WindowWork.shared.hold(holder, now) }
    }
}

/// The search field takes the cursor at Edit > Find (AppNavigation.find): once it shows - (slice 3) the desktop frame's
/// sidebar's field, a plain text field, its sidebar brought back first if it was put away. It was Search's own
/// navigation-bar field until slice 3, focused through SwiftUI's searchFocused (macOS 15 and later); a text field's
/// focus works on every macOS the app runs on.
struct FindFocus: ViewModifier {
    /// The field's focus - its own, so it knows when it has the cursor (the sidebar's clear button's Escape).
    let focused: FocusState<Bool>.Binding

    @Environment(AppNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .focused(focused)
            .task(id: navigation.findWanted) {
                guard navigation.findWanted else { return }
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                focused.wrappedValue = true
                navigation.findTaken()
                // (U6a) its words selected, as a Mac's Find selects them (⌘F, ⌘2)
                Platform.selectAllSoon()
            }
    }
}

/// (The Mac's Row Size) How tall every Mac list's rows are, as this Mac keeps it - the one place it is read and
/// changed. View > Row Size's ticks and steps (MacCommands' state and `perform`), the hidden ⌘= (RowSizeAlternateKey)
/// and the desktop frame, which hands `size` down to every list (the environment's `macRowSize`), all read it here, the
/// way the menus read TextEditing's and MacRefresh's: observed, so a change by any of them - the menu, ⌘+, ⌘= or ⌘− -
/// redraws the menu's tick and every list at once. Kept in UserDefaults under MacRowSize.storageKey: what this Mac
/// kept is read as it opens (nothing kept, or a value this build doesn't know, reads as Small - MacRowSize(saved:)),
/// and each choice is kept as it is made (MacMenu.choose). The iPhone never asks it.
@MainActor
@Observable
final class MacRowSizeStore {
    static let shared = MacRowSizeStore()

    /// The size every list draws its rows at now.
    private(set) var size: MacRowSize

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        size = MacRowSize(saved: defaults.string(forKey: MacRowSize.storageKey))
    }

    /// A Row Size item chosen - Small, Medium or Large by name, or a step from the size kept now - kept on this Mac and
    /// drawn: nothing at all for a step with no further to go.
    func perform(_ command: MacMenu.Command) {
        guard let chosen = MacMenu.choose(command, saved: defaults.string(forKey: MacRowSize.storageKey)) else { return }
        defaults.set(chosen.keep, forKey: MacRowSize.storageKey)
        size = chosen.size
    }
}

/// (The Mac's Row Size) Make Bigger's second key, ⌘= - drawn nowhere. View > Row Size's Make Bigger is drawn ⌘+ (MacMenu's
/// key), as Finder draws its own, and a US keyboard types that + as ⇧⌘=; this takes ⌘= - the same key without ⇧ - to
/// the same step (MacMenu.alternateKey), so the rows grow however ⌘+ is typed. A button the window holds but never shows
/// (none of its own words, nothing to see, nothing VoiceOver reads: the menu's item is what's read, and never a Tab
/// stop with the Mac's keyboard navigation on), on DesktopFrame - the main window's, so it answers while that window is
/// the key one; ⌘+ and ⌘− themselves are the menu's, and answer wherever the menu does. Dimmed at Large as the item is,
/// so the key does nothing there either. The same step as the item's own, through the same store.
struct RowSizeAlternateKey: ViewModifier {
    /// (V4a) The visualizer up: Row Size dimmed, this key with it.
    var visualizer = false

    func body(content: Content) -> some View {
        let state = MacMenu.State(rowSize: MacRowSizeStore.shared.size, visualizer: visualizer)
        return content
            .background {
                Button(action: bigger) {
                    Color.clear
                }
                .keyboardShortcut(MacCommands.shortcut(MacMenu.alternateKey(.biggerRows)))
                .disabled(!MacMenu.item(.biggerRows, state).enabled)
                .focusable(false)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
            }
    }

    /// Make Bigger's step from the size kept now: nothing at Large.
    private func bigger() {
        MacRowSizeStore.shared.perform(.biggerRows)
    }
}
