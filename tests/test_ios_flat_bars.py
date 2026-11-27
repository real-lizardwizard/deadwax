"""No circles in the bars (notes/ios.md "No circles in the bars (27 Nov)"; James, 27 Nov: "Also circular buttons in album
artist and playlist pages are a no-no"). On iOS 26 and later the navigation bar draws its items and iOS's own back button
on glass - the circles he saw. The album's page, an artist's and the album you don't have put every bar item through one
modifier, FlatToolbar.swift's `flatToolbar { }` (`toolbar { }` with the glass hidden on iOS 26 and later, the Mac's
toolbars untouched); the artist's ••• is a bare "ellipsis"; and every page pushed on a tab draws the app's own back in
iOS's place (AppBack.swift: `‹ Library` in the accent's words, its glass hidden too), iOS's swipe back kept through
UIKit's own recognizers with the app deciding when it may begin (Core's PhoneBackRule, tested on Linux).

Read from the source, as every test of the app's look is: nothing here builds or runs the app (the builds and check 653
do)."""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"

PAGES = ("Album/AlbumView.swift", "Artist/ArtistView.swift", "Search/GroupView.swift")
FLAT = "Shared/FlatToolbar.swift"
BACK = "Shared/AppBack.swift"
ROUTES = "Shared/Routes.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_flat_bars_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


swift = _load("ios_swift")


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def code(text: str) -> str:
    """The source as code alone: comments and string literals' characters blanked."""
    return swift.code_only(text)


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def body(text: str, opening: str) -> str:
    """What `opening`'s braces hold, the braces with it."""
    start = text.index(opening)
    brace = text.index("{", start + len(opening) - 1)
    return text[start:swift.closer(text, brace) + 1]


def toolbar_items(text: str) -> list[int]:
    """Where each ToolbarItem (or ToolbarItemGroup) in `text` (code alone) begins - each with its content."""
    found = []
    for match in re.finditer(r"\bToolbarItem(?:Group)?\(", text):
        close = swift.closer(text, match.end() - 1)
        brace = close + 1
        while text[brace] in " \t\n":
            brace += 1
        assert text[brace] == "{", f"a ToolbarItem at {match.start()} without its content"
        found.append(match.start())
    return found


def flat_spans(text: str) -> list[tuple[int, int]]:
    """What each `.flatToolbar { … }` in `text` (code alone) holds - and each ToolbarContentBuilder property's body
    (the album's `bar`) when that property is used nowhere but as a whole `.flatToolbar { name }`."""
    spans = []
    for match in re.finditer(r"\.flatToolbar \{", text):
        spans.append((match.end() - 1, swift.closer(text, match.end() - 1)))
    for match in re.finditer(r"@ToolbarContentBuilder (?:private )?var (\w+): some ToolbarContent \{", text):
        name = match.group(1)
        uses = len(re.findall(rf"\b{name}\b", text)) - 1
        if uses and uses == text.count(f".flatToolbar {{ {name} }}"):
            spans.append((match.end() - 1, swift.closer(text, match.end() - 1)))
    return spans


def flattened(text: str) -> list[int]:
    """Where each ToolbarItem in `text` (code alone) is NOT inside a `.flatToolbar` - so its glass is drawn."""
    spans = flat_spans(text)
    return [at for at in toolbar_items(text) if not any(start < at < end for start, end in spans)]


# ----------------------------------------------------------------------------- the bar's items

def test_every_item_on_the_three_pages_goes_through_the_flat_modifier():
    counts = {}
    for name in PAGES:
        text = code(source(name))
        items = toolbar_items(text)
        counts[name] = len(items)
        assert not flattened(text), f"{name}: a ToolbarItem with its glass, at {flattened(text)}"
    # the album's title, Edit and its •••; the artist's name and its •••; the album you don't have's title
    assert counts == {"Album/AlbumView.swift": 3, "Artist/ArtistView.swift": 2, "Search/GroupView.swift": 1}, counts
    # and no other way into those bars: no ToolbarItemGroup, no `.toolbar` at all, one `.flatToolbar` each (the album's
    # `{ bar }`)
    for name in PAGES:
        text = code(source(name))
        assert "ToolbarItemGroup" not in text and ".toolbar" not in text and text.count(".flatToolbar {") == 1, name
    assert ".flatToolbar { bar }" in code(source("Album/AlbumView.swift"))


def test_the_check_finds_an_item_left_with_its_glass():
    # the reading above, on a planted page: one item in a flat toolbar, one in a plain one
    planted = code("Text(a)\n    .flatToolbar {\n        ToolbarItem(placement: .principal) {\n            Text(t)\n        }\n"
                   "    }\n    .toolbar {\n        ToolbarItem(placement: .topBarTrailing) {\n            Button(e) { }\n"
                   "        }\n    }\n")
    assert len(toolbar_items(planted)) == 2 and len(flattened(planted)) == 1
    # and a builder's items count as flat only while the builder is drawn by a flat toolbar alone
    builder = ("@ToolbarContentBuilder private var bar: some ToolbarContent {\n    ToolbarItem(placement: .principal) {\n"
               "        Text(t)\n    }\n}\n")
    assert not flattened(code(builder + "Text(a)\n    .flatToolbar { bar }\n"))
    assert len(flattened(code(builder + "Text(a)\n    .toolbar { bar }\n"))) == 1
    assert len(flattened(code(builder + "Text(a)\n    .flatToolbar { bar }\nText(b)\n    .toolbar { bar }\n"))) == 1


