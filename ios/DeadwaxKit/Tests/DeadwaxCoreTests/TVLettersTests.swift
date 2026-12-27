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

    @Test func anOrderOfNamesHasLettersAndOneOfYearsDecades() {
        for sort in AlbumSort.allCases {
            let letters = TVLetters(view(["1990": 60, "2001": 5], sort: sort), kind: ShelfIndex.kind(sort))
            switch sort {
            case .alphabeticalByArtist, .alphabeticalByName: #expect(letters?.decades == false && letters?.all.count == 27, "\(sort)")
            case .byYearDesc, .byYearAsc: #expect(letters?.decades == true && letters?.all.map(\.label) == ["1990", "2000"], "\(sort)")
            case .newest: #expect(letters == nil)
            }
        }
        #expect(TVLetters(view(["1990": 49], sort: .byYearAsc), kind: .decades) == nil, "the letters' rule for a short list")
    }

    /// (T6) A decade begins at the first of its years there is an album of, and there is none for the albums with no year.
    @Test func aDecadeGoesToTheFirstOfItsYears() throws {
        let years = view(["2021": 3, "2020": 4, "1999": 10, "1994": 9, "1971": 30, Shelf.noYear: 8], sort: .byYearDesc)
        let decades = try #require(TVLetters(years, kind: ShelfIndex.kind(.byYearDesc)))
        #expect(decades.all.map(\.label) == ["2020", "1990", "1970"] && decades.all.map(\.first) == [0, 7, 26])
        #expect(decades.all.map(\.spoken) == ["Jump to the 2020s", "Jump to the 1990s", "Jump to the 1970s"])
        //? the letters' own rules: rows of six, the second begun by a 2020 and holding 1999's first
        #expect(decades.at(6, across: 6, last: nil) == "2020" && decades.at(6, across: 6, last: "1990") == "1990")
        #expect(decades.at(12, across: 6, last: nil) == "1990" && decades.at(60, across: 6, last: nil) == "1970", "among those with no year")
        #expect(decades.down(from: "1970", moved: true, top: 0, across: 6) == "1970" && decades.first("1970") == 26)
        #expect(decades.down(from: "1970", moved: false, top: 42, across: 6) == nil)
    }

    /// Those with no year come last in both orders, so the first decade is always the top of the list.
    @Test func theFirstDecadeIsTheTopOfTheList() throws {
        for sort in [AlbumSort.byYearDesc, .byYearAsc] {
            let albums = (0 ..< 60).map { IndexAlbum(id: "\($0)", name: "\($0)", artist: "a", year: $0 % 7 == 0 ? nil : 1960 + $0) }
            let shelf = Shelf(albums).view(sort, by: .collection, typed: "")
            let decades = try #require(TVLetters(shelf, kind: ShelfIndex.kind(sort)))
            let run = shelf.groups.flatMap(\.items).map { albums[$0].year }
            #expect(decades.all.first?.first == 0 && Set(decades.all.map(\.label)).count == decades.all.count, "\(sort)")
            for decade in decades.all {
                let first = try #require(decade.first), its = try #require(Int(decade.label))
                #expect(run[first].map { $0 / 10 * 10 } == its && (first == 0 || run[first - 1].map { $0 / 10 * 10 } != its), "\(sort) \(its)")
            }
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
