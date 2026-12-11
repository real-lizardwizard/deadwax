import Foundation

/// (P3b - notes/ios.md "A playlist's picture, P3b") A picture of your own on a playlist of yours, kept in Navidrome:
/// deadwax 3.0.1's POST /navidrome/playlists/{id}/picture (the body the picture), .../picture/remove, GET .../picture
/// (whether it has one, asked as Edit opens) and POST /me/navidrome_key (your password, once, for the key deadwax sets it
/// with). Pure: what Edit's Picture box offers, what each answer leaves, Done's order, and the words. The picture is
/// made ready as an album's is (OwnPicture.prepare `within: .playlist`).
public enum PlaylistPicture {
    /// Whether Edit has the box at all: logins on and a Navidrome sign-in. Logins off, or break-glass, have no Navidrome
    /// account of their own to set it as (the routes' 409 `off` and `break_glass`).
    public static func offered(_ access: Access) -> Bool { access.loginsOn && !access.isBreakGlass }

    /// What GET .../picture said as Edit opened - or a send since.
    public enum Known: Sendable, Equatable {
        /// Not answered yet: Done waits for it.
        case asking
        case has(Bool)
        /// deadwax holds no key for you: Done asks for your password before anything is sent.
        case needsPassword
        /// Navidrome didn't answer that one question: sent without asking (a 409 then asks).
        case noAnswer
        /// No picture here this run, said in the buttons' place: Navidrome before 0.61, deadwax before 3.0.1, logins off.
        case unavailable(String)

        /// A picture may be chosen and sent - all but `unavailable`.
        public var takes: Bool { if case .unavailable = self { false } else { true } }
        /// Your password kept for the key: sent without asking again.
        public var keyKept: Known { self == .needsPassword ? .noAnswer : self }
    }

    /// A change Done sends.
    public enum Change: Sendable, Equatable {
        case set(Data, OwnPicture.Kind)
        case remove
    }

    /// GET .../picture's answer: `{"has_picture": true | false | null}`, and from 3.0.3 why a null - `unknown`. A null with
    /// none (3.0.1, 3.0.2) is no key kept, and an `unknown` this app doesn't know is no answer (App Design's).
    public struct Asked: Decodable, Sendable, Equatable {
        public let has: Bool?
        public let unknown: String?

        enum CodingKeys: String, CodingKey {
            case has = "has_picture"
            case unknown
        }

        public init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            has = fields.looseField(Bool.self, .has)
            // one there that isn't a string is no answer too (App Design's), never no key
            let there = fields.contains(.unknown) && (try? fields.decodeNil(forKey: .unknown)) == false
            unknown = fields.looseField(String.self, .unknown) ?? (there ? "" : nil)
        }

