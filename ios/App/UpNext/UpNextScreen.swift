import DeadwaxCore
import SwiftUI

/// Up Next (ui/src/app/UpNext.tsx), a sheet over Now Playing: what Core's `upNextView` says is to be drawn, and
/// nothing else - History, the songs already played, oldest first (2.1.3); the song playing (and, with Repeat One,
/// that it repeats); Shuffle and Repeat; Playing Next, with Clear, when songs have been added; the rest of the album or
/// list this time round, then "And N more songs."; and what comes after. Neither Repeat One's copies nor the later
/// times round are drawn.
///
/// A row's tap plays it now (PlayerModel.jump, by the row's key: a song in twice is two rows, and a key gone does
/// nothing); the songs it passes stay behind it, where Previous and History find them (James, 2026-11-11). A row of
/// History's - "{title}, play again" - ROLLS BACK to it (the web's 2.1.18, James: "so it just moves back up the list"):
/// the one list keeps its order, the playing point moves up to the row, and every row below it is to come, as drawn.
/// Nothing above the row changes, so with the scroll held the card - the row tapped, now playing - is where the row
/// was, under the finger; VoiceOver's focus goes to what plays next (the first row under the card, Done with none) and
/// "Playing {title}" is said - only once the jump took. History is hidden in Edit, and has no moves or removals. Edit
/// gives each row Move up, Move down and Remove - as VoiceOver actions, and as the List's own drag handle and the row's
/// own red (-), which takes the song out at once - each change made as it is made, a move staying in its group. Out of
/// Edit a row can't be swiped away, so a song isn't lost by a stray swipe; in Edit iOS offers no swipe (a List in Edit
/// takes none - notes/ios.md, "Up Next: one tap to take a song out"), so the (-) is the one action, in place of the
/// system's two (its (-), then Delete). What changed is read out, and VoiceOver's focus goes where the web's goes
/// (Pinned's rule): a moved row where it went; after a removal the next row, the one before at the end, Done with none;
/// Clear to the Shuffle chip; Edit to Done; a row's tap to the row after it - after a list row's, Playing Next's head,
/// carried after it - (Playing Next's last to the list's first), or Done, once the card is back at the top so it lands
/// in view. Each opening starts at the song playing, History above it scrolled up to, out of Edit; the song playing put
/// back at the top whenever it changes (a song's end, Next, Previous, an Up Next row's tap) or Edit goes on or off -
/// never for Shuffle, Repeat, Clear or Edit's moves, and not after a tap above the card (a roll-back). A bottom margin
/// lets the card reach the top near an album's end, where scrollTo would stop short. Done ends Edit, else closes; the
/// sheet closes by itself once nothing is queued.
///
/// PLAY HISTORY THAT LASTS (app 0.8; the web's 2.1.15, notes/ios.md "Play history on the phone" - James: "so you can
/// always look back and see what you played yesterday"): above History, ONE CONTINUOUS LIST goes on back through every
/// song the person has played, on this phone and on the web - no headings at all (History's own is gone too), no
/// times, skips drawn like plays. HistoryModel holds deadwax's pages and this phone's own starts; Core's
/// PlayHistory.pastRows leaves out every start the queue's own rows draw, so each is drawn once. Its next older page is
/// asked for as one of the list's first rows comes into view once the sheet has been placed at the song playing - a
/// spinner over the list's top while it comes, said in a listener's words with Try again if it can't (ErrorWords) -
/// and anything landing above what is in view holds the view where it was: the topmost row in view put back at the
/// top. (The web's 2.1.18) An older row's tap rolls back to it, as History's does (PlayerModel.rollBack): it and every
/// older row below it come back into the queue ahead of History's songs, and it plays - drawn as songs to come, never
/// above as well. The card is where the row was, focus to what plays next, "Playing {title}" said. Hidden in Edit.
///
/// Phase 2 (phase2-downloads.md 4.3.1): every song carries its download mark at the end of its line (the album row's
/// DownloadMark, outside the line's words), in Edit too; and while deadwax can't be reached, a song not on this phone
/// is dimmed - not a button out of Edit, its minus and handle still whole in it; the song playing's card is marked,
/// never dimmed. VoiceOver hears the state as the row's value. No download control here. The mark and the dim are
/// small views of their own, so a download's progress redraws them, never this list.
///
/// RADIO AND AUTOPLAY (Last.fm, slice A3 - deadwax-plans/lastfm.md 3.5; notes/ios.md "Last.fm, slice A3"): while Last.fm
/// is on, "Autoplay" after Repeat - on the phone the foot's flat button as Shuffle's and Repeat's, on the Mac (R16) the
/// dock header's `.btn.sm` - lit and "selected" while on, its hint "Keeps playing similar songs from your library when the
/// queue ends." Off by default. The rows Autoplay gave the queue, the list's tail, are drawn under a heading of their
/// own, "Autoplay" (Core's Station.split), after the list's own under its title; a radio's songs are the list itself.
/// They come out in Edit as any of the list's rows, and move among themselves (a drag stays under its heading, as it
/// stays in its group; the move is made in the whole list's places). Shuffle is dimmed while the queue has a station,
/// as during a library's shuffle.
///
/// (The panel review's R16 - notes/ios.md "The panel review, R16: the Mac's dock tabs (2026-11-26)"; Album.dc.html's
/// panel) In the Mac's dock no bar, no title, no Done - Escape is the panel's (MacPanel): a DockHeader with Shuffle,
/// Repeat and Autoplay as `.btn.sm`s lit while on, History and Clear at the right (in a ••• where the panel's 400 can't
/// hold them all); `.navh` headings - Playing, Playing Next, "Next from …", Autoplay - over the song playing (a row 44
/// tall on the selection's ground at a box's corners) and the rows (DockQueueRow: since the queue's covers, 2 Dec,
/// each its song's cover, 40 tall - View ▸ Row Size's Large where it is larger); the time left at the foot as before.
///
/// THE MAC'S QUEUE WITHOUT EDIT (U3b - deadwax-plans/u3-build.md, App Design's answer 8 and its pins of 3 Dec, James's to
/// overrule; notes/ios.md "The Mac's queue without Edit (U3b)"): the dock has no Edit or Done, and its rows work as the
/// Mac's other lists' (MacTable, Core's MacQueue): a click selects one row (`picked`, drawn in the lists' selection
/// colours) and gives the queue the keyboard; a double-click or Return plays it - a song to come jumped to, History's
/// and an older song's rolled back to, the calls their taps make on the phone - and ↑ ↓ Home End move the selection.
/// Delete, or a right-click's Remove, takes a song to come out at once (no question, as Edit's (-) asked none) and the
/// selection goes to the next song to come after it - Delete (after review, App Design's ruling of 3 Dec) only with the
/// pointer over the queue's list, a guard to be looked at again after James's checks; the rows Edit left fixed (the song
/// playing, History's, the older songs) have no Remove and Delete leaves them. A song to come drags to move within its
/// group (`onMove`, outside Edit on the Mac alone), with no handle drawn. VoiceOver's Move up, Move down and Remove stay
/// each song to come's actions. The queue's keys are heard only while it has the keyboard: Space and the player's own
/// keys are never its. The phone's queue is exactly as it was: Edit, its (-), its handles, a tap that plays.
///
/// THE QUEUE'S COVERS (2 Dec - iphone-redesign.md "Changed 1 Dec: the queue's rows have covers and more room",
/// iQueueCovers.dc.html; mac-redesign.md "Decided 1 Dec: the Mac's queue has covers too"; notes/ios.md "The queue's
/// covers"): every row is one row - the older songs, History's, the song playing's and the songs to come - its song's
/// cover at its left, its title over "Artist · Album" - the artist alone under its album's own "Next from …" (App
/// Design's rule, both apps: QueuePageWords.artistAlone) - its length: 64 tall on the phone, the cover 44 and 12 from
/// the words. Each cover is the app's one cover cache's (CoverCache, through CoverImage), asked at a list row's size
/// (CoverSize.row, 128 - LibraryCover, as the Library's and Songs' rows ask theirs): asked as its row comes into view
/// and called off as it leaves, one fetch for every row showing the same cover, drawn at once when the cache holds it,
/// and in a frame of its own size, so a cover landing moves nothing. Hidden from VoiceOver: every row says what it
/// said before.
struct UpNextScreen: View {
    /// (R3b) In the sheet over Now Playing (iQueue): `‹ Now Playing` and the strip at its top, History, Clear and Edit at
    /// the top's right, the song playing as the selected row first - (R3b's review) no heading over it, nor over
    /// Playing Next's songs after it: the top has said where the page is - "Next from …" over the list, (the queue's
    /// covers) rows 64 tall, each with its cover, and Shuffle, Repeat and the time left at its foot. Nil in the Mac's
    /// side panel (R16: the dock's header, `.navh`s and rows), with the time left at its foot in the Mac's look.
    var sheet: SheetTop?

