import Foundation
import Testing
@testable import DeadwaxCore

// The cover, full screen (notes/ios.md "The cover, full screen"): its zoom's rules, its close, the size it is asked
// and decoded at, and its words - the phone's own, with no web code to hold them to.
@Suite struct CoverViewerTests {
    @Test func theMostItZoomsFollowsTheCoversPixels() {
        // a 1024-pixel cover fitted 402 pt wide on a 3x phone is under its own pixels already: the least maximum
        #expect(CoverZoom.maximum(pixels: 1024, fitted: 402, scale: 3) == CoverZoom.leastMaximum)
        // a 3000-pixel one: twice the zoom at which a pixel is a pixel (3000 / 1206 = 2.49)
        let large = CoverZoom.maximum(pixels: 3000, fitted: 402, scale: 3)
        #expect(abs(large - 2 * 3000 / 1206.0) < 0.0001)
        // a huge one stops at the most
        #expect(CoverZoom.maximum(pixels: 20000, fitted: 402, scale: 3) == CoverZoom.mostMaximum)
        // nothing known: the least
        #expect(CoverZoom.maximum(pixels: 0, fitted: 402, scale: 3) == CoverZoom.leastMaximum)
        #expect(CoverZoom.maximum(pixels: 1024, fitted: 0, scale: 3) == CoverZoom.leastMaximum)
    }

    @Test func aDoubleTapZoomsInAtRestAndOutOtherwise() {
        #expect(CoverZoom.doubleTapped(1, maximum: 3) == CoverZoom.doubleTap)
        // a pinch let go springs back through a few hundredths: still at rest
        #expect(CoverZoom.doubleTapped(1.005, maximum: 3) == CoverZoom.doubleTap)
        #expect(CoverZoom.doubleTapped(1.5, maximum: 3) == 1)
        #expect(CoverZoom.doubleTapped(2.5, maximum: 3) == 1)
        // never past the maximum
        #expect(CoverZoom.doubleTapped(1, maximum: 2) == 2)
    }

    @Test func aDoubleTapZoomsAboutThePointTapped() {
        let shown = CoverZoom.zoomRect(x: 300, y: 100, zoom: 2.5, width: 400, height: 800)
        #expect(shown.width == 160 && shown.height == 320)
        // centred on the point: UIScrollView keeps it inside the cover
        #expect(shown.x == 220 && shown.y == -60)
        // a zoom under 1 is read as 1
        #expect(CoverZoom.zoomRect(x: 0, y: 0, zoom: 0.5, width: 400, height: 800).width == 400)
    }

    @Test func voiceOversSwipesZoomByTwiceAndHalf() {
        #expect(CoverZoom.stepped(1, zoomIn: true, maximum: 5) == 2)
        #expect(CoverZoom.stepped(2, zoomIn: true, maximum: 5) == 4)
        #expect(CoverZoom.stepped(4, zoomIn: true, maximum: 5) == 5)
        #expect(CoverZoom.stepped(5, zoomIn: true, maximum: 5) == 5)
        #expect(CoverZoom.stepped(5, zoomIn: false, maximum: 5) == 2.5)
        #expect(CoverZoom.stepped(2.5, zoomIn: false, maximum: 5) == 1)
        #expect(CoverZoom.stepped(2, zoomIn: false, maximum: 5) == 1)
        #expect(CoverZoom.stepped(1, zoomIn: false, maximum: 5) == 1)
        // a pinch's zoom between the steps comes back down to rest too
        #expect(CoverZoom.stepped(3.2, zoomIn: false, maximum: 5) == 1.6)
        #expect(CoverZoom.stepped(1.6, zoomIn: false, maximum: 5) == 1)
    }

    @Test func aDragDownClosesPastItsDistanceOrFlicked() {
        #expect(CoverZoom.closes(dragged: 100, speed: 0))
        #expect(!CoverZoom.closes(dragged: 99, speed: 200))
        #expect(CoverZoom.closes(dragged: 20, speed: 900))
        // a flick up after a drag down, or no drag at all, is no close
        #expect(!CoverZoom.closes(dragged: 60, speed: -1200))
        #expect(!CoverZoom.closes(dragged: 0, speed: 2000))
    }

