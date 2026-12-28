"""The redesign's slice R6 (notes/ios.md "The redesign, slice R6: an artist"): an artist's page on the phone as
iArtist.dc.html draws it - flat - and on the Mac as Artist.dc.html does (MacArtistPage) - held to the slice's rules:
every play an existing PlayerModel call made in the tap, Get only on an album nobody holds, the managers' buttons only as
the page offers them (ArtistManage.offered: each by its permission), the Mac's table and toolbar fitting their pages, a
row one element to VoiceOver, and tokens only.

Read from the source, as every test of the app's look is: nothing here builds or runs the app (the builds and the
device checks 559-563 do). Core's rules - Most played's songs once across their pressings, the albums' count, the
chips, Get's rule - are DeadwaxKit's MostPlayedTests and ArtistPageFactsTests."""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"

VIEW = "Artist/ArtistView.swift"
SECTION = "Artist/TopSongsSection.swift"
STRIP = "Phone/PhoneStrip.swift"
MAC_PAGE = "Mac/Artist/MacArtistPage.swift"
MAC_AREA = "Mac/Artist/MacArtist.swift"
PAGES = (VIEW, SECTION, MAC_PAGE)


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_artist_look_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


phone_look = _load("test_ios_phone_look")
fonts = _load("ios_fonts")
bare = phone_look.bare


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def core(name: str) -> str:
    return (CORE / name).read_text(encoding="utf-8")


def body(code: str, opening: str) -> str:
    """What `opening`'s braces hold, the braces with it: `opening` ends at, or just before, its `{`."""
    start = code.index(opening)
    brace = code.index("{", start + len(opening) - 1)
    depth = 0
    for end in range(brace, len(code)):
        depth += {"{": 1, "}": -1}.get(code[end], 0)
        if depth == 0:
            return code[start:end + 1]
    raise AssertionError(f"{opening}: never closed")


def flat(code: str) -> str:
    return re.sub(r"\s+", " ", code)


def number(text: str, name: str) -> float:
    found = re.search(rf"public static let {name}: Double = (\d+)", text)
    assert found, name
    return float(found.group(1))


# ----------------------------------------------------------------------------- the phone: flat, square, tokens

#? everything the artist's page draws on the phone that has a fill or an edge (test_ios_phone_look.py's reading): the
#? rows' hairlines alone - Get's, under it as under the rest of its row, and the song rows' (ArtistRowRule, the phone's
#? row rule). The pair's purple is AlbumPlayPair's (R5's, the primary button), the strip PhoneStrip's (R2's) - each
#? held where it is drawn. James, 25 Nov: "get rid of all the grey boxes". (R10's wider reading) A song you don't
#? have's blank cover, NoteCover's ZStack ground - a picture's place, which keeps its face.
PHONE_DRAWS = {
    VIEW: ["DWRule: DWPalette.rowRule"],
    SECTION: ["DWRule: DWPalette.rowRule", "ZStack: Palette.coverEmpty"],
}


def test_the_phones_artist_page_is_flat():
    found = {}
    for name in (VIEW, SECTION):
        draws = phone_look.drawn(phone_look.phone_path(bare(source(name))))
        if draws:
            found[name] = draws
    assert found == PHONE_DRAWS, found
    # no face on a button but the primary one: the pair is AlbumPlayPair (its Play the purple); every other button a
    # flat one (DWButtonStyle's .normal and .on draw no face on the phone) or plain - none of the system's grey ones
    view = bare(source(VIEW))
    phone = phone_look.phone_path(view)
    assert "AlbumPlayPair(enabled: playable," in phone and "kind: .pri" not in phone and "kind: .danger" not in phone
    for name in (VIEW, SECTION):
        code = phone_look.phone_path(bare(source(name)))
        assert not re.search(r"\.bordered|\.borderedProminent|\bDivider\(\)|\bDWRaised\b|\bDWWell\b|\bPhoneCard\b",
                             code), name
    # (R6's mutation's guard) the matcher finds a face given back to a flat piece of the page
    planted = phone_look.drawn(phone_look.phone_path(bare("x.background(DWPalette.buttonFace)")))
    assert planted == ["background: DWPalette.buttonFace"]


def test_the_phones_artist_page_stays_square():
    # binding 5: "Leave the phone square" - no corner, capsule or shadow of its own on the page; the covers the
    # look's cover shape (square on both devices since 1 Dec - test_ios_square_mac.py; the chip's until then), the
    # picture round as their row's
    for name in (VIEW, SECTION):
        code = phone_look.phone_path(bare(source(name)))
        assert not re.search(r"cornerRadius|RoundedRectangle\(|\bCapsule\b|\.capsule\b|\.shadow\(", code), name
    view = bare(source(VIEW))
    assert body(view, "private struct ArtistAlbumRow: View {").count(".clipShape(DWCorners.coverShape)") == 1
    assert body(view, "private struct ArtistTheirRow: View {").count(".clipShape(DWCorners.coverShape)") == 1
    assert ".clipShape(DWCorners.coverShape)" in body(bare(source(SECTION)), "struct ArtistSongFace<")


def test_the_redrawn_parts_hold_only_tokens():
    # no colour made, by number or by name, no opacity, radius or font of their own, no digits made even - and none of
    # the old palette but the blank under a cover (Palette.coverEmpty, every cover's, CoverImage's and ArchiveCover's)
    left = []
    for name in PAGES:
        code = bare(source(name))
        for what, pattern in (("a colour made", r"\bColor\s*\((?!\))|\bUIColor\b"),
                              ("a colour by number", r"0x[0-9a-fA-F]{6}"),
                              ("an opacity of its own", r"\.opacity\(\s*0?\.[0-9]"),
                              ("a system colour", r"\.foregroundStyle\(\.(primary|secondary|tertiary|red|white)\)"),
                              ("a font of its own", r"\.system\(|Font\.(system|custom)|\.monospaced\(\)"),
                              ("digits made even", r"\.monospacedDigit\(\)"),
                              ("a radius of its own", r"cornerRadius|RoundedRectangle\("),
                              ("the old palette", r"\bPalette\.(?!coverEmpty\b)\w+|(?<!DW)\bCorners\.\w+")):
            if re.search(pattern, code):
                left.append(f"{name}: {what} - {re.search(pattern, code).group(0)}")
    assert not left, left
    assert bare(source(SECTION)).count("Palette.coverEmpty") == 1, "the note's blank cover"


def test_a_readout_beside_words_sits_on_their_baseline():
    # the albums' count beside the heading, a song's plays beside its words, the format beside the chip: the readout
    # face (M PLUS 1 Code since 1 Dec) on the words' first baseline (the fonts' rule)
    section = flat(bare(source(SECTION)))
    head = body(section, "struct ArtistSectionHead<")
    stack = body(head, "HStack(alignment: .firstTextBaseline, spacing: 8)")
    assert ("if let count { Text(count) .font(Typeface.Phone.mono(.extraSmall)) .foregroundStyle(DWPalette.t3) "
            ".lineLimit(1) .accessibilityLabel(spoken ?? count) }") in stack
    count = flat(body(bare(source(VIEW)), "private func albumsHead("))
    #? (A2) spoken with the Singles & EPs switch on as "74 albums, singles and EPs, 7 yours"
    assert ("ArtistSectionHead(words: ArtistWords.albumsHeading, count: ArtistPageFacts.heading(counts), "
            "spoken: ArtistPageFacts.headingSpoken(counts, singles: singles))") in count
    assert "Typeface" not in count, "the count's face is the heading's to set"
    mac = flat(bare(source(MAC_PAGE)))
    held = body(mac, "@ViewBuilder private func held(")
    assert held.count("HStack(alignment: .firstTextBaseline, spacing: 8)") == 2
    assert "Text(format) .font(Typeface.Mac.mono(.label))" in held


# ----------------------------------------------------------------------------- the phone's page, as iArtist draws it

