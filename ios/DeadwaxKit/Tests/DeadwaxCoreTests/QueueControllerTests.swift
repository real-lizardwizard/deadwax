import Foundation
import Testing
@testable import DeadwaxCore

// The queue's player rules - QueueController over a fake engine - as ui/test/player.sim.cjs checks usePlayer's (the
// sim's words in each test's comment). The fake keeps a queue of entries, an entry heard and how far in, and refuses
// what the real engine refuses (D4): an edit while the entry heard isn't the one the controller names (a join it
// hasn't seen, a seek on its way), or one that would change a next song already scheduled.

/// An engine as EngineLink describes one, with nothing to hear.
final class FakeEngine: EngineLink {
    private(set) var entries: [QueueEntry] = []
    var index = -1
    var seconds = 0.0
    private(set) var playing = false
    var ended = false
    /// the next entry is scheduled on a player node: a change to what it decodes to is refused
    var nextScheduled = false
    /// a seek on its way: every edit refused, as the web's stream refuses one
    var seeking = false
    /// run as an edit arrives, before it is judged - the audio thread moving on between two calls of the main one
    var asAnEditArrives: (() -> Void)?
    /// run as a song is started or gone to - a failure that comes at once, before the action is done
    var asASongStarts: (() -> Void)?
    private(set) var log: [String] = []

    var ids: [String] { entries.map(\.track.id) }
    var current: String? { entries.indices.contains(index) ? entries[index].track.id : nil }

    func play(_ entries: [QueueEntry], from index: Int, at seconds: Double) {
        load(entries, index, seconds)
        playing = true
        log.append("play \(index)")
        asASongStarts?()
    }

    func restore(_ entries: [QueueEntry], from index: Int, at seconds: Double) {
        load(entries, index, seconds)
        playing = false
        log.append("restore \(index) at \(seconds)")
    }

    func replaceUpcoming(_ entries: [QueueEntry], current: Int) -> Bool {
        asAnEditArrives?()
        guard !seeking, current == index, entries.indices.contains(current),
              entries[current] == self.entries[current] else {
            log.append("refused")
            return false
        }
        if nextScheduled {
            let next = current + 1
            let was = self.entries.indices.contains(next) ? self.entries[next].audio : nil
            let now = entries.indices.contains(next) ? entries[next].audio : nil
            if was != now {
                log.append("refused")
                return false
            }
        }
        self.entries = entries
        log.append("replaced")
        return true
    }

    func skip(to index: Int) {
        self.index = index
        seconds = 0
        ended = false
        nextScheduled = false
        log.append("skip \(index)")
        asASongStarts?()
    }

    func seek(to seconds: Double) {
        self.seconds = seconds
        log.append("seek \(seconds)")
    }

    func resume() {
        playing = true
        log.append("resume")
    }

    func stop() {
        entries = []
        index = -1
        playing = false
        log.append("stop")
    }

    func heard() -> EngineHeard? {
        entries.isEmpty ? nil : EngineHeard(index: index, seconds: seconds, ended: ended)
    }

    /// Paused: the engine empties its lanes (PlaybackEngine.pauseNow), so nothing is scheduled and any edit is taken.
    func pause() {
        playing = false
        nextScheduled = false
        log.append("pause")
    }

    /// The engine ran into its next entry on its own.
    func join(after seconds: Double = 0) {
        index += 1
        self.seconds = seconds
        nextScheduled = false
    }

    /// The last entry played to its end.
    func playOut() {
        ended = true
        playing = false
    }

    private func load(_ entries: [QueueEntry], _ index: Int, _ seconds: Double) {
        self.entries = entries
        self.index = index
        self.seconds = seconds
        ended = false
        nextScheduled = false
    }
}

/// A controller over a fake engine, with every draw from one seeded generator.
private func rig(_ mode: Repeat = .off, seed: Int64 = 1) -> (QueueController, FakeEngine) {
    let engine = FakeEngine()
    return (QueueController(engine: engine, repeat: mode, random: Seeded(seed).next), engine)
}

private extension QueueController {
    var after: [String] { queue.after }
    func key(_ id: String, nth: Int = 0) -> Int { queue.key(id, nth: nth) ?? -1 }
    /// The key of the queue's `place`th entry (-1 for none: a key no row has).
    func key(at place: Int) -> Int { queue.upNext?.marks.dropFirst(place).first?.key ?? -1 }
    /// Where the `place`th entry came from (nil for none).
    func from(at place: Int) -> MarkFrom? { queue.upNext?.marks.dropFirst(place).first?.from }
}

@Suite struct QueueControllerStartTests {
    @Test func aListPlayedIsToppedUpOnceBeforeTheEngineStarts() { // :4768
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        #expect(engine.ids == ["1", "1", "1", "2", "3"] && engine.index == 0 && engine.playing)
        #expect(engine.log == ["play 0"] && player.intendsToPlay && player.queue.ids == engine.ids)
        #expect(engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key))
    }

    @Test func aShuffledListStartsAtTheSongTapped() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 4, shuffle: true)
        #expect(engine.current == "5" && player.shuffle && engine.ids.sorted() == ["1", "2", "3", "4", "5", "6"])
    }

    @Test func nothingToPlayStops() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(2), start: 0)
        player.playTracks([], start: 0)
        #expect(player.queue == .empty && !player.intendsToPlay && engine.log.last == "stop")
    }

    @Test func theEntriesCarryTheirKeysAndWhatTheyDecodeTo() {
        var loud = simTrack("1")
        loud.level = .album
        let entries = QueueController.entries(toppedUp(startUpNext([loud, simTrack("2")], start: 0), .one))
        #expect(entries.map(\.audio) == ["1|album", "1|album", "1|album", "2|off"])
        #expect(entries.map(\.key) == [0, 2, 3, 1])
        #expect(QueueController.entries(UpNextQueue(tracks: simAlbum(2), index: 0)).map(\.key) == [0, 1])
    }

    @Test func everyChangeIsToldAndTheViewIsUpNexts() {
        let (player, _) = rig(.all)
        var told: [Int] = []
        player.onChange = { told.append($0.tracks.count) }
        player.playTracks(simAlbum(3), start: 2)
        player.removeFromQueue(key: player.key("1"))
        #expect(told == [6, 5])
        #expect(player.view == upNextView(player.queue, .all))
    }
}

@Suite struct QueueControllerEditTests {
    @Test func playNextMidSongIsQueuedAfterIt() { // :4787
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 2
        let started = player.playNext([simTrack("9")])
        #expect(!started && player.after == ["9", "2", "3"] && engine.ids == ["1", "9", "2", "3"])
        #expect(engine.log == ["play 0", "replaced"] && !player.holdsAnEdit)
        player.playLast([simTrack("8")])
        player.playNext([simTrack("7")])
        #expect(player.after == ["7", "9", "8", "2", "3"]) // :4864's order
    }

    /// The Apple TV's Play Next on a row (T6): straight after the song playing, from the list or from the songs added, once each - and
    /// one no longer waiting left alone.
    @Test func aRowPlayedNextIsThereOnce() {
        let (player, engine) = rig()
        func next(_ id: String) -> Bool { player.moveToNext(key: player.key(id)) }
        player.playTracks(simAlbum(4), start: 1)
        #expect(next("4") && player.after == ["4", "3"] && engine.ids == ["1", "2", "4", "3"])
        player.playLast([simTrack("a"), simTrack("b")])
        #expect(player.after == ["4", "a", "b", "3"] && next("b") && player.after == ["b", "4", "a", "3"])
        //? the song playing, and one heard
        #expect(!next("2") && !next("1") && player.after == ["b", "4", "a", "3"] && player.queue.current?.id == "2")
        #expect(!engine.log.contains { $0.hasPrefix("skip") || $0.hasPrefix("seek") } && engine.log.filter { $0.hasPrefix("play") }.count == 1)
    }

