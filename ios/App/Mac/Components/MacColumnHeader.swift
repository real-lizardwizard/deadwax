import DeadwaxCore
import SwiftUI

/// (U6c-2 - notes/ios.md "Search's columns (U6c-2)"; u6c-build.md, App Design's answer 1 (a) of 5 Dec) A list's header
/// as every Mac list draws it, shared out of MacColumnList as it was, line for line: the columns' words, the sorted
/// one's arrow, the rules that drag by their strips and light, each column VoiceOver's own element with its adjust, and
/// the right-click (each column that hides, Reset Columns, Default Order) - and the fit it is drawn from (MacColumnFit):
/// the columns shown, at the widths this Mac keeps, a rule's live drag on top, View > Columns told as it is drawn.
///
/// Not a view: the owner builds one each time it draws - MacColumnList for every list, and (U6c-2) Search's table
/// (MacSearchTableBox), which keeps its own drawing of its rows (SearchContent, shared with the phone) and takes the
/// header and its fit from here. Everything it reads that changes is the owner's own: the drag is the owner's
/// @GestureState, handed in as its `$drag` - so the rows the owner lays from the same fit move with the rule as it
/// drags - the rules' light (MacColumnHover) and View > Columns' reach (MacColumnsFront) the owner's @State. Each owner
/// is the view that draws the header and its rows and nothing round them (MacColumnList; for Search, since U6c-2's fix
/// round, the table's own view, not MacSearchPage): so the header is drawn where and as it was, a drag re-runs the
/// owner's body and the rows that read the widths, the pointer only the rules - never a page round them, never a
/// layout (Speed B).
@MainActor
struct MacColumnHeader {
    /// The page's columns, as MacColumnList's `columns` - every one, the hidden ones too.
    let columns: [MacListColumn]
    /// The columns whose cells hold buttons (MacColumnList's `controls`): never sizeable, never hidden.
    let controls: Set<Int>
    /// The list's name in what this Mac keeps (MacColumnList's `key`). nil: nothing kept, no rule drags, nothing hides.
    let key: String?
    /// Its columns hide, from the header's right-click and View > Columns (MacColumnList's `hideable`).
    let hideable: Bool
    /// Its order as the header shows it (MacColumnList's `sort`). nil: no arrow, and a header's click does nothing.
    let sort: MacListSort?
    /// Its cover's growth from Small, which the name's least grows by (MacColumnList's `coverGrowth`). nil: Row Size's.
    let coverGrowth: Double?
    /// View > Row Size's, as the owner reads it.
    let rowSize: MacRowSize
    /// Its columns never squeezed: laid over their least where the page is narrower (MacColumnList's `scrollsAtLeast`).
    let scrollsAtLeast: Bool
    /// The owner's drag, its own @GestureState handed in (`$drag`): read here, and set by the rules' strips.
    @GestureState var drag: MacColumnDrag?
    /// The owner's rule light: only the rules read it.
    let hover: MacColumnHover
    /// The owner's reach from View > Columns.
    let front: MacColumnsFront
    /// An order chosen from the header, as the owner notes it first (MacColumnList's `reordering`: the rows' ids, so the
    /// selection is brought into view once they're reordered). Nothing noted by default: a page with no `sort` chooses
    /// none.
    let reordering: (@escaping () -> Void) -> () -> Void

    init(columns: [MacListColumn], controls: Set<Int>, key: String?, hideable: Bool, sort: MacListSort?,
         coverGrowth: Double?, rowSize: MacRowSize, scrollsAtLeast: Bool, drag: GestureState<MacColumnDrag?>,
         hover: MacColumnHover, front: MacColumnsFront,
         reordering: @escaping (@escaping () -> Void) -> () -> Void = { (choose: @escaping () -> Void) in choose }) {
        self.columns = columns
        self.controls = controls
        self.key = key
        self.hideable = hideable
        self.sort = sort
        self.coverGrowth = coverGrowth
        self.rowSize = rowSize
        self.scrollsAtLeast = scrollsAtLeast
        _drag = drag
        self.hover = hover
        self.front = front
        self.reordering = reordering
    }

    // MARK: the columns (U5a)