def test_the_phones_page_runs_top_to_foot_as_drawn():
    view = flat(bare(source(VIEW)))
    phone = flat(phone_look.phone_path(body(bare(source(VIEW)), "    var body: some View {")))
    order = [phone.index(part) for part in (
        "phoneHero(managing, lastfm: lastfm, factsRoom: factsAsked || factsRoomFor == taskKey)",
        "plays(rows: mine, online: online, personal: personal)",
        "if !top.isEmpty && topIn { topSongs(top) }", "strip(managing, offered, online: online)",
        "albumsList(shown, choice: choice, albums: albums, online: online, personal: personal)",
        "if let foot = lastfm.foot { lastfmFoot(foot) }")]
    assert order == sorted(order), order
    # the top: who they are on MusicBrainz under the name, for everyone now - their facts asked whoever looks
    hero = body(view, "private func phoneHero(")
    assert "let facts = MBArtistPage.factsLine(model.facts)" in hero
    assert 'if factsRoom || !facts.isEmpty { Text(facts.isEmpty ? " " : facts)' in hero
    assert view.count("await model.theirFacts(client: server.client, online: reachability.online)") == 2
    assert "if Managing.artistManaging(server.access.permissions).any { await model.theirFacts" not in view
    # the pair R5 drew for an album and a playlist, and the line under it held at its height
    plays = body(view, "private func plays(")
    assert "AlbumPlayPair(enabled: playable," in plays and 'Text(line.isEmpty ? " " : line)' in plays
    # the rows on their hairlines: yours the library's tall row with its chevron, theirs with Get or the chevron (each
    # its line's count of lines - two for Most played's plays at the accessibility sizes, A2's review)
    mine = body(view, "private struct ArtistAlbumRow: View {")
    assert "LibraryListRow(title: row.title, line: line, lines: lines)" in mine and "LibraryChevron()" in mine
    theirs = body(view, "private struct ArtistTheirRow: View {")
    assert "LibraryListRow(title: row.title, line: line, lines: lines)" in theirs
    assert "if busy { ProgressView() } else if !get { LibraryChevron() }" in theirs


def test_the_strip_is_studio_only_and_everything_then_the_managers_two():
    view = flat(bare(source(VIEW)))
    strip = body(view, "private func strip(")
    # the tabs once their discography is asked (online, who they are known), the managers' two pushed after them
    assert "let theirs = online ? model.discography : nil" in strip
    assert "let tabs: [ArtistStripPart] = theirs == nil ? [] : [.studio, .everything]" in strip
    assert "let pushes = ArtistStripPart.pushes(offered, known: managing.known)" in strip
    assert "if !tabs.isEmpty || !pushes.isEmpty { PhoneStrip(options: tabs," in strip
    # (R6's review) its tab bar named for what it holds - the switch's two - and Move albums… said in full
    #? (A2) and the Singles & EPs switch after the tabs (tests/test_ios_artist_singles.py)
    assert ("spoken: ArtistPageFacts.Words.studioLabel, pushes: pushes, said: { (part: ArtistStripPart) -> String in "
            "part.said(current: managing.current) }, toggles: toggles,") in strip
    assert "stripLabel" not in core("ArtistPageFacts.swift") and "stripLabel" not in view
    said = body(view, "func said(current: String?) -> String {")
    assert "guard self == .move, let current else { return words } return ArtistManageWords.moveItem(current)" in said
    chose = body(view, "private func chose(")
    assert "theirs.toggleStudio(client: server.client, online: reachability.online)" in chose
    assert "case .images: toolSheet = ArtistToolSheet(kind: .images)" in chose
    assert "case .move: toolSheet = ArtistToolSheet(kind: .move)" in chose
    # PhoneStrip's pushes: buttons after the tabs, never shown chosen, outside the tabs' tab bar - and still one
    # button drawn, so the strip's face (test_the_phone_is_flat's) is unchanged
    phone_strip = flat(bare(source(STRIP)))
    assert "var pushes: [Part] = []" in phone_strip
    assert "let on = toggle ? isOn(option) : option == shown && !pushes.contains(option)" in phone_strip
    tabs = body(phone_strip, "if !options.isEmpty {")
    assert ".accessibilityAddTraits(.isTabBar) .accessibilityLabel(spoken)" in tabs and "ForEach(options" in tabs
    # (R6's review) the tab bar the tabs' alone: one in the strip, the pushes after its block, in no tab bar of their own
    assert phone_strip.count(".isTabBar") == 1 and "ForEach(pushes" not in tabs
    row = body(phone_strip, "private var row: some View {")
    assert row.index("ForEach(pushes") > row.index(tabs) + len(tabs)
    assert phone_strip.count("Button {") == 1
    # a part's words in full where the page gives them: its help and VoiceOver's label, nothing else
    assert "var said: ((Part) -> String)? = nil" in phone_strip
    assert (".accessibilityAddTraits(toggle ? (on ? [.isToggle, .isSelected] : .isToggle) : on ? .isSelected : []) "
            ".modifier(StripPartSaid(words: said?(option)))") in phone_strip
    part = body(phone_strip, "private struct StripPartSaid: ViewModifier {")
    assert "if let words { content .help(words) .accessibilityLabel(words) } else { content }" in part
    # the bar's ••• keeps Which artist is this? alone of the managers' three - never on the Mac's desk, whose toolbar has
    # all three; (pins, 27 Nov) with Pin or Unpin first, and the Pin's bare glyph after it (test_ios_flat_bars)
    menu = body(view, "private func toolsMenu(")
    assert "if offered.who {" in menu and "kind: .images" not in menu and "kind: .move" not in menu
    assert menu.index("if let pinTarget { PinMenuItem(target: pinTarget) }") < menu.index("if offered.who {")
    assert ("if !onDesk { if offered.who || pinTarget != nil { ToolbarItem(placement: .topBarTrailing) { "
            "toolsMenu(offered) } } ToolbarItem(placement: .topBarTrailing) { PinBarGlyph(target: pinTarget) } }") in view
    assert "private var onDesk: Bool { desk != nil && Platform.mac }" in view


def test_the_managers_buttons_only_as_the_page_offers_them():
    # Artist images… and Move albums… - on the phone's strip and the Mac's toolbar - only as ArtistManage.offered says:
    # each by its permission (Managing.artistManaging), deadwax in reach; never for a listener
    view = flat(bare(source(VIEW)))
    pushes = body(view, "static func pushes(_ offered: ArtistManage.Offered, known: Bool) -> [ArtistStripPart] {")
    assert "if offered.images && known { pushes.append(.images) }" in pushes
    assert "if offered.move { pushes.append(.move) }" in pushes
    assert pushes.count("pushes.append(") == 2
    offered = body(view, "private func offered(")
    assert "ArtistManage.offered(may: managing.may, online: online, gone: model.gone," in offered
    assert "let may = Managing.artistManaging(server.access.permissions)" in body(view, "private func managing(")
    mac = flat(bare(source(MAC_PAGE)))
    tools = body(mac, "@ViewBuilder private func tools(_ fit: Fit) -> some View {")
    full = tools[tools.index("case .full:"):tools.index("case .folded, .tight:")]
    assert "if desk.offered.images { Button(ArtistPageFacts.Words.images.titled) { desk.tool(.images) }" in full
    # (R6's review) Artist images… dimmed until their folder is known - the sheet asks by it - in the toolbar and the •••
    images = body(full, "if desk.offered.images {")
    assert images.endswith(".buttonStyle(DWButtonStyle()) .disabled(!desk.managing.known) }"), images
    assert "if desk.offered.move, let current = desk.managing.current { Button(ArtistPageFacts.Words.moveAlbums.titled)" in full
    assert "if desk.offered.who { Button(ArtistManageWords.whoItem) { desk.tool(.who) }" in full
    assert full.count("desk.tool(") == 3
    # (pins, 27 Nov) and Pin last, for anyone - folded, in the ••• (toolItems' first)
    assert full.rstrip().endswith("MacPinButton(target: pinTarget)")
    #? (A4b, moved by intent - App Design's third fit) folded and tightest one case, the tightest's ••• the switches
    #? first (tests/test_ios_artist_find_mac.py)
    folded = tools[tools.index("case .folded, .tight:"):]
    assert "if desk.offered.any || pinTarget != nil || (fit == .tight && desk.theirs != nil) { Menu { if fit == .tight " \
        "{ switchItems } toolItems }" in folded
    items = body(mac, "@ViewBuilder private var toolItems: some View {")
    assert items.count("if desk.offered.") == 3 and items.count("desk.tool(") == 3
    assert body(items, "if desk.offered.images {").endswith("{ desk.tool(.images) } .disabled(!desk.managing.known) }")
    # Move albums… in full where the toolbar's words are short: its help and VoiceOver's label
    move = body(full, "if desk.offered.move, let current = desk.managing.current {")
    assert ".help(ArtistManageWords.moveItem(current)) .accessibilityLabel(ArtistManageWords.moveItem(current))" in move
    # and Core's rule: each by its permission (ArtistManageTests run it)
    manage = flat(core("ArtistManage.swift"))
    rule = body(manage, "public static func offered(")
    assert "guard online, !gone else { return Offered(images: false, who: false, move: false) }" in rule
    assert "images: may.images &&" in rule and "who: may.whichArtist &&" in rule and "move: may.move &&" in rule


