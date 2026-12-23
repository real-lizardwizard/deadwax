import Foundation

/// What a deadwax of a version can be asked, for the few things an answer alone can't tell: /me says the version.
public enum ServerVersion {
    /// A version's three leading whole numbers, anything from a hyphen on ignored - nil for anything else, which isn't one.
    public static func numbers(_ version: String?) -> [Int]? {
        let parts = (version ?? "").prefix { $0 != "-" }.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { $0.allSatisfy { $0.isASCII && $0.isNumber } ? Int($0) : nil }
        return parts.count == 3 && numbers.count == 3 ? numbers : nil
    }

    /// Whether a deadwax of `version` is `since` or later - one that can't be read isn't.
    public static func reaches(_ version: String?, _ since: [Int]) -> Bool {
        guard let read = numbers(version) else { return false }
        return !read.lexicographicallyPrecedes(since)
    }
}
