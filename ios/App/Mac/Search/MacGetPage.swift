import DeadwaxCore
import SwiftUI

/// The album you don't have on the Mac (the redesign, slice R7 - Get.dc.html; notes/ios.md "The redesign, slice R7:
/// Search, Get and Sources (2026-11-25)"), drawn in GroupView's place by MacSearch.page(for:): GroupView keeps the page's
/// model and every load, store ask, pick and announcement, and hands this its actions (GroupDesk) - so the Mac draws and
/// does nothing the phone's page doesn't.
///
/// - The toolbar (.bar): **Get the album** (the accent's), the groove, Pressing and the chosen pressing's pop-up, how
///   many pressings there are, then **Open artist** at its end when the credit leads anywhere. (U8b - notes/ios.md
///   "The Mac's pressing pull-down, and Sources run again in place (U8b)") The pop-up is a pull-down, a menu where it
///   was the picker's sheet (`pressingMenu`): the pressings the page shows, the chosen one ticked, each on one line
///   with its note or held mark after " - "; "N More Pressings with the Usual Tracklist", opening to those; a line;
///   and **All Pressings…**, the picker's sheet as before (the phone's Pressing row still opens it). A pressing chosen
///   with the Get open runs Sources again for it in place (AppNavigation.pressingChosen). Get the album opens Choose
///   a source on this page under Tracklist | Sources (S1, MacGetSources; the side panel's until then), gone when
///   this page leaves the front. Should it not fit (a long pressing beside the side panel), it folds: Get the album,
///   the pressing's pop-up and Open artist. (U8b's fix round) Should that not fit either, the pressing's words are
///   cut short at `Drawn.pressingMost` (DWPopUp's `most`) - only then, so a page with room shows them whole - and the
///   pull-down's help tag says the whole label over its facts (Pressings.pullDownHelp), cut or not; nothing in the row
///   shrank before, so a long label pushed Get the album off the page. The drawing's ‹ Search is the window's own back.
///   (Pins, 27 Nov) **Pin** last, as the album's: the pressing shown, keyed on its release until the album is in the
///   library - "Pinned" and lit once pinned (MacPinButton).
/// - The hero: the cover (132), the title (.h1), the credit in the accent - a link to its page - the meta line (the
///   maybe dashed), the chosen pressing's facts in the readout face, the maybe in words, GET_OFF without Get albums, and
///   the store line (Join and Add in its box) - or why there is no Get while deadwax can't be reached.
/// - The tracklist (MacColumnList): #, Title, Against the usual tracklist, Length - a disc's heading row above its first
///   track, what the pressing leaves out under a heading of its own. A track's mark (its chip and note) or "the same";
///   the song it was opened from in the accent, selected as it is drawn. Rows play nothing: the album isn't here yet.
///   The box as tall as its rows, scrolling inside once there isn't room, at View > Row Size's height.
/// - The status bar: the tracks, their minutes, and the pressing.
/// - (Mac Sources on the page, S1 - notes/ios.md "Sources on the album's page (S1, S2)") While the page's Get is open,
///   Tracklist | Sources under the hero (MacGetTabs, MacSourcesPage.dc.html's `.tabs.onbg`, 16 under it and across the
///   page's width), and under them the tracklist or the Get's sources - the one not shown kept installed and hidden
///   (DockLayer), so the tracklist keeps its selection and the sources go on searching. With no Get, the page as it was.
struct MacGetPage: View {
    let desk: GroupDesk

    /// (S1) The page's Get, while it is this page's (AppNavigation.macSources).
    @Environment(AppNavigation.self) private var navigation
    /// (The Mac's Row Size) The rows' height, which the tracklist's box adds up as MacColumnList draws them.
    @Environment(\.macRowSize) private var rowSize
    /// The track row selected.
    @State private var selected: String?
    /// The page as tall as the window gives it, and the hero as drawn - (S1) its tab row with it: what the box has left
    /// (`boxRoom`).
    @State private var pageTall: Double = 0
    @State private var heroTall: Double = 0

    /// The columns (Get.dc.html's .cols): Title takes what the others leave.
    static let columns: [MacListColumn] = zip(zip([GetPageWords.number, GetPageWords.title, GetPageWords.againstUsual,
                                                   GetPageWords.length], GetPageWords.widths),
                                               ["number", "title", "against", "length"]).map {
        (column: (String, MacTable.Width), key: String) -> MacListColumn in
        let (title, width) = column
        return MacListColumn(title: title, width: width, key: key)
    }