    @Environment(PlayerModel.self) private var player
    @Environment(DownloadModel.self) private var downloads
    @Environment(HistoryModel.self) private var history
    @Environment(Reachability.self) private var reachability
    @Environment(ServerModel.self) private var server
    @Environment(\.dismiss) private var dismiss
    /// (The Mac app, slice 3) Drawn in the desktop frame's side panel: Done puts the panel away (MacPanel).
    @Environment(\.inSidePanel) private var inSidePanel
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Edit, on the phone alone since U3b: the Mac's queue has none.
    @State private var editing = false
    /// (U3b) The Mac's selected row - one at a time, none at first; kept while it is drawn (MacTable.kept), else none.
    @State private var picked: MacQueue.Row?
    /// (U3b) The Mac's queue has the keyboard: a click on a row gives it, and its keys are heard only then.
    @FocusState private var keys: Bool
    /// (U3b, after review - App Design's ruling of 3 Dec) The pointer is over the Mac's queue's list (its onHover): Delete
    /// takes a song out only then, never with the pointer on an album's tile or the player bar. A guard chosen because
    /// nobody could run the app to see where the keyboard really goes - to be looked at again after James's checks.
    @State private var pointerOver = false
    /// (U3b, after review) The songs to come the Mac's queue took out since its rows last changed: in a song's last
    /// moments the queue holds a removal for the next song, the row still drawn meanwhile - so the selection after a
    /// Delete passes them by (MacQueue.afterRemoving) and Delete again takes the next one out, never one already gone.
    @State private var takenOut: Set<Int> = []
    /// The entry a roll-back moved to (a tap above the card): its change of song keeps the scroll where it is - nothing
    /// above the row tapped changed, so the card is where the row was, under the finger.
    @State private var holdAt: Int?
    /// Where an Up Next row's tap sends VoiceOver's focus - what plays next - set once the card is back at the top, so
    /// it lands on a row in view (the web's "so focus lands in view"): History grew above the card, which pushed the
    /// row down, maybe out of the List's drawn cells, until the scroll.
    @State private var focusAtCard: Focus?
    @AccessibilityFocusState private var focus: Focus?
    /// (app 0.8) The rows in view, and whether the sheet has been placed at the song playing - kept outside SwiftUI's
    /// state, so scrolling redraws nothing.
    @State private var seen = Seen()

    /// Where VoiceOver's focus goes after a change.
    enum Focus: Hashable {
        case row(Int)
        /// (app 0.8) an older row's, by its key
        case past(String)
        case done
        case shuffle
    }

    /// What is drawn above the song playing, and the moments it changes for anything else - what the view is held
    /// through (`hold`).
    private struct Above: Equatable {
        let past: [String]
        let failed: Bool
        let playing: Int?
        let editing: Bool
    }

    /// The rows in view (the older rows by key, History's and the queue's by theirs, the card), by their own
    /// onAppear and onDisappear.
    @MainActor
    private final class Seen {
        var ids: Set<AnyHashable> = []
        /// the sheet has been scrolled to the song playing once: rows above it seen since were scrolled to
        var placed = false
    }

    /// (The queue's covers, 2 Dec - iQueueCovers.dc.html) Every row on the phone, the song playing's too: 64 tall at
    /// least, where a row was 48 and the song playing's 60 (iQueue's `.row`, `.row.tall`) - growing with its words at
    /// the larger text sizes as before, its cover keeping its size - its cover 44 at its left (the song playing's, R3b's
    /// `.row.tall .cover`, now every row's), 12 from its words. (R16) The dock's rows are DockLook's.
    fileprivate static let row: Double = 64             // drawn: iQueueCovers .row height
    private static let rowCover: CGFloat = 44           // drawn: iQueueCovers .row .cover width and height
    private static let coverGap: CGFloat = 12           // drawn: iQueueCovers .row .grow padding-left
    /// (R3b) iQueue: its rows' sides (`.row > div` padding 16; the Mac's dock's 10), the heading's room under its words
    /// (`.row.grp` padding-bottom 6), and the foot (`.f` height 60, gap 8, padding 0 16px).
    private static let side: CGFloat = 16
    private static let macSide: CGFloat = 10
    private static let headingFoot: CGFloat = 6
    private static let foot: Double = 60
    private static let footGap: CGFloat = 8
    /// The song playing's card, scrolled to the top - (R3b) on the phone its row.
    private static let card = "playing"
    /// Lower bounds of the card with the chips under it, and of a row - so the bottom margin made from them is never
    /// too little for the card to reach the top (at most a little more than needed).
    private static let cardAtLeast: CGFloat = 120
    private static let rowAtLeast: CGFloat = 56

    init(sheet: SheetTop? = nil) {
        self.sheet = sheet
    }

    /// (R3b) The phone's page, iQueue's: in the sheet's top, with its own rows.
    private var phone: Bool { sheet != nil }

