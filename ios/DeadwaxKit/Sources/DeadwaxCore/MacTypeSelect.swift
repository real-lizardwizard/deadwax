import Foundation

// (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answer 3 of 4 Dec) Type to select in the Mac's
// lists, as a Mac's own lists have it: with a list focused, letters, digits and punctuation typed within a second of
// each other (MacLook.typeSelectPause) make one word, and each one typed selects the first row, in the order drawn, whose
// name starts with the word - the row's first words column (an album's, an artist's, a playlist's or a song's name;
// People's name; a folder's). Both folds count: the sorts' (Fold.key, a leading "The" and a bracketed aside left out) and
// Find's (Fold.findText), so "w" and "the w" both find The Wall. No row so named: the selection stays where it was.
// Space is never typed - it stays Play/Pause, even mid-word - and nor is a press with ⌘, ⌃ or ⌥ (a menu's key, or a
// list's ⌘↑). Pure: the App hands each press in with its own clock, and moves the selection through the very path ↑ and
// ↓ take (MacListKeys).

public struct MacTypeSelect: Sendable, Equatable {
    /// The word typed so far ("" before anything is).
    public private(set) var word = ""
    /// When its last character was typed, in seconds by a clock that only goes forward (the App's uptime) - nil before.
    public private(set) var last: Double?

    public init() {}

    /// A press on a focused list: `characters` as the key typed them, with `held` the keys held. The word it makes - the
    /// word so far and this, typed within the pause of the last; else this alone, a new word - or nil when the press
    /// types nothing (`types`), which leaves the word as it was.
    public mutating func typed(_ characters: String, held: MacMenu.Modifiers, at time: Double) -> String? {
        guard Self.types(characters, held: held) else { return nil }
        if let last, time >= last, time - last <= MacLook.typeSelectPause {
            word += characters
        } else {
            word = characters
        }
        last = time
        return word
    }

    /// Whether a press types into the word: something printable - letters, marks, digits, punctuation and symbols -
    /// with neither ⌘, ⌃ nor ⌥ held (⇧ makes a capital). Never Space or any other blank, and never a key that types
    /// nothing a person reads: an arrow, Home, End, Return, Tab, Escape, Delete, a function key.
    public static func types(_ characters: String, held: MacMenu.Modifiers) -> Bool {
        guard held.isDisjoint(with: [.command, .control, .option]), !characters.isEmpty else { return false }
        return characters.unicodeScalars.allSatisfy(printable)
    }

    static func printable(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .nonspacingMark, .spacingMark, .enclosingMark,
             .decimalNumber, .letterNumber, .otherNumber,
             .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation,
             .finalPunctuation, .otherPunctuation,
             .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol:
            return true
        default:
            return false
        }
    }

    /// The row `word` selects among `names`, in the order they are drawn: the first whose name folded as the sorts fold
    /// it (Fold.key: a leading "The" and a bracketed aside left out) starts with the word folded as Find folds it, the
    /// spaces out of both (Space is never typed, so "the w" is typed "thew") - and (U6a's review, L1) only when no row's
    /// does, the first whose name folded as Find folds it (every word kept) does. So in a list sorted without "The",
    /// "t" lands on Talking Heads, as the sort put it, never on The Beatles drawn under B; and "the w" still finds The
    /// Wall, through the second fold. nil when neither does, or when the word folds to nothing (punctuation alone): the
    /// selection stays where it is.
    public static func match(_ word: String, in names: [String]) -> Int? {
        let typed = squeezed(Fold.findText(word))
        guard !typed.isEmpty else { return nil }
        if let sorted = names.firstIndex(where: { (name: String) -> Bool in squeezed(Fold.key(name)).hasPrefix(typed) }) {
            return sorted
        }
        return names.firstIndex { (name: String) -> Bool in squeezed(Fold.findText(name)).hasPrefix(typed) }
    }

    /// A folded name with its spaces out: a fold leaves single spaces between words, and nothing else that isn't a
    /// letter or a number.
    static func squeezed(_ folded: String) -> String {
        folded.replacingOccurrences(of: " ", with: "")
    }
}
