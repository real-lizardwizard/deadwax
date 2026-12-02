"""
The iPhone app's Library pull plays a random album (notes/ios.md "The Library's pull plays a random album (2 Dec)";
James, 27 Nov: "pulling down in library should pick a random album to play, not shuffle everything"; App Design's rule,
iphone-redesign.md "Changed 27 Nov: a pull on the Library plays a random album", drawn on iLibraryPull).

Read from the Swift source, as the other ios tests read theirs: every page of the Library's switch draws the band above
its first row and pulls by it - armed only when the band has an album with its songs in hand; the release plays that
album from its first song, in order, through the player's own album play, nothing awaited first; the pick is looked at
as the Library shows and as what it hangs on changes, its songs asked in an unstructured task; offline it is from what
is on this phone; the band's words are Core's, drawn as they are, never titled, in tokens alone; the Mac has no pull and
nothing new; an album's and a playlist's own pull still shuffle them; the •••'s Shuffle and the Mac's toolbar Shuffle
stay. Core's rules (the pick, the ask ahead, the band's states and words) are held by RandomAlbumTests.swift.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
LIBRARY = APP / "Library" / "LibraryView.swift"
BAND = APP / "Library" / "RandomPullBandView.swift"
MODEL = APP / "Models" / "RandomAlbumModel.swift"
PULL_VIEW = APP / "Library" / "PullShuffleView.swift"
ALBUM = APP / "Album" / "AlbumView.swift"
PLAYLIST = APP / "Playlists" / "PlaylistView.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_random_pull_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


phone_look = _load("test_ios_phone_look")
# each page of the switch, and how it reaches its pull
PAGES = [
    (APP / "Library" / "AlbumsScreen.swift", "if let pull = page?.pull {", ".pullsToShuffle(page?.pull?.pulling)"),
    (APP / "Library" / "ArtistsScreen.swift", "if let pull = page?.pull {", ".pullsToShuffle(page?.pull?.pulling)"),
    (APP / "Library" / "SongsScreen.swift", "if let pull = page?.pull {", ".pullsToShuffle(page?.pull?.pulling)"),
    (APP / "Playlists" / "PlaylistsScreen.swift", "if let pull {", ".pullsToShuffle(pull?.pulling)"),
]


def code(path: Path) -> str:
    """A Swift file with its // comments blanked (none of these files' strings hold a //)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def partner(text: str, opening: int) -> int:
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return index
    raise AssertionError("unbalanced braces")


def block(text: str, opening: int) -> str:
    return text[opening + 1:partner(text, opening)]


def func(text: str, name: str) -> str:
    found = list(re.finditer(r"\bfunc\s+" + name + r"\b[^{]*\{", text))
    assert len(found) == 1, f"func {name} is declared {len(found)} times"
    return block(text, found[0].end() - 1)


def declared(text: str, opening: str) -> str:
    """What the declaration starting `opening` holds, to its closing brace."""
    at = text.index(opening)
    return block(text, text.index("{", at))


def test_every_page_of_the_switch_draws_the_band_and_pulls_by_it():
    for path, unwrap, pulls in PAGES:
        source = code(path)
        # the band in the room the pull opens above the first row - the anchor's overlay, from its foot up
        assert source.count("RandomPullBandView(pull: pull)") == 1, path.name
        anchor = source.index(".id(ShelfAnchor.top)")
        overlay = source.index(".overlay(alignment: .bottom) {", anchor)
        drawn = block(source, source.index("{", overlay))
        assert unwrap in drawn and "RandomPullBandView(pull: pull)" in drawn, path.name
        assert ".fixedSize(horizontal: false, vertical: true)" in drawn, path.name
        # the shuffle's graphic is gone from the Library's pages; the pull is the page's scroll view's, as it was
        assert "PullShuffleGraphic(" not in source, path.name
        assert source.count(".pullsToShuffle(") == 1 and pulls in source, path.name
        assert "let pull: LibraryPull?" in source, path.name


