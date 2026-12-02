import DeadwaxCore
import SwiftUI

/// (Last.fm, slice A4 - deadwax-plans/lastfm.md 3.9; notes/ios.md "Last.fm, slice A4") About's sizes: the paragraph's
/// lines are Core's (AboutBlock.lines); 6 between its parts and 16 between More and the link. (A4's review) The whole
/// words beside the Mac album page (AboutWhole) are 440 wide, 16 in from their edge, and scroll past 360.
///
/// (About at the top, 2 Dec - notes/ios.md "About at the top (2 Dec)") At the top of the four pages now. On the phone's
/// artist page its heading is the section heading's own room above it (ArtistSectionHead's 38, as Top Songs' under
/// Play), and 8 under it, Play's own room under its line (ArtistView's `plays`); on its album page (App Design's
/// amendment) short, with no heading drawn, 8 under it (AboutShort). On the Mac it is in the header, as the drawings
/// have it: on an album's page under the status words, 10 under them and at most 420 wide (Album.dc.html); on an
/// artist's in the band, 8 under the name's lines and at most 640 wide (Artist.dc.html); its heading - the legend's
/// face - and the words 6 apart; folded to one row on the album page, the heading and More… 12 apart. A change of what
/// it holds - the room closing, the words landing in it - eases over `settle`, the web's (--app-about-settle: 280 ms,
/// easing out); at once with Reduce Motion.
enum AboutDrawn {
    static let below: CGFloat = 8
    static let gap: CGFloat = 6
    static let footGap: CGFloat = 16
    static let macMeasure: CGFloat = 640
    static let macAlbumMeasure: CGFloat = 420
    static let macAlbumAbove: CGFloat = 10
    static let macArtistAbove: CGFloat = 8
    static let macRowGap: CGFloat = 12
    static let wholeWidth: CGFloat = 440
    static let wholeEdge: CGFloat = 16
    static let wholeMost: CGFloat = 360
    static let settle = Animation.easeOut(duration: 0.28)
}

/// The faces About is drawn in - the phone's (`phone`, here) or the Mac's (its pages' own, in Typeface's Mac sizes):
/// the subtitle's, the paragraph's and the link's; the gap between them; the link's least height (a finger's target on
/// the phone, none on the Mac); the longest a line runs (nil: the page's width); and (A4's review) the foot's least
/// height when it is ALWAYS drawn under the words - the Mac album page's, so the block's height never waits on whether
/// they run past their lines - nil: drawn only with More or a credit in it. (About at the top - App Design's amendment,
/// 2 Dec) And how much of the block is drawn closed: its lines (Core's three, or the phone album page's two), the
/// subtitle drawn closed or only once opened, and whether the words' element is About's heading too - for a page that
/// draws no heading over them.
struct AboutFaces {
    let subtitle: Font
    let words: Font
    let credit: Font
    let gap: CGFloat
    let target: CGFloat
    let measure: CGFloat?
    var footLeast: CGFloat? = nil
    var lines: Int = AboutBlock.lines
    var closedSubtitle = true
    var spokenHeading = false

    /// The phone's: the subtitle and the link the small words (13), the paragraph the subheadline's 15 - the web's -
    /// each growing with the text; the link's target 44 tall at least.
    static var phone: AboutFaces {
        AboutFaces(subtitle: Typeface.Phone.text(.small), words: Typeface.subheadline, credit: Typeface.Phone.text(.small),
                   gap: AboutDrawn.gap, target: CGFloat(DWLook.here.target), measure: nil)
    }

    /// (About at the top - App Design's amendment) The phone's album page's, short: the phone's faces, the words at two
    /// lines (AboutBlock.shortLines), the subtitle only once opened, and the words' element About's heading.
    static var phoneShort: AboutFaces {
        var faces = phone
        faces.lines = AboutBlock.shortLines
        faces.closedSubtitle = false
        faces.spokenHeading = true
        return faces
    }

    /// Whether the subtitle is drawn (AboutBlock.subtitleShown): closed only where these faces draw it closed, once
    /// opened, and (About at the top's second review) always when it is the whole block - no paragraph under it.
    func subtitleShown(_ drawn: AboutBlock.Drawn, open: Bool) -> Bool {
        AboutBlock.subtitleShown(drawn, closedSubtitle: closedSubtitle, open: open)
    }

    /// Whether More (or Less) is offered, drawn and spoken (AboutBlock.moreShown): only with a paragraph - while it
    /// runs past its lines, while open, or for a subtitle held back for it, so that is always one tap away.
    func more(_ drawn: AboutBlock.Drawn, overflows: Bool, open: Bool) -> Bool {
        AboutBlock.moreShown(drawn, closedSubtitle: closedSubtitle, overflows: overflows, open: open)
    }
}

