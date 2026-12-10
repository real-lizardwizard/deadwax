import DeadwaxCore
import SwiftUI

/// (A4a - notes/ios.md "The artist's own search, A4a (9 Dec)") The artist's own search's box: Search's own field on the
/// phone (the look's sunken box, 40 tall - the magnifying glass, the words, ✕ while there are any), "Search their albums
/// and songs", the artist's name in what VoiceOver calls it (ArtistFindWords.label). Each keystroke the find's
/// `type`; the keyboard's Search key both halves asked at once and the keyboard put away; ✕ empties the words and keeps
/// the keyboard. No correcting, no capitals. On the Mac (MBArtistView's) Escape empties the words while the box has
/// the cursor and holds some, else lets the cursor go (U8d's rule, as the sidebar's search and Requests' boxes) - a
/// hidden button's, as theirs is - and (A4b, App Design's Q2 (b)) ⌘F puts the cursor in it (ArtistFindCommandF, its
/// page's).
struct ArtistFindBox: View {
    let find: ArtistFindModel
    let name: String?
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: SearchLook.fieldGap) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DWPalette.t3)
                .accessibilityHidden(true)
            TextField(ArtistFindWords.placeholder,
                      text: Binding(get: { find.text }, set: { (typed: String) -> Void in find.type(typed) }),
                      prompt: Text(ArtistFindWords.placeholder).foregroundStyle(DWPalette.t3))
                .textFieldStyle(.plain)
                .font(Typeface.Look.text(.field))
                .foregroundStyle(DWPalette.fieldText)
                .focused(focused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .onSubmit {
                    find.submit()
                    focused.wrappedValue = false
                }
                .accessibilityLabel(ArtistFindWords.label(name))
            if !find.text.isEmpty {
                Button {
                    find.clear()
                } label: {
                    Image(systemName: "xmark")
                        .font(Typeface.Phone.text(.small).weight(.semibold))
                        .foregroundStyle(DWPalette.t3)
                        .frame(minWidth: SearchLook.clear)
                        .contentShape(DWTarget(face: Rectangle()))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(SearchWords.clear)
            }
        }
        .padding(.horizontal, SearchLook.fieldInside)
        .lookHeight(SearchLook.field)
        .background {
            DWWell(focused: focused.wrappedValue)
        }
        .background {
            if Platform.mac {
                Button(action: escape) {
                    Color.clear
                }
                .escapeCloses(focused.wrappedValue)
                .focusable(false)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
            }
        }
    }

    /// Escape, while the box has the cursor: words empty, else the cursor let go.
    private func escape() {
        if find.text.isEmpty {
            focused.wrappedValue = false
        } else {
            find.clear()
        }
    }
}

/// (A4b, App Design's Q2 (b)) ⌘F on the Mac, MBArtistView's box: the box brought into view (`bring`), then the cursor
/// put in it, its words selected, while its page is in front - a page of its own on MacRefresh, as FindKeys registers
/// one, not FindKeys itself, so A4a's Return and Escape stay the box's alone. (The fix round) Registered by the page,
/// outside its lazy stack: the box is a line of it, gone from the tree once scrolled away, and its ⌘F with it. The
/// cursor a moment after the scroll - the focus can only go to a box that is there. Nothing on the phone.
struct ArtistFindCommandF: ViewModifier {
    let focused: FocusState<Bool>.Binding
    let bring: @MainActor () -> Void
    @Environment(\.macSheetLevel) private var level
    @State private var page = MacRefresh.Page()

    func body(content: Content) -> some View {
        let focused = self.focused
        let bring = self.bring
        page.find = { () -> Void in
            bring()
            Task { @MainActor in
                await Task.yield()
                focused.wrappedValue = true
                Platform.selectAllSoon()
            }
        }
        page.level = level
        return content
            .onAppear { if Platform.mac { MacRefresh.shared.appeared(page) } }
            .onDisappear { if Platform.mac { MacRefresh.shared.went(page) } }
    }
}

/// (A4a) What the search says under the albums it found (ArtistFind.albumsFoot): still looking; a list of theirs not had
/// (never "nothing found" - only what is here was looked through), with Try Again; none for the words; the cut at 500.
struct ArtistFindAlbumsFoot: View {
    let foot: ArtistFind.AlbumsFoot
    let font: Font
    let again: () -> Void

    @Environment(Reachability.self) private var reachability

    var body: some View {
        switch foot {
        case .asking:
            ArtistFindAsking(words: ArtistFindWords.searchingAlbums, font: font)
        case .away(let albums):
            ArtistFindTrouble(note: ErrorNote(text: albums ? ArtistFindWords.albumsAway : ArtistFindWords.singlesAway),
                              again: again)
        case .failed(let error):
            ArtistFindTrouble(note: ErrorNote(error, retry: true), again: again)
        case .said(let lines):
            ForEach(lines, id: \.self) { (line: String) in ShelfNote(line) }
        }
    }
}

/// (A4a) The Songs the search found (the web's songs section): the heading and its count ("3 · 1 yours"), Search's own
/// rows through the find's song doors - a song of yours plays from its tap, its ••• beside it; one you don't have opens
/// onto the albums it is on, each with Get - and what each half has to say UNDER them, so a row drawn is never pushed
/// down by a word landing: your songs' failure with Try Again; still looking; MusicBrainz away (never "no songs"), or
/// its failure, with Try Again unless it refused the words; too little typed; more than one page; songs on no album;
/// none for the words. Offline, what is drawn stays and nothing is looked for: Search's own words.
struct ArtistFindSongs: View {
    let find: ArtistFindModel
    let reading: ArtistFind.Reading
    let marks: SearchMarks
    let font: Font

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtistSectionHead(words: ArtistPageFacts.Words.songs,
                              count: ArtistFindWords.songsCount(reading.rows.count, yours: reading.mine),
                              spoken: ArtistFindWords.songsSpoken(reading.rows.count, yours: reading.mine))
            ForEach(reading.rows) { (row: SearchRow) in
                SearchRowView(row: row, marks: marks, top: false)
            }
            ArtistFindSongsFoot(find: find, reading: reading, personal: marks.personal, font: font)
        }
        .padding(.top, 16)
        .environment(find.doors)
    }
}