def test_the_pull_arms_only_with_the_albums_songs_in_hand():
    band = code(BAND)
    pull = declared(band, "struct LibraryPull {")
    assert "var pulling: PullShuffling { PullShuffling(state: state, band: random.band, on: on, start: start) }" in pull
    view = code(PULL_VIEW)
    shuffling = declared(view, "struct PullShuffling {")
    assert "let ready: Bool" in shuffling and "let can:" not in shuffling
    # the Library's arms by its band, an album's or a playlist's page by its Shuffle, as it did
    assert "self.init(state: state, ready: band.armable, on: on, start: start)" in shuffling
    assert "self.init(state: state, ready: can.starts, on: on, start: start)" in shuffling
    # and the scroll view arms, and releases, by it alone
    assert view.count("ready: pulling.ready") == 2 and "pulling.can" not in view
    armable = flat(declared((CORE / "PullShuffle.swift").read_text(encoding="utf-8"), "public var armable: Bool {"))
    assert armable == "if case .album = self { return true } return false"


def test_the_release_plays_the_album_in_order_with_nothing_awaited():
    library = code(LIBRARY)
    played = func(library, "playRandom")
    # the album as its page's Play plays it, from its first song, not shuffled
    assert "player.play(songs: taken.songs, album: taken.album, at: 0, shuffle: false)" in played
    ahead = played[:played.index("player.play(")]
    assert "randomAlbum.take(from: randomFrom, client: server.client, player: player," in ahead
    assert not re.search(r"\bawait\b|\bTask\b", ahead), "nothing awaited before the play"
    # every page's pull starts it
    made = func(library, "pull")
    assert "LibraryPull(state: state, random: randomAlbum, on: on, start: playRandom)" in made
    page = func(library, "pageView")
    for state in ("albumsPull", "playlistsPull", "artistsPull", "songsPull"):
        assert f"pull: pull({state}, on: pulls)" in page, state
    assert "shuffleNow" not in page, "no page's pull shuffles"
    # the model's take: the next pick asked in the same call, unstructured
    model = code(MODEL)
    take = func(model, "take")
    assert "ahead.take(now: Self.now(), random: Self.chance, inHand: inHand)" in take
    assert "if let next = taken.next { send(next, client: client, player: player, inHand: inHand) }" in take


def test_the_pick_is_asked_ahead_as_the_library_shows():
    library = code(LIBRARY)
    look = func(library, "lookRandom")
    assert "guard pullsHere else { return }" in look
    assert "playing: player.current?.track.albumId" in look
    # the side's albums, or the downloaded ones with a song here offline - Core's rule
    assert "RandomAlbumPick.albums(from, side: library.albums(side == .all ? .store : library.scope)?.albums," in look
    assert "downloaded: from == .downloaded ? downloads.downloadedAlbums : []," in look
    assert re.search(r"RandomAlbumPick\.from\(online: reachability\.online, scope: side == \.all \? \.store : "
                     r"library\.scope\)", library)
    here = func(library, "hereToPlay")
    assert "OfflineAlbum.playable(kept.song ?? [], here: downloads.isHere)" in here
    # looked at as the Library shows: it appearing, its tab, the app in front, a new person - and as what it hangs on
    # changes (the watch), only where it pulls
    appear = declared(library, ".onAppear {")
    assert "lookRandom()" in appear
    tab = declared(library, ".onChange(of: navigation.tab) {")
    assert "if tab == .library { lookRandom() }" in tab
    scene = declared(library, ".onChange(of: scenePhase) {")
    assert "if phase == .active, navigation.tab == .library { lookRandom() }" in scene
    person = declared(library, ".onChange(of: server.person) {")
    assert person.index("randomAlbum.reset()") < person.index("lookRandom()")
    watch = declared(library, ".background {")
    assert "if pullsHere {" in watch and "RandomPickWatch(from: randomFrom) { lookRandom() }" in watch
    band = code(BAND)
    key = declared(band, "private var key: Key {")
    assert "playing: player.current?.track.albumId" in key and "library.shelves[scope]?.serial" in key
    # the ask: the album route, in an unstructured task - the Library left doesn't call it off
    model = code(MODEL)
    send = func(model, "send")
    assert "Task { [weak self] in" in send and "try await client.album(id: ask.album)" in send
    # offline nothing is asked: what is on this phone is in hand
    assert 'from == .downloaded ? here : { _ in nil }' in model


