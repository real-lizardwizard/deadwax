"""The iPhone app's primary button is the web's (notes/ios-specs/phase4-library.md 2.8, slice 3b).

James: "the color of the play button on the album page doesn't show the play icon". The phone drew its Play with
SwiftUI's `.borderedProminent` under the app's tint (#C084FC, the web's accent for text on black) and a white glyph -
2.64:1. It now draws the web's primary button, as player.css's `.pl-pill.is-primary` and app.css's primary buttons do:
theme.css's --dw-primary-bg gradient, --dw-primary-border edge, --dw-primary-highlight line, a --dw-text label, 4 pt
corners (--dw-radius-control; square on the phone since 15 Nov, Corners.control), and the album's and playlist's pills
48 pt tall (--pl-pill-height). Pressed, its fill
and edge are darkened by brightness(0.92) (--dw-primary-pressed) and its label left white - the web's filter darkens the
label too, under AA at its top (slice 3b's review) - and the secondary pill beside it turns its gradient over
(--dw-secondary-bg-active), as the web's .pl-pill does. PrimaryButton (ios/DeadwaxKit/Sources/DeadwaxCore/PrimaryButton.swift) holds those
numbers for the app's phone purple (DWPalette's phonePrimary*, drawn by DWButtonStyle - PrimaryFace's, until R17's
review deleted it); this reads both sides, so a change on either fails here. (The deck's tokens.json
holds the turntable's colours; the primary's are held here instead, so the deck's fixtures need no regenerating.)
The contrast its label was measured with is PrimaryButtonTests' (Swift), from these same numbers.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SWIFT = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "PrimaryButton.swift"
THEME_CSS = REPO / "interface" / "styles" / "theme.css"
PLAYER_CSS = REPO / "interface" / "player" / "player.css"


def code_of_text(text: str) -> str:
    # a Swift file's code, its line comments taken off
    return "\n".join(line.split("//", 1)[0] for line in text.splitlines())


def code_of(path: Path) -> str:
    return code_of_text(path.read_text(encoding="utf-8"))


def token(css: Path, name: str) -> str:
    found = re.search(rf"--{name}:\s*([^;]+);", css.read_text(encoding="utf-8"))
    assert found, f"{css.name} has no --{name}"
    return found.group(1).strip()


def primary() -> str:
    text = SWIFT.read_text(encoding="utf-8")
    start = text.index("public enum PrimaryButton")
    return text[start:text.index("\n}\n", start) + 1]


def swift_colour(name: str) -> tuple[int, int, int, float]:
    found = re.search(rf"public static let {name} = DeckRGBA\(([^)]*)\)\n", primary())
    assert found, f"PrimaryButton has no {name}"
    parts = [part.strip() for part in found.group(1).split(",")]
    channels = [int(part, 16) if part.startswith("0x") else int(part) for part in parts[:3]]
    alpha = float(parts[3]) if len(parts) > 3 else 1.0
    return channels[0], channels[1], channels[2], alpha


def swift_number(name: str) -> float:
    found = re.search(rf"public static let {name} = ([0-9.]+)\n", primary())
    assert found, f"PrimaryButton has no {name}"
    return float(found.group(1))


def hex_colour(value: str) -> tuple[int, int, int, float]:
    digits = value.strip().lstrip("#")
    if len(digits) == 3:
        digits = "".join(c * 2 for c in digits)
    assert len(digits) == 6, value
    return int(digits[0:2], 16), int(digits[2:4], 16), int(digits[4:6], 16), 1.0


def px(value: str) -> float:
    assert value.endswith("px"), value
    return float(value[:-2])


def test_the_gradient_is_the_webs():
    gradient = token(THEME_CSS, "dw-primary-bg")
    found = re.fullmatch(r"linear-gradient\(to bottom, (#[0-9a-fA-F]{6}) 0%, (#[0-9a-fA-F]{6}) 100%\)", gradient)
    assert found, gradient
    assert swift_colour("top") == hex_colour(found.group(1))
    assert swift_colour("bottom") == hex_colour(found.group(2))


def test_the_edge_highlight_and_label_are_the_webs():
    assert swift_colour("edge") == hex_colour(token(THEME_CSS, "dw-primary-border"))
    highlight = re.fullmatch(r"inset 0 1px 0 rgba\((\d+), (\d+), (\d+), ([0-9.]+)\)", token(THEME_CSS, "dw-primary-highlight"))
    assert highlight, token(THEME_CSS, "dw-primary-highlight")
    r, g, b, a = highlight.groups()
    assert swift_colour("highlight") == (int(r), int(g), int(b), float(a))
    assert swift_colour("label") == hex_colour(token(THEME_CSS, "dw-text"))


def test_pressed_corners_and_height_are_the_webs():
    pressed = re.fullmatch(r"brightness\(([0-9.]+)\)", token(THEME_CSS, "dw-primary-pressed"))
    assert pressed, token(THEME_CSS, "dw-primary-pressed")
    assert swift_number("pressed") == float(pressed.group(1))
    assert swift_number("radius") == px(token(THEME_CSS, "dw-radius-control"))
    assert swift_number("largeHeight") == px(token(PLAYER_CSS, "pl-pill-height"))


def test_the_players_primary_pill_is_drawn_from_these_tokens():
    # .pl-pill.is-primary is what the web's album page draws its Play with: its fill, edge and highlight are the --dw-
    # primary tokens (through player.css's --pl- aliases), so the phone's Play is the web's
    assert token(PLAYER_CSS, "pl-primary-bg") == "var(--dw-primary-bg)"
    assert token(PLAYER_CSS, "pl-primary-edge") == "var(--dw-primary-border)"
    assert token(PLAYER_CSS, "pl-primary-highlight") == "var(--dw-primary-highlight)"
    assert token(PLAYER_CSS, "pl-primary-pressed") == "var(--dw-primary-pressed)"
    css = PLAYER_CSS.read_text(encoding="utf-8")
    rule = re.search(r"\n\.pl-pill\.is-primary \{([^}]*)\}", css)
    assert rule, "player.css has no .pl-pill.is-primary"
    assert "background: var(--pl-primary-bg);" in rule.group(1)
    assert "border-color: var(--pl-primary-edge);" in rule.group(1)
    assert "box-shadow: var(--pl-primary-highlight);" in rule.group(1)
    assert ".pl-pill.is-primary:active:not(:disabled) { filter: var(--pl-primary-pressed); }" in css
    pill = re.search(r"\n\.pl-pill \{([^}]*)\}", css)
    assert pill and "height: var(--pl-pill-height);" in pill.group(1)
    assert "border-radius: var(--pl-radius-control);" in pill.group(1)
    assert token(PLAYER_CSS, "pl-radius-control") == "var(--dw-radius-control)"


def test_no_button_in_the_app_is_drawn_with_the_tint():
    # every `.borderedProminent` took the primary face (2.8): one left would be the tint under a white label again -
    # however it is spelled (slice 3b's review): `.buttonStyle(.borderedProminent)`, `BorderedProminentButtonStyle()`,
    # a style chosen by a ternary, anywhere in the app's code (its comments may name it)
    app = REPO / "ios" / "App"
    tint = re.compile(r"\bborderedProminent\b|\bBorderedProminentButtonStyle\b")
    left = [f"{path.relative_to(app)}:{number}" for path in sorted(app.rglob("*.swift"))
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1)
            if tint.search(line.split("//", 1)[0])]
    assert not left, left
    # (R17's review) PrimaryFace is gone - every button it drew is the look's (DWButtonStyle) - and the phone's purple
    # is DWPalette's, from these same numbers: every colour of them, the press included (DWButtonStyle presses by
    # PrimaryButton.pressed's darkened pair, never a filter). Not the radius - PrimaryButton.radius keeps the web's 4,
    # and the phone's corners are DWCorners', square - nor largeHeight, which the look's large button holds as DWLook's
    faces = REPO / "ios" / "App" / "Shared" / "ButtonFaces.swift"
    assert not re.search(r"\b(PrimaryFace|SecondaryPill|ButtonFace)\b", code_of(faces))
    palette = (REPO / "ios" / "App" / "Look" / "DWPalette.swift").read_text(encoding="utf-8")
    phone = palette[palette.index("// MARK: the phone's primary"):palette.index("// MARK: fields and wells")]
    for name in ("top", "bottom", "edge", "highlight", "label", "pressedTop", "pressedBottom", "pressedEdge"):
        assert re.search(rf"\bPrimaryButton\.{name}\b", phone), f"the phone's purple doesn't draw PrimaryButton.{name}"
    assert "PrimaryButton.radius" not in phone
    style = (REPO / "ios" / "App" / "Look" / "DWButtonStyle.swift").read_text(encoding="utf-8")
    # the label is never darkened with the fill: no multiply over the whole button
    assert "colorMultiply" not in code_of_text(style) and ".brightness(" not in code_of_text(style)


def test_the_secondary_pill_turns_its_gradient_over_when_pressed():
    # the web's pressed pill (.pl-pill:active) is its gradient reversed, neither lighter nor darker: so is the phone's
    rest = re.fullmatch(r"linear-gradient\(to bottom, (rgba\([^)]*\)), (rgba\([^)]*\))\)",
                        token(THEME_CSS, "dw-secondary-bg"))
    active = re.fullmatch(r"linear-gradient\(to bottom, (rgba\([^)]*\)), (rgba\([^)]*\))\)",
                          token(THEME_CSS, "dw-secondary-bg-active"))
    assert rest and active, (token(THEME_CSS, "dw-secondary-bg"), token(THEME_CSS, "dw-secondary-bg-active"))
    assert (active.group(1), active.group(2)) == (rest.group(2), rest.group(1))
    assert token(PLAYER_CSS, "pl-secondary-bg-active") == "var(--dw-secondary-bg-active)"
    assert ".pl-pill:active:not(:disabled) { background: var(--pl-secondary-bg-active); }" in PLAYER_CSS.read_text(
        encoding="utf-8")
    palette = (REPO / "ios" / "App" / "Shared" / "Palette.swift").read_text(encoding="utf-8")
    pressed = re.search(r"static let secondaryFillPressed = LinearGradient\(colors: \[([^\]]*)\]", palette)
    assert pressed, "Palette.swift has no secondaryFillPressed"
    stops = re.findall(r"TurntablePalette\.(\w+)", pressed.group(1))
    assert stops == ["secondaryFillBottom", "secondaryFillTop"], stops
    # (R17's review) SecondaryPill is gone: the look button over the turntable turns the same gradient over
    look = (REPO / "ios" / "App" / "Player" / "Turntable" / "TurntableView.swift").read_text(encoding="utf-8")
    assert "configuration.isPressed ? Palette.secondaryFillPressed : Palette.secondaryFill" in look


# The squared look (14 Nov, notes/ios.md "The squared look"). James, on the phone at app 0.11: "maybe square off the
# slider and the bar at the bottom and the now playing bar as well" - "as a matter of fact, let's square everything off
# a bit more, especially the album arts" - "but the search button and options button at the top can be circles". Every
# corner in the app is one of ios/App/Shared/Corners.swift's; the phone's covers and cards are squarer than the web's on
# purpose, its controls, tracks and fills the web's own.

APP = REPO / "ios" / "App"
CORNERS = APP / "Shared" / "Corners.swift"
APP_CSS = REPO / "interface" / "player" / "app.css"


def corner(name: str) -> float:
    found = re.search(rf"static let {name}: CGFloat = ([0-9.]+)\n", CORNERS.read_text(encoding="utf-8"))
    assert found, f"Corners has no {name}"
    return float(found.group(1))


def app_code() -> list[tuple[str, int, str]]:
    # every line of the app's Swift with its comments taken off: (file, line number, code)
    lines = []
    for path in sorted(APP.rglob("*.swift")):
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            lines.append((str(path.relative_to(APP)), number, line.split("//", 1)[0]))
    return lines


def test_the_corners_are_the_squared_looks():
    # 15 Nov, James: "let's square off everything already square a bit more. Actual corners." Every corner is 0 - truly
    # square - a system button's border with them
    assert (corner("art"), corner("card"), corner("control"), corner("track"), corner("fill")) == (0, 0, 0, 0, 0)
    assert "static let controlBorder = ButtonBorderShape.roundedRectangle(radius: control)\n" in CORNERS.read_text(
        encoding="utf-8")
    # the departure from the web, on purpose: square where the web's cover, card, control, track and fill are rounded -
    # PrimaryButton.radius keeps the web's control radius (held above), which the phone's face no longer draws
    for web in ("dw-radius-cover", "dw-radius-card", "dw-radius-control", "dw-radius-track", "dw-radius-fill"):
        assert px(token(THEME_CSS, web)) > 0
    assert swift_number("radius") == px(token(THEME_CSS, "dw-radius-control"))


def test_every_corner_in_the_app_is_a_token():
    # no radius written in a view: a RoundedRectangle is Corners' own, or a face's `radius` - Corners.control: the
    # primary's, and (review, 15 Nov) the look button's and the speed chip's, which drew TurntableFace.lookRadius. That
    # stays the web's number for the plinth's speed readout, drawn by DeadwaxTurntable, never by a view in the app.
    kept = {"RoundedRectangle(cornerRadius: radius)"}
    left = []
    for name, number, code in app_code():
        if "TurntableFace.lookRadius" in code or "squareIcon.radius" in code:
            left.append(f"{name}:{number} the turntable's radius")
        #? (the Mac redesign, R1; R1b) the Mac's rounded corners - James: "Rounded on Mac only" - are DWCorners' Mac half's
        #? alone, held to dw.css by test_ios_mac_look.py; the phone's stay Corners', every one 0 (DWCorners' phone half
        #? names them, below), and round stays round: DWCorners' round shape is the switch's
        if name in ("Shared/Corners.swift", "Look/DWCorners.swift"):
            continue
        if re.search(r"cornerRadius:\s*[0-9]", code):
            left.append(f"{name}:{number} a radius of its own")
        for found in re.findall(r"RoundedRectangle\([^)]*\)+", code):
            if found not in kept:
                left.append(f"{name}:{number} {found}")
        # nothing is a capsule: a pill is a control's rounded rectangle now
        if re.search(r"\bCapsule\(\)|[(:]\s*\.capsule\b", code):
            left.append(f"{name}:{number} a capsule")
    assert not left, left
    # (R17's review) the primary's face, which took Corners.control too, gone with PrimaryFace
    look = (APP / "Player" / "Turntable" / "TurntableView.swift").read_text(encoding="utf-8")
    look = look[look.index("private struct LookFace"):look.index("private struct LookGlyph")]
    chip = (APP / "Player" / "NowPlayingView.swift").read_text(encoding="utf-8")
    chip = chip[chip.index("private struct SpeedChipFace"):chip.index("private struct Backdrop")]
    for face in (look, chip):
        assert "let radius = Corners.control" in face
    # the look button's highlight kept where it is square: its band down to the line's foot
    assert "Rectangle().frame(height: max(radius, line))" in look


def test_the_looks_phone_corners_are_corners():
    # (the redesign, R1b) James, 25 Nov: "keep the phone square as well" - the shared look's corners on the phone are
    # Corners' own (every one 0), never a number of the look's; on the Mac dw.css's (test_ios_mac_look.py)
    text = (APP / "Look" / "DWCorners.swift").read_text(encoding="utf-8")
    phone = text[text.index("    enum Phone {"):text.index("    /// This device's.")]
    #? (R8) and the meter's track and fill (DWMeter): Corners' own track and fill - (1 Dec) and a cover's, Corners' art
    assert re.findall(r"static let (\w+): CGFloat = (\S+)", phone) == [
        ("button", "Corners.control"), ("box", "Corners.card"), ("chip", "Corners.control"), ("cover", "Corners.art"),
        ("meter", "Corners.track"), ("meterFill", "Corners.fill")]
    assert (corner("art"), corner("control"), corner("card"), corner("track"), corner("fill")) == (0, 0, 0, 0, 0)
    for name in ("button", "box", "chip", "cover", "meter", "meterFill"):
        assert f"static var {name}: CGFloat {{ Platform.mac ? Mac.{name} : Phone.{name} }}" in text
    # the one round shape is a capsule, the switch's - nothing else in the app is one
    assert re.findall(r"Capsule\(", text) == ["Capsule("] and "static var roundShape: Capsule" in text
    uses = [name for name, _, code in app_code() if "roundShape" in code and name != "Look/DWCorners.swift"]
    assert sorted(set(uses)) == ["Phone/PhoneSwitch.swift"], uses


def test_every_system_bordered_button_is_squared():
    # SwiftUI's `.bordered` is a capsule on iOS 26 and later: each in the app takes a control's corners beside it
    lines = app_code()
    loose = []
    for index, (name, number, code) in enumerate(lines):
        if ".buttonStyle(.bordered)" in code:
            following = " ".join(line for _, _, line in lines[index:index + 3])
            if ".buttonBorderShape(Corners.controlBorder)" not in following:
                loose.append(f"{name}:{number}")
    assert not loose, loose


def palette_rgb(name: str) -> tuple[int, int, int]:
    palette = (APP / "Shared" / "Palette.swift").read_text(encoding="utf-8")
    found = re.search(rf"static let {name} = Color\(red: 0x([0-9A-F]{{2}}) / 255, green: 0x([0-9A-F]{{2}}) / 255, "
                      rf"blue: 0x([0-9A-F]{{2}}) / 255\)\n", palette)
    assert found, f"Palette has no {name}"
    return int(found.group(1), 16), int(found.group(2), 16), int(found.group(3), 16)


def _phone_look():
    """test_ios_phone_look.py's reading of dw.css's phone rules, loaded when a test asks: it loads this file itself."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("_palette_phone_look", Path(__file__).resolve().parent
                                                  / "test_ios_phone_look.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_the_apps_own_bars_are_the_webs():
    # the iPhone's Palette, still theme.css's colours where the app draws them
    assert palette_rgb("border") == hex_colour(token(THEME_CSS, "dw-border"))[:3]
    assert palette_rgb("text2") == hex_colour(token(THEME_CSS, "dw-text-2"))[:3]
    assert token(THEME_CSS, "dw-well") == "rgba(0, 0, 0, 0.2)"
    palette = (APP / "Shared" / "Palette.swift").read_text(encoding="utf-8")
    assert "static let well = Color.black.opacity(0.2)\n" in palette
    #? (R4, after its review) the old bars' fills and grey, read by nothing once DWPalette's tabBarFace and tabItemText
    #? and MacPalette's playerFace drew the bars, are gone rather than kept for this test alone
    for gone in ("tabBar", "tabInactive", "playerBar"):
        assert not re.search(rf"\bstatic let {gone}\b", palette), gone
    #? (the redesign, R4) the tab bar is dw.css's `.dw.ph .tabbar` now, not the web's .app-tabbar: (R1c, the phone flat)
    #? on the page's black under a #1c1b22 hairline, the tabs 6 under it side to side with no room at either end, each
    #? 49 tall at least, its symbol's box 24 and 3 over its words, 11 and medium, #a6a6b8 (26 Nov, lifted - test_the_greys_read_on_black) - the shown one the accent.
    #? DWPalette's lines and PhoneLook's sizes say which rule each is (test_ios_phone_look.py holds every one to it);
    #? these are the bar's own draws
    look = _phone_look()
    lines = look.palette_lines()
    for name, source, value in (("tabBarFace", "dw.ph: .tabbar background", "#000"),
                                ("tabBarEdge", "dw.ph: .tabbar border-top", "#1c1b22"),
                                ("tabItemText", "dw.ph: .tabbar > a color", "#a6a6b8")):
        assert lines[name][1] == source, name
        selector, prop = source[len("dw.ph: "):].rsplit(" ", 1)
        assert look.css(selector, prop) == value, source
    assert look.css(".tabbar", "padding-top") == "6px" and look.css(".tabbar", "padding-left") == "0"
    assert look.css(".tabbar > a", "height") == "49px" and look.css(".tabbar > a", "gap") == "3px"
    assert look.css(".tabbar svg", "width") == "24px" and look.css(".tabbar > a", "font-size") == "11px"
    assert look.css(".tabbar > a", "font-weight") == "500" and look.css(".tabbar > a.on", "color") == "#c084fc"
    tabs = (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    bar = tabs[tabs.index("struct AppTabBar"):tabs.index("private struct AppTabButton")]
    for drawn in ("private static let pad = CGFloat(PhoneLook.tabBarTop)\n", ".padding(.top, Self.pad)",
                  "DWRule(colour: DWPalette.tabBarEdge)",
                  "DWPalette.tabBarFace\n                .ignoresSafeArea(.container, edges: .bottom)"):
        assert drawn in bar, drawn
    assert ".padding(.horizontal" not in bar and not re.search(r"(?<![\w.])Palette\.", bar)
    # the edge drawn before the tabs, so the lit line over the shown one is drawn over it
    assert bar.index("DWRule(colour: DWPalette.tabBarEdge)") < bar.index("HStack(spacing: 0) {")
    button = tabs[tabs.index("private struct AppTabButton"):tabs.index("private struct TabBadge")]
    for drawn in ("VStack(spacing: CGFloat(PhoneLook.tabGap))",
                  "@ScaledMetric(relativeTo: .title2) private var symbolBox = CGFloat(PhoneLook.tabIcon)",
                  ".frame(height: symbolBox)", ".font(Typeface.Phone.text(.tabItem).weight(.medium))",
                  ".foregroundStyle(shown ? DWPalette.acc : DWPalette.tabItemText)", ".lookHeight(PhoneLook.tabItem)"):
        assert drawn in button, drawn
    assert not re.search(r"(?<![\w.])Palette\.", button)
    #? (the redesign, R2) the Library's switch was the strip's (PhoneStrip); (R2b) the row's switch again, DWSegmented's
    #? (test_ios_library_look.py)
    # iOS's own bar is hidden on every tab's stack and every page pushed, so it never comes back over the app's
    routes = (APP / "Shared" / "Routes.swift").read_text(encoding="utf-8")
    assert tabs.count(".toolbar(.hidden, for: .tabBar)") == 2 and ".toolbar(.hidden, for: .tabBar)" in routes
    assert ".accessibilityAddTraits(.isTabBar)" in tabs


def test_the_requests_badge_is_the_webs():
    # (Phase 6) Requests' count on the app's tab bar - since the redesign's R4 dw.css's `.dw.ph .tabbar .count`: the
    # look's count (DWCount - .count's purple, its mono words, square on the phone) laid over the bar's own colour, so
    # it is opaque, its left edge 9 right of the tab's centre and its top 1 above the tab's
    look = _phone_look()
    assert look.css(".count", "background") == "rgba(168, 85, 247, 0.16)"
    assert look.css(".count", "border") == "rgba(192, 132, 252, 0.4)" and look.css(".count", "border-radius") == "0"
    assert look.css(".tabbar .count", "position") == "absolute" and look.css(".tabbar .count", "left") == "50%"
    tabs = (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    badge = tabs[tabs.index("private struct TabBadge"):]
    badge = badge[:badge.index("\n}\n")]
    assert f"private static let right: CGFloat = {px(look.css('.tabbar .count', 'margin-left')):g}\n" in badge
    assert f"private static let up: CGFloat = {-px(look.css('.tabbar .count', 'top')):g}\n" in badge
    for drawn in ("DWCount(count: count)", ".background(DWPalette.tabBarFace, in: DWCorners.chipShape)",
                  "box[.leading] - Self.right", "box[.top] + Self.up", ".accessibilityHidden(true)"):
        assert drawn in badge, drawn
    assert not re.search(r"(?<![\w.])(Palette|Corners)\.", badge)
    count = (APP / "Look" / "DWChip.swift").read_text(encoding="utf-8")
    count = count[count.index("struct DWCount"):]
    for drawn in ("DWPalette.acct", "DWPalette.countFill", "DWPalette.countEdge", "DWCorners.chipShape"):
        assert drawn in count, drawn
    # over the tab, on Requests' button alone, and read in its label
    button = tabs[tabs.index("private struct AppTabButton"):tabs.index("private struct TabBadge")]
    assert ".overlay(alignment: .top) {\n                if !badge.isEmpty { TabBadge(count: badge) }" in button
    assert 'tab == .requests ? RequestWords.badgeText(requests.badgeCount) : ""' in tabs
    assert "tab == .requests ? RequestWords.badgeLabel(tab.title, requests.badgeCount) : tab.title" in tabs
    assert ".accessibilityLabel(spoken)" in tabs



def gradient(css: str) -> list[tuple[int, int, int, float]]:
    """A `linear-gradient(to bottom, #a, #b)` token's two colours, top first."""
    found = re.fullmatch(r"linear-gradient\(to bottom,\s*(#[0-9a-fA-F]{6}),\s*(#[0-9a-fA-F]{6})\)", css)
    assert found, css
    return [hex_colour(found.group(1)), hex_colour(found.group(2))]


def test_the_sources_sheet_is_drawn_in_the_webs_colours():
    # (Phase 6, slice 2) a source's card and the store line's box (.app-source, .app-store-box): --dw-card under a
    # --dw-border edge, the best match's --dw-best; the speed's bars --dw-bar-green and --dw-bar-grey; a signal under 40
    # and a red edition word STYLE.md's red badge; the facts' labels --dw-text-label-color
    assert palette_rgb("card") == hex_colour(token(THEME_CSS, "dw-card"))[:3]
    assert palette_rgb("best") == hex_colour(token(THEME_CSS, "dw-best"))[:3]
    assert palette_rgb("label") == hex_colour(token(THEME_CSS, "dw-text-label-color"))[:3]
    palette = (APP / "Shared" / "Palette.swift").read_text(encoding="utf-8")
    for name, css in (("barGreen", "dw-bar-green"), ("barGrey", "dw-bar-grey")):
        top, bottom = gradient(token(THEME_CSS, css))
        declared = palette[palette.index(f"static let {name} = LinearGradient("):]
        declared = declared[:declared.index("startPoint:")]
        drawn = [tuple(int(part, 16) for part in found)
                 for found in re.findall(r"Color\(red: 0x([0-9A-F]{2}) / 255, green: 0x([0-9A-F]{2}) / 255, "
                                         r"blue: 0x([0-9A-F]{2}) / 255\)", declared)]
        assert drawn == [top[:3], bottom[:3]], name
    assert token(THEME_CSS, "dw-badge-red-bg") == "rgba(248, 113, 113, 0.14)"
    assert token(THEME_CSS, "dw-badge-red-border") == "rgba(252, 165, 165, 0.3)"
    assert "static let dangerFill = Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255).opacity(0.14)\n" in palette
    assert "static let dangerEdge = Color(red: 252 / 255, green: 165 / 255, blue: 165 / 255).opacity(0.3)\n" in palette
    # and drawn where the web draws them - (the redesign, slice R7 - notes/ios.md "The redesign, slice R7: Search, Get
    # and Sources (2026-11-25)") a card as iSources.dc.html draws it now, in the look's colours: a PhoneCard, flat;
    # the speed green when measured, what's missing in amber - and no speed bar, which neither drawing has
    #? (V3c's removal) the Mac's box (the card's face on the line's edge, the best match's the accent's) gone: no Mac
    #? path has drawn a card since S2, the Mac table's rows in their place
    card = (APP / "Get" / "SourceCardView.swift").read_text(encoding="utf-8")
    assert "DWCorners.boxShape" not in card and "Platform.mac" not in card
    for drawn in ("PhoneCard {", "DWPalette.greenText", "DWPalette.amberText",
                  "DWButtonStyle(kind: best ? .pri : .normal, size: .small)"):
        assert drawn in card, drawn
    assert "SpeedBar" not in card and not re.search(r"(?<![\w.])Palette\.", card)
    # (the panel review's R19) and the store line in the look's colours as the cards are: on the Mac Get.dc.html's box,
    # the card's face on the line's edge; held in green; Join and Add the look's buttons, faded to the look's off while
    # waiting on deadwax; the error in the red chip's words (tests/test_ios_get_look.py)
    box = (APP / "Get" / "StoreLineView.swift").read_text(encoding="utf-8")
    for drawn in (".background(DWPalette.card, in: DWCorners.boxShape)",
                  ".overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))", "DWPalette.greenText",
                  ".opacity(phase == .busy ? DWPalette.off : 1)", ".foregroundStyle(DWPalette.redChipText)"):
        assert drawn in box, drawn
    assert not re.search(r"(?<![\w.])Palette\.", box) and "SecondaryPill" not in box

def test_the_play_bar_is_the_tab_bars_top():
    # 15 Nov, James: "merge the play bar with the bottom bar so it doesn't look like it's floating", "opaque the whole
    # way", "get rid of the skip forward button", "let's make sure the play/pause isn't right up against the edge". The
    # mini player is drawn by AppTabBar alone, on its opaque fill rather than as a card of material over the pages, with
    # Play/Pause its only button: 48 pt, 12-16 pt from the edge. VoiceOver's actions are the bar's way to skip.
    tabs = (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    mini = (APP / "Player" / "MiniPlayerView.swift").read_text(encoding="utf-8")
    bar = tabs[tabs.index("struct AppTabBar"):tabs.index("private struct AppTabButton")]
    assert "MiniPlayerView()" in bar
    assert sum(path.read_text(encoding="utf-8").count("MiniPlayerView()") for path in APP.rglob("*.swift")) == 1
    assert "Material" not in mini and "Corners.card" not in mini
    assert "forward.fill" not in mini and "backward.fill" not in mini
    # (R4) dw.css's .mini: 60 tall, Play/Pause's target 48 with 12 past it, on the bar's own ground
    look = _phone_look()
    assert look.css(".mini", "height") == "60px" and look.css(".mini .key.big", "width") == "48px"
    assert look.css(".mini", "padding-right") == "12px"
    assert "private static let height = CGFloat(PhoneLook.mini)\n" in mini
    assert "private static let button = CGFloat(PhoneLook.miniPlay)\n" in mini
    assert "private static let edge = CGFloat(PhoneLook.miniTrail)\n" in mini
    assert ".background { PhoneMiniGround() }" in mini
    assert "Button(PlayerWords.nextSong) { player.next() }" in mini
    assert "Button(PlayerWords.previousSong) { player.songBefore() }" in mini
    # after review: one drag takes the bar, never a touch that hasn't moved, so every tap is the cover's, the title's or
    # Play/Pause's; the line is drawn only, nothing over the page above the bar takes a touch; VoiceOver's order is set
    assert mini.count("DragGesture(") == 1 and "DragGesture(minimumDistance: PlayBar.decideAfter" in mini
    assert ".highPriorityGesture(drag)" in mini and "minimumDistance: 0" not in mini
    line = mini[mini.index("private struct SeekLine"):]
    assert ".allowsHitTesting(false)" in line and "gesture" not in line.lower()
    for priority in (3, 2, 1):
        assert f".accessibilitySortPriority({priority})" in mini


def test_the_bars_run_smooth_only_while_the_song_plays():
    # 15 Nov, James: "Can we make the progress bar smooth instead of updating every half second?" The seek line's part
    # played and Now Playing's bar (and its clocks) are drawn from a timeline of frames, 30 a second at most, that stops
    # unless the song plays - paused, loading, under a finger, for the play bar with Now Playing over it, and (review)
    # for Now Playing's bar unseen, on the turntable or under a sheet - and then they show shownPosition, as before.
    # Between the ticker's readings they carry the last one on (Core's PlayClock), the engine not asked, and (review)
    # through a wait - loading to play - they stand where they drew; the ticker and all it drives are as they were;
    # VoiceOver's value stays on shownPosition.
    model = (APP / "Models" / "PlayerModel.swift").read_text(encoding="utf-8")
    mini = (APP / "Player" / "MiniPlayerView.swift").read_text(encoding="utf-8")
    scrubber = (APP / "Player" / "ScrubberView.swift").read_text(encoding="utf-8")
    clock = (REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "PlayClock.swift").read_text(encoding="utf-8")
    assert "public static let frame = 1.0 / 30\n" in clock
    assert "var barsRun: Bool { isPlaying && !isLoading }" in model
    reading = model[model.index("func barPosition(at now: Double) -> Double {"):]
    reading = reading[:reading.index("\n    }\n")]
    assert "guard barsRun || barsWait, let smooth, smooth.entry == heardEntry else { return shownPosition }" in reading
    assert "private var barsWait: Bool { isPlaying && isLoading }" in model
    assert "PlayClock.shown(smooth, now: now)" in reading and "link" not in reading
    # the ticker: still twice a second, still driving the plays, Repeat's top-up, resume and the pace from `position`
    assert "Timer(timeInterval: 0.5, repeats: true)" in model
    tick = model[model.index("    private func tick() {"):]
    tick = tick[:tick.index("\n    }\n")]
    for kept in ("measurePace()", "reporter.tick(position: position, duration: duration)",
                 "controller?.tick(heard: reporter.heard, length: length)", "resuming?.position(position)",
                 "if !isPlaying { stopTicking() }"):
        assert kept in tick
    assert "smooth = PlayClock.reading(entry: at.key, seconds: at.seconds, at: now, rate: speed, shown: before)" in tick
    # stopped: a wait holds the reading where the bars drew (PlayClock.held), a pause drops it
    assert "if !barsRun {\n            smooth = barsWait ? smooth.map" in tick and "PlayClock.held(reading, now: now)" in tick
    # a speed restart's wait, past its hold, with no tick to say so: held there too, never dropped; a speed sent while
    # they wait leaves it held
    assert "if let reading = self.smooth { self.smooth = PlayClock.held(reading, now: now) }" in model
    assert "self.smooth = nil" not in model and "if barsRun, let reading = smooth {" in model
    for view, runs, timelines in ((mini, "let runs = player.barsRun && held == nil && !navigation.nowPlayingShown", 1),
                                  (scrubber, "let runs = visible && player.barsRun && held == nil", 2)):
        assert runs in view
        assert view.count("TimelineView(.animation(minimumInterval: PlayClock.frame, paused: !runs))") == timelines
        assert "let shown = Scrub.shownTime(held, position: player.shownPosition, length: length)" in view
        assert ".accessibilityValue(PlayerWords.scrubberValue(shown: shown, length: length))" in view
        # the frames' value is drawn inside the timeline alone
        assert view.count("player.barPosition(at: Monotonic.seconds())") == 1
        assert view.index("TimelineView(") < view.index("player.barPosition(")
    # the seek line's timeline holds its fill alone; the scrubber's clocks are redrawn only when their words change
    fill = mini[mini.index("TimelineView("):]
    assert fill.index("Rectangle().fill(DWPalette.seekFill)") < fill.index("}")
    # (review) the scrubber's two hold its fill and its clocks alone - the track and the touch outside them - and it
    # runs only while it can be seen: Now Playing's flag, the turntable's look and the sheets over it
    # (R4b) the track sunken, its fill the meter's (tests/test_ios_now_playing_look.py)
    order = [scrubber.index(part) for part in ("DWCorners.meterShape\n", "TimelineView(",
                                               "DWCorners.meterFillShape.fill(DWPalette.meterFill)", ".gesture(press(",
                                               "ScrubberClocks(elapsed:")]
    assert order == sorted(order)
    second = scrubber.index("TimelineView(", order[1] + 1)
    assert order[3] < second < order[4]
    assert scrubber.count("drawn(held, length: length)") == 2
    assert "let visible: Bool" in scrubber
    now_playing = (APP / "Player" / "NowPlayingView.swift").read_text(encoding="utf-8")
    assert "ScrubberView(visible: !turntable && !sheetOver)" in now_playing
    #? (R3) the one sheet (the Queue, Info, the EQ), Add to a playlist and the cover full screen
    assert "private var sheetOver: Bool { sheetUp || playlistPick != nil || viewing != nil }" in now_playing
    assert "private struct ScrubberClocks: View, Equatable" in scrubber and ".equatable()" in scrubber
    assert "PlayerWords.elapsed(shown: time)" in scrubber and "PlayerWords.remaining(shown: time, length: length)" in scrubber
    # the lyrics keep their own clock
    assert "player.clock()" in (APP / "Player" / "LyricsView.swift").read_text(encoding="utf-8")


def _flat(code):
    return re.sub(r"\s+", " ", code)


def _braced(text, opening):
    """What the brace at `opening` holds, up to its own closing brace."""
    depth = 0
    for at in range(opening, len(text)):
        depth += {"{": 1, "}": -1}.get(text[at], 0)
        if depth == 0:
            return text[opening + 1:at]
    raise AssertionError(text[opening:opening + 80])


def _toolbar_contents(code):
    """Every piece of toolbar content in one file's bare code: what a `toolbar { }` or `.flatToolbar { }` holds, the body
    of a `@ToolbarContentBuilder` var or func, and the body of a struct that is ToolbarContent - never a
    `@ToolbarContentBuilder` parameter's function (FlatToolbar's own, a view, asks the version of the view)."""
    found = []
    for match in re.finditer(r"(?:\btoolbar|\.flatToolbar) \{", code):
        found.append(_braced(code, match.end() - 1))
    for match in re.finditer(r"@ToolbarContentBuilder\s+(?:(?:private|fileprivate)\s+)?(?:var|func)\b[^{]*\{", code):
        found.append(_braced(code, match.end() - 1))
    for match in re.finditer(r"\bstruct \w+(?:<[^>]*>)?: ToolbarContent \{", code):
        found.append(_braced(code, match.end() - 1))
    return found


def test_the_librarys_root_hides_ioss_bar_and_draws_its_own_row():
    # 1 Dec (notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1 Dec)"): James's app froze on open.
    # Time Profiler on ios 0c98105c: 10,771 main-thread samples in one CA::Transaction::commit - a layout pass without
    # end, in the pager's scrollPosition (ScrollViewCommitMutation, findClosestSubview) and containerRelativeFrame, under
    # iOS's visible navigation bar (_edgeInsetsForChildViewController) - where 27 Nov (e7ff4136) had put the Library's
    # top, Find, the switch and the ••• as the bar's items (LibraryBar). Under a hidden bar the pager had never looped. So
    # the phone's Library root hides iOS's bar again and draws its own row (LibraryTop) in the bar's faces; the pages
    # pushed over it keep iOS's bar and their titles; the Mac is as it was.
    look = _phone_look()
    sources = {path.relative_to(APP).as_posix(): path.read_text(encoding="utf-8") for path in APP.rglob("*.swift")}
    library = look.bare(sources["Library/LibraryView.swift"])
    top = look.bare(sources["Library/LibraryTop.swift"])
    # the pages that hide the navigation bar: the Library's root (both devices) and the Mac's side panel's four (Info's
    # and the Queue's without a sheet, the dock's pushed pages, and - R17 - the EQ's root there, EQScreen's `top`)
    hiding = sorted(name for name, text in sources.items() if ".toolbar(.hidden, for: .navigationBar)" in text)
    assert hiding == ["EQ/EQScreen.swift", "Info/InfoView.swift", "Library/LibraryView.swift", "Player/MacPanels.swift",
                      "UpNext/UpNextScreen.swift"], hiding
    # ...and no other way of hiding it anywhere: `.toolbar(.hidden)` with no bar named (all of them), the visibility
    # modifier, the bar among several, the old navigationBarHidden
    other = re.compile(r"\.toolbar\(\.hidden\)|toolbarVisibility\(\s*\.hidden|for: [^)]*\.navigationBar\s*,|"
                       r"for: [^)]*,\s*\.navigationBar|navigationBarHidden\(|\.toolbar\(removing:")
    assert not [name for name, text in sources.items() if other.search(look.bare(text))]
    for name, sheet in (("Info/InfoView.swift", "if let sheet {"), ("UpNext/UpNextScreen.swift", "if let sheet {")):
        code = look.bare(sources[name])
        hidden = code.index(".toolbar(.hidden, for: .navigationBar)")
        opened = code.rindex(sheet, 0, hidden)
        assert "} else {" in code[opened:hidden], name
    assert "DockBackTop" in sources["Player/MacPanels.swift"]
    # the Library's root hides it twice - the Mac's half, as it was, and the phone's - and the phone's path once
    phone = look.phone_path(library)
    assert library.count(".toolbar(.hidden, for: .navigationBar)") == 2
    assert phone.count(".toolbar(.hidden, for: .navigationBar)") == 1
    mac_top = library[library.index("if Platform.mac {", library.index("private func top(over pages:")):]
    assert mac_top.index(".toolbar(.hidden, for: .navigationBar)") < mac_top.index(
        "} else {\n            VStack(spacing: 0) {\n                LibraryTop(")
    # the phone's: the row (LibraryTop, come down `rowRoom` inside itself), then the pages - the banner, then the pager -
    # one stack TOP-aligned in the root's whole height (minHeight 0: never grown past its room, so never centred up
    # past the top), the top safe area ignored (SwiftUI's was the short one: the row's place is the window's reading
    # alone), iOS's bar hidden
    drawn = _flat(phone[phone.index("private func top(over pages:"):phone.index("private var rowRoom:")])
    assert ("VStack(spacing: 0) { LibraryTop(finding: finding, findLabel: findPrompt(shownPage), openFind: { openFind() }, "
            "pages: words, above: rowRoom) { findField(shownPage) } switcher: { switcher(order) } more: { more(albums: "
            "list, can: can) } pages } .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top) "
            ".ignoresSafeArea(.container, edges: .top) .toolbar(.hidden, for: .navigationBar)") in drawn, drawn
    assert "alignment: .center" not in drawn and ".safeAreaInset(edge: .top" not in library
    # the pages as they were: the banner over the pager, the pager's own code untouched (its scrollPosition, its
    # containerRelativeFrame, its phase and the settled page), titled for the Back of what is pushed over it
    pager = phone[phone.index("private func pager(albums: AlbumList)"):phone.index("private func pageView(")]
    assert ".showsOfflineBanner()" not in pager
    order = [pager.index(part) for part in ("let pages = VStack(spacing: 0) {", "OfflineBanner()",
                                             "ScrollView(.horizontal)", ".containerRelativeFrame([.horizontal, .vertical])",
                                             ".scrollPosition(id: $scrolled, anchor: .center)",
                                             ".pagerPhase(moving: $paging, settled: settled)",
                                             "return top(over: pages,", ".navigationTitle(")]
    assert order == sorted(order)
    # no bar of the Library's own any more: no LibraryBar, no item of it, nothing of a toolbar in the row
    for name, text in sources.items():
        assert not re.search(r"\bLibraryBar(?:Item)?\b", look.bare(text)), name
    for part in ("toolbar", "Toolbar", "sharedBackgroundVisibility", "#available", "navigationBarTitleDisplayMode"):
        assert part not in top, part
    # the faces the bar gave them, kept: Find's glyph and the •••'s bare (PhoneCircleStyle - no circle, no glass), the
    # switch DWSegmented large, the row capped at xxxLarge
    find = top[top.index("struct LibraryFindButton: View {"):top.index("private struct LibraryTopRow")]
    assert ".buttonStyle(PhoneCircleStyle())" in find and "Image(systemName: " in find
    assert sources["Library/LibraryTop.swift"].count('Image(systemName: "magnifyingglass")') == 1
    more = library[library.index("private func more("):library.index("private func menuItem(")]
    assert ".menuStyle(.button)\n        .buttonStyle(PhoneCircleStyle())" in more
    assert "spoken: LibrarySwitchWords.switchLabel, large: true)" in library
    row = top[top.index("struct LibraryTop<"):top.index("struct LibraryFindButton: View {")]
    assert ".accessibilityElement(children: .contain)" in row and row.count(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)") == 1
    # nothing in the row stops a tap: nothing disabled, nothing out of hit testing
    for code in (row, find, library[library.index("private func switcher("):library.index("private func more(")], more):
        assert ".allowsHitTesting(false)" not in code and not re.search(r"\.disabled\((?!!item\.enabled)", code), code[:80]
    # and the version is never asked inside toolbar content, anywhere in the app: an `if #available` there is
    # ToolbarContentBuilder's buildLimitedAvailability, iOS 17.5 in the SDK - a crash on 17.0-17.4 that swiftc doesn't
    # flag (FlatToolbar.swift asks it of the view)
    contents = {name: _toolbar_contents(look.bare(text)) for name, text in sources.items()}
    assert sum(len(found) for found in contents.values()) >= 30
    assert not [name for name, found in contents.items() for content in found if "#available" in content]
    # dressed as the page: no toolbar background or edge effect set anywhere in the app
    for name, text in sources.items():
        assert not re.search(r"\.toolbarBackground|scrollEdgeEffect|UINavigationBarAppearance|shadowImage",
                             look.bare(text)), name
    # what reaches the top edge (any ignore but the bottom's alone) is a fill - or, the phone's Library stack alone, a
    # stack whose row comes down by the window's reading: the row's own page black (LibraryTop's background), the
    # phone's root ground (libraryGround: the page's black, and the window's reader, which draws nothing), RootView's
    # background, Now Playing's black and its blurred cover, MainTabs's clear reader of the screen's layout, and the
    # sheets' grounds - a new one must be a fill too, or keep its content in the safe area
    assert top.count("ignoresSafeArea") == 2
    assert ".background {\n            Palette.page\n                .ignoresSafeArea(.container, edges: .top)\n" in top
    ground = _flat(top[top.index("func libraryGround("):top.index("struct LibraryWindowTop")])
    assert "background { ZStack { DWPalette.page LibraryWindowTop(read: read) } .ignoresSafeArea() }" in ground
    assert library.count("ignoresSafeArea") == 1 and "alignment: .top) .ignoresSafeArea(.container, edges: .top)" in drawn
    design = (REPO / "ios" / "design" / "dw.css").read_text(encoding="utf-8")
    assert re.search(r"^\.dw\.ph \{ background: #000;", design, re.M)
    assert palette_rgb("page") == (0, 0, 0)
    reaching = {}
    for name, text in sources.items():
        for line in text.splitlines():
            if ".ignoresSafeArea(" in line and "edges: .bottom" not in line:
                reaching[name] = reaching.get(name, 0) + 1
    # The cover full screen's two (notes/ios.md "The cover, full screen"): its black ground, a fill, and the zoomed
    # picture, edge to edge as Photos' is, with the status bar hidden - its ✕ keeps to the safe area.
    # Edit album's cover full screen, from Compare covers (Phase 8, slice 1): its black ground alone, a fill - the
    # picture and its Close keep to the safe area. (R20) The page's black, DWPalette.page, not SwiftUI's Color.black.
    # (The Mac redesign, R1) The Mac's desktop frame, laid under the window's title bar for its title strip - the Mac's
    # alone (the iPhone draws MainTabs, never the frame), and its content below the strip.
    # (The redesign, slice R1c's review) The manual search's black, a fill behind its scroll view - under its bar too,
    # so no sheet's grey shows there; its fields keep to the safe area. (U8c) Gone with its sheet: the boxes are on
    # Requests itself.
    # (R14) People's sheets' ground (PeopleSheetPage), as the manual search's: a fill behind its scroll view.
    # (R18) The panel review's sheets' ground (SheetPage: Add to a playlist, New playlist), the same: a fill behind its
    # scroll view, its parts keeping to the safe area.
    # (1 Dec) The Library's two in LibraryTop.swift (the row's black, the root's ground) and its stack in LibraryView.
    assert reaching == {"Library/LibraryTop.swift": 2, "Library/LibraryView.swift": 1, "Root/RootView.swift": 1,
                        "Player/NowPlayingView.swift": 2, "Root/MainTabs.swift": 1, "Player/CoverViewer.swift": 2,
                        "Edit/ReleasePage.swift": 1, "Root/DesktopFrame.swift": 1,
                        "Manage/PeopleSheets.swift": 1, "Shared/SheetLook.swift": 1}, reaching
    sheet = sources["Shared/SheetLook.swift"]
    assert [line.strip() for line in sheet.splitlines() if "ignoresSafeArea" in line] == [
        ".background(SheetLook.ground.ignoresSafeArea())"]
    full = sources["Edit/ReleasePage.swift"]
    full = full[full.index("struct FullCoverView"):]
    assert "ZStack {\n            DWPalette.page.ignoresSafeArea()\n" in full and full.count("ignoresSafeArea") == 1
    viewer = sources["Player/CoverViewer.swift"]
    assert "Palette.page\n                .opacity(ground)\n                .ignoresSafeArea()\n" in viewer
    assert "onDrag: held, onClose: close)\n                .ignoresSafeArea()\n" in viewer
    assert ".statusBarHidden(true)" in viewer
    close = viewer[viewer.index("CoverCloseButton(action: close)\n"):viewer.index(".statusBarHidden(true)")]
    assert "ignoresSafeArea" not in close
    tabs = sources["Root/MainTabs.swift"]
    assert "Color.clear\n                .ignoresSafeArea()\n                .onGeometryChange(" in tabs
    now_playing = sources["Player/NowPlayingView.swift"]
    assert "Color.black.ignoresSafeArea()" in now_playing
    backdrop = now_playing[now_playing.index("private struct Backdrop"):]
    assert ".ignoresSafeArea()" in backdrop and "CoverImage(" in backdrop
    #? (the panel review's R19) the sign-in's ground the page's, a fill, not the system's
    assert ".background((Platform.mac ? DWPalette.bg : DWPalette.page).ignoresSafeArea())" in sources["Root/RootView.swift"]


def test_the_librarys_row_is_placed_by_the_window_one_way():
    # (1 Dec) The row comes down by Core's LibraryTopRoom padding - max(0, the window's top inset - where the Library's
    # container stands in its window) - and that value flows ONE way: window -> reading -> padding. What is read is a
    # UIKit view in the root's full-bleed ground (LibraryWindowTop in libraryGround, the page's fill's own layer - never
    # the row, nor anything in it), in its own window (never KeyWindow); it is read on the main loop's next turn, never
    # inside UIKit's layout pass (26 Nov's freeze wrote state there), told on only when it changed, and held while
    # anything is presented. The padding is applied inside the row, never to the ground: nothing it moves is read. So
    # nothing can loop. Not to come back: TopProbe on the row, TopClearance's kept/held/settled rules, Stillness, Debug's
    # old Top line, appPresentationGone.
    look = _phone_look()
    core = REPO / "ios" / "DeadwaxKit"
    assert not (core / "Sources" / "DeadwaxCore" / "TopClearance.swift").exists()
    assert not (core / "Tests" / "DeadwaxCoreTests" / "TopClearanceTests.swift").exists()
    swift = {path: look.bare(path.read_text(encoding="utf-8")) for path in (REPO / "ios").rglob("*.swift")}
    for path, code in swift.items():
        for gone in ("TopClearance", "TopProbe", "libraryTop", "Stillness", "appPresentationGone", "barRoom",
                     "barFolds"):
            assert not re.search(rf"\b{gone}\b", code), (path.name, gone)
    app = {path.relative_to(APP).as_posix(): code for path, code in swift.items() if APP in path.parents}
    # the top inset is read in two places: the Mac's desktop frame, for its title strip, and the Library's window reader
    # - and (T1, 10 Dec) a third, the phone's artist page: its scroll view's own top inset, the top its reader sees,
    # read only into the Bool of whether Top Songs' place is above it (TopSongsMark). Nothing it reads is laid out by
    # it: the inset moves no view, so it can't loop
    top_reads = sorted(name for name, code in app.items() if re.search(r"safeAreaInsets\.top|safeAreaInsetsDidChange", code))
    assert top_reads == ["Artist/ArtistView.swift", "Library/LibraryTop.swift", "Root/DesktopFrame.swift"], top_reads
    artist = _flat(app["Artist/ArtistView.swift"])
    assert artist.count("safeAreaInsets") == 1 and artist.count("barInset") == 3
    assert ("onGeometryChange(for: Double.self) { (view: GeometryProxy) -> Double in Double(view.safeAreaInsets.top) } "
            "action: { (now: Double) -> Void in barInset = now }") in artist
    assert "TopSongsMark(top: barInset) { (above: Bool) -> Void in topAbove = above }" in artist
    top = app["Library/LibraryTop.swift"]
    library = app["Library/LibraryView.swift"]
    view = library[:library.index("extension LibraryView where Desk == EmptyView")]
    row = top[top.index("struct LibraryTop<"):top.index("struct LibraryFindButton: View {")]
    reader = top[top.index("struct LibraryWindowTop: UIViewRepresentable {"):]
    # the reader is made in one place, the root's ground - in the same layer as the page's fill, full bleed (every safe
    # area ignored, the keyboard's too) - and that ground is put on the root once, on LibraryView's `ZStack { root }`,
    # under every one of the root's moments: never on the row, nor in anything it draws
    assert [name for name, code in app.items() if "LibraryWindowTop" in code] == ["Library/LibraryTop.swift"]
    assert top.count("LibraryWindowTop(") == 1 and "LibraryWindowTop(" not in row
    ground = _flat(look.phone_path(top[top.index("func libraryGround("):top.index("struct LibraryWindowTop")]))
    assert "background { ZStack { DWPalette.page LibraryWindowTop(read: read) } .ignoresSafeArea() }" in ground
    uses = [(name, match.start()) for name, code in app.items() for match in re.finditer(r"\.libraryGround\b", code)]
    assert [name for name, _ in uses] == ["Library/LibraryView.swift"], uses
    # (3 Dec) in the first part of the body's chain (test_ios_library_look.py's
    # test_the_librarys_body_is_one_chain_in_parts_in_its_order holds each part the body's, in order)
    assert view.count("    private var grounded: some View {") == 1
    grounded = view[view.index("    private var grounded: some View {"):view.index("    private var appearing: some View {")]
    assert ("private var grounded: some View { ZStack { root } .libraryGround { (reading: LibraryTopRoom.Reading) -> Void "
            "in took(reading) }") in _flat(grounded)
    assert "libraryGround" not in row and "func libraryGround(" in top
    # the reader's three moments - put in a window, laid out, its safe area changed - each ask for a reading SOON: never
    # one now, inside UIKit's layout pass
    flat_reader = _flat(reader)
    for moment in ("didMoveToWindow", "layoutSubviews", "safeAreaInsetsDidChange"):
        assert f"override func {moment}() {{ super.{moment}() soon() }}" in flat_reader, moment
    assert reader.count("override func ") == 3 and "override func draw" not in reader
    # one reading on the main loop's next turn, however many ask first; one look again while something is presented -
    # `take()` called from those two alone
    assert ("private func soon() { guard !waiting else { return } waiting = true DispatchQueue.main.async { [weak self] "
            "in guard let self else { return } waiting = false take() } }") in flat_reader
    assert ("private func holdOn() { guard !holding else { return } holding = true DispatchQueue.main.asyncAfter("
            "deadline: .now() + Self.lookAgain) { [weak self] in guard let self else { return } holding = false take() } }"
            ) in flat_reader
    assert len(re.findall(r"\btake\(\)", reader)) == 3  # its own func and the two calls
    # the two numbers from its OWN window, never KeyWindow: that window's top inset and where this view's top is in it,
    # taken by Core's rule - nothing out of a window, held under a presentation, told on only where it changed
    assert ("private func take() { guard let window else { return } let taken = LibraryTopRoom.take(windowTop: "
            "Double(window.safeAreaInsets.top), containerTop: Double(convert(bounds, to: nil).minY), presented: "
            "presentedOver(window), last: last) switch taken { case .held: holdOn() case .same: break case "
            ".new(let reading): last = reading read?(reading) } }") in flat_reader
    assert reader.count("read?(") == 1 and "KeyWindow" not in top
    # presented: over the window's root, or by the controller the Library is in
    assert ("private func presentedOver(_ window: UIWindow) -> Bool { if window.rootViewController?."
            "presentedViewController != nil { return true } var responder: UIResponder? = next while let current = "
            "responder { if let controller = current as? UIViewController { return controller.presentedViewController "
            "!= nil } responder = current.next } return false }") in flat_reader
    # drawn as nothing, touched by nothing, passed by VoiceOver
    for part in ("isUserInteractionEnabled = false", "isAccessibilityElement = false", "accessibilityElementsHidden = true",
                 "backgroundColor = .clear"):
        assert part in reader, part
    # Core's rule, pure: the padding of the two numbers, held under a presentation, the same reading not told again
    room = _flat(look.bare((core / "Sources" / "DeadwaxCore" / "LibraryTopRoom.swift").read_text(encoding="utf-8")))
    assert ("public static func padding(windowTop: Double, containerTop: Double) -> Double { max(0, windowTop - "
            "containerTop) }") in room
    assert ("public static func take(windowTop: Double, containerTop: Double, presented: Bool, last: Reading?) -> Taken "
            "{ guard !presented else { return .held } let reading = Reading(windowTop: windowTop, containerTop: "
            "containerTop) return reading == last ? .same : .new(reading) }") in room
    assert "import" not in room.replace("import Foundation", "")
    # what is told on is kept - for the padding and for Debug - and written nowhere else
    flat_view = _flat(view)
    assert ("private func took(_ reading: LibraryTopRoom.Reading) { rowReading = reading debug.libraryRow = reading "
            "if reading.windowTop > 0, reading.windowTop != keptWindowTop { keptWindowTop = reading.windowTop } }"
            ) in flat_view
    assert len(re.findall(r"\browReading\s*=", view)) == 1 and len(re.findall(r"\btook\(", view)) == 2
    assert [name for name, code in app.items() if re.search(r"\blibraryRow\s*=", code)] == ["Library/LibraryView.swift"]
    # the padding: the reading's - before the first, the seed (after App Design's look): the window inset this phone
    # last gave, kept between launches and written only by `took` from a reading, the container taken as at the top -
    # 0 with nothing kept; and used once, as the row's `above`
    assert ("private var rowRoom: CGFloat { let reading = rowReading ?? LibraryTopRoom.seed(keptWindowTop: "
            "keptWindowTop) return CGFloat(reading.map { (reading: LibraryTopRoom.Reading) -> Double in "
            "reading.padding } ?? 0) }") in flat_view
    assert "@AppStorage(LibraryTopRoom.keptKey) private var keptWindowTop: Double = 0" in flat_view
    assert len(re.findall(r"\bkeptWindowTop\s*=(?!=)", view)) == 1  # `took`'s one write
    assert [name for name, code in app.items() if "LibraryTopRoom.keptKey" in code] == ["Library/LibraryView.swift"]
    assert ("public static func seed(keptWindowTop: Double) -> Reading? { guard keptWindowTop.isFinite, keptWindowTop "
            "> 0 else { return nil } return Reading(windowTop: keptWindowTop, containerTop: 0) }") in room
    assert len(re.findall(r"\browRoom\b", view)) == 2 and "above: rowRoom)" in flat_view
    # ...applied inside the row: the row's one top padding, on its stack, before its width and its black - never to the
    # ground, never an offset
    assert len(re.findall(r"\babove\b", row)) == 2 and row.count(".padding(.top") == 1
    tail = _flat(row[row.rindex(".padding(.top, above)"):])
    assert tail.startswith(".padding(.top, above) .frame(maxWidth: .infinity) .background { Palette.page "
                           ".ignoresSafeArea(.container, edges: .top) } }"), tail
    for name, code in (("LibraryTop", top), ("LibraryView", view)):
        assert not re.search(r"\.offset\(|\.position\(|\.alignmentGuide\(|GeometryReader|frame\(in:", code), name
        assert not re.search(r"\.padding\(\s*(?:\.vertical|\[[^\]]*\.top|EdgeInsets\(\s*top)", code), name
        measured = r"\b(?:needs|wide|slot|room|clearance|rowReading|reading)\b"
        for padding in re.findall(r"\.padding\(\s*\.(\w+)\s*,([^)\n]*)\)", code):
            assert padding[0] in ("horizontal", "bottom", "leading", "trailing", "top"), (name, padding)
            assert padding[0] != "top" or (name, padding[1].strip()) == ("LibraryTop", "above"), (name, padding)
            assert not re.search(measured, padding[1]), (name, padding)
    # nothing else in the Library reads a layout: no main-loop waits, notifications, windows or safe areas in the page
    # or the row - the reader's alone - and the row's geometry reads two widths, the page's none
    assert not re.search(r"safeAreaInsets|convert\(|\.minY|\.maxY|UIViewRepresentable|import UIKit|DispatchQueue|"
                         r"NotificationCenter|KeyWindow|\.global|asyncAfter|Timer", view)
    for code in (row, top[top.index("struct LibraryFindButton: View {"):top.index("extension View {")]):
        assert not re.search(r"safeArea|convert\(|\.minY|DispatchQueue|NotificationCenter|asyncAfter", code)
    reads = re.findall(r"\.onGeometryChange\(for: (\w+)\.self\) \{ \((\w+): GeometryProxy\) -> \w+ in\s+(\S+)", top)
    assert len(reads) == 2 and all(kind == "CGFloat" and read == f"{proxy}.size.width" for kind, proxy, read in reads)
    assert top.count(".onGeometryChange(") == 2 and ".onGeometryChange(" not in view
    # nothing presented says a word as it goes - the reader looks for itself
    presenting = (APP / "Shared" / "Presenting.swift").read_text(encoding="utf-8")
    assert "onDismiss: gone(" not in presenting and presenting.count("onDismiss: onDismiss)") == 4
    # Debug's Library Row line, the phone's alone: the two numbers and the padding (LibraryTopRoom.Reading.line)
    debug = (APP / "Models" / "DebugModel.swift").read_text(encoding="utf-8")
    debug_view = (APP / "You" / "DebugView.swift").read_text(encoding="utf-8")
    assert "var libraryRow: LibraryTopRoom.Reading?" in debug and 'HoldoutFact("Top"' not in debug_view
    assert ('if !Platform.mac {\n                HoldoutFact("Row", model.libraryRow?.line ?? "Not read yet")\n'
            '            }') in debug_view
    assert 'HoldoutGroup(legend: "Library") {' in debug_view and 'HoldoutLine("Not asked yet")' in debug_view
    assert ('["window \\(Self.points(windowTop))", "container \\(Self.points(containerTop))", '
            '"down \\(Self.points(padding))"].joined(separator: " \\u{00B7} ")') in _flat(
        (core / "Sources" / "DeadwaxCore" / "LibraryTopRoom.swift").read_text(encoding="utf-8"))
    # MainTabs's home indicator's room is the window's bottom, as before - KeyWindow is its alone
    assert "KeyWindow.safeArea.bottom" in (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    assert [name for name, code in app.items() if "KeyWindow." in code] == ["Root/MainTabs.swift"]


def test_the_switch_folds_under_the_glyphs_by_width_alone():
    # Where the switch's equal segments need more than the room between the two glyphs (Core's LibraryTopFit.folds), it
    # folds onto a row of its own under them, as far in from each edge as they are. Decided from two widths - the row's
    # and what the switch needs across - and nothing else: the window's reading moves the row down, never across. (1
    # Dec) The bar's own fold (barRoom, barFolds - its principal slot read) went with the bar.
    look = _phone_look()
    top = look.bare((APP / "Library" / "LibraryTop.swift").read_text(encoding="utf-8"))
    row = top[top.index("struct LibraryTop<"):top.index("struct LibraryFindButton: View {")]
    flat = _flat(row)
    assert ("private var folds: Bool { wide > 0 && LibraryTopFit.folds(needs: Double(needs), width: Double(wide)) }"
            ) in flat
    assert ("DWSegmentedNeed(words: pages) .onGeometryChange(for: CGFloat.self) { (need: GeometryProxy) -> CGFloat in "
            "need.size.width } action: { (width: CGFloat) -> Void in needs = width }") in flat
    assert (".onGeometryChange(for: CGFloat.self) { (row: GeometryProxy) -> CGFloat in row.size.width } action: { "
            "(width: CGFloat) -> Void in wide = width }") in flat
    # the only state the geometry writes is those two widths, which only VoiceOver's order reads: LibraryTopRow places
    # by its own measure (Core's row and place)
    assert re.findall(r"@State private var (\w+)", row) == ["needs", "wide"]
    assert re.findall(r"action: \{ \(width: CGFloat\) -> Void in (\w+) = width \}", flat) == ["needs", "wide"]
    assert "LibraryTopFit.row(needs: need.width, width:" in _flat(top)
    assert "LibraryTopFit.place(row, find:" in _flat(top)
    switch = _flat(look.bare((REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore" /
                              "LibrarySwitch.swift").read_text(encoding="utf-8")))
    assert "public static func folds(needs: Double, width: Double) -> Bool { needs > room(width: width) }" in switch
    assert "public static func foldedRoom(width: Double) -> Double { width - 2 * PhoneLook.rowSide }" in switch
    for gone in ("barItem", "barGap", "barRoom", "barFolds"):
        assert not re.search(rf"\b{gone}\b", switch), gone
    # VoiceOver reads the row as it is drawn: folded, the two glyphs before the switch under them
    assert ("public static func reading(folds: Bool) -> [Part] { folds ? [.find, .more, .switcher] : "
            "[.find, .switcher, .more] }") in switch


def test_find_opens_under_the_row_and_nothing_follows_it():
    # 26 Nov, James: the magnifying glass "doesn't work", "the entire app freezes"; 27 Nov: "my search button at the top
    # of library still doesn't do anything but change colors". Find's whole path is the tap, LibraryView's own state and
    # the field drawn under the row - nothing measured, nothing written back from a layout. (1 Dec) The row's window
    # reading is the root ground's, which Find neither moves nor reads.
    look = _phone_look()
    library = look.bare((APP / "Library" / "LibraryView.swift").read_text(encoding="utf-8"))
    view = library[:library.index("extension LibraryView where Desk == EmptyView")]
    top = look.bare((APP / "Library" / "LibraryTop.swift").read_text(encoding="utf-8"))
    row = top[top.index("struct LibraryTop<"):top.index("struct LibraryFindButton: View {")]
    # the glyph in the row calls LibraryView's openFind - its @State, its @FocusState
    find = _flat(top[top.index("struct LibraryFindButton: View {"):top.index("private struct LibraryTopRow")])
    assert "Button(action: open) { Image(systemName: \" \") }" in find
    assert "LibraryTopRow { LibraryFindButton(label: findLabel, open: openFind)" in _flat(row)
    phone = look.phone_path(library)
    assert _flat("LibraryTop(finding: finding, findLabel: findPrompt(shownPage), openFind: { openFind() }, pages: words, "
                 "above: rowRoom) { findField(shownPage) } switcher: { switcher(order) } more: { more(albums: list, "
                 "can: can) } pages }") in _flat(phone)
    assert "@State private var finding = false" in library and "@FocusState private var findFocused: Bool" in library
    opening = _flat(library[library.index("private func openFind()"):library.index("private func closeFind()")])
    assert opening.startswith("private func openFind() { if !finding { if reduceMotion { finding = true } else { "
                              "withAnimation(.snappy) { finding = true } } } findFocused = true }"), opening
    # the field drawn under the row while Find is open, focused once it is drawn, its words each page's own
    assert "if finding {\n                find\n                    .padding(.horizontal, LibraryLook.side)" in row
    field = _flat(library[library.index("private func findField("):library.index("private func openFind()")])
    assert ".focused($findFocused)" in field and ".task { findFocused = true }" in field
    assert "TextField(findPrompt(page), text: find(page)," in field
    closing = _flat(library[library.index("private func closeFind()"):library.index("private func clearFind()")])
    assert "findFocused = false clearFind()" in closing and "finding = false" in closing
    # nothing in the row or the page writes state from a layout but the row's two widths, neither of which Find moves;
    # no reading waits for the main loop there, no notification, no timer - the window reader's waits are its own
    for code in (row, view):
        assert "DispatchQueue" not in code and "asyncAfter" not in code and "NotificationCenter" not in code
    assert re.findall(r"\} action: \{ \((\w+): \w+\) -> Void in (\w+) = \1 \}", _flat(top)) == [
        ("width", "needs"), ("width", "wide")]
    assert ".onGeometryChange(" not in library


def test_the_librarys_titles_are_as_they_were():
    # (27 Nov, the review) A pushed page left `.automatic` takes the mode of the page under it: All albums, Downloaded,
    # All artists and All songs, pushed over the root, keep their large titles as before, said - the Mac's `.automatic`
    # as it was. And the root's moments before its pages (the phone's path not yet known, Navidrome being asked, its
    # gate) draw "Library" inline, so a cold start never shows a large title that jumps as the pages come. (1 Dec) Those
    # moments keep iOS's bar - no pager under it - and the pages' root hides it (LibraryTop is its row again).
    look = _phone_look()
    kept = "\n                    .navigationBarTitleDisplayMode(Platform.mac ? .automatic : .large)\n"
    for name, title in (("AlbumsScreen", ".navigationTitle(title(personal: personal).titled)"),
                        ("ArtistsScreen", ".navigationTitle(ArtistWords.title(shownScope, personal: personal).titled)"),
                        ("SongsScreen", ".navigationTitle(SongWords.title(personal: personal).titled)")):
        code = look.bare((APP / "Library" / f"{name}.swift").read_text(encoding="utf-8"))
        pushed = code[code.index("            } else {\n", code.index("if let page {")):]
        pushed = pushed[:pushed.index(".pullToRefresh {")]
        assert title in pushed and pushed.index(title) < pushed.index(kept.strip()), name
        assert kept in pushed and code.count("navigationBarTitleDisplayMode") == 1, name
    library = look.bare((APP / "Library" / "LibraryView.swift").read_text(encoding="utf-8"))
    root = library[library.index("@ViewBuilder private var root: some View {"):library.index("private var gate:")]
    flat = re.sub(r"\s+", " ", root)
    assert "case nil: Color.clear .navigationTitle(\" \") .libraryRootTitle() .showsOfflineBanner()" in flat
    assert (".accessibilityLabel(NavidromeGate.connecting) .frame(maxWidth: .infinity, maxHeight: .infinity) "
            ".libraryRootTitle() .showsOfflineBanner()") in flat
    gate = library[library.index("struct NavidromeGateView"):]
    assert ".navigationTitle(\"       \")\n        .libraryRootTitle()\n        .pullToRefresh {" in gate
    assert ("func libraryRootTitle() -> some View {\n        navigationBarTitleDisplayMode(Platform.mac ? .automatic : "
            ".inline)\n    }") in library
    assert library.count(".libraryRootTitle()") == 3


def test_the_greys_read_on_black():
    # 26 Nov, James: "legibility isn't great with some of this purple and grey on black" - and, asked, "Lift the greys
    # only". The new look's greys for words all passed WCAG's 4.5:1 on the phone's black (t3 6.6, the tab bar's 6.2), but
    # read faint at its small sizes, so each is lifted to at least 8.5:1 - every one at or above where t2, the brightest,
    # was - keeping its tint and the order t2, label, t3, then the tab bar's unchosen tabs. The purple is as it was. The
    # canvas copy (ios/design/dw.css) says the same, and the Mac, on the same palette, lifts with it.
    def wcag(hex_value: str) -> float:
        def channel(c: int) -> float:
            v = c / 255
            return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
        r, g, b = (int(hex_value[i:i + 2], 16) for i in (0, 2, 4))
        return (0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b) + 0.05) / 0.05

    source = (APP / "Look" / "DWPalette.swift").read_text(encoding="utf-8")

    def dw(name: str) -> str:
        found = re.search(rf"static let {name} = hex\(0x([0-9a-f]{{6}})\)", source)
        assert found, name
        return found.group(1)

    assert dw("page") == "000000"
    greys = {name: dw(name) for name in ("t2", "label", "t3", "tabItemText")}
    assert greys == {"t2": "bcbccf", "label": "b0b0c4", "t3": "a8a8bc", "tabItemText": "a6a6b8"}
    ratios = {name: wcag(value) for name, value in greys.items()}
    assert all(ratio >= 8.5 for ratio in ratios.values()), ratios
    assert ratios["t2"] > ratios["label"] > ratios["t3"] > ratios["tabItemText"], ratios
    assert all(value[0:2] == value[2:4] and int(value[4:6], 16) > int(value[0:2], 16) for value in greys.values())
    css = (REPO / "ios" / "design" / "dw.css").read_text(encoding="utf-8")
    for name in ("t2", "t3", "label"):
        assert f"  --{name}: #{greys[name]};\n" in css, name
    assert _phone_look().css(".tabbar > a", "color") == "#" + greys["tabItemText"]
    # the purple left as drawn
    assert dw("acc") == "c084fc" and "  --acc: #c084fc;\n" in css


def test_the_tab_bar_comes_down_into_the_home_indicators_room():
    # 15 Nov, James: "there might be a little too much space below the bottom tab bar". The bar runs to the screen's edge
    # itself, its play bar and tabs padded off it by Core's TabBarFoot (20 on a Face ID iPhone, where they stood on the
    # home indicator's whole 34; 6 with a Home button); the pages' room is the bar over the home indicator's, so nothing
    # sits under it; the keyboard is as it was.
    tabs = (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    foot = (REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "TabBarFoot.swift").read_text(encoding="utf-8")
    assert "public static let drop = 14.0\n" in foot and "public static let least = 6.0\n" in foot
    bar = tabs[tabs.index("struct AppTabBar"):tabs.index("private struct AppTabButton")]
    body = bar[bar.index("var body: some View {"):]
    order = [body.index(part) for part in ("measured(height)", ".padding(.bottom, CGFloat(TabBarFoot.below(home: home)))",
                                           ".background {", ".dynamicTypeSize(...DynamicTypeSize.xxxLarge)",
                                           ".ignoresSafeArea(.container, edges: .bottom)\n    }")]
    assert order == sorted(order)
    assert ".environment(\\.tabBarRoom, keyboardUp ? 0 : CGFloat(TabBarFoot.room(content: barHeight, home: home)))" in tabs
    assert "AppTabBar(home: home)" in tabs and "barHeight = height" in tabs
    # the window's bottom safe area, never a view's (which counts the keyboard): KeyWindow's. (18 Nov) The app's own
    # window: the scene's key window when it is one of the app's, the scene in front first, else the first of the app's
    # that shows - never iOS's keyboard or text effects windows over it (above a normal window's level), and never
    # `windows.first` whatever it is
    assert "KeyWindow.safeArea.bottom" in tabs
    key_window = (APP / "Shared" / "KeyWindow.swift").read_text(encoding="utf-8")
    assert "if let key = scene.keyWindow, isApps(key) { return key }" in key_window
    assert "scene.windows.first(where: { (window: UIWindow) -> Bool in isApps(window) })" in key_window
    assert "window.windowLevel == .normal && !window.isHidden && window.rootViewController != nil" in key_window
    assert "case .foregroundActive: return 0" in key_window and "?? windows.first" not in key_window
    assert "window?.safeAreaInsets ?? .zero" in key_window
    # (review) read again whenever SwiftUI lays the screen out anew, never only when the body happens to be
    assert "@State private var home: CGFloat = 0" in tabs and tabs.count("home = Self.windowHome()") == 2
    assert ".onGeometryChange(for: [CGFloat].self)" in tabs
    assert "[proxy.size.width, proxy.size.height, proxy.safeAreaInsets.bottom]" in tabs
    # the keyboard: the bar under it, the pages making no room meanwhile
    assert ".ignoresSafeArea(.keyboard, edges: .bottom)" in tabs and "keyboardUp = true" in tabs


def test_the_transport_and_the_librarys_icon_have_actual_corners():
    # 15 Nov, James: "Actual corners. The pause, skip buttons, etc. ... Even the library icon should be a bit more square."
    # SF Symbols' play, pause, forward and backward are rounded, so each place draws SharpGlyph's sharp-cornered shapes
    # instead (Core: measured from the symbols, at their weight - SharpGlyphTests), in the frame of the symbol it
    # replaced (hidden, as the template); the Library's tab its squared stack. No transport symbol is named anywhere in
    # the app now - only Core's templates; the other tabs keep their SF Symbols.
    core = (REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore" / "SharpGlyph.swift").read_text(encoding="utf-8")
    for template in ('"play.fill"', '"pause.fill"', '"forward.fill"', '"backward.fill"', '"square.stack.fill"'):
        assert template in core
    glyphs = (APP / "Shared" / "SharpGlyphs.swift").read_text(encoding="utf-8")
    assert "Image(systemName: glyph.template)\n            .hidden()" in glyphs
    assert ".animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: playing)" in glyphs
    left = [f"{name}:{number}" for name, number, code in app_code()
            if re.search(r'"(play|pause|forward|backward)(\.fill|\.end\.fill|\.end)?"', code)]
    assert not left, left
    places = {"Player/MiniPlayerView.swift": "PlayPauseGlyph(playing: player.isPlaying)",
              "Player/NowPlayingView.swift": "PlayPauseGlyph(playing: player.isPlaying)",
              "Album/AlbumHero.swift": "SharpSymbol(.play)", "Requests/RequestCards.swift": "SharpSymbol(.play)",
              "Search/SearchScreen.swift": "SharpSymbol(.play)", "You/DebugView.swift": "PlayPauseGlyph("}
    for name, drawn in places.items():
        assert drawn in (APP / name).read_text(encoding="utf-8"), name
    now_playing = (APP / "Player" / "NowPlayingView.swift").read_text(encoding="utf-8")
    assert "SharpSymbol(.previous)" in now_playing and "SharpSymbol(.next)" in now_playing
    # the Large Content Viewer keeps an image of each
    mini = (APP / "Player" / "MiniPlayerView.swift").read_text(encoding="utf-8")
    assert "Image(uiImage: (player.isPlaying ? SharpGlyph.pause : SharpGlyph.play).image)" in mini
    tabs = (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    button = tabs[tabs.index("private struct AppTabButton"):]
    assert "SharpSymbol(sharp)" in button and ".symbolVariant(.fill)" in button and "Image(uiImage: sharp.image)" in button
    routes = (APP / "Shared" / "Routes.swift").read_text(encoding="utf-8")
    assert "case .library: return .library" in routes


# The app's fonts (1 Dec - notes/ios.md "The app's fonts: M PLUS 1 and M PLUS 1 Code (1 Dec)"): James chose "lets try
# m plus 1 regular", then "I like that a lot, let's switch it all to m plus 1", in place of 25 Nov's pair (which took the
# place of Noto Sans, 15 Nov, and Noto Sans Mono, 24 Nov). M PLUS 1's four faces are its variable font pinned at 400, 500,
# 600 and 700, M PLUS 1 Code's two its variable font pinned at 400 and 700 (ios/scripts/make-fonts.py, from
# ios/scripts/fonts), named by Info.plist's UIAppFonts, and every text style the app sets is
# ios/App/Shared/Typeface.swift's - nothing in ios/App names a system text font of its own. A symbol drawn alone keeps
# iOS's own font (Typeface.symbol), which is how an SF Symbol is sized, and data a slice hasn't redrawn the system's
# monospace (Typeface.mono).

TYPEFACE = APP / "Shared" / "Typeface.swift"
TYPEFACE_UIKIT = APP / "Shared" / "TypefaceUIKit.swift"
FONTS = APP / "Fonts"
SOURCES = REPO / "ios" / "scripts" / "fonts"
MAKE_FONTS = REPO / "ios" / "scripts" / "make-fonts.py"
#? the files as downloaded (google/fonts at 1fff81abd4a2f26588c403bac6a2c0c12de95a1a - ios/scripts/fonts/README.md),
#? each to its hash: a source that changes is a decision, not an accident
SOURCE_HASHES = {
    "mplus1/MPLUS1[wght].ttf": "32dab296a06c3e87841ecd2bc9912434a964ad541e22ea19f764969dae93fced",
    "mplus1/OFL.txt": "04971e3fcee60b247395150d93b3616f6a0b092572332c96187b472976553abc",
    "mplus1code/MPLUS1Code[wght].ttf": "ff68678c5bd7e9d9d6ab6d57e4355aabe30f6b8f8bff9bd59baf6a7807dcfd36",
    "mplus1code/OFL.txt": "04971e3fcee60b247395150d93b3616f6a0b092572332c96187b472976553abc",
}
#? (1 Dec) and what make-fonts.py made of them with fontTools 4.68.0, each to its hash: it writes them byte for byte again,
#? so a face that changes was made by another script, another fontTools or another hand
MADE_HASHES = {
    "MPLUS1-Regular.ttf": "f4944a18f800abe34ad8d48df1c9c1e1c7c5f4d5e550bdf60bf0053c02b58b8d",
    "MPLUS1-Medium.ttf": "9c1d64001c2821bbd45508185897af4177bf4b0316afb092add05fc36b41579a",
    "MPLUS1-SemiBold.ttf": "a413f32f5a02a754a73a64d233dbe69753fbdb7e2ebdd3678e71fc1a6185beb0",
    "MPLUS1-Bold.ttf": "a7f7dda2caa9bdf80f1173323fc362d2dc892e79b1fb036f2b03cbf5e01d7468",
    "MPLUS1Code-Regular.ttf": "b8915f86c9f1d6c7a25bb3f396487c7e365853f39ffb75c57887d9031a20eaab",
    "MPLUS1Code-Bold.ttf": "f9036fff1fe3ac40e0f7efa6770ee4af0b158dd32051798cae1cc1c7d93f696c",
    "MPLUS1-OFL.txt": "04971e3fcee60b247395150d93b3616f6a0b092572332c96187b472976553abc",
    "MPLUS1Code-OFL.txt": "04971e3fcee60b247395150d93b3616f6a0b092572332c96187b472976553abc",
}
WORDS_FACES = {"MPLUS1-Regular": 400, "MPLUS1-Medium": 500, "MPLUS1-SemiBold": 600, "MPLUS1-Bold": 700}
READOUT_FACES = {"MPLUS1Code-Regular": 400, "MPLUS1Code-Bold": 700}
#? the two faces 1 Dec replaced, in any spelling a file could name them by: nowhere in ios/ or tests/ (notes/ keeps their
#? history)
GONE_FACES = re.compile(r"Libre[\s_-]*Franklin|Courier[\s_-]*Prime", re.I)
INFO_PLIST = REPO / "ios" / "Config" / "Info.plist"
INFO_MAC_PLIST = REPO / "ios" / "Config" / "Info-Mac.plist"
STYLES = ("largeTitle", "title", "title2", "title3", "headline", "body", "callout", "subheadline", "footnote", "caption",
          "caption2")
# each text style's size at iOS's standard text size (Large) - what SwiftUI's .body and the rest were
IOS_SIZES = {"largeTitle": 34, "title": 28, "title2": 22, "title3": 20, "headline": 17, "body": 17, "callout": 16,
             "subheadline": 15, "footnote": 13, "caption": 12, "caption2": 11}


def sfnt_tables(data: bytes) -> dict:
    count = int.from_bytes(data[4:6], "big")
    tables = {}
    for index in range(count):
        record = data[12 + 16 * index:28 + 16 * index]
        tables[record[:4].decode("latin-1")] = int.from_bytes(record[8:12], "big")
    return tables


def font_names(path: Path) -> dict:
    # the name table's Windows (3, 1) strings, by name id
    data = path.read_bytes()
    start = sfnt_tables(data)["name"]
    count = int.from_bytes(data[start + 2:start + 4], "big")
    strings = start + int.from_bytes(data[start + 4:start + 6], "big")
    names = {}
    for index in range(count):
        record = data[start + 6 + 12 * index:start + 18 + 12 * index]
        platform, encoding, _, name_id, length, offset = (int.from_bytes(record[i:i + 2], "big") for i in range(0, 12, 2))
        if (platform, encoding) == (3, 1):
            names[name_id] = data[strings + offset:strings + offset + length].decode("utf-16-be")
    return names


def font_characters(path: Path) -> set:
    # the code points the (3, 1) cmap - a format 4 table - maps to a glyph
    data = path.read_bytes()
    start = sfnt_tables(data)["cmap"]
    for index in range(int.from_bytes(data[start + 2:start + 4], "big")):
        record = data[start + 4 + 8 * index:start + 12 + 8 * index]
        if (int.from_bytes(record[0:2], "big"), int.from_bytes(record[2:4], "big")) != (3, 1):
            continue
        table = start + int.from_bytes(record[4:8], "big")
        assert int.from_bytes(data[table:table + 2], "big") == 4
        segments = int.from_bytes(data[table + 6:table + 8], "big") // 2

        def column(base: int) -> list:
            return [int.from_bytes(data[base + 2 * i:base + 2 * i + 2], "big") for i in range(segments)]

        ends, starts = column(table + 14), column(table + 16 + 2 * segments)
        deltas, offsets = column(table + 16 + 4 * segments), column(table + 16 + 6 * segments)
        found = set()
        for i in range(segments):
            for code in range(starts[i], ends[i] + 1):
                if code == 0xFFFF:
                    continue
                if offsets[i] == 0:
                    glyph = (code + deltas[i]) & 0xFFFF
                else:
                    at = table + 16 + 6 * segments + 2 * i + offsets[i] + 2 * (code - starts[i])
                    glyph = int.from_bytes(data[at:at + 2], "big")
                    glyph = (glyph + deltas[i]) & 0xFFFF if glyph else 0
                if glyph:
                    found.add(code)
        return found
    raise AssertionError(f"{path.name} has no (3, 1) cmap")


def os2_weight(path: Path) -> int:
    # the OS/2 table's usWeightClass: its third field, after its version and xAvgCharWidth
    data = path.read_bytes()
    start = sfnt_tables(data)["OS/2"]
    return int.from_bytes(data[start + 4:start + 6], "big")


def sha256(path: Path) -> str:
    import hashlib
    return hashlib.sha256(path.read_bytes()).hexdigest()


def test_the_sources_are_the_files_as_downloaded():
    found = sorted(str(path.relative_to(SOURCES)) for path in SOURCES.rglob("*")
                   if path.is_file() and not path.name.startswith(".") and path.name != "README.md")
    assert found == sorted(SOURCE_HASHES)
    readme = (SOURCES / "README.md").read_text(encoding="utf-8")
    assert "github.com/google/fonts" in readme and "1fff81abd4a2f26588c403bac6a2c0c12de95a1a" in readme
    for name, digest in SOURCE_HASHES.items():
        assert sha256(SOURCES / name) == digest, name
        # and the README's table says the same
        assert f"| {name} | {(SOURCES / name).stat().st_size} | {digest} |" in readme, name
    # each family its licence, the M+ FONTS Project's copyright line (the two files the same, as downloaded)
    for family in ("mplus1", "mplus1code"):
        licence = (SOURCES / family / "OFL.txt").read_text(encoding="utf-8")
        assert licence.startswith("Copyright 2021 The M+ FONTS Project Authors"), family
        assert "SIL OPEN FONT LICENSE Version 1.1" in licence, family


def test_the_fonts_are_m_plus_1_and_m_plus_1_code():
    import plistlib
    faces = sorted([*WORDS_FACES, *READOUT_FACES])
    fonts = sorted(f"{face}.ttf" for face in faces)
    # the folder is exactly what make-fonts.py makes: six faces and each family's licence, under the family's name -
    # every file in App/ lands at the bundle's root, so two OFL.txt would collide (check_project.py) - each to its hash
    files = sorted(path.name for path in FONTS.iterdir() if not path.name.startswith("."))
    assert files == sorted(fonts + ["MPLUS1-OFL.txt", "MPLUS1Code-OFL.txt"]) == sorted(MADE_HASHES)
    for name, digest in MADE_HASHES.items():
        assert sha256(FONTS / name) == digest, name
    # Info.plist names each (the synchronized folder copies them to the bundle's root, where UIAppFonts looks) - and
    # Info-Mac.plist the same (check_project.py holds the two plists in step)
    for plist in (INFO_PLIST, INFO_MAC_PLIST):
        assert sorted(plistlib.loads(plist.read_bytes())["UIAppFonts"]) == fonts, plist.name
    # the licences, byte for byte as downloaded
    assert (FONTS / "MPLUS1-OFL.txt").read_bytes() == (SOURCES / "mplus1" / "OFL.txt").read_bytes()
    assert (FONTS / "MPLUS1Code-OFL.txt").read_bytes() == (SOURCES / "mplus1code" / "OFL.txt").read_bytes()
    source = TYPEFACE.read_text(encoding="utf-8")
    script = MAKE_FONTS.read_text(encoding="utf-8")
    words = script[script.index("\nWORDS = ("):script.index("\nREADOUTS = (")]
    readouts = script[script.index("\nREADOUTS = ("):script.index("\n\n\ndef pin(")]
    # each family: of the family Typeface asks for, under the PostScript names Typeface gives UIKit, each at the weight
    # make-fonts.py pins it at, whole - with every character of the variable font it was pinned from, the Japanese too
    for family, prefix, folder, made, family_name, asked, faces in (
            ("M PLUS 1", "MPLUS1", "mplus1/MPLUS1[wght].ttf", words, "family", "MPLUS1", WORDS_FACES),
            ("M PLUS 1 Code", "MPLUS1Code", "mplus1code/MPLUS1Code[wght].ttf", readouts, "monoFamily", "MPLUS1Code",
             READOUT_FACES)):
        assert re.search(rf'static let {family_name} = "([^"]+)"', source).group(1) == family
        assert sorted(re.findall(rf'case \w+ = "({asked}-\w+)"', source)) == sorted(faces)
        pinned = {f"{prefix}-{style}": int(weight) for weight, style in re.findall(r'(\d{3}): "(\w+)"', made)}
        assert pinned == faces, family
        whole = font_characters(SOURCES / folder)
        assert len(whole) > 6000 and {0x3042, 0x30A2, 0x65E5} <= whole, family   # あ, ア, 日
        for face, weight in faces.items():
            table = font_names(FONTS / f"{face}.ttf")
            assert table.get(16, table[1]) == family, face
            assert table[6] == face
            assert os2_weight(FONTS / f"{face}.ttf") == weight, face
            assert font_characters(FONTS / f"{face}.ttf") == whole, face
    # the readouts Regular and Bold, no more
    assert "{400: \"Regular\", 700: \"Bold\"}" in readouts
    # nothing of Noto is left in the app's fonts nor named by its code
    assert not [path.name for path in FONTS.iterdir() if "Noto" in path.name]
    assert not [f"{name}:{number}" for name, number, code in app_code() if "Noto" in code]


def test_the_faces_before_are_gone():
    # (1 Dec) the 25 Nov faces are gone entirely: no file of theirs, no word naming them, anywhere in ios/ or tests/ -
    # their sources, the faces made from them, their licences, both plists' UIAppFonts, check_project.py, make-fonts.py,
    # Typeface and every view's comment, the canvas's copy (ios/design/dw.css), the Swift tests and these
    left = []
    for top in (REPO / "ios", REPO / "tests"):
        for path in sorted(top.rglob("*")):
            if not path.is_file() or any(part in (".build", "node_modules", "xcuserdata", "__pycache__")
                                         for part in path.parts):
                continue
            where = str(path.relative_to(REPO))
            if GONE_FACES.search(path.name):
                left.append(f"{where}: its name")
            if path.suffix in (".ttf", ".png", ".icns", ".pdf", ".jpg", ".flac", ".wav", ".m4a", ".mp3", ".car"):
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                continue
            for number, line in enumerate(text.splitlines(), 1):
                if GONE_FACES.search(line):
                    left.append(f"{where}:{number}")
    assert not left, left
    # every face the app asks for is one the plists register and the bundle carries: the names Typeface gives, the
    # families it asks for, and each face's file in App/Fonts named by both plists
    import plistlib
    source = TYPEFACE.read_text(encoding="utf-8")
    asked = set(re.findall(r'case \w+ = "([\w-]+)"', source[source.index("enum Face: String"):]))
    assert asked == {*WORDS_FACES, *READOUT_FACES}
    for plist in (INFO_PLIST, INFO_MAC_PLIST):
        registered = plistlib.loads(plist.read_bytes())["UIAppFonts"]
        assert {f"{face}.ttf" for face in asked} == set(registered), plist.name
        assert all((FONTS / name).is_file() for name in registered), plist.name
    families = {font_names(FONTS / f"{face}.ttf").get(16, font_names(FONTS / f"{face}.ttf")[1]) for face in asked}
    assert families == {re.search(r'static let family = "([^"]+)"', source).group(1),
                        re.search(r'static let monoFamily = "([^"]+)"', source).group(1)}
    # and no view names a face by its PostScript name or a family of its own: only Typeface does
    named = re.compile(r'"(?:MPLUS1[\w-]*|M PLUS 1[^"]*)"')
    assert not [f"{name}:{number}" for name, number, code in app_code()
                if name != "Shared/Typeface.swift" and named.search(code)]


#? (25 Nov, narrowed after review) The readouts that change as you watch them. A number is in the readout face (M PLUS 1
#? Code since 1 Dec) where the drawings set it in mono, or where it changes continuously while you watch it and stands on
#? its own - a clock, a speed, a value being dragged or held, a size growing as a download comes: the 25 Nov words face
#? had no tabular figures, so in the words its figures would have shifted as it counted (M PLUS 1's are all one width:
#? the rule stays, as the drawings set them). A step count inside a sentence ("Downloading - 4 of 12 songs", "30 of
#? 140", a place in the queue) stays in the words, as drawn - and so do the Mac Queue's time left (once a minute; R3b's
#? review set it in the words), Settings > Downloads' amount, line and fetching counts, and an album footer's download
#? line. Each: (file, what draws it, the departure it is from the drawings - a readout they set in the words' face or
#? don't draw - or None). notes/ios.md lists them.
TICKING = [
    # the players' clocks: the phone's scrubber, the mini player's held time, the Mac bar's
    ("Player/ScrubberView.swift", "            Text(remaining)\n        }\n        .font(Typeface.readout(.caption))",
     None),
    ("Player/MiniPlayerView.swift", "        Text(words)\n            .font(Typeface.Phone.mono(.extraSmall))", None),
    ("Player/PlayerBar.swift",
     "BarClock(words: PlayerWords.remaining(shown: drawn(held, length: length), length: length)).equatable()\n"
     "            }\n        }\n        .font(Typeface.Mac.mono(.label))",
     None),
    # the Queue's time left on the phone, as iQueue draws it (the Mac's is in the words, as drawn)
    ("UpNext/UpNextScreen.swift",
     ".font(Platform.mac ? Typeface.Look.text(.chip) : Typeface.Phone.mono(.extraSmall))", None),
    # Requests: a download's progress and its speed, the page's speed in the status bar (the drawing's words)
    #? (U2c) its files and its time left, "3 of 11 · 6 min left" (RequestColumns.progressText)
    ("Mac/Requests/MacRequestsPage.swift",
     "Text(RequestColumns.progressText(row))\n                    .font(Typeface.Mac.mono(.label))", None),
    ("Mac/Requests/MacRequestsPage.swift",
     "return Text(RequestFilter.speedText(row))\n            .font(Typeface.Mac.mono(.small))", None),
    ("Mac/Requests/MacRequestsPage.swift", "readouts: [RequestWords.speed(RequestFilter.speed(board))]",
     "the Mac status bar's speed"),
    ("Mac/Components/MacStatusBar.swift",
     "if items.readouts.contains(fact) {\n                    Text(fact).font(Typeface.Mac.mono(.label))",
     "the Mac status bar's speed"),
    #? (U2c) the data line with its time left last (RequestRow.dataLine)
    ("Requests/RequestCards.swift",
     "Text(row.dataLine ?? \" \")\n                                    .font(Typeface.Phone.mono(.extraSmall))", None),
    #? (One typeface, the rest - 2 Dec) what this device holds, growing as songs come - Settings' Downloads row, the
    #? Mac's This Mac box - is in the words' face now: a fact row's value (test_ios_onetype_rest)
    # Library care's facts: the scan's age - (R13) iLibraryCare's `.mono.xs.q3` beside Rescan the library (its short
    # words since R13's review, "140 albums · 2 min ago"), and the Mac's Last read (LibraryCare.dc.html's `.kv`, `.mono.xs`)
    ("Manage/LibraryCareScreen.swift",
     "                                        rescanning: care.runs.rescanning, now: now))\n"
     "                .font(Typeface.Phone.mono(.extraSmall))",
     None),
    ("Mac/Manage/MacLibraryCarePage.swift",
     "Text(care.facts(now: context.date.timeIntervalSince1970 * 1000))\n"
     "                            .font(Typeface.Mac.mono(.label))",
     None),
    # the EQ's values under a finger: a held slider's, a stepper's (the accessibility sizes' row, not drawn), the
    # selected handle's, the hand preamp's, a filter's row - and deadwax's own preamp, which moves as a band is dragged
    # (iEQ draws it in mono)
    # - (R17's review) the Mac's in the dock's readout (DockType.readout), as Downloaded.dc.html's `.mono` - the phone's as
    # they were
    ("EQ/EQSliders.swift", ".font(EQSliders.phone ? Typeface.Phone.mono(.extraSmall).weight(.semibold)\n"
                           "                                          : DockType.readout.weight(.semibold))", None),
    ("EQ/EQSliders.swift", "Text(EQWords.held(gain))\n                .font(Platform.mac ? DockType.readout : "
                           "Typeface.readout(.body))", "the EQ stepper's value"),
    ("EQ/EQCurveView.swift", "Text(text ?? \" \")\n            .font(Platform.mac ? DockType.readout : "
                             "Typeface.readout(.caption))", None),
    # - (R17) the Mac's in the dock's readout (DockType.readout, `.mono.xs`), as Downloaded.dc.html's EQ panel draws them
    ("EQ/EQScreen.swift", "Text(EQWords.Preamp.value(hand))\n                                .font(DockType.readout)", None),
    ("EQ/EQScreen.swift", "Text(EQWords.Preamp.value(hand))\n                            .font(Typeface.Phone.mono(.small))",
     None),
    #? (One typeface, the rest - 2 Dec) in a fact row, a number standing alone that ticks: `ticks` keeps it so
    ("EQ/EQScreen.swift",
     "value: EQWords.Preamp.value(setting.on ? drawing.preamp : automaticPreamp(output, setting)),\n"
     "                             ticks: true)", None),
    ("EQ/EQScreen.swift",
     "value: EQWords.Preamp.value(setting.on ? drawing.preamp : automaticPreamp(output, setting)),\n"
     "                        ticks: true)", None),
    #? (R17's review) the Mac's filter row in a VStack now, its left-out line under it
    ("EQ/EQScreen.swift", "Text(detail)\n                            .font(DockType.readout)", None),
    ("EQ/EQScreen.swift", "Text(EQWords.Advanced.detail(f))\n                        .font(Typeface.Phone.mono(.extraSmall))",
     None),
    # Debug's measurements (not drawn): every one, below - (R20) each a HoldoutFact's value, or a line of its own
    ("You/DebugView.swift", "Text(value)\n                    .font(Platform.mac ? Typeface.Look.mono(.smallButton) "
                            ": Typeface.Phone.mono(.small))", "Debug's measurements"),
]
#? (a readout face, or what chooses one: a status bar fact named a readout, a fact's row set in mono - and (R17) the
#? dock's readout, R16's DockType.readout: Typeface.Mac.mono(.label), named for a file both devices share - and (One
#? typeface, the rest) a fact whose number ticks)
READOUT_FONT = re.compile(r"Typeface\.readout\(|Typeface\.(Mac|Phone|Look)\.mono\(|readouts: |mono: true|ticks: true|"
                          r"DockType\.(?:readout|smallReadout)\b")
#? the departures from the drawings, for James - four until One typeface, the rest (2 Dec) put You's Downloads value in
#? the words' face
DEPARTURES = {"the Mac status bar's speed", "the EQ stepper's value", "Debug's measurements"}
#? what went back to the words, as drawn, after review (25 Nov): none of it is in the readout face again
BACK_IN_WORDS = [
    ("UpNext/UpNextScreen.swift", "Typeface.Look.mono(.chip)"),
    ("Downloads/DownloadsScreen.swift", "Typeface.readout("),
    ("Downloads/DownloadsScreen.swift", "Typeface.Phone.mono("),
    ("Album/AlbumView.swift", "Typeface.Phone.mono("),
]


def test_every_number_that_ticks_is_in_the_readout_face():
    for name, drawn, _ in TICKING:
        text = (APP / name).read_text(encoding="utf-8")
        assert drawn in text, f"{name}: {drawn!r}"
        assert READOUT_FONT.search(drawn), drawn
    # the departures, said: those the drawings set in the words' face, or don't draw
    assert {departs for _, _, departs in TICKING if departs} == DEPARTURES
    # the narrowed rule: a step count in a sentence, the Mac's time left and an album's footer stay in the words
    for name, face in BACK_IN_WORDS:
        assert face not in "\n".join(code for file, _, code in app_code() if file == name), f"{name}: {face}"
    # PhoneKV's readout face at the small 13, as `.mono.s` is - (One typeface, the rest, 2 Dec) for a `path` (read
    # letter by letter) or a number that `ticks` alone, every other value in the words' face (test_ios_onetype_rest)
    kv = (APP / "Phone" / "PhoneCard.swift").read_text(encoding="utf-8")
    kv = kv[kv.index("struct PhoneKV: View {"):]
    kv = kv[:kv.index("\n}\n")]
    assert "var path = false\n    var ticks = false" in kv
    assert "if path || ticks {\n                Text(value)\n                    .font(Typeface.Phone.mono(.small))" in kv
    # Debug's measurements, every one (`.monospacedDigit()` held them still in Noto Sans)
    # - (R20) the 18 that were Typeface.readout(.footnote) and the three Typeface.mono(.footnote) facts: 19 facts in
    # HoldoutFact's readout (none `words:`) - 18 since the Library's Top went with its measuring (27 Nov), 19 again
    # with the phone's Library Row (1 Dec: the window's top inset, the container's top, the padding), 20 with its Library
    # Foot (11 Dec: a pager page's foot against the window's height, its bottom safe area against its room) - the
    # turntable's as each row says, the clock of what plays and the background runs each a line of its own in M PLUS 1
    # Code
    debug = (APP / "You" / "DebugView.swift").read_text(encoding="utf-8")
    assert "Typeface.readout(" not in debug and "Typeface.mono(" not in debug
    swift = _swift()
    code = swift.code_only(debug)
    calls = [code[match.end() - 1:swift.closer(code, match.end() - 1) + 1]
             for match in re.finditer(r"(?<!struct )\bHoldoutFact\(", code)]
    assert len([call for call in calls if "words:" not in call]) == 20, calls
    #? (Info sorted, 2 Dec) InfoRow's `mono` became `path`: the turntable's rows were never mono, and are no path
    assert [call for call in calls if "words: !" in call] == ["(row.label, row.value, words: !row.path, note: row.note)"]
    assert debug.count(".font(Platform.mac ? Typeface.Look.mono(.smallButton) : Typeface.Phone.mono(.small))") == 4
    # and nothing in the app asks `.monospacedDigit()` of a face where it changes nothing: M PLUS 1's figures are all one
    # width as they come (`tnum` its default), M PLUS 1 Code's every character, and every Text takes one or the other
    # (DeadwaxApp's root font). (1 Dec) One width to a thousandth of an em: the variable font's 6 and 9 are a fraction
    # of a unit wider than its other figures between its weights, and the Regular made from it rounds them to 634 of
    # 1000 against 633 - 0.017 pt at 17, no pixel at any size the app draws; Medium, SemiBold and Bold come out even
    assert not [f"{name}:{number}" for name, number, code in app_code() if ".monospacedDigit()" in code]
    figures = {name: [round(fonts_module().face(name)[ord(d)] * 1000) for d in "0123456789"] for name in WORDS_FACES}
    assert figures["MPLUS1-Regular"] == [633] * 6 + [634, 633, 633, 634]
    assert all(len(set(row)) == 1 for name, row in figures.items() if name != "MPLUS1-Regular"), figures
    # the readout at a text style: M PLUS 1 Code at the style's size, scaled as the style scales, as the words are
    source = TYPEFACE.read_text(encoding="utf-8")
    readout = source[source.index("static func readout(_ style: Font.TextStyle) -> Font {"):]
    readout = readout[:readout.index("\n    }\n") + 6]
    sizes = dict(re.findall(r"case \.(\w+): size = (\d+)", readout))
    assert {style: int(size) for style, size in sizes.items()} == IOS_SIZES
    assert "return .custom(Mac.monoFamily, size: size, relativeTo: style)" in readout


def _swift():
    import importlib.util
    spec = importlib.util.spec_from_file_location("_palette_ios_swift", Path(__file__).resolve().parent / "ios_swift.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def fonts_module():
    # the bundled faces' advances and lines (tests/ios_fonts.py)
    import importlib.util
    spec = importlib.util.spec_from_file_location("_palette_ios_fonts", Path(__file__).resolve().parent / "ios_fonts.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


#? a readout's face, named
READOUT_CALL = re.compile(r"Typeface\.(?:readout|Mac\.mono|Phone\.mono|Look\.mono)\(")
MEDIUM = re.compile(r"\.medium\b")
FONT_WEIGHT_MEDIUM = re.compile(r"\.fontWeight\([^()]*\.medium\b")


def readout_scopes(code: str) -> list[tuple[int, str]]:
    """Every readout's scope in one file's code: (where its face is named, the code it is in force over) - the whole view
    its `.font(...)` is set on, that view's every modifier before and after it, the font's own; a Font property's own
    expression and every view that takes it; and the modifiers of every block around it (a container's `.fontWeight`)."""
    swift = _swift()
    scopes = []
    aliases = set()
    for found in READOUT_CALL.finditer(code):
        call = swift.opener_before(code, found.start())
        if call >= 0 and code[call] == "(" and code[:call].rstrip().endswith(".font"):
            link = code[:call].rstrip().rfind(".font")
            start = swift.expression_start(code, link)
            end = swift.chain_end(code, swift.closer(code, call) + 1)
            scope = code[start:end]
        else:
            # a Font made apart (`var labelFont: Font { ... }`): its own expression, and every `.font` that takes it
            block = swift.opener_before(code, found.start(), "{")
            scope = code[block:swift.closer(code, block) + 1] if block >= 0 else code[found.start():found.end()]
            named = re.search(r"var (\w+): Font\s*$", code[:block]) if block >= 0 else None
            if named:
                aliases.add(named.group(1))
        around = [code[close + 1:swift.chain_end(code, close + 1)] for _, _, close in swift.blocks_around(code, found.start())]
        scopes.append((found.start(), scope + "\n" + "\n".join(part for part in around if FONT_WEIGHT_MEDIUM.search(part))))
    for alias in aliases:
        for found in re.finditer(rf"\.font\((?:\w+\.)?{alias}\)", code):
            call = found.start() + len(".font")
            start = swift.expression_start(code, found.start())
            end = swift.chain_end(code, swift.closer(code, call) + 1)
            scopes.append((found.start(), code[start:end]))
    return scopes


def test_no_readout_asks_for_medium():
    # The app bundles no Medium of M PLUS 1 Code: asked for one, CoreText draws its Bold (measured, 1 Dec, as it did the
    # readout face before), not the Regular the drawings' browser would draw from a face of two weights at 500 - so
    # nothing in force over a readout asks for Medium: not its font's own
    # `.weight(...)` (a ternary's either side), not a `.fontWeight(...)` anywhere in its view's chain, before its
    # `.font` or after, nor one on a block around it - and MonoFace has none to name
    swift = _swift()
    asks = []
    for path in sorted(APP.rglob("*.swift")):
        name = str(path.relative_to(APP))
        if name == "Shared/Typeface.swift":
            continue
        code = swift.code_only(path.read_text(encoding="utf-8"))
        for at, scope in readout_scopes(code):
            if MEDIUM.search(scope):
                asks.append(f"{name}:{code.count(chr(10), 0, at) + 1}")
    assert not asks, asks
    # the rule, rehearsed on what review found passed the line-at-a-time check
    def caught(swift_code: str) -> bool:
        code = swift.code_only(swift_code)
        return any(MEDIUM.search(scope) for _, scope in readout_scopes(code))
    assert caught("        Text(text ?? \" \")\n            .font(Typeface.readout(.caption))\n            .fontWeight(.medium)\n")
    assert caught("        Text(x)\n            .font(Typeface.Mac.mono(.label).weight(held ? .medium : .bold))\n")
    assert caught("        Text(x)\n            .fontWeight(.medium)\n            .lineLimit(1)\n            .font(Typeface.Phone.mono(.small))\n")
    assert caught("        HStack {\n            Text(a)\n            Text(b)\n        }\n        .font(Typeface.readout(.body))\n"
                  "        .fontWeight(.medium)\n")
    assert caught("        VStack {\n            Text(a).font(Typeface.readout(.body))\n        }\n        .fontWeight(.medium)\n")
    assert caught("    var labelFont: Font { Typeface.Phone.mono(.small) }\n    var body: some View {\n"
                  "        Text(a).font(labelFont).fontWeight(.medium)\n    }\n")
    assert not caught("        Text(x)\n            .font(Typeface.Mac.text(.label).weight(.medium))\n")
    assert not caught("        Text(x)\n            .font(Typeface.readout(.body).weight(.semibold))\n"
                      "        Text(y)\n            .font(Typeface.Mac.text(.label).weight(.medium))\n")
    source = TYPEFACE.read_text(encoding="utf-8")
    mono = source[source.index("enum MonoFace: String, CaseIterable {"):]
    assert "medium" not in mono[:mono.index("}")]


def test_each_face_is_named_for_its_own_weight():
    # Typeface.Face and Mac.MonoFace, case by case: each case's PostScript name is the file of that weight - its name
    # table's, its OS/2 weight's - so UIKit's `.semibold` (a bar's title, a chosen segment) is SemiBold, not Bold
    source = TYPEFACE.read_text(encoding="utf-8")
    face = source[source.index("enum Face: String, CaseIterable {"):]
    face = face[:face.index("}")]
    mono = source[source.index("enum MonoFace: String, CaseIterable {"):]
    mono = mono[:mono.index("}")]
    weights = {"regular": 400, "medium": 500, "semibold": 600, "bold": 700}
    words = dict(re.findall(r'case (\w+) = "([\w-]+)"', face))
    readouts = dict(re.findall(r'case (\w+) = "([\w-]+)"', mono))
    assert words == {"regular": "MPLUS1-Regular", "medium": "MPLUS1-Medium", "semibold": "MPLUS1-SemiBold",
                     "bold": "MPLUS1-Bold"}
    assert readouts == {"regular": "MPLUS1Code-Regular", "bold": "MPLUS1Code-Bold"}
    for case, postscript in [*words.items(), *readouts.items()]:
        path = FONTS / f"{postscript}.ttf"
        assert font_names(path)[6] == postscript, case
        assert os2_weight(path) == weights[case], case
    # and UIKit asks by case: the bars' titles and a chosen segment SemiBold, the large title Bold, the rest Regular
    asked = TYPEFACE_UIKIT.read_text(encoding="utf-8")
    assert "uiFont(.bold, size: 34, style: .largeTitle, capped: false)" in asked
    assert "uiFont(.semibold, size: 17, style: .headline)" in asked
    assert "uiFont(.semibold, size: 13, style: .footnote)" in asked


def test_every_text_style_is_m_plus_1_scaled_as_ios_scales_it():
    source = TYPEFACE.read_text(encoding="utf-8")
    for style in STYLES:
        found = re.search(rf"static let {style} = text\(([0-9]+), \.([a-zA-Z0-9]+)\)", source)
        assert found, f"Typeface has no {style}"
        # the size iOS gives the style at the standard text size, relative to that same style, so it grows as it did
        assert (int(found.group(1)), found.group(2)) == (IOS_SIZES[style], style)
    assert ".custom(family, size: size, relativeTo: style)" in source
    assert "static let headline = text(17, .headline).weight(.semibold)" in source
    app = (APP / "DeadwaxApp.swift").read_text(encoding="utf-8")
    # the app's words default to it, under every Text and control that sets none, and UIKit's bars and fields are
    # given the faces before any is made
    assert ".font(Typeface.body)" in app and "Typeface.configureUIKit()" in app
    uikit = TYPEFACE_UIKIT.read_text(encoding="utf-8")
    for face in ("largeTitleTextAttributes", "titleTextAttributes", "UISearchTextField.appearance().font",
                 "UIBarButtonItem.appearance().setTitleTextAttributes", "UISegmentedControl.appearance()"):
        assert face in uikit, face
    # after review: UIKit's fonts stop growing at xxxLarge, the tab bar's cap - all but the large title, as iOS's grows
    assert "scaledFont(for: font, maximumPointSize: cap(size, style))" in source
    assert "UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)" in source
    assert source.count("capped: false)") == 0 and uikit.count("capped: false)") == 1
    assert "uiFont(.bold, size: 34, style: .largeTitle, capped: false)" in uikit
    tabs = (APP / "Root" / "MainTabs.swift").read_text(encoding="utf-8")
    assert ".dynamicTypeSize(...DynamicTypeSize.xxxLarge)" in tabs


def test_every_line_is_held_at_the_boards_spacing():
    # (1 Dec) M PLUS 1's own line is 1.448 of an em (hhea's 1160 over the baseline and 288 under, of 1000) - a fifth
    # taller than the face before it drew - and the boards James approved draw every line at 1.35 of its size (dw.css
    # `.dw`'s font, 13px/1.35, which every rule that sets no line of its own inherits). The app holds it in one place:
    # Typeface.lineHeight is the boards' number, heldLines() sets it - SwiftUI's lineHeight(.multiple(factor:)), a
    # multiple of the text's size as CSS's line-height is, from iOS 26 - and it is on the app's two roots, after their
    # font, so every Text under either takes it; nothing else in the app sets a line's height or spacing
    fonts = fonts_module()
    ascender, descender, gap = fonts.vertical("MPLUS1-Regular")
    natural = ascender - descender + gap
    assert round(natural, 3) == 1.448
    readout_ascender, readout_descender, readout_gap = fonts.vertical("MPLUS1Code-Regular")
    assert round(readout_ascender - readout_descender + readout_gap, 3) == 1.235
    css = (REPO / "ios" / "design" / "dw.css").read_text(encoding="utf-8")
    dw = re.search(r"(?:^|\n)\.dw \{(.*?)\n\}", css, re.S).group(1)
    held = float(re.search(r'\n  font: 400 13px/([0-9.]+) "M PLUS 1", ', dw).group(1))
    assert held == 1.35 and held < natural
    assert '\n  --mono: "M PLUS 1 Code", ' in dw
    source = TYPEFACE.read_text(encoding="utf-8")
    assert f"static let lineHeight: CGFloat = {held}\n" in source
    assert ("@ViewBuilder func heldLines() -> some View {\n        if #available(iOS 26.0, tvOS 26.0, *) {\n"
            "            lineHeight(.multiple(factor: Typeface.lineHeight))\n        } else {\n            self\n"
            "        }\n    }") in source
    # on the two roots, after their font: the window's (DeadwaxApp) and a page presented on the Mac (CarriesApp, which
    # puts the root's constants on again - a presentation there starts with an empty environment)
    app = (APP / "DeadwaxApp.swift").read_text(encoding="utf-8")
    assert re.search(r"\n {16}\.font\(Typeface\.body\)\n(?: {16}//[^\n]*\n)* {16}\.heldLines\(\)\n", app)
    presenting = (APP / "Shared" / "Presenting.swift").read_text(encoding="utf-8")
    carries = presenting[presenting.index("struct CarriesApp: ViewModifier {"):]
    assert "                .font(Typeface.body)\n                .heldLines()\n        } else {" in carries
    # and nowhere else: one place
    sets = {}
    for name, number, code in app_code():
        if re.search(r"\bheldLines\(\)|\blineHeight\(|\blineSpacing\(|_lineHeightMultiple", code):
            sets[name] = sets.get(name, 0) + 1
    assert sets == {"DeadwaxApp.swift": 1, "Shared/Presenting.swift": 1, "Shared/Typeface.swift": 2}, sets


def test_no_system_text_font_is_left_in_the_app():
    styles = "|".join(sorted(STYLES, key=len, reverse=True))
    leading = re.compile(rf"(?<![\w)\]])\.({styles})\b")
    left = []
    for name, number, code in app_code():
        if name == "Shared/Typeface.swift":
            continue
        where = f"{name}:{number}"
        # a symbol drawn alone and data keep the system's faces - but only through Typeface, by name - and a readout
        # names its text style only through Typeface.readout (M PLUS 1 Code at that style)
        plain = re.sub(r"Typeface\.(symbol|mono|readout)\([^()]*\)", "Typeface.kept", code)
        for found in re.finditer(r"\.font\(", plain):
            depth, end = 0, len(plain)
            for end in range(found.start() + len(".font"), len(plain)):
                depth += {"(": 1, ")": -1}.get(plain[end], 0)
                if depth == 0:
                    break
            argument = plain[found.start() + len(".font("):end]
            if leading.search(argument):
                left.append(f"{where} .font({argument})")
        if re.search(r"\.system\(|Font\.(system|custom)|\.custom\([^()]*size:", plain):
            left.append(f"{where} a system or custom font of its own")
        if re.search(rf"font: \.({styles})\b|Font = \.({styles})\b", plain):
            left.append(f"{where} a system text style handed on")
        if re.search(r"\.monospaced\(\)", plain):
            left.append(f"{where} .monospaced() (Typeface.mono is the data face)")
        if re.search(r"UIFont\.(systemFont|boldSystemFont|preferredFont)|UIFont\(name:", plain):
            left.append(f"{where} a UIKit font of its own")
    assert not left, left
    # the one font left is the turntable's own drawing's (its readouts, drawn in a Canvas), left alone on purpose
    turntable = (APP / "Player" / "Turntable" / "TurntableView.swift").read_text(encoding="utf-8")
    assert "UIFont.monospacedSystemFont(ofSize: CGFloat(points), weight: .regular)" in turntable


def test_every_list_sections_header_and_footer_is_m_plus_1():
    # a header's or footer's words take the face at footnote's size (iOS's own for both), never the list's own font;
    # a section titled by a string is a menu's (QueueMenu, DownloadControl: UIMenu's titles take no font)
    lines = app_code()
    loose = []
    for index, (name, number, code) in enumerate(lines):
        if re.search(r"\} (header|footer): \{", code):
            following = " ".join(line for _, _, line in lines[index:index + 40])
            #? (R19) or a ternary of Typeface's faces, each device's: still the face
            if not re.search(r"\.font\((?:Platform\.mac \? )?Typeface\.", following):
                loose.append(f"{name}:{number}")
        if re.search(r"Section\([^{}:]+\) \{", code) and name not in ("Player/QueueMenu.swift",
                                                                     "Downloads/DownloadControl.swift"):
            loose.append(f"{name}:{number} a section titled by a string")
    assert not loose, loose