    /// The columns as Core's MacColumns sees them: each by its key, sizeable when titled, not "#" and not `controls` -
    /// (C1) and whether it starts hidden.
    private var rules: [MacColumns.Column] {
        columns.indices.map { (index: Int) -> MacColumns.Column in
            MacColumns.Column(key: columns[index].key, title: columns[index].title, width: columns[index].width,
                              control: controls.contains(index), startsHidden: columns[index].startsHidden)
        }
    }

    /// Whether View > Columns reaches this list while it shows.
    var offersHiding: Bool { key != nil && hideable }

    /// Each column's words as its header draws them - the header's right-click's and View > Columns'.
    private var words: [String] {
        columns.indices.map { (index: Int) -> String in columns[index].title.titled }
    }

    /// The columns drawn over `total` points: those shown, each as wide as what's kept says - MacTable.widths with
    /// nothing kept, so a list with no `key` is drawn as before - and a rule's drag in progress on top.
    func fit(_ total: Double) -> MacColumnFit {
        let kept = key.map { (list: String) -> MacColumns.Kept in MacColumnStore.shared.kept(list) } ?? MacColumns.Kept()
        let every = rules
        // (U5a) a list that offers hiding: View > Columns' reach of it told its columns as they're drawn now - (its
        // review) observed, so the menu follows a page's columns changing with its width (Playlists' Whose and Changed)
        if offersHiding {
            front.told(key ?? "", columns: every, words: words)
        }
        // (U6c-1, answer 5) and its Default Order, View > Columns' item under Reset Columns: none on a list whose order
        // has no such item (every list but Requests)
        if offersHiding {
            let put = putsDefault
            front.toldOrder(put == nil ? nil : sort?.sorted != nil, put: put)
        }
        let grow = coverGrowth ?? rowSize.coverGrowth
        // (C1) a column that starts hidden drawn once ticked - given up from the right where even the leasts don't fit
        let ticked = MacColumns.shown(every, hidden: hideable ? kept.hidden : [], ticked: hideable ? kept.ticked : [])
        let shown = MacColumns.given(every, shown: ticked, total: total, grow: grow)
        let drawn = shown.map { (index: Int) -> MacColumns.Column in every[index] }
        // (U6c-1, answer 8) a list whose columns are never squeezed: laid over their least where the page is narrower
        let laid = scrollsAtLeast ? max(total, MacColumns.leastTotal(drawn, kept: kept, grow: grow)) : total
        let base = MacColumns.widths(drawn, kept: kept, total: laid, grow: grow)
        let leasts = MacColumns.leasts(drawn, grow: grow)
        let mosts = MacColumns.mosts(drawn)
        let widths = drag.map { (now: MacColumnDrag) -> [Double] in
            MacColumns.dragged(base, rule: now.rule, by: now.by, leasts: leasts, mosts: mosts)
        } ?? base
        return MacColumnFit(shown: shown, drawn: drawn, kept: kept, base: base, widths: widths, leasts: leasts,
                            mosts: mosts, drags: key == nil ? [] : MacColumns.drags(drawn), controls: controls,
                            total: laid, scrolls: laid > total)
    }

    // MARK: the header

