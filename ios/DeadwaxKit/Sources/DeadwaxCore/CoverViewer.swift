import Foundation

/// The cover, full screen (notes/ios.md "The cover, full screen"; James: "maybe when you tap the album art in the play
/// screen it should become full screen so you can zoom in and look at it"): its rules, with no view in them. It is the
/// phone's own - the web's Now Playing has no such view - so nothing here is held to web code.
///
/// - A tap on Now Playing's cover opens it (`opens`: a picture of it shown, never the grey square); a drag there is
///   still Now Playing's own, closing it.
/// - The cover is fitted to the screen, zoomed from 1 (fitted) to `maximum`: twice the zoom at which one of the
///   cover's pixels is one of the screen's, never under `leastMaximum` nor over `mostMaximum`.
/// - A double-tap at rest zooms to `doubleTap` about the point tapped; zoomed, it goes back to 1.
/// - VoiceOver's swipe up and down zoom by `step` (twice, or half), between 1 and the maximum.
/// - At rest, a drag down that is let go past `closePast`, or flicked down faster than `flickClose`, closes it; the
///   ground fades as it goes (`groundOpacity`). Zoomed, a drag pans.
/// - The full-size cover is read no further than `fullMostBytes` (past it, the cover drawn stays), decoded no larger
///   than `decodeLongest` pixels along its longer side - a 64 MB image at most, however large the file Navidrome
///   holds - and its file kept after the viewer closes only up to `keptMostBytes`.
///
/// (U7a - notes/ios.md "U7a: every cover on the Mac opens full size (3 Dec)") On the Mac every cover opens it at a click,
/// any picture (CoverSource): `opens` takes the source, and the size line (CoverViewerWords.size) names the file's own
/// pixels, " · Preview" by `preview`. (U7a-1b) The Archive's front shows its 1200 at once and its original over it as it
/// lands (`archiveStandIn`, `archiveAsked`, `archiveOriginalWait`). (U7a-3) An artist's picture too, the same way.
/// (7 Dec - James: "Library only"; notes/ios.md "The Library's covers don't open full size (7 Dec)") But the Library's
/// tiles and rows - Albums, Artists, Songs and Downloaded - whose covers and pictures are their tile's or row's own
/// click.
///
/// (23 Dec - James: "the iOS app never shows me the resolution of the cover art"; notes/ios.md "The covers' pixels (23
/// Dec)") The size line is the phone's too, in this viewer and the editor's (FullCoverView), and VoiceOver's as the
/// cover's value (CoverViewerWords.value).
///
/// Distances are points, speeds points a second, downward positive (UIKit's).
public enum CoverZoom {
    /// The most the cover zooms, at least - a 1024-pixel cover on a 3x phone still zooms this far.
    public static let leastMaximum: Double = 3
    /// The most the cover zooms, at most.
    public static let mostMaximum: Double = 8
    /// Where a double-tap at rest zooms to.
    public static let doubleTap: Double = 2.5
    /// What one of VoiceOver's swipes multiplies (up) or divides (down) the zoom by.
    public static let step: Double = 2
    /// A zoom this close to 1 is at rest (a pinch let go springs back to 1 through a few hundredths).
    public static let restTolerance: Double = 0.01
    /// A drag down at rest let go this far closes the viewer.
    public static let closePast: Double = 100
    /// A drag down at rest let go moving down this fast closes the viewer, however short it was.
    public static let flickClose: Double = 900
    /// The ground is gone by this far down.
    public static let fadeOver: Double = 300
    /// The ground's opacity it never fades under while a finger holds the cover.
    public static let leastGround: Double = 0.25
    /// The full-size cover's longer side, decoded, at most (pixels).
    public static let decodeLongest = 4096
    /// The most of a full-size cover's file read (bytes, 30 MB): past it the read is called off and the cover drawn
    /// stays. A 6000-pixel JPEG scan is about 5 to 15 MB; a file past this is past anything the phone can show of it.
    public static let fullMostBytes = 30 * 1024 * 1024
    /// The most of a full-size cover's file kept once the viewer closes, to open it again without asking (bytes,
    /// 10 MB - a 3000-pixel JPEG is about 1 to 5): a larger one is let go as the viewer closes, and asked again.
    public static let keptMostBytes = 10 * 1024 * 1024

