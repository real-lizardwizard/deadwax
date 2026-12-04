import DeadwaxCore
import SwiftUI
import UIKit

/// The Mac's Edit album, its left (the redesign, slice R10 - notes/ios.md "The redesign, slice R10: Edit album, the
/// folder list and Release"; Main.dc.html's `.col`): the library's folders in the Library's order - its own bar (Find
/// folders, and the switch, All or Needs a look) over a list of columns: Album with its cover, Artist (from a page of
/// 1000 - the album's VoiceOver words and the row's help say it under that), Year, and the mark - the issues still to
/// look at, amber, or New for a new import with none, as the queue marks it; each row read cell by cell, as every list
/// but an artist's and an album's. A row picked is the editor's folder once the pick rests (MacEditWindow); the list is
/// off while a write runs, so the folder can't change under it. Every row and fact is the scan's: nothing is asked
/// here but the scan.
///
/// (R10's review) The rows and the status bar's counts are worked out here, from the scan, what was typed and the
/// switch alone - never in the page's body, which an editor's keystroke would otherwise run them again for.
///
/// (U4b - notes/ios.md "The Mac editor's keys (U4b)") Each row's right-click (MacFolderRowMenu): Open Album, Copy Path,
/// It's Fine as It Is.
struct MacFolderList: View {
    let scan: LibraryScanModel
    @Binding var typed: String
    @Binding var shown: EditAlbumPage.Shown
    @Binding var selected: String?
    let artistColumn: Bool
    let writing: Bool
    let lookAgain: () -> Void
    /// (U4b) A row's right-click's page: the editor and what follows a mark.
    let rowMenu: MacFolderRowHost

    @Environment(\.macRowSize) private var rowSize
    /// (U6a) One more each time Find hands the list the keyboard (Return, ↓).
    @State private var focusAsked = 0

    /// The columns, in the drawing's order.
    private enum Column: String {
        case album, artist, year, issues
    }

    var body: some View {
        // the rows shown (EditAlbumPage.folders: what was typed, the switch)
        let rows = EditAlbumPage.folders(scan.albums, typed: typed, shown: shown)
        VStack(spacing: 0) {
            MacToolbar {
                // (R10's review) words that fit the field's 114 points beside the switch; what it finds by its name
                // (U6a) the page's Find: ⌘F's here, and Return and ↓ hand the list its keyboard - on its folder while
                // it is listed, else its first, as ↑ and ↓ pick one; nothing found, and the field keeps the cursor
                DWField(prompt: EditAlbumPage.Words.findFolders, text: $typed, spoken: EditWords.folderPrompt,
                        find: FindHooks {
                            guard scan.loaded, !rows.isEmpty else { return false }
                            focusAsked += 1
                            return true
                        })
                    .help(EditWords.folderPrompt)
                DWSegmented(options: EditAlbumPage.Shown.allCases,
                            words: { (option: EditAlbumPage.Shown) -> String in option.label },
                            chosen: $shown, spoken: EditAlbumPage.Words.show, large: true)
            }
            content(rows)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(DWPalette.bg)
        .disabled(writing)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(EditAlbumPage.Words.folderList)
        // the status bar: the folders shown, and the scan's waiting in Needs a look - the queue's own count
        .macStatus(MacStatusItems.Items(leading: [EditAlbumPage.Words.folders(rows.count),
                                                  EditAlbumPage.Words.needALook(EditAlbumPage.needingALook(scan.albums))]))
    }

    @ViewBuilder private func content(_ rows: [ScanAlbum]) -> some View {
        if !scan.loaded {
            VStack(alignment: .leading, spacing: 8) {
                if scan.reading {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(EditWords.readingLibrary)
                    }
                    .accessibilityElement(children: .combine)
                } else if let failure = scan.failure {
                    ErrorNote(text: failure)
                    Button(EditWords.lookAgain.titled, action: lookAgain)
                        .buttonStyle(DWButtonStyle(size: .small))
                }
            }
            .font(Typeface.Mac.text(.base))
            .foregroundStyle(DWPalette.t2)
            .padding(16)
        } else if rows.isEmpty {
            Text(shown == .needsALook && typed.isEmpty ? EditAlbumPage.Words.noneNeedALook : EditAlbumPage.Words.noneMatch)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
                .padding(16)
        } else {
            let columns = shownColumns
            // (U6a) its folders named for type to select; its selection the editor's folder, never let go by Escape
            MacColumnList(columns: columns.map(column), rows: rows, key: "edit.folders",
                          named: { (album: ScanAlbum) -> String in album.album.isEmpty ? album.path : album.album },
                          focusAsked: focusAsked, selected: $selected,
                          open: { (album: ScanAlbum) -> Void in selected = album.id },
                          // (U4b) its right-click - and (U7a) its cover's VoiceOver action, Show Cover Full Screen
                          menu: { (album: ScanAlbum) -> ModifiedContent<MacFolderRowMenu, FullSizeAction> in
                              MacFolderRowMenu(album: album, host: rowMenu)
                                  .concat(FullSizeAction(source: .folder(path: album.path, mtime: album.artMtime),
                                                         album: album.album.isEmpty ? album.path : album.album,
                                                         artist: album.artist))
                          }
            ) { (album: ScanAlbum, at: Int) in
                if columns.indices.contains(at) { cell(album, columns[at]) }
            }
        }
    }