    /// The header (.cols): each shown column's words at its width, the sorted one's arrow, the rules between them -
    /// lit and dragged by their strips (`handles`) - each column VoiceOver's own element, and the right-click.
    func header(_ fit: MacColumnFit) -> some View {
        HStack(spacing: 0) {
            ForEach(fit.shown, id: \.self) { (index: Int) in
                let at = fit.position(index)
                // (U5a, answer 11) the sort's arrow 6 after the sorted column's word, in the header's label colour
                HStack(spacing: CGFloat(MacLook.columnCaretGap)) {
                    Text(columns[index].title.titled)
                    if let sorted = sort?.sorted, sorted.key == columns[index].key {
                        DWCaret(colour: DWPalette.label)
                            .rotationEffect(MacColumns.pointsUp(sorted.direction) ? .degrees(180) : .zero)
                    }
                }
                .lineLimit(1)
                // .cols > div: padding 0 10px
                .padding(.horizontal, 10)
                .frame(width: CGFloat(fit.width(index)), alignment: .leading)
                .frame(maxHeight: .infinity)
                .overlay(alignment: .trailing) {
                    // .cols > div's rule, none after the last (:last-child) - (U5a, answer 16) lit while its strip
                    // has the pointer or drags
                    if at < fit.shown.count - 1 {
                        MacHeaderRule(rule: at, hover: hover, drags: fit.draggable(at), dragging: drag?.rule == at)
                    }
                }
                // (U5a, answer 19) each column's header an element of its own
                .modifier(MacHeaderVoice(title: columns[index].title.titled, said: said(index),
                                         sorts: sorts(index), adjust: adjust(at, fit: fit)))
            }
        }
        .font(Typeface.Mac.text(.label).weight(.semibold))
        .foregroundStyle(DWPalette.label)
        .frame(height: CGFloat(MacLook.headerHeight))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacPalette.columnsFace)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.frame) }
        .overlay(alignment: .topLeading) { handles(fit) }
        .accessibilityElement(children: .contain)
        // (U5a, answers 5 and 6) the header's right-click: the columns that hide, then Reset Columns
        .macContextMenu { columnsMenu() }
    }

    /// (U5a, answers 3 and 16) An 8 pt strip over each rule that drags, centred on it: the pointer over it lights its
    /// rule, and a drag moves it by the neighbour rule (MacColumns.dragged) - the widths drawn from the gesture's own
    /// state while it runs, in the window's space (`.global`) so the strip moving under the pointer never feeds back, and
    /// kept once as it ends - the light out then, lit again only as the pointer comes back over a strip. No click and
    /// no double-click of its own: a click on a rule does nothing. (11 Dec) The resize cursor over a strip and through
    /// its drag (MacResizeCursor), let go wherever the light goes out - back at the next move over a strip.
    @ViewBuilder private func handles(_ fit: MacColumnFit) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(fit.drags.indices, id: \.self) { (rule: Int) in
                if fit.drags[rule] {
                    Color.clear
                        .frame(width: CGFloat(MacLook.columnHandle))
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .onHover { (inside: Bool) -> Void in hover.over(rule, inside) }
                        // (11 Dec) the resize cursor, held at every move - let go as it leaves, unless this rule drags
                        .onContinuousHover { (phase: HoverPhase) -> Void in
                            MacResizeCursor.hover(cursorKey(rule), phase, dragging: drag?.rule == rule)
                        }
                        // (its review) a strip gone under the pointer - its column hidden, the page pushed over - lets
                        // go of the light, which .onHover never hears of - and of the cursor
                        .onDisappear {
                            hover.over(rule, false)
                            MacResizeCursor.letGo(cursorKey(rule))
                        }
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($drag) { (now: DragGesture.Value, state: inout MacColumnDrag?, _: inout Transaction) in
                                state = MacColumnDrag(rule: rule, by: Double(now.translation.width))
                                // the cursor held through the drag, on the strip or slipped off it
                                MacResizeCursor.hold(cursorKey(rule))
                            }
                            .onEnded { (now: DragGesture.Value) -> Void in
                                dragged(rule, by: Double(now.translation.width), fit: fit)
                            })
                        .offset(x: CGFloat(fit.edge(rule) - MacLook.columnHandle / 2))
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // (App Design's answer 16, restated - as U5b's frame edges) out on release: the gesture's state reset by a
        // drag let go or cancelled puts the light out even with the pointer still on the strip, or gone from it with
        // no .onHover(false) while the button was down (a rule dragged to its least) - lit again as the pointer
        // comes back over a strip
        .onChange(of: drag == nil) { (_: Bool, released: Bool) -> Void in
            guard released else { return }
            hover.out()
            fit.drags.indices.forEach { MacResizeCursor.letGo(cursorKey($0)) }
        }
    }

    /// (11 Dec) A rule's strip as the resize cursor knows it: this header's rule `rule`.
    private func cursorKey(_ rule: Int) -> AnyHashable {
        [AnyHashable(ObjectIdentifier(hover)), AnyHashable(rule)]
    }

    /// (U5a, answers 5 and 6) The header's right-click: on a list that offers hiding, each column that can hide a tick,
    /// ticked while it shows (as View > Columns has them), then Reset Columns under a divider - on any other list with a
    /// key, Reset Columns alone. Nothing on a list with none. Reset Columns dimmed while nothing of the list's is kept.
    @ViewBuilder private func columnsMenu() -> some View {
        if let key {
            let menu = MacColumns.menu(rules, words: words, kept: MacColumnStore.shared.kept(key))
            if hideable {
                ForEach(menu.choices, id: \.key) { (choice: MacMenu.Columns.Choice) in
                    Toggle(choice.words, isOn: Binding(get: { choice.shown }, set: { (_: Bool) -> Void in
                        MacColumnStore.shared.toggle(choice.key, in: key, of: rules)
                    }))
                }
                Divider()
            }
            Button(MacMenu.Words.resetColumns.titled) { MacColumnStore.shared.reset(key) }
                .disabled(!menu.kept)
            // (U6c-1, App Design's answer 5) under it, on a list whose default order has no column (Requests'): the
            // default put back - dimmed while it is the order
            if let put = putsDefault {
                Button(MacMenu.Words.defaultOrder.titled, action: put)
                    .disabled(sort?.sorted == nil)
            }
        }
    }

    /// (U5a, answer 19) A sorted column's VoiceOver value: "sorted, most first".
    private func said(_ index: Int) -> String? {
        guard let sort, let sorted = sort.sorted, sorted.key == columns[index].key else { return nil }
        return MacColumns.said(sort.kinds[sorted.key] ?? .text, sorted.direction)
    }

    /// (U5a, answer 9) A sortable column's click: handed to the page, which orders the rows - the selection brought into
    /// view once they're reordered, in a box of the list's own (a list that flows in its page is the page's to scroll).
    /// nil for a column that doesn't sort, and with no `sort`.
    private func sorts(_ index: Int) -> (() -> Void)? {
        guard let sort, sort.kinds[columns[index].key] != nil else { return nil }
        let column = columns[index].key
        return reordering { sort.clicked(column) }
    }

    /// (U6c-1, App Design's answer 5) Default Order, on a list whose default order has no column
    /// (MacListSort.defaultOrder - Requests'): handed to the page, the selection brought into view as after a column's
    /// click. nil on every other list.
    private var putsDefault: (() -> Void)? {
        guard let put = sort?.defaultOrder else { return nil }
        return reordering(put)
    }

    /// (U5a, answer 19) VoiceOver's adjust on a sizeable column's header: 10 points a step (MacLook.columnStep), by its
    /// right rule where that drags, else its left - kept as a drag's end keeps it. nil where neither rule drags.
    private func adjust(_ at: Int, fit: MacColumnFit) -> ((Double) -> Void)? {
        guard let key, let rule = MacColumns.rule(adjusting: at, drags: fit.drags) else { return nil }
        return { (steps: Double) -> Void in
            guard let now = MacColumns.adjusted(fit.base, column: at, by: steps * MacLook.columnStep, drags: fit.drags,
                                                leasts: fit.leasts, mosts: fit.mosts) else { return }
            // (its review) a step that moved nothing - the column at its least or most - keeps nothing, as a drag's
            guard now != fit.base else { return }
            // (U6c-1's fix round, App Design's 2) the same path as a drag's end: on a list that scrolls sideways, the name
            // held at the width it was adjusted to - (its second fix) while the table scrolls, let go while it doesn't
            MacColumnStore.shared.keep(MacColumns.keeping(now, rule: rule, of: fit.drawn, into: fit.kept,
                                                          holdsName: scrollsAtLeast, scrolling: fit.scrolls),
                                       for: key)
        }
    }

    /// (U5a) A drag's end: the widths it leaves kept, once - the rule's own two columns as they were let go
    /// (MacColumns.keeping, App Design's ruling of 4 Dec) - and nothing for a drag that moved nothing.
    private func dragged(_ rule: Int, by delta: Double, fit: MacColumnFit) {
        guard let key else { return }
        let now = MacColumns.dragged(fit.base, rule: rule, by: delta, leasts: fit.leasts, mosts: fit.mosts)
        guard now != fit.base else { return }
        // (U6c-1's fix round, App Design's 2) on a list that scrolls sideways, the name held at the width it was let go
        // too - laid over that, the table wider and scrolling, the rule draws again where it was let go. (Its second
        // fix) Only on a table already scrolling as it's let go (`fit.scrolls`): on one that isn't, the name takes what's
        // left, where it was let go already, and a hold is let go - so a narrower page never scrolls for it
        MacColumnStore.shared.keep(MacColumns.keeping(now, rule: rule, of: fit.drawn, into: fit.kept,
                                                      holdsName: scrollsAtLeast, scrolling: fit.scrolls), for: key)
    }
}

