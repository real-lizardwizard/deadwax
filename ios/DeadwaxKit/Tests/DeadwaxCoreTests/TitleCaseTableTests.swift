import Foundation
import Testing
@testable import DeadwaxCore

/// Title Case's was -> now table (notes/ios.md "Title Case (2 Dec)"): every Core word the apps draw as a heading, a
/// button or a menu item, by name, as Core holds it - the web's sentence case - and as the apps draw it, made by
/// TitleCase. Fixtures/words/titlecase.md is the table, committed: a titled string can't change without it changing
/// too (`DEADWAX_WORDS_WRITE=titlecase` writes it, when a change means it). tests/test_ios_title_case.py holds that
/// every Core word the apps title is named here.
struct TitleCaseTableTests {
    /// Every word the apps title, by its Core name: a stored word as itself, a function by sample calls.
    static let words: [(String, [String])] = [
        ("AboutFactWords.goToAlbum", [AboutFactWords.goToAlbum]),
        ("AboutFactWords.goToArtist", [AboutFactWords.goToArtist]),
        ("AboutFactWords.onTheServer", [AboutFactWords.onTheServer]),
        ("AboutFactWords.sound", [AboutFactWords.sound]),
        ("AboutFactWords.theAlbum", [AboutFactWords.theAlbum]),
        ("AboutFactWords.theSong", [AboutFactWords.theSong]),
        ("AboutWords.heading", [AboutWords.heading]),
        ("AboutWords.less", [AboutWords.less]),
        ("AboutWords.more", [AboutWords.more]),
        ("AboutWords.moreWords", [AboutWords.moreWords]),
        ("AboutWords.source", [AboutWords.source(.wikipedia), AboutWords.source(.lastfm)]),
        ("AddToQueue.words", [AddToQueue.words]),
        ("AlbumInfoWords.done", [AlbumInfoWords.done]),
        ("AlbumInfoWords.title", [AlbumInfoWords.title]),
        ("ArtistFindWords.songColumn", [ArtistFindWords.songColumn]),
        ("ArtistManage.moveButton", [1, 3].map(ArtistManage.moveButton)),
        ("ArtistManageWords.albumsThatMove", [ArtistManageWords.albumsThatMove]),
        ("ArtistManageWords.albumsThatStay", [ArtistManageWords.albumsThatStay]),
        ("ArtistManageWords.artistsGoingBy", [ArtistManageWords.artistsGoingBy]),
        ("ArtistManageWords.cancel", [ArtistManageWords.cancel]),
        ("ArtistManageWords.done", [ArtistManageWords.done]),
        ("ArtistManageWords.imagesItem", [ArtistManageWords.imagesItem]),
        ("ArtistManageWords.imagesTitle", [ArtistManageWords.imagesTitle]),
        ("ArtistManageWords.inFolder", [ArtistManageWords.inFolder]),
        ("ArtistManageWords.moving", [ArtistManageWords.moving]),
        ("ArtistManageWords.notThem", [ArtistManageWords.notThem]),
        ("ArtistManageWords.refileTitle", [ArtistManageWords.refileTitle]),
        ("ArtistManageWords.save", [ArtistManageWords.save]),
        ("ArtistManageWords.saving", [ArtistManageWords.saving]),
        ("ArtistManageWords.search", [ArtistManageWords.search]),
        ("ArtistManageWords.searchLabel", [ArtistManageWords.searchLabel]),
        ("ArtistManageWords.whichArtist", [ArtistManageWords.whichArtist]),
        ("ArtistManageWords.whoTitle", [ArtistManageWords.whoTitle]),
        ("ArtistPageFacts.Words.actions", [ArtistPageFacts.Words.actions]),
        ("ArtistPageFacts.Words.album", [ArtistPageFacts.Words.album]),
        ("ArtistPageFacts.Words.everything", [ArtistPageFacts.Words.everything]),
        ("ArtistPageFacts.Words.get", [ArtistPageFacts.Words.get]),
        ("ArtistPageFacts.Words.images", [ArtistPageFacts.Words.images]),
        ("ArtistPageFacts.Words.inYourLibrary", [ArtistPageFacts.Words.inYourLibrary]),
        ("ArtistPageFacts.Words.moveAlbums", [ArtistPageFacts.Words.moveAlbums]),
        ("ArtistPageFacts.Words.open", [ArtistPageFacts.Words.open]),
        ("ArtistPageFacts.Words.play", [ArtistPageFacts.Words.play]),
        ("ArtistPageFacts.Words.singlesAndEPs", [ArtistPageFacts.Words.singlesAndEPs]),
        ("ArtistPageFacts.Words.songs", [ArtistPageFacts.Words.songs]),
        ("ArtistPageFacts.Words.studioOnly", [ArtistPageFacts.Words.studioOnly]),
        ("ArtistPageFacts.Words.type", [ArtistPageFacts.Words.type]),
        ("ArtistPageFacts.Words.year", [ArtistPageFacts.Words.year]),
        ("ArtistPageFacts.Words.yourMostPlayed", [ArtistPageFacts.Words.yourMostPlayed]),
        ("ArtistWords.albumsHeading", [ArtistWords.albumsHeading]),
        ("ArtistWords.sortLabel", [ArtistWords.sortLabel]),
        ("ArtistWords.title", [false, true].flatMap { (p: Bool) in AlbumScope.allCases.map { ArtistWords.title($0, personal: p) } }),
        // (F3a) the fake FLAC check's buttons and its page
        ("AudioCheck.checking", [AudioCheck.checking(Self.checkRun)]),
        ("AudioCheck.checkingShort", [AudioCheck.checkingShort(Self.checkRun)]),
        ("AudioCheck.short", [AudioCheck.short(count: 212)]),
        ("AudioCheck.startLabel", [AudioCheck.startLabel(count: 212)]),
        ("AudioCheck.title", [AudioCheck.title]),
        ("AutoDownloadWords.downloadingTitle", AlbumScope.allCases.map(AutoDownloadWords.downloadingTitle)),
        ("AutoDownloadWords.header", AlbumScope.allCases.map(AutoDownloadWords.header)),
        ("AutoDownloadWords.keepThem", [AutoDownloadWords.keepThem]),
        ("AutoDownloadWords.notNow", [AutoDownloadWords.notNow]),
        ("AutoDownloadWords.offAndRemove", [AutoDownloadWords.offAndRemove]),
        ("AutoDownloadWords.remove", [AutoDownloadWords.remove]),
        ("AutoDownloadWords.turnOn", [AutoDownloadWords.turnOn]),
        ("Connections.checkAgain", [Connections.checkAgain]),
        ("Connections.title", [Connections.title]),
        ("CreditsWords.production", [CreditsWords.production]),
        ("DeleteWords.cancel", [DeleteWords.cancel]),
        ("DeleteWords.confirm", [DeleteWords.confirm]),
        ("DeleteWords.delete", [DeleteWords.delete]),
        ("DeleteWords.deleting", [DeleteWords.deleting]),
        ("DeleteWords.title", [DeleteWords.title]),
        ("DownloadWords.controlLabel", [DownloadWords.controlLabel]),
        ("DownloadWords.didntDownloadHeader", [DownloadWords.didntDownloadHeader]),
        ("DownloadWords.downloadUpNext", [DownloadWords.downloadUpNext]),
        ("DownloadWords.downloadedHeader", [DownloadWords.downloadedHeader]),
        ("DownloadWords.downloadedTitle", [DownloadWords.downloadedTitle]),
        ("DownloadWords.downloadingHeader", [DownloadWords.downloadingHeader]),
        ("DownloadWords.downloads", [DownloadWords.downloads]),
        ("DownloadWords.onThisDevice", Device.allCases.map(DownloadWords.onThisDevice)),
        ("DownloadWords.over", Device.allCases.flatMap { (d: Device) in DownloadOver.allCases.map { DownloadWords.over($0, device: d).name } }),
        ("DownloadWords.remove", [DownloadWords.remove]),
        ("DownloadWords.removeAll", [DownloadWords.removeAll]),
        ("DownloadWords.removeDownload", [DownloadWords.removeDownload]),
        ("DownloadWords.storage", [DownloadWords.storage]),
        ("DownloadWords.tryAgain", [DownloadWords.tryAgain]),
        ("DownloadWords.tryAllAgain", [DownloadWords.tryAllAgain]),
        ("DownloadWords.trying", [DownloadWords.trying]),
        ("EQWords.Advanced.addFilter", [EQWords.Advanced.addFilter]),
        ("EQWords.Advanced.delete", [EQWords.Advanced.delete]),
        ("EQWords.Advanced.title", [EQWords.Advanced.title]),
        ("EQWords.Advanced.type", EQKind.allCases.map(EQWords.Advanced.type)),
        ("EQWords.Correction.backToAutoEq", [EQWords.Correction.backToAutoEq]),
        ("EQWords.Correction.header", [EQWords.Correction.header]),
        ("EQWords.Correction.notNow", [EQWords.Correction.notNow]),
        ("EQWords.Debug.header", [EQWords.Debug.header]),
        ("EQWords.Editor.deleteFilter", [EQWords.Editor.deleteFilter]),
        ("EQWords.Editor.ear", [EQWords.Editor.ear]),
        ("EQWords.Editor.useQ", [EQWords.Editor.useQ]),
        ("EQWords.Export.menu", [EQWords.Export.menu]),
        ("EQWords.Import.cancel", [EQWords.Import.cancel]),
        ("EQWords.Import.done", [EQWords.Import.done]),
        ("EQWords.Import.fromFiles", Device.allCases.map(EQWords.Import.fromFiles)),
        ("EQWords.Import.importButton", [EQWords.Import.importButton]),
        ("EQWords.Import.skipped", [EQWords.Import.skipped]),
        ("EQWords.Import.title", [EQWords.Import.title]),
        ("EQWords.Outputs.cancel", [EQWords.Outputs.cancel]),
        ("EQWords.Outputs.forget", [EQWords.Outputs.forget]),
        ("EQWords.Outputs.forgetThis", [EQWords.Outputs.forgetThis]),
        ("EQWords.Outputs.others", [EQWords.Outputs.others]),
        ("EQWords.Outputs.rename", [EQWords.Outputs.rename]),
        ("EQWords.Outputs.renameTitle", [EQWords.Outputs.renameTitle]),
        ("EQWords.Picker.header", [EQWords.Picker.header]),
        ("EQWords.Picker.none", [EQWords.Picker.none]),
        ("EQWords.Picker.title", [EQWords.Picker.title]),
        ("EQWords.Picker.tryAgain", [EQWords.Picker.tryAgain]),
        ("EQWords.Preamp.header", [EQWords.Preamp.header]),
        ("EQWords.Presets.custom", [EQWords.Presets.custom]),
        ("EQWords.Presets.delete", [EQWords.Presets.delete]),
        ("EQWords.Presets.rename", [EQWords.Presets.rename]),
        ("EQWords.Presets.renameTitle", [EQWords.Presets.renameTitle]),
        ("EQWords.Presets.saveTitle", [EQWords.Presets.saveTitle]),
        ("EQWords.Presets.title", [EQWords.Presets.title]),
        ("EQWords.Profile.gitHub", [EQWords.Profile.gitHub]),
        ("EQWords.Profile.others", [EQWords.Profile.others]),
        ("EQWords.Screen.done", [EQWords.Screen.done]),
        ("EQWords.Screen.rename", [EQWords.Screen.rename]),
        ("EQWords.Screen.title", [EQWords.Screen.title]),
        ("EQWords.Tone.header", [EQWords.Tone.header]),
        ("EQWords.Tone.saveAsPreset", [EQWords.Tone.saveAsPreset]),
        ("EQWords.You.row", [EQWords.You.row]),
        ("EQWords.nowPlaying", [EQWords.nowPlaying]),
        ("EditAlbumPage.Words.applyTo", [0, 1, 3].map { EditAlbumPage.Words.applyTo(ticked: $0, of: 12) }),
        ("EditAlbumPage.Words.change", [EditAlbumPage.Words.change]),
        ("EditAlbumPage.Words.compare", [EditAlbumPage.Words.compare]),
        ("EditAlbumPage.Words.compareFullSize", [EditAlbumPage.Words.compareFullSize]),
        ("EditAlbumPage.Words.compareWithPressing", [EditAlbumPage.Words.compareWithPressing]),
        ("EditAlbumPage.Words.copyPath", [EditAlbumPage.Words.copyPath]),
        ("EditAlbumPage.Words.deselectAll", [EditAlbumPage.Words.deselectAll]),
        ("EditAlbumPage.Words.editLegend", [0, 1, 3].map(EditAlbumPage.Words.editLegend)),
        ("EditAlbumPage.Words.findReleases", [EditAlbumPage.Words.findReleases]),
        ("EditAlbumPage.Words.hideChanges", [EditAlbumPage.Words.hideChanges]),
        ("EditAlbumPage.Words.length", [EditAlbumPage.Words.length]),
        ("EditAlbumPage.Words.number", [EditAlbumPage.Words.number]),
        ("EditAlbumPage.Words.openAlbum", [EditAlbumPage.Words.openAlbum]),
        ("EditAlbumPage.Words.openRelease", [EditAlbumPage.Words.openRelease]),
        ("EditAlbumPage.Words.pressing", [EditAlbumPage.Words.pressing]),
        ("EditAlbumPage.Words.revert", [EditAlbumPage.Words.revert]),
        ("EditAlbumPage.Words.seeEveryTag", [EditAlbumPage.Words.seeEveryTag]),
        ("EditAlbumPage.Words.selectAll", [EditAlbumPage.Words.selectAll]),
        ("EditAlbumPage.Words.showChanges", [EditAlbumPage.Words.showChanges]),
        ("EditAlbumPage.Words.title", [EditAlbumPage.Words.title]),
        ("EditAlbumPage.Words.tracks", [EditAlbumPage.Words.tracks]),
        ("EditRelease.Words.itsFine", [EditRelease.Words.itsFine]),
        ("EditRelease.Words.itsLength", [EditRelease.Words.itsLength]),
        ("EditRelease.Words.show", [EditRelease.Words.show]),
        ("EditRelease.Words.showAllTracks", [EditRelease.Words.showAllTracks]),
        ("EditRelease.Words.showMore", [2, 7, 1_234].map(EditRelease.Words.showMore)),
        ("EditRelease.Words.yourFile", [EditRelease.Words.yourFile]),
        ("EditWords.album", [EditWords.album]),
        ("EditWords.artist", [EditWords.artist]),
        ("EditWords.changes", [EditWords.changes]),
        ("EditWords.chooseFolder", [EditWords.chooseFolder]),
        ("EditWords.chooseRelease", [EditWords.chooseRelease]),
        ("EditWords.close", [EditWords.close]),
        ("EditWords.compareCovers", [EditWords.compareCovers]),
        ("EditWords.cover", [EditWords.cover]),
        ("EditWords.discard", [EditWords.discard]),
        ("EditWords.fields", [EditWords.fields]),
        ("EditWords.keepEditing", [EditWords.keepEditing]),
        ("EditWords.lookAgain", [EditWords.lookAgain]),
        ("EditWords.menuItem", [EditWords.menuItem]),
        ("EditWords.needsALook", [EditWords.needsALook]),
        ("EditWords.pickOne", [EditWords.pickOne]),
        ("EditWords.release", [EditWords.release]),
        ("EditWords.savingCover", [EditWords.savingCover]),
        ("EditWords.title", [EditWords.title]),
        ("EditWords.whatApplyDoes", [EditWords.whatApplyDoes]),
        ("EditWords.whichFolder", [EditWords.whichFolder]),
        ("EditWords.year", [EditWords.year]),
        ("ErrorWords.forWhoever", [ErrorWords.forWhoever]),
        ("EventLog.clear", [EventLog.clear]),
        ("EventLog.clearView", [EventLog.clearView]),
        ("EventLog.columns", EventLog.columns),
        ("EventLog.copy", [EventLog.copy]),
        ("EventLog.label", EventLog.Shown.allCases.map(EventLog.label)),
        ("EventLog.title", [EventLog.title]),
        ("EventLog.tryAgain", [EventLog.tryAgain]),
        ("GetPageWords.openArtist", [GetPageWords.openArtist]),
        ("GetResults.cover", [GetResults.cover]),
        ("GetResults.discArt", [GetResults.discArt]),
        ("GetResults.label", GetResults.Kind.allCases.flatMap { (k: GetResults.Kind) in [GetResults.label(k, nil, trackCount: 12), GetResults.label(k, GetRun(kind: k, path: "x"), trackCount: 12)] }),
        ("GetResults.lyrics", [GetResults.lyrics]),
        ("Held.addForThem", [Held.addForThem]),
        ("Held.dismiss", [Held.dismiss]),
        ("Held.flagged", [Held.flagged]),
        ("Held.title", [Held.title]),
        ("InfoWords.done", [InfoWords.done]),
        ("InfoWords.title", [InfoWords.title]),
        ("LastfmWords.autoplay", [LastfmWords.autoplay]),
        ("LastfmWords.credit", [LastfmWords.credit]),
        ("LastfmWords.seeAll", [LastfmWords.seeAll]),
        ("LastfmWords.serverSettings", [LastfmWords.serverSettings]),
        ("LastfmWords.similarArtists", [LastfmWords.similarArtists]),
        ("LastfmWords.startRadio", [LastfmWords.startRadio]),
        ("LastfmWords.topSongs", [LastfmWords.topSongs]),
        ("LibraryCare.collection", [LibraryCare.collection]),
        ("LibraryCare.getMenu", [LibraryCare.getMenu]),
        ("LibraryCare.getShort", [LibraryCare.getShort(count: 3)]),
        ("LibraryCare.getting", BulkTargets.Kind.allCases.flatMap { (k: BulkTargets.Kind) in [LibraryCare.getting(k, BulkTargets.Run(total: 12, done: 2)), LibraryCare.getting(k, BulkTargets.Run(total: 12, done: 2, running: false))] }),
        ("LibraryCare.menuLabel", [LibraryCare.menuLabel]),
        ("LibraryCare.rescanLibrary", [LibraryCare.rescanLibrary]),
        ("LibraryCare.rescanTitle", [LibraryCare.rescanTitle]),
        ("LibraryCare.rescanning", [LibraryCare.rescanning]),
        ("LibraryCare.runsTitle", [LibraryCare.runsTitle, LibraryCare.runsTitle(bulk: true, audio: true),
                                   LibraryCare.runsTitle(bulk: false, audio: true)]),
        ("LibraryCare.startLabel", BulkTargets.Kind.allCases.map { LibraryCare.startLabel($0, count: 3) }),
        ("LibraryCare.stopShort", [false, true].map { LibraryCare.stopShort(stopping: $0) }),
        ("LibraryCare.title", [LibraryCare.title]),
        ("LibraryCare.toolbarStop", [false, true].map { LibraryCare.toolbarStop(BulkTargets.Run(total: 12, done: 2), stopping: $0) }),
        ("LibraryCare.tryAgain", [LibraryCare.tryAgain]),
        ("LibraryColumnWords.album", [LibraryColumnWords.album]),
        ("LibraryColumnWords.albums", [LibraryColumnWords.albums]),
        ("LibraryColumnWords.artist", [LibraryColumnWords.artist]),
        ("LibraryColumnWords.genre", [LibraryColumnWords.genre]),
        ("LibraryColumnWords.lastPlayed", [LibraryColumnWords.lastPlayed]),
        ("LibraryColumnWords.plays", [LibraryColumnWords.plays]),
        ("LibraryColumnWords.songs", [LibraryColumnWords.songs]),
        ("LibraryColumnWords.year", [LibraryColumnWords.year]),
        ("LibraryFollowWords.checkNow", [LibraryFollowWords.checkNow]),
        ("LibraryFollowWords.section", [LibraryFollowWords.section]),
        ("LibrarySwitchWords.cancelFind", [LibrarySwitchWords.cancelFind]),
        ("LibrarySwitchWords.done", [LibrarySwitchWords.done]),
        ("LibrarySwitchWords.orderTitle", [LibrarySwitchWords.orderTitle]),
        ("LibrarySwitchWords.refresh", [LibrarySwitchWords.refresh]),
        ("LibraryWords.seeAllMusic", [LibraryWords.seeAllMusic]),
        ("LibraryWords.sortLabel", [LibraryWords.sortLabel]),
        ("LibraryWords.tryAgain", [LibraryWords.tryAgain]),
        ("LyricsWords.lyrics", [LyricsWords.lyrics]),
        ("MBArtistPage.singlesAndEPs", [MBArtistPage.singlesAndEPs]),
        ("MBArtistPage.studioOnly", [MBArtistPage.studioOnly]),
        ("MacAlbumFacts.Words.added", [MacAlbumFacts.Words.added]),
        ("MacAlbumFacts.Words.album", [MacAlbumFacts.Words.album]),
        ("MacAlbumFacts.Words.format", [MacAlbumFacts.Words.format]),
        ("MacAlbumFacts.Words.length", [MacAlbumFacts.Words.length]),
        ("MacAlbumFacts.Words.more", [MacAlbumFacts.Words.more]),
        ("MacAlbumFacts.Words.number", [MacAlbumFacts.Words.number]),
        ("MacAlbumFacts.Words.plays", [MacAlbumFacts.Words.plays]),
        ("MacAlbumFacts.Words.properties", [MacAlbumFacts.Words.properties]),
        ("MacAlbumFacts.Words.quality", [MacAlbumFacts.Words.quality]),
        ("MacAlbumFacts.Words.size", [MacAlbumFacts.Words.size]),
        ("MacAlbumFacts.Words.title", [MacAlbumFacts.Words.title]),
        ("MacAlbumFacts.playlistTitle", Device.allCases.flatMap { (d: Device) in MacAlbumFacts.PlaylistColumn.allCases.map { MacAlbumFacts.playlistTitle($0, device: d) } }),
        ("MacDock.Words.goToArtist", [MacDock.Words.goToArtist]),
        ("MacDock.Words.playing", [MacDock.Words.playing]),
        ("MacDock.Words.tab", MacDock.Tab.allCases.map(MacDock.Words.tab)),
        ("MacDownloaded.removeAll", [MacDownloaded.removeAll]),
        ("MacDownloaded.title", Device.allCases.flatMap { (d: Device) in MacDownloaded.Tab.allCases.flatMap { (t: MacDownloaded.Tab) in MacDownloaded.Column.allCases.map { MacDownloaded.title($0, tab: t, device: d) } } }),
        ("MacGet.Words.heading", MacGet.Column.allCases.map(MacGet.Words.heading).filter { !$0.isEmpty }),
        ("MacGet.Words.requestsTab", MacGet.Tab.allCases.map(MacGet.Words.requestsTab)),
        ("MacGet.Words.showAll", [14, 1200].map(MacGet.Words.showAll)),
        ("MacGet.Words.sources", [MacGet.Words.sources]),
        ("MacMenu.Words.columns", [MacMenu.Words.columns]),
        ("MacMenu.Words.controls", [MacMenu.Words.controls]),
        ("MacMenu.Words.defaultOrder", [MacMenu.Words.defaultOrder]),
        ("MacMenu.Words.repeatMenu", [MacMenu.Words.repeatMenu]),
        ("MacMenu.Words.resetColumns", [MacMenu.Words.resetColumns]),
        ("MacMenu.Words.rowSize", [MacMenu.Words.rowSize]),
        ("MacSidebar.Words.library", [MacSidebar.Words.library]),
        ("MacSidebar.Words.manage", [MacSidebar.Words.manage]),
        ("MacSidebar.Words.playlists", [MacSidebar.Words.playlists]),
        ("MacSidebar.label", ([.requests, .allAlbums, .allArtists, .allSongs, .downloaded, .playlists, .settings] + LibraryPage.allCases.map { MacSidebar.Row.view($0) } + Managing.Tool.allCases.map { MacSidebar.Row.manage($0) }).map(MacSidebar.label)),
        ("ManagingWords.label", Managing.Tool.allCases.map(ManagingWords.label)),
        ("ManagingWords.title", [ManagingWords.title]),
        ("ManualSearch.search", [ManualSearch.search]),
        ("ManualSearch.title", [ManualSearch.title]),
        ("NavidromeGate.setUp", [NavidromeGate.setUp]),
        ("NavidromeGate.tryAgain", [NavidromeGate.tryAgain]),
        ("NeedsLook.title", [NeedsLook.title]),
        ("NeedsLook.tryAgain", [NeedsLook.tryAgain]),
        ("NeedsLookPage.back", [NeedsLookPage.back]),
        ("NeedsLookPage.issuesColumn", [NeedsLookPage.issuesColumn]),
        ("NeedsLookPage.markedFineWords", [NeedsLookPage.markedFineWords(3)]),
        ("NeedsLookPage.popUp", [NeedsLookPage.popUp(NeedsLook.Facet(id: nil, label: "", count: 3)), NeedsLookPage.popUp(NeedsLook.Facet(id: "no_release_id", label: "No release id", count: 1))]),
        ("NeedsLookWords.nextAlbum", [NeedsLookWords.nextAlbum]),
        ("NowPlayingTabs.Words.back", [NowPlayingTabs.Words.back]),
        ("NowPlayingTabs.Words.button", NowPlayingTabs.Button.allCases.compactMap(NowPlayingTabs.Words.button)),
        ("NowPlayingWords.close", [NowPlayingWords.close]),
        ("NowPlayingWords.goToAlbum", [NowPlayingWords.goToAlbum]),
        ("NowPlayingWords.info", [NowPlayingWords.info]),
        ("OwnPassword.change", [OwnPassword.change]),
        ("OwnPassword.changing", [OwnPassword.changing]),
        ("OwnPassword.title", [OwnPassword.title]),
        ("OwnPicture.Words.cancel", [OwnPicture.Words.cancel]),
        ("OwnPicture.Words.choose", [OwnPicture.Words.choose]),
        ("OwnPicture.Words.chooseFile", [OwnPicture.Words.chooseFile]),
        ("OwnPicture.Words.coverNow", [OwnPicture.Words.coverNow]),
        ("OwnPicture.Words.photoLibrary", [OwnPicture.Words.photoLibrary]),
        ("OwnPicture.Words.replace", [OwnPicture.Words.replace]),
        ("OwnPicture.Words.replaceTitle", [OwnPicture.Words.replaceTitle]),
        ("OwnPicture.Words.save", [OwnPicture.Words.save]),
        ("OwnPicture.Words.useTitle", [OwnPicture.Words.useTitle]),
        ("OwnPicture.Words.yourPicture", [OwnPicture.Words.yourPicture]),
        ("People.addTitle", [People.addTitle]),
        ("People.cancel", [People.cancel]),
        ("People.changing", [People.changing]),
        ("People.close", [People.close]),
        ("People.done", [People.done]),
        ("People.everyone", [People.everyone]),
        ("People.flipButton", [false, true].map { People.flipButton(PeoplePerson(id: "x", user: "x", admin: $0)) }),
        ("People.forget", [People.forget]),
        ("People.forgetEllipsis", [People.forgetEllipsis]),
        ("People.forgetting", [People.forgetting]),
        ("People.keepAsItIs", [People.keepAsItIs]),
        ("People.keepIt", [People.keepIt]),
        ("People.knownOnlyTitle", [People.knownOnlyTitle]),
        ("People.lock", [People.lock]),
        ("People.make", [People.make]),
        ("People.making", [People.making]),
        ("People.permissionsTitle", [People.permissionsTitle]),
        ("People.removing", [People.removing]),
        ("People.resetButton", [People.resetButton]),
        ("People.resetting", [People.resetting]),
        ("People.savePermissions", [People.savePermissions]),
        ("People.saving", [People.saving]),
        ("People.sharing", [People.sharing]),
        ("People.title", [People.title]),
        ("People.unlock", [People.unlock]),
        ("People.unlockTitle", [People.unlockTitle]),
        ("People.unlocking", [People.unlocking]),
        ("PinWords.allAlbums", [PinWords.allAlbums]),
        ("PinWords.allArtists", [PinWords.allArtists]),
        ("PinWords.cancel", [PinWords.cancel]),
        ("PinWords.done", [PinWords.done]),
        ("PinWords.edit", [PinWords.edit]),
        ("PinWords.pin", [PinWords.pin]),
        ("PinWords.pinned", [PinWords.pinned]),
        ("PinWords.unpin", [PinWords.unpin]),
        ("PlaylistDownloadWords.place", [PlaylistDownloadWords.place]),
        ("PlaylistPicture.Words.heading", [PlaylistPicture.Words.heading]),
        ("PlaylistPicture.Words.keyChecking", [PlaylistPicture.Words.keyChecking]),
        ("PlaylistPicture.Words.keyContinue", [PlaylistPicture.Words.keyContinue]),
        ("PlaylistPicture.Words.keyTitle", [PlaylistPicture.Words.keyTitle]),
        ("PlaylistPicture.Words.remove", [PlaylistPicture.Words.remove]),
        ("PlaylistWords.addToAPlaylist", [PlaylistWords.addToAPlaylist]),
        ("PlaylistWords.addToAPlaylistRow", [PlaylistWords.addToAPlaylistRow]),
        ("PlaylistWords.adding", [PlaylistWords.adding]),
        ("PlaylistWords.cancel", [PlaylistWords.cancel]),
        ("PlaylistWords.deletePlaylist", [PlaylistWords.deletePlaylist]),
        ("PlaylistWords.deletePlaylistAsks", [PlaylistWords.deletePlaylistAsks]),
        ("PlaylistWords.deleting", [PlaylistWords.deleting]),
        ("PlaylistWords.discard", [PlaylistWords.discard]),
        ("PlaylistWords.done", [PlaylistWords.done]),
        ("PlaylistWords.edit", [PlaylistWords.edit]),
        ("PlaylistWords.editPlaylist", [PlaylistWords.editPlaylist]),
        ("PlaylistWords.files", [PlaylistWords.files(2)]),
        ("PlaylistWords.keepEditing", [PlaylistWords.keepEditing]),
        ("PlaylistWords.keepIt", [PlaylistWords.keepIt]),
        ("PlaylistWords.newPlaylist", [PlaylistWords.newPlaylist]),
        ("PlaylistWords.newPlaylistRow", [PlaylistWords.newPlaylistRow]),
        ("PlaylistWords.newPlaylistTitle", [PlaylistWords.newPlaylistTitle]),
        ("PlaylistWords.play", [PlaylistWords.play]),
        ("PlaylistWords.playlistGroup", [PlaylistWords.playlistGroup]),
        ("PlaylistWords.saving", [PlaylistWords.saving]),
        ("PlaylistWords.shared", [PlaylistWords.shared]),
        ("PlaylistWords.sharedWithEveryone", [PlaylistWords.sharedWithEveryone]),
        ("PlaylistWords.songsHeading", [PlaylistWords.songsHeading]),
        ("PlaylistWords.tryAgain", [PlaylistWords.tryAgain]),
        ("PlaylistWords.yours", [PlaylistWords.yours]),
        ("Pressings.allPressings", [Pressings.allPressings]),
        ("Pressings.done", [Pressings.done]),
        ("Pressings.moreWords", [1, 3].map(Pressings.moreWords)),
        ("Pressings.notOnThisPressing", [Pressings.notOnThisPressing]),
        ("Pressings.picker", [Pressings.picker]),
        ("Pressings.tracklist", [Pressings.tracklist]),
        ("Pressings.tryAgain", [Pressings.tryAgain]),
        ("QueuePageWords.heading", ["Still to play", "Still to play, again"].map(QueuePageWords.heading)),
        ("QueuePickWords.cancel", [QueuePickWords.cancel]),
        ("RandomPullWords.playRandomAlbum", [RandomPullWords.playRandomAlbum]),
        ("ReplaceCopy.applyFirst", [ReplaceCopy.applyFirst]),
        ("ReplaceCopy.confirmAction", [ReplaceCopy.confirmAction]),
        ("ReplaceCopy.confirmCancel", [ReplaceCopy.confirmCancel]),
        ("ReplaceCopy.findAnother", [ReplaceCopy.findAnother]),
        ("ReplaceCopy.finding", [ReplaceCopy.finding]),
        ("ReplaceCopy.notNow", [ReplaceCopy.notNow]),
        ("ReplaceCopy.sourcesTitle", [ReplaceCopy.sourcesTitle]),
        ("RequestColumns.title", RequestColumns.Column.allCases.map(RequestColumns.title)),
        ("RequestWords.clearDone", [RequestWords.clearDone]),
        ("RequestWords.gettingAlbums", [RequestWords.gettingAlbums]),
        ("RequestWords.keepIt", [RequestWords.keepIt]),
        ("RequestWords.tab", [RequestWords.tab]),
        ("RequestWords.title", RequestSection.allCases.map(RequestWords.title)),
        ("RetagWords.apply", [RetagWords.apply]),
        ("RetagWords.askAgain", [RetagWords.askAgain]),
        ("RetagWords.coverOnly", [RetagWords.coverOnly(nil, art: ""), RetagWords.coverOnly(nil, art: "file")]),
        ("RetagWords.fine", [RetagWords.fine]),
        ("RetagWords.markingFine", [RetagWords.markingFine]),
        ("RetimeRun.button", [RetimeRun.button]),
        ("SavedAnswers.cancel", [SavedAnswers.cancel]),
        ("SavedAnswers.clearConfirm", [SavedAnswers.clearConfirm]),
        ("SearchTable.byHand", [SearchTable.byHand]),
        ("SearchTable.title", SearchTable.Column.allCases.map(SearchTable.title)),
        ("SearchWords.chip", SearchView.allCases.map(SearchWords.chip)),
        ("SearchWords.fold", SearchKind.allCases.flatMap { [SearchWords.fold($0, 1).button, SearchWords.fold($0, 3).button] }),
        ("SearchWords.libraryLate", [false, true].map { SearchWords.libraryLate([.artists: 3], personal: $0, text: "x").button ?? "" }),
        ("SearchWords.loading", [SearchWords.loading]),
        ("SearchWords.moreFromLibrary", [false, true].map { SearchWords.moreFromLibrary(personal: $0) }),
        ("SearchWords.section", SearchKind.allCases.map(SearchWords.section)),
        ("SearchWords.seeAll", [SearchWords.seeAll]),
        ("SearchWords.title", [SearchWords.title]),
        ("SearchWords.topResults", [SearchWords.topResults]),
        ("SearchWords.tryAgain", [SearchWords.tryAgain]),
        ("ServerSettings.discard", [ServerSettings.discard]),
        ("ServerSettings.save", [ServerSettings.save]),
        ("ServerSettings.saving", [ServerSettings.saving]),
        ("ServerSettings.title", [ServerSettings.title]),
        ("ServerSettings.tryAgain", [ServerSettings.tryAgain]),
        ("SettingsWords.changeAddress", [SettingsWords.changeAddress]),
        ("SettingsWords.changePassword", [SettingsWords.changePassword]),
        ("SettingsWords.check", [SettingsWords.check]),
        ("SettingsWords.checking", [SettingsWords.checking]),
        ("SettingsWords.downloadsList", [SettingsWords.downloadsList]),
        ("SettingsWords.openEQ", [SettingsWords.openEQ]),
        ("SettingsWords.showDownloaded", [SettingsWords.showDownloaded]),
        ("SettingsWords.whereTitle", [SettingsWords.whereTitle]),
        ("SettingsWords.whoTitle", [SettingsWords.whoTitle]),
        ("ShuffleWords.shuffle", [ShuffleWords.shuffle]),
        ("SongInfoWords.songInfo", [SongInfoWords.songInfo]),
        ("SongSearch.foldLabel", [["Live"], ["Compilation"], ["Live", "Compilation"]].map { (types: [String]) in SongSearch.foldLabel(types.map { SongAlbum(id: $0, title: $0, primaryType: "Album", secondaryTypes: [$0], kind: "", band: .other) }) }),
        ("SongWords.title", [false, true].map { SongWords.title(personal: $0) }),
        ("SourcesLook.close", [SourcesLook.close]),
        ("SourcesLook.sampleRate", [0, 44_100, 48_000, 96_000].map { SourcesLook.sampleRate(Double($0)).chip }),
        ("SourcesWords.cancel", [SourcesWords.cancel]),
        ("SourcesWords.clearFilters", [SourcesWords.clearFilters]),
        ("SourcesWords.disc", [1, 2].map(SourcesWords.disc)),
        ("SourcesWords.get", [SourcesWords.get]),
        ("SourcesWords.getTheAlbum", [SourcesWords.getTheAlbum]),
        ("SourcesWords.reasons", [SourcesWords.reasons(92)]),
        ("SourcesWords.search", [SourcesWords.search]),
        ("SourcesWords.searchAgain", [SourcesWords.searchAgain]),
        ("SourcesWords.title", [SourcesWords.title]),
        ("SourcesWords.tryAgain", [SourcesWords.tryAgain]),
        ("TagEditWords.apply", [TagEditWords.apply]),
        ("TagEditWords.disc", [1, 2].map(TagEditWords.disc)),
        ("TagEditWords.editTracks", [0, 1, 3].map(TagEditWords.editTracks)),
        ("TagEditWords.editingThese", [TagEditWords.editingThese(3)]),
        ("TagEditWords.saving", [TagEditWords.saving]),
        ("TagEditWords.title", [TagEditWords.title]),
        ("TagEditWords.undo", [TagEditWords.undo]),
        ("TagEditWords.whatWouldChange", [TagEditWords.whatWouldChange]),
        ("TrackInspector.editThis", [TrackInspector.editThis]),
        ("TrackInspector.pictures", [TrackInspector.pictures]),
        ("TrackInspector.rawTitle", [TrackInspector.rawTitle(AlbumFile(raw: [["TITLE", "x"]]))]),
        ("TurntableDebugRows.trialButton", [false, true].map { TurntableDebugRows.trialButton(running: $0) }),
        ("TurntableWords.menuBackToNormal", [TurntableWords.menuBackToNormal(1.5)]),
        ("UnreachedLines.changeAddress", [UnreachedLines.changeAddress]),
        ("UnreachedLines.tryAgain", [UnreachedLines.tryAgain]),
        ("UpNextWords.clear", [UpNextWords.clear]),
        ("UpNextWords.done", [UpNextWords.done]),
        ("UpNextWords.edit", [UpNextWords.edit]),
        ("UpNextWords.history", [UpNextWords.history]),
        ("UpNextWords.playingNext", [UpNextWords.playingNext]),
        ("UpNextWords.removeItem", [UpNextWords.removeItem]),
        ("UpNextWords.shuffle", [UpNextWords.shuffle]),
        ("UpNextWords.tryAgain", [UpNextWords.tryAgain]),
        ("Whose.button", AlbumMine.Action.allCases.flatMap { (a: AlbumMine.Action) in [false, true].map { Whose.button(a, busy: $0) } }),
        ("Whose.placeholderButton", [Whose.placeholderButton]),
        ("YouWords.about", [YouWords.about]),
        ("YouWords.account", [YouWords.account]),
        ("YouWords.changeAddress", [YouWords.changeAddress]),
        ("YouWords.debug", [YouWords.debug]),
        ("YouWords.playback", [YouWords.playback]),
        ("YouWords.thisDevice", Device.allCases.map(YouWords.thisDevice)),
        ("YouWords.title", [YouWords.title]),
    ]

