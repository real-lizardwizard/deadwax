import Foundation
import Testing
@testable import DeadwaxCore

/// (V4a - notes/ios.md "Mac visualizers, V4a: the button") The visualizer over the Mac's window, as the menus, Escape
/// and the side panel's tabs have it: View > Visualizer on ⌥⌘V, a tick after the four, under the panel items' rules for
/// a sheet and the sign-in, opening with something queued and always closing; while it is up the page's own items
/// dimmed and the four read off; Escape's order typing, visualizer, selection, panel, page; a tab asked for over it
/// shown, never closed.
@Suite struct MacVisualizerMenuTests {
    private static let playing = MacMenu.State(queued: true, playing: true, length: 240, hasAlbum: true)

    private static func up(_ state: MacMenu.State) -> MacMenu.State {
        var state = state
        state.visualizer = true
        return state
    }

    @Test func itsItemKeyAndWords() {
        let item = MacMenu.item(.visualizer, Self.playing)
        #expect(item.words == "Visualizer" && item.words == MacMenu.Words.visualizer)
        // one word, already titled: the bar, the title strip and VoiceOver draw it as Core has it
        #expect(MacMenu.Words.visualizer.titled == MacMenu.Words.visualizer)
        #expect(item.shortcut == MacMenu.Shortcut(.character("v"), [.option, .command]))
        #expect(item.shortcut?.said == "\u{2325}\u{2318}V")
        #expect(!MacMenu.yieldsToTyping(.visualizer), "typing keeps nothing from it: it types nothing")
        #expect(MacMenu.Command.visualizer.panel == nil, "no tab of the side panel's")
        // a tick after the four, in View's second section
        let view = MacMenu.view(Self.playing).map { $0.map(\.command) }
        #expect(view.last?.last == .visualizer && view.last?.dropLast() == ArraySlice(MacMenu.Command.panels))
        // ticked while up alone
        #expect(!MacMenu.item(.visualizer, Self.playing).ticked)
        #expect(MacMenu.item(.visualizer, Self.up(Self.playing)).ticked)
    }

    @Test func itOpensWithSomethingQueuedAndAlwaysCloses() {
        #expect(MacMenu.item(.visualizer, Self.playing).enabled)
        #expect(!MacMenu.item(.visualizer, MacMenu.State()).enabled, "nothing queued: nothing to draw")
        #expect(MacMenu.item(.visualizer, Self.up(MacMenu.State())).enabled, "but up, it can be put away")
        // the panel items' rules for a sheet and the sign-in
        for queued in [false, true] {
            for shown in [false, true] {
                #expect(!MacMenu.item(.visualizer, MacMenu.State(queued: queued, sheet: true, visualizer: shown)).enabled)
                #expect(!MacMenu.item(.visualizer, MacMenu.State(queued: queued, tabs: false, visualizer: shown)).enabled)
                // and as the four: dimmed exactly where the EQ's is, past the queue's own rule
                let state = MacMenu.State(queued: true, tabs: shown, sheet: queued)
                #expect(MacMenu.item(.visualizer, state).enabled == MacMenu.item(.eq, state).enabled)
            }
        }
    }

    @Test func theFourReadOffUnderItAndEachShowsItsTab() {
        for panel in [nil] + MacDock.Tab.allCases {
            var state = Self.up(Self.playing)
            state.panel = panel
            #expect(MacMenu.Command.panels.allSatisfy { !MacMenu.item($0, state).ticked }, "\(String(describing: panel))")
            #expect(MacMenu.Command.panels.allSatisfy { MacMenu.item($0, state).enabled }, "each closes it and goes")
            // a tab asked for over it shows - even the one open under it, which the key would close otherwise
            for asked in MacDock.Tab.allCases {
                #expect(MacDock.toggled(panel, asked, visualizer: true) == asked)
                #expect(MacDock.toggled(panel, asked, visualizer: false) == MacDock.toggled(panel, asked))
            }
        }
    }

    @Test func thePagesOwnItemsAreDimmedUnderIt() {
        let columns = MacMenu.Columns(choices: [MacMenu.Columns.Choice(key: "year", words: "Year", shown: true)],
                                      kept: true, defaultOrder: true)
        var page = Self.playing
        page.refresh = .ready
        page.columns = columns
        page.section = .library
        page.pushed = true
        page.forward = true
        page.rowSize = .medium   // a step either way
        page.serverSettings = true
        page.saveOpen = true
        let under = Self.up(page)
        let dimmed: [MacMenu.Command] = [.refresh, .resetColumns, .defaultOrder, .saveChanges, .goBack, .goForward,
                                         .deleteTab, .sidebar, .smallRows, .mediumRows, .largeRows, .biggerRows,
                                         .smallerRows]
        for command in dimmed {
            #expect(MacMenu.item(command, under).enabled == false, "\(command) under the visualizer")
        }
        #expect(!MacMenu.columnsOpen(under), "View > Columns dimmed with them")
        // each was usable on the page as it was - so the visualizer is what dims it
        for command in dimmed where command != .deleteTab {
            #expect(MacMenu.item(command, page).enabled, "\(command) on the page")
        }
        // ⌘S's other meaning, the album editor's Apply, which writes to the library: never pressed unseen
        let editor = MacMenu.Editor(tabs: AlbumEdit.Part.allCases, shown: .release, apply: .release(open: true))
        let editing = MacMenu.State(queued: true, tabs: true, editor: editor, section: .settings)
        #expect(MacMenu.item(.saveChanges, editing).enabled)
        #expect(!MacMenu.item(.saveChanges, Self.up(editing)).enabled)
    }

    @Test func whatGoesSomewhereStaysUsableUnderIt() {
        // Controls, Settings, Find, the sections, the four, Go to Current Song and Import EQ File - each closing it
        var state = Self.up(Self.playing)
        state.section = .library
        let usable: [MacMenu.Command] = [.settings, .find, .playPause, .next, .previous, .forward, .back, .shuffle,
                                         .goToCurrentSong, .importEQFile, .librarySection, .searchSection,
                                         .requestsSection, .settingsSection, .visualizer] + MacMenu.Command.panels
        for command in usable {
            #expect(MacMenu.item(command, state).enabled, "\(command) under the visualizer")
        }
        // with no editor drawn under it (the App's rule) ⌘1-⌘4 are the sections and ⌘5 Delete, dimmed
        let keys: [MacMenu.Command] = [.releaseTab, .tagsTab, .artworkTab, .lyricsTab]
        #expect(keys.map { MacMenu.item($0, state).command }
                == [.librarySection, .searchSection, .requestsSection, .settingsSection])
        #expect(!MacMenu.item(.deleteTab, state).enabled)
    }

    @Test func escapeTypingThenTheVisualizerThenTheRest() {
        for shown in [nil] + MacDock.Tab.allCases {
            for selected in [false, true] {
                #expect(MacFrame.escape(typing: true, visualizer: true, selected: selected, panel: shown) == .field,
                        "a field with the cursor first")
                #expect(MacFrame.escape(typing: false, visualizer: true, selected: selected, panel: shown) == .visualizer,
                        "then the visualizer, over a selection, a panel and a page")
                // put away, the order as it was
                for typing in [false, true] {
                    #expect(MacFrame.escape(typing: typing, visualizer: false, selected: selected, panel: shown)
                            == MacFrame.escape(typing: typing, selected: selected, panel: shown))
                    #expect(MacDock.escape(typing: typing, visualizer: true, selected: selected, shown: shown)
                            == MacFrame.escape(typing: typing, visualizer: true, selected: selected, panel: shown))
                }
            }
        }
    }
}