// MARK: columns that drag (U5a)

/// (U5a) A rule's drag while it runs (the gesture state of the list's owner - MacColumnList's, or (U6c-2) Search's):
/// which rule, after which drawn column, and how far the pointer has gone since it began.
struct MacColumnDrag: Equatable {
    let rule: Int
    let by: Double
}

/// (U5a) The columns as one drawing of a list lays them out: those shown (by their index in the page's `columns`), as
/// Core's rules see them, what's kept, the widths before a drag in progress (`base`, what its end keeps from) and as
/// drawn now, each one's least and most, which rules drag, and the columns of buttons where they're drawn. Made each
/// time the list is drawn, from what's kept and the live drag - never kept itself, and never part of the layout.
struct MacColumnFit {
    let shown: [Int]
    let drawn: [MacColumns.Column]
    let kept: MacColumns.Kept
    let base: [Double]
    let widths: [Double]
    let leasts: [Double]
    let mosts: [Double]
    let drags: [Bool]
    /// The page's `controls` where they're drawn: a hidden column's place taken by the next.
    let controls: Set<Int>
    /// (U6c-1) The width the columns are laid over: the page's - or, a list that scrolls sideways, their least where the
    /// page is narrower.
    let total: Double
    /// (U6c-1's second fix) Laid wider than the page - a list that scrolls sideways, scrolling now: what a drag's end
    /// beside its name asks (MacColumns.keeping's `scrolling`). False on every other list, laid over the page's width.
    let scrolls: Bool
    /// Each shown column's drawn place, by its index in the page's `columns`.
    private let places: [Int: Int]