    var body: some View {
        let view = player.upNext
        let listRows = view.list?.rows ?? []
        let editable = !view.added.isEmpty || !listRows.isEmpty
        //? (app 0.8) the older rows above History - none in Edit - each start drawn once (PlayHistory.pastRows)
        let past = editing || view.playing == nil ? [] : PlayHistory.pastRows(history.plays, queue: player.queue)
        let failure = editing ? nil : history.failure
        let above = Above(past: past.map(\.key), failed: failure != nil, playing: playingKey, editing: editing)
        //? (U3b) the rows the Mac's selection moves through, in the order drawn, and where the songs to come begin
        let order = MacQueue.rows(past: past.map(\.key), view)
        let card = MacQueue.card(past: past.map(\.key), view)
        NavigationStack {
            GeometryReader { space in
                ScrollViewReader { proxy in
                    List {
                        if let playing = view.playing {
                            //? (2.1.3) the songs already played, above the song playing - scrolled up to; not in Edit.
                            //? (app 0.8) One list with no heading: every song played before, oldest at the top, then
                            //? the queue's own History
                            if !editing && (!past.isEmpty || !view.history.isEmpty || failure != nil) {
                                Section {
                                    if let failure {
                                        VStack(alignment: .leading, spacing: 8) {
                                            ErrorNote(failure, failed: UpNextWords.earlierFailed, retry: true)
                                            Button(UpNextWords.tryAgain.titled) { history.retry() }
                                                .modifier(QueueTryAgain(phone: phone))
                                        }
                                        .modifier(QueuePhoneNote(phone: phone, side: Self.side))
                                    }
                                    ForEach(Array(past.enumerated()), id: \.element.key) { index, row in
                                        //? (U3b) on the Mac a click selects it, a double-click or Return rolls back
                                        Group {
                                            if phone {
                                                pastRow(row)
                                            } else {
                                                macPastRow(row)
                                            }
                                        }
                                        .accessibilityFocused($focus, equals: .past(row.key))
                                        .onAppear { appeared(row.key, at: index) }
                                        .onDisappear { seen.ids.remove(row.key) }
                                    }
                                    ForEach(Array(view.history.enumerated()), id: \.element.key) { index, row in
                                        Group {
                                            if phone {
                                                historyRow(row)
                                            } else {
                                                macHistoryRow(row)
                                            }
                                        }
                                        .accessibilityFocused($focus, equals: .row(row.key))
                                        .onAppear { appeared(row.key, at: past.count + index) }
                                        .onDisappear { seen.ids.remove(row.key) }
                                    }
                                }
                            }

                            Section {
                                if phone {
                                    //? (R3b's review) the selected row first, no heading over it: `‹ Now Playing`
                                    //? over the strip has said it
                                    playingRow(playing)
                                        .id(Self.card)
                                        .onAppear { seen.ids.insert(Self.card) }
                                        .onDisappear { seen.ids.remove(Self.card) }
                                } else {
                                    //? (R16) the dock's: under its `.navh`, the selected row - Shuffle and Repeat are
                                    //? the dock's header's
                                    macHeading(MacDock.Words.playing)
                                    macPlaying(playing)
                                        .id(Self.card)
                                        .onAppear { seen.ids.insert(Self.card) }
                                        .onDisappear { seen.ids.remove(Self.card) }
                                }
                                if view.repeatOne {
                                    note(UpNextWords.repeatingOne)
                                }
                                if player.paged != nil {
                                    note(UpNextWords.shufflingLibrary)
                                }
                            }

                            if !view.added.isEmpty {
                                if phone {
                                    //? (R3b's review) no heading: Playing Next's songs follow the song playing, each
                                    //? with its artist and album, the album's own rows under "Next from …" after them
                                    Section {
                                        rows(view.added) { index in
                                            view.added.indices.contains(index + 1) ? view.added[index + 1] : listRows.first
                                        }
                                    }
                                } else {
                                    //? (R16) under its `.navh`; Clear is the dock's header's
                                    Section {
                                        macHeading(UpNextWords.playingNext)
                                        rows(view.added) { index in
                                            view.added.indices.contains(index + 1) ? view.added[index + 1] : listRows.first
                                        }
                                    }
                                }
                            }

                            if let whole = view.list {
                                //? (Last.fm, A3) the list's own rows under its title, then Autoplay's under theirs -
                                //? one group of rows, drawn in two parts (`part`), so a move or a removal is the list's
                                let split = player.stationSplit(whole)
                                let own = split.list?.rows.count ?? 0
                                //? (the queue's covers, App Design's rule, both apps) under the album's own "Next from
                                //? …" each row's line is its artist alone: the heading has said the album
                                let alone = split.list.map { QueuePageWords.artistAlone($0.rows, title: $0.title) } ?? false
                                if phone {
                                    if let list = split.list {
                                        Section {
                                            heading(Self.titledHeading(list.title))
                                            //? (2.1.3) Playing Next is carried after a list row tapped: what plays next
                                            //? is its head. (The queue's covers) Its rows are every row's, an album's
                                            //? too: cover, title, line - one row for the whole list; the line the
                                            //? artist alone under the album's own heading.
                                            rows(whole.rows, part: 0..<own, artistAlone: alone) { index in
                                                view.added.first ?? (whole.rows.indices.contains(index + 1) ? whole.rows[index + 1] : nil)
                                            }
                                            if list.more > 0 {
                                                note(UpNextWords.more(list.more))
                                            }
                                        }
                                    }
                                    if !split.autoplay.isEmpty {
                                        Section {
                                            heading(LastfmWords.autoplay.titled)
                                            rows(whole.rows, part: own..<whole.rows.count) { index in
                                                view.added.first ?? (whole.rows.indices.contains(index + 1) ? whole.rows[index + 1] : nil)
                                            }
                                        }
                                    }
                                } else {
                                    //? (R16) Album.dc.html's: "Next from …" a `.navh` over the list's rows - (the queue's
                                    //? covers) each its cover, its title over its line, an album's too (its artist alone
                                    //? under its own heading), as the phone's - then Autoplay's under theirs
                                    if let list = split.list {
                                        Section {
                                            macHeading(Self.titledHeading(list.title))
                                            //? (2.1.3) Playing Next is carried after a list row tapped: what plays next
                                            //? is its head
                                            rows(whole.rows, part: 0..<own, artistAlone: alone) { index in
                                                view.added.first ?? (whole.rows.indices.contains(index + 1) ? whole.rows[index + 1] : nil)
                                            }
                                            if list.more > 0 {
                                                note(UpNextWords.more(list.more))
                                            }
                                        }
                                    }
                                    if !split.autoplay.isEmpty {
                                        Section {
                                            macHeading(LastfmWords.autoplay)
                                            rows(whole.rows, part: own..<whole.rows.count) { index in
                                                view.added.first ?? (whole.rows.indices.contains(index + 1) ? whole.rows[index + 1] : nil)
                                            }
                                        }
                                    }
                                }
                            }

                            if let then = view.then {
                                Section {
                                    note(then)
                                }
                            }
                        }
                    }
                    .modifier(QueueListLook(phone: phone))
                    //? near an album's end the card can't reach the top - scrollTo stops where the content ends - so room
                    //? below it, from lower bounds of what follows the card: never too little, at most a little more
                    .contentMargins(.bottom, room(space.size.height, view), for: .scrollContent)
                    .environment(\.editMode, .constant(editing ? .active : .inactive))
                    //? (U3b) the Mac's keys, heard while the queue has the keyboard (a click on a row gives it): ↑ ↓ Home
                    //? End and Return, the Mac's lists' own (listKeys), and Delete (deleteKey) - (after review) Delete
                    //? only with the pointer over this list (`pointerOver`). None on the phone
                    .modifier(MacQueueKeys(phone: phone, focused: $keys, over: $pointerOver,
                                           press: { (key: ListKey) -> KeyPress.Result in
                        pressed(key, order: order, card: card, past: past, proxy: proxy)
                    }, delete: deleted))
                    //? (app 0.8) an older page on its way: over the list's top, so nothing in it moves
                    .overlay(alignment: .top) {
                        if history.loading && !editing {
                            //? (R16) no material: the sheet's own ground on the phone, a box of the look's on the Mac
                            ProgressView()
                                .padding(10)
                                .modifier(QueueLoadingGround(phone: phone))
                                .padding(.top, 8)
                                .accessibilityLabel(UpNextWords.loadingEarlier)
                        }
                    }
                    //? (R3b) the time left at the foot: on the phone with Shuffle and Repeat (iQueue's), on the Mac in
                    //? the dock's look
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        if phone {
                            phoneFoot(view)
                        } else {
                            macFoot(view)
                        }
                    }
                    .onAppear {
                        toCard(proxy)
                        history.opened()
                    }
                    .onChange(of: above) { old, now in hold(old, now, view, proxy) }
                    .onChange(of: scenePhase) { _, phase in
                        //? back at the front: what the web played meanwhile
                        if phase == .active { history.refresh() }
                    }
                    //? the network back: the newest page, not asked offline
                    .onChange(of: reachability.online) { _, online in
                        if online { history.refresh() }
                    }
                    //? an older page landed with the rows near the top still in view: none came into view to ask for
                    //? the next, so it is asked for here
                    .onChange(of: history.landed) { _, _ in askAgainNearTop() }
                    .onChange(of: playingKey) { _, now in
                        let target = focusAtCard
                        focusAtCard = nil
                        if let held = holdAt, held == now {
                            holdAt = nil
                            return
                        }
                        holdAt = nil
                        toCard(proxy, then: target)
                    }
                    .onChange(of: editing) { _, _ in toCard(proxy) }
                    //? (U3b) the Mac's selection follows the rows: kept while its row is drawn, else none - never
                    //? another row in its place (MacTable.kept), a played row (now the card) included. (After review)
                    //? The rows changed: whatever was taken out has gone, or is drawn again as the queue now is
                    .onChange(of: order) { _, now in
                        takenOut = []
                        let kept = MacQueue.kept(picked, in: now)
                        if kept != picked { picked = kept }
                    }
                    .queueTop(sheet) {
                        phoneTop(view, editable: editable, earlier: !past.isEmpty || !view.history.isEmpty, proxy: proxy)
                    } mac: {
                        macTop(view, earlier: !past.isEmpty || !view.history.isEmpty, proxy: proxy)
                    }
                }
            }
        }
        // the marks' progress, once for the sheet (it asks the session only while something is fetching)
        .task { await downloads.followProgress() }
        .onChange(of: player.hasQueue) { _, queued in
            if !queued { close() }
        }
        .onChange(of: editable) { _, can in
            if !can { editing = false }
        }
    }

    /// Put away: the sheet over Now Playing, or (the Mac app, slice 3) the desktop frame's side panel.
    private func close() {
        if inSidePanel { navigation.closePanel() } else { dismiss() }
    }

    // MARK: the tops (R3b)

    /// (R16) The Mac's dock's header (Album.dc.html's): Shuffle, Repeat and Autoplay at the left (macModes); History
    /// and Clear at the right - in a ••• where the panel's 400 can't hold them beside the three (with Done beside them,
    /// Autoplay with "Repeat one"; since U3b none of today's words: the ••• is the fallback - test_ios_dock_look.py
    /// works it out). (U3b, App Design's answer 8 of 3 Dec) No Edit or Done: a song to come
    /// is selected, played, taken out and dragged as a Mac list's row is, so the header holds no Escape of its own -
    /// Escape is the panel's (MacPanel's key), as on every other tab.
    private func macTop(_ view: UpNextView, earlier: Bool, proxy: ScrollViewProxy) -> some View {
        let clearable = !view.added.isEmpty
        //? (U3b) labelled: with no trailing (Edit's place), a bare trailing closure could be either side's init
        return DockHeader(leading: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DockLook.headerGap) {
                    macModes
                    Spacer(minLength: 0)
                    Button(UpNextWords.history.titled) { toHistory(proxy) }
                        .disabled(!earlier)
                    Button(UpNextWords.clear.titled, action: clear)
                        .disabled(!clearable)
                }
                HStack(spacing: DockLook.headerGap) {
                    macModes
                    Spacer(minLength: 0)
                    Menu {
                        Button(UpNextWords.history.titled) { toHistory(proxy) }
                            .disabled(!earlier)
                        Button(UpNextWords.clear.titled, action: clear)
                            .disabled(!clearable)
                    } label: {
                        Image(systemName: "ellipsis")
                            .accessibilityLabel(QueuePageWords.more)
                    }
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
            }
        })
        .background(DWPalette.panel)
    }

    /// (R16) The dock's Shuffle, Repeat and (Last.fm, A3) Autoplay, as `.btn.sm`s: each lit while on (`.btn.on`) and
    /// "selected" to VoiceOver - Shuffle dimmed during a library's shuffle, and while the queue has a station; Autoplay
    /// only while Last.fm is on, with its hint. One group for VoiceOver, as the chips were.
    private var macModes: some View {
        let mode = player.repeatMode
        return HStack(spacing: DockLook.headerGap) {
            Button(UpNextWords.shuffle.titled, action: toggleShuffle)
                .buttonStyle(DWButtonStyle(kind: player.shuffle ? .on : .normal, size: .small))
                .disabled(player.paged != nil || player.stationHoldsShuffle)
                .accessibilityAddTraits(player.shuffle ? .isSelected : [])
                .accessibilityFocused($focus, equals: .shuffle)
            Button(repeatLabel(mode).titled, action: cycleRepeat)
                .buttonStyle(DWButtonStyle(kind: mode != .off ? .on : .normal, size: .small))
                .accessibilityAddTraits(mode != .off ? .isSelected : [])
            if server.access.lastfm == .on {
                Button(LastfmWords.autoplay.titled, action: toggleAutoplay)
                    .buttonStyle(DWButtonStyle(kind: player.autoplay ? .on : .normal, size: .small))
                    .accessibilityAddTraits(player.autoplay ? .isSelected : [])
                    .accessibilityHint(LastfmWords.autoplayHint)
                    .help(LastfmWords.autoplayHint)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(UpNextWords.modesGroup)
    }

    /// (R3b) The phone's top's right (iQueue's): History - the songs before the one playing, scrolled to - and Clear,
    /// then Edit (Done while editing - focused after a change with nothing left to focus, as the old Done was; dimmed
    /// with nothing to edit). From xLarge text the two go into a ••• beside Edit (`folds`): `‹ Now Playing` (17), History,
    /// Clear and Edit (13.5, 11 either side, 8 apart) and the bar's margins take about 362 of a 375-point phone at Large
    /// (0.55 em a letter, taken wide), and would take about 395 at xLarge; folded, about 323 at xxxLarge, where the top
    /// stops growing (test_ios_nowplaying_pages_look.py works it out).
    @ViewBuilder
    private func phoneTop(_ view: UpNextView, editable: Bool, earlier: Bool, proxy: ScrollViewProxy) -> some View {
        let clearable = !view.added.isEmpty
        if !editing {
            if Self.folds(dynamicTypeSize) {
                Menu {
                    Button(UpNextWords.history.titled) { toHistory(proxy) }
                        .disabled(!earlier)
                    Button(UpNextWords.clear.titled, action: clear)
                        .disabled(!clearable)
                } label: {
                    Image(systemName: "ellipsis")
                        .accessibilityLabel(QueuePageWords.more)
                }
                .menuStyle(.button)
                .buttonStyle(DWButtonStyle(size: .small))
            } else {
                Button(UpNextWords.history.titled) { toHistory(proxy) }
                    .buttonStyle(DWButtonStyle(size: .small))
                    .disabled(!earlier)
                Button(UpNextWords.clear.titled, action: clear)
                    .buttonStyle(DWButtonStyle(size: .small))
                    .disabled(!clearable)
            }
        }
        Button((editing ? UpNextWords.done : UpNextWords.edit).titled) {
            if editing {
                editing = false
            } else {
                editing = true
                refocus(.done)
            }
        }
        .buttonStyle(DWButtonStyle(size: .small))
        .disabled(!editing && !editable)
        .accessibilityFocused($focus, equals: .done)
    }

    /// From xLarge text, History and Clear in a ••• (the arithmetic is phoneTop's).
    static func folds(_ size: DynamicTypeSize) -> Bool {
        size > .large
    }

    /// (R3b) History: the songs played before the one playing scrolled into view - the song playing's row at the
    /// view's foot, what was played before over it - as a swipe down to them would.
    private func toHistory(_ proxy: ScrollViewProxy) {
        withAnimation { proxy.scrollTo(Self.card, anchor: .bottom) }
    }

    /// (R3b) The phone's foot (iQueue's `.f`): Shuffle and Repeat, lit while on (VoiceOver's "selected"), and the time
    /// left at the right - capped at xxxLarge as a bar is; where the three don't fit on one line (the larger sizes, a
    /// long "over 1 hr 12 min left"), the time left goes on a line of its own under the two, never pushing them off.
    private func phoneFoot(_ view: UpNextView) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Self.footGap) {
                modeButtons
                Spacer(minLength: 0)
                QueueTimeLeftLine(view: view)
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: Self.footGap / 2) {
                HStack(spacing: Self.footGap) {
                    modeButtons
                }
                QueueTimeLeftLine(view: view)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, Self.footGap)
        }
        .padding(.horizontal, Self.side)
        .lookHeight(Self.foot)
        .frame(maxWidth: .infinity)
        .background(DWPalette.panel)
        .overlay(alignment: .top) { DWRule(colour: DWPalette.line) }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// (R3b) The foot's Shuffle and Repeat: each lit while on, and "selected" to VoiceOver; Shuffle dimmed during a
    /// library's shuffle, as its chip was - and (Last.fm, A3) while the queue has a station, unless it is on (it can be
    /// turned off). Then Autoplay, while
    /// Last.fm is on: lit and "selected" while on, with its hint. The three fit a 375-point phone on one line at
    /// xxxLarge, where the foot stops growing (test_ios_lastfm_a3.py works it out); the time left goes under them.
    @ViewBuilder private var modeButtons: some View {
        let mode = player.repeatMode
        Button(action: toggleShuffle) {
            Text(UpNextWords.shuffle.titled)
        }
        .buttonStyle(DWButtonStyle(kind: player.shuffle ? .on : .normal))
        .disabled(player.paged != nil || player.stationHoldsShuffle)
        .accessibilityAddTraits(player.shuffle ? .isSelected : [])
        .accessibilityFocused($focus, equals: .shuffle)
        Button(action: cycleRepeat) {
            Text(repeatLabel(mode).titled)
        }
        .buttonStyle(DWButtonStyle(kind: mode != .off ? .on : .normal))
        .accessibilityAddTraits(mode != .off ? .isSelected : [])
        if server.access.lastfm == .on {
            Button(action: toggleAutoplay) {
                Text(LastfmWords.autoplay.titled)
            }
            .buttonStyle(DWButtonStyle(kind: player.autoplay ? .on : .normal))
            .accessibilityAddTraits(player.autoplay ? .isSelected : [])
            .accessibilityHint(LastfmWords.autoplayHint)
        }
    }

    /// (R3b) The Mac's foot: the time left, in the dock's look - a row's height, under the line's edge, (R3b's review)
    /// at its left, as the status bar's words are.
    private func macFoot(_ view: UpNextView) -> some View {
        HStack(spacing: 0) {
            QueueTimeLeftLine(view: view)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Self.macSide)
        .lookHeight(DWLook.here.rowHeight)
        .background(DWPalette.panel)
        .overlay(alignment: .top) { DWRule(colour: DWPalette.line) }
    }

    /// The entry playing, by its key (a plain queue's, its place): what changes when the song playing does - a song's
    /// end, Next, Previous, a tap - and nothing else does.
    private var playingKey: Int? {
        let queue = player.queue
        guard queue.current != nil else { return nil }
        guard let marks = queue.upNext?.marks, marks.indices.contains(queue.index) else { return queue.index }
        return marks[queue.index].key
    }

    /// The bottom margin that lets the card reach the top: the screen's height less lower bounds of the card and the
    /// rows after it; none once they fill it.
    private func room(_ height: CGFloat, _ view: UpNextView) -> CGFloat {
        let after = view.added.count + (view.list?.rows.count ?? 0)
        return max(0, height - Self.cardAtLeast - Self.rowAtLeast * CGFloat(after))
    }

    /// The song playing's card to the top, History above it scrolled off - once the change has been drawn - and then
    /// VoiceOver's focus to `target`, if any (an Up Next row's tap: what plays next, now in view).
    private func toCard(_ proxy: ScrollViewProxy, then target: Focus? = nil) {
        Task { @MainActor in
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { proxy.scrollTo(Self.card, anchor: .top) }
            seen.placed = true
            if let target { focus = target }
        }
    }

    /// (app 0.8) A row above the song playing came into view: one of the list's first `HistoryAsking.near`, once the
    /// sheet has been placed (scrolled up to, then), asks for the next older page - while there is one, none is on its
    /// way, and the last older one didn't fail (Try again asks then; the newest page's failure never stops it).
    private func appeared(_ id: AnyHashable, at index: Int) {
        seen.ids.insert(id)
        guard seen.placed, index < HistoryAsking.near, history.mayAskOlder else { return }
        history.older()
    }

    /// (app 0.8) An older page landed: the next asked for at once when a row among the list's first
    /// `HistoryAsking.near` is still in view (HistoryAsking.asksAgain) - a page that added no row above them brings
    /// none into view to ask.
    private func askAgainNearTop() {
        guard seen.placed, !editing, player.upNext.playing != nil, history.mayAskOlder else { return }
        let order = PlayHistory.pastRows(history.plays, queue: player.queue).map { AnyHashable($0.key) }
            + player.upNext.history.map { AnyHashable($0.key) }
        if HistoryAsking.asksAgain(order, inView: seen.ids, more: history.more) { history.older() }
    }

    /// (app 0.8) Something above changed - a page of older songs landed, the newest page came, a failure said or let
    /// go - with the same song playing, in or out of Edit as before (those put the card back at the top themselves):
    /// the view held where it was, the topmost row in view put back at the top - unless nothing above it changed.
    /// Before the sheet is placed, nothing to hold.
    private func hold(_ old: Above, _ now: Above, _ view: UpNextView, _ proxy: ScrollViewProxy) {
        guard seen.placed, old.playing == now.playing, old.editing == now.editing else { return }
        let below: [AnyHashable] = view.history.map { AnyHashable($0.key) } + [AnyHashable(Self.card)]
            + view.added.map { AnyHashable($0.key) } + (view.list?.rows ?? []).map { AnyHashable($0.key) }
        let order = old.past.map { AnyHashable($0) } + below
        guard let anchor = order.first(where: { seen.ids.contains($0) }) else { return }
        if let key = anchor.base as? String, key != Self.card {
            guard let place = now.past.firstIndex(of: key) else { return }
            if place == old.past.firstIndex(of: key) && old.failed == now.failed { return }
        }
        Task { @MainActor in
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                if let key = anchor.base as? Int {
                    proxy.scrollTo(key, anchor: .top)
                } else if let key = anchor.base as? String {
                    proxy.scrollTo(key, anchor: .top)
                }
            }
        }
    }

    // MARK: the song playing, and Shuffle and Repeat

    /// (R16) The dock's song playing (Album.dc.html's `.row.on`): 44 tall on the selection's ground and edge at a box's
    /// corners, 8 in from the panel's sides - its cover (30), its title, "Artist · Album" under it, its mark and its
    /// length in M PLUS 1 Code at the right. One element and a heading, as the card was; marked, never dimmed. (The
    /// queue's covers come sooner, 2 Dec) Its cover a larger size held while its own comes, as every queue row's.
    private func macPlaying(_ playing: QueueTrack) -> some View {
        let line = UpNextWords.songLine(artist: playing.artist, album: playing.album)
        let cover = CoverSource.navidrome(playing.coverArt ?? "")
        return HStack(spacing: DockLook.rowSide) {
            CoverImage(id: playing.coverArt, size: DockLook.playingCover, standIn: true)
                .frame(width: DockLook.playingCover, height: DockLook.playingCover)
                .clipShape(DWCorners.coverShape)
                // (U7a) a click opens it full size
                .coverClick(cover, album: playing.album, artist: playing.artist)
            VStack(alignment: .leading, spacing: 1) {
                Text(playing.title)
                    .font(DockType.words.weight(.semibold))
                    .lineLimit(1)
                    .help(playing.title)
                if !line.isEmpty {
                    Text(line)
                        .font(DockType.small)
                        .lineLimit(1)
                        .help(line)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            UpNextSongMark(songID: playing.id)
            Text(AboutCard.trackTime(playing.duration))
                .font(DockType.smallReadout)
                .frame(width: DockLook.lengthWidth, alignment: .trailing)
        }
        .foregroundStyle(DWPalette.selt)
        .padding(.horizontal, DockLook.rowSide)
        .frame(height: DockLook.playingRow)
        .background(DWPalette.selbg, in: DWCorners.boxShape)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.selbd, lineWidth: 1))
        .accessibilityElement(children: .combine)
        //? (2.1.3) the song playing's title a heading, as the web's: between History and what's to come
        .accessibilityAddTraits(.isHeader)
        // (U7a) one element: its cover is its action, Show Cover Full Screen
        .coverAction(cover, album: playing.album, artist: playing.artist)
        .modifier(UpNextDownload(songID: playing.id, part: .card))
        .dockListRow(rule: false)
    }

    /// (R16) A `.navh` in the dock's list - Playing, Playing Next, "Next from …", Autoplay: 11.5 semibold in the label's
    /// colour, 13 above and 4 below, at the header's 12 from the panel's side; a heading for VoiceOver.
    private func macHeading(_ words: String) -> some View {
        Text(words)
            .font(DockType.heading)
            .foregroundStyle(DWPalette.label)
            .lineLimit(1)
            //? (R16's review) "Next from …" cut short in the 400 keeps its whole for the pointer
            .help(words)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, DockLook.headerSide - DockLook.rowInset)
            .padding(.top, Self.navhAbove)
            .padding(.bottom, Self.navhBelow)
            .accessibilityAddTraits(.isHeader)
            .dockListRow(rule: false)
    }

    /// (R16) `.navh`'s room: 13 above its words, 4 below.
    private static let navhAbove: CGFloat = 13
    private static let navhBelow: CGFloat = 4

    /// (R3b) The phone's song playing (iQueue's `.row.tall.on`): the selected row - the selection's ground, edge and
    /// words - its cover 44, its title, "Artist · Album" under it and its length at the right, square. (The queue's
    /// covers) 64 tall at least, every row's height (it was 60), its cover every row's (`cover`), 12 from its words.
    /// One element and a heading, as the card was; marked, never dimmed.
    private func playingRow(_ playing: QueueTrack) -> some View {
        let line = UpNextWords.songLine(artist: playing.artist, album: playing.album)
        return HStack(spacing: Self.coverGap) {
            cover(playing.coverArt)
            VStack(alignment: .leading, spacing: 2) {
                Text(playing.title)
                    .font(Typeface.Phone.text(.row).weight(.semibold))
                    .lineLimit(1)
                if !line.isEmpty {
                    Text(line)
                        .font(Typeface.Phone.text(.small))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            UpNextSongMark(songID: playing.id)
            Text(AboutCard.trackTime(playing.duration))
                .font(Typeface.Phone.mono(.small))
        }
        .foregroundStyle(DWPalette.selt)
        .padding(.horizontal, Self.side)
        .lookHeight(Self.row)
        .background(DWPalette.selbg)
        .overlay(Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1))
        .accessibilityElement(children: .combine)
        //? (2.1.3) the song playing's title a heading, as the web's: between History and what's to come
        .accessibilityAddTraits(.isHeader)
        .modifier(UpNextDownload(songID: playing.id, part: .card))
        .modifier(QueuePhoneRow(phone: true, rule: false))
    }

    /// (Title Case, 2 Dec - notes/ios.md) The list's heading titled, on both: "Next from …" with the album's name byte
    /// for byte (QueuePageWords.heading makes "From …" its "Next from …"; ", again" after it the next time round).
    static func titledHeading(_ title: String) -> String {
        guard title.hasPrefix("From ") else { return QueuePageWords.heading(title).titled }
        var name = String(title.dropFirst("From ".count))
        let again = name.hasSuffix(", again")
        if again { name = String(name.dropLast(", again".count)) }
        return TitleCase.named(name) { QueuePageWords.heading("From \($0)" + (again ? ", again" : "")) }
    }

    /// (R3b) A group's heading on the phone (iQueue's `.row.grp`): "Next from …", the list's title - 38 tall at least,
    /// its words at its foot in the heading's colour; a heading for VoiceOver.
    private func heading(_ words: String) -> some View {
        Text(words)
            .font(Typeface.Phone.text(.row).weight(.semibold))
            .foregroundStyle(DWPalette.head)
            .frame(maxWidth: .infinity, minHeight: CGFloat(DWLook.here.groupRowHeight) - Self.headingFoot,
                   alignment: .bottomLeading)
            .padding(.leading, Self.side)
            .padding(.bottom, Self.headingFoot)
            .accessibilityAddTraits(.isHeader)
            .modifier(QueuePhoneRow(phone: true, rule: false))
    }

    /// A line under a group - "And 12 more songs.", Repeat one's, what comes after: the footnote's on the Mac; (R3b) on
    /// the phone the small words in the second colour, at the rows' side.
    @ViewBuilder
    private func note(_ words: String) -> some View {
        if phone {
            Text(words)
                .font(Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.t2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(QueuePhoneNote(phone: true, side: Self.side))
        } else {
            Text(words)
                .font(DockType.label)
                .foregroundStyle(DWPalette.t3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(QueuePhoneNote(phone: false, side: DockLook.rowSide))
        }
    }

    // MARK: a group's rows

    /// One group's rows - `next(index)` is the row a tap on the row at `index` moves focus to, what plays next (Playing
    /// Next's last: the list's first; a list row's: Playing Next's head, carried after it). In Edit the List's own drag
    /// handle moves them, a drag staying in its group, and each row's (-) takes it out. No onDelete, in Edit or out:
    /// out of it, it would be a swipe that loses a song; in it, the system's two-step (-). (Last.fm, A3) `part`: the rows
    /// of the group drawn here - the list's own, or Autoplay's under their heading - every index the group's, so a move
    /// or a removal is made in the whole group. (The queue's covers) Every group's rows are one row: an album's under its
    /// heading draw their line too, as Playing Next's, History's and the older songs' do - `artistAlone` where that
    /// line is the artist alone (QueuePageWords.artistAlone: under the album's own heading). (U3b) On the Mac no Edit:
    /// every row is `macRow` - selected by a click, played by a double-click or Return, taken out by Delete or its
    /// right-click's Remove, dragged to move with no handle drawn.
    private func rows(_ rows: [UpNextRow], part: Range<Int>? = nil, artistAlone: Bool = false,
                      next: @escaping (Int) -> UpNextRow?) -> some View {
        let drawn = part.map { $0.clamped(to: rows.indices) } ?? rows.indices
        return ForEach(Array(Array(rows.enumerated())[drawn]), id: \.element.key) { index, row in
            Group {
                if !phone {
                    macRow(row, index: index, rows: rows, artistAlone: artistAlone)
                } else if editing {
                    editRow(row, index: index, rows: rows, artistAlone: artistAlone)
                } else {
                    playRow(row, next: next(index), artistAlone: artistAlone)
                }
            }
            .modifier(QueuePhoneRow(phone: phone))
            .accessibilityFocused($focus, equals: .row(row.key))
            .onAppear { seen.ids.insert(row.key) }
            .onDisappear { seen.ids.remove(row.key) }
        }
        .onMove(perform: mover(rows, from: drawn.lowerBound))
    }

    /// The List's drag, as a move to the row's new place - on the phone in Edit alone (none out of Edit: no handles);
    /// (U3b) on the Mac, which has no Edit, always: a song to come dragged with the pointer, no handle drawn (App Design's
    /// answer 8 - whether Catalyst's List answers a mouse drag outside Edit is James's check, notes/ios.md "The Mac's
    /// queue without Edit (U3b)"). (A3) The drag's places counted from `offset`, where the part drawn begins in its
    /// group.
    private func mover(_ rows: [UpNextRow], from offset: Int = 0) -> ((IndexSet, Int) -> Void)? {
        guard editing || !phone else { return nil }
        return { source, destination in
            guard let first = source.first, rows.indices.contains(first + offset) else { return }
            let from = first + offset
            move(rows[from], in: rows, to: UpNextWords.movedTo(from: from, destination: destination + offset))
        }
    }

    private func playRow(_ row: UpNextRow, next: UpNextRow?, artistAlone: Bool) -> some View {
        Button {
            //? it plays now, so it leaves the list: focus to what plays next - once the jump took, and only after the
            //? card is back at the top (the song playing's change scrolls there, onChange of playingKey), what plays
            //? next under it in view. A jump that took always changes the entry playing, so the change comes
            if player.jump(to: row.key) { focusAtCard = next.map { .row($0.key) } ?? .done }
        } label: {
            rowLabel(row.track, artistAlone: artistAlone)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(UpNextWords.playNow(row.track.title))
        .modifier(UpNextDownload(songID: row.track.id, part: .row))
    }

    /// (2.1.3; the web's 2.1.18) A row of History's: ROLLED BACK to - the playing point moves up to it, nothing added or
    /// copied, and every row below it (the song that was playing among them) is to come, in the order drawn. Nothing
    /// above it changes, so the scroll is held and the card - the row, now playing - is where it was under the finger
    /// (rolledTo); then focus to what plays next and what started said - all only once the jump took (a key gone does
    /// nothing, and says nothing).
    private func historyRow(_ row: UpNextRow) -> some View {
        Button {
            guard player.jump(to: row.key) else { return }
            rolledTo(row.track)
        } label: {
            rowLabel(row.track)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(UpNextWords.playAgain(row.track.title))
        .modifier(UpNextDownload(songID: row.track.id, part: .row))
        .modifier(QueuePhoneRow(phone: phone))
    }

    /// (app 0.8; the web's 2.1.18) An older row - a song played before, above History: rolled back to, everywhere
    /// (PlayerModel.rollBack) - it and every older row below it come back into the queue ahead of History's songs, in
    /// the order drawn, and it plays: what PlayHistory.brought hands it (the web's replayPast, held to it by
    /// export-history.cjs's vectors) - the rows from the one tapped at the setting's level for a song, and the floor,
    /// the first entry Up Next draws for this queue now, which the rows were read against. The rows above it aren't rewritten,
    /// so the card is where the row was (the scroll held), then focus to what plays next and what started said - only
    /// once it took. A song not on this phone is dimmed and can't be tapped offline, as every row is.
    private func pastRow(_ row: PastRow) -> some View {
        Button {
            let handed = PlayHistory.brought(history.plays, queue: player.queue, key: row.key, setting: player.normalization)
            guard player.rollBack(handed.rows, floor: handed.floor) else { return }
            rolledTo(row.track)
        } label: {
            rowLabel(row.track)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(UpNextWords.playAgain(row.track.title))
        .modifier(UpNextDownload(songID: row.track.id, part: .row))
        .modifier(QueuePhoneRow(phone: phone))
    }

    // MARK: the Mac's rows (U3b)

    /// (U3b - App Design's answer 8 and its pins of 3 Dec) A song to come in the Mac's queue, with no Edit: a Mac list's
    /// row (`macActs`) - selected by a click, played by a double-click, Return or VoiceOver's action (`playToCome`, the
    /// phone's tap's jump), taken out by Delete or its right-click's one item, Remove (`macRemove`: no question, as Edit's
    /// (-) asked none), dragged to move in its group (`mover`, no handle drawn). VoiceOver reads it as it did out of Edit
    /// ("{title}, play now") with Edit's Move up, Move down and Remove among its actions.
    private func macRow(_ row: UpNextRow, index: Int, rows: [UpNextRow], artistAlone: Bool) -> some View {
        let title = row.track.title
        return macCover(macActs(rowLabel(row.track, artistAlone: artistAlone, selected: picked == .entry(row.key)),
                                .entry(row.key), said: UpNextWords.playNow(title), songID: row.track.id) {
            playToCome(row)
        }, row.track)
        .macContextMenu { removeItem(row, at: index, in: rows) }
        .accessibilityActions {
            //? disabled at the group's ends, as Edit's are: an end has only the other way
            if index > 0 {
                Button(UpNextWords.moveUp(title)) { move(row, in: rows, to: index - 1) }
            }
            if index < rows.count - 1 {
                Button(UpNextWords.moveDown(title)) { move(row, in: rows, to: index + 1) }
            }
            Button(UpNextWords.remove(title)) { macRemove(row, at: index, in: rows) }
        }
    }

    /// (U3b) A row of History's in the Mac's queue: selected by a click, rolled back to by a double-click, Return or
    /// VoiceOver's action (`playAgain`, historyRow's jump) - never moved or taken out, as Edit left it: no right-click,
    /// and Delete leaves it.
    private func macHistoryRow(_ row: UpNextRow) -> some View {
        macCover(macActs(rowLabel(row.track, selected: picked == .entry(row.key)), .entry(row.key),
                         said: UpNextWords.playAgain(row.track.title), songID: row.track.id) {
            playAgain(row)
        }, row.track)
        .modifier(QueuePhoneRow(phone: phone))
    }

    /// (U3b) An older song above History in the Mac's queue: as History's row (`playPast`, pastRow's roll-back).
    private func macPastRow(_ row: PastRow) -> some View {
        macCover(macActs(rowLabel(row.track, selected: picked == .past(row.key)), .past(row.key),
                         said: UpNextWords.playAgain(row.track.title), songID: row.track.id) {
            playPast(row)
        }, row.track)
        .modifier(QueuePhoneRow(phone: phone))
    }

    /// (U3b) What every row of the Mac's queue does, as a Mac list's row (MacColumnList's two gestures, MacTable.clicked):
    /// a click selects it and gives the queue the keyboard; a double-click plays it once - its first click is that select,
    /// on the same row, so a double-click is a select and one play, never two. VoiceOver reads it as one element - its
    /// words, its download state, selected when it is - its action playing it. While deadwax can't be reached a song not
    /// on this Mac is dimmed (`.look`) and won't play (`playable`), but is still selected - and a song to come moved and
    /// taken out, as Edit's rows were. (After review) VoiceOver reads it as dimmed then, as the row's button was before
    /// U3b: the element alone is disabled - the clicks are outside it, and so are a song to come's Move and Remove
    /// (macRow's actions), so those stay whole.
    private func macActs<Label: View>(_ label: Label, _ me: MacQueue.Row, said: String, songID: String,
                                      play: @escaping () -> Void) -> some View {
        label
            .modifier(UpNextDownload(songID: songID, part: .look))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(said)
            .accessibilityAddTraits(picked == me ? [.isButton, .isSelected] : .isButton)
            .modifier(UpNextDownload(songID: songID, part: .words))
            .accessibilityAction { play() }
            .disabled(!playable(songID))
            .onTapGesture { click(MacQueue.clicked(me, count: 1), play: play) }
            .simultaneousGesture(TapGesture(count: 2).onEnded { click(MacQueue.clicked(me, count: 2), play: play) })
    }

    /// (U7a - App Design on U7a-1, 3 Dec: "looking isn't playing") A row of the Mac's queue's cover: its click laid over
    /// the row from outside everything macActs adds - its `.disabled` above all, so a song not on this Mac while deadwax
    /// can't be reached still opens its cover shown, as a dimmed tile's does - and outside its click and double-click, so
    /// a click on the cover neither selects nor plays the row. Nothing else of the row changes: it doesn't play, it keeps
    /// its dimmed look, its words' clicks and its right-click. The cover's own VoiceOver action is the row's element's.
    private func macCover<Row: View>(_ row: Row, _ track: QueueTrack) -> some View {
        row
            .modifier(DockQueueCover(source: .navidrome(track.coverArt ?? ""), album: track.album, artist: track.artist))
            .coverAction(.navidrome(track.coverArt ?? ""), album: track.album, artist: track.artist)
    }

    /// (U3b) A click on a row of the Mac's queue: the keyboard the queue's, the row selected - and, a double-click, played.
    private func click(_ click: MacQueue.Click, play: () -> Void) {
        keys = true
        switch click {
        case .select(let row):
            picked = row
        case .open(let row):
            picked = row
            play()
        }
    }

    /// (U3b) A song to come's right-click: Remove, its one item (App Design's answer 8). The rows Edit left fixed have no
    /// right-click at all - never a dimmed Remove.
    private func removeItem(_ row: UpNextRow, at index: Int, in rows: [UpNextRow]) -> some View {
        Button(UpNextWords.removeItem.titled, systemImage: UpNextWords.removeSymbol) { macRemove(row, at: index, in: rows) }
    }

    /// (U3b) Whether a row of the Mac's queue plays: not while deadwax can't be reached and its song isn't on this Mac -
    /// the dim's own rule (UpNextDownload), as its click did nothing then before.
    private func playable(_ songID: String) -> Bool {
        reachability.online || downloads.state(songID).isHere
    }

    /// (U3b) A song to come played - its double-click, Return or VoiceOver's action: the phone's tap's own call (playRow's
    /// jump), made then and there with nothing awaited; focus to what plays next once the card is back at the top.
    private func playToCome(_ row: UpNextRow) {
        guard playable(row.track.id) else { return }
        let next = Self.next(after: row.key, in: player.upNext)
        if player.jump(to: row.key) { focusAtCard = next.map { .row($0.key) } ?? noRow }
    }

    /// (U3b) History's row played again: historyRow's jump - the playing point rolled back to it.
    private func playAgain(_ row: UpNextRow) {
        guard playable(row.track.id) else { return }
        guard player.jump(to: row.key) else { return }
        rolledTo(row.track)
    }

    /// (U3b) An older song played again: pastRow's roll-back.
    private func playPast(_ row: PastRow) {
        guard playable(row.track.id) else { return }
        let handed = PlayHistory.brought(history.plays, queue: player.queue, key: row.key, setting: player.normalization)
        guard player.rollBack(handed.rows, floor: handed.floor) else { return }
        rolledTo(row.track)
    }

    /// (U3b) What plays after a song to come once it is played - the rows' own `next`: for one of Playing Next's, the
    /// next of them, else the list's first; for one of the list's, Playing Next's head (carried after it), else the
    /// list's next.
    private static func next(after key: Int, in view: UpNextView) -> UpNextRow? {
        let list = view.list?.rows ?? []
        if let at = view.added.firstIndex(where: { $0.key == key }) {
            return view.added.indices.contains(at + 1) ? view.added[at + 1] : list.first
        }
        guard let at = list.firstIndex(where: { $0.key == key }) else { return nil }
        return view.added.first ?? (list.indices.contains(at + 1) ? list[at + 1] : nil)
    }

    /// (U3b) A key on the Mac's queue while it has the keyboard (Platform's listKeys): ↑ ↓ Home End move the selection
    /// (MacQueue.moved: MacTable's rule - with none selected, the rows either side of the song playing) and bring it
    /// into view; Return plays the row selected, as its double-click does.
    private func pressed(_ key: ListKey, order: [MacQueue.Row], card: Int, past: [PastRow],
                         proxy: ScrollViewProxy) -> KeyPress.Result {
        let move: MacQueue.Key
        switch key {
        case .up: move = .up
        case .down: move = .down
        case .home: move = .home
        case .end: move = .end
        case .open:
            guard let row = MacQueue.returned(picked, in: order) else { return .ignored }
            play(row, past: past)
            return .handled
        }
        guard let now = MacQueue.moved(picked, move, in: order, card: card) else { return .ignored }
        picked = now
        switch now {
        case .entry(let key): proxy.scrollTo(key)
        case .past(let key): proxy.scrollTo(key)
        }
        return .handled
    }

    /// (U3b) The row selected played, by where it is drawn: an older song rolled back to, History's played again, a song
    /// to come jumped to.
    private func play(_ row: MacQueue.Row, past: [PastRow]) {
        let view = player.upNext
        switch row {
        case .past(let key):
            if let older = past.first(where: { $0.key == key }) { playPast(older) }
        case .entry(let key):
            if let played = view.history.first(where: { $0.key == key }) {
                playAgain(played)
            } else if let toCome = (view.added + (view.list?.rows ?? [])).first(where: { $0.key == key }) {
                playToCome(toCome)
            }
        }
    }

    /// (U3b) Delete on the Mac's queue while it has the keyboard (Platform's deleteKey): the song to come selected taken
    /// out (`macRemove`) - with nothing selected, or a row Edit left fixed (History's, an older song's), nothing. (After
    /// review, App Design's ruling of 3 Dec) And nothing with the pointer anywhere but over the queue (`pointerOver`).
    private func deleted() -> KeyPress.Result {
        let view = player.upNext
        guard let key = MacQueue.removing(picked, in: view, pointerOver: pointerOver) else { return .ignored }
        let list = view.list?.rows ?? []
        if let at = view.added.firstIndex(where: { $0.key == key }) {
            macRemove(view.added[at], at: at, in: view.added)
        } else if let at = list.firstIndex(where: { $0.key == key }) {
            macRemove(list[at], at: at, in: list)
        }
        return .handled
    }

    /// (U3b) A song to come taken out on the Mac - Delete, its right-click's Remove, VoiceOver's Remove: at once, with no
    /// question (as Edit's (-)), said and focused as Edit's removal is (`remove`); and, the row selected, the selection
    /// to the next song to come after it, else the new last (MacQueue.afterRemoving) - so Delete again takes the next
    /// out, and the selection never lands on the song playing that way. (After review) Every song taken out is kept in
    /// `takenOut` until the rows change, so a removal the queue holds for the next song - its row still drawn - is passed
    /// by.
    private func macRemove(_ row: UpNextRow, at index: Int, in rows: [UpNextRow]) {
        let before = MacQueue.toCome(player.upNext)
        let selected = picked == .entry(row.key)
        remove(row, at: index, in: rows)
        takenOut.insert(row.key)
        guard selected else { return }
        picked = MacQueue.afterRemoving(row.key, before: before, now: MacQueue.toCome(player.upNext), takenOut: takenOut)
            .map(MacQueue.Row.entry)
    }

    /// Where VoiceOver's focus goes with no row left to go to: Done on the phone; (U3b) the Mac's queue has no Done - its
    /// header's Shuffle, where Clear sends it.
    private var noRow: Focus { phone ? .done : .shuffle }

    /// (the web's 2.1.18 rolledTo) A tap above the card taken: the scroll held (the card where the row was), then - once
    /// the change has been drawn, as the web says them from the draw that shows the tap taken (said during the redraw,
    /// VoiceOver can cut them off) - focus to what plays next in the queue now (Playing Next's head, else the list's
    /// first; Done with none - (U3b) on the Mac, which has no Done, Shuffle) and what started said.
    private func rolledTo(_ track: QueueTrack) {
        holdAt = playingKey
        let now = player.upNext
        let next: Focus = (now.added.first ?? now.list?.rows.first).map { .row($0.key) } ?? noRow
        let words = UpNextWords.playing(track.title)
        Task { @MainActor in
            focus = next
            Notice.announce(words)
        }
    }

    /// A row's look: on the Mac DockQueueRow's - (U3b) in the lists' selection colours while `selected`; (R3b) on the
    /// phone iQueue's - (the queue's covers, iQueueCovers) its cover, 12 from its words, its title over its line
    /// (`rowLine`), its length at the right in mono, 64 tall at least.
    @ViewBuilder
    private func rowLabel(_ track: QueueTrack, artistAlone: Bool = false, selected: Bool = false) -> some View {
        if phone {
            // (25 Nov) beside one line, the length sits on the title's baseline: M PLUS 1 Code's line is shorter than
            // M PLUS 1's, so centred it would sit higher. Beside two it is centred on them, as iQueue draws it.
            let oneLine = rowLine(track, artistAlone: artistAlone).isEmpty
            HStack(spacing: Self.coverGap) {
                cover(track.coverArt)
                HStack(alignment: oneLine ? .firstTextBaseline : .center, spacing: Self.footGap) {
                    text(track, artistAlone: artistAlone)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(AboutCard.trackTime(track.duration))
                        .font(Typeface.Phone.mono(.small))
                        .foregroundStyle(DWPalette.t2)
                }
            }
            .padding(.horizontal, Self.side)
            .lookHeight(Self.row)
            .contentShape(Rectangle())
        } else {
            macWords(track, artistAlone: artistAlone, selected: selected)
        }
    }

    /// (The queue's covers, App Design's rule of 2 Dec - both apps, every row to come, in Edit and out) A row's line
    /// under its title: "Artist · Album", but the artist alone under the album's own "Next from …" (`artistAlone`,
    /// QueuePageWords.artistAlone) - the heading has said the album. Data alone, no words of its own; "" for none. What
    /// VoiceOver reads in Edit stays "Artist · Album", as it was.
    private func rowLine(_ track: QueueTrack, artistAlone: Bool) -> String {
        artistAlone ? track.artist : UpNextWords.songLine(artist: track.artist, album: track.album)
    }

    /// (The queue's covers, 2 Dec) A row's cover on the phone - every row's, the song playing's too: the song's own (its
    /// cover id, as Now Playing, the mini player and the lock screen ask it), asked at a list row's size (CoverSize.row,
    /// 128 px, through LibraryCover as the Library's and Songs' rows ask theirs - so a cover they have shown is here at
    /// once, and the queue's covers take a row's memory, not a tile's) from the app's one cover cache (CoverCache,
    /// through CoverImage): drawn at once when the cache holds it, else asked as the row comes into view - one fetch
    /// however many rows show it, called off as the last of them leaves - and a downloaded album's from the phone
    /// (KeptCovers), the covers kept on disk while deadwax can't be reached, else the empty square, as everywhere. 44
    /// square in a frame of its own, so a cover landing moves nothing; square-cornered; hidden from VoiceOver - the row
    /// says what it is, as it did before. (The queue's covers come sooner, 2 Dec - notes/ios.md) While its 128 comes, a
    /// larger size the cache holds stands in, drawn down (`standIn` - the song playing's at Now Playing's 1024, History's
    /// as they played), never a smaller one; and the queue's next covers are in the cache already, asked ahead
    /// (CoverCache.askAhead, from PlayerModel).
    private func cover(_ id: String?) -> some View {
        LibraryCover(id: id, pixels: CoverSize.row, standIn: true)
            .frame(width: Self.rowCover, height: Self.rowCover)
            .clipShape(Corners.artShape)
            .accessibilityHidden(true)
    }

    /// (R16) A row in the dock (DockQueueRow): (the queue's covers) its cover, its title over its line (`rowLine`), its
    /// mark and its length - 40 tall, Row Size's Large's 52 where it's that; (U3b) selected, in the lists' colours.
    private func macWords(_ track: QueueTrack, artistAlone: Bool, selected: Bool) -> some View {
        DockQueueRow(cover: track.coverArt, title: track.title,
                     line: rowLine(track, artistAlone: artistAlone),
                     length: AboutCard.trackTime(track.duration), selected: selected) {
            UpNextSongMark(songID: track.id)
        }
    }

    /// A row in Edit - the phone's alone since U3b (the Mac's queue has no Edit: `macRow`): its red (-), which takes it
    /// out at once, and (the queue's covers) its cover and its words; the List draws the drag handle. One VoiceOver
    /// element, its words read as they were and its (-) and cover left out of it - Remove is among its actions, and a
    /// double tap on the row does nothing, so VoiceOver can't take a song out by landing on it. (App Design's rule) Its
    /// line drawn as out of Edit (`rowLine`); what VoiceOver reads is "Artist · Album" wherever it is, as it was.
    private func editRow(_ row: UpNextRow, index: Int, rows: [UpNextRow], artistAlone: Bool) -> some View {
        let title = row.track.title
        let line = UpNextWords.songLine(artist: row.track.artist, album: row.track.album)
        return HStack(spacing: 8) {
            if phone {
                Button {
                    remove(row, at: index, in: rows)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .red)
                        .font(Typeface.symbol(.title3))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityHidden(true)
                //? offline, only the cover, the words and the mark dim: the minus and the handle stay whole, and work
                HStack(spacing: Self.coverGap) {
                    cover(row.track.coverArt)
                    text(row.track, artistAlone: artistAlone)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .modifier(UpNextDownload(songID: row.track.id, part: .look))
            }
            //? (U3b) no Edit row on the Mac: its red (-) went with Edit - Delete and the right-click's Remove are macRow's
        }
        //? (the queue's covers) the phone's row: 64 tall at least, as out of Edit
        .modifier(QueueRowHeight(phone: phone))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, line].filter { !$0.isEmpty }.joined(separator: ", "))
        .modifier(UpNextDownload(songID: row.track.id, part: .words))
        .accessibilityActions {
            //? disabled at the group's ends, as the web's are: an end has only the other way
            if index > 0 {
                Button(UpNextWords.moveUp(title)) { move(row, in: rows, to: index - 1) }
            }
            if index < rows.count - 1 {
                Button(UpNextWords.moveDown(title)) { move(row, in: rows, to: index + 1) }
            }
            Button(UpNextWords.remove(title)) { remove(row, at: index, in: rows) }
        }
    }

    /// The row's title and line, the song's download mark at the line's end - outside its words, so a long line wraps
    /// before it - or, with no line, after the title (4.3.1). (R3b) On the phone iQueue's: the title at the row's 16,
    /// the line small in the second colour, each on one line - (the queue's covers) on every row, an album's under its
    /// heading too (it had its title alone), there its artist alone (`rowLine`); no line only for a song with no artist
    /// there, or neither an artist nor an album elsewhere.
    private func text(_ track: QueueTrack, artistAlone: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            let line = rowLine(track, artistAlone: artistAlone)
            if line.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    title(track.title)
                    UpNextSongMark(songID: track.id)
                }
            } else {
                title(track.title)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(line)
                        .font(Typeface.Phone.text(.small))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                    UpNextSongMark(songID: track.id)
                }
            }
        }
    }

    /// A row's title: (R3b) the phone's at the row's 16 in white, on one line - (R16) the Mac's words are DockQueueRow's.
    private func title(_ words: String) -> some View {
        Text(words)
            .font(Typeface.Phone.text(.row))
            .foregroundStyle(DWPalette.text)
            .lineLimit(1)
    }

    // MARK: what each change does

    private func toggleShuffle() {
        guard player.paged == nil, !player.stationHoldsShuffle else { return }
        let on = !player.shuffle
        player.toggleShuffle()
        Notice.announce(UpNextWords.shuffleSaid(on))
    }

    private func cycleRepeat() {
        let mode = nextRepeat(player.repeatMode)
        player.setRepeat(mode)
        Notice.announce(UpNextWords.repeatSaid(mode))
    }

    /// (Last.fm, A3) Autoplay on or off - off takes its rows still to come out (PlayerModel.setAutoplay).
    private func toggleAutoplay() {
        let on = !player.autoplay
        player.setAutoplay(on)
        Notice.announce(LastfmWords.autoplaySaid(on))
    }

    private func clear() {
        player.clearPlayingNext()
        Notice.announce(UpNextWords.clearedSaid)
        refocus(.shuffle)
    }

    private func move(_ row: UpNextRow, in rows: [UpNextRow], to: Int) {
        guard let from = rows.firstIndex(of: row), to != from, rows.indices.contains(to) else { return }
        player.move(key: row.key, to: to)
        Notice.announce(UpNextWords.movedSaid(row.track.title, to: to, of: rows.count))
        refocus(.row(row.key))
    }

    private func remove(_ row: UpNextRow, at index: Int, in rows: [UpNextRow]) {
        let next = rows.indices.contains(index + 1) ? rows[index + 1] : (index > 0 ? rows[index - 1] : nil)
        player.remove(key: row.key)
        Notice.announce(UpNextWords.removedSaid(row.track.title))
        refocus(next.map { .row($0.key) } ?? noRow)
    }

    /// VoiceOver's focus to `target` once the change has been drawn.
    private func refocus(_ target: Focus) {
        Task { @MainActor in focus = target }
    }
}

