import Foundation

/// (U6a, App Design's answer 4) What a page's Find does with Return - and ↓, where SwiftUI hands the field's ↓ over -
/// beyond typing: `enter` gives the page's list the keyboard on the row it takes it on (MacTable.entering: the selection
/// while it is among the rows found, else the first) and says whether it did. False - nothing found, or no list to take
/// it (Albums in Grid) - leaves the cursor in the field. ↑ on the list's first row never comes back here.
struct FindHooks {
    let enter: @MainActor () -> Bool
    /// (A4b - notes/ios.md "The artist's own search on the Mac, A4b (10 Dec)") A search's own: what Return asks first,
    /// before `enter` (the artist's box, both halves at once) - and Escape's first step, true while it emptied the
    /// words, so the cursor stays (App Design's Q1, B: a search, as the sidebar's). nil for every page's Find.
    var submit: (@MainActor () -> Void)? = nil
    var escape: (@MainActor () -> Bool)? = nil
}
