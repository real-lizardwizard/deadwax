"""
Play in one action (U3a, 3 Dec - notes/ios.md "Play in one action (U3a)"; App Design's answers 2, 3, 5, 6 and 7 in
deadwax-plans/u3-build.md): an album played, or added to a playlist, without opening a page first.

  - Play and Shuffle open every album menu shown away from its page - the Mac's right-click on every album list
    (AlbumRightClick) and the phone's long press (AlbumLongPress) - then a divider, then the ••• items in their order.
    Never in the album page's own ••• or its hero. Dimmed until the songs are in hand, then the player's existing call
    in the tap.
  - The Mac's play button on a Grid tile's cover while the pointer is over it: the right-click's own rest and ask,
    tokens only, no accessibility element of its own (the tile's actions are Play and Shuffle) - (11 Dec) at full
    strength from the first, a click before the songs are in hand kept until they come, and dimmed only while it waits
    (test_ios_mac_resize_cursor.py).
  - Add to a Playlist a submenu in the Mac's right-click menus only: the picker's rows, a divider, New Playlist…;
    Loading while the list is nil (and the list asked for); dimmed while a write is out; the add sent `.ask`, a
    duplicates answer opening the sheet on its question.
  - The phone's long press on exactly four views (LibraryTile, LibraryRow, ArtistAlbumRow, Search's album rows),
    through one new modifier, a tap still opening the album - (4 Dec) with no SwiftUI gesture on the tile at all, the
    press watched by a UIKit recognizer on the window that never recognizes, cancels nothing and delays nothing - and
    watching only a touch on the tile's own page, never one on a sheet or the player bar over it (isDescendant).

Read from the source, as every test of the app's look is: nothing here builds or runs the app. What the add's answer
does (the sheet, the notice) and what Play and Shuffle take are Core's - DeadwaxKit's PlayInOneActionTests. The counts
of right-clicks and long presses, and Platform's halves, are tests/test_ios_mac.py's (ALBUM_LONG_PRESSES,
PHONE_LONG_PRESSES, PLAYLIST_ROWS) and tests/test_ios_mac_reach.py's (PHONE_BODIES).
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_play_in_one_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reach = _load("test_ios_mac_reach")
bare = reach.bare
body = reach.body
halves = reach.halves

QUEUE_MENU = "Player/QueueMenu.swift"
CLICKS = "Shared/MacRightClick.swift"
PRESS = "Shared/AlbumLongPress.swift"
COVER = "Mac/Library/MacCoverPlay.swift"
PICKER = "Playlists/PlaylistPicker.swift"
TILES = "Library/LibraryTiles.swift"


def code(name: str) -> str:
    return bare((APP / name).read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def every_app_file() -> dict[str, str]:
    return {name: bare(text) for name, text in reach.app_sources().items()}


# ----------------------------------------------------------------------------- Play and Shuffle first

def test_play_and_shuffle_open_every_album_menu_away_from_its_page():
    items = flat(body(code(QUEUE_MENU), "struct AlbumPlayItems: View {"))
    # Play, Shuffle, then the divider - each dimmed until the songs are in hand
    assert ("let songs = playable Button(PlaylistWords.play.titled, systemImage: PlayInOneAction.playSymbol) { "
            "play(shuffle: false) } .disabled(songs.isEmpty) Button(ShuffleWords.shuffle.titled, systemImage: "
            "PlayInOneAction.shuffleSymbol) { play(shuffle: true) } .disabled(songs.isEmpty) Divider()") in items
    # the right-click's and the long press's menus: the items first, then the •••'s - the answer in hand, or Loading
    for name, queue in ((CLICKS, "QueueMenuItems(request: request, rightClick: true)"),
                        (PRESS, "QueueMenuItems(request: request)")):
        menu = flat(code(name))
        assert (f"if let album = shown.album, let request = request(album, gone: shown.gone) {{ "
                f"AlbumPlayItems(album: album, gone: shown.gone) {queue} }} else if shown.album == nil, "
                f"!shown.nothing, reachability.online, server.client != nil {{ AlbumPlayItems(album: nil) "
                f"Text(AlbumPageLines.loading) }}") in menu, name
    # and nowhere else: an album's menu away from its page is one of these two
    named = {name: text.count("AlbumPlayItems(") for name, text in every_app_file().items() if "AlbumPlayItems(" in text}
    assert named == {CLICKS: 2, PRESS: 2}, named
    # a playlist's right-click is a playlist's: no album's Play there
    playlist = body(code(CLICKS), "struct PlaylistRightClick: ViewModifier {")
    assert "AlbumPlayItems" not in playlist and "PlayInOneAction" not in playlist


def test_never_on_the_album_pages_own_menu_or_hero():
    menu = code(QUEUE_MENU)
    for opening in ("struct QueueMenu<Label: View>: View {", "struct QueueMenuItems: View {"):
        part = body(menu, opening)
        assert "AlbumPlayItems" not in part and "PlayInOneAction" not in part, opening
        # (the review) nor a Play or Shuffle of their own, written without AlbumPlayItems: no such words, and the
        # player called only as the items always called it - Add to Queue, Start Radio
        for played in ("PlaylistWords.play", "ShuffleWords.shuffle", "play.fill", "\"shuffle\"", "player.play("):
            assert played not in part, (opening, played)
        assert re.findall(r"\bplayer\.(\w+)\(", part) == (["addToQueue", "startRadio"] if "Items" in opening else []), \
            opening
    # the page's own ••• is QueueMenu, its hero's right-click the •••'s items: neither names them - (the review) the page
    # takes the one rule, PlayInOneAction.songs, for its own Play and Shuffle, and nothing else of Play in one action
    for name in ("Album/AlbumView.swift", "Album/AlbumHero.swift", "Mac/Album/MacAlbumPage.swift"):
        text = code(name)
        assert "AlbumPlayItems" not in text, name
        assert text.count("PlayInOneAction") == (1 if name == "Album/AlbumView.swift" else 0), name
        assert "PlayInOneAction.playSymbol" not in text and "PlayInOneAction.shuffleSymbol" not in text, name
    hero = flat(code("Mac/Album/MacAlbumPage.swift"))
    assert ".macContextMenu { QueueMenuItems(request: menu, rightClick: true) }" in hero


def test_they_take_what_the_album_pages_play_takes():
    items = flat(body(code(QUEUE_MENU), "struct AlbumPlayItems: View {"))
    assert ("guard let album else { return [] } return PlayInOneAction.songs(album.song ?? [], online: "
            "reachability.online, gone: gone, here: downloads.isHere)") in items
    rule = flat(bare((CORE / "PlayInOneAction.swift").read_text(encoding="utf-8")))
    assert "guard !online || gone else { return songs } return OfflineAlbum.playable(songs, here: here)" in rule
    # (the review) the album page's own `playable` is the rule's call: the menus, the button and the page take one rule
    page = flat(body(code("Album/AlbumView.swift"), "private var playable: [Song] {"))
    assert page == ("private var playable: [Song] { PlayInOneAction.songs(model.songs, online: reachability.online, "
                    "gone: model.goneButHere, here: downloads.isHere) }")
    # the cover's button and the tile's actions: the same rule, the album page's gone-but-here carried
    clicks = flat(body(code(CLICKS), "struct AlbumRightClick: ViewModifier {"))
    assert ("PlayInOneAction.songs(shown.album?.song ?? [], online: reachability.online, gone: shown.gone, "
            "here: downloads.isHere)") in clicks


def test_every_new_play_is_the_existing_call_in_the_tap():
    menu = code(QUEUE_MENU)
    items = body(menu, "struct AlbumPlayItems: View {")
    one = flat(body(items, "static func play(_ album: Album?, songs: [Song], shuffle: Bool, player: PlayerModel) {"))
    assert ("guard let album, !songs.isEmpty else { return } player.play(songs: songs, album: album, at: shuffle ? nil "
            ": 0, shuffle: shuffle)") in one
    assert items.count("player.play(") == 1
    tap = flat(body(items, "private func play(shuffle: Bool) {"))
    assert "Self.play(album, songs: playable, shuffle: shuffle, player: player)" in tap
    clicks = body(code(CLICKS), "struct AlbumRightClick: ViewModifier {")
    played = flat(body(clicks, "private func play(_ shown: AlbumMenuAsk.Shown, shuffle: Bool) {"))
    assert "AlbumPlayItems.play(shown.album, songs: playable(shown), shuffle: shuffle, player: player)" in played
    # nothing awaited between the click and the player - in the items, the right-click, the button
    for part in (one, tap, played, flat(code(COVER))):
        assert "await" not in part and "Task" not in part, part[:80]
    # the one call: no other play in the files Play in one action added
    for name in (CLICKS, PRESS, COVER):
        assert "player.play(" not in code(name), name


# ----------------------------------------------------------------------------- the hover button

def test_the_play_button_is_on_grid_tiles_alone():
    app = every_app_file()
    tiles = {name: text.count("tile: true") for name, text in app.items() if "tile: true" in text}
    assert tiles == {TILES: 1}, tiles
    tile = flat(body(app[TILES], "struct LibraryTile: View {"))
    assert ".albumRightClick(AlbumRoute(album), tile: true)" in tile
    # drawn in the cover's own overlay, at its bottom-left - nothing measured (test_ios_pins_look.py's rule)
    assert (".overlay(alignment: .topLeading) { if isNew { LibraryNewMark().padding(6) } } "
            ".overlay(alignment: .bottomLeading) { TileCoverPlay() }") in tile
    places = {name: text.count("TileCoverPlay()") for name, text in app.items() if "TileCoverPlay()" in text}
    assert places == {TILES: 1}, places
    # a row is no tile: the right-click alone
    row = flat(body(app[TILES], "struct LibraryRow: View {"))
    assert ".albumRightClick(AlbumRoute(album))" in row and "TileCoverPlay" not in row
    # the Mac's alone: Platform's Mac half gives MacCoverPlay for a tile, the iPhone's draws nothing
    mac, phone = halves()
    assert "click.cover = { (play: CoverPlay) -> AnyView in MacCoverPlay.drawn(play) }" in flat(mac)
    assert "MacCoverPlay" not in phone and "CoverPlay" not in phone
    assert "@Entry var coverPlay: AnyView? = nil" in flat(app[CLICKS])


def test_the_play_button_waits_on_the_right_clicks_own_ask():
    clicks = flat(body(code(CLICKS), "struct AlbumRightClick: ViewModifier {"))
    # shown while the pointer is over the tile, given whether this tile's click waits (11 Dec)
    assert (".environment(\\.coverPlay, over ? cover?(CoverPlay(waiting: CoverClick.shared.waiting == stamp, "
            "play: { clicked(stamp) })) : nil)") in clicks
    # the rest and the ask are the right-click's: one task, on the hover (or VoiceOver's focus), the 250 ms rest
    assert clicks.count(".task(id: MenuAsking(over: resting, stamp: stamp)) {") == 1
    assert "let resting = over || (cover != nil && focused)" in clicks
    assert ".onHover { (inside: Bool) -> Void in over = inside }" in clicks
    assert "try? await Task.sleep(for: menuRest)" in clicks
    # the button asks nothing of its own, and shows no spinner
    button = code(COVER)
    for asked in ("client", "await", "Task", "ask", "ProgressView", "onAppear", ".task"):
        assert asked not in button, asked


def test_one_ask_at_a_time():
    """(The review) A rest while an ask is out asks nothing more: AlbumMenuAsk.rested's own guard, whoever rests -
    the pointer, VoiceOver's focus, the phone's finger, a VoiceOver action before the songs are in hand."""
    rested = flat(body(code(CLICKS), "func rested(_ route: AlbumRoute, server: ServerModel, reachability: Reachability,"))
    # (11 Dec) the ask out a task, `asking` while it is - which a cover's click awaits
    assert ("navigation: AppNavigation) { guard !asking else { return } let asked = Self.stamp(route, "
            "server: server, navigation: navigation) out = Task { @MainActor in let failure = await ask(asked,") in rested
    assert "out = nil return failure } }" in rested
    assert "var asking: Bool { out != nil }" in code(CLICKS)


def test_the_play_button_is_its_square_alone():
    """(The review) MacCoverPlay's body as one string: its click is its own square's - the frame, its ground and its
    shape the glyph's, the inset padding outside the button's shape - so a click on the cover anywhere else still
    opens the album."""
    button = flat(body(code(COVER), "var body: some View {"))
    assert button == (
        "var body: some View { let size = CGFloat(MacLook.coverPlaySize) Button { "
        "play.play() } label: { SharpSymbol(.play) .font(Typeface.symbol(size: CGFloat(MacLook.coverPlayGlyph))) "
        ".foregroundStyle(DWPalette.acc) .frame(width: size, height: size) "
        ".background(DWPalette.bg.opacity(MacLook.coverPlayGround), in: DWCorners.buttonShape) "
        ".contentShape(DWCorners.buttonShape) .opacity(play.waiting ? DWPalette.off : 1) } .buttonStyle(.plain) "
        ".accessibilityHidden(true) .padding(.leading, CGFloat(MacLook.coverPlayInset)) "
        ".padding(.bottom, CGFloat(MacLook.coverPlayInset)) }"), button
    # the overlay that holds it fills nothing: the cover's bottom-left, the button its own size
    for grows in ("maxWidth", "maxHeight", ".infinity", "GeometryReader", ".frame(minWidth"):
        assert grows not in code(COVER), grows


def test_the_play_button_is_full_until_its_click_waits():
    """(11 Dec - James: "the play button doesn't appear fully for a moment") Full from the first; a click before the
    songs are in hand is kept until they come (test_ios_mac_resize_cursor.py), the button dimmed while it waits."""
    button = flat(body(code(COVER), "var body: some View {"))
    # the click always the button's - never passed to the tile under it (a disabled button's would be, opening the
    # album)
    assert "Button { play.play() } label: {" in button and "ready" not in button
    assert ".opacity(play.waiting ? DWPalette.off : 1)" in button
    assert ".disabled(" not in button


def test_the_play_button_is_tokens_only_and_square():
    button = body(code(COVER), "struct MacCoverPlay: View {")
    drawn = flat(button)
    for token in ("SharpSymbol(.play)", ".font(Typeface.symbol(size: CGFloat(MacLook.coverPlayGlyph)))",
                  ".foregroundStyle(DWPalette.acc)", ".frame(width: size, height: size)",
                  "let size = CGFloat(MacLook.coverPlaySize)",
                  ".background(DWPalette.bg.opacity(MacLook.coverPlayGround), in: DWCorners.buttonShape)",
                  ".padding(.leading, CGFloat(MacLook.coverPlayInset)) .padding(.bottom, CGFloat(MacLook.coverPlayInset))"):
        assert token in drawn, token
    # no number of its own but the full opacity, no colour, radius or shape of its own
    assert re.findall(r"(?<![\w.])\d+(?:\.\d+)?\b", button) == ["1"]
    for own in ("Color(", "cornerRadius", "RoundedRectangle(", "Circle()", "Capsule", ".system("):
        assert own not in button, own
    # the player bar's Play is the same glyph
    glyph = flat(body(code("Shared/SharpGlyphs.swift"), "struct PlayPauseGlyph: View {"))
    assert "SharpSymbol(.play)" in glyph
    assert "PlayPauseGlyph(playing: player.isPlaying, playNudge: Self.playNudge)" in code("Player/PlayerBar.swift")
    # MacLook's numbers, App Design's answer 3 (test_ios_mac_look.py holds them with the rest)
    look = (CORE / "MacLook.swift").read_text(encoding="utf-8")
    for name, value in (("coverPlaySize", "28"), ("coverPlayInset", "6"), ("coverPlayGlyph", "12"),
                        ("coverPlayGround", "0.85")):
        assert f"public static let {name}: Double = {value}\n" in look, name


def test_the_play_button_is_no_accessibility_element_the_tiles_actions_are():
    button = flat(body(code(COVER), "var body: some View {"))
    assert ".accessibilityHidden(true)" in button
    clicks = flat(body(code(CLICKS), "struct AlbumRightClick: ViewModifier {"))
    # (the review - App Design's ruling, 3 Dec) a Grid tile's Play and Shuffle always offered, whatever is in hand
    assert (".accessibilityActions { if cover != nil { Button(PlaylistWords.play.titled) { spoken(shown, shuffle: "
            "false) } Button(ShuffleWords.shuffle.titled) { spoken(shown, shuffle: true) } } }") in clicks
    actions = clicks[clicks.index(".accessibilityActions {"):clicks.index(".accessibilityFocused(")]
    assert "songs" not in actions and "isEmpty" not in actions and "ready" not in actions


def test_voiceovers_focus_on_a_tile_starts_the_ask():
    """(The review - App Design's ruling, 3 Dec) VoiceOver never hovers: its focus landing on a Grid tile starts the
    pointer's ask - the same task, the same 250 ms rest, the same one ask (AlbumMenuAsk)."""
    clicks = flat(body(code(CLICKS), "struct AlbumRightClick: ViewModifier {"))
    assert "@AccessibilityFocusState private var focused: Bool" in clicks
    # observed on the tile's own element, where its actions are - nothing restructured
    assert ".accessibilityActions {" in clicks and ".accessibilityFocused($focused) .onHover {" in clicks
    assert clicks.count(".accessibilityFocused(") == 1 and clicks.count("focused") == 3
    # the focus feeds the hover's one task: keyed on it, and asking only while it holds
    assert ("let resting = over || (cover != nil && focused) content") in clicks
    assert (".task(id: MenuAsking(over: resting, stamp: stamp)) { guard resting, !ask.asking else { return } "
            "try? await Task.sleep(for: menuRest) guard !Task.isCancelled else { return } ask.rested(route,") in clicks
    # never shown the button for it: the pointer's alone
    assert ".environment(\\.coverPlay, over ? cover?(" in clicks


def test_a_voiceover_choice_before_the_songs_says_loading_and_plays_nothing():
    """(The review - App Design's ruling, 3 Dec) Chosen before the songs are in hand, the tile's Play or Shuffle says
    the menu's Loading (Notice.announce) and plays nothing, as the random pull's action does when it can't arm - and
    asks, as that one looks again; with the songs in hand it plays in the action."""
    clicks = body(code(CLICKS), "struct AlbumRightClick: ViewModifier {")
    spoken = flat(body(clicks, "private func spoken(_ shown: AlbumMenuAsk.Shown, shuffle: Bool) {"))
    assert spoken == (
        "private func spoken(_ shown: AlbumMenuAsk.Shown, shuffle: Bool) { if !playable(shown).isEmpty { "
        "play(shown, shuffle: shuffle) } else if shown.album == nil, !shown.nothing, reachability.online, "
        "server.client != nil { Notice.announce(AlbumPageLines.loading) ask.rested(route, server: server, "
        "reachability: reachability, downloads: downloads, navigation: navigation) } else { "
        "Notice.announce(RandomPullWords.nothingHere(Platform.device)) } }"), spoken
    # Loading exactly when the menu says it
    menu = flat(clicks)
    assert ("} else if shown.album == nil, !shown.nothing, reachability.online, server.client != nil { "
            "AlbumPlayItems(album: nil) Text(AlbumPageLines.loading) }") in menu
    # the play is the button's, nothing awaited; the random pull's action is the model
    assert "await" not in spoken and "Task" not in spoken
    pull = flat(body(code("Library/LibraryView.swift"), "private func playRandomAsked() {"))
    assert "Notice.announce(RandomPullWords.line(.idle, band: band, device: Platform.device)) retryRandom() return" in pull


# ----------------------------------------------------------------------------- Add to a Playlist, a submenu

def test_add_to_a_playlist_is_a_submenu_in_the_macs_right_clicks_alone():
    items = flat(body(code(QUEUE_MENU), "struct QueueMenuItems: View {"))
    assert "var rightClick = false" in items
    assert ("if rightClick { PlaylistSubmenu(pick: PlaylistPick(request.pick)) } else { "
            "Button(PlaylistWords.addToAPlaylistRow.titled, systemImage: PlaylistWords.addSymbol) { "
            "navigation.playlistPick = PlaylistPickRequest(PlaylistPick(request.pick)) } }") in items
    app = every_app_file()
    named = {name: text.count("PlaylistSubmenu(") for name, text in app.items() if "PlaylistSubmenu(" in text}
    assert named == {QUEUE_MENU: 1}, named
    # `rightClick: true` only inside a right-click: a song row's (Platform's macContextMenu) or MacRightClick's
    for name, text in app.items():
        uses = text.count("rightClick: true")
        if not uses:
            continue
        if name == CLICKS:
            assert flat(text).count(".contextMenu { ") == 2 and uses == 2
        else:
            assert uses == len(re.findall(r"\.macContextMenu \{ QueueMenuItems\(request: menu(?:\(song\))?, "
                                          r"rightClick: true\) \}", flat(text))), name
    # the phone's ••• and long press, and the Mac's toolbars and player bar, keep the sheet
    menu = body(code(QUEUE_MENU), "struct QueueMenu<Label: View>: View {")
    assert "QueueMenuItems(request: request)" in menu and "rightClick" not in menu
    assert "rightClick" not in code(PRESS)
    for name, opener in (("Mac/Album/MacAlbumPage.swift", "PlaylistPickRequest(PlaylistPick(request.pick))"),
                         ("Mac/Album/MacPlaylistPage.swift", "PlaylistPickRequest(PlaylistPick(request.pick))"),
                         ("Player/PlayerBar.swift", "PlaylistPickRequest(PlaylistPick(playing: track))")):
        assert f"navigation.playlistPick = {opener}" in code(name), name


def test_the_submenus_rows():
    submenu = flat(body(code(PICKER), "struct PlaylistSubmenu: View {"))
    assert "let busy = playlists.writes.busy" in submenu
    # the picker's rows, a divider, New Playlist… - Loading while the list is nil; every one dimmed while a write is out
    assert ("Menu { if let list = playlists.list { ForEach(PlaylistRules.picker(list)) { (playlist: Playlist) in "
            "Button(playlist.name) { add(to: playlist) } .disabled(busy) } Divider() "
            "Button(PlaylistWords.newPlaylistRow.titled, systemImage: \" \") { guard !playlists.writes.busy else { "
            "return } navigation.playlistPick = PlaylistPickRequest(PlaylistMenuAdd.making(pick)) } .disabled(busy) } "
            "else { Text(AlbumPageLines.loading) } } label: { Label(PlaylistWords.addToAPlaylist.titled, "
            "systemImage: PlaylistWords.addSymbol) }") in submenu
    # the list asked for while none is in hand: at each right-click's rest, as the sidebar asks it at each sign-in
    clicks = flat(code(CLICKS))
    assert clicks.count("if reachability.online, playlists.list == nil { Task { await playlists.ask(fresh: false) } }") == 2
    # (the review) and again as deadwax comes back: a launch it couldn't be reached at no longer leaves Loading
    assert (".task(id: PinsAsk(person: server.person, online: reachability.online)) { guard reachability.online else { "
            "return } await playlists.ask(fresh: false) }") in flat(code("Root/MacSidebarView.swift"))


def test_the_submenus_add_asks_and_a_question_opens_the_sheet():
    submenu = body(code(PICKER), "struct PlaylistSubmenu: View {")
    add = flat(body(submenu, "private func add(to playlist: Playlist) {"))
    assert "guard !playlists.writes.busy, !pick.songs.isEmpty else { return }" in add
    assert "let answer = try await playlists.add(pick.ids, to: playlist.id, duplicates: .ask)" in add
    assert ("let answered = PlaylistMenuAdd.answered(answer, pick: pick, to: playlist) if let sheet = answered.sheet { "
            "navigation.playlistPick = PlaylistPickRequest(sheet) } said(answered.said)") in add
    assert "said(PlaylistMenuAdd.failed(error, pick: pick, to: playlist, admin: admin))" in add
    # never skipped nor added again without the question: `.ask` the one way it adds
    for silent in (".skip", ".add)", "duplicates: .add", "again"):
        assert silent not in submenu, silent
    # Core's answer: the sheet's own flow, `.ask`
    flows = flat(bare((CORE / "PlaylistFlows.swift").read_text(encoding="utf-8")))
    assert ("var flow = PlaylistPickerFlow(pick: pick) let said = flow.answered(answer, mode: .ask, to: playlist) "
            "return Answered(sheet: flow.question == nil ? nil : flow, said: said)") in flows
    # the sheet opens where the flow stands - on the question, VoiceOver taken to it
    picker = flat(code(PICKER))
    assert "_model = State(initialValue: PlaylistPickerModel(flow: request.flow))" in picker
    assert "model.shown = true if model.question != nil { refocus(.question) }" in picker
    request = flat(body(code(PICKER), "struct PlaylistPickRequest: Identifiable {"))
    assert "init?(_ flow: PlaylistPickerFlow) { guard !flow.pick.songs.isEmpty else { return nil } pick = flow.pick self.flow = flow }" in request


# ----------------------------------------------------------------------------- the phone's long press

#? the four views App Design's answer 7 names, each's opening and what its tap does (untouched)
LONG_PRESSED = (("Library/LibraryTiles.swift", "struct LibraryTile: View {", "Button(action: open) {",
                 ".albumLongPress(AlbumRoute(album))"),
                ("Library/LibraryTiles.swift", "struct LibraryRow: View {", "Button(action: open) {",
                 ".albumLongPress(AlbumRoute(album))"),
                ("Artist/ArtistView.swift", "private struct ArtistAlbumRow: View {", "Button(action: open) {",
                 ".albumLongPress(AlbumRoute(id: row.albumId, name: row.title, coverArt: row.coverArt))"),
                ("Search/SearchScreen.swift", "case .album(let album):",
                 "link(AppRoute.album(AlbumRoute(album)), line, round: false,", ".albumLongPress(AlbumRoute(album))"))


def test_the_phones_long_press_is_on_the_four_views_alone():
    app = every_app_file()
    for name, opening, tap, press in LONG_PRESSED:
        text = app[name]
        part = flat(body(text, opening) if opening.endswith("{") else
                    text[text.index(opening):text.index("case .song(let song):", text.index(opening))])
        assert part.count(".albumLongPress(") == 1 and press in part, (name, opening)
        # a tap still opens the album: the view's own button or link, before the press
        assert tap in part and part.index(tap) < part.index(press), (name, opening)
    found = {name: text.count(".albumLongPress(") for name, text in app.items()
             if ".albumLongPress(" in text and name != reach.PLATFORM}
    assert sum(found.values()) == len(LONG_PRESSED), found
    # through the one new modifier, named only by Platform's iPhone half
    named = {name: text.count("AlbumLongPress(") for name, text in app.items() if "AlbumLongPress(" in text}
    assert named == {reach.PLATFORM: 1}, named
    _, phone = halves()
    assert "modifier(AlbumLongPress(route: route))" in flat(phone)


def test_the_long_press_is_ios_own_menu_with_the_dots_items():
    press = flat(code(PRESS))
    assert press.count(".contextMenu {") == 1
    # Play and Shuffle first, then the •••'s items - Add to a playlist… the sheet, as the phone's ••• has it
    assert "AlbumPlayItems(album: album, gone: shown.gone) QueueMenuItems(request: request) }" in press
    assert ("QueueMenuRequest.album(album, gone: gone, permissions: server.access.permissions, navigation: navigation, "
            "info: { info = album })") in press


#? (4 Dec - notes/ios.md "Scrolling over an album on the phone (4 Dec)") every SwiftUI gesture modifier - and the
#? gestures and gesture state they'd carry: on iOS 18 and later one on a tile inside a ScrollView takes the touch from
#? the scroll view's pan, "simultaneous" or not (U3a's LongPressGesture did: a scroll started on a cover didn't scroll).
#? UIGestureRecognizerRepresentable attaches with `.gesture(`; a UIKit recognizer that can recognize (a pan, a tap, a
#? long press of UIKit's) takes the touch too. (The review of 72d1a87c) Every one of UIKit's recognizers that can
#? recognize, a recognizer set through `gestureRecognizers`, and an override of UIKit's own failure and prevention
#? questions - the class's way of making another recognizer wait on this one, beside the delegate's
SWIFTUI_GESTURES = ("simultaneousGesture", ".gesture(", "highPriorityGesture", "onLongPressGesture", "onTapGesture",
                    "LongPressGesture", "DragGesture", "TapGesture", "MagnifyGesture", "RotateGesture",
                    "GestureState", "UIGestureRecognizerRepresentable", "UIPanGestureRecognizer",
                    "UITapGestureRecognizer", "UISwipeGestureRecognizer", "UILongPressGestureRecognizer",
                    "UIPinchGestureRecognizer", "UIRotationGestureRecognizer", "UIScreenEdgePanGestureRecognizer",
                    "gestureRecognizers", "require(toFail:", "shouldRequireFailure(of", "shouldBeRequiredToFail(by",
                    "canPrevent(", "canBePrevented(")


def test_no_gesture_on_an_album_tile_on_the_phone():
    press = code(PRESS)
    for gesture in SWIFTUI_GESTURES:
        assert gesture not in press, f"{PRESS} has {gesture}: a gesture on a tile holds the scroll"
    # iOS's own menu and the press watched from UIKit - nothing else on the tile: no tap, no pull, no scroll of its own
    for instead in ("refreshable", "pullsToShuffle", "scroll"):
        assert instead not in press, instead
    # the one recognizer, the file's own, that only watches
    assert re.findall(r"class (\w+): (UI\w*GestureRecognizer)\b", press) == [("PressWatcher", "UIGestureRecognizer")]
    assert press.count("addGestureRecognizer(") == 1 and "window.addGestureRecognizer(added)" in press
    assert "private final class PressWatcher: UIGestureRecognizer, UIGestureRecognizerDelegate {" in press


def test_the_press_watcher_never_recognizes_cancels_or_delays():
    watcher = flat(body(code(PRESS), "private final class PressWatcher: UIGestureRecognizer,"))
    # it cancels no touch in the view and delays neither its beginning nor its end - the tile's button, the scroll and
    # iOS's menu get every touch as they would without it
    assert ("super.init(target: nil, action: nil) cancelsTouchesInView = false delaysTouchesBegan = false "
            "delaysTouchesEnded = false delegate = self }") in watcher
    settings = re.findall(r"\b(cancelsTouchesInView|delaysTouchesBegan|delaysTouchesEnded|requiresExclusiveTouchType)"
                          r" = (\w+)", code(PRESS))
    assert sorted(settings) == [("cancelsTouchesInView", "false"), ("delaysTouchesBegan", "false"),
                                ("delaysTouchesEnded", "false")], settings
    # it never recognizes: no state but .failed is ever set, so it can neither prevent nor cancel another gesture
    states = re.findall(r"\bstate\s*=\s*(?:UIGestureRecognizer\.State)?\.(\w+)", watcher)
    assert states and set(states) == {"failed"}, states
    assert "if state == .possible { state = .failed }" in watcher
    # beside every other gesture; it waits for none, and asks none to wait for it
    for question, answer in (("shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer", "true"),
                             ("shouldRequireFailureOf other: UIGestureRecognizer", "false"),
                             ("shouldBeRequiredToFailBy other: UIGestureRecognizer", "false")):
        assert f"func gestureRecognizer(_ gesture: UIGestureRecognizer, {question}) -> Bool {{ {answer} }}" in watcher
    assert watcher.count("func gestureRecognizer(") == 3
    # (the review of 72d1a87c) setting `state` is the subclass header's, imported here as its sister files do
    assert "import UIKit.UIGestureRecognizerSubclass" in code(PRESS)


def test_the_press_is_down_until_it_lifts_moves_away_or_its_time_is_up():
    press = flat(code(PRESS))
    watcher = flat(body(code(PRESS), "private final class PressWatcher: UIGestureRecognizer,"))
    # down on the tile sets pressing; a touch anywhere else fails at once, as the queue's TouchDown does - and one over
    # the tile on another page drawn over it (`onPage`: test_the_press_watcher_stays_on_its_page)
    began = flat(body(watcher, "override func touchesBegan("))
    assert ("guard let touch = touches.first, let marker, marker.window != nil, "
            "marker.bounds.contains(touch.location(in: marker)), Self.onPage(touch, of: marker) else "
            "{ state = .failed return }") in began
    assert began.endswith("marker.pressed(true) }")
    # a move past the slop, an end, a cancel or the watched time clears it (`away`), and fails
    assert ("if hypot(at.x - downAt.x, at.y - downAt.y) > Self.slop { away() }"
            in flat(body(watcher, "override func touchesMoved(")))
    for phase in ("touchesEnded", "touchesCancelled"):
        assert flat(body(watcher, f"override func {phase}(")).endswith(
            "guard let finger, touches.contains(finger) else { return } away() }"), phase
    assert "DispatchQueue.main.asyncAfter(deadline: .now() + Self.watched, execute: work)" in began
    assert "MainActor.assumeIsolated { self?.away() }" in began
    assert "private func away() { letGo() if state == .possible { state = .failed } }" in watcher
    assert "private func letGo() { guard finger != nil else { return } forget() marker?.pressed(false) }" in watcher
    assert "override func reset() { super.reset() letGo() }" in watcher
    # LongPressGesture's own slop (U3a's reading): about where a scroll view's pan takes the touch
    assert "static let slop: CGFloat = 10" in watcher
    # watched longer than the rest, so the rest is over while the finger is still down
    watched = re.search(r"static let watched: Double = ([0-9.]+)", watcher)
    rest = re.search(r"let menuRest: Duration = \.milliseconds\((\d+)\)", flat(code(CLICKS)))
    assert watched and rest and float(watched.group(1)) * 1000 > int(rest.group(1))
    # the tile's state, told by UIKit
    assert "@State private var pressing = false" in press
    assert "marker.pressed = { (now: Bool) -> Void in pressing = now }" in press


def test_the_press_is_watched_from_the_window_behind_the_tile():
    press = flat(code(PRESS))
    # behind the tile and after its menu - never in the menu's lifted preview - and no touch lands on it
    assert (".contextMenu {" in press and press.index(".contextMenu {")
            < press.index(".background { PressMarker(pressing: $pressing) .allowsHitTesting(false) "
                          ".accessibilityHidden(true) }"))
    assert press.count("PressMarker(") == 1 and "private struct PressMarker: UIViewRepresentable {" in press
    marker = flat(body(code(PRESS), "private final class PressMarkerView: UIView {"))
    assert "isUserInteractionEnabled = false" in marker
    # on the window while the marker is in one, off it once it leaves - a finger still down let go after the pass
    moved = flat(body(marker, "override func didMoveToWindow() {"))
    assert ("let held = watcher.holding watcher.forget() watcher.view?.removeGestureRecognizer(watcher) "
            "self.watcher = nil if held { let tell = pressed Task { @MainActor in tell(false) } }") in moved
    assert moved.endswith("guard let window else { return } let added = PressWatcher(marker: self) "
                          "window.addGestureRecognizer(added) watcher = added }")


#? (notes/ios.md "The long-press watcher stays on its page (isDescendant)") the review of 72d1a87c's finding 3 and App
#? Design's guard for it: on the window, the watcher saw a finger held on a sheet, Now Playing or the player bar over
#? where its tile lies as a press on the tile, and asked for the album's songs. Now a touch over the tile must have
#? landed on the tile's own page - its marker's nearest view controller's view, found up the responder chain as the
#? touch begins and never kept - by `isDescendant(of:)`. Ruled out only when the touch's view and the page are both
#? found; either missing, the touch is watched as before. No new waiting relation: the guard is a question the watcher
#? asks itself, failing as a touch outside the tile does (test_the_press_watcher_never_recognizes_cancels_or_delays
#? keeps the rest).
def test_the_press_watcher_stays_on_its_page():
    press = code(PRESS)
    watcher_code = body(press, "private final class PressWatcher: UIGestureRecognizer,")
    watcher = flat(watcher_code)
    began = flat(body(watcher, "override func touchesBegan("))
    # looked up as the touch begins - after the bounds, so only for a touch over the tile - failing as they do, at once
    assert ("marker.bounds.contains(touch.location(in: marker)), Self.onPage(touch, of: marker) else "
            "{ state = .failed return }") in began
    assert began.index("Self.onPage(") < began.index("finger = touch") < began.index("marker.pressed(true)")
    # the touch's own view inside the page; either not found, the touch is on the page as far as the guard goes
    on_page = flat(body(watcher, "private static func onPage(_ touch: UITouch, of marker: UIView) -> Bool {"))
    assert on_page == ("private static func onPage(_ touch: UITouch, of marker: UIView) -> Bool { guard let touched = "
                       "touch.view, let page = pageView(of: marker) else { return true } "
                       "return touched.isDescendant(of: page) }"), on_page
    assert "return false" not in on_page and press.count("isDescendant(of:") == 1
    # the page: the first view controller up the marker's responder chain, its view if loaded - never loaded for this
    page = flat(body(watcher, "private static func pageView(of marker: UIView) -> UIView? {"))
    assert page == ("private static func pageView(of marker: UIView) -> UIView? { var responder: UIResponder? = "
                    "marker.next while let current = responder { if let controller = current as? UIViewController "
                    "{ return controller.viewIfLoaded } responder = current.next } return nil }"), page
    # never kept across touches: both static, each called from one place, and nothing stored but what was there - no
    # controller, page or view held by the watcher or the marker
    assert press.count("onPage(") == 2 and press.count("pageView(") == 2
    members = r"^    (?:(?:private|fileprivate|static|weak|lazy|nonisolated)\s+)*(?:var|let)\s+(\w+)"
    assert re.findall(members, watcher_code, re.M) == ["slop", "watched", "marker", "finger", "downAt", "timeUp",
                                                       "holding"]
    assert "var holding: Bool { finger != nil }" in watcher
    marker_code = body(press, "private final class PressMarkerView: UIView {")
    assert re.findall(members, marker_code, re.M) == ["pressed", "watcher"]
    assert press.count("UIViewController") == 1 and press.count("viewIfLoaded") == 1
    assert not re.search(r"\blazy\b", press)


def test_the_press_starts_the_ask_beside_the_tap_and_the_scroll():
    press = flat(code(PRESS))
    # the right-click's rest, the finger held: then the right-click's ask (AlbumMenuAsk) - its own task, so the menu's
    # cancelling the touch (pressing cleared) never calls it off once it's under way
    assert ".task(id: MenuAsking(over: pressing, stamp: stamp)) { guard pressing, !ask.asking else { return } " \
           "try? await Task.sleep(for: menuRest) guard !Task.isCancelled else { return } ask.rested(route," in press
    assert "@State private var ask = AlbumMenuAsk()" in press
    rested = flat(body(code(CLICKS), "func rested("))
    assert "out = Task { @MainActor in let failure = await ask(asked," in rested
