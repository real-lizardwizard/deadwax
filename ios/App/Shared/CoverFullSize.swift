import DeadwaxCore
import SwiftUI
import UIKit

// (U7a - notes/ios.md "U7a: every cover on the Mac opens full size (3 Dec)"; James: "Click the cover") On the Mac a click
// on any album's cover opens it full size in the one viewer (CoverViewer), over the window it is in - (7 Dec) but the
// Library's tiles' and rows'. The click, its VoiceOver button or action and the presenter are the Mac's (App/Mac's
// MacCoverClick.swift, through Platform's Mac half); what is here is what the shared cover views and the viewer need on
// both: what a cover view shows, and the window's presenter. Nothing here changes the phone - nothing reads either
// there.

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

/// The window's cover viewer (App Design's answer 3: one presenter for each window): what every cover's click hands its
/// picture to. Put on the main window's root by `coverPresenter()` - on RootView's desktop frame, never in
/// DesktopFrame.swift - and on each sheet that shows a cover (Album Info, Compare covers, a file's every tag), whose
/// cover opens over the sheet's own window and never closes it (App Design's answer 4). The player bar keeps its own.
/// One at a time: a click while one is up does nothing.
@MainActor
@Observable
final class CoverPresenter {
    /// The cover up, while one is.
    var viewing: ViewedCover?

    /// The viewer, on this cover - unless one is up already.
    func show(_ cover: ViewedCover) {
        guard viewing == nil else { return }
        CoverViewing.put(cover, into: Binding(get: { self.viewing }, set: { self.viewing = $0 }))
    }
}

extension EnvironmentValues {
    /// (U7a) The window's cover presenter - the Mac's alone (`coverPresenter()`); nil on the phone, where nothing opens
    /// a cover this way.
    @Entry var showCover: CoverPresenter? = nil
}
