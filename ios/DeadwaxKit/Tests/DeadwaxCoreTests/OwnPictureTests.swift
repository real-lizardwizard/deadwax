import Foundation
import Testing
@testable import DeadwaxCore

/// (P3a) A picture of your own as an album's cover: what deadwax takes, what is done to a picture before it is sent, and
/// that no location is ever sent - the byte walks on pictures made by hand here (Linux and the Mac alike), ImageIO's
/// half on pictures ImageIO makes (OwnPicturePreparingTests, the Mac's alone); the request, and what each answer says.
@Suite struct OwnPictureTests {
    // MARK: pictures made by hand

    /// A JPEG of segments alone - SOI, each (marker, body), SOS and a little data, EOI: enough for the walk.
    static func jpeg(_ segments: [(UInt8, [UInt8])], cut: Int = 0) -> Data {
        var bytes: [UInt8] = [0xFF, 0xD8]
        for (marker, body) in segments {
            bytes += [0xFF, marker, UInt8((body.count + 2) >> 8), UInt8((body.count + 2) & 0xFF)] + body
        }
        bytes += [0xFF, 0xDA, 0x00, 0x02, 0x12, 0x34, 0xFF, 0xD9]
        return Data(bytes.dropLast(cut))
    }

    /// EXIF's APP1 body: one directory of (tag, SHORT value) entries, in either byte order.
    static func exif(_ tags: [(UInt16, UInt16)], little: Bool = true) -> [UInt8] {
        func two(_ v: UInt16) -> [UInt8] { little ? [UInt8(v & 0xFF), UInt8(v >> 8)] : [UInt8(v >> 8), UInt8(v & 0xFF)] }
        func four(_ v: UInt32) -> [UInt8] {
            let big = [UInt8(v >> 24), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF)]
            return little ? big.reversed() : big
        }
        var tiff: [UInt8] = (little ? [0x49, 0x49] : [0x4D, 0x4D]) + two(42) + four(8) + two(UInt16(tags.count))
        for (tag, value) in tags { tiff += two(tag) + two(3) + four(1) + two(value) + [0, 0] }
        return [0x45, 0x78, 0x69, 0x66, 0, 0] + tiff + four(0)
    }

    /// A PNG of chunks alone (no CRC: the walk reads none).
    static func png(_ chunks: [(String, [UInt8])], ends: Bool = true) -> Data {
        var bytes: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        for (type, body) in chunks + (ends ? [("IEND", [])] : []) {
            let n = UInt32(body.count)
            bytes += [UInt8(n >> 24), UInt8(n >> 16 & 0xFF), UInt8(n >> 8 & 0xFF), UInt8(n & 0xFF)] + Array(type.utf8) + body
                + [0, 0, 0, 0]
        }
        return Data(bytes)
    }

    static func text(_ key: String, _ words: String) -> [UInt8] { Array(key.utf8) + [0] + Array(words.utf8) }
    static let xmpHead = Array("http://ns.adobe.com/xap/1.0/".utf8) + [0]
    static let gpsPointer: UInt16 = 0x8825, orientation: UInt16 = 0x0112

    // MARK: what deadwax takes

    @Test func aPictureIsToldByItsFirstBytesAsTheServerTellsIt() {
        #expect(OwnPicture.kind(of: Data([0xFF, 0xD8, 0xFF])) == .jpeg)
        #expect(OwnPicture.kind(of: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) == .png)
        for other in [Data(), Data([0xFF, 0xD8]), Data([0, 0, 0, 0x18] + Array("ftypheic".utf8)), Data("GIF89a".utf8)] {
            #expect(OwnPicture.kind(of: other) == nil)
        }
        #expect(OwnPicture.fileName(.jpeg) == "cover.jpg" && OwnPicture.fileName(.png) == "cover.png")
        #expect(OwnPicture.mime(.jpeg) == "image/jpeg" && OwnPicture.mime(.png) == "image/png")
        #expect(OwnPicture.convertsTo(nil, hasAlpha: false) == .jpeg && OwnPicture.convertsTo(.jpeg, hasAlpha: false) == .jpeg)
        #expect(OwnPicture.convertsTo(.png, hasAlpha: false) == .png && OwnPicture.convertsTo(nil, hasAlpha: true) == .png)
    }

    @Test func aJPEGsEXIFAndXMPAreReadForAPlaceAndItsTurn() {
        for little in [true, false] {
            let located = Self.jpeg([(0xE1, Self.exif([(Self.orientation, 1), (Self.gpsPointer, 26)], little: little))])
            #expect(OwnPicture.facts(located) == OwnPicture.Facts(location: true, orientation: 1))
            #expect(OwnPicture.plan(located) == .strip)
            let turned = Self.jpeg([(0xE1, Self.exif([(Self.orientation, 6)], little: little))])
            #expect(OwnPicture.facts(turned) == OwnPicture.Facts(location: false, orientation: 6))
            #expect(OwnPicture.plan(turned) == .convert, "upright by drawing it again")
        }
        let plain = Self.jpeg([(0xE0, Array("JFIF".utf8) + [0]), (0xE1, Self.exif([(Self.orientation, 1)])),
                               (0xE2, Array("ICC_PROFILE".utf8) + [0, 1, 1])])
        #expect(OwnPicture.facts(plain) == OwnPicture.Facts() && OwnPicture.plan(plain) == .asIs)
        let xmp = Self.jpeg([(0xE1, Self.xmpHead + Array("<exif:GPSLatitude>50,49.2N</exif:GPSLatitude>".utf8))])
        #expect(OwnPicture.facts(xmp).location)
        let turnOnly = Self.jpeg([(0xE1, Self.xmpHead + Array("<tiff:Orientation>1</tiff:Orientation>".utf8))])
        #expect(!OwnPicture.facts(turnOnly).location)
        // IPTC, read in APP13 alone: ImageIO's empty one is no place, nor its other datasets; each of the seven that name
        // one is - content location code and name, city, sublocation, province or state, country code and name
        let photoshop = Array("Photoshop 3.0".utf8) + [0] + Array("8BIM".utf8) + [4, 4, 0, 0]
        let iptc = { (dataset: UInt8) -> [UInt8] in [0, 0, 0, 13, 0x1C, 2, dataset, 0, 8] + Array("Brighton".utf8) }
        #expect(!OwnPicture.facts(Self.jpeg([(0xED, photoshop + [0, 0, 0, 0])])).location)
        for other: UInt8 in [5, 25, 55, 80, 105, 116, 120] {
            #expect(!OwnPicture.facts(Self.jpeg([(0xED, photoshop + iptc(other))])).location, "2:\(other)")
        }
        for place: UInt8 in [26, 27, 90, 92, 95, 100, 101] {
            #expect(OwnPicture.facts(Self.jpeg([(0xED, photoshop + iptc(place))])).location, "2:\(place)")
            let elsewhere = Self.jpeg([(0xE1, Self.xmpHead + iptc(place)), (0xFE, iptc(place)), (0xE2, iptc(place))])
            #expect(!OwnPicture.facts(elsewhere).location, "outside APP13: XMP's APP1, a comment, APP2")
        }
        // a place after the picture's data is past the walk's end; a walk that can't finish counts as a place
        #expect(!OwnPicture.facts(Self.jpeg([]) + Data(Self.xmpHead + Array("GPS".utf8))).location)
        #expect(OwnPicture.facts(Self.jpeg([(0xFE, Array("a comment".utf8))], cut: 9)).location)
        #expect(OwnPicture.facts(Data([0xFF, 0xD8, 0xFF, 0xFE, 0x40, 0x00, 0x20])).location)
        #expect(OwnPicture.facts(Self.jpeg([(0xE1, Array(Self.exif([]).prefix(10)))])).location, "EXIF cut short")
    }

    @Test func aPNGsChunksAreReadForAPlaceAndItsTurn() {
        #expect(OwnPicture.facts(Self.png([("IHDR", Array(repeating: 0, count: 13))])) == OwnPicture.Facts())
        #expect(OwnPicture.plan(Self.png([("tEXt", Self.text("Software", "Screenshot"))])) == .asIs)
        let located = Self.png([("iTXt", Self.text("XML:com.adobe.xmp", "") + [0, 0, 0, 0]
                                         + Array("<exif:GPSLongitude>0,8.4W</exif:GPSLongitude>".utf8))])
        #expect(OwnPicture.facts(located).location && OwnPicture.plan(located) == .convert, "a PNG is drawn again, no loss")
        #expect(OwnPicture.facts(Self.png([("tEXt", Self.text("Description", "Location: Brighton"))])).location)
        #expect(OwnPicture.facts(Self.png([("zTXt", Self.text("Comment", "squeezed"))])).location, "unreadable here")
        #expect(OwnPicture.facts(Self.png([("iTXt", Self.text("Comment", "") + [1, 0, 0, 0])])).location, "compressed")
        #expect(OwnPicture.facts(Self.png([("eXIf", Array(Self.exif([(Self.gpsPointer, 26)]).dropFirst(6)))])).location)
        #expect(OwnPicture.facts(Self.png([("eXIf", Array(Self.exif([(Self.orientation, 8)]).dropFirst(6)))]))
                .orientation == 8)
        #expect(OwnPicture.facts(Self.png([("IHDR", [0])], ends: false)).location, "no IEND: cut short")
        let raw = Self.text("Raw profile type exif", "\nexif\n 12\n4578696600004d4d002a00000008")
        #expect(OwnPicture.facts(Self.png([("tEXt", raw)])).location && OwnPicture.plan(Self.png([("tEXt", raw)])) == .convert,
                "ImageMagick's EXIF in hex: unreadable here")
    }

    @Test func onlyAPictureDeadwaxTakesWithNoPlaceAndNoLargerThan25MBIsSent() {
        let biggest = Self.jpeg([]) + Data(count: OwnPicture.mostBytes - Self.jpeg([]).count)
        #expect(OwnPicture.sendable(biggest) == .send(.jpeg))
        #expect(OwnPicture.sendable(biggest + Data([0])) == .refuse("That picture is larger than 25 MB, the most deadwax takes."))
        #expect(OwnPicture.sendable(Data("GIF89a".utf8))
                == .refuse("That isn't a JPEG or a PNG, the two kinds of picture deadwax takes."))
        #expect(OwnPicture.sendable(Self.jpeg([(0xE1, Self.exif([(Self.gpsPointer, 26)]))]))
                == .refuse("Couldn't take the location out of that picture, so it wasn't sent."))
        #expect(OwnPicture.sendable(Self.png([("tEXt", Self.text("Software", "Screenshot"))])) == .send(.png))
    }

    // MARK: the request, and its answers

    @Test func thePictureIsTheBodyAsItIsAndReplaceIsSentOnlyToReplace() async throws {
        let (deadwax, transport) = client()
        transport.answer("/deadwax/library/art/upload", 200,
                         #"{"written": "cover.png", "replaced": null, "removed": null, "problems": []}"#)
        let picture = Self.png([("IHDR", [1, 2, 3])])
        let saved = try await deadwax.uploadCover(path: "A/B", picture: picture, kind: .png, replace: false)
        #expect(saved == CoverFetched(written: "cover.png", replaced: nil, saysRemoved: true))
        let sent = try #require(transport.last)
        #expect(sent.method == "POST" && sent.url.path == "/deadwax/library/art/upload")
        #expect(sent.body == picture && sent.headers["Content-Type"] == "image/png" && sent.timeout == 120)
        let query = { (request: HTTPRequest) in
            (URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { "\($0.name)=\($0.value ?? "")" }
        }
        #expect(query(sent) == ["album_path=A/B"])
        _ = try await deadwax.uploadCover(path: "A/B", picture: Self.jpeg([]), kind: .jpeg, replace: true)
        #expect(query(try #require(transport.last)) == ["album_path=A/B", "replace=true"])
        #expect(transport.last?.headers["Content-Type"] == "image/jpeg")
    }

    @Test func aFailureIsSaidInTheEditorsWordsAnOlderServersAndAProxysInTheirOwn() {
        func answered(_ status: Int, _ detail: String? = nil) -> APIFailure {
            .answered(.init(status: status, method: "POST", path: "/library/art/upload", detail: detail))
        }
        for status in [404, 405] {
            #expect(OwnPicture.failure(answered(status, "Not Found"), admin: true) == "This needs deadwax 2.1.81 or later on the server.")
            #expect(OwnPicture.failure(answered(status), admin: false) == "This needs a newer deadwax - ask whoever runs it.")
        }
        #expect(OwnPicture.failure(answered(413), admin: true)
                == "A proxy in front of deadwax refused a picture this size - see Troubleshooting.")
        #expect(OwnPicture.failure(answered(413), admin: false) == "That picture is too large for this server - ask whoever runs deadwax.")
        #expect(OwnPicture.failure(answered(413, "that picture is larger than 25 MB, the most deadwax takes"), admin: false)
                == "That picture is larger than 25 MB, the most deadwax takes.")
        #expect(OwnPicture.failure(answered(415, "that isn't a JPEG or a PNG, the two kinds of picture deadwax takes"),
                                   admin: false) == "That isn't a JPEG or a PNG, the two kinds of picture deadwax takes.")
        #expect(OwnPicture.failure(answered(403), admin: false) == EditWords.noPermission)
        #expect(OwnPicture.failure(answered(500), admin: false) == nil, "may have finished: said over the page")
        #expect(OwnPicture.failure(APIFailure.other("gone"), admin: false) == nil)
        #expect(OwnPicture.readsAgain(answered(400, "this album already has cover.jpg")))
        #expect(!OwnPicture.readsAgain(answered(413)) && !OwnPicture.readsAgain(APIFailure.other("gone")))
    }

    /// 2.1.81's answers, as the route sent them (tests/test_ios_own_picture.py writes and checks the fixture).
    @Test func aSaveSaysWhatItLeftOnlyWhenItLeftSomething() throws {
        struct Kept: Decodable { let answers: [String: CoverFetched] }
        let kept = try JSONDecoder().decode(Kept.self, from: Fixtures.data("edit/own-picture-answers.json"))
        let said = kept.answers.mapValues { OwnPicture.said(after: $0) }
        let words: [String: String?] = [
            "none": nil, "removed": nil, "over": nil,
            "left": "Saved your picture as cover.jpg. The picture there before, scan001.jpg, was left in the folder.",
            "shown first": "cover.jpeg will still be the cover you see. It isn't removed.",
        ]
        #expect(said == words)
        #expect(OwnPicture.said(after: CoverFetched(written: "cover.jpg", replaced: "Cover.JPG", saysRemoved: true)) == nil,
                "written over, on a disk that doesn't tell case apart")
    }

    @Test func theQuestionsWords() {
        #expect(OwnPicture.Words.body(.jpeg, replaces: true) == "Your picture is saved in the album's folder as cover.jpg, and "
                + "the cover there now is deleted. Nothing else about the album changes. There is no undo.")
        #expect(OwnPicture.Words.body(.png, replaces: false)
                == "Your picture is saved in the album's folder as cover.png. Nothing else about the album changes.")
        #expect(OwnPicture.Words.size(width: 3000, height: 3000, bytes: 2_400_000) == "3000 × 3000 · 2 MB")
        #expect(OwnPicture.Words.size(width: 600, height: 600, bytes: 62_000) == "600 × 600 · 61 KB")
    }
}