/// A song's download mark in Up Next (phase2-downloads.md 4.3.1): 3.3's song mark - the album row's DownloadMark, at
/// caption size, the ring alone while downloading - or nothing for a song not asked for. A view of its own, reading
/// the download model for its one song, so a download's change or progress redraws only it, never Up Next's list.
private struct UpNextSongMark: View {
    let songID: String

    @Environment(DownloadModel.self) private var downloads

    var body: some View {
        let state = downloads.state(songID)
        if let mark = DownloadWords.mark(state) {
            DownloadMark(mark: mark, fraction: DownloadWords.Mark.fraction(state), font: Typeface.symbol(.caption))
                .fixedSize()
        }
    }
}

/// A song's dim and VoiceOver value in Up Next (4.3.1): while deadwax can't be reached, a song not on this phone - by
/// downloads alone, as the album page's rows - drawn at Palette.off, and a row whose tap plays it not a button; its
/// state ("Downloaded", "Downloading, 40 percent", "Not on this phone") the value VoiceOver reads after the row's name.
/// A modifier of its own, reading the models for its one song, so their changes redraw only it.
private struct UpNextDownload: ViewModifier {
    enum Part {
        /// A row whose tap plays (the list's, Playing Next's, History's): dimmed, disabled, said.
        case row
        /// An Edit row's words and mark - and (U3b) a row of the Mac's queue: dimmed only - its minus and the List's
        /// handle stay whole; the Mac's row is still selected, moved and taken out, and won't play (`playable`) - read as
        /// dimmed by macActs' own `.disabled`, on its element alone.
        case look
        /// An Edit row's one element - and (U3b) a row of the Mac's queue: said only.
        case words
        /// The song playing's card: its state said, never dimmed (the player speaks for the song playing).
        case card
    }

