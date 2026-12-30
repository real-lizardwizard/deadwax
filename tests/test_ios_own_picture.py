"""
(P3a - notes/ios.md "A cover from a picture of your own (P3a)") The iPhone and Mac apps' Edit album > Artwork: a picture
of your own as the album's cover, sent to deadwax 2.1.81's POST /library/art/upload. Core's rules and words are
OwnPictureTests' (Swift); this holds, from the source, what they can't:

  - 2.1.81's answers, as the route really sends them, are the fixture the app's words are tested on
    (Fixtures/edit/own-picture-answers.json - DEADWAX_OWN_PICTURE_WRITE=1 writes it again);
  - no location leaves the device: the one send takes a Ready's bytes, and a Ready is made only by Core's prepare, once
    `sendable` has read the very bytes it holds;
  - the send is a write as a Get is: off beside any other, holding every other off, held in the background, the folder
    read again and the page beneath told after it, a refusal said in the question, one that may have gone ahead said
    as maybe finished;
  - where a picture comes from: the phone's menu (Photo Library, Choose File…), the Mac's Open panel and its drop;
  - (the fix round) the app's limits are 2.1.81's own, and what the question draws: a slice's page (P3A_PAGES), the
    Mac's type through the look's roles, each cover's corner in its own chain.
"""

import json
import os
import re
import shutil

from fastapi import FastAPI
from fastapi.testclient import TestClient

from src.config import Config
from tests.test_cover_replace import album
from tests.test_cover_upload import JPEG, send
from tests.test_ios_edit import APP, EDIT, MODEL, block, code

CORE = APP.parent / "DeadwaxKit" / "Sources" / "DeadwaxCore"

FIXTURE = CORE.parent.parent / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "edit" / "own-picture-answers.json"
SHEET = EDIT / "OwnPictureSheet.swift"
ART = EDIT / "ArtworkLyricsPages.swift"
MAC_ART = APP / "Mac" / "Edit" / "MacArtworkTab.swift"
PREPARING = CORE / "OwnPicturePreparing.swift"

#? each answer the app reads, by the folder it was sent into: the covers there, and whether it asked to replace them
CASES = {
    "none": ((), False),
    "removed": (("folder.jpg",), True),
    "over": (("cover.jpg",), True),
    "left": (("scan001.jpg",), True),
    "shown first": (("cover.gif", "cover.jpeg"), True),
}


def body(text: str, name: str) -> str:
    return block(text, text.index("{", text.index(name)))


def test_the_answers_the_app_says_are_2_1_81s_own(monkeypatch, tmp_path):
    from src.routes import library

    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path))
    monkeypatch.setattr(Config, "NAVIDROME_URL", None)
    monkeypatch.setattr("src.store_index._ALBUM_LOCKS", {})
    app = FastAPI()
    app.include_router(library.router, prefix="/deadwax/library")
    routes = TestClient(app)
    answers = {}
    for name, (covers, replace) in CASES.items():
        directory = album(tmp_path, *covers)
        answer = send(routes, JPEG, **({"replace": "true"} if replace else {}))
        assert answer.status_code == 200, name
        answers[name] = answer.json()
        shutil.rmtree(directory.parent)
    # the one the app says something new for (App Design, P3a): a replace that removed nothing, said nothing
    assert answers["left"] == {"written": "cover.jpg", "replaced": "scan001.jpg", "removed": None, "problems": []}
    kept = {"source": "tests/test_ios_own_picture.py: POST /library/art/upload's answers (2.1.81), each a JPEG sent "
                      "into a folder holding the covers it names", "answers": answers}
    if os.environ.get("DEADWAX_OWN_PICTURE_WRITE"):
        FIXTURE.write_text(json.dumps(kept, indent=2) + "\n", encoding="utf-8")
    assert json.loads(FIXTURE.read_text(encoding="utf-8")) == kept


