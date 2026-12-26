import Foundation
import Testing
@testable import DeadwaxCore

/// The letters over a long list on the Apple TV: the phone's own index, and where each letter's first is in the TV's one run.
@Suite struct TVLettersTests {
    /// Groups as the phone's sorts make them: each with its label, and as many as `sizes` says.
    private func view(_ sizes: KeyValuePairs<String, Int>, sort: AlbumSort = .alphabeticalByArtist, total: Int? = nil) -> ShelfView {
        var groups: [ShelfGroup] = [], next = 0
        for (label, size) in sizes {
            groups.append(ShelfGroup(key: "\(groups.count)", label: label, items: Array(next..<next + size)))
            next += size
        }
        let index = ShelfIndex.shows(sort, count: total ?? next, typed: "") ? ShelfIndex.entries(groups, sort) : nil
        return ShelfView(sorted: Array(0..<next), found: Array(0..<next), groups: groups, index: index, countText: "")
    }

    @Test func everyLetterIsThereAndOneWithNothingUnderItSaysSo() throws {
        let letters = try #require(TVLetters(view(["B": 7, "D": 40, "#": 13]), kind: .letters))
        #expect(letters.all.map(\.label) == "ABCDEFGHIJKLMNOPQRSTUVWXYZ#".map(String.init))
        #expect(letters.all.filter { $0.first != nil }.map(\.label) == ["B", "D", "#"])
        #expect(letters.first("B") == 0 && letters.first("D") == 7 && letters.first("#") == 47)
        //? the phone's jumps on to the next that has some; here it is dimmed and passed over
        #expect(letters.first("A") == nil && letters.first("C") == nil && letters.first("Z") == nil)
        #expect(letters.all[1].spoken == "Jump to B" && letters.all[26].spoken == "Jump to numbers and symbols")
    }

    @Test func aShortListHasNoneByThePhonesRule() {
        #expect(TVLetters(view(["A": 49]), kind: .letters) == nil)
        #expect(TVLetters(view(["A": 50]), kind: .letters) != nil)
        #expect(ShelfIndex.minimum == 50)
    }

    @Test func onlyAnOrderOfNamesHasThem() {
        for sort in AlbumSort.allCases {
            let shown = TVLetters(view(["1990": 60, "2001": 5], sort: sort), kind: ShelfIndex.kind(sort)) != nil
            #expect(shown == (sort == .alphabeticalByArtist || sort == .alphabeticalByName), "\(sort)")
        }
    }

    @Test func theListIsAtTheLetterOfTheFirstInItsTopRow() throws {
        let letters = try #require(TVLetters(view(["A": 8, "C": 2, "D": 50]), kind: .letters))
        //? rows of six: 0-5 A, 6-11 begins with A and holds C's and D's first, 12 on D
        for (place, letter) in [0: "A", 5: "A", 6: "A", 8: "A", 11: "A", 12: "D", 59: "D"] {
            #expect(letters.at(place, across: 6, last: nil) == letter, "\(place)")
        }
        #expect(letters.at(8, across: 1, last: nil) == "C" && letters.at(10, across: 5, last: nil) == "D")
    }

    /// (App Design, 26 Dec) Back up to them after a jump: the row D begins in begins with an A, and it is D the list was sent to.
    @Test func afterAJumpTheListIsAtTheLetterItWasSentTo() throws {
        let letters = try #require(TVLetters(view(["A": 8, "C": 2, "D": 50]), kind: .letters))
        let first = try #require(letters.first("D"))
        #expect(first % 6 != 0 && letters.at(first, across: 6, last: nil) == "A")
        #expect(letters.at(first, across: 6, last: "D") == "D" && letters.at(6, across: 6, last: "D") == "D")
        #expect(letters.at(first, across: 6, last: "C") == "C", "its first is in that row too")
        //? the list scrolled since, up or down: the first in the row again
        #expect(letters.at(0, across: 6, last: "D") == "A" && letters.at(18, across: 6, last: "C") == "D")
        #expect(letters.at(first, across: 6, last: "B") == "A", "a letter with nothing under it")
    }

    /// (App Design, 26 Dec) The letters are between the bar and the list: back up to the bar and down twice is no jump.
    @Test func downOnlyPassingThroughGoesBackWhereItWas() throws {
        let letters = try #require(TVLetters(view(["A": 8, "C": 2, "D": 50]), kind: .letters))
        #expect(letters.down(from: "D", moved: false, top: 36, across: 6) == nil, "the middle of D")
        #expect(letters.down(from: "D", moved: true, top: 36, across: 6) == "D")
        #expect(letters.down(from: "A", moved: true, top: 36, across: 6) == "A")
        //? its first in the row at the top already: that one, and not the nearest
        #expect(letters.down(from: "D", moved: false, top: 6, across: 6) == "D" && letters.down(from: "A", moved: false, top: 0, across: 6) == "A")
        #expect(letters.down(from: "A", moved: false, top: 6, across: 6) == nil && letters.down(from: nil, moved: true, top: 0, across: 6) == nil)
    }

    /// Where each letter goes is where its own first is: over a real shelf's sorts, the one before it is another letter's.
    @Test func eachGoesToItsOwnFirst() throws {
        let names = (0..<70).map { "\(["abba", "beck", "can", "low", "yes", "10cc"][$0 % 6]) \($0)" }
        let artists = names.sorted { Fold.initial(of: $0) == "#" ? false : Fold.initial(of: $1) == "#" ? true : $0 < $1 }
        var groups: [ShelfGroup] = []
        for (place, name) in artists.enumerated() {
            let letter = Fold.initial(of: name)
            if groups.last?.label == letter { groups[groups.count - 1].items.append(place) } else {
                groups.append(ShelfGroup(key: letter, label: letter, items: [place]))
            }
        }
        let shelf = ShelfView(sorted: Array(artists.indices), found: Array(artists.indices), groups: groups,
                              index: ShelfIndex.entries(groups, .name), countText: "")
        let letters = try #require(TVLetters(shelf, kind: ShelfIndex.kind(ArtistOrder.name)))
        #expect(letters.all.compactMap(\.first).count == 6)
        for letter in letters.all {
            guard let first = letter.first else { continue }
            #expect(Fold.initial(of: artists[first]) == letter.label)
            #expect(first == 0 || Fold.initial(of: artists[first - 1]) != letter.label)
        }
    }
}