/// About on the phone's artist page - (About at the top) at its top, under Play and Shuffle: the heading as the page's
/// other sections have theirs (ArtistSectionHead), then the words - flat, on the page itself, no box - or the room they
/// take, held (AboutPlace). The Mac's pages draw the same place in their headers, in their own faces.
struct AboutSection: View {
    let slot: AboutBlock.Slot

    var body: some View {
        AboutPlace(slot: slot, faces: .phone) { (words: AboutWordsElement) in
            VStack(alignment: .leading, spacing: 0) {
                ArtistSectionHead(words: AboutWords.heading) { EmptyView() }
                words
            }
            .padding(.bottom, AboutDrawn.below)
        }
    }
}

/// (About at the top - App Design's amendment, 2 Dec) About on the phone's album page, short, over the songs: no heading
/// drawn (the page draws no section headings) - VoiceOver's headings still stop at About, the words' element being it -
/// no subtitle while closed, the words at two lines, More and the link as everywhere (a finger's 44). Opened by More,
/// the subtitle and the whole words. The room held is this shorter block's own (AboutPlace, the same stand-in).
struct AboutShort: View {
    let slot: AboutBlock.Slot

    var body: some View {
        AboutPlace(slot: slot, faces: .phoneShort) { (words: AboutWordsElement) in
            words
                .padding(.bottom, AboutDrawn.below)
        }
    }
}

/// (About at the top) About's place on a page, whatever it holds (AboutBlock.Slot): the words, in the page's `frame`
/// (AboutBlockView); the ROOM, held while an answer is still to come - the very same frame and words view laid out
/// unseen with Core's stand-in (AboutBlock.room: a one-line subtitle, words past the lines, More and a link), so it is
/// the block's own height at every text size and in either line, empty, and never read by VoiceOver; or nothing. The
/// words and the room come and go fading (the page eases the change - AboutEasing - or draws it at once).
struct AboutPlace<Frame: View>: View {
    let slot: AboutBlock.Slot
    let faces: AboutFaces
    /// What More does in place of opening the words where they stand (AboutBlockView's `opens`).
    var opens: (() -> Void)? = nil
    @ViewBuilder let frame: (AboutWordsElement) -> Frame

    /// (About at the top's second review) The room has been held here: words drawn after it landed in it, and ease
    /// More away if they fit (AboutBlockView's `landed`). Words drawn at once - a kept answer, a page's first frame -
    /// never held one, and settle unseen.
    @State private var held = false

    var body: some View {
        switch slot {
        case .words(let drawn):
            AboutBlockView(drawn: drawn, faces: faces, opens: opens, landed: held, frame: frame)
                .transition(.opacity)
        case .room:
            frame(AboutWordsView(drawn: AboutBlock.room, faces: faces, open: false, overflows: .constant(true),
                                 toggle: {})
                .modifier(AboutSpoken(drawn: AboutBlock.room, more: nil, toggle: {}, heading: faces.spokenHeading)))
                .hidden()
                .accessibilityHidden(true)
                .transition(.opacity)
                .onAppear { held = true }
        case .absent:
            EmptyView()
        }
    }
}

/// (About at the top) About's place as a page draws it (`shown`), following what it holds now (`now`): the first as it
/// is - a kept answer drawn at once, no fade - and every change after it eased over AboutDrawn.settle, the room closing
/// once and the words fading in where it was held, so what lies under them moves smoothly, once, if at all. At once
/// with Reduce Motion.
struct AboutEasing: ViewModifier {
    let now: AboutBlock.Slot
    @Binding var shown: AboutBlock.Slot?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.onChange(of: now, initial: true) { (_: AboutBlock.Slot, now: AboutBlock.Slot) -> Void in
            guard shown != nil else {
                shown = now
                return
            }
            withAnimation(reduceMotion ? nil : AboutDrawn.settle) { shown = now }
        }
    }
}

/// The words as VoiceOver's one element (AboutSpoken), what a page's `frame` lays under its own heading.
typealias AboutWordsElement = ModifiedContent<AboutWordsView, AboutSpoken>

