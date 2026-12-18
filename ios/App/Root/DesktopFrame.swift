import DeadwaxCore
import SwiftUI

/// The Mac's window, always (the Mac app, slice 3 - the Mac app's plan 1.2 and decision 3; notes/ios.md "The Mac app,
/// slice 3: the desktop frame"): the web's desktop frame (app-desktop.css, 2.1.35) in place of the iPhone's tabs.
///
/// - (The Mac redesign, R1 - notes/ios.md "The Mac redesign, slice R1: the frame and the shared pieces") The title
///   strip across the top (MacTitleStrip), under the window's traffic lights: the page in front's name (MacTitle), which
///   names the window too (Platform.nameWindow). The frame is laid under the title bar for it - the strip as tall as the
///   bar is, 28 at least (MacLook.titleHeight).
/// - The sidebar at the left (MacSidebarView), MacLook.sidebarWidth (220, the redesign's) wide, put away and back by
///   View > Hide Sidebar (⌃⌘S); its rule at its right its own. (U5b - notes/ios.md "The sidebar and the panel drag
///   (U5b)") Its right edge drags it 200 to 280 (FrameEdge), kept on this Mac (MacFrameStore), shown or hidden as it was
///   left (AppNavigation's `macSidebarShown`).
/// - The page: the tab the sidebar's rows lead to, as its stack stands (AppNavigation's four stacks, the iPhone's), in
///   the iPhone's TabView with its bar hidden - every tab's pages kept as the tabs keep them, only the one showing on
///   screen, so each page appears and goes as it does under the tab bar (⌘R's page, the counts, the event log's stream
///   all go by it). The Library's own top - its switch and its ••• - stays at the top of its page. (R1) Each stack is
///   the Mac's own (MacTabStack, the Mac's routes - MacRoutes), each tab's root its area's (MacLibrary, MacSearch,
///   MacRequests, MacSettings): the phone's pages until each slice redraws its own.
/// - (R1) The status bar under the page and its panel (MacStatusBar), while the page in front says something
///   (MacStatusItems); what a list on it selects is MacSelection's, for Info.
/// - The side panel - (R3) a dock of tabs, Queue, Lyrics, Info and EQ (Sources with a Get page), one at a time
///   (MacPanel, MacDock) - a third column 400 wide in a window 1280 wide or more, a drawer over the page's right
///   edge below that (MacFrame.panelStyle); drawn in one place either way, so crossing 1280 keeps it as it is. Never modal: a drawer lies over the page's edge, the rest of the page and the
///   sidebar still answer. Opening an album from the player puts a drawer away (AppNavigation.openAlbum). (U5b) Its left
///   edge drags it 400 to 520, kept on this Mac; it is a column while the page keeps beside it what it keeps at the
///   default widths in a 1280 window (MacFrameSizes.panelStyle, the Mac's crossing), and a drawer never leaves less than
///   200 of the page (MacFrameSizes.panelDrawn). Its tab is kept too, and opens again with the app (never Sources).
/// - The player bar along the foot (PlayerBar), always: "Nothing playing" while nothing is queued.
/// - (V4a - notes/ios.md "Mac visualizers, V4a: the button") The visualizer, drawn here alone: over the sidebar, the page,
///   the panel and the status bar, which take no click, key or focus and say nothing meanwhile, kept as they were; the
///   title strip says "Visualizer" over it, the bar works under it. A field's cursor is let go as it opens.
/// - (The Mac's Row Size) Every list's rows as tall as View > Row Size says (Small, Medium or Large, kept on this Mac -
///   MacRowSizeStore): the one choice handed down to all of them (the environment's `macRowSize`), so they change
///   together; and Make Bigger's second key, ⌘=, held here (RowSizeAlternateKey), so it answers in the main window.
///
/// Now Playing never opens here (MacFrame.opensNowPlaying, decision 5): nothing in the frame opens it, and should
/// anything ask, it is put back at once. The sheets MainTabs presents over the tabs are presented over the frame: Add to
/// a playlist and Edit album - and not the EQ (R3's review), which is the dock's EQ tab here, a shared file's preview
/// over it. What MainTabs watches, this watches: the downloads RequestsModel paces its poll by, Needs a look's count
/// after a managing write.
struct DesktopFrame: View {
    @Environment(PlayerModel.self) private var player
    @Environment(AppNavigation.self) private var navigation
    @Environment(RequestsModel.self) private var requests
    @Environment(ServerModel.self) private var server
    @Environment(QueueCountModel.self) private var queueCount
    @Environment(PlaylistsModel.self) private var playlists
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale

