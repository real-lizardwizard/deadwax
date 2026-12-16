import DeadwaxCore
import SwiftUI

/// The desktop frame's side panel (the Mac app, slice 3 - the Mac app's plan 1.2; the web's app/SidePanel.tsx) - since
/// the Mac redesign's R3 (notes/ios.md "The redesign, slice R3: the side panel's tabs; the Now Playing sheet") a dock
/// of folder tabs (MacFolderTabs, dw.css's .tabs): Queue, Lyrics, Info and EQ, and Sources while a Get page is open,
/// one at a time (AppNavigation.macPanel, MacDock.toggled) - the bar's Lyrics and Queue, the •••'s Info and EQ, View's
/// four (⌥⌘U, ⌥⌘L, ⌘I, ⌥⌘E) and a tab clicked open and switch it. As wide as the frame hands it (`width`: 400 to 520, kept
/// on this Mac - U5b, notes/ios.md "The sidebar and the panel drag (U5b)"): a column of its own beside the page in a
/// window wide enough, a drawer over the page's right edge below that (MacFrameSizes.panelStyle).
/// Never modal: the page, the sidebar and the bar take their clicks while it shows.
///
/// Each tab's page: the Queue (UpNextScreen), Lyrics (LyricsPanel), Info about the row selected on the page in front,
/// else the song playing (DockInfo), the EQ the EQ page of the output now on the dock's own stack (DockEQ), a shared
/// file's preview over it, and Sources (R7's) the Get the album you don't have asked for (MacSourcesTab). (R3's review) A
/// tab with nothing to be about - the Queue with nothing queued, Info with nothing selected and nothing playing - says
/// "Nothing playing" in its page's place (MacDock.empty, DockEmpty).
///
/// (The panel review's R16 - notes/ios.md "The panel review, R16: the Mac's dock tabs (2026-11-26)"; James, 26 Nov:
/// "on mac, if i go to "info" next to the play bar, everything is still rounded") No tab's page has a system bar, a
/// title or a Done: it starts right under the folder tabs, its own controls in a DockHeader, a page pushed inside it
/// with DockBack in place of the system's back. (R16's review) The EQ alone kept its bar, root and pages, until (the
/// panel review's R17) its root drew its own header - its ••• (Rename…, Back to AutoEq's) beside Output and EQ on - and
/// its pages DockBack. The panel closes with Escape - this view's own key (DockEscapeKey), through MacFrame.escape, the
/// main window's one owner, as the dock's old Done's key had it - with
/// the tab's View key, or (R19) a click on the open tab (MacDock.clicked). A page that has an Escape of its own for now
/// says so (`dockHoldsEscape`), and the panel's key stands aside while it does: (R19) Sources while its words are
/// edited - its open tab's click doing nothing then too. (U3b, 3 Dec) The Queue held it while in Edit, for its Done;
/// the Mac's Queue has no Edit now, so Escape there is the panel's, as on every other tab.
///
/// (Speed B, fix 8 - notes/ios.md "Speed B: what's redrawn (4 Dec)") Lyrics, Info and Sources are kept when another tab
/// is switched to, hidden under it (DockLayer), so switching back finds each as it was - nothing made or asked again -
/// for as long as it is about what it was as it last showed: the song playing, the row selected, its Get's search
/// (MacDock.Kept, MacDock.About). The moment that changes a hidden tab is let go, and made afresh - asking as it always
/// did - when it shows again: a kept tab is never the last song's or the last row's. The Queue and the EQ are made as
/// they are shown, as before.
struct MacPanel: View {
    let tab: MacDock.Tab
    /// (U5b) Its width, the frame's: as this Mac keeps it, or a drag's while one runs (DesktopFrame).
    let width: Double

    @Environment(AppNavigation.self) private var navigation
    @Environment(PlayerModel.self) private var player
    @Environment(MacSelection.self) private var selection: MacSelection?
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(GetSettingsModel.self) private var settings
    /// (R16) The pages in it holding Escape for now.
    @State private var holds = DockEscapeHolds()
    /// (Speed B) The tabs kept hidden while another shows, each with what it was about as it last showed.
    @State private var kept = MacDock.Kept()

