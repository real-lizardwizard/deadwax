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

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
GROUP = "Info/CreditsGroup.swift"
MODEL = "Info/CreditsModel.swift"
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

def test_the_phones_credits_are_between_this_song_and_the_album():
    about = flat(member(source(INFO), "private func phoneAbout"))
    this_song = about.index("PhoneGroup(legend: AboutFactWords.thisSong)")
    credits = about.index("PhoneCreditsGroup(state: credits.state(for: track.id), canEdit: canEdit(entry),")
    album = about.index("PhoneGroup(legend: AboutFactWords.theAlbum)")
    assert this_song < credits < album
    assert about.count("PhoneCreditsGroup(") == 1


def test_the_macs_credits_box_is_between_the_ways_on_and_properties():
    about = flat(member(source(INFO), "private func macAbout"))
    ways = about.index("NavigationLink(value: AlbumInfoPush(album: album))")
    credits = about.index("MacCreditsGroup(state: credits.state(for: track.id), canEdit: canEdit(entry),")
    properties = about.index("DockGroup(legend: MacAlbumFacts.Words.properties)")
    assert ways < credits < properties
    assert about.count("MacCreditsGroup(") == 1


def test_both_draw_cores_block_and_no_words_of_their_own():
    group = source(GROUP)
    phone = flat(member(group, "struct PhoneCreditsGroup: View"))
    assert "if let block = CreditsBlock.phone(state, canEdit: canEdit, opened: opened) {" in phone
    assert "PhoneGroup(legend: block.legend) {" in phone
    mac = flat(member(group, "struct MacCreditsGroup: View"))
    assert "if let block = CreditsBlock.mac(state, canEdit: canEdit) {" in mac
    assert "DockGroup(legend: block.legend) {" in mac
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
    assert "Managing.albumEdit(server.access.permissions).shown && reachability.online && editRequest(entry) != nil" in can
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
    assert ('.task(id: "\\(server.person)|\\(shown?.track.id ?? "")|\\(reachability.online)") { await askCredits() }'
            in info)
    ask = flat(member(source(INFO), "private func askCredits"))
    assert ("await credits.show(songID: songID, person: server.person, client: server.client, online: "
            "reachability.online, rests: rests)") in ask
    #? asked in a task of their own: neither the details' ask nor the page waits on them
    assert "credits" not in member(source(INFO), "private func askDetails")
    #? what the group draws is never nil: the kept answer, else "Loading credits" until the task begins
    model = flat(source(MODEL))
    assert ("func state(for songID: String) -> CreditsAsk.State { showing.state(for: songID) ?? "
            "Self.session.kept.answer(songID).map(CreditsAsk.State.answered) ?? .asking }") in model


def test_only_the_newest_answer_lands_and_only_what_core_keeps_is_kept():
    model = flat(source(MODEL))
    assert "private(set) var showing = CreditsAsk.Showing()" in model
    #? showing changes only through Core's rules: show, then land - the newest ask's, for the song shown
    assert re.findall(r"\bshowing\s*=(?!=)", model) == ["showing ="]
    assert "showing.land(asked, songID: songID, answer)" in model
    assert "guard let asked = showing.show(songID, kept: Self.session.kept.answer(songID), online: online && client != nil)" in model
    #? kept only through Kept.keep (never unavailable nor a failure), one person's at a time
    assert re.findall(r"kept\.keep\(", model) == ["kept.keep("]
    assert "session.kept.keep(songID, answer)" in model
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
    song = items.index("Button(SongInfoWords.songInfo, systemImage: SongInfoWords.symbol) { songInfo() }")
    assert song < items.index("Button(AlbumInfoWords.title, systemImage: AlbumInfoWords.symbol)")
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
    assert "case .song(let song)?: InfoView(about: song) .id(song.id)" in dock_info
    assert "case .song: return .song" in dock_info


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
