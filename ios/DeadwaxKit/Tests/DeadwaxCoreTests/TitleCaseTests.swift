import Foundation
import Testing
@testable import DeadwaxCore

/// Title Case (notes/ios.md "Title Case (2 Dec)"): App Design's rule (deadwax-plans/capitalization.md), held to its
/// worked examples and both of its "Ruled 2 Dec" tables, row by row, and to the edge cases its plan named.
struct TitleCaseTests {
    /// capitalization.md's "Worked examples (all from the canvas)", row by row - a row of several, each of them.
    @Test(arguments: [
        ("The album", "The Album"), ("The song", "The Song"), ("This song", "This Song"),
        ("Written by", "Written By"),
        ("On the server", "On the Server"),
        ("On this song", "On This Song"),
        ("Now playing", "Now Playing"), ("Up next", "Up Next"),
        ("Go to album", "Go to Album"), ("Go to artist", "Go to Artist"),
        ("Play next", "Play Next"), ("Play last", "Play Last"),
        ("Add to playlist\u{2026}", "Add to Playlist\u{2026}"),
        ("Album info", "Album Info"),
        ("Needs a look", "Needs a Look"),
        ("Library care", "Library Care"), ("Server settings", "Server Settings"), ("Event log", "Event Log"),
        ("Edit an album", "Edit an Album"),
        ("What Apply does", "What Apply Does"),
        ("Where deadwax is", "Where deadwax Is"),
        ("In nobody's library", "In Nobody's Library"),
        ("Covers, CD art and lyrics", "Covers, CD Art and Lyrics"),
        ("Search Soulseek by hand\u{2026}", "Search Soulseek by Hand\u{2026}"),
        ("Compare with this pressing\u{2026}", "Compare with This Pressing\u{2026}"),
        ("Stop after this album", "Stop After This Album"),
        ("It's fine as it is", "It's Fine as It Is"),
        ("No release id", "No Release ID"),
        ("Folder off-convention", "Folder Off-Convention"),
        ("4 more credits", "4 More Credits"),
        ("Sign in", "Sign In"), ("Sign out", "Sign Out"),
    ])
    func theWorkedExamples(was: String, now: String) {
        #expect(TitleCase.title(was) == now)
    }

    /// The column headings capitalization.md names (2 Dec).
    @Test(arguments: [
        ("Last played", "Last Played"), ("On this Mac", "On This Mac"), ("In your library", "In Your Library"),
        ("Against the usual tracklist", "Against the Usual Tracklist"), ("What happened", "What Happened"),
        ("The flag", "The Flag"), ("Last signed in", "Last Signed In"),
    ])
    func theColumnHeadings(was: String, now: String) {
        #expect(TitleCase.title(was) == now)
    }

    /// "Ruled 2 Dec, from the build's first pass over the apps' strings" - and the brief's own ruling on Info's link.
    @Test(arguments: [
        ("Set up Navidrome", "Set Up Navidrome"),
        ("Not on this pressing", "Not on This Pressing"),
        ("This pressing on MusicBrainz", "This Pressing on MusicBrainz"),
        ("Every pressing on MusicBrainz", "Every Pressing on MusicBrainz"),
        ("Add them on MusicBrainz", "Add Them on MusicBrainz"),
        ("Pictures in this file", "Pictures in This File"),
        ("All tags in this file (24)", "All Tags in This File (24)"),
        ("Credits \u{00B7} on this song", "Credits \u{00B7} On This Song"),
        ("Credits \u{00B7} on the album", "Credits \u{00B7} On the Album"),
        ("More on Last.fm", "More on Last.fm"), ("AutoEq on GitHub", "AutoEq on GitHub"),
        ("Everyone in Navidrome", "Everyone in Navidrome"),
        ("Choose a release in Edit album", "Choose a Release in Edit Album"),
    ])
    func theFirstRulings(was: String, now: String) {
        #expect(TitleCase.title(was) == now)
    }