    /// In a song's last seconds the next is on its way out already: the change waits for the join, the row where it was meanwhile -
    /// asked again there, it is moved once, and the song that is on its way out isn't queued a second time behind itself.
    @Test func aRowPlayedNextInASongsLastSecondsWaitsForTheJoin() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.nextScheduled = true
        let (second, fourth) = (player.key("2"), player.key("4"))
        #expect(player.moveToNext(key: fourth) && player.holdsAnEdit)
        #expect(player.after == ["2", "3", "4"] && engine.ids == ["1", "2", "3", "4"])
        #expect(!player.moveToNext(key: fourth))
        #expect(player.moveToNext(key: second))
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.after == ["4", "3"] && !player.holdsAnEdit)
        #expect(!player.moveToNext(key: second))
    }

    /// (Q13) Then taken out, by the key its row is still drawn under, though it has another once the change held is made: gone at
    /// once, and nothing left to wait for the join.
    @Test func aRowPlayedNextInASongsLastSecondsThenRemovedIsGone() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.nextScheduled = true
        let fourth = player.key("4")
        #expect(player.moveToNext(key: fourth) && player.holdsAnEdit)
        player.removeFromQueue(key: fourth)
        #expect(player.after == ["2", "3"] && engine.ids == ["1", "2", "3"] && !player.holdsAnEdit)
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.after == ["3"] && !player.queue.ids.contains("4"))
    }

    /// (Q13) Shuffle turned off there gives every song still to come another key. The row goes with Shuffle's own change, at the join.
    @Test func aRowRemovedAfterShuffleOffInASongsLastSecondsIsGone() {
        /// Shuffled, Shuffle off with the next song scheduled, the row of `gone` out (nil: none), the next song begun.
        func played(without gone: String?) -> QueueController {
            let (player, engine) = rig(seed: 4)
            player.playTracks(simAlbum(8), start: 0, shuffle: true)
            engine.nextScheduled = true
            player.setShuffle(false)
            #expect(player.holdsAnEdit && player.shuffle)
            if let gone {
                player.removeFromQueue(key: player.key(gone))
                #expect(player.holdsAnEdit)
            }
            engine.join()
            player.engineChanged()
            #expect(!player.holdsAnEdit && !player.shuffle)
            return player
        }
        let kept = played(without: nil)
        guard let gone = kept.after.last, let playing = kept.queue.current?.id else {
            Issue.record("nothing left to come once the next song began: another seed")
            return
        }
        let left = played(without: gone)
        #expect(left.queue.current?.id == playing && left.after == Array(kept.after.dropLast()))
        #expect(!left.queue.ids.contains(gone))
    }

    /// (Q13-6; checks 1639 and 1640) Each of the two held as the song plays, then a pause, which keeps it held, then Remove: gone at
    /// once, and not played as the queue goes on.
    @Test func aRowRemovedInAPauseBehindAChangeHeldIsGone() {
        func paused(shuffled: Bool, _ change: (QueueController) -> Void) -> (QueueController, FakeEngine) {
            let (player, engine) = rig(seed: 4)
            player.playTracks(simAlbum(8), start: 0, shuffle: shuffled)
            engine.nextScheduled = true
            change(player)
            #expect(player.holdsAnEdit)
            engine.pause()
            player.intendsToPlay = false
            player.engineChanged()
            #expect(player.holdsAnEdit, "a pause makes nothing: a tick of the song playing does, or the join")
            return (player, engine)
        }
        func goesOn(_ player: QueueController, _ engine: FakeEngine, without gone: String) {
            #expect(!player.holdsAnEdit && !player.queue.ids.contains(gone) && engine.ids == player.queue.ids)
            engine.resume()
            player.intendsToPlay = true
            var heard: [String] = []
            while engine.index + 1 < engine.ids.count {
                player.tick(heard: 5)
                engine.join()
                player.engineChanged()
                heard.append(player.queue.current?.id ?? "")
            }
            #expect(!heard.isEmpty && !heard.contains(gone))
        }

        var (player, engine) = paused(shuffled: false) { (playing: QueueController) in _ = playing.moveToNext(key: playing.key("5")) }
        player.removeFromQueue(key: player.key("5"))
        #expect(player.after == ["2", "3", "4", "6", "7", "8"])
        goesOn(player, engine, without: "5")

        (player, engine) = paused(shuffled: true) { (playing: QueueController) in playing.setShuffle(false) }
        player.removeFromQueue(key: player.key("5"))
        #expect(!player.shuffle && player.after == ["2", "3", "4", "6", "7", "8"])
        goesOn(player, engine, without: "5")
    }

    /// (Q13) A change held that keeps the row's key is made first, as it always was: a drag's place is counted with the row there.
    @Test func aRowRemovedBehindADragHeldLeavesTheDragWhereItWas() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 0)
        engine.nextScheduled = true
        player.moveInQueue(key: player.key("6"), to: 0)
        player.removeFromQueue(key: player.key("3"))
        #expect(player.holdsAnEdit && player.after == ["2", "3", "4", "5", "6"])
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.after == ["6", "4", "5"] && !player.holdsAnEdit)
    }

    /// Under Repeat One a row is the song and its copies, and the copies of the song playing come before any other.
    @Test func aRowPlayedNextUnderRepeatOneGoesAfterTheCopies() {
        let (player, _) = rig()
        player.playTracks(simAlbum(3), start: 0)
        player.setRepeat(.one)
        let before = player.after.filter { $0 == "1" }.count
        #expect(player.moveToNext(key: player.key("3")))
        #expect(player.after.filter { $0 == "1" }.count == before && player.after.drop { $0 == "1" }.first == "3")
        #expect(player.after.filter { $0 == "3" }.count == 1 && player.view.added.map(\.track.id) == ["3"])
    }

    @Test func playNextWithTheNextSongScheduledIsHeldTillTheJoin() { // :5159 (D4)
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 195
        engine.nextScheduled = true
        #expect(!player.playNext([simTrack("9")]))
        #expect(player.after == ["2", "3"] && engine.ids == ["1", "2", "3"] && player.holdsAnEdit)
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.after == ["9", "3"] && engine.ids == ["1", "2", "9", "3"])
        #expect(!player.holdsAnEdit)
    }

    @Test func aChangeThatLeavesTheScheduledSongAloneIsMadeAtOnce() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.nextScheduled = true
        player.removeFromQueue(key: player.key("3"))
        #expect(player.after == ["2", "4"] && !player.holdsAnEdit && engine.log.last == "replaced")
        player.playLast([simTrack("9")])
        #expect(player.after == ["2", "4"] && player.holdsAnEdit && engine.log.last == "refused")
    }

    @Test func aRowOutMovedAndPlayingNextCleared() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        player.playLast([simTrack("a"), simTrack("b")])
        player.removeFromQueue(key: player.key("3"))
        #expect(player.after == ["a", "b", "2", "4"])
        player.moveInQueue(key: player.key("b"), to: 0)
        #expect(player.after == ["b", "a", "2", "4"])
        player.clearPlayingNext()
        #expect(player.after == ["2", "4"] && engine.ids == ["1", "2", "4"] && engine.index == 0)
        #expect(!engine.log.contains { $0.hasPrefix("skip") || $0.hasPrefix("seek") || $0 == "play 1" })
    }

    @Test func aRowsTapPlaysThatSongNowKeepingWhatItPasses() { // :4966-4981 (2.1.3)
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 2
        #expect(player.jumpTo(key: player.key("3")))
        // nothing to edit: a skip to it, song 2 kept behind it
        #expect(player.queue.current?.id == "3" && player.queue.ids == ["1", "2", "3"] && engine.current == "3" && engine.playing)
        #expect(engine.log.suffix(2) == ["skip 2", "resume"])
        player.previous()
        #expect(player.queue.current?.id == "2")
        player.previous()
        #expect(player.queue.current?.id == "1")
        player.next()
        #expect(player.queue.current?.id == "2")
    }

    @Test func jamesWalkTapEightWhileFivePlays() { // James, 2026-11-11: "Keep them, in order"
        let (player, engine) = rig()
        player.playTracks(simAlbum(12), start: 0)
        for _ in 0..<4 { player.next() }
        #expect(player.queue.current?.id == "5")
        player.jumpTo(key: player.key("8"))
        #expect(player.queue.current?.id == "8" && player.queue.ids == simAlbum(12).map(\.id) && engine.current == "8")
        #expect(player.view.history.map(\.track.id) == ["1", "2", "3", "4", "5", "6", "7"])
        var walk: [String] = []
        for _ in 0..<3 {
            player.previous()
            walk.append(player.queue.current?.id ?? "")
        }
        #expect(walk == ["7", "6", "5"] && engine.current == "5")
        player.next()
        #expect(player.queue.current?.id == "6")
    }

    @Test func aRowsTapFromAPausePlays() { // :4979-4981
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        player.intendsToPlay = false
        engine.seconds = 2
        player.jumpTo(key: player.key("3"))
        #expect(player.queue.current?.id == "3" && player.intendsToPlay && engine.log.suffix(2) == ["skip 2", "resume"])
        let before = engine.log
        #expect(!player.jumpTo(key: 999))
        #expect(player.queue.current?.id == "3" && engine.log == before)
    }

    @Test func aTapIntoTheListCarriesPlayingNextAfterIt() { // player.sim (2.1.3): song 9 still next after song 3
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        player.playNext([simTrack("9")])
        player.jumpTo(key: player.key("3"))
        #expect(player.queue.current?.id == "3" && player.queue.ids == ["1", "2", "3", "9", "4"] && player.after == ["9", "4"])
        #expect(engine.ids == player.queue.ids && engine.current == "3" && engine.log.suffix(3) == ["replaced", "skip 2", "resume"])
        // (2.1.18) History's song 1: rolled back to it - the same songs in the same order, 2, 3 and the song added to
        // come; the engine holds it, so a move, as Previous moves - nothing replaced
        let one = player.view.history.first { $0.track.id == "1" }!
        let songs = player.queue.tracks
        #expect(player.jumpTo(key: one.key))
        #expect(player.queue.current?.id == "1" && player.queue.index == 0 && player.queue.tracks == songs)
        #expect(player.after == ["2", "3", "9", "4"] && player.view.history.isEmpty && player.view.added.isEmpty)
        #expect(player.view.list?.rows.map(\.track.id) == ["2", "3", "9", "4"])
        #expect(engine.ids == player.queue.ids && engine.current == "1" && engine.playing && engine.log.suffix(2) == ["skip 0", "resume"])
        // Next, Next: song 3 again, a new play of it; Next: the song added, where it was (James: "keep their place")
        player.next()
        player.next()
        #expect(player.queue.current?.id == "3")
        player.next()
        #expect(player.queue.current?.id == "9")
    }

    @Test func aListTapInASongsLastSecondsIsASkip() { // D4: the next song already on a node - nothing to edit
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.seconds = 198
        engine.nextScheduled = true
        player.jumpTo(key: player.key("4"))
        #expect(player.queue.current?.id == "4" && player.queue.ids == ["1", "2", "3", "4"] && !player.holdsAnEdit)
        #expect(engine.log == ["play 0", "skip 3", "resume"] && engine.current == "4" && engine.playing)
        player.previous()
        #expect(player.queue.current?.id == "3")
    }

    @Test func aTapWhoseEditIsRefusedIsPlayedAfresh() { // D4: Playing Next carried changes the song scheduled next
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        player.playNext([simTrack("9")])
        engine.seconds = 198
        engine.nextScheduled = true
        #expect(player.jumpTo(key: player.key("4")))
        #expect(player.queue.current?.id == "4" && player.queue.ids == ["1", "2", "3", "4", "9"] && player.intendsToPlay)
        #expect(engine.log.suffix(2) == ["refused", "play 3"] && engine.current == "4" && engine.playing && !player.holdsAnEdit)
        #expect(engine.ids == player.queue.ids && engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key))
        player.previous()
        #expect(player.queue.current?.id == "3")
    }

    @Test func aHistoryTapFromAPauseRollsBackEvenWithASeekOnItsWay() { // :5118, :5510 (2.1.18): never refused
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        player.next()
        player.intendsToPlay = false
        engine.seeking = true
        let one = player.view.history[0]
        #expect(player.jumpTo(key: one.key))
        // nothing to edit - the songs after the one playing are what they were - so nothing for the engine to refuse
        #expect(player.queue.current?.id == "1" && player.queue.ids == ["1", "2", "3"] && player.intendsToPlay)
        #expect(engine.log.suffix(2) == ["skip 0", "resume"] && engine.current == "1" && engine.playing && !player.holdsAnEdit)
        #expect(!engine.log.contains("refused"))
    }

    @Test func aRollBackThatLetsRepeatOnesCopiesGoIsPlayedAfresh() { // :5032-5048 (2.1.18)
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        engine.join()
        player.engineChanged()
        player.setRepeat(.off)
        player.next()
        #expect(player.queue.current?.id == "2" && player.queue.ids == ["1", "1", "2", "3"] && player.view.history.map(\.track.id) == ["1"])
        #expect(player.jumpTo(key: player.view.history[0].key))
        // a row plays once with Repeat off: its copy gone - other entries, so the queue played afresh from it
        #expect(player.queue.current?.id == "1" && player.queue.ids == ["1", "2", "3"] && player.queue.index == 0)
        #expect(engine.log.last == "play 0" && engine.ids == ["1", "2", "3"] && engine.playing && !player.holdsAnEdit)
        #expect(engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key))
    }

    @Test func aChangeHeldThroughAHistoryTapThatLetsCopiesGoIsMadeAfterIt() { // review of the port: jump's runHeld
        // Play Next with the next song scheduled is held; History's row then tapped lets Repeat One's copy go - other
        // entries, played afresh - and the change held is made on the queue as it is then: 9 after the row tapped
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        engine.join()
        player.engineChanged()
        player.setRepeat(.off)
        player.next()
        #expect(player.queue.current?.id == "2" && player.queue.ids == ["1", "1", "2", "3"])
        engine.seconds = 198
        engine.nextScheduled = true
        #expect(!player.playNext([simTrack("9")]))
        #expect(player.holdsAnEdit && player.after == ["3"])
        #expect(player.jumpTo(key: player.view.history[0].key))
        #expect(player.queue.current?.id == "1" && player.queue.ids == ["1", "9", "2", "3"] && !player.holdsAnEdit,
                "\(player.queue.ids)")
        #expect(engine.ids == ["1", "9", "2", "3"] && engine.log.suffix(2) == ["play 0", "replaced"], "\(engine.log)")
        #expect(engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key))
    }

    @Test func aRollBackUnderRepeatOneKeepsItsCopiesAndSkips() { // :5032-5048's other half: jumpedTo gets the device's Repeat
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        engine.join()
        player.engineChanged()
        player.next()
        let before = player.queue.ids
        #expect(player.queue.current?.id == "2" && before.filter { $0 == "1" }.count > 1 && player.view.history.map(\.track.id) == ["1"],
                "\(before) \(player.view.history.map(\.track.id))")
        #expect(player.jumpTo(key: player.view.history[0].key))
        // Repeat One still on: the row's copies stay, so the same entries - a skip, nothing played afresh
        #expect(player.queue.current?.id == "1" && player.queue.ids == before && player.queue.index == 0, "\(player.queue.ids)")
        #expect(engine.log.suffix(2) == ["skip 0", "resume"] && engine.ids == before && engine.playing, "\(engine.log)")
        #expect(engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key))
    }

    @Test func aChangeHeldThroughARowsTapIsMadeAfterIt() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.seconds = 198
        engine.nextScheduled = true
        player.playNext([simTrack("9")])
        #expect(player.holdsAnEdit && player.after == ["2", "3", "4"])
        player.jumpTo(key: player.key("4"))
        #expect(player.queue.current?.id == "4" && player.after == ["9"] && !player.holdsAnEdit)
        #expect(engine.ids == ["1", "2", "3", "4", "9"] && engine.log.suffix(3) == ["skip 3", "resume", "replaced"])
    }

    @Test func aRowsTapRefusedAsTheEngineJoinsIsFoundAgain() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        player.playNext([simTrack("9")])
        engine.nextScheduled = true
        engine.asAnEditArrives = { [unowned engine] in
            engine.asAnEditArrives = nil
            engine.join(after: 0.1)
        }
        player.jumpTo(key: player.key("4"))
        // song 9, run into meanwhile, is behind song 4 as song 1 would have been
        #expect(player.queue.current?.id == "4" && player.queue.ids == ["1", "9", "2", "3", "4"])
        #expect(engine.log == ["play 0", "replaced", "refused", "play 4"])
        #expect(engine.current == "4" && engine.ids == player.queue.ids && !player.holdsAnEdit)
    }

    @Test func previousBeforeWhereTheListBeganMovesHistorysFloor() { // player.sim (2.1.3)
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 2)
        player.previous()
        #expect(player.queue.current?.id == "2" && player.queue.upNext?.startedAt == 1 && player.view.history.isEmpty)
        #expect(engine.current == "2")
        player.next()
        #expect(player.queue.current?.id == "3" && player.view.history.map(\.track.id) == ["2"])
    }

    @Test func shuffleMidSongLeavesTheSongPlayingAlone() { // :4998-5006
        let (player, engine) = rig(seed: 4)
        player.playTracks(simAlbum(8), start: 2)
        engine.seconds = 3
        player.setShuffle(true)
        #expect(player.shuffle && player.queue.current?.id == "3" && engine.index == 2 && engine.seconds == 3)
        #expect(Array(engine.ids.prefix(3)) == ["1", "2", "3"] && engine.log == ["play 2", "replaced"])
        // songs 1 and 2 were never heard (the list started at 3): shuffled in with the rest
        #expect(player.after.sorted() == ["1", "2", "4", "5", "6", "7", "8"])
        engine.join()
        player.engineChanged()
        let now = player.queue.current?.id
        player.setShuffle(false)
        #expect(!player.shuffle && player.after == simAlbum(8).map(\.id).drop { $0 != now }.dropFirst().map { $0 })
        #expect(!engine.log.contains { $0.hasPrefix("seek") || $0.hasPrefix("skip") })
    }

    @Test func aLibrarysShuffleExtendsAsAnEdit() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3, "p"), start: 0, paged: Paged(token: "t1", total: 450, fetched: 3, scope: .yours))
        #expect(player.paged?.scope == .yours && player.shuffle)
        player.extendQueue(token: "t1", tracks: simAlbum(2, "q"))
        #expect(player.after == ["p2", "p3", "q1", "q2"] && engine.ids.count == 5 && player.paged?.fetched == 5)
        player.setShuffle(false)
        #expect(player.shuffle)
    }
}