    /// Listed by hand: words the apps title that reach the drawing through an instance or a local (an enum's label, a
    /// row's words, a flow's state, a component's argument), which tests/test_ios_title_case.py can't follow from the
    /// source - each by the Core name that makes it, with samples of what it makes. A new one is added here by hand.
    static let byHand: [(String, [String])] = [
        ("AlbumEdit.Part.label", AlbumEdit.Part.allCases.map(\.label)),
        ("AlbumOrder.words", AlbumOrder.allCases.map(\.words)),
        ("AlbumSort.label", AlbumSort.allCases.map(\.label)),
        ("ArtistOrder.label", ArtistOrder.allCases.map(\.label)),
        ("AudioCheck.Group.title", AudioCheck.Group.allCases.map(\.title)),
        ("AudioCheck.label", [AudioCheck.label]),
        ("CandidateSort.label", CandidateSort.allCases.map(\.label)),
        ("DownloadChoice.label", DownloadChoice.allCases.map(\.label)),
        ("EQWords.Correction.find", [EQWords.Correction.findHeadphones, EQWords.Correction.chooseOne]),
        ("EditAlbumPage.Shown.label", EditAlbumPage.Shown.allCases.map(\.label)),
        ("FormatPreference.label", FormatPreference.allCases.map(\.label)),
        ("GetMode.label", GetMode.allCases.map(\.label)),
        ("InfoTab.label", InfoTab.allCases.map(\.label)),
        ("LibraryMenuItem.words", [false, true].flatMap { (p: Bool) in ([.shuffle(.ready), .downloaded, .refresh, .editOrder] + AlbumScope.allCases.map { LibraryMenuItem.albums($0) }).map { (item: LibraryMenuItem) in item.words(personal: p) } }),
        ("MacDock.Words.heading", (MacDock.Selected.allCases.map { MacDock.Subject.selected($0) } + [.playing]).compactMap(MacDock.Words.heading)),
        // (U5c) the Mac's Sort pop-ups' foot item and face while a header's Mac-only order is the order: its column's
        // title (the Core words the list titles) and its direction's words - one of each list's
        ("MacListOrders.foot", [MacListOrders.foot(LibraryColumnWords.album, .text, .descending),
                                MacListOrders.foot(LibraryColumnWords.lastPlayed, .date, .ascending),
                                MacListOrders.foot(ArtistPageFacts.Words.inYourLibrary,
                                                   MacListOrders.Discography.kinds["inYourLibrary"] ?? .text, .descending),
                                MacListOrders.foot(ArtistPageFacts.Words.inYourLibrary,
                                                   MacListOrders.Discography.kinds["inYourLibrary"] ?? .text, .ascending)]),
        ("MacMenu.words", MacMenu.Command.allCases.map { MacMenu.words($0, MacMenu.State()) }),
        // (U4b) File's ⌘S as the editor's foot words it: Release's Apply, Tags' Apply to N Tracks
        ("MacMenu.words (an editor's)", [MacMenu.Apply.release(open: true), .tags(ticked: 3, of: 12, open: true)].map {
            MacMenu.words(.saveChanges, MacMenu.State(editor: MacMenu.Editor(tabs: AlbumEdit.Part.allCases, shown: .tags,
                                                                             apply: $0)))
        }),
        ("Normalization.label", Normalization.allCases.map(\.label)),
        ("QualityFloor.label", QualityFloor.allCases.map(\.label)),
        ("RequestFilter.label", RequestFilter.allCases.map(\.label)),
        ("SearchTable.Action.words", SearchTable.Action.allCases.map(\.words)),
        ("StorageLimit.label", StorageLimit.allCases.map(\.label)),
        ("TurntableWords.lookCover", [TurntableWords.lookCover]),
        ("TurntableWords.lookTurntable", [TurntableWords.lookTurntable]),
        ("repeatLabel", Repeat.allCases.map(repeatLabel)),
        // (Title Case, after review) the rest of them: Album info's link rows (AlbumInfoView's `.link` - App Design's
        // ruled table) and its groups' legends
        ("AlbumInfoRow.label (.link)", AlbumInfo.musicBrainz(
            album: Album(id: "x", musicBrainzId: ""),
            store: StoreAlbum(releaseMbid: "11111111-2222-3333-4444-555555555555",
                              releaseGroupMbid: "66666666-7777-8888-9999-000000000000"),
            files: nil).filter { (row: AlbumInfoRow) in row.style == .link }.map(\.label)),
        ("AlbumInfoWords.albumTitle", [AlbumInfoWords.albumTitle]),
        ("AlbumInfoWords.musicBrainzTitle", [AlbumInfoWords.musicBrainzTitle]),
        ("AlbumInfoWords.qualityTitle", [AlbumInfoWords.qualityTitle]),
        ("AlbumInfoWords.releaseTitle", [AlbumInfoWords.releaseTitle]),
        ("AlbumInfoWords.serverTitle", [AlbumInfoWords.serverTitle]),
        // Credits: the legends (block.legend), the Mac's heads (block.head), "N more credits", the ways on
        // (CreditsAction.words)
        ("CreditsWords.credits", [CreditsWords.credits]),
        ("CreditsWords.onThisSong", [CreditsWords.onThisSong]),
        ("CreditsWords.onTheAlbum", [CreditsWords.onTheAlbum]),
        ("CreditsWords.bandIn", [CreditsWords.bandIn(1980)]),
        ("CreditsWords.bandsMembers", [CreditsWords.bandsMembers]),
        ("CreditsWords.songsOwn", [CreditsWords.songsOwn]),
        ("CreditsWords.albumsOwn", [CreditsWords.albumsOwn]),
        ("CreditsWords.more", [1, 3].map(CreditsWords.more)),
        ("CreditsWords.addThem", [CreditsWords.addThem]),
        ("CreditsWords.chooseRelease", [CreditsWords.chooseRelease]),
        // Requests: a row's ways on (RequestAction.words, a card's next and again), the cancel's action
        ("RequestWords.anotherSource", [0, 2].map(RequestWords.anotherSource)),
        ("RequestWords.tryingAnother", [RequestWords.tryingAnother]),
        ("RequestWords.sameSource", [RequestWords.sameSource]),
        ("RequestWords.tryingSame", [RequestWords.tryingSame]),
        // (F4c) the answers to a download that replaces a copy, and their words while on their way
        ("ReplaceCopy.Button.label", replaceButtons.map(\.label)),
        ("ReplaceCopy.Button.busy", replaceButtons.map(\.busy)),
        ("RequestColumns.play", [RequestColumns.play]),
        ("RequestColumns.open", [RequestColumns.open]),
        ("CancelWords.action", [PerPerson.cancelDefault.action,
                                PerPerson.cancelWords(mine: true, shared: true, requestedBy: nil).action,
                                PerPerson.cancelWords(mine: true, shared: true, requestedBy: ["ethan"]).action]),
        // People: a row's changes (People.Action.label)
        ("People.Action.label", [false, true].flatMap { (admin: Bool) in
            People.actions(PeopleFlowTests.ethan(admin: admin)).map(\.label) }),
        // Getting albums: Sources' chips, the store line's buttons
        ("GetSettings.Chip.label", GetSettings.chips(.kbps320, SourceFilters()).map(\.label)),
        ("StoreWords.join", [StoreWords.join]),
        ("StoreWords.joining", [StoreWords.joining]),
        ("StoreWords.add", [StoreWords.add]),
        ("StoreWords.adding", [StoreWords.adding]),
        ("SearchMore.button", SearchKind.allCases.map(SearchMore.button)),
        // the EQ: a filter's page title, the name sheets' buttons, Export's items
        ("EQWords.Editor.title", [1, 2].map(EQWords.Editor.title)),
        ("EQWords.Outputs.save", [EQWords.Outputs.save]),
        ("EQWords.Presets.save", [EQWords.Presets.save]),
        ("EQWords.Presets.cancel", [EQWords.Presets.cancel]),
        ("EQWords.Export.Item.words", Device.allCases.flatMap { (device: Device) in
            EQWords.Export.items(device).flatMap { $0 }.map(\.words) }),
        // the Library: a page's title, the layout's switch, the Songs page's Shuffle
        ("LibraryWords.title", [false, true].flatMap { (p: Bool) in AlbumScope.allCases.map { LibraryWords.title($0, personal: p) } }),
        ("LibrarySwitchWords.showAsList", [LibrarySwitchWords.showAsList]),
        ("LibrarySwitchWords.showAsGrid", [LibrarySwitchWords.showAsGrid]),
        ("LibrarySwitchWords.shuffleDownloads", [LibrarySwitchWords.shuffleDownloads]),
        ("ShuffleWords.gettingReady", [ShuffleWords.gettingReady]),
        // Edit album: Release's comparison's sides, a track's groups and Tags' sections, Needs a look's Skip
        ("RetagWords.compareCurrent", [RetagWords.compareCurrent]),
        ("RetagWords.compareFromThis", [RetagWords.compareFromThis]),
        ("RetagWords.compareFromTagged", [RetagWords.compareFromTagged]),
        ("TrackInspector.Group", TrackInspector.Group.allCases.map(\.rawValue)),
        ("TagEdit.sections", TagEdit.sections.map(\.title)),
        ("NeedsLookWords.skip", [NeedsLookWords.skip]),
        // looking after deadwax: Library care's Get, Look after the library's Show all, a re-time running, saved
        // answers' Clear
        ("LibraryCare.label", BulkTargets.Kind.allCases.map(LibraryCare.label)),
        ("Held.showLabel", [false, true].compactMap { Held.showLabel(all: $0, count: Held.shown + 6) }),
        ("RetimeRun.runningLabel", [RetimeRun.runningLabel(done: 3, total: 60), RetimeRun.runningLabel(done: 0, total: 0)]),
        ("SavedAnswers.clear", [SavedAnswers.clear]),
        ("SavedAnswers.clearingLabel", [SavedAnswers.clearingLabel]),
        ("ServerSettings.revertLabel", [ServerSettings.revertLabel]),
        // signing in and out, an artist's other pictures
        ("SignInWords.signIn", [SignInWords.signIn]),
        ("SignInWords.signingIn", [SignInWords.signingIn]),
        ("SignOutRow.label", { () -> [String] in
            var row = SignOutRow()
            let idle = row.label
            _ = row.press()
            return [idle, row.label]
        }()),
        ("ArtistManageWords.useAnother", [1, 3].map(ArtistManageWords.useAnother)),
        // (After the review) the rest of what the titled-sites list (tests/fixtures/ios_titled_sites.txt) found the
        // apps titling through an instance or a local, each by the Core name that makes it
        ("AlbumInfoWords.deviceTitle", Device.allCases.map(AlbumInfoWords.deviceTitle)),
        ("ArtistManageWords.slotPictures", [1, 3].map(ArtistManageWords.slotPictures)),
        ("EQWords.Correction.value", Self.correctionValues),
        ("EQWords.shortSetting", Self.shortSettings),
        ("EQWords.Presets.yours", [EQWords.Presets.yours]),
        ("GetPageWords.number", [GetPageWords.number]),
        ("GetPageWords.title", [GetPageWords.title]),
        ("GetPageWords.againstUsual", [GetPageWords.againstUsual]),
        ("GetPageWords.length", [GetPageWords.length]),
        ("NeedsLook.show", [NeedsLook.show]),
        ("RequestColumns.cancel", ["Cancel", "Leave"]),
        ("Shelf.noYear", [Shelf.noYear]),
        ("AlbumTime.dateUnknown", [AlbumTime.dateUnknown]),
        ("AlbumTime.month", [AlbumTime.month(1_709_251_200_000)]),
        ("SourcesLook.SampleRate.label", SourcesLook.sampleRates.map(\.label)),
        ("TurntableDebugRows.recordingRow", Self.recordingActions),
        ("TurntableDebugRows.recordAgain", Self.recordAgain),
        ("InfoDebug.sections (titles)", ["The file", "Sent to this device",
                                         InfoDebug.fieldsSection(songID: "x", album: nil).title]),
        // made by the server and listed as it makes them (tests/test_ios_title_case.py holds each list to src/): an
        // artist image's slot (src/artists.py's KIND_LABELS), a song's written credits (src/credits.py's writing)
        ("ArtistImageKind.label (the server's)", ["Square image", "Banner", "Background", "Logo", "Wide image", "Clear art"]),
        ("CreditsLine.label (the server's written lines)", ["Written by", "Music by", "Words by"]),
    ]

