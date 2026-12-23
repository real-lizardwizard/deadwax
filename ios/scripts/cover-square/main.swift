// What a picture that isn't square does to the page it is on, measured by SwiftUI itself on the Mac (23 Dec -
// notes/ios.md "A cover that isn't square"). Compiled with the app's own ios/App/Shared/PictureFill.swift and run by
// tests/test_ios_cover_square.py:
//
//   swiftc -swift-version 5 ios/App/Shared/PictureFill.swift ios/scripts/cover-square/main.swift -o <somewhere>/measure
//
// Prints one line of JSON. `new` is PictureFill's form in the shapes the app puts it in; `old` is what CoverImage was,
// kept so that a measurement that can't see the fault says so.

import AppKit
import SwiftUI

let shapes: [(name: String, width: CGFloat, height: CGFloat)] = [
    ("square", 600, 600), ("wide", 720, 600), ("tall", 600, 720), ("strip", 1800, 300),
]

/// A picture of three bands, red, green and blue, across its longer side - so the middle and the edges can be told.
func picture(_ width: CGFloat, _ height: CGFloat) -> Image {
    let image = NSImage(size: NSSize(width: width, height: height))
    image.lockFocus()
    let across = width >= height
    for (at, colour) in [NSColor.red, NSColor.green, NSColor.blue].enumerated() {
        colour.setFill()
        let third = CGFloat(at) / 3
        (across ? NSRect(x: third * width, y: 0, width: width / 3, height: height)
                : NSRect(x: 0, y: third * height, width: width, height: height / 3)).fill()
    }
    image.unlockFocus()
    return Image(nsImage: image)
}

/// CoverImage until 23 Dec.
struct Old: View {
    let image: Image
    var body: some View {
        ZStack {
            Rectangle().fill(.gray)
            image.resizable().scaledToFill()
        }
        .aspectRatio(1, contentMode: .fit)
        .clipped()
    }
}

/// CoverImage, ArchiveCover and FolderCover now.
struct New: View {
    let image: Image
    var body: some View {
        Rectangle().fill(.gray)
            .aspectRatio(1, contentMode: .fit)
            .filled(by: image)
    }
}

struct Sizes: PreferenceKey {
    static let defaultValue: [String: CGSize] = [:]
    static func reduce(value: inout [String: CGSize], nextValue: () -> [String: CGSize]) {
        value.merge(nextValue()) { (_: CGSize, new: CGSize) -> CGSize in new }
    }
}

extension View {
    func sized(_ name: String) -> some View {
        background(GeometryReader { (room: GeometryProxy) in
            Color.clear.preference(key: Sizes.self, value: [name: room.size])
        })
    }
}

/// Now Playing's column: 345 wide (a 393 point phone less 24 either side), the cover between its spacers, rows under it.
struct Column<Cover: View>: View {
    let cover: Cover
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                cover.sized("cover")
                Spacer(minLength: 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack { Text("Shuffle"); Spacer(); Text("Repeat") }.frame(height: 40).sized("row")
        }
        .sized("column")
    }
}

/// Now Playing's backdrop: the cover again, filling the whole screen behind it.
struct Backdrop<Cover: View>: View {
    let cover: Cover
    var body: some View {
        GeometryReader { (space: GeometryProxy) in
            cover.scaledToFill().sized("backdrop").frame(width: space.size.width, height: space.size.height).clipped()
        }
    }
}

/// The same on a page that scrolls, as the Library's tiles are: a width to fill and no height given.
struct Scrolled<Cover: View>: View {
    let cover: Cover
    var body: some View {
        ScrollView { VStack(spacing: 0) { cover.sized("cover") } }
    }
}

/// What was pressed.
final class Pressed { var names: [String] = [] }

/// A cover that is a button, 100 across, and something else to press on its left.
struct Pair<Cover: View>: View {
    let cover: Cover
    let pressed: Pressed
    var body: some View {
        HStack(spacing: 0) {
            Color.gray.frame(width: 100, height: 100).contentShape(Rectangle())
                .onTapGesture { pressed.names.append("beside") }
            Button { pressed.names.append("cover") } label: { cover.frame(width: 100, height: 100) }
                .buttonStyle(.plain)
        }
    }
}

