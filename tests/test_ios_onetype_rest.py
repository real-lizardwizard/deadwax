"""
One typeface, the rest of the fact lists (2 Dec - notes/ios.md "One typeface, the rest (2 Dec)"; App Design's
deadwax-plans/onetype-rest-build.md; mac-redesign.md "Decided 1 Dec: a fact row has one typeface (both apps)", with "The
rest of the fact lists, 2 Dec" and "Kept in the readout face"). James, 1 Dec: "why is the body text two different
fonts?" - "Yes, one typeface". Info sorted did Info, Album info and the Mac album page's Properties; this holds the rest,
on both apps, as the code draws them (Core's own rule for a track's tags is OneTypeRestTests'):

  - moved to the words' face, at the row's value size: Settings' About (Version and App, and the root's About row),
    this device's Downloads and Free space (the phone's Downloads row, the Mac's This Mac box), Delete's Tracks (and
    the Mac's Delete well's count and lead, at the well's size), and a track's numbers, codes and ids in the Tags
    inspector (the Mac's, and the phone's track page, which reads the same Core field);
  - kept in the readout face (App Design's "Ruled 2 Dec, from the build of the rest"): a folder or file path and a
    file's name (`path`) - the server's address in Settings and on the sign-in screen, Delete's Folder, the other
    files' names under Delete on both apps, the file's name in the Tags inspector - and the EQ's preamp, a number
    standing alone that ticks as a band is dragged (`ticks`);
  - every face choice says why: `path` or `ticks`, never a bare `mono: true` or SettingsGo's old `readout:`.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
PHONE_CARD = APP / "Phone" / "PhoneCard.swift"
YOU = APP / "You" / "YouView.swift"
DOWNLOADS_ROW = APP / "You" / "DownloadsRow.swift"
THIS_PHONE = APP / "You" / "ThisPhoneSection.swift"
SIGN_IN = APP / "Root" / "SignInView.swift"
MAC_SIGN_IN = APP / "Mac" / "Settings" / "MacSignIn.swift"
MAC_SETTINGS = APP / "Mac" / "Settings" / "MacSettingsRoot.swift"
DELETE = APP / "Edit" / "DeletePage.swift"
MAC_DELETE = APP / "Mac" / "Edit" / "MacDeleteTab.swift"
TAGS = APP / "Edit" / "TagsPages.swift"
MAC_TAGS = APP / "Mac" / "Edit" / "MacTagsTab.swift"
EQ = APP / "EQ" / "EQScreen.swift"
PANELS = APP / "Player" / "MacPanels.swift"
INSPECTOR = CORE / "TrackInspector.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_onetype_rest_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def code(path: Path) -> str:
    """The source with its comments blanked, its literals kept."""
    return reader.views(path.read_text(encoding="utf-8"))[0]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def member(text: str, declaration: str) -> str:
    """A declaration and its body, from `declaration` to its closing brace."""
    start = text.index(declaration)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError("unbalanced braces")


def calls(path: Path, name: str) -> list[dict[str | None, str]]:
    """Each call of `name(` in the file: its arguments by label (an unlabelled one under None)."""
    text = path.read_text(encoding="utf-8")
    source, bare = reader.views(text)
    found = []
    for match in re.finditer(rf"(?<![\w.]){re.escape(name)}\(", bare):
        found.append(dict(reader.arguments(source, bare, match.end() - 1)))
    return found


def call(path: Path, name: str, **wanted: str) -> dict[str | None, str]:
    """The one call of `name(` whose arguments include `wanted`, each as written."""
    hits = [args for args in calls(path, name) if all(args.get(key) == value for key, value in wanted.items())]
    assert len(hits) == 1, (path.name, name, wanted, len(hits))
    return hits[0]


#? the labels that choose a fact's face: `path` and `ticks` say why; `mono` and `readout` only said which
FACE = {"path", "ticks", "mono", "readout"}


def face(args: dict[str | None, str]) -> dict[str, str]:
    return {key: value for key, value in args.items() if key in FACE}


# ----------------------------------------------------------------------------- the components

def test_each_fact_component_chooses_its_face_by_why():
    #? the phone's fact row: the words' face at the row's 16 (the HStack's), the readout face (13) for a path or a
    #? number that ticks - an if/else, as App/Phone's `.font(` arguments must be the type layer's own (test_ios_phone_look)
    kv = flat(member(code(PHONE_CARD), "struct PhoneKV: View"))
    assert "var path = false var ticks = false" in kv and "mono" not in kv.replace("Typeface.Phone.mono(.small)", "")
    assert ("if path || ticks { Text(value) .font(Typeface.Phone.mono(.small)) .foregroundStyle(DWPalette.t2) "
            ".multilineTextAlignment(.trailing) } else { Text(value) .foregroundStyle(DWPalette.t2) "
            ".multilineTextAlignment(.trailing) }") in kv
    assert kv.count(".font(") == 2 and ".font(Typeface.Phone.text(.row)) .lookHeight(PhoneLook.kvRow)" in kv
    #? the phone's row that opens a page: its fact in the words' face at the row's 16 - as the EQ's preset and Needs
    #? a look's count are (their `value`s, PhoneGo's font) - the readout face for a path; the third colour either way
    go = flat(member(code(YOU), "struct SettingsGo<Label: View, Value: View>: View"))
    assert "var fact: String? = nil var path = false" in go and "readout" not in go
    assert ("if let fact, !fact.isEmpty { Text(fact) .font(path ? Typeface.Phone.mono(.small) : "
            "Typeface.Phone.text(.row)) .foregroundStyle(DWPalette.t3) .lineLimit(1) .truncationMode(.middle) }") in go
    assert ".font(Typeface.Phone.text(.row))" in flat(member(code(PHONE_CARD), "struct PhoneGo<Content: View>: View"))
    init = flat(member(code(YOU), "extension SettingsGo where Value == EmptyView"))
    assert ("init(fact: String? = nil, path: Bool = false, @ViewBuilder label: () -> Label) { self.init(fact: fact, "
            "path: path, label: label, value: { EmptyView() }) }") in init
    #? the Mac's Settings fact: one face, one size - the window's 13 - but a path's, the readout face at 12, as before
    fact = flat(member(code(MAC_SETTINGS), "private struct MacSettingsFact: View"))
    assert "var path = false" in fact and "mono =" not in fact and "if mono" not in fact
    assert ("Group { if path { Text(value).font(Typeface.Mac.mono(.small)) } else { Text(value).font("
            "Typeface.Mac.text(.base)) } }") in fact
    #? the dock's fact: Info's `mono` (a path, `mono: row.path`) as Info sorted left it, and `ticks`
    dock = flat(member(code(PANELS), "struct DockFact: View"))
    assert "var mono = false var ticks = false var note: String? = nil var loud = false" in dock
    assert ".font(mono || ticks ? DockType.readout : DockType.small)" in dock


def test_no_face_is_chosen_without_saying_why():
    #? across the app: PhoneKV and MacSettingsFact take `path` or `ticks`, SettingsGo `path`, never `mono`/`readout`;
    #? DockFact's `mono` only ever a row's path (Info's and Album info's, Info sorted's), its numbers `ticks`
    chosen = {}
    for path in sorted(APP.rglob("*.swift")):
        for name in ("PhoneKV", "MacSettingsFact", "SettingsGo", "DockFact"):
            for args in calls(path, name):
                for key, value in face(args).items():
                    chosen.setdefault((name, key, value), []).append(path.name)
    assert {(name, key, value) for name, key, value in chosen} == {
        ("PhoneKV", "path", "true"), ("PhoneKV", "ticks", "true"), ("SettingsGo", "path", "true"),
        ("MacSettingsFact", "path", "true"), ("DockFact", "mono", "row.path"), ("DockFact", "ticks", "true")}, chosen
    #? the readout face kept for exactly these - the address everywhere it is a fact, Delete's Folder, the preamp
    assert sorted(chosen[("PhoneKV", "path", "true")]) == ["DeletePage.swift", "SignInView.swift",
                                                          "ThisPhoneSection.swift"]
    assert chosen[("SettingsGo", "path", "true")] == ["YouView.swift"]
    assert chosen[("MacSettingsFact", "path", "true")] == ["MacSettingsRoot.swift"]
    assert chosen[("PhoneKV", "ticks", "true")] == chosen[("DockFact", "ticks", "true")] == ["EQScreen.swift"]


# ----------------------------------------------------------------------------- moved to the words' face

def test_settings_about_and_downloads_are_in_the_words_face():
    #? the phone's About page: deadwax's version and the app's in the words' face, as Logins' On is
    about = member(code(YOU), "struct AboutPage: View")
    for label, value in (("YouWords.version", "lines.version"), ("YouWords.logins", "logins"),
                         ("YouWords.app", "YouView.appVersion")):
        args = call(YOU, "PhoneKV", label=label)
        assert args == {"label": label, "value": value}, args
        assert f"PhoneKV(label: {label}, value: {value})" in about
    #? the root's About row and Downloads row: the version and the size in the words' face
    assert face(call(YOU, "SettingsGo", fact="Self.appVersion")) == {}
    row = call(DOWNLOADS_ROW, "SettingsGo")
    assert row["fact"] == "downloads.storeProblem == nil && downloads.bytesHere > 0 ? Bytes.words(downloads.bytesHere) : nil"
    assert face(row) == {}
    assert "Typeface.Phone.mono(" not in code(DOWNLOADS_ROW) and "Typeface.readout(" not in code(DOWNLOADS_ROW)
    #? the Mac's This Mac and About boxes: what's downloaded, the free space and both versions in the words' face, at
    #? the size of Logins', Kept's and Gapless' values
    for label in ("SettingsWords.downloadsBox", "SettingsWords.freeSpace", "YouWords.version", "YouWords.app",
                  "YouWords.logins", "SettingsWords.keptLabel", "YouWords.gapless"):
        assert face(call(MAC_SETTINGS, "MacSettingsFact", label=label)) == {}, label


def test_deletes_counts_are_in_the_words_face_its_names_and_folder_fixed_width():
    #? the phone's Delete: Tracks in the words' face, as In a library's is; the Folder, a path, kept
    tracks = call(DELETE, "PhoneKV", label="EditAlbumPage.Words.tracks")
    assert tracks == {"label": "EditAlbumPage.Words.tracks", "value": "EditAlbumPage.deleteTracks(summary)"}
    assert face(call(DELETE, "PhoneKV", label="EditAlbumPage.Words.inALibrary")) == {}
    assert call(DELETE, "PhoneKV", label="EditWords.folder") == {"label": "EditWords.folder", "value": "album.path",
                                                                "path": "true"}
    #? what else goes (App Design, 2 Dec: "a file's name is a path's last part"): the lead in the words' face, the row's
    #? own (16), the other files' names in the readout face
    page = flat(code(DELETE))
    others = page[page.index("if let others = DeleteWords.others(summary) {"):page.index("if let held = ")]
    assert ("Text(others.lead) .foregroundStyle(DWPalette.amberText) Text(others.names) "
            ".font(Typeface.Phone.mono(.small)) .foregroundStyle(DWPalette.t2)") in others
    assert others.count(".font(") == 1
    #? the Mac's Delete has no Tracks row: its count heads a well (App Design, 2 Dec: "the Mac's Delete well") - the
    #? count and "and N other files:" are words, in the words' face at the well's 12, the names under them a file's
    #? name each, fixed-width at the same 12; the well, its colours and its spacing as they were. Its Folder, a path,
    #? in the readout face
    tab = flat(code(MAC_DELETE))
    assert ("VStack(alignment: .leading, spacing: 3) { Text(DeleteWords.counts(summary)) .foregroundStyle(DWPalette.text) "
            "if let others = DeleteWords.others(summary) { Text(others.lead) .foregroundStyle(DWPalette.amberText) "
            "Text(others.names) .font(Typeface.Mac.mono(.small)) .foregroundStyle(DWPalette.t2) } } "
            ".font(Typeface.Mac.text(.small)) .fixedSize(horizontal: false, vertical: true) .textSelection(.enabled) "
            ".padding(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)) .frame(maxWidth: .infinity, "
            "alignment: .leading) .background { DWWell(focused: false) }") in tab
    assert "Text(album.path) .font(Typeface.Mac.mono(.label))" in tab


def inspector_entries() -> dict[str, bool]:
    """Core's registry: each field's label, and whether it is a `path`."""
    registry = code(INSPECTOR)
    registry = registry[registry.index("static let registry: [Entry] = ["):]
    entries = {}
    for match in re.finditer(r'Entry\("(\w+)", "([^"]+)", \.(\w+)(.*?)(?:\{|value:|inferred:)', registry, flags=re.S):
        entries[match.group(2)] = "path: true" in match.group(4)
    return entries


def test_a_tracks_numbers_codes_and_ids_are_in_the_words_face_in_the_tags_inspector():
    #? Core says which value keeps the readout face; both devices' inspectors draw by it and nothing else
    entries = inspector_entries()
    assert len(entries) == 37, len(entries)
    numbers = ["#", "Disc", "Date", "Original date", "BPM", "Length", "Bitrate", "Sample rate", "Bit depth", "Size"]
    #? App Design, 2 Dec: "codes and ids are words" - as Album info draws its barcode and ids
    codes = ["Catalog #", "Barcode", "ISRC", "Recording ID", "Track ID", "Release ID", "Release group ID", "Artist ID"]
    assert all(not entries[label] for label in numbers + codes)
    #? and "a file's name is a path's last part": the one `path` of a track's tags
    assert [label for label, kept in entries.items() if kept] == ["File name"]
    assert "mono" not in code(INSPECTOR)
    #? the Mac's: the window's 13 for words, numbers, codes and ids alike (they were 11.5 in the readout face), the
    #? file's name 11.5
    value = flat(member(code(MAC_TAGS), "@ViewBuilder private func value(_ field: TrackInspector.Field) -> some View"))
    assert ("if field.path { Text(field.value).font(Typeface.Mac.mono(.label)) } else { Text(field.value).font("
            "Typeface.Mac.text(.base)) }") in value
    #? the phone's track page reads the same field: the row's 16 for words, numbers, codes and ids, the file's name 13
    row = flat(member(code(TAGS), "struct InspectorRow: View"))
    assert ".font(field.path ? Typeface.Phone.mono(.small) : Typeface.Phone.text(.row))" in row
    for path in (TAGS, MAC_TAGS):
        assert "field.mono" not in code(path), path.name


# ----------------------------------------------------------------------------- kept in the readout face

def test_deadwaxs_address_keeps_the_readout_face():
    #? the server's address: Settings' This phone row and page, the sign-in screen, the Mac's This Mac box and sign-in
    assert face(call(YOU, "SettingsGo", fact="server.address?.host")) == {"path": "true"}
    assert face(call(THIS_PHONE, "PhoneKV", label="YouWords.server")) == {"path": "true"}
    assert face(call(SIGN_IN, "PhoneKV", label="SettingsWords.address")) == {"path": "true"}
    assert face(call(MAC_SETTINGS, "MacSettingsFact", label="YouWords.server")) == {"path": "true"}
    assert 'Text(server.address?.description ?? "") .font(Typeface.Mac.mono(.small))' in flat(code(MAC_SIGN_IN))
    card = flat(member(code(YOU), "struct AccountCardView: View"))
    assert "Text(address) .font(Typeface.Phone.mono(.extraSmall))" in card
    #? a file's name and Delete's Folder: test_a_tracks_numbers_codes_and_ids_are_in_the_words_face_in_the_tags_
    #? inspector and test_deletes_counts_are_in_the_words_face_its_names_and_folder_fixed_width


def test_the_eqs_preamp_keeps_the_readout_face():
    #? a number standing alone that ticks as a band is dragged: deadwax's own preamp a fact that `ticks` on both
    #? devices, the hand preamp's stepper value in the readout face as before
    screen = flat(code(EQ))
    preamp = "EQWords.Preamp.value(setting.on ? drawing.preamp : automaticPreamp(output, setting))"
    assert call(EQ, "PhoneKV", label="EQWords.Preamp.row") == {"label": "EQWords.Preamp.row", "value": preamp,
                                                               "ticks": "true"}
    assert call(EQ, "DockFact", label="EQWords.Preamp.row") == {"label": "EQWords.Preamp.row", "value": preamp,
                                                                "ticks": "true"}
    assert "Text(EQWords.Preamp.value(hand)) .font(Typeface.Phone.mono(.small))" in screen
    assert "Text(EQWords.Preamp.value(hand)) .font(DockType.readout)" in screen