    /// (F3a) A check under way: 3 albums of 212 done.
    static let checkRun: AudioCheck.Run = {
        var run = AudioCheck.start(212)
        run.done = 3
        return run
    }()

    /// The EQ's correction as its row reports it, where it is the choice's own words: None, Pasted, Your own filters.
    static let correctionValues: [String] = {
        let file = EQCorrection(kind: .file, name: "", nextFilterID: 1, filters: [])
        let built = EQCorrection(kind: .built, name: "", nextFilterID: 1, filters: [])
        return [nil, file, built].map { (c: EQCorrection?) -> String in EQWords.Correction.value(c) }
    }()

    /// An output's short setting with no tone's name in it: Off, Flat, AutoEq, From a file, Your filters.
    static let shortSettings: [String] = {
        let kinds: [EQCorrection.Kind] = [.autoeq, .file, .built]
        let corrected = kinds.map { (kind: EQCorrection.Kind) -> EQOutputSetting in
            eqOutput(on: true, correction: EQCorrection(kind: kind, name: "x", nextFilterID: 1, filters: []))
        }
        let outputs = [eqOutput(on: false, correction: nil), eqOutput(on: true, correction: nil)] + corrected
        return outputs.map { (output: EQOutputSetting) -> String in EQWords.shortSetting(output, in: EQSettings()) }
    }()