@MainActor func laidOut<V: View>(_ view: V, _ width: CGFloat, _ height: CGFloat) -> [String: [Double]] {
    var got: [String: CGSize] = [:]
    let host = NSHostingView(rootView: view.frame(width: width, height: height)
        .onPreferenceChange(Sizes.self) { (sizes: [String: CGSize]) -> Void in got = sizes })
    host.frame = NSRect(x: 0, y: 0, width: width, height: height)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    return got.mapValues { (size: CGSize) -> [Double] in [Double(size.width), Double(size.height)] }
}

/// The colour at each corner and in the middle of a 90 point square, as drawn: "r", "g", "b", or "-" for the ground.
@MainActor func drawn<V: View>(_ view: V) -> [String: String] {
    let renderer = ImageRenderer(content: view.frame(width: 90, height: 90))
    guard let image = renderer.cgImage, image.width == 90, image.height == 90 else { return ["": "not 90 by 90"] }
    let map = NSBitmapImageRep(cgImage: image)
    var found: [String: String] = [:]
    let places: [(name: String, x: Int, y: Int)] = [("top left", 3, 3), ("top right", 86, 3), ("middle", 45, 45),
                                                    ("bottom left", 3, 86), ("bottom right", 86, 86)]
    for place in places {
        guard let colour = map.colorAt(x: place.x, y: place.y)?.usingColorSpace(.sRGB) else { continue }
        let red = colour.redComponent, green = colour.greenComponent, blue = colour.blueComponent
        let most = max(red, green, blue), least = min(red, green, blue)
        found[place.name] = most - least < 0.2 ? "-" : (most == red ? "r" : (most == green ? "g" : "b"))
    }
    return found
}

/// What a click `x` points along the pair presses ("" for neither). In a window far off the screen that shows nothing,
/// from a program that never comes to the front.
@MainActor func click<V: View>(_ cover: V, _ x: CGFloat) -> String {
    let pressed = Pressed()
    let host = NSHostingView(rootView: Pair(cover: cover, pressed: pressed))
    host.frame = NSRect(x: 0, y: 0, width: 200, height: 100)
    let window = NSWindow(contentRect: NSRect(x: -5000, y: -5000, width: 200, height: 100), styleMask: [.borderless],
                          backing: .buffered, defer: false)
    window.alphaValue = 0
    window.contentView = host
    window.orderFrontRegardless()
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        guard let event = NSEvent.mouseEvent(with: kind, location: NSPoint(x: x, y: 50), modifierFlags: [],
                                             timestamp: ProcessInfo.processInfo.systemUptime,
                                             windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                                             clickCount: 1, pressure: 1) else { return "no event" }
        window.sendEvent(event)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    }
    window.orderOut(nil)
    return pressed.names.joined(separator: ",")
}

@MainActor func measured<V: View>(_ cover: V) -> [String: Any] {
    [
        "column": laidOut(Column(cover: cover), 345, 600),
        "framed": laidOut(cover.sized("cover").frame(width: 56, height: 56), 200, 200),
        "scrolled": laidOut(Scrolled(cover: cover), 170, 600),
        "backdrop": laidOut(Backdrop(cover: cover), 393, 852),
        "drawn": drawn(cover),
        "pressed": ["beside": click(cover, 85), "cover": click(cover, 150)],
    ]
}

MainActor.assumeIsolated {
    NSApplication.shared.setActivationPolicy(.prohibited)
    var all: [String: Any] = [:]
    for shape in shapes {
        let image = picture(shape.width, shape.height)
        all[shape.name] = ["old": measured(Old(image: image)), "new": measured(New(image: image))]
    }
    let data = try! JSONSerialization.data(withJSONObject: all, options: [.sortedKeys])
    print(String(decoding: data, as: UTF8.self))
}
