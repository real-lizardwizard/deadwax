import Foundation
import Testing
@testable import DeadwaxCore

/// Columns that drag (U5a - notes/ios.md "Columns that drag (U5a)"; App Design's answers of 4 Dec): which rules drag,
/// the neighbour rule, the leasts and mosts, the fit (MacTable.widths whenever nothing is kept), hiding, View > Columns'
/// choices, the prefs' codec, and the order's words and arrow for the list's `sort` hook.
@Suite struct MacColumnsTests {
    typealias Column = MacColumns.Column

    /// Albums as its page draws it: Album (the rest), Artist 150, Year 54, Songs 58.
    static let albums = [Column(key: "album", title: "Album", width: .flexible, control: false),
                         Column(key: "artist", title: "Artist", width: .fixed(150), control: false),
                         Column(key: "year", title: "Year", width: .fixed(54), control: false),
                         Column(key: "songs", title: "Songs", width: .fixed(58), control: false)]
    /// An album's songs: #, Title, Plays, Length, and the ••• (a `controls` column, untitled).
    static let album = [Column(key: "number", title: "#", width: .fixed(46), control: false),
                        Column(key: "title", title: "Title", width: .flexible, control: false),
                        Column(key: "plays", title: "Plays", width: .fixed(70), control: false),
                        Column(key: "length", title: "Length", width: .fixed(66), control: false),
                        Column(key: "more", title: "", width: .fixed(44), control: true)]
    /// Tags: the checkbox (untitled), #, Title, Length.
    static let tags = [Column(key: "check", title: "", width: .fixed(34), control: false),
                       Column(key: "number", title: "#", width: .fixed(38), control: false),
                       Column(key: "title", title: "Title", width: .flexible, control: false),
                       Column(key: "length", title: "Length", width: .fixed(62), control: false)]
    /// Top Songs: #, Title and Album, the two sharing what # leaves.
    static let top = [Column(key: "number", title: "#", width: .fixed(46), control: false),
                      Column(key: "title", title: "Title", width: .flexible, control: false),
                      Column(key: "album", title: "Album", width: .flexible, control: false)]
    /// The discography: Album, Year, Songs, In Your Library (flexible), the buttons (`controls`, untitled).
    static let discography = [Column(key: "album", title: "Album", width: .flexible, control: false),
                              Column(key: "year", title: "Year", width: .fixed(54), control: false),
                              Column(key: "songs", title: "Songs", width: .fixed(64), control: false),
                              Column(key: "inYourLibrary", title: "In Your Library", width: .flexible, control: false),
                              Column(key: "actions", title: "", width: .fixed(120), control: true)]