    var body: some View {
        let moment = MacDock.Kept.Moment(showing: tab, about: about)
        VStack(spacing: 0) {
            MacFolderTabs(tabs: MacDock.tabs(getOpen: navigation.macGetOpen), words: MacDock.Words.tab,
                          chosen: Binding(get: { tab }, set: { (chosen: MacDock.Tab) -> Void in clicked(chosen) }),
                          spoken: MacDock.Words.spoken)
            //? the tab chosen is the page shown - or its words, with nothing for it to be about - and (Speed B) under it
            //? each kept tab still about what it was, drawn but never seen, read or keyed (DockLayer): one tab's page
            //? showing at a time, each layer the same page across switches (identified by its tab)
            ZStack {
                ForEach(kept.drawn(moment), id: \.self) { (each: MacDock.Tab) in
                    layer(each)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .modifier(DockLayer(shown: each == tab))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            //? (Speed B) a tab switched, a song changed, a row selected, a search answered: hidden tabs about something
            //? else let go, the tab showing kept with what it is about now - and the tab just hidden let go while a
            //? field has the cursor, so no hidden page keeps it
            .onChange(of: moment, initial: true) { (was: MacDock.Kept.Moment, now: MacDock.Kept.Moment) -> Void in
                kept.moved(from: was, to: now, typing: TextEditing.shared.typing)
            }
        }
        //? (R16) Escape: the panel put away, unless a page in it holds its own for now
        .background { DockEscapeKey(held: holds.any) }
        .environment(holds)
        .environment(\.inSidePanel, true)
        .frame(width: CGFloat(width))
        .frame(maxHeight: .infinity)
        .background(DWPalette.panel)
        // (U6a) a page in it holding Escape keeps it from a selection's key too (DesktopFrame's DeselectKey)
        .onChange(of: holds.any, initial: true) { (_: Bool, now: Bool) -> Void in MacDeselect.shared.dockHolds = now }
        .onDisappear { MacDeselect.shared.dockHolds = false }
    }

    /// (R19 - James's decision 1, 26 Nov: "a click on the open tab") A folder tab clicked: the open one puts the panel
    /// away, another is switched to (MacDock.clicked, a tab's key's rule) - but Sources' open tab does nothing while its
    /// words are edited, as Escape does nothing then: the Get's own `edited`, the very one MacSourcesTab holds Escape by.
    private func clicked(_ chosen: MacDock.Tab) {
        let edited = navigation.macSources?.request.search.edited ?? false
        if let now = MacDock.clicked(tab, chosen, getOpen: navigation.macGetOpen, sourcesEdited: edited) {
            navigation.showPanel(now)
        } else {
            navigation.closePanel()
        }
    }

    /// A tab's layer: its page, or its words with nothing for it to be about (MacDock.empty) - `tab` the layer's own, the
    /// one showing or one kept under it.
    @ViewBuilder private func layer(_ tab: MacDock.Tab) -> some View {
        if let words = MacDock.empty(tab, playing: player.current != nil, selected: selection?.subject != nil) {
            DockEmpty(words: words)
        } else {
            page(tab)
        }
    }

    /// (Speed B) What each tab that keeps is about now (MacDock.About): a hidden one about something else is let go.
    private var about: [MacDock.Tab: String] {
        var about: [MacDock.Tab: String] = [.lyrics: MacDock.About.lyrics(song: player.current?.track.id)]
        about[.info] = infoAbout
        about[.sources] = sourcesAbout
        return about
    }

    /// Info's subject (DockInfo's: the row selected, else the song playing) and its id, who asks, deadwax reachable,
    /// and the writes its answers would be asked again for - Edit album's to the album concerned, and every managing
    /// write.
    private var infoAbout: String? {
        let selected = selection?.subject
        let subject = MacDock.infoSubject(selected: selected.map(DockInfo.kind), playing: player.current != nil,
                                          selectedSong: selected.flatMap(DockInfo.song)?.id,
                                          playingSong: player.current?.track.id)
        var id = player.current?.track.id
        var album = player.current?.track.albumId
        if case .selected = subject, let selected {
            switch selected {
            case .album(let route):
                id = route.id
                album = route.id
            case .artist(let route):
                id = route.id
                album = nil
            case .song(let song):
                id = song.id
                album = song.album.id
            }
        }
        let written = (album.flatMap { (each: String) -> Int? in navigation.albumWrites[each] } ?? 0)
            + navigation.managingWrites
        return MacDock.About.info(subject, id: id, person: server.person, online: reachability.online, written: written)
    }

    /// Sources' Get and how its search stands - everything SourcesPage says (VoiceOver's announcement) or does (deadwax
    /// back, the floor's word) as it changes - and who asks.
    private var sourcesAbout: String? {
        // (Mac Sources on the page, S1) a manual search's Get alone is the dock's: a page's is drawn on its page
        let get = navigation.macSources.flatMap { (each: MacSourcesGet) -> GetRequest? in
            each.from == .requests ? each.request : nil
        }
        let search = get?.search.search
        return MacDock.About.sources(get: get?.id, pending: search?.pending ?? true, landed: get?.search.landed ?? 0,
                                     failed: search?.error != nil, format: search?.format?.rawValue,
                                     notPicked: get?.search.notPicked, online: reachability.online,
                                     floor: settings.settings?.floor.rawValue, person: server.person,
                                     seesDetail: server.access.seesDetail, joins: server.access.can(.request))
    }

    @ViewBuilder private func page(_ tab: MacDock.Tab) -> some View {
        switch tab {
        case .upNext:
            UpNextScreen()
        case .lyrics:
            LyricsPanel()
        case .info:
            DockInfo()
        case .eq:
            DockEQ()
        case .sources:
            //? (R7) the Get the album you don't have asked for on the Mac, beside its page - (R19) no Close of its own:
            //? the dock's, holding Escape only while its words are edited (MacSourcesTab)
            MacSourcesTab()
        }
    }
}

/// (Speed B) A tab's layer in the panel: the one showing seen, clicked, focused, keyed and read by VoiceOver as before;
/// a kept one under it none of those - drawn but never on screen (nothing at opacity 0 is composited), no click
/// reaching it, its controls off (no keyboard shortcut, nothing focused), hidden from VoiceOver. A hidden page's own
/// work isn't stopped by any of that: each part that would go on stops by reading `dockTabShown` - it holds no Escape
/// (DockHoldsEscape), its lyrics are off and LyricsView draws no LitClock, so the clock isn't read (LyricsPanel,
/// LyricsView), Info's Debug second hand and Album info's download progress stand (InfoView, AlbumInfoList), Sources
/// says nothing to VoiceOver (SourcesPage) and closing the panel from another tab doesn't end its Get (MacSourcesTab).
/// What it reads from the models still redraws it as they change. (Mac Sources on the page, S1) The album page's
/// Tracklist and Sources are layered the same way (MacGetPage): the one not shown hidden under the other.
struct DockLayer: ViewModifier {
    let shown: Bool

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(shown)
            .disabled(!shown)
            .accessibilityHidden(!shown)
            .zIndex(shown ? 1 : 0)
            .environment(\.dockTabShown, shown)
    }
}

/// (R16) The panel's Escape: a button the dock holds but never shows (none of its own words, nothing to see, nothing
/// VoiceOver reads, never a Tab stop - RowSizeAlternateKey's way), pressed by Escape whenever MacFrame.escape says
/// Escape is the panel's - after a field with the cursor, before the page's own (a playlist's Edit) - and no page in
/// the dock holds Escape itself. The panel put away, as the dock's old Done did.
private struct DockEscapeKey: View {
    let held: Bool

    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        Button(action: { navigation.closePanel() }) {
            DWPalette.panel
        }
        .escapeCloses(!held && MacFrame.escape(typing: TextEditing.shared.typing, selected: MacDeselect.shared.holding,
                                               panel: navigation.macPanel) == .panel)
        .focusable(false)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }
}

