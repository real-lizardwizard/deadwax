import Foundation

// (Speed B, fix 8 - notes/ios.md "Speed B: what's redrawn (4 Dec)"; the speed audit's item 7) The side panel keeps its
// tabs: Lyrics, Info and Sources, switched away from, stay drawn but hidden under the tab showing, so a switch back
// finds them as they were - nothing made again and nothing asked again. Only the tab showing is seen, read by
// VoiceOver and hears the keys (MacPanels.swift's DockLayer); the Queue and the EQ are made as they are shown and let
// go as they are hidden, as before.
//
// A kept tab is about something - Lyrics the song playing, Info the row selected or else the song playing, Sources its
// Get and how its search stands - and is kept only while that stays what it was as the tab last showed. The moment it
// isn't (the song changed, another row selected, the search answered, deadwax gone or back) a hidden tab is let go,
// never drawn again: shown again, it is made afresh and asks as it always did. So a kept tab is never the last song's,
// the last row's or the last answer's - a hidden page about something else now is gone, not following it unseen. Its
// asks are by what is in its key, so a page kept hidden asks nothing new. Hiding doesn't stop a page's own work by
// itself: what would go on reads the app's `dockTabShown` and stands while hidden - the lyrics' clock, Info's Debug
// second hand, Album info's download progress and Sources' VoiceOver lines (Speed B's review; MacPanels.swift's
// DockLayer lists them).

extension MacDock {
    /// The tabs the panel keeps, hidden, while another shows: Lyrics, Info and Sources. The Queue (its keys and its
    /// pointer are MacQueue's, U3b's) and the EQ (its import sheet is presented from its page, its stack goes back to its
    /// root) are made as they are shown, as before.
    public static func keeps(_ tab: Tab) -> Bool {
        switch tab {
        case .lyrics, .info, .sources: return true
        case .upNext, .eq: return false
        }
    }

    /// What a kept tab is about, as words compared whole: a change in any part of it lets a hidden tab go.
    public enum About {
        /// Lyrics: the song playing (none: nothing playing, Lyrics' own words).
        public static func lyrics(song: String?) -> String {
            "song|\(song ?? "")"
        }

        /// Info: what it is about (`infoSubject`) and its id - the album, the artist or the song selected, else the song
        /// playing - and what its answers are asked by: who, deadwax reachable or not, and the writes to the album
        /// concerned and to the library (`written`: Edit album's to its album, and every managing write). Nil with
        /// nothing to be about: Info says "Nothing playing", and is kept as nothing.
        public static func info(_ subject: Subject, id: String?, person: Int, online: Bool, written: Int) -> String? {
            let what: String
            switch subject {
            case .selected(let kind): what = kind.rawValue
            case .playing: what = "playing"
            case .nothing: return nil
            }
            return "\(what)|\(id ?? "")|\(person)|\(online)|\(written)"
        }

        /// Sources: its Get (nil: none open), and everything its page says or does as it changes - the search's
        /// answer landing (`pending`, `landed`, `failed`, the Format it was scored by, why no pick was made), deadwax
        /// coming back (`online`: a failed search runs again), the quality floor's word (the chips made again), and who
        /// asks and what they may see (an error's words, the store's box). Nil with no Get.
        public static func sources(get: Int?, pending: Bool, landed: Int, failed: Bool, format: String?,
                                   notPicked: String?, online: Bool, floor: String?, person: Int, seesDetail: Bool,
                                   joins: Bool) -> String? {
            guard let get else { return nil }
            return [String(get), String(pending), String(landed), String(failed), format ?? "", notPicked ?? "",
                    String(online), floor ?? "", String(person), String(seesDetail), String(joins)]
                .joined(separator: "|")
        }
    }

    /// The panel's kept tabs (MacPanel's own state, let go with the panel): each with what it was about as it last
    /// showed.
    public struct Kept: Equatable, Sendable {
        /// The panel at a moment: the tab showing, and what each kept tab is about now (`About` - absent: nothing).
        public struct Moment: Equatable, Sendable {
            public let showing: Tab
            public let about: [Tab: String]

            public init(showing: Tab, about: [Tab: String]) {
                self.showing = showing
                self.about = about
            }
        }

        /// Each tab kept, and what it was about as it last showed.
        public private(set) var about: [Tab: String] = [:]

        public init() {}

        /// The tabs drawn, in the folder tabs' order: the one showing, whatever it is, and each kept tab still about
        /// what it was as it last showed - never one whose song, selection or answer has moved on, even before the
        /// change is heard (`moved`).
        public func drawn(_ moment: Moment) -> [Tab] {
            Tab.allCases.filter { (tab: Tab) -> Bool in
                if tab == moment.showing { return true }
                guard let was = about[tab] else { return false }
                return was == moment.about[tab]
            }
        }

        /// The panel moved from `was` to `moment` (the same, as it first shows): each hidden tab about something else
        /// now let go - for good: about it again later, it is still made afresh; the tab just hidden let go too while a
        /// field has the cursor (`typing`), so no hidden page holds it; and the tab showing kept with what it is about
        /// now - a tab that keeps, with something to be about.
        public mutating func moved(from was: Moment, to moment: Moment, typing: Bool) {
            for tab in Tab.allCases where tab != moment.showing && about[tab] != nil {
                if about[tab] != moment.about[tab] { about[tab] = nil }
            }
            if typing, was.showing != moment.showing { about[was.showing] = nil }
            if MacDock.keeps(moment.showing), let now = moment.about[moment.showing] {
                about[moment.showing] = now
            } else {
                about[moment.showing] = nil
            }
        }
    }
}
