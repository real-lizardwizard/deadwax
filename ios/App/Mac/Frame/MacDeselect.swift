import DeadwaxCore
import SwiftUI

/// (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answers 1 and 2 of 4 Dec) The lists whose
/// selection Escape lets go: a selection picked to act on or to read about - Albums, Artists, Playlists, Downloaded's two
/// lists, an album's songs, a playlist's, an artist page's three lists, Search's and Requests' tables. Never a list whose
/// selection is what the page beside it shows or edits (Edit an album's folders, Needs a look's albums, People), nor the
/// Tags tab's ticks, nor the Queue's (the panel's own): those never say anything here, and Escape does there what it did.
///
/// The page in front's alone, as Info's selection is (MacSelection): each list says whether it has a row selected
/// (`.macLetsGo`) as it comes on screen and as that changes, and goes with its view - another page pushed over it, another
/// tab chosen - so Escape never lets go a row on a page no longer in front (Core's MacInFront). `holding` is MacFrame.escape's
/// `selected`: the frame's hidden key (DesktopFrame's DeselectKey) presses `letGo` while Escape is the selection's - after a
/// field with the cursor, before the side panel and a playlist's Edit Cancel - and stands aside while a page in the dock
/// holds Escape itself (`dockHolds`: an EQ's name asked, Sources' words edited), whose own key it is then. Letting go is
/// the list's own `selected = nil`, so its `.macSelects(nil)` follows and Info shows the song playing again.
@MainActor
@Observable
final class MacDeselect {
    static let shared = MacDeselect()

    /// One list's hold - its view's own: how to let its selection go, as its view last drew it. Let go with its view, so
    /// one that never said it went (its window closed under it) can't linger.
    @MainActor
    final class Holder {
        nonisolated let id = UUID()
        var letGo: (@MainActor () -> Void)?

        nonisolated init() {}

        deinit {
            let id = self.id
            Task { @MainActor in MacDeselect.shared.went(id) }
        }
    }

    /// A holder, weakly.
    private struct Weak {
        weak var holder: Holder?
    }

    /// The lists on screen that let go, each saying its holder's id while it has a row selected (nil: none) - the one that
    /// came on screen last in front.
    private var pages = MacInFront<UUID, UUID?>()
    @ObservationIgnored private var holders: [UUID: Weak] = [:]

    /// A page in the side panel holds Escape itself for now (MacPanel's DockEscapeHolds): its own key has it.
    var dockHolds = false

    /// The page in front has a row selected that Escape lets go: MacFrame.escape's `selected`.
    var holding: Bool { (pages.front ?? nil) != nil }

    func appeared(_ holder: Holder, holding: Bool) {
        holders[holder.id] = Weak(holder: holder)
        pages.appeared(holder.id, saying: holding ? holder.id : nil)
    }

    func changed(_ holder: Holder, holding: Bool) {
        pages.changed(holder.id, to: holding ? holder.id : nil)
    }

    func went(_ id: UUID) {
        holders[id] = nil
        guard pages.isShown(id) else { return }
        pages.gone(id)
    }

    /// Escape: the selection of the list in front let go - nothing while it has none.
    func letGo() {
        guard let front = pages.front ?? nil else { return }
        holders[front]?.holder?.letGo?()
    }
}

extension View {
    /// (U6a) A list whose selection Escape lets go (`on`): `holding` while it has a row selected, `letGo` its own
    /// `selected = nil` - known while it shows (MacDeselect). Not `on` - a list that never lets go: nothing said.
    @ViewBuilder func macLetsGo(_ on: Bool, holding: Bool, letGo: @escaping @MainActor () -> Void) -> some View {
        if on {
            modifier(MacLetsGo(holding: holding, letGo: letGo))
        } else {
            self
        }
    }
}

/// macLetsGo's: said as the list comes on screen and as its selection comes and goes, let go as it goes - its letting go
/// handed in again at each drawing, as MacRefreshing hands its Refresh.
private struct MacLetsGo: ViewModifier {
    let holding: Bool
    let letGo: @MainActor () -> Void
    @State private var holder = MacDeselect.Holder()

    func body(content: Content) -> some View {
        holder.letGo = letGo
        return content
            .onAppear { MacDeselect.shared.appeared(holder, holding: holding) }
            .onChange(of: holding) { (_: Bool, now: Bool) -> Void in MacDeselect.shared.changed(holder, holding: now) }
            .onDisappear { MacDeselect.shared.went(holder.id) }
    }
}

/// (U6a, App Design's answer 2) A list's ground - under its last row, beside an artist page's lists, under Search's and
/// Requests' rows: a plain click there lets the selection go and gives the list the keyboard (so the arrows and typing
/// work next), selecting nothing. A plain click only: with ⌘, ⇧, ⌥ or ⌃ held (ClickKeys) it does nothing, and a
/// right-click is no tap. Drawn behind the rows, so a row, a heading, a button or words in front keep their own clicks:
/// only the ground nothing else covers is this. Nothing VoiceOver reads.
struct MacListGround: View {
    let clicked: () -> Void

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
                guard ClickKeys.held.isEmpty else { return }
                clicked()
            }
            .accessibilityHidden(true)
    }
}