    /// A tap on Now Playing's cover opens the viewer: the song has a cover id, and a picture of it is there to show at
    /// once - drawn by Now Playing (a size of it in the cover cache) or kept with a downloaded album. The grey square,
    /// a cover still loading or one that failed, opens nothing. An album with no art of its own is answered by
    /// Navidrome's placeholder, a picture drawn like any other: it opens as Now Playing shows it.
    public static func opens(coverID: String?, drawn: Bool, kept: Bool) -> Bool {
        opens(coverID.map(CoverSource.navidrome), shown: drawn, kept: kept)
    }

    /// (U7a) Any picture opens the viewer the same way: it names one (CoverSource.names), and a picture of it is there to
    /// show at once - shown where it was clicked, or kept. The Mac's click passes `kept` false: a face that shows
    /// nothing, empty or loading, keeps the click it had (App Design, 3 Dec).
    public static func opens(_ source: CoverSource?, shown: Bool, kept: Bool) -> Bool {
        guard let source, source.names else { return false }
        return shown || kept
    }

    /// (U7a-1b) The Archive's front the viewer asks deadwax's relay for, full size: the original, as it was uploaded
    /// (deadwax 2.1.72's `size=full`) - asked once its 1200 stands in, and only when that 1200 may be the original made
    /// smaller (`asksOriginal`).
    public static let archiveAsked = ArchiveCoverSize.full

    /// (U7a-1b) The Archive's front the viewer shows first, at once: its 1200, quick (deadwax keeps its thumbnails) -
    /// standing in while the original is asked, and staying, " · Preview", when the original doesn't come.
    public static let archiveStandIn = ArchiveCoverSize.hero

    /// (U7a-1b) How long the viewer waits for the Archive's original (seconds): longer than deadwax waits for it (src/
    /// coverart_cache.py ORIGINAL_ANSWER_SECONDS, 75 - the fetch's 60 and its turn), since deadwax sends nothing until it
    /// has the whole of it; the transport's own 8 would end every ask. tests/test_ios_contract.py holds it past deadwax's.
    public static let archiveOriginalWait: Double = 90

    /// (U7a) The Archive's front asked at `asked` that came `archiveLongSide` pixels along its longer side may be a
    /// preview: the Archive never enlarges, so one under the size asked is the original itself; one at it exactly may be
    /// the original made smaller.
    public static func isPreview(archiveLongSide: Int, asked: Int) -> Bool {
        archiveLongSide == asked
    }

    /// (U7a-1b) Whether the viewer asks for the Archive's original once its stand-in came `standInLongSide` pixels along
    /// its longer side: only when the stand-in may be the original made smaller - one under 1200 is the original's own
    /// pixels already, and asking would fetch up to 30 MB to show the same picture.
    public static func asksOriginal(standInLongSide: Int) -> Bool {
        isPreview(archiveLongSide: standInLongSide, asked: archiveStandIn)
    }

    /// (U7a-1b) The size line's " · Preview", for what the viewer shows, `width` by `height` pixels: the cover drawn
    /// where it was clicked, standing in because no file came, always is one; a file deadwax sent whole never is; the
    /// Archive's 1200 standing in is one by the exact-1200 rule - while its original is asked, and after, when it
    /// didn't come (a 404, 502 or 504, or no answer in `archiveOriginalWait`).
    public static func preview(_ shown: CoverShown, width: Int, height: Int) -> Bool {
        switch shown {
        case .drawn: return true
        case .file: return false
        case .standIn: return isPreview(archiveLongSide: max(width, height), asked: archiveStandIn)
        }
    }

    /// (U7a) The size line's room under it, above the window's bottom edge - (23 Dec) on the phone above the safe area's,
    /// so clear of the home indicator (points).
    public static let sizeLineBelow: Double = 16

    /// A full-size cover's file of `bytes` read whole: up to `fullMostBytes`.
    public static func reads(bytes: Int) -> Bool {
        bytes <= fullMostBytes
    }

    /// A full-size cover's file of `bytes` kept after the viewer closes: up to `keptMostBytes`.
    public static func keeps(bytes: Int) -> Bool {
        bytes > 0 && bytes <= keptMostBytes
    }

    /// The most the cover zooms: twice the zoom at which its pixels are the screen's (`pixels` the cover's longer side,
    /// `fitted` that side drawn at 1 in points, `scale` the screen's pixels to a point), within the two bounds.
    public static func maximum(pixels: Double, fitted: Double, scale: Double) -> Double {
        guard pixels > 0, fitted > 0, scale > 0 else { return leastMaximum }
        let native = pixels / (fitted * scale)
        return min(mostMaximum, max(leastMaximum, native * 2))
    }

