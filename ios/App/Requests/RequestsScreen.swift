import DeadwaxCore
import SwiftUI

/// Requests' root on the phone (Phase 6, slice 1 - notes/ios-specs/phase6-get-requests.md 3.2-3.3; the web's
/// app/Requests.tsx), in the redesign's look since slice R8 (notes/ios.md "The redesign, slice R8: Requests";
/// iRequests.dc.html): every download you asked for, under Downloading, Waiting, Needs attention and Done - each heading
/// only with rows (RequestFilter.all.shown) - and Clear done in the bar over the large title. RequestsModel keeps the
/// board and makes every request; this draws it and hands each tap over. The Mac draws its own page, a table
/// (MacRequestsPage).
///
/// - Until deadwax first answers, a spinner - never "Nothing requested yet", which would be a guess.
/// - A look deadwax answered with an error: the card saying the list can't be updated, the error in a listener's words
///   (its own under them for whoever runs deadwax), the rows below as the last answer had them.
/// - deadwax can't keep track of downloads: the card saying so - DB_PATH named for whoever runs deadwax.
/// - deadwax out of reach (question 4): "Requests show once deadwax is back." and none of the last answer; Clear done
///   waits.
/// - The ✕ cancels at once, or with Confirm before cancelling on (You > Getting albums, this phone's) asks in its card
///   first; one card asks at a time, and a second tap on its ✕ closes the question.
/// - (F4c - notes/ios.md "Find Another Copy in the apps' Requests (F4c, 23 Dec)") A download that replaces a copy: the
///   answers deadwax lists are its card's buttons, for someone with Look After the Library. Replace Anyway asks in the
///   card first, and that question closes as soon as the row stops offering it.
/// - A Done row's ▶ plays its album in the tap when its songs are in hand (question 6), else does what the row's tap
///   does: open the album, here, once the id bridge finds it.
/// - (Manual search, slice A1 - notes/ios.md "Manual search, slice A1"; James, 24 Nov: "A row at the top") Search
///   Soulseek, the list's first row, above the headings and whatever stands in their place - only with Get albums. A
///   manual search's download reads "… · manual search" where the edition goes, and its Done row, once filed, says it
///   was filed by its own tags. (U8c - notes/ios.md "Search Soulseek's boxes, on a phone (U8c)"; James: "The manual
///   search in requests should be boxes though"; iRequests.dc.html) That row is the Artist and Album boxes and Search
///   (SearchSoulseekBoxes) where A1's Search Soulseek… row opened a form: Search opens Choose a Source as a sheet over
///   Requests, as an album page's Get does (SourcesSheet) - a Get or Close closes it, and a Get empties the boxes
///   (ManualSearch.Words). Offline the boxes stay and Search is dimmed, as Clear done is.
///
/// The bar is iOS's own still, its large title the drawing's .big: the app's own top (PhoneTop) needs iOS's bar hidden,
/// which only the Library does (tests/test_ios_palette.py's Library-top test, R2's).
struct RequestsScreen: View {
    @Environment(RequestsModel.self) private var requests
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(PlayerModel.self) private var player

    /// The card asking "cancel it?", by its row's key - one at a time.
    @State private var asking: String?
    /// (F4c) The question before Replace Anyway: its card, and the copy it was opened over - one at a time, and never the
    /// cancel question's.
    @State private var replacing: ReplaceQuestion?
    /// (U8c) The words in Search Soulseek's boxes - kept here, so a Close leaves them and a Get empties them, and handed
    /// to the boxes as a binding: a letter typed redraws the boxes, never the board.
    @State private var words = ManualSearch.Words()
    /// (U8c) The search Choose a Source shows over Requests, a new one for each Search - nil while no sheet is up.
    @State private var results: GetRequest?

    private static let top = "requests-top"
    /// (Manual search) Search Soulseek's row - (U8c) its boxes: the list's top whenever it is drawn.
    private static let searchRow = "requests-search"

    /// The list as iRequests draws it.
    private enum Sizes {
        /// .list: padding 0 16px - and as much under the last row.
        static let side: CGFloat = 16          // drawn: iRequests .list padding-left
        /// .row.grp: its words at its foot.
        static let headingFoot: CGFloat = 6    // dw.ph: .row.grp padding-bottom
    }

