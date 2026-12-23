import DeadwaxCore
import SwiftUI

/// The Mac's Edit album, its Release tab (the redesign, slice R10 - notes/ios.md "The redesign, slice R10: Edit album,
/// the folder list and Release"; Main.dc.html): the phone's Release and Choose a release on one tab - Pressing (the
/// MusicBrainz search, Find releases and the pressings found, best first, one picked filling the fields), Fields,
/// Cover (the folder's and the pressing's, Replace your cover with this pressing's or Save this pressing's cover -
/// RetagWords.coverToggle - Compare full size… in a sheet) and What Apply does, its every change shown under it on
/// asking. Two columns from an editor of 620, one under it; Needs a look's issues and marks over them, as the web's
/// Release tab has them.
///
/// Every rule is the phone's (RetagModel, EditAlbumModel): the same fields set the same way, the same search, the same
/// preview - and Apply, in the foot (MacEditFooter), sends the preview's body for the server to plan again. Return in
/// a field applies nothing: in the search it searches, elsewhere it does nothing; Tab follows the order drawn.
///
/// (U4a - notes/ios.md "The Mac editor's foot (U4a)"; App Design's answers of 3 Dec, MacEditorRelease.dc.html) The
/// pressings capped at five, then Show N more releases (EditRelease.pressings: the folder's own and the one chosen
/// always shown, a new search folding it); each row its cover, its third line and one height; Tracks, the chosen
/// pressing's tracks beside your files as the server paired them, short to what needs a look; What Apply does open as
/// a line per tag, Show every change opening each file's; and It's fine on each issue while two or more are left. The
/// files are read as Release opens (TagsModel.start), for their lengths. Nothing is remembered: another album opens
/// folded, short and with each file's changes shut.
struct MacReleaseTab: View {
    let model: EditAlbumModel
    let retag: RetagModel
    let twoColumns: Bool
    /// Compare full size…: the comparison opened over the page (MacEditWindow's sheet).
    let compare: () -> Void

    /// (U4a) What Apply does, in the editor's scroll: where the foot's Show brings the tab.
    static let whatApplyDoes = "whatApplyDoes"

    @Environment(ServerModel.self) private var server
    /// (U4a) The Tracks box's lines as tall as View > Row Size says, as Tags' list.
    @Environment(\.macRowSize) private var rowSize
    @FocusState private var focused: Field?
    @State private var showingChanges = false
    /// (U4a) Show N more releases pressed: every pressing listed - until a new search, or another album.
    @State private var allPressings = false
    /// (U4a) Show all tracks pressed: every track beside its file - until another album.
    @State private var allTracks = false

    private enum Field: Hashable {
        case search, artist, album, year, originalYear, edition
    }

    /// The fields in the order the tab draws them: Tab's.
    private static let order: [Field] = [.search, .artist, .album, .year, .originalYear, .edition]

