import Foundation

/// What the Check button found, in the words it shows: whether deadwax answered, and who this
/// phone is to it.
public struct CheckReport: Sendable, Equatable {
    public enum Who: Sendable, Equatable {
        /// logins off: everyone is the shared account
        case shared(Me)
        /// logins on and signed in
        case signedIn(Me)
        /// logins on, and this phone has no session (or it ended): /me said 401
        case needsSignIn
        /// /me failed for another reason
        case unknown(String)
    }

    public let health: Result<Health, DeadwaxError>
    public let who: Who?

    public init(health: Result<Health, DeadwaxError>, who: Who?) {
        self.health = health
        self.who = who
    }

    /// The report from the two answers. `/me` isn't asked when health failed.
    public static func from(health: Result<Health, DeadwaxError>, me: Result<Me, DeadwaxError>?) -> CheckReport {
        guard case .success = health, let me else { return CheckReport(health: health, who: nil) }
        switch me {
        case .success(let me):
            return CheckReport(health: health, who: me.loginsOn ? .signedIn(me) : .shared(me))
        case .failure(let error) where error.isSignedOut:
            return CheckReport(health: health, who: .needsSignIn)
        case .failure(let error):
            return CheckReport(health: health, who: .unknown(error.words))
        }
    }

    public var ok: Bool {
        switch who {
        case .shared, .signedIn: return true
        default: return false
        }
    }

    public var needsSignIn: Bool { who == .needsSignIn }

    /// With logins off: who everyone is.
    static func shared(_ me: Me) -> String { "Logins are off: everyone uses the shared account (\(me.user))." }

    /// The lines shown under Check, first to last, as `device` says them.
    public func lines(_ device: Device) -> [String] {
        var lines: [String] = []
        switch health {
        case .failure(let error):
            return [error.words]
        case .success(let health):
            let version = health.version.map { " \($0)" } ?? ""
            if health.status == "ok" {
                lines.append("deadwax\(version) answered: OK.")
            } else {
                lines.append("deadwax\(version) answered, but says it isn't working: its download poller has \(health.poller ?? "stopped"). Restarting the container is the usual fix.")
            }
        }
        switch who {
        case .shared(let me)?:
            lines.append(Self.shared(me))
        case .signedIn(let me)?:
            lines.append("Logins are on: signed in as \(me.user)\(me.admin ? ", an admin" : "").")
        case .needsSignIn?:
            lines.append("Logins are on, and this \(device.noun) isn't signed in. Sign in below with your Navidrome name and password.")
        case .unknown(let words)?:
            lines.append(words)
        case nil:
            break
        }
        return lines
    }
}

/// The address screen's own words that name the device (App/Root/ServerAddressView.swift).
public enum AddressWords {
    /// Under the address: the first time, the system asks for the local network - iOS on the iPhone, macOS 15 or later
    /// on the Mac (macOS 14 never asks: Local Network began with 15, Apple's TN3179). (T0) tvOS never asks (the same).
    public static func footer(_ device: Device) -> String {
        let address = "The address you open deadwax at, by IP or by name."
        if device == .tv { return address }
        return "\(address) The first time, \(device == .mac ? "macOS 15 or later" : "iOS") "
            + "asks to let deadwax find devices on your local network: say yes."
    }
}
