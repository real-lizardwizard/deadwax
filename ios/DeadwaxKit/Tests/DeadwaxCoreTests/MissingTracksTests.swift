import Foundation
import Testing
@testable import DeadwaxCore

/// Every missing track (2 Dec - deadwax-plans/missing-tracks.md; notes/ios.md "Every missing track (2 Dec)"). James, 1
/// Dec: "when a source is missing a bunch of tracks, it just says "and x more" but I would like to be able to click or
/// tap on that to see exactly what's missing". Sources.missingList is what a card's amber line opens to - the app's own,
/// so held here rather than by the web's vectors (the web's card keeps its line): a long list, two discs, no disc given,
/// an untitled track, an older server's five names under a larger count, and one to three missing, where nothing opens.
/// And (after review) each row's number on its own disc, from the release searched for (Sources.DiscNumbers): a second
/// disc from 1, as the drawing has it; a one-disc release as before; a track the release doesn't number as sent.
@Suite struct MissingTracksTests {
    /// A folder of The Wall missing `missing`, counted as `count` (the server's `missing_count`).
    static func card(_ missing: [MissingTrack], count: Int? = nil) -> Candidate {
        Candidate(username: "halfwall", directory: "Pink Floyd - The Wall [FLAC]", score: 0.61, missingTracks: missing,
                  missingCount: count ?? missing.count)
    }

    static func track(_ position: Int, _ title: String, disc: Int? = 1) -> MissingTrack {
        MissingTrack(position: position, disc: disc, title: title)
    }

    /// A release as Get searched for it: its discs' titles, numbered through (`position`) and on each disc.
    static func release(_ discs: [[String]]) -> [GetTrack] {
        var tracks: [GetTrack] = []
        for (at, titles) in discs.enumerated() {
            for (place, title) in titles.enumerated() {
                tracks.append(GetTrack(position: tracks.count + 1, title: title, lengthMs: nil, disc: at + 1,
                                       discPosition: place + 1, artist: nil, artistMbids: [], discTitle: nil, video: false))
            }
        }
        return tracks
    }

    /// The Wall: thirteen on each disc - Hey You is 14 through, 1 on its disc.
    static let wall = release([
        ["In the Flesh?", "The Thin Ice", "Another Brick in the Wall, Part 1", "The Happiest Days of Our Lives",
         "Another Brick in the Wall, Part 2", "Mother", "Goodbye Blue Sky", "Empty Spaces", "Young Lust", "One of My Turns",
         "Don't Leave Me Now", "Another Brick in the Wall, Part 3", "Goodbye Cruel World"],
        ["Hey You", "Is There Anybody Out There?", "Nobody Home", "Vera", "Bring the Boys Back Home", "Comfortably Numb",
         "The Show Must Go On", "In the Flesh", "Run Like Hell", "Waiting for the Worms", "Stop", "The Trial",
         "Outside the Wall"],
    ])

    /// A folder of The Wall missing four of the first disc and six of the second, as the server sends them.
    static let twoDiscs = [
        track(3, "Another Brick in the Wall, Part 1"), track(6, "Mother"), track(9, "Young Lust"),
        track(13, "Goodbye Cruel World"),
        track(14, "Hey You", disc: 2), track(15, "Is There Anybody Out There?", disc: 2),
        track(19, "Comfortably Numb", disc: 2), track(22, "Run Like Hell", disc: 2),
        track(25, "The Trial", disc: 2), track(26, "Outside the Wall", disc: 2),
    ]

    /// The Wall's first disc, missing ten of its thirteen - all on disc 1.
    static let tenOnOne = [
        track(1, "In the Flesh?"), track(2, "The Thin Ice"), track(3, "Another Brick in the Wall, Part 1"),
        track(4, "The Happiest Days of Our Lives"), track(5, "Another Brick in the Wall, Part 2"), track(6, "Mother"),
        track(7, "Goodbye Blue Sky"), track(8, "Empty Spaces"), track(9, "Young Lust"), track(10, "One of My Turns"),
    ]