def test_the_modifier_hides_the_glass_on_ios_26_and_never_on_the_mac():
    text = flat(code(source(FLAT)))
    # the OS's version asked of the view (a ViewBuilder's `if #available`, safe on every iOS the app runs on), as Now
    # Playing's sheetTopItems and Edit album's matchedChip ask it - never of a ToolbarContent (SwiftUI's
    # buildLimitedAvailability there is iOS 17.5's, the app's iOS 17.0's)
    assert text == ("import SwiftUI extension View { @ViewBuilder func flatToolbar<Items: ToolbarContent>("
                    "@ToolbarContentBuilder _ items: () -> Items) -> some View { if Platform.mac { toolbar(content: items) } "
                    "else if #available(iOS 26.0, *) { toolbar { items().sharedBackgroundVisibility(.hidden) } } else { "
                    "toolbar(content: items) } } }"), text
    # the one place it is said: no page hides the glass itself any more on these three, nor reads the OS's version
    for name in PAGES:
        page = code(source(name))
        assert "sharedBackgroundVisibility" not in page and "#available" not in page, name


def test_the_artists_dots_are_a_bare_glyph():
    raw = source("Artist/ArtistView.swift")
    assert '"ellipsis.circle"' not in raw
    menu = flat(body(raw, "private func toolsMenu(_ offered: ArtistManage.Offered) -> some View {"))
    assert '} label: { Image(systemName: "ellipsis") } .accessibilityLabel(ArtistManageWords.more)' in menu
    # the album's ••• was bare already
    assert 'QueueMenu(request: barMenu) { Image(systemName: "ellipsis") }' in flat(source("Album/AlbumView.swift"))


# ----------------------------------------------------------------------------- the way back

def test_every_page_a_tab_pushes_draws_the_apps_back():
    routes = code(source(ROUTES))
    destinations = body(routes, "func appRoutes() -> some View {")
    # once, on every page, after what appRoutes gave every page before
    assert re.search(r"\.clearsPlayer\(\)\s*\.showsOfflineBanner\(\)\s*\.toolbar\(\.hidden, for: \.tabBar\)\s*"
                     r"\.appBack\(route\.takesAppBack\)\s*\}", destinations)
    assert routes.count(".appBack(") == 1
    # the Mac's stacks never: their pages are macRoutes', its toolbars its own
    for path in sorted((APP / "Mac").rglob("*.swift")):
        assert "appBack" not in code(path.read_text(encoding="utf-8")), path.name
    # every page but a playlist's, which hides iOS's own back while it edits - until it hides the app's
    back = code(source(BACK))
    takes = flat(body(back, "var takesAppBack: Bool {"))
    assert takes == "var takesAppBack: Bool { if case .playlist = self { return false } return true }", takes


def test_the_apps_back_is_flat_words_and_pops():
    back = code(source(BACK))
    raw = source(BACK)
    # drawn on the iPhone on iOS 26 and later alone - an older iOS keeps its own, which has no glass
    draws = flat(body(back, "static var draws: Bool {"))
    assert draws == ("static var draws: Bool { guard !Platform.mac else { return false } if #available(iOS 26.0, *) { "
                     "return true } return false }"), draws
    modifier = body(back, "private struct AppBack: ViewModifier {")
    shown = flat(modifier[modifier.index("func body(content: Content) -> some View {"):])
    assert shown.startswith("func body(content: Content) -> some View { if drawn && Self.draws { content "
                            ".navigationBarBackButtonHidden(true) .flatToolbar { if !hidden { "
                            "ToolbarItem(placement: .topBarLeading) {"), shown
    # the leading item: PhoneBack (the accent's words, VoiceOver's "Library, Back"), popping with SwiftUI's dismiss, its
    # glass hidden as the other items'
    item = flat(code(raw[raw.index("ToolbarItem(placement: .topBarLeading) {"):]))
    assert item.startswith("ToolbarItem(placement: .topBarLeading) { PhoneBack(words: PhoneBackRule.words(name: under, "
                           "nameWidth: Double(nameWidth), pageWidth: Double(pageWidth)), page: under ?? \"\") { dismiss() } "
                           ".dynamicTypeSize(...DynamicTypeSize.xxxLarge) } } } .background {"), item[:400]
    assert not flattened(back)
    # VoiceOver's scrub goes back too, unless the page has put its way back away
    assert ".accessibilityAction(.escape) { if !hidden { dismiss() } }" in shown
    # an older iOS, and a page that keeps iOS's own: the page as it was
    assert shown.endswith("} else { content } } }"), shown[-80:]
    # the name is UIKit's for the page under, as iOS's own back takes it
    hook = flat(body(back, "private func hook() {"))
    assert ("let item = pages[at - 1].navigationItem let name = PhoneBackRule.name(backItem: "
            "item.backBarButtonItem?.title, backTitle: item.backButtonTitle, title: item.title)") in hook
    assert "DispatchQueue.main.async { named(name) }" in hook


