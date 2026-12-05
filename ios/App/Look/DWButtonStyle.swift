import DeadwaxCore
import SwiftUI

/// The new look's buttons on both devices, as dw.css's .btn draws them (the redesign, slices R1 and R1b - notes/ios.md
/// "The redesign, slice R1b: the shared look, and the phone's pieces"; R1's MacButtonStyle, moved here for both): a
/// glossy face in a 1 pt edge with a drop under it, pressed in while held (DWRaised; the phone's purple darkened, as
/// PrimaryFace's is), faded while it can't be used - in
/// its device's sizes (DWLook), corners (DWCorners) and type (Typeface.Look). On the Mac 26 tall (22 small), exact; on
/// the phone 36 (32 small, 48 large) at least, growing with the text, and a finger's target of 44 round a smaller face.
///
/// - `.normal`: .btn - the toolbar's and a dialog's own.
/// - `.pri`: .btn.pri, the purple one - a page's Play, a dialog's Save. On the phone the app's own purple (PrimaryButton's,
///   `.dw.ph .btn.pri`), on the Mac dw.css's. Return presses it only where the caller says so (`.returnPresses()`,
///   Platform's - a dialog's one action), never in a toolbar over a list, whose Return opens the row selected.
/// - `.danger`: .btn.red - Delete, Remove.
/// - `.on`: .btn.on - a toolbar's button for a panel that is open (Queue, Lyrics, Info), drawn in the selection's colours.
///
/// (The kinds are named for what they do, never for a colour - `.red` or `.primary` would read, to
/// tests/test_ios_mac_look.py, as SwiftUI's own colours.)
///
/// SwiftUI's own `.bordered` would be the system's capsule: none of the new look's views use it.
///
/// (R1c - notes/ios.md "The redesign, slice R1c: the phone is flat (2026-11-25)"; James, 25 Nov: "get rid of all the
/// grey boxes") **On the phone only the purple and the red keep a face**: `.normal` and `.on` are their words or glyph
/// in the accent with no face (`.dw.ph .btn`, DWFlatButtonBody) - medium, semibold when on or large - at the same
/// heights and the same target. The Mac's are R1's, every kind.
struct DWButtonStyle: ButtonStyle {
    enum Kind: Sendable {
        case normal, pri, danger, on
    }

    /// .btn, .btn.sm and .btn.lg (the phone's: an album's Play and Shuffle, a foot's Save - the Mac's large is a button's).
    enum Size: Sendable {
        case standard, small, large
    }

    var kind: Kind = .normal
    var size: Size = .standard
    /// .grow: the button takes the room it's given, its words centred (a foot's main action, an album's Play).
    var fills = false

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if Platform.mac || kind == .pri || kind == .danger {
            DWButtonBody(configuration: configuration, kind: kind, size: size, fills: fills)
        } else {
            DWFlatButtonBody(configuration: configuration, on: kind == .on, size: size, fills: fills)
        }
    }
}

/// (R1c) A button on the phone with no face (`.dw.ph .btn`, `.btn.on`): its words or glyph in the accent - semibold
/// when on (`.btn.on`) or large (`.btn.lg`, 17), medium otherwise - one line, at a button's heights (36, small 32, large
/// 48), a flat button's room of 6 either side; faded while held, as DWToggleStyle's toggle is, and while it can't be
/// used. Its target is a faced button's: 44 tall at least round its height - and (R1c's review) 44 wide at least, its
/// words or glyph centred in that: a faced button's face is wide enough to take a finger, a flat one's words may not be
/// (Up Next's Edit is 37.5 with its room, its ••• about 29), so a short one is drawn as wide as a target, not reached past.
private struct DWFlatButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let on: Bool
    let size: DWButtonStyle.Size
    let fills: Bool
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let look = DWLook.here
        configuration.label
            .font(Typeface.Look.text(role).weight(on || size == .large ? .semibold : .medium))
            .foregroundStyle(DWPalette.acc)
            .lineLimit(1)
            .fixedSize(horizontal: !fills, vertical: false)
            // .dw.ph .btn: padding 0 6px, every size; the gap of 6 between a glyph and the words is the label's own
            .padding(.horizontal, CGFloat(size == .small ? look.smallButtonPadding
                                          : size == .large ? look.largeButtonPadding : look.buttonPadding))
            .frame(minWidth: CGFloat(look.target), maxWidth: fills ? .infinity : nil)
            .lookHeight(size == .small ? look.smallButtonHeight
                        : size == .large ? look.largeButtonHeight : look.buttonHeight)
            .contentShape(DWTarget(face: DWCorners.buttonShape))
            .opacity(enabled && !configuration.isPressed ? 1 : DWPalette.off)
    }

    private var role: Typeface.Look.Role {
        switch size {
        case .standard: return .button
        case .small: return .smallButton
        case .large: return .largeButton
        }
    }
}