    /// At rest: fitted, unzoomed.
    public static func atRest(_ zoom: Double) -> Bool {
        zoom <= 1 + restTolerance
    }

    /// A double-tap's zoom: from rest to `doubleTap` (or the maximum, if that is less); from anywhere else back to 1.
    public static func doubleTapped(_ zoom: Double, maximum: Double) -> Double {
        atRest(zoom) ? min(doubleTap, max(maximum, 1)) : 1
    }

    /// The part of the cover a zoom about a point shows (in the cover's own points at 1, as UIScrollView's zoom(to:)
    /// takes it): the screen's size over the zoom, centred on the point. UIScrollView keeps it inside the cover.
    public static func zoomRect(x: Double, y: Double, zoom: Double, width: Double, height: Double)
        -> (x: Double, y: Double, width: Double, height: Double) {
        let scale = max(zoom, 1)
        let shownWidth = width / scale
        let shownHeight = height / scale
        return (x - shownWidth / 2, y - shownHeight / 2, shownWidth, shownHeight)
    }

    /// VoiceOver's swipe up (`zoomIn`) or down: twice or half the zoom, between 1 and the maximum - a half that comes
    /// within a step of 1 is 1, so a few swipes down always reach rest.
    public static func stepped(_ zoom: Double, zoomIn: Bool, maximum: Double) -> Double {
        let top = max(maximum, 1)
        if zoomIn { return min(top, max(zoom, 1) * step) }
        let down = zoom / step
        return down < 1 + (step - 1) / 2 ? 1 : min(top, down)
    }

    /// A drag at rest let go `dragged` points down, moving `speed` points a second down: whether it closes the viewer.
    public static func closes(dragged: Double, speed: Double) -> Bool {
        dragged >= closePast || (dragged > 0 && speed >= flickClose)
    }

    /// The ground's opacity under a cover held `dragged` points down: 1 at rest, fading to `leastGround` by
    /// `fadeOver`.
    public static func groundOpacity(dragged: Double) -> Double {
        let gone = min(max(dragged, 0) / fadeOver, 1)
        return 1 - gone * (1 - leastGround)
    }

    /// The pixels to decode a cover `longest` pixels along its longer side at: all of them, up to `decodeLongest`.
    public static func decodeSize(longest: Int) -> Int {
        min(max(longest, 1), decodeLongest)
    }

    /// The cover's size fitted inside a screen (`width` by `height`), its shape kept: what zoom 1 draws.
    public static func fitted(width: Double, height: Double, inWidth: Double, inHeight: Double)
        -> (width: Double, height: Double) {
        guard width > 0, height > 0, inWidth > 0, inHeight > 0 else { return (0, 0) }
        let scale = min(inWidth / width, inHeight / height)
        return (width * scale, height * scale)
    }

    /// The image to show of two: the full-size one once it is in, unless it has fewer pixels than the one drawn already
    /// (a cover smaller than Now Playing's size is the same picture either way). (U7a's review, App Design) A drawn one
    /// longer than `decodeLongest` along its longer side (`drawnLongest`, pixels) - a picture a row decoded whole, as
    /// Tags' picture rows do - is no better than the full size, which is decoded to at most that: the full size shows.
    public static func showsFull(drawnPixels: Double, drawnLongest: Double, fullPixels: Double) -> Bool {
        guard fullPixels > 0 else { return false }
        return drawnLongest > Double(decodeLongest) || fullPixels >= drawnPixels
    }
}

/// What the cover viewer says (VoiceOver's words and the close button's).
public enum CoverViewerWords {
    /// The close button.
    public static let close = "Close"
    /// VoiceOver's, for a double-tap on a cover not drawn yet (or that couldn't be): nothing opens.
    public static let notYet = "The cover hasn't loaded."

    /// The album's name, or "the album" for a song that names none.
    private static func album(_ album: String) -> String {
        let trimmed = album.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "the album" : trimmed
    }

    /// Now Playing's cover, as a button: "Cover of Dummy - show full screen".
    public static func open(album: String) -> String {
        "Cover of \(Self.album(album)) - show full screen"
    }

    /// (U7a) A picture with no album to name, as a button: CD art by its file, "disc1.jpg - show full screen" (App
    /// Design's answer 13).
    public static func open(file: String) -> String {
        "\(file.trimmingCharacters(in: .whitespacesAndNewlines)) - show full screen"
    }

