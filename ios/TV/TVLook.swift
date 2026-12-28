import DeadwaxCore
import SwiftUI

/// The Apple TV's look (T1 - notes/ios.md "The Apple TV, T1"): the phone's flat one at the size of a room, as James
/// approved it on the canvas (25 Dec, "Build from these"). ios/design/tv.css is the canvas's own stylesheet, a board
/// 1920 by 1080 points, the Apple TV's own; every number here names the rule and the property it comes from
/// (`tv: .t-tab height`, and which of the property's numbers when it holds more than one), and tests/test_ios_tv.py
/// holds it to that. The colours are DWPalette's, dw.css's own names for them, but the one it hasn't.
enum TVLook {
    // MARK: the bar across the top

    static let bar: CGFloat = 132               // tv: .t-top height
    static let side: CGFloat = 80               // tv: .t-top padding 2
    static let barFoot: CGFloat = 16            // tv: .t-top padding 3
    static let brandGap: CGFloat = 48           // tv: .t-brand margin-right
    static let tab: CGFloat = 64                // tv: .t-tab height
    static let tabSide: CGFloat = 26            // tv: .t-tab padding 2
    static let lit: CGFloat = 3                 // tv: .t-tab.on::after height
    static let nowWidth: CGFloat = 470          // tv: .t-now max-width
    static let nowGap: CGFloat = 16             // tv: .t-now gap
    static let nowEnd: CGFloat = 18             // tv: .t-now padding-right
    static let nowCover: CGFloat = 64           // tv: .t-now .cover width

    // MARK: the line over a grid, and its words

    static let line: CGFloat = 76               // tv: .t-line height
    static let lineGap: CGFloat = 12            // tv: .t-line gap
    static let word: CGFloat = 52               // tv: .t-word height
    static let wordSide: CGFloat = 16           // tv: .t-word padding 2

    // MARK: a grid and its tiles

    static let tile: CGFloat = 260              // tv: .t-grid grid-template-columns
    static let gridRow: CGFloat = 36            // tv: .t-grid gap 1
    static let gridGap: CGFloat = 40            // tv: .t-grid gap 2
    static let tileWords: CGFloat = 16          // tv: .t-tile .t margin-top
    static let tileTitle: CGFloat = 35          // tv: .t-tile .t line-height
    static let tileLine: CGFloat = 30           // tv: .t-tile .a line-height
    /// Six across: 6 of 260 and 5 gaps of 40 are the 1760 between the sides.
    static let across = 6
    /// The order's five choices: not drawn, so a width of ours - the longest of them is about 300.
    static let choices: CGFloat = 420

    // MARK: a long list's letters

    static let letters: CGFloat = 56            // tv: .t-az height
    static let lettersBelow: CGFloat = 22       // tv: .t-az margin-bottom
    static let letter: CGFloat = 62             // tv: .t-az > span width
    static let letterOff: CGFloat = 0.55        // tv: .t-az > span.off opacity
    /// A letter's room at each side of a year, which is 69 wide. Sixteen fit, back to the 1870s.
    static let decade: CGFloat = 110            // tv: .t-az.yr > span width

    // MARK: a heading over a part of a page, and a shelf of tiles under one

    static let headAbove: CGFloat = 30          // tv: .t-h margin 1
    static let head: CGFloat = 40               // tv: .t-h line-height
    static let headBelow: CGFloat = 16          // tv: .t-h margin 3
    static let shelfTile: CGFloat = 240         // tv: .t-shelf > .t-tile width
    static let shelfGap: CGFloat = 40           // tv: .t-shelf gap

    // MARK: a button, a row

    static let button: CGFloat = 76             // tv: .t-btn height
    static let buttonSide: CGFloat = 30         // tv: .t-btn padding 2
    static let buttonGap: CGFloat = 16          // tv: .t-btn gap
    static let glyph: CGFloat = 26              // tv: .t-btn svg width
    static let primary: CGFloat = 250           // tv: .t-btn.pri min-width
    static let row: CGFloat = 68                // tv: .t-row height
    static let rowTall: CGFloat = 76            // tv: .t-row.tall height
    static let rowSide: CGFloat = 20            // tv: .t-row padding 2
    static let rowGap: CGFloat = 20             // tv: .t-row gap
    static let number: CGFloat = 44             // tv: .t-row .n width
    static let rowCover: CGFloat = 56           // tv: .t-row .cover width
    static let group: CGFloat = 56              // tv: .t-grp height
    static let groupFoot: CGFloat = 8           // tv: .t-grp padding 3
    static let dot: CGFloat = 10                // tv: .t-dot::before width
    static let dotGap: CGFloat = 10             // tv: .t-dot gap

