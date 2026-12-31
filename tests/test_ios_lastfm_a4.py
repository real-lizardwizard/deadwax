"""
The iPhone and Mac app's About, Last.fm's slice A4 (notes/ios.md "Last.fm, slice A4"; deadwax-plans/lastfm.md 3.9) - at
the top of the artist page and the album page since 2 Dec (notes/ios.md "About at the top (2 Dec)"): "About" -
deadwax's description (GET /deadwax/describe/artist|album: Last.fm's words first, else Wikipedia's, else Navidrome's),
Wikidata's subtitle, the paragraph at three lines with More / Less, and the link ("More on Last.fm", "From Wikipedia")
opening beside the app.

Read from the Swift source, as the other ios tests read theirs: where each page draws it on each device - at the top,
in this order; the room it holds while an answer is still to come (the block itself, laid out unseen) and its closing
once; what each page asks by, and when, keyed on the page so only the newest answer draws; the session's answers
shared, one ask out per question; the words one VoiceOver element, the heading a header outside it; the link a
borderless Link (and VoiceOver's action), only AboutBlock.url's, and Wikipedia's credit as words without one; flat on
the phone, in the drawings' places and sizes on the Mac - on its album page, which doesn't scroll, the lines or one row
in what the songs' least leaves the hero, More opening the whole words in a popover (A4's review); the words fitting a
375-point phone at the largest text sizes. Core's rules (AboutBlock, AboutWords: the kept minute, the newest answer, the
words, the link only to its own host, the questions, the place held and closed once) are DeadwaxKit's AboutBlockTests;
the routes and the answer are test_ios_contract.py's
test_abouts_routes_are_the_servers_and_their_answers_what_the_app_decodes.
"""

import importlib.util
import itertools
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"

SECTION = "Shared/AboutSection.swift"
MODEL = "Models/AboutModel.swift"
ARTIST = "Artist/ArtistView.swift"
ALBUM = "Album/AlbumView.swift"
MAC_ARTIST = "Mac/Artist/MacArtistPage.swift"
MAC_ALBUM = "Mac/Album/MacAlbumPage.swift"
ARTIST_MODEL = "Models/ArtistPageModel.swift"
ALBUM_MODEL = "Models/AlbumModel.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_lastfm_a4_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


phone_look = _load("test_ios_phone_look")
fonts = _load("ios_fonts")


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def code(name: str) -> str:
    """A file as code alone (comments and literals' contents blanked), its spacing made one."""
    return flat(phone_look.bare(source(name)))


def core(name: str) -> str:
    return (CORE / name).read_text(encoding="utf-8")


def body(text: str, opening: str) -> str:
    """What `opening`'s braces hold, with `opening`: `opening` ends at, or just before, its `{`."""
    start = text.index(opening)
    brace = text.index("{", start + len(opening) - 1)
    depth = 0
    for end in range(brace, len(text)):
        depth += {"{": 1, "}": -1}.get(text[end], 0)
        if depth == 0:
            return text[start:end + 1]
    raise AssertionError(f"{opening}: never closed")


# ----------------------------------------------------------------------------- where it is drawn

def in_order(text: str, *parts: str) -> None:
    """Each of `parts` drawn once in `text`, each after the one before it."""
    at = -1
    for part in parts:
        assert text.count(part) == 1, (part, text.count(part))
        assert text.index(part) > at, part
        at = text.index(part)


MEASURED = ("onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in Double(frame.size.height) } "
            "action: { (now: Double) -> Void in ")


def test_about_is_at_the_top_of_both_pages_on_both_devices():
    # (About at the top, 2 Dec - James: "Let's make it consistently at the top.") The phone's artist page: the picture
    # and name, Play and Shuffle, About, then Top Songs and the albums - whether Top Songs waits or not, never at the foot
    view = code(ARTIST)
    page = body(view, "var body: some View {")
    in_order(page, "phoneHero(managing,", "plays(rows: mine, online: online, personal: personal)",
             "AboutSection(slot: about)", "if !top.isEmpty && topIn { topSongs(top) }",
             "albumsList(shown,", "if similar.shows { similarArtists(similar) }", "if let foot = lastfm.foot {")
    #? (A4a) the page's own search's box between them, its results in place of About and all under it while it holds
    #? words - Play and Shuffle folded away with the top while it is up. (A4a's fix round) Play, Shuffle and the box
    #? drawn before the page's three stand-in states, each only when the page is drawn whole (the box also while the top
    #? is folded), so About is still the first thing under them
    #? (One artist page on the phone, 31 Dec) and none of them for an artist you don't have: the box under the top
    assert ("if whole && !finding && route.musicBrainz == nil { plays(rows: mine, online: online, personal: personal) } "
            "if whole || finding { "
            "findBox(online: online, personal: personal) } if model.answer == nil && !online && mine.isEmpty {") in page
    assert ("} else if find.searching { findResults(albums: albums, online: online, personal: personal) } else { "
            "AboutSection(slot: about) if !arrival.holding {") in page
    # the album page: the hero (its Play and Shuffle in it), then - the album in hand - About, then the songs. (App
    # Design's amendment, 2 Dec) Short there (AboutShort); its place the same whatever the page says beside the hero
    album = body(code(ALBUM), "private func page(download: AlbumDownload,")
    in_order(album, "AlbumHero(model: model, download: download, playable: !playable.isEmpty,",
             "AboutShort(slot: about)", "songs(album, download: download,", "Text(model.footer)")
    assert ("if let album = model.album { if about != .absent { AboutShort(slot: about) .listRowInsets(EdgeInsets(top: "
            "0, leading: AlbumPageLook.heroSide, bottom: 0, trailing: AlbumPageLook.heroSide)) "
            ".listRowSeparator(.hidden) .listRowBackground(Color.clear) } songs(album, download: download,") in album
    # the Mac's artist page: in the band, under the name's lines - only beside theirs - and nowhere under it
    mac = code(MAC_ARTIST)
    assert "LazyVStack(alignment: .leading, spacing: 0) { band(counts) page }" in mac
    band = body(mac, "private func band(")
    in_order(band, "ArtistHeroPicture(", "Text(model.name)", "Text(facts)", "Text(lastfm.listeners ?? \" \")",
             "Text(ArtistManageWords.chosen)", "if case .theirs = standing { about }", "DWChip(")
    assert (".fixedSize(horizontal: false, vertical: true) } } .alignmentGuide(.nameLines) { (lines: ViewDimensions) -> "
            "CGFloat in lines[VerticalAlignment.center] } .accessibilityElement(children: .contain) "
            ".accessibilitySortPriority(2) if case .theirs = standing { about } } .frame(maxWidth: .infinity, alignment: "
            ".leading)") in band
    held = body(mac, "@ViewBuilder private var page: some View {")
    assert "about" not in held and "About" not in held
    assert ("if desk.similar.shows { similarArtists } } if let foot = desk.lastfm.foot { lastfmFoot(foot) } "
            "Color.clear") in held
    assert body(mac, "private var standing: Standing {") == (
        "private var standing: Standing { let model = desk.model if model.answer == nil && !desk.online && "
        "desk.rows.isEmpty { return .outOfReach } if model.gone { return .gone } if let failure = model.failure, "
        "model.answer == nil, desk.online { return .failed(failure) } return .theirs }")
    # the Mac's album page: in the hero, the last of the words beside the cover - under the status words - the hero laid
    # out before the songs' box (its priority 1), About last in it: offered what the box's least leaves
    mac_album = code(MAC_ALBUM)
    hero = body(mac_album, "private var hero: some View {")
    in_order(hero, "CoverImage(", "Text(model.name)", "artistLine", "Text(model.meta)", "Text(played)", "chips",
             "mine lines", "wordsTall = now", "About(slot: desk.about, unfolds: aboutFolding ?? true)")
    # (About at the top's second review) unseen, untouchable and unread until the page is measured
    assert (f"chips .padding(.top, 10) mine lines }} .{MEASURED}wordsTall = now }} if aboutShown {{ About(slot: "
            "desk.about, unfolds: aboutFolding ?? true) .opacity(aboutFolding == nil ? 0 : 1) "
            ".allowsHitTesting(aboutFolding != nil) .accessibilityHidden(aboutFolding == nil) .layoutPriority(-1) "
            ".transition(.opacity) } } .frame(maxWidth: .infinity, alignment: .leading)") in hero
    assert (f"VStack(alignment: .leading, spacing: 0) {{ hero .layoutPriority(2) if let album = model.album {{ "
            f"songs(album) .padding(.top, Drawn.boxAbove) .layoutPriority(1) properties(album) .{MEASURED}"
            "propertiesTall = now } } else {") in mac_album
    assert mac_album.count(".layoutPriority(") == 3 and mac_album.count("About(") == 1
    assert body(mac_album, "private var aboutShown: Bool {") == (
        "private var aboutShown: Bool { desk.model.album != nil && desk.about != .absent }")
    # each Mac page handed the place its phone page draws: the desk's, made for the same page, eased as the phone's
    for name in (ARTIST, ALBUM):
        text = code(name)
        assert body(text, "private var aboutNow: AboutBlock.Slot {") == (
            "private var aboutNow: AboutBlock.Slot { model.about.slot(for: taskKey, person: server.person, question: "
            "aboutQuestion, online: reachability.online) }"), name
        assert "@State private var aboutShown: AboutBlock.Slot?" in text, name
        assert "let about = aboutShown ?? aboutNow" in body(text, "var body: some View {"), name
        assert text.count(".modifier(AboutEasing(now: aboutNow, shown: $aboutShown))") == 1, name
        assert text.count("model.about.slot(") == 1 and "model.about.drawn(" not in text, name
    assert "about: about," in body(view, "private func artistDesk(")
    assert "about: about))" in code(ALBUM)
    assert "let about: AboutBlock.Slot" in body(view, "struct ArtistDesk {")
    assert "let about: AboutBlock.Slot" in body(code(ALBUM), "struct AlbumDesk {")


