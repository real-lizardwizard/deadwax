import DeadwaxCore
import SwiftUI

/// The presets (eq.md 3.6), pushed from an EQ page's Preset row and bound to that page's output (3.2): whatever connects
/// while it is open, a choice here goes to the output it was opened for - heard if that is the one playing, kept if
/// not, and then a line at its top says so. Apple's own pattern (Settings > Music > EQ): a pushed list, a checkmark on
/// the chosen one, the page staying as you tap, so you can listen through several; Back returns.
///
/// - **Custom** comes first while the tone is Custom - and stays for the page's life once it has been, so tapping it
///   puts back where you left the sliders after trying a few presets.
/// - **The nine built-ins**, in 3.6's order, each with its note.
/// - **Your presets**, when you have any: their names, no note; Rename and Delete on a swipe and a long press on the
///   phone, a right-click and VoiceOver's actions on the Mac. Deleting the one an output uses leaves its sliders where
///   they were, as Custom.
///
/// Rows as Normalization's (PlaybackSection): one element each, the name its label, the note its hint, `.isSelected`
/// on the chosen one - and a row chooses only when it is tapped (EQChoiceRow): opening the page chooses nothing.
///
/// **Drawn** (the panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)"): flat
/// on the phone, its groups drawn as R1c's (PhoneGroup's) under the system's bar - (R17's review) on a plain List
/// (EQPageList), so your presets swipe as they did before R17; on the Mac the dock's groups under `‹ EQ` (the page it
/// was pushed from: `.eqDockBack`) and the page's name (EQPageTitle), a right-click for the swipe.
struct EQPresetsScreen: View {
    let key: String

    @Environment(EQModel.self) private var eq
    /// Custom's gains, from the first time the tone was Custom while the page was open.
    @State private var custom: [Double]?
    @State private var ask: EQNameAsk?

    var body: some View {
        let output = eq.output(key)
        let tone = eq.setting(output).tone
        let gone = EQScreenRules.goneLine(.pushed(key, route: eq.route.key), name: output.name)
        let yours = eq.settings.presets
        page {
            EQPageTitle(words: EQWords.Presets.title.titled)
            if let gone {
                EQPageNote(gone)
                    .eqListRow()
            }
            group(nil) {
                if let custom {
                    EQChoiceRow(name: EQWords.Presets.custom.titled, note: EQWords.Presets.customNote,
                                chosen: Self.isCustom(tone)) {
                        eq.choose(.custom(custom), for: output)
                    }
                    .eqListRow()
                }
                ForEach(EQGraphic.presets, id: \.id) { (preset: EQPreset) in
                    EQChoiceRow(name: preset.name, note: preset.note, chosen: tone == .preset(preset.id)) {
                        eq.choose(.preset(preset.id), for: output)
                    }
                    .eqListRow(last: preset.id == EQGraphic.presets.last?.id)
                }
            }
            if !yours.isEmpty {
                group(EQWords.Presets.yours) {
                    ForEach(yours, id: \.id) { (preset: EQYourPreset) in
                        EQChoiceRow(name: preset.name, note: nil, chosen: tone == .yours(preset.id)) {
                            eq.choose(.yours(preset.id), for: output)
                        }
                        .modifier(YourPresetActions(rename: { askRename(preset) }, delete: { eq.deletePreset(preset.id) }))
                        .eqListRow(last: preset.id == yours.last?.id)
                    }
                }
            }
        }
        .navigationTitle(EQWords.Presets.title.titled)
        .eqDoneButton()
        .eqDockBack(.presets(key))
        .eqNameAlert($ask)
        .onChange(of: tone, initial: true) { _, now in
            if case .custom(let gains) = now { custom = gains }
        }
    }

    /// (R17's review) The page: on the Mac EQPageScroll's, its parts the dock's; on the phone a plain List drawn flat
    /// (EQPageList), so your presets' rows swipe.
    @ViewBuilder
    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if Platform.mac {
            EQPageScroll {
                content()
            }
        } else {
            EQPageList {
                content()
            }
        }
    }

    /// A group of the page's: on the Mac the dock's (EQPageGroup), its rows in it; on the phone its legend - or, with
    /// none, its room - a row of the List's own above its rows (EQListHead), each row the List's (`eqListRow`).
    @ViewBuilder
    private func group<Rows: View>(_ legend: String?, @ViewBuilder rows: () -> Rows) -> some View {
        if Platform.mac {
            EQPageGroup(legend: legend) {
                rows()
            }
        } else {
            EQListHead(legend: legend)
            rows()
        }
    }

    private func askRename(_ preset: EQYourPreset) {
        let model = eq
        let id = preset.id
        ask = EQNameAsk(title: EQWords.Presets.renameTitle, placeholder: EQWords.Presets.name, text: preset.name,
                        save: EQWords.Presets.save, cancel: EQWords.Presets.cancel,
                        done: { (name: String) -> String? in
                            model.renamePreset(id, to: name).map(EQWords.Presets.problem)
                        })
    }

    private static func isCustom(_ tone: EQTone) -> Bool {
        if case .custom = tone { return true }
        return false
    }
}

/// (R17's review) Your preset's Rename and Delete: on the phone a swipe, as before R17 (Delete red, at the trailing
/// edge, never a full swipe: the row stays until you choose one), and a long press; on the Mac a right-click and
/// VoiceOver's actions - a swipe's buttons are VoiceOver's actions on the phone already.
private struct YourPresetActions: ViewModifier {
    let rename: () -> Void
    let delete: () -> Void

    @ViewBuilder func body(content: Content) -> some View {
        let menu = content.contextMenu {
            Button(EQWords.Presets.rename.titled, systemImage: "pencil", action: rename)
            Button(EQWords.Presets.delete.titled, systemImage: "trash", role: .destructive, action: delete)
        }
        if Platform.mac {
            menu.accessibilityActions {
                Button(EQWords.Presets.rename, action: rename)
                Button(EQWords.Presets.delete, action: delete)
            }
        } else {
            menu.swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(EQWords.Presets.delete.titled, role: .destructive, action: delete)
                Button(EQWords.Presets.rename.titled, action: rename)
            }
        }
    }
}