def test_get_is_only_on_an_album_nobody_holds_and_opens_the_album_you_dont_have():
    rule = flat(body(core("ArtistPageFacts.swift"),
                     "public static func offersGet(_ row: MBArtistPage.Row, mayGet: Bool) -> Bool {"))
    assert rule == ("public static func offersGet(_ row: MBArtistPage.Row, mayGet: Bool) -> Bool { mayGet && "
                    "row.held == false }")
    view = flat(bare(source(VIEW)))
    listed = body(view, "private func albumsList(")
    assert ("get: ArtistPageFacts.offersGet(other, mayGet: server.access.can(.request)), "
            "busy: theirs?.opening == other.key)") in listed
    assert "theirs?.open(other, client: server.client, online: reachability.online, navigation: navigation)" in listed
    theirs = body(view, "private struct ArtistTheirRow: View {")
    assert theirs.count("if get && !busy {") == 2, "the button and VoiceOver's action"
    # (Title Case, 2 Dec) the button drawn titled, VoiceOver's action as it was
    assert theirs.count("Button(ArtistPageFacts.Words.get.titled, action: open)") == 1
    assert theirs.count("Button(ArtistPageFacts.Words.get, action: open)") == 1
    # an album of yours has none: its row and its Mac row's buttons draw no Get
    assert "Words.get" not in body(view, "private struct ArtistAlbumRow: View {")
    mac = flat(bare(source(MAC_PAGE)))
    buttons = body(mac, "@ViewBuilder private func buttons(")
    yours = buttons[buttons.index("case .yours(let mine):"):buttons.index("case .theirs(let other):")]
    assert "Words.get" not in yours
    other = buttons[buttons.index("case .theirs(let other):"):]
    assert ("} else if ArtistPageFacts.offersGet(other, mayGet: desk.mayGet) { Button(ArtistPageFacts.Words.get.titled) "
            "{ open(row) }") in other
    assert "} else { Button(ArtistPageFacts.Words.open.titled) { open(row) }" in other
    # (R6's review) only for someone who may get albums - the request permission, as the album you don't have and
    # Requests hide Get without it: on the phone the row's chevron, on the Mac its Open, and the band's "10 more to get"
    # with it; every call of the rule, on both devices, says who is asking
    assert "mayGet: server.access.can(.request), rows: shown.rows," in body(view, "private func artistDesk(")
    # (A4a) and the page's own search's albums found, the same rows with the same rule
    found = body(view, "private func findResults(")
    assert ("get: ArtistPageFacts.offersGet(other, mayGet: server.access.can(.request)), "
            "busy: theirs?.opening == other.key)") in found
    calls = re.findall(r"offersGet\(([^()]*(?:\([^()]*\))?[^()]*)\)", view + mac)
    assert len(calls) == 4 and all("mayGet: " in call and "mayGet: true" not in call for call in calls), calls
    assert "ArtistPageFacts.chips(counts, mayGet: desk.mayGet)" in body(mac, "private func band(")
    assert "let get = ArtistPageFacts.offersGet(other, mayGet: desk.mayGet)" in body(mac, "private func voice(")
    assert "case .theirs(let other): desk.openTheirs(other)" in body(mac, "private func open(_ row: ArtistJoin.Row) {")


# ----------------------------------------------------------------------------- plays

def test_every_play_is_an_existing_call_in_the_tap():
    view = bare(source(VIEW))
    for opening, call in (("private func play(shuffle: Bool, online: Bool, offlineAlbums: [Album]) {",
                           "player.play(artist: albums, shuffle: shuffle)"),
                          ("private func playAlbum(_ id: String, online: Bool) {",
                           "player.play(songs: playable.songs, album: playable.album, at: 0)")):
        part = body(view, opening)
        assert call in part and "await" not in part and "Task" not in part, opening
    found = body(view, "private func playableAlbum(")
    assert "await" not in found and "Task" not in found
    # the desk's calls are the page's own, nothing between
    desk = flat(body(view, "private func artistDesk("))
    for call in ("play: { play(shuffle: false, online: online, offlineAlbums: offlineAlbums) }",
                 "shuffle: { play(shuffle: true, online: online, offlineAlbums: offlineAlbums) }",
                 "playAlbum: { (id: String) -> Void in playAlbum(id, online: online) }"):
        assert call in desk, call
    # a top song's tap (the phone's row) - the list in hand, from the row, nothing awaited
    row = body(bare(source(SECTION)), "struct TopSongRow: View {")
    tap = body(row, "private func play() {")
    assert "TopSongs.play(all, from: row.rank, playable:" in tap and "player.play(playlist: plan.songs, at: plan.at, picked: true)" in tap
    assert "await" not in tap and "Task" not in tap
    assert flat(row).count("Button { play() }") == 1
    # and the Mac's, ArtistView's own: a top song's (as TopSongRow's) and a most-played one's
    for opening, plan in (("private func playTop(_ rows: [TopSongs.Row], from row: TopSongs.Row) {",
                           "TopSongs.play(rows, from: row.rank, playable:"),
                          ("private func playMost(_ rows: [MostPlayedSongs.Row], from row: MostPlayedSongs.Row) {",
                           "MostPlayedSongs.play(rows, from: row.rank, playable:")):
        tap = body(view, opening)
        assert plan in tap and "player.play(playlist: plan.songs, at: plan.at, picked: true)" in tap, opening
        assert "await" not in tap and "Task" not in tap, opening
    for call in ("playTop: { (rows: [TopSongs.Row], row: TopSongs.Row) -> Void in playTop(rows, from: row) }",
                 "openTop: { (row: TopSongs.Row) -> Void in openTop(row) }",
                 "playMost: { (rows: [MostPlayedSongs.Row], row: MostPlayedSongs.Row) -> Void in playMost(rows, from: row) }"):
        assert call in desk, call
    # the Mac's toolbar and its rows call the desk's, nothing between
    mac = flat(bare(source(MAC_PAGE)))
    assert "Button(action: desk.play) {" in mac and "Button(ShuffleWords.shuffle.titled, action: desk.shuffle)" in mac
    assert "Button { desk.playAlbum(mine.albumId) } label:" in mac
    top = body(mac, "private func openTop(_ row: TopSongs.Row) {")
    assert "case .have(let song, _): guard plays(song) else { return } desk.playTop(desk.top, row)" in top
    assert "case .missing: desk.openTop(row)" in top and "case .waiting, .unknown: return" in top
    most = body(mac, "private func openMost(_ row: MostPlayedSongs.Row) {")
    assert "guard plays(row.song) else { return } desk.playMost(desk.mostPlayed, row)" in most
    for opened in (top, most):
        assert "await" not in opened and "Task" not in opened
    assert "open: { (line: TopLine) -> Void in openTop(line.row) }" in mac
    assert "open: { (row: MostPlayedSongs.Row) -> Void in openMost(row) }" in mac


# ----------------------------------------------------------------------------- the Mac's page

def test_the_macs_artist_is_drawn_by_the_phones_page():
    area = flat(bare(source(MAC_AREA)))
    assert "case .artist(let artist): ArtistView(route: artist, desk: MacArtistPage.init(desk:))" in area
    view = flat(bare(source(VIEW)))
    assert ("if let desk, Platform.mac { desk(artistDesk(rows: rows, shown: shown, choice: choice, similar: similar, "
            "albums: albums, mine: mine,") in view
    assert "extension ArtistView where Desk == EmptyView {" in view
    #? (27 Dec) the phone's page may be opened by ArtistOpener, its wait then spent (`ownedWaited`): still no desk
    assert "init(route: ArtistRoute, ownedWaited: Bool = false) { self.route = route desk = nil" in view
    # the page's one sheet and one pull, its asks, all ArtistView's: the Mac's page asks nothing itself
    mac = flat(bare(source(MAC_PAGE)))
    for asked in ("await", "Task", ".task", "client.", ".appSheet", ".pullToRefresh"):
        assert asked not in mac, asked


def test_the_macs_band_toolbar_and_status():
    mac = flat(bare(source(MAC_PAGE)))
    band = body(mac, "private func band(")
    for part in ("ArtistHeroPicture(managing: desk.managing, coverArt: model.coverArt, side: Drawn.picture,",
                 "Text(model.name) .font(Typeface.Mac.text(.h1).weight(.bold))",
                 "let facts = MBArtistPage.factsLine(model.facts)",
                 "ForEach(ArtistPageFacts.chips(counts, mayGet: desk.mayGet)) { (chip: ArtistPageFacts.Chip) in "
                 "DWChip(words: chip.words, tone: chip.yours ? .good : .plain) }"):
        assert part in band, part
    drawn = flat(body(bare(source(MAC_PAGE)), "    enum Drawn {"))
    assert "static let band: CGFloat = 132" in drawn and "static let picture: CGFloat = 88" in drawn
    tools = body(mac, "@ViewBuilder private func tools(_ fit: Fit) -> some View {")
    #? (A4b, moved by intent - App Design's third fit) the switches in the toolbar in every fit but the tightest, which
    #? folds them into its ••• (tests/test_ios_artist_find_mac.py)
    #? (One artist page on the Mac, 14 Dec, moved by intent) the groove only beside Play and Shuffle - an artist's of
    #? the library (tests/test_ios_mac_one_artist_page.py)
    assert ("if let theirs = desk.theirs, fit != .tight { if desk.library { MacGroove() } "
            "DWSegmented(options: [true, false],") in tools
    assert "set: { (studio: Bool) -> Void in desk.studio(studio) }), spoken: ArtistPageFacts.Words.studioLabel" in tools
    #? (A4b's fix round, moved by intent - App Design's Q3 re-ruled (a)) the three fits in an HStack with the artist's
    #? own search box, one, after them (tests/test_ios_artist_find_mac.py)
    assert ("HStack(spacing: 6) { ViewThatFits(in: .horizontal) { tools(.full) tools(.folded) tools(.tight) } "
            "if boxShown { MacArtistFindBox(") in mac
    # (U5c's review) and the discography's order while nothing else names it (test_ios_mac_columns.py's
    # test_an_order_out_of_sight_is_named_after_the_status_bars_own_items) - (A4b, moved by intent) what the box found
    # in their place while it holds words
    assert ("} ?? ArtistPageFacts.status(counts, songs: desk.songs) + "
            "unseenOrder))") in mac
    # the page's order under the band: (T1) Top Songs in its one place, the discography, Most played
    page = body(mac, "@ViewBuilder private var page: some View {")
    order = [page.index(part) for part in ("if !desk.top.isEmpty { topSongs }", "discography",
                                           "if !desk.mostPlayed.isEmpty { mostPlayed }")]
    assert order == sorted(order)