    // MARK: what a long press opens, and its places (tvSongMenu's and tvAlbumMenu's) are Core's TVMenuPlace

    static let menu: CGFloat = 520              // tv: .t-menu width
    static let menuTop: CGFloat = 16            // tv: .t-menu .hd padding 1
    static let menuSide: CGFloat = 20           // tv: .t-menu .hd padding 2
    static let menuFoot: CGFloat = 14           // tv: .t-menu .hd padding 3
    static let menuGap: CGFloat = 2             // tv: .t-menu .hd gap
    static let menuTitle: CGFloat = 35          // tv: .t-menu .hd .t line-height
    static let menuLine: CGFloat = 30           // tv: .t-menu .hd .a line-height
    /// Add to a Playlist's list is no taller than this many rows, and scrolls.
    static let menuRows = 8
    /// Over the page behind it: the page's own ground (tv: .t-scrim background).
    static let scrim = DWPalette.bg.opacity(0.7)

    // MARK: what the remote is on

    static let outline: CGFloat = 4             // tv: .t-tab.fx outline
    static let tileOff: CGFloat = 6             // tv: .t-tile.fx .cover outline-offset
    static let tileRing: CGFloat = 16           // tv: .t-tile.fx .cover box-shadow 4
    static let buttonOff: CGFloat = 5           // tv: .t-btn.pri.fx outline-offset
    static let buttonRing: CGFloat = 14         // tv: .t-btn.pri.fx box-shadow 4

    /// --acc's deeper purple, 168, 85, 247, at `opacity`: the wash and the rings.
    static func wash(_ opacity: Double) -> Color { DWPalette.checkFill.opacity(opacity) }

    /// A cover's edge, the one colour of the drawings DWPalette has no name for (#34323c - tv: .cover border-color).
    static let coverEdge = Color(.sRGB, red: 52 / 255, green: 50 / 255, blue: 60 / 255)

    // MARK: an album's page (tvAlbum.dc.html's own places)

    static let pageTop: CGFloat = 80
    /// Clear of the screen's foot, on every page (tv.css's opening words).
    static let foot: CGFloat = 60
    static let hero: CGFloat = 560
    static let heroWords: CGFloat = 24
    static let column: CGFloat = 720
    static let columnWidth: CGFloat = 1120
    static let playAbove: CGFloat = 26
    static let playBelow: CGFloat = 30

    // MARK: an artist's page (tvArtist.dc.html's own places)

    static let face: CGFloat = 260
    static let faceGap: CGFloat = 48
    static let nameAbove: CGFloat = 14
    static let playUnder: CGFloat = 28

    // MARK: Search: its field, and tvSearch.dc.html's own places

    static let field: CGFloat = 76              // tv: .t-in height
    static let fieldSide: CGFloat = 22          // tv: .t-in padding 2
    static let fieldGap: CGFloat = 16           // tv: .t-in gap
    static let fieldGlyph: CGFloat = 30         // tv: .t-in svg width
    static let fieldRing: CGFloat = 8           // tv: .t-in.fx box-shadow 7
    static let fieldAbove: CGFloat = 28
    /// The tiles' column, four of a shelf's across, and what is between it and the songs.
    static let searchTiles: CGFloat = 1080
    static let searchAcross = 4
    static let searchGap: CGFloat = 80

    // MARK: Settings (tvSettings.dc.html's own places)

    static let settings: CGFloat = 1000
    static let settingsGap: CGFloat = 80
    static let settingsAbove: CGFloat = 12
    static let saysAbove: CGFloat = 68
    static let saysGap: CGFloat = 18

    // MARK: the sign-in: a field's label, and tvSignIn.dc.html's own places

