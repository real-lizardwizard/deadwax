import DeadwaxCore
import SwiftUI

/// Artists (T1, tvArtists.dc.html): the phone's Artists page as one grid six across, each artist's picture round over their
/// name and how many albums - your artists, or with All everyone in the collection (ArtistsModel, the phone's, unchanged).
/// By name: the phone's other order isn't offered, as none is drawn.
struct TVArtists: View {
    @Environment(ServerModel.self) private var server
    @Environment(ArtistsModel.self) private var artists
    @Environment(LibraryModel.self) private var library
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(\.scenePhase) private var scenePhase
    /// By whether it is Your artists.
    @State private var held = TVHeld<Bool>()

    /// Whose list, whether deadwax can be reached, and - for Your artists, made of your albums - which ask of those.
    private struct Look: Hashable {
        let yours: Bool
        let online: Bool
        let generation: Int
    }

    var body: some View {
        let shown = TVShown(server: server, library: library, navigation: navigation, reachability: reachability)
        let yours = server.access.hasLibrary && shown.scope == .yours
        let drawn = yours ? artists.drawnYours(library.shelves[.yours], typed: "") : artists.drawnAll(typed: "")
        let failure = self.failure(yours: yours) ?? held.why[yours]
        let none = drawn?.artists.isEmpty == true
        VStack(alignment: .leading, spacing: 0) {
            line(drawn, side: shown.side)
                .zIndex(1)
            // one block for every reason to ask again, so Try Again is the same button as one gives way to another
            if failure != nil || none {
                TVSaid {
                    if drawn != nil, failure != nil { Text(LibraryWords.couldntRefresh) }
                    if none { Text(yours ? ArtistWords.noArtistsOfYours : ArtistWords.noArtists) }
                    if let failure {
                        TVProblem(line: ErrorWords.of(failure, admin: server.access.seesDetail, service: .music, retry: true))
                    }
                    HStack(spacing: TVLook.lineGap) {
                        TVWord(words: LibraryWords.tryAgain.titled) { Task { await ask(yours: yours, now: true) } }
                        if failure != nil { TVWord(words: UnreachedLines.changeAddress.titled) { server.changeAddress() } }
                    }
                    .padding(.leading, -TVLook.wordSide)
                }
            }
            if let drawn, !none {
                grid(drawn.groups.flatMap(\.artists))
                    .id(yours)
            } else if drawn == nil, failure == nil {
                TVWaiting()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: Look(yours: yours, online: reachability.online, generation: yours ? library.generations[.yours] ?? 0 : 0)) {
            await ask(yours: yours)
        }
        // as the phone's page: shown again, or the app in front again, a list over a minute old is asked for again
        .onAppear { if yours { library.refreshIfOld(.yours) } }
        .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await ask(yours: yours) } } }
    }

    private func failure(yours: Bool) -> (any Error)? {
        ArtistsWaiting.failure(artists: artists.failure, yourAlbums: library.failures[.yours], yours: yours)
    }

    /// The artists, and for Your artists your albums, made of both: where they are old - or `now`, whatever their age. Out of
    /// reach too, so the page says why it has none.
    private func ask(yours: Bool, now: Bool = false) async {
        await held.through(yours, why: failure(yours: yours)) {
            async let albums: Void = !yours ? () : now ? library.refresh(.yours) : library.load(.yours)
            if now {
                await artists.ask()
            } else {
                await artists.askIfOld(writes: KeptAlbumAnswers.stamp(server: server, navigation: navigation, library: library).writes)
            }
            await albums
        }
    }

    /// How many, and Yours | All with a library of your own. The two words are at the right, and nothing is at the left: a
    /// press down from the tabs goes past them to the grid. Under six artists there may be none below the words to go up to
    /// them from, so then the whole line leads to them.
    private func line(_ drawn: DrawnArtists?, side: LibrarySide?) -> some View {
        let short = (drawn?.artists.count ?? 0) < TVLook.across
        return HStack(spacing: TVLook.lineGap) {
            if let side { TVSides(side: side) }
        }
        .frame(maxWidth: short ? .infinity : nil, maxHeight: .infinity, alignment: .trailing)
        .focusSection()
        .frame(maxWidth: .infinity, alignment: .trailing)
        .overlay(alignment: .leading) {
            if let count = drawn?.view.countText { Text(count) }
        }
        .font(TVType.text(.line))
        .foregroundStyle(DWPalette.t2)
        .padding(.horizontal, TVLook.side)
        .frame(height: TVLook.line)
    }

    private func grid(_ artists: [Artist]) -> some View {
        TVGrid {
            ForEach(artists) { (artist: Artist) in
                Button { navigation.open(.artist(ArtistRoute(artist))) } label: {
                    TVTile(title: artist.name ?? "", line: ArtistWords.albumCountLine(artist.albumCount, place: ""),
                           cover: artist.coverArt, side: TVLook.tile, round: true)
                }
                .buttonStyle(TVPlainStyle())
            }
        }
    }
}
