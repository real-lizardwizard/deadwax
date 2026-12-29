import DeadwaxCore
import SwiftUI

/// The Library's Pinned part (notes/ios.md "Pins in the apps (27 Nov)"; iLibraryPinned.dc.html; the web's
/// app/Pinned.tsx): at the top of the phone's Albums and Artists pages, under their quiet line - "Pinned" with **Edit** at
/// its trailing end in the accent, the pins of the page's kind under it drawn as the list below them is drawn (`shelf`:
/// tiles in Grid, rows in List; artists as rows), then "All albums" or "All artists" over the whole list in its own
/// order. Which pins, in what order, and whether the part is drawn at all are Core's (PinShelf): the person's order,
/// never the sort's; nothing with nothing pinned of that kind, or once words are typed into Find - the page is then
/// exactly what it was. The count on the line stays the list's.
///
/// **Edit** turns the pins into rows, each with a red (-) to unpin it and a grip to drag it by (only the grip takes the
/// drag, so the page still scrolls under a finger anywhere else); VoiceOver has Move up, Move down and Unpin on each row,
/// and what changed is read out. Nothing is sent until **Done**, which saves the whole list with ONE PUT
/// (PinsModel.arrange: this kind's pins in the draft's order, those left out unpinned, the other kind's and any pin made
/// since where they were). A pin made a moment ago and not saved yet isn't in Edit's rows: it can't be moved until it
/// is. A Done deadwax didn't keep says so under the part ("Not saved. …"), never above it, so nothing a finger is on
/// moves. Edit waits for deadwax's own answer (`pins.answered`), dimmed until then - never opened on the pins kept from
/// last time, so a reorder made elsewhere since is never undone. While deadwax can't be reached Edit is dimmed - and a
/// Done tapped then keeps Edit open, its changes kept, and says so there ("Not saved. Can't connect to deadwax. …");
/// while its database can't keep pins, Edit's tap says why. A pin made while Edit is open joins its rows at the top
/// once deadwax has it (PinsModel.joinEdits).
/// Edit's list is PinsModel's (`edits`), never this view's: words typed into Find put the part away, and Edit is still
/// open as it was when they're cleared. A drag is gesture state (`dragged`): one the system takes away - a call coming
/// in, Notification Centre, the scroll view taking the touch - puts every row back by itself, and the grips work again.
///
/// Nothing here reads a layout: the rows are a fixed height (`pitch`, scaled with the text as a metric, never measured),
/// and a drag's place is the gesture's own translation over that pitch (PinRules.dropIndex, dragOffset) - no frame, no
/// top, no safe area, no onGeometryChange (notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1
/// Dec)"; tests/test_ios_pins_look.py holds the Library's pages to it).
struct LibraryPinnedPart<Shelf: View>: View {
    let kind: PinKind
    /// The pins of this kind as the part draws them, in the person's order (PinShelf's) - Edit's rows begin from these.
    let shown: [Pin]
    let personal: Bool
    let online: Bool
    @ViewBuilder let shelf: () -> Shelf

    @Environment(PinsModel.self) private var pins
    @Environment(PlayerModel.self) private var player
    @Environment(ServerModel.self) private var server
    /// The row being dragged by its grip: which, from where, how far - gesture state, so a drag that ends any way at
    /// all, cancelled too, leaves nothing behind.
    @GestureState private var dragged: Dragged?
    /// Edit's rows' height - and so a drag's pitch: the tall row's, scaled with the text, never measured.
    @ScaledMetric(relativeTo: .body) private var pitch: CGFloat = PinnedLook.editRow

    private struct Dragged: Equatable {
        let key: String
        let start: Int
        var dy: Double
    }

