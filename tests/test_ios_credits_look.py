"""
Credits on Info, slice C2 (notes/ios.md "Credits on Info, slice C2 (27 Nov)"; deadwax-plans/credits.md, credits-c2.md) -
what the app draws and asks, read from its source (ios/App/Info: CreditsGroup.swift, CreditsModel.swift, SongInfo.swift,
InfoView.swift; and the album pages' and the dock's parts of Info for any song). Core's words and rules are
DeadwaxCoreTests' CreditsTests, on the route's own answers (tests/test_ios_credits_contract.py holds those to the route):

  - Where: on the phone a Credits group between This song and The album (iInfo), on the Mac a Credits box between the
    ways on and Properties (MacInfoSong) - each drawn from Core's CreditsBlock, never words of its own.
  - The look: the phone's flat, its rows on hairlines with no face (PhoneGroup, DWRule), the Mac's the dock's own
    group box; tokens only - no old Palette, no system text styles, materials, bordered buttons or inset lists, no
    monospaced digits; a row one VoiceOver element.
  - The way out: "Add them on MusicBrainz" opens beside the app (the environment's openURL, CreditsAction.page alone);
    "Choose a release in Edit album" only for someone the web gives the album's Edit (Managing.albumEdit), with deadwax
    in reach.
  - The asks: when Info shows a song, keyed on the person, the song and whether deadwax can be reached, in a task of
    their own (the rest of Info never waits); the one call, an answer landing only through CreditsAsk.Showing's newest
    ask, kept only through CreditsAsk.Kept (never `unavailable` nor a failure); the Mac's selection rested first.
  - Info for any song of an album page: "Song info" on a song row's ••• (and its VoiceOver action) - the phone's sheet,
    the Mac's row selected and Info shown in the side panel, which follows the selection (MacSelection's `.song`).
"""

import hashlib
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
GROUP = "Info/CreditsGroup.swift"
MODEL = "Models/CreditsModel.swift"
SONG_INFO = "Info/SongInfo.swift"
INFO = "Info/InfoView.swift"
QUEUE_MENU = "Player/QueueMenu.swift"
TRACK_ROW = "Album/TrackRow.swift"
ALBUM = "Album/AlbumView.swift"
MAC_ALBUM = "Mac/Album/MacAlbumPage.swift"
SELECTION = "Mac/Frame/MacSelection.swift"
PANELS = "Player/MacPanels.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_credits_look_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


dock = _load("test_ios_dock_look")
code, flat, member, old_look = dock.code, dock.flat, dock.member, dock.old_look


def source(name: str) -> str:
    return code((APP / name).read_text(encoding="utf-8"))


# ----------------------------------------------------------------------------- where

#? Info sorted (2 Dec, iInfoSorted / MacInfoHeads): Credits moved up - the first group under the ways on, above The
#? song (it was between This song and The album on the phone, and between the ways on and Properties on the Mac)
def test_the_phones_credits_are_the_first_group_under_the_ways_on():
    about = flat(member(source(INFO), "private func phoneAbout"))
    ways = about.index("goes(entry, card: card,")
    credits = about.index("PhoneCreditsGroup(state: state, canEdit: canEdit(entry),")
    song = about.index("PhoneGroup(legend: AboutFactWords.theSong, loud: true)")
    album = about.index("PhoneGroup(legend: AboutFactWords.theAlbum, loud: true)")
    assert ways < credits < song < album
    assert "let state = credits.state(for: track.id, online: creditsReach)" in about
    assert about.count("PhoneCreditsGroup(") == 1


def test_the_macs_credits_box_is_the_first_box_under_the_ways_on():
    about = flat(member(source(INFO), "private func macAbout"))
    ways = about.index("Button(AboutFactWords.goToAlbum.titled) { navigation.openAlbum(route) }")
    credits = about.index("MacCreditsGroup(state: state, canEdit: canEdit(entry),")
    song = about.index("DockGroup(legend: AboutFactWords.theSong, loud: true)")
    album = about.index("DockGroup(legend: AboutFactWords.theAlbum, loud: true)")
    assert ways < credits < song < album
    assert "let state = credits.state(for: track.id, online: creditsReach)" in about
    assert about.count("MacCreditsGroup(") == 1