    /// The window's width: how a panel is drawn (MacFrame.panelStyle).
    @State private var width: Double = MacFrame.openingWidth
    /// (Slice 7) And its height, under the title bar: with the width, Edit album's sheet's size (MacFrame.sheetSize).
    @State private var height: Double = MacFrame.openingHeight
    /// (The Mac redesign, R1) The window's title bar's height, the frame laid under it: the title strip's.
    @State private var titleBar: CGFloat = 0
    /// (R1) The page in front's facts for the status bar, and what its list selects.
    @State private var status = MacStatusItems()
    @State private var selection = MacSelection()
    /// (R1) The Library switch's order, as this Mac keeps it (LibraryView's own): where the app is, for the title.
    @AppStorage(LibraryPages.storageKey) private var savedOrder = ""
    /// (U5b - notes/ios.md "The sidebar and the panel drag (U5b)") While an edge is dragged, its width under the pointer -
    /// the only thing that changes as it moves: the frame's widths alone, drawn from here, and kept (MacFrameStore) once,
    /// as the drag ends. Nil while nothing is dragged.
    @State private var sidebarDrag: Double?
    @State private var panelDrag: Double?
    /// (U5b, App Design's answer 16) The edge the pointer is over: its rule lit, as it is while it drags.
    @State private var overEdge: FrameEdge.Part?

    /// (U5b, answer 15) The panel's place - the Mac's own crossing, counting the sidebar's width whether it shows or not:
    /// at the default widths, MacFrame.panelStyle(width:)'s.
    private var style: MacFrame.PanelStyle {
        MacFrameSizes.panelStyle(width: width, sidebar: sidebarWidth, panel: panelWidth)
    }

    /// (U5b) The sidebar's width drawn: a drag's while one runs, else as this Mac keeps it.
    private var sidebarWidth: Double { sidebarDrag ?? frameSizes.sidebarWidth }

    /// (U5b, answer 14) The panel's width drawn: a drag's while one runs, else as this Mac keeps it - as a drawer never
    /// leaving less than 200 of the page, never below 400 (what's kept stays as it was).
    private var panelWidth: Double {
        MacFrameSizes.panelDrawn(panelDrag ?? frameSizes.panelWidth, page: pageWidth)
    }

    /// (U5b) The page beside the sidebar - what a drawer lies over: the window less the sidebar while it shows.
    private var pageWidth: Double {
        MacFrameSizes.page(window: width, sidebar: sidebarWidth, shown: navigation.macSidebarShown)
    }

    /// (U5b) The two widths as this Mac keeps them - read here alone.
    private var frameSizes: MacFrameStore { MacFrameStore.shared }

