import DeadwaxCore
import SwiftUI

// Pin controls (notes/ios.md "Pins in the apps (27 Nov)"; the web's app/PinToggle.tsx): every place an album or an
// artist is pinned or unpinned - the phone's bar glyph, the Mac's toolbar button, the ••• and right-click items, and the
// Mac's artist row's right-click - each drawn from PinControlState and each tap ONE call to PinsModel.set, one POST.
// Pinning plays nothing, so the gesture rule doesn't bind them. While deadwax can't be reached, or what it pins isn't
// known yet, or the pins haven't answered, the control is dimmed and its tap sends nothing; while deadwax's database
// can't keep pins it is dimmed and its tap says why, in the app's notice.

extension PinTarget {
    /// An artist's page's pin (ArtistView, MacArtistPage): Navidrome's id for them, who they are on MusicBrainz as the
    /// page settles it (`mbid` - said, else chosen with Which artist is this?), their name and picture. None for an
    /// artist gone from the collection.
    @MainActor
    static func artistPage(_ model: ArtistPageModel, route: ArtistRoute, mbid: String?) -> PinTarget? {
        guard !model.gone else { return nil }
        // (One artist page on the Mac) an artist known only by MusicBrainz: by their id alone
        return .artist(mbid: mbid, navidromeId: route.musicBrainz == nil ? route.id : nil, name: model.name,
                       cover: model.coverArt)
    }

    /// An artist's row in a list (the Mac's Artists): the list's own artist.
    static func artistRow(_ artist: Artist) -> PinTarget {
        .artist(mbid: MBID.of(artist.musicBrainzId), navidromeId: artist.id, name: artist.name ?? "",
                cover: artist.coverArt)
    }
}

/// What a pin control's tap does: pinned, unpinned - or, with deadwax's database unable to keep pins, why not.
@MainActor
enum PinTap {
    static func toggle(_ target: PinTarget?, state: PinControlState, pins: PinsModel, online: Bool,
                       player: PlayerModel, outcome: Bool) {
        guard let target else { return }
        pins.set(target, pinned: !state.pinned, online: online,
                 say: { (words: String) -> Void in player.say(words) }, outcome: outcome)
    }
}

/// The phone's Pin: a bare glyph on the album's, the artist's and Get's bar, inside the page's `.flatToolbar` - no
/// circle, no glass, drawn in the bar's own tint as the ••• beside it is. "pin", or "pin.fill" once pinned; read as
/// "Pin", with "Pinned" or "Not pinned".
/// The pins are asked as it shows (in hand under PinsModel.keptSeconds old, none asked).
struct PinBarGlyph: View {
    let target: PinTarget?

    @Environment(PinsModel.self) private var pins
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player
    @Environment(ServerModel.self) private var server

    var body: some View {
        let online = reachability.online
        let state = PinControlState(target, pins: pins, online: online)
        Button {
            PinTap.toggle(target, state: state, pins: pins, online: online, player: player, outcome: false)
        } label: {
            Image(systemName: state.pinned ? PinWords.pinnedSymbol : PinWords.symbol)
        }
        .disabled(!state.tappable)
        .opacity(state.unsaved ? DWPalette.off : 1)
        .accessibilityLabel(PinWords.pin)
        .accessibilityValue(PinWords.state(state.pinned))
        .accessibilityAddTraits(state.pinned ? .isSelected : [])
        .task(id: PinsAsk(person: server.person, online: online)) {
            pins.ask(fresh: false, online: online)
        }
    }
}

/// The Mac's Pin (Album.dc.html's toolbar, its last button): "Pin", or "Pinned" lit as a chosen thing is
/// (DWButtonStyle's `.on`) - pressing it again unpins.
struct MacPinButton: View {
    let target: PinTarget?

    @Environment(PinsModel.self) private var pins
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player
    @Environment(ServerModel.self) private var server

    var body: some View {
        let online = reachability.online
        let state = PinControlState(target, pins: pins, online: online)
        Button((state.pinned ? PinWords.pinned : PinWords.pin).titled) {
            PinTap.toggle(target, state: state, pins: pins, online: online, player: player, outcome: false)
        }
        .buttonStyle(DWButtonStyle(kind: state.pinned ? .on : .normal))
        .disabled(!state.tappable)
        .opacity(state.unsaved ? DWPalette.off : 1)
        .fixedSize()
        .accessibilityLabel(PinWords.pin)
        .accessibilityValue(PinWords.state(state.pinned))
        .accessibilityAddTraits(state.pinned ? .isSelected : [])
        .task(id: PinsAsk(person: server.person, online: online)) {
            pins.ask(fresh: false, online: online)
        }
    }
}

/// "Pin" or "Unpin", in an album's or an artist's ••• and right-click: the menu closes as it is tapped, so what it did
/// is said in the app's notice ("Pinned Dummy").
struct PinMenuItem: View {
    let target: PinTarget

    @Environment(PinsModel.self) private var pins
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player

    var body: some View {
        let online = reachability.online
        let state = PinControlState(target, pins: pins, online: online)
        Button((state.pinned ? PinWords.unpin : PinWords.pin).titled,
               systemImage: state.pinned ? PinWords.unpinSymbol : PinWords.symbol) {
            PinTap.toggle(target, state: state, pins: pins, online: online, player: player, outcome: true)
        }
        .disabled(!state.tappable)
    }
}

/// What a control's ask of the pins is keyed on: who is signed in, and whether deadwax can be reached.
struct PinsAsk: Equatable {
    let person: Int
    let online: Bool
}

/// (The Mac) An artist's row's right-click: Pin or Unpin - the one item an artist's row has, the artist page's •••'s own
/// (PinMenuItem). Through Platform's macContextMenu, as every right-click is: nothing on the iPhone.
struct ArtistPinRightClick: ViewModifier {
    let artist: Artist

    func body(content: Content) -> some View {
        content
            .macContextMenu { PinMenuItem(target: .artistRow(artist)) }
    }
}

/// (The Mac's sidebar) A pin's right-click: Unpin - one PUT of the list without it (PinsModel.unpin), as the web's
/// Pinned removes one, since a gone album's pin may have nothing a toggle can name. Dimmed while deadwax can't be
/// reached, and for a pin not answered yet.
struct PinUnpinItem: View {
    let pin: Pin

    @Environment(PinsModel.self) private var pins
    @Environment(Reachability.self) private var reachability
    @Environment(PlayerModel.self) private var player

    var body: some View {
        Button(PinWords.unpin.titled, systemImage: PinWords.unpinSymbol) {
            pins.unpin(pin, online: reachability.online) { (words: String) -> Void in player.say(words) }
        }
        // a whole-list PUT: only once deadwax has answered (PinsModel.unpin), never from the kept list
        .disabled(!reachability.online || pin.pending || !pins.answered)
    }
}