    @Test func theGroundFadesAsTheCoverGoesDown() {
        #expect(CoverZoom.groundOpacity(dragged: 0) == 1)
        #expect(CoverZoom.groundOpacity(dragged: -40) == 1)
        #expect(abs(CoverZoom.groundOpacity(dragged: 150) - (1 - 0.5 * (1 - CoverZoom.leastGround))) < 0.0001)
        #expect(CoverZoom.groundOpacity(dragged: 300) == CoverZoom.leastGround)
        #expect(CoverZoom.groundOpacity(dragged: 900) == CoverZoom.leastGround)
    }

    @Test func theFullCoverIsDecodedNoLargerThanFourThousandPixels() {
        #expect(CoverZoom.decodeSize(longest: 1200) == 1200)
        #expect(CoverZoom.decodeSize(longest: 4096) == 4096)
        #expect(CoverZoom.decodeSize(longest: 7000) == 4096)
        #expect(CoverZoom.decodeSize(longest: 0) == 1)
    }

    @Test func theCoverIsFittedWithItsShapeKept() {
        let square = CoverZoom.fitted(width: 3000, height: 3000, inWidth: 402, inHeight: 874)
        #expect(square.width == 402 && square.height == 402)
        let wide = CoverZoom.fitted(width: 1200, height: 600, inWidth: 400, inHeight: 800)
        #expect(wide.width == 400 && wide.height == 200)
        let tall = CoverZoom.fitted(width: 500, height: 2000, inWidth: 400, inHeight: 800)
        #expect(tall.width == 200 && tall.height == 800)
        #expect(CoverZoom.fitted(width: 0, height: 10, inWidth: 400, inHeight: 800) == (0, 0))
    }

    @Test func theFullCoverReplacesTheOneDrawnUnlessItIsSmaller() {
        #expect(CoverZoom.showsFull(drawnPixels: 1024 * 1024, fullPixels: 3000 * 3000))
        #expect(CoverZoom.showsFull(drawnPixels: 600 * 600, fullPixels: 600 * 600))
        #expect(!CoverZoom.showsFull(drawnPixels: 1024 * 1024, fullPixels: 500 * 500))
        #expect(!CoverZoom.showsFull(drawnPixels: 0, fullPixels: 0))
    }

    @Test func theWordsNameTheAlbum() {
        #expect(CoverViewerWords.open(album: "Dummy") == "Cover of Dummy - show full screen")
        #expect(CoverViewerWords.open(album: "  ") == "Cover of the album - show full screen")
        #expect(CoverViewerWords.image(album: "Dummy", artist: "Portishead") == "Cover of Dummy, by Portishead")
        #expect(CoverViewerWords.image(album: "Dummy", artist: "") == "Cover of Dummy")
        #expect(CoverViewerWords.zoom(1) == "Not zoomed")
        #expect(CoverViewerWords.zoom(1.004) == "Not zoomed")
        #expect(CoverViewerWords.zoom(2) == "Zoomed 2 times")
        #expect(CoverViewerWords.zoom(2.5) == "Zoomed 2.5 times")
        #expect(CoverViewerWords.zoom(4.96) == "Zoomed 5 times")
        #expect(CoverViewerWords.close == "Close")
    }

    @Test func aThreeFingerScrollSaysWhereItHasGone() {
        #expect(CoverViewerWords.showing(across: 0.1, down: 0.1) == "Showing the top left of the cover")
        #expect(CoverViewerWords.showing(across: 0.5, down: 0.5) == "Showing the middle of the cover")
        #expect(CoverViewerWords.showing(across: 0.5, down: 0.9) == "Showing the bottom of the cover")
        #expect(CoverViewerWords.showing(across: 0.9, down: 0.5) == "Showing the right side of the cover")
        #expect(CoverViewerWords.showing(across: 0.9, down: 0.8) == "Showing the bottom right of the cover")
    }

