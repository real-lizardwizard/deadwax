import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac's menus and keys (the Mac app's plan 1.3; notes/ios.md "The Mac app, slice 2"): each item's words, its
/// shortcut and whether it can be used, from the player's state and the window's - nothing queued, playing and paused,
/// Repeat's three, a library's shuffle, a text field with the cursor, Now Playing open, a sheet up. The App draws
/// MacMenu's items and nothing else (tests/test_ios_mac.py holds MacCommands.swift to them).
@Suite struct MacMenuTests {
    private static let playing = MacMenu.State(queued: true, playing: true, length: 240, hasAlbum: true)

    private static func items(_ state: MacMenu.State) -> [MacMenu.Item] { MacMenu.controls(state).flatMap { $0 } }

    @Test func nothingQueuedDimsEveryControl() {
        let state = MacMenu.State()
        for item in Self.items(state) {
            #expect(!item.enabled, "\(item.command) with nothing queued")
            #expect(!item.ticked, "\(item.command): nothing to tick")
        }
        // the words still say what each would do
        #expect(MacMenu.item(.playPause, state).words == "Play")
        #expect(MacMenu.item(.shuffle, state).words == "Shuffle")
        // Settings… and Find go to the tabs, queued or not; Refresh only where a page has one
        #expect(MacMenu.item(.settings, state).enabled && MacMenu.item(.find, state).enabled)
        #expect(!MacMenu.item(.refresh, state).enabled)
        // even with Repeat or Shuffle left on from before, nothing is ticked with nothing queued
        let kept = MacMenu.State(shuffle: true, repeatMode: .all)
        #expect(Self.items(kept).allSatisfy { !$0.ticked && !$0.enabled })
    }

    @Test func playingAndPaused() {
        let playing = MacMenu.item(.playPause, Self.playing)
        #expect(playing.words == "Pause" && playing.words == PlayerWords.playPause(playing: true))
        #expect(playing.enabled && playing.shortcut == MacMenu.Shortcut(.space) && playing.shortcut?.said == "Space")
        var paused = Self.playing
        paused.playing = false
        let item = MacMenu.item(.playPause, paused)
        #expect(item.words == "Play" && item.words == PlayerWords.playPause(playing: false) && item.enabled)
        // the rest are as they were, playing or paused
        for command in [MacMenu.Command.next, .previous, .forward, .back, .shuffle, .goToCurrentSong] {
            #expect(MacMenu.item(command, paused) == MacMenu.item(command, Self.playing), "\(command)")
            #expect(MacMenu.item(command, paused).enabled, "\(command)")
        }
        #expect(MacMenu.item(.next, paused).words == PlayerWords.next)
        #expect(MacMenu.item(.previous, paused).words == NowPlayingWords.previous)
    }

    @Test func repeatsThreeStatesEachTickedAlone() {
        #expect(MacMenu.Words.repeatMenu == repeatLabel(.off) && MacMenu.Words.repeatMenu == "Repeat")
        let words = MacMenu.Command.repeats.map { MacMenu.item($0, Self.playing).words }
        #expect(words == ["Repeat off", "Repeat all", "Repeat one"])
        #expect(words == Repeat.allCases.map(UpNextWords.repeatSaid), "Up Next's own, in Up Next's order")
        for mode in Repeat.allCases {
            var state = Self.playing
            state.repeatMode = mode
            let ticked = MacMenu.Command.repeats.filter { MacMenu.item($0, state).ticked }
            #expect(ticked.map(\.repeatMode) == [mode], "\(mode): its own item ticked, and only it")
            #expect(MacMenu.Command.repeats.allSatisfy { MacMenu.item($0, state).enabled })
            #expect(MacMenu.Command.repeats.allSatisfy { MacMenu.item($0, state).shortcut == nil })
        }
        #expect(MacMenu.Command.repeats.compactMap(\.repeatMode) == Repeat.allCases)
        #expect(MacMenu.Command.allCases.filter { $0.repeatMode != nil } == MacMenu.Command.repeats)
    }

