import Foundation

/// (P3a - notes/ios.md "A cover from a picture of your own (P3a)") A picture of your own as an album's cover, sent as it
/// is to `POST /library/art/upload` (deadwax 2.1.81): what deadwax takes, what is done to a picture before it goes, and
/// the words. Pure - the bytes read by hand; ImageIO's half, which changes them, is OwnPicturePreparing.swift. A location
/// never leaves the device: `sendable` reads the very bytes to be sent, last, and refuses any that carry one.
public enum OwnPicture {
    /// What deadwax takes, told by the first bytes as the server tells it (src/retag.py uploaded_picture_type).
    public enum Kind: Sendable, Equatable { case jpeg, png }

    /// Sent byte for byte; its metadata taken out, its pixels untouched (a JPEG carrying a place); or drawn again -
    /// anything deadwax doesn't take, a PNG carrying a place, one turned by a tag (drawn upright: App Design, P3a).
    public enum Plan: Sendable, Equatable { case asIs, strip, convert }

    /// The bytes to send, or why none are.
    public enum Checked: Sendable, Equatable { case send(Kind), refuse(String) }

    /// What a picture's metadata says: whether it carries a place - or may (a walk that can't finish counts, so nothing
    /// is sent on a guess) - and its EXIF orientation (1: upright).
    public struct Facts: Sendable, Equatable {
        public var location = false
        public var orientation = 1
    }

    /// src/routes/library.py's COVER_UPLOAD_MAX_BYTES.
    public static let mostBytes = 25 * 1024 * 1024
    /// A JPEG drawn again (App Design's).
    public static let quality = 0.92

    /// (P3b) Where a picture goes: the most it may be, its words for one larger, and - a playlist's alone (App Design's)
    /// - the longer side one over the most is drawn again at, sent if that fits. An album's cover is never made smaller.
    public struct Limit: Sendable, Equatable {
        public let most: Int
        public let tooLarge: String
        public let side: Int?

        /// 2.1.81's album cover.
        public static let cover = Limit(most: OwnPicture.mostBytes, tooLarge: OwnPicture.Words.tooLarge, side: nil)
        /// 3.0.1's playlist picture (src/routes/navidrome.py PICTURE_MAX_BYTES and PICTURE_TOO_LARGE).
        public static let playlist = Limit(most: 10_000_000 - 1024, tooLarge: PlaylistPicture.Words.tooLarge, side: 3000)
    }

