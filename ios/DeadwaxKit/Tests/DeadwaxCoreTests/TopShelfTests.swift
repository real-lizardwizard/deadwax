import Foundation
import Testing
@testable import DeadwaxCore

/// The Apple TV's Top Shelf (T8): what is put on it, the address a press opens, what becomes of a press, and the folder deadwax
/// writes and the extension reads.
@Suite struct TopShelfTests {
    // MARK: what is put on it

    /// The extension can't read TVWords: the shared file says the row's name for itself.
    @Test func itsRowIsHomesOwnByName() { #expect(TopShelf.title == TVWords.recentlyPlayed.titled) }

    private func album(_ id: String, _ name: String? = "Name", cover: String? = nil) -> IndexAlbum {
        IndexAlbum(id: id, name: name, coverArt: cover)
    }

    @Test func theFirstTwelveInTheirOwnOrder() {
        let played = (1 ... 20).map { album("a\($0)", "Album \($0)", cover: "al-\($0)") }
        let wanted = TopShelf.wanted(played)
        #expect(wanted.map(\.album.id) == (1 ... 12).map { "a\($0)" })
        #expect(wanted.map(\.album.name) == (1 ... 12).map { "Album \($0)" })
        #expect(wanted.map(\.cover) == (1 ... 12).map { "al-\($0)" })
        #expect(TopShelf.wanted([]).isEmpty)
    }

    @Test func oneNoAddressCanCarryIsLeftOutAndTheNextTakesItsPlace() {
        let played = [album("a b"), album("")] + (1 ... 12).map { album("a\($0)") }
        #expect(TopShelf.wanted(played).map(\.album.id) == (1 ... 12).map { "a\($0)" })
    }

    @Test func aCoversFileIsNamedByTheAlbumAndTheCover() throws {
        let one = try #require(TopShelf.wanted([album("a1", cover: "al-a1_1")]).first?.album.picture)
        let same = TopShelf.wanted([album("a1", "Another name", cover: "al-a1_1")]).first?.album.picture
        let changed = TopShelf.wanted([album("a1", cover: "al-a1_2")]).first?.album.picture
        #expect(one == same && one != changed)
        #expect(one.hasPrefix("a1-") && one.hasSuffix(".jpg"))
        // a cover's id is Navidrome's to choose: none of it is a file's name
        let odd = try #require(TopShelf.wanted([album("a1", cover: "../../x")]).first?.album.picture)
        #expect(!odd.contains("/") && !odd.contains(".."))
        for none in [nil, ""] as [String?] {
            let bare = try #require(TopShelf.wanted([album("a1", nil, cover: none)]).first)
            #expect(bare.album == TopShelf.Album(id: "a1", name: "") && bare.cover == nil)
        }
    }

    @Test func aPicturesMiddleIsItsShorterSideSquare() {
        let cases: [(Int, Int, (Int, Int, Int))] = [(1024, 1024, (0, 0, 1024)), (1024, 900, (62, 0, 900)),
                                                    (500, 801, (0, 150, 500)), (1, 3, (0, 1, 1))]
        for (width, height, wanted) in cases {
            #expect(TopShelf.middle(width: width, height: height) == wanted)
        }
    }

    // MARK: the address

    @Test func anAddressReadsBackAsTheAlbumItWasMadeOf() throws {
        for id in ["a", "4kF9xQ2ZtR0bLm7Yc1VwPd", "0a1b2c3d-4e5f-6071-8293-a4b5c6d7e8f9", "A_z-9", String(repeating: "x", count: 64)] {
            let page = try #require(TopShelfAddress.of(album: id)), play = try #require(TopShelfAddress.of(album: id, plays: true))
            #expect(page.absoluteString == "deadwax://album/\(id)" && play.absoluteString == "deadwax://album/\(id)/play")
            // Select's asks for the page alone (ruling SP-7), Play's for the album to start too
            #expect(try #require(TopShelfAddress.album(in: page)) == (id, false))
            #expect(try #require(TopShelfAddress.album(in: play)) == (id, true))
        }
        // an album whose id is that word is an album
        let named = try #require(URL(string: "deadwax://album/play"))
        #expect(try #require(TopShelfAddress.album(in: named)) == ("play", false))
    }

    @Test func anIdNoAddressCanCarryMakesNone() {
        for id in ["", "a b", "a/b", "a?b", "a#b", "a.b", "a%20b", "é", "a\n", "..", String(repeating: "x", count: 65)] {
            #expect(TopShelfAddress.of(album: id) == nil && TopShelfAddress.of(album: id, plays: true) == nil, "\(id)")
        }
    }

    @Test func nothingButAnAlbumsAddressIsRead() throws {
        for text in ["deadwax://album/", "deadwax://album", "deadwax://album/a1/", "deadwax://album/a1/play/", "deadwax://album//a1",
                     "deadwax://album/a1/play/play", "deadwax://album/a1//play", "deadwax://album//play", "deadwax://album/a1/Play",
                     "deadwax://album/a1/play?now=1", "deadwax://album/a1/play#now", "deadwax://album/a1%2Fplay", "deadwax://album/a1/pause",
                     "deadwax://album/play/a1", "deadwax://album/a%201/play", "deadwax://ALBUM/a1/play", "http://album/a1/play",
                     "deadwax://album/a1?play=1", "deadwax://album/a1#play", "deadwax://album/a%201", "deadwax://album/a.1",
                     "deadwax://user@album/a1", "deadwax://user:word@album/a1", "deadwax://album:80/a1", "deadwax://play/a1",
                     "deadwax://signout", "deadwax:album/a1", "deadwax:///album/a1", "DEADWAX://album/a1", "deadwax://ALBUM/a1",
                     "deadwaxx://album/a1", "http://album/a1", "file:///album/a1", "album/a1",
                     "deadwax://album/" + String(repeating: "x", count: 65)] {
            let url = try #require(URL(string: text), "\(text)")
            #expect(TopShelfAddress.album(in: url) == nil, "\(text)")
        }
    }

    // MARK: a press

    @Test func aPressInTheAppOpensAtOnceAndOnce() {
        var press = TopShelfPress()
        #expect(press.pressed("a1", plays: false, in: .app, at: 5) == TopShelfPress.Pressed(album: "a1", until: nil))
        #expect(press.moved(to: .app) == nil)
        #expect(press == TopShelfPress())
    }

    /// (Ruling SP-3) Thirty seconds from the press itself, however long deadwax took to say who this is.
    @Test func aPressOfPlayIsGoodForThirtySeconds() {
        var press = TopShelfPress()
        #expect(press.pressed("a1", plays: true, in: .app, at: 5) == TopShelfPress.Pressed(album: "a1", until: 35))
        #expect(press.pressed("a1", plays: true, in: .asking, at: 100) == nil)
        #expect(press.moved(to: .app) == TopShelfPress.Pressed(album: "a1", until: 130))
    }

    /// Left while deadwax is asked who this is, it opens the page on the way back and starts nothing.
    @Test func oneKeptAsDeadwaxLeavesTheFrontOnlyOpens() {
        var press = TopShelfPress()
        press.left()
        #expect(press == TopShelfPress())
        #expect(press.pressed("a1", plays: true, in: .asking, at: 5) == nil)
        press.left()
        #expect(press.moved(to: .app) == TopShelfPress.Pressed(album: "a1", until: nil))
    }

    @Test func oneMadeWhileDeadwaxIsAskedIsKeptTheNewestAlone() {
        var press = TopShelfPress()
        #expect(press.pressed("a1", plays: true, in: .asking, at: 5) == nil)
        #expect(press.pressed("a2", plays: false, in: .asking, at: 6) == nil)
        #expect(press.moved(to: .asking) == nil)
        #expect(press.moved(to: .app) == TopShelfPress.Pressed(album: "a2", until: nil))
        #expect(press.moved(to: .app) == nil)
    }

    @Test func oneIsLetGoAnywhereElseForGood() {
        var press = TopShelfPress()
        #expect(press.pressed("a1", plays: true, in: .elsewhere, at: 5) == nil)
        #expect(press.moved(to: .app) == nil)
        #expect(press.pressed("a1", plays: true, in: .asking, at: 5) == nil)
        #expect(press.moved(to: .elsewhere) == nil)
        #expect(press.moved(to: .asking) == nil)
        #expect(press.moved(to: .app) == nil)
    }

    // MARK: the folder

    /// A group's folder, gone after.
    private func inAGroup(_ body: (TopShelfFolder, URL) throws -> Void) throws {
        let group = FileManager.default.temporaryDirectory.appendingPathComponent("deadwax-shelf-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: group) }
        try body(TopShelfFolder(group: group), group.appendingPathComponent("Library/Caches/shelf"))
    }

    private func names(_ folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    private let one = TopShelf([TopShelf.Album(id: "a1", name: "One", picture: "a1.jpg"), TopShelf.Album(id: "a2", name: "Two")])

    @Test func whatIsWrittenIsRead() throws {
        try inAGroup { folder, place in
            #expect(folder.read() == nil)
            try folder.write(one, new: ["a1.jpg": Data("1".utf8)])
            #expect(folder.read() == one)
            #expect(names(place) == ["a1.jpg", "shelf.json"])
            #expect(folder.holds("a1.jpg") && !folder.holds("a2.jpg"))
            #expect(try Data(contentsOf: #require(folder.picture("a1.jpg"))) == Data("1".utf8))
        }
    }

    @Test func theListSaysTheAlbumsAndNothingOfWhoseTheyAre() throws {
        try inAGroup { folder, place in
            try folder.write(one, new: [:])
            let said = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: place.appendingPathComponent("shelf.json")))
                as? [String: Any])
            #expect(Set(said.keys) == ["format", "albums"] && said["format"] as? Int == TopShelf.format)
            #expect(said["albums"] as? [[String: String]] == [["id": "a1", "name": "One", "picture": "a1.jpg"], ["id": "a2", "name": "Two"]])
        }
    }

