import DeadwaxCore
import SwiftUI

/// The EQ page (eq.md 3.2, 3.3): one output's EQ, top to bottom - the output and its switch, the curve and the line
/// under it, the correction (the Correction row and AutoEq's suggestion, slice 4), the tone (Preset, the ten sliders,
/// Save as Preset…), Other outputs, and Forget This Output for one that isn't connected. Titled "EQ", large when pushed
/// from You, inline where it is presented with a Done - and (R17) untitled in the Mac's side panel, whose header names
/// the output; a ••• with "Rename…".
///
/// **Drawn** (the redesign, slice R3b - notes/ios.md "The redesign, slice R3b: the Queue, Info and the EQ inside";
/// iEQ.dc.html): on the phone as iEQ - the output as a button across the page (EQOutputButton: AirPlay's own picker
/// under it, the output's name on it), the curve in a well (EQCurveView's `well`), and Correction, Tone, Preamp, Other
/// outputs and Advanced as the look's groups (PhoneGroup), the sliders' knobs round (EQSliders). In Now Playing's sheet
/// (`sheet`, its EQ tab) the top is the sheet's: `‹ Now Playing`, the strip, and at its right "EQ on" as the purple
/// switch (PhoneSwitchStyle - a real Toggle to VoiceOver) and the •••. Pushed on You's stack, the system's bar as
/// before, the switch on the output's card. (The panel review's R17 - notes/ios.md "The panel review, R17: the EQ on
/// both devices (2026-11-26)") On the Mac, Downloaded.dc.html's EQ panel: no bar - a DockHeader (Output, EQ on, the
/// •••) - the curve in its well, and Correction, Tone, Advanced (its checkbox the group's legend) and Preamp as the
/// dock's groups. Every control makes the same EQModel call it did, so the sound is as it was. Neither device's page is a
/// List, so its rows have no swipes: Not now is a button beside the suggestion; a filter is deleted in its editor
/// (Delete Filter), by a long press (a right-click on the Mac) or by VoiceOver's action; Other outputs' Rename and Forget
/// are a long press and VoiceOver's actions on the phone's row, and on either the output's own page's (its ••• Rename…
/// and Forget This Output). The Preset page's own presets swipe on the phone (EQPresetsScreen).
///
/// **Advanced** (3.8, slice 5; one switch per phone, after Other outputs): the curve grows to 220 pt with a handle for
/// each correction filter that is on and the selected one's numbers above it; Correction lists the filters by
/// frequency (each a row to its editor, with its switch, deleted by a long press or a right-click), Add Filter, Import
/// from Files…, Paste and Export…; a changed AutoEq correction goes back to AutoEq's from the Correction row's menu and
/// the •••; and Preamp, after Tone, sets it by hand. Imports from here are previewed over this page, For starting on
/// its output.
///
/// - **Which output** (3.2, Core's EQPage): opened from You or Now Playing's EQ, the page is the output now's and
///   follows the route - only while it is on top (nothing pushed or presented over it, its tab shown, Now Playing not
///   over You), and never under a finger. When it switches, the name crossfades and VoiceOver hears "EQ for …".
///   Opened from Other outputs, it stays on its output. The name sheets and the dialog capture the output they were
///   opened for.
/// - **While Off, every control still works**, and a change turns the EQ on (EQModel says "EQ on").
struct EQScreen: View {
    /// `.now` (You's row, Now Playing's EQ) or `.output(key)` (Other outputs).
    let opened: EQRoute
    /// (R3b) In Now Playing's sheet, its EQ tab's page: the sheet's top (`‹ Now Playing`, the strip) - nil on You's stack,
    /// for a page pushed on the sheet's own, and in the Mac's side panel.
    var sheet: SheetTop? = nil