    /// (U7a) A cover standing alone, as a button: an album's by its name, CD art by its file, a track's picture as
    /// "Picture 1 of 03 Roads.flac - show full screen" - (U7a-3) and an artist's picture by their name, "Picture of
    /// Portishead - show full screen" (James: "Yes, artists too").
    public static func open(_ source: CoverSource, album: String, artist: String) -> String {
        switch source {
        case .discArt(_, let file): return open(file: file)
        case .picture(_, let file, let index): return open(file: picture(index: index, file: file))
        case .artist, .artistFolder: return open(file: picture(of: artist))
        case .navidrome, .folder, .archive: return open(album: album)
        }
    }

    /// (U7a's review, App Design) A cover under a caption of its own, as a button - Release's Cover box's two: the
    /// caption first, "In the folder, cover of Dummy - show full screen", "This pressing, cover of Dummy - show full
    /// screen". A file's name keeps its own case after the caption; no caption, `open(_:album:artist:)`'s words.
    public static func open(_ source: CoverSource, album: String, artist: String, caption: String) -> String {
        let words = open(source, album: album, artist: artist)
        let lead = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lead.isEmpty else { return words }
        switch source {
        case .discArt, .picture: return "\(lead), \(words)"
        case .navidrome, .folder, .archive, .artist, .artistFolder:
            return "\(lead), \(words.prefix(1).lowercased())\(words.dropFirst())"
        }
    }

    /// (U7a-3) An artist's picture, as the viewer's image: "Picture of Portishead" - "Picture of the artist" for one that
    /// names none.
    public static func picture(of artist: String) -> String {
        let name = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Picture of \(name.isEmpty ? "the artist" : name)"
    }

