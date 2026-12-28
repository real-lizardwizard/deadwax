import Foundation

/// The Apple TV's Settings (T5, tvSettings.dc.html): three groups of rows, and beside them what the row under the remote is.
/// Every row is a stop, so that a fact's words can be read too; four of them do something on Select. The words are the
/// phone's where it has them; TVWords has the TV's own.
public struct TVSettingsLines: Sendable, Equatable {
    public enum Group: Sendable, CaseIterable {
        case you, sound, about

        public var title: String {
            switch self {
            case .you: return TVWords.you
            case .sound: return LevelWords.soundTitle
            case .about: return YouWords.about
            }
        }
    }

    public enum Row: Sendable, Hashable, CaseIterable {
        case person, address, homeScreen, signOut
        case normalization, gapless, eq
        case app, server, output

        /// Select does something on it. On a fact it does nothing.
        public var presses: Bool { self == .address || self == .homeScreen || self == .signOut || self == .normalization }
    }

    /// A row's own words, and what is said beside it, the first of it first.
    public struct Line: Sendable, Equatable {
        public let label: String
        public let value: String
        public let says: [String]
    }

    private let you: YouLines
    private let homeScreen: Bool
    private let shared: String?
    private let signingOut: SignOutRow
    private let normalization: Normalization
    private let app: String

    /// `me` what deadwax last answered, `homeScreen` whether the Top Shelf has its row (TVHomeScreenRow), `app` this app's version and
    /// build (YouWords.app).
    public init(me: Me?, you: YouLines, homeScreen: Bool, signOut: SignOutRow, normalization: Normalization, app: String) {
        self.you = you
        self.homeScreen = homeScreen
        shared = me.flatMap { $0.loginsOn ? nil : CheckReport.shared($0) }
        signingOut = signOut
        self.normalization = normalization
        self.app = app
    }

    /// Sign Out only where somebody is signed in. Change Address always: with logins off it is the one way to another
    /// deadwax, or to this one where it has moved to.
    public func rows(_ group: Group) -> [Row] {
        switch group {
        case .you: return [.person, .address, .homeScreen] + (you.account ? [.signOut] : [])
        case .sound: return [.normalization, .gapless, .eq]
        case .about: return [.app, .server, .output]
        }
    }

    /// `output` is said as it stands now, by whoever reads the box (TVWords.output, TVWords.outputFacts).
    public func line(_ row: Row) -> Line {
        switch row {
        case .person:
            return Line(label: you.name, value: you.account ? TVWords.signedIn : you.identity ?? "",
                        says: [you.unverified, you.account ? SettingsWords.kept(.tv) : shared].compactMap { $0 })
        case .address:
            return Line(label: YouWords.changeAddress, value: "", says: [AddressWords.footer(.tv)] + (you.account ? [TVWords.addressKeeps] : []))
        case .homeScreen:
            return Line(label: TVWords.homeScreen, value: homeScreen ? TVWords.on : TVWords.off, says: [TVWords.homeScreenSays, TVWords.homeScreenKept])
        case .signOut:
            return Line(label: signingOut.label, value: "", says: [SignOutRow.footnote(user: you.name)])
        case .normalization:
            return Line(label: Normalization.title, value: normalization.label,
                        says: [normalization.note, YouWords.normalizationNote, YouWords.kept(.tv)])
        case .gapless:
            return Line(label: YouWords.gapless, value: YouWords.gaplessOn, says: [YouWords.gaplessLine])
        case .eq:
            return Line(label: EQWords.You.row, value: TVWords.eqOff, says: [TVWords.eqNone])
        case .app:
            return Line(label: TVWords.app, value: app, says: [TVWords.appSays])
        case .server:
            return Line(label: YouWords.server, value: server, says: [TVWords.serverSays])
        case .output:
            return Line(label: TVWords.outputLabel, value: "", says: [TVWords.outputSays])
        }
    }

    /// "deadwax 3.0.19" - or what the phone's About says for a version it hasn't got.
    private var server: String {
        you.version == YouWords.notKnown || you.version == YouWords.asking ? you.version : "\(TVWords.brand) \(you.version)"
    }

    /// Select on Normalization: the next of the phone's four, and round again.
    public static func after(_ choice: Normalization) -> Normalization {
        let all = Normalization.allCases
        guard let at = all.firstIndex(of: choice) else { return .default }
        return all[(at + 1) % all.count]
    }
}

/// Whether the Home Screen has Recently Played above deadwax (T8; TVTopShelf): the Apple TV's own, whoever is signed in, and on until
/// it is turned off there.
public enum TVHomeScreenRow {
    /// Where the Apple TV keeps it, in UserDefaults.
    public static let storageKey = "deadwax-tv-home-screen"

    /// What was stored: "off" is off, and anything else - nothing, before it was ever turned - is on.
    public static func read(_ stored: String?) -> Bool { stored != "off" }

    public static func stored(_ on: Bool) -> String { on ? "on" : "off" }
}

/// One press of Sign In on the Apple TV, which has no Check of its own (T5, App Design's rule): the address is checked first,
/// each time, and the name and password go out only when that very check found deadwax there asking for a sign-in.
/// Anything else sends nothing.
public enum TVSignInPress {
    /// `check` true when deadwax answered; `asks` whether it asked for a sign-in, read with nothing awaited since.
    @MainActor
    public static func run(check: () async -> Bool, asks: () -> Bool, send: () async -> Void) async {
        guard await check(), asks() else { return }
        await send()
    }
}