/// (R16) The pages in the dock holding Escape themselves for now (`dockHoldsEscape`), each by its own token: handed down
/// the dock in the environment - never a preference, which a NavigationStack between the page and the dock may not pass
/// up - and let go as a page goes.
@MainActor @Observable
final class DockEscapeHolds {
    private var holders: Set<UUID> = []

    /// Some page holds Escape: the panel's key stands aside.
    var any: Bool { !holders.isEmpty }

    func hold(_ holder: UUID, _ held: Bool) {
        if held { holders.insert(holder) } else { holders.remove(holder) }
    }
}

private struct DockHoldsEscape: ViewModifier {
    let held: Bool

    @Environment(DockEscapeHolds.self) private var holds: DockEscapeHolds?
    /// (Speed B) The page's tab is the one showing: a tab kept hidden holds nothing - Escape is the showing tab's.
    @Environment(\.dockTabShown) private var shown
    @State private var holder = UUID()

    func body(content: Content) -> some View {
        let holding = held && shown
        content
            .onAppear { holds?.hold(holder, holding) }
            .onChange(of: holding) { (_: Bool, now: Bool) -> Void in holds?.hold(holder, now) }
            .onDisappear { holds?.hold(holder, false) }
    }
}

/// (R3's review) A tab with nothing to be about (MacDock.empty): its words - Lyrics' own "Nothing playing" (LyricsPanel's
/// note) - quiet and centred, so it is never a blank page. (R16) In the dock's own type, under the folder tabs that name
/// it: no title of its own, no Done.
private struct DockEmpty: View {
    let words: String