    private var shownColumns: [Column] {
        artistColumn ? [.album, .artist, .year, .issues] : [.album, .year, .issues]
    }

    private func column(_ column: Column) -> MacListColumn {
        switch column {
        case .album: return MacListColumn(title: EditWords.album, width: .flexible, key: column.rawValue)
        case .artist: return MacListColumn(title: EditWords.artist, width: .fixed(EditAlbumPage.artistWidth),
                                           key: column.rawValue)
        case .year: return MacListColumn(title: EditWords.year, width: .fixed(EditAlbumPage.yearWidth),
                                         key: column.rawValue)
        case .issues: return MacListColumn(title: "", width: .fixed(EditAlbumPage.countWidth), key: column.rawValue)
        }
    }

    @ViewBuilder private func cell(_ album: ScanAlbum, _ column: Column) -> some View {
        switch column {
        case .album:
            HStack(spacing: 8) {
                FolderCover(path: album.path, mtime: album.artMtime, hasArt: !album.art.isEmpty, pixels: 80)
                    .frame(width: CGFloat(rowSize.cover), height: CGFloat(rowSize.cover))
                    .clipShape(DWCorners.coverShape)
                    .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                    .accessibilityHidden(true)
                    // (U7a) a click on the folder's picture shown opens it full size, and doesn't open the folder
                    .coverClick(.folder(path: album.path, mtime: album.artMtime),
                                album: album.album.isEmpty ? album.path : album.album, artist: album.artist)
                let title = album.album.isEmpty ? album.path : album.album
                Text(title)
                    .lineLimit(1)
                    // no Artist column under a page of 1000: the album's words say the artist to VoiceOver too
                    .accessibilityLabel(artistColumn || album.artist.isEmpty ? title : "\(title), \(album.artist)")
            }
            .help(EditAlbumPage.Words.folderRow(album))
        case .artist:
            Text(album.artist)
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
                // (R10's review) 112 wide: a long name cut, its whole words on the pointer
                .help(album.artist)
        case .year:
            Text(album.year)
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
                .help(album.year)
        case .issues:
            switch EditAlbumPage.mark(album) {
            case .issues(let count):
                DWChip(words: "\(count)", tone: .caution)
                    .accessibilityLabel(EditAlbumPage.Words.issues(count))
            case .new:
                // (R10's review) a new import with nothing wrong: the queue lists it, so the row says why
                DWChip(words: NeedsLook.newWord, tone: .marked)
                    .accessibilityLabel(EditAlbumPage.Words.newlyAdded)
            case nil:
                EmptyView()
            }
        }
    }
}


/// (U4b - notes/ios.md "The Mac editor's keys (U4b)"; App Design's answer 14) What a folder row's right-click needs of its
/// list's page - Edit an album's (MacEditWindow) or Needs a look's (MacNeedsALook): the editor beside the list, whose own
/// mark is the folder it holds; the page's scan, whose model marks another folder (LibraryScanModel.markFine); and what
/// follows that mark, the page's own - its scan read again, and a Needs a look session told what became of the folder
/// (NeedsLookModel.heard).
struct MacFolderRowHost {
    let editor: EditAlbumModel?
    let scan: LibraryScanModel
    let marked: @MainActor (_ path: String) async -> Void
}