    static let label: CGFloat = 40              // tv: .t-lab height
    static let labelBelow: CGFloat = 8          // tv: .t-lab margin-bottom
    static let signIn: CGFloat = 880
    static let signAbove: CGFloat = 130
    static let signTitle: CGFloat = 90
    static let signLede: CGFloat = 44
    static let signFirst: CGFloat = 38
    static let signNext: CGFloat = 18
    static let signButton: CGFloat = 34
    static let signNote: CGFloat = 22

    // MARK: Now Playing: its parts, and tvNowPlaying.dc.html's own places

    static let meter: CGFloat = 10              // tv: .t-meter height
    static let timeLine: CGFloat = 36           // tv: .t-time line-height
    static let titleLine: CGFloat = 70          // tv: .t-big line-height
    static let key: CGFloat = 96                // tv: .t-key height
    static let keyGlyph: CGFloat = 48           // tv: .t-key svg width
    static let keyMain: CGFloat = 120           // tv: .t-key.main height
    static let keyMainGlyph: CGFloat = 68       // tv: .t-key.main svg width
    static let keySoft: CGFloat = 40            // tv: .t-key.soft svg width
    static let keyGap: CGFloat = 44             // tv: .t-keys gap
    static let playCover: CGFloat = 620
    static let playColumn: CGFloat = 780
    static let playWidth: CGFloat = 1060
    static let byLine: CGFloat = 46
    static let paneAbove: CGFloat = 22
    static let paneBelow: CGFloat = 14
    static let wordGap: CGFloat = 4
    static let lyric: CGFloat = 62              // tv: .t-ly height
    /// Over and under the words of a line that wraps: ours, the drawing's lines being one line high.
    static let lyricWrap: CGFloat = 10
    /// A break between verses, half a line, its dots in it: ours.
    static let lyricBreak: CGFloat = 31
    /// Where the line being sung is held, down the pane: the third of the six lines drawn there (Core's share is the phone's).
    static let lyricAnchor: CGFloat = 0.39
    static let fact: CGFloat = 58               // tv: .t-fact height
    static let factGap: CGFloat = 20            // tv: .t-fact gap
    static let factSide: CGFloat = 20           // tv: .t-fact padding 2
    static let factLabel: CGFloat = 260         // tv: .t-fact .k width
    /// The two headings among them: that drawing's own.
    static let factGroup: CGFloat = 44
    /// Over and under a fact that wraps: ours, the drawing's being one line high.
    static let factWrap: CGFloat = 10
    static let meterTop: CGFloat = 760
    static let timesAbove: CGFloat = 10
    static let keysTop: CGFloat = 850
    static let whole: CGFloat = 1760
    static let nowGround = Color(.sRGB, red: 18 / 255, green: 16 / 255, blue: 22 / 255)

    /// --acc to a deeper purple, 147, 51, 234 (tv: .t-meter > i background).
    static let meterFill = LinearGradient(colors: [DWPalette.acc, Color(.sRGB, red: 147 / 255, green: 51 / 255, blue: 234 / 255)],
                                          startPoint: .top, endPoint: .bottom)

    // MARK: Now Playing left alone (tvNowPlayingQuiet.dc.html's own places)

    static let quietSide: CGFloat = 120
    static let quietTop: CGFloat = 140
    static let quietCover: CGFloat = 720
    static let quietWords: CGFloat = 890
    static let quietLine: CGFloat = 4
    static let quietColumn: CGFloat = 940
    static let quietWidth: CGFloat = 860
    /// The top of the line being sung, which stays where it is however many lines high the one before it is; and the room
    /// between two: the drawing's bars are 44 apart, and a line of words has most of that over and under it.
    static let quietSung: CGFloat = 424
    static let quietGap: CGFloat = 18
    static let quietDot: CGFloat = 18
    /// From there to the foot kept clear of every page.
    static let quietFoot: CGFloat = 596
    static let quietGround = Color(.sRGB, red: 8 / 255, green: 7 / 255, blue: 12 / 255)
}

