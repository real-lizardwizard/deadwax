import Foundation
import Testing
@testable import DeadwaxCore

/// (R3) The Mac's side panel as a dock of tabs (MacDock.swift; notes/ios.md "The redesign, slice R3: the side panel's
/// tabs; the Now Playing sheet"): Queue, Lyrics, Info and EQ - Sources only with a Get page open - one at a time, a
/// tab's key closing the panel when that tab shows, Escape closing it, Info about the selection or else the song playing.
@Suite struct MacDockTests {
    private static let every: [MacDock.Tab?] = [nil] + MacDock.Tab.allCases

    @Test func theTabsAndTheirWords() {
        #expect(MacDock.tabs(getOpen: false) == [.upNext, .lyrics, .info, .eq])
        #expect(MacDock.tabs(getOpen: true) == [.sources, .upNext, .lyrics, .info, .eq])
        #expect(MacDock.tabs(getOpen: false).map(MacDock.Words.tab) == ["Queue", "Lyrics", "Info", "EQ"])
        #expect(MacDock.Words.tab(.sources) == "Sources")
        // each the app's own word for it, never retyped
        #expect(MacDock.Words.tab(.upNext) == UpNextWords.title && MacDock.Words.tab(.lyrics) == LyricsWords.lyrics)
        #expect(MacDock.Words.tab(.info) == InfoWords.title && MacDock.Words.tab(.eq) == EQWords.nowPlaying)
        // no two tabs share a name
        let names = MacDock.Tab.allCases.map(MacDock.Words.tab)
        #expect(Set(names).count == names.count)
    }

    /// (R16) The dock's own words for its pages' tops: a page's way back read as iOS reads its own back button, the
    /// page it goes back to first; and Lyrics' synced chip, in the drawing's own lower case.
    @Test func theDocksWayBackAndItsSyncedChip() {
        #expect(MacDock.Words.back(to: InfoWords.title) == "Info, Back")
        #expect(MacDock.Words.back(to: EQWords.nowPlaying) == "EQ, Back")
        #expect(MacDock.Words.synced == "synced")
        // (Info sorted, 2 Dec) Info's header line of facts went with its `facts`: its Format and Size are Sound's rows
    }

