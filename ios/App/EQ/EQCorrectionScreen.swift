import DeadwaxCore
import SwiftUI

/// The correction picker (eq.md 3.7), pushed from an EQ page's Correction row (or its suggestion, when that is a
/// choice) and bound to that page's output (3.2): what's chosen here goes to the output it was opened for, and a line
/// at its top says so when that output isn't connected.
///
/// - **First**: None (checked when there's no correction) and the correction there is (checked). None takes it away at
///   once, crossfaded, and goes back; the correction's own row goes back keeping it.
/// - **Suggested for James's AirPods Pro**: the suggestion's one row, or its several - the field then opening with the
///   cleaned name, already searched (EQModel kept the answer).
/// - **AutoEq**: deadwax's search of AutoEq's list, asked 0.3 s after typing stops (`.task(id:)` - a newer ask cancels
///   the last, and a cancelled one never draws: only the newest answer does). A row the Suggested section shows isn't
///   shown again. Each row is the headphone's name, its best source and form, and how many more measurements there
///   are; a tap pushes its profile's page.
/// - Empty, searching, no match, and a failure in a listener's words with Try again (3.17).
///
/// **Drawn** (the panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)"): flat
/// on the phone, its groups R1c's (PhoneGroup) under the system's bar; on the Mac the dock's groups under `‹ EQ` (the
/// page it was pushed from: `.eqDockBack`) and the page's name (EQPageTitle). The field is the page's own, on the look's
/// well at its top (HoldoutField: DWWellField's on the phone), where `.searchable`'s was - the same words, asked the
/// same way - (R17's review) a search field to VoiceOver, its ✕ ("Clear text", Search's own) emptying it while there
/// are words.
struct EQCorrectionScreen: View {
    let key: String

    @Environment(EQModel.self) private var eq
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(\.dismiss) private var dismiss

    /// What's in the field.
    @State private var text = ""
    /// The newest answer, and the query it answered.
    @State private var found: Found?
    /// The newest ask's failure, and its query.
    @State private var failed: Failed?
    @State private var searching = false
    /// Try again's count: a new ask for the same words.
    @State private var attempt = 0
    @State private var started = false
    /// The field's cursor: the well's edge reads it.
    @FocusState private var typing: Typing?

    /// The page's one field.
    private enum Typing: Hashable {
        case search
    }

    private struct Found {
        let query: String
        let answer: AutoEqResults
    }

    private struct Failed {
        let query: String
        let error: any Error
    }

    /// One ask: the words and Try again's count.
    private struct Ask: Equatable {
        let text: String
        let attempt: Int
    }