def test_the_band_draws_cores_words_in_tokens_never_titled():
    band = code(BAND)
    view = declared(band, "struct RandomPullBandView: View {")
    assert "let band = pull.random.face(phase)" in view
    assert "RandomPullWords.line(phase, band: band, device: Platform.device)" in view
    # "Release to play" alone in the accent
    assert "let accent = RandomPullWords.accent(phase, band: band)" in view
    assert ".foregroundStyle(accent ? DWPalette.acc : DWPalette.t2)" in view
    # the cover, the name and the facts only for an album; words with no cover otherwise
    assert view.count("if case .album(let album) = band {") == 2
    assert "CoverImage(id: album.coverArt, size: RandomPullLook.cover)" in view
    assert "Text(album.name)" in view and "Text(album.facts)" in view
    # never titled: prompts and statements, as the pull's words have been
    assert ".titled" not in band
    # tokens only
    assert not re.search(r"\bColor\s*\(|0x[0-9a-fA-F]{6}|\.system\(|Font\.(system|custom)|cornerRadius", band)
    assert "DWRule(colour: DWPalette.rowRule)" in view and ".clipShape(DWCorners.coverShape)" in view
    # each size as the board draws it, said where it was read (the comment kept)
    look = declared(BAND.read_text(encoding="utf-8"), "enum RandomPullLook {")
    for name, value in (("height", "112"), ("cover", "80"), ("gap", "14"), ("wordsGap", "2")):
        assert re.search(rf"static let {name}: CGFloat = {value} +// drawn: iLibraryPull", look), name
    # the phone's type and the look's pieces drawn here, listed among the phone's slices (test_ios_phone_look.py)
    assert "Library/RandomPullBandView.swift" in phone_look.RANDOM_PULL_PAGES
    assert phone_look.RANDOM_PULL_PAGES <= phone_look.SLICES
    # VoiceOver doesn't read it, and it takes no touch
    assert ".accessibilityHidden(true)" in view and ".allowsHitTesting(false)" in view
    # the words live with the pull's, in Core
    core = (CORE / "PullShuffle.swift").read_text(encoding="utf-8")
    words = declared(core, "public enum RandomPullWords {")
    for said in ('"Pull to play a random album"', '"Release to play"', '"Finding an album…"', '"No albums here to play"',
                 '"Nothing on this \\(device == .mac ? "Mac" : "iPhone") to play"'):
        assert said in words, said


def test_the_mac_has_no_pull_and_nothing_new():
    library = code(LIBRARY)
    assert "private var pullsHere: Bool { !Platform.mac && PullShuffling.available }" in library
    assert "guard pullsHere else { return nil }" in func(library, "pull")
    for path in sorted((APP / "Mac").rglob("*.swift")):
        source = code(path)
        for word in ("RandomPullBandView", "LibraryPull", "RandomAlbumModel", "pullsToShuffle", "PullShuffleGraphic"):
            assert word not in source, f"{path.name} has {word}"
    # the iOS 17 phone reads no pull, and asks nothing ahead for one
    available = declared(code(PULL_VIEW), "static var available: Bool {")
    assert "if #available(iOS 18.0, *) { return true }" in available


def test_an_albums_and_a_playlists_own_pull_still_shuffle():
    for path, on in ((ALBUM, "on: shown"), (PLAYLIST, "on: shown && !editing")):
        source = code(path)
        for word in ("Random", "LibraryPull", "randomAlbum"):
            assert word not in source, f"{path.name} has {word}"
        assert f".pullsToShuffle(PullShuffling(state: pull, can: can, {on}, start: pulled))" in source, path.name
        assert "PullShuffleGraphic(state: pull, can: can, of: .page)" in source, path.name
        assert func(source, "pulled").strip().endswith("play(at: nil, shuffle: true)"), path.name


def test_shuffle_everything_stays_in_the_more_and_on_the_macs_toolbar():
    library = code(LIBRARY)
    item = declared(library, "private func menuItem(")
    assert "case .shuffle: Button(action: shuffleNow) { Label(words, systemImage: \"shuffle\") }" in flat(item)
    shuffle = func(library, "shuffleNow")
    assert "shuffles.take(shuffleOf, level: PlaylistPlay.songsLevel(player.normalization))" in shuffle
    switch = (CORE / "LibrarySwitch.swift").read_text(encoding="utf-8")
    assert "default: sections.append([.shuffle(shuffle)])" in switch
    for name in ("MacAlbumsPage.swift", "MacArtistsPage.swift"):
        assert "Button(ShuffleWords.shuffle.titled, action: shuffle)" in code(APP / "Mac" / "Library" / name), name
