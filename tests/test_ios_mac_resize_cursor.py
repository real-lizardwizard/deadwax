"""
(notes/ios.md "The Mac's resize cursor and the cover's play at full strength" - James, 11 Dec: "I would like it if when
you hover over the column edges, it would change the cursor" and "the first time I hover over an album, the play button
doesn't appear fully for a moment"; App Design's rulings of 11 Dec, overruling U5b's answer 16's "no resize pointer").
Held from the source:

  - the resize cursor is AppKit's NSCursor through the runtime, in Platform.swift's Mac half alone (the one switch
    stands), `set` and never push or pop, one owner, and resign-active lets go of it; the iPhone's half names its three
    calls as nothing;
  - every path that puts a strip's light out lets go of the cursor too - a column rule's `.onDisappear` and its drag's
    release (`drag == nil`), FrameEdge's `letGo()`, a hover's `.ended` - and a drag holds it, the light and the drags
    as they were;
  - the cover's play button is at full strength from the first, dimmed only while this tile's own click waits;
  - a click before the songs are in hand is kept, one number across the app, the ask out awaited (or made at once),
    asked once more should the answer be for another stamp, and played once - or dropped, should the stamp or the
    player's plays begun (PlayerModel's `playsBegun`, bumped by its four plays alone) have moved; else its words said.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"


def code(path: Path) -> str:
    """A Swift file with its // comments blanked, whitespace folded (no line read here holds a // in a string)."""
    return " ".join(re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8")).split())


def body(text: str, opening: str) -> str:
    """What the one member opening with `opening` holds, from its first `{` to its partner."""
    assert text.count(opening) == 1, f"{opening}: {text.count(opening)}"
    start = text.index("{", text.index(opening) + len(opening) - 1)
    depth = 0
    for at in range(start, len(text)):
        depth += {"{": 1, "}": -1}.get(text[at], 0)
        if depth == 0:
            return text[start + 1:at].strip()
    raise AssertionError("unbalanced")


PLATFORM_PATH = APP / "Shared" / "Platform.swift"
PLATFORM = code(PLATFORM_PATH)
MAC_HALF = PLATFORM.split("#if targetEnvironment(macCatalyst)", 1)[1].split("#else", 1)[0]
PHONE_HALF = PLATFORM.split("#else", 1)[1].split("#endif", 1)[0]
HEADER = code(APP / "Mac" / "Components" / "MacColumnHeader.swift")
FRAME = code(APP / "Root" / "DesktopFrame.swift")
CLICKS = code(APP / "Shared" / "MacRightClick.swift")
COVER = code(APP / "Mac" / "Library" / "MacCoverPlay.swift")
PLAYER = code(APP / "Models" / "PlayerModel.swift")
PRESS = code(APP / "Shared" / "AlbumLongPress.swift")


# ----------------------------------------------------------------------------- the cursor, the Mac's alone

def test_the_cursor_is_in_platforms_mac_half_alone():
    cursor = body(MAC_HALF, "enum MacResizeCursor {")
    assert "@MainActor enum MacResizeCursor {" in MAC_HALF
    # AppKit's NSCursor, through the runtime: nothing imported
    assert 'guard let type = NSClassFromString("NSCursor") as? NSObject.Type, type.responds(to: property)' in cursor
    assert "return type.perform(property)?.takeUnretainedValue() as? NSObject" in cursor
    # macOS 15's column-resize cursor where it answers, else the left-right one; the arrow the way back
    assert ('private static let resize = cursor("columnResizeCursor") ?? cursor("resizeLeftRightCursor")'
            in cursor)
    assert 'private static let arrow = cursor("arrowCursor")' in cursor
    # set, never push or pop
    assert '_ = cursor?.perform(NSSelectorFromString("set"))' in cursor
    for never in ('"push"', '"pop"', "push(", "pop(", "import AppKit"):
        assert never not in PLATFORM, never
    # no NSCursor, and none of its names, anywhere else in the App - the iPhone's half included
    every = [path.relative_to(APP).as_posix() for path in sorted(APP.rglob("*.swift"))
             if "NSCursor" in path.read_text(encoding="utf-8")]
    assert every == ["Shared/Platform.swift"], every
    for name in ("NSCursor", "columnResizeCursor", "resizeLeftRightCursor", "arrowCursor", "NSSelectorFromString"):
        assert name not in PHONE_HALF, name
        assert PLATFORM.count(name) == MAC_HALF.count(name), name
    # the iPhone's half: the three calls, as nothing - (V4a's review) and letGoAll, the visualizer's as it opens
    phone = body(PHONE_HALF, "enum MacResizeCursor {")
    assert phone == ("static func hover(_ key: AnyHashable, _ phase: HoverPhase, dragging: Bool) {} "
                     "static func hold(_ key: AnyHashable) {} static func letGo(_ key: AnyHashable) {} "
                     "static func letGoAll() {}"), phone


def test_one_owner_and_resign_active_lets_go():
    cursor = body(MAC_HALF, "enum MacResizeCursor {")
    assert "private static var holder: AnyHashable?" in cursor
    assert body(cursor, "static func hold(_ key: AnyHashable)") == "_ = watch holder = key set(resize)"
    # let go by the holder alone
    assert body(cursor, "static func letGo(_ key: AnyHashable)") == "if holder == key { letGoAll() }"
    assert (body(cursor, "static func letGoAll()") ==
            "guard holder != nil else { return } holder = nil set(arrow)")
    assert cursor.count("set(arrow)") == 1 and cursor.count("holder = nil") == 1
    # the app leaving the front lets go of everything, the observer made at the first hold
    assert ("private static let watch: Any = NotificationCenter.default.addObserver( forName: "
            "UIApplication.willResignActiveNotification, object: nil, queue: .main) { (_: Notification) in "
            "MainActor.assumeIsolated { letGoAll() } }") in cursor
    # a hover: held at every move, let go as it ends - unless the strip drags
    assert (body(cursor, "static func hover(_ key: AnyHashable, _ phase: HoverPhase, dragging: Bool)") ==
            "if case .active = phase { hold(key) } else if !dragging { letGo(key) }")


# ----------------------------------------------------------------------------- every path that unlights lets go

def test_a_column_rules_strip_holds_and_lets_go_with_its_light():
    handles = body(HEADER, "@ViewBuilder private func handles(_ fit: MacColumnFit) -> some View")
    # the light as it was
    assert ".onHover { (inside: Bool) -> Void in hover.over(rule, inside) }" in handles
    # the cursor: every move, let go as the hover ends unless this rule drags
    assert (".onContinuousHover { (phase: HoverPhase) -> Void in MacResizeCursor.hover(cursorKey(rule), phase, "
            "dragging: drag?.rule == rule) }") in handles
    # the strip gone: light and cursor
    assert ".onDisappear { hover.over(rule, false) MacResizeCursor.letGo(cursorKey(rule)) }" in handles
    # the drag holds it, on the strip or off it
    assert ("state = MacColumnDrag(rule: rule, by: Double(now.translation.width)) "
            "MacResizeCursor.hold(cursorKey(rule)) }") in handles
    # released or cancelled: the light out, and every rule's cursor let go (the holder's alone does anything)
    assert (".onChange(of: drag == nil) { (_: Bool, released: Bool) -> Void in guard released else { return } "
            "hover.out() fit.drags.indices.forEach { MacResizeCursor.letGo(cursorKey($0)) } }") in handles
    # a rule's key: this header's, and the rule's
    assert (body(HEADER, "private func cursorKey(_ rule: Int) -> AnyHashable") ==
            "[AnyHashable(ObjectIdentifier(hover)), AnyHashable(rule)]")
    assert HEADER.count("MacResizeCursor.") == 4


def test_a_frame_edge_holds_and_lets_go_with_its_light():
    edge = body(FRAME, "struct FrameEdge: View {")
    assert (".onContinuousHover { (phase: HoverPhase) -> Void in MacResizeCursor.hover(part, phase, "
            "dragging: travel != nil) }") in edge
    assert "held = Double(drag.translation.width) MacResizeCursor.hold(part) }" in edge
    # letGo() - the drag let go or cancelled, the strip gone - lets go of the cursor too
    assert (body(edge, "private func letGo()") ==
            "if over == part { over = nil } MacResizeCursor.letGo(part) cancelled()")
    assert "if released { letGo() }" in edge and ".onDisappear { letGo() }" in edge
    #? (V4a's review) and the frame's fourth: the visualizer, as it opens, lets go whoever holds it
    #? (tests/test_ios_visualizer_button.py)
    assert edge.count("MacResizeCursor.") == 3 and FRAME.count("MacResizeCursor.") == 4
    assert FRAME.count("MacResizeCursor.letGoAll()") == 1
    # the drags as they were
    assert ".onChanged { (drag: DragGesture.Value) -> Void in dragged(Double(drag.translation.width)) }" in edge


def test_nothing_else_names_the_cursor():
    named = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                   if "MacResizeCursor" in code(path))
    assert named == ["Mac/Components/MacColumnHeader.swift", "Root/DesktopFrame.swift", "Shared/Platform.swift"], named