/// The Apple TV's type, M PLUS 1 and its fixed-width face at tv.css's sizes: whole points, as tvOS gives an app no text
/// size of the person's to follow at these.
enum TVType {
    enum Size: CGFloat {
        /// The name over the sign-in: that drawing's own.
        case sign = 72
        case title = 57                         // tv: .t-big font-size
        /// What a row of Settings is, beside it: that drawing's own.
        case said = 38
        case brand = 36                         // tv: .t-brand font-size
        /// Under the song's name on Now Playing: that drawing's own.
        case byline = 34
        case head = 31                          // tv: .t-h font-size
        case body = 29                          // tv: .t-row font-size
        case tile = 27                          // tv: .t-tile .t font-size
        case line = 25                          // tv: .t-line font-size
        case small = 23                         // tv: .t-tile .a font-size
    }

    static func text(_ size: Size, _ weight: Font.Weight = .regular) -> Font {
        .custom(Typeface.family, fixedSize: size.rawValue).weight(weight)
    }

    static func mono(_ size: Size) -> Font {
        .custom(Typeface.Mac.monoFamily, fixedSize: size.rawValue)
    }
}

// MARK: what the remote is on

/// What the remote is on takes a pale outline, a purple wash and a shadow (`.fx`) - no tilt, no lift, no card of the
/// system's (TVPlainStyle). Drawn inside a button's own label, where `isFocused` is that button's.
struct TVFocus: ViewModifier {
    enum Kind {
        /// A tab, a word, a plain button, the song playing: the outline just outside.
        case box
        /// A row: just inside, so its neighbours keep their places.
        case row
        /// The filled button: 5 off, over a ring.
        case filled
        /// A tile's cover: 6 off, over a ring.
        case cover
        /// An artist's: the same, round.
        case round
        /// Search's field: the outline just outside, a ring and no wash, so its words are as easy to read.
        case field
    }

    let kind: Kind
    /// Said for a field, which isn't a button's label for `isFocused` to be read in.
    var on: Bool?
    @Environment(\.isFocused) private var inside
    @Environment(\.tvHeld) private var held
    private var focused: Bool { (on ?? inside) && !held }

    func body(content: Content) -> some View {
        content
            .background { if focused { under } }
            .overlay { if focused { outline } }
    }

    private var off: CGFloat {
        switch kind {
        case .box, .field: return TVLook.outline
        case .row: return 0
        case .filled: return TVLook.outline + TVLook.buttonOff
        case .cover, .round: return TVLook.outline + TVLook.tileOff
        }
    }

    private var outline: some View {
        TVShape(round: kind == .round).strokeBorder(DWPalette.selt, lineWidth: TVLook.outline)
            .padding(-off)
    }

    /// The wash or the ring, on the page's own ground so the shadow falls round it and never shows through.
    @ViewBuilder private var under: some View {
        switch kind {
        case .box, .row:
            Rectangle().fill(DWPalette.bg)
                .shadow(color: DWPalette.page.opacity(0.6), radius: 18, y: 16)
                .overlay { Rectangle().fill(TVLook.wash(0.26)) }
        case .filled:
            Rectangle().fill(DWPalette.bg)
                .shadow(color: DWPalette.page.opacity(0.65), radius: 20, y: 18)
                .overlay { Rectangle().fill(TVLook.wash(0.2)) }
                .padding(-TVLook.buttonRing)
        case .field:
            Rectangle().fill(DWPalette.bg)
                .overlay { Rectangle().fill(TVLook.wash(0.2)) }
                .padding(-TVLook.fieldRing)
        case .cover, .round:
            TVShape(round: kind == .round).fill(DWPalette.bg)
                .shadow(color: DWPalette.page.opacity(0.75), radius: 26, y: 26)
                .overlay { TVShape(round: kind == .round).fill(TVLook.wash(0.22)) }
                .padding(-TVLook.tileRing)
        }
    }
}

/// Square, as everything here is, or the circle an artist's picture is in.
struct TVShape: InsettableShape {
    let round: Bool
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let held = rect.insetBy(dx: inset, dy: inset)
        return round ? Path(ellipseIn: held) : Path(held)
    }

    func inset(by amount: CGFloat) -> TVShape { TVShape(round: round, inset: inset + amount) }
}

extension View {
    func tvFocus(_ kind: TVFocus.Kind) -> some View { modifier(TVFocus(kind: kind)) }

