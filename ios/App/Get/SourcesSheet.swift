import DeadwaxCore
import SwiftUI

/// A Get: what it downloads, and what the sheet's heading says it is for (Sources.tsx `GetRequest`) - a new number for
/// every Get, so the same album got twice searches twice.
struct GetRequest: Identifiable {
    let id: Int
    /// "Third · CD · 2008 · GB · Island".
    let subtitle: String
    /// (Slice 3's review, finding 4) This Get's search - held by the Get rather than the sheet, so the page that opened
    /// it can let it go the moment the sheet is let go (GroupView's binding), not once the slide away has ended. (F4c) What
    /// it is for with it (SourcesFind): the release a download files as (GetRelease.build - releasePayload.ts).
    let search: SourcesSearch
    /// (U8b - notes/ios.md "The Mac's pressing pull-down, and Sources run again in place (U8b)") What asked for this
    /// search: a Get - a tap on Get, its chips the quality floor and a pick as it lands when When I tap Get says so -
    /// or, on the Mac only, the page's Get run again for another pressing chosen there (GroupView's `rerun`),
    /// which never picks and keeps the chips as they were. A Get unless said: every other caller, the phone's all, as
    /// before.
    var kind: Kind = .get

    enum Kind { case get, rerun }

    /// The release searched for.
    var release: GetRelease { search.find.release }

    /// (R7's review) A number no Get has had in this run of the app - the album page's Gets' `id`: a page's own count
    /// started again on every page, so a Get from another album's page could carry the number of the Get before it, and
    /// the Mac's dock (its tab keyed on the Get's number) could keep that Get's page, the new Get's search never begun.
    @MainActor static func numbered() -> Int {
        issued += 1
        return issued
    }

    @MainActor private static var issued = 0
}