#if canImport(ImageIO)
import CoreGraphics
import ImageIO

/// (P3a, App Design's) ImageIO's half on pictures ImageIO makes here, in Display P3 so a profile lost would show: a
/// located JPEG stripped, a turned one drawn upright, a HEIC sent as a JPEG, a PNG with see-through parts and a place in
/// its text kept a PNG - none with a location after.
@Suite struct OwnPicturePreparingTests {
    static func image(_ width: Int = 64, _ height: Int = 48, alpha: Bool = false) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.displayP3)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(red: 0.9, green: 0.2, blue: 0.1, alpha: alpha ? 0.5 : 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    static func encoded(_ image: CGImage, as type: String, _ properties: [CFString: Any] = [:]) -> Data? {
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out, type as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        return CGImageDestinationFinalize(destination) ? out as Data : nil
    }

    static func properties(_ data: Data) -> [CFString: Any] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return [:] }
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    static func ready(_ input: Data) -> OwnPicture.Ready? {
        if case .ready(let ready) = OwnPicture.prepare(input) { return ready }
        return nil
    }

    static var gps: [CFString: Any] { [kCGImagePropertyGPSDictionary: [
        kCGImagePropertyGPSLatitude: 50.82, kCGImagePropertyGPSLatitudeRef: "N",
        kCGImagePropertyGPSLongitude: 0.14, kCGImagePropertyGPSLongitudeRef: "W",
    ]] }
    static let encodesHEIC = encoded(image(), as: "public.heic") != nil

    @Test func aLocatedJPEGIsStrippedItsProfileAndSizeKept() throws {
        var camera = Self.gps
        camera[kCGImagePropertyTIFFDictionary] = [kCGImagePropertyTIFFModel: "iPhone 16 Pro"]
        camera[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifDateTimeOriginal: "2026:12:10 12:00:00"]
        let input = try #require(Self.encoded(Self.image(), as: "public.jpeg", camera))
        #expect(Self.properties(input)[kCGImagePropertyTIFFDictionary] != nil)
        #expect(Self.properties(input)[kCGImagePropertyGPSDictionary] != nil, "made with a location")
        #expect(OwnPicture.plan(input) == .strip)
        let ready = try #require(Self.ready(input))
        let source = try #require(CGImageSourceCreateWithData(input as CFData, nil))
        #expect(ready.bytes == OwnPicture.stripped(source), "the strip's own bytes: nothing drawn again")
        #expect(OwnPicture.sendable(ready.bytes) == .send(.jpeg) && !OwnPicture.facts(ready.bytes).location)
        let after = Self.properties(ready.bytes)
        #expect(after[kCGImagePropertyGPSDictionary] == nil)
        #expect(after[kCGImagePropertyProfileName] as? String == "Display P3")
        #expect(ready.width == 64 && ready.height == 48)
        // the rest of what the camera wrote goes with the place (docs/ios.md says so): its model and its date
        let exif = after[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        #expect(after[kCGImagePropertyTIFFDictionary] == nil && exif[kCGImagePropertyExifDateTimeOriginal] == nil)
    }

    @Test func aTurnedJPEGIsDrawnUprightWithNoTagItsColoursKept() throws {
        let input = try #require(Self.encoded(Self.image(), as: "public.jpeg", [kCGImagePropertyOrientation: 6]))
        #expect(OwnPicture.facts(input).orientation == 6 && OwnPicture.plan(input) == .convert)
        let ready = try #require(Self.ready(input))
        #expect(ready.kind == .jpeg && ready.width == 48 && ready.height == 64)
        let after = Self.properties(ready.bytes)
        #expect(after[kCGImagePropertyOrientation] == nil && OwnPicture.facts(ready.bytes).orientation == 1)
        #expect(after[kCGImagePropertyProfileName] as? String == "Display P3")
    }

    @Test(.enabled(if: OwnPicturePreparingTests.encodesHEIC)) func aHEICIsSentAsCoverJPGWithNoLocation() throws {
        let input = try #require(Self.encoded(Self.image(), as: "public.heic", Self.gps))
        #expect(OwnPicture.kind(of: input) == nil && OwnPicture.plan(input) == .convert)
        let ready = try #require(Self.ready(input))
        #expect(OwnPicture.fileName(ready.kind) == "cover.jpg" && ready.width == 64 && ready.height == 48)
        #expect(Self.properties(ready.bytes)[kCGImagePropertyGPSDictionary] == nil && !OwnPicture.facts(ready.bytes).location)
    }

    @Test func aPNGWithSeeThroughPartsAndAPlaceInItsTextStaysAPNGWithNone() throws {
        let words = [kCGImagePropertyPNGDictionary: [kCGImagePropertyPNGDescription: "Location: Brighton"]]
        let input = try #require(Self.encoded(Self.image(alpha: true), as: "public.png", words))
        #expect(OwnPicture.facts(input).location && OwnPicture.plan(input) == .convert)
        let ready = try #require(Self.ready(input))
        let after = Self.properties(ready.bytes)
        #expect(ready.kind == .png && after[kCGImagePropertyHasAlpha] as? Bool == true)
        #expect(!OwnPicture.facts(ready.bytes).location)
    }

    /// (App Design, P3a) What a redraw makes never trips the walk - so a picture the walk thinks located, rightly or not,
    /// ends sent, never refused for ever: the rotated JPEG's, the HEIC's and the PNG's, each passing `sendable` as drawn.
    @Test func whatARedrawMakesAlwaysPassesTheLastWord() throws {
        let turned = try #require(Self.encoded(Self.image(), as: "public.jpeg", [kCGImagePropertyOrientation: 6]))
        let png = try #require(Self.encoded(Self.image(alpha: true), as: "public.png"))
        var made = [(turned, OwnPicture.Kind.jpeg), (png, .png)]
        if Self.encodesHEIC { made.append((try #require(Self.encoded(Self.image(), as: "public.heic", Self.gps)), .jpeg)) }
        for (input, kind) in made {
            let source = try #require(CGImageSourceCreateWithData(input as CFData, nil))
            let drawn = try #require(OwnPicture.drawn(source, from: OwnPicture.kind(of: input)))
            #expect(OwnPicture.facts(drawn) == OwnPicture.Facts() && OwnPicture.sendable(drawn) == .send(kind))
        }
    }

    @Test func aPlaceInIPTCOrAnEXIFTheWalkCantReadIsStrippedThenSent() throws {
        let city = [kCGImagePropertyIPTCDictionary: [kCGImagePropertyIPTCCity: "Brighton"]]
        let located = try #require(Self.encoded(Self.image(), as: "public.jpeg", city))
        #expect(OwnPicture.facts(located).location && OwnPicture.plan(located) == .strip, "ImageIO's own IPTC, read")
        let ready = try #require(Self.ready(located))
        #expect(Self.properties(ready.bytes)[kCGImagePropertyIPTCDictionary] == nil && !OwnPicture.facts(ready.bytes).location)
        // an EXIF cut short (a guess, not a place) is stripped all the same, and sent
        var bytes = [UInt8](try #require(Self.encoded(Self.image(), as: "public.jpeg")))
        bytes.insert(contentsOf: [0xFF, 0xE1, 0, 12, 0x45, 0x78, 0x69, 0x66, 0, 0, 0x4D, 0x4D, 0, 42], at: 2)
        let guessed = Data(bytes)
        #expect(OwnPicture.facts(guessed).location && OwnPicture.plan(guessed) == .strip)
        #expect(Self.ready(guessed).map { OwnPicture.sendable($0.bytes) } == .send(.jpeg))
    }

    @Test func aPlainPictureIsSentByteForByteAndAnythingUnreadableIsSaidSo() throws {
        // its camera and date with it (docs/ios.md): only a place is ever taken out
        let camera: [CFString: Any] = [kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "iPhone 16 Pro"],
                                       kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:10 12:00:00"]]
        let plain = try #require(Self.encoded(Self.image(), as: "public.jpeg", camera))
        #expect(OwnPicture.plan(plain) == .asIs && Self.ready(plain)?.bytes == plain)
        #expect(Self.properties(plain)[kCGImagePropertyTIFFDictionary] != nil)
        #expect(OwnPicture.prepare(Data("not a picture".utf8)) == .refused("Couldn't read that picture."))
    }
}
#endif
