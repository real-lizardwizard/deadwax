import DeadwaxCore
import SwiftUI

/// One correction filter's editor (eq.md 3.8): a page titled "Filter 3" - its place in the list, low to high - bound
/// to the output and the filter it was opened for (3.2), its rules Core's EQEditorRules.
///
/// - **The filter's own curve** at the top, 120 pt, its handle draggable and pinchable as on the EQ page.
/// - **Type** (a menu of the eight): changing it keeps the frequency, and the gain and width where the new type has
///   them (EQEditorRules.changingKind).
/// - **Frequency**: a field, "Hz", and under it a slider on a log scale, 20 Hz to 20 kHz; a shelf read by its corner
///   says where it is centred. **Gain** (peaks and shelves): a field, "dB", a stepper of 0.1 dB. **Q** - or **Width**
///   in octaves, or **Slope** in dB an octave, as the filter is written - a field (its type's default as the
///   placeholder when it has none) and a stepper, with "Use Q instead" for the two that aren't a Q.
/// - **Ear** (only when the correction has per-ear filters), **On**, and **Delete Filter** at the foot.
/// - **The fields** use the phone's decimal mark and `.numbersAndPunctuation` (`.decimalPad` has no minus). What is
///   typed is applied when it is submitted or the field is left; out of range it stays, in danger's colour, its line
///   under it, and nothing changes until it is in range. Nothing typed, nothing applied - a filter is changed only
///   when you change it.
/// - A finger on the curve, the slider or a stepper holds the file's save until it is up, as the sliders do. The
///   filter gone (deleted here, or the correction replaced): the page goes back, once.
///
/// **Drawn** (the panel review's R17 - notes/ios.md "The panel review, R17: the EQ on both devices (2026-11-26)"): no
/// Form - flat on the phone, its rows in R1c's groups (PhoneGroup) under the system's bar; on the Mac the dock's groups
/// under `‹` and the page it was pushed from (`.eqDockBack`) and the filter's name (EQPageTitle). The curve on the page
/// on the phone, in its well on the Mac; Type the look's pop-up (DWPopUp), Ear the look's segments (DWSegmented), On
/// the phone's switch or the Mac's checkbox (EQPageSwitch), and each number's field on the look's well (HoldoutField) -
/// the same rules, the same calls.
struct EQFilterEditor: View {
    let page: EQFilterPage

    @Environment(EQModel.self) private var eq
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// What was typed in each field, not yet applied.
    @State private var editing: [EQField: String] = [:]
    /// The fields whose text was refused when applied: their line shows until the text is in range.
    @State private var refused: Set<EQField> = []
    @FocusState private var focus: EQField?
    /// Fingers down on the page's controls.
    @State private var holding = 0
    /// Gone back already.
    @State private var left = false

    private var decimal: String { Locale.current.decimalSeparator ?? "." }