    init(shown: [Int], drawn: [MacColumns.Column], kept: MacColumns.Kept, base: [Double], widths: [Double],
         leasts: [Double], mosts: [Double], drags: [Bool], controls: Set<Int>, total: Double, scrolls: Bool) {
        self.shown = shown
        self.drawn = drawn
        self.kept = kept
        self.base = base
        self.widths = widths
        self.leasts = leasts
        self.mosts = mosts
        self.drags = drags
        self.total = total
        self.scrolls = scrolls
        self.controls = Set(shown.indices.filter { (at: Int) -> Bool in controls.contains(shown[at]) })
        places = Dictionary(uniqueKeysWithValues: shown.enumerated().map { (at: Int, index: Int) -> (Int, Int) in
            (index, at)
        })
    }

    /// A shown column's drawn place.
    func position(_ index: Int) -> Int {
        places[index] ?? 0
    }

    /// A shown column's width as drawn.
    func width(_ index: Int) -> Double {
        guard let at = places[index], at < widths.count else { return 0 }
        return widths[at]
    }

    /// Where the rule after the drawn column `rule` is, from the list's leading edge.
    func edge(_ rule: Int) -> Double {
        widths.prefix(rule + 1).reduce(0, +)
    }

    /// Whether the rule after the drawn column `rule` drags - none on a list with no key.
    func draggable(_ rule: Int) -> Bool {
        drags.indices.contains(rule) && drags[rule]
    }

    /// (U6c-1) The columns before the first column of buttons, as wide as they're drawn now (every column, on a list
    /// with none): what a row's `below` is laid over - a hidden column's room given up with it.
    var span: Double {
        widths.prefix(controls.min() ?? widths.count).reduce(0, +)
    }
}

/// (U5a, answer 16) The rule the pointer is over, if any - observed only by the rules themselves (MacHeaderRule), so the
/// pointer coming and going redraws a rule, never the list.
@MainActor
@Observable
final class MacColumnHover {
    var rule: Int?

