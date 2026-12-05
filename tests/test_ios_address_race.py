"""
The address race (notes/ios.md "The address race: a sign-in keeps nothing for an address no longer in use", 4 Dec):
a sign-in to one address answering after another address's Check moved the address in use kept its cookie, its client
and its /me under the new address - the client the old server's, the kept /me the old server's person filed as the new
one's. Now ServerModel.signIn keeps nothing of an answer for an address no longer in use (Core's
SignInRules.keepsSignIn, held by SignInAddressTests), and on both devices the address and Check wait while a sign-in is
out.

Read from the Swift source, as the other ios tests read theirs.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
SERVER = APP / "Models" / "ServerModel.swift"
SIGN_IN = APP / "Root" / "SignInView.swift"
MAC_SIGN_IN = APP / "Mac" / "Settings" / "MacSignIn.swift"
RULES = CORE / "SignInRules.swift"

GUARD = "guard SignInRules.keepsSignIn(sentTo: address.key, inUse: self.address?.key) else { return nil }"


def code(path: Path) -> str:
    """A Swift file with its // comments blanked (none of these files' strings hold a //)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def function(source: str, signature: str) -> str:
    """The function opening with `signature`, to the closing brace at its own indent."""
    start = source.index(signature)
    indent = source[source.rindex("\n", 0, start) + 1:start]
    return source[start:source.index("\n" + indent + "}\n", start)]


def sign_in() -> str:
    return function(code(SERVER), "func signIn(name: String, password: String) async -> SignInProblem? {")


def test_the_rule_is_the_address_key_still_in_use():
    rules = flat(code(RULES))
    assert "public static func keepsSignIn(sentTo: String, inUse: String?) -> Bool { inUse == sentTo }" in rules
    # the key the app keeps everything per server under
    assert "public var key: String { base.absoluteString.lowercased() }" in code(CORE / "ServerAddress.swift")


def test_an_answer_for_an_address_no_longer_in_use_keeps_nothing():
    body = sign_in()
    assert body.count(GUARD) == 1
    # asked as the answer lands - nothing awaited after it - and before anything of it is kept: the cookie, the client,
    # the newest-answer count (a Check of the new address still out stays the newest), the sign-in over the app, /me,
    # the launch
    landed = body.index("try await makeClient(address, session: nil).signIn(username: name, password: password)")
    guard = body.index(GUARD)
    assert landed < guard
    assert body[landed:guard].split("\n", 1)[1].strip() == "", "nothing between the answer and the guard"
    for kept in ("SessionStore.save(cookie, for: address.key)", "session = cookie",
                 "client = makeClient(address, session: cookie)", "asks += 1", "signInOver = nil", "meFailure = nil",
                 "signOutRow = SignOutRow()", "accept(answer, before: before)", "launch = .ready"):
        assert guard < body.index(kept), kept
    assert "await" not in body[guard:]
    # the session the old address made is left at its server: nothing asks it to sign out
    for call in ("signOut(", "logout", "SessionStore.delete("):
        assert call not in body, call


def test_a_sign_in_with_no_address_change_is_as_it_was():
    # the rest of a sign-in, line for line and in its order, as before the guard
    body = sign_in()
    steps = ["guard let address else { return SignInProblem(error: APIFailure.other(\"There's no deadwax address to "
             "sign in to.\")) }",
             "let (answer, cookie) = try await makeClient(address, session: nil).signIn(username: name, password: password)",
             GUARD, "SessionStore.save(cookie, for: address.key)", "session = cookie",
             "client = makeClient(address, session: cookie)", "asks += 1",
             "let before = signInOver != nil ? me?.user : nil", "signInOver = nil", "meFailure = nil",
             "signOutRow = SignOutRow()", "accept(answer, before: before)", "launch = .ready", "return nil",
             "} catch {", "return SignInProblem(error: error)", "}"]
    lines = [line.strip() for line in body.splitlines()[1:] if line.strip() and line.strip() != "do {"]
    assert lines == steps


def test_check_and_the_address_wait_while_a_sign_in_is_out():
    for path in (SIGN_IN, MAC_SIGN_IN):
        source = flat(code(path))
        # Check: off while it asks, as before, and while a sign-in is out
        assert ".disabled(server.checkingAddress || form.busy)" in source, path.name
        assert ".disabled(server.checkingAddress)" not in source, path.name
        # the address: off and dimmed, as Check beside it is (DWButtonStyle's DWPalette.off), while a sign-in is out
        assert ".disabled(form.busy) .opacity(form.busy ? DWPalette.off : 1)" in source, path.name
        assert source.count(".disabled(form.busy)") == 1, path.name
        # Check's own call refuses too - Return in the password reaches it while Sign in is off
        check = source[source.index("private func check() {"):source.index("private func returned() {")]
        assert check.index("guard !over, !server.checkingAddress else { return }") < check.index(
            "guard !form.busy else { return }") < check.index("server.addressText = typed") < check.index(
            "_ = await server.checkAddress()"), path.name
        # Sign in's own gate as it was: off while Check asks
        assert ("SignInGate.signInOn(asksSignIn: asksSignIn, typed: shownAddress, inUse: server.address, "
                "checking: server.checkingAddress, busy: lines.disabled)") in source, path.name
    # the phone's address field, its box (FieldLook) first: the dimming is on the field and its box together
    phone = flat(code(SIGN_IN))
    assert (".modifier(FieldLook(focused: focused == .address)) .disabled(form.busy) .opacity(form.busy ? DWPalette.off "
            ": 1) .accessibilityLabel(SettingsWords.address)") in phone
    mac = flat(code(MAC_SIGN_IN))
    assert (".modifier(MacSignInField(focused: focused == .address)) .disabled(form.busy) .opacity(form.busy ? "
            "DWPalette.off : 1) Button(") in mac