    /// Edit's list while it is open - PinsModel's.
    private var edit: PinEdit? { pins.edits[kind] }
    private var editing: Bool { edit != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            if editing {
                editRows
                    .padding(.top, PinnedLook.shelfTop)
            } else {
                shelf()
                    .padding(.top, PinnedLook.shelfTop)
            }
            if let problem = pins.problems[kind] {
                Text(problem)
                    .font(Typeface.footnote)
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            Text((kind == .album ? PinWords.allAlbums : PinWords.allArtists).titled)
                .font(Typeface.subheadline.weight(.semibold))
                .foregroundStyle(DWPalette.head)
                .padding(.bottom, PinnedLook.headFoot)
                .frame(maxWidth: .infinity, minHeight: PinnedLook.allHeadHeight, alignment: .bottomLeading)
                .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: the heading

    /// "Pinned" (.row.grp: 34 tall, its words at its foot, 15 semibold in the heading's colour) and Edit or Done (13, the
    /// accent's) at its trailing end.
    private var heading: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            Text(PinWords.pinned.titled)
                .font(Typeface.subheadline.weight(.semibold))
                .foregroundStyle(DWPalette.head)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            // (Q17) a Done that wasn't kept: a way out of Edit that sends nothing
            if edit?.unkept == true {
                Button(PinWords.cancel.titled) { pins.cancelEdit(kind) }
                    .font(Typeface.footnote.weight(.medium))
                    .foregroundStyle(DWPalette.acc)
                    .buttonStyle(.plain)
                    .padding(.trailing, 8)
            }
            Button((editing ? PinWords.done : PinWords.edit).titled) {
                editTapped()
            }
            .font(Typeface.footnote.weight(.medium))
            .foregroundStyle(DWPalette.acc)
            .buttonStyle(.plain)
            .disabled(!editing && (!online || !pins.canEdit(kind)))
            .opacity(!editing && !pins.canSave ? DWPalette.off : 1)
        }
        .padding(.bottom, PinnedLook.headFoot)
        .frame(maxWidth: .infinity, minHeight: PinnedLook.headHeight, alignment: .bottomLeading)
    }

    private func editTapped() {
        if editing {
            // Done: the whole list in one PUT - nothing when nothing changed; deadwax out of reach, Edit stays open and
            // says so under the part
            pins.arrange(kind, online: online)
            return
        }
        // never on the kept pins: only once deadwax has answered with them as they are now, and answered the last Done
        guard online, pins.canEdit(kind) else { return }
        guard pins.canSave else {
            player.say(PinWords.unsaved(runs: server.access.seesDetail))
            return
        }
        pins.beginEdit(kind, keys: shown.filter { (pin: Pin) -> Bool in !pin.pending }.map(\.key))
    }

    // MARK: Edit's rows

