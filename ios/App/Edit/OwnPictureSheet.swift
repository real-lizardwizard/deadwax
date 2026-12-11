import CoreTransferable
import DeadwaxCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// (P3a - notes/ios.md "A cover from a picture of your own (P3a)") A picture of your own as the album's cover, from both
/// devices' Artwork: the phone's Photo Library (PhotosPicker, out of the app: no permission asked), Choose File… (the
/// Mac's Choose a Picture…: Files, the Open panel) and the Mac's drop (Platform's `pictureDrop`). Made ready by Core
/// (OwnPicture.prepare: no location is ever sent), then asked about - Replace the Cover? beside the cover now, or, with
/// no cover file, Use This Picture? - its answer EditAlbumModel.sendPicture's.
struct OwnPictureAsk: Identifiable {
    let id = UUID()
    let ready: OwnPicture.Ready
    /// The folder it was chosen for.
    let path: String
    /// A cover file there as it was chosen: the question asks to replace it, and the send says so.
    let replaces: Bool
}

/// (P3b) What a picture chosen is handed to - its bytes read, and made ready - the album's Artwork, a playlist's Edit.
@MainActor
protocol ChoosesPicture: AnyObject {
    @discardableResult
    func choose(failed: String, _ read: @escaping @Sendable () async -> Data?) -> Bool
}

extension EditAlbumModel: ChoosesPicture {}

extension View {
    /// Photo Library while `photos` is up, Files (the Open panel) while `files` is, and the question while the model
    /// holds one.
    func choosesOwnPicture(_ model: EditAlbumModel, photos: Binding<Bool>, files: Binding<Bool>) -> some View {
        choosesPicture(model, photos: photos, files: files)
            .appSheet(item: Binding(get: { model.ownPicture }, set: { (now: OwnPictureAsk?) -> Void in
                if now == nil { model.putPictureDown() }
            })) { (asked: OwnPictureAsk) in
                OwnPictureQuestion(model: model, asked: asked)
                    .macSheet()
                    .sizedSheet(MacFrame.Size(width: 520, height: 470))
            }
    }

    /// (P3b) Photo Library and Files for any chooser - with no question of its own (a playlist's Edit is its own).
    func choosesPicture(_ model: any ChoosesPicture, photos: Binding<Bool>, files: Binding<Bool>) -> some View {
        modifier(OwnPictureChoosing(model: model, photos: photos, files: files))
    }
}

private struct OwnPictureChoosing: ViewModifier {
    let model: any ChoosesPicture
    @Binding var photos: Bool
    @Binding var files: Bool
    @State private var item: PhotosPickerItem?

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $photos, selection: $item, matching: .images, preferredItemEncoding: .current)
            .onChange(of: item) { (_: PhotosPickerItem?, now: PhotosPickerItem?) -> Void in
                guard let now else { return }
                item = nil
                model.choose(failed: OwnPicture.Words.notFromLibrary) { try? await now.loadTransferable(type: Data.self) }
            }
            .fileImporter(isPresented: $files, allowedContentTypes: [.image], allowsMultipleSelection: false) {
                (result: Result<[URL], any Error>) -> Void in
                guard case .success(let urls) = result, let url = urls.first else { return }
                model.choose(failed: OwnPicture.Words.unreadable) { () async -> Data? in
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try? Data(contentsOf: url)
                }
            }
    }
}

/// A picture dropped on the Mac's cover (Platform's `pictureDrop`): a file read where the system put it, else the
/// picture's own bytes (a browser's).
struct DroppedPicture: Transferable, Sendable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { (received: ReceivedTransferredFile) async throws -> DroppedPicture in
            DroppedPicture(data: try Data(contentsOf: received.file))
        }
        DataRepresentation(importedContentType: .image) { (data: Data) async throws -> DroppedPicture in
            DroppedPicture(data: data)
        }
    }
}