    @Test func theFullCoverIsAskedWithNoSize() async throws {
        let (deadwax, transport) = client()
        transport.handle("/deadwax/navidrome/cover/al-1_0") { _ in
            HTTPResponse(status: 200, headers: ["Content-Type": "image/jpeg"], body: Data([0xFF, 0xD8, 0xFF]))
        }
        #expect(try await deadwax.fullCover(coverID: "al-1_0") == Data([0xFF, 0xD8, 0xFF]))
        #expect(transport.last?.method == "GET")
        #expect(transport.last?.url.absoluteString == "http://192.168.3.20:8090/deadwax/navidrome/cover/al-1_0")
        #expect(transport.last?.url.query == nil)
        #expect(transport.last?.headers["Accept"] == "image/*")
        // read no further than 30 MB; the sized one is unchanged, with no limit
        #expect(transport.last?.mostBytes == 30 * 1024 * 1024)
        #expect(deadwax.coverRequest(coverID: "al-1_0", size: CoverSize.hero).url.query == "size=1024")
        #expect(deadwax.coverRequest(coverID: "al-1_0", size: CoverSize.hero).mostBytes == nil)
    }

    @Test func aFullCoverPastThirtyMegabytesIsRefused() async throws {
        let (deadwax, transport) = client()
        let most = CoverZoom.fullMostBytes
        transport.handle("/deadwax/navidrome/cover/al-2_0") { _ in
            HTTPResponse(status: 200, headers: ["Content-Type": "image/png"], body: Data(count: most + 1))
        }
        transport.handle("/deadwax/navidrome/cover/al-3_0") { _ in
            HTTPResponse(status: 200, headers: ["Content-Type": "image/png"], body: Data(count: most))
        }
        // a transport that read it all: refused here, as the app's transport refuses it as it reads
        await #expect(throws: HTTPTooLarge(most: most)) { try await deadwax.fullCover(coverID: "al-2_0") }
        #expect(try await deadwax.fullCover(coverID: "al-3_0").count == most)
        #expect(CoverZoom.reads(bytes: most) && !CoverZoom.reads(bytes: most + 1))
    }

