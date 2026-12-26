import Foundation
import Testing
@testable import DeadwaxCore

/// Now Playing's Info on the Apple TV: which of the phone's facts, in what order, and the credits under them.
@Suite struct TVInfoTests {
    private static let song = Song(id: "s3", title: "One Wing", albumId: "al", suffix: "flac", size: 25_165_824, bitRate: 921,
                                   samplingRate: 44100, bitDepth: 16, channelCount: 2)

    private func facts(writers: String? = "Jeff Tweedy", discs: Int = 1, year: Double? = 2009, size: Int64? = 25_165_824) -> AboutFacts {
        let track = AboutTrack(id: "s3", title: "One Wing", artist: "Wilco", album: "Wilco (The Album)", albumId: "al", coverArt: nil, duration: 222)
        let songs = (1...11).map { SongDetails(id: "s\($0)", track: Double($0), discNumber: 1) }
            + (discs > 1 ? [SongDetails(id: "b1", track: 1, discNumber: 2)] : [])
        let album = AboutAlbum(id: "al", name: "Wilco (The Album)", artist: "Wilco", year: year, song: songs)
        let now = SongDetails(id: "s3", track: 3, playCount: 19, displayComposer: writers)
        return AboutCard.facts(track: track, album: album, details: AboutDetails(song: now), size: size, bitRate: size == nil ? nil : 921, now: 0)
    }

    private static let credited = SongCredits(
        level: .song, performers: [CreditPerformer(name: "Jeff Tweedy", did: ["vocals", "guitar"]), CreditPerformer(name: "Nels Cline", did: ["guitar"])],
        written: [CreditJob(job: "Written by", people: [CreditPerson(name: "Jeff Tweedy")])],
        production: [CreditJob(job: "Producer", people: [CreditPerson(name: "Jim Scott")]), CreditJob(job: "Mastered by", people: [CreditPerson(name: "Bob Ludwig")])])

    @Test func theSongsFactsAreThePhonesInTheirOrder() {
        let info = TVInfo(Self.song, facts: facts(), credits: .asking)
        #expect(info.song.title == "The song")
        #expect(info.song.rows.map(\.label) == ["Format", "Size", "Track", "Released", "Written by"])
        #expect(info.song.rows.map(\.value) == [LevelWords.formatWords(FileFacts(song: Self.song)), "24 MB \u{00B7} 921 kbps", "3 of 11", "2009", "Jeff Tweedy"])
        #expect(info.song.rows[0].value.hasPrefix("FLAC, 16-bit, 44.1 kHz"))
        //? the meter says how long it is; how often it was played, its label and how many songs aren't said here
        let left = [AboutFactWords.length, AboutFactWords.played, AboutFactWords.label, AboutFactWords.songs]
        #expect(!info.song.rows.contains { left.contains($0.label) })
    }

    @Test func aDiscIsSaidWhereThereIsMoreThanOne() {
        #expect(TVInfo(Self.song, facts: facts(discs: 2), credits: .asking).song.rows.map(\.label)
            == ["Format", "Size", "Track", "Disc", "Released", "Written by"])
    }

    @Test func aFactNobodyKnowsHasNoRowButTheFormat() {
        let bare = TVInfo(Song(id: "s3"), facts: AboutFacts(song: [], album: []), credits: .offline)
        #expect(bare.song.rows == [TVInfo.Row(id: "Format", label: "Format", value: LevelWords.notKnown)])
        #expect(bare.credits == nil && bare.note == nil && bare.ids == ["Format"], "out of reach with nothing kept: no block, as the phone")
    }

    @Test func theWritersAreSaidOnce() {
        for (state, once) in [(CreditsAsk.State.asking, true), (.failed, true), (.offline, true), (.answered(SongCredits(level: .none)), true),
                              (.answered(Self.credited), false)] {
            let info = TVInfo(Self.song, facts: facts(), credits: state)
            #expect(info.song.rows.contains { $0.label == "Written by" } == once, "\(state)")
            #expect((info.song.rows + (info.credits?.rows ?? [])).filter { $0.label == "Written by" }.count == 1, "\(state)")
        }
    }

    @Test func theCreditsAreAllThereWithNothingToPress() {
        let info = TVInfo(Self.song, facts: facts(), credits: .answered(Self.credited))
        #expect(info.credits?.title == "Credits \u{00B7} on this song")
        #expect(info.credits?.rows.map(\.label) == ["Jeff Tweedy", "Nels Cline", "Written by", "Produced by", "Mastered by"])
        #expect(info.credits?.rows.map(\.value) == ["vocals, guitar", "guitar", "Jeff Tweedy", "Jim Scott", "Bob Ludwig"])
        #expect(info.note == CreditsWords.fromMusicBrainz && info.ids.last == TVInfo.noteID)
    }

    @Test func whyThereAreNoneIsThePhonesOwnSentenceAndAStop() {
        for (state, note) in [(CreditsAsk.State.asking, CreditsWords.loading), (.failed, CreditsWords.unavailable),
                              (.answered(SongCredits(level: .none)), CreditsWords.nothingOnTheAlbum),
                              (.answered(SongCredits(level: .unmatched)), CreditsWords.unmatched)] {
            let info = TVInfo(Self.song, facts: facts(), credits: state)
            #expect(info.note == note && info.credits?.rows.isEmpty == true && info.ids.last == TVInfo.noteID, "\(note)")
        }
    }

    /// What the remote is on stays the row it was as the answers come: only Written by, said by the credits instead, may go.
    @Test func anAnswerTakesNoRowButWrittenBy() {
        let before = TVInfo(Self.song, facts: facts(writers: nil), credits: .asking), after = TVInfo(Self.song, facts: facts(), credits: .asking)
        let answered = TVInfo(Self.song, facts: facts(), credits: .answered(Self.credited))
        #expect(Set(before.ids).isSubset(of: after.ids))
        #expect(Set(after.ids).subtracting(answered.ids) == ["Written by"])
        for info in [before, after, answered] { #expect(Set(info.ids).count == info.ids.count) }
    }

    /// (The review) The credits come in over the note, a row for each: waiting on "Loading credits", the remote would be carried
    /// down past the foot of the pane.
    @Test func waitingOnTheNoteTheRemoteIsLeftOnTheFirstOfThem() {
        let asking = TVInfo(Self.song, facts: facts(), credits: .asking), answered = TVInfo(Self.song, facts: facts(), credits: .answered(Self.credited))
        #expect(answered.stays(TVInfo.noteID, was: asking.ids) == "played.0")
        #expect(answered.stays("Track", was: asking.ids) == "Track" && answered.stays("Written by", was: asking.ids) == nil)
        #expect(answered.stays(TVInfo.noteID, was: answered.ids) == TVInfo.noteID, "gone down to it since")
        let none = TVInfo(Self.song, facts: facts(), credits: .failed)
        #expect(none.stays(TVInfo.noteID, was: asking.ids) == TVInfo.noteID, "none came: it says why")
        #expect(TVInfo(Self.song, facts: facts(), credits: .offline).stays(TVInfo.noteID, was: asking.ids) == nil)
    }
}