def test_both_draw_cores_block_and_no_words_of_their_own():
    group = source(GROUP)
    phone = flat(member(group, "struct PhoneCreditsGroup: View"))
    assert "if let block = CreditsBlock.phone(state, canEdit: canEdit, opened: opened) {" in phone
    #? (Info sorted) Info's groups are loud: the phone's heading white and larger, the Mac's box title too
    assert "PhoneGroup(legend: block.legend, loud: true) {" in phone
    mac = flat(member(group, "struct MacCreditsGroup: View"))
    assert "if let block = CreditsBlock.mac(state, canEdit: canEdit) {" in mac
    assert "DockGroup(legend: block.legend, loud: true) {" in mac
    #? every word the group says is Core's: no string literal in it at all
    assert re.findall(r'"(?:[^"\\\n]|\\.)*"', group) == []


def test_the_more_credits_button_opens_the_rest_in_place():
    phone = flat(member(source(GROUP), "struct PhoneCreditsGroup: View"))
    assert "@State private var opened = false" in phone
    assert "if let more = block.more { Button { opened = true } label: { CreditsButtonWords(words: more) }" in phone
    #? and folds again for another song: Info's page is drawn afresh by its song's id
    info = flat(source(INFO))
    assert info.count('.id("\\(tab.rawValue)|\\(entry.key)|\\(entry.track.id)")') == 2


# ----------------------------------------------------------------------------- the look

def test_the_credits_are_drawn_in_tokens_only():
    group = source(GROUP)
    assert old_look(group) == []
    for banned in (".monospacedDigit()", "Color(", ".font(.", "Font.system", "RoundedRectangle", ".background(",
                   ".clipShape(", "UIColor", "List {", "Form {", "Section("):
        assert banned not in group, banned
    #? every colour the palette's, every face the type's
    for style in re.findall(r"\.foregroundStyle\(([^)]*)\)", group):
        assert style.startswith("DWPalette."), style
    for font in re.findall(r"\.font\(([^\n]*)\)\n", group):
        assert font.startswith(("Typeface.Phone.", "DockType.", "Platform.mac ? DockType.")), font


def test_the_phones_group_is_flat_on_its_hairlines():
    group = source(GROUP)
    for row in ("struct PhoneCreditRow: View", "struct PhoneCreditLine: View"):
        body = flat(member(group, row))
        assert ".lookHeight(PhoneLook.kvRow)" in body, row
        assert ".overlay(alignment: .bottom) { if rule { DWRule(colour: DWPalette.groupRule) } }" in body, row
    #? the row before the foot draws none (iInfo's last `.cr` has border-bottom 0)
    phone = flat(member(group, "struct PhoneCreditsGroup: View"))
    assert "performer(row, rule: index < rows - 1)" in phone
    assert "PhoneCreditLine(line: line, rule: block.performers.count + index < rows - 1)" in phone
    #? the person white at the row's 16, what they did in the second colour at 14 (.dw.ph .cr, .cr > .did)
    row = flat(member(group, "struct PhoneCreditRow: View"))
    assert "Text(row.name) .font(Typeface.Phone.text(.row)) .foregroundStyle(DWPalette.text)" in row
    assert "Text(row.did) .font(Typeface.Phone.text(.credit)) .foregroundStyle(DWPalette.t2)" in row
    assert "if goes { PhoneChevron() }" in row


#? (C2's review) the instruments the review measured, and names with a long first word
LONG_DID = "lead vocals, rhythm guitar, harmonica, keyboards"
NAMES = ("Brian Johnson", "Malcolm Young", "Christopher Cross", "Bartholomew Stone")