    func over(_ rule: Int, _ inside: Bool) {
        if inside {
            self.rule = rule
        } else if self.rule == rule {
            self.rule = nil
        }
    }

    /// (App Design's answer 16, restated) A drag let go or cancelled: out, wherever the pointer is - lit again only as
    /// it comes back over a strip.
    func out() {
        rule = nil
    }
}

/// (U5a, answer 16) A rule between two of the header's columns (.cols > div's): the header's own colour - lit in the
/// selection's border colour (DWPalette.selbd), one point wide as it always is, while the pointer is over its strip and
/// while it drags; out on release; lit again as the pointer re-enters (answer 16, restated: the frame edges' rule too)
/// - (its review) only a rule that drags (MacColumns.lit), so a rule left with no strip is never lit by where the
/// pointer last was. The header's alone: the rows' columns have no rules.
private struct MacHeaderRule: View {
    let rule: Int
    let hover: MacColumnHover
    let drags: Bool
    let dragging: Bool

    var body: some View {
        let lit = MacColumns.lit(drags: drags, hovered: hover.rule == rule, dragging: dragging)
        DWRule(colour: lit ? DWPalette.selbd : MacPalette.columnsRule, vertical: true)
    }
}

/// (U5a, answer 19) A column's header as VoiceOver reads it: an element of its own (no longer the whole header combined),
/// its words its label and a header - none for a column with no words; a sortable one a button whose value is its order
/// ("sorted, most first") and whose action is its click; a sizeable one adjustable, 10 points a step.
private struct MacHeaderVoice: ViewModifier {
    let title: String
    let said: String?
    let sorts: (() -> Void)?
    let adjust: ((Double) -> Void)?

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityAddTraits(sorts == nil ? .isHeader : [.isHeader, .isButton])
            .accessibilityHidden(title.isEmpty)
            .modifier(MacHeaderSorts(sorts: sorts, said: said))
            .modifier(MacHeaderAdjusts(adjust: adjust))
    }
}

/// (U5a, answer 9) A sortable column's header: its click the page's (MacListSort.clicked), and VoiceOver's action and
/// value with it. Any other column's header takes no click, as every header before U5a.
private struct MacHeaderSorts: ViewModifier {
    let sorts: (() -> Void)?
    let said: String?

    @ViewBuilder func body(content: Content) -> some View {
        if let sorts {
            content
                .contentShape(Rectangle())
                .onTapGesture(perform: sorts)
                .accessibilityValue(said ?? "")
                .accessibilityAction(.default, sorts)
        } else {
            content
        }
    }
}

/// (U5a, answer 19) A sizeable column's header: VoiceOver's adjust widens or narrows it a step.
private struct MacHeaderAdjusts: ViewModifier {
    let adjust: ((Double) -> Void)?

    @ViewBuilder func body(content: Content) -> some View {
        if let adjust {
            content
                .accessibilityAdjustableAction { (direction: AccessibilityAdjustmentDirection) -> Void in
                    switch direction {
                    case .increment: adjust(1)
                    case .decrement: adjust(-1)
                    @unknown default: break
                    }
                }
        } else {
            content
        }
    }
}

/// (U5a, answer 7) A line of a list that offers hiding coming and going - its box, or, for a list that flows in its
/// page, its header, headings and rows - so View > Columns reaches the list while any of it is on screen
/// (MacColumnsFront). Nothing for any other list. (Slice B's review) A box hidden (DockLayer, `shown` false) is off
/// screen to it too - by `shown`, never an `on` that changes: its `if` would make the box again, the scroll place lost.
struct MacColumnsShowing: ViewModifier {
    let front: MacColumnsFront
    let line: String
    let level: Int
    let on: Bool
    var shown = true

    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content
                .onAppear { if shown { front.came(line, level: level) } }
                .onChange(of: shown) { (_: Bool, now: Bool) -> Void in
                    if now { front.came(line, level: level) } else { front.went(line) }
                }
                .onDisappear { front.went(line) }
        } else {
            content
        }
    }
}
