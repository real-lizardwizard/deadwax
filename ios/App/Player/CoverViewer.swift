import DeadwaxCore
import ImageIO
import SwiftUI
import UIKit

extension View {
    /// Now Playing's cover, opening the cover viewer at a tap (notes/ios.md "The cover, full screen") - the tap and
    /// VoiceOver's button, nothing more: the cover is put into `viewing`, Now Playing's own, which it presents from its
    /// root (`coverViewer`), so the viewer outlives this cover - Lyrics taking its place as the next song comes, or as
    /// deadwax comes back - until it is closed. Only a tap: the cover's room holds Now Playing's grip as a high-priority
    /// drag, so a drag is the grip's from its first dragStartDistance and the tap fires at lift only when none began.
    /// Only a cover shown opens - drawn by Now Playing, or kept - never the grey square of one loading or that failed
    /// (CoverZoom.opens). For VoiceOver the cover is a button, "Cover of Dummy - show full screen".
    func opensCoverFullScreen(_ track: QueueTrack, into viewing: Binding<ViewedCover?>) -> some View {
        modifier(CoverOpens(track: track, viewing: viewing))
    }

    /// The cover viewer, over Now Playing while `viewing` holds a cover - put on Now Playing's root, beside its sheets,
    /// never on the cover; `onDismiss` once it is gone (the EQ sheet a shared file waited for).
    func coverViewer(_ viewing: Binding<ViewedCover?>, onDismiss: @escaping () -> Void) -> some View {
        appCover(item: viewing, onDismiss: onDismiss) { (cover: ViewedCover) in
            // (U7a-1b) one viewer per cover: another cover is another view, so this one's asks are called off with it
            CoverViewer(cover: cover) { CoverViewing.put(nil, into: viewing) }
                .id(cover.id)
                .macSheet()
        }
    }
}

/// The cover viewer's one opening: the cover shown, from the song it was tapped on. Held at Now Playing's root, so
/// neither a song change nor Lyrics taking the cover's place changes it or closes it.
///
/// (U7a) On the Mac any picture (CoverSource): the cover clicked - a library album's by Navidrome's id, as Now Playing's
/// and the player bar's are, the folder's own picture, the Archive's front, CD art, a picture inside a track - with the
/// picture drawn where it was clicked, to show at once.
struct ViewedCover: Identifiable, Equatable {
    let id = UUID()
    /// Where the picture is whole.
    let source: CoverSource
    let album: String
    let artist: String
    /// (U7a) The picture drawn where it was clicked - nil from Now Playing and the player bar, which show the largest the
    /// cover cache holds.
    let drawn: UIImage?

    /// Now Playing's and the player bar's: a library album's cover, by Navidrome's id.
    init(coverID: String, album: String, artist: String) {
        self.init(source: .navidrome(coverID), album: album, artist: artist, drawn: nil)
    }

    init(source: CoverSource, album: String, artist: String, drawn: UIImage?) {
        self.source = source
        self.album = album
        self.artist = artist
        self.drawn = drawn
    }

    /// Navidrome's cover id - "" for any other picture.
    var coverID: String {
        if case .navidrome(let id) = source { return id }
        return ""
    }

    /// A library album's cover, asked of Navidrome as before.
    var navidrome: Bool {
        if case .navidrome = source { return true }
        return false
    }
}

/// The viewer put up or taken down with no slide: it fades itself in and out.
enum CoverViewing {
    @MainActor static func put(_ cover: ViewedCover?, into viewing: Binding<ViewedCover?>) {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { viewing.wrappedValue = cover }
    }
}

private struct CoverOpens: ViewModifier {
    let track: QueueTrack
    @Binding var viewing: ViewedCover?
    @Environment(ServerModel.self) private var server