    static func close(_ a: [Double], _ b: [Double]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 0.000_001 }
    }

    static func near(_ a: [String: Double], _ b: [String: Double]) -> Bool {
        Set(a.keys) == Set(b.keys) && a.allSatisfy { (key: String, value: Double) -> Bool in
            abs(value - (b[key] ?? .nan)) < 0.000_001
        }
    }

    /// Release's tracks as the Release box draws them (MacReleaseTab's): #, Title, Length, Your File, Its Length, and the
    /// note - untitled, so it never sizes - flexible beside the one-column editor, 160 beside the two-column one.
    static func release(note: MacTable.Width) -> [Column] {
        [Column(key: "number", title: "#", width: .fixed(44), control: false),
         Column(key: "title", title: "Title", width: .flexible, control: false),
         Column(key: "length", title: "Length", width: .fixed(62), control: false),
         Column(key: "yourFile", title: "Your file", width: .flexible, control: false),
         Column(key: "itsLength", title: "Its length", width: .fixed(80), control: false),
         Column(key: "note", title: "", width: note, control: false)]
    }

    // MARK: answer 2 - which rules drag

    @Test func aColumnIsSizeableTitledNotANumberAndNotButtons() {
        #expect(MacColumns.sizeable(title: "Artist", control: false))
        #expect(!MacColumns.sizeable(title: "", control: false), "the checkbox, the issues, the note")
        #expect(!MacColumns.sizeable(title: " ", control: false))
        #expect(!MacColumns.sizeable(title: "#", control: false), "a number")
        #expect(!MacColumns.sizeable(title: "Play", control: true), "a column of buttons, words or none")
        #expect(Self.albums.allSatisfy { $0.sizeable })
        #expect(Self.album.map(\.sizeable) == [false, true, true, true, false])
    }

    @Test func onlyARuleBetweenTwoSizeableColumnsDrags() {
        #expect(MacColumns.drags(Self.albums) == [true, true, true])
        // an album's songs: none beside # or the •••
        #expect(MacColumns.drags(Self.album) == [false, true, true, false])
        // Tags: none beside the checkbox or #
        #expect(MacColumns.drags(Self.tags) == [false, false, true])
        // the discography: none beside its buttons
        #expect(MacColumns.drags(Self.discography) == [true, true, true, false])
        #expect(MacColumns.drags(Self.top) == [false, true])
        #expect(MacColumns.drags([Self.albums[0]]) == [] && MacColumns.drags([]) == [])
    }

    @Test func onlyARuleThatDragsLights() {
        // (answer 16) lit while the pointer is over its strip, or while it drags
        #expect(MacColumns.lit(drags: true, hovered: true, dragging: false))
        #expect(MacColumns.lit(drags: true, hovered: false, dragging: true))
        #expect(!MacColumns.lit(drags: true, hovered: false, dragging: false))
        // (its review) never a rule that doesn't drag, whatever the pointer was last over
        #expect(!MacColumns.lit(drags: false, hovered: true, dragging: false))
        #expect(!MacColumns.lit(drags: false, hovered: true, dragging: true))
        // the review's: an album's Length hidden with the pointer on Plays|Length - the rule there now Plays|•••, which
        // has no strip
        let shown = MacColumns.shown(Self.album, hidden: ["length"]).map { (index: Int) -> Column in Self.album[index] }
        let drags = MacColumns.drags(shown)
        #expect(drags == [false, true, false])
        #expect(!MacColumns.lit(drags: drags[2], hovered: true, dragging: false))
    }

    // MARK: answer 3 - leasts and mosts

    @Test func theLeastsAndMostsAreTheAnswersOwn() {
        // a fixed column: 60% of its width, never under 40 - Artist's 90, Year's and Songs' 40 (32.4 and 34.8 raised)
        #expect(MacColumns.leasts(Self.albums, grow: 0) == [160, 90, 40, 40])
        // its most 2.5 times; a flexible one has none of its own
        #expect(MacColumns.mosts(Self.albums) == [.infinity, 375, 135, 145])
        // the name's least grows with the cover at the rows' size, as Playlists' Playlist's always has
        for size in MacRowSize.allCases {
            #expect(MacColumns.least(Self.albums, at: 0, grow: size.coverGrowth)
                    == MacAlbumFacts.playlistLeast(size), "\(size)")
        }
        #expect(MacColumns.least(Self.albums, at: 0, grow: 12) == MacLook.nameColumnLeast + 12)
        // another flexible column: 120, whatever the cover
        #expect(MacColumns.least(Self.top, at: 2, grow: 12) == MacLook.flexibleColumnLeast)
        #expect(MacColumns.least(Self.discography, at: 3, grow: 0) == 120)
        // a column that isn't sizeable never changes: its own width both ways
        #expect(MacColumns.least(Self.album, at: 0, grow: 0) == 46 && MacColumns.most(Self.album[0]) == 46)
        #expect(MacColumns.least(Self.tags, at: 0, grow: 0) == 34 && MacColumns.most(Self.tags[0]) == 34)
        // a sizeable fixed column narrower than 40 can't be made narrower than it is
        let narrow = Column(key: "n", title: "N", width: .fixed(34), control: false)
        #expect(MacColumns.least([narrow], at: 0, grow: 0) == 34)
        // the numbers are MacLook's tokens
        #expect(MacLook.columnLeastShare == 0.6 && MacLook.columnLeast == 40 && MacLook.columnMostTimes == 2.5)
        #expect(MacLook.flexibleColumnLeast == 120 && MacLook.nameColumnLeast == 160)
    }

    @Test func theNameIsTheFirstSizeableColumn() {
        #expect(MacColumns.name(Self.albums) == 0)
        #expect(MacColumns.name(Self.album) == 1, "Title, not #")
        #expect(MacColumns.name(Self.tags) == 2)
        #expect(MacColumns.name([Self.album[0], Self.album[4]]) == nil)
    }

    // MARK: answer 3 - the neighbour rule

    @Test func aRuleMovesWithThePointerTheLeftColumnGrowingByWhatTheRightGives() {
        let widths = MacTable.widths(Self.albums.map(\.width), total: 700)
        #expect(widths == [438, 150, 54, 58])
        let leasts = MacColumns.leasts(Self.albums, grow: 0)
        let mosts = MacColumns.mosts(Self.albums)
        // (check 900) Artist widened from its left rule: Album gives, Year and Songs keep theirs
        #expect(MacColumns.dragged(widths, rule: 0, by: -50, leasts: leasts, mosts: mosts) == [388, 200, 54, 58])
        // its right rule has only Year's give: Year down to its 40, and no further
        #expect(MacColumns.dragged(widths, rule: 1, by: 50, leasts: leasts, mosts: mosts) == [438, 164, 40, 58])
        // (check 901) as wide as it goes: Artist's most, 375, Album keeping the rest
        #expect(MacColumns.dragged(widths, rule: 0, by: -1000, leasts: leasts, mosts: mosts) == [213, 375, 54, 58])
        // as narrow as it goes: Artist's least, 90
        #expect(MacColumns.dragged(widths, rule: 0, by: 1000, leasts: leasts, mosts: mosts) == [498, 90, 54, 58])
        // in a narrower list Album's least stops it first
        let narrow = MacTable.widths(Self.albums.map(\.width), total: 500)
        #expect(MacColumns.dragged(narrow, rule: 0, by: -1000, leasts: leasts, mosts: mosts) == [160, 228, 54, 58])
        // nothing moves for a rule that isn't there, or a step that isn't a number
        #expect(MacColumns.dragged(widths, rule: 3, by: 10, leasts: leasts, mosts: mosts) == widths)
        #expect(MacColumns.dragged(widths, rule: -1, by: 10, leasts: leasts, mosts: mosts) == widths)
        #expect(MacColumns.dragged(widths, rule: 0, by: .nan, leasts: leasts, mosts: mosts) == widths)
        // a side already past its least (the fit's last resort) is never made worse: the rule only moves its way
        let crushed = [100.0, 90, 40, 40]
        #expect(MacColumns.dragged(crushed, rule: 0, by: -10, leasts: leasts, mosts: mosts) == crushed)
        #expect(MacColumns.dragged(crushed, rule: 0, by: 10, leasts: leasts, mosts: mosts) == crushed)
    }

    @Test func whatADragKeepsDrawsItAgainWhereItLetGo() {
        let leasts = MacColumns.leasts(Self.albums, grow: 0)
        let mosts = MacColumns.mosts(Self.albums)
        let drawn = MacColumns.widths(Self.albums, kept: MacColumns.Kept(), total: 700, grow: 0)
        let dragged = MacColumns.dragged(drawn, rule: 0, by: -50, leasts: leasts, mosts: mosts)
        let kept = MacColumns.keeping(dragged, rule: 0, of: Self.albums, into: MacColumns.Kept())
        // the rule's own two columns: Artist's 150 and the 50 it moved - Album a share; Year and Songs nothing kept
        #expect(kept.points == ["artist": 200] && kept.shares == ["album": 1])
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 700, grow: 0) == dragged)
        // a wider window: the fixed ones as kept, Album the rest
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 900, grow: 0) == [588, 200, 54, 58])
        // between two flexible columns (Top Songs' Title and Album) the shares follow the pointer exactly
        let top = MacColumns.widths(Self.top, kept: MacColumns.Kept(), total: 600, grow: 0)
        #expect(top == [46, 277, 277])
        let moved = MacColumns.dragged(top, rule: 1, by: 50, leasts: MacColumns.leasts(Self.top, grow: 0),
                                       mosts: MacColumns.mosts(Self.top))
        #expect(moved == [46, 327, 227])
        let shares = MacColumns.keeping(moved, rule: 1, of: Self.top, into: MacColumns.Kept())
        #expect(shares.points.isEmpty, "# isn't sizeable: never kept")
        #expect(Self.close(MacColumns.widths(Self.top, kept: shares, total: 600, grow: 0), moved))
        // the shares average 1, and hold at another width
        #expect(abs((shares.shares["title"] ?? 0) + (shares.shares["album"] ?? 0) - 2) < 0.000_001)
        let wider: [Double] = [46, 754.0 * 327 / 554, 754.0 * 227 / 554]
        #expect(Self.close(MacColumns.widths(Self.top, kept: shares, total: 800, grow: 0), wider))
        // a hidden column's kept width, and the columns hidden, stay as they were
        let hidden = MacColumns.Kept(points: ["year": 80], hidden: ["year"])
        let shown = [Self.albums[0], Self.albums[1], Self.albums[3]]
        let after = MacColumns.keeping([400, 180, 58], rule: 0, of: shown, into: hidden)
        #expect(after.points == ["year": 80, "artist": 180] && after.hidden == ["year"])
        // a rule that isn't there keeps nothing new
        #expect(MacColumns.keeping([400, 180, 58], rule: 2, of: shown, into: hidden) == hidden)
    }

    @Test func aDragKeepsItsOwnTwoColumnsNeverOneANarrowWindowSqueezed() {
        // (its review) Artist kept at its most, 375; a 589 window squeezes it to about 323 so Album has its 160
        let kept = MacColumns.Kept(points: ["artist": 375], shares: ["album": 1])
        let leasts = MacColumns.leasts(Self.albums, grow: 0)
        let mosts = MacColumns.mosts(Self.albums)
        let narrow = MacColumns.widths(Self.albums, kept: kept, total: 589, grow: 0)
        let squeeze: Double = 160 - (589 - 375 - 54 - 58)
        let wanted: [Double] = [160, 375 - squeeze * 285 / 317, 54 - squeeze * 14 / 317, 58 - squeeze * 18 / 317]
        #expect(Self.close(narrow, wanted))
        #expect(abs(narrow[1] - 322.85) < 0.01)
        // Year|Songs dragged 3 there: Artist's 375 untouched, so a wider window draws it at 375 again - Year and Songs
        // (App Design's ruling, 4 Dec, the third round) kept as they were let go, 54.44 and 51.71
        let moved = MacColumns.dragged(narrow, rule: 2, by: 3, leasts: leasts, mosts: mosts)
        #expect(Self.close(moved, [narrow[0], narrow[1], narrow[2] + 3, narrow[3] - 3]))
        let after = MacColumns.keeping(moved, rule: 2, of: Self.albums, into: kept)
        #expect(Self.near(after.points, ["artist": 375, "year": narrow[2] + 3, "songs": narrow[3] - 3]))
        let widened = MacColumns.widths(Self.albums, kept: after, total: 900, grow: 0)
        #expect(widened[1] == 375)
        #expect(Self.close(widened, [900 - 375 - narrow[2] - narrow[3], 375, narrow[2] + 3, narrow[3] - 3]))
        // a squeezed column beside the rule (App Design's ruling, 4 Dec): kept as it was let go, its squeezed width and
        // the 3 - not what it was kept at moved by the 3
        let narrowed = MacColumns.dragged(narrow, rule: 1, by: -3, leasts: leasts, mosts: mosts)
        #expect(Self.close(narrowed, [narrow[0], narrow[1] - 3, narrow[2] + 3, narrow[3]]))
        let shrunk = MacColumns.keeping(narrowed, rule: 1, of: Self.albums, into: kept)
        #expect(Self.near(shrunk.points, ["artist": narrow[1] - 3, "year": narrow[2] + 3]))
        // held between its least and most: a step past them keeps the least or most
        let most = MacColumns.Kept(points: ["artist": 375])
        let wide = MacColumns.widths(Self.albums, kept: most, total: 1200, grow: 0)
        #expect(wide == [713, 375, 54, 58])
        #expect(MacColumns.keeping([703, 385, 54, 58], rule: 0, of: Self.albums, into: most).points
                == ["artist": 375])
    }

    @Test func aDraggedColumnKeepsTheWidthItWasLetGoAt() {
        // (App Design's ruling, 4 Dec, the third round) Albums squeezed - Artist widened to 375, then the window or the
        // side panel left the list 589: drawn [160, 322.85, 51.44, 54.71]. What you let go at is what's kept, for the
        // two columns beside the rule dragged - never their kept widths moved by the distance
        let kept = MacColumns.Kept(points: ["artist": 375], shares: ["album": 1])
        let leasts = MacColumns.leasts(Self.albums, grow: 0)
        let mosts = MacColumns.mosts(Self.albums)
        let narrow = MacColumns.widths(Self.albums, kept: kept, total: 589, grow: 0)
        #expect(narrow[0] == 160 && abs(narrow[1] - 322.854_889_59) < 0.000_001
                && abs(narrow[2] - 51.438_485_804) < 0.000_001 && abs(narrow[3] - 54.706_624_606) < 0.000_001)
        // Album|Artist 10 right: Artist kept at 312.85 as it was let go - not 365, its 375 less the 10, which squeezed
        // Album straight back to its least 160 - so Album moves on the first drag, and the rule settles within 6 of it
        let right = MacColumns.dragged(narrow, rule: 0, by: 10, leasts: leasts, mosts: mosts)
        #expect(Self.close(right, [170, narrow[1] - 10, narrow[2], narrow[3]]))
        let wider = MacColumns.keeping(right, rule: 0, of: Self.albums, into: kept)
        #expect(Self.near(wider.points, ["artist": narrow[1] - 10]))
        #expect(abs((wider.points["artist"] ?? 0) - 312.854_889_59) < 0.000_001)
        let a = MacColumns.widths(Self.albums, kept: wider, total: 589, grow: 0)
        #expect(Self.close(a, [589 - (narrow[1] - 10) - 54 - 58, narrow[1] - 10, 54, 58]))
        #expect(a[0] > 160, "Album moves on the first drag")
        #expect(abs(a[0] - right[0]) < 6, "the rule settles \(a[0] - right[0]) from where it was let go")
        // Artist|Year 10 left: Artist and Year kept as let go, 312.85 and 61.44 - not 365 and 64 - and Songs, beside
        // no rule dragged, nothing new; the next fit squeezes a little less, so the rule settles within 3 of it
        let left = MacColumns.dragged(narrow, rule: 1, by: -10, leasts: leasts, mosts: mosts)
        #expect(Self.close(left, [160, narrow[1] - 10, narrow[2] + 10, narrow[3]]))
        let narrower = MacColumns.keeping(left, rule: 1, of: Self.albums, into: kept)
        #expect(Self.near(narrower.points, ["artist": narrow[1] - 10, "year": narrow[2] + 10]))
        #expect(abs((narrower.points["year"] ?? 0) - 61.438_485_804) < 0.000_001)
        let b = MacColumns.widths(Self.albums, kept: narrower, total: 589, grow: 0)
        #expect(b[0] == 160 && abs(b[1] - 310.056_706_796) < 0.000_001 && abs(b[2] - 61.169_302_561) < 0.000_001
                && abs(b[3] - 57.773_990_643) < 0.000_001)
        let settled = b[0] + b[1] - (left[0] + left[1])
        #expect(abs(settled) < 3, "the rule settles \(settled) from where it was let go")
        // VoiceOver's step on Artist goes through the same keeping: its right rule, 10 narrower - the same widths kept
        let step = MacColumns.adjusted(narrow, column: 1, by: -MacLook.columnStep, drags: MacColumns.drags(Self.albums),
                                       leasts: leasts, mosts: mosts)
        #expect(MacColumns.rule(adjusting: 1, drags: MacColumns.drags(Self.albums)) == 1)
        #expect(step.map { (now: [Double]) -> Bool in Self.close(now, left) } == true)
        if let step {
            #expect(Self.near(MacColumns.keeping(step, rule: 1, of: Self.albums, into: kept).points, narrower.points))
        }
    }

    @Test func voiceOversAdjustTakesItsRightRuleElseItsLeft() {
        let widths: [Double] = [438, 150, 54, 58]
        let drags = MacColumns.drags(Self.albums)
        let leasts = MacColumns.leasts(Self.albums, grow: 0)
        let mosts = MacColumns.mosts(Self.albums)
        let step = MacLook.columnStep
        #expect(step == 10)
        // the rule it moves: its right where that drags, else its left - none where neither does
        #expect(MacColumns.rule(adjusting: 0, drags: drags) == 0 && MacColumns.rule(adjusting: 3, drags: drags) == 2)
        #expect(MacColumns.rule(adjusting: 0, drags: MacColumns.drags(Self.album)) == nil)
        #expect(MacColumns.rule(adjusting: -1, drags: drags) == nil && MacColumns.rule(adjusting: 9, drags: drags) == nil)
        // Album and Artist by their right rules
        #expect(MacColumns.adjusted(widths, column: 0, by: step, drags: drags, leasts: leasts, mosts: mosts)
                == [448, 140, 54, 58])
        #expect(MacColumns.adjusted(widths, column: 1, by: step, drags: drags, leasts: leasts, mosts: mosts)
                == [438, 160, 44, 58])
        #expect(MacColumns.adjusted(widths, column: 1, by: -step, drags: drags, leasts: leasts, mosts: mosts)
                == [438, 140, 64, 58])
        // Songs, the last, by its left
        #expect(MacColumns.adjusted(widths, column: 3, by: step, drags: drags, leasts: leasts, mosts: mosts)
                == [438, 150, 44, 68])
        // an album's #: no rule of its drags, so no adjust
        let album: [Double] = [46, 400, 70, 66, 44]
        #expect(MacColumns.adjusted(album, column: 0, by: step, drags: MacColumns.drags(Self.album),
                                    leasts: MacColumns.leasts(Self.album, grow: 0),
                                    mosts: MacColumns.mosts(Self.album)) == nil)
        // its Length, by its left rule (its right is the •••'s)
        #expect(MacColumns.adjusted(album, column: 3, by: step, drags: MacColumns.drags(Self.album),
                                    leasts: MacColumns.leasts(Self.album, grow: 0),
                                    mosts: MacColumns.mosts(Self.album)) == [46, 400, 60, 76, 44])
    }

    @Test func everyOtherListKeepsNoFlexibleWidthAndItsLeastTotalIsAsBefore() {
        // (U6c-1's fix round, App Design's 2 of 5 Dec) only a list that scrolls sideways (`holdsName`, Requests') keeps
        // its flexible name's width as it was let go. Every other list's drags and adjusts keep no flexible column's
        // points - so its least is its fixed columns as kept and its leasts, the sum as it was before the fix - and
        // `holdsName` adds the name's width alone, nothing else, (its second fix) only while `scrolling`: not scrolling,
        // it keeps what every other list keeps
        for columns in [Self.albums, Self.album, Self.tags, Self.top, Self.discography] {
            let drags = MacColumns.drags(columns)
            let leasts = MacColumns.leasts(columns, grow: 0)
            let mosts = MacColumns.mosts(columns)
            let name = MacColumns.name(columns)
            for total in [300.0, 700, 1400] {
                let base = MacColumns.widths(columns, kept: MacColumns.Kept(), total: total, grow: 0)
                for rule in drags.indices where drags[rule] {
                    for by in [-300.0, -40, 40, 300] {
                        let moved = MacColumns.dragged(base, rule: rule, by: by, leasts: leasts, mosts: mosts)
                        let kept = MacColumns.keeping(moved, rule: rule, of: columns, into: MacColumns.Kept())
                        let flexible = Set(columns.filter { $0.width == .flexible }.map(\.key))
                        #expect(flexible.isDisjoint(with: kept.points.keys), "\(columns.map(\.key)) \(rule) \(by)")
                        let before = columns.indices.reduce(0.0) { (sum: Double, index: Int) -> Double in
                            sum + (MacColumns.fixed(columns[index], kept: kept)
                                   ?? MacColumns.least(columns, at: index, grow: 0))
                        }
                        #expect(MacColumns.leastTotal(columns, kept: kept, grow: 0) == before,
                                "\(columns.map(\.key)) \(rule) \(by)")
                        var held = MacColumns.keeping(moved, rule: rule, of: columns, into: MacColumns.Kept(),
                                                      holdsName: true, scrolling: true)
                        if let name, [rule, rule + 1].contains(name), columns[name].width == .flexible {
                            #expect(held.points[columns[name].key] == max(moved[name], leasts[name]))
                            held.points[columns[name].key] = nil
                        }
                        #expect(held == kept, "\(columns.map(\.key)) \(rule) \(by)")
                        #expect(MacColumns.keeping(moved, rule: rule, of: columns, into: MacColumns.Kept(),
                                                   holdsName: true) == kept, "\(columns.map(\.key)) \(rule) \(by)")
                    }
                }
            }
        }
    }

    // MARK: answer 4 - the fit

    @Test func withNothingKeptTheFitIsMacTablesAsBefore() {
        for columns in [Self.albums, Self.album, Self.tags, Self.top, Self.discography] {
            for total in [0.0, 120, 300, 589, 659, 660, 1000, 1600] {
                #expect(MacColumns.widths(columns, kept: MacColumns.Kept(), total: total, grow: 12)
                        == MacTable.widths(columns.map(\.width), total: total), "\(columns.map(\.key)) at \(total)")
            }
        }
        // a hidden column alone keeps no width: the rest as MacTable draws them
        let hidden = MacColumns.Kept(hidden: ["year"])
        #expect(!hidden.sized && !hidden.isEmpty)
        let shown = MacColumns.shown(Self.albums, hidden: hidden.hidden).map { Self.albums[$0] }
        #expect(MacColumns.widths(shown, kept: hidden, total: 700, grow: 0) == [492, 150, 58])
    }

    @Test func aNarrowWindowShrinksTheFixedColumnsAndNeverRewritesWhatsKept() {
        let kept = MacColumns.Kept(points: ["artist": 300, "year": 54, "songs": 58], shares: ["album": 1])
        // (check 903) wide enough: Artist as left
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 700, grow: 0) == [288, 300, 54, 58])
        // too narrow for Album's least beside them: the fixed ones give, each by its room above its least, until
        // Album has its 160 - and nothing runs past the edge
        let narrow = MacColumns.widths(Self.albums, kept: kept, total: 400, grow: 0)
        #expect(narrow[0] == 160)
        #expect(abs(narrow.reduce(0, +) - 400) < 0.000_001)
        // Artist (210 above its least) gives 172 * 210 / 242, Year (14) and Songs (18) the rest
        let given: [Double] = [0, 172.0 * 210 / 242, 172.0 * 14 / 242, 172.0 * 18 / 242]
        let wanted: [Double] = [160, 300 - given[1], 54 - given[2], 58 - given[3]]
        #expect(Self.close(narrow, wanted))
        // the name's least at Large rows: its cover's growth on top
        let large = MacColumns.widths(Self.albums, kept: kept, total: 400, grow: MacRowSize.large.coverGrowth)
        #expect(large[0] == 160 + MacRowSize.large.coverGrowth)
        // down to where the fixed ones at their leasts leave Album its 160: 330
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 330, grow: 0) == [160, 90, 40, 40])
        // (its review) narrower still, no squeeze: MacTable's fit, answer 4's "as today" - the fixed ones as kept and
        // running past the edge, Album what's left, never under 0
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 329, grow: 0) == [0, 300, 54, 58])
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 200, grow: 0) == [0, 300, 54, 58])
        let wider = MacColumns.Kept(points: ["artist": 100], shares: ["album": 1])
        #expect(MacColumns.widths(Self.albums, kept: wider, total: 300, grow: 0) == [88, 100, 54, 58])
        // widened again: the widths as left - the fit is pure, and what's kept is never touched by it
        #expect(MacColumns.widths(Self.albums, kept: kept, total: 700, grow: 0) == [288, 300, 54, 58])
        // a kept width past its least or most (a hand-edited value) is drawn within them
        let wild = MacColumns.Kept(points: ["artist": 5000, "year": 1])
        #expect(MacColumns.widths(Self.albums, kept: wild, total: 1000, grow: 0) == [527, 375, 40, 58])
    }

    @Test func theReleaseBoxsNarrowTracksDrawAgainWhereADragLetGoAndGoOnDragging() {
        // (its review) beside the one-column editor the tracks' leasts come to 532 - more than that list ever has
        let narrow = Self.release(note: .flexible)
        let leasts = MacColumns.leasts(narrow, grow: 0)
        let mosts = MacColumns.mosts(narrow)
        #expect(leasts == [44, 160, 40, 120, 48, 120] && leasts.reduce(0, +) == 532)
        #expect(MacColumns.drags(narrow) == [false, true, true, true, false])
        // the review's: nothing kept at 360, MacTable's
        let drawn = MacColumns.widths(narrow, kept: MacColumns.Kept(), total: 360, grow: 0)
        #expect(drawn == [44, 58, 62, 58, 80, 58])
        // Title|Length 10 right, then the fit at the same width: where it let go - not squeezed to [44, 91.2, 40, 68.4,
        // 48, 68.4], the list jumping
        let moved = MacColumns.dragged(drawn, rule: 1, by: 10, leasts: leasts, mosts: mosts)
        #expect(moved == [44, 68, 52, 58, 80, 58])
        let kept = MacColumns.keeping(moved, rule: 1, of: narrow, into: MacColumns.Kept())
        #expect(Self.close(MacColumns.widths(narrow, kept: kept, total: 360, grow: 0), moved))
        // across the width that list has, every rule still dragging after it - squeezed, none of the three would
        for total in [340.0, 360, 420, 480, 531] {
            let before = MacColumns.widths(narrow, kept: MacColumns.Kept(), total: total, grow: 0)
            let dragged = MacColumns.dragged(before, rule: 1, by: 10, leasts: leasts, mosts: mosts)
            let keeps = MacColumns.keeping(dragged, rule: 1, of: narrow, into: MacColumns.Kept())
            let after = MacColumns.widths(narrow, kept: keeps, total: total, grow: 0)
            #expect(Self.close(after, dragged), "\(total)")
            for (rule, by) in [(1, 5.0), (2, -5), (3, 5)] {
                let next = MacColumns.dragged(after, rule: rule, by: by, leasts: leasts, mosts: mosts)
                #expect(abs(next[rule] - after[rule] - by) < 0.000_001, "rule \(rule) at \(total)")
            }
        }
    }

    @Test func theReleaseBoxsWideTracksJustUnderWhereTheySqueeze() {
        // beside the two-column editor: the note 160, fixed - 346 fixed, 280 for Title's and Your File's leasts, and 54
        // that Length and Its Length can give (the note, untitled, never sizes) - so a list with widths kept squeezes
        // from 572 to 626
        let wide = Self.release(note: .fixed(160))
        let leasts = MacColumns.leasts(wide, grow: 0)
        let mosts = MacColumns.mosts(wide)
        #expect(leasts == [44, 160, 40, 120, 48, 160])
        // just under 572: nothing squeezes, and one drag draws again where it let go
        let drawn = MacColumns.widths(wide, kept: MacColumns.Kept(), total: 570, grow: 0)
        #expect(drawn == [44, 112, 62, 112, 80, 160])
        let moved = MacColumns.dragged(drawn, rule: 1, by: 10, leasts: leasts, mosts: mosts)
        #expect(moved == [44, 122, 52, 112, 80, 160])
        let kept = MacColumns.keeping(moved, rule: 1, of: wide, into: MacColumns.Kept())
        #expect(kept.points == ["length": 52])
        #expect(Self.close(MacColumns.widths(wide, kept: kept, total: 570, grow: 0), moved))
        // at 572 the squeeze reaches the leasts: Title and Your File at theirs, Length and Its Length at theirs
        let edge = MacColumns.Kept(points: ["length": 62])
        #expect(MacColumns.widths(wide, kept: edge, total: 572, grow: 0) == [44, 160, 40, 120, 48, 160])
    }

    @Test func flexibleColumnsShareByTheirSharesNoneUnderItsLeast() {
        // Title's share nine times Album's: Album held at its 120, Title the rest
        let kept = MacColumns.Kept(shares: ["title": 1.8, "album": 0.2])
        #expect(MacColumns.widths(Self.top, kept: kept, total: 646, grow: 0) == [46, 480, 120])
        // wide enough for both by their shares
        #expect(Self.close(MacColumns.widths(Self.top, kept: kept, total: 1246, grow: 0), [46, 1080, 120]))
        #expect(Self.close(MacColumns.widths(Self.top, kept: kept, total: 2046, grow: 0), [46, 1800, 200]))
        // a list with no flexible column: the fixed ones as kept, the room left over
        let fixed = [Self.albums[1], Self.albums[2]]
        #expect(MacColumns.widths(fixed, kept: MacColumns.Kept(points: ["artist": 200]), total: 900, grow: 0)
                == [200, 54])
    }

    // MARK: answers 5, 6 and 7 - hiding and the menu

    @Test func everySizeableColumnButTheNameCanHide() {
        #expect(MacColumns.hideable(Self.albums) == [1, 2, 3])
        #expect(MacColumns.hideable(Self.album) == [2, 3], "never #, Title or the •••")
        #expect(MacColumns.hideable(Self.discography) == [1, 2, 3], "never Album or the buttons")
        #expect(MacColumns.hideable(Self.tags) == [3])
        // hidden: off the list; a key that can't hide is drawn whatever was kept
        #expect(MacColumns.shown(Self.albums, hidden: ["year"]) == [0, 1, 3])
        #expect(MacColumns.shown(Self.albums, hidden: ["album"]) == [0, 1, 2, 3])
        #expect(MacColumns.shown(Self.album, hidden: ["number", "more", "plays"]) == [0, 1, 3, 4])
        #expect(MacColumns.shown(Self.albums, hidden: []) == [0, 1, 2, 3])
        // toggled both ways, its kept width untouched
        let kept = MacColumns.Kept(points: ["year": 80])
        let off = MacColumns.toggled(kept, key: "year")
        #expect(off.hidden == ["year"] && off.points == ["year": 80])
        #expect(MacColumns.toggled(off, key: "year") == kept)
    }

    @Test func theMenuIsTheHideableColumnsTickedWhileTheyShow() {
        let words = ["Album", "Artist", "Year", "Songs"]
        let none = MacColumns.menu(Self.albums, words: words, kept: MacColumns.Kept())
        #expect(none.choices.map(\.key) == ["artist", "year", "songs"])
        #expect(none.choices.map(\.words) == ["Artist", "Year", "Songs"])
        #expect(none.choices.allSatisfy { $0.shown } && !none.kept, "nothing to reset")
        let hidden = MacColumns.menu(Self.albums, words: words, kept: MacColumns.Kept(hidden: ["year"]))
        #expect(hidden.choices.map(\.shown) == [true, false, true] && hidden.kept)
        #expect(MacColumns.menu(Self.albums, words: words, kept: MacColumns.Kept(points: ["artist": 200])).kept)
        // as View > Columns draws it (MacMenu.columns): each a tick, then Reset Columns
        let state = MacMenu.State(columns: hidden)
        let (items, reset) = MacMenu.columns(state)
        #expect(items.map(\.words) == ["Artist", "Year", "Songs"] && items.map(\.ticked) == [true, false, true])
        #expect(items.allSatisfy { $0.enabled } && reset.enabled && reset.words == "Reset Columns")
        #expect(reset.command == .resetColumns && reset.shortcut == nil && !reset.ticked)
        // nothing kept: Reset Columns dimmed, the ticks not
        let clean = MacMenu.columns(MacMenu.State(columns: none))
        #expect(clean.columns.allSatisfy { $0.enabled } && !clean.reset.enabled)
        // no list that hides in front, Now Playing over it, or the sign-in: nothing, and all dimmed
        for dim in [MacMenu.State(), MacMenu.State(nowPlaying: true, columns: hidden),
                    MacMenu.State(tabs: false, columns: hidden)] {
            let (columns, reset) = MacMenu.columns(dim)
            #expect(columns.allSatisfy { !$0.enabled } && !reset.enabled && !MacMenu.columnsOpen(dim))
        }
        #expect(MacMenu.columns(MacMenu.State()).columns.isEmpty)
        #expect(MacMenu.Words.columns == "Columns" && MacMenu.Words.resetColumns == "Reset Columns")
    }

    // MARK: check 907 - Playlists beside the panel

    @Test func playlistsDropWhoseAndChangedAtTheirKeptWidths() {
        typealias P = MacAlbumFacts.PlaylistColumn
        let all = P.allCases
        let dropped: [P] = [.playlist, .songs, .length, .onDevice]
        // nothing kept: as before - all six while Playlist keeps its 160 beside 478, else Whose and Changed go
        #expect(MacAlbumFacts.playlistColumns(width: 638) == all)
        #expect(MacAlbumFacts.playlistColumns(width: 637) == dropped)
        #expect(MacAlbumFacts.fixedWidth(all) == 478)
        // Whose widened to 200: counted at 200, so the two go sooner - and come back as the list widens
        let whose = MacColumns.Kept(points: ["whose": 200])
        #expect(MacAlbumFacts.fixedWidth(all, kept: whose) == 568)
        #expect(MacAlbumFacts.playlistColumns(width: 700, kept: whose) == dropped)
        #expect(MacAlbumFacts.playlistColumns(width: 728, kept: whose) == all)
        #expect(MacAlbumFacts.playlistColumns(width: 727, size: .small, kept: whose) == dropped)
        // at a bigger row size, Playlist's own least grows as before
        let large = MacAlbumFacts.playlistLeast(.large)
        #expect(MacAlbumFacts.playlistColumns(width: 568 + large, size: .large, kept: whose) == all)
        #expect(MacAlbumFacts.playlistColumns(width: 567 + large, size: .large, kept: whose) == dropped)
        // a kept width past its most counts at its most, as it's drawn (Whose's 275)
        #expect(MacAlbumFacts.fixedWidth([.whose], kept: MacColumns.Kept(points: ["whose": 1000])) == 275)
        // a hidden column is never drawn, nor counted: Changed hidden leaves room for Whose
        let changed = MacColumns.Kept(hidden: ["changed"])
        #expect(MacAlbumFacts.playlistColumns(width: 600, kept: changed) == [.playlist, .songs, .length, .whose, .onDevice])
        #expect(MacAlbumFacts.playlistColumns(width: 527, kept: changed) == dropped)
        // the name never hides
        #expect(MacAlbumFacts.playlistColumns(width: 900, kept: MacColumns.Kept(hidden: ["playlist"])) == all)
        #expect(MacColumns.hideable(all.map(MacAlbumFacts.playlistRule)) == [1, 2, 3, 4, 5])
    }

    // MARK: answer 5 - what's kept

    @Test func thePrefsReadBackAndAnOldEmptyOrBrokenValueReadsAsNothingKept() {
        let lists = ["albums": MacColumns.Kept(points: ["artist": 200], shares: ["album": 1], hidden: ["year"]),
                     "artists": MacColumns.Kept(points: ["plays": 90]),
                     "playlists": MacColumns.Kept()]
        let saved = MacColumns.Prefs.saved(lists)
        #expect(MacColumns.Prefs.lists(saved: saved) == lists.filter { !$0.value.isEmpty }, "an empty list isn't kept")
        #expect(MacColumns.Prefs.saved(lists) == saved, "the same lists save the same")
        #expect(saved.contains("\"version\":1"))
        #expect(MacColumns.Prefs.storageKey == "deadwax-mac-columns")
        // nothing saved, empty, not JSON, JSON of another shape, another version: nothing kept
        for bad in [nil, "", "{", "[1,2]", "{\"lists\":{}}", "{\"version\":2,\"lists\":{\"albums\":{\"points\":{\"a\":1}}}}",
                    "{\"version\":1,\"lists\":3}"] as [String?] {
            #expect(MacColumns.Prefs.lists(saved: bad).isEmpty, "\(bad ?? "nil")")
        }
        // a width that isn't a positive number is dropped, the rest kept
        let odd = "{\"version\":1,\"lists\":{\"albums\":{\"points\":{\"artist\":-5,\"year\":0,\"songs\":70},"
            + "\"shares\":{\"album\":-1},\"hidden\":[\"year\"]}}}"
        #expect(MacColumns.Prefs.lists(saved: odd) == ["albums": MacColumns.Kept(points: ["songs": 70], hidden: ["year"])])
        // a list with nothing left once read is no list
        #expect(MacColumns.Prefs.lists(saved: "{\"version\":1,\"lists\":{\"albums\":{\"points\":{\"a\":-1}}}}").isEmpty)
        // missing parts read as none
        #expect(MacColumns.Prefs.lists(saved: "{\"version\":1,\"lists\":{\"albums\":{\"hidden\":[\"year\"]}}}")
                == ["albums": MacColumns.Kept(hidden: ["year"])])
    }

    // MARK: (C1) columns hidden until ticked - notes/ios.md "More columns to tick (C1)"

    /// Albums with C1's columns, as MacAlbumsPage declares them (test_ios_mac_columns.py holds the page to these): the
    /// shipped four, and Genre, Length, (Albums' Format, Quality and Size) Format, Quality, Size, Plays, Last Played and
    /// Added starting hidden.
    static let albumsC1 = [Column(key: "album", title: "Album", width: .flexible, control: false),
                           Column(key: "artist", title: "Artist", width: .fixed(150), control: false),
                           Column(key: "year", title: "Year", width: .fixed(54), control: false),
                           Column(key: "genre", title: "Genre", width: .fixed(110), control: false, startsHidden: true),
                           Column(key: "songs", title: "Songs", width: .fixed(58), control: false),
                           Column(key: "length", title: "Length", width: .fixed(66), control: false, startsHidden: true),
                           Column(key: "format", title: "Format", width: .fixed(64), control: false, startsHidden: true),
                           Column(key: "quality", title: "Quality", width: .fixed(80), control: false, startsHidden: true),
                           Column(key: "size", title: "Size", width: .fixed(66), control: false, startsHidden: true),
                           Column(key: "plays", title: "Plays", width: .fixed(70), control: false, startsHidden: true),
                           Column(key: "lastPlayed", title: "Last played", width: .fixed(124), control: false,
                                  startsHidden: true),
                           Column(key: "added", title: "Added", width: .fixed(100), control: false, startsHidden: true)]
    /// (Albums' Format, Quality and Size) Albums as a deadwax before 3.0.7 has it drawn: the files' three left out, as
    /// MacAlbumsPage's offered columns leave them - C1's nine.
    static let albumsBefore = albumsC1.filter { !AlbumFilesWords.keys.contains($0.key) }
    /// An album's songs (MacAlbumPage): #, Title, Artist, Year, Plays, Length, Format, Quality, Size, the •••.
    static let albumC1 = [Column(key: "number", title: "#", width: .fixed(46), control: false),
                          Column(key: "title", title: "Title", width: .flexible, control: false),
                          Column(key: "artist", title: "Artist", width: .fixed(150), control: false, startsHidden: true),
                          Column(key: "year", title: "Year", width: .fixed(54), control: false, startsHidden: true),
                          Column(key: "plays", title: "Plays", width: .fixed(70), control: false),
                          Column(key: "length", title: "Length", width: .fixed(66), control: false),
                          Column(key: "format", title: "Format", width: .fixed(64), control: false, startsHidden: true),
                          Column(key: "quality", title: "Quality", width: .fixed(80), control: false, startsHidden: true),
                          Column(key: "size", title: "Size", width: .fixed(66), control: false, startsHidden: true),
                          Column(key: "more", title: "", width: .fixed(44), control: true)]
    /// A playlist's songs (MacPlaylistPage): #, Title, Artist, Album, Year, Length, Format, Quality, Size.
    static let playlistC1 = [Column(key: "number", title: "#", width: .fixed(46), control: false),
                             Column(key: "title", title: "Title", width: .flexible, control: false),
                             Column(key: "artist", title: "Artist", width: .fixed(150), control: false, startsHidden: true),
                             Column(key: "album", title: "Album", width: .fixed(190), control: false),
                             Column(key: "year", title: "Year", width: .fixed(54), control: false, startsHidden: true),
                             Column(key: "length", title: "Length", width: .fixed(66), control: false),
                             Column(key: "format", title: "Format", width: .fixed(64), control: false, startsHidden: true),
                             Column(key: "quality", title: "Quality", width: .fixed(80), control: false,
                                    startsHidden: true),
                             Column(key: "size", title: "Size", width: .fixed(66), control: false, startsHidden: true)]

    /// MacColumnHeader's fit, for a list that offers hiding: the columns shown - those ticked once ticked, given up from
    /// the right past the leasts - and their widths. Keys, so a failure says which.
    static func fit(_ columns: [Column], kept: MacColumns.Kept, total: Double, grow: Double = 0)
        -> (keys: [String], widths: [Double]) {
        let ticked = MacColumns.shown(columns, hidden: kept.hidden, ticked: kept.ticked)
        let shown = MacColumns.given(columns, shown: ticked, total: total, grow: grow)
        let drawn = shown.map { columns[$0] }
        return (drawn.map(\.key), MacColumns.widths(drawn, kept: kept, total: total, grow: grow))
    }

    @Test func nothingTickedIsAsShipped() {
        for (columns, shipped) in [(Self.albumsC1, ["album", "artist", "year", "songs"]),
                                   (Self.albumC1, ["number", "title", "plays", "length", "more"]),
                                   (Self.playlistC1, ["number", "title", "album", "length"])] {
            #expect(MacColumns.shown(columns, hidden: [], ticked: []).map { columns[$0].key } == shipped)
            // a key a column that starts hidden can't be given by a page that passes no `ticked` (Search, Playlists)
            #expect(MacColumns.shown(columns, hidden: []).map { columns[$0].key } == shipped)
        }
        // every new column can hide, and only a hideable one starts hidden on these lists
        for columns in [Self.albumsC1, Self.albumC1, Self.playlistC1] {
            let hideable = Set(MacColumns.hideable(columns))
            #expect(columns.indices.filter { columns[$0].startsHidden }.allSatisfy { hideable.contains($0) })
        }
        #expect(MacColumns.Kept().ticked.isEmpty && MacColumns.Kept().isEmpty)
    }

    /// The ruling's pin: a Mac that ticks nothing saves the very string it saved before C1, byte for byte - and an old
    /// value with a hidden shipped column reads that column hidden and every new one hidden, its widths as kept.
    @Test func aValueFromBeforeC1ReadsAsItWasWithEveryNewColumnHidden() throws {
        let before = #"{"lists":{"albums":{"hidden":["year"],"points":{"artist":180},"shares":{"album":1}}},"version":1}"#
        let lists = MacColumns.Prefs.lists(saved: before)
        let kept = try #require(lists["albums"])
        #expect(kept == MacColumns.Kept(points: ["artist": 180], shares: ["album": 1], hidden: ["year"]))
        #expect(kept.ticked.isEmpty)
        #expect(MacColumns.Prefs.saved(lists) == before, "saved again, the very string")
        let fit = Self.fit(Self.albumsC1, kept: kept, total: 1060)
        #expect(fit.keys == ["album", "artist", "songs"], "Year hidden, every new column hidden")
        #expect(fit.widths == [1060 - 180 - 58, 180, 58], "Artist as wide as it was kept")
        // the menu: every column that hides, in the header's order, the new ones unticked, Year unticked
        let menu = MacColumns.menu(Self.albumsC1, words: Self.albumsC1.map(\.key), kept: kept)
        #expect(menu.choices.map(\.key) == ["artist", "year", "genre", "songs", "length", "format", "quality", "size",
                                            "plays", "lastPlayed", "added"])
        #expect(menu.choices.map(\.shown) == [true, false, false, true, false, false, false, false, false, false, false])
        // an album's and a playlist's songs the same, and a value with nothing of theirs
        for (list, columns) in [("album", Self.albumC1), ("playlist", Self.playlistC1)] {
            let old = #"{"lists":{"\#(list)":{"hidden":["length"],"points":{},"shares":{}}},"version":1}"#
            let read = try #require(MacColumns.Prefs.lists(saved: old)[list])
            #expect(MacColumns.Prefs.saved([list: read]) == old)
            #expect(Self.fit(columns, kept: read, total: 1000).keys.allSatisfy { key in
                !["artist", "year", "format", "quality", "size", "length"].contains(key)
            })
        }
    }

    @Test func tickingWritesTickedAndNothingElse() throws {
        let before = #"{"lists":{"albums":{"hidden":["year"],"points":{"artist":180},"shares":{"album":1}}},"version":1}"#
        let kept = try #require(MacColumns.Prefs.lists(saved: before)["albums"])
        let genre = MacColumns.toggled(kept, key: "genre", of: Self.albumsC1)
        #expect(genre.ticked == ["genre"] && genre.hidden == kept.hidden && genre.points == kept.points
                && genre.shares == kept.shares)
        let after = #"{"lists":{"albums":{"hidden":["year"],"points":{"artist":180},"shares":{"album":1},"ticked":["genre"]}},"version":1}"#
        #expect(MacColumns.Prefs.saved(["albums": genre]) == after)
        #expect(MacColumns.Prefs.lists(saved: after) == ["albums": genre], "read back as it was written")
        // Genre between Year's place and Songs; unticked, the very string before
        #expect(Self.fit(Self.albumsC1, kept: genre, total: 1060).keys == ["album", "artist", "genre", "songs"])
        #expect(MacColumns.menu(Self.albumsC1, words: Self.albumsC1.map(\.key), kept: genre).choices
                    .first { $0.key == "genre" }?.shown == true)
        let back = MacColumns.toggled(genre, key: "genre", of: Self.albumsC1)
        #expect(MacColumns.Prefs.saved(["albums": back]) == before)
        // a shipped column still toggles `hidden`, ticked untouched
        let year = MacColumns.toggled(genre, key: "year", of: Self.albumsC1)
        #expect(year.hidden.isEmpty && year.ticked == ["genre"])
        // a list whose only kept thing is a tick is kept, and Reset Columns is offered for it
        let only = MacColumns.toggled(MacColumns.Kept(), key: "size", of: Self.albumC1)
        #expect(!only.isEmpty && !only.sized)
        #expect(MacColumns.Prefs.saved(["album": only]) == #"{"lists":{"album":{"hidden":[],"points":{},"shares":{},"ticked":["size"]}},"version":1}"#)
        #expect(MacColumns.menu(Self.albumC1, words: Self.albumC1.map(\.key), kept: only).kept)
    }

    /// The ruling's pin: Reset Columns (MacColumnStore.reset keeps `Kept()`) empties `ticked` - every new column hidden
    /// again, the widths back, and nothing left to reset.
    @Test func resetColumnsHidesTheTickedOnesAgain() {
        var kept = MacColumns.Kept(points: ["artist": 200], hidden: ["year"], ticked: ["genre", "added"])
        #expect(Self.fit(Self.albumsC1, kept: kept, total: 1060).keys == ["album", "artist", "genre", "songs", "added"])
        kept = MacColumns.Kept()
        #expect(kept.ticked.isEmpty && kept.isEmpty)
        #expect(Self.fit(Self.albumsC1, kept: kept, total: 1060).keys == ["album", "artist", "year", "songs"])
        #expect(!MacColumns.menu(Self.albumsC1, words: Self.albumsC1.map(\.key), kept: kept).kept, "dimmed")
        #expect(MacColumns.Prefs.saved(["albums": kept]) == #"{"lists":{},"version":1}"#)
    }

    @Test func aKeyInTheWrongSetChangesNothing() {
        // a new key in `hidden`, an old one in `ticked` - by hand: each set is read for its own kind alone
        let odd = MacColumns.Kept(hidden: ["genre", "added"], ticked: ["year", "songs", "album"])
        #expect(Self.fit(Self.albumsC1, kept: odd, total: 1060).keys == ["album", "artist", "year", "songs"])
        let menu = MacColumns.menu(Self.albumsC1, words: Self.albumsC1.map(\.key), kept: odd)
        #expect(menu.choices.map(\.shown) == [true, true, false, true, false, false, false, false, false, false, false])
        // a ticked key with no column (one a later build or server offers - Format on a deadwax before 3.0.7) is kept,
        // drawn nowhere and in neither menu
        let later = MacColumns.Kept(ticked: ["format"])
        #expect(Self.fit(Self.albumsBefore, kept: later, total: 1060).keys == ["album", "artist", "year", "songs"])
        #expect(!MacColumns.menu(Self.albumsBefore, words: Self.albumsBefore.map(\.key), kept: later).choices
                    .contains { $0.key == "format" })
        #expect(MacColumns.Prefs.lists(saved: MacColumns.Prefs.saved(["albums": later])) == ["albums": later])
        // and the widths of a list with nothing new shown are MacTable's, a stray tick or none
        #expect(Self.fit(Self.albumsBefore, kept: later, total: 500).widths == MacTable.widths(
            [.flexible, .fixed(150), .fixed(54), .fixed(58)], total: 500))
        // back on a server that offers it: drawn in its place - after Songs, Length unticked - as it was left
        #expect(Self.fit(Self.albumsC1, kept: later, total: 1060).keys == ["album", "artist", "year", "songs", "format"])
    }

    /// Every new column ticked, at the pages a Mac draws (MacFrame, MacFrameSizes, DesktopFrame): a 1280 window's 1060;
    /// beside the side panel as a column at least 659 - a column only while the page keeps 660 less the panel's
    /// hairline, and a drawer lies over the page, narrowing nothing; the smallest window's 660 with the sidebar at 220,
    /// and its narrowest, 600, with the sidebar dragged to 280 - the album page's box 44 less.
    @Test func narrowWindowsSqueezeThenGiveUpTheTickedOnesFromTheRight() {
        let all = MacColumns.Kept(ticked: ["genre", "length", "plays", "lastPlayed", "added", "artist", "year", "format",
                                           "quality", "size"])
        // unsqueezed, the name at its least: 892, 800, 876; at their leasts: 612.4, 590, 618
        func needs(_ columns: [Column]) -> Double {
            columns.reduce(0.0) { (sum: Double, column: Column) -> Double in
                if case .fixed(let points) = column.width { return sum + points }
                return sum + 160
            }
        }
        func gone(_ columns: [Column], total: Double, grow: Double = 0) -> Set<String> {
            Set(columns.map(\.key)).subtracting(Self.fit(columns, kept: all, total: total, grow: grow).keys)
        }
        #expect(needs(Self.albumsBefore) == 892 && needs(Self.albumC1) == 800 && needs(Self.playlistC1) == 876)
        #expect(abs(MacColumns.leasts(Self.albumsBefore, grow: 0).reduce(0, +) - 612.4) < 0.000_001)
        #expect(abs(MacColumns.leasts(Self.albumC1, grow: 0).reduce(0, +) - 590) < 0.000_001)
        #expect(abs(MacColumns.leasts(Self.playlistC1, grow: 0).reduce(0, +) - 618) < 0.000_001)
        // (wide, beside the panel, the narrowest page; what the narrowest gives up at Small, at Medium and Large)
        for (columns, wide, panel, narrowest, small, bigger) in [
            (Self.albumsBefore, 1060.0, 659.0, 600.0, ["added"], ["added"]),
            (Self.albumC1, 1016.0, 615.0, 556.0, ["size"], ["size", "quality"]),
            (Self.playlistC1, 1060.0, 659.0, 600.0, ["size"], ["size"]),
        ] {
            // wide: all, at full width, the name what's left
            let full = Self.fit(columns, kept: all, total: wide)
            #expect(full.keys == columns.map(\.key))
            #expect(full.widths == MacTable.widths(columns.map(\.width), total: wide))
            // the smallest window (the sidebar at 220), and beside the panel as a column: all, squeezed, the name at
            // its least, nothing past the edge - at every row size
            for total in [wide - 400, panel] {
                let squeezed = Self.fit(columns, kept: all, total: total)
                #expect(squeezed.keys == columns.map(\.key))
                #expect(abs(squeezed.widths.reduce(0, +) - total) < 0.000_001)
                #expect(abs(squeezed.widths[MacColumns.name(columns) ?? 0] - 160) < 0.000_001)
                #expect(gone(columns, total: total, grow: 8).isEmpty && gone(columns, total: total, grow: 20).isEmpty)
            }
            // the narrowest page: the last ticked ones given up, right to left - still ticked
            #expect(gone(columns, total: narrowest) == Set(small), "\(small)")
            #expect(gone(columns, total: narrowest, grow: 8) == Set(bigger) && gone(columns, total: narrowest, grow: 20)
                        == Set(bigger), "\(bigger)")
            #expect(Self.fit(columns, kept: all, total: narrowest).widths.reduce(0, +) <= narrowest + 0.000_001)
            #expect(MacColumns.menu(columns, words: columns.map(\.key), kept: all).choices.allSatisfy { $0.shown })
        }
        // as arithmetic only - no Mac draws these pages (589 is the web's beside its 470 panel): the album's box at 545
        // and a playlist at 589, at Large, give up Size then Quality
        #expect(gone(Self.albumC1, total: 545, grow: 20) == ["size", "quality"])
        #expect(gone(Self.playlistC1, total: 589, grow: 20) == ["size", "quality"])
        // never a shipped column, the name or the •••: past every new one, the rest as before - running past the edge
        // (arithmetic: no Mac page is 300)
        let tiny = Self.fit(Self.albumC1, kept: all, total: 300)
        #expect(tiny.keys == ["number", "title", "plays", "length", "more"])
        #expect(tiny.widths == MacTable.widths(tiny.keys.map { key in Self.albumC1.first { $0.key == key }!.width },
                                               total: 300))
        // (Albums' Format, Quality and Size) Albums with all twelve: 1102 unsqueezed, its leasts 740.4 (748.4 at Medium,
        // 760.4 at Large) - so at 1060 all squeezed; at 660 and beside the panel Added and Last Played given up; at 600
        // Plays too - at every Row Size, the files' three never
        #expect(needs(Self.albumsC1) == 1102)
        for (grow, least) in [(0.0, 740.4), (8, 748.4), (20, 760.4)] {
            #expect(abs(MacColumns.leasts(Self.albumsC1, grow: grow).reduce(0, +) - least) < 0.000_001)
            #expect(gone(Self.albumsC1, total: least, grow: grow).isEmpty)
            #expect(gone(Self.albumsC1, total: least - 0.1, grow: grow) == ["added"], "the first given up")
            let wide = Self.fit(Self.albumsC1, kept: all, total: 1060, grow: grow)
            #expect(wide.keys == Self.albumsC1.map(\.key) && abs(wide.widths.reduce(0, +) - 1060) < 0.000_001)
            #expect(abs(wide.widths[0] - (160 + grow)) < 0.000_001, "the name at its least")
            for total in [660.0, 659] {
                #expect(gone(Self.albumsC1, total: total, grow: grow) == ["added", "lastPlayed"], "\(total) \(grow)")
                #expect(abs(Self.fit(Self.albumsC1, kept: all, total: total, grow: grow).widths.reduce(0, +) - total)
                        < 0.000_001)
            }
            #expect(gone(Self.albumsC1, total: 600, grow: grow) == ["added", "lastPlayed", "plays"], "\(grow)")
            #expect(Self.fit(Self.albumsC1, kept: all, total: 600, grow: grow).widths.reduce(0, +) <= 600 + 0.000_001)
        }
        // what's left at 660, 659 and 600: 606 and 564 at Small (614 and 572, 626 and 584)
        #expect(abs(MacColumns.leasts(Self.albumsC1.filter { !["added", "lastPlayed"].contains($0.key) }, grow: 0)
                        .reduce(0, +) - 606) < 0.000_001)
        // the three alone ticked: none given up at the narrowest page, all at full width beside the panel
        let files = MacColumns.Kept(ticked: ["format", "quality", "size"])
        #expect(Self.fit(Self.albumsC1, kept: files, total: 600, grow: 20).keys
                == ["album", "artist", "year", "songs", "format", "quality", "size"])
        #expect(Self.fit(Self.albumsC1, kept: files, total: 659).widths == [659 - 472, 150, 54, 58, 64, 80, 66])
        // given up from the right: Added first (506.4 over 480), then Last Played (446.4 over 440) - Plays stays
        // (arithmetic: three ticked, at pages narrower than any a Mac draws)
        let three = MacColumns.Kept(ticked: ["plays", "lastPlayed", "added"])
        #expect(Self.fit(Self.albumsC1, kept: three, total: 480).keys
                == ["album", "artist", "year", "songs", "plays", "lastPlayed"])
        #expect(Self.fit(Self.albumsC1, kept: three, total: 440).keys == ["album", "artist", "year", "songs", "plays"])
    }

    /// The ruling's pin: a list with nothing ticked lays out exactly as it did before C1, at every width - the columns
    /// shown and their widths, nothing kept, a column hidden, a width kept - at each row size.
    @Test func aListWithNothingTickedLaysOutAsBeforeAtEveryWidth() {
        // a playlist's songs as shipped: #, Title, Album, Length
        let playlist = [Self.playlistC1[0], Self.playlistC1[1], Self.playlistC1[3], Self.playlistC1[5]]
        let kepts = [MacColumns.Kept(), MacColumns.Kept(hidden: ["year", "plays", "album"]),
                     MacColumns.Kept(points: ["artist": 180, "length": 90], shares: ["album": 1, "title": 1])]
        var checked = 0
        var wrong: [String] = []
        for (now, before) in [(Self.albumsC1, Self.albums), (Self.albumC1, Self.album), (Self.playlistC1, playlist)] {
            for kept in kepts {
                for grow in [0.0, 8, 20] {
                    for width in stride(from: 0.0, through: 1400, by: 1) {
                        let fit = Self.fit(now, kept: kept, total: width, grow: grow)
                        // as U5a drew it: the shipped columns, hidden by `hidden`, at MacColumns.widths - MacTable's
                        // with no width kept
                        let old = MacColumns.shown(before, hidden: kept.hidden).map { before[$0] }
                        let widths = kept.sized ? MacColumns.widths(old, kept: kept, total: width, grow: grow)
                            : MacTable.widths(old.map(\.width), total: width)
                        if fit.keys != old.map(\.key) || fit.widths != widths { wrong.append("\(width) \(grow)") }
                        checked += 1
                    }
                }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(checked == 3 * 3 * 3 * 1401)
    }

    // MARK: answers 9, 11 and 19 - the order's words and arrow

    @Test func theOrdersWordsAreTheFourPairsAndTheArrowIsMacOSs() {
        // (U5c) answer 9's four kinds, listed: Kind has U1's length and U3's grouped beside them now (MacListOrdersTests)
        let four: [MacColumns.Kind] = [.text, .count, .size, .date]
        let words = four.flatMap { (kind: MacColumns.Kind) -> [String] in
            [MacColumns.words(kind, .ascending), MacColumns.words(kind, .descending)]
        }
        #expect(words == ["A to Z", "Z to A", "Fewest First", "Most First", "Smallest First", "Largest First",
                          "Oldest First", "Newest First"])
        // up for ascending (A to Z, Oldest First, Fewest First, Smallest First), down for descending
        #expect(MacColumns.pointsUp(.ascending) && !MacColumns.pointsUp(.descending))
        // VoiceOver's value: "sorted, most first"
        #expect(MacColumns.said(.count, .descending) == "sorted, most first")
        #expect(MacColumns.said(.text, .ascending) == "sorted, a to z")
        #expect(MacColumns.said(.date, .descending) == "sorted, newest first")
        #expect(MacColumns.Sorted(key: "year", direction: .descending)
                == MacColumns.Sorted(key: "year", direction: .descending))
    }

    @Test func aSortReordersTheSameRowsAndANewAnswerDoesnt() {
        #expect(MacColumns.reordered(["a", "b", "c"], ["c", "a", "b"]))
        #expect(!MacColumns.reordered(["a", "b", "c"], ["a", "b", "c"]), "nothing moved")
        #expect(!MacColumns.reordered(["a", "b", "c"], ["a", "b", "d"]), "a new answer")
        #expect(!MacColumns.reordered(["a", "b", "c"], ["b", "a"]), "a row gone")
        #expect(!MacColumns.reordered(nil, ["b", "a"]), "no header clicked")
    }
}