    /// "Ruled 2 Dec, from the build's full inventory": an option's name wherever it names the option, a button's words
    /// while it works, a whole face after a "·", a disclosure's label, " - " in a menu item, Repeat Off.
    @Test(arguments: [
        ("Lossless only", "Lossless Only"), ("Prefer lossless", "Prefer Lossless"), ("Anything", "Anything"),
        ("Pick the best source for me", "Pick the Best Source for Me"), ("Show me the sources", "Show Me the Sources"),
        ("Automatic", "Automatic"), ("By song", "By Song"), ("By album", "By Album"), ("Off", "Off"),
        ("Wi-Fi only", "Wi-Fi Only"), ("Wi-Fi and cellular", "Wi-Fi and Cellular"),
        ("Cover", "Cover"), ("Turntable", "Turntable"),
        ("Recently added", "Recently Added"), ("Year, newest first", "Year, Newest First"),
        ("Year, oldest first", "Year, Oldest First"), ("Most albums", "Most Albums"),
        ("Newest first", "Newest First"), ("Most played", "Most Played"),
        ("Best match", "Best Match"), ("Highest quality", "Highest Quality"), ("Largest first", "Largest First"),
        ("Smallest first", "Smallest First"),
        ("Any sample rate", "Any Sample Rate"), ("44.1 kHz or more", "44.1 kHz or More"),
        ("Every issue \u{00B7} 3 albums", "Every Issue \u{00B7} 3 Albums"),
        ("Studio only", "Studio Only"), ("Everything", "Everything"),
        ("Low shelf", "Low Shelf"), ("High pass", "High Pass"),
        ("None", "None"), ("Custom", "Custom"), ("Your own filters", "Your Own Filters"),
        ("Yours first", "Yours First"), ("Only yours", "Only Yours"),
        ("Repeat off", "Repeat Off"), ("Repeat all", "Repeat All"), ("Repeat one", "Repeat One"),
        ("Marking it fine\u{2026}", "Marking It Fine\u{2026}"), ("Saving the cover\u{2026}", "Saving the Cover\u{2026}"),
        ("Getting covers \u{00B7} 3 of 12", "Getting Covers \u{00B7} 3 of 12"),
        ("Getting CD art\u{2026}", "Getting CD Art\u{2026}"), ("Getting lyrics\u{2026}", "Getting Lyrics\u{2026}"),
        ("Signing in\u{2026}", "Signing In\u{2026}"), ("Signing out\u{2026}", "Signing Out\u{2026}"),
        ("Library \u{00B7} Unsaved", "Library \u{00B7} Unsaved"),
        ("Library \u{00B7} Needs attention", "Library \u{00B7} Needs Attention"),
        ("For whoever runs deadwax", "For Whoever Runs deadwax"),
        ("Editing these 3 tracks", "Editing These 3 Tracks"), ("From files (2)", "From Files (2)"),
        ("Speed 1.50x - back to normal speed", "Speed 1.50x - Back to Normal Speed"),
        ("Shuffle - shuffling your whole library", "Shuffle - Shuffling Your Whole Library"),
        ("Why it's a 92% match", "Why It's a 92% Match"),
        ("Rename Preset", "Rename Preset"), ("Save as Preset\u{2026}", "Save as Preset\u{2026}"),
    ])
    func theInventoryRulings(was: String, now: String) {
        #expect(TitleCase.title(was) == now)
    }

