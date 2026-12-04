import DeadwaxCore
import SwiftUI

/// The Mac's album editor (the redesign, slice R10 - notes/ios.md "The redesign, slice R10: Edit album, the folder list
/// and Release", its "After review"): one EditAlbumModel's editor - the header (MacEditHeader), the waits, the folder
/// tabs (MacFolderTabs over EditAlbumPage.tabs), the tab's own content in its scroll, the foot (MacEditFooter) and the
/// sheet Compare covers opens in - and, in place of an album, what the editor says: deadwax out of reach, which of
/// several folders, the status with Look again.
///
/// Its hosts own the model and its opening, and draw what is round it: MacEditWindow (Settings' Edit an album, beside
/// the folder list) and R12's MacNeedsALook (beside the queue). `bar` is the host's slot - queue mode's bar, drawn (R12 -
/// notes/ios.md "The redesign, slice R12: Needs a look") under the header's chip, as NeedsALook.dc.html has it; `queue`
/// is queue mode as the foot needs it - It's fine as it is, and Apply moving on (MacEditFooter).
///
/// (R11 - notes/ios.md "The redesign, slice R11: Tags, Artwork, Lyrics and Delete") Every part a tab of its own, as
/// Main.dc.html draws them: Release's MacReleaseTab, Tags' MacTagsTab, Artwork's MacArtworkTab, Lyrics' MacLyricsTab,
/// Delete's MacDeleteTab - in place of R10's card for a part still the phone's page, and its sheet. The foot is the
/// tab's: Release's and Tags' Revert and Apply, Delete's Delete permanently.
///
/// - The tab is this view's own state, above the model: changing it never touches typed work. A new model (the host's
///   next opening) keeps the tab and puts Compare covers away. (U4b) Held in MacEditorKeys, the editor's as the menus
///   reach it: View's ⌘1-⌘5 set it as the tab buttons do, File's ⌘S is the foot's own Apply under its button's rule,
///   and ⌘[ ⌘] are queue mode's ‹ and Skip › through the host's `take` - all of it while the editor is the page in
///   front (`macEditorPage`), and none of it under "Discard changes?" (`asking`, the host's; the Tags tab's own).
/// - Its reads of the model are its own, and none of them a field's: a keystroke re-draws the tab and the foot, never
///   this view, nor its host (the folder list's rows).
struct MacAlbumEditor<Bar: View>: View {
    let model: EditAlbumModel
    let layout: EditAlbumPage.Layout
    /// The host's, under the header's chip: queue mode's bar (R12's), or nothing.
    let bar: Bar
    /// (R12) Queue mode, the host's: where the session is, and its step - nil from anywhere but Needs a look.
    let queue: MacEditQueue?
    /// (U4b) The host's "Discard changes?" is up: the editor's menu items dimmed under it.
    let asking: Bool

    @Environment(ServerModel.self) private var server
    /// (U4b) The tab chosen, and the editor as the menus reach it.
    @State private var keys = MacEditorKeys()
    @State private var sheet: MacEditSheet?
    @State private var sheetPath: [EditPage] = []

    init(model: EditAlbumModel, layout: EditAlbumPage.Layout, queue: MacEditQueue? = nil, asking: Bool = false,
         @ViewBuilder bar: () -> Bar) {
        self.model = model
        self.layout = layout
        self.queue = queue
        self.asking = asking
        self.bar = bar()
    }