/// (A4b) What the songs found say under them - under the phone's rows (ArtistFindSongs) and the Mac's table
/// (MacArtistFoundSongs) alike: your songs' failure with Try Again, then the reading's foot.
struct ArtistFindSongsFoot: View {
    let find: ArtistFindModel
    let reading: ArtistFind.Reading
    let personal: Bool
    let font: Font

    @Environment(Reachability.self) private var reachability

    var body: some View {
        let words = find.words
        if let error = reading.yoursFailed {
            ArtistFindTrouble(note: ErrorNote(error, retry: true)) { find.askYours(words, again: true) }
        }
        foot(words)
    }

    @ViewBuilder private func foot(_ words: String) -> some View {
        switch reading.foot {
        case .quiet:
            EmptyView()
        case _ where !reachability.online:
            // nothing is looked for while deadwax can't be reached: what is drawn stays, and Search's words say why
            ShelfNote(SearchWords.offline)
        case .asking:
            ArtistFindAsking(words: ArtistFindWords.searchingSongs, font: font)
        case .away(let busy):
            let said = busy ? SearchWords.failure(MBFailure(message: "", unavailable: true, busy: true))
                : ArtistFindWords.songsAway
            ArtistFindTrouble(note: ErrorNote(text: said)) { theirsAgain(words) }
        case .failed(let retry):
            if let error = find.halves.theirs.error {
                if retry {
                    ArtistFindTrouble(note: ErrorNote(error, retry: true)) { theirsAgain(words) }
                } else {
                    ErrorNote(error)
                        .padding(.top, 12)
                }
            }
        case .typeMore:
            ShelfNote(ArtistFindWords.typeMore)
        case .moreSongs:
            ShelfNote(ArtistFindWords.moreSongs)
        case .onNoAlbum:
            ShelfNote(ArtistFindWords.songsOnNoAlbum(words))
        case .none(let known):
            ShelfNote(ArtistFindWords.noSongs(words, known: known, personal: personal))
        }
    }

    /// MusicBrainz's question asked again - its Try Again.
    private func theirsAgain(_ words: String) {
        find.askTheirs(words, query: find.halves.theirs.query)
    }
}

/// (A4a) The search's quiet line under its results: the two switches don't narrow it.
struct ArtistFindWhatever: View {
    let font: Font

    var body: some View {
        Text(ArtistFindWords.whatever)
            .font(font)
            .foregroundStyle(DWPalette.t2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 16)
    }
}

/// "Searching their albums…", "Searching their songs…": the asking line, as the page's own.
private struct ArtistFindAsking: View {
    let words: String
    let font: Font

    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text(words)
                .font(font)
                .foregroundStyle(DWPalette.t2)
        }
        .accessibilityElement(children: .combine)
        .padding(.top, 12)
    }
}

/// A half's trouble and its Try Again - deadwax out of reach, Try Again asks whether it is back.
private struct ArtistFindTrouble: View {
    let note: ErrorNote
    let again: () -> Void

    @Environment(Reachability.self) private var reachability

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            note
            Button(SearchWords.tryAgain.titled) {
                if reachability.online { again() } else { reachability.tryNow() }
            }
            .buttonStyle(DWButtonStyle(size: .small))
            .disabled(reachability.probing)
        }
        .padding(.top, 12)
    }
}

/// (A4a) A page's hooks for its search: the app's models bound and the page as it stands seen (`context` - nil leaves
/// it unbound; (A4b) every page that draws a box gives one, the Mac's artist page too); their every album and single
/// and EP asked as words come (`every`, keyed by `everyKey`); a song's album asking the id bridge let go once the page
/// stops showing (another tab, Now Playing, the page gone) - it opens only where it was tapped; and (fix round) the
/// page showing again, a page come back to (`appeared`): in reach, what Try Again would offer asked again, anything out
/// left alone.
struct ArtistFindHooks: ViewModifier {
    let find: ArtistFindModel
    let context: ArtistFindModel.Context?
    let everyKey: String
    let every: () -> Void

    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(SearchModel.self) private var search

    func body(content: Content) -> some View {
        content
            .onChange(of: context, initial: true) { (_: ArtistFindModel.Context?, now: ArtistFindModel.Context?) -> Void in
                guard let now else { return }
                find.bind(server: server, reachability: reachability, navigation: navigation, search: search)
                find.see(now)
            }
            .onChange(of: everyKey, initial: true) { (_: String, _: String) -> Void in
                if context != nil && find.searching { every() }
            }
            .onChange(of: navigation.tab) { (_: AppTab, _: AppTab) -> Void in find.standDown() }
            .onChange(of: navigation.nowPlayingShown) { (_: Bool, shown: Bool) -> Void in
                if shown { find.standDown() }
            }
            .onAppear { if context != nil { find.appeared() } }
            .onDisappear { find.standDown() }
    }
}

/// Where a page's box is, so the page scrolls to it as its top folds away.
enum ArtistFindAnchor: Hashable {
    case box
}