@Suite struct QueueControllerRepeatTests {
    @Test func repeatOneNextGoesOnAndRepeatsTheNextSong() { // :5056-5061
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 1
        player.next()
        #expect(player.queue.current?.id == "2" && engine.current == "2" && player.after == ["3"])
        player.tick(heard: 2)
        #expect(Array(player.after.prefix(3)) == ["2", "2", "3"])
        engine.join()
        player.engineChanged()
        let index = player.queue.index
        #expect(player.queue.current?.id == "2" && player.from(at: index) == .one)
        engine.seconds = 0.4
        player.previous()
        #expect(player.queue.current?.id == "1")
    }

    @Test func repeatOneOffMidSongTheAlbumCarriesOn() { // :5071
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(2), start: 0)
        engine.seconds = 3
        player.tick(heard: 3)
        player.setRepeat(.off)
        #expect(player.after == ["2"] && engine.ids == ["1", "2"] && engine.log == ["play 0", "replaced"])
    }

    @Test func repeatAllsLastSongBegunLatelyStillGoesRound() { // :5426-5455
        let (player, engine) = rig(.all)
        player.playTracks(simAlbum(3), start: 0)
        player.next()
        player.next()
        #expect(player.queue.current?.id == "3" && player.after == [])
        player.next()
        #expect(player.queue.current?.id == "1" && player.queue.index == 3 && engine.index == 3)

        let (ended, endedEngine) = rig(.all)
        ended.playTracks(simAlbum(3), start: 0)
        ended.next()
        ended.next()
        endedEngine.playOut()
        #expect(ended.queueEnded())
        #expect(ended.queue.current?.id == "1" && ended.queue.index == 3 && ended.intendsToPlay && endedEngine.log.last == "play 3")

        let (one, oneEngine) = rig(.one)
        one.playTracks(simAlbum(3), start: 0)
        one.next()
        one.next()
        #expect(one.after == [])
        oneEngine.playOut()
        #expect(one.queueEnded())
        #expect(one.queue.current?.id == "3" && one.from(at: one.queue.index) == .one)
    }

    @Test func repeatOneTurnedOnInASongsLastSecondsRepeatsTheNextSong() { // D4's hold: a divergence, recorded
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 198
        engine.nextScheduled = true
        player.setRepeat(.one)
        #expect(player.repeatMode == .one && player.after == ["2", "3"] && player.holdsAnEdit && engine.ids == ["1", "2", "3"])
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.queue.ids == ["1", "2", "2", "2", "3"] && !player.holdsAnEdit)
        #expect(engine.ids == player.queue.ids)
    }

    @Test func theQueuePlayedOutStops() { // :3311
        let (player, engine) = rig()
        player.playTracks(simAlbum(2), start: 1)
        engine.playOut()
        #expect(!player.queueEnded() && !player.intendsToPlay && player.queue.current?.id == "2")
    }

    @Test func repeatTopsUpOnlyOnceTwoSecondsAreHeard() {
        let (player, _) = rig(.all)
        player.playTracks(simAlbum(3), start: 2)
        let first = player.queue
        player.tick(heard: 1.9)
        #expect(player.queue == first)
        player.tick(heard: 2)
        #expect(player.queue == first) // three queued after the song already: nothing to add
        player.next()
        player.next()
        player.next()
        let lastOfRound = player.queue
        player.tick(heard: 1.99)
        #expect(player.queue == lastOfRound)
        player.tick(heard: 2)
        #expect(player.after.count > lastOfRound.after.count)
        let (off, _) = rig()
        off.playTracks(simAlbum(1), start: 0)
        off.tick(heard: 100)
        #expect(off.after == [])
    }

    @Test func aShortSongIsToppedUpOnceHalfOfItIsHeard() { // :5479
        let (player, engine) = rig(.one)
        player.playTracks([simTrack("1")], start: 0)
        #expect(player.queue.ids == ["1", "1", "1"])
        engine.join()
        player.engineChanged()
        player.tick(heard: 0.5, length: 1.5)
        #expect(player.queue.ids == ["1", "1", "1"])
        player.tick(heard: 0.75, length: 1.5)
        #expect(player.queue.ids == ["1", "1", "1", "1"])
    }

    @Test func aShortSongsTagsGiveItsLengthUntilItIsDecoded() { // songLength(): the tags' until the element knows
        var short = simTrack("1")
        short.duration = 1.5
        let (player, engine) = rig(.one)
        player.playTracks([short], start: 0)
        engine.join()
        player.engineChanged()
        player.tick(heard: 0.5)
        #expect(player.queue.ids == ["1", "1", "1"])
        player.tick(heard: 0.75)
        #expect(player.queue.ids == ["1", "1", "1", "1"])
    }

    @Test func repeatIsKeptOnTheDevice() { // :5277
        let (player, _) = rig()
        var kept: [String] = []
        player.onRepeatChange = { kept.append($0.rawValue) }
        player.setRepeat(.one)
        player.setRepeat(.one)
        player.setRepeat(.all)
        #expect(kept == ["one", "all"] && player.repeatMode == .all)
        #expect(Repeat.read(kept.last) == .all)
        #expect(player.queue == .empty)
    }
}