def test_no_location_leaves_the_device():
    sends = {path.name: code(path).count("uploadCover(") for path in APP.rglob("*.swift") if "uploadCover(" in code(path)}
    assert sends == {"EditAlbumModel.swift": 1}
    send_ = body(code(MODEL), "func sendPicture()")
    assert "client.uploadCover(path: asked.path, picture: asked.ready.bytes, kind: asked.ready.kind," in send_
    # a Ready only from prepare, once `sendable` has passed the bytes it holds - and no init anyone else can call
    made = {path.name for path in CORE.parent.rglob("*.swift") if re.search(r"\bReady\(", code(path))}
    assert made == {"OwnPicturePreparing.swift"}
    preparing = code(PREPARING)
    # (P3b) a playlist's limit: the bytes as they are, or one drawn again smaller - each passed by `sendable` first
    assert "switch sendable(bytes, within: limit) {" in preparing
    assert "case .send(let kind) = sendable(made, within: limit) {\n            return .ready(Ready(bytes: made, kind: kind, " \
        "width: small.width, height: small.height, smaller: true))" in preparing
    assert "case .send(let kind): return .ready(Ready(bytes: bytes, kind: kind, width: size.width, height: size.height))" \
        in preparing
    assert "public init" not in body(preparing, "public struct Ready")
    # a strip that fails or leaves a place behind falls to the redraw - never to the bytes as chosen, which `sendable`
    # would then refuse: a picture the walk thinks located ends drawn again and sent, not refused
    assert "var bytes = how == .asIs ? input : nil" in preparing
    assert "if how == .strip, let made = stripped(source), !facts(made).location { bytes = made }" in preparing
    assert "guard let bytes = bytes ?? drawn(source, from: kind(of: input)), let size = pixelSize(bytes) else {" in preparing
    assert "kCGImageMetadataShouldExcludeGPS: true, kCGImageMetadataShouldExcludeXMP: true" in preparing


def test_core_builds_without_imageio():
    # ios.yml's ubuntu job is the first compiler with no ImageIO: the pure half takes Foundation alone, and ImageIO's half
    # is wholly inside its condition (tests/test_ios_mac.py allows that condition in that file alone)
    pure = (CORE / "OwnPicture.swift").read_text(encoding="utf-8")
    assert re.findall(r"^import (\w+)", pure, re.M) == ["Foundation"] and "#if" not in pure
    preparing = PREPARING.read_text(encoding="utf-8").strip().splitlines()
    assert preparing[0] == "#if canImport(ImageIO)" and preparing[-1] == "#endif"
    assert sum(line.startswith("#") for line in preparing) == 2


def test_the_send_is_a_write_as_a_get_is():
    model = code(MODEL)
    assert "var getting: Bool { sendingPicture || runs.values.contains { $0.state == .working } }" in model
    assert "var canChoosePicture: Bool { canGet && !preparingPicture }" in model
    send_ = body(model, "func sendPicture()")
    assert send_.lstrip().startswith("guard let asked = ownPicture, !pictureOff, canGet, let client, "
                                     "let before = album else { return }\n        guard before.path == asked.path else "
                                     "{ return elsewhere() }")
    # (the review's) a picture for a folder no longer shown - the folder moved while it was made ready, or the album
    # stepped while it was asked about - is put down and said, never left as a Replace that does nothing
    choose = body(model, "func choose(failed: String")
    assert "preparingPicture = false\n            guard self.album?.path == path else { return elsewhere() }" in choose
    away = body(model, "private func elsewhere()")
    assert away.index("putPictureDown()") < away.index("pictureLine = (shown, OwnPicture.Words.elsewhere)")
    assert 'BackgroundHold(named: "Edit album: \\(OwnPicture.Words.replace)")' in send_ and "defer { hold.end() }" in send_
    assert send_.index("retag?.folderChanged()") < send_.index("guard samePerson else { return }") \
        < send_.index("await lookUp()\n        wrote(before: before)")
    assert "if outcome == .unanswered { unansweredGet = .cover }" in send_
    assert "if readAgain { await lookUp() }" in send_ and "readAgain = OwnPicture.readsAgain(error)" in send_
    assert "pictureRefused = said" in send_
    # (Q28) refused, Replace is off - but after one never sent, which can go again, its words gone as it does
    assert "var pictureOff: Bool { pictureRefused != nil && !pictureUnsent }" in model
    assert send_.count("pictureUnsent = RequestOverlays.neverMade(error)") == model.count("pictureUnsent = ") - 1 == 1
    assert "pictureRefused = nil\n        sendingPicture = true" in send_
    put = body(model, "func putPictureDown()")
    assert "guard !sendingPicture else { return }" in put
    sheet = code(SHEET)
    assert ".interactiveDismissDisabled(sending)" in sheet and ".escapeCloses(!sending)" in sheet
    assert ".disabled(sending || model.pictureOff || !model.canGet)" in sheet