    public static func kind(of bytes: Data) -> Kind? {
        if bytes.starts(with: [0xFF, 0xD8, 0xFF]) { return .jpeg }
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) { return .png }
        return nil
    }

    public static func fileName(_ kind: Kind) -> String { kind == .jpeg ? "cover.jpg" : "cover.png" }
    public static func mime(_ kind: Kind) -> String { kind == .jpeg ? "image/jpeg" : "image/png" }

    public static func plan(_ bytes: Data) -> Plan {
        guard let kind = kind(of: bytes) else { return .convert }
        let facts = facts(bytes)
        if facts.orientation != 1 { return .convert }
        guard facts.location else { return .asIs }
        return kind == .jpeg ? .strip : .convert
    }

    /// A picture drawn again: a PNG stays one (no loss), as does one with see-through parts; anything else a JPEG.
    public static func convertsTo(_ source: Kind?, hasAlpha: Bool) -> Kind { source == .png || hasAlpha ? .png : .jpeg }

    /// The last word before a picture is sent: one deadwax takes, at most `limit.most` (an album's: none made smaller -
    /// App Design), and carrying no place.
    public static func sendable(_ bytes: Data, within limit: Limit = .cover) -> Checked {
        guard let kind = kind(of: bytes) else { return .refuse(Words.notAPicture) }
        if bytes.count > limit.most { return .refuse(limit.tooLarge) }
        return facts(bytes).location ? .refuse(Words.locationStayed) : .send(kind)
    }

    public static func facts(_ data: Data) -> Facts {
        switch kind(of: data) {
        case .jpeg: return jpeg([UInt8](data))
        case .png: return png([UInt8](data))
        case nil: return Facts()
        }
    }

    /// A JPEG to its end, scan by scan: EXIF (a GPS pointer, the orientation), a place's words in APP1-15 (an ICC
    /// profile aside), APP13's IPTC (`iptcPlace` - ImageIO writes an empty one into every JPEG it makes), and after EOI
    /// nothing but zeros - a second picture there (an iPhone's gain map, a motion photo's video) counts as a place.
    static func jpeg(_ b: [UInt8]) -> Facts {
        var facts = Facts(), at = 2
        while true {
            if b[at...].starts(with: [0xFF, 0xD9]) { facts.location = facts.location || b[(at + 2)...].contains { $0 != 0 }; return facts }
            guard at + 4 <= b.count, b[at] == 0xFF else { return Facts(location: true) }
            let marker = b[at + 1]
            if marker == 0xFF { at += 1; continue }
            if (0xD0...0xD7).contains(marker) || marker == 0x01 { at += 2; continue }
            let length = Int(b[at + 2]) << 8 | Int(b[at + 3])
            guard length >= 2, at + 2 + length <= b.count else { return Facts(location: true) }
            let body = b[(at + 4)..<(at + 2 + length)]
            if marker == 0xE1, body.starts(with: [0x45, 0x78, 0x69, 0x66, 0, 0]) {
                guard let exif = exif(Array(body.dropFirst(6))) else { return Facts(location: true) }
                facts.location = facts.location || exif.gps
                facts.orientation = exif.orientation
            } else if marker == 0xE1 || marker == 0xED {
                facts.location = facts.location || (marker == 0xE1 ? names(body) : iptcPlace(body))
            }
            if (0xE2...0xEF).contains(marker), !body.starts(with: "ICC_PROFILE".utf8), names(body) { facts.location = true }
            at += 2 + length
            // a scan's data, to the next marker: FF 00 and a restart (FF D0-D7) are its own - a progressive JPEG has many
            while marker == 0xDA, at + 1 < b.count, b[at] != 0xFF || b[at + 1] == 0 || b[at + 1] & 0xF8 == 0xD0 { at += 1 }
        }
    }

    /// A PNG's chunks: eXIf as a JPEG's EXIF, and its words (tEXt, iTXt) for a place's. zTXt, a compressed iTXt and a raw
    /// profile (ImageMagick's EXIF or IPTC, in hex) can't be read here, so each counts as one - and, as after a JPEG's
    /// EOI, anything but zeros after IEND.
    static func png(_ b: [UInt8]) -> Facts {
        var facts = Facts(), at = 8
        while at + 12 <= b.count {
            let length = b[at..<(at + 4)].reduce(0) { $0 << 8 | Int($1) }
            let type = String(decoding: b[(at + 4)..<(at + 8)], as: UTF8.self)
            guard at + 12 + length <= b.count else { break }
            let body = b[(at + 8)..<(at + 8 + length)]
            switch type {
            case "IEND": facts.location = facts.location || b[(at + 12 + length)...].contains { $0 != 0 }; return facts
            case "eXIf":
                guard let exif = exif(Array(body)) else { return Facts(location: true) }
                facts.location = facts.location || exif.gps
                facts.orientation = exif.orientation
            case "zTXt": facts.location = true
            case "tEXt", "iTXt":
                let flag = body.firstIndex(of: 0).map { $0 + 1 < body.endIndex ? body[$0 + 1] : 1 } ?? 1
                facts.location = facts.location || names(body) || (type == "iTXt" && flag != 0)
                    || body.starts(with: "Raw profile type".utf8)
            default: break
            }
            at += 12 + length
        }
        return Facts(location: true)
    }

    /// EXIF's first directory (TIFF's IFD0, in either byte order): whether it points to GPS's, and the orientation.
    static func exif(_ t: [UInt8]) -> (gps: Bool, orientation: Int)? {
        guard t.count >= 8, t[0] == t[1], t[0] == 0x49 || t[0] == 0x4D else { return nil }
        func number(_ at: Int, _ size: Int) -> Int? {
            guard at >= 0, at + size <= t.count else { return nil }
            let read = Array(t[at..<(at + size)])
            let ordered: [UInt8] = t[0] == 0x49 ? read.reversed() : read
            return ordered.reduce(0) { $0 << 8 | Int($1) }
        }
        guard let first = number(4, 4), let count = number(first, 2) else { return nil }
        var gps = false, orientation = 1
        for entry in 0..<count {
            guard let tag = number(first + 2 + entry * 12, 2) else { return nil }
            if tag == 0x8825 { gps = true }
            if tag == 0x0112 { orientation = number(first + 2 + entry * 12 + 8, 2) ?? 1 }
        }
        return (gps, orientation)
    }

    /// IPTC's datasets naming a place: record 2's content location (26, 27), city (90), sublocation (92), state (95) and
    /// country (100, 101), each begun 0x1C 0x02 and its number - looked for anywhere in APP13, never parsed.
    static func iptcPlace(_ body: ArraySlice<UInt8>) -> Bool {
        body.indices.dropLast(2).contains { (at: Int) -> Bool in
            body[at] == 0x1C && body[at + 1] == 2 && [26, 27, 90, 92, 95, 100, 101].contains(body[at + 2])
        }
    }

    /// Words naming a place, in XMP, IPTC or a PNG's text: GPS's (exif:GPSLatitude…), IPTC's Location (and
    /// LocationCreated, LocationShown), and City, State and Country (Photoshop's, IPTC's CountryCode).
    static let placeWords = ["GPS", "Location", "City", "State", "Country"].map { Array($0.utf8) }

    static func names(_ body: ArraySlice<UInt8>) -> Bool {
        placeWords.contains { (word: [UInt8]) -> Bool in
            body.count >= word.count && (body.startIndex...(body.endIndex - word.count)).contains { (at: Int) -> Bool in
                body[at..<(at + word.count)].elementsEqual(word) { $0 | 0x20 == $1 | 0x20 }   // any case: DJI's GpsLatitude
            }
        }
    }

    /// What a send that didn't work says - nil for one that may have gone ahead with nothing more to say (no answer, a 5xx
    /// without deadwax's words: maybe finished, the folder read again). A server before 2.1.81 has no such route (a 404,
    /// or a 405 by its method; the route itself raises neither), and a proxy's own 413 carries no words of deadwax's.
    public static func failure(_ error: any Error, admin: Bool) -> String? {
        if case .answered(let answer)? = error as? APIFailure {
            if answer.status == 404 || answer.status == 405 { return Words.tooOld(runs: admin) }
            if answer.status == 413, ErrorWords.trim(answer.detail ?? "").isEmpty { return Words.proxyRefused(runs: admin) }
        }
        return EditWords.writeFailure(error, failed: RetagWords.coverFailed, admin: admin)
    }

    /// A refusal after which the folder is read again: a 400 (a cover there since the read, say), so the next question
    /// asks as it now stands.
    public static func readsAgain(_ error: any Error) -> Bool {
        if case .answered(let answer)? = error as? APIFailure { return answer.status == 400 }
        return false
    }

    /// What a save says under the button - nil: nothing, the new cover says it. The answer's problems (another cover
    /// still shown first, the old one left where it was); else, on a replace that removed nothing and wrote over nothing,
    /// that the picture there before is still in the folder - one not named as a cover, which deadwax keeps without a
    /// word (App Design, P3a). 2.1.81's fields: written, replaced, removed, problems.
    public static func said(after fetched: CoverFetched) -> String? {
        if !fetched.problems.isEmpty {
            return fetched.problems.map { RetagWords.stillShownAfter($0, written: fetched.written) }.joined(separator: " ")
        }
        let written = fetched.written ?? "", before = fetched.replaced ?? ""
        guard fetched.saysRemoved, !before.isEmpty, !written.isEmpty, (fetched.removed ?? "").isEmpty,
              before.lowercased() != written.lowercased() else { return nil }
        return Words.keptBefore(before, written: written)
    }

    public enum Words {
        public static let choose = "Choose a picture…"
        public static let photoLibrary = "Photo library"
        public static let chooseFile = "Choose file…"
        public static let replaceTitle = "Replace the cover?"
        public static let useTitle = "Use this picture?"
        public static let coverNow = "The cover now"
        public static let yourPicture = "Your picture"
        public static let replace = "Replace cover"
        public static let save = "Save as cover"
        public static let cancel = "Cancel"
        /// The Mac's line under its buttons (the board's "or paste one" left out: notes/ios.md).
        public static let drop = "Or drop a picture on the cover. JPEG or PNG."

        public static func body(_ kind: Kind, replaces: Bool) -> String {
            let saved = "Your picture is saved in the album's folder as \(fileName(kind))"
            return replaces ? "\(saved), and the cover there now is deleted. Nothing else about the album changes. There "
                + "is no undo." : "\(saved). Nothing else about the album changes."
        }

        public static func size(width: Int, height: Int, bytes: Int) -> String {
            "\(TrackInspector.pixels(width: width, height: height)) · \(TrackInspector.pictureBytes(Double(bytes)))"
        }

        public static let tooLarge = "That picture is larger than \(mostBytes / (1024 * 1024)) MB, the most deadwax takes."
        public static let notAPicture = "That isn't a JPEG or a PNG, the two kinds of picture deadwax takes."
        public static let unreadable = "Couldn't read that picture."
        public static let notFromLibrary = "Couldn't get that picture from your photo library."
        public static let locationStayed = "Couldn't take the location out of that picture, so it wasn't sent."
        public static let elsewhere = "The album's folder changed, so that picture wasn't used - choose it again."

        public static func tooOld(runs: Bool) -> String {
            runs ? "This needs deadwax 2.1.81 or later on the server." : "This needs a newer deadwax - ask whoever runs it."
        }

        public static func proxyRefused(runs: Bool) -> String {
            runs ? "A proxy in front of deadwax refused a picture this size - see Troubleshooting."
                : "That picture is too large for this server - ask whoever runs deadwax."
        }

        public static func saved(_ name: String) -> String { "Saved your picture as \(name)." }

        public static func keptBefore(_ name: String, written: String) -> String {
            "Saved your picture as \(written). The picture there before, \(name), was left in the folder."
        }
    }
}