/// About as both devices draw it (the web's Description.tsx): `frame` lays the heading and the words in the page's own
/// section - the words ONE VoiceOver element (AboutSpoken), the heading outside it, its own element, a header as every
/// section's on these pages (A4's review: so the headings rotor stops at About). More opens the words past their lines
/// in place and Less closes them - opened is for THESE words: the block drawn for another artist or album starts closed
/// again - or, with `opens` (the Mac album page's), More does that instead and the words never grow where they stand.
struct AboutBlockView<Frame: View>: View {
    let drawn: AboutBlock.Drawn
    let faces: AboutFaces
    /// (A4's review) What More does in place of opening the words where they stand - the Mac album page's popover. Nil:
    /// opened in place.
    var opens: (() -> Void)? = nil
    /// (About at the top's second review) The words landed where the room was held (AboutPlace's `held`): their first
    /// measure eases More away if they fit - drawn at once (a kept answer, a page's first frame), it settles unseen.
    var landed = false
    @ViewBuilder let frame: (AboutWordsElement) -> Frame

    /// The words opened past their lines - for these words only.
    @State private var openFor: String?
    /// The words run past their lines, as last measured while closed. (About at the top's review) Taken to run past
    /// them until measured, as the room is laid out (More drawn), so words landing where the room was held keep its
    /// foot - and words that turn out to fit lose More eased (AboutWordsView's measure).
    @State private var overflows = true

    var body: some View {
        let text = drawn.paragraph?.text
        let open = opens == nil && text != nil && openFor == text
        let toggle: () -> Void = opens ?? { () -> Void in openFor = open ? nil : text }
        let more: String? = faces.more(drawn, overflows: overflows, open: open)
            ? (open ? AboutWords.less : AboutWords.more) : nil
        frame(AboutWordsView(drawn: drawn, faces: faces, open: open, overflows: $overflows, eases: landed,
                             toggle: toggle)
            .modifier(AboutSpoken(drawn: drawn, more: more, toggle: toggle, heading: faces.spokenHeading)))
            .onChange(of: text) { (_: String?, _: String?) -> Void in openFor = nil }
    }
}

/// About's words as ONE VoiceOver element: every word (AboutWords.spoken - the lines hide only what is drawn),
/// More or Less as an action while the words run past their lines (`more`, nil: neither), and the link as an action
/// named as it is ("More on Last.fm", "From Wikipedia"). Never the heading where the page draws one, outside it -
/// (About at the top - App Design's amendment) on a page that draws none (`heading`: the phone's album page), this
/// element is About's heading: "About" its name and a header, every word its value.
struct AboutSpoken: ViewModifier {
    let drawn: AboutBlock.Drawn
    let more: String?
    let toggle: () -> Void
    var heading = false

    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        let link = AboutBlock.url(drawn.paragraph)
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(heading ? AboutWords.heading : AboutWords.spoken(drawn))
            .accessibilityValue(heading ? AboutWords.spoken(drawn) : "")
            .accessibilityAddTraits(heading ? .isHeader : [])
            .accessibilityActions {
                if let more {
                    Button(more, action: toggle)
                }
                if let link, let paragraph = drawn.paragraph {
                    Button(AboutWords.source(paragraph.source)) { openURL(link) }
                }
            }
    }
}

/// About's words, drawn in `faces`: the subtitle (quiet, in the third colour - (About at the top - App Design's
/// amendment) on the phone's album page only once opened), the paragraph in the second at its lines (`faces.lines`:
/// AboutBlock.lines, three since About went to the top; the phone album page's two) - or whole, opened - and under it
/// More / Less (while the words run past their lines) and the credit, beside each other, stacked at the accessibility
/// sizes (the credit up to three lines). Whether the words run past their lines is measured: the lines against the
/// whole, laid out unseen at the same width - again as the width or the text size changes; while open, the last
/// measure stands. (About at the top's review) A change of it is eased as the page's About is (AboutDrawn.settle, at
/// once with Reduce Motion): More coming or going moves what is under it smoothly, never at a jump.
struct AboutWordsView: View {
    let drawn: AboutBlock.Drawn
    let faces: AboutFaces
    let open: Bool
    @Binding var overflows: Bool
    /// (About at the top's second review) Whether these words' FIRST measure is eased: only words that landed where the
    /// room was held (AboutPlace's `held`). Drawn at once, it is made at once, so a kept answer's More - there until
    /// measured - is gone before anyone sees it. Every measure after the first is eased.
    var eases = false
    let toggle: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The lines' height, and the whole's at the same width - 0 until measured.
    @State private var clamped: CGFloat = 0
    @State private var whole: CGFloat = 0
    /// The words measured at least once - their first measure made (eased only as `eases` says).
    @State private var measured: String?