# ----------------------------------------------------------------------------- what each page asks, and when

def test_each_page_asks_by_its_ids_keyed_on_the_page():
    artist = code(ARTIST)
    assert body(artist, "private var aboutQuestion: AboutBlock.Question {") == (
        "private var aboutQuestion: AboutBlock.Question { AboutBlock.artist(answered: model.answered, gone: "
        "model.gone, navidromeId: route.musicBrainz == nil ? route.id : \"\", mbid: mbid, indexKnown: "
        "search.ownedIndex != nil, waited: ownedWaited, factsSettled: model.factsSettled(for: mbid)) }")
    album = code(ALBUM)
    # (A4's review) the bridge's release group first - the web's own source, its word waited for when it is asked - else
    # the library's folders', once /library/owned has answered or failed since the page asked: never a fixed wait
    assert body(album, "private var aboutQuestion: AboutBlock.Question {") == (
        "private var aboutQuestion: AboutBlock.Question { AboutBlock.album(answered: model.album != nil && "
        "model.bridgeSettled, gone: model.gone || model.goneButHere, navidromeId: route.id, release: "
        "model.album?.musicBrainzId, storeGroup: model.store?.releaseGroupMbid, index: search.ownedIndex, "
        "ownedSettled: ownedSettled) }")
    # the ask's task keyed on the page (its taskKey: who, and which artist or album), the question (its ids) and
    # whether deadwax can be reached - each change asks again, and only the newest draws
    for name in (ARTIST, ALBUM):
        text = source(name)
        assert 'private var aboutKey: String { "\\(taskKey)|\\(aboutQuestion.token)|\\(reachability.online)" }' in text
        assert (".task(id: aboutKey) { model.about.ask(page: taskKey, person: server.person, question: aboutQuestion, "
                "client: server.client, online: reachability.online) }") in code(name), name
        # the page drawn from what the model says of THIS page (About at the top: its place, `slot`)
        assert code(name).count("model.about.slot(for: taskKey, person: server.person, question: aboutQuestion, "
                                "online: reachability.online)") == 1, name
    # the album page's release group, without the bridge's, is the library's folders' word: asked if it isn't in hand -
    # as the page opens, again as deadwax (or the client) comes back - and waited for until its ask ends, however long
    assert ("@Environment(SearchModel.self) private var search" in album
            and "@State private var ownedSince: Int?" in album)
    assert "ownedWaited" not in album and "SearchPacing.ownedWaitMs" not in album and "Task.sleep" not in album
    assert body(album, "private var ownedSettled: Bool {") == (
        "private var ownedSettled: Bool { ownedSince.map { (since: Int) -> Bool in search.ownedAnswers > since } ?? "
        "false }")
    assert ('private var ownedKey: String { "\\(taskKey)|\\(reachability.online)|\\(server.client != nil)" }'
            in source(ALBUM))
    assert body(album, ".task(id: ownedKey) {") == (
        ".task(id: ownedKey) { guard reachability.online, server.client != nil, search.ownedIndex == nil else { return "
        "} ownedSince = search.ownedAnswers search.refreshOwned() }")
    assert album.count("search.refreshOwned()") == 1 and album.count("ownedSince = ") == 1
    # every end of /library/owned's ask counted - answered, the same, or failed - after the index it brings
    search = code("Models/SearchModel.swift")
    assert "private(set) var ownedAnswers = 0" in search and search.count("ownedAnswers += 1") == 1
    asked = body(search, "private func askOwned() {")
    # (Speed B) once a changed answer's index is built off the main actor (tests/test_ios_speed_b.py)
    assert ("guard epoch == self.epoch else { return } } self.askingOwned = false defer { self.ownedAnswers "
            "+= 1 } guard case .fresh(let answer, let etag)? = fetched else { return }") in asked
    # the bridge's word: in (answered or failed), or not asked at all - no library of your own
    assert "var bridgeSettled: Bool { !personal || store != nil || storeFailed }" in code(ALBUM_MODEL)
    # the artist's facts settled for the id asked - a task let go for another id settles nothing
    model = code(ARTIST_MODEL)
    assert body(model, "func theirFacts(") == (
        "func theirFacts(client: DeadwaxClient?, online: Bool) async { let mbid = discography?.route.mbid await "
        "discography?.loadFacts(client: client, online: online) if !Task.isCancelled { factsFor = mbid } }")
    assert "func factsSettled(for mbid: String?) -> Bool { mbid != nil && factsFor == mbid }" in model
    assert "private(set) var factsFor: String?" in model
    # one About per page, its model's
    assert "let about = AboutModel()" in model and "let about = AboutModel()" in code(ALBUM_MODEL)


def test_only_the_newest_answer_draws_and_the_session_shares_each_ask():
    model = code(MODEL)
    ask = body(model, "func ask(page: String, person: Int,")
    # drawn from the session at once; asked only online, with a question settled and nothing kept for it
    # (About at the top) and whether deadwax can be reached: out of reach, the page's room closes
    assert ("Self.belong(to: person) asks += 1 let asked = asks let now = Self.now() showing.update(page: page, question: "
            "question, kept: &Self.session.kept, own: own, now: now, online: online) guard online, let client, let ask = "
            "AboutBlock.asks(question, kept: &Self.session.kept, now: now) else { return }") in ask
    # one question out per key, shared; its answer lands only for the newest ask
    assert "let out = Self.session.out[ask.key] ?? Self.begin(ask, client: client, person: person)" in ask
    assert ("Task { [weak self] in let found = await out.value guard let self, asked == self.asks else { return } "
            "self.own = (ask.key, found) self.showing.update(page: page, question: question, kept: &Self.session.kept, "
            "own: self.own, now: Self.now(), online: online) }") in ask
    assert model.count("asks += 1") == 1
    assert "func drawn(for page: String) -> AboutBlock.Drawn? { showing.drawn(for: page) }" in model
    # the one ask out: never called off, kept when it comes for the person who asked - a failure as none, a moment
    begin = body(model, "private static func begin(")
    assert ("do { let answer = try await client.describe(ask) found = AboutBlock.of(answer) unsure = answer.unavailable } "
            "catch { found = nil unsure = true } if session.person == person { session.kept.keep(key, found, unsure: "
            "unsure, now: now()) session.out[key] = nil } return found") in begin
    assert "session.out[key] = question return question" in begin
    assert ".cancel()" not in model
    # another person's session let go; the clock the engine's monotonic one, in ms
    assert "if session.person != person { session = Session(person: person) }" in model
    assert "private static func now() -> Double { Monotonic.seconds() * 1000 }" in model
    # what draws is the page's: Core's Showing, read for the page asking
    showing = flat(core("AboutBlock.swift"))
    assert "public func drawn(for page: String) -> Drawn? { self.page == page ? drawn : nil }" in showing


# ----------------------------------------------------------------------------- what it draws

