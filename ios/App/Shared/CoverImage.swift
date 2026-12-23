import DeadwaxCore
import ImageIO
import Observation
import SwiftUI
import UIKit

/// A cover, by Navidrome's cover id and the size it is drawn at (points; asked at the nearest of CoverSize.steps for
/// the screen's scale): through deadwax's cover route, kept in memory, an empty square while it loads and when there
/// is none. Square whatever shape the picture is (PictureFill.swift, 23 Dec); the caller gives it its frame. Hidden from
/// VoiceOver - the row says what it is.
///
/// The cache is the cover's one owner: the view draws what the cache holds, and keeps the image a load gave it only
/// while it is on screen (a lazy grid keeps the state of tiles scrolled past, so a tile holding its own copy would keep
/// every cover ever shown). Only the newest load draws: one for a cover the view no longer shows - a quick Next and
/// Previous, the album page's cover id changing as the album answers - is dropped. A new session (signed in again)
/// asks again for a cover that failed under the old one.
///
/// (The queue's covers come sooner, 2 Dec - notes/ios.md) `standIn`: while its own size isn't held, a LARGER size of
/// the same cover the cache holds is drawn, drawn down, until its own lands - never a smaller one drawn up (Core's
/// QueueCovers.standIns) - and (after review) one already on its way as the row asks is drawn if it lands before the
/// row's own (`standingIn`). Asked by the queue's rows alone (UpNextScreen's covers, DockQueueRow), so the song
/// playing's row and History's are never empty squares while Now Playing's or the mini player's size is held, and the
/// song playing's has the first of the sizes on their way that lands; every other cover draws its own size or the
/// empty square, as before.
struct CoverImage: View {
    let id: String?
    let size: CGFloat
    let standIn: Bool

    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(\.displayScale) private var scale
    /// What a load gave this view, under the key it was asked by; let go when the view goes.
    @State private var loaded: Loaded?

    private struct Loaded {
        let key: String
        let image: UIImage
    }

    init(id: String?, size: CGFloat, standIn: Bool = false) {
        self.id = id
        self.size = size
        self.standIn = standIn
    }

    private var step: Int { CoverSize.step(for: Int((size * scale).rounded(.up))) }

    /// The server, the session (by its hash: a sign-in again asks again), the cover and the size - and (P3b) the rev of
    /// a playlist's picture changed here, so a cover of it on screen draws again from what CoverCache.changed left.
    private var key: String {
        "\(server.address?.key ?? "")|\(server.client?.session?.hashValue ?? 0)|\(id ?? "")|\(step)|\(CoverRevs.shared.rev(for: id))"
    }

    var body: some View {
        let key = self.key
        let image = loaded?.key == key ? loaded?.image : cached
        // the load's id: the key, and whether deadwax can be reached - so a cover that failed while it couldn't asks once
        // more as it comes back (CoverCache.reach); what is drawn stays under the key alone, never blanked going offline
        let asking = "\(key)|\(reachability.online)"
        Rectangle().fill(Palette.coverEmpty)
            .aspectRatio(1, contentMode: .fit)
            .filled(by: image)
            .accessibilityHidden(true)
            // (U7a) the picture shown, for the Mac's click over it (ShownCover) - read nowhere on the phone
            .preference(key: ShownCover.self, value: image)
            .task(id: asking) {
                guard let id, let client = server.client,
                      CoverCache.shared.cached(client: client, id: id, size: step) == nil else { return }
                if standIn {
                    await standingIn(id: id, client: client, key: key)
                    return
                }
                let got = await CoverCache.shared.load(client: client, id: id, size: step)
                // a load for a cover this view has left (its key changed, or it went) draws nothing
                guard !Task.isCancelled, let got else { return }
                loaded = Loaded(key: key, image: got)
            }
            .onDisappear { loaded = nil }
    }

    /// The cover as the cache holds it now - (`standIn`, the queue's rows) else a larger size it holds, until its own.
    private var cached: UIImage? {
        guard let id, let client = server.client else { return nil }
        if let own = CoverCache.shared.cached(client: client, id: id, size: step) { return own }
        return standIn ? CoverCache.shared.cachedLarger(client: client, id: id, size: step) : nil
    }

