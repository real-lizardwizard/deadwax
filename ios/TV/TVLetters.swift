import DeadwaxCore
import SwiftUI

/// Albums' and Artists' tiles, six across - and over a long list in the order of its names, its letters (tvAlbumsIndex.dc.html), or
/// in the order of its years, its decades.
/// A tile is known by its own id, its groups left out: a group is known by its place, so a new one ahead of the rest would make
/// every tile after it anew - the one under the remote too.
struct TVGrid<Item: Identifiable, Tile: View>: View where Item.ID == String {
    let items: [Item]
    let letters: TVLetters?
    @ViewBuilder let tile: (Item) -> Tile

    var body: some View {
        if let letters {
            TVLetteredGrid(items: items, letters: letters, tile: tile)
        } else {
            TVTiles {
                TVAcross { ForEach(items) { (item: Item) in tile(item) } }
            }
            .focusSection()
        }
    }
}

/// The same with its letters over it. Only the tiles a letter can send the remote to have a focus of their own to be sent by, 27
/// at the most: one on every tile of thousands is said to slow an Apple TV's scrolling to a crawl.
private struct TVLetteredGrid<Item: Identifiable, Tile: View>: View where Item.ID == String {
    let items: [Item]
    let letters: TVLetters
    @ViewBuilder let tile: (Item) -> Tile

    @State private var place = TVListPlace()
    /// The tile a letter sent the remote to, until it is there.
    @State private var sent: String?
    @FocusState private var on: String?
    /// The remote is on one of the tiles, whichever.
    @FocusState private var inTiles: Bool

    var body: some View {
        let firsts = Set(letters.all.compactMap(\.first).filter(items.indices.contains).map { items[$0].id })
        VStack(alignment: .leading, spacing: 0) {
            TVLetterStrip(letters: letters, id: { items.indices.contains($0) ? items[$0].id : nil },
                          index: { (id: String) -> Int? in items.firstIndex { $0.id == id } }, place: place, sent: $sent, inTiles: inTiles)
            TVTiles {
                TVAcross {
                    ForEach(items) { (item: Item) in
                        // one view to the grid whichever it is, so it needn't make them all to count them
                        ZStack {
                            if firsts.contains(item.id) {
                                tile(item)
                                    .focused($on, equals: item.id)
                                    .task(id: sent == item.id) { await take(item.id) }
                            } else {
                                tile(item)
                            }
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .modifier(TVListTop(place: place))
            .focused($inTiles)
            .focusSection()
        }
    }

    /// By the tile itself: one that wasn't drawn can't have the remote until it is - and asked again until it has, as the Queue's
    /// is, a quarter of a second at most.
    private func take(_ id: String) async {
        guard sent == id else { return }
        for _ in 0 ..< 5 {
            on = id
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled { return }
            if on == id { break }
        }
        sent = nil
    }
}

/// Which tile the list's top row has, kept by the list as it scrolls - and set, to send it there.
@Observable
final class TVListPlace {
    var top: String?
}

/// The one thing drawn again as the list scrolls: a binding made in the grid's own body would have that body, and every one of
/// its tiles, looked at again at each row.
private struct TVListTop: ViewModifier {
    @Bindable var place: TVListPlace

    func body(content: Content) -> some View {
        content.scrollPosition(id: $place.top, anchor: .topLeading)
    }
}

/// The letters (`.t-az`), or the decades, each a letter here. With the remote on one the list is there, after a rest; down, or
/// Select, goes to its first. One with nothing under it is dimmed and no stop. Coming to them moves nothing: the remote is put on the
/// letter the list is at, and down from there, no other letter having been moved to, goes back into the list where it was.
private struct TVLetterStrip: View {
    let letters: TVLetters
    /// The id of the tile at a place, and the place of an id.
    let id: (Int) -> String?
    let index: (String) -> Int?
    let place: TVListPlace
    @Binding var sent: String?
    let inTiles: Bool

    @FocusState private var on: String?
    /// The remote is among the letters.
    @State private var inside = false
    /// Since it came it has moved to another.
    @State private var chose = false
    /// The letter the list is at: the one it was at as the remote came, then each it was sent to.
    @State private var at: String?
    /// The letter the remote was on last.
    @State private var last: String?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(letters.all) { (letter: TVLetters.Letter) in
                if letter.first != nil {
                    Button { enter(letter.label) } label: { TVLetterFace(letter: letter.label, year: letters.decades) }
                        .buttonStyle(TVPlainStyle())
                        .focused($on, equals: letter.label)
                        .accessibilityLabel(letter.spoken)
                } else {
                    TVLetterFace(letter: letter.label, empty: true)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, TVLook.side)
        // the screen's width of it, so a move from anywhere over or under it finds a letter
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, TVLook.lettersBelow)
        .focusSection()
        .zIndex(1)
        .task(id: on) { await moved() }
        // out of them into the tiles, tvOS takes the nearest: with a letter chosen it is that one's first that was asked for
        .onChange(of: inTiles) { _, now in
            guard now, inside else { return }
            inside = false
            if sent == nil, let letter = letters.down(from: last, moved: chose, top: top, across: TVLook.across) { enter(letter) }
        }
        // a tile that never came is not waited for: the remote would leave wherever it was as the list came by it
        .task(id: sent) {
            guard sent != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { sent = nil }
        }
    }

    private var top: Int { place.top.flatMap(index) ?? 0 }

    private func moved() async {
        guard let on else {
            try? await Task.sleep(for: .seconds(TVLetters.between))
            if !Task.isCancelled { inside = false }
            return
        }
        // nor has the listener moved to another where the one it was on has gone, its last album with it: tvOS put the remote here
        guard inside, last.flatMap(letters.first) != nil else {
            inside = true
            chose = false
            at = letters.at(top, across: TVLook.across, last: last)
            last = at ?? on
            if let at, at != on { self.on = at }
            return
        }
        last = on
        guard on != at else { return }
        chose = true
        try? await Task.sleep(for: .seconds(TVLetters.rest))
        if !Task.isCancelled { go(on) }
    }

    /// The list to a letter: the row its first is in, at the top.
    private func go(_ letter: String) {
        guard let first = letters.first(letter).flatMap(id) else { return }
        at = letter
        place.top = first
    }

    private func enter(_ letter: String) {
        go(letter)
        sent = letters.first(letter).flatMap(id)
    }
}

private struct TVLetterFace: View {
    let letter: String
    var year = false
    var empty = false
    @Environment(\.isFocused) private var focused

    var body: some View {
        Text(letter)
            .font(TVType.text(.tile, .medium))
            .foregroundStyle(focused ? DWPalette.text : empty ? DWPalette.t3.opacity(TVLook.letterOff) : DWPalette.acc)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // more decades than there is room for are narrower, every one of them, never off the screen
            .frame(minWidth: year ? 0 : TVLook.letter, maxWidth: year ? TVLook.decade : TVLook.letter)
            .frame(height: TVLook.letters)
            .tvFocus(.box)
    }
}