def test_the_words_are_one_voiceover_element_and_the_heading_a_header_outside_it():
    section = code(SECTION)
    spoken = body(section, "struct AboutSpoken: ViewModifier {")
    # (About at the top - App Design's amendment) on a page that draws no heading (the phone's album page:
    # `heading`), the element is About's heading itself - "About" its name, a header - and every word its value
    assert spoken == (
        "struct AboutSpoken: ViewModifier { let drawn: AboutBlock.Drawn let more: String? let toggle: () -> Void var "
        "heading = false @Environment(\\.openURL) private var openURL func body(content: Content) -> some View { let "
        "link = AboutBlock.url(drawn.paragraph) content .accessibilityElement(children: .ignore) "
        ".accessibilityLabel(heading ? AboutWords.heading : AboutWords.spoken(drawn)) .accessibilityValue(heading ? "
        "AboutWords.spoken(drawn) : \"\") .accessibilityAddTraits(heading ? .isHeader : []) .accessibilityActions { if "
        "let more { Button(more, action: toggle) } if let link, let paragraph = drawn.paragraph { "
        "Button(AboutWords.source(paragraph.source)) { openURL(link) } } } } }")
    # (A4's review) the words alone are the element, made before the page's frame lays its heading beside them - so
    # .ignore swallows no heading's .isHeader, and the headings rotor stops at About
    view = body(section, "struct AboutBlockView<Frame: View>: View {")
    assert ("frame(AboutWordsView(drawn: drawn, faces: faces, open: open, overflows: $overflows, eases: landed, "
            "toggle: toggle) "
            ".modifier(AboutSpoken(drawn: drawn, more: more, toggle: toggle, heading: faces.spokenHeading))) "
            ".onChange(of: text)") in view
    assert "typealias AboutWordsElement = ModifiedContent<AboutWordsView, AboutSpoken>" in section
    assert "@ViewBuilder let frame: (AboutWordsElement) -> Frame" in view
    assert section.count(".accessibilityElement(") == 1 and section.count(".accessibilityLabel(") == 1
    # More or Less while the words run past their lines (or a subtitle waits for More) - or More alone, where More
    # opens them elsewhere (`opens`); (About at the top's second review) only with words to open - Core's moreShown -
    # so the subtitle alone offers VoiceOver no More that does nothing, on every page
    assert ("let open = opens == nil && text != nil && openFor == text let toggle: () -> Void = opens ?? { () -> Void "
            "in openFor = open ? nil : text } let more: String? = faces.more(drawn, overflows: overflows, open: open) ? "
            "(open ? AboutWords.less : AboutWords.more) : nil") in view
    assert "var opens: (() -> Void)? = nil" in view
    # opened only for these words: other words start closed
    assert ".onChange(of: text) { (_: String?, _: String?) -> Void in openFor = nil }" in view
    # every page's heading outside the element, a header: the phone's section head; (About at the top) on the Mac, in
    # the headers, MacAboutHeading - the legend's face, a header of its own - over the words, and in the album page's row;
    # the Mac's own, so in a Mac file (test_ios_mac_reach: no Mac faces named in Shared)
    assert "ArtistSectionHead(words: AboutWords.heading) { EmptyView() } words" in section
    assert ".accessibilityAddTraits(.isHeader)" in body(code("Artist/TopSongsSection.swift"),
                                                        "struct ArtistSectionHead<Trailing: View>: View {")
    mac_artist = code(MAC_ARTIST)
    assert body(mac_artist, "struct MacAboutHeading: View {") == (
        "struct MacAboutHeading: View { var body: some View { Text(AboutWords.heading.titled) "
        ".font(Typeface.Mac.text(.label).weight(.semibold)) .foregroundStyle(DWPalette.label) .lineLimit(1) "
        ".accessibilityAddTraits(.isHeader) } }")
    assert "MacAboutHeading" not in section
    box = code("Mac/Components/MacGroupBox.swift")
    # the heading as a group box's legend draws its own - (Info sorted, 2 Dec) the quiet legend, `loud` being Info's
    # boxes alone and About's heading not one
    assert ("Text(asIs ? legend : legend.titled) .font(Typeface.Mac.text(loud ? Typeface.Mac.Loud.title : .label).weight(loud ? .bold : "
            ".semibold)) .foregroundStyle(loud ? DWPalette.text : DWPalette.label) .lineLimit(1)") in box
    # both Mac About views whole: the artist page's heading over its words, 8 under the name's lines, in the band; the
    # album page's 10 under the status words in the hero, or its row - each the place AboutPlace holds
    assert body(mac_artist, "private var about: some View {") == (
        "private var about: some View { AboutPlace(slot: desk.about, faces: MacAboutDrawn.faces) { (words: "
        "AboutWordsElement) in VStack(alignment: .leading, spacing: AboutDrawn.gap) { MacAboutHeading() words } "
        ".padding(.top, AboutDrawn.macArtistAbove) } }")
    assert "aboutSection" not in mac_artist and "sectionHead(AboutWords.heading)" not in mac_artist
    # (App Design's amendment) the lines only where the page says the songs lose nothing by them - else the row
    assert body(code(MAC_ALBUM), "private struct About: View {") == (
        "private struct About: View { let slot: AboutBlock.Slot let unfolds: Bool @State private var whole = false var "
        "body: some View { Group { if unfolds { ViewThatFits(in: .vertical) { block row } } else { row } } "
        ".appPopover(isPresented: $whole) { if let drawn = slot.drawn { AboutWhole(drawn: drawn, faces: "
        "MacAlbumAboutDrawn.faces) } } .onChange(of: slot) { (_: AboutBlock.Slot, _: AboutBlock.Slot) -> Void in whole "
        "= false } } private var block: some View { AboutPlace(slot: slot, faces: MacAlbumAboutDrawn.faces, opens: { () "
        "-> Void in whole = true }) { (words: AboutWordsElement) in VStack(alignment: .leading, spacing: AboutDrawn.gap) "
        "{ MacAboutHeading() words } .padding(.top, AboutDrawn.macAlbumAbove) } .fixedSize(horizontal: false, vertical: "
        "true) } @ViewBuilder private var row: some View { let drawn = HStack(alignment: .center, spacing: "
        "AboutDrawn.macRowGap) { MacAboutHeading() Button(AboutWords.moreWords.titled) { whole = true } "
        ".buttonStyle(DWButtonStyle(size: .small)) Spacer(minLength: 0) } .padding(.top, AboutDrawn.macAlbumAbove) "
        "switch slot { case .words: drawn .transition(.opacity) case .room: drawn .hidden() .accessibilityHidden(true) "
        ".transition(.opacity) case .absent: EmptyView() } } }")
    assert "MacGroupBox(legend: AboutWords.heading" not in code(MAC_ALBUM)
    # what VoiceOver reads: no heading - it has its own element - and Wikipedia's credit when it is words
    words = flat(core("AboutWords.swift"))
    assert ("public static func spoken(_ drawn: AboutBlock.Drawn) -> String { let plain = "
            "AboutBlock.credited(drawn.paragraph).flatMap { (credit: AboutBlock.Source) -> String? in "
            "AboutBlock.url(drawn.paragraph) == nil ? source(credit) : nil } return [drawn.subtitle, "
            'drawn.paragraph?.text, plain].compactMap { $0 }.joined(separator: ", ") }') in words
    assert "heading" not in words[words.index("public static func spoken("):]


def test_three_lines_more_or_less_and_the_link_beside_the_app():
    words = code(SECTION)
    assert "public static let lines = 3" in core("AboutBlock.swift")
    # (App Design's amendment) the phone album page's two
    assert "public static let shortLines = 2" in core("AboutBlock.swift")
    # the faces' lines - three (About at the top: four until 2 Dec), the phone album page's two - and the credit's line
    # (three at the accessibility sizes), its words' and its link's
    assert ".lineLimit(faces.lines)" in words and words.count(".lineLimit(") == 3
    assert "var lines: Int = AboutBlock.lines" in body(words, "struct AboutFaces {")
    assert words.count(".lineLimit(typeSize.isAccessibilitySize ? 3 : 1)") == 2
    # More only while the words run past their lines - the lines measured against the whole, unseen; (A4's
    # review) each height measured at once, exactly as it lands
    shown = body(words, "@ViewBuilder private func words(")
    assert ("paragraph(text) .lineLimit(faces.lines) .frame(maxWidth: .infinity, alignment: .leading) "
            ".onGeometryChange(for: CGFloat.self) { (drawn: GeometryProxy) -> CGFloat in drawn.size.height } action: { "
            "(height: CGFloat) -> Void in clamped = height measure() } .background(alignment: .topLeading) { "
            "paragraph(text) .fixedSize(horizontal: false, vertical: true) .hidden() .onGeometryChange(for: "
            "CGFloat.self) { (laid: GeometryProxy) -> CGFloat in laid.size.height } action: { (height: CGFloat) -> "
            "Void in whole = height measure() } }") in shown
    assert shown.count("clamped = height measure() }") == 1 and shown.count("whole = height measure() }") == 1
    # opened in place, whole, the page scrolling (the phone, the Mac's artist page): no bound, no scroll of its own
    assert ("if open { paragraph(text) .fixedSize(horizontal: false, vertical: true) } else {") in shown
    assert "ScrollView" not in shown and "ViewThatFits" not in shown
    # (About at the top's review) More coming or going eased, as About's place is - at once with Reduce Motion - and
    # taken to be drawn until measured, as the room is laid out, so words landing in the room keep its foot
    # (About at the top's second review) - the words' FIRST measure at once unless they landed where the room was held
    # (AboutPlace's `held`, handed down as `landed` and `eases`): a kept answer, or a page's first frame, settles unseen,
    # never fading More out
    assert ("private func measure() { guard !open, clamped > 0, whole > 0, let text = drawn.paragraph?.text else { "
            "return } let runs = whole > clamped + 1 let first = measured != text if first { measured = text } if runs "
            "!= overflows { withAnimation(reduceMotion || first && !eases ? nil : AboutDrawn.settle) { overflows = runs "
            "} } }") in words
    assert "@State private var measured: String?" in body(words, "struct AboutWordsView: View {")
    assert "@Binding var overflows: Bool var eases = false let toggle: () -> Void" in body(
        words, "struct AboutWordsView: View {")
    assert "var landed = false @ViewBuilder let frame:" in body(words, "struct AboutBlockView<Frame: View>: View {")
    assert words.count("eases") == 3 and words.count("landed") == 3
    assert "@Environment(\\.accessibilityReduceMotion) private var reduceMotion" in body(words, "struct AboutWordsView: View {")
    assert "@State private var overflows = true" in body(words, "struct AboutBlockView<Frame: View>: View {")
    assert words.count("overflows = ") == 2
    foot = body(words, "@ViewBuilder private func foot(")
    assert foot == (
        "@ViewBuilder private func foot() -> some View { let more = faces.more(drawn, overflows: overflows, open: "
        "open) if let "
        "least = faces.footLeast { footParts(more: more) .frame(minHeight: least) } else if more || "
        "AboutBlock.credited(drawn.paragraph) != nil { footParts(more: more) } }")
    parts = body(words, "@ViewBuilder private func footParts(")
    assert ("Button((open ? AboutWords.less : AboutWords.more).titled, action: toggle) .buttonStyle(DWButtonStyle(size: .small))"
            in parts)
    assert "AboutCredit(drawn: drawn, faces: faces)" in parts
    # stacked at the accessibility sizes, beside each other otherwise
    assert ("if typeSize.isAccessibilitySize { VStack(alignment: .leading, spacing: 0) { parts } } else { "
            "HStack(alignment: .center, spacing: AboutDrawn.footGap) { parts } }") in parts
    # the link: a Link, so the system's browser opens it beside the app (Safari, the Mac's own) - never a web view
    credit = body(words, "struct AboutCredit: View {")
    assert ("let link = AboutBlock.url(drawn.paragraph) if let link, let paragraph = drawn.paragraph { "
            "Link(AboutWords.source(paragraph.source).titled, destination: link) .font(faces.credit) "
            ".foregroundStyle(DWPalette.acc) .buttonStyle(.borderless) .lineLimit(typeSize.isAccessibilitySize ? 3 : 1) "
            ".fixedSize(horizontal: false, vertical: true) .frame(minHeight: faces.target) .contentShape(Rectangle()) }"
            ) in credit
    for text in (source(SECTION), source(MODEL)):
        assert not re.search(r"\bWKWebView\b|\bWebView\b|SFSafariViewController|import\s+WebKit|import\s+SafariServices",
                             text)
    # the subtitle quiet, the paragraph in the second colour - (App Design's amendment) the subtitle drawn closed, or
    # (the phone album page's) only once opened
    assert "Text(subtitle) .font(faces.subtitle) .foregroundStyle(DWPalette.t3)" in words
    assert ("if let subtitle = drawn.subtitle, faces.subtitleShown(drawn, open: open) {" in
            body(words, "struct AboutWordsView: View {"))
    assert "Text(text) .font(faces.words) .foregroundStyle(DWPalette.t2)" in words


