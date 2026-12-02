import SwiftUI

/// The new look's corners on both devices (the Mac and iPhone redesign, slice R1b - notes/ios.md "The redesign, slice
/// R1b: the shared look, and the phone's pieces"; R1's MacCorners, moved here for both). James, 24 Nov: "Rounded on Mac
/// only"; 25 Nov: "keep the phone square as well"; 1 Dec: "Yes, square covers", then "Yes, square them" - the Mac is
/// square too, its covers, buttons and boxes (notes/ios.md "The Mac is square (1 Dec)"). So every corner below is 0 on
/// both devices now; each stays named, and each device's, so one kind can come back on one device without moving the
/// others:
///
/// - `button`: buttons, fields, wells, a segmented control, a strip's button (the joined buttons of the toolbar and the
///   player bar), a sidebar row, a selected row - .btn's on the Mac.
/// - `box`: a group box, a box, a card, a folder tab's top, a toggle - .group's on the Mac.
/// - `chip`: chips, a count, the checkbox - .chip's on the Mac.
/// - `cover`: every album, playlist and song cover - a hero, a tile, a row's, the queue's and Info's, Edit's - with its
///   placeholder and its 1 point edge - .cover's on the Mac. Never the chip's, though both are 0: a cover is no chip,
///   and a change to chips must not move covers. An artist's or a person's picture is no cover - it stays round
///   (`Circle()`, ArtistPicture's and Avatar's).
/// - `meter` and `meterFill`: a download's bar (DWMeter, slice R8), its track and the fill inside it - .meter's and
///   its `i`'s on the Mac.
///
/// On the Mac each is dw.css's rule's radius (every one 0 since 1 Dec); on the phone each is Corners' (every one 0 since
/// 15 Nov's "Actual corners"), as dw.css's last block draws the phone (`.dw.ph .btn, .dw.ph .seg, ... { border-radius:
/// 0; }`). tests/test_ios_mac_look.py holds the Mac's to dw.css; tests/test_ios_phone_look.py and test_ios_palette.py the
/// phone's to Corners'. Nothing else in App/Look, App/Mac or App/Phone writes a radius. Round stays round, on purpose:
/// `roundShape` is the switch's (.sw's 14 on its 28 - no corner at all); the transport keys (MacKeys), the dot under a
/// lit toggle (DWToggleStyle) and artists' and people's pictures are circles of their own, and the find glyph is the
/// system's magnifying glass.
enum DWCorners {
    /// The Mac's: dw.css's radii - square, every one, since 1 Dec.
    enum Mac {
        static let button: CGFloat = 0              // dw: .btn border-radius
        static let box: CGFloat = 0                 // dw: .group border-radius
        static let chip: CGFloat = 0                // dw: .chip border-radius
        static let cover: CGFloat = 0               // dw: .cover border-radius
        static let meter: CGFloat = 0               // dw: .meter border-radius
        static let meterFill: CGFloat = 0           // dw: .meter > i border-radius
    }

    /// The phone's: Corners', square.
    enum Phone {
        static let button: CGFloat = Corners.control    // dw.ph: .btn border-radius
        static let box: CGFloat = Corners.card          // dw.ph: .group border-radius
        static let chip: CGFloat = Corners.control      // dw.ph: .chip border-radius
        static let cover: CGFloat = Corners.art         // dw.ph: .cover border-radius
        static let meter: CGFloat = Corners.track       // dw.ph: .meter border-radius
        static let meterFill: CGFloat = Corners.fill    // dw.ph: .meter > i border-radius
    }

    /// This device's.
    static var button: CGFloat { Platform.mac ? Mac.button : Phone.button }
    static var box: CGFloat { Platform.mac ? Mac.box : Phone.box }
    static var chip: CGFloat { Platform.mac ? Mac.chip : Phone.chip }
    static var cover: CGFloat { Platform.mac ? Mac.cover : Phone.cover }
    static var meter: CGFloat { Platform.mac ? Mac.meter : Phone.meter }
    static var meterFill: CGFloat { Platform.mac ? Mac.meterFill : Phone.meterFill }

    /// The shapes, as CSS rounds a corner (a circle's quarter, not the continuous curve).
    static var buttonShape: RoundedRectangle { RoundedRectangle(cornerRadius: button, style: .circular) }
    static var boxShape: RoundedRectangle { RoundedRectangle(cornerRadius: box, style: .circular) }
    static var chipShape: RoundedRectangle { RoundedRectangle(cornerRadius: chip, style: .circular) }
    static var coverShape: RoundedRectangle { RoundedRectangle(cornerRadius: cover, style: .circular) }
    static var meterShape: RoundedRectangle { RoundedRectangle(cornerRadius: meter, style: .circular) }
    static var meterFillShape: RoundedRectangle { RoundedRectangle(cornerRadius: meterFill, style: .circular) }

    /// A folder tab (the Mac's): a box's corners at its top, its foot square on the strip - square all round since 1 Dec
    /// (.tab's 0; it was 5px 5px 0 0).
    static var tabShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: box, topTrailingRadius: box, style: .circular)
    }

    /// Round, on either device: the switch (.sw), whose ends are half its height.
    static var roundShape: Capsule { Capsule(style: .circular) }
}