    func body(content: Content) -> some View {
        content
            .contentShape(Corners.artShape)
            .onTapGesture { open(saying: false) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CoverViewerWords.open(album: track.album))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(saying: true) }
            .accessibilityHidden(track.coverArt?.isEmpty ?? true)
    }

    /// The viewer, on this cover - if a picture of it is shown (CoverZoom.opens); VoiceOver hears why not.
    private func open(saying: Bool) {
        guard viewing == nil else { return }
        let id = track.coverArt ?? ""
        let drawn = server.client.map { CoverViewer.drawn(client: $0, coverID: id) != nil } ?? false
        let kept = !id.isEmpty && KeptCovers.shared.url(for: id) != nil
        guard CoverZoom.opens(coverID: id, drawn: drawn, kept: kept) else {
            if saying { UIAccessibility.post(notification: .announcement, argument: CoverViewerWords.notYet) }
            return
        }
        CoverViewing.put(ViewedCover(coverID: id, album: track.album, artist: track.artist), into: $viewing)
    }
}

/// The cover, full screen: fitted on the page's black, the status bar hidden; pinch or double-tap to zoom, a drag to
/// pan while zoomed, and closed by a drag down at rest, the close button, or VoiceOver's escape (CoverZoomer has the
/// gestures). It shows the cover Now Playing has drawn at once - the largest the cover cache holds, else the one kept
/// with a downloaded album - and the full size, asked of deadwax with no size, over it as it lands. A full size past
/// CoverZoom.fullMostBytes (30 MB) is called off as it arrives, and the cover drawn stays.
///
/// (U7a) On the Mac, any picture: one that isn't Navidrome's shows the picture drawn where it was clicked, then its full
/// size from its own route (DeadwaxClient.fullPicture), capped and decoded as Navidrome's is. And the size line at the
/// bottom, on the black: the file's own pixels ("3000 × 3000", " · Preview" by Core's rule) - nothing while it is asked,
/// the cover drawn's (a preview) if it never came. (23 Dec - James: "the iOS app never shows me the resolution of the
/// cover art") Both devices': the phone's Now Playing viewer had the file and never said it.
///
/// (U7a-1b) The Archive's front: its 1200 at once ("1200 × 1200 · Preview"), then its original as it was uploaded, put
/// over it as it lands - asked once, waited for CoverZoom.archiveOriginalWait, and called off as the viewer closes.
struct CoverViewer: View {
    let cover: ViewedCover
    let done: () -> Void

    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @State private var drawn: UIImage?
    @State private var full: UIImage?
    /// The full size's ask has ended (it came, or it couldn't): with nothing drawn, the empty square.
    @State private var asked = false
    /// (U7a) The full size's file's own pixels, read from its header (turned the way it says): the size line's.
    @State private var filePixels: CGSize?
    /// (U7a-1b) What that file is: one deadwax sent whole, or the Archive's 1200 standing in for its original.
    @State private var fileShown = CoverShown.file
    /// (U7a-1b) The Archive's original while it is asked - called off as the viewer closes, which is what stops
    /// deadwax's fetch (it looks for a client gone about once a second).
    @State private var originalAsk: Task<Data?, Never>?
    /// How far down a finger holds the cover.
    @State private var dragged: CGFloat = 0
    /// In: faded in once it opens, out as it closes.
    @State private var shown = false
    @State private var closing = false

    private static let fade = Animation.easeOut(duration: 0.2)

    /// The full size once it is in (and isn't smaller - or (U7a's review) what was drawn is longer than the decode's
    /// cap, a picture a row decoded whole), else what was drawn.
    private var image: UIImage? {
        guard let full else { return drawn }
        guard let drawn else { return full }
        return CoverZoom.showsFull(drawnPixels: Self.pixels(drawn), drawnLongest: Self.longest(drawn),
                                   fullPixels: Self.pixels(full)) ? full : drawn
    }