@Suite struct QueueControllerMovingTests {
    @Test func nextAndPreviousKeepAPause() { // D4
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        player.intendsToPlay = false
        player.next()
        #expect(player.queue.current?.id == "2" && engine.log.last == "skip 1")
        engine.seconds = 1
        player.previous()
        #expect(player.queue.current?.id == "1" && engine.log.last == "skip 0" && !engine.log.contains("resume"))
        player.intendsToPlay = true
        player.next()
        #expect(engine.log.suffix(2) == ["skip 1", "resume"])
    }

    @Test func previousPastThreeSecondsRestarts() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 1)
        engine.seconds = 3.5
        player.previous()
        #expect(player.queue.current?.id == "2" && engine.log.last == "seek 0.0")
        let (first, firstEngine) = rig()
        first.playTracks(simAlbum(3), start: 0)
        firstEngine.seconds = 1
        first.previous()
        #expect(firstEngine.log.last == "seek 0.0")
    }

    @Test func nextAtTheEndWithRepeatOffDoesNothing() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(2), start: 1)
        player.next()
        #expect(player.queue.index == 1 && engine.log == ["play 1"])
    }

    @Test func aJoinNoChangeHasSeenIsCaughtUpWithFirst() { // :5189, :5360-5374
        func joined() -> (QueueController, FakeEngine) {
            let (player, engine) = rig()
            player.playTracks(simAlbum(4), start: 0)
            engine.join(after: 0.2)
            return (player, engine)
        }
        var (player, engine) = joined()
        player.playNext([simTrack("9")])
        #expect(player.queue.current?.id == "2" && player.after == ["9", "3", "4"])
        (player, engine) = joined()
        player.next()
        #expect(player.queue.current?.id == "3" && engine.current == "3")
        (player, engine) = joined()
        player.previous()
        #expect(player.queue.current?.id == "1" && player.queue.index == 0)
        (player, engine) = joined()
        player.jumpTo(key: player.key(at: 3))
        #expect(player.queue.current?.id == "4")
        (player, engine) = joined()
        player.removeFromQueue(key: player.key(at: 2))
        #expect(player.queue.current?.id == "2" && player.after == ["4"] && engine.log.last == "replaced")
        (player, engine) = joined()
        player.moveInQueue(key: player.key(at: 3), to: 0)
        #expect(player.queue.current?.id == "2" && player.after == ["4", "3"])
    }

    @Test func aChangeHeldThroughASeekIsMadeAtTheJoinComposed() { // :5396-5403
        let (player, engine) = rig(.all)
        player.playTracks(simAlbum(3), start: 0)
        engine.seeking = true
        player.playNext([simTrack("9")])
        player.playLast([simTrack("8")])
        #expect(player.queue.current?.id == "1" && player.after == ["2", "3"] && player.holdsAnEdit)
        player.tick(heard: 5)
        #expect(player.after == ["2", "3"])
        engine.seeking = false
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.after == ["9", "8", "3"] && !player.holdsAnEdit)
        player.tick(heard: 2)
        #expect(player.after == ["9", "8", "3"])
    }

    @Test func aChangeHeldIsMadeAtTheNextTickWhenNothingMoved() { // :5202
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seeking = true
        player.playNext([simTrack("9")])
        #expect(player.after == ["2", "3"])
        engine.seeking = false
        player.tick(heard: 1)
        #expect(player.after == ["9", "2", "3"] && !player.holdsAnEdit)
    }

    @Test func aNewQueueDropsAChangeHeldForTheOldOne() { // :5412
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seeking = true
        player.playNext([simTrack("9")])
        player.playTracks([simTrack("4"), simTrack("5")], start: 0)
        #expect(!player.holdsAnEdit)
        engine.seeking = false
        player.tick(heard: 3)
        engine.join()
        player.engineChanged()
        #expect(player.queue.ids == ["4", "5"] && engine.ids == ["4", "5"])
    }

    @Test func playNextAfterTheQueuePlayedOutStartsTheMusic() { // :5216-5231
        let (player, engine) = rig()
        player.playTracks([simTrack("1")], start: 0)
        engine.playOut()
        player.queueEnded()
        let started = player.playNext([simTrack("9")])
        #expect(started && player.queue.ids == ["9"] && player.intendsToPlay && engine.log.last == "play 0")
        let (fresh, _) = rig()
        #expect(fresh.playLast([simTrack("9")]) && fresh.queue.ids == ["9"])
        #expect(!fresh.playNext([]))
    }
}