        public func known(seesDetail: Bool) -> Known {
            if let has { return .has(has) }
            switch unknown {
            case nil, "needs_password": return .needsPassword
            case "too_old": return .unavailable(Words.navidromeTooOld(runs: seesDetail))
            default: return .noAnswer
            }
        }
    }

    /// The GET failed: an older deadwax's route-less 404 says so; anything else, sent without asking.
    public static func known(after error: any Error, seesDetail: Bool) -> Known {
        olderDeadwax(error) ? .unavailable(Words.tooOld(runs: seesDetail)) : .noAnswer
    }

    /// Remove Picture: while a picture is chosen (it puts that down), and while the playlist may have one of its own.
    public static func removes(_ known: Known, pending: Change?) -> Bool {
        if let pending { return pending != .remove }
        switch known {
        case .has(true), .needsPassword, .noAnswer: return true
        case .asking, .has(false), .unavailable: return false
        }
    }

    /// What a send that didn't work leaves.
    public enum Failed: Sendable, Equatable {
        /// 409 `needs_password`: your password asked for (the server's words heading it), then the picture sent again.
        case askPassword(String)
        /// Said under the box, Edit open - the picture chosen `kept` for Done to send again, or put down.
        case say(String, kept: Bool)
        /// The box's buttons gone for the run, these words in their place.
        case unavailable(String)
        /// Unanswered (a 504, a timeout or a connection lost on the way, deadwax's 502 with no idea): can't tell - said,
        /// the picture kept for Done to send again, and every cover of it asked again (App Design's cut: no ask after it).
        case check
        /// It changed, and only the read after it failed (SAVED_UNREAD): the playlist read again.
        case landed
        /// A 404 in deadwax's words: the playlist is gone.
        case gone
        /// A 401: the sign-in says it.
        case signedOut
    }

    public static func failed(_ error: any Error, seesDetail: Bool) -> Failed {
        guard case .answered(let answer)? = error as? APIFailure else {
            // nothing came back: it may have landed - unless no connection was made (the review's 3), said as offline
            if case .offline(let none)? = error as? APIFailure, !none.lost {
                return .say(ErrorWords.notice("", error, admin: seesDetail), kept: true)
            }
            return .check
        }
        let detail = ErrorWords.trim(answer.detail ?? "")
        switch answer.status {
        case 401:
            return .signedOut
        case 409 where answer.kind == "needs_password":
            return .askPassword(ErrorWords.asSentence(detail))
        case 409 where answer.kind == "off" || answer.kind == "break_glass":
            return .unavailable(ErrorWords.notice("", error, admin: seesDetail))
        case 404, 405:
            if olderDeadwax(error) { return .unavailable(Words.tooOld(runs: seesDetail)) }
            return answer.status == 404 ? .gone : .say(ErrorWords.notice("", error, admin: seesDetail), kept: true)
        case 501:
            return .unavailable(Words.navidromeTooOld(runs: seesDetail))
        case 413 where detail.isEmpty:
            return .say(OwnPicture.Words.proxyRefused(runs: seesDetail), kept: false)
        case 400, 413, 415:
            return .say(ErrorWords.notice("", error, admin: seesDetail), kept: false)
        case 502 where ErrorWords.same(detail, Words.savedUnread):
            return .landed
        case 502 where ErrorWords.same(detail, Words.unknown), 504:
            return .check
        default:
            return .say(ErrorWords.notice("", error, admin: seesDetail), kept: true)
        }
    }

    /// FastAPI's own 404 or 405 - "Not Found", or no words: a deadwax with no such route, one before 3.0.1.
    static func olderDeadwax(_ error: any Error) -> Bool {
        guard let answer = (error as? APIFailure)?.answer, answer.status == 404 || answer.status == 405 else { return false }
        let words = ErrorWords.trim(answer.detail ?? "")
        return words.isEmpty || words.caseInsensitiveCompare("Not Found") == .orderedSame
            || words.caseInsensitiveCompare("Method Not Allowed") == .orderedSame
    }

    /// A rev made here, deadwax's `picture_rev`'s shape (16 hex digits), for a change not answered with one.
    public static func madeRev() -> String {
        String(format: "%016llx", UInt64.random(in: .min ... .max))
    }

    /// (The review's 1) A cover asked for again: never kept on the disk once its picture changed here (`rev`, CoverRevs'),
    /// as Navidrome may still send its old copy under an id that didn't move.
    public static func coverAsked(_ request: HTTPRequest, rev: String) -> HTTPRequest {
        var asked = request
        asked.mayKeepOnDisk = rev.isEmpty
        return asked
    }

    /// (The second read's) One asked for with the disk allowed whose picture changed here before its answer: what the
    /// transport kept of it is let go again - by the rev alone (a cover called off by a scroll keeps a good one).
    public static func keptStale(_ asked: HTTPRequest, rev: String) -> Bool { asked.mayKeepOnDisk && !rev.isEmpty }

    /// Done with a picture chosen as it was pressed (PlaylistPageModel.done, its steps passed in): the question waited on;
    /// nothing sent (`refused`) once the box can't take it or deadwax can't be reached; your password first where no key
    /// is kept (`.first`); then the rest when it changed (`saveRest` nil once saved, else Done ends) and the picture.
    @MainActor
    public static func done<Outcome>(known: () -> Known, pending: () -> Change?, restChanged: Bool, online: Bool,
                                     answered: () async -> Void, saveRest: () async -> Outcome?,
                                     askPassword: () -> Outcome, refused: (String?) -> Outcome,
                                     send: (Change, Bool) async -> Outcome) async -> Outcome {
        if known() == .asking { await answered() }
        guard known().takes, let change = pending() else { return refused(nil) }
        guard online else { return refused(ErrorWords.said(text: ErrorWords.offline, advice: ErrorWords.offlineAdvice)) }
        if known() == .needsPassword { return askPassword() }
        if restChanged, let ended = await saveRest() { return ended }
        return await send(change, restChanged)
    }

    /// What the key route's refusal leaves the password sheet.
    public enum KeyFailed: Sendable, Equatable {
        /// Said under the field, the sheet open - the field `emptied` when the password was wrong.
        case say(String, emptied: Bool)
        /// The sheet goes; the box says these words in its buttons' place for the run.
        case unavailable(String)
        case signedOut
    }

    public static func keyFailed(_ error: any Error, seesDetail: Bool) -> KeyFailed {
        guard case .answered(let answer)? = error as? APIFailure else {
            return .say(ErrorWords.notice("", error, admin: seesDetail), emptied: false)
        }
        if answer.status == 401 { return .signedOut }
        if olderDeadwax(error) { return .unavailable(Words.tooOld(runs: seesDetail)) }
        if answer.status == 409, answer.kind == "off" || answer.kind == "break_glass" {
            return .unavailable(ErrorWords.notice("", error, admin: seesDetail))
        }
        return .say(ErrorWords.notice("", error, admin: seesDetail), emptied: answer.kind == "not_your_password")
    }

    public enum Words {
        public static let heading = "Picture"
        public static let remove = "Remove picture"
        /// The line under the buttons (iPlaylistEdit) - and on the Mac, whose cover takes a drop, `dropNone` (its board's).
        public static let none = "With none, it shows its albums' covers."
        public static let dropNone = "Or drop a picture on it. With none, it shows its albums' covers."
        /// src/routes/navidrome.py PICTURE_TOO_LARGE.
        public static let tooLarge = "That picture is too large - a playlist's picture has to be under 10 MB."
        /// src/routes/navidrome.py PICTURE_TOO_OLD and PICTURE_TOO_OLD_WHY.
        public static let navidromeTooOld = "This Navidrome is too old to keep a playlist's picture."
        public static let navidromeTooOldWhy = "Navidrome has no address for a playlist's picture - it needs Navidrome "
            + "0.61 or later."
        /// src/playlists.py SAVED_UNREAD, and src/routes/navidrome.py PICTURE_UNKNOWN: deadwax's two 502s.
        static let savedUnread = "Saved - but Navidrome didn't answer when deadwax asked for the playlist again."
        static let unknown = "Navidrome answered in a way deadwax doesn't know, so it can't tell whether the picture "
            + "changed."
        public static let savedRest = "Everything else is saved - not the picture."
        public static let cantTell = "deadwax didn't hear back, so it can't tell whether your picture was saved. Choose "
            + "Done to send it again, or Cancel to look."
        // the password, asked once (the sheet)
        public static let keyTitle = "Your password"
        public static let keyFirst = "Your Navidrome password, asked once so deadwax can set playlist pictures for you."
        public static let keyNote = "The one you sign in to deadwax with. It isn't kept on this device."
        public static let keyField = "Password"
        public static let keyContinue = "Continue"
        public static let keyChecking = "Checking…"

        /// (App Design's) A picture made smaller to fit, and its size now.
        public static func smaller(width: Int, height: Int) -> String {
            "Made smaller to fit Navidrome's 10 MB limit: \(TrackInspector.pixels(width: width, height: height))."
        }

        /// What a picture that didn't go says, after the rest of Edit was saved by the same Done.
        public static func failed(_ why: String, restSaved: Bool) -> String { restSaved ? "\(savedRest) \(why)" : why }

        public static func navidromeTooOld(runs: Bool) -> String {
            runs ? "\(navidromeTooOld) (\(navidromeTooOldWhy))" : navidromeTooOld
        }

        public static func tooOld(runs: Bool) -> String {
            runs ? "Pictures for playlists need deadwax 3.0.1 or later on the server."
                : "Pictures for playlists need a newer deadwax - ask whoever runs it."
        }
    }
}