    var body: some View {
        let ground = shown ? CoverZoom.groundOpacity(dragged: Double(dragged)) : 0
        let line = sizeLine
        ZStack {
            Palette.page
                .opacity(ground)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            CoverZoomer(image: image, label: CoverViewerWords.image(cover.source, album: cover.album, artist: cover.artist),
                        size: line, source: cover.source, onDrag: held, onClose: close)
                .ignoresSafeArea()
                .opacity(shown ? 1 : 0)
            if image == nil {
                placeholder
                    .opacity(shown ? 1 : 0)
                    .offset(y: dragged)
                    .allowsHitTesting(false)
            }
            CoverCloseButton(action: close)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .opacity(shown ? ground : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.horizontal, 12)
            // (U7a) the size line, under the ✕'s opacity - (23 Dec) on both devices
            if let line {
                CoverSizeLine(words: line)
                    .opacity(shown ? ground : 0)
            }
        }
        .statusBarHidden(true)
        .presentationBackground(.clear)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .onAppear {
            drawn = drawnCover()
            withAnimation(Self.fade) { shown = true }
        }
        .task { await load() }
    }

    /// While nothing is drawn: the spinner, then the empty square if nothing came. Under the cover's fade and following
    /// a drag down, it takes no touch - every one goes to the zoom beneath, so a drag down on it still closes - and the
    /// square is no element of its own: the zoom beneath is the cover, named for it, already.
    @ViewBuilder private var placeholder: some View {
        if asked {
            Corners.artShape
                .fill(Palette.coverEmpty)
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, 8)
                .accessibilityHidden(true)
        } else {
            ProgressView()
                .controlSize(.large)
                .accessibilityLabel(LibraryWords.loading)
        }
    }

    /// (U7a) The size line (App Design's answer 6; both devices' since 23 Dec): nothing while the full size is asked; then
    /// the file's own pixels, " · Preview" when it may not be the original (CoverZoom.preview) - or, with no file come
    /// (deadwax out of reach, or one past 30 MB), the cover drawn's, which is a preview. (U7a-1b) The Archive's 1200 says
    /// its size with " · Preview" as soon as it stands in, while its original is asked, and keeps it if that doesn't come.
    private var sizeLine: String? {
        guard asked else { return nil }
        if let filePixels {
            let width = Int(filePixels.width), height = Int(filePixels.height)
            return CoverViewerWords.size(width: width, height: height,
                                         preview: CoverZoom.preview(fileShown, width: width, height: height))
        }
        guard let drawn else { return nil }
        let width = Int((drawn.size.width * drawn.scale).rounded()), height = Int((drawn.size.height * drawn.scale).rounded())
        guard width > 0, height > 0 else { return nil }
        return CoverViewerWords.size(width: width, height: height,
                                     preview: CoverZoom.preview(.drawn, width: width, height: height))
    }

    /// A finger holding the cover down - followed as it goes, eased back as it springs back.
    private func held(_ down: CGFloat, settling: Bool) {
        if settling {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { dragged = down }
        } else {
            dragged = down
        }
    }

    /// Faded out, then gone.
    private func close() {
        guard !closing else { return }
        closing = true
        // (U7a-1b) the Archive's original no longer waited for: deadwax stops fetching it
        originalAsk?.cancel()
        withAnimation(Self.fade) {
            shown = false
        } completion: {
            done()
        }
    }

    // MARK: the pictures

    /// What Now Playing has drawn: the largest size of this cover the cover cache holds. (U7a) Any other picture: the
    /// one drawn where it was clicked - and a Navidrome cover's, should the cache hold none.
    private func drawnCover() -> UIImage? {
        guard cover.navidrome, let client = server.client else { return cover.drawn }
        return Self.drawn(client: client, coverID: cover.coverID) ?? cover.drawn
    }

    /// The largest size of a cover the cover cache holds - Now Playing's 1024 first - or nil, drawn nowhere.
    @MainActor static func drawn(client: DeadwaxClient, coverID: String) -> UIImage? {
        for size in CoverSize.steps.reversed() {
            if let image = CoverCache.shared.cached(client: client, id: coverID, size: size) { return image }
        }
        return nil
    }

    /// Nothing drawn: the cover kept with a downloaded album, from the phone. Then the full size, while deadwax can be
    /// reached - the last one kept, or asked for.
    private func load() async {
        defer { asked = true }
        if drawn == nil { drawn = drawnCover() }
        if drawn == nil, cover.navidrome, let kept = KeptCovers.shared.url(for: cover.coverID) {
            drawn = await Task.detached(priority: .userInitiated) { CoverCache.thumbnail(kept, size: CoverSize.hero) }.value
        }
        guard reachability.online, let client = server.client else { return }
        let key = FullCovers.key(client, cover.source)
        if let kept = FullCovers.shared.bytes(for: key) {
            await show(kept, as: .file)
            return
        }
        var bytes: Data?
        var front: ArchiveCoverID?
        if cover.navidrome {
            bytes = try? await client.fullCover(coverID: cover.coverID)
        } else {
            // (U7a) any other picture: its own route, read no further than 30 MB as Navidrome's is
            let picture = try? await client.fullPicture(cover.source)
            bytes = picture?.bytes
            front = picture?.front
        }
        guard !Task.isCancelled, let bytes else { return }
        guard let front else {
            FullCovers.shared.keep(bytes, for: key)
            await show(bytes, as: .file)
            return
        }
        // (U7a-1b) the Archive's: its 1200 at once, standing in - then, when that may be the original made smaller, the
        // original asked of the front that answered (one ask, waited for as long as deadwax waits, called off as the
        // viewer closes) and put over it as it lands. Anything but a 200 leaves the 1200 and its " · Preview".
        await show(bytes, as: .standIn)
        asked = true
        guard let pixels = filePixels,
              CoverZoom.asksOriginal(standInLongSide: Int(max(pixels.width, pixels.height))) else { return }
        let ask = Task { try? await client.archiveOriginal(front) }
        originalAsk = ask
        let original = await withTaskCancellationHandler { await ask.value } onCancel: { ask.cancel() }
        originalAsk = nil
        guard !Task.isCancelled, !closing, let original else { return }
        FullCovers.shared.keep(original, for: key)
        await show(original, as: .file)
    }

    /// A file decoded off the main thread and put over what is drawn, its own pixels the size line's: `shown` what it is.
    private func show(_ bytes: Data, as shown: CoverShown) async {
        let decoded = await Task.detached(priority: .userInitiated) { FullCovers.decode(bytes) }.value
        guard !Task.isCancelled, let decoded else { return }
        full = decoded
        filePixels = FullCovers.pixels(bytes)
        fileShown = shown
    }

    private static func pixels(_ image: UIImage) -> Double {
        Double(image.size.width * image.scale) * Double(image.size.height * image.scale)
    }

    /// (U7a's review) An image's longer side, in pixels.
    private static func longest(_ image: UIImage) -> Double {
        Double(max(image.size.width, image.size.height) * image.scale)
    }
}