    /// (The queue's covers come sooner, after review) A queue row's load: its own size asked, as any cover's - and a
    /// larger size of the same cover already on its way when it asks (CoverCache.largerOnItsWay: the mini player's, Now
    /// Playing's) drawn if it lands first, until its own does. Nothing more is asked for the larger one.
    private func standingIn(id: String, client: DeadwaxClient, key: String) async {
        let step = self.step
        await withTaskGroup(of: (own: Bool, image: UIImage?).self) { group in
            group.addTask { (true, await CoverCache.shared.load(client: client, id: id, size: step)) }
            group.addTask { (false, await CoverCache.shared.largerOnItsWay(client: client, id: id, size: step)) }
            for await landed in group {
                // a load for a cover this view has left draws nothing
                guard !Task.isCancelled else { return }
                guard let image = landed.image else { continue }
                loaded = Loaded(key: key, image: image)
                if landed.own {
                    group.cancelAll()
                    return
                }
            }
        }
    }
}

extension View {
    /// The picture as the app holds one, filling this place and never sizing it (PictureFill.swift).
    func filled(by picture: UIImage?) -> some View {
        filled(by: picture.map { (shown: UIImage) -> Image in Image(uiImage: shown) })
    }
}

/// (Speed A, fix 1) Under these, the bytes are kept on disk by the transport as deadwax's headers say, a day at most
/// (URLSessionTransport.coverCache, Core's CoverDisk), so a cold launch draws a cover still fresh without asking, and a
/// cover kept there draws while deadwax can't be reached (`onDisk`) - until it is back (`reach`).
///
/// Covers kept in memory by server, cover id and size: one fetch per cover at a time, a failure not asked again for
/// a minute under the same session (a sign-in again, or the app coming back to the front, asks again at once).
/// Held to `costLimit` bytes of decoded pixels (a 400 px tile is 640 KB, so about 150 of them), the least recently
/// used let go first; a fetch every view waiting on it has left - a tile scrolled past - is called off, so a fast
/// scroll through a big library doesn't queue covers nobody will see in front of the ones on screen. Each cover is
/// decoded as it arrives, off the main thread (`byPreparingForDisplay`), not at its first draw on it.
///
/// (The queue's covers come sooner, 2 Dec) The queue's covers are also asked ahead (`askAhead`), two at a time, behind
/// every other ask; a queue row draws a larger size held while its own comes (`cachedLarger`).
@MainActor
final class CoverCache {
    static let shared = CoverCache()

    /// The decoded covers kept, in bytes.
    static let costLimit = 96 * 1024 * 1024

    private let images = NSCache<NSString, UIImage>()
    private var loading: [String: (task: Task<UIImage?, Never>, waiting: Int)] = [:]
    private var failedAt: [String: Date] = [:]
    /// The failures among `failedAt` that were deadwax not reached - asked offline, or nothing answering - rather than
    /// an answer (a 404, the Archive away): forgotten as deadwax comes back, where an answer keeps its minute.
    private var unreached: Set<String> = []
    /// deadwax can't be reached (Reachability, phase2-downloads.md 5.4 and 7.1): a cover not kept on the phone isn't
    /// asked for - nothing would answer - and is the empty square until deadwax is back.
    private var offline = false
    /// (Speed A, after review) The covers drawn from the disk while deadwax couldn't be reached, by their key in
    /// `images`: let go as it comes back, so a view showing one asks again - the transport then says whether the copy
    /// still stands or is revalidated - rather than drawing it from memory for the rest of the run.
    private var keptWhileOffline: Set<String> = []
    /// How long a cover that failed isn't asked again, under the same session.
    nonisolated static let againAfter: TimeInterval = 60

    // (The queue's covers come sooner, 2 Dec) the queue's covers asked ahead - `askAhead`
    /// What waits and what is out (Core's CoversAhead: which to start, two at most, and what a newer queue calls off).
    private var schedule = CoversAhead()
    /// The session they're asked under: another one (signed in again, another server) calls off every fetch ahead.
    private var aheadClient: DeadwaxClient?
    /// (After review) The queue as it was last asked with - asked again whole as deadwax comes back (`reach`).
    private var aheadView: UpNextView?
    /// Each fetch ahead out, by its cover id, with the number it was started under - so one called off that ends late
    /// is never taken for a newer fetch of the same cover.
    private var aheadOut: [String: (number: Int, task: Task<Void, Never>)] = [:]
    private var aheadStarted = 0
    /// Every other ask of the cache waiting on a fetch now - a view on screen, the lock screen's: none ahead begins
    /// while any does.
    private var othersAsking = 0

