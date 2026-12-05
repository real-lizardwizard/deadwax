import DeadwaxCore
import SwiftUI
import UIKit

// (U7a - notes/ios.md "U7a: every cover on the Mac opens full size (3 Dec)"; James: "Click the cover") A click on any
// album's cover on the Mac opens it full size in the one viewer (CoverViewer), over the window it is in - through
// Platform's Mac half, so the phone is untouched. Only a cover shown opens (ShownCover, CoverZoom.opens): an empty face,
// or one still loading, keeps the click it had. The rest of a tile or row keeps its click: a row's words select it; a
// tile's name selects it in the Albums and Artists Grids, a double-click there opening it (U6b, MacTileWords), and opens
// it elsewhere (the Library's Downloaded, Similar Artists). (U7a-3 - James: "Yes, artists too") An artist's picture the
// same way, round, named as theirs ("Picture of Portishead").

/// The window's presenter (Platform's `coverPresenter()`): one CoverViewer, `.macSheet()` at its root, for every cover
/// in the window - the main window's (RootView), or a sheet's own (Album Info, Compare covers, a file's every tag),
/// whose cover opens over the sheet's window and never closes it (App Design's answers 3 and 4).
struct CoverPresenting: ViewModifier {
    @State private var presenter = CoverPresenter()

    func body(content: Content) -> some View {
        @Bindable var presenter = self.presenter
        content
            .environment(\.showCover, presenter)
            .coverViewer($presenter.viewing, onDismiss: {})
    }
}

/// A cover opened: the picture drawn where it was clicked handed on, if it opens (CoverZoom.opens, `kept` false - a face
/// that shows nothing keeps its own click).
enum CoverOpening {
    @MainActor static func open(_ presenter: CoverPresenter?, _ source: CoverSource, album: String, artist: String,
                                shown: UIImage?) {
        guard let presenter, CoverZoom.opens(source, shown: shown != nil, kept: false) else { return }
        presenter.show(ViewedCover(source: source, album: album, artist: artist, drawn: shown))
    }
}

/// A cover's own click (Platform's `opensFullSize` and `coverClick`): the plain click, taken for itself while the cover
/// shows a picture - so the row under it neither selects nor opens on it (a child's tap beats its row's) - and while it
/// doesn't, given back (its mask the subviews': the row's click is the row's again). The pointer's tooltip says it.
/// `spoken`: a cover standing alone is VoiceOver's button, "Cover of Dummy - show full screen"; nil inside a row, which
/// is one element - its cover is that element's action instead (FullSizeAction, App Design's answer 7). (U7a-3) An
/// artist's picture takes its click only on its circle: beside it, in the square's corners, is the row's.
struct FullSizeClick: ViewModifier {
    let source: CoverSource
    let album: String
    let artist: String
    let spoken: String?

    @Environment(\.showCover) private var showCover
    @State private var shown: UIImage?

    func body(content: Content) -> some View {
        let opens = showCover != nil && CoverZoom.opens(source, shown: shown != nil, kept: false)
        let clicked = content
            .onPreferenceChange(ShownCover.self) { (now: UIImage?) -> Void in shown = now }
            .contentShape(source.isArtist ? AnyShape(Circle()) : AnyShape(Rectangle()))
            .gesture(TapGesture().onEnded { open() }, including: opens ? .all : .subviews)
            .help(opens ? CoverViewerWords.help(for: source) : "")
        if let spoken {
            clicked
                .transformPreference(ShownCover.self) { (value: inout UIImage?) -> Void in value = nil }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { open() }
                .accessibilityHidden(!opens)
        } else {
            clicked
        }
    }

    private func open() {
        CoverOpening.open(showCover, source, album: album, artist: artist, shown: shown)
    }
}

/// A row's VoiceOver action for its cover (Platform's `coverAction`), on the row's own element (App Design's answer 7):
/// "Show Cover Full Screen" - (U7a-3) an artist's "Show Picture Full Screen" - offered while the cover shows a picture.
/// Read from the cover's ShownCover, which stops here. (U7a's review) `button`: a whole row that is its picture's
/// (Platform's `rowOpensFullSize`) is a button too, only while it opens - its element and label its own, never hidden.
struct FullSizeAction: ViewModifier {
    let source: CoverSource
    let album: String
    let artist: String
    var button = false

    @Environment(\.showCover) private var showCover
    @State private var shown: UIImage?

    func body(content: Content) -> some View {
        let opens = showCover != nil && CoverZoom.opens(source, shown: shown != nil, kept: false)
        content
            .onPreferenceChange(ShownCover.self) { (now: UIImage?) -> Void in shown = now }
            .transformPreference(ShownCover.self) { (value: inout UIImage?) -> Void in value = nil }
            .accessibilityAddTraits(button && opens ? .isButton : [])
            .accessibilityActions {
                if opens {
                    Button(CoverViewerWords.action(for: source)) {
                        CoverOpening.open(showCover, source, album: album, artist: artist, shown: shown)
                    }
                }
            }
    }
}

/// A row that is one button with its cover at its leading edge, `side` square and centred down it (Platform's
/// `leadingCoverClick` - the Library's rows, an artist's Top Songs, All Songs; and the side panel's Queue, `inset` its
/// padding in from the edge): the cover's click laid over the button rather than inside it, so a row dimmed and
/// disabled - deadwax out of reach, the album not on this Mac - still opens its cover shown (App Design's answer 8:
/// looking isn't playing). Taking no click while the cover shows none; hidden from VoiceOver (the row's element has the
/// action, `coverAction`).
struct MacLeadingCover: ViewModifier {
    let source: CoverSource
    let album: String
    let artist: String
    let side: CGFloat
    /// How far in from the row's leading edge the cover sits: its padding (0 for a cover at the edge).
    var inset: CGFloat = 0