def test_the_swipe_back_is_uikits_own_and_the_apps_rule_decides_it():
    back = code(source(BACK))
    install = flat(body(back, "private func install() {"))
    # both of UIKit's swipes back, iOS 26's from the page's content among them, each given a gate once
    assert ("if let swipe = stack.interactivePopGestureRecognizer, !(swipe.delegate is BackGate) { let gate = "
            "BackGate(gates: self, kind: .edge, own: swipe.delegate) edge = gate swipe.delegate = gate }") in install
    assert ("if #available(iOS 26.0, *), let swipe = stack.interactiveContentPopGestureRecognizer, "
            "!(swipe.delegate is BackGate) { let gate = BackGate(gates: self, kind: .content, own: swipe.delegate) "
            "content = gate swipe.delegate = gate }") in install
    begins = flat(body(back, "func begins(_ swipe: UIGestureRecognizer, kind: BackGate.Kind,"))
    # a page drawing the app's back: the app's rule - a page under it, nothing moving, the way back not put away
    assert ("guard PhoneBackRule.swipeBegins(pages: stack.viewControllers.count, moving: stack.transitionCoordinator != "
            "nil, hidden: hook.hidden) else { return false }") in begins
    # any other page (a playlist's): UIKit's own answer, never on the root
    assert ("guard let top = stack.topViewController, let hook = pages.object(forKey: top) else { return "
            "stack.viewControllers.count > 1 && (own?.gestureRecognizerShouldBegin?(swipe) ?? true) }") in begins
    # from the content: not on what takes a sideways drag of its own (a row's Add to Queue, a control, a sideways list)
    assert "return kind == .edge || Self.clear(swipe)" in begins
    clear = flat(body(back, "private static func clear(_ swipe: UIGestureRecognizer) -> Bool {"))
    assert "if at is UICollectionViewCell || at is UITableViewCell || at is UIControl { return false }" in clear
    assert "guard ahead > abs(moved.y) else { return false }" in clear
    gate = flat(body(back, "private final class BackGate: NSObject, UIGestureRecognizerDelegate {"))
    assert ("func gestureRecognizerShouldBegin(_ swipe: UIGestureRecognizer) -> Bool { gates?.begins(swipe, kind: kind, "
            "own: own) ?? false }") in gate
    # the content's swipe hands UIKit's own delegate every other question; the edge's has only the one answer
    assert ("nonisolated override func forwardingTarget(for selector: Selector!) -> Any? { kind == .content && "
            "own?.responds(to: selector) == true ? own : nil }") in gate
    # the gates held while their stack is: a recognizer holds its delegate weakly
    assert "NSMapTable<UINavigationController, BackGates>.weakToStrongObjects()" in back
    assert "private var edge: BackGate?" in back and "private var content: BackGate?" in back
    # the rule itself (Core, PhoneBackRuleTests)
    rule = flat(code((CORE / "PhoneBackRule.swift").read_text(encoding="utf-8")))
    assert ("public static func swipeBegins(pages: Int, moving: Bool, hidden: Bool) -> Bool { pages > 1 && !moving && "
            "!hidden }") in rule


def test_the_pages_that_hid_the_back_still_hide_it():
    # People, a person and Change password while they write: the app's back and its swipe; iOS's own on an older iOS
    # and on the Mac (Change password is drawn there too)
    assert code(source("Manage/PeopleScreen.swift")).count(".appBackHidden(flow.writing != nil)") == 2
    assert code(source("You/ChangePasswordScreen.swift")).count(".appBackHidden(flow.changing)") == 1
    back = code(source(BACK))
    hidden = flat(body(back, "func appBackHidden(_ hidden: Bool) -> some View {"))
    assert hidden == ("func appBackHidden(_ hidden: Bool) -> some View { if AppBack.draws { "
                      "preference(key: AppBackHidden.self, value: hidden) } else { navigationBarBackButtonHidden(hidden) } }"
                      ), hidden
    assert ".onPreferenceChange(AppBackHidden.self) { (now: Bool) -> Void in hidden = now }" in flat(back)
    # read by the swipe too: the hook carries it to the gate
    assert "hook.hidden = hidden" in back and "BackSwipe(hidden: hidden)" in back
    # iOS's own back hidden nowhere else on the phone but a playlist's while it edits (it keeps iOS's back) and the
    # app's back itself; the Mac's pages as they were
    hiders = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                    if "navigationBarBackButtonHidden(" in code(path.read_text(encoding="utf-8")))
    assert hiders == ["Mac/Edit/MacEditWindow.swift", "Mac/Manage/MacPeoplePage.swift", "Playlists/PlaylistView.swift",
                      "Shared/AppBack.swift"], hiders
    assert ".navigationBarBackButtonHidden(editing)" in code(source("Playlists/PlaylistView.swift"))
