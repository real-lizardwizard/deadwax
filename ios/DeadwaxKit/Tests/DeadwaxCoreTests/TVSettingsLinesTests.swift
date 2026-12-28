import Foundation
import Testing
@testable import DeadwaxCore

/// The Apple TV's Settings and its sign-in (T5): what each row says, and what one press of Sign In may send.
@Suite struct TVSettingsLinesTests {
    private static let ada = Me(user: "ada", admin: false, auth: "on", version: "3.0.19", permissions: [])
    private static let shared = Me(user: "local", admin: true, auth: "off", version: "3.0.19")

    private func lines(_ me: Me?, failed: Bool = false, homeScreen: Bool = true, signOut: SignOutRow = SignOutRow(),
                       normalization: Normalization = .auto) -> TVSettingsLines {
        let access = me.map(Access.init(me:)) ?? Access(user: "", permissions: [], on: false, unverified: false, admin: false)
        return TVSettingsLines(me: me, you: YouLines(me: me, failed: failed, access: access), homeScreen: homeScreen, signOut: signOut,
                               normalization: normalization, app: "0.13 (13.1266)")
    }

    @Test func theThreeGroupsAreAsDrawnWithChangeAddressAlways() {
        let on = lines(Self.ada), off = lines(Self.shared)
        #expect(TVSettingsLines.Group.allCases.map(\.title) == ["You", "Sound", "About"])
        #expect(on.rows(.you) == [.person, .address, .homeScreen, .signOut])
        //? with logins off there's nobody to sign out, and Change Address is the one way to another deadwax
        #expect(off.rows(.you) == [.person, .address, .homeScreen])
        for lines in [on, off] {
            #expect(lines.rows(.sound) == [.normalization, .gapless, .eq] && lines.rows(.about) == [.app, .server, .output])
        }
        #expect(TVSettingsLines.Row.allCases.filter(\.presses) == [.address, .homeScreen, .signOut, .normalization])
    }

    @Test func everyRowSaysWhatItIs() {
        for me in [Self.ada, Self.shared] {
            let lines = lines(me)
            for row in TVSettingsLines.Group.allCases.flatMap(lines.rows) {
                let line = lines.line(row)
                #expect(!line.label.isEmpty && !line.says.isEmpty && !line.says.contains(""), "\(row)")
            }
        }
    }