def test_the_macs_discography_takes_the_row_size_and_fits_its_pages():
    mac = flat(bare(source(MAC_PAGE)))
    table = body(mac, "@ViewBuilder private var discography: some View {")
    #? (U5a) its rules drag and its columns hide, kept on this Mac as one list for every artist - (U5c) and it sorts
    #? from its header (tests/test_ios_mac_columns)
    assert ("MacColumnList(columns: Self.columns, rows: rows, controls: [Self.buttonsColumn], voice: { (row: "
            "ArtistJoin.Row) -> MacRowVoice in voice(row) }, flow: flow(.discography), key: \" \", "
            "hideable: true, sort: listSort, selected: $selected,") in table
    # (R6's review) "Albums" over it, the phone's heading: a row whose end is (since A2) the albums' order
    # (tests/test_ios_lastfm_a2.py holds the pop-up)
    assert "if !rows.isEmpty || desk.theirs != nil { albumsHead }" in table
    assert ("private var albumsHead: some View { let mac = self.mac let choice = macChoice(mac) return "
            "sectionHead(ArtistWords.albumsHeading) { DWPopUp(") in mac
    head = body(mac, "private func sectionHead<")
    #? (A4b, moved by intent) a heading titled whole, or (the search's two) titled already with the words as typed
    assert "HStack(alignment: .firstTextBaseline, spacing: 8) { Text(asIs ? words : words.titled)" in head
    assert "Spacer(minLength: 0) trailing() }" in head
    assert ".frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))" in body(mac, "private func cell(")
    assert "@Environment(\\.macRowSize) private var rowSize" in source(MAC_PAGE)
    # the columns: Album and In your library flexible, Year, (A2) Type, Songs and the buttons fixed
    columns = flat(source(MAC_PAGE))
    columns = columns[columns.index("static let columns = ["):columns.index("]", columns.index("static let columns = ["))]
    assert re.findall(r"width: \.(\w+)", columns) == ["flexible", "fixed", "fixed", "fixed", "flexible", "fixed"]
    drawn = body(bare(source(MAC_PAGE)), "    enum Drawn {")
    every = [float(re.search(rf"static let {name}: Double = (\d+)", drawn).group(1))
             for name in ("year", "type", "songs", "actions")]
    assert every == [56, 120, 60, 140]
    #? R6's three, which the narrowest page below was laid for - Type hidden (View > Columns) gives them back
    fixed = [every[0], every[2], every[3]]
    look, frame = core("MacLook.swift"), core("MacFrame.swift")
    sidebar, dock = number(look, "sidebarWidth"), number(look, "panelWidth")
    opening, smallest = number(frame, "openingWidth"), number(frame, "smallestWidth")
    column, web = number(frame, "columnMin"), number(frame, "panelWidth")
    narrowest = column - sidebar - max(dock, web) - 1
    assert (opening - sidebar, smallest - sidebar, narrowest) == (1060, 660, 589)
    # each flexible column keeps its widest chip and its 10 either side, on the narrowest page - nothing sideways
    flexible = (narrowest - sum(fixed)) / 2
    chip = max(fonts.words(words, 11.5, "semibold") + 2 * 7 for words in ("In your library", "In the collection"))
    assert chip + 2 * 10 <= flexible, (chip, flexible)
    #? (A2) with Type shown (120, as ArtistSingles.dc.html draws it) the chip keeps its room at the smallest window -
    #? and at the opening one - but not with the side panel open beside the smallest (589: 106.5 each, under the
    #? collection's chip of 125): notes/ios.md "Singles & EPs on the artist page (A2)", Not verified, for App Design
    for page in (opening - sidebar, smallest - sidebar):
        assert chip + 2 * 10 <= (page - sum(every)) / 2, page
    assert (narrowest - sum(every)) / 2 < chip + 2 * 10
    #? (Singles & EPs' fix round, App Design's ruling) ...where the chip - whole by its own `.fixedSize()` - is CUT at its
    #? cell's edge (the column less its 10 either side), not drawn on toward Play: the page's cell takes the whole width
    #? MacColumnList offers it and clips there (no diff in MacColumnList or DWChip). At 589 the collection's chip shows
    #? 86.5 of its 105.1 - before, it ran 8.6 past its column
    cell = flat(body(mac, "private func cell(_ row: ArtistJoin.Row"))
    assert "case 4: inYourLibrary(row) .frame(maxWidth: .infinity, alignment: .leading) .clipped() default:" in cell
    assert ".lineLimit(1) .fixedSize()" in flat(bare(source("Look/DWChip.swift")))
    shown = (narrowest - sum(every)) / 2 - 2 * 10
    assert (round(shown, 1), round(chip, 1), round(chip - (shown + 10), 1)) == (86.5, 105.1, 8.6)
    # the buttons column: Play (its glyph and 4) and Open, 6 apart, at .btn.sm's 12 with 8 either side - or Get, or
    # Open - in its 10 either side
    # (the chip's words: Whose.heldLabel's, its phrases capitalised)
    whose = core("Whose.swift")
    assert 'inYourLibrary = "in your library"' in whose and 'inTheCollection = "in the collection"' in whose
    button = lambda words: fonts.words(words, 12, "medium") + 2 * 8  # noqa: E731
    assert button("Play") + 14 + 6 + button("Open") + 2 * 10 <= every[3]
    assert button("Get") + 2 * 10 <= every[3]
    #? (A2) Type's widest word ("Remix single", "Live album") and its 10 either side in its 120
    assert max(fonts.words(words, 13, "regular") for words in ("Remix single", "Remix album", "Live single",
                                                              "Compilation")) + 2 * 10 <= every[1]


def test_the_macs_top_songs_and_most_played_take_the_row_size_and_fit():
    mac = flat(bare(source(MAC_PAGE)))
    top = body(mac, "private var topSongs: some View {")
    #? (U5a) each its own list in what's kept - its rules drag, nothing hides
    assert ("MacColumnList(columns: Self.topColumns, rows: lines, flow: flow(.top), key: \" \", "
            "selected: $selectedTop,") in top
    assert "LastfmCredit(lastfmPage: desk.model.lastfm?.url, font: Typeface.Mac.text(.small)," in top
    most = body(mac, "private var mostPlayed: some View {")
    assert ("MacColumnList(columns: Self.mostColumns, rows: desk.mostPlayed, flow: flow(.most), key: \" \", "
            "selected: $selectedMost,") in most
    assert ("SongRightClick(menu: QueueMenuRequest(pick: QueuePick.song(row.song, of: row.album), album: row.album))"
            in most)
    cover = body(mac, "private func songCover(")
    assert ".frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))" in cover
    # a top song's right-click its •••, for one you have alone
    line = body(mac, "private struct TopLine: Identifiable {")
    assert "guard case .have(let song, let album) = row.kind else { return nil }" in line
    # the columns: the rank, the song and its album sharing what's left - Most played's Plays at the end
    columns = flat(source(MAC_PAGE))
    top_columns = columns[columns.index("static let topColumns = ["):columns.index("static let mostColumns")]
    assert re.findall(r"width: \.(\w+)", top_columns) == ["fixed", "flexible", "flexible"]
    assert ("static let mostColumns = topColumns + [MacListColumn(title: MacAlbumFacts.Words.plays, "
            "width: .fixed(Drawn.plays), key: \"plays\")]") in columns
    drawn = body(bare(source(MAC_PAGE)), "    enum Drawn {")
    rank, plays = (float(re.search(rf"static let {name}: Double = (\d+)", drawn).group(1)) for name in ("number", "plays"))
    assert (rank, plays) == (46, 70)
    look, frame = core("MacLook.swift"), core("MacFrame.swift")
    narrowest = number(frame, "columnMin") - number(look, "sidebarWidth") - max(number(look, "panelWidth"),
                                                                              number(frame, "panelWidth")) - 1
    # beside the panel, each of the two shared columns keeps a cover and some of its words, nothing sideways
    assert (narrowest - rank - plays) / 2 >= 160
    # the plays a readout, spoken as words
    cell = body(mac, "private func mostCell(")
    assert "Text(row.playsWords) .font(Typeface.Mac.mono(.small))" in cell
    assert ".accessibilityLabel(ArtistPageFacts.Words.plays(row.plays))" in cell
    # a cover in a table's row rides on its title: beside it in a centred stack, never in a cell of its own (the
    # fonts' rule, test_ios_readout_rows.py's test_a_tables_cover_rides_on_its_title, for this page's three builders)
    # (U7a) each cover told its album, for the viewer its click opens
    for builder, stack in (("private func topCell(", "HStack(spacing: 8) { songCover(Self.cover(row), "
                            "album: Self.album(row)?.name ?? \"\", artist: Self.album(row)?.artist ?? \"\") Text(row.title)"),
                           ("private func mostCell(", "HStack(spacing: 8) { songCover(row.album.coverArt, "
                            "album: row.album.name ?? \"\", artist: row.album.artist ?? \"\") Text(row.title)"),
                           ("private func cell(_ row: ArtistJoin.Row", "HStack(spacing: 8) { cover(row) .frame(")):
        cells = body(mac, builder)
        assert stack in cells, builder
        assert len(re.findall(r"(?<![\w.])(?:songCover|cover)\(", cells)) == 1, builder
    assert re.search(r"Text\(ArtistPageFacts\.title\(row\)\)", body(mac, "private func cell(_ row: ArtistJoin.Row"))