    var body: some View {
        Text(words)
            .font(DockType.words)
            .foregroundStyle(DWPalette.t3)
            .multilineTextAlignment(.center)
            .padding(.horizontal, DockLook.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EnvironmentValues {
    /// (The Mac app, slice 3) A page drawn in the desktop frame's side panel - (R16, R17) with no bar and no Done of its
    /// own there: its header, DockBack on a page pushed inside it, and the panel's Escape. False everywhere else, where a
    /// page's Done dismisses its sheet as before.
    @Entry var inSidePanel = false
    /// (Speed B) The side panel's tab this page is in is the one showing - false for a tab the panel keeps hidden under
    /// another (DockLayer). True everywhere else.
    @Entry var dockTabShown = true
}

// MARK: the dock's pieces (R16)

/// (R16) The dock's type, in the Mac's sizes (dw.css's, Typeface.Mac) - named here so that the dock's pages drawn in
/// files both devices share (InfoView, AlbumInfoView, UpNextScreen, LyricsView) draw their Mac halves in it without
/// naming the Mac's own type there.
enum DockType {
    /// An album's or an artist's name beside its picture (18, bold - the drawings' 18/700).
    static var title: Font { Typeface.Mac.text(.h3).weight(.bold) }
    /// The window's words (13): a row's title, a line of lyrics, the artist in the accent.
    static var words: Font { Typeface.Mac.text(.base) }
    /// .btn's 12.5: a way back.
    static var control: Font { Typeface.Mac.text(.control) }
    /// .s (12): a fact's label, a line under a name.
    static var small: Font { Typeface.Mac.text(.small) }
    /// .xs (11.5): a note.
    static var label: Font { Typeface.Mac.text(.label) }
    /// .navh and a group's legend (11.5, semibold).
    static var heading: Font { Typeface.Mac.text(.label).weight(.semibold) }
    /// (Info sorted, 2 Dec) `.dw.loud .crh` (12.5, bold): a head inside Info's Credits box (On this song, Written by,
    /// Production). A loud box's title (13, bold) is MacGroupBox's `loud`.
    static var loudHead: Font { Typeface.Mac.text(Typeface.Mac.Loud.head).weight(.bold) }
    /// .mono.xs (M PLUS 1 Code, 11.5): a readout - (Info sorted, 2 Dec: "a fact row has one typeface") in a fact row,
    /// a file or folder path alone.
    static var readout: Font { Typeface.Mac.mono(.label) }
    /// .mono.s (M PLUS 1 Code, 12): a song's length, a lyric's time.
    static var smallReadout: Font { Typeface.Mac.mono(.small) }
}

/// (R16) The dock's sizes, each a drawing's: Albums.dc.html's and Artists.dc.html's panels (16 in, 14 between, the
/// cover 112, the artist 96), Album.dc.html's header (10 above, 12 in, 2 below, 6 between) and its rows (8 in from the
/// panel's sides, the song playing 44 tall with a 30 cover - and, the queue's covers of 2 Dec, the Queue's other rows
/// 40 tall with a 28 cover), a fact's label (76, Albums.dc.html's Properties' own - dw.css's `.kv` has 84) and
/// Playlist.dc.html's header (12 above, 14 in, 10 below).
enum DockLook {
    static let side: CGFloat = 16
    static let gap: CGFloat = 14
    static let cover: CGFloat = 112
    static let picture: CGFloat = 96
    static let headerTop: CGFloat = 10
    static let headerSide: CGFloat = 12
    static let headerFoot: CGFloat = 2
    static let headerGap: CGFloat = 6
    static let rowInset: CGFloat = 8
    static let rowSide: CGFloat = 10
    static let playingRow: CGFloat = 44
    static let playingCover: CGFloat = 30
    static let queueRow: CGFloat = 40           // drawn: Album.dc.html panel's queue .row height
    static let queueCover: CGFloat = 28         // drawn: Album.dc.html panel's queue .row .cover width and height
    static let factLabel: CGFloat = 76
    static let factGap: CGFloat = 8
    static let factRows: CGFloat = 5
    static let lyricsHeader = EdgeInsets(top: 12, leading: 14, bottom: 10, trailing: 14)
    static let lengthWidth: CGFloat = 58
    static let numberWidth: CGFloat = 36
}

/// (R16) DockHeader - the row at the top of a dock tab's page holding that tab's own controls (Album.dc.html's panel:
/// the Queue's Shuffle, Repeat, History and Clear): `leading` at the left, `trailing` at the right, 6 apart, 10 under
/// the folder tabs and 12 in from the panel's sides. Every Button in it is a `.btn.sm` (DWButtonStyle(size: .small) is
/// the row's style); one may take its own kind - `DWButtonStyle(kind: .on, size: .small)` for a toggle that is on - or
/// its own style altogether. It draws no ground: the panel's shows through.
///
///     DockHeader {
///         Button(UpNextWords.shuffle, action: toggleShuffle)
///     } trailing: {
///         Button(SourcesWords.again) { search() }
///     }
///
/// `DockHeader { … }` alone puts its controls at the left; `DockHeader(trailing: { … })` at the right. A header that
/// may not fit the panel's 400 at its widest is the caller's to fold (ViewThatFits over two DockHeaders, the lesser
/// controls in a ••• in the second - the Queue's).
struct DockHeader<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: DockLook.headerGap) {
            leading
            Spacer(minLength: 0)
            trailing
        }
        .buttonStyle(DWButtonStyle(size: .small))
        .padding(EdgeInsets(top: DockLook.headerTop, leading: DockLook.headerSide, bottom: DockLook.headerFoot,
                            trailing: DockLook.headerSide))
        .frame(maxWidth: .infinity)
    }
}

extension DockHeader where Trailing == EmptyView {
    init(@ViewBuilder leading: () -> Leading) {
        self.init(leading: leading, trailing: { EmptyView() })
    }
}

extension DockHeader where Leading == EmptyView {
    init(@ViewBuilder trailing: () -> Trailing) {
        self.init(leading: { EmptyView() }, trailing: trailing)
    }
}

/// (R16) DockBack - a page pushed inside a dock tab's stack goes back with `‹ <where you came from>` in the accent's
/// words, never the system's back: "‹ Info" over Info's Album info, "‹ EQ" over an EQ page (R17's). Read as iOS reads
/// its own back button ("Info, Back", MacDock.Words.back). Drawn for a pushed page by `.dockBack(words)`, which hides
/// the stack's bar on that page and puts this at its top, its click the page's own dismiss (the stack popped).
struct DockBack: View {
    /// The page it goes back to ("Info").
    let words: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(Image(systemName: "chevron.left")) \(words)")
                .font(DockType.control.weight(.medium))
                .foregroundStyle(DWPalette.acc)
                .lineLimit(1)
                .frame(height: CGFloat(DWLook.here.buttonHeight))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(MacDock.Words.back(to: words))
        .accessibilityLabel(MacDock.Words.back(to: words))
    }
}

extension View {
    /// (R16) A page pushed on a dock tab's stack: the stack's bar hidden on it, and DockBack (`‹ words`) in a row at its
    /// top, a click going back - the page's own dismiss. `words` nil: nothing changes, so a page both devices push says
    /// `.dockBack(inSidePanel ? InfoWords.title : nil)` and keeps the system's bar and Back on the phone.
    func dockBack(_ words: String?) -> some View {
        modifier(DockBackTop(words: words))
    }

    /// (R16) This page in the dock holds Escape itself while `held` - (R19) Sources' edited words, which putting the
    /// panel away would lose (the Queue's Done in Edit held it too, until U3b took Edit off the Mac's Queue) - so the
    /// panel's own key stands aside: never two buttons for one key, never words thrown away unasked.
    func dockHoldsEscape(_ held: Bool = true) -> some View {
        modifier(DockHoldsEscape(held: held))
    }

    /// (R16) A row of a List in a dock tab (Album.dc.html's panel's `.list .row`): on the panel's ground, 8 in from its
    /// sides, its own rowline under it (none for a heading, a note or the song playing: `rule: false`), and none of the
    /// List's separators or insets.
    func dockListRow(rule: Bool = true) -> some View {
        modifier(DockListRow(rule: rule))
    }

