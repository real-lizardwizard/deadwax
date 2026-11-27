import Foundation

/// The way back on a page pushed on one of the phone's tabs, on iOS 26 and later (notes/ios.md "No circles in the bars
/// (27 Nov)"; James, 27 Nov: "Also circular buttons in album artist and playlist pages are a no-no"). iOS 26 draws its own
/// back button on a circle of glass, and nothing in the SDK takes the glass from iOS's own back button, so the app draws
/// its own - PhoneBack, `‹ Library` in the accent's words, with no face (ios/App/Shared/AppBack.swift) - and keeps iOS's
/// swipe back through UIKit's own gesture, deciding here when it may begin. The rules alone, the device's nothing:
/// tested on Linux (PhoneBackRuleTests).
public enum PhoneBackRule {
    /// Whether the swipe back may begin on a page drawing the app's back: only with a page under it (`pages`, the stack's
    /// count, more than one - the root is never popped), never while a push or a pop is already under way (`moving`), and
    /// never while the page has put its way back away (`hidden` - People and Change password while they write, as they
    /// hid iOS's own).
    public static func swipeBegins(pages: Int, moving: Bool, hidden: Bool) -> Bool {
        pages > 1 && !moving && !hidden
    }

    /// The page under's name, as iOS's own back button takes it from that page's navigation item: its back item's title,
    /// else its back title, else its title - the first with any words in it. Nil: it has none, and the back says Back.
    public static func name(backItem: String?, backTitle: String?, title: String?) -> String? {
        for one in [backItem, backTitle, title] {
            if let one, !one.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return one }
        }
        return nil
    }

    /// The back's words: the page under's name while it takes no more than a third of the page's width as the back draws
    /// it (`nameWidth`, measured, against `pageWidth`), else "Back" - as iOS's own back gives way to "Back" beside a long
    /// name, so the bar's own buttons keep their room. "Back" too with no name. Before the page has been measured (a width
    /// of 0) the name is drawn.
    public static func words(name: String?, nameWidth: Double, pageWidth: Double) -> String {
        guard let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return PhonePieceWords.backAlone
        }
        if pageWidth > 0 && nameWidth > pageWidth / longest { return PhonePieceWords.backAlone }
        return name
    }

    /// The part of the page's width the name may take, as its denominator: a third.
    public static let longest: Double = 3
}