    /// Debug's Recording row's buttons: Record 20 s, Save the recording (1.2 MB) - and Record 20 s again.
    static let recordingActions: [String] = {
        let saved = DeckRecordingStatus.saved(seconds: 20, bytes: 1_258_291, name: "deck.wav")
        let states: [DeckRecordingStatus] = [.idle, saved]
        return states.compactMap { (state: DeckRecordingStatus) -> String? in
            TurntableDebugRows.recordingRow(state, turntable: true).action
        }
    }()
    static let recordAgain: [String] = {
        let saved = DeckRecordingStatus.saved(seconds: 20, bytes: 1_258_291, name: "deck.wav")
        return [TurntableDebugRows.recordAgain(saved, turntable: true)].compactMap { $0 }
    }()

    /// (F4c) Every answer's button a download that replaces a copy can have: a copy held's, one paused's, one stopped's.
    static let replaceButtons: [ReplaceCopy.Button] = {
        let held = JobReplaces(state: .held, answers: [.replace, .another, .keep])
        let paused = JobReplaces(state: .paused, answers: [.replace])
        let stopped = JobReplaces(state: .stopped, answers: [.finish])
        return [held, paused, stopped].flatMap { (replaces: JobReplaces) -> [ReplaceCopy.Button] in
            ReplaceCopy.buttons(replaces)
        }
    }()