    /// (U7a) A picture inside a track, as the viewer's image: "Picture 1 of 03 Roads.flac" - `index` the server's, from 0.
    public static func picture(index: Int, file: String) -> String {
        "Picture \(max(index, 0) + 1) of \(file.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    /// (U7a) What the viewer names its picture: an album's cover as `image(album:artist:)`, CD art by its file's name, a
    /// track's picture as `picture(index:file:)` - (U7a-3) an artist's as `picture(of:)`.
    public static func image(_ source: CoverSource, album: String, artist: String) -> String {
        switch source {
        case .discArt(_, let file): return file.trimmingCharacters(in: .whitespacesAndNewlines)
        case .picture(_, let file, let index): return picture(index: index, file: file)
        case .artist, .artistFolder: return picture(of: artist)
        case .navidrome, .folder, .archive: return image(album: album, artist: artist)
        }
    }

    /// (U7a) A row's VoiceOver action, its cover's (App Design's answer 7): the row is one element, so the cover is an
    /// action on it, not a stop of its own. As App Design gave it.
    public static let showFullScreen = "Show Cover Full Screen"

    /// (U7a-3) A row's VoiceOver action for its artist's picture: as App Design gave it.
    public static let showPictureFullScreen = "Show Picture Full Screen"

    /// (U7a-3) A row's VoiceOver action for its picture: an artist's `showPictureFullScreen`, every other
    /// `showFullScreen`.
    public static func action(for source: CoverSource) -> String {
        source.isArtist ? showPictureFullScreen : showFullScreen
    }

    /// (U7a) The pointer's tooltip over a cover that opens: GetResults.seeCover's words.
    public static let help = GetResults.seeCover

    /// (U7a-3) The pointer's tooltip over an artist's picture that opens.
    public static let pictureHelp = "See the picture full size"

    /// (U7a-3) The pointer's tooltip over a picture that opens: an artist's `pictureHelp`, every other `help`.
    public static func help(for source: CoverSource) -> String {
        source.isArtist ? pictureHelp : help
    }

    /// (U7a) " · Preview", after the size.
    public static let preview = "Preview"

    /// (U7a) The size line (App Design's answer 6; both devices' since 23 Dec): the picture's own pixels, "3000 × 3000",
    /// and "1200 × 1200 · Preview" when it may not be the original (CoverZoom.preview).
    public static func size(width: Int, height: Int, preview: Bool) -> String {
        "\(width) \u{00D7} \(height)" + (preview ? " \u{00B7} \(Self.preview)" : "")
    }

    /// (23 Dec) The size line of a picture `shown` for what it is, its Preview by CoverZoom.preview.
    public static func size(_ pixels: CoverPixels, shown: CoverShown) -> String {
        size(width: pixels.width, height: pixels.height,
             preview: CoverZoom.preview(shown, width: pixels.width, height: pixels.height))
    }

    /// (23 Dec) The cover's value for VoiceOver, one stop with no other beside it: its zoom, then the size line while
    /// there is one - "Not zoomed, 3000 × 3000". The zoom first: it is what a swipe up or down changes, and what is
    /// read again then.
    public static func value(zoom: Double, size: String?) -> String {
        guard let size, !size.isEmpty else { return Self.zoom(zoom) }
        return "\(Self.zoom(zoom)), \(size)"
    }

    /// The cover in the viewer, an image named for its album: "Cover of Dummy, by Portishead".
    public static func image(album: String, artist: String) -> String {
        let by = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Cover of \(Self.album(album))" + (by.isEmpty ? "" : ", by \(by)")
    }

    /// The zoom, as VoiceOver reads its value: "Not zoomed", "Zoomed 2.5 times".
    public static func zoom(_ zoom: Double) -> String {
        if CoverZoom.atRest(zoom) { return "Not zoomed" }
        let tenths = (zoom * 10).rounded() / 10
        let number = tenths == tenths.rounded() ? String(Int(tenths)) : String(format: "%.1f", tenths)
        return "Zoomed \(number) times"
    }

    /// Zoomed in, what the three-finger scroll does.
    public static let panHint = "Scroll with three fingers to look around it."

    /// Where a three-finger scroll has gone, by the point of the cover at the screen's centre (`across` and `down` as
    /// parts of its width and height): "Showing the top left of the cover", "Showing the middle of the cover",
    /// "Showing the right side of the cover" - (U7a-3, App Design) an artist's picture "of the picture", never "of the
    /// cover" (`source` the viewer's; none, a cover).
    public static func showing(across: Double, down: Double, of source: CoverSource? = nil) -> String {
        let row = down < 1.0 / 3 ? "top" : (down > 2.0 / 3 ? "bottom" : nil)
        let column = across < 1.0 / 3 ? "left" : (across > 2.0 / 3 ? "right" : nil)
        let place: String
        switch (row, column) {
        case (let row?, let column?): place = "\(row) \(column)"
        case (let row?, nil): place = row
        case (nil, let column?): place = "\(column) side"
        case (nil, nil): place = "middle"
        }
        return "Showing the \(place) of the \(source?.isArtist == true ? "picture" : "cover")"
    }
}

/// (23 Dec) A picture's own pixels, as it is seen: a file's, turned the way it says. None for a picture with no size.
public struct CoverPixels: Sendable, Equatable {
    public let width: Int
    public let height: Int

    public init?(width: Int, height: Int) {
        guard width > 0, height > 0 else { return nil }
        self.width = width
        self.height = height
    }

    /// How many there are: what "Larger" goes by (CoverCompare).
    public var count: Int { width * height }
    /// "1400 × 1400", as the web writes them.
    public var words: String { TrackInspector.pixels(width: width, height: height) }
}

/// (23 Dec) Compare covers' two, by their pixels - the web's comparison (ui/src/components/ArtViewer.tsx's `largest`).
public enum CoverCompare {
    public enum Side: Sendable, Equatable { case current, pressing }

    /// The mark on the one with more pixels (`.art-viewer-largest`).
    public static let larger = "Larger"

    /// The one with more pixels, as the web marks it: only once both are known, and only a strict winner - neither of two
    /// equal. The web has the pressing's original there; here it may be a smaller copy of it (`preview`), whose original
    /// has at least its pixels. So a preview with more is Larger for certain, and against one with fewer nothing is said.
    public static func larger(current: CoverPixels?, pressing: CoverPixels?, preview: Bool) -> Side? {
        guard let current, let pressing, current.count != pressing.count else { return nil }
        if pressing.count > current.count { return .pressing }
        return preview ? nil : .current
    }