    var body: some View {
        @Bindable var navigation = navigation
        let panel = navigation.macPanel
        let bare = navigation.macVisualizer && VisualAsks.shared.bare   // (V4c) full screen's bare picture
        VStack(spacing: 0) {
            MacTitleStrip(title: title, height: strip).bared(bare)
            HStack(spacing: 0) {
                if navigation.macSidebarShown {
                    MacSidebarView()
                        .frame(width: CGFloat(sidebarWidth))
                        // (U5b) its right edge drags it, the strip inside it over its rule (MacSidebarView untouched)
                        .overlay(alignment: .trailing) { sidebarEdge }
                }
                // (slice 3's review) the panel in one place whichever way it's drawn - over the page's edge or in a
                // column the page makes room for - so a window crossing 1280 keeps it as it was (Up Next's Edit, the
                // lyrics followed), never draws it afresh
                VStack(spacing: 0) {
                    page
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // (R3) the dock, whichever of its tabs shows - (U5b) as wide as it is drawn, 400 to 520
                        .padding(.trailing, MacDock.makesRoom(style, panel) ? CGFloat(panelWidth) + hairline : 0)
                        .overlay(alignment: .trailing) {
                            if let panel {
                                HStack(spacing: 0) {
                                    rule
                                    MacPanel(tab: panel, width: panelWidth)
                                }
                                // (the panel review's R19) the drawer's own drop, as dark as it always was
                                .shadow(color: MacDock.liesOver(style, panel) ? Self.drawerDrop : Color.clear,
                                        radius: MacDock.liesOver(style, panel) ? 16 : 0)
                                // (U5b) its left edge drags it, the strip inside it from its rule
                                .overlay(alignment: .leading) { panelEdge }
                            }
                        }
                    // (R1) the status bar under the page and the panel, while the page in front says something
                    if let items = status.shown {
                        MacStatusBar(items: items)
                    }
                }
            }
            .disabled(navigation.macVisualizer)
            .allowsHitTesting(!navigation.macVisualizer)
            .accessibilityHidden(navigation.macVisualizer)
            .overlay {
                if navigation.macVisualizer { VisualizerCover(debug: false) }
            }
            .frame(maxHeight: .infinity)
            PlayerBar().bared(bare)
        }
        // (R1) under the title bar, the strip where its gradient can't be: the bar's height read, the strip as tall
        .ignoresSafeArea(.container, edges: .top)
        .onGeometryChange(for: CGFloat.self) { (frame: GeometryProxy) -> CGFloat in
            frame.safeAreaInsets.top
        } action: { (now: CGFloat) -> Void in
            titleBar = now
        }
        .onChange(of: title, initial: true) { (_: String, now: String) -> Void in
            Platform.nameWindow(now)
        }
        .environment(status)
        .environment(selection)
        // (the Mac's Row Size) every list's rows at View > Row Size's height, as this Mac keeps it (MacRowSizeStore,
        // which the menus read too) - and Make Bigger's second key, ⌘= (MacCommands' menu draws ⌘+)
        .environment(\.macRowSize, rowSize)
        .modifier(RowSizeAlternateKey(visualizer: navigation.macVisualizer))
        // (U6a) Escape lets go the selection of the list in front, while it is the selection's; and Forward's pages
        // kept for each section, from its stack
        .background { DeselectKey() }
        .macHistory()
        .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
            Double(frame.size.width)
        } action: { (now: Double) -> Void in
            width = now
        }
        .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
            // (R1) the frame is laid under the title bar now: its height under it is what it is less the strip's
            Double(frame.size.height - max(CGFloat(MacLook.titleHeight), frame.safeAreaInsets.top))
        } action: { (now: Double) -> Void in
            height = now
        }
        .onChange(of: navigation.macVisualizer) { (_: Bool, up: Bool) -> Void in
            guard up else { return }
            MacResizeCursor.letGoAll()   // (V4a's review) a pointer resting on an edge or a column rule: the arrow back
            let letGo = #selector(UIResponder.resignFirstResponder)   // a field's cursor alone: lists' keys are gated
            if TextEditing.shared.typing { UIApplication.shared.sendAction(letGo, to: nil, from: nil, for: nil) }
        }
        .onChange(of: style, initial: true) { (_: MacFrame.PanelStyle, now: MacFrame.PanelStyle) -> Void in
            navigation.macPanelStyle = now
        }
        // Add to a playlist and Edit album, over the frame as they are over the tabs (MainTabs). (R3's review) No EQ sheet:
        // a shared file's EQ is the dock's EQ tab, its preview over it (SharedEQFile, DockEQ) - one EQ, never a second
        .appSheet(item: $navigation.playlistPick) { (request: PlaylistPickRequest) in
            // (the panel review's R19) a sheet's window is outside the frame's `macRowSize`: its rows' size handed in
            PlaylistPicker(request: request)
                .environment(\.sheetRowSize, SheetRowSize(height: CGFloat(rowSize.rowHeight),
                                                          cover: CGFloat(rowSize.cover)))
                .macSheet()
        }
        .appSheet(item: $navigation.albumEdit, onDismiss: { navigation.editorDismissed() }) { (request: AlbumEditRequest) in
            // (slice 7) its pages at the readable width, as tall as the window leaves: never past the window's edges
            EditAlbumSheet(request: request)
                .macSheet()
                .sizedSheet(MacFrame.sheetSize(width: width, height: height))
        }
        .onChange(of: navigation.nowPlayingShown, initial: true) { (_: Bool, shown: Bool) -> Void in
            //? Now Playing never opens on the Mac (MacFrame.opensNowPlaying): nothing here opens it, nor stays opened
            if shown && !MacFrame.opensNowPlaying(Platform.device) { navigation.nowPlayingShown = false }
        }
        .onChange(of: player.hasQueue) { (_: Bool, queued: Bool) -> Void in
            // nothing queued: the Queue and Info go with the queue, Lyrics and the EQ stay - (R3) and Info stays about a
            // row selected (MacDock.afterQueueEnds)
            if !queued { navigation.queueEnded() }
        }
        .onChange(of: selection.subject != nil, initial: true) { (_: Bool, selected: Bool) -> Void in
            // (R3) what the menus read: Info opens about a row selected with nothing queued (MacMenu)
            navigation.macSelected = selected
        }
        .onChange(of: watching, initial: true) { (_: Watching, now: Watching) -> Void in requests.watch(now) }
        .onAppear { requests.watch(watching) }
        .onDisappear { requests.watch(.hidden) }
        .onChange(of: navigation.managingWrites) { (_: Int, _: Int) -> Void in queueCount.changed() }
        .onChange(of: scenePhase) { (_: ScenePhase, phase: ScenePhase) -> Void in queueCount.scene(phase) }
        .onChange(of: Managing.asksQueueSummary(server.access.permissions)) { (_: Bool, asks: Bool) -> Void in
            if asks { queueCount.changed() }
        }
        .onChange(of: server.signInOver == nil) { (_: Bool, clear: Bool) -> Void in
            if clear { queueCount.changed() }
        }
    }

    /// The page showing: the tab the sidebar leads to, its stack as it stands - the Library's with its own top. (Slice
    /// 3's review) The iPhone's TabView, its bar hidden (TabStack hides it on every stack, as on the iPhone, where the
    /// app draws its own): each tab's pages are kept as the tabs keep them - a playlist's Edit, Find's words, a list's
    /// place - while only the tab showing is on screen, so its pages appear and go as they do under the tab bar.
    private var page: some View {
        let paths = Bindable(navigation)
        return TabView(selection: Binding(get: { navigation.tab }, set: { (tab: AppTab) -> Void in navigation.select(tab) })) {
            MacTabStack(path: paths.library, ownTop: true) { MacLibrary.root() }
                .tag(AppTab.library)
            MacTabStack(path: paths.search) { MacSearch.root() }
                .tag(AppTab.search)
            MacTabStack(path: paths.requests) { MacRequests.root() }
                .tag(AppTab.requests)
            MacTabStack(path: paths.you) { MacSettings.root() }
                .tag(AppTab.you)
        }
    }

    /// (The Mac redesign, R1) The title strip's height: the title bar's, 28 at least (dw.css's .titlebar).
    private var strip: CGFloat {
        max(CGFloat(MacLook.titleHeight), titleBar)
    }

    /// (The Mac redesign, R1) The title strip's words and the window's name: the page in front's (MacTitle).
    private var title: String {
        if navigation.macVisualizer { return MacMenu.Words.visualizer }
        return MacTitle.title(navigation, personal: server.access.hasLibrary, savedOrder: savedOrder, playlists: playlists.list)
    }

    /// What the app is looking at, as far as downloads go (MainTabs' own): nothing in the background or under the
    /// sign-in; the page showing at its root - Now Playing is never over it here.
    private var watching: Watching {
        let tab: String
        switch navigation.tab {
        case .requests: tab = "requests"
        case .library: tab = "library"
        case .search: tab = "search"
        case .you: tab = "you"
        }
        return RequestsWatch.watching(shown: scenePhase != .background && server.signInOver == nil, tab: tab,
                                      depth: navigation.shownStack.count, sheetOpen: false)
    }

    /// View > Row Size, as this Mac keeps it (MacRowSizeStore, which the menus read too) - read here alone.
    private var rowSize: MacRowSize { MacRowSizeStore.shared.size }

    // MARK: the edges that drag (U5b)

    /// (U5b, App Design's answers 13, 16 and 19) The sidebar's right edge: dragged, it follows the pointer from 200 to
    /// 280 - the page beside it following - and is kept as it is let go; VoiceOver adjusts it 10 at a time. (U5b's
    /// review, fix 1) A drag cancelled - ⌃⌘S putting the sidebar away under it - keeps nothing and lets its width go.
    /// (Fix 2) It has no cap - drawn at the width kept in every window - so the store's own "nothing written when it is
    /// as it was" keeps only a width it moved to.
    private var sidebarEdge: some View {
        FrameEdge(part: .sidebar, lit: overEdge == .sidebar || sidebarDrag != nil,
                  value: MacFrameSizes.Words.points(sidebarWidth), over: $overEdge,
                  dragged: { (by: Double) -> Void in
                      sidebarDrag = MacFrameSizes.sidebarDragged(from: frameSizes.sidebarWidth, by: by)
                  },
                  ended: { (by: Double) -> Void in
                      frameSizes.keep(sidebar: MacFrameSizes.sidebarDragged(from: frameSizes.sidebarWidth, by: by))
                      sidebarDrag = nil
                  },
                  cancelled: { () -> Void in
                      sidebarDrag = nil
                  },
                  stepped: { (wider: Bool) -> Void in
                      frameSizes.keep(sidebar: MacFrameSizes.sidebarStepped(from: frameSizes.sidebarWidth, wider: wider))
                  })
    }

    /// (U5b, answers 14, 16 and 19) The side panel's left edge: dragged, it follows the pointer from 400 to 520 - and,
    /// as a drawer, only as far as leaves 200 of the page - and is kept as it is let go, as drawn; VoiceOver adjusts it
    /// 10 at a time. Dragged from the width drawn as it began. (U5b's review, fix 1) A drag cancelled - the panel closed
    /// under it (Escape, its tab's key, the Queue ending) - keeps nothing and lets its width go. (Fix 2) A drag or a step
    /// keeps only a width it moved to (MacFrameSizes.panelKept): one ending where it began - a drawer held at its cap -
    /// leaves the width kept as it was.
    private var panelEdge: some View {
        let drawn = MacFrameSizes.panelDrawn(frameSizes.panelWidth, page: pageWidth)
        return FrameEdge(part: .panel, lit: overEdge == .panel || panelDrag != nil,
                         value: MacFrameSizes.Words.points(panelWidth), over: $overEdge,
                         dragged: { (by: Double) -> Void in
                             panelDrag = MacFrameSizes.panelDragged(from: drawn, by: by, page: pageWidth)
                         },
                         ended: { (by: Double) -> Void in
                             let to = MacFrameSizes.panelDragged(from: drawn, by: by, page: pageWidth)
                             if let moved = MacFrameSizes.panelKept(to, drawn: drawn) {
                                 frameSizes.keep(panel: moved)
                             }
                             panelDrag = nil
                         },
                         cancelled: { () -> Void in
                             panelDrag = nil
                         },
                         stepped: { (wider: Bool) -> Void in
                             let to = MacFrameSizes.panelStepped(from: drawn, wider: wider, page: pageWidth)
                             if let moved = MacFrameSizes.panelKept(to, drawn: drawn) {
                                 frameSizes.keep(panel: moved)
                             }
                         })
    }

    /// (R19's review) The drawer's shadow over the page: black at 0.2, the old palette's well's very value, named here -
    /// DWPalette's buttonDrop is a button's 1-px drop, more than twice as dark.
    private static let drawerDrop = Color.black.opacity(0.2)

    /// --dw-frame-border, a hairline down the panel's edge. (R19) The look's `--frame`, the very colour.
    private var rule: some View {
        DWPalette.frame
            .frame(width: hairline)
            .accessibilityHidden(true)
    }

    /// One pixel, in points.
    private var hairline: CGFloat {
        1 / max(displayScale, 1)
    }
}