    /// An output's setting, for the EQ's short setting: its correction and its tone.
    static func eqOutput(on: Bool, correction: EQCorrection?, tone: EQTone = .preset("flat")) -> EQOutputSetting {
        EQOutputSetting(key: "k", type: .bluetoothA2DP, uid: "u", name: "Sennheiser HD 600", renamed: nil, seen: "",
                        suggestion: nil, on: on, correction: correction, tone: tone, preamp: .automatic)
    }

    /// The apps' own words, drawn titled: written in the apps rather than in Core, so listed here as the apps have
    /// them (tests/test_ios_title_case.py holds each to the apps' source).
    static let appsOwn: [(String, [String])] = [
        ("App: AppTab.title", ["Library", SearchWords.title, RequestWords.tab, YouWords.title]),
        ("App: MacPeopleWords", ["Person", "Role", "Last signed in"]),
        ("App: PeopleRevert.label", ["Revert"]),
        ("App: People's Add (the Mac)", [People.addTitle + "\u{2026}"]),
        ("App: Settings' Debug (the Mac)", [YouWords.debug + "\u{2026}"]),
        ("App: ServerAddressView", ["deadwax's address", "Check", "Checking\u{2026}"]),
        ("App: DebugView", ["Library", "deadwax", "Check", "Checking\u{2026}", "Test sounds", "All downloaded", "Download all 3",
                            "Remove the downloads", "Hi-res", "Looking\u{2026}", "Find a 24/192 FLAC", "Look again", "Playing",
                            "Turntable", "Engine log", "Copy", "Copied", "Downloads"]),
        ("App: VisualizerDebugSection", ["Visualizer", "Show visualizer\u{2026}"]),
    ]