/// Choose a source (Phase 6, slices 2 and 3 - phase6-get-requests.md 2.10, 2.11, 3.5; the web's app/Sources.tsx as a
/// phone's sheet):
/// the sheet Get the album opens. Soulseek is searched for the pressing the Get was for (SourcesSearch), and each folder
/// found is a card (SourceCardView); a card's Get asks for the download in the tap - its row up in Requests from that
/// moment - and the sheet goes. (U8e - notes/ios.md "Stay on the page after a Get (U8e) (5 Dec)") The page that opened
/// it stays in front (`onQueued` is its own: GroupView's, AppNavigation.sourcesQueued); until U8e Requests showed at its
/// root.
///
/// - THE CHIPS: Lossless, 24-bit, Starts now, Complete albums only (and 320 kbps, only with that floor or pressed), and
///   the sort - in a row that scrolls sideways. They start as your quality floor (You > Getting albums, on deadwax),
///   re-made from it when its word lands after the sheet opened, unless you have tapped one since; the sort at Best
///   match.
/// - THE BEST MATCH - the highest score through the chips - has the edge and the one primary Get, wherever the sort
///   puts it.
/// - THE STATES: asking ("Looking for “Third” by Portishead…", "This takes a few seconds."); slskd unable to search, in a
///   listener's words, with Try again; the store's answer - held whole or downloading whole stands where the cards would
///   be (the server searched nothing), a part held, a part downloading and other pressings are notes above them;
///   nothing found (or nothing lossless, with Lossless only named), with the query to edit and Search; folders found
///   and none passing the chips, with Clear filters; and the cards, with what was searched under them.
/// - SEARCH AGAIN, under folders found - and in the bar, at the right of "Choose a source" (James, 2026-11-15: "search
///   again should be somewhere near the top as well", then "maybe on the right of 'choose a source'"), so a long list
///   needn't be scrolled to the end to try other words. The bar's opens the query to edit above the chips, where no
///   scroll can take it away; the list's, under it. A second tap closes it, the other's moves it; focused either way;
///   only an EDITED query is searched as typed. A search starting closes it again. The bar's is there only while
///   folders found are shown, in words up to the default text size and as a magnifying glass above it, where the words
///   would cut the title short.
/// - For VoiceOver, each outcome said in a line as it lands (Sources.announcement), so someone waiting hears the search
///   end.
/// - OUT OF REACH (slice 2's review, finding 1): while deadwax can't be reached, "Getting albums works once deadwax is
///   back." over whatever the sheet shows, the cards found before dimmed and every Get, Try again and Search off - a Get
///   couldn't be asked of deadwax. Back, they are live again; a search that failed for want of deadwax searches again
///   by itself, and Search again is still in the bar and under the cards. A Get that couldn't be asked at all keeps the
///   sheet up, with why (`getFailure`).
///
/// - (Slice 3) PICK THE BEST SOURCE FOR ME (You > Getting albums' When I tap Get): on a fresh Get - or Try again - the
///   best match through the chips as they are when the answer lands, at 75 or more, is downloaded as a card's Get is,
///   and the sheet goes as after that Get; never for a pressing held or on its way, nor one that can't be judged. When
///   nothing qualifies, why is said above the sources ("… - choose a source yourself."), and to VoiceOver with the
///   outcome. A search again by hand never picks.
/// - (Slice 3) JOIN AND ADD, in the store's box: a download somebody else asked for, judged against your floor, is
///   yours to join (Join this download - with Get albums, which the sheet needs to open at all), and joining closes the
///   sheet as a Get does, only while the sheet still shows the Get that joined - (U8e's fix round) through `onJoined`
///   where the opener gives one, so no "on its way" follows the box's own words ((U8e's second fix round) the phone's
///   album page says those words again once the sheet has gone); a pressing the store holds that
///   isn't yours is added from the box (Add to my library), which then says it's yours (StoreLine.addedStatus) and
///   tells your library and Search's marks.
///
/// - (Slice 3's review) OUT OF REACH, Join and Add are off with every Get (the box dimmed with the rest), and a pick
///   landing then isn't asked for - said above the sources (Sources.notPickedOffline), and never made later by itself:
///   the choice is yours once deadwax is back. Coming back, a search that failed for want of deadwax runs again as the
///   very search it was (SourcesSearch.rerunOnReturn): a search again by hand stays one, with your words and chips,
///   and never picks.
/// - (Slice 3's review) A JOIN OR AN ADD DEADWAX DIDN'T ANSWER IN TIME may have gone through: the store is asked
///   again, and one that landed is taken as done (the sheet going for a Join, yours for an Add); otherwise the box says
///   it may have (StoreWords.joinUnanswered, addUnanswered), never that it was refused, and Requests is asked again
///   either way.
///
/// Cancel - or the sheet swiped away - lets the search go (its request cancelled, which stops it in slskd too): as the
/// sheet starts going for good (SheetGoing, and GroupView's binding), not once it has slid away, so nothing is picked
/// or asked for once you have let it go.
///
/// - (Manual search, slice A1 - notes/ios.md "Manual search, slice A1") This is the PAGE, SourcesPage: a phone's sheet
///   is it in a NavigationStack of its own (SourcesSheet, below), the Mac's pages draw it on them (MacGetSources) - and
///   nothing pushes it since U8c. For a manual search the chips
///   have no Complete albums only (no tracklist to judge by), nothing is picked (Sources.autoPick), and a server that
///   didn't echo the question (before deadwax 2.1.38, which would file it by the typed words) has every Get off, with
///   why above the cards (ManualSearch.tooOldLine) - said to VoiceOver with the outcome.
///
/// - (The redesign, slice R7 - notes/ios.md "The redesign, slice R7: Search, Get and Sources (2026-11-25)") As
///   iSources.dc.html draws it on the phone, flat: Close (where it said Cancel), the subtitle at the left, the chips a
///   strip of words (FilterStrip - each its own toggle, the pressed ones white over the accent's line), "Sort" with its
///   pop-up and how many were found, and the cards (SourceCardView) on the page's ground. On the Mac it was the dock's
///   Sources tab (MacGetSources since, `kept`): the Get's own chips and sort, so they outlast its tab left and
///   back, its search begun once and let go only as the Get ends (AppNavigation.endSources) - its Close the Get over and
///   the panel put away.
/// - (The panel review's R19 - notes/ios.md "The panel review, R19: Get, and old type left in redrawn pages
///   (2026-11-27)") Until S3, in the Mac's dock: no bar, the page under the folder tabs with the dock's own header
///   (DockHeader) - the subtitle, and Search again as a `.btn.sm`, no row while it held neither - and its Close the
///   dock's (Escape, or a click on the open tab, the panel put away: the Get ended then, as Close did). Still so:
///   The states (asking, nothing found, refused) are in the look's type on both devices, and the query's field the
///   look's well - square on the phone, `.in`'s corners on the Mac.
/// - (F4c - notes/ios.md "Find Another Copy, the ask (F4c)") FIND ANOTHER COPY, a search for another copy of one album
///   folder (`request.search.find.replaces`): the title says so, and under the album that only FLAC copies are shown and
///   the server's own sentence when it doesn't know who yours came from. The album you hold is no bar to it, a download
///   of it on its way still is - with no Join, which would replace nothing. A person left out (your copy came from them,
///   or theirs was refused) keeps their place, last, saying why, their Get off and never the best match; nothing is ever
///   picked for you. An answer that names no folder (a server from before it) shows no sources: none of them could be
///   asked for, and it says so. A Get there asks ONE question first (ReplaceCopySheet, over the page), and only its red
///   button asks for the download - the page going, as after any Get, once the question has.
struct SourcesPage: View {
    let request: GetRequest
    /// (R7) The Mac's Get's own chips and sort (MacSourcesGet): on its page (S1, S3), the page begins its search once
    /// and never lets it go itself. nil: a sheet's page, its chips its own.
    var kept: SourcesChoices? = nil
    /// (Mac Sources on the page, S1 - notes/ios.md "Sources on the album's page (S1, S2)") Drawn on the Mac's album page
    /// under its Tracklist | Sources tabs (MacGetSources, with `kept`): no title and no bar (the page's own), no subtitle
    /// (the hero and its Pressing pop-up say it), Search again the tab row's (`kept`'s `againOpen`) - none of its own,
    /// at the top or under the list - and nothing in from the page's edges, the page's own inset. (S3) Requests' too.
    var onPage = false
    /// (U8e's fix round) A Join from the box: the sheet goes as after a Get, the box having said "Joined - it's in your
    /// Requests." ((U8e's second fix round) and the phone's album page saying it again once the sheet has gone) - nil (a
    /// manual search's): `onQueued`, as it always was.
    var onJoined: (() -> Void)? = nil
    /// (Mac Sources on the page, S2) The Mac's album page's own drawing of the sources (MacSourcesOnPage, handed in by
    /// MacGetSources): the filters row, the table, Show All N - each part and rule still this page's (SourcesOnPage).
    /// nil (the phone's sheet): the list as it always was, cards under the chips.
    var list: ((SourcesOnPage) -> AnyView)? = nil
    /// A download asked for - a card's Get or a pick: the sheet goes - (U8e) the page that opened it staying in front, or
    /// Requests, a manual search's, already showing. A Join too, where the opener gives no `onJoined`.
    let onQueued: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(ServerModel.self) private var server
    @Environment(RequestsModel.self) private var requests
    @Environment(GetSettingsModel.self) private var settings
    @Environment(Reachability.self) private var reachability
    @Environment(LibraryModel.self) private var library
    @Environment(SearchModel.self) private var searchModel
    /// (Speed B's review, finding 3) Sources is the tab showing - false while its Mac page keeps it hidden under the
    /// other tab (DockLayer; the side panel's until S3); true everywhere else, the phone's sheet included.
    @Environment(\.dockTabShown) private var tabShown
    /// This Get's search (GetRequest.search).
    private var model: SourcesSearch { request.search }
    /// The chips, the sort and whether one was tapped: the page's own, or the Mac's Get's (`kept`).
    @State private var own = SourcesChoices()
    private var choices: SourcesChoices { kept ?? own }
    /// (R7) The Mac's Get - in the dock until S1 and S3, on its page since.
    private var docked: Bool { kept != nil }
    private var filters: SourceFilters {
        get { choices.filters }
        nonmutating set { choices.filters = newValue }
    }
    /// A chip was tapped since this Get began: the floor landing late doesn't re-make them then.
    private var touched: Bool {
        get { choices.touched }
        nonmutating set { choices.touched = newValue }
    }
    private var sort: CandidateSort {
        get { choices.sort }
        nonmutating set { choices.sort = newValue }
    }
    /// (R7's review) Sample rate ▾: the least a folder's worst file may be, in Hz - 0 for any.
    private var minSampleRate: Double {
        get { choices.minSampleRate }
        nonmutating set { choices.minSampleRate = newValue }
    }
    /// The chips and the sample-rate floor as the candidates' filters: what the cards, the best match and a pick go by.
    private var chosenFilters: CandidateFilters {
        SourcesLook.filters(filters, minSampleRate: minSampleRate)
    }
    /// Search again, opened from the bar (above the chips) or under folders found - one at a time, nil closed.
    @State private var again: AgainPlace?
    /// The bar's Search again in words up to the default text size, a magnifying glass above it.
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var againFocused: Bool
    /// A card's Get that couldn't be asked at all (no deadwax to ask): the sheet stays, saying so.
    @State private var getFailure: (any Error)?
    /// (F4c) "Get and Replace" that asked for nothing: why - until the next question, or another answer.
    @State private var notAsked: NotAsked?
    /// (F4c) "Get and Replace" asked for its download: the page goes once the question's sheet has.
    @State private var replaced = false
    /// (Slice 3) The answer Add to my library added from (SourcesSearch.landed): its box says it's yours now.
    @State private var addedFrom: Int?