/// (23 Dec) The size line's look, in the cover viewer and the editor's (FullCoverView): at the bottom on the black, above
/// the safe area's edge and so clear of the home indicator, taking no touch - one on it is the cover's - and its words
/// held at the size the ✕'s are. Hidden from VoiceOver, which hears it as the cover's value and never as a stop of its own.
struct CoverSizeLine: View {
    let words: String

    var body: some View {
        Text(words)
            .font(Typeface.Look.text(.field))
            .foregroundStyle(DWPalette.t2)
            .multilineTextAlignment(.center)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.bottom, CGFloat(CoverZoom.sizeLineBelow))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The viewer's ✕, a 44-point target. Its square grows with the text size as the glyph does (`side`, scaled from 36
/// points), and the viewer holds both at the first accessibility size, so the glyph never outgrows its square nor the
/// square the corner. (R18 - notes/ios.md "The panel review, R18: sheets, faces and banners (2026-11-26)") On the phone
/// a bare white glyph, no face (it was a grey card's square), faded while held; on the Mac a key (CoverCloseKey), square
/// since 1 Dec.
private struct CoverCloseButton: View {
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 36

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(Typeface.symbol(.body).weight(.semibold))
                .foregroundStyle(DWPalette.text)
                .frame(width: side, height: side)
        }
        .buttonStyle(CoverCloseKey())
        .accessibilityLabel(CoverViewerWords.close)
        // (the Mac app, slice 2) Escape closes the viewer; nothing on the iPhone
        .escapeCloses()
    }
}

