import DeadwaxCore
import SwiftUI

/// The Apple TV's frame (T1, tvAlbums.dc.html): the bar across the top - deadwax, the tabs there are, the song playing -
/// over the tab that is on, and pages of their own over both, with no bar.
///
/// The remote's Back: a page goes, and the system puts the remote back where it was; in a tab, it goes to the bar; from
/// the bar nothing here takes it, so it leaves the app, as tvOS has it.
struct TVFrame: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(TVHomeModel.self) private var home
    @FocusState private var bar: TVStop?

    var body: some View {
        @Bindable var navigation = navigation
        NavigationStack(path: $navigation.pages) {
            VStack(spacing: 0) {
                TVBar(stop: $bar)
                tab
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .onExitCommand {
                        // on the order's own word with its choices open, Back closes them, as it does on one of them
                        if navigation.ordering { navigation.ordering = false } else { bar = .tab(navigation.tab) }
                    }
            }
            .onChange(of: bar) { _, now in
                guard now != nil else { return }
                navigation.ordering = false
                navigation.signingOut = false
                // out of Home's rows and Playlists' tiles, which may change now
                home.held = nil
                navigation.heldPlaylists = nil
            }
            .tvPage()
            .navigationDestination(for: AppRoute.self) { (route: AppRoute) in
                // a page of its own for each: one put in another's place (openFromShelf) starts anew
                page(route).tvPage().id(route)
            }
        }
    }

    @ViewBuilder private var tab: some View {
        switch navigation.tab {
        case .home: TVHome()
        case .albums: TVAlbums()
        case .artists: TVArtists()
        case .playlists: TVPlaylists()
        case .search: TVSearch()
        case .settings: TVSettings()
        }
    }

    @ViewBuilder private func page(_ route: AppRoute) -> some View {
        switch route {
        case .album(let album): TVAlbumPage(route: album)
        case .artist(let artist): TVArtistPage(route: artist)
        case .playlist(let playlist): TVPlaylistPage(route: playlist)
        case .newPlaylist(let making): TVNewPlaylistPage(making: making)
        case .playing: TVNowPlaying()
        case .mbArtist, .group: EmptyView()
        }
    }
}

/// A stop on the bar.
enum TVStop: Hashable {
    case tab(AppTab)
    case playing
}

/// The bar (`.t-top`). A tab is chosen by Select, not by the remote passing over it: a press up from a grid lands on
/// whichever word is nearest, and that mustn't change the page.
struct TVBar: View {
    let stop: FocusState<TVStop?>.Binding

    @Environment(AppNavigation.self) private var navigation
    @Environment(PlayerModel.self) private var player

    var body: some View {
        HStack(spacing: 0) {
            Text(TVWords.brand)
                .font(TVType.text(.brand, .bold))
                .foregroundStyle(DWPalette.text)
                .fixedSize()
                .padding(.trailing, TVLook.brandGap)
                .accessibilityHidden(true)
            ForEach(AppTab.allCases, id: \.self) { (tab: AppTab) in
                let on = navigation.tab == tab
                Button { navigation.tab = tab } label: { TVTabFace(words: tab.title, on: on) }
                    .buttonStyle(TVPlainStyle())
                    .focused(stop, equals: .tab(tab))
                    .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: TVLook.brandGap)
            playing
        }
        .padding(.horizontal, TVLook.side)
        .padding(.bottom, TVLook.barFoot)
        .frame(height: TVLook.bar, alignment: .bottom)
        .overlay(alignment: .bottom) { Rectangle().fill(DWPalette.stripRule).frame(height: 1) }
        .focusSection()
    }

    /// The song playing, one stop: Select opens its page. A play that failed is said in place of the artist - with no song
    /// to say it over (an engine that couldn't be made keeps no queue), alone. Nothing to say, nothing here.
    @ViewBuilder private var playing: some View {
        let track = player.current?.track
        let said = player.notice ?? player.errorLine
        if track != nil || said != nil {
            Button { navigation.open(.playing) } label: {
                TVNowFace(cover: track?.coverArt, title: track?.title ?? said ?? "",
                          line: track.flatMap { PlayerWords.secondLine(error: said, artist: $0.artist) })
            }
            .buttonStyle(TVPlainStyle())
            .focused(stop, equals: .playing)
            .frame(maxWidth: TVLook.nowWidth, alignment: .trailing)
        }
    }
}

private struct TVTabFace: View {
    let words: String
    let on: Bool
    @Environment(\.isFocused) private var focused

    var body: some View {
        Text(words)
            .font(TVType.text(.body, on ? .semibold : .medium))
            .foregroundStyle(on || focused ? DWPalette.text : DWPalette.t2)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, TVLook.tabSide)
            .frame(height: TVLook.tab)
            .overlay(alignment: .bottom) {
                // on the bar's own foot, over its hairline
                if on {
                    Rectangle().fill(DWPalette.acc)
                        .frame(height: TVLook.lit)
                        .padding(.horizontal, TVLook.tabSide)
                        .offset(y: TVLook.barFoot)
                }
            }
            .tvFocus(.box)
    }
}

private struct TVNowFace: View {
    let cover: String?
    let title: String
    let line: String?

    var body: some View {
        HStack(spacing: TVLook.nowGap) {
            TVCover(id: cover, side: TVLook.nowCover, pixels: CoverSize.row)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(TVType.text(.line, .semibold))
                    .foregroundStyle(DWPalette.text)
                if let line {
                    Text(line)
                        .font(TVType.text(.small))
                        .foregroundStyle(DWPalette.t2)
                }
            }
            .lineLimit(1)
        }
        .padding(.trailing, TVLook.nowEnd)
        .tvFocus(.box)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PlayerWords.miniPlayerLabel(title: title, line: line))
    }
}
