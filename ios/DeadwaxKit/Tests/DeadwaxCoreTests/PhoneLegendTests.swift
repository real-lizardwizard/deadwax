import Foundation
import Testing
@testable import DeadwaxCore

/// (Info sorted's review, 2 Dec - notes/ios.md "Info, sorted (2 Dec)") A phone group's heading placed by its baseline on
/// the line the app draws it on (PhoneLegend): the rows start where the drawings put them - iInfoSorted.dc.html's 40
/// under the ways on and 52 between Info's groups, `.dw.ph .group`'s 28 for every other group - and the heading's words
/// where the drawings' are, whatever the line. The views' wiring (PhoneGroup, InfoGroups, PhoneLegend.legendPlace) is
/// tests/test_ios_info_sorted.py's, which also ties `held` and `own` here to Typeface's line and the bundled face.
@Suite struct PhoneLegendTests {
    /// A line of words as the app draws it (Typeface.wordsLine): held from iOS 26 at 1.35 of its size, its baseline one
    /// em under its top; before, M PLUS 1's own line, 1.448 of its size, its baseline at the ascender, 1.16.
    static func held(_ size: Double) -> (line: Double, baseline: Double) { (size * 1.35, size) }
    static func own(_ size: Double) -> (line: Double, baseline: Double) { (size * 1.448, size * 1.16) }

    /// The group's rows' top under whatever is above the group, as the views stack it: the stack's room (the drawing's
    /// margin-top less the heading's `above`), the heading's line as drawn, then the gap.
    static func rows(room: Double, place: PhoneLegend.Place, line: Double) -> Double {
        (room - place.above) + line + place.gap
    }

    /// The drawing's heading baseline under whatever is above the group: the room, up the legend's lift, down to its
    /// 16-tall line box's centre and M PLUS 1's baseline 0.436 em under that.
    static func drawnBaseline(room: Double, lift: Double, size: Double) -> Double {
        room - lift + 16 / 2 + 0.436 * size
    }

    static func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    @Test func infosRowsAre40And52UnderWhatIsAboveOnTheHeldLine() {
        let line = Self.held(16)
        let place = PhoneLegend.place(size: 16, lift: PhoneLook.infoLegendLift, line: line.line, baseline: line.baseline)
        #expect(Self.near(Self.rows(room: PhoneLook.infoFirstAbove, place: place, line: line.line), 40))
        #expect(Self.near(Self.rows(room: PhoneLook.infoGroupAbove, place: place, line: line.line), 52))
        //? and the heading's baseline the drawing's, 25.976 under the ways on
        #expect(Self.near((PhoneLook.infoFirstAbove - place.above) + line.baseline,
                          Self.drawnBaseline(room: 40, lift: 29, size: 16)))
        #expect(Self.near(Self.drawnBaseline(room: 40, lift: 29, size: 16), 25.976))
    }

    @Test func aGroupsRowsAre28UnderWhatIsAboveOnTheHeldLine() {
        let line = Self.held(13)
        let place = PhoneLegend.place(size: 13, lift: PhoneLook.legendLift, line: line.line, baseline: line.baseline)
        #expect(Self.near(Self.rows(room: PhoneLook.groupAbove, place: place, line: line.line), 28))
        #expect(Self.near((PhoneLook.groupAbove - place.above) + line.baseline,
                          Self.drawnBaseline(room: 28, lift: 23, size: 13)))
    }

    @Test func beforeIOS26TheFacesOwnLinePlacesThemTheSame() {
        for (size, lift, room) in [(16.0, PhoneLook.infoLegendLift, PhoneLook.infoFirstAbove),
                                   (16.0, PhoneLook.infoLegendLift, PhoneLook.infoGroupAbove),
                                   (13.0, PhoneLook.legendLift, PhoneLook.groupAbove)] {
            let line = Self.own(size)
            let place = PhoneLegend.place(size: size, lift: lift, line: line.line, baseline: line.baseline)
            #expect(Self.near(Self.rows(room: room, place: place, line: line.line), room))
            #expect(Self.near((room - place.above) + line.baseline, Self.drawnBaseline(room: room, lift: lift, size: size)))
        }
    }

    @Test func aHeadingTakenAs16TallSetTheRowsLower() {
        //? what the review found: the heading taken as the legend's 16 (above its lift, its gap the lift less 16) while
        //? the held line is 21.6 at Info's 16 and 17.55 at the groups' 13
        let info = PhoneLegend.Place(above: PhoneLook.infoLegendLift, gap: PhoneLook.infoLegendLift - PhoneLook.legendLine)
        #expect(Self.near(Self.rows(room: 40, place: info, line: Self.held(16).line), 45.6))
        #expect(Self.near(Self.rows(room: 52, place: info, line: Self.held(16).line), 57.6))
        let quiet = PhoneLegend.Place(above: PhoneLook.legendLift, gap: PhoneLook.legendLift - PhoneLook.legendLine)
        #expect(Self.near(Self.rows(room: 28, place: quiet, line: Self.held(13).line), 29.55))
        //? and placed by the held line, they aren't
        let placed = PhoneLegend.place(size: 16, lift: 29, line: Self.held(16).line, baseline: Self.held(16).baseline)
        #expect(placed != info && placed.gap < info.gap)
    }
}