def test_the_link_keeps_its_own_target_in_the_phones_list_row():
    # (A4's review) the album page's About is a List row: a Link of the automatic style there takes the whole row as
    # its target. Borderless, as RequestCards', UpNextScreen's and OfflineBanner's buttons in List rows are
    credit = body(code(SECTION), "struct AboutCredit: View {")
    assert credit.count(".buttonStyle(.borderless)") == 1
    assert "destination: link) .font(faces.credit) .foregroundStyle(DWPalette.acc) .buttonStyle(.borderless)" in credit
    for name in ("Requests/RequestCards.swift", "UpNext/UpNextScreen.swift"):
        assert ".buttonStyle(.borderless)" in code(name), name
    # (R18) OfflineBanner's Try again is the look's button now - a ButtonStyle of its own, which keeps its target too
    assert ".buttonStyle(DWButtonStyle())" in code("Root/OfflineBanner.swift")
    # the row the phone's album page puts it in: (About at the top) the first of the album's, over the songs - its
    # sides the hero's, as the hero's own rows have them
    assert ("if about != .absent { AboutShort(slot: about) .listRowInsets(EdgeInsets(top: 0, leading: "
            "AlbumPageLook.heroSide, bottom: 0, trailing: AlbumPageLook.heroSide)) .listRowSeparator(.hidden) "
            ".listRowBackground(Color.clear) }") in code(ALBUM)
    # More's own style is the app's (a ButtonStyle of its own keeps its target in a row too)
    assert "struct DWButtonStyle: ButtonStyle" in code("Look/DWButtonStyle.swift")


def test_wikipedias_credit_is_drawn_as_words_without_a_link():
    # (A4's review) the credit is AboutBlock.credited's: Wikipedia's ALWAYS - plain words in the second colour, as
    # LastfmCredit draws its own, when its link wouldn't go where it says - Last.fm's only with its link
    credit = body(code(SECTION), "struct AboutCredit: View {")
    assert ("} else if let credit = AboutBlock.credited(drawn.paragraph) { Text(AboutWords.source(credit)) "
            ".font(faces.credit) .foregroundStyle(DWPalette.t2) .lineLimit(typeSize.isAccessibilitySize ? 3 : 1) "
            ".fixedSize(horizontal: false, vertical: true) }") in credit
    assert "Text(LastfmWords.credit) .foregroundStyle(DWPalette.t2)" in code("Artist/TopSongsSection.swift")
    block = flat(core("AboutBlock.swift"))
    assert ("public static func credited(_ paragraph: Paragraph?) -> Source? { guard let paragraph else { return nil } "
            "return paragraph.source == .wikipedia || url(paragraph) != nil ? paragraph.source : nil }") in block
    # the foot drawn for it: with More, or a credit to show
    assert "} else if more || AboutBlock.credited(drawn.paragraph) != nil {" in code(SECTION)


def test_the_mac_album_pages_more_opens_the_whole_words_beside_it():
    # (A4's review) the page doesn't scroll, so the words never grow in place there: More (in the block or the row)
    # opens them whole in a popover - the subtitle, every word, the credit - 440 wide, scrolling past 360
    section = code(SECTION)
    assert body(section, "struct AboutWhole: View {") == (
        "struct AboutWhole: View { let drawn: AboutBlock.Drawn let faces: AboutFaces var body: some View { ScrollView { "
        "VStack(alignment: .leading, spacing: faces.gap) { if let subtitle = drawn.subtitle { Text(subtitle) "
        ".font(faces.subtitle) .foregroundStyle(DWPalette.t3) .fixedSize(horizontal: false, vertical: true) } if let "
        "paragraph = drawn.paragraph { Text(paragraph.text) .font(faces.words) .foregroundStyle(DWPalette.t2) "
        ".fixedSize(horizontal: false, vertical: true) .textSelection(.enabled) AboutCredit(drawn: drawn, faces: "
        "faces) } } .padding(AboutDrawn.wholeEdge) .frame(width: AboutDrawn.wholeWidth, alignment: .leading) } "
        ".frame(maxHeight: AboutDrawn.wholeMost) .fixedSize() .presentationBackground(DWPalette.panel) } }")
    assert ("static let wholeWidth: CGFloat = 440 static let wholeEdge: CGFloat = 16 static let wholeMost: CGFloat = 360"
            in body(section, "enum AboutDrawn {"))
    # presented through the app's own wrapper, its models carried on the Mac as a sheet's are
    presenting = code("Shared/Presenting.swift")
    assert ("func appPopover<Shown: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Shown) -> "
            "some View { modifier(CarriedPopover(isPresented: isPresented, shown: content)) }") in presenting
    carried = body(presenting, "private struct CarriedPopover<Shown: View>: ViewModifier {")
    # (27 Nov) its going no longer said - the Library's top measures nothing now
    assert "content.popover(isPresented: isPresented) { shown() .carryingApp(carried) }" in carried
    # the Mac album page alone presents it; the phone's pages never do
    uses = {name: code(name).count(".appPopover(") for name in (SECTION, ALBUM, ARTIST, MAC_ARTIST, MAC_ALBUM)}
    assert uses == {SECTION: 0, ALBUM: 0, ARTIST: 0, MAC_ARTIST: 0, MAC_ALBUM: 1}, uses
    assert code(MAC_ALBUM).count("whole = true") == 2


def test_the_phones_section_is_flat():
    drawn = phone_look.drawn(phone_look.phone_path(phone_look.bare(source(SECTION))))
    assert drawn == [], drawn
    text = phone_look.phone_path(phone_look.bare(source(SECTION)))
    assert not re.search(r"\.bordered|\.borderedProminent|\bDivider\(\)|\bDWRaised\b|\bDWWell\b|\bPhoneCard\b"
                         r"|\bPhoneGroup\b|cornerRadius|RoundedRectangle\(|\bCapsule\b|\.capsule\b|\.shadow\(", text)
    assert "MacGroupBox" not in text
    # (the mutation's guard) a face given the phone's section is found
    planted = source(SECTION).replace("            .padding(.bottom, AboutDrawn.below)\n",
                                      "            .padding(.bottom, AboutDrawn.below)\n"
                                      "            .background(DWPalette.card)\n", 1)
    assert planted != source(SECTION)
    assert phone_look.drawn(phone_look.phone_path(phone_look.bare(planted))) == ["background: DWPalette.card"]
    assert SECTION in phone_look.A4_PAGES and phone_look.A4_PAGES <= phone_look.SLICES