    @Test func shuffleIsUpNextsAndALibrarysCantBeTurnedOff() {
        var state = Self.playing
        #expect(MacMenu.item(.shuffle, state) == MacMenu.Item(command: .shuffle, words: shuffleLabel(nil), shortcut: nil,
                                                              enabled: true, ticked: false))
        state.shuffle = true
        #expect(MacMenu.item(.shuffle, state).ticked && MacMenu.item(.shuffle, state).enabled)
        for scope in [PagedScope.yours, .store] {
            state.paged = scope
            let item = MacMenu.item(.shuffle, state)
            #expect(item.words == shuffleLabel(scope), "named for why, as Now Playing's")
            #expect(item.ticked && !item.enabled, "on, and can't be turned off")
        }
        // the words check 416 names
        #expect(shuffleLabel(.yours) == "Shuffle - shuffling your whole library")
        #expect(shuffleLabel(.store) == "Shuffle - shuffling all music")
        // (Last.fm, A3) a station's queue isn't shuffled: its songs come in the order Last.fm gave them - (A3's review)
        // but Shuffle already on can still be turned off
        state.paged = nil
        state.station = true
        #expect(MacMenu.item(.shuffle, state).ticked && MacMenu.item(.shuffle, state).enabled)
        state.shuffle = false
        #expect(!MacMenu.item(.shuffle, state).ticked && !MacMenu.item(.shuffle, state).enabled)
        state.station = false
        #expect(MacMenu.item(.shuffle, state).enabled)
    }

    /// (Last.fm, slice A3) Autoplay: a tick after Repeat's submenu, the Queue chip's word, ticked while it is on - and
    /// only while Last.fm is on; with nothing queued, dimmed and unticked as the rest.
    @Test func autoplayIsATickAfterRepeatWhileLastfmIsOn() {
        var state = Self.playing
        #expect(!Self.items(state).contains { $0.command == .autoplay })
        state.lastfm = true
        let sections = MacMenu.controls(state).map { $0.map(\.command) }
        #expect(sections[2] == [.shuffle, .repeatOff, .repeatAll, .repeatOne, .autoplay])
        #expect(MacMenu.item(.autoplay, state) == MacMenu.Item(command: .autoplay, words: LastfmWords.autoplay,
                                                               shortcut: nil, enabled: true, ticked: false))
        #expect(MacMenu.item(.autoplay, state).words == "Autoplay")
        state.autoplay = true
        #expect(MacMenu.item(.autoplay, state).ticked && MacMenu.item(.autoplay, state).enabled)
        // a library's shuffle doesn't dim it: it is the device's setting, used once the shuffle is over
        state.paged = .yours
        #expect(MacMenu.item(.autoplay, state).enabled)
        // nothing queued: dimmed, unticked, though it is on
        let idle = MacMenu.State(lastfm: true, autoplay: true)
        #expect(!MacMenu.item(.autoplay, idle).enabled && !MacMenu.item(.autoplay, idle).ticked)
        // Last.fm off: never ticked, even kept on
        var off = Self.playing
        off.autoplay = true
        #expect(!MacMenu.item(.autoplay, off).ticked && !MacMenu.item(.autoplay, off).enabled)
        #expect(MacMenu.key(.autoplay) == nil)
    }

    @Test func aTextFieldKeepsItsOwnKeys() {
        var state = Self.playing
        state.typing = true
        // Space types a space, ⌘→ and ⌘← move in the field: off their items while it has the cursor
        for command in [MacMenu.Command.playPause, .next, .previous] {
            let item = MacMenu.item(command, state)
            #expect(item.shortcut == nil, "\(command)'s key is the field's")
            #expect(item.enabled && item.words == MacMenu.item(command, Self.playing).words, "still a click away")
            #expect(MacMenu.yieldsToTyping(command))
        }
        // the rest keep theirs - no field moves on ⌥⌘ or types with ⌘
        for command in MacMenu.Command.allCases where !MacMenu.yieldsToTyping(command) {
            #expect(MacMenu.item(command, state).shortcut == MacMenu.key(command), "\(command)")
        }
        #expect(MacMenu.item(.playPause, Self.playing).shortcut == MacMenu.Shortcut(.space))
        #expect(MacMenu.item(.next, Self.playing).shortcut?.said == "\u{2318}\u{2192}")
        #expect(MacMenu.item(.previous, Self.playing).shortcut?.said == "\u{2318}\u{2190}")
    }

    @Test func theKeysAsThePlanHasThem() {
        let said = Dictionary(uniqueKeysWithValues: MacMenu.Command.allCases.compactMap { command in
            MacMenu.key(command).map { (command, $0.said) }
        })
        #expect(said == [.settings: "\u{2318},", .find: "\u{2318}F", .refresh: "\u{2318}R", .playPause: "Space",
                         .next: "\u{2318}\u{2192}", .previous: "\u{2318}\u{2190}",
                         .forward: "\u{2325}\u{2318}\u{2192}", .back: "\u{2325}\u{2318}\u{2190}",
                         .goToCurrentSong: "\u{2318}L",
                         // (slice 3) the View menu's frame
                         .sidebar: "\u{2303}\u{2318}S", .upNext: "\u{2325}\u{2318}U", .lyrics: "\u{2325}\u{2318}L",
                         .info: "\u{2318}I",
                         // (R3) the dock's EQ tab
                         .eq: "\u{2325}\u{2318}E",
                         // (V4a) View's Visualizer
                         .visualizer: "\u{2325}\u{2318}V",
                         // (slice 6) File's - and (slice 7) Server settings' Save changes
                         .importEQFile: "\u{2318}O", .saveChanges: "\u{2318}S",
                         // (the Mac's Row Size) View > Row Size's two steps
                         .biggerRows: "\u{2318}+", .smallerRows: "\u{2318}-",
                         // (U4b) View's album editor: its tabs by number, queue mode's steps on the brackets
                         .releaseTab: "\u{2318}1", .tagsTab: "\u{2318}2", .artworkTab: "\u{2318}3",
                         .lyricsTab: "\u{2318}4", .deleteTab: "\u{2318}5",
                         .previousAlbum: "\u{2318}[", .nextAlbum: "\u{2318}]"])
        // no two items share a key
        let keys = MacMenu.Command.allCases.compactMap(MacMenu.key)
        for (i, key) in keys.enumerated() {
            #expect(!keys[(i + 1)...].contains(key), "\(key.said) twice")
        }
        // the Mac's order for the modifiers
        #expect(MacMenu.Modifiers([.command, .shift, .option, .control]).said == "\u{2303}\u{2325}\u{21E7}\u{2318}")
        // none of ⌘Q, ⌘W, ⌘H, ⌘M, ⌃⌘F - the system's own - nor (slice 7) Edit's ⌘Z, ⌘X, ⌘C, ⌘V and ⌘A, which the event
        // log's Copy and Select All ride rather than drawing a second of
        for taken in ["q", "w", "h", "m", "z", "x", "c", "v", "a"] {
            #expect(!keys.contains(MacMenu.Shortcut(.character(Character(taken)), .command)), "\(taken)")
        }
        #expect(!keys.contains(MacMenu.Shortcut(.character("f"), [.control, .command])))
        // (U4b) nor the Window menu's ⇧⌘[ and ⇧⌘] (drawn ⌘{ and ⌘}): the editor's brackets are plain ⌘
        for bracket in ["[", "]", "{", "}"] {
            #expect(!keys.contains(MacMenu.Shortcut(.character(Character(bracket)), [.shift, .command])), "\(bracket)")
        }
    }

    // MARK: (R3) the dock's EQ tab: its key, free of the system's

    @Test func theEQsKeyIsFreeOfTheSystems() {
        #expect(MacMenu.key(.eq) == MacMenu.Shortcut(.character("e"), [.option, .command]))
        #expect(MacMenu.key(.eq)?.said == "\u{2325}\u{2318}E")
        // the keys a Catalyst window or macOS keeps whatever the app asks: Command-E (Use Selection for Find), and with
        // Option-Command, H (Hide Others), M (Minimize All), W (Close All), D (the Dock), T (View > Show Toolbar), Space
        // (Finder's search) and Escape (Force Quit) - none of them any item's
        let keys = MacMenu.Command.allCases.compactMap(MacMenu.key)
        let taken: [MacMenu.Shortcut] = [MacMenu.Shortcut(.character("e"), .command)]
            + ["h", "m", "w", "d", "t"].map { MacMenu.Shortcut(.character(Character($0)), [.option, .command]) }
            + [MacMenu.Shortcut(.space, [.option, .command]), MacMenu.Shortcut(.character("\u{1B}"), [.option, .command])]
        for key in taken {
            #expect(!keys.contains(key), "\(key.said) is the system's")
        }
        // and a field with the cursor keeps it from nothing: it types nothing
        #expect(!MacMenu.yieldsToTyping(.eq))
    }

    @Test func theWordsAreTheAppsOwn() {
        let state = Self.playing
        #expect(MacMenu.item(.settings, state).words == "Settings\u{2026}" && YouWords.title == "Settings")
        #expect(MacMenu.item(.find, state).words == "Find")
        #expect(MacMenu.item(.refresh, state).words == LibrarySwitchWords.refresh)
        #expect(MacMenu.item(.forward, state).words == "Forward 10 Seconds")
        #expect(MacMenu.item(.back, state).words == "Back 10 Seconds")
        #expect(MacMenu.item(.goToCurrentSong, state).words == "Go to Current Song")
        #expect(MacMenu.Words.controls == "Controls")
        // the menu's sections, in order
        let sections = MacMenu.controls(state).map { $0.map(\.command) }
        #expect(sections == [[.playPause, .next, .previous], [.forward, .back],
                             [.shuffle, .repeatOff, .repeatAll, .repeatOne], [.goToCurrentSong]])
    }

    @Test func forwardAndBackStayInTheSong() {
        #expect(MacMenu.skip(.forward, from: 30, length: 240) == 40)
        #expect(MacMenu.skip(.back, from: 30, length: 240) == 20)
        #expect(MacMenu.skip(.back, from: 4, length: 240) == 0, "never before the start")
        #expect(MacMenu.skip(.forward, from: 235, length: 240) == 240, "never past the end")
        #expect(MacMenu.skip(.forward, from: 300, length: 240) == 240, "a position past the end is the end")
        #expect(MacMenu.skip(.back, from: -3, length: 240) == 0)
        #expect(MacMenu.skip(.forward, from: 30, length: 0) == nil, "no length known: nowhere to go")
        #expect(MacMenu.skip(.next, from: 30, length: 240) == nil)
        // dimmed while the length isn't known
        var state = Self.playing
        state.length = 0
        #expect(!MacMenu.item(.forward, state).enabled && !MacMenu.item(.back, state).enabled)
        #expect(MacMenu.item(.next, state).enabled)
    }

    @Test func goToCurrentSongNeedsItsAlbumAndTheTabs() {
        var state = Self.playing
        #expect(MacMenu.item(.goToCurrentSong, state).enabled)
        state.hasAlbum = false
        #expect(!MacMenu.item(.goToCurrentSong, state).enabled, "a song that names no album")
        state = Self.playing
        state.tabs = false
        // the sign-in over the app: the music plays on and its controls work, but nothing opens a page
        #expect(!MacMenu.item(.goToCurrentSong, state).enabled)
        #expect(!MacMenu.item(.settings, state).enabled && !MacMenu.item(.find, state).enabled)
        #expect(MacMenu.item(.playPause, state).enabled && MacMenu.item(.next, state).enabled)
    }

    @Test func refreshWhereThePageHasOneAndOneAtATime() {
        var state = Self.playing
        state.refresh = .ready
        #expect(MacMenu.item(.refresh, state).enabled)
        state.refresh = .running
        #expect(!MacMenu.item(.refresh, state).enabled, "one on its way: a second waits for it")
        state.refresh = .none
        #expect(!MacMenu.item(.refresh, state).enabled)
        state.refresh = .ready
        state.tabs = false
        #expect(!MacMenu.item(.refresh, state).enabled)
        state = MacMenu.State(refresh: .ready)
        #expect(MacMenu.item(.refresh, state).enabled, "nothing queued doesn't matter to it")
        // Now Playing over the pages: the page under it isn't refreshed unseen - Find and Settings… still go (closing it)
        state = MacMenu.State(queued: true, playing: true, length: 240, hasAlbum: true, refresh: .ready, nowPlaying: true)
        #expect(!MacMenu.item(.refresh, state).enabled)
        #expect(MacMenu.item(.find, state).enabled && MacMenu.item(.settings, state).enabled)
        #expect(MacMenu.item(.goToCurrentSong, state).enabled && MacMenu.item(.playPause, state).enabled)
    }

    @Test func aSheetUpKeepsThePageUnderItAsItIs() {
        // a sheet over the page (Edit album, Up Next, Add to a playlist…): the page under it isn't refreshed unseen, and
        // nothing changes the tab under the sheet - Settings…, Find and Go to Current Song wait for it to close
        var state = Self.playing
        state.refresh = .ready
        state.sheet = true
        for command in [MacMenu.Command.refresh, .settings, .find, .goToCurrentSong] {
            #expect(!MacMenu.item(command, state).enabled, "\(command) with a sheet up")
            #expect(MacMenu.item(command, state).shortcut == MacMenu.key(command), "\(command): its key stays drawn")
        }
        // the music's own controls carry on
        for command in [MacMenu.Command.playPause, .next, .previous, .forward, .back, .shuffle] + MacMenu.Command.repeats {
            #expect(MacMenu.item(command, state) == MacMenu.item(command, Self.playing), "\(command)")
        }
        #expect(MacMenu.item(.playPause, state).enabled && MacMenu.item(.playPause, state).words == "Pause")
        // the sheet gone: each as it was
        state.sheet = false
        for command in [MacMenu.Command.refresh, .settings, .find, .goToCurrentSong] {
            #expect(MacMenu.item(command, state).enabled, "\(command) with the sheet gone")
        }
        // a sheet over Now Playing (Up Next, Info): the same
        state = MacMenu.State(queued: true, playing: true, length: 240, hasAlbum: true, refresh: .ready, nowPlaying: true,
                              sheet: true)
        #expect(!MacMenu.item(.find, state).enabled && !MacMenu.item(.settings, state).enabled)
        #expect(!MacMenu.item(.refresh, state).enabled && !MacMenu.item(.goToCurrentSong, state).enabled)
        #expect(MacMenu.item(.next, state).enabled)
    }

    // MARK: (slice 3) the View menu's frame

    @Test func theSidebarItemSaysWhatItWillDo() {
        var state = Self.playing
        #expect(MacMenu.item(.sidebar, state).words == "Hide Sidebar", "shown: Hide")
        state.sidebarShown = false
        #expect(MacMenu.item(.sidebar, state).words == "Show Sidebar")
        #expect(MacMenu.item(.sidebar, state).enabled && !MacMenu.item(.sidebar, state).ticked)
        // nothing queued doesn't matter to it; the sign-in over the app and a sheet up do
        #expect(MacMenu.item(.sidebar, MacMenu.State()).enabled)
        #expect(!MacMenu.item(.sidebar, MacMenu.State(tabs: false)).enabled)
        #expect(!MacMenu.item(.sidebar, MacMenu.State(sheet: true)).enabled)
        // Find shows the sidebar to put the cursor in its field: it is never dimmed for a sidebar hidden
        #expect(MacMenu.item(.find, state).enabled)
    }

    @Test func thePanelsOneAtATimeEachTickedWhileItShows() {
        let words = MacMenu.Command.panels.map { MacMenu.item($0, Self.playing).words }
        #expect(words == [UpNextWords.title, LyricsWords.lyrics, InfoWords.title, EQWords.nowPlaying])
        // (R3) Queue, Up Next's word on the phone and the Mac since James's "Queue on both"
        #expect(words == ["Queue", "Lyrics", "Info", "EQ"])
        #expect(words == MacDock.Tab.allCases.map(MacDock.Words.tab), "the dock's tabs' own words")
        #expect(MacMenu.Command.panels.compactMap(\.panel) == [.upNext, .lyrics, .info, .eq])
        // (Mac Sources on the page, S3) every tab: Sources, which had no item, is no tab now
        #expect(MacMenu.Command.panels.compactMap(\.panel) == MacDock.Tab.allCases, "every tab")
        #expect(MacMenu.Command.allCases.filter { $0.panel != nil } == MacMenu.Command.panels)
        for panel in [nil] + MacDock.Tab.allCases {
            var state = Self.playing
            state.panel = panel
            let ticked = MacMenu.Command.panels.filter { MacMenu.item($0, state).ticked }
            let own: [MacDock.Tab] = panel.map { (tab: MacDock.Tab) -> [MacDock.Tab] in [tab] } ?? []
            #expect(ticked.compactMap(\.panel) == own, "\(String(describing: panel)): its own item ticked alone")
            #expect(MacMenu.Command.panels.allSatisfy { MacMenu.item($0, state).enabled }, "\(String(describing: panel))")
        }
        let sections = MacMenu.view(Self.playing).map { $0.map(\.command) }
        #expect(sections == [[.sidebar], [.upNext, .lyrics, .info, .eq, .visualizer]], "(V4a) the Visualizer after the four")
    }

    @Test func aPanelOpensWithSomethingQueuedAndAlwaysCloses() {
        // nothing queued: none of the queue's three opens - but one left open (Lyrics saying Nothing playing) can be put
        // away; (R3) the EQ, the output's, opens whatever is queued, and Info with a row selected, which it is about
        let none = MacMenu.State()
        for command in MacMenu.Command.panels {
            #expect(MacMenu.item(command, none).enabled == (command == .eq), "\(command) with nothing queued")
            var open = none
            open.panel = command.panel
            #expect(MacMenu.item(command, open).enabled && MacMenu.item(command, open).ticked, "\(command) open")
        }
        #expect(MacMenu.item(.info, MacMenu.State(selected: true)).enabled, "Info about the row selected")
        #expect(!MacMenu.item(.upNext, MacMenu.State(selected: true)).enabled, "a selection queues nothing")
        // Lyrics dimmed while it is known the song has none (or none kept here offline), as the bar's button is
        for have in LyricsHave.allCases {
            var state = Self.playing
            state.lyrics = have
            #expect(MacMenu.item(.lyrics, state).enabled == !Lyrics.dimmed(have, on: false), "\(have)")
            state.panel = .lyrics
            #expect(MacMenu.item(.lyrics, state).enabled, "\(have): open, it can be put away")
        }
        // a sheet up or the sign-in over the app: no panel is opened or closed under it
        for command in MacMenu.Command.panels + [.sidebar] {
            var state = Self.playing
            state.panel = command.panel
            state.sheet = true
            #expect(!MacMenu.item(command, state).enabled, "\(command) under a sheet")
            state.sheet = false
            state.tabs = false
            #expect(!MacMenu.item(command, state).enabled, "\(command) under the sign-in")
        }
        // a text field with the cursor keeps none of these keys from the field: ⌥⌘, ⌃⌘ and ⌘I type nothing
        for command in MacMenu.Command.panels + [.sidebar] {
            #expect(!MacMenu.yieldsToTyping(command), "\(command)")
        }
    }

    // MARK: (slice 6) File's Import EQ File…

    @Test func importEQFileOpensThePanelFromThePages() {
        let item = MacMenu.item(.importEQFile, Self.playing)
        #expect(item.words == "Import EQ File\u{2026}" && item.words == MacMenu.Words.importEQFile)
        #expect(item.shortcut == MacMenu.Shortcut(.character("o"), .command) && item.shortcut?.said == "\u{2318}O")
        #expect(item.enabled && !item.ticked)
        // the music doesn't matter to it: nothing queued, paused, a library's shuffle, Repeat one
        for state in [MacMenu.State(), MacMenu.State(queued: true), MacMenu.State(queued: true, paged: .yours, repeatMode: .one)] {
            #expect(MacMenu.item(.importEQFile, state).enabled, "\(state)")
        }
        // never over the sign-in (the tabs not drawn), and never over a sheet - as Settings… and Find
        #expect(!MacMenu.item(.importEQFile, MacMenu.State(tabs: false)).enabled)
        var sheet = Self.playing
        sheet.sheet = true
        #expect(!MacMenu.item(.importEQFile, sheet).enabled)
        #expect(MacMenu.item(.importEQFile, sheet).shortcut == MacMenu.key(.importEQFile), "its key stays drawn")
        for state in [MacMenu.State(tabs: false), sheet, Self.playing, MacMenu.State()] {
            #expect(MacMenu.item(.importEQFile, state).enabled == MacMenu.item(.settings, state).enabled, "\(state)")
            #expect(MacMenu.item(.importEQFile, state).enabled == MacMenu.item(.find, state).enabled, "\(state)")
        }
        // a text field with the cursor keeps its key: ⌘O types nothing
        var typing = Self.playing
        typing.typing = true
        #expect(!MacMenu.yieldsToTyping(.importEQFile))
        #expect(MacMenu.item(.importEQFile, typing).shortcut?.said == "\u{2318}O" && MacMenu.item(.importEQFile, typing).enabled)
        // a page whose Refresh is on its way, a panel open, the sidebar hidden: still there
        let busy = MacMenu.State(queued: true, playing: true, refresh: .running, sidebarShown: false, panel: .lyrics)
        #expect(MacMenu.item(.importEQFile, busy).enabled)
        // no Controls or View item: it's File's alone
        #expect(!(MacMenu.controls(Self.playing) + MacMenu.view(Self.playing)).flatMap { $0 }.contains { $0.command == .importEQFile })
    }

    // MARK: (slice 7) File's Save changes, and Tab

    @Test func saveChangesIsServerSettingsOwnButtonOnItsPage() {
        let open = MacMenu.State(serverSettings: true, saveOpen: true)
        let item = MacMenu.item(.saveChanges, open)
        #expect(item.words == "Save changes" && item.words == ServerSettings.save, "the button's own words")
        #expect(item.shortcut == MacMenu.Shortcut(.character("s"), .command) && item.shortcut?.said == "\u{2318}S")
        #expect(item.enabled && !item.ticked)
        // every way it can be: only with the tabs drawn, not under Now Playing, Server settings' page in front and its
        // button's own rule open - nothing else matters (the music, a sheet that holds the page, a field typing)
        for tabs in [true, false] {
            for nowPlaying in [true, false] {
                for settings in [true, false] {
                    for saveOpen in [true, false] {
                        for sheet in [true, false] {
                            for typing in [true, false] {
                                let state = MacMenu.State(queued: typing, playing: sheet, typing: typing, tabs: tabs,
                                                          nowPlaying: nowPlaying, sheet: sheet,
                                                          serverSettings: settings, saveOpen: saveOpen)
                                let now = MacMenu.item(.saveChanges, state)
                                #expect(now.enabled == (tabs && !nowPlaying && settings && saveOpen), "\(state)")
                                // its key stays drawn, dimmed or not: ⌘S types nothing, so a field keeps it off nothing
                                #expect(now.shortcut == MacMenu.key(.saveChanges), "\(state)")
                                #expect(now.words == ServerSettings.save, "never Saving…: dimmed while a save is out")
                            }
                        }
                    }
                }
            }
        }
        #expect(!MacMenu.yieldsToTyping(.saveChanges))
        // nothing unsaved (or a save out, or out of reach): dimmed, as the button is
        #expect(!MacMenu.item(.saveChanges, MacMenu.State(serverSettings: true)).enabled)
        // another page in front, or another sheet over Server settings (the App says serverSettings false for both)
        #expect(!MacMenu.item(.saveChanges, MacMenu.State(saveOpen: true)).enabled)
        // in Set up Navidrome's sheet, which holds Server settings' Connections page: its page is the one in front
        #expect(MacMenu.item(.saveChanges, MacMenu.State(sheet: true, serverSettings: true, saveOpen: true)).enabled)
        // File's alone: no Controls or View item
        #expect(!(MacMenu.controls(open) + MacMenu.view(open)).flatMap { $0 }.contains { $0.command == .saveChanges })
        // what Settings…, Find and Import EQ File… do is as it was with Server settings in front
        for command in [MacMenu.Command.settings, .find, .importEQFile, .refresh] {
            #expect(MacMenu.item(command, open) == MacMenu.item(command, MacMenu.State()), "\(command)")
        }
    }

    // MARK: (U4b) the album editor's keys

    /// An editor with every tab, as Edit an album shows it to someone with Edit albums and Look after the library.
    private static func editor(shown: AlbumEdit.Part = .release, apply: MacMenu.Apply = .none,
                               steps: MacMenu.Steps? = nil, asking: Bool = false,
                               tabs: [AlbumEdit.Part] = AlbumEdit.Part.allCases) -> MacMenu.Editor {
        MacMenu.Editor(tabs: tabs, shown: shown, apply: apply, steps: steps, asking: asking)
    }

    @Test func saveChangesIsTheEditorsFootsApplyOnItsPage() {
        // Release: Apply, as its button is - on and off by the button's own rule
        let release = MacMenu.State(editor: Self.editor(apply: .release(open: true)))
        #expect(MacMenu.item(.saveChanges, release).words == "Apply" && MacMenu.item(.saveChanges, release).words
                == RetagWords.apply)
        #expect(MacMenu.item(.saveChanges, release).enabled)
        #expect(MacMenu.item(.saveChanges, release).shortcut?.said == "\u{2318}S", "the one ⌘S, File's")
        #expect(!MacMenu.item(.saveChanges, MacMenu.State(editor: Self.editor(apply: .release(open: false)))).enabled)
        // Tags: its button's own words, the ticked tracks'
        for (ticked, total, words) in [(3, 12, "Apply to 3 tracks"), (1, 12, "Apply to 1 track"),
                                       (0, 12, "Apply to all 12 tracks")] {
            let state = MacMenu.State(editor: Self.editor(shown: .tags, apply: .tags(ticked: ticked, of: total, open: true)))
            #expect(MacMenu.item(.saveChanges, state).words == words)
            #expect(MacMenu.item(.saveChanges, state).words == EditAlbumPage.Words.applyTo(ticked: ticked, of: total))
            #expect(MacMenu.item(.saveChanges, state).enabled)
            let off = MacMenu.State(editor: Self.editor(shown: .tags, apply: .tags(ticked: ticked, of: total, open: false)))
            #expect(MacMenu.item(.saveChanges, off).words == words && !MacMenu.item(.saveChanges, off).enabled)
        }
        // never Next album, Delete, Artwork's or Lyrics': no Apply of the foot's there - "Apply", dimmed
        for shown in [AlbumEdit.Part.artwork, .lyrics, .delete, .release] {
            let state = MacMenu.State(editor: Self.editor(shown: shown, apply: .none))
            #expect(MacMenu.item(.saveChanges, state).words == "Apply" && !MacMenu.item(.saveChanges, state).enabled,
                    "\(shown)")
        }
        // dimmed under "Discard changes?", under Now Playing, over the sign-in - and with no editor in front (another
        // page, a sheet over it: the App says nil), Server settings' as it was
        let open = Self.editor(apply: .release(open: true))
        #expect(!MacMenu.item(.saveChanges, MacMenu.State(editor: Self.editor(apply: .release(open: true), asking: true)))
            .enabled)
        #expect(!MacMenu.item(.saveChanges, MacMenu.State(nowPlaying: true, editor: open)).enabled)
        #expect(!MacMenu.item(.saveChanges, MacMenu.State(tabs: false, editor: open)).enabled)
        #expect(MacMenu.item(.saveChanges, MacMenu.State()).words == ServerSettings.save)
        #expect(!MacMenu.item(.saveChanges, MacMenu.State()).enabled)
        // kept while typing: the fields write at every key, and ⌘S types nothing
        let typing = MacMenu.State(typing: true, editor: open)
        #expect(MacMenu.item(.saveChanges, typing).enabled && MacMenu.item(.saveChanges, typing).shortcut != nil)
        // Server settings in front is Server settings' Save changes, whatever an editor says
        let settings = MacMenu.State(serverSettings: true, saveOpen: false, editor: open)
        #expect(MacMenu.item(.saveChanges, settings).words == ServerSettings.save)
        #expect(!MacMenu.item(.saveChanges, settings).enabled)
        // the apply's own: open only on Release's and Tags' with their button on
        #expect(!MacMenu.Apply.none.open && MacMenu.Apply.release(open: true).open && !MacMenu.Apply.release(open: false).open)
        #expect(MacMenu.Apply.tags(ticked: 0, of: 3, open: true).open && !MacMenu.Apply.tags(ticked: 2, of: 3, open: false).open)
    }

    @Test func theEditorsTabsByNumberEachTheOneShownTicked() {
        let state = MacMenu.State(editor: Self.editor(shown: .tags))
        let sections = MacMenu.editor(state)
        #expect(sections.map { $0.map(\.command) } == [[.releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab],
                                                       [.previousAlbum, .nextAlbum]])
        // the tabs' own words, in their fixed order, ⌘1 to ⌘5
        #expect(sections[0].map(\.words) == ["Release", "Tags", "Artwork", "Lyrics", "Delete"])
        #expect(sections[0].map(\.words) == AlbumEdit.Part.allCases.map(\.label))
        #expect(sections[0].map { $0.shortcut?.said ?? "" } == (1...5).map { "\u{2318}\($0)" })
        #expect(MacMenu.Command.tabs.map(\.tab) == AlbumEdit.Part.allCases.map { Optional($0) })
        #expect(sections[0].allSatisfy { $0.enabled })
        #expect(sections[0].map(\.ticked) == [false, true, false, false, false])
        // ⌘5 is always Delete: dimmed when the album has no Delete tab - and Delete may be the only one
        let editors = MacMenu.State(editor: Self.editor(tabs: [.release, .tags, .artwork, .lyrics]))
        #expect(MacMenu.item(.deleteTab, editors).shortcut?.said == "\u{2318}5" && !MacMenu.item(.deleteTab, editors).enabled)
        #expect(!MacMenu.item(.deleteTab, editors).ticked)
        let deleteOnly = MacMenu.State(editor: Self.editor(shown: .delete, tabs: [.delete]))
        #expect(MacMenu.editor(deleteOnly)[0].map(\.enabled) == [false, false, false, false, true])
        #expect(MacMenu.editor(deleteOnly)[0].map(\.ticked) == [false, false, false, false, true])
        // no editor in front: (U6a) the same five keys the app's four sections and Delete - Delete dimmed, never ticked;
        // the sections' own test is theSectionsOnCommandOneToFourInTheTabsOrder
        for state in [MacMenu.State(), Self.playing] {
            let items = MacMenu.editor(state)[0]
            #expect(items.map(\.command) == MacMenu.Command.sections + [.deleteTab])
            #expect(items.map { $0.shortcut?.said ?? "" } == (1...5).map { "\u{2318}\($0)" })
            #expect(!items[4].enabled && !items[4].ticked && items[4].words == "Delete")
        }
        // under "Discard changes?", Now Playing or the sign-in: dimmed, the one shown still ticked
        for dim in [MacMenu.State(editor: Self.editor(shown: .tags, asking: true)),
                    MacMenu.State(nowPlaying: true, editor: Self.editor(shown: .tags)),
                    MacMenu.State(tabs: false, editor: Self.editor(shown: .tags))] {
            #expect(MacMenu.editor(dim)[0].allSatisfy { !$0.enabled })
            #expect(MacMenu.item(.tagsTab, dim).ticked)
        }
        // kept while typing: ⌘1 types nothing
        #expect(MacMenu.item(.lyricsTab, MacMenu.State(typing: true, editor: Self.editor())).enabled)
        #expect(MacMenu.item(.lyricsTab, MacMenu.State(typing: true, editor: Self.editor())).shortcut != nil)
        // View's alone: no Controls item, none of the frame's
        let all = (MacMenu.controls(state) + MacMenu.view(state) + MacMenu.rowSize(state)).flatMap { $0 }.map(\.command)
        #expect(!all.contains { MacMenu.Command.tabs.contains($0) || $0 == .previousAlbum || $0 == .nextAlbum })
    }

    @Test func previousAndNextAlbumAreQueueModesStepsAlone() {
        // queue mode: each as its bar's button is now
        for (back, forward) in [(true, true), (false, true), (true, false), (false, false)] {
            let state = MacMenu.State(editor: Self.editor(steps: MacMenu.Steps(back: back, forward: forward)))
            #expect(MacMenu.item(.previousAlbum, state).enabled == back)
            #expect(MacMenu.item(.nextAlbum, state).enabled == forward)
        }
        let steps = MacMenu.State(editor: Self.editor(steps: MacMenu.Steps(back: true, forward: true)))
        #expect(MacMenu.item(.previousAlbum, steps).words == "Previous album"
                && MacMenu.item(.previousAlbum, steps).words == NeedsLookWords.previous)
        #expect(MacMenu.item(.nextAlbum, steps).words == "Next album"
                && MacMenu.item(.nextAlbum, steps).words == NeedsLookWords.nextAlbumSpoken)
        #expect(MacMenu.item(.previousAlbum, steps).shortcut == MacMenu.Shortcut(.character("["), .command))
        #expect(MacMenu.item(.nextAlbum, steps).shortcut == MacMenu.Shortcut(.character("]"), .command))
        #expect(!MacMenu.item(.nextAlbum, steps).ticked)
        // Settings' Edit an album, outside queue mode: dimmed - its folder list's ↑ ↓ step folders there
        let settings = MacMenu.State(editor: Self.editor(steps: nil))
        #expect(!MacMenu.item(.previousAlbum, settings).enabled && !MacMenu.item(.nextAlbum, settings).enabled)
        // under "Discard changes?" (a step already asked about), Now Playing or the sign-in: dimmed
        for dim in [MacMenu.State(editor: Self.editor(steps: MacMenu.Steps(back: true, forward: true), asking: true)),
                    MacMenu.State(nowPlaying: true, editor: Self.editor(steps: MacMenu.Steps(back: true, forward: true))),
                    MacMenu.State(tabs: false, editor: Self.editor(steps: MacMenu.Steps(back: true, forward: true)))] {
            #expect(!MacMenu.item(.previousAlbum, dim).enabled && !MacMenu.item(.nextAlbum, dim).enabled)
        }
        // (U6a) no editor: the same keys are Back and Forward - theBackAndForwardKeysStepWithinTheSection
        #expect(MacMenu.item(.previousAlbum, MacMenu.State()).command == .goBack)
        #expect(MacMenu.item(.nextAlbum, MacMenu.State()).command == .goForward)
        #expect(!MacMenu.item(.previousAlbum, MacMenu.State()).enabled && !MacMenu.item(.nextAlbum, MacMenu.State()).enabled)
        // what the rest of the menus do is as it was with the editor in front
        for command in [MacMenu.Command.settings, .find, .importEQFile, .refresh, .playPause, .goToCurrentSong] {
            #expect(MacMenu.item(command, steps).enabled == MacMenu.item(command, MacMenu.State()).enabled, "\(command)")
        }
    }

    @Test func tabMovesToTheNextFieldInThePagesOrderAndLeavesTheEndsToTheSystem() {
        enum Field: Equatable { case artist, album, year, originalYear, edition }
        let release: [Field] = [.artist, .album, .year, .originalYear, .edition]
        #expect(MacMenu.tab(release, from: .artist, back: false) == .album)
        #expect(MacMenu.tab(release, from: .year, back: false) == .originalYear)
        #expect(MacMenu.tab(release, from: .year, back: true) == .album)
        // the ends: nothing of the page's - the key left to the system, which moves on out of the fields
        #expect(MacMenu.tab(release, from: .edition, back: false) == nil)
        #expect(MacMenu.tab(release, from: .artist, back: true) == nil)
        // no field of the page's with the cursor: the key isn't the page's at all
        #expect(MacMenu.tab(release, from: nil, back: false) == nil && MacMenu.tab(release, from: nil, back: true) == nil)
        #expect(MacMenu.tab([Field](), from: .artist, back: false) == nil)
        #expect(MacMenu.tab([Field.album], from: .artist, back: false) == nil)
        // from the first, Tab reaches every field once, in order; from the last, Shift-Tab every one back - each walk
        // held to one step past the fields, so a Tab that went round would fail here rather than walk for ever
        var at: Field? = .artist
        var forward: [Field] = []
        while let now = at, forward.count <= release.count {
            forward.append(now)
            at = MacMenu.tab(release, from: now, back: false)
        }
        #expect(forward == release)
        at = .edition
        var back: [Field] = []
        while let now = at, back.count <= release.count {
            back.append(now)
            at = MacMenu.tab(release, from: now, back: true)
        }
        #expect(back == release.reversed())
        // Edit tags' fields, in the order the page draws them - its four sections' - across each section's end
        let tags = TagEdit.sections.flatMap { (section: (title: String, keys: [String])) -> [String] in section.keys }
        #expect(tags.count == TagEdit.fields.count && Set(tags) == Set(TagEdit.fields.map(\.key)))
        #expect(MacMenu.tab(tags, from: "tracknumber", back: false) == "album")
        #expect(MacMenu.tab(tags, from: "album", back: true) == "tracknumber")
        #expect(MacMenu.tab(tags, from: "originaldate", back: false) == "genre")
        #expect(MacMenu.tab(tags, from: "composer", back: false) == nil && MacMenu.tab(tags, from: "title", back: true) == nil)
    }

    // MARK: (U6a) the sections on ⌘1-⌘4, Back and Forward on ⌘[ ⌘]

    @Test func theSectionsOnCommandOneToFourInTheTabsOrder() {
        // anywhere but the album editor: ⌘1-⌘4 the app's four sections in the tabs' order, the tabs' own words; ⌘5
        // Delete, dimmed, as before
        let state = MacMenu.State(section: .library)
        let items = MacMenu.editor(state)[0]
        #expect(items.map(\.command) == [.librarySection, .searchSection, .requestsSection, .settingsSection, .deleteTab])
        #expect(items.map(\.words) == ["Library", "Search", "Requests", "Settings", "Delete"])
        #expect(items.prefix(4).map(\.words) == [MacSidebar.Words.library, SearchWords.title, RequestWords.tab, YouWords.title])
        #expect(items.map { $0.shortcut?.said ?? "" } == (1...5).map { "\u{2318}\($0)" })
        #expect(items.map(\.enabled) == [true, true, true, true, false])
        #expect(MacMenu.Command.sections.compactMap(\.section) == [.library, .search, .requests, .settings])
        #expect(MacMenu.Command.allCases.filter { $0.section != nil } == MacMenu.Command.sections)
        // the section showing ticked, and only it - none while none is known
        for (at, tab) in [MacSidebar.Tab.library, .search, .requests, .settings].enumerated() {
            let shown = MacMenu.editor(MacMenu.State(section: tab))[0]
            #expect(shown.map(\.ticked) == (0..<5).map { $0 == at }, "\(tab)")
        }
        #expect(MacMenu.editor(MacMenu.State())[0].allSatisfy { !$0.ticked })
        // dimmed under a sheet and the sign-in, as Settings… and Find are; kept while typing (⌘1 types nothing) and
        // with Now Playing over the pages
        for dim in [MacMenu.State(sheet: true, section: .library), MacMenu.State(tabs: false, section: .library)] {
            #expect(MacMenu.editor(dim)[0].allSatisfy { !$0.enabled })
            #expect(MacMenu.item(.releaseTab, dim).ticked, "the section showing still ticked")
        }
        for kept in [MacMenu.State(typing: true, section: .search), MacMenu.State(nowPlaying: true, section: .search)] {
            #expect(MacMenu.editor(kept)[0].prefix(4).allSatisfy { $0.enabled && $0.shortcut != nil })
        }
        // with the album editor in front the same keys are its tabs, exactly as U4b built them - and a section asked by
        // its own command (a menu drawn a moment before the editor came) does nothing
        let editing = MacMenu.State(editor: Self.editor(shown: .tags), section: .settings)
        #expect(MacMenu.editor(editing)[0].map(\.command) == MacMenu.Command.tabs)
        #expect(MacMenu.editor(editing)[0].map(\.words) == ["Release", "Tags", "Artwork", "Lyrics", "Delete"])
        #expect(MacMenu.editor(editing)[0].map(\.ticked) == [false, true, false, false, false])
        for command in MacMenu.Command.sections {
            #expect(!MacMenu.item(command, editing).enabled && !MacMenu.item(command, editing).ticked, "\(command)")
        }
    }

    @Test func theBackAndForwardKeysStepWithinTheSection() {
        // anywhere but the album editor: ⌘[ Back, ⌘] Forward - as Finder and Safari word them
        let back = MacMenu.item(.previousAlbum, MacMenu.State(pushed: true))
        #expect(back.command == .goBack && back.words == "Back" && back.shortcut?.said == "\u{2318}[" && back.enabled)
        let forward = MacMenu.item(.nextAlbum, MacMenu.State(forward: true))
        #expect(forward.command == .goForward && forward.words == "Forward" && forward.shortcut?.said == "\u{2318}]"
                && forward.enabled)
        #expect(!back.ticked && !forward.ticked)
        // Back with a page over the section's root, Forward with a page to push again - each alone
        #expect(!MacMenu.item(.previousAlbum, MacMenu.State(forward: true)).enabled)
        #expect(!MacMenu.item(.nextAlbum, MacMenu.State(pushed: true)).enabled)
        // both dimmed under a sheet, the sign-in or Now Playing - and while the page in front holds its way back
        for dim in [MacMenu.State(sheet: true, pushed: true, forward: true),
                    MacMenu.State(tabs: false, pushed: true, forward: true),
                    MacMenu.State(nowPlaying: true, pushed: true, forward: true),
                    MacMenu.State(pushed: true, holdsBack: true, forward: true)] {
            #expect(!MacMenu.item(.previousAlbum, dim).enabled && !MacMenu.item(.nextAlbum, dim).enabled)
            #expect(!MacMenu.item(.goBack, dim).enabled && !MacMenu.item(.goForward, dim).enabled)
        }
        // kept while typing: ⌘[ types nothing
        #expect(MacMenu.item(.previousAlbum, MacMenu.State(typing: true, pushed: true)).enabled)
        // with the editor in front: queue mode's steps, as U4b built them - Back and Forward asked by their own command
        // do nothing, so a page holding its editor's work is never popped by a menu drawn a moment before
        let editing = MacMenu.State(editor: Self.editor(steps: MacMenu.Steps(back: true, forward: false)), pushed: true,
                                    forward: true)
        #expect(MacMenu.item(.previousAlbum, editing).command == .previousAlbum
                && MacMenu.item(.previousAlbum, editing).words == "Previous album")
        #expect(MacMenu.item(.previousAlbum, editing).enabled && !MacMenu.item(.nextAlbum, editing).enabled)
        #expect(!MacMenu.item(.goBack, editing).enabled && !MacMenu.item(.goForward, editing).enabled)
        // never the skips' ⌥⌘← and ⌥⌘→
        #expect(MacMenu.key(.back) != back.shortcut && MacMenu.key(.forward) != forward.shortcut)
        // what each does now, item by item: the editor's own with it in front, the frame's without
        for command in MacMenu.Command.allCases {
            #expect(MacMenu.doing(command, editing) == command, "\(command)")
        }
        let frame = [MacMenu.Command.releaseTab, .tagsTab, .artworkTab, .lyricsTab, .previousAlbum, .nextAlbum]
        #expect(frame.map { MacMenu.doing($0, MacMenu.State()) }
                == [.librarySection, .searchSection, .requestsSection, .settingsSection, .goBack, .goForward])
        for command in MacMenu.Command.allCases where !frame.contains(command) {
            #expect(MacMenu.doing(command, MacMenu.State()) == command, "\(command)")
        }
    }

    @Test func theEditorsPageKeepsItsKeysWhileItsAlbumLoads() {
        // (U6a's review, H1) the editor's page in front with no album yet - Edit an album before one is chosen, or Needs
        // a look's queue between one album and the next: its keys stay its own, exactly U4b's dimmed items, so a second
        // ⌘[ landing in the gap never pops Needs a look (ending the queue), nor ⌘2 switches to Search
        let loading = MacMenu.State(editorShown: true, section: .settings, pushed: true, forward: true)
        #expect(loading.editor == nil && loading.editorShown)
        let drawn = MacMenu.editor(loading)
        #expect(drawn.map { $0.map(\.command) } == [MacMenu.Command.tabs, [.previousAlbum, .nextAlbum]])
        #expect(drawn.flatMap { $0 }.map(\.words)
                == ["Release", "Tags", "Artwork", "Lyrics", "Delete", "Previous album", "Next album"])
        #expect(drawn.flatMap { $0 }.map { $0.shortcut?.said ?? "" }
                == (1...5).map { "\u{2318}\($0)" } + ["\u{2318}[", "\u{2318}]"])
        #expect(drawn.flatMap { $0 }.allSatisfy { !$0.enabled && !$0.ticked }, "all dimmed, none ticked, as U4b drew them")
        // nothing does anything else: the sections and Back and Forward asked by their own command are dimmed too
        for command in MacMenu.Command.allCases {
            #expect(MacMenu.doing(command, loading) == command, "\(command)")
        }
        for command in MacMenu.Command.sections + [.goBack, .goForward] {
            #expect(!MacMenu.item(command, loading).enabled && !MacMenu.item(command, loading).ticked, "\(command)")
        }
        // the album come: U4b's own as before; the page gone (editorShown false): the frame's
        #expect(MacMenu.State(editor: Self.editor()).editorShown, "an editor in hand is its page's")
        #expect(MacMenu.item(.previousAlbum, MacMenu.State(pushed: true)).command == .goBack)
        #expect(MacMenu.item(.previousAlbum, MacMenu.State(editorShown: false, pushed: true)).enabled)
    }

    @Test func everyKeyDrawnIsOneItemsWhateverIsInFront() {
        // (U6a, App Design's answer 6) one item per key: the sections and Back and Forward ride the editor's items, so
        // whatever is in front no key is ever drawn on two items, and no item twice
        let steps = MacMenu.Steps(back: true, forward: true)
        let states = [MacMenu.State(), Self.playing, MacMenu.State(section: .search, pushed: true, forward: true),
                      MacMenu.State(typing: true, section: .library), MacMenu.State(sheet: true),
                      MacMenu.State(editor: Self.editor()), MacMenu.State(editor: Self.editor(steps: steps)),
                      MacMenu.State(editor: Self.editor(steps: steps), section: .settings, pushed: true),
                      // (U6a's review, H1) the editor's page while its album loads
                      MacMenu.State(editorShown: true, section: .settings, pushed: true, forward: true)]
        let alone: [MacMenu.Command] = [.settings, .importEQFile, .saveChanges, .find, .refresh]
        for state in states {
            let drawn = (MacMenu.controls(state) + MacMenu.rowSize(state) + MacMenu.editor(state) + MacMenu.view(state))
                .flatMap { $0 } + alone.map { MacMenu.item($0, state) }
            let commands = drawn.map(\.command)
            #expect(Set(commands).count == commands.count, "an item twice: \(commands)")
            let keys = drawn.compactMap(\.shortcut)
            for (i, key) in keys.enumerated() {
                #expect(!keys[(i + 1)...].contains(key), "\(key.said) twice")
            }
        }
    }
}
