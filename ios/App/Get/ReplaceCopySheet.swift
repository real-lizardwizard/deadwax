import DeadwaxCore
import SwiftUI

/// (F4c - notes/ios.md "Find Another Copy, the ask (F4c)") The one question before a copy takes an album's place (the
/// web's app/ReplaceConfirm.tsx), a sheet over Sources on both devices, in Remove a Person's parts: which album and what
/// it is now, what would take its place and on what condition, what is kept of the old songs, what happens when a copy
/// fails, and - in red - that there is no undo; then Get and Replace, the red button, and Cancel.
///
/// - CANCEL IS THE ONE THE KEYS PRESS: Return and Escape both, on the Mac, wherever the keyboard is - the red button has
///   no key at all. The sheet pulled down on the phone is a Cancel too.
/// - What the copy you have IS: the album's files read as the sheet opens, and never waited on - it opens saying what the
///   library's scan knows ("FLAC · 412 MB") and that line becomes "FLAC 24/96" when they are in. A read that fails leaves
///   it as it was; nothing of it is an error to show.
/// - Out of reach, Get and Replace is off with the rest of deadwax: nothing could be asked of it.
/// - It sends nothing itself: `replace` is Sources' (SourcesSearch.replace), which takes the question's one consent.
/// - The second tap of a double tap on the copy's Get can land on the red button: it says when it has come up (`isUp`,
///   SheetUp), and a press before it has been up for half a second does nothing (CopyAsking). The button isn't drawn dim
///   for that long: nobody who has read the question is that quick.
struct ReplaceCopySheet: View {
    let question: CopyQuestion
    let isUp: () -> Void
    let cancel: () -> Void
    let replace: () -> Void

    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    /// The album's files, once they are read.
    @State private var files: [AlbumFile]?

    var body: some View {
        let words = question.words(files: files)
        NavigationStack {
            PeopleSheetPage {
                VStack(alignment: .leading, spacing: SettingsLook.fieldGap) {
                    ForEach(words.lines.dropLast(), id: \.self) { (line: String) in
                        PeopleLine(text: line)
                    }
                    Text(words.lines.last ?? "")
                        .font(Typeface.Look.text(.field))
                        .foregroundStyle(DWPalette.redChipText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(words.action.titled, action: replace)
                    .buttonStyle(DWButtonStyle(kind: .danger, size: .large, fills: true))
                    .disabled(!reachability.online)
            }
            // a question, so a sentence as it is (TitleCase), the album's name in it as it is
            .navigationTitle(words.title)
            .navigationBarTitleDisplayMode(.inline)
            .editOutOfReach(!reachability.online)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(words.cancel.titled, role: .cancel, action: cancel)
                        .escapeCloses()
                }
            }
            // Return is Cancel's too: a button has one key, so the other is held here, drawn as nothing
            .background {
                Button(role: .cancel, action: cancel) { Color.clear }
                    .returnCancels()
                    .focusable(false)
                    .frame(width: 0, height: 0)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
        }
        .presentationBackground(ManageLook.sheetGround)
        .background(SheetUp(up: isUp))
        .task {
            guard let client = server.client else { return }
            files = try? await client.albumFiles(folder: question.target.path)
        }
    }
}