    /// Drawn with a name in it: the template's words titled around the name, which comes out byte for byte.
    static var named: [(String, String, (String) -> String)] { [
        // (A4b) the Mac's headings over what the artist's own search found, the words as typed
        ("ArtistFindWords.albumsFor", "back", { ArtistFindWords.albumsFor($0) }),
        ("ArtistFindWords.songsFor", "back", { ArtistFindWords.songsFor($0) }),
        ("ArtistManageWords.moveItem", "Wilco", { ArtistManageWords.moveItem($0) }),
        ("EQWords.Picker.suggested", "Sennheiser HD 600", { EQWords.Picker.suggested($0) }),
        ("EQWords.Profile.use", "Sennheiser HD 600", { EQWords.Profile.use($0) }),
        ("EQWords.Profile.used", "Sennheiser HD 600", { EQWords.Profile.used($0) }),
        ("People.removeButton", "alex", { People.removeButton($0) }),
        ("People.resetTitle", "alex", { People.resetTitle($0) }),
        // a setting's revert: the environment's value is the setting's, kept (ServerSettings.revertTitled)
        ("ServerSettings.revertLabel", "http://navidrome:4533", { ServerSettings.revertLabel + " (\($0))" }),
        // (after review) the EQ's short setting with a tone: the correction's words titled, the preset's name kept
        ("EQWords.shortSetting", "Late night", { (name: String) -> String in
            EQWords.shortSetting(Self.eqOutput(on: true, correction: EQCorrection(kind: .built, name: "", nextFilterID: 1,
                                                                                 filters: []), tone: .yours("p1")),
                                 in: EQSettings(presets: [EQYourPreset(id: "p1", name: name, gains: EQGraphic.flat)])) }),
    ] }

