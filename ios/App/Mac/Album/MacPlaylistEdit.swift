import DeadwaxCore
import SwiftUI

/// A playlist's Edit on the Mac, as its board draws it (MacPlaylistEdit.dc.html; notes/ios.md "The Mac's playlist Edit,
/// as drawn"), in PlaylistView's place while Edit is open - MacPlaylistPage hands it the desk's `form`. PlaylistView keeps
/// the model, every write, question and Escape; this draws.
///
/// - The page's toolbar (.bar): Cancel, "Edit Playlist", Done (the accent's, 72 at least) - Cancel PlaylistView's own,
///   with its question; Done its `done(_:)`, dimmed as the phone's.
/// - Done's refusal across the page under it; then the top row: Picture (350, the box with its cover edged and taking a
///   drop - none when this server keeps no picture) beside Playlist (Name, Description, Sharing). Narrower than the
///   Playlist group's 300 beside Picture - a page under 16 + 350 + 14 + 300 + 16 = 696, measured - Picture above
///   Playlist, each the page's width.
/// - Songs, taking the rest - and the only part that scrolls: a header of its own (no key: nothing kept, dragged or
///   hidden), the rows a List in edit mode - the phone's red (-), #, the title with its artist, the album, the length,
///   the List's grip - each at View > Row Size's height; the songs not listed just now under it.
/// - The foot: Delete Playlist… (PlaylistView's own, with its question), and why it failed beside it.
struct MacPlaylistEdit: View {
    let model: PlaylistPageModel
    let form: PlaylistEditDesk

    @Environment(\.macRowSize) private var rowSize
    @GestureState private var drag: MacColumnDrag? = nil
    @State private var hover = MacColumnHover()
    @State private var front = MacColumnsFront()
    /// The page's width (whether the top row stacks), and the songs' table's (the header's columns).
    @State private var page: Double = 0
    @State private var table: Double = 0

    /// The board's columns (.cols): the (-), #, Title taking what the others leave, Album, Length, the grip's.
    static let columns = [
        MacListColumn(title: "", width: .fixed(30), key: "remove"),
        MacListColumn(title: MacAlbumFacts.Words.number, width: .fixed(46), key: "number"),
        MacListColumn(title: MacAlbumFacts.Words.title, width: .flexible, key: "title"),
        MacListColumn(title: MacAlbumFacts.Words.album, width: .fixed(190), key: "album"),
        MacListColumn(title: MacAlbumFacts.Words.length, width: .fixed(66), key: "length"),
        MacListColumn(title: "", width: .fixed(34), key: "move"),
    ]

    /// The board's numbers: the page's sides, the top row 22 down, 14 between the groups, Picture 350, Songs 18 under
    /// them, the foot 48, the (-) 16 - and (App Design's) the Playlist group's least beside Picture, 300.
    private enum Drawn {
        static let side: CGFloat = 16
        static let top: CGFloat = 22
        static let gap: CGFloat = 14
        static let picture: CGFloat = 350
        static let least: CGFloat = 300
        static let songsAbove: CGFloat = 18
        static let foot: CGFloat = 48
        static let remove: CGFloat = 16
        /// 696: below it, the top row stacks.
        static let stacksBelow = Double(side + picture + gap + least + side)
    }

