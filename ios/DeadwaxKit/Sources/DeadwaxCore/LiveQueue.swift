import Foundation

/// Live queue pick-up (server 3.0.30; ui/src/lib/liveQueue.ts and useResume.ts's listen()). deadwax says when the person's play
/// queue was saved, and an iPhone or a Mac left open and paused that hears of another device's save looks again at once, as it
/// does on coming to the front (ResumeController.poked). Nothing is taken by a new rule: this is only being told.
public enum LiveQueue {
    /// LIVE_SETTLE_MS: how long the app must have been wanting the stream before it is asked for, in seconds.
    public static let settle: Double = 2
    /// LIVE_RETRY_MS and LIVE_RETRY_MOST_MS, in seconds.
    static let refusedWait: Double = 30, refusedMost: Double = 600

    /// Whether `device` listens at all: the Apple TV never does (LA-6).
    public static func follows(on device: Device) -> Bool { device != .tv }

    /// listensLive: only while a poke could change anything. Never while playing, nor out of sight, which a Mac never is (LA-5).
    /// `mine`, a queue of the person's own (Access.hasLibrary), is the web's `shared` and `off` in one, known before the first queue.
    public static func listens(on device: Device, inFront: Bool, playing: Bool, mine: Bool) -> Bool {
        follows(on: device) && (inFront || device == .mac) && !playing && mine
    }

    /// pokeAsks: another device's save always; this one's only when it isn't this app's own - a save still out (its poke may come
    /// before its answer), or the rev last saved or taken. One that doesn't read is asked after: all it costs is asking.
    static func asks(_ data: String, device: String, lastRev: Int?, flying: Int) -> Bool {
        guard let poke = try? JSONDecoder().decode(Poke.self, from: Data(data.utf8)), poke.device == device else { return true }
        return flying == 0 && poke.rev != lastRev
    }

    private struct Poke: Decodable { let rev: Int, device: String? }

    /// retryAfter: how long after the `refusals`-th answer in a row that wasn't the stream it is asked for again.
    static func retryAfter(_ refusals: Int) -> Double { min(refusedMost, refusedWait * pow(2, Double(max(0, min(refusals, 16) - 1)))) }

    /// The stream held until the task is called off: asked for once it has been wanted for `settle`, and again after it is lost
    /// (EventStream.retry - no answer at all is lost too) or refused (`retryAfter`: a status, or an answer that isn't a stream).
    @MainActor
    public static func listen(stream: () async throws -> AsyncThrowingStream<EventStream.Frame, any Error>, opened: (_ first: Bool) -> Void,
                              changed: (String) -> Void, wait: (Double) async throws -> Void) async throws {
        var refusals = 0, first = true
        try await wait(settle)
        while true {
            var pause = EventStream.retry
            do {
                let frames = try await stream()
                try Task.checkCancellation()
                refusals = 0
                opened(first)
                first = false
                for try await frame in frames {
                    if case .message("changed", let data, _) = frame { changed(data) }
                }
            } catch where (error as? APIFailure)?.status != nil || error is EventStream.NotTheStream {
                refusals += 1
                pause = retryAfter(refusals)
            } catch {}
            try Task.checkCancellation()
            try await wait(pause)
        }
    }
}
