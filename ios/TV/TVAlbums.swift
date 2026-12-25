import DeadwaxCore
import SwiftUI

/// Albums (T1, tvAlbums.dc.html): the list the phone's Library shows the person signed in, in the phone's order, as one
/// grid six across - no headers, as drawn. Over it, how many there are, the order, and Yours | All with a library of
/// your own (LibraryPages.sides, the phone's rule). LibraryModel is the phone's, unchanged.
struct TVAlbums: View {
    @Environment(ServerModel.self) private var server
    @Environment(LibraryModel.self) private var library
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    /// The remote is on the order's word: put back there as its choices close, and they close as it comes back by itself.
    @FocusState private var onOrder: Bool

    /// Which grid is drawn: another starts at its top.
    private struct Drawn: Hashable {
        let scope: AlbumScope
        let sort: AlbumSort
    }

    var body: some View {
        let shown = TVShown(server: server, library: library, navigation: navigation, reachability: reachability)
        let scope = shown.scope
        let drawn = library.drawn(scope, typed: "")
        VStack(alignment: .leading, spacing: 0) {
            line(drawn, side: shown.side)
                .zIndex(1)
            TVAlbumList(scope: scope) {
                if drawn?.truncated == true { TVSaid { Text(LibraryWords.truncated) } }
                grid(drawn?.groups.flatMap(\.albums) ?? [])
                    .id(Drawn(scope: scope, sort: library.sort))
            }
            .disabled(navigation.ordering)
        }
        .overlayPreferenceValue(TVOrderPlace.self, alignment: .topLeading) { (place: Anchor<CGRect>?) in
            if navigation.ordering, let place {
                GeometryReader { (geometry: GeometryProxy) in
                    TVOrder(chosen: library.sort, choose: choose, back: backToWord)
                        .offset(x: geometry[place].minX, y: geometry[place].maxY + TVLook.lineGap)
                }
            }
        }
        .onChange(of: onOrder) { _, now in if now { navigation.ordering = false } }
    }

    // MARK: the line over the grid

    private func line(_ drawn: DrawnShelf?, side: LibrarySide?) -> some View {
        HStack(spacing: TVLook.lineGap) {
            if let count = drawn?.view.countText {
                Text(count)
                Text(verbatim: "\u{00B7}")
                    .accessibilityHidden(true)
                TVWord(words: library.sort.label.titled) { navigation.ordering.toggle() }
                    .focused($onOrder)
                    .accessibilityLabel(LibraryWords.sortLabel)
                    .accessibilityValue(library.sort.label)
                    .anchorPreference(key: TVOrderPlace.self, value: .bounds) { $0 }
            }
            Spacer(minLength: TVLook.lineGap)
            if let side { TVSides(side: side).disabled(navigation.ordering) }
        }
        .font(TVType.text(.line))
        .foregroundStyle(DWPalette.t2)
        .padding(.horizontal, TVLook.side)
        .frame(height: TVLook.line)
        .focusSection()
    }

    private func choose(_ sort: AlbumSort) {
        library.sort = sort
        backToWord()
    }

    private func backToWord() {
        navigation.ordering = false
        onOrder = true
    }

    /// By each album's own id, its groups left out: a group is known by its place, so a new one ahead of the rest would make
    /// every tile after it anew - the one under the remote too.
    private func grid(_ albums: [IndexAlbum]) -> some View {
        TVGrid {
            ForEach(albums) { (album: IndexAlbum) in TVAlbumTile(album: album, side: TVLook.tile) }
        }
    }
}

/// An album of a list: its tile, which opens its page.
struct TVAlbumTile: View {
    let album: IndexAlbum
    let side: CGFloat
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        Button { navigation.open(.album(AlbumRoute(album))) } label: {
            TVTile(title: album.name ?? "", line: album.artist ?? "", cover: album.coverArt, side: side)
        }
        .buttonStyle(TVPlainStyle())
    }
}

/// The library's albums of `scope`, asked for as they show and drawn as whoever holds this draws them - or why there are
/// none, with Try Again. Albums' and Home's.
struct TVAlbumList<Albums: View, Last: View>: View {
    let scope: AlbumScope
    let albums: Albums
    /// What comes after them, on a page that has more. A list that couldn't be asked for again says so over the one in hand,
    /// or on such a page under everything, where it moves nothing.
    let last: Last?

    init(scope: AlbumScope, @ViewBuilder albums: () -> Albums, @ViewBuilder last: () -> Last) {
        self.scope = scope
        self.albums = albums()
        self.last = last()
    }

    init(scope: AlbumScope, @ViewBuilder albums: () -> Albums) where Last == EmptyView {
        self.scope = scope
        self.albums = albums()
        last = nil
    }

    @Environment(ServerModel.self) private var server
    @Environment(LibraryModel.self) private var library
    @Environment(Reachability.self) private var reachability
    @State private var held = TVHeld<AlbumScope>()

