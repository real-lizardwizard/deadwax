import DeadwaxCore
import SwiftUI

/// What a name sheet asks for (eq.md 3.2, 3.6): Rename Output, Save as Preset, Rename Preset - its title, the field's
/// placeholder and first text, its two buttons, and what Save does: nil when it was saved, else the problem in words.
/// `done` captures the output or preset it was opened for, so whatever connects while it is up, the name goes there.
struct EQNameAsk: Identifiable {
    var id = UUID()
    var title: String
    var placeholder: String
    var text = ""
    var save: String
    var cancel: String
    let done: @MainActor (String) -> String?
}

extension View {
    /// The name sheet: a field, Save and Cancel. Refused, it stays up with the problem under the field - "Give it a
    /// name.", "There's already a preset called "Bass Boost"." - and what was typed. `ask` is nil again once it has
    /// saved or been cancelled (Cancel, Escape on the Mac, or the sheet put down), and stays set while it is up, so a
    /// page can tell it is covered.
    ///
    /// (The panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)") A sheet of the
    /// look's where it was iOS's alert: James, 25 Nov, "any place you can input text should be a box" - an alert's field
    /// is iOS's own, so the name's field is the look's well (HoldoutField) in a sheet of its own on the EQ's ground,
    /// Cancel at its top left and Save at its right, as the import's preview has them. (R17's review) On the Mac a small
    /// sheet (EQMacPage.nameSheet), never the window's height; while it is up Escape is its Cancel's alone - the dock's
    /// own key stands aside (`dockHoldsEscape`) - and Return with Save's own key saves once.
    func eqNameAlert(_ ask: Binding<EQNameAsk?>) -> some View {
        modifier(EQNameAlert(ask: ask))
    }
}

private struct EQNameAlert: ViewModifier {
    @Binding var ask: EQNameAsk?

    func body(content: Content) -> some View {
        content
            // (R17's review) the dock's Escape stands aside while the sheet is up: Escape is the sheet's Cancel alone
            .dockHoldsEscape(ask != nil)
            .appSheet(item: $ask) { (asked: EQNameAsk) in
                EQNameSheet(asked: asked) { ask = nil }
                    .macSheet()
                    .sizedSheet(EQMacPage.nameSheet)
            }
    }
}

/// The sheet itself: its title in its bar, Cancel (Escape on the Mac) and Save; the field on the look's well with the
/// cursor in it, Return saving; a refusal's words under it in the problem's red, what was typed kept - and (R17's
/// review) said to VoiceOver, as the alert's message was heard.
private struct EQNameSheet: View {
    let asked: EQNameAsk
    let close: () -> Void

    @State private var text: String
    /// Save's refusal, in words: shown until the next Save.
    @State private var problem: String?
    /// (R17's review) Saved already: Return in the field and Save's own key (Return, on the Mac) both press Save - the
    /// second finds it saved. A reference, so the second sees the first at once, in the same key press.
    @State private var saved = SaveOnce()
    @FocusState private var typing: Typing?

    /// The sheet's one field.
    private enum Typing: Hashable {
        case name
    }

    init(asked: EQNameAsk, close: @escaping () -> Void) {
        self.asked = asked
        self.close = close
        _text = State(initialValue: asked.text)
    }

    var body: some View {
        NavigationStack {
            EQPageScroll {
                VStack(alignment: .leading, spacing: CGFloat(PhoneLook.groupEnds) * 3) {
                    TextField(asked.placeholder, text: $text, prompt: Text(asked.placeholder))
                        .submitLabel(.done)
                        .onSubmit(save)
                        .focused($typing, equals: .name)
                        .modifier(HoldoutField(focus: $typing, field: .name))
                        .accessibilityLabel(asked.title)
                    if let problem {
                        EQPageNote(problem, colour: DWPalette.redChipText)
                    }
                }
                .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupAbove))
            }
            .navigationTitle(asked.title.titled)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(asked.cancel.titled, action: close)
                        .escapeCloses()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        Text(asked.save.titled).bold()
                    }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(DWPalette.panel)
        .onAppear { typing = .name }
    }

    /// Save: the name given to what the sheet was opened for, and the sheet put down - or, refused, its words shown and
    /// said. Once: a second press of the same key, or of Save, after it saved does nothing.
    private func save() {
        guard !saved.done else { return }
        if let refused = asked.done(text) {
            problem = refused
            EQModel.say(refused)
        } else {
            saved.done = true
            close()
        }
    }
}

/// EQNameSheet's latch: whether its Save has saved.
@MainActor
private final class SaveOnce {
    var done = false
}
