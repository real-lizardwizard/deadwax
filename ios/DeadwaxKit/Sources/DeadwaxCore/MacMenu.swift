import Foundation

// The Mac's menus and keys (the Mac app's plan 1.3; notes/ios.md "The Mac app, slice 2: menus, keys, right-click and the
// window"): what deadwax adds to the menu bar - Settings… in the app's menu, Find in Edit, Refresh in View, and the
// Controls menu - each item's words, its shortcut and whether it can be used now, from the player's state and the
// window's. The App draws these and nothing else (ios/App/Shared/MacCommands.swift); every rule is here, tested on
// Linux. The words are the app's own where it has them, never retyped: Play/Pause, Next and Previous the player's;
// Shuffle the name of Now Playing's Shuffle button (shuffleLabel - "Shuffle - shuffling your whole library", or "...all
// music", during a library's shuffle); the Repeat submenu the Repeat button's name with Repeat off (repeatLabel), and its
// three items what Up Next says to VoiceOver as Repeat changes (UpNextWords.repeatSaid: "Repeat off", "Repeat all",
// "Repeat one"); Refresh the Library's •••'s; Settings the tab's. Forward 10 Seconds, Back 10 Seconds and Go to Current
// Song are the Mac's own, as Music names them.
//
// (Slice 3, notes/ios.md "The Mac app, slice 3: the desktop frame") And the View menu's frame: Show Sidebar or Hide
// Sidebar (⌃⌘S, the Mac's own words for it), and the side panel's tabs - (the Mac redesign, R3, notes/ios.md "The
// redesign, slice R3: the side panel's tabs; the Now Playing sheet") Queue (⌥⌘U), Lyrics (⌥⌘L), Info (⌘I) and EQ (⌥⌘E),
// each ticked while its tab shows, one at a time (MacDock.toggled) - named as the tabs are. Queue is Up Next's own word
// since R3 (James, 25 Nov: "Queue on both").
//
// (Slice 6, notes/ios.md "The Mac app, slice 6: EQ files") And File's Import EQ File… (⌘O): the Mac's Open panel, a
// plain-text file whose EQ shows in its preview - the way a file opened with deadwax comes. From the pages alone, as
// Settings… and Find: not over the sign-in, and not over a sheet (the panel is the window's own, and a sheet is already
// up in front of it).
//
// (Slice 7, notes/ios.md "The Mac app, slice 7: managing on a big screen") And File's Save changes (⌘S): Server settings'
// own Save changes, the button's words and the button's rule (SettingsFlow.saveOpen) - only with a page of Server settings
// the one in front, as deep as the deepest sheet (so Set up Navidrome's sheet, which is one, counts, and any other sheet
// over the page dims it), and never under the sign-in. And Tab in a page's fields (`tab`): the next field in the order
// the page draws them.
//
// (The Mac's Row Size, notes/ios.md "The Mac's Row Size (2026-11-25)") And View's Row Size: a submenu of Small, Medium
// and Large, the one chosen ticked, then Make Bigger (⌘+) and Make Smaller (⌘−), each a size at a time and dimmed at
// its end (MacRowSize's sizes, kept on this Mac). ⌘+ is drawn as Finder draws Make Bigger - the + itself, which a US
// keyboard types as ⇧⌘= - and ⌘= is the same item's hidden second key (`alternateKey`), so either way it's typed works.
// Never dimmed for a sheet or the sign-in: it only changes how tall the rows are, kept for when they show - (V4a) but
// dimmed under the visualizer, whose page takes no key.
//
// (Last.fm, slice A3 - deadwax-plans/lastfm.md 3.5; notes/ios.md "Last.fm, slice A3") And Controls' Autoplay: a tick
// after Repeat's submenu, the Queue's chip's word (LastfmWords.autoplay), ticked while it is on - only while Last.fm
// is on (the chip is absent otherwise, and so is it), and dimmed with nothing queued as Repeat's are. And Shuffle dimmed
// while the queue has a station and Shuffle is off, as the Queue's chip is: shuffling would mix the station into the
// album - (A3's review) one already on can still be turned off.
//
// (U4b, notes/ios.md "The Mac editor's keys (U4b)") And the album editor's, while it is the page in front (Edit an
// album's, Needs a look's - `editor`): File's ⌘S is the foot's own Apply there - "Apply" on Release, the button's own
// words on Tags ("Apply to 3 tracks"), under the button's own rule - and never Next album, Delete, Artwork's or Lyrics'
// (dimmed on those); View's ⌘1-⌘5 its tabs by a fixed number (Release, Tags, Artwork, Lyrics, Delete - ⌘5 always
// Delete), the one shown ticked; and in queue mode ⌘[ and ⌘] Previous Album and Next Album, the queue bar's ‹ and Skip ›
// (James, 3 Dec: "Yes, step albums"). Everything of the editor's is dimmed while "Discard changes?" is up, and with no
// editor in front. Typing keeps them all: no field types with ⌘.
//
// (U5a, notes/ios.md "Columns that drag (U5a)") And View's Columns, after Row Size: the list in front's columns that
// can hide, each ticked while it shows - Core's MacColumns says which, as the header's right-click does - then Reset
// Columns under a divider, which puts the list's widths back and shows every column it hid (App Design's answers 5 and
// 7 of 4 Dec). Dimmed with no such list in front - a list's page that offers hiding (Albums, Artists, Downloaded,
// Playlists, a playlist, an album, an artist's discography) - and Reset Columns with nothing of the list's kept.
//
// (U6a, notes/ios.md "The Mac's keys and selection (U6a)") And View's last two sections anywhere but the album editor:
// one item per key, its words following the page as ⌘S's do (App Design's answers 6-8 of 4 Dec). ⌘1-⌘4 the app's four
// sections in the tabs' order - Library, Search, Requests, Settings - the one showing ticked, each switching to its
// section as it was left and never popping it, dimmed under a sheet; ⌘5 Delete, dimmed, as before. ⌘[ and ⌘] Back and
// Forward within the section showing (`goBack`, `goForward` - the skips own `back` and `forward`): Back dimmed at the
// section's root, under a sheet, and while the page in front holds its way back (a playlist's Edit, Edit album with
// changes, People or Change password writing), and refused as it runs by the same state; Forward dimmed with nothing
// to push again (MacHistory). With the album editor in front the same five keys and two steps are its own, exactly as
// U4b built them: an item's command is what it does now (`doing`), its key the item's.
//
// (V4a, notes/ios.md "Mac visualizers, V4a: the button") And View's Visualizer (⌥⌘V), a tick after the four: the
// visualizer over the window. While it is up the page's own items are dimmed - it takes no key - and the four read off.

