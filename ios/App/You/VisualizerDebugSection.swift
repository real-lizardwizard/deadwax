import DeadwaxAudio
import DeadwaxCore
import SwiftUI

/// Debug's Visualizer, the Mac's alone (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"): its sound's
/// source, Listen, what the EQ's render copied and dropped, the copy's time, and Level - the newest tenth of a second's
/// peak, read ten times a second. Listen goes off as Debug closes and while the app isn't in front (checks 1205-1211).
/// And (V2a, checks 1212-1219) the reading's Tempo, Brightness, Noisiness and Bass, of what Listen brings - "Nothing yet"
/// until it brings some - its reader started again on each song heard (the engine's key: a queue's own start again at 0).
struct VisualizerDebugSection: View {
    @Environment(PlayerModel.self) private var player
    @Environment(\.scenePhase) private var phase
    @State private var listen = false
    @State private var status: VisualTapStatus?
    @State private var level = VisualTapWords.level(nil, fresh: false)
    @State private var reader = VisualReader()
    @State private var reading: VisualReading?

    var body: some View {
        HoldoutGroup(legend: "Visualizer", note: "Listen copies what plays from inside the EQ, for the visualizers to come.") {
            ForEach(Array(VisualTapWords.said(status).enumerated()), id: \.offset) { (_: Int, row: InfoRow) in
                HoldoutFact(row.label, row.value, words: true)
            }
            ForEach(Array(VisualTapWords.counts(status).enumerated()), id: \.offset) { (_: Int, row: InfoRow) in
                HoldoutFact(row.label, row.value, note: row.note)
            }
            HoldoutFact("Level", level)
            ForEach(Array(VisualReadingWords.rows(reading).enumerated()), id: \.offset) { (_: Int, row: InfoRow) in
                HoldoutFact(row.label, row.value, note: row.note)
            }
            HoldoutSwitch(words: "Listen", on: $listen)
        }
        .task(id: phase) {
            guard phase == .active else { player.visualTap?.listening = false; return }
            var tick = 0
            while !Task.isCancelled {
                if let tap = player.visualTap {
                    // the switch reaches the render here, within a tenth of a second - an engine made since included
                    tap.listening = listen
                    var peak: Float?
                    let fresh = tap.latest { (window: SoundWindow) -> Void in
                        peak = window.peak(frames: Int(window.rate / 10))
                        if let read = reader.read(window, listening: listen) { reading = read }
                    }
                    level = VisualTapWords.level(peak, fresh: fresh)
                }
                if tick % 10 == 0 { status = player.visualStatus() }
                tick += 1
                try? await Task.sleep(for: .seconds(0.1))
            }
        }
        .onChange(of: player.engineState.key) { reader.reset() }
        .onDisappear {
            listen = false
            player.visualTap?.listening = false
        }
    }
}