    var body: some View {
        let plan = retag.currentPlan
        VStack(alignment: .leading, spacing: 18) {
            needsALook
            if twoColumns {
                HStack(alignment: .top, spacing: 14) {
                    pressingBox
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    VStack(alignment: .leading, spacing: 18) {
                        fieldsBox
                        coverBox
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                // (U4a) under both columns, as the board draws it
                tracksBox
            } else {
                pressingBox
                tracksBox
                fieldsBox
                coverBox
            }
            applyBox(plan)
                .id(Self.whatApplyDoes)
        }
        .font(Typeface.Mac.text(.base))
        .foregroundStyle(DWPalette.text)
        .padding(EdgeInsets(top: 22, leading: 16, bottom: 16, trailing: 16))
        // (U4a) the files read as Release opens - their lengths beside the tracks - once a folder (TagsModel.start)
        .task(id: model.tags.map { (tags: TagsModel) -> ObjectIdentifier in ObjectIdentifier(tags) }) {
            model.tags?.start()
        }
        // nothing remembered: another album opens folded, short, each file's changes shut
        .onChange(of: ObjectIdentifier(retag)) { (_: ObjectIdentifier, _: ObjectIdentifier) -> Void in
            allPressings = false
            allTracks = false
            showingChanges = false
        }
        // a new search folds the list again
        .onChange(of: retag.flow.searching) { (_: Bool, now: Bool) -> Void in
            if now { allPressings = false }
        }
    }

    // MARK: Needs a look

    /// The issues the album still has and what was marked fine - It's fine as it is and Ask about it again with Look
    /// after the library too (AlbumEdit.marksFine), as the phone's root has them. (R12) In queue mode It's fine as it is
    /// is the foot's (MacEditFooter, NeedsALook.dc.html), on every tab: here, Ask about it again alone - and (R12's
    /// review) a mark refused is said in the foot too, so on whichever tab is open.
    ///
    /// (U4a, App Design's answer 12) It's fine at the end of each outstanding issue's line, in both modes, while two or
    /// more are left - that issue alone marked (EditAlbumModel.markFine(issue:)); with one left, the whole album's It's
    /// fine as it is is the only one. Ask about it again stays the whole album's.
    @ViewBuilder private var needsALook: some View {
        let album = retag.album
        let outstanding = MetadataQueue.outstanding(album)
        let fine = MetadataQueue.markedFine(album)
        let types = model.scan.answer?.issueTypes ?? [:]
        let marks = AlbumEdit.marksFine(server.access.permissions)
        if !outstanding.isEmpty || !fine.isEmpty {
            MacGroupBox(legend: EditWords.needsALook) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(outstanding, id: \.self) { (code: String) in
                        let label = MetadataQueue.label(code, types)
                        // (F3b) the audio check's sentence for this album in the hint's place - the hint it replaced
                        // on the pointer (App Design's ruling E), none where it replaced nothing (HelpIfAny)
                        let line = MetadataQueue.line(album, code, types)
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(label)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(DWPalette.amberText)
                                if !line.words.isEmpty {
                                    Text(line.words)
                                        .font(Typeface.Mac.text(.small))
                                        .foregroundStyle(DWPalette.t2)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            .modifier(HelpIfAny(words: line.help))
                            if marks && outstanding.count >= 2 {
                                Button(EditRelease.Words.itsFine.titled) {
                                    Task { await model.markFine(issue: code) }
                                }
                                .buttonStyle(DWButtonStyle(size: .small))
                                .disabled(!model.online || model.marking || model.writing)
                                .accessibilityLabel(EditRelease.Words.markFine(label))
                                .fixedSize()
                            }
                        }
                        // (F4c) under the first of the check's issues, never while the folder is being written
                        if code == ReplaceCopy.raisedBy(outstanding) {
                            FindAnotherButton(album: album, checks: model.scan.checksFLACs)
                                .disabled(model.marking || model.writing)
                        }
                    }
                    if !fine.isEmpty {
                        Text(RetagWords.markedFine(fine.map { MetadataQueue.label($0, types) }))
                            .font(Typeface.Mac.text(.small))
                            .foregroundStyle(DWPalette.t2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if marks {
                        HStack(spacing: 8) {
                            if !outstanding.isEmpty && model.queue == nil {
                                Button((model.marking ? RetagWords.markingFine : RetagWords.fine).titled) {
                                    Task { await model.markFine() }
                                }
                                .buttonStyle(DWButtonStyle(size: .small))
                                .disabled(!model.online || model.marking || model.writing)
                            }
                            if !fine.isEmpty {
                                Button(RetagWords.askAgain.titled) {
                                    Task { await model.askAgain() }
                                }
                                .buttonStyle(DWButtonStyle(size: .small))
                                .disabled(!model.online || model.marking || model.writing)
                            }
                        }
                    }
                    // (R12's review) in queue mode a mark refused is the foot's to say, on every tab (MacEditFooter)
                    if model.queue == nil, let failure = model.markFailure {
                        ErrorNote(text: failure)
                    }
                }
            }
        }
    }

    // MARK: Pressing

    private var pressingBox: some View {
        MacGroupBox(legend: EditAlbumPage.Words.pressing) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    well(TextField(EditAlbumPage.Words.musicBrainzSearch,
                                   text: Binding(get: { retag.typed }, set: { retag.typed = $0 }),
                                   prompt: Text(retag.searchPrompt).foregroundStyle(DWPalette.t3)),
                         .search, mono: true)
                        .onSubmit { findReleases() }
                    Button(EditAlbumPage.Words.findReleases.titled) { findReleases() }
                        .buttonStyle(DWButtonStyle(size: .small))
                        .disabled(!retag.flow.online || retag.flow.applying)
                }
                searchState
                // (U4a) five, then Show N more releases - the folder's own and the one chosen always among them
                let list = EditRelease.pressings(retag.candidates, albumRelease: retag.album.releaseMbid,
                                                 chosen: retag.selectedId, open: allPressings)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(list.shown) { (candidate: RetagCandidate) in
                        pressingRow(candidate)
                    }
                    if list.hidden > 0 {
                        Button {
                            allPressings = true
                        } label: {
                            Text(EditRelease.Words.showMore(list.hidden).titled)
                                .foregroundStyle(DWPalette.t2)
                                .frame(maxWidth: .infinity)
                                .frame(height: MacReleaseLook.moreRow)
                                .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// Find releases (and Return in the search): MusicBrainz searched - nothing written.
    private func findReleases() {
        guard retag.flow.online, !retag.flow.applying else { return }
        Task { await retag.search() }
    }

    @ViewBuilder private var searchState: some View {
        if retag.flow.searching {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(RetagWords.searching).foregroundStyle(DWPalette.t2)
            }
            .accessibilityElement(children: .combine)
        } else if let error = retag.searchError {
            Text(error)
                .foregroundStyle(DWPalette.amberText)
                .fixedSize(horizontal: false, vertical: true)
        } else if retag.searched && retag.candidates.isEmpty {
            Text(RetagWords.noReleases).foregroundStyle(DWPalette.t2)
        } else if !retag.searched {
            Text(RetagWords.notSearched).foregroundStyle(DWPalette.t2)
        }
        if !retag.candidates.isEmpty, !retag.album.releaseMbid.isEmpty, !retag.foundCurrent {
            Text(RetagWords.currentMissing)
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A pressing found (the drawing's `.item`): (U4a) its cover, through the Archive's relay - the empty face when it
    /// has none - its title and Current, its facts in the readout face, (U4a) a third line of its labels, barcode and
    /// tracks per disc (EditRelease.thirdLine), its track count - amber when it isn't the folder's - and a spinner while
    /// its tracklist loads; the one chosen in the selection's colours. (U4a) Every row one height, a line with nothing
    /// to say kept empty. One element for VoiceOver, and on the pointer: its whole words, with its status, full date,
    /// packaging and disc titles, never drawn (EditRelease.pressingRow). (U7a-2) A click on its cover shown opens that
    /// full size and doesn't choose it; VoiceOver's action on the row, Show Cover Full Screen.
    private func pressingRow(_ candidate: RetagCandidate) -> some View {
        let release = candidate.release
        let current = Retag.isCurrent(release, retag.album.releaseMbid)
        let differs = Retag.countDiffers(release, album: retag.album)
        let chosen = retag.selectedId == candidate.id
        let loading = retag.loadingId == candidate.id
        let detail = Retag.detail(release)
        let third = EditRelease.thirdLine(release)
        let words = EditRelease.pressingRow(release, current: current)
        let addresses = ArchiveCoverID.addresses(release: release.id, group: candidate.groupMbid ?? "")
        return Button {
            retag.pick(candidate)
        } label: {
            HStack(spacing: 10) {
                ArchiveCover(addresses: addresses, size: ArchiveCoverSize.row)
                    .frame(width: MacReleaseLook.pressingCover, height: MacReleaseLook.pressingCover)
                    .clipShape(DWCorners.coverShape)
                    .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                    .accessibilityHidden(true)
                // the track count on the title's baseline, the spinner centred on its words
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(release.title ?? "")
                                .fontWeight(.semibold)
                                .lineLimit(1)
                            if current {
                                DWChip(words: RetagWords.current, tone: .marked)
                            }
                        }
                        Text(detail.isEmpty ? " " : detail)
                            .font(Typeface.Mac.mono(.label))
                            .foregroundStyle(DWPalette.t2)
                            .lineLimit(1)
                        Text(third.isEmpty ? " " : third)
                            .font(Typeface.Mac.text(.label))
                            .foregroundStyle(DWPalette.t3)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if loading {
                        ProgressView().controlSize(.small)
                            .centredOnWords(CGFloat(Typeface.Mac.Size.base.rawValue))
                    }
                    Text(Retag.trackWords(release))
                        .font(Typeface.Mac.mono(.label))
                        .foregroundStyle(differs ? DWPalette.amberText : DWPalette.t3)
                        .lineLimit(1)
                }
            }
            .padding(.leading, MacReleaseLook.pressingInset)
            .padding(.trailing, 10)
            .frame(height: MacReleaseLook.pressingRow)
            .background {
                if chosen {
                    DWCorners.boxShape.fill(DWPalette.selbg)
                }
            }
            .overlay(DWCorners.boxShape.strokeBorder(chosen ? DWPalette.selbd : DWPalette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(retag.flow.applying || !retag.flow.online)
        .help(words)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
        .accessibilityValue(loading ? EditWords.loadingTracklist : differs ? EditWords.countDiffers(retag.album) : "")
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
        // (U7a-2) a click on the pressing's cover shown opens it full size - the Archive's 1200 at once, its original
        // over it as it lands (U7a-1b) - and doesn't choose the pressing: the rest of the row still does. Laid over the
        // row's button from outside its .disabled, so the cover opens while Apply runs or deadwax is out of reach too
        // (looking isn't choosing); an empty face takes no click, and the row's chooses as before. The row stays one
        // element, read whole (check 843): its cover is that element's action, Show Cover Full Screen (App Design's
        // answer 7). Named by the pressing's own title, the row's
        .leadingCoverClick(.archive(addresses), album: release.title ?? coverAlbum, artist: retag.album.artist,
                           side: MacReleaseLook.pressingCover, inset: MacReleaseLook.pressingInset)
        .coverAction(.archive(addresses), album: release.title ?? coverAlbum, artist: retag.album.artist)
    }

    // MARK: Tracks (U4a)

    /// (U4a, App Design's answer 11) The chosen pressing's tracks beside your files: its verdict, then only the lines
    /// that need a look - a length past 2 s in amber with its seconds (and "another version?" past Tracklist's
    /// thresholds), No file, No track - and Show all tracks for the whole table. The pairing is the server's, the
    /// preview's (`track_position`); the lengths your files' read (TagsModel's, started as Release opens) - "Reading
    /// your files…" until it is in. Shown while a pressing with a tracklist is chosen.
    ///
    /// (U4a's review) Never a verdict on a read that no longer describes the files: while a read failed - the files'
    /// own, or the scan's a write or a gap waits for - Tags' own failure words with Look again (MacTagsTab's
    /// `readState`); while they are being read, or are to be read again (after Apply, a Get, a gap), "Reading your
    /// files…". (U4a's second look, App Design) One Look again on the page: while the editor says the failure over its
    /// tabs (EditAlbumModel.readFailedOverTabs), the box says its words alone.
    @ViewBuilder private var tracksBox: some View {
        if let release = retag.selected?.release, !release.media.flatMap(\.tracks).isEmpty {
            let plan = retag.currentPlan
            let tags = model.tags
            let failure = tags.flatMap { (tags: TagsModel) -> String? in
                tags.readFailure ?? (tags.flow.readFailed ? model.scan.failure ?? EditWords.readFailed : nil)
            }
            let reading = tags.map { (tags: TagsModel) -> Bool in
                tags.files == nil || tags.reading || tags.flow.needsRead
            } ?? true
            if failure != nil || reading || plan != nil || retag.flow.planning {
                MacGroupBox(legend: EditAlbumPage.Words.tracks) {
                    VStack(alignment: .leading, spacing: 8) {
                        if let failure, let tags {
                            ErrorNote(text: failure)
                            if !model.readFailedOverTabs {
                                Button(EditWords.lookAgain.titled) {
                                    Task {
                                        await model.lookUp()
                                        await tags.readFiles()
                                    }
                                }
                                .buttonStyle(DWButtonStyle(size: .small))
                                .disabled(!model.online || tags.reading || model.scan.reading)
                            }
                        } else if !reading, let files = tags?.files, let plan {
                            tracksBeside(EditRelease.tracks(release, plan: plan, lengths: Self.lengths(files)))
                        } else {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text(reading ? EditRelease.Words.readingYourFiles
                                     : RetagWords.planningLabel(loadingRelease: retag.flow.loadingRelease))
                                    .foregroundStyle(DWPalette.t2)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    /// Your files' lengths by name, as the read gave them.
    private static func lengths(_ files: [AlbumFile]) -> [String: Double] {
        Dictionary(files.map { (file: AlbumFile) -> (String, Double) in (file.filename, file.length) },
                   uniquingKeysWith: { (first: Double, _: Double) -> Double in first })
    }

    /// The verdict and Show all tracks, then the lines in the box's table (the board's: #, Title, Length, Your file, Its
    /// length, and what to look at) - those needing a look, or every one.
    @ViewBuilder private func tracksBeside(_ tracks: EditRelease.Tracks) -> some View {
        let rows = allTracks ? tracks.rows : tracks.lookAt
        HStack(spacing: 8) {
            Text(EditRelease.Words.verdict(tracks))
                .fontWeight(.semibold)
                .foregroundStyle(tracks.lookAt.isEmpty ? DWPalette.text : DWPalette.amberText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !allTracks {
                Button(EditRelease.Words.showAllTracks.titled) { allTracks = true }
                    .buttonStyle(DWButtonStyle(size: .small))
                    .fixedSize()
            }
        }
        if !rows.isEmpty {
            // each line read as its cells in order, as every list's is - number, title, length, file, its length, what
            // to look at
            MacColumnList(columns: twoColumns ? MacReleaseLook.wideTracks : MacReleaseLook.narrowTracks, rows: rows,
                          key: "edit.release", selected: .constant(nil), open: { (_: EditRelease.TrackRow) -> Void in },
                          menu: { (_: EditRelease.TrackRow) -> EmptyModifier in EmptyModifier() }) {
                    (row: EditRelease.TrackRow, column: Int) in
                trackCell(row, column)
            }
            // as tall as its lines, as Tags' list: the tab's own page scrolls - never the list
            .frame(height: CGFloat(rowSize.boxHeight(rows: rows.count, headings: 0)))
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// A line's cell: the numbers and lengths in the readout face; a length past the tolerance, and what to look at, in
    /// amber; each cut to its column, its whole words on the pointer.
    @ViewBuilder private func trackCell(_ row: EditRelease.TrackRow, _ column: Int) -> some View {
        switch column {
        case 0:
            Text(row.number).font(Typeface.Mac.mono(.small)).foregroundStyle(DWPalette.t2)
        case 1:
            Text(row.title).help(row.title)
        case 2:
            Text(row.length).font(Typeface.Mac.mono(.small)).foregroundStyle(DWPalette.t2)
        case 3:
            Text(row.file).font(Typeface.Mac.mono(.label)).foregroundStyle(DWPalette.t2).help(row.file)
        case 4:
            Text(row.fileLength).font(Typeface.Mac.mono(.small))
                .foregroundStyle(row.differs ? DWPalette.amberText : DWPalette.t2)
        default:
            Text(EditRelease.Words.note(row))
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.amberText)
                .help(EditRelease.Words.note(row))
        }
    }

    // MARK: Fields

    private var fieldsBox: some View {
        MacGroupBox(legend: EditWords.fields) {
            VStack(alignment: .leading, spacing: 6) {
                DWFieldRow(label: EditWords.artist) {
                    field(EditWords.artist, \.artist, .artist)
                }
                DWFieldRow(label: EditWords.album) {
                    field(EditWords.album, \.album, .album)
                }
                // Year and Original year on one row, each said by its own name - the label centred on its well, as
                // DWFieldRow lays every field
                HStack(spacing: 8) {
                    DWFieldRow(label: EditWords.year) {
                        field(EditWords.year, \.year, .year, prompt: EditWords.year, mono: true)
                    }
                    Text(EditWords.originalYear)
                        .font(Typeface.Look.text(.fieldLabel))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityHidden(true)
                    field(EditWords.originalYear, \.originalYear, .originalYear,
                          prompt: RetagWords.originalPlaceholder(retag.fields.year), mono: true)
                        .accessibilityLabel(EditWords.originalYear)
                }
                DWFieldRow(label: EditWords.edition) {
                    field(EditWords.edition, \.editionLabel, .edition, prompt: RetagWords.editionPlaceholder(retag.plan))
                }
                Text(RetagWords.fieldsHint)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, CGFloat(DWLook.here.labelWidth) + 8)
                    .padding(.top, 4)
            }
            .disabled(retag.flow.applying)
        }
    }

    private func field(_ label: String, _ key: WritableKeyPath<RetagFields, String>, _ which: Field,
                       prompt: String? = nil, mono: Bool = false) -> some View {
        well(TextField(label, text: Binding(get: { retag.fields[keyPath: key] }, set: { retag.set(key, $0) }),
                       prompt: prompt.map { Text($0).foregroundStyle(DWPalette.t3) }),
             which, mono: mono)
    }

    /// A field on the look's well (MacRequestsPage's): its focus, Tab's order, a click on the well putting the cursor in.
    private func well<Input: View>(_ input: Input, _ which: Field, mono: Bool = false) -> some View {
        faced(input.textFieldStyle(.plain), mono: mono)
            .foregroundStyle(DWPalette.fieldText)
            .autocorrectionDisabled()
            .focused($focused, equals: which)
            .tabs($focused, in: Self.order)
            .focusEffectDisabled()
            // .in: padding 0 8px
            .padding(.horizontal, 8)
            .lookHeight(DWLook.here.fieldHeight)
            .background {
                DWWell(focused: focused == which)
                    .contentShape(DWTarget(face: DWCorners.buttonShape))
                    .onTapGesture { focused = which }
            }
    }

    /// A field's face: the readout's for the search and the years (digits), the look's field face for words.
    @ViewBuilder private func faced<Input: View>(_ input: Input, mono: Bool) -> some View {
        if mono {
            input.font(Typeface.Mac.mono(.label))
        } else {
            input.font(Typeface.Look.text(.field))
        }
    }

    // MARK: Cover

    private var coverBox: some View {
        // (cover words, review) the preview for what the page shows, else the folder as the scan read it - before
        // the first and after one failed too; "Would replace it" only over a pressing's cover
        let plan = retag.currentPlan
        let album = retag.album
        let captions = EditAlbumPage.Words.coverCaptions(plan, art: album.art, pressing: retag.coverRelease != nil)
        return MacGroupBox(legend: EditWords.cover) {
            HStack(alignment: .top, spacing: 10) {
                // (U7a-2) each opens full size at a click on the picture shown: the folder's file whole, and the
                // pressing's front as the Archive's 1200 at once, its original over it as it lands (U7a-1b) - the
                // empty well, with no pressing to show, opens nothing
                cover(captions.folder, opens: .folder(path: album.path, mtime: album.artMtime)) {
                    FolderCover(path: album.path, mtime: album.artMtime, hasArt: !album.art.isEmpty, pixels: 200)
                }
                cover(captions.pressing, opens: retag.coverRelease.map(pressingFront)) {
                    if let release = retag.coverRelease {
                        ArchiveCover(addresses: ArchiveCoverID.addresses(release: release, group: groupOf(release)),
                                     size: ArchiveCoverSize.row)
                    } else {
                        Rectangle().fill(DWPalette.well)
                    }
                }
                VStack(alignment: .leading, spacing: 7) {
                    // (R11) the drawing's checkbox (`<input type="checkbox">Replace cover.jpg`), the look's - its words
                    // the web's since (cover words, 27 Nov)
                    DWCheckbox(words: RetagWords.coverToggle(plan, art: album.art),
                               on: Binding(get: { retag.fetchArt }, set: { retag.setFetchArt($0) }))
                        .disabled(retag.flow.applying)
                    Text(RetagWords.coverHint(plan, fetchArt: retag.fetchArt, art: album.art))
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(DWPalette.t3)
                        .fixedSize(horizontal: false, vertical: true)
                    if retag.coverRelease != nil {
                        Button(EditAlbumPage.Words.compareFullSize.titled, action: compare)
                            .buttonStyle(DWButtonStyle(size: .small))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// One of the Cover box's two covers, its caption under it. (U7a-2) A click on the picture shown opens it full size,
    /// and it is VoiceOver's button (Platform's `opensFullSize`) - its caption first (U7a's review, App Design): "In the
    /// folder, cover of Dummy - show full screen". `source` is what it opens - nil for the empty well, which opens
    /// nothing. A face showing no picture (none in the folder, none at the Archive, one still coming) says so
    /// (ShownCover) and opens nothing either.
    private func cover<Picture: View>(_ caption: String, opens source: CoverSource?,
                                      @ViewBuilder picture: () -> Picture) -> some View {
        VStack(spacing: 4) {
            let drawn = picture()
                .frame(width: 64, height: 64)
                .clipShape(DWCorners.coverShape)
                .overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1))
                .accessibilityHidden(true)
            if let source {
                drawn.opensFullSize(source, album: coverAlbum, artist: retag.album.artist, caption: caption)
            } else {
                drawn
            }
            Text(caption)
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.t3)
                .lineLimit(1)
                .fixedSize()
        }
    }

    /// (U7a-2) The pressing's front, full size: the addresses its cover is drawn from, the release's then its group's.
    private func pressingFront(_ release: String) -> CoverSource {
        .archive(ArchiveCoverID.addresses(release: release, group: groupOf(release)))
    }

    /// (U7a-2) What the viewer names the album's covers by: the folder's album, or its path for one that names none - as
    /// the editor's header and Compare covers do.
    private var coverAlbum: String {
        retag.album.album.isEmpty ? retag.album.path : retag.album.album
    }

    /// The pressing's release group, as the list found it - the Archive's fallback for its cover.
    private func groupOf(_ release: String) -> String {
        if let selected = retag.selected, selected.id == release { return selected.groupMbid ?? "" }
        return retag.candidates.first { $0.id == release }?.groupMbid ?? ""
    }

    // MARK: What Apply does

    private func applyBox(_ plan: RetagPlan?) -> some View {
        MacGroupBox(legend: EditWords.whatApplyDoes) {
            VStack(alignment: .leading, spacing: 8) {
                if retag.flow.planning {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(RetagWords.planningLabel(loadingRelease: retag.flow.loadingRelease))
                            .foregroundStyle(DWPalette.t2)
                    }
                    .accessibilityElement(children: .combine)
                }
                // what the last apply reported, kept on screen while the preview is redone under it, then the
                // preview's - (U4a's review) one list, the very one the foot counts (EditRelease.problemLines); (its
                // second look) each sentence once, so keyed by it
                let problems = EditRelease.problemLines(appliedProblems: retag.appliedProblems, plan: plan,
                                                        planning: retag.flow.planning)
                ForEach(problems, id: \.self) { (problem: String) in
                    Text(RetagWords.problem(problem)).foregroundStyle(DWPalette.amberText)
                }
                if let plan, !retag.flow.planning {
                    preview(plan)
                } else if let error = retag.previewError, !retag.flow.planning {
                    ErrorNote(text: error)
                }
                if let applied = retag.applied {
                    Text(applied)
                        .foregroundStyle(DWPalette.greenText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let error = retag.applyError {
                    ErrorNote(text: error)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The preview in the web's words: (U4a's review: its problems are the box's list, over it) the move or merge and
    /// the pause before the rename, nothing to change - or how many files would change, and Show every change listing
    /// each file's tags old to new.
    @ViewBuilder private func preview(_ plan: RetagPlan) -> some View {
        if plan.moves {
            VStack(alignment: .leading, spacing: 2) {
                Text(RetagWords.moveLabel(plan))
                    .font(Typeface.Mac.text(.small).weight(.semibold))
                    .foregroundStyle(DWPalette.t2)
                Text(plan.albumPath)
                    .font(Typeface.Mac.mono(.label))
                    .foregroundStyle(DWPalette.t2)
                Text("→ \(plan.targetPath ?? "")")
                    .font(Typeface.Mac.mono(.label))
            }
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .accessibilityElement(children: .combine)
        }
        if let wait = RetagWords.renameWait(plan) {
            Text(wait).font(Typeface.Mac.text(.small)).foregroundStyle(DWPalette.t2)
        }
        if let merging = RetagWords.merge(plan) {
            Text(merging).font(Typeface.Mac.text(.small))
        }
        if plan.empty {
            Text(RetagWords.nothingToChange).foregroundStyle(DWPalette.t2)
        } else if retag.applyError == nil {
            HStack(spacing: 8) {
                Text(RetagWords.changeSummary(plan))
                    .fontWeight(.semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if plan.changedFileCount > 0 {
                    Button((showingChanges ? EditAlbumPage.Words.hideChanges : EditAlbumPage.Words.showChanges).titled) {
                        showingChanges.toggle()
                    }
                    .buttonStyle(DWButtonStyle(size: .small))
                }
            }
            // (cover words, 27 Nov) a cover there gets its own line, under the summary: kept, or replaced
            if let coverLine = RetagWords.coverLine(plan) {
                Text(coverLine)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // (U4a, App Design's answer 4) open on every album: a line per tag; Show every change adds each file's
            if plan.changedFileCount > 0 {
                tagLines(plan)
            }
            if showingChanges, plan.changedFileCount > 0 {
                changes(plan)
            }
        }
    }

    /// (U4a) What Apply does, open (the board's well): each tag the preview changes, once - what it was and will be
    /// when that is the same on every file it changes, how many files when it differs, a MusicBrainz id its name alone
    /// (EditRelease.tagLines) - in the readout face.
    private func tagLines(_ plan: RetagPlan) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(EditRelease.tagLines(plan)) { (line: EditRelease.TagLine) in
                // in two columns the board's: the tag, what it was, the arrow - so the arrows line up; in one (down to
                // 378, where those leave nothing for what it will be) each file's list's: the tag's, then the rest
                HStack(alignment: .firstTextBaseline, spacing: twoColumns ? 0 : 8) {
                    Text(line.tag)
                        .foregroundStyle(DWPalette.t2)
                        .frame(width: twoColumns ? MacReleaseLook.tagColumn : MacReleaseLook.narrowTagColumn,
                               alignment: .leading)
                    switch line.said {
                    case .change(let from, let to, let on):
                        Text(from.isEmpty ? "—" : from)
                            .foregroundStyle(DWPalette.t3)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(width: twoColumns ? MacReleaseLook.fromColumn : nil, alignment: .leading)
                        Text("→")
                            .foregroundStyle(DWPalette.t3)
                            .frame(width: twoColumns ? MacReleaseLook.arrowColumn : nil, alignment: .leading)
                            .accessibilityHidden(true)
                        // (U4a's review) on only some of the album's files: on how many, after it
                        Text(on.map { (count: Int) -> String in "\(to) \(EditRelease.Words.onFiles(count))" } ?? to)
                            .fixedSize(horizontal: false, vertical: true)
                    case .files(let count):
                        Text(EditRelease.Words.onFiles(count))
                    case .name:
                        EmptyView()
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(EditRelease.Words.tagLine(line))
            }
        }
        .font(Typeface.Mac.mono(.label))
        .textSelection(.enabled)
        .padding(EdgeInsets(top: 7, leading: 10, bottom: 7, trailing: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { DWWell(focused: false) }
    }

    /// Every file's changes, in the server's order, in a well in the readout face: each tag, what it was, what it will
    /// be.
    private func changes(_ plan: RetagPlan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(plan.changedFiles.enumerated()), id: \.offset) { (_, file: RetagFileChange) in
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.filename)
                        .foregroundStyle(DWPalette.t2)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(file.changes, id: \.self) { (change: TagChange) in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(change.tag)
                                .foregroundStyle(DWPalette.t2)
                                .frame(width: 150, alignment: .leading)
                            Text(change.from.isEmpty ? "—" : change.from)
                                .foregroundStyle(DWPalette.t3)
                            Text("→")
                                .foregroundStyle(DWPalette.t3)
                                .accessibilityHidden(true)
                            Text(change.to)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(change.tag): \(change.from.isEmpty ? "—" : change.from), \(change.to)")
                    }
                }
            }
        }
        .font(Typeface.Mac.mono(.label))
        .textSelection(.enabled)
        .padding(EdgeInsets(top: 7, leading: 10, bottom: 7, trailing: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { DWWell(focused: false) }
    }
}

/// (F3b's fix round) A help tag only where there are words for one: `help(_:)` sets the help tag and the accessibility
/// hint both, and Apple says nothing of an empty string, so a line whose hint nothing replaced gets no `.help` at all.
private struct HelpIfAny: ViewModifier {
    let words: String
    @ViewBuilder func body(content: Content) -> some View {
        if words.isEmpty { content } else { content.help(words) }
    }
}

/// (U4a) The Release tab's own sizes on the Mac (MacEditorRelease.dc.html): a pressing row's cover (40, square) and its
/// one height (58, a third line or none), Show N more releases' row (30), What Apply does' columns (the board's in two
/// columns: the tag 190, what it was 110, the arrow 28; in one the tag's 150, each file's list's - the longest tag a
/// retag writes, musicbrainz_releasegroupid, is 149.5), and the Tracks box's columns - #, Title, Length, Your file,
/// Its length and what to look at. Measured in M PLUS 1 (tests/test_ios_edit_release_look.py), with the cell's 10 a
/// side: a set's "1-01" needs 44 (the board's 38 holds "11" alone), "Its Length" 80 and "+31 s · another version?"
/// 160 (the board's 70 and 150). Your file shares the room with Title (the board's 230 would leave Title 55 at the
/// window's opening); in one column what to look at shares it too.
enum MacReleaseLook {
    static let pressingCover: CGFloat = 40
    /// (U7a-2) How far in a pressing row's cover sits from its leading edge: the row's padding, and its cover's click's.
    static let pressingInset: CGFloat = 8
    static let pressingRow: CGFloat = 58
    static let moreRow: CGFloat = 30
    static let tagColumn: CGFloat = 190
    static let fromColumn: CGFloat = 110
    static let arrowColumn: CGFloat = 28
    static let narrowTagColumn: CGFloat = 150
    static let wideTracks = tracks(note: .fixed(160))
    static let narrowTracks = tracks(note: .flexible)

    private static func tracks(note: MacTable.Width) -> [MacListColumn] {
        [MacListColumn(title: EditAlbumPage.Words.number, width: .fixed(44), key: "number"),
         MacListColumn(title: EditAlbumPage.Words.title, width: .flexible, key: "title"),
         MacListColumn(title: EditAlbumPage.Words.length, width: .fixed(62), key: "length"),
         MacListColumn(title: EditRelease.Words.yourFile, width: .flexible, key: "yourFile"),
         MacListColumn(title: EditRelease.Words.itsLength, width: .fixed(80), key: "itsLength"),
         MacListColumn(title: "", width: note, key: "note")]
    }
}