    static func table() -> String {
        var out = "# Title Case: was -> now\n\n"
        out += "Generated by TitleCaseTableTests (`DEADWAX_WORDS_WRITE=titlecase`): every Core word the apps draw as a "
        out += "heading, a button or a menu item, as Core holds it (the web's sentence case) and as the apps draw it "
        out += "(TitleCase). A name in a template is shown as it was given, kept byte for byte. After the words the "
        out += "guard finds by name come those listed by hand (reached through an instance or a local), then the apps' "
        out += "own (\"App: …\"), then the templates with a name.\n\n"
        out += "A function's words are shown by sample calls. Two lists are the server's own, written here as it makes "
        out += "them: an artist image's slots and a song's written credits. Every place the apps title words is listed, "
        out += "with the entry here that holds its words, in tests/fixtures/ios_titled_sites.txt.\n\n"
        out += "Not in it: server settings' choices and group names, which arrive from the server and are titled by the "
        out += "same function where they are drawn (marked \"left out\" in that list).\n\n"
        out += "| word | was | now |\n| --- | --- | --- |\n"
        func cell(_ s: String) -> String {
            s.replacingOccurrences(of: "|", with: "\\|").replacingOccurrences(of: "\n", with: "\\n")
        }
        for (name, words) in words + byHand + appsOwn {
            var seen = Set<String>()
            for each in words where !each.isEmpty && seen.insert(each).inserted {
                out += "| \(name) | \(cell(each)) | \(cell(each.titled)) |\n"
            }
        }
        for (name, sample, template) in named {
            out += "| \(name) | \(cell(template(sample))) | \(cell(TitleCase.named(sample, template))) |\n"
        }
        return out
    }