    /// Which list is wanted, which ask of it, and whether deadwax can be reached: one that couldn't be is asked for again as
    /// it comes back.
    private struct Look: Hashable {
        let scope: AlbumScope
        let generation: Int
        let online: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { list }
            .task(id: Look(scope: scope, generation: library.generations[scope] ?? 0, online: reachability.online)) {
                await held.through(scope, why: library.failures[scope]) { await library.load(scope) }
            }
            // as the phone's does as it comes into view: a list over a minute old is asked for again
            .onAppear { library.refreshIfOld(scope) }
            .onChange(of: scope) { _, now in library.refreshIfOld(now) }
    }

    @ViewBuilder private var list: some View {
        let failure: (any Error)? = library.failures[scope] ?? held.why[scope]
        let kept = library.shelves[scope]?.shelf.albums
        switch AlbumListBody.of(scope, list: kept, failed: failure != nil, found: kept?.count ?? 0, typed: "") {
        case .loading:
            TVWaiting()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            if let failure { TVSaid { again(failure) } }
        case .emptyLibrary:
            TVSaid {
                Text(LibraryWords.emptyLibrary)
                tryAgain
            }
            last
        case .noAlbums, .noMatch:
            TVSaid {
                Text(LibraryWords.noAlbums)
                tryAgain
            }
            last
        case .albums:
            if last == nil, let failure { stale(failure) }
            albums
            last
            if last != nil, let failure { stale(failure) }
        }
    }

    /// The list in hand couldn't be asked for again.
    private func stale(_ failure: any Error) -> some View {
        TVSaid {
            Text(LibraryWords.couldntRefresh)
            again(failure)
        }
    }

    /// A list that couldn't be asked for: why, Try Again, and Change Address beside it - after the first sign-in the app
    /// opens from the /me it kept, so an address that moved shows here and never on the can't-reach screen.
    @ViewBuilder private func again(_ failure: any Error) -> some View {
        TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music, retry: true))
        HStack(spacing: TVLook.lineGap) {
            tryAgain
            TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() }
        }
        .padding(.leading, -TVLook.wordSide)
    }

    private var tryAgain: some View {
        TVWord(words: LibraryWords.tryAgain.titled) {
            Task { await held.through(scope, why: library.failures[scope]) { await library.refresh(scope) } }
        }
    }
}

/// Which list Albums and Artists show, by the phone's one rule (LibraryPages.sides): the side Yours | All is on - nil while
/// it isn't offered - and the scope that is.
@MainActor
struct TVShown {
    let side: LibrarySide?
    let scope: AlbumScope

    init(server: ServerModel, library: LibraryModel, navigation: AppNavigation, reachability: Reachability) {
        let sides = LibraryPages.sides(personal: server.access.hasLibrary, scope: library.scope, online: reachability.online,
                                       chosen: navigation.side)
        let side = LibraryPages.side(navigation.side, sides: sides)
        self.side = sides ? side : nil
        scope = side == .all ? side.scope : library.scope
    }
}

/// Yours | All, at the right end of the line over a grid.
struct TVSides: View {
    let side: LibrarySide
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        ForEach(LibrarySide.allCases, id: \.self) { (one: LibrarySide) in
            TVWord(words: one.title, kind: one == side ? .on : .off) { navigation.side = one }
        }
    }
}

/// Where the order's word is, for its choices to open under.
private struct TVOrderPlace: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

/// The order's five choices, in the phone's words, under its word: the one that is on white over the lit line, the rest
/// quiet. Select chooses and closes, Back closes, and so does the remote going up to the word again, or on to the bar. Never
/// by reading that the remote is on none of them: nothing of Apple's says it isn't so for a moment, between two or at first.
private struct TVOrder: View {
    let chosen: AlbumSort
    let choose: (AlbumSort) -> Void
    let back: () -> Void

    @FocusState private var on: AlbumSort?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(AlbumSort.allCases, id: \.self) { (sort: AlbumSort) in
                Button { choose(sort) } label: { TVChoiceFace(words: sort.label.titled, on: sort == chosen) }
                    .buttonStyle(TVPlainStyle())
                    .focused($on, equals: sort)
                    .accessibilityAddTraits(sort == chosen ? .isSelected : [])
            }
        }
        .frame(width: TVLook.choices)
        .background { Rectangle().fill(DWPalette.panel).shadow(color: DWPalette.page.opacity(0.6), radius: 18, y: 16) }
        .overlay { Rectangle().strokeBorder(DWPalette.line, lineWidth: 1) }
        .focusSection()
        .onExitCommand(perform: back)
        .task { on = chosen }
    }
}

private struct TVChoiceFace: View {
    let words: String
    let on: Bool
    @Environment(\.isFocused) private var focused

    var body: some View {
        TVRow {
            Text(words)
                .font(TVType.text(.body, on ? .semibold : .regular))
                .foregroundStyle(on || focused ? DWPalette.text : DWPalette.t2)
                .lineLimit(1)
                .frame(maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    if on { Rectangle().fill(DWPalette.acc).frame(height: TVLook.lit) }
                }
        }
        .frame(height: TVLook.row)
    }
}
