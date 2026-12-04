import DeadwaxCore
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The phone's long press on an album's tile or row (Play in one action, U3a - App Design's answer 7 of 3 Dec;
/// notes/ios.md "Play in one action (U3a)"): iOS's own context menu, through Platform's `albumLongPress` - on the
/// Library's tiles and rows (LibraryTile, LibraryRow), an artist's albums (ArtistAlbumRow) and Search's album rows, and
/// nowhere else. It takes back the earlier "the iPhone's tiles and rows have no long press" (the Mac app's slice 2): that
/// was a builder's decision beyond the plan's words, not James's; the audit he released asks for one, and the plan has
/// it.
///
/// - **Its items** are the album page's ••• items (QueueMenuItems, from the request its ••• is built by,
///   QueueMenuRequest.album), with Play and Shuffle first and a divider under them (AlbumPlayItems) - Add to a playlist…
///   opening the sheet, as the phone's ••• does. Play and Shuffle are dimmed until the songs are in hand, then played in
///   the tap.
/// - **The press starts the ask**: a finger held on the tile or row for the right-click's own rest (`menuRest`, a quarter
///   of a second - not every tile a scroll touches), then the album's songs asked for as the right-click asks them
///   (AlbumMenuAsk, MacRightClick.swift) - the answer kept with a download drawn meanwhile. Until they come the menu
///   reads Loading under the dimmed Play and Shuffle. Whether a menu already open redraws as the answer lands is the
///   phone's to show (a device check - not verified).
/// - **No SwiftUI gesture on the tile at all** (4 Dec - notes/ios.md "Scrolling over an album on the phone (4 Dec)"):
///   U3a's `.simultaneousGesture(LongPressGesture)` took the touch from the scroll view on iOS 18 and later, so a
///   scroll started on a cover didn't scroll. The finger is watched from UIKit instead (PressMarker, PressWatcher,
///   below): a recognizer on the window that never recognizes, cancels nothing and delays nothing.
/// - **A tap still opens the album** (the tile's or row's own button, untouched), and the Library's pull is the
///   scroll view's, untouched.
///
/// The Mac's tiles and rows have their right-click instead (AlbumRightClick); on the Mac this is nothing.
struct AlbumLongPress: ViewModifier {
    let route: AlbumRoute

    @Environment(ServerModel.self) private var server
    @Environment(DownloadModel.self) private var downloads
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation

    /// The answer in hand, and what it was asked for.
    @State private var ask = AlbumMenuAsk()
    /// A finger on the tile or row: true from the touch going down on it until it lifts, moves away (past the slop),
    /// is cancelled, or the watched time is up - UIKit's reading (PressWatcher), never a SwiftUI gesture's.
    @State private var pressing = false
    /// Album info, from the menu: its sheet over the tile's page, as the album page's is over it.
    @State private var info: Album?

    func body(content: Content) -> some View {
        let stamp = AlbumMenuAsk.stamp(route, server: server, navigation: navigation)
        let shown = ask.shown(stamp, downloads: downloads)
        content
            .contextMenu {
                if let album = shown.album, let request = request(album, gone: shown.gone) {
                    AlbumPlayItems(album: album, gone: shown.gone)
                    QueueMenuItems(request: request)
                } else if shown.album == nil, !shown.nothing, reachability.online, server.client != nil {
                    AlbumPlayItems(album: nil)
                    Text(AlbumPageLines.loading)
                }
            }
            // the press watched, never taken: a view behind the tile that no touch lands on, its recognizer the
            // window's (PressMarker) - the tile's button, the scroll and iOS's menu get every touch as before
            .background {
                PressMarker(pressing: $pressing)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .task(id: MenuAsking(over: pressing, stamp: stamp)) {
                guard pressing, !ask.asking else { return }
                try? await Task.sleep(for: menuRest)
                guard !Task.isCancelled else { return }
                ask.rested(route, server: server, reachability: reachability, downloads: downloads,
                           navigation: navigation)
            }
            .appSheet(item: $info) { (album: Album) in
                AlbumInfoSheet(album: album)
                    .macSheet()
            }
    }

    private func request(_ album: Album, gone: Bool) -> QueueMenuRequest? {
        QueueMenuRequest.album(album, gone: gone, permissions: server.access.permissions, navigation: navigation,
                               info: { info = album })
    }
}

/// The tile's place in the window, for its press watcher: a plain view behind the tile, its size, that no touch ever
/// lands on (`isUserInteractionEnabled` off, and `.allowsHitTesting(false)` where it is drawn). While it is in a window
/// its watcher (PressWatcher) is on that window - as the queue's TouchDown (AddToQueueSwipe) and the Mac's
/// ClickKeysReader (MacColumnList) are - and off it once it leaves. Not on the tile's own view: SwiftUI's
/// UIGestureRecognizerRepresentable attaches with `.gesture(…)`, a SwiftUI gesture on the tile, which is what this
/// replaces; and a recognizer on the window sees every touch whatever view it lands on.
private struct PressMarker: UIViewRepresentable {
    @Binding var pressing: Bool

    func makeUIView(context: Context) -> PressMarkerView {
        PressMarkerView()
    }

    func updateUIView(_ marker: PressMarkerView, context: Context) {
        marker.pressed = { (now: Bool) -> Void in pressing = now }
    }

    static func dismantleUIView(_ marker: PressMarkerView, coordinator: ()) {
        marker.pressed = { (_: Bool) -> Void in }
    }
}

/// PressMarker's view: the tile's bounds, and its watcher on its window.
private final class PressMarkerView: UIView {
    /// The tile's `pressing`, told.
    var pressed: (Bool) -> Void = { (_: Bool) -> Void in }
    private var watcher: PressWatcher?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) {
        fatalError("PressMarkerView is made in code")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let watcher, watcher.view === window { return }
        if let watcher {
            // a finger still down as the tile left its window (it went from the page): let go - after this pass, since
            // SwiftUI may be moving its views as this is called, and a state changed then is a change during an update.
            // (The review of 72d1a87c) The tile's own closure, taken now: a marker freed before the Task runs still
            // lets its tile go, never leaving `pressing` true for a stray ask when the tile next appears.
            let held = watcher.holding
            watcher.forget()
            watcher.view?.removeGestureRecognizer(watcher)
            self.watcher = nil
            if held {
                let tell = pressed
                Task { @MainActor in tell(false) }
            }
        }
        guard let window else { return }
        let added = PressWatcher(marker: self)
        window.addGestureRecognizer(added)
        watcher = added
    }
}

/// A finger going down on one tile or row, watched, and nothing else (4 Dec - notes/ios.md "Scrolling over an album on
/// the phone (4 Dec)"). On the window, so it sees every touch there; a touch outside its tile it fails at once, as the
/// queue's TouchDown does every touch - and so a touch over its tile that landed on another page drawn over it (a
/// sheet, Now Playing, the player bar: `onPage`). A touch on its tile it watches while it stays `.possible`: down tells
/// the tile it is pressed; a move past the slop, the end, a cancel or the watched time tells it it isn't, and fails. It
/// never recognizes (no state but `.failed` is ever set), so it can never prevent or cancel another gesture; it cancels
/// no touch in the view and delays neither a touch's beginning nor its end, so the tile's button, the scroll view's pan
/// and iOS's menu get every touch as they would without it; it recognizes beside every other gesture; and it asks no
/// other to wait for it, nor waits for any (its two failure questions answer no, and no `require(toFail:)` names it -
/// nothing outside this file can, as it's private here). Should something of the system's wait on it all the same,
/// the wait is bounded: a pan by the slop, a tap by the end, the menu by the watched time.
private final class PressWatcher: UIGestureRecognizer, UIGestureRecognizerDelegate {
    /// How far the finger may move and still be holding the tile: SwiftUI's LongPressGesture's own (its default
    /// maximumDistance, 10 points - U3a's reading), about where a scroll view's pan takes the touch.
    static let slop: CGFloat = 10
    /// How long the press is watched for: longer than the rest (`menuRest`), so the rest is over while the finger is
    /// still down - U3a's LongPressGesture's minimumDuration, its time up.
    static let watched: Double = 1

    private weak var marker: PressMarkerView?
    /// The finger on the tile, and where it went down (the window's points).
    private var finger: UITouch?
    private var downAt: CGPoint = .zero
    /// The watched time, running while a finger is on the tile.
    private var timeUp: DispatchWorkItem?

    init(marker: PressMarkerView) {
        self.marker = marker
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    /// A finger on the tile, watched.
    var holding: Bool { finger != nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        // a second finger while the first holds: the first is the one watched
        if let finger, finger.phase != .ended, finger.phase != .cancelled { return }
        letGo()
        guard let touch = touches.first, let marker, marker.window != nil,
              marker.bounds.contains(touch.location(in: marker)), Self.onPage(touch, of: marker) else {
            state = .failed
            return
        }
        finger = touch
        downAt = touch.location(in: nil)
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.away() }
        }
        timeUp = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.watched, execute: work)
        marker.pressed(true)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger, touches.contains(finger) else { return }
        let at = finger.location(in: nil)
        if hypot(at.x - downAt.x, at.y - downAt.y) > Self.slop { away() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger, touches.contains(finger) else { return }
        away()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger, touches.contains(finger) else { return }
        away()
    }

    override func reset() {
        super.reset()
        letGo()
    }

    /// The finger moved away, lifted, was cancelled, or held past the watched time: no longer pressing, and this touch
    /// watched no more.
    private func away() {
        letGo()
        if state == .possible { state = .failed }
    }

    /// The tile told it isn't pressed, if it was.
    private func letGo() {
        guard finger != nil else { return }
        forget()
        marker?.pressed(false)
    }

    /// The finger and its watched time dropped, the tile told nothing.
    func forget() {
        finger = nil
        timeUp?.cancel()
        timeUp = nil
    }

    /// (notes/ios.md "The long-press watcher stays on its page (isDescendant)") A touch over the tile that landed on
    /// the tile's own page - not on a sheet, Now Playing or the player bar drawn over where the tile lies, which the
    /// marker's bounds alone can't tell. The page is the marker's nearest view controller's view, looked up as each
    /// touch begins and never kept: a tile isn't always on the page it was. Ruled out only when the touch's own view
    /// and the page are both found and the one isn't inside the other; either missing, it's watched as before.
    private static func onPage(_ touch: UITouch, of marker: UIView) -> Bool {
        guard let touched = touch.view, let page = pageView(of: marker) else { return true }
        return touched.isDescendant(of: page)
    }

    /// The marker's nearest view controller's view: the first controller up its responder chain (a view's next is
    /// the controller whose view it is, else its superview), as LibraryTop's `presentedOver` walks it - nil without
    /// one, and never a view loaded for the asking.
    private static func pageView(of marker: UIView) -> UIView? {
        var responder: UIResponder? = marker.next
        while let current = responder {
            if let controller = current as? UIViewController { return controller.viewIfLoaded }
            responder = current.next
        }
        return nil
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer,
                           shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        false
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer,
                           shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        false
    }
}