    @Test func theTableIsCommitted() throws {
        let made = Self.table()
        if ProcessInfo.processInfo.environment["DEADWAX_WORDS_WRITE"] == "titlecase" {
            try Data(made.utf8).write(to: Fixtures.checkout.appendingPathComponent("words/titlecase.md"))
        }
        let kept = String(decoding: try Fixtures.data("words/titlecase.md"), as: UTF8.self)
        #expect(made == kept)
    }

    @Test func everyNamedWordKeepsItsName() {
        for (_, sample, template) in Self.named {
            #expect(TitleCase.named(sample, template).contains(sample))
        }
    }

    /// (After review) A setting's revert is drawn by ServerSettings.revertTitled: the table's template row is it, and
    /// the environment's value comes out as it is set - "(false)" never "(False)" - with nothing after a bare revert.
    @Test func aRevertKeepsTheEnvironmentsValue() {
        let label = ServerSettings.revertLabel
        #expect(ServerSettings.revertTitled(label + " (http://navidrome:4533)")
                == TitleCase.named("http://navidrome:4533") { label + " (\($0))" })
        #expect(ServerSettings.revertTitled(label + " (http://navidrome:4533)")
                == "Revert to the Environment (http://navidrome:4533)")
        #expect(ServerSettings.revertTitled(label + " (false)") == "Revert to the Environment (false)")
        #expect(ServerSettings.revertTitled(label) == "Revert to the Environment")
        // a revert's own words, never "(false)" raised as the last word would be
        #expect((label + " (false)").titled == "Revert to the Environment (False)")
    }

    /// The link rows App Design's table rules titled (a row that only goes somewhere is a button).
    @Test func albumInfosLinkRowsAreTitled() {
        let links = Self.byHand.first { $0.0 == "AlbumInfoRow.label (.link)" }?.1 ?? []
        #expect(links == ["This pressing on MusicBrainz", "Every pressing on MusicBrainz"])
        #expect(links.map(\.titled) == ["This Pressing on MusicBrainz", "Every Pressing on MusicBrainz"])
    }
}