    /// (R16) As tall as View ▸ Row Size's rows (30, 40 or 52 - MacRowSize), exactly: a dock row's words, never two lines.
    func dockRowHeight() -> some View {
        modifier(DockRowHeight())
    }
}

private struct DockBackTop: ViewModifier {
    let words: String?

    @Environment(\.dismiss) private var dismiss

    @ViewBuilder func body(content: Content) -> some View {
        if let words {
            content
                .toolbar(.hidden, for: .navigationBar)
                .safeAreaInset(edge: .top, spacing: 0) {
                    HStack(spacing: 0) {
                        DockBack(words: words) { dismiss() }
                        Spacer(minLength: 0)
                    }
                    .padding(EdgeInsets(top: DockLook.headerTop, leading: DockLook.headerSide,
                                        bottom: DockLook.headerFoot, trailing: DockLook.headerSide))
                    .background(DWPalette.panel)
                }
        } else {
            content
        }
    }
}

private struct DockListRow: ViewModifier {
    let rule: Bool

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if rule { DWRule(colour: DWPalette.rowline) }
            }
            .listRowInsets(EdgeInsets(top: 0, leading: DockLook.rowInset, bottom: 0, trailing: DockLook.rowInset))
            .listRowSeparator(.hidden)
            .listRowBackground(DWPalette.panel)
    }
}

private struct DockRowHeight: ViewModifier {
    @Environment(\.macRowSize) private var rowSize

    func body(content: Content) -> some View {
        content.frame(height: CGFloat(rowSize.rowHeight))
    }
}

/// (R16) A `.group` in a dock tab (dw.css's: a legend over a box of rows - MacGroupBox), its rows 5 apart, with the 8 of
/// room above it its legend stands in - (Info sorted, 2 Dec) `loud`: Info's, its title white and bold (`.dw.loud`).
struct DockGroup<Content: View>: View {
    let legend: String
    var loud = false
    /// (Title Case) MacGroupBox's: the legend as it is given, else titled there.
    var asIs = false
    @ViewBuilder let content: Content

    var body: some View {
        MacGroupBox(legend: legend, loud: loud, asIs: asIs) {
            VStack(alignment: .leading, spacing: DockLook.factRows) {
                content
            }
        }
        .padding(.top, DockLook.factGap)
    }
}

/// (R16) A fact in a dock tab's group (`.kv`, Albums.dc.html's Properties): its label in the second colour, 76 wide
/// (wrapping inside that), its value beside it on the label's baseline - in M PLUS 1 Code where `mono` asks (Info
/// sorted, 2 Dec: "a fact row has one typeface" - Info's and Album info's ask it for a path alone), selectable, to copy -
/// and an optional note under the value, in the words' face. Every line wraps: nothing is cut short. (One typeface,
/// the rest - 2 Dec) Or where `ticks` asks: a number standing alone that changes as you watch it, the EQ's preamp as a
/// band is dragged - the readout face kept (mac-redesign.md "Kept in the readout face"). (Info sorted) `loud`: Info's,
/// its value in `--head` under the loud titles (`.dw.loud .kv > span:last-child`). One element for VoiceOver: the
/// label, the value, the note.
struct DockFact: View {
    let label: String
    let value: String
    var mono = false
    var ticks = false
    var note: String? = nil
    var loud = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DockLook.factGap) {
            Text(label)
                .font(DockType.small)
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: DockLook.factLabel, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(mono || ticks ? DockType.readout : DockType.small)
                    .foregroundStyle(loud ? DWPalette.head : DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if let note, !note.isEmpty {
                    Text(note)
                        .font(DockType.label)
                        .foregroundStyle(DWPalette.t3)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// (R16) A song of an album in a dock tab's box (Albums.dc.html's panel's tracklist): its number and its length in
/// M PLUS 1 Code, its title between them on one line - cut short with its whole in `.help` - on its first baseline
/// (M PLUS 1 Code's line is shorter than M PLUS 1's: centred, it would sit higher), as tall as View ▸ Row Size's
/// rows, its rowline under it. One element for VoiceOver.
struct DockSongRow: View {
    let number: String
    let title: String
    let length: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(number)
                .font(DockType.smallReadout)
                .foregroundStyle(DWPalette.t2)
                .frame(width: DockLook.numberWidth, alignment: .leading)
            Text(title)
                .font(DockType.words)
                .foregroundStyle(DWPalette.head)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(title)
            Text(length)
                .font(DockType.smallReadout)
                .foregroundStyle(DWPalette.t2)
                .frame(width: DockLook.lengthWidth, alignment: .trailing)
        }
        .padding(.horizontal, DockLook.rowSide)
        .dockRowHeight()
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowline) }
        .accessibilityElement(children: .combine)
    }
}

/// (R16) A song's row in the dock's Queue (Album.dc.html's panel's list) - since the queue's covers (2 Dec; mac-redesign.md
/// "Decided 1 Dec: the Mac's queue has covers too") its song's cover at its left, 28 square, 10 from its words (the
/// panel's `.f.grow` gap, the song playing's too); its title in the heading's colour over its line ("Artist · Album") in
/// the second colour, each cut short with the whole in `.help`; then its mark (the caller's: the song's download) and
/// its length in M PLUS 1 Code at the right, 58 wide - centred on the two lines (iQueue's rule), on the title's
/// baseline for a song with no line. No number: the Queue's rows never had one in the app, and the drawing's went.
/// 40 tall (it was View ▸ Row Size's, 30 at Small) - and Large's 52 with its 40 cover where Row Size is Large, so the
/// Queue never shrinks below the lists beside it. The cover is CoverImage's, the app's one cover cache's, as the song
/// playing's is (UpNextScreen's `cover` says how it loads), hidden from VoiceOver: the row says what it said before.
/// (U3b - the Mac's queue without Edit, 3 Dec) `selected`: the row a click selected, drawn as the Mac's lists draw theirs
/// (MacColumnList's `.row.on`): the selection's fill, its edge inset, every word in the selection's colour.
struct DockQueueRow<Mark: View>: View {
    /// The song's cover id - the one the song playing's cover, Now Playing's and the lock screen's are asked by.
    let cover: String?
    let title: String
    /// "" for none (a song with neither an artist nor an album).
    let line: String
    let length: String
    var selected = false
    @ViewBuilder let mark: Mark