    /// A page of the TV's: the whole screen, its own ground, no bar of the system's nor its mark of focus - with what a long press
    /// opens on it over it all (TVHolds), and the remote's Play/Pause, whose press comes to the page in front.
    func tvPage() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(DWPalette.bg)
            .modifier(TVHolds())
            .ignoresSafeArea()
            .toolbar(.hidden, for: .navigationBar)
            .focusEffectDisabled()
            .modifier(TVPlayPause())
    }
}

/// The label as it is, and a dip while it is pressed: a style of our own has none of the system's lift, tilt or card.
struct TVPlainStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}

// MARK: the pieces

/// A cover at the size it is drawn, asked for at one of deadwax's own three: a tile's never over 400, so a 4K box asks for
/// no more than the Apple TV HD does, and CoverCache's 96 MB hold about 150 of them - four screens' worth. An artist's
/// picture is one in a circle, and an artist with none is the person mark, as the phone has them (ArtistPicture); a
/// playlist with none has its own (`mark`).
struct TVCover: View {
    let id: String?
    let side: CGFloat
    let pixels: Int
    var round = false
    var mark: String?

    @Environment(\.displayScale) private var scale

    var body: some View {
        // CoverImage asks the step at or over its size in pixels: just under, so it is this one
        CoverImage(id: id, size: (CGFloat(pixels) - 0.5) / max(scale, 1))
            .frame(width: side, height: side)
            .overlay {
                if id == nil, let mark = mark ?? (round ? "person.fill" : nil) {
                    Image(systemName: mark)
                        .font(Typeface.symbol(size: side * 0.42, weight: .regular))
                        .foregroundStyle(DWPalette.t3)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(TVShape(round: round))
            .overlay { TVShape(round: round).strokeBorder(TVLook.coverEdge, lineWidth: 1) }
    }
}

/// A tile (`.t-tile`): an album's cover with its name and a line under it, or an artist's picture, round, with theirs in the
/// middle. The outline is round the picture alone.
struct TVTile: View {
    let title: String
    let line: String
    let cover: String?
    let side: CGFloat
    var round = false
    var mark: String?

    @Environment(\.isFocused) private var focused

    var body: some View {
        VStack(alignment: round ? .center : .leading, spacing: 0) {
            TVCover(id: cover, side: side, pixels: CoverSize.tile, round: round, mark: mark)
                .tvFocus(round ? .round : .cover)
            Text(title)
                .font(TVType.text(.tile, focused ? .semibold : .medium))
                .foregroundStyle(DWPalette.text)
                .frame(height: TVLook.tileTitle)
                .padding(.top, TVLook.tileWords)
            Text(line)
                .font(TVType.text(.small))
                .foregroundStyle(DWPalette.t2)
                .frame(height: TVLook.tileLine)
        }
        .lineLimit(1)
        .frame(width: side, alignment: round ? .center : .leading)
    }
}

/// Tiles six across, as wide as the page.
struct TVAcross<Tiles: View>: View {
    @ViewBuilder let tiles: Tiles

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(TVLook.tile), spacing: TVLook.gridGap, alignment: .top),
                                 count: TVLook.across),
                  alignment: .leading, spacing: TVLook.gridRow) { tiles }
    }
}

/// What scrolls a tab's tiles.
struct TVTiles<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, TVLook.side)
        }
        // room for the first row's outline and ring, which the scroll view would cut off: most of it taken from what the line
        // has spare under its words, so the grid is 4 points lower than drawn
        .contentMargins(.top, TVLook.tileRing, for: .scrollContent)
        .padding(.top, -(TVLook.line - TVLook.word) / 2)
        .contentMargins(.bottom, TVLook.foot, for: .scrollContent)
    }
}

/// A page of songs (tvAlbum, tvPlaylist): what they are of held at the left, and at the right its name, its buttons and the
/// songs, which scroll.
struct TVSongsPage<Held: View, Column: View>: View {
    @ViewBuilder let held: Held
    @ViewBuilder let column: Column