    let songID: String
    let part: Part

    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability

    @ViewBuilder func body(content: Content) -> some View {
        let state = downloads.state(songID)
        let notHere = !reachability.online && !state.isHere
        switch part {
        case .row:
            content
                .opacity(notHere ? Palette.off : 1)
                .disabled(notHere)
                .accessibilityValue(words(state, notHere: notHere))
        case .look:
            content
                .opacity(notHere ? Palette.off : 1)
        case .words:
            content
                .accessibilityValue(words(state, notHere: notHere))
        case .card:
            content
                .accessibilityValue(DownloadWords.songLine(state, device: Platform.device) ?? "")
        }
    }

    private func words(_ state: SongDownload, notHere: Bool) -> String {
        (notHere ? DownloadWords.notOnDevice(Platform.device) : DownloadWords.songLine(state, device: Platform.device)) ?? ""
    }
}

/// (R16) The ground under the loading spinner over the list's top, in place of the material - (R16's review) the
/// sheet's own ground on the phone, square, with no edge (R1c: no grey box), so it only hides the rows under it; on the
/// Mac a box of the look's, the card's ground with its hairline at a box's corners.
private struct QueueLoadingGround: ViewModifier {
    let phone: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content
                .background(DWPalette.panel)
        } else {
            content
                .background(DWPalette.card, in: DWCorners.boxShape)
                .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line))
        }
    }
}

