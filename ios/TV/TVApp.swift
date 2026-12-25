import SwiftUI

/// deadwax for Apple TV (notes/ios.md "The Apple TV, T0: it signs in and plays"): the target's entry point. Its one
/// screen comes with the next commit; this much is what an app target has to have.
@main
struct DeadwaxTVApp: App {
    var body: some Scene {
        WindowGroup {
            Text("deadwax")
        }
    }
}
