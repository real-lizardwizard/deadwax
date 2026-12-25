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
            ("DebugWords.tvLine", DebugWords.tvLine(outputRate: 48000, buffer: 0.02, song: nil, version: "0.13 (13)")),
            ("Resume.label", Resume.label(for: .tv)),
            // T1's (its Settings tab is the app's own page, as the phone's is)
            ("YouWords.changeAddress", YouWords.changeAddress),
            ("SignOutRow.footnote", SignOutRow.footnote(user: "sam")),
            ("ArtistWords", [ArtistWords.artists, ArtistWords.noArtists, ArtistWords.noArtistsOfYours].joined(separator: " ")),
            ("ErrorWords.artistGone", ErrorWords.artistGone),
            ("LastfmWords", LastfmWords.topSongs + " " + LastfmWords.credit),
            ("ArtistPage.playsLine", ArtistPage.playsLine(albums: 3, inHand: 2, settled: true)),
        ]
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

    /// T0's Debug line: the output as tvOS gives it, the song's own rate, the app - and nothing made up before either is known.
    @Test func theDebugLineSaysTheOutputTheSongAndTheApp() {
        let hiRes = RateWords.readout(fileRate: 96000, bits: 24, codec: "flac", outputRate: 48000)
        #expect(DebugWords.tvLine(outputRate: 48000, buffer: 1024.0 / 48000, song: hiRes, version: "0.13 (13)")
            == "Output 48 kHz, buffer 21.3 ms (1024 frames) \u{00B7} 24-bit 96 kHz FLAC file \u{2192} 48 kHz output "
            + "\u{00B7} deadwax for Apple TV 0.13 (13)")
        #expect(DebugWords.tvLine(outputRate: 44100, buffer: 0, song: nil, version: "0.13 (13)")
            == "Output 44.1 kHz \u{00B7} Nothing playing \u{00B7} deadwax for Apple TV 0.13 (13)")
        #expect(DebugWords.tvLine(outputRate: 0, buffer: 0.02, song: nil, version: "0.13 (13)")
            == "Output not known yet \u{00B7} Nothing playing \u{00B7} deadwax for Apple TV 0.13 (13)")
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

    /// One queue is kept for each person, whichever device saves it, so a play on the TV must not replace what the phone
    /// and the Mac resume: resume works on those two alone. PlayerModel makes a ResumeController only past this
    /// (tests/test_ios_tv.py holds that).
    @Test func theTVNeitherSavesTheQueueNorPicksItUp() {
        #expect(Resume.follows(on: .iPhone))
        #expect(Resume.follows(on: .mac))
        #expect(!Resume.follows(on: .tv))
        #expect(Device.allCases.filter { Resume.follows(on: $0) } == [.iPhone, .mac], "a new device is decided on purpose")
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

    /// It is drawn at the phone's sizes for what it shares of the look, and never as the Mac's desktop.
    @Test func itTakesNothingOfTheMacs() {
        #expect(DWLook.of(.tv) == DWLook.of(.iPhone))
        #expect(!MacFrame.drawsDesktop(.tv))
    }
}