    /// What VoiceOver hears as a cover's value: its size, then the mark - "" while its size isn't known.
    public static func value(size: String?, larger: Bool) -> String {
        guard let size, !size.isEmpty else { return "" }
        return larger ? "\(size), \(Self.larger)" : size
    }
}

/// (U7a) A picture the cover viewer shows, by where deadwax has it whole - each asked with no size, read no further than
/// CoverZoom.fullMostBytes (DeadwaxClient.fullPicture):
/// - `navidrome`: a library album's cover, by Navidrome's cover id - Now Playing's and the player bar's, as before;
/// - `folder`: the album folder's own picture (`/library/art`), by its path and the picture's modified time;
/// - `archive`: a pressing's or an album's front from the Cover Art Archive, through deadwax's relay, tried in turn as
///   ArchiveCover tries them - at CoverZoom.archiveStandIn first, then (U7a-1b) the one that answered as it was
///   uploaded, CoverZoom.archiveAsked;
/// - `discArt`: a CD art picture beside the tracks (`/library/disc_art`);
/// - `picture`: a picture inside a track (`/library/tracks/picture`), `index` the server's, from 0;
/// - (U7a-3) `artist`: an artist's picture by Navidrome's id for it (`artist.coverArt`) - Navidrome's as it holds it,
///   asked with no size as an album's cover is;
/// - (U7a-3) `artistFolder`: a picture in the artist's folder (`/library/artist/art`, sent whole), of `kind` ("thumb",
///   the square the artist page draws), `version` the count of writes to that folder (ArtistFolderVersions), so one
///   written again under the same name is asked again.
public enum CoverSource: Sendable, Equatable, Hashable {
    case navidrome(String)
    case folder(path: String, mtime: Double)
    case archive([ArchiveCoverID])
    case discArt(path: String, file: String)
    case picture(path: String, file: String, index: Int)
    case artist(String)
    case artistFolder(path: String, kind: String, version: Int)

    /// It names a picture: no id, path, file, kind or front left blank.
    public var names: Bool {
        switch self {
        case .navidrome(let id): return Self.filled(id)
        case .folder(let path, _): return Self.filled(path)
        case .archive(let covers): return covers.contains { Self.filled($0.mbid) }
        case .discArt(let path, let file): return Self.filled(path) && Self.filled(file)
        case .picture(let path, let file, let index): return Self.filled(path) && Self.filled(file) && index >= 0
        case .artist(let id): return Self.filled(id)
        case .artistFolder(let path, let kind, _): return Self.filled(path) && Self.filled(kind)
        }
    }

    /// (U7a-3) An artist's picture - round wherever it is drawn, and named as theirs ("Picture of Portishead"), never as
    /// a cover.
    public var isArtist: Bool {
        switch self {
        case .artist, .artistFolder: return true
        case .navidrome, .folder, .archive, .discArt, .picture: return false
        }
    }

    /// One string for the picture, for the full size kept to open it again (FullCovers): a folder's with its picture's
    /// modified time, so a replaced picture is asked again - (U7a-3) an artist's folder's with its count of writes.
    public var key: String {
        switch self {
        case .navidrome(let id): return "navidrome|\(id)"
        case .folder(let path, let mtime): return "folder|\(mtime)|\(path)"
        case .archive(let covers): return "archive|" + covers.map { "\($0.kind.rawValue)/\($0.mbid)" }.joined(separator: ",")
        case .discArt(let path, let file): return "discArt|\(file)|\(path)"
        case .picture(let path, let file, let index): return "picture|\(index)|\(file)|\(path)"
        case .artist(let id): return "artist|\(id)"
        case .artistFolder(let path, let kind, let version): return "artistFolder|\(version)|\(kind)|\(path)"
        }
    }

    private static func filled(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// (U7a-1b) What the viewer shows of a picture, for the size line's " · Preview" (CoverZoom.preview).
public enum CoverShown: Sendable, Equatable {
    /// The picture drawn where it was clicked: no file came (deadwax out of reach, or one past 30 MB).
    case drawn
    /// A file deadwax sent whole: Navidrome's cover, the folder's picture, CD art, a track's picture, (U7a-3) an
    /// artist's picture, Navidrome's or their folder's - or the Archive's original.
    case file
    /// The Archive's 1200 (CoverZoom.archiveStandIn), standing in: its original is being asked, or didn't come.
    case standIn
}

/// (U7a-1b) A picture's file as the viewer gets it first (DeadwaxClient.fullPicture): its bytes, and for the Archive's
/// the front that answered - whose original the viewer asks next (DeadwaxClient.archiveOriginal), nil for every other.
public struct FullPicture: Sendable, Equatable {
    public let bytes: Data
    public let front: ArchiveCoverID?

    public init(bytes: Data, front: ArchiveCoverID?) {
        self.bytes = bytes
        self.front = front
    }
}
