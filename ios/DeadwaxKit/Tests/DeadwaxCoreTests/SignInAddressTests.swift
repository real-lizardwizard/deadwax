import Foundation
import Testing
@testable import DeadwaxCore

/// The address race (notes/ios.md "The address race: a sign-in keeps nothing for an address no longer in use"): a
/// sign-in's answer is kept only while the address in use is still the one it went to, by the app's own key for what is
/// kept per server (`ServerAddress.key`) - SignInRules.keepsSignIn, on Linux.
@Suite struct SignInAddressTests {
    private static func key(_ typed: String) -> String {
        try! ServerAddress.parse(typed).get().key
    }

    @Test func aSignInIsKeptOnlyForTheAddressStillInUse() {
        let sent = Self.key("http://deadwax.lan:8080")
        // the same address: every sign-in with no address change, kept as it always was
        #expect(SignInRules.keepsSignIn(sentTo: sent, inUse: sent))
        #expect(SignInRules.keepsSignIn(sentTo: sent, inUse: Self.key("http://deadwax.lan:8080")))
        // another address - its Check answered while the sign-in was out: nothing of it kept
        #expect(!SignInRules.keepsSignIn(sentTo: sent, inUse: Self.key("http://192.168.1.20:8090")))
        // the same host on another port, or over https, is another address
        #expect(!SignInRules.keepsSignIn(sentTo: sent, inUse: Self.key("http://deadwax.lan:8090")))
        #expect(!SignInRules.keepsSignIn(sentTo: sent, inUse: Self.key("https://deadwax.lan:8080")))
        // the address cleared meanwhile (none in use): nothing kept
        #expect(!SignInRules.keepsSignIn(sentTo: sent, inUse: nil))
    }

    @Test func theKeyIsTheOneEverythingKeptPerServerGoesBy() {
        // typed another way - in capitals, with the web app's path, a trailing slash, spaces round it - the same server's
        // key: the session in the Keychain, the kept /me and the download stores are all under it, so it's kept
        let sent = Self.key("http://deadwax.lan:8080")
        for typed in ["HTTP://DEADWAX.LAN:8080", "http://Deadwax.lan:8080/player/", " deadwax.lan:8080/ "] {
            #expect(SignInRules.keepsSignIn(sentTo: sent, inUse: Self.key(typed)), "\(typed)")
            #expect(SignInRules.keepsSignIn(sentTo: Self.key(typed), inUse: sent), "\(typed)")
        }
        // a host typed in capitals is the same key as the one typed lower-case, whatever its base keeps of the case
        let upper = try! ServerAddress.parse("http://DEADWAX.lan:8080").get()
        let lower = try! ServerAddress.parse("http://deadwax.lan:8080").get()
        #expect(upper.key == lower.key)
        #expect(SignInRules.keepsSignIn(sentTo: upper.key, inUse: lower.key))
    }
}
