import Foundation

/// The last pins answer of one (server, person), kept across launches - as the album lists are (KeptAlbumIndex), so
/// the Library's Pinned part and the Mac's sidebar draw at once as the app opens and as the person changes, rather
/// than landing over a page already drawn (notes/ios.md "Pins in the apps (27 Nov)", the review's fixes). An answer of
/// no pins is kept too: it is what lets a page draw without a Pinned part at once. Only a person's very first open on
/// a phone has nothing kept.
///
/// What is decided here, so it is tested on Linux: where an answer is kept (a folder per server, a file per person,
/// every name made safe and kept apart - KeptAlbumIndex's), and which bytes may be drawn: only a record of this
/// version, written for exactly this server and person.
public struct KeptPins: Codable, Sendable, Equatable {
    /// The record's shape; a record of another version is no answer (and the app deletes it).
    public static let currentVersion = 1

    public let version: Int
    /// ServerAddress.key
    public let server: String
    /// /me's `user`
    public let user: String
    /// when it was answered, milliseconds since 1970
    public let at: Int64
    public let answer: PinsAnswer

    public init(server: String, user: String, at: Int64, answer: PinsAnswer) {
        version = Self.currentVersion
        self.server = server
        self.user = user
        self.at = at
        self.answer = answer
    }

    /// Whether this record may be drawn for `server` and `user`: written by this version, for exactly them (compared
    /// as code units, as the names were sent).
    public func isFor(server: String, user: String) -> Bool {
        version == Self.currentVersion
            && self.server.utf16.elementsEqual(server.utf16) && self.user.utf16.elementsEqual(user.utf16)
    }

    /// The bytes to write.
    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    /// A record read back for `server` and `user` - nil for bytes that aren't one, or one that is anyone else's.
    public static func read(_ data: Data, server: String, user: String) -> KeptPins? {
        guard let record = try? JSONDecoder().decode(KeptPins.self, from: data),
              record.isFor(server: server, user: user) else { return nil }
        return record
    }

    // MARK: where it is kept

    /// The folder of a server's pins, inside the app's own: "<server>/pins".
    public static func folder(server: String) -> [String] { [KeptAlbumIndex.safeName(server), "pins"] }

    /// A person's answer: "user-<user>.json".
    public static func fileName(user: String) -> String { "user-\(KeptAlbumIndex.safeName(user)).json" }
}