    @Test func aTransportsTooLargeIsSaidAsItself() async throws {
        // the app's transport calls the read off past the request's most, and throws HTTPTooLarge: never "no answer"
        let server = try ServerAddress.parse("192.168.3.20:8090").get()
        let deadwax = DeadwaxClient(server: server, session: nil, transport: CalledOff(), device: .iPhone)
        await #expect(throws: HTTPTooLarge(most: CoverZoom.fullMostBytes)) {
            try await deadwax.fullCover(coverID: "al-4_0")
        }
    }

    @Test func onlyAFullCoverUpToTenMegabytesIsKeptOnceClosed() {
        #expect(CoverZoom.keptMostBytes == 10 * 1024 * 1024)
        #expect(CoverZoom.keeps(bytes: 3 * 1024 * 1024))
        #expect(CoverZoom.keeps(bytes: CoverZoom.keptMostBytes))
        #expect(!CoverZoom.keeps(bytes: CoverZoom.keptMostBytes + 1))
        #expect(!CoverZoom.keeps(bytes: 0))
    }

    @Test func aCoverOpensOnlyWithAPictureOfItShown() {
        // drawn by Now Playing, or kept with a downloaded album
        #expect(CoverZoom.opens(coverID: "al-1_0", drawn: true, kept: false))
        #expect(CoverZoom.opens(coverID: "al-1_0", drawn: false, kept: true))
        // the grey square - loading, or failed - opens nothing
        #expect(!CoverZoom.opens(coverID: "al-1_0", drawn: false, kept: false))
        // no cover id, none
        #expect(!CoverZoom.opens(coverID: nil, drawn: true, kept: true))
        #expect(!CoverZoom.opens(coverID: " ", drawn: true, kept: true))
        #expect(CoverViewerWords.notYet == "The cover hasn't loaded.")
    }

    // MARK: (U7a) every cover on the Mac opens full size

    @Test func anyPictureOpensOnlyWithAPictureOfItShown() {
        let front = ArchiveCoverID(.release, "6f5a0b8c-0d3c-4a5e-9b0b-2a4f0e1c7d11")
        let sources: [CoverSource] = [.navidrome("al-1_0"), .folder(path: "Portishead/Dummy (1994)", mtime: 12),
                                      .archive([front]), .discArt(path: "Portishead/Dummy (1994)", file: "disc1.jpg"),
                                      .picture(path: "Portishead/Dummy (1994)", file: "03 Roads.flac", index: 0)]
        for source in sources {
            #expect(source.names)
            #expect(CoverZoom.opens(source, shown: true, kept: false))
            #expect(CoverZoom.opens(source, shown: false, kept: true))
            // an empty face, or one loading: nothing opens - the Mac's click passes kept false, so it keeps its own
            #expect(!CoverZoom.opens(source, shown: false, kept: false))
        }
        // nothing named, nothing opens
        #expect(!CoverZoom.opens(nil, shown: true, kept: true))
        let blanks: [CoverSource] = [.navidrome(" "), .folder(path: "", mtime: 1), .archive([]),
                                     .archive([ArchiveCoverID(.releaseGroup, " ")]), .discArt(path: "a", file: " "),
                                     .discArt(path: " ", file: "disc1.jpg"), .picture(path: "a", file: "", index: 0),
                                     .picture(path: "a", file: "b.flac", index: -1)]
        for blank in blanks {
            #expect(!blank.names)
            #expect(!CoverZoom.opens(blank, shown: true, kept: true))
        }
        // the Navidrome rule is the same rule
        #expect(CoverZoom.opens(coverID: "al-1_0", drawn: true, kept: false)
            == CoverZoom.opens(.navidrome("al-1_0"), shown: true, kept: false))
    }

    @Test func theArchivesFrontIsAPreviewOnlyAtExactlyTheSizeAsked() {
        #expect(CoverZoom.archiveAsked == ArchiveCoverSize.hero && CoverZoom.archiveAsked == 1200)
        // the Archive never enlarges: under 1200 is the original itself, exactly 1200 may be one made smaller
        #expect(CoverZoom.isPreview(archiveLongSide: 1200, asked: 1200))
        #expect(!CoverZoom.isPreview(archiveLongSide: 1199, asked: 1200))
        #expect(!CoverZoom.isPreview(archiveLongSide: 545, asked: 1200))
        let front = CoverSource.archive([ArchiveCoverID(.releaseGroup, "b1392450-e666-3926-a536-22c65f834433")])
        #expect(CoverZoom.preview(front, width: 1200, height: 1200, file: true))
        #expect(CoverZoom.preview(front, width: 1200, height: 900, file: true))
        #expect(!CoverZoom.preview(front, width: 538, height: 545, file: true))
        // deadwax's own files are the originals it has, whatever their size - a folder's 500 x 500 is no preview
        #expect(!CoverZoom.preview(.folder(path: "a", mtime: 1), width: 500, height: 500, file: true))
        #expect(!CoverZoom.preview(.navidrome("al-1_0"), width: 1200, height: 1200, file: true))
        #expect(!CoverZoom.preview(.discArt(path: "a", file: "disc1.jpg"), width: 1200, height: 1200, file: true))
        // the cover drawn, standing in for a file that never came, always is one
        #expect(CoverZoom.preview(.navidrome("al-1_0"), width: 1024, height: 1024, file: false))
        #expect(CoverZoom.preview(.folder(path: "a", mtime: 1), width: 240, height: 240, file: false))
    }

    @Test func theSizeLineAndTheNewWords() {
        #expect(CoverViewerWords.size(width: 3000, height: 3000, preview: false) == "3000 \u{00D7} 3000")
        #expect(CoverViewerWords.size(width: 1200, height: 1200, preview: true) == "1200 \u{00D7} 1200 \u{00B7} Preview")
        #expect(CoverViewerWords.size(width: 538, height: 545, preview: false) == "538 \u{00D7} 545")
        #expect(CoverViewerWords.open(file: "disc1.jpg") == "disc1.jpg - show full screen")
        #expect(CoverViewerWords.picture(index: 0, file: "03 Roads.flac") == "Picture 1 of 03 Roads.flac")
        #expect(CoverViewerWords.picture(index: 2, file: "03 Roads.flac") == "Picture 3 of 03 Roads.flac")
        #expect(CoverViewerWords.image(.discArt(path: "a", file: "disc1.jpg"), album: "Dummy", artist: "Portishead")
            == "disc1.jpg")
        #expect(CoverViewerWords.image(.picture(path: "a", file: "03 Roads.flac", index: 0), album: "Dummy",
                                       artist: "Portishead") == "Picture 1 of 03 Roads.flac")
        let albums: [CoverSource] = [.navidrome("al-1_0"), .folder(path: "a", mtime: 1), .archive([])]
        for album in albums {
            #expect(CoverViewerWords.image(album, album: "Dummy", artist: "Portishead") == "Cover of Dummy, by Portishead")
        }
        #expect(CoverViewerWords.open(.navidrome("al-1_0"), album: "Dummy") == "Cover of Dummy - show full screen")
        #expect(CoverViewerWords.open(.folder(path: "a", mtime: 1), album: "") == "Cover of the album - show full screen")
        #expect(CoverViewerWords.open(.discArt(path: "a", file: "disc1.jpg"), album: "Dummy") == "disc1.jpg - show full screen")
        #expect(CoverViewerWords.open(.picture(path: "a", file: "03 Roads.flac", index: 0), album: "Dummy")
            == "Picture 1 of 03 Roads.flac - show full screen")
        #expect(CoverViewerWords.showFullScreen == "Show Cover Full Screen")
        #expect(CoverViewerWords.help == "See the cover full size" && CoverViewerWords.help == GetResults.seeCover)
    }

    @Test func eachPictureIsAskedWholeAndCappedAtThirtyMegabytes() {
        let (deadwax, _) = client()
        let release = ArchiveCoverID(.release, "6f5a0b8c-0d3c-4a5e-9b0b-2a4f0e1c7d11")
        let group = ArchiveCoverID(.releaseGroup, "b1392450-e666-3926-a536-22c65f834433")
        let asked: [(CoverSource, [String])] = [
            (.navidrome("al-1_0"), ["/deadwax/navidrome/cover/al-1_0"]),
            (.folder(path: "Portishead/Dummy (1994)", mtime: 12), ["/deadwax/library/art"]),
            (.archive([release, group]), ["/deadwax/coverart/release/\(release.mbid)",
                                          "/deadwax/coverart/release-group/\(group.mbid)"]),
            (.discArt(path: "Portishead/Dummy (1994)", file: "disc1.jpg"), ["/deadwax/library/disc_art"]),
            (.picture(path: "Portishead/Dummy (1994)", file: "03 Roads.flac", index: 1), ["/deadwax/library/tracks/picture"]),
        ]
        for (source, paths) in asked {
            let requests = deadwax.fullPictureRequests(source)
            #expect(requests.map(\.url.path) == paths)
            for request in requests {
                #expect(request.method == "GET" && request.headers["Accept"] == "image/*")
                #expect(request.mostBytes == CoverZoom.fullMostBytes)
            }
        }
        // the Navidrome cover's is the viewer's own request, as before; the Archive's at 1200, the most the relay gives
        #expect(deadwax.fullPictureRequests(.navidrome("al-1_0")).first?.url == deadwax.fullCoverRequest(coverID: "al-1_0").url)
        #expect(deadwax.fullPictureRequests(.archive([release])).first?.url.query == "size=1200")
        #expect(deadwax.fullPictureRequests(.folder(path: "Portishead/Dummy (1994)", mtime: 12)).first?.url
            == deadwax.libraryArtRequest(path: "Portishead/Dummy (1994)").url)
        #expect(deadwax.fullPictureRequests(.discArt(path: "a", file: "disc1.jpg")).first?.url
            == deadwax.libraryDiscArtRequest(path: "a", file: "disc1.jpg").url)
        #expect(deadwax.fullPictureRequests(.picture(path: "a", file: "03 Roads.flac", index: 1)).first?.url
            == deadwax.trackPictureRequest(path: "a", file: "03 Roads.flac", index: 1).url)
        // the sized requests the pages draw with are unchanged, with no limit
        #expect(deadwax.libraryArtRequest(path: "a").mostBytes == nil)
        #expect(deadwax.archiveCoverRequest(release, size: ArchiveCoverSize.row).mostBytes == nil)
    }

    @Test func theFirstFrontThatAnswersIsTheOneShown() async throws {
        let (deadwax, transport) = client()
        let release = ArchiveCoverID(.release, "6f5a0b8c-0d3c-4a5e-9b0b-2a4f0e1c7d11")
        let group = ArchiveCoverID(.releaseGroup, "b1392450-e666-3926-a536-22c65f834433")
        transport.handle("/deadwax/coverart/release-group/\(group.mbid)") { _ in
            HTTPResponse(status: 200, headers: ["Content-Type": "image/jpeg"], body: Data([0xFF, 0xD8, 0xFF]))
        }
        // the pressing has no front (404): the album's is asked next
        #expect(try await deadwax.fullPicture(.archive([release, group])) == Data([0xFF, 0xD8, 0xFF]))
        #expect(transport.sent.map(\.url.path) == ["/deadwax/coverart/release/\(release.mbid)",
                                                    "/deadwax/coverart/release-group/\(group.mbid)"])
        // none answers: nil, never thrown
        #expect(try await deadwax.fullPicture(.archive([release])) == nil)
        #expect(try await deadwax.fullPicture(.folder(path: "gone", mtime: 1)) == nil)
    }

    @Test func aPicturePastThirtyMegabytesIsRefused() async throws {
        let (deadwax, transport) = client()
        let most = CoverZoom.fullMostBytes
        transport.handle("/deadwax/library/art") { _ in
            HTTPResponse(status: 200, headers: ["Content-Type": "image/png"], body: Data(count: most + 1))
        }
        transport.handle("/deadwax/library/disc_art") { _ in
            HTTPResponse(status: 200, headers: ["Content-Type": "image/png"], body: Data(count: most))
        }
        await #expect(throws: HTTPTooLarge(most: most)) { try await deadwax.fullPicture(.folder(path: "a", mtime: 1)) }
        #expect(try await deadwax.fullPicture(.discArt(path: "a", file: "disc1.jpg"))?.count == most)
        // the app's transport calls it off as it reads, and that is said as itself too
        let server = try ServerAddress.parse("192.168.3.20:8090").get()
        let calledOff = DeadwaxClient(server: server, session: nil, transport: CalledOff(), device: .mac)
        await #expect(throws: HTTPTooLarge(most: most)) {
            try await calledOff.fullPicture(.picture(path: "a", file: "03 Roads.flac", index: 0))
        }
    }

    @Test func eachSourceKeepsItsFullSizeUnderItsOwnKey() {
        let sources: [CoverSource] = [.navidrome("a"), .folder(path: "a", mtime: 1), .folder(path: "a", mtime: 2),
                                      .archive([ArchiveCoverID(.release, "a")]), .archive([ArchiveCoverID(.releaseGroup, "a")]),
                                      .discArt(path: "a", file: "b"), .picture(path: "a", file: "b", index: 0),
                                      .picture(path: "a", file: "b", index: 1)]
        let keys = sources.map(\.key)
        // a folder's picture replaced (a new modified time) is asked again
        #expect(Set(keys).count == keys.count)
    }
}

/// A transport that calls every read off past its request's most, as the app's does with a cover past 30 MB.
private struct CalledOff: HTTPTransport {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        throw HTTPTooLarge(most: request.mostBytes ?? 0)
    }
}