def test_the_macs_toolbar_folds_to_every_page():
    # the toolbar as drawn: Play (its glyph and 6), Shuffle, the groove, Studio only | Everything, and the managers'
    # three; folded, the three in a ••• - 6 apart, 12 in either side, .btn's 12.5 with 11 either side, .seg.lg's 10
    words = flat(core("ArtistPageFacts.swift"))
    studio = re.search(r'public static let studioOnly = MBArtistPage\.studioOnly', words)
    assert studio
    studio_words = re.search(r'public static let studioOnly = "([^"]+)"', core("MBArtist.swift")).group(1)
    everything = re.search(r'public static let everything = "([^"]+)"', words).group(1)
    manage = core("ArtistManageFlow.swift")
    images = re.search(r'public static let imagesItem = "([^"]+)"', manage).group(1).replace("\\u{2026}", "…")
    who = re.search(r'public static let whoItem = "([^"]+)"', manage).group(1)
    move = re.search(r'public static let moveAlbums = "([^"]+)"', words).group(1).replace("\\u{2026}", "…")
    control = 12.5
    button = lambda text: fonts.words(text, control, "medium") + 2 * 11  # noqa: E731
    parts = {
        "play": fonts.words("Play", control, "semibold") + 14 + 6 + 2 * 11,
        "shuffle": button("Shuffle"),
        "groove": 2 + 2 * 5,
        "segments": sum(fonts.words(w, control, "semibold") + 2 * 10 for w in (studio_words, everything)) + 2,
        # (pins, 27 Nov) and Pin, at its widest ("Pinned"), 6 after them
        "tools": button(images) + button(move) + button(who) + 2 * 6 + 6 + button("Pinned"),
        "more": button("•••"),
    }
    #? (Singles & EPs' fix round) and the Singles & EPs checkbox after the switch, in both fits: 6 more before it, its
    #? box (DWCheckMark's 13), 6, and its words at the field's 13 - read from the page and the checkbox
    singles_words = re.search(r'public static let singlesAndEPs = "([^"]+)"', core("MBArtist.swift")).group(1)
    checkbox = flat(bare(source("Look/DWCheckbox.swift")))
    assert "private static let macBox: CGFloat = 13" in checkbox and "HStack(spacing: 6) { DWCheckMark(on: on)" in checkbox
    assert "case .field: return .base" in source("Shared/Typeface.swift")
    tools = flat(body(flat(bare(source(MAC_PAGE))), "@ViewBuilder private func tools(_ fit: Fit) -> some View {"))
    assert ("DWCheckbox(words: ArtistPageFacts.Words.singlesAndEPs.titled, on: Binding(get: { theirs.singlesOn }, "
            "set: { (_: Bool) -> Void in desk.singles() })) .fixedSize() .padding(.leading, 6)") in tools
    parts["singles"] = 6 + 13 + 6 + fonts.words(singles_words, 13, "regular")
    #? (A4b, moved by intent) and the artist's own search's box, its 250 whole - (A4b's fix round, App Design's Q3
    #? re-ruled (a)) one, after the fits in the toolbar's HStack, 6 apart: each fit is offered the toolbar less the box
    #? and its gap, so the toolbar's whole is the fit's plus the box's, the same totals as with the box in each fit
    find = flat(bare(source("Mac/Artist/MacArtistFind.swift")))
    assert "static let box: CGFloat = 250" in find and ".frame(width: MacArtistFindDrawn.box) }" in find
    parts["box"] = 250
    assert ("MacPage { HStack(spacing: 6) { ViewThatFits(in: .horizontal) { tools(.full) tools(.folded) tools(.tight) } "
            "if boxShown { MacArtistFindBox(") in flat(bare(source(MAC_PAGE)))
    assert "MacArtistFindBox" not in tools

    def fit_width(fit: str, singles: bool = True) -> float:
        # (A4b, App Design's third fit) the tightest: Play, Shuffle and the •••, the switches in it
        drawn = [parts["play"], parts["shuffle"]]
        if fit != "tight":
            drawn += [parts["groove"], parts["segments"]] + ([parts["singles"]] if singles else [])
        drawn += [parts["tools"] if fit == "full" else parts["more"]]
        return sum(drawn) + 6 * (len(drawn) - 1)

    def toolbar(fit: str, singles: bool = True, box: bool = True) -> float:
        # the fit, then (while the box shows) its gap and the box; 12 in either side
        return fit_width(fit, singles) + ((6 + parts["box"]) if box else 0) + 2 * 12

    look, frame = core("MacLook.swift"), core("MacFrame.swift")
    sidebar, dock = number(look, "sidebarWidth"), number(look, "panelWidth")
    column, web = number(frame, "columnMin"), number(frame, "panelWidth")
    opening = number(frame, "openingWidth")
    beside = column - sidebar - max(dock, web) - 1
    # every control in reach on each: (A4b) folded in a window as it opens - as drawn only in a wider one (check 1092) -
    # and beside a side panel's column the tightest fit, the folded one not fitting there with the box
    assert toolbar("folded") <= opening - sidebar < toolbar("full"), toolbar("folded")
    assert toolbar("tight") <= beside < toolbar("folded"), toolbar("tight")
    #? the checkbox's 115: the whole toolbar wanted 938 where it wanted 823, so the managers' three folded into the •••
    #? in windows from about 1043 to 1158 (the sidebar's 220 beside it, no side panel) where they used to show - before
    #? the box
    assert (round(toolbar("full", box=False)), round(toolbar("folded", box=False)),
            round(toolbar("full", singles=False, box=False))) == (938, 521, 823)
    assert (round(toolbar("full", singles=False, box=False) + sidebar), round(toolbar("full", box=False) + sidebar)) == (
        1043, 1158)
    #? (A4b) with the box: as drawn 1194 (a window 1414 wide with the sidebar), folded 777, the tightest 460 (beside the
    #? panel's 589)
    assert (round(toolbar("full")), round(toolbar("folded")), round(toolbar("tight")), round(beside)) == (
        1194, 777, 460, 589)
    assert round(toolbar("full") + sidebar) == 1414
    mac = flat(bare(source(MAC_PAGE)))
    assert ("case .folded, .tight: if desk.offered.any || pinTarget != nil || (fit == .tight && desk.theirs != nil) { "
            "Menu { if fit == .tight { switchItems } toolItems } label: { Image(systemName: \" \") }") in mac
    assert ".accessibilityLabel(ArtistManageWords.more)" in mac


def test_most_played_is_each_song_once_from_the_albums_in_hand():
    view = flat(bare(source(VIEW)))
    most = body(view, "private func mostPlayed(")
    assert "guard !(online && model.answer == nil)," in most
    assert "TopSongs.library(order: ArtistPage.playOrder(mine), asks: model.asks, online: online," in most
    assert "return MostPlayedSongs.rows(library.albums)" in most
    assert "mostPlayed: mostPlayed(mine, online: online)," in body(view, "private func artistDesk(")
    # Core: one row per song (LastfmMatch.key, Top Songs' own), its plays its most-played take's, never a sum
    rule = flat(body(core("MostPlayed.swift"), "public static func rows(_ albums: [Album]) -> [Row] {"))
    assert "LastfmMatch.key(" in rule and "+=" not in rule and "reduce" not in rule