/// (R16) The history's Try again: the phone's words in the accent (R3b's, as it was), the Mac's a `.btn.sm`.
private struct QueueTryAgain: ViewModifier {
    let phone: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content
                .buttonStyle(.borderless)
        } else {
            content
                .buttonStyle(DWButtonStyle(size: .small))
        }
    }
}

/// (R3b) The Queue's list: on the phone iQueue's plain list on the sheet's ground - its own rows, hairlines and
/// headings, none of the system's - and (R16) on the Mac the same, on the panel's ground: the dock's rows and `.navh`s.
private struct QueueListLook: ViewModifier {
    let phone: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .listSectionSpacing(0)
                .environment(\.defaultMinListRowHeight, 0)
        } else {
            content
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .listSectionSpacing(0)
                .environment(\.defaultMinListRowHeight, 0)
                .background(DWPalette.panel)
        }
    }
}

/// (U3b) The Mac's queue's keys - its list taking the keyboard as the Mac's lists do (MacColumnList's, an artist page's):
/// focusable with no ring, given the keyboard by a click on a row (`focused`), and while it has it ↑ ↓ Home End and
/// Return (Platform's listKeys) and Delete (Platform's deleteKey). Nothing else is its - Space and the player's keys are
/// never heard here. (After review, App Design's ruling of 3 Dec) And whether the pointer is over this list (`over`, its
/// own onHover - nothing window-wide): Delete takes a song out only then. The first list whose keys are hosted on a
/// SwiftUI List - every other Mac list hosts them on a ScrollView's LazyVStack (notes/ios.md, "The keyboard, and
/// Escape"). The phone's list exactly as before: no focus, no keys, no hover.
private struct MacQueueKeys: ViewModifier {
    let phone: Bool
    let focused: FocusState<Bool>.Binding
    let over: Binding<Bool>
    let press: (ListKey) -> KeyPress.Result
    let delete: () -> KeyPress.Result

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content
        } else {
            content
                .focusable()
                .focused(focused)
                .focusEffectDisabled()
                .listKeys(press)
                .deleteKey(delete)
                .onHover { (inside: Bool) -> Void in over.wrappedValue = inside }
        }
    }
}