/// (R18) The ✕'s face: on the Mac a key raised in the look's button colours (`.btn`'s face, sheen, edge and drop: the
/// player's own key colours are App/Mac's, which this shared file can't name), on a button's corner - square since 1 Dec,
/// as every button on the Mac is (notes/ios.md "The Mac is square (1 Dec)": it was a circle, and the round list doesn't
/// name it) - pressed in while held, the pointer taking the face as a Mac's control does; on the phone none - the glyph
/// alone, faded while held as a flat button is (DWPalette.off), in a finger's 44 round it.
private struct CoverCloseKey: ButtonStyle {
    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if Platform.mac {
            configuration.label
                .background {
                    DWRaised(shape: DWCorners.buttonShape, face: DWPalette.buttonFace, sheen: DWPalette.buttonSheen,
                             edge: DWPalette.buttonEdge, drop: DWPalette.buttonDrop, pressed: configuration.isPressed)
                }
                .contentShape(DWCorners.buttonShape)
                .frame(minWidth: 44, minHeight: 44)
        } else {
            configuration.label
                .opacity(configuration.isPressed ? DWPalette.off : 1)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }
}

/// The full-size cover last opened, kept as the bytes deadwax sent (not the decoded picture's tens of MB), so opening
/// the same cover again doesn't ask for it again - only up to CoverZoom.keptMostBytes (10 MB): a larger file is let go
/// as the viewer closes and asked again next time. One at a time, by server, session and cover; let go when iOS says
/// memory is short.
@MainActor
final class FullCovers {
    static let shared = FullCovers()

    private var last: (key: String, bytes: Data)?
    private var warning: NSObjectProtocol?

    private init() {
        warning = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification,
                                                         object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { FullCovers.shared.last = nil }
        }
    }

    /// By server, session and picture (CoverSource.key - a folder's with its picture's modified time).
    static func key(_ client: DeadwaxClient, _ source: CoverSource) -> String {
        "\(client.server.key)|\(client.session?.hashValue ?? 0)|\(source.key)"
    }

    func bytes(for key: String) -> Data? {
        last?.key == key ? last?.bytes : nil
    }

    /// Kept for opening it again - a file past 10 MB not, and the one kept before it let go too.
    func keep(_ bytes: Data, for key: String) {
        last = CoverZoom.keeps(bytes: bytes.count) ? (key, bytes) : nil
    }

    /// The picture decoded off the main thread, no larger than CoverZoom.decodeSize along its longer side, turned the
    /// way its file says.
    nonisolated static func decode(_ bytes: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        let width = (properties[kCGImagePropertyPixelWidth] as? Int) ?? 0
        let height = (properties[kCGImagePropertyPixelHeight] as? Int) ?? 0
        guard width > 0, height > 0 else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: CoverZoom.decodeSize(longest: max(width, height))]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// (U7a) The file's own pixels, from its header alone - the size line names these, not the decoded picture's - turned
    /// the way its file says (an orientation of 5 to 8 stands it on its side), as the picture is drawn.
    nonisolated static func pixels(_ bytes: Data) -> CGSize? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        let width = (properties[kCGImagePropertyPixelWidth] as? Int) ?? 0
        let height = (properties[kCGImagePropertyPixelHeight] as? Int) ?? 0
        guard width > 0, height > 0 else { return nil }
        let turned = ((properties[kCGImagePropertyOrientation] as? Int) ?? 1) >= 5
        return turned ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }
}

/// (23 Dec) A cover's pixels as the app has them (Core's CoverPixels).
extension CoverPixels {
    /// A file's own, read from its header (OwnPicture.pixelSize: turned the way it says) - nothing of the picture decoded.
    init?(file bytes: Data) {
        guard let size = OwnPicture.pixelSize(bytes) else { return nil }
        self.init(width: size.width, height: size.height)
    }

    /// A picture's held whole - the Archive's front as the relay sent it, decoded at its own size.
    init?(whole image: UIImage) {
        self.init(width: Int((image.size.width * image.scale).rounded()),
                  height: Int((image.size.height * image.scale).rounded()))
    }
}
