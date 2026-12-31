import Foundation
import Testing
@testable import DeadwaxCore

/// The Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): what Core says and does with `Device.tv`. Only
/// the words its screens show are the TV's own; every other word that names the device still says the phone's to it,
/// and the notes list each place.
@Suite struct AppleTVTests {
    /// Its words, by name: what its screens show that names the device, or could.
    static func shown() throws -> [(String, String)] {
        let server = try ServerAddress.parse("http://192.168.1.20:8090").get()
        let none = APIFailure.NoAnswer(server: server, method: "GET", path: "/deadwax/me", reason: "Offline.", device: .tv)
        let signedOut = CheckReport(health: .success(Health(status: "ok", version: nil, poller: nil)), who: .needsSignIn)
        let banners = [Reach.noNetwork, .unreachable].compactMap { DownloadWords.banner($0, device: .tv) }
        return [
            ("DownloadWords.banner", banners.map { "\($0.line). \($0.more)" }.joined(separator: " ")),
            ("unreachableWords", unreachableWords(server, reason: "The request timed out.", device: .tv)),
            ("unreachableWords(no reason)", unreachableWords(server, reason: nil, device: .tv)),
            ("APIFailure.offline", APIFailure.offline(none).words),
            ("APIFailure.timeout", APIFailure.timeout(none).words),
            ("AddressWords.footer", AddressWords.footer(.tv)),
            ("CheckReport.lines", signedOut.lines(.tv).joined(separator: " ")),
            ("SettingsWords.kept", SettingsWords.kept(.tv)),
            ("DebugWords.footer", DebugWords.footer(version: "0.13 (13)", device: .tv)),
            ("DownloadWords.notHereUnreached", DownloadWords.notHereUnreached(.tv)),
            ("DownloadWords.stoppedNotHere", DownloadWords.stoppedNotHere(.tv)),
            ("PlayerWords.words", PlayerWords.Failure.allCases.map(PlayerWords.words).joined(separator: " ")),
            ("Resume.label", Resume.label(for: .tv)),
            // T1's (its Settings tab is the app's own page, as the phone's is)
            ("YouWords.changeAddress", YouWords.changeAddress),
            ("SignOutRow.footnote", SignOutRow.footnote(user: "sam")),
            ("ArtistWords", [ArtistWords.artists, ArtistWords.noArtists, ArtistWords.noArtistsOfYours].joined(separator: " ")),
            ("ErrorWords.artistGone", ErrorWords.artistGone),
            ("LastfmWords", LastfmWords.topSongs + " " + LastfmWords.credit),
            ("ArtistPage.playsLine", ArtistPage.playsLine(albums: 3, inHand: 2, settled: true)),
            ("Home", [TVWords.home, PinWords.pinned, PinWords.artist, LibraryWords.recentlyAdded,
                      TVWords.recentlyPlayed].joined(separator: " ")),
            ("Playlists", (PlaylistGroup.allCases.map(TVWords.heading)
                + [TVWords.playlistEmpty, PlaylistWords.playlistsEmpty, PlaylistWords.offlineList, PlaylistWords.offlinePage,
                   PlaylistWords.playlistGone, PlaylistWords.listFailed(""), PlaylistWords.openFailed(""),
                   PlaylistWords.refreshFailed(""), PlaylistRules.hiddenWords(2)]).joined(separator: " ")),
            ("Search", [TVWords.searchField(collection: false), TVWords.searchField(collection: true), SearchWords.title,
                        SearchWords.nothing(.all, "wil"), SearchWords.checkSpelling, SearchWords.offline,
                        SearchWords.searching(personal: true), SearchWords.searching(personal: false),
                        SearchWords.tryAgain].joined(separator: " ")),
            ("Info", ([InfoWords.title, AboutFactWords.theSong, AboutFactWords.format, AboutFactWords.size] + TVInfo.facts
                + CreditsAsk.State.told.compactMap { CreditsBlock.phone($0, canEdit: false, opened: true) }
                    .flatMap { [$0.legend, $0.note] }).joined(separator: " ")),
            ("Settings", settings()),
            ("The sign-in", [SignInWords.title, SignInWords.lede, SettingsWords.addressExample, TVWords.address, TVWords.name,
                             SignInWords.password, SignInWords.signIn, SettingsWords.checking,
                             TVWords.answered("3.0.19")].joined(separator: " ")),
        ]
    }