    /// The drawing's numbers: the page 20 down and 22 in, the cover 132 and 18 from the words, the box 18 under.
    private enum Drawn {
        static let top: CGFloat = 20            // drawn: Get .page.pad padding-top
        static let side: CGFloat = 22           // drawn: Get .page.pad padding-left
        static let cover: CGFloat = 132         // drawn: Get .cover width
        static let coverGap: CGFloat = 18       // drawn: Get hero gap
        static let boxAbove: CGFloat = 18       // drawn: Get .box margin-top
        static let tabsAbove: CGFloat = 16      // drawn: MacSourcesPage .tabs.onbg margin-top
        static let underTabs: CGFloat = 12      // drawn: MacSourcesPage filters row margin-top
        static let bottom: CGFloat = 16         // own: the page's foot, as an album's
        static let storeWidth: CGFloat = 520    // own: the store line's box, a readable width
        static let pressingMost: CGFloat = 240  // own: the pressing's words at most, in the toolbar's last fit
    }

    /// One line of the tracklist: a track of the pressing, or one it leaves out.
    struct Line: Identifiable {
        let id: String
        let number: String
        let title: String
        let mark: PressingTrack.Mark?
        let length: String
        let song: Bool
        let left: Bool
    }

    /// The toolbar as drawn, or folded - and (U8b's fix round) the last resort, folded with the pressing's words cut
    /// short (`cut`): the one fit that holds the row on the narrowest page whatever the pressing is called.
    private enum Fit {
        case full, folded, cut
    }

    private var boxRoom: Double? {
        let above = getHere == nil ? Drawn.boxAbove : Drawn.underTabs
        return MacRowSize.boxRoom(page: pageTall, around: Double(Drawn.top + Drawn.bottom + above) + heroTall)
    }

    /// (S1) The Get open for this page - nil for none, or another's (Requests', a manual search's).
    private var getHere: MacSourcesGet? {
        guard let get = navigation.macSources, get.from == .page(.group(desk.route)) else { return nil }
        return get
    }

