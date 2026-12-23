"""
A cover's size in pixels, said by the iPhone app (23 Dec - notes/ios.md "The covers' pixels"; James: "the iOS app never
shows me the resolution of the cover art, even when I edit the album"): in the cover viewer and the editor's own full
screen, under the cover in Edit Album's Artwork, and under each of Compare covers' two with the larger marked.

Read from the Swift source, as the other ios tests read theirs. What each says is Core's - the size line, VoiceOver's
value, which is Larger, the size a save writes - held by CoverViewerTests.swift and, where the web has the rule, replayed
from it by EditVectorTests.swift. Nothing here was seen on a phone: docs/ios.md's checks from 1362 ask James.
"""

import re
from pathlib import Path

from ios_swift import code_only

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
VIEWER = APP / "Player" / "CoverViewer.swift"
ZOOM = APP / "Player" / "CoverZoomView.swift"
RELEASE = APP / "Edit" / "ReleasePage.swift"
ARTWORK = APP / "Edit" / "ArtworkLyricsPages.swift"
SCAN = APP / "Edit" / "LibraryScanModel.swift"
MAC_ARTWORK = APP / "Mac" / "Edit" / "MacArtworkTab.swift"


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


def test_the_viewer_says_the_size_on_both_devices_and_voiceover_hears_it_on_the_cover():
    viewer = body(code(VIEWER), "struct CoverViewer: View {")
    # one line for both devices: nothing of it asks which device this is
    assert "Platform.mac" not in body(viewer, "private var sizeLine: String? {")
    # nothing while the file is asked: `asked` is set as load() ends, whichever way it ends
    assert "guard asked else { return nil }" in viewer and "defer { asked = true }" in body(viewer, "private func load() async {")
    # the same words to the cover, whose value they are after its zoom - and no stop of their own
    assert "size: line, source: cover.source, onDrag: held, onClose: close)" in viewer
    line = body(code(VIEWER), "struct CoverSizeLine: View {")
    assert ".accessibilityHidden(true)" in line
    # held at the size the ✕ is, and wherever it is drawn inside the safe area, clear of the home indicator
    assert ".dynamicTypeSize(...DynamicTypeSize.accessibility1)" in line and "ignoresSafeArea" not in line
    assert ("CoverCloseButton(action: close) .dynamicTypeSize(...DynamicTypeSize.accessibility1)") in viewer
    assert "CoverViewerWords.value(zoom: Double(zoomScale), size: sizeLine)" in body(
        code(ZOOM), "final class CoverScrollView: UIScrollView {")


def test_the_editors_full_screen_reads_a_file_as_the_viewer_does_and_says_its_size():
    full = body(code(RELEASE), "struct FullCoverView: View {")
    # a folder's cover, a picture inside a track and CD art: the viewer's own ask, no further than 30 MB, decoded no
    # larger than its 4096 - never a file read and decoded whole, however large it is
    show = body(full, "private func show(_ source: CoverSource, client: DeadwaxClient) async -> Bool {")
    assert "client.fullPicture(source)" in show and "FullCovers.decode(bytes)" in show
    for whole in ("UIImage(data:", "libraryArt(", "libraryDiscArt(", "trackPicture(", "byPreparing"):
        assert whole not in full, whole
    for source in (".folder(path: path, mtime: mtime)", ".picture(path: path, file: file, index: index)",
                   ".discArt(path: path, file: file)"):
        assert f"show({source}, client: client)" in full, source
    core = code_only((CORE / "DeadwaxClient.swift").read_text(encoding="utf-8"))
    assert "mostBytes = CoverZoom.fullMostBytes" in core
    # the size: the file's own, from the bytes the picture came of - the line set only once both are there
    assert "image = decoded if let pixels = CoverPixels(file: bytes) { line = CoverViewerWords.size(pixels, shown: .file) }" in show
    # the pressing's: the Archive's 1200 as it came, a preview by the viewer's rule
    assert ("if let front, let pixels = CoverPixels(whole: front) { line = CoverViewerWords.size(pixels, shown: .standIn) }"
            in full)
    # a folder's cover whose file wasn't read: the one its page drew, and no size - that isn't the file's
    fallen = body(full, "case .folder(let path, let mtime): if await show(.folder(path: path, mtime: mtime), client: client) {")
    after = full[full.index(fallen) + len(fallen):]
    after = after[:after.index("case .release(")]
    assert "image = FolderCoverCache.shared.drawn(client: client, path: path, mtime: mtime) failed = image == nil" in after
    assert "line" not in after
    # drawn and heard as the viewer's
    assert "if let line { CoverSizeLine(words: line) }" in full
    assert ".accessibilityLabel(label) .accessibilityValue(line ?? \"\")" in full


def test_a_folders_cover_and_its_size_are_one_ask():
    scan = code(SCAN)
    cache = body(scan, "final class FolderCoverCache {")
    # one place in the app asks for a folder's cover to draw, and the size is read from those bytes, header alone
    assert cache.count("client.libraryArt(path: path)") == 1 and cache.count("CoverPixels(file: data)") == 1
    assert "return Kept(image: await raw.byPreparingThumbnail(ofSize: size) ?? raw, file: file)" in cache
    assert "byPreparingForDisplay" not in cache
    # both answers from the one kept - or the one on its way, joined
    assert "await kept(client: client, path: path, mtime: mtime, pixels: pixels)?.image" in cache
    assert "await kept(client: client, path: path, mtime: mtime, pixels: pixels)?.file" in cache
    kept = body(cache, "private func kept(")
    assert kept.index("if let held =") < kept.index("if let asking = loading[key]") < kept.index("client.libraryArt(")
    # a page's size is let go before a new one is asked for, and never set by an ask the page has moved on from
    reads = body(scan, "private struct FolderCoverFile: ViewModifier {")
    assert "FolderCoverCache.key($0, path: album.path, mtime: album.artMtime, pixels: pixels)" in reads
    assert "file = nil guard !album.art.isEmpty, let client = server.client else { return }" in reads
    assert "guard !Task.isCancelled else { return } file = got" in reads
    # the size of a file is the size it is seen at: its header's, turned the way it says (OwnPicturePreparingTests)
    whole = body(code(VIEWER), "init?(file bytes: Data) {")
    assert "OwnPicture.pixelSize(bytes)" in whole