    private var editRows: some View {
        let byKey = Dictionary(shown.map { (pin: Pin) -> (String, Pin) in (pin.key, pin) },
                               uniquingKeysWith: { (first: Pin, _: Pin) -> Pin in first })
        let rows = (edit?.draft ?? []).compactMap { (key: String) -> Pin? in byKey[key] }
        let keys = rows.map(\.key)
        let landing = dragged.map { (one: Dragged) -> Int in
            PinRules.dropIndex(start: one.start, dy: one.dy, pitch: Double(pitch), count: rows.count)
        }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.key) { (index: Int, pin: Pin) in
                editRow(pin, index: index, rows: keys)
                    .offset(y: offset(index, landing: landing))
                    .zIndex(dragged?.key == pin.key ? 1 : 0)
            }
        }
    }

    /// How far a row is drawn from its place while one is dragged (PinRules.dragOffset).
    private func offset(_ index: Int, landing: Int?) -> CGFloat {
        guard let dragged, let landing else { return 0 }
        return CGFloat(PinRules.dragOffset(index: index, start: dragged.start, landing: landing, dy: dragged.dy,
                                           pitch: Double(pitch)))
    }

    /// One pin in Edit: its red (-), its name and line, and the grip. One VoiceOver element, its controls left out: Move
    /// up, Move down (none past an end) and Unpin are its actions.
    private func editRow(_ pin: Pin, index: Int, rows: [String]) -> some View {
        let name = pin.label
        let count = rows.count
        return HStack(spacing: 8) {
            Button {
                unpin(pin)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(DWPalette.redText, DWPalette.redFace)
                    .font(Typeface.symbol(.title3))
                    .frame(minWidth: PinnedLook.control, minHeight: PinnedLook.control)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(Typeface.body)
                    .foregroundStyle(DWPalette.text)
                Text(PinRules.line(pin, personal: personal))
                    .font(Typeface.Phone.text(.small))
                    .foregroundStyle(DWPalette.t2)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "line.3.horizontal")
                .font(Typeface.symbol(.body))
                .foregroundStyle(DWPalette.t3)
                .frame(minWidth: PinnedLook.control, minHeight: PinnedLook.control)
                .contentShape(Rectangle())
                .gesture(grip(pin, index: index, rows: rows))
                // one row at a time: while one is dragged, the other grips take no touch
                .allowsHitTesting(dragged == nil || dragged?.key == pin.key)
                .accessibilityHidden(true)
        }
        .frame(height: pitch)
        .background(DWPalette.page)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowRule) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, PinRules.line(pin, personal: personal)].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityActions {
            if index > 0 {
                Button(PinWords.moveUp(name)) { move(pin, from: index, to: index - 1, rows: rows) }
            }
            if index < count - 1 {
                Button(PinWords.moveDown(name)) { move(pin, from: index, to: index + 1, rows: rows) }
            }
            Button(PinWords.unpinRow(name)) { unpin(pin) }
        }
    }

    /// The grip's drag: the row follows the finger, the rows it passes make way; let go, it lands where it points.
    /// Cancelled - the touch taken away - `dragged` goes back to nothing by itself, and nothing moves.
    private func grip(_ pin: Pin, index: Int, rows: [String]) -> some Gesture {
        // the finger's own travel (the global space: the row moves under it as it follows), never a frame read
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($dragged) { (value: DragGesture.Value, state: inout Dragged?, _: inout Transaction) -> Void in
                let dy = Double(value.translation.height)
                if state?.key == pin.key {
                    state?.dy = dy
                } else if state == nil {
                    state = Dragged(key: pin.key, start: index, dy: dy)
                }
            }
            .onEnded { (value: DragGesture.Value) -> Void in
                // let go: from the row's own place, where the finger points (the drag's state already put back)
                let to = PinRules.dropIndex(start: index, dy: Double(value.translation.height), pitch: Double(pitch),
                                            count: rows.count)
                if to != index { move(pin, from: index, to: to, rows: rows) }
            }
    }

    private func move(_ pin: Pin, from: Int, to: Int, rows: [String]) {
        guard to >= 0, to < rows.count else { return }
        pins.moveInEdit(kind, from: from, to: to, rows: rows)
        Notice.announce(PinWords.place(pin.label, at: to + 1, of: rows.count))
    }

    private func unpin(_ pin: Pin) {
        pins.removeFromEdit(kind, pin.key)
        Notice.announce(PinWords.unpinned(pin.label))
    }
}

/// The Pinned part's sizes, as iLibraryPinned.dc.html draws them.
enum PinnedLook {
    static let headHeight: CGFloat = 34         // drawn: iLibraryPinned "Pinned" .row.grp height
    static let allHeadHeight: CGFloat = 44      // drawn: iLibraryPinned "All albums" .row.grp height
    static let headFoot: CGFloat = 4            // drawn: iLibraryPinned .row.grp padding-bottom
    static let shelfTop: CGFloat = 6            // drawn: iLibraryPinned .tiles padding-top
    static let editRow: CGFloat = 60            // dw.ph: the tall row (LibraryListRow's least)
    static let control: CGFloat = 44            // a control's least target
}

/// What a Library page's ask of the pins is keyed on: who is signed in, deadwax in reach, the page shown again.
struct PinsPageAsk: Equatable {
    let person: Int
    let online: Bool
    let showing: Bool
}
