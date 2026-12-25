import Foundation
import Testing
@testable import DeadwaxCore

/// The Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): what Core says and does with `Device.tv`. Only
/// the words T0's one screen shows are the TV's own; every other word that names the device still says the phone's to it,
/// and the notes list each place.
@Suite struct AppleTVTests {
    /// T0's own words, by name: what its one screen shows that names the device, or could.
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

    /// It is drawn at the phone's sizes for what it shares of the look, and never as the Mac's desktop.
    @Test func itTakesNothingOfTheMacs() {
        #expect(DWLook.of(.tv) == DWLook.of(.iPhone))
        #expect(!MacFrame.drawsDesktop(.tv))
    }
}