def test_artwork_says_the_covers_pixels_on_both_devices():
    # each asks at the size it draws the cover at, so the two are one ask
    for path, view, font in ((ARTWORK, "struct ArtworkPage: View {", "Typeface.Phone.mono(.extraSmall)"),
                             (MAC_ARTWORK, "struct MacArtworkTab: View {", "Typeface.Mac.mono(.label)")):
        page = body(code(path), view)
        drawn = re.search(r"FolderCover\(path: album\.path, mtime: album\.artMtime, hasArt: true, pixels: (\d+)\)", page)
        asked = re.search(r"\.folderCoverFile\(album, pixels: (\d+), into: \$coverFile\)", page)
        assert drawn and asked and drawn.group(1) == asked.group(1), path.name
        # its line kept while nothing is known; VoiceOver's value of the cover, not a stop of its own
        words = page[page.index("Text(coverFile?.words ?? \""):]
        words = words[:words.index(".accessibilityHidden(true)") + len(".accessibilityHidden(true)")]
        assert f".font({font}) .foregroundStyle(DWPalette.t3)" in words, path.name
        assert page.count(".accessibilityValue(coverFile?.words ?? \"\")") == 1, path.name
    # the phone's wraps under its cover at the largest text, never cut
    phone = body(code(ARTWORK), "struct ArtworkPage: View {")
    words = phone[phone.index("Text(coverFile?.words ?? \""):phone.index(".folderCoverFile(album")]
    assert ".fixedSize(horizontal: false, vertical: true)" in words
    assert ".frame(width: Self.side, alignment: .leading)" in words


def test_compare_covers_and_its_full_screen_are_one_kept_picture():
    # the pressing's front asked of the one cache by the same release at the same size, whose key is those two and the
    # server - so opening it full screen asks nothing while the cache holds it
    release = code(RELEASE)
    page = body(release, "struct CompareCoversView: View {")
    full = body(release, "struct FullCoverView: View {")
    asked = r"CoverCache\.shared\.loadArchive\(client: client, cover: ArchiveCoverID\(\.release, (\w+)\), size: ArchiveCoverSize\.hero\)"
    assert re.findall(asked, page) == ["release"] and re.findall(asked, full) == ["mbid"]
    assert "full = FullCover(source: .release(release))" in page and "case .release(let mbid):" in full
    assert release.count("loadArchive(") == 2
    cache = body(code(APP / "Shared" / "CoverImage.swift"), "final class CoverCache {")
    assert "load(client: client, id: Self.archiveId(cover), size: size, againAfter: Self.againAfter, archive: cover)" in cache
    assert "let key = Self.key(client, id, size) if let image = images.object(forKey: key as NSString) { return image }" in cache
    # and the size this page had of its own is gone
    for path in [*APP.rglob("*.swift"), CORE / "Routes.swift"]:
        text = code(path)
        assert "ArchiveCoverSize.compare" not in text, path.name
    assert "let compare" not in body(code(CORE / "Routes.swift"), "public enum ArchiveCoverSize {")


def test_compare_covers_says_both_sizes_and_marks_the_larger():
    compare = body(code(RELEASE), "struct CompareCoversView: View {")
    sizes = body(compare, "private var coverSizes: (current: String?, pressing: String?, larger: CoverCompare.Side?) {")
    # the folder's file's own, asked at the size its cover is drawn at; none for a folder with no cover
    assert "let current = album.art.isEmpty ? nil : currentFile" in sizes
    assert ".folderCoverFile(album, pixels: 600, into: $currentFile)" in compare
    # the pressing's as it came, a preview by the viewer's rule for the Archive's 1200
    assert "let preview = CoverZoom.preview(.standIn, width: pressing.width, height: pressing.height)" in sizes
    assert "CoverViewerWords.size(pressing, shown: .standIn)" in sizes
    assert "CoverCompare.larger(current: current, pressing: pressing, preview: preview)" in sizes
    # each on its own side, and VoiceOver's value of its cover on both devices' branches
    assert "size: sizes.current, larger: sizes.larger == .current) {" in compare
    assert "size: sizes.pressing, larger: sizes.larger == .pressing) {" in compare
    for side in ("current", "pressing"):
        value = f".accessibilityValue(CoverCompare.value(size: sizes.{side}, larger: sizes.larger == .{side}))"
        assert compare.count(value) == 2, side
    side = body(compare, "private func side<Content: View>(")
    under = side[side.index("content() if let size {"):]
    assert under.count(".accessibilityHidden(true)") == 2
    assert "if larger { DWChip(words: CoverCompare.larger, tone: .good)" in under
    # what a save writes, under the line that says what it does
    assert compare.index("RetagWords.coverOnlyHint(") < compare.index("RetagWords.coverSavedAt(retag.currentPlan)")