/// (the web's 2.1.18) An older row's tap - a song played before, above History: rollBack, the web's jumpTo with the
/// rows brought back - it and every older row below it ahead of History's songs, and it plays: other entries, so the
/// queue played afresh from it, as the web's new stream made in the tap (player.sim :5050-5068).
@Suite struct QueueControllerRollBackTests {
    private func row(_ id: String, _ starts: [Int64], entry: Int? = nil) -> Brought {
        Brought(track: simTrack(id), starts: starts, entry: entry)
    }

    @Test func anOlderRowPlaysAtOnceAheadOfTheQueueItRollsBackThrough() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 30
        player.next()
        #expect(player.rollBack([row("8", [1_700_000_000_000])], floor: nil))
        #expect(player.queue.current?.id == "8" && player.queue.index == 0 && player.after == ["1", "2", "3"])
        #expect(player.queue.upNext?.marks[0].starts == [1_700_000_000_000] && player.from(at: 0) == .added)
        #expect(engine.log.last == "play 0" && engine.ids == ["8", "1", "2", "3"] && engine.current == "8" && engine.playing)
        #expect(engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key) && !player.holdsAnEdit)
        // ...Next: song 1 - the queue it rolled back through, as it played
        player.next()
        #expect(player.queue.current?.id == "1")
        // no rows: nothing
        let before = engine.log
        #expect(!player.rollBack([], floor: nil))
        #expect(player.queue.current?.id == "1" && player.queue.index == 1 && engine.log == before)
    }

    @Test func fromAPauseItPlays() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(2), start: 0)
        player.intendsToPlay = false
        #expect(player.rollBack([row("x", [5])], floor: nil))
        #expect(player.queue.current?.id == "x" && player.intendsToPlay && engine.playing)
    }

    @Test func withTheNextSongScheduledItIsNeverRefused() { // D4: other entries, so played afresh - no edit to refuse
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 198
        engine.nextScheduled = true
        #expect(player.rollBack([row("x", [5])], floor: nil))
        #expect(player.queue.current?.id == "x" && player.queue.ids == ["x", "1", "2", "3"] && !player.holdsAnEdit)
        #expect(engine.log == ["play 0", "play 0"] && engine.current == "x" && engine.playing)
    }

    @Test func theFloorDrawnKeepsTheQueueFromThereThoughTheEngineRanOn() { // :5512-5530 (2.1.18 review)
        // History at its 50 (2-51, 52 playing): the rows were read against 2's - and the engine ran on into 53 before
        // the tap, so the controller's catch-up moves History's floor on (3); `floor` keeps 2, as drawn
        let (player, engine) = rig()
        player.playTracks(simAlbum(80), start: 0)
        for _ in 0..<51 { player.next() }
        #expect(player.queue.current?.id == "52" && player.view.history.first?.track.id == "2")
        let floor = player.view.history[0].key
        let rows = [row("1", [7], entry: player.key(at: 0))]
        engine.join()
        #expect(player.rollBack(rows, floor: floor))
        #expect(player.queue.current?.id == "1" && player.queue.ids == simAlbum(80).map(\.id))
        let (other, ran) = rig()
        other.playTracks(simAlbum(80), start: 0)
        for _ in 0..<51 { other.next() }
        ran.join()
        #expect(other.rollBack([row("1", [7], entry: other.key(at: 0))], floor: nil))
        #expect(!other.queue.ids.contains("2") && other.queue.ids.first == "1")
    }

    @Test func aChangeHeldThroughItIsMadeAfterIt() { // review of the port: jump's runHeld, an older row's tap
        // Play Next with the next song scheduled is held; an older row then tapped plays afresh from it, and the change
        // held is made on the queue as it is then: 9 after the row tapped, ahead of the queue rolled back through
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 198
        engine.nextScheduled = true
        #expect(!player.playNext([simTrack("9")]))
        #expect(player.holdsAnEdit && player.after == ["2", "3"])
        #expect(player.rollBack([row("x", [5])], floor: nil))
        #expect(player.queue.current?.id == "x" && player.after == ["9", "1", "2", "3"] && !player.holdsAnEdit, "\(player.queue.ids)")
        #expect(engine.ids == ["x", "9", "1", "2", "3"] && engine.log.suffix(2) == ["play 0", "replaced"], "\(engine.log)")
        #expect(engine.entries.map(\.key) == player.queue.upNext?.marks.map(\.key))
    }

    @Test func withNothingPlayingItDoesNothing() { // the web's jumpTo: broughtBack has no queue to bring them into
        let (fresh, engine) = rig()
        #expect(!fresh.rollBack([row("x", [5])], floor: nil))
        #expect(fresh.queue == .empty && engine.log.isEmpty && !fresh.intendsToPlay)
    }
}

@Suite struct QueueControllerFailureTests {
    @Test func repeatOnesFailingSongIsSkippedPastItsCopies() { // :5097
        let (player, engine) = rig(.one)
        player.playTracks(simAlbum(2), start: 0)
        #expect(player.skipFailed() == 3)
        #expect(player.queue.current?.id == "2" && engine.log.last == "play 3" && player.intendsToPlay)
    }

    @Test func repeatAllWithEverySongFailingStopsWithinTheRoundQueued() { // :5107
        let (player, _) = rig(.all)
        player.playTracks([simTrack("a"), simTrack("b")], start: 0)
        var skips = 0
        //? bounded: a skip that never stops fails here by name rather than hanging the run
        while skips < 20, player.skipFailed() != nil { skips += 1 }
        #expect(skips == 3 && player.queue.tracks.count == 4 && !player.intendsToPlay)
    }

    // MARK: to a song on this device (Q10)

    /// Which of the songs are on this device, by id.
    private func on(_ ids: String...) -> (QueueTrack) -> Bool { { ids.contains($0.id) } }