/// The question (iEditArtworkReplace): its title, the cover now beside your picture with each one's size (your picture
/// alone with no cover file), what saving does, Cancel and the one action. While it sends neither Cancel nor a swipe
/// puts it down; a refusal is said in it, the action off.
private struct OwnPictureQuestion: View {
    let model: EditAlbumModel
    let asked: OwnPictureAsk

    @Environment(ServerModel.self) private var server
    @State private var mine: UIImage?
    /// The cover now's size, once read - nothing while it is (App Design, P3a).
    @State private var nowSize: String?

    private static let side: CGFloat = 140

    var body: some View {
        let sending = model.sendingPicture
        let ready = asked.ready
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text((asked.replaces ? OwnPicture.Words.replaceTitle : OwnPicture.Words.useTitle).titled)
                    .font(Platform.mac ? Typeface.Look.text(.field).weight(.semibold) : Typeface.headline)
                HStack(alignment: .top, spacing: 14) {
                    if asked.replaces {
                        column(OwnPicture.Words.coverNow, size: nowSize) {
                            FolderCover(path: asked.path, mtime: model.album?.artMtime ?? 0, hasArt: true, pixels: 360)
                                .frame(width: Self.side, height: Self.side).clipShape(DWCorners.coverShape)
                        }
                    }
                    column(OwnPicture.Words.yourPicture,
                           size: OwnPicture.Words.size(width: ready.width, height: ready.height, bytes: ready.bytes.count)) {
                        ZStack {
                            Rectangle().fill(Palette.coverEmpty)
                            if let mine { Image(uiImage: mine).resizable().scaledToFill() }
                        }
                        .frame(width: Self.side, height: Self.side).clipShape(DWCorners.coverShape)
                    }
                }
                Text(OwnPicture.Words.body(ready.kind, replaces: asked.replaces))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                if let refused = model.pictureRefused {
                    Text(refused)
                        .foregroundStyle(DWPalette.redChipText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Button(OwnPicture.Words.cancel.titled) { model.putPictureDown() }
                        .buttonStyle(DWButtonStyle(size: .large))
                        .disabled(sending)
                        .escapeCloses(!sending)
                    Button {
                        Task { await model.sendPicture() }
                    } label: {
                        HStack(spacing: 8) {
                            if sending { ProgressView().controlSize(.small) }
                            Text(action(sending).titled)
                        }
                    }
                    .buttonStyle(DWButtonStyle(kind: .pri, size: .large, fills: true))
                    .disabled(sending || model.pictureRefused != nil || !model.canGet)
                }
            }
            .font(Platform.mac ? Typeface.Look.text(.field) : Typeface.Phone.text(.small))
            .foregroundStyle(DWPalette.text)
            .padding(20)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(DWPalette.panel)
        .interactiveDismissDisabled(sending)
        .task {
            let scale = min(1, 360 / CGFloat(max(ready.width, ready.height, 1)))
            let size = CGSize(width: CGFloat(ready.width) * scale, height: CGFloat(ready.height) * scale)
            mine = await UIImage(data: ready.bytes)?.byPreparingThumbnail(ofSize: size)
        }
        .task {
            guard asked.replaces, let client = server.client, let data = try? await client.libraryArt(path: asked.path),
                  let size = OwnPicture.pixelSize(data) else { return }
            nowSize = TrackInspector.pixels(width: size.width, height: size.height)
        }
    }

    private func action(_ sending: Bool) -> String {
        sending ? EditWords.savingCover : asked.replaces ? OwnPicture.Words.replace : OwnPicture.Words.save
    }

    private func column(_ title: String, size: String?, @ViewBuilder picture: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.titled)
                .font(Platform.mac ? Typeface.Look.text(.smallButton) : Typeface.Phone.text(.extraSmall))
                .foregroundStyle(DWPalette.t2)
            picture()
                .accessibilityHidden(true)
            Text(size ?? " ")
                .font(Platform.mac ? Typeface.Look.mono(.chip) : Typeface.Phone.mono(.extraSmall))
                .foregroundStyle(DWPalette.t3)
        }
    }
}