    var body: some View {
        let output = eq.output(key)
        let setting = eq.setting(output)
        let gone = EQScreenRules.goneLine(.pushed(key, route: eq.route.key), name: output.name)
        let suggestion = eq.suggestion(key)
        // as the EQ page's row: gone with a correction, after Not now, and offline
        let suggested = EQSuggestionRules.shows(output, setting, suggestion, online: reachability.online)
            ? (suggestion?.rows ?? []) : []
        let shownAbove = Set(suggested.map(\.id))
        EQPageScroll {
            EQPageTitle(words: EQWords.Picker.title.titled)
            // (R17's review) a search field to VoiceOver, as `.searchable`'s was, and its ✕ while there are words: the
            // field and the ✕ on the one well, as Search's are
            HStack(spacing: 0) {
                TextField(EQWords.Picker.prompt, text: $text, prompt: Text(EQWords.Picker.prompt))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .focused($typing, equals: .search)
                    .accessibilityAddTraits(.isSearchField)
                if !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: Platform.mac ? "xmark.circle.fill" : "xmark")
                            .font(Platform.mac ? Typeface.symbol(size: 11, weight: .regular)
                                               : Typeface.Phone.text(.small).weight(.semibold))
                            .foregroundStyle(DWPalette.t3)
                            .frame(minWidth: EQPageLook.clear)
                            .contentShape(DWTarget(face: Rectangle()))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(SearchWords.clear)
                }
            }
            .modifier(HoldoutField(focus: $typing, field: .search))
            .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupEnds) * 3)
            if let gone {
                EQPageNote(gone)
            }
            EQPageGroup {
                EQChoiceRow(name: EQWords.Picker.none.titled, note: nil, chosen: setting.correction == nil) {
                    eq.use(nil, for: output)
                    dismiss()
                }
                if let correction = setting.correction {
                    EQChoiceRow(name: EQWords.Correction.shown(correction), note: EQWords.Correction.source(correction),
                                chosen: true) {
                        dismiss()
                    }
                }
            }
            if !suggested.isEmpty {
                EQPageGroup(legend: TitleCase.named(output.name) { EQWords.Picker.suggested($0) }, asIs: true) {
                    ForEach(suggested) { (row: AutoEqResult) in
                        resultRow(row)
                    }
                }
            }
            results(excluding: shownAbove)
        }
        .navigationTitle(EQWords.Picker.title.titled)
        .navigationBarTitleDisplayMode(.inline)
        .eqDoneButton()
        .eqDockBack(.correction(key))
        .onAppear(perform: start)
        .task(id: Ask(text: text, attempt: attempt)) {
            await search()
        }
    }

    // MARK: the results

    /// The AutoEq group in its state: nothing asked (the empty words), searching, a failure, no match, or the rows.
    @ViewBuilder
    private func results(excluding shownAbove: Set<String>) -> some View {
        if AutoEqAsk.query(text) == nil {
            EQPageNote(EQWords.Picker.empty)
        } else if searching {
            EQPageGroup(legend: EQWords.Picker.header) {
                HStack(spacing: CGFloat(PhoneLook.goGap)) {
                    ProgressView()
                    Text(EQWords.Picker.searching)
                        .font(EQPageLook.words)
                        .foregroundStyle(DWPalette.t2)
                }
                .eqPageRow()
                .accessibilityElement(children: .combine)
            }
        } else if let failed {
            EQPageGroup(legend: EQWords.Picker.header) {
                VStack(alignment: .leading, spacing: CGFloat(PhoneLook.goGap)) {
                    // a deadwax from before its AutoEq routes is AutoEqAsk.failure's: ErrorWords' own words, and
                    // the version it needs for whoever runs deadwax
                    ErrorNote(failed.error, retry: true)
                    if ErrorWords.kind(of: failed.error) != .notFound {
                        Button(EQWords.Picker.tryAgain.titled) { attempt += 1 }
                            .buttonStyle(DWButtonStyle(size: .small))
                    }
                }
                .eqPageRow()
            }
        } else if let found {
            let rows = found.answer.results.filter { !shownAbove.contains($0.id) }
            if found.answer.results.isEmpty {
                EQPageGroup(legend: EQWords.Picker.header) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(EQWords.Picker.noMatch(found.query))
                            .font(EQPageLook.words)
                            .foregroundStyle(EQPageLook.rowText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(EQWords.Picker.tryTheModel)
                            .font(EQPageLook.detail)
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .eqPageRow()
                    .accessibilityElement(children: .combine)
                }
            } else if !rows.isEmpty {
                EQPageGroup(legend: EQWords.Picker.header) {
                    ForEach(rows) { (row: AutoEqResult) in
                        resultRow(row)
                    }
                }
            }
        }
    }

    /// A result: its name, and "crinacle · in-ear · 3 more measurements" - one element, the line its hint; a tap
    /// pushes its profile.
    private func resultRow(_ row: AutoEqResult) -> some View {
        EQLink(route: .profile(AutoEqPage(output: key, row: row))) {
            EQGoRow(name: row.name, detail: EQWords.Picker.row(source: row.source, form: row.form, more: row.others.count))
        }
        .buttonStyle(.plain)
    }

    // MARK: asking

    /// The first time the page shows: a suggestion that was a choice opens it searched - the cleaned name in the field,
    /// deadwax's answer to it already there, nothing asked again.
    private func start() {
        guard !started else { return }
        started = true
        let output = eq.output(key)
        guard EQSuggestionRules.shows(output, eq.setting(output), eq.suggestion(key), online: reachability.online) else {
            return
        }
        if let searched = eq.searched(key) {
            found = Found(query: searched.query, answer: searched.answer)
            text = searched.query
        }
    }

    /// The field's words asked of deadwax, 0.3 s after the last key - unless they are the answer there already (the
    /// suggestion's, or one come back to). A newer ask cancels this one, and a cancelled ask draws nothing.
    private func search() async {
        guard let query = AutoEqAsk.query(text) else {
            searching = false
            failed = nil
            return
        }
        if failed == nil, found?.query == query {
            searching = false
            return
        }
        try? await Task.sleep(for: AutoEqAsk.typingPause)
        guard !Task.isCancelled, let client = server.client else { return }
        searching = true
        failed = nil
        do {
            let answer = try await client.autoEq(search: query)
            guard !Task.isCancelled else { return }
            found = Found(query: query, answer: answer)
            searching = false
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            failed = Failed(query: query, error: AutoEqAsk.failure(error))
            searching = false
        }
    }
}
