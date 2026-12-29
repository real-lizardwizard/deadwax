import Foundation
import Testing
@testable import DeadwaxCore

/// Fixtures/pins/answers.json: what deadwax's pins routes answered (ios/scripts/pins_answers.py, over tests/test_pins.py's
/// own store, library folders and fake Navidrome) - each toggle sent as the app sends it, from what the app had in hand
/// (`source`) - and tests/fixtures/name_folds.json's cases. Never written by hand.
enum PinsAnswers {
    struct Step {
        let name: String
        let method: String
        let path: String
        let source: [String: Any]?
        /// what was sent, as JSON - nil for a GET
        let body: [String: Any]?
        let status: Int
        let answer: Data
        let answerObject: Any
    }

    struct File {
        let steps: [Step]
        let folds: [(String, String)]
    }

    static func load() throws -> File {
        let object = try JSONSerialization.jsonObject(with: Fixtures.data("pins/answers.json")) as? [String: Any]
        let top = try #require(object)
        let list = try #require(top["steps"] as? [[String: Any]])
        let steps = try list.map { (one: [String: Any]) -> Step in
            let answer = try #require(one["answer"])
            return Step(name: try #require(one["name"] as? String), method: try #require(one["method"] as? String),
                        path: try #require(one["path"] as? String), source: one["source"] as? [String: Any],
                        body: one["body"] as? [String: Any], status: try #require(one["status"] as? Int),
                        answer: try JSONSerialization.data(withJSONObject: answer), answerObject: answer)
        }
        let folds = try #require(top["name_folds"] as? [[String]]).map { (pair: [String]) -> (String, String) in
            (pair[0], pair[1])
        }
        return File(steps: steps, folds: folds)
    }

    static func step(_ name: String) throws -> Step {
        try #require(try load().steps.first { (step: Step) -> Bool in step.name.hasPrefix(name) }, "no step \(name)")
    }

    static func answer(_ step: Step) throws -> PinsAnswer {
        try JSONDecoder().decode(PinsAnswer.self, from: step.answer)
    }

    /// The target the app makes from a step's source: Navidrome's album, the Get page's pressing, an artist's page.
    static func target(_ source: [String: Any]) throws -> PinTarget {
        if let album = source["album"] {
            let decoded = try JSONDecoder().decode(Album.self, from: JSONSerialization.data(withJSONObject: album))
            return PinTarget.album(decoded)
        }
        if let artist = source["artist"] as? [String: Any] {
            return PinTarget.artist(mbid: artist["mbid"] as? String, navidromeId: artist["navidrome_id"] as? String,
                                    name: try #require(artist["name"] as? String), cover: artist["cover"] as? String)
        }
        let title = try #require(source["title"] as? String)
        let artist = try #require(source["artist"] as? String)
        return try #require(PinTarget.release(source["release"] as? String, title: title, artist: artist))
    }

    /// A body as JSON, its keys sorted - to compare with what was sent, `canon`'d.
    static func json<Body: Encodable>(_ body: Body) throws -> String {
        try canon(try JSONSerialization.jsonObject(with: try JSONEncoder().encode(body)))
    }

    /// A JSON object as text with its keys sorted, so two of the same compare equal.
    static func canon(_ object: Any?) throws -> String {
        let object = try #require(object)
        return String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
    }

    /// The keys a body sends.
    static func keys<Body: Encodable>(_ body: Body) throws -> Set<String> {
        let object = try JSONSerialization.jsonObject(with: try JSONEncoder().encode(body)) as? [String: Any]
        return Set(try #require(object).keys)
    }
}

@Suite struct PinsTests {
    // MARK: what the server answered

    @Test func everyAnswerTheRoutesSentDecodesAsSent() throws {
        let file = try PinsAnswers.load()
        #expect(file.steps.count >= 12)
        var kinds = Set<String>()
        for step in file.steps where step.status == 200 {
            let answer = try PinsAnswers.answer(step)
            let sent = try #require((step.answerObject as? [String: Any])?["pins"] as? [[String: Any]])
            #expect(answer.pins.count == sent.count, "\(step.name)")
            #expect(answer.canSave)
            for (pin, raw) in zip(answer.pins, sent) {
                #expect(pin.kind.rawValue == raw["kind"] as? String)
                #expect(pin.ref == raw["ref"] as? String)
                #expect(pin.label == raw["label"] as? String)
                #expect(pin.sub == raw["sub"] as? String)
                #expect(pin.state.rawValue == raw["state"] as? String)
                #expect(pin.navidromeId == raw["navidrome_id"] as? String)
                #expect(pin.cover == raw["cover"] as? String)
                #expect(pin.releaseMbid == raw["release_mbid"] as? String)
                #expect(pin.mbid == raw["mbid"] as? String)
                #expect(!pin.pending)
                kinds.insert("\(pin.kind.rawValue) \(pin.state.rawValue) \(pin.ref.prefix { $0 != ":" })")
            }
        }
        // every kind of pin the routes answer: an album by its store row and by its release, present, missing and
        // gone; an artist by MusicBrainz id and by name
        #expect(kinds == ["album present store", "album present release", "album missing store", "album gone store",
                          "artist present mb", "artist present name"])
        // and a refusal, in deadwax's words
        let refused = try PinsAnswers.step("an album Navidrome has with no release id")
        #expect(refused.status == 422)
    }

    @Test func aPinOfAKindTheAppDoesntKnowIsPassedOverNeverTheAnswer() throws {
        let json = #"{"pins":[{"kind":"playlist","ref":"pl:1","label":"x","sub":"","state":"present"},"#
            + #"{"kind":"album","ref":"store:3","label":"Dummy","sub":"Portishead","state":"sideways","navidrome_id":"nd"}],"#
            + #""can_save":false}"#
        let answer = try JSONDecoder().decode(PinsAnswer.self, from: Data(json.utf8))
        #expect(answer.pins.map(\.ref) == ["store:3"])
        // a state the app doesn't know opens nothing
        #expect(answer.pins[0].state == .missing && !PinRules.opens(answer.pins[0]))
        #expect(!answer.canSave)
    }

    // MARK: what the app sends

    @Test func eachToggleIsSentAsTheAppBuildsItFromWhatItHas() throws {
        let file = try PinsAnswers.load()
        var seen = Set<String>()
        for step in file.steps where step.path == Routes.togglePin.path {
            let source = try #require(step.source, "\(step.name)")
            let sent = try #require(step.body)
            let pinned = try #require(sent["pinned"] as? Bool)
            let target = try PinsAnswers.target(source)
            let body = PinRules.toggleBody(target, pinned: pinned)
            #expect(try PinsAnswers.json(body) == (try PinsAnswers.canon(sent)), "\(step.name)")
            #expect(step.method == Routes.togglePin.method)
            if source["release"] != nil { seen.insert("release") }
            if source["album"] != nil { seen.insert("album") }
            if source["artist"] != nil { seen.insert("artist") }
        }
        #expect(seen == ["album", "release", "artist"])
    }

    @Test func theAlbumYouDontHaveIsSentByItsReleaseAlone() throws {
        let step = try PinsAnswers.step("an album you don't have")
        let target = try PinsAnswers.target(try #require(step.source))
        let body = PinRules.toggleBody(target, pinned: true)
        // the field the server needs to find it again: without Navidrome's id, the release
        #expect(body.releaseMbid == "44444444-4444-4444-8444-444444444444")
        #expect(body.navidromeId == nil && body.cover == nil && body.mbid == nil && body.name == nil)
        #expect(body.label == "Roseland NYC Live" && body.sub == "Portishead")
        #expect(target.pinnable)
        // and its answer: a release pin, present, with nothing to open it by yet
        let pin = try #require(try PinsAnswers.answer(step).pins.first)
        #expect(pin.ref == "release:44444444-4444-4444-8444-444444444444" && pin.navidromeId == nil)
        #expect(PinRules.line(pin, personal: true) == PinWords.unfound && !PinRules.opens(pin))
        // Get's page with no pressing chosen pins nothing
        #expect(PinTarget.release(nil, title: "x", artist: "y") == nil)
        #expect(PinTarget.release("not an id", title: "x", artist: "y") == nil)
    }

    @Test func eachToggledThingIsThePinTheAnswerHolds() throws {
        // what the page shows pinned is what the server pinned, and an unpin leaves none: isPin agrees with `same`
        let file = try PinsAnswers.load()
        for step in file.steps where step.path == Routes.togglePin.path && step.status == 200 {
            let target = try PinsAnswers.target(try #require(step.source))
            let pinned = try #require(step.body?["pinned"] as? Bool)
            let found = PinRules.pin(of: target, in: try PinsAnswers.answer(step).pins)
            #expect((found != nil) == pinned, "\(step.name)")
        }
    }

    @Test func editsDoneIsOnePutOfTheWholeListWithWhatItWasMadeFrom() throws {
        let whole = try PinsAnswers.answer(try PinsAnswers.step("every pin, newest first"))
        let put = try PinsAnswers.step("Edit's Done on Albums")
        #expect(put.method == Routes.savePins.method && put.path == Routes.savePins.path)
        let albums = whole.pins.filter { $0.kind == .album }.map(\.key)
        // the Albums page's Edit: its pins reversed; the artists' places never touched
        let arranged = PinRules.arranged(whole.pins, kind: .album, draft: albums.reversed(), from: albums)
        let body = PinRules.orderBody(arranged, made: whole.pins)
        #expect(try PinsAnswers.json(body) == (try PinsAnswers.canon(put.body)))
        // and the server kept that order
        #expect(try PinsAnswers.answer(put).pins.map(\.key) == arranged.map(\.key))
    }

    @Test func theClientAsksEachRouteAsTheServerTakesIt() async throws {
        let (deadwax, transport) = client()
        let whole = try PinsAnswers.step("every pin, newest first")
        transport.answer(Routes.pins.path, 200, String(decoding: whole.answer, as: UTF8.self))
        let answer = try await deadwax.pins()
        #expect(answer.pins.count == 4)
        #expect(transport.last?.method == "GET" && transport.last?.url.path == "/deadwax/me/pins")

        let toggle = try PinsAnswers.step("an artist known by their MusicBrainz id")
        transport.answer(Routes.togglePin.path, 200, String(decoding: toggle.answer, as: UTF8.self))
        let body = PinRules.toggleBody(try PinsAnswers.target(try #require(toggle.source)), pinned: true)
        _ = try await deadwax.togglePin(body)
        let posted = try #require(transport.last)
        #expect(posted.method == "POST" && posted.url.path == "/deadwax/me/pins/toggle")
        #expect(posted.headers["Content-Type"]?.hasPrefix("application/json") == true)
        let sent = try PinsAnswers.canon(try JSONSerialization.jsonObject(with: try #require(posted.body)))
        #expect(sent == (try PinsAnswers.canon(toggle.body)))

        let put = try PinsAnswers.step("Edit's Done on Albums")
        transport.answer(Routes.savePins.path, 200, String(decoding: put.answer, as: UTF8.self))
        let albums = answer.pins.filter { $0.kind == .album }.map(\.key)
        _ = try await deadwax.savePins(PinRules.orderBody(PinRules.arranged(answer.pins, kind: .album,
                                                                             draft: albums.reversed(), from: albums),
                                                          made: answer.pins))
        let saved = try #require(transport.last)
        #expect(saved.method == "PUT" && saved.url.path == "/deadwax/me/pins")
        let order = try PinsAnswers.canon(try JSONSerialization.jsonObject(with: try #require(saved.body)))
        #expect(order == (try PinsAnswers.canon(put.body)))
    }

    @Test func aToggleSendsNothingEmptyAndCutsWhatIsTooLong() throws {
        let long = String(repeating: "a", count: 300)
        let album = PinTarget.album(AlbumPinTarget(releaseMbid: " 11111111-1111-4111-8111-111111111111 ",
                                                   navidromeId: "  ", label: long, sub: "", cover: nil))
        let body = PinRules.toggleBody(album, pinned: true)
        #expect(body.releaseMbid == "11111111-1111-4111-8111-111111111111")
        #expect(body.navidromeId == nil && body.sub == nil && body.cover == nil)
        #expect(body.label?.utf16.count == PinRules.labelMax)
        #expect(try PinsAnswers.keys(body) == ["kind", "pinned", "release_mbid", "label"])
        // an unpin sends what it is, never its card
        #expect(try PinsAnswers.keys(PinRules.toggleBody(album, pinned: false)) == ["kind", "pinned", "release_mbid"])
        // never through a character: an emoji at the cut is left out whole
        let emoji = String(repeating: "a", count: 255) + "\u{1F600}"
        #expect(PinRules.cut(emoji) == String(repeating: "a", count: 255))
        // what can be pinned at all
        #expect(!PinTarget.album(AlbumPinTarget(releaseMbid: nil, navidromeId: nil, label: "x", sub: "", cover: nil)).pinnable)
        #expect(!PinTarget.artist(mbid: nil, navidromeId: "ar-x", name: "  ", cover: nil).pinnable)
        #expect(PinTarget.artist(mbid: nil, navidromeId: "ar-x", name: "X", cover: nil).pinnable)
        #expect(PinTarget.artist(mbid: "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11", navidromeId: nil, name: "", cover: nil).pinnable)
    }

    // MARK: which pin is the page's

    @Test func anAlbumIsItsPinByItsStoreRowItsReleaseOrNavidromesId() {
        let pin = Pin(kind: .album, ref: "store:7", label: "Dummy", sub: "Portishead", navidromeId: "nd-cd",
                      releaseMbid: "11111111-1111-4111-8111-111111111111")
        let byRow = PinTarget.album(AlbumPinTarget(releaseMbid: nil, navidromeId: nil, label: "", sub: "", cover: nil,
                                                   storeIds: [3, 7]))
        let byRelease = PinTarget.album(AlbumPinTarget(releaseMbid: "11111111-1111-4111-8111-111111111111",
                                                       navidromeId: "nd-other", label: "", sub: "", cover: nil))
        let otherRelease = PinTarget.album(AlbumPinTarget(releaseMbid: "33333333-3333-4333-8333-333333333333",
                                                          navidromeId: "nd-cd", label: "", sub: "", cover: nil))
        let byId = PinTarget.album(AlbumPinTarget(releaseMbid: nil, navidromeId: "nd-cd", label: "", sub: "", cover: nil))
        #expect(PinRules.isPin(pin, of: byRow))
        #expect(PinRules.isPin(pin, of: byRelease))
        // both say a release, and they differ: another pressing, whatever Navidrome's id says
        #expect(!PinRules.isPin(pin, of: otherRelease))
        #expect(PinRules.isPin(pin, of: byId))
        // never an artist's
        #expect(!PinRules.isPin(pin, of: PinTarget.artist(mbid: nil, navidromeId: "nd-cd", name: "Dummy", cover: nil)))
    }

    @Test func anArtistIsTheirPinByMusicBrainzIdTheirNameFoldedOrNavidromesId() {
        let named = Pin(kind: .artist, ref: "name:bjork", label: "Bj\u{F6}rk", navidromeId: "ar-bjork")
        #expect(PinRules.isPin(named, of: .artist(mbid: nil, navidromeId: nil, name: "BJORK", cover: nil)))
        #expect(PinRules.isPin(named, of: .artist(mbid: nil, navidromeId: "ar-bjork", name: "", cover: nil)))
        // known by an id since: the same artist in Navidrome, the pin keyed on no id
        #expect(PinRules.isPin(named, of: .artist(mbid: "87c5dedd-371d-4a53-9f7f-80522fb7f3cb", navidromeId: "ar-bjork",
                                                 name: "Bj\u{F6}rk", cover: nil)))
        let known = Pin(kind: .artist, ref: "mb:8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11", label: "Portishead",
                        navidromeId: "ar-portishead", mbid: "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11")
        // two artists with ids of their own are two, whatever Navidrome's id says
        #expect(!PinRules.isPin(known, of: .artist(mbid: "87c5dedd-371d-4a53-9f7f-80522fb7f3cb",
                                                  navidromeId: "ar-portishead", name: "Portishead", cover: nil)))
    }

    @Test func aNameFoldsAsTheServerAndTheWebFoldIt() throws {
        let folds = try PinsAnswers.load().folds
        #expect(folds.count > 10)
        for (name, folded) in folds {
            #expect(PinRules.foldArtistName(name) == folded, "\(name)")
        }
    }

    // MARK: what a row says

    @Test func aPinnedRowSaysWhyItWontOpenInAListenersWords() throws {
        let last = try PinsAnswers.answer(try PinsAnswers.step("Third deleted"))
        let byLabel = Dictionary(uniqueKeysWithValues: last.pins.map { ($0.label, $0) })
        let third = try #require(byLabel["Third"])
        let dummy = try #require(byLabel["Dummy"])
        let loose = try #require(byLabel["Roseland NYC Live"])
        let portishead = try #require(byLabel["Portishead"])
        #expect(PinRules.line(third, personal: true) == "Removed from the collection")
        #expect(PinRules.line(third, personal: false) == "Removed from your library")
        #expect(PinRules.line(dummy, personal: true) == "Can't be found right now")
        #expect(PinRules.line(loose, personal: true) == "Not ready to play yet")
        #expect(PinRules.line(portishead, personal: true) == "Artist")
        #expect([third, dummy, loose].allSatisfy { !PinRules.opens($0) } && PinRules.opens(portishead))
        // opened, it says so: the name and why
        #expect(PinWords.wontOpen(third, personal: true) == "Third: Removed from the collection.")
        #expect(PinWords.wontOpen(dummy, personal: false) == "Dummy: Can't be found right now.")
        // a present album says its artist
        let present = try PinsAnswers.answer(try PinsAnswers.step("an album you have")).pins[0]
        #expect(PinRules.line(present, personal: true) == "Portishead" && PinRules.opens(present))
    }

    @Test func theWordsAreTheWebsWhereItSaysThem() {
        #expect([PinWords.pinned, PinWords.allAlbums, PinWords.allArtists, PinWords.pin, PinWords.unpin, PinWords.edit,
                  PinWords.done] == ["Pinned", "All albums", "All artists", "Pin", "Unpin", "Edit", "Done"])
        #expect(PinWords.unsaved(runs: true) == "deadwax can't keep pins just now: its database isn't writable")
        #expect(PinWords.unsaved(runs: false)
                == "deadwax can't keep pins just now: its database isn't writable. Tell whoever runs deadwax.")
        #expect(PinWords.couldnt(pin: true, "Dummy") == "Couldn't pin Dummy.")
        #expect(PinWords.couldnt(pin: false, "Dummy") == "Couldn't unpin Dummy.")
        #expect(PinWords.did(pin: true, "Dummy") == "Pinned Dummy" && PinWords.did(pin: false, "Dummy") == "Unpinned Dummy")
        // Edit's, read out as the web's Pinned says them
        #expect(PinWords.place("Dummy", at: 2, of: 3) == "Dummy: 2 of 3" && PinWords.unpinned("Dummy") == "Dummy unpinned")
        #expect(PinWords.moveUp("Dummy") == "Move Dummy up" && PinWords.moveDown("Dummy") == "Move Dummy down")
        #expect(PinTarget.release("44444444-4444-4444-8444-444444444444", title: " ", artist: "")?.name == "the album")
        // a refusal, said as ErrorWords says deadwax's own words
        let refused = APIFailure.answered(.init(status: 422, method: "POST", path: "/me/pins/toggle",
                                                detail: "deadwax can't pin this album: it has no MusicBrainz release id to find it by"))
        let said = ErrorWords.notice(PinWords.couldnt(pin: true, "Old rip"), refused)
        #expect(said.hasPrefix("Couldn't pin Old rip."))
    }

    // MARK: the newest answer, and changes laid over it

    @Test func onlyTheNewestAnswerIsTaken() throws {
        let older = try PinsAnswers.answer(try PinsAnswers.step("an album you have"))
        let newer = try PinsAnswers.answer(try PinsAnswers.step("every pin, newest first"))
        var book = PinBook()
        let first = book.send()
        let second = book.send()
        let tookNewer = book.take(newer, asked: second)
        #expect(tookNewer)
        // the first ask's answer, landing after the second's: never drawn over it
        let tookOlder = book.take(older, asked: first)
        #expect(!tookOlder)
        #expect(book.confirmed == newer && book.shown?.map(\.key) == newer.pins.map(\.key))
        // the same answer again is no newer
        let tookAgain = book.take(older, asked: second)
        #expect(!tookAgain)
        // the next ask's answer is
        let third = book.send()
        let tookNext = book.take(older, asked: third)
        #expect(tookNext && book.confirmed == older)
    }

    @Test func aChangeShowsAtOnceAndTheServersWordAfter() throws {
        let start = try PinsAnswers.answer(try PinsAnswers.step("an album you have"))
        var book = PinBook()
        #expect(book.shown == nil && !book.known && book.canSave)
        let asked = book.send()
        let took = book.take(start, asked: asked)
        #expect(took)
        let get = try PinsAnswers.step("an album you don't have")
        let target = try PinsAnswers.target(try #require(get.source))
        let ref = book.pendingRef()
        let id = book.lay(.pin(target, ref: ref))
        // shown first, at once, under its own ref - and never in a PUT
        #expect(book.shown?.first?.ref == ref && book.shown?.first?.pending == true)
        #expect(PinRules.orderBody(book.shown ?? [], made: book.confirmed?.pins).pins.map(\.ref) == ["store:1"])
        // the server's answer, and the change settled: the server's word alone
        let answered = book.send()
        let answer = try PinsAnswers.answer(get)
        let tookAnswer = book.take(answer, asked: answered)
        #expect(tookAnswer)
        book.settle(id)
        #expect(book.shown?.map(\.ref) == ["release:44444444-4444-4444-8444-444444444444", "store:1"])
        // a change deadwax wouldn't keep goes back to the server's word
        let dummy = try PinsAnswers.target(try #require(try PinsAnswers.step("an album you have").source))
        let unpin = book.lay(.unpin(dummy))
        #expect(book.shown?.count == 1)
        book.settle(unpin)
        #expect(book.shown?.count == 2)
        // pinning what is pinned changes nothing
        #expect(PinRules.apply(.pin(dummy, ref: "pending:9"), to: book.shown ?? []).count == 2)
    }

    @Test func aFirstReadThatFailedLeavesTheControlsUsable() {
        var book = PinBook()
        book.failed()
        #expect(book.known && book.shown == nil)
        let asked = book.send()
        book.take(PinsAnswer(pins: [], canSave: false), asked: asked)
        #expect(book.known && !book.readFailed && !book.canSave)
        book.failed()
        #expect(!book.readFailed)
    }

    // MARK: the Library's Pinned part

    static func album(_ id: String, _ name: String, release: String? = nil) -> IndexAlbum {
        IndexAlbum(id: id, name: name, artist: "Portishead", coverArt: "al-\(id)", musicBrainzId: release)
    }

    static func albumPin(_ ref: String, _ label: String, navidrome: String?, release: String? = nil,
                         state: PinState = .present) -> Pin {
        Pin(kind: .album, ref: ref, label: label, sub: "Portishead", state: state, navidromeId: navidrome,
            cover: "pin-cover", releaseMbid: release)
    }

    @Test func pinsKeepThePersonsOrderWhateverTheSort() {
        // the list in a sort's order (A to Z), the pins in the person's (Third, then Dummy)
        let list = [Self.album("nd-cd", "Dummy"), Self.album("nd-por", "Portishead"), Self.album("nd-third", "Third")]
        let pins = [Self.albumPin("store:2", "Third", navidrome: "nd-third"),
                    Pin(kind: .artist, ref: "name:bjork", label: "Bj\u{F6}rk", navidromeId: "ar-bjork"),
                    Self.albumPin("store:1", "Dummy", navidrome: "nd-cd")]
        let pinned = PinShelf.albums(pins, in: list, finding: false)
        #expect(pinned.map(\.album.name) == ["Third", "Dummy"])
        #expect(pinned.allSatisfy(\.listed) && pinned.allSatisfy(\.opens))
        // the list's own album, drawn as the list draws it
        #expect(pinned[0].album == list[2])
        // and reversed, the list never moves them
        #expect(PinShelf.albums(pins, in: list.reversed(), finding: false).map(\.album.name) == ["Third", "Dummy"])
    }

    @Test func nothingPinnedOfThatKindDrawsNoPinnedPart() {
        let list = [Self.album("nd-cd", "Dummy")]
        let artistsOnly = [Pin(kind: .artist, ref: "name:bjork", label: "Bj\u{F6}rk", navidromeId: "ar-bjork")]
        #expect(!PinShelf.shows(nil, kind: .album, finding: false))
        #expect(!PinShelf.shows([], kind: .album, finding: false))
        #expect(!PinShelf.shows(artistsOnly, kind: .album, finding: false))
        #expect(PinShelf.albums(artistsOnly, in: list, finding: false).isEmpty)
        #expect(PinShelf.shows(artistsOnly, kind: .artist, finding: false))
        #expect(PinShelf.artists([], in: [], finding: false).isEmpty)
    }

    @Test func whileFindIsOpenThePinnedPartIsntDrawn() {
        let list = [Self.album("nd-cd", "Dummy")]
        let pins = [Self.albumPin("store:1", "Dummy", navidrome: "nd-cd"),
                    Pin(kind: .artist, ref: "name:bjork", label: "Bj\u{F6}rk", navidromeId: "ar-bjork")]
        #expect(PinShelf.shows(pins, kind: .album, finding: false))
        #expect(!PinShelf.shows(pins, kind: .album, finding: true))
        #expect(PinShelf.albums(pins, in: list, finding: true).isEmpty)
        #expect(PinShelf.artists(pins, in: [], finding: true).isEmpty)
        #expect(PinShelf.artists(pins, in: [], finding: false).count == 1)
    }

    @Test func aPinTheListHasntIsDrawnFromItsOwnKeptCard() {
        // Yours shows a pin of the store's too, and a gone album its kept name
        let list = [Self.album("nd-cd", "Dummy", release: "11111111-1111-4111-8111-111111111111")]
        let pins = [Self.albumPin("store:9", "Third", navidrome: "nd-third"),
                    Self.albumPin("store:2", "Gone", navidrome: nil, release: "33333333-3333-4333-8333-333333333333",
                                  state: .gone),
                    Self.albumPin("store:1", "Dummy (retagged)", navidrome: "nd-new",
                                  release: "11111111-1111-4111-8111-111111111111")]
        let pinned = PinShelf.albums(pins, in: list, finding: false)
        #expect(pinned.map(\.listed) == [false, false, true])
        #expect(pinned[0].album.name == "Third" && pinned[0].album.id == "nd-third" && pinned[0].opens)
        #expect(pinned[1].album.name == "Gone" && !pinned[1].opens && pinned[1].id == "album:store:2")
        // by its release, the list's own
        #expect(pinned[2].album == list[0])
        // drawn: the list's own as it is; a kept card over its artist; one that won't open over why, as the web's closed
        // card - gone from the collection, or with logins off from your library
        #expect(pinned[2].drawn(personal: true) == list[0])
        #expect(pinned[0].drawn(personal: true).artist == "Portishead")
        #expect(pinned[1].drawn(personal: true).artist == PinWords.gone)
        #expect(pinned[1].drawn(personal: false).artist == PinWords.goneYours)
        #expect(pinned[1].drawn(personal: true).name == "Gone" && pinned[1].drawn(personal: true).coverArt == "pin-cover")
        // artists: by Navidrome's id, else by MusicBrainz id, else the pin's card
        let artists = [Artist(id: "ar-portishead", name: "Portishead", musicBrainzId: "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11")]
        let artistPins = [Pin(kind: .artist, ref: "mb:8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11", label: "Portishead",
                              navidromeId: "ar-stale", mbid: "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11"),
                          Pin(kind: .artist, ref: "name:bjork", label: "Bj\u{F6}rk", navidromeId: "ar-bjork", cover: "c")]
        let shown = PinShelf.artists(artistPins, in: artists, finding: false)
        #expect(shown.map(\.listed) == [true, false])
        #expect(shown[1].artist.name == "Bj\u{F6}rk" && shown[1].artist.id == "ar-bjork" && shown[1].artist.coverArt == "c")
    }

    // MARK: Edit

    @Test func editsListNeverMovesTheOtherKindOrAPinMadeSince() {
        func pin(_ kind: PinKind, _ ref: String) -> Pin { Pin(kind: kind, ref: ref, label: ref) }
        let all = [pin(.album, "store:1"), pin(.artist, "name:a"), pin(.album, "store:2"), pin(.album, "store:3")]
        let from = ["album:store:1", "album:store:2", "album:store:3"]
        // reversed, store:2 unpinned: the albums' places filled in turn, the artist where it was, a place left over gone
        let arranged = PinRules.arranged(all, kind: .album, draft: ["album:store:3", "album:store:1"], from: from)
        #expect(arranged.map(\.ref) == ["store:3", "name:a", "store:1"])
        // a pin made since Edit began keeps its place, and one removed elsewhere stays removed
        let since = [pin(.album, "store:9"), pin(.album, "store:1"), pin(.artist, "name:a"), pin(.album, "store:3")]
        let after = PinRules.arranged(since, kind: .album, draft: ["album:store:3", "album:store:2", "album:store:1"],
                                      from: from)
        #expect(after.map(\.ref) == ["store:9", "store:3", "name:a", "store:1"])
        // nothing changed: the list as it was
        #expect(PinRules.arranged(all, kind: .album, draft: from, from: from) == all)
        // the PUT names the arranged list, `known` what it was made from
        let body = PinRules.orderBody(arranged, made: all)
        #expect(body.pins.map(\.ref) == ["store:3", "name:a", "store:1"] && body.known?.count == 4)
    }

    @Test func aDraggedRowLandsAsTheWebsDoes() {
        #expect(PinRules.dropIndex(start: 1, dy: 61, pitch: 60, count: 4) == 2)
        #expect(PinRules.dropIndex(start: 1, dy: -200, pitch: 60, count: 4) == 0)
        #expect(PinRules.dropIndex(start: 1, dy: 900, pitch: 60, count: 4) == 3)
        #expect(PinRules.dropIndex(start: 1, dy: 29, pitch: 60, count: 4) == 1)
        #expect(PinRules.dropIndex(start: 2, dy: 10, pitch: 0, count: 4) == 2)
        #expect(PinRules.dragOffset(index: 1, start: 1, landing: 3, dy: 130, pitch: 60) == 130)
        #expect(PinRules.dragOffset(index: 2, start: 1, landing: 3, dy: 130, pitch: 60) == -60)
        #expect(PinRules.dragOffset(index: 0, start: 2, landing: 0, dy: -130, pitch: 60) == 60)
        #expect(PinRules.dragOffset(index: 3, start: 1, landing: 2, dy: 60, pitch: 60) == 0)
        #expect(PinRules.moved(["a", "b", "c"], from: 0, to: 2) == ["b", "c", "a"])
        #expect(PinRules.moved(["a", "b", "c"], from: 5, to: 0) == ["a", "b", "c"])
    }

    /// Edit's list, the model's (so Find typed into, or a page left, keeps it until Done): a move is by the rows drawn,
    /// put by key, so a key no longer drawn never shifts it; Done has something to send only once it changed.
    @Test func editsDraftMovesByTheRowsDrawnAndKnowsWhenItChanged() {
        var edit = PinEdit(["album:a", "album:b", "album:c", "album:d"])
        #expect(!edit.changed && edit.draft == edit.from)
        // the rows as drawn - "album:b" unpinned elsewhere since, so not drawn: the last row (d) put where the first (a) is
        edit.move(from: 2, to: 0, rows: ["album:a", "album:c", "album:d"])
        #expect(edit.draft == ["album:d", "album:a", "album:b", "album:c"])
        #expect(edit.changed)
        // with every row drawn, a move is the web's moveTo
        var whole = PinEdit(["album:a", "album:b", "album:c"])
        whole.move(from: 0, to: 2, rows: whole.draft)
        #expect(whole.draft == ["album:b", "album:c", "album:a"])
        // nowhere, or past an end: nothing
        whole.move(from: 1, to: 1, rows: whole.draft)
        whole.move(from: 0, to: 3, rows: whole.draft)
        whole.move(from: -1, to: 0, rows: whole.draft)
        #expect(whole.draft == ["album:b", "album:c", "album:a"])
        // unpinned in Edit: out of the draft, Done unpins it; put back in place, nothing to send
        var out = PinEdit(["album:a", "album:b"])
        out.remove("album:a")
        #expect(out.draft == ["album:b"] && out.changed)
        var back = PinEdit(["album:a", "album:b"])
        back.move(from: 0, to: 1, rows: back.draft)
        back.move(from: 1, to: 0, rows: back.draft)
        #expect(!back.changed)
    }

    // MARK: kept across launches (the review's fix 1)

    /// The person's last answer, kept on disk, draws the part before deadwax has answered anything - and deadwax's
    /// answer, once in hand, is what shows; a kept answer never stands in for it in the controls.
    @Test func aKeptAnswerDrawsBeforeAnyAnswerAndTheFreshOneInItsPlace() throws {
        let kept = try PinsAnswers.answer(try PinsAnswers.step("every pin, newest first"))
        let fresh = try PinsAnswers.answer(try PinsAnswers.step("an album you have"))
        #expect(kept.pins.map(\.key) != fresh.pins.map(\.key))
        var book = PinBook()
        book.restore(kept)
        // drawn at once, nothing asked: the Pinned part and the sidebar from what was kept
        #expect(book.shown == kept.pins && book.word == kept.pins)
        #expect(PinShelf.shows(book.shown, kind: .album, finding: false))
        // the controls still wait for deadwax: nothing kept counts as its answer
        #expect(!book.known && book.confirmed == nil && book.canSave)
        // the fresh answer updates it in place
        let asked = book.send()
        let took = book.take(fresh, asked: asked)
        #expect(took && book.shown == fresh.pins && book.word == fresh.pins && book.known)
        // a kept answer read after deadwax answered is older than its word: never drawn over it
        book.restore(kept)
        #expect(book.shown == fresh.pins)
        // no pins kept is kept too: the page draws without a Pinned part at once
        var none = PinBook()
        none.restore(PinsAnswer(pins: []))
        #expect(none.shown == [] && !PinShelf.shows(none.shown, kind: .album, finding: false))
        // nothing kept (a person's first open): nothing drawn until deadwax answers
        var first = PinBook()
        first.restore(nil)
        #expect(first.shown == nil)
        // a change made over the kept answer shows at once over it
        var over = PinBook()
        over.restore(kept)
        let dummy = try PinsAnswers.target(try #require(try PinsAnswers.step("an album you have").source))
        let unpin = over.lay(.unpin(dummy))
        #expect(over.shown?.count == kept.pins.count - 1)
        over.settle(unpin)
        #expect(over.shown == kept.pins)
    }

    /// Every answer the routes sent reads back from the kept record exactly as it was read; the record is drawn only
    /// for the server and person it was written for.
    @Test func aKeptAnswerReadsBackAsReadAndOnlyForWhoseItIs() throws {
        let server = "http://192.168.1.10:8090"
        for step in try PinsAnswers.load().steps where step.status == 200 {
            let answer = try PinsAnswers.answer(step)
            let record = KeptPins(server: server, user: "james", at: 1_791_210_151_000, answer: answer)
            let read = try #require(KeptPins.read(try record.encoded(), server: server, user: "james"), "\(step.name)")
            #expect(read == record && read.answer == answer, "\(step.name)")
            #expect(read.answer.pins.allSatisfy { (pin: Pin) -> Bool in !pin.pending })
        }
        let data = try KeptPins(server: server, user: "james", at: 1, answer: PinsAnswer(pins: [], canSave: false)).encoded()
        let none = try #require(KeptPins.read(data, server: server, user: "james"))
        #expect(none.answer.pins.isEmpty && !none.answer.canSave)
        #expect(KeptPins.read(data, server: server, user: "ethan") == nil)
        #expect(KeptPins.read(data, server: server, user: "James") == nil)
        #expect(KeptPins.read(data, server: server, user: "") == nil)
        #expect(KeptPins.read(data, server: "http://192.168.1.11:8090", user: "james") == nil)
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["version"] = KeptPins.currentVersion + 1
        #expect(KeptPins.read(try JSONSerialization.data(withJSONObject: object), server: server, user: "james") == nil)
        #expect(KeptPins.read(Data("not json".utf8), server: server, user: "james") == nil)
        #expect(KeptPins.read(Data(#"{"pins":[],"can_save":true}"#.utf8), server: server, user: "james") == nil)
        // where: beside the album lists, a file per person, every name its own (KeptAlbumIndex.safeName)
        #expect(KeptPins.folder(server: server) == [KeptAlbumIndex.safeName(server), "pins"])
        #expect(KeptPins.fileName(user: "james") == "user-james.json")
        #expect(KeptPins.fileName(user: "../x") == "user-%2E%2E%2Fx.json")
        #expect(KeptPins.fileName(user: "a.b") != KeptPins.fileName(user: "a%2Eb"))
    }

    /// The re-review's A: a whole-list PUT waits for deadwax's own answer. Monday's pins were A, B, C (kept on this
    /// phone); on Tuesday the web dragged C to the top. Opened on Wednesday, the kept A, B, C is drawn at once - but
    /// an Unpin of B made from it would name [A, C] against a `known` of [A, B, C], and deadwax would take it as meant,
    /// undoing Tuesday's move. So Edit and the sidebar's Unpin wait for `answered`; a failed read doesn't count either.
    @Test func aWholeListPutWaitsForDeadwaxsAnswerNeverAKeptOne() {
        func pin(_ ref: String) -> Pin { Pin(kind: .album, ref: ref, label: ref) }
        let monday = PinsAnswer(pins: [pin("store:a"), pin("store:b"), pin("store:c")])
        let tuesday = PinsAnswer(pins: [pin("store:c"), pin("store:a"), pin("store:b")])
        var book = PinBook()
        book.restore(monday)
        #expect(book.shown == monday.pins && !book.answered && !book.known)
        // the read failed: the toggles may go (each names one thing), a whole-list PUT may not
        book.failed()
        #expect(book.known && !book.answered)
        // deadwax's answer: now Unpin of B is made from its word, and Tuesday's move stands
        let asked = book.send()
        book.take(tuesday, asked: asked)
        #expect(book.answered && book.word == tuesday.pins)
        let keys = tuesday.pins.map(\.key)
        let op = PinOp.arrange(.album, draft: keys.filter { (key: String) -> Bool in key != "album:store:b" }, from: keys)
        #expect(PinRules.apply(op, to: book.word ?? []).map(\.ref) == ["store:c", "store:a"])
    }

    /// The re-review's B: a pin made while Edit is open - here a moment ago, or on another device - joins Edit's rows
    /// once deadwax has it, at the top, where deadwax puts it; Done can move or unpin it, and leaves it there untouched.
    @Test func aPinMadeWhileEditIsOpenJoinsItAtTheTop() {
        var edit = PinEdit(["album:a", "album:b"])
        edit.move(from: 1, to: 0, rows: edit.draft)
        #expect(edit.draft == ["album:b", "album:a"])
        // deadwax's answer, with the new pin first
        let joined = edit.taking(["album:n", "album:a", "album:b"])
        #expect(joined && edit.from == ["album:n", "album:a", "album:b"] && edit.draft == ["album:n", "album:b", "album:a"])
        // the same answer again: nothing new
        let again = edit.taking(["album:n", "album:a", "album:b"])
        #expect(!again && edit.draft == ["album:n", "album:b", "album:a"])
        // joined and untouched: nothing for Done to send
        var still = PinEdit(["album:a"])
        still.taking(["album:n", "album:a"])
        #expect(!still.changed)
        // moved to the end in Edit, Done puts it there; unpinned in Edit, Done unpins it
        func pin(_ ref: String) -> Pin { Pin(kind: .album, ref: ref, label: ref) }
        let word = [pin("n"), pin("a"), pin("b")]
        var last = PinEdit(["album:a", "album:b"])
        last.taking(word.map(\.key))
        last.move(from: 0, to: 2, rows: last.draft)
        #expect(PinRules.arranged(word, kind: .album, draft: last.draft, from: last.from).map(\.ref) == ["a", "b", "n"])
        var out = PinEdit(["album:a", "album:b"])
        out.taking(word.map(\.key))
        out.remove("album:n")
        #expect(PinRules.arranged(word, kind: .album, draft: out.draft, from: out.from).map(\.ref) == ["a", "b"])
    }

    // MARK: a Done that wasn't kept (Q17)

    /// Refused, Edit is open again as Done sent it, with any pin made meanwhile at its top: Done again sends the same.
    @Test func aRefusedDoneComesBackAsItWasSent() {
        var edit = PinEdit(["album:a", "album:b", "album:c"])
        edit.move(from: 2, to: 0, rows: edit.draft)
        edit.remove("album:b")
        #expect(!edit.unkept)
        let sent = edit.draft
        // deadwax still has what it had
        edit.refused(over: ["album:a", "album:b", "album:c"])
        #expect(edit.unkept && edit.draft == sent && edit.changed)
        #expect(!edit.landed(in: ["album:a", "album:b", "album:c"]))
        // put back by hand as it was before: still sent, since the refused one may have been kept
        var undone = PinEdit(["album:a", "album:b"])
        undone.move(from: 1, to: 0, rows: undone.draft)
        undone.refused(over: ["album:a", "album:b"])
        undone.move(from: 1, to: 0, rows: undone.draft)
        #expect(undone.draft == undone.from && undone.changed)
        // a pin made while it was out
        var joined = PinEdit(["album:a", "album:b"])
        joined.move(from: 1, to: 0, rows: joined.draft)
        joined.refused(over: ["album:n", "album:a", "album:b"])
        #expect(joined.draft == ["album:n", "album:b", "album:a"] && joined.from == ["album:n", "album:a", "album:b"])
    }

    /// A Done whose answer was lost was kept all the same: deadwax's word has the very pins it sent, in its order.
    @Test func aDoneKeptUnheardIsKnownByDeadwaxsWord() {
        var edit = PinEdit(["album:a", "album:b", "album:c"])
        edit.move(from: 2, to: 0, rows: edit.draft)
        edit.remove("album:b")
        edit.refused(over: ["album:a", "album:b", "album:c"])
        #expect(edit.landed(in: ["album:c", "album:a"]))
        // another order, a pin more or a pin less isn't it
        #expect(!edit.landed(in: ["album:a", "album:c"]))
        #expect(!edit.landed(in: ["album:c", "album:a", "album:b"]))
        #expect(!edit.landed(in: ["album:c"]))
        // with a pin made elsewhere since, once it has joined
        let word = ["album:n", "album:c", "album:a"]
        #expect(!edit.landed(in: word))
        edit.taking(word)
        #expect(edit.landed(in: word))
        // changed since it came back: the new change is still to send, whatever deadwax has
        var changed = edit
        changed.move(from: 0, to: 2, rows: changed.draft)
        #expect(!changed.landed(in: word) && !changed.landed(in: changed.draft))
        // every pin let go
        var none = PinEdit(["album:a"])
        none.remove("album:a")
        none.refused(over: ["album:a"])
        #expect(none.landed(in: []) && !none.landed(in: ["album:a"]))
    }

    /// Edit waits while its own Done is out, of that kind alone, until it is answered either way.
    @Test func editWaitsForTheAnswerToItsLastDone() throws {
        var book = PinBook()
        #expect(!book.arranging(.album))
        let dummy = try PinsAnswers.target(try #require(try PinsAnswers.step("an album you have").source))
        let toggled = book.lay(.unpin(dummy))
        #expect(!book.arranging(.album))
        let done = book.lay(.arrange(.album, draft: ["album:b", "album:a"], from: ["album:a", "album:b"]))
        #expect(book.arranging(.album) && !book.arranging(.artist))
        book.settle(toggled)
        #expect(book.arranging(.album))
        book.settle(done)
        #expect(!book.arranging(.album))
    }

    /// Never one whose Done wasn't sent: held offline, or simply open, whatever deadwax's word comes to.
    @Test func anEditWhoseDoneWasNotSentIsNeverTakenAsKept() {
        var open = PinEdit(["album:a", "album:b"])
        #expect(!open.landed(in: ["album:a", "album:b"]))
        open.move(from: 1, to: 0, rows: open.draft)
        #expect(!open.landed(in: ["album:b", "album:a"]) && !open.unkept)
        open.held()
        #expect(open.unkept && open.draft == ["album:b", "album:a"])
        #expect(!open.landed(in: ["album:b", "album:a"]))
        // refused, then changed, then held: still not
        var held = PinEdit(["album:a", "album:b"])
        held.refused(over: ["album:a", "album:b"])
        held.move(from: 1, to: 0, rows: held.draft)
        held.held()
        #expect(!held.landed(in: ["album:b", "album:a"]))
    }

    // MARK: the review's fixes 7 and 8

    /// Done while deadwax can't be reached says the web's "Not saved." with ErrorWords' own for a request that can't
    /// reach deadwax - what a refused Done says of one that went out and found nothing.
    @Test func doneOfflineSaysNotSavedInTheWebsWords() {
        #expect(PinWords.notSavedOffline == "Not saved. Can't connect to deadwax. Check your connection, then try again.")
        #expect(PinWords.notSavedOffline == ErrorWords.notice(PinWords.notSaved, URLError(.notConnectedToInternet)))
    }

    /// The Albums page's part is above the list, and above an empty one, Yours and All alike - never a spinner, a
    /// failure or Find's nothing.
    @Test func thePinnedPartIsDrawnAboveAnEmptyListToo() {
        #expect(PinShelf.drawnAbove(.albums))
        #expect(PinShelf.drawnAbove(.emptyLibrary))
        #expect(PinShelf.drawnAbove(.noAlbums))
        #expect(!PinShelf.drawnAbove(.loading))
        #expect(!PinShelf.drawnAbove(.failed))
        #expect(!PinShelf.drawnAbove(.noMatch("No albums match")))
        // an empty list's pins, drawn from their own cards
        let pins = [Self.albumPin("store:9", "Third", navidrome: "nd-third")]
        #expect(PinShelf.albums(pins, in: [], finding: false).map(\.album.name) == ["Third"])
        #expect(PinShelf.artists([Pin(kind: .artist, ref: "name:bjork", label: "Bjork", navidromeId: "ar-bjork")],
                                 in: [], finding: false).count == 1)
    }
}