    /// The songs between aren't tried one by one: one move, and how many it passed over.
    @Test func itGoesStraightToTheNextSongHere() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 0)
        #expect(player.hasOneHere(on("5")))
        #expect(player.skipFailed(toOneHere: on("5", "6")) == 4)
        #expect(player.queue.current?.id == "5" && player.intendsToPlay && engine.log == ["play 0", "play 4"])
        #expect(player.skipFailed(toOneHere: on("6")) == 1 && player.queue.current?.id == "6")
    }

    /// Repeat All: none still to come here, so the list comes round again to one that is - and again, once something was heard.
    @Test func repeatAllGoesRoundToASongHere() {
        let (player, engine) = rig(.all)
        let here = on("1", "2")
        player.playTracks(simAlbum(6), start: 2)
        #expect(player.hasOneHere(here) && player.queue.tracks.count == 6, "asking adds nothing")
        #expect(player.skipFailed(toOneHere: here) == 4, "3 to 6")
        #expect(player.queue.current?.id == "1" && engine.log.last == "play 3" && engine.ids == player.queue.ids)
        #expect(player.after == ["2", "3", "4", "5", "6"], "the one that was lost still to come")
        player.tick(heard: 5)
        engine.join()
        player.engineChanged()
        player.tick(heard: 5)
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "3" && player.hasOneHere(here))
        #expect(player.skipFailed(toOneHere: here) == 4 && player.queue.current?.id == "1")
        // what it passed over is let go: the queue is what was reached, and one time round
        #expect(player.queue.ids == ["1", "2", "3", "1", "2", "3", "1", "2", "3", "4", "5", "6"] && player.queue.index == 6)
    }

    /// Next, Previous and a row's tap are the listener's: pressed before anything was heard for 2 s, it may still go round.
    @Test func aPressLetsItGoRoundAgain() {
        for press in [{ (player: QueueController) in player.next() }, { $0.previous() }, { _ = $0.toEntryBefore() },
                      { _ = $0.jumpTo(key: $0.key(at: $0.queue.index + 2)) }] as [(QueueController) -> Void] {
            let (player, _) = rig(.all)
            let here = on("1")
            player.playTracks(simAlbum(6), start: 2)
            #expect(player.skipFailed(toOneHere: here) == 4 && !player.hasOneHere(here))
            press(player)
            #expect(player.hasOneHere(here))
        }
    }

    /// Songs added by hand never come round, so they aren't let go: they wait after the song gone to, the lost one too.
    @Test func songsAddedByHandWait() {
        let (player, engine) = rig(.all)
        let here = on("1", "2")
        player.playTracks(simAlbum(6), start: 3)
        #expect(!player.playLast([simTrack("x"), simTrack("y")]))
        #expect(player.after == ["x", "y", "5", "6"])
        #expect(player.skipFailed(toOneHere: here) == 5)
        #expect(player.queue.current?.id == "1" && player.after == ["x", "y", "2", "3", "4", "5", "6"])
        #expect(player.from(at: player.queue.index + 1) == .added && player.from(at: player.queue.index + 3) == .source)
        player.tick(heard: 5)
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "x" && player.skipFailed(toOneHere: here) == 2)
        #expect(player.queue.current?.id == "2" && player.after == ["x", "y", "3", "4", "5", "6"])
        #expect(Set(player.queue.upNext?.marks.map(\.key) ?? []).count == player.queue.tracks.count && engine.ids == player.queue.ids)
        // deadwax back: they play in the order they were added, once each, and the list goes on after them
        for song in ["x", "y", "3"] {
            player.tick(heard: 5)
            engine.join()
            player.engineChanged()
            #expect(player.queue.current?.id == song)
        }
        #expect(player.after == ["4", "5", "6"] && player.queue.ids.filter { $0 == "x" || $0 == "y" } == ["x", "y"])
    }

    /// (Q10-14) None of the list here: stopped at once, and nothing added.
    @Test func withNoneHereItStopsAtOnce() {
        let (player, engine) = rig(.all)
        player.playTracks(simAlbum(6), start: 2)
        let was = player.queue
        #expect(!player.hasOneHere(on()) && player.skipFailed(toOneHere: on()) == nil)
        #expect(player.queue == was && !player.intendsToPlay && engine.log == ["play 2"])
    }

    /// (Q10-14) The Apple TV waits at the song deadwax was lost on: asking whether there is one to go on to adds nothing.
    @Test func theAppleTVAddsNothing() {
        let (player, engine) = rig(.all)
        player.playTracks(simAlbum(6), start: 2)
        let was = player.queue
        for device in Device.allCases {
            let after = OfflinePlay.after(intendsToPlay: player.intendsToPlay, hereAfter: player.hasOneHere(on("1")), chosen: false,
                                          device: device)
            #expect(after == (device == .tv ? .stop : .skip))
        }
        #expect(player.queue == was && engine.log == ["play 2"])
    }

    /// A long list with two songs here, hours out of reach: the queue is what was played, and one time round.
    @Test func theQueueDoesNotGrowByTheListEachTimeRound() {
        let (player, engine) = rig(.all)
        let here = on("1", "2")
        player.playTracks(simAlbum(300), start: 0)
        var played = 0
        while played < 200, let song = player.queue.current {
            if here(song) {
                played += 1
                player.tick(heard: 5)
                engine.join()
                player.engineChanged()
            } else if player.skipFailed(toOneHere: here) == nil {
                break
            }
        }
        #expect(played == 200 && player.queue.tracks.count < 300 + 2 * played, "\(player.queue.tracks.count)")
    }

    /// A round queued already, as the list nears its end, is still to come: nothing more is added.
    @Test func aRoundQueuedAlreadyIsUsed() {
        let (player, _) = rig(.all)
        player.playTracks(simAlbum(6), start: 5)
        #expect(player.queue.tracks.count == 12)
        #expect(player.skipFailed(toOneHere: on("2")) == 2 && player.queue.index == 6 && player.queue.tracks.count == 11)
        #expect(player.after == ["3", "4", "5", "6"])
    }

    /// (Q10-3) The one song here won't play either: round once, and then the music stops, as a queue whose songs all fail does.
    @Test func aListWhoseOneSongHereIsDamagedStops() {
        let (player, _) = rig(.all)
        let here = on("2")
        player.playTracks(simAlbum(6), start: 2)
        var steps = 0
        //? as the player does it: a song that is here fails by itself, and is skipped as any that won't play is
        while player.intendsToPlay, steps < 50, let song = player.queue.current {
            if here(song) { player.skipFailed() } else { _ = player.skipFailed(toOneHere: here) }
            steps += 1
            player.tick(heard: 0)
        }
        #expect(steps == 3 && !player.intendsToPlay && player.queue.ids == ["1", "2", "3", "2", "3", "4", "5", "6"])
        #expect(player.queue.current?.id == "3" && !player.hasOneHere(here), "stopped on the next not here")
        // played again, or another song listened to, it may go round again
        player.playTracks(simAlbum(6), start: 2)
        #expect(player.hasOneHere(here))
    }

    /// (Q10-5) No round: Repeat off, Repeat One, a library's shuffle, a song added by hand, and paused.
    @Test func nothingElseGoesRound() {
        for mode in [Repeat.off, .one] {
            let (player, engine) = rig(mode)
            player.playTracks(simAlbum(3), start: 2)
            let was = player.queue
            #expect(!player.hasOneHere(on("1", "2")) && player.skipFailed(toOneHere: on("1", "2")) == nil)
            #expect(player.queue == was && !player.intendsToPlay && engine.log.count == 1, "\(mode)")
        }
        let (library, _) = rig(.all)
        library.playTracks(simAlbum(4), start: 0, paged: Paged(token: "t", total: 40, fetched: 4, scope: .yours))
        #expect(!library.hasOneHere { _ in false } && library.hasOneHere(on("3")))
        for _ in 0..<3 { library.next() }
        let order = library.queue
        #expect(!library.hasOneHere(on("1")) && library.skipFailed(toOneHere: on("1")) == nil && library.queue == order)

        let (added, _) = rig(.all)
        added.playTracks(simAlbum(4), start: 0)
        #expect(!added.playNext([simTrack("9")]))
        added.next()
        added.next()
        #expect(added.queue.current?.id == "2" && !added.hasOneHere(on("9")), "a song added is never copied")

        let (paused, _) = rig(.all)
        paused.playTracks(simAlbum(4), start: 2)
        paused.intendsToPlay = false
        let was = paused.queue
        #expect(paused.skipFailed(toOneHere: on("1")) == nil && paused.queue == was)
    }

    /// Repeat One's copies are no song of their own, passed over or gone to.
    @Test func copiesAreNotCounted() {
        let (player, _) = rig(.one)
        player.playTracks(simAlbum(4), start: 0)
        #expect(player.queue.ids == ["1", "1", "1", "2", "3", "4"])
        #expect(!player.hasOneHere(on("1")), "its own copies are no way on")
        #expect(player.skipFailed(toOneHere: on("3")) == 2 && player.queue.current?.id == "3")
    }

    /// Shuffled, the new round is a new order of the whole list, and it goes to the first of it that is here.
    @Test func shuffledItGoesToTheFirstHereOfTheNewOrder() {
        for seed in Int64(1)...20 {
            let (player, _) = rig(.all, seed: seed)
            player.playTracks(simAlbum(8), start: 0, shuffle: true)
            let first = player.queue.ids
            // on to its third song, the two before it being the ones here
            player.next()
            player.next()
            let here = { (song: QueueTrack) -> Bool in first.prefix(2).contains(song.id) }
            let passed = player.skipFailed(toOneHere: here) ?? 0
            let round = Array(player.queue.ids.dropFirst(3))
            #expect(player.queue.index == 3 && first.prefix(2).contains(round.first ?? ""), "seed \(seed)")
            #expect(Array(player.queue.ids.prefix(3)) == Array(first.prefix(3)) && Set(round).count == round.count, "seed \(seed)")
            // each song said once, though the old round's rest and the new one's first songs may be the same
            #expect(passed == 6 && round.count >= 2, "seed \(seed)")
        }
    }

    /// The round is the one Repeat All queues as the list nears its end, drawn the same.
    @Test func theRoundIsRepeatAllsOwn() {
        for seed in Int64(1)...20 {
            for shuffle in [false, true] {
                var queue = startUpNext(simAlbum(5), start: 0, shuffle: shuffle, random: Seeded(seed).next)
                queue.index = 4
                #expect(withRound(queue, random: Seeded(seed + 100).next) == toppedUp(queue, .all, random: Seeded(seed + 100).next))
            }
        }
        #expect(withRound(.empty, random: { 0 }) == .empty)
    }

    /// (Q10-4) Navidrome only guessed to be gone: the next song is asked for first, here or not. Failing too, it goes round.
    @Test func onAGuessTheNextSongIsAskedForAndThenItGoesRound() {
        let (player, _) = rig(.all)
        let here = on("1")
        player.playTracks(simAlbum(6), start: 2)
        #expect(player.hasOneHere(here) && player.skipFailed() == 3)
        #expect(player.queue.current?.id == "4" && player.queue.tracks.count == 6, "asked for, and nothing added")
        #expect(player.hasOneHere(here) && player.skipFailed(toOneHere: here) == 3 && player.queue.current?.id == "1")
    }

    @Test func aOneSongListThatFailsStops() { // :5117
        let (player, _) = rig(.all)
        player.playTracks([simTrack("x")], start: 0)
        var skips = 0
        while skips < 20, player.skipFailed() != nil { skips += 1 }
        #expect(skips == 2 && player.queue.tracks.count == 3 && !player.intendsToPlay)
    }

    @Test func aFailureWhilePausedWaitsForATap() { // playQueue.ts afterFailure: !intendsToPlay -> stop
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        player.intendsToPlay = false
        #expect(player.skipFailed() == nil)
        #expect(player.queue.index == 0 && !player.intendsToPlay && engine.log == ["play 0"])
        player.intendsToPlay = true
        #expect(player.skipFailed() == 1 && engine.log.last == "play 1")
    }
}