# ----------------------------------------------------------------------------- (R6's review) the facts line, the Mac's lists

def test_the_facts_line_keeps_its_room_once_asked():
    # who they are asked (an MBID, deadwax in reach) or in hand: the line under the name drawn from then on, blank until
    # it comes - and kept for the page's life, so a late line, or none, never moves Play
    rule = flat(body(core("ArtistPageFacts.swift"), "public static func holdsFacts("))
    assert "facts != nil || (online && MBID.of(mbid) != nil)" in rule
    view = flat(bare(source(VIEW)))
    assert view.count("ArtistPageFacts.holdsFacts(") == 1
    assert "let factsAsked = ArtistPageFacts.holdsFacts(mbid: mbid, online: online, facts: model.facts)" in view
    assert view.count("phoneHero(managing, lastfm: lastfm, factsRoom: factsAsked || factsRoomFor == taskKey)") == 1
    assert (".onChange(of: factsAsked, initial: true) { (_: Bool, asked: Bool) -> Void in if asked && factsRoomFor != "
            "taskKey { factsRoomFor = taskKey } }") in view
    hero = body(view, "private func phoneHero(")
    line = body(hero, "if factsRoom || !facts.isEmpty {")
    assert 'Text(facts.isEmpty ? " " : facts)' in line and ".accessibilityHidden(facts.isEmpty)" in line
    assert hero.count("Text(facts") == 1, "the one line, its room and its words"


#? (R6's review) MacColumnList's parts every other list draws through, digested as at 31cab12d (R1c, before R6): the
#? box - the body until R6's review, now `box` - the header, a heading's row, and a row's drawing up to its hit shape.
#? Identical, so Albums, Artists, Playlists, an album's songs and a playlist's draw as before; a change to one is a
#? change to every list, said in its commit. (Title Case, 2 Dec: the header titles its column headings.) (U4b) The row's
#? drawing reads `filled` for the selection's look - `on`, the row selected, for every list that asks no `ticks` - and
#? draws the cursor's edge alone (`else if on`) only where `filled` and `on` can differ, a page with its own ticks (Tags):
#? so every other list draws as before (test_every_other_list_draws_as_before holds `filled` to that). (Speed B, 4 Dec)
#? The box reads its lines, its keys' rows, its stripes and each row's place from the layout it builds once for its rows
#? (Core's MacTable.Layouts) rather than making them in body - the lines, the stripes and the rows drawn the same
#? (MacTableLayoutTests' theLayoutIsTheListAsItWasDrawnInBody), the header, a heading and the row's drawing untouched:
#? re-pinned at that change alone (tests/test_ios_speed_b.py holds the box's new lines). (Columns that drag, U5a, 4 Dec)
#? The box, the header and the row's drawing draw the columns a list shows at the widths it keeps (MacColumnFit) - with
#? no `key`, every column at MacTable.widths as before (MacColumnsTests' withNothingKeptTheFitIsMacTablesAsBefore) - the
#? header each column's own VoiceOver element with its rules lit and dragged (answers 16 and 19): re-pinned at that
#? change, said in its commit as a change to every list (tests/test_ios_mac_columns.py holds the new parts). (U5a's
#? review, 4 Dec) The box letting go of a sort's click whose order left the rows as they were, and the header's rules lit
#? only where they drag: re-pinned at that change (tests/test_ios_mac_columns.py holds both). (The Mac's keys, U6a,
#? 4 Dec) The box's ground under its last row on a list that lets go (a plain click there deselects), its type to select,
#? its Find's hand-over and its selection known to Escape: the box alone re-pinned, the header, a heading and the row's
#? drawing untouched - and nothing on a list that passes none of the three (tests/test_ios_mac_keys.py holds the new
#? lines, and test_ios_speed_b.py that none of them makes a layout). (The Mac's pointer, U6b, 4 Dec) The row's drawing:
#? a row neither selected nor ticked draws its ground through MacRowGround - the stripe on a striped row, as before, and
#? the pointer's faint ground in its place while the pointer is over it (.row:hover) - in place of the stripe drawn
#? inline: the line alone re-pinned (its pin before, 709c839d70535c81), the box, the header and a heading untouched
#? (tests/test_ios_mac_pointer.py holds the ground, and test_ios_speed_b.py that the pointer makes no layout). (Its review,
#? 4 Dec) The box re-pinned on purpose: `pointer.clear()` before each of its three `proxy.scrollTo` (a selection brought
#? into view, Row Size, a header's sort) - rows the list moves itself send no scroll event, so the pointer's light lets go
#? there; nothing else in the box changed (its pin before, 9980d2d35046ae04; test_ios_mac_pointer.py's
#? test_a_row_the_list_moves_itself_lets_go holds the three). (Requests on the shared list, U6c-1, 5 Dec) The box and
#? the row's drawing re-pinned on purpose, the header and a heading untouched. The box: `pointer.clear()` first in its
#? `.onChange(of: layout.ids)` - every list's, App Design's answer 10: rows that come, go or move with no scroll (Find
#? narrowing, a new answer) let the pointer's light go, MacHover writing only while a row is lit - and
#? `.modifier(MacListSideways(laid: scrollsAtLeast ? fit.total : nil, ...))`, the content itself on every list that
#? asks no `scrollsAtLeast` (its pin before, 97b6518024ce93e1). The row's drawing: its height `rowHeight ??
#? rowSize.rowHeight`, then `.modifier(MacRowBelow(asked: below != nil, ...))` and `.modifier(MacRowDims(dims:
#? dimmed?(row)))` - each the content itself, and View > Row Size's height, on every list that asks no `rowHeight`,
#? `below` or `dimmed` (its pin before, ff26b972843f21d2). Only Requests asks any of them (the loop below), and each
#? hook's default was mutated in turn and caught (the commit says by which test). (Search's columns, U6c-2, 5 Dec) The
#? header moved, line for line, into MacColumnHeader.swift - shared there so Search's table, which keeps its own drawing
#? of its rows, takes the very same header - and is digested there: the same digest as before the move (its body
#? untouched, `private` dropped from its declaration alone), the box, a heading and the row's drawing untouched in
#? MacColumnList (tests/test_ios_mac_columns.py holds the forwarders that keep the box's and the section's lines as they
#? were, and every moved part's lines where they are now).
COLUMN_LIST = "Mac/Components/MacColumnList.swift"
COLUMN_HEADER = "Mac/Components/MacColumnHeader.swift"
# (Mac Sources on the page, S2) the box's two new lines, `&& tabShown` in its hold on Escape and the keyboard let go as
# `tabShown` turns false: `dockTabShown` is true outside a DockLayer and never changes, so every list there draws and
# holds as before (its pin before, 1ce8671c1435fd79) - test_ios_mac_get_sources.py's
# test_a_list_kept_hidden_holds_no_escape_and_no_keys - (slice B's review) and `shown: tabShown` on its MacColumnsShowing,
# View > Columns its only while shown: outside a DockLayer `tabShown` is true and never changes, so the box registers
# on appearing and goes on disappearing as before (its pin before, aba380aba437c0e7) - test_ios_mac_columns.py's
# test_view_columns_is_the_list_in_fronts
COLUMN_LIST_PARTS = {"box": "27b0224a56e41c37", "header": "7554cabcb295eae1", "heading": "0a5ad7e6350d6dee",
                     "line": "866679aa6ceb25ea"}


def column_list_parts(text: str, header: str) -> dict:
    import hashlib
    code = phone_look.bare(text)
    shared = phone_look.bare(header)

    def inner(opening: str, within: str = code) -> str:
        whole = body(within, opening)
        return whole[whole.index("{", len(opening) - 1) + 1:-1]

    def digest(part: str) -> str:
        return hashlib.sha256(re.sub(r"\s+", " ", part.replace("@ViewBuilder", "")).strip().encode("utf-8")).hexdigest()[:16]

    line = code[code.index("private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {"):]
    line = line[:line.index(".contentShape(Rectangle())") + len(".contentShape(Rectangle())")]
    return {"box": digest(inner("    @ViewBuilder private var box: some View {")),
            "header": digest(inner("    func header(_ fit: MacColumnFit) -> some View {", shared)),
            "heading": digest(inner("private func heading(_ title: String) -> some View {")), "line": digest(line)}


