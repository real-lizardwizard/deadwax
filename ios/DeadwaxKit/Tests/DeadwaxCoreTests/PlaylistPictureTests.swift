import Foundation
import Testing
@testable import DeadwaxCore

/// (P3b - notes/ios.md "A playlist's picture, P3b") A playlist's picture of your own: where Edit offers it, what
/// GET .../picture says, every answer a set or a remove can have (the server's own words, src/routes/navidrome.py), Done's
/// order (the review's 7), a changed cover kept off the disk, the key route's answers, the password that says nothing of itself, the client's
/// four calls, and the 10 MB limit (tests/test_ios_playlist_picture.py holds the words and numbers to the server's).
@Suite struct PlaylistPictureTests {
    static let path = "/deadwax/navidrome/playlists/pl1/picture"

    static func answered(_ status: Int, _ json: String, path: String = path) -> APIFailure {
        APIFailure.answered(HTTPResponse(status: status, body: Data(json.utf8)),
                            to: HTTPRequest(method: "POST", url: URL(string: "http://192.168.3.20:8090\(path)")!))
    }

    static func access(_ user: String, on: Bool) -> Access {
        Access(user: user, permissions: [], on: on, unverified: false, admin: false)
    }

    static let tooOld = "This Navidrome is too old to keep a playlist's picture."
    static let tooOldWhy = "Navidrome has no address for a playlist's picture - it needs Navidrome 0.61 or later."

    // MARK: where, and what it knows

    @Test func onlyANavidromeSignInHasTheBox() {
        #expect(PlaylistPicture.offered(Self.access("ethan", on: true)))
        #expect(!PlaylistPicture.offered(Self.access("local", on: false)), "logins off: no account of your own")
        #expect(!PlaylistPicture.offered(Self.access(Access.breakGlassUser, on: true)), "break-glass: none either")
    }