/// (R3b) One of the phone's rows in the Queue's list (iQueue's `.row`): edge to edge on the sheet's ground, its own
/// hairline under it (`.dw.ph .row`'s #1c1b22) - none under a heading or the selected row - and no system separator.
private struct QueuePhoneRow: ViewModifier {
    let phone: Bool
    var rule = true

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content
                .overlay(alignment: .bottom) {
                    if rule { DWRule(colour: DWPalette.rowRule) }
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(DWPalette.panel)
        } else {
            //? (R16) the dock's row: 8 in from the panel's sides, its rowline under it
            content
                .dockListRow(rule: rule)
        }
    }
}

/// (R3b) A row's height in Edit on the phone: (the queue's covers) 64 at least, as out of Edit (UpNextScreen.row);
/// (R16) the Mac's its words' own (DockQueueRow's).
private struct QueueRowHeight: ViewModifier {
    let phone: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content.lookHeight(UpNextScreen.row)
        } else {
            content
        }
    }
}

/// (R3b) A note in the phone's list - a line under a group, History's failure - at the rows' side, with room above and
/// below; (R16) on the Mac the same, at the dock's rows' side.
private struct QueuePhoneNote: ViewModifier {
    let phone: Bool
    let side: CGFloat

    @ViewBuilder func body(content: Content) -> some View {
        if phone {
            content
                .padding(.horizontal, side)
                .padding(.vertical, side / 2)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(DWPalette.panel)
        } else {
            content
                .padding(.horizontal, side)
                .padding(.vertical, side / 2)
                .dockListRow(rule: false)
        }
    }
}

