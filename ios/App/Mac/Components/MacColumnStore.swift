import DeadwaxCore
import Observation
import SwiftUI

/// (Columns that drag, U5a - notes/ios.md "Columns that drag (U5a)"; App Design's answer 5 of 4 Dec) Every Mac list's
/// widths and hidden columns, as this Mac keeps them - the one place they are read and changed, as MacRowSizeStore is
/// Row Size's: each MacColumnList - and (U6c-2) Search's table - reads its own list's (`kept`), a drag's end and
/// VoiceOver's adjust keep a list's widths, and the header's right-click and View > Columns hide, show and reset.
/// Observed, so a change by any of them redraws the list and the menu's ticks at once. Kept in UserDefaults under
/// MacColumns.Prefs.storageKey, read as it opens - nothing kept, or a value this build can't read, reads as nothing
/// kept (MacColumns.Prefs) - and written once for each change, never while a drag runs (MacColumnList, and Search's
/// table's own view, MacSearchTableBox, each keeps the live widths in its own gesture state). Per Mac, never per
/// person: a sign-out clears none of it, as it clears none of Row Size. The iPhone never asks it.
@MainActor
@Observable
final class MacColumnStore {
    static let shared = MacColumnStore()

    /// Every list's, by its key (MacColumnList's `key`).
    private(set) var lists: [String: MacColumns.Kept]

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lists = MacColumns.Prefs.lists(saved: defaults.string(forKey: MacColumns.Prefs.storageKey))
    }

    /// One list's: nothing kept, the list as its page draws it.
    func kept(_ list: String) -> MacColumns.Kept {
        lists[list] ?? MacColumns.Kept()
    }

    /// A list's widths and hidden columns, kept on this Mac and drawn.
    func keep(_ kept: MacColumns.Kept, for list: String) {
        guard kept != self.kept(list) else { return }
        lists[list] = kept.isEmpty ? nil : kept
        defaults.set(MacColumns.Prefs.saved(lists), forKey: MacColumns.Prefs.storageKey)
    }

    /// A column hidden if it shows, shown if it's hidden - its kept width kept either way; (C1) one of `columns` that
    /// starts hidden ticked or unticked.
    func toggle(_ column: String, in list: String, of columns: [MacColumns.Column]) {
        keep(MacColumns.toggled(kept(list), key: column, of: columns), for: list)
    }

    /// (Answer 5) Reset Columns: the list's widths back and every column it hid shown - that list's alone, and never
    /// its order, which is its page's. (C1) Every column it ticked hidden again: `ticked` emptied with the rest.
    func reset(_ list: String) {
        keep(MacColumns.Kept(), for: list)
    }
}

/// (U5a) A list that offers hiding, as View > Columns reaches it while it shows (MacRefresh.columnsInFront): its
/// columns that can hide and Reset Columns, through the store - MacColumnList's own, or (U6c-2) Search's table's
/// (MacSearchTableBox), kept in its `@State` and told its columns each time it draws (MacColumnHeader's `fit`).
/// Registered on MacRefresh as a page of its own (`page`, as deep as the list is drawn) while any line of it is on
/// screen: the list's box as it appears - or, for a list that flows in its page's lazy stack (the discography), each of
/// its lines as it comes and goes, the list in front while one of them is.
@MainActor
@Observable
final class MacColumnsFront: MacColumnsMenu {
    /// The list's key, its columns as the rules see them, and each column's words as its header draws them - (its
    /// review) observed, so View > Columns follows a page whose columns change with its width (Playlists' Whose and
    /// Changed, dropped for room as the panel opens), as its ticks follow the store.
    private(set) var list = ""
    private(set) var columns: [MacColumns.Column] = []
    private(set) var words: [String] = []

    /// Its page on MacRefresh: held here, the page holding this weakly.
    let page = MacRefresh.Page()
    /// Its lines on screen now - a list in a box of its own has one, the box.
    @ObservationIgnored private var lines: Set<String> = []
    /// (U6c-1, App Design's answer 5) Its Default Order, under Reset Columns: nil on a list whose default order has a
    /// column, or no order (every list but Requests); else whether another order is the order now - observed, so View >
    /// Columns' item dims as the default comes back.
    private(set) var defaultOffered: Bool?
    /// What Default Order does: the list's own, its header's right-click's - told with it each time the list draws.
    @ObservationIgnored private var putBack: (() -> Void)?

    nonisolated init() {}

    /// The list as it's drawn now, told each time it draws: changed only when it did, so the menus redraw for a change
    /// and never for a drawing.
    func told(_ list: String, columns: [MacColumns.Column], words: [String]) {
        if self.list != list { self.list = list }
        if self.columns != columns { self.columns = columns }
        if self.words != words { self.words = words }
    }

    /// (U6c-1) Its Default Order as it's drawn now: whether it's offered and to be put back (nil: none), and what puts it
    /// back - changed only when it did, as `told`.
    func toldOrder(_ offered: Bool?, put: (() -> Void)?) {
        if defaultOffered != offered { defaultOffered = offered }
        putBack = put
    }

    var menu: MacMenu.Columns {
        var menu = MacColumns.menu(columns, words: words, kept: MacColumnStore.shared.kept(list))
        menu.defaultOrder = defaultOffered
        return menu
    }

    func defaultOrder() {
        putBack?()
    }

    func toggle(_ key: String) {
        MacColumnStore.shared.toggle(key, in: list, of: columns)
    }

    func reset() {
        MacColumnStore.shared.reset(list)
    }

    /// A line of the list on screen, as deep as `level`: the list known to the menus from its first.
    func came(_ line: String, level: Int) {
        page.level = level
        page.list = true
        page.columns = self
        let first = lines.isEmpty
        lines.insert(line)
        if first { MacRefresh.shared.appeared(page) }
    }

    /// A line gone: the list let go of with its last.
    func went(_ line: String) {
        lines.remove(line)
        if lines.isEmpty { MacRefresh.shared.went(page) }
    }
}