# ----------------------------------------------------------------------------- the play button at full strength

def test_the_cover_play_is_full_from_the_first():
    button = body(COVER, "var body: some View")
    assert "Button { play.play() } label: {" in button
    assert "ready" not in COVER and "guard" not in button
    # dimmed only while this tile's own click waits for the songs
    assert button.count(".opacity(") == 2, "the ground's and the waiting click's"
    assert ".opacity(play.waiting ? DWPalette.off : 1)" in button
    assert "struct CoverPlay { let waiting: Bool let play: @MainActor () -> Void }" in CLICKS
    assert ("CoverPlay(waiting: CoverClick.shared.waiting == stamp, play: { clicked(stamp) })" in
            body(CLICKS, "struct AlbumRightClick: ViewModifier {"))


def test_one_waiting_click_across_the_app():
    holder = body(CLICKS, "final class CoverClick {")
    assert "@MainActor @Observable final class CoverClick {" in CLICKS
    assert "static let shared = CoverClick()" in holder
    assert "@ObservationIgnored private var number = 0" in holder and "private(set) var waiting: MenuStamp?" in holder
    # each click a new number; one on the album already waiting takes none
    assert (body(holder, "func take(_ stamp: MenuStamp) -> Int?") ==
            "guard waiting != stamp else { return nil } waiting = stamp number += 1 return number")
    # the last click alone goes on, and nothing waits after it, either way
    assert (body(holder, "func done(_ taken: Int) -> Bool") ==
            "guard taken == number else { return false } waiting = nil return true")


