"""
U7a, its first part (notes/ios.md "U7a: every cover on the Mac opens full size (3 Dec)"; James: "Click the cover"): on
the Mac a click on any album's cover opens it full size, in the one viewer (CoverViewer) - and nothing changes on the
phone.

Read from the Swift source, as the other ios tests read theirs: one presenter for each window (the main window's at
RootView's root, never in DesktopFrame.swift; each sheet's that shows a cover, so it opens over the sheet), every cover
view saying what it shows (ShownCover) so that only a cover shown opens, Platform's helpers the Mac's alone (the view
itself on the phone - HELPERS), every place the Mac draws a cover carrying its click - a standalone cover VoiceOver's
button, a row's its named action, a whole row that is its picture's read as itself, a tile's cover its own button with
the ▶ left to play - the editor's pictures moved from FullCoverView to the one viewer on the Mac (the phone's editor
keeps it), and the viewer taking any picture by its source, with the size line (both devices' since 23 Dec:
test_ios_cover_pixels.py). Core's rules
(CoverZoom.opens and showsFull, the preview rule, the words, DeadwaxClient.fullPicture and, since U7a-1b,
archiveOriginal) are held by CoverViewerTests.swift. Nothing here was seen on the Mac: docs/ios.md's checks 845 on ask
James. (U7a-2) The Release tab's covers: test_the_cover_boxs_two_covers_open_full_size and its neighbour. (U7a-3 -
James: "Yes, artists too") An artist's picture opens the same way, round and named as theirs:
test_artist_pictures_open_too and its neighbours; checks 861 on.

(7 Dec - James: "also clicking on the album art in the library shouldn't pull it up big, that was a mistake", and asked
where, "Library only"; notes/ios.md "The Library's covers don't open full size (7 Dec)") Every page of the sidebar's
Library group - Albums, Artists, Songs and Downloaded - takes no cover click and no full-size action: a click on a cover
there is its tile's or its row's own (test_the_library_group_takes_no_cover_click). Everywhere else is as U7a left it
(test_outside_the_library_covers_still_open). Checks 1030-1035.
"""

import re
from pathlib import Path

from ios_swift import code_only

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
PLATFORM = APP / "Shared" / "Platform.swift"
CLICK = APP / "Mac" / "Components" / "MacCoverClick.swift"
SHOWN = APP / "Shared" / "CoverFullSize.swift"
SHOWN_COVER = APP / "Shared" / "ShownCover.swift"
VIEWER = APP / "Player" / "CoverViewer.swift"


def code(path: Path) -> str:
    """A Swift file as code: its comments and its strings' characters blanked, its whitespace one space."""
    return re.sub(r"\s+", " ", code_only(path.read_text(encoding="utf-8")))


def body(text: str, opening: str) -> str:
    """What `opening`'s braces hold, the braces with it."""
    start = text.index(opening)
    brace = text.index("{", start + len(opening) - 1)
    depth = 0
    for end in range(brace, len(text)):
        depth += {"{": 1, "}": -1}.get(text[end], 0)
        if depth == 0:
            return text[start:end + 1]
    raise AssertionError(f"{opening}: never closed")


def halves() -> tuple[str, str]:
    """Platform.swift's Mac half and its phone half, as code."""
    text = code_only(PLATFORM.read_text(encoding="utf-8"))
    mac, phone = text.split("\n#else\n")
    return re.sub(r"\s+", " ", mac), re.sub(r"\s+", " ", phone.split("\n#endif\n")[0])


HELPERS = {
    "coverPresenter()": "modifier(CoverPresenting())",
    # (U7a's review) told a caption, said first - the Release tab's Cover box's
    'opensFullSize(_ source: CoverSource, album: String, artist: String, caption: String = "")':
        "modifier(FullSizeClick(source: source, album: album, artist: artist, "
        "spoken: CoverViewerWords.open(source, album: album, artist: artist, caption: caption)))",
    # (U7a's review) a whole row that is its picture's: the click, and the row's own element a button only while it
    # opens (test_a_whole_rows_picture_keeps_the_row_read_whole)
    "rowOpensFullSize(_ source: CoverSource, album: String, artist: String)":
        "modifier(FullSizeClick(source: source, album: album, artist: artist, spoken: nil)) "
        ".modifier(FullSizeAction(source: source, album: album, artist: artist, button: true))",
    "coverClick(_ source: CoverSource, album: String, artist: String)":
        "modifier(FullSizeClick(source: source, album: album, artist: artist, spoken: nil))",
    "coverAction(_ source: CoverSource, album: String, artist: String)":
        "modifier(FullSizeAction(source: source, album: album, artist: artist))",
    # (7 Dec) still an artist's Top Songs', the Release tab's pressings' and the side panel's Queue's - no longer the
    # Library's rows'
    "leadingCoverClick(_ source: CoverSource, album: String, artist: String, side: CGFloat, inset: CGFloat = 0)":
        "modifier(MacLeadingCover(source: source, album: album, artist: artist, side: side, inset: inset))",
    # (7 Dec) `tileCoverOpens` (MacTileCover) taken out: its one caller was LibraryTile, the Library's
    # (test_the_library_group_takes_no_cover_click)
    # (U7a-3) an artist's tile: Similar Artists' - (7 Dec) no longer the Artists Grid's, the Library's
    "artistTileOpens(_ source: CoverSource, artist: String, side: CGFloat)":
        "modifier(MacArtistTile(source: source, artist: artist, side: side))",
}


# ----------------------------------------------------------------------------- the Mac's alone

def test_every_helper_is_the_macs_alone():
    mac, phone = halves()
    for helper, drawn in HELPERS.items():
        signature = re.escape(f"func {helper} -> some View {{")
        # the phone: the view itself - no click, no presenter, no VoiceOver button added
        assert re.search(signature + r" self \}", phone), helper
        # the Mac: its one modifier
        assert re.search(signature + " " + re.escape(drawn) + r" \}", mac), helper
    # the presenter's environment is the Mac's: nil on the phone, read by nothing there
    shown = code(SHOWN)
    assert "@Entry var showCover: CoverPresenter? = nil" in shown
    readers = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift") if "\\.showCover" in code(path))
    assert readers == ["Mac/Components/MacCoverClick.swift"]