    var body: some View {
        // (U4b) the host's step, as it is drawn now: read when a key is pressed, never drawn from
        keys.take = queue?.take
        return Group {
            if !model.online && !model.scan.loaded {
                MacEditNote(words: EditWords.needsDeadwax)
            } else if let album = model.album {
                albumEditor(album)
            } else if model.choosing, let folders = model.folders {
                whichFolder(folders.paths)
            } else if let status = model.status {
                statusNote(status)
            }
        }
        .editOutOfReach(!model.online && model.scan.loaded)
        // another opening: the last one's sheet put away
        .onChange(of: ObjectIdentifier(model)) { (_: ObjectIdentifier, _: ObjectIdentifier) -> Void in
            sheet = nil
        }
        // the folder deleted: nothing left for a sheet to show
        .onChange(of: model.deleted) { (_: Bool, gone: Bool) -> Void in
            if gone { sheet = nil }
        }
        // (U4b) what the menus read of the editor: its model, queue mode's place and the host's question
        .onChange(of: ObjectIdentifier(model), initial: true) { (_: ObjectIdentifier, _: ObjectIdentifier) -> Void in
            keys.model = model
        }
        .onChange(of: queue?.nav, initial: true) { (_: NeedsLook.Nav?, now: NeedsLook.Nav?) -> Void in
            keys.nav = now
        }
        .onChange(of: asking, initial: true) { (_: Bool, now: Bool) -> Void in
            keys.hostAsking = now
        }
        .environment(keys)
        .macEditorPage(keys)
        .appSheet(item: $sheet, onDismiss: { sheetPath.removeAll() }) { (shown: MacEditSheet) in
            NavigationStack(path: $sheetPath) {
                sheetRoot(shown)
                    .navigationDestination(for: EditPage.self) { (page: EditPage) in
                        EditPageView(page: page, model: model, path: $sheetPath)
                    }
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(AlbumInfoWords.done.titled) { sheet = nil }
                                .escapeCloses()
                        }
                    }
            }
            .macSheet()
        }
    }

    // MARK: the album

    @ViewBuilder private func albumEditor(_ album: ScanAlbum) -> some View {
        let edit = Managing.albumEdit(server.access.permissions)
        let tabs = EditAlbumPage.tabs(editors: edit.editors, delete: edit.delete)
        let showing = EditAlbumPage.shown(keys.tab, in: tabs)
        // (U4a) the foot's Show brings Release's What Apply does into the tab's scroll's view
        ScrollViewReader { (proxy: ScrollViewProxy) in
            VStack(alignment: .leading, spacing: 0) {
                MacEditHeader(model: model, album: album, beside: layout.headerBeside) { bar }
                waits
                if !tabs.isEmpty {
                    MacFolderTabs(tabs: tabs, words: { (part: AlbumEdit.Part) -> String in part.label },
                                  chosen: Binding(get: { showing },
                                                  set: { (part: AlbumEdit.Part) -> Void in keys.choose(part) }),
                                  spoken: EditAlbumPage.Words.parts)
                }
                ScrollView {
                    tabContent(showing, album: album, editors: edit.editors)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DWPalette.panel)
                // (R10's review) the foot is the tab's: Release's Revert and Apply only with Edit albums, as the tab and
                // the phone's foot are gated - (R11) Tags' Revert and Apply, Delete's Delete permanently (with Look after
                // the library), Artwork's and Lyrics' line alone
                if showing != .release || edit.editors {
                    MacEditFooter(model: model, album: album, part: showing, queue: queue) {
                        proxy.scrollTo(MacReleaseTab.whatApplyDoes, anchor: .top)
                    }
                }
            }
        }
    }

    /// (R11) The tab shown, drawn: each part's own.
    @ViewBuilder private func tabContent(_ showing: AlbumEdit.Part, album: ScanAlbum, editors: Bool) -> some View {
        switch showing {
        case .release:
            if editors, let retag = model.retag {
                MacReleaseTab(model: model, retag: retag, twoColumns: layout.twoColumns) {
                    sheet = .compareCovers
                }
            }
        case .tags:
            if let tags = model.tags {
                MacTagsTab(model: model, tags: tags, twoColumns: layout.twoColumns)
            }
        case .artwork:
            MacArtworkTab(model: model, album: album, twoColumns: layout.twoColumns,
                          compare: { sheet = .compareCovers }, showRelease: { keys.choose(.release) })
        case .lyrics:
            MacLyricsTab(model: model, album: album)
        case .delete:
            MacDeleteTab(model: model, album: album)
        }
    }

    /// The waits said over the tabs, as the sheet's root says them: an apply that never answered - (R11) or a Get, on
    /// any tab - the library that couldn't be read again, with Look again. (U4a's second look) Tags' read of the files
    /// too: it holds ‹, Skip and Next album (EditAlbumModel.stepGate), so it is said on every tab - Artwork's and
    /// Lyrics' after a Get, Release's with no pressing chosen - in Tags' words (EditAlbumModel.readBlocking,
    /// readFailedOverTabs).
    @ViewBuilder private var waits: some View {
        let failed = model.readFailedOverTabs
        let unanswered = model.retag?.flow.mayHaveFinished == true || model.unansweredGet != nil
        if unanswered || failed {
            VStack(alignment: .leading, spacing: 6) {
                if unanswered {
                    MayHaveFinished(reading: model.scan.reading)
                }
                if failed {
                    HStack(spacing: 8) {
                        ReadAgainFailed(model: model)
                    }
                    .buttonStyle(DWButtonStyle(size: .small))
                }
            }
            .font(Typeface.Mac.text(.base))
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
    }

    /// The sheet's first page: Compare covers - Release's Compare full size…, Artwork's Compare with this pressing….
    @ViewBuilder private func sheetRoot(_ shown: MacEditSheet) -> some View {
        switch shown {
        case .compareCovers:
            EditPageView(page: .compareCovers, model: model, path: $sheetPath)
        }
    }

    // MARK: no album

    private func statusNote(_ status: AlbumEdit.Status) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if status.busy { ProgressView().controlSize(.small) }
                Text(status.text)
                    .font(Typeface.Mac.text(.base))
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            if status.retry {
                Button(EditWords.lookAgain.titled) {
                    Task { await model.lookUp() }
                }
                .buttonStyle(DWButtonStyle(size: .small))
                .disabled(!model.online || model.scan.reading)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Several folders found by name: the one this album is, chosen here (the sheet's Folder menu alone).
    private func whichFolder(_ paths: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(EditWords.whichFolder)
                .font(Typeface.Mac.text(.base).weight(.semibold))
                .foregroundStyle(DWPalette.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(paths, id: \.self) { (path: String) in
                Button(path) { model.choose(path, fromScan: false) }
                    .buttonStyle(DWButtonStyle(size: .small))
                    .disabled(model.writing)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// (U4b - notes/ios.md "The Mac editor's keys (U4b)") The album editor as the menus reach it: the tab chosen - set by
/// its tab buttons and View's ⌘1-⌘5 alike (`choose`) - and what File's ⌘S and View's ⌘[ ⌘] read and do: the foot's own
/// Apply under its button's own rule (MacEditFooter.apply), and queue mode's steps through the host's own `take`, its
/// gate and its "Discard changes?". One per editor (MacAlbumEditor's), known to the menus while its page is in front
/// (MacEditorPage); typed work is never here.
@MainActor
@Observable
final class MacEditorKeys: MacEditorMenu {
    /// The tab chosen - EditAlbumPage.shown draws it while it is offered.
    private(set) var tab: AlbumEdit.Part = .release
    /// The editor's model: its host's opening.
    var model: EditAlbumModel?
    /// Queue mode's place, the host's - nil outside it.
    var nav: NeedsLook.Nav?
    /// The host's "Discard changes?" is up (a pick, a step, an opening, a facet).
    var hostAsking = false
    /// The Tags tab's "Discard changes?" is up (a tick, a range, Select All over typed work).
    var tagsAsking = false
    /// Queue mode's step, the host's own (MacEditQueue.take) - read when a key is pressed.
    @ObservationIgnored var take: ((Int) -> Void)?

    nonisolated init() {}

    /// A tab chosen - its button, or its key.
    func choose(_ part: AlbumEdit.Part) {
        if tab != part { tab = part }
    }

    /// The editor as the menus draw it, for `permissions` - nil with no album in it (deadwax out of reach, which of
    /// several folders, the status), or no tab to show.
    func menu(_ permissions: Set<Access.Permission>) -> MacMenu.Editor? {
        guard let model, model.album != nil else { return nil }
        let edit = Managing.albumEdit(permissions)
        let tabs = EditAlbumPage.tabs(editors: edit.editors, delete: edit.delete)
        guard !tabs.isEmpty else { return nil }
        let shown = EditAlbumPage.shown(tab, in: tabs)
        // the foot as MacAlbumEditor draws it: Release's only with Edit albums
        let apply = shown != .release || edit.editors ? MacEditFooter.apply(shown, model: model, nav: nav) : .none
        let steps = nav.map { (now: NeedsLook.Nav) -> MacMenu.Steps in MacEditQueueBar.steps(now, model: model) }
        return MacMenu.Editor(tabs: tabs, shown: shown, apply: apply, steps: steps, asking: hostAsking || tagsAsking)
    }

    /// File's ⌘S: the foot's own Apply on the tab shown, as its button calls it - only while its button's rule has it on.
    func apply(_ permissions: Set<Access.Permission>) {
        guard let model, let editor = menu(permissions), editor.apply.open, !editor.asking else { return }
        switch editor.apply {
        case .release:
            Task { await model.apply() }
        case .tags:
            Task { await model.applyTags() }
        case .none:
            break
        }
    }

    /// View's ⌘[ (-1) and ⌘] (1): queue mode's ‹ and Skip ›, through the host's own step.
    func step(_ delta: Int) {
        take?(delta)
    }
}

extension MacAlbumEditor where Bar == EmptyView {
    /// The editor with nothing over its header.
    init(model: EditAlbumModel, layout: EditAlbumPage.Layout) {
        self.init(model: model, layout: layout) { EmptyView() }
    }
}

/// What the Mac's editor says where an album would be: no folder picked yet (its host's), deadwax out of reach.
struct MacEditNote: View {
    let words: String

    var body: some View {
        Text(words)
            .font(Typeface.Mac.text(.base))
            .foregroundStyle(DWPalette.t2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// What the Mac's editor opens over itself: Compare covers. (R11) The parts R10 opened here as the phone's pages are
/// tabs now; a file's every tag is the Tags tab's own sheet.
enum MacEditSheet: Identifiable, Hashable {
    case compareCovers

    var id: String {
        switch self {
        case .compareCovers: return "compareCovers"
        }
    }
}