def test_every_other_list_draws_as_before():
    assert column_list_parts(source(COLUMN_LIST), source(COLUMN_HEADER)) == COLUMN_LIST_PARTS
    #? (U6c-2) one header, the shared one's - MacColumnList draws it through its forwarder (test_ios_mac_columns.py's
    #? test_every_list_draws_the_shared_header_built_from_its_own_asks)
    assert phone_look.bare(source(COLUMN_HEADER)).count("    func header(_ fit: MacColumnFit) -> some View {") == 1
    columns = flat(bare(source(COLUMN_LIST)))
    assert "var body: some View { if let flow { flowing(flow) } else { box } }" in columns
    # the three asks are nothing unless a page asks them - and only the artist's page and an album's do - (U4b) and
    # the fourth, a page's own clicks, Tags' alone: without it the selection's look is the row selected's, as before
    assert ("var controls: Set<Int> = [] " in columns and "var voice: ((Row) -> MacRowVoice)? = nil " in columns
            and "var flow: MacListFlow? = nil " in columns and "var ticks: MacListTicks<Row>? = nil " in columns)
    # (U5a) and three more, each nothing unless a page asks it: no key keeps nothing, drags nothing and hides nothing
    assert ("var key: String? = nil " in columns and "var hideable = false " in columns
            and "var sort: MacListSort? = nil " in columns)
    # (U6a) and three more, each nothing unless a page asks it: no name types nothing, a list that doesn't let go is
    # never Escape's or its ground's, and no Find hands it anything
    assert ("var named: ((Row) -> String)? = nil " in columns and "var letsGo = false " in columns
            and "var focusAsked = 0 " in columns)
    #? (U6c-1) and five more, each nothing unless a page asks it - Requests' alone: no height of its own is Row
    #? Size's, no growth of its own every list's, nothing below a row's cells, no sideways scroll, nothing dimmed
    assert ("var rowHeight: Double? = nil " in columns and "var coverGrowth: Double? = nil " in columns
            and "var below: ((Row, Bool) -> AnyView?)? = nil " in columns and "var scrollsAtLeast = false " in columns
            and "var dimmed: ((Row) -> Bool)? = nil " in columns)
    for modifier, nothing in (("MacListSideways", "if let laid {"), ("MacRowBelow", "if asked {"),
                              ("MacRowDims", "if let dims {")):
        part = body(columns, "private struct " + modifier + ": ViewModifier {")
        assert part.endswith("} else { content } } }"), modifier
        assert nothing in part, modifier
    #? (U6c-1, answer 15) and a voice is a button unless it says it isn't - every list's that asks one but Requests'
    assert "var button = true " in body(columns, "struct MacRowVoice {")
    assert "let filled = ticks.map { (page: MacListTicks<Row>) -> Bool in page.ticked(row) } ?? on " in columns
    for path in sorted((APP / "Mac").rglob("*.swift")):
        name = str(path.relative_to(APP))
        if name in (COLUMN_LIST, COLUMN_HEADER, MAC_PAGE):
            continue
        code = flat(bare(path.read_text(encoding="utf-8")))
        for call in re.findall(r"MacColumnList\(.*?\) \{", code):
            #? (R11) the Mac's Tags asks two: the row read as one ("Track 3, Shoot to Thrill, 5:17, checked")
            #? with Select or Deselect and See a file's every tag... its actions - `.combine` would read the checkbox's
            #? words into the row's, as an artist's buttons would theirs - and (U4b) its own clicks, every click on a
            #? row its tick (its box column a control no longer: R11's ask, its double-click ticking twice, went with it)
            if name == "Mac/Edit/MacTagsTab.swift":
                assert "voice:" in call and "ticks:" in call and "controls:" not in call and "flow:" not in call, name
                continue
            #? (R12) Needs a look's queue asks one: the row read as one, in the phone's card's words ("The Slow Rush,
            #? Tame Impala, New, No cover art", Open on the album open) - `.combine` would read the chips the row
            #? folds to fit ("No release id, +2") and the Issues count, never every issue. (F3b) And `below`: the
            #? audio check's sentences under its cells, the row growing to hold them - none of Requests' other hooks
            if name == "Mac/Manage/MacNeedsALook.swift":
                assert "voice:" in call and "below:" in call and "controls:" not in call and "flow:" not in call, name
                for hook in ("rowHeight:", "coverGrowth:", "scrollsAtLeast:", "dimmed:", "ticks:"):
                    assert hook not in call, hook
                continue
            #? (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)") Requests' table asks two of the first
            #? four: its row read as one (RequestSpoken.row, its actions its buttons' - a button only where it opens) and
            #? its buttons' column a control, so a double-click there is theirs - and the U6c-1 hooks, the only list that
            #? asks any of them
            if name == "Mac/Requests/MacRequestsPage.swift":
                assert "voice:" in call and "controls: [Self.buttonsColumn]," in call, name
                assert "flow:" not in call and "ticks:" not in call, name
                for hook in ("rowHeight:", "coverGrowth:", "below:", "scrollsAtLeast: true,", "dimmed:"):
                    assert hook in call, hook
                continue
            # (Mac Sources on the page, S2) the album page's sources: its row read as one (MacGet.Words.row, Get and
            # the missing list its actions), its own clicks (the open row's toggle - App Design's ruling 1), and
            # Requests' hooks but the cover's growth and the sideways scroll: its own height, what's open under a row,
            # a row dimmed while no Get can be asked - test_ios_mac_get_sources.py. (The review's finding 3) and no
            # `controls`: Get's column the row's beside its button, what's under a row spanning it whole
            if name == "Mac/Search/MacSourcesTable.swift":
                assert "voice:" in call and "ticks:" in call and "controls:" not in call, name
                assert "flow:" not in call, name
                for hook in ("rowHeight:", "below:", "dimmed:"):
                    assert hook in call, hook
                for hook in ("coverGrowth:", "scrollsAtLeast:"):
                    assert hook not in call, hook
                continue
            assert "voice:" not in call and "flow:" not in call and "ticks:" not in call, name
            assert "controls:" not in call or name == "Mac/Album/MacAlbumPage.swift", name
            for hook in ("rowHeight:", "coverGrowth:", "below:", "scrollsAtLeast:", "dimmed:"):
                assert hook not in call, (name, hook)