def test_one_presenter_for_each_window():
    every = {p.relative_to(APP).as_posix(): code(p).count(".coverPresenter()") for p in APP.rglob("*.swift")}
    placed = {name: count for name, count in every.items() if count}
    # the main window's (RootView's app), Album Info's sheet, a file's every tag (a sheet over Tags), Compare covers
    assert placed == {"Root/RootView.swift": 1, "Album/AlbumInfoView.swift": 1, "Mac/Edit/MacTagsTab.swift": 1,
                      "Edit/ReleasePage.swift": 1}
    root = code(APP / "Root" / "RootView.swift")
    assert "case .ready: app .coverPresenter() .accessibilityHidden(server.signInOver != nil)" in root
    # never in the desktop frame (the player bar keeps its own viewer, test_ios_mac's frame test)
    assert "coverPresenter" not in code(APP / "Root" / "DesktopFrame.swift")
    info = code(APP / "Album" / "AlbumInfoView.swift")
    assert ".coverPresenter()" in body(info, "struct AlbumInfoSheet: View {")
    tags = code(APP / "Mac" / "Edit" / "MacTagsTab.swift")
    assert ".navigationTitle(tags.file(filename)?.title ?? filename) .coverPresenter()" in body(
        tags, "struct MacTrackTags: View {")
    compare = body(code(APP / "Edit" / "ReleasePage.swift"), "struct CompareCoversView: View {")
    assert ".coverPresenter()" in compare
    # the presenter: one viewer, its root the Mac's sheet (coverViewer's), the environment handed down
    click = code(CLICK)
    presenting = body(click, "struct CoverPresenting: ViewModifier {")
    assert "@State private var presenter = CoverPresenter()" in presenting
    assert ".environment(\\.showCover, presenter) .coverViewer($presenter.viewing, onDismiss: {})" in presenting
    presenter = body(code(SHOWN), "final class CoverPresenter {")
    assert "guard viewing == nil else { return }" in presenter
    assert "CoverViewing.put(cover, into:" in presenter


# ----------------------------------------------------------------------------- only a cover shown opens

def test_every_cover_view_says_what_it_shows():
    for path, value in ((APP / "Shared" / "CoverImage.swift", "image"),
                        (APP / "Shared" / "ArchiveCover.swift", "image"),
                        (APP / "Edit" / "LibraryScanModel.swift", "shown"),
                        (APP / "Edit" / "ArtworkLyricsPages.swift", "image"),
                        (APP / "Mac" / "Edit" / "MacTagsTab.swift", "image"),
                        # (U7a-3) the square in an artist's folder, the artist page's
                        (APP / "Artist" / "ArtistToolsModel.swift", "shown")):
        assert code(path).count(f".preference(key: ShownCover.self, value: {value})") == 1, path.name
    shown = body(code(SHOWN_COVER), "struct ShownCover: PreferenceKey {")
    assert "static let defaultValue: UIImage? = nil" in shown
    assert "value = value ?? nextValue()" in shown


def test_only_a_cover_shown_takes_the_click():
    click = code(CLICK)
    # (7 Dec) MacTileCover taken out with tileCoverOpens, its one caller the Library's tile
    assert "MacTileCover" not in click and "TileCoverHit" not in click
    for name in ("FullSizeClick", "FullSizeAction", "MacLeadingCover", "MacArtistTile"):
        part = body(click, f"struct {name}: ViewModifier {{")
        assert "let opens = showCover != nil && CoverZoom.opens(source, shown: shown != nil, kept: false)" in part, name
        assert ".onPreferenceChange(ShownCover.self) { (now: UIImage?) -> Void in shown = now }" in part, name
    opening = body(click, "enum CoverOpening {")
    assert "guard let presenter, CoverZoom.opens(source, shown: shown != nil, kept: false) else { return }" in opening
    assert "presenter.show(ViewedCover(source: source, album: album, artist: artist, drawn: shown))" in opening
    # the cover's own click: taken while it shows a picture (a child's tap beats its row's), given back while not
    own = body(click, "struct FullSizeClick: ViewModifier {")
    assert ".gesture(TapGesture().onEnded { open() }, including: opens ? .all : .subviews)" in own
    assert ".help(opens ? CoverViewerWords.help(for: source) : " in own
    # standing alone, VoiceOver's button, hidden while it shows nothing; inside a row, the row's action
    assert (".accessibilityElement(children: .ignore) .accessibilityLabel(spoken) .accessibilityAddTraits(.isButton) "
            ".accessibilityAction { open() } .accessibilityHidden(!opens)") in own
    action = body(click, "struct FullSizeAction: ViewModifier {")
    assert "if opens { Button(CoverViewerWords.action(for: source)) {" in action
    # laid over a row or a tile, outside its .disabled - taking no click while the cover shows nothing
    for name in ("MacLeadingCover", "MacArtistTile"):
        assert ".allowsHitTesting(opens)" in body(click, f"struct {name}: ViewModifier {{"), name


def test_a_whole_rows_picture_keeps_the_row_read_whole():
    # (U7a's review, App Design) a whole row that is its picture's - a picture inside a track in Tags (MacPictureRow), a
    # CD art picture and its name on Artwork - keeps its own element and label for VoiceOver, read whole while its
    # picture loads and after it fails: never hidden, never relabelled. It gains the button trait and the action Show
    # Cover Full Screen only while it opens (Platform's rowOpensFullSize: FullSizeClick with no words of its own, then
    # FullSizeAction told it is a button - HELPERS)
    click = code(CLICK)
    action = body(click, "struct FullSizeAction: ViewModifier {")
    assert "var button = false" in action
    assert (".transformPreference(ShownCover.self) { (value: inout UIImage?) -> Void in value = nil } "
            ".accessibilityAddTraits(button && opens ? .isButton : []) .accessibilityActions {") in action
    for word in ("accessibilityHidden", "accessibilityLabel", "accessibilityElement"):
        assert word not in action, word
    # FullSizeClick's own element - its label, its button, hidden while it shows nothing - only for words of its own
    own = body(click, "struct FullSizeClick: ViewModifier {")
    assert own.count(".accessibilityHidden(!opens)") == 1
    assert own.index("if let spoken {") < own.index(".accessibilityHidden(!opens)") < own.index("} else { clicked }")
    # the hosts: their own element and label, then the row's opening
    tags = code(APP / "Mac" / "Edit" / "MacTagsTab.swift")
    row = body(tags, "private struct MacPictureRow: View {")
    assert (".contentShape(Rectangle()) .accessibilityElement(children: .combine) "
            ".accessibilityLabel(TrackInspector.pictureLabel(picture)) .task(id:") in row
    assert ".isButton" not in row and "accessibilityHidden(!" not in row
    assert tags.count(".rowOpensFullSize(") == 1 and "opensFullSize(" not in tags.replace("rowOpensFullSize(", "")
    artwork = code(APP / "Mac" / "Edit" / "MacArtworkTab.swift")
    assert artwork.count(".rowOpensFullSize(") == 1 and ".opensFullSize(.discArt" not in artwork