/// A picture set or taken away: the playlist as it reads now, and deadwax's `picture_rev` - new with every change, in
/// these answers alone - which the covers of it on this device are asked again under (`has_picture` is what was sent).
public struct PlaylistPictureSaved: Decodable, Sendable, Equatable {
    public let answer: PlaylistWithSongs
    public let rev: String

    enum CodingKeys: String, CodingKey {
        case rev = "picture_rev"
    }

    public init(from decoder: any Decoder) throws {
        answer = try PlaylistWithSongs(from: decoder)
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        rev = fields.looseField(String.self, .rev).flatMap { $0.isEmpty ? nil : $0 } ?? PlaylistPicture.madeRev()
    }
}

/// The password sheet's field, and what it sends (src/routes/own_password.py KeyBody: `extra="forbid"`, the password and
/// nothing else). Says nothing of it when printed, dumped or logged.
public struct NavidromeKeyForm: Encodable, Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible,
                                CustomReflectable {
    public var password: String

    public init(password: String = "") {
        self.password = password
    }

    public var description: String { "NavidromeKeyForm(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension DeadwaxClient {
    /// Whether a playlist of yours has a picture of its own, as Edit opens (GET .../picture).
    public func playlistPicture(id: String) async throws -> PlaylistPicture.Asked {
        try await call(Routes.playlistPicture, path: ["playlist_id": id])
    }

    /// A picture of your own on a playlist of yours: the body its bytes as they are, never JSON.
    public func setPlaylistPicture(id: String, picture: Data, kind: OwnPicture.Kind) async throws -> PlaylistPictureSaved {
        var built = request(Routes.setPlaylistPicture, path: ["playlist_id": id])
        built.body = picture
        built.headers["Content-Type"] = OwnPicture.mime(kind)
        return try decode(PlaylistPictureSaved.self, try await answer(built))
    }

    /// The playlist's own picture taken away: it shows its albums' covers again.
    public func removePlaylistPicture(id: String) async throws -> PlaylistPictureSaved {
        try await call(Routes.removePlaylistPicture, path: ["playlist_id": id])
    }

    /// Your password, for the key deadwax keeps to set playlist pictures as you - nothing of it kept here.
    public func keepNavidromeKey(_ form: NavidromeKeyForm) async throws {
        // its answer, `{"kept": true}`, read for its shape alone
        _ = try await call(Routes.navidromeKey, as: [String: Bool].self, sending: form)
    }
}