/// The button as drawn: the style's body, where the environment can be read.
///
/// (U6b - notes/ios.md "The Mac's pointer (U6b)") On the Mac, the pointer over it lifts its face a step and its edge
/// with it (`.btn:hover`, `.btn.pri:hover`, `.btn.red:hover`): never while it is dimmed, and never a button that is on
/// (`.btn.on:hover` is its own look). The phone has no pointer: its path hears no hover and draws as before
/// (tests/test_ios_mac_pointer.py).
private struct DWButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: DWButtonStyle.Kind
    let size: DWButtonStyle.Size
    let fills: Bool
    @Environment(\.isEnabled) private var enabled
    /// (U6b) The pointer is over it - the Mac's alone (DWPointerOver).
    @State private var over = false

    var body: some View {
        configuration.label
            .font(Typeface.Look.text(role).weight(weight))
            .foregroundStyle(words)
            .lineLimit(1)
            .fixedSize(horizontal: !fills, vertical: false)
            // .btn: padding 0 11px on the Mac (.btn.sm 0 8px), 0 16px on the phone's faced two (R1c); the gap of 6
            // between a glyph and the words is the label's own HStack
            .padding(.horizontal, CGFloat(padding))
            .frame(maxWidth: fills ? .infinity : nil)
            .lookHeight(height)
            .background { face }
            .contentShape(DWTarget(face: DWCorners.buttonShape))
            .opacity(enabled ? 1 : DWPalette.off)
            .modifier(DWPointerOver(over: $over))
    }

    /// (U6b) Its face lifted: the pointer over it while it can be used - on the Mac alone, where `over` is ever true.
    private var lifted: Bool { over && enabled }

    private var role: Typeface.Look.Role {
        switch size {
        case .standard: return .button
        case .small: return .smallButton
        case .large: return .largeButton
        }
    }

    private var height: Double {
        let look = DWLook.here
        switch size {
        case .standard: return look.buttonHeight
        case .small: return look.smallButtonHeight
        case .large: return look.largeButtonHeight
        }
    }

    private var padding: Double {
        if !Platform.mac {
            // (R1c) the phone draws only its faced two here, the purple and the red: their room either side, 16
            // (`.dw.ph .btn.pri`, `.btn.red`) - a flat button's is DWFlatButtonBody's
            switch size {
            case .standard: return DWFlat.facedPadding
            case .small: return DWFlat.smallFacedPadding
            case .large: return DWFlat.largeFacedPadding
            }
        }
        let look = DWLook.here
        switch size {
        case .standard: return look.buttonPadding
        case .small: return look.smallButtonPadding
        case .large: return look.largeButtonPadding
        }
    }

    /// .btn's weight 500; .btn.pri and .btn.red 600, and the phone's .btn.lg.
    private var weight: Font.Weight {
        switch kind {
        case .pri, .danger: return .semibold
        case .normal, .on: return size == .large && !Platform.mac ? .semibold : .medium
        }
    }

    private var words: Color {
        switch kind {
        case .normal: return DWPalette.buttonText
        case .pri: return Platform.mac ? DWPalette.primaryText : DWPalette.phonePrimaryText
        case .danger: return DWPalette.redText
        case .on: return DWPalette.selt
        }
    }

    @ViewBuilder private var face: some View {
        let pressed = configuration.isPressed && enabled
        switch kind {
        case .normal:
            // (U6b) lifted under the pointer: .btn:hover's face and edge
            DWRaised(shape: DWCorners.buttonShape, face: lifted ? DWPalette.buttonHoverFace : DWPalette.buttonFace,
                     sheen: DWPalette.buttonSheen, edge: lifted ? DWPalette.buttonHoverEdge : DWPalette.buttonEdge,
                     drop: DWPalette.buttonDrop, pressed: pressed)
        case .pri:
            if Platform.mac {
                // (U6b) lifted under the pointer: .btn.pri:hover's face, its edge its own
                DWRaised(shape: DWCorners.buttonShape, face: lifted ? DWPalette.primaryHoverFace : DWPalette.primaryFace,
                         sheen: DWPalette.primarySheen, edge: DWPalette.primaryEdge, drop: DWPalette.primaryDrop,
                         pressed: pressed)
            } else {
                // the phone's: the app's own purple, PrimaryButton's (`.dw.ph .btn.pri`) - and pressed, PrimaryFace's
                // reviewed press (slice 3b): the fill and the edge darkened by PrimaryButton.pressed (brightness 0.92,
                // theme.css's --dw-primary-pressed), the highlight kept and nothing turned over, so an album's Play
                // presses as it does today when it moves to this style
                DWRaised(shape: DWCorners.buttonShape,
                         face: pressed ? DWPalette.phonePrimaryPressedFace : DWPalette.phonePrimaryFace,
                         sheen: DWPalette.phonePrimarySheen,
                         edge: pressed ? DWPalette.phonePrimaryPressedEdge : DWPalette.phonePrimaryEdge,
                         drop: DWPalette.phonePrimaryDrop)
            }
        case .danger:
            // .btn.red keeps .btn's sheen and drop - on the phone too (R1c: "Delete permanently" unchanged; the flat
            // block's `.dw.ph .btn { box-shadow: none }` would take them, a departure said in notes/ios.md)
            if Platform.mac {
                // (U6b) lifted under the pointer: .btn.red:hover's face, its edge its own
                DWRaised(shape: DWCorners.buttonShape, face: lifted ? DWPalette.redHoverFace : DWPalette.redFace,
                         sheen: DWPalette.buttonSheen, edge: DWPalette.redEdge, drop: DWPalette.buttonDrop,
                         pressed: pressed)
            } else {
                DWRaised(shape: DWCorners.buttonShape, face: DWPalette.redFace, sheen: DWPalette.buttonSheen,
                         edge: DWPalette.redEdge, drop: DWPalette.buttonDrop, pressed: pressed)
            }
        case .on:
            // .btn.on: the selection's fill and edge, .btn's sheen and drop
            DWRaised(shape: DWCorners.buttonShape, face: DWPalette.selbg, sheen: DWPalette.buttonSheen,
                     edge: DWPalette.selbd, drop: DWPalette.buttonDrop, pressed: pressed)
        }
    }
}

/// (U6b) The pointer over a button, heard on the Mac alone: the phone has no pointer, and its buttons hear nothing.
/// (Its review) Heard at every move, written only as it changes, so a button a scroll let go lifts again as the pointer
/// moves on it; and let go at the next scroll (Platform's `scrollLetsGo`), as a list's row is.
private struct DWPointerOver: ViewModifier {
    @Binding var over: Bool

    func body(content: Content) -> some View {
        if Platform.mac {
            content
                .onContinuousHover { (phase: HoverPhase) -> Void in
                    switch phase {
                    case .active:
                        if !over { over = true }
                    case .ended:
                        if over { over = false }
                    }
                }
                .scrollLetsGo(over) { over = false }
        } else {
            content
        }
    }
}