def test_the_macs_lists_are_lazy_rows_of_the_pages_own_scroll_view():
    mac = flat(bare(source(MAC_PAGE)))
    # one scroll view, one lazy stack: the band, then each list's header and rows as lines of it - never a list framed
    # to its rows' height with its scroll turned off (every row and cover made at once)
    assert "ScrollView(.vertical) { LazyVStack(alignment: .leading, spacing: 0) { band(counts) page }" in mac
    for gone in ("boxHeight", ".scrollDisabled", "rowSize.boxHeight", "GeometryReader"):
        assert gone not in mac, gone
    for section in ("private var topSongs: some View {", "private var mostPlayed: some View {",
                    "@ViewBuilder private var discography: some View {"):
        part = body(mac, section)
        assert "VStack" not in part and ".frame(height:" not in part and "MacColumnList(" in part, section
        assert "flow: flow(." in part, section
    held = body(body(mac, "@ViewBuilder private var page: some View {"), "if !desk.arrival.holding {")
    assert "VStack" not in held
    # the page's width the columns' (measured inside the scroll view, where the rows are), its keys the list's a click
    # last went to, heard on the scroll view itself
    assert ".onGeometryChange(for: Double.self) { (page: GeometryProxy) -> Double in Double(page.size.width) }" in mac
    assert ("MacListFlow(width: width, name: table.rawValue) { keysFor = table keysHere = true }"
            in body(mac, "private func flow(_ table: Table) -> MacListFlow {"))
    assert (".focusable() .focused($keysHere) .focusEffectDisabled() .listKeys { (key: ListKey) -> KeyPress.Result in "
            "pressed(key) }") in mac
    pressed = body(mac, "private func pressed(_ key: ListKey) -> KeyPress.Result {")
    assert "switch MacListKeys.pressed(key, selected: selection(table), in: ids(table)) {" in pressed
    # Return looks the row up again by its key as it opens, in each list
    assert pressed.count(".first(where:") == 3 and "openTop(row)" in pressed and "openMost(row)" in pressed
    # ↑ and ↓ reach a row through the page's own ScrollViewReader, by the key the list's ForEach is identified by
    assert "proxy.scrollTo(MacListFlow.key(table.rawValue, id))" in body(mac, "private func bring(")
    for state, table in (("selected", "discography"), ("selectedTop", "top"), ("selectedMost", "most")):
        assert (f".onChange(of: {state}) {{ (_: String?, now: String?) -> Void in bring(.{table}, now, proxy) }}"
                in mac), state
        assert f".onChange(of: ids(.{table})) {{ (_: [String], now: [String]) -> Void in keep(.{table}, in: now) }}" in mac
    assert "let kept = MacTable.kept(selection(table), in: ids)" in body(mac, "private func keep(")
    # MacColumnList's section: its header and its lines, no box, no scroll view - each line identified by its key
    columns = flat(bare(source(COLUMN_LIST)))
    flowing = body(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {")
    #? (U5a) the columns over the page's width as this Mac keeps them (the list's `fit`)
    assert "let fit = self.fit(flow.width)" in flowing and "header(fit) .modifier(" in flowing
    assert "ForEach(keyed) {" in flowing
    #? (Speed B) each line's key made once for the list's layout and its name (MacListBuilt), by the same rule
    assert "let keyed = built.keyed(layout, flow: flow)" in flowing
    assert ("MacListFlow.Keyed(id: flow.key(placed.line, at: placed.at), at: placed.at, item: placed.line)"
            in body(columns, "func keyed(_ layout: MacTable.Layout, flow: MacListFlow) -> [MacListFlow.Keyed] {"))
    for gone in ("ScrollView", "GeometryReader", ".frame(", ".id("):
        assert gone not in flowing, gone
    key = body(columns, "struct MacListFlow {")
    assert 'static func key(_ name: String, _ id: String) -> String { "\\(name):\\(id)" }' in flat(source(COLUMN_LIST))
    assert "case .row(let id): return key(id)" in key
    # the list's own keys and the page's, the one rule
    assert "switch MacListKeys.pressed(key, selected: selected, in: ids) {" in columns
    assert "flow?.clicked()" in body(columns, "private func click(")


def test_a_double_click_on_a_rows_buttons_is_theirs():
    columns = flat(bare(source(COLUMN_LIST)))
    line = body(columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {")
    #? (U5a) the columns as drawn: a hidden column's place taken by the next, `controls` with it (MacColumnFit)
    assert ("simultaneousGesture(SpatialTapGesture(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in "
            #? (F4c) nor under the cells, on a list whose rows hold a button there
            "if buttonsBelow, tap.location.y > CGFloat(rowHeight ?? rowSize.rowHeight) { return } guard "
            "MacTable.opens(at: Double(tap.location.x), widths: fit.widths, controls: fit.controls) else { return } "
            "click(MacTable.clicked(row.id, count: 2), row: row) })") in line
    assert "TapGesture(count: 2)" not in line.replace("SpatialTapGesture(count: 2)", "")
    # the artist's buttons column, and an album's •••: the only cells with buttons in any Mac list
    mac = flat(bare(source(MAC_PAGE)))
    #? (A2) the sixth, Type after Year
    assert "static let buttonsColumn = 5" in mac
    columns_list = flat(source(MAC_PAGE))
    listed = columns_list[columns_list.index("static let columns = ["):columns_list.index("static let topColumns")]
    assert re.findall(r"title: ([\w.]+)", listed)[5] == "ArtistPageFacts.Words.actions"
    assert "@ViewBuilder private func buttons(" in mac and "default: buttons(row)" in body(mac, "private func cell(_ row: ArtistJoin.Row")
    album = flat(bare(source("Mac/Album/MacAlbumPage.swift")))
    assert "lines: drawn, controls: [Self.columns.count - 1]," in album
    album_columns = flat(source("Mac/Album/MacAlbumPage.swift"))
    album_columns = album_columns[album_columns.index("static let columns = ["):]
    album_columns = album_columns[:album_columns.index("]")]
    assert re.findall(r"title: ([\w.]+)", album_columns)[-1] == "MacAlbumFacts.Words.more"
    #? (credits, C2) the row's own items with Song info (MacAlbumPage.row), as its right-click's
    assert "default: QueueMenu(request: row(line, album))" in body(album, "private func cell(")
    # every other list's cells hold no button, nor a menu: nothing there for a double-click to land on
    for name in ("Mac/Album/MacPlaylistPage.swift", "Mac/Library/MacAlbumsPage.swift", "Mac/Library/MacArtistsPage.swift",
                 "Mac/Library/MacPlaylistsPage.swift"):
        code = flat(bare(source(name)))
        cells = body(code, "private func cell(")
        assert not re.search(r"\bButton\b|\bMenu\b|QueueMenu\(|\bToggle\b|\bLink\(", cells), name
    # Core's rule (MacTableControlsTests run it)
    rule = flat(body(core("MacTable.swift"), "public static func opens("))
    assert ("guard !controls.isEmpty, let column = column(at: x, widths: widths) else { return true } return "
            "!controls.contains(column)") in rule


def test_voiceover_reads_a_discography_row_as_one_with_its_buttons_its_actions():
    mac = flat(bare(source(MAC_PAGE)))
    table = body(mac, "@ViewBuilder private var discography: some View {")
    assert "voice: { (row: ArtistJoin.Row) -> MacRowVoice in voice(row) }" in table
    voice = body(mac, "private func voice(_ row: ArtistJoin.Row) -> MacRowVoice {")
    # (Last.fm, slice A2) with its plays last in Most played order (tests/test_ios_lastfm_a2.py)
    assert "let spoken = ArtistPageFacts.spoken(row, personal: desk.personal, format: format)" in voice
    assert "return MacRowVoice(label: label, actions: actions)" in voice
    for action in ("MacRowAction(words: ArtistPageFacts.Words.play) { desk.playAlbum(mine.albumId) }",
                   "MacRowAction(words: ArtistPageFacts.Words.open) { open(row) }",
                   "MacRowAction(words: get ? ArtistPageFacts.Words.get : ArtistPageFacts.Words.open) { open(row) }"):
        assert action in voice, action
    # each only as its button is drawn: Play while the album plays, none while dimmed, none while it is asked for
    assert "if !dimmed(row) { if desk.playsAlbum(mine.albumId) {" in voice
    assert "if desk.theirs?.opening != other.key {" in voice
    # MacColumnList's: with a voice, one element of its words, its buttons its actions - else its cells, as before
    columns = flat(bare(source(COLUMN_LIST)))
    voiced = body(columns, "private struct MacRowVoicing: ViewModifier {")
    given = voiced[voiced.index("if let voice {"):voiced.index("} else {")]
    for part in (".accessibilityElement(children: .ignore)", ".accessibilityLabel(voice.label)",
                 ".accessibilityAction { open() }",
                 ".accessibilityActions { ForEach(voice.actions) { (action: MacRowAction) in Button(action.words, "
                 "action: action.run) } }"):
        assert part in given, part
    assert ".combine" not in given
    rest = voiced[voiced.index("} else {"):]
    assert ".accessibilityElement(children: .combine)" in rest and ".accessibilityAction { open() }" in rest
    # (U4b) the row's action the page's own click where it asks one (Tags' tick), else the opening, as before
    assert (".modifier(MacRowVoicing(voice: voice?(row), selected: on) { if let ticks { _ = ticks.clicked(row, "
            "MacListClick(count: 1, keys: [])) } else { open(row) } })") in flat(body(
        columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {"))


# ----------------------------------------------------------------------------- VoiceOver, sizes, words

def test_each_row_is_one_element_and_grows_with_the_text():
    view = flat(bare(source(VIEW)))
    section = flat(bare(source(SECTION)))
    mac = flat(bare(source(MAC_PAGE)))
    rows = [body(view, "private struct ArtistAlbumRow: View {"), body(view, "private struct ArtistTheirRow: View {"),
            body(section, "private func have(")]
    for row in rows:
        assert ".accessibilityElement(children: .ignore)" in row and ".accessibilityLabel(" in row, row[:60]
        assert ".accessibilityAction {" in row, row[:60]
        # (R6's review) one element, and only one: no `.contain` (or `.combine`) laid over the `.ignore`
        assert row.count(".accessibilityElement(") == 1, row[:60]
    # a song you don't have: a plain button, one element, its tap its action
    missing = body(section, "private var missing: some View {")
    assert ".accessibilityElement(children: .ignore) .accessibilityLabel(spoken(line))" in missing
    assert ".accessibilityAddTraits(.isButton)" in missing
    # the Mac's three lists MacColumnList's: a row one element, its cells in order, its action opening it - (A4b) and
    # the albums its own search found, the discography's columns (its songs are Search's rows)
    assert mac.count("MacColumnList(columns: Self.") == 4
    have = body(section, "private func have(")
    assert ".addToQueueAction(menu) .addToPlaylistAction(menu)" in have
    # a song row's ••• a finger's 44 on the phone; the rows tall rows at least, growing (lookHeight is a least on the
    # phone), the title and its line taking 3 lines at the accessibility sizes
    assert ".frame(minWidth: CGFloat(DWLook.here.target), minHeight: CGFloat(DWLook.here.target))" in have
    face = body(section, "struct ArtistSongFace<")
    assert ".lookHeight(DWLook.here.tallRowHeight)" in face
    assert face.count(".lineLimit(typeSize.isAccessibilitySize ? 3 : 1)") == 2
    hero = body(view, "private func phoneHero(")
    assert "let stacked = typeSize.isAccessibilitySize" in hero and ".lineLimit(3)" in hero


def test_the_word_is_queue():
    for name in PAGES + (STRIP,):
        text = source(name)
        literals = re.findall(r'"([^"\\]*(?:\\.[^"\\]*)*)"', text)
        assert not [words for words in literals if "Up Next" in words], name
    for name in ("ArtistPageFacts.swift", "MostPlayed.swift"):
        assert "Up Next" not in core(name), name
