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
/// - **Your presets**, when you have any: their names, no note; Rename and Delete on a long press (a right-click on the
///   Mac), and VoiceOver's actions. Deleting the one an output uses leaves its sliders where they were, as Custom.
///
/// Rows as Normalization's (PlaybackSection): one element each, the name its label, the note its hint, `.isSelected`
/// on the chosen one - and a row chooses only when it is tapped (EQChoiceRow): opening the page chooses nothing.
///
/// **Drawn** (the panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)"): flat
/// on the phone, its groups R1c's (PhoneGroup) under the system's bar; on the Mac the dock's groups under `‹ EQ` and
/// the page's name (`.dockBack`, EQPageTitle) - no List, no swipes.
struct EQPresetsScreen: View {
    let key: String

    @Environment(EQModel.self) private var eq
    @Environment(\.inSidePanel) private var inSidePanel
    /// Custom's gains, from the first time the tone was Custom while the page was open.
    @State private var custom: [Double]?
    @State private var ask: EQNameAsk?

    var body: some View {
        let output = eq.output(key)
        let tone = eq.setting(output).tone
        let gone = EQScreenRules.goneLine(.pushed(key, route: eq.route.key), name: output.name)
        EQPageScroll {
            EQPageTitle(words: EQWords.Presets.title)
            if let gone {
                EQPageNote(gone)
            }
            EQPageGroup {
                if let custom {
                    EQChoiceRow(name: EQWords.Presets.custom, note: EQWords.Presets.customNote,
                                chosen: Self.isCustom(tone)) {
                        eq.choose(.custom(custom), for: output)
                    }
                }
                ForEach(EQGraphic.presets, id: \.id) { (preset: EQPreset) in
                    EQChoiceRow(name: preset.name, note: preset.note, chosen: tone == .preset(preset.id)) {
                        eq.choose(.preset(preset.id), for: output)
                    }
                }
            }
            if !eq.settings.presets.isEmpty {
                EQPageGroup(legend: EQWords.Presets.yours) {
                    ForEach(eq.settings.presets, id: \.id) { (preset: EQYourPreset) in
                        EQChoiceRow(name: preset.name, note: nil, chosen: tone == .yours(preset.id)) {
                            eq.choose(.yours(preset.id), for: output)
                        }
                        //? the List's swipe, as a long press (a right-click on the Mac): the page isn't a List now
                        .contextMenu {
                            Button(EQWords.Presets.rename, systemImage: "pencil") { askRename(preset) }
                            Button(EQWords.Presets.delete, systemImage: "trash", role: .destructive) {
                                eq.deletePreset(preset.id)
                            }
                        }
                        .accessibilityActions {
                            Button(EQWords.Presets.rename) { askRename(preset) }
                            Button(EQWords.Presets.delete) { eq.deletePreset(preset.id) }
                        }
                    }
                }
            }
        }
        .navigationTitle(EQWords.Presets.title)
        .eqDoneButton()
        .dockBack(inSidePanel ? EQWords.nowPlaying : nil)
        .eqNameAlert($ask)
        .onChange(of: tone, initial: true) { _, now in
            if case .custom(let gains) = now { custom = gains }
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