def test_what_they_did_never_squeezes_the_name_to_an_ellipsis():
    """(C2's review) What they did is at most 60% of the row (dw.css's `.dw .cr > .did { max-width: 60% }`), wrapping
    under that, and the name has the rest (CreditsRowLayout) - worked out with the bundled faces' widths
    (tests/ios_fonts.py) on a 390 pt iPhone and in the Mac's 400 pt panel: the review's list of four instruments wraps,
    and every name keeps at least its first word before its "…". Before, the list took its own width - 317 of the
    phone's 335 - and left the name 8 pt, an ellipsis alone. The 60% is of the two together: on the phone the chevron
    is beside them, so the name's share is a little more than the drawing's."""
    group = source(GROUP)
    look = flat(member(group, "enum CreditsLook"))
    assert "static let gap: CGFloat = 10" in look and "static let didShare: CGFloat = 0.6" in look
    assert ".dw .cr > .did { flex: none; max-width: 60%;" in (REPO / "ios" / "design" / "dw.css").read_text(encoding="utf-8")
    layout = flat(member(group, "struct CreditsRowLayout: Layout"))
    assert ("let didSize = did.sizeThatFits(ProposedViewSize(width: min(wanted.width, (row * CreditsLook.didShare)"
            ".rounded(.down)), height: nil))") in layout
    assert "let nameSize = name.sizeThatFits(ProposedViewSize(width: max(0, row - gap - didSize.width), height: nil))" in layout
    assert "CGRect(origin: CGPoint(x: row - didSize.width, y: didTop), size: didSize)" in layout
    assert ": AnyLayout(CreditsRowLayout(gap: CreditsLook.gap))" in flat(member(group, "struct PhoneCreditRow: View"))
    assert "CreditsRowLayout(gap: CreditsLook.gap, baseline: true) {" in flat(member(group, "struct MacCreditRow: View"))
    #? no priority of its own takes the name's room any more
    assert "layoutPriority" not in group
    # the sizes, each read from where it is set
    fonts = _load("ios_fonts")
    typeface = (APP / "Shared" / "Typeface.swift").read_text(encoding="utf-8")
    row_size = float(re.search(r"case \.row: return \((\d+), \.callout\)", typeface).group(1))
    credit_size = float(re.search(r"case \.credit: return \((\d+), \.footnote\)", typeface).group(1))
    small_size = float(re.search(r"case \.small: return \((\d+), \.footnote\)", typeface).group(1))
    mac_size = float(re.search(r"case base = (\d+)", typeface).group(1))
    assert "static var words: Font { Typeface.Mac.text(.base) }" in source(PANELS)
    side = float(re.search(r"private static let side: CGFloat = (\d+)", source(INFO)).group(1))
    core = (REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore")
    group_side = float(re.search(r"static let groupSide: Double = (\d+)", (core / "DWLook.swift").read_text()).group(1))
    panel = float(re.search(r"static let panelWidth: Double = (\d+)", (core / "MacLook.swift").read_text()).group(1))
    dock_side = float(re.search(r"static let side: CGFloat = (\d+)", source(PANELS)).group(1))
    box = (APP / "Mac" / "Components" / "MacGroupBox.swift").read_text(encoding="utf-8")
    box_side = float(re.search(r"EdgeInsets\(top: 14, leading: (\d+), bottom: 12, trailing: \1\)", box).group(1))
    assert ".padding(DockLook.side)" in flat(member(source(INFO), "private func macPage"))
    gap, share = 10, 0.6
    #? the phone's chevron (PhoneChevron: chevron.right at the .small size, semibold) taken as a whole em of it - SF's
    #? chevron is narrower, so the name's room is at least this
    phone_row = 390 - 2 * side - 2 * group_side - gap - small_size
    mac_row = panel - 2 * dock_side - 2 * box_side
    assert (phone_row, mac_row) == (335, 344)
    for row, did_size, name_size in ((phone_row, credit_size, row_size), (mac_row, mac_size, mac_size)):
        most = int(row * share)
        did = fonts.words(LONG_DID, did_size)
        assert did > most, "the list wraps under its 60%"
        room = row - gap - most
        for name in NAMES:
            first = name.split()[0] + "…"
            assert fonts.words(first, name_size) <= room, (row, name, fonts.words(first, name_size), room)
            #? and it was squeezed before: the list's own width left less than its first word
            assert row - gap - did < fonts.words(first, name_size), (row, name)


def test_the_macs_row_is_24_tall_at_least():
    """(C2's review) The Mac's performer row has `.dw .cr`'s min-height, 24 - its line at the top, as the drawing's
    flex row on its baselines sits; growing with what they did wrapped."""
    group = source(GROUP)
    assert "static let macRow: CGFloat = 24" in flat(member(group, "enum CreditsLook"))
    assert ".dw .cr { min-height: 24px;" in (REPO / "ios" / "design" / "dw.css").read_text(encoding="utf-8")
    row = flat(member(group, "struct MacCreditRow: View"))
    assert ".frame(maxWidth: .infinity, minHeight: CreditsLook.macRow, alignment: .topLeading)" in row
    assert "lookHeight" not in row


#? (C2's review, wave D's rule) the rows whole, digested (comments out, spacing made one): a deliberate change to one
#? changes its digest here, in its commit - (Info sorted, 2 Dec) the Mac's row's name in `--head` (`.dw.loud .cr > .who`)
ROW_DIGESTS = {
    "struct PhoneCreditRow: View": "781b9bc392eebf84",
    "struct PhoneCreditLine: View": "131bc46bb07f9f4e",
    "struct MacCreditRow: View": "958b667bf3d391ee",
    "struct CreditsRowLayout: Layout": "8d06be34920dae7b",
}


def test_the_rows_are_as_drawn():
    group = source(GROUP)
    found = {part: hashlib.sha256(flat(member(group, part)).strip().encode("utf-8")).hexdigest()[:16]
             for part in ROW_DIGESTS}
    assert found == ROW_DIGESTS


def test_a_songs_info_sheet_is_on_the_panels_ground():
    """(C2's review) Info for a song of an album page is presented on the panel's ground, as Now Playing's sheet
    presents Info - the page and its bar one ground, never the page's black under the sheet's grey."""
    assert "InfoView(about: about, done: { dismiss() }) .presentationBackground(DWPalette.panel)" in flat(source(SONG_INFO))
    page = flat(member(source(INFO), "private func page"))
    assert "phonePage(tabs: tabs, tab: tab, admin: admin) .background(DWPalette.panel) .songInfoBar(done)" in page
    assert "DWPalette.page" not in page
    assert ".presentationBackground(DWPalette.panel)" in source("Player/NowPlayingSheet.swift")


def test_a_row_is_one_voiceover_element():
    group = source(GROUP)
    phone = flat(member(group, "private func performer"))
    assert phone.count(".accessibilityElement(children: .ignore) .accessibilityLabel(CreditsWords.spoken(row))") == 2
    assert ".accessibilityAddTraits(.isButton)" in phone
    mac = flat(member(group, "struct MacCreditRow: View"))
    assert ".accessibilityElement(children: .ignore) .accessibilityLabel(CreditsWords.spoken(row))" in mac
    assert ".accessibilityAction { if row.id != nil { goToArtist(row) } }" in mac
    line = flat(member(group, "struct PhoneCreditLine: View"))
    assert ".accessibilityElement(children: .combine)" in line


def test_button_words_go_to_three_lines_at_the_accessibility_sizes():
    words = flat(member(source(GROUP), "struct CreditsButtonWords: View"))
    assert ".lineLimit(typeSize.isAccessibilitySize ? 3 : 1)" in words
    group = source(GROUP)
    assert group.count("CreditsButtonWords(words:") == 2
    assert group.count(".buttonStyle(DWButtonStyle(size: .small))") == 2


# ----------------------------------------------------------------------------- the ways on

def test_add_them_on_musicbrainz_opens_beside_the_app():
    button = flat(member(source(GROUP), "struct CreditsActionButton: View"))
    assert "@Environment(\\.openURL) private var openURL" in button
    assert "guard let page = action.page else { return }" in button
    assert "openURL(page) { (accepted: Bool) in guard !accepted else { return }" in button
    assert "Notice.announce(AlbumInfoWords.notOpened)" in button
    for inside in ("SFSafariViewController", "WKWebView", "ASWebAuthenticationSession", "navigation.open"):
        assert inside not in button, inside


def test_choose_a_release_is_only_for_someone_who_may_edit_the_album():
    info = source(INFO)
    can = flat(member(info, "private func canEdit"))
    #? (C2's review) the album's editors (Edit albums), never `shown` - Look after the library alone gives that, and Edit
    #? album then opens with its Delete alone
    assert ("Managing.albumEdit(server.access.permissions).editors && reachability.online && editRequest(entry) != nil"
            in can)
    assert ".shown" not in can
    assert flat(info).count("canEdit: canEdit(entry),") == 2
    choose = flat(member(info, "private func chooseRelease"))
    assert ("if MacFrame.drawsDesktop(Platform.device) { navigation.editAlbum(request) } else { editing = request }"
            in choose)
    #? the phone's Edit album over Info itself, over the tabs' cover or the song's sheet
    assert ".appSheet(item: $editing) { (request: AlbumEditRequest) in EditAlbumSheet(request: request) .macSheet() }" in flat(info)


def test_a_performers_row_opens_their_musicbrainz_page_by_id():
    go = flat(member(source(INFO), "private func goToCredited"))
    assert "guard let mbid = row.id else { return } done?() navigation.nowPlayingShown = false" in go
    assert "navigation.open(.mbArtist(MBArtistRoute(mbid: mbid, name: row.name)))" in go
    assert "if case .mbArtist(let shown)? = navigation.shownStack.last, shown.mbid == mbid { return }" in go


# ----------------------------------------------------------------------------- the asks

def test_the_credits_are_asked_as_info_shows_a_song_and_never_hold_the_rest():
    info = flat(source(INFO))
    #? (its review) and asked again when the song's album is written (Edit album), its kept answers let go
    assert ('.task(id: "\\(server.person)|\\(shown?.track.id ?? "")|\\(reachability.online)|\\(creditsWrites)") '
            '{ await askCredits() }') in info
    ask = flat(member(source(INFO), "private func askCredits"))
    assert ("await credits.show(songID: track.id, album: track.albumId, writes: creditsWrites, person: server.person, "
            "client: server.client, online: reachability.online, rests: rests)") in ask
    #? asked in a task of their own: neither the details' ask nor the page waits on them
    assert "credits" not in member(source(INFO), "private func askDetails")
    #? what the group draws is never nil, and Core's from the first frame (CreditsAsk.drawn): the kept answer, else
    #? "Loading credits" until the task begins - (its review) but out of reach, no group, never "Loading credits"
    model = flat(source(MODEL))
    assert ("func state(for songID: String, online: Bool) -> CreditsAsk.State { CreditsAsk.drawn(shown: "
            "showing.state(for: songID), kept: Self.session.kept.answer(songID), online: online) }") in model
    assert ".asking" not in model


def test_out_of_reach_with_nothing_kept_there_is_no_group_from_the_first_frame():
    """(C2's review) Both devices' groups are drawn from `state(for:online:)`, `online` deadwax in reach and signed in
    to - the same the ask is made with - so out of reach with nothing kept, Core's `drawn` is `.offline` from Info's
    first frame and the block is nil: no "Loading credits" until the task runs."""
    info = source(INFO)
    assert "private var creditsReach: Bool { reachability.online && server.client != nil }" in flat(info)
    #? (Info sorted) asked once per page as a `let`, since The song's Written by follows what it gives
    assert flat(info).count("let state = credits.state(for: track.id, online: creditsReach)") == 2
    assert flat(info).count("CreditsGroup(state: state, canEdit: canEdit(entry),") == 2
    for page in ("private func phoneAbout", "private func macAbout"):
        assert "credits.state(for: track.id, online: creditsReach)" in flat(member(info, page)), page
    #? and the ask is made with the same reach: the model's `online && client != nil`
    model = flat(source(MODEL))
    assert "showing.show(songID, kept: Self.session.kept.answer(songID), online: online && client != nil)" in model


def test_an_album_written_lets_go_of_its_songs_credits():
    """(C2's review) An "isn't matched" note and its Choose a release never outlive the release chosen: each answer
    is kept with its album and that album's writes when asked (AppNavigation.albumWrites), Info hands the writes now
    with every song it shows, and Core's Kept lets go of an album's answers once it is written (CreditsTests'
    anAlbumWrittenLetsGoOfItsSongsAnswers holds the rule). An ask is one per song and writes, so one begun before a
    write is never shared after it."""
    info = flat(source(INFO))
    assert ("private var creditsWrites: Int { shown?.track.albumId.flatMap { (id: String) -> Int? in "
            "navigation.albumWrites[id] } ?? 0 }") in info
    model = flat(source(MODEL))
    show = flat(member(source(MODEL), "func show"))
    assert "if let album { Self.session.kept.written(album: album, writes: writes) }" in show
    #? the writes let go before what is kept is read
    assert show.index("Self.session.kept.written(") < show.index("Self.session.kept.answer(songID)")
    assert "let key = Self.outKey(songID, writes: writes)" in show
    assert "Self.session.out[key] ?? Self.begin(songID, album: album, writes: writes, client: client, person: person)" in show
    assert 'private static func outKey(_ songID: String, writes: Int) -> String { "\\(writes)|\\(songID)" }' in model
    begin = flat(member(source(MODEL), "private static func begin"))
    assert "session.kept.keep(songID, answer, album: album, writes: writes) session.out[key] = nil" in begin


def test_only_the_newest_answer_lands_and_only_what_core_keeps_is_kept():
    model = flat(source(MODEL))
    assert "private(set) var showing = CreditsAsk.Showing()" in model
    #? showing changes only through Core's rules: show, then land - the newest ask's, for the song shown
    assert re.findall(r"\bshowing\s*=(?!=)", model) == ["showing ="]
    assert "showing.land(asked, songID: songID, answer)" in model
    assert "guard let asked = showing.show(songID, kept: Self.session.kept.answer(songID), online: online && client != nil)" in model
    #? kept only through Kept.keep (never unavailable nor a failure), one person's at a time
    assert re.findall(r"kept\.keep\(", model) == ["kept.keep("]
    assert "session.kept.keep(songID, answer, album: album, writes: writes)" in model
    assert "if session.person != person { session = Session(person: person) }" in model
    #? the one call, its failure a nil
    assert ("try? await client.call(Routes.songCredits, as: SongCredits.self, path: [\"song_id\": songID])" in model)


def test_the_macs_selection_rests_before_it_is_asked_for():
    model = flat(source(MODEL))
    assert "private static let rest: UInt64 = 200_000_000" in model
    assert "if rests { try? await Task.sleep(nanoseconds: Self.rest) guard !Task.isCancelled else { return } }" in model
    info = flat(source(INFO))
    assert "private var rests: Bool { about != nil && inSidePanel }" in info
    details = flat(member(source(INFO), "private func askDetails"))
    assert "if rests { try? await Task.sleep(for: .milliseconds(200)) if Task.isCancelled { return } }" in details


# ----------------------------------------------------------------------------- Info for any song

def test_song_info_is_on_an_album_pages_song_rows():
    menu = flat(source(QUEUE_MENU))
    assert "var songInfo: (@MainActor () -> Void)?" in menu
    items = flat(member(source(QUEUE_MENU), "struct QueueMenuItems: View"))
    song = items.index("Button(SongInfoWords.songInfo.titled, systemImage: SongInfoWords.symbol) { songInfo() }")
    assert song < items.index("Button(AlbumInfoWords.title.titled, systemImage: AlbumInfoWords.symbol)")
    #? the row's VoiceOver action, where its ••• has the item
    row = flat(source(TRACK_ROW))
    assert ".addToPlaylistAction(menu) .songInfoAction(menu)" in row
    assert "if let songInfo = request?.songInfo { Button(SongInfoWords.songInfo) { songInfo() } }" in row
    #? the phone's: a sheet over the album page
    album = flat(source(ALBUM))
    assert "request.songInfo = { songInfo = InfoSong(song: song, album: album) }" in album
    assert ".appSheet(item: $songInfo) { (about: InfoSong) in SongInfoSheet(about: about) .macSheet() }" in album
    sheet = flat(source(SONG_INFO))
    assert "InfoView(about: about, done: { dismiss() })" in sheet


def test_the_macs_info_follows_the_song_row_selected():
    page = flat(source(MAC_ALBUM))
    assert ".macSelects(selectedSong)" in page
    row = flat(member(source(MAC_ALBUM), "private func row"))
    assert "var request = desk.row(line.song, album) request.songInfo = { selected = line.id navigation.showPanel(.info) }" in row
    #? the right-click and the ••• the same items
    assert "SongRightClick(menu: row(line, album))" in page and "QueueMenu(request: row(line, album))" in page
    assert "desk.row(" not in page.replace("var request = desk.row(line.song, album)", "")
    assert "case song(InfoSong)" in flat(source(SELECTION))
    dock_info = flat(member(source(PANELS), "struct DockInfo: View"))
    assert "case .song(let song)? where subject == .selected(.song): InfoView(about: song) .id(song.id)" in dock_info
    assert "case .song?, nil: InfoView()" in dock_info
    assert "case .song: return .song" in dock_info


def test_a_selected_song_that_is_playing_reads_as_playing():
    """(C2, App Design's ruling of 1 Dec) A song row selected that is the song playing reads as Playing - its Debug,
    Gapless, Normalization and EQ row, `about` nil - by Core's rule (MacDock.infoSubject, MacDockTests), handed both
    songs' ids. Albums and artists keep "selection, else playing"."""
    dock_info = flat(member(source(PANELS), "struct DockInfo: View"))
    assert ("let subject = MacDock.infoSubject(selected: selected.map(Self.kind), playing: player.current != nil, "
            "selectedSong: selected.flatMap(Self.song)?.id, playingSong: player.current?.track.id)") in dock_info
    assert "if case .song(let song) = subject { return song } return nil" in dock_info
    #? the only InfoView(about:) in the dock is the one under `.selected(.song)`
    assert dock_info.count("InfoView(about:") == 1


def test_playback_begun_from_the_mac_album_page_lets_its_selection_go():
    """(C2, App Design's ruling of 1 Dec) Starting playback from the album page - a double-click or Return on a song,
    the toolbar's Play or Shuffle - lets go of the page's song selection, so the side panel's Info goes back to
    Playing; a single click still selects a song to look at (MacColumnList's own `selected`)."""
    page = source(MAC_ALBUM)
    opened = flat(member(page, "private func open"))
    assert "guard !dimmed(line.song) else { return } selected = nil desk.playFrom(line.song)" in opened
    assert "selected = nil desk.play()" in flat(member(page, "private func play"))
    assert "selected = nil desk.shuffle()" in flat(member(page, "private func shuffle"))
    assert "Button(action: play) {" in flat(page) and "Button(ShuffleWords.shuffle.titled, action: shuffle)" in flat(page)
    #? no other way of the page's into the player, so none keeps the selection: each call once, in those three
    assert sorted(re.findall(r"\bdesk\.(play\w*|shuffle\w*)\(", page)) == ["play", "playFrom", "shuffle"]
    #? (Try again's `action: desk.refresh` plays nothing, so it may stay)
    assert "action: desk.play" not in flat(page) and "action: desk.shuffle" not in flat(page)
    assert "selected: $selected," in flat(page)


def test_a_song_not_playing_has_about_alone():
    info = source(INFO)
    body = flat(member(member(info, "struct InfoView: View"), "var body: some View"))
    assert "let tabs = InfoTab.tabs(admin: admin && about == nil)" in body
    assert "let tab = InfoTab.shown(picked.wrappedValue, admin: admin && about == nil)" in body
    assert "private var shown: QueueEntry? { about?.entry ?? player.current }" in flat(info)
    assert "return about == nil ? rows : Array(rows.prefix(1))" in flat(member(info, "private func soundRows"))
    assert "if about == nil { InfoEQRow() }" in flat(member(info, "private func phoneAbout"))
    assert "if about == nil { InfoEQFact() }" in flat(member(info, "private func macAbout"))
    for page in ("private func goes", "private func macAbout"):
        assert "let route = about == nil ? card.flatMap {" in flat(member(info, page)), page
    #? the sheet's bar is the sheet's: Info's own page has no bar, no title and no Done (the dock's rule)
    assert "ToolbarItem" not in info and ".songInfoBar(done)" in flat(info)
