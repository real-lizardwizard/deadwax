/// New Playlist's page on the Apple TV (notes/ios.md "New Playlist"): the name as it is typed, and when Create makes one.
///
/// The keyboard's Done puts the remote on Create and makes nothing, since a playlist made can't be taken out again there. Pressed twice
/// by mistake it would, so Create takes no press just after the remote comes to it, for as long as the rows of Add to a Playlist do.
public struct TVNewPlaylist: Sendable, Equatable {
    public private(set) var name = ""
    /// It is on its way.
    public private(set) var creating = false
    private var since: Double?

    public init() {}

    /// The field's text after a keystroke, kept within the phone's bound.
    public mutating func type(_ typed: String) {
        name = PlaylistEdit.typed(typed, was: name, max: PlaylistRules.nameMax)
    }

    /// The remote has come to Create, from wherever it was. `now`: seconds of a clock that only goes on.
    public mutating func reached(at now: Double) { since = now }

    /// `busy`: another write of a playlist is out.
    public func ready(online: Bool, busy: Bool) -> Bool {
        !creating && online && !busy && !PlaylistEdit.trimmed(name).isEmpty
    }

    /// Create pressed: the name to send, as the phone sends it, or nil for a press that does nothing.
    public mutating func send(online: Bool, busy: Bool, at now: Double) -> String? {
        guard ready(online: online, busy: busy), since.map({ now - $0 >= TVPlaylistRows.settles }) ?? true else { return nil }
        creating = true
        return PlaylistEdit.trimmed(name)
    }

    /// Made, or not: the name stays as it was typed.
    public mutating func answered() { creating = false }
}
