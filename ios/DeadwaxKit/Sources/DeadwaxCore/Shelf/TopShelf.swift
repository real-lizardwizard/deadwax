import Foundation

/// The Apple TV's Top Shelf (T8; notes/ios.md "The Apple TV, T8: the Top Shelf"): what the person played last, over deadwax's
/// icon on the Home Screen. An extension of its own draws it, and knows this list and nothing else - no session, no server's
/// address, nobody's name - as deadwax left it in the folder the two share (TopShelfFolder).
///
/// This folder, Shelf, is compiled twice: into Core, for the app, and into the extension itself, which links nothing of ours - so
/// nothing in it may use the rest of Core.
public struct TopShelf: Codable, Sendable, Equatable {
    /// An album on it: its id, for the address a press opens; its name, the one line tvOS draws, under the cover the remote is on;
    /// its cover's file, beside the list - nil when it has none.
    public struct Album: Codable, Sendable, Equatable {
        public let id: String
        public let name: String
        public let picture: String?

        public init(id: String, name: String, picture: String? = nil) {
            self.id = id
            self.name = name
            self.picture = picture
        }
    }

    /// The list's shape, one more whenever it changes: an extension and a list of two builds, just after an update, say nothing to
    /// each other rather than something wrong.
    public static let format = 1

    public let format: Int
    public let albums: [Album]

    public init(_ albums: [Album]) {
        format = Self.format
        self.albums = albums
    }

    public static let most = 12
    /// The App Group deadwax and its extension are both signed with (Config/TV.entitlements).
    public static let group = "group.net.lizardlounge.deadwax"
    /// The row's name: Home's own shelf's (TVWords.recentlyPlayed).
    public static let title = "Recently Played"
}

/// The address a press on the Top Shelf opens deadwax with: `deadwax://album/<id>`. It names an album's page and can ask for
/// nothing else, whatever app on the Apple TV opens it: read letter for letter, one part of 1 to 64 letters, digits, `-` or `_`,
/// and nothing before or after - but `/play` for a press of Play/Pause: that the page starts it, if it may (TVTopShelf.has).
public enum TopShelfAddress {
    public static let scheme = "deadwax"
    private static let start = "\(scheme)://album/"
    private static let play = "/play"

    /// Nil for an id it can't carry.
    public static func of(album id: String, plays: Bool = false) -> URL? { fits(id) ? URL(string: start + id + (plays ? play : "")) : nil }

    /// The album it names, and whether it is to start - nil for any other address.
    public static func album(in url: URL) -> (id: String, plays: Bool)? {
        let text = url.absoluteString
        guard text.utf8.starts(with: start.utf8) else { return nil }
        let rest = text.utf8.dropFirst(start.utf8.count)
        let plays = rest.suffix(play.utf8.count).elementsEqual(play.utf8)
        let id = String(decoding: rest.dropLast(plays ? play.utf8.count : 0), as: UTF8.self)
        return fits(id) ? (id, plays) : nil
    }

    private static func fits(_ id: String) -> Bool {
        (1 ... 64).contains(id.utf8.count) && id.utf8.allSatisfy { (byte: UInt8) -> Bool in
            switch byte {
            case UInt8(ascii: "a") ... UInt8(ascii: "z"), UInt8(ascii: "A") ... UInt8(ascii: "Z"),
                 UInt8(ascii: "0") ... UInt8(ascii: "9"), UInt8(ascii: "-"), UInt8(ascii: "_"): return true
            default: return false
            }
        }
    }
}

/// The folder deadwax and its Top Shelf share: the list, and its covers beside it. On an Apple TV nothing in the group's own
/// folder but Library/Caches can be written, and tvOS may empty that while deadwax isn't running: there is no list then, and the
/// Top Shelf is its fixed picture until deadwax is next opened.
public struct TopShelfFolder: Sendable {
    private static let list = "shelf.json"
    private let folder: URL

    /// In the group's own folder.
    public init(group: URL) {
        folder = group.appendingPathComponent("Library/Caches/shelf", isDirectory: true)
    }

    private func file(_ name: String) -> URL { folder.appendingPathComponent(name) }

    /// The list as it stands. None, one that can't be read or one of another format is nil.
    public func read() -> TopShelf? {
        guard let data = try? Data(contentsOf: file(Self.list)), let shelf = try? JSONDecoder().decode(TopShelf.self, from: data),
              shelf.format == TopShelf.format else { return nil }
        return shelf
    }

    /// Nothing is kept of a list that isn't read, its covers with it: asked before any cover here is taken for this build's.
    public func clearUnread() { if read() == nil { remove() } }

    public func holds(_ picture: String) -> Bool { FileManager.default.fileExists(atPath: file(picture).path) }

    /// A cover's file: nil when there is none by that name in the folder itself.
    public func picture(_ name: String?) -> URL? {
        guard let name, !name.isEmpty, !name.contains("/"), !name.hasPrefix("."), holds(name) else { return nil }
        return file(name)
    }

    /// `shelf` in place of the list there is: its new covers, then the list in one move, then the covers no album on it has are
    /// taken away. What can't be written leaves the list as it was.
    public func write(_ shelf: TopShelf, new pictures: [String: Data]) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            for (name, data) in pictures { try data.write(to: file(name), options: .atomic) }
            try JSONEncoder().encode(shelf).write(to: file(Self.list), options: .atomic)
        } catch {
            sweep(keeping: read())
            throw error
        }
        sweep(keeping: shelf)
    }

    /// Nothing left of it. The list first: with it gone there is nothing to draw, whatever becomes of the rest.
    public func remove() {
        try? FileManager.default.removeItem(at: file(Self.list))
        try? FileManager.default.removeItem(at: folder)
    }

    private func sweep(keeping shelf: TopShelf?) {
        let kept = Set((shelf?.albums ?? []).compactMap(\.picture) + [Self.list])
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where !kept.contains(name) {
            try? FileManager.default.removeItem(at: file(name))
        }
    }
}
