import DeadwaxAudio

/// The song's engine as the turntable reads it (3.4, 2.6): its position and its last start, read off the main thread
/// by the `deck.position` queue - nothing that changes it.
protocol DeckEngineReading: AnyObject {
    func position() -> EnginePosition?
    func debug() -> EngineDebug
}

extension PlaybackEngine: DeckEngineReading {}