def test_a_click_before_the_songs_is_kept_rechecked_and_played_once():
    clicked = body(CLICKS, "private func clicked(_ stamp: MenuStamp)")
    # in hand: played in the click
    assert clicked.startswith("let shown = ask.shown(stamp, downloads: downloads) guard playable(shown).isEmpty "
                              "else { return play(shown, shuffle: false) } guard let number = "
                              "CoverClick.shared.take(stamp) else { return } let (ask, begun) = (ask, player.playsBegun) "
                              "Task { @MainActor in "), clicked
    task = clicked.split("Task { @MainActor in ", 1)[1].rsplit("}", 1)[0].strip()
    rest = ("ask.rested(route, server: server, reachability: reachability, downloads: downloads, "
            "navigation: navigation)")
    # the ask out awaited, else made at once - and once more should its answer be another stamp's
    assert task.startswith(f"{rest} var failure = await ask.out?.value ?? nil if failure == nil, "
                           f"ask.answered != stamp {{ {rest} failure = await ask.out?.value ?? nil }} "), task
    assert task.count(rest) == 2 and task.count("await") == 2
    # after the awaits: the last click, no play begun since, the same person and album - else dropped, silently
    assert ("guard CoverClick.shared.done(number), player.playsBegun == begun, AlbumMenuAsk.stamp(route, server: server, "
            "navigation: navigation) == stamp else { return }") in task
    # played once, from the first song; else the words
    assert task.endswith("let now = ask.shown(stamp, downloads: downloads) if !playable(now).isEmpty { "
                         "play(now, shuffle: false) } else { player.say(failure.map { ErrorWords.of($0, admin: "
                         "server.access.seesDetail).said } ?? RandomPullWords.nothingHere(Platform.device)) }"), task
    assert task.count("play(now") == 1 and task.count("player.say(") == 1


def test_the_ask_out_is_a_task_that_answers_its_failure():
    ask = body(CLICKS, "final class AlbumMenuAsk {")
    assert "private(set) var answered: MenuStamp?" in ask
    assert "@ObservationIgnored private(set) var out: Task<(any Error)?, Never>?" in ask
    assert "var asking: Bool { out != nil }" in ask
    rested = body(ask, "func rested(")
    assert rested == ("guard !asking else { return } let asked = Self.stamp(route, server: server, navigation: "
                      "navigation) out = Task { @MainActor in let failure = await ask(asked, route: route, server: "
                      "server, reachability: reachability, downloads: downloads, navigation: navigation) out = nil "
                      "return failure }"), rested
    asked = body(ask, "private func ask(")
    # a failure answered only past the checks - the same person and album, no cancellation - and never gone's
    assert ("guard person == server.person, Self.stamp(route, server: server, navigation: navigation) == asked, "
            "!APIFailure.isCancellation(error) else { return nil } guard AlbumGone.isGone(empty: false, "
            "failure: error) else { return error } answeredGone(asked, had: had, downloads: downloads) } "
            "return nil") in asked
    assert asked.count("return error") == 1
    # the phone's long press reads and rests as it did
    assert "guard pressing, !ask.asking else { return }" in PRESS and "ask.rested(route, server: server," in PRESS


def test_the_players_plays_are_its_four_plays_alone():
    assert "@ObservationIgnored private(set) var playsBegun = 0" in PLAYER
    for opening in ("func play(songs: [Song], album: Album, at index: Int?, shuffle: Bool = false, picked: Bool = false)",
                    "func play(playlist songs: [Song], at index: Int?, shuffle: Bool = false, picked: Bool = false)",
                    "func play(artist albums: [Album], shuffle: Bool)",
                    "func play(shuffled taken: ShuffleAhead.Taken)"):
        play = body(PLAYER, opening)
        assert play.count("playsBegun += 1 startQueue {") == 1, opening
    # nothing else in it writes the counter: its declaration, and the four
    assert re.findall(r"\bplaysBegun\s*(\+=|-=|=(?!=))", PLAYER) == ["="] + ["+="] * 4
    # private(set): no other file can write it - and only the cover's click reads it
    readers = [path.relative_to(APP).as_posix() for path in sorted(APP.rglob("*.swift"))
               if "playsBegun" in code(path)]
    assert readers == ["Models/PlayerModel.swift", "Shared/MacRightClick.swift"], readers
