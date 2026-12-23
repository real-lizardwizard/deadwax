import SwiftUI

/// A picture filling a place it never sizes (23 Dec - notes/ios.md "A cover that isn't square"): `self` is the place -
/// the empty cover's square, a disc's face - and lays itself out as if there were no picture; the picture is drawn over
/// it, filling it from its middle, what is past the edges cut off and taking no touch there.
///
/// Why it is one modifier and never a ZStack of the two: `scaledToFill()` answers a size LARGER than it is offered for a
/// picture of another shape, a stack takes its largest child's size, and neither `aspectRatio(1, contentMode: .fit)` nor
/// `clipped()` around it holds that back - so a cover scanned with its obi strip was wider than its square, and Now
/// Playing's whole column with it, cut off at both sides of the phone. Every picture in the app that fills a place goes
/// through here (tests/test_ios_cover_square.py).
///
/// SwiftUI alone in here, and nothing of the app's (the form that takes a UIImage is CoverImage.swift's):
/// ios/scripts/cover-square/main.swift is compiled with this very file and measures it on the Mac.
extension View {
    func filled(by picture: Image?) -> some View {
        overlay {
            if let picture {
                picture.resizable().scaledToFill()
            }
        }
        .clipped()
        // `clipped` cuts what is drawn and not what is touched: without this a wide cover took its neighbours' taps
        .contentShape(Rectangle())
    }
}