public enum MacMenu {
    /// What the menus are drawn from - read by the App each time it draws them.
    public struct State: Sendable, Equatable {
        /// Something is queued (the mini player shows): every Controls item is dimmed without it.
        public var queued: Bool
        /// The player means to play (playing, or loading to play): Play/Pause says Pause.
        public var playing: Bool
        /// Shuffle is on for this queue.
        public var shuffle: Bool
        /// A whole library's shuffle, whose order IS the shuffle: Shuffle stays on and can't be turned off.
        public var paged: PagedScope?
        /// The device's Repeat.
        public var repeatMode: Repeat
        /// The song's length in seconds; 0 while it isn't known - nothing to skip within.
        public var length: Double
        /// The song playing names its album: Go to Current Song can open it.
        public var hasAlbum: Bool
        /// A text field has the cursor: the keys that type or move it there are the field's (Space, ⌘→, ⌘←).
        public var typing: Bool
        /// The app's tabs are drawn - signed in, the sign-in not over them: Settings…, Find and Refresh go there.
        public var tabs: Bool
        /// The page shown can be asked again (a pull to refresh on the phone, or its •••'s Refresh), and whether one is
        /// on its way.
        public var refresh: Refresh
        /// Now Playing is over the pages: what shows is the player, which has nothing to refresh - the page under it isn't
        /// asked again unseen.
        public var nowPlaying: Bool
        /// A sheet is up (Edit album, Up Next, Add to a playlist…, any of them): the page under it is out of reach - it
        /// isn't refreshed unseen, and Settings…, Find and Go to Current Song don't change the tab under the sheet.
        public var sheet: Bool
        /// (Slice 3) The sidebar is shown: the View menu's item says Hide Sidebar.
        public var sidebarShown: Bool
        /// (Slice 3) The side panel showing - (R3) the dock's tab, nil while it's closed.
        public var panel: MacDock.Tab?
        /// (R3) A list on the page in front has a row selected: Info, which is about it then (MacDock.infoSubject), opens
        /// with nothing queued.
        public var selected: Bool
        /// (Slice 3) What is known of the song playing's lyrics: Lyrics is dimmed while it is known there are none to
        /// open, as the bar's button is (Lyrics.dimmed).
        public var lyrics: LyricsHave
        /// (Slice 7) A page of Server settings is the one in front - as deep as the deepest sheet showing: on the pages,
        /// or in the sheet that holds it (Set up Navidrome's, over the Library). Another sheet over it, and it isn't.
        public var serverSettings: Bool
        /// (Slice 7) Its Save changes can be pressed now - the button's own rule (ServerSettingsModel.saveOpen: changes
        /// unsaved, none saving, deadwax in reach, the permission).
        public var saveOpen: Bool
        /// (The Mac's Row Size) How tall the lists' rows are, as this Mac keeps it: its item ticked, the steps from it.
        public var rowSize: MacRowSize
        /// (Last.fm, slice A3) deadwax's Last.fm is on: Autoplay is in Controls.
        public var lastfm: Bool
        /// (A3) Autoplay is on, this Mac's setting.
        public var autoplay: Bool
        /// (A3) The queue has a station whose songs are in its list (a radio's, Autoplay's once it gave some): Shuffle is
        /// dimmed while off.
        public var station: Bool
        /// (U4b) The album editor, while it is the page in front - Edit an album's or Needs a look's, showing an album:
        /// nil with any other page in front, or a sheet over it.
        public var editor: Editor?
        /// (U6a's review, H1) The album editor's page is the one in front - on Settings, the one tab it is drawn on -
        /// whether or not its album has come yet (`editor` is nil until it has, and again at each queue step's new
        /// album): its keys are its own the whole time, so ⌘[ ⌘] and ⌘1-⌘4 never become Back and the sections while it
        /// loads. Defaults to `editor != nil`, which it always is in the App when `editor` is there.
        public var editorShown: Bool
        /// (U5a) The list in front's columns that can hide (MacColumns.menu): nil with no list that offers hiding in
        /// front.
        public var columns: Columns?
        /// (U6a) The section showing - the app's tab, as the sidebar names them: ticked among ⌘1-⌘4. nil: none known.
        public var section: MacSidebar.Tab?
        /// (U6a) The section's stack has a page over its root: Back can pop it.
        public var pushed: Bool
        /// (U6a) The page in front holds its way back (its back hidden while it holds work - a playlist's Edit, Edit album
        /// with changes, People or Change password writing): Back can't leave it, nor Forward cover it.
        public var holdsBack: Bool
        /// (U6a) Forward has a page to push again in the section showing (MacHistory.next).
        public var forward: Bool
        /// (V4a) The visualizer is over the window: ticked, and the page under it out of reach.
        public var visualizer: Bool

