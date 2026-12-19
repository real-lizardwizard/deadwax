import DeadwaxCore
import SwiftUI

/// Library care > Fake FLACs (F3a - notes/ios.md "Fake FLACs in the apps' Library care (F3a)"; the web's lists under its
/// fourth run): what the last fake FLAC check found, a group for each thing it found - Flagged, Borderline, An odd song,
/// Couldn't be read, Couldn't be checked, each with how many - and in each the albums, their name and one line of
/// evidence in the server's words (AudioCheck.line). Drawn flat, as Library care is. Pushed from Library care's row ("12
/// albums listed"); there is nothing to read here - the lists are the run's, held by the app (CareRunModel), and kept
/// until the next run.
///
/// A row opens Edit album on its folder, carrying Library care's model: what the editor does to the folder comes back
/// (CareRunModel.heard) - a rename and the row opens the folder as it is now; a delete and the row stays, marked Deleted,
/// opening nothing. One VoiceOver element a row: its name, its line, Deleted when it is.
struct FakeFlacsScreen: View {
    @Environment(CareRunModel.self) private var care

    var body: some View {
        Group {
            if let found = care.runs.checkFound, AudioCheck.listed(found) > 0 {
                SettingsPage {
                    ForEach(AudioCheck.Group.allCases, id: \.self) { (group: AudioCheck.Group) in
                        let listed: [AudioCheck.FoundRow] = found.rows(group)
                        if !listed.isEmpty {
                            // by their place: a rename can give two rows of a group one folder, and the lists never
                            // reorder (the web keys them so too)
                            PhoneGroup(legend: "\(group.title) \u{b7} \(listed.count)") {
                                ForEach(Array(listed.enumerated()), id: \.offset) { (_: Int, row: AudioCheck.FoundRow) in
                                    FoundRowView(row: row)
                                }
                            }
                        }
                    }
                }
            } else {
                // a run under way, or another person's gone: nothing listed until a run is over
                ContentUnavailableView {
                    Label(AudioCheck.title.titled, systemImage: "waveform")
                } description: {
                    Text(nothingListed)
                }
            }
        }
        .navigationTitle(AudioCheck.title.titled)
    }

    /// Said in place of the lists: where a new run is, or that the last one listed none.
    private var nothingListed: String {
        if let now = care.runs.checking { return AudioCheck.checking(now.run) }
        return AudioCheck.listedLine(0)
    }
}

/// An album the check found something about: its name, its line of evidence, the chevron - Edit album on its folder. A
/// row Edit album has deleted since stays, dimmed and marked, and opens nothing.
private struct FoundRowView: View {
    let row: AudioCheck.FoundRow

    @Environment(CareRunModel.self) private var care
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        Button {
            guard !row.deleted else { return }
            navigation.editAlbum(AlbumEditRequest(target: .folder(row.path), care: care))
        } label: {
            HStack(alignment: .center, spacing: CareLook.gap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(Typeface.Phone.text(.row))
                        .foregroundStyle(DWPalette.text)
                    if row.deleted {
                        DWChip(words: NeedsLook.RowMark.deleted.words)
                    }
                    if !row.line.isEmpty {
                        Text(row.line)
                            .font(Typeface.Phone.text(.small))
                            .foregroundStyle(DWPalette.t2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !row.deleted {
                    PhoneChevron()
                }
            }
            .padding(.vertical, CareLook.rowPad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }
        }
        .buttonStyle(.plain)
        .disabled(row.deleted)
        .opacity(row.deleted ? DWPalette.off : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.name, row.deleted ? NeedsLook.RowMark.deleted.words : nil, row.line.isEmpty ? nil : row.line]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityAddTraits(row.deleted ? [] : .isButton)
    }
}