def test_each_device_draws_the_words_in_its_own_faces():
    # the words both draw name none of the phone's pieces: the phone's faces are AboutFaces.phone's alone, the Mac's
    # its pages' own (Typeface's Mac sizes, no target, the drawings' measure)
    section = code(SECTION)
    phone_only = re.compile(r"\bTypeface\.Phone\b|\bPhoneLook\b|\blookHeight\b|\bDWLook\b|\bPhone[A-Z]\w*")
    for opening in ("struct AboutBlockView<Frame: View>: View {", "struct AboutSpoken: ViewModifier {",
                    "struct AboutWordsView: View {", "struct AboutCredit: View {", "struct AboutWhole: View {"):
        assert not phone_only.search(body(section, opening)), opening
    assert body(section, "static var phone: AboutFaces {") == (
        "static var phone: AboutFaces { AboutFaces(subtitle: Typeface.Phone.text(.small), words: Typeface.subheadline, "
        "credit: Typeface.Phone.text(.small), gap: AboutDrawn.gap, target: CGFloat(DWLook.here.target), measure: nil) }")
    assert len(phone_only.findall(section)) == 3
    assert "var footLeast: CGFloat? = nil" in body(section, "struct AboutFaces {")
    # (About at the top) the words at the drawings' small (12) in the headers, as Artist.dc.html's and Album.dc.html's
    # `.s` - the artist's in its 640, the album's in its 420
    assert body(code(MAC_ARTIST), "private enum MacAboutDrawn {") == (
        "private enum MacAboutDrawn { static let faces = AboutFaces(subtitle: Typeface.Mac.text(.small), words: "
        "Typeface.Mac.text(.small), credit: Typeface.Mac.text(.small), gap: AboutDrawn.gap, target: 0, measure: "
        "AboutDrawn.macMeasure) }")
    # (A4's review) the Mac album page's foot always drawn, a small button tall, so the lines' height never waits on a
    # measure; its row the same button tall, 10 under the status words
    assert body(code(MAC_ALBUM), "private enum MacAlbumAboutDrawn {") == (
        "private enum MacAlbumAboutDrawn { static let faces = AboutFaces(subtitle: Typeface.Mac.text(.small), words: "
        "Typeface.Mac.text(.small), credit: Typeface.Mac.text(.small), gap: AboutDrawn.gap, target: 0, measure: "
        "AboutDrawn.macAlbumMeasure, footLeast: CGFloat(MacLook.smallButtonHeight)) static let rowTall = "
        "Double(AboutDrawn.macAlbumAbove) + MacLook.smallButtonHeight static var line: Double { if #available(iOS "
        "26.0, *) { return Double(Typeface.lineHeight) } return 1.448 } static var block: Double { "
        "Double(AboutDrawn.macAlbumAbove) + line * Typeface.Mac.Size.label.rawValue + gap + line * small + gap + "
        "Double(AboutBlock.lines) * line * small + gap + MacLook.smallButtonHeight } static var before: Double { 22 + 14 "
        "+ line * small + 6 + 4 * line * Typeface.Mac.Size.base.rawValue + 6 + MacLook.smallButtonHeight + 12 } static "
        "let beforeRow = 12 + MacLook.smallButtonHeight private static var small: Double { "
        "Typeface.Mac.Size.small.rawValue } private static var gap: Double { Double(AboutDrawn.gap) } }")
    for name in (MAC_ARTIST, MAC_ALBUM):
        assert "AboutSection(" not in code(name) and "faces: .phone" not in code(name), name
    assert body(section, "enum AboutDrawn {") == (
        "enum AboutDrawn { static let below: CGFloat = 8 static let gap: CGFloat = 6 static let footGap: CGFloat = 16 "
        "static let macMeasure: CGFloat = 640 static let macAlbumMeasure: CGFloat = 420 static let macAlbumAbove: "
        "CGFloat = 10 static let macArtistAbove: CGFloat = 8 static let macRowGap: CGFloat = 12 static let wholeWidth: "
        "CGFloat = 440 static let wholeEdge: CGFloat = 16 static let wholeMost: CGFloat = 360 static let settle = "
        "Animation.easeOut(duration: 0.28) }")
    for text in (section, code(MAC_ALBUM), code(MAC_ARTIST)):
        assert "openMost:" not in text and "macOpenMost" not in text and "faces.openMost" not in text
    # the Mac album page: About's least - its row - counted in the hero's least, and so in what the songs' box has
    # left, never its drawn height
    page = code(MAC_ALBUM)
    assert "+ heroLeast + propertiesTall)" in page and "aboutTall" not in page and "heroTall" not in page
    assert "private var heroLeast: Double { max(Double(Drawn.cover), wordsTall + aboutLeast) }" in page
    assert "private var aboutLeast: Double { aboutShown ? MacAlbumAboutDrawn.rowTall : 0 }" in page


# ----------------------------------------------------------------------------- the Mac album page's arithmetic

#? the page, measured from the bottom of the window (Platform's Window): the smallest window's 600 and the opening
#? window's 820, less the toolbar and the status bar - the reviewer's 442 and 662
PAGES = (442, 662)
#? Properties as drawn: its box at four lines and at five (a folder)
PROPERTIES = (100, 112)
#? the hero: the cover, 132 - the words beside it as tall, or taller
HERO = 132


def line(points: float, name: str = "MPLUS1-Regular", held: bool = True) -> float:
    """One line of M PLUS 1 at `points`: held (1 Dec, Typeface's heldLines(), from iOS 26 - macOS 26 on the Mac) at the
    boards' 1.35 of its size; else as CoreText lays the face (hhea's ascender, descender and gap)."""
    if held:
        return 1.35 * points
    ascender, descender, gap = fonts.vertical(name)
    return (ascender - descender + gap) * points


def mac_block(above: float, held: bool = True) -> float:
    """About's block in a Mac header, as AboutPlace lays it - its words, or the room for them: `above` over it, the
    heading's line (the legend's 11.5, semibold), 6, the subtitle's line (12), 6, the three lines of the paragraph
    (12), 6, the foot - More and the link, a small button tall (22)."""
    return (above + line(11.5, "MPLUS1-SemiBold", held) + 6 + line(12, held=held) + 6 + 3 * line(12, held=held) + 6
            + 22)


def a4_block(held: bool = True) -> float:
    """About as A4 drew it on the Mac album page, under Properties: its group box 22 under it - 14 over the subtitle's
    line (12), 6, four lines of the paragraph (13), 6, the foot (22), 12 under."""
    return 22 + 14 + line(12, held=held) + 6 + 4 * line(13, held=held) + 6 + 22 + 12