/// (Q14) The song the listener picked by its own row, in Up Next or on a page: with deadwax out of reach it is stopped on where any
/// other is passed over. Asked as PlayerModel.notOnPhone asks it, once, of a song that isn't here.
@Suite struct QueueControllerPickTests {
    /// What happens at the song playing, not here, with the sixth song of every list on the phone.
    private func lost(_ player: QueueController) -> PlayerWords.AfterFailure {
        OfflinePlay.after(intendsToPlay: player.intendsToPlay, hereAfter: player.hasOneHere { $0.id == "6" }, chosen: player.takePick(),
                          device: .iPhone)
    }

    @Test func aRowTappedInUpNextIsStoppedOnOnce() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 0)
        #expect(player.jumpTo(key: player.key("3")) && engine.current == "3")
        #expect(lost(player) == .stop)
        // Play asks for it again, and then goes on to the one here
        #expect(lost(player) == .skip)
    }

    /// The fault: every queue's keys begin at 0, so the row tapped yesterday named a song of today's album.
    @Test func aPickDoesNotOutliveANewQueue() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 0)
        #expect(player.jumpTo(key: player.key("3")))
        let tapped = engine.entries[engine.index].key
        player.playTracks(["a", "b", "c", "d", "e", "6"].map { simTrack($0) }, start: 0)
        player.next()
        player.next()
        #expect(engine.current == "c" && engine.entries[engine.index].key == tapped, "the same key, another song")
        #expect(lost(player) == .skip)
    }

    @Test func norAQueuePutBack() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 0)
        #expect(player.jumpTo(key: player.key("3")))
        player.intendsToPlay = false
        #expect(player.restoreQueue(startUpNext(simAlbum(6), start: 0).at(2), position: 0) != nil)
        player.intendsToPlay = true
        #expect(engine.current == "3" && lost(player) == .skip)
    }

    @Test func aSongTappedOnAPageIsStoppedOnAndPlayAtTheSamePlaceIsNot() {
        for picked in [true, false] {
            for start in [0, 2] {
                let (player, engine) = rig()
                player.playTracks(simAlbum(6), start: start, picked: picked)
                #expect(engine.index == start && lost(player) == (picked ? .stop : .skip), "\(picked) \(start)")
            }
        }
        // the song tapped alone: the one after it is passed over
        let (player, _) = rig()
        player.playTracks(simAlbum(6), start: 2, picked: true)
        player.next()
        #expect(lost(player) == .skip)
    }

    /// With Repeat All it doesn't go round to a song before the one tapped, either.
    @Test func norDoesRepeatAllGoRoundFromASongTapped() {
        let (player, _) = rig(.all)
        player.playTracks(["6", "1", "2", "3"].map { simTrack($0) }, start: 2, picked: true)
        #expect(lost(player) == .stop && lost(player) == .skip)
    }

    /// Add to Queue, a removal, a station's songs, Shuffle and Repeat: the same queue, and its keys.
    @Test func songsAddedKeepThePick() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 2, picked: true)
        #expect(!player.playNext([simTrack("x")]) && !player.playLast([simTrack("y")]))
        player.removeFromQueue(key: player.key("4"))
        player.appendStation([simTrack("z")])
        player.setShuffle(true)
        player.setRepeat(.all)
        #expect(engine.current == "3" && lost(player) == .stop)
    }

    /// One added with nothing playing starts a queue of its own: nobody picked it by its row.
    @Test func aSongAddedToNothingIsNoPick() {
        let (player, _) = rig()
        #expect(player.playLast([simTrack("1"), simTrack("6")]) && lost(player) == .skip)
    }

    /// An older song, rolled back to: its new entry is the one picked.
    @Test func anOlderSongRolledBackToIsPicked() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 0)
        let row = Brought(track: simTrack("old"), starts: [100], entry: nil)
        #expect(player.rollBack([row], floor: player.key(at: 0)) && engine.current == "old")
        #expect(lost(player) == .stop && lost(player) == .skip)
    }

    /// The failure may come before the action is done: the pick is there already, whichever way the song is begun.
    @Test func aFailureAtOnceStillFindsThePick() {
        let (player, engine) = rig()
        var told: [PlayerWords.AfterFailure] = []
        engine.asASongStarts = { told.append(self.lost(player)) }
        player.playTracks(simAlbum(6), start: 2, picked: true)
        #expect(told == [.stop], "a page's row")
        #expect(player.jumpTo(key: player.key("4")) && engine.log.contains("skip 3"))
        #expect(told == [.stop, .stop], "a row to come, skipped to")
        #expect(player.jumpTo(key: player.key(at: 2)))
        #expect(told == [.stop, .stop, .stop], "a row of History")
        // songs added go after the row tapped, an edit; refused, the queue is played afresh
        player.playNext([simTrack("x")])
        engine.seeking = true
        #expect(player.jumpTo(key: player.key("5")) && engine.log.last == "play 4")
        #expect(told == [.stop, .stop, .stop, .stop], "a row to come, played afresh")
        #expect(player.rollBack([Brought(track: simTrack("old"), starts: [100], entry: nil)], floor: player.view.history.first?.key))
        #expect(told == [.stop, .stop, .stop, .stop, .stop] && engine.current == "old", "an older song")
    }

    /// Heard, it is had: the network lost partway through it, the music goes on from it as from any song - and going back to it
    /// later is no pick. By Repeat's own 2 s, half of a song shorter than 4.
    @Test func aPickThatWasHeardIsASongLikeAnyOther() {
        for mode in [Repeat.off, .all] {
            let (player, _) = rig(mode)
            player.playTracks(simAlbum(6), start: 2, picked: true)
            player.tick(heard: 1.9)
            #expect(lost(player) == .stop, "\(mode)")
            player.playTracks(simAlbum(6), start: 2, picked: true)
            player.tick(heard: 2)
            #expect(lost(player) == .skip, "\(mode)")
            #expect(player.jumpTo(key: player.key("5")))
            player.tick(heard: 1.4, length: 3)
            #expect(lost(player) == .stop, "\(mode)")
            #expect(player.jumpTo(key: player.key("6")))
            player.tick(heard: 1.5, length: 3)
            // Previous away from it, and Next back to it
            player.previous()
            #expect(player.queue.current?.id == "5")
            player.next()
            #expect(player.queue.current?.id == "6" && !player.takePick(), "\(mode)")
            // and Previous back to one, from the song after it
            player.playTracks(simAlbum(6), start: 2, picked: true)
            player.tick(heard: 5)
            player.next()
            player.previous()
            #expect(player.queue.current?.id == "3" && lost(player) == .skip, "\(mode)")
        }
    }

    /// Q10 for an album begun by a tap, and for a row of Up Next: cut off partway, the music goes on round to a song here before it.
    @Test func onceHeardRepeatAllGoesRoundFromAPick() {
        let here: (QueueTrack) -> Bool = { $0.id == "1" }
        for row in [false, true] {
            for (heard, round) in [(1.0, false), (30.0, true)] {
                let (player, _) = rig(.all)
                player.playTracks(simAlbum(6), start: row ? 0 : 2, picked: !row)
                if row { #expect(player.jumpTo(key: player.key("3"))) }
                player.tick(heard: heard)
                let after = OfflinePlay.after(intendsToPlay: player.intendsToPlay, hereAfter: player.hasOneHere(here),
                                              chosen: player.takePick(), device: .iPhone)
                #expect(after == (round ? .skip : .stop), "\(row) \(heard)")
                guard round else { continue }
                #expect(player.skipFailed(toOneHere: here) == 4 && player.queue.current?.id == "1" && player.intendsToPlay)
            }
        }
    }

    /// A tap that moved nothing picks nothing, and leaves an earlier pick as it was.
    @Test func aRowThatIsGonePicksNothing() {
        let (player, _) = rig()
        player.playTracks(simAlbum(6), start: 2, picked: true)
        #expect(!player.jumpTo(key: 99) && lost(player) == .stop)
        #expect(!player.jumpTo(key: 99) && lost(player) == .skip)
    }
}