    @Test func theAskAsEditOpensSaysWhichOfFourItIs() throws {
        func known(_ json: String, runs: Bool = false) throws -> PlaylistPicture.Known {
            try JSONDecoder().decode(PlaylistPicture.Asked.self, from: Data(json.utf8)).known(seesDetail: runs)
        }
        #expect(try known(#"{"has_picture": true}"#) == .has(true))
        #expect(try known(#"{"has_picture": false}"#) == .has(false))
        // 3.0.3's reasons for a null - and a null with none (3.0.1, 3.0.2) is no key kept
        #expect(try known(#"{"has_picture": null, "unknown": "needs_password"}"#) == .needsPassword)
        #expect(try known(#"{"has_picture": null}"#) == .needsPassword)
        #expect(try known(#"{"has_picture": null, "unknown": "no_answer"}"#) == .noAnswer)
        // too old: Navidrome's words, and why to whoever runs deadwax - as the 501 says them
        #expect(try known(#"{"has_picture": null, "unknown": "too_old"}"#) == .unavailable(Self.tooOld))
        #expect(try known(#"{"has_picture": null, "unknown": "too_old"}"#, runs: true)
                == .unavailable("\(Self.tooOld) (\(Self.tooOldWhy))"))
        // read leniently: a reason this app doesn't know, or one of another type, is no answer (App Design's 1 - the
        // review's nit); a null reason is none; a known answer wins
        #expect(try known(#"{"has_picture": null, "unknown": "something_new"}"#) == .noAnswer)
        #expect(try known(#"{"has_picture": null, "unknown": 7}"#) == .noAnswer)
        #expect(try known(#"{"has_picture": null, "unknown": null}"#) == .needsPassword)
        #expect(try known(#"{"has_picture": true, "unknown": "too_old"}"#) == .has(true))
        #expect(try known(#"{"has_picture": "yes"}"#) == .needsPassword)
        // an older deadwax has no route: its own 404; anything else failing is no answer, sent without asking
        let none = Self.answered(404, #"{"detail":"Not Found"}"#)
        #expect(PlaylistPicture.known(after: none, seesDetail: true)
                == .unavailable("Pictures for playlists need deadwax 3.0.1 or later on the server."))
        #expect(PlaylistPicture.known(after: none, seesDetail: false)
                == .unavailable("Pictures for playlists need a newer deadwax - ask whoever runs it."))
        #expect(PlaylistPicture.known(after: Self.answered(404, #"{"detail":"That playlist isn't there any more."}"#),
                                      seesDetail: true) == .noAnswer)
        #expect(PlaylistPicture.known(after: URLError(.timedOut), seesDetail: true) == .noAnswer)
    }

    @Test func removeShowsWhileThereMayBeOneToTakeAway() {
        let png = PlaylistPicture.Change.set(Data([1]), .png)
        #expect(PlaylistPicture.removes(.has(true), pending: nil))
        #expect(!PlaylistPicture.removes(.has(false), pending: nil))
        // (App Design's 2) on a null too - but not when Navidrome can't keep one
        #expect(PlaylistPicture.removes(.needsPassword, pending: nil) && PlaylistPicture.removes(.noAnswer, pending: nil))
        #expect(!PlaylistPicture.removes(.unavailable(Self.tooOld), pending: nil))
        #expect(!PlaylistPicture.removes(.asking, pending: nil))
        // a picture chosen: Remove puts it down; Remove pressed: once
        #expect(PlaylistPicture.removes(.has(false), pending: png))
        #expect(!PlaylistPicture.removes(.has(true), pending: .remove))
    }

    // MARK: a set's or a remove's answer

    @Test func everyRefusalLeavesWhatItShould() {
        func failed(_ status: Int, _ json: String, runs: Bool = false) -> PlaylistPicture.Failed {
            PlaylistPicture.failed(Self.answered(status, json), seesDetail: runs)
        }
        let password = "Type your password once more, and deadwax can change this playlist's picture."
        #expect(failed(409, #"{"detail":"\#(password)","kind":"needs_password","fix":null}"#) == .askPassword(password))
        let off = "Logins are off, so there is no Navidrome account of your own to change a playlist's picture as - set it in Navidrome."
        #expect(failed(409, #"{"detail":"\#(off)","kind":"off","fix":null}"#) == .unavailable(off))
        #expect(failed(409, #"{"detail":"The break-glass sign-in has no account.","kind":"break_glass","fix":null}"#)
                == .unavailable("The break-glass sign-in has no account."))
        // a 404 in deadwax's words is gone; FastAPI's own, or a 405, is a deadwax before 3.0.1
        #expect(failed(404, #"{"detail":"That playlist isn't there any more."}"#) == .gone)
        #expect(failed(404, #"{"detail":"Not Found"}"#, runs: true)
                == .unavailable("Pictures for playlists need deadwax 3.0.1 or later on the server."))
        #expect(failed(405, #"{"detail":"Method Not Allowed"}"#) == .unavailable("Pictures for playlists need a newer deadwax - ask whoever runs it."))
        // not yours, uploads off: the words, the picture kept for after it's fixed
        #expect(failed(403, #"{"detail":"That playlist isn't yours to change."}"#)
                == .say("That playlist isn't yours to change.", kept: true))
        let upload = #"{"detail":"Navidrome is set to let only its admins change pictures.","why":"EnableArtworkUpload is off in Navidrome - turn it on to let everyone set a playlist's picture."}"#
        #expect(failed(403, upload) == .say("Navidrome is set to let only its admins change pictures.", kept: true))
        #expect(failed(403, upload, runs: true) == .say("Navidrome is set to let only its admins change pictures. (EnableArtworkUpload is off in Navidrome - turn it on to let everyone set a playlist's picture.)", kept: true))
        // the picture itself refused: put down
        let large = "That picture is too large - a playlist's picture has to be under 10 MB."
        #expect(failed(413, #"{"detail":"\#(large)"}"#) == .say(large, kept: false))
        #expect(failed(413, "") == .say(OwnPicture.Words.proxyRefused(runs: false), kept: false), "a proxy's, with no words")
        #expect(failed(415, #"{"detail":"Navidrome couldn't read that picture."}"#)
                == .say("Navidrome couldn't read that picture.", kept: false))
        #expect(failed(400, #"{"detail":"No picture came with that."}"#) == .say("No picture came with that.", kept: false))
        // Navidrome too old: in the box's place, for the run
        #expect(failed(501, #"{"detail":"\#(Self.tooOld)","why":"\#(Self.tooOldWhy)"}"#, runs: true)
                == .unavailable("\(Self.tooOld) (\(Self.tooOldWhy))"))
        // Navidrome away: nothing changed - the picture kept for Done to send again
        let away = "Navidrome isn't answering, so the picture can't be changed right now - nothing changed."
        #expect(failed(503, #"{"detail":"\#(away)"}"#, runs: true) == .say(away, kept: true))
        if case .say(let words, true) = failed(503, #"{"detail":"\#(away)"}"#) {
            #expect(words.hasPrefix(away), "and, to a listener, ErrorWords' advice after it")
        } else {
            Issue.record("a 503 is said, the picture kept")
        }
        // deadwax's two 502s, told apart by their words: changed and unread, or nobody knows
        #expect(failed(502, #"{"detail":"Saved - but Navidrome didn't answer when deadwax asked for the playlist again.","why":"x"}"#) == .landed)
        #expect(failed(502, #"{"detail":"Navidrome answered in a way deadwax doesn't know, so it can't tell whether the picture changed.","why":"x"}"#) == .check)
        #expect(failed(502, #"{"detail":"Something else."}"#, runs: true) == .say("Something else.", kept: true))
        // unanswered: checked before anything is said - the 504, and nothing back at all
        #expect(failed(504, #"{"detail":"Navidrome didn't answer in time."}"#) == .check)
        #expect(PlaylistPicture.failed(URLError(.timedOut), seesDetail: false) == .check)
        #expect(PlaylistPicture.failed(URLError(.networkConnectionLost), seesDetail: false) == .check)
        #expect(failed(401, #"{"detail":"Your sign-in has ended."}"#) == .signedOut)
    }

    @Test func anUnansweredSendSaysItCantTell() {
        // (App Design's 4) the words, ours - with no ask after it (the stop's first cut); (the second read's) true of a
        // 504, a connection lost after the body went and the phone's own timeout alike
        #expect(PlaylistPicture.Words.cantTell == "deadwax didn't hear back, so it can't tell whether your picture was saved. Choose Done to send it again, or Cancel to look.")
        #expect(PlaylistPicture.Words.failed("Why.", restSaved: true) == "Everything else is saved - not the picture. Why.")
        #expect(PlaylistPicture.Words.failed("Why.", restSaved: false) == "Why.")
    }

    @Test func theMacsDropLineEndsWithThePhonesLine() {
        // (The Mac's playlist Edit) the board's line, paste left out, its apostrophe straight - the phone's line its end
        #expect(PlaylistPicture.Words.dropNone == "Or drop a picture on it. With none, it shows its albums' covers.")
        #expect(PlaylistPicture.Words.dropNone.hasSuffix(PlaylistPicture.Words.none))
    }

    @Test func aChangesAnswerIsThePlaylistWithItsRev() throws {
        let json = #"{"playlist":{"id":"pl1","name":"Late night","coverArt":"pl-pl1_0a1b"},"songs":[],"hidden":0,"has_picture":true,"picture_rev":"0123456789abcdef"}"#
        let saved = try JSONDecoder().decode(PlaylistPictureSaved.self, from: Data(json.utf8))
        #expect(saved.answer.playlist.coverArt == "pl-pl1_0a1b" && saved.rev == "0123456789abcdef")
        // no rev (or an empty one): one made here, in deadwax's shape
        let bare = try JSONDecoder().decode(PlaylistPictureSaved.self,
                                            from: Data(#"{"playlist":{"id":"pl1","name":"x"},"songs":[],"picture_rev":""}"#.utf8))
        #expect(bare.rev.count == 16 && bare.rev.allSatisfy(\.isHexDigit))
        #expect(PlaylistPicture.madeRev() != PlaylistPicture.madeRev())
    }

    // MARK: the password, once

    @Test func thePasswordSaysNothingOfItself() throws {
        let form = NavidromeKeyForm(password: "a-typed-navidrome-pw")
        var dumped = ""
        dump(form, to: &dumped)
        for said in [String(describing: form), String(reflecting: form), "\(form)", dumped] {
            #expect(!said.contains("a-typed-navidrome-pw"))
        }
        #expect(Mirror(reflecting: form).children.isEmpty)
        // sent as the route's one field (KeyBody: extra="forbid")
        let sent = try JSONSerialization.jsonObject(with: JSONEncoder().encode(form)) as? [String: String]
        #expect(sent == ["password": "a-typed-navidrome-pw"])
    }

    @Test func theKeyRoutesAnswersLeaveTheSheetAsTheyShould() {
        func failed(_ status: Int, _ json: String) -> PlaylistPicture.KeyFailed {
            PlaylistPicture.keyFailed(Self.answered(status, json, path: "/deadwax/me/navidrome_key"), seesDetail: false)
        }
        let wrong = "That isn't the password you signed in to deadwax with."
        #expect(failed(409, #"{"detail":"\#(wrong)","kind":"not_your_password","fix":null}"#) == .say(wrong, emptied: true))
        #expect(failed(429, #"{"detail":"Too many tries - wait 20 seconds.","kind":"busy","fix":null}"#)
                == .say("Too many tries - wait 20 seconds.", emptied: false))
        #expect(failed(429, #"{"detail":"Too many tries - wait 20 seconds."}"#)
                == .say("Too many tries - wait 20 seconds.", emptied: false))
        if case .say(let words, false) = failed(503, #"{"detail":"Navidrome isn't answering.","kind":"unreachable","fix":null}"#) {
            #expect(words.hasPrefix("Navidrome isn't answering."))
        } else {
            Issue.record("a 503 is said, the password kept")
        }
        #expect(failed(401, #"{"detail":"Your sign-in has ended."}"#) == .signedOut)
        #expect(failed(409, #"{"detail":"Logins are off.","kind":"off","fix":null}"#) == .unavailable("Logins are off."))
        #expect(failed(404, #"{"detail":"Not Found"}"#)
                == .unavailable("Pictures for playlists need a newer deadwax - ask whoever runs it."))
        if case .say(_, false) = PlaylistPicture.keyFailed(URLError(.notConnectedToInternet), seesDetail: false) {
        } else {
            Issue.record("offline is said, the password kept")
        }
    }

    // MARK: Done's order (the review's 7)

    /// Done with a picture chosen, the question as Edit opened `known` - `answer` what it comes back as, if still out -
    /// and the steps it takes, in order, then its outcome. The page's own: an unavailable answer puts the picture down.
    @MainActor
    static func done(_ known: PlaylistPicture.Known, answer: PlaylistPicture.Known? = nil,
                     pending: PlaylistPicture.Change? = .set(Data([1]), .jpeg), restChanged: Bool = false,
                     online: Bool = true, restSaves: Bool = true) async -> [String] {
        var now = known
        var chosen = pending
        var steps: [String] = []
        let outcome = await PlaylistPicture.done(
            known: { now }, pending: { chosen }, restChanged: restChanged, online: online,
            answered: {
                steps.append("waited")
                now = answer ?? now
                if !now.takes { chosen = nil }
            },
            saveRest: { () -> String? in
                steps.append("rest")
                return restSaves ? nil : "rest refused"
            },
            askPassword: { () -> String in
                steps.append("password")
                return "not sent"
            },
            refused: { (line: String?) -> String in
                steps.append("refused \(line ?? "-")")
                return "picture refused"
            },
            send: { (change: PlaylistPicture.Change, restSaved: Bool) -> String in
                steps.append("sent \(change == .remove ? "remove" : "set")\(restSaved ? " after the rest" : "")")
                return "sent"
            })
        return steps + [outcome]
    }

    @Test @MainActor func doneWaitsForTheQuestionThenGoesByItsAnswer() async throws {
        func asked(_ json: String) throws -> PlaylistPicture.Known {
            try JSONDecoder().decode(PlaylistPicture.Asked.self, from: Data(json.utf8)).known(seesDetail: false)
        }
        let sent = ["waited", "sent set", "sent"]
        #expect(await Self.done(.asking, answer: try asked(#"{"has_picture": true}"#)) == sent)
        #expect(await Self.done(.asking, answer: try asked(#"{"has_picture": false}"#)) == sent)
        #expect(await Self.done(.asking, answer: try asked(#"{"has_picture": null, "unknown": "no_answer"}"#)) == sent)
        // no key kept - a bare null (3.0.1, 3.0.2) too: your password first, nothing sent, the rest neither (`.first`)
        let password = ["waited", "password", "not sent"]
        #expect(await Self.done(.asking, answer: try asked(#"{"has_picture": null, "unknown": "needs_password"}"#),
                                restChanged: true) == password)
        #expect(await Self.done(.asking, answer: try asked(#"{"has_picture": null}"#), restChanged: true) == password)
        // (the review's 2) the box can't take it after all - too old, an older deadwax's 404: nothing sent, the rest
        // neither, Edit left open on the box's words (never closed with the picture dropped)
        let refused = ["waited", "refused -", "picture refused"]
        #expect(await Self.done(.asking, answer: try asked(#"{"has_picture": null, "unknown": "too_old"}"#),
                                restChanged: true) == refused)
        let older = PlaylistPicture.known(after: Self.answered(404, #"{"detail":"Not Found"}"#), seesDetail: false)
        #expect(await Self.done(.asking, answer: older, restChanged: true) == refused)
        #expect(await Self.done(.has(true), pending: nil) == ["refused -", "picture refused"], "put down meanwhile")
        // and one still held as the box went unavailable (made ready after it) is never sent either
        #expect(await Self.done(.unavailable(Self.tooOld), restChanged: true) == ["refused -", "picture refused"])
        #expect(!PlaylistPicture.Known.unavailable(Self.tooOld).takes && PlaylistPicture.Known.asking.takes)
        // answered already: nothing waited on
        #expect(await Self.done(.has(true)) == ["sent set", "sent"])
        #expect(await Self.done(.has(true), pending: .remove) == ["sent remove", "sent"])
    }

    @Test @MainActor func yourPasswordFirstThenTheRestThenThePicture() async {
        // `.first`: asked before anything goes; kept, Done again sends the rest, then the picture
        #expect(await Self.done(.needsPassword, restChanged: true) == ["password", "not sent"])
        #expect(PlaylistPicture.Known.needsPassword.keyKept == .noAnswer && PlaylistPicture.Known.has(true).keyKept == .has(true))
        #expect(await Self.done(PlaylistPicture.Known.needsPassword.keyKept, restChanged: true)
                == ["rest", "sent set after the rest", "sent"])
        // `.again`: a 409 once the rest was saved asks again; kept, Done sends the picture alone - the rest not twice
        let again = "Type your password once more, and deadwax can change this playlist's picture."
        #expect(PlaylistPicture.failed(Self.answered(409, #"{"detail":"\#(again)","kind":"needs_password"}"#),
                                       seesDetail: false) == .askPassword(again))
        #expect(await Self.done(PlaylistPicture.Known.noAnswer.keyKept, restChanged: false) == ["sent set", "sent"])
        // the rest refused: Done ends there, nothing of the picture sent
        #expect(await Self.done(.has(false), restChanged: true, restSaves: false) == ["rest", "rest refused"])
    }

    @Test @MainActor func offlineNothingIsSentAndItSaysSo() async {
        // (the review's 3) deadwax out of reach as Done is pressed: not sent, in ErrorWords' words, nothing else done
        let offline = "Can't connect to deadwax. Check your connection, then try again."
        #expect(await Self.done(.has(true), restChanged: true, online: false) == ["refused \(offline)", "picture refused"])
        #expect(await Self.done(.needsPassword, online: false) == ["refused \(offline)", "picture refused"])
        // and as it goes: no connection made is not sent - the picture kept, no cover let go; one lost on the way, or
        // no answer in time, may have landed - can't tell
        let (deadwax, transport) = client(session: "s1")
        let codes: [(URLError.Code, Bool)] = [(.notConnectedToInternet, false), (.cannotConnectToHost, false),
                                              (.networkConnectionLost, true), (.timedOut, true)]
        for (code, cantTell) in codes {
            transport.fail(code)
            do {
                _ = try await deadwax.setPlaylistPicture(id: "pl1", picture: Data([1]), kind: .jpeg)
                Issue.record("URLError \(code.rawValue): expected a failure")
            } catch {
                let failed = PlaylistPicture.failed(error, seesDetail: false)
                #expect(failed == (cantTell ? .check : .say(offline, kept: true)), "URLError \(code.rawValue)")
            }
        }
    }

    @Test func aCoverAskedAgainAfterItsPictureChangedHereIsNeverKeptOnDisk() {
        // (the review's 1) a remove whose answer kept the cover id: the cover asked again is never written to the disk,
        // where a relaunch would draw Navidrome's old copy of it without asking
        let (deadwax, _) = client(session: "s1")
        let same = deadwax.coverRequest(coverID: "pl-pl1_0a1b", size: 400)
        #expect(!CoverDisk.takes(PlaylistPicture.coverAsked(same, rev: "0123456789abcdef")))
        #expect(CoverDisk.takes(PlaylistPicture.coverAsked(same, rev: "")), "a cover not changed here is kept as before")
        // (the second read's window) one asked before the change - the disk allowed - whose answer came after it: what the
        // transport kept of it is let go again; asked after, nothing was kept; no change, it stays
        let before = PlaylistPicture.coverAsked(same, rev: "")
        #expect(PlaylistPicture.keptStale(before, rev: "0123456789abcdef"))
        #expect(!PlaylistPicture.keptStale(PlaylistPicture.coverAsked(same, rev: "0123456789abcdef"), rev: "0123456789abcdef"))
        #expect(!PlaylistPicture.keptStale(before, rev: ""))
    }

    // MARK: the client's four calls

    @Test func theCallsAreTheRoutesTheBodyThePictureAsItIs() async throws {
        let (deadwax, transport) = client(session: "s1")
        let answer = #"{"playlist":{"id":"pl1","name":"Late night","coverArt":"pl-pl1_b"},"songs":[],"hidden":0,"has_picture":true,"picture_rev":"00000000000000ff"}"#
        transport.answer(Self.path, 200, answer)
        let picture = Data([0x89, 0x50, 0x4E, 0x47, 1, 2, 3])
        let saved = try await deadwax.setPlaylistPicture(id: "pl1", picture: picture, kind: .png)
        let set = try #require(transport.last)
        #expect(set.method == "POST" && set.url.path == Self.path && set.body == picture)
        #expect(set.headers["Content-Type"] == "image/png" && set.timeout == 120)
        #expect(saved.rev == "00000000000000ff")
        transport.answer(Self.path + "/remove", 200, answer)
        _ = try await deadwax.removePlaylistPicture(id: "pl1")
        let remove = try #require(transport.last)
        #expect(remove.method == "POST" && remove.url.path == Self.path + "/remove" && remove.body == nil)
        transport.handle(Self.path) { (request: HTTPRequest) -> HTTPResponse in
            HTTPResponse(status: request.method == "GET" ? 200 : 405, body: Data(#"{"has_picture":false}"#.utf8))
        }
        #expect(try await deadwax.playlistPicture(id: "pl1").has == false)
        #expect(transport.last?.method == "GET" && transport.last?.timeout == 30)
        transport.answer("/deadwax/me/navidrome_key", 200, #"{"kept":true}"#)
        try await deadwax.keepNavidromeKey(NavidromeKeyForm(password: "a-typed-navidrome-pw"))
        let key = try #require(transport.last)
        #expect(key.method == "POST" && key.url.path == "/deadwax/me/navidrome_key" && key.timeout == 120)
        #expect(key.headers["Content-Type"] == "application/json" && key.headers["Cookie"] != nil)
        // the password in the body alone: never in an address
        #expect(!key.url.absoluteString.contains("a-typed") && String(decoding: key.body ?? Data(), as: UTF8.self)
                .contains("a-typed-navidrome-pw"))
    }

    // MARK: 10 MB

    @Test func aPlaylistsPictureIsUnder10MBAnAlbumsStill25() {
        let most = 10_000_000 - 1024
        #expect(OwnPicture.Limit.playlist.most == most && OwnPicture.Limit.playlist.side == 3000)
        #expect(OwnPicture.Limit.cover.most == OwnPicture.mostBytes && OwnPicture.Limit.cover.side == nil)
        let start = OwnPictureTests.jpeg([])
        let biggest = start + Data(count: most - start.count)
        #expect(OwnPicture.sendable(biggest, within: .playlist) == .send(.jpeg))
        #expect(OwnPicture.sendable(biggest + Data([0]), within: .playlist)
                == .refuse("That picture is too large - a playlist's picture has to be under 10 MB."))
        #expect(OwnPicture.sendable(biggest + Data([0])) == .send(.jpeg), "an album's limit is as it was")
        #expect(PlaylistPicture.Words.smaller(width: 3000, height: 2250)
                == "Made smaller to fit Navidrome's 10 MB limit: 3000 × 2250.")
    }
}

