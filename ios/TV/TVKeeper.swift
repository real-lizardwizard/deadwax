import DeadwaxCore
import UIKit

/// The songs begun and the plays counted on the Apple TV, kept until deadwax has them (T2's slice C; notes/ios.md "The Apple
/// TV, T2: play history"): Core's KeptSender, whose rules are the iPhone's and the Mac's - whose they are, the starts before the
/// plays, what is forgotten after which answer, the wait after a failure - over the same database in the person's folder.
///
/// That folder is in Caches, the only place an app may write on an Apple TV, which tvOS empties when it wants the room: what
/// hadn't been sent by then is lost (App Design's ruling 8, 25 Dec). Everything is sent as it is made, so that is only what
/// was played while deadwax couldn't be reached.
///
/// What DownloadModel does for the other two, without the downloads.
@MainActor
final class TVKeeper: PlaysKept {
    private let server: ServerModel
    private let reachability: Reachability
    private var store: DownloadStore?
    private var sender: KeptSender!
    private var retry: DispatchWorkItem?
    /// Whose store was opened last, and since when it has been this person's and not another's (ms). A play begun before then is
    /// the other's, its send failed only now: let go, never kept as this one's.
    private var last: KeptOwner?
    private var since: Int64 = 0
    /// A play counted, whether or not it could be sent - and one kept meanwhile, once it is.
    var counted: () -> Void = {}

    init(server: ServerModel, reachability: Reachability) {
        self.server = server
        self.reachability = reachability
        sender = KeptSender(world: KeptSendWorld(
            openStore: { [weak self] in self?.open },
            line: { [weak self] in self?.line() },
            retry: { [weak self] ms in self?.again(after: ms) },
            note: { _ in }, changed: {}))
        reachability.whenChanged { [weak self] in self?.send() }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.send() }
        }
        watch()
        serverChanged()
    }

    /// Everything waiting, as far as it can be sent now: at a start, deadwax reached again, a sign-in, the app in front again.
    private func send() { sender.send() }

    // MARK: what the player and the history ask

    var isOpen: Bool { store != nil }

    func keepStart(_ played: Played) { sender.keep(played, owner: signedIn) }

    func countStart(songID: String, at: Int64) {
        sender.counted(songID: songID, at: at)
        counted()
    }

    func keptStarts() -> [Played] { ((try? store?.database.keptStarts()) ?? []).map(\.played) }

    func keepPlay(songID: String, timeMs: Int64) {
        if timeMs >= since { _ = try? store?.database.keepPlay(songID: songID, timeMs: timeMs) }
    }

    func keptHistoryPage() -> HistoryPage? {
        guard let text = (try? store?.database.meta(PlayHistory.keptPageKey)) ?? nil else { return nil }
        return try? JSONDecoder().decode(HistoryPage.self, from: Data(text.utf8))
    }

    func keepHistoryPage(_ page: HistoryPage) {
        guard let store, let data = try? JSONEncoder().encode(page) else { return }
        try? store.database.setMeta(PlayHistory.keptPageKey, String(decoding: data, as: UTF8.self))
    }

    // MARK: whose, and as whom

    /// Who is signed in on this server now.
    private var signedIn: KeptOwner? { KeptOwner.of(server: server.address?.key, me: server.me) }

    private var open: KeptStore? {
        store.map { KeptStore(owner: KeptOwner(server: $0.server, person: $0.person), database: $0.database) }
    }

    /// What sends now, and as whom - as DownloadModel's: nil offline, before the launch is ready, under a sign-in.
    private func line() -> KeptLine? {
        guard reachability.online, server.launch == .ready, server.signInOver == nil, let client = server.client,
              let owner = signedIn else { return nil }
        return KeptLine(owner: owner, sendStarts: { starts, done in
            Task { @MainActor in done(await KeptLine.status { _ = try await client.recordStarts(starts) }) }
        }, sendPlay: { [weak self] play, done in
            Task { @MainActor in
                let status = await KeptLine.status { try await client.scrobble(songID: play.songID, submission: true, time: play.timeMs) }
                if status == 200 { self?.counted() }
                done(status)
            }
        })
    }

    private func again(after ms: Int64) {
        retry?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.send() }
        }
        retry = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(Int(ms)), execute: work)
    }

    private func watch() {
        withObservationTracking {
            _ = server.launch
            _ = server.me
            _ = server.signInOver
            _ = server.client
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.serverChanged()
                    self?.watch()
                }
            }
        }
    }

    /// The store of whoever is signed in now, the one before let go. One that can't be made is asked for again at the next
    /// change, the sender holding the starts meanwhile and sending them from there.
    private func serverChanged() {
        let owner = signedIn
        if let store, owner != KeptOwner(server: store.server, person: store.person) {
            self.store = nil
            sender.storeClosed()
        }
        if store == nil, let owner {
            store = try? DownloadStore(server: owner.server, person: owner.person)
            if let last, last != owner { since = Int64(Date().timeIntervalSince1970 * 1000) }
            last = owner
        }
        send()
    }
}