    init() {
        images.totalCostLimit = Self.costLimit
    }

    private static func cost(_ image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 1 }
        return max(cg.bytesPerRow * cg.height, 1)
    }

    private static func key(_ client: DeadwaxClient, _ id: String, _ size: Int) -> String {
        // (P3b) and the rev of a playlist's picture changed here: a fetch from before it lands where nothing looks
        let rev = CoverRevs.shared.rev(for: id)
        return "\(client.server.key)|\(id)|\(size)" + (rev.isEmpty ? "" : "|\(rev)")
    }

    func cached(client: DeadwaxClient, id: String, size: Int) -> UIImage? {
        images.object(forKey: Self.key(client, id, size) as NSString)
    }

    /// (The queue's covers come sooner, 2 Dec) The cover at a LARGER size than `size` the cache holds, the nearest -
    /// never a smaller one (QueueCovers.standIns) - for a queue row to draw, drawn down, until its own lands.
    func cachedLarger(client: DeadwaxClient, id: String, size: Int) -> UIImage? {
        for larger in QueueCovers.standIns(for: size) {
            if let image = cached(client: client, id: id, size: larger) { return image }
        }
        return nil
    }

    /// (The queue's covers come sooner, after review) For a queue row whose own size isn't held: a LARGER size of the
    /// same cover already on its way - the mini player's 400, Now Playing's and the lock screen's 1024 - waited on, the
    /// nearest first, with nothing new asked; nil at once when none is. The row draws it if it lands before its own.
    func largerOnItsWay(client: DeadwaxClient, id: String, size: Int) async -> UIImage? {
        let onItsWay = QueueCovers.standIns(for: size).first { larger in
            loading[Self.flightKey(Self.key(client, id, larger), client)] != nil
        }
        guard let larger = onItsWay else { return nil }
        return await load(client: client, id: id, size: larger, againAfter: Self.againAfter, archive: nil,
                          joining: true)
    }

    /// The cover, fetched once however many views wait for it - nil when there is none, it failed, or the view left
    /// (its task cancelled) before it came. A failure within `againAfter` (a minute) is not asked again; the lock
    /// screen passes 0, as it keeps its own failure rule (PlayerModel.coverFailed).
    func load(client: DeadwaxClient, id: String, size: Int, againAfter: TimeInterval = CoverCache.againAfter) async -> UIImage? {
        await load(client: client, id: id, size: size, againAfter: againAfter, archive: nil)
    }

    /// (Phase 5, slice 2) A Cover Art Archive front through deadwax's relay (server 2.1.24), kept as Navidrome's covers
    /// are - nil for anything but a front: none (404), the Archive away (502, 504), or a server before 2.1.24 (its own
    /// 404 for the route). Never on the phone, so offline it is the empty cover.
    func loadArchive(client: DeadwaxClient, cover: ArchiveCoverID, size: Int) async -> UIImage? {
        await load(client: client, id: Self.archiveId(cover), size: size, againAfter: Self.againAfter, archive: cover)
    }

    func cachedArchive(client: DeadwaxClient, cover: ArchiveCoverID, size: Int) -> UIImage? {
        cached(client: client, id: Self.archiveId(cover), size: size)
    }

    /// An archive front's key in the cache - never a Navidrome cover id's shape.
    private static func archiveId(_ cover: ArchiveCoverID) -> String {
        "archive/\(cover.kind.rawValue)/\(cover.mbid)"
    }

    /// `ahead`: one of the queue's covers asked ahead (`askAhead`) - every other ask (a view on screen, the lock screen's)
    /// is counted while it waits (`othersAsking`), and none ahead begins until none does. `joining` (a queue row's
    /// larger size, `largerOnItsWay`): a fetch already on its way waited on, none begun.
    private func load(client: DeadwaxClient, id: String, size: Int, againAfter: TimeInterval,
                      archive: ArchiveCoverID?, ahead: Bool = false, joining: Bool = false) async -> UIImage? {
        let key = Self.key(client, id, size)
        if let image = images.object(forKey: key as NSString) { return image }
        let flight = Self.flightKey(key, client)
        // (Speed A, after review) - but one deadwax wasn't reached for is looked for on the disk again while it still
        // can't be: a cover that failed as deadwax went away may be kept there
        if let at = failedAt[flight], Date().timeIntervalSince(at) < againAfter,
           !(offline && unreached.contains(flight)) { return nil }
        let task: Task<UIImage?, Never>
        if let asking = loading[flight] {
            task = asking.task
            loading[flight] = (task, asking.waiting + 1)
        } else if joining {
            return nil
        } else {
            task = Task<UIImage?, Never> { [weak self] in
                // a downloaded album's cover is on the phone (phase2-downloads.md 8.8): its 1024 drawn down to the size
                // asked, with no network - deadwax asked only when it isn't
                if archive == nil, let kept = KeptCovers.shared.url(for: id),
                   let image = await Task.detached(priority: .userInitiated, operation: { Self.thumbnail(kept, size: size) }).value {
                    self?.landed(key, flight, image, called: false)
                    return image
                }
                // nothing that needs deadwax is asked while it can't be reached: a failure, forgotten when it is back -
                // unless (Speed A) the covers' disk cache holds it, which draws with nothing asked
                if self?.offline == true {
                    let request = archive.map { (cover: ArchiveCoverID) -> HTTPRequest in
                        client.archiveCoverRequest(cover, size: size)
                    } ?? client.coverRequest(coverID: id, size: size)
                    if let image = await Task.detached(priority: .userInitiated, operation: { Self.onDisk(request) }).value {
                        self?.landed(key, flight, image, called: false)
                        self?.keptWhileOffline.insert(key)
                        return image
                    }
                    self?.landed(key, flight, nil, called: false, reached: false)
                    return nil
                }
                var data: Data?
                var reached = true
                if let archive {
                    do {
                        if case .fresh(let body, _)? = try await client.archiveCover(archive, size: size) { data = body }
                    } catch {
                        // only the transport failing is thrown (DeadwaxClient.archiveCover)
                        reached = false
                    }
                } else {
                    do {
                        let asked = PlaylistPicture.coverAsked(client.coverRequest(coverID: id, size: size), rev: CoverRevs.shared.rev(for: id))
                        data = try await client.answer(asked).body
                        // its picture changed here while it was out: what the transport kept of it let go again
                        if PlaylistPicture.keptStale(asked, rev: CoverRevs.shared.rev(for: id)) {
                            URLSessionTransport.coverCache?.removeCachedResponse(for: URLSessionTransport.coverKey(asked))
                        }
                    } catch APIFailure.answered(_) {
                        // deadwax answered without the cover: a failure that keeps its minute
                    } catch {
                        reached = false
                    }
                }
                // UIImage(data:) only reads the header; the pixels are decoded here, off the main thread
                let raw = data.flatMap(UIImage.init(data:))
                let image = await raw?.byPreparingForDisplay() ?? raw
                self?.landed(key, flight, image, called: Task.isCancelled, reached: reached)
                return image
            }
            loading[flight] = (task, 1)
        }
        // (the queue's covers come sooner) everything but the queue's fetches ahead goes first: while any of it waits on
        // a fetch, no fetch ahead begins - and once none does, they go on
        if !ahead { othersAsking += 1 }
        let image = await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            Task { @MainActor in self.left(flight, task) }
        }
        if !ahead {
            othersAsking -= 1
            if othersAsking == 0 { pump() }
        }
        return image
    }

    /// (P3b) A playlist's picture changed here (`ids`: its cover id before and after): a set's picture drawn at each size;
    /// then, nothing awaited, each size of each id let go (memory, a fetch out, the disk), the rev moved (every key's; off
    /// the disk) and the drawing put under the new id - this device shows what it sent, whatever Navidrome's cache does.
    func changed(client: DeadwaxClient, ids: [String], picture: Data?, rev: String) async {
        let drawn = await Task.detached(priority: .userInitiated) { () -> [(Int, UIImage?)] in
            guard let picture, let source = CGImageSourceCreateWithData(picture as CFData, nil) else { return [] }
            return CoverSize.steps.map { ($0, Self.thumbnail(source, size: $0)) }
        }.value
        for id in ids {
            for size in CoverSize.steps {
                let key = Self.key(client, id, size), flight = Self.flightKey(key, client)
                images.removeObject(forKey: key as NSString)
                loading.removeValue(forKey: flight)?.task.cancel()
                failedAt[flight] = nil
                let request = URLSessionTransport.coverKey(client.coverRequest(coverID: id, size: size))
                URLSessionTransport.coverCache?.removeCachedResponse(for: request)
            }
        }
        CoverRevs.shared.changed(ids, rev: rev)
        for case (let size, let image?) in drawn where !ids.isEmpty {
            images.setObject(image, forKey: Self.key(client, ids[ids.count - 1], size) as NSString, cost: Self.cost(image))
        }
    }

    /// A kept cover decoded at `size` pixels on its longer side (ImageIO's thumbnail, decoded here, not at its first draw).
    nonisolated static func thumbnail(_ url: URL, size: Int) -> UIImage? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { thumbnail($0, size: size) }
    }

    nonisolated static func thumbnail(_ source: CGImageSource, size: Int) -> UIImage? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: max(size, 1)]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// (Speed A) A cover the covers' disk cache holds (URLSessionTransport.coverCache, under the key the transport keeps
    /// it by), decoded - however old: read only while deadwax can't be reached, when nothing could say whether it still
    /// stands; let go of from memory as deadwax comes back (`reach`).
    nonisolated static func onDisk(_ request: HTTPRequest) -> UIImage? {
        guard let held = URLSessionTransport.coverCache?.cachedResponse(for: URLSessionTransport.coverKey(request)),
              let raw = UIImage(data: held.data) else { return nil }
        return raw.preparingForDisplay() ?? raw
    }

    /// The app came back to the front (a WireGuard tunnel up again, say): covers that failed are asked again the next
    /// time a view shows them.
    func forgetFailures() {
        failedAt = [:]
        unreached = []
    }

    /// Whether deadwax can be reached: while not, covers not on the phone aren't asked for; as it comes back, the ones
    /// that failed for want of it are asked again - at once by a view showing one, its key holding whether deadwax can
    /// be reached - while one deadwax answered without a cover (a 404, the Archive away) keeps its minute.
    func reach(online: Bool) {
        // (the queue's covers come sooner, after review) coming back, noted before `offline` changes - for the queue's
        // covers, below
        let back = online && offline
        if online && offline {
            for flight in unreached { failedAt[flight] = nil }
            unreached = []
            for key in keptWhileOffline { images.removeObject(forKey: key as NSString) }
            keptWhileOffline = []
        }
        offline = !online
        // (the queue's covers come sooner, after review) back: the queue as it was last asked with asked again whole -
        // a change made while deadwax was away wanted nothing, and the fetches that failed as it went ask once more
        if back, let view = aheadView, let client = aheadClient {
            for id in schedule.again(QueueCovers.ahead(view, online: true, held: { self.holds(client, $0) })) {
                callOff(id)
            }
        }
        // what waited ahead while deadwax couldn't be reached goes on
        if online { pump() }
    }

    // MARK: the queue's covers, asked ahead (2 Dec)

    /// (The queue's covers come sooner - iphone-redesign.md's rule, both apps; notes/ios.md) The queue or the place in it
    /// changed (PlayerModel): the covers of the song playing and of the first rows to come asked into the cache at a
    /// list row's size - which, Core's QueueCovers.ahead (the 24 rows, each cover once, none held here or kept with a
    /// download, none while deadwax can't be reached) - two at a time, behind every other ask (Core's CoversAhead). Each
    /// fetch is the cache's own, shared with any row showing the cover; one this change no longer wants is called off
    /// (a row waiting on it keeps it going). The lock screen's next cover (PlayerModel.coverAhead) is asked beside it,
    /// as before.
    func askAhead(_ queue: UpNextView, client: DeadwaxClient?) {
        // another session or server (PlayerModel asks again as it changes, after review): everything out called off
        // first, and the queue asked again under the new one
        if let was = aheadClient, client?.server.key != was.server.key || client?.session != was.session {
            for id in schedule.want([]) { callOff(id) }
        }
        aheadClient = client
        aheadView = queue
        guard let client else {
            for id in schedule.want([]) { callOff(id) }
            return
        }
        for id in schedule.want(QueueCovers.ahead(queue, online: !offline, held: { self.holds(client, $0) })) {
            callOff(id)
        }
        pump()
    }

    /// Drawn without the network: in the cache at a list row's size, or kept with a downloaded album.
    private func holds(_ client: DeadwaxClient, _ id: String) -> Bool {
        cached(client: client, id: id, size: CoverSize.row) != nil || KeptCovers.shared.url(for: id) != nil
    }

    /// The fetches ahead Core says to start now - none while another ask waits or deadwax can't be reached.
    private func pump() {
        guard let client = aheadClient else { return }
        let starting = schedule.start(othersAsking: othersAsking > 0, online: !offline, held: { self.holds(client, $0) })
        for id in starting {
            aheadStarted += 1
            let number = aheadStarted
            let task = Task { [weak self] in
                // (after review) one called off before it ran asks nothing: `load` would send its request first
                guard !Task.isCancelled else { return }
                _ = await self?.load(client: client, id: id, size: CoverSize.row, againAfter: Self.againAfter,
                                     archive: nil, ahead: true)
                self?.aheadEnded(id, number)
            }
            aheadOut[id] = (number, task)
        }
    }

    /// A fetch ahead ended - landed or failed: the next goes. One called off since says nothing.
    private func aheadEnded(_ id: String, _ number: Int) {
        guard aheadOut[id]?.number == number else { return }
        aheadOut[id] = nil
        schedule.ended(id)
        pump()
    }

    /// A fetch ahead no longer wanted: its wait let go - the fetch itself called off unless a view waits on it (`left`).
    private func callOff(_ id: String) {
        aheadOut.removeValue(forKey: id)?.task.cancel()
    }

    /// A fetch, and its failure, are the session's: one under a session that has ended (a 401 while the sign-in was
    /// up) says nothing of the next, and a view signed in again doesn't wait on it. By the session's hash, so no
    /// cookie is kept in the key.
    private static func flightKey(_ key: String, _ client: DeadwaxClient) -> String {
        "\(key)|\(client.session?.hashValue ?? 0)"
    }

    /// A fetch done: kept, or - unless it was called off - a failure not asked again for a minute. One called off is
    /// out of `loading` already (`left`), and a new fetch of the same cover may be there now.
    private func landed(_ key: String, _ flight: String, _ image: UIImage?, called off: Bool, reached: Bool = true) {
        if !off { loading[flight] = nil }
        if let image {
            images.setObject(image, forKey: key as NSString, cost: Self.cost(image))
            keptWhileOffline.remove(key)
            failedAt[flight] = nil
            unreached.remove(flight)
        } else if !off {
            failedAt[flight] = Date()
            if reached { unreached.remove(flight) } else { unreached.insert(flight) }
        }
    }

    /// A view waiting on `task` left: the fetch called off once nobody waits for it.
    private func left(_ flight: String, _ task: Task<UIImage?, Never>) {
        guard let asking = loading[flight], asking.task == task else { return }
        if asking.waiting > 1 {
            loading[flight] = (task, asking.waiting - 1)
        } else {
            loading[flight] = nil
            task.cancel()
        }
    }
}

/// (P3b) The rev of each playlist cover id whose picture changed here this run (deadwax's `picture_rev`, or one made
/// here): in every cover key, so the covers of it draw again; not kept, as nothing of it was kept on the disk.
@MainActor
@Observable
final class CoverRevs {
    static let shared = CoverRevs()
    private var revs: [String: String] = [:]

    func rev(for id: String?) -> String { id.flatMap { revs[$0] } ?? "" }

    func changed(_ ids: [String], rev: String) {
        for id in ids { revs[id] = rev }
    }
}