        public init(queued: Bool = false, playing: Bool = false, shuffle: Bool = false, paged: PagedScope? = nil,
                    repeatMode: Repeat = .off, length: Double = 0, hasAlbum: Bool = false, typing: Bool = false,
                    tabs: Bool = true, refresh: Refresh = .none, nowPlaying: Bool = false, sheet: Bool = false,
                    sidebarShown: Bool = true, panel: MacDock.Tab? = nil, selected: Bool = false,
                    lyrics: LyricsHave = .unknown, serverSettings: Bool = false, saveOpen: Bool = false,
                    lastfm: Bool = false, autoplay: Bool = false, station: Bool = false,
                    rowSize: MacRowSize = .standard, editor: Editor? = nil, editorShown: Bool? = nil,
                    columns: Columns? = nil,
                    section: MacSidebar.Tab? = nil, pushed: Bool = false, holdsBack: Bool = false,
                    forward: Bool = false, visualizer: Bool = false) {
            self.queued = queued
            self.playing = playing
            self.shuffle = shuffle
            self.paged = paged
            self.repeatMode = repeatMode
            self.length = length
            self.hasAlbum = hasAlbum
            self.typing = typing
            self.tabs = tabs
            self.refresh = refresh
            self.nowPlaying = nowPlaying
            self.sheet = sheet
            self.sidebarShown = sidebarShown
            self.panel = panel
            self.selected = selected
            self.lyrics = lyrics
            self.serverSettings = serverSettings
            self.saveOpen = saveOpen
            self.rowSize = rowSize
            self.lastfm = lastfm
            self.autoplay = autoplay
            self.station = station
            self.editor = editor
            self.editorShown = editorShown ?? (editor != nil)
            self.columns = columns
            self.section = section
            self.pushed = pushed
            self.holdsBack = holdsBack
            self.forward = forward
            self.visualizer = visualizer
        }
    }

    /// (U5a) View > Columns as the list in front has them: its columns that can hide, in its order, each with the words
    /// its header draws and whether it shows - and whether anything of the list's is kept, for Reset Columns.
    public struct Columns: Sendable, Equatable {
        public struct Choice: Sendable, Equatable {
            /// The column's key (MacListColumn's).
            public let key: String
            public let words: String
            public let shown: Bool

            public init(key: String, words: String, shown: Bool) {
                self.key = key
                self.words = words
                self.shown = shown
            }
        }

        public var choices: [Choice]
        /// A width or a hidden column kept: Reset Columns has something to put back.
        public var kept: Bool
        /// (U6c-1, App Design's answer 5 of 5 Dec) Default Order, under Reset Columns: nil on a list whose default order
        /// has a column, or that has no order (no item - every list but Requests); else whether another order is the
        /// order now, so Default Order has something to put back (false: dimmed, the default the order).
        public var defaultOrder: Bool?

        public init(choices: [Choice], kept: Bool, defaultOrder: Bool? = nil) {
            self.choices = choices
            self.kept = kept
            self.defaultOrder = defaultOrder
        }
    }

    /// (U5a) One of View > Columns' ticks: a column of the list in front, ticked while it shows.
    public struct ColumnItem: Sendable, Equatable {
        public let key: String
        public let words: String
        public let enabled: Bool
        public let ticked: Bool
    }

    /// (U4b) The album editor in front, as the menus read it: its tabs, the tab shown, its foot's Apply and queue mode's
    /// steps.
    public struct Editor: Sendable, Equatable {
        /// The tabs the person may use, in order (EditAlbumPage.tabs).
        public var tabs: [AlbumEdit.Part]
        /// The tab shown (EditAlbumPage.shown).
        public var shown: AlbumEdit.Part
        /// The foot's Apply on the tab shown.
        public var apply: Apply
        /// Queue mode's ‹ and Skip ›, as the bar has them - nil outside queue mode (Settings' Edit an album).
        public var steps: Steps?
        /// "Discard changes?" is up - the page's or the Tags tab's: nothing of the editor's is pressed under it.
        public var asking: Bool

        public init(tabs: [AlbumEdit.Part], shown: AlbumEdit.Part, apply: Apply = .none, steps: Steps? = nil,
                    asking: Bool = false) {
            self.tabs = tabs
            self.shown = shown
            self.apply = apply
            self.steps = steps
            self.asking = asking
        }
    }

    /// (U4b) The foot's Apply on the tab shown: Release's, Tags' (its words the ticked tracks') - each with its button's
    /// own rule, open or not - or none (Artwork, Lyrics, Delete, and Release once its purple button is Next album).
    public enum Apply: Sendable, Equatable {
        case none
        case release(open: Bool)
        case tags(ticked: Int, of: Int, open: Bool)

