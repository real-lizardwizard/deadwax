import DeadwaxCore
import SwiftUI

/// The pressing picker (the web's PressingPicker.tsx, as a sheet on the phone - question 17): every pressing of the
/// album as Core's Pressings.view lists them - the usual one first, a pressing of each other format, the ones that
/// differ, the ones with no tracklist - each its label, its facts, how it compares with the usual tracklist and
/// whether you hold it; those with the usual tracklist folded under "N more pressings with the usual tracklist". The
/// chosen one ticked. An album of more than `Pressings.filterMin` pressings has a filter ("JP, CD, a label or
/// catalogue no."), what it leaves said as it narrows. A tap picks the pressing and closes the sheet.
///
/// (R7) Get's Pressing ▾ opens it, on the phone and the Mac alike: the look's colours, its fold's button the look's (flat
/// accent words on the phone), its filter iOS's own `.searchable` as it was.
struct PressingPickerSheet: View {
    let view: PressingsView
    let pick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var expanded = false

    private var all: [PressingChoice] { view.shown + view.more }
    private var filterable: Bool { all.count > Pressings.filterMin }
    private var filtering: Bool { filterable && !JSText.trim(typed).isEmpty }

    /// Filtering: every pressing that matches, the fold stepped aside; otherwise the list as it folds.
    private var rows: [PressingChoice] {
        if filtering { return Pressings.filter(all, typed) }
        return expanded ? all : view.shown
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(rows) { (row: PressingChoice) in
                        Button {
                            pick(row.id)
                            dismiss()
                        } label: {
                            PressingChoiceRow(row: row, selected: row.id == view.chosenId)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(row.id == view.chosenId ? .isSelected : [])
                    }
                    if filtering && rows.isEmpty {
                        Text(Pressings.filterWords(0, typed))
                            .foregroundStyle(DWPalette.t2)
                    }
                    if !view.more.isEmpty && !expanded && !filtering {
                        Button(Pressings.moreWords(view.more.count).titled) { expanded = true }
                            .buttonStyle(DWButtonStyle())
                    }
                }
            }
            .listStyle(.plain)
            .accessibilityLabel(Pressings.pressingsLabel)
            .navigationTitle(Pressings.picker.titled)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Pressings.done.titled) { dismiss() }
                        .escapeCloses()
                }
            }
            .modifier(PressingFilter(on: filterable, typed: $typed))
            .onChange(of: typed) { _, now in
                // what the filter left, said as the list narrows
                let said = Pressings.filterWords(filtering ? rows.count : 0, now)
                if !said.isEmpty { Notice.announce(said) }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The filter's field, only for an album of many pressings.
private struct PressingFilter: ViewModifier {
    let on: Bool
    @Binding var typed: String

    func body(content: Content) -> some View {
        if on {
            content
                .searchable(text: $typed, placement: .navigationBarDrawer(displayMode: .always),
                            prompt: Text(Pressings.filterPrompt))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityHint(Pressings.filterLabel)
        } else {
            content
        }
    }
}

/// One pressing: the tick, its label ("CD · 2008 · GB · Island"), its facts, how it compares ("Adds 2 tracks", in amber
/// when it differs), and "In your library" / "In the collection" for one held. Read as one.
private struct PressingChoiceRow: View {
    let row: PressingChoice
    let selected: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "checkmark")
                .font(Typeface.symbol(.footnote).weight(.bold))
                .foregroundStyle(DWPalette.acc)
                .opacity(selected ? 1 : 0)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.label)
                    .foregroundStyle(DWPalette.text)
                // (the panel review's R19) the small words, where the system's footnote and caption were
                if !row.facts.isEmpty {
                    Text(row.facts)
                        .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                        .foregroundStyle(DWPalette.t2)
                }
                Text(row.note)
                    .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
                    .foregroundStyle(row.kind == .differs ? DWPalette.amberText : DWPalette.t2)
                if row.held {
                    Text(row.heldLabel)
                        .font(Platform.mac ? Typeface.Look.text(.chip) : Typeface.Phone.text(.extraSmall))
                        .fontWeight(.semibold)
                        .foregroundStyle(DWPalette.greenText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