# ----------------------------------------------------------------------------- the Grid's tile

def test_a_library_tiles_cover_is_the_tiles_and_its_play_button_still_plays():
    # (7 Dec, moved from test_a_tiles_cover_opens_and_its_play_button_still_plays: James, "Library only") LibraryTile is
    # drawn only in the Library's group (AlbumsScreen, MacAlbumsPage), so its cover takes no click of its own: the
    # tile's button has it - the Albums Grid's selects it (U6b), Downloaded's opens the album - and VoiceOver's button
    # "Cover of Dummy - show full screen" beside the tile's is gone. Its .disabled, its label and its right-click as
    # they were (U3a: the menu on the whole tile)
    tile = body(code(APP / "Library" / "LibraryTiles.swift"), "struct LibraryTile: View {")
    order = [".disabled(dimmed)", ".accessibilityLabel(LibraryTile.spoken(",
             ".albumRightClick(AlbumRoute(album), tile: true)", ".albumLongPress(AlbumRoute(album))"]
    places = [tile.index(step) for step in order]
    assert places == sorted(places)
    assert "Button(action: open)" in tile
    # its body's last two steps, nothing after them (its spoken words follow the body)
    drawn = tile[:tile.index("static func spoken(")].rstrip()
    assert drawn.endswith(".albumRightClick(AlbumRoute(album), tile: true) .albumLongPress(AlbumRoute(album)) }")
    # the ▶ still plays: drawn in the cover's own overlay (TileCoverPlay), MacCoverPlay's button at its tokens - and a
    # double-click on it is the ▶'s, never the tile's (MacTileWords' `play`, test_ios_mac_pointer.py)
    assert ".overlay(alignment: .bottomLeading) { TileCoverPlay() }" in tile
    play = code(APP / "Mac" / "Library" / "MacCoverPlay.swift")
    assert "let size = CGFloat(MacLook.coverPlaySize)" in play
    assert ".padding(.leading, CGFloat(MacLook.coverPlayInset)) .padding(.bottom, CGFloat(MacLook.coverPlayInset))" in play
    # (11 Dec) at full strength from the first, a click before the songs kept (test_ios_mac_resize_cursor.py)
    assert "Button { play.play() } label: {" in play


# ----------------------------------------------------------------------------- every place