        /// The button can be pressed now.
        public var open: Bool {
            switch self {
            case .none: return false
            case .release(let open): return open
            case .tags(_, _, let open): return open
            }
        }
    }

    /// (U4b) Queue mode's two steps, each as its button is now: ‹ (`back`) and Skip › (`forward`).
    public struct Steps: Sendable, Equatable {
        public var back: Bool
        public var forward: Bool

        public init(back: Bool, forward: Bool) {
            self.back = back
            self.forward = forward
        }
    }

    /// The page shown's Refresh: none on this page, ready, or one on its way (a second waits for it).
    public enum Refresh: Sendable, Equatable {
        case none, ready, running
    }

    /// What each item does - one each, so no two share a key.
    public enum Command: String, Sendable, CaseIterable {
        case settings, find, refresh
        case playPause, next, previous, forward, back
        case shuffle, repeatOff, repeatAll, repeatOne
        // (Last.fm, slice A3) the tick after Repeat's submenu
        case autoplay
        case goToCurrentSong
        case sidebar, upNext, lyrics, info, eq
        case visualizer   // (V4a)
        // (slice 6) File's - and (slice 7) Server settings' Save changes
        case importEQFile
        case saveChanges
        // (the Mac's Row Size) View > Row Size's three, then its two steps
        case smallRows, mediumRows, largeRows
        case biggerRows, smallerRows
        // (U4b) View's album editor: its five tabs by number, then queue mode's two steps
        case releaseTab, tagsTab, artworkTab, lyricsTab, deleteTab
        case previousAlbum, nextAlbum
        // (U5a) View > Columns' last item, under its columns' ticks
        case resetColumns
        // (U6c-1) and under it, on a list whose default order has no column (Requests'), Default Order
        case defaultOrder
        // (U6a) what ⌘1-⌘4 and ⌘[ ⌘] do outside the album editor (`doing`): the app's four sections in the tabs' order,
        // then Back and Forward - none a key of its own: each is drawn as the item whose key it rides
        case librarySection, searchSection, requestsSection, settingsSection
        case goBack, goForward

        /// (Slice 3) The View menu's side panel - (R3) the dock's four tabs, in the dock's order: Queue, Lyrics, Info, EQ.
        /// Sources is the Get page's own, and has no item.
        public static let panels: [Command] = [.upNext, .lyrics, .info, .eq]

        /// The dock's tab this item shows - nil for every other.
        public var panel: MacDock.Tab? {
            switch self {
            case .upNext: return .upNext
            case .lyrics: return .lyrics
            case .info: return .info
            case .eq: return .eq
            default: return nil
            }
        }

        /// Repeat's three, in Up Next's order (off, all, one).
        public static let repeats: [Command] = [.repeatOff, .repeatAll, .repeatOne]

        /// (The Mac's Row Size) Row Size's three, smallest first.
        public static let rowSizes: [Command] = [.smallRows, .mediumRows, .largeRows]

        /// The size this Row Size item chooses - nil for every other (the steps included: theirs depends on the size
        /// now, `MacMenu.rowSize(after:from:)`).
        public var rowSize: MacRowSize? {
            switch self {
            case .smallRows: return .small
            case .mediumRows: return .medium
            case .largeRows: return .large
            default: return nil
            }
        }

        /// The Repeat this item sets - nil for every other.
        public var repeatMode: Repeat? {
            switch self {
            case .repeatOff: return .off
            case .repeatAll: return .all
            case .repeatOne: return .one
            default: return nil
            }
        }

        /// (U4b) The editor's five tabs, by their fixed numbers: ⌘1 Release to ⌘5 Delete.
        public static let tabs: [Command] = [.releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab]

        /// (U4b) The editor's tab this item shows - nil for every other.
        public var tab: AlbumEdit.Part? {
            switch self {
            case .releaseTab: return .release
            case .tagsTab: return .tags
            case .artworkTab: return .artwork
            case .lyricsTab: return .lyrics
            case .deleteTab: return .delete
            default: return nil
            }
        }

        /// (U6a) The app's four sections, in the tabs' order (AppTab's): ⌘1 Library to ⌘4 Settings.
        public static let sections: [Command] = [.librarySection, .searchSection, .requestsSection, .settingsSection]

        /// (U6a) The section this item shows - nil for every other.
        public var section: MacSidebar.Tab? {
            switch self {
            case .librarySection: return .library
            case .searchSection: return .search
            case .requestsSection: return .requests
            case .settingsSection: return .settings
            default: return nil
            }
        }
    }

    /// A key a shortcut presses.
    public enum Key: Sendable, Equatable {
        case character(Character)
        case space
        case rightArrow
        case leftArrow

        /// How the menu writes it.
        public var said: String {
            switch self {
            case .character(let character): return String(character).uppercased()
            case .space: return "Space"
            case .rightArrow: return "\u{2192}"
            case .leftArrow: return "\u{2190}"
            }
        }
    }

