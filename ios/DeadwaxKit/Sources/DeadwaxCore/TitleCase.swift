import Foundation

/// Title Case (notes/ios.md "Title Case (2 Dec)"; James, 1 Dec: "let's make sure headings use appropriate
/// capitalization" - asked what he meant, "Title Case, buttons too" - and of the web, "Apps only for now"). Both apps
/// draw their headings, buttons and menu items in title case, made here from the words they already hold - the web's,
/// in sentence case, which stay the source: nothing in Core's words changes, and every test tying them to the web stays
/// exact. The apps call this where a word is drawn in one of those roles, never on the constant (the same constant can
/// be a heading in one place and a mark in another), and each component that draws every box title, group heading,
/// column heading or button of its kind calls it once.
///
/// The rule is App Design's (deadwax-plans/capitalization.md), Apple's title style:
/// - the first word and the last are capitalized, and every word between but these, which are lower case in the
///   middle: the articles (a, an, the), the coordinating conjunctions (and, but, or, nor, for) and a CLOSED list of
///   prepositions (to, in, on, of, at, by, from, with, as, into, per) - so "up", "off", "out" and "over" are capitalized;
/// - a preposition that is part of a verb on the verb list is capitalized: sign in, sign out, log in, turn on, turn off,
///   set up ("Set Up Navidrome");
/// - the word after a "·", a ":" or a " - " counts as a first word ("Credits · On This Song", "Speed 1.50x - Back to
///   Normal Speed");
/// - both halves of a hyphenated word ("Folder Off-Convention");
/// - kept exactly: deadwax (always lower case), slskd, and any word already carrying a capital inside it (iPhone, macOS,
///   MusicBrainz, AutoEq's, GitHub); "id" as a word is "ID"; an initialism stays as it is (CD, EQ, FLAC);
/// - a number, a count or a unit is untouched ("Show All 14", "Another Source · 2 Left", "320 kbps", "24-bit") - the words
///   beside it follow the rule.
/// Capitalizing a word raises its first letter and nothing else ("Last.fm" stays as it is).
///
/// A question is a sentence and stays as it is, even as a heading, a page title or a button (App Design, 2 Dec: "Which
/// artist is this?", "Not them?", "Delete this album?") - so a component that titles every heading of its kind can
/// still draw one.
///
/// Names that are data - an album's, a song's, an artist's, a playlist's, a person's, an output's - are never titled:
/// `named` titles a template's words with the name held in its place, and puts the name back byte for byte ("Next from
/// Wilco (The Album)", "Use for Sennheiser hd 600").
public enum TitleCase {
    /// Lower case in the middle: the articles, the coordinating conjunctions, the closed list of prepositions.
    public static let minor: Set<String> = [
        "a", "an", "the",
        "and", "but", "or", "nor", "for",
        "to", "in", "on", "of", "at", "by", "from", "with", "as", "into", "per",
    ]

    /// The verb phrases whose preposition is capitalized: App Design's list (sign in, sign out, log in, turn on, turn
    /// off - and, 2 Dec, set up). Only "in" and "on" of these are on the lowered list; the others are capitalized anyway.
    public static let verbPhrases: [(verb: String, particle: String)] = [
        ("sign", "in"), ("sign", "out"), ("log", "in"), ("turn", "on"), ("turn", "off"), ("set", "up"),
    ]

    /// Kept exactly as they are, whatever their place.
    public static let kept: Set<String> = ["deadwax", "slskd"]

    /// Units, untouched after a number ("320 kbps", "44.1 kHz or More", "12 GB").
    public static let units: Set<String> = ["kbps", "kb/s", "khz", "hz", "db", "kb", "mb", "gb", "tb", "ms", "s", "min",
                                            "h", "x", "bit"]

    /// What stands for a name in a template while its words are titled: a character of the private use area, never in
    /// the words themselves.
    static let slot: Character = "\u{E000}"

    /// The words, in title case.
    public static func title(_ words: String) -> String {
        guard !words.isEmpty, !isQuestion(words) else { return words }
        // pieces: words and the runs of space between them, so every space and line break is put back as it was
        var pieces: [(word: Bool, text: String)] = []
        var current = ""
        var inWord = false
        for ch in words {
            let space = ch == " " || ch == "\n" || ch == "\t"
            if space == inWord, !current.isEmpty {
                pieces.append((inWord, current))
                current = ""
            }
            inWord = !space
            current.append(ch)
        }
        if !current.isEmpty { pieces.append((inWord, current)) }

        let wordIndices = pieces.indices.filter { pieces[$0].word }
        // a word that only separates ("·", "-", "–", "—") and a word ending in ":" start a new first word after them
        func separates(_ text: String) -> Bool { ["\u{00B7}", "-", "\u{2013}", "\u{2014}"].contains(text) }
        func spoken(_ text: String) -> Bool { text.contains(where: { $0.isLetter || $0.isNumber || isSlot($0) }) }

        var firsts = Set<Int>()
        var expectFirst = true
        for i in wordIndices {
            let text = pieces[i].text
            if separates(text) {
                expectFirst = true
                continue
            }
            if expectFirst, spoken(text) {
                firsts.insert(i)
                expectFirst = false
            }
            if text.hasSuffix(":") { expectFirst = true }
        }
        let last = wordIndices.last { spoken(pieces[$0].text) }

        var out = pieces
        var previous: String? = nil   // the word before, its letters lower case: for the verb list, and "a number before"
        for i in wordIndices {
            let text = pieces[i].text
            let core = letters(text).lowercased()
            let particle = previous.map { verb in verbPhrases.contains { $0.verb == verb && $0.particle == core } } ?? false
            let afterNumber = previous.map { $0.first?.isNumber ?? false } ?? false
            out[i].text = word(text, first: firsts.contains(i), last: i == last, particle: particle, afterNumber: afterNumber)
            previous = spoken(text) ? (core.isEmpty ? text : core) : previous
        }
        return out.map(\.text).joined()
    }