    @Test func aLongListNamesEveryTrackInItsOrderWithItsNumber() {
        let list = Sources.missingList(Self.card(Self.tenOnOne))
        #expect(list != nil)
        guard let list else { return }
        // the line closed is as it was; open, it counts them
        #expect(Sources.missingLine(Self.card(Self.tenOnOne))
                == "Missing “In the Flesh?”, “The Thin Ice”, “Another Brick in the Wall, Part 1” and 7 more")
        #expect(list.line == "Missing 10 tracks")
        // one disc, no headings, every row in the server's order
        #expect(!list.headings && list.discs.count == 1 && list.unnamed == 0)
        let rows = list.discs[0].rows
        #expect(rows.map(\.title) == Self.tenOnOne.map(\.title))
        #expect(rows.map(\.shownNumber) == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"])
        #expect(rows.map(\.id) == Array(0..<10))
        #expect(rows.allSatisfy { $0.titled })
        // VoiceOver reads a row as its number then its title
        #expect(SourcesWords.missingRow(rows[2]) == "Track 3, Another Brick in the Wall, Part 1")
        // one named of four: the open line counts all four, the other three unnamed
        let one = Sources.missingList(Self.card([Self.track(1, "Overture")], count: 4))
        #expect(one?.line == "Missing 4 tracks" && one?.unnamed == 3)
        #expect(Sources.missingCount(1) == "Missing 1 track")
    }

    @Test func twoDiscsAreHeadedEachInItsOrder() {
        let missing = Self.twoDiscs
        guard let list = Sources.missingList(Self.card(missing)) else {
            Issue.record("a two-disc list opens")
            return
        }
        #expect(list.headings)
        #expect(list.discs.map(\.number) == [1, 2])
        #expect(list.discs.map(\.id) == [0, 1])
        #expect(list.discs.map { $0.rows.map(\.title) } == [
            ["Another Brick in the Wall, Part 1", "Mother", "Young Lust", "Goodbye Cruel World"],
            ["Hey You", "Is There Anybody Out There?", "Comfortably Numb", "Run Like Hell", "The Trial", "Outside the Wall"],
        ])
        // with no release to hand, the number the server sent: the running number across the album
        #expect(list.discs[1].rows.map(\.shownNumber) == ["14", "15", "19", "22", "25", "26"])
        // each row keeps its place in the whole list
        #expect(list.discs.flatMap(\.rows).map(\.id) == Array(0..<10))
        #expect(list.discs.map { SourcesWords.disc($0.number) } == ["Disc 1", "Disc 2"])
        // a folder missing only its second disc: one heading, Disc 2
        let second = Sources.missingList(Self.card(Array(missing[4...])))
        #expect(second?.headings == true && second?.discs.map(\.number) == [2])
        // a track with no disc beside a second disc's: under Disc 1
        let mixed = Sources.missingList(Self.card([Self.track(1, "A", disc: nil), Self.track(2, "B", disc: nil),
                                                   Self.track(3, "C", disc: 2), Self.track(4, "D", disc: 2)]))
        #expect(mixed?.headings == true && mixed?.discs.map(\.number) == [1, 2])
    }

    @Test func noDiscGivenIsOneDiscWithNoHeadings() {
        let missing = (1...6).map { Self.track($0, "Song \($0)", disc: nil) }
        let list = Sources.missingList(Self.card(missing))
        #expect(list?.headings == false)
        #expect(list?.discs.count == 1 && list?.discs.first?.number == 1 && list?.discs.first?.rows.count == 6)
        // all on disc 1, given: no headings either
        #expect(Sources.missingList(Self.card(Self.tenOnOne))?.headings == false)
    }

    @Test func anUntitledTrackIsTrackAndItsNumber() {
        let missing = [Self.track(5, "Five"), Self.track(6, "Six"), Self.track(7, ""), Self.track(8, "Eight")]
        guard let list = Sources.missingList(Self.card(missing)) else {
            Issue.record("four missing opens")
            return
        }
        let row = list.discs[0].rows[2]
        #expect(row.title == "track 7" && !row.titled && row.shownNumber == "7")
        // read once, by its number - never "Track 7, track 7"
        #expect(SourcesWords.missingRow(row) == "Track 7")
        // the line says it as it did ("“track 7”")
        #expect(Sources.missingLine(Self.card([Self.track(7, "")])) == "Missing “track 7”")
        // no number at all: its title alone, no number drawn
        let unnumbered = Sources.missingList(Self.card([MissingTrack(title: "Hidden"), Self.track(2, "B"),
                                                        Self.track(3, "C"), Self.track(4, "D")]))
        let first = unnumbered?.discs.first?.rows.first
        #expect(first?.shownNumber == "" && first.map(SourcesWords.missingRow) == "Hidden")
    }

    @Test func anOlderServersFiveNamesAreShownAndTheRestCountedNeverNamed() {
        // deadwax before 2.1.64: the first five named, eight counted
        let five = Array(Self.tenOnOne.prefix(5))
        guard let list = Sources.missingList(Self.card(five, count: 8)) else {
            Issue.record("five of eight opens")
            return
        }
        #expect(list.line == "Missing 8 tracks")
        #expect(list.discs.flatMap(\.rows).map(\.title) == five.map(\.title))
        #expect(list.unnamed == 3 && SourcesWords.andMore(list.unnamed) == "and 3 more")
        // and the line closed is what it always was
        #expect(Sources.missingLine(Self.card(five, count: 8))
                == "Missing “In the Flesh?”, “The Thin Ice”, “Another Brick in the Wall, Part 1” and 5 more")
        // a server naming them all: nothing unnamed
        #expect(Sources.missingList(Self.card(Self.tenOnOne))?.unnamed == 0)
        // a count smaller than the names never takes any away
        #expect(Sources.missingList(Self.card(Self.tenOnOne, count: 4))?.unnamed == 0)
        #expect(Sources.missingList(Self.card(Self.tenOnOne, count: 4))?.line == "Missing 10 tracks")
    }

    @Test func oneToThreeMissingOpenNothing() {
        // the line names every one: nothing more to show
        for n in 1...3 {
            let missing = Array(Self.tenOnOne.prefix(n))
            #expect(Sources.missingLine(Self.card(missing)) != nil, "\(n)")
            #expect(Sources.missingList(Self.card(missing)) == nil, "\(n)")
        }
        // four opens: "… and 1 more"
        #expect(Sources.missingList(Self.card(Array(Self.tenOnOne.prefix(4)))) != nil)
        // nothing missing; a count with no names (the line says "Missing 6 tracks" - nothing to list)
        #expect(Sources.missingList(Self.card([])) == nil)
        #expect(Sources.missingLine(Self.card([], count: 6)) == "Missing 6 tracks")
        #expect(Sources.missingList(Self.card([], count: 6)) == nil)
        // an answer with neither
        #expect(Sources.missingList(Candidate(username: "u", score: 1)) == nil)
    }

    @Test func aSecondDiscIsNumberedFromOneAsTheReleaseHasIt() {
        let numbers = Sources.DiscNumbers(Self.wall)
        // a folder of the first disc alone: the second disc whole, Hey You 1 … Outside the Wall 13 (the drawing's)
        let second = Self.wall.filter { $0.disc == 2 }.map { Self.track($0.position, $0.title, disc: 2) }
        guard let list = Sources.missingList(Self.card(second), numbers: numbers) else {
            Issue.record("a missing second disc opens")
            return
        }
        #expect(list.headings && list.discs.map(\.number) == [2])
        #expect(list.discs[0].rows.map(\.shownNumber) == (1...13).map(String.init))
        #expect(list.discs[0].rows.first?.title == "Hey You" && list.discs[0].rows.last?.title == "Outside the Wall")
        #expect(SourcesWords.missingRow(list.discs[0].rows[5]) == "Track 6, Comfortably Numb")
        // tracks missing from both: the first disc's as they were, the second's from 1
        let both = Sources.missingList(Self.card(Self.twoDiscs), numbers: numbers)
        #expect(both?.discs.map { $0.rows.map(\.shownNumber) } == [["3", "6", "9", "13"], ["1", "2", "6", "9", "12", "13"]])
        // the closed line is the web's, untouched by it
        #expect(Sources.missingLine(Self.card(second))
                == "Missing “Hey You”, “Is There Anybody Out There?”, “Nobody Home” and 10 more")
    }

    @Test func aOneDiscReleaseIsNumberedAsBefore() {
        let release = Self.release([Self.tenOnOne.map(\.title)
                                    + ["Don't Leave Me Now", "Another Brick in the Wall, Part 3", "Goodbye Cruel World"]])
        let list = Sources.missingList(Self.card(Self.tenOnOne), numbers: Sources.DiscNumbers(release))
        #expect(list != nil && list == Sources.missingList(Self.card(Self.tenOnOne)))
        #expect(list?.headings == false && list?.discs.first?.rows.map(\.shownNumber) == (1...10).map(String.init))
    }

    @Test func aTrackTheReleaseDoesntNumberKeepsTheNumberSent() {
        let numbers = Sources.DiscNumbers(Self.wall)
        // a running number the release hasn't got (27 of 26), and one it has on another disc than the server says: as
        // sent, never a guess - beside two it numbers
        let odd = [Self.track(14, "Hey You", disc: 2), Self.track(27, "Bonus", disc: 2),
                   Self.track(16, "Nobody Home", disc: 3), Self.track(17, "Vera", disc: 2)]
        #expect(Sources.missingList(Self.card(odd), numbers: numbers)?.discs.flatMap(\.rows).map(\.shownNumber)
                == ["1", "27", "16", "4"])
        // a release with no tracklist (a manual search, the album as a whole): every one as sent
        #expect(Sources.DiscNumbers([]) == .none)
        #expect(Sources.missingList(Self.card(Self.twoDiscs), numbers: Sources.DiscNumbers([]))
                == Sources.missingList(Self.card(Self.twoDiscs)))
        // no number sent: none drawn; no disc sent counts as disc 1, as its heading does
        #expect(numbers.number(MissingTrack(title: "Hidden")) == nil)
        #expect(numbers.number(Self.track(3, "x", disc: nil)) == 3 && numbers.number(Self.track(15, "x", disc: nil)) == 15)
    }

    @Test func anUntitledTrackIsCalledByTheNumberItsDrawnWith() {
        let missing = [Self.track(14, "Hey You", disc: 2), Self.track(15, "", disc: 2),
                       Self.track(16, "Nobody Home", disc: 2), Self.track(17, "Vera", disc: 2)]
        let row = Sources.missingList(Self.card(missing), numbers: Sources.DiscNumbers(Self.wall))?.discs.first?.rows[1]
        #expect(row?.title == "track 2" && row?.shownNumber == "2" && row?.titled == false)
        #expect(row.map(SourcesWords.missingRow) == "Track 2")
        // the closed line names it as the web does, by its running number
        #expect(Sources.missingLine(Self.card(missing)) == "Missing “Hey You”, “track 15”, “Nobody Home” and 1 more")
    }

    @Test func theLineOpensExactlyWhenItEndsInAndMore() {
        // the button and the line can never disagree: a list exactly when the line ends "and N more"
        let cases: [([MissingTrack], Int?)] = [
            ([], nil), ([], 3), (Array(Self.tenOnOne.prefix(1)), nil), (Array(Self.tenOnOne.prefix(1)), 2),
            (Array(Self.tenOnOne.prefix(2)), 5), (Array(Self.tenOnOne.prefix(3)), nil), (Array(Self.tenOnOne.prefix(3)), 3),
            (Array(Self.tenOnOne.prefix(3)), 9), (Array(Self.tenOnOne.prefix(4)), nil), (Array(Self.tenOnOne.prefix(5)), 8),
            (Self.tenOnOne, nil), (Self.tenOnOne, 1),
        ]
        for (missing, count) in cases {
            let card = Self.card(missing, count: count)
            let line = Sources.missingLine(card) ?? ""
            #expect((Sources.missingList(card) != nil) == line.hasSuffix(" more"), "\(missing.count) of \(count ?? -1)")
        }
    }
}
