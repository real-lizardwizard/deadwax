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
    /// Why a list couldn't be had, still drawn while Try Again asks: gone at the press, its button would go from under the
    /// remote.
    @State private var retried: [AlbumScope: APIFailure] = [:]

    /// Which list is wanted, and which ask of it.
    private struct Look: Hashable {
        let scope: AlbumScope
        let generation: Int
    }

    /// Which grid is drawn: another starts at its top.
    private struct Drawn: Hashable {
        let scope: AlbumScope
        let sort: AlbumSort
    }

    var body: some View {
        let sides = LibraryPages.sides(personal: server.access.hasLibrary, scope: library.scope, online: reachability.online,
                                       chosen: navigation.side)
        let side = LibraryPages.side(navigation.side, sides: sides)
        let scope = side == .all ? side.scope : library.scope
        let drawn = library.drawn(scope, typed: "")
        VStack(alignment: .leading, spacing: 0) {
            line(drawn, side: sides ? side : nil)
                .zIndex(1)
            list(drawn, scope: scope)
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
        .task(id: Look(scope: scope, generation: library.generations[scope] ?? 0)) { await library.load(scope) }
        // as the phone's does as it comes into view: a list over a minute old is asked for again
        .onAppear { library.refreshIfOld(scope) }
        .onChange(of: scope) { _, now in library.refreshIfOld(now) }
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
            if let side {
                ForEach(LibrarySide.allCases, id: \.self) { (one: LibrarySide) in
                    TVWord(words: one.title, kind: one == side ? .on : .off) { navigation.side = one }
                }
                .disabled(navigation.ordering)
            }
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

    // MARK: the grid, or why there is none

    @ViewBuilder private func list(_ drawn: DrawnShelf?, scope: AlbumScope) -> some View {
        let failure = library.failures[scope] ?? retried[scope]
        switch AlbumListBody.of(scope, list: drawn?.albums, failed: failure != nil, found: drawn?.albums.count ?? 0, typed: "") {
        case .loading:
            TVWaiting()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            if let failure { TVSaid { again(failure, scope: scope) } }
        case .emptyLibrary:
            TVSaid {
                Text(LibraryWords.emptyLibrary)
                tryAgain(scope)
            }
        case .noAlbums, .noMatch:
            TVSaid {
                Text(LibraryWords.noAlbums)
                tryAgain(scope)
            }
        case .albums:
            if let failure {
                TVSaid {
                    Text(LibraryWords.couldntRefresh)
                    again(failure, scope: scope)
                }
            }
            if drawn?.truncated == true { TVSaid { Text(LibraryWords.truncated) } }
            grid(drawn?.groups.flatMap(\.albums) ?? [])
                .id(Drawn(scope: scope, sort: library.sort))
        }
    }

    /// By each album's own id, its groups left out: a group is known by its place, so a new one ahead of the rest would make
    /// every tile after it anew - the one under the remote too.
    private func grid(_ albums: [IndexAlbum]) -> some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(TVLook.tile), spacing: TVLook.gridGap, alignment: .top),
                                     count: TVLook.across),
                      alignment: .leading, spacing: TVLook.gridRow) {
                ForEach(albums) { (album: IndexAlbum) in
                    Button { navigation.open(.album(AlbumRoute(album))) } label: {
                        TVAlbumTile(title: album.name ?? "", line: album.artist ?? "", cover: album.coverArt, side: TVLook.tile)
                    }
                    .buttonStyle(TVPlainStyle())
                }
            }
            .padding(.horizontal, TVLook.side)
        }
        // room for the first row's outline and ring, which the scroll view would cut off: most of it taken from what the line
        // has spare under its words, so the grid is 4 points lower than drawn
        .contentMargins(.top, TVLook.tileRing, for: .scrollContent)
        .padding(.top, -(TVLook.line - TVLook.word) / 2)
        .contentMargins(.bottom, TVLook.foot, for: .scrollContent)
        .focusSection()
    }

    /// A list that couldn't be asked for: why, Try Again, and Change Address beside it - after the first sign-in the app
    /// opens from the /me it kept, so an address that moved shows here and never on the can't-reach screen.
    @ViewBuilder private func again(_ failure: APIFailure, scope: AlbumScope) -> some View {
        TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music, retry: true))
        HStack(spacing: TVLook.lineGap) {
            tryAgain(scope)
            TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() }
        }
        .padding(.leading, -TVLook.wordSide)
    }

    private func tryAgain(_ scope: AlbumScope) -> some View {
        TVWord(words: LibraryWords.tryAgain.titled) {
            retried[scope] = library.failures[scope]
            Task {
                await library.refresh(scope)
                retried[scope] = nil
            }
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