    /// A template's words in title case, with a name in it that is never touched: `template` is given a stand-in for
    /// the name, its words are titled with the stand-in counting as a word, and the name goes back in its place.
    public static func named(_ name: String, _ template: (String) -> String) -> String {
        let made = title(template(String(slot)))
        return made.replacingOccurrences(of: String(slot), with: name)
    }

    /// Two names in one template.
    public static func named(_ first: String, _ second: String, _ template: (String, String) -> String) -> String {
        let other = Character(Unicode.Scalar(0xE001 as UInt32)!)
        let made = title(template(String(slot), String(other)))
        return made.replacingOccurrences(of: String(slot), with: first).replacingOccurrences(of: String(other), with: second)
    }

    /// One word, in its place.
    static func word(_ text: String, first: Bool, last: Bool, particle: Bool, afterNumber: Bool) -> String {
        // a name's stand-in, and any word holding one, are left as they are
        if text.contains(where: isSlot) { return text }
        let core = letters(text)
        let lower = core.lowercased()
        guard !core.isEmpty else { return text }
        // a number - and a word made from one, "24-bit", "1.50x", "24/192" - is untouched
        if let start = text.first(where: { $0.isLetter || $0.isNumber }), start.isNumber { return text }
        if afterNumber && units.contains(lower) { return text }
        if kept.contains(lower) || kept.contains(possessor(lower)) { return lowered(text) }
        if lower == "id" { return replacingCore(text, with: "ID") }
        if text.contains("-") {
            // both halves: each part capitalized as a word of its own (a part already carrying a capital inside kept,
            // and - after review - a kept word kept: "deadwax-made")
            let parts = text.split(separator: "-", omittingEmptySubsequences: false).map { (part: Substring) -> String in
                let p = String(part)
                let low = letters(p).lowercased()
                if kept.contains(low) || kept.contains(possessor(low)) { return lowered(p) }
                return innerCapital(letters(p)) ? p : raised(p)
            }
            return parts.joined(separator: "-")
        }
        if innerCapital(core) { return text }
        if minor.contains(lower) && !first && !last && !particle { return lowered(text) }
        return raised(text)
    }

    /// A question: its last mark (after any closing quote or bracket) is "?" - or (after review) it is one before a
    /// bracketed part at its end, "Delete this album? (no undo)". Never titled.
    public static func isQuestion(_ words: String) -> Bool {
        let closing: Set<Character> = ["\"", "'", ")", "\u{201D}", "\u{2019}"]
        guard let mark = words.reversed().first(where: { !$0.isWhitespace && !closing.contains($0) }) else { return false }
        if mark == "?" { return true }
        // look past a bracketed part at the end, back to its opening bracket
        var rest = Substring(words)
        while let end = rest.last, end.isWhitespace { rest = rest.dropLast() }
        guard let close = rest.last, close == ")" || close == "]",
              let open = rest.lastIndex(of: close == ")" ? "(" : "[") else { return false }
        return isQuestion(String(rest[..<open]))
    }

    /// A name's stand-in: a character of the private use area, U+E000 and on.
    static func isSlot(_ ch: Character) -> Bool {
        ch.unicodeScalars.contains { (0xE000...0xE0FF).contains($0.value) }
    }

    /// A word without its "'s" ("deadwax's" -> "deadwax").
    static func possessor(_ lower: String) -> String {
        for end in ["'s", "\u{2019}s"] where lower.hasSuffix(end) { return String(lower.dropLast(end.count)) }
        return lower
    }

    /// The letters of a word, without what stands around them ("(The" -> "The", "album…" -> "album", "it's" -> "it's").
    static func letters(_ text: String) -> String {
        let scalars = Array(text)
        guard let a = scalars.firstIndex(where: { $0.isLetter || $0.isNumber }),
              let b = scalars.lastIndex(where: { $0.isLetter || $0.isNumber }) else { return "" }
        return String(scalars[a...b])
    }

    /// A capital after the first letter: iPhone, macOS, MusicBrainz, AutoEq's - and an initialism, CD, EQ, FLAC.
    static func innerCapital(_ core: String) -> Bool {
        core.dropFirst().contains { $0.isUppercase }
    }

    /// Its first letter raised, nothing else.
    static func raised(_ text: String) -> String {
        guard let at = text.firstIndex(where: { $0.isLetter }) else { return text }
        return text.replacingCharacters(in: at...at, with: String(text[at]).uppercased())
    }

    /// Its first letter lowered, nothing else - a minor word written with a capital in the middle.
    static func lowered(_ text: String) -> String {
        guard let at = text.firstIndex(where: { $0.isLetter }) else { return text }
        return text.replacingCharacters(in: at...at, with: String(text[at]).lowercased())
    }

    /// The word with its letters replaced, what stands around them kept.
    static func replacingCore(_ text: String, with core: String) -> String {
        let found = letters(text)
        guard let range = text.range(of: found) else { return text }
        return text.replacingCharacters(in: range, with: core)
    }
}

extension String {
    /// These words in title case (TitleCase.title): a heading's, a button's, a menu item's - drawn, never stored.
    public var titled: String { TitleCase.title(self) }
}