    @Environment(\.macRowSize) private var rowSize

    /// (U7a - App Design on U7a-1, 3 Dec) The cover's side at a Row Size: 28, Large's 40 - for its click too
    /// (DockQueueCover), laid over the row from outside the row's `.disabled`.
    static func coverSide(_ rowSize: MacRowSize) -> CGFloat {
        max(DockLook.queueCover, CGFloat(rowSize.cover))
    }

    var body: some View {
        let side = Self.coverSide(rowSize)
        HStack(spacing: DockLook.rowSide) {
            //? (the queue's covers come sooner, 2 Dec) a larger size held drawn while its own comes - the queue's rows'
            CoverImage(id: cover, size: side, standIn: true)
                .frame(width: side, height: side)
                .clipShape(DWCorners.coverShape)
                .accessibilityHidden(true)
            HStack(alignment: line.isEmpty ? .firstTextBaseline : .center, spacing: DockLook.factGap) {
                VStack(alignment: .leading, spacing: 1) {
                    titleText
                    if !line.isEmpty { lineText }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                mark
                Text(length)
                    .font(DockType.smallReadout)
                    .foregroundStyle(selected ? DWPalette.selt : DWPalette.t2)
                    .frame(width: DockLook.lengthWidth, alignment: .trailing)
            }
        }
        .padding(.horizontal, DockLook.rowSide)
        .frame(height: max(DockLook.queueRow, CGFloat(rowSize.rowHeight)))
        .contentShape(Rectangle())
        .background {
            if selected {
                // .row.on: the selection's fill, its edge inset (box-shadow: inset 0 0 0 1px var(--selbd))
                Rectangle()
                    .fill(DWPalette.selbg)
                    .overlay(Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1))
            }
        }
    }

    private var titleText: some View {
        Text(title)
            .font(DockType.words)
            .foregroundStyle(selected ? DWPalette.selt : DWPalette.head)
            .lineLimit(1)
            .help(title)
    }

    private var lineText: some View {
        Text(line)
            .font(DockType.small)
            .foregroundStyle(selected ? DWPalette.selt : DWPalette.t2)
            .lineLimit(1)
            .help(line)
    }
}

/// (U7a - App Design on U7a-1, 3 Dec: "looking isn't playing") A queue row's cover's click, which the Queue lays over
/// the whole row from outside macActs (UpNextScreen's `macCover`) - outside its `.disabled` above all, so a song not on
/// this Mac while deadwax can't be reached still opens its cover shown - at the cover's own side at the Row Size and the
/// row's padding in from its edge. The Row Size read here, the dock's, never by the Queue's shared file. The Mac's alone
/// (`leadingCoverClick` draws nothing on the iPhone).
struct DockQueueCover: ViewModifier {
    let source: CoverSource
    let album: String
    let artist: String

    @Environment(\.macRowSize) private var rowSize

    func body(content: Content) -> some View {
        content.leadingCoverClick(source, album: album, artist: artist,
                                  side: DockQueueRow<EmptyView>.coverSide(rowSize), inset: DockLook.rowSide)
    }
}

// MARK: the tabs

/// (R3) The dock's Info (James, 24 Nov, section 7's answer 2: "Selection, else playing"): about the row selected on the
/// page in front - an album's Album info, an artist's - else the song playing's Info (InfoView), its heading saying
/// which (MacDock.infoSubject, MacDock.Words.heading). The selection is MacSelection's, the page in front's alone (R2's
/// lists say theirs), so a row on a page gone from the screen is never what it shows.
private struct DockInfo: View {
    @Environment(PlayerModel.self) private var player
    @Environment(MacSelection.self) private var selection: MacSelection?

    var body: some View {
        let selected = selection?.subject
        //? (C2, App Design's ruling of 1 Dec) a song row selected that is the song playing reads as Playing: its Info
        //? the playing song's own (Debug, Gapless, Normalization, the EQ), `about` nil
        let subject = MacDock.infoSubject(selected: selected.map(Self.kind), playing: player.current != nil,
                                          selectedSong: selected.flatMap(Self.song)?.id,
                                          playingSong: player.current?.track.id)
        VStack(spacing: 0) {
            if let heading = MacDock.Words.heading(subject) {
                // .navh: the heading the dock's pages draw over what they hold
                Text(heading.titled)
                    .font(DockType.heading)
                    .foregroundStyle(DWPalette.label)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, DockLook.headerSide)
                    .padding(.top, DockLook.headerTop)
                    .accessibilityAddTraits(.isHeader)
            }
            switch selected {
            case .album(let album)?:
                DockAlbumInfo(album: album)
                    .id(album.id)
            case .artist(let artist)?:
                DockArtistInfo(artist: artist)
                    .id(artist.id)
            case .song(let song)? where subject == .selected(.song):
                // (C2) a song of an album page: Info as for the song playing, about this one
                InfoView(about: song)
                    .id(song.id)
            case .song?, nil:
                // the song playing - (C2) a song row selected that is it too
                InfoView()
            }
        }
    }

    fileprivate static func kind(_ subject: MacSelection.Subject) -> MacDock.Selected {
        switch subject {
        case .album: return .album
        case .artist: return .artist
        case .song: return .song
        }
    }

    /// (C2) The song row selected, if a song is.
    fileprivate static func song(_ subject: MacSelection.Subject) -> InfoSong? {
        if case .song(let song) = subject { return song }
        return nil
    }
}