    @Environment(\.showCover) private var showCover
    @State private var shown: UIImage?

    func body(content: Content) -> some View {
        let opens = showCover != nil && CoverZoom.opens(source, shown: shown != nil, kept: false)
        content
            .onPreferenceChange(ShownCover.self) { (now: UIImage?) -> Void in shown = now }
            .overlay(alignment: .leading) {
                Color.clear
                    .frame(width: side, height: side)
                    .contentShape(Rectangle())
                    .onTapGesture { CoverOpening.open(showCover, source, album: album, artist: artist, shown: shown) }
                    .help(CoverViewerWords.help(for: source))
                    .allowsHitTesting(opens)
                    .accessibilityHidden(true)
                    .padding(.leading, inset)
            }
    }
}

/// A Grid tile's cover (Platform's `tileCoverOpens` - LibraryTile, wherever the Mac draws one): its click laid over the
/// tile's square cover at its top, outside the tile's button - so a dimmed tile's cover shown still opens (answer 8) -
/// and inside its right-click (the menu stays on the whole tile, U3a). Left open where the play button sits
/// (TileCoverHit), so the ▶ keeps its click and plays; the name and artist lines under the cover are the tile's - in
/// the Albums Grid a click selects it and a double-click opens the album (U6b, MacTileWords), in the Library's
/// Downloaded a click opens it. VoiceOver's button of its own, "Cover of Dummy - show full screen", beside the tile's,
/// whose label and actions are as they were. Taking no click, and no stop, while the cover shows no picture: an empty
/// face's click is the tile's (in the Albums Grid it selects the tile, since U6b).
struct MacTileCover: ViewModifier {
    let source: CoverSource
    let album: String
    let artist: String

    @Environment(\.showCover) private var showCover
    @State private var shown: UIImage?

    func body(content: Content) -> some View {
        let opens = showCover != nil && CoverZoom.opens(source, shown: shown != nil, kept: false)
        content
            .onPreferenceChange(ShownCover.self) { (now: UIImage?) -> Void in shown = now }
            .transformPreference(ShownCover.self) { (value: inout UIImage?) -> Void in value = nil }
            .overlay(alignment: .top) {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .contentShape(TileCoverHit(), eoFill: true)
                    .onTapGesture { open() }
                    .help(CoverViewerWords.help(for: source))
                    .allowsHitTesting(opens)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(CoverViewerWords.open(source, album: album, artist: artist))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open() }
                    .accessibilityHidden(!opens)
            }
    }

    private func open() {
        CoverOpening.open(showCover, source, album: album, artist: artist, shown: shown)
    }
}

/// (U7a-3 - James, 3 Dec: "Yes, artists too") An artist's tile (Platform's `artistTileOpens` - the Artists page's Grid,
/// Similar Artists): their round picture's click laid over the tile's top, `side` across and centred as the tile draws
/// it, outside the tile's button - so their name and line under it are the tile's (Similar Artists: a click opens the
/// artist; the Artists Grid: a click selects them and a double-click on the name opens them, U6b's MacTileWords), and
/// a dimmed tile's picture shown still opens - and inside the tile's right-click (Pin or Unpin stays on the whole
/// tile). Only the circle: a click beside it is the tile's. VoiceOver's button of its own, "Picture of Portishead - show
/// full screen", beside the tile's, whose label is as it was. Taking no click, and no stop, while the picture shows
/// none: the person mark, or a picture still loading, is the tile's click (Similar Artists opens the artist; the
/// Artists Grid selects them).
struct MacArtistTile: ViewModifier {
    let source: CoverSource
    let artist: String
    let side: CGFloat

    @Environment(\.showCover) private var showCover
    @State private var shown: UIImage?

    func body(content: Content) -> some View {
        let opens = showCover != nil && CoverZoom.opens(source, shown: shown != nil, kept: false)
        content
            .onPreferenceChange(ShownCover.self) { (now: UIImage?) -> Void in shown = now }
            .transformPreference(ShownCover.self) { (value: inout UIImage?) -> Void in value = nil }
            .overlay(alignment: .top) {
                Color.clear
                    .frame(width: side, height: side)
                    .contentShape(Circle())
                    .onTapGesture { open() }
                    .help(CoverViewerWords.help(for: source))
                    .allowsHitTesting(opens)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(CoverViewerWords.open(source, album: "", artist: artist))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open() }
                    .accessibilityHidden(!opens)
            }
    }

    private func open() {
        CoverOpening.open(showCover, source, album: "", artist: artist, shown: shown)
    }
}

/// The tile's cover less its play button's square (MacCoverPlay: MacLook.coverPlaySize wide, MacLook.coverPlayInset in
/// from the cover's left and bottom edges), filled even-odd: a click on the ▶ reaches the ▶.
struct TileCoverHit: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = CGFloat(MacLook.coverPlayInset)
        let side = CGFloat(MacLook.coverPlaySize)
        var path = Path(rect)
        path.addRect(CGRect(x: rect.minX + inset, y: rect.maxY - inset - side, width: side, height: side))
        return path
    }
}
