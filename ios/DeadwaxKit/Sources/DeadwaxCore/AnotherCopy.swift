import Foundation

// Find Another Copy's press, before any search (F4c; the web's app/useFindAnother.ts and app/pressingLists.ts
// `anotherGet`): the album's OWN pressing - the release its files are tagged with, found among its release group's - and
// the search for another copy of it. Held to the web by Fixtures/requests/replace-vectors.json's `anothers`.

/// The apps' own words here, with no twin on the web: its page is never newer than its server. (The web's are ReplaceCopy.)
public enum AnotherWords {
    /// Under the button that is off, for whoever runs deadwax: the version a replace needs - the one the button and every
    /// answer are held to (ReplaceCopy.since) - and this server's own, as /me says it, where it can be read (App Design).
    public static func needs(_ version: String?) -> String {
        let since = ReplaceCopy.since.map { (number: Int) -> String in String(number) }.joined(separator: ".")
        let needs = "Replacing a copy needs deadwax \(since) or later."
        guard let version, ServerVersion.numbers(version) != nil else { return needs }
        return "\(needs) This server is \(version)."
    }
}

public enum AnotherCopy {
    /// What a press comes to once the album's pressings are in hand.
    public enum Found: Sendable, Equatable {
        /// The search to open Sources with, and what its head says it is for.
        case search(SourcesFind, subtitle: String)
        /// MusicBrainz broke the list off part way: nothing is searched for from half of one.
        case broken
        /// The pressing isn't among its album's: merged or taken away since the album was tagged.
        case missing

        /// Why nothing opened (`ReplaceCopy`) - nil for a search.
        public var problem: String? {
            switch self {
            case .search: return nil
            case .broken: return ReplaceCopy.listBroken
            case .missing: return ReplaceCopy.notFound
            }
        }
    }

    /// The album's MusicBrainz release group, as asked for: "" for none.
    public static func group(_ album: ScanAlbum) -> String { JSText.trim(album.releaseGroupMbid) }

    /// `anotherGet`: the search for another copy of `album`, on the pressing its files name - never the first of the list,
    /// nor the usual one: the server takes no other release for this folder.
    public static func found(_ album: ScanAlbum, _ pressings: ReleaseGroupAnswer) -> Found {
        guard (pressings.problem ?? "").isEmpty else { return .broken }
        let own = pressings.releases.first { (release: PageRelease) -> Bool in WebText.same(release.id, album.releaseMbid) }
        guard let own, !own.id.isEmpty, !group(album).isEmpty else { return .missing }
        let about = GetRelease.group(id: group(album), preview: nil, releases: pressings.releases, chosen: own)
        let release = GetRelease.build(group: about, release: own)
        let target = ReplaceTarget(album, titled: about.title ?? "")
        return .search(SourcesFind(release, replacing: target),
                       subtitle: SourcesWords.subtitle(title: Credits.first(about.title, album.album),
                                                       pressing: Pressings.label(own)))
    }
}

/// The one look-up out, whichever page asked (useFindAnother.ts): which album's button says "Finding…", and why the last
/// press opened nothing. Only the newest press opens anything.
public struct AnotherLookup: Sendable, Equatable {
    /// Why a press opened nothing, for the album it was about - until the next press.
    public struct Problem: Sendable, Equatable {
        public let path: String
        public let text: String

        public init(path: String, text: String) {
            self.path = path
            self.text = text
        }
    }

    /// The album folder being looked up.
    public private(set) var finding: String?
    public private(set) var problem: Problem?
    private var newest = 0

    public init() {}

    /// A press for the album at `path`: its number - nil while that very album is being looked up. The look-up it takes
    /// the place of is let go, its button saying "Finding…" no longer.
    public mutating func press(_ path: String) -> Int? {
        if finds(path) { return nil }
        newest += 1
        finding = path
        problem = nil
        return newest
    }

    /// Whether `number` is still the look-up out.
    public func isNewest(_ number: Int) -> Bool { number == newest && finding != nil }

    /// A look-up ended - `problem` why it opened nothing, nil where it did. False, and nothing changed, for one let go.
    public mutating func ended(_ number: Int, problem text: String? = nil) -> Bool {
        guard isNewest(number), let path = finding else { return false }
        finding = nil
        problem = text.map { (words: String) -> Problem in Problem(path: path, text: words) }
        return true
    }

    /// The page that asked stopped showing: the look-up let go, and what the last one said with it.
    public mutating func stop() {
        newest += 1
        finding = nil
        problem = nil
    }

    /// Whether this album's button says "Finding…".
    public func finds(_ path: String) -> Bool {
        finding.map { (now: String) -> Bool in WebText.same(now, path) } ?? false
    }

    /// Why the last press opened nothing, if it was this album's.
    public func problem(at path: String) -> String? {
        guard let problem, WebText.same(problem.path, path) else { return nil }
        return problem.text
    }
}
