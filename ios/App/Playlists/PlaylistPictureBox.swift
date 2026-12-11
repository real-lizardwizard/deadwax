import DeadwaxCore
import SwiftUI
import UIKit

extension PlaylistPageModel: ChoosesPicture {}

/// (P3b - notes/ios.md "A playlist's picture, P3b") Edit's Picture box, both devices': the cover as Done would leave it
/// beside Choose a Picture… (the phone's Photo Library and Choose File…, the Mac's Open panel), Remove Picture and the
/// line under them - or why this server keeps no picture. Sent by Done.
///
/// (The Mac's playlist Edit, as drawn - notes/ios.md) With an `edge`, the box is the Mac's form's Picture group's: no
/// heading of its own (the group's legend says it), the cover edged and taking a picture dropped on it - P3a's drop,
/// made ready as a chosen one, its edge lit while one is held over it and Choose a Picture… would take it - and the
/// board's line saying so. Nothing is pasted.
struct PlaylistPictureBox: View {
    let model: PlaylistPageModel
    @Binding var photos: Bool
    @Binding var files: Bool
    /// (The Mac's playlist Edit) The cover's edge, in the Mac's group - nil on the phone.
    var edge: Color? = nil

    @State private var mine: UIImage?
    /// (The Mac's playlist Edit) A picture held over the cover.
    @State private var over = false

    /// The edge lit: a picture over the cover, while one would be taken.
    private var lit: Bool { over && model.canChoose }