#if canImport(ImageIO)
import CoreGraphics
import ImageIO

/// (P3b, App Design's 3) A playlist's picture over 10 MB as it would be sent is drawn again at 3,000 px on its longer
/// side - and still passes the last word, no place in it; one that can't be made to fit is refused in the server's
/// words; an album's is never made smaller.
@Suite struct PlaylistPictureShrinkTests {
    /// Noise, which no JPEG makes small: at 4000 × 3000 some 15 MB at the app's quality, and 7 at 3,000 px across -
    /// its colours `apart` for a PNG, which would find one byte drawn three ways.
    static func noise(_ width: Int, _ height: Int, apart: Bool = false) -> CGImage {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for at in stride(from: 0, to: pixels.count, by: 4) {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let random = UInt8(truncatingIfNeeded: state >> 33)
            pixels[at] = random
            pixels[at + 1] = apart ? UInt8(truncatingIfNeeded: state >> 41) : random &* 7
            pixels[at + 2] = apart ? UInt8(truncatingIfNeeded: state >> 49) : random &* 13
        }
        let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.displayP3)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        return context.makeImage()!
    }

    @Test func overTenMBItIsDrawnAgainAt3000WithNoPlace() throws {
        var camera = OwnPicturePreparingTests.gps
        camera[kCGImagePropertyOrientation] = 6
        camera[kCGImageDestinationLossyCompressionQuality] = 0.92
        let input = try #require(OwnPicturePreparingTests.encoded(Self.noise(4000, 3000), as: "public.jpeg", camera))
        #expect(OwnPicture.facts(input).location && OwnPicture.plan(input) == .convert)
        // an album's: drawn upright at its own size, over a playlist's most - never made smaller
        guard case .ready(let album) = OwnPicture.prepare(input) else { Issue.record("an album takes it"); return }
        #expect(album.width == 3000 && album.height == 4000 && !album.smaller)
        #expect(album.bytes.count > OwnPicture.Limit.playlist.most)
        // a playlist's: 3,000 on its longer side, under 10 MB, upright, no place
        guard case .ready(let ready) = OwnPicture.prepare(input, within: .playlist) else {
            Issue.record("made to fit")
            return
        }
        #expect(ready.smaller && ready.kind == .jpeg && ready.width == 2250 && ready.height == 3000)
        #expect(ready.bytes.count <= OwnPicture.Limit.playlist.most)
        #expect(OwnPicture.sendable(ready.bytes, within: .playlist) == .send(.jpeg) && !OwnPicture.facts(ready.bytes).location)
        let after = OwnPicturePreparingTests.properties(ready.bytes)
        #expect(after[kCGImagePropertyGPSDictionary] == nil && OwnPicture.facts(ready.bytes).orientation == 1)
    }

    @Test func oneNoSmallerSideFitsIsRefusedInTheServersWords() throws {
        // 2,000 across and some 12 MB as a PNG: nothing to make smaller at 3,000
        let input = try #require(OwnPicturePreparingTests.encoded(Self.noise(2000, 2000, apart: true), as: "public.png"))
        #expect(input.count > OwnPicture.Limit.playlist.most)
        #expect(OwnPicture.prepare(input, within: .playlist)
                == .refused("That picture is too large - a playlist's picture has to be under 10 MB."))
        guard case .ready(let album) = OwnPicture.prepare(input) else { Issue.record("an album takes it"); return }
        #expect(!album.smaller && album.width == 2000)
        // 3,200 across: drawn again at 3,000, still some 27 MB - and the redraw is held to the limit as the bytes are
        let wide = try #require(OwnPicturePreparingTests.encoded(Self.noise(3200, 3200, apart: true), as: "public.png"))
        #expect(OwnPicture.prepare(wide, within: .playlist)
                == .refused("That picture is too large - a playlist's picture has to be under 10 MB."))
    }
}
#endif