/// (R3b) The time left (QueueTimeLeft: "8 songs · 33 min left"), in the third colour - the phone's extra-small in mono,
/// at the page's right; (R3b's review) on the Mac the status bar's 11.5 in its own type, not mono, at the dock's left
/// (the look's chip role: Typeface.Mac is named only from the Mac's frame). A view of its own, reading the player's
/// position (twice a second) and speed, so their changes redraw only it, never the list.
private struct QueueTimeLeftLine: View {
    let view: UpNextView

    @Environment(PlayerModel.self) private var player

    var body: some View {
        if let words = QueueTimeLeft.words(view, position: player.shownPosition, speed: player.speed) {
            Text(words)
                .font(Platform.mac ? Typeface.Look.text(.chip) : Typeface.Phone.mono(.extraSmall))
                .foregroundStyle(DWPalette.t3)
                .multilineTextAlignment(Platform.mac ? .leading : .trailing)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension View {
    /// (R3b) The Queue's top: in the sheet over Now Playing the sheet's (`‹ Now Playing`, the strip, and the page's own
    /// at its right); (R16) in the Mac's side panel no bar - the dock's header (DockHeader) at the top of the page.
    @ViewBuilder
    fileprivate func queueTop<Phone: View, Mac: View>(_ sheet: SheetTop?, @ViewBuilder phone: () -> Phone,
                                                      @ViewBuilder mac: () -> Mac) -> some View {
        if let sheet {
            sheetTop(sheet, trailing: phone)
        } else {
            let top = mac()
            self.toolbar(.hidden, for: .navigationBar)
                .safeAreaInset(edge: .top, spacing: 0) { top }
        }
    }
}