    @Environment(EQModel.self) private var eq
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.eqDone) private var done
    /// (The Mac redesign, R3) In the Mac's side panel, the dock's EQ tab - (R17) its header the dock's, with no bar.
    @Environment(\.inSidePanel) private var inSidePanel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The sheet's stack, in the sheet over Now Playing; nil on You's.
    @Environment(EQSheetStack.self) private var sheetStack: EQSheetStack?

    /// (R3b) iEQ's groups on the phone; (R17) the Mac's, Downloaded.dc.html's EQ panel.
    private var cards: Bool { !Platform.mac }
    /// (R3b) The phone's page's sides, the room above the curve's well, and under the page (the drawing's foot).
    private static let side: CGFloat = 16
    private static let wellAbove: CGFloat = 12
    private static let foot: CGFloat = 34

    @State private var page: EQPage?
    /// This page, for its own import's preview (3.9).
    @State private var pageID = UUID()
    /// The handle selected (Advanced): its numbers in the capsule.
    @State private var selectedFilter: Int?
    @State private var appeared = false
    @State private var ask: EQNameAsk?
    @State private var forgetting: Forgetting?
    /// The dialog's title, kept while it animates away.
    @State private var forgetTitle = ""

    /// An output to forget, asked first (3.2, 3.12): this page's own (popped once it's gone), or one of Other outputs.
    private struct Forgetting {
        let key: String
        let isPage: Bool
    }

    /// The page as it is - or, before it first appears, as it will be.
    private var current: EQPage {
        if let page { return page }
        if case .output(let key) = opened { return .of(key, route: eq.route.key) }
        return .now(route: eq.route.key)
    }

    /// On top: shown, with nothing pushed or presented over it - no import's preview (3.9) - and, on You's stack, Now
    /// Playing or a shared file's EQ sheet not over it.
    private var onTop: Bool {
        appeared && ask == nil && forgetting == nil && !navigation.eqPreviewUp
            && !(done == nil && (navigation.nowPlayingShown || navigation.eqImportSheet))
    }

    var body: some View {
        let page = current
        let key = page.output
        let output = eq.output(key)
        let setting = eq.setting(output)
        let advanced = eq.advanced
        top(content(page, output: output, setting: setting, advanced: advanced), output: output, setting: setting,
            advanced: advanced)
        .eqNameAlert($ask)
        .confirmationDialog(forgetTitle, isPresented: Binding<Bool>(get: { forgetting != nil }, set: { (up: Bool) -> Void in
            if !up { forgetting = nil }
        }), titleVisibility: .visible, presenting: forgetting) { (asked: Forgetting) in
            Button(EQWords.Outputs.forget.titled, role: .destructive) { forget(asked) }
            Button(EQWords.Outputs.cancel.titled, role: .cancel) {}
                .returnCancels()
        }
        .eqImportPreview(page: pageID)
        .onAppear { appeared = true }
        .onDisappear { appeared = false }
        .onChange(of: onTop, initial: true) { _, top in
            if top { show() } else { self.page?.covered() }
        }
        .onChange(of: eq.route.key) { _, route in
            if self.page?.heard(route: route) == true { switched() }
        }
        .onChange(of: key) { (_: String, _: String) -> Void in selectedFilter = nil }
        // AutoEq's suggestion for the output shown (3.7): asked once a launch, and again when deadwax comes back in reach
        .task(id: SuggestionAsk(key: key, online: reachability.online, correction: setting.correction == nil)) {
            eq.askSuggestion(for: output, client: server.client, online: reachability.online)
        }
    }

    /// (R3b) The page's top. In Now Playing's sheet the sheet's own (`sheetTop`): "EQ on" and the ••• at its right - and
    /// no Done, `‹ Now Playing` puts the sheet down. (R17) In the Mac's side panel no bar: the dock's header
    /// (`dockHeader`), and `‹ EQ` over an output's own page (the page under it: `.eqDockBack`). Elsewhere titled "EQ",
    /// the ••• in the toolbar, and Done
    /// where the page is the sheet's (EQDoneButton), as before.
    @ViewBuilder
    private func top<Content: View>(_ content: Content, output: EQOutput, setting: EQOutputSetting,
                                    advanced: Bool) -> some View {
        if let sheet {
            content
                .sheetTop(sheet) {
                    onSwitch(output, on: setting.on)
                    more(output, setting: setting, advanced: advanced)
                }
        } else if inSidePanel {
            //? (R17) the dock's: no bar - its header (Output, EQ on, the •••) a DockHeader at the page's top on the
            //? panel's ground; an output's own page, pushed on the dock's stack, goes back with `‹ EQ` above it - the
            //? page under it, an EQ page either way (the root none)
            content
                .toolbar(.hidden, for: .navigationBar)
                .safeAreaInset(edge: .top, spacing: 0) {
                    dockHeader(output, setting: setting, advanced: advanced)
                        .background(DWPalette.panel)
                }
                .eqDockBack(opened)
        } else {
            content
                .navigationTitle(EQWords.Screen.title.titled)
                .navigationBarTitleDisplayMode(done == nil && !inSidePanel ? .large : .inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        more(output, setting: setting, advanced: advanced)
                    }
                }
                .eqDoneButton()
        }
    }

    /// The •••: Rename…, and in Advanced "Back to AutoEq's" for a changed AutoEq correction. (R3b) In the sheet's top a
    /// small button of the look's, square - (R17) and in the dock's header, a `.btn.sm`.
    private func more(_ output: EQOutput, setting: EQOutputSetting, advanced: Bool) -> some View {
        let key = output.key
        let small = sheet != nil || inSidePanel
        return Menu {
            Button(EQWords.Screen.rename.titled, systemImage: "pencil") { askRename(key) }
            if advanced && EQAdvancedRules.goesBack(setting.correction) {
                Button(EQWords.Correction.backToAutoEq.titled, systemImage: "arrow.uturn.backward") {
                    eq.backToAutoEq(for: output)
                }
            }
        } label: {
            Image(systemName: small ? "ellipsis" : "ellipsis.circle")
        }
        .modifier(EQMoreLook(inSheet: small))
        .accessibilityLabel(EQWords.Screen.more)
    }

    /// (R3b) "EQ on" (iEQ's top, its words as drawn): the output's switch as the purple switch - PhoneSwitchStyle, a real
    /// Toggle to VoiceOver ("EQ for James's AirPods Pro", its value, a double tap) - in the sheet's top at the small size
    /// in the second colour, on You's page the output card's row at the row's. In the sheet's top from xxxLarge
    /// (`folds`) the switch alone, its words folded away: `‹ Now Playing` (17), "EQ on" (13), the switch (46) and the
    /// ••• (small) take about 372 of a 375-point phone at xxxLarge (about 350 at xxLarge), too little to spare; the
    /// switch alone about 312 (test_ios_nowplaying_pages_look.py works it out, taken wide). VoiceOver's name for it is
    /// the same either way.
    private func onSwitch(_ output: EQOutput, on: Bool) -> some View {
        Toggle(isOn: Binding<Bool>(get: { on }, set: { (now: Bool) -> Void in
            eq.setOn(now, for: output)
        })) {
            if sheet == nil || !Self.folds(dynamicTypeSize) {
                Text(EQWords.Screen.on)
                    .font(Typeface.Phone.text(sheet == nil ? .row : .small))
                    .foregroundStyle(sheet == nil ? DWPalette.text : DWPalette.t2)
            }
        }
        .toggleStyle(.phoneSwitch)
        .accessibilityLabel(EQWords.Screen.toggleSaid(output.name))
    }

    /// (R3b's review) From xxxLarge the sheet's top holds the switch without its words.
    static func folds(_ size: DynamicTypeSize) -> Bool {
        size > .xxLarge
    }

    /// The page: (R3b) iEQ's groups on the phone; (R17) on the Mac, Downloaded.dc.html's EQ panel.
    @ViewBuilder
    private func content(_ page: EQPage, output: EQOutput, setting: EQOutputSetting, advanced: Bool) -> some View {
        let connected = output.key == eq.route.key
        if cards {
            cardsPage(page, output: output, setting: setting, connected: connected, advanced: advanced)
        } else {
            dockPage(page, output: output, setting: setting, connected: connected, advanced: advanced)
        }
    }

    /// What the suggestion is asked again on: the output shown, deadwax in reach, the output without a correction.
    private struct SuggestionAsk: Equatable {
        let key: String
        let online: Bool
        let correction: Bool
    }

    // MARK: the Mac's page (R17, Downloaded.dc.html's EQ panel)

    /// (R17) The Mac's header (the panel's first row, Downloaded.dc.html's): "Output" and the page's output - a pop-up of
    /// Other outputs where the page has them, each to its own page, as Other outputs' rows were - then "EQ on" as a
    /// checkbox and the •••, every button a `.btn.sm` (DockHeader). The output's name is cut short past its room, the
    /// whole in its `.help` and to VoiceOver.
    private func dockHeader(_ output: EQOutput, setting: EQOutputSetting, advanced: Bool) -> some View {
        let page = current
        let connected = output.key == eq.route.key
        let others = EQScreenRules.showsOthers(page)
            ? EQScreenRules.others(eq.settings, shown: output.key, device: Platform.device) : []
        let shown = connected ? output.name : output.name + " · " + EQWords.Screen.notConnected
        return DockHeader {
            Text(EQWords.Screen.output)
                .font(DockType.small)
                .foregroundStyle(DWPalette.t2)
                .accessibilityHidden(true)
            Group {
                if others.isEmpty {
                    Text(shown)
                        .font(DockType.words)
                        .foregroundStyle(DWPalette.head)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Menu {
                        ForEach(others, id: \.key) { (other: EQOutputSetting) in
                            Button {
                                push(.output(other.key))
                            } label: {
                                Text(other.output(Platform.device).name)
                                Text(EQWords.shortShown(other, in: eq.settings))
                            }
                        }
                    } label: {
                        HStack(spacing: DockLook.headerGap) {
                            Text(shown)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            DWCaret(colour: DWPalette.buttonText)
                        }
                    }
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .buttonStyle(DWButtonStyle(size: .small, fills: true))
                }
            }
            .help(shown)
            // (R17's review) as EQOutputHeader's was: the name crossfades when the page follows the route, and VoiceOver
            // reads it as the page's header
            .contentTransition(.opacity)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: output.key)
            .accessibilityLabel(EQWords.Screen.outputSaid(output.name, connected: connected))
            .accessibilityAddTraits(.isHeader)
        } trailing: {
            DWCheckbox(words: EQWords.Screen.on, on: Binding<Bool>(get: { setting.on }, set: { (now: Bool) -> Void in
                eq.setOn(now, for: output)
            }))
            .accessibilityLabel(EQWords.Screen.toggleSaid(output.name))
            more(output, setting: setting, advanced: advanced)
        }
    }

    /// (R17) The Mac's page (Downloaded.dc.html's EQ panel; its sides the dock header's 12, 14 between its parts): the
    /// curve in its well and the line under it; the dock's groups - Correction, Tone, Advanced (its checkbox; on, the
    /// filters in its group, the checkbox its legend) and its note, and in Advanced Preamp; Forget This Output. Each
    /// control makes the same EQModel call the phone's group's does. Other outputs are the header's pop-up; their Rename
    /// and Forget each output's own page's (its ••• Rename…, Forget This Output).
    private func dockPage(_ page: EQPage, output: EQOutput, setting: EQOutputSetting, connected: Bool,
                          advanced: Bool) -> some View {
        let key = output.key
        return EQPageScroll {
            dockCurve(output, setting: setting, connected: connected, held: page.held > 0, advanced: advanced)
            dockCorrection(output, setting: setting, advanced: advanced)
            dockTone(output, tone: setting.tone)
            dockAdvanced(output, setting: setting, advanced: advanced)
            if advanced {
                dockPreamp(output, setting: setting)
            }
            if EQScreenRules.forgets(page, met: eq.settings.output(key) != nil) {
                Button(role: .destructive) {
                    askForget(key, isPage: true)
                } label: {
                    Text(EQWords.Outputs.forgetThis.titled)
                        .lineLimit(1)
                }
                .buttonStyle(DWButtonStyle(kind: .danger, size: .small))
            }
        }
    }

    /// (R17) The curve in its well (`.well`, Downloaded.dc.html's), edge to edge of the page's room - "Not connected: …"
    /// above it for an output that isn't, in Advanced 220 pt with the correction's handles - and under it the line, in
    /// the drawing's `.mono.xs` (for an admin the engine's own words under it when its unit couldn't be made), and the
    /// AirPlay line for an AirPlay output.
    private func dockCurve(_ output: EQOutput, setting: EQOutputSetting, connected: Bool, held: Bool,
                           advanced: Bool) -> some View {
        let key = output.key
        let line = eq.line(key)
        return VStack(alignment: .leading, spacing: DockLook.headerGap) {
            if !connected {
                EQPageNote(EQWords.Screen.notConnectedLine)
            }
            EQCurveView(drawing: eq.drawing(key), name: output.name, animated: !held,
                        height: advanced ? 220 : EQCurveView.height,
                        handles: advanced ? handles(output, correction: setting.correction) : nil, well: true)
                .eqCurveWell()
            Text(line.text)
                .font(DockType.readout)
                .foregroundStyle(line.tone == .quiet ? DWPalette.t3 : Self.cardColour(line.tone))
                .fixedSize(horizontal: false, vertical: true)
            if line.tone == .danger, server.access.seesDetail, let problem = eq.unitProblem {
                Text(problem)
                    .font(DockType.readout)
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if output.isAirPlay {
                EQPageNote(EQWords.Screen.airPlayFooter)
            }
        }
    }

    /// (R17) Correction (the drawing's `.group`): the correction's name, where it's from under it, and the button to the
    /// picker - one row, a right-click Back to AutoEq's in Advanced as the phone's long press (and the •••'s); AutoEq's
    /// suggestion with Not now beside it. One element each for VoiceOver.
    private func dockCorrection(_ output: EQOutput, setting: EQOutputSetting, advanced: Bool) -> some View {
        let key = output.key
        let suggestion = eq.suggestion(key)
        let shows = EQSuggestionRules.shows(output, setting, suggestion, online: reachability.online)
        let value = EQWords.Correction.shown(setting.correction)
        let source = setting.correction.map(EQWords.Correction.source)
        let find = EQWords.Correction.find(output)
        return EQPageGroup(legend: EQWords.Correction.header, note: EQWords.Correction.footer(output)) {
            HStack(spacing: DockLook.factGap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(DockType.words.weight(.semibold))
                        .foregroundStyle(DWPalette.head)
                        .lineLimit(1)
                        .help(value)
                    if let source {
                        Text(source)
                            .font(DockType.label)
                            .foregroundStyle(DWPalette.t2)
                            .lineLimit(1)
                            .help(source)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(find.titled) { push(.correction(key)) }
                    .buttonStyle(DWButtonStyle(size: .small))
            }
            .contentShape(Rectangle())
            .contextMenu {
                if advanced && EQAdvancedRules.goesBack(setting.correction) {
                    Button(EQWords.Correction.backToAutoEq.titled, systemImage: "arrow.uturn.backward") {
                        eq.backToAutoEq(for: output)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(EQWords.Correction.header)
            .accessibilityValue([value, source].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint(find)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { push(.correction(key)) }
            if shows, let suggestion, let lines = suggestion.lines {
                dockSuggestion(output, route: Self.route(suggestion, for: key), lines: lines)
            }
        }
    }

    /// (R17) AutoEq's suggestion (3.7) in Correction's group: its two lines to the profile or the picker, and Not now
    /// beside it, which puts it away for good. One element for VoiceOver: the suggestion, its default action the page,
    /// Not now its action.
    private func dockSuggestion(_ output: EQOutput, route: EQRoute, lines: (title: String, detail: String)) -> some View {
        HStack(spacing: DockLook.factGap) {
            Button {
                push(route)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: DockLook.factGap) {
                    Image(systemName: "wand.and.stars")
                        .font(DockType.small)
                        .foregroundStyle(DWPalette.acc)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lines.title)
                            .font(DockType.words)
                            .foregroundStyle(DWPalette.head)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(lines.detail)
                            .font(DockType.label)
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(EQWords.Correction.notNow.titled) { eq.mark(.notNow, for: output) }
                .buttonStyle(DWButtonStyle(size: .small))
        }
        .padding(.top, DockLook.factRows)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.title)
        .accessibilityHint(lines.detail)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { push(route) }
        .accessibilityAction(named: EQWords.Correction.notNow) { eq.mark(.notNow, for: output) }
        .onAppear { eq.mark(.shown, for: output) }
    }

    /// (R17) Tone (the drawing's `.group`): Preset - the tone's value as a `.btn.sm`, to the presets - and Save as Preset…
    /// while the tone is Custom; the ten sliders (ten stepper rows at the accessibility sizes, 3.15).
    private func dockTone(_ output: EQOutput, tone: EQTone) -> some View {
        let gains = eq.settings.gains(tone)
        let change = { (band: Int, gain: Double) -> Void in
            eq.setBand(band, to: gain, for: output)
        }
        let value = EQWords.Tone.value(tone, in: eq.settings)
        return EQPageGroup(legend: EQWords.Tone.header, note: EQWords.Tone.footer) {
            HStack(spacing: DockLook.factGap) {
                Text(EQWords.Tone.preset)
                    .font(DockType.small)
                    .foregroundStyle(DWPalette.t2)
                    .accessibilityHidden(true)
                Button {
                    push(.presets(output.key))
                } label: {
                    HStack(spacing: DockLook.headerGap) {
                        // a preset of yours may have a long name: the button its words' own width, up to the most, cut
                        // short past it - the whole in `.help` and to VoiceOver (R17's review: never a box of the most,
                        // the words centred in it)
                        EQAtMost(most: EQPageLook.macValueMost) {
                            Text(value)
                                .lineLimit(1)
                        }
                        Image(systemName: "chevron.right")
                            .accessibilityHidden(true)
                    }
                }
                .buttonStyle(DWButtonStyle(size: .small))
                .help(value)
                .accessibilityLabel(EQWords.Tone.preset)
                .accessibilityValue(value)
                Spacer(minLength: 0)
                if Self.isCustom(tone) {
                    Button(EQWords.Tone.saveAsPreset.titled) { askSave(output) }
                        .buttonStyle(DWButtonStyle(size: .small))
                }
            }
            if dynamicTypeSize.isAccessibilitySize {
                ForEach(gains.indices, id: \.self) { band in
                    EQStepperRow(band: band, gain: gains[band], onChange: change, onHold: hold)
                        .font(DockType.words)
                }
            } else {
                EQSliders(gains: gains, onChange: change, onHold: hold)
            }
        }
    }

    /// (R17) Advanced (3.8; the drawing's Advanced `.group`) - (R17's review) said once: off, its checkbox alone; on, the
    /// drawing's group with that checkbox as its legend (EQCheckedGroup), the filters in it. Its note under it either way,
    /// and "64 filters is the most…" above that when Add Filter is faded.
    private func dockAdvanced(_ output: EQOutput, setting: EQOutputSetting, advanced: Bool) -> some View {
        let turned = Binding<Bool>(get: { advanced }, set: { (now: Bool) -> Void in
            eq.advanced = now
        })
        return VStack(alignment: .leading, spacing: DockLook.headerGap) {
            if advanced {
                EQCheckedGroup(legend: EQWords.Advanced.title, on: turned) {
                    dockFilters(output, setting: setting)
                }
                if !EQAdvancedRules.canAdd(setting.correction) {
                    EQPageNote(EQWords.Advanced.mostFilters)
                }
            } else {
                DWCheckbox(words: EQWords.Advanced.title, on: turned)
            }
            EQPageNote(EQWords.Advanced.footer)
        }
    }

    /// (R17) Advanced's filters: the filters low to high in a box, a row each (EQDockFilterRow: its checkbox, its type,
    /// its numbers - a click to its editor, Delete on a right-click), then Add Filter (pushed into its editor; faded at 64
    /// to an ear, saying so), Import…, Paste (3.9) and Export… (3.11).
    @ViewBuilder
    private func dockFilters(_ output: EQOutput, setting: EQOutputSetting) -> some View {
        let key = output.key
        let correction = setting.correction
        let canAdd = EQAdvancedRules.canAdd(correction)
        let rows = EQAdvancedRules.rows(correction, rate: eq.rate(key))
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(rows, id: \.filter.id) { (row: EQFilterRow) in
                    EQDockFilterRow(row: row, last: row.filter.id == rows.last?.filter.id, open: {
                        push(.filter(EQFilterPage(output: key, id: row.filter.id)))
                    }, setOn: { (on: Bool) -> Void in
                        eq.setFilter(row.filter.id, on: on, for: output)
                    }, delete: {
                        eq.deleteFilter(row.filter.id, for: output)
                    })
                }
            }
            .clipShape(DWCorners.boxShape)
            .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
        }
        HStack(spacing: DockLook.headerGap) {
            Button(EQWords.Advanced.addFilter.titled) {
                if let id = eq.addFilter(for: output) { push(.filter(EQFilterPage(output: key, id: id))) }
            }
            .disabled(!canAdd)
            Spacer(minLength: 0)
            EQImportRows(page: pageID, key: key)
            EQExportMenu(setting: setting, settings: eq.settings, rate: eq.rate(key))
                .menuStyle(.button)
                .menuIndicator(.hidden)
        }
        .labelStyle(.titleOnly)
        .buttonStyle(DWButtonStyle(size: .small))
        .padding(.top, DockLook.factRows)
    }

    /// A page pushed from this one - on the sheet's own stack (the dock's too), or You's.
    private func push(_ route: EQRoute) {
        if let sheetStack {
            sheetStack.path.append(route)
        } else {
            navigation.open(.eq(route))
        }
    }

    /// (R17) Preamp (3.8, Advanced): Automatic as a checkbox - deadwax's preamp shown, a fact in M PLUS 1 Code; off,
    /// yours, a stepper of 0.1 dB from -30 to +12 - and its note under the group; when it takes away less than the
    /// curve's top, the amber line that says loud songs may clip.
    private func dockPreamp(_ output: EQOutput, setting: EQOutputSetting) -> some View {
        let drawing = eq.drawing(output.key)
        let hand = { () -> Double? in
            if case .hand(let dB) = setting.preamp { return dB }
            return nil
        }()
        return VStack(alignment: .leading, spacing: DockLook.headerGap) {
            EQPageGroup(legend: EQWords.Preamp.header,
                        note: hand == nil ? EQWords.Preamp.automaticFooter : EQWords.Preamp.handFooter) {
                DWCheckbox(words: EQWords.Preamp.automatic, on: Binding<Bool>(get: { hand == nil }, set: { (now: Bool) -> Void in
                    eq.setAutomaticPreamp(now, for: output)
                }))
                if let hand {
                    Stepper(value: Binding<Double>(get: { hand }, set: { (now: Double) -> Void in
                        eq.setHandPreamp(now, for: output)
                    }), in: -30...12, step: 0.1, onEditingChanged: { (down: Bool) -> Void in hold(down) }) {
                        // in the readout face, on the label's baseline as the fact beside it is: it counts as the
                        // stepper is held
                        HStack(alignment: .firstTextBaseline, spacing: DockLook.factGap) {
                            Text(EQWords.Preamp.row)
                                .font(DockType.small)
                                .foregroundStyle(DWPalette.t2)
                                .frame(width: DockLook.factLabel, alignment: .leading)
                            Text(EQWords.Preamp.value(hand))
                                .font(DockType.readout)
                                .foregroundStyle(DWPalette.text)
                        }
                    }
                    .accessibilityValue(EQWords.decibelsSaid(hand))
                } else {
                    // deadwax's own preamp: it moves as a band is dragged - a number standing alone that ticks, so
                    // it keeps the readout face in a fact row (One typeface, the rest)
                    DockFact(label: EQWords.Preamp.row,
                             value: EQWords.Preamp.value(setting.on ? drawing.preamp : automaticPreamp(output, setting)),
                             ticks: true)
                }
            }
            if let hand, setting.on, drawing.top + hand > 1e-9 {
                EQPageNote(EQWords.Screen.hand(hand, top: drawing.top), colour: DWPalette.amberText)
            }
        }
    }

    /// Advanced's handles (3.8): the correction's filters that are on; the selected one white, its numbers above the
    /// plot. A handle's drag is heard as it goes, and holds the page on its output until it is let go.
    private func handles(_ output: EQOutput, correction: EQCorrection?) -> EQHandles {
        let selected = correction?.filters.first { (f: EQFilter) -> Bool in f.id == selectedFilter && f.on }
        let model = eq
        return EQHandles(handles: EQHandleRules.handles(correction), selected: selected?.id,
                         capsule: selected.map { (f: EQFilter) -> String in EQWords.Advanced.capsule(f) },
                         showsCapsule: true,
                         filter: { (id: Int) -> EQFilter? in
                             model.setting(output).correction?.filters.first { (f: EQFilter) -> Bool in f.id == id }
                         },
                         select: { (id: Int) -> Void in selectedFilter = id },
                         change: { (id: Int, f: EQFilter) -> Void in model.editFilter(id, for: output, to: f) },
                         hold: { (down: Bool) -> Void in hold(down) })
    }

    /// The automatic preamp an output would play at, on - shown while it is Off, as every control still works there.
    private func automaticPreamp(_ output: EQOutput, _ setting: EQOutputSetting) -> Double {
        var on = setting
        on.on = true
        return eq.settings.bank(on, rate: eq.rate(output.key), version: 0).preamp
    }

    /// Where the suggestion goes: one headphone's profile, or the picker, searched (3.7).
    private static func route(_ suggestion: EQSuggestion, for key: String) -> EQRoute {
        if case .one(let row) = suggestion { return .profile(AutoEqPage(output: key, row: row)) }
        return .correction(key)
    }

    // MARK: the phone's groups (R3b, iEQ)

    /// iEQ: the output, the curve and the line under it, then the groups - Correction, Tone, Preamp (in Advanced), Other
    /// outputs, Advanced - and Forget This Output, on the panel's ground. The same sections as the List, each control
    /// the same call.
    private func cardsPage(_ page: EQPage, output: EQOutput, setting: EQOutputSetting, connected: Bool,
                           advanced: Bool) -> some View {
        let key = output.key
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                outputCard(output, on: setting.on, connected: connected)
                curveWell(output, setting: setting, connected: connected, held: page.held > 0, advanced: advanced)
                correctionCard(output, setting: setting, advanced: advanced)
                toneCard(output, tone: setting.tone)
                if advanced {
                    preampCard(output, setting: setting)
                }
                if EQScreenRules.showsOthers(page) {
                    othersCard(key)
                }
                PhoneGroup {
                    Toggle(isOn: Binding<Bool>(get: { advanced }, set: { (now: Bool) -> Void in
                        eq.advanced = now
                    })) {
                        Text(EQWords.Advanced.title)
                            .font(Typeface.Phone.text(.row))
                            .foregroundStyle(DWPalette.text)
                    }
                    .toggleStyle(.phoneSwitch)
                }
                cardNote(EQWords.Advanced.footer)
                if EQScreenRules.forgets(page, met: eq.settings.output(key) != nil) {
                    Button(role: .destructive) {
                        askForget(key, isPage: true)
                    } label: {
                        EQButtonWords(words: EQWords.Outputs.forgetThis)
                    }
                    .buttonStyle(DWButtonStyle(kind: .danger, fills: true))
                    .padding(.top, CGFloat(PhoneLook.groupAbove))
                }
            }
            .padding(.horizontal, Self.side)
            .padding(.top, CGFloat(PhoneLook.topGap) / 2)
            .padding(.bottom, Self.foot)
        }
        .background(DWPalette.panel)
    }

    /// The output (iEQ's first row): its button across the page - AirPlay's picker under it - and, on You's page, "EQ on"
    /// under it (the sheet's is in its top); the AirPlay line for an AirPlay output.
    private func outputCard(_ output: EQOutput, on: Bool, connected: Bool) -> some View {
        VStack(alignment: .leading, spacing: CGFloat(PhoneLook.goGap)) {
            EQOutputButton(output: output, connected: connected, playsTo: eq.settings.setting(for: eq.route).shownName)
            if sheet == nil {
                onSwitch(output, on: on)
            }
            if output.isAirPlay {
                cardNote(EQWords.Screen.airPlayFooter)
            }
        }
    }

    /// The curve (R1c - notes/ios.md "The redesign, slice R1c: the phone is flat (2026-11-25)": on the page, no well -
    /// `.dw.ph div.well:not(.sfield)`), "Not connected: …" above it for an output that isn't, and the line under it -
    /// with, for an admin, the engine's own words when its unit couldn't be made. In Advanced 220 pt with the
    /// correction's handles, as the List's. Its lines keep the well's colours (`well: true`), the drawing's own.
    private func curveWell(_ output: EQOutput, setting: EQOutputSetting, connected: Bool, held: Bool,
                           advanced: Bool) -> some View {
        let key = output.key
        let line = eq.line(key)
        return VStack(alignment: .leading, spacing: CGFloat(PhoneLook.groupEnds) * 3) {
            if !connected {
                cardNote(EQWords.Screen.notConnectedLine, above: 0)
            }
            EQCurveView(drawing: eq.drawing(key), name: output.name, animated: !held,
                        height: advanced ? 220 : EQCurveView.height,
                        handles: advanced ? handles(output, correction: setting.correction) : nil, well: true)
            cardNote(line.text, colour: Self.cardColour(line.tone), above: 0)
            if line.tone == .danger, server.access.seesDetail, let problem = eq.unitProblem {
                Text(problem)
                    .font(Typeface.Phone.mono(.extraSmall))
                    .foregroundStyle(DWPalette.t2)
                    .textSelection(.enabled)
            }
        }
        .padding(.top, Self.wellAbove)
    }

    /// Correction (iEQ's group): the correction - its name, where it's from under it - to the picker, its long press
    /// Back to AutoEq's in Advanced as the List's; AutoEq's suggestion with Not now beside it; in Advanced the filters,
    /// Add Filter, Import from Files…, Paste and Export….
    @ViewBuilder
    private func correctionCard(_ output: EQOutput, setting: EQOutputSetting, advanced: Bool) -> some View {
        let suggestion = eq.suggestion(output.key)
        let shows = EQSuggestionRules.shows(output, setting, suggestion, online: reachability.online)
        let value = EQWords.Correction.shown(setting.correction)
        let source = setting.correction.map(EQWords.Correction.source)
        PhoneGroup(legend: EQWords.Correction.header) {
            EQLink(route: .correction(output.key)) {
                PhoneGo {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(value)
                            .font(Typeface.Phone.text(.row).weight(.semibold))
                        if let source {
                            Text(source)
                                .font(Typeface.Phone.text(.extraSmall))
                                .foregroundStyle(DWPalette.t2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PhoneChevron()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(EQWords.Correction.header)
                .accessibilityValue([value, source].compactMap { $0 }.joined(separator: ", "))
            }
            .buttonStyle(.plain)
            //? (R3b's review) the List's long press on the Correction row: Back to AutoEq's (also the •••'s)
            .contextMenu {
                if advanced && EQAdvancedRules.goesBack(setting.correction) {
                    Button(EQWords.Correction.backToAutoEq.titled, systemImage: "arrow.uturn.backward") {
                        eq.backToAutoEq(for: output)
                    }
                }
            }
            if shows, let suggestion, let lines = suggestion.lines {
                suggestionRow(output, route: Self.route(suggestion, for: output.key), lines: lines)
            }
            if advanced {
                cardAdvancedRows(output, setting: setting)
            }
        }
        cardNote(EQWords.Correction.footer(output))
    }

    /// AutoEq's suggestion (3.7) in Correction's group: its two lines to the profile or the picker, and Not now beside it
    /// - a button, where the List's row is swiped - which puts it away for good. One element for VoiceOver: the link,
    /// Not now its action, as before. Stacked at the accessibility sizes.
    private func suggestionRow(_ output: EQOutput, route: EQRoute, lines: (title: String, detail: String)) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CGFloat(PhoneLook.goGap)))
            : AnyLayout(HStackLayout(spacing: CGFloat(PhoneLook.goGap)))
        return layout {
            EQLink(route: route) {
                HStack(alignment: .firstTextBaseline, spacing: CGFloat(PhoneLook.goGap)) {
                    Image(systemName: "wand.and.stars")
                        .foregroundStyle(DWPalette.acc)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lines.title)
                            .font(Typeface.Phone.text(.row))
                            .foregroundStyle(DWPalette.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(lines.detail)
                            .font(Typeface.Phone.text(.extraSmall))
                            .foregroundStyle(DWPalette.t2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PhoneChevron()
                }
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            .accessibilityAction(named: EQWords.Correction.notNow) { eq.mark(.notNow, for: output) }
            Button {
                eq.mark(.notNow, for: output)
            } label: {
                EQButtonWords(words: EQWords.Correction.notNow)
            }
            .buttonStyle(DWButtonStyle(size: .small))
            //? VoiceOver's is the link's action: one element
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CGFloat(PhoneLook.groupEnds) * 3)
        .lookHeight(PhoneLook.goRow)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        .onAppear { eq.mark(.shown, for: output) }
    }

    /// Advanced's rows in Correction's group (3.8): the filters low to high, each to its editor with its switch - Delete
    /// on a long press, where the List's row is swiped, and VoiceOver's action; Add Filter; Import from Files… and
    /// Paste; Export….
    @ViewBuilder
    private func cardAdvancedRows(_ output: EQOutput, setting: EQOutputSetting) -> some View {
        let key = output.key
        let correction = setting.correction
        let canAdd = EQAdvancedRules.canAdd(correction)
        ForEach(EQAdvancedRules.rows(correction, rate: eq.rate(key)), id: \.filter.id) { (row: EQFilterRow) in
            EQPhoneFilterRow(row: row, open: {
                push(.filter(EQFilterPage(output: key, id: row.filter.id)))
            }, setOn: { (on: Bool) -> Void in
                eq.setFilter(row.filter.id, on: on, for: output)
            }, delete: {
                eq.deleteFilter(row.filter.id, for: output)
            })
        }
        Button {
            if let id = eq.addFilter(for: output) { push(.filter(EQFilterPage(output: key, id: id))) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label(EQWords.Advanced.addFilter.titled, systemImage: "plus")
                if !canAdd {
                    Text(EQWords.Advanced.mostFilters)
                        .font(Typeface.Phone.text(.extraSmall))
                        .foregroundStyle(DWPalette.t2)
                }
            }
        }
        .buttonStyle(EQCardRowStyle())
        .disabled(!canAdd)
        EQImportRows(page: pageID, key: key)
            .buttonStyle(EQCardRowStyle())
        EQExportMenu(setting: setting, settings: eq.settings, rate: eq.rate(key))
            .menuStyle(.button)
            .buttonStyle(EQCardRowStyle())
    }

    /// Tone (iEQ's group): Preset to the presets, the ten sliders - ten stepper rows at the accessibility sizes (3.15) -
    /// and Save as Preset… while the tone is Custom.
    @ViewBuilder
    private func toneCard(_ output: EQOutput, tone: EQTone) -> some View {
        let gains = eq.settings.gains(tone)
        let change = { (band: Int, gain: Double) -> Void in
            eq.setBand(band, to: gain, for: output)
        }
        PhoneGroup(legend: EQWords.Tone.header) {
            EQLink(route: .presets(output.key)) {
                PhoneGo {
                    Text(EQWords.Tone.preset)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(EQWords.Tone.value(tone, in: eq.settings))
                        .font(Typeface.Phone.text(.small))
                        .foregroundStyle(DWPalette.t2)
                    PhoneChevron()
                }
            }
            .buttonStyle(.plain)
            if dynamicTypeSize.isAccessibilitySize {
                ForEach(gains.indices, id: \.self) { band in
                    EQStepperRow(band: band, gain: gains[band], onChange: change, onHold: hold)
                        .font(Typeface.Phone.text(.row))
                        .padding(.vertical, CGFloat(PhoneLook.groupEnds) * 3)
                        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
                }
            } else {
                EQSliders(gains: gains, onChange: change, onHold: hold)
                    .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
            }
            if Self.isCustom(tone) {
                Button(EQWords.Tone.saveAsPreset.titled) { askSave(output) }
                    .buttonStyle(EQCardRowStyle())
            }
        }
        cardNote(EQWords.Tone.footer)
    }

    /// Preamp (3.8, Advanced), as the List's: Automatic as the purple switch - deadwax's preamp shown; off, yours, a
    /// stepper of 0.1 dB from -30 to +12 - and the lines under it.
    @ViewBuilder
    private func preampCard(_ output: EQOutput, setting: EQOutputSetting) -> some View {
        let drawing = eq.drawing(output.key)
        let hand = { () -> Double? in
            if case .hand(let dB) = setting.preamp { return dB }
            return nil
        }()
        PhoneGroup(legend: EQWords.Preamp.header) {
            Toggle(isOn: Binding<Bool>(get: { hand == nil }, set: { (now: Bool) -> Void in
                eq.setAutomaticPreamp(now, for: output)
            })) {
                Text(EQWords.Preamp.automatic)
                    .font(Typeface.Phone.text(.row))
                    .foregroundStyle(DWPalette.text)
            }
            .toggleStyle(.phoneSwitch)
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
            if let hand {
                Stepper(value: Binding<Double>(get: { hand }, set: { (now: Double) -> Void in
                    eq.setHandPreamp(now, for: output)
                }), in: -30...12, step: 0.1, onEditingChanged: { (down: Bool) -> Void in hold(down) }) {
                    // on the label's baseline, as `.kv` is (25 Nov): centred, the readout would sit higher
                    HStack(alignment: .firstTextBaseline, spacing: CGFloat(PhoneLook.kvGap)) {
                        Text(EQWords.Preamp.row)
                            .foregroundStyle(DWPalette.kvLabel)
                        Spacer(minLength: 0)
                        Text(EQWords.Preamp.value(hand))
                            .font(Typeface.Phone.mono(.small))
                            .foregroundStyle(DWPalette.t2)
                    }
                    .font(Typeface.Phone.text(.row))
                }
                .accessibilityValue(EQWords.decibelsSaid(hand))
                .lookHeight(PhoneLook.kvRow)
                .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
            } else {
                // deadwax's own preamp, in the readout face as iEQ draws it (25 Nov): it moves as a band is dragged -
                // a number standing alone that ticks, so it keeps that face in a fact row (One typeface, the rest)
                PhoneKV(label: EQWords.Preamp.row,
                        value: EQWords.Preamp.value(setting.on ? drawing.preamp : automaticPreamp(output, setting)),
                        ticks: true)
            }
        }
        cardNote(hand == nil ? EQWords.Preamp.automaticFooter : EQWords.Preamp.handFooter)
        if let hand, setting.on, drawing.top + hand > 1e-9 {
            cardNote(EQWords.Screen.hand(hand, top: drawing.top), colour: DWPalette.amberText)
        }
    }

    /// Other outputs (3.12) as a group: each to its own page - Rename and Forget (never the speaker) on a long press,
    /// where the List's row is swiped, and VoiceOver's actions on the row; on the output's own page its ••• Rename… and
    /// Forget This Output.
    private func othersCard(_ key: String) -> some View {
        PhoneGroup(legend: EQWords.Outputs.others) {
            ForEach(EQScreenRules.others(eq.settings, shown: key, device: Platform.device), id: \.key) { other in
                EQLink(route: .output(other.key)) {
                    EQOtherOutputRow(output: other.output(Platform.device), short: EQWords.shortShown(other, in: eq.settings))
                }
                .buttonStyle(.plain)
                //? (R3b's review) the List's swipe, as a long press: the group isn't a List
                .contextMenu {
                    Button(EQWords.Outputs.rename.titled, systemImage: "pencil") { askRename(other.key) }
                    if EQScreenRules.forgets(other.key) {
                        Button(EQWords.Outputs.forget.titled, systemImage: "trash", role: .destructive) {
                            askForget(other.key, isPage: false)
                        }
                    }
                }
                .accessibilityActions {
                    if EQScreenRules.forgets(other.key) {
                        Button(EQWords.Outputs.forget) { askForget(other.key, isPage: false) }
                    }
                    Button(EQWords.Outputs.rename) { askRename(other.key) }
                }
            }
        }
    }

    /// A line under a group, or above and under the curve: the small words in the second colour (amber, danger's red,
    /// where the line says so), at the legend's side.
    private func cardNote(_ words: String, colour: Color = DWPalette.t2, above: CGFloat = 6) -> some View {
        Text(words)
            .font(Typeface.Phone.text(.small))
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, above)
            .padding(.horizontal, CGFloat(PhoneLook.legendSide))
    }

    /// The line's colour on the phone: the second colour, the look's amber, danger's red.
    private static func cardColour(_ tone: EQLine.Tone) -> Color {
        switch tone {
        case .quiet: return DWPalette.t2
        case .amber: return DWPalette.amberText
        case .danger: return DWPalette.redChipText
        }
    }

    // MARK: following the route (3.2)

    /// On top again (first shown, Back, an alert gone): the page made the first time; after, the route as it is now
    /// heard, and the page switched to it if it moved while covered.
    private func show() {
        guard page != nil else {
            page = current
            return
        }
        page?.heard(route: eq.route.key)
        if page?.shown() == true { switched() }
    }

    /// A finger down on a slider or a stepper (true), or up: the page never switches under it, and the file is
    /// written once they're all up.
    private func hold(_ down: Bool) {
        if down {
            page?.hold()
            eq.hold()
        } else {
            eq.release()
            if page?.release() == true { switched() }
        }
    }

    /// The page switched to the route: VoiceOver hears "EQ for James's AirPods Pro" (the name crossfades itself - the
    /// phone's EQOutputButton's, the Mac's dock header's).
    private func switched() {
        guard let key = page?.output else { return }
        EQModel.say(EQWords.Said.route(eq.output(key).name))
    }

    // MARK: asking

    private func askRename(_ key: String) {
        let model = eq
        let kept = model.settings.output(key)
        ask = EQNameAsk(title: EQWords.Outputs.renameTitle, placeholder: kept?.name ?? model.output(key).name,
                        text: kept?.renamed ?? "", save: EQWords.Outputs.save, cancel: EQWords.Outputs.cancel,
                        done: { (name: String) -> String? in
                            model.rename(key, to: name)
                            return nil
                        })
    }

    private func askSave(_ output: EQOutput) {
        let model = eq
        ask = EQNameAsk(title: EQWords.Presets.saveTitle, placeholder: EQWords.Presets.name, save: EQWords.Presets.save,
                        cancel: EQWords.Presets.cancel, done: { (name: String) -> String? in
                            model.savePreset(name, from: output).map(EQWords.Presets.problem)
                        })
    }

    private func askForget(_ key: String, isPage: Bool) {
        forgetTitle = EQWords.Outputs.forgetQuestion(eq.output(key).name)
        forgetting = Forgetting(key: key, isPage: isPage)
    }

    private func forget(_ asked: Forgetting) {
        eq.forget(asked.key)
        if asked.isPage { dismiss() }
    }

    // MARK: words and colours

    private static func isCustom(_ tone: EQTone) -> Bool {
        if case .custom = tone { return true }
        return false
    }
}

/// (R17) A filter's row on the Mac (Advanced's box, Downloaded.dc.html's `.box .row`): its checkbox, its type, and its
/// numbers ("105 Hz · +2.6 dB · Left · Q 0.70" - R17's review: the ear before the width, `macDetail`, so a line cut
/// short loses the width and never the ear) in M PLUS 1 Code in the second colour - the look's amber for a filter left
/// out at this rate, and under the row "Above what this output plays, so it's left out.", as the phone's row says it -
/// as tall as View ▸ Row Size's rows, on the box's rowline; a click opens its editor, a right-click has Delete. Cut short
/// past the panel's room, the whole in its `.help`. One element for VoiceOver, as the phone's row: "Filter 3: peak at
/// 8903 hertz, plus 6 decibels, Q 1.66", its value On or Off, its double tap the editor, its actions Delete and Turn Off
/// (or On).
struct EQDockFilterRow: View {
    let row: EQFilterRow
    /// The box's last row: no rowline under it, the box's edge is.
    let last: Bool
    let open: () -> Void
    let setOn: (Bool) -> Void
    let delete: () -> Void

    var body: some View {
        let f = row.filter
        let type = EQWords.Advanced.type(f.kind)
        let detail = EQWords.Advanced.macDetail(f)
        // its words worked out apart from the view, so the compiler checks each on its own (one expression timed out)
        let whole: String = row.leftOut ? type + " " + detail + "\n" + EQWords.Advanced.above : type + " " + detail
        let spoken: String = EQWords.Advanced.said(f, number: row.number)
            + (row.leftOut ? ". " + EQWords.Advanced.above : "")
        let toggle: String = f.on ? EQWords.Advanced.turnOff : EQWords.Advanced.turnOn
        let state: String = f.on ? EQWords.Advanced.on : EQWords.Advanced.off
        let numbers: Color = row.leftOut ? DWPalette.amberText : DWPalette.t2
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: DockLook.factGap) {
                DWCheckbox(words: EQWords.Advanced.switchSaid(row.number), on: Binding<Bool>(get: { f.on }, set: setOn),
                           showsWords: false)
                Button(action: open) {
                    HStack(spacing: DockLook.factGap) {
                        Text(type.titled)
                            .font(DockType.words)
                            .foregroundStyle(DWPalette.head)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text(detail)
                            .font(DockType.readout)
                            .foregroundStyle(numbers)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .dockRowHeight()
            if row.leftOut {
                // (R17's review) why it is amber, under the row as the phone's says it: under its type, past the checkbox
                Text(EQWords.Advanced.above)
                    .font(DockType.label)
                    .foregroundStyle(DWPalette.amberText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, EQPageLook.macCheckbox + DockLook.factGap)
                    .padding(.bottom, DockLook.headerGap)
            }
        }
        .padding(.horizontal, DockLook.rowSide)
        .overlay(alignment: .bottom) {
            if !last { DWRule(colour: DWPalette.rowline) }
        }
        .help(whole)
        .contextMenu {
            Button(EQWords.Advanced.delete.titled, systemImage: "trash", role: .destructive, action: delete)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityValue(state)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .accessibilityAction(named: EQWords.Advanced.delete, delete)
        .accessibilityAction(named: toggle) { setOn(!f.on) }
    }
}

/// (R3b) A filter's row on the phone (Correction's group): its type at the row's 16 in white, its numbers in mono in
/// the second colour, the look's amber for one left out, 46 tall at least on the group's hairline; its switch the phone's
/// own (PhoneSwitchStyle, as every switch on the phone's pages - the knob the look's), "Filter 3 on" to VoiceOver. The
/// group isn't a List, so it has no swipe: a long press has Delete, as the List's swipe had; VoiceOver's actions Delete
/// and Turn Off (or On), as the Mac's row's (R17: EQDockFilterRow).
struct EQPhoneFilterRow: View {
    let row: EQFilterRow
    let open: () -> Void
    let setOn: (Bool) -> Void
    let delete: () -> Void

    var body: some View {
        let f = row.filter
        HStack(spacing: CGFloat(PhoneLook.goGap)) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: CGFloat(PhoneLook.groupEnds)) {
                    Text(EQWords.Advanced.type(f.kind).titled)
                        .font(Typeface.Phone.text(.row))
                        .foregroundStyle(DWPalette.text)
                    Text(EQWords.Advanced.detail(f))
                        .font(Typeface.Phone.mono(.extraSmall))
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                    if row.leftOut {
                        Text(EQWords.Advanced.above)
                            .font(Typeface.Phone.text(.extraSmall))
                            .foregroundStyle(DWPalette.amberText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(EQWords.Advanced.said(f, number: row.number)
                                + (row.leftOut ? ". " + EQWords.Advanced.above : ""))
            .accessibilityValue(f.on ? EQWords.Advanced.on : EQWords.Advanced.off)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: EQWords.Advanced.delete, delete)
            .accessibilityAction(named: f.on ? EQWords.Advanced.turnOff : EQWords.Advanced.turnOn) { setOn(!f.on) }
            Toggle(isOn: Binding<Bool>(get: { f.on }, set: setOn)) {
                EmptyView()
            }
            .toggleStyle(.phoneSwitch)
            .fixedSize()
            .accessibilityLabel(EQWords.Advanced.switchSaid(row.number))
        }
        .padding(.vertical, CGFloat(PhoneLook.groupEnds) * 3)
        .lookHeight(PhoneLook.goRow)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        .contentShape(Rectangle())
        .contextMenu {
            Button(EQWords.Advanced.delete.titled, systemImage: "trash", role: .destructive, action: delete)
        }
    }
}

/// (R3b) The •••'s face: in the sheet's top a small button of the look's (square, the glyph in the button's words), as
/// the Queue's top's buttons are; elsewhere the system's toolbar ellipsis, as before.
private struct EQMoreLook: ViewModifier {
    let inSheet: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if inSheet {
            content
                .menuStyle(.button)
                .buttonStyle(DWButtonStyle(size: .small))
                .menuIndicator(.hidden)
        } else {
            content
        }
    }
}

/// (R3b) A group's row that does something (Add Filter, Save as Preset…, Import from Files…, Export…): its words at the
/// row's 16 in white, 46 tall at least on the group's hairline, the card's colour under it while pressed, faded while it
/// can't be used.
private struct EQCardRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        EQCardRowBody(configuration: configuration)
    }
}

private struct EQCardRowBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        configuration.label
            .font(Typeface.Phone.text(.row))
            .foregroundStyle(DWPalette.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, CGFloat(PhoneLook.groupEnds) * 3)
            .lookHeight(PhoneLook.goRow)
            .background {
                if configuration.isPressed { DWPalette.card }
            }
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : DWPalette.off)
    }
}

/// (R3b) A button's words on the phone's EQ page (Not now, Forget This Output): one line, three at the accessibility
/// sizes, centred.
private struct EQButtonWords: View {
    let words: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(words.titled)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.center)
    }
}
