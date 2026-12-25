import DeadwaxCore
import SwiftUI

/// The Apple TV's sign-in (T0): the phone's (SignInView) in the system's own controls - where deadwax is and Check, then
/// who you are and Sign In, by the same calls in the same order (ServerModel.checkAddress, then signIn) and the same
/// rules (Core's SignInForm and SignInGate): Sign In only once deadwax has answered at the address shown and asked for
/// one, the name trimmed, the password cleared after any answer, nothing sent twice. The session goes to the Keychain
/// (SessionStore). Over the app - a session ended mid-use - the address is the one in use, said and not typed.
struct TVSignIn: View {
    let reason: String?
    let reasonWhy: String?

    @Environment(ServerModel.self) private var server
    @State private var form = SignInForm()
    @State private var typed = ""
    /// Check pressed on this screen: only then is what it found shown.
    @State private var checked = false
    @FocusState private var focused: Field?

    private enum Field: Hashable { case address, username, password }

    private var over: Bool { server.launch == .ready }

    private var asksSignIn: Bool {
        if over { return server.signInOver != nil }
        if case .signedOut = server.launch { return true }
        return false
    }

    private var shownAddress: String { over ? (server.address?.description ?? "") : typed }

    var body: some View {
        let lines = form.lines(reason: reason, reasonWhy: reasonWhy)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(SignInWords.title)
                    .font(TVType.words(.title2))
                    .accessibilityAddTraits(.isHeader)
                Text(SignInWords.lede)
                    .foregroundStyle(.secondary)
                address
                TextField(SignInWords.userName, text: $form.username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .username)
                    .onSubmit { focused = .password }
                SecureField(SignInWords.password, text: $form.password)
                    .textContentType(.password)
                    .focused($focused, equals: .password)
                    .onSubmit { returned() }
                if let said = lines.reason {
                    Text(said)
                    if let why = lines.reasonWhy { TVWhoever(words: why) }
                }
                if let problem = lines.problem {
                    Text(problem)
                    if let why = lines.problemWhy { TVWhoever(words: why) }
                }
                Button(lines.button.titled) { submit() }
                    .disabled(!SignInGate.signInOn(asksSignIn: asksSignIn, typed: shownAddress, inUse: server.address,
                                                   checking: server.checkingAddress, busy: lines.disabled))
                Text(SettingsWords.kept(Platform.device))
                    .font(TVType.words(.caption1))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: TVMeasure.column, alignment: .leading)
            .frame(maxWidth: .infinity)
            // the focus effect grows a control past its frame, and a ScrollView clips at its own
            .padding(40)
        }
        .onAppear {
            typed = server.addressText.isEmpty ? (server.address?.description ?? "") : server.addressText
            if let said = lines.reason { Notice.announce(said) }
        }
        .onChange(of: lines.problem) { _, problem in
            if let problem { Notice.announce(problem) }
        }
        .onChange(of: server.addressReport) { _, report in
            if checked, let line = report?.lines(Platform.device).first { Notice.announce(line) }
        }
        .onChange(of: asksSignIn) { _, asks in
            if asks, checked { focused = form.username.isEmpty ? .username : .password }
        }
    }

    @ViewBuilder private var address: some View {
        if over {
            Text(shownAddress)
        } else {
            HStack(spacing: 30) {
                TextField(SettingsWords.addressExample, text: $typed)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .address)
                    .onSubmit { check() }
                    // (the address race, 4 Dec) a sign-in out goes to the address shown: the address waits for it
                    .disabled(form.busy)
                    .accessibilityLabel(SettingsWords.address)
                Button((server.checkingAddress ? SettingsWords.checking : SettingsWords.check).titled) { check() }
                    .disabled(server.checkingAddress || form.busy)
            }
            VStack(alignment: .leading, spacing: 6) {
                if checked, let report = server.addressReport {
                    ForEach(report.lines(Platform.device), id: \.self) { (line: String) in Text(line) }
                } else if SignInGate.answered(asksSignIn: asksSignIn, typed: typed, inUse: server.address,
                                              checking: server.checkingAddress) {
                    Text(SettingsWords.answered)
                }
                Text(AddressWords.footer(Platform.device))
            }
            .font(TVType.words(.caption1))
            .foregroundStyle(.secondary)
        }
    }

    // MARK: what it does (SignInView's own three, less the phone's keyboard)

    private func check() {
        guard !over, !server.checkingAddress, !form.busy else { return }
        checked = true
        server.addressText = typed
        Task {
            _ = await server.checkAddress()
            typed = server.addressText
        }
    }

    private func returned() {
        if SignInGate.returnSignsIn(asksSignIn: asksSignIn, typed: shownAddress, inUse: server.address) {
            submit()
        } else {
            check()
        }
    }

    private func submit() {
        let lines = form.lines(reason: reason, reasonWhy: reasonWhy)
        guard SignInGate.signInOn(asksSignIn: asksSignIn, typed: shownAddress, inUse: server.address,
                                  checking: server.checkingAddress, busy: lines.disabled),
              let body = form.submit() else { return }
        Task {
            if let problem = await server.signIn(name: body.username, password: body.password) {
                form.failed(problem.error)
            } else {
                form.signedIn()
            }
        }
    }
}