/// The album selected: its Album info (AlbumInfoList) - (R16) Albums.dc.html's panel, its Play, Shuffle, Add to Queue
/// and Edit among it - from what its row knew: a stub, so its own lines wait for the album's answer, which it asks
/// itself. (Info sorted's review - App Design's ruling of 2 Dec: the Mac's Info tab is loud, whatever it shows) Loud, as
/// Info's own boxes are.
private struct DockAlbumInfo: View {
    let album: AlbumRoute

    var body: some View {
        AlbumInfoList(album: Album(id: album.id, name: album.name, artist: album.artist, artistId: album.artistId,
                                   coverArt: album.coverArt, year: album.year, genre: album.genre,
                                   musicBrainzId: album.musicBrainzId, partial: true), loud: true)
    }
}

/// The artist selected (R16: Artists.dc.html's panel): their round picture (96), their name (18, bold), their albums'
/// count where Navidrome counts them, Go to artist (the drawing's Open artist) at the right - and A4's About under them,
/// the artist page's own About (AboutModel, AboutBlock's question from what the row knows: Navidrome's id and its
/// MusicBrainz id). (R16's review) Usually the very words the page draws: the page asks with the id the library's
/// folders or a Which artist is this? choice say, the row with Navidrome's own, so where those differ - or Navidrome has
/// none - About is asked afresh and may say what the page doesn't. The drawing's Play and Shuffle are
/// left out: the row holds none of the artist's songs, and a play is never made with an answer awaited. Its chips ("3 in
/// your library") are the artist page's counts, which the row hasn't either. (Info sorted's review - App Design's ruling
/// of 2 Dec: the Mac's Info tab is loud, whatever it shows) It draws no box and no fact row yet - the drawing's In Your
/// Library and Most Played aren't built - so nothing here changes; a box or fact added here is loud (`loud: true`).
private struct DockArtistInfo: View {
    let artist: ArtistRoute

    @Environment(AppNavigation.self) private var navigation
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @State private var about = AboutModel()

