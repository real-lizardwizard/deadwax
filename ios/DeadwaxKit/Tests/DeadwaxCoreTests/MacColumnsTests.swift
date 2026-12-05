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