    var body: some View {
        let output = eq.output(page.output)
        let correction = eq.setting(output).correction
        let filter = correction?.filters.first { (f: EQFilter) -> Bool in f.id == page.id }
        let gone = EQScreenRules.goneLine(.pushed(page.output, route: eq.route.key), name: output.name)
        let title = EQWords.Editor.title(EQAdvancedRules.number(of: page.id, in: correction) ?? 0)
        EQPageScroll {
            EQPageTitle(words: title.titled)
            if let filter {
                curveSection(filter, output: output, gone: gone)
                typeSection(filter, output: output)
                widthSection(filter, output: output)
                if EQAdvancedRules.showsEar(correction) {
                    EQPageGroup(legend: EQWords.Editor.ear) {
                        DWSegmented(options: [EQChannel.all, .left, .right], words: Self.ear,
                                    chosen: Binding<EQChannel>(get: { filter.channel }, set: { (now: EQChannel) -> Void in
                                        var g = filter
                                        g.channel = now
                                        edit(g, output)
                                    }), spoken: EQWords.Editor.ear, large: !Platform.mac)
                            .eqPageRow()
                    }
                }
                EQPageGroup {
                    EQPageSwitch(words: EQWords.Editor.on, on: Binding<Bool>(get: { filter.on }, set: { (now: Bool) -> Void in
                        eq.setFilter(page.id, on: now, for: output)
                    }))
                }
                Button(role: .destructive) {
                    eq.deleteFilter(page.id, for: output)
                    goBack()
                } label: {
                    Text(EQWords.Editor.deleteFilter.titled)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(DWButtonStyle(kind: .danger, size: Platform.mac ? .small : .standard, fills: !Platform.mac))
                .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupAbove))
            }
        }
        .navigationTitle(title.titled)
        .navigationBarTitleDisplayMode(.inline)
        .eqDoneButton()
        .eqDockBack(.filter(page))
        .onChange(of: focus) { (was: EQField?, _: EQField?) -> Void in
            // a field left: what was typed in it applied (or refused)
            if let was { commit(was, output) }
        }
        .onChange(of: filter == nil, initial: true) { (_: Bool, isGone: Bool) -> Void in
            if isGone { goBack() }
        }
        .onDisappear {
            //? (R3b; R3's review) gone with a field still typed in - Back, the sheet's strip or ‹ Now Playing, the sheet
            //? put down - what was typed is applied, as leaving the field applies it; before the holds are let go, so
            //? the file is written once, with it
            leave()
            while holding > 0 { hold(false) }
        }
    }

    /// The page going: every field still typed in applied where it is in range (EQEditorRules.leaving), as its field
    /// left would be - nothing typed, or out of range, nothing changes.
    private func leave() {
        let output = eq.output(page.output)
        guard let f = eq.setting(output).correction?.filters.first(where: { (g: EQFilter) -> Bool in g.id == page.id }),
              let left = EQEditorRules.leaving(editing, filter: f) else { return }
        editing = [:]
        refused = []
        edit(left, output)
    }

    /// Ear's segments' words.
    private static func ear(_ channel: EQChannel) -> String {
        switch channel {
        case .all: return EQWords.Editor.both
        case .left: return EQWords.Editor.left
        case .right: return EQWords.Editor.right
        }
    }

    // MARK: the sections

    /// The filter's own curve, its handle on it - in its well on the Mac - and, its output gone, the line saying so above
    /// it.
    private func curveSection(_ f: EQFilter, output: EQOutput, gone: String?) -> some View {
        let handles = EQHandles(handles: f.on ? [EQHandleRules.handle(f)] : [], selected: f.id, capsule: nil,
                                showsCapsule: false,
                                filter: { (id: Int) -> EQFilter? in
                                    eq.setting(output).correction?.filters.first { (g: EQFilter) -> Bool in g.id == id }
                                },
                                select: { (_: Int) -> Void in },
                                change: { (_: Int, g: EQFilter) -> Void in
                                    editedElsewhere()
                                    edit(g, output)
                                },
                                hold: { (down: Bool) -> Void in hold(down) })
        return VStack(alignment: .leading, spacing: CGFloat(PhoneLook.groupEnds) * 3) {
            if let gone {
                EQPageNote(gone)
            }
            EQCurveView(drawing: EQDrawing.filter(f, rate: eq.rate(page.output)), name: output.name,
                        animated: holding == 0, height: 120, handles: handles, well: true)
                .eqCurveWell()
        }
        .padding(.top, Platform.mac ? 0 : CGFloat(PhoneLook.groupEnds) * 6)
    }

    /// Type, Frequency (its field, its slider, a corner shelf's line) and Gain.
    private func typeSection(_ f: EQFilter, output: EQOutput) -> some View {
        EQPageGroup {
            HStack(spacing: CGFloat(PhoneLook.goGap)) {
                Text(EQWords.Editor.type)
                    .font(EQPageLook.words)
                    .foregroundStyle(EQPageLook.rowText)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                DWPopUp(words: EQWords.Advanced.type(f.kind).titled, size: Platform.mac ? .small : .standard) {
                    ForEach(EQKind.allCases, id: \.self) { (kind: EQKind) in
                        Button {
                            // (R17's review) the type it is already, chosen again: nothing changes - neither what is
                            // typed in the fields nor the filter
                            guard kind != f.kind else { return }
                            editedElsewhere()
                            edit(EQEditorRules.changingKind(f, to: kind), output)
                        } label: {
                            if kind == f.kind {
                                Label(EQWords.Advanced.type(kind).titled, systemImage: "checkmark")
                            } else {
                                Text(EQWords.Advanced.type(kind).titled)
                            }
                        }
                    }
                }
                .accessibilityLabel(EQWords.Editor.type)
                .accessibilityValue(EQWords.Advanced.type(f.kind))
            }
            .eqPageRow()
            VStack(alignment: .leading, spacing: CGFloat(PhoneLook.groupEnds) * 3) {
                field(.frequency, label: EQWords.Editor.frequency, unit: EQWords.Editor.hz, filter: f, output: output,
                      steps: false)
                Slider(value: Binding<Double>(get: { EQEditorRules.place(f.fc) }, set: { (place: Double) -> Void in
                    editedElsewhere()
                    var g = f
                    g.fc = EQEditorRules.frequency(place: place)
                    edit(g, output)
                }), in: 0...1, onEditingChanged: { (down: Bool) -> Void in hold(down) })
                .accessibilityLabel(EQWords.Editor.frequency)
                .accessibilityValue("\(EQWords.number(f.fc)) \(EQWords.Editor.hz)")
                if let note = EQEditorRules.cornerNote(f) {
                    Text(note)
                        .font(EQPageLook.detail)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .eqPageRow()
            if f.kind.hasGain {
                field(.gain, label: EQWords.Editor.gain, unit: EQWords.Editor.dB, filter: f, output: output, steps: true)
                    .eqPageRow()
            }
        }
    }

    /// Q, Width or Slope - as the filter is written - and "Use Q instead" for the two that aren't a Q.
    private func widthSection(_ f: EQFilter, output: EQOutput) -> some View {
        let which = EQEditorRules.widthField(f)
        let label: String, unit: String?
        switch which {
        case .width: (label, unit) = (EQWords.Editor.width, EQWords.Editor.octaves)
        case .slope: (label, unit) = (EQWords.Editor.slope, EQWords.Editor.dBAnOctave)
        default: (label, unit) = (EQWords.Editor.q, nil)
        }
        return EQPageGroup {
            field(which, label: label, unit: unit, filter: f, output: output, steps: true)
                .eqPageRow()
            if which != .q, let converted = EQEditorRules.usingQ(f) {
                Button(EQWords.Editor.useQ.titled) {
                    editedElsewhere()
                    edit(converted, output)
                }
                .buttonStyle(DWButtonStyle(size: .small))
                .eqPageRow()
            }
        }
    }

    /// A number's row: its label, the field on the look's well (the phone's decimal mark; red while what was applied is
    /// out of range), its unit and - for Gain and the width - a stepper; the field's line under it. Label and field
    /// above the stepper at the accessibility sizes.
    private func field(_ field: EQField, label: String, unit: String?, filter f: EQFilter, output: EQOutput,
                       steps: Bool) -> some View {
        let typed = editing[field]
        let problem = { () -> String? in
            guard refused.contains(field), let typed, case .problem(let words) = EQEditorRules.check(typed, field, for: f)
            else { return nil }
            return words
        }()
        let shown = typed ?? EQEditorRules.text(f, field, decimal: decimal)
        let placeholder = field == .q || field == .width ? EQWords.Editor.placeholder(f.kind) : nil
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return VStack(alignment: .leading, spacing: 4) {
            layout {
                HStack(spacing: 8) {
                    Text(label)
                        .font(EQPageLook.words)
                        .foregroundStyle(EQPageLook.rowText)
                    Spacer(minLength: 8)
                    // the problem's red over the field's own colour: the well's modifier sets the field's after this
                    TextField(label, text: Binding<String>(get: { shown }, set: { (now: String) -> Void in
                        editing[field] = now
                    }), prompt: placeholder.map { Text($0) })
                    .keyboardType(.numbersAndPunctuation)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(problem == nil ? DWPalette.fieldText : DWPalette.redChipText)
                    .focused($focus, equals: field)
                    .submitLabel(.done)
                    .onSubmit { commit(field, output) }
                    .modifier(HoldoutField(focus: $focus, field: field))
                    .frame(maxWidth: 120)
                    if let unit {
                        Text(unit)
                            .font(EQPageLook.detail)
                            .foregroundStyle(DWPalette.t2)
                            .accessibilityHidden(true)
                    }
                }
                if steps {
                    let down = EQEditorRules.stepped(f, field, up: false)
                    let up = EQEditorRules.stepped(f, field, up: true)
                    Stepper(label, onIncrement: up.map { (g: EQFilter) -> (() -> Void) in
                        { step(g, output) }
                    }, onDecrement: down.map { (g: EQFilter) -> (() -> Void) in
                        { step(g, output) }
                    }, onEditingChanged: { (down: Bool) -> Void in hold(down) })
                    .labelsHidden()
                    .accessibilityValue([shown, unit].compactMap { $0 }.joined(separator: " "))
                    .fixedSize()
                }
            }
            if let problem {
                Text(problem)
                    .font(EQPageLook.detail)
                    .foregroundStyle(DWPalette.redChipText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: changing it

    /// The filter as it is now, heard - its id kept.
    private func edit(_ g: EQFilter, _ output: EQOutput) {
        eq.editFilter(page.id, for: output, to: g)
    }

    /// A stepper's step: what was typed in its field gives way to it.
    private func step(_ g: EQFilter, _ output: EQOutput) {
        editedElsewhere()
        edit(g, output)
    }

    /// What was typed in a field, applied - nothing typed, nothing changes; out of range, its line shows and nothing
    /// changes.
    private func commit(_ field: EQField, _ output: EQOutput) {
        guard let typed = editing[field],
              let f = eq.setting(output).correction?.filters.first(where: { (g: EQFilter) -> Bool in g.id == page.id })
        else { return }
        switch EQEditorRules.check(typed, field, for: f) {
        case .value(let v):
            editing[field] = nil
            refused.remove(field)
            edit(EQEditorRules.applying(v, field, to: f), output)
        case .problem:
            refused.insert(field)
        }
    }

    /// Another control moved the filter: what was typed and not applied is dropped, so leaving the field later can't
    /// put it back over the change.
    private func editedElsewhere() {
        editing = [:]
        refused = []
        focus = nil
    }

    /// A finger down on the curve, the slider or a stepper (true), or up: the file waits for the last one up.
    private func hold(_ down: Bool) {
        if down {
            holding += 1
            eq.hold()
        } else if holding > 0 {
            holding -= 1
            eq.release()
        }
    }

    /// Back to the page it came from, once - deleted here, or the filter gone from under it.
    private func goBack() {
        guard !left else { return }
        left = true
        dismiss()
    }
}
