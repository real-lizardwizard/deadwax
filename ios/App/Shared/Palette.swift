import DeadwaxCore
import SwiftUI

/// The app's few colours, in code: there is no asset catalog (James's Mac has no Simulator
/// runtime, and actool needs one). The web app's brand purple, and the few colours of its theme
/// (interface/styles/theme.css) the screens share, each named by its token.
enum Palette {
    static let accent = Color(red: 0xC0 / 255, green: 0x84 / 255, blue: 0xFC / 255)
    static let quiet = Color.secondary
    /// A cover's square while it loads, and where there is none.
    static let coverEmpty = Color(white: 0.16)
    /// --dw-avatar #3b3547: the avatar's round tile (the sign-in's "d", You's initial).
    static let avatar = Color(red: 0x3B / 255, green: 0x35 / 255, blue: 0x47 / 255)
    /// --dw-amber-text #fcd34d: why the sign-in is showing, You's UNVERIFIED line.
    static let amber = Color(red: 0xFC / 255, green: 0xD3 / 255, blue: 0x4D / 255)
    /// --dw-badge-amber-bg rgba(251, 191, 36, 0.14).
    static let amberFill = Color(red: 251 / 255, green: 191 / 255, blue: 36 / 255).opacity(0.14)
    /// --dw-badge-amber-border rgba(252, 211, 77, 0.3).
    static let amberEdge = Color(red: 252 / 255, green: 211 / 255, blue: 77 / 255).opacity(0.3)
    /// --dw-danger-text #fca5a5: what went wrong on the sign-in, Sign out, an Add or Remove refused.
    static let danger = Color(red: 0xFC / 255, green: 0xA5 / 255, blue: 0xA5 / 255)
    /// --dw-badge-green-text #6ee7b7: the album page's "In your library".
    static let held = Color(red: 0x6E / 255, green: 0xE7 / 255, blue: 0xB7 / 255)
    /// --dw-badge-green-bg rgba(52, 211, 153, 0.14).
    static let heldFill = Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255).opacity(0.14)
    /// --dw-badge-green-border rgba(110, 231, 183, 0.28).
    static let heldEdge = Color(red: 110 / 255, green: 231 / 255, blue: 183 / 255).opacity(0.28)
    /// --dw-amber-icon #fbbf24: a download that didn't arrive, its mark (an amber the listener can act on).
    static let amberIcon = Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    /// --dw-green-icon #34d399: a connection that answered, its dot (.app-dot.is-ok - Server settings' Connections).
    static let greenIcon = Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
    /// --app-pin-off 0.45, an opacity: "a pin, or an Edit button, that can't be used just now" - a song or an album not
    /// on this phone while deadwax can't be reached.
    static let off: Double = 0.45
    /// --app-job-dimmed 0.55, an opacity: a download being cancelled, until the server agrees - its cover, title, bar and
    /// line (Requests); and a Done row whose album is being looked up for its tap.
    static let dimmed: Double = 0.55
    /// --dw-track #121117, --dw-border #2c2a36 and --dw-bar-purple (#b56af5 to #9333ea, top to bottom): the Requests
    /// board's bar (app.css .app-bar), You > Downloads' bars - a download on the phone looks like one on the web.
    /// Named `bar…`: in a music app a track is a song.
    static let barTrack = Color(red: 0x12 / 255, green: 0x11 / 255, blue: 0x17 / 255)
    static let barEdge = Color(red: 0x2C / 255, green: 0x2A / 255, blue: 0x36 / 255)
    static let barFill = LinearGradient(colors: [Color(red: 0xB5 / 255, green: 0x6A / 255, blue: 0xF5 / 255),
                                                 Color(red: 0x93 / 255, green: 0x33 / 255, blue: 0xEA / 255)],
                                        startPoint: .top, endPoint: .bottom)
    /// --dw-text-3 #8e8ea3: the EQ's 0 dB lines, and its gridlines under Increase Contrast (eq.md 3.18).
    static let textTertiary = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0xA3 / 255)
    /// --dw-accent-text #d8b4fe: the EQ curve's right ear.
    static let accentText = Color(red: 0xD8 / 255, green: 0xB4 / 255, blue: 0xFE / 255)
    /// --dw-toggled-bg rgba(168, 85, 247, 0.18): the fill under the EQ's curve, and the speed chip's face.
    static let toggledFill = Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.18)
    /// --dw-toggled-border: the speed chip's edge (turntable.md 5.1).
    static let toggledEdge = colour(TurntablePalette.toggledEdge)
    /// --dw-pressed rgba(255, 255, 255, 0.06): the speed chip's face under a finger (app.css .app-speed-chip:active).
    static let pressed = Color.white.opacity(0.06)
    /// --dw-bg #000, the page on a phone - the darkest of the app's grounds: the cover viewer's, under the cover full
    /// screen (notes/ios.md "The cover, full screen").
    static let page = Color(red: 0x00 / 255, green: 0x00 / 255, blue: 0x00 / 255)

    // The app's own bars (the squared look, 14 Nov): the tab bar along the foot, as the web's .app-tabbar, and the
    // Library's top with its switch, as the web's .app-segmented. (The redesign's R4: the tab bar's fill and its tabs'
    // grey, --dw-tab-bar and --dw-tab-inactive, are DWPalette's tabBarFace and tabItemText now, and the Mac's bar
    // MacPalette's playerFace - the old three, read by nothing, are gone.)

    /// --dw-border #2c2a36: the hairline along the tab bar's top and the Library's top's foot, the switch's edge.
    static let border = Color(red: 0x2C / 255, green: 0x2A / 255, blue: 0x36 / 255)
    /// (The Mac app, slice 3) The desktop frame's own, theme.css's: --dw-sidebar #111018 down the left, --dw-side-panel
    /// #131219 a panel beside the page, and --dw-frame-border #22202b the rules between them.
    static let sidebar = Color(red: 0x11 / 255, green: 0x10 / 255, blue: 0x18 / 255)
    static let sidePanel = Color(red: 0x13 / 255, green: 0x12 / 255, blue: 0x19 / 255)
    static let frameBorder = Color(red: 0x22 / 255, green: 0x20 / 255, blue: 0x2B / 255)
    /// --dw-selection-bg, --dw-selection-border, --dw-selected-text: the sidebar's row for where the app is - a faint
    /// gradient of rgba(168, 85, 247) from 0.2 to 0.1, in an edge of rgba(192, 132, 252, 0.5), its words #e9d5ff.
    static let selectionFill = LinearGradient(colors: [Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.2),
                                                       Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.1)],
                                              startPoint: .top, endPoint: .bottom)
    static let selectionEdge = Color(red: 192 / 255, green: 132 / 255, blue: 252 / 255).opacity(0.5)
    static let selectedText = Color(red: 0xE9 / 255, green: 0xD5 / 255, blue: 0xFE / 255)
    /// --dw-well rgba(0, 0, 0, 0.2): the switch's well.
    static let well = Color.black.opacity(0.2)
    /// --dw-badge-purple-bg rgba(168, 85, 247, 0.16): a purple chip's face - Requests' count on the tab bar until R4
    /// (Phase 6), and still a source's purple chip and the release page's.
    static let badgeFill = Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255).opacity(0.16)
    /// --dw-badge-purple-border rgba(192, 132, 252, 0.4): its edge.
    static let badgeEdge = Color(red: 192 / 255, green: 132 / 255, blue: 252 / 255).opacity(0.4)
    /// --dw-text-2 #a3a3b8: a segment of the switch not chosen.
    static let text2 = Color(red: 0xA3 / 255, green: 0xA3 / 255, blue: 0xB8 / 255)

    // The Sources sheet's (Phase 6, slice 2 - app.css .app-source, .app-store-box, as the web draws them).

    /// --dw-card #24222c: a source's card, and the store line's box.
    static let card = Color(red: 0x24 / 255, green: 0x22 / 255, blue: 0x2C / 255)
    /// --dw-text-label-color #9d9db2: a source's Speed, Tracks, Quality, Size and Starts, the query's Search for.
    static let label = Color(red: 0x9D / 255, green: 0x9D / 255, blue: 0xB2 / 255)
    /// --dw-best #7e4bb8: the best match's card edge.
    static let best = Color(red: 0x7E / 255, green: 0x4B / 255, blue: 0xB8 / 255)
    /// --dw-bar-green (#5ee39a to #34c47f, top to bottom): a speed deadwax measured, its bar.
    static let barGreen = LinearGradient(colors: [Color(red: 0x5E / 255, green: 0xE3 / 255, blue: 0x9A / 255),
                                                  Color(red: 0x34 / 255, green: 0xC4 / 255, blue: 0x7F / 255)],
                                         startPoint: .top, endPoint: .bottom)
    /// --dw-bar-grey (#c8c8d4 to #9a9aa8, top to bottom): a peer's usual speed, its bar.
    static let barGrey = LinearGradient(colors: [Color(red: 0xC8 / 255, green: 0xC8 / 255, blue: 0xD4 / 255),
                                                 Color(red: 0x9A / 255, green: 0x9A / 255, blue: 0xA8 / 255)],
                                        startPoint: .top, endPoint: .bottom)
    /// --dw-badge-red-bg rgba(248, 113, 113, 0.14): a signal under 40, a red edition word.
    static let dangerFill = Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255).opacity(0.14)
    /// --dw-badge-red-border rgba(252, 165, 165, 0.3).
    static let dangerEdge = Color(red: 252 / 255, green: 165 / 255, blue: 165 / 255).opacity(0.3)

    // The turntable's look button (turntable.md 2.1, 2.14), from Core's TurntablePalette - the web's tokens' values,
    // held to theme.css there. The plinth's own colours are drawn by DeadwaxTurntable from the same table.

    /// --dw-secondary-bg, top to bottom; --dw-secondary-bg-active, the same reversed.
    static let secondaryFill = LinearGradient(colors: [colour(TurntablePalette.secondaryFillTop),
                                                       colour(TurntablePalette.secondaryFillBottom)],
                                              startPoint: .top, endPoint: .bottom)
    static let secondaryFillPressed = LinearGradient(colors: [colour(TurntablePalette.secondaryFillBottom),
                                                              colour(TurntablePalette.secondaryFillTop)],
                                                     startPoint: .top, endPoint: .bottom)
    /// --dw-secondary-border.
    static let secondaryEdge = colour(TurntablePalette.secondaryEdge)
    /// --dw-text-on-secondary: the look button's glyph.
    static let onSecondary = colour(TurntablePalette.onSecondary)
    /// --dw-highlight: a 1 pt line inside the top edge.
    static let highlight = colour(TurntablePalette.highlight)

    /// Add to Queue's swipe (notes/ios.md "Add to Queue: the swipe, and the menus' one item"): its purple, the primary
    /// button's (Core's AddToQueue.fill), and the white symbol on it - the tint under white is too faint to read.
    static let queueSwipe = colour(AddToQueue.fill)
    static let onQueueSwipe = colour(AddToQueue.glyph)

    static func colour(_ rgba: DeckRGBA) -> Color {
        Color(.sRGB, red: Double(rgba.red) / 255, green: Double(rgba.green) / 255, blue: Double(rgba.blue) / 255,
              opacity: rgba.alpha)
    }
}