    private var floor: QualityFloor { settings.floorNow }
    private var online: Bool { reachability.online }
    /// (F4c) This search is for another copy of an album you hold.
    private var another: Bool { model.find.replaces }
    /// (F4c) What the head says under the album then: only FLAC copies - and the server's own sentence, with its answer.
    private var headLines: [String] {
        another ? ReplaceCopy.sourcesHead(model.search?.found?.replaces) : []
    }
    /// The page's parts in from its edges - (S1) none on the Mac's album page, whose own inset they are in.
    private var side: CGFloat { onPage ? 0 : SourcesPageLook.side }

    var body: some View {
        VStack(spacing: 0) {
            // (S1, S3) none on the Mac's pages, which say it themselves (the dock's header went with its Sources)
            if !onPage, !request.subtitle.isEmpty {
                // iSources: .s.q, at the left, 2 above and 10 under
                Text(request.subtitle)
                    .font(Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, SourcesPageLook.side)
                    .padding(.top, SourcesPageLook.subtitleAbove)
                    .padding(.bottom, another ? SourcesPageLook.headGap : SourcesPageLook.subtitleBelow)
            }
            if another {
                VStack(alignment: .leading, spacing: SourcesPageLook.headGap) {
                    ForEach(headLines, id: \.self) { (line: String) in
                        Text(line)
                            .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, side)
                .padding(.bottom, SourcesPageLook.subtitleBelow)
            }
            if (onPage ? choices.againOpen : again == .top) && foundFolders {
                // the bar's Search again: the words to change above the chips, where no scroll takes them away - (S1)
                // on the album's page its tab row's
                queryForm(focus: true) {
                    EmptyView()
                }
                .padding(.horizontal, side)
                .padding(.bottom, SourcesPageLook.subtitleBelow)
            }
            if let list {
                // (S2) the Mac's album page: its own filters row, table and foot, drawn from this page's parts
                list(onPageParts)
            } else {
                chips
                sortLine
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: SourcesPageLook.cardGap) {
                        content
                    }
                    .padding(.horizontal, side)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .background(onPage ? Color.clear : DWPalette.page)
        // the sheet going for good - a swipe let go, not one pulled back: the search goes with it, there and then
        .background(SheetGoing { model.close() })
        .modifier(SourcesBar(drawn: !onPage, title: another ? ReplaceCopy.sourcesTitle : SourcesWords.title) {
            ToolbarItem(placement: .cancellationAction) {
                Button(SourcesLook.close.titled) {
                    // the search let go in the tap, then the sheet closes
                    model.close()
                    dismiss()
                }
                // (the Mac app, slice 2) Escape is Close only with the search's words as searched: Close throws
                // edited words away without asking
                .escapeCloses(!model.edited)
            }
            if foundFolders {
                // (James) at the right of the title, so a long list needn't be scrolled to its end to search again
                ToolbarItem(placement: .topBarTrailing) {
                    againInBar
                }
            }
        })
        .onAppear {
            // (R7) the dock's page drawn again as its tab comes back: its Get as it was, never searched afresh
            guard !docked || model.search == nil else { return }
            // a Get: its chips the quality floor, the sort Best match, searched afresh - (U8b) a re-run for another
            // pressing (the Mac's dock only) keeps the chips as they were
            if request.kind == .get { filters = GetSettings.floorFilters(floor) }
            begin()
        }
        // the backstop: however the sheet went (swiped away, a Get handing over), the search goes with it - (R7) never
        // the dock's, whose tab switched away comes back to it: its Get's end lets it go (AppNavigation.endSources)
        .onDisappear { if !docked { model.close() } }
        // (F4c) ...and this page gone before its question had: what was asked for is still handed over, and said
        .onDisappear { questionGone() }
        // the floor's word landing after the sheet opened: the chips become it, unless already tapped
        .onChange(of: settings.settings?.floor) { _, landed in
            guard let landed, !touched else { return }
            filters = GetSettings.floorFilters(landed)
        }
        // each outcome said to VoiceOver as it lands - (Speed B's review, finding 3) never from a page the Mac's side
        // panel keeps hidden under another tab: what changed meanwhile (Add's answer landing after a tab switch, the box
        // become "Already in your library") isn't said then, nor as Sources shows again. On the phone `tabShown` is
        // always true: said as it was
        .onChange(of: announcement) { _, said in
            if !said.isEmpty, tabShown { Notice.announce(said) }
        }
        // (Mac Sources on the page, S2's review) hidden under Tracklist, Search Again's words let the cursor go, as a
        // list there lets the keyboard go (MacColumnList) - DockLayer's `disabled` took it in a scratch probe, and this
        // holds it whatever a release does: the album page has no side panel's let-go of a tab hidden while typing
        .onChange(of: tabShown) { (_: Bool, shown: Bool) -> Void in if !shown { againFocused = false } }
        // deadwax back: a search that failed for want of it searches again; a Get that couldn't be asked may be again
        .onChange(of: online) { _, back in
            // (F4c) nothing said here of a question answered before: out of reach and back, it is another moment
            notAsked = nil
            guard back else {
                // why every Get just went dim, for VoiceOver - (Speed B's review) never from a page kept hidden
                if tabShown { Notice.announce(StoreLine.offline) }
                return
            }
            getFailure = nil
            //? nothing answered it, or not in time (this fires only on deadwax coming back): the very search again - a
            //? search again by hand stays one, its words and the chips as you left them, and never picks
            model.rerunOnReturn(client: server.client, server: server.me?.version, settings: settings)
        }
        .onChange(of: model.landed) { (_: Int, _: Int) -> Void in notAsked = nil }
        // (F4c) the one question before a copy takes the album's place - put away by Cancel, a pull down, and another
        // answer landing under it (SourcesSearch)
        .appSheet(item: Binding(get: { model.question }, set: { (next: CopyQuestion?) -> Void in
            if next == nil { model.away() }
        }), onDismiss: { questionGone() }) { (question: CopyQuestion) in
            ReplaceCopySheet(question: question, isUp: { model.isUp(question) }, cancel: { model.away() },
                             replace: { replaceCopy() })
                .macSheet()
        }
    }

    // MARK: the search

    /// The search begun - a Get, or Try again - Search again closed, and a pick made as it lands when When I tap Get says
    /// so: the chips read then, the pick downloaded as a card's Get is. (U8b) Never for a re-run: choosing a pressing
    /// isn't tapping Get. (F4c) Nor for another copy: what takes the place of songs you have is yours to choose.
    private func begin() {
        again = nil
        notAsked = nil
        choices.againOpen = false
        let picking: SourcesSearch.Picking? = request.kind != .get || another ? nil : SourcesSearch.Picking(
            filters: { chosenFilters },
            picked: { (candidate: Candidate, list: [Candidate]) -> SourcesSearch.Sent in
                // out of reach as it landed: not asked - and not later either (the search says why)
                guard online else { return .offline }
                return get(candidate, shown: list) ? .asked : .notAsked
            })
        model.start(client: server.client, server: server.me?.version, settings: settings, picking: picking)
    }

    /// The same pressing again, with the field's query where it was edited - Search again closed as it starts.
    private func requery() {
        again = nil
        notAsked = nil
        choices.againOpen = false
        againFocused = false
        model.requery(client: server.client, server: server.me?.version, settings: settings)
    }

    /// The folders through the chips and the sample-rate floor, in the server's order (best match first).
    private func passing(_ found: SourcesFound?) -> [Candidate] {
        let chosen = chosenFilters
        return (found?.answer.candidates ?? []).filter { Sources.passes($0, chosen) }
    }

    /// What the sheet says to VoiceOver as each outcome lands.
    private var announcement: String {
        guard let search = model.search else { return "" }
        if !search.pending, let notAsked = search.found?.notAsked { return notAsked.said }
        let error = search.error.map { (error: any Error) -> String in
            ErrorWords.of(error, admin: server.access.seesDetail, service: .downloads,
                          failed: ErrorWords.down[.downloads], retry: true).said
        }
        let status = search.found.flatMap { storeBox($0) }
        return Sources.announcement(pending: search.pending, release: search.release, error: error, status: status,
                                    answer: search.answer, shown: passing(search.found).count,
                                    notPicked: model.notPicked ?? tooOld(search), format: search.found?.format)
    }

    /// (Manual search) A server that dropped the manual question's flag: why every Get is off, or nil.
    private func tooOld(_ search: SourcesSearch.Search) -> String? {
        ManualSearch.tooOldLine(search.release, search.answer, runs: server.access.seesDetail)
    }

    /// The store's box for an answer, as the web's sheet draws it: Join with Get albums, and once Add has added from
    /// this very answer, yours.
    private func storeBox(_ found: SourcesFound) -> StoreStatus? {
        let box = found.box(floor: floor, joins: server.access.can(.request))
        guard let box, addedFrom == model.landed else { return box }
        return StoreLine.addedStatus(box)
    }

    /// Something stands where the sources would be: the store's box - or, looking for another copy, why none of them could
    /// be asked for.
    private func stands(_ found: SourcesFound) -> Bool {
        found.stands(floor: floor, joins: server.access.can(.request))
    }

    // MARK: the chips

    /// The filters (iSources' .chips, Get.dc.html's small buttons): each its own toggle - a strip of words on the phone,
    /// the look's small buttons on the Mac, the pressed ones `.on`.
    private var chips: some View {
        FilterStrip(chips: GetSettings.chips(floor, filters, manual: request.release.manual),
                    onPage: list != nil) { (key: SourceFilters.Key) in
            touched = true
            filters[key].toggle()
        }
        .accessibilityLabel(SourcesWords.chipsLabel)
    }

    /// "Sort" and its pop-up (Best match ▾), (R7's review) Sample rate ▾, and how many folders Soulseek gave - once it
    /// has answered with some, and how many of them the filters let through while they hide some ("3 of 14"). Where
    /// they don't fit one line, the count under the pop-ups; capped at xxxLarge, as the filters' strip is.
    private var sortLine: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: SourcesPageLook.sortGap) {
                sortChoices
                Spacer(minLength: SourcesPageLook.sortGap)
                if let found = foundCount {
                    Text(SourcesLook.found(found.all, shown: found.shown))
                        .font(Typeface.Phone.mono(.extraSmall))
                        .foregroundStyle(DWPalette.t3)
                        .lineLimit(1)
                }
            }
            VStack(alignment: .leading, spacing: SourcesPageLook.sortFold) {
                HStack(alignment: .firstTextBaseline, spacing: SourcesPageLook.sortGap) {
                    sortChoices
                }
                if let found = foundCount {
                    Text(SourcesLook.found(found.all, shown: found.shown))
                        .font(Typeface.Phone.mono(.extraSmall))
                        .foregroundStyle(DWPalette.t3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, side)
        .padding(.bottom, SourcesPageLook.subtitleBelow)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// "Sort", its pop-up, and Sample rate ▾ - each pop-up a menu of the very choices, said with what is chosen.
    @ViewBuilder private var sortChoices: some View {
        Text(SourcesLook.sort)
            .font(Typeface.Phone.text(.small))
            .foregroundStyle(DWPalette.t2)
            .accessibilityHidden(true)
        sortPopUps
    }

    /// (S2) The two pop-ups alone: the Mac's album page draws Sort's word in its own row, only where nine columns fit.
    @ViewBuilder private var sortPopUps: some View {
        DWPopUp(words: sort.label.titled, size: .small) {
            Picker(SourcesWords.sortLabel, selection: Binding(get: { sort }, set: { (order: CandidateSort) in
                sort = order
            })) {
                ForEach(CandidateSort.allCases) { (order: CandidateSort) in
                    Text(order.label.titled).tag(order)
                }
            }
            .pickerStyle(.inline)
        }
        .fixedSize()
        .accessibilityLabel(SourcesWords.sortLabel)
        .accessibilityValue(sort.label)
        DWPopUp(words: SourcesLook.sampleRate(minSampleRate).chip.titled, size: .small) {
            Picker(SourcesLook.sampleRateLabel, selection: Binding(get: { minSampleRate }, set: { (rate: Double) in
                minSampleRate = rate
            })) {
                ForEach(SourcesLook.sampleRates) { (floor: SourcesLook.SampleRate) in
                    Text(floor.label.titled).tag(floor.value)
                }
            }
            .pickerStyle(.inline)
        }
        .fixedSize()
        .accessibilityLabel(SourcesLook.sampleRateLabel)
        .accessibilityValue(SourcesLook.sampleRate(minSampleRate).label)
    }

    /// How many folders Soulseek gave for the search shown, and how many of them pass the filters - nil while none has
    /// answered with any.
    private var foundCount: (all: Int, shown: Int)? {
        guard let search = model.search, !search.pending, let found = search.found, !found.answer.candidates.isEmpty,
              !stands(found) else { return nil }
        return (found.answer.candidates.count, passing(found).count)
    }

    /// The cards shown for the search shown - nil while there are none (searching, the store's box, none found or none
    /// through the filters).
    private var shownCards: [Candidate]? {
        guard let search = model.search, !search.pending, search.error == nil, let found = search.found,
              !stands(found) else { return nil }
        let shown = passing(found)
        return shown.isEmpty ? nil : shown
    }

    /// Every filter let go, the sample-rate floor too: Clear filters, and (S2) the Mac's Show All N.
    private func clearFilters() {
        touched = true
        filters = .none
        minSampleRate = 0
    }

    // MARK: the Mac's album page (S2)

    /// What the Mac's album page draws its sources from (`list`): the chips and the pop-ups as this page makes them,
    /// what the speeds are, the states' words, and the table's rows while there are some.
    private var onPageParts: SourcesOnPage {
        let table = pageTable
        return SourcesOnPage(filters: AnyView(chips), sorting: AnyView(sortPopUps),
                             speeds: shownCards.map(SourcesLook.speeds),
                             rest: table != nil && !notesOver ? nil : AnyView(
                                VStack(alignment: .leading, spacing: SourcesPageLook.cardGap) { content }),
                             table: table)
    }

    /// The table's rows - what the cards would be: the folders through the filters, in the sort's order - with the best
    /// match, whether they can be got, Show All N, and what was searched for. nil while there are none to show.
    private var pageTable: SourcesTable? {
        guard let search = model.search, !search.pending, search.error == nil, let found = search.found,
              !stands(found) else { return nil }
        let answer = found.answer
        let through = passing(found)
        guard !through.isEmpty else { return nil }
        let release = search.release
        let shown = Sources.sorted(through, sort)
        return SourcesTable(shown: shown, best: Sources.best(through),
                            gets: online && !ManualSearch.needsNewer(release, answer),
                            numbers: Sources.DiscNumbers(release.tracks),
                            searched: Sources.searchedLine(answer, shown: shown.count),
                            showAll: MacGet.showAll(found: answer.candidates.count, shown: through.count),
                            clearFilters: clearFilters,
                            leftOut: { (candidate: Candidate) -> String? in found.leftOutWords(candidate) }) { (candidate: Candidate) -> Void in
            ask(candidate, shown: shown)
        }
    }

    /// Something said over the table: out of reach, a Get that couldn't be asked, the store's notes, why nothing was
    /// picked - all `content` draws beside it.
    private var notesOver: Bool {
        guard let search = model.search else { return false }
        return !online || getFailure != nil || notAsked != nil || !StoreLine.notes(search.found?.store).isEmpty
            || (model.notPicked ?? tooOld(search)) != nil
    }

    // MARK: what the list shows

    @ViewBuilder private var content: some View {
        if let search = model.search {
            if !online {
                // what's below is from before; nothing here can be asked of deadwax until it's back
                ShelfNote(StoreLine.offline)
                    .padding(.bottom, 4)
            } else if let getFailure {
                ErrorNote(getFailure, service: .downloads, failed: RequestWords.enqueueBroke)
                    .padding(.bottom, 4)
            } else if let notAsked {
                ErrorNote(text: notAsked.said, detail: notAsked.why)
                    .padding(.bottom, 4)
            }
            if search.pending {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(Sources.searchingLine(search.release))
                        .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row))
                        .foregroundStyle(DWPalette.text)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Sources.searchTakes)
                        .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                        .foregroundStyle(DWPalette.t2)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .accessibilityElement(children: .combine)
            } else if let error = search.error {
                VStack(spacing: 12) {
                    ErrorNote(error, service: .downloads, failed: ErrorWords.down[.downloads], retry: true)
                    Button(SourcesWords.tryAgain.titled) { begin() }
                        .buttonStyle(DWButtonStyle())
                        .disabled(!online)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else if let found = search.found {
                answered(found)
            }
        }
    }

    @ViewBuilder private func answered(_ found: SourcesFound) -> some View {
        let answer = found.answer
        let release = found.release
        let notes = StoreLine.notes(found.store)
        if let status = storeBox(found) {
            // held whole, or downloading whole: where the sources would be - the server searched nothing
            // out of reach, Join and Add are off as every Get is
            StoreLineView(status: status, notes: notes,
                          onJoin: server.access.can(.request) ? { (jobId: Int) in try await join(jobId, release: release) } : nil,
                          onAdd: { try await add(release) }, live: online)
                .opacity(online ? 1 : DWPalette.off)
        } else if let notAsked = found.notAsked {
            // (F4c) a server that doesn't know how to replace: no source of this answer could be asked for
            ErrorNote(text: notAsked.said, detail: notAsked.why)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 40)
        } else {
            StoreLineView(status: nil, notes: notes)
            if let notPicked = model.notPicked ?? model.search.flatMap({ tooOld($0) }) {
                // When I tap Get said pick, and nothing qualified: why, above the sources - (manual search) or why
                // every Get is off
                Text(notPicked)
                    .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            let through = self.passing(found)
            let shown = Sources.sorted(through, sort)
            let best = Sources.best(through)
            if answer.candidates.isEmpty {
                if Sources.nothingLossless(answer, found.format) {
                    // Lossless only, and Soulseek answered: nothing lossless, and the setting that left the rest out
                    // named - the query still there to edit, a lossless copy may be filed under other words
                    queryForm {
                        stateText(Sources.nothingLosslessLine(answer))
                        Text(Sources.nothingLosslessNote)
                            .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                            .foregroundStyle(DWPalette.t2)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    queryForm {
                        stateText(Sources.nothingFoundLine(answer))
                    }
                }
            } else if shown.isEmpty {
                VStack(spacing: 12) {
                    stateText(Sources.noneMatchLine(answer.candidates.count))
                    if SourcesLook.pressed(filters, minSampleRate: minSampleRate) > 0 {
                        Button(SourcesWords.clearFilters.titled, action: clearFilters)
                        .buttonStyle(DWButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                if !onPage { searchAgain }
            } else if list == nil {
                // (S2) the cards - on the Mac's album page the table in their place, outside this scroll (pageTable)
                let gets = online && !ManualSearch.needsNewer(release, answer)
                // (2 Dec) each missing track's place on its disc, from the tracklist this answer was searched for
                let numbers = Sources.DiscNumbers(release.tracks)
                ForEach(shown) { (candidate: Candidate) in
                    SourceCardView(candidate: candidate, numbers: numbers, best: Sources.key(candidate) == best,
                                   gets: gets, leftOut: found.leftOutWords(candidate)) {
                        ask(candidate, shown: shown)
                    }
                }
                Text(Sources.searchedLine(answer, shown: shown.count))
                    .font(Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                if !onPage { searchAgain }
            }
        }
    }

    /// A source's own Get, on either device: the download asked for - (F4c) or, in a search for another copy, the question
    /// that comes before it.
    private func ask(_ candidate: Candidate, shown: [Candidate]) {
        guard another else {
            get(candidate, shown: shown)
            return
        }
        guard online, let question = model.search?.found?.question(candidate, shown: shown) else { return }
        getFailure = nil
        notAsked = nil
        model.ask(question)
    }

    /// (F4c) "Get and Replace": the one download the question named, asked for in the press - its sheet going, then this
    /// page - or why nothing was. Its line is held from this very press, on either device (RequestsModel.holdGet), and said
    /// once what covers the page has gone: deadwax's refusal can land while the question is still sliding away, and "on its
    /// way" would not be true by then.
    private func replaceCopy() {
        guard online, let said = model.replace() else { return }
        switch said {
        case .success(let body):
            guard send(body) else { return }
            requests.holdGet(body.release.album)
            replaced = true
        case .failure(let why):
            notAsked = why
            Notice.announce(why.said)
        }
    }

    /// The question's sheet has gone: a copy asked for by it is handed over, once, and this page goes as after any Get.
    private func questionGone() {
        guard replaced else { return }
        replaced = false
        onQueued()
    }

    /// The download asked for, once per search: its row up in Requests from here on. One that couldn't be asked at all
    /// keeps the page, saying why.
    private func send(_ body: EnqueueBody) -> Bool {
        guard model.download() else { return false }
        guard requests.enqueue(body) else {
            model.downloadAgain()
            getFailure = URLError(.notConnectedToInternet)
            return false
        }
        getFailure = nil
        return true
    }

    /// A card's Get, in the tap - or a pick, as its answer lands: the download asked for as the release this search was
    /// for, with the list as shown (a pick's, the list it tops) for the next peers - once per search - and the sheet
    /// going (`onQueued`) only once the request is out. Refused while deadwax is out of reach; one that couldn't
    /// be asked keeps the sheet, saying why. True once it is asked for.
    /// (Manual search) Never one a server too old to file it by its own tags would file by the typed words.
    @discardableResult
    private func get(_ candidate: Candidate, shown: [Candidate]) -> Bool {
        guard online, let found = model.search?.found, !ManualSearch.needsNewer(found.release, found.answer),
              let body = found.get(candidate, shown: shown), send(body) else { return false }
        onQueued()
        return true
    }

    /// (Slice 3) Join this download, from the box: once deadwax has it, the sheet goes - as a Get - but only while it
    /// still shows the Get that joined (GroupView's hand-over checks it is still up). (Slice 3's review) One deadwax
    /// didn't answer in time is looked for in the store: landed, it is a Join done; else it throws, for the box to say
    /// it may have joined. (U8e's fix round) Through `onJoined` where the opener gives one: a Join says no "on its way".
    private func join(_ jobId: Int, release: GetRelease) async throws {
        do {
            try await requests.join(jobId)
        } catch {
            guard RequestOverlays.unanswered(error),
                  await landed(release, { (answer: StoreStateAnswer) in StoreLine.joinLanded(jobId, in: answer) })
            else { throw error }
        }
        (onJoined ?? onQueued)()
    }

    /// (Slice 3) Add to my library, from the box: the pressing this search is for, as a Get would download it. Once
    /// deadwax has it, the box says it's yours (if it still shows the answer added from), and your library and Search's
    /// marks are told. (Slice 3's review) One deadwax didn't answer in time is looked for in the store, as a Join is.
    private func add(_ release: GetRelease) async throws {
        let from = model.landed
        do {
            try await library.add(release)
        } catch {
            guard RequestOverlays.unanswered(error) else { throw error }
            // it may have landed: Search's marks asked again either way (LibraryModel.add tells your library)
            searchModel.refreshOwned()
            guard await landed(release, { (answer: StoreStateAnswer) in StoreLine.addLanded(in: answer) }) else {
                throw error
            }
            addedFrom = from
            return
        }
        addedFrom = from
        searchModel.refreshOwned()
    }

    /// (Slice 3's review, finding 3) A Join or an Add deadwax didn't answer in time: the store asked again whether it
    /// landed anyway - false when it can't be asked, or doesn't say so.
    private func landed(_ release: GetRelease, _ said: (StoreStateAnswer) -> Bool) async -> Bool {
        guard let client = server.client, let answer = try? await client.storeState(release) else { return false }
        return said(answer)
    }

    private func stateText(_ words: String) -> some View {
        Text(words)
            .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.row))
            .foregroundStyle(DWPalette.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Where Search again's words to change open: from the bar, above the chips (`top`); under folders found (`bottom`).
    private enum AgainPlace { case top, bottom }

    /// Folders were found and are shown - the cards, or none passing the chips - so Search again is offered: in the bar,
    /// and under them. Not while searching, for an error, for the store's box, or when nothing was found (whose words to
    /// change are already shown).
    private var foundFolders: Bool {
        guard let search = model.search, !search.pending, search.error == nil, let found = search.found else {
            return false
        }
        return !stands(found) && !found.answer.candidates.isEmpty
    }

    /// Search again opened at `place`, or closed if it was open there already.
    private func toggleAgain(_ place: AgainPlace) {
        again = again == place ? nil : place
    }

    /// "Search again" at the right of the title: in words up to the default text size - beside Cancel and "Choose a
    /// source" that fits a phone's bar - and above it a magnifying glass, where the words would cut the title short.
    private var againInBar: some View {
        Button { toggleAgain(.top) } label: {
            if typeSize > .large {
                Image(systemName: "magnifyingglass")
            } else {
                Text(SourcesWords.searchAgain.titled)
            }
        }
        .accessibilityLabel(SourcesWords.searchAgain)
        .accessibilityValue(again == .top ? SourcesWords.expanded : SourcesWords.collapsed)
    }

    /// "Search again" under folders found: a disclosure - the query to edit opens under it, focused; a second tap closes
    /// it, and the bar's moves it up there.
    @ViewBuilder private var searchAgain: some View {
        Button(SourcesWords.searchAgain.titled) { toggleAgain(.bottom) }
            .buttonStyle(DWButtonStyle())
            .frame(maxWidth: .infinity)
            .accessibilityValue(again == .bottom ? SourcesWords.expanded : SourcesWords.collapsed)
        if again == .bottom {
            queryForm(focus: true) {
                EmptyView()
            }
        }
    }

    /// The query to edit and search Soulseek with again: the field holds what was searched, and only an edited query
    /// is searched as typed. The keyboard's Search searches too.
    private func queryForm<Said: View>(focus: Bool = false, @ViewBuilder said: () -> Said) -> some View {
        VStack(spacing: 12) {
            said()
            VStack(alignment: .leading, spacing: 6) {
                Text(SourcesWords.searchFor)
                    .font(Platform.mac ? Typeface.Look.text(.chip) : Typeface.Phone.text(.extraSmall))
                    .foregroundStyle(DWPalette.label)
                    .accessibilityHidden(true)
                SourcesQueryField(model: model, focused: $againFocused, focus: focus) {
                    if online { requery() }
                }
            }
            Button(SourcesWords.search.titled, action: requery)
                .buttonStyle(DWButtonStyle())
                .disabled(!online)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, focus ? 0 : 40)
    }
}

/// Choose a source as the album page's Get opens it: SourcesPage in a sheet of its own - its Cancel, Search again in its
/// bar, a swipe down letting the search go - exactly as it was before the page was split out for Requests' Search
/// Soulseek (manual search, slice A1).
struct SourcesSheet: View {
    let request: GetRequest
    /// (U8e's fix round) A Join from the box (SourcesPage's `onJoined`): nil, `onQueued`.
    var onJoined: (() -> Void)? = nil
    /// A download asked for: the sheet goes, (U8e) the album's page staying in front.
    let onQueued: () -> Void

    var body: some View {
        NavigationStack {
            SourcesPage(request: request, onJoined: onJoined, onQueued: onQueued)
        }
    }
}

/// (R7) A Get's chips, its sort and whether a chip was tapped since it began - the page's own in a sheet, the dock's
/// Get's on the Mac (MacSourcesGet), so they outlast its tab switched away from and back.
@MainActor
@Observable
final class SourcesChoices {
    var filters = SourceFilters.none
    var touched = false
    var sort = CandidateSort.score
    /// (R7's review) Sample rate ▾'s floor, in Hz - 0 for any.
    var minSampleRate: Double = 0
    /// (Mac Sources on the page, S1) Search again's words open above the filters - from the album page's tab row
    /// (MacGetTabs), so SourcesPage's own `again` isn't it there. Never opened on the phone.
    var againOpen = false
}

/// (Mac Sources on the page, S1 - Speed B) Search again's words to change, a view of its own: the one view that reads
/// the search's query, so a letter typed redraws this field alone - never SourcesPage, its cards or the Mac's table.
/// (R19) the look's field: its well under it (`.in`) - a button's corners, square on both devices - its edge the accent's
/// while it has the cursor, and a tap on the well's target puts the cursor in it.
private struct SourcesQueryField: View {
    @Bindable var model: SourcesSearch
    let focused: FocusState<Bool>.Binding
    /// Focused once it is drawn: a focus asked before the field exists is lost.
    let focus: Bool
    /// Return, the keyboard's Search.
    let submit: () -> Void

    var body: some View {
        TextField(SourcesWords.searchFor, text: $model.query)
            .textFieldStyle(.plain)
            .font(Typeface.Look.text(.field))
            .foregroundStyle(DWPalette.fieldText)
            .focused(focused)
            .focusEffectDisabled()
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
            .onSubmit(submit)
            .padding(.horizontal, SourcesPageLook.fieldInside)
            .lookHeight(DWLook.here.fieldHeight)
            .background {
                DWWell(focused: focused.wrappedValue)
                    .contentShape(DWTarget(face: DWCorners.buttonShape))
                    .onTapGesture { focused.wrappedValue = true }
            }
            .accessibilityLabel(SourcesWords.searchFor)
            .task {
                if focus { focused.wrappedValue = true }
            }
    }
}

/// (Mac Sources on the page, S1) The page's title and its bar - Close, Search again - as they always were; none at all
/// on the Mac's album page (`drawn` false), a page in the album's stack with its own toolbar, where the stack's title
/// would become "Choose a Source".
private struct SourcesBar<Items: ToolbarContent>: ViewModifier {
    let drawn: Bool
    /// "Choose a source" - (F4c) or "Find another copy".
    let title: String
    @ToolbarContentBuilder let items: () -> Items

    @ViewBuilder func body(content: Content) -> some View {
        if drawn {
            content
                .navigationTitle(title.titled)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(content: items)
        } else {
            content
        }
    }
}

/// (Mac Sources on the page, S2) What SourcesPage hands the Mac's album page to draw its sources with (its `list`): the
/// parts it makes as it always did - the chips, the pop-ups, every state's words - and the rows of the table that takes
/// the cards' place. Named by both devices' code; drawn by the Mac's alone (MacSourcesOnPage).
struct SourcesOnPage {
    /// The filters, a small button each.
    let filters: AnyView
    /// Sort's and Sample Rate's pop-ups.
    let sorting: AnyView
    /// What the speeds shown are (SourcesLook.speeds) - nil while no source is shown.
    let speeds: String?
    /// The list's words but the table: every state's - looking, an error, the store's box, none found or passing - and,
    /// beside the table, what is said over it. nil beside the table when nothing is.
    let rest: AnyView?
    /// The rows, while there are some.
    let table: SourcesTable?
}

/// (S2) The table's rows and what it does with them: the folders shown in the sort's order, the best match (its Get the
/// primary one), whether a Get can be asked, each missing track's place on its disc, the line under the box, and Show
/// All N (the folders found while the filters hide some).
struct SourcesTable {
    let shown: [Candidate]
    let best: String?
    let gets: Bool
    let numbers: Sources.DiscNumbers
    let searched: String
    let showAll: Int?
    let clearFilters: () -> Void
    /// (F4c) Why a person is left out of a search for another copy, in the server's words - their Get is off. nil for
    /// everyone else, and in an ordinary Get.
    let leftOut: (Candidate) -> String?
    /// A row's Get: the download asked for, as a card's Get asks it.
    let get: (Candidate) -> Void
}

/// (R7) The numbers iSources.dc.html draws (each line's `drawn:` comment says where).
enum SourcesPageLook {
    static let side: CGFloat = 16           // drawn: iSources subtitle padding-left
    static let subtitleAbove: CGFloat = 2   // drawn: iSources subtitle padding-top
    static let subtitleBelow: CGFloat = 10  // drawn: iSources subtitle padding-bottom
    static let headGap: CGFloat = 4         // own: (F4c) between the album and the lines under it
    static let sortGap: CGFloat = 8         // drawn: iSources sort line gap
    static let sortFold: CGFloat = 4        // own: the count folded under the pop-ups
    /// (R19) The query's field's words in from its well's edge.
    static let fieldInside: CGFloat = 8     // drawn: .in padding-left
    static let cardGap: CGFloat = 10        // drawn: iSources cards gap
}

/// (R7) The filters, each its own toggle (iSources' .chips, Get.dc.html's small buttons). On the phone a strip of words
/// with no face, as PhoneStrip draws a choice of parts - at 15 in the second colour, 22 apart over the strip's hairline,
/// a pressed one white and semibold over the accent's 2 pt line, as wide as its words - but any of them pressed at once,
/// each said as selected; scrolling sideways where they don't fit, a finger's target 44 round each. On the Mac the
/// look's small buttons, a pressed one `.on`, in a row that scrolls sideways where the page is too narrow for them.
private struct FilterStrip: View {
    let chips: [GetSettings.Chip]
    /// (S2) In the Mac's album page's one filters row: as wide as its buttons, nothing under it - the row lays it.
    var onPage = false
    let toggle: (SourceFilters.Key) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row
            ScrollView(.horizontal, showsIndicators: false) {
                // (R7's review) room for each word's whole target inside the scroll view, which takes no touch
                // outside itself - PhoneStrip's way
                row
                    .padding(.vertical, reach)
            }
            // drawn as tall as its words again: the targets' reach laid over what is above and below it
            .padding(.vertical, -reach)
        }
        .frame(maxWidth: onPage ? nil : .infinity, alignment: .leading)
        .background(alignment: .bottom) {
            if !Platform.mac { DWRule(colour: DWPalette.stripRule) }
        }
        .padding(.bottom, onPage ? 0 : CGFloat(PhoneLook.stripFoot))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var row: some View {
        if Platform.mac {
            HStack(spacing: 6) {
                ForEach(chips) { (chip: GetSettings.Chip) in
                    Button(chip.label.titled) { toggle(chip.key) }
                        .buttonStyle(DWButtonStyle(kind: chip.on ? .on : .normal, size: .small))
                        .fixedSize()
                        .accessibilityAddTraits(chip.on ? .isSelected : [])
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(chips) { (chip: GetSettings.Chip) in
                    word(chip)
                }
            }
            .padding(.horizontal, CGFloat(PhoneLook.stripSide) - room)
        }
    }

    /// A button's room either side of its words: half the strip's gap.
    private var room: CGFloat {
        CGFloat(PhoneLook.stripGap) / 2
    }

    /// (R7's review) How far a word's target reaches above and below its 40 pt height (PhoneStrip's `reach`): 2 on the
    /// phone, none on the Mac.
    private var reach: CGFloat {
        CGFloat(DWLook.here.reach(PhoneLook.strip))
    }

    private func word(_ chip: GetSettings.Chip) -> some View {
        Button {
            toggle(chip.key)
        } label: {
            Text(chip.label.titled)
                .font(Typeface.Phone.text(.strip).weight(chip.on ? .semibold : .medium))
                .foregroundStyle(chip.on ? DWPalette.text : DWPalette.t2)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, CGFloat(PhoneLook.stripPadding))
                .lookHeight(PhoneLook.strip)
                .overlay(alignment: .bottom) {
                    if chip.on {
                        Rectangle()
                            .fill(DWPalette.acc)
                            .frame(height: CGFloat(DWFlat.chosenLine))
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, room)
                .frame(minWidth: CGFloat(DWLook.here.target))
                .contentShape(DWTarget(face: DWCorners.buttonShape))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chip.on ? .isSelected : [])
    }
}