/// (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answers 1 and 2 of 4 Dec) Escape letting go
/// the selection of the list in front (MacDeselect): a button the window holds but never shows (none of its own words,
/// nothing to see, nothing VoiceOver reads, never a Tab stop - RowSizeAlternateKey's and DockEscapeKey's way), pressed by
/// Escape whenever MacFrame.escape says Escape is the selection's - after a field with the cursor, before the side panel
/// and a playlist's Edit Cancel - and stood aside while a page in the dock holds Escape itself, or a sheet is up (whose
/// own Close has it). On the main window, so it answers while that window is the key one; one owner at a time, as each
/// owner reads the same rule. Lets the row go, Info back on the song playing; the next Escape is the panel's.
private struct DeselectKey: View {
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        Button(action: { MacDeselect.shared.letGo() }) {
            Color.clear
        }
        .escapeCloses(!MacDeselect.shared.dockHolds && !MacRefresh.shared.sheetUp
                      && MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer,
                                         selected: MacDeselect.shared.holding, panel: navigation.macPanel) == .selection)
        .focusable(false)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }
}

/// (The sidebar and the panel drag, U5b - App Design's answers 13-16 and 19 of 4 Dec; notes/ios.md "The sidebar and the
/// panel drag (U5b)") The strip over the sidebar's right edge or the side panel's left one, MacLook.edgeHandle wide and
/// as tall as the part, that drags it. It lies inside the part it sizes, from its rule - the sidebar's last 8 are its own
/// padding, the panel's first 8 its tabs' and pages' inset - so nothing of the page's is under it, nor any of the
/// sidebar's rows, nor the panel's tabs or controls. (U5b's review) But the panel's first 8 points are the strip's: a
/// Queue row's cell gives it its empty inset, and a docked Lyrics line - LyricsView's Button, its hit area and its lit
/// fill running from the panel's edge (phone-shared, untouched) - its first 8 points. Its words lie well inside.
///
/// - Under the pointer, and while it drags, its rule is lit: drawn in the selection's edge colour (DWPalette.selbd), the
///   part's whole height (`.onHover`, as the Queue's keys hear the pointer), and one point wide over whatever rule lies
///   under it - the panel's a hairline, the sidebar's a point. (App Design, U5b's review) Both edges light alike, at the
///   more visible width. (11 Dec, James's word overruling U5b's "no resize pointer") And the resize cursor, over it and
///   through its drag: AppKit's, as Catalyst has none of its own (Platform's MacResizeCursor) - let go in `letGo()`.
/// - A drag in the window's own space (`.global`), so the strip moving with the edge never moves the drag; reported as
///   the pointer's travel since it began, which the frame turns into a width (MacFrameSizes). A press that doesn't move
///   is no drag (minimumDistance 1): a click does nothing, and there is no double-click.
/// - (U5b's review, fix 1) The travel is held in `@GestureState` too, which SwiftUI puts back to nil however the drag
///   stops - let go (after `ended` has kept its width) or cancelled, when no `ended` comes - and the strip reports
///   that as `cancelled`: the edge unlit and the part's drag width let go. A strip taken away mid-drag (the panel
///   closed, the sidebar put away) hears nothing more, so its going says the same.
/// - To VoiceOver one adjustable element: its name and its width, a step wider or narrower at a time.
struct FrameEdge: View {
    /// Which edge.
    enum Part: Hashable {
        case sidebar, panel
    }