    /// The column begins this far short of its place: the room Play's ring takes, which a scroll view would cut off.
    private static var room: CGFloat { 40 }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) { held }
                .font(TVType.text(.line))
                .foregroundStyle(DWPalette.t2)
                .frame(width: TVLook.hero, alignment: .leading)
                .padding(.leading, TVLook.side)
                .padding(.top, TVLook.pageTop)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { column }
                    .frame(width: TVLook.columnWidth, alignment: .leading)
                    .padding(.leading, Self.room)
            }
            .contentMargins(.top, TVLook.pageTop, for: .scrollContent)
            .contentMargins(.bottom, TVLook.foot, for: .scrollContent)
            .padding(.leading, TVLook.column - TVLook.side - TVLook.hero - Self.room)
            .focusSection()
        }
    }
}

/// A row of tiles under a heading (`.t-shelf`), as wide as the screen so they go off its edges. Its own bounds cut nothing,
/// the outline and ring among it.
struct TVShelf<Tiles: View>: View {
    @ViewBuilder let tiles: Tiles

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: TVLook.shelfGap) { tiles }
        }
        .contentMargins(.horizontal, TVLook.side, for: .scrollContent)
        // the page's own, which a scroll view inside it would take as well
        .contentMargins(.vertical, 0, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .focusSection()
    }
}

/// The heading over a part of a page (`.t-h`).
struct TVHeading: View {
    let words: String

    var body: some View {
        Text(words)
            .font(TVType.text(.head, .semibold))
            .foregroundStyle(DWPalette.head)
            .lineLimit(1)
            .frame(height: TVLook.head)
            .padding(.top, TVLook.headAbove)
            .padding(.bottom, TVLook.headBelow)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A field's own look (`.t-in`), round whatever is in it: its well, and the outline and ring while the remote is on it.
struct TVField: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        content
            .font(TVType.text(.body))
            .foregroundStyle(DWPalette.text)
            .padding(.horizontal, TVLook.fieldSide)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: TVLook.field)
            .background {
                Rectangle().fill(DWPalette.well.shadow(.inner(color: DWPalette.wellShade, radius: 1, x: 0, y: 1)))
                    .overlay { Rectangle().strokeBorder(DWPalette.line, lineWidth: 1) }
            }
            .modifier(TVFocus(kind: .field, on: on))
    }
}

/// What the player has to say, on a page with no bar to say it on: a notice - that a song was added to the Queue - in the page's
/// quiet colour, and what failed in amber. A failure stands until something plays, a notice for five seconds: so the notice first.
struct TVPlayerSays: View {
    @Environment(PlayerModel.self) private var player

    var body: some View {
        if let notice = player.notice {
            Text(notice)
                .foregroundStyle(DWPalette.t2)
        } else if let failed = player.errorLine {
            Text(failed)
                .foregroundStyle(DWPalette.amberText)
        }
    }
}

/// Something that is so (`.t-dot`): a green point and what it is.
struct TVDot: View {
    let words: String

    var body: some View {
        HStack(spacing: TVLook.dotGap) {
            Circle().fill(DWPalette.greenText).frame(width: TVLook.dot, height: TVLook.dot)
            Text(words)
        }
        .font(TVType.text(.small, .semibold))
        .foregroundStyle(DWPalette.greenText)
        .accessibilityElement(children: .combine)
    }
}

/// The heading over rows (`.t-grp`): a disc's songs, a part of Settings.
struct TVGroup: View {
    let words: String
    var height = TVLook.group

    var body: some View {
        Text(words)
            .font(TVType.text(.small, .semibold))
            .foregroundStyle(DWPalette.t2)
            .padding(.horizontal, TVLook.rowSide)
            .padding(.bottom, TVLook.groupFoot)
            .frame(height: height, alignment: .bottom)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A word that is a button (`.t-word`): purple for one that opens something, white over the lit line for a choice that is
/// on, quiet for one that isn't.
struct TVWord: View {
    enum Kind { case opens, on, off }

    let words: String
    var kind = Kind.opens
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            TVWordFace(words: words, kind: kind)
        }
        .buttonStyle(TVPlainStyle())
        .accessibilityAddTraits(kind == .on ? .isSelected : [])
    }
}

private struct TVWordFace: View {
    let words: String
    let kind: TVWord.Kind
    @Environment(\.isFocused) private var focused