    /// Every row's words, signed in and with logins off, for each choice of Normalization, the Home Screen's row on and off.
    static func settings() -> String {
        var said = [TVWords.signOutAsks, TVWords.cancel, SignOutRow.unreached] + TVSettingsLines.Group.allCases.map(\.title)
            + TVWords.outputFacts(rate: 48000, buffer: 0.02, song: nil, failure: "none")
        for me in [Me(user: "sam", admin: false, auth: "on", version: "3.0.19"), Me(user: "local", admin: true, auth: "off")] {
            for choice in Normalization.allCases {
                let lines = TVSettingsLines(me: me, you: YouLines(me: me, failed: false, access: Access(me: me)),
                                            homeScreen: choice == .default, signOut: SignOutRow(), normalization: choice, app: "0.13 (13)")
                for line in TVSettingsLines.Group.allCases.flatMap(lines.rows).map(lines.line) {
                    said += [line.label, line.value] + line.says
                }
            }
        }
        return said.joined(separator: " ")
    }

    @Test func nothingItsScreenShowsSaysThePhonesWords() throws {
        for (name, word) in try Self.shown() {
            let phones = word.range(of: #"(?i)\b(i?phones?|ios|ipad|mac|macos|app switcher|cellular|mobile data|airplane mode|settings|tap(s|ped|ping)?|click(s|ed|ing)?|finger)\b"#,
                                    options: .regularExpression)
            #expect(phones == nil, "\(name): \(word)")
        }
    }

    @Test func itIsCalledAnAppleTV() throws {
        #expect(Device.tv.noun == "Apple TV" && Device.tv.this == "This Apple TV")
        #expect(DebugWords.footer(version: "0.13 (13)", device: .tv) == "deadwax for Apple TV 0.13 (13)")
        #expect(DebugWords.footer(version: "0.13 (13)", device: .iPhone) == "deadwax for iPhone 0.13 (13)")
        #expect(DebugWords.footer(version: "0.13 (13)", device: .mac) == "deadwax for Mac 0.13 (13)")
        #expect(SettingsWords.kept(.tv) == "Your sign-in is kept in this Apple TV's Keychain - never your password.")
    }