def test_the_mac_album_page_keeps_the_songs_least_and_about_in_its_hero():
    # (A4's review) The page doesn't scroll and its songs' box has priority 1. (About at the top, 2 Dec) About is the
    # last of the hero's words now, the hero laid out first (priority 2) in what the songs' box's least and Properties
    # leave it, and About last in the hero (-1): its lines at their own height or - not fitting - one row. The box's
    # least is taken less the hero at ITS least (heroLeast): the cover, or the words beside it and About's row,
    # whichever is taller - measured words and a number, never About as drawn. (App Design's amendment, 2 Dec) And About
    # unfolds only where the songs lose nothing by it against the page as A4 drew it (About under Properties: its block
    # when that fit over the box's least, else its row) - else its row, whatever the room. Worked here with the bundled
    # faces:
    rows = {"small": 30, "medium": 40, "large": 52}
    header, edge = 24, 2
    rowsize = flat(core("MacRowSize.swift"))
    assert ("public func boxLeast(rows: Int, headings: Int) -> Double { min(MacLook.headerHeight + rowHeight * 3, "
            "boxHeight(rows: rows, headings: headings)) }") in rowsize
    assert ("MacLook.headerHeight + rowHeight * Double(max(rows, 0)) + MacLook.groupRowHeight * Double(max(headings, "
            "0)) + 2") in rowsize
    looks = flat(core("MacLook.swift"))
    assert "public static let headerHeight: Double = 24" in looks
    assert "public static let smallButtonHeight: Double = 22" in looks
    assert "public static let chipHeight: Double = 19" in looks
    for name, points in rows.items():
        assert f"case .{name}: return {'MacLook.rowHeight' if name == 'small' else points}" in rowsize, name
    assert "public static let rowHeight: Double = 30" in looks
    # the page's own numbers: 20 above, 16 below, 18 over the box, the cover 132
    page = code(MAC_ALBUM)
    for name, points in (("top", 20), ("bottom", 16), ("boxAbove", 18), ("cover", 132)):
        assert f"static let {name}: CGFloat = {points}" in page, name
    edges = 20 + 16 + 18
    typeface = code("Shared/Typeface.swift")
    for size, points in (("h1", 28), ("h3", 18), ("base", 13), ("small", 12), ("label", 11.5)):
        assert f"case {size} = {points}" in typeface, size
    # the hero's words: the title (h1, bold: one line, or two), 4, the artist (h3), 4, the meta line (13), 4, the
    # played line (12), 10, the chips (19) - or with no played line, or only the title and the chips
    hero = body(page, "private var hero: some View {")
    assert hero.count(".padding(.top, 4)") == 3 and "chips .padding(.top, 10)" in hero
    assert ".lineLimit(2) .accessibilityAddTraits(.isHeader)" in hero

    def words(kind: str, held: bool) -> float:
        title = line(28, "MPLUS1-Bold", held)
        if kind == "short":
            return title + 10 + 19
        drawing = title + 4 + line(18, held=held) + 4 + line(13, held=held) + 4 + line(12, held=held) + 10 + 19
        if kind == "unplayed":
            return drawing - 4 - line(12, held=held)
        return drawing + (title if kind == "two lines" else 0)

    # About: the block 10 under the status words, or the row - 10 under them, a small button tall (its heading shorter);
    # A4's block and its row (12 under Properties, a small button tall)
    row = 10 + 22
    assert line(11.5, "MPLUS1-SemiBold") < 22 and line(11.5, "MPLUS1-SemiBold", held=False) < 22
    assert [round(mac_block(10, held), 1) for held in (True, False)] == [130.3, 136.2]
    assert [round(a4_block(held), 1) for held in (True, False)] == [168.4, 174.7]
    assert [round(words("drawing", held), 1) for held in (True, False)] == [136.9, 143.8]
    before_row = 12 + 22

    def drawn(tall: float, songs: int, height: float, properties: float, held: bool, kind: str) -> tuple:
        """The page as it draws now - About's height (its block or its row) and the songs' box - and the box as A4
        drew it, in a window `tall`."""
        block = mac_block(10, held)
        hero_words = words(kind, held)
        whole = header + height * songs + edge
        floor = min(header + height * 3, whole)
        # aboutUnfolds: AboutBlock.MacAlbumRoom - the box with About unfolded against A4's
        unfolded = min(whole, tall - edges - properties - max(HERO, hero_words + block))
        room4 = tall - edges - properties - max(HERO, hero_words)
        least4 = min(floor, max(room4 - before_row, 0))
        a4 = a4_block(held) if a4_block(held) <= room4 - least4 else before_row
        before = min(whole, room4 - a4)
        unfolds = unfolded >= floor and unfolded >= before
        # the fit, as before: the hero offered what the box's least (taken less the hero's least) leaves
        room = tall - edges - max(HERO, hero_words + row) - properties
        least = min(floor, max(room, 0))
        fits = hero_words + block <= tall - edges - least - properties
        about = block if unfolds and fits else row
        box = min(whole, tall - edges - max(HERO, hero_words + about) - properties)
        return about, box, least, before, floor

    for tall, songs, (size, height), properties, held, kind in itertools.product(
            PAGES, (3, 20), rows.items(), PROPERTIES, (True, False), ("short", "unplayed", "drawing", "two lines")):
        about, box, least, before, floor = drawn(tall, songs, height, properties, held, kind)
        said = (tall, songs, size, properties, held, kind)
        # the songs' least always wins, and About is never 0 nor a sliver: its block or its row
        assert box >= least - 0.01 and about >= row, said
        assert edges + max(HERO, words(kind, held) + about) + box + properties <= tall + 0.01, said
        # the songs never lose against A4's page: their box as drawn never shorter than A4's
        assert box >= before - 0.01, said
        if tall == 662:
            # at the opening window's height the box's least untouched, and the lines at every size - but where the
            # songs would lose by them: a two-line title at Large beside twenty songs; on a Mac before macOS 26, beside
            # twenty songs and five-line Properties, the drawing's hero at Large and a two-line title at Medium; and
            # where they never fit, as built (a two-line title at Large beside five-line Properties, before macOS 26)
            assert least == floor, said
            rows_at_662 = {(20, "large", 100, True, "two lines"), (20, "large", 112, True, "two lines"),
                           (20, "large", 100, False, "two lines"), (20, "large", 112, False, "two lines"),
                           (20, "large", 112, False, "drawing"), (20, "medium", 112, False, "two lines"),
                           (3, "large", 112, False, "two lines")}
            assert about == (row if (songs, size, properties, held, kind) in rows_at_662 else mac_block(10, held)), said
        else:
            # at the smallest, the row; the box's least then 100 to 120 beside the drawing's hero - Small's 114 kept
            # with four-line Properties on macOS 26
            assert about == row, said
            if kind == "drawing":
                assert 100 <= least <= 120, said
                if size == "small" and properties == 100 and held:
                    assert least == header + 3 * 30, said

    # the flip, as a window is dragged: the first whole height the lines are drawn at - the drawing's album of twenty,
    # four-line Properties, macOS 26 - 574 at Small, 604 at Medium, 640 at Large: 38 over where they first fit beside
    # the cover (536, 566, 602), A4's block under Properties costing the songs more than About's lines in the hero
    # from there. The windows between, the row (AboutBlockTests: theMacAlbumUnfoldsOnlyWhereTheSongsLoseNothing)
    def first(size: str, fit_only: bool = False) -> int:
        for tall in range(400, 900):
            about, box, least, before, floor = drawn(tall, 20, rows[size], 100, True, "drawing")
            if fit_only:
                hero_words = words("drawing", True)
                room = tall - edges - max(HERO, hero_words + row) - 100
                if hero_words + mac_block(10) <= tall - edges - min(floor, max(room, 0)) - 100:
                    return tall
            elif about != row:
                return tall
        raise AssertionError(size)

    assert [first(size) for size in rows] == [574, 604, 640]
    assert [first(size, fit_only=True) for size in rows] == [536, 566, 602]
    # the rule as the page takes it: Core's, from what never turns on the choice; the lines' and A4's heights from the
    # line as drawn (held at 1.35, else M PLUS 1's own: its ascender and descender, every weight alike)
    block = flat(core("AboutBlock.swift"))
    assert ("public func songs(about: Double) -> Double { min(whole, page - edges - properties - max(cover, words + "
            "about)) }") in block
    assert ("public func songsBefore(block: Double, row: Double) -> Double { let room = page - edges - properties - "
            "max(cover, words) let least = min(self.least, max(room - row, 0)) return min(whole, room - (block <= room "
            "- least ? block : row)) }") in block
    assert ("public func unfolds(block: Double, before: (block: Double, row: Double)) -> Bool { let unfolded = "
            "songs(about: block) return unfolded >= least && unfolded >= songsBefore(block: before.block, row: "
            "before.row) }") in block
    assert body(page, "private var aboutUnfolds: Bool? {") == (
        "private var aboutUnfolds: Bool? { guard pageTall > 0, wordsTall > 0, propertiesTall > 0 || !propertiesDrawn "
        "else { return nil } let "
        "songs = desk.model.songs.count let headings = MacAlbumFacts.songLines(desk.model.songs, headings: "
        "desk.model.headings).count - songs let room = AboutBlock.MacAlbumRoom(page: pageTall, edges: "
        "Double(Drawn.top + Drawn.bottom + Drawn.boxAbove), cover: Double(Drawn.cover), words: wordsTall, properties: "
        "propertiesTall, whole: rowSize.boxHeight(rows: songs, headings: headings), least: rowSize.boxLeast(rows: "
        "songs, headings: headings)) return room.unfolds(block: MacAlbumAboutDrawn.block, before: (block: "
        "MacAlbumAboutDrawn.before, row: MacAlbumAboutDrawn.beforeRow)) }")
    assert page.count("aboutUnfolds") == 2
    # (About at the top's third review) Properties waited on only when it draws its box: with no facts (no year, no
    # Added, no Format or Size, no folder) it draws nothing and is never measured - About would have stayed unseen,
    # untouchable and unread for the page's life. The box and the wait ask the same facts
    assert body(page, "private var propertiesDrawn: Bool {") == (
        "private var propertiesDrawn: Bool { guard let album = desk.model.album else { return false } return "
        "!propertyFacts(album).isEmpty }")
    assert ("@ViewBuilder private func properties(_ album: Album) -> some View { let facts = propertyFacts(album) "
            "let left") in page
    assert "if !facts.isEmpty { MacGroupBox(legend: MacAlbumFacts.Words.properties" in page
    assert page.count("propertyFacts(album)") == 2 and page.count("MacAlbumFacts.properties(") == 1
    # (About at the top's second review) what About draws follows it: nil - unseen - until measured, the first choice
    # at once, a flip after it (the Played line or the chips coming in near the height) eased, at once with Reduce
    # Motion
    assert "@State private var aboutFolding: Bool?" in page
    assert ("pageTall = now } .onChange(of: aboutUnfolds, initial: true) { (_: Bool?, now: Bool?) -> Void in guard let "
            "now, aboutFolding != nil else { aboutFolding = now return } withAnimation(reduceMotion ? nil : "
            "AboutDrawn.settle) { aboutFolding = now } }") in page
    assert page.count("aboutFolding = now") == 2
    assert "@Environment(\\.accessibilityReduceMotion) private var reduceMotion" in page
    ascender, descender, gap = fonts.vertical("MPLUS1-Regular")
    assert round(ascender - descender + gap, 3) == 1.448
    assert all(fonts.vertical(name) == (ascender, descender, gap) for name in ("MPLUS1-SemiBold", "MPLUS1-Bold"))
    assert "static let lineHeight: CGFloat = 1.35" in typeface
    # the least as the page takes it: the room left by the hero's least, Core's clamp
    assert ("let least = CGFloat(rowSize.boxLeast(rows: rows.count, headings: headings, room: boxRoom))" in
            body(page, "private func songs("))