    var body: some View {
        MacPage {
            form.cancel
                .buttonStyle(DWButtonStyle())
            Spacer(minLength: 0)
            Text(PlaylistWords.editPlaylist.titled)
                .font(Typeface.Mac.text(.small))
                .foregroundStyle(DWPalette.t2)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                form.done()
            } label: {
                Text((model.saving ? PlaylistWords.saving : PlaylistWords.done).titled)
                    .frame(minWidth: 72)
            }
            .buttonStyle(DWButtonStyle(kind: .pri))
            .disabled(model.busy || model.needsName)
            .accessibilityFocused(form.focus, equals: .toggle)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                if let failure = model.editFailure {
                    ErrorNote(failure)
                        .padding([.top, .horizontal], Drawn.side)
                }
                top
                    .padding(.top, Drawn.top)
                    .padding(.horizontal, Drawn.side)
                MacGroupBox(legend: PlaylistWords.songsHeading, ground: DWPalette.bg) {
                    songs
                }
                .padding(.top, Drawn.songsAbove)
                .padding(.horizontal, Drawn.side)
                .frame(maxHeight: .infinity)
                HStack(spacing: 8) {
                    form.delete
                        .buttonStyle(DWButtonStyle(kind: .danger))
                    if let failure = model.deleteFailure {
                        ErrorNote(failure)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Drawn.side)
                .frame(minHeight: Drawn.foot)
            }
            .font(Typeface.Mac.text(.base))
            .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                Double(frame.size.width)
            } action: { (now: Double) -> Void in
                page = now
            }
        }
    }

    /// Picture beside Playlist - or, the page narrower than 696, above it, both the page's width.
    private var top: some View {
        let stacked = page > 0 && page < Drawn.stacksBelow
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: Drawn.gap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Drawn.gap))
        return layout {
            if model.picture != nil {
                MacGroupBox(legend: PlaylistPicture.Words.heading, ground: DWPalette.bg) {
                    PlaylistPictureBox(model: model, photos: form.photos, files: form.files, edge: MacPalette.coverEdge)
                }
                .frame(width: stacked ? nil : Drawn.picture)
            }
            MacGroupBox(legend: PlaylistWords.playlistGroup, ground: DWPalette.bg) {
                fields
            }
            .disabled(model.busy)
        }
    }

    /// Name and Description, each kept within its bound as the phone's are; Sharing, the Mac's own switch - its note
    /// its help tag and VoiceOver's hint.
    private var fields: some View {
        VStack(alignment: .leading, spacing: 0) {
            DWFieldRow(label: PlaylistWords.nameField) {
                DWField(prompt: "", text: form.name)
            }
            .onChange(of: model.edit?.name) { (was: String?, typed: String?) -> Void in
                guard let was, let typed else { return }
                let kept = PlaylistEdit.typed(typed, was: was, max: PlaylistRules.nameMax)
                if kept != typed { model.edit?.name = kept }
            }
            if model.needsName {
                Text(PlaylistWords.needsAName)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.redChipText)
                    .padding(.leading, CGFloat(DWLook.here.labelWidth) + 8)
            }
            DWFieldRow(label: PlaylistWords.descriptionField) {
                DWField(prompt: PlaylistWords.descriptionNone, text: form.comment)
            }
            .onChange(of: model.edit?.comment) { (was: String?, typed: String?) -> Void in
                guard let was, let typed else { return }
                let kept = PlaylistEdit.typed(typed, was: was, max: PlaylistRules.commentMax)
                if kept != typed { model.edit?.comment = kept }
            }
            // .field: Sharing's label as DWFieldRow draws one; the switch VoiceOver's, its words beside it
            HStack(spacing: 8) {
                let words = PlaylistWords.sharedWithEveryone.titled
                Text(PlaylistWords.sharingField)
                    .font(Typeface.Look.text(.fieldLabel))
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(1)
                    .frame(width: CGFloat(DWLook.here.labelWidth), alignment: .trailing)
                    .accessibilityHidden(true)
                Toggle(isOn: form.shared) { Text(words) }
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(DWPalette.acc)
                    .controlSize(.small)
                    .accessibilityHint(PlaylistWords.sharedNote)
                Text(words)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CGFloat(DWLook.here.fieldRowHeight))
            .help(PlaylistWords.sharedNote)
        }
    }

    /// The songs' table in its edged box, and the songs not listed just now under it.
    private var songs: some View {
        let head = MacColumnHeader(columns: Self.columns, controls: [0, 5], key: nil, hideable: false, sort: nil,
                                   coverGrowth: nil, rowSize: rowSize, scrollsAtLeast: false, drag: $drag,
                                   hover: hover, front: front)
        let fit = head.fit(table)
        let rows = model.edit?.rows ?? []
        let byID = Dictionary(model.songs.map { (song: Song) -> (String, Song) in (song.id, song) },
                               uniquingKeysWith: { (first: Song, _: Song) -> Song in first })
        return VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                head.header(fit)
                List {
                    ForEach(Array(rows.enumerated()), id: \.element.key) { (index: Int, row: PlaylistEditRow) in
                        line(row, index: index, count: rows.count, song: byID[row.id], fit: fit)
                    }
                    .onMove { (source: IndexSet, destination: Int) -> Void in
                        guard let from = source.first else { return }
                        form.move(from, UpNextWords.movedTo(from: from, destination: destination))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .listSectionSpacing(0)
                .environment(\.defaultMinListRowHeight, 0)
            }
            .onGeometryChange(for: Double.self) { (frame: GeometryProxy) -> Double in
                Double(frame.size.width)
            } action: { (now: Double) -> Void in
                table = now
            }
            .padding(1)
            .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
            if model.hidden > 0 {
                Text(PlaylistRules.hiddenEditWords(model.hidden))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A song's row (.row): the phone's red (-), which takes it out at once; #; the title with its artist; the album and
    /// the length, the song's own; the List draws the grip in the last column. One VoiceOver element, its (-) left out:
    /// Move up, Move down and Remove its actions, as the phone's row.
    private func line(_ row: PlaylistEditRow, index: Int, count: Int, song: Song?, fit: MacColumnFit) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Button {
                form.remove(index)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(DWPalette.redText, DWPalette.redFace)
                    .font(Typeface.symbol(size: Drawn.remove))
                    .frame(width: CGFloat(fit.width(0)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.busy)
            .accessibilityHidden(true)
            Text(String(index + 1))
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
                .padding(.horizontal, 10)
                .frame(width: CGFloat(fit.width(1)), alignment: .leading)
            HStack(spacing: 6) {
                Text(row.title)
                if !row.artist.isEmpty {
                    Text(row.artist)
                        .foregroundStyle(DWPalette.t2)
                }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(song?.album ?? "")
                .foregroundStyle(DWPalette.t2)
                .padding(.horizontal, 10)
                .frame(width: CGFloat(fit.width(3)), alignment: .leading)
            Text(Format.trackTime(song?.duration))
                .font(Typeface.Mac.mono(.small))
                .foregroundStyle(DWPalette.t2)
                .padding(.horizontal, 10)
                .frame(width: CGFloat(fit.width(4)), alignment: .leading)
        }
        .lineLimit(1)
        .foregroundStyle(DWPalette.head)
        .frame(height: CGFloat(rowSize.rowHeight))
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground((index % 2 == 1 ? MacPalette.rowStripe : Color.clear)
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowline) })
        .moveDisabled(model.busy)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.title, row.artist].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityActions {
            if index > 0 {
                Button(UpNextWords.moveUp(row.title)) { form.move(index, index - 1) }
            }
            if index < count - 1 {
                Button(UpNextWords.moveDown(row.title)) { form.move(index, index + 1) }
            }
            Button(UpNextWords.remove(row.title)) { form.remove(index) }
        }
        .accessibilityFocused(form.focus, equals: .row(row.key))
    }
}