    var body: some View {
        let page = desk.page
        let get = getHere
        MacPage {
            ViewThatFits(in: .horizontal) {
                tools(.full)
                tools(.folded)
                tools(.cut)
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    if let get {
                        MacGetTabs(get: get, inset: Drawn.side)
                            .padding(.top, Drawn.tabsAbove)
                            .padding(.horizontal, -Drawn.side)
                    }
                }
                .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                    Double(frame.size.height)
                } action: { (now: Double) -> Void in
                    heroTall = now
                }
                // (S1) the tracklist, or the Get's sources over it: each layer the same view across switches
                ZStack(alignment: .topLeading) {
                    below
                        .modifier(DockLayer(shown: get?.tab != .sources))
                    if let get {
                        MacGetSources(get: get)
                            .modifier(DockLayer(shown: get.tab == .sources))
                    }
                }
                .padding(.top, get == nil ? Drawn.boxAbove : Drawn.underTabs)
            }
            .padding(EdgeInsets(top: Drawn.top, leading: Drawn.side, bottom: Drawn.bottom, trailing: Drawn.side))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                Double(frame.size.height)
            } action: { (now: Double) -> Void in
                pageTall = now
            }
        }
        .macStatus(MacStatusItems.Items(leading: GetPageWords.status(page.tracks,
                                                                      pressing: page.view?.chosen?.label ?? "")))
        // the song it was opened from, selected as its track is drawn - and so brought into view
        .onChange(of: page.tracks.first(where: \.song)?.key, initial: true) { (_: String?, key: String?) -> Void in
            if let key, selected == nil { selected = key }
        }
    }

    // MARK: the toolbar

    @ViewBuilder private func tools(_ fit: Fit) -> some View {
        let page = desk.page
        HStack(spacing: 6) {
            if desk.canGet && desk.allowed && desk.online {
                Button(SourcesWords.getTheAlbum.titled, action: desk.get)
                    .buttonStyle(DWButtonStyle(kind: .pri))
            }
            if let view = page.view {
                if fit == .full {
                    MacGroove()
                    Text(Pressings.picker)
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityHidden(true)
                }
                pressingMenu(view, most: fit == .cut ? Drawn.pressingMost : nil)
                if fit == .full, desk.pressings > 1 {
                    DWChip(words: GetPageWords.pressings(desk.pressings))
                        .fixedSize()
                }
            }
            Spacer(minLength: 0)
            if let artist = desk.artist {
                Button(GetPageWords.openArtist.titled, action: artist)
                    .buttonStyle(DWButtonStyle())
                    .fixedSize()
            }
            // (Pins) Pin, or Pinned lit - the phone's Get pins the same (GroupView's bar)
            MacPinButton(target: PinTarget.release(page.chosenId, title: page.title, artist: page.artist))
        }
    }

    /// (U8b) Pressing ▾, a pull-down (DWPopUp - a menu, never a sheet): the pressings the page shows as a picker, the
    /// chosen one ticked; those with the usual tracklist folded under their own submenu; a line; All Pressings…, the
    /// picker's sheet (Q8). Each item one line, the label then its note or held mark (Pressings.menuItem) - a menu
    /// item's second line may not draw on Catalyst. A choice is the sheet's (GroupDesk.choose, GroupView's `choose`).
    /// (U8b's fix round) `most` cuts the words short in the last fit alone; the help tag holds the whole label always.
    private func pressingMenu(_ view: PressingsView, most: CGFloat?) -> some View {
        DWPopUp(words: view.chosen?.label ?? "", most: most) {
            Picker(Pressings.picker, selection: Binding(get: { view.chosenId ?? "" },
                                                        set: { (id: String) -> Void in desk.choose(id) })) {
                ForEach(view.shown) { (row: PressingChoice) in
                    Text(Pressings.menuItem(row)).tag(row.id)
                }
            }
            .pickerStyle(.inline)
            if !view.more.isEmpty {
                Menu(Pressings.moreWords(view.more.count).titled) {
                    ForEach(view.more) { (row: PressingChoice) in
                        Button(Pressings.menuItem(row)) { desk.choose(row.id) }
                    }
                }
            }
            Divider()
            Button(Pressings.allPressings.titled, action: desk.pick)
        }
        .help(Pressings.pullDownHelp(view.chosen))
        .accessibilityLabel(Pressings.picker)
        .accessibilityValue(view.chosen?.label ?? "")
        .accessibilityHint(view.chosen?.facts ?? "")
    }

    // MARK: the hero

    private var hero: some View {
        let page = desk.page
        return HStack(alignment: .top, spacing: Drawn.coverGap) {
            ArchiveCover(addresses: ArchiveCoverID.addresses(release: page.chosenId, group: desk.route.id),
                         size: ArchiveCoverSize.hero)
                .frame(width: Drawn.cover, height: Drawn.cover)
                .clipShape(DWCorners.coverShape)
                .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                .accessibilityHidden(true)
                // (U7a) a click on the front shown opens it full size (the Archive's 1200 - "Preview" by Core's rule
                // until deadwax gives the original); VoiceOver's button of its own
                .opensFullSize(.archive(ArchiveCoverID.addresses(release: page.chosenId, group: desk.route.id)),
                               album: page.title, artist: page.artist)
            VStack(alignment: .leading, spacing: 0) {
                Text(page.title)
                    .font(Typeface.Mac.text(.h1).weight(.bold))
                    .foregroundStyle(DWPalette.text)
                    .lineLimit(2)
                    .help(page.title)
                    .accessibilityAddTraits(.isHeader)
                if !page.artist.isEmpty {
                    artistLine
                        .padding(.top, 4)
                }
                metaLine
                    .padding(.top, 4)
                if !page.facts.isEmpty {
                    Text(page.facts)
                        .font(Typeface.Mac.mono(.label))
                        .foregroundStyle(DWPalette.t3)
                        .lineLimit(2)
                        .padding(.top, 6)
                }
                lines
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The credit: a link to its page in the accent, else words in the second colour.
    @ViewBuilder private var artistLine: some View {
        let words = Text(desk.page.artist)
            .font(Typeface.Mac.text(.h3))
            .lineLimit(1)
        if let open = desk.artist {
            Button(action: open) {
                words.foregroundStyle(DWPalette.acc)
            }
            .buttonStyle(.plain)
            .help(desk.page.artist)
        } else {
            words.foregroundStyle(DWPalette.t2)
        }
    }

    /// "1997 · Album · not in your library" - or its first parts and a dashed "maybe in your library".
    @ViewBuilder private var metaLine: some View {
        let page = desk.page
        if page.maybe.isEmpty {
            Text(page.meta.isEmpty ? " " : page.meta)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
                .accessibilityHidden(page.meta.isEmpty)
        } else {
            HStack(spacing: 6) {
                if !page.meta.isEmpty {
                    Text(page.meta + " \u{00B7}")
                }
                Text(page.maybe)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .overlay(DWCorners.chipShape.strokeBorder(DWPalette.t2, style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
            }
            .font(Typeface.Mac.text(.base))
            .foregroundStyle(DWPalette.t2)
            .accessibilityElement(children: .combine)
        }
    }

    /// The words under the facts: the maybe, GET_OFF, then the store line - or, deadwax out of reach, why no Get.
    @ViewBuilder private var lines: some View {
        let page = desk.page
        if !page.maybeNote.isEmpty {
            note(page.maybeNote)
        }
        if desk.getOff {
            note(RequestWords.getOff)
        }
        switch desk.storeLine {
        case .line(let line):
            line
                .frame(maxWidth: Drawn.storeWidth, alignment: .leading)
                .padding(.top, 10)
        case .offline:
            note(StoreLine.offline)
        case .nothing:
            EmptyView()
        }
    }

    private func note(_ words: String) -> some View {
        Text(words)
            .font(Typeface.Mac.text(.small))
            .foregroundStyle(DWPalette.t2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
    }

    // MARK: the tracklist

    /// No tracklist yet: its trouble (Try again), its wait, why nothing was asked, or no pressings - else the summary
    /// against the usual tracklist over the box.
    @ViewBuilder private var below: some View {
        let model = desk.model
        if let trouble = model.trouble {
            GroupTrouble(trouble: trouble, reload: desk.reload)
        } else if model.answer == nil {
            if desk.online {
                ProgressView()
                    .accessibilityLabel(Pressings.loading)
            } else {
                Text(Pressings.offline)
                    .font(Typeface.Mac.text(.base))
                    .foregroundStyle(DWPalette.t2)
            }
        } else if (model.answer?.releases ?? []).isEmpty {
            Text(Pressings.none)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                if let summary = desk.page.summary, !summary.text.isEmpty {
                    Text(summary.text)
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(summary.differs ? DWPalette.amberText : DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                tracklist
                    .layoutPriority(1)
            }
        }
    }

    private var tracklist: some View {
        let page = desk.page
        var rows: [Line] = page.tracks.map { (track: PressingTrack) -> Line in
            Line(id: track.key, number: track.number, title: track.title, mark: track.mark, length: track.length,
                 song: track.song, left: false)
        }
        var drawn: [MacTable.Line<String>] = []
        for track in page.tracks {
            if let heading = track.heading { drawn.append(.group(heading)) }
            drawn.append(.row(track.key))
        }
        if !page.missing.isEmpty {
            drawn.append(.group(Pressings.notOnThisPressing.titled))
            for (at, left) in page.missing.enumerated() {
                let id = "left|\(at)"
                rows.append(Line(id: id, number: "\u{2013}", title: left.title, mark: nil, length: left.length,
                                 song: false, left: true))
                drawn.append(.row(id))
            }
        }
        let headings = drawn.count - rows.count
        let tall = CGFloat(rowSize.boxHeight(rows: rows.count, headings: headings))
        let least = CGFloat(rowSize.boxLeast(rows: rows.count, headings: headings, room: boxRoom))
        // (U6a) its tracks named for type to select; its selection the song it was opened from, never let go by Escape
        return MacColumnList(columns: Self.columns, rows: rows, lines: drawn, key: "get",
                             named: { (line: Line) -> String in line.title }, selected: $selected,
                             open: { (_: Line) -> Void in },
                             menu: { (_: Line) -> EmptyModifier in EmptyModifier() }) { (line: Line, column: Int) in
            cell(line, column)
        }
        .frame(minHeight: least, maxHeight: tall)
        .clipShape(DWCorners.boxShape)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.frame, lineWidth: 1))
    }

    @ViewBuilder private func cell(_ line: Line, _ column: Int) -> some View {
        switch column {
        case 0:
            Text(line.number)
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
                .accessibilityHidden(line.left)
        case 1:
            Text(line.title)
                .foregroundStyle(line.left ? DWPalette.t2 : line.song ? DWPalette.acc : DWPalette.head)
                .fontWeight(line.song ? .semibold : nil)
                .lineLimit(1)
                .help(line.title)
                .accessibilityLabel(line.song ? line.title + SongSearch.songWords : line.title)
        case 2:
            HStack(spacing: 6) {
                if let mark = line.mark {
                    DWChip(words: mark.chip, tone: .caution)
                        .fixedSize()
                }
                let against = GetPageWords.against(line.mark, compared: desk.compared && !line.left)
                Text(against)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(line.mark == nil ? DWPalette.t3 : DWPalette.t2)
                    .lineLimit(1)
                    .help(against)
            }
        default:
            Text(line.length)
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
        }
    }
}