    var body: some View {
        let board = requests.board
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    content(board)
                }
                .padding(.horizontal, Sizes.side)
                .padding(.bottom, Sizes.side)
            }
            // (U8c) the boxes' keyboard put away by a drag on the board, as on every page with a field
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: navigation.requestsScrollToTop) { _, _ in
                withAnimation { proxy.scrollTo(topRow(board), anchor: .top) }
            }
        }
        // (F4c) the question over a row that has moved on since - answered, held no more, another's copy, gone - goes with
        // it
        .onChange(of: board) { (_: RequestsView, now: RequestsView) -> Void in
            if questioned(now) == nil { replacing = nil }
        }
        .navigationTitle(RequestWords.tab.titled)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(RequestWords.clearDone.titled) {
                    asking = nil
                    requests.clear()
                }
                .disabled(!board.clearable || !reachability.online)
            }
        }
        // (U8c) Search's Choose a Source: one sheet over Requests, as an album page's Get presents it - let go (Close, a
        // swipe), its search goes as the dismissal begins, and the boxes keep their words
        .appSheet(item: Binding(get: { results }, set: { (next: GetRequest?) in
            if next == nil {
                results?.search.close()
                words.ended(got: false)
            }
            results = next
        })) { (request: GetRequest) in
            SourcesSheet(request: request) {
                // a card's Get: the sheet goes, onto Requests - already showing - and the boxes empty, that search
                // done; only while the sheet still shows the search that asked
                guard results?.id == request.id else { return }
                words.ended(got: true)
                results = nil
            }
            .macSheet()
        }
    }

    /// (U8c) Search, from the button or Return in Album: the words as typed, a new search in Choose a Source over
    /// Requests. Nothing while a box is blank, deadwax is out of reach or a search is already up - and never a Get: only
    /// a card's.
    private func search() {
        guard words.searchable, reachability.online, results == nil else { return }
        asking = nil
        results = GetRequest(id: GetRequest.numbered(),
                             release: GetRelease.manual(artist: words.artist, album: words.album),
                             subtitle: ManualSearch.subtitle, search: SourcesSearch())
    }

    /// What the list's top is: (manual search) Search Soulseek's boxes, else a card above the rows, or the first row.
    private func topRow(_ board: RequestsView) -> String {
        if server.access.can(.request) { return Self.searchRow }
        guard reachability.online, requests.failure == nil, requests.trackingEnabled, !board.empty else { return Self.top }
        for section in RequestFilter.all.shown(board) {
            if let first = board.rows(section).first { return first.key }
        }
        return Self.top
    }

    @ViewBuilder private func content(_ board: RequestsView) -> some View {
        if server.access.can(.request) {
            Section {
                SearchSoulseekBoxes(words: $words, online: reachability.online, search: search)
                    .id(Self.searchRow)
            }
        }
        if !reachability.online {
            notice(nil, line: RequestWords.offline)
                .id(Self.top)
        } else {
            let failed = requests.failure != nil
            if let failure = requests.failure {
                Section {
                    unreached(failure, empty: board.empty)
                        .id(Self.top)
                }
            }
            if !requests.trackingEnabled {
                Section {
                    notice(RequestWords.untracked,
                           line: server.access.seesDetail ? RequestWords.untrackedRuns : RequestWords.untrackedText)
                        .id(failed ? "requests-untracked" : Self.top)
                }
            } else if board.empty {
                if !requests.answered {
                    ProgressView()
                        .tint(DWPalette.t2)
                        .padding(.vertical, Sizes.side)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(AlbumPageLines.loading)
                        .id(Self.top)
                } else if !failed {
                    Section {
                        // "tap Get" only to someone who can Get - anyone else's list holds what they join
                        notice(RequestWords.nothingYet,
                               line: RequestWords.emptyLine(gets: server.access.can(.request), device: Platform.device))
                            .id(Self.top)
                    }
                }
            } else {
                ForEach(RequestFilter.all.shown(board), id: \.self) { (section: RequestSection) in
                    Section {
                        // (R1c) the cards one under the other, as iRequests stacks its: a card's hairline is all
                        // between it and the next, as between two done rows
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(board.rows(section)) { (row: RequestRow) in
                                card(section, row)
                                    .id(row.key)
                            }
                        }
                    } header: {
                        heading(section)
                    }
                }
            }
        }
    }

    /// A heading (.row.grp on the phone): 38 tall at least, its words at its foot in the head's colour, 15 and
    /// semibold - a header for VoiceOver.
    private func heading(_ section: RequestSection) -> some View {
        Text(RequestWords.title(section).titled)
            .font(Typeface.subheadline.weight(.semibold))
            .foregroundStyle(DWPalette.head)
            .padding(.bottom, Sizes.headingFoot)
            .frame(maxWidth: .infinity, minHeight: CGFloat(DWLook.here.groupRowHeight), alignment: .bottomLeading)
            .accessibilityAddTraits(.isHeader)
    }

    /// A card standing where the rows would: what it is, and the line under it.
    private func notice(_ title: String?, line: String) -> some View {
        PhoneCard {
            VStack(alignment: .leading, spacing: 6) {
                if let title {
                    Text(title)
                        .font(Typeface.Phone.text(.row).weight(.semibold))
                        .foregroundStyle(DWPalette.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(line)
                    .font(Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A look that failed: what went wrong in a listener's words - no "try again", it asks again by itself, as the line
    /// under it says.
    private func unreached(_ failure: any Error, empty: Bool) -> some View {
        let line = ErrorWords.of(failure, admin: server.access.seesDetail, service: .downloads)
        return PhoneCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(RequestWords.unreached)
                    .font(Typeface.Phone.text(.row).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
                ErrorNote(text: line.text, detail: line.detail)
                Text(RequestWords.keepsAsking(empty: empty))
                    .font(Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func card(_ section: RequestSection, _ row: RequestRow) -> some View {
        switch section {
        case .downloading, .waiting:
            JobCardView(row: row, downloading: section == .downloading,
                        asking: asking == row.key && row.cancel == .ready,
                        onCancel: { tappedCancel(row) }, onKeep: { asking = nil }, onConfirm: { cancelNow(row) })
        case .attention:
            AttentionCardView(row: row, gets: server.access.can(.request), looksAfter: server.access.can(.library),
                              runs: server.access.seesDetail,
                              asking: questioned(requests.board)?.key == row.key,
                              onRetry: { (same: Bool) -> Void in requests.retry(row, same: same) },
                              onAnswer: { (button: ReplaceCopy.Button) -> Void in answered(row, button) },
                              onNotNow: { replacing = nil }, onReplace: replaceNow)
        case .done:
            DoneRowView(row: row, opening: requests.opening == row.key,
                        note: row.opens.flatMap { requests.notes[$0.key] },
                        filed: ManualSearch.doneLine(row, edits: server.access.can(.edit)), runs: server.access.seesDetail,
                        onOpen: { requests.open(row) }, onPlay: { play(row) })
        }
    }

    /// The ✕: cancel, or ask first; a second tap on the ✕ asking closes the question.
    private func tappedCancel(_ row: RequestRow) {
        guard row.jobId != nil, row.cancel == .ready else { return }
        if asking == row.key {
            asking = nil
        } else if ConfirmCancel.read(UserDefaults.standard.string(forKey: ConfirmCancel.storageKey)) {
            asking = row.key
        } else {
            cancelNow(row)
        }
    }

    /// The cancel itself: of the row as the board has it now, and only while it can still be cancelled (R8's review) -
    /// a question answered after its download moved on (being filed, filed) cancels nothing.
    private func cancelNow(_ row: RequestRow) {
        asking = nil
        guard let live = RequestFilter.cancellable(row.key, in: requests.board) else { return }
        requests.cancel(live)
    }

    /// (F4c) The row Replace Anyway's question is on, as `board` has it, while it can still be asked it.
    private func questioned(_ board: RequestsView) -> RequestRow? {
        board.questioned(replacing, gets: server.access.can(.request), looksAfter: server.access.can(.library))
    }

    /// (F4c) An answer's tap: sent, or - Replace Anyway - asked in its card first, the question said as it takes the
    /// buttons' place.
    private func answered(_ row: RequestRow, _ button: ReplaceCopy.Button) {
        guard !row.busy else { return }
        if button.asks {
            guard let question = requests.asking(over: row) else { return }
            replacing = question
            Notice.announce(ReplaceCopy.replaceAnywayQuestion)
        } else {
            requests.answer(row, button.answer)
        }
    }

    /// (F4c) The question's Replace Anyway: an answer to the copy the question was opened over, on its row as the board has
    /// it now - sent only while that row still shows that copy, and said to have changed where it doesn't (Core's
    /// RequestOverlays.press).
    private func replaceNow() {
        let asked = replacing
        replacing = nil
        guard let asked, server.access.can(.library), let row = requests.board.pressed(asked) else { return }
        requests.answer(row, asked.answer, over: asked)
    }

    /// A Done row's ▶: its album from the first song, in the tap with nothing awaited, when its songs are in hand -
    /// otherwise the row's tap.
    private func play(_ row: RequestRow) {
        if let plays = requests.plays(row) {
            player.play(songs: plays.songs, album: plays.album, at: 0)
        } else {
            requests.open(row)
        }
    }
}

/// (U8c - notes/ios.md "Search Soulseek's boxes, on a phone (U8c)"; App Design's Q12-Q16) Search Soulseek on Requests
/// itself, as iRequests.dc.html draws it under the large title: the Artist and Album boxes (`.in`, the look's wells -
/// DWWellField) and a flat Search in the accent (`.btn`, DWButtonStyle's phone face), 8 apart, 6 over the board.
///
/// - Return in Artist moves to Album; Return in Album searches when both have words - and nothing else. No cursor is put
///   in a box on its own: the person taps one.
/// - Search is off until both boxes have words (ManualSearch.Words.searchable), and while deadwax can't be reached -
///   dimmed, the boxes still there, VoiceOver's hint saying why (ManualSearch.offline). VoiceOver reads the boxes by
///   name and Search as "Search Soulseek", as the Mac's toolbar has it.
/// - At the accessibility sizes the boxes stack, Search under them; one Layout for both (AnyLayout), so a size changed
///   keeps the box with the cursor.
/// - Its words are Requests' (`words`, a binding): a letter typed redraws this, not the board under it.
private struct SearchSoulseekBoxes: View {
    @Binding var words: ManualSearch.Words
    let online: Bool
    /// Requests' Search: Choose a Source over it, for the words as they are.
    let search: () -> Void

    @FocusState private var focused: Field?
    @Environment(\.dynamicTypeSize) private var typeSize

    private enum Field: Hashable { case artist, album }

    /// As iRequests draws them.
    private enum Sizes {
        /// The boxes and Search: .f's gap.
        static let gap: CGFloat = 8             // drawn: iRequests boxes gap
        /// Under them, over the board: .f's padding-bottom.
        static let foot: CGFloat = 6            // drawn: iRequests boxes padding-bottom
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Sizes.gap))
            : AnyLayout(HStackLayout(spacing: Sizes.gap))
        layout {
            TextField(ManualSearch.artistField, text: $words.artist,
                      prompt: Text(ManualSearch.artistField).foregroundStyle(DWPalette.t3))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($focused, equals: .artist)
                .onSubmit { focused = .album }
                .accessibilityLabel(ManualSearch.artistField)
                .modifier(DWWellField(focus: $focused, field: .artist))
            TextField(ManualSearch.albumField, text: $words.album,
                      prompt: Text(ManualSearch.albumField).foregroundStyle(DWPalette.t3))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused, equals: .album)
                .onSubmit { searched() }
                .accessibilityLabel(ManualSearch.albumField)
                .modifier(DWWellField(focus: $focused, field: .album))
            Button(ManualSearch.search.titled, action: searched)
                .buttonStyle(DWButtonStyle())
                .disabled(!online || !words.searchable)
                .accessibilityLabel(ManualSearch.title)
                .accessibilityHint(online ? "" : ManualSearch.offline)
        }
        .padding(.bottom, Sizes.foot)
    }

    /// Search, from the button or Return in Album: the keyboard put away, then Requests' search - which asks nothing
    /// while a box is blank or deadwax is out of reach.
    private func searched() {
        guard online, words.searchable else { return }
        focused = nil
        search()
    }
}
