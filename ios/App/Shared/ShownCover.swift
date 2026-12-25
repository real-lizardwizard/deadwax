import SwiftUI

/// What a cover view draws, once it has a picture - read by the click over it, so that only a cover shown opens: an
/// empty face, or one still loading, keeps the click it had (App Design, 3 Dec), and the picture is the viewer's at once
/// while the full size is asked. Published by every cover view: CoverImage (and LibraryCover, which is one),
/// ArchiveCover, FolderCover, DiscArtPicture - nil until it has one. The first picture of a subtree wins.
struct ShownCover: PreferenceKey {
    static let defaultValue: UIImage? = nil

    static func reduce(value: inout UIImage?, nextValue: () -> UIImage?) {
        value = value ?? nextValue()
    }
}