@Suite struct QueueControllerRestoreTests {
    private func saved(_ mode: Repeat, at index: Int) -> UpNextQueue {
        toppedUp(startUpNext(simAlbum(4), start: 0).at(index), mode)
    }

    @Test func aQueuePutBackIsShownPausedNothingPlayed() { // :5844-5847
        let (player, engine) = rig()
        let back = player.restoreQueue(startUpNext(simAlbum(4), start: 2), position: 50)
        #expect(back == player.queue && back?.index == 2 && engine.log == ["restore 2 at 50.0"] && !engine.playing)
        #expect(!player.intendsToPlay)
        #expect(player.restoreQueue(startUpNext(simAlbum(4), start: 0), position: 900) != nil && engine.log.last == "restore 0 at 200.0")
        #expect(player.restoreQueue(startUpNext([], start: 0), position: 5) == nil)
        _ = player.restoreQueue(startUpNext(simAlbum(2), start: 0), position: -3)
        #expect(engine.log.last == "restore 0 at 0.0")
        _ = player.restoreQueue(startUpNext(simAlbum(2), start: 0), position: .nan)
        #expect(engine.log.last == "restore 0 at 0.0")
    }

    @Test func notWhileTheMusicIsMeantToBePlaying() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(2), start: 0)
        #expect(player.restoreQueue(startUpNext(simAlbum(4), start: 2), position: 50) == nil)
        #expect(player.queue.ids == ["1", "2"] && engine.log == ["play 0"])
    }

    @Test func fittedToThisDevicesRepeat() { // :5909-5916
        let (all, _) = rig(.all)
        #expect(all.restoreQueue(saved(.off, at: 3), position: 0)?.ids == ["1", "2", "3", "4", "1", "2", "3", "4"])
        let (off, _) = rig()
        #expect(off.restoreQueue(saved(.all, at: 3), position: 0)?.ids == ["1", "2", "3", "4"])
        let (one, _) = rig(.one)
        #expect(one.restoreQueue(saved(.off, at: 1), position: 0)?.ids == ["1", "2", "2", "2", "3", "4"])
    }

    @Test func aChangeHeldIsLetGoByAQueuePutBack() { // :6006
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seeking = true
        player.playNext([simTrack("9")])
        player.intendsToPlay = false
        _ = player.restoreQueue(startUpNext(simAlbum(4), start: 2), position: 50)
        engine.seeking = false
        player.tick(heard: 1)
        #expect(!player.holdsAnEdit && player.queue.ids == ["1", "2", "3", "4"])
    }
}

// (The phone's play bar, 15 Nov) A swipe right on the bar's title: the song before, however far into this one - never
// Previous's restart past 3 s.
@Suite struct QueueControllerSongBeforeTests {
    @Test func theSongBeforeIsGoneToHoweverFarIn() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 1)
        engine.seconds = 30
        #expect(player.toEntryBefore())
        #expect(player.queue.current?.id == "1" && engine.current == "1")
        #expect(engine.log == ["play 1", "skip 0", "resume"])
    }

    @Test func atTheFirstSongNothingMoves() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 30
        #expect(!player.toEntryBefore())
        #expect(player.queue.index == 0 && engine.log == ["play 0"])
    }

    @Test func pausedStaysPaused() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 2)
        player.intendsToPlay = false
        #expect(player.toEntryBefore())
        #expect(engine.current == "2" && engine.log == ["play 2", "skip 1"])
    }

    @Test func historyFollowsAsPreviousMakesIt() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 2)
        engine.seconds = 10
        player.toEntryBefore()
        #expect(player.queue.current?.id == "2" && player.queue.upNext?.startedAt == 1)
    }

    @Test func aJoinNoChangeHasSeenIsCaughtUpWithFirst() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.join(after: 5)
        #expect(player.toEntryBefore())
        #expect(player.queue.current?.id == "1" && player.queue.index == 0)
    }

    @Test func repeatOnesCopiesArePassedOver() {
        let (player, _) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        #expect(!player.toEntryBefore())
        player.next()
        #expect(player.queue.current?.id == "2")
        #expect(player.toEntryBefore())
        #expect(player.queue.current?.id == "1")
    }
}

/// Add to Queue (16 Nov; notes/ios.md "Add to Queue: the swipe, and the menus' one item") - the phone's one way to
/// queue, its swipe and every •••'s one item - is the web's Play Last (AddToQueue.choice): James wanted "the first swipe
/// is play next, and then the next would be play last", then simply "add to queue that just puts it at the end of the
/// queue" - the end of the songs added, ahead of the rest of what plays, as Spotify's Add to queue.
@Suite struct AddToQueueOrderTests {
    @Test func theFirstPlaysNextAndEachAfterItInTheOrderAdded() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(4), start: 0)
        engine.seconds = 2
        #expect(AddToQueue.choice == .last)
        #expect(!player.playLast([simTrack("a")]), "something was playing: added, not started")
        #expect(player.after == ["a", "2", "3", "4"], "nothing added yet: it plays next")
        player.playLast([simTrack("b")])
        player.playLast([simTrack("c")])
        #expect(player.after == ["a", "b", "c", "2", "3", "4"], "each after the ones already added, in the order swiped")
        // an album's or a playlist's ••• adds all of it, in its order, after them
        player.playLast([simTrack("x"), simTrack("y")])
        #expect(player.after == ["a", "b", "c", "x", "y", "2", "3", "4"])
        #expect(engine.ids == ["1", "a", "b", "c", "x", "y", "2", "3", "4"])
    }

    @Test func onceTheAddedArePlayingTheNextGoesAfterTheRestOfThem() {
        let (player, _) = rig()
        player.playTracks(simAlbum(3), start: 0)
        player.playLast([simTrack("a")])
        player.playLast([simTrack("b")])
        player.next()
        #expect(player.queue.current?.id == "a" && player.after == ["b", "2", "3"])
        player.playLast([simTrack("c")])
        #expect(player.after == ["b", "c", "2", "3"], "after b, still waiting - not straight after a")
        player.next()
        player.next()
        #expect(player.queue.current?.id == "c" && player.after == ["2", "3"])
        player.playLast([simTrack("d")])
        #expect(player.after == ["d", "2", "3"], "none waiting: it plays next again")
    }

    @Test func withNothingPlayingTheFirstPlaysAndTheNextFollowsIt() {
        let (player, engine) = rig()
        #expect(player.playLast([simTrack("a")]), "the music starts from it")
        #expect(player.queue.ids == ["a"] && engine.log.last == "play 0")
        #expect(!player.playLast([simTrack("b")]))
        #expect(player.after == ["b"])
    }

    @Test func repeatOnesCopiesStayAheadAsPlayNextsDid() {
        // the song playing's Repeat One copies first, then what is added - where Play Next put it too
        let (player, _) = rig(.one)
        player.playTracks(simAlbum(3), start: 0)
        player.playLast([simTrack("a")])
        let after = player.after
        let copies = after.prefix { $0 == "1" }.count
        #expect(copies > 0 && after.dropFirst(copies).first == "a")
    }

    // Where "after the ones already added" doesn't hold - the engine's own withLast and layoutAt, the web's Play Last
    // too, kept as they are (docs/ios.md "Adding to the queue" says both, checks 401 and 402 ask after them).

    @Test func afterPreviousTheNextAddedPlaysBeforeTheOnesAddedEarlier() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(6), start: 4)
        player.playLast([simTrack("a")])
        player.playLast([simTrack("b")])
        #expect(player.queue.current?.id == "5" && player.after == ["a", "b", "6"])
        engine.seconds = 1
        player.previous()
        #expect(player.queue.current?.id == "4" && player.after == ["5", "a", "b", "6"],
                "Previous: the songs added wait where they were, after the song gone back from")
        player.playLast([simTrack("c")])
        #expect(player.after == ["c", "5", "a", "b", "6"],
                "none added straight after the song playing: c plays next, ahead of a and b")
    }

    @Test func addedInASongsLastSecondsItPlaysAfterTheNextSong() {
        let (player, engine) = rig()
        player.playTracks(simAlbum(3), start: 0)
        engine.seconds = 195
        engine.nextScheduled = true
        #expect(!player.playLast([simTrack("a")]))
        #expect(player.after == ["2", "3"] && player.holdsAnEdit, "song 2 already lined up: the add waits")
        engine.join()
        player.engineChanged()
        #expect(player.queue.current?.id == "2" && player.after == ["a", "3"] && !player.holdsAnEdit,
                "made at the join: after song 2, not straight after song 1")
    }
}