def test_the_room_is_the_blocks_own_held_unseen_and_closes_once():
    # (About at the top, 2 Dec) While an answer is still to come the place is held at the block's own height: the very
    # frame the page draws its words in, laid out with Core's stand-in - every part (a subtitle, words past the lines,
    # More, a link) - hidden, never read by VoiceOver; the words and the room fade in and out
    section = code(SECTION)
    assert body(section, "struct AboutPlace<Frame: View>: View {") == (
        "struct AboutPlace<Frame: View>: View { let slot: AboutBlock.Slot let faces: AboutFaces var opens: (() -> "
        "Void)? = nil @ViewBuilder let frame: (AboutWordsElement) -> Frame @State private var held = false var body: "
        "some View { switch slot { case .words(let drawn): AboutBlockView(drawn: drawn, faces: faces, opens: opens, "
        "landed: held, frame: frame) .transition(.opacity) case .room: frame(AboutWordsView(drawn: AboutBlock.room, "
        "faces: faces, open: false, overflows: .constant(true), toggle: {}) .modifier(AboutSpoken(drawn: "
        "AboutBlock.room, more: nil, toggle: {}, heading: faces.spokenHeading))) .hidden() .accessibilityHidden(true) "
        ".transition(.opacity) .onAppear { held = true } case .absent: EmptyView() } } }")
    assert body(section, "struct AboutSection: View {") == (
        "struct AboutSection: View { let slot: AboutBlock.Slot var body: some View { AboutPlace(slot: slot, faces: "
        ".phone) { (words: AboutWordsElement) in VStack(alignment: .leading, spacing: 0) { "
        "ArtistSectionHead(words: AboutWords.heading) { EmptyView() } words } .padding(.bottom, AboutDrawn.below) } } }")
    # the first frame drawn as it is - a kept answer at once, no fade - every change after it eased over the web's
    # 280 ms (easing out), at once with Reduce Motion
    assert body(section, "struct AboutEasing: ViewModifier {") == (
        "struct AboutEasing: ViewModifier { let now: AboutBlock.Slot @Binding var shown: AboutBlock.Slot? "
        "@Environment(\\.accessibilityReduceMotion) private var reduceMotion func body(content: Content) -> some View { "
        "content.onChange(of: now, initial: true) { (_: AboutBlock.Slot, now: AboutBlock.Slot) -> Void in guard shown "
        "!= nil else { shown = now return } withAnimation(reduceMotion ? nil : AboutDrawn.settle) { shown = now } } } }")
    assert "static let settle = Animation.easeOut(duration: 0.28)" in section
    # what a page holds: Showing's word once its ask has run - before it, the session's answer read at once (first)
    model = code(MODEL)
    assert body(model, "func slot(for page: String, person: Int,") == (
        "func slot(for page: String, person: Int, question: AboutBlock.Question, online: Bool) -> AboutBlock.Slot { if "
        "let slot = showing.slot(for: page, online: online) { return slot } let kept = Self.session.person == person ? "
        "Self.session.kept : AboutBlock.Kept() return AboutBlock.first(question, page: page, kept: kept, online: "
        "online, now: Self.now()) }")
    # Core: the room only while an answer is to come, deadwax in reach and the room never closed; closed once for the
    # page's life by a "none", nothing to ask by, or deadwax out of reach (AboutBlockTests work each through)
    block = flat(core("AboutBlock.swift"))
    assert ("public func slot(for page: String, online: Bool) -> Slot? { guard self.page == page else { return nil } if "
            "let drawn { return .words(drawn) } return online && !settled && !closed ? .room : .absent }") in block
    assert "if drawn == nil && (settled || !online) { closed = true }" in block
    assert "self.page = page drawn = nil closed = false }" in block and block.count("closed = true") == 1
    assert "public private(set) var closed = false" in block
    # the room's stand-in: one line of subtitle, words that run past three lines at the widest measure the app draws
    # them in (the Mac artist page's 640, at 12) half as wide again, and a link that goes where it says
    assert ('public static let room = Drawn(paragraph: Paragraph(text: String(repeating: "words ", count: 160), source: '
            '.lastfm, url: "https://www.last.fm/music"), subtitle: "words")') in block
    assert fonts.words("words ", 12) * 160 > 3 * 640 * 1.5 and fonts.words("words", 13) < PAGE
    # its height, so: the phone's (Large) the heading's 38, the subtitle's line (13), 6, three lines (15), 6, the foot
    # a finger's 44, 8 under it; the Mac album page's 10 over its block, the artist page's 8
    looks = core("DWLook.swift")
    phone_looks = looks[looks.index("static let onPhone = DWLook("):]
    assert number(phone_looks, "groupRowHeight") == 38 and number(phone_looks, "target") == 44
    phone = 38 + line(13) + 6 + 3 * line(15) + 6 + 44 + 8
    assert [round(phone, 1), round(mac_block(10), 1), round(mac_block(8), 1)] == [180.3, 130.3, 128.3]
    # (App Design's amendment) the phone's album page's, short: no heading, no subtitle closed, two lines (15), 6, the
    # foot a finger's 44, 8 under it - 98.5 at Large, its room the same block laid out (AboutShort's AboutPlace)
    assert round(2 * line(15) + 6 + 44 + 8, 1) == 98.5
    assert "AboutPlace(slot: slot, faces: .phoneShort)" in body(section, "struct AboutShort: View {")


# ----------------------------------------------------------------------------- (About at the top's review)

def test_the_mac_artists_band_never_moves_above_about():
    # The band's picture is set on the name's lines, never centred on the words column with About in it: About's room
    # closing, or words landing at another height, grew or shrank that column and slid the picture (some 49 points) and
    # the name (some 15). The band laid out from its top, grown downward only
    mac = code(MAC_ARTIST)
    band = body(mac, "private func band(")
    assert "return HStack(alignment: .nameLines, spacing: Drawn.bandGap) {" in band
    assert "alignment: .center" not in band
    assert ("ArtistHeroPicture(managing: desk.managing, coverArt: model.coverArt, side: Drawn.picture, pixels: "
            "CoverSize.tile, name: model.name) .alignmentGuide(.nameLines) { (picture: ViewDimensions) -> CGFloat in "
            "picture[VerticalAlignment.center] - Drawn.pictureDrop }") in band
    assert (".alignmentGuide(.nameLines) { (lines: ViewDimensions) -> CGFloat in lines[VerticalAlignment.center] }"
            in band)
    assert (".fixedSize() .alignmentGuide(.nameLines) { (chips: ViewDimensions) -> CGFloat in "
            "chips[VerticalAlignment.center] - Drawn.pictureDrop }") in band
    assert band.count(".alignmentGuide(") == 3
    assert ("private extension VerticalAlignment { enum NameLines: AlignmentID { static func defaultValue(in "
            "dimensions: ViewDimensions) -> CGFloat { dimensions[VerticalAlignment.center] } } static let nameLines = "
            "VerticalAlignment(NameLines.self) }") in mac
    assert (".padding(.horizontal, Drawn.side) .padding(.top, Drawn.bandTop) .padding(.bottom, 12) .frame(maxWidth: "
            ".infinity, minHeight: Drawn.band, alignment: .topLeading)") in band
    assert ("static let band: CGFloat = 132 static let picture: CGFloat = 88 static let bandTop: CGFloat = 22 static let "
            "pictureDrop: CGFloat = 12") in body(mac, "enum Drawn {")
    # where the drawing sets the picture against the name (Artist.dc.html: its 88 centred in the 132 band beside the
    # h1 at 1.15, 3, the facts line, 8 and the description's one line at 1.35): 22 under the band's top, its centre 12
    # under the name's lines' own
    name_lines = 28 * 1.15 + 3 + 1.35 * 13
    column = name_lines + 8 + 1.35 * 12
    column_top = (132 - column) / 2
    assert (132 - 88) / 2 == 22
    assert round((22 + 88 / 2) - (column_top + name_lines / 2)) == 12

    def laid(about: float, set_on_lines: bool) -> tuple:
        """The picture's and the name's tops in the band, About `about` tall under the name's lines (the h1 held, 3,
        the facts, 3, Last.fm's listeners)."""
        lines = line(28, "MPLUS1-Bold") + 3 + line(13) + 3 + line(12)
        if set_on_lines:
            # each part's top against the name's lines' centre, the band's content from its top
            picture, name = -(88 / 2) + 12, -lines / 2
            top = min(picture, name)
            return round(22 + picture - top, 2), round(22 + name - top, 2)
        tall = max(88, lines + about) + 24
        band = max(132, tall)
        content = band - 24
        return round(12 + (content - 88) / 2, 2), round(12 + (content - lines - about) / 2, 2)

    sizes = (0, round(mac_block(8), 1), 100.1, 180)
    assert len({laid(about, True) for about in sizes}) == 1
    # (the mutation's guard) centred, the room's closing moved them
    centred = [laid(about, False) for about in sizes]
    assert len(set(centred)) == len(sizes)
    assert round(centred[1][0] - centred[0][0]) == 49


