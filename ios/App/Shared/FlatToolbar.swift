import SwiftUI

/// No circle behind a bar's items (notes/ios.md "No circles in the bars (27 Nov)"; James, 27 Nov: "Also circular buttons
/// in album artist and playlist pages are a no-no"). On iOS 26 and later the navigation bar draws its items on glass - "a
/// glass background effect that is shared with other items in the same logical grouping", as SwiftUI's
/// `sharedBackgroundVisibility(_:)` says - which is the circle behind Edit and the •••. `flatToolbar { … }` is `toolbar {
/// … }` with that hidden, so each item is its words or its glyph straight on the page, as iAlbum, iArtist and iPlaylist
/// draw the top (Edit in the accent's words, the ••• a bare glyph): "Hiding the effect will cause the item to be placed in
/// its own grouping" (SwiftUI's words again), so Edit and the ••• are two, side by side, with no capsule round the pair.
///
/// Before iOS 26 there is no glass to hide: the toolbar is as it was. On the Mac, whose toolbars are its own (its pages'
/// MacToolbar, and the window's toolbar SwiftUI draws there), the toolbar is as it was too - `Platform.mac`, so nothing of
/// the Mac's frame changes.
///
/// Why the page's whole toolbar and not each item: the OS's version is asked of a view, as Now Playing's sheetTopItems
/// and Edit album's matchedChip ask it - a ViewBuilder's `if #available` is safe on every iOS the app runs on. Asked of a
/// ToolbarContent, under the app's iOS 17.0, it is ToolbarContentBuilder's `buildLimitedAvailability(_:)`, which SwiftUI
/// makes for iOS 17.5 and later.
extension View {
    @ViewBuilder
    func flatToolbar<Items: ToolbarContent>(@ToolbarContentBuilder _ items: () -> Items) -> some View {
        if Platform.mac {
            toolbar(content: items)
        } else if #available(iOS 26.0, *) {
            toolbar { items().sharedBackgroundVisibility(.hidden) }
        } else {
            toolbar(content: items)
        }
    }
}