    var body: some View {
        VStack(alignment: .leading, spacing: faces.gap) {
            if let subtitle = drawn.subtitle, faces.subtitleShown(drawn, open: open) {
                Text(subtitle)
                    .font(faces.subtitle)
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let paragraph = drawn.paragraph {
                words(paragraph.text)
                foot()
            }
        }
        .frame(maxWidth: faces.measure ?? .infinity, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func words(_ text: String) -> some View {
        if open {
            paragraph(text)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            paragraph(text)
                .lineLimit(faces.lines)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { (drawn: GeometryProxy) -> CGFloat in
                    drawn.size.height
                } action: { (height: CGFloat) -> Void in
                    clamped = height
                    measure()
                }
                .background(alignment: .topLeading) {
                    paragraph(text)
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { (laid: GeometryProxy) -> CGFloat in
                            laid.size.height
                        } action: { (height: CGFloat) -> Void in
                            whole = height
                            measure()
                        }
                }
        }
    }

    private func paragraph(_ text: String) -> Text {
        Text(text)
            .font(faces.words)
            .foregroundStyle(DWPalette.t2)
    }

    @ViewBuilder private func foot() -> some View {
        let more = faces.more(drawn, overflows: overflows, open: open)
        if let least = faces.footLeast {
            footParts(more: more)
                .frame(minHeight: least)
        } else if more || AboutBlock.credited(drawn.paragraph) != nil {
            footParts(more: more)
        }
    }

    /// More / Less and the credit, beside each other - stacked at the accessibility sizes.
    @ViewBuilder private func footParts(more: Bool) -> some View {
        let parts = Group {
            if more {
                Button((open ? AboutWords.less : AboutWords.more).titled, action: toggle)
                    .buttonStyle(DWButtonStyle(size: .small))
            }
            AboutCredit(drawn: drawn, faces: faces)
        }
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) { parts }
        } else {
            HStack(alignment: .center, spacing: AboutDrawn.footGap) { parts }
        }
    }

    /// Whether the words run past their lines: the whole taller than the lines (a point's give for rounding) - a
    /// change eased, at once with Reduce Motion. (About at the top's second review) The words' first measure at once
    /// unless they landed where the room was held (`eases`).
    private func measure() {
        guard !open, clamped > 0, whole > 0, let text = drawn.paragraph?.text else { return }
        let runs = whole > clamped + 1
        let first = measured != text
        if first {
            measured = text
        }
        if runs != overflows {
            withAnimation(reduceMotion || first && !eases ? nil : AboutDrawn.settle) { overflows = runs }
        }
    }
}

/// Whose words they are (AboutBlock.credited): a Link to the page they came from, opening beside the app in the
/// system's browser - Safari on the phone, the Mac's own - only to its own host (AboutBlock.url), so the player plays
/// on; borderless, so in the phone album page's List row it is its own target, never the whole row's. (A4's review)
/// Wikipedia's with no link that goes where it says: its credit as plain words, as LastfmCredit draws its own - the CC
/// BY-SA credit never left out. Nothing for Last.fm's with no link (Navidrome's words come as `lastfm` too).
struct AboutCredit: View {
    let drawn: AboutBlock.Drawn
    let faces: AboutFaces

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let link = AboutBlock.url(drawn.paragraph)
        if let link, let paragraph = drawn.paragraph {
            Link(AboutWords.source(paragraph.source).titled, destination: link)
                .font(faces.credit)
                .foregroundStyle(DWPalette.acc)
                .buttonStyle(.borderless)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: faces.target)
                .contentShape(Rectangle())
        } else if let credit = AboutBlock.credited(drawn.paragraph) {
            Text(AboutWords.source(credit))
                .font(faces.credit)
                .foregroundStyle(DWPalette.t2)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// (A4's review) About's whole words beside the Mac album page (its popover, MacAlbumPage's About): the subtitle, the
/// paragraph whole and the credit, in the page's faces, at a reading measure - scrolling inside past
/// AboutDrawn.wholeMost, the page under it never moved.
struct AboutWhole: View {
    let drawn: AboutBlock.Drawn
    let faces: AboutFaces

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: faces.gap) {
                if let subtitle = drawn.subtitle {
                    Text(subtitle)
                        .font(faces.subtitle)
                        .foregroundStyle(DWPalette.t3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let paragraph = drawn.paragraph {
                    Text(paragraph.text)
                        .font(faces.words)
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    AboutCredit(drawn: drawn, faces: faces)
                }
            }
            .padding(AboutDrawn.wholeEdge)
            .frame(width: AboutDrawn.wholeWidth, alignment: .leading)
        }
        .frame(maxHeight: AboutDrawn.wholeMost)
        .fixedSize()
        .presentationBackground(DWPalette.panel)
    }
}