    @Test func aCoverStaysWhileItsAlbumDoesAndGoesWithIt() throws {
        try inAGroup { folder, place in
            try folder.write(one, new: ["a1.jpg": Data("1".utf8)])
            let next = TopShelf([TopShelf.Album(id: "a3", name: "Three", picture: "a3.jpg")] + one.albums)
            try folder.write(next, new: ["a3.jpg": Data("3".utf8)])
            #expect(names(place) == ["a1.jpg", "a3.jpg", "shelf.json"])
            try folder.write(TopShelf([next.albums[0]]), new: [:])
            #expect(names(place) == ["a3.jpg", "shelf.json"])
        }
    }

    @Test func whatCantBeWrittenLeavesTheListAsItWas() throws {
        try inAGroup { folder, place in
            try folder.write(one, new: ["a1.jpg": Data("1".utf8)])
            // a folder where a cover's file is to go: that one can't be written, whichever comes first
            let blocked = place.appendingPathComponent("a4.jpg/in")
            try FileManager.default.createDirectory(at: blocked, withIntermediateDirectories: true)
            let next = TopShelf([TopShelf.Album(id: "a3", name: "Three", picture: "a3.jpg"),
                                 TopShelf.Album(id: "a4", name: "Four", picture: "a4.jpg")])
            #expect(throws: (any Error).self) {
                try folder.write(next, new: ["a3.jpg": Data("3".utf8), "a4.jpg": Data("4".utf8)])
            }
            #expect(folder.read() == one)
            #expect(names(place) == ["a1.jpg", "shelf.json"])
        }
    }

    @Test func removedThereIsNothingOfItLeft() throws {
        try inAGroup { folder, place in
            folder.remove()
            try folder.write(one, new: ["a1.jpg": Data("1".utf8)])
            folder.remove()
            #expect(folder.read() == nil && folder.picture("a1.jpg") == nil)
            #expect(!FileManager.default.fileExists(atPath: place.path))
        }
    }

    @Test func aListThatIsntOneIsNone() throws {
        try inAGroup { folder, place in
            try folder.write(one, new: [:])
            for text in ["", "{", "[]", "{\"format\":1,\"albums\":[{\"id\":1}]}"] {
                try Data(text.utf8).write(to: place.appendingPathComponent("shelf.json"))
                #expect(folder.read() == nil, "\(text)")
            }
        }
    }

    /// Two builds just after an update: the extension of one and the list of the other.
    @Test func aListOfAnotherFormatIsNoneAndGoesWithItsCoversBeforeOneIsWritten() throws {
        try inAGroup { folder, place in
            for format in ["\"format\":\(TopShelf.format + 1),", "\"format\":0,", "\"format\":\"1\",", ""] {
                try folder.write(one, new: ["a1.jpg": Data("1".utf8)])
                folder.clearUnread()
                #expect(folder.read() == one && folder.holds("a1.jpg"), "one that is read stays")
                try Data("{\(format)\"albums\":[{\"id\":\"a1\",\"name\":\"One\",\"picture\":\"a1.jpg\"}]}".utf8)
                    .write(to: place.appendingPathComponent("shelf.json"))
                #expect(folder.read() == nil, "\(format)")
                folder.clearUnread()
                #expect(names(place).isEmpty && !folder.holds("a1.jpg"), "\(format)")
            }
        }
    }

    /// Compiled into the extension for itself, the folder has Foundation and nothing of ours.
    @Test func whatTheExtensionCompilesUsesFoundationAlone() throws {
        let core = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/DeadwaxCore/Shelf")
        #expect(names(core).filter { !$0.hasPrefix(".") } == ["TopShelf.swift"])
        let imports = try String(contentsOf: core.appendingPathComponent("TopShelf.swift"), encoding: .utf8)
            .split(separator: "\n").filter { $0.contains("import ") && !$0.hasPrefix("//") }
        #expect(imports == ["import Foundation"])
    }

    @Test func aPictureIsAFileOfTheFoldersOwn() throws {
        try inAGroup { folder, place in
            try folder.write(one, new: ["a1.jpg": Data("1".utf8)])
            try Data("2".utf8).write(to: place.deletingLastPathComponent().appendingPathComponent("out.jpg"))
            for name in [nil, "", "..", "../out.jpg", "/etc/hosts", "none.jpg", ".hidden"] as [String?] {
                #expect(folder.picture(name) == nil, "\(name ?? "nil")")
            }
        }
    }
}
