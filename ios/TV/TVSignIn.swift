import DeadwaxCore
import SwiftUI

/// The Apple TV's sign-in (T5, tvSignIn.dc.html): where deadwax is, who you are, and one button. The rules, the words and the
/// calls are the phone's (SignInView; Core's SignInForm and SignInGate; ServerModel): the name trimmed, the password cleared
/// after any answer, nothing sent twice, the session kept in the Keychain (SessionStore).
///
/// There is no Check. An address that was changed is asked as the keyboard is done with it, and Sign In asks again first, each
/// time: the name and password go only to an address that just then answered as deadwax and asked for a sign-in
/// (TVSignInPress). With logins off that same check is the way in. Over the app - a session ended mid-use - the address is
/// the one in use, said and not typed.
struct TVSignIn: View {
    let reason: String?
    let reasonWhy: String?

    @Environment(ServerModel.self) private var server
    @State private var form = SignInForm()
    @State private var typed = ""
    /// The address as it was last asked, or as it was when this came up: one that hasn't changed isn't asked for being left.
    @State private var asked = ""
    /// The address being asked for having been changed: one at a time, so a later ask calls it off and waits it out.
    @State private var asking: Task<Void, Never>?
    /// Sign In was pressed and hasn't been answered.
    @State private var pressing = false
    /// What was found over the app, where the address isn't the model's to report on.
    @State private var overReport: CheckReport?
    /// The remote has been sent to the first field, which is done once: this may come back from under the keyboard as if it were new, the
    /// remote on the field after.
    @State private var begun = false
    @FocusState private var focused: Field?

    private enum Field: Hashable { case address, username, password }

    private var over: Bool { server.launch == .ready }

    private var asksSignIn: Bool {
        if over { return server.signInOver != nil }
        if case .signedOut = server.launch { return true }
        return false
    }

    private var shownAddress: String { over ? (server.address?.description ?? "") : typed }
    private var busy: Bool { pressing || form.busy }

