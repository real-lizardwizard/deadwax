import Foundation

/// What a deadwax of a version can be asked, for the few things an answer alone can't tell: /me says the version.
public enum ServerVersion {
    /// Whether a deadwax of `version` is `since` or later: its three leading whole numbers - anything from a hyphen on
    /// ignored. Anything else, nil among them, isn't a version, so no.
    public static func reaches(_ version: String?, _ since: [Int]) -> Bool {
        let parts = (version ?? "").prefix { $0 != "-" }.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { $0.allSatisfy { $0.isASCII && $0.isNumber } ? Int($0) : nil }
        return parts.count == 3 && numbers.count == 3 && !numbers.lexicographicallyPrecedes(since)
    }
}