    /// tvOS asks nobody about the local network and has no setting for it (Apple's TN3179), so its words never send
    /// anyone to one: they name the address, the reason, and what to look at.
    @Test func itsNetworkWordsNameNoSettingItHasnt() throws {
        let server = try ServerAddress.parse("http://192.168.1.20:8090").get()
        #expect(unreachableWords(server, reason: "Offline.", device: .tv) == "Couldn't reach deadwax at "
            + "http://192.168.1.20:8090. (Offline.) Is the Apple TV on your home network, and is deadwax running?")
        #expect(AddressWords.footer(.tv) == "The address you open deadwax at, by IP or by name.")
        for device in [Device.iPhone, .mac] {
            #expect(AddressWords.footer(device).hasPrefix(AddressWords.footer(.tv) + " The first time, "))
        }
    }

    /// T2's rule for losing deadwax: the queue waits at the song it was lost on. The phone's and the Mac's answers are what
    /// they were, one for one, in every case there is.
    @Test func aQueueWaitsForDeadwaxOnTheAppleTVAlone() {
        #expect(Device.allCases.filter(OfflinePlay.waits(on:)) == [.tv])
        for intends in [true, false] {
            for flag in [true, false] {
                for chosen in [true, false] {
                    let today: PlayerWords.AfterFailure = intends && flag && !chosen ? .skip : .stop
                    for device in [Device.iPhone, .mac] {
                        #expect(OfflinePlay.after(intendsToPlay: intends, hereAfter: flag, chosen: chosen, device: device) == today)
                    }
                    #expect(OfflinePlay.after(intendsToPlay: intends, hereAfter: flag, chosen: chosen, device: .tv) == .stop)
                }
                for failure in PlayerWords.Failure.allCases {
                    let after = { (device: Device) -> PlayerWords.AfterFailure in
                        PlayerWords.afterEngineFailure(failure, intendsToPlay: intends, retried: flag, device: device)
                    }
                    let today = failure == .signedOut || failure == .other
                        ? .stop : PlayerWords.afterFailure(failure, intendsToPlay: intends, retried: flag)
                    #expect(after(.iPhone) == today && after(.mac) == today)
                    //? a connection dropped twice is all that differs: a song that can't be read is still passed over
                    #expect(after(.tv) == (failure == .network && flag ? .stop : today), "\(failure) \(intends) \(flag)")
                }
            }
        }
        #expect(DownloadWords.stoppedNotHere(.tv) == "deadwax can't be reached - press Play to try again.")
        #expect(DownloadWords.stoppedNotHere(.iPhone) == "Not on this phone - it plays once deadwax is back.")
        #expect(DownloadWords.stoppedNotHere(.mac) == "Not on this Mac - it plays once deadwax is back.")
    }

    /// It keeps no songs of its own yet, so out of reach it never says it shows what it has.
    @Test func outOfReachItPromisesNothing() throws {
        #expect(DownloadWords.banner(.online, device: .tv) == nil)
        let offline = try #require(DownloadWords.banner(.noNetwork, device: .tv))
        #expect(offline.line == "This Apple TV is offline" && offline.symbol == "wifi.slash")
        let unreached = try #require(DownloadWords.banner(.unreachable, device: .tv))
        #expect(unreached.line == "Can't reach deadwax" && unreached.symbol == "wifi.exclamationmark")
        for banner in [offline, unreached] { #expect(!banner.line.contains("showing")) }
        #expect(DownloadWords.banner(.noNetwork, device: .iPhone)?.line == "Offline - showing what's on this phone")
        #expect(DownloadWords.banner(.unreachable, device: .mac)?.line == "Can't reach deadwax - showing what's on this Mac")
    }

    /// One queue is kept for each person, whichever device saves it: since T2 the TV picks up what the phone left and leaves its
    /// own. PlayerModel makes a ResumeController only past this (tests/test_ios_tv.py holds that).
    @Test func theTVSavesTheQueueAndPicksItUp() {
        #expect(Device.allCases.filter { Resume.follows(on: $0) } == [.iPhone, .mac, .tv], "a new device is decided on purpose")
        #expect(Resume.label(for: .tv) == "Apple TV", "what the phone says it picked up from")
        #expect(Device.allCases.filter { Resume.asksAgain(on: $0) } == [.tv], "the others open with the queue they keep")
    }

    /// Live queue pick-up is the iPhone's and the Mac's (LA-6): the TV takes a queue as it opens, and never holds the stream.
    @Test func theTVNeverListensForAQueueSavedElsewhere() {
        #expect(Device.allCases.filter { LiveQueue.follows(on: $0) } == [.iPhone, .mac], "a new device is decided on purpose")
        for inFront in [true, false] {
            for playing in [true, false] {
                #expect(!LiveQueue.listens(on: .tv, inFront: inFront, playing: playing, mine: true))
            }
        }
    }

    /// The TV says every word the phone does, under the same name: where Core has no word of the TV's own it says the
    /// phone's, or the device's noun - nothing only where the phone says nothing.
    @Test func itSaysEveryWordThePhoneDoes() {
        let words = DeviceWords.all(.tv), phones = DeviceWords.all(.iPhone)
        #expect(words.map(\.0) == phones.map(\.0))
        for (word, phone) in zip(words, phones) { #expect(word.1.isEmpty == phone.1.isEmpty, "\(word.0)") }
    }

    /// (T1) An album's one line of facts: each part there is, the files' format and quality only where the songs share them.
    @Test func anAlbumsFactsAreOneLine() {
        func song(_ suffix: String = "flac", bits: Int? = 16, rate: Int? = 44_100, kbps: Int? = 900) -> Song {
            Song(id: "s", duration: 252, suffix: suffix, bitRate: kbps, samplingRate: rate, bitDepth: bits)
        }
        let cd = Array(repeating: song(), count: 10)
        #expect(TVWords.albumFacts(year: 1980, songs: cd) == "1980 \u{00B7} 10 songs \u{00B7} 42 min \u{00B7} FLAC 16/44.1")
        #expect(TVWords.albumFacts(year: 1980, songs: []) == "1980", "before the album answers, what its opener knew")
        #expect(TVWords.albumFacts(year: nil, songs: []).isEmpty)
        #expect(TVWords.albumFacts(year: 0, songs: [song()]) == "1 song \u{00B7} 4 min \u{00B7} FLAC 16/44.1")
        #expect(TVWords.albumFacts(year: nil, songs: [song(), song(bits: 24, rate: 96_000)]) == "2 songs \u{00B7} 8 min \u{00B7} FLAC")
        #expect(TVWords.albumFacts(year: nil, songs: [song(), song("mp3", kbps: 320)]) == "2 songs \u{00B7} 8 min")
        #expect(TVWords.albumFacts(year: nil, songs: [song("mp3", kbps: 320)]) == "1 song \u{00B7} 4 min \u{00B7} MP3 320 kbps")
        #expect(TVWords.albumFacts(year: nil, songs: [song("mp3", kbps: 320), song("mp3", kbps: 256)])
            == "2 songs \u{00B7} 8 min \u{00B7} MP3")
    }

    /// (T1) How many albums under an artist's name: yours where the library is everyone's or every one of them is, else the
    /// collection's.
    @Test func anArtistsFactsSayWhoseTheAlbumsAre() {
        func album(_ id: String, yours: Bool) -> ArtistPage.Row {
            ArtistPage.Row(key: "album:\(id)", title: id, year: nil, albumId: id, coverArt: nil, yours: yours)
        }
        let mixed = [album("a", yours: true), album("b", yours: false)]
        #expect(TVWords.artistFacts(mixed, personal: false) == "2 albums in your library", "one library, everyone's")
        #expect(TVWords.artistFacts(mixed, personal: true) == "2 albums in the collection")
        #expect(TVWords.artistFacts([album("a", yours: true)], personal: true) == "1 album in your library")
        #expect(TVWords.artistFacts([album("b", yours: false)], personal: true) == "1 album in the collection")
        #expect(TVWords.artistFacts([], personal: true).isEmpty)
    }

    /// (T4) Under a playlist's name: how many songs and how long, of the songs once they are here - and ahead of them whose
    /// it is, when that is somebody else.
    @Test func aPlaylistsFactsSayWhoseOnlyOfSomebodyElses() {
        func playlist(mine: Bool = true, editable: Bool = true, owner: String = "ada", isPublic: Bool = false) -> Playlist {
            Playlist(id: "p", name: "Late", songCount: 26, duration: 5880, owner: owner, isPublic: isPublic, mine: mine,
                     editable: editable)
        }
        let songs = [Song(id: "a", duration: 221), Song(id: "b", duration: 308)]
        #expect(TVWords.playlistFacts(nil, songs: nil).isEmpty)
        #expect(TVWords.playlistFacts(playlist(), songs: nil) == "26 songs \u{00B7} 1h 38m", "what its tile knew")
        #expect(TVWords.playlistFacts(playlist(isPublic: true), songs: songs) == "2 songs \u{00B7} 9 min")
        #expect(TVWords.playlistFacts(playlist(editable: false), songs: songs) == "2 songs \u{00B7} 9 min", "from a file, theirs")
        #expect(TVWords.playlistFacts(playlist(mine: false), songs: songs)
            == "ada's \u{00B7} Shared with you \u{00B7} 2 songs \u{00B7} 9 min")
        #expect(TVWords.playlistFacts(playlist(mine: false, owner: ""), songs: [])
            == "Somebody's \u{00B7} Shared with you \u{00B7} 0 songs")
    }

    /// (T4) The groups' headings and an empty playlist's words are the phone's: the folded row's without its count, and the
    /// first sentence without how to add a song.
    @Test func playlistsWordsAreThePhones() {
        #expect(PlaylistGroup.allCases.map { TVWords.heading($0).titled } == ["Yours", "Shared with You", "From Files"])
        #expect(PlaylistWords.files(3) == TVWords.heading(.files) + " (3)")
        #expect(PlaylistWords.playlistEmpty.hasPrefix(TVWords.playlistEmpty + " "))
        #expect(PlaylistWords.playlistsEmpty == "No playlists yet.")
    }

    /// (T1) The pressing under an album's cover: the first of its folders that says one.
    @Test func anAlbumsPressingIsItsFolders() throws {
        func store(_ rows: String) throws -> StoreAlbum {
            try JSONDecoder().decode(StoreAlbum.self, from: Data(#"{"present":[\#(rows)],"other_pressings":[]}"#.utf8))
        }
        let plain = #"{"id":1,"path":"A/B"}"#, blank = #"{"id":2,"path":"A/C","edition":" "}"#
        let remaster = #"{"id":3,"path":"A/D","edition":"2003 remaster"}"#
        #expect(TVWords.edition(nil) == nil)
        #expect(TVWords.edition(try store("")) == nil)
        #expect(TVWords.edition(try store("\(plain),\(blank)")) == nil)
        #expect(TVWords.edition(try store("\(blank),\(remaster)")) == "2003 remaster")
    }

    /// (T1) Home's shelves say the web Home's headings, in the apps' Title Case.
    @Test func homesHeadingsAreTheWebs() {
        #expect([PinWords.pinned, LibraryWords.recentlyAdded, TVWords.recentlyPlayed].map(\.titled)
            == ["Pinned", "Recently Added", "Recently Played"])
        #expect(TVWords.home.titled == "Home")
    }

    /// (T1) Pinned: albums and artists as the person put them, without the ones a TV has no page for.
    @Test func homesPinsAreInThePersonsOrderWithoutTheOnesThatCantOpen() {
        let album = Pin(kind: .album, ref: "store:7", label: "Dummy", sub: "Portishead", navidromeId: "al-1")
        let artist = Pin(kind: .artist, ref: "mb:1", label: "Air", navidromeId: "ar-1", mbid: "1")
        let gone = Pin(kind: .album, ref: "store:8", label: "Gone", state: .gone, navidromeId: "al-2")
        let missing = Pin(kind: .album, ref: "store:9", label: "Away", state: .missing)
        let unfound = Pin(kind: .album, ref: "release:2", label: "Unfound")
        let foreign = Pin(kind: .artist, ref: "mb:3", label: "Elsewhere", mbid: "3")
        #expect(HomeShelves.pinned([gone, artist, missing, album, unfound, foreign], artists: []) == [artist, album])
        #expect(HomeShelves.pinned([album, artist], artists: []) == [album, artist])
        #expect(HomeShelves.pinned(nil, artists: []).isEmpty && HomeShelves.pinned([foreign], artists: []).isEmpty)
    }

    /// (T1) An artist pinned before any album of theirs came: their page is found once one has, by MusicBrainz's id - and
    /// the artists' list is asked for only where there is such a pin.
    @Test func anArtistPinnedBeforeTheirAlbumsCameIsFoundInTheList() {
        let mbid = "8f6bd1e4-fbe1-4f50-aa9b-94c450ec0f11"
        let pin = Pin(kind: .artist, ref: "mb:\(mbid)", label: "Portishead", mbid: mbid)
        let known = Pin(kind: .artist, ref: "mb:1", label: "Air", navidromeId: "ar-1", mbid: "1")
        let listed = Artist(id: "ar-9", name: "Portishead", coverArt: "co-9", musicBrainzId: mbid)
        let found = HomeShelves.pinned([pin, known], artists: [Artist(id: "ar-8", name: "Portishead"), listed])
        #expect(found.map(\.navidromeId) == ["ar-9", "ar-1"] && found.map(\.ref) == [pin.ref, known.ref])
        #expect(found.first?.cover == "co-9" && found.first?.label == "Portishead" && found.first?.mbid == mbid)
        #expect(HomeShelves.pinned([pin], artists: [Artist(id: "ar-8", name: "Portishead")]).isEmpty, "never by name")
        #expect(HomeShelves.looksForArtists([known, pin]))
        #expect(!HomeShelves.looksForArtists([known]) && !HomeShelves.looksForArtists(nil))
        #expect(!HomeShelves.looksForArtists([Pin(kind: .album, ref: "store:9", label: "Away", state: .missing)]))
    }

    /// (T1) With the remote in a row of Home nothing goes from under it and nothing comes in over it; a row that wasn't
    /// there may come in under it; and with the remote out of them all, everything new is drawn.
    @Test func homesRowsStayWhileTheRemoteIsInThem() throws {
        func albums(_ ids: String...) throws -> [IndexAlbum] {
            let rows = ids.map { #"{"id":"\#($0)"}"# }.joined(separator: ",")
            return try JSONDecoder().decode(AlbumsPage.self, from: Data(#"{"albums":[\#(rows)]}"#.utf8)).albums
        }
        let pin = Pin(kind: .album, ref: "store:7", label: "Dummy", navidromeId: "al-1")
        let now = HomeRows(pinned: [pin], added: try albums("new", "a"), played: try albums("b", "c"))
        #expect(HomeRows().next(now, held: nil) == now)
        let drawn = HomeRows(added: try albums("a"), played: try albums("c", "b"))
        #expect(drawn.next(now, held: nil) == now)
        for row in [HomeRow.added, .played] { #expect(drawn.next(now, held: row) == drawn, "no Pinned over it, no order changed") }
        // a page on its first open: the remote on the first row there is, and the others landing under it
        let first = HomeRows(pinned: [pin])
        #expect(first.next(now, held: .pinned) == now)
        #expect(HomeRows(added: try albums("a")).next(now, held: .added) == HomeRows(added: try albums("a"), played: now.played))
        // unpinned elsewhere, or none played any more: not while it is on them
        #expect(now.next(HomeRows(), held: .pinned) == now && now.next(HomeRows(), held: nil) == HomeRows())
    }

    /// (T1) Recently Added: the Library's own order by that name - by when it entered your library with one of your own -
    /// and twenty of it at most.
    @Test func homesNewestAreTheLibrarysOwnOrder() throws {
        func album(_ n: Int, created: Int, starred: Int) -> String {
            func day(_ n: Int) -> String { String(format: "2026-01-%02dT00:00:00Z", n) }
            return #"{"id":"a\#(n)","name":"\#(n)","created":"\#(day(created))","starred":"\#(day(starred))"}"#
        }
        func shelf(_ rows: [String]) throws -> Shelf {
            Shelf(try JSONDecoder().decode(AlbumsPage.self, from: Data(#"{"albums":[\#(rows.joined(separator: ","))]}"#.utf8)).albums)
        }
        let three = try shelf([album(1, created: 1, starred: 9), album(2, created: 3, starred: 7), album(3, created: 2, starred: 8)])
        #expect(HomeShelves.added(three, by: .collection).map(\.id) == ["a2", "a3", "a1"])
        #expect(HomeShelves.added(three, by: .you).map(\.id) == ["a1", "a3", "a2"])
        let many = try shelf((1...25).map { album($0, created: $0, starred: 1) })
        #expect(HomeShelves.added(many, by: .collection).map(\.id) == (6...25).reversed().map { "a\($0)" })
        #expect(HomeShelves.added(try shelf([]), by: .collection).isEmpty)
    }

    /// (T1) Recently Played: Navidrome's order kept, each album once, twenty at most.
    @Test func homesPlayedAreNavidromesOrderEachOnce() throws {
        let ids = ["b", "a", "b"] + (1...25).map { "c\($0)" }
        let rows = ids.map { #"{"id":"\#($0)"}"# }.joined(separator: ",")
        let page = try JSONDecoder().decode(AlbumsPage.self, from: Data(#"{"albums":[\#(rows)]}"#.utf8))
        #expect(HomeShelves.played(page.albums).map(\.id) == ["b", "a"] + (1...18).map { "c\($0)" })
    }

    /// It is drawn at the phone's sizes for what it shares of the look, and never as the Mac's desktop.
    @Test func itTakesNothingOfTheMacs() {
        #expect(DWLook.of(.tv) == DWLook.of(.iPhone))
        #expect(!MacFrame.drawsDesktop(.tv))
    }
}

private extension CreditsAsk.State {
    /// Each case there is something to say of.
    static let told: [CreditsAsk.State] = [.asking, .failed] + SongCredits.Level.allCases.flatMap { (level: SongCredits.Level) in
        [true, false].flatMap { (dated: Bool) in
            [true, false].map { .answered(SongCredits(level: level, year: 1980, dated: dated, othersCredited: $0)) }
        }
    }
}