    let part: Part
    let lit: Bool
    /// Its width now, as VoiceOver reads it.
    let value: String
    @Binding var over: Part?
    /// The pointer's travel since the drag began, to the right positive - as it moves, and as it lets go.
    let dragged: (Double) -> Void
    let ended: (Double) -> Void
    /// (Fix 1) The drag over without being let go - or over at all, after `ended`: the part's drag width let go.
    let cancelled: () -> Void
    /// VoiceOver's adjust: a step wider (true) or narrower.
    let stepped: (Bool) -> Void
    /// (Fix 1) The pointer's travel while a drag runs: nil again - SwiftUI's own doing - as it is let go or cancelled.
    @GestureState private var travel: Double?

    var body: some View {
        ZStack(alignment: part == .sidebar ? .trailing : .leading) {
            Color.clear
                .frame(width: CGFloat(MacLook.edgeHandle))
                .contentShape(Rectangle())
                .onHover { (inside: Bool) -> Void in
                    if inside {
                        over = part
                    } else if over == part {
                        over = nil
                    }
                }
                // (11 Dec) the resize cursor, held at every move - let go as the pointer leaves, unless it drags
                .onContinuousHover { (phase: HoverPhase) -> Void in
                    MacResizeCursor.hover(part, phase, dragging: travel != nil)
                }
                .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .updating($travel) { (drag: DragGesture.Value, held: inout Double?, _: inout Transaction) -> Void in
                        held = Double(drag.translation.width)
                        // held through the drag, on the strip or slipped off it
                        MacResizeCursor.hold(part)
                    }
                    .onChanged { (drag: DragGesture.Value) -> Void in dragged(Double(drag.translation.width)) }
                    .onEnded { (drag: DragGesture.Value) -> Void in ended(Double(drag.translation.width)) })
            if lit {
                DWRule(colour: DWPalette.selbd, vertical: true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxHeight: .infinity)
        // (fix 1) the travel back to nil: the drag let go or cancelled - unlit, its drag width let go
        .onChange(of: travel == nil) { (_: Bool, released: Bool) -> Void in
            if released { letGo() }
        }
        // put away under the pointer (⌃⌘S, a tab's key, Escape), it hears no leaving and no cancel: the same
        .onDisappear { letGo() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(part == .sidebar ? MacFrameSizes.Words.sidebar : MacFrameSizes.Words.panel)
        .accessibilityValue(value)
        .accessibilityAdjustableAction { (direction: AccessibilityAdjustmentDirection) -> Void in
            switch direction {
            case .increment: stepped(true)
            case .decrement: stepped(false)
            @unknown default: break
            }
        }
    }

    /// (Fix 1) A drag over, however it stopped, or the strip gone: unlit - lit again only as the pointer enters - and
    /// the part's drag width let go (`cancelled`; a drag let go has kept its width first, in `ended`).
    private func letGo() {
        if over == part { over = nil }
        MacResizeCursor.letGo(part)
        cancelled()
    }
}

/// (The panel review's R19 - notes/ios.md "The panel review, R19: Get, and old type left in redrawn pages (2026-11-27)")
/// View > Row Size's row height and cover side as plain numbers, for the sheet the frame puts up over itself (Add to a
/// playlist): a sheet's window is outside the frame's `macRowSize`, so the frame hands these in, and a shared file reads
/// them without naming the Mac's store. Nil wherever no frame did (the phone), where the sheet's own sizes hold.
struct SheetRowSize: Equatable {
    let height: CGFloat
    let cover: CGFloat
}

extension EnvironmentValues {
    @Entry var sheetRowSize: SheetRowSize? = nil
}