    var body: some View {
        let name = artist.preview?.name ?? ""
        let count = ArtistWords.albumCountLine(artist.preview?.albumCount, place: "")
        let picture = CoverSource.artist(artist.preview?.coverArt ?? "")
        ScrollView {
            VStack(alignment: .leading, spacing: DockLook.gap) {
                HStack(alignment: .top, spacing: DockLook.gap) {
                    ArtistPicture(id: artist.preview?.coverArt, side: DockLook.picture, pixels: CoverSize.tile)
                        // (U7a-3) a click on the picture shown opens it full size
                        .coverClick(picture, album: "", artist: name)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(name)
                            .font(DockType.title)
                            .foregroundStyle(DWPalette.text)
                            .lineLimit(2)
                            .help(name)
                        if !count.isEmpty {
                            Text(count)
                                .font(DockType.small)
                                .foregroundStyle(DWPalette.t2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
                // (U7a-3) one element: the picture is its action, Show Picture Full Screen
                .coverAction(picture, album: "", artist: name)
                HStack(spacing: DockLook.headerGap) {
                    Spacer(minLength: 0)
                    Button(MacDock.Words.goToArtist.titled) { navigation.open(.artist(artist)) }
                        .buttonStyle(DWButtonStyle())
                }
                if let drawn = about.drawn(for: page) {
                    AboutBlockView(drawn: drawn, faces: Self.faces) { (words: AboutWordsElement) in
                        words
                    }
                }
            }
            .padding(DockLook.side)
        }
        .task(id: "\(page)|\(question.token)|\(reachability.online)") {
            about.ask(page: page, person: server.person, question: question, client: server.client,
                      online: reachability.online)
        }
    }

    /// What About is asked for: the artist the row is - their name is in hand, so their answer is.
    private var question: AboutBlock.Question {
        AboutBlock.artist(answered: true, gone: false, navidromeId: artist.id, mbid: artist.preview?.musicBrainzId,
                          indexKnown: true, waited: true, factsSettled: true)
    }

    private var page: String { "dock|\(artist.id)" }

    /// About's faces in the dock: the subtitle and the link small (12), the paragraph the window's words (13), the
    /// panel's own width.
    private static let faces = AboutFaces(subtitle: DockType.small, words: DockType.words, credit: DockType.small,
                                          gap: AboutDrawn.gap, target: 0, measure: nil)
}

/// (R3) The EQ in the dock (check 535): the EQ page of the output now, on the dock's own stack (EQSheetStack, as the
/// sheet's), its pages pushed on it. (R3's review) The Mac's one EQ: a file shared to deadwax, dropped on the window or
/// chosen in File > Import EQ File… shows this tab (SharedEQFile) and its preview comes up over it as the EQ sheet's did -
/// once the tab has been up a moment (one presented as it is drawn isn't shown), over the page as it stands, Cancel's
/// answer if it is put away; Import… on the page keeps its own (EQImportRows). (R16's review) Its bar was kept, root and
/// pages, until (the panel review's R17) the root drew its own header - a DockHeader, from EQScreen's own `top`, with
/// the root's ••• (Rename…, and Back to AutoEq's in Advanced) - and the pages DockBack, `‹` and the page under each.
/// Escape is the panel's, as on every tab.
private struct DockEQ: View {
    @Environment(AppNavigation.self) private var navigation
    @State private var stack = EQSheetStack()
    /// Up long enough for a sheet over it (EQSheet's wait).
    @State private var ready = false

    var body: some View {
        NavigationStack(path: $stack.path) {
            EQScreen(opened: .now)
                .navigationDestination(for: EQRoute.self) { (route: EQRoute) in
                    EQDestination(route: route)
                }
        }
        .environment(stack)
        .appSheet(isPresented: Binding<Bool>(get: {
            ready && navigation.eqImport != nil && navigation.eqImportPage == nil
        }, set: { (up: Bool) -> Void in
            // put away: Cancel's answer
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

/// Lyrics in the side panel (the web's LyricsPanel.tsx): the song playing's lines, lit and followed as on Now Playing's
/// face (LyricsView, its rules Core's); the spinner while they are asked with none in hand; a failure in a listener's
/// words with Try again; "No lyrics for this song."; "Nothing playing" with nothing queued - the panel stays when the
/// queue ends, as the web's does (MacFrame.afterQueueEnds). Lyrics are on (LyricsModel.showing) while it shows, so the
/// song's are asked as it opens and the next song's ahead, and off again as it goes.
///
/// (R16; Playlist.dc.html's panel) No bar: a header with the song's title and artist, and the green "synced" chip while
/// its lines are synced - no Follow button, as the lines follow the song on their own (LyricsView) - over the lines, 40
/// tall with their times in M PLUS 1 Code, the lit one on the purple ground (LyricsView's `docked`). Try again is a
/// DW button.
///
/// (Speed B) Kept, hidden, while another tab shows and the song stays the same (MacDock.Kept). While hidden: lyrics off
/// (`showing` false here, so nothing is asked ahead) and, (Speed B's review) LyricsView handed `covered`, its LitClock
/// not drawn - the player's clock not read, so a new sung line redraws, fades and scrolls nothing. On again as it shows -
/// asked again only with no answer in hand (LyricsModel's refresh) - LitClock back, lighting the line being sung, the
/// lines followed to it. The song changed while hidden lets it go: made afresh as it shows, its lines from the top.
/// LyricsModel follows the song either way.
struct LyricsPanel: View {
    @Environment(PlayerModel.self) private var player
    @Environment(LyricsModel.self) private var lyrics
    /// (Speed B) Its tab is the one showing - false while the panel keeps it hidden under another.
    @Environment(\.dockTabShown) private var tabShown

    var body: some View {
        VStack(spacing: 0) {
            if let track = player.current?.track {
                header(track)
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            guard tabShown else { return }
            lyrics.showing = true
            lyrics.opened()
        }
        //? (Speed B) hidden and shown again without being made again: off and on as onDisappear and onAppear had it
        .onChange(of: tabShown) { (_: Bool, now: Bool) -> Void in
            lyrics.showing = now
            if now { lyrics.opened() }
        }
        //? a kept tab let go while hidden is off already - and leaves Now Playing's lyrics as they are
        .onDisappear { if tabShown { lyrics.showing = false } }
    }

    /// The song's title and artist, cut short with their whole in `.help`, and "synced" while its lines are - one
    /// element for VoiceOver.
    private func header(_ track: QueueTrack) -> some View {
        let synced = lyrics.face == .synced && lyrics.shown?.synced == true
        return HStack(spacing: DockLook.factGap) {
            VStack(alignment: .leading, spacing: 1) {
                Text(track.title)
                    .font(DockType.words.weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .lineLimit(1)
                    .help(track.title)
                if !track.artist.isEmpty {
                    Text(track.artist)
                        .font(DockType.small)
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                        .help(track.artist)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if synced {
                DWChip(words: MacDock.Words.synced, tone: .good)
            }
        }
        .padding(DockLook.lyricsHeader)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.line) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        if let track = player.current?.track {
            switch lyrics.face {
            case .synced, .plain:
                if let shown = lyrics.shown {
                    // made afresh for each song: a new song's lines start at their top
                    LyricsView(lyrics: shown, covered: !tabShown, docked: true)
                        .id(track.id)
                }
            case .loading:
                ProgressView()
                    .controlSize(.large)
                    .accessibilityLabel(LyricsWords.loading)
            case .failed(let tryAgain):
                if let failure = lyrics.failure {
                    VStack(spacing: 12) {
                        ErrorNote(failure, gone: LyricsWords.songGone, failed: LyricsWords.failed, retry: true)
                        if tryAgain {
                            Button(LibraryWords.tryAgain.titled) { lyrics.retry() }
                                .buttonStyle(DWButtonStyle())
                        }
                    }
                    .padding(.horizontal, DockLook.side)
                }
            case .cover:
                note(lyrics.have == .notKept ? LyricsWords.label(.notKept, device: Platform.device) : LyricsWords.noLyrics)
            }
        } else {
            note(LyricsWords.nothingPlaying)
        }
    }

    private func note(_ words: String) -> some View {
        Text(words)
            .font(DockType.words)
            .foregroundStyle(DWPalette.t3)
            .multilineTextAlignment(.center)
            .padding(.horizontal, DockLook.side)
    }
}