/// (U4b) A folder row's right-click, on Edit an album's folder list and Needs a look's list - never the Tags list, whose
/// clicks are its ticks: Open Album, for a folder tagged with a release; Copy Path; It's Fine as It Is, with Edit albums
/// and Look after the library (NeedsLookPage.offersFine) - MacFolderRowItems.
struct MacFolderRowMenu: ViewModifier {
    let album: ScanAlbum
    let host: MacFolderRowHost

    func body(content: Content) -> some View {
        content.macContextMenu { MacFolderRowItems(album: album, host: host) }
    }
}

/// (U4b) The right-click's items, each carried out as the editor's own would be:
/// - Open Album: the id bridge asked by the folder's release when it is chosen, never on the way to the menu
///   (EditAlbumPage.bridgeRelease - an untagged folder has none, and no Open Album: there is no bridge by path); the
///   album page pushed over the list's page on its own stack, which keeps that page under it, typed work and all - as
///   the editor's header's Open album does. "Navidrome doesn't have this album yet." when the bridge has no album, and a
///   failure, said in the notice over the page's foot, as the album page and the sidebar's pins say a short failure.
/// - Copy Path: the folder's path as the scan has it, under the library - the very words the editor's header shows.
/// - It's Fine as It Is: the folder's outstanding issues marked fine, dimmed with none (EditAlbumPage.issues) or out of
///   reach. The folder the editor holds: the editor's own mark (EditAlbumModel.markFine), which reads it again and
///   tells Needs a look itself. Another: marked by the page's scan's model (LibraryScanModel.markFine), then the
///   page's scan read again and its session told (MacFolderRowHost.marked), and the managing count asked again - a
///   refusal said in the notice and nothing more.
private struct MacFolderRowItems: View {
    let album: ScanAlbum
    let host: MacFolderRowHost

    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player

    var body: some View {
        if let release = EditAlbumPage.bridgeRelease(album) {
            Button(EditAlbumPage.Words.openAlbum.titled) {
                Task { await open(release) }
            }
            .disabled(!reachability.online || server.client == nil)
        }
        Button(EditAlbumPage.Words.copyPath.titled) {
            UIPasteboard.general.string = album.path
        }
        if NeedsLookPage.offersFine(server.access.permissions) {
            Button(RetagWords.fine.titled) {
                Task { await markFine() }
            }
            .disabled(!fineOpen)
        }
    }

    /// The editor, when it holds this folder.
    private var holding: EditAlbumModel? {
        guard let editor = host.editor, editor.album?.path == album.path else { return nil }
        return editor
    }

    /// It's Fine as It Is can be pressed: issues outstanding, deadwax in reach - and on the folder the editor holds, as
    /// its own button is (no write or mark of its under way).
    private var fineOpen: Bool {
        guard reachability.online, server.client != nil, EditAlbumPage.issues(album) > 0 else { return false }
        if let holding { return holding.online && !holding.marking && !holding.writing }
        return true
    }

    /// Open Album: the folder's release asked of the id bridge now - its album's page opened, or said that there is
    /// none. Never for another person than the one who asked.
    private func open(_ release: String) async {
        guard let client = server.client else { return }
        let person = server.person
        do {
            let found = try await client.storeAlbum(releaseMbid: release)
            guard person == server.person else { return }
            guard let id = found.navidromeId, !id.isEmpty else {
                player.say(EditAlbumPage.Words.notInNavidrome)
                return
            }
            navigation.openAlbum(AlbumRoute(id: id, name: album.album.isEmpty ? nil : album.album,
                                            artist: album.artist.isEmpty ? nil : album.artist, musicBrainzId: release))
        } catch {
            guard person == server.person, !APIFailure.isCancellation(error) else { return }
            player.say(EditWords.said(error, failed: EditAlbumPage.Words.openFailed, admin: server.access.seesDetail))
        }
    }

    /// It's Fine as It Is: the editor's own mark for the folder it holds; another folder's marked by the page's scan's
    /// model, as the editor's mark is judged: a refusal said, nothing more; any other end may have been written, so the
    /// page reads its scan again. Never for another person than the one who asked.
    private func markFine() async {
        guard EditAlbumPage.issues(album) > 0 else { return }
        if let holding {
            await holding.markFine()
            return
        }
        guard let client = server.client, reachability.online else { return }
        let person = server.person
        let end = await host.scan.markFine(album, client: client, admin: server.access.seesDetail)
        guard person == server.person else { return }
        if let said = end.said { player.say(said) }
        guard end.follow else { return }
        await host.marked(album.path)
        guard person == server.person else { return }
        navigation.managed()
    }
}
