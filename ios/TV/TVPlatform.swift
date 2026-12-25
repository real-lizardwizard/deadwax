import DeadwaxCore
import SwiftUI
import UIKit

/// The Apple TV's Platform (notes/ios.md "The Apple TV, T0: it signs in and plays"): what the files it shares with the
/// iPhone and the Mac ask of Shared/Platform.swift, answered for tvOS. That file is not in this target - its two halves
/// name the Mac's menus and the phone's pages - so this one has each member the shared files call, and nothing else: one
/// more asked there fails this target's build. The names, the arguments and what each is for are that file's.
enum Platform {
    static let mac = false
    /// The device this build is, for Core.
    static let device = Device.tv

    /// The Mac's kinds of work (App Nap), named by the shared files.
    enum Work: Hashable {
        case runs
        case downloads
    }

    /// Caches, the one folder tvOS lets an app write - and may empty while the app isn't running, so nothing here may be
    /// something the person would miss: the sign-in is in the Keychain and the server's address in the app's settings,
    /// neither of them a file of ours.
    static let keptFiles = FileManager.SearchPathDirectory.cachesDirectory

    /// Caches' room, as the volume gives it: tvOS has no "important usage" figure.
    static func freeSpace(at folder: URL) -> Int64? {
        let values = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey])
        return values?.volumeAvailableCapacity.map { Int64($0) }
    }

    // An Apple TV is always on its mains: no battery, no readings of one, no changes.
    @MainActor static func followBattery() {}
    static var batteryChanges: Notification.Name? { nil }
    @MainActor static func power() -> PowerState { .pluggedIn }
    @MainActor static func watchPower(_ changed: @escaping @MainActor () -> Void) {}

    // The Mac's alone, as on the iPhone: its sleep, CoreAudio's default output, App Nap.
    @MainActor static func watchSleep(willSleep: @escaping @MainActor () -> Void, woke: @escaping @MainActor () -> Void) {}
    @MainActor static func watchOutputs(_ gone: @escaping @MainActor () -> Void) {}
    @MainActor static func keepWorking(_ work: Work, _ on: Bool) {}

    /// The screen saver held off, by the iPhone's idle timer.
    @MainActor static func keepDisplayOn(_ on: Bool) {
        UIApplication.shared.isIdleTimerDisabled = on
    }
}

/// The Mac's helpers that the shared files' own views name (App/Look, FindHooks): nothing here, as on the iPhone.
extension View {
    func scrollLetsGo(_ lit: Bool, _ letGo: @escaping () -> Void) -> some View { self }
    func findKeys(_ find: FindHooks?, focused: FocusState<Bool>.Binding) -> some View { self }
    func arrowKeys(_ move: @escaping (Int) -> KeyPress.Result) -> some View { self }
}