    private var side: CGFloat { Platform.mac ? 150 : 112 }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            if edge != nil {
                cover
                    .pictureDrop(over: $over) { (data: Data) -> Bool in
                        model.choose(failed: OwnPicture.Words.unreadable) { data }
                    }
            } else {
                cover
            }
            VStack(alignment: .leading, spacing: edge == nil ? 8 : 6) {
                if edge == nil {
                    Text(PlaylistPicture.Words.heading.titled)
                        .foregroundStyle(DWPalette.t2)
                        .accessibilityAddTraits(.isHeader)
                }
                if case .unavailable(let words)? = model.picture {
                    line(words)
                } else {
                    choose
                    if PlaylistPicture.removes(model.picture ?? .asking, pending: model.pending) {
                        Button(PlaylistPicture.Words.remove.titled) { model.removePicture() }
                            .buttonStyle(DWButtonStyle())
                            .disabled(!model.canChoose)
                    }
                    line(edge == nil ? PlaylistPicture.Words.none : PlaylistPicture.Words.dropNone)
                        .padding(.top, edge == nil ? 0 : 4)
                }
                if let said = model.pictureLine { line(said, colour: DWPalette.text) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.small))
        .padding(.vertical, edge == nil ? 6 : 0)
        .task(id: model.chosen) {
            mine = nil
            guard let ready = model.chosen else { return }
            let scale = min(1, 360 / CGFloat(max(ready.width, ready.height, 1)))
            let size = CGSize(width: CGFloat(ready.width) * scale, height: CGFloat(ready.height) * scale)
            mine = await UIImage(data: ready.bytes)?.byPreparingThumbnail(ofSize: size)
        }
    }

    /// The picture chosen, else the playlist's cover - or, with Remove Picture pressed, its mark on the empty square.
    @ViewBuilder private var cover: some View {
        if model.chosen != nil {
            ZStack {
                Rectangle().fill(Palette.coverEmpty)
                if let mine { Image(uiImage: mine).resizable().scaledToFill() }
            }
            .frame(width: side, height: side).clipShape(DWCorners.coverShape)
            .overlay { if let edge { DWCorners.coverShape.strokeBorder(lit ? DWPalette.acc : edge, lineWidth: 1) } }
            .accessibilityHidden(true)
        } else {
            PlaylistCover(id: model.removing ? nil : model.playlist?.coverArt, side: side, pixels: CoverSize.hero)
                .overlay { if let edge { DWCorners.coverShape.strokeBorder(lit ? DWPalette.acc : edge, lineWidth: 1) } }
        }
    }

    /// The phone's Photo Library or Choose File…; the Mac's Open panel at once (P3a's).
    @ViewBuilder private var choose: some View {
        let label = HStack(spacing: 8) {
            if model.preparing { ProgressView().controlSize(.small) }
            Text(OwnPicture.Words.choose.titled)
        }
        if Platform.mac {
            Button { files = true } label: { label }
                .buttonStyle(DWButtonStyle())
                .disabled(!model.canChoose)
        } else {
            Menu {
                Button(OwnPicture.Words.photoLibrary.titled) { photos = true }
                Button(OwnPicture.Words.chooseFile.titled) { files = true }
            } label: {
                label
            }
            .menuStyle(.button)
            .buttonStyle(DWButtonStyle(kind: .on, fills: true))
            .disabled(!model.canChoose)
        }
    }

    private func line(_ words: String, colour: Color = DWPalette.t3) -> some View {
        Text(words)
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// (P3b) Your password, for the key deadwax sets playlist pictures with as you (POST /me/navidrome_key): in this sheet
/// alone, forgotten as it goes or the sign-in or Now Playing comes over it. Kept: the sheet goes and Done goes on
/// (`kept`); Cancel: Edit as it was, the picture still chosen.
struct PlaylistKeySheet: View {
    let ask: PlaylistPageModel.KeyAsk
    let model: PlaylistPageModel
    let kept: () -> Void

    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation
    @State private var form = NavidromeKeyForm()
    @State private var sending = false
    @State private var said: String?
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(PlaylistPicture.Words.keyTitle.titled)
                    .font(Platform.mac ? Typeface.Look.text(.field).weight(.semibold) : Typeface.headline)
                    .accessibilityAddTraits(.isHeader)
                Text(ask.words)
                    .fixedSize(horizontal: false, vertical: true)
                SecureField(PlaylistPicture.Words.keyField, text: $form.password)
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.continue)
                    .focused($focused)
                    .onSubmit { send() }
                    .disabled(sending)
                    .modifier(PeopleField(focused: focused))
                Text(PlaylistPicture.Words.keyNote)
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                if let said {
                    Text(said)
                        .foregroundStyle(DWPalette.redChipText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Button(OwnPicture.Words.cancel.titled) { model.keyAsk = nil }
                        .buttonStyle(DWButtonStyle(size: .large))
                        .disabled(sending)
                        .escapeCloses(!sending)
                    Button {
                        send()
                    } label: {
                        HStack(spacing: 8) {
                            if sending { ProgressView().controlSize(.small) }
                            Text((sending ? PlaylistPicture.Words.keyChecking : PlaylistPicture.Words.keyContinue).titled)
                        }
                    }
                    .buttonStyle(DWButtonStyle(kind: .pri, size: .large, fills: true))
                    .disabled(sending || form.password.isEmpty)
                }
            }
            .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.small))
            .foregroundStyle(DWPalette.text)
            .padding(20)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(DWPalette.panel)
        .interactiveDismissDisabled(sending)
        .onAppear { focused = true }
        .onChange(of: server.signInOver != nil) { _, over in if over { forget() } }
        .onChange(of: navigation.nowPlayingShown) { _, shown in if shown { forget() } }
        .onDisappear { forget() }
    }

    private func send() {
        guard !sending, !form.password.isEmpty else { return }
        sending = true
        said = nil
        Task {
            let failed = await model.keepKey(form, client: server.client)
            sending = false
            switch failed {
            case nil:
                forget()
                kept()
            case .say(let words, let emptied)?:
                if emptied { form = NavidromeKeyForm() }
                said = words
                Notice.announce(words)
            case .unavailable?, .signedOut?:
                forget()
            }
        }
    }

    /// The password let go: the sheet went, or the sign-in or Now Playing came over it.
    private func forget() {
        focused = false
        form = NavidromeKeyForm()
    }
}