    @Test func theWebsThreePanelsAreThreeOfTheTabs() {
        #expect(MacDock.Tab.allCases.compactMap(\.panel) == [.upNext, .lyrics, .info])
        #expect(MacDock.Tab.eq.panel == nil && MacDock.Tab.sources.panel == nil, "the Mac's own two")
        for tab in MacDock.Tab.allCases {
            if let panel = tab.panel { #expect(panel != MacFrame.Panel.none) }
        }
    }

    /// A tab's key, its View item, the bar's buttons: the panel closed when that tab is showing, switched to it
    /// otherwise - and only ever one tab.
    @Test func aTabsKeyClosesItsOwnAndSwitchesFromAnother() {
        for getOpen in [false, true] {
            for shown in Self.every {
                for asked in MacDock.Tab.allCases {
                    let after = MacDock.toggled(shown, asked, getOpen: getOpen)
                    if asked == shown {
                        #expect(after == nil, "\(String(describing: shown)) asked again: closed")
                    } else if asked == .sources && !getOpen {
                        #expect(after == shown, "Sources with no Get page: nothing changes")
                    } else {
                        #expect(after == asked, "\(String(describing: shown)) -> \(asked)")
                    }
                    // pressed again it closes - Sources' with none open aside
                    if after == asked { #expect(MacDock.toggled(after, asked, getOpen: getOpen) == nil) }
                }
            }
        }
        // the web's own rule for its three, to the letter
        for shown in MacFrame.Panel.allCases {
            for asked in MacFrame.Panel.allCases where asked != MacFrame.Panel.none {
                let tab = MacDock.Tab.allCases.first { $0.panel == shown }
                let askedTab = MacDock.Tab.allCases.first { $0.panel == asked }!
                #expect(MacDock.toggled(tab, askedTab, getOpen: false)?.panel ?? MacFrame.Panel.none == MacFrame.toggled(shown, asked))
            }
        }
    }

    /// (R19 - James's decision 1, 26 Nov) A folder tab clicked is a tab's key: the open one closes the panel, another is
    /// switched to - save Sources' open tab while its words are edited, which stays, as Escape leaves it then.
    @Test func aFolderTabClickedClosesTheOpenTabAndSwitchesFromAnother() {
        for getOpen in [false, true] {
            for shown in Self.every {
                for asked in MacDock.Tab.allCases {
                    let key = MacDock.toggled(shown, asked, getOpen: getOpen)
                    #expect(MacDock.clicked(shown, asked, getOpen: getOpen, sourcesEdited: false) == key)
                    let held = MacDock.clicked(shown, asked, getOpen: getOpen, sourcesEdited: true)
                    if asked == .sources && shown == .sources {
                        #expect(held == .sources, "Sources' edited words: its open tab's click does nothing")
                    } else {
                        #expect(held == key, "\(String(describing: shown)) -> \(asked): edited words hold no other")
                    }
                }
            }
        }
        #expect(MacDock.clicked(.sources, .sources, getOpen: true, sourcesEdited: false) == nil)
        #expect(MacDock.clicked(.upNext, .upNext, getOpen: true, sourcesEdited: true) == nil)
        #expect(MacDock.clicked(.sources, .upNext, getOpen: true, sourcesEdited: true) == .upNext)
    }

    /// The bar's ••• Info and EQ, Settings' Open the EQ: the tab, whatever was showing.
    @Test func aTabShownWhateverWasShowing() {
        for getOpen in [false, true] {
            for shown in Self.every {
                for asked in MacDock.Tab.allCases {
                    let after = MacDock.shown(shown, asked: asked, getOpen: getOpen)
                    #expect(after == (asked == .sources && !getOpen ? shown : asked))
                }
            }
        }
    }

    @Test func sourcesOnlyWithAGetPageOpen() {
        #expect(!MacDock.tabs(getOpen: false).contains(.sources))
        #expect(MacDock.tabs(getOpen: true).first == .sources)
        #expect(!MacDock.opens(.sources, getOpen: false) && MacDock.opens(.sources, getOpen: true))
        for tab in MacDock.Tab.allCases where tab != .sources {
            #expect(MacDock.opens(tab, getOpen: false) && MacDock.opens(tab, getOpen: true))
        }
        #expect(MacDock.toggled(nil, .sources, getOpen: false) == nil)
        #expect(MacDock.shown(.lyrics, asked: .sources, getOpen: false) == .lyrics)
        // the Get page gone: Sources goes with it, any other tab stays
        #expect(MacDock.kept(.sources, getOpen: false) == nil)
        #expect(MacDock.kept(.sources, getOpen: true) == .sources)
        for tab in Self.every where tab != .sources {
            #expect(MacDock.kept(tab, getOpen: false) == tab && MacDock.kept(tab, getOpen: true) == tab)
        }
    }

    /// (R7) The dock's Get lasts only while its page is the one in front: another page, another tab's, or none ends it.
    @Test func theDocksGetLastsOnlyWhileItsPageIsInFront() {
        #expect(MacDock.getLasts("group:a", front: "group:a"))
        #expect(!MacDock.getLasts("group:a", front: "artist:b"))
        #expect(!MacDock.getLasts("group:a", front: "group:b"))
        #expect(!MacDock.getLasts("group:a", front: nil))
        // and the tab goes with it: Sources isn't kept once no Get is open, whichever tab was showing
        #expect(MacDock.kept(.sources, getOpen: false) == nil && MacDock.kept(.upNext, getOpen: false) == .upNext)
    }

    /// (U8d) A manual search's Get, asked from Requests' root, lasts while Requests' root is in front: Requests the tab
    /// shown, nothing pushed on it, Now Playing not over it. A Done row's album opened, another tab or Now Playing ends
    /// it. A page's Get is as R7 made it, whatever Now Playing and Requests do.
    @Test func aManualSearchsGetLastsOnlyWhileRequestsRootIsInFront() {
        let manual = MacDock.GetFrom<String>.requests
        #expect(MacDock.getLasts(from: manual, front: nil, requestsShown: true, covered: false), "Requests' root")
        #expect(!MacDock.getLasts(from: manual, front: "group:a", requestsShown: true, covered: false),
                "a Done row's album opened over it")
        #expect(!MacDock.getLasts(from: manual, front: nil, requestsShown: false, covered: false), "another tab's root")
        #expect(!MacDock.getLasts(from: manual, front: "group:a", requestsShown: false, covered: false),
                "another tab's page")
        #expect(!MacDock.getLasts(from: manual, front: nil, requestsShown: true, covered: true), "Now Playing over it")
        // a page's Get: exactly getLasts - its page in front, whatever tab, and Now Playing no part of it
        let page = MacDock.GetFrom<String>.page("group:a")
        for front in ["group:a", "group:b", "artist:b", nil] as [String?] {
            for requestsShown in [false, true] {
                for covered in [false, true] {
                    #expect(MacDock.getLasts(from: page, front: front, requestsShown: requestsShown, covered: covered)
                            == MacDock.getLasts("group:a", front: front))
                }
            }
        }
        // where it was asked from, under the app's own address for a page; Requests' root is Requests' root
        #expect(page.map { "route:" + $0 } == .page("route:group:a"))
        #expect(manual.map { "route:" + $0 } == .requests)
        #expect(page != manual && MacDock.GetFrom<String>.page("group:b") != page)
    }

    /// (R7's review) Another pressing chosen on its page ends the dock's Get: its Get is for the pressing it was asked for.
    @Test func theDocksGetStandsOnlyForThePressingItWasAskedFor() {
        #expect(MacDock.getStands(asked: "re-1997", chosen: "re-1997"))
        #expect(!MacDock.getStands(asked: "re-1997", chosen: "re-2008"), "another pressing chosen")
        #expect(!MacDock.getStands(asked: "re-1997", chosen: nil), "none chosen")
        #expect(!MacDock.getStands(asked: nil, chosen: nil) && !MacDock.getStands(asked: nil, chosen: "re-1997"))
    }

    /// (U8b) Another pressing chosen on its page: the dock's Get follows it, run again in place; with none chosen it
    /// ends, as before; for the pressing it was asked for it stands. A Get asked for no pressing never follows one.
    @Test func theDocksGetFollowsAnotherPressingAndEndsWithNone() {
        #expect(MacDock.afterPressing(asked: "re-1997", chosen: "re-1997") == .stands)
        #expect(MacDock.afterPressing(asked: "re-1997", chosen: "re-2008") == .follows, "another pressing chosen")
        #expect(MacDock.afterPressing(asked: "re-2008", chosen: "re-1997") == .follows, "and back again")
        #expect(MacDock.afterPressing(asked: "re-1997", chosen: nil) == .ends, "none chosen: the pressings asked again")
        #expect(MacDock.afterPressing(asked: nil, chosen: "re-1997") == .ends, "a Get for no pressing follows none")
        #expect(MacDock.afterPressing(asked: nil, chosen: nil) == .ends)
        // it stands exactly where getStands does, so a Get that follows is never the old pressing's
        for asked in ["re-1997", nil] as [String?] {
            for chosen in ["re-1997", "re-2008", nil] as [String?] {
                #expect((MacDock.afterPressing(asked: asked, chosen: chosen) == .stands)
                        == MacDock.getStands(asked: asked, chosen: chosen))
            }
        }
    }

    @Test func escapeClosesThePanelAfterAFieldAndASelectionAndBeforeThePage() {
        for shown in Self.every {
            for selected in [false, true] {
                #expect(MacDock.escape(typing: true, selected: selected, shown: shown) == .field,
                        "a field with the cursor first")
            }
            // (U6a) then a selection the page in front lets go, whatever tab shows
            #expect(MacDock.escape(typing: false, selected: true, shown: shown) == .selection)
            #expect(MacDock.escape(typing: false, selected: false, shown: shown) == (shown == nil ? .page : .panel))
        }
        // the web's three as MacFrame has them
        for panel in MacFrame.Panel.allCases {
            let tab = MacDock.Tab.allCases.first { $0.panel == panel }
            for typing in [false, true] {
                for selected in [false, true] {
                    #expect(MacDock.escape(typing: typing, selected: selected, shown: tab)
                            == MacFrame.escape(typing: typing, selected: selected, panel: panel))
                }
            }
        }
        // under the name its owners call it by, with the dock's tab: the same rule, the EQ's and Sources' too
        for shown in Self.every {
            for typing in [false, true] {
                for selected in [false, true] {
                    #expect(MacFrame.escape(typing: typing, selected: selected, panel: shown)
                            == MacDock.escape(typing: typing, selected: selected, shown: shown))
                }
            }
        }
        #expect(MacFrame.escape(typing: false, selected: false, panel: MacDock.Tab.eq) == .panel,
                "the EQ's tab owns it as the others do")
    }

    @Test func theQueueEndingTakesQueueAndInfoWithoutASelection() {
        #expect(MacDock.afterQueueEnds(.upNext, selected: false) == nil)
        #expect(MacDock.afterQueueEnds(.upNext, selected: true) == nil)
        #expect(MacDock.afterQueueEnds(.info, selected: false) == nil)
        #expect(MacDock.afterQueueEnds(.info, selected: true) == .info, "about the row selected, it stays")
        for tab: MacDock.Tab? in [.lyrics, .eq, .sources, nil] {
            for selected in [false, true] {
                #expect(MacDock.afterQueueEnds(tab, selected: selected) == tab)
            }
        }
        // the web's three as MacFrame has them, nothing selected
        for panel in MacFrame.Panel.allCases {
            let tab = MacDock.Tab.allCases.first { $0.panel == panel }
            #expect(MacDock.afterQueueEnds(tab, selected: false)?.panel ?? MacFrame.Panel.none == MacFrame.afterQueueEnds(panel))
        }
    }

    @Test func aColumnMakesRoomADrawerLiesOver() {
        for style in MacFrame.PanelStyle.allCases {
            for shown in Self.every {
                #expect(MacDock.makesRoom(style, shown) == (style == .column && shown != nil))
                #expect(MacDock.liesOver(style, shown) == (style == .drawer && shown != nil))
            }
        }
        // beside the page from 1280 wide, over it below that - never a sheet on the Mac
        #expect(MacFrame.panelStyle(width: 1280) == .column && MacFrame.panelStyle(width: 1279) == .drawer)
        #expect(MacFrame.panelStyle(width: MacFrame.smallestWidth) == .drawer)
        #expect(MacLook.panelWidth == 400)
    }

    /// Section 7's answer 2 (James, 24 Nov: "Selection, else playing").
    @Test func infoIsAboutTheSelectionElseTheSongPlaying() {
        for playing in [false, true] {
            #expect(MacDock.infoSubject(selected: .album, playing: playing) == .selected(.album))
            #expect(MacDock.infoSubject(selected: .artist, playing: playing) == .selected(.artist))
            // (credits, slice C2) a song selected on an album page: its own Info, whatever is playing
            #expect(MacDock.infoSubject(selected: .song, playing: playing) == .selected(.song))
            #expect(MacDock.infoSubject(selected: .song, playing: playing, selectedSong: "so-1", playingSong: "so-2")
                == .selected(.song))
            #expect(MacDock.infoSubject(selected: .song, playing: playing, selectedSong: "so-1", playingSong: nil)
                == .selected(.song))
        }
        // (C2, App Design's ruling of 1 Dec) the song selected that is the song playing reads as Playing - its Debug,
        // Gapless, Normalization and EQ the playing song's - and its heading says so
        let same = MacDock.infoSubject(selected: .song, playing: true, selectedSong: "so-1", playingSong: "so-1")
        #expect(same == .playing && MacDock.Words.heading(same) == "Playing")
        // an album or an artist selected keeps "selection, else playing": the song ids are a song row's alone
        #expect(MacDock.infoSubject(selected: .album, playing: true, selectedSong: "so-1", playingSong: "so-1")
            == .selected(.album))
        #expect(MacDock.infoSubject(selected: .artist, playing: true, selectedSong: "so-1", playingSong: "so-1")
            == .selected(.artist))
        #expect(MacDock.infoSubject(selected: nil, playing: true) == .playing)
        #expect(MacDock.infoSubject(selected: nil, playing: false) == .nothing)
        // and its heading says which
        #expect(MacDock.Words.heading(.selected(.album)) == "Selected album")
        #expect(MacDock.Words.heading(.selected(.artist)) == "Selected artist")
        #expect(MacDock.Words.heading(.selected(.song)) == "Selected song")
        #expect(MacDock.Selected.allCases == [.album, .artist, .song])
        #expect(MacDock.Words.heading(.playing) == "Playing")
        #expect(MacDock.Words.heading(.nothing) == nil)
        // the selected artist's page, worded as Info's Go to album
        #expect(MacDock.Words.goToArtist == "Go to artist" && NowPlayingWords.goToAlbum == "Go to album")
    }

    /// R3's review: a tab with nothing to be about says so, never a blank page with no heading - the Queue with nothing
    /// queued, Info with nothing selected and nothing playing.
    @Test func aTabWithNothingToBeAboutSaysSo() {
        for tab in MacDock.Tab.allCases {
            for playing in [false, true] {
                for selected in [false, true] {
                    let empty = MacDock.empty(tab, playing: playing, selected: selected)
                    switch tab {
                    case .upNext:
                        #expect(empty == (playing ? nil : "Nothing playing"), "the Queue, playing \(playing)")
                    case .info:
                        #expect((empty == nil) == (MacDock.infoSubject(selected: selected ? .artist : nil,
                                                                       playing: playing) != .nothing))
                        #expect(empty == (playing || selected ? nil : "Nothing playing"), "Info, \(playing) \(selected)")
                    case .lyrics, .eq, .sources:
                        #expect(empty == nil, "\(tab): its own page")
                    }
                }
            }
        }
        // Lyrics' words then, and the bar's
        #expect(MacDock.Words.nothingPlaying == LyricsWords.nothingPlaying)
        // Info's empty is exactly when it has no heading: never a page without one
        for playing in [false, true] {
            for selected in [false, true] {
                let subject = MacDock.infoSubject(selected: selected ? .album : nil, playing: playing)
                #expect((MacDock.Words.heading(subject) == nil) == (MacDock.empty(.info, playing: playing,
                                                                                   selected: selected) != nil))
            }
        }
    }

    /// R3's review: one EQ - a shared file on the Mac shows in the dock's EQ tab, never a second EQ page over it; the
    /// phone's path as it was (Now Playing's sheet while it is up, else the EQ sheet over the tabs).
    @Test func aSharedEQFileShowsInTheOneEQ() {
        for shown in [false, true] {
            #expect(SharedEQFile.shows(device: .mac, nowPlayingShown: shown) == .dock)
        }
        #expect(SharedEQFile.shows(device: .iPhone, nowPlayingShown: true) == .nowPlaying)
        #expect(SharedEQFile.shows(device: .iPhone, nowPlayingShown: false) == .sheet)
        for device in Device.allCases {
            #expect((SharedEQFile.shows(device: device, nowPlayingShown: false) == .dock) == MacFrame.drawsDesktop(device))
        }
    }
}