    var body: some View {
        Text(words)
            .font(TVType.text(.line, kind == .on ? .semibold : .medium))
            .foregroundStyle(focused || kind == .on ? DWPalette.text : kind == .opens ? DWPalette.acc : DWPalette.t2)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, TVLook.wordSide)
            .frame(height: TVLook.word)
            .overlay(alignment: .bottom) {
                if kind == .on { Rectangle().fill(DWPalette.acc).frame(height: TVLook.lit) }
            }
            .tvFocus(.box)
    }
}

/// Play, filled, and the plain button beside it (`.t-btn`). `ready` false dims it and leaves it under the remote: a page
/// with nothing to be on is one the remote's Back can't be counted on to leave.
struct TVButton: View {
    let words: String
    var symbol: String?
    var filled = false
    /// As wide as what it is in.
    var wide = false
    var ready = true
    /// The remote has come to it: as it is there, which from a keyboard still closing is some while after it was sent.
    var reached: () -> Void = {}
    let press: () -> Void

    var body: some View {
        Button { if ready { press() } } label: {
            TVButtonFace(words: words, symbol: symbol, filled: filled, wide: wide, reached: reached)
                .opacity(ready ? 1 : DWPalette.off)
        }
        .buttonStyle(TVPlainStyle())
    }
}

private struct TVButtonFace: View {
    let words: String
    let symbol: String?
    let filled: Bool
    let wide: Bool
    let reached: () -> Void
    @Environment(\.isFocused) private var focused

    var body: some View {
        HStack(spacing: TVLook.buttonGap) {
            if let symbol { Image(systemName: symbol).font(Typeface.symbol(size: TVLook.glyph)) }
            Text(words)
                .font(TVType.text(.body, .semibold))
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(filled || focused ? DWPalette.text : DWPalette.acc)
        .padding(.horizontal, TVLook.buttonSide)
        .frame(minWidth: filled ? TVLook.primary : nil, maxWidth: wide ? .infinity : nil)
        .frame(height: TVLook.button)
        .background {
            if filled {
                Rectangle().fill(focused ? DWPalette.primaryFace : DWPalette.phonePrimaryFace)
                    .overlay { Rectangle().strokeBorder(DWPalette.phonePrimaryEdge, lineWidth: 1) }
            }
        }
        .tvFocus(filled ? .filled : .box)
        .onChange(of: focused) { _, now in if now { reached() } }
    }
}

/// A row's face (`.t-row`): what is in it, on its hairline - the outline inside it when the remote is on it, and a wash alone while
/// what can be done with it is open (`.t-held`).
struct TVRow<Content: View>: View {
    var tall = false
    var ruled = true
    @ViewBuilder let content: Content
    @Environment(\.isFocused) private var focused
    @Environment(\.tvHeld) private var held

    var body: some View {
        HStack(spacing: TVLook.rowGap) { content }
            .font(TVType.text(.body))
            .foregroundStyle(DWPalette.head)
            .padding(.horizontal, TVLook.rowSide)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: tall ? TVLook.rowTall : TVLook.row)
            .overlay(alignment: .bottom) {
                if ruled, !focused, !held { Rectangle().fill(DWPalette.rowRule).frame(height: 1) }
            }
            .background { if held { Rectangle().fill(TVLook.wash(0.14)) } }
            .tvFocus(.row)
    }
}

/// A song's row: what leads it - its number on an album's page, its cover anywhere else - its title with a line under it
/// where there is one, and its length. The song playing is in the accent.
struct TVSongFace<Lead: View>: View {
    let title: String
    let line: String?
    let length: String
    let playing: Bool
    @ViewBuilder let lead: Lead
    @Environment(\.isFocused) private var focused

    var body: some View {
        TVRow(tall: line != nil) {
            lead
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .foregroundStyle(focused ? DWPalette.text : playing ? DWPalette.acct : DWPalette.head)
                if let line {
                    Text(line)
                        .font(TVType.text(.small))
                        .foregroundStyle(focused ? DWPalette.selt : DWPalette.t2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(length)
                .font(TVType.mono(.line))
                .foregroundStyle(focused ? DWPalette.selt : DWPalette.t2)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(playing ? .isSelected : [])
    }
}