    @Test func whoIsSignedInAndHow() {
        let on = lines(Self.ada).line(.person), off = lines(Self.shared).line(.person)
        #expect(on.label == "ada" && on.value.titled == "Signed In")
        #expect(on.says == ["Your sign-in is kept in this Apple TV's Keychain - never your password."])
        #expect(off.label == "deadwax" && off.value == "No sign-in needed")
        #expect(off.says == ["Logins are off: everyone uses the shared account (local)."])
        #expect(off.says.first == CheckReport(health: .success(Health(status: "ok", version: nil, poller: nil)),
                                              who: .shared(Self.shared)).lines(.tv).last)
        var row = SignOutRow()
        #expect(lines(Self.ada).line(.signOut).label.titled == "Sign Out")
        _ = row.press()
        #expect(lines(Self.ada, signOut: row).line(.signOut).label == "Signing out\u{2026}")
        #expect(lines(Self.ada).line(.signOut).says == [SignOutRow.footnote(user: "ada")])
    }

    /// Change Address with a sign-in still good opens the app as whose it is, whatever is typed: said beside it.
    @Test func changeAddressSaysWhoYouStay() {
        #expect(lines(Self.ada).line(.address).says == [AddressWords.footer(.tv), TVWords.addressKeeps])
        #expect(lines(Self.shared).line(.address).says == [AddressWords.footer(.tv)])
    }

    /// The Top Shelf's switch: on until it is turned off, and kept in words, as the phone's Autoplay is.
    @Test func theHomeScreensRowIsOnUntilItIsTurnedOff() {
        #expect(TVHomeScreenRow.read(nil) && TVHomeScreenRow.read("on") && TVHomeScreenRow.read("?") && !TVHomeScreenRow.read("off"))
        #expect([true, false].allSatisfy { TVHomeScreenRow.read(TVHomeScreenRow.stored($0)) == $0 })
        for (on, value) in [(true, "On"), (false, "Off")] {
            let line = lines(Self.ada, homeScreen: on).line(.homeScreen)
            #expect(line.label.titled == "Recently Played on the Home Screen" && line.value == value)
            #expect(line.says == ["Shows the albums you played last above deadwax in the Home Screen's top row. Anyone using this Apple TV can see them.",
                                  "This is kept on this Apple TV, whoever is signed in."])
        }
        #expect(TVWords.homeScreen.titled.hasPrefix(TopShelf.title))
    }

    @Test func normalizationGoesRoundThePhonesFour() {
        var choice = Normalization.default, seen: [String] = []
        for _ in Normalization.allCases {
            seen.append(lines(Self.ada, normalization: choice).line(.normalization).value.titled)
            choice = TVSettingsLines.after(choice)
        }
        #expect(seen == ["Automatic", "By Song", "By Album", "Off"] && choice == .default)
        //? the phone's words for each, Automatic's Add to Queue among them, which a long press has (T6)
        for choice in Normalization.allCases {
            #expect(lines(Self.ada, normalization: choice).line(.normalization).says.first == choice.note)
        }
        #expect(Normalization.auto.note.contains(Normalization.addedWith) && Normalization.addedWith == TVChoice.addToQueue.words)
        #expect(lines(Self.ada).line(.normalization).says.dropFirst() == [YouWords.normalizationNote,
            "This is kept on this Apple TV. Normalization changes from the next thing you play."])
    }

    @Test func aboutSaysWhatIsKnownAndNothingMadeUp() {
        #expect(lines(Self.ada).line(.app).value == "0.13 (13.1266)")
        #expect(lines(Self.ada).line(.app).label.titled == "deadwax for Apple TV")
        #expect(TVWords.app == DebugWords.footer(version: "", device: .tv).trimmingCharacters(in: .whitespaces))
        #expect(lines(Self.ada).line(.server).value == "deadwax 3.0.19")
        #expect(lines(nil, failed: true).line(.server).value == "Not known" && lines(nil).line(.server).value == "\u{2026}")
        #expect(lines(Self.ada).line(.output).label.titled == "Sound Out")
    }

    /// T0's Debug line, a row and the words beside it: nothing made up before it is known.
    @Test func soundOutSaysTheRateTheBufferTheSongAndWhatFailed() {
        let hiRes = RateWords.readout(fileRate: 96000, bits: 24, codec: "flac", outputRate: 48000)
        #expect(TVWords.output(48000) == "48 kHz" && TVWords.output(44100) == "44.1 kHz" && TVWords.output(0) == "Not known")
        #expect(TVWords.outputFacts(rate: 48000, buffer: 1024.0 / 48000, song: hiRes, failure: nil)
            == ["Buffer 21.3 ms (1024 frames)", "24-bit 96 kHz FLAC file \u{2192} 48 kHz output"])
        #expect(TVWords.outputFacts(rate: 0, buffer: 0.02, song: nil, failure: "no data") == ["Nothing playing", "Last failure: no data"])
        #expect(TVWords.outputFacts(rate: 44100, buffer: 0, song: nil, failure: nil) == ["Nothing playing"])
    }

    @Test func theMarkSaysTheVersionWhereThereIsOne() {
        #expect(TVWords.answered("3.0.19") == "deadwax 3.0.19 answered")
        #expect(TVWords.answered(nil) == "deadwax answered" && TVWords.answered("") == SettingsWords.answered)
    }

    // MARK: what one press of Sign In may send

    /// App Design's rule (26 Dec): the name and password go only to an address that has just answered as deadwax and asked for
    /// a sign-in, in that press's own check.
    @MainActor
    @Test(arguments: [(true, true, true), (true, false, false), (false, true, false), (false, false, false)])
    func aPressSendsOnlyAfterItsOwnCheckAskedForASignIn(answered: Bool, asked: Bool, sends: Bool) async {
        var did: [String] = []
        await TVSignInPress.run(check: { did.append("check"); return answered },
                                asks: { did.append("asks"); return asked },
                                send: { did.append("send") })
        #expect(did == (answered ? ["check", "asks"] : ["check"]) + (sends ? ["send"] : []))
    }

    /// What it asked for before the press counts for nothing: whether it asks is read once the check is back.
    @MainActor
    @Test func whatWasTrueBeforeThePressSendsNothing() async {
        var asking = true, sent = false
        await TVSignInPress.run(check: { asking = false; await Task.yield(); return true }, asks: { asking }, send: { sent = true })
        #expect(!sent)
    }
}