def test_the_mac_artists_band_reads_its_name_then_its_chips_then_about():
    # (About at the top's review) VoiceOver read the chips ("6 in your library") after About's whole paragraph once
    # About was in the words column: the name's lines first, then the chips, then About, as before About came into
    # the band - sorted within the band
    band = body(code(MAC_ARTIST), "private func band(")
    assert ("lines[VerticalAlignment.center] } .accessibilityElement(children: .contain) .accessibilitySortPriority(2) "
            "if case .theirs = standing { about }") in band
    assert ("chips[VerticalAlignment.center] - Drawn.pictureDrop } .accessibilityElement(children: .contain) "
            ".accessibilitySortPriority(1) } .accessibilityElement(children: .contain) .padding(.horizontal, "
            "Drawn.side)") in band
    assert band.count(".accessibilitySortPriority(") == 2
    # About at the default (0), last; the picture never read
    assert "accessibilitySortPriority" not in body(code(MAC_ARTIST), "private var about: some View {")
    assert ".clipShape(Circle()) .accessibilityHidden(true)" in body(code(ARTIST), "struct ArtistHeroPicture: View {")
    assert ".accessibilityHidden(true)" in body(code("Library/ArtistsScreen.swift"), "struct ArtistPicture: View {")


def test_the_phones_album_page_draws_about_short_and_only_there():
    # (App Design's amendment, 2 Dec) The phone's album page: no heading drawn (the page draws no section headings),
    # no subtitle until More, the words at two lines, More and the link as everywhere - and VoiceOver's headings still
    # stop at About, the words' element being it. Every other page draws About whole
    section = code(SECTION)
    assert body(section, "struct AboutShort: View {") == (
        "struct AboutShort: View { let slot: AboutBlock.Slot var body: some View { AboutPlace(slot: slot, faces: "
        ".phoneShort) { (words: AboutWordsElement) in words .padding(.bottom, AboutDrawn.below) } } }")
    assert body(section, "static var phoneShort: AboutFaces {") == (
        "static var phoneShort: AboutFaces { var faces = phone faces.lines = AboutBlock.shortLines "
        "faces.closedSubtitle = false faces.spokenHeading = true return faces }")
    assert ("var lines: Int = AboutBlock.lines var closedSubtitle = true var spokenHeading = false" in
            body(section, "struct AboutFaces {"))
    # More drawn for a subtitle kept for it, even where the words fit their lines - never out of reach; (About at the
    # top's second review) and the subtitle alone - no words under it - drawn closed, with no More: Core's rules
    # (AboutBlockTests' theSubtitleAloneIsDrawnAndOffersNoMore), which every page's faces ask
    assert body(section, "func subtitleShown(") == (
        "func subtitleShown(_ drawn: AboutBlock.Drawn, open: Bool) -> Bool { AboutBlock.subtitleShown(drawn, "
        "closedSubtitle: closedSubtitle, open: open) }")
    assert body(section, "func more(") == (
        "func more(_ drawn: AboutBlock.Drawn, overflows: Bool, open: Bool) -> Bool { AboutBlock.moreShown(drawn, "
        "closedSubtitle: closedSubtitle, overflows: overflows, open: open) }")
    assert section.count("faces.more(drawn, overflows: overflows, open: open)") == 2
    assert section.count("faces.subtitleShown(drawn, open: open)") == 1
    assert "waits" not in section and "closedSubtitle ||" not in section
    rules = flat(core("AboutBlock.swift"))
    assert body(rules, "public static func subtitleShown(") == (
        "public static func subtitleShown(_ drawn: Drawn, closedSubtitle: Bool, open: Bool) -> Bool { closedSubtitle "
        "|| open || drawn.paragraph == nil }")
    assert body(rules, "public static func moreShown(") == (
        "public static func moreShown(_ drawn: Drawn, closedSubtitle: Bool, overflows: Bool, open: Bool) -> Bool { "
        "guard drawn.paragraph != nil else { return false } let held = !subtitleShown(drawn, closedSubtitle: "
        "closedSubtitle, open: false) && drawn.subtitle?.isEmpty == false return overflows || open || held }")
    assert "ArtistSectionHead" not in body(section, "struct AboutShort: View {")
    assert section.count(".phoneShort") == 1 and section.count("faces.spokenHeading") == 3
    # the album page alone - the phone's artist page whole, the Mac's pages their own
    counts = {name: (code(name).count("AboutShort("), code(name).count("AboutSection("))
              for name in (ALBUM, ARTIST, MAC_ALBUM, MAC_ARTIST)}
    assert counts == {ALBUM: (1, 0), ARTIST: (0, 1), MAC_ALBUM: (0, 0), MAC_ARTIST: (0, 0)}, counts
    assert "faces: .phone)" in body(section, "struct AboutSection: View {")


def test_the_new_views_hold_only_tokens_and_core_words():
    left = []
    for name in (SECTION, MODEL):
        text = phone_look.bare(source(name))
        for what, pattern in (("a colour made", r"\bColor\s*\((?!\))|\bUIColor\b"),
                              ("a colour by number", r"0x[0-9a-fA-F]{6}"),
                              ("an opacity of its own", r"\.opacity\(\s*0?\.[0-9]"),
                              ("a system colour", r"\.foregroundStyle\(\.(primary|secondary|tertiary|red|white)\)"),
                              ("a font of its own", r"\.system\(|Font\.(system|custom)|\.monospaced\(\)"),
                              ("the old palette", r"\bPalette\.\w+|(?<!DW)\bCorners\.\w+"),
                              ("a view erased", r"\bAnyView\b"), ("a device branch", r"#if\b"),
                              ("digits drawn alike", r"\.monospacedDigit\(\)")):
            if re.search(pattern, text):
                left.append(f"{name}: {what} - {re.search(pattern, text).group(0)}")
        # the words are Core's: no literal of its own; the block plays nothing
        assert not re.search(r'(?:Text|Button|Label|Link)\("', source(name)), name
        assert "player." not in source(name), name
    assert not left, left


# ----------------------------------------------------------------------------- at the largest text sizes

#? the phone's text sizes, by Dynamic Type's size: the footnote's (the subtitle, the link), the subheadline's (the
#? heading, the paragraph) - Apple's table, as A2's tests read it
FOOTNOTE = {"large": 13, "xxxLarge": 19, "AX3": 33, "AX5": 44}
SUBHEADLINE = {"large": 15, "xxxLarge": 21, "AX3": 36, "AX5": 49}
#? the narrowest phone's page: 375 points less the artist page's 16 either side (the album page's List rows the same)
PAGE = 375 - 2 * 16


def number(text: str, name: str) -> float:
    """A size DWLook's phone is made with (`name: 6,`)."""
    return float(re.search(rf"\b{name}:\s*([\d.]+),", text).group(1))


def test_the_foot_fits_a_375_point_phone_at_every_text_size():
    look = core("DWLook.swift")
    phone = look[look.index("static let onPhone = DWLook("):]
    padding = number(phone, "smallButtonPadding")
    target = number(phone, "target")
    assert (padding, target) == (6, 44)
    small_button = 13.5  # Typeface.Look's .smallButton on the phone, relative to the footnote
    assert "case .smallButton: return (13.5, .footnote)" in source("Shared/Typeface.swift")
    links = [re.search(rf'case \.{kind}: return "([^"]+)"', core("AboutWords.swift")).group(1)
             for kind in ("wikipedia", "lastfm")]
    assert links == ["From Wikipedia", "More on Last.fm"]
    buttons = [re.search(rf'public static let {kind} = "([^"]+)"', core("AboutWords.swift")).group(1)
               for kind in ("more", "less")]
    # up to xxxLarge, side by side on one line: the button (44 wide at least), the gap, the link
    footnote = FOOTNOTE["xxxLarge"]
    button = max(target, max(fonts.words(word, small_button * footnote / 13, "medium") for word in buttons) + 2 * padding)
    for link in links:
        assert button + 16 + fonts.words(link, footnote) <= PAGE, link
    # at the accessibility sizes, stacked: the button on its one line, the link within its three
    for size in ("AX3", "AX5"):
        footnote = FOOTNOTE[size]
        for word in buttons:
            assert fonts.words(word, small_button * footnote / 13, "medium") + 2 * padding <= PAGE, (size, word)
        for link in links:
            assert fonts.words(link, footnote) <= 3 * PAGE, (size, link)
            # no word of it wider than the page: it wraps between words, never inside one
            assert max(fonts.words(part, footnote) for part in link.split()) <= PAGE, (size, link)
    # the heading on its line at AX5 (ArtistSectionHead: the subheadline, semibold)
    heading = re.search(r'public static let heading = "([^"]+)"', core("AboutWords.swift")).group(1)
    assert fonts.words(heading, SUBHEADLINE["AX5"], "semibold") <= PAGE
    # the lines are lines of the paragraph's own size: they grow with it (no height of their own)
    words = body(code(SECTION), "struct AboutWordsView: View {")
    assert not re.search(r"\.frame\((?:min|max)?[hH]eight: (?!least\b)", words), words
    assert "if let least = faces.footLeast {" in words
    # the Mac: the link on one line in the measure, at its small (12) - (About at the top) the album page's 420 too
    for link in links:
        assert fonts.words(link, 12) <= 420 < 640