SITES = [
    # the editor (E2-E4, the Release tab's, are U7a-2's: test_the_cover_boxs_two_covers_open_full_size and
    # test_a_pressing_rows_cover_opens_and_never_chooses_it)
    ("Mac/Edit/MacEditHeader.swift", ".opensFullSize(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Edit/MacArtworkTab.swift", ".opensFullSize(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    # (U7a's review) CD art and a track's picture: whole rows that are their picture's, read as themselves
    # (test_a_whole_rows_picture_keeps_the_row_read_whole)
    ("Mac/Edit/MacArtworkTab.swift", ".accessibilityElement(children: .ignore) "
     ".accessibilityLabel(GetResults.seeDiscArt(name)) .rowOpensFullSize(.discArt(path: album.path, file: name), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Edit/MacTagsTab.swift", "MacPictureRow(path: tags.album.path, file: file.filename, picture: picture) "
     ".rowOpensFullSize(.picture(path: tags.album.path, file: file.filename, index: picture.index), "
     "album: tags.album.album, artist: tags.album.artist)"),
    ("Mac/Edit/MacDeleteTab.swift", ".opensFullSize(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Edit/MacFolderList.swift", ".coverClick(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Edit/MacFolderList.swift", "FullSizeAction(source: .folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Manage/MacNeedsALook.swift", ".coverClick(.folder(path: album.path, mtime: album.artMtime), album: title, "
     "artist: album.artist)"),
    ("Mac/Manage/MacNeedsALook.swift", "FullSizeAction(source: .folder(path: row.album.path, mtime: row.album.artMtime), "
     "album: NeedsLook.title(row.album), artist: row.album.artist)"),
    ("Edit/ReleasePage.swift", "FolderCover(path: album.path, mtime: album.artMtime, hasArt: true, pixels: 600) "
     ".opensFullSize(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Edit/ReleasePage.swift", ".preference(key: ShownCover.self, value: incoming) "
     ".opensFullSize(.archive([ArchiveCoverID(.release, release)]), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    # everywhere else (P1, the player bar, keeps its own)
    ("Mac/Album/MacAlbumPage.swift", ".opensFullSize(.navidrome(model.coverArt ?? \"\"), album: model.name, "
     "artist: model.artist)"),
    ("Mac/Search/MacGetPage.swift", ".opensFullSize(.archive(ArchiveCoverID.addresses(release: page.chosenId, "
     "group: desk.route.id)), album: page.title, artist: page.artist)"),
    ("Info/InfoView.swift", ".coverClick(cover, album: track.album, artist: track.artist)"),
    ("Info/InfoView.swift", ".coverAction(cover, album: track.album, artist: track.artist)"),
    ("Album/AlbumInfoView.swift", ".coverClick(cover, album: album.name ?? \"\", artist: album.artist ?? \"\")"),
    ("Album/AlbumInfoView.swift", ".accessibilityElement(children: .combine) "
     ".coverAction(cover, album: album.name ?? \"\", artist: album.artist ?? \"\")"),
    ("UpNext/UpNextScreen.swift", ".coverClick(cover, album: playing.album, artist: playing.artist)"),
    ("UpNext/UpNextScreen.swift", ".coverAction(cover, album: playing.album, artist: playing.artist)"),
    ("UpNext/UpNextScreen.swift", ".modifier(DockQueueCover(source: .navidrome(track.coverArt ?? \"\"), "
     "album: track.album, artist: track.artist)) "
     ".coverAction(.navidrome(track.coverArt ?? \"\"), album: track.album, artist: track.artist)"),
    ("Player/MacPanels.swift", "content.leadingCoverClick(source, album: album, artist: artist, "
     "side: DockQueueRow<EmptyView>.coverSide(rowSize), inset: DockLook.rowSide)"),
    # (7 Dec - James: "Library only") P8-P11 and P20 taken out - LibraryTile, LibraryRow, Albums in List, Downloaded's
    # albums and All Songs, every one the sidebar's Library group's: test_the_library_group_takes_no_cover_click
    ("Mac/Search/MacSearchPage.swift", ".coverClick(cover, album: row.title, artist: coverArtist)"),
    ("Mac/Search/MacSearchPage.swift", ".coverAction(cover, album: row.title, artist: coverArtist)"),
    ("Mac/Requests/MacRequestsPage.swift", ".coverClick(.archive(addresses), album: row.title, artist: row.artist)"),
    ("Mac/Requests/MacRequestsPage.swift", ".coverAction(.archive(row.cover.map {"),
    ("Mac/Artist/MacArtistPage.swift", ".coverClick(.navidrome(id ?? \"\"), album: album, artist: artist)"),
    ("Mac/Artist/MacArtistPage.swift", ".coverClick(Self.coverSource(row), album: ArtistPageFacts.title(row), "
     "artist: desk.model.name)"),
    ("Mac/Artist/MacArtistPage.swift", "SongRightClickIfHeld(menu: line.menu) .concat(FullSizeAction("),
    ("Mac/Artist/MacArtistPage.swift", "DiscographyRightClick(route: Self.route(row)) .concat(FullSizeAction("),
    ("Artist/TopSongsSection.swift", ".disabled(!playable) .leadingCoverClick(cover, album: album.name ?? \"\", "
     "artist: album.artist ?? \"\", side: LibraryLook.rowCover)"),
    ("Artist/TopSongsSection.swift", ".coverAction(cover, album: album.name ?? \"\", artist: album.artist ?? \"\")"),
    ("Search/MBArtistView.swift", ".coverClick(.archive(ArchiveCoverID.addresses(release: nil, group: row.group.id)), "
     "album: row.title, artist: \"\")"),
    ("Downloads/DownloadsScreen.swift", ".coverClick(.navidrome(album?.coverArt ?? \"\"), album: album?.name ?? \"\", "
     "artist: album?.artist ?? \"\")"),
    ("Downloads/DownloadsScreen.swift", ".coverAction(.navidrome(album?.coverArt ?? \"\"), "
     "album: album?.name ?? \"\", artist: album?.artist ?? \"\")"),
]


def test_every_cover_on_the_mac_opens_full_size():
    for name, site in SITES:
        assert site in code(APP / name), f"{name}: {site}"
    # the queue's rows: each their cover's click and action (macCover - test_a_dimmed_queue_songs_cover_opens), the
    # playing card's above
    queue = code(APP / "UpNext" / "UpNextScreen.swift")
    assert queue.count("macCover(macActs(") == 3 and queue.count(", row.track)") == 3
    # (U7a-2) the Release tab's: the Cover box's two covers (one `opensFullSize`, in the box's `cover`) and each
    # pressing row's (one `leadingCoverClick` and its `coverAction`), and no other - the tab's tests below
    tab = code(RELEASE_TAB)
    assert tab.count(".opensFullSize(") == 1 and tab.count(".leadingCoverClick(") == 1
    assert tab.count(".coverAction(") == 1 and "coverClick" not in tab and "ShownCover" not in tab


# ----------------------------------------------------------------------------- (U7a-2) the Release tab's covers

RELEASE_TAB = APP / "Mac" / "Edit" / "MacReleaseTab.swift"


def test_the_cover_boxs_two_covers_open_full_size():
    # E2 and E3: a click on the picture shown opens it - the folder's file whole, and the pressing's front through the
    # Archive's relay from the addresses it is drawn from (the 1200 at once, its original over it - U7a-1b). The empty
    # well, with no pressing to show, is given nothing to open; a face showing no picture says so (ShownCover) and takes
    # no click (test_only_a_cover_shown_takes_the_click)
    tab = code(RELEASE_TAB)
    box = body(tab, "private var coverBox: some View {")
    assert ("cover(captions.folder, opens: .folder(path: album.path, mtime: album.artMtime)) { "
            "FolderCover(path: album.path, mtime: album.artMtime, hasArt: !album.art.isEmpty, pixels: 200) }") in box
    assert ("cover(captions.pressing, opens: retag.coverRelease.map(pressingFront)) { "
            "if let release = retag.coverRelease { "
            "ArchiveCover(addresses: ArchiveCoverID.addresses(release: release, group: groupOf(release)), "
            "size: ArchiveCoverSize.row) } else { Rectangle().fill(DWPalette.well) } }") in box
    front = body(tab, "private func pressingFront(_ release: String) -> CoverSource {")
    assert ".archive(ArchiveCoverID.addresses(release: release, group: groupOf(release)))" in front
    # each the box's own cover: VoiceOver's button over the picture hidden, and only for a source - named by the
    # folder's album, as the editor's header and Compare covers are, and (U7a's review, App Design) its caption said
    # first, "In the folder, cover of Dummy - show full screen" (CoverViewerWords.open(_:album:artist:caption:), Core's)
    cover = body(tab, "private func cover<Picture: View>(_ caption: String, opens source: CoverSource?,")
    assert (".accessibilityHidden(true) if let source { drawn.opensFullSize(source, album: coverAlbum, "
            "artist: retag.album.artist, caption: caption) } else { drawn }") in cover
    assert body(tab, "private var coverAlbum: String {").endswith(
        "{ retag.album.album.isEmpty ? retag.album.path : retag.album.album }")
    # Compare Full Size… is as it was: a button beside them, Compare covers' (its presenter and panes U7a-1's)
    assert "Button(EditAlbumPage.Words.compareFullSize.titled, action: compare)" in box


def test_a_pressing_rows_cover_opens_and_never_chooses_it():
    # E4, U4a's 40 pt cover on each pressing row: a click on it opens the pressing's front full size and does not choose
    # the pressing. The click is laid over the row's button from outside it and its .disabled (as the Library's rows'
    # are), at the cover's own place - the row's leading padding in, the cover's side - so the rest of the row still
    # chooses, and the cover opens while Apply runs or deadwax is away too. An empty face takes no click
    # (MacLeadingCover's .allowsHitTesting(opens)): the row's click chooses, as before
    tab = code(RELEASE_TAB)
    row = body(tab, "private func pressingRow(_ candidate: RetagCandidate) -> some View {")
    assert 'let addresses = ArchiveCoverID.addresses(release: release.id, group: candidate.groupMbid ?? "")' in row
    button = row[row.index("return Button {"):row.index(".buttonStyle(.plain)")]
    assert "HStack(spacing: 10) { ArchiveCover(addresses: addresses, size: ArchiveCoverSize.row)" in button
    assert ".padding(.leading, MacReleaseLook.pressingInset)" in button
    # choosing is the button's alone, and nothing of the cover's click is inside it
    assert button.startswith("return Button { retag.pick(candidate) } label: {") and row.count("retag.pick(") == 1
    for word in ("coverClick", "opensFullSize", "leadingCoverClick", "coverAction", "FullSize"):
        assert word not in button, word
    after = row[row.index(".buttonStyle(.plain)"):]
    assert after.startswith(".buttonStyle(.plain) .disabled(retag.flow.applying || !retag.flow.online) .help(words) "
                            ".accessibilityElement(children: .ignore) .accessibilityLabel(words)")
    # the click, then the row's VoiceOver action - in that order: the action stops the cover's ShownCover, which the
    # click reads. One element, read whole (check 843); the action Show Cover Full Screen (Core's action(for:))
    assert after.endswith(
        ".accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton) "
        ".leadingCoverClick(.archive(addresses), album: release.title ?? coverAlbum, artist: retag.album.artist, "
        "side: MacReleaseLook.pressingCover, inset: MacReleaseLook.pressingInset) "
        ".coverAction(.archive(addresses), album: release.title ?? coverAlbum, artist: retag.album.artist) }")
    look = body(tab, "enum MacReleaseLook {")
    assert "static let pressingCover: CGFloat = 40" in look and "static let pressingInset: CGFloat = 8" in look


def test_a_dimmed_queue_songs_cover_opens():
    # (App Design on U7a-1, 3 Dec: "looking isn't playing") a song of the queue not on this Mac while deadwax can't be
    # reached is dimmed and disabled by macActs, and its cover shown still opens: the cover's click is laid over the row
    # from outside macActs - its `.disabled`, its click and its double-click - as a dimmed tile's is. Nothing else of
    # the row changes: macActs is as U3b left it
    queue = code(APP / "UpNext" / "UpNextScreen.swift")
    cover = body(queue, "private func macCover<Row: View>(_ row: Row, _ track: QueueTrack) -> some View {")
    assert cover.replace(" ", "") == (
        "privatefuncmacCover<Row:View>(_row:Row,_track:QueueTrack)->someView{row"
        ".modifier(DockQueueCover(source:.navidrome(track.coverArt??\"\"),album:track.album,artist:track.artist))"
        ".coverAction(.navidrome(track.coverArt??\"\"),album:track.album,artist:track.artist)}")
    acts = body(queue, "private func macActs<Label: View>(")
    assert ".disabled(!playable(songID)) .onTapGesture {" in acts
    for word in ("cover", "Cover", "FullSize"):
        assert word not in acts, word
    for row in ("private func macRow(", "private func macHistoryRow(", "private func macPastRow("):
        drawn = body(queue, row)
        assert "macCover(macActs(" in drawn and drawn.index("macCover(macActs(") < drawn.index(", row.track)"), row
        assert "coverAction" not in drawn and "coverClick" not in drawn, row
    # the row itself draws no click on its cover any more: the overlay's, at the row's own padding and the cover's side
    # at the Row Size - both the row's own, one function (the Row Size read in MacPanels, test_ios_mac_rows.py)
    panels = code(APP / "Player" / "MacPanels.swift")
    laid = body(panels, "struct DockQueueCover: ViewModifier {")
    assert "@Environment(\\.macRowSize) private var rowSize" in laid
    assert ("content.leadingCoverClick(source, album: album, artist: artist, "
            "side: DockQueueRow<EmptyView>.coverSide(rowSize), inset: DockLook.rowSide)") in laid
    row = body(panels, "struct DockQueueRow<Mark: View>: View {")
    assert "coverClick" not in row and "FullSize" not in row
    assert "static func coverSide(_ rowSize: MacRowSize) -> CGFloat { max(DockLook.queueCover, CGFloat(rowSize.cover)) }" \
        in row
    assert "let side = Self.coverSide(rowSize) HStack(spacing: DockLook.rowSide) {" in row
    assert ".padding(.horizontal, DockLook.rowSide)" in row
    leading = body(code(CLICK), "struct MacLeadingCover: ViewModifier {")
    assert ".allowsHitTesting(opens) .accessibilityHidden(true) .padding(.leading, inset) }" in leading
    assert "var inset: CGFloat = 0" in leading


# ----------------------------------------------------------------------------- (U7a-3) artist pictures

ARTIST_SITES = [
    # (7 Dec - James: "Library only") the Artists page's four taken out - List's picture click and its row's action, the
    # Grid's artistTileOpens and the picture it lay over - the sidebar's Library group's:
    # test_the_library_group_takes_no_cover_click
    # an artist page's picture: told their name
    ("Mac/Artist/MacArtistPage.swift", "ArtistHeroPicture(managing: desk.managing, coverArt: model.coverArt, "
     "side: Drawn.picture, pixels: CoverSize.tile, name: model.name)"),
    # the side panel's artist: the picture's click, the element's action
    ("Player/MacPanels.swift", "let picture = CoverSource.artist(artist.preview?.coverArt ?? \"\")"),
    ("Player/MacPanels.swift", "ArtistPicture(id: artist.preview?.coverArt, side: DockLook.picture, "
     "pixels: CoverSize.tile) .coverClick(picture, album: \"\", artist: name)"),
    ("Player/MacPanels.swift", ".accessibilityElement(children: .combine) .coverAction(picture, album: \"\", "
     "artist: name)"),
    # Search's artist rows: their picture, named by the row's title
    ("Mac/Search/MacSearchPage.swift", "case .cover(let cover, let round): return round ? .artist(cover ?? \"\") : "
     ".navidrome(cover ?? \"\")"),
    ("Mac/Search/MacSearchPage.swift", "if case .cover(_, round: true) = row.picture { return row.title } "
     "return row.cells.artist"),
    ("Mac/Search/MacSearchPage.swift", ".coverClick(cover, album: row.title, artist: coverArtist)"),
    ("Mac/Search/MacSearchPage.swift", ".coverAction(cover, album: row.title, artist: coverArtist)"),
    # Similar Artists: the shared tile, outside its Button and its .disabled
    ("Artist/SimilarArtistsSection.swift", ".accessibilityAction { if !dimmed { open() } } "
     ".artistTileOpens(.artist(tile.coverArt ?? \"\"), artist: tile.name, side: side) }"),
]


def test_artist_pictures_open_too():
    # (U7a-3 - James, 3 Dec: "Yes, artists too") question 14's places, each its picture's click - the Mac's alone
    for name, site in ARTIST_SITES:
        assert site in code(APP / name), f"{name}: {site}"
    # Similar Artists' tile: after its Button's .disabled and its one element, so a dimmed tile's picture shown opens and
    # the tile reads as it did
    similar = body(code(APP / "Artist" / "SimilarArtistsSection.swift"), "struct SimilarArtistTile: View {")
    assert similar.index(".disabled(dimmed)") < similar.index(".accessibilityElement(children: .ignore)") \
        < similar.index(".artistTileOpens(")
    assert "Button(action: open)" in similar
    # MusicBrainz's artist draws the person mark - no picture, nothing to open, and nothing added
    mb = code(APP / "Search" / "MBArtistView.swift")
    assert "ArtistPicture(id: nil, side: Self.pictureSide, pixels: CoverSize.hero)" in mb
    assert ".artist(" not in mb and ".artistFolder(" not in mb
    # Artist Images…'s sheet: its pictures are choices - untouched (check 867 asks James)
    sheet = code(APP / "Artist" / "ArtistImagesSheet.swift")
    for word in ("coverClick", "opensFullSize", "coverAction", "artistTileOpens", "FullSize", "showCover"):
        assert word not in sheet, word


def test_an_artist_pages_picture_opens_the_one_drawn():
    # the folder's square when the page draws it (asked again by its count of writes), else Navidrome's - its click on
    # the picture whichever it is, named by the name the Mac's page gives; the phone's top unchanged
    hero = body(code(APP / "Artist" / "ArtistView.swift"), "struct ArtistHeroPicture: View {")
    assert "var name = " in hero
    assert ("let square = managing.square(navidrome: coverArt, written: { (path: String) -> Int in version(path) })"
            in hero)
    assert ("Group { if let square { ArtistFolderPicture(path: square, kind: \" \", square: true, round: true) "
            ".frame(width: side, height: side) .clipShape(Circle()) .accessibilityHidden(true) } else { "
            "ArtistPicture(id: coverArt, side: side, pixels: pixels) } } .opensFullSize(square.map { (path: String) -> "
            "CoverSource in .artistFolder(path: path, kind: \" \", version: version(path)) } ?? .artist(coverArt ?? \"\"), "
            "album: \"\", artist: name)") in hero
    assert ("private func version(_ path: String) -> Int { server.client.map { ArtistFolderVersions.shared.version($0, "
            "path: path) } ?? 0 }") in hero
    phone = code(APP / "Artist" / "ArtistView.swift")
    assert "ArtistHeroPicture(managing: managing, coverArt: model.coverArt, side: ArtistDrawn.phonePictureSide," in phone
    assert "name:" not in phone[phone.index("ArtistHeroPicture(managing: managing,"):][:200]
    # the square says what it shows, so only a picture drawn opens
    folder = body(code(APP / "Artist" / "ArtistToolsModel.swift"), "struct ArtistFolderPicture: View {")
    assert "let shown = image ?? (key.isEmpty ? nil : ArtistPictureCache.shared.cached(key))" in folder
    assert ".accessibilityHidden(true) .preference(key: ShownCover.self, value: shown) .task(id: key) {" in folder


def test_an_artists_picture_takes_the_click_on_its_circle():
    click = code(CLICK)
    # inside a row or standing alone: the circle, so the square's corners are the row's
    own = body(click, "struct FullSizeClick: ViewModifier {")
    assert ".contentShape(source.isArtist ? AnyShape(Circle()) : AnyShape(Rectangle()))" in own
    # a tile's: the circle at its top, as wide as the tile draws the picture, centred; its own VoiceOver button
    tile = body(click, "struct MacArtistTile: ViewModifier {")
    assert ".transformPreference(ShownCover.self) { (value: inout UIImage?) -> Void in value = nil }" in tile
    assert (".overlay(alignment: .top) { Color.clear .frame(width: side, height: side) .contentShape(Circle()) "
            ".onTapGesture { open() } .help(CoverViewerWords.help(for: source)) .allowsHitTesting(opens) "
            ".accessibilityElement(children: .ignore) "
            ".accessibilityLabel(CoverViewerWords.open(source, album: \"\", artist: artist)) "
            ".accessibilityAddTraits(.isButton) .accessibilityAction { open() } .accessibilityHidden(!opens) }") in tile
    assert "CoverOpening.open(showCover, source, album: \"\", artist: artist, shown: shown)" in tile
    # every tooltip and row action by its source: an artist's "See the picture full size", "Show Picture Full Screen"
    assert "CoverViewerWords.help)" not in click and "CoverViewerWords.help :" not in click
    assert "showFullScreen" not in click
    # (7 Dec) FullSizeClick's, MacLeadingCover's and MacArtistTile's - 4 before, MacTileCover's taken out with it
    assert click.count("CoverViewerWords.help(for: source)") == 3


# ----------------------------------------------------------------------------- (7 Dec) the Library's covers

#? the sidebar's Library group (Core's MacSidebar: the Library's own pages, All's three, Downloaded closing it), and
#? where each draws: the Library's root (LibraryView's pager - AlbumsScreen with LibraryTile and LibraryRow,
#? ArtistsScreen, SongsScreen with SongRow - or, on the Mac, its desk: MacAlbumsPage, MacArtistsPage), All's pushed
#? (MacLibrary.page) and Downloaded (MacSettings' .downloaded, MacDownloadedPage). Every file of ios/App/Library, and
#? the Mac's three. The Playlists group (MacPlaylistsPage, PlaylistsPage) is not the Library's, and is left as it is
LIBRARY_GROUP = sorted({p.relative_to(APP).as_posix() for p in (APP / "Library").rglob("*.swift")}
                       | {"Mac/Library/MacLibrary.swift", "Mac/Library/MacAlbumsPage.swift",
                          "Mac/Library/MacArtistsPage.swift", "Mac/Library/MacCoverPlay.swift",
                          "Mac/Settings/MacDownloadedPage.swift"})

#? every name a cover's click or its full-size action is given by - Platform's helpers and what stands behind them
COVER_CLICKS = ("coverClick(", "coverAction(", "leadingCoverClick(", "opensFullSize(", "rowOpensFullSize(",
                "artistTileOpens(", "tileCoverOpens(", "FullSizeAction", "FullSizeClick", "MacLeadingCover",
                "MacArtistTile", "MacTileCover", "CoverOpening", "showCover", "coverPresenter(")


def test_the_library_group_takes_no_cover_click():
    # (7 Dec - James: "also clicking on the album art in the library shouldn't pull it up big, that was a mistake";
    # "Library only") no page of the sidebar's Library group attaches a cover's click or its VoiceOver action Show Cover
    # Full Screen: a click on a cover or an artist's picture there is its tile's or its row's own - it selects (a
    # double-click opens, U6b) - and VoiceOver offers what a click does, no more
    for name in LIBRARY_GROUP:
        text = code(APP / name)
        for word in COVER_CLICKS:
            assert word not in text, f"{name}: {word}"
    # the group is where it was: its pages drawn from these files alone
    library = code(APP / "Mac" / "Library" / "MacLibrary.swift")
    assert ("case .albums(let scope): MacAlbumsPage(scope: scope) "
            "case .artists(let scope): MacArtistsPage(scope: scope) case .allSongs: SongsScreen()") in library
    desk = body(code(APP / "Mac" / "Library" / "MacArtistsPage.swift"), "struct MacLibraryDesk: View {")
    assert ("case .artists: MacArtistsPage(scope: scope) case .playlists: MacPlaylistsPage() "
            "default: MacAlbumsPage(") in desk
    assert "case .downloaded: MacDownloadedPage()" in code(APP / "Mac" / "Settings" / "MacSettings.swift")
    routes = code(APP / "Mac" / "Frame" / "MacRoutes.swift")
    for route in ("case .albums(let scope): MacLibrary.page(for: .albums(scope))",
                  "case .artists(let scope): MacLibrary.page(for: .artists(scope))",
                  "case .allSongs: MacLibrary.page(for: .allSongs)",
                  "case .downloaded: MacSettings.page(for: .downloaded)"):
        assert route in routes, route
    # LibraryTile and LibraryRow are drawn nowhere else: AlbumsScreen (the Library's root, the phone's page - on the Mac
    # Yours' Downloaded while deadwax can't be reached) and MacAlbumsPage's Grid; SongRow by SongsScreen alone
    drawn = {}
    for path in sorted(APP.rglob("*.swift")):
        text = code(path)
        for view in ("LibraryTile(album:", "LibraryRow(album:", "SongRow(song:"):
            # a name of its own: PlaylistSongRow, TopSongRow and DockSongRow are other rows
            if re.search(r"(?<![A-Za-z])" + re.escape(view), text):
                drawn.setdefault(view, set()).add(path.relative_to(APP).as_posix())
    assert drawn == {"LibraryTile(album:": {"Library/AlbumsScreen.swift", "Mac/Library/MacAlbumsPage.swift"},
                     "LibraryRow(album:": {"Library/AlbumsScreen.swift"},
                     "SongRow(song:": {"Library/SongsScreen.swift"}}, drawn
    # the lists' menus are their right-clicks alone now, no FullSizeAction concatenated
    assert "menu: { (album: IndexAlbum) -> AlbumRightClick in AlbumRightClick(route: AlbumRoute(album)) }" in code(
        APP / "Mac" / "Library" / "MacAlbumsPage.swift")
    assert "menu: { (artist: Artist) -> ArtistPinRightClick in ArtistPinRightClick(artist: artist) }" in code(
        APP / "Mac" / "Library" / "MacArtistsPage.swift")
    assert "menu: { (row: AlbumRow) -> AlbumRightClick in AlbumRightClick(route: route(row)) }" in code(
        APP / "Mac" / "Settings" / "MacDownloadedPage.swift")
    # the Artists Grid still draws the picture (moved from ARTIST_SITES), with no click of its own over it
    assert "ArtistPicture(id: artist.coverArt, side: CGFloat(MacFrame.tileMin), pixels: CoverSize.tile)" in code(
        APP / "Mac" / "Library" / "MacArtistsPage.swift")


#? (7 Dec) outside the Library group, as U7a left them: the album page's, the editor's, a Search row's, an artist page's
#? (their picture, their albums, Similar Artists, Top Songs), the side panel's Queue, Settings > Downloads
OUTSIDE = [
    ("Mac/Album/MacAlbumPage.swift", ".opensFullSize(.navidrome(model.coverArt ?? \"\"), album: model.name, "
     "artist: model.artist)"),
    ("Mac/Edit/MacEditHeader.swift", ".opensFullSize(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Edit/MacArtworkTab.swift", ".opensFullSize(.folder(path: album.path, mtime: album.artMtime), "
     "album: album.album.isEmpty ? album.path : album.album, artist: album.artist)"),
    ("Mac/Search/MacSearchPage.swift", ".coverClick(cover, album: row.title, artist: coverArtist)"),
    ("Mac/Search/MacSearchPage.swift", ".coverAction(cover, album: row.title, artist: coverArtist)"),
    ("Mac/Artist/MacArtistPage.swift", ".coverClick(Self.coverSource(row), album: ArtistPageFacts.title(row), "
     "artist: desk.model.name)"),
    ("Artist/SimilarArtistsSection.swift", ".artistTileOpens(.artist(tile.coverArt ?? \"\"), artist: tile.name, "
     "side: side)"),
    ("Artist/TopSongsSection.swift", ".leadingCoverClick(cover, album: album.name ?? \"\", "
     "artist: album.artist ?? \"\", side: LibraryLook.rowCover)"),
    ("Player/MacPanels.swift", "content.leadingCoverClick(source, album: album, artist: artist, "
     "side: DockQueueRow<EmptyView>.coverSide(rowSize), inset: DockLook.rowSide)"),
    ("Downloads/DownloadsScreen.swift", ".coverClick(.navidrome(album?.coverArt ?? \"\"), album: album?.name ?? \"\", "
     "artist: album?.artist ?? \"\")"),
]


def test_outside_the_library_covers_still_open():
    # (7 Dec - James: "Library only") everywhere outside the Library group keeps U7a's click: the album page, the
    # editor, a Search row and the rest, each through Platform's Mac helper - still the Mac's one modifier each
    # (test_every_helper_is_the_macs_alone), the phone's the view itself
    for name, site in OUTSIDE:
        assert name not in LIBRARY_GROUP, name
        assert site in code(APP / name), f"{name}: {site}"
    mac, _ = halves()
    for helper in ("func opensFullSize(", "func coverClick(", "func coverAction(", "func leadingCoverClick(",
                   "func artistTileOpens("):
        assert helper in mac, helper
    assert "func tileCoverOpens(" not in mac


def test_rows_and_their_lists_are_untouched():
    # a row's cover takes its own click: nothing in the list's selection or its double-click (check 848 asks)
    for path in (APP / "Mac" / "Components" / "MacColumnList.swift",):
        text = code(path)
        for word in ("ShownCover", "showCover", "coverClick", "FullSize"):
            assert word not in text, f"{path.name}: {word}"


def test_the_editor_leaves_fullcoverview_on_the_mac():
    # the Mac's editor: the one viewer, never FullCoverView - the phone's editor keeps it
    for path in (APP / "Mac").rglob("*.swift"):
        text = code(path)
        assert "FullCoverView" not in text and "FullCover(" not in text, path.name
    for name in ("Edit/TagsPages.swift", "Edit/ArtworkLyricsPages.swift"):
        assert "FullCoverView(cover: cover)" in code(APP / name), name
    compare = body(code(APP / "Edit" / "ReleasePage.swift"), "struct CompareCoversView: View {")
    # Compare covers: the Mac's branch first, the phone's buttons after it, as they were
    assert compare.index("} else if Platform.mac {") < compare.index("full = FullCover(source: .folder(")
    assert compare.index("if let incoming, let release, Platform.mac {") < compare.index("full = FullCover(source: .release(")
    assert "FullCoverView(cover: cover)" in compare


# ----------------------------------------------------------------------------- the viewer, any picture

def test_the_viewer_takes_any_picture_by_its_source():
    viewer = code(VIEWER)
    cover = body(viewer, "struct ViewedCover: Identifiable, Equatable {")
    assert "let source: CoverSource" in cover and "let drawn: UIImage?" in cover
    # Now Playing's and the player bar's: unchanged, by Navidrome's id and nothing drawn handed on
    assert "self.init(source: .navidrome(coverID), album: album, artist: artist, drawn: nil)" in cover
    drawn = body(viewer, "private func drawnCover() -> UIImage? {")
    assert "guard cover.navidrome, let client = server.client else { return cover.drawn }" in drawn
    assert "return Self.drawn(client: client, coverID: cover.coverID) ?? cover.drawn" in drawn
    load = body(viewer, "private func load() async {")
    assert "if drawn == nil, cover.navidrome, let kept = KeptCovers.shared.url(for: cover.coverID) {" in load
    assert "let key = FullCovers.key(client, cover.source)" in load
    assert ("if cover.navidrome { bytes = try? await client.fullCover(coverID: cover.coverID) } else { "
            "let picture = try? await client.fullPicture(cover.source) bytes = picture?.bytes front = picture?.front }") in load
    # (U7a-1b) every picture but the Archive's is a file whole, kept and shown as before
    assert ("guard let front else { FullCovers.shared.keep(bytes, for: key) await show(bytes, as: .file) return }") in load
    show = body(viewer, "private func show(_ bytes: Data, as shown: CoverShown) async {")
    assert "full = decoded filePixels = FullCovers.pixels(bytes) fileShown = shown" in show
    # the file's own pixels, from its header, turned as its orientation says
    pixels = body(viewer, "nonisolated static func pixels(_ bytes: Data) -> CGSize? {")
    assert "kCGImagePropertyPixelWidth" in pixels and "kCGImagePropertyOrientation" in pixels
    assert ">= 5" in pixels


def test_the_archives_original_goes_over_its_1200():
    # (U7a-1b - deadwax 2.1.72's size=full; notes/ios.md "U7a-1b: the Archive's original") the 1200 at once, standing in,
    # the size line said at once; then the original - only when the 1200 may be it made smaller, one ask, of the front
    # that answered - put over it as it lands and kept as the last one opened; anything else leaves the 1200
    viewer = code(VIEWER)
    load = body(viewer, "private func load() async {")
    stand_in = load.index("await show(bytes, as: .standIn) asked = true")
    rule = load.index("CoverZoom.asksOriginal(standInLongSide: Int(max(pixels.width, pixels.height))) else { return }")
    ask = load.index("let ask = Task { try? await client.archiveOriginal(front) } originalAsk = ask")
    waited = load.index("let original = await withTaskCancellationHandler { await ask.value } onCancel: { ask.cancel() }")
    over = load.index("guard !Task.isCancelled, !closing, let original else { return } "
                      "FullCovers.shared.keep(original, for: key) await show(original, as: .file)")
    assert stand_in < rule < ask < waited < over
    # one ask: no loop around it, and nothing else asks the original
    assert load.count("archiveOriginal(") == 1 and viewer.count("archiveOriginal(") == 1
    assert "while " not in load and "for " not in load[stand_in:]
    # the 1200 itself is never kept as the full size: only a file whole, or the original
    assert load.count("FullCovers.shared.keep(") == 2
    # called off as the viewer closes - before its fade - and with the view (its task cancelled)
    close = body(viewer, "private func close() {")
    assert close.index("closing = true") < close.index("originalAsk?.cancel()") < close.index("withAnimation(Self.fade)")
    assert "@State private var originalAsk: Task<Data?, Never>?" in viewer
    assert ".task { await load() }" in viewer
    # one viewer per cover: another cover is another view, its asks called off with the one before
    assert ("CoverViewer(cover: cover) { CoverViewing.put(nil, into: viewing) } .id(cover.id) .macSheet()") in viewer
    # Core's: the stand-in quick on the transport's own wait, the original waited for, capped, never kept on disk
    client = code(CORE / "DeadwaxClient.swift")
    assert "covers.map { archiveCoverRequest($0, size: CoverZoom.archiveStandIn) }" in client
    original = body(client, "public func archiveOriginalRequest(_ cover: ArchiveCoverID) -> HTTPRequest {")
    assert "built.timeout = CoverZoom.archiveOriginalWait" in original
    assert "built.mostBytes = CoverZoom.fullMostBytes" in original


def test_the_size_line_is_on_the_black():
    viewer = code(VIEWER)
    line = body(viewer, "private var sizeLine: String? {")
    # nothing while the full size is asked - (23 Dec) on the phone as on the Mac
    assert "guard asked else { return nil }" in line and "Platform.mac" not in line
    # (U7a-1b) the file's by what it is (a file whole, or the Archive's 1200 standing in); the cover drawn always a preview
    assert "preview: CoverZoom.preview(fileShown, width: width, height: height)" in line
    assert "preview: CoverZoom.preview(.drawn, width: width, height: height)" in line
    assert "CoverViewerWords.size(width: width, height: height," in line
    # under the ✕'s opacity, at the bottom, taking no click, in tokens - (23 Dec) one view, the editor's viewer's too
    assert "let line = sizeLine ZStack {" in viewer
    assert "if let line { CoverSizeLine(words: line) .opacity(shown ? ground : 0) }" in viewer
    drawn = body(viewer, "struct CoverSizeLine: View {")
    for step in (".font(Typeface.Look.text(.field))", ".foregroundStyle(DWPalette.t2)",
                 ".padding(.bottom, CGFloat(CoverZoom.sizeLineBelow))",
                 ".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)", ".allowsHitTesting(false)"):
        assert step in drawn, step
    core = (CORE / "CoverViewer.swift").read_text(encoding="utf-8")
    assert "public static let sizeLineBelow: Double = 16" in core
