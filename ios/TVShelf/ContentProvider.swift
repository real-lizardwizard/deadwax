import TVServices

/// deadwax's Top Shelf (T8; notes/ios.md "The Apple TV, T8: the Top Shelf"): the list deadwax left, drawn by tvOS - nothing else is
/// known here and nothing is asked. No list, and tvOS shows the fixed picture.
final class ContentProvider: TVTopShelfContentProvider {
    override func loadTopShelfContent(completionHandler: @escaping (TVTopShelfContent?) -> Void) {
        completionHandler(content())
    }

    private func content() -> TVTopShelfContent? {
        guard let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: TopShelf.group) else { return nil }
        let folder = TopShelfFolder(group: group)
        let items = (folder.read()?.albums ?? []).prefix(TopShelf.most).compactMap { (album: TopShelf.Album) -> TVTopShelfSectionedItem? in
            guard let address = TopShelfAddress.of(album: album.id) else { return nil }
            let item = TVTopShelfSectionedItem(identifier: album.id)
            item.title = album.name
            item.imageShape = .square
            if let picture = folder.picture(album.picture) {
                item.setImageURL(picture, for: .screenScale1x)
                item.setImageURL(picture, for: .screenScale2x)
            }
            // Select opens its page; Play/Pause opens it and starts it
            item.displayAction = TVTopShelfAction(url: address)
            item.playAction = TopShelfAddress.of(album: album.id, plays: true).map { (play: URL) -> TVTopShelfAction in TVTopShelfAction(url: play) }
            return item
        }
        guard !items.isEmpty else { return nil }
        let row = TVTopShelfItemCollection(items: items)
        row.title = TopShelf.title
        return TVTopShelfSectionedContent(sections: [row])
    }
}