    var body: some View {
        let lines = form.lines(reason: reason, reasonWhy: reasonWhy)
        VStack(spacing: 0) {
            Text(SignInWords.title)
                .font(TVType.text(.sign, .bold))
                .foregroundStyle(DWPalette.text)
                .frame(height: TVLook.signTitle)
                .accessibilityAddTraits(.isHeader)
            // why it is up, when there is something to say of it, in the sentence's place
            Text(lines.reason ?? SignInWords.lede)
                .font(TVType.text(.body))
                .foregroundStyle(DWPalette.t2)
                .multilineTextAlignment(.center)
                .frame(minHeight: TVLook.signLede)
            label(TVWords.address, above: TVLook.signFirst) {
                // never green over red: a check that failed leaves what the one before it found (the phone's rule)
                if server.checkingAddress {
                    Text(SettingsWords.checking)
                        .font(TVType.text(.small))
                        .foregroundStyle(DWPalette.t2)
                } else if addressSaid == nil, SignInGate.answered(asksSignIn: asksSignIn, typed: shownAddress,
                                                                  inUse: server.address, checking: false) {
                    TVDot(words: TVWords.answered(server.answeredVersion))
                }
            }
            address
            label(TVWords.name, above: TVLook.signNext) {}
            TextField(TVWords.name, text: $form.username, prompt: Text(verbatim: ""))
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused, equals: .username)
                .onSubmit { focused = .password }
                .textFieldStyle(.plain)
                .modifier(TVField(on: focused == .username))
            label(SignInWords.password, above: TVLook.signNext) {}
            SecureField(SignInWords.password, text: $form.password, prompt: Text(verbatim: ""))
                .textContentType(.password)
                .focused($focused, equals: .password)
                .onSubmit { press() }
                .textFieldStyle(.plain)
                .modifier(TVField(on: focused == .password))
            TVButton(words: (pressing && !form.busy ? SettingsWords.checking : lines.button).titled, filled: true, wide: true,
                     ready: !busy) { press() }
                .padding(.top, TVLook.signButton)
            foot(lines)
                .padding(.top, TVLook.signNote)
        }
        .frame(width: TVLook.signIn)
        .padding(.top, TVLook.signAbove)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .defaultFocus($focused, first)
        .onAppear {
            typed = server.addressText.isEmpty ? (server.address?.description ?? "") : server.addressText
            asked = typed
            if let said = lines.reason { Notice.announce(said) }
        }
        .task {
            guard !begun else { return }
            begun = true
            focused = first
        }
        .onChange(of: focused) { was, _ in if was == .address { left() } }
        .onChange(of: said(lines)) { _, said in
            if let said { Notice.announce(said) }
        }
        .onChange(of: asksSignIn) { _, asks in
            // not from under a keyboard opened again since: what is typed is still what was asked
            if asks, focused == .address, typed == asked { focused = form.username.isEmpty ? .username : .password }
        }
    }

    /// The first field there is something to type in.
    private var first: Field {
        !over && server.addressText.isEmpty && server.address == nil ? .address : .username
    }

    // MARK: its parts

    private func label(_ words: String, above: CGFloat, @ViewBuilder end: () -> some View) -> some View {
        HStack(spacing: 0) {
            Text(words)
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
                .accessibilityHidden(true)
            Spacer(minLength: TVLook.dotGap)
            end()
        }
        .lineLimit(1)
        .frame(height: TVLook.label)
        .padding(.top, above)
        .padding(.bottom, TVLook.labelBelow)
    }

    @ViewBuilder private var address: some View {
        if over {
            Text(shownAddress)
                .font(TVType.mono(.body))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
                .truncationMode(.middle)
                .modifier(TVField(on: false))
                .accessibilityLabel(SettingsWords.address)
                .accessibilityValue(shownAddress)
        } else {
            TextField(SettingsWords.address, text: $typed,
                      prompt: Text(SettingsWords.addressExample).foregroundStyle(DWPalette.t3))
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused, equals: .address)
                .onSubmit { left() }
                // (the address race, 4 Dec) a sign-in out goes to the address shown: the address waits for it
                .disabled(busy)
                .textFieldStyle(.plain)
                .font(TVType.mono(.body))
                .modifier(TVField(on: focused == .address))
        }
    }

    /// Under the button, so that nothing over it moves: what went wrong, or where the sign-in is kept.
    @ViewBuilder private func foot(_ lines: SignInLines) -> some View {
        if let said = said(lines) {
            VStack(alignment: .leading, spacing: TVLook.saysGap) {
                Text(said)
                    .font(TVType.text(.line))
                    .foregroundStyle(DWPalette.redChipText)
                if addressSaid == nil, let why = lines.problemWhy { TVWhoever(words: why) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if let why = lines.reasonWhy {
            TVWhoever(words: why)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(SettingsWords.kept(Platform.device))
                .font(TVType.text(.small))
                .foregroundStyle(DWPalette.t3)
                .multilineTextAlignment(.center)
        }
    }

    /// Why the address couldn't be used, else why the sign-in wasn't let in.
    private func said(_ lines: SignInLines) -> String? { addressSaid ?? lines.problem }

    private var addressSaid: String? {
        (over ? overReport : server.addressReport)?.lines(Platform.device).joined(separator: " ")
    }

    // MARK: what it does

    /// The keyboard is done with the address, or the remote has left it: asked, where it was changed.
    private func left() {
        guard !over, !busy, typed != asked, !typed.allSatisfy(\.isWhitespace) else { return }
        let before = asking
        before?.cancel()
        asking = Task {
            await before?.value
            _ = await askAddress()
        }
    }

    /// The address typed, asked as the phone's Check asks it. True when deadwax answered; whether it asked for a sign-in is
    /// then `launch`'s, which this very ask has just set.
    private func askAddress() async -> Bool {
        let sent = typed
        asked = sent
        server.addressText = sent
        let answered = await server.checkAddress()
        if typed == sent {
            typed = server.addressText
            asked = typed
        }
        return answered
    }

    /// Over the app, the address in use: /health, then /me under the session that ended. True only for a 401, which is
    /// deadwax asking for a sign-in; let in after all, the sign-in goes.
    private func askOver() async -> Bool {
        guard let client = server.client else { return false }
        overReport = nil
        do {
            _ = try await client.health()
            do {
                _ = try await client.me()
            } catch let failure as APIFailure where failure.answer?.status == 401 {
                return true
            }
            await server.refreshMe()
            if server.signInOver != nil, let failure = server.meFailure { overReport = CheckReport(health: .failure(failure), who: nil) }
        } catch {
            overReport = CheckReport(health: .failure(error as? APIFailure ?? .other(String(describing: error))), who: nil)
        }
        return false
    }

    private func press() {
        guard !busy else { return }
        pressing = true
        let over = over, before = asking
        before?.cancel()
        Task {
            // an ask still out would answer into this one's: this press's own check is the only one going
            await before?.value
            await TVSignInPress.run(check: { over ? await askOver() : await askAddress() }, asks: { asksSignIn }, send: send)
            pressing = false
        }
    }

    private func send() async {
        guard let body = form.submit() else { return }
        if let problem = await server.signIn(name: body.username, password: body.password) {
            form.failed(problem.error)
        } else {
            form.signedIn()
        }
    }
}