    /// The plan's edge cases: "·" and ":" start a new first word; hyphens; deadwax; id -> ID; initialisms; a word
    /// already carrying a capital; numbers and counts; the verb list's particles - and "up", "off", "out", "over",
    /// not on the closed list, capitalized.
    @Test(arguments: [
        // "·", ":" and " - " start a first word; the word before them is not made a last word
        ("Next peer \u{00B7} 2 left", "Next Peer \u{00B7} 2 Left"),
        ("Another source \u{00B7} 2 left", "Another Source \u{00B7} 2 Left"),
        ("Lyrics \u{00B7} 3 of 12", "Lyrics \u{00B7} 3 of 12"),
        ("Sound: on the album", "Sound: On the Album"),
        ("Back \u{2013} to the start", "Back \u{2013} To the Start"),
        // hyphens: both halves; a number's untouched
        ("Re-time saved lyrics", "Re-Time Saved Lyrics"), ("In-ear", "In-Ear"), ("24-bit", "24-bit"),
        // deadwax, slskd, a possessive
        ("deadwax", "deadwax"), ("Sharing deadwax", "Sharing deadwax"), ("deadwax's address", "deadwax's Address"),
        ("Stop slskd", "Stop slskd"), ("Deadwax at", "deadwax At"),
        // id -> ID, initialisms kept
        ("Copy the id", "Copy the ID"), ("Get CD art", "Get CD Art"), ("Find a 24/192 FLAC", "Find a 24/192 FLAC"),
        ("Open the EQ", "Open the EQ"),
        // a word with a capital inside
        ("On this iPhone", "On This iPhone"), ("For macOS", "For macOS"), ("Back to AutoEq's", "Back to AutoEq's"),
        // numbers, counts, units
        ("Show all 14", "Show All 14"), ("320 kbps", "320 kbps"), ("Get \u{00B7} 12", "Get \u{00B7} 12"),
        ("Apply to 3 tracks", "Apply to 3 Tracks"), ("12 GB", "12 GB"),
        // the verb list's particles, mid-phrase; up/off/out/over capitalized anyway
        ("Sign in to deadwax", "Sign In to deadwax"), ("Log in here", "Log In Here"), ("Turn on the EQ", "Turn On the EQ"),
        ("Turn off and remove", "Turn Off and Remove"), ("Set up the server", "Set Up the Server"),
        ("Look up the artist", "Look Up the Artist"), ("Hand over the keys", "Hand Over the Keys"),
        ("Work out the moves", "Work Out the Moves"), ("Leave off the end", "Leave Off the End"),
        // a minor word written with a capital in the middle is lowered; at either end raised
        ("Add To Queue", "Add to Queue"), ("the end", "The End"), ("what it is for", "What It Is For"),
        // what stands around a word is kept, spaces and line breaks as they were
        ("\u{2039} Albums", "\u{2039} Albums"), ("Next album \u{203A}", "Next Album \u{203A}"),
        ("New playlist\u{2026}", "New Playlist\u{2026}"), ("Edit  two\nlines", "Edit  Two\nLines"), ("", ""),
        // a question stays as it is, even as a heading or a button (App Design, 2 Dec); a "?" inside a phrase doesn't
        ("Which artist is this?", "Which artist is this?"), ("Not them?", "Not them?"),
        ("Delete this album?", "Delete this album?"), ("Which folder is this album? ", "Which folder is this album? "),
        ("Remove \u{201C}alex\u{201D}?", "Remove \u{201C}alex\u{201D}?"), ("What's this? in brief", "What's This? in Brief"),
        // (after review) a question before a bracketed part at its end is still one; a bracket alone isn't a question
        ("Delete this album? (no undo)", "Delete this album? (no undo)"),
        ("Keep them? [3 albums] ", "Keep them? [3 albums] "),
        ("All tags in this file (24)", "All Tags in This File (24)"), ("Use another picture (3)", "Use Another Picture (3)"),
        // (after review) a kept word is kept in each part of a hyphenated word
        ("deadwax-made", "deadwax-Made"), ("A deadwax-made copy", "A deadwax-Made Copy"),
        ("slskd-ready", "slskd-Ready"), ("Off-convention", "Off-Convention"),
    ])
    func theEdgeCases(was: String, now: String) {
        #expect(TitleCase.title(was) == now)
    }

    /// A name passed in comes out byte for byte, its template's words titled around it - the name counted as a word in
    /// its place, so a template's last word before it is in the middle ("Use for", not "Use For").
    @Test func aNameComesOutByteForByte() {
        let names = ["Wilco (The Album)", "sennheiser hd 600", "the end of the world", "AC/DC", "deadwax", "o'neil",
                     "an \u{00B7} odd: name - here", "\u{00E9}l\u{00E8}ve", "  spaced  ", ""]
        for name in names {
            #expect(TitleCase.named(name) { "Next from \($0)" } == "Next from \(name)")
            #expect(TitleCase.named(name) { "use for \($0)" } == "Use for \(name)")
            #expect(TitleCase.named(name) { "move albums to \($0)\u{2026}" } == "Move Albums to \(name)\u{2026}")
            #expect(TitleCase.named(name) { "suggested for \($0)" } == "Suggested for \(name)")
            #expect(TitleCase.named(name) { "\($0)'s library" } == "\(name)'s Library")
        }
        #expect(TitleCase.named("Late night", "alex") { "\($0) from \($1)" } == "Late night from alex")
    }

    /// `titled` is TitleCase's own; titling twice changes nothing more.
    @Test func titledIsTheSameAndSettles() {
        for words in ["Go to album", "Credits \u{00B7} on this song", "It's fine as it is", "No release id"] {
            #expect(words.titled == TitleCase.title(words))
            #expect(words.titled.titled == words.titled)
        }
    }
}
