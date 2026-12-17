import DeadwaxCore
import SwiftUI

/// (V4b) The visualizer's options (notes/ios.md "Mac visualizers, V4b: the options (17 Dec)", checks from 1272): the
/// shown drawing's, as the prototype names and orders them (index.html:68-91), then Reset - its options to their
/// defaults, dimmed while they are. The app's own controls, on the visualizer's ground, one row at the smallest window
/// (ruled: sliders 100 wide, each value beside it held to its widest, 12 between options and before Reset).
struct VisualizerOptionsRow: View {
    let tab: Int
    let playing: Bool
    let morph: () -> Void
    @Bindable var asks: VisualAsks

    var body: some View {
        let o = asks.options
        HStack(spacing: 12) {
            switch tab {
            case 0:
                option("Shape") { DWSegmented(options: [false, true], words: { $0 ? "Bars" : "Smooth" }, chosen: $asks.options.bars, spoken: "Shape") }
                option("Detail") { slider("Detail", $asks.options.detail, 8...256, "\(o.detail)", widest: "256", spoken: "\(o.detail) points") }
                option("Decay") { slider("Decay", $asks.options.spectrumDecay, 0...100, VisualOptions.words(o.fall), widest: "0.00 s",
                                         spoken: VisualOptions.words(o.fall, spoken: true)) }
                option("Colour") { popUp("Colour", $asks.options.spectrumColour, most: 53) }
                DWCheckbox(words: "Peaks", on: $asks.options.peaks)
            case 1:
                option("Decay") { slider("Decay", $asks.options.waveDecay, 0...100, VisualOptions.words(o.trail), widest: "0.00 s",
                                         spoken: VisualOptions.words(o.trail, spoken: true)) }
                option("Lines") { DWSegmented(options: [false, true], words: { $0 ? "Left and Right" : "One" }, chosen: $asks.options.twoLines, spoken: "Lines") }
                option("Colour") { popUp("Colour", $asks.options.waveColour, most: 58) }
            case 2:
                option("Scale") { DWSegmented(options: [false, true], words: { $0 ? "Linear" : "Log" }, chosen: $asks.options.linear, spoken: "Scale") }
                option("Colour") { popUp("Colour", $asks.options.ramp, most: 45) }
                option("Speed") { DWSegmented(options: VisualOptions.speeds, words: { ["Slow", "Normal", "Fast"][VisualOptions.speeds.firstIndex(of: $0) ?? 1] },
                                              chosen: $asks.options.speed, spoken: "Speed") }
            case 3:
                option("Colour") { popUp("Colour", $asks.options.mandalaColour, most: 53) }
                Button("Morph Now", action: morph).buttonStyle(DWButtonStyle()).fixedSize().disabled(!playing)   // the next form
            default:
                option("Colour") { popUp("Colour", $asks.options.burstColour, most: 53) }
            }
            Spacer(minLength: 12)
            Button("Reset") { asks.options = o.reset(tab) }.buttonStyle(DWButtonStyle()).fixedSize().disabled(o.reset(tab) == o)
        }
        .padding([.horizontal, .bottom], 12)
    }

    /// An option: its name in the field label's style (VoiceOver hears the control's own), then the control.
    private func option<Control: View>(_ name: String, @ViewBuilder _ control: () -> Control) -> some View {
        HStack(spacing: 6) {
            Text(name).font(Typeface.Look.text(.fieldLabel)).foregroundStyle(DWPalette.t2).accessibilityHidden(true)
            control()
        }
        .fixedSize()
    }

    /// The system's slider, 100 wide, whole steps, its value after it in the readout face (index's .num, set right) held
    /// to `widest` so nothing moves; held, nothing is kept until it is let go (VisualAsks' `holding`).
    private func slider(_ name: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, _ words: String, widest: String, spoken: String) -> some View {
        HStack(spacing: 6) {
            Slider(value: Binding<Double>(get: { Double(value.wrappedValue) }, set: { (v: Double) -> Void in value.wrappedValue = Int(v.rounded()) }),
                   in: Double(range.lowerBound)...Double(range.upperBound), step: 1, onEditingChanged: { (held: Bool) -> Void in asks.holding = held })
                .frame(width: 100)
                .accessibilityLabel(name)
                .accessibilityValue(spoken)
                .onDisappear { asks.holding = false }   // (the fix round) gone mid-drag (1-5, Esc, ⌥⌘V): let go, and keep
            Text(widest).hidden().overlay(alignment: .trailing) { Text(words) }.font(Typeface.readout(.caption)).foregroundStyle(DWPalette.t2)
                .accessibilityHidden(true)
        }
    }

    /// Colour's pop-up: its choices by name, the chosen one its words - (the fix round) held to `most`: its widest name
    /// measured in the button's face (Rainbow 51.5, By Sound 57, Magma 43.5) rounded up, and a point spare, so nothing
    /// after it moves as it changes and no name is cut should Catalyst lay a name out a little wider.
    private func popUp<Choice: RawRepresentable & CaseIterable & Hashable>(_ name: String, _ chosen: Binding<Choice>, most: CGFloat) -> some View
    where Choice.RawValue == String, Choice.AllCases: RandomAccessCollection {
        DWPopUp(words: chosen.wrappedValue.rawValue, most: most) {
            Picker(name, selection: chosen) {
                ForEach(Choice.allCases, id: \.self) { (choice: Choice) in Text(choice.rawValue).tag(choice) }
            }
            .pickerStyle(.inline)
        }
        .accessibilityLabel(name)
        .accessibilityValue(chosen.wrappedValue.rawValue)
    }
}