    /// The keys held with it.
    public struct Modifiers: OptionSet, Sendable, Hashable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1)
        public static let option = Modifiers(rawValue: 2)
        public static let shift = Modifiers(rawValue: 4)
        public static let command = Modifiers(rawValue: 8)

        /// As the Mac writes them, in its order: ⌃⌥⇧⌘.
        public var said: String {
            var out = ""
            if contains(.control) { out += "\u{2303}" }
            if contains(.option) { out += "\u{2325}" }
            if contains(.shift) { out += "\u{21E7}" }
            if contains(.command) { out += "\u{2318}" }
            return out
        }
    }

    public struct Shortcut: Sendable, Equatable {
        public let key: Key
        public let modifiers: Modifiers

        public init(_ key: Key, _ modifiers: Modifiers = []) {
            self.key = key
            self.modifiers = modifiers
        }

        /// "⌥⌘→", "⌘,", "Space".
        public var said: String { modifiers.said + key.said }
    }

    /// One menu item as it is drawn now.
    public struct Item: Sendable, Equatable {
        public let command: Command
        public let words: String
        /// nil: no key - none of its own, or a field has the cursor and the key is the field's.
        public let shortcut: Shortcut?
        public let enabled: Bool
        /// Shuffle while it's on, the Repeat that's set: ticked.
        public let ticked: Bool
    }

    /// The Mac's own words - the ones the app hadn't got.
    public enum Words {
        /// The menu Play/Pause, Next, Previous, the skips, Shuffle, Repeat and Go to Current Song are in.
        public static let controls = "Controls"
        public static let forward = "Forward \(Int(MacMenu.skipSeconds)) Seconds"
        public static let back = "Back \(Int(MacMenu.skipSeconds)) Seconds"
        public static let goToCurrentSong = "Go to Current Song"
        /// Edit > Find: the cursor in Search's field.
        public static let find = "Find"
        /// The app menu's: the Settings tab - the tab's own name, an ellipsis as the Mac writes an item that opens a place.
        public static let settings = "\(YouWords.title)\u{2026}"
        /// The submenu Repeat's three are in: Repeat's own word when it's off.
        public static let repeatMenu = repeatLabel(.off)
        /// (Slice 3) The View menu's sidebar item, as every Mac app words it.
        public static let showSidebar = "Show Sidebar"
        public static let hideSidebar = "Hide Sidebar"
        /// (Slice 6) File's: the Open panel, for an EQ file - an ellipsis, as the Mac writes an item that opens a panel.
        public static let importEQFile = "Import EQ File\u{2026}"
        /// (The Mac's Row Size) View's submenu, its three sizes and its two steps.
        public static let rowSize = "Row Size"
        public static let smallRows = "Small"
        public static let mediumRows = "Medium"
        public static let largeRows = "Large"
        public static let biggerRows = "Make Bigger"
        public static let smallerRows = "Make Smaller"
        /// (U5a) View's submenu of the list in front's columns, and its last item - the header's right-click's too.
        public static let columns = "Columns"
        public static let resetColumns = "Reset Columns"
        /// (U6c-1) Under it on a list whose default order has no column: the default put back - the header's right-click's
        /// too.
        public static let defaultOrder = "Default Order"
        /// (U6a) View's ⌘[ and ⌘] outside the album editor, as Finder and Safari word them: within the section showing.
        public static let goBack = "Back"
        public static let goForward = "Forward"
        /// (V4a) View's item, the player bar's button and the title strip's while it is up.
        public static let visualizer = "Visualizer"
    }

    /// How far Forward and Back move, in seconds.
    public static let skipSeconds = 10.0

    /// Each command's key - before a field takes it.
    public static func key(_ command: Command) -> Shortcut? {
        switch command {
        case .settings: return Shortcut(.character(","), .command)
        case .find: return Shortcut(.character("f"), .command)
        case .refresh: return Shortcut(.character("r"), .command)
        case .playPause: return Shortcut(.space)
        case .next: return Shortcut(.rightArrow, .command)
        case .previous: return Shortcut(.leftArrow, .command)
        case .forward: return Shortcut(.rightArrow, [.option, .command])
        case .back: return Shortcut(.leftArrow, [.option, .command])
        case .goToCurrentSong: return Shortcut(.character("l"), .command)
        case .sidebar: return Shortcut(.character("s"), [.control, .command])
        case .upNext: return Shortcut(.character("u"), [.option, .command])
        case .lyrics: return Shortcut(.character("l"), [.option, .command])
        case .info: return Shortcut(.character("i"), .command)
        case .eq: return Shortcut(.character("e"), [.option, .command])
        case .visualizer: return Shortcut(.character("v"), [.option, .command])
        case .importEQFile: return Shortcut(.character("o"), .command)
        case .saveChanges: return Shortcut(.character("s"), .command)
        //? (the Mac's Row Size) drawn ⌘+ and ⌘−, as Finder's Make Bigger and Make Smaller are
        case .biggerRows: return Shortcut(.character("+"), .command)
        case .smallerRows: return Shortcut(.character("-"), .command)
        //? (U4b) the editor's: its tabs by number, and queue mode's steps on the brackets - plain ⌘, never the system's
        //? ⇧⌘[ and ⇧⌘] (the Window menu's tabs, drawn ⌘{ and ⌘})
        case .releaseTab: return Shortcut(.character("1"), .command)
        case .tagsTab: return Shortcut(.character("2"), .command)
        case .artworkTab: return Shortcut(.character("3"), .command)
        case .lyricsTab: return Shortcut(.character("4"), .command)
        case .deleteTab: return Shortcut(.character("5"), .command)
        case .previousAlbum: return Shortcut(.character("["), .command)
        case .nextAlbum: return Shortcut(.character("]"), .command)
        case .shuffle, .repeatOff, .repeatAll, .repeatOne, .autoplay: return nil
        case .smallRows, .mediumRows, .largeRows: return nil
        case .resetColumns, .defaultOrder: return nil
        //? (U6a) none of their own: each is drawn as the item it rides (`doing`), with that item's key - ⌘1-⌘4 the
        //? editor's tabs' and ⌘[ ⌘] its steps', so no key is ever two items'
        case .librarySection, .searchSection, .requestsSection, .settingsSection, .goBack, .goForward: return nil
        }
    }

    /// (The Mac's Row Size) An item's second key, drawn nowhere: ⌘= for Make Bigger - the key a US keyboard's ⌘+ is
    /// typed on without ⇧, which Finder takes too. nil for every other item.
    public static func alternateKey(_ command: Command) -> Shortcut? {
        command == .biggerRows ? Shortcut(.character("="), .command) : nil
    }

    /// (Slice 7) Tab in a page's text fields: the field after `from` in `order` (the order the page draws them) - the one
    /// before it with Shift. nil at either end, and from no field of the page's: the key is left to the system then, so
    /// Tab moves on out of the fields as it would anyway, and a page never keeps the cursor from leaving.
    public static func tab<Field: Equatable>(_ order: [Field], from: Field?, back: Bool) -> Field? {
        guard let from, let at = order.firstIndex(of: from) else { return nil }
        let to = back ? at - 1 : at + 1
        return order.indices.contains(to) ? order[to] : nil
    }

    /// The keys a text field has its own use for while it has the cursor: Space types a space, ⌘→ and ⌘← go to the
    /// line's end and start. Taken off their items meanwhile, so a field never plays, pauses or skips.
    public static func yieldsToTyping(_ command: Command) -> Bool {
        command == .playPause || command == .next || command == .previous
    }

    /// One item, as it is now: (U6a) what it does now (`doing`) - its words, dimming and tick that command's - on its own
    /// key.
    public static func item(_ command: Command, _ state: State) -> Item {
        let does = doing(command, state)
        let shortcut = state.typing && yieldsToTyping(command) ? nil : key(command)
        return Item(command: does, words: words(does, state), shortcut: shortcut,
                    enabled: enabled(does, state), ticked: ticked(does, state))
    }

    /// (U6a) What an item does now - its words following the page, as ⌘S's do: with the album editor's page in front
    /// (`editorShown` - its album come or not yet, "Discard changes?" up or not) ⌘1-⌘5 are its tabs and ⌘[ ⌘] queue mode's
    /// steps, exactly as U4b built them (dimmed while it has no album); anywhere else ⌘1-⌘4 are the app's four sections,
    /// ⌘5 Delete still (dimmed), and ⌘[ ⌘] Back and Forward. Every other item does itself.
    public static func doing(_ command: Command, _ state: State) -> Command {
        guard !state.editorShown else { return command }
        switch command {
        case .releaseTab: return .librarySection
        case .tagsTab: return .searchSection
        case .artworkTab: return .requestsSection
        case .lyricsTab: return .settingsSection
        case .previousAlbum: return .goBack
        case .nextAlbum: return .goForward
        default: return command
        }
    }

    /// The Controls menu, its sections in order: Play/Pause, Next, Previous; the skips; Shuffle and Repeat's three
    /// (drawn in Repeat's submenu) - and (A3) Autoplay after them, while Last.fm is on; Go to Current Song.
    public static func controls(_ state: State) -> [[Item]] {
        [[.playPause, .next, .previous], [.forward, .back], [.shuffle] + Command.repeats + (state.lastfm ? [.autoplay] : []),
         [.goToCurrentSong]]
            .map { $0.map { item($0, state) } }
    }

    /// (Slice 3) The View menu's frame, its sections in order: the sidebar; the side panel's four tabs - (V4a) then the
    /// Visualizer.
    public static func view(_ state: State) -> [[Item]] {
        [[.sidebar], Command.panels + [.visualizer]].map { $0.map { item($0, state) } }
    }

    /// (U4b) View's album editor, its sections in order: its five tabs by number (the one shown ticked); Previous Album
    /// and Next Album. Drawn always - (U6a) and with no editor in front the same five keys and two steps the sections
    /// (the one showing ticked) and Back and Forward (`doing`), so the menu keeps its shape and every key one item.
    public static func editor(_ state: State) -> [[Item]] {
        [Command.tabs, [.previousAlbum, .nextAlbum]].map { $0.map { item($0, state) } }
    }

    /// (The Mac's Row Size) View > Row Size, its sections in order: Small, Medium and Large (the one chosen ticked); Make
    /// Bigger and Make Smaller.
    public static func rowSize(_ state: State) -> [[Item]] {
        [Command.rowSizes, [.biggerRows, .smallerRows]].map { $0.map { item($0, state) } }
    }

    /// (U5a) View > Columns, its sections in order: the list in front's columns that can hide, each ticked while it
    /// shows; Reset Columns, under a divider. With no such list in front, no columns and Reset Columns dimmed - the
    /// submenu dimmed with it (`columnsOpen`).
    public static func columns(_ state: State) -> (columns: [ColumnItem], reset: Item) {
        let open = columnsOpen(state)
        let items = (state.columns?.choices ?? []).map { (choice: Columns.Choice) -> ColumnItem in
            ColumnItem(key: choice.key, words: choice.words, enabled: open, ticked: choice.shown)
        }
        return (items, item(.resetColumns, state))
    }

    /// (U6c-1, App Design's answer 5 of 5 Dec) View > Columns' Default Order, under Reset Columns: only while the list in
    /// front's default order has no column (Requests') - dimmed while that default is its order - else none.
    public static func defaultOrder(_ state: State) -> Item? {
        guard state.columns?.defaultOrder != nil else { return nil }
        return item(.defaultOrder, state)
    }

    /// (U5a) View > Columns can be used: a list that offers hiding in front, the tabs drawn and Now Playing not over
    /// them.
    public static func columnsOpen(_ state: State) -> Bool {
        state.tabs && !state.nowPlaying && !state.visualizer && state.columns != nil
    }

    /// (The Mac's Row Size) The size a Row Size item leaves the rows at, from `size`: the one it names, or a step up
    /// or down - nil where a step has no further to go (Large's Make Bigger, Small's Make Smaller), and for every
    /// other item.
    public static func rowSize(after command: Command, from size: MacRowSize) -> MacRowSize? {
        switch command {
        case .biggerRows: return size.bigger
        case .smallerRows: return size.smaller
        default: return command.rowSize
        }
    }

    /// (The Mac's Row Size, after review) A Row Size item chosen, from the value this Mac keeps now (`saved`, as
    /// UserDefaults holds it under MacRowSize.storageKey - nothing, or one this build doesn't know, read as Small): the
    /// size it leaves the rows at and the value to keep for it. nil - and nothing to keep - for a step with no further
    /// to go, and for every other item. The App's MacRowSizeStore keeps what this answers.
    public static func choose(_ command: Command, saved: String?) -> (size: MacRowSize, keep: String)? {
        guard let to = rowSize(after: command, from: MacRowSize(saved: saved)) else { return nil }
        return (to, to.rawValue)
    }

    /// Where Forward or Back goes from `from` in a song `length` long: kept within the song - nil for any other
    /// command, and with no length known.
    public static func skip(_ command: Command, from: Double, length: Double) -> Double? {
        guard length > 0 else { return nil }
        switch command {
        case .forward: return Scrub.clamp(Scrub.clamp(from, length) + skipSeconds, length)
        case .back: return Scrub.clamp(Scrub.clamp(from, length) - skipSeconds, length)
        default: return nil
        }
    }

    static func words(_ command: Command, _ state: State) -> String {
        switch command {
        case .settings: return Words.settings
        case .find: return Words.find
        case .refresh: return LibrarySwitchWords.refresh
        case .playPause: return PlayerWords.playPause(playing: state.queued && state.playing)
        case .next: return PlayerWords.next
        case .previous: return NowPlayingWords.previous
        case .forward: return Words.forward
        case .back: return Words.back
        case .shuffle: return shuffleLabel(state.paged)
        case .repeatOff, .repeatAll, .repeatOne: return UpNextWords.repeatSaid(command.repeatMode ?? .off)
        case .autoplay: return LastfmWords.autoplay
        case .goToCurrentSong: return Words.goToCurrentSong
        case .sidebar: return state.sidebarShown ? Words.hideSidebar : Words.showSidebar
        case .upNext: return UpNextWords.title
        case .lyrics: return LyricsWords.lyrics
        case .info: return InfoWords.title
        case .eq: return EQWords.nowPlaying
        case .visualizer: return Words.visualizer
        case .importEQFile: return Words.importEQFile
        case .saveChanges: return saveWords(state)
        case .releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab: return command.tab?.label ?? ""
        case .previousAlbum: return NeedsLookWords.previous
        case .nextAlbum: return NeedsLookWords.nextAlbumSpoken
        case .smallRows: return Words.smallRows
        case .mediumRows: return Words.mediumRows
        case .largeRows: return Words.largeRows
        case .biggerRows: return Words.biggerRows
        case .smallerRows: return Words.smallerRows
        case .resetColumns: return Words.resetColumns
        case .defaultOrder: return Words.defaultOrder
        //? (U6a) the tabs' own words, as the tab bar and the sidebar name them
        case .librarySection: return MacSidebar.Words.library
        case .searchSection: return SearchWords.title
        case .requestsSection: return RequestWords.tab
        case .settingsSection: return YouWords.title
        case .goBack: return Words.goBack
        case .goForward: return Words.goForward
        }
    }

    /// (U4b) ⌘S's words, the page's: Server settings' Save changes; with the editor in front its foot's Apply - Tags'
    /// in its button's own words, the ticked tracks' ("Apply to 3 tracks"), and Release's Apply on every other tab,
    /// dimmed there. Never "Saving…": dimmed while one is out.
    static func saveWords(_ state: State) -> String {
        guard !state.serverSettings, let editor = state.editor else { return ServerSettings.save }
        switch editor.apply {
        case .tags(let ticked, let total, _): return EditAlbumPage.Words.applyTo(ticked: ticked, of: total)
        case .release, .none: return RetagWords.apply
        }
    }

    /// (U4b) The editor, while its items can be pressed: the tabs drawn, Now Playing not over them, and the editor in
    /// front with no "Discard changes?" up.
    static func editorOpen(_ state: State) -> Editor? {
        guard state.tabs, !state.nowPlaying, let editor = state.editor, !editor.asking else { return nil }
        return editor
    }

    static func enabled(_ command: Command, _ state: State) -> Bool {
        switch command {
        case .settings, .find: return state.tabs && !state.sheet
        case .refresh: return state.tabs && !state.nowPlaying && !state.visualizer && !state.sheet && state.refresh == .ready
        case .playPause, .next, .previous: return state.queued
        case .forward, .back: return state.queued && state.length > 0
        //? as Now Playing's Shuffle: a library's shuffle can't be turned off - (A3) nor a station's queue shuffled, though
        //? Shuffle already on can be turned off
        case .shuffle: return state.queued && state.paged == nil && (!state.station || state.shuffle)
        case .repeatOff, .repeatAll, .repeatOne: return state.queued
        //? (A3) as Repeat's - and never drawn while Last.fm isn't on (`controls`)
        case .autoplay: return state.queued && state.lastfm
        case .goToCurrentSong: return state.tabs && !state.sheet && state.queued && state.hasAlbum
        //? (slice 3) the frame's: with the tabs drawn and no sheet over them - a panel open can always be put away, and
        //? one closed opens with something queued (Lyrics not while it is known the song has none) - (R3) Info with a
        //? row selected too, which it is about then; the EQ whatever is queued, as it is the output's
        case .sidebar: return state.tabs && !state.sheet && !state.visualizer
        case .upNext: return state.tabs && !state.sheet && (state.queued || state.panel == command.panel)
        case .info: return state.tabs && !state.sheet && (state.queued || state.selected || state.panel == command.panel)
        case .eq: return state.tabs && !state.sheet
        //? (V4a) as the panels', and with nothing queued only to put it away
        case .visualizer: return state.tabs && !state.sheet && (state.queued || state.visualizer)
        case .lyrics:
            return state.tabs && !state.sheet
                && (state.panel == .lyrics || (state.queued && !Lyrics.dimmed(state.lyrics, on: false)))
        //? (slice 6) as Settings… and Find: the pages in front - never over the sign-in, and never over a sheet, which is
        //? already presented in front of the window the Open panel is shown from
        case .importEQFile: return state.tabs && !state.sheet
        //? (slice 7) Server settings' Save changes, pressed: its page in front - not under Now Playing or another sheet
        //? (`serverSettings` says the page is the one in front, sheet or none) - and the button's own rule. (U4b) Or the
        //? album editor in front: its foot's Apply under that button's own rule, never under "Discard changes?"
        case .saveChanges:
            if state.visualizer { return false }   // (V4a) never unseen: the editor's Apply writes to the library
            if state.serverSettings { return state.tabs && !state.nowPlaying && state.saveOpen }
            return editorOpen(state)?.apply.open == true
        //? (U4b) a tab the person may use; a step queue mode's bar would take now
        case .releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab:
            guard let editor = editorOpen(state), let tab = command.tab else { return false }
            return editor.tabs.contains(tab)
        case .previousAlbum: return editorOpen(state)?.steps?.back == true
        case .nextAlbum: return editorOpen(state)?.steps?.forward == true
        //? (the Mac's Row Size) a size can always be chosen but under the visualizer (V4a) - it only changes how tall the
        //? rows are - and a step only while there is a size to step to: Make Bigger dimmed at Large, Make Smaller at Small
        case .smallRows, .mediumRows, .largeRows: return !state.visualizer
        case .biggerRows, .smallerRows: return !state.visualizer && rowSize(after: command, from: state.rowSize) != nil
        //? (U5a) the list in front's, while it has anything kept to put back
        case .resetColumns: return columnsOpen(state) && state.columns?.kept == true
        //? (U6c-1) the list in front's, while another order is its order
        case .defaultOrder: return columnsOpen(state) && state.columns?.defaultOrder == true
        //? (U6a) never while the editor's page holds their keys, its album come or not (H1) - a menu drawn a moment before
        //? it came does nothing - and, as
        //? Settings… and Find, with the tabs drawn and no sheet over them; the section showing too (it switches to
        //? nothing, and never pops)
        case .librarySection, .searchSection, .requestsSection, .settingsSection:
            return !state.editorShown && state.tabs && !state.sheet
        //? (U6a) within the section showing: Back with a page over its root, Forward with a page to push again - neither
        //? while the page in front holds its way back (its work would be left, or covered), nor under a sheet
        case .goBack, .goForward:
            guard !state.editorShown, state.tabs, !state.sheet, !state.nowPlaying, !state.visualizer, !state.holdsBack else {
                return false
            }
            return command == .goBack ? state.pushed : state.forward
        }
    }

    static func ticked(_ command: Command, _ state: State) -> Bool {
        switch command {
        case .shuffle: return state.queued && state.shuffle
        case .repeatOff, .repeatAll, .repeatOne: return state.queued && command.repeatMode == state.repeatMode
        case .autoplay: return state.queued && state.lastfm && state.autoplay
        case .upNext, .lyrics, .info, .eq: return state.panel == command.panel && !state.visualizer
        case .visualizer: return state.visualizer
        case .smallRows, .mediumRows, .largeRows: return state.rowSize == command.rowSize
        //? (U4b) the tab shown, among those offered
        case .releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab:
            guard let editor = state.editor, let tab = command.tab else { return false }
            return editor.tabs.contains(tab) && editor.shown == tab
        //? (U6a) the section showing - never while the editor's page holds their keys
        case .librarySection, .searchSection, .requestsSection, .settingsSection:
            return !state.editorShown && state.section != nil && state.section == command.section
        default: return false
        }
    }
}