def test_a_picture_comes_from_the_phones_menu_the_open_panel_or_the_macs_drop():
    sheet = code(SHEET)
    assert ".photosPicker(isPresented: $photos, selection: $item, matching: .images, preferredItemEncoding: .current)" \
        in sheet
    assert ".fileImporter(isPresented: $files, allowedContentTypes: [.image], allowsMultipleSelection: false)" in sheet
    assert "url.startAccessingSecurityScopedResource()" in sheet
    phone = code(ART)
    menu = body(phone, "private var choosePicture: some View")
    assert "Button(OwnPicture.Words.photoLibrary.titled) { photos = true }" in menu
    assert "Button(OwnPicture.Words.chooseFile.titled) { files = true }" in menu
    assert ".disabled(!model.canChoosePicture)" in menu
    assert ".choosesOwnPicture(model, photos: $photos, files: $files)" in phone
    mac = code(MAC_ART)
    assert ".choosesOwnPicture(model, photos: .constant(false), files: $files)" in mac
    assert re.search(r"cover\s*\.pictureDrop\(over: \$over\) \{ \(data: Data\) -> Bool in\s*"
                     r"model\.choose\(failed: OwnPicture\.Words\.unreadable\) \{ data \}", mac)
    # lit only when the drop would be taken (the review's): not while a picture is made ready or a Get runs
    assert "private var lit: Bool { over && model.canChoosePicture }" in mac
    assert mac.count("strokeBorder(lit ? DWPalette.acc : MacPalette.coverEdge, lineWidth: 1)") == 2
    # paste left out (notes/ios.md): it needs the keyboard's focus, which the folder list beside it holds
    assert "paste" not in mac.lower() and "Or drop a picture on the cover. JPEG or PNG." in code(CORE / "OwnPicture.swift")


def test_the_apps_limits_are_the_servers():
    # (the review's) the most the app sends, and its words for too large and not a picture, are 2.1.81's own: a limit
    # changed on one side alone would refuse what the other takes, or send what it refuses
    from src import retag
    from src.routes import library

    pure = code(CORE / "OwnPicture.swift")
    assert "public static let mostBytes = 25 * 1024 * 1024" in pure
    assert library.COVER_UPLOAD_MAX_BYTES == 25 * 1024 * 1024

    def said(words: str) -> str:
        return words[0].upper() + words[1:] + "."

    megabytes = library.COVER_UPLOAD_MAX_BYTES // (1024 * 1024)
    too_large = said(library.COVER_UPLOAD_TOO_LARGE.format(megabytes=megabytes))
    assert re.search(r'static let tooLarge = "(.*)"$', pure, re.M).group(1) \
        == too_large.replace(str(megabytes), "\\(mostBytes / (1024 * 1024))")
    assert f'public static let notAPicture = "{said(retag.NOT_A_PICTURE)}"' in pure


def test_the_question_is_drawn_in_the_look_on_both_devices():
    # (P3a's fix round, App Design's (a)) a slice's page (test_ios_phone_look.py's P3A_PAGES), both devices': the
    # phone's type, the Mac's through the look's roles - a file both draw names no Mac type (test_ios_mac_reach.py) -
    # its title 13 semibold as SheetLook's, the Mac's sheets' one title; the look's buttons and the panel's ground
    sheet = re.sub(r"\s+", " ", code(SHEET))
    question = sheet[sheet.index("private struct OwnPictureQuestion: View {"):]
    fonts = re.findall(r"\.font\((Platform\.mac \? [^:]+ : Typeface\.[\w.]+\([^)]*\)|Platform\.mac \? [^:]+ : "
                       r"Typeface\.\w+)\)", question)
    assert fonts == ["Platform.mac ? Typeface.Look.text(.field).weight(.semibold) : Typeface.headline",
                     "Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.small)",
                     "Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.extraSmall)",
                     "Platform.mac ? Typeface.Look.mono(.chip) : Typeface.Phone.mono(.extraSmall)"], fonts
    assert "Typeface.Mac" not in sheet and question.count(".font(") == 4
    assert question.count(".buttonStyle(DWButtonStyle(") == 2
    assert ".buttonStyle(DWButtonStyle(kind: .pri, size: .large, fills: true))" in question
    assert ".presentationBackground(DWPalette.panel)" in question
    # each cover its own corner, in its own chain: the cover now's FolderCover, your picture's frame (COVER_FRAMES)
    assert question.count(".frame(width: Self.side, height: Self.side).clipShape(DWCorners.coverShape)") == 2
    assert ("FolderCover(path: asked.path, mtime: model.album?.artMtime ?? 0, hasArt: true, pixels: 360) "
            ".frame(width: Self.side, height: Self.side).clipShape(DWCorners.coverShape)") in question
    column = question[question.index("private func column("):]
    assert "clipShape" not in column and "picture() .accessibilityHidden(true)" in column
